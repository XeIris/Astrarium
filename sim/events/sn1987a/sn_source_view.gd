class_name SnSourceView
extends EventView

# Sanduleak −69° 202 from its core to its ring, over twelve powers of ten in size and from
# milliseconds to years in time. The scene keeps one size and its contents are scaled: `zoom`
# is log10 of the centimetres in one scene unit, so nothing overflows a float. Every moment is
# the one its light or its neutrinos reach Earth. docs/physics/sn1987a.md#the-source.

const CUT := preload("res://shaders/events/sn1987a_cut.gdshader")
const STAR := preload("res://shaders/events/sn1987a_star.gdshader")
const DEBRIS := preload("res://shaders/events/sn1987a_debris.gdshader")
const RING := preload("res://shaders/events/sn1987a_ring.gdshader")
const DAY := 86400.0
const OUT := Sn1987aRun.BREAKOUT
const RING_CM := 6.23e17
const JUMPS := {"core": 7.35, "layers": 10.6, "star": 12.6, "ejecta": 0.0, "ring": 17.85}
const NEAR_FOV := 24.0
const LOW := 6.3
const HIGH := 18.6
## Fast gas ahead of the photosphere, and the slow clumps the later light comes from, cm/s.
const V_FAST := 2.0e9
const V_CORE := 3.5e8
## The cut's axes: across it, up it, and out of it towards the first view.
static var FACE := Basis(Vector3.UP, 1.55) * Basis(Vector3.RIGHT, -0.14)
## This view's axes on the orrery's sky: west, north, and towards the Earth, so that from
## there the ring stands before the stars seen past it (which are the Milky Way's, and nearer).
static var SKY := _sky_axes()

var zoom := 12.6
var _aim := 12.6
## The camera's scale goes with the shock and then with the light, until the player moves it.
var follows := true
## Which of the buttons the camera went to, "" after a turn of the wheel.
var held := ""
var _fov_goal := NEAR_FOV
var cut: MeshInstance3D
var cut_mat: ShaderMaterial
var star: MeshInstance3D
var star_mat: ShaderMaterial
var debris: MeshInstance3D
var debris_mat: ShaderMaterial
var rings: Node3D
var ring_mats: Array[ShaderMaterial] = []
var flare: MeshInstance3D
var flare_mat: StandardMaterial3D
var _beat := 0.0
var _t := 0.0

## How fast "Follow" runs the clock here.
static func pace(t: float) -> float:
	if t < -30.0: return 120.0
	if t < -0.6: return maxf(-t / 2.5, 0.2)
	if t < 0.6: return 0.12
	if t < OUT - 150.0: return maxf(t / 4.0, 0.25) if t < 1500.0 else 450.0
	if t < OUT + 900.0: return 90.0
	return clampf((t - OUT) / 7.0, 100.0, 30.0 * DAY)

func build() -> void:
	sky = true
	yaw = 0.95
	pitch = 0.32
	_set_fov(NEAR_FOV)
	caption = "Sanduleak −69° 202, 168,000 light years away. Sizes and dates come from the neutrinos, published models and the light curve; the layers inside, the swirls and the clumps are illustrative, and brightness is rescaled so that each moment can be seen."
	root.basis = SKY
	cut_mat = ShaderMaterial.new()
	cut_mat.shader = CUT
	# One round face through the middle, turned a little from the first view so that the star's
	# skin shows round its edge.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 96:
		for a: float in [-1.0, i / 96.0 * TAU, (i + 1) / 96.0 * TAU]: st.add_vertex(Vector3.ZERO if a < 0.0 else Vector3(cos(a), sin(a), 0.0) * 60.0)
	cut = MeshInstance3D.new()
	cut.mesh = st.commit()
	cut.material_override = cut_mat
	cut.basis = FACE
	root.add_child(cut)
	star = _ball(64)
	star_mat = ShaderMaterial.new()
	star_mat.shader = STAR
	star_mat.set_shader_parameter("cut_normal", FACE.z)
	star.material_override = star_mat
	debris = _ball(32)
	debris_mat = ShaderMaterial.new()
	debris_mat.shader = DEBRIS
	debris.material_override = debris_mat
	_build_rings()
	flare = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	flare.mesh = quad
	flare_mat = StandardMaterial3D.new()
	flare_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flare_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flare_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flare_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	flare_mat.no_depth_test = true
	flare_mat.albedo_texture = _soft_dot()
	flare.material_override = flare_mat
	root.add_child(flare)
	zoom = _interest(run.clock.t)
	_aim = zoom

