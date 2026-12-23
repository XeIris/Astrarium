class_name Gbm
extends RefCounted

# Fermi's Gamma-ray Burst Monitor on 17 August 2017: fourteen crystals looking different ways, each
# counting gamma rays. Counts come in bins of 32 ms, drawn from a seed, for any stretch and any
# detector; the burst is folded from its published spectrum and pulse shape through a simple
# response. docs/physics/kilonova.md#the-gamma-rays.

const BIN := 0.032
const BLOCK := 128           # bins to a block of data: 4.096 s
const BANDS := ["10-50", "50-300", "300-1000"]
const EDGES := [[10.0, 50.0], [50.0, 300.0], [300.0, 1000.0]]
## Where each looks, spacecraft azimuth and zenith (°): Meegan et al. (2009), table 1.
const DET := {
	"n0": [45.9, 20.6], "n1": [45.1, 45.3], "n2": [58.4, 90.2], "n3": [314.9, 45.2], "n4": [303.2, 90.3], "n5": [3.4, 89.8],
	"n6": [224.9, 20.4], "n7": [224.6, 46.2], "n8": [236.6, 90.0], "n9": [135.2, 45.6], "n10": [123.7, 90.4], "n11": [183.7, 90.3],
	"b0": [0.0, 90.0], "b1": [180.0, 90.0],
}
const NAI := ["n0", "n1", "n2", "n3", "n4", "n5", "n6", "n7", "n8", "n9", "n10", "n11"]
const ALL := ["n0", "n1", "n2", "n3", "n4", "n5", "n6", "n7", "n8", "n9", "n10", "n11", "b0", "b1"]
## The spacecraft's axes at the burst, J2000 RA and Dec (°), solved from the four places its notices gave twice.
const AXES := {"x": [147.57, -42.80], "y": [237.30, 0.30], "z": [146.98, 47.20]}
## The trigger after the merger at Earth's centre, s; the notices went out 14 s after it.
const TRIGGER := 2.044598
const NOTICE := 14.0
## Goldstein et al. (2017): the pulse's peak from the trigger, its rise and decay, s; its spectrum (index, keV of
## the peak) and energy fluence (erg/cm², 10–1000 keV) over an interval; the tail's interval, temperature and fluence.
const PEAK := -0.114
const RISE := 0.129
const DECAY := 0.306
const PULSE := {"alpha": -0.62, "ep": 185.0, "fluence": 1.8e-7, "from": -0.320, "to": 0.256}
const TAIL := {"kt": 10.3, "fluence": 0.61e-7, "from": 0.832, "to": 1.984}
## The pulse starts where it reaches a tenth of its peak.
const TENTH := 1.5174271293851464    # √ln 10
## A quiet NaI crystal's counts a second per band, and a BGO's: the middle one is published (Meegan et al. 2009), the
## three together match Zhang et al. (2018); the split and the BGOs' are estimates.
const BACK := [560.0, 320.0, 150.0]
const BACK_BGO := [0.0, 90.0, 420.0]
## Stretches the flight software sums over side by side, s: some of its own (Meegan et al. 2009).
const WINDOWS := [0.064, 0.256, 0.512, 1.024]
const AREA := 126.7          # cm², a 12.7 cm disc
const KEV := 1.602177e-9     # erg

var seed := 1
## Seconds of data: until the South Atlantic Anomaly, where the detectors are switched off.
var from := -600.0
var until := INF
var burst := true
var _blocks := {}
var _gain := {}
static var _fold := []

func _init(s: int) -> void:
	seed = s

# DIRECTIONS

## The spacecraft's axes as J2000 vectors, squared up.
static func axes() -> Array:
	var z := EarthFrame.radec_vec(deg_to_rad(AXES.z[0]), deg_to_rad(AXES.z[1]))
	var x := EarthFrame.radec_vec(deg_to_rad(AXES.x[0]), deg_to_rad(AXES.x[1]))
	x = x.sub(z.scaled(x.dot(z))).normalized()
	return [x, z.cross(x), z]

