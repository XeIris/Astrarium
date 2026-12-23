class_name GwSearch
extends RefCounted

# From strain to a measurement: a stretch made ready for matched filtering with the noise
# measured on the data round it, templates tried on it, the masses their SNRs allow, and how
# often noise alone does as well. Static and safe on workers; `data` is a GwData.
# docs/physics/gravitational-waves.md.

## Coincidence window (s): light travel between the LIGO sites plus timing error.
const WINDOW := 0.015
## Time slides are this far apart (s), further than any real delay.
const SLIDE := 0.1

## A stretch ready to be filtered. {det, t (its middle), span (s, a power of two: 4), noise (s of data the
## noise is measured on: 64), seg (s: 4), fs (1024), lo, hi (Hz), white (true: weight by the noise)}. Data
## after `until` do not exist yet: the noise stretch slides back to end there.
## `gates` [[t, half-width, ramp], …] cut glitches out first. → {z, s, df, k0, k1, t0, fs, n, psd, segs}.
static func prepare(data: GwData, o: Dictionary) -> Dictionary:
	var fs := float(o.get("fs", 1024.0))
	var span := float(o.get("span", 4.0))
	var noise := maxf(float(o.get("noise", 64.0)), span)
	var seg := minf(float(o.get("seg", 4.0)), noise)
	var until := float(o.get("until", INF))
	var t0 := minf(float(o.t) - span * 0.5, until - span)
	var a := minf(float(o.t) - noise * 0.5, until - noise)
	a = minf(a, t0)
	var n := int(span * fs)
	var whole := data.strain(o.det, a, int(noise * fs), fs)
	var x: PackedFloat64Array = whole.x
	for g: Array in o.get("gates", []): GwDsp.gate(x, fs, float(g[0]) - whole.t0, float(g[1]), float(g[2]) if g.size() > 2 else 0.25)
	var i0 := clampi(roundi((t0 - whole.t0) * fs), 0, x.size() - n)
	var df := 1.0 / span
	var bins := n / 2 + 1
	var psd := GwDsp.welch(x, fs, int(seg * fs))
	var s := GwDsp.resample(psd, df, bins)
	var lo := float(o.get("lo", 20.0))
	var hi := minf(float(o.get("hi", 500.0)), fs * 0.5 - df)
	var k0 := maxi(ceili(lo / df), 1)
	var k1 := int(hi / df)
	if not o.get("white", true):
		# Every frequency counts the same: the band's mean power, so that SNR keeps its meaning.
		var m := 0.0
		for k in range(k0, k1 + 1): m += s[k] / (k1 - k0 + 1)
		s.fill(m)
	var z := GwDsp.spectrum(GwDsp.taper(x.slice(i0, i0 + n), int(fs * minf(span * 0.125, 1.0))), fs)
	return {"det": o.det, "z": z, "s": s, "df": df, "k0": k0, "k1": k1, "t0": float(whole.t0) + i0 / fs, "fs": fs, "n": n, "psd": psd, "segs": psd.n, "white": o.get("white", true)}

## One template on one prepared stretch: matched()'s result, with `t0` for the time of its first
## sample and `h` for the template's transform (1 Mpc).
static func filter(p: Dictionary, w: GwWaveform) -> Dictionary:
	var h := w.tilde(p.df, int(p.k1) + 1, 1.0, 0.0, maxf(p.k0 * p.df, 15.0))
	return filter_with(p, h)

static func filter_with(p: Dictionary, h: Array, m_ := 0) -> Dictionary:
	var m := GwDsp.matched(p.z, h, p.s, p.df, p.k0, p.k1, m_ if m_ > 0 else GwDsp.pow2(maxi(p.n, int(p.k1) + 1)))
	m.t0 = p.t0
	m.h = h
	if not p.white:
		# Without the noise's shape the filter's scatter is not one: divide by what it is.
		var f := floor_of(m)
		m.sigma /= f
		GwDsp._scale(m.re, 1.0 / f)
		GwDsp._scale(m.im, 1.0 / f)
	return m

