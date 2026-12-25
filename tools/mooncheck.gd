extends Node

# The Expedition on the Moon, played by its keys: down from the planning table to a landed
# lander, out, a walk and a lope, a light sensor taken, carried and set down, a save and a
# load, a look at another world, and back aboard the same craft. State and distances, so
# headless; `shots=/abs/dir` in a window writes a frame of each stop.
#   Godot --headless --path . res://tools/mooncheck.tscn -- settings=default title=0

const Catch = preload("res://tools/coursecheck.gd").Catch
const DT := 1.0/60.0
var catcher := Catch.new()
var main: Node
var ex: Expedition
var checks := 0
var failures := 0
var dir := ""
var shots := ""
var watch := false
var worst_boot := 0.0
var worst_slip := 0.0
var worst_in := 0.0
# The camera against the craft, and for how many frames together it stood between them.
var worst_eye := INF
var hidden := 0
var worst_hidden := 0
var worst_hand := 0.0
var closest := INF
var lowest := INF
var _was := [null, null]

func check(label: String, ok: bool, detail := "") -> void:
	checks += 1
	if not ok: failures += 1
	print("%s %s%s" % ["ok" if ok else "FAIL", label, "" if ok or detail == "" else " — " + detail])

func _ready() -> void:
	OS.add_logger(catcher)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="): shots = a.trim_prefix("shots=")
	dir = OS.get_temp_dir().path_join("astrarium-mooncheck-%d" % OS.get_process_id())
	_wipe(dir)
	SaveStore.dir = dir
	PlanetMaps.synchronous = true
	main = load("res://main.tscn").instantiate()
	add_child(main)
	main.set_process(false)
	for i in 3: await get_tree().process_frame
	SaveStore.dir = dir
	ex = main.expedition
	SurfaceStats.reset()
	await arrive()
	await step_out()
	await walk()
	round_the_craft()
	await sensor()
	await save_and_load()
	await look_elsewhere()
	await record()
	await reboard()
	refused()
	await leaving()
	for i in 3: await get_tree().process_frame
	for error in catcher.take(): check("engine: " + str(error), false)
	_wipe(dir)
	print("MOONCHECK DONE checks=%d failures=%d" % [checks, failures])
	get_tree().quit(1 if failures else 0)

func _wipe(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path): return
	for f in DirAccess.get_files_at(path): DirAccess.remove_absolute(path.path_join(f))
	for sub in DirAccess.get_directories_at(path): _wipe(path.path_join(sub))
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

# Boots on the drawn ground and not sliding over it, her body out of the craft, and her
# hand on what it carries, every frame she is out.
func measure() -> void:
	if not watch or ex.walk == null or not ex.walk.on_foot: return
	var w := ex.walk
	for i in 2:
		var foot = w.motion.feet[i]
		if foot.planted:
			var at: Vector3 = foot.anchor.origin
			worst_boot = maxf(worst_boot, absf(at.y-drawn(at.x, at.z)))
			if _was[i] != null and at.distance_to(_was[i]) < .10: worst_slip = maxf(worst_slip, at.distance_to(_was[i]))
			_was[i] = at
		else: _was[i] = null
	var p := Vector2(w.motion.pos.x, w.motion.pos.z)
	worst_eye = minf(worst_eye, w.ground.clearance(w.eye))
	var chest := w.motion.pos+Vector3.UP*1.28
	var clear := true
	for k in range(2, 30):
		var at := chest.lerp(w.eye, k/30.)
		if at.distance_to(chest) > .35 and w.ground.clearance(at) < 0.: clear = false
	hidden = 0 if clear else hidden+1
	worst_hidden = maxi(worst_hidden, hidden)
	for post: Array in w.ground.posts: worst_in = maxf(worst_in, post[1]+Regolith.BODY-p.distance_to(post[0]))
	if w.motion.burden != null:
		var rig = ex.she.rig
		var out: Transform3D = rig.local.affine_inverse()
		if w.motion.grip.y > .999: worst_hand = maxf(worst_hand, (out*(rig.pose["Hand.R"]*rig.pivot("Hand.R"))).distance_to(w.motion.palm[1]))
		if not w._busy():
			closest = minf(closest, legs(rig, out))
			for i in 3:
				var foot: Vector3 = w.motion.burden.at*(Basis(Vector3.UP, TAU*i/3.)*Vector3(0., 0., .263))
				lowest = minf(lowest, foot.y-ex.walk.ground.height(foot.x, foot.z))

