class_name PostFX
extends RefCounted

# HDR compose, optional surface/band passes, bloom, then one ACES/sRGB output.
# Pass order and temperature-alpha contract: docs/godot.md.

const MIPS := 5

## The settings panel's defaults (FX_DEFAULTS), applied before the first frame.
var bloom := 0.55
## Camera exposure is applied once, after the HDR passes and before ACES.
var exposure := 1.0
var flight_exposure := 1.0
var threshold := 1.0
var knee := 0.7
## The most the bloom takes from one pixel, or 0 for all of it.
var cap := 0.0
var radius := 1.0
var vignette := 0.35
var grain := 0.02
var galaxy_photo := 0.0

var band := Spectrum.VISIBLE_BAND
var _scene_max_t := 5800.0
var _theta := 0.0
var _tref := 5800.0
const STRETCH := 120.0

var _w := 1
var _h := 1
var _rw := 1
var _rh := 1
var _sampler := RID()
var _hdr := RID()         # composed HDR buffer
var _hdr2 := RID()        # surface-composited HDR buffer
var _banded := RID()
var _down: Array[RID] = []
var _up: Array[RID] = []
var _dsz: Array[Vector2i] = []
var _final := RID()
var final_tex := Texture2DRD.new()

var k_compose: RDU.Kernel
var k_remap: RDU.Kernel
var k_bright: RDU.Kernel
var k_down: RDU.Kernel
var k_up: RDU.Kernel
var k_composite: RDU.Kernel

func _init() -> void:
	RenderingServer.call_on_render_thread(_init_rt)

func _init_rt() -> void:
	_sampler = RDU.linear_sampler()
	k_compose = RDU.Kernel.new("res://shaders/post/compose.glsl")
	k_remap = RDU.Kernel.new("res://shaders/post/remap.glsl")
	k_bright = RDU.Kernel.new("res://shaders/post/bright.glsl")
	k_down = RDU.Kernel.new("res://shaders/post/down.glsl")
	k_up = RDU.Kernel.new("res://shaders/post/up.glsl")
	k_composite = RDU.Kernel.new("res://shaders/post/composite.glsl")
	_apply_band_gain()

## Switch the imaging band. VISIBLE_BAND bypasses the remap entirely.
func set_band(i: int) -> Dictionary:
	band = clampi(i, 0, Spectrum.BANDS.size() - 1)
	_apply_band_gain()
	return Spectrum.BANDS[band]

## The hottest emitter's temperature, which anchors the band gain (expose for the
## brightest target, or a 5000 K scene is black above the visible).
func set_scene_temp(t: float) -> void:
	if not (t > 0.0) or absf(t - _scene_max_t) < _scene_max_t * 0.01:
		return
	_scene_max_t = t
	_apply_band_gain()

func _apply_band_gain() -> void:
	var d := Spectrum.band_uniform_data(band, _scene_max_t)
	_theta = d.theta
	_tref = d.tref

func set_size(w: int, h: int) -> void:
	_w = maxi(w, 1); _h = maxi(h, 1)
	RenderingServer.call_on_render_thread(_resize_rt.bind(_w, _h))

func size() -> Vector2i:
	return Vector2i(_w, _h)

## Rebind before freeing: freeing an RD texture a Texture2DRD still wraps frees the
## engine's views too ("Attempted to free invalid ID" on every resize).
func _resize_rt(w: int, h: int) -> void:
	_rw = w; _rh = h
	# Keep intermediate targets lazy until a pass needs them.
	var had_hdr := _hdr.is_valid()
	var had_hdr2 := _hdr2.is_valid()
	var had_banded := _banded.is_valid()
	var old: Array[RID] = [_hdr, _final]
	if had_hdr2: old.append(_hdr2)
	if had_banded: old.append(_banded)
	old.append_array(_down); old.append_array(_up)
	_hdr = RDU.make_tex(_rw, _rh) if had_hdr else RID()
	_hdr2 = RDU.make_tex(_rw, _rh) if had_hdr2 else RID()
	_banded = RDU.make_tex(_rw, _rh) if had_banded else RID()
	_final = RDU.make_tex(_rw, _rh, RDU.RGBA8)
	final_tex.texture_rd_rid = _final
	for r in old:
		RDU.free_rid(r)
	_down.clear(); _up.clear(); _dsz.clear()
	var mw := _rw; var mh := _rh
	for i in MIPS:
		mw = maxi(1, mw / 2); mh = maxi(1, mh / 2)
		_dsz.append(Vector2i(mw, mh))
		_down.append(RDU.make_tex(mw, mh))
		_up.append(RDU.make_tex(mw, mh))

func _ensure_optional_targets(surface: bool, spectral: bool) -> void:
	if surface and not _hdr2.is_valid():
		_hdr2 = RDU.make_tex(_rw, _rh)
	if spectral and not _banded.is_valid():
		_banded = RDU.make_tex(_rw, _rh)

## Release every RD resource. The wrapper is emptied first, for the reason
## _resize_rt gives.
func release() -> void:
	RenderingServer.call_on_render_thread(_free_rt)

func _free_rt() -> void:
	final_tex.texture_rd_rid = RID()
	for r in [_hdr, _hdr2, _banded, _final, _sampler]:
		RDU.free_rid(r)
	for r in _down + _up:
		RDU.free_rid(r)
	_hdr = RID(); _hdr2 = RID(); _banded = RID(); _final = RID(); _sampler = RID()
	_down.clear(); _up.clear(); _dsz.clear()
	for k in [k_compose, k_remap, k_bright, k_down, k_up, k_composite]:
		if k: k.release()
	k_compose = null; k_remap = null; k_bright = null; k_down = null; k_up = null; k_composite = null

