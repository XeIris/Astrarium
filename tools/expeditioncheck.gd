extends Node

# The Expedition from the title to the shuttle and back. She walks the real route on the
# real controls, dresses at the locker, boards, and a save puts her back as she was. It
# also holds the mode to itself: nothing of it is left once it closes. State and
# distances, so headless; `shots=/abs/dir` in a window writes a frame of each stop.
#   Godot --headless --path . res://tools/expeditioncheck.tscn -- settings=default title=0

const Catch = preload("res://tools/coursecheck.gd").Catch
const DT := 1.0/60.0
const DOOR_WAY := Vector3(0.0, 0.0, 9.9)
var catcher := Catch.new()
var main: Node
var ex: Expedition
var checks := 0
var failures := 0
var dir := ""
var shots := ""
var worst_boot := 0.0
var worst_boot_at := Vector3.ZERO
var worst_wall := 0.0
var worst_wall_at := ""
var narrowest := INF

func check(label: String, ok: bool, detail := "") -> void:
	checks += 1
	if not ok: failures += 1
	print("%s %s%s" % ["ok" if ok else "FAIL", label, "" if ok or detail == "" else " — " + detail])

func _ready() -> void:
	OS.add_logger(catcher)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="): shots = a.trim_prefix("shots=")
	dir = OS.get_temp_dir().path_join("astrarium-expeditioncheck-%d" % OS.get_process_id())
	_wipe(dir)
	SaveStore.dir = dir
	PlanetMaps.synchronous = true
	main = load("res://main.tscn").instantiate()
	add_child(main)
	main.set_process(false)
	for i in 3: await get_tree().process_frame
	SaveStore.dir = dir
	ex = main.expedition
	nothing("before the title shows it")
	await title()
	await walk()
	await locker()
	await table()
	await board()
	await save_and_load()
	refused()
	walls()
	await closing()
	for i in 3: await get_tree().process_frame
	for error in catcher.take(): check("engine: " + str(error), false)
	_wipe(dir)
	print("EXPEDITIONCHECK DONE checks=%d failures=%d" % [checks, failures])
	get_tree().quit(1 if failures else 0)

func _wipe(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path): return
	for sub in DirAccess.get_directories_at(path): _wipe(path.path_join(sub))
	for f in DirAccess.get_files_at(path): DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)

func frames(n: int) -> void:
	for i in n:
		main.animate(DT)
		measure()
		if shots != "": await get_tree().process_frame

func seconds(s: float) -> void:
	await frames(roundi(s/DT))

func shot(name_: String) -> void:
	if shots == "": return
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots.path_join(name_+".png"))

# Her weight-bearing boots on the floor, and her body out of the walls, every frame.
func measure() -> void:
	if ex.campus == null or ex.at in [Expedition.At.SEAT, Expedition.At.WINDOW, Expedition.At.DRIVE, Expedition.At.REST]: return
	for foot in ex.motion.feet:
		if not foot.planted: continue
		var sole: Vector3 = foot.anchor.origin
		var off := absf(sole.y-ex.ground.height(sole.x, sole.z))
		if off > worst_boot:
			worst_boot = off
			worst_boot_at = sole
	var p := ex.motion.pos
	var into := ex.ground.limit(p, p).distance_to(p)
	if into > worst_wall:
		worst_wall = into
		worst_wall_at = "%s %s" % [ex.place, p]
	for gate in ex.ground.gates:
		var d := p-gate.at
		if absf(d.x if gate.turned else d.z) < .16 and absf(d.z if gate.turned else d.x) < gate.half: narrowest = minf(narrowest, gate.open)

func press(action: String, down: bool) -> void:
	main.keys[int(main.controls.bindings[action][0])] = down

func tap(action: String) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = int(main.controls.bindings[action][0])
	e.pressed = true
	main._unhandled_input(e)

