class_name Expedition
extends RefCounted

# The Expedition mode: the explorer on foot at the spaceport, seated in the parked
# shuttle, and standing on the title screen. It owns its place (Campus over Terrace),
# her and the camera, all in local metres in the pipeline's model view; the orrery holds
# still behind it. Nothing here exists until the title or the mode asks for it.

signal ready

## Where the camera is: the title's, coming round behind her, on foot, at the locker,
## over the planning table, or in the shuttle.
enum At {TITLE, SWING, FOOT, LOCKER, TABLE, SEAT}

const VERSION := 1
const PLACE := "terrace"
const CRAFT := "shuttle-1"
const SEAT := "shuttle-1:port"
const TICK := 1./120.
const GLOW := 2.6
const START := Vector3(1.6,0.,-3.1)
const START_YAW := -.50
const REACH := 1.5
## What she can use: where she stands for it and which way she faces.
const SPOTS := [
	{"id": "locker", "at": Vector3(-4.75,0.,11.6), "yaw": PI*.5, "say": "Open the locker"},
	{"id": "table", "at": Vector3(0.,0.,11.45), "yaw": 0., "say": "Look at the planning table"},
	{"id": "shuttle", "at": Vector3(14.35,0.,1.9), "yaw": PI*.5, "say": "Board the Survey Shuttle"},
]
# Views in polar form round a point: yaw 0 looks along +z.
const TITLE_VIEW := {"yaw": PI-.62, "pitch": .035, "dist": 3.05, "side": 0., "up": 1.12, "fov": 34.}
## Where she stands on the title, right of the middle, as a share of its width.
const TITLE_PLACE := .235
const WALK := {"pitch": .17, "dist": 3.1, "side": .34, "up": 1.32, "fov": 48.}
const LOCKER_VIEW := {"pitch": .04, "dist": 3.3, "side": -.30, "up": .96, "fov": 36.}
const TABLE_VIEW := {"yaw": 0., "pitch": .98, "dist": 2.05, "side": 0., "up": 0., "fov": 46.}
const DAY := [Vector3(1.10,.98,.88),Vector3(.80,.82,.98)]
const SHADE := [Vector3(.82,.86,1.02),Vector3(.70,.75,.95)]
const ROOM := [Vector3(1.06,.97,.88),Vector3(.86,.82,.84)]

var main
var active := false
var building := false
var campus: Campus = null
var ground: Terrace = null
var she: Explorer = null
var motion: Explorer.Motion = null
var seat: Explorer.Sitting = null
var interior := CraftInterior.new()
var panel: ExpeditionPanel = null
var at := At.TITLE
var clock := 0.
var look := Appearance.standard()
## The seat's two cameras: her own eyes, or the other seat.
var own_eyes := true
var low := false
var yaw := 0.
var pitch := WALK.pitch
var dist := WALK.dist
var frame_y := 0.
## The view on screen, and the one it is coming from.
var view := {}
var from := {}
var blend := 1.
var blend_time := 1.
var errand := {}
## True once an errand ran out of time and she was put in place, which a check rejects.
var stranded := false
var veil := 0.
var fading := 0.
var after_fade := Callable()
var _remainder := 0.
var _idle := 0.
var _lit := 1.
var _mixed := []
var _generation := 0
var _entry := 0
var _saved := {}

func _init(orchestrator) -> void:
	main = orchestrator

func build_ui(hud: Control) -> void:
	panel = ExpeditionPanel.new()
	panel.expedition = self
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(panel)
	panel.chosen.connect(_choose)
	panel.done.connect(func(): leave_view())

func drives_frame() -> bool:
	return active or campus!=null

## On the title: built and framed, with the menu still up.
func on_title() -> bool:
	return campus!=null and not active

# THE PLACE

