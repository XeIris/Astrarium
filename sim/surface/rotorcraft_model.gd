class_name RotorcraftModel
extends RefCounted

# High-fidelity procedural Rotorcraft (Ingenuity, Dragonfly, Quadcopter) backed by cached PBR
# finishes (VehicleTextures), chamfered hulls, photovoltaic solar panels, carbon-fiber legs,
# coaxial swashplate hubs, and tapered airfoil-profiled rotor blades. Body frame: origin at CoM,
# y up, z ahead.

const SHOWN_RATE := 30.0

var group: Node3D
var _blades: Array = []
var _discs: Array = []

static var _blade_cache := {}
static var _disc_mat: StandardMaterial3D = null

static func build(spec: Dictionary) -> RotorcraftModel:
	var m := RotorcraftModel.new()
	m.group = Node3D.new()
	m.group.name = str(spec.name)
	match str(spec.name):
		"Ingenuity": m._ingenuity(spec)
		"Quadcopter": m._quadcopter(spec)
		_: m._dragonfly(spec)
	m._rotors(spec)
	return m

func _part(mesh: Mesh, mat: Material, at: Vector3, parent: Node3D = group, basis := Basis()) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = Transform3D(basis, at)
	parent.add_child(mi)
	return mi

func _box(size: Vector3, at: Vector3, mat: Material, bevel := 0.012) -> MeshInstance3D:
	return _part(RoverModel._chamfer_box(size.x, size.y, size.z, bevel), mat, at, group)

func _rod(a: Vector3, b: Vector3, r: float, mat: Material, seg := 12) -> MeshInstance3D:
	var d := b - a
	var length := d.length()
	var basis := Basis()
	if length > 1e-5:
		var dn := d / length
		if absf(dn.dot(Vector3.UP)) < 0.999:
			basis = Basis(Quaternion(Vector3.UP, dn))
	return _part(RoverModel._cyl(r, maxf(length, 1e-4), seg), mat, (a + b) * 0.5, group, basis)

# Ingenuity, to NASA's 0.49 m tall: crinkled gold Kapton fuselage cube with recessed corner rails,
# downward navcam & laser altimeter optics, 4 tapered carbon-fiber legs with footpads, coaxial
# swashplate mast, and framed photovoltaic solar array with UHF antenna whip.
func _ingenuity(spec: Dictionary) -> void:
	var foil := VehicleTextures.get_mat("kapton_gold")
	var carbon := VehicleTextures.get_mat("carbon_weave")
	var alu := VehicleTextures.get_mat("brushed_alu")
	var dark := VehicleTextures.get_mat("dark_anodized")
	var panel := VehicleTextures.get_mat("solar_panel")
	var glass := VehicleTextures.get_mat("optics_glass")
	var sz: Vector3 = spec.size
	_box(sz, Vector3(0.0, -0.02, 0.0), foil, 0.016)
	# Aluminum corner frame posts & underside sensor pod (navcam + altimeter).
	for sx in [-1.0, 1.0]:
		for sz_s in [-1.0, 1.0]:
			_rod(Vector3(sx * sz.x * 0.49, -0.02 - sz.y * 0.48, sz_s * sz.z * 0.49),
				Vector3(sx * sz.x * 0.49, -0.02 + sz.y * 0.48, sz_s * sz.z * 0.49), 0.006, alu, 8)
	_part(RoverModel._cyl(0.022, 0.025, 14), dark, Vector3(0.0, -0.02 - sz.y * 0.52, 0.02), group)
	_part(RoverModel._cyl(0.015, 0.004, 14), glass, Vector3(0.0, -0.02 - sz.y * 0.52 - 0.0135, 0.02), group)
	# Carbon-fiber landing legs with upper hinge collars, flex braces & small flared footpads.
	for leg: Vector3 in spec.legs:
		var root_p := Vector3(leg.x * 0.28, -0.02 - sz.y * 0.32, leg.z * 0.28)
		_rod(root_p, leg, 0.007, carbon, 10)
		_part(RoverModel._cyl(0.014, 0.016, 10), alu, root_p, group)
		_part(RoverModel._cyl(0.016, 0.010, 12), dark, leg + Vector3(0.0, 0.005, 0.0), group)
	# Coaxial carbon mast with dual swashplate hubs & titanium pitch-link collars.
	_rod(Vector3(0.0, -0.02 + sz.y * 0.5, 0.0), Vector3(0.0, 0.32, 0.0), 0.013, carbon, 14)
	for r: Dictionary in spec.rotors:
		_part(RoverModel._cyl(0.030, 0.024, 16), alu, r.at + Vector3(0.0, -0.02, 0.0), group)
		_part(RoverModel._cyl(0.022, 0.018, 16), dark, r.at, group)
	# Framed photovoltaic solar panel above the rotors + central UHF antenna whip.
	_box(Vector3(0.435, 0.012, 0.175), Vector3(0.0, 0.32, 0.0), alu, 0.003)
	_box(Vector3(0.415, 0.014, 0.158), Vector3(0.0, 0.322, 0.0), panel, 0.002)
	_rod(Vector3(0.0, 0.328, 0.0), Vector3(0.0, 0.42, 0.0), 0.0035, alu, 8)

