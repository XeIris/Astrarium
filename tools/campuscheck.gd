extends "res://tools/expeditioncheck.gd"

# The campus beyond the terrace: the map and its line, the walk to the station, a whole
# ride, one skipped, one saved half way, and the Launch area with its pads. State and
# distances, so headless; `shots=/abs/dir` in a window writes a frame of each stop.
# `part=ride` and `part=places` are halves that need nothing of each other.
#   Godot --headless --path . res://tools/campuscheck.tscn -- settings=default title=0 part=ride

const DOCK := Crescent.DOCK
var part := ""

func _ready() -> void:
	OS.add_logger(catcher)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="): shots = a.trim_prefix("shots=")
		if a.begins_with("part="): part = a.trim_prefix("part=")
	dir = OS.get_temp_dir().path_join("astrarium-campuscheck-%d" % OS.get_process_id())
	_wipe(dir)
	SaveStore.dir = dir
	main = load("res://main.tscn").instantiate()
	add_child(main)
	main.set_process(false)
	for i in 3: await get_tree().process_frame
	SaveStore.dir = dir
	ex = main.expedition
	if part != "places":
		mapped()
		the_line()
		same_car()
		await begin()
		await to_the_train()
		await ride()
		await back_again()
	if part != "ride":
		await begin()
		await skipped()
		await forecourt()
		await pads()
		await look_away()
		turned_down()
		everywhere()
		made_of()
		await nothing_left()
	check("her boots stayed on the floor", worst_boot < .012, "%.1f mm off at %s" % [1000.0*worst_boot, worst_boot_at])
	check("her body stayed out of the walls", worst_wall < .004, "%.1f mm in" % (1000.0*worst_wall))
	check("every door was open when she went through it", narrowest > .7, "%.2f open" % narrowest)
	for i in 3: await get_tree().process_frame
	for error in catcher.take(): check("engine: " + str(error), false)
	_wipe(dir)
	print("CAMPUSCHECK DONE checks=%d failures=%d" % [checks, failures])
	get_tree().quit(1 if failures else 0)

func begin() -> void:
	main._start("expedition", true)
	while ex.building or ex.campus == null: await get_tree().process_frame
	await seconds(2.0)

# Through each point in turn, running.
func along(points: Array) -> bool:
	for p: Vector3 in points:
		var tries := 0
		while not await go(p, true, .5):
			tries += 1
			if tries > 3 or ex.motion.speed < .1: return false
	return true

func fade() -> void:
	for i in 200:
		await frames(1)
		if ex.fading == 0.0 and not ex.after_fade.is_valid(): return

func spot(id: String) -> Dictionary:
	for s: Dictionary in ex.ground.spots: if s.id == id: return s
	return {}

# How far apart two sets of metres put the train.
func apart(a: Transform3D, b: Transform3D) -> float:
	return maxf((a*DOCK).distance_to(b*DOCK), ((a*(DOCK+Vector3(0, 0, 40)))).distance_to(b*(DOCK+Vector3(0, 0, 40))))

func here() -> Transform3D:
	return ex.campus.island.transform.affine_inverse()

func mapped() -> void:
	check("the terrace is where its own metres begin", Crescent.at(Crescent.TERRACE.x, Crescent.TERRACE.y).length() < 1e-3)
	# A bearing of FACES is straight out to sea, -z.
	var out := Crescent.at(Crescent.TERRACE.x+sin(Crescent.FACES), Crescent.TERRACE.y+cos(Crescent.FACES))
	check("and looks out at its bearing", out.distance_to(Vector3(0, 0, -1000)) < .1, str(out))
	var inland := 0
	for p: Vector2 in [Crescent.MAKE, Vector2(Crescent.SUMMIT.x, Crescent.SUMMIT.y), Crescent.TERRACE+Vector2(-.15, .15)]:
		var q := Crescent.at(p.x, p.y)
		inland += int(Geometry2D.is_point_in_polygon(Vector2(q.x, q.z), Crescent.coast(0)))
	for pad: Dictionary in Crescent.PADS.values():
		var q := Crescent.at(pad.at.x, pad.at.y)
		inland += int(Geometry2D.is_point_in_polygon(Vector2(q.x, q.z), Crescent.coast(1)))
	check("everything stands on land", inland == 6, "%d of 6" % inland)

