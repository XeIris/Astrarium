class_name SurfaceTraverse
extends RefCounted

# Getting about at a pin: which of the rovers and rotorcraft could work on this world, the one put down, and its
# controls. On the ground the keys drive it; in the air the mouse points and W flies there. It runs the vehicle's
# own physics (Rover, Rotorcraft) on the site's drawn ground and in its air, on the stage's clock, and writes
# nothing back. Made when a vehicle is first chosen at a visit and freed with it. docs/traverse.md.

## The vehicles a pin can offer, in the panel's order. The helicopter key takes the first rotorcraft on offer, so a
## world's own comes before the quadcopter.
const ORDER := ["lrv", "perseverance", "ingenuity", "dragonfly", "quadcopter"]
const ABOUT := {"lrv": "Apollo 15–17's rover", "perseverance": "Mars 2020's rover",
	"ingenuity": "Mars 2020's helicopter", "dragonfly": "Titan's rotorcraft-lander", "quadcopter": "a 1.4 kg camera drone"}
## Speed on the level, m/s, where it is on record: the LRV's 13 km/h as Apollo 15 drove it (rovercheck holds the
## model to it). A speed-held drive's is its own stated top.
const LEVEL_SPEED := {"lrv": 13.0 / 3.6}
## Key names as a keycap shows them.
const CAPS := {"Comma": ",", "Period": ".", "Slash": "/", "Semicolon": ";", "Apostrophe": "'", "BracketLeft": "[",
	"BracketRight": "]", "Minus": "-", "Equal": "=", "QuoteLeft": "`", "BackSlash": "\\"}
## A rotorcraft is offered where its rotors at full control lift this much of its weight: to hover, and climb.
const LIFT_MARGIN := 1.1
## Where each rotorcraft was built to fly: Jezero's air as NASA measured it during Ingenuity's flights, Titan's
## surface, and the standard atmosphere at sea level (rotorcheck flies each there). Its motors were sized for
## hovering there.
const HOME_AIR := {"ingenuity": {"where": "Jezero's air", "g": 3.71, "rho": 0.0165, "sound": 240.0},
	"dragonfly": {"where": "Titan's air", "g": 1.352, "rho": 5.4, "sound": 194.0},
	"quadcopter": {"where": "sea-level air", "g": 9.80665, "rho": 1.225, "sound": 340.3}}
## ...and it is offered where hovering takes no more than this many times that power: the motors' headroom over
## hover (an estimate). Past it a fixed-speed rotor's profile drag alone in thick air is more than they could give.
const POWER_HEADROOM := 2.0
## Vehicle seconds per second on screen while at the controls.
const WARPS := [1, 2, 4]
## The most of the stage's clock one frame steps a vehicle by, s: past it the vehicle's own steps would stall
## the frame, so the rest is let go (as flight lets a rover's go).
const FRAME_MAX := 1.0
## The keys a vehicle takes before the stage's own bindings.
const KEYS := ["rover", "helicopter", "flight_camera", "warp_down", "warp_up", "mouse_aim"]
const MODES := {"rover": ["chase", "orbit", "eye"], "flyer": ["aim", "chase", "orbit"]}
## The aim's pitch, rad, inside which a level aim holds the height rather than climbing.
const LEVEL := 0.07
## Point and fly turns toward the aim at 2.5 × the craft's top yaw rate for each radian off it, but at no more than
## this, 1/s: a craft quick to yaw would otherwise be asked to stop a turn faster than its rotors can.
const HEADING := 1.5
## Mouse aim and drag look, rad per pixel at a 60° field of view.
const AIM_RATE := 0.0022
const DRAG_RATE := 0.005
## A chase camera comes back behind its vehicle this long after the mouse lets it go, s, at this rate, 1/s.
const RECENTRE_AFTER := 1.5
const RECENTRE := 1.6
## How fast a chase camera swings round after a turning vehicle, 1/s: exact position, a decaying angle.
const SWING := 4.0
## The camera stays this far over the drawn ground, m.
const CLEAR := 0.6
## The eyes in the body frame (x left, z ahead), y their height over the ground. Perseverance's mast head stands
## 2.2 m up, its cameras just under it (as in flight); the LRV's driver sat on the left, eyes about 1.7 m up (an estimate).
const EYE := {"Perseverance": Vector3(-0.45, 2.08, 0.95), "LRV": Vector3(0.4, 1.71, -0.1)}
## ...and how far down they look, rad: Mastcam a little toward the ground ahead, the driver at the horizon.
const EYE_PITCH := {"Perseverance": -0.25, "LRV": -0.1}