## Load and build the place and her. Files load off the main thread, so the title keeps
## drawing. It returns without a campus if it was closed meanwhile, or if it only waited
## for such a build, so a caller that still wants one asks again.
func build() -> void:
	if campus!=null: return
	if building:
		await ready
		return
	building = true
	_generation += 1
	var mine := _generation
	var held := []
	var headless := DisplayServer.get_name()=="headless"
	var files := Explorer.files()+PackedStringArray(["sky","sea","deck","grass","table","land"].map(func(n): return "res://shaders/expedition/%s.gdshader"%n))
	# Godot 4.7 leaks an object for each #include of a shader loaded on a thread, so the
	# shaders, a few kilobytes of text each, load here, one to a frame.
	var threaded := func(path: String) -> bool: return not headless and path.get_extension()!="gdshader"
	for path in files:
		if threaded.call(path): ResourceLoader.load_threaded_request(path)
	for path in files:
		if not threaded.call(path):
			held.append(load(path))
			if not headless: await main.get_tree().process_frame
			continue
		while ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS: await main.get_tree().process_frame
		held.append(ResourceLoader.load_threaded_get(path))
	await CraftAssets.craft_models_ready(["ranger"])
	building = false
	if mine!=_generation:
		ready.emit()
		return
	var vehicle: Dictionary = Vehicles.get_vehicle("ranger")
	ground = Terrace.new(vehicle.stages[0])
	campus = Campus.new(ground)
	main.pipe.model_root.add_child(campus)
	campus.park(vehicle)
	she = Explorer.new()
	she.wind = Vector3(.8,0.,.5)
	campus.add_child(she)
	motion = Explorer.Motion.new(0.,ground)
	seat = Explorer.Sitting.new(vehicle.interior.seat)
	_reset()
	_take_view()
	ready.emit()

func _reset() -> void:
	if at==At.SEAT: _unseat()
	at = At.TITLE
	motion = Explorer.Motion.new(0.,ground)
	motion.stand(START,START_YAW)
	frame_y = motion.pos.y
	look = Appearance.standard()
	she.wear(look)
	clock = 0.
	errand = {}
	low = false
	own_eyes = true
	veil = 0.
	fading = 0.
	after_fade = Callable()
	blend = 1.
	_remainder = 0.
	_lit = 1.
	_mixed = []
	ground.door = 0.
	campus.slide()

# The model view and bloom are shared with the hangar's studio, so note what they were.
func _take_view() -> void:
	var pipe: RenderPipeline = main.pipe
	var cam: Camera3D = pipe.model_cam
	_saved = {"env": cam.environment, "near": cam.near, "far": cam.far, "fov": cam.fov, "transform": cam.transform,
		"threshold": pipe.postfx.threshold, "studio": main.model_view.root.visible}
	_frame_view()
	pipe.postfx.threshold = GLOW

# Entering a mode closes the hangar, which gives the studio's view back.
func _frame_view() -> void:
	var cam: Camera3D = main.pipe.model_cam
	main.model_view.root.visible = false
	cam.environment = campus.env
	cam.near = .05
	cam.far = 6000.

## Free everything. The next build starts from files.
func close() -> void:
	_generation += 1
	if active: leave()
	if campus==null: return
	interior.dispose()
	var pipe: RenderPipeline = main.pipe
	var cam: Camera3D = pipe.model_cam
	cam.environment = _saved.env
	cam.near = _saved.near
	cam.far = _saved.far
	cam.fov = _saved.fov
	cam.transform = _saved.transform
	# The player may have moved the slider since; only the borrowed value goes back.
	if pipe.postfx.threshold==GLOW: pipe.postfx.threshold = _saved.threshold
	main.model_view.root.visible = _saved.studio
	pipe.model_root.remove_child(campus)
	campus.queue_free()
	campus = null
	ground = null
	she = null
	motion = null
	seat = null
	at = At.TITLE

# THE MODE

## Take over from the title or start fresh; `saved` is a checked state (error()).
func enter(saved := {}) -> void:
	active = true
	_entry += 1
	var mine := _entry
	var framed := campus!=null
	panel.open()
	if campus==null:
		veil = 1.
		panel.set_veil(1.)
		while active and mine==_entry and campus==null: await build()
		if not active or mine!=_entry: return
	_frame_view()
	_chart()
	yaw = motion.yaw
	if not saved.is_empty(): restore(saved)
	elif framed:
		at = At.SWING
		_go(2.8)
		panel.hint("Take her for a walk")
	else:
		at = At.FOOT
		fading = -1.
	panel.refresh()