## The scatter of a filter()'s output in units of what noise should give, from its median: 1 when the noise
## was measured well, far more when it was measured on the very data it divides.
static func floor_of(m: Dictionary) -> float:
	var v := PackedFloat64Array()
	var n: int = m.re.size()
	for i in range(n / 8, n - n / 8, maxi(n / 2000, 1)): v.append(m.re[i] * m.re[i] + m.im[i] * m.im[i])
	v.sort()
	return sqrt(maxf(v[v.size() / 2] / (2.0 * log(2.0)), 1e-12))

## The loudest moment of a filter()'s output between two times: {det, t, snr, phase, re, im, chi, sigma,
## fbar, bw}: chi is χ² per degree of freedom, sigma the SNR of the template's source at 1 Mpc, fbar and bw its mean
## frequency and rms bandwidth in this noise (Hz); bw sets the timing error 1/(2π bw snr). GwSky takes these as they are.
static func loudest(p: Dictionary, m: Dictionary, t0: float, t1: float) -> Dictionary:
	var k := GwDsp.peak(m, p.z, m.h, p.s, p.df, p.k0, p.k1, t0 - p.t0, t1 - p.t0)
	if not p.white:
		# peak() reads the data again with the filter's own weight, whose scatter this undoes.
		var raw := GwDsp.sigma(m.h, p.s, p.df, p.k0, p.k1)
		for q: String in ["snr", "re", "im"]: k[q] *= pow(m.sigma / raw, 2.0)
	k.sigma = m.sigma
	k.chi = _chi(p, m, k.t)
	var b := moments(m.h, p.s, p.df, p.k0, p.k1)
	k.fbar = b[0]
	k.bw = b[1]
	k.det = p.det
	k.t += p.t0
	return k

static func _chi(p: Dictionary, m: Dictionary, t: float) -> float:
	if m.sigma <= 0.0: return 1.0
	var raw: float = m.sigma if p.white else GwDsp.sigma(m.h, p.s, p.df, p.k0, p.k1)
	return GwDsp.chisq(p.z, m.h, p.s, p.df, p.k0, p.k1, raw, t) * pow(m.sigma / raw, 2.0)

static func moments(h: Array, s: PackedFloat64Array, df: float, k0: int, k1: int) -> Array:
	var a := 0.0
	var b := 0.0
	var c := 0.0
	for k in range(k0, mini(k1, h[0].size() - 1) + 1):
		var w: float = (h[0][k] * h[0][k] + h[1][k] * h[1][k]) / s[k]
		var f := k * df
		a += w
		b += w * f
		c += w * f * f
	return [b / a, sqrt(maxf(c / a - b * b / (a * a), 0.0))] if a > 0.0 else [0.0, 0.0]

## 1σ of an arrival time (s) from a loudest().
static func timing(k: Dictionary) -> float:
	return 1.0 / (TAU * maxf(k.bw, 1.0) * maxf(k.snr, 1.0))

## The pair of triggers, one from each of two outputs, of the greatest summed SNR² that are less than
## WINDOW apart, between t0 and t1. The first is looked for in the louder detector.
static func coincident(pa: Dictionary, ma: Dictionary, pb: Dictionary, mb: Dictionary, t0: float, t1: float) -> Array:
	var a := loudest(pa, ma, t0, t1)
	var b := loudest(pb, mb, t0, t1)
	if a.snr >= b.snr: b = loudest(pb, mb, a.t - WINDOW, a.t + WINDOW)
	else: a = loudest(pa, ma, b.t - WINDOW, b.t + WINDOW)
	return [a, b]

# MASSES