var stage
var site: SurfaceSite
var env := {}
var key := ""
var kind := ""
var rover: Rover = null
var heli: Rotorcraft = null
## The drawn ground: height(e, n), liquid(e, n) and `sea` (PinGround).
var ground
## At the controls, or parked where it was left.
var driving := false
var warp_i := 0
var mode := "chase"
## The mouse points a rotorcraft; false while the cursor is shown to reach the panel.
var aiming := true
## The camera in the site's frame (x west, y up, z north): the eye and the way it looks.
var eye := DVec3.new()
var look := Vector3.FORWARD
var cam_yaw := 0.0
var cam_pitch := -0.32
var dist := 2.6
var user_yaw := 0.0
var user_pitch := 0.0
var aim_yaw := 0.0
var aim_pitch := 0.0
var water_ahead := false
var _idle := 99.0
var _now := -1.0
var _years := 0.0
var _model = null
var _tracks: RoverTracks = null
var _dust: RoverDust = null
var _mouse_held := false

func _init(main, at: SurfaceSite, environment: Dictionary) -> void:
	SurfaceStats.count("traverse_init")
	stage = main
	site = at
	env = environment
	ground = PinGround.new(Rover.SiteGround.new(site.relief.grids, site.patch_y, site.relief.radius_m, site.has_sea),
		site.has_sea and not site.frozen_sea)
	_years = stage.state.sim_years

## The vehicles this pin offers: [{key, name, about, kind, ok, why, note}], every one listed, with why not.
static func offers(at: SurfaceSite, environment: Dictionary) -> Array:
	var out := []
	var g := at.relief.g
	var world := at.body.name
	var at_sea: bool = str(at.pin.ground.kind) in ["sea", "sea ice"] and not at.frozen_sea
	var air := air_at(at, environment)
	for k in ORDER:
		var row := {"key": k, "about": ABOUT[k], "ok": true, "why": "", "note": ""}
		if Rover.VEHICLES.has(k):
			var spec: Dictionary = Rover.VEHICLES[k]
			row.name = spec.name
			row.kind = "rover"
			# The springs were sized for the vehicle's own world: this is where they stand here, m.
			var sag := float(spec.deflection) * g / float(spec.design_g)
			if at_sea:
				row.ok = false
				row.why = "The pin is at sea: there is no ground under it to drive on."
			elif sag > float(spec.travel):
				row.ok = false
				row.why = "%s's springs were sized for %s m/s²: in this world's %s they would sink %s cm, past their %s cm of travel." % [
					spec.name, U.prec(float(spec.design_g), 3), U.prec(g, 3), U.fixed(sag * 100.0, 0), U.fixed(float(spec.travel) * 100.0, 0)]
			var top := top_speed(k, spec)
			var speed := "%s km/h" % U.fixed(top * 3.6, 0) if top > 1.0 else "%s m/h" % U.fixed(top * 3600.0, 0)
			var soil := Rover.soil_for(world, spec)
			row.note = "%s · %s" % [speed, soil_name(soil, world)]
		else:
			var spec: Dictionary = Rotorcraft.VEHICLES[k]
			row.name = spec.name
			row.kind = "flyer"
			if air.is_empty():
				row.ok = false
				row.why = "No air here for rotors to push on."
				row.note = "no air"
			else:
				var lift := lift_fraction(spec, g, float(air.rho), float(air.sound))
				var idle := idle_fraction(spec, g, float(air.rho), float(air.sound))
				var hover := hover_watts(spec, g, float(air.rho), float(air.sound))
				var home: Dictionary = HOME_AIR[k]
				var at_home := hover_watts(spec, float(home.g), float(home.rho), float(home.sound))
				if lift < LIFT_MARGIN:
					row.ok = false
					row.why = "%s's rotors at full %s lift %s%% of its weight in %s kg/m³ of air at %s m/s²." % [
						spec.name, "collective" if str(spec.control) == "collective" else "speed", U.prec(lift * 100.0, 2), U.prec(float(air.rho), 3), U.prec(g, 3)]
				elif idle >= 1.0:
					row.ok = false
					row.why = "%s's rotors at idle would lift %s%% of its weight in %s kg/m³ of air: it could not come down." % [
						spec.name, U.prec(idle * 100.0, 3), U.prec(float(air.rho), 3)]
				elif hover > POWER_HEADROOM * at_home:
					row.ok = false
					row.why = "%s's motors were sized for %s: hovering in %s kg/m³ takes %s, %s× the %s W it hovers on there." % [
						spec.name, home.where, U.prec(float(air.rho), 3), _watts(hover), U.fixed(hover / at_home, 0), U.fixed(at_home, 0)]
				var minutes := float(spec.battery_wh) * 60.0 / maxf(hover, 1e-6)
				row.note = "hovers on %s · %s on a charge" % [_watts(hover),
					("%s min" % U.fixed(minutes, 1 if minutes < 10.0 else 0)) if minutes < 120.0 else ("%s h" % U.fixed(minutes / 60.0, 1))]
		out.append(row)
	return out

