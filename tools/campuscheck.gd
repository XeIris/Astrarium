extends "res://tools/expeditioncheck.gd"

# The campus beyond the terrace: the map and its line, the walk to the station, a whole
# ride, one skipped, one saved half way, and the Launch area with its pads. State and
# distances, so headless; `shots=/abs/dir` in a window writes a frame of each stop.
# `part=ride`, `round`, `places`, `sky`, `drive`, `ground`, `town` and `tram` need nothing of each other. `near` is the last of `town`:
# its near models against their plain ones, in seconds.
#   Godot --headless --path . res://tools/campuscheck.tscn -- settings=default title=0 part=ride

const Shed := preload("res://sim/expedition/shed.gd")
const Garden := preload("res://sim/expedition/garden.gd")
const Masonry := preload("res://sim/expedition/masonry.gd")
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
	if part in ["", "ride"]:
		mapped()
		the_line()
		same_car()
		the_rope()
		await begin()
		await to_the_train()
		await ride()
		await back_again()
	if part in ["", "round"]:
		await begin()
		await round_the_island()
	if part in ["", "places"]:
		await begin()
		await skipped()
		await forecourt()
		await pads()
		await look_away()
		turned_down()
		everywhere()
		made_of()
		await nothing_left()
	if part in ["", "sky"]:
		await begin()
		spells()
		await skies()
		await drawn_again()
	if part in ["", "drive"]:
		await begin()
		await drives()
		await gets_out()
		await buses()
		await from_the_street()
	if part in ["", "ground"]:
		await begin()
		underfoot()
		await over_the_grass()
		await uphill()
		at_the_trees()
		await runs()
		await jumps()
		off_the_road()
		await under_the_line()
		at_the_pads()
		await the_map()
	if part in ["", "town"]:
		streets()
		solid()
		far_off()
		await begin()
		await house_walls()
		await out_of_the_rain()
		await without_a_hitch()
		at_night()
	if part in ["", "town", "near"]: near_by()
	if part in ["", "tram"]:
		timetable()
		older()
		await begin()
		await by_tram()
		await over_the_line()
		await airside()
	check("her boots stayed on the floor", worst_boot < .012, "%.1f mm off at %s" % [1000.0*worst_boot, worst_boot_at])
	check("her body stayed out of the walls", worst_wall < .004, "%.1f mm in at %s" % [1000.0*worst_wall, worst_wall_at])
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

# Until she has got to what she was sent to, and it has begun.
func done() -> void:
	for i in 200:
		await seconds(.05)
		if ex.errand.is_empty(): break
	await fade()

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
	for id: String in Crescent.stops()+["summit"]:
		var q := Crescent.frame(id)*DOCK
		check("%s stands on land" % id, Geometry2D.is_point_in_polygon(Vector2(q.x, q.z), Crescent.coast(1 if id == "launch" else 0)))
	for pad: Dictionary in Crescent.PADS.values():
		var q := Crescent.at(pad.at.x, pad.at.y)
		inland += int(Geometry2D.is_point_in_polygon(Vector2(q.x, q.z), Crescent.coast(1)))
	check("and so do the pads", inland == 3, str(inland))
	# What the country is baked to and what the game stands on it must be the same map.
	for id: String in Crescent.stops():
		var q := Crescent.frame(id)*DOCK
		check("the country is baked to lie under %s" % Crescent.STOPS[id].name, id == "terrace" or absf(Country.held().at(Vector2(q.x, q.z))-(Crescent.frame(id).origin.y-3.0)) < 3.0, "%.2f" % (Country.held().at(Vector2(q.x, q.z))-Crescent.frame(id).origin.y))
	var cable := Crescent.lift()
	var low := INF
	for i in range(3, 98):
		var q := cable.place(cable.length*i/100.0)
		low = minf(low, q.y-maxf(Crescent.WATER, Country.held().at(Vector2(q.x, q.z))))
	check("the cable car clears the mountainside", low > 12.0, "%.1f m" % low)
	check("from tower to tower, in a few minutes", cable.towers().size() in range(1, 9) and cable.duration < 720.0, "%d, %.0f s" % [cable.towers().size(), cable.duration])

func the_line() -> void:
	var sum := 0.0
	for id: String in Crescent.stops():
		var line := Crescent.leg(id)
		var next := Crescent.after(id)
		var name_: String = "%s to %s" % [id, next]
		sum += line.duration
		check("%s: it starts and ends at rest at the stations" % name_, apart(line.frame(0.0), Crescent.frame(id)) < 1e-2
			and apart(line.frame(line.length), Crescent.frame(next)) < 2e-2 and line.speed(0.0) == 0.0 and line.speed(line.length) < .01, "%.4f m" % apart(line.frame(line.length), Crescent.frame(next)))
		var worst := {"step": 0.0, "pull": 0.0, "side": 0.0, "lean": 0.0, "clear": INF, "low": INF}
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
			var p := line.place(s)
			for pad: Dictionary in Crescent.PADS.values():
				var q := Crescent.at(pad.at.x, pad.at.y)
				worst.clear = minf(worst.clear, Vector2(q.x-p.x, q.z-p.z).length()-1000.0*pad.clear)
			if id != "terrace": worst.low = minf(worst.low, p.y-Country.held().at(Vector2(p.x, p.z)))
			was = s
			v0 = v
		check("%s: a train goes as fast as the line says" % name_, worst.step < .2, "%.3f m/s out" % worst.step)
		check("%s: and starts and brakes gently enough to stand" % name_, worst.pull < Crescent.Line.PULL*1.06 and Crescent.Line.PULL <= 1.5, "%.2f m/s2" % worst.pull)
		check("%s: bends included" % name_, worst.side < .8 and worst.lean < 12.5, "%.2f m/s2, %.1f deg" % [worst.side, worst.lean])
		check("%s: clear of the ground each pad empties before a launch" % name_, worst.clear > 150.0, "%.0f m to spare" % worst.clear)
		check("%s: and of the country it crosses" % name_, worst.low > .5, "%.1f m" % worst.low)
	check("once round takes a quarter of an hour", sum > 840.0 and sum < 960.0, "%.0f s" % sum)
	var there := Crescent.frame("launch")*Vector3(100, 0, 215)
	for id: String in Crescent.PADS:
		var pad: Dictionary = Crescent.PADS[id]
		var q := Crescent.at(pad.at.x, pad.at.y)
		check("the forecourt is clear of %s too" % pad.name, Vector2(q.x-there.x, q.z-there.z).length() > 1000.0*pad.clear+150.0)

# The cable car from end to end: over the ground on both ways, clear of every tower and of both stations, with its
# wheels on the ropes.
func the_rope() -> void:
	var line := Crescent.lift()
	check("the cable's stations are where its rope ends", line.place(0.0).distance_to(line.a) < .02 and line.place(line.length).distance_to(line.b) < .02, "%s %s" % [line.place(0.0)-line.a, line.place(line.length)-line.b])
	var skirt := -.32
	var cabin := AABB(Vector3(-Gondola.LONG-.02, skirt, -Gondola.WIDE-.04), Vector3(2.0*Gondola.LONG+.04, Gondola.HIGH+.45-skirt, 2.0*Gondola.WIDE+.08))
	var arm := AABB(Vector3(-1.5, Gondola.HIGH+.3, -.15), Vector3(3.0, Gondola.PIN-Gondola.HIGH-.3, .25))
	# What is over the ropes, wheels and all, about the pin.
	var over := AABB(Vector3(-2.15, Crescent.Lift.PIN+.09, -Gondola.APART-.09), Vector3(4.3, .32, 2.0*Gondola.APART+.18))
	var low := INF
	var where := 0.0
	var top := Gondola.bay(false)
	var tops: Precinct = Expedition._make("summit")
	var s := 0.0
	while s < line.length:
		for other: bool in [false, true]:
			var at := (line.other(line.length-s) if other else line.frame(s)).translated_local(Gondola.CAB)
			for x: float in [-Gondola.LONG, 0.0, Gondola.LONG]:
				for z: float in [-Gondola.WIDE, Gondola.WIDE]:
					var p := at*Vector3(x, skirt, z)
					var ground := Country.held().at(Vector2(p.x, p.z))
					# The stations' own ground and floors lie over the country.
					var q := Crescent.frame("summit").affine_inverse()*p
					if s > line.length-150.0: ground = maxf(ground, Crescent.frame("summit").origin.y+(Crescent.LEVEL-Gondola.DEEP if tops.pit.has_point(Vector2(q.x, q.z)) else tops.height(q.x, q.z)))
					elif s < 40.0:
						q = Crescent.frame("research").affine_inverse()*p
						ground = maxf(ground, Crescent.frame("research").origin.y+(Crescent.LEVEL-Gondola.DEEP if Gondola.bay(true).has_point(Vector2(q.x, q.z)) else Crescent.LEVEL))
					if p.y-ground < low:
						low = p.y-ground
						where = s
		s += .5 if s < 60.0 or s > line.length-200.0 else 5.0
	check("a cabin meets the ground nowhere on either way", low > .35, "%.2f m at %.0f m of %.0f" % [low, where, line.length])
	var on := 0.0
	s = 0.0
	while s < line.length:
		var turn := Transform3D(Basis(Vector3.BACK, -line.pitch(s)), Vector3.UP*Gondola.PIN)
		for x: float in [-Crescent.Lift.TRUCK, Crescent.Lift.TRUCK]:
			var p: Vector3 = line.frame(s).translated_local(Gondola.CAB)*(turn*Vector3(x, Crescent.Lift.PIN, 0))-Vector3.UP*Gondola.OVER
			on = maxf(on, p.distance_to(line._on(s+(-x if x < 0.0 else -x))))
		s += 7.3
	check("its carriage lies along the ropes", on < .03, "%.3f m" % on)
	# Every corner of the towers and the halls, seen from a cabin as it goes by.
	var hits := []
	var bodies := []
	for bend: PackedVector3Array in line.towers():
		var out := Masonry.new()
		var side := line.axes*Vector3.FORWARD
		var foot := bend[4]+side*.5*Crescent.Lift.BESIDE
		Gondola.tower(out, bend, side, Country.held().at(Vector2(foot.x, foot.z)))
		bodies.append([out, Transform3D.IDENTITY, bend[4]])
	for foot: bool in [true, false]:
		var out := Masonry.new()
		Gondola.hall(out, foot)
		var on_: Precinct = District.new("research" if foot else "summit")
		on_.blocks.clear()
		Gondola.station(on_, foot)
		for b in on_.blocks: if b.mat != "": out.box(b.box, b.mat, 0.0)
		for prop: Dictionary in on_.props: for box: AABB in prop.solids: out.box(prop.at*box, "court_base", 0.0)
		bodies.append([out, Crescent.frame("research" if foot else "summit"), line.a if foot else line.b])
	for body: Array in bodies:
		var points := PackedVector3Array()
		var from := line._nearest(body[2])
		var near := line.frame(from).translated_local(Gondola.CAB).affine_inverse()
		for mat: String in body[0].batches:
			for p: Vector3 in body[0].batches[mat].points:
				var q: Vector3 = near*(body[1]*p)
				if absf(q.y-3.0) < 12.0: points.append(body[1]*p)
		s = maxf(from-16.0, 0.0)
		while s <= minf(from+16.0, line.length):
			for other: bool in [false, true]:
				var at := (line.other(line.length-s) if other else line.frame(s)).translated_local(Gondola.CAB).affine_inverse()
				var pin := Transform3D(Basis(Vector3.BACK, -line.pitch(s)), Vector3.UP*Gondola.PIN).affine_inverse()
				for p in points:
					var q := at*p
					if absf(q.x) < 4.0 and (cabin.has_point(q) or arm.has_point(q) or over.has_point(pin*q)): hits.append("%s at %.1f m %s" % [q.snappedf(.01), s, "other" if other else ""])
			s += 1.0
	check("and it goes clear of every tower and through both stations", hits.is_empty(), "%d, %s" % [hits.size(), hits.slice(0, 4)])

# Every station and the car under way must hold the same car, or changing places would leave her in a
# wall; and both ends of the cable the same cabin.
func same_car() -> void:
	var car := AABB(DOCK+Vector3(-Carriage.WALL-.1, -.2, -Carriage.LONG), Vector3(2.0*Carriage.WALL+.2, 3.0, 2.0*Carriage.LONG))
	var cab := AABB(Gondola.CAB+Vector3(-Gondola.LONG-.1, -.2, -Gondola.WIDE-.1), Vector3(2.0*Gondola.LONG+.2, 2.8, 2.0*Gondola.WIDE+.2))
	for row: Array in [["car", car, Crescent.stops()+["train"], 20], ["cabin", cab, ["research", "summit", "cable"], 1]]:
		var seen := []
		for id: String in row[2]:
			var rows := []
			for box: AABB in Expedition._make(id).solids:
				if (row[1] as AABB).grow(-.2).intersects(box): rows.append("%s %s" % [box.position.snappedf(.001), box.size.snappedf(.001)])
			rows.sort()
			seen.append(rows)
		check("the %s is the same in every place it is part of" % row[0], seen.all(func(r): return r == seen[0]) and seen[0].size() > int(row[3]), str(seen.map(func(r): return r.size())))

func to_the_train() -> void:
	check("only the Academic area is built at first", ex.campus.areas.keys().all(func(id): return id in ["terrace", "academy"]), str(ex.campus.areas.keys()))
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
	var line := Crescent.leg("terrace")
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
	check("with everything there built behind the ride", ["terrace", "launch", "pad-a", "pad-b", "pad-c", "roads"].all(ex.campus.has), str(ex.campus.areas.keys()))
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
	check("in the same part of the island", (here()*DOCK).distance_to(frame*DOCK) < 100.0 and ex.campus.place == ("" if ex.place in ["train", "cable"] else ex.place), "%.0f m" % (here()*DOCK).distance_to(frame*DOCK))

# Launch to Academic with T, once docked and once under way: the same as riding.
func back_again() -> void:
	check("she boards again", await along([Vector3(144, 0, 212), Vector3(149.5, 0, 205.5), Vector3(154, 0, 205.5), Vector3(154, 0, 207.6)]), str(ex.motion.pos))
	await seconds(.5)
	check("for Academic this time", "Academic" in ex.offer().get("say", ""), str(ex.offer()))
	tap("foot_use")
	await seconds(9.0)
	check("it goes back the way it came", ex.trip.to == "terrace" and ex.trip.along() < Crescent.leg("terrace").length-5.0 and (here()*DOCK).distance_to(Crescent.frame("launch")*DOCK) < 120.0)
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
	check("a docked train offers the way straight there", ex.offer().get("more", [["", ""]])[0][0] == "foot_view" and ex.offer().more[1][0] == "foot_wait", str(ex.offer()))
	tap("foot_wait")
	await fade()
	check("T goes there at once", ex.place == "launch" and ex.trip == null and ex.motion.pos.distance_to(DOCK+Vector3(0, 0, -4)) < .01, ex.place)
	check("and it is there", ex.campus.areas.has("launch") and ex.campus.areas.launch.visible and ex.campus.areas.launch.transform == Transform3D.IDENTITY)