func the_line() -> void:
	var line := Crescent.line()
	check("the line starts and ends at rest at the stations", apart(line.frame(0.0), Transform3D.IDENTITY) < 1e-4
		and apart(line.frame(line.length), Crescent.frame("launch")) < 1e-3 and line.speed(0.0) == 0.0 and line.speed(line.length) == 0.0)
	var worst := {"step": 0.0, "pull": 0.0, "side": 0.0, "lean": 0.0, "clear": INF}
	var dt := .1
	var was := 0.0
	var v0 := 0.0
	for i in range(1, ceili(line.duration/dt)):
		var s := line.reach(i*dt)
		var v := (s-was)/dt
		worst.step = maxf(worst.step, absf(v-.5*(line.speed(s)+line.speed(was))))
		worst.pull = maxf(worst.pull, absf(v-v0)/dt)
		# What her feet feel sideways, once the car has leaned.
		worst.side = maxf(worst.side, absf(line.speed(s)**2*absf(line._bend(s))-9.81*tan(line.pose(s).basis.y.angle_to(Vector3.UP))))
		worst.lean = maxf(worst.lean, rad_to_deg(line.pose(s).basis.y.angle_to(Vector3.UP)))
		for pad: Dictionary in Crescent.PADS.values():
			var q := Crescent.at(pad.at.x, pad.at.y)
			var p := line.place(s)
			worst.clear = minf(worst.clear, Vector2(q.x-p.x, q.z-p.z).length()-1000.0*pad.clear)
		was = s
		v0 = v
	check("a train goes as fast as the line says", worst.step < .2, "%.3f m/s out" % worst.step)
	check("and starts and brakes gently enough to stand", worst.pull < Crescent.Line.PULL*1.06 and Crescent.Line.PULL <= 1.5, "%.2f m/s2" % worst.pull)
	check("bends included", worst.side < .8 and worst.lean < 12.5, "%.2f m/s2, %.1f deg" % [worst.side, worst.lean])
	check("clear of the ground each pad empties before a launch", worst.clear > 150.0, "%.0f m to spare" % worst.clear)
	var there := Crescent.frame("launch")*Vector3(100, 0, 215)
	for id: String in Crescent.PADS:
		var pad: Dictionary = Crescent.PADS[id]
		var q := Crescent.at(pad.at.x, pad.at.y)
		check("the forecourt is clear of %s too" % pad.name, Vector2(q.x-there.x, q.z-there.z).length() > 1000.0*pad.clear+150.0)

# A station, the other station and the car under way must hold the same car, or changing
# places would leave her in a wall.
func same_car() -> void:
	var room := AABB(DOCK+Vector3(-Carriage.WALL-.1, -.2, -Carriage.LONG), Vector3(2.0*Carriage.WALL+.2, 3.0, 2.0*Carriage.LONG))
	var seen := []
	for id: String in ["terrace", "launch", "train"]:
		var rows := []
		for box: AABB in Expedition._make(id).solids:
			if room.grow(-.2).intersects(box): rows.append("%s %s" % [box.position.snappedf(.001), box.size.snappedf(.001)])
		rows.sort()
		seen.append(rows)
	check("the car is the same in every place it is part of", seen[0] == seen[1] and seen[0] == seen[2] and seen[0].size() > 20, "%d, %d, %d blocks" % [seen[0].size(), seen[1].size(), seen[2].size()])

