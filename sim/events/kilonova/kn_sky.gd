class_name KnSky
extends RefCounted

# GwSky's map when one of the detectors hardly heard the wave. Its loudest moment is then as
# likely noise as signal, so its filter's output is read at the time each direction predicts instead,
# which is how Virgo's silence narrowed GW170817. Static; safe on a worker.

## The likelihood of what was measured from direction (ra, dec), the unknowns integrated by `draws`: share of the prior, with
## weighted [Mpc, weight, cos ι, ra, dec] added to `dist`. `loud` and `quiet` are KnStrain.arrivals() rows.
static func pixel(loud: Array, quiet: Array, dir: DVec3, placed: Dictionary, draws: int, rng: RandomNumberGenerator, dist: Array, omega: float, rho2: float) -> float:
	var wt := 0.0
	var tc := 0.0
	var rows := []
	for k: Dictionary in loud + quiet:
		var p: Dictionary = placed[k.det]
		var f := GwDetector.pattern(p, dir, 0.0)
		var tau := GwDetector.delay(p, dir)
		var soft: bool = quiet.has(k)
		var st := GwSearch.timing(k)
		if not soft:
			wt += 1.0 / (st * st)
			tc += (k.t - tau) / (st * st)
		rows.append([k, f[0], f[1], tau, soft, st])
	tc /= wt
	var far := 0.0
	for r: Array in rows:
		if not r[4]: far += pow((r[0].t - r[3] - tc) / r[5], 2.0)
	if far > 32.0: return 0.0
	var st := 1.0 / sqrt(wt)
	var acc := 0.0
	var ra := fposmod(atan2(dir.y, dir.x), TAU)
	var dec := asin(clampf(dir.z, -1.0, 1.0))
	for i in draws:
		var ci := rng.randf_range(-1.0, 1.0)
		var psi := rng.randf_range(0.0, PI * 0.5)
		var dt := rng.randfn() * st * 1.5
		var c2 := cos(2.0 * psi)
		var s2 := sin(2.0 * psi)
		var ap := 0.5 * (1.0 + ci * ci)
		var a := 0.0
		var br := 0.0
		var bi := 0.0
		for r: Array in rows:
			var k: Dictionary = r[0]
			var kr: float = (r[1] * c2 + r[2] * s2) * ap * k.sigma
			var ki: float = -(r[2] * c2 - r[1] * s2) * ci * k.sigma
			a += kr * kr + ki * ki
			var zr := 0.0
			var zi := 0.0
			var t: float = tc + dt + r[3]
			if r[4]:
				var s: Dictionary = k.series
				var u: float = (t - s.t0) / s.dt
				var j := clampi(int(u), 0, s.re.size() - 2)
				zr = lerpf(s.re[j], s.re[j + 1], u - j)
				zi = lerpf(s.im[j], s.im[j + 1], u - j)
			else:
				var x: float = TAU * k.bw * (t - k.t)
				var g: float = k.snr * exp(-0.5 * x * x)
				var ph: float = k.phase + TAU * k.fbar * (t - k.t)
				zr = g * cos(ph)
				zi = g * sin(ph)
			br += zr * kr + zi * ki
			bi += zi * kr - zr * ki
		if a <= 0.0: continue
		var b := sqrt(br * br + bi * bi)
		var e := 0.5 * (b * b / a - rho2)
		if e < -22.0: continue
		var d0 := a / b
		var w := exp(e + dt * dt / (4.5 * st * st)) * pow(d0, 4.0) / sqrt(a) * sqrt(d0 / b)
		acc += w
		dist.append([d0 * (1.0 + rng.randfn() * d0 / sqrt(a)), w * omega, ci, ra, dec])
	return acc / draws

static func _placed(rows: Array, jd: float) -> Dictionary:
	var f := GwDetector.frame(jd)
	var out := {}
	for k: Dictionary in rows: out[k.det] = GwDetector.placed(k.det, f)
	return out

