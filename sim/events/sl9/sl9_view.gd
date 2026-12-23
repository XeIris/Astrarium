class_name Sl9View
extends EventView

# Jupiter in the week of the impacts, seen from anywhere: the train of fragments on its way in, a
# fragment's trail and fireball, the plume and its fall, and the scars the planet carries round.
# One scene unit is Jupiter's equatorial radius. The scene's own axes are Jupiter's as they stood
# at the clock's zero (x its longitude 0°, y its north pole), turned onto the orrery's sky.
# docs/physics/sl9.md#the-source-view.

const PLUME := preload("res://shaders/events/sl9_plume.gdshader")
const GLOW := preload("res://shaders/events/sl9_glow.gdshader")
const RIBBON := preload("res://shaders/events/sl9_ribbon.gdshader")
const LIMB := preload("res://shaders/events/sl9_limb.gdshader")
const RE := Sl9Data.RE
## The way the fragments came from, degrees north through east: 14–21° off the ejecta's axis.
const CAME := 163.0
const SUN_LEVEL := 1.9
const KINDS := [["train", "The train", "The fragments on their way in"], ["site", "The impact", "Beside the place where the chosen fragment falls"], ["above", "The scar", "Down onto the site"],
	["why", "Lines of sight", "Why the Earth could not see the impacts and Galileo could"], ["earth", "From the Earth", "Jupiter as the Earth sees it"], ["galileo", "From Galileo", "Jupiter as Galileo sees it"]]

var held := ""
var lines := false
var planet: MeshInstance3D
var mat: ShaderMaterial
var limb: MeshInstance3D
var limb_mat: ShaderMaterial
var plume: MeshInstance3D
var plume_mat: ShaderMaterial
var ball: MeshInstance3D
var trail: MeshInstance3D
var sun: MeshInstance3D
var comae := {}
var dust: MeshInstance3D
var sights: Array = []
var _sky := Basis()
var _x0 := []
var _way := {}               # fragment → {p, up, h}: its fall in the scene's axes
var _theta := 0.0
var _o := Vector3.RIGHT
var _s := Vector3.RIGHT
var _g := Vector3.RIGHT
var _g_t := INF
var _frame := Basis()        # the orbit camera's axes: y is up in the picture
var _t := 0.0
var _near := 0.09
var _auto := true
var _labels: Array = []
var _site := {}
var _key := ""

## How fast "Follow" runs here: real time round an impact, minutes a second between them.
static func pace(t: float) -> float:
	var out := 3600.0
	for k: String in Sl9Data.order():
		var f := Sl9Data.frag(k)
		if float(f.plume) < 0.3: continue
		var a: float = t - float(f.t)
		if a < 0.0: out = minf(out, maxf(-a / 5.0, 1.0))
		elif a < 1300.0: out = minf(out, clampf(0.6 + a * 0.10, 0.6, 30.0))
		else: out = minf(out, 60.0 + (a - 1300.0) * 0.5)
	return out if t < 6.0 * 86400.0 else clampf((t - 6.0 * 86400.0) / 6.0, 3600.0, 2.0 * 86400.0)