# The other stops by train, the first of them at one it only calls at, and the summit by cable.
func round_the_island() -> void:
	ex.motion.stand(DOCK+Vector3(0, 0, -4), PI)
	await seconds(.3)
	for name_: String in ["Launch", "Manufacturing", "Trade", "Research", "Launch"]:
		check("V goes through the stops to %s" % name_, name_ in ex.offer().get("say", ""), str(ex.offer()))
		if name_ == "Manufacturing": break
		tap("foot_view")
		await frames(1)
	check("a ride to Manufacturing is by way of Launch", ex._other() == "make" and Expedition.Trip.toward("terrace", "make") == "launch" and Expedition.Trip.toward("terrace", "research") == "research" and Expedition.Trip.toward("make", "terrace") == "launch")
	tap("foot_use")
	await frames(3)
	check("and says so", ex.trip != null and ex.trip.to == "launch" and ex.trip.bound == "make" and "Launch" in ex.trip.board(), "" if ex.trip == null else ex.trip.board())
	# Straight to the last of the leg: the ride itself is another part's.
	ex.trip.clock = ex.trip.total()-1.0
	for i in 200:
		await frames(1)
		if ex.trip == null: break
	check("it calls there, for her to get out if she likes", ex.place == "launch" and ex.calling >= 0.0 and "Manufacturing" in ex.offer().get("say", ""), str(ex.offer()))
	await seconds(2.0)
	check("with its doors open", Expedition._car_doors(ex.ground).all(func(g): return g.open > .5) or ex.in_car())
	await kept_and_loaded("in a train that called at Launch")
	ex.heading = "make"
	ex.calling = 0.0
	await seconds(Expedition.Trip.CALL+1.0)
	check("and goes on by itself", ex.trip != null and ex.trip.to == "make", str(ex.offer()))
	tap("foot_wait")
	await fade()
	await visited("make")
	for id: String in ["trade", "research"]:
		ex.motion.stand(DOCK+Vector3(0, 0, -4), PI)
		ex.heading = id
		await seconds(.3)
		tap("foot_wait")
		await fade()
		await visited(id)
	await up_the_mountain()

# Off the train, in at every door of its big halls, and a seat on a bench.
func visited(id: String) -> void:
	var on: District = ex.ground
	check("she is at %s" % id, ex.place == id and ex.trip == null and apart(here(), Crescent.frame(id)) < 1e-2 and ex.campus.has(id) and ex.campus.areas[id].visible, ex.place)
	check("whose far shape has given way to it", not ex.campus.island.far_areas[id].visible)
	await seconds(1.0)
	check("she walks out into it", await along([Vector3(154, 0, 205.5), Vector3(149.5, 0, 205.5), Vector3(144, 0, 212), Vector3(112, 0, 212)]), str(ex.motion.pos))
	await shot("12-"+id)
	var shut := []
	for hall: Shed.Frame in on.sheds:
		for hole: Array in hall.doors:
			ex.motion.stand(hall.plot.at(hole[0], 0, -4.0), 0.0)
			if not on.standable(ex.motion.pos) or not await along([hall.plot.at(hole[0], 0, 1.8)]): shut.append("%s at %s, %s" % [hole, hall.plot.at(0, 0, 0), ex.motion.pos])
	check("%d halls at %s let her in" % [on.sheds.size(), id], shut.is_empty() and not on.sheds.is_empty(), str(shut))
	await seconds(.5)
	check("and are lit as rooms are", on.indoors(ex.motion.pos) > .9)
	await seat_taken()

# One of each kind of seat there.
func seat_taken() -> void:
	var on := ex.ground
	var kinds := {}
	for prop: Dictionary in on.props+([] if on.annex == null else on.annex.props):
		if Expedition.SITS.has(prop.id): kinds.get_or_add(prop.id, []).append(prop.at)
	check("there is a bench to sit on", kinds.has("bench"))
	for kind: String in kinds:
		var sat := false
		var row: Array = Expedition.SITS[kind][0]
		for at: Transform3D in kinds[kind].slice(0, 60):
			var way: float = 1.0 if row[2] == 0 else row[2]
			for to: Vector2 in [Vector2(.2, row[1]+.6), Vector2(row[0]+.62, row[1]), Vector2(-row[0]-.62, row[1]), Vector2(0, row[1]-.72)]:
				var p: Vector3 = at*Vector3(to.x, 0, to.y*way)
				if sat: continue
				# With the cars that stand there.
				on.movers = ex.campus.cars.round_her(ex.campus._frame*p, ex.campus._frame)
				if not on.standable(p): continue
				ex.motion.stand(p, PI)
				await seconds(.1)
				if ex.near().get("id") != "sit" or ex.near().bench.origin.distance_to(at.origin) > 1.7: continue
				sat = true
				tap("foot_use")
				await fade()
				var eye: Vector3 = ex.she.eyes().origin
				var up: float = eye.y-on.height(p.x, p.z)
				check("she sits on a %s" % kind, ex.at == Expedition.At.REST and up > 1.0 and up < 1.36 and Vector2(eye.x-p.x, eye.z-p.z).length() < 1.2, "%s for %s" % [eye, p])
				var faces := (ex.seat as Expedition.Passenger).frame.basis.z.dot(at.basis.z*way)
				check("looking the way it faces", (faces if row[2] != 0 and Expedition.SITS[kind].size() == 1 else absf(faces)) > .99, "%.2f on a %s" % [faces, kind])
				if kind == "bench":
					var held := ex.capture()
					check("which a save keeps as standing by it", Expedition.error(held) == "", Expedition.error(held))
				tap("foot_use")
				await fade()
				check("and gets up clear of it", ex.at == Expedition.At.FOOT and on.standable(ex.motion.pos), str(ex.motion.pos))
		if not sat: check("there is a %s she can reach" % kind, false)

# Walked at from every side but through the cabin, the bay under it keeps her out.
func kept_out() -> bool:
	var r := Gondola.bay(true)
	var out := true
	for row: Array in [[Vector3(r.get_center().x, 0, r.position.y-1.5), Vector3(0, 0, 1)], [Vector3(r.get_center().x-3.0, 0, r.end.y+1.5), Vector3(0, 0, -1)], [Vector3(r.position.x-1.5, 0, r.get_center().y), Vector3(1, 0, 0)], [Vector3(r.end.x+1.5, 0, r.position.y+3.0), Vector3(-1, 0, 0)]]:
		ex.motion.stand(row[0], 0.0)
		for i in 90: ex.motion.advance(1.0/60.0, row[1], 1.0, false, false, false)
		out = out and not r.grow(-.05).has_point(Vector2(ex.motion.pos.x, ex.motion.pos.z))
	return out

func up_the_mountain() -> void:
	check("she can fall into the cable car's bay nowhere", await kept_out(), str(ex.motion.pos))
	ex.motion.stand(spot("cable").at, 0.0)
	await seconds(.5)
	check("she walks into the cabin", await along([Gondola.CAB+Vector3(5.5, 0, 0), Gondola.CAB+Vector3(.5, 0, 0)]), str(ex.motion.pos))
	await seconds(.4)
	var wheel: Node3D = ex.campus.areas.research.get_meta("wheel")
	var turned := wheel.rotation.y
	await seconds(1.0)
	var idle := absf(angle_difference(turned, wheel.rotation.y))*Gondola.ROUND
	check("the wheel turns while the cabin waits", idle > .8 and idle < 2.4, "%.2f m of rope in a second" % idle)
	check("and stands on its floor", absf(ex.motion.pos.y-Gondola.CAB.y) < .02, "%.2f" % ex.motion.pos.y)
	check("which offers the ride", ex.in_cab() and "observatory" in ex.offer().get("say", ""), "%s %s %s %s %s" % [ex.offer(), ex.in_cab(), ex.motion.pos, ex.errand, ex.place])
	await seconds(1.0)
	var stood := ex.motion.pos
	tap("foot_use")
	await seconds(12.0)
	var view := main.pipe.model_cam.position as Vector3-Gondola.CAB
	check("up it goes, with her in it", ex.place == "cable" and ex.trip != null and ex.trip.lifted() and ex.motion.pos.distance_to(stood) < .01 and ex.trip.speed() > 2.0, "%s %s" % [ex.motion.pos-stood, ex.trip.board()])
	turned = wheel.rotation.y
	var run := ex.trip.along()
	await seconds(.5)
	run = ex.trip.along()-run
	check("the wheel goes round as fast as she goes up", absf(absf(angle_difference(turned, wheel.rotation.y))*Gondola.ROUND-run) < .35, "%.2f m and %.2f" % [absf(angle_difference(turned, wheel.rotation.y))*Gondola.ROUND, run])
	check("over her the carriage lies along the rope", absf(ex.campus.cab.get_node("Carriage").rotation.z+Crescent.lift().pitch(ex.trip.along())) < .01 and ex.campus.cab.get_node("Carriage").rotation.z < -.2, "%.2f" % ex.campus.cab.get_node("Carriage").rotation.z)
	var down: Vector3 = Crescent.lift().other(ex.trip.along())*Gondola.CAB
	check("and the other cabin comes down as far", (ex.campus._frame*(ex.campus.mate.transform*Gondola.CAB)).distance_to(down) < .05 and absf(down.y+here().origin.y+Gondola.CAB.y-Crescent.lift().a.y-Crescent.lift().b.y) < 120.0, str(down))
	check("and the cabin round her is drawn", ex.campus.cab != null and ex.campus.cab.is_visible_in_tree())
	check("the view stays inside the cabin", absf(view.x) < Gondola.LONG and absf(view.z) < Gondola.WIDE, str(view))
	await kept_and_loaded("in the cable car")
	tap("foot_wait")
	await fade()
	check("T is at the top at once", ex.place == "summit" and ex.trip == null and apart(here(), Crescent.frame("summit")) < 1e-2, ex.place)
	check("eighteen hundred metres up", here().origin.y > 1700.0, "%.0f m" % here().origin.y)
	await seconds(1.0)
	check("she walks out on the terrace", await along([Gondola.CAB+Vector3(-5.5, 0, 0), Vector3(-60, 0, 212), Vector3(-74, 0, 206), SummitPark.DOME+Vector3(6, 0, 0)]), str(ex.motion.pos))
	await shot("13-summit")
	await seat_taken()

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
		await done()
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
		await done()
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
	train.merge({"place": "train", "at": [154.0, 212.0], "ride": {"from": "terrace", "to": "launch", "bound": "make", "clock": 50.0}}, true)
	check("so does a ride", Expedition.error(train) == "", Expedition.error(train))
	var pad := launch.duplicate(true)
	pad.merge({"place": "pad-b", "at": [0.0, -60.0]}, true)
	check("and a pad", Expedition.error(pad) == "", Expedition.error(pad))
	var bad := [
		["no ride on the train", train, {"ride": {}}], ["a ride with no train", launch, {"ride": {"from": "terrace", "to": "launch", "bound": "launch", "clock": 2.0}}],
		["a ride to nowhere", train, {"ride": {"from": "terrace", "to": "moon", "bound": "moon", "clock": 2.0}}], ["a ride that is over", train, {"ride": {"from": "terrace", "to": "launch", "bound": "launch", "clock": 900.0}}],
		["a ride before it began", train, {"ride": {"from": "terrace", "to": "launch", "bound": "launch", "clock": -1.0}}], ["a ride with no clock", train, {"ride": {"from": "terrace", "to": "launch", "bound": "launch", "clock": "now"}}],
		["a ride with more to it", train, {"ride": {"from": "terrace", "to": "launch", "bound": "launch", "clock": 2.0, "speed": 9.0}}], ["a ride between stops that are not neighbours", train, {"ride": {"from": "terrace", "to": "trade", "bound": "trade", "clock": 2.0}}],
		["a train up the mountain", train, {"ride": {"from": "research", "to": "summit", "bound": "summit", "clock": 2.0}}], ["a ride that is a list", train, {"ride": []}],
		["a place outside the car", train, {"at": [150.0, 212.0]}], ["a place in a seat", train, {"at": [152.9, 214.2]}],
		["a place under the van", launch, {"at": [67.0, 184.0]}], ["a place in a raised bed", launch, {"at": [106.0, 194.0]}],
		["a place under the rocket", pad, {"at": [0.0, 0.0]}], ["the shuttle's seat at Launch", launch, {"seat": Expedition.SEAT}],
		["a window seat off the train", launch, {"seat": Expedition.WINDOW}], ["a pad that is not there", launch, {"place": "pad-d"}],
		["Launch on the Moon", launch, {"body": "Moon"}],
		["a sky with no such weather", launch, {"sky": {"kind": "frogs", "shift": 0.0}}], ["an hour past midnight", launch, {"sky": {"kind": "", "shift": 24.0}}],
		["an hour that is no number", launch, {"sky": {"kind": "", "shift": NAN}}], ["a sky that is a list", launch, {"sky": []}],
		["a sky with more to it", launch, {"sky": {"kind": "rain", "shift": 0.0, "moons": 2}}]]
	for row: Array in bad:
		var s: Dictionary = row[1].duplicate(true)
		s.merge(row[2], true)
		check("refuses "+row[0], Expedition.error(s) != "")
	var old := launch.duplicate(true)
	old.version = 2
	old.erase("ride")
	for key in ["sky", "cars"]: old.erase(key)
	old.merge({"place": "terrace", "at": [1.6, -3.1]}, true)
	check("a save from before the train still loads", Expedition.error(old) == "" and Expedition.upgraded(old).ride == {} and Expedition.error(Expedition.upgraded(old)) == "", Expedition.error(old))

# How far she is from where her car is, m.
func from_car() -> float:
	return (ex.campus._frame*ex.motion.pos).distance_to(ex.campus.cars.driven.at)

# Keep to the right of the road for `seconds_`, as one who looks 14 m ahead would. The most it strayed, m.
var strayed_at := ""
func along_road(seconds_: float, way: int, fast: float) -> float:
	var car := ex.campus.cars.driven
	var worst := 0.0
	for i in roundi(seconds_/DT):
		var s := Roads.held().nearest(Vector2(car.at.x, car.at.z))
		var to := Roads.held().pose(s+way*(9.0+car.pace()*.55), 1.8*way).origin
		var there: Vector3 = Basis(Vector3.UP, car.yaw).inverse()*(to-car.at)
		var off := atan2(-there.x, -there.z)
		press("foot_left", off > .02)
		press("foot_right", off < -.02)
		press("foot_forward", car.pace() < fast)
		press("foot_back", car.pace() > fast+2.0)
		await frames(1)
		var now := Roads.held().near(Vector2(car.at.x, car.at.z))
		var by: float = absf(now.get("off", 99.0)-1.8*way)
		if by > worst: strayed_at = "%.1f m off %.0f m along, at %s, %.1f m/s, %s" % [by, now.get("s", 0.0), Crescent.map(car.at), car.pace(), ex.campus.cars.walls(car.at, 1.6, car.at.y, 1.5)]
		worst = maxf(worst, by)
	for key in ["foot_left", "foot_right", "foot_forward", "foot_back"]: press(key, false)
	return worst

