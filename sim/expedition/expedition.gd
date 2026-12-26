class_name Expedition
extends RefCounted

# The Expedition: who the explorer is, where she and her craft are, and what she has set
# down, which is all a save keeps. The campus (Campus over the Precincts) is drawn in the
# pipeline's model view with the orrery held still behind it. Its areas are the line's stops
# (Crescent.STOPS), the first of which, Academic, is the place "terrace"; "train" is the maglev between them
# and "cable" the car to the summit (Trip). On the Moon the craft, clock
# and ground are a flight's (Spaceflight), and Moonwalk has her body, the keys and the
# camera. While the player looks elsewhere the whole of it waits in `held`. Nothing here
# exists until the title or the mode asks for it.

signal ready

## Where the camera is: the title's, coming round behind her, on foot, at the locker,
## over the planning table, in the shuttle, out on the Moon, aboard the lander there, at a
## train's window, at the pads' cameras in launch control, sitting on a bench, or at the wheel of a car.
enum At {TITLE, SWING, FOOT, LOCKER, TABLE, SEAT, OUT, ABOARD, WINDOW, SCREEN, REST, DRIVE}

const Trip := preload("res://sim/expedition/trip.gd")
const Passenger := preload("res://sim/character/passenger.gd")
const SoftShade := preload("res://sim/expedition/soft_shade.gd")
const VERSION := 5
const PLACE := "terrace"
const LAUNCH := "launch"
const TRAIN := "train"
const CABLE := "cable"
const TRAM := "tram"
## How far past its end a saved ride may be, s: a line surveyed again since may take less time than it did.
const LATE := 60.
const SUMMIT := "summit"
const WINDOW := "train:window"
## The open country, between the places.
const ROAD := "road"
const WHEEL := "car:wheel"
const PLACES := [PLACE,ROAD,LAUNCH,"make","air","trade","research",SUMMIT,TRAIN,CABLE,"pad-a","pad-b","pad-c"]
const MOON := "moon"
const CRAFT := "shuttle-1"
const SEAT := "shuttle-1:port"
const LANDER := "lander-1"
const PARKED := {"id": CRAFT, "vehicle": "ranger", "place": PLACE, "berth": "apron"}
## Aboard the lander she can let time pass this many times faster: half a degree of Sun a second.
const WAIT := 3600.
const TICK := 1./120.
const SEATED := [At.SEAT,At.WINDOW,At.REST,At.DRIVE]
const GLOW := 2.6
## What the bloom takes from one pixel at most: a wet stone can mirror a lamp brighter than the picture can hold.
const GLINT := 40.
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
const ROOM := [Vector3(1.08,.98,.85),Vector3(.80,.75,.70)]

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
## The place she walks in, and each one built so far.
var ground: Precinct = null
var grounds := {}
## The ride she is on, or null.
var trip: Trip = null
## The tram she rides: {line, k}, or {}.
var tram := {}
# What she asked of the island's sky, while she is away from it.
var _kept_sky := {"kind": "", "shift": 0.}
var _kept_cars := {"driving": "", "moved": []}
# The car whose door she is on her way to, and the way the camera behind it looks, about the terrace's +y.
var _wanted_car := ""
# Where she stood before she sat down.
var _came_from := Vector3.ZERO
var _trail := 0.
## The station the next ride is for, or, at one on the way, the one it goes on to and how long it has waited.
var heading := ""
var calling := -1.
## Seen from beside the train or the car instead of from inside it.
var outside := false
## Which pad the cameras are on, or the van goes to.
var sighted := 0
var she: Explorer = null
## The flight suit's helmet: on her hip on the title, then on its case.
var helmet: Node3D = null
var shade: SoftShade = null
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
## Metres from the train when it is seen from outside, and where the pads' cameras are turned.
var far := 44.
var aim := Vector2.ZERO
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
	return campus!=null or active and place!=MOON

## Something of it is on screen to be used.
func here() -> bool:
	return campus!=null or walk!=null

## Her hands are the player's: nothing is fading, loading or walking her somewhere.
## Whether the jump key is hers here. Aboard a lander it stops the clock, as on any flight.
func leaps() -> bool:
	return place!=MOON or at==At.OUT

# Asked for, and taken by the next tick.
var _leap := false
func leap() -> bool:
	var out := _leap
	_leap = false
	return out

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
	var kept: Array = await _load(Explorer.files()+Finishes.files()+PackedStringArray(["sky","sea","grass","table","leaf","shade"].map(func(n): return "res://shaders/expedition/%s.gdshader"%n))+PackedStringArray(["res://shaders/flight/decal.gdshader","res://shaders/flight/steam.gdshader"]))
	await CraftAssets.craft_models_ready(["ranger"])
	building = false
	if mine!=_generation:
		ready.emit()
		return
	var vehicle: Dictionary = Vehicles.get_vehicle("ranger")
	ground = Terrace.new(vehicle.stages[0])
	grounds = {PLACE: ground}
	campus = Campus.new(ground)
	main.pipe.model_root.add_child(campus)
	campus.park(vehicle)
	she = Explorer.new()
	she.wind = Vector3(.8,0.,.5)
	campus.add_child(she)
	helmet = she.spare_helmet()
	campus.add_child(helmet)
	shade = SoftShade.new()
	campus.add_child(shade)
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
	# shaders, a few kilobytes of text each, load here, as many to a frame as it has time for.
	var threaded := func(path: String) -> bool: return not headless and path.get_extension()!="gdshader"
	for path in files:
		if threaded.call(path) and ResourceLoader.load_threaded_request(path)==OK: _asked.append(path)
	var began := Time.get_ticks_usec()
	for path in files:
		if not threaded.call(path):
			kept.append(load(path))
			if not headless and Time.get_ticks_usec()-began>4000:
				await main.get_tree().process_frame
				began = Time.get_ticks_usec()
			continue
		while ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS: await main.get_tree().process_frame
		_asked.erase(path)
		kept.append(ResourceLoader.load_threaded_get(path))
	return kept

# Files asked for on other threads and not yet fetched.
var _asked: Array[String] = []

## At exit: a load that outlives the renderer uses what is already gone.
func collect() -> void:
	for path in _asked: ResourceLoader.load_threaded_get(path)
	_asked.clear()
	if not CraftAssets.PENDING.is_empty(): CraftAssets.craft_models_ready(CraftAssets.PENDING.keys())

func _reset() -> void:
	if at==At.SEAT: _unseat()
	if at==At.DRIVE: she.show_head(true)
	at = At.TITLE
	trip = null
	tram = {}
	heading = ""
	calling = -1.
	outside = false
	_go_to(PLACE)
	motion = Explorer.Motion.new(0.,ground)
	motion.stand(START,START_YAW)
	frame_y = motion.pos.y
	look = Appearance.standard()
	she.wear(look)
	clock = 0.
	campus.skies.clock = 0.
	campus.skies.restore({})
	campus.cars.clear()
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
	for gate in ground.gates: gate.open = 0.
	helmet.transform = _on_case()
	campus.slide()
	_doors_of_train()

static func _on_case() -> Transform3D:
	return Explorer.Motion.Carry.standing(Terrace.CASE,START_YAW-1.35)

# The model view and bloom are shared with the hangar's studio, so note what they were.
func _take_view() -> void:
	var pipe: RenderPipeline = main.pipe
	var cam: Camera3D = pipe.model_cam
	_saved = {"env": cam.environment, "near": cam.near, "far": cam.far, "fov": cam.fov, "transform": cam.transform,
		"threshold": pipe.postfx.threshold, "cap": pipe.postfx.cap, "studio": main.model_view.root.visible, "msaa": pipe.model_vp.msaa_3d, "quality": main.render_quality}
	_frame_view()
	pipe.postfx.threshold = GLOW
	pipe.postfx.cap = GLINT