# Dragonfly, to NASA's 3.85 × 3.85 × 1.75 m: chamfered gold-MLI & aerospace-white thermal lander
# hull, twin skids with shock struts, 4 coaxial streamlined motor nacelles, finned MMRTG & dish.
func _dragonfly(spec: Dictionary) -> void:
	var white := VehicleTextures.get_mat("aero_white")
	var gold := VehicleTextures.get_mat("kapton_gold")
	var dark := VehicleTextures.get_mat("dark_anodized")
	var alu := VehicleTextures.get_mat("brushed_alu")
	var dish_m := VehicleTextures.get_mat("dish_mesh")
	var glass := VehicleTextures.get_mat("optics_glass")
	_box(Vector3(1.92, 0.76, 1.54), Vector3(0.0, 0.05, 0.0), gold, 0.08)
	_box(Vector3(1.66, 0.14, 1.36), Vector3(0.0, 0.48, 0.0), white, 0.03)
	# Forward optical navigation camera pod & drill housing.
	_box(Vector3(0.36, 0.24, 0.22), Vector3(0.0, 0.08, 0.82), white, 0.03)
	_part(RoverModel._cyl(0.055, 0.04, 16), glass, Vector3(0.0, 0.10, 0.94), group, Basis(Vector3.RIGHT, PI * 0.5))
	for leg: Vector3 in spec.legs:
		_rod(Vector3(leg.x * 0.8, -0.3, leg.z * 0.6), leg, 0.044, dark, 12)
		_part(RoverModel._cyl(0.062, 0.10, 14), alu, Vector3(leg.x * 0.85, -0.52, leg.z * 0.75), group)
	for side in [-1.0, 1.0]:
		_rod(Vector3(side * 0.9, -0.75, 1.44), Vector3(side * 0.9, -0.75, -1.44), 0.054, alu, 14)
	var hubs := {}
	for r: Dictionary in spec.rotors: hubs[int(r.pair)] = Vector3(r.at.x, 0.0, r.at.z)
	for p in hubs:
		var h: Vector3 = hubs[p]
		_rod(Vector3(h.x * 0.35, 0.30, h.z * 0.35), Vector3(h.x, 0.62, h.z), 0.062, white, 14)
		_rod(Vector3(h.x, 0.46, h.z), Vector3(h.x, 0.84, h.z), 0.068, dark, 16)
		_part(RoverModel._cyl(0.085, 0.08, 16), alu, Vector3(h.x, 0.64, h.z), group)
	# Finned MMRTG at the back (kept named "MMRTG").
	var rtg := _rod(Vector3(0.0, 0.25, -0.78), Vector3(0.0, 0.25, -1.44), 0.28, dark, 18)
	rtg.name = "MMRTG"
	for k in 8:
		var a := TAU * k / 8.0
		_part(RoverModel._chamfer_box(0.025, 0.12, 0.58, 0.005), dark,
			Vector3(cos(a) * 0.31, 0.25 + sin(a) * 0.31, -1.12), group, Basis(Vector3.FORWARD, a))
	# High-gain parabolic dish on top with feed horn.
	_part(RoverModel._parabolic_dish(0.54, 0.18, 28, 7), dish_m, Vector3(0.0, 0.64, 0.28), group)
	_rod(Vector3(0.0, 0.64, 0.28), Vector3(0.0, 0.96, 0.28), 0.018, alu, 8)
	_part(RoverModel._cyl(0.045, 0.06, 12), gold, Vector3(0.0, 0.96, 0.28), group)

