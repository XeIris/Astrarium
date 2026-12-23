class_name GwDsp
extends RefCounted

# Signal processing for strain data. Everything is static, takes and returns
# PackedFloat64Array and touches no shared state but the twiddle cache, so a worker may call
# any of it. Transforms approximate the continuous Fourier integral: x̃(f) = Σ x e^(−2πift) dt,
# in strain/Hz for strain. Spectral densities are one-sided. docs/physics/gravitational-waves.md.

static var _plans := {}
static var _lock := Mutex.new()

# TRANSFORMS

static func _twiddles(n: int) -> Array:
	_lock.lock()
	var p: Array = _plans.get(n, [])
	if p.is_empty():
		var c := PackedFloat64Array()
		var s := PackedFloat64Array()
		c.resize(n)
		s.resize(n)
		for i in n:
			var a := TAU * i / n
			c[i] = cos(a)
			s[i] = -sin(a)
		p = [c, s]
		_plans[n] = p
	_lock.unlock()
	return p

## Smallest power of two ≥ `n`.
static func pow2(n: int) -> int:
	var m := 1
	while m < n: m <<= 1
	return m

## Unnormalised complex transform of power-of-two length: [re, im] of Σ z e^(∓2πijk/n).
## The inputs are left alone.
static func cfft(re: PackedFloat64Array, im: PackedFloat64Array, inverse := false) -> Array:
	if inverse:
		# FFT of the swapped parts is the swapped inverse.
		var r := cfft(im, re)
		return [r[1], r[0]]
	var n := re.size()
	if n <= 1: return [re.duplicate(), im.duplicate()]
	var tw := _twiddles(n)
	var tc: PackedFloat64Array = tw[0]
	var ts: PackedFloat64Array = tw[1]
	var xr := re
	var xi := im
	var ar := PackedFloat64Array()
	var ai := PackedFloat64Array()
	var br := PackedFloat64Array()
	var bi := PackedFloat64Array()
	ar.resize(n)
	ai.resize(n)
	br.resize(n)
	bi.resize(n)
	var yr := ar
	var yi := ai
	var into_a := true
	var l := n
	var s := 1
	# Stockham autosort, radix 4: no bit reversal, and few enough passes for GDScript.
	while l >= 4:
		var m := l >> 2
		var n1 := s * m
		var n2 := n1 * 2
		var n3 := n1 * 3
		var s2 := s * 2
		var s3 := s * 3
		for p in m:
			var ip := p * s
			var c1 := tc[ip]
			var d1 := ts[ip]
			var c2 := tc[2 * ip]
			var d2 := ts[2 * ip]
			var c3 := tc[3 * ip]
			var d3 := ts[3 * ip]
			var o := 4 * ip
			for q in s:
				var i0 := ip + q
				var i1 := i0 + n1
				var i2 := i0 + n2
				var i3 := i0 + n3
				var pr := xr[i0] + xr[i2]
				var pi_ := xi[i0] + xi[i2]
				var mr := xr[i0] - xr[i2]
				var mi := xi[i0] - xi[i2]
				var qr := xr[i1] + xr[i3]
				var qi := xi[i1] + xi[i3]
				var nr := xr[i1] - xr[i3]
				var ni := xi[i1] - xi[i3]
				var j := o + q
				yr[j] = pr + qr
				yi[j] = pi_ + qi
				var ur := mr + ni
				var ui := mi - nr
				yr[j + s] = ur * c1 - ui * d1
				yi[j + s] = ur * d1 + ui * c1
				ur = pr - qr
				ui = pi_ - qi
				yr[j + s2] = ur * c2 - ui * d2
				yi[j + s2] = ur * d2 + ui * c2
				ur = mr - ni
				ui = mi + nr
				yr[j + s3] = ur * c3 - ui * d3
				yi[j + s3] = ur * d3 + ui * c3
		xr = yr
		xi = yi
		into_a = not into_a
		yr = ar if into_a else br
		yi = ai if into_a else bi
		l = m
		s <<= 2
	if l == 2:
		var h := n >> 1
		for q in h:
			var pr := xr[q]
			var pi_ := xi[q]
			var qr := xr[q + h]
			var qi := xi[q + h]
			yr[q] = pr + qr
			yi[q] = pi_ + qi
			yr[q + h] = pr - qr
			yi[q + h] = pi_ - qi
		xr = yr
		xi = yi
	return [xr, xi]

