class_name EclPlate
extends RefCounted

# A photograph on glass of the stars round the hidden Sun, or of the same stars by night. The stars stand where
# the Sun's gravity, the Earth's motion and the air put them; the camera then turns, stretches and shifts the lot a
# little, as every camera does, and the grain and the shimmer of the air move each star by its own. Positions are
# arcseconds from the plate's middle, x east and y north. docs/physics/eclipse1919.md#the-plates.

## Photons a second through a square metre from a star of B = 0 above the air (AstroPlate.ZERO over its glass).
const PHOTONS := 1.61e10
const K_B := 0.32               # B extinction near sea level, magnitudes per airmass
## The plates of 1919: no curve of theirs is in the paper. The foot is set so that the faintest stars it lists are
## the faintest here, about a twelfth of the speed of 1987's emulsion.
const E_S := 330.0              # photons/µm²
## Below the foot density grows as light to this power: a grain needs several photons at once.
const TOE := 1.8
const SHOWS := 3.5              # times the grain: the faintest image a measurer would trust
const FOG := 0.15
const GAMMA := 1.4
const D_SAT := 3.2
const GRAIN := 0.05             # σ of density at D = 1 in a 48 µm spot
## How far the emulsion shifts an image as it dries, and the wire's setting, µm, each axis: estimates. Seven plates then
## give the edge to 0.23″, where the paper quotes 0.18″ and the measurement of 1979 0.11″.
const SHIFT := 1.5
const WIRE := 2.0
## Shimmer: 1.3 θ^¼ T^−½ ″ between stars θ rad apart in T s (Lindegren 1980) at 50′. The same in the shadow's calm
## as by night, which is a guess.
const SHIMMER := 0.45
const SUN_B := -26.09
## The disc's centre over its mean in blue light.
const CENTRE := 1.36
## Light thrown wide by the glass and the air: of a source's light per ″² at 1′, falling as r⁻² (King 1971).
const AUREOLE := 4.0e-7

## The world's own bending: 1 as measured since, 0 for Newton's half. Only the check changes it, to see that the
## reduction finds what is there.
static var world_gamma := 1.0
static var _field: Array = []

var cam := ""
var at := ""                    # where: a key of EclData.PLACES
var spec := {}
var label := ""
var jd := 0.0                   # the exposure's middle, civil
var secs := 0.0
var light := 0.0                # ∫ transmission dt, s
var leak := 0.0                 # ∫ (share of the bare Sun showing) · transmission dt, s
var clear := 1.0                # the mean transmission of the cloud
var night := true
var glow := 3.6e-9              # the night sky, B = 0 stars per ″²
var blur := 0.0                 # a star's image is this much wider, ″: the mirror's figure
var stars: Array = []           # [{i (in the catalogue), no, name, x, y, b, seen}], brightest first
var sun := Vector2.ZERO
var moon := Vector2.ZERO
var rs := 950.0
var rm := 1010.0
var pole := 0.0
var look := {}                  # EclipseView.features
var seed := 1
var image: Image = null

# WHERE THE STARS STAND

## Read the catalogue on the main thread: [[GCRS direction in 1919, B, paper's number, name], …].
static func prepare() -> void:
	if not _field.is_empty(): return
	SkyField.prepare()
	var c := axes()
	for s: Array in SkyField.catalogue(c[2], deg_to_rad(2.3), 1919.41):
		var p := project(s[0], c)
		var row := [s[0], float(s[1]) + float(s[2]), 0, ""]
		for t: Array in EclData.STARS:
			if p.distance_to(Vector2(t[2], t[3]) * EclData.UNIT) < 30.0:
				row[2] = t[0]
				row[3] = t[1]
		_field.append(row)
	_field.sort_custom(func(a, b): return a[1] < b[1])
	AstroPlate.grain()

static func name_of(i: int) -> String:
	return _field[i][3]

## [east, north, middle] of the plates' field.
static func axes() -> Array[DVec3]:
	var a := deg_to_rad(EclData.FIELD.ra)
	var d := deg_to_rad(EclData.FIELD.dec)
	var m := EarthFrame.npb((EclData.FIELD.equinox - 2000.0) / 100.0, PackedFloat64Array([0.0, 0.0]))
	return [EarthFrame.apply_t(m, DVec3.new(-sin(a), cos(a), 0.0)), EarthFrame.apply_t(m, DVec3.new(-sin(d) * cos(a), -sin(d) * sin(a), cos(d))),
		EarthFrame.apply_t(m, EarthFrame.radec_vec(a, d))]

