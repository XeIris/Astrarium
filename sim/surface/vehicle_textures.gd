class_name VehicleTextures
extends RefCounted

# Cached high-resolution procedural + photo-backed PBR materials for surface rovers and rotorcraft.
# Built lazily once per family and cached statically so repeated surface visits allocate zero new
# textures or materials (keeping _soak_check object counts flat).

const PHOTO_GOLD := "res://assets/materials/gold-insulation.png"
const PHOTO_METAL := "res://assets/materials/brushed-metal.png"
const PHOTO_PAINT := "res://assets/materials/painted-skin.png"
const PHOTO_SOLAR := "res://assets/materials/solar-cells.png"

static var _tex_cache := {}
static var _mat_cache := {}

static func _load_photo(path: String) -> Texture2D:
	if _tex_cache.has(path): return _tex_cache[path]
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_tex_cache[path] = t
	return t

# Deterministic tileable height -> normal + roughness + albedo helper (periodic in [0, sz)).
static func _build_pbr_maps(key: String, sz: int, generator: Callable) -> Dictionary:
	if _tex_cache.has(key): return _tex_cache[key]
	var h := PackedFloat32Array()
	h.resize(sz * sz)
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rgh := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var nrm := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var out_meta := {"norm_scale": 1.0}
	generator.call(sz, h, alb, rgh, out_meta)
	var ns: float = float(out_meta.norm_scale)
	for y in sz:
		var ym := (y + sz - 1) % sz
		var yp := (y + 1) % sz
		for x in sz:
			var xm := (x + sz - 1) % sz
			var xp := (x + 1) % sz
			var dx := (h[y * sz + xp] - h[y * sz + xm]) * ns
			var dy := (h[yp * sz + x] - h[ym * sz + x]) * ns
			var n := Vector3(-dx, -dy, 1.0).normalized()
			nrm.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 1.0))
	alb.generate_mipmaps()
	rgh.generate_mipmaps()
	nrm.generate_mipmaps()
	var pack := {
		"albedo": ImageTexture.create_from_image(alb),
		"rough": ImageTexture.create_from_image(rgh),
		"normal": ImageTexture.create_from_image(nrm),
	}
	_tex_cache[key] = pack
	return pack

static func _noise_2d(seed_: int, freq: float, octaves := 3) -> FastNoiseLite:
	var fn := FastNoiseLite.new()
	fn.seed = seed_
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.fractal_type = FastNoiseLite.FRACTAL_FBM
	fn.fractal_octaves = octaves
	fn.frequency = freq
	return fn

static func _periodic_noise(fn: FastNoiseLite, u: float, v: float, r: float) -> float:
	# Sample on a 4D-approximated torus via 3D periodic coordinates so tiles wrap seamlessly.
	var a := u * TAU
	var b := v * TAU
	return fn.get_noise_3d(cos(a) * r + 0.35 * cos(b) * r, sin(a) * r + 0.35 * sin(b) * r, sin(b) * r - cos(b) * r * 0.5)

