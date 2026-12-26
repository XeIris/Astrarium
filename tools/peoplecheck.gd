extends "res://tools/campuscheck.gd"

# The people at Trade: that a day of theirs is the same however one comes to it, that nobody is anywhere a person could not
# be, and how they and she, her car and the doors get on. State and distances, so headless.
# `part=day` needs no scene; `part=meet` is with her there, on foot, and `part=wheel` with her car, the doors and the rain.
#   Godot --headless --path . res://tools/peoplecheck.tscn -- settings=default title=0 part=day

const Crowd := preload("res://sim/expedition/people/crowd.gd")
const Folk := Crowd.Folk
const Moves := Crowd.Moves
const Haunts := Crowd.Haunts
const Rounds := Crowd.Rounds
const L := Crescent.LEVEL
var crowd: Crowd

func _ready() -> void:
	OS.add_logger(catcher)
	for a in OS.get_cmdline_user_args(): if a.begins_with("part="): part = a.trim_prefix("part=")
	if part in ["", "day"]:
		steps()
		looks()
		day()
	if part != "day":
		dir = OS.get_temp_dir().path_join("astrarium-peoplecheck-%d" % OS.get_process_id())
		_wipe(dir)
		SaveStore.dir = dir
		main = load("res://main.tscn").instantiate()
		add_child(main)
		main.set_process(false)
		for i in 3: await get_tree().process_frame
		SaveStore.dir = dir
		ex = main.expedition
		await begin()
		check("there is nobody before she has come near", ex.campus.crowds.is_empty())
		await to_trade()
		if part in ["", "meet"]:
			await come_and_go()
			await in_her_way()
			await beside_her()
		if part in ["", "wheel"]:
			await doors()
			await at_the_wheel()
			await rain()
			await elsewhere()
		_wipe(dir)
	for i in 3: await get_tree().process_frame
	for error in catcher.take(): check("engine: " + str(error), false)
	print("PEOPLECHECK DONE checks=%d failures=%d" % [checks, failures])
	get_tree().quit(1 if failures else 0)

# WITHOUT A SCENE

# The bank of what they do: a foot that is down stays where it is while the body goes on over it.
func steps() -> void:
	var picture: Image = load(Moves.FILE)
	check("the picture of what they do is as long as its table", picture.get_size() == Vector2i(Moves.JOINTS*3, Moves.rows*2), str(picture.get_size()))
	var model := (load(Folk.MODEL) as PackedScene).instantiate()
	for build in 2:
		var bones: Skeleton3D = model.find_child(Moves.BUILDS[build].capitalize(), true, false).find_children("*", "Skeleton3D", true, false)[0]
		for clip: String in Moves.CLIPS:
			var n: int = Moves.CLIPS[clip][0]
			var sunk := 0.0
			var slid := 0.0
			var steps_ := 0
			for side: String in ["l", "r"]:
				var toe := -1
				for i in bones.get_bone_count(): if bones.get_bone_name(i).to_lower().contains("toe") and bones.get_bone_name(i).to_lower().ends_with(side): toe = i
				if toe < 0:
					check("the skeleton has toes", false)
					return
				# The model is measured from bare feet, and stands on soles this thick.
				var from := bones.get_bone_global_rest(toe).origin*Vector3(1, 0, 1)-Vector3(0, .034, 0)
				var was := Vector3.INF
				var along := 0.0
				for f in 2*n+1:
					var p := _posed(picture, build, clip, float(f%n)/n, toe, from)
					sunk = minf(sunk, p.y)
					if clip in Moves.ONCE or not clip.begins_with("sit") and Moves.stride(clip) == 0.0: continue
					if Moves.stride(clip) == 0.0: continue
					if p.y < .012 and was != Vector3.INF:
						along += p.z-was.z+Moves.stride(clip)/n
						slid = maxf(slid, absf(along))
					elif was == Vector3.INF and p.y < .012:
						along = 0.0
						steps_ += 1
					was = p if p.y < .012 else Vector3.INF
			check("%s, %s: no foot goes through the floor" % [Moves.BUILDS[build], clip], sunk > -.02, "%.1f mm" % (1000.0*sunk))
			if Moves.stride(clip) > 0.0: check("%s, %s: a foot that is down stays there" % [Moves.BUILDS[build], clip], slid < .02 and steps_ >= 2, "%.1f mm, %d steps" % [1000.0*slid, steps_])
	model.free()

