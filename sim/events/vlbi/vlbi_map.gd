class_name VlbiMap
extends RefCounted

# Square maps of the sky a few hundred µas across (north up, east left, Jy per pixel or per
# beam): blurring, their Fourier transform at any baseline, their colours, and the ring in
# them measured as paper IV of the EHT's 2019 series defines it (section 9 there).

const UAS := PI / 648000.0 / 1e6
const K_B := 1.380649e-23
const C := 299792458.0

## Blur by a circular Gaussian of `fwhm` (in pixels), keeping the sum.
static func blur(e: PackedFloat64Array, n: int, fwhm: float) -> PackedFloat64Array:
	var s := fwhm / 2.354820045
	var rad := ceili(s * 4.0)
	var taps := PackedFloat64Array()
	var sum := 0.0
	for i in range(-rad, rad + 1):
		taps.append(exp(-0.5 * i * i / (s * s)))
		sum += taps[-1]
	for i in taps.size(): taps[i] /= sum
	var tmp := PackedFloat64Array(); tmp.resize(n * n)
	var out := PackedFloat64Array(); out.resize(n * n)
	for j in n:
		for i in n:
			var v := e[j * n + i]
			if v == 0.0: continue
			for t in range(maxi(-rad, -i), mini(rad, n - 1 - i) + 1): tmp[j * n + i + t] += taps[t + rad] * v
	for i in n:
		for j in n:
			var v := tmp[j * n + i]
			if v == 0.0: continue
			for t in range(maxi(-rad, -j), mini(rad, n - 1 - j) + 1): out[(j + t) * n + i] += taps[t + rad] * v
	return out

## Visibilities ∫ I exp(−2πi(ul + vm)) in Jy at (u, v) wavelengths, l east and m north:
## [re, im, re, im, …].
static func transform(e: PackedFloat64Array, n: int, pixel: float, u: PackedFloat64Array, v: PackedFloat64Array) -> PackedFloat64Array:
	var out := PackedFloat64Array(); out.resize(u.size() * 2)
	var rows := []     # [j, first column, last column] of what is not empty
	for j in n:
		var a := -1
		var b := -1
		for i in n:
			if e[j * n + i] != 0.0:
				if a < 0: a = i
				b = i
		if a >= 0: rows.append([j, a, b])
	var k := TAU * pixel * UAS
	var cu := PackedFloat64Array(); cu.resize(n)
	var su := PackedFloat64Array(); su.resize(n)
	for q in u.size():
		for i in n:
			# l = −(i + ½ − n/2) pixels, so −2πul turns the other way.
			var p := k * u[q] * (i + 0.5 - n * 0.5)
			cu[i] = cos(p)
			su[i] = sin(p)
		var re := 0.0
		var im := 0.0
		for r: Array in rows:
			var x := 0.0
			var y := 0.0
			var o: int = int(r[0]) * n
			for i in range(int(r[1]), int(r[2]) + 1):
				var s := e[o + i]
				x += s * cu[i]
				y += s * su[i]
			var p := k * v[q] * (int(r[0]) + 0.5 - n * 0.5)
			var cv := cos(p)
			var sv := sin(p)
			re += x * cv - y * sv
			im += x * sv + y * cv
		out[q * 2] = re
		out[q * 2 + 1] = im
	return out

## Brightness temperature (K) of one Jy in a solid angle of `area` µas² at `freq` Hz.
static func kelvin(area: float, freq := 229.1e9) -> float:
	return 1e-26 * C * C / (2.0 * K_B * freq * freq * area * UAS * UAS)

static func sample(e: PackedFloat64Array, n: int, x: float, y: float) -> float:
	var i := floori(x)
	var j := floori(y)
	if i < 0 or j < 0 or i >= n - 1 or j >= n - 1: return 0.0
	var fx := x - i
	var fy := y - j
	var o := j * n + i
	return (e[o] * (1.0 - fx) + e[o + 1] * fx) * (1.0 - fy) + (e[o + n] * (1.0 - fx) + e[o + n + 1] * fx) * fy

const RAYS := 72
const R_MIN := 5.0
const R_MAX := 50.0