# From the sensor in her hand to the bones of her legs: its housing's corners and its feet.
func legs(rig, out: Transform3D) -> float:
	var least := INF
	var held: Transform3D = ex.walk.motion.burden.at
	var points := []
	for x in [-.12, .12]:
		for y in [.245, .355]:
			for z in [-.09, .09]: points.append(held*Vector3(x, y, z))
	for i in 3: points.append(held*(Basis(Vector3.UP, TAU*i/3.)*Vector3(0., .006, .263)))
	for side: String in [".L", ".R"]:
		var hip: Vector3 = out*(rig.pose["Thigh"+side]*rig.pivot("Thigh"+side))
		var knee: Vector3 = out*(rig.pose["Shin"+side]*rig.pivot("Shin"+side))
		var ankle: Vector3 = out*(rig.pose["Foot"+side]*rig.pivot("Foot"+side))
		for p: Vector3 in points:
			# A thigh is about 85 mm thick, a shin 60.
			least = minf(least, p.distance_to(Geometry3D.get_closest_point_to_segment(p, hip, knee))-.085)
			least = minf(least, p.distance_to(Geometry3D.get_closest_point_to_segment(p, knee, ankle))-.060)
	return least

# The craft as drawn, above her knees and below the ascent stage's roof: how many points, and
# how far out, and where, the farthest is from what the camera steers round.
func outline() -> Array:
	var into: Transform3D = ex.walk.root.global_transform.affine_inverse()
	var out := [0, 0., Vector3.ZERO]
	for n in main.flight.local.craft_root.find_children("*", "MeshInstance3D", true, false):
		if n.mesh == null or not n.is_visible_in_tree(): continue
		var to: Transform3D = into*n.global_transform
		for i in n.mesh.get_surface_count():
			for v: Vector3 in n.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				var p := to*v
				if p.y < .5 or p.y > 6.5: continue
				out[0] += 1
				var far: float = ex.walk.ground.clearance(p)
				if far > out[1]:
					out[1] = far
					out[2] = p
	return out

# The ground as the site draws it, asked of the site and not of what she stands on.
func drawn(x: float, z: float) -> float:
	var g: SurfaceGround = main.flight.vessel.ground
	var o := g.site_point(main.flight.vessel, main.flight.vessel.r)
	var here := SiteScene.drawn_height(g.relief.grids, -(x+o.x), z+o.z, g.patch_y, g.relief.radius_m, false)
	return here-SiteScene.drawn_height(g.relief.grids, -o.x, o.z, g.patch_y, g.relief.radius_m, false)

func press(action: String, down: bool) -> void:
	main.keys[int(main.controls.bindings[action][0])] = down

func tap(action: String) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = int(main.controls.bindings[action][0])
	e.pressed = true
	main._unhandled_input(e)

func settled() -> bool:
	# Places load and ground is surveyed on other threads, so this waits by the clock.
	var till := Time.get_ticks_msec()+30000
	while Time.get_ticks_msec() < till:
		await frames(1)
		if ex.loading or not ex.here(): await get_tree().process_frame
		elif ex.fading == 0.0 and not ex.after_fade.is_valid(): return true
	return false

func go(to: Vector2, run := false, near := .35) -> bool:
	press("foot_forward", true)
	press("foot_run", run)
	var ok := false
	for i in 60*40:
		var gap := to-Vector2(ex.walk.motion.pos.x, ex.walk.motion.pos.z)
		if gap.length() < near:
			ok = true
			break
		ex.walk.yaw = atan2(gap.x, gap.y)
		ex.walk._idle = 0.0
		await frames(1)
	press("foot_forward", false)
	press("foot_run", false)
	return ok

# Everything a save keeps of the expedition, as it stands.
func stage() -> Dictionary:
	return SaveGame.capture(main, "expedition").state.duplicate(true)