func halt() -> void:
	for i in 1200:
		press("foot_back", ex.campus.cars.driven.pace() > .4)
		await frames(1)
		if ex.campus.cars.driven.still(): break
	press("foot_back", false)
	await seconds(.4)

# From Manufacturing's car park out onto the island road.
func drives() -> void:
	ex._build_around("make")
	ex.campus.need("make")
	ex.campus.need(Campus.LEGS+"make")
	ex.campus.need(Campus.LEGS+"launch")
	ex.campus.need(Campus.ROADS)
	ex.campus.need(Campus.CARS)
	ex._go_to("make")
	ex.motion.move_to(ex.ground)
	ex.motion.stand(Vector3(100, 0, 212), 0.0)
	await frames(3)
	var cars := ex.campus.cars
	var mine: Array = cars.cars.values().filter(func(c): return c.id.begins_with("make:") and c.kind == "motor")
	check("cars stand in the car park", mine.size() > 5, str(mine.size()))
	for car: Motorcar in cars.cars.values(): check("%s stands level on its bay" % car.id, absf(car.pitch)+absf(car.roll) < .02 and Vector2(car.at.x, car.at.z).is_finite(), "%.3f, %.3f" % [car.pitch, car.roll])
	var car: Motorcar = mine[1]
	var into := Crescent.frame("make").affine_inverse()
	var door: Vector3 = into*Motorpool.door(car)
	ex.motion.stand(door+(into.basis*Basis(Vector3.UP, car.yaw))*Vector3(-1.2, 0, -.4), 0.0)
	await frames(4)
	check("she is offered the car she is beside", ex.near().get("id", "") == "wheel" and ex.near().car == car.id and ex.offer().say == "Drive the runabout", str(ex.near()))
	# She cannot walk through it.
	ex.motion.stand(door, 0.0)
	await frames(2)
	await go(into*car.at, false, .3)
	check("it stops her", not Rect2(-.8, -1.8, 1.6, 3.6).has_point(at_car(car)), str(at_car(car)))
	ex.motion.stand(door+(into.basis*Basis(Vector3.UP, car.yaw))*Vector3(-1.0, 0, -.2), 0.0)
	await frames(2)
	ex.stranded = false
	tap("foot_use")
	var widest := 0.0
	for i in 20:
		await seconds(.05)
		if cars.rig(car.id) != null: widest = maxf(widest, cars.rig(car.id).door)
	check("its door opens for her", widest > .7, "%.2f" % widest)
	for i in 60:
		if ex.at == Expedition.At.DRIVE: break
		await seconds(.1)
	await fade()
	check("E puts her at the wheel", ex.at == Expedition.At.DRIVE and cars.driven == car and not ex.stranded, str(ex.at))
	check("and it stays where it is", car.velocity.length() < .05, "%.2f m/s" % car.velocity.length())
	var hands := ex.seat.palm.map(func(p): return ex.seat.frame*p)
	var hub: Vector3 = into*car.pose()*Motorpool.Driver.SEATS.motor.wheel
	_holds()
	check("her hands are on the wheel", hands.all(func(p): return p.distance_to(hub) > .10 and p.distance_to(hub) < .32), str(hands.map(func(p): return "%.2f" % p.distance_to(hub))))
	tap("foot_view")
	await frames(3)
	check("V looks through her eyes", not ex.outside and main.pipe.model_cam.position.distance_to(into*car.pose()*Vector3(-.37, 1.22, .02)) < .25, str((into*car.pose()).affine_inverse()*main.pipe.model_cam.position))
	tap("foot_view")
	await frames(3)
	check("and from behind the car again", ex.outside and main.pipe.model_cam.position.distance_to(into*car.at) > 3.0)
	# Out of the bay, to the road.
	press("foot_forward", true)
	await seconds(1.2)
	press("foot_forward", false)
	check("W drives it off", car.pace() > 2.0 and from_car() < .1, "%.1f m/s, she is %.2f m from it" % [car.pace(), from_car()])
	await halt()
	check("S stops it", car.still())
	# Pointing a little the way the road runs, or square to it either lane would do.
	car.yaw = lerp_angle(car.yaw, Roads.held().pose(Roads.held().nearest(Vector2(car.at.x, car.at.z))).basis.get_euler().y, .3)
	tap("foot_wait")
	await fade()
	var on := Roads.held().near(Vector2(car.at.x, car.at.z))
	check("T puts it on the road", absf(absf(on.off)-1.8) < .3 and absf(car.at.y-on.y) < .1, str(on))
	var began := Time.get_ticks_usec()
	var strayed: float = await along_road(30.0, 1, 19.0)
	var cost := (Time.get_ticks_usec()-began)/1000.0/(30.0/DT)
	check("the keys can hold it to its side of the road at 70", strayed < 1.9, strayed_at)
	print("     a driven frame takes %.2f ms here" % cost)
	check("its wheels are on the road", absf(car.at.y-ex.campus.ground_at(car.at)) < .10, "%.2f m" % (car.at.y-ex.campus.ground_at(car.at)))
	# The rest of the way out of the area is more of the same.
	for i in 12:
		if ex.place == Expedition.ROAD: break
		var s := Roads.held().nearest(Vector2(car.at.x, car.at.z))+120.0
		car.at = Roads.held().pose(s, 1.8).origin
		car.yaw = Roads.held().pose(s).basis.get_euler().y
		car.settle(ex.campus.ground_at)
		await frames(2)
	await along_road(12.0, 1, 24.0)
	check("and stays with the car", from_car() < .1 and ex.place == Expedition.ROAD, "%.2f m, %s" % [from_car(), ex.place])

# She holds the rim of either wheel, however it is turned, with bent arms and straight wrists.
func _holds() -> void:
	var rig: Explorer.Rig = ex.she.rig
	var off := 0.0
	var bent := 0.0
	var arms := Vector2(180, 0)
	for of: String in Motorpool.Driver.SEATS:
		var seat := Motorpool.Driver.new(of)
		seat.grip = Vector2.ONE
		for i in 9:
			seat.ride(Transform3D.IDENTITY, lerpf(-1.5, 1.5, i/8.0), 0.0, .016)
			ex.she.sit(seat)
			for k in 2:
				var s: String = rig.SUFFIX[k]
				var at := [rig.pose["UpperArm"+s]*rig.pivot("UpperArm"+s), rig.pose["Forearm"+s]*rig.pivot("Forearm"+s), rig.pose["Hand"+s]*rig.pivot("Hand"+s)]
				off = maxf(off, at[2].distance_to(rig.local*seat.palm[k]))
				bent = maxf(bent, rad_to_deg((at[2]-at[1]).angle_to(rig.pose["Hand"+s].basis*Vector3.DOWN)))
				var elbow := rad_to_deg((at[1]-at[0]).angle_to(at[2]-at[1]))
				arms = Vector2(minf(arms.x, elbow), maxf(arms.y, elbow))
	ex.she.sit(ex.seat)
	check("both hands stay on the rim of either wheel", off < .004, "%.1f mm off" % (1000.0*off))
	check("with straight wrists", bent < 34.0, "%.0f deg" % bent)
	check("and arms neither locked nor folded", arms.x > 18.0 and arms.y < 100.0, "%.0f to %.0f deg" % [arms.x, arms.y])

func at_car(car: Motorcar) -> Vector2:
	var p: Vector3 = (Transform3D(Basis(Vector3.UP, car.yaw), car.at).affine_inverse()*ex.campus._frame)*ex.motion.pos
	return Vector2(p.x, p.z)

# Out on the road: what is saved at the wheel, and beside it.
func gets_out() -> void:
	var car := ex.campus.cars.driven
	var before := ex.capture()
	check("at the wheel it can be saved", Expedition.error(before) == "" and before.seat == Expedition.WHEEL and before.cars.driving == car.id, Expedition.error(before))
	var was := car.at
	var pace := car.pace()
	ex.restore(before)
	await fade()
	car = ex.campus.cars.driven
	check("and is loaded where it was, going as it went", car != null and car.at.distance_to(was) < 30.0 and car.pace() > pace*.6 and ex.at == Expedition.At.DRIVE, "%.1f m" % car.at.distance_to(was))
	tap("foot_use")
	await frames(2)
	check("she does not step out of a moving car", ex.at == Expedition.At.DRIVE and ex.fading == 0.0)
	await halt()
	tap("foot_use")
	await fade()
	check("she gets out beside it", ex.at == Expedition.At.FOOT and ex.campus.cars.driven == null and ex.place == Expedition.ROAD and at_car(car).length() < 2.2 and at_car(car).x < 0.0, str(at_car(car)))
	await go(ex.motion.pos+Vector3(6, 0, 4), true, 1.0)
	check("and can walk about out there", ex.motion.speed >= 0.0 and absf(ex.motion.pos.y-ex.ground.height(ex.motion.pos.x, ex.motion.pos.z)) < .05)
	var out := ex.capture()
	check("that is saved too", Expedition.error(out) == "" and out.place == Expedition.ROAD and out.cars.moved.size() == 1, Expedition.error(out))
	ex.restore(out)
	await fade()
	print("     ", out.at, " ", ex.campus._frame*ex.motion.pos, " car ", ex.campus.cars.cars[car.id].at, " ", car.at)
	check("and loaded", ex.place == Expedition.ROAD and (ex.campus._frame*ex.motion.pos).distance_to(Vector3(out.at[0], (ex.campus._frame*ex.motion.pos).y, out.at[1])) < .6 and ex.campus.cars.cars[car.id].at.distance_to(car.at) < .05)
	var bad := out.duplicate(true)
	bad.at = [0.0, -5000.0]
	check("but not out at sea", Expedition.error(bad) != "")
	bad = before.duplicate(true)
	bad.cars.driving = "make:99"
	check("nor at the wheel of a car that is not there", Expedition.error(bad) != "")
	bad = before.duplicate(true)
	bad.seat = ""
	check("nor driven by nobody", Expedition.error(bad) != "")

func buses() -> void:
	ex._go_to("make")
	ex.motion.move_to(ex.ground)
	ex.motion.stand(Vector3(100, 0, 212), 0.0)
	var found: Array = ex.campus.cars.cars.values().filter(func(c): return c.id.begins_with("make:") and c.kind == "coach")
	check("a minibus stands at the stop", found.size() == 1)
	if found.is_empty(): return
	ex._take_wheel(found[0].id)
	await frames(2)
	var bus := ex.campus.cars.driven
	check("she can drive that too", ex.offer().say == "Get out" and bus.kind == "coach")
	press("foot_forward", true)
	await seconds(5.0)
	press("foot_forward", false)
	check("it pulls away along the street", bus.pace() > 5.0 and bus.blow < 1.0, "%.1f m/s, blow %.1f" % [bus.pace(), bus.blow])
	await halt()
	ex._leave_wheel()
	await frames(3)
	check("and she gets out of it", ex.at == Expedition.At.FOOT and ex.place == "make")

# Every kind of car that is parked in a town: she walks up to it, it is there to be driven, and the street is without it until she
# has gone and left it alone.
func from_the_street() -> void:
	var towns := Towns.held()
	var cars := ex.campus.cars
	for kind: String in TownStreet.DRIVEN.values():
		var row := []
		for q in towns.quarters:
			if q.id != "baywick": continue
			for cell: Vector2i in q.ground:
				for found: Array in towns._cars(q, cell):
					var mid: Vector3 = (found[2] as Transform3D).origin
					# One with a street beside its door, and nothing that has been walked past already.
					if row.is_empty() and found[1] == kind and not towns.missing.has(found[0]) and towns.hard(Vector2(mid.x, mid.z)-Vector2((found[2] as Transform3D).basis.x.x, (found[2] as Transform3D).basis.x.z)*3.0): row = found
		if row.is_empty():
			check("a %s stands in Baywick" % kind, false)
			continue
		var pose: Transform3D = row[2]
		var spec: Dictionary = Motorcar.KINDS[kind]
		var name_: String = spec.name
		var spot := Vector2(pose.origin.x, pose.origin.z)
		check("the %s in the street is solid while she is far off" % name_, not cars.cars.has(row[0]) and towns.shove(spot, .3, ex.campus.ground_at(pose.origin)) != Vector2.ZERO)
		await to_town(pose*Vector3(-spec.box.x-9.0, 0, 0))
		await frames(12)
		check("near her it becomes a car", cars.cars.has(row[0]) and towns.missing.has(row[0]) and cars.cars[row[0]].kind == kind and cars.rig(row[0]) != null)
		if not cars.cars.has(row[0]): continue
		var car: Motorcar = cars.cars[row[0]]
		check("on the very spot", car.middle().distance_to(pose.origin) < .08 and absf(angle_difference(car.yaw, pose.basis.get_euler().y)) < .01, "%.3f m" % car.middle().distance_to(pose.origin))
		check("of the colour that it had", cars.rig(row[0])._tint == MotorRig.STREET % row[3], cars.rig(row[0])._tint)
		await go(ex.campus._frame.affine_inverse()*Motorpool.door(car), true)
		check("she can walk up to its door", str(ex.offer().get("say", "")) == "Drive the "+name_, "%s, %.1f m from it" % [ex.offer().get("say", ""), (ex.campus._frame*ex.motion.pos).distance_to(Motorpool.door(car))])
		var here := at_car(car)
		await go(ex.campus._frame.affine_inverse()*(car.pose()*Vector3(spec.box.x+2.0, 0, 0)), true)
		check("but not through it", absf(at_car(car).x) > spec.box.x or absf(at_car(car).y-spec.aft) > spec.box.y, "%s, then %s" % [here, at_car(car)])
		ex._take_wheel(row[0])
		await frames(3)
		check("she sits at its wheel", ex.at == Expedition.At.DRIVE and ex.seat.palm[0].distance_to((ex.seat as Motorpool.Driver).place.wheel) < 9.0)
		check("and its place is empty", towns.shove(spot, .3, ex.campus.ground_at(pose.origin)) == Vector2.ZERO)
		press("foot_left", true)
		press("foot_forward", true)
		await seconds(1.4)
		press("foot_left", false)
		await seconds(1.6)
		press("foot_forward", false)
		check("it drives off down the street", car.middle().distance_to(pose.origin) > 5.0, "%.1f m, blow %.1f" % [car.middle().distance_to(pose.origin), car.blow])
		await halt()
		var at_wheel := ex.capture()
		check("that can be saved", Expedition.error(at_wheel) == "" and at_wheel.cars.driving == row[0], Expedition.error(at_wheel))
		tap("foot_use")
		await fade()
		check("she gets out of it", ex.at == Expedition.At.FOOT and cars.driven == null)
		var out := ex.capture()
		var stood := car.at
		ex.restore(out)
		await fade()
		cars = ex.campus.cars
		check("and a loaded game has it where she left it, and none in its old place", cars.cars.has(row[0]) and cars.cars[row[0]].at.distance_to(stood) < .05 and towns.missing.has(row[0]) and cars._moved.has(row[0]), "%s" % [cars.cars.has(row[0])])
	# One she never touched goes back to the street behind her.
	var left := 0
	for id: String in cars._lent: if not cars._moved.has(id): left += 1
	await to_town(Trams.platform(Trams.line("city"), 1, 1)*Vector3(1.2, 0, 2.7))
	await frames(40)
	var still := 0
	for id: String in cars._lent: if not cars._moved.has(id) and cars.cars[id].at.distance_to(ex.campus._frame*ex.motion.pos) > Motorpool.GONE: still += 1
	check("those she left alone are the street's again", still == 0, "%d of %d" % [still, left])
	var bad := ex.capture()
	for id: String in ["nowhere:0:0:1", "baywick:0:0", "baywick:0:0:x", "baywick:0:0:1:2"]:
		var row := bad.duplicate(true)
		row.cars.moved[0].id = id
		check("no save has a car called %s" % id, Expedition.error(row) != "")
	# However many she moves, a save holds what it may.
	for q in towns.quarters:
		for cell: Vector2i in q.ground:
			for found: Array in towns._cars(q, cell):
				if cars._moved.size() < Motorpool.MOST and not cars.cars.has(found[0]): cars._borrow(found)
				if cars._moved.size() < Motorpool.MOST and not cars._moved.has(found[0]): cars._moved[found[0]] = true
	cars._borrow(towns.parked(Vector2(ex.campus._frame.origin.x, ex.campus._frame.origin.z), 4000.0).back())
	var last: String = cars._lent.keys().back()
	cars.take(last)
	check("nor more of them than it may hold", cars._moved.size() == Motorpool.MOST and cars._moved.has(last) and Motorpool.error(cars.save()) == "", "%d" % cars._moved.size())
	cars.leave()
	cars.clear()
	check("and a new day has every car in its place", towns.missing.is_empty() and not cars.cars.keys().any(func(id: String) -> bool: return Motorpool.town(id)), str(towns.missing.size()))

