extends Node

# How the galactic scene draws, judged in the rendered frame (docs/physics/galaxies.md):
# the glow shader's face-on surface brightness against the same integral done on the
# CPU in double, and the hand-over between drawn stars and the glow, whose flux must
# match. Windowed, because it reads the GPU's frame and must see SHADER ERRORs.
#   Godot --path . --resolution 1280x720 res://tools/galaxylookcheck.tscn -- [dump=/abs/dir]

const Catch = preload("res://tools/coursecheck.gd").Catch

## Views of the solar neighbourhood averaged for the hand-over, each a fresh draw of
## the lattice; and the shell measured, so that the nearest star cannot dominate.
const HANDOVER_VIEWS := 48
const INNER := 0.005
const HANDOVER_TOL := 0.06
const PROFILE_TOL := 0.04
## Rows across the dust lane, as offsets from the frame's centre row: edge-on from
## outside, and from the Sun, where the lane sits ~210 px above the centre and in-plane
## steps are optically thick. Columns spread over ±EDGE_HALF_PX; the CPU marches
## EDGE_SAMPLES (an in-plane ray's asinh spacing is otherwise ~0.4 kpc), and through the
## measured dust around the Sun four times as many: its clouds at a few hundred pc move the
## lane rows 0.8 % between 3000 and 12000.
const DUST_ROWS := {"edge": [-24, -8, -3, 0, 3, 8, 24], "sun": [-280, -240, -215, -205, -190, -160, -100, 0],
	"near": [-240, -120, -60, -20, 0, 20, 60, 120, 240], "fade": [-280, -240, -215, -190, -160, -100, 0]}
## "near" looks back at the Sun from NEAR_KPC away, through the measured dust on its grid; "fade"
## from FADE_KPC, where the shells and the grid share it.
const NEAR_KPC := 0.3
const FADE_KPC := 0.02
const EDGE_COLUMNS := 48
const EDGE_HALF_PX := 320
const EDGE_SAMPLES := 3000
const LOCAL_DUST_SAMPLES := 12000
const EDGE_EXPOSURE := 0.05
## From the Sun the glow's steps gather about the camera, where the arm dust in the plane
## changes most: 0.3 % against a converged CPU march (12000 samples agree with 3000). Spread
## evenly over the box's chord they read 7 % bright in the lane. That leaves the lane rows
## sensitive to how a step attenuates: lit at its midpoint instead of by its mean they read 1 %.
## Those hold for the model's dust alone. Through the measured dust ("sun+map") the march takes
## a step per shell, each even, read at its middle: 0.8 %. Keeping the model's dust in the
## shells reads 29 %, each shell's density from the next shell out 16 %.
const DUST_TOL := {"edge": 0.04, "sun": 0.006}
## Through the measured dust: the CPU's 12000 samples agree with 24000 to 0.1 %, and the GPU's
## shell steps are not jittered, so its 0.8 % is the same from run to run, not noise.
const LOCAL_DUST_TOL := 0.01
## The join: four views from the Sun at a night-sky exposure, each half of it (the drawn
## stars, the glow given up) against the CPU.
const JOIN_EXPOSURE := 1.0
const JOIN_TOL := 0.03
## A neighbour's glow against its CPU integral, at an exposure that keeps it unclipped.
const NEIGHBOUR_EXPOSURE := 0.05
## M104 seen 6° from edge-on through a 20 pc dust ring: as the Milky Way's lane from the Sun.
const TYPE_DUST_TOL := 0.08
## The medium below the map (GalISM), pixel by pixel: the glow's jitter and float sampling
## (M51 0.2 %, M104 1.4 %).
const ISM_PIXEL_TOL := 0.05
## M51's colour in linear light against SDSS (Muñoz-Mateos et al. 2009, J/ApJ/703/1569 table
## 3, NGC 5194): g − r at 18″ to 198″ along the major axis. In Inman et al.'s measured colours
## the drawing is 0.05 mag rms off; in the populations' own it would be 0.087, 0.075 too red.
const M51_SDSS_GR := [[18, 0.63], [36, 0.59], [54, 0.65], [72, 0.61], [90, 0.53], [108, 0.48],
	[126, 0.50], [144, 0.43], [162, 0.41], [180, 0.38], [198, 0.43]]
const M51_COLOUR_TOL := 0.07

var logger := Catch.new()
var stage: Node
var failures := 0
var checks := 0
var dump := ""
signal hdr_ready(img: Image)

func check(label: String, ok: bool) -> void:
	checks += 1
	if not ok: failures += 1
	print("%s %s" % ["ok  " if ok else "FAIL", label])

func settle(frames := 4) -> void:
	for i in frames:
		stage.animate(1.0 / 60.0)
		await RenderingServer.frame_post_draw

## The scene's linear HDR frame, before the post chain.
func hdr() -> Image:
	await settle()
	if stage.pipe.galaxy_glow_size() != stage.pipe.render_size:
		stage.pipe.capture_next(func(img: Image): hdr_ready.emit.call_deferred(img), true)
		return await hdr_ready
	return stage.pipe.scene_vp.get_texture().get_image()

