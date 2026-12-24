class_name Expedition
extends RefCounted

# The Expedition: who the explorer is, where she and her craft are, and what she has set
# down, which is all a save keeps. The spaceport (Campus over Terrace) is drawn in the
# pipeline's model view with the orrery held still behind it. On the Moon the craft, clock
# and ground are a flight's (Spaceflight), and Moonwalk has her body, the keys and the
# camera. While the player looks elsewhere the whole of it waits in `held`. Nothing here
# exists until the title or the mode asks for it.

signal ready

## Where the camera is: the title's, coming round behind her, on foot, at the locker,
## over the planning table, in the shuttle, out on the Moon, or aboard the lander there.
enum At {TITLE, SWING, FOOT, LOCKER, TABLE, SEAT, OUT, ABOARD}

const VERSION := 2
const PLACE := "terrace"
const MOON := "moon"
const CRAFT := "shuttle-1"
const SEAT := "shuttle-1:port"
const LANDER := "lander-1"
const PARKED := {"id": CRAFT, "vehicle": "ranger", "place": PLACE, "berth": "apron"}
## Aboard the lander she can let time pass this many times faster: half a degree of Sun a second.
const WAIT := 3600.
const TICK := 1./120.
const GLOW := 2.6
const START := Vector3(1.6,0.,-3.1)
const START_YAW := .29
const REACH := 1.5
## What she can use: where she stands for it and which way she faces.
const SPOTS := [
	{"id": "locker", "at": Vector3(-4.75,0.,11.6), "yaw": PI*.5, "say": "Open the locker"},
	{"id": "table", "at": Vector3(0.,0.,11.45), "yaw": 0., "say": "Look at the planning table"},
	{"id": "shuttle", "at": Vector3(14.35,0.,1.9), "yaw": PI*.5, "say": "Board the Survey Shuttle"},
]
# Views in polar form round a point: yaw 0 looks along +z.
const TITLE_VIEW := {"yaw": PI-.33, "pitch": -.045, "dist": 2.02, "side": 0., "up": 1.275, "fov": 28.}
## Where she stands on the title, left of the middle, as a share of its width.
const TITLE_PLACE := .055
const WALK := {"pitch": .17, "dist": 3.1, "side": .34, "up": 1.32, "fov": 48.}
const LOCKER_VIEW := {"pitch": .04, "dist": 3.3, "side": -.30, "up": .96, "fov": 36.}
const TABLE_VIEW := {"yaw": 0., "pitch": .98, "dist": 2.05, "side": 0., "up": 0., "fov": 46.}
const DAY := [Vector3(1.10,.98,.88),Vector3(.80,.82,.98)]
const SHADE := [Vector3(.82,.86,1.02),Vector3(.70,.75,.95)]
const ROOM := [Vector3(1.06,.97,.88),Vector3(.86,.82,.84)]

var main
var active := false
var building := false
var place := PLACE
## Her on the Moon, and the flight there, or null.
var walk: Moonwalk = null
## The whole expedition as a save would have it, while the player looks elsewhere.
var held := {}
## A place is loading behind the black.
var loading := false
## Aboard, with the clock running fast.
var waiting := false
var waited := 0.
var campus: Campus = null
var ground: Terrace = null
var she: Explorer = null
## The flight suit's helmet: on her hip on the title, then on its case.
var helmet: Node3D = null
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
	return campus!=null or active and place==PLACE

## Something of it is on screen to be used.
func here() -> bool:
	return campus!=null or walk!=null

## Her hands are the player's: nothing is fading, loading or walking her somewhere.
func at_will() -> bool:
	return active and fading<=0. and not loading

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
	var kept: Array = await _load(Explorer.files()+PackedStringArray(["sky","sea","deck","grass","table","land"].map(func(n): return "res://shaders/expedition/%s.gdshader"%n)))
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
	helmet = she.spare_helmet()
	campus.add_child(helmet)
	motion = Explorer.Motion.new(0.,ground)
	seat = Explorer.Sitting.new(vehicle.interior.seat)
	_reset()
	if not active:
		motion.carry = Explorer.Motion.Carry.new()
		motion.carry.shelf = _on_case()
	_take_view()
	ready.emit()

# Load `files` off the main thread and return them, to be kept until they are used.
func _load(files: PackedStringArray) -> Array:
	var kept := []
	var headless := DisplayServer.get_name()=="headless"
	# Godot 4.7 leaks an object for each #include of a shader loaded on a thread, so the
	# shaders, a few kilobytes of text each, load here, one to a frame.
	var threaded := func(path: String) -> bool: return not headless and path.get_extension()!="gdshader"
	for path in files:
		if threaded.call(path): ResourceLoader.load_threaded_request(path)
	for path in files:
		if not threaded.call(path):
			kept.append(load(path))
			if not headless: await main.get_tree().process_frame
			continue
		while ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS: await main.get_tree().process_frame
		kept.append(ResourceLoader.load_threaded_get(path))
	return kept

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
	helmet.transform = _on_case()
	campus.slide()

