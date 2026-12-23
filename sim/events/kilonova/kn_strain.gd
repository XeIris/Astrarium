class_name KnStrain
extends RefCounted

# The three interferometers' data round 12:41:04 on 17 August 2017, and what can be done with
# them: a spectrogram, cutting Livingston's glitch, the search for the chirp's mass, and the arrival at each
# site. The noise, waveforms and filters are sim/events/gw's. docs/physics/kilonova.md#the-chirp.

const FS := 2048.0
const SPAN := 128.0
## The stretch filtered runs from 114 s before the merger to 14 s after.
const MIDDLE := -50.0
const LO := 25.0
const HI := 900.0
## GPS 1187008881.389: the glitch, 1.04 s before the merger.
const GLITCH := -1.041
## Detector-frame chirp mass (Abbott et al. 2019), the likeliest mass ratio, and each star's tidal deformability.
const MC := 1.1975
const Q := 0.87
const LAMBDA := 300.0
const DETS := ["H1", "L1", "V1"]

static var _quiet := PackedFloat64Array()

var data: GwData
var truth := {}

func _init(seed: int) -> void:
	data = GwData.new(KnData.DAY0, KnData.SEC0, "O2", DETS, seed)
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed, "source"])
	var m := GwWaveform.masses(MC, Q)
	truth = data.add_signal(GwWaveform.bns(m[0], m[1], LAMBDA, LAMBDA), KnData.host_dir(),
		{"psi": r.randf() * PI, "cosi": KnData.COSI, "phi": r.randf() * TAU, "mpc": KnData.MPC}, 20.0)
	data.glitches.append({"det": "L1", "kind": "saturation", "t": GLITCH, "amp": 4.0e-19, "tau": 0.003, "f": 45.0, "ring": 0.06})

static func template(mc: float, q := 1.0, chi := 0.0) -> GwWaveform:
	var m := GwWaveform.masses(mc, q)
	return GwWaveform.bns(m[0], m[1], LAMBDA, LAMBDA, chi, chi)

## A detector's data ready to be filtered, with the player's gates [[t, half, ramp], …] cut out.
func prepare(det: String, gates: Array) -> Dictionary:
	return GwSearch.prepare(data, {"det": det, "t": MIDDLE, "span": SPAN, "noise": SPAN, "fs": FS, "lo": LO, "hi": HI, "gates": gates})

# THE PICTURE

## Whitened data's energy against time and frequency between t0 and t1: GwDsp.q_map's result cropped, with `t0`
## and `t1` of its columns' edges. `p` is a prepare()'s.
static func picture(p: Dictionary, t0: float, t1: float, f0: float, f1: float, rows: int) -> Dictionary:
	var width := t1 - t0
	# Long looks need long, narrow-band wavelets to see the slow part of the track.
	var q := clampf(10.0 * sqrt(width), 6.0, 45.0)
	var wr := PackedFloat64Array()
	var wi := PackedFloat64Array()
	var n: int = p.z[0].size()
	wr.resize(n)
	wi.resize(n)
	for k in range(1, mini(n, int(f1 * 1.6 / p.df))):
		var g := sqrt(2.0 / (p.s[k] * p.fs))
		wr[k] = p.z[0][k] * g
		wi[k] = p.z[1][k] * g
	var cols := GwDsp.pow2(int(p.n / p.fs / width * 420.0))
	# Every wavelet's band has to fit in the output's.
	cols = clampi(cols, GwDsp.pow2(int(7.2 * f1 / (q * 1.414) / p.df)), 65536)
	var m := GwDsp.q_map([wr, wi], p.fs, p.df, f0, f1, rows, q, cols)
	var a := clampi(int((t0 - p.t0) / m.dt), 0, cols - 2)
	var b := clampi(ceili((t1 - p.t0) / m.dt), a + 1, cols)
	var step := maxi((b - a) / 900, 1)
	var w := (b - a) / step
	var out := PackedFloat32Array()
	out.resize(rows * w)
	for r in rows:
		for i in w:
			var e := 0.0
			for j in step: e = maxf(e, m.e[r * cols + a + i * step + j])
			out[r * w + i] = e
	return {"e": out, "w": w, "rows": rows, "t0": p.t0 + a * m.dt, "t1": p.t0 + (a + w * step) * m.dt, "f0": f0, "f1": f1}

## The picture as an image, low frequencies at the bottom: dark blue through green to yellow at 25 times the noise's mean.
static func paint(m: Dictionary) -> Image:
	var w: int = m.w
	var h: int = m.rows
	var px := PackedByteArray()
	px.resize(w * h * 3)
	for r in h:
		var o := (h - 1 - r) * w * 3
		for i in w:
			var c := heat(sqrt(clampf(m.e[r * w + i] / 25.0, 0.0, 1.0)))
			px[o + i * 3] = int(255.0 * c.r)
			px[o + i * 3 + 1] = int(255.0 * c.g)
			px[o + i * 3 + 2] = int(255.0 * c.b)
	return Image.create_from_data(w, h, false, Image.FORMAT_RGB8, px)

