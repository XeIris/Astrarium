extends RefCounted

# Development checks use the real stage and are excluded from exports.
var stage: Node
var state: SimState
var lessons: LessonUI.Course
var flight: Spaceflight
var hud: Hud
var _cmd: Dictionary

func _init(main: Node) -> void:
	stage = main
	state = main.state
	lessons = main.lessons
	flight = main.flight
	hud = main.hud
	_cmd = main._cmd

# Yield rendered frames so the wrapper can detect first-use shader errors.
func _preset_check() -> void:
	stage.set_process(false)
	var rows := []
	var errs := []
	var expected_mergers := ["nsmerger", "binarystar", "stellar_zoo"]
	for key in Presets.PRESET_ORDER:
		print("PRESETCHECK BEGIN ", key)
		stage.load_preset(key)
		var n0 := state.bodies.size()
		for i in 60:
			stage.animate(1.0 / 60.0)
			await stage.get_tree().process_frame
		var n1 := state.bodies.size()
		rows.append("%s: %d->%d" % [key, n0, n1])
		# These scenarios intentionally contain contact mergers.
		if n1 < n0 and not expected_mergers.has(key):
			errs.append("%s: lost %d bodies in one second (%s)" % [key, n0 - n1, Presets.PRESETS[key].name])
		for b in state.bodies:
			if not b.pos.is_finite_v() or not b.vel.is_finite_v() or not is_finite(b.mass):
				errs.append("%s: nonfinite state for body %d" % [key, b.id])
		print("PRESETCHECK END ", key)
	print("PRESETCHECK ROWS ", " | ".join(rows))
	print("PRESETCHECK LOST ", errs)
	print("PRESETCHECK DONE ", Presets.PRESET_ORDER.size())
	stage.get_tree().quit(1 if not errs.is_empty() else 0)