## A J2000 direction in the spacecraft's frame.
static func to_craft(d: DVec3, a: Array) -> DVec3:
	return DVec3.new(d.dot(a[0]), d.dot(a[1]), d.dot(a[2]))

static func looks(det: String) -> DVec3:
	var az := deg_to_rad(DET[det][0])
	var ze := deg_to_rad(DET[det][1])
	return DVec3.new(sin(ze) * cos(az), sin(ze) * sin(az), cos(ze))

## A detector's look on the sky, J2000.
static func on_sky(det: String, a: Array) -> DVec3:
	var l := looks(det)
	return (a[0] as DVec3).scaled(l.x).add((a[1] as DVec3).scaled(l.y)).add((a[2] as DVec3).scaled(l.z))

## Degrees between a detector's look and a direction in the craft's frame.
static func off_axis(det: String, d: DVec3) -> float:
	return rad_to_deg(acos(clampf(looks(det).dot(d), -1.0, 1.0)))

## What a crystal catches of a source at `d` (craft frame) as a share of one straight ahead: the
## disc's projection and a little through its edge, nothing through the spacecraft.
static func response(det: String, d: DVec3) -> float:
	var c := looks(det).dot(d)
	if det == "b0" or det == "b1": return 0.0 if c < -0.4 else 0.8
	# Detectors 0–5 stand on the sunward side, 6–11 on the other, with the craft between.
	var side := 1.0 if NAI.find(det) < 6 else -1.0
	if d.x * side < -0.15 and d.z < 0.6: return 0.0
	if c <= -0.1: return 0.0
	# The edge is an eighth of the face; the longer way through a tilted crystal and light scattered off the craft
	# and the air bring it to a fifth (an estimate).
	return maxf(c, 0.0) + 0.2 * sqrt(1.0 - c * c)

# THE BURST

## Light curve of the pulse and of the soft tail at `t` s after the trigger, each 1 at its height.
static func pulse(t: float) -> float:
	var u := (t - PEAK) / (RISE if t < PEAK else DECAY)
	return exp(-u * u)

static func tail(t: float) -> float:
	var a: float = TAIL.from
	var b: float = TAIL.to
	return 0.0 if t < a or t > b else pow(sin(PI * (t - a) / (b - a)), 2.0)

## Share of photons of `e` keV stopped in 1.27 cm of NaI behind its window: a fit by eye to its absorption lengths.
static func stops(e: float) -> float:
	return (1.0 - exp(-1.5 * pow(200.0 / e, 2.2) - 0.25)) * exp(-pow(9.0 / e, 3.0))

## Counts a second per band at the height of the pulse and of the tail, from a crystal facing the source:
## the published fluences spread over the published shapes. [[pulse…], [tail…]].
static func fold() -> Array:
	if not _fold.is_empty(): return _fold
	var out := []
	for k in 2:
		var spec := func(e: float) -> float:
			if k == 0: return pow(e / 100.0, PULSE.alpha) * exp(-(2.0 + PULSE.alpha) * e / PULSE.ep)
			return e * e / (exp(e / TAIL.kt) - 1.0)
		var energy := 0.0
		var got := [0.0, 0.0, 0.0]
		var n := 300
		for i in n:
			var e := 10.0 * pow(100.0, (i + 0.5) / n)
			var de := e * log(100.0) / n
			energy += spec.call(e) * e * de * KEV
			for b in 3:
				if e >= EDGES[b][0] and e < EDGES[b][1]: got[b] += spec.call(e) * stops(e) * de
		var row: Dictionary = PULSE if k == 0 else TAIL
		var span := 0.0
		for i in 400:
			var t := lerpf(row.from, row.to, (i + 0.5) / 400.0)
			span += (pulse(t) if k == 0 else tail(t)) * (float(row.to) - float(row.from)) / 400.0
		out.append(got.map(func(g): return g * AREA * float(row.fluence) / energy / span))
	_fold = out
	return out

