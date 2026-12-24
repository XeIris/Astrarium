class_name SnTankView
extends EventView

# Inside a neutrino detector, or outside it with the front taken away: the modelled tank and
# cavern (assets/sites/sn_sites.glb, or plain walls without it), a phototube at every place of
# the physics' own layout (WaterTank), and each trigger on the tape as light crossing the water
# and the tubes it reaches, slowed some tens of millions of times.

const WATER := preload("res://shaders/events/sn1987a_water.gdshader")
const CONE := preload("res://shaders/events/sn1987a_cone.gdshader")
const FLASH := 1.9              # s on screen for a flash, a second of which is its 90 ns
const NS_PER_S := 62.0

var det := "kii"
var tank: WaterTank
var mats: Array[ShaderMaterial] = []
var tubes: Array[MultiMesh] = []
var front: Array[Node3D] = []       # what goes when the camera stands outside
var cone: MeshInstance3D
var beam: ShaderMaterial
var _custom := PackedColorArray()
var _open := false
var _held := -1
var _drawn_next := false
var _last := -2
var _age := 1e9
var _ev := {}
## The camera faces the trigger being looked at until the player turns it.
var _turned := false
var _face := Vector2.INF

func _mat(col: Color, metal: float, rough: float, grain := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = WATER
	m.set_shader_parameter("albedo", col)
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("grain", grain)
	m.set_shader_parameter("half_size", Vector3(WaterTank.KII_R, WaterTank.KII_H * 0.5, WaterTank.KII_R) if det == "kii" else WaterTank.IMB_BOX * 0.5)
	m.set_shader_parameter("round_tank", det == "kii")
	mats.append(m)
	return m

func build() -> void:
	sky = false
	tank = WaterTank.of(det)
	var stage_name := "kamiokande" if det == "kii" else "imb"
	var model := SiteModels.one(stage_name)
	if model != null:
		root.add_child(model)
		_dress(model)
		for part: String in ["rock_%s_front" % stage_name, "door_%s_front" % stage_name]:
			var n := model.find_child(part, true, false) as Node3D
			if n != null: front.append(n)
	else: _plain_walls()
	_stand_tubes()
	# Beyond the cavern there is rock, not the sky.
	var dark := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 150.0
	ball.height = 300.0
	dark.mesh = ball
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color(0.002, 0.002, 0.003)
	black.cull_mode = BaseMaterial3D.CULL_DISABLED
	dark.material_override = black
	root.add_child(dark)
	beam = ShaderMaterial.new()
	beam.shader = CONE
	cone = MeshInstance3D.new()
	cone.material_override = beam
	cone.custom_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 40))
	root.add_child(cone)
	fov = 72.0
	near_k = 0.004
	min_radius = 0.6
	if det == "kii":
		radius = 6.0
		yaw = 0.35
		pitch = 0.1
		max_radius = 34.0
		caption = "Kamiokande-II, 1000 m underground. The tank's size and its 948 tubes are published; the rows they stand in are estimated; the lamp is for the picture, since the running tank was dark. Each flash is a trigger on the tape, slowed about fifteen million times."
	else:
		radius = 7.6
		yaw = 1.2
		pitch = 0.08
		max_radius = 42.0
		caption = "IMB, in a salt mine 600 m under Lake Erie's shore. The tank's size and its 2048 tubes are published; the grid they stand in is estimated; the lamp is for the picture, since the running tank was dark. Each flash is a trigger on the tape, slowed about fifteen million times."

const LOOK := {"black-sheet": [0.0, 0.75], "tank": [0.15, 0.5], "frame": [0.55, 0.45], "pipe": [0.6, 0.35], "pmt-gold-far": [0.45, 0.10], "pmt-silver": [0.8, 0.25],
	"rock": [0.0, 1.0], "shotcrete": [0.0, 1.0], "salt": [0.05, 0.85], "salt-band": [0.0, 0.95], "concrete": [0.0, 0.95]}