func leave() -> void:
	active = false
	errand = {}
	if panel!=null: panel.close()
	if at==At.SEAT: _unseat()

# The planets the table shows are the ones on the stage.
func _chart() -> void:
	var bodies: Array = main.state.bodies
	var home := DVec3.new()
	for b: Body in bodies:
		if b.name=="Sun": home = b.pos
	var rows := []
	for b: Body in bodies:
		if b.name in Campus.PLANETS: rows.append({"name": b.name, "x": b.pos.x-home.x, "z": b.pos.z-home.z})
	campus.chart(rows)

# WHAT IS SAVED

func capture() -> Dictionary:
	return {"version": VERSION, "system": "solar", "body": "Earth", "place": PLACE,
		"at": [motion.pos.x,motion.pos.z], "yaw": motion.yaw, "seat": SEAT if at==At.SEAT else "",
		"ownEyes": own_eyes, "look": look.duplicate(true), "clock": clock,
		"craft": [{"id": CRAFT, "vehicle": "ranger", "place": PLACE, "berth": "apron"}]}

## "" or why it cannot be saved this moment.
func why_not() -> String:
	if campus==null: return "Wait for the terrace to finish loading."
	if after_fade.is_valid() or not errand.is_empty(): return "Wait until she has got there."
	return ""

## "" or what makes `s` unfit to restore. Checked before anything on the stage changes.
static func error(s: Dictionary) -> String:
	for key in s:
		if key not in ["version","system","body","place","at","yaw","seat","ownEyes","look","clock","craft"]: return "the expedition has an unknown field \"%s\"." % str(key)
	if not s.get("version") is int: return "the expedition has no version."
	if s.version!=VERSION: return "the expedition is version %d, and this game reads %d." % [s.version,VERSION]
	if s.get("system")!="solar" or s.get("body")!="Earth" or s.get("place")!=PLACE: return "the expedition is at a place this game does not have."
	var p: Variant = s.get("at")
	if not p is Array or p.size()!=2 or not _number(p[0]) or not _number(p[1]): return "the expedition does not say where she stands."
	if not _number(s.get("yaw")): return "the expedition does not say which way she faces."
	if not _number(s.get("clock")) or s.clock<0.: return "the expedition's clock is malformed."
	if not s.get("ownEyes") is bool: return "the expedition's cabin view is malformed."
	if s.get("seat") not in ["",SEAT]: return "she is in a seat this game does not have."
	var bad := Appearance.error(s.get("look"))
	if bad!="": return bad+"."
	if not s.get("craft") is Array or s.craft.size()!=1 or s.craft[0]!={"id": CRAFT, "vehicle": "ranger", "place": PLACE, "berth": "apron"}:
		return "the parked craft are not ones this game knows."
	if not Terrace.new(Vehicles.get_vehicle("ranger").stages[0]).standable(Vector3(p[0],0.,p[1])): return "she stands inside something."
	return ""

static func _number(v: Variant) -> bool:
	return (v is float or v is int) and is_finite(float(v))

## Put her back where a checked save has her.
func restore(s: Dictionary) -> void:
	_reset()
	look = (s.look as Dictionary).duplicate(true)
	she.wear(look)
	clock = float(s.clock)
	motion.stand(Vector3(float(s.at[0]),0.,float(s.at[1])),float(s.yaw))
	yaw = motion.yaw
	frame_y = motion.pos.y
	own_eyes = s.ownEyes
	at = At.FOOT
	if s.seat!="": _seat()
	veil = 1.
	fading = -1.
	panel.refresh()

# INPUT