func build() -> void:
	caption = "Jupiter and the train at true scale. When, where and how the fragments fell, the plume's flight and the scars follow the published figures; the fragments' dust is drawn larger than it was, the knots in the plume are illustrative, and brightness is compressed. The clouds are Cassini's map of December 2000."
	near_k = 0.004
	var a := JupiterGeom.at(Sl9Data.tdb_of_clock(0.0))
	_x0 = a.ax
	_sky = Basis(EarthFrame.to_scene(_x0[0]).to_v3(), EarthFrame.to_scene(_x0[2]).to_v3(), -EarthFrame.to_scene(_x0[1]).to_v3())
	root.basis = _sky
	mat = GiantVisual._giant_material(3.0, GiantVisual.GIANT_PALETTES.jupiter)
	mat.set_shader_parameter("uTeff", 124.0)
	mat.set_shader_parameter("uScarQ", Sl9Data.FLAT_Q)
	PlanetMaps.load_planet_map("Jupiter", func(e: Dictionary) -> void:
		if int(e.kind) != 3: return
		mat.set_shader_parameter("uMap", e.color)
		mat.set_shader_parameter("uMapOn", 1.0))
	planet = _mesh(_ball(384, 192), mat)
	limb_mat = _material(LIMB)
	limb_mat.render_priority = 3
	limb = _mesh(_ball(192, 96), limb_mat)
	plume_mat = _material(PLUME)
	# Over the star catalogue's points, which draw at 2.
	plume_mat.render_priority = 3
	plume = _mesh(_ball(48, 24), plume_mat)
	plume.visible = false
	ball = _quad(0)
	trail = _quad(3)
	sun = _quad(2)
	dust = _strip(Color(0.95, 0.80, 0.58), true)
	for c: Color in [Color(1.0, 0.70, 0.30), Color(0.45, 0.70, 1.0), Color(1.0, 0.95, 0.80)]: sights.append(_strip(c, false))
	for k: String in Sl9Data.order():
		var f := Sl9Data.frag(k)
		var th := _turn(JupiterGeom.at(Sl9Data.tdb_of_clock(f.t)))
		var b := JupiterGeom.point(deg_to_rad(float(f.lat)), deg_to_rad(-float(f.lon_w)))
		var n := _v(JupiterGeom.normal(b), th)
		var east := Vector3.UP.cross(n).normalized()
		var north := n.cross(east)
		var h := -(north * cos(deg_to_rad(CAME)) + east * sin(deg_to_rad(CAME)))
		_way[k] = {"p": _v(b, th), "up": n, "h": h}
		comae[k] = _quad(1)
		comae[k].material_override.set_shader_parameter("uSeed", float(comae.size()))
	min_radius = 0.02
	max_radius = 400.0
	_look_around(run.clock.t)
	look("train" if run.clock.t < -7200.0 else "site")

static func _ball(seg: int, rings: int) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = seg
	s.rings = rings
	return s

