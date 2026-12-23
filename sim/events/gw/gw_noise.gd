class_name GwNoise
extends RefCounted

# Detector noise: measured amplitude spectral densities as small tables, their spectral lines,
# and Gaussian noise coloured by them. Sample j of GPS second g is the same number however a
# stretch is cut and at whatever rate (512–4096 Hz) it is asked for, so data can be made where and when it is
# looked at. Static and safe on workers. Sources and the estimates among these numbers:
# docs/physics/gravitational-waves.md.

## Noise is made in blocks of BLOCK s, half overlapped, that start on multiples of BLOCK/2.
const BLOCK := 16.0
const F_MIN := 0.25

## Broadband floor (Hz, strain/√Hz, …) read off the lines; log–log in between. Measured: the
## O1 curves behind the discovery paper's Fig. 3, and O2 curves of 10 June (H1), 6 August 2017 (L1)
## and the first catalogue's Virgo curve.
const FLOOR := {
	"H1:O1": [
		10, 3.45e-20, 10.5, 1.51e-20, 11, 1.06e-20, 12, 4.89e-21, 13, 4.15e-21, 15, 1.95e-21, 16, 7.67e-22, 17, 5.37e-22, 18, 4.03e-22, 19, 2.07e-22, 20, 1.50e-22, 21, 1.13e-22, 22, 9.47e-23, 23, 8.91e-23,
		24, 1.00e-22, 25, 9.58e-23, 26, 6.18e-23, 27, 5.31e-23, 29, 3.24e-23, 30, 2.98e-23, 31, 2.95e-23, 32, 2.69e-23, 33, 2.38e-23, 34, 2.33e-23, 35, 2.07e-23, 38, 1.81e-23, 40, 1.73e-23, 42, 1.54e-23,
		45, 1.68e-23, 48, 1.42e-23, 50, 1.31e-23, 52, 1.36e-23, 55, 1.24e-23, 58, 1.23e-23, 61, 1.19e-23, 62, 1.08e-23, 65, 1.12e-23, 70, 1.29e-23, 75, 1.31e-23, 80, 1.10e-23, 85, 9.51e-24, 90, 9.88e-24,
		95, 9.02e-24, 100, 9.15e-24, 105, 8.64e-24, 110, 8.35e-24, 115, 8.30e-24, 125, 8.36e-24, 130, 8.26e-24, 140, 8.20e-24, 150, 8.24e-24, 165, 7.78e-24, 175, 8.04e-24, 190, 7.93e-24, 200, 7.97e-24, 220, 7.96e-24,
		235, 8.06e-24, 250, 8.61e-24, 270, 8.27e-24, 290, 8.66e-24, 305, 9.99e-24, 310, 1.44e-23, 320, 1.73e-23, 325, 1.38e-23, 330, 1.19e-23, 335, 1.26e-23, 340, 1.41e-23, 350, 1.88e-23, 360, 1.13e-23, 370, 1.02e-23,
		390, 9.44e-24, 400, 9.96e-24, 430, 9.87e-24, 460, 1.03e-23, 490, 1.07e-23, 510, 1.10e-23, 540, 1.16e-23, 580, 1.20e-23, 610, 1.26e-23, 650, 1.30e-23, 700, 1.37e-23, 760, 1.47e-23, 800, 1.60e-23, 860, 1.63e-23,
		900, 1.70e-23, 950, 1.77e-23, 980, 1.83e-23, 1015, 1.89e-23, 1050, 1.96e-23, 1100, 2.03e-23, 1190, 2.18e-23, 1410, 2.56e-23, 1500, 2.72e-23, 1600, 2.89e-23, 1910, 3.48e-23, 2000, 3.67e-23, 2140, 3.88e-23, 2500, 4.58e-23,
		2640, 4.87e-23, 3000, 5.65e-23, 3140, 6.02e-23, 3910, 7.75e-23, 4010, 8.23e-23],
	"L1:O1": [
		10, 1.71e-20, 11, 3.87e-20, 12, 2.00e-20, 13, 3.06e-20, 14, 1.07e-20, 15, 9.27e-21, 16, 3.39e-21, 17, 1.45e-21, 18, 6.01e-22, 19, 3.75e-22, 20, 2.90e-22, 21, 2.40e-22, 22, 1.68e-22, 23, 1.27e-22,
		24, 1.12e-22, 25, 1.06e-22, 26, 7.58e-23, 27, 6.84e-23, 28, 6.42e-23, 29, 6.04e-23, 31, 5.07e-23, 32, 3.61e-23, 33, 4.20e-23, 34, 3.43e-23, 36, 2.84e-23, 37, 3.33e-23, 38, 2.52e-23, 39, 3.03e-23,
		40, 2.40e-23, 42, 2.14e-23, 45, 1.97e-23, 48, 1.54e-23, 50, 1.56e-23, 52, 1.40e-23, 55, 1.63e-23, 58, 1.79e-23, 61, 1.64e-23, 62, 1.48e-23, 65, 1.76e-23, 70, 1.53e-23, 75, 1.18e-23, 80, 1.12e-23,
		85, 1.16e-23, 90, 9.80e-24, 95, 9.11e-24, 100, 9.14e-24, 105, 8.66e-24, 110, 8.54e-24, 115, 9.94e-24, 121, 8.71e-24, 130, 8.63e-24, 140, 8.61e-24, 150, 8.25e-24, 165, 7.99e-24, 175, 7.84e-24, 190, 7.83e-24,
		200, 7.81e-24, 220, 7.83e-24, 235, 7.91e-24, 250, 7.97e-24, 270, 8.30e-24, 290, 8.21e-24, 310, 8.38e-24, 330, 8.56e-24, 350, 8.75e-24, 370, 8.92e-24, 400, 9.20e-24, 430, 9.53e-24, 460, 9.91e-24, 490, 1.09e-23,
		505, 1.11e-23, 530, 1.07e-23, 580, 1.12e-23, 610, 1.16e-23, 650, 1.22e-23, 700, 1.28e-23, 760, 1.36e-23, 800, 1.43e-23, 860, 1.51e-23, 900, 1.57e-23, 950, 1.64e-23, 1000, 1.72e-23, 1050, 1.79e-23, 1100, 1.87e-23,
		1190, 2.00e-23, 1410, 2.36e-23, 1500, 2.50e-23, 1600, 2.64e-23, 1920, 3.17e-23, 2000, 3.32e-23, 2140, 3.52e-23, 2500, 4.18e-23, 2640, 4.41e-23, 3000, 5.08e-23, 3140, 5.32e-23, 3910, 7.18e-23, 4010, 7.33e-23],
	"H1:O2": [
		10.125, 2.14e-20, 11, 4.32e-21, 12, 3.07e-21, 13, 1.66e-21, 15, 1.05e-21, 16, 7.00e-22, 17, 5.29e-22, 18, 4.38e-22, 19, 3.54e-22, 20, 2.66e-22, 21, 2.20e-22, 22, 1.68e-22, 23, 1.43e-22, 24, 1.40e-22,
		25, 1.14e-22, 26, 7.76e-23, 28, 4.96e-23, 30, 3.79e-23, 32, 2.73e-23, 33, 2.58e-23, 34, 2.63e-23, 35, 2.40e-23, 38, 2.24e-23, 40, 1.78e-23, 42, 1.51e-23, 45, 1.52e-23, 48, 1.29e-23, 50, 1.33e-23,
		55, 1.18e-23, 58, 1.32e-23, 62, 1.27e-23, 65, 1.11e-23, 70, 1.79e-23, 75, 1.19e-23, 80, 1.06e-23, 85, 9.18e-24, 90, 8.56e-24, 95, 9.12e-24, 100, 1.14e-23, 110, 8.54e-24, 125, 7.78e-24, 130, 7.23e-24,
		140, 7.36e-24, 150, 6.97e-24, 160, 7.04e-24, 175, 6.47e-24, 190, 6.73e-24, 200, 6.87e-24, 220, 6.85e-24, 230, 6.63e-24, 250, 7.33e-24, 275, 7.80e-24, 290, 7.12e-24, 305, 7.30e-24, 325, 7.70e-24, 350, 8.15e-24,
		375, 8.63e-24, 400, 9.06e-24, 450, 9.41e-24, 490, 1.02e-23, 520, 9.73e-24, 550, 9.91e-24, 580, 1.18e-23, 620, 1.04e-23, 650, 1.24e-23, 700, 1.40e-23, 720, 1.29e-23, 950, 1.86e-23, 980, 1.82e-23, 1050, 2.15e-23,
		1100, 2.18e-23, 1200, 2.21e-23, 1250, 2.46e-23, 2000, 3.22e-23, 2050, 3.39e-23, 4000, 7.5e-23],
	"L1:O2": [
		10.125, 9.85e-21, 11, 3.50e-21, 12, 1.43e-21, 13, 7.13e-22, 14, 6.28e-22, 15, 4.71e-22, 16, 3.36e-22, 17, 2.79e-22, 18, 1.75e-22, 19, 1.12e-22, 20, 8.13e-23, 21, 6.71e-23, 22, 5.22e-23, 23, 4.68e-23,
		24, 4.94e-23, 25, 4.48e-23, 26, 3.11e-23, 28, 2.33e-23, 30, 2.34e-23, 32, 1.61e-23, 33, 1.57e-23, 34, 1.48e-23, 35, 1.47e-23, 36, 1.25e-23, 38, 1.23e-23, 40, 1.21e-23, 42, 1.15e-23, 45, 1.04e-23,
		48, 9.70e-24, 50, 9.35e-24, 55, 9.36e-24, 58, 9.92e-24, 62, 9.71e-24, 65, 7.61e-24, 70, 9.38e-24, 75, 7.44e-24, 80, 7.64e-24, 85, 6.85e-24, 90, 8.39e-24, 95, 7.44e-24, 100, 7.39e-24, 110, 6.78e-24,
		120, 7.65e-24, 130, 7.18e-24, 140, 6.81e-24, 150, 6.87e-24, 160, 7.27e-24, 175, 6.61e-24, 190, 6.28e-24, 200, 7.32e-24, 220, 7.26e-24, 230, 8.27e-24, 250, 7.05e-24, 275, 7.90e-24, 290, 7.55e-24, 305, 8.17e-24,
		325, 7.91e-24, 350, 7.96e-24, 375, 8.89e-24, 400, 8.56e-24, 450, 8.71e-24, 490, 1.05e-23, 550, 9.84e-24, 580, 1.14e-23, 620, 1.03e-23, 650, 1.06e-23, 700, 1.16e-23, 720, 1.28e-23, 950, 1.59e-23, 980, 1.65e-23,
		1050, 1.66e-23, 1100, 1.82e-23, 1200, 1.84e-23, 1250, 1.99e-23, 2000, 3.18e-23, 2050, 3.26e-23, 4000, 7e-23],
	"V1:O2": [
		10, 2.35e-19, 11, 9.98e-20, 13, 5.13e-20, 14, 5.10e-21, 15, 2.44e-21, 16, 1.82e-21, 18, 1.23e-21, 19, 8.59e-22, 20, 8.92e-22, 21, 5.40e-22, 22, 3.76e-22, 23, 3.09e-22, 24, 2.75e-22, 25, 2.40e-22,
		26, 2.06e-22, 28, 1.66e-22, 30, 1.52e-22, 32, 1.17e-22, 35, 9.74e-23, 38, 8.08e-23, 40, 7.36e-23, 42, 7.06e-23, 45, 8.18e-23, 47, 1.20e-22, 49, 2.70e-22, 51, 2.34e-22, 53, 8.15e-23, 55, 4.95e-23,
		57, 3.85e-23, 60, 3.37e-23, 62, 4.76e-23, 65, 2.71e-23, 70, 2.17e-23, 75, 2.05e-23, 80, 1.90e-23, 85, 1.72e-23, 90, 1.56e-23, 95, 1.80e-23, 105, 1.63e-23, 110, 1.64e-23, 120, 1.62e-23, 130, 1.65e-23,
		140, 1.65e-23, 160, 2.61e-23, 175, 2.19e-23, 185, 1.86e-23, 220, 1.99e-23, 230, 2.22e-23, 249, 2.85e-23, 275, 4.98e-23, 290, 3.52e-23, 325, 2.95e-23, 355, 3.34e-23, 375, 8.15e-23, 425, 3.42e-23, 455, 4.00e-23,
		475, 4.29e-23, 575, 4.37e-23, 625, 5.13e-23, 675, 5.79e-23, 725, 6.45e-23, 825, 5.72e-23, 875, 6.92e-23, 975, 8.47e-23, 1025, 7.45e-23, 1175, 9.38e-23, 1275, 9.18e-23, 1425, 9.80e-23, 1625, 1.15e-22, 1825, 1.32e-22,
		2025, 1.51e-22, 2425, 1.68e-22, 4225, 4.19e-22],
}
## Factor on the floor. O2's are estimates: flat, chosen so that the horizon distances come
## out as the GW170817 paper's 107 and 58 Mpc (Hanford was the worse for the July 2017 earthquake).
const FACTOR := {"H1:O1": 1.0, "L1:O1": 1.0, "H1:O2": 1.60, "L1:O2": 1.0, "V1:O2": 1.13}

