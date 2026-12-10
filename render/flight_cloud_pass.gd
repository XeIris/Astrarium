class_name FlightCloudPass
extends CompositorEffect

const SHADER := "res://shaders/flight/clouds_march.glsl"
# The std140 block in clouds_march.glsl uses one vec4 slot per scalar or
# vector, three for the planet basis, then four more for the camera.
const PARAMS: Array[StringName] = [
	&"uCloudCoverage", &"uCloudZ", &"uCloudItcz", &"uCloudBase", &"uCloudTop",
	&"uCloudSigma", &"uLocalToPlanet", &"uPlanetR", &"uCloudWind", &"uClearAt",
	&"uClearR", &"uCamLocal", &"uSunDir", &"uSunColor", &"uSkyTop", &"uSkyNight",
	&"uSkyBottom", &"uBounce", &"uHaze", &"uHazeDensity", &"uHazeRho", &"uMaxDist",
	&"uSteps", &"uLightSteps", &"uDetail", &"uPixAngle", &"uLightFirst", &"uCovReuse",
]
const NOISE: Array[StringName] = [&"uCloudShape", &"uCloudWorley", &"uCloudDetail"]
const UNIFORM_BYTES := (28 + 2 + 4) * 16

var color := Texture2DRD.new()
var clip := Texture2DRD.new()
var failed := false

var _input := Vector2i.ZERO
var _target := Vector2i.ZERO
var _color := RID()
var _clip := RID()
var _ubo := RID()
var _depth_sampler := RID()
var _noise_sampler := RID()
var _march: RDU.Kernel
var _values := PackedFloat32Array()
var _noise: Array[Texture3D] = []
var _planes := Vector2.ZERO
var _set := RID()
var _set_key: Array = []

static func available() -> bool:
	return RDU.available() and RenderingServer.get_current_rendering_method() == "forward_plus"

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_PRE_TRANSPARENT
	access_resolved_depth = true
	enabled = false

func prepare(mat: ShaderMaterial, viewport: SubViewport, camera: Camera3D) -> void:
	var input := RenderPipeline.render_extent(viewport)
	mat.set_shader_parameter("uCloudInputSize", input)
	var values := PackedFloat32Array()
	values.resize(34 * 4)
	var idx := 0
	for param in PARAMS:
		var value: Variant = mat.get_shader_parameter(param)
		if param == &"uLocalToPlanet":
			# Always reserve 3 vec4 columns even if uLocalToPlanet has not been bound yet.
			var b: Basis = value if value is Basis else Basis.IDENTITY
			for i in 3:
				var column: Vector3 = b[i]
				values[idx] = column.x; values[idx + 1] = column.y; values[idx + 2] = column.z
				idx += 4
		elif value is Vector3:
			var v := value as Vector3
			values[idx] = v.x; values[idx + 1] = v.y; values[idx + 2] = v.z
			idx += 4
		else:
			values[idx] = float(value) if value != null else 0.0
			idx += 4
	var noise: Array[Texture3D] = []
	for param in NOISE:
		noise.append(mat.get_shader_parameter(param))
	RenderingServer.call_on_render_thread(
		_prepare_rt.bind(input, values, noise, Vector2(camera.near, camera.far)))

func _prepare_rt(input: Vector2i, values: PackedFloat32Array, noise: Array[Texture3D], planes: Vector2) -> void:
	if failed: return
	_input = input
	_values = values
	_noise = noise
	_planes = planes
	if _march == null:
		_march = RDU.Kernel.new(SHADER)
		if not _march.valid():
			failed = true
			return
		var sampler := RDSamplerState.new()
		_depth_sampler = RDU.rd().sampler_create(sampler)
		sampler.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
		sampler.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
		sampler.mip_filter = RenderingDevice.SAMPLER_FILTER_NEAREST
		sampler.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
		sampler.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
		sampler.repeat_w = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
		_noise_sampler = RDU.rd().sampler_create(sampler)
		_ubo = RDU.rd().uniform_buffer_create(UNIFORM_BYTES)
		if not (_depth_sampler.is_valid() and _noise_sampler.is_valid() and _ubo.is_valid()):
			release_rt()
			failed = true
			return
	if not _march.valid(): return
	var target := (input + Vector2i.ONE) / 2
	if target == _target: return

	# Replace the wrappers before the renderer builds this frame's material sets.
	var format := RDTextureFormat.new()
	format.width = target.x
	format.height = target.y
	format.format = RDU.RGBA16F
	format.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT \
		| RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	var next_color := RDU.rd().texture_create(format, RDTextureView.new())
	var next_clip := RDU.make_tex(target.x, target.y, RenderingDevice.DATA_FORMAT_R32_SFLOAT)
	if not next_color.is_valid() or not next_clip.is_valid():
		RDU.free_rid(next_color)
		RDU.free_rid(next_clip)
		return
	color.texture_rd_rid = next_color
	clip.texture_rd_rid = next_clip
	_free_set()
	RDU.free_rid(_color)
	RDU.free_rid(_clip)
	_color = next_color
	_clip = next_clip
	_target = target

