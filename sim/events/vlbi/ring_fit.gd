class_name RingFit
extends RefCounted

# A blurred ring whose brightness varies round it, fitted to closure phases and closure
# amplitudes alone: no station's phase or gain can touch either, and no image is made. The
# cross-check on CLEAN, standing in for paper VI's crescent models. docs/physics/vlbi.md.

const START := [28.0, 36.0, 44.0, 52.0, 62.0]
## Closure errors no noise explains (paper III): degrees, and in ln amplitude.
const SYS_DEG := 2.0
const SYS_LN := 0.04
## A ring fits with χ² of 0.3 to 1.3; a disc or two blobs give 3.5 to 22 (vlbi.md).
const POOR := 2.5
## How far `seen` stands from the same ring in a blurred map: 0.7 to 1.6 µas too wide.
const SEEN_ERR := 1.5

## J0, J1 and J2 by their series: the arguments here stay under 12.
static func bessel(x: float) -> Array:
	var out := [0.0, 0.0, 0.0]
	var h := 0.5 * x
	for m in 3:
		var t := 1.0
		for i in m: t *= h / (i + 1)
		var s := t
		for k in range(1, 40):
			t *= -h * h / (k * (k + m))
			s += t
			if absf(t) < 1e-14: break
		out[m] = s
	return out

## Visibility over total flux of p = [diameter, width (FWHM), c1, s1, c2, s2] at (u, v), the
## brightness round the ring going as 1 + c1 cos PA + s1 sin PA + c2 cos 2PA + s2 sin 2PA.
static func visibility(p: PackedFloat64Array, u: float, v: float) -> PackedFloat64Array:
	var q := sqrt(u * u + v * v)
	var f := atan2(u, v)
	var j := bessel(PI * p[0] * VlbiMap.UAS * q)
	var g := exp(-pow(PI * p[1] * VlbiMap.UAS * q, 2.0) / (4.0 * log(2.0)))
	return PackedFloat64Array([g * (j[0] - j[2] * (p[4] * cos(2.0 * f) + p[5] * sin(2.0 * f))), -g * j[1] * (p[2] * cos(f) + p[3] * sin(f))])

## The closure data of a set: phases (VlbiSim.closures) and ln amplitudes of its quadrangles,
## leaving out the baselines inside a site and triangles too noisy to say anything.
static func gather(data: Dictionary) -> Dictionary:
	var d := VlbiSim.pick(data, func(q): return data.flag[q] == 0 and data.u[q] * data.u[q] + data.v[q] * data.v[q] > 1e16)
	var tri := VlbiSim.closures(d).filter(func(c): return c.sig < 40.0)
	var by := {}
	for q in d.u.size(): by[[d.scan[q], d.a[q], d.b[q]]] = q
	var quads := []
	var ns := EhtArray.ORDER.size()
	for k: Array in by:
		# |V12 V34| / |V13 V24|, over sets of four stations.
		for c in range(int(k[2]) + 1, ns):
			for e in range(c + 1, ns):
				var r := [by[k], by.get([k[0], c, e]), by.get([k[0], k[1], c]), by.get([k[0], k[2], e])]
				if r.has(null): continue
				var s := 0.0
				var y := 0.0
				var ok := true
				for i in 4:
					var a2: float = d.re[r[i]] * d.re[r[i]] + d.im[r[i]] * d.im[r[i]]
					var n2: float = d.sig[r[i]] * d.sig[r[i]]
					if a2 < 9.0 * n2: ok = false
					s += n2 / maxf(a2, 1e-20)
					# Noise adds to an amplitude on average: take its share out.
					y += (0.5 if i < 2 else -0.5) * log(maxf(a2 - n2, 1e-20))
				if ok: quads.append({"rows": r, "ln": y, "sig": sqrt(s + 4.0 * SYS_LN * SYS_LN)})
	return {"d": d, "tri": tri, "quads": quads}

static func _residuals(g: Dictionary, p: PackedFloat64Array) -> PackedFloat64Array:
	var d: Dictionary = g.d
	var n: int = d.u.size()
	var ph := PackedFloat64Array(); ph.resize(n)
	var ln := PackedFloat64Array(); ln.resize(n)
	for q in n:
		var z := visibility(p, d.u[q], d.v[q])
		ph[q] = atan2(z[1], z[0])
		ln[q] = 0.5 * log(maxf(z[0] * z[0] + z[1] * z[1], 1e-12))
	var out := PackedFloat64Array()
	# Many triangles share a baseline; each counts for its share of the independent ones.
	for t: Dictionary in g.tri:
		var m := ph[t.rows[0]] + ph[t.rows[1]] - ph[t.rows[2]]
		out.append(2.0 * sin(0.5 * (deg_to_rad(t.deg) - m)) / deg_to_rad(sqrt(float(t.sig) * float(t.sig) + 3.0 * SYS_DEG * SYS_DEG + 25.0)))
	for t: Dictionary in g.quads:
		var m := ln[t.rows[0]] + ln[t.rows[1]] - ln[t.rows[2]] - ln[t.rows[3]]
		# Soft past a few sigma, where a null makes the logarithm run away.
		var x: float = (float(t.ln) - m) / sqrt(float(t.sig) * float(t.sig) + 0.04)
		out.append(x / sqrt(1.0 + x * x / 25.0))
	return out

