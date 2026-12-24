class_name SkyLutPass
extends CompositorEffect

# Per-frame 2D sky-view LUT (192x128 RGBA16F) for shaders/flight/sky_dome.gdshader.
# Runs PRE_OPAQUE on local_cam and skips re-dispatch when atmosphere uniforms are unchanged.
const SHADER := "res://shaders/flight/sky_lut.glsl"
const LUT_W := 192
const LUT_H := 128
const FLOATS := 40
const UBO_BYTES := FLOATS * 4

var lut0 := Texture2DRD.new()
var lut1 := Texture2DRD.new()
var tv := Texture2DRD.new()

var _lut0 := RID()
var _lut1 := RID()
var _tv := RID()
var _ubo := RID()
var _ms_sampler := RID()
var _kernel: RDU.Kernel
var _values := PackedFloat32Array()
var _ms_tex: Texture2D
var _ecl_tex: Texture2D
var _dirty := true
var _last_values := PackedFloat32Array()
var _last_ms_rid := RID()
## Set on the render thread once the LUT has been populated by a real dispatch.
var dispatched := false
## Set on the render thread when the kernel or its textures cannot be made; the sky then
## keeps its live march instead of sampling an empty LUT.
var failed := false

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_PRE_OPAQUE
	enabled = false

func prepare(mat: ShaderMaterial) -> bool:
	if failed: return false
	var ms_v: Variant = mat.get_shader_parameter("uMS")
	if not (ms_v is Texture2D): return false
	var ms: Texture2D = ms_v
	var R_v: Variant = mat.get_shader_parameter("uRadius")
	var R := float(R_v) if R_v != null else 6.371e6
	var h_v: Variant = mat.get_shader_parameter("uEye")
	var h := float(h_v) if h_v != null else 0.0
	var top_v: Variant = mat.get_shader_parameter("uTop")
	var top := float(top_v) if top_v != null else 96000.0
	var hr_v: Variant = mat.get_shader_parameter("uHR")
	var hr := float(hr_v) if hr_v != null else 8000.0
	var hm_v: Variant = mat.get_shader_parameter("uHM")
	var hm := float(hm_v) if hm_v != null else 1200.0
	var msn_v: Variant = mat.get_shader_parameter("uMSN")
	var msn := float(msn_v) if msn_v != null else 32.0
	var sun_v: Variant = mat.get_shader_parameter("uSunDir")
	var sun: Vector3 = (sun_v as Vector3).normalized() if sun_v is Vector3 else Vector3.UP
	var br_v: Variant = mat.get_shader_parameter("uBetaR")
	var br: Vector3 = br_v if br_v is Vector3 else Vector3(5.802e-6, 13.558e-6, 33.1e-6)
	var bm_v: Variant = mat.get_shader_parameter("uBetaM")
	var bm: Vector3 = bm_v if bm_v is Vector3 else Vector3(3.996e-6, 3.996e-6, 3.996e-6)
	var bme_v: Variant = mat.get_shader_parameter("uBetaMExt")
	var bme: Vector3 = bme_v if bme_v is Vector3 else Vector3(4.44e-6, 4.44e-6, 4.44e-6)
	var bo_v: Variant = mat.get_shader_parameter("uBetaO")
	var bo: Vector3 = bo_v if bo_v is Vector3 else Vector3(0.650e-6, 1.881e-6, 0.085e-6)
	var mg_v: Variant = mat.get_shader_parameter("uMieG")
	var mg: Vector3 = mg_v if mg_v is Vector3 else Vector3(0.8, 0.8, 0.8)

	var el_hor := -acos(clampf(R / maxf(R + maxf(h, 0.0), 1.0), 0.0, 1.0))
	var el_max := PI * 0.5
	if h > top:
		el_max = -acos(clampf((R + top) / maxf(R + h, 1.0), 0.0, 1.0))
	mat.set_shader_parameter("uSkyLutRange", Vector4(el_hor, el_max, float(LUT_W), float(LUT_H)))

	# The Moon's shadow in axes turned with the Sun: towards it, up, across.
	var ecl_v: Variant = mat.get_shader_parameter("uEclipse")
	var ecl := ecl_v != null and float(ecl_v) > 0.5
	var off := Vector3.ZERO
	var span := Vector3(0.0, 1.0, 0.0)
	var ecl_tab: Texture2D = ms
	if ecl:
		var o: Vector3 = mat.get_shader_parameter("uEclOff")
		var hx := Vector2(sun.x, sun.z).normalized() if Vector2(sun.x, sun.z).length_squared() > 1e-12 else Vector2(1, 0)
		off = Vector3(o.x * hx.x + o.z * hx.y, o.y, o.z * hx.x - o.x * hx.y)
		span = mat.get_shader_parameter("uEclScale")
		ecl_tab = mat.get_shader_parameter("uEclTab")

	# Without a shadow sky_lut.glsl is azimuthally symmetric (reads only sun.y), so keep x/z zero
	# to avoid rebuilding on pure azimuth turns.
	var values := PackedFloat32Array([
		R, h, top, hr,
		hm, msn, el_hor, el_max,
		0.0, sun.y, 0.0, 0.0,
		br.x, br.y, br.z, 0.0,
		bm.x, bm.y, bm.z, 0.0,
		bme.x, bme.y, bme.z, 0.0,
		bo.x, bo.y, bo.z, 0.0,
		mg.x, mg.y, mg.z, 0.0,
		off.x, off.y, off.z, 1.0 if ecl else 0.0,
		span.x, span.y, span.z, 0.0,
	])
	RenderingServer.call_on_render_thread(_prepare_rt.bind(values, ms, ecl_tab))
	return true