## Cached PBR StandardMaterial3D by semantic finish name.
static func get_mat(kind: String) -> StandardMaterial3D:
	if _mat_cache.has(kind): return _mat_cache[kind]
	var m := StandardMaterial3D.new()
	m.resource_name = "veh_" + kind
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	m.uv1_triplanar = true
	match kind:
		"kapton_gold":
			var maps := _build_pbr_maps("kapton_crinkle", 256, _gen_kapton)
			var photo := _load_photo(PHOTO_GOLD)
			m.albedo_texture = photo if photo != null else maps.albedo
			m.albedo_color = Color(1.0, 0.96, 0.88) if photo != null else Color.WHITE
			m.normal_enabled = true
			m.normal_texture = maps.normal
			m.normal_scale = 1.35
			m.roughness_texture = maps.rough
			m.roughness = 0.42
			m.metallic = 0.52
			m.uv1_scale = Vector3.ONE * 2.2
		"kapton_copper":
			var maps := _build_pbr_maps("kapton_crinkle", 256, _gen_kapton)
			m.albedo_texture = maps.albedo
			m.albedo_color = Color(0.92, 0.55, 0.30)
			m.normal_enabled = true
			m.normal_texture = maps.normal
			m.normal_scale = 1.15
			m.roughness_texture = maps.rough
			m.roughness = 0.44
			m.metallic = 0.48
			m.uv1_scale = Vector3.ONE * 2.6
		"aero_white":
			var maps := _build_pbr_maps("aero_panel_white", 256, _gen_aero_panel)
			m.albedo_texture = maps.albedo
			m.albedo_color = Color(0.88, 0.86, 0.82)
			m.normal_enabled = true
			m.normal_texture = maps.normal
			m.normal_scale = 0.72
			m.roughness_texture = maps.rough
			m.roughness = 0.58
			m.metallic = 0.06
			m.clearcoat_enabled = true
			m.clearcoat = 0.14
			m.clearcoat_roughness = 0.42
			m.uv1_scale = Vector3.ONE * 1.4
		"aero_white_mars":
			var maps := _build_pbr_maps("aero_panel_mars", 256, _gen_aero_panel_mars)
			m.albedo_texture = maps.albedo
			m.albedo_color = Color(0.84, 0.80, 0.75)
			m.normal_enabled = true
			m.normal_texture = maps.normal
			m.normal_scale = 0.78
			m.roughness_texture = maps.rough
			m.roughness = 0.66
			m.metallic = 0.06
			m.uv1_scale = Vector3.ONE * 1.35
		"aero_grey":
			var maps := _build_pbr_maps("aero_panel_white", 256, _gen_aero_panel)
			m.albedo_texture = maps.albedo
			m.albedo_color = Color(0.42, 0.43, 0.45)
			m.normal_enabled = true
			m.normal_texture = maps.normal
			m.normal_scale = 0.68
			m.roughness_texture = maps.rough
			m.roughness = 0.62
			m.metallic = 0.22
			m.uv1_scale = Vector3.ONE * 1.8
		"brushed_alu":
			var maps := _build_pbr_maps("brushed_metal", 256, _gen_brushed)
			var photo := _load_photo(PHOTO_METAL)
			m.albedo_texture = photo if photo != null else maps.albedo
			m.albedo_color = Color(0.82, 0.84, 0.86)
			m.normal_enabled = true
			m.normal_texture = maps.normal
			m.normal_scale = 0.55
			m.roughness_texture = maps.rough
			m.roughness = 0.36
			m.metallic = 0.52
			m.uv1_scale = Vector3.ONE * 2.5
		"brushed_ti":
			var maps := _build_pbr_maps("brushed_metal", 256, _gen_brushed)
			var photo := _load_photo(PHOTO_METAL)
			m.albedo_texture = photo if photo != null else maps.albedo
			m.albedo_color = Color(0.70, 0.65, 0.58)
			m.normal_enabled = true
			m.normal_texture = maps.normal
			m.normal_scale = 0.55
			m.roughness_texture = maps.rough
			m.roughness = 0.44
			m.metallic = 0.45
			m.uv1_scale = Vector3.ONE * 2.4
		"mars_wheel_alu":
			var maps := _build_pbr_maps("mars_wheel", 256, _gen_mars_wheel)
			m.albedo_texture = maps.albedo
			m.albedo_color = Color(0.76, 0.72, 0.66)
			m.normal_enabled = true
			m.normal_texture = maps.normal
			m.normal_scale = 0.65
			m.roughness_texture = maps.rough
			m.roughness = 0.52
			m.metallic = 0.42
			m.uv1_scale = Vector3.ONE * 3.0
		"lrv_wire_tyre":
			var maps := _build_pbr_maps("lrv_wire_mesh", 256, _gen_wire_mesh)
			m.albedo_texture = maps.albedo
			m.albedo_color = Color(0.72, 0.72, 0.70)
			m.normal_enabled = true
			m.normal_texture = maps.normal
			m.normal_scale = 1.45
			m.roughness_texture = maps.rough
			m.roughness = 0.55
			m.metallic = 0.45
			m.uv1_scale = Vector3.ONE * 3.2
		"dish_mesh":
			var maps := _build_pbr_maps("dish_mesh", 256, _gen_dish_mesh)
			m.albedo_texture = maps.albedo
			m.albedo_color = Color(0.86, 0.85, 0.82)
			m.normal_enabled = true
			m.normal_texture = maps.normal
			m.normal_scale = 0.95
			m.roughness_texture = maps.rough
			m.roughness = 0.48
			m.metallic = 0.35
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.uv1_scale = Vector3.ONE * 3.8
		"seat_webbing":
			var maps := _build_pbr_maps("seat_webbing", 256, _gen_webbing)
			m.albedo_texture = maps.albedo
			m.albedo_color = Color(0.42, 0.48, 0.56)
			m.normal_enabled = true
			m.normal_texture = maps.normal
			m.normal_scale = 1.15
			m.roughness_texture = maps.rough
			m.roughness = 0.88
			m.metallic = 0.0
			m.uv1_scale = Vector3.ONE * 3.2
		"carbon_weave":
			var maps := _build_pbr_maps("carbon_weave", 256, _gen_carbon)
			m.albedo_texture = maps.albedo
			m.albedo_color = Color(0.14, 0.14, 0.15)
			m.normal_enabled = true
			m.normal_texture = maps.normal
			m.normal_scale = 0.85
			m.roughness_texture = maps.rough
			m.roughness = 0.38
			m.metallic = 0.18
			m.clearcoat_enabled = true
			m.clearcoat = 0.25
			m.clearcoat_roughness = 0.28
			m.uv1_scale = Vector3.ONE * 6.0
		"dark_anodized":
			var maps := _build_pbr_maps("dark_anodized", 256, _gen_anodized)
			m.albedo_texture = maps.albedo
			m.albedo_color = Color(0.13, 0.135, 0.145)
			m.normal_enabled = true
			m.normal_texture = maps.normal
			m.normal_scale = 0.55
			m.roughness_texture = maps.rough
			m.roughness = 0.48
			m.metallic = 0.32
			m.uv1_scale = Vector3.ONE * 3.5
		"solar_panel":
			var maps := _build_pbr_maps("solar_grid", 256, _gen_solar)
			var photo := _load_photo(PHOTO_SOLAR)
			m.albedo_texture = photo if photo != null else maps.albedo
			m.albedo_color = Color(0.55, 0.65, 0.85) if photo != null else Color.WHITE
			m.normal_enabled = true
			m.normal_texture = maps.normal
			m.normal_scale = 0.55
			m.roughness_texture = maps.rough
			m.roughness = 0.22
			m.metallic = 0.28
			m.clearcoat_enabled = true
			m.clearcoat = 0.6
			m.clearcoat_roughness = 0.12
			m.uv1_scale = Vector3.ONE * 4.0
		"optics_glass":
			m.albedo_color = Color(0.03, 0.06, 0.12)
			m.roughness = 0.06
			m.metallic = 0.22
			m.clearcoat_enabled = true
			m.clearcoat = 1.0
			m.clearcoat_roughness = 0.04
		"console_face":
			var maps := _build_pbr_maps("lrv_console", 256, _gen_console)
			m.uv1_triplanar = false
			m.albedo_texture = maps.albedo
			m.normal_enabled = true
			m.normal_texture = maps.normal
			m.normal_scale = 0.75
			m.roughness_texture = maps.rough
			m.roughness = 0.45
			m.metallic = 0.15
		"cal_target":
			var maps := _build_pbr_maps("mars_cal_target", 128, _gen_cal_target)
			m.uv1_triplanar = false
			m.albedo_texture = maps.albedo
			m.roughness = 0.55
			m.metallic = 0.08
		"drone_shell":
			var maps := _build_pbr_maps("aero_panel_white", 256, _gen_aero_panel)
			m.albedo_texture = maps.albedo
			m.albedo_color = Color(0.90, 0.90, 0.88)
			m.normal_enabled = true
			m.normal_texture = maps.normal
			m.normal_scale = 0.28
			m.roughness = 0.30
			m.metallic = 0.04
			m.clearcoat_enabled = true
			m.clearcoat = 0.45
			m.clearcoat_roughness = 0.22
			m.uv1_scale = Vector3.ONE * 3.0
		_:
			m.albedo_color = Color(0.7, 0.7, 0.7)
			m.roughness = 0.6
	_mat_cache[kind] = m
	return m

