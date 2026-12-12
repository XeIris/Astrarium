class_name SiteRocks
extends RefCounted

# The rocks about a site on a lifeless dry world, drawn only: Golombek & Rapp's (1997) model of the rocks at the
# Viking sites and their terrestrial analogues, the cumulative fractional area covered by rocks of diameter D or
# more F(D) = k e^(−q D) with q = 1.79 + 0.152/k, k the area all of them cover. Scattered on the drawn ground's
# triangles about the site's middle, part-buried, an angular fractured mesh in many rotations, proportions and
# per-instance 3D procedural strata/fractures/dust.
# Contact is the grid's: a gear or a wheel does not meet them. docs/physics/surface.md#the-ground-close-up.

const ROCK_SHADER := preload("res://shaders/surface/rock.gdshader")

## k by world. Mars: the modal 8% of Golombek & Rapp (Viking 1 without its outcrops). The Moon and Titan are
## estimates: a mare's coarse fragments cover a few per cent (Shoemaker & Morris 1970 found the Surveyor sites
## alike), and Huygens landed among rounded cobbles of up to about 15 cm. Other dry worlds: 5%.
const K := {"Mars": 0.08, "Moon": 0.03, "Titan": 0.05}
const K_DEFAULT := 0.05
## The smallest rock drawn grows from INNER_D at the eye to OUTER_D at OUTER_M, in BANDS steps, as smaller ones
## fall under a pixel; the field thins to nothing over its outer third, so it has no edge. At most MAX rocks.
const INNER_D := 0.15
const BANDS := 6
const OUTER_M := 220.0
const OUTER_D := 0.6
const D_MAX := 4.0
const MAX := 14000
const SHOWN_M := 700.0
# Past this range (> REFRESH_M + 50 m so moving cannot bring a far-LOD cell close before rebuild),
# rocks use the 80-face LOD mesh without shadow casting.
const NEAR_LOD_M := 95.0

## The model's cumulative count per square metre from `d_min` up, on a log grid of diameters to D_MAX:
## [diameters, counts], each count the rocks between d_min and that diameter, −dF/dD over a rock's area πD²/4.
static func table(k: float, d_min: float, d_max := D_MAX) -> Array:
	var q := 1.79 + 0.152 / k
	var steps := 240
	var r := pow(d_max / d_min, 1.0 / steps)
	var ds := PackedFloat64Array(); var cum := PackedFloat64Array()
	var acc := 0.0
	var d := d_min
	for i in steps:
		var d1 := d * r
		var dm := sqrt(d * d1)
		acc += k * q * exp(-q * dm) / (PI * dm * dm / 4.0) * (d1 - d)
		ds.append(d1); cum.append(acc)
		d = d1
	return [ds, cum]

## Rocks per square metre larger than `d_min`.
static func density(k: float, d_min: float) -> float:
	var t := table(k, d_min)
	return (t[1] as PackedFloat64Array)[-1]

## Cells of CELL_M a side draw each size class's rocks from a seed of its own, so a rock is where and what it was
## whenever the field is laid out again and however near the eye has come; the field follows the eye once it has
## moved REFRESH_M, and waits while it is too high to see any.
const CELL_M := 25.0
const REFRESH_M := 40.0
## How many classes' worth of cells are kept once laid.
const KEPT := 4000

var node: MultiMeshInstance3D
var far_node: MultiMeshInstance3D
var material: ShaderMaterial
var _relief: SurfaceRelief
var _patch_y := 0.0
var _classes := []
var _centre := Vector2(INF, INF)
## (cell, class) -> [the instances' buffer, each one's roll against thinning out].
var _laid := {}