func input(e: InputEvent) -> bool:
	if campus==null or not active: return false
	if e is InputEventKey:
		var key := e as InputEventKey
		var controls: ControlBindings = main.controls
		if not key.pressed or key.echo or fading!=0.: return false
		if controls.matches("foot_use",key):
			use()
			return true
		if controls.matches("foot_crouch",key):
			low = not low
			return true
		if controls.matches("foot_view",key):
			if at==At.SEAT: _face(not own_eyes)
			return true
		if at in [At.LOCKER,At.TABLE] and [&"foot_forward",&"foot_back",&"foot_left",&"foot_right"].any(func(a): return controls.matches(a,key)):
			leave_view()
			return false
	return false

func drag(dx: float, dy: float) -> void:
	_idle = 0.
	if at==At.SEAT:
		seat.look.x = clampf(seat.look.x+dx*.0032,-1.35,1.35)
		seat.look.y = clampf(seat.look.y-dy*.0032*(-1. if own_eyes else 1.),-.62,.55)
	elif at==At.FOOT:
		yaw = wrapf(yaw-dx*.0055,-PI,PI)
		pitch = clampf(pitch+dy*.0042,-.10,1.15)

func wheel(dy: float) -> void:
	if at==At.FOOT: dist = clampf(dist*(1.+dy*.0009),1.35,6.)

## The spot she is close enough to use, or {}.
func near() -> Dictionary:
	if at!=At.FOOT or not errand.is_empty(): return {}
	var best := {}
	var least := REACH
	for spot: Dictionary in SPOTS:
		var d := Vector2(motion.pos.x-spot.at.x,motion.pos.z-spot.at.z).length()
		if d<least and absf(motion.pos.y-ground.height(spot.at.x,spot.at.z))<.3:
			least = d
			best = spot
	return best

func use() -> void:
	match at:
		At.SEAT: _fade(_step_out)
		At.LOCKER,At.TABLE: leave_view()
		At.FOOT:
			var spot := near()
			if spot.is_empty(): return
			errand = {"at": spot.at, "yaw": spot.yaw, "id": spot.id, "time": 0.}
			low = false
	panel.refresh()

func leave_view() -> void:
	if at not in [At.LOCKER,At.TABLE]: return
	at = At.FOOT
	yaw = motion.yaw
	pitch = WALK.pitch
	_go(.9)
	panel.refresh()

func _arrive(id: String) -> void:
	errand = {}
	match id:
		"locker":
			at = At.LOCKER
			_go(1.)
		"table":
			at = At.TABLE
			_go(1.1)
		"shuttle": _fade(_seat)
	panel.refresh()

func _choose(group: String, id: String) -> void:
	var next := look.duplicate(true)
	next[group.get_slice(".",0)][group.get_slice(".",1)] = id
	if Appearance.error(next)!="" or not she.has_outfit(next.parts.outfit): return
	look = next
	she.wear(look)
	panel.refresh()

# THE SHUTTLE

func _fade(then: Callable) -> void:
	fading = 1.
	after_fade = then

func _seat() -> void:
	at = At.SEAT
	seat.look = Vector2.ZERO
	campus.shuttle_cabin(interior)
	campus.remove_child(she)
	campus.cabin().add_child(she)
	_face(own_eyes)
	panel.refresh()

func _unseat() -> void:
	she.show_head(true)
	she.get_parent().remove_child(she)
	campus.add_child(she)
	interior.dispose()
	at = At.FOOT

func _step_out() -> void:
	_unseat()
	motion.stand(SPOTS[2].at,-PI*.5)
	yaw = motion.yaw
	pitch = WALK.pitch
	frame_y = motion.pos.y
	panel.refresh()

func _face(hers: bool) -> void:
	own_eyes = hers
	seat.look = Vector2.ZERO
	she.show_head(not hers)
	panel.refresh()

# THE FRAME

func frame(dt: float) -> void:
	var pipe: RenderPipeline = main.pipe
	if campus!=null:
		var held: bool = active and main.state.paused
		if active: _veil(dt)
		advance(0. if held else dt)
		_draw_camera(dt)
		_light(dt)
		campus.sun.shadow_enabled = main.render_quality!="low"
		campus.env.ssao_enabled = main.lighting_effects.ao
	pipe.set_mode(RenderPipeline.Mode.MODEL)
	pipe.prepare_frame(null,main.state.time)
	if active: panel.sync()