# Entering a mode closes the hangar, which gives the studio's view back.
func _frame_view() -> void:
	var cam: Camera3D = main.pipe.model_cam
	main.model_view.root.visible = false
	cam.environment = campus.env
	cam.near = .05
	cam.far = 32000.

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
	_kept_sky = campus.skies.save()
	_kept_cars = campus.cars.save()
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
	pipe.postfx.cap = _saved.cap
	main.model_view.root.visible = _saved.studio
	# A new quality setting has already chosen its own.
	pipe.model_vp.msaa_3d = _saved.msaa if _saved.quality==main.render_quality else pipe.local_vp.msaa_3d
	pipe.model_root.remove_child(campus)
	campus.finish()
	campus.queue_free()
	campus = null
	Country.release()
	Roads.release()
	Towns.release()
	Trams.release()
	TownKit.release()
	TownView.release()
	TramView.release()
	tram = {}
	Crescent.release()
	ground = null
	grounds = {}
	trip = null
	helmet = null
	shade = null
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
	_build_around(PLACE)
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
		_kept_sky = saved.sky
		_kept_cars = saved.cars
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
		"ownEyes": own_eyes, "look": look.duplicate(true), "clock": clock, "sky": campus.skies.save() if campus!=null else _kept_sky, "cars": campus.cars.save() if campus!=null else _kept_cars, "craft": [PARKED.duplicate()], "ride": {}}
	if place!=MOON:
		var here_ := motion.pos if place!=ROAD else campus._frame*motion.pos
		# A tram is not saved: she has got off at the next stop.
		if not tram.is_empty():
			var stop: Array = tram.line.next(tram.k,clock)
			var side: int = tram.line.at(tram.k,clock).side
			here_ = Trams.platform(tram.line,stop[0],side)*Vector3(1.4,0.,0.)
			out.place = ROAD
		out.merge({"at": [here_.x,here_.z], "yaw": motion.yaw, "seat": {At.SEAT: SEAT, At.WINDOW: WINDOW, At.DRIVE: WHEEL}.get(at,""),
			"carried": "", "instruments": [], "prints": []})
		if trip!=null: out.ride = {"from": trip.from, "to": trip.to, "bound": trip.bound, "clock": trip.clock}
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

## A save from before the Moon, the train or its other stations, in today's form.
static func upgraded(s: Dictionary) -> Dictionary:
	if s.version==VERSION: return s
	var out := s.duplicate(true)
	out.merge({"carried": "", "instruments": [], "prints": [], "ride": {}, "sky": {"kind": "", "shift": 0.}, "cars": {"driving": "", "moved": []}})
	if not out.ride.is_empty() and not out.ride.has("from"): out.ride.merge({"from": LAUNCH if out.ride.get("to")==PLACE else PLACE, "bound": out.ride.get("to")})
	# Before the airport the line ran straight from Manufacturing to Trade.
	if out.version<5 and not out.ride.is_empty() and "make" in [out.ride.from,out.ride.to] and "trade" in [out.ride.from,out.ride.to]:
		out.ride.to = "air"
		out.ride.clock = minf(float(out.ride.clock),Trip.new(out.ride.from,"air").total())
	out.version = VERSION
	return out

## Where she is, for a list of saves.
static func whereabouts(s: Dictionary) -> String:
	if s.place==MOON: return "in the lander on the Moon" if s.seat!="" else "out on the Moon"
	if s.seat==WHEEL: return "driving on the island"
	if s.place==ROAD:
		var town := "" if Towns._held==null else Towns.held().name_at(Vector2(float(s.at[0]),float(s.at[1])))
		return "in %s" % town if town!="" else "beside the island road"
	if s.place==TRAIN: return "on the train to %s" % Trip.name_of(s.ride.bound)
	if s.place==CABLE: return "in the cable car"
	if s.place==SUMMIT: return "at the observatory"
	if s.place!=PLACE and Crescent.STOPS.has(s.place): return "at %s" % ("the Launch area" if s.place==LAUNCH else Crescent.STOPS[s.place].name)
	if Crescent.PADS.has(s.place): return "at %s" % Crescent.PADS[s.place].name
	if s.seat!="": return "in the Survey Shuttle"
	return "on the terrace" if s.at[1]<Terrace.BACK else "at Academic"

## Where she is now, or where she waits.
func standing() -> String:
	if not held.is_empty(): return whereabouts(held.expedition)
	if place==MOON: return whereabouts({"place": place, "seat": "x" if at==At.ABOARD else ""})
	return whereabouts(capture())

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
	if s.version>=3: fields.append("ride")
	if s.version>=4: fields.append_array(["sky","cars"])
	for key in s:
		if key not in fields: return "the expedition has an unknown field \"%s\"." % str(key)
	for key in fields:
		if not s.has(key): return "the expedition has no %s." % key
	s = upgraded(s)
	var away: bool = s.place==MOON
	if s.system!="solar" or not (s.body=="Moon" if away else s.body=="Earth" and s.place in PLACES): return "the expedition is at a place this game does not have."
	var p: Variant = s.get("at")
	if not p is Array or p.size()!=2 or not _number(p[0]) or not _number(p[1]): return "the expedition does not say where she stands."
	if not _number(s.get("yaw")): return "the expedition does not say which way she faces."
	if not _number(s.get("clock")) or s.clock<0.: return "the expedition's clock is malformed."
	if Skies.error(s.sky)!="": return Skies.error(s.sky)
	if not s.get("ownEyes") is bool: return "the expedition's cabin view is malformed."
	if Motorpool.error(s.cars)!="": return Motorpool.error(s.cars)
	var driving: bool = s.seat is String and s.seat==WHEEL
	if driving!=(s.cars.driving!="") or driving and s.place in [MOON,TRAIN,CABLE,SUMMIT]: return "she is at the wheel of no car."
	if not driving and s.get("seat") not in ["",{MOON: LANDER, PLACE: SEAT, TRAIN: WINDOW}.get(s.place,"")]: return "she is in a seat this game does not have."
	var riding: bool = s.place in [TRAIN,CABLE]
	if not s.ride is Dictionary or s.ride.is_empty()==riding: return "the expedition's ride is malformed."
	if riding and not _rides(s.ride,s.place==CABLE): return "the expedition's ride is malformed."
	var bad := Appearance.error(s.get("look"))
	if bad!="": return bad+"."
	if not s.craft is Array or s.craft.size()!=(2 if away else 1) or s.craft[0]!=PARKED: return "the parked craft are not ones this game knows."
	bad = Moonwalk.error(s,bodies)
	if bad!="": return bad+"."
	if away or driving: return ""
	if s.place==ROAD: return "" if Wayside.dry(Vector3(p[0],0.,p[1])) else "she stands in the sea."
	if not _make(s.place).standable(Vector3(p[0],0.,p[1])): return "she stands inside something."
	return ""

static func _rides(ride: Dictionary, lifted: bool) -> bool:
	if ride.size()!=4 or not ride.get("from") is String or not ride.get("to") is String or not Trip.joined(ride.from,ride.to): return false
	if (ride.from==SUMMIT or ride.to==SUMMIT)!=lifted or not (ride.get("bound")==ride.to if lifted else Crescent.STOPS.has(ride.get("bound",""))): return false
	return _number(ride.get("clock")) and ride.clock>=0. and ride.clock<=Trip.new(ride.from,ride.to).total()+LATE

static func _make(id: String) -> Precinct:
	match id:
		LAUNCH: return LaunchPark.new()
		"make": return WorksPark.new()
		"air": return AirPark.new()
		"trade": return HarbourPark.new()
		"research": return ResearchPark.new()
		SUMMIT: return SummitPark.new()
		TRAIN,CABLE: return _car(id)
		"pad-a","pad-b","pad-c": return PadDeck.new(id)
	return Terrace.new(Vehicles.get_vehicle("ranger").stages[0])

# The middle car, or the cable car's cabin, by itself, under way.
static func _car(id: String) -> Precinct:
	var out := Coach.new()
	if id==TRAIN: Carriage.lay(Terrace.Plot.new(out,Crescent.DOCK,1))
	else: Gondola.lay(out)
	for gate in out.gates: gate.barred = true
	out.settle()
	return out

class Coach extends Precinct:
	func height(_x: float, _z: float) -> float: return Crescent.LEVEL

static func _number(v: Variant) -> bool:
	return (v is float or v is int) and is_finite(float(v))

