class_name VlbiSim
extends RefCounted

# What the correlator would give the EHT for a source: visibilities of its image at the
# baselines of each scan, spoiled the way the real ones are. Each station's air puts a phase
# of its own on every scan and its calibration an amplitude error; both belong to stations,
# so they cancel round a triangle. Noise is thermal. docs/physics/vlbi.md, "The data".
# A scan: {jd (its middle), secs, on: {station: {el, tau, sefd, gain}}}, gain being the
# amplitude the station really delivered over what its calibration assumes.

## Seconds the air allows before phases must be followed (paper I), and the signal to noise a
## station needs against the best one in that time to be followed at all.
const COHERENCE := 10.0
const TRACK_SNR := 3.0
## What no station's error explains (paper III): share of the amplitude, radians.
const SYS_AMP := 0.02
const SYS_PHASE := 0.0175
## A fringe below this many times the noise may be the noise (paper III).
const DETECT := 7.0
## One look for a fringe: this much of a scan and this much band. The search covers DELAYS by
## RATES cells, each one delay (1/band) or rate (1/time) apart.
const LOOK_SECS := 30.0
const LOOK_BAND := 2.0e9
const DELAYS := 48
const RATES := 32
## The size of the jet that only the baselines inside a site see, FWHM (µas, an estimate).
const EXTENDED_SIZE := 1500.0

## The baselines of `scans` towards `src`: {scan, a, b (EhtArray.ORDER indices), u, v (λ)}.
static func baselines(scans: Array, src: DVec3) -> Dictionary:
	var out := {"scan": PackedInt32Array(), "a": PackedInt32Array(), "b": PackedInt32Array(), "u": PackedFloat64Array(), "v": PackedFloat64Array()}
	var k := EhtArray.FREQ / EhtArray.C
	for s in scans.size():
		var e := EhtArray.earth(scans[s].jd)
		var at := {}
		for key: String in scans[s].on: at[key] = EhtArray.seen(EhtArray.geocentric(key), e, src)
		for i in EhtArray.ORDER.size():
			for j in range(i + 1, EhtArray.ORDER.size()):
				var p = at.get(EhtArray.ORDER[i])
				var q = at.get(EhtArray.ORDER[j])
				if p == null or q == null: continue
				out.scan.append(s)
				out.a.append(i)
				out.b.append(j)
				out.u.append((q[0] - p[0]) * k)
				out.v.append((q[1] - p[1]) * k)
	return out

## Correlated visibilities: baselines() with re, im, sig (Jy) and flag (1 = no fringe).
## `image` is a map in Jy per pixel (`n`, `pixel` µas); `extended` Jy more is seen inside a site.
static func correlate(scans: Array, src: DVec3, image: PackedFloat64Array, n: int, pixel: float, extended: float, seed: int) -> Dictionary:
	var d := baselines(scans, src)
	var vis := VlbiMap.transform(image, n, pixel, d.u, d.v)
	return corrupt(scans, d, vis, extended, seed)