# COUNTS

## Counts a second expected of a detector in a band with nothing in the sky, `t` s from the merger: slow
## changes round the orbit, each detector's own.
func background(det: String, band: int, t: float) -> float:
	var base: float = BACK_BGO[band] if det[0] == "b" else BACK[band]
	var g: Array = _gain.get(det, [])
	if g.is_empty():
		var r := RandomNumberGenerator.new()
		r.seed = hash([seed, det, "gain"])
		g = [r.randf_range(0.93, 1.07), r.randf() * TAU, r.randf_range(0.02, 0.06), r.randf() * TAU]
		_gain[det] = g
	return base * g[0] * (1.0 + g[2] * sin(TAU * t / 5730.0 + g[1]) + 0.008 * sin(TAU * t / 310.0 + g[3]))

## A Poisson draw: exact where the mean is small, else a normal deviate bent to the right skewness.
static func draw(rng: RandomNumberGenerator, m: float) -> float:
	if m < 8.0: return Imager.poisson(rng, m)
	var z := rng.randfn()
	return maxf(roundf(m + sqrt(m) * z + (z * z - 1.0) / 6.0), 0.0)

## Counts in block `k` (its first bin is k × BLOCK from the trigger… the merger): per detector and band, BLOCK numbers.
func _block(k: int) -> Dictionary:
	if _blocks.has(k): return _blocks[k]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, k, "gbm"])
	var a := axes()
	var d := to_craft(KnData.dir(), a)
	var f := fold()
	var out := {}
	for det: String in ALL:
		var see := response(det, d) if burst else 0.0
		for b in 3:
			var x := PackedFloat32Array()
			x.resize(BLOCK)
			var mean := background(det, b, (k + 0.5) * BLOCK * BIN) * BIN
			for i in BLOCK:
				var t := (k * BLOCK + i + 0.5) * BIN - TRIGGER
				var m := mean
				if see > 0.0 and t > -0.8 and t < 2.2: m += see * BIN * (f[0][b] * pulse(t) + f[1][b] * tail(t))
				x[i] = draw(rng, m)
			out[det + ":" + BANDS[b]] = x
	if _blocks.size() > 400: _blocks.clear()
	_blocks[k] = out
	return out

## Counts summed over detectors in a band from `t0` to `t1` (s from the merger) in steps of `step`
## bins of 32 ms: {t (the first bin's start), dt, n}. Nothing before `from` or after `until`.
func counts(dets: Array, band: String, t0: float, t1: float, step := 1) -> Dictionary:
	var i0 := ceili(maxf(t0, from) / (BIN * step)) * step
	var i1 := floori(minf(t1, until) / (BIN * step)) * step
	var out := PackedFloat32Array()
	out.resize(maxi((i1 - i0) / step, 0))
	var i := i0
	while i < i1:
		var k := floori(float(i) / BLOCK)
		var end := mini((k + 1) * BLOCK, i1)
		var b := _block(k)
		for det: String in dets:
			var x: PackedFloat32Array = b[det + ":" + band]
			for j in range(i, end): out[(j - i0) / step] += x[j - k * BLOCK]
		i = end
	return {"t": i0 * BIN, "dt": BIN * step, "n": out}

# THE TRIGGER

## The first moment between `t0` and `t1` when two detectors stand `sigma` above the last 17 s in `band`, summing
## over `width` s: {t, det: [[name, sigma], …]} or {}. The flight software's rule.
func trigger(t0: float, t1: float, band: String, width: float, sigma: float) -> Dictionary:
	var w := maxi(roundi(width / BIN), 1)
	var hop := maxi(w / 4, 1)
	var past := 17.0
	var a := t0 - past - 4.0
	var sums := {}
	var first := 0.0
	var n := 0
	for det: String in NAI:
		var c := counts([det], band, a, t1)
		var s := PackedFloat64Array()
		s.resize(c.n.size() + 1)
		for i in c.n.size(): s[i + 1] = s[i] + c.n[i]
		sums[det] = s
		first = c.t
		n = c.n.size()
	var back := int(past / BIN)
	# The background stops 4 s short of the window, or a burst would raise its own bar.
	var gap := int(4.0 / BIN)
	var i := maxi(roundi((t0 - first) / BIN), back + gap)
	while i + w <= n:
		var hits := []
		for det: String in NAI:
			var s: PackedFloat64Array = sums[det]
			var b := (s[i - gap] - s[i - gap - back]) * w / back
			var x := (s[i + w] - s[i] - b) / sqrt(maxf(b, 1.0))
			if x >= sigma: hits.append([det, x])
		if hits.size() >= 2: return {"t": first + (i + w) * BIN, "det": hits, "width": width, "band": band}
		i += hop
	return {}