## Put her back where a checked save has her.
func restore(s: Dictionary) -> void:
	_reset()
	look = (s.look as Dictionary).duplicate(true)
	she.wear(look)
	clock = float(s.clock)
	campus.skies.clock = clock
	campus.skies.restore(s.sky)
	if s.seat==WHEEL or s.place==ROAD:
		_put_down(s)
		return
	campus.cars.restore(s.cars)
	motion.stand(Vector3(float(s.at[0]),0.,float(s.at[1])),float(s.yaw))
	yaw = motion.yaw
	frame_y = motion.pos.y
	own_eyes = s.ownEyes
	at = At.FOOT
	if s.place!=PLACE:
		if s.place in [TRAIN,CABLE]: trip = Trip.new(s.ride.from,s.ride.to,float(s.ride.clock),s.ride.bound)
		var there: String = s.place if trip==null else trip.to
		_build_around(there)
		campus.need(there)
		_go_to(s.place)
		motion.move_to(ground)
		motion.stand(Vector3(float(s.at[0]),0.,float(s.at[1])),float(s.yaw))
		frame_y = motion.pos.y
		_ride(0.)
	if s.seat==SEAT: _seat()
	elif s.seat==WINDOW: _sit_down()
	veil = 1.
	fading = -1.
	panel.refresh()

# On the road or at the wheel, where the place she is in follows from where that is.
func _put_down(s: Dictionary) -> void:
	var driving: bool = s.seat==WHEEL
	var home := Vector3(float(s.at[0]),0.,float(s.at[1]))
	if driving:
		for row: Dictionary in s.cars.moved:
			if row.id==s.cars.driving: home = Vector3(row.at[0],row.at[1],row.at[2])
	_round_about(home)
	for id: String in Crescent.STOPS:
		if campus._yards()[id][1].has_point(_flat(campus._yards()[id][0]*home)): campus.need(id)
	if s.place!=PLACE: campus.need(Campus.ROADS)
	campus.cars.restore(s.cars)
	_stand_in(home)
	own_eyes = s.ownEyes
	at = At.FOOT
	if driving: _take_wheel(s.cars.driving)
	else:
		motion.move_to(ground)
		motion.stand(campus._frame.affine_inverse()*home,float(s.yaw))
		yaw = motion.yaw
		frame_y = motion.pos.y
	veil = 1.
	fading = -1.
	panel.refresh()

## Another hour or another weather, "" for either as it is. The view goes dark while the sky is changed.
func ask_sky(kind: String, hour: String) -> void:
	if campus==null or fading!=0.: return
	_fade(func():
		campus.skies.ask(kind,hour)
		_mixed = [])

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
		# At the wheel both are the handbrake, which is held and so read from the keys that are down.
		if at==At.DRIVE and (controls.matches("foot_crouch",key) or controls.matches("foot_jump",key)): return false
		if controls.matches("foot_crouch",key):
			low = not low
			return true
		if controls.matches("foot_jump",key) and leaps():
			# Time may have been stopped elsewhere, where this key does that.
			if main.state.paused: main.state.paused = false
			elif low: low = false
			elif at in [At.FOOT,At.OUT] and at_will() and errand.is_empty(): _leap = true
			return true
		if controls.matches("foot_view",key):
			if at==At.SEAT: _face(not own_eyes)
			elif at==At.TABLE: _fade(func(): _to_moon())
			elif at==At.SCREEN: sighted = (sighted+1)%Crescent.PADS.size()
			elif at==At.DRIVE: _face_road(not outside)
			elif trip!=null or place==TRAM: _look_from(not outside)
			elif in_car() and not in_cab(): heading = _another()
			elif near().get("id","")=="van": sighted = (sighted+1)%Crescent.PADS.size()
			return true
		if controls.matches("foot_wait",key):
			if at==At.ABOARD: wait(not waiting)
			elif at==At.DRIVE:
				if campus.cars.driven.velocity.length()<3.: _fade(_back_on_road)
			elif trip!=null: _fade(_skip)
			elif place==TRAM: _fade(_next_stop)
			elif in_car() and errand.is_empty():
				_fade(func():
					_leave_for(_other())
					_skip())
			return true
		if controls.matches("foot_sky",key):
			if place!=MOON: panel.show_sky(not panel.sky_open())
			return true
		if controls.matches("foot_map",key):
			if place!=MOON: panel.map.open(not panel.map.wide)
			return true
		if controls.matches("foot_atlas",key):
			if at in [At.FOOT,At.TABLE,At.OUT,At.ABOARD,At.WINDOW,At.DRIVE] and why_not()=="": main.set_app_mode("explore")
			return true
		if at in [At.LOCKER,At.TABLE,At.SCREEN] and [&"foot_forward",&"foot_back",&"foot_left",&"foot_right"].any(func(a): return controls.matches(a,key)):
			leave_view()
			return false
	return false

func drag(dx: float, dy: float) -> void:
	_idle = 0.
	if at==At.SEAT or at==At.DRIVE and not outside:
		seat.look.x = clampf(seat.look.x+dx*.0032,-1.35,1.35)
		seat.look.y = clampf(seat.look.y-dy*.0032*(-1. if own_eyes else 1.),-.62,.55)
	elif at==At.DRIVE:
		aim.x = wrapf(aim.x-dx*.0055,-PI,PI)
		aim.y = clampf(aim.y+dy*.0042,-.14,.9)
	elif at==At.SCREEN:
		aim.x = clampf(aim.x-dx*.002,-.9,.9)
		aim.y = clampf(aim.y+dy*.0006,0.,.35)
	elif outside and not tram.is_empty():
		aim.x = wrapf(aim.x-dx*.0055,-PI,PI)
		aim.y = clampf(aim.y+dy*.0042,-.24,1.1)
	elif at in [At.FOOT,At.WINDOW,At.REST]:
		yaw = wrapf(yaw-dx*.0055,-PI,PI)
		pitch = clampf(pitch+dy*.0042,-.10 if not outside else -.02,1.15)
	elif walk!=null: walk.drag(dx,dy)

func wheel(dy: float) -> void:
	if walk!=null: walk.wheel(dy)
	elif at==At.DRIVE: dist = clampf(dist*(1.+dy*.0009),2.,6.)
	elif outside: far = clampf(far*(1.+dy*.0009),16. if tram.is_empty() else 9.,90. if tram.is_empty() else 60.)
	elif at in [At.FOOT,At.REST]: dist = clampf(dist*(1.+dy*.0009),1.35,6.)

## Inside the car of a train or the cable car's cabin, docked or under way.
func in_car() -> bool:
	if campus==null: return false
	if in_cab(): return true
	if not Crescent.STOPS.has(place) and place!=TRAIN: return false
	var p := motion.pos-Crescent.DOCK
	return absf(p.x)<Carriage.WALL and absf(p.z)<Carriage.LONG

func in_cab() -> bool:
	return campus!=null and place in ["research",SUMMIT,CABLE] and Gondola.holds(motion.pos)

# Where the next ride from here goes.
func _other() -> String:
	if in_cab(): return "research" if place==SUMMIT else SUMMIT
	if heading!="" and heading!=place: return heading
	return LAUNCH if place==PLACE else PLACE

# The stop after that one, round the line.
func _another() -> String:
	var next := Crescent.after(_other())
	return next if next!=place else Crescent.after(next)

## The spot she is close enough to use, or {}.
func near() -> Dictionary:
	if at!=At.FOOT or not errand.is_empty() or place in [TRAIN,CABLE]: return {}
	if place==TRAM:
		var ahead := Basis(Vector3.UP,yaw).z
		return TramView.Inside.seat(motion.pos,Vector2(ahead.x,ahead.z).normalized())
	var best := {}
	var least := REACH
	for spot: Dictionary in (SPOTS+ground.spots if place==PLACE else ground.spots):
		var d := Vector2(motion.pos.x-spot.at.x,motion.pos.z-spot.at.z).length()
		if d<least and absf(motion.pos.y-ground.height(spot.at.x,spot.at.z))<.3:
			least = d
			best = spot
	if not best.is_empty(): return best
	var aboard := _tram_door()
	if not aboard.is_empty(): return aboard
	var car := campus.cars.beside(campus._frame*motion.pos)
	if car!=null:
		var into := campus._frame.affine_inverse()
		var side := into.basis*(Basis(Vector3.UP,car.yaw).x)*-Motorpool.side(car)
		return {"id": "wheel", "say": "Drive the %s" % car.spec.name, "car": car.id, "at": into*Motorpool.door(car), "yaw": atan2(side.x,side.z)}
	return _bench()

