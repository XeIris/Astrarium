class_name SiteFallback
extends RefCounted

# Plain blocks standing in for the authored libraries (SiteModels) on a fresh clone, to their
# datums and pivots (model_sources/blender/observatories.py, radio_sites.py, sn_sites.py,
# gw_sites.py). PLAIN buildings have no authored model at all.

## Height of each structure's top above its datum, m, with any dish at the horizon; the
## check holds both builds to it. Lovell: JBO's 89.0 m.
const HEIGHTS := {"lovell": 89.0, "mark2": 37.0, "keck": 30.5, "keck_hall": 6.0, "subaru": 34.0,
	"irtf": 16.1, "ut": 28.5, "at": 7.3, "vlt_platform": 4.5, "vst": 13.0, "vista": 19.0,
	"alma12a": 14.6, "alma12b": 14.8, "alma12c": 14.6, "alma7": 11.5, "alma_aos": 13.4, "apex": 14.6, "iram30": 33.9, "jcmt": 24.9,
	"sma": 8.6, "sma_hangar": 14.0, "lmt": 51.6, "smt": 22.8, "spt": 21.4,
	"lco_astrograph": 3.8, "lco_swope": 11.9, "lco_dupont": 20.7, "lco_magellan": 20.7,
	"ligo_corner": 13.9, "ligo_arm": 3.0, "ligo_mid": 11.4, "ligo_end": 11.4, "virgo_corner": 18.1, "virgo_arm": 5.8, "virgo_end": 14.6,
	"ecl_astrograph": 2.9, "ecl_four": 2.5, "ecl_table": 1.0, "ecl_grandstand": 6.3, "ecl_roca": 9.0,
	"vatt": 14.0, "lbt": 48.0, "icecube_lab": 11.5, "pole_station": 10.7}
## Shown as blocks always: neighbours that are named but not modelled. Sizes by eye.
const PLAIN := ["vatt", "lbt", "icecube_lab", "pole_station"]
## Dishes: [aperture, focal length, elevation axis height, yoke width] m.
const DISHES := {"alma12a": [12.0, 4.8, 7.0, 7.0], "alma12b": [12.0, 4.8, 7.0, 7.0], "alma12c": [12.0, 4.8, 7.0, 7.0], "alma7": [7.0, 2.6, 6.6, 4.6],
	"apex": [12.0, 4.8, 7.0, 7.0], "iram30": [30.0, 10.5, 17.5, 11.0], "jcmt": [15.0, 5.4, 11.3, 9.0], "sma": [6.0, 2.5, 4.6, 3.6],
	"lmt": [50.0, 17.5, 26.0, 26.0], "smt": [10.0, 3.5, 14.2, 6.0], "spt": [10.0, 7.0, 10.8, 6.0]}

static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	return m

const WHITE := Color(0.86, 0.85, 0.82)
const GREY := Color(0.55, 0.57, 0.58)
const BLUE := Color(0.1, 0.17, 0.32)

static func _add(par: Node3D, mesh: PrimitiveMesh, y: float, c: Color, x := 0.0, z := 0.0) -> MeshInstance3D:
	mesh.material = _mat(c)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = Vector3(x, y, z)
	par.add_child(mi)
	return mi

static func _cyl(par: Node3D, r: float, h: float, y: float, c: Color, x := 0.0, z := 0.0) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = r; m.bottom_radius = r; m.height = h
	return _add(par, m, y + h * 0.5, c, x, z)

static func _box(par: Node3D, s: Vector3, y: float, c: Color, x := 0.0, z := 0.0) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = s
	return _add(par, m, y + s.y * 0.5, c, x, z)

static func _sphere(par: Node3D, r: float, y: float, c: Color, x := 0.0, z := 0.0) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r; m.height = 2.0 * r
	return _add(par, m, y, c, x, z)

static func _pivot(par: Node3D, name: String, y := 0.0) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.position.y = y
	par.add_child(n)
	return n

## A shallow bowl: boresight +y, its rim `rim` above the pivot.
static func _bowl(par: Node3D, r: float, f: float, rim: float, c: Color) -> void:
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	var n_r := 10
	var n_t := 48
	for i in n_r + 1:
		var rr := r * i / float(n_r)
		for k in n_t:
			var a := TAU * k / float(n_t)
			verts.append(Vector3(rr * cos(a), rim + (rr * rr - r * r) / (4.0 * f), rr * sin(a)))
	for i in n_r:
		for k in n_t:
			var k2 := (k + 1) % n_t
			idx.append_array([i * n_t + k, i * n_t + k2, (i + 1) * n_t + k, i * n_t + k2, (i + 1) * n_t + k2, (i + 1) * n_t + k])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = idx
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := _mat(c)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	par.add_child(mi)