## [re, im] of the n/2 + 1 positive-frequency bins of a real series, unnormalised.
static func rfft(x: PackedFloat64Array) -> Array:
	var n := x.size()
	var h := n >> 1
	var a := PackedFloat64Array()
	var b := PackedFloat64Array()
	a.resize(h)
	b.resize(h)
	for i in h:
		a[i] = x[2 * i]
		b[i] = x[2 * i + 1]
	var z := cfft(a, b)
	a = z[0]
	b = z[1]
	var tw := _twiddles(n)
	var tc: PackedFloat64Array = tw[0]
	var ts: PackedFloat64Array = tw[1]
	var re := PackedFloat64Array()
	var im := PackedFloat64Array()
	re.resize(h + 1)
	im.resize(h + 1)
	re[0] = a[0] + b[0]
	re[h] = a[0] - b[0]
	for k in range(1, h):
		var m := h - k
		var er := 0.5 * (a[k] + a[m])
		var ei := 0.5 * (b[k] - b[m])
		var or_ := 0.5 * (b[k] + b[m])
		var oi := 0.5 * (a[m] - a[k])
		re[k] = er + or_ * tc[k] - oi * ts[k]
		im[k] = ei + or_ * ts[k] + oi * tc[k]
	return [re, im]

## The real series of `n` samples whose positive-frequency bins are given; bins missing at the
## top are zero. irfft(rfft(x)) = x.
static func irfft(re: PackedFloat64Array, im: PackedFloat64Array, n: int) -> PackedFloat64Array:
	var h := n >> 1
	if re.size() < h + 1:
		re = re.duplicate()
		im = im.duplicate()
		re.resize(h + 1)
		im.resize(h + 1)
	var tw := _twiddles(n)
	var tc: PackedFloat64Array = tw[0]
	var ts: PackedFloat64Array = tw[1]
	var a := PackedFloat64Array()
	var b := PackedFloat64Array()
	a.resize(h)
	b.resize(h)
	a[0] = 0.5 * (re[0] + re[h])
	b[0] = 0.5 * (re[0] - re[h])
	for k in range(1, h):
		var m := h - k
		var er := 0.5 * (re[k] + re[m])
		var ei := 0.5 * (im[k] - im[m])
		var dr := 0.5 * (re[k] - re[m])
		var di := 0.5 * (im[k] + im[m])
		# (d)·e^(+2πik/n), then z = e + i·o.
		var or_ := dr * tc[k] + di * ts[k]
		var oi := di * tc[k] - dr * ts[k]
		a[k] = er - oi
		b[k] = ei + or_
	var z := cfft(a, b, true)
	a = z[0]
	b = z[1]
	var x := PackedFloat64Array()
	x.resize(n)
	var g := 1.0 / h
	for i in h:
		x[2 * i] = a[i] * g
		x[2 * i + 1] = b[i] * g
	return x

## x̃(f) in units of x per Hz, bins 0…n/2 at 1/duration.
static func spectrum(x: PackedFloat64Array, fs: float) -> Array:
	var z := rfft(x)
	_scale(z[0], 1.0 / fs)
	_scale(z[1], 1.0 / fs)
	return z

## The series whose x̃(f) is given.
static func series(re: PackedFloat64Array, im: PackedFloat64Array, n: int, fs: float) -> PackedFloat64Array:
	var x := irfft(re, im, n)
	_scale(x, fs)
	return x

static func _scale(x: PackedFloat64Array, k: float) -> void:
	for i in x.size(): x[i] *= k

# WINDOWS

## A copy with cosine ends `ramp` samples long, and its mean taken off first.
static func taper(x: PackedFloat64Array, ramp: int) -> PackedFloat64Array:
	var n := x.size()
	var mean := 0.0
	for v in x: mean += v
	mean /= maxi(n, 1)
	var y := x.duplicate()
	for i in n: y[i] -= mean
	for i in mini(ramp, n / 2):
		var w := 0.5 - 0.5 * cos(PI * (i + 0.5) / ramp)
		y[i] *= w
		y[n - 1 - i] *= w
	return y