# What weather the clock brings by itself.
func spells() -> void:
	var first := range(0, 400).map(func(i): return Skies.due(i*Skies.SPELL+1.0))
	check("an expedition begins in fair weather", first[0] == "fair")
	check("and the clock alone says what follows", first == range(0, 400).map(func(i): return Skies.due((i+1)*Skies.SPELL-1.0)))
	for kind in Skies.ROUND: check("%s comes by itself" % kind, kind in first)
	check("it never snows by itself", "snow" not in first)

# The hour and the weather, and what each does to the place.
func skies() -> void:
	var sky := ex.campus.skies
	check("the day begins where the terrace was painted", sky.sun_way.angle_to(Campus.SUN) < .002 and absf(sky.hour()-Skies.START) < .02, "%.4f rad" % sky.sun_way.angle_to(Campus.SUN))
	check("and with nothing asked", ex.capture().sky == {"kind": "", "shift": 0.0})
	var heights := {}
	for id: String in Skies.HOURS:
		sky.ask("fair", id)
		heights[id] = rad_to_deg(sky.high)
		check("%s is when it says" % id, absf(sky.hour()-Skies.HOURS[id][1]) < .01, "%.2f h" % sky.hour())
		check("%s has a light from above" % id, ex.campus.sun_way.y > -.1 and ex.campus.sun.light_energy >= 0.0 and is_finite(ex.campus.sun.light_energy))
		check("%s is lit somehow" % id, ex.campus.sun.light_energy+ex.campus.env.ambient_light_energy > .5)
	check("the sun climbs and goes", heights.dawn < heights.morning and heights.morning < heights.noon and heights.evening < heights.noon and heights.dusk < 6.0 and heights.night < -20.0, str(heights))
	ex.motion.stand(ex.campus.ground.posts[0]*Vector3(1, 0, 1)+Vector3(1.2, 0, 0), 0.0)
	await frames(3)
	check("a lamp shines on her at night", sky.lamplight > .5 and sky._lamps.any(func(l): return l.visible and l.light_energy > .5), "%.2f" % sky.lamplight)
	sky.ask("fair", "noon")
	await frames(3)
	check("and none does at noon", sky._lamps.all(func(l): return not l.visible) and sky.lamplight == 0.0)
	for id: String in Skies.KINDS:
		sky.ask(id, "noon")
		await frames(2)
		var kept: Dictionary = ex.capture().sky
		check("%s is what is saved" % id, kept.kind == id and Skies.error(kept) == "" and ex.campus.screens.now.sky.kind == id, str(kept))
		check("%s falls when it should" % id, sky._fall.visible == (id in ["rain", "storm", "snow"]) and sky._splash.visible == (id in ["rain", "storm"]))
	sky.ask("rain", "noon")
	check("rain wets the ground at once when it is asked for", sky.wet == 1.0 and sky.puddles > .7)
	sky.asked = "clear"
	for i in 400: sky.advance(1.0, ex.motion.pos, ex.motion.pos)
	check("it dries by itself", sky.wet < .2 and sky.puddles < .2 and sky.now.rain < .01, "wet %.2f, puddles %.2f" % [sky.wet, sky.puddles])
	sky.asked = "storm"
	var struck := 0
	var most := 0.0
	for i in 3600:
		sky.advance(DT*4.0, ex.motion.pos, ex.motion.pos)
		if sky.flash == 1.0: struck += 1
		most = maxf(most, sky.wind.length())
	check("a storm comes on, with lightning and gusts", struck > 1 and most > 18.0 and most < 40.0 and sky.wet == 1.0, "%d strokes, %.0f m/s" % [struck, most])
	sky.ask("rain", "noon")
	await splashes("on the terrace")
	ex.motion.stand(Vector3(0.0, 0.0, Terrace.FIRST-1.5), 0.0)
	ex.yaw = 0.0
	await splashes("and on each step of its stair", Terrace.RISE*2.0)
	sky._patter += 3000.0
	await splashes("after an hour of rain")
	# Over the ground, over the station's floor and under its roof.
	var map: Array = ex.campus._covers.terrace
	var image: Image = (map[0] as ImageTexture).get_image()
	var over := func(x: float, z: float) -> float:
		return image.get_pixel(int((x-map[1].x)*2.0), int((z-map[1].y)*2.0)).r
	check("the terrace is open to the sky", over.call(1.6, -3.1) < -1000.0)
	check("the station keeps the rain off", over.call(DOCK.x-8.0, DOCK.z) > Crescent.LEVEL+3.0, "%.1f m" % over.call(DOCK.x-8.0, DOCK.z))
	check("and so does the train", over.call(DOCK.x, DOCK.z) > Crescent.LEVEL+2.0, "%.1f m" % over.call(DOCK.x, DOCK.z))

# Each splash is on the ground at its own spot, whatever she stands on and wherever the camera is.
func splashes(where: String, slope := 0.0) -> void:
	var low := INF
	var high := -INF
	var off := 0.0
	var n := 0
	# Until those of wherever the camera was are over.
	await seconds(.6)
	for i in 20:
		await frames(1)
		for p in ex.campus.skies.splashes():
			n += 1
			low = minf(low, p.y)
			high = maxf(high, p.y)
			off = maxf(off, absf(p.y-ex.campus.lands_at(p)))
			off = maxf(off, p.distance_to(main.pipe.model_cam.position)-24.0)
	check("the rain splashes on the ground %s" % where, n > 500 and off < .02 and high-low >= slope, "%d, %.3f m off, from %.2f to %.2f" % [n, off, low, high])

# Saved in the rain at night, and loaded in the rain at night.
func drawn_again() -> void:
	ex.campus.skies.ask("rain", "night")
	await frames(4)
	var before := ex.capture()
	ex.campus.skies.ask("clear", "noon")
	ex.restore(before)
	for i in 30: await frames(1)
	var after := ex.capture()
	check("the sky is loaded as it was saved", after.sky == before.sky and ex.campus.skies.wet == 1.0 and ex.campus.skies.dark == 1.0, "%s, then %s" % [before.sky, after.sky])
	ex.campus.skies.ask("", "natural")
	check("and it can be left to itself again", ex.capture().sky == {"kind": "", "shift": 0.0})

# Run at everything from many places for a while each: she never ends inside a wall.
func everywhere() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var walls := 0
	for row: Array in [["terrace", Rect2(-44, 17, 200, 245), 40], ["launch", Rect2(30, 62, 126, 200), 160], ["train", Rect2(152, 199, 4, 26), 24], ["make", Rect2(-300, 60, 420, 290), 50], ["trade", Rect2(-160, 60, 290, 270), 50], ["research", Rect2(-40, 96, 160, 230), 50], ["summit", Rect2(-112, 170, 90, 96), 20], ["pad-a", Rect2(-34, -96, 68, 56), 16]]:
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
	check("and many were stopped by something", walls > 30, str(walls))

# Every finish and model a place names is there, and each model fills the boxes that stop her.
func made_of() -> void:
	var table := Finishes.table()
	table.merge(MotorFinishes.OWN)
	var lost := []
	for area: String in [""]+Finishes.AREAS:
		table.merge(Finishes.table(area))
		for path in Finishes.files(area):
			if not ResourceLoader.exists(path): lost.append(path)
	for area in Finishes.AREAS:
		ex.campus.raise(area, Expedition._make(area))
		ex.campus.need(area)
	check("every file of the campus's looks is there", lost.is_empty(), str(lost))
	var there := Crescent.frame("launch")
	var sunk := []
	for x in range(-355, 55, 10):
		var off: float = ex.campus.ground_at(there*Vector3(x, 0, 184))-there.origin.y-Crescent.LEVEL
		if absf(off) > .02: sunk.append("%d m: %.2f" % [x, off])
	check("wheels find the pads' road where it is drawn, end to end", sunk.is_empty() and ex.campus.fields.has("launch"), str(sunk))
	var twice := []
	var known := Finishes.SHARED.keys()
	for area: Dictionary in Finishes.sets()+Finishes.AREAS.map(Finishes.table)+[MotorFinishes.OWN]:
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
		# A cabin is drawn only for the car she is at, and from inside it.
		if tris > (40000 if id.ends_with("_cabin") else 12000): heavy.append("%s %d" % [id, tris])
	check("and every surface of every model is a finish", lost.is_empty(), str(lost))
	check("no model is over its triangles", heavy.is_empty(), str(heavy))
	var strange := {}
	var bare := {}
	var ghost := {}
	var count := 0
	for place: String in Expedition.PLACES:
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

# Every surface that is drawn as ground: [its metres from the terrace's, its triangles, its bounds, and back].
var _nets: Array = []

func drawn(q: Vector2) -> float:
	var best := Country.held().at(q)
	for net: Array in _nets:
		# From close above, and again a hand's breadth away: a ray from afar slips between two triangles.
		for off: float in [0.0, .013]:
			var a: Vector3 = net[0]*Vector3(q.x+off, best+30.0, q.y+off)
			if not Rect2(net[2].position.x, net[2].position.z, net[2].size.x, net[2].size.z).has_point(Vector2(a.x, a.z)): continue
			var hit: Dictionary = net[1].intersect_ray(a, (net[0].basis*Vector3.DOWN).normalized())
			if hit.is_empty(): continue
			best = maxf(best, (net[3]*(hit.position as Vector3)).y)
			break
	return best

# Nothing holds her or a car up, or lets them in, but what is drawn: the triangles themselves say where that is.
func underfoot() -> void:
	for id in ["launch", "make", "trade", "research"]: ex._build_around(id)
	while not ex.campus._due.is_empty() or ex.campus._raising != null: ex.campus.attend(true)
	ex.campus.lay(Transform3D.IDENTITY, "terrace")
	for node: MeshInstance3D in ex.campus.find_children("*", "MeshInstance3D", true, false):
		var land := node.name.begins_with("Turf") or node.name.begins_with("Sand") or node.name in ["Bridge", "Headland", "Islet"]
		var up := node.get_parent()
		while up != null and up.name != "Roads": up = up.get_parent()
		var mat: Material = node.material_override if node.material_override != null else node.get_active_material(0)
		if not land and (up == null or mat == null or mat.resource_name not in ["road", "road_verge", "land", "road_deck", "road_stone", "road_runway"]): continue
		_nets.append([node.global_transform.affine_inverse(), node.mesh.generate_triangle_mesh(), node.mesh.get_aabb(), node.global_transform])
	check("ground is drawn", _nets.size() > 20, str(_nets.size()))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for id: String in ["terrace", "launch", "make", "trade", "research"]:
		ex._go_to(id)
		var own: Rect2 = Crescent.STOPS[id].own
		var to := Crescent.frame(id)
		var n := 0
		var off := 0
		var worst := ""
		for i in 1500:
			var p := Vector2(rng.randf_range(own.position.x+2.0, own.end.x-2.0), rng.randf_range(own.position.y+2.0, own.end.y-2.0))
			var home := to*Vector3(p.x, 0.0, p.y)
			if ex.ground.built(p): continue
			# Within 66 m of an area's edge she is already in the open country, and stands on its ground.
			var inside := own.grow(-66.0).has_point(p)
			var y := drawn(Vector2(home.x, home.z))
			if y < Crescent.WATER+.2: continue
			n += 1
			var gap: float = (ex.ground.height(p.x, p.y)+to.origin.y if inside else ex.campus.ground_at(home))-y
			if absf(gap) > .05:
				off += 1
				worst = "%.2f m at %s" % [gap, p]
		# What is over: the lip of the cutting that the track runs in, where nobody walks.
		check("%s: off the paths she stands on what is drawn" % id, n > 400 and off < n*.015, "%d of %d, %s" % [off, n, worst])
	_rooted()
	var roads := Roads.held()
	var under := 0
	var float_ := 0
	var where := ""
	var s := 0.0
	while s < roads.way.length:
		for side: float in [-5.0, -1.8, 1.8, 5.0]:
			var p := roads.pose(s, side).origin
			# Its two ends lie under the paving they run into.
			if s < 60.0 and ex.campus.parks.launch.built(Vector2((Crescent.frame("launch").affine_inverse()*p).x, (Crescent.frame("launch").affine_inverse()*p).z)) or ex.campus.ground.built(Vector2(p.x, p.z)): continue
			var land := maxf(Country.held().at(Vector2(p.x, p.z)), ex.campus._about(Vector2(p.x, p.z)))
			for id: String in ex.campus.fields:
				var field: Campus.Field = ex.campus.fields[id]
				var q := Crescent.frame(id).affine_inverse()*p
				if field.rect.has_point(Vector2(q.x, q.z)): land = maxf(land, Crescent.frame(id).origin.y+field.at(Vector2(q.x, q.z)))
			if land > roads.near(Vector2(p.x, p.z)).y-(.02 if absf(side) > Roads.HALF else 0.0):
				under += 1
				where = "%d m along" % s
		var wheel := roads.pose(s, 1.8).origin
		# A station's crossing is paving, not road.
		if ex.campus._yonder.any(func(row): return row[2].built(Vector2((row[0]*wheel).x, (row[0]*wheel).z))): pass
		elif absf(ex.campus.ground_at(wheel)-drawn(Vector2(wheel.x, wheel.z))) > .05: float_ += 1
		s += 4.0 if minf(s, roads.way.length-s) < 300.0 else 40.0
	check("the land is nowhere over the road", under == 0, "%d places, %s" % [under, where])
	check("a wheel stands on the road that is drawn", float_ < 4, "%d places" % float_)