## The colours the discovery figures use (a fit to viridis).
static func heat(x: float) -> Color:
	var r := 0.274 + x * (0.108 + x * (-1.03 + x * (0.38 + x * 1.27)))
	var g := 0.005 + x * (1.40 + x * (-0.62 + x * 0.12))
	var b := 0.33 + x * (1.38 + x * (-2.62 + x * 1.05))
	return Color(clampf(r, 0.0, 1.0), clampf(g, 0.0, 1.0), clampf(b, 0.0, 1.0))

## The chirp's track for a chirp mass: [[t, f], …] with the merger at `tc`.
static func track(mc: float, tc: float, f0 := 24.0, f1 := 500.0) -> PackedVector2Array:
	var w := template(mc)
	var out := PackedVector2Array()
	for i in 90:
		var f := f0 * pow(f1 / f0, i / 89.0)
		out.append(Vector2(tc + w.time_of(f), f))
	return out

## Share of a chirp's squared SNR that cuts [[t, half, ramp], …] take out, for a merger at `tc`. The SNR gathers as
## f^(−7/3)/S, with Livingston's noise.
static func lost(cuts: Array, tc: float, mc: float) -> float:
	if _quiet.is_empty(): _quiet = GwNoise.psd("L1:O2", 1.0, 1024)
	var w := template(mc)
	var sum := 0.0
	var kept := 0.0
	for i in 200:
		var f := 25.0 * pow(30.0, (i + 0.5) / 200.0)
		var e := pow(f, -4.0 / 3.0) / _quiet[int(f)]
		var t := tc + w.time_of(f)
		sum += e
		var keep := 1.0
		for g: Array in cuts:
			var d := absf(t - g[0]) - float(g[1])
			keep *= 0.0 if d <= 0.0 else 1.0 if d >= g[2] else 0.5 - 0.5 * cos(PI * d / g[2])
		kept += e * keep
	# The filter is not cut with the data, so its output falls in proportion and its square twice as fast.
	return 1.0 - pow(kept / sum, 2.0)

# THE SEARCH

## Many templates near one mass at small cost: the data are first compared with one reference template and
## summed, as for an arrival at `about`, in blocks of frequency narrow enough that no template tried, nor a shift of `reach` seconds, turns against it by
## more than a fraction of a radian inside one (Zackay, Dai & Venumadhav 2018's relative binning).
## {f, re, im (per block), norm, mc0}.
static func blocks_of(p: Dictionary, mc0: float, half: float, about: float, reach: float) -> Dictionary:
	var w := template(mc0)
	var a := template(mc0 - half)
	var b := template(mc0 + half, 0.7)
	var h := w.tilde(p.df, int(p.k1) + 1, 1.0, 0.0, LO)
	var f := PackedFloat64Array()
	var re := PackedFloat64Array()
	var im := PackedFloat64Array()
	var x := 0.0
	var y := 0.0
	var wf := 0.0
	var ww := 0.0
	var pa := 0.0
	var pb := 0.0
	var fresh := true
	var start := 0.0
	var turn: float = TAU * p.df * (about - p.t0)
	for k in range(p.k0, int(p.k1) + 1):
		var g: float = 1.0 / p.s[k]
		var hr: float = h[0][k]
		var hi: float = h[1][k]
		var e := (hr * hr + hi * hi) * g
		var u: float = (p.z[0][k] * hr + p.z[1][k] * hi) * g
		var v: float = (p.z[1][k] * hr - p.z[0][k] * hi) * g
		var ct := cos(turn * k)
		var st := sin(turn * k)
		x += u * ct - v * st
		y += u * st + v * ct
		wf += e * k * p.df
		ww += e
		var last: bool = k == int(p.k1)
		# Phases are smooth, so looking every few bins is enough.
		if k % 8 == 0 or last:
			var fk: float = k * p.df
			var r: float = w.phase(fk * w.ms)[0]
			var da: float = a.phase(fk * a.ms)[0] - r
			var db: float = b.phase(fk * b.ms)[0] - r
			if fresh:
				pa = da
				pb = db
				start = fk
				fresh = false
			if absf(da - pa) > 0.7 or absf(db - pb) > 0.7 or TAU * (fk - start) * reach > 0.7 or last:
				if ww > 0.0:
					f.append(wf / ww)
					re.append(x)
					im.append(y)
				x = 0.0; y = 0.0; wf = 0.0; ww = 0.0
				fresh = true
	return {"f": f, "re": re, "im": im, "about": about, "k": 4.0 * p.df / GwDsp.sigma(h, p.s, p.df, p.k0, p.k1), "w": w}