static func _material(sh: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh
	return m

func _mesh(m: Mesh, over: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = over
	root.add_child(mi)
	return mi

func _quad(kind: int) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	var m := _material(GLOW)
	m.set_shader_parameter("uKind", kind)
	m.render_priority = 4
	var mi := _mesh(q, m)
	mi.visible = false
	return mi

func _strip(col: Color, dusty: bool) -> MeshInstance3D:
	var m := _material(RIBBON)
	m.set_shader_parameter("uCol", Vector3(col.r, col.g, col.b))
	m.set_shader_parameter("uDust", 1.0 if dusty else 0.0)
	var mi := _mesh(ImmediateMesh.new(), m)
	mi.custom_aabb = AABB(Vector3.ONE * -500.0, Vector3.ONE * 1000.0)
	return mi

# WHERE THINGS ARE

## Jupiter's own axes (z the pole, longitudes east) turned by `th` into the scene's.
static func _v(b: DVec3, th: float) -> Vector3:
	return Vector3(b.x * cos(th) - b.y * sin(th), b.z, -(b.x * sin(th) + b.y * cos(th)))

func _dir(d: DVec3) -> Vector3:
	return Vector3(d.dot(_x0[0]), d.dot(_x0[2]), -d.dot(_x0[1])).normalized()

func _turn(a: Dictionary) -> float:
	var x: DVec3 = a.ax[0]
	return atan2(x.dot(_x0[1]), x.dot(_x0[0]))

func _look_around(t: float) -> void:
	var a := JupiterGeom.at(Sl9Data.tdb_of_clock(t))
	_theta = _turn(a)
	_o = _dir(a.o)
	_s = _dir(a.s)
	if absf(t - _g_t) > 7200.0:
		_g_t = t
		_g = _dir(Sl9Galileo.place(t).o)

## A fragment's place `dt` seconds before it strikes: a parabola that meets the clouds at 45°.
func on_way(k: String, dt: float) -> Vector3:
	var w: Dictionary = _way[k]
	var r: float = (w.p as Vector3).length()
	var q := 0.5 * r * RE
	var m := 4.0 / 3.0 + dt / sqrt(2.0 * q * q * q / Sl9Data.GM)
	var y := pow(1.5 * m + sqrt(2.25 * m * m + 1.0), 1.0 / 3.0)
	var d := 1.0 / y - y
	return ((w.h as Vector3) * (1.0 - d * d) - (w.p as Vector3) / r * 2.0 * d) * 0.5 * r

## The chosen fragment's place on the clouds now: {p, up, east, north}, scene axes.
func site(k: String, t: float) -> Dictionary:
	var f := Sl9Data.frag(k)
	var b := JupiterGeom.point(deg_to_rad(float(f.lat)), Sl9Scars.longitude(f, t))
	var n: Vector3
	var p: Vector3
	if t > float(f.t):
		n = _v(JupiterGeom.normal(b), _theta)
		p = _v(b, _theta)
	else:
		# Before it falls, the empty place it is falling toward.
		n = _way[k].up
		p = _way[k].p
	var east := Vector3.UP.cross(n).normalized()
	return {"p": p, "up": n, "east": east, "north": n.cross(east)}

## Whether the planet stands between two points. Stretched until it is a sphere; a little is taken off its radius, so
## that a point on the clouds does not hide itself.
static func _hidden(p: Vector3, from: Vector3) -> bool:
	var a := Vector3(from.x, from.y / Sl9Data.FLAT_Q, from.z)
	var to := Vector3(p.x, p.y / Sl9Data.FLAT_Q, p.z)
	var d := (to - a).normalized()
	var b := a.dot(d)
	var c := a.length_squared() - 0.97
	var near := -b - sqrt(maxf(b * b - c, 0.0))
	return b * b - c > 0.0 and near > 0.0 and near < a.distance_to(to)

static func _lit(p: Vector3, s: Vector3) -> float:
	var b := p.dot(s)
	return 1.0 if b > 0.0 else smoothstep(0.97, 1.02, (p - s * b).length())

# THE CAMERA

func _orbit() -> Vector3:
	return _frame * (radius * Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw)))

func _eye() -> Vector3:
	var e := target + _orbit()
	var l := e.length()
	return e if l > 1.004 or l < 1e-6 else e / l * 1.004

func eye() -> Vector3:
	return _sky * _eye()

func basis() -> Basis:
	return _sky * Basis.looking_at(target - _eye(), _frame.y)

func wheel(dy: float) -> void:
	_auto = false
	super(dy)

## Stand somewhere: one of KINDS.
func look(kind: String) -> void:
	held = kind
	lines = kind == "why"
	_aim(true)
	_goal = -1.0

