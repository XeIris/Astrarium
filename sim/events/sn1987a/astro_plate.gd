class_name AstroPlate
extends RefCounted

# A photograph on glass: the 10-inch astrograph of Las Campanas on Kodak 103a-O, 8 × 10 inch.
# Light adds up while the shutter is open; developing turns it into density along the
# emulsion's own curve, with its fog, its grain, its loss at low light and the ring that light
# makes by bouncing off the back of the glass. Positions on a plate are arcseconds from its
# centre, x to the west (right, north up). docs/physics/sn1987a.md#the-plate.

const SITE := {"lat": -29.01025, "lon": -70.70142, "h": 2275.0}
const AIR := {"sky_v": 21.8, "k_v": 0.13, "seeing": 1.0}
const BLUE := {"filter": "B", "lambda": 440e-9}
const K_B := 0.25               # B extinction, magnitudes per airmass
## The telescope: which 10-inch it was is not published in what we read, so f/4.5 is an
## estimate; Shelton (1993) gives about 181″ to the millimetre, which agrees with it.
const SCALE := 180.5            # ″/mm
const SIZE := Vector2(254.0, 203.2)      # mm, the long side east–west
## Photons a second a star of B = 0 puts on the plate: 0.0507 m² of glass, 0.6 through it.
const ZERO := 4.9e8
const UM2 := 30.7               # µm² in one square arcsecond
const FOG := 0.10
const D_SAT := 3.9
const GAMMA := 1.4
const E_S := 20.0               # photons/µm² at the curve's foot
const SCHWARZSCHILD := 0.90
const GRAIN := 0.035            # σ of density at D = 1 in a 48 µm spot
## A star's image: a Moffat profile, exponent 2, 17″ wide at half height (guiding, seeing and
## the emulsion's own spread: an estimate), whose r⁻⁴ skirt sets how images grow with light.
const CORE := 13.2              # ″, the profile's scale
const AUREOLE := 4.0e-7         # of the star's light per ″² at 1′ (King 1971)
const HALO_R := 323.0           # ″: 1 mm of glass at its critical angle
const HALO := 1.6e-8
const DEVELOP := 1200.0         # s
const FIELDS := {
	"lmc": {"name": "Large Magellanic Cloud", "ra": 80.9, "dec": -69.75},
	"smc": {"name": "Small Magellanic Cloud", "ra": 13.2, "dec": -72.8},
	"carina": {"name": "Carina", "ra": 161.0, "dec": -59.7},
}

static var _noise := PackedFloat32Array()
static var _fields := {}
static var _catalogue := []

var name := ""
var ra := 0.0
var dec := 0.0
var jd0 := 0.0              # when the shutter opened
var open_s := 0.0           # how long it has been open
var light := 0.0            # ∫ transmission dt, s
var sky := 0.0              # ∫ sky brightness dt, B = 0 stars per ″² · s
var extra := {}             # name → [x, y, ∫ transmission · 10^(−0.4 B) dt], what is not in the catalogue
var seed := 1
var image: Image = null
var stars: Array = []       # the field's, _field()

static func at(field: Dictionary, plate_seed: int) -> AstroPlate:
	var p := AstroPlate.new()
	p.name = String(field.name)
	p.ra = float(field.ra)
	p.dec = float(field.dec)
	p.seed = plate_seed
	return p

# THE SKY OVER IT

## {alt, az, sun, moon (°), x, trans, sky_b} towards `d` from `where` at `jd`.
static func sky_at(jd: float, d: DVec3, where := SITE, air := AIR) -> Dictionary:
	var tt := EarthFrame.tt_of_civil(jd)
	var s := EarthFrame.site(tt, deg_to_rad(float(where.lat)), deg_to_rad(float(where.lon)), float(where.h))
	var sol := Observatory.solar_state(tt)
	var sun: DVec3 = EarthFrame.from_scene((sol.Sun[0] as DVec3).sub(sol.Earth[0])).normalized()
	var moon: DVec3 = EarthFrame.from_scene((sol.Moon[0] as DVec3).sub(sol.Earth[0])).normalized()
	var alt := rad_to_deg(EarthFrame.altitude(s, d))
	var moon_alt := rad_to_deg(EarthFrame.altitude(s, moon))
	var sun_alt := rad_to_deg(EarthFrame.altitude(s, sun))
	var alpha := rad_to_deg(acos(clampf(sun.dot(moon.scaled(-1.0)), -1.0, 1.0)))
	var rho := rad_to_deg(acos(clampf(d.dot(moon), -1.0, 1.0)))
	var v := SkyConditions.sky_v(air, alt, sun_alt, alpha, rho, moon_alt)
	# The dark sky is redder (B−V 0.9) than twilight or moonlight (0.3).
	var dark := clampf((v - 17.0) / 4.5, 0.0, 1.0)
	var x := SkyConditions.airmass(alt)
	return {"alt": alt, "az": rad_to_deg(EarthFrame.azimuth(s, d)), "sun": sun_alt, "moon": moon_alt, "x": x,
		"trans": pow(10.0, -0.4 * K_B * x) if alt > 0.0 else 0.0, "sky_v": v, "sky_b": v + lerpf(0.3, 0.9, dark)}

