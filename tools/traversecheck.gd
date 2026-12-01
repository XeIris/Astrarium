extends Node

# Getting about at a pin (SurfaceTraverse) through the app's own path: which vehicles each world offers and why
# the rest are refused, a rover driven by its keys, a rotorcraft pointed by the mouse, the clock both run on, the
# water's edge, and that a visit with a vehicle leaves nothing behind. Headless.
const Catch = preload("res://tools/coursecheck.gd").Catch
var catcher := Catch.new()
var stage: Node
var checks := 0
var failures := 0

func check(label: String, ok: bool) -> void:
	checks += 1
	if not ok: failures += 1
	print("%s %s" % ["ok" if ok else "FAIL", label])

func frames(n: int) -> void:
	for i in n: stage.animate(1.0 / 60.0)

func hold(key: int, on: bool) -> void:
	stage.keys[key] = on

func release_all() -> void:
	stage.keys.clear()

## Stand at the first pin of `world`'s sequence from `from` whose ground is dry (or at sea with `sea`), and no
## steeper than `flat` degrees across 20 m.
func stand_at(world: String, from := 1, sea := false, preset := "solar", flat := 90.0) -> SurfaceVisit:
	stage.load_preset(preset)
	stage.state.paused = true
	stage.set_app_mode("showcase", {"body": world})
	var s: Showcase = stage.showcase
	check("%s is in %s" % [world, preset], s.body != null and s.body.name == world)
	for n in range(from, from + 12):
		s.pins_dropped = n - 1
		s.drop_pin()
		if (str(s.pin.ground.kind) in ["sea", "sea ice"]) != sea: continue
		s.stand()
		if s.visit.site != null: s.visit.site.finish_now()
		frames(4)
		await get_tree().process_frame
		if _slope(s.visit) <= flat: return s.visit
		s.leave_surface()
	check("a pin on %s to stand at" % world, false)
	return s.visit

func _slope(v: SurfaceVisit) -> float:
	var site := v.site
	var h := func(e: float, n: float) -> float: return SiteScene.drawn_height(site.relief.grids, e, n, site.patch_y, site.relief.radius_m, false)
	var gx: float = (h.call(10.0, 0.0) - h.call(-10.0, 0.0)) / 20.0
	var gz: float = (h.call(0.0, 10.0) - h.call(0.0, -10.0)) / 20.0
	return rad_to_deg(atan(sqrt(gx * gx + gz * gz)))

func offer(v: SurfaceVisit, k: String) -> Dictionary:
	for r: Dictionary in v.offers:
		if r.key == k: return r
	return {}