static func _watts(w: float) -> String:
	return "%s kW" % U.prec(w / 1000.0, 2) if w >= 1000.0 else "%s W" % U.fixed(w, 0)

## A rover's speed on the level, m/s: on record, or its drive's stated top.
static func top_speed(k: String, spec: Dictionary) -> float:
	var d: Dictionary = spec.drive
	return float(LEVEL_SPEED.get(k, d.get("v_max", 0.0)))

static func soil_name(soil: Dictionary, world: String) -> String:
	var name := "lunar regolith" if soil == Rover.LUNAR_SOIL else ("dune sand" if soil == Rover.MARS_SAND else "dry sand")
	return name if Rover.SOILS.has(world) else "%s (none measured here)" % name

## The air at the site's ground, from what the panel reads there: {rho kg/m³, sound m/s}, or {} with none.
static func air_at(at: SurfaceSite, environment: Dictionary) -> Dictionary:
	var atm = environment.get("atm")
	if atm == null or at.pressure_here <= 0.0: return {}
	var t := maxf(at.temp_here, 1.0)
	var molar := float(atm.molar)
	return {"rho": at.pressure_here * 1.0e5 * molar / (Rocketry.R_GAS * t),
		"sound": sqrt(float(atm.gamma) * Rocketry.R_GAS * t / molar)}

## The rotors' thrust at full control over the weight, hovering in still air: the model's own saturation.
static func lift_fraction(spec: Dictionary, g: float, rho: float, sound: float) -> float:
	var probe := Rotorcraft.new(Rover.PlaneGround.new(), g, rho, sound, spec)
	var weight := float(spec.mass) * g
	# Asked for far more than it can make, every rotor stops at its limit: what it makes then is its most.
	probe.hover_power(weight * 50.0)
	var thrust := 0.0
	for r in probe.rotors: thrust += r.thrust
	return thrust / weight

## The rotors' thrust at their least over the weight: a fixed-pitch rotor idles rather than stops (Rotorcraft.IDLE),
## and where that alone holds the craft up it cannot descend.
static func idle_fraction(spec: Dictionary, g: float, rho: float, sound: float) -> float:
	var probe := Rotorcraft.new(Rover.PlaneGround.new(), g, rho, sound, spec)
	probe.hover_power(0.0)
	var thrust := 0.0
	for r in probe.rotors: thrust += r.thrust
	return thrust / (float(spec.mass) * g)

## Electrical power to hover, W: the rotors' shaft power through the motors, and the avionics.
static func hover_watts(spec: Dictionary, g: float, rho: float, sound: float) -> float:
	var probe := Rotorcraft.new(Rover.PlaneGround.new(), g, rho, sound, spec)
	return probe.hover_power(float(spec.mass) * g) / float(spec.efficiency) + float(spec.avionics)

