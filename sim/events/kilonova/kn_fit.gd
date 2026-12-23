class_name KnFit
extends RefCounted

# What the kilonova's magnitudes and the wave's distance say: a blackbody for each night, the
# mass thrown out, the Hubble constant. Static. docs/physics/kilonova.md#what-the-light-says.

## The model's own scatter about the published light curves, mag (Villar et al. 2017).
const SCATTER := 0.242
## The three shells' masses together, M☉.
const MODEL_MASS := 0.078

## The blackbody through one night's magnitudes: `pts` [[band, mag, err], …] as observed, `mpc` the distance.
## {t_k, t_err, r (cm), r_err, chi, n, light (erg/s)} or {} with fewer than two bands. 0.08 mag is allowed for not being one.
static func blackbody(pts: Array, mpc: float) -> Dictionary:
	if pts.size() < 2: return {}
	var bands := {}
	for p: Array in pts: bands[p[0]] = true
	if bands.size() < 2: return {}
	var best := INF
	var ts := []
	var rs := []
	var chi := PackedFloat64Array()
	for i in 161:
		var t := 1300.0 * pow(25000.0 / 1300.0, i / 160.0)
		var w := 0.0
		var s := 0.0
		var d := []
		for p: Array in pts:
			var m := KnData.ab(KnData.planck(KnData.BAND[p[0]][0], t) * pow(1e14 / (mpc * KnData.MPC_CM), 2.0)) + float(KnData.BAND[p[0]][1])
			var v: float = p[2] * p[2] + 0.0064
			d.append([p[1] - m, v])
			w += 1.0 / v
			s += (p[1] - m) / v
		var off := s / w
		var c := 0.0
		for q: Array in d: c += pow(q[0] - off, 2.0) / q[1]
		ts.append(t)
		rs.append([1e14 * pow(10.0, -0.2 * off), 0.4605 / sqrt(w)])
		chi.append(c)
		best = minf(best, c)
	# Means over the likelihood, flat in log T: with two or three bands it is lopsided. Where a blackbody fits badly the
	# errors are widened to match.
	var k := maxf(best / maxf(pts.size() - 2.0, 1.0), 1.0)
	var a := 0.0; var x := 0.0; var xx := 0.0; var y := 0.0; var yy := 0.0; var l := 0.0
	for i in ts.size():
		var w := exp(-0.5 * (chi[i] - best) / k)
		var u := log(ts[i])
		var v := log(rs[i][0])
		a += w; x += w * u; xx += w * u * u; y += w * v; yy += w * (v * v + k * pow(rs[i][1], 2.0))
		l += w * 4.0 * PI * KnData.SB * pow(rs[i][0], 2.0) * pow(ts[i], 4.0)
	x /= a; y /= a
	var tk := exp(x)
	var r := exp(y)
	return {"t_k": tk, "t_err": tk * sqrt(maxf(xx / a - x * x, 1e-6)), "r": r, "r_err": r * sqrt(maxf(yy / a - y * y, 1e-6)), "chi": best, "n": pts.size(), "light": l / a}

## The mass thrown out, from every magnitude at once: Villar et al.'s three shells with their masses scaled together.
## `pts` [[band, days, mag, err], …]. {m, err, scale, chi, curve: [[mass, χ²]]} or {}.
static func mass(pts: Array, mpc: float, mpc_err: float) -> Dictionary:
	if pts.size() < 4: return {}
	var out := []
	var best := INF
	for i in 41:
		var s := 0.15 * pow(30.0, i / 40.0)
		var c := 0.0
		for p: Array in pts: c += pow(p[2] - KnData.model_mag(p[0], p[1], s, mpc), 2.0) / (p[3] * p[3] + SCATTER * SCATTER)
		out.append([s, c])
		best = minf(best, c)
	# A fit worse than its errors gets errors to match.
	var worse := maxf(best / maxf(pts.size() - 1.0, 1.0), 1.0)
	var a := 0.0; var x := 0.0; var xx := 0.0
	for q: Array in out:
		var w := exp(-0.5 * (q[1] - best) / worse)
		a += w; x += w * log(q[0]); xx += w * pow(log(q[0]), 2.0)
	x /= a
	var s := exp(x)
	# Brightness goes as mass to a power near 0.7, and distance squared stands in for brightness.
	var e := sqrt(maxf(xx / a - x * x, 1e-6) + pow(2.0 * mpc_err / mpc / 0.7, 2.0))
	return {"m": MODEL_MASS * s, "err": MODEL_MASS * s * e, "scale": s, "chi": best / maxf(pts.size() - 1.0, 1.0), "curve": out.map(func(q): return [q[0] * MODEL_MASS, q[1]])}

## H0 from weighted distance samples and a velocity (km/s): {h0 (the likeliest), lo, hi (the narrowest 68%), curve: [[H0, density]]}.
static func hubble(dist: Array, v: float, v_err: float) -> Dictionary:
	if dist.is_empty(): return {}
	var lo := 40.0
	var hi := 160.0
	var n := 120
	var p := PackedFloat64Array()
	p.resize(n)
	var step := (hi - lo) / n
	for d: Array in dist:
		var c: float = v / d[0]
		# The velocity's error as a kernel, with the draws' own width folded in.
		var s := sqrt(pow(v_err / d[0], 2.0) + 2.0)
		var i0 := maxi(int((c - 4.0 * s - lo) / step), 0)
		for i in range(i0, mini(int((c + 4.0 * s - lo) / step) + 1, n)):
			p[i] += d[1] / s * exp(-0.5 * pow((lo + (i + 0.5) * step - c) / s, 2.0))
	var sum := 0.0
	var at := 0
	for i in n:
		sum += p[i]
		if p[i] > p[at]: at = i
	if sum <= 0.0: return {}
	var a := at
	var b := at
	var got := p[at]
	while got < 0.683 * sum and (a > 0 or b < n - 1):
		if b >= n - 1 or a > 0 and p[a - 1] >= p[b + 1]:
			a -= 1
			got += p[a]
		else:
			b += 1
			got += p[b]
	var curve := []
	for i in n: curve.append([lo + (i + 0.5) * step, p[i] / sum / step])
	return {"h0": lo + (at + 0.5) * step, "lo": lo + a * step, "hi": lo + (b + 1) * step, "curve": curve}