## The earliest of the triggers over several `widths` run side by side, as the flight software runs its own.
func first(t0: float, t1: float, band: String, widths: Array, sigma: float) -> Dictionary:
	var out := {}
	for w: float in widths:
		var got := trigger(t0, t1 + w, band, w, sigma + (0.5 if w < 0.1 else 0.0))
		if not got.is_empty() and (out.is_empty() or got.t < out.t): out = got
	return out

# MEASURING THE BURST

## A straight-line background under a stretch, from the data either side of it: [counts/s at t = 0, slope].
static func line(t: PackedFloat64Array, y: PackedFloat64Array) -> Array:
	var n := t.size()
	var sx := 0.0; var sy := 0.0; var sxx := 0.0; var sxy := 0.0
	for i in n:
		sx += t[i]; sy += y[i]; sxx += t[i] * t[i]; sxy += t[i] * y[i]
	var d := n * sxx - sx * sx
	if n < 3 or absf(d) < 1e-12: return [sy / maxf(n, 1.0), 0.0]
	var b := (n * sxy - sx * sy) / d
	return [(sy - b * sx) / n, b]

## The light curve round a chosen stretch, with the background fitted to 30 s either side: {t0, dt, n (counts per bin of the
## stretch widened by `more`), back (expected per bin), net, err, snr}.
func around(dets: Array, band: String, a: float, b: float, more := 1.5) -> Dictionary:
	var tt := PackedFloat64Array()
	var yy := PackedFloat64Array()
	for side: Array in [[a - 32.0, a - 2.0], [b + 4.0, b + 34.0]]:
		var c := counts(dets, band, side[0], side[1], 16)
		for i in c.n.size():
			tt.append(c.t + (i + 0.5) * c.dt)
			yy.append(c.n[i] / c.dt)
	var l := line(tt, yy)
	var c := counts(dets, band, a - more, b + more)
	var back := PackedFloat64Array()
	var net := 0.0
	var under := 0.0
	for i in c.n.size():
		var t: float = c.t + (i + 0.5) * BIN
		back.append((l[0] + l[1] * t) * BIN)
		if t >= a and t < b:
			net += c.n[i] - back[i]
			under += back[i]
	return {"t0": c.t, "dt": BIN, "n": c.n, "back": back, "net": net, "under": under, "err": sqrt(maxf(net, 0.0) + under * (1.0 + under / maxf(yy.size() * 0.512 * l[0], 1.0))), "snr": net / sqrt(maxf(under, 1.0))}

## Fit the pulse's shape to a stretch by likelihood, then to copies of the fit with fresh noise for the error:
## {start (s from the merger, where it reaches a tenth of its peak), sigma, peak, rise, decay, height, ok, sure (σ over no pulse)}.
static func fit_pulse(c: Dictionary, a: float, b: float, seed_: int, copies := 36) -> Dictionary:
	var best := _fit(c.n, c, a, b)
	var out := {"start": best[1] - TENTH * best[2], "peak": best[1], "rise": best[2], "decay": best[3], "height": best[0] / BIN, "ok": best[4], "sure": sqrt(2.0 * maxf(best[5], 0.0))}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_, "copies"])
	var s := PackedFloat64Array()
	for k in copies:
		var fake := PackedFloat32Array()
		for i in c.n.size(): fake.append(draw(rng, c.back[i] + best[0] * shape(c.t0 + (i + 0.5) * BIN, best)))
		var f := _fit(fake, c, a, b)
		s.append(f[1] - TENTH * f[2])
	s.sort()
	# From the quantiles: a copy that lost the pulse altogether should not set the error.
	out.sigma = maxf(0.5 * (s[int(0.84 * copies)] - s[int(0.16 * copies)]), 0.01)
	return out

