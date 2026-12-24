class_name MmInstruments
extends RefCounted

# The desk's millimetre telescopes at 1.3 mm: each dish of the Event Horizon Telescope by
# itself, ALMA and the SMA as arrays, and all of them as one. Rows for Telescopes.TABLES and the
# backend that takes their frames. Noise is April 2017's (EhtArray). docs/physics/vlbi.md#free-play.

## Hz in each polarisation for continuum: two sidebands of 4 GHz.
const BAND := 8.0e9
## The air's emission drifts as a dish scans: how much worse than its receiver (an estimate).
const DRIFT := 3.0
const PATH := "res://sim/events/vlbi/mm_instruments.gd"

static func _dish(key: String, site: String, part: int, name: String, short: String, d: float, rate: float, note: String) -> Dictionary:
	var beam := 1.22 * MmSky.LAMBDA / d / MmSky.AS
	return {"kind": "radio", "backend": PATH, "mode": "dish", "station": key, "site": site, "part": part, "name": name, "telescope": short, "d": d, "freq": MmSky.FREQ,
		"bandwidth": BAND, "sefd": EhtArray.STATIONS[key].sefd, "pixel": beam / 3.0, "min_alt": EhtArray.STATIONS[key].min_el, "az_rate": rate, "el_rate": rate * 0.5, "start": 60.0,
		"note": "%s A %.0f″ beam at 1.3 mm, mapping one point at a time." % [note, beam]}

static func _array(key: String, site: String, part: int, name: String, follow: String, d: float, phased: float, pixel: float, note: String) -> Dictionary:
	var out := _dish(key, site, part, name, name, d, 3.0, note)
	out.merge({"mode": "array", "follow": follow, "sefd": float(EhtArray.STATIONS[key].sefd) * phased, "pixel": pixel, "note": note}, true)
	return out

static func _eht() -> Dictionary:
	var out := _dish("alma", "chajnantor", 0, "EHT array", "array", 12.0, 3.0, "")
	out.merge({"mode": "eht", "pixel": 2e-6, "min_alt": 0.0, "start": 240.0, "note": "The Event Horizon Telescope: eight stations as one, in April 2017's air: a scan every 20 minutes for the next 24 hours, each as long as the exposure. It sees only what is brighter than about a billion kelvin."}, true)
	return out

static var INSTRUMENTS := {
	"alma": _array("alma", "chajnantor", 0, "ALMA", "alma", 12.0, 37.0, 0.4, "The 12 m antennas as they stand, joined as one telescope: detail near 1″, and blind to anything smooth."),
	"apex": _dish("apex", "chajnantor", 4, "APEX", "APEX", 12.0, 2.0, "12 m."),
	"iram30": _dish("pv", "picoveleta", 0, "IRAM", "30 m", 30.0, 1.0, "30 m."),
	"lmt": _dish("lmt", "sierranegra", 0, "LMT", "LMT", 32.5, 1.0, "50 m, its inner 32.5 m in use in 2017."),
	"smt": _dish("smt", "mtgraham", 0, "SMT", "SMT", 10.0, 1.0, "10 m."),
	"jcmt": _dish("jcmt", "maunakea", 5, "JCMT", "JCMT", 15.0, 1.0, "15 m."),
	"sma": _array("sma", "maunakea", 6, "SMA", "sma", 6.0, 6.0, 0.8, "Eight 6 m antennas joined as one telescope: detail near 2″, with strong ripples from so few."),
	"spt": _dish("spt", "southpole", 0, "SPT", "SPT", 6.0, 2.0, "10 m, 6 m of it lit by this receiver."),
	"eht": _eht(),
}
const ORDER := ["alma", "apex", "eht", "iram30", "lmt", "smt", "jcmt", "sma", "spt"]

## Day and night are alike to these; the Earth's array only needs two stations to see it.
static func reach(r: Dictionary, alt: float, _sun_alt: float, _sun_angle: float) -> Dictionary:
	if r.mode != "eht" and alt < float(r.min_alt): return {"ok": false, "why": "Below the %s's limit of %d°." % [r.telescope, int(r.min_alt)]}
	return {"ok": true, "why": ""}