# Compare settled lifecycle counts after one cache-warming pass.
func _leak_check() -> void:
	stage.set_process(false)
	_isolate_input()
	lessons.store = ""
	lessons.progress = {"done": {}, "last": null}
	var keys: Array = Presets.PRESET_ORDER
	var frames_start := _frame_counts()
	var baseline := []
	var failures := []
	for pass_i in 5:
		# Star flares draw from the global RNG, and a FLARE badge first shown in a
		# later pass adds a font size cache. Seeded passes repeat the same work.
		seed(int(_cmd.get("seed", 0)))
		stage.hud_acc = 0.0
		for key in keys:
			stage.load_preset(key)
			for i in 10: stage.animate(1.0 / 60.0)
			await stage.get_tree().process_frame
		stage.load_preset("solar")
		for i in 3: await stage.get_tree().process_frame
		for k in ["falcon9", "saturnv"]:
			await stage.launch_craft(k)
			for i in 20: await stage.get_tree().process_frame
			stage.end_flight()
			for i in 3: await stage.get_tree().process_frame
		# Toast and fade lifetimes use wall time.
		await stage.get_tree().create_timer(5.0).timeout
		# A timed-out SceneTreeTimer is released after the frame's callbacks.
		for i in 2: await stage.get_tree().process_frame
		var marked := false
		for i in 600:
			marked = _mark_input()
			if marked: break
			await stage.get_tree().process_frame
		if not marked:
			printerr("LEAKCHECK FAILED: OS input arrived in every frame for 600 frames")
			stage.get_tree().quit(1)
			return
		if not _drew_since(frames_start, "LEAKCHECK"): return
		frames_start = _frame_counts()
		_fill_glyph_caches()
		var current := [int(Performance.get_monitor(Performance.OBJECT_COUNT)),
			int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
			int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
			int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))]
		if pass_i == 0:
			baseline = current
		else:
			for metric in 4:
				if current[metric] > baseline[metric]:
					failures.append("pass %d metric %s grew %d->%d" % [pass_i,
						["objects", "resources", "nodes", "orphans"][metric], baseline[metric], current[metric]])
		print("LEAKCHECK pass %d objects=%d resources=%d nodes=%d vmem=%.1fMB" % [pass_i,
			Performance.get_monitor(Performance.OBJECT_COUNT),
			Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	print("LEAKCHECK FAILURES ", failures)
	print("LEAKCHECK DONE")
	stage.get_tree().quit(1 if not failures.is_empty() else 0)

# Holds a transient state until the renderer has drawn it. Awaiting process_frame is not
# enough: a covered window keeps processing without drawing. Headless never draws.
func _drawn_frame() -> void:
	var drawn := Engine.get_frames_drawn()
	var deadline := Time.get_ticks_msec() + 10000
	await stage.get_tree().process_frame
	if DisplayServer.get_name() == "headless": return
	while Engine.get_frames_drawn() == drawn:
		if Time.get_ticks_msec() >= deadline:
			printerr("SOAK FAILED: no frame drawn in 10 s; is the window covered?")
			stage.get_tree().quit(1)
			return
		await stage.get_tree().process_frame

# Post-warmup growth fails; --verbose additionally exposes leaks on shutdown.
func _soak_check() -> void:
	stage.set_process(false)
	stage.set_process_input(false)
	stage.set_process_unhandled_input(false)
	_isolate_input()
	if not _cmd.has("seed"): _cmd.seed = 0
	lessons.store = ""
	lessons.progress = {"done": {}, "last": null}
	var rounds := int(_cmd.get("rounds", 4))
	if rounds < 3:
		printerr("SOAK FAILED: at least three rounds are required")
		stage.get_tree().quit(1)
		return
	var only: PackedStringArray = str(_cmd.get("soak", "")).split(",", false)
	var failures := []
	var fallback_assets: bool = str(_cmd.get("soakassets", "1")) == "0"
	if fallback_assets:
		for key in Vehicles.VEHICLES: CraftAssets.CACHE[key] = null
	var feats := {
		"spawn_remove": func():
			for t in ["star", "planet", "gas-giant", "bh", "neutron", "white-dwarf", "world"]:
				stage.spawn_orbiting(t)
			for i in 20: stage.animate(1.0 / 60.0)
			await _drawn_frame()
			while state.bodies.size() > 1: stage.remove_body(state.bodies[-1].id)
			# Flashes age in animate(), so a wall-clock wait cannot settle them.
			var was_paused: bool = state.paused
			state.paused = true
			for i in 900:
				if stage.flashes.is_empty(): break
				stage.animate(1.0 / 60.0)
			state.paused = was_paused
			if not stage.flashes.is_empty(): failures.append("spawn_remove: flashes did not settle"),
		"edit_mass": func():
			for b in state.bodies.duplicate():
				if b.type == "star":
					stage.edit_body(b, {"mass": b.mass * 1.1})
					for i in 5: stage.animate(1.0 / 60.0)
					await _drawn_frame()
					stage.edit_body(b, {"mass": b.mass / 1.1})
			for i in 10: stage.animate(1.0 / 60.0),
		"true_scale": func():
			stage.set_true_scale(true); for i in 5: stage.animate(1.0 / 60.0)
			await _drawn_frame()
			stage.set_true_scale(false); for i in 5: stage.animate(1.0 / 60.0),
		"editor": func():
			for spec in [{"type": "star", "mass": 1.0, "radiusSun": 100.0},
				{"type": "neutron", "mass": 1.4}, {"type": "planet", "mass": 3e-6},
				{"type": "bh", "mass": 1e-15}]:
				stage.clear_bodies()
				var body: Body = stage.spawn_body(spec)
				state.focus_id = body.id
				stage.open_cross_section()
				stage.live_editor.curve.set_focus(true)
				for spin in [0.1, 0.2]:
					stage.edit_body(body, {"spinFrac": spin})
					stage.show_cross_section(body)
					stage.live_editor.sync(body)
					await stage.get_tree().process_frame
				stage.edit_body(body, {"name": "Edited", "pos": [1.0, 2.0, 3.0], "vel": [0.1, 0.0, 0.0]})
				stage.edit_body(body, {"pos": [0.0, 0.0, 0.0], "vel": [0.0, 0.0, 0.0]})
				if body.climate != null:
					var comp: CompositionEditor = stage.live_editor.comp
					comp._on_mix("venus")
					stage.live_editor._flush()
					stage.live_editor.sync(body)
					comp._on_remove("pSO2")
					comp._on_mix("earth")
					stage.live_editor._flush()
					stage.live_editor.sync(body)
					await stage.get_tree().process_frame
				stage.live_editor._last_apply = Time.get_ticks_msec()
				stage.live_editor.queue({"spinFrac": 0.3})
				stage.remove_body(body.id)
				if stage.live_editor.pending != null or stage.live_editor.body != null:
					failures.append("editor: removed body retained pending work")
			for mix in ["earth", "venus", "bare", Composition.DRAWN]:
				stage.foundry.set_type("planet")
				stage.foundry.comp._on_mix(mix)
				stage.foundry.update()
				await stage.get_tree().process_frame,
		"paint": func():
			var b: Body = stage.get_stars()[0] if not stage.get_stars().is_empty() else state.bodies[0]
			state.focus_id = b.id
			for k in ["ring", "belt", "cloud"]: stage._on_paint(k)
			for i in 5: stage.animate(1.0 / 60.0)
			await _drawn_frame()
			stage._on_paint("clear")
			for i in 5: stage.animate(1.0 / 60.0),
		"xsec": func():
			var b: Body = state.bodies[0]
			state.focus_id = b.id
			stage.open_cross_section(true); for i in 5: stage.animate(1.0 / 60.0)
			await _drawn_frame()
			stage.open_cross_section(false),
		"cam_modes": func():
			# Solar has no home world, so its surface mode falls back to orbit.
			stage.load_preset("trisolaris")
			for m in ["free", "surface", "orbit"]:
				stage.set_cam_mode(m); for i in 5: stage.animate(1.0 / 60.0)
				if state.cam_mode != m: failures.append("cam_modes: %s fell back to %s" % [m, state.cam_mode])
				await _drawn_frame(),
		"quality": func():
			for q in ["high", "low", "medium"]:
				stage.set_render_quality(q); stage.set_lighting_quality("high" if q == "high" else "low")
				await stage.get_tree().process_frame
			for i in 4: stage.set_band(i); await stage.get_tree().process_frame
			stage.set_band(0),
		"lessons": func():
			lessons.progress = {"done": {}, "last": null}
			stage.set_app_mode("learn", {"quiet": true})
			for e in Lessons.LESSON_ORDER:
				var steps: Array = Lessons.find_lesson(e.key).lesson.steps
				for si in steps.size():
					lessons.open_lesson(e.key, si)
					for i in 2: stage.animate(1.0 / 60.0)
				await stage.get_tree().process_frame
			stage.set_app_mode("sandbox"),
		"voyager": func():
			stage.open_hangar("voyager2")
			stage.hangar_start("voyager2", "", "voyager")
			var replay: VoyagerReplay = stage.voyager_replay
			replay.jump(5)
			stage.animate(0.0)
			await _drawn_frame()
			replay.set_view(true)
			stage.animate(0.0)
			await _drawn_frame()
			replay.closed.emit()
			stage.close_hangar()
			for i in 5: await stage.get_tree().process_frame,
		"model_viewer": func():
			CraftAssets.craft_models_ready(Vehicles.VEHICLES.keys())
			for k in Vehicles.VEHICLES:
				stage.show_model(k)
				if fallback_assets and stage.model_view.craft.authored:
					failures.append("model_viewer: expected fallback for " + str(k))
				for i in 5:
					stage.animate(1.0 / 60.0)
					await stage.get_tree().process_frame
			stage.close_model_viewer(),
		"eva_pod": func():
			flight.phase_rng.seed = int(_cmd.seed)
			await stage.launch_craft("evapod")
			for i in 3: stage.animate(0.0); await stage.get_tree().process_frame
			if flight.interior.group != null: failures.append("eva_pod: interior loaded before entry")
			for cycle in range(3):
				flight.set_camera_mode("interior")
				flight.key_action("gear")
				for i in 5: stage.animate(1.0/60.0)
				if flight.interior.group == null or flight.local.camera.near > .011:
					failures.append("eva_pod: interior or close depth range missing")
				await _drawn_frame()
				flight.set_camera_mode("orbit")
				await stage.get_tree().process_frame
				if flight.interior.group != null: failures.append("eva_pod: interior retained outside")
			stage.end_flight()
			for i in 5: await stage.get_tree().process_frame
			hud.toast("", 1),
		"ranger": func():
			flight.phase_rng.seed=int(_cmd.seed)
			await stage.launch_craft("ranger")
			for cycle in range(3):
				flight.set_camera_mode("interior")
				flight.key_action("gear")
				for i in 5: stage.animate(1.0/60.0)
				if flight.interior.group==null or flight.local.camera.near>.011:
					failures.append("ranger: interior or depth range missing")
				await _drawn_frame()
				flight.set_camera_mode("orbit")
				await stage.get_tree().process_frame
				if flight.interior.group!=null: failures.append("ranger: cabin retained after exit")
			stage.end_flight()
			for i in 5: await stage.get_tree().process_frame
			hud.toast("",1),
		"discovery": func():
			stage.load_preset("jovian_voyage")
			flight.phase_rng.seed=int(_cmd.seed)
			await stage.launch_craft("discovery")
			state.paused=false
			for i in 120:stage.animate(1.0/60.0)
			if flight.craft.stages[0].parts.rotors.size()!=1 or flight.craft.stages[0].deploy<.99:
				failures.append("discovery: rotor or opened pod bays missing")
			if flight.vessel.telemetry.get("centrifuge",{}).is_empty():
				failures.append("discovery: artificial gravity telemetry missing")
			await _drawn_frame()
			state.paused=true
			stage.end_flight()
			for i in 5:await stage.get_tree().process_frame
			hud.toast("",1),
		"docking": func():
			for id in ["evapod:pod_berth", "ranger:spin_match", "lander:axial_recovery"]:
				var error: String = await stage.jump_scenario(id)
				if error != "" or flight.docking == null or not flight.docking.latched:
					failures.append("docking: " + id + " failed to capture " + error)
					stage.end_flight()
					continue
				var carrier := flight.docking.craft.group
				for i in 60: stage.animate(1.0 / 60.0)
				await _drawn_frame()
				stage.end_flight()
				for i in 5: await stage.get_tree().process_frame
				if is_instance_valid(carrier) or flight.docking != null:
					failures.append("docking: carrier retained after " + id)
			hud.toast("", 1),
		"kerr": func():
			var error: String = await stage.jump_scenario("endurance:kerr_orbit")
			if error != "" or flight.kerr_demo.is_empty():
				failures.append("kerr: failed to start " + error)
			else:
				var before: float = flight.vessel.met
				for i in 60: stage.animate(1.0 / 60.0)
				if flight.vessel.met <= before: failures.append("kerr: proper clock stalled")
				await _drawn_frame()
			stage.end_flight()
			for i in 5: await stage.get_tree().process_frame
			if not flight.kerr_demo.is_empty(): failures.append("kerr: orbit retained after exit")
			hud.toast("", 1),
		"flight_stage": func():
			await stage.launch_craft("saturnv")
			state.paused = false
			flight.run_program("ascent")
			for i in 900: stage.animate(1.0 / 60.0)
			if not flight.active or flight.vessel.met < 14.9 or flight.vessel.phase != Vessel.PHASE.ASCENT:
				failures.append("flight_stage: ascent did not execute")
			for s in 3:
				# A fueled, burning stage refuses separation; exhaust it to exercise the transition.
				flight.vessel.current_stage.prop = 0.0
				flight.key_action("stage")
				for i in 30: stage.animate(1.0 / 60.0)
			if flight.vessel.stage_events != 3:
				failures.append("flight_stage: expected three separations, got %d" % flight.vessel.stage_events)
			stage._on_flight_cam_cycle(); stage._on_flight_cam_cycle()
			for i in 5: await stage.get_tree().process_frame
			stage.end_flight()
			hud.toast("", 1)
			var deadline := Time.get_ticks_msec() + 3000
			while hud._toast_timer > 0.0 or (hud._toast_tween and hud._toast_tween.is_running()):
				await stage.get_tree().process_frame
				if Time.get_ticks_msec() >= deadline:
					printerr("SOAK FAILED: flight notification did not settle")
					stage.get_tree().quit(1)
					return,
		"flight_catch": func():
			# The program button restarts the flight as a booster coming home to a
			# tower, which builds the complex and its arms mid-flight.
			await stage.launch_craft("starship")
			state.paused = false
			flight.run_program("catch")
			for i in 300: stage.animate(1.0 / 60.0)
			if flight.vessel.catch_tower == null or flight.site == null or flight.autopilot.program != "catch":
				failures.append("flight_catch: the return did not start")
			stage.end_flight()
			hud.toast("", 1)
			var deadline := Time.get_ticks_msec() + 3000
			while hud._toast_timer > 0.0 or (hud._toast_tween and hud._toast_tween.is_running()):
				await stage.get_tree().process_frame
				if Time.get_ticks_msec() >= deadline:
					printerr("SOAK FAILED: flight notification did not settle")
					stage.get_tree().quit(1)
					return,
		"scenario": func():
			# Developer jumps: an ascent fast-forwarded through a separation (its falling
			# stage and trail laid undrawn) and a built booster return.
			for spec in ["falcon9:fairing", "starship:tower_catch"]:
				if await stage.jump_scenario(spec) != "": failures.append("scenario: %s did not jump" % spec)
				for i in 30: stage.animate(1.0 / 60.0)
			# Left in flight mode: the first switch from the sandbox shapes the flight
			# HUD's text once, which is not the jump's to answer for.
			stage.end_flight()
			hud.toast("", 1)
			var deadline := Time.get_ticks_msec() + 3000
			while hud._toast_timer > 0.0 or (hud._toast_tween and hud._toast_tween.is_running()):
				await stage.get_tree().process_frame
				if Time.get_ticks_msec() >= deadline:
					printerr("SOAK FAILED: scenario notification did not settle")
					stage.get_tree().quit(1)
					return,
		"showcase": func():
			for name in ["Earth", "Mars"]:
				stage.set_app_mode("showcase", {"body": name})
				for i in 30: stage.animate(1.0 / 60.0)
				for pins in 3:
					stage.showcase.drop_pin()
					for i in 5: stage.animate(1.0 / 60.0)
				await _drawn_frame()
				stage.set_app_mode("sandbox")
				for i in 5: stage.animate(1.0 / 60.0),
		"surface": func():
			for name in ["Earth", "Mars"]:
				stage.set_app_mode("showcase", {"body": name})
				stage.showcase.drop_pin()
				stage.showcase.stand()
				stage.showcase.visit.site.finish_now()
				for i in 20: stage.animate(1.0 / 60.0)
				await _drawn_frame()
				stage.showcase.leave_surface()
				stage.set_app_mode("sandbox")
				for i in 5: stage.animate(1.0 / 60.0),
		"observatory": func():
			# Enter, every site and its instruments, dates at both ends of the range and past
			# it, the overlays, a running clock, and back out.
			stage.set_app_mode("observatory")
			var o: Observatory = stage.observatory
			# Round the picker, its fades and each site's film.
			for step in ObservatorySites.ORDER.size():
				o.picker_step(1)
				for i in 40: stage.animate(1.0 / 60.0)
				await _drawn_frame()
			o.observe()
			for key in ObservatorySites.ORDER:
				o.set_site(key)
				for d in ["1926-01-01 03:00", "2126-12-31 22:00", "2400-06-21 00:00"]:
					o.set_date_text(d)
					for i in 3: stage.animate(1.0 / 60.0)
				for k in Telescopes.at_site(key):
					o.desk.set_instrument(k)
					o.desk.set_target_text("Jupiter")
					stage.animate(1.0 / 60.0)
			o.set_custom(10.0, 20.0, 100.0)
			for i in 3: stage.animate(1.0 / 60.0)
			for v in ["lines", "names", "bounds"]: stage._on_obs_action("view", v)
			o.set_rate("3600x")
			for i in 10: stage.animate(1.0 / 60.0)
			await _drawn_frame()
			for v in ["lines", "names", "bounds"]: stage._on_obs_action("view", v)
			# The desk: an optical frame held beside a radio map, and away again.
			o.set_rate("pause")
			o.set_site("paranal")
			o.set_date_text("2026-11-05 02:00")
			for i in 3: stage.animate(1.0 / 60.0)
			o.desk.set_instrument("fors2")
			o.desk.exposure = 0.01
			o.desk.nd = 5.0
			o.desk.set_target_text("Saturn")
			o.desk.expose()
			o.desk.finish_into_frame()
			o.desk.hold()
			o.desk.set_instrument("lovell_l")
			o.desk.set_target_text("Cas A")
			o.desk.expose()
			o.desk.finish_into_frame()
			for i in 3: stage.animate(1.0 / 60.0)
			await _drawn_frame()
			o.desk.release_hold()
			stage.set_app_mode("sandbox"),
		"events": func():
			# Each event, seen from every station, at its console and at the source, then left.
			stage.set_app_mode("events")
			var ev: CosmicEvents = stage.events
			for id: String in EventCatalog.ORDER:
				ev.start(id, {"seed": 7})
				var keys: Array = ev.run.stations().map(func(st): return st.key)
				for view in ["site", "data", "source"]:
					for k in keys if view != "source" else keys.slice(0, 1):
						ev.select_station(k)
						ev.set_view(view)
						for i in 4: stage.animate(1.0 / 60.0)
						# A view left before its workers finish keeps nothing of theirs until a later round, and on a
						# busy machine that would make the first round the smaller one.
						for i in 1200:
							if i >= 20 and ev.run.idle(): break
							await stage.get_tree().process_frame
							stage.animate(0.0)
						await _drawn_frame()
			ev.open_archive()
			for i in 4: stage.animate(1.0 / 60.0)
			await _drawn_frame()
			stage.set_app_mode("sandbox"),
		"galaxy": func():
			# In from the orrery, every framing, layer and rate, the tracers stepping, and
			# out again through an orrery scenario.
			stage.load_preset("gal_milkyway")
			var g: GalaxyScene = stage.galaxy
			g.wait_tracers()
			for f in ["whole", "face", "edge", "sun", "centre"]:
				stage._on_galaxy_action("frame", f)
				for i in 6: stage.animate(1.0 / 60.0)
				await _drawn_frame()
			for l in ["tracers", "stars", "glow", "tracers", "stars", "glow"]:
				stage._on_galaxy_action("layer", l)
				stage.animate(1.0 / 60.0)
			for r in [20.0, 0.0, 5.0]:
				stage._on_galaxy_action("rate", r)
				for i in 4: stage.animate(1.0 / 60.0)
			stage._on_slider("galExposure", 0.5)
			stage._on_slider("galExposure", 0.0)
			# Every landmark flown to and framed.
			for lm in GalLandmarks.of("milky_way"):
				stage._on_galaxy_action("landmark", String(lm.id))
				for i in 3: stage.animate(1.0 / 60.0)
				await _drawn_frame()
			# Reset view and sky inside the scene, which has no orrery preset to read.
			stage._on_reset_view()
			stage._on_sky_reset()
			stage.animate(1.0 / 60.0)
			await _drawn_frame()
			if g.tracers == null or g.tracers.steps == 0: failures.append("galaxy: the tracers did not step")
			# The galaxies of their own scenes: each framed, flown to its landmarks, and left.
			for k in ["gal_m51", "gal_m87", "gal_m104"]:
				stage.load_preset(k)
				g.wait_tracers()
				if not g.active or g.visual == null: failures.append("galaxy: %s did not open" % k)
				for f in ["whole", "face", "edge"]:
					stage._on_galaxy_action("frame", f)
					for i in 3: stage.animate(1.0 / 60.0)
					await _drawn_frame()
				for lm in GalLandmarks.of(String(g.model.key)):
					stage._on_galaxy_action("landmark", String(lm.id))
					for i in 3: stage.animate(1.0 / 60.0)
					await _drawn_frame()
			stage.load_preset("solar")
			if g.active or g.visual != null: failures.append("galaxy: the scene outlived the switch to solar"),
		"encounter": func():
			# The MW–M31 encounter built, gone live and stepped on its worker while frames draw,
			# then left mid-batch.
			stage.load_preset("gal_mw_m31")
			var g: GalaxyScene = stage.galaxy
			g.wait_tracers()
			g.encounter.go_live()
			stage._on_galaxy_action("rate", 100.0)
			for i in 8:
				stage.animate(1.0 / 60.0)
				await _drawn_frame()
			g.wait_encounter()
			if g.encounter == null or g.encounter.live.steps == 0: failures.append("encounter: the live galaxies did not step")
			stage.animate(1.0 / 60.0)
			stage.load_preset("solar")
			if g.active or g.encounter != null or g.enc_visual != null: failures.append("encounter: the scene outlived the switch to solar")
			# The Antennae, live from their first step.
			stage.load_preset("gal_antennae")
			g.wait_tracers()
			stage._on_galaxy_action("rate", 20.0)
			for i in 4:
				stage.animate(1.0 / 60.0)
				await _drawn_frame()
			g.wait_encounter()
			if g.encounter == null or not g.encounter.is_live(): failures.append("encounter: the Antennae did not go live")
			stage.load_preset("solar")
			if g.active or g.encounter != null: failures.append("encounter: the Antennae outlived the switch to solar"),
		"join": func():
			# From the Solar System's widest view of the Sun out into the Galaxy and back, the
			# view the same at the instant of each step (main.join_galaxy, join_solar).
			stage.load_preset("solar")
			var sun: Body = state.body_named("Sun")
			stage.set_follow(sun)
			var orion := SkyModel.radec_to_scene(84.0534, -1.2019).to_v3()
			stage._look_from(-orion)
			stage.jump_cam_radius(OrreryCamera.MAX_REQUEST_RADIUS)
			stage.update_orbit_cam()
			var bet := SkyModel.radec_to_scene(88.79294, 7.40706).to_v3()
			var px0v: Vector3 = (stage.cam_basis as Basis).inverse() * bet
			stage._wheel(120.0)
			var g: GalaxyScene = stage.galaxy
			g.wait_tracers()
			var w := GalaxyScene.solar_to_galaxy(bet, g.sun_basis())
			var px1v: Vector3 = (stage.cam_basis as Basis).inverse() * w
			if not g.active or not g.follow_sun or absf(stage.cam.radius / GalaxyScene.JOIN_KPC - 1.0) > 1e-9:
				failures.append("join: zooming out of the Solar System did not reach the Galaxy at the Sun")
			elif px0v.angle_to(px1v) > 1e-5:
				failures.append("join: Betelgeuse moved %s° on screen going out" % rad_to_deg(px0v.angle_to(px1v)))
			for i in 4:
				stage.animate(1.0 / 60.0)
				await _drawn_frame()
			# The Sun's axes have turned with the Galaxy while its clock ran.
			w = GalaxyScene.solar_to_galaxy(bet, g.sun_basis())
			var cam_in: Basis = stage.cam_basis
			stage._wheel(-120.0)
			if g.active or state.preset_key != "solar" or absf(stage.cam.radius - OrreryCamera.MAX_REQUEST_RADIUS) > 1e-6:
				failures.append("join: zooming in at the Sun did not return to the Solar System")
			elif (cam_in.inverse() * w).angle_to((stage.cam_basis as Basis).inverse() * bet) > 1e-5:
				failures.append("join: Betelgeuse moved %s° on screen coming back" % rad_to_deg((cam_in.inverse() * w).angle_to((stage.cam_basis as Basis).inverse() * bet)))
			for i in 4:
				stage.animate(1.0 / 60.0)
				await _drawn_frame()
			# Never over someone's work: after an edit the widest view stays the widest view.
			sun = state.body_named("Sun")
			stage.set_follow(sun)
			stage.edit_body(sun, {"mass": float(sun.mass) * 1.01})
			stage.jump_cam_radius(OrreryCamera.MAX_REQUEST_RADIUS)
			stage._wheel(120.0)
			if g.active or state.preset_key != "solar": failures.append("join: an edited Solar System was replaced by the Galaxy")
			stage.load_preset("solar"),
		"expedition": func():
			# On foot, through every outfit at the locker, seated in both views, by train to Launch and on
			# to a pad, and out with another area still being built on its worker.
			stage._start("expedition", true)
			var ex: Expedition = stage.expedition
			for i in 900:
				if ex.active and ex.campus != null: break
				await stage.get_tree().process_frame
			if ex.campus == null: failures.append("expedition: the terrace never opened")
			for i in 20: stage.animate(1.0 / 60.0)
			for outfit in ["base", "pressure"]:
				ex._choose("parts.outfit", outfit); ex._choose("parts.helmet", "on")
				for i in 4: stage.animate(1.0 / 60.0)
				await _drawn_frame()
			var held := ex.capture()
			held.seat = Expedition.SEAT
			ex.restore(held)
			for i in 60: stage.animate(1.0 / 60.0)
			await _drawn_frame()
			held.merge({"place": Expedition.TRAIN, "seat": Expedition.WINDOW, "at": [Crescent.DOCK.x, Crescent.DOCK.z], "ride": {"from": Expedition.PLACE, "to": Expedition.LAUNCH, "bound": Expedition.LAUNCH, "clock": 60.0}}, true)
			ex.restore(held)
			for i in 60: stage.animate(1.0 / 60.0)
			await _drawn_frame()
			ex._skip()
			for id in ["pad-a", "pad-b"]:
				ex.campus.need(id)
				ex._by_van(id)
				stage.animate(1.0 / 60.0)
				await _drawn_frame()
			if ex.place != "pad-b" or not ["launch", "pad-a", "pad-b"].all(ex.campus.has): failures.append("expedition: Launch and its pads were not there")
			# In every round the mode closes on the same thing being built: what a pad keeps for the flights counts.
			while not ex.campus._due.is_empty() or ex.campus._raising != null: ex.campus.attend(true)
			ex.campus.raise("research", Expedition._make("research"))
			for i in 600:
				if ex.campus._raising != null: break
				ex.campus.attend()
				await stage.get_tree().process_frame
			if ex.campus._raising == null: failures.append("expedition: nothing was being built as it closed")
			stage.set_app_mode("sandbox")
			for i in 5: stage.animate(1.0 / 60.0),
		"start_screen": func():
			stage.quit_to_start(); await stage.get_tree().process_frame
			stage._start("sandbox"); stage.load_preset("solar"); stage.set_process(false),
	}
	for key in only:
		if not feats.has(key):
			printerr("SOAK FAILED: unknown feature ", key)
			stage.get_tree().quit(1)
			return
	# check.py runs one feature per process and compares this list with its own.
	print("SOAK FEATURES ", ",".join(feats.keys()))
	stage.load_preset("solar")
	for i in 5: await stage.get_tree().process_frame
	for key in feats:
		if not only.is_empty() and not only.has(key): continue
		var counts := []
		var baseline := []
		for r in rounds:
			var frames_start := _frame_counts()
			# Dynamic readouts shape new font-cache entries if the scenario keeps advancing.
			stage.hud_acc = 0.0
			if key != "start_screen": stage.load_preset("solar")
			# Quick-spawn palettes and placement use the global RNG, outside preset seeding.
			seed(int(_cmd.seed))
			await feats[key].call()
			for i in 3: await stage.get_tree().process_frame
			await stage.get_tree().create_timer(3.0).timeout
			for i in 2: await stage.get_tree().process_frame
			var marked := false
			for i in 600:
				marked = _mark_input()
				if marked: break
				await stage.get_tree().process_frame
			if not marked:
				printerr("SOAK FAILED: OS input arrived in every frame for 600 frames")
				stage.get_tree().quit(1)
				return
			if not _drew_since(frames_start, "SOAK"): return
			_fill_glyph_caches()
			var current := [int(Performance.get_monitor(Performance.OBJECT_COUNT)),
				int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
				int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
				int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))]
			counts.append("%d/%d/%d/%d" % current)
			if r == 0:
				baseline = current
			else:
				for metric in 4:
					if current[metric] > baseline[metric]:
						failures.append("%s round %d metric %s grew %d->%d" % [key, r,
							["objects", "resources", "nodes", "orphans"][metric], baseline[metric], current[metric]])
		print("SOAK %-14s %s" % [key, "  ".join(counts)])
	print("SOAK FAILURES ", failures)
	print("SOAK DONE")
	stage.get_tree().quit(1 if not failures.is_empty() else 0)

