class_name GwSky
extends RefCounted

# Where a wave came from and how far, from what each detector measured: arrival time, SNR and
# phase of the best template. The method is BAYESTAR's (Singer & Price 2016): the likelihood of the
# measured SNRs over direction, polarisation, inclination and distance, the last two flat in
# orientation and volume, with phase and distance integrated in closed form (good for a network SNR
# above about 8). Static; safe on a worker.

## Planck 2015, as the discovery papers use.
const H0 := 67.9
const OMEGA_M := 0.3065

## `seen`: per detector {det, t, snr, phase, sigma (SNR of a face-on overhead source at 1 Mpc),
## bw, fbar (Hz, the template's rms bandwidth and mean frequency in the noise)}; `jd` the time.
## {pix: [{dir, ra, dec, p, sum}] by falling probability (sum: the total so far), a50, a90 (deg²), dist: weighted
## samples [Mpc, weight, cos ι, ra, dec], step}. About 1–2 s for two detectors at the defaults.
static func locate(seen: Array, jd: float, step := 2.0, draws := 500, seed := 1) -> Dictionary:
	var f := GwDetector.frame(jd)
	var det := []
	for s: Dictionary in seen:
		var p := GwDetector.placed(s.det, f)
		det.append({"p": p, "s": s, "st": 1.0 / (TAU * maxf(s.bw, 1.0) * maxf(s.snr, 1.0))})
	var rho2 := 0.0
	for s: Dictionary in seen: rho2 += s.snr * s.snr
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, "sky"])
	var pix := []
	var bands := roundi(180.0 / step)
	var total := 0.0
	var dist := []
	for i in bands:
		var dec := PI * 0.5 - (i + 0.5) * PI / bands
		var n := maxi(roundi(360.0 / step * cos(dec)), 1)
		for j in n:
			var ra := (j + 0.5) * TAU / n
			var dir := EarthFrame.radec_vec(ra, dec)
			# Directions no arrival time allows cost nothing.
			var ok := true
			var w := 0.0
			var tc := 0.0
			for d: Dictionary in det:
				d.tau = GwDetector.delay(d.p, dir)
				w += 1.0 / (d.st * d.st)
				tc += (d.s.t - d.tau) / (d.st * d.st)
			tc /= w
			for d: Dictionary in det:
				d.miss = d.s.t - d.tau - tc
				# A pixel is wide: allow the change of delay across it.
				if absf(d.miss) > 5.0 * d.st + 0.7 * deg_to_rad(step) * (d.p.r as DVec3).length(): ok = false
			if not ok: continue
			var omega := cos(dec) * TAU / n
			var got := _pixel(det, ra, dec, step, w, rho2, draws, rng, dist, omega)
			if got > 0.0:
				pix.append({"dir": dir, "ra": ra, "dec": dec, "p": got * omega})
				total += pix[-1].p
	if total <= 0.0: return {"pix": [], "a50": 0.0, "a90": 0.0, "dist": [], "step": step}
	pix.sort_custom(func(a, b): return a.p > b.p)
	var sum := 0.0
	var a50 := 0.0
	var a90 := 0.0
	for q: Dictionary in pix:
		q.p /= total
		var sq := pow(rad_to_deg(1.0), 2.0) * TAU / maxi(roundi(360.0 / step * cos(q.dec)), 1) * cos(q.dec) * PI / bands
		if sum < 0.5: a50 += sq
		if sum < 0.9: a90 += sq
		sum += q.p
		q.sum = sum
	return {"pix": pix, "a50": a50, "a90": a90, "dist": dist, "step": step}

