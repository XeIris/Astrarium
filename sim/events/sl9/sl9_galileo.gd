class_name Sl9Galileo
extends RefCounted

# What Galileo recorded of the flashes: its photometers' two channels and its camera's frames,
# with a tape that fills and a link of ten bits a second. Times are on the event's clock (as
# received at Earth), though Galileo itself saw everything half an hour earlier.
# docs/physics/sl9.md marks which of these numbers are published.

const TAPE_BITS := 8.0e8
## Ten bits a second for a tracking pass of eight hours a day.
const LINK_DAY := 10.0 * 8.0 * 3600.0
## The camera fills the tape a full 800 × 800 frame at a time; only the part with Jupiter is sent.
const FRAME_S := 7.0 / 3.0
const CAM_TAPE := 800.0 * 800.0 * 8.0 / FRAME_S
const CAM_W := 64
const CAM_LINK := CAM_W * CAM_W * 8.0 / FRAME_S
const PHOT_BITS := 7680.0
const PHOT_DT := 0.25
## A quick look sends one sample or frame in this many.
const COARSE := {"phot": 16, "camera": 5}
## Photometer channels, m, with their noise as a share of Jupiter's own light (estimates).
const BANDS := [292e-9, 945e-9]
const NOISE := [0.010, 0.0025]
const JUPITER_IF := [0.25, 0.45]
const PHASE := 0.55     # Jupiter's brightness at Galileo's 51° against full (Marker.planet_v)

## Tape a recording needs, bits.
static func tape(kind: String, seconds: float) -> float:
	return seconds * (CAM_TAPE if kind == "camera" else PHOT_BITS)

## Days of downlink for a stretch.
static func link_days(kind: String, seconds: float, coarse: bool) -> float:
	return seconds * (CAM_LINK if kind == "camera" else PHOT_BITS) / LINK_DAY / (float(COARSE[kind]) if coarse else 1.0)

## {au from Jupiter, o (Jupiter → Galileo, GCRS), s, dir} at clock `t`.
static func place(t: float) -> Dictionary:
	var tdb := Sl9Data.tdb_of_clock(t)
	var c := (tdb - EarthFrame.J2000) / 36525.0
	var jup := DVec3.from_array(Presets.elements_state(4.0 * PI * PI, Presets.SOLAR_ELEMENTS.Jupiter, c).pos)
	var rel := SpaceVantage.galileo(tdb).sub(jup)
	return {"au": rel.length(), "o": EarthFrame.from_scene(rel).normalized(), "s": EarthFrame.from_scene(jup.scaled(-1.0)).normalized(), "sun_au": jup.length(), "tdb": tdb}

## W/m²/nm from a glowing disc `d` km across at `temp` K, `km` away, at wavelength `lam`.
static func glow_flux(temp: float, d: float, km: float, lam: float) -> float:
	var x := 0.0143877 / (lam * temp)
	if x > 200.0: return 0.0
	return 1.191043e-16 / pow(lam, 5.0) / (exp(x) - 1.0) * PI * 0.25 * d * d / (km * km) * 1e-9

## Jupiter's own light at Galileo in photometer channel `c`, W/m²/nm.
static func jupiter_flux(c: int, au: float, sun_au: float) -> float:
	var sun: float = BodyColour._at(BodyColour.SUN, BANDS[c] * 1e9) / (sun_au * sun_au)
	return sun * JUPITER_IF[c] * PHASE * pow(Sl9Data.RE / (au * JupiterGeom.AU_KM), 2.0)

