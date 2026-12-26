extends Node

# Production HUD interaction, layout and screenshot checks. Usage: README.md.
#   Godot --path . --resolution 1280x720 res://tools/hudcheck.tscn -- \
#         hstate=sandbox hout=/abs/x.png [hframes=45] [htest=1] [hperf=1]

var args := {}
var main: Node
var hud: Control
var n := 0
var frames := 45
var fails := 0
var passes := 0
var mouse_inside := false
var native_dropped := 0

func _ready() -> void:
	# Everything here is scripted through push_input. A native motion with no button
	# held would release a slider's drag, so whatever the OS delivers stops at the window.
	DisplayServer.window_set_input_event_callback(func(_e: InputEvent): native_dropped += 1, get_window().get_window_id())
	get_window().mouse_entered.connect(func(): mouse_inside = true)
	get_window().mouse_exited.connect(func(): mouse_inside = false)
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	frames = int(args.get("hframes", "45"))
	var requested_size := get_window().size
	if args.get("assets", "1") == "0":
		for id in CraftAssets.CRAFT_ASSETS: CraftAssets.CACHE[id] = null
	# Isolate saved application settings from the real user's file.
	app_file = _temp_dir().path_join("astrarium-hudcheck-app-%d.json" % OS.get_process_id())
	AppIcon.file_path = app_file
	SaveStore.dir = _temp_dir().path_join("astrarium-hudcheck-saves-%d" % OS.get_process_id())
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	if args.get("htest", "0") == "1":
		if args.get("quality", "medium") == "low":
			check("cold Low startup disables flight/studio MSAA", main.render_quality == "low" and main.pipe.local_vp.msaa_3d == Viewport.MSAA_DISABLED and main.pipe.model_vp.msaa_3d == Viewport.MSAA_DISABLED)
			check("cold Low startup skips flight cloud resources", main.flight.local.render_quality == "low" and main.flight.local.cloud_shape == null)
		else:
			check("startup Medium applies flight/studio MSAA", main.render_quality == "medium" and main.pipe.local_vp.msaa_3d == Viewport.MSAA_2X and main.pipe.model_vp.msaa_3d == Viewport.MSAA_2X)
			check("startup Medium initializes flight cloud detail", main.flight.local.render_quality == "medium" and main.flight.local.cloud_shape != null)
	var win := get_window()
	main.configure_window_scale(float(args.get("hscale", "1.0")))
	win.size = requested_size.max(win.min_size)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	hud = main.hud
	main.lessons.store = ""
	main.lessons.progress = {"done": {}, "last": null}
	if args.get("htest", "0") == "1" or args.get("hlayout", "0") == "1":
		main.controls = ControlBindings.new("")
		main.controls.file_path = _temp_dir().path_join("astrarium-hudcheck-controls-%d.json" % OS.get_process_id())
		hud.update_binding_labels(main.controls.bindings)
	await get_tree().process_frame
	await _setup(str(args.get("hstate", "sandbox")))
	if args.get("assets", "1") == "0":
		if main.flight.craft != null: check("procedural flight craft selected", not main.flight.craft.authored)
		if main.model_view.craft != null: check("procedural studio craft selected", not main.model_view.craft.authored)
		check("authored cache disabled", CraftAssets.PENDING.is_empty() and CraftAssets.CACHE.values().all(func(model): return model == null))
	print("HUDCHECK CONFIG assets=%s state=%s" % ["procedural" if args.get("assets", "1") == "0" else "optional-authored", args.get("hstate", "sandbox")])
	if args.get("htest", "0") == "1":
		await _interaction_walk()
		await _climate_walk()
		await _composition_walk()
		await _showcase_walk()
		await _vehicle_walk()
		print("HUDCHECK TEST %d passed, %d failed" % [passes, fails])
	if args.get("hlayout", "0") == "1":
		await _layout_walk()
		print("HUDCHECK LAYOUT %d passed, %d failed" % [passes, fails])
	if args.get("hperf", "0") == "1":
		await _perf()
	if args.has("hdump"):
		await _steps(5)
		_dump(hud.get_el(str(args.hdump)), 0)
	if args.has("hout"):
		for i in frames:
			main.frame(1.0 / 60.0)
			await get_tree().process_frame
		if str(args.get("hstate", "")) != "toast":
			_quiet_toast()
		else:
			hud.set_text("fps", "60")
		if str(args.get("hstate", "")) == "settings_precision":
			main.state.last_steps = Derive.STEP_GUARD
			main.step_physics(1e-6, true)
			main.update_sim_stats()
		main.set_process(false)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var save_error := get_viewport().get_texture().get_image().save_png(str(args.hout))
		if save_error == OK:
			print("HUDCHECK saved ", args.hout)
		else:
			fails += 1
			printerr("HUDCHECK failed to save ", args.hout, ": ", error_string(save_error))
	for f in [app_file, app_file + ".bak"]:
		if FileAccess.file_exists(f): DirAccess.remove_absolute(f)
	get_tree().quit(1 if fails > 0 else 0)

var app_file := ""

func _temp_dir() -> String:
	var temp_dir := OS.get_environment("TMPDIR")
	if temp_dir.is_empty(): temp_dir = OS.get_environment("TEMP")
	if temp_dir.is_empty(): temp_dir = "/tmp"
	return temp_dir

func _steps(k: int) -> void:
	for i in k:
		if main.is_processing(): main.frame(1.0 / 60.0)
		else: main.animate(1.0 / 60.0)
		await get_tree().process_frame

## The toast and the fps readout run on wall time; pin them so two runs compare.
func _quiet_toast() -> void:
	var t: Control = hud.toast_el
	if t: t.modulate.a = 0.0
	hud.set_text("fps", "60")

# ---- states --------------------------------------------------------------------
func _start(mode: String, preset := "solar") -> void:
	main.load_preset(preset)
	main._start(mode)
	await _steps(3)

func _open_all_sections() -> void:
	for sec in hud.sections:
		var head: Control = sec.head
		if head.is_visible_in_tree() or (sec.get("host") != null and (sec.host as Control).is_visible_in_tree()):
			hud.set_section_open(sec, true)

func _lesson_with(what: String) -> Array:
	for e in Lessons.LESSON_ORDER:
		var steps: Array = Lessons.find_lesson(e.key).lesson.steps
		for i in steps.size():
			if what == "fig" and steps[i].get("fig") != null: return [e.key, i]
			if steps[i].get("instrument") == what: return [e.key, i]
	return []