## "" or the first place two saved states differ. Numbers must be the same to the bit.
func same(a: Variant, b: Variant, at := "") -> String:
	if a is Dictionary and b is Dictionary:
		for key in a:
			if not b.has(key): return "%s.%s is gone" % [at, key]
			var why := same(a[key], b[key], "%s.%s" % [at, key])
			if why != "": return why
		return "" if a.size() == b.size() else "%s has something new" % at
	if a is Array and b is Array:
		if a.size() != b.size(): return "%s has %d for %d" % [at, b.size(), a.size()]
		for i in a.size():
			var why := same(a[i], b[i], "%s[%d]" % [at, i])
			if why != "": return why
		return ""
	return "" if a == b and typeof(a) == typeof(b) else "%s is %s and was %s" % [at, var_to_str(b), var_to_str(a)]

# What a load adds or resets by itself: the log line saying so.
func pared(s: Dictionary) -> Dictionary:
	var out := s.duplicate(true)
	var fl: Dictionary = Expedition.lander(out.expedition).flight
	fl.events = fl.events.filter(func(e): return e.msg != "Loaded from a save")
	fl.erase("logged")
	out.world.erase("camera")
	return out

func arrive() -> void:
	main._start("expedition", true)
	await settled()
	check("the terrace is up and no ground is surveyed for it", ex.campus != null and ex.place == Expedition.PLACE and SurfaceStats.total() == 0)
	ex.motion.stand(Expedition.SPOTS[1].at+Vector3(0., 0., -.4), 0.)
	await seconds(.5)
	tap("foot_use")
	for i in 300:
		await frames(1)
		if ex.at == Expedition.At.TABLE: break
	check("the table offers a lander on the Moon", ex.offer().get("more", []).any(func(m): return m[0] == "foot_view" and "Moon" in m[1]))
	tap("foot_view")
	await frames(60)
	await settled()
	var v: Vessel = main.flight.vessel
	check("a lander stands on the Moon", ex.place == Expedition.MOON and ex.at == Expedition.At.ABOARD and v != null and v.vehicle_key == "lm"
		and v.phase == Vessel.PHASE.LANDED and v.parent.name == "Moon" and v.ground.adopted,
		"%s, %s, %s on %s, adopted %s" % [ex.place, ex.at, v.vehicle_key, v.parent.name, v.ground.adopted])
	check("and the terrace is gone", ex.campus == null and main.pipe.model_root.get_node_or_null("Campus") == null)
	check("its feet are on the ground", absf(v.height_above_ground()) < .01, "%.3f m" % v.height_above_ground())
	check("the game is an expedition and not a flight", SaveGame.kind_now(main) == "expedition" and main.state.app_mode == "expedition")
	await shot("1-aboard")

func step_out() -> void:
	var v: Vessel = main.flight.vessel
	var fore := DQuat.rotate(DVec3.new(1., 0., 0.), v.q)
	var axes := v.ground.site_axes(v)
	watch = true
	tap("foot_use")
	await seconds(1.2)
	var p := ex.walk.motion.pos
	var along := Vector2(p.x, p.z).normalized().dot(Vector2(fore.dot(axes[1]), fore.dot(axes[3])).normalized())
	check("she steps down at the foot of the ladder", ex.at == Expedition.At.OUT and ex.walk.on_foot and along > .999
		and Vector2(p.x, p.z).length() > Regolith.PADS and Vector2(p.x, p.z).length() < 6., "%s, %.3f along" % [p, along])
	check("in the pressure suit, sealed, whatever she wears at home", ex.she.sealed() and ex.she.look.parts.outfit == "pressure" and ex.look.parts.outfit == "flight")
	var root: Node3D = ex.walk.root
	main.set_render_quality("low")
	await frames(20)
	main.set_render_quality("medium")
	await frames(20)
	check("she outlives a change of quality", ex.walk.root == root and root.is_inside_tree() and root.get_parent() == main.flight.ground_site.group)
	var drawn_ := outline()
	check("no part of the drawn craft reaches past what the camera keeps clear of it", drawn_[0] > 5000 and drawn_[1] < Regolith.ROOM,
		"%d points, %.0f mm out at %s" % [drawn_[0], 1000.*drawn_[1], drawn_[2]])
	check("the walk has the camera", main.flight.camera_override.is_valid() and main.flight.fly_cam.pos.distance_to(
		main.flight._site_at.clone().add_in(DVec3.from_v3(main.flight._site_basis*(ex.walk.ground.origin+p)))) < 6.)
	await shot("2-out")