func _render_callback(_type: int, data: RenderData) -> void:
	if not _color.is_valid() or not _clip.is_valid(): return
	var buffers := data.get_render_scene_buffers() as RenderSceneBuffersRD
	if buffers == null or buffers.get_internal_size() != _input or _target != (_input + Vector2i.ONE) / 2:
		_invalidate_rt()
		return
	var depth := buffers.get_depth_layer(0)
	if not depth.is_valid():
		_invalidate_rt()
		return
	var key := [depth, _color, _clip]
	for i in _noise.size():
		var source := RenderingServer.texture_get_rd_texture(_noise[i].get_rid()) if _noise[i] != null else RID()
		if not source.is_valid():
			_invalidate_rt()
			return
		key.append(source)
	if key != _set_key or not RDU.rd().uniform_set_is_valid(_set):
		_free_set()
		var uniforms: Array[RDUniform] = [RDU.u_sampled(0, _depth_sampler, depth)]
		for i in _noise.size():
			uniforms.append(RDU.u_sampled(i + 1, _noise_sampler, key[3 + i]))
		uniforms.append(RDU.u_image(4, _color))
		uniforms.append(RDU.u_image(5, _clip))
		uniforms.append(RDU.u_ubo(6, _ubo))
		_set = RDU.rd().uniform_set_create(uniforms, _march.shader, 0)
		_set_key = key
		if not _set.is_valid():
			_invalidate_rt()
			return

	var scene := data.get_render_scene_data()
	var view := scene.get_cam_projection()
	var basis := scene.get_cam_transform().basis
	var o := 30 * 4
	_values[o] = absf(view.x.x); _values[o + 1] = absf(view.y.y); _values[o + 2] = _planes.x; _values[o + 3] = _planes.y
	for i in 3:
		var column: Vector3 = basis[i]
		var k := (31 + i) * 4
		_values[k] = column.x; _values[k + 1] = column.y; _values[k + 2] = column.z; _values[k + 3] = 0.0
	var bytes := _values.to_byte_array()
	RDU.rd().buffer_update(_ubo, 0, bytes.size(), bytes)
	var dev := RDU.rd()
	if RDU.profiling: dev.capture_timestamp("astrarium:start:" + _march.path)
	var cl := dev.compute_list_begin()
	dev.compute_list_bind_compute_pipeline(cl, _march.pipeline)
	dev.compute_list_bind_uniform_set(cl, _set, 0)
	dev.compute_list_dispatch(cl, ceili(float(_target.x) / 8.0), ceili(float(_target.y) / 4.0), 1)
	dev.compute_list_end()
	if RDU.profiling: dev.capture_timestamp("astrarium:end:" + _march.path)

# Godot frees a uniform set with any texture it names (the depth buffer on a reconfigure,
# a rebuilt noise volume), so the cached set may already be gone.
func _free_set() -> void:
	if _set.is_valid() and RDU.available() and RDU.rd().uniform_set_is_valid(_set):
		RDU.rd().free_rid(_set)
	_set = RID()
	_set_key.clear()

func _invalidate_rt() -> void:
	# A skipped dispatch must never composite a previous camera's cloud layer.
	RDU.rd().texture_clear(_color, Color(-1.0, -1.0, -1.0, -1.0), 0, 1, 0, 1)

func release_rt() -> void:
	color.texture_rd_rid = RID()
	clip.texture_rd_rid = RID()
	_free_set()
	for rid in [_color, _clip, _ubo, _depth_sampler, _noise_sampler]:
		RDU.free_rid(rid)
	if _march != null: _march.release()
	_march = null
	_color = RID()
	_clip = RID()
	_ubo = RID()
	_depth_sampler = RID()
	_noise_sampler = RID()
	_noise.clear()
	_input = Vector2i.ZERO
	_target = Vector2i.ZERO
