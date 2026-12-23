class_name GwPicture
extends RefCounted

# What a strain console shows of a stretch of data: the filtered trace, its time–frequency map
# and the loudness of every second. Static, on workers; `data` is a GwData. The filter is zero-phase, so
# each point of a trace also uses the half second after it.

const Q := 6.0
const ROWS := 72
const F0 := 20.0
const F1 := 512.0
## Viridis, as the discovery paper's figure: eight stops, linear between.
const MAP := [Color(0.267, 0.005, 0.329), Color(0.275, 0.195, 0.497), Color(0.212, 0.360, 0.552), Color(0.153, 0.498, 0.557),
	Color(0.122, 0.632, 0.531), Color(0.290, 0.759, 0.428), Color(0.622, 0.854, 0.226), Color(0.993, 0.906, 0.144)]

## The filter a player has set: {lo, hi (Hz, 0 off), white, notch}, as gains for a stretch.
static func gains(set_: Dictionary, k: String, bins: int, df: float, fs: float, psd: Variant) -> PackedFloat64Array:
	return GwDsp.gain(bins, df, fs, float(set_.lo), float(set_.hi), notches(k) if set_.notch else [], psd if set_.white else null)

static func notches(k: String) -> Array:
	var out := []
	for l: Array in GwNoise.LINES[k]: out.append([l[0], 1.2 if l[2] != "v" else 0.8])
	return out

## The sampling rate and stretch for a window `span` s wide.
static func plan(span: float) -> Dictionary:
	var fs := 4096.0 if span <= 2.0 else 2048.0 if span <= 8.0 else 1024.0
	return {"fs": fs, "len": float(GwDsp.pow2(ceili(span + 4.0)))}

## Noise density for whitening, from `seconds` of data about `t` and none after `until`.
static func noise(data: GwData, det: String, t: float, seconds: float, until: float, fs: float) -> Dictionary:
	var a := minf(t - seconds * 0.5, until - seconds)
	return GwDsp.welch(data.strain(det, a, int(seconds * fs), fs).x, fs, int(minf(4.0, seconds) * fs))

## One detector's window [t0, t0+span]: {t0, span, x (samples), dt, x0 (time of the first), rms, img, unit}. `fit`, when
## given, is a loudest() with its `wave`: the template as it should look through the same filter, in `fit`.
static func window(data: GwData, det: String, t0: float, span: float, set_: Dictionary, psd: Variant, fit: Dictionary) -> Dictionary:
	var p := plan(span)
	var fs: float = p.fs
	var n := int(p.len * fs)
	var raw := data.strain(det, t0 + span * 0.5 - p.len * 0.5, n, fs)
	var df: float = 1.0 / p.len
	var k := data.key(det)
	var g := gains(set_, k, n / 2 + 1, df, fs, psd)
	var x := GwDsp.filter(raw.x, g, int(fs))
	var i0 := clampi(ceili((t0 - raw.t0) * fs), 0, n - 2)
	var m := mini(int(span * fs) + 1, n - i0)
	# Scatter from the quiet part, a second off the middle.
	var rms := _spread(x, int(1.2 * fs), n - int(1.2 * fs))
	var out := {"det": det, "t0": t0, "span": span, "x": x.slice(i0, i0 + m), "x0": raw.t0 + i0 / fs, "dt": 1.0 / fs, "rms": rms}
	# Slopes of the trace here and away from here, for what an alignment can tell (GwPicture.align_error).
	out.slope = _slope(x, fs, i0, i0 + m)
	out.slope0 = _slope(x, fs, int(1.1 * fs), i0) + _slope(x, fs, i0 + m, n - int(1.1 * fs))
	out.power = _power(x, i0, i0 + m)
	out.power0 = _power(x, int(1.1 * fs), i0) + _power(x, i0 + m, n - int(1.1 * fs))
	var bw := maxf((float(set_.hi) if set_.hi > 0.0 else fs * 0.5) - float(set_.lo), 10.0)
	out.repeat = fs / (2.0 * bw)
	out.share = float(m) / maxf(n - 2.2 * fs - m, 1.0)
	if not fit.is_empty():
		var h: Array = (fit.wave as GwWaveform).tilde(df, n / 2 + 1, 1.0, fit.t - raw.t0, 15.0, 3.0)
		var hr: PackedFloat64Array = h[0]
		var hi: PackedFloat64Array = h[1]
		var a: float = fit.snr / fit.sigma * cos(fit.phase)
		var b: float = fit.snr / fit.sigma * sin(fit.phase)
		for i in hr.size():
			var u := hr[i]
			hr[i] = (a * u - b * hi[i]) * g[i]
			hi[i] = (a * hi[i] + b * u) * g[i]
		out.fit = GwDsp.series(hr, hi, n, fs).slice(i0, i0 + m)
	out.img = _image(x, fs, df, t0 - raw.t0, span, rms)
	return out

static func _spread(x: PackedFloat64Array, a: int, b: int) -> float:
	# Median of short stretches' power: a burst or a signal does not raise it.
	var v := PackedFloat64Array()
	var step := maxi((b - a) / 48, 1)
	for c in range(a, b - step, step):
		var s := 0.0
		for i in range(c, c + step): s += x[i] * x[i]
		v.append(s / step)
	v.sort()
	return sqrt(v[v.size() / 2]) if not v.is_empty() else 1.0

static func _slope(x: PackedFloat64Array, fs: float, a: int, b: int) -> float:
	var s := 0.0
	for i in range(maxi(a, 1), b): s += pow((x[i] - x[i - 1]) * fs, 2.0)
	return s