# Hold forward and steer with the camera, as a player would, to within `near` of `to`.
func go(to: Vector3, run := false, near := .35) -> bool:
	press("foot_forward", true)
	press("foot_run", run)
	var ok := false
	for i in 60*14:
		var gap := Vector2(to.x-ex.motion.pos.x, to.z-ex.motion.pos.z)
		if gap.length() < near:
			ok = true
			break
		ex.yaw = atan2(gap.x, gap.y)
		ex._idle = 0.0
		await frames(1)
	press("foot_forward", false)
	press("foot_run", false)
	return ok

func nothing(when: String) -> void:
	check("nothing of the terrace exists " + when, ex.campus == null and not ex.drives_frame()
		and main.pipe.model_root.get_node_or_null("Campus") == null)

func title() -> void:
	main.title_reel.begin("terrace")
	for i in 600:
		main.animate(DT)
		await get_tree().process_frame
		if ex.on_title() and main.title_reel._staged: break
	check("she stands on the title", ex.on_title() and ex.she != null and ex.at == Expedition.At.TITLE)
	await seconds(1.5)
	var cam: Camera3D = main.pipe.model_cam
	var eyes := ex.motion.pos+Vector3.UP*Explorer.EYES
	var at := cam.unproject_position(eyes)/Vector2(main.pipe.model_vp.size)
	check("she fills the middle of the frame, turned three quarters", at.x > .36 and at.x < .50 and at.y > .10 and at.y < .30
		and absf(cam.basis.z.dot(Basis(Vector3.UP, ex.motion.yaw).z) - .82) < .10, "at %s of the frame" % at)
	var face := (ex.she.model.transform * ex.she.facing).basis.z
	# Her eyes make up what her head leaves, and they turn about twenty degrees.
	var off: float = face.angle_to(cam.position - eyes)
	check("and looks at whoever is looking", off < .30 and ex.she.rig.regard.length() > .02 and ex.she.rig.regard.length() < .8,
		"head %.0f deg off, eyes %s" % [rad_to_deg(off), ex.she.rig.regard])
	var palm: Vector3 = ex.motion.palm[1]
	check("her helmet is in her hand", ex.motion.carry != null and ex.helmet.visible
		and ex.helmet.transform.origin.distance_to(ex.motion.carry.at.origin) < .001 and palm.distance_to(ex.helmet.transform * Explorer.Motion.Carry.MIDDLE) < .24)
	await shot("1-title")
	main.hud.show_title_menu("expedition")
	check("no Resume before a first save", main.hud._find_sel("[data-start=expedition:resume]") == null
		and main.hud._find_sel("[data-start=expedition:new]") != null)
	var campus := ex.campus
	main.hud.title_chosen("expedition:new")
	await frames(3)
	check("a new expedition goes on from the title's terrace", ex.active and ex.campus == campus and ex.at == Expedition.At.SWING and not main.at_start)
	var last := cam.position
	var shell := ex.helmet.position
	var leap := 0.0
	var jump := 0.0
	for i in 200:
		await frames(1)
		jump = maxf(jump, cam.position.distance_to(last))
		last = cam.position
		leap = maxf(leap, ex.helmet.position.distance_to(shell))
		shell = ex.helmet.position
		if i == 85: await shot("2-swing")
	check("the camera comes round without a jump and stops behind her", ex.at == Expedition.At.FOOT and jump < .16
		and -cam.basis.z.dot(Basis(Vector3.UP, ex.motion.yaw).z) > .85, "largest step %.3f m" % jump)
	check("she has put her helmet on its case", ex.motion.carry == null and leap < .03
		and ex.helmet.transform.is_equal_approx(Expedition._on_case()), "largest step %.3f m" % leap)