func _posed(picture: Image, build: int, clip: String, u: float, bone: int, p: Vector3) -> Vector3:
	var row := int(Moves.row(clip, u, build))
	var out := Vector3.ZERO
	for i in 3:
		var c := picture.get_pixel(bone*3+i, row)
		out[i] = c.r*p.x+c.g*p.y+c.b*p.z+c.a
	return out

func looks() -> void:
	Folk.stock()
	var seen := {}
	var missing := []
	var grey := 0
	for i in 400:
		var who := Folk.look(i, .5)
		seen[str(who.parts)+str(who.colours)] = true
		grey += int(who.colours.hair in Folk.GREYS)
		for part_: String in who.parts: if not Folk._parts[who.build].has(part_) and not missing.has([who.build, part_]): missing.append([who.build, part_])
	check("four hundred people are four hundred people", seen.size() > 395, str(seen.size()))
	check("and whatever they wear has been made", missing.is_empty(), str(missing))
	check("some of them are old", grey in range(40, 200), str(grey))
	var who := Folk.look(7, .5)
	check("somebody looks the same tomorrow", str(who) == str(Folk.look(7, .5)))
	var made := Folk.mesh(who)
	var many: int = made.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3
	check("a person is some fifteen thousand triangles", many in range(7000, 21000), str(many))
	check("with simpler ones for further off", made.surface_get_format(0) != 0 and RenderingServer.mesh_get_surface(made.get_rid(), 0).has("lods") if DisplayServer.get_name() != "headless" else true)

func day() -> void:
	var on := HarbourPark.new()
	# They open for whoever comes.
	for gate in on.gates: gate.open = 1.0
	var haunts := Haunts.new(on, Crowd.PLACES.trade.plan())
	var lost := []
	for i in haunts.spots.size(): if haunts.way(Vector2(48.0, 212.0), haunts.spots[i].via).is_empty(): lost.append(haunts.spots[i].via)
	check("there is a way to every place they can take", lost.is_empty() and haunts.spots.size() > 200, "%d of %d: %s" % [lost.size(), haunts.spots.size(), lost.slice(0, 4)])
	for wet: bool in [false, true]:
		var rounds := Rounds.new(haunts, 3, wet)
		var name_ := "a wet day" if wet else "a dry day"
		check("%s is planned the same twice" % name_, _told(rounds) == _told(Rounds.new(haunts, 3, wet)))
		_walk_through(on, haunts, rounds, name_, wet)

func _told(rounds: Rounds) -> int:
	var out := []
	for v in rounds.visits: out.append([v.id, v.from, v.to, v.pace, v.plan])
	return hash(out)

