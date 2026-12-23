class_name SiteScene
extends RefCounted

# The local world round an observatory, in the flight pass (LocalView): the DEM's terrain
# and the facility's models, in metres, x west, y up, z north, height from sea level.
# The Observatory drives its LocalView and camera. Terrain: tools/build_site_terrain.py.

## How far the astrograph's roof rolls north off its walls, m.
const ASTROGRAPH_TRAVEL := 6.65
const LIBRARY := "res://assets/sites/observatories.glb"
const SHADER := preload("res://shaders/observatory/site_terrain.gdshader")
const TREE := preload("res://shaders/observatory/site_tree.gdshader")
## Palettes: [rock A, rock B, soil, green, top of the green (m), fields]. Read from photographs.
const GROUNDS := {
	"cheshire": [0x6d6a55, 0x5e6249, 0xa7925a, 0x5f7f3a, 1200.0, 1.0],
	"cinder": [0x4a3530, 0x6b4638, 0x7d5a44, 0x4c5a35, 2900.0, 0.0],
	"atacama": [0x8a4f33, 0xa86b45, 0xb78258, 0x000000, -1.0, 0.0],
	"campanas": [0x8d7762, 0xa58d74, 0xa58e73, 0x6d6a52, -1.0, 0.0],
	"altiplano": [0x9c866f, 0xae9780, 0xb7a188, 0x000000, -1.0, 0.0],
	"nevada": [0x5d5850, 0x79736a, 0x857b6a, 0x837d64, 2500.0, 0.0],
	"orizaba": [0x5d524c, 0x7a6d64, 0x8c7f6e, 0x7d7760, 4050.0, 0.0],
	"pinaleno": [0x6f6656, 0x8d8270, 0x8d7f66, 0x958a70, 3600.0, 0.0],
	"antarctic": [0xdfe5ec, 0xe9edf3, 0xe4e9f0, 0x000000, -1.0, 0.0],
	"steppe": [0x8d836b, 0xa3987d, 0xaca081, 0x9c9076, 900.0, 0.0],
	"pinewoods": [0x7a6f55, 0x75704f, 0x8f845f, 0x7c805e, 900.0, 0.0],
	"sertao": [0x9c8a66, 0xa8946c, 0xbfa77c, 0x8a8a52, 900.0, 0.0],
	"cocoa": [0x5a4a38, 0x6b5842, 0x7d5f42, 0x3f5b2c, 1200.0, 0.0],
	"tuscany": [0x7d7658, 0x8a8468, 0xa8996b, 0x7a8558, 800.0, 1.0],
}
## For a check: build every structure from SiteFallback.
static var force_fallback := false

var local: LocalView
var key := ""
var group: Node3D
var patch_y := 0.0
var parts: Array = []            # [{node, nodes, stage, pose, follow}], in Facilities' order
var _grids: Array = []           # [{n, half, h}]
var _mat: ShaderMaterial
var _time := 0.0
## The model libraries held open while a site is built (SiteModels).
var _open := {}
var _tree_mats: Array = []
var _lamps := SiteLamps.new()
var _snow: Array = []            # the snow line by month, m
var _snow_line := 1.0e9
var _moon: DirectionalLight3D = null

## `view` may be null: a check stands a site up with nothing to draw it.
func _init(view: LocalView) -> void:
	local = view
	group = Node3D.new()
	group.name = "ObservatorySite"
	if local != null:
		local.root.add_child(group)
		local.place(group, DVec3.new())
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER

func dispose() -> void:
	if _moon != null: _moon.queue_free()
	if local != null: local.unplace(group)
	if is_instance_valid(group): group.queue_free()

## Stand up site `site_key`, or clear to the bare planet for "" (a custom site).
func build(site_key: String) -> void:
	if site_key == key: return
	moonlight(Vector3.UP, 0.0)
	_lamps = SiteLamps.new()
	key = site_key
	for c in group.get_children():
		group.remove_child(c)
		c.queue_free()
	parts.clear()
	_tree_mats.clear()
	_snow = []
	_grids.clear()
	patch_y = 0.0
	var d = Facilities.DATA.get(key)
	if d == null: return
	patch_y = float(d.patch_y)
	var g: Array = GROUNDS[d.ground]
	for i in 4: _mat.set_shader_parameter(["uRockA", "uRockB", "uSoil", "uGreen"][i], _lin(int(g[i])))
	_mat.set_shader_parameter("uGreenTop", g[4])
	_mat.set_shader_parameter("uFields", g[5])
	_load_grids(key, d.flats)
	for grid_i in _grids.size():
		group.add_child(terrain_mesh(_grids, grid_i, patch_y, Rocketry.FIGURES.Earth.a, _mat))
	for p: Dictionary in d.parts:
		var stage := String(p.stage)
		var nodes: Array[Node3D] = []
		for at: Transform3D in _stands(p):
			var node: Node3D = _instance(stage) if nodes.is_empty() else nodes[0].duplicate()
			node.transform = at
			group.add_child(node)
			nodes.append(node)
		for node in nodes:
			_pose(node, stage, p.get("pose", {}))
			_lamps.add(node, stage)
		parts.append({"node": nodes[0], "nodes": nodes, "stage": stage, "pose": p.get("pose", {}), "follow": String(p.get("follow", "")), "from": float(p.get("from", -INF))})
	SiteModels.close(_open)
	if d.ground == "cheshire": group.add_child(_trees(d))
	_cover(d)

## Where each copy of a part stands: one, one at each of "at", or a "run" of sections end to end.
func _stands(p: Dictionary) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var turn := Basis(Vector3.UP, float(p.get("yaw", 0.0)))
	if p.has("run"):
		var run: Array = p.run
		var o := _at(p.e, height_at(p.e, p.n), p.n)
		for i in int(run[2]): out.append(Transform3D(turn.scaled_local(Vector3(1.0, 1.0, run[3])), o + turn.z * (float(run[0]) + i * float(run[1]))))
		return out
	for q: Array in p.get("at", [[p.get("e", 0.0), p.get("n", 0.0)]]):
		out.append(Transform3D(turn, _at(q[0], height_at(q[0], q[1]) if p.get("y") == null else float(p.y), q[1])))
	return out