func walk() -> void:
	var start := ex.motion.pos
	press("foot_back", true)
	await seconds(.8)
	press("foot_back", false)
	check("S walks her toward the camera", ex.motion.pos.distance_to(start) > .3)
	await seconds(1.0)
	check("and she stops when it is let go", ex.motion.settled and ex.motion.speed < .01)
	check("she runs round the case to the steps", await go(Vector3(2.2, 0.0, -1.2), true) and await go(Vector3(0.0, 0.0, 4.6), true))
	await shot("3-steps")
	check("climbs them and goes in at the door", await go(DOOR_WAY))
	check("onto the planning room's floor", absf(ex.motion.pos.y-Terrace.FLOOR) < .012, "%.3f m" % ex.motion.pos.y)
	await shot("4-inside")

func locker() -> void:
	check("she reaches the locker", await go(Vector3(-4.6, 0.0, 11.3)))
	await seconds(.6)
	check("and is offered it", ex.near().get("id") == "locker" and ex.panel.prompt.visible)
	tap("foot_use")
	await seconds(3.5)
	check("she stands at it", ex.at == Expedition.At.LOCKER and not ex.stranded and ex.panel.locker.visible)
	for pick: Array in [["parts.outfit", "base"], ["palette.hair", "rosewood"], ["palette.iris", "sea"], ["palette.trim", "glacier"]]:
		(ex.panel.rows[pick[0]][pick[1]] as BaseButton).pressed.emit()
	check("what is chosen is worn", ex.look.parts.outfit == "base" and ex.look.palette == {"hair": "rosewood", "iris": "sea", "trim": "glacier"}
		and ex.she.clothes.get_node("Base").visible and not ex.she.clothes.get_node("Flight").visible
		and ex.she.materials.Hair.get_shader_parameter("dye") == Appearance.PALETTE.hair.rosewood[2])
	await seconds(1.2)
	await shot("5-locker")
	check("a helmet is offered only with the suit it fits", not ex.panel.helmet_b.visible)
	ex.panel.rows["parts.outfit"].pressure.pressed.emit()
	check("the pressure suit goes on without it", ex.she.clothes.get_node("Pressure").visible and not ex.she.clothes.get_node("Base").visible
		and ex.panel.helmet_b.visible and not ex.she.sealed() and not ex.she.wardrobe.shells().any(func(n): return n.visible))
	ex.panel.helmet_b.pressed.emit()
	await seconds(1.0)
	check("then the helmet", ex.look.parts.helmet == "on" and ex.she.sealed()
		and (ex.she.wardrobe.shells()+ex.she.wardrobe.panes()).all(func(n): return n.is_visible_in_tree()))
	await shot("5-suited")
	ex.panel.done.emit()
	await seconds(1.2)
	check("closing it gives her back", ex.at == Expedition.At.FOOT and not ex.panel.locker.visible)

func table() -> void:
	check("she reaches the table", await go(Vector3(-.4, 0.0, 11.1)))
	await seconds(.5)
	check("and is offered it", ex.near().get("id") == "table", str(ex.near()))
	tap("foot_use")
	await seconds(3.5)
	check("she looks at it", ex.at == Expedition.At.TABLE and not ex.stranded)
	# The planets drawn are the stage's own.
	var places: PackedVector3Array = ex.campus.table.get_shader_parameter("world")
	var earth: Body = main.state.body_named("Earth")
	var sun: Body = main.state.body_named("Sun")
	check("the table shows the stage's planets", ex.campus.table.get_shader_parameter("count") == 8 and earth != null
		and Vector2(places[2].x-(earth.pos.x-sun.pos.x), places[2].y-(earth.pos.z-sun.pos.z)).length() < 1e-5)
	await shot("6-table")
	tap("foot_use")
	await seconds(1.2)