## Cut a glitch out in place: `x` is brought to zero for `half` s either side of `t` (s from its start), over
## cosine ramps of `ramp` s outside that.
static func gate(x: PackedFloat64Array, fs: float, t: float, half: float, ramp := 0.25) -> void:
	for i in range(maxi(int((t - half - ramp) * fs), 0), mini(int((t + half + ramp) * fs) + 2, x.size())):
		var u := (absf(i / fs - t) - half) / ramp
		x[i] *= 0.0 if u <= 0.0 else 0.5 - 0.5 * cos(PI * minf(u, 1.0))

# SPECTRAL DENSITY

## Welch's estimate from Hann segments of `seg` samples (a power of two), half overlapped:
## {df, s, n}: s one-sided, units²/Hz; n segments. From six segments up it is the median, which
## a glitch or a signal in one of them cannot move; with fewer there is only the mean.
static func welch(x: PackedFloat64Array, fs: float, seg: int) -> Dictionary:
	var hop := seg >> 1
	var win := PackedFloat64Array()
	win.resize(seg)
	var w2 := 0.0
	for i in seg:
		win[i] = 0.5 - 0.5 * cos(TAU * i / seg)
		w2 += win[i] * win[i]
	var k := 2.0 / (fs * w2)
	var bins := hop + 1
	var rows: Array[PackedFloat64Array] = []
	var at := 0
	while at + seg <= x.size():
		var mean := 0.0
		for i in seg: mean += x[at + i]
		mean /= seg
		var y := PackedFloat64Array()
		y.resize(seg)
		for i in seg: y[i] = (x[at + i] - mean) * win[i]
		var z := rfft(y)
		var re: PackedFloat64Array = z[0]
		var im: PackedFloat64Array = z[1]
		var p := PackedFloat64Array()
		p.resize(bins)
		for i in bins: p[i] = k * (re[i] * re[i] + im[i] * im[i])
		rows.append(p)
		at += hop
	var s := PackedFloat64Array()
	s.resize(bins)
	var m := rows.size()
	if m == 0: return {"df": fs / seg, "s": s, "n": 0}
	if m < 6:
		for i in bins:
			var t := 0.0
			for r in rows: t += r[i]
			s[i] = t / m
	else:
		var g := 1.0 / median_bias(m)
		var col := PackedFloat64Array()
		col.resize(m)
		for i in bins:
			for j in m: col[j] = rows[j][i]
			col.sort()
			s[i] = g * (col[m >> 1] if m & 1 else 0.5 * (col[(m >> 1) - 1] + col[m >> 1]))
	return {"df": fs / seg, "s": s, "n": m}

## The median of `n` exponential deviates of unit mean (Allen et al. 2012, appendix B).
static func median_bias(n: int) -> float:
	var out := 0.0
	for k in range(1, (n if n & 1 else n - 1) + 1): out += (1.0 if k & 1 else -1.0) / k
	return out

## A density resampled to `bins` bins of `df`, linear in the logarithm.
static func resample(psd: Dictionary, df: float, bins: int) -> PackedFloat64Array:
	var src: PackedFloat64Array = psd.s
	var out := PackedFloat64Array()
	out.resize(bins)
	var r := df / float(psd.df)
	if absf(r - 1.0) < 1e-9 and src.size() >= bins: return src.slice(0, bins)
	var top := src.size() - 1
	for i in bins:
		var x := i * r
		var j := mini(int(x), top - 1)
		var a := maxf(src[j], 1e-300)
		var b := maxf(src[j + 1], 1e-300)
		out[i] = a * pow(b / a, minf(x - j, 1.0))
	return out

# FILTERS

## Gain of a band-pass (0 leaves an edge out): a 4th-order Butterworth run forwards and
## backwards, so no phase.
static func band_gain(f: float, lo: float, hi: float) -> float:
	var g := 1.0
	if lo > 0.0: g = 0.0 if f <= 0.0 else 1.0 / (1.0 + pow(lo / f, 8.0))
	if hi > 0.0: g /= 1.0 + pow(f / hi, 8.0)
	return g