func to_the_train() -> void:
	check("only the Academic area is built at first", ex.campus.areas.keys() == ["terrace"], str(ex.campus.areas.keys()))
	check("she goes in, and out at the back", await along([Vector3(2.2, 0, -1.2), Vector3(0, 0, 4.6), DOOR_WAY, Vector3(-2.7, 0, 11.6), Vector3(-2.7, 0, 13.9), Vector3(0, 0, 15.0), Vector3(0, 0, 19.0)]), str(ex.motion.pos))
	await shot("1-green")
	check("onto the level of the green", absf(ex.motion.pos.y-Terrace.FLOOR) < .012)
	check("across it to the station", await along([Vector3(3, 0, 39), Vector3(50, 0, 97), Vector3(100, 0, 159), Vector3(134, 0, 201), Vector3(139, 0, 212), Vector3(144, 0, 212)]), str(ex.motion.pos))
	await shot("2-station")
	check("nothing is offered on the platform", ex.offer().is_empty(), str(ex.offer()))
	check("through the platform's doors into the car", await along([Vector3(149.5, 0, 205.5), Vector3(154, 0, 205.5), Vector3(154, 0, 207.6)]), str(ex.motion.pos))
	await seconds(.5)
	check("where she can ask to go", ex.in_car() and "Launch" in ex.offer().get("say", ""), str(ex.offer()))
	await shot("3-car")

# The car's sides, whatever way the camera is turned.
func camera_inside() -> String:
	var cam: Camera3D = main.pipe.model_cam
	for turn in 12:
		for tilt: float in [-.1, .4, 1.1]:
			ex.yaw = turn*TAU/12.0
			ex.pitch = tilt
			ex._idle = 0.0
			await frames(1)
			var p := cam.position-DOCK
			if absf(p.x) > Carriage.WALL or absf(p.z) > Carriage.LONG or p.y < .05 or p.y > 2.4: return "%s at yaw %.2f pitch %.2f" % [p, ex.yaw, ex.pitch]
	return ""

func ride() -> void:
	var cam: Camera3D = main.pipe.model_cam
	var line := Crescent.line()
	await seconds(1.5)
	await go(Vector3(154, 0, 205.5), false, .2)
	ex.yaw = -PI*.5
	await seconds(1.5)
	check("a door stands open for her", Expedition._car_doors(ex.ground).any(func(g): return g.open == 1.0))
	var stood := ex.motion.pos
	var view := cam.position
	tap("foot_use")
	await frames(1)
	check("E starts the train", ex.trip != null and ex.place == Expedition.TRAIN)
	check("without moving her or the view", ex.motion.pos.distance_to(stood) < .002 and cam.position.distance_to(view) < .02,
		"%.4f m, %.4f m" % [ex.motion.pos.distance_to(stood), cam.position.distance_to(view)])
	# Run at the doors: they must be shut before it moves.
	var worst := {"leap": 0.0, "eye": 0.0, "hers": 0.0, "ajar": 0.0}
	var was := here()
	var clock := ex.trip.clock
	view = cam.position
	stood = ex.motion.pos
	var moved := false
	press("foot_forward", true)
	ex.yaw = -PI*.5
	var tried := false
	var i := 0
	while ex.trip != null:
		i += 1
		if i == 60*8: press("foot_forward", false)
		var now: float = ex.trip.clock
		if not tried and now > 40.0:
			tried = true
			await aboard()
			if ex.trip == null: break
			was = here()
			now = ex.trip.clock
			clock = now
			view = cam.position
			stood = ex.motion.pos
		main.animate(DT)
		measure()
		if shots != "": await get_tree().process_frame
		if ex.trip == null: break
		var s := ex.trip.along()
		var v := maxf(line.speed(s), line.speed(line.reach(clock-Expedition.Trip.SHUT)))
		worst.leap = maxf(worst.leap, (here()*DOCK).distance_to(was*DOCK)-v*DT)
		if i > 60*9: worst.eye = maxf(worst.eye, cam.position.distance_to(view))
		if v > 0.0:
			moved = true
			for gate in Expedition._car_doors(ex.ground): worst.ajar = maxf(worst.ajar, gate.open)
		was = here()
		clock = ex.trip.clock
		view = cam.position
		stood = ex.motion.pos
	press("foot_forward", false)
	check("it moves off only with its doors shut", moved and worst.ajar == 0.0, "%.2f open" % worst.ajar)
	check("the world goes by without a leap", worst.leap < .02, "%.3f m" % worst.leap)
	check("and the view in the car is steady", worst.eye < .05, "%.3f m" % worst.eye)
	check("it arrives where Launch is", ex.place == "launch" and apart(was, here()) < .02 and apart(here(), Crescent.frame("launch")) < 1e-3, "%.4f m" % apart(was, here()))
	check("and she has not been moved", ex.motion.pos.distance_to(stood) < .002)
	check("with everything there built behind the ride", ex.campus.areas.keys() == ["terrace", "launch", "pad-a", "pad-b", "pad-c"], str(ex.campus.areas.keys()))
	await seconds(1.0)
	check("she walks off at the other end", await along([Vector3(154, 0, 205.5), Vector3(149.5, 0, 205.5), Vector3(144, 0, 212), Vector3(130, 0, 212)]), str(ex.motion.pos))
	await shot("8-launch")