static func corrupt(scans: Array, d: Dictionary, vis: PackedFloat64Array, extended: float, seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var m: int = d.u.size()
	var re := PackedFloat64Array(); re.resize(m)
	var im := PackedFloat64Array(); im.resize(m)
	var sig := PackedFloat64Array(); sig.resize(m)
	var flag := PackedByteArray(); flag.resize(m)
	var kx := pow(PI * EXTENDED_SIZE * VlbiMap.UAS, 2.0) / (4.0 * log(2.0))
	var at := 0
	for s in scans.size():
		var sc: Dictionary = scans[s]
		var end := at
		while end < m and d.scan[end] == s: end += 1
		# True correlated flux and noise first: they decide who can be followed.
		var tr := PackedFloat64Array(); tr.resize(end - at)
		var ti := PackedFloat64Array(); ti.resize(end - at)
		var snr := {}      # station → {other → SNR in a coherence time}
		for q in range(at, end):
			var ka: String = EhtArray.ORDER[d.a[q]]
			var kb: String = EhtArray.ORDER[d.b[q]]
			var g: float = float(sc.on[ka].gain) * float(sc.on[kb].gain)
			var ext := extended * exp(-kx * (d.u[q] * d.u[q] + d.v[q] * d.v[q]))
			tr[q - at] = (vis[q * 2] + ext) * g
			ti[q - at] = vis[q * 2 + 1] * g
			sig[q] = EhtArray.noise(sc.on[ka].sefd, sc.on[kb].sefd, sc.secs)
			var x: float = sqrt(tr[q - at] * tr[q - at] + ti[q - at] * ti[q - at]) / (sig[q] * sqrt(float(sc.secs) / COHERENCE))
			for p: Array in [[ka, kb], [kb, ka]]:
				if not snr.has(p[0]): snr[p[0]] = {}
				snr[p[0]][p[1]] = x
		var hold := follow(snr)
		var phase := {}
		for key: String in EhtArray.ORDER: phase[key] = rng.randf_range(-PI, PI)
		for q in range(at, end):
			var ka: String = EhtArray.ORDER[d.a[q]]
			var kb: String = EhtArray.ORDER[d.b[q]]
			var coh: float = float(hold.get(ka, 0.0)) * float(hold.get(kb, 0.0))
			var ph: float = float(phase[ka]) - float(phase[kb]) + rng.randfn(0.0, SYS_PHASE)
			var amp := coh * (1.0 + rng.randfn(0.0, SYS_AMP))
			re[q] = amp * (tr[q - at] * cos(ph) - ti[q - at] * sin(ph)) + rng.randfn(0.0, sig[q])
			im[q] = amp * (tr[q - at] * sin(ph) + ti[q - at] * cos(ph)) + rng.randfn(0.0, sig[q])
			flag[q] = 1 if coh <= 0.0 else 0
		at = end
	d.re = re
	d.im = im
	d.sig = sig
	d.flag = flag
	return d

## The correlator's answer over delay and rate for a fringe of `snr` whose clock is off by
## (`delay`, `rate`) cells from the middle: amplitudes over the noise, a row for each rate. It
## is what a Fourier transform of a flat noisy cross-spectrum gives: sinc peaks on noise that
## is independent from cell to cell.
static func fringe(snr: float, delay: float, rate: float, seed: int) -> PackedFloat64Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var ph := rng.randf_range(-PI, PI)
	var out := PackedFloat64Array(); out.resize(DELAYS * RATES)
	for j in RATES:
		var y := _sinc(j - RATES * 0.5 - rate)
		for i in DELAYS:
			var a := snr * _sinc(i - DELAYS * 0.5 - delay) * y
			var re := a * cos(ph) + rng.randfn(0.0, 1.0)
			var im := a * sin(ph) + rng.randfn(0.0, 1.0)
			out[j * DELAYS + i] = sqrt(re * re + im * im)
	return out

static func _sinc(x: float) -> float:
	return 1.0 if absf(x) < 1e-6 else sin(PI * x) / (PI * x)

## How coherently each station's phase can be followed through a scan: 0 not at all, 1
## perfectly. The best station leads; the others are tied to it, or to one already tied.
static func follow(snr: Dictionary) -> Dictionary:
	var lead := ""
	var best := 0.0
	for k: String in snr:
		var sum := 0.0
		for o in snr[k]: sum += minf(snr[k][o], 50.0)
		if sum > best:
			best = sum
			lead = k
	if lead == "": return {}
	var out := {lead: 1.0}
	var grew := true
	while grew:
		grew = false
		for k: String in snr:
			if out.has(k): continue
			var x := 0.0
			for o in snr[k]:
				if out.has(o): x = maxf(x, float(snr[k][o]) * float(out[o]))
			if x >= TRACK_SNR:
				out[k] = exp(-0.5 / (x * x))
				grew = true
	return out

## A data set without the rows `keep` (Callable(row) → bool) rejects.
static func pick(d: Dictionary, keep: Callable) -> Dictionary:
	var out := {}
	for k: String in d: out[k] = d[k].duplicate()
	for k: String in d: out[k].clear()
	for q in d.u.size():
		if keep.call(q):
			for k: String in d: out[k].append(d[k][q])
	return out

## Closure phases (deg) of every triangle of a scan: [{scan, tri: [a, b, c], deg, sig}].
static func closures(d: Dictionary) -> Array:
	var by := {}
	for q in d.u.size():
		if d.flag[q] == 0: by[[d.scan[q], d.a[q], d.b[q]]] = q
	var out := []
	for k: Array in by:
		for c in range(int(k[2]) + 1, EhtArray.ORDER.size()):
			var q2 = by.get([k[0], k[2], c])
			var q3 = by.get([k[0], k[1], c])
			if q2 == null or q3 == null: continue
			var q1: int = by[k]
			var ph := atan2(d.im[q1], d.re[q1]) + atan2(d.im[q2], d.re[q2]) - atan2(d.im[q3], d.re[q3])
			var v := 0.0
			for q: int in [q1, q2, q3]: v += d.sig[q] * d.sig[q] / maxf(d.re[q] * d.re[q] + d.im[q] * d.im[q], 1e-20)
			out.append({"scan": k[0], "tri": [k[1], k[2], c], "deg": rad_to_deg(wrapf(ph, -PI, PI)), "sig": rad_to_deg(sqrt(v)), "rows": [q1, q2, q3]})
	return out