# Every tree of every wood: on bare ground, with its foot in it and no deeper, and in the way of her and of a car.
func _rooted() -> void:
	var campus := ex.campus
	var sort := campus._finish("green_far")
	var tally := {"trees": 0, "laid on": [], "off the ground": [], "walked through": []}
	for node: MultiMeshInstance3D in campus.find_children("*", "MultiMeshInstance3D", true, false):
		if node.material_override != sort: continue
		# Those set out by hand stand in paving and beds, and have blocks of their own.
		var by_hand: bool = node.get_parent().name.begins_with("Trees")
		var b := node.multimesh.buffer
		for o in range(0, b.size(), 20):
			var at: Vector3 = campus._frame*campus.global_transform.affine_inverse()*node.global_transform*Vector3(b[o+3], b[o+7], b[o+11])
			var shrub: bool = int(b[o+16]) in Garden.KINDS.shrub_a.cells
			tally.trees += 1
			var road := Roads.held().near(Vector2(at.x, at.z))
			# A town's stand along its streets, on the pavement.
			if node.get_parent() is TownView:
				if indoors(at) > 0.0 or Trams.clear(Towns.flat(at)) < .5: tally["laid on"].append(at)
			elif campus.hard_at(at) and not by_hand or not road.is_empty() and absf(road.off) < Roads.VERGE: tally["laid on"].append(at)
			var foot: float = at.y-campus.ground_at(at)
			if not by_hand and (foot > .13 or foot < (-.7 if shrub else -.4)): tally["off the ground"].append([at, foot])
			# In a raised bed the whole bed stops them.
			if not shrub and campus.cars.walls(at+Vector3(.1, 0, 0), .3, at.y-(.4 if by_hand else 0.0), 1.5) == Vector2.ZERO: tally["walked through"].append(at)
	check("woods grow all over the island", tally.trees > 15000, str(tally.trees))
	for what: String in ["laid on", "off the ground", "walked through"]:
		check("no tree is %s" % what, tally[what].is_empty(), "%d, %s" % [tally[what].size(), tally[what].slice(0, 3)])

# Down the bank west of the terrace, and out of an area into the country and back, all on foot.
func over_the_grass() -> void:
	ex._go_to("terrace")
	ex.motion.move_to(ex.ground)
	ex.motion.stand(Vector3(-24, 0, 6), -PI*.5)
	await frames(20)
	check("she walks out on to the shore bank", await go(Vector3(-46, 0, 2)), str(ex.motion.pos))
	var feet := ex.motion.feet.map(func(f): return absf(f.anchor.origin.y-drawn(Vector2(f.anchor.origin.x, f.anchor.origin.z))))
	check("with her boots on it", feet.max() < .04 and ex.motion.pos.y < -.3, "%s, %.2f m" % [feet, ex.motion.pos.y])
	var data := ex.capture()
	check("a save of her there is sound", Expedition.error(data) == "", Expedition.error(data))
	ex._go_to("launch")
	ex.motion.move_to(ex.ground)
	var own: Rect2 = Crescent.STOPS.launch.own
	ex.motion.stand(Vector3(own.position.x+80.0, 0, 60), -PI*.5)
	await frames(20)
	var last := here()*ex.motion.pos
	var jump := 0.0
	var slowest := INF
	var been := {}
	for way: float in [-1.0, 1.0]:
		press("foot_forward", true)
		press("foot_run", true)
		for i in 60*(14 if way < 0.0 else 26):
			ex.yaw = atan2(way*(here().affine_inverse().basis*Crescent.frame("launch").basis.x).x, way*(here().affine_inverse().basis*Crescent.frame("launch").basis.x).z)
			ex._idle = 0.0
			await frames(1)
			var now := here()*ex.motion.pos
			jump = maxf(jump, last.distance_to(now))
			last = now
			if i > 200: slowest = minf(slowest, ex.motion.speed)
			been[ex.place] = true
			if way > 0.0 and ex.place == "launch" and i > 300: break
	press("foot_forward", false)
	press("foot_run", false)
	check("she runs out of Launch into the country and back", been.has(Expedition.ROAD) and ex.place == "launch", "%s, %s" % [been.keys(), ex.place])
	check("without a jump or a pause where one becomes the other", jump < .13 and slowest > 5.0, "%.2f m, %.1f m/s" % [jump, slowest])

# Straight at slopes of every steepness: she climbs what she can and stands before the rest, with her legs still.
func uphill() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var up := 0
	var stood := 0
	var marching := []
	var steepest := 0.0
	var steepest_at := ""
	for id: String in ["terrace", "research", "trade"]:
		ex._go_to(id)
		ex.motion.move_to(ex.ground)
		var own: Rect2 = (Crescent.STOPS[id].own as Rect2).grow(-75.0)
		var tried := 0
		for i in 6000:
			var p := Vector2(rng.randf_range(own.position.x, own.end.x), rng.randf_range(own.position.y, own.end.y))
			if ex.ground.built(p): continue
			var h := func(q: Vector2) -> float: return ex.ground.height(q.x, q.y)
			var slope := Vector2(h.call(p+Vector2(.5, 0))-h.call(p-Vector2(.5, 0)), h.call(p+Vector2(0, .5))-h.call(p-Vector2(0, .5)))
			# A few that she can walk up, and as many as there are that she cannot.
			if slope.length() < (.45 if tried < 12 else .7) or slope.length() > 1.6: continue
			var way := slope.normalized()
			var from := p-way*5.0
			if ex.ground.built(from) or not ex.ground.standable(Vector3(from.x, 0, from.y)): continue
			tried += 1
			ex.motion.stand(Vector3(from.x, 0, from.y), atan2(way.x, way.y))
			var wish := Vector3(way.x, 0, way.y)
			var feet := []
			var last := Vector3.ZERO
			for k in 420:
				var was := ex.motion.pos
				ex.motion.advance(1.0/60.0, wish, Explorer.Motion.DASH, false, false, false)
				var on := Vector2(ex.motion.pos.x-was.x, ex.motion.pos.z-was.z)
				if on.length() > .004 and not ex.ground.built(Vector2(was.x, was.z)):
					var ahead := on.normalized()*.4
					var rise: float = (h.call(Vector2(was.x, was.z)+ahead)-h.call(Vector2(was.x, was.z)))/.4
					if rise > steepest:
						steepest = rise
						steepest_at = "%s %s to %s" % [id, was, ahead]
				if k == 300: last = ex.motion.pos
				if k == 372: feet = ex.motion.feet.map(func(f): return f.sole.origin)
			if ex.motion.pos.distance_to(last) > .05: up += 1
			else:
				stood += 1
				var moved: float = maxf(feet[0].distance_to(ex.motion.feet[0].sole.origin), feet[1].distance_to(ex.motion.feet[1].sole.origin))
				if moved > .02 or not ex.motion.settled: marching.append("%s %s %.2f" % [id, p.snappedf(.1), moved])
			if tried > 40: break
	check("she goes up what is not too steep and stands before what is", up > 15 and stood > 8, "%d up, %d stood" % [up, stood])
	check("never up more than 32 degrees or so", steepest < .72, "%.0f deg, %s" % [rad_to_deg(atan(steepest)), steepest_at])
	check("and her legs are still where she cannot go on", marching.is_empty(), "%d, %s" % [marching.size(), marching.slice(0, 5)])

# Straight at a tree, she stands before it and does not tread on the spot.
func at_the_trees() -> void:
	ex._go_to("terrace")
	ex.motion.move_to(ex.ground)
	var tried := 0
	var stood := 0
	var wrong := []
	for key: Vector2i in ex.campus.cars._trunks:
		for t: Vector3 in ex.campus.cars._trunks[key]:
			var way := Vector2.from_angle(tried*1.7)
			var from := Vector2(t.x, t.y)-way*3.0
			if not Crescent.STOPS.terrace.own.grow(-20.0).has_point(from) or ex.ground.built(from) or not ex.ground.standable(Vector3(from.x, 0, from.y)): continue
			# On ground level enough that the tree is all there is to stop her.
			if absf(ex.ground.height(from.x, from.y)-ex.ground.height(t.x, t.y)) > .6: continue
			ex.motion.stand(Vector3(from.x, 0, from.y), atan2(way.x, way.y))
			var least := INF
			for k in 260:
				ex.motion.advance(1.0/60.0, Vector3(way.x, 0, way.y), Explorer.Motion.DASH, false, false, false)
				least = minf(least, Vector2(ex.motion.pos.x-t.x, ex.motion.pos.z-t.y).length()-t.z)
			var gone := (Vector2(ex.motion.pos.x, ex.motion.pos.z)-from).dot(way)
			tried += 1
			stood += int(ex.motion.settled)
			# Where the ground or another tree turns her aside she goes round it.
			var round_it := gone > 3.0 and ex.motion.speed > 1.0
			if least < Precinct.BODY-.03 or not round_it and (ex.motion.speed > .02 or not ex.motion.settled): wrong.append("%s went %.1f at %.2f, %.2f off" % [Vector2(t.x, t.y).snappedf(.1), gone, ex.motion.speed, least])
			break
		if tried >= 40: break
	check("she stands before a tree she walks at", stood >= 30 and wrong.is_empty(), "%d wrong, %d of %d stood, %s" % [wrong.size(), stood, tried, wrong.slice(0, 5)])

func runs() -> void:
	ex._go_to("launch")
	ex.motion.move_to(ex.ground)
	ex.motion.stand(Vector3(-40, 0, 60), 0.0)
	press("foot_forward", true)
	press("foot_run", true)
	ex.yaw = 0.0
	await seconds(3.0)
	var fast := ex.motion.speed
	press("foot_forward", false)
	press("foot_run", false)
	var from := ex.motion.pos
	await seconds(2.0)
	check("she runs as one does with room to", fast > 5.4 and fast < 5.8, "%.2f m/s" % fast)
	check("and stops within a few steps", ex.motion.speed < .05 and ex.motion.pos.distance_to(from) < 5.0, "%.2f m/s, %.1f m" % [ex.motion.speed, ex.motion.pos.distance_to(from)])

# Up and down again from one press of the jump key: [how high, m, how long off the ground, s, and how far].
func hop(before := 0.0) -> Array:
	await seconds(before)
	var from := ex.motion.pos
	var high := 0.0
	var off := 0
	tap("foot_jump")
	for i in 90:
		await frames(1)
		if not ex.motion.feet[0].planted and not ex.motion.feet[1].planted and ex.motion.jump >= 0.0: off += 1
		high = maxf(high, ex.motion.pos.y-from.y)
	return [high, off*DT, Vector2(ex.motion.pos.x-from.x, ex.motion.pos.z-from.z).length()]

func jumps() -> void:
	ex._go_to("launch")
	ex.motion.move_to(ex.ground)
	ex.motion.stand(Vector3(-40, 0, 60), 0.0)
	ex.yaw = 0.0
	await seconds(.5)
	var up := await hop()
	check("Space jumps, and does not stop the clock", up[0] > .5 and up[0] < .65 and up[1] > .6 and up[1] < .75 and not main.state.paused, str(up))
	check("and she lands where she stood", up[2] < .02 and ex.motion.jump < 0.0 and ex.motion.feet.all(func(f): return f.planted), str(up))
	press("foot_forward", true)
	press("foot_run", true)
	up = await hop(2.0)
	check("on the run it carries her on", up[0] > .4 and up[2] > 6.5 and ex.motion.speed > 5.0, "%s, %.1f m/s" % [up, ex.motion.speed])
	press("foot_forward", false)
	press("foot_run", false)
	await seconds(1.5)
	# Off one place's ground and down on the next one's.
	var own: Rect2 = Crescent.STOPS.launch.own
	ex.motion.stand(Vector3(own.position.x+76.0, 0, 60), -PI*.5)
	ex.yaw = -PI*.5
	press("foot_forward", true)
	press("foot_run", true)
	var last := here()*ex.motion.pos
	var leap := 0.0
	var aloft := false
	for i in 60*5:
		if ex.motion.jump < 0.0: tap("foot_jump")
		var was := ex.place
		await frames(1)
		if ex.place != was: aloft = ex.motion.jump >= 0.0
		var now := here()*ex.motion.pos
		leap = maxf(leap, last.distance_to(now))
		last = now
	press("foot_forward", false)
	press("foot_run", false)
	check("a jump goes on over an area's edge", aloft and ex.place == Expedition.ROAD and leap < .14, "%s, %s, %.2f m" % [aloft, ex.place, leap])
	await seconds(2.0)
	tap("foot_crouch")
	await seconds(.5)
	tap("foot_jump")
	await seconds(.5)
	check("crouched, Space stands her up", not ex.low and ex.motion.jump < 0.0)
	main.state.paused = true
	tap("foot_jump")
	check("and it never leaves her stopped", not main.state.paused)
	main.hud.set_settings_open(true)
	var clock := ex.clock
	await seconds(.5)
	check("the island waits while Settings is open", ex.clock == clock)
	main.hud.set_settings_open(false)
	ex._go_to("launch")
	ex.motion.move_to(ex.ground)
	ex._take_wheel("launch:0")
	for action: String in ["foot_crouch", "foot_jump"]:
		tap(action)
		await frames(2)
		check("%s is the handbrake from the moment it goes down" % OS.get_keycode_string(int(main.controls.bindings[action][0])), ex.campus.cars.driven.hand and not main.state.paused)
		press(action, false)
		await frames(2)
		check("and lets go", not ex.campus.cars.driven.hand)
	ex.campus.cars.leave()
	ex.she.show_head(true)
	ex.at = Expedition.At.FOOT