## [Hz, peak of the published density curve, kind]: c calibration, m mains, v suspension fibres.
## The curves' lines are 0.195 Hz wide windows, so a line of peak P is a sinusoid of amplitude 0.831 P.
const LINES := {
	"H1:O1": [[35.9, 1.82e-21, "c"], [36.7, 1.86e-21, "c"], [60.0, 7.68e-22, "m"], [120.0, 7.48e-23, "m"], [180.0, 6.77e-23, "m"],
		[299.625, 4.27e-23, "v"], [302.25, 2.88e-23, "v"], [303.25, 3.50e-23, "v"], [331.9, 5.65e-22, "c"], [501.625, 7.57e-23, "v"], [503.0, 3.73e-23, "v"], [508.5, 5.78e-23, "v"],
		[991.75, 9.77e-21, "v"], [992.375, 5.81e-21, "v"], [994.25, 1.11e-20, "v"], [995.625, 1.02e-20, "v"], [996.5, 4.99e-21, "v"], [997.875, 8.00e-21, "v"], [998.75, 6.39e-21, "v"], [1004.5, 2.04e-21, "v"],
		[1083.7, 2.93e-22, "c"], [1462.25, 1.61e-21, "v"], [1475.25, 1.97e-21, "v"], [1482.625, 4.11e-21, "v"], [1484.625, 5.86e-21, "v"], [1941.375, 8.19e-22, "v"], [1954.5, 5.26e-22, "v"]],
	"L1:O1": [[34.7, 2.07e-21, "c"], [35.3, 1.85e-21, "c"], [60.0, 5.77e-22, "m"], [120.0, 1.68e-23, "m"], [180.0, 3.16e-22, "m"],
		[298.75, 4.44e-23, "v"], [306.25, 4.33e-23, "v"], [315.125, 4.42e-23, "v"], [331.3, 7.68e-22, "c"],
		[499.625, 8.12e-21, "v"], [503.125, 6.77e-21, "v"], [508.375, 1.89e-20, "v"], [509.5, 2.13e-20, "v"], [510.25, 2.02e-20, "v"], [511.5, 1.44e-20, "v"], [513.25, 1.08e-20, "v"], [515.375, 1.50e-20, "v"], [516.875, 7.90e-21, "v"],
		[991.625, 1.45e-21, "v"], [998.625, 3.07e-22, "v"], [1010.875, 2.54e-21, "v"], [1014.75, 1.41e-21, "v"], [1016.25, 1.66e-21, "v"], [1017.75, 5.55e-21, "v"], [1025.125, 2.01e-21, "v"],
		[1083.1, 2.13e-22, "c"], [1495.375, 2.81e-22, "v"]],
	"H1:O2": [[60.0, 2.56e-23, "m"], [303.25, 6.00e-23, "v"], [501.625, 1.03e-22, "v"], [503.0, 1.42e-22, "v"], [991.75, 9.77e-21, "v"], [1000.0, 1.23e-21, "v"], [1006.0, 4.64e-20, "v"]],
	"L1:O2": [[60.0, 2.58e-23, "m"], [315.0, 6.56e-23, "v"], [511.625, 3.32e-21, "v"], [1014.875, 1.13e-22, "v"]],
	"V1:O2": [[36.5, 7.11e-22, "c"], [50.0, 2.28e-20, "m"], [150.0, 5.44e-22, "m"], [307.5, 4.48e-21, "v"], [311.5, 4.47e-21, "v"], [500.0, 5.31e-22, "m"], [622.0, 7.6e-22, "v"], [1111.0, 6.81e-22, "v"]],
}
## Short glitches a day (median, blips) in each detector and run. Virgo's is an estimate.
const BLIPS := {"H1:O1": 39.0, "L1:O1": 31.0, "H1:O2": 47.0, "L1:O2": 48.0, "V1:O2": 45.0}

