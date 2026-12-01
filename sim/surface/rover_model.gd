class_name RoverModel
extends RefCounted

# High-fidelity Apollo LRV and Mars 2020 Perseverance models to NASA dimensions, backed by
# cached procedural + photo PBR finishes (VehicleTextures). Body frame as Rover's physics has it:
# x left, y up, z forward, origin at the centre of mass. Wheels turn, steer and ride the suspension;
# Perseverance's arm poses from RoverArm; update() moves nothing else.

var group: Node3D
var wheels: Array = []        # [{pivot: Node3D (steer and travel), spin: Node3D}] in Rover.wheels' order
## Perseverance's arm: its joints' nodes, {az, lift, elbow, wrist}; empty for the LRV.
var joints := {}
## Perseverance's suspension and wheels; null for the LRV.
var mobility: Node3D = null

static var _mesh_cache := {}

func _part(mesh: Mesh, mat: Material, at: Vector3, parent: Node3D, basis := Basis()) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = Transform3D(basis, at)
	parent.add_child(mi)
	return mi

static func _box(x: float, y: float, z: float) -> BoxMesh:
	var key := "box_%d_%d_%d" % [roundi(x * 1000.0), roundi(y * 1000.0), roundi(z * 1000.0)]
	if _mesh_cache.has(key): return _mesh_cache[key]
	var box := BoxMesh.new()
	box.size = Vector3(x, y, z)
	_mesh_cache[key] = box
	return box