## Site coordinates to local: x is west of the datum, z north, the planet curving away.
func _at(e: float, y: float, n: float) -> Vector3:
	return Vector3(-e, y - (e * e + n * n) / (2.0 * Rocketry.FIGURES.Earth.a), n)

static func _lin(hex: int) -> Vector3:
	var c := U.lin(hex)
	return Vector3(c.r, c.g, c.b)

## A site's packed tile: [{n, half, h}], near grid first; [] when absent.
static func read_grids(site_key: String) -> Array:
	var out := []
	var f := FileAccess.open("res://assets/sites/%s.terrain" % site_key, FileAccess.READ)
	if f == null or f.get_buffer(4).get_string_from_ascii() != "ASTE":
		push_error("site_scene: no terrain for %s" % site_key)
		return out
	for g in 2:
		var n := f.get_32()
		var half := f.get_float()
		var raw := f.get_buffer(n * n * 2)
		var h := PackedFloat32Array()
		h.resize(n * n)
		for i in n * n:
			h[i] = (raw[i * 2] | (raw[i * 2 + 1] << 8)) * 0.1 - 100.0
		out.append({"n": n, "half": half, "h": h})
	return out

func _load_grids(site_key: String, flats: Array) -> void:
	_grids = SiteRelief.grids(site_key) if SiteRelief.has(site_key) else read_grids(site_key)
	if _grids.is_empty(): return
	# Level each footprint. A DEM height (null) is read before any levelling.
	var levels := []
	for fl: Array in flats:
		levels.append(float(fl[5]) if fl[5] != null else height_at(fl[0], fl[1]))
	for gi in mini(_grids.size(), 2):
		var g: Dictionary = _grids[gi]
		var n: int = g.n
		var half: float = g.half
		var step := 2.0 * half / float(n - 1)
		var h: PackedFloat32Array = g.h
		for k in flats.size():
			var fl: Array = flats[k]
			var cy := cos(fl[4]); var sy := sin(fl[4])
			var strip := fl.size() > 7 and bool(fl[7])
			var reach: float = maxf(fl[2], fl[3]) + fl[6]
			var i0 := clampi(int((fl[0] - reach + half) / step), 0, n - 1)
			var i1 := clampi(int((fl[0] + reach + half) / step) + 1, 0, n - 1)
			var j0 := clampi(int((fl[1] - reach + half) / step), 0, n - 1)
			var j1 := clampi(int((fl[1] + reach + half) / step) + 1, 0, n - 1)
			for j in range(j0, j1 + 1):
				for i in range(i0, i1 + 1):
					var de: float = -half + i * step - fl[0]
					var dn: float = -half + j * step - fl[1]
					var u: float = (de * cy - dn * sy) / fl[2]
					var v: float = (de * sy + dn * cy) / fl[3]
					var over: float = (sqrt(u * u + v * v) - 1.0) * minf(fl[2], fl[3])
					var level: float = levels[k]
					if strip:
						over = Vector2(maxf(absf(u) - 1.0, 0.0) * fl[2], maxf(absf(v) - 1.0, 0.0) * fl[3]).length()
						# A beam tube runs straight while the Earth falls away: 1.25 m in 4 km.
						level += (pow(-half + i * step, 2.0) + pow(-half + j * step, 2.0)) / (2.0 * Rocketry.FIGURES.Earth.a)
					if over >= fl[6]: continue
					h[j * n + i] = lerpf(level, h[j * n + i], smoothstep(0.0, fl[6], over))

## Ground height (m above the sea) at metres east and north of the datum; 0 off the tile.
func height_at(e: float, n: float) -> float:
	return sample(_grids, e, n)

static func sample(grids: Array, e: float, n: float) -> float:
	for g: Dictionary in grids:
		var half: float = g.half
		if absf(e) >= half or absf(n) >= half: continue
		var cells: int = int(g.n) - 1
		var fx := (e + half) / (2.0 * half) * cells
		var fy := (n + half) / (2.0 * half) * cells
		var i := int(fx); var j := int(fy)
		var tx := fx - i; var ty := fy - j
		var h: PackedFloat32Array = g.h
		var w: int = g.n
		return lerpf(lerpf(h[j * w + i], h[j * w + i + 1], tx), lerpf(h[(j + 1) * w + i], h[(j + 1) * w + i + 1], tx), ty)
	return 0.0

## A grid as a mesh: x west, y up, z north, the planet curving away by `R`. With `sea`, cells at sea
## level tuck under the sea; `channel` (log₁₀ drainage area per cell) rides in UV2.y for rivers.
static func terrain_mesh(grids: Array, gi: int, patch_y: float, R: float, mat: Material, sea := true, channel := PackedFloat32Array()) -> MeshInstance3D:
	var g: Dictionary = grids[gi]
	var n: int = g.n
	var half: float = g.half
	var h: PackedFloat32Array = g.h
	var step := 2.0 * half / float(n - 1)
	var far := gi > 0
	var near_half: float = grids[maxi(gi - 1, 0)].half
	var verts := PackedVector3Array(); verts.resize(n * n)
	var norms := PackedVector3Array(); norms.resize(n * n)
	var uv := PackedVector2Array(); uv.resize(n * n)
	var uv2 := PackedVector2Array(); uv2.resize(n * n)
	for j in n:
		var dn := -half + j * step
		for i in n:
			var de := -half + i * step
			var y: float = h[j * n + i]
			var idx := j * n + i
			verts[idx] = Vector3(-de, _drawn_vertex(grids, gi, i, j, patch_y, R, sea), dn)
			uv[idx] = Vector2(de, dn)
			uv2[idx] = Vector2(y, channel[idx] if not channel.is_empty() else 0.0)
			var ix0 := maxi(i - 1, 0); var ix1 := mini(i + 1, n - 1)
			var jy0 := maxi(j - 1, 0); var jy1 := mini(j + 1, n - 1)
			var dhde := (h[j * n + ix1] - h[j * n + ix0]) / ((ix1 - ix0) * step)
			var dhdn := (h[jy1 * n + i] - h[jy0 * n + i]) / ((jy1 - jy0) * step)
			# x is west, so the slope along x is minus the slope east.
			norms[idx] = Vector3(dhde, 1.0, -dhdn).normalized()
	var idx := PackedInt32Array()
	idx.resize((n - 1) * (n - 1) * 6)
	var w := 0
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			if far:
				# Skip what the near grid covers, less a cell of overlap.
				var de := -half + (i + 0.5) * step
				var dn := -half + (j + 0.5) * step
				if absf(de) < near_half - step and absf(dn) < near_half - step: continue
			# Clockwise from above, in a frame whose x runs west.
			idx[w] = a; idx[w + 1] = a + n; idx[w + 2] = a + 1
			idx[w + 3] = a + 1; idx[w + 4] = a + n; idx[w + 5] = a + n + 1
			w += 6
	idx.resize(w)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = "terrain_%d" % gi
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wide := maxf(1e5, half * 1.1)
	mi.custom_aabb = AABB(Vector3(-wide, -1e4, -wide), Vector3(2.0 * wide, 2e4, 2.0 * wide))
	return mi