func _veil(dt: float) -> void:
	if fading==0.: return
	veil = clampf(veil+signf(fading)*dt/.45,0.,1.)
	if veil>=1. and fading>0.:
		fading = -1.
		if after_fade.is_valid():
			var then := after_fade
			after_fade = Callable()
			then.call()
	elif veil<=0.: fading = 0.
	panel.set_veil(veil)

## Her and the doors, in fixed ticks however long the frame was.
func advance(dt: float) -> void:
	if active: clock += dt
	_remainder += minf(dt,.12)
	while _remainder>=TICK:
		_remainder -= TICK
		if at==At.SEAT: seat.advance(TICK)
		else: _tick()
	var middle := Vector2(motion.pos.x,motion.pos.z-Terrace.FRONT)
	var open := 1. if at!=At.SEAT and absf(middle.x)<2.2 and absf(middle.y)<2.9 else 0.
	var was := ground.door
	ground.door = move_toward(ground.door,open,dt*2.4)
	if ground.door!=was: campus.slide()
	if at==At.SEAT: she.sit(seat)
	else: she.sample(motion)

func _tick() -> void:
	var wish := Vector3.ZERO
	var pace := 0.
	if not errand.is_empty():
		errand.time += TICK
		var gap := Vector3(errand.at.x-motion.pos.x,0.,errand.at.z-motion.pos.z)
		if gap.length()>.07 and not errand.has("turn"):
			wish = gap.normalized()
			pace = minf(Explorer.Motion.WALK,.25+gap.length()*2.2)
		else:
			errand.turn = true
			if absf(angle_difference(motion.yaw,errand.yaw))>.02: wish = Basis(Vector3.UP,errand.yaw).z
			elif motion.settled:
				_arrive(errand.id)
				return
		if errand.time>8.:
			stranded = true
			motion.stand(errand.at,errand.yaw)
			_arrive(errand.id)
			return
	elif active and at in [At.FOOT,At.SWING] and fading<=0.:
		var controls: ControlBindings = main.controls
		var keys: Dictionary = main.keys
		var side := float(controls.held("foot_left",keys))-float(controls.held("foot_right",keys))
		var ahead := float(controls.held("foot_forward",keys))-float(controls.held("foot_back",keys))
		wish = Basis(Vector3.UP,yaw)*Vector3(side,0.,ahead).normalized()
		pace = Explorer.Motion.RUN if controls.held("foot_run",keys) else Explorer.Motion.BRISK
	motion.advance(TICK,wish,pace,low,false,false)
	frame_y = lerpf(frame_y,motion.pos.y,1.-exp(-TICK*9.))

# Start moving the camera from the view on screen to the one `at` wants.
func _go(seconds: float) -> void:
	from = view.duplicate()
	blend = 0.
	blend_time = seconds

func body_at() -> Vector3:
	return Vector3(motion.pos.x,frame_y,motion.pos.z)

func _wanted() -> Dictionary:
	var body := body_at()
	match at:
		At.TITLE:
			var out := TITLE_VIEW.duplicate()
			out.center = body
			out.yaw += .055*sin(.21*motion.time)
			out.dist += .10*sin(.13*motion.time)
			# Right of the menu by the same share of the frame, whatever its shape.
			out.side = -TITLE_PLACE*2.*out.dist*tan(deg_to_rad(out.fov*.5))*_aspect()
			return out
		At.LOCKER:
			var out := LOCKER_VIEW.duplicate()
			out.center = body
			# She turns to the room with the open locker behind her.
			out.yaw = motion.yaw+PI
			return out
		At.TABLE:
			var out := TABLE_VIEW.duplicate()
			out.center = Terrace.TABLE+Vector3.UP*.9
			return out
	return {"center": body, "yaw": yaw, "pitch": pitch, "dist": dist, "side": WALK.side, "up": WALK.up, "fov": WALK.fov}

func _aspect() -> float:
	var size: Vector2i = main.pipe.model_vp.size
	return float(size.x)/maxf(size.y,1.)