func walk() -> void:
	var w := ex.walk
	w.place(Vector2(9., 9.), 0.)
	var speeds := []
	var times := []
	for run in [false, true]:
		w.yaw = .7
		press("foot_forward", true)
		press("foot_run", run)
		await seconds(3.)
		var from := w.motion.pos
		var falls := 0
		for i in 240:
			var up: bool = w.motion.feet[0].planted
			w._idle = 0.
			await frames(1)
			if w.motion.feet[0].planted and not up: falls += 1
		speeds.append(from.distance_to(w.motion.pos)/4.)
		times.append(4./maxf(2.*falls, 1.))
		await shot("3-lope" if run else "3-walk")
	press("foot_forward", false)
	press("foot_run", false)
	await seconds(1.5)
	check("a walk here is about a metre a second", speeds[0] > .85 and speeds[0] < 1.15, "%.2f m/s" % speeds[0])
	# Apollo's crews covered ground at 1.2 to 1.7 m/s in a lope of slow, long steps.
	check("a lope is faster, in steps of three quarters of a second", speeds[1] > 1.2 and speeds[1] < 1.7 and times[1] > .6 and times[1] < .95,
		"%.2f m/s, %.2f s a step" % [speeds[1], times[1]])
	check("both are slower than at home", speeds[1] < Explorer.Motion.RUN*.6)
	check("standing still she breathes at her own pace", absf(w.tempo()-1.) < .001)
	check("she leaves a print at every step", w.prints.sides.size() > 14, str(w.prints.sides.size()))
	# John Young's leap in salute was 0.4 m high and 1.45 s long.
	var ground_ := w.motion.pos.y
	var high := 0.
	var aloft := 0
	var last := w.motion.pos.y
	var fastest := 0.
	tap("foot_jump")
	for i in 60*4:
		w._idle = 0.
		await frames(1)
		high = maxf(high, w.motion.pos.y-ground_)
		if w.motion.jump >= Explorer.Motion.PREPARE and w.motion.jump < Explorer.Motion.PREPARE+Explorer.Motion.FLIGHT: aloft += 1
		fastest = maxf(fastest, absf(w.motion.pos.y-last)/DT)
		last = w.motion.pos.y
		if i == 70: await shot("3-jump")
	check("a jump falls as things fall here", high > .5 and high < .65 and aloft*DT > 1.55 and aloft*DT < 1.8 and absf(fastest-sqrt(2.*1.62*high)) < .15,
		"%.2f m, %.2f s, %.2f m/s" % [high, aloft*DT, fastest])
	check("and does not stop the clock", not main.state.paused and w.motion.jump < 0.)

# Run at the craft from all round, and at the pallet: she never gets inside.
func round_the_craft() -> void:
	var ground := ex.walk.ground
	var bad := ""
	for i in 48:
		var m := Explorer.Motion.new(0., ground)
		var out := Regolith.way(TAU*i/48.)
		m.stand(ground.limit(Vector3(out.x, 0., out.y)*8., Vector3.ZERO), 0.)
		var to := Vector3(-out.x, 0., -out.y).rotated(Vector3.UP, .22*sin(i*2.4))
		for k in 480: m.advance(1./120., to, Explorer.Motion.SPRINT, false, false, false)
		if not ground.standable(m.pos) and bad == "": bad = "from %d of 48 she is at %s" % [i, m.pos]
	check("forty-eight runs at the craft end outside it", bad == "", bad)
	var far := ground.limit(Vector3(5000., 0., 0.), Vector3.ZERO)
	check("she cannot walk out of reach of it", absf(far.length()-Regolith.REACH) < .01)