func _frame_counts() -> Array[int]:
	return [Engine.get_process_frames(), Engine.get_frames_drawn()]

# macOS stops drawing a fully covered window but the main loop runs on, so a covered
# run would otherwise pass without touching the GPU. A ratio, as a slow machine draws
# every frame it processes. Quits with a failure when the window did not draw.
func _drew_since(start: Array[int], check: String) -> bool:
	var counts := _frame_counts()
	var processed: int = counts[0] - start[0]
	var drawn: int = counts[1] - start[1]
	if DisplayServer.get_name() == "headless" or drawn * 2 >= processed:
		return true
	printerr("%s FAILED: drew %d of %d frames; is the window covered?" % [check, drawn, processed])
	stage.get_tree().quit(1)
	return false

# The check window still receives the desktop pointer, and keys while it has focus.
# Hovering the GUI creates state (hover LabelSettings, a 2D space state, timers), so
# measurements ignore input.
func _isolate_input() -> void:
	stage.get_viewport().set_disable_input(true)
	# window_input still fires with input disabled.
	stage.get_window().window_input.connect(_on_window_input)

var _input_frame := -1
var _marker_id := 0

func _on_window_input(e: InputEvent) -> void:
	if e.get_instance_id() != _marker_id: _input_frame = Engine.get_process_frames()