func aboard() -> void:
	check("shut in, she stays in the car", ex.in_car(), str(ex.motion.pos))
	press("foot_forward", false)
	await seconds(.5)
	check("the board names the way, the time and the speed", "Launch" in ex.trip.board() and "km/h" in ex.trip.board() and ex.campus.train.boards[0].text == ex.trip.board(), ex.trip.board())
	var out := await camera_inside()
	check("the view stays inside with her", out == "", out)
	await shot("4-standing")
	tap("foot_use")
	await fade()
	check("she sits by the window", ex.at == Expedition.At.WINDOW and ex.seat is Expedition.Passenger)
	var eye: Vector3 = ex.she.eyes().origin-DOCK
	check("in a seat, eyes at sitting height, facing the way it goes", absf(eye.x-Carriage.SEAT.x) < .12 and eye.y > 1.02 and eye.y < 1.32
		and ex.she.eyes().basis.z.dot(Vector3.BACK) > .8, "%s, %s" % [eye, ex.she.eyes().basis.z])
	out = await camera_inside()
	check("and the view stays in with her there", out == "", out)
	await shot("5-seat")
	await kept_and_loaded("seated on the train")
	tap("foot_view")
	await frames(3)
	check("V looks from outside", ex.outside and main.pipe.model_cam.position.distance_to(DOCK) > 12.0)
	await shot("6-outside")
	var low := INF
	for k in 24:
		ex.yaw = k*TAU/24.0
		ex.pitch = -.02
		ex.far = 90.0
		await frames(1)
		var home: Vector3 = here()*main.pipe.model_cam.position
		low = minf(low, home.y-Crescent.WATER)
	check("and never from under the sea", low > 1.0, "%.2f m over it" % low)
	tap("foot_use")
	await frames(2)
	check("E comes back inside", not ex.outside and ex.at == Expedition.At.WINDOW)
	tap("foot_use")
	await fade()
	check("and again to stand up, clear of the seats", ex.at == Expedition.At.FOOT and ex.ground.standable(ex.motion.pos), str(ex.motion.pos))
	await kept_and_loaded("standing on the train")

func alike(a: Dictionary, b: Dictionary) -> String:
	var c := a.duplicate(true)
	var d := b.duplicate(true)
	for s: Dictionary in [c, d]: s.erase("ride")
	if a.ride.is_empty() != b.ride.is_empty() or a.ride.get("to") != b.ride.get("to"): return "ride %s, %s" % [a.ride, b.ride]
	if absf(a.ride.get("clock", 0.0)-b.ride.get("clock", 0.0)) > .8: return "ride %s, %s" % [a.ride, b.ride]
	return same(c, d)