## Put vehicle `k` down at the foot of the pin, facing `heading` (rad from north toward east), and take it.
func put_down(k: String, heading: float) -> void:
	_drop_views()
	key = k
	rover = null
	heli = null
	var g := site.relief.g
	if Rover.VEHICLES.has(k):
		kind = "rover"
		var spec: Dictionary = Rover.VEHICLES[k]
		rover = Rover.new(ground, g, spec, Rover.soil_for(site.body.name, spec))
		rover.place(0.0, 0.0, heading)
		_tracks = RoverTracks.new()
		_tracks.step(rover)
		# A bound method, not a lambda over the rover: that would hold the rover from itself.
		rover.on_step = _step_tracks
		_dust = RoverDust.new(g, 0.0 if env.get("atm") == null else 4.0, SurfaceSite.site_seed(site.body, site.pin, 0))
		dist = 2.6
		cam_pitch = -0.32
	else:
		kind = "flyer"
		var air := air_at(site, env)
		heli = Rotorcraft.new(ground, g, float(air.rho), float(air.sound), Rotorcraft.VEHICLES[k])
		heli.place(0.0, 0.0, heading)
		dist = 4.0
		cam_pitch = -0.25
	mode = (MODES[kind] as Array)[0]
	cam_yaw = heading
	aim_yaw = heading
	aim_pitch = 0.0
	user_yaw = 0.0
	user_pitch = 0.0
	take()

## At the controls: the clock comes down to the vehicle's.
func take() -> void:
	driving = true
	aiming = true
	_years = stage.state.sim_years
	if heli != null: heli.armed = true
	_set_clock()

## A rotorcraft in the air cannot be left or replaced: true, with the reason toasted.
func held_aloft() -> bool:
	if heli == null or heli.crashed or (heli.on_ground and heli.landed): return false
	stage.toast("Set %s down first (%s)" % [str(heli.spec.name), _key("descend")], 2600)
	return true

## Leave it where it is. A rotorcraft must be down first. False, with the reason toasted, if it cannot be left.
func leave() -> bool:
	if held_aloft(): return false
	driving = false
	if rover != null:
		rover.throttle = 0.0
		rover.steer = 0.0
	if heli != null: heli.armed = false
	_release_mouse()
	stage.showcase.restore_clock()
	return true

# The stage steps time_scale × Sim Speed: the vehicle's rate is the warp shown, whatever that slider says. At nought the
# stage stands still, and so does the vehicle.
func _set_clock() -> void:
	stage.state.time_scale = float(WARPS[warp_i]) / (Rocketry.YR_S * maxf(float(stage.state.speed), 1e-3))

func warp() -> int:
	return int(WARPS[warp_i])

## A key the vehicle takes; false lets it fall through to the stage.
func key_action(action: String) -> bool:
	match action:
		"rover", "helicopter":
			var mine := (action == "rover") == (kind == "rover")
			if not mine: return false
			if driving: leave()
			else: take()
			return true
		"flight_camera":
			if not driving: return false
			var modes: Array = MODES[kind]
			mode = modes[(modes.find(mode) + 1) % modes.size()]
			user_yaw = 0.0
			user_pitch = 0.0
			if mode == "aim":
				aim_yaw = cam_yaw
				aim_pitch = 0.0
			stage.toast("Camera: %s" % mode_label(), 1400)
			return true
		"warp_down", "warp_up":
			if not driving: return false
			warp_i = clampi(warp_i + (1 if action == "warp_up" else -1), 0, WARPS.size() - 1)
			_set_clock()
			stage.toast("Time ×%d" % warp(), 1200)
			return true
		"mouse_aim":
			if not driving or mode != "aim": return false
			aiming = not aiming
			return true
	return false

func mode_label() -> String:
	match mode:
		"chase": return "chase"
		"orbit": return "orbit"
		"aim": return "point and fly"
		"eye": return "Mastcam" if rover != null and str(rover.spec.name) == "Perseverance" else "driver's eye"
	return mode

## The mouse's own motion while it points a rotorcraft, px.
func aim(rel: Vector2) -> void:
	if driving and mode == "aim" and aiming: _turn_aim(rel)

func _turn_aim(rel: Vector2) -> void:
	var k: float = AIM_RATE * float(stage.observer.fov) / 60.0
	aim_yaw = wrapf(aim_yaw + rel.x * k, -PI, PI)
	aim_pitch = clampf(aim_pitch + rel.y * k * (1.0 if MousePrefs.invert_y else -1.0), -1.25, 1.25)

## A drag across the view, px: look round the vehicle, which a chase camera comes back from.
func drag(dx: float, dy: float) -> void:
	var k: float = DRAG_RATE * float(stage.observer.fov) / 60.0
	if mode == "aim":
		# With the cursor given back, a drag still points it.
		_turn_aim(Vector2(dx, dy) * DRAG_RATE / AIM_RATE)
		return
	user_yaw = wrapf(user_yaw + dx * k, -PI, PI)
	user_pitch = clampf(user_pitch - dy * k, -1.0, 1.2)
	_idle = 0.0