# Debug builds keep every event parsed in the latest frame that had input (Input's
# same-frame reuse guard) until a later frame parses one, so the last OS burst stays
# alive. OS events are parsed before scripts run, so in a frame without any, one
# off-window motion leaves the guard holding just it. Callers await between tries
# themselves: an awaiting helper holds an extra GDScriptFunctionState when it waits.
func _mark_input() -> bool:
	if _input_frame == Engine.get_process_frames():
		return false
	var e := InputEventMouseMotion.new()
	e.position = Vector2(-1, -1)
	e.global_position = e.position
	_marker_id = e.get_instance_id()
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	return true

# HUD faces use quarter-pixel positioning, so the TextServer caches each glyph once
# per phase it is drawn at, and a full cache page adds an Image and an ImageTexture.
# Body ids are session-unique, so "#<id> NAME" headings land on new phases every
# round. Rasterizing every phase at each size already in use makes the cache's
# bounded fill a warm-up; new sizes, faces and glyphs outside this set still count.
const _GLYPH_WARMUP_EXTRA := "☉⊕−–—…→←"

func _fill_glyph_caches() -> void:
	var ts := TextServerManager.get_primary_interface()
	var chars := ""
	for c in range(0x20, 0x7f): chars += char(c)
	for c in range(0xa1, 0x100): chars += char(c)
	chars += _GLYPH_WARMUP_EXTRA
	# Shaping gives the glyphs actually drawn: tabular-figure alternates, fallbacks.
	var glyphs := {}
	for f: Font in HudTheme._fonts.values():
		# A font also keeps the last 128 strings it measured or drew, each an object, of one line and of several. The
		# Expedition's screens draw new ones by the clock.
		for i in 128:
			f.get_string_size("line %d" % i)
			f.get_multiline_string_size("line %d" % i)
		var line := TextLine.new()
		line.add_string(chars, f, 16)
		for g in ts.shaped_text_get_glyphs(line.get_rid()):
			if not glyphs.has(g.font_rid): glyphs[g.font_rid] = {}
			glyphs[g.font_rid][int(g.index)] = true
	for rid in glyphs:
		for info in ts.font_get_size_cache_info(rid):
			for index in glyphs[rid]:
				for phase in 4:
					var g: int = index | (phase << 27)
					ts.font_render_glyph(rid, info.size_px, g)
					# Uploads the page, which a draw would otherwise do later.
					ts.font_get_glyph_texture_rid(rid, info.size_px, g)