# A car that leaves the road goes on over the grass, and gets back up on to the road from a standstill.
func off_the_road() -> void:
	var cars := ex.campus.cars
	var roads := Roads.held()
	for kind: String in Motorcar.KINDS:
		var went := 0
		var back := 0
		var tried := 0
		var bad := ""
		for k in 60:
			if tried == 8: break
			var s := 1300.0+700.0*k
			var side := -1.0 if k%2 else 1.0
			var over := roads.pose(s, side*24.0).origin
			if roads.bridge(s) or ex.campus.area_at(over) != "" or ex.campus.ground_at(over) < Crescent.WATER+.8 or cars.walls(over, 6.0, ex.campus.ground_at(over), 2.0) != Vector2.ZERO: continue
			tried += 1
			var pose := roads.pose(s, side*1.8)
			var car := Motorcar.new("x:0", kind, pose.origin, pose.basis.get_euler().y-side*PI*.45)
			car.settle(ex.campus.ground_at)
			car.hand = false
			car.ahead = 1.0
			for i in 4*120: car.step(1.0/120.0, ex.campus.ground_at, cars.soil, func(_a, _b, _c, _d): return Vector2.ZERO)
			var far: float = absf(roads.near(Vector2(car.at.x, car.at.z)).get("off", 99.0))
			if far > 9.0 and car.velocity.length() > 3.0: went += 1
			car = Motorcar.new("x:0", kind, over, pose.basis.get_euler().y+side*PI*.5)
			car.settle(ex.campus.ground_at)
			car.hand = false
			car.ahead = 1.0
			for i in 12*120:
				car.step(1.0/120.0, ex.campus.ground_at, cars.soil, cars.walls)
				if absf(roads.near(Vector2(car.at.x, car.at.z)).get("off", 99.0)) < 3.0:
					back += 1
					break
				if i == 12*120-1: bad += " %d" % s
		var name_: String = "the "+Motorcar.KINDS[kind].name
		check("%s goes on off the road" % name_, tried == 8 and went == 8, "%d of %d" % [went, tried])
		check("%s gets back on to it" % name_, back == 8, "%d of %d, not at%s" % [back, tried, bad])

# Beneath the guideway where it stands high enough, with the view from behind kept out of it.
func under_the_line() -> void:
	var roads := Roads.held()
	var line := roads.line
	var tried := 0
	var inside := 0
	var leap := 0.0
	var leapt_at := ""
	var over := 0
	for i in range(0, line.points.size(), 13):
		if tried == 5: break
		var a := line.points[i]
		var beam := line.near(a)
		var foot := Vector3(a.x, 0.0, a.y)
		var land := ex.campus.ground_at(foot)
		var right := Vector3(beam.right.x, 0.0, beam.right.y)
		if beam.y-land < 2.2 or beam.y-land > 4.2 or land < Crescent.WATER+1.0 or ex.campus.area_at(foot) != "": continue
		if range(-3, 4).any(func(k: int) -> bool: return ex.campus.cars.walls(foot+right*7.0*k, 1.6, land, 1.5) != Vector2.ZERO): continue
		tried += 1
		ex._take_wheel("make:1")
		var car := ex.campus.cars.driven
		car.at = foot-right*20.0
		car.yaw = atan2(-right.x, -right.z)
		car.settle(ex.campus.ground_at)
		car.velocity = right*9.0
		ex._trail = car.yaw+PI
		ex._follow_car(0.0)
		ex._face_road(true)
		var last := Vector3.INF
		for k in 60*5:
			await frames(1)
			var eye: Vector3 = here()*main.pipe.model_cam.position
			var at := line.near(Vector2(eye.x, eye.z))
			if not at.is_empty() and absf(at.off) < Roads.BEAM and eye.y > at.y and eye.y < at.y+Roads.DEEP: inside += 1
			var off := eye-car.at
			if last != Vector3.INF and off.distance_to(last) > leap:
				leap = off.distance_to(last)
				leapt_at = "frame %d at %s, from %s to %s, car at %.1f m/s" % [k, Crescent.map(car.at), last.snappedf(.01), off.snappedf(.01), car.pace()]
			last = off
		if (car.at-foot).dot(right) > 8.0: over += 1
		ex.campus.cars.leave()
		ex.she.show_head(true)
		ex.at = Expedition.At.FOOT
	check("a car goes through under the line", tried == 5 and over == 5, "%d of %d" % [over, tried])
	check("the view from behind it stays out of the beam", inside == 0, "%d frames" % inside)
	check("and does not leap as it passes under", leap < .35, "%.2f m in a frame, %s" % [leap, leapt_at])

# The rocket road ends at the stone foot of each pad.
func at_the_pads() -> void:
	var cars := ex.campus.cars
	var met := 0
	var into := 0
	for id: String in Crescent.PADS:
		var middle := Crescent.at(Crescent.PADS[id].at.x, Crescent.PADS[id].at.y)
		var best := []
		for row: Array in Roads.held().rockets:
			var end: Vector2 = row[0].points[-1]
			if best.is_empty() or end.distance_to(Vector2(middle.x, middle.z)) < best[0]: best = [end.distance_to(Vector2(middle.x, middle.z)), row[0]]
		var way: Crescent.Way = best[1]
		var a := way.place(way.length-260.0)
		var b := way.place(way.length-250.0)
		var car := Motorcar.new("x:0", "motor", Vector3(a.x, 0.0, a.z), atan2(a.x-b.x, a.z-b.z))
		car.settle(ex.campus.ground_at)
		car.hand = false
		car.ahead = 1.0
		var least := INF
		for i in 30*120:
			car.step(1.0/120.0, ex.campus.ground_at, cars.soil, cars.walls)
			least = minf(least, maxf(absf(car.at.x-middle.x), absf(car.at.z-middle.z)))
		if least < Roads.PAD+4.0: met += 1
		if least < Roads.PAD: into += 1
	check("a pad's foot stops a car", met == 3 and into == 0, "%d met it, %d inside" % [met, into])

func the_map() -> void:
	var map: IslandMap = ex.panel.map
	map.follow(0.0)
	check("a map of what is round her is in the corner", map.visible and not map.wide and map.size.x < 240.0)
	var home := here()*ex.motion.pos
	check("she is in the middle of it", (map._world.transform*Vector2(home.x, home.z)).distance_to(Vector2(IslandMap.SMALL*.5, IslandMap.SMALL*.58)) < .5)
	tap("foot_map")
	map.follow(0.0)
	check("M opens the whole island", map.wide and Rect2(Vector2.ZERO, map.size).encloses(Rect2(map._world.transform*Vector2(home.x, home.z), Vector2.ZERO)))
	for id: String in Crescent.STOPS:
		var at := map._world.transform*Vector2(Crescent.stand(id).origin.x, Crescent.stand(id).origin.z)
		check("with %s on it" % Crescent.STOPS[id].name, Rect2(Vector2.ZERO, map.size).has_point(at), str(at))
	var north := map._world.transform.basis_xform(Vector2(Crescent.bearing(0.0).x, Crescent.bearing(0.0).z)).normalized()
	check("north up", north.distance_to(Vector2.UP) < 1e-3, str(north))
	var under := Vector2(300, 200)
	var was := map._world.transform.affine_inverse()*under
	map.zoom(.5, under)
	map.follow(0.0)
	check("it zooms on what is pointed at", (map._world.transform*was).distance_to(under) < .5, str(map._world.transform*was))
	tap("foot_map")
	check("and M shuts it", not map.wide)
	for id: String in IslandMap.NAMES: for row: Array in IslandMap.NAMES[id]:
		check("%s names what is on its ground" % id, (Crescent.SIGHTS.summit.own if id == "summit" else Crescent.STOPS[id].own as Rect2).has_point(Vector2(row[1], row[2])), str(row))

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

# THE TOWNS

# What is planned: every building on dry and nearly level ground, clear of what runs through the country and of the next one, and the
# streets that are painted the same as those that are walked.
# Nothing that stands in a street, a garden or a square and has a box lets her through it.
func solid() -> void:
	var towns := Towns.held()
	var open := {}
	var kinds := {}
	for q in towns.quarters:
		for cell: Vector2i in q.ground:
			for lot in towns.things(q, cell):
				var shape := TownKit.model(lot.id)
				if shape.solids.is_empty() or kinds.get(lot.id, 0) >= 60: continue
				kinds[lot.id] = kinds.get(lot.id, 0)+1
				var mid := lot.pose(q)*(shape.solids[0] as AABB).get_center()
				if towns.shove(Vector2(mid.x, mid.z), .26, Country.held().at(Vector2(mid.x, mid.z))) == Vector2.ZERO: open[lot.id] = open.get(lot.id, 0)+1
	for id: String in ["bin", "bench", "boat", "car_a", "car_b", "car_c"]: check("a %s stops her" % id, kinds.get(id, 0) > 0 and not open.has(id), "%d tried" % kinds.get(id, 0))
	check("and so does whatever else stands about", open.is_empty() and kinds.size() > 30, "%d kinds, open: %s" % [kinds.size(), open])

func streets() -> void:
	var towns := Towns.held()
	var roads := Roads.held()
	var many := 0
	var steep := 0.0
	var steepest := ""
	var wet := 0
	var near := [INF, ""]
	var over := 0
	var on_line := 0
	var in_road := 0
	for q in towns.quarters:
		for cell: Vector2i in q.ground:
			var boxes: Array[Rect2] = []
			for lot in towns.lots(q, cell):
				many += 1
				var shape := TownKit.model(lot.id)
				var to := lot.pose(q)
				var whole := Rect2()
				var lo := INF
				var hi := -INF
				for b in shape.solids:
					if b.position.y > 2.0: continue
					var r := Rect2(b.position.x, b.position.z, b.size.x, b.size.z)
					whole = r if whole.size == Vector2.ZERO else whole.merge(r)
				for corner: Vector2 in [whole.position, whole.end, Vector2(whole.position.x, whole.end.y), Vector2(whole.end.x, whole.position.y)]:
					var p := to*Vector3(corner.x, 0, corner.y)
					var at := Vector2(p.x, p.z)
					var y := Country.held().at(at)
					lo = minf(lo, y)
					hi = maxf(hi, y)
					if y < Crescent.WATER+.6 and lot.id != "power": wet += 1
					var gap := minf(roads.clear(at), Trams.clear(at))
					if gap < near[0]: near = [gap, "%s %s in %s" % [lot.id, cell, q.id]]
					if gap < 0.0: on_line += 1
				# The large works are on ground of their own, which is level.
				if hi-lo > steep and whole.get_area() < 4000.0:
					steep = hi-lo
					steepest = "%s %s in %s" % [lot.id, cell, q.id]
				var there := Rect2(q.to(Vector2((to*Vector3(whole.position.x, 0, whole.position.y)).x, (to*Vector3(whole.position.x, 0, whole.position.y)).z)), Vector2.ZERO)
				for corner: Vector2 in [whole.end, Vector2(whole.position.x, whole.end.y), Vector2(whole.end.x, whole.position.y)]:
					var p := to*Vector3(corner.x, 0, corner.y)
					there = there.expand(q.to(Vector2(p.x, p.z)))
				for other in boxes: if other.grow(-.06).intersects(there): over += 1
				boxes.append(there)
		if q.streets == Towns.STREETS:
			for cell: Vector2i in q.ground:
				for row: Array in towns.trees(q, cell): if Towns._gap(q, row[1]) > 3.4: in_road += 1
	check("no tree of a town stands in its carriageway", in_road == 0, str(in_road))
	check("the towns are built", many > 11000 and many < 14000, str(many))
	check("no building stands on a road, the line, a runway or a tramway", on_line == 0, "%.1f m, %s" % near)
	check("no building stands in the water", wet == 0, str(wet))
	check("no building stands in another", over == 0, str(over))
	check("every house stands on ground that is nearly level", steep < 4.6, "%.2f m under %s" % [steep, steepest])
	# The picture the ground is painted from.
	var told := towns.picture()
	var country := Country.held()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var wrong := 0
	var tried_ := 0
	for i in 6000:
		var q: Towns.Quarter = towns.quarters[rng.randi()%towns.quarters.size()]
		var p := q.at+Vector2.from_angle(rng.randf()*TAU)*q.reach*sqrt(rng.randf())
		var g := country.into*Vector3(p.x, 0, p.y)
		var pixel := Vector2i((Vector2(g.x, -g.z)/Towns.FINE).floor())
		if pixel.x < 0 or pixel.y < 0 or pixel.x >= told.index.get_width() or pixel.y >= told.index.get_height(): continue
		var which := roundi(told.index.get_pixelv(pixel).r*255.0)-1
		var on := towns.near(p, 0.0)
		if on == null: continue
		tried_ += 1
		if which < 0:
			wrong += 1
			continue
		var from: Vector4 = told.from[which]
		var kind: Vector4 = told.kind[which]
		var cell := on.cell(p)
		var at := cell-Vector2i(int(from.z), int(from.w))
		var ground := 0
		if at.x >= 0 and at.y >= 0 and at.x < int(kind.z) and at.y < int(kind.w): ground = roundi(told.blocks.get_pixel(int(from.x)+at.x, int(from.y)+at.y).r*255.0)
		if towns.quarters[which] != on or ground != on.ground.get(cell, 0): wrong += 1
	check("the streets are painted where they are walked", tried_ > 1500 and wrong <= tried_/200, "%d of %d differ" % [wrong, tried_])

# From far off a building is a box or two. They stand where the model does and as high, or it would jump as she came near.
func far_off() -> void:
	var bad := []
	for id: String in TownKit.names():
		var shape := TownKit.model(id)
		if id == "turbine" or shape.points.is_empty(): continue
		var all := AABB()
		for row: Array in shape.masses:
			var b: AABB = row[0]
			b.size.y += float(row[1])
			all = b if all.size == Vector3.ZERO else all.merge(b)
		# Of what is taller than she is. A yard's wall is not missed either.
		var real := AABB()
		for p in shape.points: if p.y > 2.6: real = AABB(p, Vector3.ZERO) if real.size == Vector3.ZERO and real.position == Vector3.ZERO else real.expand(p)
		var off := maxf(absf(all.position.x-real.position.x), absf(all.end.x-real.end.x))
		off = maxf(off, maxf(absf(all.position.z-real.position.z), absf(all.end.z-real.end.z)))
		# A chimney or a mast is not missed.
		if real.get_volume() < 60000.0: off = maxf(off, real.end.y-all.end.y-3.2)
		if off > 3.0 and id not in ["museum", "power", "moon", "mars", "bandstand", "fountain", "goals"]: bad.append("%s %.1f" % [id, off])
	check("a building is as large from far off", bad.is_empty(), str(bad))

