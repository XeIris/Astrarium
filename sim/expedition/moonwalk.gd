class_name Moonwalk
extends RefCounted

# Her on foot beside a landed craft. The flight owns the craft, the clock and the ground
# it drew. The Expedition owns what is saved. This has her body, the keys and the camera
# while she is outside, and nothing else. Metres in the walk's frame (Regolith).

const Burden := preload("res://sim/character/burden.gd")
const TICK := 1./120.
const EARTH := 9.81
## Views as in Expedition: she walks with the camera a little further off out here.
const VIEW := {"pitch": .13, "dist": 3.7, "side": .42, "up": 1.28, "fov": 50.}
const ABOARD := {"pitch": .06, "dist": 14.5, "up": 3.3, "fov": 42.}
## How far off the craft an instrument has to stand, from its middle.
const CLEAR := 6.
const REACH := 1.7
## Her eyes, and the camera, open up to a grey ground under a low Sun.
const EXPOSURE := 2.3
## Where things are round the craft, turned with it: straight out from the ladder is 0.
const LADDER := {"yaw": 0., "out": 5.35}
const PALLET := {"yaw": -.62, "out": 4.55}
const KIT := ["light-1","light-2"]

var flight: Spaceflight
var main
var ground: Regolith
var she: Explorer
var motion: Explorer.Motion
var root := Node3D.new()
var prints := Footprints.new()
var pallet: Node3D
var on_foot := false
var yaw := 0.
var pitch: float = VIEW.pitch
var dist: float = VIEW.dist
var eye := Vector3.ZERO
## How much of the camera's distance the craft leaves it.
var _camera_room := 1.
var errand := {}
var stranded := false
## Instruments standing on the ground, and the one in her hand by id, or "".
var sensors: Array[LightSensor] = []
var carried := ""
## Every instrument's model by id, standing, carried or still on the pallet.
var models := {}
## Toward the Sun in the walk's frame, its flux in the Earth's and its angular radius.
var sun := Vector3.UP
var flux := 1.
var disc := .00465
## Way of the craft's ladder: its forward leg.
var heading := 0.
var _coord := 0.
var _remainder := 0.
var _idle := 0.
var _frame_y := 0.
var _lit := 1.
## Whether the Sun is over the hills where she stands, looked up a few times a second.
var _open := 1.
var _look_again := 0.
## The hills round the craft, and the wall that carries their shade up it.
var _hills: Skyline
var _wall := MeshInstance3D.new()
var _mixed := []

func _init(from: Spaceflight, orchestrator, explorer: Explorer) -> void:
	flight = from
	main = orchestrator
	she = explorer
	var v := flight.vessel
	var g := v.ground
	var axes := g.site_axes(v)
	var fore := DQuat.rotate(DVec3.new(1.,0.,0.),v.q)
	heading = atan2(fore.dot(axes[1]),fore.dot(axes[3]))
	var under := g.site_point(v,v.r)
	ground = Regolith.new(Rover.SiteGround.new(g.relief.grids,g.patch_y,g.relief.radius_m,false),Vector2(under.x,under.z),heading)
	var along := Regolith.way(heading+PALLET.yaw+PI*.5)
	for i in [-.28,.28]: ground.posts.append([_out(PALLET)+along*i,.28])
	motion = Explorer.Motion.new(0.,ground)
	root.name = "Moonwalk"
	root.add_child(she)
	root.add_child(prints.node)
	pallet = _pallet()
	root.add_child(pallet)
	var spot := _out(PALLET)
	pallet.transform = Transform3D(Basis(Vector3.UP,heading+PALLET.yaw),Vector3(spot.x,ground.height(spot.x,spot.y),spot.y))
	for id: String in KIT:
		models[id] = LightSensor.model()
		root.add_child(models[id])
	_hills = Skyline.new(ground,Vector2.ZERO,0.,false)
	var sheet := QuadMesh.new()
	sheet.size = Vector2(80.,80.)
	# The shadow pass flattens what lies far toward the Sun, corner by corner.
	sheet.subdivide_width = 39
	sheet.subdivide_depth = 39
	_wall.mesh = sheet
	var both := StandardMaterial3D.new()
	both.cull_mode = BaseMaterial3D.CULL_DISABLED
	_wall.material_override = both
	_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_wall.visible = false
	root.add_child(_wall)
	_look_up()
	_coord = v.coord
	_step_back()
	flight.camera_override = _camera