func _setup(s: String) -> void:
	match s:
		"sandbox": await _start("sandbox")
		"climate_world":
			await _start("sandbox")
			main.load_preset("solar")
			main._stage_set_focus("Mars")
			hud.set_section_open(hud.section("Climate"), true)
			await _steps(12)
		"zoo": await _start("sandbox", "stellar_zoo")
		"allopen", "allbottom":
			await _start("sandbox")
			_open_all_sections()
			await _steps(3)
			if s == "allbottom": _scroll_panel(hud.control_panel, 1.0)
		"foundry":
			await _start("sandbox")
			hud.set_section_open(hud.section("Object Foundry"), true)
			await _steps(2)
			_reveal(hud.mount("foundry"))
		"foundry_comp", "foundry_ice", "foundry_venus", "foundry_mars":
			await _start("sandbox")
			main.load_preset("solar")
			main.state.paused = true
			hud.set_section_open(hud.section("Object Foundry"), true)
			main.foundry.set_type("planet")
			main.foundry.plan.a_au = 1.0
			main.foundry.orbit.set_v(0.0)
			main.foundry._orbit_set = true
			var mix: String = {"foundry_comp": "earth", "foundry_ice": "ocean", "foundry_venus": "venus", "foundry_mars": "mars"}[s]
			if s == "foundry_ice": main.foundry.plan.a_au = 2.5
			if s == "foundry_venus": main.foundry.plan.a_au = 0.72
			if s == "foundry_mars": main.foundry.plan.a_au = 1.52
			main.foundry.comp._on_mix(mix)
			await _steps(2)
			_reveal(main.foundry.comp.note_el)
			_reveal(main.foundry.comp.pie)
			await _steps(2)
		"showcase":
			await _start("sandbox")
			main.load_preset("solar")
			main.set_app_mode("showcase", {"body": "Earth"})
			for i in 300: main.animate(1.0 / 60.0)
			await _steps(3)
		"xsec_comp":
			await _start("sandbox")
			main.load_preset("solar")
			main.state.paused = true
			main._stage_set_focus("Earth")
			main.open_cross_section(true)
			await _steps(2)
			_reveal(main.live_editor.comp.note_el)
			await _steps(2)
		"xsec", "xsec_focus", "xsec_measured", "xsec_tiny":
			await _start("sandbox")
			if s in ["xsec_measured", "xsec_tiny"]:
				main.clear_bodies()
				var spec := {"type": "star", "mass": 1.0, "radiusSun": 100.0, "name": "Measured radius"}
				if s == "xsec_tiny": spec = {"type": "bh", "mass": 1e-15, "name": "Small black hole"}
				var body: Body = main.spawn_body(spec)
				main.state.focus_id = body.id
				main.state.paused = true
			else:
				main._stage_set_focus("Earth")
			main.open_cross_section(true)
			if s != "xsec":
				main.live_editor._toggle_focus()
				await _steps(2)
				_reveal(main.live_editor.curve)
		"closed":
			await _start("sandbox")
			main.set_panel_open("scenarioPanel", false)
			main.set_panel_open("controlPanel", false)
		"settings_sky", "settings_render", "settings_sim", "settings_controls", "settings_precision":
			await _start("sandbox")
			hud.set_settings_open(true)
			hud.set_settings_page("sim" if s == "settings_precision" else s.substr(9))
			if s == "settings_precision":
				main.state.max_step = 0.0
				main.step_physics(1e-6)
				main.state.paused = true
				main.update_sim_stats()
			if s == "settings_render":
				_find("renderAdvancedToggle").pressed.emit()
		"settings_dev", "settings_dev_shuttle":
			await _start("sandbox")
			main.set_dev_mode(true)
			hud.set_settings_open(true)
			hud.set_settings_page("dev")
			if s == "settings_dev_shuttle": hud.show_dev_craft("shuttle")
		"scenario":
			# hscenario=<vehicle>:<id>, through the Developer page's own jump.
			await _start("sandbox")
			main.set_dev_mode(true)
			await main.jump_scenario(str(args.get("hscenario", "shuttle:peak_heating")))
		"search":
			await _start("sandbox")
			hud.set_search("tri")
		"learn": await _start("learn")
		"observatory_picker":
			await _start("observatory")
			await _steps(30)
		"observatory_compare":
			await _start("observatory")
			var ob: Observatory = main.observatory
			ob.observe()
			ob.set_rate("pause")
			ob.set_site("paranal")
			ob.set_date_text("2026-11-05 02:00")
			await _steps(3)
			ob.desk.set_instrument("fors2")
			ob.desk.exposure = 0.05
			ob.desk.nd = 5.0
			ob.desk.set_target_text("Saturn")
			ob.desk.expose()
			await _frame_done(ob.desk)
			ob.desk.hold()
			ob.desk.set_instrument("omegacam")
			ob.desk.nd = 0.0
			ob.desk.exposure = 0.05
			ob.desk.expose()
			await _frame_done(ob.desk)
			await _steps(5)
		"observatory", "observatory_far":
			await _start("observatory")
			main.observatory.observe()
			main.observatory.set_rate("pause")
			main.observatory.set_date_text("2150-06-21 04:00" if s == "observatory_far" else "2026-06-21 04:00")
		"lesson_hr", "lesson_photometer", "lesson_gw", "lesson_cutaway", "lesson_fig":
			await _start("learn")
			var ls := _lesson_with(s.substr(7))
			main.lessons.open_lesson(ls[0], ls[1])
		"flight", "ascent":
			main.last_craft = "saturnv"
			await _start("flight")
			await main.hangar_start("saturnv", "", "")
			for i in 30:
				if main.flight.vessel != null: break
				await get_tree().process_frame
			if s == "ascent":
				main.flight.run_program("ascent")
				await _steps(1500)
		"hangar":
			main.last_craft = str(args.get("hcraft", "saturnv"))
			await _start("flight")
			for i in 90: await get_tree().process_frame
		"map", "mission", "mapmars":
			main.last_craft = "saturnv"
			await _start("flight")
			await main.hangar_start("saturnv", "Moon" if s == "mission" else "", "orbit")
			for i in 30:
				if main.flight.vessel != null: break
				await get_tree().process_frame
			if s == "mission":
				await _steps(400)
			else:
				main.open_map()
				main.space_map.dest = main.state.body_named("Mars" if s == "mapmars" else "Moon")
				main.space_map.frame_route()
				await _steps(40)
		"model":
			await _start("sandbox")
			main._on_model_open()
			for i in 30: await get_tree().process_frame
		"start":
			await _start("sandbox")
			main.quit_to_start()
		"start_explore", "start_flight":
			await _start("sandbox")
			main.quit_to_start()
			hud.show_title_menu("explore" if s == "start_explore" else "flight")
		"explore", "explore_menu":
			await _start("explore")
			await _steps(10)
			if s == "explore_menu":
				var mars: Body = main.state.body_named("Mars")
				main.explore_map.frame_on(mars)
				await _steps(40)
				main.explore_map.open_menu(mars, main.explore_map.to_screen(mars.pos))
		"saves_save", "saves_load", "settings_saves", "exit_prompt":
			await _start("sandbox")
			_demo_saves()
			match s:
				"saves_save": main._on_saves_action("save", "")
				"saves_load": main._on_saves_action("load", "sandbox")
				"exit_prompt": main.request_quit_to_start()
				_:
					hud.set_settings_open(true)
					hud.set_settings_page("saves")
		"toast":
			await _start("sandbox")
			main.toast("Scenario loaded — this is a toast", 100000)
		"hidden":
			await _start("sandbox")
			main.set_hud_hidden(true)
	await _steps(2)

# ---- element access and real input ---------------------------------------------
func _find(sel: String) -> Control:
	var t: Array = hud._targets(sel)
	return t[0] if not t.is_empty() else null

## A button on the save card (ui/save_browser.gd), by its `sel` meta.
func _save_button(sel: String) -> Control:
	for b in main.saves_ui.find_children("*", "HudButton", true, false):
		if b.get_meta("sel", "") == sel: return b
	return null

## Two sandbox saves and a damaged one, in the run's own save folder.
func _demo_saves() -> void:
	var cap := SaveGame.capture(main, "sandbox")
	SaveStore.write("sandbox", 0, "Inner planets, year one", cap.summary, cap.state, 1795000000.0)
	SaveStore.write("sandbox", 3, "Before the flyby", cap.summary, cap.state, 1796000000.0)
	DirAccess.make_dir_recursive_absolute(SaveStore.path_of("sandbox", 5).get_base_dir())
	var f := FileAccess.open(SaveStore.path_of("sandbox", 5), FileAccess.WRITE)
	f.store_string("{\"format\": 1, \"kind\": \"sandbox\", \"name\": \"Half-written")
	f.close()

## Scroll whatever panel holds `c` so that it is on screen.
func _reveal(c: Control) -> void:
	var p := c.get_parent()
	while p != null and p != hud:
		if p is ScrollContainer:
			(p as ScrollContainer).ensure_control_visible(c)
			return
		p = p.get_parent()

func _scroll_panel(panel: Control, frac: float) -> void:
	for sc in panel.find_children("*", "ScrollContainer", true, false):
		var bar := (sc as ScrollContainer).get_v_scroll_bar()
		(sc as ScrollContainer).scroll_vertical = int(frac * (bar.max_value - bar.page))
		return

func _push(e: InputEvent) -> void:
	if e is InputEventMouse and not mouse_inside:
		get_viewport().notify_mouse_entered()
		mouse_inside = true
	get_viewport().push_input(e, true)