## The gain at each of `bins` bins: the band, `notches` [[f0, half-width], …] cut out of it, and
## division by the noise when `psd` is given.
static func gain(bins: int, df: float, fs: float, lo: float, hi: float, notches: Array, psd: Variant) -> PackedFloat64Array:
	var g := PackedFloat64Array()
	g.resize(bins)
	var s := PackedFloat64Array()
	if psd is Dictionary: s = resample(psd, df, bins)
	for i in bins:
		g[i] = band_gain(i * df, lo, hi)
		# √(2/(S fs)): unit variance a sample before the band is cut.
		if not s.is_empty(): g[i] *= sqrt(2.0 / (maxf(s[i], 1e-60) * fs))
	for row: Array in notches:
		var c := float(row[0])
		var w := float(row[1])
		for i in range(maxi(int((c - 4.0 * w) / df), 0), mini(int((c + 4.0 * w) / df) + 2, bins)):
			g[i] *= 1.0 - exp(-pow((i * df - c) / w, 4.0))
	return g

## A series put through the gains of `gain()`, its ends tapered over `ramp` samples.
static func filter(x: PackedFloat64Array, g: PackedFloat64Array, ramp: int) -> PackedFloat64Array:
	var z := rfft(taper(x, ramp))
	var re: PackedFloat64Array = z[0]
	var im: PackedFloat64Array = z[1]
	for i in mini(re.size(), g.size()):
		re[i] *= g[i]
		im[i] *= g[i]
	return irfft(re, im, x.size())

# MATCHED FILTER

## σ of a template: √(4 Σ |h̃|²/S df) over bins k0…k1, its SNR in this noise.
static func sigma(h: Array, s: PackedFloat64Array, df: float, k0: int, k1: int) -> float:
	var re: PackedFloat64Array = h[0]
	var im: PackedFloat64Array = h[1]
	var t := 0.0
	for k in range(k0, mini(k1, mini(re.size(), s.size()) - 1) + 1): t += (re[k] * re[k] + im[k] * im[k]) / s[k]
	return sqrt(4.0 * df * t)

## The complex matched filter over a stretch: z(t)/σ = 4∫ d̃ h̃* / S e^(2πift) df / σ, whose
## modulus is the SNR of a signal with the template's t = 0 at t. In noise alone each part is a
## unit normal. {re, im, dt, sigma}; the output has `m` samples (a power of two > k1) over the stretch.
static func matched(d: Array, h: Array, s: PackedFloat64Array, df: float, k0: int, k1: int, m: int) -> Dictionary:
	var dr: PackedFloat64Array = d[0]
	var di: PackedFloat64Array = d[1]
	var hr: PackedFloat64Array = h[0]
	var hi: PackedFloat64Array = h[1]
	var a := PackedFloat64Array()
	var b := PackedFloat64Array()
	a.resize(m)
	b.resize(m)
	var top := mini(mini(k1, m - 1), mini(mini(dr.size(), hr.size()), s.size()) - 1)
	var t := 0.0
	for k in range(k0, top + 1):
		var w := 1.0 / s[k]
		var x := hr[k]
		var y := hi[k]
		t += (x * x + y * y) * w
		a[k] = (dr[k] * x + di[k] * y) * w
		b[k] = (di[k] * x - dr[k] * y) * w
	var sg := sqrt(4.0 * df * t)
	if sg <= 0.0: return {"re": a, "im": b, "dt": 1.0 / (df * m), "sigma": 0.0}
	var z := cfft(a, b, true)
	a = z[0]
	b = z[1]
	var g := 4.0 * df / sg
	for i in m:
		a[i] *= g
		b[i] *= g
	return {"re": a, "im": b, "dt": 1.0 / (df * m), "sigma": sg}

## The filter's value at one instant `t` (s from the stretch's start), by direct sum: [re, im].
static func matched_at(d: Array, h: Array, s: PackedFloat64Array, df: float, k0: int, k1: int, sg: float, t: float) -> Array:
	var dr: PackedFloat64Array = d[0]
	var di: PackedFloat64Array = d[1]
	var hr: PackedFloat64Array = h[0]
	var hi: PackedFloat64Array = h[1]
	var top := mini(k1, mini(mini(dr.size(), hr.size()), s.size()) - 1)
	var c := cos(TAU * df * t)
	var e := sin(TAU * df * t)
	var pr := cos(TAU * df * t * k0)
	var pi_ := sin(TAU * df * t * k0)
	var x := 0.0
	var y := 0.0
	for k in range(k0, top + 1):
		var w := 1.0 / s[k]
		var a := (dr[k] * hr[k] + di[k] * hi[k]) * w
		var b := (di[k] * hr[k] - dr[k] * hi[k]) * w
		x += a * pr - b * pi_
		y += a * pi_ + b * pr
		var q := pr * c - pi_ * e
		pi_ = pr * e + pi_ * c
		pr = q
	return [x * 4.0 * df / sg, y * 4.0 * df / sg]