func wheel(dy: float) -> void:
	dist = clampf(dist * exp(dy * 0.0012), 1.2, 14.0)

## The stage's clock has reached `years`: step the vehicle by what it took, then read the keys for the next.
func step_to(years: float) -> void:
	SurfaceStats.count("traverse_step")
	var dt := clampf((years - _years) * Rocketry.YR_S, 0.0, FRAME_MAX)
	_years = years
	if driving: _read_keys()
	if rover != null:
		if driving: _guard_water()
		# Left, it settles onto its parking brake at no more than its own steps keep up with, then sleeps.
		rover.advance(dt if driving or rover.asleep() else minf(dt, 1.0 / 30.0))
		if rover.at_edge: stage.toast("The surveyed ground ends here", 1800)
		if _dust != null: _dust.step(rover, minf(dt, 0.25))
	elif heli != null:
		# Down and left, it stands on its legs with its rotors idle: nothing to step.
		if driving or not heli.on_ground:
			heli.run(dt)
		if heli.on_ground and not heli.crashed and ground.liquid(-heli.pos.x, heli.pos.z): heli.crashed = true

func _step_tracks() -> void:
	if _tracks != null and rover != null: _tracks.step(rover)

func _held(action: String) -> float:
	return 1.0 if stage.controls.held(action, stage.keys) else 0.0

func _read_keys() -> void:
	var fwd := _held("drive_forward") - _held("drive_back")
	var side := _held("steer_right") - _held("steer_left")
	if rover != null:
		rover.throttle = fwd
		rover.steer = -side
		return
	var climb := _held("climb") - _held("descend")
	if mode != "aim":
		# By the keys alone, as in flight: W/S along the heading, A/D yaw, E/Q climb.
		heli.cmd_fwd = fwd
		heli.cmd_side = 0.0
		heli.cmd_yaw = side
		heli.cmd_climb = climb
	else:
		# Point and fly: turn to the aim, and W flies along it, climbing or descending as it points.
		var err := wrapf(aim_yaw - heli.heading(), -PI, PI)
		heli.cmd_yaw = clampf(err * minf(2.5, HEADING / float(heli.spec.yaw_max)), -1.0, 1.0)
		var pitch := aim_pitch if absf(aim_pitch) > LEVEL else 0.0
		var along := fwd * cos(pitch)
		heli.cmd_fwd = along * cos(err)
		# cmd_side's full scale is half the craft's top speed.
		heli.cmd_side = clampf(along * sin(err) * 2.0 + side, -1.0, 1.0)
		var rise := fwd * sin(pitch) * float(heli.spec.v_max)
		heli.cmd_climb = clampf(rise / (float(heli.spec.climb_max) if rise > 0.0 else heli.descent_max()) + climb, -1.0, 1.0)
	# Off the ground first: W on the pad lifts it clear before it goes anywhere.
	if fwd > 0.0 and heli.cmd_climb <= 0.0 and (heli.landed or heli.height_above_ground() < 1.5):
		heli.cmd_climb = 0.6
		heli.cmd_fwd = 0.0
		heli.cmd_side = 0.0

# A rover stops at the water's edge: the hazard cameras would see it, and the physics has no hull to float it.
func _guard_water() -> void:
	water_ahead = false
	if not ground.sea: return
	# Along the way it is going; from rest, the way it is asked to go.
	var dir := signf(rover.speed()) if absf(rover.speed()) > 0.05 else signf(rover.throttle)
	if dir == 0.0: return
	var reach := absf(float(rover.spec.axles[0])) + float(rover.spec.wheel_r) + 0.5 + absf(rover.speed()) * 1.5
	var f := DQuat.rotate(DVec3.new(0.0, 0.0, dir * reach), rover.q).add_in(rover.pos)
	if not ground.liquid(-f.x, f.z): return
	water_ahead = true
	# Braking against the motion, then held on the parking brake.
	rover.throttle = -signf(rover.speed()) if absf(rover.speed()) > 0.05 else 0.0
	stage.toast("Water ahead", 1200)

## Where the vehicle is: its centre of mass, site frame.
func at() -> DVec3:
	return rover.pos if rover != null else heli.pos

func heading() -> float:
	return rover.heading() if rover != null else heli.heading()