# Chamfered aerospace housing box: beveled edges catch realistic specular rim highlights instead of
# reading as razor-sharp untextured primitives.
static func _chamfer_box(x: float, y: float, z: float, b := 0.018) -> ArrayMesh:
	var b_eff := minf(b, minf(x, minf(y, z)) * 0.28)
	var key := "cbox_%d_%d_%d_%d" % [roundi(x * 1000.0), roundi(y * 1000.0), roundi(z * 1000.0), roundi(b_eff * 1000.0)]
	if _mesh_cache.has(key): return _mesh_cache[key]
	var hx := x * 0.5; var hy := y * 0.5; var hz := z * 0.5
	var ix := hx - b_eff; var iy := hy - b_eff; var iz := hz - b_eff
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var q := func(a: Vector3, bb: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
		_tri_n(st, a, bb, c, out)
		_tri_n(st, a, c, d, out)
	# Six main flat faces.
	q.call(Vector3(-ix, hy, -iz), Vector3(ix, hy, -iz), Vector3(ix, hy, iz), Vector3(-ix, hy, iz), Vector3.UP)
	q.call(Vector3(-ix, -hy, iz), Vector3(ix, -hy, iz), Vector3(ix, -hy, -iz), Vector3(-ix, -hy, -iz), Vector3.DOWN)
	q.call(Vector3(-ix, -iy, hz), Vector3(ix, -iy, hz), Vector3(ix, iy, hz), Vector3(-ix, iy, hz), Vector3.BACK)
	q.call(Vector3(ix, -iy, -hz), Vector3(-ix, -iy, -hz), Vector3(-ix, iy, -hz), Vector3(ix, iy, -hz), Vector3.FORWARD)
	q.call(Vector3(hx, -iy, iz), Vector3(hx, -iy, -iz), Vector3(hx, iy, -iz), Vector3(hx, iy, iz), Vector3.RIGHT)
	q.call(Vector3(-hx, -iy, -iz), Vector3(-hx, -iy, iz), Vector3(-hx, iy, iz), Vector3(-hx, iy, -iz), Vector3.LEFT)
	# Twelve 45-degree edge chamfers.
	for sy: float in [-1.0, 1.0]:
		var oy := hy * sy; var ey := iy * sy
		q.call(Vector3(-ix, oy, iz), Vector3(ix, oy, iz), Vector3(ix, ey, hz), Vector3(-ix, ey, hz), Vector3(0, sy, 1))
		q.call(Vector3(ix, oy, -iz), Vector3(-ix, oy, -iz), Vector3(-ix, ey, -hz), Vector3(ix, ey, -hz), Vector3(0, sy, -1))
		q.call(Vector3(ix, oy, iz), Vector3(ix, oy, -iz), Vector3(hx, ey, -iz), Vector3(hx, ey, iz), Vector3(1, sy, 0))
		q.call(Vector3(-ix, oy, -iz), Vector3(-ix, oy, iz), Vector3(-hx, ey, iz), Vector3(-hx, ey, -iz), Vector3(-1, sy, 0))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			q.call(Vector3(hx * sx, -iy, iz * sz), Vector3(hx * sx, iy, iz * sz),
				Vector3(ix * sx, iy, hz * sz), Vector3(ix * sx, -iy, hz * sz), Vector3(sx, 0, sz))
			# Eight corner triangles.
			for sy: float in [-1.0, 1.0]:
				_tri_n(st, Vector3(ix * sx, hy * sy, iz * sz),
					Vector3(hx * sx, iy * sy, iz * sz),
					Vector3(ix * sx, iy * sy, hz * sz), Vector3(sx, sy, sz))
	st.generate_normals()
	var m := st.commit()
	_mesh_cache[key] = m
	return m

static func _cyl(r: float, h: float, seg := 18, r_top := -1.0) -> CylinderMesh:
	var rt := r if r_top < 0.0 else r_top
	var key := "cyl_%d_%d_%d_%d" % [roundi(r * 1000.0), roundi(rt * 1000.0), roundi(h * 1000.0), seg]
	if _mesh_cache.has(key): return _mesh_cache[key]
	var c := CylinderMesh.new()
	c.top_radius = rt
	c.bottom_radius = r
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	_mesh_cache[key] = c
	return c

static func _sphere(r: float, seg := 16, rings := 10) -> SphereMesh:
	var key := "sph_%d_%d_%d" % [roundi(r * 1000.0), seg, rings]
	if _mesh_cache.has(key): return _mesh_cache[key]
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = rings
	_mesh_cache[key] = s
	return s

# Smooth parabolic antenna dish mesh opening toward +Y.
static func _parabolic_dish(r: float, depth: float, seg := 32, rings := 8) -> ArrayMesh:
	var key := "dish_%d_%d_%d" % [roundi(r * 1000.0), roundi(depth * 1000.0), seg]
	if _mesh_cache.has(key): return _mesh_cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri in rings:
		var t0 := float(ri) / rings
		var t1 := float(ri + 1) / rings
		var r0 := r * t0; var r1 := r * t1
		var y0 := depth * t0 * t0; var y1 := depth * t1 * t1
		for s in seg:
			var a0 := TAU * s / seg; var a1 := TAU * (s + 1) / seg
			var p00 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var p10 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var p01 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			var p11 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			var out := Vector3(cos((a0 + a1) * 0.5) * 0.3, 1.0, sin((a0 + a1) * 0.5) * 0.3)
			if ri > 0: _tri_n(st, p00, p01, p10, out)
			_tri_n(st, p10, p01, p11, out)
	st.generate_normals()
	var m := st.commit()
	_mesh_cache[key] = m
	return m

# Smooth curved cylindrical-arc wheel fender with rolled side lips (replaces jagged flat planks on LRV).
static func _curved_fender(r: float, width: float, a0: float, a1: float, seg := 18) -> ArrayMesh:
	var key := "fend_%d_%d_%d_%d" % [roundi(r * 1000.0), roundi(width * 1000.0), roundi(a0 * 100.0), roundi(a1 * 100.0)]
	if _mesh_cache.has(key): return _mesh_cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := width * 0.5
	var thick := 0.012
	var lip := 0.032
	for k in seg:
		var ang0 := lerpf(a0, a1, float(k) / seg)
		var ang1 := lerpf(a0, a1, float(k + 1) / seg)
		var n0 := Vector3(0.0, cos(ang0), sin(ang0))
		var n1 := Vector3(0.0, cos(ang1), sin(ang1))
		var nm := (n0 + n1).normalized()
		# Outer & inner curved shell.
		var o0l := n0 * (r + thick) + Vector3(-hw, 0, 0); var o0r := n0 * (r + thick) + Vector3(hw, 0, 0)
		var o1l := n1 * (r + thick) + Vector3(-hw, 0, 0); var o1r := n1 * (r + thick) + Vector3(hw, 0, 0)
		var i0l := n0 * r + Vector3(-hw, 0, 0); var i0r := n0 * r + Vector3(hw, 0, 0)
		var i1l := n1 * r + Vector3(-hw, 0, 0); var i1r := n1 * r + Vector3(hw, 0, 0)
		_tri_n(st, o0l, o1l, o0r, nm); _tri_n(st, o0r, o1l, o1r, nm)
		_tri_n(st, i0l, i0r, i1l, -nm); _tri_n(st, i0r, i1r, i1l, -nm)
		# Down-turned fiberglass side skirt lips.
		for sx: float in [-1.0, 1.0]:
			var x := hw * sx
			var t0 := n0 * (r + thick) + Vector3(x, 0, 0); var t1 := n1 * (r + thick) + Vector3(x, 0, 0)
			var b0 := n0 * (r - lip) + Vector3(x, 0, 0); var b1 := n1 * (r - lip) + Vector3(x, 0, 0)
			_tri_n(st, t0, t1, b0, Vector3(sx, 0, 0)); _tri_n(st, b0, t1, b1, Vector3(sx, 0, 0))
			_tri_n(st, t0, b0, t1, Vector3(-sx, 0, 0)); _tri_n(st, b0, b1, t1, Vector3(-sx, 0, 0))
	st.generate_normals()
	var m := st.commit()
	_mesh_cache[key] = m
	return m

# A tube from a to b, in `parent`'s frame.
func _tube(a: Vector3, b: Vector3, r: float, mat: Material, parent: Node3D, seg := 10) -> void:
	var d := b - a
	var length := d.length()
	if length < 1e-4: return
	var y := d / length
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	_part(_cyl(r, length, seg), mat, (a + b) * 0.5, parent, Basis(x, y, z))

## The model for a Rover's spec: the LRV's or Perseverance's.
## `stowed`: Perseverance as it came down, its mast folded along the deck.
static func build(spec: Dictionary = Rover.LRV, stowed := false) -> RoverModel:
	var m := RoverModel.new()
	if str(spec.name) == "Perseverance": m._build_perseverance(stowed)
	else: m._build_lrv()
	return m

# APOLLO LUNAR ROVING VEHICLE (LRV): 3.1 m hinged 2219 aluminum tubular chassis, dual gold-foil
# silver-zinc batteries with silver thermal radiator lids, textured Control & Display console,
# woven-webbing tubular seats, parabolic wire-mesh high-gain umbrella antenna, gold-wrapped RCA
# TV camera, smooth curved fiberglass wheel fenders, and woven wire-mesh wheels with flush
# herringbone titanium chevron treads.
func _build_lrv() -> void:
	group = Node3D.new()
	group.name = "LRV"
	var alu := VehicleTextures.get_mat("brushed_alu")
	var white := VehicleTextures.get_mat("aero_white")
	var grey := VehicleTextures.get_mat("aero_grey")
	var mesh_tyre := VehicleTextures.get_mat("lrv_wire_tyre")
	var ti := VehicleTextures.get_mat("brushed_ti")
	var seat_m := VehicleTextures.get_mat("seat_webbing")
	var gold := VehicleTextures.get_mat("kapton_gold")
	var dark := VehicleTextures.get_mat("dark_anodized")
	var dish_m := VehicleTextures.get_mat("dish_mesh")
	var glass := VehicleTextures.get_mat("optics_glass")
	var console_m := VehicleTextures.get_mat("console_face")
	var lrv := Rover.LRV
	var deck_y := float(lrv.clearance) - float(lrv.com_height) + 0.05

	# ---- Hinged 3-section 2219 aluminum chassis & ribbed floor pans.
	for z in [-1.0, 0.0, 1.0]:
		_part(_chamfer_box(1.14, 0.055, 0.98, 0.012), grey, Vector3(0.0, deck_y, z * 1.02), group)
	# Floor grip ribs & astronaut boot toe-holds in the crew bay.
	for k in 5:
		_part(_box(1.06, 0.012, 0.03), alu, Vector3(0.0, deck_y + 0.032, -0.35 + k * 0.19), group)
	for side in [-1.0, 1.0]:
		_tube(Vector3(side * 0.60, deck_y, -1.55), Vector3(side * 0.60, deck_y, 1.55), 0.028, alu, group, 12)
		_tube(Vector3(side * 0.60, deck_y + 0.14, -0.48), Vector3(side * 0.60, deck_y + 0.14, 0.56), 0.018, alu, group)
		# Folding chassis hinge brackets.
		for hz in [-0.52, 0.52]:
			_part(_chamfer_box(0.09, 0.09, 0.11, 0.01), alu, Vector3(side * 0.60, deck_y, hz), group)
	for z in [-1.55, -0.52, 0.52, 1.55]:
		_tube(Vector3(-0.60, deck_y, z), Vector3(0.60, deck_y, z), 0.024, alu, group, 12)

	# ---- Forward power & avionics bay: twin gold-wrapped 36V silver-zinc batteries + silver radiator lids + LCRU.
	for side in [-1.0, 1.0]:
		_part(_chamfer_box(0.46, 0.24, 0.52, 0.018), gold, Vector3(side * 0.27, deck_y + 0.15, 1.18), group)
		# Thermal radiator mirror dust cover on top of each battery box.
		_part(_chamfer_box(0.42, 0.028, 0.46, 0.008), white, Vector3(side * 0.27, deck_y + 0.28, 1.18), group)
		# Cooling louvers.
		for k in 4:
			_part(_box(0.36, 0.012, 0.025), alu, Vector3(side * 0.27, deck_y + 0.296, 1.04 + k * 0.09), group)
	# Lunar Communications Relay Unit (LCRU) & gyro unit forward of the console.
	_part(_chamfer_box(0.56, 0.18, 0.28, 0.015), gold, Vector3(0.0, deck_y + 0.12, 0.78), group)
	_part(_chamfer_box(0.28, 0.12, 0.22, 0.012), alu, Vector3(-0.34, deck_y + 0.10, 0.78), group)

	# ---- Control & Display Console on tubular pedestal + textured instrument faceplate + T-hand controller.
	_tube(Vector3(0.0, deck_y + 0.04, 0.58), Vector3(0.0, deck_y + 0.52, 0.62), 0.022, alu, group, 12)
	var console_basis := Basis(Vector3.RIGHT, -0.52)
	var console_center := Vector3(0.0, deck_y + 0.64, 0.62)
	_part(_chamfer_box(0.42, 0.34, 0.11, 0.014), dark, console_center, group, console_basis)
	# Sunshade brow over the gauges.
	_part(_box(0.42, 0.015, 0.12), dark, console_center + console_basis * Vector3(0.0, 0.175, -0.055), group, console_basis)
	# Textured instrument faceplate seated flush outside the rotated front face (-Z local).
	var face := QuadMesh.new()
	face.size = Vector2(0.37, 0.29)
	_part(face, console_m, console_center + console_basis * Vector3(0.0, 0.0, -0.056), group, console_basis * Basis(Vector3.UP, PI))
	# Center armrest & T-shaped drive/steering hand controller.
	_part(_chamfer_box(0.14, 0.30, 0.34, 0.014), grey, Vector3(0.0, deck_y + 0.18, 0.12), group)
	_tube(Vector3(0.0, deck_y + 0.33, 0.18), Vector3(0.0, deck_y + 0.45, 0.22), 0.014, alu, group)
	_part(_chamfer_box(0.14, 0.036, 0.042, 0.008), dark, Vector3(0.0, deck_y + 0.46, 0.22), group)

	# ---- Two contoured astronaut seats: tubular aluminum frames, woven nylon webbing, armrests & side braces.
	for side in [-1.0, 1.0]:
		var sx: float = side * 0.34
		_part(_chamfer_box(0.46, 0.045, 0.44, 0.012), seat_m, Vector3(sx, deck_y + 0.30, -0.06), group)
		_part(_chamfer_box(0.46, 0.52, 0.045, 0.012), seat_m, Vector3(sx, deck_y + 0.56, -0.31), group, Basis(Vector3.RIGHT, 0.22))
		# Outer tubular armrest.
		_tube(Vector3(sx + side * 0.23, deck_y + 0.44, 0.12), Vector3(sx + side * 0.23, deck_y + 0.44, -0.26), 0.016, alu, group)
		_tube(Vector3(sx + side * 0.23, deck_y + 0.30, 0.12), Vector3(sx + side * 0.23, deck_y + 0.44, 0.12), 0.014, alu, group)
		for x in [sx - 0.22, sx + 0.22]:
			_tube(Vector3(x, deck_y + 0.02, 0.15), Vector3(x, deck_y + 0.30, 0.15), 0.016, alu, group)
			_tube(Vector3(x, deck_y + 0.02, -0.26), Vector3(x, deck_y + 0.82, -0.37), 0.016, alu, group)
			_tube(Vector3(x, deck_y + 0.30, 0.15), Vector3(x, deck_y + 0.30, -0.26), 0.014, alu, group)
		# Crossbar behind seat backrest.
		_tube(Vector3(sx - 0.22, deck_y + 0.78, -0.36), Vector3(sx + 0.22, deck_y + 0.78, -0.36), 0.015, alu, group)

	# ---- Parabolic High-Gain Umbrella Mesh Antenna (forward right) with ribs, tripod feed horn & gimbal.
	var mast_top := Vector3(-0.44, deck_y + 1.06, 1.06)
	_tube(Vector3(-0.44, deck_y + 0.26, 1.06), mast_top, 0.020, alu, group, 12)
	_part(_chamfer_box(0.09, 0.09, 0.10, 0.012), dark, mast_top, group)
	var dish_node := Node3D.new()
	dish_node.position = mast_top + Vector3(0.0, 0.08, 0.04)
	dish_node.basis = Basis(Vector3.RIGHT, -0.38)
	group.add_child(dish_node)
	_part(_parabolic_dish(0.48, 0.17, 32, 8), dish_m, Vector3.ZERO, dish_node)
	_part(_cyl(0.05, 0.06, 14), alu, Vector3(0.0, 0.02, 0.0), dish_node)
	# Central dipole feed horn & 3 support struts + 8 radial umbrella ribs.
	_tube(Vector3(0.0, 0.02, 0.0), Vector3(0.0, 0.34, 0.0), 0.011, alu, dish_node)
	_part(_cyl(0.028, 0.05, 12), gold, Vector3(0.0, 0.34, 0.0), dish_node)
	for k in 8:
		var a := TAU * k / 8.0
		_tube(Vector3(0.0, 0.01, 0.0), Vector3(cos(a) * 0.47, 0.165, sin(a) * 0.47), 0.006, alu, dish_node, 6)

	# ---- Ground-commanded RCA Color TV Camera (forward left): gold Kapton wrap, zoom lens, sunshade & gimbal.
	_tube(Vector3(0.45, deck_y + 0.26, 1.34), Vector3(0.45, deck_y + 0.64, 1.34), 0.018, alu, group, 10)
	_part(_cyl(0.045, 0.08, 12), dark, Vector3(0.45, deck_y + 0.65, 1.34), group)
	_part(_chamfer_box(0.15, 0.13, 0.25, 0.014), gold, Vector3(0.45, deck_y + 0.73, 1.37), group)
	_part(_cyl(0.042, 0.08, 16), dark, Vector3(0.45, deck_y + 0.73, 1.52), group, Basis(Vector3.RIGHT, PI * 0.5))
	_part(_cyl(0.032, 0.015, 16), glass, Vector3(0.45, deck_y + 0.73, 1.56), group, Basis(Vector3.RIGHT, PI * 0.5))
	# Low-gain helical antenna on tall boom.
	_tube(Vector3(0.54, deck_y + 0.22, 0.98), Vector3(0.54, deck_y + 1.12, 0.98), 0.016, white, group, 10)
	_part(_cyl(0.075, 0.018, 14), alu, Vector3(0.54, deck_y + 0.96, 0.98), group)

	# ---- Aft Lunar Scientific Payload (LSP) tool rack: tubular frame, sample bags, tongs, core tubes.
	_part(_chamfer_box(0.84, 0.46, 0.36, 0.018), grey, Vector3(0.0, deck_y + 0.26, -1.28), group)
	_part(_chamfer_box(0.42, 0.36, 0.14, 0.014), white, Vector3(-0.20, deck_y + 0.30, -1.48), group)
	_part(_chamfer_box(0.32, 0.32, 0.14, 0.014), gold, Vector3(0.24, deck_y + 0.28, -1.48), group)
	for k in 3:
		_tube(Vector3(-0.36 + k * 0.12, deck_y + 0.10, -1.42), Vector3(-0.36 + k * 0.12, deck_y + 0.74, -1.52), 0.014, alu, group)

	# ---- Four woven wire-mesh wheels with flush herringbone titanium chevrons, curved fenders & double wishbones.
	var r := float(lrv.wheel_r)
	var wb := float(lrv.wheel_b)
	var wheel_mesh := _lrv_wheel_mesh(r, wb)
	var chev_mesh := _lrv_chevron_mesh(r, wb)
	var fender_mesh := _curved_fender(r + 0.055, wb + 0.07, -1.12, 1.12, 18)
	var probe := Rover.new(Rover.PlaneGround.new(), 1.62)
	for i in probe.wheels.size():
		var wh: Rover.Wheel = probe.wheels[i]
		var pivot := Node3D.new()
		pivot.position = wh.mount
		group.add_child(pivot)
		var spin := Node3D.new()
		pivot.add_child(spin)
		var out: float = signf(wh.mount.x)
		# Woven wire-mesh tyre shell + flush curved V-shaped titanium chevron treads.
		_part(wheel_mesh, mesh_tyre, Vector3.ZERO, spin)
		_part(chev_mesh, ti, Vector3.ZERO, spin)
		# Spun-aluminum hub drum, bolted lug ring & inboard traction motor housing wrapped in gold foil.
		var axle := Basis(Vector3.FORWARD, PI * 0.5)
		_part(_cyl(r * 0.62, wb * 0.65, 24), alu, Vector3.ZERO, spin, axle)
		_part(_cyl(r * 0.42, wb + 0.03, 20), dark, Vector3(out * 0.01, 0.0, 0.0), spin, axle)
		_part(_cyl(r * 0.18, wb + 0.05, 16), alu, Vector3(out * 0.02, 0.0, 0.0), spin, axle)
		_part(_cyl(0.095, 0.16, 14), gold, Vector3(-out * (wb * 0.5 + 0.08), 0.0, 0.0), pivot, axle)
		# Smooth curved fiberglass/painted wheel fender with mounting brackets.
		_part(fender_mesh, white, Vector3.ZERO, pivot)
		_tube(Vector3(-out * 0.12, 0.08, 0.0), Vector3(0.0, r + 0.055, 0.0), 0.014, alu, pivot)
		# Upper & lower double-wishbone A-arms + torsion bar housing.
		var rail := Vector3(out * 0.60, deck_y, wh.mount.z)
		_tube(rail + Vector3(0, 0.0, 0.20), wh.mount + Vector3(-out * 0.12, -0.04, 0.0), 0.018, alu, group)
		_tube(rail + Vector3(0, 0.0, -0.20), wh.mount + Vector3(-out * 0.12, -0.04, 0.0), 0.018, alu, group)
		_tube(rail + Vector3(0, 0.11, 0.16), wh.mount + Vector3(-out * 0.12, 0.12, 0.0), 0.015, alu, group)
		_tube(rail + Vector3(0, 0.11, -0.16), wh.mount + Vector3(-out * 0.12, 0.12, 0.0), 0.015, alu, group)
		_tube(rail + Vector3(0, 0.04, 0.0), wh.mount + Vector3(-out * 0.16, 0.05, 0.0), 0.022, gold, group)
		wheels.append({"pivot": pivot, "spin": spin, "mount": wh.mount})

# Smooth cylindrical woven wire-mesh tyre mesh (open inner hub rim, smooth curved tyre crown).
static func _lrv_wheel_mesh(r: float, wb: float) -> ArrayMesh:
	var key := "lrv_tyre_%d_%d" % [roundi(r * 1000.0), roundi(wb * 1000.0)]
	if _mesh_cache.has(key): return _mesh_cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 40
	var hw := wb * 0.5
	var profile := [
		Vector2(-hw, r * 0.62), Vector2(-hw, r * 0.94), Vector2(-hw * 0.84, r),
		Vector2(hw * 0.84, r), Vector2(hw, r * 0.94), Vector2(hw, r * 0.62),
	]
	for p_i in profile.size() - 1:
		var a: Vector2 = profile[p_i]; var b: Vector2 = profile[p_i + 1]
		for k in seg:
			var ang0 := TAU * k / seg; var ang1 := TAU * (k + 1) / seg
			var d0 := Vector3(0.0, cos(ang0), sin(ang0)); var d1 := Vector3(0.0, cos(ang1), sin(ang1))
			var p00 := Vector3(a.x, d0.y * a.y, d0.z * a.y); var p01 := Vector3(b.x, d0.y * b.y, d0.z * b.y)
			var p10 := Vector3(a.x, d1.y * a.y, d1.z * a.y); var p11 := Vector3(b.x, d1.y * b.y, d1.z * b.y)
			var out := (d0 + d1).normalized()
			if absf(b.x - a.x) < 1e-4: out = Vector3(signf(a.x), 0.0, 0.0)
			_tri_n(st, p00, p10, p01, out)
			_tri_n(st, p01, p10, p11, out)
	st.generate_normals()
	var m := st.commit()
	_mesh_cache[key] = m
	return m

# 24 flush-mounted V-shaped herringbone titanium chevron treads conforming cleanly to the tyre curvature
# (fixes the spiky outward-protruding rectangular teeth of the primitive build!).
static func _lrv_chevron_mesh(r: float, wb: float) -> ArrayMesh:
	var key := "lrv_chev_%d_%d" % [roundi(r * 1000.0), roundi(wb * 1000.0)]
	if _mesh_cache.has(key): return _mesh_cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := wb * 0.42
	for k in 24:
		var a_mid := TAU * k / 24.0
		var sweep := 0.14
		# Each chevron is two flush V-halves hugging the exact cylinder radius r.
		for half: float in [-1.0, 1.0]:
			var x0 := 0.0; var x1 := half * hw
			var a0 := a_mid + sweep * 0.5
			var a1 := a_mid - sweep * 0.5
			var p0 := Vector3(x0, cos(a0) * r, sin(a0) * r)
			var p1 := Vector3(x1, cos(a1) * r, sin(a1) * r)
			_ridge(st, p0, p1, 0.008, 0.022)
	st.generate_normals()
	var m := st.commit()
	_mesh_cache[key] = m
	return m

## Pose the wheels from the physics, and the arm from its joints; the group's own transform is the caller's.
func update(rover: Rover, arm: RoverArm = null) -> void:
	if arm != null and not joints.is_empty():
		(joints.az as Node3D).basis = Basis(Vector3.UP, float(arm.joints.az))
		(joints.lift as Node3D).basis = Basis(Vector3.RIGHT, -float(arm.joints.lift))
		(joints.elbow as Node3D).basis = Basis(Vector3.RIGHT, float(arm.joints.elbow))
		(joints.wrist as Node3D).basis = Basis(Vector3.RIGHT, float(arm.joints.wrist))
	for i in wheels.size():
		var w: Dictionary = wheels[i]
		var wh: Rover.Wheel = rover.wheels[i]
		var pivot: Node3D = w.pivot
		pivot.position = (w.mount as Vector3) + Vector3(0.0, wh.compression, 0.0)
		pivot.basis = Basis(Vector3.UP, wh.steer)
		(w.spin as Node3D).basis = Basis(Vector3.RIGHT, wh.angle)

## Fold Perseverance's mobility up beside her body and in, by `k` (1 as packed over the heat shield, 0 deployed).
const STOW_UP := 0.24
const STOW_IN := 0.88
func stow(k: float) -> void:
	if mobility == null: return
	mobility.position.y = STOW_UP * k
	mobility.scale.x = lerpf(1.0, STOW_IN, k)

## The group's transform in the site's frame (x west, y up, z north).
static func site_transform(rover: Rover) -> Transform3D:
	return Transform3D(Basis(rover.q.to_quaternion()), rover.pos.to_v3())

# MARS 2020 PERSEVERANCE: chamfered riveted Warm Electronics Box dusted with Martian ochre,
# gold Kapton harnesses, detailed Remote Sensing Mast (SuperCam telescope, stereo Mastcam-Z zoom
# lenses, Navcams, MEDA wind boom), hexagonal HGA with feed horn, Mastcam-Z color calibration
# sundial, finned MMRTG with coolant tubes inside heat-rejection frame, brushed titanium
# rocker-bogie with knuckle joints & gold motor wraps, 48-tread wheels, and 5-DOF science arm.
func _build_perseverance(stowed := false) -> void:
	group = Node3D.new()
	group.name = "Perseverance"
	var spec := Rover.PERSEVERANCE
	var white := VehicleTextures.get_mat("aero_white_mars")
	var grey := VehicleTextures.get_mat("aero_grey")
	var alu := VehicleTextures.get_mat("brushed_alu")
	var wheel_m := VehicleTextures.get_mat("mars_wheel_alu")
	var ti := VehicleTextures.get_mat("brushed_ti")
	var dark := VehicleTextures.get_mat("dark_anodized")
	var gold := VehicleTextures.get_mat("kapton_gold")
	var copper := VehicleTextures.get_mat("kapton_copper")
	var glass := VehicleTextures.get_mat("optics_glass")
	var cal_m := VehicleTextures.get_mat("cal_target")
	var base_y := float(spec.clearance) - float(spec.com_height)
	var top_y := base_y + 0.50

	# ---- Chamfered Warm Electronics Box (WEB), stepped top deck & louvered side radiators.
	_part(_chamfer_box(1.36, 0.50, 1.96, 0.045), white, Vector3(0.0, base_y + 0.25, 0.02), group)
	_part(_chamfer_box(1.46, 0.042, 2.04, 0.015), grey, Vector3(0.0, top_y, 0.02), group)
	# Underbelly gold thermal blanket & Ingenuity deployment fairing plate.
	_part(_chamfer_box(1.18, 0.06, 1.72, 0.018), gold, Vector3(0.0, base_y - 0.01, 0.02), group)
	for side in [-1.0, 1.0]:
		# Bolted side avionics panels, gold thermal seam strips & radiator louver ribs.
		_part(_chamfer_box(0.035, 0.42, 1.82, 0.01), grey, Vector3(side * 0.685, base_y + 0.27, 0.02), group)
		_part(_chamfer_box(0.045, 0.14, 0.72, 0.008), gold, Vector3(side * 0.69, base_y + 0.15, -0.35), group)
		for k in 5:
			_part(_box(0.05, 0.022, 0.66), alu, Vector3(side * 0.692, base_y + 0.28 + k * 0.045, 0.36), group)
		# Deck edge handrails / harness tie-downs.
		_tube(Vector3(side * 0.70, top_y + 0.04, 0.96), Vector3(side * 0.70, top_y + 0.04, -0.92), 0.014, alu, group)

	# ---- Dense top deck avionics, cable looms, MOXIE/RIMFAX housings & Mastcam-Z color calibration target.
	var deck_items := [
		[Vector3(-0.32, 0.075, 0.54), Vector3(0.42, 0.15, 0.34), white],
		[Vector3(0.36, 0.055, 0.42), Vector3(0.32, 0.11, 0.48), gold],
		[Vector3(0.04, 0.085, -0.05), Vector3(0.56, 0.17, 0.44), grey],
		[Vector3(-0.38, 0.05, -0.40), Vector3(0.36, 0.10, 0.32), white],
		[Vector3(0.38, 0.105, -0.44), Vector3(0.28, 0.21, 0.28), white],
		[Vector3(0.0, 0.035, 0.86), Vector3(0.92, 0.07, 0.20), copper],
		[Vector3(-0.12, 0.05, 0.40), Vector3(0.20, 0.10, 0.22), dark],
	]
	for it: Array in deck_items:
		_part(_chamfer_box(it[1].x, it[1].y, it[1].z, 0.016), it[2], Vector3(it[0].x, top_y + it[1].y * 0.5, it[0].z), group)
	# Gold & copper wrapped deck cable harnesses.
	_tube(Vector3(-0.62, top_y + 0.04, 0.84), Vector3(-0.62, top_y + 0.04, -0.84), 0.020, copper, group)
	_tube(Vector3(0.62, top_y + 0.04, 0.78), Vector3(0.0, top_y + 0.04, 0.78), 0.017, gold, group)
	_tube(Vector3(-0.32, top_y + 0.16, 0.54), Vector3(0.04, top_y + 0.16, 0.14), 0.015, gold, group)
	# Mastcam-Z color calibration target (sundial) on aft starboard deck.
	_tube(Vector3(-0.56, top_y + 0.02, -0.68), Vector3(-0.56, top_y + 0.14, -0.68), 0.016, alu, group)
	_part(_chamfer_box(0.14, 0.022, 0.14, 0.005), alu, Vector3(-0.56, top_y + 0.15, -0.68), group)
	var cal_q := QuadMesh.new()
	cal_q.size = Vector2(0.11, 0.11)
	_part(cal_q, cal_m, Vector3(-0.56, top_y + 0.163, -0.68), group, Basis(Vector3.RIGHT, -PI * 0.5))
	_tube(Vector3(-0.56, top_y + 0.16, -0.68), Vector3(-0.56, top_y + 0.23, -0.68), 0.005, dark, group)

	# ---- Front face: sculpted Coring-Bit Carousel with recessed bit sockets, Adaptive Caching Assembly & stereo Hazcams.
	_part(_cyl(0.30, 0.11, 28), white, Vector3(0.18, base_y + 0.24, 1.04), group, Basis(Vector3.RIGHT, PI * 0.5))
	_part(_cyl(0.24, 0.125, 24), grey, Vector3(0.18, base_y + 0.24, 1.05), group, Basis(Vector3.RIGHT, PI * 0.5))
	_part(_cyl(0.09, 0.14, 16), dark, Vector3(0.18, base_y + 0.24, 1.07), group, Basis(Vector3.RIGHT, PI * 0.5))
	for k in 8:
		var a := TAU * k / 8.0
		_part(_cyl(0.026, 0.04, 10), alu, Vector3(0.18 + cos(a) * 0.17, base_y + 0.24 + sin(a) * 0.17, 1.11), group, Basis(Vector3.RIGHT, PI * 0.5))
	# Twin stereo Hazcam pods with recessed coated optics.
	for x in [-0.46, -0.30, 0.30, 0.46]:
		_part(_chamfer_box(0.075, 0.065, 0.07, 0.01), dark, Vector3(x, base_y + 0.055, 1.03), group)
		_part(_cyl(0.018, 0.02, 12), glass, Vector3(x, base_y + 0.055, 1.07), group, Basis(Vector3.RIGHT, PI * 0.5))

	# ---- MMRTG at the back: finned dark isotope generator with gold coolant loop & twin canted white heat-rejection panels.
	var rtg := Node3D.new()
	rtg.position = Vector3(0.0, base_y + 0.32, -1.22)
	rtg.basis = Basis(Vector3.RIGHT, -0.5)
	group.add_child(rtg)
	_part(_cyl(0.22, 0.68, 24), dark, Vector3.ZERO, rtg)
	_part(_cyl(0.24, 0.06, 24), alu, Vector3(0.0, 0.34, 0.0), rtg)
	_part(_cyl(0.24, 0.06, 24), alu, Vector3(0.0, -0.34, 0.0), rtg)
	for k in 8:
		var a := TAU * k / 8.0
		_part(_chamfer_box(0.028, 0.62, 0.13, 0.006), dark, Vector3(cos(a) * 0.27, 0.0, sin(a) * 0.27), rtg, Basis(Vector3.UP, -a))
	# Gold thermal loop manifold tubing around the MMRTG.
	for side in [-1.0, 1.0]:
		_tube(Vector3(side * 0.34, base_y + 0.24, -0.96), Vector3(side * 0.46, base_y + 0.28, -1.34), 0.018, gold, group)
		_part(_chamfer_box(0.04, 0.48, 0.74, 0.012), white, Vector3(side * 0.52, base_y + 0.30, -1.22), group, Basis(Vector3.RIGHT, -0.2))
		_part(_chamfer_box(0.025, 0.38, 0.60, 0.008), grey, Vector3(side * 0.495, base_y + 0.30, -1.22), group, Basis(Vector3.RIGHT, -0.2))
	_tube(Vector3(0.52, base_y + 0.06, -1.56), Vector3(-0.52, base_y + 0.06, -1.56), 0.022, white, group, 12)

	# ---- High-Gain Hexagonal Antenna (with feed horn, tripod struts & gimbal) + UHF & X-band antennas.
	_tube(Vector3(0.48, top_y, -0.32), Vector3(0.48, top_y + 0.30, -0.32), 0.032, alu, group, 12)
	_part(_chamfer_box(0.11, 0.10, 0.11, 0.012), dark, Vector3(0.48, top_y + 0.30, -0.32), group)
	var hga := Node3D.new()
	hga.position = Vector3(0.48, top_y + 0.36, -0.32)
	hga.basis = Basis(Vector3.RIGHT, 0.50)
	group.add_child(hga)
	_part(_cyl(0.31, 0.038, 6), white, Vector3.ZERO, hga)
	_part(_cyl(0.28, 0.044, 6), alu, Vector3(0.0, 0.004, 0.0), hga)
	_part(_cyl(0.045, 0.11, 14), gold, Vector3(0.0, 0.08, 0.0), hga)
	# UHF mast & X-band low-gain horn.
	_part(_cyl(0.055, 0.28, 14), white, Vector3(0.20, top_y + 0.14, -0.60), group)
	_part(_cyl(0.07, 0.04, 14), gold, Vector3(0.20, top_y + 0.29, -0.60), group)
	_tube(Vector3(-0.52, top_y + 0.02, -0.82), Vector3(-0.52, top_y + 0.58, -0.82), 0.012, alu, group)

	# ---- Sculpted Remote Sensing Mast (RSM), MEDA wind sensor boom & detailed Camera Head.
	var mast := Node3D.new()
	mast.position = Vector3(-0.45, top_y, 0.72)
	group.add_child(mast)
	var mast_h := 2.2 - float(spec.com_height) - top_y - 0.1
	if stowed: mast.basis = Basis(Vector3.RIGHT, -PI * 0.5)
	_part(_cyl(0.085, 0.13, 18), grey, Vector3(0.0, 0.06, 0.0), mast)
	_part(_cyl(0.056, mast_h - 0.08, 18), white, Vector3(0.0, 0.10 + (mast_h - 0.08) * 0.5, 0.0), mast)
	# External gold thermal cable loom running up the mast + MEDA wind sensor boom sticking out mid-mast.
	_tube(Vector3(0.068, 0.08, -0.02), Vector3(0.068, mast_h - 0.04, -0.02), 0.015, gold, mast)
	_part(_cyl(0.072, 0.035, 16), alu, Vector3(0.0, mast_h * 0.54, 0.0), mast)
	_tube(Vector3(0.0, mast_h * 0.54, 0.0), Vector3(-0.26, mast_h * 0.54, 0.06), 0.016, white, mast)
	_part(_cyl(0.038, 0.045, 14), dark, Vector3(-0.27, mast_h * 0.54, 0.06), mast, Basis(Vector3.FORWARD, PI * 0.5))
	# Head assembly: beveled white instrument box + SuperCam laser telescope + stereo Mastcam-Z + Navcams.
	var head := Node3D.new()
	head.position = Vector3(0.0, mast_h, 0.0)
	mast.add_child(head)
	_part(_cyl(0.068, 0.09, 16), dark, Vector3(0.0, -0.02, 0.0), head)
	_part(_chamfer_box(0.46, 0.21, 0.28, 0.024), white, Vector3(0.0, 0.08, 0.02), head)
	_part(_chamfer_box(0.40, 0.14, 0.04, 0.008), dark, Vector3(0.0, 0.07, 0.155), head)
	# SuperCam cyclops white laser telescope & deep coated sapphire window.
	_part(_cyl(0.090, 0.22, 24), white, Vector3(0.0, 0.26, 0.05), head, Basis(Vector3.RIGHT, PI * 0.5))
	_part(_cyl(0.076, 0.04, 24), alu, Vector3(0.0, 0.26, 0.16), head, Basis(Vector3.RIGHT, PI * 0.5))
	_part(_cyl(0.062, 0.018, 22), glass, Vector3(0.0, 0.26, 0.175), head, Basis(Vector3.RIGHT, PI * 0.5))
	# Twin Mastcam-Z zoom barrels + twin outboard Navcams.
	for x in [-0.135, 0.135]:
		_part(_cyl(0.044, 0.12, 18), dark, Vector3(x, 0.06, 0.16), head, Basis(Vector3.RIGHT, PI * 0.5))
		_part(_cyl(0.048, 0.025, 18), alu, Vector3(x, 0.06, 0.21), head, Basis(Vector3.RIGHT, PI * 0.5))
		_part(_cyl(0.032, 0.016, 16), glass, Vector3(x, 0.06, 0.225), head, Basis(Vector3.RIGHT, PI * 0.5))
		_part(_chamfer_box(0.065, 0.055, 0.065, 0.008), dark, Vector3(x * 1.48, -0.05, 0.145), head)
		_part(_cyl(0.016, 0.015, 12), glass, Vector3(x * 1.48, -0.05, 0.18), head, Basis(Vector3.RIGHT, PI * 0.5))

	# ---- Rocker-Bogie Mobility System + 6 High-Detail 48-Tread Aluminum Wheels.
	mobility = Node3D.new()
	mobility.name = "mobility"
	group.add_child(mobility)
	var r := float(spec.wheel_r)
	var probe := Rover.new(Rover.PlaneGround.new(), 3.71, spec, Rover.MARS_SAND)
	var bogie_z := (float(spec.axles[1]) + float(spec.axles[2])) * 0.5
	for i in probe.wheels.size():
		var wh: Rover.Wheel = probe.wheels[i]
		var pivot := Node3D.new()
		pivot.position = wh.mount
		mobility.add_child(pivot)
		var spin := Node3D.new()
		pivot.add_child(spin)
		var out: float = signf(wh.mount.x)
		_part(_perseverance_wheel(r, float(spec.wheel_b), out), wheel_m, Vector3.ZERO, spin)
		# Machined outboard hub cap + lug bolt ring.
		_part(_cyl(r * 0.22, 0.045, 16), alu, Vector3(out * (float(spec.wheel_b) * 0.43), 0.0, 0.0), spin, Basis(Vector3.FORWARD, PI * 0.5))
		# Inboard drive motor drum (kept named "motor" for any rig check) + gold foil thermal sleeve.
		var drum := _part(_cyl(0.078, 0.14, 16), dark, Vector3(-out * 0.20, 0.0, 0.0), pivot, Basis(Vector3.FORWARD, PI * 0.5))
		drum.name = "motor"
		_part(_cyl(0.084, 0.07, 16), gold, Vector3(-out * 0.19, 0.0, 0.0), pivot, Basis(Vector3.FORWARD, PI * 0.5))
		if wh.steers:
			_part(_cyl(0.064, 0.17, 16), dark, Vector3(-out * 0.22, 0.32, 0.0), pivot)
			_part(_cyl(0.070, 0.07, 16), gold, Vector3(-out * 0.22, 0.32, 0.0), pivot)
			_tube(Vector3(-out * 0.22, 0.24, 0.0), Vector3(-out * 0.22, 0.0, 0.0), 0.036, ti, pivot, 12)
		wheels.append({"pivot": pivot, "spin": spin, "mount": wh.mount})
	# Brushed titanium rocker-bogie tubes with machined knuckle hubs.
	for side in [-1.0, 1.0]:
		var ws: Array = probe.wheels.filter(func(x): return signf(x.mount.x) == side)
		ws.sort_custom(func(a, b): return a.mount.z > b.mount.z)
		var hub := Vector3(side * 0.74, base_y + 0.18, 0.2)
		var bogie := Vector3(side * 0.86, base_y - 0.05, bogie_z)
		_part(_cyl(0.082, 0.12, 16), alu, hub, mobility, Basis(Vector3.FORWARD, PI * 0.5))
		_part(_cyl(0.068, 0.11, 16), alu, bogie, mobility, Basis(Vector3.FORWARD, PI * 0.5))
		if ws.size() >= 3:
			var top := func(m: Vector3) -> Vector3: return Vector3(side * 0.88, m.y + 0.30, m.z)
			_tube(hub, top.call(ws[0].mount), 0.044, ti, mobility, 12)
			_tube(top.call(ws[0].mount), Vector3(side * 0.88, ws[0].mount.y + 0.06, ws[0].mount.z), 0.036, ti, mobility, 12)
			_tube(hub, bogie, 0.044, ti, mobility, 12)
			_tube(bogie, top.call(ws[1].mount), 0.040, ti, mobility, 12)
			_tube(bogie, top.call(ws[2].mount), 0.040, ti, mobility, 12)
			for m: Vector3 in [ws[1].mount, ws[2].mount]:
				_tube(top.call(m), Vector3(side * 0.88, m.y + 0.06, m.z), 0.034, ti, mobility, 12)
	# Differential pivot bar & central linkage hub across the deck.
	_tube(Vector3(-0.74, top_y + 0.065, 0.2), Vector3(0.74, top_y + 0.065, 0.2), 0.032, ti, group, 12)
	_part(_cyl(0.075, 0.09, 16), alu, Vector3(0.0, top_y + 0.065, 0.2), group)

	# ---- 5-DOF Robotic Arm & Multi-Instrument Science Turret.
	var shoulder := Node3D.new()
	shoulder.position = RoverArm.SHOULDER
	group.add_child(shoulder)
	var lift := Node3D.new()
	shoulder.add_child(lift)
	_part(_cyl(0.085, 0.19, 18), dark, Vector3.ZERO, lift, Basis(Vector3.FORWARD, PI * 0.5))
	_part(_cyl(0.092, 0.07, 18), gold, Vector3.ZERO, lift, Basis(Vector3.FORWARD, PI * 0.5))
	_tube(Vector3.ZERO, Vector3(0.0, 0.0, RoverArm.UPPER), 0.052, white, lift, 14)
	_tube(Vector3(0.058, 0.0, 0.06), Vector3(0.058, 0.0, RoverArm.UPPER - 0.06), 0.014, gold, lift)
	var elbow := Node3D.new()
	elbow.position = Vector3(0.0, 0.0, RoverArm.UPPER)
	lift.add_child(elbow)
	_part(_cyl(0.074, 0.17, 18), dark, Vector3.ZERO, elbow, Basis(Vector3.FORWARD, PI * 0.5))
	_tube(Vector3.ZERO, Vector3(0.0, 0.0, RoverArm.FOREARM), 0.046, white, elbow, 14)
	_tube(Vector3(0.052, 0.0, 0.06), Vector3(0.052, 0.0, RoverArm.FOREARM - 0.06), 0.013, copper, elbow)
	var wrist := Node3D.new()
	wrist.position = Vector3(0.0, 0.0, RoverArm.FOREARM)
	elbow.add_child(wrist)
	# Turret: percussive coring drill + dual stabilizer prongs, PIXL X-ray spectrometer, SHERLOC/WATSON camera.
	_part(_cyl(0.065, 0.11, 16), dark, Vector3(0.0, -0.05, 0.0), wrist)
	_part(_chamfer_box(0.32, 0.22, 0.32, 0.02), white, Vector3(0.0, -RoverArm.WRIST * 0.54, 0.0), wrist)
	_part(_cyl(0.055, 0.22, 16), grey, Vector3(0.0, -RoverArm.WRIST * 0.84, 0.06), wrist)
	_tube(Vector3(0.0, -RoverArm.WRIST * 0.70, 0.06), Vector3(0.0, -RoverArm.WRIST, 0.06), 0.018, alu, wrist)
	for sx in [-0.07, 0.07]:
		_tube(Vector3(sx, -RoverArm.WRIST * 0.65, 0.06), Vector3(sx * 1.15, -RoverArm.WRIST * 0.96, 0.06), 0.010, ti, wrist)
	_part(_chamfer_box(0.14, 0.12, 0.13, 0.012), gold, Vector3(0.16, -RoverArm.WRIST * 0.72, -0.09), wrist)
	_part(_chamfer_box(0.12, 0.10, 0.14, 0.012), dark, Vector3(-0.16, -RoverArm.WRIST * 0.70, -0.08), wrist)
	_part(_cyl(0.028, 0.02, 14), glass, Vector3(-0.16, -RoverArm.WRIST * 0.70, -0.155), wrist, Basis(Vector3.RIGHT, PI * 0.5))
	joints = {"az": shoulder, "lift": lift, "elbow": elbow, "wrist": wrist}
	shoulder.basis = Basis(Vector3.UP, -PI * 0.5 if stowed else float(RoverArm.STOWED.az))
	lift.basis = Basis(Vector3.RIGHT, -float(RoverArm.STOWED.lift))
	elbow.basis = Basis(Vector3.RIGHT, float(RoverArm.STOWED.elbow))
	wrist.basis = Basis(Vector3.RIGHT, float(RoverArm.STOWED.wrist))

# One Perseverance wheel, shared by all six: rim drum, 48 curved treads, six curved titanium flexure spokes.
static var _wheel_cache := {}

## `side` 1: the face on +x; −1: mirrored, for the wheels on her right.
static func _perseverance_wheel(r: float, width: float, side := 1.0) -> ArrayMesh:
	var key := "%s_%s_%s" % [r, width, side]
	if _wheel_cache.has(key): return _wheel_cache[key]
	_mirror = side
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 48
	var rim_r := r - 0.012
	for k in seg:
		var a0 := TAU * k / seg; var a1 := TAU * (k + 1) / seg
		var rad := Vector3(0.0, cos((a0 + a1) * 0.5), sin((a0 + a1) * 0.5))
		for rr in [rim_r, rim_r - 0.008]:
			var p00 := Vector3(-width * 0.5, cos(a0) * rr, sin(a0) * rr); var p01 := Vector3(width * 0.5, cos(a0) * rr, sin(a0) * rr)
			var p10 := Vector3(-width * 0.5, cos(a1) * rr, sin(a1) * rr); var p11 := Vector3(width * 0.5, cos(a1) * rr, sin(a1) * rr)
			var out := rad if rr == rim_r else -rad
			_tri(st, p00, p10, p01, out)
			_tri(st, p01, p10, p11, out)
	for k in 48:
		var a := TAU * k / 48.0
		for j in 4:
			var t0 := -0.5 + j / 4.0; var t1 := t0 + 0.25
			var bow := func(t: float) -> float: return a + 0.09 * (1.0 - 4.0 * t * t)
			var x0 := t0 * width; var x1 := t1 * width
			var b0: float = bow.call(t0); var b1: float = bow.call(t1)
			_ridge(st, Vector3(x0, cos(b0) * rim_r, sin(b0) * rim_r), Vector3(x1, cos(b1) * rim_r, sin(b1) * rim_r), 0.012, 0.007)
	var hub_r := r * 0.24
	var face := width * 0.42
	for k in 16:
		var a0 := TAU * k / 16.0; var a1 := TAU * (k + 1) / 16.0
		var c := Vector3(face, 0.0, 0.0)
		var q0 := c + Vector3(0.0, cos(a0) * hub_r, sin(a0) * hub_r); var q1 := c + Vector3(0.0, cos(a1) * hub_r, sin(a1) * hub_r)
		_tri(st, c + Vector3(0.02, 0.0, 0.0), q0, q1, Vector3.RIGHT)
		_tri(st, c - Vector3(0.06, 0.0, 0.0), q0, q1, Vector3.LEFT)
	for k in 6:
		var a := TAU * k / 6.0
		var pts: Array[Vector3] = []
		for j in 5:
			var t := j / 4.0
			var ang := a + 0.55 * t * t
			var rad := lerpf(hub_r, rim_r - 0.004, t)
			pts.append(Vector3(face - 0.03 * sin(PI * t), cos(ang) * rad, sin(ang) * rad))
		for j in 4: _ridge(st, pts[j], pts[j + 1], 0.012, 0.028, Vector3(1.0, 0.0, 0.0))
	_mirror = 1.0
	st.generate_normals()
	var mesh := st.commit()
	_wheel_cache[key] = mesh
	return mesh

static func _ridge(st: SurfaceTool, a: Vector3, b: Vector3, h: float, w: float, up := Vector3.ZERO) -> void:
	var along := (b - a).normalized()
	var mid := (a + b) * 0.5
	var out := up if up != Vector3.ZERO else Vector3(0.0, mid.y, mid.z).normalized()
	if out.length_squared() < 1e-6: out = Vector3.UP
	var side := along.cross(out).normalized() * (w * 0.5)
	var lift := out * h
	var c := [a - side, a + side, b + side, b - side]
	var corners := []
	for p in c: corners.append(p)
	for p in c: corners.append((p as Vector3) + lift)
	var centre := (a + b) * 0.5 + lift * 0.5
	for f in [[0, 1, 2, 3], [4, 7, 6, 5], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]]:
		var fc: Vector3 = (corners[f[0]] + corners[f[1]] + corners[f[2]] + corners[f[3]]) * 0.25
		_tri(st, corners[f[0]], corners[f[1]], corners[f[2]], fc - centre)
		_tri(st, corners[f[0]], corners[f[2]], corners[f[3]], fc - centre)

static var _mirror := 1.0

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
	if _mirror < 0.0:
		var m := Vector3(-1.0, 1.0, 1.0)
		a *= m; b *= m; c *= m; out *= m
	_tri_n(st, a, b, c, out)

static func _tri_n(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
	if (b - a).cross(c - a).dot(out) < 0.0:
		st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
	else:
		st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