## The loudest sample of a matched() result between `t0` and `t1` (s from the stretch's
## start), refined between samples by the direct sum: {t, snr, re, im, phase}.
static func peak(m: Dictionary, d: Array, h: Array, s: PackedFloat64Array, df: float, k0: int, k1: int, t0: float, t1: float) -> Dictionary:
	var a: PackedFloat64Array = m.re
	var b: PackedFloat64Array = m.im
	var dt: float = m.dt
	var best := -1.0
	var at := -1
	for i in range(clampi(ceili(t0 / dt), 0, a.size() - 1), clampi(int(t1 / dt), 0, a.size() - 1) + 1):
		var e := a[i] * a[i] + b[i] * b[i]
		if e > best:
			best = e
			at = i
	if at < 0 or m.sigma <= 0.0: return {"t": t0, "snr": 0.0, "re": 0.0, "im": 0.0, "phase": 0.0}
	# Golden-section search inside the two neighbouring samples.
	var lo := (at - 1) * dt
	var hi := (at + 1) * dt
	var g := 0.6180339887498949
	var x1 := hi - g * (hi - lo)
	var x2 := lo + g * (hi - lo)
	var v1 := _power(matched_at(d, h, s, df, k0, k1, m.sigma, x1))
	var v2 := _power(matched_at(d, h, s, df, k0, k1, m.sigma, x2))
	for i in 9:
		if v1 > v2:
			hi = x2
			x2 = x1
			v2 = v1
			x1 = hi - g * (hi - lo)
			v1 = _power(matched_at(d, h, s, df, k0, k1, m.sigma, x1))
		else:
			lo = x1
			x1 = x2
			v1 = v2
			x2 = lo + g * (hi - lo)
			v2 = _power(matched_at(d, h, s, df, k0, k1, m.sigma, x2))
	var t := 0.5 * (lo + hi)
	var z := matched_at(d, h, s, df, k0, k1, m.sigma, t)
	return {"t": t, "snr": sqrt(_power(z)), "re": z[0], "im": z[1], "phase": atan2(z[1], z[0])}

static func _power(z: Array) -> float:
	return z[0] * z[0] + z[1] * z[1]

## Allen's χ² per degree of freedom for a trigger at `t`: the template cut into `p` bands of
## equal expected SNR, each compared with its share. About 1 for the signal the template
## describes; a glitch puts its power in the wrong bands.
static func chisq(d: Array, h: Array, s: PackedFloat64Array, df: float, k0: int, k1: int, sg: float, t: float, p := 8) -> float:
	var hr: PackedFloat64Array = h[0]
	var hi: PackedFloat64Array = h[1]
	var dr: PackedFloat64Array = d[0]
	var di: PackedFloat64Array = d[1]
	var top := mini(k1, mini(mini(dr.size(), hr.size()), s.size()) - 1)
	var share := sg * sg / (4.0 * df * p)
	var xs := []
	var acc := 0.0
	var x := 0.0
	var y := 0.0
	var c := cos(TAU * df * t)
	var e := sin(TAU * df * t)
	var pr := cos(TAU * df * t * k0)
	var pi_ := sin(TAU * df * t * k0)
	var tx := 0.0
	var ty := 0.0
	for k in range(k0, top + 1):
		var w := 1.0 / s[k]
		var a := (dr[k] * hr[k] + di[k] * hi[k]) * w
		var b := (di[k] * hr[k] - dr[k] * hi[k]) * w
		acc += (hr[k] * hr[k] + hi[k] * hi[k]) * w
		x += a * pr - b * pi_
		y += a * pi_ + b * pr
		var q := pr * c - pi_ * e
		pi_ = pr * e + pi_ * c
		pr = q
		if acc >= share * (xs.size() + 1) and xs.size() < p - 1 or k == top:
			var got := 0.0 if xs.is_empty() else float(xs[-1][3])
			xs.append([x, y, acc - got, acc])
			tx += x
			ty += y
			x = 0.0
			y = 0.0
	if acc <= 0.0 or xs.size() < 2: return 1.0
	var out := 0.0
	var u := 4.0 * df / sg
	for r: Array in xs:
		# Uneven bands are weighted by the share they really hold.
		var f: float = float(r[2]) / acc
		if f <= 0.0: continue
		out += (pow((r[0] - f * tx) * u, 2.0) + pow((r[1] - f * ty) * u, 2.0)) / f
	return out / (2.0 * xs.size() - 2.0)

