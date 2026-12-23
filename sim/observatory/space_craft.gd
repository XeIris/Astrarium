class_name SpaceCraft
extends RefCounted

# The spacecraft one stands beside at a space site: its model in the flight pass, metres, the
# craft at the origin with the zenith up, in front of the orrery's own Earth, Sun and stars. It
# turns to what the desk is pointed at with its wings to the Sun. The camera goes round it: the
# way one looks is the way past it. SpaceVantage has the orbits.

## Degrees a second the drawn craft turns; Hubble's own rate is a tenth of one.
const TURN := 6.0
## How far back the camera stands, m, and the zoom (°) below which one looks past the craft.
const STAND := {"hubble": 24.0, "fermi": 17.0, "galileo": 13.0}
const PAST := 20.0
## Galileo's spun section turns about three times a minute.
const SPIN := TAU * 3.15 / 60.0

var key := ""
var node: Node3D = null
var pivots := {}
var local: LocalView
## The craft's attitude in the local frame, eased toward what it should be.
var turn := Quaternion.IDENTITY
var _set := false
var _spin := 0.0
var model := false

func _init(view: LocalView, site: String) -> void:
	local = view
	key = site
	node = SiteModels.one(site)
	model = node != null
	if node == null: node = _blocks(site)
	node.name = "SpaceCraft"
	local.root.add_child(node)
	local.place(node, DVec3.new())
	for p: String in ["sa_l", "sa_r", "aperture", "despun", "scan"]:
		var q := SiteModels.pivot(node, site, p)
		if q != null: pivots[p] = q

func dispose() -> void:
	if is_instance_valid(node):
		local.unplace(node)
		node.queue_free()
	node = null

## Where the camera stands for a look along `look` (local, unit), with the craft `left` of the
## picture's middle, as the tangent of the angle.
func eye(look: Vector3, up: Vector3, left := 0.04) -> Vector3:
	var side := look.cross(up).normalized()
	var r: float = STAND[key]
	return -look * r + side * r * left + side.cross(look) * r * 0.10

## A direction to look that shows the lit side of the craft with the Earth's edge behind it.
static func fair_look(sun: Vector3, low_orbit: bool) -> Vector3:
	var flat := Vector3(-sun.x, 0.0, -sun.z)
	flat = flat.normalized() if flat.length() > 0.05 else Vector3(0, 0, 1)
	flat = flat.rotated(Vector3.UP, 0.75)
	return (flat + Vector3(0.0, -0.32 if low_orbit else -0.45, 0.0)).normalized()

## `aim` and `sun`: unit directions in the local frame; `earth` only for Galileo's antenna.
func update(dt: float, aim: Vector3, sun: Vector3, earth: Vector3, fov: float) -> void:
	node.visible = fov > PAST
	var y := aim
	if key == "galileo": y = earth
	elif key == "fermi": y = Vector3(0.0, cos(deg_to_rad(50.0)), sin(deg_to_rad(50.0)))
	var z := sun - y * sun.dot(y)
	z = z.normalized() if z.length() > 0.02 else y.cross(Vector3.RIGHT).normalized()
	var want := Quaternion(Basis(y.cross(z), y, z))
	if not _set:
		turn = want
		_set = true
	else:
		var a := turn.angle_to(want)
		if a > 1e-5: turn = turn.slerp(want, minf(deg_to_rad(TURN) * dt / a, 1.0)).normalized()
	_spin = fposmod(_spin + SPIN * dt, TAU)
	var b := Basis(turn)
	if key == "galileo": b = b * Basis(Vector3.UP, _spin)
	node.basis = b
	var s := b.inverse() * sun
	for p: String in ["sa_l", "sa_r"]:
		if pivots.has(p): (pivots[p] as Node3D).rotation.x = atan2(-s.y, s.z)
	if pivots.has("despun"):
		var t := b.inverse() * aim
		var az := atan2(t.x, t.z)
		(pivots.despun as Node3D).rotation.y = az
		if pivots.has("scan"): (pivots.scan as Node3D).rotation.x = clampf(acos(clampf(t.y, -1.0, 1.0)), 0.0, deg_to_rad(210.0))

## Plain blocks for a craft whose model is not built.
static func _blocks(site: String) -> Node3D:
	var n := Node3D.new()
	var add := func(mesh: Mesh, at: Vector3, c: Color, metal: float) -> void:
		var mi := MeshInstance3D.new()
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.metallic = metal
		m.roughness = 0.45
		mi.mesh = mesh
		mi.material_override = m
		mi.position = at
		n.add_child(mi)
	var tube := func(r: float, h: float) -> CylinderMesh:
		var c := CylinderMesh.new()
		c.top_radius = r; c.bottom_radius = r; c.height = h
		return c
	var box := func(s: Vector3) -> BoxMesh:
		var c := BoxMesh.new()
		c.size = s
		return c
	match site:
		"hubble":
			add.call(tube.call(1.5, 7.0), Vector3(0, 3.0, 0), Color(0.72, 0.74, 0.77), 0.35)
			add.call(tube.call(2.1, 6.1), Vector3(0, -3.5, 0), Color(0.66, 0.68, 0.72), 0.35)
			for x in [-4.2, 4.2]: add.call(box.call(Vector3(2.4, 12.1, 0.05)), Vector3(x, 0, 0), Color(0.05, 0.07, 0.16), 0.1)
		"fermi":
			add.call(box.call(Vector3(1.8, 1.0, 1.8)), Vector3(0, 0.6, 0), Color(0.75, 0.74, 0.7), 0.2)
			add.call(box.call(Vector3(1.6, 1.4, 1.6)), Vector3(0, -0.6, 0), Color(0.62, 0.5, 0.25), 0.4)
			for x in [-5.0, 5.0]: add.call(box.call(Vector3(6.0, 1.6, 0.05)), Vector3(x, -0.6, 0), Color(0.05, 0.07, 0.16), 0.1)
		"galileo":
			var dish := CylinderMesh.new()
			dish.top_radius = 1.6; dish.bottom_radius = 0.3; dish.height = 1.6
			add.call(dish, Vector3(0, 2.6, 0), Color(0.6, 0.52, 0.32), 0.3)
			add.call(tube.call(1.1, 1.2), Vector3(0, 0.6, 0), Color(0.08, 0.08, 0.09), 0.1)
			add.call(tube.call(0.62, 0.9), Vector3(0, -1.4, 0), Color(0.55, 0.42, 0.2), 0.3)
			for x in [-3.2, 3.2]: add.call(box.call(Vector3(5.0, 0.25, 0.25)), Vector3(x, 0.4, 0), Color(0.15, 0.15, 0.16), 0.2)
			add.call(box.call(Vector3(0.18, 0.18, 10.0)), Vector3(0, 0.9, 5.8), Color(0.6, 0.6, 0.6), 0.1)
	return n