## What she can sit on, each place at it: how far along it either way from its middle, where the front of its cushion
## is, m, and which way it faces: 1 is +z, 0 either side.
const SITS := {"bench": [[.7,.02,0]], "room_chair": [[0.,.08,-1]], "room_seat": [[1.5,.62,1]], "ctrl_chair": [[0.,.10,1]], "works_chair": [[0.,.06,1]],
	"acad_chair": [[0.,.06,1]], "acad_easy": [[0.,.10,1]], "acad_window": [[1.5,.48,1]], "acad_seat_b": [[0.,.10,1]], "quay_chair": [[0.,.10,1]], "air_seats": [[1.05,.05,1]], "air_chair": [[0.,.06,1]],
	"pine_chair": [[0.,.10,1]], "pine_boots": [[.5,.12,1]],
	"quay_picnic": [[.6,-.66,1],[.6,-.66,-1]], "quay_chess": [[0.,-.74,1],[0.,-.74,-1]], "yard_table": [[.6,-.66,1],[.6,-.66,-1]]}

# Where along a seat she sits down, who would like to at `x`: beside whoever is there already, or INF if there is no room.
func _beside(seat_: Transform3D, side: float, half: float, x: float) -> float:
	const WIDE := .64
	for crowd in campus.crowds:
		var there := crowd.sitters(campus._frame*seat_,side)
		for other in there:
			if absf(x-other)>=WIDE: continue
			var to := [other+WIDE,other-WIDE].filter(func(q: float) -> bool: return absf(q)<=half and not Array(there).any(func(o: float) -> bool: return absf(o-q)<WIDE-.01))
			if to.is_empty(): return INF
			to.sort_custom(func(a: float, b: float) -> bool: return absf(a-x)<absf(b-x))
			return to[0]
	return x

# A seat beside her: facing the side she is on, where it has no back.
func _bench() -> Dictionary:
	var best := {}
	var least := INF
	for prop: Dictionary in ground.props+([] if ground.annex==null else ground.annex.props):
		if not SITS.has(prop.id) or prop.at.origin.distance_squared_to(motion.pos)>5.: continue
		var there: Vector3 = prop.at.affine_inverse()*motion.pos
		if absf(there.y)>.4: continue
		for row: Array in SITS[prop.id]:
			var side: float = row[2] if row[2]!=0 else (signf(there.z) if absf(there.z)>.01 else 1.)
			var ahead: float = there.z*side-row[1]
			if absf(there.x)>row[0]+.70 or ahead>.95 or ahead<-.80: continue
			var spot := Vector3(clampf(there.x,-row[0],row[0]),0.,row[1]*side)
			spot.x = _beside(prop.at,side,row[0],spot.x)
			if spot.x==INF: continue
			var gap := Vector2(there.x-spot.x,there.z-spot.z).length()
			if gap>=least: continue
			least = gap
			var way: Vector3 = prop.at.basis.z*side
			best = {"id": "sit", "say": "Sit down", "bench": prop.at.translated_local(spot), "at": motion.pos, "yaw": atan2(way.x,way.z)}
	return best

## What the prompt says: {say, more [[action, text]], key (false when it only says why not)}.
func offer() -> Dictionary:
	if loading: return {"say": "Going down to the Moon", "key": false} if walk==null and place==MOON else {}
	if fading>0. or not active: return {}
	match at:
		At.FOOT,At.REST when place==TRAM: return _tram_offer()
		At.WINDOW,At.FOOT when outside: return {"say": "Look from inside", "more": [["foot_wait","Skip the ride"]]}
		At.WINDOW: return {"say": "Stand up", "more": _on_the_way()}
		At.SCREEN:
			return {"say": "Step back", "more": [["foot_view","Next pad"]], "note": _pad_name()}
		At.FOOT:
			if place==CABLE: return {"say": "Look from outside", "more": [["foot_wait","Skip the ride"]]}
			if trip!=null: return {"say": "Sit by the window", "more": _on_the_way()}
			if in_cab(): return {"say": "Ride %s" % ("down to Research" if place==SUMMIT else "up to the observatory"), "more": [["foot_wait","Go straight there"]]}
			if in_car() and calling>=0.: return {"say": "Go on to %s now" % Trip.name_of(heading), "more": [["foot_view","Another stop"]]}
			if in_car(): return {"say": "Leave for %s" % Trip.name_of(_other()), "more": [["foot_view","Another stop"],["foot_wait","Go straight there"]]}
			var spot := near()
			if spot.is_empty(): return {}
			if spot.id=="van": return {"say": "Ride out to %s" % _pad_name(), "more": [["foot_view","Another pad"]]}
			return {"say": "Take off the pressure suit" if spot.id=="suit" and look.parts.outfit=="pressure" else spot.say}
		At.REST: return {"say": "Stand up"}
		At.DRIVE:
			var car := campus.cars.driven
			var kmh := "%d km/h" % roundi(absf(car.pace())*3.6)
			var more := [["foot_view","Look from behind it" if not outside else "Look through her eyes"]]
			if not car.still(): return {"say": "", "key": false, "more": more+[["foot_crouch","Handbrake"]], "note": kmh}
			return {"say": "Get out", "more": more+[["foot_wait","Put it back on the road"]], "note": kmh}
		At.TABLE: return {"say": "Step back from the table", "more": [["foot_view","Begin at a lander on the Moon"],["foot_atlas","Look at another world"]]}
		At.SEAT: return {"say": "Leave the shuttle", "more": [["foot_view","See the cabin" if own_eyes else "Look through her eyes"]]}
		At.ABOARD:
			if waiting: return {"say": "Step out", "more": [["foot_wait","Stop. %d h %02d min have gone by" % [int(waited/3600.),int(waited/60.)%60]]]}
			return {"say": "Step out", "more": [["foot_wait","Let time pass"],["foot_atlas","Look at another world"]]}
		At.OUT:
			var now := walk.offer()
			return {} if now.is_empty() else {"say": now.say, "key": now.id!=""}
	return {}

func _on_the_way() -> Array:
	if trip==null: return []
	return [["foot_view","Look from outside"],["foot_wait","Skip the ride"]]

func _pad_name() -> String:
	var pad: Dictionary = Crescent.PADS.values()[sighted]
	return "%s, %s" % [pad.name,str(Vehicles.get_vehicle(pad.vehicle).name).get_slice(" /",0)]

func use() -> void:
	match at:
		At.SEAT: _fade(_step_out)
		At.WINDOW,At.FOOT,At.REST when outside: _look_from(false)
		At.WINDOW: _fade(_stand_up)
		At.LOCKER,At.TABLE,At.SCREEN: leave_view()
		At.REST: _fade(_get_up)
		At.DRIVE:
			if campus.cars.driven.still(): _fade(_leave_wheel)
		At.OUT:
			walk.use()
			low = false
		At.ABOARD:
			wait(false)
			_fade(_climb_down)
		At.FOOT when place==TRAM:
			var pad := near()
			if not pad.is_empty(): _fade(_rest.bind(pad))
			elif Trams.standing(tram.line,tram.k,clock)>=0: _fade(_off_tram)
		At.FOOT when place==CABLE: _look_from(true)
		At.FOOT when trip!=null: _fade(_sit_down)
		At.FOOT when in_car(): _leave_for(_other())
		At.FOOT:
			var spot := near()
			if spot.is_empty(): return
			if spot.id=="sit":
				_fade(_rest.bind(spot))
				return
			if spot.id=="tram":
				_fade(_on_tram.bind(spot.line,spot.k))
				return
			errand = {"at": spot.at, "yaw": spot.yaw, "id": spot.id, "time": 0.}
			if spot.id=="wheel":
				_wanted_car = spot.car
				campus.cars.doors[spot.car] = 5.
			low = false
	panel.refresh()

func leave_view() -> void:
	if at not in [At.LOCKER,At.TABLE,At.SCREEN]: return
	at = At.FOOT
	yaw = motion.yaw
	pitch = WALK.pitch
	_go(.9)
	panel.refresh()

func _get_to(id: String) -> void:
	errand = {}
	match id:
		"locker":
			at = At.LOCKER
			_go(1.)
		"table":
			at = At.TABLE
			_go(1.1)
		"shuttle": _fade(_seat)
		"wheel": _fade(_take_wheel.bind(_wanted_car))
		"suit": _fade(_change)
		"cameras":
			aim = Vector2.ZERO
			_fade(func():
				at = At.SCREEN
				panel.refresh())
		"van": _fade(_by_van.bind(Crescent.PADS.keys()[sighted]))
		"back": _fade(_by_van.bind(LAUNCH))
	panel.refresh()

