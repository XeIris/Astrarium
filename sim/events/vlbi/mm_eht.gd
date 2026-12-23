class_name MmEht
extends RefCounted

# The whole Event Horizon Telescope pointed at anything: a scan every twenty minutes for the
# next day wherever two stations can see it, the campaign's correlator and its imaging script.
# The stations, their noise and the median air are those of April 2017.

const EVERY := 20.0 / 1440.0
## A CLEAN round costs seconds with a day of baselines; the ring settles well before this many.
const ROUNDS := 10
const STARTS := [30.0, 12.0, 42.0]    # radius of the window and of the first even disc, µas
## Sgr A*'s ring against M87*'s: θ_g 4.8 µas (paper I of 2022) over this model's.
const SGRA_THETA := 4.8
## Gas at Sgr A* goes round in 4 to 30 minutes; one bright side here, once in this many days.
const SGRA_TURN := 17.0 / 1440.0
## How lopsided that makes it (an estimate).
const SGRA_SIDE := 0.5
## Blurring by the gas between: 1.3 mm FWHM along and across position angle 82° (µas).
const SCATTER := [23.5, 12.0, 82.0]

static func scans(c: DVec3, jd: float, secs: float, seed: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var gain := {}
	for key: String in EhtArray.ORDER: gain[key] = maxf(1.0 + rng.randfn(0.0, EhtArray.STATIONS[key].gain), 0.3)
	var out := []
	for k in 72:
		var at := jd + k * EVERY
		var e := EhtArray.earth(at)
		var on := {}
		for key: String in EhtArray.ORDER:
			var st: Dictionary = EhtArray.STATIONS[key]
			var el: float = EhtArray.azel(key, e, c)[1]
			if el < float(st.min_el): continue
			var tau: float = EhtArray.TAU_REF[key]
			on[key] = {"el": el, "tau": tau, "sefd": float(st.sefd) * EhtArray.tsys_ratio(key, tau, el), "gain": gain[key] * maxf(1.0 - absf(rng.randfn(0.0, float(st.loss) * 0.6)), 0.15)}
		if on.size() >= 2: out.append({"jd": at, "t": (at - jd) * 86400.0, "secs": secs, "on": on})
	return out

## Half the pixels of an image twice as sharp, each the sum of four.
static func _halved(e: PackedFloat64Array, n: int) -> PackedFloat64Array:
	var out := PackedFloat64Array(); out.resize(n * n / 4)
	for j in n:
		for i in n: out[(j / 2) * (n / 2) + i / 2] += e[j * n + i]
	return out

## True visibilities on the baselines `d`.
static func visibilities(req: Dictionary, sc: Array, d: Dictionary) -> PackedFloat64Array:
	var m: int = d.u.size()
	var vis := PackedFloat64Array(); vis.resize(m * 2)
	if req.core == "M87":
		return VlbiMap.transform(M87Image.on_day(float(req.jd) - 2457844.5 + 1.0), M87Image.N, M87Image.PIXEL, d.u, d.v)
	if req.core == "Sgr A*":
		var b := M87Image.basis()
		var px := 2.0 * M87Image.PIXEL * SGRA_THETA / M87Image.theta_g()
		var t := []
		for k in ["c0", "c1", "s1"]: t.append(VlbiMap.transform(_halved(b[k], M87Image.N), M87Image.N / 2, px, d.u, d.v))
		var pa := deg_to_rad(SCATTER[2])
		var norm := []
		for k in ["c0", "c1", "s1"]:
			var s := 0.0
			for v in (b[k] as PackedFloat64Array): s += v
			norm.append(s)
		for q in m:
			var az: float = TAU * float(sc[d.scan[q]].t) / 86400.0 / SGRA_TURN
			var c := SGRA_SIDE * cos(az)
			var s := SGRA_SIDE * sin(az)
			var along: float = d.u[q] * sin(pa) + d.v[q] * cos(pa)
			var over: float = d.u[q] * cos(pa) - d.v[q] * sin(pa)
			var blur := exp(-pow(PI * VlbiMap.UAS, 2.0) / MmSky.FLAT * (pow(along * float(SCATTER[0]), 2.0) + pow(over * float(SCATTER[1]), 2.0)))
			var k: float = float(MmSky.COMPACT["Sgr A*"].compact) * blur / (norm[0] + c * norm[1] + s * norm[2])
			for h in 2: vis[q * 2 + h] = k * (t[0][q * 2 + h] + c * t[1][q * 2 + h] + s * t[2][q * 2 + h])
		return vis
	if req.core != "":
		var src: Dictionary = MmSky.COMPACT[req.core]
		var kx := pow(PI * float(src.core) * VlbiMap.UAS, 2.0) / MmSky.FLAT
		for q in m: vis[q * 2] = float(src.compact) * exp(-kx * (d.u[q] * d.u[q] + d.v[q] * d.v[q]))
		return vis
	for p: Dictionary in req.parts:
		if Vector2(p.e, p.n).length() > maxf(float(p.get("r", 0.0)), float(p.get("fwhm", 0.0))) + 0.01: continue
		for q in m:
			var b := sqrt(d.u[q] * d.u[q] + d.v[q] * d.v[q]) * MmSky.AS
			if p.has("r"): vis[q * 2] += float(p.jy) * MmSky.jinc(TAU * b * float(p.r))
			else: vis[q * 2] += float(p.jy) * exp(-pow(PI * b * float(p.fwhm), 2.0) / MmSky.FLAT)
	return vis

static func observe(req: Dictionary) -> Dictionary:
	var sc := scans(req.dir, req.jd, req.exposure, req.seed)
	var d := VlbiSim.baselines(sc, req.dir)
	var src: Dictionary = MmSky.COMPACT.get(req.core, {})
	d = VlbiSim.corrupt(sc, d, visibilities(req, sc, d), float(src.get("jy", 0.0)) - float(src.get("compact", 0.0)), int(req.seed) + 1)
	var far := 0
	var pairs := {}
	var near := {}
	var longest := 0.0
	for q in d.u.size():
		# A fringe is only believed where it stands clear of the noise by itself.
		if d.flag[q] == 1 or Vector2(d.re[q], d.im[q]).length() < VlbiSim.DETECT * d.sig[q]: continue
		var a: String = EhtArray.ORDER[d.a[q]]
		var b: String = EhtArray.ORDER[d.b[q]]
		if EhtArray.TWINS.get(a, "") == b:
			near[a + b] = true
			continue
		far += 1
		pairs[a + b] = true
		longest = maxf(longest, sqrt(d.u[q] * d.u[q] + d.v[q] * d.v[q]))
	var out := {"scans": sc.size(), "far": far, "pairs": pairs.size(), "near": near.keys(), "longest": longest, "map": PackedFloat64Array(), "ring": {}}
	# Closing the loops takes three stations at a time, for many scans.
	if far < 30 or pairs.size() < 3 or src.is_empty(): return out
	# The script stops at 0.6 Jy: the published compact flux sets the scale, as the campaign's did.
	var k: float = VlbiClean.FLUX / float(src.compact)
	for q in d.u.size():
		d.re[q] *= k
		d.im[q] *= k
		d.sig[q] *= k
	# A start as wide as a ring makes two spots of one, and a narrow one spoils a ring: try both,
	# and let the closure phases, which no station can spoil, say which image to keep.
	var best := INF
	for r0: float in STARTS:
		var im := VlbiClean.new(d, sc.size())
		im.set_window([[0.0, 0.0, r0]])
		for r in ROUNDS: im.round_of(r * VlbiClean.ROUNDS / ROUNDS)
		var chi := im.closure_chi2()
		out["chi%d" % int(r0)] = chi
		if chi >= best: continue
		best = chi
		out.map = im.restored()
	out.ring = VlbiMap.ring(out.map, VlbiClean.N, VlbiClean.PIXEL)
	return out
