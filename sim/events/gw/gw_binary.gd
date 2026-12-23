class_name GwBinary
extends RefCounted

# The orbit behind a waveform, for drawing: phase and frequency are the wave's own (the orbit turns at half its
# rate), the separation is Kepler's at that frequency, as in Abbott et al. 2016, fig. 2. The last 8 M after the
# peak, where no orbit exists, are a plain fall together. Times are as received; lengths are at the source.
# For black holes: a neutron-star pair's sampled wave is longer than the table and wraps round (use KnOrbit).

const FS := 4096.0
const LEAD := 3.0
const TAIL := 0.2
## The table before the sampled wave starts here (Hz as received).
const F_MIN := 1.0

var wave: GwWaveform
var z := 0.0
## [cos, sin] parts of the strain face-on at 1 Mpc, from −LEAD.
var parts: Array = []
var peak_sep := 0.0
var _ph := PackedFloat64Array()
var _t := PackedFloat64Array()
var _phi := PackedFloat64Array()
var _f := PackedFloat64Array()
var _join := -2.0

func _init(w: GwWaveform, redshift := 0.0) -> void:
	wave = w
	z = redshift
	var n := GwDsp.pow2(int((LEAD + TAIL) * FS) * 2)
	parts = w.series(FS, n, LEAD * FS, 1.0, 9.0)
	var m := int((LEAD + TAIL) * FS)
	for k in 2: parts[k] = (parts[k] as PackedFloat64Array).slice(0, m)
	_ph.resize(m)
	var turn := 0.0
	var was := 0.0
	for i in m:
		var a := atan2(parts[1][i], parts[0][i])
		if i > 0: turn += wrapf(a - was, -PI, PI)
		was = a
		_ph[i] = turn
	if _ph[m / 2] < 0.0:
		for i in m: _ph[i] = -_ph[i]
	peak_sep = GwWaveform.separation(w.mtot, _rate(0.0)) / (1.0 + z)
	# Before that, the frequency-domain phase gives the time at each frequency.
	var f1 := _rate(_join)
	var phi := 0.0
	for i in 301:
		var f := F_MIN * pow(f1 / F_MIN, i / 300.0)
		var t := w.time_of(f)
		if i > 0: phi += PI * (f + _f[-1]) * (t - _t[-1])
		_t.append(t)
		_f.append(f)
		_phi.append(phi)
	var shift := _sampled(_join) - phi
	for i in _phi.size(): _phi[i] += shift

func _sampled(t: float) -> float:
	var x := clampf((t + LEAD) * FS, 0.0, _ph.size() - 1.001)
	return lerpf(_ph[int(x)], _ph[int(x) + 1], x - int(x))

## The wave's frequency (Hz as received) from two cycles' worth of phase, less at the end.
func _rate(t: float) -> float:
	var h := 0.02 if t < -0.3 else 0.002
	return absf(_sampled(t + h) - _sampled(t - h)) / (2.0 * h * TAU)

## The wave's frequency (Hz as received) at `t` s from the peak.
func frequency(t: float) -> float:
	if t >= _join: return _rate(minf(t, 0.01))
	var i := clampi(_t.bsearch(t), 1, _t.size() - 1)
	return lerpf(_f[i - 1], _f[i], clampf((t - _t[i - 1]) / (_t[i] - _t[i - 1]), 0.0, 1.0))

## The orbit's angle (rad).
func angle(t: float) -> float:
	if t >= _join: return 0.5 * _sampled(t)
	var i := clampi(_t.bsearch(t), 1, _t.size() - 1)
	return 0.5 * lerpf(_phi[i - 1], _phi[i], (t - _t[i - 1]) / (_t[i] - _t[i - 1]))

## Seconds as received for light to cross the total mass's own length, GM/c³.
func unit() -> float:
	return wave.ms

## km at the source; 0 once the two are one.
func separation(t: float) -> float:
	if t <= 0.0: return GwWaveform.separation(wave.mtot, frequency(t)) / (1.0 + z)
	var u := t / (8.0 * unit())
	return peak_sep * (1.0 - u * u) if u < 0.92 else 0.0

func merged(t: float) -> bool:
	return t > 0.0 and separation(t) <= 0.0

## The strain at `r` km in the orbit's plane times r, in km: [cos, sin] parts at sample i.
func reach(i: int) -> Vector2:
	# Edge-on, the plus polarisation at half its face-on size.
	var k := 0.5 * 3.0857e19 / (1.0 + z)
	return Vector2(parts[0][i] * k, parts[1][i] * k)