## Run the chain. Render thread only. `inputs`: scene, temp, local (RD RIDs; may be
## invalid), local_coverage (optional pre-upscale alpha), glow (optional diffuse
## galaxy viewport), mode (0/1/2), use_temp,
## surface (dispatch(src, dst, w, h) or null), capture_hdr (raw composed readback),
## time (for grain).
func render_rt(inputs: Dictionary) -> void:
	if k_composite == null or not _final.is_valid():
		return
	var scene: RID = inputs.scene
	if not scene.is_valid():
		return
	var temp: RID = inputs.get("temp", RID())
	var local: RID = inputs.get("local", RID())
	var coverage: RID = inputs.get("local_coverage", RID())
	var glow: RID = inputs.get("glow", RID())
	var has_local := local.is_valid()
	if not temp.is_valid(): temp = scene
	if coverage.is_valid(): temp = coverage
	if glow.is_valid(): local = glow
	if not local.is_valid(): local = scene
	var surface = inputs.get("surface", null)
	var use_spectral := band != Spectrum.VISIBLE_BAND
	_ensure_optional_targets(surface != null, use_spectral)

	# Bloom and tone mapping only read RGB. A single visible viewport (including a
	# 100%-opaque daytime local_vp) can feed them directly unless composed alpha is needed.
	var local_opaque: bool = bool(inputs.get("local_opaque", false)) and int(inputs.mode) == 1 and has_local
	var src := local if local_opaque else scene
	if use_spectral or surface != null or glow.is_valid() or (int(inputs.mode) == 1 and not local_opaque) or inputs.capture_hdr:
		if not _hdr.is_valid(): _hdr = RDU.make_tex(_rw, _rh)
		# When scene_vp was disabled for an opaque daytime local_vp, copy local directly rather than
		# blending against stale scene_vp pixels during capture_hdr.
		var compose_scene := local if local_opaque else scene
		var compose_mode := 2.0 if local_opaque else float(inputs.mode)
		RDU.dispatch(k_compose, [
			RDU.u_sampled(0, _sampler, compose_scene), RDU.u_sampled(1, _sampler, temp),
			RDU.u_sampled(2, _sampler, local), RDU.u_image(3, _hdr)],
			_rw, _rh, RDU.pack([compose_mode, 1.0 if inputs.use_temp else 0.0, 1.0 if glow.is_valid() else 0.0, 1.0 if coverage.is_valid() else 0.0]), RID(), 8, 4)
		src = _hdr

	# 0b. the surface view's atmosphere composites over the scene it was given
	if surface != null:
		surface.dispatch(src, _hdr2, _rw, _rh)
		src = _hdr2

	# 1. spectral re-imaging, before bloom (bloom is the instrument's PSF on the band
	# image).
	if band != Spectrum.VISIBLE_BAND:
		RDU.dispatch(k_remap, [RDU.u_sampled(0, _sampler, src), RDU.u_image(1, _banded)],
			_rw, _rh, RDU.pack([_theta, _tref, band, STRETCH]), RID(), 8, 4)
		src = _banded

	# 2. bright pass into mip 0 (half resolution)
	RDU.dispatch(k_bright, [RDU.u_sampled(0, _sampler, src), RDU.u_image(1, _down[0])],
		_dsz[0].x, _dsz[0].y, RDU.pack([1.0 / _rw, 1.0 / _rh, threshold, knee, cap, 0.0, 0.0, 0.0]))

	# 3. progressive downsample
	for i in range(1, MIPS):
		RDU.dispatch(k_down, [RDU.u_sampled(0, _sampler, _down[i - 1]), RDU.u_image(1, _down[i])],
			_dsz[i].x, _dsz[i].y, RDU.pack([1.0 / _dsz[i - 1].x, 1.0 / _dsz[i - 1].y]))

	# 4. upsample + accumulate back up the chain
	var acc: RID = _down[MIPS - 1]
	for i in range(MIPS - 1, 0, -1):
		RDU.dispatch(k_up, [RDU.u_sampled(0, _sampler, acc), RDU.u_sampled(1, _sampler, _down[i - 1]),
			RDU.u_image(2, _up[i - 1])],
			_dsz[i - 1].x, _dsz[i - 1].y, RDU.pack([1.0 / _dsz[i].x, 1.0 / _dsz[i].y, radius]))
		acc = _up[i - 1]

	# 5. composite to 8-bit sRGB
	RDU.dispatch(k_composite, [RDU.u_sampled(0, _sampler, src), RDU.u_sampled(1, _sampler, acc),
		RDU.u_image(2, _final)],
		_rw, _rh, RDU.pack([bloom, exposure * (flight_exposure if int(inputs.mode) == 1 else 1.0),
			vignette, grain, inputs.get("time", 0.0), galaxy_photo if not use_spectral else 0.0]), RID(), 8, 4)

## Read the last composited frame back (RENDER THREAD, after the hook ran).
func read_final_rt() -> Image:
	var data := RDU.rd().texture_get_data(_final, 0)
	return Image.create_from_data(_rw, _rh, false, Image.FORMAT_RGBA8, data)

## Read the composed HDR buffer after a capture_hdr request (debug/art checks).
func read_hdr_rt() -> Image:
	var data := RDU.rd().texture_get_data(_hdr, 0)
	return Image.create_from_data(_rw, _rh, false, Image.FORMAT_RGBAH, data)