func _out(where: Dictionary) -> Vector2:
	return Regolith.way(heading+where.yaw)*where.out

## Suited for outside whatever she wears at home.
static func suited(look: Dictionary) -> Dictionary:
	var out := look.duplicate(true)
	out.parts.outfit = "pressure"
	out.parts.helmet = "on"
	return out

# WHERE SHE IS

## Down off the ladder, facing away from the craft.
func step_out() -> void:
	var p := _out(LADDER)
	place(p,heading)
	# Behind her is the craft, so from beside her, looking along to the pallet.
	yaw = heading-1.9
	pitch = VIEW.pitch
	dist = VIEW.dist

func place(p: Vector2, facing: float) -> void:
	var at := ground.limit(Vector3(p.x,0.,p.y),Vector3.ZERO)
	motion.stand(at,facing)
	yaw = facing
	_frame_y = motion.pos.y
	_camera_room = 0.
	on_foot = true

## Back in the craft. Whatever she held goes back on the pallet.
func climb_in() -> void:
	on_foot = false
	errand = {}
	carried = ""
	motion.burden = null
	_step_back()

# The lander from outside, on its ladder's side, for as long as she is aboard.
func _step_back() -> void:
	yaw = heading+PI-.55
	pitch = ABOARD.pitch
	dist = ABOARD.dist

# WHAT SHE CAN DO

func sensor(id: String) -> LightSensor:
	for s in sensors:
		if s.id==id: return s
	return null

## Instruments still on the pallet.
func stowed() -> Array:
	return KIT.filter(func(id): return id!=carried and sensor(id)==null)

func _near(p: Vector2, reach := REACH) -> bool:
	return Vector2(motion.pos.x,motion.pos.z).distance_to(p)<reach

## The instrument she is standing at, or null.
func beside() -> LightSensor:
	var best: LightSensor = null
	var least := 2.2
	for s in sensors:
		var d := Vector2(motion.pos.x,motion.pos.z).distance_to(s.at)
		if d<least:
			least = d
			best = s
	return best

## What the use key would do: {id, say}, or {id: ""} with why it can do nothing.
func offer() -> Dictionary:
	if not on_foot or not errand.is_empty() or _busy(): return {}
	if carried!="":
		var spot := _ahead()
		if spot.length()<CLEAR: return {"id": "", "say": "Carry the light sensor clear of the lander"} if not _near(_out(LADDER),1.2) else {"id": "board", "say": "Put the sensor back and climb aboard"}
		return {"id": "deploy", "say": "Set the light sensor down here"}
	if _near(_out(LADDER)): return {"id": "board", "say": "Climb aboard the lander"}
	if _near(_out(PALLET),REACH+.35) and not stowed().is_empty():
		return {"id": "take", "say": "Take a light sensor"}
	return {}

func _busy() -> bool:
	return motion.burden!=null and motion.burden.busy()

## Where an instrument goes when she sets it down: just ahead, a little to her right.
func _ahead() -> Vector2:
	var p := motion.pos+Basis(Vector3.UP,motion.yaw)*Vector3(-.16,0.,.50)
	return Vector2(p.x,p.z)

func _stand(p: Vector2, facing: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,facing),Vector3(p.x,ground.height(p.x,p.y),p.y))

# On the pallet, side by side.
func _berth(id: String) -> Transform3D:
	var i := KIT.find(id)
	return pallet.transform*Transform3D(Basis.IDENTITY,Vector3((i-.5)*.46,.34,0.))

func use() -> void:
	match offer().get("id",""):
		"take":
			var id: String = stowed()[0]
			var spot := _berth(id).origin
			var out := Regolith.way(heading+PALLET.yaw)
			var at := Vector2(spot.x,spot.z)+out*.62
			var facing := heading+PALLET.yaw+PI
			# The hand that takes it is her right one.
			at += Regolith.way(facing+PI*.5)*.16
			errand = {"at": Vector3(at.x,0.,at.y), "yaw": facing, "id": "take", "what": id, "time": 0.}
		"deploy":
			motion.burden.set_down(_stand(_ahead(),motion.yaw+Burden.TURNED))
		"board":
			var p := _out(LADDER)
			errand = {"at": Vector3(p.x,0.,p.y), "yaw": heading+PI, "id": "board", "time": 0.}