## A dish on a turning yoke: its pivots at the model's axis, its focus at the model's top.
static func _dish(root: Node3D, stage: String) -> Node3D:
	var d: Array = DISHES[stage]
	var r: float = d[0] * 0.5
	var axis: float = d[2]
	var tip: float = HEIGHTS[stage] - axis
	_cyl(root, d[3] * 0.42, axis * 0.45, 0.0, GREY)
	var az := _pivot(root, "door_%s_az" % stage)
	for s in [-1.0, 1.0]: _box(az, Vector3(d[3] * 0.12, axis * 0.62, d[3] * 0.4), axis * 0.45, WHITE, s * d[3] * 0.4)
	var el := _pivot(az, "door_%s_el" % stage, axis)
	var rim := maxf(tip - d[1] + r * r / (4.0 * d[1]) - r * 0.06, r * 0.2)
	_bowl(el, r, d[1], rim, WHITE)
	_cyl(el, r * 0.42, r * 0.3, rim - r * r / (4.0 * d[1]) - r * 0.32, GREY)
	_cyl(el, r * 0.07, tip * 0.1, tip * 0.9, GREY)
	for s in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var leg := _cyl(el, r * 0.012, 1.0, 0.0, GREY)
		var a := Vector3(s.x * r * 0.75, rim - r * r * 0.44 / (4.0 * d[1]), s.y * r * 0.75)
		var b := Vector3(0.0, tip * 0.9, 0.0)
		leg.transform = Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())).scaled_local(Vector3(1.0, a.distance_to(b), 1.0)), (a + b) * 0.5)
	return az

## A telescope on a polar axis tilted to Las Campanas' latitude, in `par`.
static func _polar(par: Node3D, stage: String, y: float, r: float, len: float) -> void:
	var mount := _pivot(par, "mount_%s" % stage, y)
	mount.rotation.x = -deg_to_rad(90.0 + ObservatorySites.SITES.lascampanas.lat)
	var ha := _pivot(mount, "door_%s_ha" % stage)
	var dec := _pivot(ha, "door_%s_dec" % stage)
	_cyl(dec, r, len, -len * 0.4, WHITE)