func _click_at(p: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = p
		e.global_position = p
		_push(e)
	# Native mouse-exit notifications must not split the synthetic click.
	await get_tree().process_frame

func _move(p: Vector2, rel := Vector2.ZERO, held := true) -> void:
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	m.relative = rel
	m.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	_push(m)
	await get_tree().process_frame

func _check_metalfx_settings() -> void:
	var available := RenderPipeline.metalfx_available()
	var settings: Control = hud.get_el("metalFX")
	check("MetalFX controls follow renderer support", settings.is_visible_in_tree() == available)
	if not available: return
	var pipe: RenderPipeline = main.pipe
	var size := pipe.render_size
	var saved_band: int = pipe.postfx.band
	main.set_band(Spectrum.VISIBLE_BAND)
	for preset in ["quality", "performance", "balanced"]:
		await _click(_find("[data-metalfx=%s]" % preset))
		var scale: float = RenderPipeline.METALFX_SCALES[preset]
		var match_scale := [pipe.scene_vp, pipe.local_vp, pipe.model_vp].all(func(vp: SubViewport) -> bool:
			return vp.scaling_3d_mode == Viewport.SCALING_3D_MODE_METALFX_SPATIAL \
				and is_equal_approx(vp.scaling_3d_scale, scale) and vp.get_texture().get_size() == Vector2(size))
		check("MetalFX %s keeps the framebuffer and MSAA" % preset,
			match_scale and pipe.metalfx == preset and pipe.render_size == size and pipe.local_vp.msaa_3d == Viewport.MSAA_2X)
	main.set_band(Spectrum.VISIBLE_BAND + 1)
	check("MetalFX preserves per-pixel spectral inputs", pipe.scene_vp.scaling_3d_scale == 1.0
		and pipe.local_vp.scaling_3d_scale == 1.0 and pipe.temp_vp.scaling_3d_scale == 1.0
		and pipe.model_vp.scaling_3d_scale < 1.0)
	main.set_band(saved_band)
	main.set_metalfx("off", false)
	main._init_render_settings()
	check("MetalFX reloads the saved preset", pipe.metalfx == "balanced")
	main.set_render_quality("medium")
	await _click(_find("[data-metalfx=off]"))
	check("MetalFX Off restores the original raster", pipe.metalfx == "off" and pipe.scene_vp.scaling_3d_scale == 1.0)

func _check_flight_cloud_settings() -> void:
	var available := FlightCloudPass.available()
	var settings: Control = hud.get_el("flightClouds")
	check("Local cloud controls follow renderer support", settings.is_visible_in_tree() == available)
	if not available: return
	await _click(_find("[data-flight-clouds=fast]"))
	check("Performance clouds selected", main.pipe.fast_clouds)
	main.set_flight_clouds(false, false)
	main._init_render_settings()
	check("Local clouds reload the saved option", main.pipe.fast_clouds)
	await _click(_find("[data-flight-clouds=full]"))
	check("Full-resolution clouds restored", not main.pipe.fast_clouds)

func _check_island_view_settings() -> void:
	await _click(_find("[data-island-view=near]"))
	check("Near view distance selected", main.island_view == "near" and Campus.reach == 0.5 and TownView.detail == 0.5)
	main.set_island_view("auto", false)
	main._init_render_settings()
	check("Island view distance reloads the saved option", main.island_view == "near" and Campus.reach == 0.5)
	await _click(_find("[data-island-view=auto]"))
	var by := []
	for q: String in ["low", "medium", "high", "ultra"]:
		main.set_render_quality(q)
		by.append(Campus.reach)
	main.set_render_quality("medium")
	check("Auto view distance follows the rendering quality: %s" % [by], by == [0.5, 1.0, 1.0, 2.0])

func _click(c: Control) -> bool:
	if c == null or not c.is_visible_in_tree():
		if args.get("hverbose", "0") == "1":
			var why := "null" if c == null else "hidden"
			if c != null:
				var p: Node = c
				while p != null and p is CanvasItem and (p as CanvasItem).visible: p = p.get_parent()
				why += " (by %s)" % p
			print("    click skipped: ", why)
		return false
	_reveal(c)
	await _steps(2)
	var r := c.get_global_rect()
	await _move(r.get_center(), Vector2.ZERO, false)
	var under := get_viewport().gui_get_hovered_control()
	if args.get("hverbose", "0") == "1":
		print("    click %s %s at %s → under %s (%s) target? %s; sections open %s" % [c.get_class(), _text_of(c).left(20), r.get_center(), under,
			_text_of(under).left(20) if under else "", under == c, hud.sections.map(func(s): return int(s.open))])
	await _click_at(r.get_center())
	await _steps(1)
	return true

func _drag(c: Control, f0: float, f1: float) -> void:
	_reveal(c)
	await _steps(2)
	var r := c.get_global_rect()
	var y := r.get_center().y
	var p0 := Vector2(r.position.x + r.size.x * f0, y)
	var p1 := Vector2(r.position.x + r.size.x * f1, y)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT; e.pressed = true; e.position = p0; e.global_position = p0
	_push(e)
	await get_tree().process_frame
	for i in 6:
		await _move(p0.lerp(p1, (i + 1) / 6.0), (p1 - p0) / 6.0)
		if i == 2: _stray_native_pointer()
	var u: InputEventMouseButton = e.duplicate()
	u.pressed = false; u.position = p1; u.global_position = p1
	_push(u)
	await _steps(2)

## Input is the route a native event takes to the window. Every drag meets one, so a
## broken guard fails each run instead of whenever the real mouse happens to move.
func _stray_native_pointer() -> void:
	var dropped0 := native_dropped
	var m := InputEventMouseMotion.new()
	m.position = Vector2(200, 300); m.global_position = m.position
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT; b.position = m.position; b.global_position = m.position
	Input.parse_input_event(m)
	Input.parse_input_event(b)
	Input.flush_buffered_events()
	check("native pointer events stop at the window", native_dropped >= dropped0 + 2)

func _wheel_at(p: Vector2, down := true) -> void:
	await _move(p, Vector2.ZERO, false)
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
		e.pressed = pressed
		e.factor = 1.0
		e.position = p
		e.global_position = p
		_push(e)
	await _steps(2)
	# Native mouse-exit notifications can clear hover while the wheel settles.
	var hover := InputEventMouseMotion.new()
	hover.position = p; hover.global_position = p
	_push(hover)

func _key(code: Key, shift := false) -> void:
	for pressed in [true, false]:
		var k := InputEventKey.new()
		k.keycode = code
		k.physical_keycode = code
		k.pressed = pressed
		k.shift_pressed = shift
		_push(k)
	await get_tree().process_frame

func _type(text: String) -> void:
	for ch in text:
		var k := InputEventKey.new()
		k.keycode = OS.find_keycode_from_string(ch.to_upper())
		k.unicode = ch.unicode_at(0)
		k.pressed = true
		_push(k)
		var u: InputEventKey = k.duplicate()
		u.pressed = false
		_push(u)
		await get_tree().process_frame

func _text_of(c: Control) -> String:
	if c == null: return "<null>"
	if c.has_method("get_text"): return str(c.get_text())
	if "text" in c: return str(c.text)
	return ""

func check(name: String, ok: bool) -> void:
	if ok: passes += 1
	else: fails += 1
	print("  %s %s" % ["PASS" if ok else "FAIL", name])

# ---- the interaction walk --------------------------------------------------------
func _interaction_walk() -> void:
	var st = main.state
	hud.set_settings_open(false)
	await _start("sandbox")
	st.paused = true
	st.speed = 1.0
	for sec in ["View & Camera", "Imaging Band", "Time", "Suns"]:
		hud.set_section_open(hud.section(sec), true)
	await _steps(3)

	# View & Camera
	var was: bool = st.true_scale
	await _click(_find("[data-view=scale]"))
	check("Sizes button toggles true scale", st.true_scale != was)
	check("…and relabels itself", _text_of(_find("[data-view=scale]")).to_lower().contains("real" if st.true_scale else "boosted"))
	await _click(_find("[data-view=scale]"))
	check("…and back", st.true_scale == was)
	var lens: bool = st.show_lens
	await _click(_find("[data-view=lens]"))
	check("Lens button toggles the lens", st.show_lens != lens)
	await _click(_find("camFree"))
	check("Free Fly sets the camera mode", st.cam_mode == "free")
	await _click(_find("camOrbit"))
	check("Orbit sets it back", st.cam_mode == "orbit")

	# bands and time
	await _click(_find("[data-band=5]"))
	check("band button 5 sets the band", st.band == 5)
	await _click(_find("[data-band=3]"))
	check("band button 3 sets the band", st.band == 3)
	var ts: float = st.time_scale
	await _click(_find("[data-time=day]"))
	check("Days regime changes the time scale", st.time_scale != ts)

	# sliders: a real drag
	var sp: float = st.speed
	await _drag(_find("speed"), 0.2, 0.8)
	check("dragging Sim Speed changes state.speed (%s → %s)" % [sp, st.speed], absf(st.speed - sp) > 0.1)
	check("…and its value label follows", _text_of(_find("speed-val")) == U.fixed(st.speed, 2))
	var tsl: float = st.time_scale
	await _drag(_find("timescale"), 0.8, 0.3)
	check("dragging Time scale changes the time scale", st.time_scale < tsl)
	hud.drive_slider("speed", 1.0)
	check("drive_slider moves state as if dragged", absf(st.speed - 1.0) < 1e-6)

	# section folding
	var sec: Dictionary = hud.section("Suns")
	var open: bool = sec.open
	_reveal(sec.head)
	await _click(sec.head)
	check("a section head folds/unfolds on click", sec.open != open)
	await _click(sec.head)
	check("…and again", sec.open == open)

	# the camera does not hear the pointer over a panel
	var cp: Control = hud.control_panel
	var pr := cp.get_global_rect()
	var over := pr.position + Vector2(pr.size.x * 0.5, minf(pr.size.y * 0.6, 400.0))
	var r0: float = main.cam.radius
	await _wheel_at(over)
	check("pointer_over_ui() is true over the control panel", hud.pointer_over_ui())
	check("the wheel over a panel does not zoom the camera", absf(main.cam.radius - r0) < 1e-9)
	var empty := Vector2(pr.position.x - 200.0, get_viewport().get_visible_rect().size.y * 0.55)
	await _wheel_at(empty)
	check("pointer_over_ui() is false over empty screen", not hud.pointer_over_ui())
	check("the wheel over empty screen zooms", absf(main.cam.radius - r0) > 1e-9)
	var th: float = main.cam.theta
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT; e.pressed = true; e.position = over; e.global_position = over
	_push(e)
	for i in 5: await _move(over + Vector2(0, 8 * (i + 1)), Vector2(0, 8))
	var u: InputEventMouseButton = e.duplicate(); u.pressed = false
	_push(u)
	await _steps(1)
	check("a drag that starts on a panel does not orbit the camera", absf(main.cam.theta - th) < 1e-9)
	if not cp.find_children("*", "ScrollContainer", true, false).is_empty():
		_open_all_sections()
		await _steps(3)
		var y0 := _panel_scroll(cp)
		await _wheel_at(over)
		check("the wheel scrolls an overflowing panel", _panel_scroll(cp) > y0)
		_scroll_panel(cp, 0.0)
		await _steps(2)

	# collapse and tabs
	await _click(_panel_close(cp))
	check("the ✕ collapses the control panel", hud.is_collapsed("controlPanel") and not cp.visible)
	var tab: Control = hud.tab_right
	check("…and leaves its tab", tab.is_visible_in_tree())
	await _click(tab)
	check("the tab reopens it", not hud.is_collapsed("controlPanel") and cp.visible)
	await _click(_panel_close(hud.scenario_panel))
	check("the scenario panel collapses to a tab", hud.is_collapsed("scenarioPanel"))
	await _click(hud.tabs["scenarioPanel"])
	check("its tab reopens it", not hud.is_collapsed("scenarioPanel"))

	# the preset search, typed
	var search := _search_edit()
	await _click(search)
	await _type("vega")
	await _steps(2)
	check("typing filters the scenario list", _find("[data-preset=vega]") != null and _find("[data-preset=solar]") == null)
	await _click(_find("[data-preset=vega]"))
	check("clicking a filtered preset loads it", st.preset_key == "vega")
	await _click(_find("presetSearchClear"))
	check("the search ✕ clears the query", _search_text() == "")
	await _click_at(empty)
	check("clicking the view takes the keyboard back from the search box", not search.has_focus())
	hud.open_preset_group("stellar-systems")
	await _steps(2)
	await _click(_find("[data-preset=solar]"))
	check("a preset inside an opened group loads", st.preset_key == "solar")

	# Esc settings, pages, bindings
	await _key(KEY_ESCAPE)
	check("Esc opens Settings", hud.settings_open and hud.settings_panel.is_visible_in_tree())
	await _click(_find("[data-set=render]"))
	await _click(_find("[data-render-quality=low]"))
	check("Low disables flight/studio MSAA and flight cloud mode", main.render_quality == "low" and main.flight.local.render_quality == "low" and main.pipe.local_vp.msaa_3d == Viewport.MSAA_DISABLED and main.pipe.model_vp.msaa_3d == Viewport.MSAA_DISABLED)
	await _click(_find("[data-render-quality=medium]"))
	check("selecting Medium matches startup MSAA and flight detail", main.render_quality == "medium" and main.flight.local.render_quality == "medium" and main.pipe.local_vp.msaa_3d == Viewport.MSAA_2X and main.pipe.model_vp.msaa_3d == Viewport.MSAA_2X and main.flight.local.cloud_shape != null)
	await _check_metalfx_settings()
	await _check_flight_cloud_settings()
	await _check_island_view_settings()
	await _click(_find("[data-set=controls]"))
	var bb: Control = hud.binding_buttons.get("pause")
	await _click(bb)
	check("a binding button enters capture", main.capture_action == "pause" and _text_of(bb).to_lower().contains("press a key"))
	await _key(KEY_K)
	check("the next key is bound", main.controls.bindings["pause"][0] == KEY_K and main.capture_action == "")
	check("…and the button says so", _text_of(bb).ends_with("K"))
	await _click(_find("bindingsReset"))
	check("reset restores the default", main.controls.bindings["pause"][0] != KEY_K)
	await _key(KEY_ESCAPE)
	check("Esc closes Settings", not hud.settings_open and not hud.settings_panel.is_visible_in_tree())

	await _developer_walk()

	# focus panel and cross-section
	main._stage_set_focus("Earth")
	hud.set_section_open(hud.section("Focused Object"), true)
	await _steps(3)
	await _click(_find("xsecOpen"))
	check("Cross-section & edit opens the cross-section", main.xsec_open and hud.xsec_panel.is_visible_in_tree())
	await _click(_panel_close(hud.xsec_panel))
	check("its ✕ closes it", not main.xsec_open and not hud.xsec_panel.is_visible_in_tree())

	# the model viewer
	hud.set_section_open(hud.section("Spaceflight"), true)
	main.set_app_mode("flight", {"quiet": true})
	await _steps(3)
	await _click(_find("modelOpen"))
	for i in 20: await get_tree().process_frame
	check("Model viewer ▸ opens the studio", main.model_open and hud.model_panel.is_visible_in_tree())
	await _click(_find("[data-mv=falcon9]"))
	for i in 20: await get_tree().process_frame
	check("a model chip shows that vehicle", _text_of(_find("mvName")).to_lower().contains("falcon"))
	# A panel whose content just fits must hold one height; the scrollbar
	# appearing and re-wrapping its text flickered between two on tall windows.
	var studio_size := get_window().size
	var unstable := 0
	var sizes := 0
	for vehicle in ["saturnv", "falcon9"]:
		main.show_model(vehicle)
		for h in range(700, 1400, 20):
			get_window().size = Vector2i(studio_size.x, int(h * get_window().content_scale_factor))
			await _steps(4)
			var rect: Rect2 = hud.model_panel.get_global_rect()
			var steady := true
			for i in 4:
				await _steps(1)
				if not hud.model_panel.get_global_rect().is_equal_approx(rect): steady = false
			sizes += 1
			if not steady: unstable += 1
	get_window().size = studio_size
	await _steps(4)
	check("the model panel holds one height at every window height (%d/%d unstable)" % [unstable, sizes], unstable == 0 and sizes > 0)
	await _click(_find("modelClose"))
	check("the model panel's ✕ closes the studio", not main.model_open)

	# flight: launch from the grid, then the program buttons
	await _click(_find("[data-craft=saturnv]"))
	for i in 60:
		if main.flight.vessel != null: break
		await get_tree().process_frame
	await _steps(3)
	check("a craft button launches it", main.flight.active and main.flight.vessel != null)
	check("the flight console shows", main.flight.console != null and main.flight.console.is_visible_in_tree())
	await _click(main.flight.console.buttons["systems"])
	await _steps(2)
	check("the console's Systems opens the systems panel", hud.flight_panel.is_visible_in_tree())
	await _click(main.flight.console.buttons["map"])
	await _steps(2)
	check("the console's Map opens the space map and stops the 3D frame", main.space_map.visible and main.pipe.map_open)
	var map: SpaceMap = main.space_map
	map._menu_body = main.state.body_named("Mars")
	map._on_menu(SpaceMap.MENU_ORBIT)
	check("a cold Mars route shows a pending transfer", map.plan.get("pending", false))
	map._menu_body = main.state.body_named("Moon")
	map._on_menu(SpaceMap.MENU_ORBIT)
	var deadline := Time.get_ticks_msec() + 5000
	while map._transfer_search._id >= 0 and Time.get_ticks_msec() < deadline:
		await _steps(1)
	check("the completed Mars search keeps the selected Moon route in view",
		map._transfer_search._id < 0 and map.dest.name == "Moon" and map.plan.get("case", "") == "moon")
	map._menu_body = main.state.body_named("Mars")
	map._on_menu(SpaceMap.MENU_ORBIT)
	deadline = Time.get_ticks_msec() + 5000
	while map.plan.get("pending", false) and Time.get_ticks_msec() < deadline:
		await _steps(1)
	check("returning to Mars completes the Lambert route and its estimates",
		map.plan.has("porkchop") and not map.plan.get("pending", false) and map.plan.get("ok", false))
	main.close_map()
	await _steps(1)
	check("closing the map renders the frame again", not main.space_map.visible and not main.pipe.map_open)
	var fui = main.flight.hud
	await _click(fui.prog_btns["ascent"])
	await _steps(5)
	check("Launch to orbit starts the count", main.flight.count != null or main.flight.autopilot.program == "ascent")
	await _click(fui.mode_btns["prograde"])
	await _steps(2)
	check("an autopilot mode button sets the mode", main.flight.autopilot.mode == "prograde")
	var w0: int = main.flight.warp_idx
	await _click(_find("[data-warp=1]"))
	check("the warp ▸ steps the warp", main.flight.warp_idx != w0 or _text_of(_find("warpLabel")) != "1×")
	await _click(_find("flightExit"))
	await _steps(3)
	check("Exit flight ends it", not main.flight.active)
	main.set_app_mode("sandbox")
	await _steps(3)

	# the course: the card's own buttons
	var L = main.lessons
	L.store = ""
	main.set_app_mode("learn")
	await _steps(5)
	var k0 = L.key
	check("Learn opens a lesson", k0 != null and hud.lesson_card.is_visible_in_tree())
	await _click(hud.lc.next)
	check("Next → steps forward", L.step_ix == 1)
	await _click(hud.lc.back)
	check("← Back steps back", L.step_ix == 0)
	await _click(hud.lc.dots.get_child(1))
	check("a step dot jumps to its step", L.step_ix == 1)
	await _click(hud.lc.close)
	check("the card's ✕ leaves the lesson", L.key == null and not hud.lesson_card.is_visible_in_tree())
	main.set_app_mode("sandbox")
	await _steps(3)
	await _observatory_walk()

## The title's ring through real input: keys, the wheel, a drag and clicks. It ends by
## taking the Observatory.
func _title_walk() -> void:
	var dial: TitleDial = hud.title_dial
	var turned := func() -> void:
		# The ring turns in real time, however fast the frames come.
		var since := Time.get_ticks_msec()
		while Time.get_ticks_msec() - since < 3000:
			await get_tree().process_frame
			if dial.resting(): return
	var at := func() -> String: return dial.front().id
	check("the title opens on Expedition, at rest", at.call() == "expedition" and dial.resting())
	await _key(KEY_RIGHT)
	check("the right arrow starts a turn and jumps nothing", at.call() == "observatory" and dial.turn != dial.goal)
	await turned.call()
	var middle := dial.front().get_global_rect().get_center().x
	check("what is at the front stands in the middle", absf(middle - get_viewport().get_visible_rect().size.x * 0.5) < 2.0)
	await _key(KEY_LEFT)
	await turned.call()
	await _key(KEY_LEFT)
	await turned.call()
	await _key(KEY_LEFT)
	await turned.call()
	await _key(KEY_LEFT)
	await turned.call()
	check("the ring closes on itself", at.call() == "learn")
	await _click(_find("[data-start=sandbox]"))
	check("a click on a side choice only brings it round", main.at_start and at.call() == "sandbox")
	await turned.call()
	var centre := dial.get_global_rect().get_center()
	await _wheel_at(centre)
	await turned.call()
	check("the wheel turns it by whole choices", at.call() != "sandbox" and dial.turn == roundf(dial.turn))
	dial.show_choice("expedition")
	await turned.call()
	var grab := centre + Vector2(-90.0, dial.size.y * 0.42)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = grab
	e.global_position = grab
	_push(e)
	var reach := dial.radius() * sin(TitleDial.STEP)
	for i in 6: await _move(grab + Vector2(-reach * (i + 1) / 6.0, 0), Vector2(-reach / 6.0, 0))
	var u: InputEventMouseButton = e.duplicate()
	u.pressed = false
	u.position = grab - Vector2(reach, 0)
	u.global_position = u.position
	_push(u)
	await turned.call()
	check("a drag carries the ring with the pointer", main.at_start and at.call() == "observatory")
	var r := []
	for menu in ["root", "explore", "flight", "expedition"]:
		hud.show_title_menu(menu)
		await _steps(2)
		for n in dial.choices.size():
			var boxes := dial.choices.filter(func(c): return c.modulate.a > 0.3).map(func(c): return Rect2(c.position.x + (c.size.x - c.width(c.px)) * 0.5, 0, c.width(c.px), 1))
			for i in boxes.size():
				if boxes[i].position.x < 0.0 or boxes[i].end.x > dial.size.x: r.append(menu + " runs off the edge")
				for j in i: if boxes[i].intersects(boxes[j]): r.append(menu + " overlaps")
			dial.step(1)
			await turned.call()
	check("no two choices touch, in any menu at any turn %s" % str(r), r.is_empty())
	hud.show_title_menu("root", "observatory")
	await _steps(2)
	await _key(KEY_ENTER)

## The Observatory from the start screen: sites, the date controls, the clock, the
## badges and the overlays, each through real input.
func _observatory_walk() -> void:
	var o: Observatory = main.observatory
	main.quit_to_start()
	await _steps(3)
	await _title_walk()
	await _steps(5)
	check("Observatory on the start screen opens the facility picker", main.state.app_mode == "observatory" and o.active
		and main.state.cam_mode == "surface" and main.state.preset_key == "solar" and o.picking and o.picker.is_visible_in_tree())
	check("the picker takes the frame", not hud.control_panel.is_visible_in_tree() and not hud.readout.is_visible_in_tree())
	var first := o.site_key
	check("the facility is built", o.site_scene.key == first and o.site_scene.parts.size() >= 2)
	await _click(o.picker.right)
	await _steps(45)
	var second := o.site_key
	check("the right arrow moves to the next facility", second != first and o.site_scene.key == second)
	await _key(KEY_LEFT)
	await _steps(45)
	check("the left arrow key moves back", o.site_key == first)
	check("the film turns round the facility", o.picking and o._orbit > 0.0)
	await _click(o.picker.go)
	await _steps(5)
	check("Observe the sky leaves the picker for the ground", not o.picking and not o.picker.is_visible_in_tree()
		and hud.control_panel.is_visible_in_tree() and absf(o.civil() - Observatory.now_jd()) < 0.02)
	check("the Observatory section is the one shown", hud.section("Observatory").head.is_visible_in_tree()
		and not hud.section("Bodies").head.is_visible_in_tree())
	await _click(_find("obsPicker"))
	await _steps(5)
	check("Choose a facility returns to the picker", o.picking)
	await _key(KEY_ENTER)
	await _steps(5)
	check("Enter observes", not o.picking)
	await _click(_find("[data-obs-rate=pause]"))
	check("Pause stops the clock", main.state.paused)
	for key in ObservatorySites.ORDER:
		_pick("obsSiteList", key)
		await _steps(2)
		check("choosing %s stands there" % key, o.site_key == key and (o.in_space() or is_equal_approx(o.lat, ObservatorySites.SITES[key].lat)))
	var lat0 := o.lat
	await _drag(_find("obsLat"), 0.5, 0.8)
	check("dragging Latitude makes a custom site", o.site_key == "custom" and o.lat > lat0)
	var date := _find("obsDate") as LineEdit
	await _click(date)
	date.select_all()
	await _type("2126-06-21")
	await _key(KEY_ENTER)
	await _steps(3)
	var c := TimeScales.calendar(o.civil())
	check("typing a date sets it (got %s)" % TimeScales.stamp(o.civil()), c[0] == 2126 and c[1] == 6 and c[2] == 21)
	# At the datum's longitude the afternoon Sun is west, local +x.
	o.set_site("paranal")
	o.set_date_text("2026-11-04 20:30")
	await _steps(3)
	check("the afternoon Sun is in the local west at Paranal (%s)" % o.sun_local, o.sun_local.x > 0.5 and o.sun_local.y > 0.3)
	var moon_surface: Basis = main.state.body_named("Moon").viz.surface.global_basis.orthonormalized()
	var moon_axes := PlanetDisc.mesh_basis("Moon", o.tdb())
	check("the sky's Moon faces as the instrument frames have it", moon_surface.x.dot(moon_axes.x) > 0.9999 and moon_surface.y.dot(moon_axes.y) > 0.9999)
	o.set_date_text("2126-06-21 12:00")
	check("2126 is extrapolated", _text_of(_find("obsBadgeLabel")).to_lower() == "extrapolated")
	var tod := o.civil()
	await _drag(_find("obsTime"), 0.25, 0.75)
	check("the time scrubber moves the time of day", absf(o.civil() - tod) > 0.1 and floorf(o.civil() - 0.5) == floorf(tod - 0.5))
	await _drag(_find("obsYear"), 0.5, 0.95)
	check("a year past 2126 is a heavy approximation", _text_of(_find("obsBadgeLabel")).to_lower() == "heavy approximation"
		and _text_of(_find("obsBadgeNote")).contains("ΔT"))
	await _click(_find("obsNow"))
	check("Now returns to the present", absf(o.civil() - Observatory.now_jd()) < 0.01 and EarthFrame.era(EarthFrame.year_of(o.tt())) != "outside")
	var lines := o.show_lines
	await _click(_find("[data-obs-view=lines]"))
	check("Figures toggles the stick figures", o.show_lines != lines and o.overlay.show_lines == o.show_lines)
	await _click(_find("[data-obs-view=lines]"))
	await _click(_find("[data-obs-face=E]"))
	check("Face E turns the observer east", absf(angle_difference(main.observer.azimuth, -PI / 2.0)) < 1e-6)
	# Point at the highest of the planets on a night with several up, then back to the wide view.
	o.set_site("paranal")
	o.set_date_text("2026-11-05 08:30")
	await _steps(2)
	var best := ""
	var best_alt := 0.0
	for pn in ["Moon", "Venus", "Mars", "Jupiter", "Saturn"]:
		var azalt: Dictionary = o.target_azalt(pn, main.cam_pos)
		if float(azalt.alt) > best_alt:
			best_alt = azalt.alt
			best = pn
	check("a planet is up for Point at", best != "")
	await _click(_find("[data-obs-point=%s]" % best))
	await _steps(3)
	var on: Dictionary = o.target_azalt(best, main.cam_pos)
	check("Point at centres %s" % best, o.tracking == best and main.observer.fov < 20.0
		and absf(angle_difference(deg_to_rad(on.az), -main.observer.azimuth)) < 0.01 and absf(deg_to_rad(on.alt) - main.observer.elevation) < 0.01)
	await _click(_find("[data-obs-point=Wide]"))
	check("Wide returns to the wide view", o.tracking == "" and main.observer.fov == 70.0)
	await _instrument_walk(o)
	await _click(_find("[data-obs-rate=3600x]"))
	var t0 := o.tdb()
	await _steps(30)
	check("1 h/s runs the clock about an hour a second", not main.state.paused and (o.tdb() - t0) * 24.0 > 0.2)
	main.set_app_mode("sandbox")
	await _steps(3)
	check("leaving the Observatory leaves the ground", not o.active and main.state.cam_mode != "surface" and not o.overlay.visible and o.site_scene == null)

## A choice from a drop-down list: its popup is a window of its own, out of _click's reach.
func _pick(id: String, value: String) -> void:
	var list := _find(id) as HudSelect
	for i in list.options.size():
		if str(list.options[i][0]) == value:
			list.select(i)
			list.item_selected.emit(i)
			return
	check("%s offers %s" % [id, value], false)

## The instrument desk: a target, a frame, holding it beside another telescope's, radio.
func _instrument_walk(o: Observatory) -> void:
	var desk := o.desk
	await _click(_find("[data-obs-rate=pause]"))
	o.set_site("paranal")
	o.set_date_text("2026-11-05 02:00")
	await _steps(3)
	check("the instrument panel is up beside the sky", hud.instrument_panel.is_visible_in_tree() and not hud.tabs.instrumentPanel.is_visible_in_tree())
	await _click(_find("[data-obs-inst=fors2]"))
	check("choosing FORS2 stays at Paranal", desk.key == "fors2" and o.site_key == "paranal")
	var box := _find("obsTarget") as LineEdit
	await _click(box)
	box.select_all()
	await _type("no such place")
	await _key(KEY_ENTER)
	await _steps(2)
	check("an unknown target changes nothing", desk.target.get("name", "") != "no such place")
	await _click(box)
	box.select_all()
	await _type("Saturn")
	await _key(KEY_ENTER)
	await _steps(3)
	check("typing a body aims at it and the view follows", desk.target.get("name") == "Saturn" and o.tracking == "Saturn")
	check("the panel reports where it is", _text_of(_find("obsTAlt")).begins_with("+") and _text_of(_find("obsTSet")) != "—")
	await _drag(_find("obsExposure"), 0.75, 0.3)
	check("Exposure sets a shorter frame", desk.exposure < 1.0)
	await _click(_find("[data-obs-nd=5]"))
	check("the ND toggle applies", desk.nd == 5.0)
	await _click(_find("obsExpose"))
	check("Expose starts a frame off the main thread", desk.is_exposing() and _text_of(_find("obsExpose")).to_lower().contains("exposing"))
	await _frame_done(desk)
	check("a frame arrives with its readouts", not desk.frame.is_empty() and hud.plate_a.texture != null and _text_of(_find("obsFrameStats")).contains("FWHM"))
	var w1: float = hud.instrument_panel.size.x
	await _click(_find("obsHold"))
	await _steps(3)
	check("Hold keeps the frame and widens the panel", not desk.held.is_empty() and _find("obsHeldCol").is_visible_in_tree() and hud.instrument_panel.size.x > w1 + 200.0)
	check("another site's instrument is in the list, not among this site's", not _find("[data-obs-inst=deimos]").is_visible_in_tree())
	_pick("obsElsewhere", "deimos")
	await _steps(3)
	check("choosing DEIMOS moves to Mauna Kea with the held frame", desk.key == "deimos" and o.site_key == "maunakea" and not desk.held.is_empty())
	var seeing0 := desk.seeing_now()
	await _drag(_find("obsSeeing"), 0.5, 0.9)
	check("Seeing is a slider, starting from the site's median", desk.seeing_now() > seeing0)
	_pick("obsElsewhere", "lovell_l")
	await _steps(3)
	check("the Lovell moves to Jodrell Bank and hides the optical controls", o.site_key == "jodrell" and not _find("obsSeeingRow").is_visible_in_tree() and not _find("obsNdRow").is_visible_in_tree())
	# An evening with Cygnus high at Jodrell Bank, so the map below is always taken.
	o.set_date_text("2026-08-01 22:00")
	await _steps(2)
	await _click(box)
	box.select_all()
	await _type("Cyg A")
	await _key(KEY_ENTER)
	await _steps(3)
	var st := desk.status()
	check("Cyg A is in the Lovell's reach (%s)" % st.get("why", ""), st.ok)
	await _click(_find("obsExpose"))
	await _frame_done(desk)
	check("the Lovell maps a source in Jy", desk.frame.kind == "radio" and _text_of(_find("obsFrameStats")).contains("Beam"))
	# Back to the walk's night, when the view is not still following Cygnus from Paranal.
	o.set_date_text("2026-11-05 02:00")
	await _click(_find("obsHold"))
	await _steps(2)
	check("Hold again releases the frame", desk.held.is_empty() and not _find("obsHeldCol").is_visible_in_tree())
	# A target under the horizon: refused with its reason, keeping the last frame.
	o.set_site("paranal")
	await _steps(2)
	var north := EarthFrame.radec_vec(deg_to_rad(10.0), deg_to_rad(85.0))
	desk._set_target({"name": "far north", "kind": "sky", "dir": north, "v": NAN}, false)
	await _steps(2)
	var had := desk.frame
	await _click(_find("obsExpose"))
	check("a target past the mount's limit is refused", not desk.is_exposing() and desk.frame == had and _text_of(_find("obsReach")).contains("limit"))
	# A click on the open sky aims there, without moving the view.
	var look_az: float = main.observer.azimuth
	o.look(0.0, 60.0)
	await _steps(2)
	var c: Vector2 = hud.size * 0.5
	await _click_at(c)
	await _steps(2)
	check("a click on the sky chooses a target near the view's centre", desk.target.get("name") != "far north" and desk.target_dir() != null and (desk.target_dir() as DVec3).dot(_view_dir(o)) > 0.99)
	main.observer.azimuth = look_az
	await _click(_find("[data-obs-nd=0]"))
	await _click(_find("[data-obs-point=Wide]"))

func _frame_done(desk: ObservatoryInstruments) -> void:
	for i in 600:
		if not desk.is_exposing(): return
		await _steps(2)
	check("the frame finished in time", false)

## The view's centre as a J2000 direction.
func _view_dir(o: Observatory) -> DVec3:
	return EarthFrame.from_scene(DVec3.from_v3(main.cam_basis * Vector3(0.0, 0.0, -1.0))).normalized()

## Settings › Controls › Developer mode, its page, a jump and the quick controls.
func _developer_walk() -> void:
	var st = main.state
	await _key(KEY_ESCAPE)
	await _click(_find("[data-set=controls]"))
	check("the Dev tab is hidden while developer mode is off", not _find("[data-set=dev]").is_visible_in_tree() and not DevMode.enabled())
	await _click(_find("devToggle"))
	check("Developer mode shows the Dev tab and is saved", _find("[data-set=dev]").is_visible_in_tree() and DevMode.enabled())
	await _click(_find("[data-set=dev]"))
	check("the Dev tab opens the Developer page", hud.settings_page == "dev" and _find("devPage").is_visible_in_tree())
	await _click(_find("[data-dev-craft=shuttle]"))
	check("a vehicle chip lists its own scenarios", _find("[data-dev-scenario=shuttle:taem]").is_visible_in_tree()
		and not _find("[data-dev-scenario=saturnv:max_q]").is_visible_in_tree())
	await _click(_find("[data-dev-scenario=shuttle:taem]"))
	for i in 600:
		if main.scenario_jump == null and main.flight.vessel != null: break
		await get_tree().process_frame
	await _steps(2)
	var f = main.flight
	check("a scenario button jumps there and closes Settings", f.active and f.autopilot.state_name == "taem"
		and absf(f.vessel.altitude() - 24.4e3) < 500.0 and not hud.settings_open)
	await _key(KEY_ESCAPE)
	check("Settings reopens on the Developer page", hud.settings_open and hud.settings_page == "dev")
	await _click(_find("[data-dev=pause]"))
	check("Pause / resume pauses", st.paused)
	var met: float = f.vessel.met
	await _click(_find("[data-dev=step]"))
	await get_tree().process_frame
	await get_tree().process_frame
	check("Step one frame advances one frame and stays paused (%s s)" % U.fixed(f.vessel.met - met, 4),
		st.paused and f.vessel.met - met > 0.0 and f.vessel.met - met < 0.1)
	await _click(_find("[data-dev=pause]"))
	check("…and resumes", not st.paused)
	await _click(_find("[data-dev-warp=100]"))
	check("a developer warp passes the interlocks", f.dev_warp == 100.0 and _find("[data-dev-warp=100]").active)
	await _click(_find("[data-dev-warp=0]"))
	check("…and Off hands warp back", f.dev_warp == 0.0)
	await _click(_find("[data-dev-program=off]"))
	check("the program Off disengages the autopilot", f.autopilot.program == null)
	await _click(_find("[data-dev-program=glide]"))
	check("a program button engages it", f.autopilot.program == "glide")
	hud.drive_slider("devAlt", 30.0)
	hud.drive_slider("devSpeed", 900.0)
	await _click(_find("[data-dev=teleport]"))
	var air: float = f.vessel.airspeed(f.vessel.r, f.vessel.v, DVec3.new()).length()
	check("Teleport sets altitude and airspeed (%s km, %s m/s)" % [U.fixed(f.vessel.altitude() / 1000.0, 2), U.fixed(air, 0)],
		absf(f.vessel.altitude() - 30e3) < 300.0 and absf(air - 900.0) < 20.0)
	var tiers: Array = hud._targets("[data-render-quality=low]")
	await _click(tiers[-1])
	check("the page's quality tier sets the renderer", main.render_quality == "low")
	await _click(hud._targets("[data-render-quality=medium]")[-1])
	await _click(_find("[data-dev=reset]"))
	for i in 600:
		if main.scenario_jump == null and f.vessel != null and f.vessel.met < 1.0: break
		await get_tree().process_frame
	await _steps(2)
	check("Restart scenario rebuilds it", f.active and f.autopilot.state_name == "taem" and absf(f.vessel.altitude() - 24.4e3) < 500.0)
	await _key(KEY_ESCAPE)
	await _click(_find("[data-set=controls]"))
	await _click(_find("devToggle"))
	check("switching it off hides the Dev tab and saves", not _find("[data-set=dev]").is_visible_in_tree() and not DevMode.enabled())
	await _key(KEY_ESCAPE)
	# Back where the walk found it: the sandbox with both columns open.
	main.end_flight()
	main.set_app_mode("sandbox")
	main.set_panel_open("controlPanel", true)
	await _steps(3)

func _panel_scroll(p: Control) -> float:
	for sc in p.find_children("*", "ScrollContainer", true, false):
		return float((sc as ScrollContainer).scroll_vertical)
	return 0.0

# A dated scenario's clock heads the climate section, and the panel follows the focus.
func _climate_walk() -> void:
	await _setup("climate_world")
	var screen := Rect2(Vector2.ZERO, hud.size)
	check("a dated climate heading keeps the controls on screen", screen.encloses(hud.control_panel.get_global_rect().grow(-0.5)))
	check("the panel names the focused world", _find("cWorld").text == "Mars" and _find("eraLabel").text == "Dry world")
	check("the panel shows that world's temperature", _find("cTemp").text.ends_with("°C") and _find("cTemp").text != "0.0 °C")
	main._stage_set_focus("Earth")
	await _steps(12)
	check("focusing another world moves the panel", _find("cWorld").text == "Earth" and _find("eraLabel").text != "Dry world")
	main._stage_set_focus("Sun")
	await _steps(4)
	check("a star with no home world hides the panel", not hud.ids.climatePanel.is_visible_in_tree())
	check("hiding it leaves the column on screen", screen.encloses(hud.control_panel.get_global_rect().grow(-0.5)))

# The composition editor by real input: a mix, a drag, a typed value, Spawn; then the same
# controls on the live world, and the panel's layout as it grows and shrinks.
func _composition_walk() -> void:
	await _setup("foundry_comp")
	var fp = main.foundry
	var comp: CompositionEditor = fp.comp
	var rects_ok := func() -> bool:
		var panel: Rect2 = hud.control_panel.get_global_rect().grow(0.5)
		for c in comp.find_children("*", "Control", true, false):
			if (c as Control).is_visible_in_tree() and (c as Control).size.x > 0.0:
				var r := (c as Control).get_global_rect()
				if r.position.x < panel.position.x or r.end.x > panel.end.x: return false
		return true
	check("the editor's controls stay inside the panel", rects_ok.call())
	var ys := []
	for c in comp.get_children():
		if c is Control and (c as Control).is_visible_in_tree(): ys.append((c as Control).get_global_rect())
	var overlap := false
	for i in range(1, ys.size()):
		if ys[i].position.y < ys[i - 1].end.y - 0.5: overlap = true
	check("its rows stack without overlapping", not overlap)
	var co2: HudSlider = comp.gases.pCO2.slider
	var before: float = float(fp.preview.inputs.pressures.pCO2)
	await _drag(co2, 0.3, 0.8)
	check("dragging CO₂ moves the draft", fp.inputs.has("pCO2") and float(fp.inputs.pCO2) != before)
	check("and the preview follows it", float(fp.preview.inputs.pressures.pCO2) == float(fp.inputs.pCO2))
	check("the mix reads custom", comp.mix.value == Composition.CUSTOM)
	check("the slider is not fought after release", absf(co2.value - U.log10(float(fp.inputs.pCO2))) < 0.011)
	var field: LineEdit = comp.gases.pCO2.field
	await _click(field)
	field.select_all()
	await _type("1000")
	await _key(KEY_ENTER)
	await _steps(1)
	check("typing past the domain shows the limit", comp.limit_el.is_visible_in_tree())
	check("the limit row is laid out, not clipped", comp.limit_el.get_global_rect().size.y >= 10.0)
	await _click(field)
	field.select_all()
	await _type("0.01")
	await _key(KEY_ENTER)
	await _steps(1)
	check("a good value clears it", not comp.limit_el.is_visible_in_tree() and is_equal_approx(float(fp.inputs.pCO2), 0.01))
	var count: int = main.state.bodies.size()
	await _click(fp.spawn_btn)
	await _steps(2)
	check("Spawn makes the previewed world", main.state.bodies.size() == count + 1)
	var world: Body = main.state.bodies[-1]
	check("with the typed CO₂", is_equal_approx(float(world.climate.pressures.pCO2), 0.01))
	main.state.focus_id = world.id
	main.open_cross_section(true)
	await _steps(3)
	var live: CompositionEditor = main.live_editor.comp
	_reveal(live.pie)
	await _steps(2)
	check("the same controls appear on the live world", live.is_visible_in_tree() and live.pie.is_visible_in_tree())
	await _drag(live.gases.pCO2.slider, 0.2, 0.7)
	await _steps(3)
	check("dragging on the live world edits it", float(world.climate.pressures.pCO2) != 0.01)
	await _click(live.gases.pCO2.row.get_child(3))
	await _steps(3)
	check("the × takes the gas out of its air", float(world.climate.pressures.pCO2) == 0.0)
	check("and its row goes", not live.gases.pCO2.row.is_visible_in_tree())
	main.open_cross_section(false)
	main.remove_body(world.id)
	await _steps(2)

# The showcase by real clicks: from a focused world, through its pin, and back.
func _showcase_walk() -> void:
	await _start("sandbox")
	main.load_preset("solar")
	main._stage_set_focus("Earth")
	await _steps(3)
	hud.set_section_open(hud.section("Focused Object"), true)
	await _steps(2)
	var open_btn: Control = hud.ids.showcaseOpen
	check("a focused world offers a showcase", open_btn.is_visible_in_tree())
	await _click(open_btn)
	await _steps(3)
	check("the click opens it", main.showcase.active and main.state.app_mode == "showcase")
	var screen := Rect2(Vector2.ZERO, hud.size)
	check("the column stays on screen", screen.encloses(hud.control_panel.get_global_rect().grow(-0.5)))
	check("the orrery's sections give way", not hud.ids.focusPanel.is_visible_in_tree())
	check("its own section is shown", _find("scWorld").is_visible_in_tree() and _find("scWorld").text == "Earth")
	await _click(hud.ids.scPinDrop)
	await _steps(2)
	var n: int = main.showcase.pin.n if main.showcase.pin != null else 0
	check("Drop a pin drops one", n >= 1)
	check("its place is read out", _find("scPinAt").text != "—")
	check("its ground wraps inside the panel", hud.control_panel.get_global_rect().grow(0.5).encloses(_find("scPinGround").get_global_rect()))
	await _click(hud.ids.scPinDrop)
	await _steps(2)
	check("the next pin is the next number", main.showcase.pin.n == n + 1)
	# Stand there, and come back.
	await _click(hud.ids.scStand)
	await _steps(2)
	check("Stand here starts a survey and keeps the view", main.showcase.visit != null and main.state.cam_mode == "orbit")
	check("and says how it is going", hud.ids.scFoot.is_visible_in_tree() and _find("scSurvey").is_visible_in_tree())
	main.showcase.visit.site.finish_now()
	await _steps(4)
	check("then goes down to the ground", main.state.cam_mode == "surface" and main.showcase.visit.ready)
	for i in 30: main.animate(1.0 / 60.0)
	await _steps(2)
	check("the panel reads the ground", _find("ssTemp").text.ends_with("°C") and _find("ssWind").text != "")
	check("its column stays on screen", screen.encloses(hud.control_panel.get_global_rect().grow(-0.5)))
	check("the buttons change places", not hud.ids.scStand.is_visible_in_tree() and hud.ids.scBack.is_visible_in_tree())
	# The vehicles: every one listed, the usable ones taken by a click, their console along the bottom.
	var list: Control = hud.ids.scVehicleList
	var cars: Array = list.get_children().filter(func(c): return c is HudButton and not c.is_queued_for_deletion())
	check("the vehicles are listed, all %d" % SurfaceTraverse.ORDER.size(), cars.size() == SurfaceTraverse.ORDER.size())
	var usable: Array = cars.filter(func(c): return not (c as HudButton).disabled)
	if usable.size() < cars.size(): check("and why the others cannot go", hud.ids.scVehicleWhy.is_visible_in_tree() and _find("scVehicleWhy").text != "")
	await _click(hud.ids.scBack)
	await _steps(3)
	check("Back to orbit comes back", main.showcase.visit == null and main.state.cam_mode == "orbit" and hud.ids.scStand.is_visible_in_tree())
	await _click(hud.ids.scLeave)
	await _steps(3)
	check("Leave goes back to the orrery", not main.showcase.active and main.state.app_mode == "sandbox")
	check("and the orrery's column is back", hud.ids.focusPanel.is_visible_in_tree())

# A vehicle at a pin on the Moon, which always offers the LRV: taken by a click, driven by the keys, left by its button.
func _vehicle_walk() -> void:
	main.load_preset("solar")
	main.set_app_mode("showcase", {"body": "Moon"})
	main.showcase.drop_pin()
	main.showcase.stand()
	main.showcase.visit.site.finish_now()
	await _steps(4)
	var lrv: HudButton = hud._find_sel("[data-vehicle=lrv]")
	check("the LRV is offered on the Moon", lrv != null and not lrv.disabled)
	await _click(lrv)
	await _steps(4)
	var screen := Rect2(Vector2.ZERO, hud.size)
	var console: Control = hud.mount("driveConsole")
	check("a click takes its controls", main.showcase.visit.at_controls())
	check("its console is up, on screen and clear of the column", console.is_visible_in_tree() and screen.encloses(console.get_global_rect().grow(-0.5))
		and not console.get_global_rect().intersects(hud.control_panel.get_global_rect()))
	check("in place of the readout", not hud.readout.is_visible_in_tree())
	var said := " ".join(console.find_children("*", "Label", true, false).map(func(l): return (l as Label).text))
	check("the console labels the keys: %s" % said.left(80), said.contains("drive") and said.contains("steer"))
	await _key(KEY_C)
	await _steps(2)
	check("C changes its camera", main.showcase.visit.traverse.mode == "orbit")
	await _key(KEY_U)
	await _steps(2)
	check("U leaves the controls", not main.showcase.visit.at_controls() and not console.is_visible_in_tree() and hud.ids.scVehicleTake.is_visible_in_tree())
	await _click(hud.ids.scVehicleTake)
	await _steps(2)
	check("Take the controls is back at it", main.showcase.visit.at_controls())
	await _click(hud.ids.scVehicleLeave)
	await _steps(3)
	check("Leave the controls stands at the pin again", not main.showcase.visit.at_controls() and not console.is_visible_in_tree())
	main.showcase.leave_surface()
	main.set_app_mode("sandbox")
	await _steps(2)

func _layout_walk() -> void:
	check("automatic scale fits a smaller usable display", is_equal_approx(main.fitted_window_scale(2.0, Vector2i(1280, 720)), 1.2))
	for usable in [Vector2i(1280, 720), Vector2i(1000, 1000), Vector2i(903, 1000)]:
		main.configure_window_scale(main.fitted_window_scale(2.0, usable))
		check("fitted physical minimum fits %s usable pixels" % usable, get_window().min_size.x <= usable.x and get_window().min_size.y <= usable.y)
	check("automatic scale retains native scale when it fits", main.fitted_window_scale(2.0, Vector2i(2560, 1538)) == 2.0)
	var fits := true
	for width in range(900, 4001):
		var minimum: Vector2i = main.minimum_window_size(main.fitted_window_scale(4.0, Vector2i(width, 4000)))
		if minimum.x > width or minimum.y > 4000: fits = false; break
	check("fitted minimum stays inside usable widths 900 through 4000", fits)
	for scale in [1.0, 1.5, 2.0]:
		for logical in [Vector2i(900, 600), Vector2i(1024, 600), Vector2i(1041, 600), Vector2i(1078, 600), Vector2i(1280, 600)]:
			# Retina windows have even physical widths; scale 2 preserves logical 1041.
			if logical.x == 1041:
				if scale != 2.0: continue
			elif logical.x > 1024 and scale != 1.0: continue
			main.configure_window_scale(scale)
			get_window().size = Vector2i((Vector2(logical) * scale).ceil())
			await _steps(8)
			var tag := "%dx%d scale %.1f" % [logical.x, logical.y, scale]
			print("HUDCHECK LAYOUT CONFIG ", tag, " physical=", get_window().size, " logical=", hud.size)
			check(tag + " logical viewport", hud.size.is_equal_approx(Vector2(logical)))
			await _start("learn")
			var L = main.lessons
			L.open_lesson(Lessons.LESSON_ORDER[0].key, 0)
			for module in Lessons.MODULES: L.open[module.id] = true
			L.render_panel()
			await _steps(8)
			check(tag + " lesson leaves both columns unobscured", not hud.lesson_card.get_global_rect().intersects(hud.course_panel.get_global_rect()) and not hud.lesson_card.get_global_rect().intersects(hud.control_panel.get_global_rect()))
			var full_width: bool = is_equal_approx(hud.lesson_card.size.x, hud.size.x - 32.0)
			check(tag + " lesson leaves the readout band clear", not hud.lesson_card.get_global_rect().intersects(hud.readout.get_global_rect()) and (not full_width or hud.lesson_card.get_global_rect().end.y <= hud.readout.position.y - 12.0 + 0.5))
			var last: Control = null
			for c in hud.course_panel.find_children("*", "Control", true, false):
				if c is BoxButton and c.kind in ["LessonItem", "LessonDone"]: last = c
			await _click(last)
			check(tag + " bottom course lesson can be clicked", L.key == Lessons.LESSON_ORDER[-1].key)
			L.open_lesson(Lessons.LESSON_ORDER[0].key, 0)
			await _steps(5)
			await _click(hud.lc.next)
			check(tag + " lesson Next can be clicked", L.step_ix == 1)
			await _click(hud.lc.close)
			check(tag + " lesson Close can be clicked", L.key == null)
			await _setup("lesson_cutaway")
			await _steps(5)
			var editor: Control = hud.xsec_panel
			check(tag + " cutaway editor and controls do not overlap the lesson", editor.is_visible_in_tree() and editor.size.y > 60.0 and not editor.get_global_rect().intersects(hud.lesson_card.get_global_rect()) and not hud.control_panel.get_global_rect().intersects(hud.lesson_card.get_global_rect()))
			await _click(_panel_close(editor))
			check(tag + " cutaway editor Close can be clicked", not main.xsec_open)

			main.last_craft = "saturnv"
			await _start("flight")
			for i in 30: await get_tree().process_frame
			check(tag + " Spaceflight opens the hangar", main.hangar.visible and main.hangar.card.is_visible_in_tree())
			check(tag + " the hangar's card fits the frame", Rect2(Vector2.ZERO, hud.size).encloses(main.hangar.card.get_global_rect()))
			var go: Control = null
			for b in main.hangar.card.find_children("*", "HudButton", true, false):
				if (b as HudButton).kind == "Primary": go = b
			await _click(go)
			for i in 60:
				if main.flight.vessel != null: break
				await get_tree().process_frame
			await _steps(5)
			check(tag + " Start mission flies the craft", main.flight.vessel != null)
			var con: Control = main.flight.console
			check(tag + " the flight console fits the frame", con != null and Rect2(Vector2.ZERO, hud.size).encloses(con.get_global_rect().grow(-0.5)))
			await _click(con.buttons["systems"])
			await _steps(2)
			check(tag + " Systems opens above the console", hud.flight_panel.is_visible_in_tree() and not hud.flight_panel.get_global_rect().intersects(con.get_global_rect()))
			await _click(main.flight.hud.prog_btns["ascent"])
			check(tag + " launch program can be clicked", main.flight.count != null or main.flight.autopilot.program == "ascent")
			await _click(main.flight.hud.mode_btns["prograde"])
			check(tag + " attitude mode can be clicked", main.flight.autopilot.mode == "prograde")
			var warp: int = main.flight.warp_idx
			await _click(_find("[data-warp=1]"))
			check(tag + " forward warp can be clicked", main.flight.warp_idx != warp)
			await _click(con.buttons["exit"])
			check(tag + " the console's Exit asks whether to save the flight", main.saves_ui.visible and main.saves_ui.view == "prompt" and main.flight.active)
			await _click(_save_button("savePrompt1"))
			check(tag + " Leave without saving leaves flight", not main.flight.active and not main.saves_ui.visible)

func _panel_close(p: Control) -> Control:
	for b in p.find_children("*", "", true, false):
		if b is Control and (b as Control).is_visible_in_tree() and _text_of(b) == "✕":
			return b
	return null

func _search_edit() -> LineEdit:
	return hud.get_el("presetSearch") as LineEdit

func _search_text() -> String:
	return str(_search_edit().text)

## The rect of every visible Control under `c`, to the depth of `hdepth`.
func _dump(c: Node, depth: int) -> void:
	if c == null or depth > int(args.get("hdepth", "6")): return
	if c is Control and (c as Control).is_visible_in_tree():
		var r := (c as Control).get_global_rect()
		print("%s%s %s [%.1f %.1f %.1f %.1f] min %s %s" % ["  ".repeat(depth), c.get_class(), c.get_script().resource_path.get_file() if c.get_script() else "",
			r.position.x, r.position.y, r.size.x, r.size.y, (c as Control).get_combined_minimum_size(), _text_of(c as Control).left(24)])
		if c is Label and (c as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
			print("%s  lines %d hang %s" % ["  ".repeat(depth), (c as Label).get_line_count(), c.get("hang")])
		for k in c.get_children():
			_dump(k, depth + 1)

# ---- frame timing ------------------------------------------------------------------
func _perf() -> void:
	var processing: bool = main.is_processing()
	main.set_process(false)
	var clock: float = main.state.time
	await _steps(120)
	var shown: Array = []
	var hidden: Array = []
	for block in 8:
		var on := block % 2 == 0
		hud.visible = on
		await _steps(5)
		var t := Time.get_ticks_usec()
		for i in 60:
			main.animate(1.0 / 60.0)
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			(shown if on else hidden).append((now - t) / 1000.0)
			t = now
	check("performance frames advance the simulation clock once each", absf(main.state.time - clock - 640.0 / 60.0) < 1e-7)
	hud.visible = true
	main.set_process(processing)
	print("HUDCHECK PERF %s shown %s hidden %s" % [args.get("hstate", ""), _stats(shown), _stats(hidden)])

static func _stats(a: Array) -> String:
	var s := a.duplicate()
	s.sort()
	var sum := 0.0
	for v in s: sum += v
	return "mean %.2f p99 %.2f max %.2f ms" % [sum / s.size(), s[ceili(s.size() * 0.99) - 1], s[-1]]