static var _cache := {}
static var _held := 0.0
static var _lock := Mutex.new()

# THE SPECTRUM

## The key of a detector's tables: "H1" and "O1" → "H1:O1". Virgo has only O2.
static func key(det: String, observing: String) -> String:
	var k := det + ":" + observing
	return k if FLOOR.has(k) else det + ":O2"

## Broadband strain/√Hz at `f`, without lines. Below the tables' 10 Hz it is an estimate: the slow
## drift that gives raw strain its ±7×10⁻¹⁹ wander.
static func asd(k: String, f: float) -> float:
	var t: Array = FLOOR[k]
	var g: float = FACTOR[k]
	var n := t.size() / 2
	if f <= float(t[0]):
		var a0 := float(t[1])
		return g * minf(a0 * pow(float(t[0]) / maxf(f, 0.05), 1.3), 1.2e-19 if a0 < 1e-19 else 1e-18)
	if f >= float(t[2 * n - 2]): return g * float(t[2 * n - 1]) * f / float(t[2 * n - 2])
	var lo := 0
	var hi := n - 1
	while hi - lo > 1:
		var m := (lo + hi) >> 1
		if float(t[2 * m]) <= f: lo = m
		else: hi = m
	var u := log(f / float(t[2 * lo])) / log(float(t[2 * hi]) / float(t[2 * lo]))
	return g * float(t[2 * lo + 1]) * pow(float(t[2 * hi + 1]) / float(t[2 * lo + 1]), u)