## Height of the surface terrain_mesh draws at metres east `e` and north `n`, curvature drop included:
## the same vertex heights and the same triangles, so a contact read here is the ground on screen.
## NAN outside the far grid.
static func drawn_height(grids: Array, e: float, n: float, patch_y: float, R: float, sea := true) -> float:
	for gi in grids.size():
		var g: Dictionary = grids[gi]
		var half: float = g.half
		if absf(e) >= half or absf(n) >= half: continue
		var cells: int = int(g.n) - 1
		var step := 2.0 * half / float(cells)
		var fx := (e + half) / step
		var fy := (n + half) / step
		var i := mini(int(fx), cells - 1)
		var j := mini(int(fy), cells - 1)
		var tx := fx - i
		var ty := fy - j
		var h00 := _drawn_vertex(grids, gi, i, j, patch_y, R, sea)
		var h10 := _drawn_vertex(grids, gi, i + 1, j, patch_y, R, sea)
		var h01 := _drawn_vertex(grids, gi, i, j + 1, patch_y, R, sea)
		# terrain_mesh splits each cell along (i, j+1)–(i+1, j).
		if tx + ty <= 1.0: return h00 + tx * (h10 - h00) + ty * (h01 - h00)
		var h11 := _drawn_vertex(grids, gi, i + 1, j + 1, patch_y, R, sea)
		return h11 + (1.0 - tx) * (h01 - h11) + (1.0 - ty) * (h10 - h11)
	return NAN

## How far the far grid is drawn under the near one inside it, m.
const TUCK := 6.0

# One vertex's height as terrain_mesh lays it.
static func _drawn_vertex(grids: Array, gi: int, i: int, j: int, patch_y: float, R: float, sea: bool) -> float:
	var g: Dictionary = grids[gi]
	var n: int = g.n
	var half: float = g.half
	var step := 2.0 * half / float(n - 1)
	var de := -half + i * step
	var dn := -half + j * step
	var y: float = (g.h as PackedFloat32Array)[j * n + i]
	var drawn := y
	var far := gi > 0
	var near_half: float = grids[maxi(gi - 1, 0)].half
	# The sea belongs to the planet's patch, and the far grid tucks under the near. The far grid's rim
	# drops to the patch rather than ending in a step.
	if sea and y <= 0.5: drawn = -40.0
	elif far and absf(de) < near_half and absf(dn) < near_half: drawn = y - TUCK
	if far and gi == grids.size() - 1 and (i == 0 or j == 0 or i == n - 1 or j == n - 1): drawn = minf(drawn, patch_y - 30.0)
	return drawn - (de * de + dn * dn) / (2.0 * R)

## A structure from the library, or its fallback blocks.
func _instance(stage: String) -> Node3D:
	var node := SiteModels.stage(stage, _open) if not force_fallback else null
	return node if node != null else SiteFallback.build(stage)

const PIVOTS := ["az", "el", "dome", "shutter", "shutter_l", "shutter_r", "door_l", "door_r", "roof", "roof_l", "roof_r", "ha", "dec",
	"baade", "clay", "baade_shutter_l", "baade_shutter_r", "clay_shutter_l", "clay_shutter_r", "mirror"]

# A structure's moving part. Found once: an array of 59 antennas would search its trees every frame.
static func _pivot(node: Node3D, stage: String, part: String) -> Node3D:
	if not node.has_meta("pivots"):
		var found := {}
		for k: String in PIVOTS: found[k] = SiteModels.pivot(node, stage, k)
		node.set_meta("pivots", found)
	return node.get_meta("pivots")[part]

## Set a structure's moving parts: az and dome (compass °), el (°), open (0 to 1) and slide (m).
static func _pose(node: Node3D, stage: String, pose: Dictionary) -> void:
	var az := _pivot(node, stage, "az")
	if az != null and pose.has("az"): az.rotation.y = -deg_to_rad(float(pose.az))
	var el := _pivot(node, stage, "el")
	if el != null and pose.has("el"): el.rotation.x = deg_to_rad(90.0 - float(pose.el))
	var dome := _pivot(node, stage, "dome")
	if dome != null and pose.has("dome"): dome.rotation.y = -deg_to_rad(float(pose.dome))
	# Keck's shutters part over the sphere, each about its horizontal axis.
	var shut_l := _pivot(node, stage, "shutter_l")
	var shut_r := _pivot(node, stage, "shutter_r")
	if shut_l != null and shut_r != null:
		var open := deg_to_rad(27.0) * float(pose.get("open", 0.0))
		shut_l.rotation.z = open
		shut_r.rotation.z = -open
	# The VLT's roof modules slide out over the shoulders.
	var door_l := _pivot(node, stage, "door_l")
	var door_r := _pivot(node, stage, "door_r")
	if stage == "ut" and door_l != null and door_r != null:
		door_l.position.x = -float(pose.get("slide", 0.0))
		door_r.position.x = float(pose.get("slide", 0.0))
	if not pose.has("open"): return
	var ajar := float(pose.open)
	match stage:
		"smt":
			# The front swings aside and the roof folds down over the walls, in halves.
			var roof_l := _pivot(node, stage, "roof_l")
			var roof_r := _pivot(node, stage, "roof_r")
			if door_l != null: door_l.rotation.y = deg_to_rad(115.0) * ajar
			if door_r != null: door_r.rotation.y = -deg_to_rad(115.0) * ajar
			if roof_l != null: roof_l.rotation.z = -deg_to_rad(105.0) * ajar
			if roof_r != null: roof_r.rotation.z = deg_to_rad(105.0) * ajar
		"lco_magellan":
			for which in ["baade", "clay"]:
				for s in [["_shutter_l", -3.7], ["_shutter_r", 3.7]]:
					var leaf := _pivot(node, stage, which + s[0])
					if leaf != null: leaf.position.x = s[1] * ajar
		"lco_astrograph":
			var roof := _pivot(node, stage, "roof")
			if roof != null: roof.position.z = ASTROGRAPH_TRAVEL * ajar
		"lco_swope", "lco_dupont":
			# One shutter, up over the top and down the back.
			var shutter := _pivot(node, stage, "shutter")
			if shutter != null: shutter.rotation.x = -deg_to_rad(80.0) * ajar
	if pose.has("el"): _pose_polar(node, stage, float(pose.get("az", 0.0)), float(pose.el))