# Near by a building is a model (model_sources/campus/town_kit.py) in the place of its plain solids. It fills the same box, what she would walk
# into is where the solids stop her, and it keeps to its budget of triangles, in full and in the lighter one.
const LARGE: Array[String] = ["quad", "library", "great_hall", "union", "museum", "power", "concert", "hotel", "hospital", "school", "moon", "mars", "tower_a", "tower_b", "tower_c", "tower_d", "farmhouse", "market"]
func near_by() -> void:
	var out := []
	var loose := []
	var bare := []
	var heavy := []
	var none := []
	for id: String in TownKit.names():
		var shape := TownKit.model(id)
		if not ResourceLoader.exists(TownKit.NEAR+id+".glb"):
			none.append(id)
			continue
		var scene: Node = (load(TownKit.NEAR+id+".glb") as PackedScene).instantiate()
		var thing := shape.points.is_empty()
		for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			var full := str(node.name).begins_with("near")
			var points := PackedVector3Array()
			var corners := 0
			for i in node.mesh.get_surface_count():
				var rows: Array = node.mesh.surface_get_arrays(i)
				points.append_array(rows[Mesh.ARRAY_VERTEX])
				corners += (rows[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
			var most: int = (90000 if full else 26000) if id in LARGE or id.begins_with("tower_") else ((8000 if full else 1300) if thing else (16000 if full else 3300))
			if corners/3 > most: heavy.append("%s %s %d of %d" % [id, "near" if full else "mid", corners/3, most])
			if not full: continue
			var box := shape.bounds()
			var real := node.mesh.get_aabb()
			var off := maxf(maxf(maxf(box.position.x-real.position.x, real.end.x-box.end.x), maxf(box.position.z-real.position.z, real.end.z-box.end.z)), real.end.y-box.end.y-1.2)
			if off > (.45 if thing else 1.4): out.append("%s %.2f" % [id, off])
			# At the height that she walks into things.
			var astray := 0
			var worst := 0.0
			for p in points:
				if p.y < .35 or p.y > 1.7: continue
				var away := INF
				for b in shape.solids: if b.position.y < p.y+.1 and b.end.y > p.y-.35: away = minf(away, Vector2(p.x, p.z).distance_to(Vector2(clampf(p.x, b.position.x, b.end.x), clampf(p.z, b.position.z, b.end.z))))
				if away > .28:
					astray += 1
					worst = maxf(worst, minf(away, 99.0))
			if astray > 0: loose.append("%s %d corners, %.2f m" % [id, astray, worst])
			for b in shape.solids:
				if b.position.y > .4 or b.end.y < 1.0 or minf(b.size.x, b.size.z) < .3: continue
				var inside := AABB()
				for p in points:
					if p.y < b.end.y+.4 and p.x > b.position.x-.4 and p.x < b.end.x+.4 and p.z > b.position.z-.4 and p.z < b.end.z+.4:
						inside = AABB(p, Vector3.ZERO) if inside.size == Vector3.ZERO and inside.position == Vector3.ZERO else inside.expand(p)
				if inside.size.x < b.size.x*.8-.2 or inside.size.z < b.size.z*.8-.2: bare.append("%s %s" % [id, b])
		scene.free()
	check("every building has its near model", none.is_empty(), str(none))
	check("a near model fills the box of the plain one", out.is_empty(), str(out))
	check("what she would walk into in a near model stops her", loose.is_empty(), str(loose))
	check("what stops her shows in the near model", bare.is_empty(), str(bare.slice(0, 12)))
	check("near models keep to their budgets", heavy.is_empty(), str(heavy))

func to_town(home: Vector3) -> void:
	ex.trip = null
	ex.outside = false
	ex._round_about(home)
	ex.place = "road"
	ex._lay_road(home)
	while not ex.campus._due.is_empty() or ex.campus._raising != null:
		ex.campus.attend(true)
		await get_tree().process_frame
	ex.motion.move_to(ex.ground)
	ex.motion.stand(ex.campus._frame.affine_inverse()*home, 0.0)

# She runs down a street of near models, which are chosen anew every few metres, and no frame waits for it.
func without_a_hitch() -> void:
	var towns := Towns.held()
	for id: String in ["oldtown", "southbeach", "downtown"]:
		var q: Towns.Quarter = null
		for one in towns.quarters: if one.id == id: q = one
		var cells := q.ground.keys().filter(func(c: Vector2i) -> bool: return not towns.lots(q, c).is_empty())
		var to := (towns.lots(q, cells[cells.size()/2])[0] as Towns.Lot).pose(q)
		await to_town(to*Vector3(0, 0, 4))
		var spent := PackedFloat32Array()
		for i in 30:
			var began := Time.get_ticks_usec()
			for view in ex.campus.towns: view._draw_near(to*Vector3(7.0*i, 1.6, 4))
			spent.append((Time.get_ticks_usec()-began)/1000.0)
		spent.sort()
		check("the near models of %s are chosen within a frame" % id, spent[28] < 6.0, "%.1f ms, %.1f at most" % [spent[15], spent[29]])

# In the rain the towns' roofs keep it off: the museum's hall, an arcade and a tram stop, and not the street beside them.
func out_of_the_rain() -> void:
	var towns := Towns.held()
	var pose := func(which: String, id: String) -> Transform3D:
		for q in towns.quarters:
			if q.id != which: continue
			for cell: Vector2i in q.ground:
				for lot in towns.lots(q, cell): if lot.id == id: return lot.pose(q)
		return Transform3D.IDENTITY
	var museum: Transform3D = pose.call("museum", "hall_roof")
	var shop: Transform3D = pose.call("oldtown", "shop_3")
	var stop := Trams.platform(Trams.lines()[0], 1, 1)
	ex.campus.skies.ask("rain", "noon")
	for row: Array in [["the museum's hall", museum*Vector3(0, 0, TownSights.MIDDLE), museum*Vector3(0, 0, 12)], ["an arcade", shop*Vector3(0, 0, -1.2), shop*Vector3(0, 0, 5)], ["a tram stop's shelter", stop*Vector3(1.4, 0, 0), stop*Vector3(1.4, 0, 14)]]:
		await to_town(row[2])
		await frames(2)
		var map := ex.campus._shed.get_image()
		var at: Vector4 = ex.campus._shed_map
		var top := func(home: Vector3) -> float:
			var p := ex.campus._frame.affine_inverse()*home
			return map.get_pixel(int((p.x-at.x)*2.0), int((p.z-at.y)*2.0)).r-p.y
		check("%s keeps the rain off" % row[0], top.call(row[1]) > 1.9 and top.call(row[1]) < 40.0, "%.1f m over" % top.call(row[1]))
		check("and beside it there is none", top.call(row[2]) < -100.0, "%.1f m" % top.call(row[2]))
	# She walks through a town in the rain, and this is done again every fourteen metres.
	var home := shop*Vector3(0, 0, 5)
	var took := Time.get_ticks_usec()
	for i in 8:
		ex.campus._shed_at = Vector3.INF
		ex.campus.shelter(home)
	check("which takes no time to speak of", Time.get_ticks_usec()-took < 8*12000, "%.1f ms" % ((Time.get_ticks_usec()-took)/8000.0))
	ex.campus.skies.ask("", "natural")

var _lots := {}
# What stands at a point of the island: how deep it is inside of a building that begins on the ground.
func indoors(home: Vector3) -> float:
	var deep := 0.0
	var at := Vector2(home.x, home.z)
	var q := Towns.held().near(at, 40.0)
	if q == null: return 0.0
	for x in 3:
		for y in 3:
			var cell := q.cell(at)+Vector2i(x-1, y-1)
			if not q.ground.has(cell): continue
			if not _lots.has([q.id, cell]): _lots[[q.id, cell]] = Towns.held().lots(q, cell).map(func(lot: Towns.Lot) -> Array: return [lot.pose(q).affine_inverse(), TownKit.model(lot.id).solids])
			for lot: Array in _lots[[q.id, cell]]:
				var p: Vector3 = lot[0]*home
				if absf(p.x) > 80.0 or absf(p.z) > 110.0: continue
				for b: AABB in lot[1]:
					if b.position.y > 1.2 or b.end.y < .7: continue
					deep = maxf(deep, minf(minf(p.x-b.position.x, b.end.x-p.x), minf(p.z-b.position.z, b.end.z-p.z)))
	return deep

func house_walls() -> void:
	var towns := Towns.held()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for id: String in ["oldtown", "downtown", "southbeach", "research", "museum"]:
		var q: Towns.Quarter = null
		for one in towns.quarters: if one.id == id: q = one
		check("there is a %s" % id, q != null)
		var cells := q.ground.keys().filter(func(c: Vector2i) -> bool: return not towns.lots(q, c).is_empty())
		var cell: Vector2i = cells[cells.size()/2]
		var lot: Towns.Lot = towns.lots(q, cell)[0]
		var to := lot.pose(q)
		var start := to*Vector3(TownKit.model(lot.id).mesh.get_aabb().get_center().x+1.0, 0, {"museum": 30.0, "southbeach": 7.0}.get(id, 3.0))
		await to_town(start)
		worst_boot = 0.0
		check("she stands in the street in %s" % q.spec.name, indoors(ex.campus._frame*ex.motion.pos) <= 0.0)
		var named := towns.name_at(Towns.flat(to.origin))
		# Straight at the house, and then along whatever is there, for as long as she likes.
		var deepest := 0.0
		var went := 0.0
		for turn_ in 6:
			var way := ex.campus._frame.basis.inverse()*(to.basis*Vector3(0, 0, -1).rotated(Vector3.UP, turn_*1.05))
			ex.yaw = atan2(way.x, way.z)
			var from := ex.motion.pos
			press("foot_forward", true)
			press("foot_run", true)
			for i in 60:
				await frames(1)
				deepest = maxf(deepest, indoors(ex.campus._frame*ex.motion.pos))
			went = maxf(went, from.distance_to(ex.motion.pos))
		press("foot_forward", false)
		press("foot_run", false)
		check("her boots are on its ground", worst_boot < .012, "%.1f mm at %s, %s" % [1000.0*worst_boot, worst_boot_at, Crescent.map(ex.campus._frame*worst_boot_at)])
		check("its walls stop her", deepest < .02 and went > 4.0, "%.2f m in, %.1f m gone" % [deepest, went])
		var home := ex.campus._frame*ex.motion.pos
		check("and she is on its ground", absf(home.y-drawn(Vector2(home.x, home.z))) < .05, "%.3f m" % (home.y-drawn(Vector2(home.x, home.z))))
		check("its name is given", named == q.spec.name, named)
	# A car is stopped by the same walls.
	var worst := 0.0
	for i in 40:
		var q: Towns.Quarter = towns.quarters[i%6]
		var cells := q.ground.keys()
		var lots := towns.lots(q, cells[rng.randi()%cells.size()])
		if lots.is_empty(): continue
		var lot: Towns.Lot = lots[rng.randi()%lots.size()]
		var b: AABB = TownKit.model(lot.id).solids[0]
		if b.end.y < 2.0 or b.position.y > .8: continue
		var home := lot.pose(q)*Vector3(b.get_center().x, 0, b.end.z-.4)
		var push := towns.shove(Vector2(home.x, home.z), 1.0, lot.y, 1.5)
		worst = maxf(worst, indoors(home+Vector3(push.x, 0, push.y)))
	check("a car that has got into a wall is put out of it", worst < .3, "%.2f m" % worst)

# The observatory's sky: by the time it is dark enough to look, hardly a window of a tower is lit.
func at_night() -> void:
	check("offices are lit in the working day", Skies.at_work(10.0) > .5)
	check("and dark by the time the observatory opens", Skies.at_work(21.0) < .08 and Skies.at_work(23.0) < .03 and Skies.at_work(2.0) < .03)
	check("homes are lit in the evening and dark in the night", Skies.at_home(20.0) > .5 and Skies.at_home(3.0) < .05)
	var jump := 0.0
	for i in 2400: jump = maxf(jump, maxf(absf(Skies.at_home(i*.01)-Skies.at_home(fposmod(i*.01+.01, 24.0))), absf(Skies.at_work(i*.01)-Skies.at_work(fposmod(i*.01+.01, 24.0)))))
	check("and no light goes on or off by the hundred", jump < .02, "%.3f" % jump)

# THE TRAMS

func timetable() -> void:
	for line in Trams.lines():
		var longest := 0.0
		for i in line.stops.size():
			for side: int in ([1] if line.loop else [1, -1]):
				if not line.loop and (i == 0 and side < 0 or i == line.stops.size()-1 and side > 0): continue
				var last: Array = line.wait(i, side, 0.0)
				for t in range(0, int(line.period), 7): longest = maxf(longest, line.wait(i, side, t)[0])
				check("a tram comes to %s" % line.stops[i][0], is_finite(last[0]))
		check("the %s runs often" % line.name, longest < 330.0, "%.0f s" % longest)
		var jump := 0.0
		var steepest := 0.0
		var near := INF
		var fastest := 0.0
		var was: Array = []
		for t in range(0, int(line.period)):
			var now := range(line.count).map(func(k: int) -> Transform3D: return line.tram(k, t))
			for k in line.count:
				if not was.is_empty(): jump = maxf(jump, (now[k] as Transform3D).origin.distance_to(was[k].origin))
				steepest = maxf(steepest, absf((now[k] as Transform3D).basis.z.y))
				for j in k: near = minf(near, (now[k] as Transform3D).origin.distance_to(now[j].origin))
			was = now
		for t in range(0, 400): fastest = maxf(fastest, line.at(0, t).pace)
		check("its trams go from place to place", jump < Trams.LINES[line.id].top/3.6+1.0, "%.1f m in a second" % jump)
		check("up nothing a tram cannot climb", steepest < .085, "%.3f" % steepest)
		check("and never into each other", near > Trams.APART*2.0-.1, "%.1f m" % near)
	# It bends with its track: no part of it is far beside the rails, and two that pass in a bend keep apart.
	for line in Trams.lines():
		var most := 0.0
		var apart := INF
		var folded := 0.0
		for side: int in ([1] if line.loop else [1, -1]):
			var s: float = 0.0 if line.loop else line.stops[0][1]
			while s < (line.way.length if line.loop else line.stops[-1][1]):
				var all := line.parts(s, side)
				folded = maxf(folded, maxf(all[1].basis.z.angle_to(all[0].basis.z), all[1].basis.z.angle_to(all[2].basis.z)))
				var bent := all[1].basis.z.angle_to(all[0].basis.z)+all[1].basis.z.angle_to(all[2].basis.z) > .02
				for row: Array in [[0, -14.0], [0, -Trams.LEAD], [1, -Trams.JOINT], [1, 0.0], [1, Trams.JOINT], [2, Trams.LEAD], [2, 14.0]]:
					var p := Towns.flat(all[row[0]]*Vector3(0, 0, row[1]))
					var off := INF
					var least := INF
					for k in range(-12, 13):
						var u: float = s0(line, s-row[1]+k*.5)
						var q := line.point(u, line.aside(u, side))
						var gap := Towns.flat(q).distance_to(p)
						if gap < least:
							least = gap
							off = (Towns.flat(line.point(u+.5, 0.0))-Towns.flat(line.point(u-.5, 0.0))).normalized().cross(p-Towns.flat(line.point(u, 0.0)))*side
					most = maxf(most, least)
					if not line.loop and s-line.stops[0][1] > 80.0 and line.stops[-1][1]-s > 80.0: apart = minf(apart, off-Trams.BOX.x)
				s += 2.5 if bent else 12.0
		check("a tram keeps to its rails on the %s" % line.name, most < .8, "%.2f m beside them at most" % most)
		check("and bends no more than its bellows do", folded < deg_to_rad(42.0), "%.0f degrees" % rad_to_deg(folded))
		if not line.loop: check("and to its own side of the way", apart > .02, "%.2f m" % apart)
	# A platform is beside the tram that stands there: near enough to step over, and clear of it.
	var gaps := []
	for line in Trams.lines():
		for i in line.stops.size():
			for side: int in ([1] if line.loop else [1, -1]):
				if not line.loop and (i == 0 and side < 0 or i == line.stops.size()-1 and side > 0): continue
				var row: Array = line.wait(i, side, 0.0)
				var tram := line.tram(row[1], row[0]+3.0)
				for z: float in [-8.0, 0.0, 8.0]:
					var p := tram.affine_inverse()*(Trams.platform(line, i, side)*Vector3(0, 0, z))
					gaps.append(absf(p.x)-Trams.BOX.x)
					gaps.append(absf(p.y-Trams.RAISED)*.3)
	check("a tram stands by its platform", gaps.min() >= 0.0 and gaps.max() < .30, "%.2f to %.2f m" % [gaps.min(), gaps.max()])

static func s0(line: Trams.Line, s: float) -> float:
	return fposmod(s, line.way.length) if line.loop else clampf(s, 0.0, line.way.length)

# A save from before the airport, on the leg that is now two.
func older() -> void:
	for row: Array in [["make", "trade"], ["trade", "make"]]:
		var old := {"version": 4, "ride": {"from": row[0], "to": row[1], "bound": row[1], "clock": 300.0}}
		var now := Expedition.upgraded(old)
		check("an old ride from %s goes on by the airport" % row[0], now.version == Expedition.VERSION and now.ride.to == "air" and now.ride.bound == row[1] and Expedition._rides(now.ride, false), str(now.ride))

func by_tram() -> void:
	var line := Trams.line("city")
	var stop := 1
	var stand := Trams.platform(line, stop, 1)
	var row: Array = line.wait(stop, 1, ex.clock)
	await to_town(stand*Vector3(1.2, 0, 2.7))
	var home := ex.campus._frame*ex.motion.pos
	check("she waits on the platform", absf(home.y-stand.origin.y) < .06, "%.3f m" % (home.y-stand.origin.y))
	check("nothing to board until it comes", not str(ex.offer().get("say", "")).begins_with("Board"))
	ex.clock += line.wait(stop, 1, ex.clock)[0]-6.0
	await seconds(11.0)
	home = ex.campus._frame*ex.motion.pos
	check("a tram pulls in and does not touch her", home.distance_to(stand*Vector3(1.2, 0, 2.7)) < .1, "%.2f m" % home.distance_to(stand*Vector3(1.2, 0, 2.7)))
	var offer: Dictionary = ex.offer()
	check("and she can board it", str(offer.get("say", "")).contains(line.stops[stop+1][0]), str(offer.get("say", "")))
	ex.use()
	await fade()
	check("she is aboard", ex.place == Expedition.TRAM and not ex.tram.is_empty())
	var brow := ex.motion.pos+Vector3.UP*1.4
	var out := 0
	for i in 24:
		for up: float in [-.1, .15, .5]: if absf((brow+(Vector3(sin(i*TAU/24), up, cos(i*TAU/24))*3.6)*ex.ground.sight(brow, brow+Vector3(sin(i*TAU/24), up, cos(i*TAU/24))*3.6)).x) > Trams.BOX.x-.05: out += 1
	check("the view stays in the tram with her", out == 0, "%d of 72 ways go out through a window" % out)
	check("standing in it", ex.ground.standable(ex.motion.pos) and absf(ex.motion.pos.y-Trams.FLOOR) < .02, str(ex.motion.pos))
	var from := ex.campus._frame.origin
	await seconds(30.0)
	check("it takes her with it", ex.campus._frame.origin.distance_to(from) > 60.0, "%.0f m" % ex.campus._frame.origin.distance_to(from))
	press("foot_forward", true)
	await seconds(3.0)
	press("foot_forward", false)
	check("and she can walk about in it", absf(ex.motion.pos.x) < Trams.BOX.x and absf(ex.motion.pos.z) < Trams.BOX.y, str(ex.motion.pos))
	# A seat by the window, and a look at the tram from outside it.
	ex.motion.stand(Vector3(0, Trams.FLOOR, .3), PI*.5)
	ex.yaw = PI*.5
	check("beside a seat she can sit down", str(ex.offer().get("say", "")) == "Sit down", str(ex.offer()))
	ex.use()
	await fade()
	var sits := (ex.seat as Expedition.Passenger).frame.origin if ex.at == Expedition.At.REST else Vector3.INF
	check("she sits by the window, on her own side of it", absf(sits.x) > .85 and absf(sits.x) < .98 and absf(absf(sits.z)-TramView.Inside.ROW) < .3, str(sits))
	await seconds(1.0)
	var cam: Camera3D = main.pipe.model_cam
	check("and is seen in the tram", ex.she.visible and absf(cam.position.x) < Trams.BOX.x and cam.position.distance_to(sits+Vector3.UP) < 3.0, str(cam.position))
	tap("foot_view")
	await seconds(1.5)
	check("she can look at it from outside", ex.outside and cam.position.distance_to(sits) > 7.0, "%.1f m off" % cam.position.distance_to(sits))
	check("over the ground", ex.campus._frame*cam.position != Vector3.ZERO and (ex.campus._frame*cam.position).y > ex.campus.ground_at(ex.campus._frame*cam.position)+.9)
	ex.campus.skies.ask("rain", "noon")
	ex.far = 9.0
	ex.pitch = -.1
	await seconds(.5)
	await splashes("beside a tram, seen from low")
	ex.far = 30.0
	ex.pitch = .7
	await seconds(1.0)
	check("and from high over it none hangs in the air", ex.campus.skies.splashes().is_empty() and cam.position.y-ex.campus.lands_at(cam.position) > 9.0, "%d, %.1f m up" % [ex.campus.skies.splashes().size(), cam.position.y-ex.campus.lands_at(cam.position)])
	ex.campus.skies.ask("", "natural")
	ex.use()
	check("and from inside again", not ex.outside and ex.at == Expedition.At.REST)
	ex.use()
	await fade()
	check("she stands up in the aisle", ex.at == Expedition.At.FOOT and absf(ex.motion.pos.x) < .3 and ex.ground.standable(ex.motion.pos), str(ex.motion.pos))
	var s := ex.capture()
	check("a save made there is a good one", Expedition.error(s) == "", Expedition.error(s))
	check("and has her at the next stop", s.place == "road" and Vector2(s.at[0], s.at[1]).distance_to(Towns.flat(line.point(line.stops[stop+1][1]))) < 12.0)
	ex._next_stop()
	await seconds(1.0)
	check("she can go straight to the next stop", Trams.standing(line, ex.tram.k, ex.clock) == stop+1)
	ex.motion.stand(Vector3(0, Trams.FLOOR, -2.7), 0.0)
	check("and is told where she is", str(ex.offer().get("say", "")).contains(line.stops[stop+1][0]), str(ex.offer()))
	ex.use()
	await fade()
	home = ex.campus._frame*ex.motion.pos
	var there := Trams.platform(line, stop+1, 1).affine_inverse()*home
	check("she gets off on its platform", ex.place == "road" and there.x > 0.0 and there.x < Trams.STAND.x and absf(there.z) < Trams.STAND.y and absf(there.y) < .06, str(there))
	await seconds(1.0)
	check("and stays there as it leaves", (ex.campus._frame*ex.motion.pos).distance_to(home) < .2)

# From the street outside a station to the trams on the far side of the line, and back.
func over_the_line() -> void:
	for id: String in ["trade", "air", "make"]:
		ex._build_around(id)
		while not ex.campus._due.is_empty() or ex.campus._raising != null:
			ex.campus.attend(true)
			await get_tree().process_frame
		ex._go_to(id)
		ex.motion.move_to(ex.ground)
		ex.motion.stand(Vector3(127.0, 0, 264.0), 0.0)
		var up := 0.0
		var there := await along([Vector3(127.0, 0, 270.1), Vector3(139.0, 0, 270.1)])
		up = ex.motion.pos.y
		there = there and await along([Vector3(168.0, 0, 270.1), Vector3(182.5, 0, 270.1)])
		check("the footbridge at %s takes her over the line" % id, there and up > Crescent.LEVEL+5.2, "%s, %.1f m up" % [ex.motion.pos, up])
		var home := ex.campus._frame*ex.motion.pos
		var gap := INF
		for line in Trams.lines():
			for i in line.stops.size(): gap = minf(gap, home.distance_to(line.point(line.stops[i][1])))
		check("to the trams", gap < 50.0, "%.0f m" % gap)
		check("and back", await along([Vector3(168.0, 0, 270.1), Vector3(139.0, 0, 270.1), Vector3(127.0, 0, 270.1)]))

func airside() -> void:
	ex._go_to("air")
	ex.motion.move_to(ex.ground)
	ex.motion.stand(Vector3(118.0, 0, 212.0), -PI*.5)
	check("she walks through the terminal to the airliners", await along([Vector3(70.0, 0, 212.0), Vector3(58.0, 0, 212.0), Vector3(52.0, 0, 206.0), Vector3(36.0, 0, 208.5), Vector3(27.0, 0, 212.0), Vector3(12.0, 0, 212.0), Vector3(-10.2, 0, 214.0), Vector3(-10.2, 0, 236.0), Vector3(-60.0, 0, 236.0)]), str(ex.motion.pos))
	var taxi := Roads.held().taxi
	var steep := 0.0
	for i in taxi.points.size()-1: steep = maxf(steep, absf(taxi.tall[i+1]-taxi.tall[i])/taxi.points[i].distance_to(taxi.points[i+1]))
	check("the taxiway is one an airliner can climb", steep < .045, "%.3f" % steep)
	var ends := [taxi.tall[0]-(Crescent.frame("air").origin.y+Crescent.LEVEL), taxi.tall[-1]-Roads.held().strip_top()]
	check("and meets the apron and the runway", absf(ends[0]) < .05 and absf(ends[1]) < .05, str(ends))
	await by_the_gates()

# Out of the hall by each gate, up its bridge to the airliner's door, down the crew's stair, and back under it.
func by_the_gates() -> void:
	var air: AirPark = ex.ground
	var model: MeshInstance3D = (load(Finishes.PROPS+"air_bridge.glb") as PackedScene).instantiate().find_children("*", "MeshInstance3D", true, false)[0]
	var mesh := model.mesh.generate_triangle_mesh()
	# How high the floor is that is drawn there, looking down from her waist.
	var drawn := func(x: float, out: float) -> float:
		var hit := mesh.intersect_ray(Vector3(x, air.climb(out)+.9, out), Vector3.DOWN)
		return hit.position.y if not hit.is_empty() else -INF
	var off := 0.0
	for i in 70: off = maxf(off, absf(drawn.call(.6*(i%3-1), .2+.51*i)-air.climb(.2+.51*i)))
	check("a bridge's floor is where it is drawn", off < .02, "%.0f mm" % (off*1000.0))
	var steps := 0.0
	for i in AirPark.STEPS:
		var out := AirPark.STAIR.position.y+AirPark.STAIR.size.y*(i+.5)/AirPark.STEPS
		var hit := mesh.intersect_ray(Vector3(-2.4, AirPark.SILL*(i+1.5)/AirPark.STEPS+.3, out), Vector3.DOWN)
		steps = maxf(steps, absf(hit.position.y-AirPark.SILL*(i+1)/AirPark.STEPS) if not hit.is_empty() else INF)
	check("and so are the stair's steps", steps < .03, "%.0f mm" % (steps*1000.0))
	model.free()
	for i in AirPark.GATES.size():
		var z: float = 212.0+AirPark.GATES[i][0]
		var at := func(x: float, out: float) -> Vector3: return Vector3(AirPark.FRONT-AirPark.DEEP-out, 0, z+x)
		ex.motion.stand(at.call(0.0, -5.0), -PI*.5)
		ex.motion.pos.y = Crescent.LEVEL
		await seconds(.3)
		var up := await along([at.call(0.0, 1.0), at.call(0.0, 12.0), at.call(0.0, 24.0), at.call(-.3, 34.0)])
		check("gate %d opens on its bridge and she walks up it" % (i+1), up and absf(ex.motion.pos.y-Crescent.LEVEL-AirPark.SILL) < .03, "%s, %.2f m up" % [(at.call(0.0, 0.0)-ex.motion.pos).snapped(Vector3.ONE*.1), ex.motion.pos.y-Crescent.LEVEL])
		await go(at.call(2.6, 34.4), true, .3)
		check("and stops at %s" % ("the airliner's side" if AirPark.GATES[i][1] != "" else "the shutter"), ex.motion.pos.z-z < 2.45 and ex.motion.pos.z-z > .9, "%.2f m across" % (ex.motion.pos.z-z))
		if i != 3: continue
		check("she is under a roof there, and the rain does not come in", ex.campus.roofs(air).any(func(b: AABB) -> bool: return b.has_point(ex.motion.pos+Vector3.UP)) and ex.ground.indoors(ex.motion.pos) > .7)
		var down := await along([at.call(-1.2, 34.04), at.call(-2.4, 34.0), at.call(-2.43, 32.0), at.call(-2.43, 27.0)])
		check("the crew's stair takes her down to the apron", down and absf(ex.motion.pos.y-Crescent.LEVEL) < .03, "%.2f m up" % (ex.motion.pos.y-Crescent.LEVEL))
		var under := await along([at.call(-2.4, 26.2), at.call(2.6, 26.2)])
		check("she walks under the bridge where it is high enough", under and absf(ex.motion.pos.y-Crescent.LEVEL) < .03, str(ex.motion.pos))
		ex.motion.stand(at.call(-3.4, 16.0), PI*.5)
		await go(at.call(3.4, 16.0), true, .3)
		check("and is stopped by it where it is not", ex.motion.pos.z-z < -1.4, "%.2f m" % (ex.motion.pos.z-z))
		var kept := ex.capture()
		check("a save made there is a good one", Expedition.error(kept) == "", Expedition.error(kept))