## The published curve: the floor with its lines as the 0.195 Hz wide peaks they appear as.
static func curve(k: String, f: float) -> float:
	var s := pow(asd(k, f), 2.0)
	for l: Array in LINES[k]:
		var u := (f - float(l[0])) / 0.195
		if absf(u) < 6.0: s += l[1] * l[1] * exp(-u * u)
	return sqrt(s)

## One-sided power density on bins 0…n−1 of `df`, lines included, for forecasts.
static func psd(k: String, df: float, n: int) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	out.resize(n)
	for i in n: out[i] = pow(curve(k, maxf(i * df, F_MIN)), 2.0)
	return out

## Luminosity distance (Mpc) at which a binary overhead and face-on has SNR `snr`. Divide by
## 2.2648 for the average over directions, the "range" in a control room.
static func horizon(k: String, w: GwWaveform, snr := 8.0, f_low := 20.0) -> float:
	var df := 0.25
	var n := int(minf(w.f_end, 2000.0) / df)
	var h := w.tilde(df, n, 1.0, 0.0, f_low)
	return GwDsp.sigma(h, psd(k, df, n), df, int(f_low / df), n - 1) / snr

# THE NOISE

## Per-block tables for a detector at a rate: noise amplitude of each bin, and each line's
## few bins under the block's window.
static func _tables(k: String, fs: float) -> Dictionary:
	var id := "%s@%d" % [k, int(fs)]
	_lock.lock()
	var t: Dictionary = _cache.get(id, {})
	if t.is_empty():
		var n := int(fs * BLOCK)
		var h := n / 2
		var a := PackedFloat64Array()
		a.resize(h)
		for i in range(1, h):
			var f := i / BLOCK
			# E|ñ|² = S T/2, half in each part.
			if f >= F_MIN: a[i] = asd(k, f) * sqrt(BLOCK / 4.0)
		var win := PackedFloat64Array()
		win.resize(n)
		for i in n: win[i] = _window((i + 0.0) / n)
		var lines := []
		for l: Array in LINES[k]:
			if float(l[0]) > fs * 0.5 - 2.0: continue
			var c := roundi(float(l[0]) * BLOCK)
			var w := PackedFloat64Array()
			for j in range(-8, 9): w.append(_window_ft((c + j) / BLOCK - float(l[0])))
			lines.append({"f": float(l[0]), "a": 0.831 * float(l[1]), "kind": l[2], "bin": c, "w": w})
		t = {"a": a, "win": win, "lines": lines, "n": n}
		_cache[id] = t
	_lock.unlock()
	return t