## A coelostat's mirror: its face halfway between the Sun and the tube, along the model's +z, that it feeds.
func _coelostat(node: Node3D, stage: String, sun_l: Vector3) -> void:
	var m := _pivot(node, stage, "mirror")
	if m == null: return
	var tube := node.basis.orthonormalized().z
	var face := (tube + (sun_l if sun_l.y > 0.0 else Vector3(tube.x, 0.6, tube.z))).normalized()
	var lat := deg_to_rad(float(ObservatorySites.SITES[key].lat))
	m.basis = node.basis.orthonormalized().inverse() * Basis.looking_at(-face, Vector3(0.0, sin(lat), cos(lat)))

## An equatorial mount: the same direction as a turn about the pole and a tilt from it. The
## model carries the site's latitude in the pivot's parent.
static func _pose_polar(node: Node3D, stage: String, az: float, el: float) -> void:
	var ha := _pivot(node, stage, "ha")
	var dec := _pivot(node, stage, "dec")
	if ha == null or dec == null: return
	var frame := Basis()
	var up: Node = ha.get_parent()
	while up is Node3D and up != node:
		frame = (up as Node3D).basis.orthonormalized() * frame
		up = up.get_parent()
	var a := deg_to_rad(az); var e := deg_to_rad(el)
	var d := frame.transposed() * Vector3(-sin(a) * cos(e), sin(e), cos(a) * cos(e))
	var turn := atan2(d.x, d.z)
	var tilt := acos(clampf(d.y, -1.0, 1.0))
	# Below the pole a German mount swings over rather than under.
	if absf(turn) > PI * 0.5:
		turn -= PI * signf(turn)
		tilt = -tilt
	ha.rotation.y = turn
	dec.rotation.x = tilt

## Point part `i` at compass azimuth `az` and elevation `el` (degrees), with its enclosure,
## in place of its idle sway.
func aim(i: int, az: float, el: float) -> void:
	if i < 0 or i >= parts.size(): return
	for p: Dictionary in parts if parts[i].follow != "" else [parts[i]]:
		if p != parts[i] and p.follow != parts[i].follow: continue
		p.aimed = true
		for node: Node3D in p.nodes: aim_pose(node, p.stage, p.pose, az, el)

## `node`'s moving parts for that pointing. The structure's own yaw turns its az pivot with it.
static func aim_pose(node: Node3D, stage: String, base: Dictionary, az: float, el: float) -> void:
	var live := base.duplicate()
	live.az = az + rad_to_deg(node.rotation.y)
	# The radio mounts foul their yokes below 10° (radio_sites.py).
	live.el = maxf(el, 10.0) if SiteModels.library_of(stage) == "radio_sites" else el
	if live.has("dome"): live.dome = live.az
	if stage.begins_with("keck") or stage.begins_with("lco_") or stage == "smt": live.open = 1.0
	_pose(node, stage, live)

## Per frame while the facility is on show: the telescopes keep working.
func animate(dt: float) -> void:
	_time += dt
	for p: Dictionary in parts:
		var pose: Dictionary = p.pose
		if not pose.has("el") or p.get("aimed", false): continue
		var live := pose.duplicate()
		live.el = float(pose.el) + 6.0 * sin(_time * 0.11)
		if pose.has("az"): live.az = float(pose.az) + 12.0 * sin(_time * 0.07)
		if pose.has("dome"): live.dome = live.az
		for node: Node3D in p.nodes: _pose(node, p.stage, live)

## What the civil date decides: which telescopes stand yet, and the snow line, through a site's twelve monthly heights.
func season(jd: float) -> void:
	for p: Dictionary in parts:
		if is_finite(p.from): for node: Node3D in p.nodes: node.visible = jd > EarthFrame.J2000 + (float(p.from) - 2000.0) * 365.25
	var line := 1.0e9
	if not _snow.is_empty():
		var m := fposmod((jd - 2451544.5) / 365.2425, 1.0) * 12.0 - 0.5
		var i := floori(m)
		line = lerpf(_snow[posmod(i, 12)], _snow[posmod(i + 1, 12)], m - i)
	if line == _snow_line: return
	_snow_line = line
	_mat.set_shader_parameter("uSnowLine", line)