func luma(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b

func mean_luma(img: Image) -> float:
	var s := 0.0
	var w := img.get_width()
	var h := img.get_height()
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			s += luma(img.get_pixel(x, y))
	return s / float((w / 2) * (h / 2))

## Flux in the frame, in units of a centre pixel's solid angle: a star's drawn pixels
## sum to its flux wherever it falls (the point-source rule), but a pixel of glow is
## radiance, and a pixel at tan-plane (x, y) subtends (1 + x² + y²)^−3/2 of the centre's.
func frame_flux(img: Image, extended: bool) -> float:
	var w := img.get_width()
	var h := img.get_height()
	var t := tan(deg_to_rad(stage.cam_fov) * 0.5)
	var s := 0.0
	for y in range(0, h, 2):
		var ty := (1.0 - (float(y) + 0.5) / float(h) * 2.0) * t
		for x in range(0, w, 2):
			var tx := ((float(x) + 0.5) / float(w) * 2.0 - 1.0) * t * float(w) / float(h)
			var k := pow(1.0 + tx * tx + ty * ty, -1.5) if extended else 1.0
			s += luma(img.get_pixel(x, y)) * k
	return s * 4.0

func save(img: Image, tag: String) -> void:
	if dump.is_empty(): return
	var copy := img.duplicate()
	copy.convert(Image.FORMAT_RGBA8)
	copy.save_png(dump.path_join(tag + ".png"))

## Pin the exposure so frames compare: no adaptation, the user's exposure as given.
func pin(v: GalaxyVisual, exposure: float) -> void:
	v.exposure = exposure
	v.adaptation = 1.0
	stage.galaxy._adapted = true
	v.adapt_enabled = false

func finite_frame(img: Image) -> bool:
	for y in img.get_height():
		for x in img.get_width():
			if not is_finite(luma(img.get_pixel(x, y))): return false
	return true

# A flattened catalogue can still look plausible from its calibration view.
func association_depth(v: GalaxyVisual) -> bool:
	if v.associations == null: return false
	var mesh := v.associations.multimesh
	var data := mesh.buffer
	if mesh.instance_count < 1000 or data.size() != mesh.instance_count * 16: return false
	var above := 0
	var below := 0
	var widths := {}
	var bounds := AABB(Vector3(data[3], data[7], data[11]), Vector3.ZERO)
	for i in range(0, data.size(), 16):
		var p := Vector3(data[i + 3], data[i + 7], data[i + 11])
		var light := Vector3(data[i + 12], data[i + 13], data[i + 14])
		var sigma := data[i + 15]
		if not p.is_finite() or not light.is_finite() or not is_finite(sigma): return false
		if light[light.min_axis_index()] < 0.0: return false
		if light == Vector3.ZERO or sigma <= 0.0: return false
		bounds = bounds.expand(p)
		if p.y > 0.025: above += 1
		if p.y < -0.025: below += 1
		widths[sigma] = true
	if v._model_key == "m87":
		return widths.size() >= 3 and bounds.size.z > 5.0 and bounds.size.x > 1.8 and bounds.size.y > 2.0
	return widths.size() >= 3 and mini(above, below) > mesh.instance_count / 10

# At grazing incidence a plane lookup would lose the clouds. Compare the same
# ray paths through a uniform medium, holding exposure and resolved sources fixed.
func edge_clouds(v: GalaxyVisual) -> void:
	stage.galaxy.frame("edge")
	stage.cam.theta = PI / 2.0
	v.show_hii = false
	v.show_tracers = false
	var clumpy := await hdr()
	if v.associations != null:
		v.associations.multimesh.visible_instance_count = 0
		var diffuse := await hdr()
		v.associations.multimesh.visible_instance_count = -1
		var contribution := glow_error(clumpy, diffuse)
		check("M51 associations emit edge-on (%.4f)" % contribution,
			is_finite(contribution) and contribution > 0.01 and finite_frame(clumpy))
	for mat in [v.glow_mat, v.association_mat]:
		mat.set_shader_parameter("uSurveyRadius", 0.0)
	var model_only := await hdr()
	for mat in [v.glow_mat, v.association_mat]:
		mat.set_shader_parameter("uSurveyRadius", v.survey_radius)
	var attenuated := glow_error(clumpy, model_only)
	check("M51 infrared dust changes edge-on light (%.4f)" % attenuated, is_finite(attenuated) and attenuated > 0.001)
	var field = v.glow_mat.get_shader_parameter("uClouds")
	var slices: Array[Image] = []
	for i in 4:
		var slice := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		slice.fill(Color(0.5, 0.5, 0.5, 0.5))
		slices.append(slice)
	var uniform_field := ImageTexture3D.new()
	check("uniform comparison volume created", uniform_field.create(Image.FORMAT_RGBA8, 4, 4, 4, false, slices) == OK)
	v.glow_mat.set_shader_parameter("uClouds", uniform_field)
	if v.association_mat != null: v.association_mat.set_shader_parameter("uClouds", uniform_field)
	var smooth := await hdr()
	v.glow_mat.set_shader_parameter("uClouds", field)
	if v.association_mat != null: v.association_mat.set_shader_parameter("uClouds", field)
	var delta := glow_error(clumpy, smooth)
	check("M51 clouds change edge-on light (%.4f)" % delta, is_finite(delta) and delta > 0.001)
	v.show_hii = true
	v.show_tracers = true

func dust_test_volume(slice: Image) -> ImageTexture3D:
	var volume := ImageTexture3D.new()
	var err := volume.create(slice.get_format(), slice.get_width(), slice.get_height(), 2, false, [slice, slice])
	if err != OK: check("create foreground test volume", false)
	return volume

# Isolate one association so diffuse emission or a change in exposure cannot
# mask a missed dust band. Move the group to vary the phase of the march.
func association_foreground() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(96, 96)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.own_world_3d = true
	add_child(view)
	var camera := Camera3D.new()
	camera.fov = 5.0
	camera.cull_mask = 1
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color.BLACK
	view.add_child(camera)
	var group := MultiMeshInstance3D.new()
	var mesh := MultiMesh.new()
	mesh.mesh = QuadMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_custom_data = true
	mesh.instance_count = 1
	mesh.set_instance_custom_data(0, Color(1, 1, 1, 0.2))
	group.multimesh = mesh
	group.custom_aabb = AABB(Vector3.ONE * -100, Vector3.ONE * 200)
	var mat := ShaderMaterial.new()
	mat.shader = GalaxyVisual.CLUSTER_SHADER
	group.material_override = mat
	view.add_child(group)
	mat.set_shader_parameter("uPix", 2.0 * tan(deg_to_rad(camera.fov) / 2.0) / view.size.y)
	mat.set_shader_parameter("uGain", 0.12)
	mat.set_shader_parameter("uExt", Vector3.ONE)
	var neutral := Image.create(2, 2, false, Image.FORMAT_RGBAF)
	neutral.fill(Color(0.5, 0.5, 0.5, 0.5))
	mat.set_shader_parameter("uClouds", dust_test_volume(neutral))
	var compare := func(label: String, distance: float, field: String, clear: Texture, dusty: Texture) -> void:
		mesh.set_instance_transform(0, Transform3D(Basis.IDENTITY, Vector3.FORWARD * distance))
		var light: Array[float] = []
		for texture in [clear, dusty]:
			mat.set_shader_parameter(field, texture)
			for i in 3: await RenderingServer.frame_post_draw
			light.append(view.get_texture().get_image().get_pixel(48, 48).r)
		check("%s dims the association (%.3f to %.3f)" % [label, light[0], light[1]],
			is_finite(light[0]) and is_finite(light[1]) and light[0] > 0.1 and light[1] < 0.9 * light[0])

	# At 1 kpc per row, rows 47 and 48 occupy z = 16..18 kpc.
	mat.set_shader_parameter("uMedium", GalaxyVisual.MEDIA.find("m31"))
	mat.set_shader_parameter("uSurveyRadius", 31.0)
	mat.set_shader_parameter("uEdge", 35.0)
	mat.set_shader_parameter("uCamLocal", Vector3(-5.9, 0.32, 55.0))
	var slice := Image.create(2, 62, false, Image.FORMAT_R8)
	slice.fill(Color.BLACK)
	var empty := dust_test_volume(slice)
	slice.fill_rect(Rect2i(0, 47, 2, 2), Color(0.22, 0, 0))
	var band := dust_test_volume(slice)
	for depth in [24.2, 24.9, 26.5, 28.1]:
		await compare.call("M31 near-side band from z = -%.1f" % depth, 55.0 + depth, "uSurveyDust", empty, band)

	# Change only the stellar spiral channel, leaving the base dust map blank.
	mat.set_shader_parameter("uSurveyRadius", 0.0)
	mat.set_shader_parameter("uMedium", GalaxyVisual.MEDIA.find("milky_way"))
	mat.set_shader_parameter("uCamLocal", Vector3(13, 0.1, 8))
	mat.set_shader_parameter("uYoung", Vector4(0, 0.05, 0, 1))
	var arm := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	arm.fill(Color.BLACK)
	var blank := ImageTexture.create_from_image(arm)
	arm.fill(Color.BLUE)
	await compare.call("Milky Way arm crest", 8.0, "uArmMap", blank, ImageTexture.create_from_image(arm))
	view.queue_free()

func free_fly_photo(v: GalaxyVisual) -> void:
	var g: GalaxyScene = stage.galaxy
	g.frame("whole")
	stage.set_cam_mode("free")
	stage.cam_pos.set_v(0.0, 0.0, 0.2)
	await settle(1)
	check("Free Fly from a wide orbit fades Photo near the target",
		v.photo == 0.0 and stage.pipe.postfx.galaxy_photo == 0.0)
	stage.set_cam_mode("orbit")
	g.frame("sun")
	await settle(1)
	check("the close solar orbit keeps Photo off", v.photo == 0.0 and stage.pipe.postfx.galaxy_photo == 0.0)
	stage.set_cam_mode("free")
	for distance: float in [2.2, 6.0]:
		stage.cam_pos.copy_from(stage.cam.target)
		stage.cam_pos.z += distance
		await settle(1)
		g.sync_hud()
		var expected := smoothstep(0.4, 4.0, distance)
		check("Free Fly uses the distance to the Sun at %.1f kpc" % distance,
			is_equal_approx(v.photo, expected) and is_equal_approx(stage.pipe.postfx.galaxy_photo, expected)
			and stage.hud.get_el("galDist").text == GalaxyScene.fmt_kpc(distance))
	stage.set_cam_mode("orbit")
	g.frame("whole")

# Test the default photographic rendering, then switch through the same control
# as the observer. The numerical comparisons below measure population light in V.
func photo_mode(key: String) -> void:
	var g: GalaxyScene = stage.galaxy
	g.frame("whole")
	var v := g.visual
	var visuals := [v]
	for nb in g.neighbours: visuals.append(nb.visual)
	for viz: GalaxyVisual in visuals:
		if viz._model_key == "m87":
			check("M87 jet has finite width and extends along all three axes", association_depth(viz))
		elif viz._model_key in ["m51", "ngc5195", "m31", "m33", "smc", "lmc", "milky_way", "m104"]:
			check(viz._model_key + ": finite associations span both sides of the disc", association_depth(viz))
		if viz._model_key in ["m31", "m33", "m51", "lmc", "smc", "milky_way", "m104"]:
			var field := viz.survey_dust
			var layers := 96 if viz._model_key in ["lmc", "smc"] else 24
			check(viz._model_key + ": shared dust volume", field != null and field.get_depth() == layers
				and viz.survey_radius > 0.0 and viz.association_mat != null
				and viz.association_mat.get_shader_parameter("uSurveyDust") == field
				and viz.glow_mat.get_shader_parameter("uSurveyDust") == field
				and (viz.hii_mat == null or viz.hii_mat.get_shader_parameter("uSurveyDust") == field))
		if viz._model_key != "m87":
			var tex = viz.glow_mat.get_shader_parameter("uClouds")
			var medium = viz.glow_mat.get_shader_parameter("uMedium")
			check(viz._model_key + ": galaxy has a 3D cloud field", tex is ImageTexture3D
				and tex.get_depth() == GalaxyVisual.CELLS and medium > 0 and GalaxyVisual.MEDIA[medium] == viz._model_key)
		if viz._model_key == "m31":
			var centres = viz.glow_mat.get_shader_parameter("uCentres")
			check("M32 and M110 have separate light profiles", centres is PackedVector4Array and centres.size() == 2
				and centres[0].w > 0.0 and centres[1].w > 0.0 and centres[0] != centres[1])
	if key in ["gal_m104", "gal_m87"]:
		var expected := 13000 if key == "gal_m87" else 2000
		check(key + ": globular clusters loaded", g._objects != null and g._objects.mesh.surface_get_array_len(0) >= expected)
	if key in ["milky_way", "gal_m104"] and v.association_mat != null:
		# A volume must affect the light after leaving the reference direction.
		stage.cam.theta = 1.12
		stage.cam.phi = 0.94
		await settle(12)
		var observed := await hdr()
		for mat in [v.glow_mat, v.association_mat]:
			mat.set_shader_parameter("uSurveyRadius", 0.0)
		var analytic := await hdr()
		for mat in [v.glow_mat, v.association_mat]:
			mat.set_shader_parameter("uSurveyRadius", v.survey_radius)
		var dust_delta := glow_error(observed, analytic)
		check("%s: survey dust affects oblique light (%.5f)" % [key, dust_delta],
			is_finite(dust_delta) and dust_delta > 0.001)
		g.frame("whole")
	if key == "gal_m87" and v.associations != null:
		stage.cam_fov = 1.186
		var jet := await hdr()
		v.associations.multimesh.visible_instance_count = 0
		var halo := await hdr()
		v.associations.multimesh.visible_instance_count = -1
		var jet_light := glow_error(jet, halo)
		check("M87 optical jet adds light to the halo (%.4f)" % jet_light,
			finite_frame(jet) and finite_frame(halo) and is_finite(jet_light) and jet_light > 0.001)
		g.frame("whole")
	if key == "gal_m51":
		await edge_clouds(v)
		g.frame("whole")
	if key == "gal_m104":
		stage.cam.theta = PI * 0.25
		stage.cam.phi = PI * 0.5 - 0.15
		stage.cam_fov = 13.0
		check("M104 oblique rays through the thin ring stay finite", finite_frame(await hdr()))
		g.frame("whole")
	var first := await hdr()
	save(first, "photo-" + key)
	check(key + ": visible photography is on by default", g.photographic and v.photo == 1.0 and stage.pipe.postfx.galaxy_photo == 1.0)
	if key == "gal_m51":
		stage.set_band(0)
		await settle()
		check("photographic colour stays out of other bands", g.photographic and v.photo == 0.0 and stage.pipe.postfx.galaxy_photo == 0.0)
		stage.set_band(Spectrum.VISIBLE_BAND)
	stage._on_galaxy_action("layer", "photo")
	var plain := await hdr()
	for viz: GalaxyVisual in visuals:
		if viz.associations != null: check(viz._model_key + ": no fitted associations during photometry", not viz.associations.visible)
	var delta := glow_error(first, plain)
	check("%s: Photo changes the frame (%.3f) and turns off for photometry" % [key, delta],
		is_finite(delta) and delta > 0.02 and v.photo == 0.0 and stage.pipe.postfx.galaxy_photo == 0.0)

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("GALAXYLOOKCHECK requires graphical rendering")
		get_tree().quit(1)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("dump=") and arg.trim_prefix("dump=").is_absolute_path():
			dump = arg.trim_prefix("dump=")
		else:
			printerr("GALAXYLOOKCHECK unknown option ", arg)
			get_tree().quit(1)
			return
	if not dump.is_empty() and DirAccess.make_dir_recursive_absolute(dump) != OK:
		printerr("GALAXYLOOKCHECK cannot create ", dump)
		get_tree().quit(1)
		return
	OS.add_logger(logger)
	get_tree().create_timer(600.0).timeout.connect(func():
		printerr("GALAXYLOOKCHECK timed out")
		get_tree().quit(1))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await association_foreground()
	stage = load("res://main.tscn").instantiate()
	stage._cmd["settings"] = "default"
	add_child(stage)
	await get_tree().process_frame
	stage.set_process(false)
	stage._start("sandbox")
	stage.lessons.store = ""
	stage.pipe.set_view_size(Vector2i(1280, 720))
	stage.load_preset("gal_milkyway")
	stage.galaxy.wait_tracers()
	stage.state.paused = true
	var v: GalaxyVisual = stage.galaxy.visual
	check("the scene is up with its tracers", stage.galaxy.active and v != null and stage.galaxy.tracers != null)
	if v != null:
		await views(v)
		await free_fly_photo(v)
		await photo_mode("milky_way")
		await profile(v)
		await through_dust(v, "edge")
		v.local_dust_enabled = false
		await through_dust(v, "sun")
		v.local_dust_enabled = true
		check("the measured dust around the Sun is loaded", not v.local_dust.is_empty() and not (v.local_dust.get("grid", {}) as Dictionary).is_empty())
		if not v.local_dust.is_empty():
			await through_dust(v, "sun", true)
			await through_dust(v, "near", true)
			await through_dust(v, "fade", true)
		await join(v)
		await landmarks()
		await neighbour_profile("m33")
		await neighbour_profile("lmc")
		await handover(v)
		await glow_resolution("sun", true)
		# Last: it loads another scene, so nothing after it may hold the Milky Way's visual.
		await type_dust("gal_m104")
		# Edge-on from 0.9 kpc off the plane: within the medium's layer, outside the galaxy's box.
		await type_dust("gal_m104", "edge")
		await glow_resolution("edge", false)
		await type_dust("gal_m51")
		await type_dust("gal_m87")
	for error in logger.take():
		failures += 1
		printerr("GALAXYLOOKCHECK ENGINE ", error)
	OS.remove_logger(logger)
	print("GALAXYLOOKCHECK DONE checks=%d failures=%d" % [checks, failures])
	get_tree().quit(1 if failures > 0 else 0)

## Compare the moving camera's diffuse layer with the same pose drawn at full resolution.
func glow_resolution(framing: String, reduced: bool) -> void:
	var pipe: RenderPipeline = stage.pipe
	var prior_size := pipe.view_size
	pipe.set_view_size(Vector2i(1920, 1080))
	stage.galaxy.frame(framing)
	var v: GalaxyVisual = stage.galaxy.visual
	pin(v, EDGE_EXPOSURE)
	var matched := true
	var worst := 0.0
	for i in 3:
		stage.cam.theta += float(i) * 0.004
		stage.cam.phi += float(i) * 0.017
		pipe.set_galaxy_glow_quality(false)
		var original := await hdr()
		var pixel_angle := v.last_pix_sr
		pipe.set_galaxy_glow_quality(true)
		var composite := await hdr()
		var expected := Vector2i(1280, 720) if reduced else pipe.render_size
		matched = matched and pipe.galaxy_glow_size() == expected and v.last_pix_sr == pixel_angle
		matched = matched and original.get_size() == pipe.render_size and composite.get_size() == pipe.render_size
		if not matched: break
		if reduced:
			worst = maxf(worst, glow_error(original, composite))
		else:
			matched = original.get_data() == composite.get_data()
		save(composite, "%s-glow-pose-%d" % [framing, i])
	check("%s: glow resolution and point-source footprint at three camera poses" % framing, matched)
	if reduced:
		check("%s: reduced glow luminance error %.2f%% < 3%%" % [framing, worst * 100.0], worst < 0.03)
	v.show_glow = false
	await settle()
	check("%s: hiding glow drops its auxiliary viewport" % framing, pipe.galaxy_glow_size() == pipe.render_size)
	v.show_glow = true
	pipe.set_view_size(prior_size)

func glow_error(original: Image, composite: Image) -> float:
	var light := 0.0
	var diff := 0.0
	for y in range(0, original.get_height(), 4):
		for x in range(0, original.get_width(), 4):
			var base := luma(original.get_pixel(x, y))
			light += base
			diff += absf(luma(composite.get_pixel(x, y)) - base)
	return diff / light if light > 0.0 else INF

# Every framing draws something, brighter at the galaxy than off it.
func views(v: GalaxyVisual) -> void:
	for f in ["whole", "face", "edge", "sun", "centre"]:
		stage.galaxy.frame(f)
		await settle(20)
		var img := await hdr()
		save(img, "view-" + f)
		var w := img.get_width()
		var h := img.get_height()
		var mid := luma(img.get_pixel(w / 2, h / 2))
		var all := mean_luma(img)
		var finite := is_finite(mid) and is_finite(all)
		check("%s: drawn, finite, centre %s over a mean %s" % [f, U.fixed(mid, 3), U.fixed(all, 4)], finite and all > 1e-4 and (f == "sun" or mid > all))

# Face-on, the glow's pixels against the CPU's integral along the same rays.
func profile(v: GalaxyVisual) -> void:
	stage.galaxy.frame("face")
	v.show_tracers = false
	v.show_stars = false
	# The neighbours' glows are not the Milky Way's: the LMC's falls on the outer ring.
	for nb in stage.galaxy.neighbours: nb.hide = true
	pin(v, 0.05)
	var img := await hdr()
	save(img, "profile-face")
	# The background sky's own points are not the glow's.
	v.show_glow = false
	var sky := await hdr()
	v.show_glow = true
	var basis: Basis = stage.cam_basis
	var cam: Vector3 = stage.cam_pos.to_v3()
	var fov := deg_to_rad(stage.cam_fov)
	var size := Vector2(img.get_width(), img.get_height())
	var tan_h := tan(fov * 0.5)
	var gain := GalaxyVisual.K * SkyModel.star_gain() * v.exposure * v.adaptation
	var worst := 0.0
	var rings := 0
	# Rings of pixels about the centre: the jitter averages out over a ring.
	for rpx in [40, 80, 120, 160, 200, 240, 280]:
		var drawn := 0.0
		var want := 0.0
		var n := 64
		for k in n:
			var px := size * 0.5 + Vector2.from_angle(TAU * float(k) / float(n)) * float(rpx)
			var ndc := Vector2(px.x / size.x * 2.0 - 1.0, 1.0 - px.y / size.y * 2.0)
			var d := (basis * Vector3(ndc.x * tan_h * size.x / size.y, ndc.y * tan_h, -1.0)).normalized()
			drawn += luma(img.get_pixel(int(px.x), int(px.y))) - luma(sky.get_pixel(int(px.x), int(px.y)))
			want += v.ray_luminance(cam, d, 1e-3, 160, 2.0 * tan_h / size.y) * gain
		var err := absf(drawn / want - 1.0)
		print("     ring %d px: drawn %s, integral %s" % [rpx, U.expo(drawn / n, 3), U.expo(want / n, 3)])
		worst = maxf(worst, err)
		rings += 1
	check("face-on glow = CPU integral of the model's light in %d rings (worst %s %%, < %s)" % [rings, U.fixed(worst * 100.0, 1), U.fixed(PROFILE_TOL * 100.0, 0)], worst < PROFILE_TOL)
	for nb in stage.galaxy.neighbours: nb.erase("hide")
	v.show_tracers = true
	v.show_stars = true

# Through the dust lane: rows of pixels across it against the CPU's integral, so the
# glow's absorption (its in-step mean, and the spheroid reading the disc march's
# optical depth) is held where it is thick. Pixel centres exactly: the lane is a few
# pixels high edge-on.
func through_dust(v: GalaxyVisual, framing: String, measured := false) -> void:
	if framing == "near" or framing == "fade":
		stage.galaxy.frame("sun")
		stage.jump_cam_radius(NEAR_KPC if framing == "near" else FADE_KPC)
		stage.update_orbit_cam()
	else:
		stage.galaxy.frame(framing)
	v.show_tracers = false
	v.show_stars = false
	pin(v, EDGE_EXPOSURE)
	var label := framing + ("+map" if measured else "")
	var samples := LOCAL_DUST_SAMPLES if measured else EDGE_SAMPLES
	var tol: float = LOCAL_DUST_TOL if measured else DUST_TOL[framing]
	var img := await hdr()
	save(img, "dust-" + label)
	v.show_glow = false
	var sky := await hdr()
	v.show_glow = true
	var basis: Basis = stage.cam_basis
	var cam: Vector3 = stage.cam_pos.to_v3()
	var size := Vector2(img.get_width(), img.get_height())
	var tan_h := tan(deg_to_rad(stage.cam_fov) * 0.5)
	var gain := GalaxyVisual.K * SkyModel.star_gain() * v.exposure * v.adaptation
	var worst := 0.0
	var rows := 0
	for dy in DUST_ROWS[framing]:
		var drawn := 0.0
		var want := 0.0
		for k in EDGE_COLUMNS:
			var ix := int(size.x * 0.5) + int((float(k) / float(EDGE_COLUMNS - 1) * 2.0 - 1.0) * EDGE_HALF_PX)
			var iy := int(size.y * 0.5) + int(dy)
			var ndc := Vector2((float(ix) + 0.5) / size.x * 2.0 - 1.0, 1.0 - (float(iy) + 0.5) / size.y * 2.0)
			var d := (basis * Vector3(ndc.x * tan_h * size.x / size.y, ndc.y * tan_h, -1.0)).normalized()
			drawn += luma(img.get_pixel(ix, iy)) - luma(sky.get_pixel(ix, iy))
			want += v.ray_luminance(cam, d, 1e-3, samples, 2.0 * tan_h / size.y) * gain
		var err := absf(drawn / want - 1.0)
		print("     row %+d px: drawn %s, integral %s" % [int(dy), U.expo(drawn / EDGE_COLUMNS, 3), U.expo(want / EDGE_COLUMNS, 3)])
		worst = maxf(worst, err)
		rows += 1
	check("%s: glow through the dust = CPU integral in %d rows (worst %s %%, < %s)" % [label, rows, U.fixed(worst * 100.0, 1), U.fixed(tol * 100.0, 1)], worst < tol)
	v.show_tracers = true
	v.show_stars = true

# From the Sun the real stars join the model: the far set's light drawn as stars equals
# what the glow gives up (both seen whole in four views), and inside the real stars'
# sphere the lattice draws nothing.
func join(v: GalaxyVisual) -> void:
	if not v.has_sun:
		check("the real stars around the Sun are loaded (assets/sky/neighbourhood.bin)", false)
		return
	stage.galaxy.frame("sun")
	v.show_tracers = false
	pin(v, JOIN_EXPOSURE)
	v.res_override = 0.0
	var nb: Dictionary = v.neighbourhood
	var worst_s := 0.0
	var worst_g := 0.0
	var given := 0.0
	for phi in [PI, 0.0, PI / 2.0, 3.0 * PI / 2.0]:
		stage.cam.phi = phi
		stage.cam.theta = PI / 2.0
		stage.update_orbit_cam()
		var a := await hdr()
		v.show_catalogue = false
		var b := await hdr()
		v.join_enabled = false
		var c := await hdr()
		v.join_enabled = true
		v.show_catalogue = true
		save(a, "join-%d" % int(rad_to_deg(phi)))
		var size := Vector2(a.get_width(), a.get_height())
		var basis: Basis = stage.cam_basis
		var tan_h := tan(deg_to_rad(stage.cam_fov) * 0.5)
		var aspect := size.x / size.y
		# The stars: every pixel, against each star projected with the point rule.
		var drawn := pixel_sum(a) - pixel_sum(b)
		var want := 0.0
		var cam_v: Vector3 = stage.cam_pos.to_v3()
		var sun_rel := v.sun_pos - cam_v
		for i in range(int(nb.n_near), int(nb.n_near) + int(nb.n_far)):
			var rel: Vector3 = sun_rel + v.sun_basis * (nb.pos[i] as Vector3)
			var q := basis.inverse() * rel
			if q.z >= 0.0: continue
			var x := q.x / -q.z / (tan_h * aspect)
			var y := q.y / -q.z / tan_h
			# Wholly inside: a 5 px quad's half-width in from the edges.
			if absf(x) > 1.0 - 6.0 / size.x or absf(y) > 1.0 - 6.0 / size.y: continue
			var f := GalNeighbourhood.l_vis(nb.mv[i]) / (4.0 * PI * rel.length_squared())
			var pf := point_flux(f / v.last_pix_sr * v.last_gain)
			if pf / BrightStars.PROFILE_PX2 >= 2e-4: want += pf
		# The glow: what it gave up against the map at the same pixels.
		var gave := frame_flux(c, true) - frame_flux(b, true)
		var expect := 0.0
		var t := tan(deg_to_rad(stage.cam_fov) * 0.5)
		for py in range(0, int(size.y), 2):
			var ty := (1.0 - (float(py) + 0.5) / size.y * 2.0) * t
			for px in range(0, int(size.x), 2):
				var tx := ((float(px) + 0.5) / size.x * 2.0 - 1.0) * t * aspect
				var d := (basis * Vector3(tx, ty, -1.0)).normalized()
				var k := pow(1.0 + tx * tx + ty * ty, -1.5)
				expect += map_luma(v, d) * v.last_gain * k
		expect *= 4.0
		var es := absf(drawn / want - 1.0)
		var eg := absf(gave / expect - 1.0)
		print("     toward φ = %d°: stars drawn %s, by the point rule %s; glow gave %s, the map %s; %s %% of the view's glow" % [
			int(rad_to_deg(phi)), U.expo(drawn, 3), U.expo(want, 3), U.expo(gave, 3), U.expo(expect, 3), U.fixed(100.0 * gave / frame_flux(c, true), 1)])
		worst_s = maxf(worst_s, es)
		worst_g = maxf(worst_g, eg)
		given += gave / frame_flux(c, true)
	check("from the Sun, the real stars are drawn as the point rule says (worst %s %% in 4 views, < %s)" % [U.fixed(worst_s * 100.0, 1), U.fixed(JOIN_TOL * 100.0, 0)], worst_s < JOIN_TOL)
	check("from the Sun, the glow gives up the real stars' light map (worst %s %%, < %s; %s %% of the glow)" % [
		U.fixed(worst_g * 100.0, 1), U.fixed(JOIN_TOL * 100.0, 0), U.fixed(given / 4.0 * 100.0, 1)], worst_g < JOIN_TOL and given > 0.05)
	# The camera's resolved sphere inside the real stars' one: no procedural star. The
	# background sky's own points are measured apart and taken off both.
	v.res_override = 0.035
	v.show_glow = false
	v.show_catalogue = false
	v.show_stars = false
	var bg := frame_flux(await hdr(), false)
	v.show_stars = true
	var himg := await hdr()
	save(himg, "join-hole")
	var holed := frame_flux(himg, false) - bg
	v.join_enabled = false
	var lattice := frame_flux(await hdr(), false) - bg
	v.join_enabled = true
	check("inside the real stars' sphere the lattice draws nothing (%s of its light without the join)" % U.expo(holed / maxf(lattice, 1e-30), 2),
		lattice > 0.0 and absf(holed) < 1e-3 * lattice)
	v.show_glow = true
	v.show_catalogue = true
	v.res_override = -1.0
	v.show_tracers = true

# Flying to each landmark: after two seconds the camera is there, its card is shown, and
# its own label is hidden up close.
func landmarks() -> void:
	var g = stage.galaxy
	var lms: Array = g.landmarks
	var bad := []
	for lm in lms:
		g.fly(String(lm.id))
		await settle(120)
		var p := GalLandmarks.position(lm, g.model, g.t_myr)
		var err := 0.0
		err = (stage.cam.target.to_v3() - p).length() / float(lm.view[0])
		var card: String = stage.hud.ids.galCard.said()
		var label: Control = g._lm_labels.get(lm.id)
		if err > 1e-3 or card != String(lm.card) or label == null or label.visible:
			bad.append("%s (off by %s of its view, card %s, label %s)" % [lm.id, U.expo(err, 1), "ok" if card == String(lm.card) else "wrong",
				"hidden" if label != null and not label.visible else "shown"])
	check("flying to each of %d landmarks arrives, shows its card and hides its own label%s" % [lms.size(), "" if bad.is_empty() else ": " + ", ".join(bad)],
		lms.size() > 0 and bad.is_empty())
	g.frame("whole")

# A neighbour drawn where it is and as it is tilted: its glow (its own alone, against the
# frame without it) against the CPU's integral along the same rays turned into its frame.
func neighbour_profile(key: String) -> void:
	var g = stage.galaxy
	var nb := {}
	for n in g.neighbours:
		if n.key == key: nb = n
	if nb.is_empty():
		check("%s is drawn" % key, false)
		return
	g.fly(key)
	await settle(120)
	var v: GalaxyVisual = nb.visual
	pin(g.visual, NEIGHBOUR_EXPOSURE)
	g.visual.show_tracers = false
	g.visual.show_stars = false
	var img := await hdr()
	save(img, "neighbour-" + key)
	nb.hide = true
	var without := await hdr()
	nb.hide = false
	var basis: Basis = stage.cam_basis
	var cam: Vector3 = stage.cam_pos.to_v3()
	var size := Vector2(img.get_width(), img.get_height())
	var tan_h := tan(deg_to_rad(stage.cam_fov) * 0.5)
	var nbb: Basis = nb.basis
	var o: Vector3 = nbb.inverse() * (cam - (nb.centre as DVec3).to_v3())
	var gain := GalaxyVisual.K * SkyModel.star_gain() * v.exposure * v.adaptation
	var worst := 0.0
	for rpx in [10, 30, 60, 100, 150]:
		var drawn := 0.0
		var want := 0.0
		for k in 48:
			var px := size * 0.5 + Vector2.from_angle(TAU * float(k) / 48.0) * float(rpx)
			var ix := int(px.x)
			var iy := int(px.y)
			var ndc := Vector2((float(ix) + 0.5) / size.x * 2.0 - 1.0, 1.0 - (float(iy) + 0.5) / size.y * 2.0)
			var d := (basis * Vector3(ndc.x * tan_h * size.x / size.y, ndc.y * tan_h, -1.0)).normalized()
			drawn += luma(img.get_pixel(ix, iy)) - luma(without.get_pixel(ix, iy))
			want += v.ray_luminance(o, nbb.inverse() * d, 1e-3, 1200, 2.0 * tan_h / size.y) * gain
		var err := absf(drawn / want - 1.0)
		print("     %s ring %d px: drawn %s, integral %s" % [key, rpx, U.expo(drawn / 48.0, 3), U.expo(want / 48.0, 3)])
		worst = maxf(worst, err)
	check("%s drawn where it is and tilted as it is: its glow = the CPU integral in its frame (worst %s %%, < %s)" % [key, U.fixed(worst * 100.0, 1), U.fixed(PROFILE_TOL * 100.0, 0)], worst < PROFILE_TOL)
	g.visual.show_tracers = true
	g.visual.show_stars = true
	g.frame("whole")

# A galaxy of its own scene, in rows across its middle against the CPU's integral: M104
# through its 20 pc dust ring (the thin sampling), M51 across its arms (the arm map).
func type_dust(preset: String, framing := "whole") -> void:
	stage.load_preset(preset)
	stage.galaxy.wait_tracers()
	stage.state.paused = true
	var g = stage.galaxy
	var v: GalaxyVisual = g.visual
	if framing == "whole": await photo_mode(preset)
	else: stage._on_galaxy_action("layer", "photo")
	g.frame(framing)
	var label := preset if framing == "whole" else preset + " " + framing
	# The galaxy's glow alone: its companions and H II regions are not in the CPU's integral.
	for n in g.neighbours: n.hide = true
	v.show_hii = false
	await settle(20)
	pin(v, 0.3)
	var img := await hdr()
	save(img, "type-" + label)
	v.show_glow = false
	var sky := await hdr()
	v.show_glow = true
	var basis: Basis = stage.cam_basis
	var cam: Vector3 = stage.cam_pos.to_v3()
	var size := Vector2(img.get_width(), img.get_height())
	var tan_h := tan(deg_to_rad(stage.cam_fov) * 0.5)
	var gain := GalaxyVisual.K * SkyModel.star_gain() * v.exposure * v.adaptation
	var worst := 0.0
	var pix := 2.0 * tan_h / size.y
	# Pixel by pixel too, against the CPU with the medium below the map and without it: the GPU
	# must draw the same medium where the CPU puts it, not just its mean.
	var dev_on := 0.0
	var dev_off := 0.0
	var npx := 0
	for dy in [-60, -20, -8, 0, 8, 20, 60]:
		var drawn := 0.0
		var want := 0.0
		for k in 48:
			var ix := int(size.x * 0.5) + int((float(k) / 47.0 * 2.0 - 1.0) * 220.0)
			var iy: int = int(size.y * 0.5) + int(dy)
			var ndc := Vector2((float(ix) + 0.5) / size.x * 2.0 - 1.0, 1.0 - (float(iy) + 0.5) / size.y * 2.0)
			var d := (basis * Vector3(ndc.x * tan_h * size.x / size.y, ndc.y * tan_h, -1.0)).normalized()
			var dp := luma(img.get_pixel(ix, iy)) - luma(sky.get_pixel(ix, iy))
			var wp := v.ray_luminance(cam, d, 1e-3, 4000, pix) * gain
			drawn += dp
			want += wp
			if v.ism_ready and wp > 0.0:
				var w0 := v.ray_luminance(cam, d, 1e-3, 4000) * gain
				dev_on += pow(dp / wp - 1.0, 2.0)
				dev_off += pow(dp / w0 - 1.0, 2.0)
				npx += 1
		print("     %s row %+d: drawn %s, integral %s" % [label, dy, U.expo(drawn / 48.0, 3), U.expo(want / 48.0, 3)])
		worst = maxf(worst, absf(drawn / want - 1.0))
	check("%s: glow = CPU integral in 7 rows across it (worst %s %%, < %s)" % [label, U.fixed(worst * 100.0, 1), U.fixed(TYPE_DUST_TOL * 100.0, 0)], worst < TYPE_DUST_TOL)
	if framing != "whole":
		for n in g.neighbours: n.hide = false
		v.show_hii = true
		return
	if preset == "gal_m51": m51_colour(v, img, sky, cam, basis, tan_h)
	if npx > 0:
		var on := sqrt(dev_on / npx)
		var off := sqrt(dev_off / npx)
		check("%s: the medium below the map drawn pixel by pixel as the CPU has it: rms %s %% (< %s), %s %% against the smooth model" % [
			preset, U.fixed(on * 100.0, 1), U.fixed(ISM_PIXEL_TOL * 100.0, 0), U.fixed(off * 100.0, 1)], on < ISM_PIXEL_TOL and off > 2.0 * on)
	v.show_hii = true
	if v.hii != null: await hii_flux(v, gain)
	for n in g.neighbours: n.hide = false
	stage.load_preset("gal_milkyway")
	stage.galaxy.wait_tracers()
	stage.state.paused = true

## M51's drawn colour in rings of the disc (each pixel's ray met with its plane) against SDSS's
## g − r: linear B/R turned into g − r through M51's own spectra, Inman et al.'s old and young
## light mixed in steps, so a palette's slope does not enter.
func m51_colour(v: GalaxyVisual, img: Image, sky: Image, cam: Vector3, basis: Basis, tan_h: float) -> void:
	var size := Vector2(img.get_width(), img.get_height())
	var asec_per_kpc := 206264.8 / float(GalModels.TYPES.m51.d)
	var sb := PackedFloat64Array()
	var sr := PackedFloat64Array()
	sb.resize(M51_SDSS_GR.size())
	sr.resize(M51_SDSS_GR.size())
	for iy in range(0, int(size.y), 2):
		for ix in range(0, int(size.x), 2):
			var ndc := Vector2((float(ix) + 0.5) / size.x * 2.0 - 1.0, 1.0 - (float(iy) + 0.5) / size.y * 2.0)
			var d := (basis * Vector3(ndc.x * tan_h * size.x / size.y, ndc.y * tan_h, -1.0)).normalized()
			if absf(d.y) < 1e-3: continue
			var t := -cam.y / d.y
			if t <= 0.0: continue
			var p := cam + d * t
			var a := Vector2(p.x, p.z).length() * asec_per_kpc
			var k := int(round(a / 18.0)) - 1
			if k < 0 or k >= M51_SDSS_GR.size() or absf(a - 18.0 * float(k + 1)) > 9.0: continue
			var c := img.get_pixel(ix, iy) - sky.get_pixel(ix, iy)
			sb[k] += c.b
			sr[k] += c.r
	var ui: Dictionary = GalModels.M51_LIGHT.ui
	var old := [0.0, 0.0, 0.0, 0.0]
	var yng := [0.0, 0.0, 0.0, 0.0]
	for j in 2:
		var cd: Array = GalModels.M51_LIGHT.disc[j]
		var ct: Array = GalModels.M51_LIGHT.thin[j]
		var lo := [ui.disc[j][0], cd[7], cd[8], ui.disc[j][1]]
		var ly := [ui.thin[j][0], ct[7], ct[8], ui.thin[j][1]]
		for q in 4:
			old[q] += float(lo[q])
			yng[q] += float(ly[q])
	var xs := PackedFloat64Array()
	var ys := PackedFloat64Array()
	for f in [0.0, 0.2, 0.4, 0.6, 0.8, 1.0]:
		var l := []
		for q in 4: l.append(old[q] * (1.0 - f) + yng[q] * f * old[1] / yng[1])
		var col := GalModels.sed_colour(l, 1.0)
		xs.append(-2.5 * log(float(l[1]) / float(l[2])) / log(10.0))
		ys.append(log(col.b / col.r) / log(10.0))
	var mx := 0.0
	var my := 0.0
	for i in xs.size():
		mx += xs[i] / xs.size()
		my += ys[i] / xs.size()
	var sxy := 0.0
	var sxx := 0.0
	for i in xs.size():
		sxy += (xs[i] - mx) * (ys[i] - my)
		sxx += (xs[i] - mx) * (xs[i] - mx)
	var slope := sxy / sxx
	var icpt := my - slope * mx
	var s2 := 0.0
	var line := ""
	for k in M51_SDSS_GR.size():
		var gr := (log(sb[k] / sr[k]) / log(10.0) - icpt) / slope
		var want: float = M51_SDSS_GR[k][1]
		s2 += (gr - want) * (gr - want)
		line += " %d″ %s/%s" % [M51_SDSS_GR[k][0], U.fixed(gr, 2), U.fixed(want, 2)]
	var rms := sqrt(s2 / M51_SDSS_GR.size())
	print("     M51 g − r drawn/SDSS:" + line)
	check("gal_m51: its colour in linear light follows SDSS's g − r from 18″ to 198″ (rms %s mag, < %s)" % [U.fixed(rms, 3), M51_COLOUR_TOL], rms < M51_COLOUR_TOL)

## The H II regions alone against the CPU: each drawn blob's pixels sum to its light, dimmed by
## the dust between it and the camera as the shader marches it, over 4π, the pixel's area and
## the gain.
const HII_TOL := 0.03
func hii_flux(v: GalaxyVisual, gain: float) -> void:
	v.show_glow = false
	v.hii_with_glow = false
	await settle(4)
	var img := await hdr()
	v.show_hii = false
	await settle(4)
	var sky := await hdr()
	v.show_hii = true
	v.show_glow = true
	v.hii_with_glow = true
	var drawn := pixel_sum(img) - pixel_sum(sky)
	var cam := v.glow_mat.get_shader_parameter("uCamLocal") as Vector3
	var pix := float(v.hii_mat.get_shader_parameter("uPix"))
	var e: Array = GalModels.EXTINCTION_RGB
	var want := 0.0
	var cat: Dictionary = v.hii_cat
	var zl := 8.0 * maxf(float(v.dust_map.z), 0.01)
	for i in cat.n:
		var p: Vector3 = cat.pos[i]
		var rel := p - cam
		var dist := rel.length()
		var dir := -rel / dist
		var t1 := dist
		if absf(dir.y) > 1e-6: t1 = minf(t1, maxf((signf(dir.y) * zl - p.y) / dir.y, 0.0))
		# The medium where the line of sight crosses the plane, as galaxy_hii.gdshader takes it.
		var mm := 1.0
		if v.ism_ready and v.ism_enabled and GalISM.outside(cam.y) and absf(dir.y) > 1e-4:
			mm = GalISM.dust(GalISM.multipliers(GalISM.field(), p - dir * (p.y / dir.y), dist * pix, v.ism_turns, v.edge, v.arm_turn,
				v.ism_layers, v.ism_norm, v.ism_feathers).x)
		var tau := 0.0
		for k in 16:
			var q := p + dir * ((float(k) + 0.5) * t1 / 16.0)
			tau += v.dust_density(q.x, q.y, q.z) * mm * t1 / 16.0
		var c: Color = (cat.stars[i] as Color) + (cat.lines[i] as Color)
		var att := Color(c.r * exp(-tau * float(e[0])), c.g * exp(-tau * float(e[1])), c.b * exp(-tau * float(e[2])))
		want += luma(att) * gain / (4.0 * PI * pix * pix * dist * dist)
	var err := absf(drawn / want - 1.0)
	check("%d H II regions: drawn %s, CPU %s (%s %%, < %s)" % [cat.n, U.expo(drawn, 4), U.expo(want, 4), U.fixed(err * 100.0, 2), U.fixed(HII_TOL * 100.0, 0)], err < HII_TOL)

## Luminance summed over every pixel: a point's drawn pixels sum to its flux.
func pixel_sum(img: Image) -> float:
	var s := 0.0
	for y in img.get_height():
		for x in img.get_width():
			s += luma(img.get_pixel(x, y))
	return s

## shaders/common/point_source.gdshaderinc's mapping, on the CPU.
static func point_flux(f: float) -> float:
	return f if f <= 1000.0 else 1000.0 * (1.0 + log(f / 1000.0))

## The far set's light map at a galaxy-local direction, bilinear as the GPU reads it.
func map_luma(v: GalaxyVisual, d: Vector3) -> float:
	var img: Image = v.neighbourhood.map
	var lb := GalNeighbourhood.galactic(v.sun_basis.inverse() * d)
	var fx := lb.x / TAU * GalNeighbourhood.MAP_W - 0.5
	var fy := clampf((0.5 - lb.y / PI) * GalNeighbourhood.MAP_H - 0.5, 0.0, GalNeighbourhood.MAP_H - 1.0)
	var x0 := int(floor(fx))
	var y0 := int(floor(fy))
	var wx := fx - float(x0)
	var wy := fy - float(y0)
	var y1 := mini(y0 + 1, GalNeighbourhood.MAP_H - 1)
	var c := img.get_pixel(posmod(x0, GalNeighbourhood.MAP_W), y0).lerp(img.get_pixel(posmod(x0 + 1, GalNeighbourhood.MAP_W), y0), wx).lerp(
		img.get_pixel(posmod(x0, GalNeighbourhood.MAP_W), y1).lerp(img.get_pixel(posmod(x0 + 1, GalNeighbourhood.MAP_W), y1), wx), wy)
	return luma(c)

# The stars drawn one by one carry the light the glow gives up to them. Every star is
# white with the mean luminosity of its population, so the light in the shell from
# INNER to the resolved radius is n·L either way; only the stars' Poisson draw differs.
func handover(v: GalaxyVisual) -> void:
	stage.galaxy.frame("sun")
	# The model against itself: no real stars, and the camera free to leave the Sun.
	stage.galaxy.follow_sun = false
	v.join_enabled = false
	v.show_tracers = false
	pin(v, 0.02)
	var white := Vector3(1, 1, 1)
	var keep_d: Vector3 = v.glow_mat.get_shader_parameter("uDiscCol")
	var keep_s: Vector3 = v.glow_mat.get_shader_parameter("uSphereCol")
	var keep_f: Vector2 = v.glow_mat.get_shader_parameter("uFaint")
	v.glow_mat.set_shader_parameter("uDiscCol", white)
	v.glow_mat.set_shader_parameter("uSphereCol", white)
	v.glow_mat.set_shader_parameter("uInner", INNER)
	v.star_mat.set_shader_parameter("uInner", INNER)
	v.star_mat.set_shader_parameter("uFixL", 1.0 / v.disc_pop.resolved_per_l)
	# The spheroid's stars would need their own L; at the Sun they are a few in a million.
	var sun := Vector3(-8.0, 0.02, 0.0)
	var share := GalaxyVisual.sphere_share(v, sun)
	check("spheroid's share of the stars at the Sun %s < 1e-3" % U.expo(share, 2), share < 1e-3)
	var stars := 0.0
	var glow := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in HANDOVER_VIEWS:
		stage.cam.phi = rng.randf() * TAU
		stage.cam.theta = rng.randf_range(0.6, PI - 0.6)
		stage.cam.target.set_v(-8.0 + rng.randf_range(-0.2, 0.2), 0.02, rng.randf_range(-0.2, 0.2))
		stage.update_orbit_cam()
		# a: stars + the glow beyond them; c: the glow beyond them alone; b: the glow throughout.
		v.glow_mat.set_shader_parameter("uFaint", Vector2(0.0, 0.0))
		v.show_stars = true
		var a := await hdr()
		v.show_stars = false
		v.res_override = GalaxyVisual.RES_MAX
		var c := await hdr()
		v.res_override = 0.0
		var b := await hdr()
		v.res_override = -1.0
		# a − c is the stars alone; b − c is the glow's shell alone.
		stars += frame_flux(a, false) - frame_flux(c, false)
		glow += frame_flux(b, true) - frame_flux(c, true)
	var ratio := stars / glow
	check("hand-over over %d views: stars carry %s of the glow's shell light (1 ± %s)" % [HANDOVER_VIEWS, U.fixed(ratio, 3), U.fixed(HANDOVER_TOL, 2)],
		glow > 0.0 and absf(ratio - 1.0) < HANDOVER_TOL)
	v.glow_mat.set_shader_parameter("uDiscCol", keep_d)
	v.glow_mat.set_shader_parameter("uSphereCol", keep_s)
	v.glow_mat.set_shader_parameter("uFaint", keep_f)
	v.glow_mat.set_shader_parameter("uInner", 0.0)
	v.star_mat.set_shader_parameter("uInner", 0.0)
	v.star_mat.set_shader_parameter("uFixL", 0.0)
	v.show_stars = true
	v.show_tracers = true
	v.join_enabled = true