## The Vorbis power-complementary window: w² of overlapped blocks sums to one, and its
## sidelobes fall fast enough for a floor 10⁴ below the drift.
static func _window(x: float) -> float:
	var s := sin(PI * x)
	return sin(0.5 * PI * s * s)

## Its transform about the block's middle, at `d` Hz (real, by symmetry).
static func _window_ft(d: float) -> float:
	var m := 1024
	var s := 0.0
	for i in m:
		var x := (i + 0.5) / m
		s += _window(x) * cos(TAU * d * (x - 0.5) * BLOCK)
	return s * BLOCK / m

static func _block(k: String, seed: int, index: int, fs: float) -> PackedFloat64Array:
	var id := "%s@%d#%d#%d" % [k, int(fs), seed, index]
	_lock.lock()
	var got = _cache.get(id)
	_lock.unlock()
	if got != null: return got
	var t := _tables(k, fs)
	var a: PackedFloat64Array = t.a
	var win: PackedFloat64Array = t.win
	var n: int = t.n
	var re := PackedFloat64Array()
	var im := PackedFloat64Array()
	re.resize(n / 2 + 1)
	im.resize(n / 2 + 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, k, index])
	# Bins in rising order, so a lower rate draws the same numbers and stops sooner.
	for i in range(1, n / 2):
		re[i] = a[i] * rng.randfn()
		im[i] = a[i] * rng.randfn()
	# Lines keep their phase from block to block, so they must go in under the window squared: their
	# transform is taken under the window once, and the block is windowed again below.
	var mid := (index + 1) * BLOCK / 2.0
	for j in (t.lines as Array).size():
		var l: Dictionary = t.lines[j]
		var fix := RandomNumberGenerator.new()
		fix.seed = hash([seed, k, "line", j])
		var phi := fix.randf() * TAU
		fix.seed = hash([seed, k, "line", j, index])
		var wob := 0.10 if l.kind == "m" else 0.0 if l.kind == "c" else 0.04
		var amp: float = l.a * (1.0 + wob * fix.randfn())
		phi += TAU * fposmod(l.f * mid, 1.0) + wob * fix.randfn()
		var w: PackedFloat64Array = l.w
		for b in 17:
			var i: int = l.bin + b - 8
			if i < 1 or i >= n / 2: continue
			# The window's middle is half a block in: (−1)^i.
			var g := 0.5 * amp * w[b] * (-1.0 if i & 1 else 1.0)
			re[i] += g * cos(phi)
			im[i] += g * sin(phi)
	var x := GwDsp.series(re, im, n, fs)
	for i in n: x[i] *= win[i]
	_lock.lock()
	_held += n
	# Some 80 MB of blocks, the oldest dropped first.
	if _held > 1e7:
		for q: String in _cache.keys():
			if not q.contains("#"): continue
			_held -= (_cache[q] as PackedFloat64Array).size()
			_cache.erase(q)
			if _held < 7e6: break
	_cache[id] = x
	_lock.unlock()
	return x