# WHO IS OFFERED WHAT
func offers() -> void:
	var moon := await stand_at("Moon")
	check("the Moon offers the LRV", bool(offer(moon, "lrv").ok))
	check("and Perseverance, on the Moon's regolith (%s)" % offer(moon, "perseverance").note, bool(offer(moon, "perseverance").ok) and "regolith" in str(offer(moon, "perseverance").note))
	check("but no rotorcraft without air: %s" % offer(moon, "ingenuity").why, not offer(moon, "ingenuity").ok and not offer(moon, "dragonfly").ok
		and not offer(moon, "quadcopter").ok and "air" in str(offer(moon, "quadcopter").why))
	stage.showcase.leave_surface()

	var earth := await stand_at("Earth")
	var lrv := offer(earth, "lrv")
	check("on Earth the LRV is refused by its springs: %s" % lrv.why, not lrv.ok and "springs" in str(lrv.why))
	# 5 cm of static deflection at 1.62 m/s² is 30 cm at 9.81, past 18 cm of travel.
	check("which would sink 30 cm here", "30 cm" in str(lrv.why))
	check("Perseverance stands on Earth (it was driven at JPL)", bool(offer(earth, "perseverance").ok))
	var ing := offer(earth, "ingenuity")
	check("Ingenuity's motors cannot hover it in Earth's air: %s" % ing.why, not ing.ok and "motors" in str(ing.why))
	var df := offer(earth, "dragonfly")
	check("Dragonfly cannot lift itself in Earth's air at Earth's gravity: %s" % df.why, not df.ok and "lift" in str(df.why))
	var quad := offer(earth, "quadcopter")
	check("the quadcopter flies on Earth (%s)" % quad.note, bool(quad.ok) and "min on a charge" in str(quad.note))
	check("and is the rotorcraft the helicopter key takes there", stage.showcase.vehicle_key("helicopter") and earth.traverse.key == "quadcopter")
	stage.showcase.leave_surface()

	var sea := await stand_at("Earth", 1, true)
	if str(stage.showcase.pin.ground.kind) in ["sea", "sea ice"] and not sea.site.frozen_sea:
		check("a pin at sea refuses the rovers: %s" % offer(sea, "perseverance").why, not offer(sea, "perseverance").ok and "sea" in str(offer(sea, "perseverance").why))
		check("and says so for each: %s" % offer(sea, "lrv").why, not offer(sea, "lrv").ok)
	stage.showcase.leave_surface()

	var titan := await stand_at("Titan", 1, false, "titan_voyage")
	check("Titan offers Dragonfly (%s)" % offer(titan, "dragonfly").note, bool(offer(titan, "dragonfly").ok))
	check("but not Ingenuity, whose fixed-speed rotors would drag in Titan's thick air: %s" % offer(titan, "ingenuity").why, not offer(titan, "ingenuity").ok)
	check("and a rover on a soil nobody measured says so (%s)" % offer(titan, "lrv").note, "none measured" in str(offer(titan, "lrv").note))
	# Titan's air lifts anything with rotors; the quadcopter is offered there too, and its own world's craft comes first.
	check("the helicopter key takes Dragonfly there, not the quadcopter (%s)" % offer(titan, "quadcopter").note,
		stage.showcase.vehicle_key("helicopter") and titan.traverse.key == "dragonfly")
	stage.showcase.leave_surface()

	var venus := await stand_at("Venus")
	var vq := offer(venus, "quadcopter")
	check("on Venus the quadcopter's propellers at idle would hold it up: %s" % vq.why, not vq.ok and "could not come down" in str(vq.why))
	stage.showcase.leave_surface()

	# The threshold is the rotors' own saturation: Ingenuity's margin at Jezero's 0.0165 kg/m³, and none at a tenth.
	var at_jezero := SurfaceTraverse.lift_fraction(Rotorcraft.INGENUITY, 3.71, 0.0165, 240.0)
	var thin := SurfaceTraverse.lift_fraction(Rotorcraft.INGENUITY, 3.71, 0.00165, 240.0)
	check("Ingenuity at Jezero lifts %.2f× its weight; a tenth of the air, %.2f×" % [at_jezero, thin], at_jezero > SurfaceTraverse.LIFT_MARGIN and thin < 1.0)
	check("and thrust at a fixed collective goes as the air: %.3f" % (at_jezero / thin), absf(at_jezero / thin - 10.0) < 1.5)

