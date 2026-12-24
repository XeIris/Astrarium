class_name GwInstruments
extends RefCounted

# LIGO's two detectors and Virgo for the Observatory's desk: a stretch of whitened strain round the desk's date as a
# picture, and what the network makes of it. A test binary of any masses and distance can be put into the data at the
# desk's target. docs/physics/gravitational-waves.md#free-play.

const PATH := "res://sim/events/gw/gw_instruments.gd"
## The same date reads the same noise.
const SEED := 20150914
const LO := 20.0
const HI := 500.0
## [observing run, from, to (y, m, d), detectors]. Virgo joined on 1 August 2017.
const RUNS := [["O1", [2015, 9, 12], [2016, 1, 19], ["H1", "L1"]], ["O2", [2016, 11, 30], [2017, 8, 1], ["H1", "L1"]], ["O2", [2017, 8, 1], [2017, 8, 26], ["H1", "L1", "V1"]]]
## What was in the sky: published sources, in detector-frame masses (docs/physics/gravitational-waves.md).
const HEARD := [
	{"name": "GW150914", "date": [2015, 9, 14], "s": 35445.408, "m1": 38.9, "m2": 31.6, "ra": 1.95, "dec": -1.27, "iota": 143.0, "mpc": 470.0, "psi": 0.82, "phi": 1.0},
	{"name": "GW170817", "date": [2017, 8, 17], "s": 45664.43, "m1": 1.475, "m2": 1.283, "ra": 3.44616, "dec": -0.40808, "iota": 152.0, "mpc": 40.0, "psi": 0.4, "phi": 0.0},
]
## Two sites past this, and this together, count as heard: the desk's own rule, near where time slides run out.
const EACH := 5.0
const BOTH := 10.0

static func _row(det: String, site: String, name: String, note: String) -> Dictionary:
	return {"kind": "gw", "backend": PATH, "det": det, "site": site, "part": 0, "name": name, "telescope": name, "min_alt": -90.0, "az_rate": 1e6, "el_rate": 1e6, "pixel": 1.0, "note": note,
		"filters": {"plain": {"name": "The observing runs", "note": "Made for this desk: noise like the detector's own, with GW150914 and GW170817 at their times. The runs' other events are not in it."},
			"add": {"name": "Add a test binary", "note": "A pair merging in the target's direction at the desk's time. Its tilt is drawn afresh each time."}}, "filter0": "plain"}

static var INSTRUMENTS := {
	"ligo_h": _row("H1", "hanford", "LIGO Hanford", "Two 4 km arms. It hears the whole sky at once and cannot be pointed. The exposure is how much time the picture shows."),
	"ligo_l": _row("L1", "livingston", "LIGO Livingston", "Two 4 km arms, 3000 km from Hanford. The exposure is how much time the picture shows."),
	"virgo": _row("V1", "cascina", "Virgo", "Two 3 km arms. It joined the two LIGO detectors on 1 August 2017."),
}
const ORDER := ["ligo_h", "ligo_l", "virgo"]

## Nothing is ever below the horizon for these.
static func reach(_r: Dictionary, _alt: float, _sun_alt: float, _sun_angle: float) -> Dictionary:
	return {"ok": true, "why": ""}

## The desk's line under the target.
static func about(desk: ObservatoryInstruments) -> String:
	var d = desk.target_dir()
	if d == null: return ""
	var p := GwDetector.pattern(GwDetector.placed(desk.row().det, GwDetector.frame(desk.obs.civil())), d, 0.0)
	return "It hears %d%% as well in this direction as straight overhead, through the Earth or not." % roundi(100.0 * sqrt(p[0] * p[0] + p[1] * p[1]))

static func _jd(d: Array) -> float:
	return Observatory.julian_day(d[0], d[1], d[2])