## The camera's target and axes follow what it looks at; `first` also sets where it stands.
func _aim(first := false) -> void:
	var t := run.clock.t
	var k: String = (run as Sl9Run).site_key
	_site = site(k, t)
	match held:
		"site":
			var up: Vector3 = _site.up
			var z := (_s - up * _s.dot(up)).normalized()
			_frame = Basis(up.cross(z), up, z)
			if first:
				_near = 0.09; _auto = true
				yaw = 2.98; pitch = 0.03; fov = 40.0
			# Drawing back as the plume spreads, until the player takes the wheel.
			var f := Sl9Data.frag(k)
			var age := clampf(t - float(f.t), 0.0, 1300.0)
			var want := clampf(Sl9Plume.speed(f.top) * age / RE / 0.34, 0.045, 0.21) if age > 0.0 else 0.09
			_near = want if first else lerpf(_near, want, 0.05)
			if _auto: radius = _near
			var lean := Sl9Plume.axis()
			var h := minf(_near * 0.26, 0.032)
			target = _site.p + up * h + (Vector3(_site.east) * lean.x + Vector3(_site.north) * lean.y) * h * 0.9
		"above":
			var up: Vector3 = _site.up
			_frame = Basis(up.cross(Vector3(_site.north)), up, _site.north)
			target = _site.p
			if first:
				radius = 0.62; yaw = PI; pitch = 1.05; fov = 40.0
		"train":
			_frame = Basis()
			var ahead := _next(t)
			var a := on_way(ahead, maxf(float(Sl9Data.frag(ahead).t) - t, 0.0))
			var b := on_way("W", maxf(float(Sl9Data.frag("W").t) - t, 0.0))
			target = a * 0.85
			if first:
				# From beyond the planet's near side, so that it stands at the head of the line.
				var along := (b - a).normalized()
				_point((_o + _s * 0.5 - along * 0.75).normalized())
				radius = clampf(a.length() * 4.2, 8.0, 60.0); fov = 45.0
		"why":
			_frame = Basis()
			target = (_site.p + (_o + _g + _s) * 0.45) * 0.75
			if first:
				var n := _o.cross(_g).normalized()
				_point((n if n.y < 0.0 else -n) + _o * 0.12)
				radius = 6.4; fov = 40.0
		_:
			_frame = Basis()
			target = Vector3.ZERO
			if first:
				_point(_o if held == "earth" else _g)
				radius = 8.0; fov = 20.0

func _point(d: Vector3) -> void:
	d = d.normalized()
	yaw = atan2(d.x, d.z)
	pitch = asin(clampf(d.y, -1.0, 1.0))

static func _next(t: float) -> String:
	for k: String in Sl9Data.order():
		var f := Sl9Data.frag(k)
		if float(f.t) > t: return k
	return "W"

# PER FRAME

func update(_dt: float, t: float) -> void:
	_t = t
	var k: String = (run as Sl9Run).site_key
	_look_around(t)
	if k != _key and _key != "" and held in ["site", "above"]: _aim(true)
	_key = k
	_aim()
	var e := _eye()
	var px := 2.0 * tan(deg_to_rad(fov) * 0.5) / maxf(float(stage.pipe.render_size.y), 1.0)
	planet.basis = Basis(Vector3.UP, _theta).scaled(Vector3(1.0, Sl9Data.FLAT_Q, 1.0))
	limb.basis = Basis.from_scale(Vector3(1.0, Sl9Data.FLAT_Q, 1.0) * 1.02)
	# Its sphere is 1.02 across, and the shader works on the unit sphere's own points.
	limb_mat.set_shader_parameter("uEye", Vector3(e.x, e.y / Sl9Data.FLAT_Q, e.z) / 1.02)
	limb_mat.set_shader_parameter("uSunward", Vector3(_s.x, _s.y / Sl9Data.FLAT_Q, _s.z).normalized())
	limb_mat.set_shader_parameter("uLevel", SUN_LEVEL * 0.55)
	_light()
	mat.set_shader_parameter("uTime", fmod(t * 0.0002, 3600.0))
	var scars := Sl9Scars.at(t)
	var pack := PackedVector4Array()
	pack.resize(80)
	for i in mini(scars.pack.size() / 4, 80): pack[i] = Vector4(scars.pack[i * 4], scars.pack[i * 4 + 1], scars.pack[i * 4 + 2], scars.pack[i * 4 + 3])
	mat.set_shader_parameter("uScarN", scars.n)
	mat.set_shader_parameter("uScar", pack)
	mat.set_shader_parameter("uScarBelt", scars.belt)
	_labels = []
	_impact(t, e, px)
	_train(t, e, px)
	_sun(e, px)
	_sight(e, px)

func _light() -> void:
	var dirs := PackedVector3Array([_sky * _s, Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT])
	mat.set_shader_parameter("uSunDir", dirs)
	mat.set_shader_parameter("uSunColor", PackedVector3Array([Vector3(1.0, 0.96, 0.90), Vector3.ONE, Vector3.ONE, Vector3.ONE]))
	mat.set_shader_parameter("uSunInt", PackedFloat32Array([SUN_LEVEL, 0.0, 0.0, 0.0]))
	mat.set_shader_parameter("uSunCount", 1)