# Exercise renderer/view teardown; --verbose must report no shutdown leaks.
# No _drew_since: this ends in about 3 s, and a covered window was still drawing until then.
func _shutdown_check() -> void:
	stage.load_preset("solar")
	for i in 5: await stage.get_tree().process_frame
	for v in [0.9, 0.75, 0.6, 0.5, 0.65, 0.8, 1.0]:
		stage._on_slider("renderScale", v)
		await stage.get_tree().process_frame
	for e in Lessons.LESSON_ORDER:
		var steps: Array = Lessons.find_lesson(e.key).lesson.steps
		var si := steps.find_custom(func(s): return str(s).contains("cutaway"))
		if si >= 0:
			lessons.open_lesson(e.key, si)
			print("SHUTDOWNCHECK cutaway lesson ", e.key, " step ", si)
			break
	for i in 10: await stage.get_tree().process_frame
	stage.open_model_world()
	for i in 10: await stage.get_tree().process_frame
	await stage.launch_craft("saturnv")
	if not flight.active or flight.craft == null:
		printerr("SHUTDOWNCHECK FAILED: flight did not start")
		stage.get_tree().quit(1)
		return
	for i in 60: await stage.get_tree().process_frame
	print("SHUTDOWNCHECK DONE")
	stage.get_tree().quit()