## SNR of one template against prepared stretches: {mc, q, chi, net, snr: [per stretch], reach (its SNR at 1 Mpc)}; the stretches
## must agree on the time to WINDOW.
static func try_template(preps: Array, mc: float, q: float, chi: float, t0: float, t1: float) -> Dictionary:
	var m := GwWaveform.masses(mc, q)
	var w := GwWaveform.bbh(m[0], m[1], chi, chi)
	var p0: Dictionary = preps[0]
	var h := w.tilde(p0.df, int(p0.k1) + 1, 1.0, 0.0, maxf(p0.k0 * p0.df, 15.0))
	var e := []
	var dt := 0.0
	var reach := 0.0
	for p: Dictionary in preps:
		var r := filter_with(p, h)
		reach += r.sigma * r.sigma
		dt = r.dt
		var pw := PackedFloat64Array()
		var i0 := clampi(int((t0 - p.t0 - WINDOW) / dt), 0, r.re.size() - 1)
		var i1 := clampi(int((t1 - p.t0 + WINDOW) / dt), 0, r.re.size() - 1)
		pw.resize(i1 - i0 + 1)
		var re: PackedFloat64Array = r.re
		var im: PackedFloat64Array = r.im
		# Parabola through the three samples about each, for a peak between them.
		for i in range(i0, i1 + 1): pw[i - i0] = re[i] * re[i] + im[i] * im[i]
		e.append(pw)
	var best := 0.0
	var snr := []
	var win := int(WINDOW / dt)
	if e.size() == 1:
		var i := _argmax(e[0], 0, e[0].size() - 1)
		best = _crest(e[0], i)
		snr = [sqrt(best)]
	else:
		var i := _argmax(e[0], win, e[0].size() - 1 - win)
		var j := _argmax(e[1], win, e[1].size() - 1 - win)
		for pair: Array in [[i, _argmax(e[1], i - win, i + win)], [_argmax(e[0], j - win, j + win), j]]:
			var a := _crest(e[0], pair[0])
			var b := _crest(e[1], pair[1])
			if a + b > best:
				best = a + b
				snr = [sqrt(a), sqrt(b)]
	return {"mc": mc, "q": q, "chi": chi, "net": sqrt(best), "snr": snr, "reach": sqrt(reach)}

static func _argmax(x: PackedFloat64Array, a: int, b: int) -> int:
	var at := clampi(a, 0, x.size() - 1)
	for i in range(at, mini(b, x.size() - 1) + 1):
		if x[i] > x[at]: at = i
	return at

static func _crest(x: PackedFloat64Array, i: int) -> float:
	if i <= 0 or i >= x.size() - 1: return x[i]
	var d := x[i - 1] - 2.0 * x[i] + x[i + 1]
	return x[i] if d >= 0.0 else x[i] - 0.125 * pow(x[i + 1] - x[i - 1], 2.0) / d

## Up to `count` more templates drawn where `tried` did well, so that weigh() does not hang on a
## grid's few good nodes: [{mc, q, chi, w}], w the inverse of the density they were drawn with. `step` is [mc, q, chi],
## the grid's spacing. Try them with try_template() and keep their w. `sharp` is the share of ln likelihood they follow.
static func around(tried: Array, step: Array, count: int, seed: int, sharp := 0.4) -> Array:
	var top := 0.0
	for t: Dictionary in tried: top = maxf(top, t.net)
	# Flattened likelihood: the draw should be wider than the answer.
	var nodes := []
	var sum := 0.0
	for t: Dictionary in tried:
		var l: float = 0.5 * sharp * (t.net * t.net - top * top)
		if l < -9.0: continue
		sum += exp(l)
		nodes.append([t, exp(l), sum])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, "around", tried.size()])
	var out := []
	for i in count:
		var u := rng.randf() * sum
		var n: Array = nodes[-1]
		for x: Array in nodes:
			if x[2] >= u:
				n = x
				break
		var c := {"mc": n[0].mc + rng.randf_range(-0.6, 0.6) * step[0], "q": n[0].q + rng.randf_range(-0.6, 0.6) * step[1], "chi": n[0].chi + rng.randf_range(-0.6, 0.6) * step[2]}
		if c.q > 1.0 or c.q < 0.1 or c.mc < 1.0 or absf(c.chi) > 0.9: continue
		var density := 0.0
		for x: Array in nodes:
			if absf(x[0].mc - c.mc) <= 0.6 * step[0] and absf(x[0].q - c.q) <= 0.6 * step[1] and absf(x[0].chi - c.chi) <= 0.6 * step[2]: density += x[1]
		c.w = 1.0 / density
		out.append(c)
	return out

