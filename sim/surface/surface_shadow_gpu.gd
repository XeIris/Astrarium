class_name SurfaceShadowGPU
extends RefCounted

# Cached GPU terrain shadow visibility maps (near + far grids, 384x384 R8) built by
# shaders/surface/shadow_map.glsl whenever uSunDir or uSunAng changes, so ground.gdshader
# and rock.gdshader read one bilinear texel where they would otherwise march the grids.

const SHADER := "res://shaders/surface/shadow_map.glsl"
const RES := 384
# Rebuild when Sun direction turns past 1e-4 rad (~0.006 deg).
const DIR_COS_THRESH := 0.999999995

var near_tex := Texture2DRD.new()
var far_tex := Texture2DRD.new()
var ready := false
## Set on the render thread when the kernel cannot be built; the site then drops back to
## the shaders' inline march (uShadowMap = 0).
var failed := false

var _near_h_rid: RID
var _far_h_rid: RID
var _near_half := 3200.0
var _far_half := 60000.0
var _radius := 6.371e6
var _top := 1.0e4

var _kernel: RDU.Kernel = null
var _sampler := RID()
var _near_vis := RID()
var _far_vis := RID()
var _valid := false
var _last_sun := Vector3.ZERO
var _last_ang := -1.0

func _init(near_h: ImageTexture, far_h: ImageTexture, near_half: float, far_half: float, radius: float, top: float) -> void:
	_near_h_rid = near_h.get_rid()
	_far_h_rid = far_h.get_rid()
	_near_half = near_half
	_far_half = far_half
	_radius = radius
	_top = top
	if not RDU.available(): return
	RenderingServer.call_on_render_thread(_init_rt)

func update(sun_dir: Vector3, sun_ang: float) -> void:
	if not RDU.available(): return
	var sun := sun_dir.normalized()
	if _valid and sun.dot(_last_sun) >= DIR_COS_THRESH and absf(sun_ang - _last_ang) <= 1e-6:
		return
	_valid = true
	_last_sun = sun
	_last_ang = sun_ang
	RenderingServer.call_on_render_thread(_run_rt.bind(sun, sun_ang))

func dispose() -> void:
	ready = false
	_valid = false
	if not RDU.available(): return
	RenderingServer.call_on_render_thread(_free_rt)

static func _make_r8(nn: int) -> RID:
	var f := RDTextureFormat.new()
	f.width = nn
	f.height = nn
	f.format = RenderingDevice.DATA_FORMAT_R8_UNORM
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT \
		| RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	return RDU.rd().texture_create(f, RDTextureView.new())

func _init_rt() -> void:
	_kernel = RDU.Kernel.new(SHADER)
	if not _kernel.valid():
		failed = true
		return
	var ss := RDSamplerState.new()
	ss.mag_filter = RenderingDevice.SAMPLER_FILTER_NEAREST
	ss.min_filter = RenderingDevice.SAMPLER_FILTER_NEAREST
	ss.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	ss.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	_sampler = RDU.rd().sampler_create(ss)
	_near_vis = _make_r8(RES)
	_far_vis = _make_r8(RES)
	RDU.rd().texture_clear(_near_vis, Color(1, 1, 1, 1), 0, 1, 0, 1)
	RDU.rd().texture_clear(_far_vis, Color(1, 1, 1, 1), 0, 1, 0, 1)
	near_tex.texture_rd_rid = _near_vis
	far_tex.texture_rd_rid = _far_vis
	ready = true

func _run_rt(sun: Vector3, sun_ang: float) -> void:
	if not ready: return
	var nh := RenderingServer.texture_get_rd_texture(_near_h_rid)
	var fh := RenderingServer.texture_get_rd_texture(_far_h_rid)
	if not nh.is_valid() or not fh.is_valid():
		# Not uploaded yet: let the next update dispatch again rather than keep the cleared map.
		_valid = false
		return
	var dev := RDU.rd()
	var u_near: Array[RDUniform] = [RDU.u_sampled(0, _sampler, nh), RDU.u_sampled(1, _sampler, fh), RDU.u_image(2, _near_vis)]
	var u_far: Array[RDUniform] = [RDU.u_sampled(0, _sampler, nh), RDU.u_sampled(1, _sampler, fh), RDU.u_image(2, _far_vis)]
	var s_near := UniformSetCacheRD.get_cache(_kernel.shader, 0, u_near)
	var s_far := UniformSetCacheRD.get_cache(_kernel.shader, 0, u_far)
	var g := (RES + 7) / 8
	var cl := dev.compute_list_begin()
	dev.compute_list_bind_compute_pipeline(cl, _kernel.pipeline)
	var p_near := RDU.pack([sun.x, sun.y, sun.z, sun_ang, _near_half, _far_half, _radius, _top, _near_half, float(RES), 0.0, 0.0])
	dev.compute_list_bind_uniform_set(cl, s_near, 0)
	dev.compute_list_set_push_constant(cl, p_near, p_near.size())
	dev.compute_list_dispatch(cl, g, g, 1)
	var p_far := RDU.pack([sun.x, sun.y, sun.z, sun_ang, _near_half, _far_half, _radius, _top, _far_half, float(RES), 0.0, 0.0])
	dev.compute_list_bind_uniform_set(cl, s_far, 0)
	dev.compute_list_set_push_constant(cl, p_far, p_far.size())
	dev.compute_list_dispatch(cl, g, g, 1)
	dev.compute_list_end()

func _free_rt() -> void:
	near_tex.texture_rd_rid = RID()
	far_tex.texture_rd_rid = RID()
	for r in [_near_vis, _far_vis, _sampler]:
		RDU.free_rid(r)
	_near_vis = RID()
	_far_vis = RID()
	_sampler = RID()
	if _kernel != null: _kernel.release()
	_kernel = null