func sensor() -> void:
	var w := ex.walk
	var spot := w._out(Moonwalk.PALLET)
	var out := Regolith.way(w.heading+Moonwalk.PALLET.yaw)
	check("two sensors wait on the pallet", w.stowed().size() == 2 and w.sensors.is_empty())
	check("she reaches the pallet on foot", await go(spot+out*1.5))
	await seconds(1.)
	check("it offers one", w.offer().get("id") == "take", str(w.offer()))
	tap("foot_use")
	for i in 700:
		await frames(1)
		if w.carried != "" and not w._busy(): break
	check("she has it in her hand", w.carried == "light-1" and w.motion.burden != null and w.stowed() == ["light-2"] and not ex.stranded and not w.stranded)
	await shot("4-carried")
	check("by the lander there is nowhere to set it down", w.offer().get("id") != "deploy", str(w.offer()))
	check("she carries it clear", await go(Vector2(9., 9.)) and await go(Vector2(11., 4.), true))
	await seconds(1.2)
	check("where it can be set down", w.offer().get("id") == "deploy", str(w.offer()))
	var where := w._ahead()
	tap("foot_use")
	await seconds(.9)
	check("a save waits until she has finished", ex.why_not() != "")
	await seconds(2.)
	await shot("5-set-down")
	var s: LightSensor = w.sensors[0] if not w.sensors.is_empty() else null
	check("it stands where she set it", s != null and s.id == "light-1" and s.at.distance_to(where) < .02 and w.carried == "" and w.motion.burden == null)
	if s == null: return
	var model: Node3D = w.models["light-1"]
	check("on the ground", absf(model.position.y-drawn(s.at.x, s.at.y)) < .002, "%.4f m" % (model.position.y-drawn(s.at.x, s.at.y)))
	# The Sun's height from the two bodies' places alone.
	var v: Vessel = main.flight.vessel
	var sun: Body = main.state.body_named("Sun")
	var to: DVec3 = v.to_local(DVec3.new().sub_vectors(sun.pos, v.parent.pos), DVec3.new())
	var axes := v.ground.site_axes(v)
	var high := asin(to.dot(axes[2])/to.length())
	var want := 1361.*pow(to.length(), -2.)*sin(high)
	check("its first reading is the Sun's own on a level plate", absf(float(s.log[0][1])-want) < .01*want and want > 100., "%.1f W/m² for %.1f" % [s.log[0][1], want])
	check("the panel shows it to her", ex.panel.card.visible and ex.panel.card_now.text == "%d W/m²" % roundi(want), ex.panel.card_now.text)
	# A sensor in the craft's shadow, and one that has the Sun behind a hill.
	var shade := LightSensor.new()
	var away := -Vector2(w.sun.x, w.sun.z).normalized()
	shade.at = away*6.5
	shade.survey(w.ground)
	check("one in the lander's shadow reads nothing", shade.reading(w.sun, 1., w.disc) == 0.)
	var off := 0.
	for k in 24:
		var turn := TAU*k/24.
		var steepest := -.2
		for j in 5200:
			var r := 1.5+j*2.
			var p: Vector2 = s.at+Regolith.way(turn)*r
			var h := drawn(p.x, p.y)
			if not is_nan(h): steepest = maxf(steepest, atan2(h-drawn(s.at.x, s.at.y)-LightSensor.HEAD, r))
		var along := -s.at.dot(Regolith.way(turn))
		if along > 0. and (s.at+Regolith.way(turn)*along).length() < 4.: continue
		off = maxf(off, absf(steepest-s.sky.angles[roundi(turn/TAU*Skyline.SECTORS)]))
	check("the skyline it keeps is the ground's", off < .006, "%.4f rad out" % off)