func _dress(n: Node) -> void:
	for c in n.get_children(): _dress(c)
	if not n is MeshInstance3D: return
	var mi := n as MeshInstance3D
	for i in mi.mesh.get_surface_count():
		var src := mi.get_active_material(i)
		var name := src.resource_name if src != null else ""
		var col := (src as BaseMaterial3D).albedo_color if src is BaseMaterial3D else Color(0.5, 0.5, 0.5)
		var look: Array = LOOK.get(name, [0.0, 0.7])
		mi.set_surface_override_material(i, _mat(col, look[0], look[1], 1.0 if name in ["rock", "shotcrete", "salt"] else 0.0))

func _plain_walls() -> void:
	var mi := MeshInstance3D.new()
	if det == "kii":
		var c := CylinderMesh.new()
		c.top_radius = 7.7
		c.bottom_radius = 7.7
		c.height = 14.2
		mi.mesh = c
	else:
		var b := BoxMesh.new()
		b.size = WaterTank.IMB_BOX + Vector3.ONE
		mi.mesh = b
	mi.material_override = _mat(Color(0.05, 0.055, 0.06), 0.0, 0.7)
	root.add_child(mi)
	front.append(mi)

## One MultiMesh for each part of the tube's model.
func _stand_tubes() -> void:
	var name := "pmt20_lod" if det == "kii" else "pmt8_lod"
	var model := SiteModels.one(name)
	var parts := []
	if model != null:
		for c in model.get_children():
			if c is MeshInstance3D: parts.append([(c as MeshInstance3D).mesh, (c as MeshInstance3D).get_active_material(0)])
	else:
		var s := SphereMesh.new()
		s.radius = 0.25 if det == "kii" else 0.1
		s.height = s.radius * 1.5
		s.radial_segments = 14
		s.rings = 7
		parts.append([s, null])
	_custom.resize(tank.count)
	for p: Array in parts:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = p[0]
		mm.instance_count = tank.count
		var src: Material = p[1]
		var mname := src.resource_name if src != null else "pmt-gold-far"
		var look: Array = LOOK.get(mname, [0.0, 0.5])
		var m := _mat((src as BaseMaterial3D).albedo_color if src is BaseMaterial3D else Color(0.72, 0.5, 0.18), look[0], look[1])
		m.set_shader_parameter("tube", true)
		m.set_shader_parameter("glass", mname == "pmt-gold-far" or mname == "wls")
		for i in tank.count:
			var y := tank.facing[i]
			var x := y.cross(Vector3(0, 1, 0) if absf(y.y) < 0.9 else Vector3(0, 0, 1)).normalized()
			mm.set_instance_transform(i, Transform3D(Basis(x, y, x.cross(y)), tank.at[i]))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = m
		root.add_child(mi)
		tubes.append(mm)
	if model != null: model.free()

## True when the camera is out of the water.
func _outside() -> bool:
	return tank.to_wall(eye()) < 0.2

func drag(dx: float, dy: float) -> void:
	super(dx, dy)
	_turned = true
	_hold()

## From outside only the opened side can be seen through.
func _hold() -> void:
	pitch = clampf(pitch, -1.35, 1.35)
	if not _outside(): return
	var mid := 0.0 if det == "kii" else PI * 0.5
	yaw = mid + clampf(angle_difference(mid, yaw), -0.75, 0.75)
	pitch = clampf(pitch, -0.12, 0.62)

func frame_camera(dt: float) -> void:
	super(dt)
	if _face != Vector2.INF and not _turned and not _outside():
		var k := 1.0 - exp(-dt * 3.0)
		yaw = lerp_angle(yaw, _face.x, k)
		pitch = lerpf(pitch, _face.y, k)
	_hold()
	root.position = -eye()
	for m in mats: m.set_shader_parameter("eye", eye())