func direction() -> DVec3:
	return EarthFrame.radec_vec(deg_to_rad(ra), deg_to_rad(dec))

## `dt` more seconds of open shutter from `jd`, in steps of a few minutes at most.
func expose(jd: float, dt: float, where := SITE, air := AIR) -> void:
	if open_s == 0.0: jd0 = jd
	var n := maxi(ceili(dt / 180.0), 1)
	var c := direction()
	for i in n:
		var h := dt / n
		var at_jd := jd + (i + 0.5) * h / 86400.0
		var s := sky_at(at_jd, c, where, air)
		light += float(s.trans) * h
		sky += pow(10.0, -0.4 * float(s.sky_b)) * h
		for t: Dictionary in Transients.at(at_jd, BLUE):
			var p := project(t.dir)
			if not on_plate(p): continue
			if not extra.has(t.name): extra[t.name] = [p.x, p.y, 0.0]
			extra[t.name][2] += float(s.trans) * pow(10.0, -0.4 * float(t.m)) * h
		open_s += h

func mid_jd() -> float:
	return jd0 + open_s * 0.5 / 86400.0

# WHERE THINGS FALL

## ″ from the centre, x west and y north (a tangent plane), or INF behind it.
func project(d: DVec3) -> Vector2:
	var a := deg_to_rad(ra)
	var b := deg_to_rad(dec)
	var c := direction()
	var z := d.dot(c)
	if z < 0.2: return Vector2(INF, INF)
	var east := -sin(a) * d.x + cos(a) * d.y
	var north := -sin(b) * cos(a) * d.x - sin(b) * sin(a) * d.y + cos(b) * d.z
	return Vector2(-east / z, north / z) * 206264.806

func radec(p: Vector2) -> Vector2:
	var a := deg_to_rad(ra)
	var b := deg_to_rad(dec)
	var e := -p.x / 206264.806
	var n := p.y / 206264.806
	var x := cos(b) * cos(a) - e * sin(a) - n * sin(b) * cos(a)
	var y := cos(b) * sin(a) + e * cos(a) - n * sin(b) * sin(a)
	var z := sin(b) + n * cos(b)
	return Vector2(rad_to_deg(fposmod(atan2(y, x), TAU)), rad_to_deg(atan2(z, sqrt(x * x + y * y))))

static func half_size() -> Vector2:
	return SIZE * 0.5 * SCALE

static func on_plate(p: Vector2) -> bool:
	return p.is_finite() and absf(p.x) < SIZE.x * 0.5 * SCALE and absf(p.y) < SIZE.y * 0.5 * SCALE

# WHAT IS IN THE FIELD

## Load the catalogue on the main thread.
static func prepare() -> void:
	if not _catalogue.is_empty(): return
	for path: String in [BrightStars.DATA, BrightStars.DATA_FAINT]:
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null: continue
		var raw := f.get_buffer(f.get_length()).to_float32_array()
		for i in raw.size() / 6: _catalogue.append([raw[i * 6], raw[i * 6 + 1], raw[i * 6 + 2], raw[i * 6 + 3]])
	SkyField.prepare()
	Transients.prepare()
	grain()