static func _on_case() -> Transform3D:
	return Explorer.Motion.Carry.standing(Terrace.CASE,START_YAW-1.35)

# The model view and bloom are shared with the hangar's studio, so note what they were.
func _take_view() -> void:
	var pipe: RenderPipeline = main.pipe
	var cam: Camera3D = pipe.model_cam
	_saved = {"env": cam.environment, "near": cam.near, "far": cam.far, "fov": cam.fov, "transform": cam.transform,
		"threshold": pipe.postfx.threshold, "studio": main.model_view.root.visible, "msaa": pipe.model_vp.msaa_3d, "quality": main.render_quality}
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
	if walk!=null:
		walk.dispose()
		walk = null
		she = null
	place = PLACE
	loading = false
	waiting = false
	_clear_terrace()
	she = null

# Give back the view the terrace borrowed and free it, all but her if she is going on.
func _clear_terrace(keep_her := false) -> void:
	if campus==null: return
	interior.dispose()
	if keep_her: campus.remove_child(she)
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
	# A new quality setting has already chosen its own.
	pipe.model_vp.msaa_3d = _saved.msaa if _saved.quality==main.render_quality else pipe.local_vp.msaa_3d
	pipe.model_root.remove_child(campus)
	campus.queue_free()
	campus = null
	ground = null
	helmet = null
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
	if not saved.is_empty():
		saved = upgraded(saved)
		if saved.place==MOON:
			await _to_moon(saved)
			return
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
		# She puts the helmet down while the camera comes round.
		if motion.carry!=null: motion.carry.laid = 0.
		panel.hint("Take her for a walk")
	else:
		at = At.FOOT
		fading = -1.
	held = {}
	panel.refresh()

func leave() -> void:
	active = false
	errand = {}
	fading = 0.
	after_fade = Callable()
	if panel!=null: panel.close()
	if at==At.SEAT: _unseat()

## The player is off to look at something else. Everything stays as it is, in `held`.
func set_aside() -> void:
	if not active or not held.is_empty(): return
	errand = {}
	after_fade = Callable()
	fading = 0.
	if walk!=null: walk.settle()
	var kept := SaveGame.capture(main,"expedition")
	if kept.ok: held = kept.state
	else: main.toast("The expedition could not wait for you: %s" % kept.error,5000)

# THE MOON

## Under the black: a lander already down, or the one a checked save left there.
func _to_moon(saved := {}) -> void:
	loading = true
	veil = 1.
	fading = 0.
	panel.set_veil(1.)
	place = MOON
	_entry += 1
	var mine := _entry
	_clear_terrace(true)
	at = At.ABOARD
	var kept := []
	if she==null: kept = await _load(Explorer.files())
	if mine!=_entry or not active: return
	if she==null: she = Explorer.new()
	she.wind = Vector3.ZERO
	kept.clear()
	var flight: Spaceflight = main.flight
	if saved.is_empty():
		if flight.active: main.end_flight()
		main.load_preset("solar")
	var paused: bool = main.state.paused
	# Nothing may move between the save and the first frame she sees.
	main.state.paused = true
	var bad := ""
	if saved.is_empty():
		await CraftAssets.craft_models_ready(["lm"])
		if mine==_entry: bad = FlightScenarios.build(main,{"vehicle": "lm", "base": FlightScenarios.LUNAR_SITE})
	else:
		var row := lander(saved)
		bad = await SaveGame.restore_flight(main,row.flight,row.site)
	while bad=="" and mine==_entry and active and not flight.vessel.ground.hurry(flight.vessel): await main.get_tree().process_frame
	if mine!=_entry or not active: return
	if bad!="":
		main.state.paused = paused
		loading = false
		push_error("The lander could not be put down: %s" % bad)
		main.quit_to_start()
		main.toast("The lander could not be put down: %s" % bad,5000)
		return
	main.set_cam_mode("flight")
	walk = Moonwalk.new(flight,main,she)
	flight.party = walk
	if saved.is_empty(): paused = false
	else:
		flight.vessel.r.copy_from(DVec3.from_array(lander(saved).flight.r))
		look = (saved.look as Dictionary).duplicate(true)
		clock = float(saved.clock)
		own_eyes = saved.ownEyes
		walk.restore(saved,saved.seat=="")
		if saved.seat=="": at = At.OUT
	she.wear(Moonwalk.suited(look))
	main.state.paused = paused
	low = false
	loading = false
	held = {}
	fading = -1.
	panel.refresh()

## The walk brought her to the ladder.
func board() -> void:
	_fade(func():
		walk.climb_in()
		at = At.ABOARD
		panel.refresh())