# Roads, woods, snow and stones: what a site's "cover" row asks for, and nothing for the rest.
func _cover(d: Dictionary) -> void:
	var c: Dictionary = d.get("cover", {})
	_snow = c.get("snow", [])
	_mat.set_shader_parameter("uSnowPatch", c.get("patch", 240.0))
	_mat.set_shader_parameter("uSnowCalm", 0.6)
	_mat.set_shader_parameter("uContrast", c.get("contrast", 1.0))
	var t: Dictionary = c.get("tracks", {})
	_mat.set_shader_parameter("uTrackHalf", t.get("half", 0.0))
	if not t.is_empty():
		_mat.set_shader_parameter("uTrack", _lin(t.colour))
		_mat.set_shader_parameter("uTrackMap", _track_map(t, d))
	var w: Dictionary = c.get("wood", {})
	_mat.set_shader_parameter("uWoodHalf", w.get("half", 0.0))
	if not w.is_empty():
		var map := _wood_map(w, d, c.get("tracks", {}))
		var im := map.duplicate() as Image
		im.generate_mipmaps()
		_mat.set_shader_parameter("uWood", _lin(w.colour))
		_mat.set_shader_parameter("uWoodFoot", w.get("foot", -1.0e6))
		_mat.set_shader_parameter("uWoodMap", ImageTexture.create_from_image(im))
		group.add_child(_wood(w, d, map))
	if c.has("stones"): group.add_child(_stones(c.stones, d))
	for row: Array in c.get("plants", []): group.add_child(_plants(row, d))
	var u: Dictionary = c.get("close", {})
	_mat.set_shader_parameter("uStones", u.get("stones", 0.0))
	_mat.set_shader_parameter("uStoneSize", u.get("size", 0.4))
	_mat.set_shader_parameter("uStoneA", _lin(u.get("a", 0x808080)))
	_mat.set_shader_parameter("uStoneB", _lin(u.get("b", 0x808080)))
	_mat.set_shader_parameter("uTufts", u.get("tufts", 0.0))
	_mat.set_shader_parameter("uTuft", _lin(u.get("tuft", 0x808080)))
	_mat.set_shader_parameter("uRipple", u.get("ripple", 0.0))
	var az := deg_to_rad(float(u.get("downwind", 0.0)))
	_mat.set_shader_parameter("uRippleDir", Vector2(sin(az), cos(az)))
	_mat.set_shader_parameter("uRows", 1.0 if u.get("rows", false) else 0.0)

static func _dab(img: Image, half: float, e: float, n: float, wide: float, v: float) -> void:
	var px := img.get_width() / (2.0 * half)
	var s := maxi(roundi(wide * px), 1)
	img.fill_rect(Rect2i(roundi((e + half) * px - s * 0.5), roundi((n + half) * px - s * 0.5), s, s), Color(v, v, v))

# Roads as [e, n] polylines and a cleared pad under each antenna, painted once.
func _track_map(t: Dictionary, d: Dictionary) -> Texture2D:
	var half: float = t.half
	var img := Image.create_empty(4096 if half > 1500.0 else 2048, 4096 if half > 1500.0 else 2048, false, Image.FORMAT_L8)
	for q: Array in t.get("clear", []): _dab_disc(img, half, q[0], q[1], q[2], q[3])
	for p: Dictionary in d.parts:
		for q: Array in p.get("at", []): _dab_disc(img, half, q[0], q[1], 9.0, 0.8)
	for line: Array in t.lines:
		for i in line.size() - 1:
			var a := Vector2(line[i][0], line[i][1]); var b := Vector2(line[i + 1][0], line[i + 1][1])
			var steps := ceili(a.distance_to(b) / 2.0)
			for k in steps + 1:
				var q := a.lerp(b, k / float(maxi(steps, 1)))
				_dab(img, half, q.x, q.y, t.width, 1.0)
	# The dabs are square: down and up again rounds their corners off.
	var px := img.get_width()
	img.resize(px / 4, px / 4, Image.INTERPOLATE_TRILINEAR)
	img.resize(px / 2, px / 2, Image.INTERPOLATE_CUBIC)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _dab_disc(img: Image, half: float, e: float, n: float, r: float, v: float) -> void:
	var step := maxf(2.0 * half / img.get_width(), 1.0)
	var y := -r
	while y <= r:
		var x := sqrt(maxf(r * r - y * y, 0.0))
		var px := img.get_width() / (2.0 * half)
		img.fill_rect(Rect2i(roundi((e - x + half) * px), roundi((n + y + half) * px), maxi(roundi(2.0 * x * px), 1), maxi(ceili(step * px), 1)), Color(v, v, v))
		y += step

# Where trees stand: noise at the wood's cover, cleared round the buildings, the roads and the view.
func _wood_map(w: Dictionary, d: Dictionary, t: Dictionary) -> Image:
	var half: float = w.half
	var px := 512
	var noise := FastNoiseLite.new()
	noise.seed = absi(hash(key)) % 9999
	noise.frequency = 2.0 * half / px / float(w.get("clump", 320.0))
	noise.fractal_octaves = 3
	var img := noise.get_image(px, px)
	img.convert(Image.FORMAT_L8)
	var raw := img.get_data()
	var ranked := raw.duplicate()
	ranked.sort()
	var cut := ranked[int((ranked.size() - 1) * (1.0 - float(w.cover)))]
	for i in raw.size(): raw[i] = 255 if raw[i] > cut else 0
	img = Image.create_from_data(px, px, false, Image.FORMAT_L8, raw)
	for line: Array in t.get("lines", []):
		for i in line.size() - 1:
			var a := Vector2(line[i][0], line[i][1]); var b := Vector2(line[i + 1][0], line[i + 1][1])
			for k in ceili(a.distance_to(b) / 10.0) + 1:
				var q := a.move_toward(b, k * 10.0)
				_dab(img, half, q.x, q.y, maxf(float(t.width) + 8.0, 2.0 * half / px), 0.0)
	for fl: Array in d.flats:
		if fl.size() > 7 and fl[3] > 4.0 * fl[2]:
			var along := Vector2(sin(fl[4]), cos(fl[4]))
			for k in ceili(2.0 * fl[3] / 20.0) + 1:
				var q := Vector2(fl[0], fl[1]) + along * (k * 20.0 - float(fl[3]))
				_dab(img, half, q.x, q.y, w.get("lane", 130.0), 0.0)
		else: _dab_disc(img, half, fl[0], fl[1], maxf(fl[2], fl[3]) + float(w.get("clear", 14.0)), 0.0)
	# A clear line from the eye to what it came to see.
	var eye := Vector2(d.view.e, d.view.n)
	for k in 12:
		var q := eye.lerp(Vector2(d.orbit.e, d.orbit.n), k / 11.0)
		_dab_disc(img, half, q.x, q.y, w.get("glade", 12.0), 0.0)
	return img

