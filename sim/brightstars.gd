class_name BrightStars
extends RefCounted

# The real sky of a Solar System scene: the Yale Bright Star Catalogue to V ≈ 6.5
# (assets/sky/bsc5.bin, tools/build_starcat.py) and Gaia DR3 from G = 6.5 to 8
# (assets/sky/gaia_g8.bin, tools/build_gaia.py; Credit: ESA/Gaia/DPAC, CC BY-NC 3.0 IGO).
# Each star at its catalogue direction, its V on the sky's flux scale and its colour
# from B−V. The procedural sky keeps everything fainter (catalogue_tiers). Absent
# BSC5, nothing is drawn and the procedural sky stays whole. Records are float32
# RA°, Dec°, V, B−V, μα cos δ and μδ (mas/yr) at each file's EPOCHS year, so
# set_epoch() can carry the sky to a date.

const DATA := "res://assets/sky/bsc5.bin"
const DATA_FAINT := "res://assets/sky/gaia_g8.bin"
const RECORD := 24
## Catalogue epochs (Julian years): BSC5 is FK5 J2000, Gaia DR3 is 2016.0.
const EPOCHS := {DATA: 2000.0, DATA_FAINT: 2016.0}
const SHADER := preload("res://shaders/sky/catalogue_stars.gdshader")
# The quad's Gaussian core and halo integrate to this many pixels² at unit gain.
const PROFILE_PX2 := 3.27

var node: MultiMeshInstance3D
var material: ShaderMaterial
var count := 0
## Per star, for set_epoch: RA, Dec (rad), μα cos δ, μδ (mas/yr), epoch (yr), flux.
var _ra := PackedFloat64Array()
var _dec := PackedFloat64Array()
var _pm := PackedFloat64Array()
var _epoch := PackedFloat64Array()
var _flux := PackedFloat32Array()
## The Julian year the stars are carried to; NaN at their catalogue epochs.
var year := NAN
# Cached plain-data catalogue + initial MultiMesh buffer (zero Nodes/RIDs) so switching
# back to a J2000 preset avoids re-reading and re-projecting ~59 000 stars on the main thread.
static var _cat_cache := {}

static func _catalogue() -> Dictionary:
	if not _cat_cache.is_empty():
		return _cat_cache
	var n := 0
	var chunks: Array = []
	for path in [DATA, DATA_FAINT]:
		var raw := FileAccess.get_file_as_bytes(path)
		if raw.size() < RECORD: continue
		var cnt := raw.size() / RECORD
		chunks.append([raw.to_float32_array(), cnt, float(EPOCHS[path])])
		n += cnt
	var ra := PackedFloat64Array(); ra.resize(n)
	var dec := PackedFloat64Array(); dec.resize(n)
	var pm := PackedFloat64Array(); pm.resize(n * 2)
	var epoch := PackedFloat64Array(); epoch.resize(n)
	var flux := PackedFloat32Array(); flux.resize(n)
	var buf := PackedFloat32Array(); buf.resize(n * 20)
	var eps := Rocketry.OBLIQUITY_J2000
	var ce := cos(eps); var se := sin(eps)
	var i := 0
	for ch in chunks:
		var fa: PackedFloat32Array = ch[0]
		var cnt: int = ch[1]
		var ep: float = ch[2]
		for j in cnt:
			var o6 := j * 6
			var ra_r := deg_to_rad(fa[o6])
			var dec_r := deg_to_rad(fa[o6 + 1])
			var mag := fa[o6 + 2]
			var bv_raw := fa[o6 + 3]
			var pm_a := fa[o6 + 4]
			var pm_d := fa[o6 + 5]
			var cd := cos(dec_r); var sd := sin(dec_r)
			var x := cd * cos(ra_r); var y := cd * sin(ra_r); var z := sd
			var dx := x
			var dy := -(-y * se + z * ce)
			var dz := y * ce + z * se
			var fl := SkyModel.STAR_FLUX * pow(10.0, -0.4 * (mag - SkyModel.STAR_FLUX_MAG))
			var bv := bv_raw if is_finite(bv_raw) else 0.6
			var col := Stellar.blackbody_color(bv_teff(bv))
			ra[i] = ra_r; dec[i] = dec_r
			pm[i * 2] = pm_a if is_finite(pm_a) else 0.0
			pm[i * 2 + 1] = pm_d if is_finite(pm_d) else 0.0
			epoch[i] = ep; flux[i] = fl
			var o20 := i * 20
			buf[o20 + 0] = 1.0; buf[o20 + 5] = 1.0; buf[o20 + 10] = 1.0
			buf[o20 + 12] = col.r; buf[o20 + 13] = col.g; buf[o20 + 14] = col.b; buf[o20 + 15] = col.a
			buf[o20 + 16] = dx; buf[o20 + 17] = dy; buf[o20 + 18] = dz; buf[o20 + 19] = fl
			i += 1
	_cat_cache = {"count": n, "ra": ra, "dec": dec, "pm": pm, "epoch": epoch, "flux": flux, "buffer": buf}
	return _cat_cache