static func request(desk: ObservatoryInstruments, _status: Dictionary, seed: int) -> Variant:
	var r := desk.row()
	var jd: float = desk.obs.civil()
	var on := []
	for q: Array in RUNS:
		if jd >= _jd(q[1]) and jd < _jd(q[2]): on = q
	if on.is_empty(): return "No data on this date. The first observing run was September 2015 to January 2016, the second December 2016 to August 2017. Try 2015-09-14 09:50:45."
	if not r.det in on[3]: return "Virgo joined on 1 August 2017, for the last weeks of the second run."
	return {"det": r.det, "name": r.name, "jd": jd, "run": on[0], "dets": on[3], "len": clampf(desk.exposure, 0.4, 32.0), "add": r.filter == "add", "binary": desk.binary.duplicate(),
		"dir": desk.target_dir(), "target": String(desk.target.name), "seed": seed, "stamp": "%s UTC" % TimeScales.stamp(jd + 1e-8)}

static func _wave(m1: float, m2: float) -> GwWaveform:
	return GwWaveform.bns(m1, m2, 300.0, 300.0) if maxf(m1, m2) < 3.0 else GwWaveform.bbh(m1, m2)

static func expose(r: Dictionary) -> Dictionary:
	var day := floorf(float(r.jd) - 0.5) + 0.5
	var data := GwData.new(day, (float(r.jd) - day) * 86400.0, r.run, r.dets, SEED)
	for h: Dictionary in HEARD:
		var t: float = (_jd(h.date) - day) * 86400.0 + h.s - data.sec
		if absf(t) < 400.0: data.add_signal(_wave(h.m1, h.m2), EarthFrame.radec_vec(h.ra, h.dec), {"psi": h.psi, "phi": h.phi, "cosi": cos(deg_to_rad(h.iota)), "mpc": h.mpc, "t": t}, 15.0 if h.m1 > 3.0 else 24.0)
	var lines := ["%s · %s" % [r.name, r.stamp]]
	var len: float = r.len
	var own: GwWaveform = null
	if r.add:
		var z := GwSky.redshift(r.binary.mpc)
		own = _wave(maxf(r.binary.m1, r.binary.m2) * (1.0 + z), minf(r.binary.m1, r.binary.m2) * (1.0 + z))
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([r.seed, "tilt"])
		var c := rng.randf_range(-1.0, 1.0)
		data.add_signal(own, r.dir, {"psi": rng.randf() * PI, "phi": rng.randf() * TAU, "cosi": c, "mpc": r.binary.mpc}, 15.0 if own.m1 > 3.0 else 24.0)
		lines.append("Added: %s + %s M☉ at %d Mpc, orbit tilted %d°" % [_mass(r.binary.m1), _mass(r.binary.m2), roundi(r.binary.mpc), roundi(rad_to_deg(acos(c)))])
	lines.append_array(_judge(data, r, own))
	if own != null:
		var far := []
		for d: String in r.dets: far.append("%s %d" % [GwDetector.DET[d].site.capitalize(), roundi(GwNoise.horizon(data.key(d), own) / 10.0) * 10])
		lines.append("Straight overhead and face-on it reaches SNR 8 at (Mpc): %s" % ", ".join(far))
	return {"image": _picture(data, r.det, len), "field": 0.0, "kind": "gw", "instrument": r.name, "target": r.target, "exposure": len, "stamp": r.stamp, "text": "\n".join(lines)}

static func _mass(m: float) -> String:
	return "%.1f" % m if m < 10.0 else "%.0f" % m

static func _pair(mc: float) -> GwWaveform:
	var m := GwWaveform.masses(mc, 0.8)
	return GwWaveform.bbh(m[0], m[1])

## By the plain SNR: a loud signal under a poor template should draw the search towards it.
static func _louder(a: Dictionary, b: Dictionary) -> Dictionary:
	return b if a.is_empty() or b.raw > a.raw else a