# A ROVER BY ITS KEYS
func rover() -> void:
	var v := await stand_at("Moon", 1, false, "solar", 4.0)
	var s: Showcase = stage.showcase
	var clock: float = stage.state.time_scale
	check("taking the LRV", v.take_vehicle("lrv") and v.at_controls())
	var t: SurfaceTraverse = v.traverse
	check("at the controls the clock is the vehicle's: 1 s a second", is_equal_approx(stage.state.time_scale, 1.0 / Rocketry.YR_S))
	check("the console is up", stage.hud.mount("driveConsole").get_child_count() == 1 and stage.hud.mount("driveConsole").is_visible_in_tree())
	stage.state.paused = false
	frames(30)
	var r := t.rover
	var start := r.pos.clone()
	var head0 := r.heading()
	var fwd := DQuat.rotate(DVec3.new(0.0, 0.0, 1.0), r.q)
	hold(KEY_W, true)
	frames(480)
	var gone := r.pos.sub(start)
	check("W drives it: %.2f m/s after 8 s (Apollo 15: 13 km/h on the level)" % r.speed(), r.speed() > 1.5 and r.speed() < 4.6)
	check("forward, along its heading: %.1f m" % gone.dot(fwd), gone.dot(fwd) > 5.0)
	# The camera: exactly on the rover, from behind and above, over the ground.
	var to_eye := t.eye.sub(r.pos)
	var f_now := DQuat.rotate(DVec3.new(0.0, 0.0, 1.0), r.q)
	check("the chase camera is behind it (%.1f m)" % to_eye.dot(f_now), to_eye.dot(f_now) < -2.0)
	check("and over the ground", t.eye.y > t.ground.height(-t.eye.x, t.eye.z))
	var a := t.look_angles()
	check("the observer looks where the camera does", stage.observer.azimuth == a.x and stage.observer.elevation == a.y)
	hold(KEY_A, true)
	frames(180)
	var turned := wrapf(r.heading() - head0, -PI, PI)
	check("A steers it left: %.0f°" % rad_to_deg(turned), turned < -deg_to_rad(10.0))
	release_all()
	hold(KEY_S, true)
	frames(150)
	check("S brakes it, then backs it: %.2f m/s" % r.speed(), r.speed() < 0.3)
	release_all()
	frames(240)
	check("let go, it stands on its parking brake", r.parked)
	check("the readout says so: %s" % t.readout(), "parking brake" in t.readout() and "km/h" in t.readout())
	# The vehicle's rate is its own, whatever the sandbox's Sim Speed was left at.
	stage.state.speed = 2.5
	t.key_action("rover")
	t.key_action("rover")
	var at_speed := r.time
	frames(60)
	check("Sim Speed at 2.5 leaves it at ×1: %.3f s in 60 frames" % (r.time - at_speed), absf(r.time - at_speed - 1.0) < 0.02)
	stage.state.speed = 1.0
	t.key_action("rover")
	t.key_action("rover")
	# The time warp runs it on the stage's clock: two vehicle seconds a second.
	stage.keys[KEY_W] = true
	var before := r.time
	var k := InputEventKey.new()
	k.physical_keycode = KEY_PERIOD
	k.pressed = true
	stage._key(k)
	check("the warp key doubles the clock", is_equal_approx(stage.state.time_scale, 2.0 / Rocketry.YR_S) and t.warp() == 2)
	frames(60)
	check("and the rover runs 2 s in 60 frames (%.4f)" % (r.time - before), absf(r.time - before - 2.0) < 0.02)
	release_all()
	var rolling := absf(r.speed())
	check("leaving the controls", s.traverse().leave() and not v.at_controls())
	v.sync_vehicle_hud()
	check("gives the showcase its clock back", is_equal_approx(stage.state.time_scale, clock))
	check("and puts the console away", not stage.hud.mount("driveConsole").is_visible_in_tree())
	frames(600)
	check("left rolling at %.1f m/s, it settles onto its parking brake" % rolling, rolling > 0.5 and r.parked and absf(r.speed()) < 0.05)
	var parked_at := r.pos.clone()
	frames(120)
	check("and stays where it was", r.pos.distance_to(parked_at) < 0.05)
	v.take_controls()
	check("and is there to take again", v.at_controls() and v.traverse.rover == r)
	hold(KEY_W, true)
	stage.open_save_browser(SaveGame.kind_now(stage), "save")
	var up := InputEventKey.new()
	up.physical_keycode = KEY_W
	up.pressed = false
	stage._input(up)
	check("W let go while the save card is open is let go", stage.saves_open() and not stage.keys.get(KEY_W, false))
	stage.saves_ui.visible = false
	release_all()
	for m in ["chase", "orbit", "eye"]:
		check("camera %s frames it (%s)" % [m, t.mode_label()], t.mode == m and t.eye.is_finite_v())
		t.key_action("flight_camera")
		frames(2)
	stage.state.paused = true
	s.leave_surface()
	check("leaving the ground frees it all", s.visit == null and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED)
	check("and the showcase's clock is back", is_equal_approx(stage.state.time_scale, clock))