# --- Procedural Tileable Map Generators ---

static func _gen_kapton(sz: int, h: PackedFloat32Array, alb: Image, rgh: Image, meta: Dictionary) -> void:
	meta.norm_scale = 2.6
	var f1 := _noise_2d(101, 1.0, 2)
	var f2 := _noise_2d(202, 1.0, 2)
	for y in sz:
		var v := float(y) / sz
		for x in sz:
			var u := float(x) / sz
			var c1 := absf(_periodic_noise(f1, u, v, 3.2))
			var c2 := absf(_periodic_noise(f2, u + 0.17, v + 0.31, 7.5))
			var broad := _periodic_noise(f1, u + 0.5, v + 0.2, 1.4)
			var hv := -0.52 * c1 - 0.32 * c2 + 0.28 * broad
			h[y * sz + x] = hv
			var shade := clampf(0.95 + 0.14 * broad - 0.18 * maxf(c1 - 0.35, 0.0) + 0.08 * c2, 0.55, 1.2)
			alb.set_pixel(x, y, Color(clampf(0.86 * shade, 0.0, 1.0), clampf(0.64 * shade, 0.0, 1.0), clampf(0.20 * shade * 0.92, 0.0, 1.0), 1.0))
			var rv := clampf(0.28 + 0.20 * c1 + 0.08 * c2, 0.16, 0.68)
			rgh.set_pixel(x, y, Color(rv, rv, rv, 1.0))