static func available() -> bool:
	return FileAccess.file_exists(DATA)

## The procedural sky's one-magnitude tiers the catalogues replace: through V ≈ 6
## with BSC5, all six (to the V ≈ 8 floor) with Gaia as well.
static func catalogue_tiers() -> int:
	return SkyModel.CATALOGUE_TIERS + (2 if FileAccess.file_exists(DATA_FAINT) else 0)

## B−V to Teff (Ballesteros 2012, EPL 97, 34008), for a blackbody colour.
static func bv_teff(bv: float) -> float:
	var b := clampf(bv, -0.4, 2.0)
	return 4600.0 * (1.0 / (0.92 * b + 1.7) + 1.0 / (0.92 * b + 0.62))

func _init() -> void:
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.render_priority = 2
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mm.mesh = q
	var cat := _catalogue()
	count = int(cat.count)
	_ra = cat.ra; _dec = cat.dec; _pm = cat.pm; _epoch = cat.epoch; _flux = cat.flux
	mm.instance_count = count
	if count > 0:
		mm.buffer = cat.buffer
	node = MultiMeshInstance3D.new()
	node.name = "BrightStars"
	node.multimesh = mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-1e6, -1e6, -1e6), Vector3(2e6, 2e6, 2e6))

## Per frame: the viewport (px), the vertical field of view and the band's star gain.
func update(fov_rad: float, viewport: Vector2, gain: float) -> void:
	var pix := 2.0 * tan(fov_rad * 0.5) / maxf(viewport.y, 1.0)
	material.set_shader_parameter("uPixSr", pix * pix)
	material.set_shader_parameter("uViewport", viewport)
	material.set_shader_parameter("uGain", gain)
	material.set_shader_parameter("uProfilePx2", PROFILE_PX2)

## Move every star by its proper motion to Julian year `to_year` (EarthFrame's linear
## great-circle step, inlined: this runs over ~59 000 stars).
func set_epoch(to_year: float) -> void:
	if to_year == year or node == null: return
	year = to_year
	var mm := node.multimesh
	var eps := Rocketry.OBLIQUITY_J2000
	var ce := cos(eps); var se := sin(eps)
	var k := EarthFrame.AS2R / 1000.0
	for i in count:
		var ra := _ra[i]; var dec := _dec[i]
		var cr := cos(ra); var sr := sin(ra); var cd := cos(dec); var sd := sin(dec)
		var x := cd * cr; var y := cd * sr; var z := sd
		var dt := to_year - _epoch[i]
		var ma := _pm[i * 2] * k * dt; var md := _pm[i * 2 + 1] * k * dt
		var a := sqrt(ma * ma + md * md)
		if a > 0.0:
			var mx := -sr * ma - sd * cr * md
			var my := cr * ma - sd * sr * md
			var mz := cd * md
			var c := cos(a); var s := sin(a) / a
			x = x * c + mx * s; y = y * c + my * s; z = z * c + mz * s
		mm.set_instance_custom_data(i, Color(x, -(-y * se + z * ce), y * ce + z * se, _flux[i]))

func dispose() -> void:
	if is_instance_valid(node): node.queue_free()