func kept_and_loaded(where: String) -> void:
	await seconds(.6)
	var held := ex.capture()
	var frame := here()
	check("a save of her %s is sound" % where, Expedition.error(held) == "", Expedition.error(held))
	main.save_game("expedition", 2, where)
	main.quit_to_start()
	main.title_reel.stop()
	main.reset_stage()
	nothing("after quitting, "+where)
	main.load_game("expedition", 2)
	for i in 400:
		main.animate(DT)
		await get_tree().process_frame
		if ex.active and ex.campus != null and ex.fading == 0.0: break
	var why := alike(held, ex.capture())
	check("loaded, she is as she was, %s" % where, why == "", why)
	check("in the same part of the island", (here()*DOCK).distance_to(frame*DOCK) < 100.0 and ex.campus.place == ("" if ex.place == "train" else ex.place), "%.0f m" % (here()*DOCK).distance_to(frame*DOCK))

# Launch to Academic with T, once docked and once under way: the same as riding.
func back_again() -> void:
	check("she boards again", await along([Vector3(144, 0, 212), Vector3(149.5, 0, 205.5), Vector3(154, 0, 205.5), Vector3(154, 0, 207.6)]), str(ex.motion.pos))
	await seconds(.5)
	check("for Academic this time", "Academic" in ex.offer().get("say", ""), str(ex.offer()))
	tap("foot_use")
	await seconds(9.0)
	check("it goes back the way it came", ex.trip.to == "terrace" and ex.trip.along() < Crescent.line().length-5.0 and (here()*DOCK).distance_to(Crescent.frame("launch")*DOCK) < 120.0)
	tap("foot_use")
	await fade()
	check("facing the other way, she sits facing that way", ex.she.eyes().basis.z.dot(Vector3.FORWARD) > .8)
	tap("foot_wait")
	await fade()
	check("T skips the rest", ex.trip == null and ex.place == "terrace" and ex.at == Expedition.At.FOOT and apart(here(), Transform3D.IDENTITY) == 0.0)
	check("and leaves her standing in the car", ex.in_car() and ex.ground.standable(ex.motion.pos) and "Launch" in ex.offer().get("say", ""), str(ex.motion.pos))
	check("free to go", await along([Vector3(154, 0, 205.5), Vector3(149.5, 0, 205.5), Vector3(144, 0, 212)]), str(ex.motion.pos))

func skipped() -> void:
	ex.motion.stand(DOCK+Vector3(0, 0, -4), PI)
	await seconds(.5)
	check("a docked train offers the way straight there", ex.offer().get("more", [["", ""]])[0][0] == "foot_wait", str(ex.offer()))
	tap("foot_wait")
	await fade()
	check("T goes there at once", ex.place == "launch" and ex.trip == null and ex.motion.pos.distance_to(DOCK+Vector3(0, 0, -4)) < .01, ex.place)
	check("and it is there", ex.campus.areas.has("launch") and ex.campus.areas.launch.visible and ex.campus.areas.launch.transform == Transform3D.IDENTITY)

