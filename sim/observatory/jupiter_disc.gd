class_name JupiterDisc
extends RefCounted

# Jupiter for a detector: the oblate turning globe in the instrument's own band, with comet
# Shoemaker–Levy 9's scars and plumes on the dates they were there. The clouds' pattern is the
# Cassini map's (December 2000), so a feature's longitude is not that of another year. How each
# band darkens to the limb and poles is an estimate from published behaviour: docs/physics/sl9.md.

const MAP_W := 2048
const MAP_H := 1024
## Per wavelength (nm): I/F at the disc's middle, Minnaert k, the weights of the map's red, green
## and blue, the contrast's exponent, how much the poles darken, the debris's own I/F and its
## depth against 890 nm.
const LOOK := [
	[255.0, 0.22, 0.62, [0.0, 0.0, 1.0], 0.13, 0.55, 0.055, 1.6],
	[336.0, 0.27, 0.72, [0.0, 0.0, 1.0], 0.20, 0.38, 0.075, 1.4],
	[410.0, 0.40, 0.84, [0.0, 0.0, 1.0], 0.33, 0.16, 0.11, 1.2],
	[439.0, 0.45, 0.87, [0.0, 0.1, 0.9], 0.34, 0.12, 0.13, 1.15],
	[555.0, 0.60, 0.90, [0.1, 0.8, 0.1], 0.36, 0.03, 0.18, 1.0],
	[675.0, 0.62, 0.94, [0.95, 0.05, 0.0], 0.40, 0.0, 0.23, 0.95],
	[814.0, 0.50, 0.98, [1.0, 0.0, 0.0], 0.33, 0.0, 0.25, 0.92],
	[953.0, 0.42, 1.0, [1.0, 0.0, 0.0], 0.30, 0.0, 0.26, 0.9],
]
## The strong methane band at 890 nm: gas swallows the light above the clouds, so only what
## stands high shows (the equatorial haze, the Great Red Spot, both polar hoods, the debris).
const METHANE := {"dark": 0.045, "zone": 0.075, "spot": 0.11, "hood": 0.085, "k": 1.0, "haze": 0.24}
const SPOT := [-20.0, -49.0, 6.0, 9.5]      # the map's Great Red Spot: lat, lon, half-sizes, °
## The debris of a rising plume in sunlight: I/F when opaque, and the depth through a full-size
## plume at the top of its flight. Estimates.
const PLUME_IF := 0.16
const PLUME_TAU := 3.0
## How a frame of Jupiter is shown: its belts differ by a few parts in ten, so stretch them apart.
const DISPLAY_GAMMA := 1.45

## Minnaert's law climbs without end at a sunlit limb where k < 1: held from here out.
const LIMB := 0.15

static var _rgb := PackedByteArray()
static var _lin := PackedFloat32Array()

## Read the map once, on the main thread, before a worker needs it.
static func prepare() -> void:
	if not _rgb.is_empty(): return
	_lin.resize(256)
	for i in 256: _lin[i] = pow(i / 255.0, 2.2)
	var path := PlanetMaps.DIR + String(PlanetDisc.MAPS.Jupiter)
	var img := Image.new()
	var bytes := FileAccess.get_file_as_bytes(path)
	var ok := not bytes.is_empty() and img.load_jpg_from_buffer(bytes) == OK
	if not ok and ResourceLoader.exists(path):
		img = (load(path) as Texture2D).get_image()
		ok = img != null
	if ok:
		if img.is_compressed(): img.decompress()
		img.convert(Image.FORMAT_RGB8)
		img.resize(MAP_W, MAP_H, Image.INTERPOLATE_LANCZOS)
		_rgb = img.get_data()