func save_and_load() -> void:
	var w := ex.walk
	w.place(Vector2(12., 5.4), -2.)
	await seconds(.5)
	var before := stage()
	check("a save of it is a sound one", SaveGame.validate("expedition", before) == "", SaveGame.validate("expedition", before))
	check("the list says where she is", "on the Moon" in SaveGame.capture(main, "expedition").summary, SaveGame.capture(main, "expedition").summary)
	main.open_save_browser("expedition", "save")
	main.save_game("expedition", 0, "By the sensor")
	check("and it is written", SaveStore.list("expedition")[0].status == "ok")
	var kept: Dictionary = SaveStore.read("expedition", 0).save.state
	check("what is read back is what was kept", same(before, kept) == "", same(before, kept))
	watch = false
	main.quit_to_start()
	main.title_reel.stop()
	main.reset_stage()
	check("after quitting nothing of it is left", not main.flight.active and ex.walk == null and ex.she == null and main.flight.party == null and ex.held.is_empty())
	main.load_game("expedition", 0)
	check("she is back out there", await settled() and ex.at == Expedition.At.OUT and ex.walk.on_foot)
	# The frames since the load are the only time that has passed.
	var after := stage()
	var frozen := pared(before)
	var now := pared(after)
	check("the same lander, to the bit", same(craft_of(frozen), craft_of(now)) == "", same(craft_of(frozen), craft_of(now)))
	check("she stands where she stood", absf(after.expedition.at[0]-before.expedition.at[0])+absf(after.expedition.at[1]-before.expedition.at[1]) < 1e-5
		and absf(after.expedition.yaw-before.expedition.yaw) < 1e-5)
	check("the sensor and its record", same(before.expedition.instruments, after.expedition.instruments) == "", same(before.expedition.instruments, after.expedition.instruments))
	check("and her footprints", same(before.expedition.prints, after.expedition.prints) == "" and not after.expedition.prints.is_empty())
	watch = true
	await shot("6-loaded")

# The lander less what a second of standing there moves on: its clocks and its place on a turning Moon.
func craft_of(s: Dictionary) -> Dictionary:
	var row: Dictionary = Expedition.lander(s.expedition).duplicate(true)
	for key in ["met", "coord", "clock_delta", "time_rate", "r", "v", "q", "events"]: row.flight.erase(key)
	return row

# The preview: another world looked at, stood on, and left, with everything here as it was.
func look_elsewhere() -> void:
	var before := stage()
	var id: String = Expedition.lander(before.expedition).id
	tap("foot_atlas")
	check("M opens the map of worlds", main.explore_map.visible and main.state.app_mode == "explore")
	check("nothing of the walk runs behind it", not main.flight.active and ex.walk == null and not ex.active)
	check("the expedition waits, unchanged", same(before, ex.held) == "", same(before, ex.held))
	check("the map's way out is back to her", "expedition" in main.explore_map.back_b.text)
	await frames(30)
	main.enter_world(main.state.body_named("Mars"))
	await frames(30)
	main.showcase.stand()
	for i in 200:
		main.animate(DT)
		await get_tree().process_frame
		if main.showcase.visit != null and main.showcase.visit.ready: break
	check("Mars can be stood on meanwhile", main.showcase.active and main.showcase.visit != null)
	check("a save made there is hers", SaveGame.kind_now(main) == "expedition" and same(before, SaveGame.capture(main, "expedition").state) == "")
	main.set_app_mode("explore")
	await frames(20)
	check("the clock has not moved for her", ex.held.expedition.clock == before.expedition.clock)
	main.leave_explore_map()
	check("back brings her back", await settled() and ex.active and ex.at == Expedition.At.OUT and ex.held.is_empty())
	var after := stage()
	check("to the same lander", Expedition.lander(after.expedition).id == id and same(craft_of(pared(before)), craft_of(pared(after))) == "",
		same(craft_of(pared(before)), craft_of(pared(after))))
	check("the same sensor", same(before.expedition.instruments, after.expedition.instruments) == "")
	check("and the same moment", after.expedition.clock-before.expedition.clock < 1.5, "%.2f s" % (after.expedition.clock-before.expedition.clock))
	# By way of the sandbox, too, and from the lander.
	main.set_app_mode("sandbox")
	check("the sandbox keeps her waiting as well", not ex.held.is_empty() and not main.flight.active)
	await frames(10)
	main.set_app_mode("expedition")
	check("and gives her back", await settled() and same(before.expedition.instruments, stage().expedition.instruments) == "")

