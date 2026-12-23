class_name EclSourceView
extends EventView

# Thirteen stars' light passing the Sun, in Sun radii. The Sun, and how far from it each ray passes, are to scale;
# the bending is the weak field's, multiplied so that it can be seen. docs/physics/eclipse1919.md#the-bent-light.

const RAY := preload("res://shaders/events/ecl_ray.gdshader")
const CORONA := preload("res://shaders/events/ecl_corona.gdshader")
const MARK := preload("res://shaders/bodies/pin_marker.gdshader")
const REACH := 60.0
## 4GM/c² in Sun radii.
const FOUR_M := 4.0 * ApparentPlace.SUN_M / 6.957e8
## The Earth's distance on 29 May 1919, Sun radii.
const EARTH := 217.9
## Light covers a Sun radius in 2.32 s; the crests here go this many times quicker.
const HURRY := 20.0

var law := "einstein"
var from := "side"
var times := 3.4                # log₁₀ of the exaggeration
var nearest := {"name": "", "r": 2.0}
var _rays: Array = []           # [{name, b, dir, ray, ghost, dot, true_dot}]
var _dark: MeshInstance3D       # hides the sky's faint stars, a grey haze through so long a lens
var _light := 0.0
var _sun: ShaderMaterial
var _moon := 1.05               # its radius over the Sun's, from Sobral at mid-totality
var _share := 1.0               # eases to the law's

func build() -> void:
	sky = false
	fov = 34.0
	yaw = 1.25
	pitch = 0.16
	radius = 34.0
	min_radius = 6.0
	max_radius = 400.0
	var sun := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	sun.mesh = q
	_sun = _mat(CORONA)
	sun.material_override = _sun
	sun.custom_aabb = AABB(Vector3.ONE * -9.0, Vector3.ONE * 18.0)
	root.add_child(sun)
	_dark = MeshInstance3D.new()
	var shell := SphereMesh.new()
	shell.radius = 900.0
	shell.height = 1800.0
	_dark.mesh = shell
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	ink.albedo_color = Color(0.004, 0.006, 0.012)
	_dark.material_override = ink
	root.add_child(_dark)
	EclPlate.prepare()
	var strip := _ribbon()
	var e := run as Eclipse1919Run
	var jd := e._jd((float(e.contacts.sobral.c2) + float(e.contacts.sobral.c3)) * 0.5)
	var plate := EclPlate.take("sobral", "sobral", jd, 5.0, 1.0, 0.0, e.ecl, {"turn": 0.0, "scale": 0.0, "dx": 0.0, "dy": 0.0}, 1)
	var here: Dictionary = EclData.PLACES.sobral
	var q0 := e.ecl.seen(e.ecl.place(here.lat, here.lon, here.h), EarthFrame.tt_of_civil(jd), SolarEclipse.MOON_CONTACT_M)
	_moon = float(q0.rm) / float(q0.rs)
	var best := 99.0
	for s: Dictionary in plate.stars:
		if int(s.no) == 0: continue
		var p := (Vector2(s.x, s.y) - plate.sun) / plate.rs
		# From the Earth north is up and east is left.
		var row := {"name": s.name, "b": p.length(), "dir": Vector2(-p.x, p.y).normalized()}
		for k in ["ray", "ghost"]:
			var m := MeshInstance3D.new()
			m.mesh = strip
			m.custom_aabb = AABB(Vector3(-20, -20, -REACH), Vector3(40, 40, 2.0 * REACH))
			var mat := _mat(RAY)
			mat.set_shader_parameter("uDir", row.dir)
			mat.set_shader_parameter("uB", row.b)
			mat.set_shader_parameter("uReach", REACH)
			mat.set_shader_parameter("uStraight", 1.0 if k == "ghost" else 0.0)
			mat.set_shader_parameter("uCol", Vector3(0.35, 0.6, 1.0) if k == "ghost" else Vector3(1.0, 0.72, 0.38))
			m.material_override = mat
			root.add_child(m)
			row[k] = m
		for k in ["dot", "true_dot"]:
			var m := MeshInstance3D.new()
			var b := SphereMesh.new()
			b.radius = 0.09
			b.height = 0.18
			b.radial_segments = 16
			b.rings = 8
			m.mesh = b
			var mat := _mat(MARK)
			mat.set_shader_parameter("uColor", RockyVisual.v3((Color(0.7, 1.4, 2.6) if k == "dot" else Color(2.2, 1.2, 0.45)).srgb_to_linear()))
			m.material_override = mat
			root.add_child(m)
			row[k] = m
		_rays.append(row)
		if row.b < best:
			best = row.b
			nearest = {"name": s.name, "r": row.b}
	caption = "Paths of light in the Sun's weak field, computed; the bending is exaggerated by the factor in the panel. Blue: where each star seems to be. Amber: the way its light really came."