## `n` samples of noise at `fs` (a power of two, 512–4096) from GPS second `gps` + `at`/fs. `gps` is
## whole seconds, so times keep their precision.
static func stretch(det: String, observing: String, seed: int, gps: int, at: int, n: int, fs: float) -> PackedFloat64Array:
	var k := key(det, observing)
	var hop := int(fs * BLOCK / 2.0)
	var first := gps * int(fs) + at
	var out := PackedFloat64Array()
	out.resize(n)
	var b := floori(float(first) / hop) - 1
	while b * hop < first + n:
		var x := _block(k, seed, b, fs)
		var o := b * hop - first
		for i in range(maxi(o, 0), mini(o + 2 * hop, n)): out[i] += x[i - o]
		b += 1
	return out

# GLITCHES

## The blips a detector has between two GPS times: [{t, kind, f, q, snr, phase}]. Their rate is measured;
## the spread of loudness (a −2.5 power law from 7.5) is an estimate.
static func blips(det: String, observing: String, seed: int, g0: float, g1: float) -> Array:
	var k := key(det, observing)
	var out := []
	for h in range(floori(g0 / 3600.0), floori(g1 / 3600.0) + 1):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed, k, "blip", h])
		var want := -log(maxf(rng.randf(), 1e-12))
		var mean: float = BLIPS[k] / 24.0
		while want < mean:
			var g := {"kind": "blip", "t": h * 3600.0 + rng.randf() * 3600.0, "f": rng.randf_range(60.0, 150.0), "q": rng.randf_range(0.9, 2.0),
				"snr": minf(7.5 * pow(maxf(rng.randf(), 1e-6), -1.0 / 1.5), 150.0), "phase": rng.randf_range(-0.5, 0.5) + (PI if rng.randf() < 0.5 else 0.0)}
			want -= log(maxf(rng.randf(), 1e-12))
			if g.t >= g0 and g.t < g1: out.append(g)
	return out