## The field's stars: rows [x, y, B, V, catalogued], brightest first. Kept per pointing.
func field() -> Array:
	if not stars.is_empty(): return stars
	var key := "%.3f %.3f" % [ra, dec]
	if _fields.has(key):
		stars = _fields[key]
		return stars
	var c := direction()
	var out := []
	for r: Array in _catalogue:
		var d := EarthFrame.radec_vec(deg_to_rad(r[0]), deg_to_rad(r[1]))
		if d.dot(c) < 0.98: continue
		var p := project(d)
		if on_plate(p): out.append([p.x, p.y, float(r[2]) + float(r[3]), float(r[2]), true])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["plate field", key])
	for s: Array in SkyField.faint(c, deg_to_rad(8.2), 14.3, 60000):
		var p := project(s[0])
		if on_plate(p): out.append([p.x, p.y, float(s[1]) + clampf(rng.randfn(0.7, 0.3), -0.1, 1.6), s[1], false])
	for s: Array in MagellanicField.stars(): 
		var p := project(EarthFrame.radec_vec(deg_to_rad(s[0]), deg_to_rad(s[1])))
		if on_plate(p): out.append([p.x, p.y, s[2], s[3], s.size() > 4])
	out.sort_custom(func(a, b): return a[2] < b[2])
	if _fields.size() > 3: _fields.clear()
	_fields[key] = out
	stars = out
	return out

# DEVELOPING

## Light in units of a B = 0 star per ″² over a window: centred on `mid`, `px` ″ to a pixel.
## `second` false leaves the transients out.
func _light_map(mid: Vector2, px: float, w: int, h: int) -> PackedFloat32Array:
	var e := PackedFloat32Array()
	e.resize(w * h)
	var base := sky / maxf(light, 1e-9)
	var glow := MagellanicField.glow(self, mid, px, w, h)
	for i in e.size(): e[i] = base + glow[i]
	var list := []
	for n: String in extra: list.append([extra[n][0], extra[n][1], float(extra[n][2]) / maxf(light, 1e-9)])
	var x0 := mid.x - w * 0.5 * px
	var y0 := mid.y + h * 0.5 * px
	for s: Array in list: _star(e, w, h, (s[0] - x0) / px, (y0 - s[1]) / px, s[2], px, base)
	var margin := 60.0 / px + 4.0
	for s: Array in field():
		var cx: float = (s[0] - x0) / px
		var cy: float = (y0 - s[1]) / px
		var far := margin if s[2] > 8.0 else 6000.0 / px
		if cx < -far or cy < -far or cx > w + far or cy > h + far: continue
		_star(e, w, h, cx, cy, pow(10.0, -0.4 * float(s[2])), px, base)
	return e

static func _star(e: PackedFloat32Array, w: int, h: int, cx: float, cy: float, f: float, px: float, base: float) -> void:
	var peak := f / (PI * CORE * CORE)
	var c2 := CORE * CORE / (px * px)
	var inner := 0.0
	if px > CORE:
		# Narrower than a pixel: its light goes into the nearest few, and only the skirt is drawn.
		var amp := f / (TAU * 0.25 * px * px)
		for j in range(maxi(int(cy) - 1, 0), mini(int(cy) + 2, h)):
			for i in range(maxi(int(cx) - 1, 0), mini(int(cx) + 2, w)):
				var dx := i + 0.5 - cx
				var dy := j + 0.5 - cy
				e[j * w + i] += amp * exp(-2.0 * (dx * dx + dy * dy))
		inner = 1.5
	# Out to where the skirt and the wide glow are a twenty-fifth of the sky.
	var cut := 0.04 * base
	var out := maxf(pow(peak / cut, 0.25) * CORE, minf(sqrt(f * AUREOLE * 3600.0 / cut), 6000.0)) / px
	if out < inner + 0.5: return
	var r := ceili(out)
	var a := f * AUREOLE * 3600.0 / (px * px)
	var far2 := pow(12.0 / px, 2.0)
	var hr := HALO_R / px
	var ha := f * HALO
	for j in range(maxi(int(cy) - r, 0), mini(int(cy) + r + 1, h)):
		var dy := j + 0.5 - cy
		for i in range(maxi(int(cx) - r, 0), mini(int(cx) + r + 1, w)):
			var dx := i + 0.5 - cx
			var r2 := dx * dx + dy * dy
			if r2 < inner * inner: continue
			var q := 1.0 + r2 / c2
			var add := peak / (q * q) + a / (r2 + far2)
			if ha > 0.02 * base:
				var u := sqrt(r2) / hr
				if u > 0.93: add += ha * smoothstep(0.93, 1.0, u) / pow(maxf(u, 1.0), 4.0)
			e[j * w + i] += add

