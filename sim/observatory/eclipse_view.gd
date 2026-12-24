class_name EclipseView
extends RefCounted

# The covered Sun as it is drawn at an observing site (eclipse_sun.gdshader), and the glare moved to
# whatever light is left: a crescent, then the last bead. What the corona looks like is chosen here
# from the date, by where it falls in the sunspot cycle, and from the eclipse's own seed.

const EXTENT := 0.065
const DISC := 2400.0           # LocalView's own, at the disc's centre
## The Sun's north pole, ICRF (IAU 2015).
const POLE := [286.13, 63.87]
## Sunspot minima and maxima, years (SILSO's smoothed numbers, Royal Observatory of Belgium), the last maximum
## and what follows a forecast.
const MINIMA := [1901.7, 1913.6, 1923.6, 1933.8, 1944.2, 1954.3, 1964.9, 1976.5, 1986.8, 1996.4, 2008.5, 2019.9, 2031.0]
const MAXIMA := [1906.1, 1917.6, 1928.4, 1937.4, 1947.5, 1958.3, 1968.9, 1979.8, 1989.6, 2000.4, 2013.1, 2024.8]
## How long the edge holds as the Moon's libration turns, days.
const EDGE_DAYS := 0.02

var quad: MeshInstance3D = null
var mat: ShaderMaterial = null
var limb: LunarLimb = null
var _limb_tt := NAN
var _drawn_for := NAN
## The light left and where it comes from, east and north of the Sun's centre in Sun radii, beads included.
var left := 1.0
var from := Vector2.ZERO

## 0 at sunspot maximum, 1 at minimum, by the nearest turning points; 11 years a cycle beyond the table.
static func quiet(year: float) -> float:
	var y := year
	while y > MINIMA[-1]: y -= 11.0
	while y < MINIMA[0]: y += 11.0
	for i in MAXIMA.size():
		if y <= MAXIMA[i] and y >= MINIMA[i]: return 0.5 + 0.5 * cos(PI * (y - MINIMA[i]) / (MAXIMA[i] - MINIMA[i]))
		if y >= MAXIMA[i] and y <= MINIMA[i + 1]: return 0.5 - 0.5 * cos(PI * (y - MAXIMA[i]) / (MINIMA[i + 1] - MAXIMA[i]))
	return 0.5

func build(local: LocalView) -> void:
	if quad != null: return
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/observatory/eclipse_sun.gdshader")
	mat.render_priority = LocalView.ORDER.sun
	var sq := QuadMesh.new()
	sq.size = Vector2(1, 1)
	quad = MeshInstance3D.new()
	quad.name = "eclipse"
	quad.mesh = sq
	quad.material_override = mat
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.custom_aabb = AABB(Vector3(-4.0e6, -4.0e6, -4.0e6), Vector3(8.0e6, 8.0e6, 8.0e6))
	local.root.add_child(quad)

func dispose() -> void:
	if quad != null: quad.free()
	quad = null
	mat = null
	limb = null
	_limb_tt = NAN
	_drawn_for = NAN

## After LocalView.update and apply_origin. `seen` is SolarEclipse.seen's, `turn` takes a GCRS vector to
## the site's axes, `year` the date's.
func update(local: LocalView, e: SolarEclipse, seen: Dictionary, sky: EclipseSky, turn: Callable, tt: float, exposure: float) -> void:
	build(local)
	quad.visible = true
	if limb == null or absf(tt - _limb_tt) > EDGE_DAYS:
		_limb_tt = tt
		limb = LunarLimb.seen(seen.moon, EarthFrame.tdb_of_tt(tt))
		mat.set_shader_parameter("uEdge", limb.texture)
	if _drawn_for != e.tt:
		_drawn_for = e.tt
		_corona(e.tt)
	var s: DVec3 = seen.sun
	var su := s.normalized()
	var axes := LunarLimb.sky_axes(s)
	var d := (seen.moon as DVec3).normalized().sub(su)
	var rs: float = seen.rs
	var moon := Vector2(d.dot(axes[1]), d.dot(axes[0])) / rs
	var k: float = float(seen.rm) / rs
	var north := (turn.call(axes[0]) as DVec3).to_v3()
	var east := (turn.call(axes[1]) as DVec3).to_v3()
	var at := (turn.call(su) as DVec3).to_v3()
	mat.set_shader_parameter("uSun", at)
	mat.set_shader_parameter("uNorth", north)
	mat.set_shader_parameter("uEast", east)
	mat.set_shader_parameter("uRs", rs)
	mat.set_shader_parameter("uMoon", moon)
	mat.set_shader_parameter("uK", k)
	mat.set_shader_parameter("uExtent", EXTENT)
	mat.set_shader_parameter("uPole", pole_angle(s))
	# Against the overhead Sun's colour, which is what looks white by day.
	mat.set_shader_parameter("uThrough", local.sun_extinction * exp(-float((local.sun_mat.get_shader_parameter("uTau") as Vector3).y)))
	mat.set_shader_parameter("uDisc", DISC)
	# The disc's centre in the sky dome's units: 1/(π r²) of the irradiance, over the mean of the limb darkening.
	mat.set_shader_parameter("uTrue", SkyMS.GAIN * exposure / (PI * rs * rs) / 0.81)
	_light(moon, k, sky)
	var g := (at + (east * from.x + north * from.y) * rs).normalized()
	var sm := local.sun_mat
	sm.set_shader_parameter("uDisc", 0.0)
	# A smaller Sun of the same brightness, where the light is: the glare and its rays shrink with it.
	sm.set_shader_parameter("uAngR", maxf(rs * sqrt(left), 1e-7))
	local.sun_disc.visible = local.sun_disc.visible and left > 1e-7
	local.sun_disc.position = g * LocalView.SUN_DIST
	local.flare_mat.set_shader_parameter("uSunLocal", g)
	local.flare_mat.set_shader_parameter("uSunRGB", local.flare_mat.get_shader_parameter("uSunRGB") * left)