# Four hours of it, second by second for whoever walks and by the quarter minute for the rest.
func _walk_through(on: Precinct, haunts: Haunts, rounds: Rounds, name_: String, wet: bool) -> void:
	var day0 := 3.0*24.0*Rounds.HOUR
	var there := []
	for v in rounds.visits:
		if v.to < day0+11.0*Rounds.HOUR or v.from > day0+15.0*Rounds.HOUR: continue
		if not rounds.prepare(v): check("%s: everybody finds their way" % name_, false, str(v.plan))
		else: there.append(v)
	var states := {}
	for v in there: states[v.id] = v.folk.map(func(_w): return Rounds.State.new())
	var worst := {"wall": 0.0, "off": 0, "close": INF, "same": 0, "jump": 0.0, "roof": 0}
	var where := {"wall": "", "close": "", "jump": "", "off": ""}
	var most := 0
	var least := 1000
	var kinds := {}
	var last := {}
	var other := Rounds.State.new()
	for n in 960:
		var t := day0+11.0*Rounds.HOUR+n*15.0
		var held := {}
		var many := 0
		var stands: Array[Vector2] = []
		for v in there:
			for k in v.folk.size():
				var s: Rounds.State = states[v.id][k]
				if not rounds.at(v, k, t, s): continue
				many += 1
				kinds[s.clip] = kinds.get(s.clip, 0)+1
				# Asked for out of the blue it is the same.
				other.leg = 0
				rounds.at(v, k, t, other)
				if other.at != s.at or other.clip != s.clip or other.u != s.u: worst.same += 1
				if absf(on.height(s.at.x, s.at.y)-L) > .03:
					worst.off += 1
					where.off = str(s.at)
				var push := on.shove(Vector3(s.at.x, L, s.at.y), .14, 1.5).length()
				if s.sits or s.clip == "down": push = 0.0
				if push > worst.wall:
					worst.wall = push
					where.wall = "%s %s, %s of %d, %.1f of %.1f m" % [s.clip, s.at, k, v.folk.size(), s.along, v.legs[s.leg].long]
				if s.spot >= 0 and haunts.spots[s.spot].kind != "end":
					if held.has(s.spot): worst.close = 0.0
					held[s.spot] = true
					# Whoever sits is behind where they stood.
					var body := s.at-(Vector2(sin(s.yaw), cos(s.yaw))*Moves.AHEAD if s.sits else Vector2.ZERO)
					for p in stands:
						if p.distance_to(body) < worst.close:
							worst.close = p.distance_to(body)
							where.close = "%s %s" % [s.clip, s.at]
					stands.append(body)
					if wet and not haunts.spots[s.spot].roof: worst.roof += 1
		most = maxi(most, many)
		least = mini(least, many)
	# A step at a time: nobody is ever anywhere but beside where they just were.
	for v in there.slice(0, 40):
		for k in v.folk.size():
			var s := Rounds.State.new()
			var was := Vector2.INF
			var t: float = v.from
			while t < v.to:
				if not rounds.at(v, k, t, s): break
				if was != Vector2.INF and s.at.distance_to(was)/.2 > worst.jump:
					worst.jump = s.at.distance_to(was)/.2
					where.jump = "%s at %s, %d of %d, %.1f of %.1f m" % [s.clip, s.at, k, v.folk.size(), s.along, v.legs[s.leg].long]
				was = s.at
				t += .2
	check("%s: %s about at midday" % [name_, "a few" if wet else "some fifty people"], (least >= 6 and most <= 34) if wet else (least >= 38 and most <= 72), "%d to %d" % [least, most])
	check("%s: any moment of it can be asked for on its own" % name_, worst.same == 0, str(worst.same))
	check("%s: on the ground that was laid" % name_, worst.off == 0, "%d, %s" % [worst.off, where.off])
	check("%s: nobody is in a wall" % name_, worst.wall < .05, "%.2f m, %s" % [worst.wall, where.wall])
	check("%s: nor where somebody else is" % name_, worst.close > .5, "%.2f m, %s" % [worst.close, where.close])
	check("%s: nobody jumps" % name_, worst.jump < 2.9, "%.1f m/s, %s" % [worst.jump, where.jump])
	if wet: check("%s: whoever stays, stays under a roof" % name_, worst.roof == 0, str(worst.roof))
	else: check("%s: they walk, sit, talk, lean on the rail and look at their phones" % name_, ["stroll", "sit", "sit_tell", "rail", "hear", "sit_phone", "amble", "phone", "text"].all(func(c): return kinds.get(c, 0) > 10), str(kinds))

# WITH HER