## Finish at once whatever she is in the middle of, so the state can be kept.
func settle() -> void:
	errand = {}
	if not _busy(): return
	var burden: Burden = motion.burden
	if burden.lifting: burden.time = -1.
	else: _set_down()

func _set_down() -> void:
	var burden: Burden = motion.burden
	var s := LightSensor.new()
	s.id = carried
	s.at = Vector2(burden.stand.origin.x,burden.stand.origin.z)
	s.yaw = burden.stand.basis.get_euler().y
	s.survey(ground)
	s.begin(flight.vessel.coord,sun,flux,disc)
	sensors.append(s)
	carried = ""
	motion.burden = null
	motion.grip = Vector2.ZERO
	motion.hold = Vector2.ZERO

func pick_up(id: String) -> void:
	carried = id
	motion.burden = Burden.new()

# THE FRAME

func _look_up() -> void:
	var v := flight.vessel
	var axes := v.ground.site_axes(v)
	var to := flight.sun_direction(DVec3.new())
	sun = Vector3(to.dot(axes[1]),to.dot(axes[2]),to.dot(axes[3])).normalized()
	var stars := flight.light_sources()
	if not stars.is_empty():
		flux = float(stars[0].flux)
		disc = float(stars[0].ang_r)

## With the flight's own step: the instruments keep its clock and she lives by it.
func step(seconds: float) -> void:
	var was := sun
	_look_up()
	var now := flight.vessel.coord
	for s in sensors: s.advance(now,was,sun,_coord,flux,disc)
	_coord = now
	main.expedition.clock += seconds
	if main.expedition.waiting: main.expedition.waited += seconds
	if not on_foot: return
	_remainder += minf(seconds,.12)
	while _remainder>=TICK:
		_remainder -= TICK
		_tick()

func _tick() -> void:
	var wish := Vector3.ZERO
	var pace := 0.
	if not errand.is_empty():
		var go := Expedition.toward(errand,motion,TICK)
		wish = go.wish
		pace = go.pace
		if go.done:
			var what := errand
			errand = {}
			if go.late:
				stranded = true
				motion.stand(what.at,what.yaw)
			if what.id=="take":
				pick_up(what.what)
				motion.burden.reach_for(_berth(what.what))
			else: main.expedition.board()
	elif not _busy() and main.expedition.at_will():
		wish = Expedition.steer(main,yaw)
		pace = Explorer.Motion.RUN if main.controls.held("foot_run",main.keys) else Explorer.Motion.BRISK
	var from := [motion.feet[0].planted,motion.feet[1].planted]
	motion.advance(TICK*tempo(),wish,pace,main.expedition.low or _busy(),main.expedition.leap() and errand.is_empty() and motion.burden==null,false)
	if motion.burden!=null and motion.burden.done(): _set_down()
	for i in 2:
		if motion.feet[i].planted and not from[i]: prints.press(motion.feet[i].anchor,i==0)
	_frame_y = lerpf(_frame_y,motion.pos.y,1.-exp(-TICK*7.))

## How much slower than on the Earth a stride goes here. A body that swings and falls does
## both slower by the root of gravity (equal Froude number, Alexander 1984). A walk is
## half that and half muscle, a lope nearly all of it. Standing still is no slower.
func tempo() -> float:
	var g := float(flight.vessel.env.gSurf)/EARTH
	# As high as on the Earth, and as long as a fall from there takes here.
	if motion.jump>=0.: return sqrt(g)
	var fall := lerpf(pow(g,.30),pow(g,.44),motion.drive)
	return lerpf(1.,fall,smoothstep(0.,.35,motion.speed))

## Draw her and everything set down into the flight's site. `fr` is the local view's frame.
func draw(_at: DVec3, _basis: Basis, fr: Dictionary) -> void:
	if fr.is_empty() or flight.ground_site==null: return
	var host: Node3D = flight.ground_site.group
	if root.get_parent()!=host:
		if root.get_parent()!=null: root.get_parent().remove_child(root)
		host.add_child(root)
	root.position = ground.origin
	she.visible = on_foot and eye.distance_to(motion.pos+Vector3.UP*VIEW.up)>.95
	if on_foot: she.sample(motion)
	for id: String in KIT:
		var s := sensor(id)
		if s!=null: models[id].transform = _stand(s.at,s.yaw)
		elif id==carried and motion.burden!=null: models[id].transform = motion.burden.at
		else: models[id].transform = _berth(id)
	prints.draw(sun,ground)
	_shade_craft()
	_light(float(fr.get("sun_visible",1.)))