## The rocks for a site, a MultiMeshInstance3D in its frame (x west, y up, z north), or null where none lie. `colour`
## is linear.
static func build(b: Body, relief: SurfaceRelief, patch_y: float, colour: Vector3, biota: float) -> SiteRocks:
	if biota > 0.1 or relief.grids.is_empty(): return null
	var r := SiteRocks.new()
	r._relief = relief
	r._patch_y = patch_y
	r._classes = classes(float(K.get(b.name, K_DEFAULT)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _rock_mesh(2)
	r.node = MultiMeshInstance3D.new()
	r.node.name = "rocks"
	r.node.multimesh = mm
	r.material = ShaderMaterial.new()
	r.material.shader = ROCK_SHADER
	r.material.set_shader_parameter("uRockA", colour)
	r.material.set_shader_parameter("uRockB", colour * 0.72)
	r.material.set_shader_parameter("uSoil", colour * 1.15)
	r.node.material_override = r.material
	r.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	r.node.visibility_range_end = SHOWN_M
	var mm_far := MultiMesh.new()
	mm_far.transform_format = MultiMesh.TRANSFORM_3D
	mm_far.use_colors = true
	mm_far.use_custom_data = true
	mm_far.mesh = _rock_mesh(1)
	r.far_node = MultiMeshInstance3D.new()
	r.far_node.name = "rocks_far"
	r.far_node.multimesh = mm_far
	r.far_node.material_override = r.material
	r.far_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.far_node.visibility_range_end = SHOWN_M
	r.node.add_child(r.far_node)
	r.follow(0.0, 0.0, 0.0)
	return r

## The smallest diameter drawn in band `i`, m, and so the least of its size class.
static func band_d(i: int) -> float:
	return lerpf(INNER_D, OUTER_D, float(i) / float(BANDS - 1))

## The size classes, smallest first: each a [diameters, counts] table of the rocks from its band's least diameter to
## the next band's.
static func classes(k: float) -> Array:
	var out := []
	for i in BANDS: out.append(table(k, band_d(i), band_d(i + 1) if i + 1 < BANDS else D_MAX))
	return out

## A cell's rocks of one class: [east, north, its three sizes, yaw, tilt, shade, its roll against thinning out, its
## diameter].
static func cell_rocks(seed_: int, ci: int, cj: int, which: int, tab: Array) -> Array:
	var ds: PackedFloat64Array = tab[0]
	var cum: PackedFloat64Array = tab[1]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_, ci, cj, which, 977])
	# The cell's count: its expectation, its fraction drawn.
	var want := cum[-1] * CELL_M * CELL_M
	var count := int(want) + (1 if rng.randf() < want - floorf(want) else 0)
	var out := []
	for i in count:
		var pe := (ci + rng.randf()) * CELL_M
		var pn := (cj + rng.randf()) * CELL_M
		var d := ds[mini(cum.bsearch(rng.randf() * cum[-1]), ds.size() - 1)]
		var sx := d * rng.randf_range(0.75, 1.25)
		var sz := d * rng.randf_range(0.68, 1.15)
		var sy := d * rng.randf_range(0.38, 0.72)
		out.append([pe, pn, sx, sy, sz, rng.randf() * TAU, rng.randf_range(-0.35, 0.35), rng.randf_range(0.68, 1.12), rng.randf(), d])
	return out

## The diameters, m, of the rocks of `d_min` or more within `radius` of (east, north), as they are drawn. Cells are
## kept in `cache`.
static func near(relief: SurfaceRelief, body_name: String, e: float, n: float, radius: float, d_min: float, cache: Dictionary) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	if not cache.has("classes"): cache.classes = classes(float(K.get(body_name, K_DEFAULT)))
	for cj in range(int(floor((n - radius) / CELL_M)), int(floor((n + radius) / CELL_M)) + 1):
		for ci in range(int(floor((e - radius) / CELL_M)), int(floor((e + radius) / CELL_M)) + 1):
			for which in BANDS:
				if which + 1 < BANDS and band_d(which + 1) <= d_min: continue
				var key := Vector3i(ci, cj, which)
				if not cache.has(key): cache[key] = cell_rocks(relief.seed, ci, cj, which, cache.classes[which])
				for rock: Array in cache[key]:
					if float(rock[9]) >= d_min and Vector2(float(rock[0]) - e, float(rock[1]) - n).length() <= radius: out.append(rock[9])
	return out