func forecourt() -> void:
	var park: LaunchPark = ex.ground
	check("she walks out to the forecourt", await along([Vector3(154, 0, 205.5), Vector3(149.5, 0, 205.5), Vector3(144, 0, 212), Vector3(131, 0, 212), Vector3(130, 0, 176)]), str(ex.motion.pos))
	check("and in at the suit-up building", await along([park.suits.at(-3, 0, -3), park.suits.at(-3, 0, 2.5), park.suits.at(1.4, 0, 5), park.suits.at(1.4, 0, 14.6)]), str(ex.motion.pos))
	check("lit as a room is", park.indoors(ex.motion.pos) > .95)
	await seconds(.6)
	check("where she is offered the suit", ex.near().get("id") == "suit", str(ex.offer()))
	tap("foot_use")
	await seconds(3.0)
	await fade()
	check("she has it on, helmet and all", ex.look.parts.outfit == "pressure" and ex.she.sealed() and Expedition.error(ex.capture()) == "")
	await shot("9-suited")
	tap("foot_use")
	await seconds(3.0)
	await fade()
	check("and off again", ex.look.parts.outfit == "flight" and not ex.she.sealed())
	check("next door to launch control", await along([park.suits.at(1.4, 0, 5), park.suits.at(-3, 0, 2.5), park.suits.at(-3, 0, -3.5), park.control.at(8, 0, -3.5), park.control.at(8, 0, 2.5), park.control.at(9.3, 0, 12.6)]), str(ex.motion.pos))
	await seconds(.6)
	check("where she is offered the cameras", ex.near().get("id") == "cameras", str(ex.offer()))
	tap("foot_use")
	await seconds(3.0)
	await fade()
	for i in 3:
		var id: String = Crescent.PADS.keys()[ex.sighted]
		await frames(3)
		var cam: Camera3D = main.pipe.model_cam
		var pad: Node3D = ex.campus.areas.get(id)
		var tip := cam.unproject_position(pad.global_position+Vector3.UP*({"pad-a": 122.0, "pad-b": 80.0, "pad-c": 130.0}[id]))/Vector2(main.pipe.model_vp.size)
		var foot := cam.unproject_position(pad.global_position)/Vector2(main.pipe.model_vp.size)
		check("the camera at %s has the whole rocket" % Crescent.PADS[id].name, ex.at == Expedition.At.SCREEN and pad.visible and tip.y > .02 and foot.y < .98 and foot.y-tip.y > .35 and absf(foot.x-.5) < .1, "%s to %s" % [tip, foot])
		check("which it names", Crescent.PADS[id].name in ex.offer().get("note", ""))
		await shot("10-"+id)
		tap("foot_view")
	tap("foot_use")
	await seconds(1.0)
	check("she steps back", ex.at == Expedition.At.FOOT and park.standable(ex.motion.pos))
	await kept_and_loaded("in launch control")

func pads() -> void:
	var park: LaunchPark = ex.ground
	check("she walks to the van", await along([park.control.at(9.3, 0, 11.0), park.control.at(8, 0, 2.5), park.control.at(8, 0, -3.5), Vector3(76, 0, 176), Vector3(74, 0, 188), spot("van").at]), str(ex.motion.pos))
	await seconds(.6)
	for i in 3:
		check("the van is offered", ex.near().get("id") == "van", str(ex.offer()))
		var id: String = Crescent.PADS.keys()[ex.sighted]
		check("naming %s" % Crescent.PADS[id].name, Crescent.PADS[id].name in ex.offer().say)
		tap("foot_use")
		await seconds(3.0)
		await fade()
		check("it takes her there", ex.place == id and ex.ground.standable(ex.motion.pos) and apart(here(), Crescent.frame(id)) < 1e-2, ex.place)
		var node: Node3D = ex.campus.areas[id]
		check("where the real complex stands", node.visible and node.transform == Transform3D.IDENTITY and not ex.campus.island.far_pads[id].visible and _tall(node) > 60.0, "%.0f m" % _tall(node))
		check("and the train is still at the station", (here()*ex.campus.train.position).distance_to(Crescent.frame("launch")*DOCK) < .1, "%.0f m off" % (here()*ex.campus.train.position).distance_to(Crescent.frame("launch")*DOCK))
		check("on its deck, clear of the rocket", ex.motion.pos.length() > 30.0)
		await shot("11-"+id)
		if i == 1: await kept_and_loaded("at a pad")
		check("she walks about there", await along([Vector3(8, 0, -58), Vector3(-18, 0, -80)]) and await go(spot("back").at), str(ex.motion.pos))
		await seconds(.6)
		tap("foot_use")
		await seconds(3.0)
		await fade()
		check("and the van brings her back", ex.place == "launch" and ex.near().get("id") == "van", "%s %s" % [ex.place, ex.motion.pos])
		ex.sighted = i
		tap("foot_view")
		await frames(1)