static func request(desk: ObservatoryInstruments, st: Dictionary, seed: int):
	var r := desk.row()
	var c: DVec3 = desk.target_dir()
	var n: int = {"pixels": 48, "wide": 96, "full": 144}.get(desk.field, 48)
	# Read here: a worker may not touch the bodies. A planet that is off centre still counts.
	var wide := r.duplicate()
	if r.mode == "eht": wide.pixel = 0.05
	var beam := 1.22 * MmSky.LAMBDA / float(r.d) / MmSky.AS
	var seen := MmSky.parts(c, 1.0 if r.mode == "eht" else maxf(float(r.pixel) * n, beam), EarthFrame.year_of(desk.obs.tt()), desk._bodies(c, wide), desk.target)
	var ratio := EhtArray.tsys_ratio(r.station, EhtArray.TAU_REF[r.station], maxf(float(st.alt), 3.0))
	var req := {"row": r, "dir": c, "n": n, "crop": desk.field == "pixels", "parts": seen.parts, "core": seen.core, "exposure": desk.exposure, "sefd": float(r.sefd) * ratio, "primary": beam,
		"az": deg_to_rad(float(st.az)), "alt": deg_to_rad(float(st.alt)), "lat": deg_to_rad(float(desk.obs.lat)), "jd": desk.obs.civil(), "seed": seed, "target": String(desk.target.name), "stamp": "%s UTC" % TimeScales.stamp(desk.obs.civil())}
	if r.mode == "eht" and MmEht.scans(c, req.jd, 1.0, 1).is_empty(): return "No two stations ever see it at once."
	return req

static func expose(req: Dictionary) -> Dictionary:
	var out: Dictionary = {"dish": _expose_dish, "array": _expose_array, "eht": _expose_eht}[req.row.mode].call(req)
	out.merge({"kind": "mm", "instrument": req.row.name, "target": req.target, "exposure": req.exposure, "stamp": req.stamp})
	out.text = "\n".join(["%s · %s" % [req.row.name, req.target], "%s · %s" % [ObservatoryInstruments._time_text(req.exposure), req.stamp]] + out.lines)
	return out

## Jy per beam at (x, y) ″ from one part through a beam of `b` ″.
static func through(p: Dictionary, b: float, x: float, y: float) -> float:
	var q := Vector2(x - float(p.e), y - float(p.n)).length()
	if not p.has("r") or float(p.r) < 0.4 * b:
		# A small disc blurs as a Gaussian of the same spread.
		var f2 := pow(float(p.fwhm), 2.0) if p.has("fwhm") else 2.0 * log(2.0) * pow(float(p.r), 2.0)
		return float(p.jy) * b * b / (b * b + f2) * exp(-MmSky.FLAT * q * q / (b * b + f2))
	var level: float = float(p.jy) * b * b / (MmSky.FLAT * float(p.r) * float(p.r))
	if float(p.r) > 1.5 * b: return level * _edge((float(p.r) - q) / b)
	# Between the two: the beam summed over the disc.
	var sum := 0.0
	for i in 12:
		var rr: float = float(p.r) * sqrt((i + 0.5) / 12.0)
		for k in 16: sum += exp(-MmSky.FLAT * (q * q + rr * rr - 2.0 * q * rr * cos(TAU * k / 16.0)) / (b * b))
	return float(p.jy) * sum / 192.0

## A straight edge through a Gaussian beam, `x` beamwidths inside it.
static func _edge(x: float) -> float:
	var z := absf(x) * 2.0 * sqrt(log(2.0))
	var t := 1.0 / (1.0 + 0.3275911 * z)
	var tail := 0.5 * exp(-z * z) * t * (0.254829592 + t * (-0.284496736 + t * (1.421413741 + t * (-1.453152027 + t * 1.061405429))))
	return 1.0 - tail if x > 0.0 else tail

static func _expose_dish(req: Dictionary) -> Dictionary:
	var n: int = req.n
	var px: float = req.row.pixel
	var beam: float = req.primary
	var sigma := DRIFT * float(req.sefd) / sqrt(2.0 * BAND * float(req.exposure))
	var rng := RandomNumberGenerator.new()
	rng.seed = req.seed
	var noise := PackedFloat64Array()
	for i in n * n: noise.append(rng.randfn())
	# Neighbouring pixels share a beam, so they share its noise.
	noise = VlbiMap.blur(noise, n, beam / px)
	var sq := 0.0
	for v in noise: sq += v * v
	var k := sigma / sqrt(sq / (n * n))
	var map := PackedFloat64Array(); map.resize(n * n)
	for j in n:
		for i in n:
			var x: float = -(i - n * 0.5) * px
			var y: float = -(j - n * 0.5) * px
			var v := noise[j * n + i] * k
			for p: Dictionary in req.parts: v += through(p, beam, x, y)
			map[j * n + i] = v
	var out := _frame(map, n, px, beam, sigma)
	out.lines.insert(0, "Beam %.0f″ · σ %s per beam" % [beam, ObservatoryInstruments._jy(sigma)])
	return out