static func project(n: DVec3, c: Array[DVec3]) -> Vector2:
	var z := n.dot(c[2])
	return Vector2(n.dot(c[0]) / z, n.dot(c[1]) / z) * 206264.806

## Where catalogue directions fall at `at` (PLACES) and civil date `when`, ″ from the field's middle as the
## camera follows it, the light bent with `gamma` (NAN for not at all).
static func places(dirs: Array, at: String, when: float, gamma := 1.0) -> PackedVector2Array:
	var here: Dictionary = EclData.PLACES[at]
	var tt := EarthFrame.tt_of_civil(when)
	var s := EarthFrame.site(tt, deg_to_rad(here.lat), deg_to_rad(here.lon), here.h)
	var to_sun := EarthFrame.from_scene(SolarTheory.position(tt)).scaled(ApparentPlace.AU_M).sub(s.offset)
	var beta := ApparentPlace.earth_beta(tt)
	var c := axes()
	var mid := project(ApparentPlace.refract(ApparentPlace.aberrate(c[2], beta), s.up, here.hpa, here.celsius), c)
	var out := PackedVector2Array()
	for d: DVec3 in dirs:
		var n := d if is_nan(gamma) else ApparentPlace.bend(d, to_sun, gamma)
		out.append(project(ApparentPlace.refract(ApparentPlace.aberrate(n, beta), s.up, here.hpa, here.celsius), c) - mid)
	return out

## A plate exposed for `length` s round the middle `when`, with `through_air` s of light and `bare` s of uncovered Sun
## let in. `eclipse` is the SolarEclipse, or null for the same field by night.
static func take(camera: String, where: String, when: float, length: float, through_air: float, bare: float, eclipse: SolarEclipse, flaws: Dictionary, plate_seed: int, widen := 0.0) -> EclPlate:
	var p := EclPlate.new()
	p.cam = camera
	p.at = where
	p.spec = EclData.CAMERAS[camera]
	p.jd = when
	p.secs = length
	p.light = through_air
	p.leak = bare
	p.night = eclipse == null
	p.blur = widen
	p.seed = plate_seed
	var rng := RandomNumberGenerator.new()
	rng.seed = plate_seed
	if eclipse != null:
		var here: Dictionary = EclData.PLACES[where]
		var tt := EarthFrame.tt_of_civil(when)
		var q := eclipse.seen(eclipse.place(here.lat, here.lon, here.h), tt)
		var c := axes()
		# Both carry the same aberration and air as the stars about them, which places() takes out with the field's own.
		var mid := project(ApparentPlace.aberrate(c[2], ApparentPlace.earth_beta(tt)), c)
		p.sun = through(project((q.sun as DVec3).normalized(), c) - mid, flaws)
		p.moon = through(project((q.moon as DVec3).normalized(), c) - mid, flaws)
		p.rs = float(q.rs) * 206264.806
		p.rm = float(q.rm) * 206264.806
		p.pole = EclipseView.pole_angle(q.sun)
		p.look = EclipseView.features(eclipse.tt)
	p.place_stars(flaws, rng)
	return p

## [east, north, middle] of a plate pointed at `c`.
static func _aimed(c: DVec3) -> Array[DVec3]:
	var east := DVec3.new(-c.y, c.x, 0.0).normalized()
	return [east, c.cross(east), c]

## Whether any of a disc of angular radius `r` (rad) towards `d` falls on `camera`'s glass when it points at `c`.
static func reaches(camera: String, c: DVec3, d: DVec3, r: float) -> bool:
	if d.dot(c) <= 0.0: return false
	var p := EclPlate.new()
	p.spec = EclData.CAMERAS[camera]
	var past := (project(d, _aimed(c)).abs() - p.half_size()).max(Vector2.ZERO)
	return past.length() < r * 206264.806