func to_trade() -> void:
	ex._build_around("trade")
	ex.campus.need("trade")
	ex.campus.need(Campus.CARS)
	ex._go_to("trade")
	ex.campus.skies.ask("fair", "noon")
	ex.motion.move_to(ex.ground)
	ex.motion.stand(Vector3(48, L, 214), 0.0)
	await frames(3)
	crowd = ex.campus.crowds[0]
	# Another hour, and those round her are there when the view comes back: as many as half a second makes, few on a busy machine.
	ex.campus.skies.ask("fair", "evening")
	var since := Time.get_ticks_msec()
	await frames(1)
	print("  another hour takes %d ms" % (Time.get_ticks_msec()-since))
	var many := crowd.parties.size()
	ex.campus.skies.ask("fair", "noon")
	await frames(1)
	check("at another hour those near her are there at once", many > 2 and crowd.parties.size() > 2, "%d, %d" % [many, crowd.parties.size()])
	await frames(2)
	crowd.settle()
	await frames(1)
	# Those of the other hours are freed between frames.
	for i in 2: await get_tree().process_frame

# Somebody who does that and has room before them, but none of `but`.
func someone(clip: String, far := 3.0, but := []) -> Array:
	for p: Crowd.Party in crowd.parties.values():
		if p.lag > 0.0 or p.asked: continue
		for b in p.bodies: if b.shown and b.clip == clip and not but.has(b) and (b.state.going == 1.0 or Moves.stride(clip) == 0.0) and (clip == "sit" or crowd.on.standable(Vector3(b.at.x, L, b.at.y)+Basis(Vector3.UP, b.yaw)*Vector3(0, 0, far))): return [p, b]
	return []

func _time() -> float:
	return ex.campus.skies.hours()*Rounds.HOUR

func come_and_go() -> void:
	var many := 0
	for p: Crowd.Party in crowd.parties.values(): many += p.bodies.size()
	check("some fifty people are at Trade at noon", many in range(38, 80), str(many))
	check("and every one of them is drawn", crowd.get_child_count() == many, str(crowd.get_child_count()))
	# Out of everybody's way, a minute as it comes and the same minute jumped to.
	ex.motion.stand(Vector3(10, L, 170), 0.0)
	await frames(2)
	var since := Time.get_ticks_usec()
	for i in 200: crowd.attend(1e-5, ex.campus._frame*main.pipe.model_cam.transform, ex.campus._frame*ex.motion.pos)
	print("  a frame of them costs %.2f ms of script" % ((Time.get_ticks_usec()-since)/200000.0))
	await seconds(40.0)
	var there := {}
	for p: Crowd.Party in crowd.parties.values(): if p.lag == 0.0: for k in p.bodies.size(): if p.bodies[k].aside == Vector2.ZERO: there[[p.visit.id, k]] = p.bodies[k].at
	crowd._clear()
	await frames(1)
	crowd.settle()
	await frames(1)
	var off := 0.0
	var both := 0
	for p: Crowd.Party in crowd.parties.values():
		for k in p.bodies.size():
			if not there.has([p.visit.id, k]): continue
			both += 1
			off = maxf(off, there[[p.visit.id, k]].distance_to(p.bodies[k].at))
	check("they are where they would be if she had only now come", both > 25 and off < .12, "%d people, %.2f m" % [both, off])