## The latest impact still doing something: its trail, fireball and plume.
func _impact(t: float, e: Vector3, px: float) -> void:
	var k := ""
	for key: String in Sl9Data.order():
		var g := Sl9Data.frag(key)
		if not g.lost and t > float(g.t) - 8.0 and t < float(g.t) + Sl9Plume.LAST and float(g.flash) > 0.0: k = key
	var flash := Vector4.ZERO
	var flash_col := Vector3.ZERO
	ball.visible = false
	trail.visible = false
	plume.visible = false
	if k != "":
		var f := Sl9Data.frag(k)
		var age: float = t - float(f.t)
		var hot := Sl9Plume.glow(f, age)
		var at := _place(f, t)
		var level := 0.0
		var col := Vector3.ONE
		if not hot.is_empty():
			var bright := exp(-26160.0 / float(hot.temp)) / 0.0108 / 4.0e-7
			level = minf(pow(bright, 0.3), 40.0)
			var c := Stellar.blackbody_color(hot.temp)
			col = Vector3(c.r, c.g, c.b)
		if level > 0.02:
			var p: Vector3
			if age < 0.0:
				p = on_way(k, -age)
				var back := on_way(k, -age + 2.2)
				_stretch(trail, back, p, 14.0 / RE, e)
				trail.material_override.set_shader_parameter("uCol", col * 26.0 * exp(-float(hot.z) / 160.0))
				trail.material_override.set_shader_parameter("uTemp", hot.temp)
				trail.visible = true
			else: p = at.p + at.up * (float(hot.z) + 0.3 * float(hot.d)) / RE
			var half := maxf(float(hot.d) * 0.5 / RE, 1.4 * px * p.distance_to(e))
			# Stood off toward the eye by its own size, or the clouds would cut the glare in two.
			var off := minf(half / 0.06, 0.5 * p.distance_to(e))
			_face(ball, p + (e - p).normalized() * off, half / 0.06 * (1.0 - off / p.distance_to(e)), e)
			var dim := clampf(pow(float(hot.d) * 0.5 / RE / half, 0.7), 0.25, 1.0)
			ball.material_override.set_shader_parameter("uCore", 0.06)
			ball.material_override.set_shader_parameter("uCol", col * level * dim * (exp(-float(hot.z) / 120.0) if age < 0.0 else 1.0))
			ball.material_override.set_shader_parameter("uTemp", hot.temp)
			ball.visible = not _hidden(p, e)
			var b := Basis(Vector3.UP, -_theta) * p
			flash = Vector4(b.x, b.y / Sl9Data.FLAT_Q, b.z, 0.010 + float(hot.d) * 0.4 / RE)
			flash_col = col * level * 0.30 * (exp(-float(hot.z) / 90.0) if age < 0.0 else 1.0)
		if age > 4.0 and float(f.plume) > 0.0: _plume(f, age, at, e, col * level * 0.9, hot)
	mat.set_shader_parameter("uFlash", flash)
	mat.set_shader_parameter("uFlashCol", flash_col)

func _place(f: Dictionary, t: float) -> Dictionary:
	var b := JupiterGeom.point(deg_to_rad(float(f.lat)), Sl9Scars.longitude(f, t))
	var up := _v(JupiterGeom.normal(b), _theta)
	var east := Vector3.UP.cross(up).normalized()
	return {"p": _v(b, _theta), "up": up, "east": east, "north": up.cross(east)}