# A hill's shade falls on the ground in the ground's own shader, which nothing else sees.
# So a wall that only casts a shadow stands between the craft and the Sun, as high as
# keeps the same part of the craft dark as the hill does.
func _shade_craft() -> void:
	const OFF := 24.
	var hill := _hills.under(sun)
	var up := asin(clampf(sun.y,-1.,1.))
	var dark := minf(hill.y*(tan(hill.x)-tan(up)),12.)
	_wall.visible = dark>-.5
	if not _wall.visible: return
	var way := Vector3(sun.x,0.,sun.z).normalized()
	_wall.transform = Transform3D(Basis.looking_at(way),way*OFF+Vector3.UP*(dark+OFF*tan(up)-40.))

func _light(visible_: float) -> void:
	flight.pipe.postfx.flight_exposure = EXPOSURE
	if not on_foot: return
	var chest := motion.pos+Vector3.UP*1.2
	if _look_again<=0. or _mixed.is_empty():
		_look_again = .25
		var hill := Skyline.highest(ground,Vector2(chest.x,chest.z),Vector2(sun.x,sun.z).normalized(),chest.y)
		_open = Skyline.clear(asin(clampf(sun.y,-1.,1.))-hill.x,disc*1.5)
	var want := 0. if ground.shaded(chest,sun) else visible_*_open
	_lit = want if _mixed.is_empty() else lerpf(_lit,want,.14)
	# No sky here: the shade is lit by the ground alone, which gives back an eighth of
	# what falls on it, and by the Earth.
	var glow := clampf(sun.y*2.2,0.,1.)
	var shade := lerpf(.26,.62,glow)
	# The suit's shade is painted lilac for a blue sky. This takes the blue back out.
	var fill := Vector3(.97,1.11,.97)*shade
	var key := (Vector3.ONE*shade).lerp(Vector3(1.10,1.10,1.06),_lit)
	she.sun = sun
	if _mixed.is_empty() or key.distance_to(_mixed[0])+fill.distance_to(_mixed[1])>.006:
		_mixed = [key,fill]
		she.light(key,fill,.06*_lit,1./EXPOSURE,true)

## The flight is about to free the site it drew.
func lift() -> void:
	if root.get_parent()!=null: root.get_parent().remove_child(root)

func dispose() -> void:
	lift()
	if flight.party==self: flight.party = null
	flight.camera_override = Callable()
	root.queue_free()

# THE CAMERA

func drag(dx: float, dy: float) -> void:
	_idle = 0.
	yaw = wrapf(yaw-dx*.0055,-PI,PI)
	pitch = clampf(pitch+dy*.0042,-.32,1.15)

func wheel(dy: float) -> void:
	dist = clampf(dist*(1.+dy*.0009),1.6 if on_foot else 9.,14. if on_foot else 60.)

func _camera(fly_cam, _craft_pos, _site_local, dt: float) -> void:
	_look_again -= dt
	var turn := Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
	if not on_foot:
		var middle := Vector3.UP*ABOARD.up
		eye = middle-turn.z*dist
		eye.y = maxf(eye.y,ground.height(eye.x,eye.z)+.8)
		_look(fly_cam,middle,ABOARD.fov)
		return
	_idle += dt
	if _idle>1.4 and motion.speed>.4 and errand.is_empty():
		var off := angle_difference(yaw,motion.yaw)
		if absf(off)<2.3: yaw = wrapf(yaw+off*(1.-exp(-dt*.85)),-PI,PI)
		turn = Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
	var chest := Vector3(motion.pos.x,_frame_y+VIEW.up,motion.pos.z)
	var target: Vector3 = chest-Basis(Vector3.UP,yaw).x*VIEW.side
	var want: Vector3 = target-turn.z*dist
	var room := maxf(ground.sight(chest,want),.10)
	# In at once when a leg comes between, out again slowly.
	_camera_room = room if _camera_room==0. else lerpf(_camera_room,room,1.-exp(-dt*(16. if room<_camera_room else 2.5)))
	eye = chest.lerp(want,_camera_room)
	eye.y = maxf(eye.y,ground.height(eye.x,eye.z)+.30)
	_look(fly_cam,target,VIEW.fov)