## Density for an exposure in photons/µm² (as if it had lasted ten minutes).
static func density(e: float) -> float:
	return FOG + D_SAT * (1.0 - exp(-GAMMA * 0.4342945 * log(1.0 + e / E_S) / D_SAT))

## The curve read backwards, as the step wedge printed on the plate's edge lets one do.
static func undensity(d: float) -> float:
	var u := clampf((d - FOG) / D_SAT, 0.0, 0.999)
	return E_S * (exp(-log(1.0 - u) * D_SAT / (GAMMA * 0.4342945)) - 1.0)

## What turns the light map into effective photons/µm²: long exposures count for less.
func gain() -> float:
	return ZERO / UM2 * light * pow(maxf(open_s, 1.0) / 600.0, SCHWARZSCHILD - 1.0)

func sky_density() -> float:
	return density(sky / maxf(light, 1e-9) * gain())

## The faintest star that shows, B: its middle three times the grain above the sky, both over
## one image's width. 0 when even the brightest leaves no mark.
func limit() -> float:
	var base := sky / maxf(light, 1e-9)
	var d0 := sky_density()
	for i in 200:
		var b := 19.0 - 0.1 * i
		var d := density((base + pow(10.0, -0.4 * b) / (PI * CORE * CORE) * 0.6) * gain())
		if d - d0 > 3.0 * GRAIN * sqrt(maxf(d0, FOG)): return b
	return 0.0

static func grain() -> PackedFloat32Array:
	if _noise.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 103
		_noise.resize(1 << 16)
		for i in _noise.size(): _noise[i] = rng.randfn()
	return _noise

## The developed density over a window, grain and all. The same spot gives the same grain at
## the same magnification.
func densities(mid: Vector2, px: float, w: int, h: int) -> PackedFloat32Array:
	var e := _light_map(mid, px, w, h)
	var g := gain()
	var noise := grain()
	# Selwyn's law: the spread falls as the square root of the area looked at.
	var s := GRAIN * sqrt(PI * 24.0 * 24.0) / (px * 1000.0 / SCALE)
	var ox := int(roundf(mid.x / px)) - w / 2 + hash(["ox", seed]) % 4099
	var oy := int(roundf(-mid.y / px)) - h / 2 + hash(["oy", seed]) % 4099
	var k := GAMMA * 0.4342945 / D_SAT
	for j in h:
		var row := (posmod(j + oy, 251) * 257) & 0xffff
		for i in w:
			var d := FOG + D_SAT * (1.0 - exp(-k * log(1.0 + e[j * w + i] * g / E_S)))
			e[j * w + i] = maxf(d + s * sqrt(d) * noise[(row + posmod(i + ox, 8191) * 7) & 0xffff], 0.0)
	return e

## The window as seen on a light table: dark stars on pale glass.
func view(mid: Vector2, px: float, w: int, h: int) -> Image:
	var d := densities(mid, px, w, h)
	var out := PackedByteArray()
	out.resize(w * h)
	# The table's lamp is turned up until the clear sky is a light grey; below it, 10^(−D).
	var clear := density(sky / maxf(light, 1e-9) * gain())
	for i in out.size(): out[i] = int(clampf(205.0 * exp(-1.5 * (d[i] - clear)), 0.0, 255.0))
	return Image.create_from_data(w, h, false, Image.FORMAT_L8, out)

const WHOLE_PX := 60.0
## Develop the whole plate: on a worker, once the exposure is over.
func develop() -> void:
	image = view(Vector2.ZERO, WHOLE_PX, int(half_size().x * 2.0 / WHOLE_PX), int(half_size().y * 2.0 / WHOLE_PX))

# UNDER THE MICROSCOPE

## The darkest point near `p`, ″: where a careful hand would set the crosswire.
func centre(p: Vector2, reach := 60.0) -> Vector2:
	var px := 3.0
	var n := int(reach * 2.0 / px) | 1
	var d := densities(p, px, n, n)
	var bg := _median_edge(d, n)
	var s := 0.0
	var c := Vector2.ZERO
	var top := 0.0
	for x in d: top = maxf(top, x)
	var cut := lerpf(bg, top, 0.6)
	for j in n:
		for i in n:
			var q := d[j * n + i] - cut
			if q <= 0.0: continue
			s += q
			c += Vector2(i + 0.5 - n * 0.5, n * 0.5 - j - 0.5) * q
	return p + c / s * px if s > 0.0 else p