func board() -> void:
	check("she goes back out", await go(Vector3(0.0, 0.0, 9.9)) and await go(Vector3(0.0, 0.0, 4.7)))
	check("and through the gate to the shuttle", await go(Vector3(8.4, 0.0, 1.9), true) and await go(Vector3(13.7, 0.0, 1.9), true))
	await seconds(1.2)
	check("where she is offered it", ex.near().get("id") == "shuttle", str(ex.near()))
	await shot("7-apron")
	tap("foot_use")
	await seconds(5.0)
	check("she takes the port seat", ex.at == Expedition.At.SEAT and not ex.stranded and ex.fading == 0.0)
	seated()
	check("and sees past her own helmet", ex.own_eyes and ex.she.wardrobe.panes().all(func(n): return n.layers == 0)
		and ex.she.wardrobe.shells().all(func(n): return n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY))
	await shot("8-seat")
	tap("foot_view")
	await frames(3)
	check("the other view shows her whole", not ex.own_eyes and ex.she.head.moving[0].cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		and ex.she.wardrobe.panes().all(func(n): return n.layers == 1))
	seated()
	await shot("9-cabin")

func seated() -> void:
	var spec: Array = ex.campus.vehicle.interior.eye
	var eye := ex.she.eyes().origin
	check("her eyes at the cabin's eye point", eye.distance_to(Vector3(spec[0], spec[1], spec[2])) < .05, str(eye))
	check("in the flight deck", ex.she.get_parent() == ex.campus.cabin() and is_instance_valid(ex.interior.group))

func same(a: Dictionary, b: Dictionary) -> String:
	for key in a:
		if key == "clock":
			if absf(a.clock-b.clock) > .8: return "clock %s, %s" % [a.clock, b.clock]
		elif key == "at":
			if Vector2(a.at[0]-b.at[0], a.at[1]-b.at[1]).length() > 1e-9: return "at %s, %s" % [a.at, b.at]
		elif a[key] != b.get(key): return "%s %s, %s" % [key, a[key], b.get(key)]
	return ""

func save_and_load() -> void:
	for sits in [true, false]:
		if not sits:
			tap("foot_use")
			await seconds(3.0)
			check("she steps out where she boarded", ex.at == Expedition.At.FOOT and ex.motion.pos.distance_to(Expedition.SPOTS[2].at) < .3
				and ex.she.get_parent() == ex.campus)
			check("and walks to the rail", await go(Vector3(7.9, 0.0, 1.9)) and await go(Vector3(7.9, 0.0, -5.2)))
			await seconds(1.5)
		var held := ex.capture()
		var where := "seated" if sits else "standing"
		main.open_save_browser(SaveGame.kind_now(main), "save")
		check("the save card opens for an expedition, %s" % where, main.saves_open() and SaveGame.kind_now(main) == "expedition")
		main.save_game("expedition", 0 if sits else 1, "Dawn, "+where)
		check("and takes it", not main.saves_open() and SaveStore.list("expedition")[0 if sits else 1].status == "ok")
		main.quit_to_start()
		main.title_reel.stop()
		main.reset_stage()
		nothing("after quitting, "+where)
		main.hud.show_title_menu("expedition")
		check("the title offers Resume", main.hud._find_sel("[data-start=expedition:resume]") != null)
		if sits: main.load_game("expedition", 0)
		else: main.hud.title_chosen("expedition:resume")
		for i in 400:
			main.animate(DT)
			await get_tree().process_frame
			if ex.active and ex.campus != null and ex.fading == 0.0: break
		var why := same(held, ex.capture())
		check("loaded, she is as she was, %s" % where, why == "", why)
		check("wearing what she wore", ex.she.look == held.look and ex.she.clothes.get_node("Pressure").visible and ex.she.sealed())
		if sits: seated()
		await shot("10-loaded-"+where)