func _choose(group: String, id: String) -> void:
	var next := look.duplicate(true)
	next[group.get_slice(".",0)][group.get_slice(".",1)] = id
	if Appearance.error(next)!="" or not she.has_outfit(next.parts.outfit): return
	look = next
	she.wear(look)
	panel.refresh()

# Into the pressure suit with its helmet on, or back into the flight suit.
func _change() -> void:
	var next := look.duplicate(true)
	var on: bool = look.parts.outfit!="pressure" and she.has_outfit("pressure")
	next.parts.outfit = "pressure" if on else "flight"
	next.parts.helmet = "on" if on else "off"
	look = next
	she.wear(look)
	panel.refresh()

# To a pad or back, set down beside the van.
func _by_van(there: String) -> void:
	campus.need(there)
	_go_to(there)
	motion.move_to(ground)
	for spot: Dictionary in ground.spots:
		if spot.id in ["van","back"]: motion.stand(spot.at,0. if there!=LAUNCH else PI*.5)
	yaw = motion.yaw
	pitch = WALK.pitch if there==LAUNCH else -.10
	frame_y = motion.pos.y
	_mixed = []
	panel.refresh()

# THE TRAMS

# The door of a standing tram that she is at.
func _tram_door() -> Dictionary:
	var home := campus._frame*motion.pos
	for line in Trams.lines():
		for k in line.count:
			var at := line.tram(k,clock)
			if at.origin.distance_squared_to(home)>400. or Trams.standing(line,k,clock)<0: continue
			var side: int = line.at(k,clock).side
			var there := at.affine_inverse()*home
			var gap := INF
			for door: float in TramView.DOORS: gap = minf(gap,Vector2(there.x-side*(Trams.BOX.x+.45),there.z-door).length())
			if gap<1.7: return {"id": "tram", "say": "Board the %s to %s" % [_the(line.name),line.stops[_next_of(line,k)][0]], "line": line, "k": k, "at": motion.pos, "yaw": motion.yaw}
	return {}

static func _the(name_: String) -> String:
	return name_.left(1).to_lower()+name_.substr(1) if not name_.begins_with("City") else name_

# The stop a tram goes to from where it stands or is.
func _next_of(line: Trams.Line, k: int) -> int:
	return line.next(k,clock+Trams.DWELL if Trams.standing(line,k,clock)>=0 else clock)[0]

func _on_tram(line: Trams.Line, k: int) -> void:
	# It may have gone while the view was fading.
	var there := line.tram(k,clock).affine_inverse()*(campus._frame*motion.pos)
	var on := clampf(there.z,-11.,11.)
	tram = {"line": line, "k": k}
	place = TRAM
	ground = TramView.Inside.new(line)
	grounds[TRAM] = ground
	campus.lay(line.aboard(k,clock,on),"")
	motion.move_to(ground)
	motion.stand(Vector3(0.,Trams.FLOOR,on),0.)
	yaw = PI if line.at(k,clock).side>0 else 0.
	pitch = .10
	frame_y = motion.pos.y
	_mixed = []
	panel.refresh()

func _tram_offer() -> Dictionary:
	var line: Trams.Line = tram.line
	var to: String = line.stops[_next_of(line,tram.k)][0]
	var stand := Trams.standing(line,tram.k,clock)
	var left: float = line.next(tram.k,clock)[1]
	var note := "%s, the doors are open" % line.stops[stand][0] if stand>=0 else "%s, next stop %s in %d:%02d" % [line.name,to,int(left)/60,int(left)%60]
	var more := [["foot_view","Look from outside"],["foot_wait","Go straight to %s" % to]]
	if outside: return {"say": "Look from inside", "more": more.slice(1), "note": note}
	if at==At.REST: return {"say": "Stand up", "more": more, "note": note}
	# By a seat it is the seat, and by a door the door.
	if not near().is_empty(): return {"say": "Sit down", "more": more, "note": note}
	if stand>=0: return {"say": "Get off at %s" % line.stops[stand][0], "more": more}
	return {"say": "", "key": false, "more": more, "note": note}

func _off_tram() -> void:
	if tram.is_empty(): return
	var line: Trams.Line = tram.line
	var stop: int = line.next(tram.k,clock)[0]
	var side: int = line.at(tram.k,clock).side
	var stand := Trams.platform(line,stop,side)
	# Beside the door she was nearest to.
	var z := (stand.affine_inverse()*(campus._frame*motion.pos)).z
	var home := stand*Vector3(1.1,0.,clampf(z,-Trams.STAND.y+1.,Trams.STAND.y-1.))
	tram = {}
	outside = false
	grounds.erase(TRAM)
	place = ROAD
	_lay_road(home)
	_stand_in(home)
	motion.move_to(ground)
	var into := campus._frame.affine_inverse()
	motion.stand(into*home,atan2((into.basis*stand.basis.x).x,(into.basis*stand.basis.x).z))
	yaw = motion.yaw
	pitch = WALK.pitch
	frame_y = motion.pos.y
	_mixed = []
	panel.refresh()

# The clock goes on to where it stands at the next stop.
func _next_stop() -> void:
	if tram.is_empty(): return
	var line: Trams.Line = tram.line
	var by := 0.
	if Trams.standing(line,tram.k,clock)>=0:
		while Trams.standing(line,tram.k,clock+by)>=0: by += 1.
	clock += by
	clock += line.next(tram.k,clock)[1]+.3
	_trail = _tram_way()

func _ride_tram() -> void:
	if tram.is_empty(): return
	# The part of it she is in lies still, and the rest of it bends about her.
	var at_: Transform3D = tram.line.aboard(tram.k,clock,_along())
	campus.lay(at_,"")
	campus.skies.hood = Transform3D.IDENTITY
	campus.skies.hood_size = Vector3(Trams.BOX.x,Trams.TALL,Trams.BOX.y)
	_walked = (_walked+1)%8
	if _walked==0: _round_about(at_.origin)

# How far along the tram she is.
func _along() -> float:
	return (seat as Passenger).frame.origin.z if at==At.REST else motion.pos.z

# Which way it goes, about +y on the island.
func _tram_way() -> float:
	var out: Vector3 = tram.line.tram(tram.k,clock).basis.z*-float(tram.line.at(tram.k,clock).side)
	return atan2(out.x,out.z)

# THE TRAIN

# Stand her world on another place's floor. Every station and the car between them put the
# car at the same metres, so a rider is not moved.
func _go_to(id: String) -> void:
	place = id
	if not grounds.has(id): grounds[id] = _make(id)
	ground = grounds[id]
	if campus!=null and id not in [TRAIN,CABLE]: campus.lay(Crescent.frame(id),id)

# Begin making a place, what can be seen from it and the way to it.
func _build_around(id: String) -> void:
	var places := [id]
	match id:
		LAUNCH: places.append_array(Crescent.PADS.keys())
		SUMMIT: places.append("research")
		_:
			if Crescent.PADS.has(id): places = [LAUNCH]+Crescent.PADS.keys()
	for there: String in places:
		if there==PLACE or Crescent.PADS.has(there):
			if there!=PLACE: campus.raise(there)
			continue
		if not grounds.has(there): grounds[there] = _make(there)
		campus.raise(there,grounds[there])
	if id==PLACE: campus.raise(Campus.ACADEMY,ground.annex if ground is Terrace else grounds[PLACE].annex)
	var stop: String = id if Crescent.STOPS.has(id) else ("research" if id==SUMMIT else LAUNCH)
	for leg: String in [stop,Crescent.after(stop,-1)]: campus.raise(Campus.LEGS+leg)
	campus.raise(Campus.ROADS)
	if stop=="research": campus.raise(Campus.LIFT)
	campus.raise(Campus.CARS)
	campus.settle_towns(campus._frame.origin if campus.place!="" else Vector3.ZERO)

func _leave_for(last: String) -> void:
	errand = {}
	low = false
	calling = -1.
	var lifted := in_cab()
	trip = Trip.new(place,last if lifted else Trip.toward(place,last),0.,last)
	heading = ""
	var from_ := ground
	_go_to(CABLE if lifted else TRAIN)
	# The doors go on from where they stand.
	var kind := "cab" if lifted else "car"
	var open := _doors_of(from_,kind)
	for i in 2: _doors_of(ground,kind)[i].open = open[i].open
	motion.move_to(ground)
	_build_around(trip.to)
	panel.refresh()