func length() -> float:
	if rover != null: return float(rover.spec.size[2])
	return maxf(2.0 * float(heli.spec.radius), float((heli.spec.size as Vector3).x))

static func dir_of(yaw: float, pitch: float) -> Vector3:
	return Vector3(-sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))

## Frame the vehicle at the stage's render time `now`, s: `eye` and `look`, in the site's frame.
func frame_camera(now: float) -> void:
	var dt := clampf(now - _now, 0.0, 0.25) if _now >= 0.0 else 0.0
	_now = now
	var L := length()
	var target := at().clone()
	if rover != null: target.y += 0.3
	var hd := heading()
	_idle += dt
	if mode == "eye" and rover != null:
		var basis := Basis(rover.q.to_quaternion())
		var seat: Vector3 = EYE.get(str(rover.spec.name), Vector3(0.0, 1.7, 0.0))
		seat.y -= float(rover.spec.com_height)
		eye.copy_from(rover.pos).add_in(DVec3.from_v3(basis * seat))
		look = dir_of(hd + user_yaw, float(EYE_PITCH.get(str(rover.spec.name), -0.2)) + user_pitch)
		return
	if mode == "aim":
		cam_yaw = aim_yaw
		look = dir_of(aim_yaw, aim_pitch)
		eye.copy_from(target).add_in(DVec3.from_v3(-look * dist * L + Vector3.UP * (0.22 * dist * L)))
		_clear_ground(target, false)
		return
	if mode == "chase":
		cam_yaw += wrapf(hd - cam_yaw, -PI, PI) * (1.0 - exp(-dt * SWING))
		if _idle > RECENTRE_AFTER and not _mouse_held:
			var k := exp(-dt * RECENTRE)
			user_yaw *= k
			user_pitch *= k
	var pitch := clampf(cam_pitch + user_pitch, -1.3, 0.5)
	var d := dir_of(cam_yaw + user_yaw, pitch)
	eye.copy_from(target).add_in(DVec3.from_v3(-d * dist * L))
	look = d
	_clear_ground(target, true)

# Keep the eye over the drawn ground; a camera that had to rise looks back down at the vehicle.
func _clear_ground(target: DVec3, re_aim: bool) -> void:
	var gy: float = ground.height(-eye.x, eye.z)
	if is_nan(gy) or eye.y >= gy + CLEAR: return
	eye.y = gy + CLEAR
	if re_aim: look = target.sub(eye).to_v3().normalized()

## The observer's azimuth (from north toward west) and elevation for the camera's look.
func look_angles() -> Vector2:
	return Vector2(atan2(look.x, look.z), asin(clampf(look.y, -1.0, 1.0)))

## The cursor is captured while a rotorcraft is pointed, and given back to anything that needs it.
func sync_mouse() -> void:
	var want: bool = driving and mode == "aim" and aiming and not stage.hud.settings_open and not stage.saves_open() \
		and DisplayServer.window_is_focused()
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if want != captured: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if want else Input.MOUSE_MODE_VISIBLE

func _release_mouse() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func set_mouse_held(on: bool) -> void:
	_mouse_held = on
	if on: _idle = 0.0

## Draw it in the site: its model, and a rover's tracks and dust. `sun` in the site's frame.
func draw(sun: Vector3, fog: float) -> void:
	if rover != null:
		if _model == null:
			_model = RoverModel.build(rover.spec)
			site.group.add_child(_model.group)
		_model.group.transform = RoverModel.site_transform(rover)
		_model.update(rover, null)
		_tracks.draw(site.group, sun, fog)
		var tint: Vector3 = site._mat.get_shader_parameter("uSoil") if site._mat != null else Vector3(0.5, 0.4, 0.3)
		_dust.draw(site.group, Color(tint.x, tint.y, tint.z).linear_to_srgb())
	elif heli != null:
		if _model == null:
			_model = RotorcraftModel.build(heli.spec)
			site.group.add_child(_model.group)
		_model.update(heli)

## Where the craft is going, as a direction in the site's frame, or ZERO when it is not moving.
func going() -> Vector3:
	var v := (rover.vel if rover != null else heli.vel).to_v3()
	return v.normalized() if v.length() > 0.3 else Vector3.ZERO