# Camera quadcopter: sculpted beveled shell, carbon arms, brushless motor bells, 3-axis camera gimbal.
func _quadcopter(spec: Dictionary) -> void:
	var shell := VehicleTextures.get_mat("drone_shell")
	var carbon := VehicleTextures.get_mat("carbon_weave")
	var alu := VehicleTextures.get_mat("brushed_alu")
	var dark := VehicleTextures.get_mat("dark_anodized")
	var glass := VehicleTextures.get_mat("optics_glass")
	_box(Vector3(0.115, 0.072, 0.21), Vector3(0.0, 0.0, 0.0), shell, 0.020)
	var top := _part(RoverModel._sphere(0.072, 20, 12), shell, Vector3(0.0, 0.028, 0.0), group)
	top.scale = Vector3(0.84, 0.52, 1.42)
	for r: Dictionary in spec.rotors:
		var hub: Vector3 = r.at
		_rod(Vector3(hub.x * 0.25, 0.015, hub.z * 0.25), Vector3(hub.x, hub.y - 0.02, hub.z), 0.011, carbon, 10)
		_rod(Vector3(hub.x, hub.y - 0.036, hub.z), Vector3(hub.x, hub.y - 0.002, hub.z), 0.016, dark, 14)
		_part(RoverModel._cyl(0.012, 0.012, 12, 0.004), alu, Vector3(hub.x, hub.y + 0.006, hub.z), group)
	for leg: Vector3 in spec.legs:
		_rod(Vector3(leg.x * 0.55, -0.03, leg.z * 0.75), leg, 0.0055, carbon, 8)
	for side in [-1.0, 1.0]:
		var foot: Vector3 = spec.legs[0]
		_rod(Vector3(side * absf(foot.x), foot.y, absf(foot.z) + 0.02), Vector3(side * absf(foot.x), foot.y, -absf(foot.z) - 0.02), 0.0065, carbon, 8)
	_box(Vector3(0.052, 0.052, 0.048), Vector3(0.0, -0.06, 0.075), dark, 0.008)
	var lens := _rod(Vector3(0.0, -0.06, 0.095), Vector3(0.0, -0.06, 0.112), 0.016, alu, 14)
	lens.name = "Camera"
	_part(RoverModel._cyl(0.013, 0.006, 14), glass, Vector3(0.0, -0.06, 0.114), group, Basis(Vector3.RIGHT, PI * 0.5))