func _tall(node: Node3D) -> float:
	var top := 0.0
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if m.mesh != null: top = maxf(top, (node.global_transform.affine_inverse()*m.global_transform*m.mesh.get_aabb()).end.y)
	return top

# Another world looked at from Launch, and back.
func look_away() -> void:
	var before := ex.capture()
	tap("foot_atlas")
	await frames(20)
	check("M leaves her waiting at Launch", main.state.app_mode == "explore" and not ex.active and alike(before, ex.held.get("expedition", before)) == "" and not ex.held.is_empty())
	main.leave_explore_map()
	for i in 400:
		main.animate(DT)
		await get_tree().process_frame
		if ex.active and ex.campus != null and ex.fading == 0.0: break
	check("and back brings her back there", ex.place == "launch" and alike(before, ex.capture()) == "", alike(before, ex.capture()))

func turned_down() -> void:
	var launch := ex.capture()
	check("a good state passes", Expedition.error(launch) == "", Expedition.error(launch))
	var train := launch.duplicate(true)
	train.merge({"place": "train", "at": [154.0, 212.0], "ride": {"to": "launch", "clock": 50.0}}, true)
	check("so does a ride", Expedition.error(train) == "", Expedition.error(train))
	var pad := launch.duplicate(true)
	pad.merge({"place": "pad-b", "at": [0.0, -60.0]}, true)
	check("and a pad", Expedition.error(pad) == "", Expedition.error(pad))
	var bad := [
		["no ride on the train", train, {"ride": {}}], ["a ride with no train", launch, {"ride": {"to": "launch", "clock": 2.0}}],
		["a ride to nowhere", train, {"ride": {"to": "moon", "clock": 2.0}}], ["a ride that is over", train, {"ride": {"to": "launch", "clock": 900.0}}],
		["a ride before it began", train, {"ride": {"to": "launch", "clock": -1.0}}], ["a ride with no clock", train, {"ride": {"to": "launch", "clock": "now"}}],
		["a ride with more to it", train, {"ride": {"to": "launch", "clock": 2.0, "speed": 9.0}}], ["a ride that is a list", train, {"ride": []}],
		["a place outside the car", train, {"at": [150.0, 212.0]}], ["a place in a seat", train, {"at": [152.9, 214.2]}],
		["a place under the van", launch, {"at": [67.0, 184.0]}], ["a place in a raised bed", launch, {"at": [106.0, 194.0]}],
		["a place under the rocket", pad, {"at": [0.0, 0.0]}], ["the shuttle's seat at Launch", launch, {"seat": Expedition.SEAT}],
		["a window seat off the train", launch, {"seat": Expedition.WINDOW}], ["a pad that is not there", launch, {"place": "pad-d"}],
		["Launch on the Moon", launch, {"body": "Moon"}]]
	for row: Array in bad:
		var s: Dictionary = row[1].duplicate(true)
		s.merge(row[2], true)
		check("refuses "+row[0], Expedition.error(s) != "")
	var old := launch.duplicate(true)
	old.version = 2
	old.erase("ride")
	old.merge({"place": "terrace", "at": [1.6, -3.1]}, true)
	check("a save from before the train still loads", Expedition.error(old) == "" and Expedition.upgraded(old).ride == {} and Expedition.error(Expedition.upgraded(old)) == "", Expedition.error(old))

