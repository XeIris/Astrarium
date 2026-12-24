class_name Sl9Picture
extends RefCounted

# A frame's electrons as pictures: the disc as it is, the faint light beyond the limb, and the
# disc with its broad shading divided out so thin markings show.

## The planet alone sets the range, so a flash or a hot pixel cannot darken it.
static func disc(f: Dictionary) -> Image:
	var s: PackedFloat32Array = (f.e as PackedFloat32Array).duplicate()
	s.sort()
	var low := float(f.sky_e) + float(f.dark_e)
	return _grey(f.e, f.w, low, maxf(s[int(s.size() * 0.985)], low + 10.0) * 1.1, 1.0)

static func all(f: Dictionary) -> Dictionary:
	var e: PackedFloat32Array = f.e
	var w: int = f.w
	var s := e.duplicate()
	s.sort()
	var hi := maxf(s[int(s.size() * 0.995)], 10.0)
	var low := float(f.sky_e) + float(f.dark_e)
	var noise := sqrt(low + float(f.read) * float(f.read))
	return {"disc": _grey(e, w, low, hi * 1.06, 1.45), "limb": _grey(e, w, low - noise, low + maxf(hi * 0.11, 12.0 * noise), 0.65), "flat": _flat(e, w, low, hi)}

static func _grey(e: PackedFloat32Array, w: int, lo: float, hi: float, g: float) -> Image:
	var d := PackedByteArray()
	d.resize(e.size())
	for i in e.size(): d[i] = int(255.0 * pow(clampf((e[i] - lo) / (hi - lo), 0.0, 1.0), g))
	return Image.create_from_data(w, w, false, Image.FORMAT_L8, d)

## Each pixel against the mean of the disc within 18 px, ±42%.
static func _flat(e: PackedFloat32Array, w: int, lo: float, hi: float) -> Image:
	const R := 18
	var cut := lo + 0.16 * (hi - lo)
	var sum := PackedFloat64Array()
	var cnt := PackedInt32Array()
	sum.resize((w + 1) * (w + 1))
	cnt.resize((w + 1) * (w + 1))
	for y in w:
		var a := 0.0
		var n := 0
		for x in w:
			var v := e[y * w + x]
			if v > cut:
				a += minf(v, hi)
				n += 1
			sum[(y + 1) * (w + 1) + x + 1] = sum[y * (w + 1) + x + 1] + a
			cnt[(y + 1) * (w + 1) + x + 1] = cnt[y * (w + 1) + x + 1] + n
	var d := PackedByteArray()
	d.resize(e.size())
	for y in w:
		var y0 := maxi(y - R, 0) * (w + 1)
		var y1 := mini(y + R + 1, w) * (w + 1)
		for x in w:
			var v := e[y * w + x]
			if v <= cut:
				d[y * w + x] = int(60.0 * clampf((v - lo) / (cut - lo), 0.0, 1.0))
				continue
			var x0 := maxi(x - R, 0)
			var x1 := mini(x + R + 1, w)
			var n := cnt[y1 + x1] - cnt[y0 + x1] - cnt[y1 + x0] + cnt[y0 + x0]
			var m := (sum[y1 + x1] - sum[y0 + x1] - sum[y1 + x0] + sum[y0 + x0]) / maxi(n, 1)
			d[y * w + x] = int(255.0 * clampf(0.55 + (v / m - 1.0) / 0.84, 0.0, 1.0))
	return Image.create_from_data(w, w, false, Image.FORMAT_L8, d)