func record() -> void:
	# Two histories of the same half day: one played through, one saved and loaded on the way.
	check("she walks back to the lander", await go(ex.walk._out(Moonwalk.LADDER)+Regolith.way(ex.walk.heading)*.8, true))
	await seconds(1.)
	tap("foot_use")
	for i in 600:
		await frames(1)
		if ex.at == Expedition.At.ABOARD and ex.fading == 0.: break
	check("and climbs in", ex.at == Expedition.At.ABOARD and not ex.walk.on_foot and not ex.walk.stranded)
	await shot("7-aboard")
	var start := stage()
	var ends := []
	for split in [false, true]:
		await main.restore_save("expedition", start.duplicate(true))
		await settled()
		ex.wait(true)
		for part in 2:
			await frames(360)
			if split and part == 0:
				var half := stage()
				await main.restore_save("expedition", half)
				await settled()
				ex.wait(true)
		ex.wait(false)
		ends.append(ex.walk.sensors[0].log.duplicate(true))
	var hours: float = ends[0][-1][0]/3600.
	check("half a day goes by in twelve seconds", hours > 11. and hours < 13., "%.1f h" % hours)
	check("with a reading every half hour", range(1, ends[0].size()).all(func(i): return absf(ends[0][i][0]-ends[0][i-1][0]-LightSensor.EVERY) < 1e-6), str(ends[0].size()))
	# A lunar day is 29.53 of ours, so the Sun goes 0.508° an hour, give or take a ninth
	# for the Moon's uneven month, and lowers by the share of that which points down.
	var level := asin(clampf(ends[0][0][1]/1361.*pow(sun_distance(), 2.), 0., 1.))
	var sank := (level-asin(clampf(ends[0][16][1]/1361.*pow(sun_distance(), 2.), 0., 1.)))/8.
	check("the afternoon Sun sinks at the lunar rate in them", absf(sank/(deg_to_rad(.508)*cos(deg_to_rad(24.3)))-1.) < .12, "%.3f° an hour" % rad_to_deg(sank))
	var worst := 0.
	for i in mini(ends[0].size(), ends[1].size()): worst = maxf(worst, absf(ends[0][i][1]-ends[1][i][1]))
	check("a save on the way leaves the record alone", absi(ends[0].size()-ends[1].size()) <= 1 and worst < .02, "%d and %d rows, %.4f W/m²" % [ends[0].size(), ends[1].size(), worst])
	var v: Vessel = main.flight.vessel
	var under := v.ground.site_point(v, v.r)
	var leans := DQuat.rotate(DVec3.new(0., 1., 0.), v.q).dot(DQuat.nrm(v.r.clone()))
	check("the lander has not crept or leaned", absf(v.height_above_ground()) < .01 and v.phase == Vessel.PHASE.LANDED and Vector2(under.x, under.z).length() < .05
		and leans > .99999, "%.2f m off, %.5f upright" % [Vector2(under.x, under.z).length(), leans])
	# On to sunset, which the ridges in the west bring before the horizon would.
	var s: LightSensor = ex.walk.sensors[0]
	ex.wait(true)
	for i in 2400:
		await frames(1)
		if float(s.log[-1][1]) == 0.: break
	await frames(60)
	ex.wait(false)
	var dark := range(s.log.size()).filter(func(i): return s.log[i][1] == 0.)
	check("the record runs on into the night", not dark.is_empty() and range(dark[0], s.log.size()).all(func(i): return s.log[i][1] == 0.) and ex.walk.sun.y < sin(deg_to_rad(8.)))
	if not dark.is_empty():
		var last: float = s.log[dark[0]-1][1]
		print("     dark after %.1f h, last light %.0f W/m², the skyline at %.1f°" % [s.log[dark[0]][0]/3600., last, rad_to_deg(s.sky.under(ex.walk.sun).x)])

func sun_distance() -> float:
	var v: Vessel = main.flight.vessel
	return main.state.body_named("Sun").pos.distance_to(v.parent.pos)