static func _power(x: PackedFloat64Array, a: int, b: int) -> float:
	var s := 0.0
	for i in range(maxi(a, 0), b): s += x[i] * x[i]
	return s

static func _image(x: PackedFloat64Array, fs: float, df: float, from: float, span: float, rms: float) -> Image:
	var cols := 4096 if x.size() / fs <= 16.0 else 8192
	var y := x.duplicate()
	for i in y.size(): y[i] /= maxf(rms, 1e-40)
	var m := GwDsp.q_map(GwDsp.spectrum(y, fs), fs, df, F0, F1, ROWS, Q, cols)
	var e: PackedFloat64Array = m.e
	var a := clampi(int(from / m.dt), 0, cols - 2)
	var w := clampi(int(span / m.dt) + 1, 2, cols - a)
	# Wide windows are drawn a few hundred pixels across: keep each pixel's loudest.
	var every := maxi(w / 900, 1)
	w /= every
	# A band filter leaves less than unit power in each row: the map is in units of its own floor.
	var med := e.duplicate()
	med.sort()
	var floor_ := maxf(med[int(med.size() * 0.5)] / 0.693, 1e-9)
	var top := maxf(med[int(med.size() * 0.75)] / 1.386, floor_)
	var bytes := PackedByteArray()
	bytes.resize(w * ROWS * 3)
	for r in ROWS:
		var o := (ROWS - 1 - r) * w * 3
		for c in w:
			var v := 0.0
			for q in every: v = maxf(v, e[r * cols + a + c * every + q])
			# Normalised amplitude 0–6, the published scale.
			var u := clampf(sqrt(v / top) / 6.0, 0.0, 1.0) * 7.0
			var i := mini(int(u), 6)
			var col: Color = (MAP[i] as Color).lerp(MAP[i + 1], u - i)
			bytes[o + c * 3] = int(col.r * 255.0)
			bytes[o + c * 3 + 1] = int(col.g * 255.0)
			bytes[o + c * 3 + 2] = int(col.b * 255.0)
	return Image.create_from_data(w, ROWS, false, Image.FORMAT_RGB8, bytes)

## Loudness of each second of [t0, t0 + 60): the power above noise in the loudest 30–240 ms box, as an SNR. A second
## with no data yet is −1.
static func minute(data: GwData, det: String, t0: float, set_: Dictionary, until: float) -> PackedFloat64Array:
	var fs := 1024.0
	var a := minf(t0 - 2.0, until - 64.0)
	var raw := data.strain(det, a, 65536, fs)
	var psd = GwDsp.welch(raw.x, fs, 4096) if set_.white else null
	var g := gains(set_, data.key(det), 32769, 1.0 / 64.0, fs, psd)
	var x := GwDsp.filter(raw.x, g, int(fs))
	var bw := maxf((float(set_.hi) if set_.hi > 0.0 else 512.0) - float(set_.lo), 20.0)
	var k := sqrt(2.0 * bw / fs) / maxf(_spread(x, int(fs), x.size() - int(fs)), 1e-40)
	for i in x.size(): x[i] *= k
	var e := GwDsp.excess(x, fs, bw, [0.03, 0.06, 0.12, 0.24], 1.0, int(fs))
	var out := PackedFloat64Array()
	out.resize(60)
	for i in 60:
		var j := roundi(t0 + i - raw.t0) - 1
		out[i] = e[j] if j >= 0 and j < e.size() else -1.0
	return out

# LAYING ONE TRACE OVER THE OTHER

## Correlation of window `b` with window `a` moved `shift` s earlier (and turned over), over the stretch they share.
static func overlap(a: Dictionary, b: Dictionary, shift: float, turned: bool, t0: float, t1: float) -> float:
	var ax: PackedFloat64Array = a.x
	var bx: PackedFloat64Array = b.x
	var fs: float = 1.0 / b.dt
	var sab := 0.0
	var saa := 0.0
	var sbb := 0.0
	for i in range(maxi(int((t0 - b.x0) * fs), 0), mini(int((t1 - b.x0) * fs), bx.size() - 1)):
		var u: float = (b.x0 + i * b.dt + shift - a.x0) * fs
		var j := int(u)
		if j < 0 or j >= ax.size() - 1: continue
		var v := lerpf(ax[j], ax[j + 1], u - j)
		sab += v * bx[i]
		saa += v * v
		sbb += bx[i] * bx[i]
	var r := sab / maxf(sqrt(saa) * sqrt(sbb), 1e-200)
	return -r if turned else r

## The two sites answer one wave with phases that differ by a half turn only on average: Earth curves between them.
## For sources at a delay near 7 ms, weighted by how far they are seen, two in three lie within this (rad) of it.
const TWIST := 0.29

## [statistical, systematic] 1σ (s) of a delay read by laying two traces over each other. Each trace places a signal of
## slope s′ to σ/√(∑ s′²), with the noise's own slopes taken off by what the data away from the window hold. A twist in phase
## looks like a shift: TWIST over the signal's own mean frequency.
static func align_error(a: Dictionary, b: Dictionary) -> Array:
	var v := 0.0
	var f := 0.0
	for w: Dictionary in [a, b]:
		var s: float = w.slope - w.slope0 * w.share
		var e: float = w.power - w.power0 * w.share
		if s <= 0.0 or e <= 0.0: return [NAN, NAN]
		# Band-limited noise: neighbouring samples repeat each other, fs/(2B) to one.
		v += w.rms * w.rms * w.repeat / s
		f += 0.5 * sqrt(s / e) / TAU
	return [sqrt(v), TWIST / (TAU * f)]