# A ROTORCRAFT POINTED BY THE MOUSE: Ingenuity on Mars and the quadcopter on Earth, each at its first dry pin no
# steeper than 10°.
func flyer(world: String, k: String) -> void:
	var v := await stand_at(world, 1, false, "solar", 10.0)
	if not offer(v, k).ok:
		check("%s is offered at %s's first dry pin: %s" % [k, world, offer(v, k).why], false)
		return
	v.take_vehicle(k)
	var t: SurfaceTraverse = v.traverse
	var h := t.heli
	var who := "%s on %s" % [h.spec.name, world]
	check("%s starts pointed by the mouse" % who, t.mode == "aim" and t.aiming)
	stage.state.paused = false
	MousePrefs.invert_y = false
	t.aim(Vector2(0.0, -100.0))
	check("mouse up raises the aim", t.aim_pitch > 0.1)
	MousePrefs.invert_y = true
	t.aim(Vector2(0.0, -200.0))
	check("inverted, mouse up lowers it", t.aim_pitch < -0.1)
	MousePrefs.invert_y = false
	t.aim_pitch = 0.0
	hold(KEY_W, true)
	frames(240)
	check("W on the ground lifts it clear first: %.1f m up" % h.height_above_ground(), h.height_above_ground() > 1.2 and not h.crashed)
	var up0 := h.height_above_ground()
	# Point 40° to the right and fly there.
	t.aim(Vector2(0.7 / (SurfaceTraverse.AIM_RATE * stage.observer.fov / 60.0), 0.0))
	var want := t.aim_yaw
	# Its heading every frame for 6 s: it should come round onto the aim and stay there.
	var off := []
	for i in 360:
		frames(1)
		off.append(absf(wrapf(want - h.heading(), -PI, PI)))
	var last: float = off.slice(240).max()
	check("%s turns to the aim and holds it: %.1f° off at most over the last 2 s" % [who, rad_to_deg(last)], last < deg_to_rad(8.0))
	check("without swinging past it: %.0f° at most after first coming within 4°" % rad_to_deg(_after_within(off, deg_to_rad(4.0))),
		_after_within(off, deg_to_rad(4.0)) < deg_to_rad(10.0))
	var vel := h.vel.to_v3()
	var along := Vector2(vel.x, vel.z).dot(Vector2(-sin(want), cos(want)))
	check("and flies along it: %.1f m/s" % along, along > 0.6 * float(h.spec.v_max))
	check("a level aim holds the height over the ground (%.1f m then %.1f m)" % [up0, h.height_above_ground()], absf(h.height_above_ground() - up0) < 3.0)
	t.aim_pitch = 0.4
	var y1 := h.pos.y
	frames(180)
	check("pointed up, W climbs: %.1f m in 3 s" % (h.pos.y - y1), h.pos.y - y1 > 3.0)
	release_all()
	t.aim_pitch = 0.0
	check("it will not be left in the air", not t.leave() and v.at_controls())
	check("nor swapped for a rover in the air", not v.take_vehicle("lrv") and t.heli == h and v.at_controls())
	hold(KEY_Q, true)
	var n := 0
	while not (h.on_ground and h.landed) and n < 3600:
		frames(30)
		n += 30
	release_all()
	frames(60)
	check("Q brings it down (%d frames)" % n, h.on_ground and h.landed and not h.crashed)
	check("and down, it can be left", t.leave())
	check("the readout reads its battery: %s" % t.readout(), "battery" in t.readout())
	stage.state.paused = true
	stage.showcase.leave_surface()

## The largest of `off` after it first falls within `within`: an overshoot past the aim.
static func _after_within(off: Array, within: float) -> float:
	var i := 0
	while i < off.size() and float(off[i]) > within: i += 1
	return 0.0 if i >= off.size() else float(off.slice(i).max())

# THE WATER'S EDGE: a rover driving at a shore stops short of it.
class Shore:
	var sea := true
	func height(_e: float, _n: float) -> float: return 0.0
	func liquid(_e: float, n: float) -> bool: return n > 20.0