static func build(stage: String) -> Node3D:
	var root := Node3D.new()
	root.name = stage
	match stage:
		"alma12a", "alma12b", "alma12c", "alma7", "apex", "iram30", "sma", "lmt":
			_dish(root, stage)
			if stage == "iram30": _box(root, Vector3(26.0, 9.0, 16.0), 0.0, WHITE, -30.0)
			if stage == "apex": _box(root, Vector3(12.0, 3.0, 5.0), 0.0, WHITE, 18.0, -14.0)
		"spt":
			_dish(root, stage)
			_box(root, Vector3(20.0, 6.5, 14.0), 3.0, Color(0.16, 0.2, 0.28), 22.0)
		"jcmt", "smt":
			_dish(root, stage)
			var r: float = {"jcmt": 13.5, "smt": 6.7}[stage]
			var foot: float = {"jcmt": 4.0, "smt": 8.0}[stage]
			_cyl(root, r, foot, 0.0, GREY)
			# Three sides of the carousel: the front stays open to the dish.
			var dome := _pivot(root, "door_%s_dome" % stage)
			var h: float = HEIGHTS[stage] - foot
			_box(dome, Vector3(2.0 * r, h, 0.4), foot, WHITE, 0.0, -r)
			for s in [-1.0, 1.0]: _box(dome, Vector3(0.4, h, 2.0 * r), foot, WHITE, s * r)
			if stage == "jcmt": _box(dome, Vector3(2.0 * r, 0.4, 1.2 * r), foot + h - 0.4, WHITE, 0.0, -0.4 * r)
		"alma_aos":
			_box(root, Vector3(56.0, 9.0, 24.0), 0.0, WHITE)
			_box(root, Vector3(18.0, 13.4, 12.0), 0.0, GREY, -10.0)
		"sma_hangar":
			_box(root, Vector3(22.0, 14.0, 18.0), 0.0, WHITE)
			_box(root, Vector3(14.0, 5.0, 12.0), 0.0, GREY, 11.0)
		"lco_astrograph":
			_box(root, Vector3(6.0, 2.2, 0.2), 0.0, GREY, 0.0, -3.15)
			_box(root, Vector3(6.0, 2.2, 0.2), 0.0, GREY, 0.0, 3.15)
			for s in [-1.0, 1.0]: _box(root, Vector3(0.2, 2.2, 6.3), 0.0, GREY, s * 2.9)
			var roof := _pivot(root, "door_lco_astrograph_roof")
			_box(roof, Vector3(6.3, 1.5, 6.6), 2.3, WHITE)
			_polar(root, stage, 1.6, 0.18, 1.9)
		"ecl_astrograph", "ecl_four":
			var big := stage == "ecl_astrograph"
			_box(root, Vector3(0.6, 0.75, 0.6), 0.0, Color(0.6, 0.35, 0.25))
			var m := _pivot(root, "door_%s_mirror" % stage, 1.15)
			_box(m, Vector3(0.45, 0.45, 0.05) if big else Vector3(0.24, 0.24, 0.05), -0.22 if big else -0.12, GREY)
			_box(root, Vector3(0.4, 0.4, 3.5) if big else Vector3(0.3, 0.3, 5.8), 0.95 if big else 1.0, GREY, 0.0, 3.1 if big else 3.95)
			_box(root, Vector3(2.5, HEIGHTS[stage], 3.0) if big else Vector3(2.0, HEIGHTS[stage], 2.3), 0.0, Color(0.82, 0.78, 0.68), 0.0, 5.1 if big else 7.3)
		"ecl_table": _box(root, Vector3(1.2, HEIGHTS[stage], 0.65), 0.0, Color(0.6, 0.45, 0.3))
		"ecl_grandstand": _box(root, Vector3(18.0, HEIGHTS[stage], 5.4), 0.0, WHITE)
		"ecl_roca": _box(root, Vector3(21.0, HEIGHTS[stage], 9.0), 0.0, WHITE)
		"lco_swope", "lco_dupont":
			var r: float = {"lco_swope": 5.4, "lco_dupont": 10.5}[stage]
			var foot: float = HEIGHTS[stage] - r
			_cyl(root, r, foot, 0.0, WHITE)
			var dome := _pivot(root, "door_%s_dome" % stage)
			_sphere(dome, r, foot, WHITE)
			_box(dome, Vector3(r * 0.4, r * 0.5, 0.3), foot + r * 0.25, GREY, 0.0, r * 0.93)
			_polar(root, stage, foot * 1.03, r * 0.12, r * 0.9)
		"lco_magellan":
			for t: Array in [["baade", -30.0], ["clay", 30.0]]:
				_cyl(root, 11.0, 8.5, 0.0, GREY, t[1])
				var dome := _pivot(root, "door_lco_magellan_%s" % t[0], 8.5)
				dome.position.x = t[1]
				_cyl(dome, 11.0, 12.2, 0.0, WHITE)
			_box(root, Vector3(38.0, 5.0, 9.0), 0.0, WHITE)
		"ligo_corner", "virgo_corner":
			# A hall over the vertex, a wing down each arm and the offices behind.
			var big := stage == "virgo_corner"
			var top: float = HEIGHTS[stage]
			_box(root, Vector3(50.0, top, 40.0), 0.0, WHITE, 6.0, 0.0)
			_box(root, Vector3(22.0, top * 0.6, 40.0), 0.0, WHITE, 0.0, 30.0)
			if not big: _box(root, Vector3(20.0, top * 0.6, 22.0), 0.0, WHITE, 40.0, 0.0)
			_box(root, Vector3(44.0, 6.0, 40.0), 0.0, GREY, 20.0 if big else -40.0, -60.0)
		"ligo_arm", "virgo_arm":
			var top: float = HEIGHTS[stage]
			_box(root, Vector3(3.6 if stage == "ligo_arm" else 5.0, top, 200.0), 0.0, WHITE if stage == "ligo_arm" else Color(0.35, 0.5, 0.62), 0.0, 100.0)
		"ligo_mid", "ligo_end", "virgo_end":
			var far := stage != "ligo_mid"
			_box(root, Vector3(14.0, HEIGHTS[stage], 28.0 if far else 36.0), 0.0, WHITE, -2.0, -6.0 if far else 0.0)
			_box(root, Vector3(12.0, 6.0, 18.0), 0.0, GREY, -18.0, -4.0)
		"vatt":
			_cyl(root, 5.2, 9.0, 0.0, WHITE)
			_sphere(root, 5.0, 9.0, GREY)
			_box(root, Vector3(9.0, 6.0, 14.0), 0.0, WHITE, 0.0, -11.0)
		"lbt":
			_cyl(root, 15.0, 14.0, 0.0, GREY)
			_box(root, Vector3(30.0, 34.0, 27.0), 14.0, WHITE)
			# The two shut slits, one before each mirror.
			for s in [-1.0, 1.0]: _box(root, Vector3(9.0, 30.0, 27.6), 17.0, GREY, s * 7.2)
			_box(root, Vector3(22.0, 9.0, 14.0), 0.0, GREY, 0.0, -21.0)
		"icecube_lab":
			for s in [-1.0, 1.0]: _cyl(root, 2.3, 11.5, 0.0, WHITE, s * 8.5)
			_box(root, Vector3(15.0, 5.5, 9.0), 3.4, Color(0.2, 0.26, 0.4))
			for x in [-5.0, 0.0, 5.0]: _box(root, Vector3(0.5, 3.4, 7.0), 0.0, GREY, x)
		"pole_station":
			for s in [-1.0, 1.0]:
				_box(root, Vector3(56.0, 7.0, 15.0), 3.7, Color(0.27, 0.3, 0.36), s * 34.0)
				_box(root, Vector3(13.0, 7.0, 32.0), 3.7, Color(0.27, 0.3, 0.36), s * 50.0, 18.0)
				for x in 6: _box(root, Vector3(0.7, 3.7, 9.0), 0.0, GREY, s * (10.0 + x * 9.6))
		"lovell":
			_cyl(root, 53.75, 0.4, 0.0, GREY)
			var az := _pivot(root, "door_lovell_az")
			for s in [-1.0, 1.0]:
				_box(az, Vector3(8.0, 58.0, 12.0), 0.0, WHITE, s * 46.0)
			var el := _pivot(az, "door_lovell_el", 50.5)
			_bowl(el, 38.1, 22.9, 9.0, WHITE)
			_cyl(el, 37.6, 20.0, -11.5, GREY)
			_cyl(el, 0.6, 21.0, -6.85, WHITE)
			_box(el, Vector3(1.0, 27.0, 1.0), -38.5, GREY)
		"mark2":
			_cyl(root, 13.2, 5.0, 0.0, WHITE)
			var az := _pivot(root, "door_mark2_az", 5.0)
			var el := _pivot(az, "door_mark2_el", 18.0)
			_bowl(el, 19.05, 12.2, 1.0, WHITE)
			el.scale = Vector3(1.0, 1.0, 25.4 / 38.1)
			for s in [-1.0, 1.0]: _box(az, Vector3(3.0, 18.0, 6.0), 0.0, GREY, s * 14.0)
		"keck":
			_cyl(root, 16.7, 6.6, 0.0, WHITE)
			var dome := _pivot(root, "door_keck_dome")
			_sphere(dome, 15.5, 15.0, WHITE)
		"keck_hall":
			_box(root, Vector3(58.0, 6.0, 16.0), 0.0, WHITE)
		"subaru":
			_cyl(root, 20.0, 6.0, 0.0, WHITE)
			_box(root, Vector3(31.0, 28.0, 19.0), 6.0, GREY)
		"irtf":
			_box(root, Vector3(34.0, 5.0, 20.0), 0.0, WHITE)
			_sphere(root, 8.6, 7.5, GREY)
		"ut", "vst", "vista":
			var r: float = {"ut": 14.5, "vst": 7.0, "vista": 10.0}[stage]
			var h: float = {"ut": 28.5, "vst": 13.0, "vista": 19.0}[stage]
			_cyl(root, r, h * 0.33, 0.0, GREY)
			var dome := _pivot(root, "door_%s_dome" % stage, h * 0.33)
			_cyl(dome, r, h * 0.67, 0.0, Color(0.7, 0.72, 0.74))
		"at":
			_box(root, Vector3(3.6, 3.0, 3.6), 0.0, WHITE)
			_sphere(root, 2.35, 4.9, WHITE)
		"vlt_platform":
			_box(root, Vector3(46.0, 3.6, 13.0), 0.0, WHITE, -72.0, 30.0)
			_box(root, Vector3(74.0, 8.5, 16.0), -4.0, WHITE, -44.0, -112.0)
	return root