static func _gen_aero_panel(sz: int, h: PackedFloat32Array, alb: Image, rgh: Image, meta: Dictionary) -> void:
	meta.norm_scale = 2.0
	var fn := _noise_2d(303, 1.0, 3)
	for y in sz:
		var v := float(y) / sz
		for x in sz:
			var u := float(x) / sz
			var pu := fposmod(u * 4.0, 1.0)
			var pv := fposmod(v * 4.0, 1.0)
			var edge := minf(minf(pu, 1.0 - pu), minf(pv, 1.0 - pv))
			var seam := exp(-pow(edge / 0.022, 2.0))
			var riv_u := absf(fposmod(pu * 8.0, 1.0) - 0.5)
			var riv_v := absf(fposmod(pv * 8.0, 1.0) - 0.5)
			var rivet := (1.0 if edge > 0.055 and edge < 0.095 else 0.0) * exp(-pow(minf(riv_u, riv_v) / 0.14, 2.0)) * 0.5
			var n := _periodic_noise(fn, u, v, 2.8)
			var pid := hash([int(u * 4.0), int(v * 4.0)]) & 255
			var ptint := 0.94 + 0.11 * (float(pid) / 255.0)
			var hv := -0.35 * seam + 0.10 * rivet + 0.05 * n
			h[y * sz + x] = hv
			var s := clampf(ptint - 0.24 * seam - 0.08 * rivet + 0.04 * n, 0.5, 1.08)
			alb.set_pixel(x, y, Color(s, s, s * 0.99, 1.0))
			var rv := clampf(0.52 + 0.22 * seam + 0.08 * n, 0.3, 0.92)
			rgh.set_pixel(x, y, Color(rv, rv, rv, 1.0))