static func _median_edge(d: PackedFloat32Array, n: int) -> float:
	var e := []
	for i in n:
		e.append(d[i]); e.append(d[(n - 1) * n + i]); e.append(d[i * n]); e.append(d[i * n + n - 1])
	e.sort()
	return e[e.size() / 2]

## Diameter of the star's image at `p` in micrometres and its error: the area where the star's
## own light is more than 0.8 of the plate's clear sky, both read back through the step wedge,
## so that a star on a bright nebula is not measured small. [diameter, σ], or [] for none.
func diameter(p: Vector2) -> Array:
	var px := 3.0
	var n := 61
	var d := PackedFloat32Array()
	var bg := 0.0
	var count := 0
	var edge := 0.0
	for grow in 6:
		d = densities(p, px, n, n)
		for i in d.size(): d[i] = undensity(d[i])
		bg = _median_edge(d, n)
		var cut := bg + 0.8 * sky / maxf(light, 1e-9) * gain()
		# Only what joins the middle: a neighbour's image is not this star's.
		var seen := PackedByteArray()
		seen.resize(n * n)
		var todo := PackedInt32Array()
		for j in range(n / 2 - 2, n / 2 + 3):
			for i in range(n / 2 - 2, n / 2 + 3):
				if d[j * n + i] > cut and seen[j * n + i] == 0:
					seen[j * n + i] = 1
					todo.append(j * n + i)
		count = todo.size()
		var at := 0
		while at < todo.size():
			var k := todo[at]
			at += 1
			for q: int in [k - 1, k + 1, k - n, k + n]:
				if q < 0 or q >= n * n or seen[q] == 1 or d[q] <= cut or absi(q % n - k % n) > 1: continue
				seen[q] = 1
				todo.append(q)
		count = todo.size()
		edge = 2.0 * sqrt(count / PI) * px
		# The sky is read at one and a half image widths across, for every star alike: farther
		# out a nebula's slope would enter, and a ring at no fixed place would scatter the sizes.
		var want := maxi(int(edge * 1.5 / px) | 1, 21)
		if absi(want - n) <= maxi(int(n * 0.04), 2): break
		n = want
	if count < 4: return []
	# Setting the wire by eye is good to about a hundredth of the image and 2 µm.
	var um := edge * 1000.0 / SCALE
	var err := sqrt(pow(0.012 * um, 2.0) + 4.0 + pow(px * 1000.0 / SCALE, 2.0) / 12.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["wire", seed, roundi(p.x), roundi(p.y)])
	return [um + rng.randfn() * sqrt(pow(0.012 * um, 2.0) + 4.0), err]

## B from image diameters: a line in log diameter through the comparison stars nearest in size,
## `comps` [[diameter, B], …]. {b, sigma, a, k, scatter}, or {} for fewer than three.
static func calibrate(comps: Array, um: float, um_err: float) -> Dictionary:
	if comps.size() < 3: return {}
	var n := float(comps.size())
	var sx := 0.0; var sy := 0.0; var sxx := 0.0; var sxy := 0.0
	for c: Array in comps:
		var x := U.log10(float(c[0]) / um)
		sx += x; sy += float(c[1]); sxx += x * x; sxy += x * float(c[1])
	var det := n * sxx - sx * sx
	if det < 1e-6: return {}
	var k := (n * sxy - sx * sy) / det
	var a := (sy - k * sx) / n
	var res := 0.0
	for c: Array in comps: res += pow(float(c[1]) - a - k * U.log10(float(c[0]) / um), 2.0)
	# At least a twentieth of a magnitude: the plate's own unevenness.
	var scatter := maxf(sqrt(res / maxf(n - 2.0, 1.0)), 0.05)
	# The star's own reading, and how far it lies from the middle of the comparison stars.
	var err := sqrt(scatter * scatter * (1.0 + sxx / det) + pow(k * 0.4343 * um_err / um, 2.0))
	return {"b": a, "sigma": err, "a": a, "k": k, "scatter": scatter}
