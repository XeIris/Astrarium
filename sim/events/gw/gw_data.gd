class_name GwData
extends RefCounted

# A network's recorded strain: noise, glitches and the signals passing through, for any
# stretch at any time. Times are seconds from the event's reference instant (the arrival at
# Earth's centre). Nothing is stored but the signals' waveforms: strain() makes the samples asked for,
# the same ones each time, and is safe on workers once the signals are added.

var observing := "O1"
var seed := 1
var day := 0.0           # JD at 0h UTC of the reference's day
var sec := 0.0           # UTC seconds into it
var gps := 0             # whole GPS second before the reference…
var frac := 0.0          # …and the rest
var dets: Array = []
var signals: Array = []  # what add_signal() was given, with `response` per detector
## Known glitches: {det, …} rows for GwNoise.add_glitch, `t` from the reference.
var glitches: Array = []
var with_blips := true
var with_noise := true
var _lock := Mutex.new()

func _init(jd_day: float, seconds: float, run_: String, detectors: Array, s: int) -> void:
	day = jd_day
	sec = seconds
	observing = run_
	dets = detectors
	seed = s
	var g := GwDetector.gps(day, sec)
	gps = floori(g + 1e-7)
	# From the seconds of the day, which hold more digits than a GPS time does.
	frac = fposmod(sec, 1.0)

func jd(t := 0.0) -> float:
	return day + (sec + t) / 86400.0

func key(det: String) -> String:
	return GwNoise.key(det, observing)

## A source: `w` at `dir` (J2000), {psi, cosi, phi, mpc, t}: t is the arrival at Earth's centre.
## Earth's turn during the signal is left out (0.4° in a neutron-star binary's 100 s).
func add_signal(w: GwWaveform, dir: DVec3, o: Dictionary, f_low := 15.0) -> Dictionary:
	var t := float(o.get("t", 0.0))
	var f := GwDetector.frame(jd(t))
	var s := {"wave": w, "dir": dir, "t": t, "mpc": float(o.mpc), "cosi": float(o.get("cosi", 1.0)), "psi": float(o.get("psi", 0.0)),
		"phi": float(o.get("phi", 0.0)), "f_low": f_low, "response": {}, "made": {}}
	for d: String in dets:
		var p := GwDetector.placed(d, f)
		var r := GwDetector.pattern(p, dir, s.psi)
		s.response[d] = {"fp": r[0], "fx": r[1], "delay": GwDetector.delay(p, dir), "k": GwWaveform.project(r[0], r[1], s.cosi, s.phi)}
	signals.append(s)
	return s

## h̃ of a signal at a detector on bins of `df`, with its arrival `t` s into the stretch.
static func projected(s: Dictionary, det: String, df: float, n: int, t: float) -> Array:
	var z: Array = (s.wave as GwWaveform).tilde(df, n, s.mpc, t, s.f_low, 0.2 * s.f_low)
	var k: Array = s.response[det].k
	var re: PackedFloat64Array = z[0]
	var im: PackedFloat64Array = z[1]
	for i in n:
		var a := re[i]
		re[i] = k[0] * a - k[1] * im[i]
		im[i] = k[0] * im[i] + k[1] * a
	return [re, im]

func _signal(s: Dictionary, det: String, fs: float) -> Dictionary:
	var id := "%s@%d" % [det, int(fs)]
	_lock.lock()
	var got: Dictionary = s.made.get(id, {})
	if got.is_empty():
		var w: GwWaveform = s.wave
		var before := -w.time_of(s.f_low) + 0.5
		var n := GwDsp.pow2(ceili((before + 1.0) * fs))
		# Its first sample falls on the data's own grid; the rest of a sample is in the phase.
		var arrive: float = s.t + s.response[det].delay + frac
		var first := floori((arrive + 1.0) * fs) - n
		var z := projected(s, det, fs / n, n / 2 + 1, arrive - first / fs)
		got = {"first": first, "x": GwDsp.series(z[0], z[1], n, fs)}
		s.made[id] = got
	_lock.unlock()
	return got

## Index of the sample at or just before `t`, counted from the GPS second `gps`.
func index(t: float, fs: float) -> int:
	return floori((t + frac) * fs + 1e-6)

func time(i: int, fs: float) -> float:
	return i / fs - frac

## `n` samples from the one at or before `t0`: {x, t0 (the first sample's own time)}.
func strain(det: String, t0: float, n: int, fs: float) -> Dictionary:
	var a := index(t0, fs)
	var x := PackedFloat64Array()
	if with_noise: x = GwNoise.stretch(det, observing, seed, gps, a, n, fs)
	else: x.resize(n)
	add_signals(x, det, a, fs)
	var from := time(a, fs)
	for g: Dictionary in glitches:
		if g.det == det: GwNoise.add_glitch(x, from, fs, g, key(det))
	if with_blips:
		for g: Dictionary in blips(det, from - 0.2, from + n / fs + 0.2): GwNoise.add_glitch(x, from, fs, g, key(det))
	return {"x": x, "t0": from}

func add_signals(x: PackedFloat64Array, det: String, a: int, fs: float) -> void:
	var n := x.size()
	for s: Dictionary in signals:
		var m := _signal(s, det, fs)
		var y: PackedFloat64Array = m.x
		var o := int(m.first) - a
		for i in range(maxi(o, 0), mini(o + y.size(), n)): x[i] += y[i - o]

## The random blips in a stretch, `t` from the reference.
func blips(det: String, t0: float, t1: float) -> Array:
	var out := GwNoise.blips(det, observing, seed, gps + frac + t0, gps + frac + t1)
	for g: Dictionary in out: g.t = (g.t - gps) - frac
	return out

## A signal's true matched-filter SNR in a detector's published noise (no luck in it).
func expected_snr(s: Dictionary, det: String, f_low := 20.0) -> float:
	var df := 0.25
	var n := int(minf((s.wave as GwWaveform).f_end, 2000.0) / df)
	return GwDsp.sigma(projected(s, det, df, n, 0.0), GwNoise.psd(key(det), df, n), df, int(f_low / df), n - 1)