static func _gen_aero_panel_mars(sz: int, h: PackedFloat32Array, alb: Image, rgh: Image, meta: Dictionary) -> void:
	meta.norm_scale = 2.0
	var fn := _noise_2d(309, 1.0, 3)
	var dust_n := _noise_2d(317, 1.0, 3)
	for y in sz:
		var v := float(y) / sz
		for x in sz:
			var u := float(x) / sz
			var pu := fposmod(u * 4.0, 1.0)
			var pv := fposmod(v * 4.0, 1.0)
			var edge := minf(minf(pu, 1.0 - pu), minf(pv, 1.0 - pv))
			var seam := exp(-pow(edge / 0.022, 2.0))
			var riv_u := absf(fposmod(pu * 8.0, 1.0) - 0.5)
			var riv_v := absf(fposmod(pv * 8.0, 1.0) - 0.5)
			var rivet := (1.0 if edge > 0.055 and edge < 0.095 else 0.0) * exp(-pow(minf(riv_u, riv_v) / 0.14, 2.0)) * 0.5
			var n := _periodic_noise(fn, u, v, 3.0)
			var dust := clampf(0.20 + 0.35 * (_periodic_noise(dust_n, u, v, 2.2) * 0.5 + 0.5) + 0.45 * seam, 0.0, 0.72)
			var hv := -0.35 * seam + 0.10 * rivet + 0.06 * n
			h[y * sz + x] = hv
			var base := clampf(0.98 - 0.22 * seam - 0.08 * rivet + 0.04 * n, 0.5, 1.05)
			# Subtle warm Martian ochre dust settled in panel seams and across matte paint.
			var c := Color(base, base * 0.99, base * 0.97).lerp(Color(0.68, 0.46, 0.30), dust * 0.34)
			alb.set_pixel(x, y, c)
			var rv := clampf(0.56 + 0.24 * seam + 0.18 * dust, 0.35, 0.95)
			rgh.set_pixel(x, y, Color(rv, rv, rv, 1.0))

static func _gen_brushed(sz: int, h: PackedFloat32Array, alb: Image, rgh: Image, meta: Dictionary) -> void:
	meta.norm_scale = 1.6
	var fn := _noise_2d(401, 1.0, 3)
	for y in sz:
		var v := float(y) / sz
		for x in sz:
			var u := float(x) / sz
			# Anisotropic horizontal brushed metal streaks.
			var streak := fn.get_noise_3d(cos(u * TAU) * 1.2, sin(u * TAU) * 1.2, sin(v * TAU) * 18.0 + cos(v * TAU) * 18.0)
			var fine := _periodic_noise(fn, u, v, 5.0)
			var hv := 0.16 * streak + 0.05 * fine
			h[y * sz + x] = hv
			var s := clampf(0.94 + 0.09 * streak + 0.03 * fine, 0.75, 1.06)
			alb.set_pixel(x, y, Color(s, s, s, 1.0))
			var rv := clampf(0.36 + 0.12 * streak + 0.05 * fine, 0.20, 0.65)
			rgh.set_pixel(x, y, Color(rv, rv, rv, 1.0))