## The radius of the brightest point along each position angle about (east, north) µas.
static func _peaks(e: PackedFloat64Array, n: int, px: float, east: float, north: float, step: float) -> PackedFloat64Array:
	var out := PackedFloat64Array(); out.resize(RAYS)
	var cx := n * 0.5 - 0.5 - east / px
	var cy := n * 0.5 - 0.5 - north / px
	var count := int((R_MAX - R_MIN) / step)
	for t in RAYS:
		var pa := TAU * t / RAYS
		var dx := -sin(pa) / px
		var dy := -cos(pa) / px
		var best := -INF
		var at := 0
		for k in count:
			var r := R_MIN + k * step
			var s := sample(e, n, cx + dx * r, cy + dy * r)
			if s > best:
				best = s
				at = k
		var r0 := R_MIN + at * step
		if at > 0 and at < count - 1:
			var a := sample(e, n, cx + dx * (r0 - step), cy + dy * (r0 - step))
			var b := sample(e, n, cx + dx * (r0 + step), cy + dy * (r0 + step))
			var den := a - 2.0 * best + b
			if den < 0.0: r0 += clampf(0.5 * step * (a - b) / den, -step, step)
		out[t] = r0
	return out

## Mean and spread of the peak radii. A ray whose light only falls outwards has no ring to
## find: it counts as a miss, or a centre on a bright spot would look perfectly round.
static func _mean_sd(a: PackedFloat64Array) -> Array:
	var miss := 0
	for x in a:
		if x < R_MIN + 1.0: miss += 1
	if miss > RAYS / 6: return [R_MIN, INF]
	var s := 0.0
	for x in a: s += x
	s /= a.size()
	var q := 0.0
	for x in a: q += (x - s) * (x - s)
	return [s, sqrt(q / a.size())]

## The ring in a map: {d, sd, w, sw, pa, spa, asym, sa, fc, sfc, east, north, ok}: diameter and
## width (µas) with their spread round the ring, bright side (deg east of north) and asymmetry
## with theirs over the radii, the middle's brightness over the ring's and its spread. `ok`
## false when what is there is no ring.
static func ring(e: PackedFloat64Array, n: int, px: float) -> Dictionary:
	# Start from the middle of the light, then the centre whose peaks are most nearly one radius.
	var sx := 0.0
	var sy := 0.0
	var s0 := 0.0
	var top := 0.0
	for v in e: top = maxf(top, v)
	if top <= 0.0: return {"ok": false}
	for j in n:
		for i in n:
			var v := e[j * n + i]
			if v < 0.2 * top: continue
			sx -= v * (i + 0.5 - n * 0.5) * px
			sy -= v * (j + 0.5 - n * 0.5) * px
			s0 += v
	var east := sx / s0
	var north := sy / s0
	var hop := 5.0
	var best := INF
	for level in 5:
		var e0 := east
		var n0 := north
		for a in range(-2, 3):
			for b in range(-2, 3):
				var ms := _mean_sd(_peaks(e, n, px, e0 + a * hop, n0 + b * hop, 1.5 if level < 3 else 0.75))
				if ms[1] / ms[0] < best:
					best = ms[1] / ms[0]
					east = e0 + a * hop
					north = n0 + b * hop
		hop *= 0.45
	if best == INF: return {"ok": false}
	var rad := _peaks(e, n, px, east, north, 0.5)
	var ms := _mean_sd(rad)
	if ms[1] == INF: return {"ok": false}
	var r0: float = ms[0]
	var cx := n * 0.5 - 0.5 - east / px
	var cy := n * 0.5 - 0.5 - north / px
	# The level at 50 µas is taken off before the width.
	var floor_v := 0.0
	for t in RAYS:
		var pa := TAU * t / RAYS
		floor_v += sample(e, n, cx - sin(pa) * R_MAX / px, cy - cos(pa) * R_MAX / px) / RAYS
	var wsum := 0.0
	var wsq := 0.0
	for t in RAYS:
		var pa := TAU * t / RAYS
		var dx := -sin(pa) / px
		var dy := -cos(pa) / px
		var half := 0.5 * (sample(e, n, cx + dx * rad[t], cy + dy * rad[t]) - floor_v) + floor_v
		var a := rad[t]
		while a > 0.0 and sample(e, n, cx + dx * a, cy + dy * a) > half: a -= 0.25
		var b := rad[t]
		while b < R_MAX + 10.0 and sample(e, n, cx + dx * b, cy + dy * b) > half: b += 0.25
		wsum += b - a
		wsq += (b - a) * (b - a)
	var w := wsum / RAYS
	# The bright side and how lopsided it is, averaged over the radii within the width; their
	# spread from radius to radius is the paper's error on them.
	const RADII := 21
	var c0 := 0.0
	var on := 0.0
	var bright := PackedFloat64Array(); bright.resize(RAYS)
	var first := []
	for k in RADII:
		var r := r0 + (float(k) / (RADII - 1) - 0.5) * w
		var ck := 0.0
		var sk := 0.0
		var tk := 0.0
		if r <= 0.0: continue
		for t in RAYS:
			var pa := TAU * t / RAYS
			var v := sample(e, n, cx - sin(pa) * r / px, cy - cos(pa) * r / px)
			bright[t] += v / RADII
			ck += v * cos(pa)
			sk += v * sin(pa)
			tk += v
		c0 += tk
		if tk > 0.0: first.append(Vector2(ck, sk) / tk)
	for t in RAYS:
		var pa := TAU * t / RAYS
		on += sample(e, n, cx - sin(pa) * r0 / px, cy - cos(pa) * r0 / px) / RAYS
	var way := Vector2.ZERO
	for q: Vector2 in first: way += q / first.size()
	var spa := 0.0
	var sa := 0.0
	for q: Vector2 in first:
		spa += pow(rad_to_deg(way.angle_to(q)), 2.0) / first.size()
		sa += pow(q.length() - way.length(), 2.0) / first.size()
	var inner := 0.0
	var insq := 0.0
	var k0 := 0.0
	for k in 10:
		for t in 24:
			var pa := TAU * t / 24
			var r := 0.25 + 0.5 * k
			var v := sample(e, n, cx - sin(pa) * r / px, cy - cos(pa) * r / px)
			inner += r * v
			insq += r * v * v
			k0 += r
	inner /= k0
	insq /= k0
	var fc := inner / maxf(on, 1e-30)
	return {"ok": r0 > 7.0 and ms[1] / r0 < 0.35 and fc < 0.85, "d": 2.0 * r0, "sd": 2.0 * float(ms[1]), "w": w,
		"sw": sqrt(maxf(wsq / RAYS - w * w, 0.0)), "pa": fposmod(rad_to_deg(way.angle()), 360.0), "spa": sqrt(spa),
		"asym": way.length(), "sa": sqrt(sa), "fc": fc, "sfc": sqrt(maxf(insq - inner * inner, 0.0)) / maxf(on, 1e-30), "east": east, "north": north, "radii": rad, "bright": bright}