static func shape(t: float, p: Array) -> float:
	var u: float = (t - p[1]) / (p[2] if t < p[1] else p[3])
	return exp(-u * u)

## [height (counts/bin), peak time, rise, decay, ok] of greatest Poisson likelihood; the height is solved for inside.
static func _fit(n: PackedFloat32Array, c: Dictionary, a: float, b: float) -> Array:
	var best := [0.0, 0.5 * (a + b), 0.15, 0.3, false]
	var top := -INF
	var score := func(p: Array) -> Array:
		# One Newton solve for the height with the shape held.
		var i0 := maxi(int((p[1] - 3.0 * p[2] - c.t0) / BIN), 0)
		var i1 := mini(int((p[1] + 3.0 * p[3] - c.t0) / BIN) + 1, n.size())
		var f := PackedFloat64Array()
		for i in range(i0, i1): f.append(shape(c.t0 + (i + 0.5) * BIN, p))
		var h := 1.0
		for k in 7:
			var g := 0.0
			var gg := 0.0
			for i in f.size():
				var m: float = c.back[i0 + i] + h * f[i]
				g += f[i] * (n[i0 + i] / m - 1.0)
				gg += f[i] * f[i] * n[i0 + i] / (m * m)
			h = maxf(h + g / maxf(gg, 1e-9), 0.0)
		var l := 0.0
		for i in f.size():
			var m: float = c.back[i0 + i] + h * f[i]
			l += n[i0 + i] * log(m / c.back[i0 + i]) - h * f[i]
		# Priors a burst this short allows: widths of tens of milliseconds to a second.
		l -= 0.5 * pow(log(p[2] / 0.15) / 0.9, 2.0) + 0.5 * pow(log(p[3] / 0.35) / 0.9, 2.0)
		return [l, h]
	for t: float in range(0, maxi(int((b - a) / 0.06), 1)).map(func(i): return a + (i + 0.5) * 0.06):
		for r: float in [0.08, 0.2]:
			for d: float in [0.15, 0.4]:
				var p := [0.0, t, r, d]
				var s: Array = score.call(p)
				if s[0] > top:
					top = s[0]
					best = [s[1], t, r, d, true]
	var step := [0.0, 0.03, 0.25, 0.25]
	for round_ in 7:
		var moved := true
		while moved:
			moved = false
			for k in range(1, 4):
				for sgn: float in [-1.0, 1.0]:
					var p := best.duplicate()
					p[k] = p[k] + sgn * step[k] if k == 1 else clampf(p[k] * exp(sgn * step[k]), 0.02, 1.5)
					if p[1] < a - 0.5 or p[1] > b + 0.5: continue
					var s: Array = score.call(p)
					if s[0] > top + 1e-6:
						top = s[0]
						best = [s[1], p[1], p[2], p[3], true]
						moved = true
		for k in 4: step[k] *= 0.5
	best[4] = top > 8.0
	best.append(top)
	return best