## The photometers' record from `t0` to `t1`: {t, uv, ir} above Jupiter's steady light, with
## {uv_s, ir_s} their noise, W/m²/nm.
static func photometry(t0: float, t1: float, run_seed: int, every := 1) -> Dictionary:
	var p := place(t0)
	var km: float = float(p.au) * JupiterGeom.AU_KM
	var rng := RandomNumberGenerator.new()
	var base := [jupiter_flux(0, p.au, p.sun_au), jupiter_flux(1, p.au, p.sun_au)]
	var out := {"t": PackedFloat64Array(), "uv": PackedFloat64Array(), "ir": PackedFloat64Array(), "uv_s": base[0] * NOISE[0], "ir_s": base[1] * NOISE[1],
		"uv_j": base[0], "ir_j": base[1], "km": km, "kind": "phot"}
	var i := floori(t0 / PHOT_DT)
	while i * PHOT_DT < t1:
		if posmod(i, every) == 0:
			var t := (i + 0.5) * PHOT_DT
			# Each sample's noise is its own, so a quick look and the full playback agree.
			rng.seed = hash([run_seed, "phot", i])
			var f := [0.0, 0.0]
			for key: String in Sl9Data.order():
				var g := Sl9Data.frag(key)
				if t - float(g.t) < -7.0 or t - float(g.t) > 210.0: continue
				for m in 4:
					var h := Sl9Plume.glow(g, t - float(g.t) + (m - 1.5) * PHOT_DT * 0.25)
					if h.is_empty(): continue
					for c in 2: f[c] += glow_flux(h.temp, h.d, km, BANDS[c]) * 0.25
			out.t.append(t)
			out.uv.append(f[0] + rng.randfn(0.0, out.uv_s))
			out.ir.append(f[1] + rng.randfn(0.0, out.ir_s))
		i += 1
	return out

## The camera's frames from `t0` to `t1`, one every 2⅓ s (or `every`-th): [{t, frame}].
static func pictures(t0: float, t1: float, filt: String, texp: float, run_seed: int, every := 1) -> Array:
	var out := []
	var row := Telescopes.with_filter(Telescopes.INSTRUMENTS.ssi, filt)
	var i := ceili(t0 / FRAME_S)
	while i * FRAME_S < t1:
		if posmod(i, every) == 0:
			var t := i * FRAME_S
			var p := place(t)
			var km: float = float(p.au) * JupiterGeom.AU_KM
			var alpha := rad_to_deg(acos(clampf((p.o as DVec3).dot(p.s), -1.0, 1.0)))
			var v: float = Marker.planet_v("Jupiter", alpha) + 5.0 * U.log10(float(p.au) * float(p.sun_au))
			var dir := (p.o as DVec3).scaled(-1.0)
			var f := Imager.expose({"row": row, "centre": dir, "x": 1.0, "k_v": 0.0, "sky_v": 23.0, "seeing": 0.0, "exposure": texp, "w": CAM_W, "seed": hash([run_seed, "ssi", i]),
				"year": 1994.5, "tdb": p.tdb, "jd": Sl9Data.epoch_jd() + t / 86400.0, "bodies": [{"name": "Jupiter", "dir": dir, "radius": 69911.0 / km, "o": p.o, "to_sun": p.s, "v": v}],
				"target_v": NAN, "extended": true, "stars": []})
			f.t = t
			f.texp = texp
			f.filter = filt
			out.append(f)
		i += 1
	return out

## The flash's light in each frame as a share of all Jupiter's, by a 5 × 5 px box where the
## brightest change is, against the first frame: {t, share, sigma, at}.
static func light_curve(frames: Array) -> Dictionary:
	var out := {"t": PackedFloat64Array(), "share": PackedFloat64Array(), "sigma": 0.0, "at": Vector2i(-1, -1)}
	if frames.size() < 3: return out
	var ref: PackedFloat32Array = frames[0].e
	var w: int = frames[0].w
	var total := 0.0
	for v in ref: total += v
	var top := 0.0
	for f: Dictionary in frames:
		var e: PackedFloat32Array = f.e
		for i in e.size():
			if e[i] - ref[i] > top:
				top = e[i] - ref[i]
				out.at = Vector2i(i % w, i / w)
	var at: Vector2i = out.at
	var var_sum := 0.0
	for f: Dictionary in frames:
		var e: PackedFloat32Array = f.e
		var s := 0.0
		var_sum = 0.0
		for j in range(maxi(at.y - 2, 0), mini(at.y + 3, w)):
			for i in range(maxi(at.x - 2, 0), mini(at.x + 3, w)):
				s += e[j * w + i] - ref[j * w + i]
				var_sum += 2.0 * (maxf(ref[j * w + i], 0.0) + float(f.read) * float(f.read))
		out.t.append(f.t)
		out.share.append(s / total)
	out.sigma = sqrt(var_sum) / total
	return out