## What a set of tried templates says of the source (a regular grid's, or those of around()): medians, with half of the middle
## 68 % as σ, weighted by exp(SNR²/2) and a prior flat in the two masses, in the common spin tried and in volume: a source heard
## farther off had more room to be in, which comes to reach³/SNR⁴. {best, mc, q, m1, m2, total, final, spin, share
## (radiated), chi: [median, σ], count (templates that carry it), edge: whether the answer runs off the chirp masses tried}.
static func weigh(tried: Array) -> Dictionary:
	if tried.is_empty(): return {}
	var top: Dictionary = tried[0]
	for t: Dictionary in tried:
		if t.net > top.net: top = t
	var keys := ["mc", "q", "m1", "m2", "total", "final", "spin", "share", "chi"]
	var sum := {}
	for k: String in keys: sum[k] = []
	var all := 0.0
	var sq := 0.0
	var lo := INF
	var hi := -INF
	for t: Dictionary in tried:
		lo = minf(lo, t.mc)
		hi = maxf(hi, t.mc)
	var rim := 0.0
	for t: Dictionary in tried:
		var l: float = 0.5 * (t.net * t.net - top.net * top.net)
		if l < -20.0: continue
		var m := GwWaveform.masses(t.mc, t.q)
		var w: float = exp(l) * m[0] * m[0] / t.mc * t.get("w", 1.0) * pow(t.reach / top.reach, 3.0) * pow(top.net / t.net, 4.0)
		var e: float = m[0] * m[1] / pow(m[0] + m[1], 2.0)
		var share := GwWaveform.radiated_after(e, t.chi, t.chi)
		var v := {"mc": t.mc, "q": t.q, "m1": m[0], "m2": m[1], "total": m[0] + m[1], "final": (m[0] + m[1]) * (1.0 - share),
			"spin": GwWaveform.spin_after(e, t.chi, t.chi), "share": share, "chi": t.chi}
		all += w
		sq += w * w
		if t.mc <= lo * 1.0001 or t.mc >= hi * 0.9999: rim += w
		for k: String in keys: sum[k].append([v[k], w])
	# How many of them carry the answer: few means the mean itself is a rough draw.
	var out := {"best": top, "count": all * all / maxf(sq, 1e-300)}
	for k: String in keys:
		var q := _quantiles(sum[k], all, [0.16, 0.5, 0.84])
		out[k] = [q[1], 0.5 * (q[2] - q[0])]
	# The best can sit well inside while a good part of the probability lies beyond the last column.
	out.edge = top.mc <= lo * 1.0001 or top.mc >= hi * 0.9999 or rim > 0.03 * all
	return out

## Values of [[value, weight], …] below which these shares of `total` lie, read between neighbours.
static func _quantiles(rows: Array, total: float, at: Array) -> Array:
	rows.sort_custom(func(a, b): return a[0] < b[0])
	var out := []
	for q: float in at:
		var s := 0.0
		var got: float = rows[-1][0]
		for i in rows.size():
			var mid: float = s + 0.5 * rows[i][1]
			if mid >= q * total:
				var before: float = s - 0.5 * rows[i - 1][1] if i > 0 else mid
				got = lerpf(rows[i - 1][0], rows[i][0], (q * total - before) / maxf(mid - before, 1e-300)) if i > 0 else rows[0][0]
				break
			s += rows[i][1]
		out.append(got)
	return out

# SIGNIFICANCE