static func _expose_array(req: Dictionary) -> Dictionary:
	var o := MmArray.observe(req)
	var n := MmArray.N
	var map: PackedFloat64Array = o.map
	if req.crop:
		var m := n / 2
		var cut := PackedFloat64Array()
		for j in m: cut.append_array(map.slice((j + m / 2) * n + m / 2, (j + m / 2) * n + m / 2 + m))
		map = cut
		n = m
	var out := _frame(map, n, req.row.pixel, o.beam, o.sigma)
	out.lines.insert(0, "%d antennas · beam %.1f″ · σ %s" % [o.count, o.beam, ObservatoryInstruments._jy(o.sigma)])
	out.lines.append("As the baselines give it: light smoother than %.0f″ is missing" % o.largest)
	return out

## The picture of a map and what stands in its middle.
static func _frame(map: PackedFloat64Array, n: int, px: float, beam: float, sigma: float) -> Dictionary:
	var top := 0.0
	var mid := 0.0
	for j in n:
		for i in n:
			var v := map[j * n + i]
			top = maxf(top, v)
			if Vector2(i - n * 0.5, j - n * 0.5).length() * px <= beam: mid = maxf(mid, v)
	var seen := mid > 5.0 * sigma
	var lines := ["Centre %s per beam · SNR %s" % [ObservatoryInstruments._jy(mid), ObservatoryInstruments._num(mid / sigma)] if seen else "Nothing at the centre above 5σ, %s" % ObservatoryInstruments._jy(5.0 * sigma)]
	return {"image": VlbiMap.to_image(map, n, minf(0.0, -1.5 * sigma), maxf(top, 6.0 * sigma)), "field": n * px, "map": map, "n": n, "sigma": sigma, "beam": beam, "peak": mid, "lines": lines}

static func _expose_eht(req: Dictionary) -> Dictionary:
	var o := MmEht.observe(req)
	var n := VlbiClean.N
	var lines := ["%d scans in 24 h · %s" % [o.scans, "fringes on %d baselines between sites" % o.pairs if o.far > 0 else "no fringes between sites"]]
	var map: PackedFloat64Array = o.map
	if map.is_empty():
		map = PackedFloat64Array(); map.resize(n * n)
		var jy := 0.0
		var size := 0.0
		for p: Dictionary in req.parts:
			jy += float(p.jy)
			size = maxf(size, 2.0 * float(p.r) if p.has("r") else float(p.fwhm))
		if req.core != "": lines.append("Too few baselines clear of the noise for an image." if o.far > 0 else "Too short: no baseline stands clear of its noise. Give each scan minutes.")
		elif o.far > 0: lines.append("Too few baselines for an image.")
		elif jy < 0.002: lines.append("Too faint: a baseline needs several mJy from a spot the size of a black hole's shadow.")
		else: lines.append("%s in all, but spread over %s: resolved out. No image." % [ObservatoryInstruments._jy(jy), "%.0f″" % size if size >= 1.0 else "%.1f mas" % (size * 1e3)])
		if not o.near.is_empty(): lines.append("Only stations on the same mountain see it together.")
	else:
		lines.append("Longest %.1f Gλ · beam 20 µas" % (o.longest / 1e9))
		var g: Dictionary = o.ring
		lines.append("A ring %.0f µas across" % g.d if g.get("ok", false) else "No ring shows: too few clean baselines for one" if MmSky.COMPACT[req.core].has("ring") else "No ring: a bright core and no hole")
		if req.core == "Sgr A*": lines.append("It changes in minutes, so this is an average of a moving source.")
		elif not MmSky.COMPACT[req.core].has("ring"): lines.append("Only the core's published size is modelled, not its jet.")
	return {"image": VlbiMap.to_image(map, n, 0.0, NAN if not o.map.is_empty() else 1.0), "field": n * VlbiClean.PIXEL * 1e-6, "map": map, "n": n, "ring": o.ring, "far": o.far, "near": o.near, "pairs": o.pairs, "chi": [o.get("chi30", 0.0), o.get("chi12", 0.0), o.get("chi42", 0.0)], "lines": lines}