static func _gen_mars_wheel(sz: int, h: PackedFloat32Array, alb: Image, rgh: Image, meta: Dictionary) -> void:
	meta.norm_scale = 1.8
	var fn := _noise_2d(457, 1.0, 3)
	for y in sz:
		var v := float(y) / sz
		for x in sz:
			var u := float(x) / sz
			var brush := fn.get_noise_3d(cos(u * TAU) * 1.4, sin(u * TAU) * 1.4, sin(v * TAU) * 14.0 + cos(v * TAU) * 14.0)
			var dust := clampf(_periodic_noise(fn, u + 0.3, v + 0.1, 3.6) * 0.5 + 0.5, 0.0, 1.0)
			h[y * sz + x] = 0.14 * brush + 0.10 * dust
			var metal := Color(0.82, 0.80, 0.78) * (0.94 + 0.08 * brush)
			var c := metal.lerp(Color(0.64, 0.43, 0.28), dust * 0.42)
			alb.set_pixel(x, y, c)
			var rv := clampf(0.42 + 0.35 * dust + 0.08 * brush, 0.28, 0.90)
			rgh.set_pixel(x, y, Color(rv, rv, rv, 1.0))

static func _gen_wire_mesh(sz: int, h: PackedFloat32Array, alb: Image, rgh: Image, meta: Dictionary) -> void:
	# Apollo LRV woven zinc-coated piano-wire mesh tyre: crisp diagonal wire weave over dark inner void.
	meta.norm_scale = 3.2
	var fn := _noise_2d(503, 1.0, 2)
	for y in sz:
		var v := float(y) / sz
		for x in sz:
			var u := float(x) / sz
			var d1 := cos(TAU * 18.0 * (u + v))
			var d2 := cos(TAU * 18.0 * (u - v))
			var wire1 := smoothstep(0.15, 0.78, d1)
			var wire2 := smoothstep(0.15, 0.78, d2)
			var mesh_v := maxf(wire1, wire2)
			var dust := _periodic_noise(fn, u, v, 4.0) * 0.5 + 0.5
			h[y * sz + x] = 0.45 * mesh_v + 0.12 * wire1 * wire2 + 0.05 * dust
			# Dark gaps between wires, bright metallic wire strands with lunar dust specks.
			var c := Color(0.12, 0.12, 0.13).lerp(Color(0.76, 0.75, 0.72), mesh_v)
			c = c.lerp(Color(0.46, 0.45, 0.43), dust * 0.25)
			alb.set_pixel(x, y, c)
			var rv := clampf(0.82 - 0.40 * mesh_v + 0.10 * dust, 0.30, 0.95)
			rgh.set_pixel(x, y, Color(rv, rv, rv, 1.0))

static func _gen_dish_mesh(sz: int, h: PackedFloat32Array, alb: Image, rgh: Image, meta: Dictionary) -> void:
	meta.norm_scale = 2.4
	for y in sz:
		var v := float(y) / sz
		for x in sz:
			var u := float(x) / sz
			var wx := cos(TAU * 28.0 * u)
			var wy := cos(TAU * 28.0 * v)
			var w := 0.5 * (wx + wy) + 0.35 * wx * wy
			h[y * sz + x] = 0.30 * w
			var s := clampf(0.84 + 0.16 * w, 0.55, 1.0)
			alb.set_pixel(x, y, Color(s, s * 0.99, s * 0.96, 1.0))
			var rv := clampf(0.48 - 0.12 * w, 0.25, 0.78)
			rgh.set_pixel(x, y, Color(rv, rv, rv, 1.0))

static func _gen_webbing(sz: int, h: PackedFloat32Array, alb: Image, rgh: Image, meta: Dictionary) -> void:
	# Woven nylon seat straps (Apollo LRV).
	meta.norm_scale = 2.6
	for y in sz:
		var v := float(y) / sz
		for x in sz:
			var u := float(x) / sz
			var su := fposmod(u * 6.0, 1.0)
			var sv := fposmod(v * 6.0, 1.0)
			var strap_x := smoothstep(0.06, 0.12, su) * smoothstep(0.94, 0.88, su)
			var strap_y := smoothstep(0.06, 0.12, sv) * smoothstep(0.94, 0.88, sv)
			var weave := cos(TAU * 42.0 * u) * 0.5 + cos(TAU * 42.0 * v) * 0.5
			var over := (int(u * 6.0) + int(v * 6.0)) % 2
			var top_s := strap_x if over == 0 else strap_y
			var any_s := maxf(strap_x, strap_y)
			h[y * sz + x] = 0.25 * any_s + 0.18 * top_s + 0.06 * weave * any_s
			var s := clampf(0.32 + 0.56 * any_s + 0.10 * top_s + 0.05 * weave, 0.18, 1.0)
			alb.set_pixel(x, y, Color(s, s, s, 1.0))
			var rv := clampf(0.88 - 0.08 * top_s, 0.72, 0.96)
			rgh.set_pixel(x, y, Color(rv, rv, rv, 1.0))