static func _sky_axes() -> Basis:
	var z := -SkyModel.radec_to_scene(SnData.RA, SnData.DEC).to_v3()
	var y := SkyModel.radec_to_scene(SnData.RA, SnData.DEC + 0.5).to_v3()
	y = (y - z * y.dot(z)).normalized()
	return Basis(y.cross(z), y, z)

func eye() -> Vector3:
	return SKY * super()

func basis() -> Basis:
	return Basis.looking_at(-eye(), SKY.y)

func _ball(n: int) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = n * 2
	s.rings = n
	var mi := MeshInstance3D.new()
	mi.mesh = s
	root.add_child(mi)
	return mi

static func _soft_dot() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.06, 0.18, 0.45, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1), Color(0.75, 0.75, 0.75), Color(0.16, 0.16, 0.16), Color(0.03, 0.03, 0.03), Color(0, 0, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 256
	t.height = 256
	return t

## The ring's own axes: Earth is along +z and north is up, so the northern rim is the near one.
static func ring_point(a: float, r := 1.0, up := 0.0) -> Vector3:
	var i := deg_to_rad(SnSurvey.RING_TILT)
	return Vector3(1, 0, 0) * r * cos(a) + Vector3(0, cos(i), sin(i)) * r * sin(a) + Vector3(0, -sin(i), cos(i)) * up

func _build_rings() -> void:
	rings = Node3D.new()
	root.add_child(rings)
	# [radius, height above the inner ring's plane, thickness, brightness, fading (d)]: the outer pair
	# are 0.83 and 0.86 pc across and about 1.3 light years out along the axis.
	for q: Array in [[1.0, 0.0, 0.034, 1.0, 330.0], [2.06, 1.95, 0.022, 0.16, 700.0], [2.13, -1.95, 0.022, 0.16, 700.0]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 160
		var m := 14
		for i in n:
			for j in m:
				for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var a := (i + c.x) / float(n) * TAU
					var b := (j + c.y) / float(m) * TAU
					var mid := ring_point(a, q[0], q[1])
					var p := ring_point(a, float(q[0]) + float(q[2]) * cos(b), float(q[1]) + float(q[2]) * sin(b) * 0.7)
					st.set_normal((p - mid).normalized())
					st.add_vertex(p)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var mat := ShaderMaterial.new()
		mat.shader = RING
		mat.set_shader_parameter("level", 1.1 * float(q[3]))
		mat.set_shader_parameter("fade_days", q[4])
		mat.set_shader_parameter("seen", 0.02 * float(q[3]))
		mi.material_override = mat
		rings.add_child(mi)
		ring_mats.append(mat)

# WHAT IS WHERE

## The shock's radius, cm: held near 150 km for 0.4 s, then a power law to the surface.
static func shock(t: float) -> float:
	if t < 0.0: return 0.0
	if t < 0.4: return lerpf(3.0e6, 1.5e7, smoothstep(0.0, 0.08, t))
	return 1.5e7 * pow(t / 0.4, log(SnData.STAR_R_CM / 1.5e7) / log(OUT / 0.4))

## The iron core falling in (1500 km to 50 km in a quarter of a second), then the neutron star
## settling to 12 km.
static func core(t: float) -> float:
	if t < -0.25: return 1.5e8
	if t < 0.0: return lerpf(1.5e8, 5.0e6, pow((t + 0.25) / 0.25, 3.0))
	return 1.2e6 + 3.8e6 * exp(-t / 1.2)

## The burst's strength: a bright half second, then the neutron star cooling.
static func burst(t: float) -> float:
	if t < 0.0: return 0.0
	return 0.75 * exp(-t / 0.55) + 0.25 * exp(-t / 4.65)

## log10 cm per unit that frames what is happening.
func _interest(t: float) -> float:
	if t < -20.0: return 12.6
	if t < 0.4: return lerpf(8.0, 7.35, smoothstep(-0.4, 0.0, t)) if t > -1.0 else lerpf(12.6, 8.0, (t + 20.0) / 19.0)
	if t < OUT: return minf(_lg(shock(t)) + 0.15, 12.6)
	var d := t / DAY
	if d < 60.0: return maxf(_lg(SnData.photosphere(d)[0]), 12.4) + 0.15
	return lerpf(_lg(1.3e15) + 0.15, 17.85, smoothstep(60.0, 95.0, d))

static func _lg(x: float) -> float:
	return log(maxf(x, 1e-30)) / log(10.0)

## The frame always holds 1.3 units above and below the middle.
func _set_fov(deg: float) -> void:
	fov = deg
	radius = 1.305 / tan(deg_to_rad(deg) * 0.5)

func wheel(dy: float) -> void:
	follows = false
	held = ""
	_fov_goal = NEAR_FOV
	_aim = clampf(_aim + dy * 0.0011, LOW, HIGH)

func set_distance(_r: float) -> void:
	pass

func jump(to: String) -> bool:
	if to != "follow" and not JUMPS.has(to): return false
	follows = to == "follow"
	held = to
	# The Earth is too far off for perspective, and looks straight at the ring's face.
	_fov_goal = 5.0 if to == "ring" else NEAR_FOV
	if to == "ring":
		yaw = 0.0
		pitch = 0.0
	elif yaw == 0.0 and pitch == 0.0:
		yaw = 0.95
		pitch = 0.32
	return true

## The gas's outer edge that is still seen, cm: the fast first layers, then the slow bright insides.
static func debris_edge(t: float) -> float:
	var d := t / DAY
	return maxf((V_FAST if d < 60.0 else lerpf(V_FAST, V_CORE * 1.6, smoothstep(60.0, 140.0, d))) * (t - OUT), 1.0)

func update(dt: float, t: float) -> void:
	_t = t
	_beat += dt
	if follows: _aim = _interest(t)
	elif held == "ejecta": _aim = maxf(_lg(debris_edge(t)) + 0.05, 12.6)
	elif held != "": _aim = JUMPS[held]
	if absf(fov - _fov_goal) > 0.01: _set_fov(exp(lerpf(log(fov), log(_fov_goal), 1.0 - exp(-dt * 5.0))))
	zoom = lerpf(zoom, _aim, 1.0 - exp(-dt * (4.0 if follows else 3.0)))
	var unit := pow(10.0, zoom)
	var d := t / DAY
	var inside := t < OUT
	var ph := SnData.photosphere(d)
	# Inside the star.
	cut.visible = inside
	if inside:
		cut_mat.set_shader_parameter("lg_unit", zoom)
		cut_mat.set_shader_parameter("lg_shock", _lg(shock(t)))
		cut_mat.set_shader_parameter("lg_core", _lg(core(t)))
		cut_mat.set_shader_parameter("collapsed", 1.0 if t >= 0.0 else 0.0)
		cut_mat.set_shader_parameter("neutrinos", pow(burst(t), 0.4) if t < 40.0 else 0.0)
		cut_mat.set_shader_parameter("beat", _beat)
		cut_mat.set_shader_parameter("heat", lerpf(1.2, 0.75, clampf(t / OUT, 0.0, 1.0)))
	# The surface: the star's, then the photosphere's until the gas thins about day 125.
	var size := float(ph[0]) / unit
	var gone := smoothstep(100.0, 135.0, d)
	star.visible = size > 0.004 and size < 50.0 and gone < 1.0
	if star.visible:
		star.scale = Vector3.ONE * size
		var c := Stellar.blackbody_color(minf(float(ph[1]), 40000.0))
		star_mat.set_shader_parameter("colour", Vector3(pow(c.r, 1.5), pow(c.g, 1.5), pow(c.b, 1.5)))
		star_mat.set_shader_parameter("level", 1.0 if inside else lerpf(2.8, 1.2, clampf(_lg(maxf(t - OUT, 1.0)) / 5.2, 0.0, 1.0)))
		star_mat.set_shader_parameter("cut", inside)
		star_mat.set_shader_parameter("beat", _beat)
		star_mat.set_shader_parameter("mottle", 0.12 if inside else 0.15)
		star_mat.set_shader_parameter("glow_through", smoothstep(OUT - 25.0, OUT, t) if inside else 0.0)
		star_mat.set_shader_parameter("solid", 1.0 - gone)
	# The gas thrown off, seen as a haze ahead of the photosphere and then for itself.
	var b := debris_edge(t) / unit if not inside else 0.0
	debris.visible = b > 0.004 and b < 60.0
	if debris.visible:
		debris.scale = Vector3.ONE * b
		debris_mat.set_shader_parameter("eye", super.eye() / b)
		debris_mat.set_shader_parameter("hollow", minf(size / b, 0.98) if gone < 0.5 else 0.0)
		debris_mat.set_shader_parameter("level", lerpf(0.35, 1.5, gone) * lerpf(1.0, 0.35, smoothstep(300.0, 1300.0, d)))
		debris_mat.set_shader_parameter("colour", Vector3(1.0, 0.32, 0.20) if gone > 0.0 else Vector3(0.55, 0.65, 1.0))
	# The rings.
	var rs := RING_CM / unit
	rings.visible = rs > 0.01 and rs < 40.0
	if rings.visible:
		rings.scale = Vector3.ONE * rs
		for m in ring_mats: m.set_shader_parameter("days", d)
	# Too small to see: a point of light, as bright as its magnitude, on a scale that shows it.
	var small := maxf(size, b * 0.25 if gone > 0.5 else 0.0)
	flare.visible = small < 0.35
	if flare.visible:
		var m := SnData.mag("V", d)
		var k := clampf(1.15 - 0.075 * m, 0.10, 0.95)
		flare.scale = Vector3.ONE * (0.10 + 0.42 * k)
		var c := Stellar.blackbody_color(clampf(float(ph[1]), 4500.0, 30000.0))
		flare_mat.albedo_color = Color(c.r, c.g, c.b) * (1.0 * k * smoothstep(0.35, 0.10, small))

func labels() -> Array:
	var unit := pow(10.0, zoom)
	var out := []
	var add := func(r_cm: float, dir: Vector3, text: String, sub: String, col := Color(0.74, 0.86, 1.0)) -> void:
		var s := r_cm / unit
		if s > 0.05 and s < 2.0: out.append({"at": dir.normalized() * s, "text": text, "sub": sub, "col": col})
	var amber := Color(1.0, 0.76, 0.38)
	if _t < OUT:
		var side := FACE.x
		add.call(core(_t), side * 0.4 + Vector3.UP, "Neutron star" if _t >= 0.0 else "Iron core", "%s across" % size_text(core(_t) * 2.0), amber)
		if _t >= 0.0: add.call(shock(_t), side + Vector3.DOWN * 0.7, "Shock", "%s from the centre" % size_text(shock(_t)), amber)
		if _t < 0.0 or shock(_t) < 1e9:
			add.call(5.0e8, side + Vector3.UP * 0.5, "Silicon", "typical of models")
			add.call(1.0e10, side + Vector3.UP * 0.5, "Carbon and oxygen", "typical of models")
		if shock(_t) < 5.0e10: add.call(5.0e10, side + Vector3.UP * 0.8, "Helium", "typical of models")
		add.call(SnData.STAR_R_CM, Vector3.UP * 0.8 - side, "Surface", "48 times the Sun's size, 16,000 K")
	else:
		var d := _t / DAY
		var ph := SnData.photosphere(d)
		if d < 125.0: add.call(float(ph[0]), Vector3(0.6, 0.7, 0.4), "Glowing surface", "%s from the centre, %d K" % [size_text(ph[0]), roundi(snappedf(ph[1], 100.0))], amber)
		else: add.call(V_CORE * _t, Vector3(0.6, 0.7, 0.4), "The star's insides", "%s from the centre, lit by cobalt" % size_text(V_CORE * _t), amber)
		if RING_CM / unit < 3.0:
			for q: Array in [[PI * 0.5, "Near side"], [-PI * 0.5, "Far side"]]:
				var p := ring_point(q[0])
				var due := (p.length() - p.z) * SnSurvey.RING_LD
				out.append({"at": p * RING_CM / unit, "text": q[1], "sub": "lit since day %d" % roundi(due) if d > due else "lights up on day %d" % roundi(due)})
	for l: Dictionary in out: l.at = SKY * (l.at as Vector3)
	return out

static func size_text(cm: float) -> String:
	if cm < 1e11: return "%s km" % _group(cm / 1e5)
	if cm < 3e13: return "%.1f million km" % (cm / 1e11) if cm < 1e13 else "%d million km" % roundi(cm / 1e11)
	if cm < 1e17: return "%d AU" % roundi(cm / 1.495979e13)
	return "%.2f light years" % (cm / 9.4607e17)

static func _group(x: float) -> String:
	var n := roundi(x) if x < 1000.0 else roundi(snappedf(x, pow(10.0, floorf(_lg(x)) - 1.0)))
	var s := str(n)
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0: out += ","
		out += s[i]
	return out

## What is happening now, for the console: [heading, words].
static func scene_text(t: float) -> Array:
	var d := t / DAY
	if t < -0.25: return ["The last minutes", "A blue supergiant, 48 times the Sun's size. Its iron core has nothing left to burn. From outside nothing shows."]
	if t < 0.0: return ["Collapse", "In a quarter of a second the iron core, as wide as the Moon, falls in on itself."]
	if t < 0.4: return ["Bounce", "The middle has become a neutron star. The infall bounces off it and a shock starts outward, then stalls. Neutrinos carry off nearly all the energy."]
	if t < 15.0: return ["The burst", "Neutrinos leave straight through the star for some ten seconds. Heated from below, the shock moves again."]
	if t < OUT - 60.0: return ["Inside the star", "The shock climbs through the star for an hour and three quarters. The neutrinos are already gone; nothing can be seen from outside."]
	if t < OUT + 1200.0: return ["Breakout", "The shock reaches the surface and it flashes at hundreds of thousands of degrees, mostly in ultraviolet and X-rays. Nobody was watching."]
	if d < 25.0: return ["Expansion", "The outer layers fly off at up to a tenth of the speed of light. As they spread they cool, from blue to orange."]
	if d < 95.0: return ["Second rise", "Cobalt made in the explosion is decaying inside, and its heat reaches the surface. The star brightens until day 85."]
	if d < 130.0: return ["Thinning", "The gas grows thin enough to see into, and the light drops."]
	if d < 420.0: return ["Cobalt and the ring", "The light now comes from cobalt-56 and halves every 77 days. Far out, a ring of gas shed 20,000 years ago lights up, its near side first."]
	return ["Fading", "The whole ring has been lit and fades. The debris inside it is still spreading."]