# Tapered, twisted airfoil-profiled rotor blade mesh; handedness follows rotor spin direction.
static func _blade_mesh(R: float, chord: float, thick: float, handedness := 1.0) -> ArrayMesh:
	var h_sign := -1.0 if handedness < 0.0 else 1.0
	var key := "blade_%d_%d_%d_%d" % [roundi(R * 1000.0), roundi(chord * 1000.0), roundi(thick * 1000.0), int(h_sign)]
	if _blade_cache.has(key): return _blade_cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stations := 7
	# Spanwise station fractions, chord taper, thickness & pitch twist along one blade (from root to tip).
	for side: float in [-1.0, 1.0]:
		var rings := []
		for i in stations + 1:
			var u := float(i) / stations
			var x := side * lerpf(R * 0.06, R, u)
			var c := chord * (0.45 + 0.72 * sin(PI * (0.15 + 0.75 * u)))
			var th := thick * (1.2 - 0.65 * u)
			var twist := deg_to_rad(lerpf(14.0, 4.0, u)) * side * h_sign
			var ct := cos(twist); var stw := sin(twist)
			# 4-point diamond-airfoil cross-section (leading edge, upper camber, trailing edge, lower camber).
			var pts := [
				Vector2(c * 0.5 * h_sign, 0.0), Vector2(0.08 * c * h_sign, th * 0.7),
				Vector2(-c * 0.5 * h_sign, 0.0), Vector2(0.08 * c * h_sign, -th * 0.45),
			]
			var ring: Array[Vector3] = []
			for p2: Vector2 in pts:
				ring.append(Vector3(x, p2.y * ct + p2.x * stw, p2.x * ct - p2.y * stw))
			rings.append(ring)
		for i in stations:
			var r0: Array = rings[i]; var r1: Array = rings[i + 1]
			var mid: Vector3 = (r0[0] + r0[2] + r1[0] + r1[2]) * 0.25
			for k in 4:
				var kn := (k + 1) % 4
				var fc: Vector3 = (r0[k] + r0[kn] + r1[k] + r1[kn]) * 0.25
				RoverModel._tri_n(st, r0[k], r1[k], r0[kn], fc - mid)
				RoverModel._tri_n(st, r0[kn], r1[k], r1[kn], fc - mid)
	st.generate_normals()
	var m := st.commit()
	_blade_cache[key] = m
	return m

func _rotors(spec: Dictionary) -> void:
	var blade_m := VehicleTextures.get_mat("carbon_weave")
	var alu := VehicleTextures.get_mat("brushed_alu")
	if _disc_mat == null:
		_disc_mat = StandardMaterial3D.new()
		_disc_mat.albedo_color = Color(0.28, 0.29, 0.31, 0.16)
		_disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_disc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var R := float(spec.radius)
	var chord := float(spec.solidity) * PI * R / float(spec.blades)
	var thick := 0.008 * maxf(R / 0.6, 1.0)
	var disc_mesh := RoverModel._cyl(R, 0.002, 28)
	var hub_mesh := RoverModel._cyl(maxf(R * 0.055, 0.015), maxf(thick * 2.5, 0.016), 14)
	for r: Dictionary in spec.rotors:
		var hub := Node3D.new()
		hub.position = r.at
		group.add_child(hub)
		_part(hub_mesh, alu, Vector3.ZERO, hub)
		var bm := _blade_mesh(R, chord, thick, float(r.spin))
		for b in int(spec.blades):
			var bl := _part(bm, blade_m, Vector3.ZERO, hub, Basis(Vector3.UP, PI * b / float(spec.blades)))
			bl.name = "blade_%d" % b
		var disc := _part(disc_mesh, _disc_mat, Vector3.ZERO, hub)
		disc.visible = false
		_blades.append([hub, float(r.spin)])
		_discs.append(disc)

var _last_us := 0

## Pose it where the craft is (site frame) and turn its blades, on the wall clock: drawing only.
func update(craft: Rotorcraft) -> void:
	var now := Time.get_ticks_usec()
	var dt := clampf((now - _last_us) / 1e6, 0.0, 0.1) if _last_us > 0 else 0.0
	_last_us = now
	group.transform = Transform3D(Basis(craft.q.to_quaternion()), craft.pos.to_v3())
	for i in _blades.size():
		var hub: Node3D = _blades[i][0]
		var om := craft.rotors[i].omega if craft.armed else 0.0
		hub.rotation.y += float(_blades[i][1]) * minf(om, SHOWN_RATE) * dt
		(_discs[i] as Node3D).visible = om > SHOWN_RATE