## Lay the field out about (east, north), m, the eye `over` m above the ground there, if it has moved far enough.
func follow(e: float, n: float, over: float) -> void:
	var at := Vector2(e, n)
	if over > SHOWN_M or at.distance_to(_centre) < REFRESH_M: return
	_centre = at
	if _laid.size() > KEPT: _laid.clear()
	var buf_near := PackedFloat32Array()
	var buf_far := PackedFloat32Array()
	var reach := int(ceil(OUTER_M / CELL_M))
	var ci := int(floor(e / CELL_M)); var cj := int(floor(n / CELL_M))
	for dj in range(-reach, reach + 1):
		for di in range(-reach, reach + 1):
			var mid := (Vector2(ci + di, cj + dj) + Vector2(0.5, 0.5)) * CELL_M
			var dist := mid.distance_to(at)
			if dist > OUTER_M: continue
			var keep := 1.0 - smoothstep(OUTER_M * 0.65, OUTER_M, dist)
			var is_near := dist <= NEAR_LOD_M
			# The nearer the eye, the smaller the classes drawn with the larger.
			for which in range(mini(int(dist / OUTER_M * BANDS), BANDS - 1), BANDS):
				var key := Vector3i(ci + di, cj + dj, which)
				if not _laid.has(key): _laid[key] = _lay(key)
				var made: Array = _laid[key]
				var rows: PackedFloat32Array = made[0]
				var rolls: PackedFloat32Array = made[1]
				if buf_near.size() + buf_far.size() + rows.size() > MAX * ROW: continue
				if keep >= 1.0:
					if is_near: buf_near.append_array(rows)
					else: buf_far.append_array(rows)
					continue
				for i in rolls.size():
					if rolls[i] <= keep:
						var sl := rows.slice(i * ROW, (i + 1) * ROW)
						if is_near: buf_near.append_array(sl)
						else: buf_far.append_array(sl)
	var mm := node.multimesh
	mm.instance_count = buf_near.size() / ROW
	if not buf_near.is_empty(): mm.buffer = buf_near
	var mm_far := far_node.multimesh
	mm_far.instance_count = buf_far.size() / ROW
	if not buf_far.is_empty(): mm_far.buffer = buf_far

## An instance's row in a MultiMesh's buffer: 12 floats transform + 4 colour + 4 custom data.
const ROW := 20

func _lay(key: Vector3i) -> Array:
	var rows := PackedFloat32Array()
	var rolls := PackedFloat32Array()
	var idx := 0
	for rock: Array in cell_rocks(_relief.seed, key.x, key.y, key.z, _classes[key.z]):
		var pe: float = rock[0]; var pn: float = rock[1]
		var g := SiteScene.drawn_height(_relief.grids, pe, pn, _patch_y, _relief.radius_m, false)
		# Heights are over the sea where there is one.
		if is_nan(g) or (_relief.has_sea and g <= 0.0): continue
		# Rocks are wider than tall, and sit deeply part-buried in the regolith.
		var size := Vector3(rock[2], rock[3], rock[4])
		var roll_a := fposmod(float(rock[5]) * 1.73 + float(idx) * 0.618, 0.5) - 0.25
		var b := Basis(Vector3.UP, rock[5]) * Basis(Vector3.RIGHT, rock[6]) * Basis(Vector3.FORWARD, roll_a) * Basis.from_scale(size * 0.5)
		var y := g + size.y * 0.12
		var shade: float = rock[7]
		# Subtle natural mineral hue variation (cooler dark basalt vs warmer iron-oxide dust).
		var warm := fposmod(float(rock[8]) * 7.31 + float(idx) * 0.37, 1.0) - 0.5
		var cr := shade * (1.0 + 0.08 * warm)
		var cg := shade * (1.0 + 0.02 * warm)
		var cb := shade * (1.0 - 0.09 * warm)
		var sx_seed := fposmod(absf(pe * 0.173 + pn * 0.291), 10.0)
		var sy_seed := fposmod(absf(pn * 0.137 - pe * 0.233), 10.0)
		var dust_bias := lerpf(0.35, 0.90, fposmod(float(rock[5]) * 0.318 + float(rock[8]), 1.0))
		var strata_tilt := (fposmod(float(rock[5]) * 2.13, 1.0) - 0.5) * 1.1
		rows.append_array(PackedFloat32Array([
			b.x.x, b.y.x, b.z.x, -pe,
			b.x.y, b.y.y, b.z.y, y,
			b.x.z, b.y.z, b.z.z, pn,
			cr, cg, cb, 1.0,
			sx_seed, sy_seed, dust_bias, strata_tilt
		]))
		rolls.append(rock[8])
		idx += 1
	return [rows, rolls]