## Two loud detectors' map from GwSky, cut finer where it has any probability and weighed again with the quiet ones:
## the same kind of map.
static func locate(loud: Array, quiet: Array, first: Dictionary, jd: float, fine := 4, draws := 200, seed := 1) -> Dictionary:
	var placed := _placed(loud + quiet, jd)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, "third"])
	var rho2 := 0.0
	for k: Dictionary in loud: rho2 += k.snr * k.snr
	var step: float = first.step / fine
	var bands := roundi(180.0 / first.step)
	var many := bands * fine
	var pix := []
	var dist := []
	var total := 0.0
	for q: Dictionary in first.pix:
		if q.sum - q.p > 0.9995: break
		var i := int((PI * 0.5 - q.dec) / PI * bands)
		var half: float = PI / maxi(roundi(360.0 / first.step * cos(q.dec)), 1)
		for k in fine:
			var row := i * fine + k
			var dec := PI * 0.5 - (row + 0.5) * PI / many
			var n := maxi(roundi(360.0 / step * cos(dec)), 1)
			# This finer band's own cells whose middles fall in the coarse one.
			for j in range(ceili((q.ra - half) / TAU * n - 0.5), ceili((q.ra + half) / TAU * n - 0.5)):
				var ra := (posmod(j, n) + 0.5) * TAU / n
				var omega := cos(dec) * TAU / n
				var dir := EarthFrame.radec_vec(ra, dec)
				var got := pixel(loud, quiet, dir, placed, draws, rng, dist, omega, rho2)
				if got > 0.0:
					pix.append({"dir": dir, "ra": ra, "dec": dec, "p": got * omega, "omega": omega * PI / many})
					total += pix[-1].p
	if total <= 0.0: return {"pix": [], "a50": 0.0, "a90": 0.0, "dist": [], "step": step}
	pix.sort_custom(func(a, b): return a.p / a.omega > b.p / b.omega)
	var sum := 0.0
	var a50 := 0.0
	var a90 := 0.0
	for q: Dictionary in pix:
		q.p /= total
		var sq: float = q.omega * pow(rad_to_deg(1.0), 2.0)
		if sum < 0.5: a50 += sq
		if sum < 0.9: a90 += sq
		sum += q.p
		q.sum = sum
	return {"pix": pix, "a50": a50, "a90": a90, "dist": dist, "step": step}

## A map weighed by another (the gamma rays'), each cell by the other's density there.
static func product(map: Dictionary, other: Dictionary) -> Dictionary:
	var cells := {}
	var bands := roundi(180.0 / other.step)
	for q: Dictionary in other.pix: cells[int((PI * 0.5 - q.dec) / PI * bands) * 1000 + int(q.ra / TAU * maxi(roundi(360.0 / other.step * cos(q.dec)), 1))] = q.p / q.omega
	var pix := []
	var total := 0.0
	for q: Dictionary in map.pix:
		var i := clampi(int((PI * 0.5 - q.dec) / PI * bands), 0, bands - 1)
		var n := maxi(roundi(360.0 / other.step * cos(PI * 0.5 - (i + 0.5) * PI / bands)), 1)
		var r := q.duplicate()
		r.p = q.p * float(cells.get(i * 1000 + int(q.ra / TAU * n), 0.0))
		total += r.p
		if r.p > 0.0: pix.append(r)
	if total <= 0.0: return {"pix": [], "a50": 0.0, "a90": 0.0, "dist": [], "step": map.step}
	pix.sort_custom(func(a, b): return a.p / a.omega > b.p / b.omega)
	var sum := 0.0
	var a50 := 0.0
	var a90 := 0.0
	for q: Dictionary in pix:
		q.p /= total
		var sq: float = q.omega * pow(rad_to_deg(1.0), 2.0)
		if sum < 0.5: a50 += sq
		if sum < 0.9: a90 += sq
		sum += q.p
		q.sum = sum
	return {"pix": pix, "a50": a50, "a90": a90, "dist": [], "step": map.step}

## The distance once the direction is known: locate()'s kind of samples from there alone.
static func distance(loud: Array, quiet: Array, dir: DVec3, jd: float, draws := 6000, seed := 1) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, "there"])
	var rho2 := 0.0
	for k: Dictionary in loud: rho2 += k.snr * k.snr
	var dist := []
	pixel(loud, quiet, dir, _placed(loud + quiet, jd), draws, rng, dist, 1.0, rho2)
	return dist