func hide(local: LocalView) -> void:
	if quad == null or not quad.visible: return
	quad.visible = false
	local.sun_mat.set_shader_parameter("uDisc", 1.0)

## The light left and its centroid. Near the inner contacts it is summed round the limb with the Moon's
## own edge, so a valley still shines after the mean circle has closed.
func _light(moon: Vector2, k: float, sky: EclipseSky) -> void:
	left = sky.left.g
	var away := -moon.normalized() if moon.length() > 1e-9 else Vector2.ZERO
	# Seen from the Sun's centre the crescent's light sits this far out.
	from = away * lerpf(0.0, 0.92, clampf(1.0 - left, 0.0, 1.0) ** 2)
	if absf(moon.length() - (k - 1.0)) > 0.012 or k < 1.0: return
	var sum := 0.0
	var c := Vector2.ZERO
	var n := LunarLimb.N
	for i in n:
		var a := TAU * i / n
		var dir := Vector2(sin(a), cos(a))
		var open_ := 1.0 - (moon.dot(dir) + k * (1.0 + limb.edge[i]))
		if open_ <= 0.0: continue
		# The limb's brightness, from a third of the centre's at the very edge.
		var l := open_ * (0.30 + 0.9 * sqrt(2.0 * open_))
		sum += l
		c += dir * l
	left = sum * TAU / n / (PI * 0.81)
	from = c / sum if sum > 0.0 else Vector2.ZERO

func _corona(tt: float) -> void:
	var f := features(tt)
	for k: String in f: mat.set_shader_parameter(k, f[k])

## What the corona of the eclipse at `tt` is drawn with, as the shader's own uniforms: the same on the sky and on a plate.
static func features(tt: float) -> Dictionary:
	var q := quiet(EarthFrame.year_of(tt))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["corona", roundi(tt)])
	var seed_ := rng.randf() * 20.0
	# Few and near the equator on a quiet Sun, many and anywhere on an active one.
	var rows := PackedVector4Array()
	var count := roundi(lerpf(12.0, 5.0, q))
	for i in 14:
		if i >= count:
			rows.append(Vector4.ZERO)
			continue
		var side := 1.0 if i % 2 == 0 else -1.0
		var lat := rng.randfn(0.0, lerpf(0.75, 0.22, q))
		lat = clampf(lat, -1.45, 1.45)
		rows.append(Vector4(side * (PI * 0.5 - lat), rng.randf_range(0.16, 0.34) * lerpf(0.85, 1.5, q), rng.randf_range(0.5, 1.15), rng.randf_range(-1.0, 1.0)))
	var prom := PackedVector4Array()
	for i in 6:
		var on := i < roundi(lerpf(5.0, 2.0, q))
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var lat := (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(0.2, 0.9)
		prom.append(Vector4(side * (PI * 0.5 - lat), rng.randf_range(0.03, 0.09), rng.randf_range(0.025, 0.08), 1.0 if on else 0.0))
	# The great prominence of 1919 May 29, which both expeditions photographed and which was seen to
	# erupt a few hours later (Pettit 1919). Its place on the limb, size and shape here are guesses.
	if absf(tt - 2422108.05) < 1.0: prom[0] = Vector4(PI * 0.5 + 0.35, 0.20, 0.17, 2.0)
	return {"uQuiet": q, "uSeed": seed_, "uStreamer": rows, "uProminence": prom}

## The Sun's north pole on the sky towards `s`: its position angle, rad.
static func pole_angle(s: DVec3) -> float:
	var axes := LunarLimb.sky_axes(s)
	var pole := EarthFrame.radec_vec(deg_to_rad(POLE[0]), deg_to_rad(POLE[1]))
	return atan2(pole.dot(axes[1]), pole.dot(axes[0]))

## The shader's corona() without its fine rays: brightness over the disc's centre at `r` Sun radii, position angle `a`.
static func corona(f: Dictionary, r: float, a: float, pole: float) -> float:
	var lat := asin(clampf(cos(a - pole), -1.0, 1.0))
	var flat_ := lerpf(0.04, 0.30, float(f.uQuiet)) * smoothstep(1.0, 2.0, r)
	var s := r * (1.0 + flat_ * sin(lat) * sin(lat) / (1.0 - flat_))
	var k := 1.425 * pow(s, -7.0) + 2.565 * pow(s, -17.0)
	var pull := 0.0
	for h: Vector4 in f.uStreamer:
		if h.z <= 0.0: continue
		var w := h.y * (0.28 + 0.72 * exp(-1.5 * (r - 1.0)))
		var d := wrapf(a - pole - h.x - h.w * (r - 1.0) * 0.12, -PI, PI) / w
		pull += h.z * exp(-d * d)
	k *= lerpf(1.0, 0.30 + 1.15 * pull, smoothstep(1.0, 1.7, r)) * (1.0 + 1.6 * pull * smoothstep(1.6, 3.5, r))
	return (k + 0.0532 * pow(s, -2.5)) * 1.0e-6