func _arrive() -> void:
	# It may have got there while the view was fading.
	if trip==null: return
	var there := trip.to
	var on := trip.bound
	var lifted := trip.lifted()
	if there==on:
		if at==At.WINDOW: _stand_up()
		outside = false
	trip = null
	_build_around(there)
	campus.need(there)
	_go_to(there)
	for gate in ground.gates: gate.open = 0.
	motion.move_to(ground)
	campus.slide()
	if not lifted:
		campus.train.home = there
		campus.train.follow(null)
		campus.train.say(Trip.name_of(there))
	_doors_of_train()
	# A train that only calls here goes on by itself.
	heading = "" if there==on else on
	calling = -1. if there==on else 0.
	_mixed = []
	panel.refresh()

# Straight to where she means to get out.
func _skip() -> void:
	if trip==null: return
	if trip.to!=trip.bound:
		var last := trip.bound
		trip = Trip.new(Crescent.after(last,-1),last)
	_arrive()

static func _doors_of(on: Precinct, kind: String) -> Array[Precinct.Gate]:
	return on.gates.filter(func(g: Precinct.Gate): return g.kind==kind)

static func _car_doors(on: Precinct) -> Array[Precinct.Gate]:
	return _doors_of(on,"car")

func _doors_of_train() -> void:
	if place not in [SUMMIT,CABLE]: campus.train.slide(_car_doors(ground))
	campus.slide_cab(_doors_of(ground,"cab"))

# The world goes by: once a frame aboard, or while a train she is in calls at a station.
func _ride(dt: float) -> void:
	if trip==null:
		if calling<0.: return
		calling += dt
		if not in_car() and at!=At.WINDOW:
			calling = -1.
			heading = ""
		elif calling>Trip.CALL and fading==0.: _leave_for(heading)
		return
	trip.clock += dt
	if trip.done():
		_arrive()
		return
	campus.lay(trip.frame(),"")
	if trip.lifted(): return
	campus.stand_train(true)
	campus.train.follow(trip)
	campus.train.say(trip.board())

func _sit_down() -> void:
	if trip==null: return
	at = At.WINDOW
	low = false
	# Facing the way it goes.
	var back := not trip.ahead()
	var spot := Carriage.SEAT*Vector3(1.,1.,-1. if back else 1.)
	seat = Passenger.new(Transform3D(Basis(Vector3.UP,0. if back else PI),Crescent.DOCK+spot))
	yaw = -.52 if not back else PI+.52
	pitch = .06
	panel.refresh()

func _stand_up() -> void:
	if at!=At.WINDOW: return
	at = At.FOOT
	var back := absf(angle_difference(0.,(seat as Passenger).facing()))<1.
	motion.stand(Crescent.DOCK+Vector3(-.1,0.,-2.2 if back else 2.2),-PI*.5)
	yaw = motion.yaw
	pitch = WALK.pitch
	frame_y = motion.pos.y
	seat = Explorer.Sitting.new(campus.vehicle.interior.seat)
	panel.refresh()

func _look_from(beside: bool) -> void:
	if trip==null and tram.is_empty(): return
	outside = beside
	if not tram.is_empty():
		_trail = _tram_way()
		_short = 1.
		aim = Vector2(-.50,.0)
		far = 29.
		yaw = motion.yaw if at==At.FOOT else _beside_seat()
		pitch = WALK.pitch
		panel.refresh()
		return
	if beside:
		yaw = PI*.5+.5 if trip.lifted() else (.62 if trip.ahead() else PI-.62)
		pitch = .10
		far = 26. if trip.lifted() else 44.
	else:
		yaw = motion.yaw
		pitch = WALK.pitch
		if at==At.WINDOW: yaw = -.52 if trip.ahead() else PI+.52
	panel.refresh()

# SITTING DOWN

func _rest(spot: Dictionary) -> void:
	at = At.REST
	low = false
	seat = Passenger.new(Transform3D(Basis(Vector3.UP,spot.yaw),(spot.bench as Transform3D).origin),spot.get("high",Passenger.CUSHION))
	_came_from = spot.at
	yaw = spot.yaw+.42 if place!=TRAM else _beside_seat()
	pitch = .10
	_mixed = []
	panel.refresh()

# Past her and out of the window of a tram, from over the aisle.
func _beside_seat() -> float:
	var on: Transform3D = (seat as Passenger).frame
	return atan2(signf(on.origin.x)*.96,-on.basis.z.z*.28)

func _get_up() -> void:
	if at!=At.REST: return
	at = At.FOOT
	var way := (seat as Passenger).facing()
	# In front of it, unless a table is there.
	var out := (seat as Passenger).frame.origin*Vector3(1.,0.,1.)+Basis(Vector3.UP,way).z*.52
	motion.stand(out if ground.standable(out) else _came_from,way)
	yaw = way
	pitch = WALK.pitch
	frame_y = motion.pos.y
	seat = Explorer.Sitting.new(campus.vehicle.interior.seat)
	panel.refresh()

# DRIVING

static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

func _take_wheel(id: String) -> void:
	at = At.DRIVE
	low = false
	errand = {}
	campus.cars.take(id)
	campus.cars.doors.erase(id)
	var car := campus.cars.driven
	seat = Motorpool.Driver.new(car.kind)
	_trail = car.yaw+PI
	aim = Vector2.ZERO
	_mixed = []
	_face_road(true)
	_follow_car(0.)

func _face_road(behind: bool) -> void:
	outside = behind
	seat.look = Vector2.ZERO
	aim = Vector2.ZERO
	she.show_head(behind)
	panel.refresh()

# Out by her own door, or by the other one when that is shut in.
func _leave_wheel() -> void:
	if at!=At.DRIVE: return
	var car := campus.cars.driven
	campus.cars.leave()
	she.show_head(true)
	outside = false
	var into := campus._frame.affine_inverse()
	ground.movers = campus.movers(car.at)
	var spots: Array[Vector3] = []
	for other: bool in [false,true]: spots.append(into*Motorpool.door(car,other))
	for end: float in [-1.,1.]: spots.append(into*car.middle(end*(car.spec.box.y+.6)))
	var out := Vector3.INF
	for p in spots:
		if out==Vector3.INF and ground.standable(p): out = p
	if out==Vector3.INF:
		campus.cars.take(car.id)
		outside = true
		panel.hint("There is no room to get out here")
		return
	campus.cars.doors[car.id] = 1.3
	at = At.FOOT
	seat = Explorer.Sitting.new(campus.vehicle.interior.seat)
	motion.move_to(ground)
	var way := out-into*car.at
	motion.stand(out,atan2(way.x,way.z))
	yaw = car.yaw+PI-campus._frame.basis.get_euler().y
	pitch = WALK.pitch
	dist = WALK.dist
	frame_y = motion.pos.y
	_mixed = []
	panel.refresh()

# To the nearest of the road, the way it was pointing.
func _back_on_road() -> void:
	if at!=At.DRIVE: return
	var car := campus.cars.driven
	var roads := Roads.held()
	var s := roads.nearest(_flat(car.at))
	var stand := roads.pose(s,1.8)
	if absf(angle_difference(car.yaw,stand.basis.get_euler().y))>PI*.5: stand = roads.pose(s,-1.8).rotated_local(Vector3.UP,PI)
	car.at = stand.origin
	car.yaw = stand.basis.get_euler().y
	car.settle(campus.ground_at)
	car.steer = 0.
	_trail = car.yaw+PI
	_follow_car(0.)

# What the keys ask of the car.
func _pedals() -> void:
	var car := campus.cars.driven
	var controls: ControlBindings = main.controls
	var keys: Dictionary = main.keys
	var free := at_will() and errand.is_empty() and fading==0.
	car.ahead = float(controls.held("foot_forward",keys))-float(controls.held("foot_back",keys)) if free else 0.
	car.left = float(controls.held("foot_left",keys))-float(controls.held("foot_right",keys)) if free else 0.
	car.hand = (controls.held("foot_crouch",keys) or controls.held("foot_jump",keys)) and free