## One template's greatest SNR² against a blocks_of() between two arrival times, and when: [ρ², t].
static func against(ref: Dictionary, w: GwWaveform, t0: float, t1: float, step: float) -> Array:
	var n: int = ref.f.size()
	var re := PackedFloat64Array()
	var im := PackedFloat64Array()
	var c := PackedFloat64Array()
	var s := PackedFloat64Array()
	re.resize(n)
	im.resize(n)
	c.resize(n)
	s.resize(n)
	var f0: GwWaveform = ref.w
	for j in n:
		var f: float = ref.f[j]
		# The waveform's phase enters as e^(−iψ), so undoing it for a new one turns by ψ_new − ψ_ref.
		var a: float = w.phase(f * w.ms)[0] - f0.phase(f * f0.ms)[0] + TAU * f * (t0 - ref.about)
		var ca := cos(a)
		var sa := sin(a)
		re[j] = ref.re[j] * ca - ref.im[j] * sa
		im[j] = ref.re[j] * sa + ref.im[j] * ca
		c[j] = cos(TAU * f * step)
		s[j] = sin(TAU * f * step)
	var best := 0.0
	var at := t0
	var t := t0
	while t <= t1 + 1e-9:
		var x := 0.0
		var y := 0.0
		for j in n:
			var u := re[j]
			var v := im[j]
			x += u
			y += v
			re[j] = u * c[j] - v * s[j]
			im[j] = u * s[j] + v * c[j]
		var e := x * x + y * y
		if e > best:
			best = e
			at = t
		t += step
	return [best * ref.k * ref.k, at]

## SNR against chirp mass for equal stars, over `half` either side of `mc0`, for arrivals within `reach` of `about`:
## [{mc, net, snr: [per stretch]}]. `preps` are the detectors that count.
static func scan(preps: Array, mc0: float, half: float, n: int, about: float, reach: float) -> Array:
	var refs := spread(preps.size(), func(i): return blocks_of(preps[i], mc0, half, about, reach))
	return spread(n, func(i): return _one(preps, refs, mc0 + half * (2.0 * i / (n - 1) - 1.0), 1.0, 0.0, about, reach, 0.001))

## f(0) … f(n − 1), shared out over the worker threads.
static func spread(n: int, f: Callable) -> Array:
	var out := []
	out.resize(n)
	var g := WorkerThreadPool.add_group_task(func(i): out[i] = f.call(i), n, -1, true, "GW170817")
	WorkerThreadPool.wait_for_group_task_completion(g)
	return out

static func _one(preps: Array, refs: Array, mc: float, q: float, chi: float, about: float, reach: float, step: float) -> Dictionary:
	var w := template(mc, q, chi)
	var net := 0.0
	var snr := []
	for i in preps.size():
		var r := against(refs[i], w, about - reach, about + reach, step)
		net += r[0]
		snr.append(sqrt(r[0]))
	return {"mc": mc, "q": q, "chi": chi, "net": sqrt(net), "snr": snr}

## The chirp mass and its error from templates close about `mc0`, over the mass ratios and, with `spins`, the slow spins two
## old neutron stars may have, which change the best mass a little: {mc: [mean, σ], q, best, tried}.
static func refine(preps: Array, mc0: float, about: float, spins := false) -> Dictionary:
	# At fixed ratio and spin the peak is only 1e-5 wide: steps much coarser than that would miss it.
	var half := 0.0004 if spins else 0.0016
	var n := 61 if spins else 49
	var qs := [1.0, 0.9, 0.8, 0.7]
	var chis := [-0.05, -0.04, -0.03, -0.02, -0.01, 0.0, 0.01, 0.02, 0.03, 0.04, 0.05] if spins else [0.0]
	var refs := spread(preps.size(), func(i): return blocks_of(preps[i], mc0, half, about, 0.006))
	var tried := spread(n * qs.size() * chis.size(), func(i): return _one(preps, refs, mc0 + half * (2.0 * (i % n) / (n - 1) - 1.0), qs[(i / n) % 4], chis[i / (4 * n)], about, 0.006, 0.0005))
	var top: Dictionary = tried[0]
	for t: Dictionary in tried:
		if t.net > top.net: top = t
	var a := 0.0
	var b := 0.0
	var c := 0.0
	var qa := 0.0
	for t: Dictionary in tried:
		var l := exp(maxf(0.5 * (t.net * t.net - top.net * top.net), -50.0))
		a += l
		b += l * t.mc
		c += l * t.mc * t.mc
		qa += l * t.q
	return {"mc": [b / a, sqrt(maxf(c / a - b * b / (a * a), 0.0))], "q": qa / a, "best": top, "tried": tried}

## The arrival at each detector with the best template: GwSearch.loudest()'s rows in the order of `preps`. A detector whose
## SNR is under 5 also gets `series`, the filter's output round the time, since its loudest moment may be noise.
static func arrivals(preps: Array, best: Dictionary, about: float) -> Array:
	var w := template(best.mc, best.q, best.chi)
	return spread(preps.size(), func(i):
		var p: Dictionary = preps[i]
		var m := GwSearch.filter(p, w)
		var k := GwSearch.loudest(p, m, about - 0.05, about + 0.05)
		var i0 := int((about - 0.06 - p.t0) / m.dt)
		var i1 := int((about + 0.06 - p.t0) / m.dt)
		k.series = {"t0": p.t0 + i0 * m.dt, "dt": m.dt, "re": m.re.slice(i0, i1), "im": m.im.slice(i0, i1)}
		k.quiet = k.snr < 5.0
		return k)