func in_her_way() -> void:
	# Somebody who stands and talks: she cannot walk through them.
	var one := someone("hear")
	if one.is_empty(): one = someone("rail")
	check("somebody stands about", not one.is_empty())
	if one.is_empty(): return
	var b: Crowd.Someone = one[1]
	var back := Basis(Vector3.UP, b.yaw)*Vector3(0, 0, -2.4)
	var at := Vector3(b.at.x, L, b.at.y)
	ex.motion.stand(at+back, b.yaw)
	await frames(2)
	press("foot_forward", true)
	ex.yaw = b.yaw
	var least := INF
	for i in 120:
		await frames(1)
		ex.yaw = b.yaw
		least = minf(least, Vector2(ex.motion.pos.x, ex.motion.pos.z).distance_to(b.at))
	press("foot_forward", false)
	check("she cannot walk through somebody", least > .30, "%.2f m" % least)
	var from := ex.motion.pos
	await go(at+back*1.4, false, .5)
	check("and can turn and go", ex.motion.pos.distance_to(from) > .6, "%.2f m" % ex.motion.pos.distance_to(from))
	# In front of somebody who walks: they go round her, or wait and go home, and never through.
	var tried := 0
	var passed := 0
	least = INF
	var looked := 0
	var met := []
	for round_ in 40:
		if tried == 6: break
		var walks := []
		for clip: String in ["stroll", "amble", "brisk", "behind"]:
			walks = someone(clip, 4.0, met)
			if not walks.is_empty() and walks[1].state.going == 1.0 and walks[0].visit.legs[walks[1].state.leg].long-walks[1].state.along > 14.0: break
			walks = []
		if walks.is_empty():
			await seconds(6.0)
			continue
		tried += 1
		var w: Crowd.Someone = walks[1]
		met.append(w)
		var way := Vector2(sin(w.yaw), cos(w.yaw))
		var spot := w.at+way*4.0
		ex.motion.stand(Vector3(spot.x, L, spot.y), w.yaw+PI)
		var by := false
		var turned := false
		var must := false
		for i in 200:
			await seconds(.06)
			if not is_instance_valid(w.node): break
			least = minf(least, w.at.distance_to(spot))
			turned = turned or w.glance > 0.0
			must = must or w.meets and w.rests <= 0.0
			by = by or (w.at-spot).dot(way) > .5
			if by: break
		passed += int(by)
		looked += int(turned or not must)
		ex.motion.stand(Vector3(10, L, 170), 0.0)
		await seconds(1.0)
	check("whoever comes her way goes round her", tried >= 4 and passed >= tried-1, "%d of %d" % [passed, tried])
	check("and keeps half a metre off", least > .50, "%.2f m" % least)
	check("and has seen her", looked >= tried-1, "%d of %d" % [looked, tried])

func beside_her() -> void:
	# Beside whoever sits on a bench, not on their lap.
	var found := false
	for p: Crowd.Party in crowd.parties.values():
		for b in p.bodies:
			if found or not b.state.sits or b.state.spot < 0 or p.bodies.size() > 1: continue
			var spot := crowd.haunts.spots[b.state.spot]
			if ex.ground.props[spot.of].id != "bench": continue
			found = true
			ex.motion.stand(Vector3(spot.at.x, L, spot.at.y)+Basis(Vector3.UP, spot.yaw)*Vector3(0, 0, .5), 0.0)
			await frames(2)
			var seat := ex._bench()
			var her: Vector3 = seat.bench.origin if not seat.is_empty() else Vector3.INF
			var they: Vector3 = Vector3(spot.at.x, L, spot.at.y)-Basis(Vector3.UP, spot.yaw)*Vector3(0, 0, Moves.AHEAD)
			check("she is offered the seat beside somebody and not the one they are in", seat.is_empty() or Vector2(her.x-they.x, her.z-they.z).length() > .55, "%.2f m" % Vector2(her.x-they.x, her.z-they.z).length())
	if not found: print("  nobody sat alone on a bench")

func doors() -> void:
	# Somebody on their way through the exhibition's door: it is open by the time they are in it.
	ex.motion.stand(Vector3(10, L, 170), 0.0)
	var glass: Precinct.Gate = null
	for gate in ex.ground.gates: if gate.kind == "glass" and absf(gate.at.z-268.0) < 1.5 and absf(gate.at.x-66.0) < 3.0: glass = gate
	check("the exhibition has its door", glass != null)
	if glass == null: return
	var through := 0
	var least := 1.0
	for i in 900:
		await seconds(.25)
		for p: Crowd.Party in crowd.parties.values():
			for b in p.bodies:
				if absf(b.at.y-glass.at.z) < .5 and absf(b.at.x-glass.at.x) < 2.5:
					through += 1
					least = minf(least, glass.open)
		if through > 6: break
	check("a door opens for them as it does for her", through > 0 and least > .55, "%d, %.2f open" % [through, least])