static func _pixel(det: Array, ra: float, dec: float, step: float, wt: float, rho2: float, draws: int, rng: RandomNumberGenerator, dist: Array, omega: float) -> float:
	var half := deg_to_rad(step) * 0.5
	var acc := 0.0
	var st := 1.0 / sqrt(wt)
	var n := det.size()
	# A few directions inside the pixel share its draws, or a thin ring falls between centres.
	var parts := 8
	for k in parts:
		var d2 := clampf(dec + rng.randf_range(-half, half), -PI * 0.5, PI * 0.5)
		var r2 := ra + rng.randf_range(-half, half) / maxf(cos(dec), 0.02)
		var dir := EarthFrame.radec_vec(r2, d2)
		var tc := 0.0
		for d: Dictionary in det:
			d.tau = GwDetector.delay(d.p, dir)
			tc += (d.s.t - d.tau) / (d.st * d.st)
		tc /= wt
		var far := 0.0
		for d: Dictionary in det:
			var pt := GwDetector.pattern(d.p, dir, 0.0)
			d.fp = pt[0]
			d.fx = pt[1]
			far += pow((d.s.t - d.tau - tc) / d.st, 2.0)
		if far > 30.0: continue
		for i in draws / parts:
			var ci := rng.randf_range(-1.0, 1.0)
			var psi := rng.randf_range(0.0, PI * 0.5)
			var dt := rng.randfn() * st * 1.5
			var c2 := cos(2.0 * psi)
			var s2 := sin(2.0 * psi)
			var ap := 0.5 * (1.0 + ci * ci)
			var a := 0.0
			var br := 0.0
			var bi := 0.0
			for q in n:
				var d: Dictionary = det[q]
				var s: Dictionary = d.s
				# F₊ and F× turn into each other with ψ.
				var kr: float = (d.fp * c2 + d.fx * s2) * ap * s.sigma
				var ki: float = -(d.fx * c2 - d.fp * s2) * ci * s.sigma
				a += kr * kr + ki * ki
				# The filter's output a little off its peak: phase turns at the mean frequency,
				# modulus falls with the bandwidth.
				var off: float = tc + dt + d.tau - s.t
				var x: float = TAU * s.bw * off
				var g: float = s.snr * exp(-0.5 * x * x)
				var ph: float = s.phase + TAU * s.fbar * off
				var zr := g * cos(ph)
				var zi := g * sin(ph)
				br += zr * kr + zi * ki
				bi += zi * kr - zr * ki
			if a <= 0.0: continue
			var b := sqrt(br * br + bi * bi)
			var e := 0.5 * (b * b / a - rho2)
			if e < -18.0: continue
			# ∫ D² I₀(b/D) e^(−a/2D²) dD by Laplace about D = a/b, over the prior drawn from.
			var d0 := a / b
			var w := exp(e + dt * dt / (4.5 * st * st)) * pow(d0, 4.0) / sqrt(a) * sqrt(d0 / b)
			acc += w
			dist.append([d0 * (1.0 + rng.randfn() * d0 / sqrt(a)), w * omega, ci, r2, d2])
	return acc / draws

## Weighted quantiles of locate()'s distances (column 0), inclinations (2) or a function of a row.
static func quantiles(rows: Array, qs: Array, of: Callable = func(r): return r[0]) -> Array:
	if rows.is_empty(): return qs.map(func(_q): return NAN)
	var v := []
	var sum := 0.0
	for r: Array in rows:
		v.append([of.call(r), r[1]])
		sum += r[1]
	v.sort_custom(func(a, b): return a[0] < b[0])
	var out := []
	var acc := 0.0
	var i := 0
	for q: float in qs:
		while i < v.size() - 1 and acc + v[i][1] < q * sum:
			acc += v[i][1]
			i += 1
		out.append(v[i][0])
	return out

## The probability density at a direction as a share of the peak, for painting: a grid lookup.
static func grid(map: Dictionary) -> Dictionary:
	var step: float = map.step
	var bands := roundi(180.0 / step)
	var out := {}
	for q: Dictionary in map.pix:
		var i := int((PI * 0.5 - q.dec) / PI * bands)
		var n := maxi(roundi(360.0 / step * cos(q.dec)), 1)
		out[i * 1000 + int(q.ra / TAU * n)] = q.sum
	return {"cells": out, "bands": bands, "step": step}

## The share of probability in directions likelier than (ra, dec): under 0.9 is inside the 90% region.
static func level(g: Dictionary, ra: float, dec: float) -> float:
	var i := clampi(int((PI * 0.5 - dec) / PI * g.bands), 0, int(g.bands) - 1)
	var c := cos(PI * 0.5 - (i + 0.5) * PI / g.bands)
	var n := maxi(roundi(360.0 / g.step * c), 1)
	return g.cells.get(i * 1000 + int(fposmod(ra, TAU) / TAU * n), 1.0)

# DISTANCE

## Redshift of a luminosity distance (Mpc) in a flat universe.
static func redshift(mpc: float) -> float:
	var lo := 0.0
	var hi := 3.0
	for i in 40:
		var z := 0.5 * (lo + hi)
		if luminosity_distance(z) < mpc: lo = z
		else: hi = z
	return 0.5 * (lo + hi)

static func luminosity_distance(z: float) -> float:
	var s := 0.0
	var n := 32
	for i in n: s += 1.0 / sqrt(OMEGA_M * pow(1.0 + (i + 0.5) * z / n, 3.0) + 1.0 - OMEGA_M)
	return (1.0 + z) * 299792.458 / H0 * s * z / n