## The same camera on any field by night, for the desk: `list` [[direction, B, name], …], `trans` the air's share and
## `sky` its brightness in B = 0 stars per ″², as the plate gets it.
static func of_field(camera: String, c: DVec3, list: Array, when: float, length: float, trans: float, sky: float, plate_seed: int) -> EclPlate:
	var p := EclPlate.new()
	p.cam = camera
	p.spec = EclData.CAMERAS[camera]
	p.jd = when
	p.secs = length
	p.light = length * trans
	p.glow = sky / maxf(trans, 1e-6)
	p.seed = plate_seed
	var ax := _aimed(c)
	var half := p.half_size()
	var rng := RandomNumberGenerator.new()
	rng.seed = plate_seed
	var own := Vector2(SHIMMER / sqrt(maxf(length, 0.5)), SHIFT * p.scale_as() / 1000.0).length()
	for i in list.size():
		var d: DVec3 = list[i][0]
		if d.dot(c) < 0.9: continue
		var at := project(d, ax)
		if absf(at.x) > half.x or absf(at.y) > half.y: continue
		at += Vector2(rng.randfn(), rng.randfn()) * own
		var s := {"i": i, "no": 0, "name": list[i][2], "x": at.x, "y": at.y, "b": float(list[i][1]), "seen": false}
		s.seen = p.contrast(s) > SHOWS
		p.stars.append(s)
	return p

func sky_density() -> float:
	return density(behind(Vector2.ZERO) * gain())

## B of the faintest star that shows on a plate of the night sky; −4 when none would.
func limit() -> float:
	for i in 190:
		var b := 15.0 - 0.1 * i
		if contrast({"x": 0.0, "y": 0.0, "b": b}) > SHOWS: return b
	return -4.0

## Transmission of clear air towards the field at `when`.
static func air(at: String, when: float) -> float:
	var here: Dictionary = EclData.PLACES[at]
	var s := EarthFrame.site(EarthFrame.tt_of_civil(when), deg_to_rad(here.lat), deg_to_rad(here.lon), here.h)
	var alt := rad_to_deg(EarthFrame.altitude(s, axes()[2]))
	return pow(10.0, -0.4 * K_B * SkyConditions.airmass(alt)) if alt > 0.0 else 0.0

## Set the stars down. `flaws` is the camera's own {turn, scale, dx, dy, bend: [six]} (rad, share, ″, ″
## at 50′), the same for its plates of one day but for what `rng` adds.
func place_stars(flaws: Dictionary, rng: RandomNumberGenerator) -> void:
	spec = EclData.CAMERAS[cam]
	var dirs := _field.map(func(r): return r[0])
	var ps := places(dirs, at, jd, world_gamma)
	var scale := scale_as()
	# What moves one star and not its neighbour.
	var own := Vector2(SHIMMER / sqrt(maxf(secs, 0.5)), SHIFT * scale / 1000.0).length()
	var mid := Vector2(spec.mid[0], spec.mid[1]) * EclData.UNIT
	var half := Vector2(spec.w, spec.h) * 0.5 * scale
	for i in _field.size():
		var p := through(ps[i], flaws) + Vector2(rng.randfn(), rng.randfn()) * own - mid
		if absf(p.x) > half.x or absf(p.y) > half.y: continue
		stars.append({"i": i, "no": _field[i][2], "name": _field[i][3], "x": p.x, "y": p.y, "b": _field[i][1], "seen": false})
	sun -= mid
	moon -= mid
	for s: Dictionary in stars: s.seen = contrast(s) > SHOWS

## What the air and the Earth's motion do to the stars `idx` between plate `b` and plate `a`, ″: known, and taken off
## before anything is laid to the camera or to gravity, as the paper does.
static func known(idx: Array, a: EclPlate, b: EclPlate) -> PackedVector2Array:
	var dirs := idx.map(func(i): return _field[i][0])
	var p := places(dirs, a.at, a.jd, NAN)
	var q := places(dirs, b.at, b.jd, NAN)
	for i in p.size(): p[i] -= q[i]
	return p