## When a camera's light curve jumps most, half way between two frames, or NAN when nothing in it stands out.
## Light seen before that is the fragment's trail.
static func onset(c: Dictionary) -> float:
	var top := 5.0 * float(c.sigma)
	var at := NAN
	for i in range(1, c.share.size()):
		if c.share[i] - c.share[i - 1] > top:
			top = c.share[i] - c.share[i - 1]
			at = 0.5 * (c.t[i] + c.t[i - 1])
	return at

## The temperature at which two channels have this ratio, K.
static func colour_temperature(uv: float, ir: float) -> float:
	var want := uv / ir
	var lo := 1000.0
	var hi := 60000.0
	for i in 50:
		var m := sqrt(lo * hi)
		if glow_flux(m, 1.0, 1.0, BANDS[0]) / glow_flux(m, 1.0, 1.0, BANDS[1]) > want: hi = m
		else: lo = m
	return sqrt(lo * hi)

## Read a flash from a full-rate record: {onset, peak (s), temp, temp_s (K), size, size_s (km), n}
## at the ultraviolet peak, and the run of temperatures and sizes after it. {} if there is none.
static func read_flash(r: Dictionary) -> Dictionary:
	if r.is_empty() or r.kind != "phot" or r.t.size() < 12: return {}
	var ir: PackedFloat64Array = r.ir
	var uv: PackedFloat64Array = r.uv
	var on := -1
	for i in ir.size() - 2:
		if ir[i] > 4.0 * r.ir_s and ir[i + 1] > 4.0 * r.ir_s and ir[i + 2] > 4.0 * r.ir_s:
			on = i
			break
	if on < 0: return {}
	var pk := on
	for i in range(on, mini(on + 60, uv.size())):
		if uv[i] > uv[pk]: pk = i
	if uv[pk] < 5.0 * r.uv_s: return {}
	var rows := []
	for i in range(on, mini(on + 200, ir.size())):
		if uv[i] < 3.0 * r.uv_s or ir[i] < 3.0 * r.ir_s: continue
		var t := colour_temperature(uv[i], ir[i])
		var up := colour_temperature(uv[i] + r.uv_s, ir[i])
		var over := colour_temperature(uv[i], ir[i] + r.ir_s)
		var d := sqrt(ir[i] / glow_flux(t, 1.0, r.km, BANDS[1]))
		var du := sqrt(ir[i] / glow_flux(up, 1.0, r.km, BANDS[1])) - d
		var dx := sqrt((ir[i] + r.ir_s) / glow_flux(over, 1.0, r.km, BANDS[1])) - d
		rows.append({"t": r.t[i], "temp": t, "temp_s": sqrt(pow(up - t, 2.0) + pow(over - t, 2.0)), "size": d, "size_s": sqrt(du * du + dx * dx), "i": i})
	# The light of the five samples round the peak is added up first: averaging their temperatures would favour the
	# cooler ones, whose errors are smaller.
	var su := 0.0; var si := 0.0; var n := 0
	for i in range(maxi(pk - 2, on), mini(pk + 3, uv.size())):
		su += uv[i]; si += ir[i]; n += 1
	var nu: float = r.uv_s * sqrt(float(n))
	var ni: float = r.ir_s * sqrt(float(n))
	if su < 3.0 * nu or si < 3.0 * ni: return {}
	var size := func(u: float, i: float) -> float: return sqrt(i / n / glow_flux(colour_temperature(u, i), 1.0, r.km, BANDS[1]))
	var temp := colour_temperature(su, si)
	var d: float = size.call(su, si)
	return {"onset": r.t[on], "peak": r.t[pk], "temp": temp, "temp_s": sqrt(pow(colour_temperature(su + nu, si) - temp, 2.0) + pow(colour_temperature(su, si + ni) - temp, 2.0)),
		"size": d, "size_s": sqrt(pow(size.call(su + nu, si) - d, 2.0) + pow(size.call(su, si + ni) - d, 2.0)), "n": n, "rows": rows}