# Run at everything from many places for a while each: she never ends inside a wall.
func everywhere() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var walls := 0
	for row: Array in [["terrace", Rect2(-44, 17, 200, 245), 40], ["launch", Rect2(60, 148, 96, 114), 60], ["train", Rect2(152, 199, 4, 26), 24], ["pad-a", Rect2(-34, -96, 68, 56), 16]]:
		var ground := Expedition._make(row[0])
		var area: Rect2 = row[1]
		var bad := ""
		var runs := 0
		var stopped := 0
		while runs < int(row[2]):
			var p := Vector3(rng.randf_range(area.position.x, area.end.x), 0.0, rng.randf_range(area.position.y, area.end.y))
			if not ground.standable(p): continue
			runs += 1
			var m := Explorer.Motion.new(0.0, ground)
			m.stand(p, rng.randf()*TAU)
			for gate in ground.gates: gate.open = 0.0 if gate.barred else float(runs%2)
			var way := Basis(Vector3.UP, rng.randf()*TAU).z
			for i in 260:
				m.advance(1.0/120.0, way, Explorer.Motion.SPRINT, false, false, false)
				if not ground.standable(m.pos) and bad == "": bad = "%s from %s along %s" % [m.pos, p, way]
			if m.speed < 1.0: stopped += 1
		check("%d runs into what stands at %s never put her through it" % [runs, row[0]], bad == "", bad)
		walls += stopped
	check("and many were stopped by something", walls > 25, "%d of 140" % walls)

# Every finish and model a place names is there, and each model fills the boxes that stop her.
func made_of() -> void:
	var table := Finishes.table()
	var lost := []
	for path in Finishes.files():
		if not ResourceLoader.exists(path): lost.append(path)
	check("every file of the campus's looks is there", lost.is_empty(), str(lost))
	var twice := []
	var known := Finishes.SHARED.keys()
	for area: Dictionary in Finishes.areas():
		for id: String in area:
			if known.has(id): twice.append(id)
			known.append(id)
	check("no area renames another's finish", twice.is_empty(), str(twice))
	var heavy := []
	for id: String in ex.campus.models:
		var mesh: ArrayMesh = ex.campus.models[id]
		var tris := 0
		for i in mesh.get_surface_count():
			tris += mesh.surface_get_array_index_len(i)/3
			var mat := mesh.surface_get_material(i)
			if mat == null or not table.has(mat.resource_name): lost.append(id)
		if tris > 12000: heavy.append("%s %d" % [id, tris])
	check("and every surface of every model is a finish", lost.is_empty(), str(lost))
	check("no model is over its triangles", heavy.is_empty(), str(heavy))
	var strange := {}
	var bare := {}
	var ghost := {}
	var count := 0
	for place: String in ["terrace", "launch", "train", "pad-a", "pad-b", "pad-c"]:
		var ground := Expedition._make(place)
		for b in ground.blocks:
			if b.mat != "" and not table.has(b.mat): strange[b.mat] = place
		for row in ground.props:
			count += 1
			if bare.has(row.id) or ghost.has(row.id): continue
			var mesh: ArrayMesh = ex.campus.models[row.id]
			# Between her shin and her brow, what is drawn is solid and what is solid is drawn.
			for i in mesh.get_surface_count():
				for v: Vector3 in mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
					if v.y > .25 and v.y < 1.6 and not row.solids.any(func(s: AABB): return s.grow(.05).has_point(v)): bare[row.id] = v.snappedf(.01)
			for s: AABB in row.solids:
				if not mesh.get_aabb().grow(.12).encloses(s): ghost[row.id] = s
	check("every block of every place has a finish", strange.is_empty(), str(strange))
	check("what is drawn of %d models stops her" % count, bare.is_empty() and count > 10, str(bare))
	check("and nothing unseen does", ghost.is_empty(), str(ghost))

func nothing_left() -> void:
	main.quit_to_start()
	main.title_reel.stop()
	main.reset_stage()
	nothing("after the last quit")
	var counts := []
	for round_ in 3:
		main._start("expedition", true)
		while ex.building or ex.campus == null: await get_tree().process_frame
		await frames(5)
		ex.motion.stand(DOCK, 0.0)
		tap("foot_wait")
		await fade()
		ex.campus.need("pad-c")
		main.quit_to_start()
		main.title_reel.stop()
		main.reset_stage()
		for i in 5: await get_tree().process_frame
		counts.append([Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)])
	check("the whole campus, opened and closed, leaves nothing behind", counts[2] == counts[1], str(counts))