## T90: from where the running total of counts over background passes 5% to where it passes 95% of the burst's
## own, within [a, b]: [T90, start].
static func t90(c: Dictionary, a: float, b: float) -> Array:
	var sum := PackedFloat64Array([0.0])
	var ts := PackedFloat64Array()
	for i in c.n.size():
		var t: float = c.t0 + i * BIN
		if t < a or t >= b: continue
		ts.append(t)
		sum.append(sum[-1] + c.n[i] - c.back[i])
	if ts.is_empty() or sum[-1] <= 0.0: return [NAN, NAN]
	# The total wanders with the noise, so it passes a level more than once: half way between the first and last times.
	var at := func(level: float) -> float:
		var first := -1
		var last := 0
		for i in ts.size():
			if sum[i + 1] >= level and first < 0: first = i
			if sum[i + 1] < level: last = i + 1
		return 0.5 * (ts[maxi(first, 0)] + ts[mini(last, ts.size() - 1)])
	var lo: float = at.call(0.05 * sum[-1])
	var hi: float = at.call(0.95 * sum[-1])
	return [hi - lo, lo]

# WHERE FROM

## The sky as the twelve NaI rates between a and b allow it: GwSky's kind of map {pix, a50, a90, step}. Each direction
## predicts how the counts share out; the published 7.6° of systematic error is folded in, and what the Earth hides is left out.
func locate(band: String, a: float, b: float, step := 4.0) -> Dictionary:
	var ax := axes()
	var net := []
	var vary := []
	for det: String in NAI:
		var c := around([det], band, a, b, 0.0)
		net.append(c.net)
		vary.append(maxf(c.under, 1.0) + maxf(c.net, 0.0))
	var here: DVec3 = SpaceVantage.orbit("fermi", KnData.DAY0 + (KnData.SEC0 + a) / KnData.DAY)[0]
	var bands := roundi(180.0 / step)
	var pix := []
	var top := -INF
	for i in bands:
		var dec := PI * 0.5 - (i + 0.5) * PI / bands
		var n := maxi(roundi(360.0 / step * cos(dec)), 1)
		for j in n:
			var ra := (j + 0.5) * TAU / n
			var dir := EarthFrame.radec_vec(ra, dec)
			if SpaceVantage.clearance(here, dir) < 0.0: continue
			var d := to_craft(dir, ax)
			var x := 0.0
			var y := 0.0
			var r := []
			for k in 12:
				var q := response(NAI[k], d)
				r.append(q)
				x += q * net[k] / vary[k]
				y += q * q / vary[k]
			if y <= 0.0: continue
			var h := maxf(x / y, 0.0)
			var chi := 0.0
			for k in 12: chi += pow(net[k] - h * r[k], 2.0) / vary[k]
			# The unknown brightness integrated over, flat in its logarithm.
			var l := -0.5 * chi - 0.5 * log(y) - log(maxf(h, 1.0))
			top = maxf(top, l)
			pix.append({"dir": dir, "ra": ra, "dec": dec, "l": l, "omega": cos(dec) * TAU / n * PI / bands})
	# The systematic error: 7.6° holds 68% of the tries, a two-dimensional normal of 7.6°/1.51.
	var s2 := pow(deg_to_rad(7.6 / 1.51), 2.0)
	var likely := pix.filter(func(q): return q.l > top - 14.0)
	var total := 0.0
	for q: Dictionary in pix:
		var p := 0.0
		for o: Dictionary in likely:
			var c := (q.dir as DVec3).dot(o.dir)
			if c > 0.85: p += exp(o.l - top + (c - 1.0) / s2) * o.omega
		q.p = p * q.omega
		total += q.p
	pix = pix.filter(func(q): return q.p > total * 1e-9)
	pix.sort_custom(func(m, n): return m.p / m.omega > n.p / n.omega)
	var sum := 0.0
	var a50 := 0.0
	var a90 := 0.0
	var mean := DVec3.new()
	for q: Dictionary in pix:
		q.p /= total
		var sq: float = q.omega * pow(rad_to_deg(1.0), 2.0)
		if sum < 0.5: a50 += sq
		if sum < 0.9: a90 += sq
		sum += q.p
		q.sum = sum
		mean = mean.add((q.dir as DVec3).scaled(q.p))
	return {"pix": pix, "a50": a50, "a90": a90, "dist": [], "step": step, "net": net, "err": vary.map(func(v): return sqrt(v)), "best": mean.normalized() if not pix.is_empty() else DVec3.new(1, 0, 0)}