# Fractured angular planetary boulder carved by natural cleavage planes and multi-frequency crags:
# subdiv=2 (162 verts / 320 faces) near the camera, subdiv=1 (42 verts / 80 faces) for distant LOD.
# UV.x stores geometric ridge convexity (for edge wear), UV.y stores normalized height above the
# buried base (for sand-burial collar & contact AO).
static var _cached_meshes := {}
static func _rock_mesh(subdiv := 2) -> ArrayMesh:
	if _cached_meshes.has(subdiv): return _cached_meshes[subdiv]
	var t := (1.0 + sqrt(5.0)) / 2.0
	var v: Array[Vector3] = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t),
		Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var faces := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for i in v.size(): v[i] = v[i].normalized()
	# subdiv=2: 162 verts / 320 faces (near); subdiv=1: 42 verts / 80 faces (far LOD).
	for _sub in subdiv:
		var mids := {}
		var next_f := []
		for tri: Array in faces:
			var m := []
			for k in 3:
				var a: int = tri[k]; var b: int = tri[(k + 1) % 3]
				var key := Vector2i(mini(a, b), maxi(a, b))
				if not mids.has(key):
					mids[key] = v.size()
					v.append(((v[a] + v[b]) * 0.5).normalized())
				m.append(mids[key])
			next_f.append_array([[tri[0], m[0], m[2]], [tri[1], m[1], m[0]], [tri[2], m[2], m[1]], [m[0], m[1], m[2]]])
		faces = next_f
	# Natural cleavage planes (normal, cut distance) that slice crisp angular basalt/sandstone facets.
	var planes := [
		[Vector3(0.74, 0.56, 0.37).normalized(), 0.68],
		[Vector3(-0.68, 0.50, 0.54).normalized(), 0.64],
		[Vector3(0.16, 0.40, -0.90).normalized(), 0.66],
		[Vector3(-0.84, 0.15, -0.52).normalized(), 0.70],
		[Vector3(0.42, 0.87, -0.25).normalized(), 0.62],
		[Vector3(-0.22, 0.28, 0.93).normalized(), 0.72],
		[Vector3(0.88, -0.14, -0.45).normalized(), 0.74],
		[Vector3(-0.18, 0.94, 0.28).normalized(), 0.64],
	]
	var noise := FastNoiseLite.new()
	noise.seed = 4242
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	noise.fractal_octaves = 3
	noise.frequency = 1.65
	var squash := Vector3(1.18, 0.80, 0.92)
	var conv := PackedFloat32Array()
	conv.resize(v.size())
	var y_min := INF
	var y_max := -INF
	for i in v.size():
		var u := v[i]
		var r := 0.98 + 0.26 * noise.get_noise_3d(u.x, u.y, u.z)
		var p := u * r
		var edge_hit := 0.0
		for pl: Array in planes:
			var pn: Vector3 = pl[0]
			var pd: float = pl[1]
			var over := p.dot(pn) - pd
			if over > 0.0:
				p -= pn * (over * 0.90)
				edge_hit += over
		p *= squash
		# Flatten the buried underside so the boulder sits deeply anchored in regolith.
		if p.y < -0.28:
			p.y = -0.28 + (p.y + 0.28) * 0.22
		v[i] = p
		conv[i] = clampf(edge_hit * 2.2 + 0.35 * maxf(noise.get_noise_3d(u.x * 2.1, u.y * 2.1, u.z * 2.1), 0.0), 0.0, 1.0)
		y_min = minf(y_min, p.y)
		y_max = maxf(y_max, p.y)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var span_y := maxf(y_max - y_min, 1e-4)
	# Compute slightly crisper normals by using unshared-ish weighted smoothing: keep indexed smooth mesh,
	# where cleavage planes naturally create crisp specular-free tonal breaks reinforced by the shader's 3D bump.
	for i in v.size():
		var p := v[i]
		var h_norm := clampf((p.y - y_min) / span_y, 0.0, 1.0)
		st.set_uv(Vector2(conv[i], h_norm))
		st.add_vertex(p)
	for tri: Array in faces:
		var a: Vector3 = v[tri[0]]; var b: Vector3 = v[tri[1]]; var c: Vector3 = v[tri[2]]
		if (b - a).cross(c - a).dot(a + b + c) < 0.0:
			st.add_index(tri[0]); st.add_index(tri[1]); st.add_index(tri[2])
		else:
			st.add_index(tri[0]); st.add_index(tri[2]); st.add_index(tri[1])
	st.generate_normals()
	var built := st.commit()
	_cached_meshes[subdiv] = built
	return built