## One detector's triggers from one template over [t0, t1): peaks above `floor_` at least `apart` s
## apart, [[t, snr, chi, reweighted snr], …]. The noise is measured afresh on each `chunk` seconds.
static func triggers(data: GwData, det: String, w: GwWaveform, t0: float, t1: float, floor_ := 4.0, lo := 20.0, hi := 500.0, chunk := 64.0, apart := 0.25, white := true) -> Array:
	var out := []
	var guard := 2.0
	var t := t0
	var h := []
	while t < t1 - 1e-6:
		var p := prepare(data, {"det": det, "t": t - guard + chunk * 0.5, "span": chunk, "noise": chunk, "lo": lo, "hi": hi, "white": white})
		if h.is_empty(): h = w.tilde(p.df, int(p.k1) + 1, 1.0, 0.0, maxf(p.k0 * p.df, 15.0))
		# Half the output rate the band needs for a margin: the crest is read between samples.
		var m := filter_with(p, h, GwDsp.pow2(int(p.k1) + 1))
		var re: PackedFloat64Array = m.re
		var im: PackedFloat64Array = m.im
		var end := minf(t + chunk - 2.0 * guard, t1)
		var i := ceili((t - p.t0) / m.dt)
		var stop := mini(ceili((end - p.t0) / m.dt), re.size())
		var gap := int(apart / m.dt)
		var lim := floor_ * floor_
		var best := 0.0
		var at := -1
		var since := 0
		while i < stop:
			var e := re[i] * re[i] + im[i] * im[i]
			if e > lim and e > best:
				best = e
				at = i
				since = 0
			elif at >= 0:
				since += 1
				if since > gap:
					out.append(_trigger(p, m, at))
					best = 0.0
					at = -1
			i += 1
		if at >= 0: out.append(_trigger(p, m, at))
		t = end
	return out

static func _trigger(p: Dictionary, m: Dictionary, i: int) -> Array:
	var t: float = i * m.dt
	var e := PackedFloat64Array()
	for j in 3:
		var a: int = clampi(i + j - 1, 0, m.re.size() - 1)
		e.append(m.re[a] * m.re[a] + m.im[a] * m.im[a])
	var bend := e[0] - 2.0 * e[1] + e[2]
	if bend < 0.0: t += m.dt * 0.5 * (e[0] - e[2]) / bend
	var snr := sqrt(_crest(e, 1))
	var chi := _chi(p, m, t)
	return [t + p.t0, snr, chi, GwDsp.reweighted(snr, chi)]

## What noise alone does in two detectors' triggers over `total` seconds of coincident data, by sliding one
## against the other in steps of SLIDE round the whole stretch: every pair whose delay is within WINDOW of a
## multiple of SLIDE is a false coincidence of one slide. {pairs (their combined SNRs, sorted, those that use a trigger within
## 0.1 s of `skip` left out), with (the same with them in), real (coincidences without a slide: [t, ρ]), seconds
## (of data the slides stand for)}. `use` is the trigger column to combine: 1 raw, 3 reweighted.
static func slides(a: Array, b: Array, total: float, use := 3, skip := NAN, least := 0.0) -> Dictionary:
	var out := PackedFloat64Array()
	var all := PackedFloat64Array()
	var real := []
	for x: Array in a:
		var mine: bool = absf(x[0] - skip) < 0.1
		for y: Array in b:
			var d: float = x[0] - y[0]
			var turns := roundf(d / SLIDE)
			if absf(d - turns * SLIDE) > WINDOW: continue
			var r := sqrt(x[use] * x[use] + y[use] * y[use])
			if turns == 0.0:
				real.append([x[0], r])
				continue
			if r < least: continue
			all.append(r)
			if not mine and not absf(y[0] - skip) < 0.1: out.append(r)
	out.sort()
	all.sort()
	return {"pairs": out, "with": all, "real": real, "seconds": total * maxf(floorf(total / SLIDE) - 1.0, 0.0)}

## How many of a sorted list are at least `v`.
static func above(sorted: PackedFloat64Array, v: float) -> int:
	return sorted.size() - sorted.bsearch(v)