static func _mat(s: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = s
	return m

static func _ribbon() -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	# Closer together near the Sun, where the path turns.
	for i in 129:
		var u := i / 128.0 * 2.0 - 1.0
		var x := 0.5 + 0.5 * (0.25 * u + 0.75 * u * u * u)
		for y in 2:
			v.append(Vector3.ZERO)
			uv.append(Vector2(x, y))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, a)
	return m

## The share of Einstein's bending the law chosen gives.
func strength() -> float:
	return {"einstein": 1.0, "newton": 0.5, "none": 0.0}[law]

## How many times the real angle is drawn: less from the Earth, whose distance is its own lever.
func factor() -> float:
	return pow(10.0, times) * (0.06 if from == "earth" else 1.0)

func act(what: String) -> void:
	if what.begins_with("times:"): times = float(what.substr(6))
	elif what in ["einstein", "newton", "none"]: law = what
	elif what in ["side", "earth"]:
		from = what
		yaw = 1.25 if what == "side" else 0.0
		pitch = 0.16 if what == "side" else 0.0
		fov = 34.0 if what == "side" else 4.4
		max_radius = 400.0 if what == "side" else EARTH
		set_distance(34.0 if what == "side" else EARTH)

func drag(dx: float, dy: float) -> void:
	if from == "side": super.drag(dx, dy)

func wheel(dy: float) -> void:
	# From the Earth one can only look closer.
	if from == "earth": fov = clampf(fov * exp(dy * 0.0012), 0.8, 6.0)
	else: super.wheel(dy)

func update(dt: float, _t: float) -> void:
	_light = fmod(_light + dt * HURRY / 2.32, 15.0)
	_share = lerpf(_share, strength(), 1.0 - exp(-dt * 5.0))
	var bend := FOUR_M * _share * factor()
	_dark.visible = from == "earth"
	# From the Earth the Moon stood before the Sun: that is why the stars could be seen.
	_sun.set_shader_parameter("uMoon", _moon if from == "earth" else 0.0)
	_sun.set_shader_parameter("uGain", 3.0 if from == "earth" else 1.0)
	for r: Dictionary in _rays:
		var side: bool = from == "side"
		(r.ray as MeshInstance3D).visible = side
		(r.ghost as MeshInstance3D).visible = side and _share > 0.01
		if side:
			(r.ray.material_override as ShaderMaterial).set_shader_parameter("uBend", bend)
			(r.ray.material_override as ShaderMaterial).set_shader_parameter("uTime", _light)
		var d := Vector3(r.dir.x, r.dir.y, 0.0)
		var b: float = r.b
		var z := -REACH * 0.88 if side else -1.5
		# On the sky the star's true place is nearer the Sun by the bending seen across the Earth's distance.
		var was := b - 0.5 * bend / b * (sqrt(z * z + b * b) - z) if side else b - bend / b * EARTH
		(r.dot as MeshInstance3D).position = d * b + Vector3(0, 0, z)
		(r.true_dot as MeshInstance3D).position = d * was + Vector3(0, 0, z)
		(r.dot as MeshInstance3D).scale = Vector3.ONE * (1.0 if side else 0.5)
		(r.true_dot as MeshInstance3D).scale = Vector3.ONE * (0.75 if side else 0.45)
		r.label = d * b + Vector3(0, 0, z)

func labels() -> Array:
	var out := []
	for r: Dictionary in _rays:
		if not r.has("label") or from == "side" and r.b > 4.2: continue
		# Beside its star, away from the Sun; a close pair's lower one below.
		var away := Vector2(1, -1)
		if from == "earth":
			var here: Vector2 = r.dir * float(r.b)
			away = Vector2(signf(here.x), 1.0 if _rays.any(func(q): return q != r and here.distance_to(q.dir * float(q.b)) < 1.0 and q.dir.y * q.b > here.y) else -1.0)
		out.append({"at": r.label, "side": away, "text": r.name, "sub": "%.2f″ outward" % (EclData.EINSTEIN * strength() / r.b) if strength() > 0.0 else ""})
	return out