## The line the console reads.
func readout() -> String:
	var away := Vector2(at().x, at().z).length()
	var far := "%s m from the pin" % U.fixed(away, 0) if away < 2000.0 else "%s km from the pin" % U.fixed(away / 1000.0, 2)
	var head := "heading %03d°" % (int(roundf(fposmod(rad_to_deg(heading()), 360.0))) % 360)
	var line := ""
	if rover != null:
		var slip := 0.0
		var sink := 0.0
		for wh: Rover.Wheel in rover.wheels:
			slip = maxf(slip, absf(wh.slip))
			sink = maxf(sink, wh.sinkage)
		var v := absf(rover.speed())
		var speed := "%s km/h" % U.fixed(v * 3.6, 1) if top_speed(key, rover.spec) > 1.0 else "%s m/h" % U.fixed(v * 3600.0, 0)
		# Slip is measured against a crawl at rest, where it means nothing.
		var slipping := "slip %s%%" % U.fixed(slip * 100.0, 0) if v > 0.02 * top_speed(key, rover.spec) else "slip —"
		line = "%s · %s · %s · ruts %s cm · %s" % [speed, head, slipping, U.fixed(sink * 100.0, 1), far]
		if water_ahead: line += " · water ahead"
		elif rover.parked and absf(rover.throttle) < 0.05: line += " · parking brake"
	else:
		var up := maxf(heli.height_above_ground(), 0.0)
		line = "%s m up · %s m/s · %s · %s W · battery %s%% · %s" % [U.fixed(up, 1), U.fixed(heli.vel.length(), 1), head,
			U.fixed(heli.power_w, 0), U.fixed(100.0 * heli.energy_wh / float(heli.spec.battery_wh), 0), far]
		if heli.crashed: line += " · crashed"
		elif heli.energy_wh <= 0.0: line += " · battery flat"
		elif heli.on_ground and heli.landed: line += " · on the ground"
	return line

## The labelled keys for what is being driven: [[keys], what they do].
func legend() -> Array:
	var out := []
	if rover != null:
		out.append([[_key("drive_forward")], "drive"])
		out.append([[_key("drive_back")], "brake · reverse"])
		out.append([[_key("steer_left"), _key("steer_right")], "steer"])
		out.append([["drag"], "look"])
	elif mode == "aim":
		out.append([["mouse"], "point"])
		out.append([[_key("drive_forward")], "fly there"])
		out.append([[_key("drive_back")], "back"])
		out.append([[_key("steer_left"), _key("steer_right")], "sideways"])
		out.append([[_key("climb"), _key("descend")], "climb · descend"])
		out.append([[_key("mouse_aim")], "cursor" if aiming else "point again"])
	else:
		out.append([[_key("drive_forward"), _key("drive_back")], "forward · back"])
		out.append([[_key("steer_left"), _key("steer_right")], "turn"])
		out.append([[_key("climb"), _key("descend")], "climb · descend"])
		out.append([["drag"], "look"])
	out.append([["wheel"], "zoom"])
	out.append([[_key("flight_camera")], "camera: %s" % mode_label()])
	out.append([[_key("warp_down"), _key("warp_up")], "time ×%d" % warp()])
	out.append([[_key("rover" if rover != null else "helicopter")], "leave"])
	return out

func _key(action: String) -> String:
	var label: String = stage.hud.binding_label(stage.controls.bindings[action])
	return str(CAPS.get(label, label))

func vehicle_name() -> String:
	return str(rover.spec.name if rover != null else heli.spec.name)

func _drop_views() -> void:
	if _model != null and is_instance_valid(_model.group): _model.group.queue_free()
	_model = null
	if _tracks != null: _tracks.dispose()
	if _dust != null: _dust.dispose()
	_tracks = null
	_dust = null

func dispose() -> void:
	_drop_views()
	_release_mouse()
	if rover != null: rover.on_step = Callable()
	rover = null
	heli = null
	driving = false

## The site's drawn ground under a vehicle: a sea's surface over the bed wherever there is one, frozen or not, and a
## liquid only where it is not frozen.
class PinGround:
	var drawn: Rover.SiteGround
	var sea := false
	func _init(site_ground: Rover.SiteGround, liquid_sea: bool) -> void:
		drawn = site_ground
		sea = liquid_sea
	func height(e: float, n: float) -> float:
		return drawn.height(e, n)
	func liquid(e: float, n: float) -> bool:
		return sea and drawn.liquid(e, n)