static func _try(data: GwData, r: Dictionary, w: GwWaveform, half: float, ready: Dictionary) -> Dictionary:
	var light := w.m1 < 3.0
	# A neutron-star pair is in band for most of a minute before the end.
	var span := maxf(float(GwDsp.pow2(ceili(2.0 * half + (40.0 if light else 3.0)))), 4.0)
	if not ready.has(light):
		ready[light] = r.dets.map(func(d): return GwSearch.prepare(data, {"det": d, "t": half + 1.0 - span * 0.5, "span": span, "noise": 64.0, "fs": 1024.0, "lo": 30.0 if light else LO, "hi": HI}))
	var p: Array = ready[light]
	# One template serves every site, read out no faster than the band needs.
	var h := w.tilde(p[0].df, int(p[0].k1) + 1, 1.0, 0.0, maxf(p[0].k0 * p[0].df, 15.0))
	var f := p.map(func(q): return GwSearch.filter_with(q, h, GwDsp.pow2(int(q.k1) + 1)))
	var k := GwSearch.coincident(p[0], f[0], p[1], f[1], -half, half)
	if p.size() > 2: k.append(GwSearch.loudest(p[2], f[2], k[1].t - 0.03, k[1].t + 0.03))
	var net := 0.0
	var raw := 0.0
	for q: Dictionary in k:
		net += pow(GwDsp.reweighted(q.snr, q.chi), 2.0)
		raw += q.snr * q.snr
	return {"net": net, "raw": raw, "k": k, "wave": w}

## What the sites say together: the added binary's own waveform, or the best of a handful.
static func _judge(data: GwData, r: Dictionary, own: GwWaveform) -> Array:
	var len: float = r.len
	var half := 0.1 if own != null else len * 0.5
	var ready := {}
	var top := {}
	if own != null: top = _try(data, r, own, half, ready)
	else:
		for mc: float in [6.0, 8.0, 10.6, 14.0, 18.7, 25.0, 33.0, 44.0, 58.0]: top = _louder(top, _try(data, r, _pair(mc), half, ready))
		# A template a tenth off in mass fits so badly that χ² calls a loud signal a glitch: close in on the best.
		for step: float in [0.12, 0.05, 0.02]:
			var mid: float = top.wave.mchirp
			for k: float in [-1.0, 1.0]: top = _louder(top, _try(data, r, _pair(mid * (1.0 + k * step)), half, ready))
		top = _louder(top, _try(data, r, GwWaveform.bns(1.475, 1.283, 300.0, 300.0), half, ready))
	var out := []
	var says := []
	var past := 0
	for i in r.dets.size():
		var v := GwDsp.reweighted(top.k[i].snr, top.k[i].chi)
		if v >= EACH: past += 1
		says.append("%s %.1f" % [GwDetector.DET[r.dets[i]].site.capitalize(), v])
	out.append("SNR %s, together %.1f" % [", ".join(says), sqrt(top.net)])
	var heard: bool = past >= 2 and sqrt(top.net) >= BOTH
	if own != null: out.append("The network hears it." if heard else "Too faint: noise does as well.")
	elif heard: out.append("A pair merged at %+.2f s, chirp mass near %s M☉ as received" % [top.k[0].t, _mass(top.wave.mchirp)])
	else: out.append("Nothing here that noise does not do by itself.")
	return out

## The time–frequency map over its trace, 256 × 256.
static func _picture(data: GwData, det: String, len: float) -> Image:
	var t0 := -len * 0.5
	var psd := GwPicture.noise(data, det, 0.0, 64.0, INF, GwPicture.plan(len).fs)
	var w := GwPicture.window(data, det, t0, len, {"lo": LO, "hi": HI, "white": true, "notch": false}, psd, {})
	var out := Image.create_empty(256, 256, false, Image.FORMAT_RGB8)
	out.fill(Color(0.02, 0.03, 0.05))
	var map: Image = w.img.duplicate()
	map.convert(Image.FORMAT_RGB8)
	map.resize(256, 176, Image.INTERPOLATE_BILINEAR)
	out.blit_rect(map, Rect2i(0, 0, 256, 176), Vector2i.ZERO)
	var x: PackedFloat64Array = w.x
	var top: float = 4.0 * w.rms
	for v in x: top = maxf(top, absf(v))
	var last := -1
	for c in 256:
		var a := int((t0 + len * c / 256.0 - w.x0) / w.dt)
		var b := int((t0 + len * (c + 1) / 256.0 - w.x0) / w.dt) + 1
		var lo := INF
		var hi := -INF
		for i in range(maxi(a, 0), mini(b, x.size())):
			lo = minf(lo, x[i])
			hi = maxf(hi, x[i])
		if hi < lo: continue
		for y in range(clampi(217 - int(hi / top * 36.0), 180, 254), clampi(217 - int(lo / top * 36.0), 180, 254) + 1): out.set_pixel(c, y, GwDetector.DET[det].col)
	return out