func shore() -> void:
	var v := await stand_at("Moon")
	v.take_vehicle("lrv")
	var t: SurfaceTraverse = v.traverse
	var ground := Shore.new()
	t.ground = ground
	t.rover = Rover.new(ground, 1.62)
	t.rover.place(0.0, 0.0, 0.0)
	stage.state.paused = false
	hold(KEY_W, true)
	frames(900)
	release_all()
	frames(120)
	check("driven at the water, it stops on the shore (front axle at %.1f m, water from 20 m)" % (t.rover.pos.z + 1.15), t.rover.pos.z + 1.15 < 20.0 and t.rover.pos.z > 5.0)
	check("and says why", t.water_ahead or absf(t.rover.speed()) < 0.05)
	# Pulled back just short of where the guard would see the water, still rolling toward it: it looks the way it rolls.
	t.rover = Rover.new(ground, 1.62)
	t.rover.place(0.0, 0.0, 0.0)
	hold(KEY_W, true)
	var warned_backing := false
	for i in 900:
		var r := t.rover
		if stage.keys.get(KEY_W, false) and r.pos.z + 1.15 + 0.409 + 0.5 + 1.5 * absf(r.speed()) > 19.8:
			release_all()
			hold(KEY_S, true)
		frames(1)
		if stage.keys.get(KEY_S, false) and r.speed() > 0.05 and t.water_ahead: warned_backing = true
	check("pulling back while it still rolls on, it warns of the water ahead", warned_backing)
	release_all()
	stage.state.paused = true
	stage.showcase.leave_surface()

# THE KEYS AND THE SETTING
func settings() -> void:
	var c := ControlBindings.new("")
	check("Tab frees the cursor, without a clash", c._conflict(c.bindings) == "" and int(c.bindings.mouse_aim[0]) == KEY_TAB)
	var keep := AppIcon.file_path
	AppIcon.file_path = OS.get_user_data_dir().path_join("traversecheck_app.json")
	DirAccess.remove_absolute(AppIcon.file_path)
	check("invert Y saves", MousePrefs.set_invert_y(true))
	MousePrefs.invert_y = false
	MousePrefs.load_saved()
	check("and loads back", MousePrefs.invert_y)
	MousePrefs.set_invert_y(false)
	DirAccess.remove_absolute(AppIcon.file_path)
	AppIcon.file_path = keep

# NOTHING LEFT BEHIND: three visits with a vehicle driven, and the counts flat after the first.
func leaves_nothing() -> void:
	stage.load_preset("solar")
	stage.set_app_mode("sandbox")
	frames(10)
	await get_tree().process_frame
	await get_tree().process_frame
	var counts := [[Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT)]]
	for round_i in 3:
		var v := await stand_at("Moon")
		v.take_vehicle("lrv" if round_i != 1 else "perseverance")
		stage.state.paused = false
		hold(KEY_W, true)
		frames(60)
		release_all()
		stage.state.paused = true
		stage.showcase.leave_surface()
		stage.set_app_mode("sandbox")
		frames(10)
		await get_tree().process_frame
		await get_tree().process_frame
		counts.append([Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT)])
	print("TRAVERSECHECK counts after each visit: %s" % str(counts))
	check("a visit with a vehicle leaves no nodes, not even the first (%+d, %+d, %+d)" % [counts[1][0] - counts[0][0], counts[2][0] - counts[0][0],
		counts[3][0] - counts[0][0]], absf(counts[1][0] - counts[0][0]) <= 1.0 and absf(counts[3][0] - counts[0][0]) <= 1.0)
	check("nor objects after the first (%+d)" % (counts[3][1] - counts[2][1]), absf(counts[3][1] - counts[2][1]) <= 4.0)
	SurfaceStats.reset()
	frames(60)
	check("and after it, nothing of a vehicle runs", int(SurfaceStats.calls.get("traverse_step", 0)) == 0)

func _ready() -> void:
	OS.add_logger(catcher)
	stage = load("res://main.tscn").instantiate()
	stage._cmd["settings"] = "default"
	add_child(stage)
	for i in 2: await get_tree().process_frame
	stage._start("sandbox")
	stage.set_process(false)
	settings()
	await offers()
	await rover()
	await flyer("Mars", "ingenuity")
	await flyer("Earth", "quadcopter")
	await shore()
	await leaves_nothing()
	for i in 3: await get_tree().process_frame
	for error in catcher.take(): check("engine: " + str(error), false)
	print("TRAVERSECHECK DONE checks=%d failures=%d" % [checks, failures])
	get_tree().quit(1 if failures else 0)