static func _gen_carbon(sz: int, h: PackedFloat32Array, alb: Image, rgh: Image, meta: Dictionary) -> void:
	# 2x2 twill carbon-fiber weave.
	meta.norm_scale = 2.2
	for y in sz:
		var v := float(y) / sz
		for x in sz:
			var u := float(x) / sz
			var gx := int(floor(u * 32.0))
			var gy := int(floor(v * 32.0))
			var diag := ((gx + gy) & 3) < 2
			var fu := fposmod(u * 32.0, 1.0)
			var fv := fposmod(v * 32.0, 1.0)
			var prof := sin(PI * (fu if diag else fv))
			h[y * sz + x] = 0.25 * prof + (0.06 if diag else -0.06)
			var s := clampf(0.68 + 0.32 * prof * (1.08 if diag else 0.88), 0.35, 1.0)
			alb.set_pixel(x, y, Color(s, s, s * 1.03, 1.0))
			var rv := clampf(0.34 + 0.18 * (1.0 - prof), 0.20, 0.62)
			rgh.set_pixel(x, y, Color(rv, rv, rv, 1.0))

static func _gen_anodized(sz: int, h: PackedFloat32Array, alb: Image, rgh: Image, meta: Dictionary) -> void:
	meta.norm_scale = 1.4
	var fn := _noise_2d(601, 1.0, 3)
	for y in sz:
		var v := float(y) / sz
		for x in sz:
			var u := float(x) / sz
			var n := _periodic_noise(fn, u, v, 8.5)
			h[y * sz + x] = 0.12 * n
			var s := clampf(0.92 + 0.12 * n, 0.70, 1.08)
			alb.set_pixel(x, y, Color(s, s, s * 1.02, 1.0))
			var rv := clampf(0.46 + 0.14 * n, 0.30, 0.72)
			rgh.set_pixel(x, y, Color(rv, rv, rv, 1.0))

static func _gen_solar(sz: int, h: PackedFloat32Array, alb: Image, rgh: Image, meta: Dictionary) -> void:
	meta.norm_scale = 1.8
	for y in sz:
		var v := float(y) / sz
		for x in sz:
			var u := float(x) / sz
			var cu := fposmod(u * 6.0, 1.0)
			var cv := fposmod(v * 3.0, 1.0)
			var gap := (1.0 if cu < 0.04 or cu > 0.96 or cv < 0.05 or cv > 0.95 else 0.0)
			var bus := (1.0 if absf(fposmod(cu * 3.0, 1.0) - 0.5) < 0.04 else 0.0) * (1.0 - gap)
			var finger := (1.0 if fposmod(cv * 22.0, 1.0) < 0.09 else 0.0) * (1.0 - gap)
			h[y * sz + x] = -0.25 * gap + 0.08 * bus
			var c := Color(0.05, 0.09, 0.22)
			if finger > 0.5: c = Color(0.18, 0.24, 0.38)
			if bus > 0.5: c = Color(0.72, 0.75, 0.78)
			if gap > 0.5: c = Color(0.08, 0.08, 0.09)
			alb.set_pixel(x, y, c)
			var rv := 0.65 if gap > 0.5 else (0.30 if bus > 0.5 else 0.16)
			rgh.set_pixel(x, y, Color(rv, rv, rv, 1.0))