func _draw_camera(dt: float) -> void:
	var cam: Camera3D = main.pipe.model_cam
	if at==At.SEAT:
		_cabin_camera(cam)
		return
	# With no hand on the camera it drifts round behind her as she goes.
	_idle += dt
	if at==At.FOOT and _idle>1.4 and motion.speed>.4:
		var off := angle_difference(yaw,motion.yaw)
		if absf(off)<2.3: yaw = wrapf(yaw+off*(1.-exp(-dt*.85)),-PI,PI)
	view = _wanted()
	if blend<1.:
		blend = minf(1.,blend+dt/blend_time)
		var u := blend*blend*blend*(blend*(blend*6.-15.)+10.)
		var out := {}
		for key: String in view:
			if key=="yaw": out.yaw = from.yaw+angle_difference(from.yaw,view.yaw)*u
			else: out[key] = lerp(from[key],view[key],u)
		view = out
		if blend>=1. and at==At.SWING:
			at = At.FOOT
			panel.refresh()
	var turn := Basis(Vector3.UP,view.yaw)*Basis(Vector3.RIGHT,view.pitch)
	# Looking along +z in this frame puts her left on +x, so the camera's right is -x.
	var center: Vector3 = view.center+Vector3.UP*view.up
	var target: Vector3 = center-Basis(Vector3.UP,view.yaw).x*view.side
	var eye: Vector3 = target-turn.z*view.dist
	if at in [At.FOOT,At.SWING]:
		# Measured from her own chest, which is never inside a wall.
		var chest := body_at()+Vector3.UP*WALK.up
		eye = chest.lerp(eye,maxf(ground.sight(chest,eye),.05))
		var floor_y := ground.height(eye.x,eye.z)+.14
		eye.y = maxf(eye.y,floor_y)
	cam.position = eye
	cam.look_at(target)
	cam.fov = view.fov
	cam.near = .05
	she.visible = eye.distance_to(body_at()+Vector3.UP*WALK.up)>.42

func _cabin_camera(cam: Camera3D) -> void:
	var cabin: Node3D = campus.cabin()
	var spec: Dictionary = campus.vehicle.interior
	cam.near = .02
	if own_eyes:
		cam.global_transform = cabin.global_transform*she.eyes()
		cam.fov = 66.
	else:
		var place := Vector3(.52,7.86,.62)
		var to := Vector3(spec.eye[0]+.10,spec.eye[1]+.02,spec.eye[2]-.20)
		cam.global_transform = cabin.global_transform*Transform3D(Basis.IDENTITY,place).looking_at(to,Vector3.BACK)
		cam.fov = 52.
	she.visible = true

# Her light follows where she is: in the sun, in a shadow, or under the room's lamps.
func _light(dt: float) -> void:
	var key: Vector3
	var fill: Vector3
	var way := Campus.SUN.normalized()
	if at==At.SEAT:
		key = Vector3(1.0,.95,.90)
		fill = Vector3(.78,.80,.92)
		way = (Vector3(-.35,.55,-.75)).normalized()
	else:
		var chest := motion.pos+Vector3.UP*1.2
		var want := 1. if ground.sight(chest,chest+way*40.)>=1. else 0.
		_lit = want if _mixed.is_empty() else lerpf(_lit,want,1.-exp(-dt*7.))
		var inside := smoothstep(Terrace.FRONT-.6,Terrace.FRONT+1.2,motion.pos.z) if absf(motion.pos.x)<Terrace.PORCH else 0.
		key = SHADE[0].lerp(ROOM[0],inside).lerp(DAY[0],_lit)
		fill = SHADE[1].lerp(ROOM[1],inside).lerp(DAY[1],_lit)
		way = way.slerp(Vector3(-.15,.80,-.58).normalized(),inside*(1.-_lit))
	she.sun = way
	var warm := .25*_lit
	if _mixed.is_empty() or key.distance_to(_mixed[0])+fill.distance_to(_mixed[1])+absf(warm-_mixed[2])>.006:
		_mixed = [key,fill,warm]
		she.light(key,fill,warm,1.,true)