func update(dt: float, t: float) -> void:
	var out := _outside()
	if out != _open or _custom[0].a == 0.0:
		_open = out
		for n in front: n.visible = not out
		_paint()
	_age += dt
	var tape: NeutrinoTape = run.tapes[det]
	var i := tape.last(t)
	# The trigger being looked at in the console comes round again and again.
	var held: int = run.picked[det] if run.page["kamioka" if det == "kii" else "imb"] == "events" else -1
	if held != _held:
		_held = held
		_turned = false
	if held >= 0: i = held
	else: _face = Vector2.INF
	var due := _age > 3.2 if held >= 0 and i == _last else i != _last and _age > (0.5 if det == "imb" else 0.7)
	# The light is found on one frame and drawn on the next: together they are 3 ms.
	if _drawn_next:
		_drawn_next = false
		_age = 0.0
		_strike()
		if held >= 0:
			# Where most of the light landed.
			var p := Vector3.ZERO
			var idx: PackedInt32Array = _ev.idx
			for k in idx.size(): p += tank.at[idx[k]] * float(_ev.pe[k])
			_face = Vector2(atan2(-p.x, -p.z), clampf(asin(clampf(-p.y / maxf(p.length(), 0.1), -1.0, 1.0)) * 0.8, -0.9, 0.9))
	elif i >= 0 and due and (held >= 0 or tape.t[i] > t - maxf(run.clock.shown, 1.0) * 2.0):
		_last = i
		_ev = tape.place(i)
		_drawn_next = true
	var ns := _age * NS_PER_S
	var f := clampf((FLASH + 0.6 - _age) / 0.6, 0.0, 1.0)
	for m in mats:
		m.set_shader_parameter("ns_now", ns)
		m.set_shader_parameter("fade", f)
	beam.set_shader_parameter("ns_now", ns)
	beam.set_shader_parameter("fade", f)
	cone.visible = f > 0.0 and not _ev.is_empty()

func _paint() -> void:
	for i in tank.count:
		var gone := _open and _in_front(i)
		var c := _custom[i]
		_custom[i] = Color(c.r, c.g, 1.0 if gone else 0.0, 1.0)
		for mm in tubes: mm.set_instance_custom_data(i, _custom[i])

func _in_front(i: int) -> bool:
	if det == "imb": return tank.facing[i].x < -0.5
	return absf(tank.facing[i].y) < 0.5 and tank.at[i].z > 7.2 * sin(deg_to_rad(40.0))

## Hand the event's charges to the tubes and draw the light's way through the water.
func _strike() -> void:
	for i in tank.count: _custom[i] = Color(0.0, 0.0, _custom[i].b, 1.0)
	var idx: PackedInt32Array = _ev.idx
	for k in idx.size(): _custom[idx[k]] = Color(_ev.pe[k], _ev.ns[k], _custom[idx[k]].b, 1.0)
	for i in tank.count:
		for mm in tubes: mm.set_instance_custom_data(i, _custom[i])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x: Vector3 = _ev.x
	var d: Vector3 = _ev.d
	var u := d.cross(Vector3(1, 0, 0) if absf(d.x) < 0.8 else Vector3(0, 0, 1)).normalized()
	var v := d.cross(u)
	var track: float = _ev.track
	# A muon throws a cone from every metre of its way; a positron only one.
	var starts := maxi(int(track / 1.2), 1)
	var n := 72
	for s in starts:
		var from := x + d * (track * (s + 0.5) / starts if track > 0.0 else 0.0)
		var when := from.distance_to(x) / WaterTank.C_M_NS
		for k in n:
			var ends := []
			for a: float in [k / float(n) * TAU, (k + 1) / float(n) * TAU]:
				var w := d * cos(WaterTank.CONE) + (u * cos(a) + v * sin(a)) * sin(WaterTank.CONE)
				ends.append(from + w * tank.to_exit(from, w))
			for p: Vector3 in [from, ends[0], ends[1]]:
				st.set_uv(Vector2(p.distance_to(from), 0.0))
				st.set_uv2(Vector2(when, 0.0))
				st.add_vertex(p)
	cone.mesh = st.commit()
	beam.set_shader_parameter("gain", 1.0 if track <= 0.0 else 0.5)

func labels() -> Array:
	var out := []
	if not _ev.is_empty() and _age < FLASH:
		var i := _last
		var tape: NeutrinoTape = run.tapes[det]
		out.append({"at": _ev.x, "text": "%d tubes" % tape.n[i], "sub": "a muon from the sky" if float(_ev.track) > 0.0 else "%.0f MeV" % tape.e[i], "col": Color(0.6, 0.85, 1.0)})
	return out