## The papers' made-up sources for trying a pipeline out, `flux` Jy in all (paper IV section 5).
static func test_image(kind: String, n := 128, px := 1.0, flux := 0.6, radius := 22.0) -> PackedFloat64Array:
	var e := PackedFloat64Array(); e.resize(n * n)
	var sum := 0.0
	for j in n:
		for i in n:
			var x := -(i + 0.5 - n * 0.5) * px
			var y := -(j + 0.5 - n * 0.5) * px
			var r := sqrt(x * x + y * y)
			var f := 0.0
			match kind:
				"ring": f = exp(-pow(r - radius, 2.0) / 18.0)
				"crescent": f = exp(-pow(r - 22.0, 2.0) / 18.0) * (1.0 - 0.5 * y / maxf(r, 1e-6))
				"disc": f = 1.0 / (1.0 + exp((r - 35.0) / 1.5))
				_:
					# Two blobs 32 µas apart, the fainter to the west-north-west.
					f = exp(-(pow(x - 13.6, 2.0) + pow(y + 5.5, 2.0)) / 128.0) + 0.6 * exp(-(pow(x + 16.3, 2.0) + pow(y - 6.6, 2.0)) / 128.0)
			e[j * n + i] = f
			sum += f
	for i in e.size(): e[i] *= flux / sum
	return e

## The papers' afmhot-like ramp: black, red, orange, white.
static func colour(v: float) -> Color:
	var t := clampf(v, 0.0, 1.0)
	return Color(clampf(2.0 * t, 0.0, 1.0), clampf(2.0 * t - 0.5, 0.0, 1.0), clampf(2.0 * t - 1.0, 0.0, 1.0))

static func to_image(e: PackedFloat64Array, n: int, lo := 0.0, hi := NAN) -> Image:
	if is_nan(hi):
		hi = 0.0
		for v in e: hi = maxf(hi, v)
	var data := PackedByteArray(); data.resize(n * n * 3)
	var k := 1.0 / maxf(hi - lo, 1e-30)
	for i in n * n:
		var c := colour((e[i] - lo) * k)
		data[i * 3] = int(255.0 * c.r)
		data[i * 3 + 1] = int(255.0 * c.g)
		data[i * 3 + 2] = int(255.0 * c.b)
	return Image.create_from_data(n, n, false, Image.FORMAT_RGB8, data)