func _wood(w: Dictionary, d: Dictionary, map: Image) -> Node3D:
	var root := Node3D.new()
	root.name = "wood"
	var rng := RandomNumberGenerator.new()
	rng.seed = 7741
	var half: float = w.half
	var px := map.get_width() / (2.0 * half)
	var reach: float = w.reach
	var mid := Vector2(d.orbit.e, d.orbit.n)
	var top: float = GROUNDS[d.ground][4]
	var placed: Array[Transform3D] = []
	for tries in int(w.count) * 3:
		if placed.size() >= int(w.count): break
		var a := rng.randf() * TAU
		var r := 14.0 + pow(rng.randf(), 0.62) * reach
		var e := mid.x + r * cos(a); var n := mid.y + r * sin(a)
		if absf(e) >= half or absf(n) >= half or map.get_pixel(int((e + half) * px), int((n + half) * px)).r < 0.5: continue
		var y := height_at(e, n)
		if y > top - 60.0 * rng.randf(): continue
		var s := rng.randf_range(w.size[0], w.size[1])
		placed.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.85, 1.2), s)), _at(e, y - 0.4, n)))
	var mesh := _wood_mesh(w.kind)
	for i in 2:
		var tm := ShaderMaterial.new()
		tm.shader = TREE
		tm.set_shader_parameter("uAlbedo", _lin(0x5a4a3a if i == 0 else int(w.leaf)))
		mesh.surface_set_material(i, tm)
		_tree_mats.append(tm)
	root.add_child(_scatter(mesh, placed))
	return root

func _scatter(mesh: Mesh, placed: Array[Transform3D]) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = placed.size()
	for i in placed.size(): mm.set_instance_transform(i, placed[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-6000, -500, -6000), Vector3(12000, 7000, 12000))
	return mi

## A trunk and its crown, two surfaces: a fir to the ground, a pine bare to two thirds, an oak, a fan palm.
static func _wood_mesh(kind: String) -> ArrayMesh:
	if kind == "palm": return _palm_mesh()
	if kind == "forest": return _forest_mesh()
	var trunk := SurfaceTool.new()
	trunk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crown := SurfaceTool.new()
	crown.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stem := CylinderMesh.new()
	stem.bottom_radius = 0.28; stem.top_radius = 0.14; stem.height = 13.0 if kind == "pine" else 5.0
	stem.radial_segments = 4; stem.rings = 0; stem.cap_top = false; stem.cap_bottom = false
	# Conifers go in as clumps of four, at a wood's real spacing for a quarter of the instances.
	var stands: Array = [Vector3.ZERO] if kind == "broad" else [Vector3.ZERO, Vector3(5.6, 0.0, 2.4), Vector3(-2.2, 0.0, 6.1), Vector3(-4.3, 0.0, -4.8)]
	for i in stands.size(): trunk.append_from(stem, 0, Transform3D(Basis(), stands[i] + Vector3(0.0, stem.height * 0.5, 0.0)))
	if kind == "broad":
		for b: Array in [[Vector3(0.0, 7.2, 0.0), 4.6], [Vector3(2.4, 5.8, 1.2), 3.2], [Vector3(-2.1, 6.0, -1.5), 3.4]]:
			var s := SphereMesh.new()
			s.radius = b[1]; s.height = float(b[1]) * 1.7; s.radial_segments = 8; s.rings = 4
			crown.append_from(s, 0, Transform3D(Basis(), b[0]))
	else:
		# [foot of the tier, its radius, its height]
		for t: Array in [[1.2, 2.5, 5.5], [4.6, 2.1, 5.4], [8.2, 1.6, 5.0], [11.6, 1.0, 4.8]] if kind == "fir" else [[9.0, 2.6, 4.0], [11.2, 2.9, 4.4], [13.6, 2.2, 4.4]]:
			var c := CylinderMesh.new()
			c.top_radius = 0.1; c.bottom_radius = t[1]; c.height = t[2]; c.radial_segments = 6; c.rings = 0; c.cap_top = false; c.cap_bottom = false
			for i in stands.size():
				var tall: float = [1.0, 0.82, 0.93, 0.7][i]
				crown.append_from(c, 0, Transform3D(Basis(Vector3.UP, t[0] + i).scaled(Vector3(1.0, tall, 1.0)), stands[i] + Vector3(0.0, (t[0] + t[2] * 0.5) * tall, 0.0)))
	return crown.commit(trunk.commit()) as ArrayMesh

## A rainforest tree: a bare bole and a crown of ragged leaf masses, no two sides alike.
static func _forest_mesh() -> ArrayMesh:
	var trunk := SurfaceTool.new()
	trunk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stem := CylinderMesh.new()
	stem.bottom_radius = 0.42; stem.top_radius = 0.2; stem.height = 10.0
	stem.radial_segments = 6; stem.rings = 0; stem.cap_top = false; stem.cap_bottom = false
	trunk.append_from(stem, 0, Transform3D(Basis(), Vector3(0.0, 5.0, 0.0)))
	var crown := SurfaceTool.new()
	crown.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 58
	# Leaves as loose flat tufts over the masses: light gets between them, and the outline is broken. The low ones
	# are the cocoa itself, grown under taller shade trees.
	for m: Array in [[Vector3(2.4, 2.3, 0.6), 2.5], [Vector3(-1.6, 2.1, 2.0), 2.3], [Vector3(-1.2, 2.5, -2.2), 2.6],
		[Vector3(0.0, 10.6, 0.0), 3.4], [Vector3(2.7, 9.0, 1.1), 2.5], [Vector3(-2.4, 9.3, -1.5), 2.7], [Vector3(-0.8, 8.2, 2.6), 2.2], [Vector3(1.0, 8.1, -2.7), 2.2]]:
		for i in 46:
			var up := rng.randf_range(-0.45, 1.0)
			var a := rng.randf() * TAU
			var dir := Vector3(cos(a) * sqrt(1.0 - up * up), up, sin(a) * sqrt(1.0 - up * up))
			var at: Vector3 = m[0] + dir * float(m[1]) * Vector3(1.0, 0.72, 1.0) * rng.randf_range(0.72, 1.05)
			var u := dir.cross(Vector3(rng.randf() - 0.5, 1.0, rng.randf() - 0.5)).normalized() * rng.randf_range(0.55, 1.1)
			var v := (dir.cross(u).normalized() + dir * rng.randf_range(-0.3, 0.5)).normalized() * rng.randf_range(0.5, 1.0)
			# Shaded as the mass is, darker below.
			crown.set_normal((dir + Vector3.UP * 0.55).normalized())
			for q: Vector3 in [at - u, at + v, at + u, at - u, at + u, at - v, at + u, at + v, at - u, at - v, at + u, at - u]: crown.add_vertex(q)
	return crown.commit(trunk.commit()) as ArrayMesh