func _look(fly_cam, target: Vector3, fov: float) -> void:
	var to_local := flight._site_basis
	fly_cam.pos.copy_from(flight._site_at).add_in(DVec3.from_v3(to_local*(ground.origin+eye)))
	fly_cam.look_at(flight._site_at.clone().add_in(DVec3.from_v3(to_local*(ground.origin+target))),to_local.y)
	fly_cam.state.fov = fov
	fly_cam.near = .05

# WHAT IS SAVED

func capture() -> Dictionary:
	return {"at": [motion.pos.x,motion.pos.z], "yaw": motion.yaw, "carried": carried,
		"instruments": sensors.map(func(s): return s.capture()), "prints": prints.capture()}

func restore(s: Dictionary, outside: bool) -> void:
	sensors.clear()
	for row: Dictionary in s.instruments:
		var made := LightSensor.restored(row)
		made.survey(ground)
		sensors.append(made)
	prints.restore(s.prints)
	if outside:
		place(Vector2(s.at[0],s.at[1]),float(s.yaw))
		if s.carried!="": pick_up(s.carried)

## "" or what is wrong with what a save says of the Moon. `s` is in today's form.
static func error(s: Dictionary, bodies: Array) -> String:
	var bad := Footprints.error(s.prints)
	if bad!="": return bad
	if not s.instruments is Array or not s.carried is String: return "what she has set down is malformed"
	if s.place!=Expedition.MOON:
		return "" if s.instruments.is_empty() and s.carried=="" and s.prints.is_empty() else "there are instruments where there is no lander"
	var seen := []
	for row in s.instruments:
		bad = LightSensor.error(row)
		if bad!="": return bad
		if row.id not in KIT: return "an instrument is not one the lander brought"
		if row.id in seen: return "the same instrument is set down twice"
		var off := Vector2(row.at[0],row.at[1]).length()
		if off<Regolith.HULL or off>Regolith.REACH+1.: return "an instrument stands where she cannot have put it"
		seen.append(row.id)
	if s.carried!="" and (s.carried not in KIT or s.carried in seen or s.seat!=""): return "she carries something she cannot have"
	var off := Vector2(s.at[0],s.at[1]).length()
	if s.seat=="" and (off<Regolith.HULL or off>Regolith.REACH+1.): return "she stands where she cannot be"
	var craft = s.craft[1]
	if not craft is Dictionary or craft.size()!=5 or craft.get("id")!=Expedition.LANDER or craft.get("vehicle")!="lm" or craft.get("place")!=Expedition.MOON:
		return "the parked craft are not ones this game knows"
	var site = craft.get("site")
	if not site is Dictionary or site.size()!=3 or not Expedition._number(site.get("lat")) or not Expedition._number(site.get("lon")) or not site.get("seed") is int \
			or absf(site.lat)>PI*.5 or absf(site.lon)>PI: return "the lander does not say where it stands"
	var fl = craft.get("flight")
	if not fl is Dictionary: return "the lander has no flight"
	bad = SaveGame._flight_error(fl,bodies)
	if bad!="": return bad.trim_suffix(".")
	if fl.vehicle!="lm" or fl.pad or fl.phase!=Vessel.PHASE.LANDED or bodies[int(fl.parent)].spec.name!="Moon": return "the lander is not standing on the Moon"
	return ""

# The pallet the instruments came on, swung down beside the ladder.
static func _pallet() -> Node3D:
	var out := Node3D.new()
	out.name = "Pallet"
	for row: Array in [[Vector3(1.02,.26,.50),Vector3(0.,.17,0.),"white"],[Vector3(1.04,.04,.52),Vector3(0.,.32,0.),"gold"],
		[Vector3(.06,.08,.56),Vector3(-.42,.04,0.),"steel"],[Vector3(.06,.08,.56),Vector3(.42,.04,0.),"steel"],
		[Vector3(.30,.10,.01),Vector3(-.22,.17,.252),"dark"]]:
		var node := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = row[0]
		node.mesh = box
		node.position = row[1]
		node.material_override = LightSensor.paint(row[2])
		out.add_child(node)
	return out