static func _gen_console(sz: int, h: PackedFloat32Array, alb: Image, rgh: Image, meta: Dictionary) -> void:
	# Apollo LRV Control & Display Console: dark anodized panel with nav heading dial, meters & switches.
	meta.norm_scale = 2.0
	for y in sz:
		var v := float(y) / sz
		for x in sz:
			var u := float(x) / sz
			var c := Color(0.14, 0.15, 0.16)
			var hv := 0.0
			var rv := 0.52
			# Recessed silver bezel frame.
			if u < 0.05 or u > 0.95 or v < 0.05 or v > 0.95:
				c = Color(0.68, 0.70, 0.72); hv = 0.20; rv = 0.38
			# Large navigation heading compass dial (top left).
			var d1 := Vector2(u - 0.30, v - 0.32).length()
			if d1 < 0.18:
				c = Color(0.05, 0.05, 0.06); hv = -0.15; rv = 0.14
				if d1 > 0.155: c = Color(0.75, 0.76, 0.78); hv = 0.18
				elif d1 > 0.115 and fposmod(atan2(v - 0.32, u - 0.30) * 6.0 / PI, 1.0) < 0.25:
					c = Color(0.88, 0.88, 0.82)
			# Speedometer / distance dial (top right).
			var d2 := Vector2(u - 0.72, v - 0.32).length()
			if d2 < 0.16:
				c = Color(0.05, 0.05, 0.06); hv = -0.15; rv = 0.14
				if d2 > 0.135: c = Color(0.75, 0.76, 0.78); hv = 0.18
				elif d2 < 0.11 and absf(u - 0.72) < 0.012 and v < 0.34:
					c = Color(0.92, 0.45, 0.18)
			# Battery & temperature bar gauges + toggle switch row (lower half).
			if v > 0.58 and v < 0.74 and u > 0.12 and u < 0.88:
				var cell := fposmod((u - 0.12) / 0.19, 1.0)
				if cell > 0.12 and cell < 0.88:
					c = Color(0.06, 0.07, 0.08); hv = -0.10; rv = 0.18
					if v > 0.63 and v < 0.68 and cell > 0.22 and cell < 0.72:
						c = Color(0.85, 0.82, 0.65)
			if v > 0.79 and v < 0.90 and u > 0.14 and u < 0.86:
				var sw := fposmod((u - 0.14) / 0.12, 1.0)
				if absf(sw - 0.5) < 0.16:
					c = Color(0.76, 0.78, 0.80); hv = 0.28; rv = 0.32
			h[y * sz + x] = hv
			alb.set_pixel(x, y, c)
			rgh.set_pixel(x, y, Color(rv, rv, rv, 1.0))

static func _gen_cal_target(sz: int, h: PackedFloat32Array, alb: Image, rgh: Image, meta: Dictionary) -> void:
	# Mars 2020 Mastcam-Z color calibration target (colour swatches + greyscale rings).
	meta.norm_scale = 0.5
	for y in sz:
		var v := float(y) / sz
		for x in sz:
			var u := float(x) / sz
			var c := Color(0.78, 0.76, 0.72)
			var d := Vector2(u - 0.5, v - 0.5).length()
			if d < 0.16: c = Color(0.12, 0.12, 0.12)
			elif d < 0.26: c = Color(0.45, 0.45, 0.45)
			elif d < 0.36: c = Color(0.84, 0.84, 0.84)
			else:
				if u < 0.5 and v < 0.5: c = Color(0.68, 0.16, 0.14)
				elif u >= 0.5 and v < 0.5: c = Color(0.16, 0.34, 0.62)
				elif u < 0.5 and v >= 0.5: c = Color(0.20, 0.50, 0.24)
				else: c = Color(0.82, 0.66, 0.16)
			h[y * sz + x] = 0.0
			alb.set_pixel(x, y, c)
			rgh.set_pixel(x, y, Color(0.55, 0.55, 0.55, 1.0))