func _plume(f: Dictionary, age: float, at: Dictionary, e: Vector3, glow: Vector3, hot: Dictionary) -> void:
	var vm := Sl9Plume.speed(f.top)
	var big := vm * age
	var drop := 0.5 * Sl9Data.G_JUP * age * age
	# Site axes are x east, y north, z up: a left-handed set would mirror the cloud.
	var ax := Basis(at.east, at.north, at.up)
	plume.transform = Transform3D(ax.scaled_local(Vector3.ONE * big * 1.02 / RE), at.p - at.up * drop / RE)
	var inv := ax.transposed()
	var rise := vm / Sl9Data.G_JUP
	var a := Sl9Plume.axis()
	plume_mat.set_shader_parameter("uEye", inv * (e - at.p) * RE)
	plume_mat.set_shader_parameter("uBig", big)
	plume_mat.set_shader_parameter("uDrop", drop)
	plume_mat.set_shader_parameter("uTau", minf(JupiterDisc.PLUME_TAU * maxf(float(f.plume), 0.3) * pow(rise / age, 2.0) / (2.0 * big), 0.05))
	plume_mat.set_shader_parameter("uAxis", a.to_v3())
	plume_mat.set_shader_parameter("uCone", cos(deg_to_rad(Sl9Plume.CONE)))
	plume_mat.set_shader_parameter("uSun", inv * _s)
	plume_mat.set_shader_parameter("uCentre", inv * -(at.p as Vector3) * RE)
	plume_mat.set_shader_parameter("uGlow", glow)
	plume_mat.set_shader_parameter("uTemp", hot.get("temp", 250.0))
	plume_mat.set_shader_parameter("uSunLevel", SUN_LEVEL)
	plume_mat.set_shader_parameter("uSeed", float(f.lon_w))
	plume_mat.set_shader_parameter("uFlashUp", float(hot.get("z", 0.0)))
	plume.visible = true

## Turn a quad to the camera; `half` is its half-width.
func _face(q: MeshInstance3D, p: Vector3, half: float, e: Vector3, along := Vector3.ZERO) -> void:
	var z := (e - p).normalized()
	var x := along - z * along.dot(z)
	if x.length() < 1e-4: x = _frame.y.cross(z)
	x = x.normalized()
	q.transform = Transform3D(Basis(x * half, z.cross(x) * half, z * half), p)

func _stretch(q: MeshInstance3D, a: Vector3, b: Vector3, wide: float, e: Vector3) -> void:
	var m := (a + b) * 0.5
	var z := (e - m).normalized()
	var x := (b - a) * 0.5
	var y := z.cross(x).normalized() * wide
	q.transform = Transform3D(Basis(x, y, z), m)

func _train(t: float, e: Vector3, px: float) -> void:
	for k: String in comae:
		var f := Sl9Data.frag(k)
		var q: MeshInstance3D = comae[k]
		var dt: float = float(f.t) - t
		q.visible = dt > 0.0
		if dt <= 0.0: continue
		var p := on_way(k, dt)
		var r := p.length()
		var strong: float = {"1": 1.0, "2a": 0.8, "2b": 0.72, "2c": 0.72, "3": 0.45, "4": 0.32, "0": 0.14}[f["class"]]
		var level := strong * _lit(p, _s) * smoothstep(1.05, 2.2, r)
		var half := maxf(0.75, 46.0 * px * p.distance_to(e))
		_face(q, p, half, e, -_s)
		# The coma's head is off the quad's middle, so that its tail has room.
		q.position += q.basis.x * 0.55
		q.material_override.set_shader_parameter("uCol", Vector3(1.0, 0.86, 0.66) * 2.6 * level)
		q.visible = level > 0.004
		if held == "train":
			if f["class"] != "0" and level > 0.1: _labels.append({"at": p, "text": k, "sub": "%.1f million km" % (r * RE / 1e6) if k == _next(t) and held == "train" else ""})
	var pts := PackedVector3Array()
	var a := PackedFloat32Array()
	var last: float = Sl9Data.frag("W").t
	if t < last - 600.0:
		var first := maxf(0.0, -0.25 * 86400.0 - t) + 1500.0
		for i in 97:
			# The sheet of dust runs on past both ends.
			var dt := lerpf(first, last - t + 0.5 * 86400.0, pow(i / 96.0, 1.4))
			var p := on_way("K", dt)
			pts.append(p)
			a.append(smoothstep(0.0, 0.05, i / 96.0) * (1.0 - smoothstep(0.86, 1.0, i / 96.0)) * _lit(p, _s) * smoothstep(1.2, 4.0, p.length()) * 0.05)
	_draw_strip(dust, pts, a, e, px, 0.34, 9.0)