## The SNR marked down by χ² (Usman et al. 2016, eq. 4): unchanged for χ²ᵣ ≤ 1.
static func reweighted(snr: float, chi: float) -> float:
	return snr if chi <= 1.0 else snr / pow(0.5 * (1.0 + chi * chi * chi), 1.0 / 6.0)

# TIME–FREQUENCY

## A constant-Q map of whitened data: `rows` frequencies spaced evenly in log between f0 and f1,
## energy in units of its mean in noise (so noise is exponential with mean 1). `w` is the
## spectrum of a series of unit variance a sample at `fs`. {rows, cols, e, dt}: e row by row, lowest
## frequency first, cols samples over the whole stretch.
static func q_map(w: Array, fs: float, df: float, f0: float, f1: float, rows: int, q: float, cols: int) -> Dictionary:
	var wr: PackedFloat64Array = w[0]
	var wi: PackedFloat64Array = w[1]
	var out := PackedFloat64Array()
	out.resize(rows * cols)
	for r in rows:
		var f := f0 * pow(f1 / f0, (r + 0.5) / rows)
		# Gaussian in frequency; Q = f / (√2 σ_f), the Q of a sine-Gaussian.
		var sf := f / (q * sqrt(2.0))
		var a := PackedFloat64Array()
		var b := PackedFloat64Array()
		a.resize(cols)
		b.resize(cols)
		var c := roundi(f / df)
		var span := mini(int(3.5 * sf / df), cols / 2 - 1)
		var norm := 0.0
		for i in range(-span, span + 1):
			var k := c + i
			if k <= 0 or k >= wr.size(): continue
			var u := i * df / sf
			var g := exp(-0.5 * u * u)
			norm += g * g
			var j := i if i >= 0 else i + cols
			a[j] = wr[k] * g
			b[j] = wi[k] * g
		if norm <= 0.0: continue
		var z := cfft(a, b, true)
		a = z[0]
		b = z[1]
		# White noise of unit variance has |w̃|² = T/fs in every bin.
		var e := df * fs / norm
		var o := r * cols
		for i in cols: out[o + i] = (a[i] * a[i] + b[i] * b[i]) * e
	return {"rows": rows, "cols": cols, "e": out, "dt": 1.0 / (df * cols), "f0": f0, "f1": f1}

## Whitened data's power beyond noise in the loudest box of `widths` (s) in each `every` seconds:
## an SNR-like number, √(energy − its mean in noise). `bw` is the band's effective width, Hz.
static func excess(x: PackedFloat64Array, fs: float, bw: float, widths: Array, every: float, skip: int) -> PackedFloat64Array:
	var n := x.size()
	var cum := PackedFloat64Array()
	cum.resize(n + 1)
	for i in n: cum[i + 1] = cum[i] + x[i] * x[i]
	var per := roundi(every * fs)
	var cells := (n - 2 * skip) / per
	var out := PackedFloat64Array()
	out.resize(cells)
	var var_ := 2.0 * bw / fs
	for c in cells:
		var a := skip + c * per
		var best := 0.0
		for w: float in widths:
			var m := maxi(roundi(w * fs), 1)
			var stride := maxi(m / 8, 1)
			var i := a - m / 2
			while i < a + per - m / 2:
				if i >= 0 and i + m <= n: best = maxf(best, cum[i + m] - cum[i] - m * var_)
				i += stride
		out[c] = sqrt(best)
	return out