## The camera's own distortion of a place on the plate.
static func through(p: Vector2, k: Dictionary) -> Vector2:
	var u := p / EclData.UNIT
	var b: Array = k.get("bend", [0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	return p * (1.0 + float(k.scale)) + Vector2(-p.y, p.x) * float(k.turn) + Vector2(float(k.dx) + b[0] * u.x * u.x + b[1] * u.x * u.y + b[2] * u.y * u.y,
		float(k.dy) + b[3] * u.x * u.x + b[4] * u.x * u.y + b[5] * u.y * u.y)

## ″ to the millimetre.
func scale_as() -> float:
	return 206.264806 / float(spec.f)

func half_size() -> Vector2:
	return Vector2(spec.w, spec.h) * 0.5 * scale_as()

# LIGHT AND SILVER

## Photons per µm² for one B = 0 star per ″², over the whole exposure.
func gain() -> float:
	var um := 1000.0 / scale_as()
	return PHOTONS * PI * 0.25 * float(spec.d) * float(spec.d) * float(spec.pass) * light / (um * um)

func core() -> float:
	return Vector2(float(spec.fwhm), blur).length() / 1.287

static func density(e: float) -> float:
	return FOG + D_SAT * (1.0 - exp(-GAMMA * 0.4342945 * log(1.0 + pow(e / E_S, TOE)) / TOE / D_SAT))

## The light behind the stars at `p`, in B = 0 stars per ″².
func behind(p: Vector2) -> float:
	if night: return glow
	# Totality's own sky, about 12.9 V to the square arcsecond.
	var e := 5.0e-6
	var q := p - sun
	var r := q.length() / rs
	var all := pow(10.0, -0.4 * SUN_B)
	if leak > 0.0: e += leak / maxf(light, 1e-9) * all * AUREOLE * 3600.0 / (q.length_squared() + 1.0e4)
	var disc := all / (PI * rs * rs) * CENTRE
	var edge := p.distance_to(moon) - rm
	if edge > 0.0 and r > 1.0:
		var a := atan2(q.x, q.y)
		e += disc * EclipseView.corona(look, r, a, pole)
		for v: Vector4 in look.uProminence:
			if v.w < 0.5: continue
			var x := wrapf(a - pole - v.x, -PI, PI) / v.y
			var y := (r - 1.0) / v.z
			if absf(x) < 1.2 and y < 1.2: e += disc * 1.0e-5 * exp(-pow((Vector2(x, y).length() - 0.75) / 0.2, 2.0) if v.w > 1.5 else -(x * x * 2.0 + y * y * 3.0))
	# The crescent itself, or the ring of light the glass spreads round it.
	if leak > 0.0 and edge > 0.0 and r < 1.0: e += disc
	return e

## A star's peak over the grain it lies in, both as density in a spot of its own width.
func contrast(s: Dictionary) -> float:
	var g := gain()
	var c := core()
	var b := behind(Vector2(s.x, s.y))
	var d0 := density(b * g)
	var d := density((b + pow(10.0, -0.4 * float(s.b)) / (PI * c * c) * 0.6) * g)
	var spot := 1.287 * c * 1000.0 / scale_as()
	return (d - d0) / (GRAIN * sqrt(maxf(d0, FOG)) * 48.0 / spot)

## Density over a window centred on `mid`, `px` ″ to a pixel, north up and east left. The same spot has the same grain.
func densities(mid: Vector2, px: float, w: int, h: int) -> PackedFloat32Array:
	var e := PackedFloat32Array()
	e.resize(w * h)
	# The corona is smooth: a coarse grid of it is enough under a microscope.
	var step := 1 if px > 8.0 else 6
	var gw := w / step + 2
	var gh := h / step + 2
	var grid := PackedFloat32Array()
	grid.resize(gw * gh)
	for j in gh:
		for i in gw: grid[j * gw + i] = behind(mid + Vector2(-(i * step + 0.5 - w * 0.5), h * 0.5 - j * step - 0.5) * px)
	for j in h:
		var gj := j / step
		var fj := float(j % step) / step
		for i in w:
			var gi := i / step
			var fi := float(i % step) / step
			var k := gj * gw + gi
			e[j * w + i] = grid[k] if step == 1 else lerpf(lerpf(grid[k], grid[k + 1], fi), lerpf(grid[k + gw], grid[k + gw + 1], fi), fj)
	var c := core()
	for s: Dictionary in stars:
		var at := Vector2((mid.x - s.x) / px + w * 0.5, h * 0.5 - (s.y - mid.y) / px)
		_star(e, w, h, at, pow(10.0, -0.4 * float(s.b)), maxf(c, px * 0.55) / px, px)
	var g := gain()
	var noise := AstroPlate.grain()
	var grain := GRAIN * 42.54 / (px * 1000.0 / scale_as())
	var ox := roundi(-mid.x / px) - w / 2 + hash(["ox", seed]) % 4099
	var oy := roundi(-mid.y / px) - h / 2 + hash(["oy", seed]) % 4099
	for j in h:
		var row := (posmod(j + oy, 251) * 257) & 0xffff
		for i in w:
			var d := density(e[j * w + i] * g)
			e[j * w + i] = maxf(d + grain * sqrt(d) * noise[(row + posmod(i + ox, 8191) * 7) & 0xffff], 0.0)
	return e

static func _star(e: PackedFloat32Array, w: int, h: int, at: Vector2, f: float, c: float, px: float) -> void:
	var peak := f / (PI * c * c * px * px)
	var r := ceili(c * 9.0)
	for j in range(maxi(int(at.y) - r, 0), mini(int(at.y) + r + 1, h)):
		for i in range(maxi(int(at.x) - r, 0), mini(int(at.x) + r + 1, w)):
			var q := 1.0 + Vector2(i + 0.5, j + 0.5).distance_squared_to(at) / (c * c)
			e[j * w + i] += peak / (q * q)

## A window on the light table: dark stars, pale glass.
func view(mid: Vector2, px: float, w: int, h: int, clear_at := NAN) -> Image:
	var d := densities(mid, px, w, h)
	var out := PackedByteArray()
	out.resize(w * h)
	var base := FOG if is_nan(clear_at) else clear_at
	for i in out.size(): out[i] = int(clampf(225.0 * exp(-1.3 * (d[i] - base)), 0.0, 255.0))
	return Image.create_from_data(w, h, false, Image.FORMAT_L8, out)

## The plate developed whole: on a worker.
func develop() -> void:
	var half := half_size()
	var px := half.y * 2.0 / 420.0
	image = view(Vector2.ZERO, px, int(half.x * 2.0 / px), 420)

const LOUPE := 34.0
## A star under the microscope, `n` pixels square, LOUPE ″ across, centred where the catalogue would have it.
func loupe(at: Vector2, n := 68) -> Image:
	return view(at, LOUPE / n, n, n, density(behind(at) * gain()))

## Where a careful hand sets the wire on the star nearest `at`: the middle of its image over a sloping background, with
## the wire's own error. INF if there is nothing there to set on.
func centre(at: Vector2) -> Vector2:
	var near := {}
	for s: Dictionary in stars:
		if s.seen and Vector2(s.x, s.y).distance_to(at) < LOUPE * 0.5: near = s
	if near.is_empty(): return Vector2(INF, INF)
	var c := core()
	var px := clampf(c * 0.35, 0.5, 3.0)
	var n := int(c * 7.0 / px) | 1
	var p := Vector2(near.x, near.y).snapped(Vector2.ONE * px)
	var d := densities(p, px, n, n)
	# The plane through the window's rim is the sky.
	var rim := [0.0, 0.0, 0.0, 0.0]
	for i in n:
		rim[0] += d[i] / n; rim[1] += d[(n - 1) * n + i] / n; rim[2] += d[i * n] / n; rim[3] += d[i * n + n - 1] / n
	var h := (n - 1) * 0.5
	var base: float = (rim[0] + rim[1] + rim[2] + rim[3]) * 0.25
	var gx: float = (rim[3] - rim[2]) / (n - 1)
	var gy: float = (rim[1] - rim[0]) / (n - 1)
	var o := Vector2.ZERO
	var s2 := pow(c * 0.9 / px, 2.0)
	for k in 6:
		var sum := 0.0
		var m := Vector2.ZERO
		for j in n:
			for i in n:
				var q := Vector2(i - h, j - h)
				var w := exp(-0.5 * q.distance_squared_to(o) / s2) * (d[j * n + i] - base - gx * q.x - gy * q.y)
				sum += w
				m += q * w
		if sum <= 0.0: break
		# The weight pulls the middle back halfway for an image as wide as itself.
		o += (m / sum - o) * 1.6
	if o.length() > n * 0.4: return Vector2(INF, INF)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["wire", seed, roundi(p.x), roundi(p.y)])
	return p + Vector2(-o.x, -o.y) * px + Vector2(rng.randfn(), rng.randfn()) * WIRE * scale_as() / 1000.0