## Add a glitch to `x`, whose first sample is `t0` on the glitch's own time scale.
##  blip: a few-millisecond pulse {t, f, q, snr, phase}: Gaussian envelope of width q/(√2 π f).
##  scatter: arches from light off a moving surface {t, period, fmax, amp (strain), n}.
##  saturation: the Livingston transient of GW170817 {t, amp, tau (s, the spike), f, ring (s)}: a spike
##  with a damped ring after it. A model of its published time and length, not of its waveform.
static func add_glitch(x: PackedFloat64Array, t0: float, fs: float, g: Dictionary, k := "") -> void:
	var n := x.size()
	match String(g.kind):
		"blip":
			var tau: float = float(g.q) / (sqrt(2.0) * PI * float(g.f))
			# SNR² = 2∫g²dt / S(f) for a burst narrower than the noise's features.
			var a: float = float(g.snr) * asd(k, float(g.f)) * sqrt(1.0 / (tau * sqrt(PI / 2.0) * (1.0 + cos(2.0 * float(g.phase)) * exp(-pow(float(g.q), 2.0)))))
			for i in range(maxi(int((g.t - t0 - 6.0 * tau) * fs), 0), mini(int((g.t - t0 + 6.0 * tau) * fs) + 2, n)):
				var u: float = t0 + i / fs - g.t
				x[i] += a * exp(-u * u / (tau * tau)) * cos(TAU * g.f * u + g.phase)
		"scatter":
			var half: float = 0.5 * float(g.period) * int(g.get("n", 1))
			for i in range(maxi(int((g.t - t0 - half) * fs), 0), mini(int((g.t - t0 + half) * fs) + 1, n)):
				var u: float = t0 + i / fs - g.t + half
				var ph := fposmod(u / g.period, 1.0) * PI
				x[i] += g.amp * pow(sin(ph), 2.0) * sin(2.0 * g.fmax * g.period * (floorf(u / g.period) + 0.5 * (1.0 - cos(ph))))
		"saturation":
			for i in range(maxi(int((g.t - t0 - 8.0 * g.tau) * fs), 0), mini(int((g.t - t0 + 8.0 * g.ring) * fs) + 1, n)):
				var u: float = t0 + i / fs - g.t
				var spike := exp(-pow(u / g.tau, 2.0)) * cos(TAU * 0.35 / g.tau * u)
				var tail := 0.12 * exp(-u / g.ring) * sin(TAU * g.f * u) if u > 0.0 else 0.0
				x[i] += g.amp * (spike + tail)