func _prepare_rt(values: PackedFloat32Array, ms: Texture2D, ecl_tab: Texture2D) -> void:
	if failed: return
	if _kernel == null:
		_kernel = RDU.Kernel.new(SHADER)
		if not _kernel.valid():
			failed = true
			return
		_ms_sampler = RDU.linear_sampler()
		_ubo = RDU.rd().uniform_buffer_create(UBO_BYTES)
		_lut0 = RDU.make_tex(LUT_W, LUT_H, RDU.RGBA16F)
		_lut1 = RDU.make_tex(LUT_W, LUT_H, RDU.RGBA16F)
		_tv = RDU.make_tex(1, LUT_H, RDU.RGBA16F)
		if not (_ms_sampler.is_valid() and _ubo.is_valid() and _lut0.is_valid() and _lut1.is_valid() and _tv.is_valid()):
			release_rt()
			failed = true
			return
		lut0.texture_rd_rid = _lut0
		lut1.texture_rd_rid = _lut1
		tv.texture_rd_rid = _tv
		_dirty = true
	if not _kernel.valid() or not _lut0.is_valid(): return
	_values = values
	_ms_tex = ms
	_ecl_tex = ecl_tab
	var ms_rid := RenderingServer.texture_get_rd_texture(ms.get_rid()) if ms != null else RID()
	if ms_rid != _last_ms_rid:
		dispatched = false
		_dirty = true
	elif values != _last_values:
		_dirty = true

func invalidate_rt() -> void:
	dispatched = false
	_dirty = true

func _render_callback(_type: int, _data: RenderData) -> void:
	if not _dirty or failed or _kernel == null or not _kernel.valid() or not _lut0.is_valid(): return
	if _ms_tex == null or _values.size() != FLOATS: return
	var ms_rid := RenderingServer.texture_get_rd_texture(_ms_tex.get_rid())
	if not ms_rid.is_valid(): return
	var ecl_rid := RenderingServer.texture_get_rd_texture(_ecl_tex.get_rid())
	if not ecl_rid.is_valid(): return
	var bytes := _values.to_byte_array()
	RDU.rd().buffer_update(_ubo, 0, bytes.size(), bytes)
	var uniforms: Array[RDUniform] = [
		RDU.u_sampled(0, _ms_sampler, ms_rid),
		RDU.u_image(1, _lut0),
		RDU.u_image(2, _lut1),
		RDU.u_image(3, _tv),
		RDU.u_ubo(4, _ubo),
		RDU.u_sampled(5, _ms_sampler, ecl_rid),
	]
	RDU.dispatch(_kernel, uniforms, LUT_W, LUT_H, PackedByteArray(), RID(), 8, 4)
	_last_values = _values.duplicate()
	_last_ms_rid = ms_rid
	_dirty = false
	dispatched = true

func release_rt() -> void:
	lut0.texture_rd_rid = RID()
	lut1.texture_rd_rid = RID()
	tv.texture_rd_rid = RID()
	for rid in [_lut0, _lut1, _tv, _ubo, _ms_sampler]:
		RDU.free_rid(rid)
	if _kernel != null: _kernel.release()
	_kernel = null
	_lut0 = RID(); _lut1 = RID(); _tv = RID(); _ubo = RID(); _ms_sampler = RID()
	_last_values.clear()
	_last_ms_rid = RID()
	_ms_tex = null
	_ecl_tex = null
	_dirty = true
	dispatched = false