# Keep the place she is in, and her in her seat, where the car has got to.
func _follow_car(dt: float) -> void:
	var car := campus.cars.driven
	_round_about(car.at)
	_stand_in(car.at)
	var pose := campus._frame.affine_inverse()*car.pose()
	(seat as Motorpool.Driver).ride(pose,car.steer*car.spec.ratio,car.brake,dt)
	motion.pos = pose.origin
	campus.skies.hood = pose
	campus.skies.hood_size = car.spec.box*Vector3(1.,1.,1.)
	campus.skies.hood_size = Vector3(car.spec.box.x,car.spec.box.z,car.spec.box.y)

# Have what lies ahead of a point begun in good time: the stop it is nearest to, the way to it, and the next.
func _round_about(home: Vector3) -> void:
	var best := ""
	var least := INF
	for id: String in Crescent.STOPS:
		var gap := _flat(home).distance_to(_flat(Crescent.stand(id).origin))
		if gap<least:
			least = gap
			best = id
	if best!=_about:
		_about = best
		_build_around(best)
var _about := ""
# How much of its way behind the car the view has.
var _short := 1.

# The place whose ground a point is on, or open country about it.
func _stand_in(home: Vector3) -> void:
	var id := campus.area_at(home)
	if id=="" or id!=PLACE and not (campus._yards()[id][1] as Rect2).grow(-70.).has_point(_flat(campus._yards()[id][0]*home)): id = ROAD
	if id==place and (id!=ROAD or (ground as Wayside).middle.distance_to(home*Vector3(1.,0.,1.))<600.): return
	if id!=ROAD: _go_to(id)
	else: _lay_road(home)

# Counts frames between looks at what is near.
var _walked := 0
# On foot from the open country into a place, or out of one. The ground is the same on both sides.
func _walk_on() -> void:
	if at!=At.FOOT or place!=ROAD and not Crescent.STOPS.has(place): return
	if place!=ROAD:
		if (Crescent.STOPS[place].own as Rect2).grow(-66.).has_point(_flat(motion.pos)): return
		return _cross(ROAD)
	_walked = (_walked+1)%8
	if _walked==0:
		var home := campus._frame*motion.pos
		_round_about(home)
		var id := campus.area_at(home)
		if id=="":
			# Never far from the middle of what she walks in, where a float is fine enough for a boot.
			if motion.pos.length()>600.: _cross(ROAD)
			return
		var there: Vector3 = campus._yards()[id][0]*home
		if not (campus._yards()[id][1] as Rect2).grow(-72.).has_point(_flat(there)) or not grounds[id].standable(there): return
		_cross(id)

func _cross(id: String) -> void:
	var was := campus._frame
	if id==ROAD: _lay_road(was*motion.pos)
	else: _go_to(id)
	var by := campus._frame.affine_inverse()*was
	motion.recast(by,ground)
	yaw = wrapf(yaw+by.basis.get_euler().y,-PI,PI)
	frame_y += by.origin.y
	_mixed = []

func _lay_road(home: Vector3) -> void:
	place = ROAD
	grounds[ROAD] = Wayside.new(campus,home)
	ground = grounds[ROAD]
	campus.lay((ground as Wayside).frame(),ROAD)

# From behind the car, swinging after it, or through her own eyes.
func _road_camera(cam: Camera3D, dt: float) -> void:
	var car := campus.cars.driven
	cam.near = .05
	if not outside:
		cam.transform = she.eyes()
		cam.fov = 72.
		she.visible = true
		return
	var into := campus._frame.affine_inverse()
	var v := car.pace()
	# It looks where the car goes more than where it points, so that a slide is seen as one.
	var goal := car.yaw+PI
	if car.velocity.length()>3. and v>0.: goal = lerp_angle(goal,atan2(car.velocity.x,car.velocity.z),.45)
	_trail = lerp_angle(_trail,goal,1.-exp(-dt*(1.6+.16*absf(v))))
	if _idle>1.2 and absf(v)>1.5: aim = aim.lerp(Vector2.ZERO,1.-exp(-dt*2.2))
	_idle += dt
	var large: float = car.spec.box.y/1.86
	var way := Basis(Vector3.UP,_trail+aim.x+into.basis.get_euler().y)*Basis(Vector3.RIGHT,.17+aim.y)
	var c := into*car.at+Vector3.UP*(1.25*lerpf(1.,large,.75))
	var eye := c-way.z*(5.4*lerpf(1.,large,.8)*dist/WALK.dist+.028*absf(v))
	var up := campus._frame.origin.y
	var floor_ := campus.ground_at(campus._frame*eye)-up+.45
	var under := Roads.held().headroom(campus._frame*eye)-up
	# Where the beam lies too low to look from under it, the view is cut short instead.
	if under>floor_+.5: eye.y = minf(eye.y,under)
	var cut := minf(ground.sight(c,eye),Roads.held().sight(campus._frame*c,campus._frame*eye))
	# It begins to come in a little before it has to, or it would leap in under a low beam.
	var soon := minf(cut,Roads.held().sight(campus._frame*c,campus._frame*eye+Vector3.UP*.9))
	_short = cut if dt<=0. else minf(cut,move_toward(_short,soon,dt*3.))
	eye = c.lerp(eye,maxf(_short,.12))
	eye.y = maxf(eye.y,campus.ground_at(campus._frame*eye)-up+.45)
	cam.position = eye
	cam.look_at(c)
	cam.fov = 50.+minf(absf(v),34.)*.42
	she.visible = true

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
		var held_still: bool = active and (main.state.paused or main.hud.settings_open)
		if active: _veil(dt)
		# The black may have been the way to the Moon.
		if campus==null: return
		advance(0. if held_still else dt)
		_draw_camera(dt)
		_light(dt)
		campus.sun.shadow_enabled = main.render_quality!="low"
		# Without it nothing here stands on the floor, and it costs a third of a millisecond.
		# The train's models carry theirs, and nothing else is near enough to show any.
		campus.env.ssao_enabled = main.lighting_effects.ao if main.lighting_quality=="custom" else main.render_quality!="low" and place!="train"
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
	campus.eye = main.pipe.model_cam.position if at==At.SCREEN else Vector3.ZERO
	if active: clock += dt
	campus.skies.clock = clock
	var view: Transform3D = main.pipe.model_cam.transform
	campus.skies.advance(dt,view.origin if outside and at!=At.DRIVE else motion.pos+Vector3.UP*.9,view.origin,-view.basis.z)
	she.wind = campus.skies.wind*.5
	_ride(dt)
	campus.hoist(trip,dt)
	_ride_tram()
	if at==At.DRIVE: _pedals()
	campus.attend()
	_tell_screens(dt)
	_remainder += minf(dt,.12)
	while _remainder>=TICK:
		_remainder -= TICK
		if at==At.DRIVE: campus.cars.tick(TICK)
		if at in SEATED: seat.advance(TICK)
		else: _tick()
	if at==At.DRIVE: _follow_car(dt)
	else:
		if tram.is_empty(): campus.skies.hood_size = Vector3.ZERO
		_walk_on()
		campus._near_her = motion.pos
		if tram.is_empty(): campus.cars.lend(campus._frame*motion.pos)
		if tram.is_empty(): ground.movers = campus.movers(campus._frame*motion.pos)
	var eye_: Vector3 = campus._frame*main.pipe.model_cam.position
	campus.trams.attend(dt,clock,eye_)
	if ground is Wayside: campus.shelter(campus._frame*motion.pos)
	campus.ebb(eye_)
	for town in campus.towns:
		town.advance(dt,campus.skies.wind.length())
		town.tend(eye_,dt)
	campus.cars.attend(dt,campus._frame*main.pipe.model_cam.position)
	var meets := at not in [At.SEAT,At.DRIVE] and tram.is_empty() and trip==null
	for crowd in campus.crowds: crowd.attend(dt,campus._frame*main.pipe.model_cam.transform,campus._frame*motion.pos if meets else Vector3.INF)
	if ground.attend(motion.pos if at!=At.SEAT else Vector3.INF,dt):
		campus.slide()
		_doors_of_train()
	if at in SEATED: she.sit(seat)
	else: she.sample(motion)
	if motion.carry!=null: helmet.transform = motion.carry.at
	# In the pressure suit she has a helmet of her own.
	helmet.visible = look.parts.outfit!="pressure" and place==PLACE