static func _palm_mesh() -> ArrayMesh:
	var trunk := SurfaceTool.new()
	trunk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stem := CylinderMesh.new()
	stem.bottom_radius = 0.16; stem.top_radius = 0.10; stem.height = 9.0
	stem.radial_segments = 6; stem.rings = 0; stem.cap_top = false; stem.cap_bottom = false
	trunk.append_from(stem, 0, Transform3D(Basis(), Vector3(0.0, 4.5, 0.0)))
	var crown := SurfaceTool.new()
	crown.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	# Fans of leaf on stalks, all round: blades from one point, spread in a plane that faces outward.
	for i in 26:
		var up := rng.randf_range(-0.55, 0.95)
		var out := Vector3(cos(i * 2.4), 0.0, sin(i * 2.4))
		var dir := (out * sqrt(1.0 - up * up) + Vector3.UP * up).normalized()
		var root := Vector3(0.0, 9.1, 0.0) + dir * 0.75
		var side := dir.cross(Vector3.UP).normalized()
		for j in 7:
			var a := (j - 3) * 0.32
			var tip := root + (dir * cos(a) + side * sin(a)) * rng.randf_range(0.8, 1.05) + Vector3.DOWN * 0.15
			var w := (side * cos(a) - dir * sin(a)) * 0.07
			var tris: Array[Vector3] = [root - w, root + w, tip]
			crown.set_normal((dir * 0.5 + Vector3.UP * 0.7).normalized())
			for v: Vector3 in tris: crown.add_vertex(v)
			for q in range(2, -1, -1): crown.add_vertex(tris[q])
	return crown.commit(trunk.commit()) as ArrayMesh

## Stones by the thousand near the view, fewer and larger farther out: [count, largest, m].
func _stones(row: Array, d: Dictionary) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 911
	var eye := Vector2(d.view.e, d.view.n)
	var placed: Array[Transform3D] = []
	for i in int(row[0]):
		var a := rng.randf() * TAU
		var r := 2.5 + 260.0 * pow(rng.randf(), 2.2)
		var e := eye.x + r * cos(a); var n := eye.y + r * sin(a)
		# A power law of sizes: many pebbles, few boulders.
		var s: float = minf(0.05 * pow(1.0 - rng.randf() * 0.995, -0.55), row[1]) * (1.0 + r / 90.0)
		var y := height_at(e, n)
		placed.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.7, s * rng.randf_range(0.7, 1.2))), _at(e, y, n)))
	var tm := ShaderMaterial.new()
	tm.shader = TREE
	var g: Array = GROUNDS[d.ground]
	tm.set_shader_parameter("uAlbedo", _lin(int(g[0])).lerp(_lin(int(g[1])), 0.4) * 0.85)
	_tree_mats.append(tm)
	var mi := _scatter(_stone_mesh(), placed)
	mi.name = "stones"
	mi.material_override = tm
	return mi

## SiteRocks' rock with its faces left flat and its outline knocked about: broken, not water-worn.
static func _stone_mesh() -> Mesh:
	var faces := SiteRocks._rock_mesh(1).get_faces()
	for i in faces.size():
		var v := faces[i].snapped(Vector3.ONE * 0.001)
		faces[i] = v * (0.78 + 0.4 * fposmod(sin(v.x * 12.9 + v.y * 78.2 + v.z * 37.7) * 437.5, 1.0))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, faces.size(), 3):
		st.set_normal((faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).normalized())
		for k in 3: st.add_vertex(faces[i + k])
	return st.commit()

## Low plants round the view: [kind, count, reach m, smallest, largest, colour].
func _plants(row: Array, d: Dictionary) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4409 + hash(row[0])
	var eye := Vector2(d.view.e, d.view.n)
	var placed: Array[Transform3D] = []
	for i in int(row[1]):
		var a := rng.randf() * TAU
		var r := 1.6 + float(row[2]) * pow(rng.randf(), 0.75)
		var e := eye.x + r * cos(a); var n := eye.y + r * sin(a)
		# Clear of the buildings' aprons.
		var on_pad := false
		for q: Array in d.get("cover", {}).get("bare", []): on_pad = on_pad or Vector2(e - q[0], n - q[1]).length() < q[2]
		if on_pad: continue
		var s := rng.randf_range(row[3], row[4])
		placed.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.75, 1.15), s)), _at(e, height_at(e, n), n)))
	var tm := ShaderMaterial.new()
	tm.shader = TREE
	tm.set_shader_parameter("uAlbedo", _lin(int(row[5])))
	_tree_mats.append(tm)
	var mi := _scatter(_plant_mesh(row[0]), placed)
	mi.name = String(row[0])
	mi.material_override = tm
	return mi