func refused() -> void:
	var good := ex.capture()
	check("a good state passes", Expedition.error(good) == "", Expedition.error(good))
	var bad := {
		"a later version": ["version", Expedition.VERSION+1], "another planet": ["body", "Mars"], "an unknown place": ["place", "crater"],
		"a place inside a planter": ["at", [4.0, 6.2]], "a place in the sea": ["at", [0.0, -60.0]], "no position": ["at", "here"],
		"a heading that is no number": ["yaw", NAN], "an unknown seat": ["seat", "shuttle-9:port"], "a negative clock": ["clock", -4.0],
		"no craft": ["craft", []], "a view that is not a switch": ["ownEyes", 1]}
	for what in bad:
		var s := good.duplicate(true)
		s[bad[what][0]] = bad[what][1]
		check("refuses "+what, Expedition.error(s) != "")
	for pick: Array in [["parts", "outfit", "tuxedo"], ["palette", "hair", "neon"], ["shapes", "Smile", 3.0]]:
		var s := good.duplicate(true)
		s.look[pick[0]][pick[1]] = pick[2]
		check("refuses a look with %s %s" % [pick[1], pick[2]], Expedition.error(s) != "")
	var extra := good.duplicate(true)
	extra.rank = 4
	check("refuses a field it does not know", Expedition.error(extra) != "")
	# A refused load leaves the stage as it was.
	var cap := SaveGame.capture(main, "expedition")
	cap.state.expedition.look.parts.outfit = "tuxedo"
	var campus := ex.campus
	SaveStore.write("expedition", 5, "Bad look", "", cap.state)
	main.load_game("expedition", 5)
	check("and the terrace stays up", ex.campus == campus and ex.active and same(good, ex.capture()) == "")
	if main.saves_open(): main.saves_ui.close()

# Run at everything from many places for a while each: she never ends inside a wall.
func walls() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var ground := ex.ground
	var bad := ""
	var runs := 0
	var stopped := 0
	while runs < 60:
		var p := Vector3(rng.randf_range(-9.0, 34.0), 0.0, rng.randf_range(-13.0, 16.8))
		if not ground.standable(p): continue
		runs += 1
		var m := Explorer.Motion.new(0.0, ground)
		m.stand(p, rng.randf()*TAU)
		ground.door = float(runs%2)
		var way := Basis(Vector3.UP, rng.randf()*TAU).z
		for i in 260:
			m.advance(1.0/120.0, way, Explorer.Motion.SPRINT, false, false, false)
			if not ground.standable(m.pos) and bad == "": bad = "%s from %s along %s" % [m.pos, p, way]
		if m.speed < 1.0: stopped += 1
	check("sixty runs into walls, rails and glass never put her through one", bad == "", bad)
	check("and most of them were stopped by something", stopped > 12, "%d of %d" % [stopped, runs])
	check("her boots stayed on the floor all the way", worst_boot < .012, "%.1f mm off at %s" % [1000.0*worst_boot, worst_boot_at])
	check("her body stayed out of the walls", worst_wall < .004, "%.1f mm in at %s" % [1000.0*worst_wall, worst_wall_at])
	check("the doors were open when she went through", narrowest > .7, "%.2f open" % narrowest)
	check("the surface scene never ran", SurfaceStats.total() == 0)

func closing() -> void:
	var pipe: RenderPipeline = main.pipe
	main.quit_to_start()
	main.title_reel.stop()
	main.reset_stage()
	nothing("after the last quit")
	check("the studio has its view back", pipe.model_cam.environment == pipe.env_model and main.model_view.root.visible
		and pipe.postfx.threshold != Expedition.GLOW and pipe.mode == RenderPipeline.Mode.ORRERY)
	var counts := []
	for round_ in 3:
		main._start("expedition", true)
		while ex.building or ex.campus == null: await get_tree().process_frame
		await frames(20)
		main.quit_to_start()
		main.title_reel.stop()
		main.reset_stage()
		for i in 5: await get_tree().process_frame
		counts.append([Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
			Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)])
	check("opening and closing it leaves nothing behind", counts[2] == counts[1], str(counts))
	for mode in ["sandbox", "observatory"]:
		main._start(mode)
		main.animate(DT)
		nothing("in the "+mode)
		main.quit_to_start()
		main.title_reel.stop()
		main.reset_stage()
