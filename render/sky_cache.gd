class_name SkyCache
extends RefCounted

# Per-direction cache of the sky's diffuse emission and dust depth (sky_diffuseAdd
# and sky_tau in sky.gdshaderinc). Point sources and the star-density field stay
# analytic: docs/physics/sky.md#the-diffuse-cache.

## Texels per face edge: about 2.7 mrad at a face centre, several texels across the
## finest diffuse noise and the edge-on radio plane of solar's J2000 frame.
## One RGBA16F atlas of 3x2 faces uses 28.3 MB.
const FACE := 768
## Uniforms the cached layers read; any change re-renders the cache.
const INPUTS := ["uGalNormal", "uGalCenter", "uGalEast", "uVisibleBand", "uExtCoef",
	"uGlow", "uBulge", "uDust", "uHii", "uRefl", "uBandScaleH", "uBulgeSize",
	"uwSynch", "uwH21", "uwCmb", "uwDustEm", "uwGlow", "uwBulge", "uwHii", "uwRefl",
	"uwXrayBg", "uwPion"]

enum { STALE, RENDERING, READY }

## False evaluates every layer live (checks compare the two paths).
var enabled := true
var state := STALE
var viewport: SubViewport
## The generator material; it belongs in pipe.sky_materials to receive sky uniforms.
var material: ShaderMaterial
var _parent: SubViewport
var _users: Array
var _accel_users: Array
var _signature := []
var _cell_mask := RID()
var _cluster_idx := RID()
var _cell_mask_tex := Texture2DRD.new()
var _cluster_idx_tex := Texture2DRD.new()
var _released := false

## `parent` must render after the cache: a child viewport is drawn before its parent.
## `users` are the sky materials that sample the diffuse cache; `accel_users` also receive
## the static spatial acceleration indices (empty defaults to `users`).
func _init(parent: SubViewport, users: Array, accel_users: Array = []) -> void:
	_parent = parent
	_users = users
	_accel_users = users if accel_users.is_empty() else accel_users
	viewport = SubViewport.new()
	viewport.name = "SkyCache"
	viewport.size = Vector2i(3 * FACE, 2 * FACE)
	viewport.use_hdr_2d = true
	viewport.disable_3d = true
	# An opaque viewport forces alpha to 1, and alpha holds the dust depth.
	viewport.transparent_bg = true
	viewport.gui_disable_input = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	material = ShaderMaterial.new()
	material.shader = load("res://shaders/sky/sky_cache.gdshader")
	material.set_shader_parameter("uCacheFace", float(FACE))
	var rect := ColorRect.new()
	rect.size = Vector2(viewport.size)
	rect.material = material
	viewport.add_child(rect)
	parent.add_child(viewport)
	for m in users:
		m.set_shader_parameter("uSkyCache", viewport.get_texture())
	_publish(0.0)
	RenderingServer.call_on_render_thread(_build_accel_rt)

func _build_accel_rt() -> void:
	if not RDU.available() or _released: return
	var dev := RDU.rd()
	_cell_mask = RDU.make_tex(1536, 1024, RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM)
	_cluster_idx = RDU.make_tex(768, 256, RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM)
	var gen := RDU.Kernel.new("res://shaders/sky/sky_accel_build.glsl")
	if gen.valid() and _cell_mask.is_valid() and _cluster_idx.is_valid():
		var us := dev.uniform_set_create([RDU.u_image(0, _cell_mask), RDU.u_image(1, _cluster_idx)], gen.shader, 0)
		if us.is_valid():
			var cl := dev.compute_list_begin()
			dev.compute_list_bind_compute_pipeline(cl, gen.pipeline)
			dev.compute_list_bind_uniform_set(cl, us, 0)
			dev.compute_list_dispatch(cl, 192, 128, 1)
			dev.compute_list_end()
			dev.free_rid(us)
			_cell_mask_tex.texture_rd_rid = _cell_mask
			_cluster_idx_tex.texture_rd_rid = _cluster_idx
			call_deferred("_bind_accel")
		else:
			RDU.free_rid(_cell_mask); RDU.free_rid(_cluster_idx)
			_cell_mask = RID(); _cluster_idx = RID()
	else:
		RDU.free_rid(_cell_mask); RDU.free_rid(_cluster_idx)
		_cell_mask = RID(); _cluster_idx = RID()
	gen.release()

func _bind_accel() -> void:
	if _released: return
	for m in _accel_users:
		if m != null:
			(m as ShaderMaterial).set_shader_parameter("uSkyCellMask", _cell_mask_tex)
			(m as ShaderMaterial).set_shader_parameter("uSkyClusterTex", _cluster_idx_tex)
			(m as ShaderMaterial).set_shader_parameter("uSkyMaskReady", true)

func release() -> void:
	_released = true
	RenderingServer.call_on_render_thread(func():
		_cell_mask_tex.texture_rd_rid = RID()
		_cluster_idx_tex.texture_rd_rid = RID()
		RDU.free_rid(_cell_mask)
		RDU.free_rid(_cluster_idx)
		_cell_mask = RID()
		_cluster_idx = RID())

## Once per frame before the sky renders. An input change waits for one unchanged
## frame (a dragged slider must not re-render every frame), then renders once; rays
## evaluate live until that render has completed. Nothing advances while the parent
## (and so the sky) is not drawn.
func sync() -> void:
	if _parent.render_target_update_mode == SubViewport.UPDATE_DISABLED: return
	var signature := INPUTS.map(func(n: String): return material.get_shader_parameter(n))
	if signature != _signature or not enabled:
		_signature = signature
		if state != STALE:
			state = STALE
			_publish(0.0)
		return
	if state == STALE:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		state = RENDERING
	elif state == RENDERING:
		state = READY
		_publish(float(FACE))

func _publish(face: float) -> void:
	for m in _users:
		m.set_shader_parameter("uSkyCacheFace", face)