func _climb_down() -> void:
	at = At.OUT
	low = false
	walk.step_out()
	panel.hint("A sixth of her weight")
	panel.refresh()

func wait(on: bool) -> void:
	waiting = on and at==At.ABOARD
	waited = 0.
	main.flight.dev_warp = WAIT if waiting else 0.
	panel.refresh()

## Once a frame on the Moon, where the flight draws the scene.
func attend(dt: float) -> void:
	_veil(dt)
	panel.sync()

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
	var out := {"version": VERSION, "system": "solar", "body": "Earth", "place": place,
		"ownEyes": own_eyes, "look": look.duplicate(true), "clock": clock, "craft": [PARKED.duplicate()]}
	if place==PLACE:
		out.merge({"at": [motion.pos.x,motion.pos.z], "yaw": motion.yaw, "seat": SEAT if at==At.SEAT else "",
			"carried": "", "instruments": [], "prints": []})
		return out
	var v: Vessel = main.flight.vessel
	out.body = "Moon"
	out.seat = LANDER if at==At.ABOARD else ""
	out.merge(walk.capture())
	out.craft.append({"id": LANDER, "vehicle": "lm", "place": MOON, "flight": SaveGame.capture_flight(main,SaveGame._body_index(main)),
		"site": {"lat": v.ground.pin.lat, "lon": v.ground.pin.lon, "seed": v.ground.run_seed}})
	return out

static func lander(s: Dictionary) -> Dictionary:
	for row: Dictionary in s.craft:
		if row.id==LANDER: return row
	return {}

## A save from before the Moon, in today's form.
static func upgraded(s: Dictionary) -> Dictionary:
	if s.version==VERSION: return s
	var out := s.duplicate(true)
	out.merge({"carried": "", "instruments": [], "prints": []})
	out.version = VERSION
	return out

## Where she is, for a list of saves.
static func whereabouts(s: Dictionary) -> String:
	if s.place==MOON: return "in the lander on the Moon" if s.seat!="" else "out on the Moon"
	return "in the Survey Shuttle" if s.seat!="" else "on the terrace"

## Where she is now, or where she waits.
func standing() -> String:
	if not held.is_empty(): return whereabouts(held.expedition)
	return whereabouts({"place": place, "seat": "x" if at in [At.SEAT,At.ABOARD] else ""})

## "" or why it cannot be saved this moment.
func why_not() -> String:
	if not held.is_empty(): return ""
	if loading or not here(): return "Wait for the place to finish loading."
	if after_fade.is_valid() or not errand.is_empty(): return "Wait until she has got there."
	if walk!=null and (not walk.errand.is_empty() or walk._busy()): return "Wait until she has finished."
	return ""

## "" or what makes `s` unfit to restore. Checked before anything on the stage changes.
static func error(s: Dictionary, bodies := []) -> String:
	if not s.get("version") is int: return "the expedition has no version."
	if s.version<1 or s.version>VERSION: return "the expedition is version %d, and this game reads %d." % [s.version,VERSION]
	var fields := ["version","system","body","place","at","yaw","seat","ownEyes","look","clock","craft"]
	if s.version>=2: fields.append_array(["carried","instruments","prints"])
	for key in s:
		if key not in fields: return "the expedition has an unknown field \"%s\"." % str(key)
	for key in fields:
		if not s.has(key): return "the expedition has no %s." % key
	s = upgraded(s)
	var away: bool = s.place==MOON
	if s.system!="solar" or [s.body,s.place] not in [["Earth",PLACE],["Moon",MOON]]: return "the expedition is at a place this game does not have."
	var p: Variant = s.get("at")
	if not p is Array or p.size()!=2 or not _number(p[0]) or not _number(p[1]): return "the expedition does not say where she stands."
	if not _number(s.get("yaw")): return "the expedition does not say which way she faces."
	if not _number(s.get("clock")) or s.clock<0.: return "the expedition's clock is malformed."
	if not s.get("ownEyes") is bool: return "the expedition's cabin view is malformed."
	if s.get("seat") not in ["",LANDER if away else SEAT]: return "she is in a seat this game does not have."
	var bad := Appearance.error(s.get("look"))
	if bad!="": return bad+"."
	if not s.craft is Array or s.craft.size()!=(2 if away else 1) or s.craft[0]!=PARKED: return "the parked craft are not ones this game knows."
	bad = Moonwalk.error(s,bodies)
	if bad!="": return bad+"."
	if away: return ""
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
	if not here() or not active or loading: return false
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
			elif at==At.TABLE: _fade(func(): _to_moon())
			return true
		if controls.matches("foot_wait",key):
			if at==At.ABOARD: wait(not waiting)
			return true
		if controls.matches("foot_atlas",key):
			if at in [At.FOOT,At.TABLE,At.OUT,At.ABOARD] and why_not()=="": main.set_app_mode("explore")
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
	elif walk!=null: walk.drag(dx,dy)