## The look in `row`'s band, interpolated between LOOK's rows.
static func look(row: Dictionary) -> Dictionary:
	if row.get("methane", false):
		return {"methane": true, "k": METHANE.k, "haze": METHANE.haze, "depth": 1.0, "if": 0.07}
	var nm: float = float(row.get("lambda", 555e-9)) * 1e9
	var i := 0
	while i < LOOK.size() - 2 and nm > float(LOOK[i + 1][0]): i += 1
	var a: Array = LOOK[i]
	var b: Array = LOOK[i + 1]
	var t := clampf((nm - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	var w := []
	for c in 3: w.append(lerpf(a[3][c], b[3][c], t))
	return {"methane": false, "if": lerpf(a[1], b[1], t), "k": lerpf(a[2], b[2], t), "w": w, "gamma": lerpf(a[4], b[4], t),
		"pole": lerpf(a[5], b[5], t), "haze": lerpf(a[6], b[6], t), "depth": lerpf(a[7], b[7], t)}

## The clouds' I/F face on at (lat, lon), rad.
static func clouds(l: Dictionary, lat: float, lon: float) -> float:
	var c := [0.35, 0.3, 0.25]
	if not _rgb.is_empty():
		var fu := fposmod(lon / TAU + 0.5, 1.0) * MAP_W - 0.5
		var fv := clampf((0.5 - lat / PI) * MAP_H - 0.5, 0.0, MAP_H - 1.001)
		var i := floori(fu)
		var j := int(fv)
		var tu := fu - i
		var tv := fv - j
		var i0 := posmod(i, MAP_W)
		var i1 := (i0 + 1) % MAP_W
		var a := (j * MAP_W + i0) * 3
		var b := (j * MAP_W + i1) * 3
		var d := MAP_W * 3
		for ch in 3:
			c[ch] = lerpf(lerpf(_lin[_rgb[a + ch]], _lin[_rgb[b + ch]], tu), lerpf(_lin[_rgb[a + d + ch]], _lin[_rgb[b + d + ch]], tu), tv)
	if l.methane:
		var deg := rad_to_deg(lat)
		var z := deg / 7.5
		var sx := wrapf(rad_to_deg(lon) - float(SPOT[1]), -180.0, 180.0) / float(SPOT[3])
		var sy := (deg - float(SPOT[0])) / float(SPOT[2])
		return METHANE.dark * (0.6 + 1.2 * c[0]) + METHANE.zone * exp(-z * z) * (0.6 + 0.9 * c[2]) + METHANE.spot * exp(-pow(sx * sx + sy * sy, 2.0)) \
			+ METHANE.hood * smoothstep(60.0, 74.0, absf(deg))
	var w: Array = l.w
	# The map's mean in each channel over the disc, so `if` keeps its meaning.
	var m: float = w[0] * c[0] / 0.53 + w[1] * c[1] / 0.37 + w[2] * c[2] / 0.28
	return l["if"] * pow(m, l.gamma) * (1.0 - l.pole * smoothstep(0.65, 1.25, absf(lat)))

## Paint Jupiter into `e` (w × w electrons, north up, east left), centred at (cx, cy) px of `p`
## rad; `radius` is the angular radius of its 69,911 km sphere and `electrons` the whole disc's.
## `texp` smears the picture by the planet's turning. Runs off the main thread after prepare().
static func paint(e: PackedFloat32Array, w: int, cx: float, cy: float, p: float, radius: float, electrons: float,
		o: DVec3, to_sun: DVec3, east: DVec3, north: DVec3, tdb: float, row: Dictionary, texp: float) -> void:
	var l := look(row)
	# The planet turns 0.01° a second, more than a pixel in a long exposure: the geometry is the
	# middle of the exposure's and the clouds are averaged across it.
	var a := JupiterGeom.at(tdb + texp * 0.5 / 86400.0)
	var r_px := radius / p * Sl9Data.RE / 69911.0
	var g := JupiterGeom.make(a.ax, o, to_sun, east, north, r_px, cx, cy)
	var per := electrons / _disc_total(l, g) * pow(100.0 / r_px, 2.0)
	var t0 := Sl9Data.clock_of_tdb(tdb)
	var smear := deg_to_rad(Sl9Data.SPIN / 86400.0) * texp
	var subs := clampi(ceili(smear * r_px / 1.5), 1, 8)
	var scars: Sl9Scars = null
	if t0 > 0.0 and t0 < 900.0 * 86400.0: scars = Sl9Scars.at(t0 + texp * 0.5)
	var ex := g.e.x; var ey := g.e.y; var ez := g.e.z
	var nx := g.n.x; var ny := g.n.y; var nz := g.n.z
	var ox := g.o.x; var oy := g.o.y; var oz := g.o.z
	var sx := g.s.x; var sy := g.s.y; var sz := g.s.z
	var q := JupiterGeom.Q
	var qa := ox * ox + oy * oy + oz * oz / (q * q)
	var k: float = l.k
	var haze: float = l.haze
	var depth: float = l.depth
	var j0 := clampi(int(cy - r_px) - 1, 0, w)
	var j1 := clampi(int(cy + r_px) + 2, 0, w)
	for j in range(j0, j1):
		var b := (cy - (j + 0.5)) / r_px
		for i in range(clampi(int(cx - r_px) - 1, 0, w), clampi(int(cx + r_px) + 2, 0, w)):
			var c := (cx - (i + 0.5)) / r_px
			var px := ex * c + nx * b
			var py := ey * c + ny * b
			var pz := ez * c + nz * b
			var qb := px * ox + py * oy + pz * oz / (q * q)
			var dd := qb * qb - qa * (px * px + py * py + pz * pz / (q * q) - 1.0)
			if dd < 0.0: continue
			var s := (-qb + sqrt(dd)) / qa
			px += ox * s
			py += oy * s
			pz += oz * s
			var gz := pz / (q * q)
			var inv := 1.0 / sqrt(px * px + py * py + gz * gz)
			var mu := (px * ox + py * oy + gz * oz) * inv
			var mu0 := (px * sx + py * sy + gz * sz) * inv
			if mu0 <= 0.0 or mu <= 0.0: continue
			var lat := atan2(pz, sqrt(px * px + py * py))
			var lon := atan2(py, px)
			var v := 0.0
			for u in subs:
				var lo := lon + smear * ((u + 0.5) / subs - 0.5)
				var f := clouds(l, lat, lo)
				if scars != null and lat < -0.35:
					var tau := scars.tau(lat, lo)
					if tau > 0.002:
						# In through the debris and out again; near the limb the path is longer.
						var tr := exp(-tau * depth * 0.5 * (1.0 / maxf(mu, 0.12) + 1.0 / maxf(mu0, 0.12)))
						f = f * tr + haze * (1.0 - tr)
				v += f
			e[j * w + i] += v / subs * pow(mu0, k) * pow(maxf(mu, LIMB), k - 1.0) * per
	if t0 > -30.0 and t0 < 7.0 * 86400.0: _plumes(e, w, g, l, per, t0, texp, row, p)

## The disc's summed I/F on a grid of 100 pixels to the radius.
static func _disc_total(l: Dictionary, g: JupiterGeom) -> float:
	var c := JupiterGeom.make([DVec3.new(1, 0, 0), DVec3.new(0, 1, 0), DVec3.new(0, 0, 1)], g.o, g.s, g.e, g.n, 100.0, 0.0, 0.0)
	var sum := 0.0
	for j in range(-100, 100, 4):
		for i in range(-100, 100, 4):
			var h := c.hit(i + 2.0, j + 2.0)
			if h == null: continue
			var nn := JupiterGeom.normal(h)
			var mu := nn.dot(c.o)
			var mu0 := nn.dot(c.s)
			if mu <= 0.0 or mu0 <= 0.0: continue
			var ll := JupiterGeom.lat_lon(h)
			sum += clouds(l, ll[0], ll[1]) * pow(mu0, l.k) * pow(maxf(mu, LIMB), l.k - 1.0) * 16.0
	return maxf(sum, 1e-9)

static func _plumes(e: PackedFloat32Array, w: int, g: JupiterGeom, l: Dictionary, per: float, t0: float, texp: float, row: Dictionary, p: float) -> void:
	for key: String in Sl9Data.order():
		var f := Sl9Data.frag(key)
		var t: float = t0 + texp * 0.5 - float(f.t)
		if t < -20.0 - texp or t > Sl9Plume.LAST + texp or f.lost: continue
		var site := JupiterGeom.point(deg_to_rad(float(f.lat)), Sl9Scars.longitude(f, t0))
		var ax := JupiterGeom.local_axes(site)
		_glow(e, w, g, f, site, ax, t0 - float(f.t), texp, row, p)
		if t < 8.0 or t > Sl9Plume.LAST or float(f.plume) <= 0.0: continue
		_plume(e, w, g, l, per, f, t, site, ax)

## Sunlit debris over the limb and, thinly, across the disc.
static func _plume(e: PackedFloat32Array, w: int, g: JupiterGeom, l: Dictionary, per: float, f: Dictionary, t: float, site: DVec3, ax: Array) -> void:
	var vm := Sl9Plume.speed(float(f.top))
	var big := vm * t / Sl9Data.RE * g.r_px
	var mid := g.px_of(site.add((ax[2] as DVec3).scaled(-0.5 * Sl9Data.G_JUP * t * t / Sl9Data.RE)))
	var o := DVec3.new(g.o.dot(ax[0]), g.o.dot(ax[1]), g.o.dot(ax[2]))
	var axis := Sl9Plume.axis()
	var tau0: float = PLUME_TAU * pow(float(f.plume), 0.4)
	var q2 := JupiterGeom.Q * JupiterGeom.Q
	var a0: DVec3 = ax[0]
	var a1: DVec3 = ax[1]
	var a2: DVec3 = ax[2]
	var inv_re := 1.0 / Sl9Data.RE
	# Bit 1: nothing of the planet hides it from the observer. Bit 2: the Sun reaches it.
	var reach := func(x: float, y: float, z: float) -> int:
		var bx := site.x + (a0.x * x + a1.x * y + a2.x * z) * inv_re
		var by := site.y + (a0.y * x + a1.y * y + a2.y * z) * inv_re
		var bz := site.z + (a0.z * x + a1.z * y + a2.z * z) * inv_re
		var c := bx * bx + by * by + bz * bz / q2 - 1.0
		var out := 0
		var qb := bx * g.o.x + by * g.o.y + bz * g.o.z / q2
		if qb >= 0.0 or qb * qb < (g.o.x * g.o.x + g.o.y * g.o.y + g.o.z * g.o.z / q2) * c: out = 1
		qb = bx * g.s.x + by * g.s.y + bz * g.s.z / q2
		if qb >= 0.0 or qb * qb < (g.s.x * g.s.x + g.s.y * g.s.y + g.s.z * g.s.z / q2) * c: out |= 2
		return out
	for j in range(clampi(int(mid.y - big) - 1, 0, w), clampi(int(mid.y + big) + 2, 0, w)):
		for i in range(clampi(int(mid.x - big) - 1, 0, w), clampi(int(mid.x + big) + 2, 0, w)):
			var at := g.e.scaled((g.cx - (i + 0.5)) / g.r_px).add(g.n.scaled((g.cy - (j + 0.5)) / g.r_px))
			# The line of sight passes this point; measured from the site, in local km.
			var d := at.sub(site)
			var pl := DVec3.new(d.dot(a0), d.dot(a1), d.dot(a2)).scaled(Sl9Data.RE)
			var c := Sl9Plume.column(vm, t, tau0, axis, pl, o, reach)
			if c[1] <= 0.0: continue
			var tr := exp(-float(c[1]) * l.depth)
			var n := j * w + i
			e[n] = e[n] * tr + PLUME_IF * float(l.haze) / 0.18 * per * (1.0 - tr) * float(c[0]) / float(c[1])

## The fireball's own light, a point at this scale: the electrons its Planck curve gives.
static func _glow(e: PackedFloat32Array, w: int, g: JupiterGeom, f: Dictionary, site: DVec3, ax: Array, age: float, texp: float, row: Dictionary, p: float) -> void:
	if age + texp < -6.0 or age > 200.0: return
	var au_px := Sl9Data.RE / g.r_px / p     # km to the planet
	var steps := clampi(ceili(texp / 2.0), 1, 40)
	var area := PI * pow(float(row.d) * 50.0, 2.0) * (1.0 - pow(float(row.eps), 2.0))
	for i in steps:
		var h := Sl9Plume.glow(f, age + texp * (i + 0.5) / steps)
		if h.is_empty(): continue
		var at := site.add((ax[2] as DVec3).scaled(float(h.z) / Sl9Data.RE))
		if not g.seen(at): continue
		var px := g.px_of(at)
		var x := floori(px.x)
		var y := floori(px.y)
		if x < 0 or y < 0 or x >= w or y >= w: continue
		e[y * w + x] += (Sl9Plume.METHANE if row.get("methane", false) else 1.0) * Sl9Plume.photon_flux(h.temp, h.d, au_px, float(row.lambda)) * float(row.band) * area * float(row.tau) * texp / steps
