class_name MmArray
extends RefCounted

# ALMA and the SMA by themselves: the antennas as they stand at the site (Facilities), their
# baselines on the sky, and the map those baselines give with nothing filled in.

const N := 128

## Antenna places, [east, north] m, of the 12 m or 6 m dishes in a site's `follow` group.
static func antennas(site: String, follow: String) -> Array:
	var out := []
	for p: Dictionary in Facilities.DATA[site].parts:
		if p.get("follow", "") == follow and p.stage != "alma7": out.append_array(p.at)
	return out

## Weights on the (u, v) grid of an N-pixel map with pixels of `px` ″, for a source at `az`,
## `alt` (rad) from latitude `lat`, followed for `secs`.
static func coverage(ants: Array, az: float, alt: float, lat: float, secs: float, px: float) -> PackedFloat64Array:
	var w := PackedFloat64Array(); w.resize(N * N)
	var pole := DVec3.new(0.0, cos(lat), sin(lat))
	var s0 := DVec3.new(sin(az) * cos(alt), cos(az) * cos(alt), sin(alt))
	var steps := clampi(ceili(secs / 300.0), 1, 12)
	var cell := N * px * MmSky.AS / MmSky.LAMBDA
	for k in steps:
		# The sky turns westward about the pole.
		var a := -TAU / 86164.1 * secs * ((k + 0.5) / steps - 0.5)
		var s := s0.scaled(cos(a)).add(pole.cross(s0).scaled(sin(a))).add(pole.scaled(pole.dot(s0) * (1.0 - cos(a))))
		var east := pole.cross(s).normalized()
		var north := s.cross(east)
		for i in ants.size():
			for j in ants.size():
				if i == j: continue
				var de: float = float(ants[j][0]) - float(ants[i][0])
				var dn: float = float(ants[j][1]) - float(ants[i][1])
				var x := roundi((de * east.x + dn * east.y) * cell)
				var y := roundi((de * north.x + dn * north.y) * cell)
				if absi(x) < N / 2 and absi(y) < N / 2: w[posmod(y, N) * N + posmod(x, N)] += 1.0
	return w

static func fft2(re: PackedFloat64Array, im: PackedFloat64Array, inverse: bool) -> Array:
	for turn in 2:
		var tr := PackedFloat64Array(); tr.resize(N * N)
		var ti := PackedFloat64Array(); ti.resize(N * N)
		for j in N:
			var r := GwDsp.cfft(re.slice(j * N, j * N + N), im.slice(j * N, j * N + N), inverse)
			var a: PackedFloat64Array = r[0]
			var b: PackedFloat64Array = r[1]
			for i in N:
				tr[i * N + j] = a[i]
				ti[i * N + j] = b[i]
		re = tr
		im = ti
	return [re, im]

## Narrower than a pixel: a map of pixels would blur it, so observe() adds it to the visibilities.
static func _is_point(p: Dictionary, px: float) -> bool:
	return maxf(2.0 * float(p.get("r", 0.0)), float(p.get("fwhm", 0.0))) < px

## The sky through one antenna's beam (`primary` ″), Jy per pixel.
static func sky(parts: Array, px: float, primary: float) -> PackedFloat64Array:
	var e := PackedFloat64Array(); e.resize(N * N)
	for p: Dictionary in parts:
		if _is_point(p, px): continue
		var disc := p.has("r") and float(p.r) > px
		var r: float = float(p.get("r", 0.0))
		var f := maxf(float(p.get("fwhm", 0.0)), 1.3 * px)
		var level: float = float(p.jy) * px * px * (1.0 / (PI * r * r) if disc else MmSky.FLAT / PI / (f * f))
		for j in N:
			var y: float = -(j - N * 0.5) * px
			for i in N:
				var x: float = -(i - N * 0.5) * px
				var d2 := pow(x - float(p.e), 2.0) + pow(y - float(p.n), 2.0)
				var v := 0.0
				if disc: v = clampf((r - sqrt(d2)) / px + 0.5, 0.0, 1.0)
				elif d2 < 9.0 * f * f: v = exp(-MmSky.FLAT * d2 / (f * f))
				if v > 0.0: e[j * N + i] += level * v * exp(-MmSky.FLAT * (x * x + y * y) / (primary * primary))
	return e

## {map (Jy per beam), beam (″), sigma, largest (″)}: `sefd` is one antenna's, Jy.
static func observe(req: Dictionary) -> Dictionary:
	var px: float = req.row.pixel
	var ants := antennas(req.row.site, req.row.follow)
	var w := coverage(ants, req.az, req.alt, req.lat, req.exposure, px)
	var sum := 0.0
	for v in w: sum += v
	var sigma: float = float(req.sefd) / sqrt(ants.size() * (ants.size() - 1.0) * 2.0 * MmInstruments.BAND * float(req.exposure))
	var zero := PackedFloat64Array(); zero.resize(N * N)
	var f := fft2(sky(req.parts, px, req.primary), zero, false)
	var re: PackedFloat64Array = f[0]
	var im: PackedFloat64Array = f[1]
	for p: Dictionary in req.parts:
		var q := Vector2(p.e, p.n).length()
		if not _is_point(p, px) or q > 0.5 * N * px: continue
		var jy: float = float(p.jy) * exp(-MmSky.FLAT * q * q / pow(float(req.primary), 2.0))
		var x0: float = N * 0.5 - float(p.e) / px
		var y0: float = N * 0.5 - float(p.n) / px
		for i in N * N:
			if w[i] == 0.0: continue
			var a := TAU * (fposmod((i % N) * x0, N) + fposmod((i / N) * y0, N)) / N
			re[i] += jy * cos(a)
			im[i] -= jy * sin(a)
	var rng := RandomNumberGenerator.new()
	rng.seed = req.seed
	var each := sigma * sqrt(sum)
	for i in N * N:
		if w[i] == 0.0:
			re[i] = 0.0
			im[i] = 0.0
			continue
		re[i] = (w[i] * re[i] + sqrt(w[i]) * each * rng.randfn()) / sum
		im[i] = (w[i] * im[i] + sqrt(w[i]) * each * rng.randfn()) / sum
	var map: PackedFloat64Array = fft2(re, im, true)[0]
	var b: PackedFloat64Array = fft2(w, zero, true)[0]
	# Half power along both axes.
	var wide := 0.0
	for step: int in [1, N]:
		var i := 1
		while i < N / 2 and b[i * step] > 0.5 * b[0]: i += 1
		var hi := b[(i - 1) * step]
		wide += 2.0 * px * (i - 1 + (hi - 0.5 * b[0]) / maxf(hi - b[i * step], 1e-9)) * 0.5
	var short := INF
	for i in ants.size():
		for j in i: short = minf(short, Vector2(ants[i][0] - ants[j][0], ants[i][1] - ants[j][1]).length())
	return {"map": map, "beam": wide, "sigma": sigma, "largest": 0.6 * MmSky.LAMBDA / short / MmSky.AS, "count": ants.size()}