func wheel(dy: float) -> void:
	if walk!=null: walk.wheel(dy)
	elif at==At.FOOT: dist = clampf(dist*(1.+dy*.0009),1.35,6.)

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

## What the prompt says: {say, more [[action, text]], key (false when it only says why not)}.
func offer() -> Dictionary:
	if loading: return {"say": "Going down to the Moon", "key": false} if walk==null and place==MOON else {}
	if fading>0. or not active: return {}
	match at:
		At.FOOT:
			var spot := near()
			return {} if spot.is_empty() else {"say": spot.say}
		At.TABLE: return {"say": "Step back from the table", "more": [["foot_view","Begin at a lander on the Moon"],["foot_atlas","Look at another world"]]}
		At.SEAT: return {"say": "Leave the shuttle", "more": [["foot_view","See the cabin" if own_eyes else "Look through her eyes"]]}
		At.ABOARD:
			if waiting: return {"say": "Step out", "more": [["foot_wait","Stop. %d h %02d min have gone by" % [int(waited/3600.),int(waited/60.)%60]]]}
			return {"say": "Step out", "more": [["foot_wait","Let time pass"],["foot_atlas","Look at another world"]]}
		At.OUT:
			var now := walk.offer()
			return {} if now.is_empty() else {"say": now.say, "key": now.id!=""}
	return {}

func use() -> void:
	match at:
		At.SEAT: _fade(_step_out)
		At.LOCKER,At.TABLE: leave_view()
		At.OUT:
			walk.use()
			low = false
		At.ABOARD:
			wait(false)
			_fade(_climb_down)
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
		var held_still: bool = active and main.state.paused
		if active: _veil(dt)
		# The black may have been the way to the Moon.
		if campus==null: return
		advance(0. if held_still else dt)
		_draw_camera(dt)
		_light(dt)
		campus.sun.shadow_enabled = main.render_quality!="low"
		campus.env.ssao_enabled = main.lighting_effects.ao
		# Her line work breaks up without this, and the scene is light enough to afford it.
		pipe.model_vp.msaa_3d = Viewport.MSAA_2X if main.render_quality=="low" else Viewport.MSAA_4X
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
	if motion.carry!=null: helmet.transform = motion.carry.at
	# In the pressure suit she has a helmet of her own.
	helmet.visible = look.parts.outfit!="pressure"

func _tick() -> void:
	var wish := Vector3.ZERO
	var pace := 0.
	if not errand.is_empty():
		var go := toward(errand,motion,TICK)
		wish = go.wish
		pace = go.pace
		if go.done:
			if go.late:
				stranded = true
				motion.stand(errand.at,errand.yaw)
			_arrive(errand.id)
			return
	elif at in [At.FOOT,At.SWING] and at_will():
		wish = steer(main,yaw)
		pace = Explorer.Motion.RUN if main.controls.held("foot_run",main.keys) else Explorer.Motion.BRISK
	motion.advance(TICK,wish,pace,low,false,false)
	frame_y = lerpf(frame_y,motion.pos.y,1.-exp(-TICK*9.))

## Which way the walking keys ask her to go, with the camera looking along `heading`.
static func steer(stage, heading: float) -> Vector3:
	var controls: ControlBindings = stage.controls
	var keys: Dictionary = stage.keys
	var side := float(controls.held("foot_left",keys))-float(controls.held("foot_right",keys))
	var ahead := float(controls.held("foot_forward",keys))-float(controls.held("foot_back",keys))
	return Basis(Vector3.UP,heading)*Vector3(side,0.,ahead).normalized()

## One tick of walking to a spot and turning to face `yaw` there: {wish, pace, done, late}.
static func toward(task: Dictionary, m: Explorer.Motion, dt: float) -> Dictionary:
	task.time += dt
	var out := {"wish": Vector3.ZERO, "pace": 0., "done": false, "late": false}
	var gap := Vector3(task.at.x-m.pos.x,0.,task.at.z-m.pos.z)
	if gap.length()>.07 and not task.has("turn"):
		out.wish = gap.normalized()
		out.pace = minf(Explorer.Motion.WALK,.25+gap.length()*2.2)
	else:
		task.turn = true
		if absf(angle_difference(m.yaw,task.yaw))>.02: out.wish = Basis(Vector3.UP,task.yaw).z
		else: out.done = m.settled
	if task.time>task.get("limit",8.):
		out.done = true
		out.late = true
	return out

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
			out.yaw += .050*sin(.21*motion.time)
			out.dist += .05*sin(.13*motion.time)
			# The same share of the frame whatever its shape.
			out.side = TITLE_PLACE*2.*out.dist*tan(deg_to_rad(out.fov*.5))*_aspect()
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
	if motion.carry!=null: motion.carry.gaze = eye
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