func reboard() -> void:
	var fuel: Array = main.flight.vessel.stages.map(func(s): return [s.prop, s.rcs_prop, s.attached])
	tap("foot_use")
	await seconds(1.4)
	check("she steps out again", ex.at == Expedition.At.OUT and ex.walk.on_foot)
	tap("foot_use")
	for i in 600:
		await frames(1)
		if ex.at == Expedition.At.ABOARD and ex.fading == 0.: break
	check("and boards the same craft", ex.at == Expedition.At.ABOARD and Expedition.lander(ex.capture()).id == Expedition.LANDER
		and same(fuel, main.flight.vessel.stages.map(func(s): return [s.prop, s.rcs_prop, s.attached])) == "")
	check("its sensor still stands outside", ex.walk.sensors.size() == 1 and ex.walk.stowed() == ["light-2"])
	check("she was never carried where she could not walk", not ex.walk.stranded and not ex.stranded)
	check("her boots stay on the drawn ground", worst_boot < .003, "%.1f mm" % (1000.*worst_boot))
	check("and do not slide on it", worst_slip < .004, "%.1f mm" % (1000.*worst_slip))
	check("the camera stays out of the craft", worst_eye > .02, "%.0f mm" % (1000.*worst_eye))
	check("and the craft never hides her for long", worst_hidden < 20, "%d frames" % worst_hidden)
	check("her body stays out of the craft", worst_in < .02, "%.1f mm in" % (1000.*worst_in))
	check("what she carries keeps clear of her legs, walking and loping", closest > .01, "%.0f mm" % (1000.*closest))
	check("and of the ground, standing and crouched", lowest > .05 and lowest < .5, "%.0f mm" % (1000.*lowest))
	check("her hand stays on what it carries", worst_hand < .006, "%.1f mm off" % (1000.*worst_hand))

func refused() -> void:
	var good := stage()
	var no := func(what: String, change: Callable) -> void:
		var s := good.duplicate(true)
		change.call(s.expedition)
		check("refuses "+what, SaveGame.validate("expedition", s) != "")
	check("the state as it stands is sound", SaveGame.validate("expedition", good) == "")
	no.call("the same sensor twice", func(e): e.instruments.append(e.instruments[0].duplicate(true)))
	no.call("a sensor set down and in her hand", func(e):
		e.seat = ""
		e.carried = "light-1")
	no.call("a sensor nobody brought", func(e): e.instruments[0].id = "light-9")
	no.call("a sensor inside the lander", func(e): e.instruments[0].at = [0.2, 0.1])
	no.call("a record that runs backward", func(e): e.instruments[0].log.append([-4., 10.]))
	no.call("a record with no number in it", func(e): e.instruments[0].log[0][1] = "bright")
	no.call("no lander", func(e): e.craft.pop_back())
	no.call("another craft in its place", func(e): e.craft[1].vehicle = "ranger")
	no.call("a lander in flight", func(e): e.craft[1].flight.phase = "descent")
	no.call("a lander on another world", func(e): e.craft[1].flight.parent = 0)
	no.call("a lander with no ground under it", func(e): e.craft[1].site.lat = NAN)
	no.call("the terrace with instruments", func(e):
		e.place = "terrace"
		e.body = "Earth"
		e.craft.pop_back())
	no.call("her standing in the engine", func(e):
		e.seat = ""
		e.at = [0., 0.])
	no.call("the shuttle's seat on the Moon", func(e): e.seat = "shuttle-1:port")
	no.call("footprints that are not", func(e): e.prints = [[1., 2.]])
	no.call("a field it does not know", func(e): e.fuel = 3)
	# A save from before there was a Moon.
	var old := {"version": 1, "system": "solar", "body": "Earth", "place": "terrace", "at": [1.6, -3.1], "yaw": 0.3, "seat": "", "ownEyes": true,
		"look": Appearance.standard(), "clock": 12.0, "craft": [Expedition.PARKED.duplicate()]}
	check("an expedition saved by stage 1 still loads", Expedition.error(old, []) == "" and Expedition.upgraded(old).version == Expedition.VERSION, Expedition.error(old, []))

func leaving() -> void:
	watch = false
	main.quit_to_start()
	main.title_reel.stop()
	main.reset_stage()
	var counts := []
	for round_ in 3:
		main._start("expedition", true)
		await settled()
		ex._to_moon()
		await settled()
		ex.walk.step_out()
		ex.at = Expedition.At.OUT
		await frames(30)
		main.set_app_mode("explore")
		await frames(5)
		main.leave_explore_map()
		await settled()
		main.quit_to_start()
		main.title_reel.stop()
		main.reset_stage()
		for i in 6: await get_tree().process_frame
		counts.append([Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
			Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)])
	check("going and coming back leaves nothing behind", counts[2] == counts[1], str(counts))
	var c := SurfaceStats.calls
	check("every surveyed ground and site was let go", int(c.get("ground_init", 0)) > 0 and c.get("ground_init", 0) == c.get("ground_dispose", 0)
		and c.get("site_init", 0) == c.get("site_dispose", 0), str(c))