## "sage": a round grey bush 1 m across. "grass": a tuft of blades 0.4 m high.
static func _plant_mesh(kind: String) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	# A bush is small leaves over a rough dome, gaps and all.
	for i in 150 if kind == "sage" else 0:
		var a := rng.randf() * TAU
		var up := pow(rng.randf(), 0.8)
		var r := sqrt(1.0 - up * up)
		var dir := Vector3(cos(a) * r, up, sin(a) * r)
		var at := Vector3(dir.x * 0.5, 0.04 + dir.y * 0.52, dir.z * 0.5) * rng.randf_range(0.72, 1.12)
		var u := dir.cross(Vector3(rng.randf() - 0.5, 1.3, rng.randf() - 0.5)).normalized() * rng.randf_range(0.03, 0.06)
		var v := (dir + Vector3.UP * 0.6).normalized() * rng.randf_range(0.07, 0.13)
		st.set_normal((dir + Vector3.UP * 0.5).normalized())
		for q: Vector3 in [at - u, at + u, at + v, at + v, at + u, at - u]: st.add_vertex(q)
	for i in 0 if kind == "sage" else 13:
		var a := rng.randf() * TAU
		var out := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-out.z, 0.0, out.x)
		var lean := rng.randf_range(0.1, 1.0)
		var foot := out * 0.1 * rng.randf()
		var tip := foot + out * 0.17 * lean + Vector3.UP * rng.randf_range(0.2, 0.42)
		var tris: Array[Vector3] = [foot - side * 0.012, foot + side * 0.012, tip]
		# Lit as the ground is, from above, and a little by which way it leans.
		st.set_normal((Vector3.UP * 0.8 + out * 0.55 * lean).normalized())
		for v: Vector3 in tris: st.add_vertex(v)
		for k in range(tris.size() - 1, -1, -1): st.add_vertex(tris[k])
	return st.commit()

## The sky pass's light for the terrain, after LocalView.update.
## `night`: how bright the sky's own glow is drawn after dark, linear.
func light(sun_l: Vector3, eye: float, night := 0.0) -> void:
	var glow := Vector3(0.95, 0.98, 1.05) * night
	_mat.set_shader_parameter("uNightSky", glow)
	_mat.set_shader_parameter("uSunDir", sun_l)
	_mat.set_shader_parameter("uEye", eye)
	_lamps.light(sun_l.y)
	for p: Dictionary in parts:
		if String(p.stage).begins_with("ecl_"): _coelostat(p.nodes[0], String(p.stage), sun_l)
	var gm := local.ground_mat
	for p in ["uHaze", "uDensity", "uScaleH", "uHasAir", "uSkyI"]:
		_mat.set_shader_parameter(p, gm.get_shader_parameter(p))
	for t: ShaderMaterial in _tree_mats:
		t.set_shader_parameter("uSkyI", gm.get_shader_parameter("uSkyI"))
		t.set_shader_parameter("uSunY", sun_l.y)
		t.set_shader_parameter("uNightSky", glow)

## Moonlight on the buildings and the ground: `to_moon` in the site's axes, `level` its energy, none at 0.
func moonlight(to_moon: Vector3, level: float) -> void:
	if level < 1e-4 or to_moon.y < 0.02:
		if _moon != null: _moon.visible = false
		return
	if _moon == null:
		_moon = DirectionalLight3D.new()
		_moon.light_color = Color(0.86, 0.91, 1.0)
		_moon.light_specular = 0.3
		_moon.shadow_enabled = true
		_moon.directional_shadow_max_distance = 600.0
		_moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		_moon.light_cull_mask = local.sun.light_cull_mask
		_moon.layers = local.sun.layers
		local.root.add_child(_moon)
	_moon.visible = true
	_moon.light_energy = level
	_moon.basis = Basis.looking_at(-to_moon, Vector3.UP if absf(to_moon.y) < 0.99 else Vector3.RIGHT)

## Hedgerow oaks and the conifers round the Lovell, as one instanced mesh each.
func _trees(d: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "trees"
	var rng := RandomNumberGenerator.new()
	rng.seed = 5361
	var flats: Array = d.flats
	var kinds := [_tree_mesh(false), _tree_mesh(true)]
	_tree_mats.clear()
	for k in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = kinds[k]
		var placed := []
		var tries := 0
		while placed.size() < 700 and tries < 6000:
			tries += 1
			# Clumped: a wood's centre, then a tree near it.
			var a := rng.randf() * TAU
			# Beyond the film camera's circle.
			var r := 250.0 + pow(rng.randf(), 1.4) * 1500.0
			var e := r * cos(a) + 45.0 * rng.randfn()
			var n := r * sin(a) + 45.0 * rng.randfn()
			if fmod(absf(e * 0.013) + 0.6 * sin(n * 0.009), 2.0) > 1.15: continue
			var clear := true
			for fl: Array in flats:
				if Vector2(e - float(fl[0]), n - float(fl[1])).length() < float(fl[2]) + 18.0: clear = false
			if not clear: continue
			var s := rng.randf_range(0.65, 1.1)
			var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.25), s)), _at(e, height_at(e, n), n))
			placed.append(t)
		mm.instance_count = placed.size()
		for i in placed.size(): mm.set_instance_transform(i, placed[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var tm := ShaderMaterial.new()
		tm.shader = TREE
		tm.set_shader_parameter("uAlbedo", Vector3(0.12, 0.18, 0.1) if k == 1 else Vector3(0.17, 0.23, 0.1))
		mi.material_override = tm
		_tree_mats.append(tm)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-4000, -500, -4000), Vector3(8000, 3000, 8000))
		root.add_child(mi)
	return root

static func _tree_mesh(conifer: bool) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if conifer:
		# Tiers of cone, a pine's stepped outline.
		for t in 4:
			var c := CylinderMesh.new()
			var k := 1.0 - t * 0.22
			c.top_radius = 0.15; c.bottom_radius = 4.0 * k; c.height = 7.5 * k; c.radial_segments = 8; c.rings = 1
			st.append_from(c, 0, Transform3D(Basis(), Vector3(0.0, 3.0 + t * 4.4 + c.height * 0.5, 0.0)))
	else:
		# Three overlapping crowns, an oak's lumpy one.
		for b: Array in [[Vector3(0.0, 9.0, 0.0), 6.0], [Vector3(3.2, 7.0, 1.4), 4.2], [Vector3(-2.8, 7.4, -1.8), 4.4]]:
			var s := SphereMesh.new()
			s.radius = b[1]; s.height = float(b[1]) * 1.7; s.radial_segments = 8; s.rings = 4
			st.append_from(s, 0, Transform3D(Basis(), b[0]))
	return st.commit()
