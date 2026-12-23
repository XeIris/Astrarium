class_name KnOrbit
extends RefCounted

# The neutron stars' orbit for drawing, from the waveform's phase: when each frequency passes, and how
# far the pair has turned by then. The two minutes in the detectors' band are thousands of turns, too long for GwBinary's
# sampled wave. Past the waveform's last frequency, where the stars touch, it keeps that rate.

const F0 := 15.0
const N := 900

var wave: GwWaveform
var _t := PackedFloat64Array()
var _f := PackedFloat64Array()
var _phi := PackedFloat64Array()

func _init(w: GwWaveform) -> void:
	wave = w
	var phi := 0.0
	for i in N:
		var f := F0 * pow(w.f_end / F0, float(i) / (N - 1))
		var t := w.time_of(f)
		# The phase's expansion turns back on itself in the last orbit.
		if i > 0 and t <= _t[-1]: break
		if i > 0: phi += PI * 0.5 * (f + _f[-1]) * (t - _t[-1])
		_t.append(t)
		_f.append(f)
		_phi.append(phi)
	# The last contact is the merger.
	var end := _t[-1]
	for i in _t.size(): _t[i] -= end

## The wave's frequency (Hz) at `t` s from the merger; the stars go round half as often.
func frequency(t: float) -> float:
	var i := clampi(_t.bsearch(t), 1, _t.size() - 1)
	return lerpf(_f[i - 1], _f[i], clampf((t - _t[i - 1]) / (_t[i] - _t[i - 1]), 0.0, 1.0))

func angle(t: float) -> float:
	var i := clampi(_t.bsearch(t), 1, _t.size() - 1)
	var h := _t[i] - _t[i - 1]
	var u := clampf((t - _t[i - 1]) / h, 0.0, 1.0)
	# The frequency runs straight between two rows, so the angle is its square.
	return _phi[i - 1] + PI * h * (_f[i - 1] * u + 0.5 * (_f[i] - _f[i - 1]) * u * u)