static func _cost(r: PackedFloat64Array, p: PackedFloat64Array) -> float:
	var s := 0.0
	for x in r: s += x * x
	# Brightness cannot be negative, nor the ring wider than itself.
	var a := sqrt(p[2] * p[2] + p[3] * p[3]) + sqrt(p[4] * p[4] + p[5] * p[5])
	return s + (1e3 * (a - 1.0) * (a - 1.0) if a > 1.0 else 0.0)

## Levenberg and Marquardt from several diameters: {ok, d, w, pa, asym, sd, spa, chi2, n, p}.
static func fit(data: Dictionary) -> Dictionary:
	var g := gather(data)
	if g.tri.size() + g.quads.size() < 12: return {"ok": false}
	var best := {}
	for d0: float in START:
		var p := PackedFloat64Array([d0, 12.0, 0.01, 0.01, 0.01, 0.01])
		var r := _residuals(g, p)
		var c := _cost(r, p)
		var lam := 0.1
		var h := []
		for it in 40:
			h = _normal(g, p, r)
			var dp := _solve(h[0], h[1], lam)
			if dp.is_empty(): break
			var t := p.duplicate()
			for i in 6: t[i] += dp[i]
			t[0] = clampf(t[0], 10.0, 100.0)
			t[1] = clampf(absf(t[1]), 1.0, 60.0)
			var rt := _residuals(g, t)
			var ct := _cost(rt, t)
			if ct < c:
				var gain := (c - ct) / c
				p = t
				r = rt
				c = ct
				lam = maxf(lam * 0.3, 1e-6)
				if gain < 1e-6: break
			else:
				lam *= 5.0
				if lam > 1e6: break
		if best.is_empty() or c < float(best.c): best = {"c": c, "p": p, "h": _normal(g, p, r)[0], "n": r.size()}
	var p: PackedFloat64Array = best.p
	var chi2 := float(best.c) / maxf(best.n - 6, 1)
	# Errors from the curvature, widened by how badly the model fits.
	var cov := []
	for i in 6:
		var e := PackedFloat64Array(); e.resize(6); e[i] = 1.0
		cov.append(_solve(best.h, e, 0.0))
	var k := maxf(chi2, 1.0)
	var asym := sqrt(p[2] * p[2] + p[3] * p[3])
	var sd := sqrt(maxf(cov[0][0], 0.0) * k) if not cov[0].is_empty() else NAN
	var sa := sqrt(maxf(maxf(cov[2][2], cov[3][3]), 0.0) * k) if not cov[2].is_empty() and not cov[3].is_empty() else NAN
	return {"ok": true, "d": p[0], "w": p[1], "pa": fposmod(rad_to_deg(atan2(p[3], p[2])), 360.0), "asym": 0.5 * asym, "sd": sd,
		"spa": rad_to_deg(sa / maxf(asym, 1e-3)), "chi2": chi2, "n": best.n, "p": p}

## The diameter at which a fitted ring peaks once `beam` µas of blurring is laid on it: what a
## map's ring measures. Blurring moves light inwards by the width squared (paper IV, app. G).
static func seen(f: Dictionary, beam: float) -> float:
	return float(f.d) - (float(f.w) * float(f.w) + beam * beam) / (4.0 * log(2.0) * float(f.d))

static func _normal(g: Dictionary, p: PackedFloat64Array, r: PackedFloat64Array) -> Array:
	var cols := []
	for i in 6:
		var h := 0.01 if i < 2 else 1e-4
		var t := p.duplicate()
		t[i] += h
		var rt := _residuals(g, t)
		for k in rt.size(): rt[k] = (rt[k] - r[k]) / h
		cols.append(rt)
	var a := []
	var b := PackedFloat64Array(); b.resize(6)
	for i in 6:
		var row := PackedFloat64Array(); row.resize(6)
		for j in 6:
			var s := 0.0
			for k in r.size(): s += cols[i][k] * cols[j][k]
			row[j] = s
		var s := 0.0
		for k in r.size(): s -= cols[i][k] * r[k]
		b[i] = s
		a.append(row)
	return [a, b]

## Gauss's elimination of (A + λ diag A) x = b, or [] when singular.
static func _solve(a: Array, b: PackedFloat64Array, lam: float) -> PackedFloat64Array:
	var n := b.size()
	var m := []
	for i in n:
		var row: PackedFloat64Array = a[i].duplicate()
		row[i] *= 1.0 + lam
		row.append(b[i])
		m.append(row)
	for i in n:
		var pv := i
		for j in range(i + 1, n):
			if absf(m[j][i]) > absf(m[pv][i]): pv = j
		if absf(m[pv][i]) < 1e-14: return PackedFloat64Array()
		var tmp = m[i]
		m[i] = m[pv]
		m[pv] = tmp
		for j in n:
			if j == i: continue
			var f: float = m[j][i] / m[i][i]
			for k in range(i, n + 1): m[j][k] -= f * m[i][k]
	var out := PackedFloat64Array()
	for i in n: out.append(m[i][n] / m[i][i])
	return out