# What every screen of the campus goes by.
func _tell_screens(dt: float) -> void:
	campus.screens.now = {"hour": campus.skies.hours(), "trip": trip, "next": _other() if not in_cab() and Crescent.STOPS.has(place) else campus.screens.now.next, "sky": campus.skies.report(), "outfit": look.parts.outfit}
	campus.screens.advance(dt,motion.pos)

func _tick() -> void:
	var wish := Vector3.ZERO
	var pace := 0.
	if not errand.is_empty():
		var go := toward(errand,motion,TICK)
		wish = go.wish
		pace = go.pace
		if go.done and (go.late or motion.jump<0.):
			if go.late:
				stranded = true
				motion.stand(errand.at,errand.yaw)
			_get_to(errand.id)
			return
	elif at in [At.FOOT,At.SWING] and at_will() and not outside:
		wish = steer(main,yaw)
		pace = Explorer.Motion.BRISK if not main.controls.held("foot_run",main.keys) else Explorer.Motion.RUN if in_car() or ground.indoors(motion.pos)>.5 else Explorer.Motion.DASH
	motion.advance(TICK,wish,pace,low,leap() and at==At.FOOT and errand.is_empty() and motion.carry==null,false)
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
		At.REST: return {"center": (seat as Passenger).frame.origin*Vector3(1.,0.,1.)+Vector3.UP*ground.height(seat.frame.origin.x,seat.frame.origin.z), "yaw": yaw, "pitch": pitch, "dist": dist, "side": .12, "up": .98, "fov": WALK.fov}
	return {"center": body, "yaw": yaw, "pitch": pitch, "dist": dist, "side": WALK.side, "up": WALK.up, "fov": WALK.fov}

func _aspect() -> float:
	var size: Vector2i = main.pipe.model_vp.size
	return float(size.x)/maxf(size.y,1.)

func _draw_camera(dt: float) -> void:
	var cam: Camera3D = main.pipe.model_cam
	if at==At.SEAT:
		_cabin_camera(cam)
		return
	if at==At.DRIVE:
		_road_camera(cam,dt)
		return
	if outside and not tram.is_empty():
		_tram_camera(cam,dt)
		return
	if outside or at in [At.WINDOW,At.SCREEN]:
		_long_camera(cam)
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
	if at in [At.FOOT,At.SWING,At.REST]:
		# Measured from her own chest, which is never inside a wall.
		var chest: Vector3 = body_at()+Vector3.UP*WALK.up if at!=At.REST else view.center+Vector3.UP*1.05
		eye = chest.lerp(eye,maxf(ground.sight(chest,eye),.05))
		if in_car(): eye = _in_car(chest,eye)
		var floor_y := ground.height(eye.x,eye.z)+.14
		eye.y = maxf(eye.y,floor_y)
	cam.position = eye
	if motion.carry!=null: motion.carry.gaze = eye
	cam.look_at(target)
	cam.fov = view.fov
	cam.near = .05
	she.visible = at==At.REST or eye.distance_to(body_at()+Vector3.UP*WALK.up)>.42

# Keep the camera out of the car's walls, its door recesses and its windows, or the cabin's.
func _in_car(from_: Vector3, eye: Vector3) -> Vector3:
	var room_ := AABB(Gondola.CAB+Vector3(-Gondola.LONG+.15,.1,-Gondola.WIDE+.15),Vector3(2.*Gondola.LONG-.3,Gondola.HIGH-.2,2.*Gondola.WIDE-.3)) if in_cab() else AABB(Crescent.DOCK+Vector3(-1.42,.1,-Carriage.LONG+.4),Vector3(2.84,2.18,2.*Carriage.LONG-.8))
	if room_.has_point(eye) or not room_.has_point(from_): return eye
	var hit: Variant = room_.intersects_segment(eye,from_)
	return eye if hit==null else hit

# From beside the train, across the aisle from her window seat, or from a pad's camera.
func _long_camera(cam: Camera3D) -> void:
	var up := Vector3.UP
	she.visible = true
	cam.near = .05
	if at==At.SCREEN:
		# From across the pad's own ground, on the side the sun lights.
		var id: String = Crescent.PADS.keys()[sighted]
		var stand: Transform3D = Crescent.frame(LAUNCH).affine_inverse()*Crescent.frame(id)
		var tall: float = {"pad-a": 125., "pad-b": 84., "pad-c": 146.}[id]
		var from_ := Basis(Vector3.UP,.62+.12*sin(clock*.05)+aim.x)*Vector3(campus.sun_way.x,0.,campus.sun_way.z).normalized()
		cam.position = stand.origin+from_*tall*2.5+Vector3.UP*(9.+aim.y*200.)
		cam.look_at(stand.origin+Vector3.UP*tall*.50)
		cam.fov = 32.
		she.visible = false
	elif outside:
		var way := Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
		var c: Vector3 = (Gondola.CAB if place==CABLE else Crescent.DOCK)+Vector3(0.,1.4,0.)
		# The horizon stays level while the train leans.
		up = campus.island.transform.basis.y
		cam.position = c-way.z*far
		cam.position += up*maxf(0.,campus.land_under(cam.position)+1.2-cam.position.dot(up))
		cam.look_at(c,up)
		cam.fov = 46.
	else:
		var hips: Vector3 = seat.frame*Vector3(0.,.98,.10)
		var way := Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
		cam.position = _in_car(hips,hips-way.z*2.35)
		cam.look_at(hips+Vector3(-.10,.02,0.))
		cam.fov = 50.

# From behind the tram she rides and above it. It comes round after the tram does, or a bend would sweep it through the houses.
func _tram_camera(cam: Camera3D, dt: float) -> void:
	var into := campus._frame.affine_inverse()
	var turn := into.basis.get_euler().y
	_trail = lerp_angle(_trail,_tram_way(),1.-exp(-dt*.9))
	var way := Basis(Vector3.UP,_trail+aim.x+turn)*Basis(Vector3.RIGHT,.27+aim.y)
	var home: Vector3 = tram.line.tram(tram.k,clock)*Vector3(0.,2.2,0.)
	var c := into*home
	var eye := c-way.z*far
	var cut := minf(Towns.held().sight(home,campus._frame*eye),Roads.held().sight(home,campus._frame*eye))
	_short = cut if dt<=0. else minf(cut,move_toward(_short,cut,dt*.6))
	eye = c.lerp(eye,maxf(_short,.25))
	eye.y = maxf(eye.y,campus.ground_at(campus._frame*eye)-campus._frame.origin.y+1.)
	cam.near = .05
	cam.position = eye
	cam.look_at(c)
	cam.fov = 52.
	she.visible = true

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
	var way := campus.sun_way
	shade.visible = false
	if at==At.SEAT:
		key = Vector3(1.0,.95,.90)
		fill = Vector3(.78,.80,.92)
		way = (Vector3(-.35,.55,-.75)).normalized()
	else:
		var chest: Vector3 = motion.pos+Vector3.UP*1.2 if at not in [At.WINDOW,At.REST,At.DRIVE] else seat.frame*Vector3(0.,1.1,0.)
		var want := (1. if ground.sight(chest,chest+way*40.)>=1. else 0.)*campus.skies.direct()
		_lit = want if _mixed.is_empty() else lerpf(_lit,want,1.-exp(-dt*7.))
		var inside := ground.indoors(motion.pos)
		shade.follow(motion,ground,maxf(inside,.55)*(1.-.75*_lit) if at not in [At.WINDOW,At.REST,At.DRIVE] else 0.)
		var sky := campus.skies
		var lamp := Vector3(.95,.72,.46)*sky.lamplight
		key = (SHADE[0]*sky.fill+lamp).lerp(ROOM[0],inside).lerp(DAY[0]*sky.key,_lit)
		fill = (SHADE[1]*sky.fill+lamp*.45).lerp(ROOM[1],inside).lerp(DAY[1]*sky.fill.lerp(Vector3.ONE,.3),_lit)
		way = way.slerp(Vector3(-.15,.80,-.58).normalized(),inside*(1.-_lit))
	she.sun = way
	var warm := .25*_lit
	if _mixed.is_empty() or key.distance_to(_mixed[0])+fill.distance_to(_mixed[1])+absf(warm-_mixed[2])>.006:
		_mixed = [key,fill,warm]
		she.light(key,fill,warm,1.,true)