func _sun(e: Vector3, px: float) -> void:
	var p := e + _s * 300.0
	_face(sun, p, maxf(300.0 * 0.00465 / 5.4, 1.5 * px * 300.0) / 0.03, e)
	sun.material_override.set_shader_parameter("uCore", 0.03)
	sun.material_override.set_shader_parameter("uCol", Vector3(1.0, 0.95, 0.86) * 26.0)
	sun.material_override.set_shader_parameter("uTemp", 5772.0)
	sun.visible = true

func _sight(e: Vector3, px: float) -> void:
	var up: Vector3 = _site.p + _site.up * 0.002
	var k: String = _key
	var f := Sl9Data.frag(k)
	for i in 3: sights[i].visible = lines
	if held in ["site", "above", "why"] and not _hidden(up, e):
		_labels.append({"at": up, "text": "Site " + k if _t > float(f.t) else "%s falls here" % k, "sub": "%.0f° south" % absf(float(f.lat))})
	if not lines: return
	# Toward the Earth, the lowest line that clears the clouds passes this high above the site.
	var lift := JupiterGeom.clear_height(deg_to_rad(float(f.lat)), Sl9Scars.longitude(f, _t), _body(_o)) / RE
	var ends := [[up + _site.up * maxf(lift, 0.0), _o, 1.7, "To the Earth", "the clouds hide the site itself" if lift > 0.0 else "in plain sight"], [up, _g, 1.7, "To Galileo", "a clear view"], [up + _site.up * maxf(JupiterGeom.clear_height(deg_to_rad(float(f.lat)), Sl9Scars.longitude(f, _t), _body(_s)) / RE, 0.0), _s, 1.7, "To the Sun", ""]]
	for i in 3:
		var from: Vector3 = ends[i][0]
		var to: Vector3 = from + (ends[i][1] as Vector3) * float(ends[i][2])
		var pts := PackedVector3Array(); var a := PackedFloat32Array()
		for j in 33:
			pts.append(from.lerp(to, j / 32.0))
			a.append(1.6 * (1.0 - 0.6 * j / 32.0))
		_draw_strip(sights[i], pts, a, e, px, 0.0, 1.8)
		_labels.append({"at": to, "text": ends[i][3], "sub": ends[i][4]})

## A scene direction in the turning planet's own axes.
func _body(d: Vector3) -> DVec3:
	var b := Basis(Vector3.UP, -_theta) * d
	return DVec3.new(b.x, -b.z, b.y)

## Rebuild a strip through `pts`, `wide` across but never under `least` pixels.
func _draw_strip(s: MeshInstance3D, pts: PackedVector3Array, a: PackedFloat32Array, e: Vector3, px: float, wide: float, least: float) -> void:
	var m := s.mesh as ImmediateMesh
	m.clear_surfaces()
	if pts.size() < 2: return
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in pts.size():
		var p := pts[i]
		var along := pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]
		var side := along.cross(e - p).normalized() * maxf(wide, least * px * p.distance_to(e))
		for j in 2:
			m.surface_set_color(Color(1, 1, 1, a[i]))
			m.surface_set_uv(Vector2(i / float(pts.size() - 1), j))
			m.surface_add_vertex(p + side * (j * 2.0 - 1.0))
	m.surface_end()

## The deck adds only the root's place, so these are turned to the sky's axes here.
func labels() -> Array:
	return _labels.map(func(l): return U.merged(l, {"at": _sky * (l.at as Vector3)}))