func at_the_wheel() -> void:
	# Straight at somebody who stands on open ground.
	var car := Motorcar.new("trade:check", "motor", Vector3.ZERO, 0.0)
	var hits := 0
	var tried := 0
	var gap := INF
	for p: Crowd.Party in crowd.parties.values():
		if tried == 3: break
		var b := p.bodies[0]
		if b.state.clip not in ["hear", "tell", "show", "stand", "phone", "folded"] or b.state.going > 0.0: continue
		for turn in 8:
			var way := Vector2.from_angle(TAU*turn/8.0)
			var clear := true
			for s in 15: clear = clear and ex.ground.shove(Vector3(b.at.x+way.x*(s+1.0), L, b.at.y+way.y*(s+1.0)), 1.1, 1.6) == Vector2.ZERO and ex.ground.built(b.at+way*(s+1.0))
			if not clear: continue
			tried += 1
			var from := Vector3(b.at.x+way.x*14.0, L, b.at.y+way.y*14.0)
			var home := Crescent.frame("trade")
			var ahead := home.basis*Vector3(-way.x, 0, -way.y)
			car.at = home*from
			car.yaw = atan2(-ahead.x, -ahead.z)
			car.settle(ex.campus.ground_at)
			car.velocity = ahead*8.0
			ex.campus.cars.cars[car.id] = car
			ex.campus.cars.driven = car
			for i in 360:
				car.ahead = 1.0
				crowd.attend(1.0/60.0, ex.campus._frame*main.pipe.model_cam.transform, Vector3.INF)
				for k in 2: ex.campus.cars.tick(1.0/120.0)
				var into := Transform3D(Basis(Vector3.UP, car.yaw), car.middle()).affine_inverse()
				for q: Crowd.Party in crowd.parties.values():
					for other in q.bodies:
						if not other.shown or other.state.sits: continue
						var at := into*(home*Vector3(other.at.x, L, other.at.y))
						var box: Vector3 = car.spec.box
						var d := Vector2(maxf(0.0, absf(at.x)-box.x), maxf(0.0, absf(at.z)-box.y)).length()
						gap = minf(gap, d)
						hits += int(d < .12)
				if car.still() and i > 90: break
			break
	ex.campus.cars.driven = null
	ex.campus.cars.cars.erase(car.id)
	check("her car stops for people, and they step back", tried > 0 and hits == 0, "%d times, %.2f m" % [tried, gap])

func rain() -> void:
	ex.motion.stand(Vector3(10, L, 170), 0.0)
	await seconds(1.0)
	var before := crowd.parties.size()
	ex.campus.skies.asked = "storm"
	await seconds(60.0)
	var out := 0
	var many := 0
	for p: Crowd.Party in crowd.parties.values():
		for b in p.bodies:
			many += 1
			if b.state.spot >= 0 and b.state.going == 0.0 and not crowd.haunts.spots[b.state.spot].roof and crowd.haunts.spots[b.state.spot].kind != "end": out += 1
	check("when it rains nobody stays out in it", out == 0 and before > 15, "%d of %d" % [out, many])
	await seconds(150.0)
	many = 0
	for p: Crowd.Party in crowd.parties.values(): many += p.bodies.size()
	check("and those who come then find a roof", many in range(4, 40), str(many))
	ex.campus.skies.asked = "fair"
	await seconds(2.0)

func elsewhere() -> void:
	ex._build_around("research")
	ex.campus.need("research")
	ex._go_to("research")
	ex.motion.move_to(ex.ground)
	ex.motion.stand(Vector3(134, L, 200), 0.0)
	await frames(4)
	await get_tree().process_frame
	await get_tree().process_frame
	check("nobody is there once she has gone", crowd.parties.is_empty() and crowd.get_child_count() == 0 and crowd.rounds == null, "%d, %d" % [crowd.parties.size(), crowd.get_child_count()])
	check("and nobody lives anywhere else yet", ex.campus.crowds.size() == 1)
