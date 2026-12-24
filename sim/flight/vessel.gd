class_name Vessel
extends RefCounted

# SI dynamics in an accelerating parent-centred frame, turned so the parent's north
# pole is −Y (`frame`); other bodies contribute tidal differences rather than their
# full absolute pull. Attitude is DQuat, position/velocity are DVec3. Coordinate and
# proper clocks remain distinct.
# Model and integration contracts: sim/flight/AGENTS.md and docs/physics/flight.md.

const PHASE := {
	"PRELAUNCH": "prelaunch", "ASCENT": "ascent", "COAST": "coast", "ORBIT": "orbit",
	"BURN": "burn", "ENTRY": "entry", "DESCENT": "descent", "ROLLOUT": "rollout", "LANDED": "landed",
	"CRUISE": "cruise", "DESTROYED": "destroyed",
}

const STEP_GUARD := 400

static var _a := DVec3.new()
static var _b := DVec3.new()
static var _c := DVec3.new()
static var _d := DVec3.new()
static var _e := DVec3.new()
static var _f := DVec3.new()
static var _up := DVec3.new()
static var _vrel := DVec3.new()
static var _g1 := DVec3.new()
static var _g2 := DVec3.new()
static var _gp := DVec3.new()
static var _gu := DVec3.new()
static var _gw := DVec3.new()
static var _rn := DVec3.new()
static var _ru := DVec3.new()
static var _ra := DVec3.new()
static var _ba := DVec3.new()
static var _w1 := DVec3.new()
static var _ge1 := DVec3.new()
static var _ge2 := DVec3.new()
static var _w2 := DVec3.new()
static var _w3 := DVec3.new()
static var BODY_FWD := DVec3.new(0.0, 1.0, 0.0)
# RK4 scratch. One set for the whole class: only one vessel integrates at a
# time and the alternative is four vector allocations per substep per frame.
static var _dq := DQuat.new()
static var _k_r0 := DVec3.new()
static var _k_v0 := DVec3.new()
static var _k_r1 := DVec3.new()
static var _k_v1 := DVec3.new()
static var _k_r2 := DVec3.new()
static var _k_v2 := DVec3.new()
static var _k_r3 := DVec3.new()
static var _k_v3 := DVec3.new()
static var _k_a1 := DVec3.new()
static var _k_a2 := DVec3.new()
static var _k_a3 := DVec3.new()
static var _k_a4 := DVec3.new()
static var _wind := DVec3.new()

static var _next_vessel_id := 1
# Engine-output scratch for propulsion(), _stage_mdot() and authority(), none of
# which calls another.
static var _th1 := Rocketry.Thrust.new()
static var _th2 := Rocketry.Thrust.new()

## What accel() saw at one trial state; sample() turns the last one into telemetry
## and check_structure() judges it.
class Sample extends RefCounted:
	var q: float = 0.0          # dynamic pressure, Pa
	var mach: float = 0.0
	var drag: float = 0.0       # N
	var heat: float = 0.0       # W/m²
	var pa: float = 0.0         # ambient pressure, Pa
	var thrust: float = 0.0     # N
	var mdot: float = 0.0       # kg/s
	var isp: float = 0.0        # s
	var plume = null            # the first lit engine's plume Dictionary
	var engines: int = 0
	var gees: float = 0.0       # sensed acceleration, g (set by sample())
	var alpha: float = 0.0      # angle of attack, rad (set by sample())
	var wheel: float = 0.0      # rolling friction and brakes against the motion, N
	var normal: float = 0.0     # the runway's push on the wheels, N
	var radiation: float = 0.0  # starlight's push on a sail, m/s²

## Every lit stage together; `plume` is the first one's look. propulsion() refills
## the same instance on every call, so read it before calling again.
class Propulsion extends RefCounted:
	var F: float = 0.0
	var mdot: float = 0.0
	var isp: float = 0.0
	var plume = null
	var count: int = 0

## One stage's live state: `pending` until ignition, `live` while attached, gone
## once jettisoned. Propellant is per stage.
class StageState extends RefCounted:
	var spec: Dictionary          # the vehicle's stage Dictionary
	var index: int
	var prop: float
	var prop0: float
	var ignited: bool
	var attached: bool = true
	var dropped_met: float = -1.0  # proper time it left the stack, s; < 0 while attached
	var chuted: bool = false       # whether its parachute was out as it left
	var spent: bool
	var restarts: int
	var rcs_prop: float
	## Engines running on this stage. Shutdown is a non-throttleable engine's only
	## throttle (the Saturn V cut its centre F-1 at T+135 s and centre J-2 at T+460 s).
	var live: int
	## Vacuum engines running (Starship's three RVacs), set apart from the sea-level
	## ones so a landing burn can leave them dark.
	var vac_live: int
	var gear_out: bool = false    # spaceflight's G key toggles it
	var recession: float = 0.0    # an ablator's surface recession at the stagnation point, m
	var ablated: float = 0.0      # the mass it has lost, kg
	var shield_off := false       # the heat shield has been jettisoned
	var ballast_off := false      # and the balance masses that trimmed it

	func _init(s: Dictionary, i: int) -> void:
		spec = s; index = i
		prop = s.prop; prop0 = s.prop
		ignited = i == 0 or s.get("liftoff", false)
		spent = s.prop <= 0.0 and s.get("engine") == null
		restarts = s.get("restarts", 0)
		rcs_prop = s.rcs.prop if s.get("rcs") != null else 0.0
		live = s.count
		vac_live = int(s.get("vacCount", 0))

## A winged stage on its wheels, from main-gear touchdown to wheel stop: the pitch about
## the main gear, the brakes and the drag chute (docs/physics/orbiter-entry.md#rollout).
## Guidance sets `rate_cmd` and `brake`; the vessel integrates the rest.
class Rollout extends RefCounted:
	var spec: Dictionary            # the stage's `rollout`
	var heading := DVec3.new()      # down the runway, horizontal; turns with the planet
	var theta: float = 0.0          # pitch of the body axis above the horizon, rad
	var rate: float = 0.0           # pitch rate, rad/s, + nose up
	var rate_cmd: float = 0.0       # the pitch rate flight control is asked for, rad/s
	var theta_3pt: float = 0.0      # the pitch with the nose wheels down too, rad
	var theta_td: float = 0.0       # the pitch at main-gear touchdown, rad
	var nose_arm: float = 0.0       # main to nose wheels along the body, m
	var main_share: float = 1.0     # of the runway's push the main wheels carry, nose down
	var nose: bool = false          # weight on the nose gear
	var brake: float = 0.0          # pedal, 0..1 of `brakes` × `brakeTorque`
	var chute_t: float = -1.0       # s since the drag chute was commanded; < 0 not yet
	var chute_gone: bool = false
	var chute_gone_met: float = 0.0 # proper time of the jettison, s
	var x: float = 0.0              # ground distance from main-gear touchdown, m
	var t: float = 0.0              # s since main-gear touchdown
	var ngtd = null                 # {eas, gs, sink, x, t} at nose-gear touchdown
	var stop = null                 # {x, t} at wheel stop

var id: int
var vehicle: Dictionary
var name: String
var payload_mass: float
var vehicle_key: String = ""        # set by spaceflight
var stages: Array = []              # of StageState
var stage_index: int = 0            # the lowest still-attached stage

# kinematics (SI, parent-centred)
var r := DVec3.new()
var v := DVec3.new()
var q := DQuat.new()
var omega := DVec3.new()            # body rates, world axes, rad/s
var _hold := DVec3.new()            # the attitude point_at asked for this frame (see step's rails branch)
var _prev_dir := DVec3.new()        # the last direction point_at was given, and when (for its rate)
var _prev_met := -1.0
var _w_t := DVec3.new()             # the target direction's own angular velocity, rad/s
var _holding := false
## point_at's roll reference is signed: body +X goes onto it, not the nearer of ±X
## (a ship's tiled belly has to face the airflow, not away from it).
var roll_signed := false
## Speed-brake opening, 0..1, for a winged stage (winged_coeffs).
var speedbrake := 0.0
var _roll_axis := DVec3.new()
var throttle: float = 0.0
## Seconds of thrust left before a commanded cutoff, flown inside the step as a
## guidance cutoff time is; < 0 none.
var cutoff_in := -1.0
var rcs_on: bool = true

# clocks. `met` is proper time, `coord` coordinate time; `clock_delta` is the
# difference against a clock on the parent's surface at the launch site (GPS:
# +38.7 µs/day in LEO; years at 0.99c).
var met: float = 0.0
var coord: float = 0.0
var clock_delta: float = 0.0
var time_rate: float = 1.0
var step_guard_hit := false

# telemetry / records
var max_q: float = 0.0
## Δv accounting while thrusting, m/s: ∫T/m dt, and what gravity (∫g·sin γ dt along the
## inertial velocity), steering (∫T/m·(1 − cos β) dt, β between thrust and velocity)
## and drag (∫D/m dt) took from it. Sampled per step, so Δ|v| ≈ ideal − the three.
var dv_ideal := 0.0
var loss_gravity := 0.0
var loss_steering := 0.0
var loss_drag := 0.0
var max_q_t: float = 0.0            # T+ (s after liftoff), altitude and Mach of the max-Q
var max_q_alt: float = 0.0
var max_q_mach: float = 0.0
var max_mach: float = 0.0
var max_g: float = 0.0
var heat_load: float = 0.0
# Other bodies' offsets from the parent (m) and velocities (m/s) at the start and end
# of the substep being integrated. The world has already advanced to its end, so an
# RK4 stage reads them by cubic Hermite interpolation at its own time (_stage_tau);
# a negative tau reads the live positions.
var _off0: Array[DVec3] = []
var _vel0: Array[DVec3] = []
var _off1: Array[DVec3] = []
var _vel1: Array[DVec3] = []
var _stage_h := 0.0
var _stage_tau := -1.0
var _snapped := false
## Checks turn this off to measure what the stage interpolation buys.
var interpolate_stages := true
# Propellant already spent before the RK4 stage being evaluated, kg.
var _stage_dm := 0.0
var peak_heat: float = 0.0
var downrange: float = 0.0
var phase: String = PHASE.PRELAUNCH
var failure = null                  # String or null
var events: Array = []              # [{t, msg}]
var _logged := {}                   # the one-shot milestones already in the log (see _milestones)
var _peak_heat_alt: float = 0.0
var _peak_heat_v: float = 0.0
var _peak_heat_seen: float = 0.0
var stage_events: int = 0
var landed_at = null                # {met, vVert, vHoriz} or null
var t0: float = 0.0                 # MET of liftoff

# frame
var parent: Body = null
var env = null                      # Rocketry.flight_env(parent) Dictionary
var bodies: Array = []              # of Body
## The parent's equatorial frame in orrery axes: world = frame · local (env.frame).
## Every vector the vessel keeps is local; body positions cross through it.
var frame := DQuat.new()
var _unframe := DQuat.new()
## Called with the turn (new local ← old local) after a rebase onto a body with
## another pole, for state kept outside the vessel (the autopilot's aim and node).
var on_rebase := Callable()

var telemetry: Dictionary = {}
var held_down: bool = false
var launch_site = null              # {lat, lon, r: DVec3, v: DVec3} or null
var chute_open = null               # the stage's chute Dictionary while deployed
var chute_deploy: float = 0.0       # 0..1 inflation
## A Sky Crane's bridle paid out, m: how far the rover hangs below where she is stowed, and so where the
## vessel meets the ground (contact_altitude).
var bridle: float = 0.0
var bank = null                     # lift bank angle, rad; null = π/3
var auto_stage: bool = false
var catch_tower = null              # CatchTower this vessel can be caught by, or null
## The ground under the vessel on a dry mapped world it has no launch site on (SurfaceGround), else null
## and the figure is the ground. Contact and landing guidance read height_above_ground; the air reads
## altitude, which is over the figure.
var ground: SurfaceGround = null
## Set by guidance when a flyer leaves its shell; Spaceflight then flies it (Rotorcraft) and the vessel is
## held where it was let go, on the ground under it.
var release_flyer := false
var flown := false
## The sea under a vehicle built to float, coming down on a world with oceans (SurfaceSea), else null.
var sea: SurfaceSea = null
## The run's seed=, which a landing survey's roughness is drawn from.
var ground_seed := 0
var _ground_for: Body = null
var _launch_parent: Body = null
var _cr := DVec3.new()
var rolling: Rollout = null         # the rollout, from main-gear touchdown on; kept after the stop
var pending_stage: bool = false
var _prop := Propulsion.new()

## opts: { vehicle: Dictionary, name?: String, parent: Body, bodies: Array[Body],
## payload?: float }.
func _init(opts: Dictionary) -> void:
	id = _next_vessel_id
	_next_vessel_id += 1
	vehicle = opts.vehicle
	name = opts.get("name") if opts.get("name") else vehicle.name
	payload_mass = opts.get("payload", 0.0)
	var i := 0
	for s in vehicle.stages:
		stages.append(StageState.new(s, i))
		i += 1
	stage_index = 0
	set_parent(opts.parent, opts.get("bodies"))
	telemetry = {}

# Parent / frame
func set_parent(body: Body, bods) -> void:
	parent = body
	env = Rocketry.flight_env(body) if body != null else null
	bodies = bods if bods != null else []
	if env != null: frame.copy_from(env.frame)
	else: frame.identity()
	_unframe.copy_from(frame).invert()

## A local (parent-frame) vector in orrery axes, and back. Rotation only.
func to_world(local: DVec3, out: DVec3) -> DVec3:
	return DQuat.rotate(out.copy_from(local), frame)

func to_local(world: DVec3, out: DVec3) -> DVec3:
	return DQuat.rotate(out.copy_from(world), _unframe)

## Body `b` from the parent, in the parent frame, m.
func body_offset(b: Body, out: DVec3) -> DVec3:
	return DQuat.rotate(out.sub_vectors(b.pos, parent.pos).scale_in(Rocketry.AU_M), _unframe)

## Where the vessel is in the orrery, AU.
func world_pos(out: DVec3 = null) -> DVec3:
	if out == null: out = DVec3.new()
	return to_world(r, out).scale_in(1.0 / Rocketry.AU_M).add_in(parent.pos)

## Place the vessel on the launch pad at geodetic `lat_deg`: on the surface, turning
## with it. It stands along the radius, 0.19° at most from the ellipsoid's normal.
func place_on_pad(lat_deg: float = 28.5, lon_deg: float = 0.0) -> Vessel:
	var lat := lat_deg * PI / 180.0
	var lon := lon_deg * PI / 180.0
	# The pole is −Y (see orbit.gd), so "north" is −Y and the equator is the XZ
	# plane — the same plane the orrery lays its orbits in.
	Rocketry.geodetic_point(env, lat, lon, 0.0, r)
	# Surface velocity ω × r, ω along −Y (465 m/s at Earth's equator).
	_a.set_v(0.0, -env.rotRate, 0.0).cross_vectors(_a, r)
	v.copy_from(_a)
	# Nose up.
	DQuat.nrm(_up.copy_from(r))
	q.set_from_unit_vectors(BODY_FWD, _up)
	omega.set_v(0.0, 0.0, 0.0)
	phase = PHASE.PRELAUNCH
	held_down = false
	launch_site = { "lat": lat, "lon": lon, "r": r.clone(), "v": v.clone(), "r0": r.clone(), "coord0": coord }
	release_ground()
	_ground_for = parent
	_launch_parent = parent
	return self

## Where the launch site is at coordinate time `t` (s), turned with the body from where
## it was placed. Exact in t, so it doesn't drift with the step size or time warp the
## way integrating ω × r per frame does. Null without a launch site.
func site_at(t: float, out: DVec3):
	if launch_site == null: return null
	var r0: DVec3 = launch_site.r0
	# +Ω t: with ω on −Y only the positive sign agrees with ω × r (see the landed step).
	var w: float = env.rotRate * (t - float(launch_site.coord0))
	var cw := cos(w)
	var sw := sin(w)
	return out.set_v(r0.x * cw - r0.z * sw, r0.y, r0.x * sw + r0.z * cw)

## Place the vessel on a circular orbit `alt_m` over the surface where it starts.
func place_in_orbit(alt_m: float, inc_deg: float = 0.0, phase_rad: float = 0.0) -> Vessel:
	_a.set_v(cos(phase_rad), 0.0, sin(phase_rad))
	return place_in_orbit_radius(surface_r(_a) + alt_m, inc_deg, phase_rad)

## Place the vessel on a circular orbit of radius `R` (m).
func place_in_orbit_radius(R: float, inc_deg: float = 0.0, phase_rad: float = 0.0) -> Vessel:
	var inc := inc_deg * PI / 180.0
	var vc := sqrt(env.mu / R)
	r.set_v(R * cos(phase_rad), 0.0, R * sin(phase_rad))
	v.set_v(-vc * sin(phase_rad) * cos(inc), vc * sin(inc), vc * cos(phase_rad) * cos(inc))
	q.set_from_unit_vectors(BODY_FWD, DQuat.nrm(_a.copy_from(v)))
	omega.set_v(0.0, 0.0, 0.0)
	phase = PHASE.ORBIT
	return self

# Mass properties
var mass: float:
	get:
		var m := payload_mass
		for st in stages:
			if st.attached: m += st.spec.dry - st.ablated + st.prop + st.rcs_prop
		return m

## Length of what is still attached — used for the moment of inertia and for
## where the plume comes out.
var length: float:
	get:
		var L := 0.0
		for st in stages:
			if st.attached: L += st.spec.L
		return L

var diameter: float:
	get:
		var D := 0.0
		for st in stages:
			if st.attached: D = maxf(D, st.spec.D)
		return D

## Frontal reference area: the widest live stage. A fairing is wider than the
## rocket under it, which is why jettisoning it is worth Δv.
var area: float:
	get:
		var A := 0.0
		for st in stages:
			if st.attached: A = maxf(A, st.spec.area)
		return A

## Transverse and roll inertia, treating the stack as a uniform slender cylinder.
## Returns { pitch, roll }.
func inertia() -> Dictionary:
	var m := mass
	var L := maxf(length, 0.5)
	var R := maxf(diameter / 2.0, 0.25)
	return { "pitch": m * (L * L / 12.0 + R * R / 4.0), "roll": m * R * R / 2.0 }

# Propulsion
func live_stages() -> Array:
	var out := []
	for s in stages:
		if s.attached and s.ignited and not s.spent: out.append(s)
	return out

## Whether a live stage's engines are firing. A solid lights at hold-down release:
## nothing could shut it down for a scrub.
func lit(st) -> bool:
	return st.attached and st.ignited and not st.spent and st.prop > 0.0 \
		and not (held_down and st.spec.get("engine") != null and st.spec.engine.get("solid", false))

## A photon drive holds constant proper acceleration: F = m·a, ṁ = F/c. The plate's
## rating is a ceiling, so a ship too heavy for it accelerates at less.
func photon_output(engine: Dictionary, n: float, out: Rocketry.Thrust = null) -> Rocketry.Thrust:
	if out == null: out = Rocketry.Thrust.new()
	var th: float = 0.0 if throttle <= 0.0 \
		else minf(maxf(throttle, engine.get("throttleMin", 1.0)), engine.get("maxThrottle", 1.0))
	if th <= 0.0 or n <= 0.0: return out.set_to(0.0, 0.0, engine.ispVac, 0.0)
	var F: float = minf(engine.holdAccel * maxf(mass, 1.0), engine.thrustVac * n) * th
	return out.set_to(F, F / Rocketry.C_MS, engine.ispVac, th)

## Total thrust (N) and flow (kg/s) right now, at ambient pressure `pa`.
func propulsion(pa: float) -> Propulsion:
	var F := 0.0
	var mdot := 0.0
	var isp_sum := 0.0
	var w := 0.0
	var plume = null
	var count := 0
	for st in stages:
		if not lit(st): continue
		var s: Dictionary = st.spec
		if s.get("engine") == null: continue
		var burned: float = 1.0 - st.prop / maxf(st.prop0, 1.0)
		var o: Rocketry.Thrust = photon_output(s.engine, st.live, _th1) \
			if (s.engine.get("photon", false) and s.engine.get("holdAccel", 0.0) > 0.0) \
			else Rocketry.engine_output(s.engine, st.live, pa, throttle, burned, _th1)
		if s.get("vacEngine") != null and st.vac_live > 0:
			var ov := Rocketry.engine_output(s.vacEngine, st.vac_live, pa, throttle, burned, _th2)
			o.F += ov.F; o.mdot += ov.mdot
		F += o.F; mdot += o.mdot; isp_sum += o.isp * o.F; w += o.F
		count += st.live + st.vac_live
		if plume == null: plume = s.engine.plume
	var out := _prop
	out.F = F; out.mdot = mdot; out.isp = isp_sum / w if w > 0.0 else 0.0
	out.plume = plume; out.count = count
	return out

## The thrust axis in world coordinates. `out` defaults to the shared scratch _a.
func forward(out: DVec3 = null) -> DVec3:
	if out == null: out = _a
	return DQuat.rotate(out.copy_from(BODY_FWD), q)

# Forces

## Gravity in the parent-centred non-inertial frame. See the module header. Summed
## in orrery axes, so the frame turns two vectors rather than every body's offset.
func gravity(rr: DVec3, out: DVec3) -> DVec3:
	out.set_v(0.0, 0.0, 0.0)
	var p := parent
	if p == null: return out
	var interp := _stage_tau >= 0.0 and _off1.size() >= bodies.size()
	to_world(rr, _gw)
	for i in bodies.size():
		var b = bodies[i]
		if not b.alive: continue
		var gm: float = Rocketry.GM_SUN * b.mass
		# offset of body b from the parent, m. Private scratch: callers pass the shared
		# temporaries as `out`.
		if interp and b != p: _body_offset(i, _g1)
		else: _g1.sub_vectors(b.pos, p.pos).scale_in(Rocketry.AU_M)
		# pull on the vessel
		_g2.copy_from(_g1).sub_in(_gw)
		var d2 := _g2.length_sq()
		if d2 > 1e-6: out.add_scaled_in(_g2, gm / (d2 * sqrt(d2)))
		# pull on the frame origin — every body except the parent itself
		if b == p: continue
		var D2 := _g1.length_sq()
		if D2 > 1e-6: out.add_scaled_in(_g1, -gm / (D2 * sqrt(D2)))
	# Bodies pull in the world frame; the parent's figure is in its own spin frame.
	to_local(out, out)
	var tess = env.get("tesseral")
	if tess != null:
		Rocketry.tesseral_accel(tess, env.mu, rr, body_angle(coord + maxf(_stage_tau, 0.0) * _stage_h), out)
	return Rocketry.zonal_accel(env.get("zonal"), env.mu, rr, out)

## The parent's prime meridian at coordinate time `t`, rad east of the frame's +X. A
## world turning under a launch site keeps the site's longitudes, as the drawn ground
## does; a tidally locked moon keeps its long axis on its primary (librations aside);
## anything else turns at its sidereal rate from the start of coordinate time.
func body_angle(t: float) -> float:
	var lock = env.get("locked")
	if lock != null and parent != null:
		for b in bodies:
			if b.alive and b.name == lock:
				to_local(_ba.sub_vectors(b.pos, parent.pos), _ba)
				return atan2(_ba.z, _ba.x)
	var t0: float = float(launch_site.coord0) if launch_site != null else 0.0
	return env.rotRate * (t - t0)

## Starlight's push on an attached stage with a `sail` {area m², reflect}: per star,
## P = L/(4πd²c), and on a flat sail at incidence α, F = P·A·cos α·[(1 − ρ)û + 2ρ cos α n̂]
## (absorbed plus specular; û along the light, n̂ the sail's normal on the lit side,
## the body axis). Nothing in the parent's cylindrical shadow. Adds into `out` (frame
## axes); returns |a|, m/s². Other craft: their ~1e-8 m/s² is not modelled.
const L_SUN_W := 3.828e26           # IAU 2015 nominal solar luminosity
func _radiation(rr: DVec3, out: DVec3, m: float) -> float:
	var sail = null
	for st in stages:
		if st.attached and st.spec.get("sail") != null:
			sail = st.spec.sail; break
	if sail == null or parent == null: return 0.0
	var A := float(sail.area)
	var rho_s := float(sail.reflect)
	to_world(rr, _gw)
	forward(_rn)
	to_world(_rn, _rn)
	_ra.set_v(0.0, 0.0, 0.0)
	var Rp := float(env.radius)
	for b in bodies:
		if not b.alive or b.luminosity == null or not (float(b.luminosity) > 0.0): continue
		# û: from the star to the vessel, world axes.
		_ru.sub_vectors(b.pos, parent.pos).scale_in(Rocketry.AU_M).negate_in().add_in(_gw)
		var d2 := _ru.length_sq()
		if d2 < 1.0: continue
		_ru.scale_in(1.0 / sqrt(d2))
		if b != parent:
			var along := _gw.dot(_ru)
			if along > 0.0 and _gw.length_sq() - along * along < Rp * Rp: continue
		var P := float(b.luminosity) * L_SUN_W / (4.0 * PI * d2 * Rocketry.C_MS)
		var c := _rn.dot(_ru)
		var sgn := 1.0 if c > 0.0 else -1.0     # away from the lit side
		c = absf(c)
		_ra.add_scaled_in(_ru, P * A * c * (1.0 - rho_s) / m).add_scaled_in(_rn, sgn * P * A * 2.0 * rho_s * c * c / m)
	var a := _ra.length()
	if a > 0.0: out.add_in(to_local(_ra, _ra))
	return a

## Body `i`'s offset from the parent at the current RK4 stage, m.
func _body_offset(i: int, out: DVec3) -> DVec3:
	var t := _stage_tau
	var t2 := t * t
	var t3 := t2 * t
	var h := _stage_h
	return out.copy_from(_off0[i]).scale_in(2.0 * t3 - 3.0 * t2 + 1.0) \
		.add_scaled_in(_vel0[i], h * (t3 - 2.0 * t2 + t)) \
		.add_scaled_in(_off1[i], -2.0 * t3 + 3.0 * t2) \
		.add_scaled_in(_vel1[i], h * (t3 - t2))

## Snapshot every body's offset and velocity relative to the parent.
func _snap_bodies(off: Array[DVec3], vel: Array[DVec3]) -> void:
	if parent == null: return
	var n := bodies.size()
	while off.size() < n:
		off.append(DVec3.new()); vel.append(DVec3.new())
	for i in n:
		var b = bodies[i]
		off[i].sub_vectors(b.pos, parent.pos).scale_in(Rocketry.AU_M)
		vel[i].sub_vectors(b.vel, parent.vel).scale_in(Rocketry.AU_M / Rocketry.YR_S)

## Altitude above the parent's surface (its figure, else the mean sphere), m.
func altitude(rr: DVec3 = null) -> float:
	if rr == null: rr = r
	return rr.length() - Rocketry.surface_radius(env, rr)

## Centre to the surface under `rr`, m.
func surface_r(rr: DVec3) -> float:
	return Rocketry.surface_radius(env, rr)

## Height above the ground under `rr` along the local vertical, m: `altitude` unless a SurfaceGround
## stands on the figure.
func height_above_ground(rr: DVec3 = null) -> float:
	if rr == null: rr = r
	_sync_ground()
	return altitude(rr) if ground == null else ground.agl(self, rr)

## Centre to the ground under `rr`, m: `surface_r` unless a SurfaceGround stands on the figure.
func ground_r(rr: DVec3) -> float:
	_sync_ground()
	return surface_r(rr) if ground == null else rr.length() - ground.agl(self, rr)

## How fast height_above_ground changes, m/s, along the velocity over the turning ground `gv`: with a
## SurfaceGround, a slope under a drifting vehicle counts, as it does for a radar altimeter.
func closing_rate(gv: DVec3) -> float:
	var dt := 0.05
	_cr.copy_from(r).add_scaled_in(gv, dt)
	return (height_above_ground(_cr) - height_above_ground()) / dt

## Survey the ground around `rr` (parent frame, m) for a landing there, where there is a ground to survey.
func request_ground(rr: DVec3) -> void:
	_sync_ground()
	if ground != null and ground.outgrown(self, rr): _new_ground()
	if ground != null: ground.request(self, rr)
	if sea != null: sea.request(self, rr)

## Survey the ground round the pin at `where` {lat, lon in radians, seed} whatever is under the vessel.
func stand_at(where: Dictionary) -> void:
	ground_seed = int(where.seed)
	release_ground()
	_ground_for = null
	_sync_ground()
	if ground != null: ground.request(self, r, PackedFloat64Array([float(where.lat), float(where.lon)]))

# Another survey for another landing on the same world.
func _new_ground() -> void:
	ground.dispose()
	ground = SurfaceGround.for_world(parent, env, ground_seed)

func release_ground() -> void:
	if ground != null: ground.dispose()
	ground = null
	if sea != null: sea.dispose()
	sea = null

## Afloat: the sea's Floater has the vessel.
func afloat() -> bool:
	return sea != null and sea.floater != null

# The ground belongs to the parent: a rebase drops it, and a launch site keeps the figure.
func _sync_ground() -> void:
	if _ground_for == parent: return
	release_ground()
	_ground_for = parent
	if parent != null and env != null and (launch_site == null or parent != _launch_parent):
		ground = SurfaceGround.for_world(parent, env, ground_seed)
		if vehicle != null: sea = SurfaceSea.for_world(parent, env, vehicle, ground_seed)

## Velocity relative to the moving air (the turning planet plus the wind), for drag,
## Mach, heating and the aerodynamic attitude.
func airspeed(rr: DVec3, vv: DVec3, out: DVec3) -> DVec3:
	_d.set_v(0.0, -env.rotRate, 0.0).cross_vectors(_d, rr)
	if env.atm != null: _d.add_in(Rocketry.wind_at(env.atm, rr, surface_r(rr), _wind))
	return out.sub_vectors(vv, _d)

## Velocity over the turning ground, for wheels, gear, tower arms and the track to a
## site. Equal to `airspeed` in still air.
func ground_velocity(rr: DVec3, vv: DVec3, out: DVec3) -> DVec3:
	_d.set_v(0.0, -env.rotRate, 0.0).cross_vectors(_d, rr)
	return out.sub_vectors(vv, _d)

func up_now(out: DVec3) -> DVec3:
	return DQuat.nrm(out.copy_from(r))

func _first_attached():
	for s in stages:
		if s.attached: return s
	return null

## Total acceleration at a trial state (four times per RK4 step, so into scratch).
## `sample`, if given, receives what the forces were.
func accel(rr: DVec3, vv: DVec3, out: DVec3, sample: Sample = null) -> DVec3:
	gravity(rr, out)
	var atm = env.atm
	var h := altitude(rr)
	var pa := Rocketry.pressure(atm, h) if atm != null else 0.0

	# thrust
	var prop := propulsion(pa)
	var m := maxf(mass - _stage_dm, 1.0)
	if prop.F > 0.0: out.add_scaled_in(forward(_e), prop.F / m)

	# aerodynamics
	var qd := 0.0
	var mach := 0.0
	var drag := 0.0
	var heat := 0.0
	if atm != null and h < float(atm.get("exo", atm.top)):
		var rho := Rocketry.density(atm, h)
		airspeed(rr, vv, _vrel)
		var va := _vrel.length()
		if rho > 0.0 and va > 0.5:
			qd = 0.5 * rho * va * va
			mach = va / Rocketry.speed_of_sound(atm, h)
			var st = _first_attached()
			var fwd := forward(_f)
			# A slender body falling base first (a booster on entry) is blunt too.
			var blunt: bool = (st != null and st.spec.get("blunt", false)) or fwd.dot(_vrel) < 0.0
			var cd := Rocketry.drag_coefficient(mach, st.spec.get("cdTable") if st != null else null)
			if blunt:
				var base = st.spec.get("cdBase") if st != null else null
				cd = Rocketry.drag_coefficient(mach, base) if base != null else Rocketry.blunt_drag_coefficient(mach)
			# Angle of attack costs drag. cos²α is the standard slender-body form,
			# and it is why flying off-prograde in thick air is expensive.
			var cos_a := absf(fwd.dot(_vrel) / va)
			var flapped: bool = st != null and int(st.spec.get("flaps", 0)) > 0
			var winged: bool = st != null and st.spec.get("wings") != null and _alone(st)
			if winged:
				drag = _winged_aero(st, rr, qd, mach, va, fwd, out, m)
			elif flapped:
				# A slender body broadside (Starship's belly-first fall): Allen's crossflow
				# model. Axial drag on the end area ∝ cos²α, a normal force on the planform
				# ∝ sin²α; it pushes the body sideways off the flow, so it is both drag and
				# lift (docs/physics/ship-return.md).
				var sin2 := 1.0 - cos_a * cos_a
				var axial := qd * cd * area * cos_a * cos_a
				var normal := qd * Vessel.crossflow_cn(mach) * length * diameter * 0.85 * sin2
				out.add_scaled_in(_vrel, -axial / (m * va))
				# The normal force acts across the body: along −(the airflow's component
				# off the axis), i.e. away from the side the air strikes.
				_c.copy_from(_vrel).add_scaled_in(fwd, -fwd.dot(_vrel))
				if _c.length_sq() > 1e-9:
					DQuat.nrm(_c)
					out.add_scaled_in(_c, -normal / m)
				drag = axial + normal * sqrt(sin2)
			else:
				var cd_eff := cd * (1.0 + 2.2 * (1.0 - cos_a * cos_a))
				drag = qd * cd_eff * area
				out.add_scaled_in(_vrel, -drag / (m * va))
			# Parachutes, if any are out.
			if chute_open != null:
				var ch: Dictionary = chute_open
				out.add_scaled_in(_vrel, -(qd * ch.Cd * ch.area * chute_deploy) / (m * va))
				drag += qd * ch.Cd * ch.area * chute_deploy
			# Blunt-body lift: a Mars aeroshell's offset CoM trims it to L/D ≈ 0.24, and it
			# banks that lift to steer.
			var bl = null
			for s2 in stages:
				if s2.attached and s2.spec.get("lift") != null and not s2.ballast_off:
					bl = s2; break
			if bl != null and drag > 0.0:
				DQuat.nrm(_c.copy_from(rr))                    # local up
				_c.add_scaled_in(_vrel, -_c.dot(_vrel) / (va * va))
				if _c.length_sq() > 1e-12:
					# Bank: 60° puts half the lift into the vertical (MSL's range control).
					var bnk: float = bank if bank != null else PI / 3.0
					out.add_scaled_in(DQuat.nrm(_c), (drag * bl.spec.lift.LD * cos(bnk)) / m)
			# Wing or body-flap lift: perpendicular to the airstream, in the plane of the body axis.
			var wing = null
			for s3 in stages:
				if not s3.attached or not s3.ignited or s3.spent: continue
				if s3.spec.get("wings") != null or s3.spec.get("flaps", 0):
					wing = s3; break
			if wing != null and cos_a < 0.999 and not flapped and not winged:
				var alpha := acos(DQuat.jclamp(cos_a, -1.0, 1.0))
				var cl_max: float = wing.spec.wings.clMax if wing.spec.get("wings") != null else 1.1
				var area_w: float = wing.spec.wings.area if wing.spec.get("wings") != null else area * 2.2
				# Thin-aerofoil-ish: linear to the stall angle, then flat.
				var cl := cl_max * sin(2.0 * minf(alpha, 0.6))
				var L := qd * cl * area_w
				# lift direction = component of the body axis perpendicular to v
				_c.copy_from(fwd).add_scaled_in(_vrel, -fwd.dot(_vrel) / (va * va))
				if _c.length_sq() > 1e-12: out.add_scaled_in(DQuat.nrm(_c), L / m)
			var nose_r := diameter * 0.25
			var fa = _first_attached()
			if fa != null and fa.spec.get("heatShield") != null and fa.spec.heatShield.get("noseR") != null:
				nose_r = fa.spec.heatShield.noseR
			heat = Rocketry.heat_flux(rho, va, nose_r, atm) + Rocketry.radiative_heat_flux(rho, va, nose_r, atm)
	var rad := _radiation(rr, out, m)
	if sample != null:
		sample.wheel = 0.0; sample.normal = 0.0
		sample.radiation = rad
	if phase == PHASE.ROLLOUT and rolling != null:
		_wheels(rr, vv, out, m, sample)
	if sample != null:
		# Above the sensible air the flow is free-molecular: drag, but no Mach number.
		sample.q = qd; sample.drag = drag; sample.heat = heat; sample.pa = pa
		sample.mach = mach if atm != null and h < atm.top else 0.0
		sample.thrust = prop.F; sample.mdot = prop.mdot; sample.isp = prop.isp; sample.plume = prop.plume
		sample.engines = prop.count
	return out

## True when `st` is the only stage still attached.
func _alone(st) -> bool:
	for s2 in stages:
		if s2.attached and s2 != st: return false
	return true

## A lone winged stage (the orbiter after the tank is gone): lift and drag on its wing
## area from winged_coeffs. Returns the drag force, N.
func _winged_aero(st, rr: DVec3, qd: float, mach: float, va: float, fwd: DVec3, out: DVec3, m: float) -> float:
	var S: float = st.spec.wings.area
	var alpha := acos(DQuat.jclamp(fwd.dot(_vrel) / va, -1.0, 1.0))
	# Main-wheel height for ground effect; none on the runway, where the ALT data end.
	var hw := INF
	if phase != PHASE.ROLLOUT and st.spec.get("gear") != null and st.spec.gear.get("point") != null:
		hw = altitude(rr) + _stage_offset(st, st.spec.gear.point, _ge1).dot(DQuat.nrm(_ge2.copy_from(rr)))
	var c := winged_coeffs(alpha, mach, speedbrake, st.gear_out, hw)
	out.add_scaled_in(_vrel, -qd * c.y * S / (m * va))
	# Lift: across the airstream, on the side the nose points (toward the orbiter's top
	# when its belly is in the flow).
	_c.copy_from(fwd).add_scaled_in(_vrel, -fwd.dot(_vrel) / (va * va))
	if _c.length_sq() > 1e-12: out.add_scaled_in(DQuat.nrm(_c), qd * c.x * S / m)
	return qd * c.y * S

## Lift and drag coefficients (x, y) of a Shuttle-like orbiter on its wing area, at
## angle of attack `alpha` (rad), Mach, speed-brake fraction (of 98.6°) and gear:
## hypersonic, a normal force linear plus Newtonian in α (L/D 1.08 at 40°); slower, a
## low-aspect-ratio delta's drag polar (L/D 4.6 subsonic); blended Mach 2.5–6
## (docs/physics/orbiter-entry.md). `hw`, the main wheels' height, m, adds ground effect.
static func winged_coeffs(alpha: float, mach: float, sb: float, gear: bool = false, hw: float = INF) -> Vector2:
	var a := clampf(alpha, 0.0, PI / 2.0)
	var cn := 0.6 * sin(a) + 1.6 * sin(a) * sin(a)
	var cl_h := cn * cos(a) - 0.05 * sin(a)
	var cd_h := cn * sin(a) + 0.05 * cos(a)
	var sup := smoothstep(1.0, 3.0, mach)
	var cl_s := _winged_k(mach) * sin(a) * cos(a)
	var cd0 := 0.06 + 0.08 * smoothstep(0.85, 1.2, mach) - 0.03 * smoothstep(1.5, 4.0, mach)
	# Speed brake: 0.00075 per degree past 20° (Rockwell ADDB via NASA TM-81365 fig. 3).
	# Gear: 0.020, flight-derived in the Approach and Landing Tests.
	var cd_s := cd0 + 0.2 * (1.0 + 0.5 * sup) * cl_s * cl_s + 0.074 * maxf(clampf(sb, 0.0, 1.0) - 0.2, 0.0) \
		+ (0.02 if gear else 0.0)
	var w := smoothstep(2.5, 6.0, mach)
	return Vector2(lerpf(cl_s, cl_h, w) + ground_effect(hw), lerpf(cd_s, cd_h, w))

## Lift coefficient ground effect adds at main-wheel height `hw`, m: the prediction the
## Approach and Landing Tests' flights matched, gear down (Hooks et al. 1985, fig. 14,
## tailcone off). Its effect on drag was negligible.
const GROUND_EFFECT := [[0.0, 0.108], [1.524, 0.074], [2.438, 0.0525], [3.048, 0.041],
	[4.572, 0.0246], [6.096, 0.0145], [7.62, 0.0069], [9.144, 0.003], [11.28, 0.0]]
static func ground_effect(hw: float) -> float:
	if hw >= GROUND_EFFECT[-1][0]: return 0.0
	if hw <= 0.0: return GROUND_EFFECT[0][1]
	for i in range(1, GROUND_EFFECT.size()):
		if hw < GROUND_EFFECT[i][0]:
			var a: Array = GROUND_EFFECT[i - 1]
			var b: Array = GROUND_EFFECT[i]
			return lerpf(a[1], b[1], (hw - a[0]) / (b[0] - a[0]))
	return 0.0

## Subsonic-to-supersonic lift factor k in C_L = k sin α cos α: 3.0 (0.052/deg, the
## Approach and Landing Tests' flight lift slope at Mach 0.4) to 1.6 by Mach 3.
static func _winged_k(mach: float) -> float:
	return lerpf(3.0, 1.6, smoothstep(1.0, 3.0, mach))

## Angle of attack, rad, at which winged_coeffs gives lift coefficient `cl`, at most
## 40°. Closed form up to Mach 2.5, where only the delta's lift acts; bisection above.
static func winged_alpha(cl: float, mach: float, hw: float = INF) -> float:
	cl -= ground_effect(hw)
	if cl <= 0.0: return 0.0
	if mach <= 2.5: return minf(0.5 * asin(minf(2.0 * cl / _winged_k(mach), 1.0)), deg_to_rad(40.0))
	var lo := 0.0
	var hi := deg_to_rad(40.0)
	for i in 24:
		var mid := 0.5 * (lo + hi)
		if winged_coeffs(mid, mach, 0.0).x < cl: lo = mid
		else: hi = mid
	return 0.5 * (lo + hi)

## How far the landing gear's contact point is above the ground, m: the vessel's own
## altitude for anything without a `gear.point` (stage frame, m; the orbiter's main
## wheels), which sits off the vessel's reference point once the stack has staged.
func contact_altitude() -> float:
	var alt := height_above_ground()
	var st = _first_attached()
	var sk := _crane_spec()
	if not sk.is_empty(): return alt + float(sk.wheelsY) - bridle
	if st == null or st.spec.get("gear") == null or st.spec.gear.get("point") == null: return alt
	return alt + _stage_offset(st, st.spec.gear.point, _gp).dot(DQuat.nrm(_gu.copy_from(r)))

## The vehicle's `edl.skycrane` once its aeroshell has gone and the rover's wheels are what will touch, else {}.
func _crane_spec() -> Dictionary:
	if vehicle == null or vehicle.get("edl") == null: return {}
	var sk: Dictionary = vehicle.edl.get("skycrane", {})
	if not sk.has("wheelsY"): return {}
	for st in stages:
		if st.attached and st.spec.get("look", {}).get("aeroshell", false): return {}
	return sk

## Landed on a bridle, the vessel's reference is still where the descent stage let her down from: once the
## bridle is cut the stage goes (CraneFlyaway flies it, with its engines and propellant) and the reference comes to
## the ground she stands on, her wheels staying where they are.
func _settle_bridle(dt: float) -> void:
	var sk := _crane_spec()
	if sk.is_empty() or landed_at == null: return
	if met - float(landed_at.met) < SkyCraneRig.CUT_S: return
	for st in stages:
		if st.attached and st.spec.get("look", {}).get("skycrane", false):
			_let_go(st)
			throttle = 0.0
			_find_stage_index()
	if is_equal_approx(bridle, float(sk.wheelsY)): return
	bridle = move_toward(bridle, float(sk.wheelsY), 2.0 * dt)
	DQuat.set_len(r, ground_r(r) + bridle - float(sk.wheelsY))

## Eject the balance masses: what is left flies at no angle of attack, so without lift.
func eject_ballast() -> bool:
	for st in stages:
		if not st.attached or st.ballast_off or st.spec.get("ballast") == null: continue
		st.ballast_off = true
		st.ablated += float(st.spec.ballast)
		log_event("Balance masses away" + _where())
		return true
	return false

## Jettison the heat shield of the lowest attached stage that has one with a stated mass.
func jettison_shield() -> bool:
	for st in stages:
		if not st.attached or st.shield_off: continue
		var hs = st.spec.get("heatShield")
		if hs == null or hs.get("mass") == null: continue
		st.shield_off = true
		# All of it gone, what had ablated included.
		st.ablated = float(hs.mass) + (float(st.spec.get("ballast", 0.0)) if st.ballast_off else 0.0)
		log_event("Heat shield away" + _where())
		return true
	return false

## A point `p` of stage `st` (its frame, m) as an offset from the vessel's reference
## point, world axes, at the current attitude.
func _stage_offset(st, p: Array, out: DVec3) -> DVec3:
	var mt = st.spec.get("look", {}).get("mount")
	var ox := float(mt.get("x", 0.0)) if mt != null else 0.0
	var oy := float(mt.get("y", 0.0)) if mt != null else 0.0
	var oz := float(mt.get("z", 0.0)) if mt != null else 0.0
	out.set_v(float(p[0]) + ox, float(p[1]) + oy, float(p[2]) + oz)
	return DQuat.rotate(out, q)

## The runway on the wheels during the rollout: the push that keeps them on its curved
## surface (never a pull, so enough lift takes them off it), and against the motion
## down the runway rolling friction μN and the brakes. The pitch is held at the step's
## start, so the main wheels' offset is the current one.
func _wheels(rr: DVec3, vv: DVec3, out: DVec3, m: float, sample: Sample) -> void:
	var rs := rolling
	var up := DQuat.nrm(_w1.copy_from(rr))
	var R := rr.length()
	var st = _first_attached()
	var above := R - surface_r(rr) if ground == null else ground.agl(self, rr)
	if above + _stage_offset(st, st.spec.gear.point, _w2).dot(up) > 0.02: return
	var vr := vv.dot(up)
	var a_n := -out.dot(up) - (vv.length_sq() - vr * vr) / R
	if a_n <= 0.0: return
	out.add_scaled_in(up, a_n)
	var sp: Dictionary = rs.spec
	var f: float = float(sp.mu) * m * a_n + rs.brake * float(sp.brakes) * float(sp.brakeTorque) / float(sp.tyreR)
	# Against the motion, eased through zero so a stopped vehicle does not chatter.
	var u := ground_velocity(rr, vv, _w3).dot(rs.heading)
	var dir := clampf(u / 0.2, -1.0, 1.0)
	out.add_scaled_in(rs.heading, -f * dir / m)
	if sample != null:
		sample.wheel = f * dir
		sample.normal = m * a_n

## A circular cylinder's crossflow drag coefficient: ~1.2 subsonic, rising to the
## Newtonian 4/3 and a little over in the transonic and hypersonic flow.
static func crossflow_cn(mach: float) -> float:
	return lerpf(1.2, 1.45, smoothstep(0.6, 1.4, mach))

# Attitude

## Achievable angular acceleration about a transverse axis, rad/s². Gimbal only
## while lit. Returns { alpha, tau, I }.
func authority(pa: float) -> Dictionary:
	var I := inertia()
	var L := maxf(length, 1.0)
	var tau := 0.0
	var gimballed := false
	# RCS on every attached stage, lit or not (the orbiter turns the stack before OMS
	# fires).
	for st in stages:
		if not st.attached: continue
		var s: Dictionary = st.spec
		var lit: bool = st.ignited and not st.spent
		if lit and s.get("engine") != null and st.prop > 0.0 and throttle > 0.0 and s.gimbalDeg > 0.0:
			var o := Rocketry.engine_output(s.engine, st.live, pa, throttle, 0.0, _th1)
			# The gimbal acts at the engine plane, roughly a half-length from the
			# centre of mass.
			tau += o.F * sin(s.gimbalDeg * PI / 180.0) * (L * 0.45)
			gimballed = gimballed or o.F > 0.0
		if rcs_on and s.get("rcs") != null and st.rcs_prop > 0.0:
			# A quarter of the thrusters bear on any one axis, at a lever arm of
			# roughly the radius plus a fraction of the length.
			tau += s.rcs.thrust * maxf(float(s.rcs.count) / 4.0, 1.0) * (diameter * 0.5 + L * 0.25)
	tau += _aero_control(L)
	# Under a canopy the risers hold the craft below it, a pendulum on the chute's drag at about a body length:
	# what turns a capsule without thrusters to hang in the airflow, as the steering law asks.
	if chute_open != null:
		tau += float(telemetry.get("q", 0.0)) * float(chute_open.Cd) * float(chute_open.area) * chute_deploy * L
	return { "alpha": tau / maxf(I.pitch, 1.0), "tau": tau, "I": I, "gimballed": gimballed }

## Steering torque from control surfaces in the airflow, N·m: a lone ship's flaps
## (about 25 m² each, at the ends of the body), or a falling booster's grid fins
## near its top. Both work by q, so this is zero in vacuum and on the way up.
func _aero_control(L: float) -> float:
	var q: float = float(telemetry.get("q", 0.0))
	if q <= 0.0: return 0.0
	var st = _first_attached()
	if st == null: return 0.0
	var s: Dictionary = st.spec
	if int(s.get("flaps", 0)) > 0:
		return q * 25.0 * float(s.flaps) * 0.6 * (L * 0.4)
	if int(s.get("gridFins", 0)) > 0 and float(telemetry.get("vertical", 0.0)) < 0.0:
		return q * 30.0 * float(s.gridFins) * 0.8 * (L * 0.45)
	# A lone winged stage steers on its elevons: the orbiter's two pairs, 19.5 m² a
	# side, near its tail.
	if s.get("wings") != null and _alone(st):
		return q * 39.0 * 0.5 * (L * 0.4)
	return 0.0

## Steer the +Y axis toward a world direction; returns the pointing error, rad.
## Time-optimal rest-to-rest: never command a rate that can't be stopped within the
## remaining error.
## `roll_ref`, a world direction or null, also rolls body ±X onto it (either sign:
## a booster's catch pins are symmetric); null leaves roll to the rate damping.
func point_at(dir, dt: float, pa: float, roll_ref = null) -> float:
	if dir == null or dir.length_sq() < 1e-12: return 0.0
	DQuat.nrm(_a.copy_from(dir))
	_hold.copy_from(_a); _holding = true
	var fwd := forward(_b)
	var err := DQuat.angle_between(fwd, _a)
	if dt <= 0.0: return err
	var auth := authority(pa)
	var alpha: float = auth.alpha
	if roll_ref != null and alpha > 0.0:
		# Pointing damps every axis in its deadband; the roll axis belongs to _roll_to.
		var w_roll := omega.dot(fwd)
		_roll_axis.copy_from(fwd)
		err = _point(fwd, err, alpha, auth, dt)
		omega.add_scaled_in(_roll_axis, w_roll - omega.dot(_roll_axis))
		_roll_to(roll_ref, forward(_b), alpha, dt)
		return err
	return _point(fwd, err, alpha, auth, dt)

## Roll about the thrust axis toward `ref`, time-optimally, with point_at's caps.
## Set after pointing, whose damping would otherwise take the roll rate out.
func _roll_to(ref: DVec3, fwd: DVec3, alpha: float, dt: float) -> void:
	_e.copy_from(ref).add_scaled_in(fwd, -ref.dot(fwd))
	if _e.length_sq() < 1e-10: return
	DQuat.nrm(_e)
	var bx := DQuat.rotate(_f.set_v(1.0, 0.0, 0.0), q)
	var phi := atan2(_c.cross_vectors(bx, _e).dot(fwd), bx.dot(_e))
	# Both pin directions serve: the nearer within ±90°.
	if not roll_signed:
		if phi > PI / 2.0: phi -= PI
		elif phi < -PI / 2.0: phi += PI
	var w_now := omega.dot(fwd)
	# A half-turn (the Shuttle's heads-up roll) is ±π either way: commit to the way
	# it is already turning, or the sign can flip between steps.
	if absf(phi) > PI - 0.25:
		phi = absf(phi) * (signf(w_now) if absf(w_now) > 1e-4 else 1.0)
	var w_want := signf(phi) * minf(sqrt(2.0 * alpha * absf(phi)), 0.35)
	var w_new := w_now + DQuat.jclamp(w_want - w_now, -alpha * dt, alpha * dt)
	omega.add_scaled_in(fwd, w_new - w_now)

func _point(fwd: DVec3, err: float, alpha: float, auth: Dictionary, dt: float) -> float:
	# Feed-forward: a held attitude usually turns (prograde, a pitch program), so the
	# target's own rate is measured from its last direction and the law works on the
	# rate relative to it. Without this the controller stops in its deadband, falls
	# behind, and fires every few seconds.
	# Guidance can run on several sub-intervals of one step before met advances; those
	# calls keep the last estimate instead of measuring the rate over zero time.
	if met != _prev_met:
		_w_t.set_v(0.0, 0.0, 0.0)
		if _prev_met >= 0.0 and met > _prev_met and DQuat.angle_between(_prev_dir, _a) < 0.05:
			_w_t.cross_vectors(_prev_dir, _a).scale_in(1.0 / (met - _prev_met))
		_prev_dir.copy_from(_a); _prev_met = met
	if alpha <= 0.0: return err
	omega.add_scaled_in(_w_t, -1.0)          # from here on, omega is relative
	# rotation axis
	_c.cross_vectors(fwd, _a)
	if _c.length_sq() < 1e-14:
		# exactly 180° out — any perpendicular axis will do
		_c.set_v(fwd.y, -fwd.x, 0.0)
		if _c.length_sq() < 1e-14: _c.set_v(0.0, fwd.z, -fwd.y)
	DQuat.nrm(_c)
	# Deadband: once pointed, only stop turning, so gated logic doesn't flicker.
	if err < 0.004:
		var w := omega.length()
		if w > 1e-6: omega.scale_in(maxf(0.0, 1.0 - minf(alpha * dt / w, 1.0)))
		omega.add_in(_w_t)
		return err
	var w_max := minf(sqrt(2.0 * alpha * err), 0.35)   # rad/s cap: real vehicles are slow
	# current rate about the error axis
	var w_now := omega.dot(_c)
	# Command the profile rate; the residual is corrected by the same law next
	# step, which is what makes it settle instead of ringing.
	var dw := DQuat.jclamp(w_max - w_now, -alpha * dt, alpha * dt)
	omega.add_scaled_in(_c, dw)
	# Damp any rate that is not about the error axis — this is the RCS holding
	# attitude, and it is why a spacecraft does not tumble after a slew.
	_d.copy_from(omega).add_scaled_in(_c, -omega.dot(_c))
	var damp := minf(alpha * dt, _d.length())
	if _d.length_sq() > 1e-16: omega.add_scaled_in(DQuat.nrm(_d), -damp)
	# RCS costs propellant only when no gimballed engine is lit.
	if not auth.gimballed: spend_rcs(absf(dw) * inertia().pitch, dt)
	omega.add_in(_w_t)
	return err

## Integrate the attitude by the current body rates.
func spin(dt: float) -> void:
	var w := omega.length()
	if w < 1e-9: return
	_a.copy_from(omega).scale_in(1.0 / w)
	_dq.set_from_axis_angle(_a, w * dt)
	q.premultiply(_dq).normalize_in()

## Book an RCS impulse against the tanks. Torque impulse → propellant.
func spend_rcs(angular_impulse: float, _dt: float) -> void:
	for st in stages:
		if not st.attached: continue
		var rcs = st.spec.get("rcs")
		if rcs == null or st.rcs_prop <= 0.0: continue
		var arm := diameter * 0.5 + length * 0.25
		var mdot: float = angular_impulse / maxf(arm * Rocketry.G0 * rcs.isp, 1e-6)
		st.rcs_prop = maxf(0.0, st.rcs_prop - mdot)
		return

# Staging

## Fire the next staging event; returns the dropped StageState, or null. First drop
## the lowest attached stage with nothing left to give, then light the lowest unlit
## one (the other order lights inside the interstage). `sep: 'none'` stages are never
## dropped but can still ignite. `force` drops a stage with propellant left (the
## Shuttle ET after MECO).
func stage(force := false):
	var dropped = null
	for st in stages:
		if not st.attached: continue
		var done: bool = st.spec.get("engine") == null or st.prop <= 1e-6
		# The lowest attached stage still has propellant and is lit: nothing at
		# the bottom is finished, so this event only ignites.
		if not done and st.ignited and not force: break
		if st.spec.sep == "none": break
		# Never the last stage: dropping it would leave a vessel of nothing.
		var others := false
		for o in stages:
			if o != st and o.attached: others = true
		if not others: break
		_let_go(st)
		dropped = st
		log_event(("Fairing separation — %s away" if st.spec.sep == "fairing" else "Staging — %s away") % st.spec.name + _where())
		break
	# Light the next stage only if nothing is still burning.
	var still_burning := false
	if dropped != null:
		for st in stages:
			if st.attached and st.ignited and not st.spent and st.spec.get("engine") != null and st.prop > 0.0:
				still_burning = true
				break
	for st in stages:
		if still_burning: break
		if not st.attached or st.ignited or st.spec.get("engine") == null: continue
		st.ignited = true
		log_event("Ignition — %s" % st.spec.name)
		break
	_find_stage_index()
	return dropped

# A stage leaves, and the parachute it carries with it.
func _let_go(st: StageState) -> void:
	st.attached = false; st.spent = true; st.dropped_met = met; stage_events += 1
	if chute_open != null and st.spec.get("chute") != null:
		st.chuted = true
		chute_open = null

func _find_stage_index() -> void:
	stage_index = -1
	for i in stages.size():
		if stages[i].attached:
			stage_index = i; break

## Shut down `n` engines, symmetrically: the centre first, then pairs.
func shutdown_engines(n: int = 1) -> int:
	var st = current_stage
	if st == null or st.live <= 1: return 0
	var off := mini(n, st.live - 1)
	st.live -= off
	log_event("Engine shutdown — %d of %d on %s (%d running)" % [off, st.spec.count, st.spec.name, st.live])
	return off

## Set the burning stage's engine count (Falcon 9: three for entry, one to land).
## Shutdown is reversible.
func set_engine_count(n: float) -> int:
	var st = current_stage
	if st == null or not st.spec.count: return 0
	var want := maxi(1, mini(int(n), st.spec.count))
	if want == st.live: return st.live
	log_event(("Engine relight — %d of %d on %s" % [want, st.spec.count, st.spec.name]) if want > st.live
		else ("Engine shutdown — %d of %d on %s (%d running)" % [st.live - want, st.spec.count, st.spec.name, want]))
	st.live = want
	return st.live

## Drop a specific stage by key — used by the scripted sequences (heat-shield
## jettison, backshell separation, sky-crane release).
func jettison(key: String):
	var st = null
	for s in stages:
		if s.spec.key == key and s.attached:
			st = s; break
	if st == null: return null
	_let_go(st)
	_find_stage_index()
	log_event("Separation — %s" % st.spec.name + _where())
	return st

var current_stage:
	get:
		for s in stages:
			if s.attached and s.ignited and not s.spent: return s
		return null

var next_stage:
	get:
		for s in stages:
			if s.attached and not s.ignited and s.spec.get("engine") != null: return s
		return null

## Δv remaining in everything still attached, from the rocket equation.
func delta_v_remaining(pa: float = 0.0) -> float:
	var dv := 0.0
	# Walk from the top down so each stage's payload is what is above it.
	var above := payload_mass
	var live := []
	for s in stages:
		if s.attached: live.append(s)
	for i in range(live.size() - 1, -1, -1):
		var st = live[i]
		above += st.spec.dry + st.rcs_prop
		if st.spec.get("engine") != null and st.prop > 0.0:
			var ve: float = Rocketry.G0 * (st.spec.engine.ispSL if pa > 0.0 else st.spec.engine.ispVac)
			dv += ve * log((above + st.prop) / above)
		above += st.prop
	return dv

## Spend `dv` impulsively from the attached stages, lowest first, staging each as it
## empties (a skipped flight's burns). Returns the Δv it could not pay for.
func spend_dv(dv: float) -> float:
	var rem := dv
	var guard := 0
	while rem > 0.01 and guard < 12:
		guard += 1
		var st = null
		for s in stages:
			if s.attached and s.spec.get("engine") != null and s.prop > 1e-6:
				st = s; break
		if st == null: break
		var ve: float = Rocketry.G0 * float(st.spec.engine.ispVac)
		var m0 := mass
		var take := minf(m0 * (1.0 - exp(-rem / ve)), st.prop)
		st.prop -= take
		st.ignited = true
		rem -= ve * log(m0 / (m0 - take))
		if st.prop <= 1e-6:
			st.prop = 0.0
			st.spent = true
			stage(true)
	return maxf(rem, 0.0)

# Structure
## Four ways to lose a vehicle, each against a real limit. A failure destroys the
## vessel and says which.
## The limits the airframe is held to: the vehicle's, or once a stage flies on its
## own, that stage's `soloLimits` if it has them (a ship built to fly broadside).
func limits() -> Dictionary:
	var only = null
	for st in stages:
		if not st.attached: continue
		if only != null: return vehicle.limits
		only = st
	if only != null and only.spec.get("soloLimits") != null: return only.spec.soloLimits
	return vehicle.limits

func check_structure(s: Sample, _dt: float) -> void:
	var lim: Dictionary = limits()
	if phase == PHASE.DESTROYED: return
	var sq := s.q
	var sg := s.gees
	var sa := s.alpha
	var sh := s.heat
	if sq > lim.maxQ:
		destroy("aerodynamic breakup — %s kPa exceeded the %s kPa airframe limit" % [U.fixed(sq / 1000.0, 1), U.fixed(lim.maxQ / 1000.0, 0)]); return
	if sg > lim.maxG:
		destroy("structural failure — %s g exceeded the %s g limit" % [U.fixed(sg, 1), js_num(lim.maxG)]); return
	if sq * sa > lim.qAlpha:
		destroy("loss of control — q·α of %s kPa·rad exceeded %s" % [U.fixed(sq * sa / 1000.0, 1), U.fixed(lim.qAlpha / 1000.0, 0)]); return
	var ss = shield_state()
	if ss != null and ss[0] >= ss[1]:
		destroy("heat shield burned through — %s mm of ablator receded" % U.fixed(ss[1] * 1000.0, 1)); return
	if lim.heatLoad > 0.0 and heat_load > lim.heatLoad:
		destroy("thermal failure — %s MJ/m² burned through the shield" % U.fixed(heat_load / 1e6, 0)); return
	# No shield: bare aluminium fails around 80 W/cm².
	if lim.heatLoad == 0.0 and sh > 8e5:
		destroy("burned up on entry — %s W/cm² on a vehicle with no heat shield" % U.fixed(sh / 1e4, 0)); return

func destroy(why: String) -> void:
	if phase == PHASE.DESTROYED: return
	phase = PHASE.DESTROYED
	failure = why
	throttle = 0.0
	log_event("LOSS OF VEHICLE — %s" % why)

## " · 62.1 km, 2.45 km/s" — where a staging or a cutoff happened, which is
## most of what makes one line of a flight log worth reading.
func _where() -> String:
	return " · %s km, %s km/s" % [U.fixed(altitude() / 1000.0, 1), U.fixed(v.length() / 1000.0, 2)]

## Milestones, each logged once. Max-Q and peak heating are logged once the value has
## fallen 10% (20% for heating) off its peak, reporting the peak and its T+.
func _milestones(t: Dictionary) -> void:
	if phase == PHASE.PRELAUNCH or phase == PHASE.LANDED or phase == PHASE.ROLLOUT or phase == PHASE.DESTROYED: return
	if env.atm == null: return
	var alt: float = t.alt
	if not _logged.has("mach1") and t.mach >= 1.0 and t.vertical > 0.0:
		_logged.mach1 = true
		log_event("Mach 1 — supersonic at %s km" % U.fixed(alt / 1000.0, 1))
	if not _logged.has("maxq") and max_q > 5000.0 and t.q < 0.9 * max_q:
		_logged.maxq = true
		log_event("Max-Q — %s kPa at T+%s s · %s km, Mach %s" % [U.fixed(max_q / 1000.0, 1),
			U.fixed(max_q_t, 1), U.fixed(max_q_alt / 1000.0, 1), U.fixed(max_q_mach, 2)])
	if not _logged.has("karman") and alt >= env.karman and t.vertical > 0.0:
		_logged.karman = true
		log_event("Space — through the Kármán line at %s km/s" % U.fixed(t.speed / 1000.0, 2))
	_radio(t)
	if t.heat > _peak_heat_seen:
		_peak_heat_seen = t.heat; _peak_heat_alt = alt; _peak_heat_v = t.speed
	if not _logged.has("heat") and _peak_heat_seen > 5e4 and t.heat < 0.8 * _peak_heat_seen:
		_logged.heat = true
		log_event("Peak heating — %s W/cm² at %s km, %s km/s" % [U.fixed(_peak_heat_seen / 1e4, 1),
			U.fixed(_peak_heat_alt / 1000.0, 1), U.fixed(_peak_heat_v / 1000.0, 2)])

## Radio blackout: S-band is cut off while the shock layer's equilibrium electron
## density exceeds the critical density (Ionisation). Sampled once a second of MET,
## since a shock solve is costly; telemetry carries `ne` and `blackout`.
var _radio_met := -INF
var _radio_low := 0
func _radio(t: Dictionary) -> void:
	if met - _radio_met < 1.0 and t.has("blackout"): return
	_radio_met = met
	var ne := Ionisation.shock_layer_ne(env.atm, t.alt, float(t.airspeed))
	var was: bool = telemetry.get("blackout", false)
	# Recovery at half the critical density, held for three samples, so a layer
	# hovering at it doesn't flicker.
	var out := ne > Ionisation.critical_density() * (0.5 if was else 1.0)
	_radio_low = _radio_low + 1 if (was and not out) else 0
	if was and not out and _radio_low < 3: out = true
	t.ne = ne
	t.blackout = out
	if out and not was:
		log_event("Radio blackout — %s e⁻/m³ in the shock layer, above S-band's %s" % [U.expo(ne, 1), U.expo(Ionisation.critical_density(), 1)] + _where())
	elif was and not out:
		log_event("Radio contact restored" + _where())

## Append to the event log the HUD shows, capped at 120.
func log_event(msg: String) -> void:
	events.append({ "t": met, "msg": msg })
	if events.size() > 120: events.pop_front()

## A number printed without a trailing .0 (6 → "6", 4.5 → "4.5").
static func js_num(x: float) -> String:
	if x == floor(x) and absf(x) < 1e15: return str(int(x))
	return str(x)

# Clocks
## Advance the proper-time clocks:
##   dτ/dt = √(1 − v²/c² − 2Φ/c²)
## with Φ the Newtonian potential summed over every body. The difference against a
## ground clock uses √A − √B = (A − B)/(√A + √B), avoiding cancellation.
func step_clocks(dt: float) -> void:
	var c2 := Rocketry.C_MS * Rocketry.C_MS
	# vessel: speed in the coordinate frame = parent's own speed + local v
	_a.copy_from(parent.vel).scale_in(Rocketry.AU_M / Rocketry.YR_S).add_in(to_world(v, _b))
	var v_ship2 := _a.length_sq()
	var phi_ship := potential(r)
	# ground reference: a clock on the parent's surface at the launch latitude
	var site: DVec3 = launch_site.r if launch_site != null else DQuat.set_len(_b.copy_from(r), surface_r(r))
	_c.copy_from(parent.vel).scale_in(Rocketry.AU_M / Rocketry.YR_S)
	_d.set_v(0.0, -env.rotRate, 0.0).cross_vectors(_d, site)
	var v_gnd2 := _c.add_in(to_world(_d, _d)).length_sq()
	var phi_gnd := potential(site)

	var A := maxf(1.0 - v_ship2 / c2 - 2.0 * phi_ship / c2, 1e-12)
	var B := maxf(1.0 - v_gnd2 / c2 - 2.0 * phi_gnd / c2, 1e-12)
	var rate := sqrt(A)
	met += dt * rate
	coord += dt
	# (A − B) is formed from differences of the *terms*, never of the rates.
	var dA := (v_gnd2 - v_ship2) / c2 - 2.0 * (phi_ship - phi_gnd) / c2
	clock_delta += dt * dA / (rate + sqrt(B))
	time_rate = rate

## Newtonian potential (negative, J/kg) at a parent-frame position.
func potential(rr: DVec3) -> float:
	var phi := 0.0
	to_world(rr, _f)
	for b in bodies:
		if not b.alive: continue
		_e.sub_vectors(b.pos, parent.pos).scale_in(Rocketry.AU_M).sub_in(_f)
		var br: float = b.radius if (b.radius != 0.0 and not is_nan(b.radius)) else 1e-9
		var d := maxf(_e.length(), br * Rocketry.AU_M * 0.5)
		phi -= Rocketry.GM_SUN * b.mass / d
	return phi + Rocketry.zonal_potential(env.get("zonal"), env.mu, rr) \
		+ Rocketry.tesseral_potential(env.get("tesseral"), env.mu, rr, body_angle(coord))

# Stepping

## Advance `dt` seconds; opts.rails = true asks for the conic with perturbation kicks.
## Rails only unpowered, above the sensible air and off the ground. A rails step ends
## early if the vessel stops qualifying, and returns the time it flew.
## Returns the coordinate time advanced; the guard can shorten an RK4 step.
## opts.advance_world(seconds) accepts world time before each vessel interval;
## opts.controls runs only for an interval accepting positive time.
func step(dt: float, opts: Dictionary = {}) -> float:
	var was_guarded := step_guard_hit
	step_guard_hit = false
	_sync_ground()
	if ground != null and phase != PHASE.DESTROYED:
		if ground.left(self): _new_ground()
		ground.tick(self)
	if sea != null and phase != PHASE.DESTROYED: sea.tick(self)
	if phase == PHASE.DESTROYED:
		dt = _advance_world(dt, opts)
		coord += dt
		return dt
	if phase == PHASE.LANDED and throttle <= 0.0:
		var faced := body_angle(coord)
		dt = _advance_world(dt, opts)
		if phase == PHASE.DESTROYED:
			coord += dt
			return dt
		if catch_tower != null and catch_tower.caught:
			# Hanging from the arms, which turn with the planet and ride their absorbers.
			catch_tower.step(dt, env.rotRate)
			var cst = _first_attached()
			catch_tower.held_position(CatchTower.pin_height(cst.spec), r)
			_a.set_v(0.0, -env.rotRate, 0.0).cross_vectors(_a, r)
			v.copy_from(_a)
			step_clocks(dt)
			sample(0.0)
			return dt
		# Landed: sit on the surface, turning with it. +Ω dt, not −: with ω on −Y only the
		# positive sign agrees with ω × r (see guidance.gd spin_site).
		# A locked moon turns to keep facing its primary, up to a ninth faster or slower than
		# its mean rate, which would slide the vessel over the ground at up to 0.5 m/s.
		var w: float = env.rotRate * dt if env.get("locked") == null else wrapf(body_angle(coord + dt) - faced, -PI, PI)
		var cw := cos(w)
		var sw := sin(w)
		var x := r.x
		var z := r.z
		r.set_v(x * cw - z * sw, r.y, x * sw + z * cw)
		_a.set_v(0.0, -env.rotRate, 0.0).cross_vectors(_a, r)
		v.copy_from(_a)
		_dq.set_from_axis_angle(_w1.set_v(0.0, -1.0, 0.0), w)
		q.premultiply(_dq).normalize_in()
		step_clocks(dt)
		# After the clock: the ground under her is read at the planet's angle now.
		_settle_bridle(dt)
		sample(0.0)
		return dt

	if opts.get("rails", false) and can_rail():
		var rail_r := DVec3.new()
		var rail_v := DVec3.new()
		# A failed conic must leave the world budget available to RK4.
		if Orbit.propagate(r, v, env.mu, minf(dt, rail_step()), rail_r, rail_v):
			# Kick–drift–kick (Wisdom–Holman): the parent's pull is the exact conic, and
			# everything else accel() sees (other bodies' tides, thin-air drag) kicks
			# the velocity, so a warped coast follows the same forces as a played one.
			var remaining := dt
			var elapsed := 0.0
			var guard := 0
			var kick := DVec3.new()
			while remaining > 1e-9 and guard < STEP_GUARD and can_rail():
				guard += 1
				_snap_bodies(_off0, _vel0)
				var h := _advance_world(minf(remaining, rail_step()), opts)
				if h <= 0.0: break
				if phase == PHASE.DESTROYED:
					coord += elapsed + h
					return elapsed + h
				_snap_bodies(_off1, _vel1)
				_stage_h = h
				_stage_tau = 0.0 if interpolate_stages else -1.0
				v.add_scaled_in(perturbation(r, v, kick), 0.5 * h)
				if not Orbit.propagate(r, v, env.mu, h, rail_r, rail_v):
					_stage_tau = -1.0
					phase = PHASE.DESTROYED
					coord += elapsed + h
					log_event("Analytic orbit failed after world time was accepted — flight stopped")
					return elapsed + h
				r.copy_from(rail_r); v.copy_from(rail_v)
				_stage_tau = 1.0 if interpolate_stages else -1.0
				v.add_scaled_in(perturbation(r, v, kick), 0.5 * h)
				_stage_tau = -1.0
				remaining -= h
				elapsed += h
				check_soi()
			step_guard_hit = remaining > 1e-9 and guard >= STEP_GUARD
			if remaining <= 1e-9 and not opts.get("advance_world", Callable()).is_valid(): elapsed = dt
			# On rails, hold whatever point_at last asked for (nothing integrates attitude).
			if _holding and authority(0.0).alpha > 0.0:
				_dq.set_from_unit_vectors(forward(_b), _hold)
				q.premultiply(_dq).normalize_in()
				omega.set_v(0.0, 0.0, 0.0)
			_holding = false
			step_clocks(elapsed)
			sample(elapsed)
			return elapsed

	# RK4, with the substep bounded by how fast the state is changing.
	var remaining := dt
	var elapsed := 0.0
	var guard := 0
	var s := Sample.new()
	while remaining > 1e-9 and guard < STEP_GUARD:
		guard += 1
		var h := minf(remaining, step_bound())
		# A frame's pending guidance can ignite an engine at the accepted boundary.
		if opts.get("control_may_thrust", false): h = minf(h, 0.25)
		if cutoff_in > 0.0: h = minf(h, cutoff_in)
		_snap_bodies(_off0, _vel0)
		h = _advance_world(h, opts)
		if h <= 0.0: break
		if phase == PHASE.DESTROYED:
			coord += elapsed + h
			return elapsed + h
		_snap_bodies(_off1, _vel1)
		_snapped = interpolate_stages
		if cutoff_in >= 0.0 and cutoff_in < h:
			# Commanded during this substep's controls, after its length was chosen: thrust
			# to the cutoff, then coast. Over a fraction of a second the bodies' end
			# positions stand in for their interpolation.
			_snapped = false
			if cutoff_in > 1e-9: rk4(cutoff_in, s)
			var rest := h - maxf(cutoff_in, 0.0)
			cutoff_in = -1.0
			throttle = 0.0
			if rest > 1e-9: rk4(rest, s)
		else:
			rk4(h, s)
			if cutoff_in >= 0.0: cutoff_in -= h
		remaining -= h
		elapsed += h
	step_guard_hit = remaining > 1e-9
	if not step_guard_hit and not opts.get("advance_world", Callable()).is_valid(): elapsed = dt
	step_clocks(elapsed)
	boil_off(elapsed)
	sample(elapsed, s)
	auto_jettison()
	check_soi()
	if catch_tower != null: catch_tower.step(elapsed, env.rotRate)
	contact(elapsed)
	if step_guard_hit and not was_guarded:
		log_event("Flight integrator limit — advanced %s of %s s; reduce time warp" % [U.fixed(elapsed, 3), U.fixed(dt, 3)])
	return elapsed

func _advance_world(seconds: float, opts: Dictionary) -> float:
	var advance: Callable = opts.get("advance_world", Callable())
	if advance.is_valid():
		var accepted: float = advance.call(seconds)
		if accepted < seconds - maxf(1e-9, seconds * 1e-12): step_guard_hit = true
		seconds = clampf(accepted, 0.0, seconds)
	var controls: Callable = opts.get("controls", Callable())
	if seconds > 0.0 and controls.is_valid(): controls.call(seconds)
	return seconds

# BOIL-OFF: heat leaking through a cryogenic stage's insulation boils its propellant,
# ṁ = q″·A/h_fg, vented without thrust (the S-IVB's settling vent is not modelled).
# Each tank's wetted area is its share of 85% of the stage's barrel, by the volumes
# the mixture ratio and densities give. Latent heats and densities at the normal
# boiling point (NIST); `boiloff` (W/m²) is per stage, default BOIL_FLUX.
const CRYO := {
	"LH2/LOX": {"mr": 5.5, "fuel": [70.85, 445.6e3], "ox": [1141.0, 213.1e3]},
	"CH4/LOX": {"mr": 3.6, "fuel": [422.6, 510.8e3], "ox": [1141.0, 213.1e3]},
	"RP-1/LOX": {"mr": 2.56, "fuel": [810.0, 0.0], "ox": [1141.0, 213.1e3]},
}
## An insulated tank's heat leak in Earth orbit: an order-of-magnitude estimate for
## spray-on foam (1–5 W/m² across flight reports), not a measured value for any stage.
const BOIL_FLUX := 2.0
var boil_rate := 0.0   # kg/s, the last step's

## Propellant boiled off over `dt` s by every cryogenic stage not firing, off the pad.
func boil_off(dt: float) -> void:
	boil_rate = 0.0
	if dt <= 0.0 or phase == PHASE.PRELAUNCH or phase == PHASE.DESTROYED: return
	for st in stages:
		if not st.attached or st.prop <= 0.0: continue
		var eng = st.spec.get("engine")
		if eng == null or not CRYO.has(str(eng.get("prop", ""))) or (throttle > 0.0 and lit(st)): continue
		var c: Dictionary = CRYO[str(eng.prop)]
		var vf := 1.0 / float(c.fuel[0])
		var vo := float(c.mr) / float(c.ox[0])
		var A := PI * float(st.spec.D) * float(st.spec.L) * 0.85
		var q := float(st.spec.get("boiloff", BOIL_FLUX)) * A
		var rate := q * vf / (vf + vo) / float(c.fuel[1]) if float(c.fuel[1]) > 0.0 else 0.0
		rate += q * vo / (vf + vo) / float(c.ox[1])
		var take := minf(rate * dt, st.prop)
		st.prop -= take
		boil_rate += rate

## Propellant slosh's first lateral mode in the lowest firing or settled tank: for a
## cylinder of radius R filled to h, ω² = (ξ·a/R)·tanh(ξh/R), ξ = 1.841 (Abramson,
## NASA SP-106), with a the sensed axial acceleration; and the free surface's tilt
## under the lateral part. A readout: slosh does not act on attitude here. [Hz, rad],
## or [0, NAN] unsettled.
func slosh(a_axial: float, a_lateral: float) -> Array:
	var st = _first_attached()
	if st == null or a_axial <= 1e-3: return [0.0, NAN]
	var R := float(st.spec.D) * 0.5
	var fill := clampf(st.prop / maxf(float(st.prop0), 1.0), 0.0, 1.0)
	var h := maxf(fill * float(st.spec.L) * 0.85, 0.01)
	var w2 := 1.841 * a_axial / R * tanh(1.841 * h / R)
	return [sqrt(w2) / TAU, atan2(a_lateral, a_axial)]

## Conditional separations. The fairing goes when free-molecular heating drops below
## ~1135 W/m² (usually near 110 km), so a lofted trajectory sheds it earlier.
func auto_jettison() -> void:
	for st in stages:
		var j = st.spec.get("jettisonAt")
		if j == null or not st.attached: continue
		var t := telemetry
		if j.get("heat") != null and t.get("heat") != null and t.heat < j.heat and altitude() > 60000.0:
			jettison(st.spec.key)
		elif j.get("alt") != null and altitude() > j.alt:
			jettison(st.spec.key)
		# A timed second plane (the S-II's aft interstage): seconds after the stage below left.
		elif j.get("afterBelow") != null and st.index > 0 and stages[st.index - 1].dropped_met >= 0.0 \
				and met - stages[st.index - 1].dropped_met >= float(j.afterBelow):
			jettison(st.spec.key)

## On rails: what accel() adds to the parent's point-mass pull, m/s².
func perturbation(rr: DVec3, vv: DVec3, out: DVec3) -> DVec3:
	accel(rr, vv, out)
	var r2 := rr.length_sq()
	return out.add_scaled_in(rr, env.mu / (r2 * sqrt(r2)))

## A rails substep, s: 1/32 of the local orbit, and short beside any other body's
## free-fall time at its distance, so a close lunar pass is resolved.
func rail_step() -> float:
	var R := maxf(r.length(), env.radius)
	var h: float = 2.0 * PI * sqrt(R * R * R / env.mu) / 32.0
	to_world(r, _gw)
	for b in bodies:
		if not b.alive or b == parent: continue
		var d := _g1.sub_vectors(b.pos, parent.pos).scale_in(Rocketry.AU_M).sub_in(_gw).length()
		h = minf(h, 0.02 * sqrt(d * d * d / (Rocketry.GM_SUN * b.mass)))
	return DQuat.jclamp(h, 1.0, 3600.0)

## Largest safe substep, seconds.
func step_bound() -> float:
	if phase == PHASE.ROLLOUT: return 0.05
	var alt := altitude()
	var atm = env.atm
	# In the air, move at most a fraction of a scale height per step.
	if atm != null and alt < atm.top:
		var H := Rocketry.scale_height(atm, maxf(alt, 0.0))
		var vv := maxf(v.length(), 1.0)
		return DQuat.jclamp(0.02 * H / vv, 0.004, 0.5)
	if throttle > 0.0: return 0.25
	# Ballistic: a fraction of the local orbital period.
	var R := maxf(r.length(), env.radius)
	var T: float = 2.0 * PI * sqrt(R * R * R / env.mu)
	return DQuat.jclamp(T / 900.0, 0.05, 60.0)

## One RK4 step. Each stage sees the other bodies, and the vessel's mass at the
## first stage's flow, at its own time within the step (step() snapshots both ends).
func rk4(h: float, s: Sample) -> void:
	var interp := _snapped and _off1.size() >= bodies.size()
	_snapped = false
	_stage_h = h
	_stage_tau = 0.0 if interp else -1.0
	_stage_dm = 0.0
	var r0 := _k_r0.copy_from(r)
	var v0 := _k_v0.copy_from(v)
	accel(r0, v0, _k_a1, s)
	var mdot := s.mdot
	_k_r1.copy_from(r0).add_scaled_in(v0, h / 2.0)
	_k_v1.copy_from(v0).add_scaled_in(_k_a1, h / 2.0)
	if interp: _stage_tau = 0.5
	_stage_dm = mdot * h / 2.0
	accel(_k_r1, _k_v1, _k_a2)
	_k_r2.copy_from(r0).add_scaled_in(_k_v1, h / 2.0)
	_k_v2.copy_from(v0).add_scaled_in(_k_a2, h / 2.0)
	accel(_k_r2, _k_v2, _k_a3)
	_k_r3.copy_from(r0).add_scaled_in(_k_v2, h)
	_k_v3.copy_from(v0).add_scaled_in(_k_a3, h)
	if interp: _stage_tau = 1.0
	_stage_dm = mdot * h
	accel(_k_r3, _k_v3, _k_a4)
	_stage_tau = -1.0
	_stage_dm = 0.0

	r.add_scaled_in(v0, h / 6.0).add_scaled_in(_k_v1, h / 3.0) \
		.add_scaled_in(_k_v2, h / 3.0).add_scaled_in(_k_v3, h / 6.0)
	v.add_scaled_in(_k_a1, h / 6.0).add_scaled_in(_k_a2, h / 3.0) \
		.add_scaled_in(_k_a3, h / 3.0).add_scaled_in(_k_a4, h / 6.0)

	# Propellant is spent on the same step at the reported flow (exact at fixed throttle).
	if s.mdot > 0.0: burn(s.mdot * h)
	spin(h)
	heat_load += s.heat * h
	if s.heat > peak_heat: peak_heat = s.heat
	_ablate(s.heat, h)

# ABLATION: a charring ablator rejects the radiation of its hot char, εσT⁴ with ε = 0.85
# at T_rr (1500 K, 0.24 MW/m²), and the rest of the stagnation flux recedes it at
# ṡ = q_net/(ρ·Q*), an effective heat of ablation (Q* per material in the stage's
# `heatShield`). The recession here is the stagnation point's, the deepest; the mass
# lost is the shield's area times that recession, an upper bound. Burn-through when it
# reaches the shield's thickness.
const ABLATE_T_RR := 1500.0
func _ablate(q: float, h: float) -> void:
	if q <= 0.0: return
	var q_net := q - 0.85 * 5.670374419e-8 * pow(ABLATE_T_RR, 4.0)
	if q_net <= 0.0: return
	for st in stages:
		if not st.attached or st.shield_off: continue
		var hs = st.spec.get("heatShield")
		if hs == null or not hs.get("ablator", false) or hs.get("qstar") == null: continue
		var ds := q_net / (float(hs.rho) * float(hs.qstar)) * h
		st.recession += ds
		st.ablated += ds * float(hs.rho) * float(hs.area)
		return

## The ablator's recession and thickness, m, or null without one.
func shield_state() -> Variant:
	for st in stages:
		var hs = st.spec.get("heatShield") if st.attached and not st.shield_off else null
		if hs != null and hs.get("thickness") != null: return [st.recession, float(hs.thickness)]
	return null

## One burning stage's own propellant flow, kg/s — propulsion()'s per-stage
## term. Flow is set by the vacuum rating, so no ambient pressure is needed.
func _stage_mdot(st) -> float:
	var s: Dictionary = st.spec
	if s.get("engine") == null or not lit(st): return 0.0
	var burned: float = 1.0 - st.prop / maxf(st.prop0, 1.0)
	var o: Rocketry.Thrust = photon_output(s.engine, st.live, _th1) \
		if (s.engine.get("photon", false) and s.engine.get("holdAccel", 0.0) > 0.0) \
		else Rocketry.engine_output(s.engine, st.live, 0.0, throttle, burned, _th1)
	var m: float = o.mdot
	if s.get("vacEngine") != null and st.vac_live > 0:
		m += Rocketry.engine_output(s.vacEngine, st.vac_live, 0.0, throttle, burned, _th2).mdot
	return m

## Draw `kg` from the live stages, each in proportion to its own engines' flow, and
## auto-stage when one runs dry if the plan says to.
func burn(kg: float) -> void:
	var lst := live_stages()
	var shares: Array[float] = []
	var tot := 0.0
	for st in lst:
		var m := _stage_mdot(st)
		shares.append(m); tot += m
	for i in lst.size():
		var st = lst[i]
		if st.spec.get("engine") == null or st.prop <= 0.0: continue
		if tot > 0.0 and shares[i] <= 0.0: continue
		var take := minf(st.prop, kg * (shares[i] / tot) if tot > 0.0 else kg)
		st.prop -= take
		if tot <= 0.0: kg -= take
		if st.prop <= 1e-6:
			st.spent = true
			log_event("%s — cutoff (propellant depleted)" % st.spec.name + _where())
			if auto_stage: pending_stage = true
		if tot <= 0.0 and kg <= 0.0: break

func can_rail() -> bool:
	if throttle > 0.0: return false
	if phase == PHASE.LANDED or phase == PHASE.PRELAUNCH or phase == PHASE.ROLLOUT: return false
	var atm = env.atm
	if atm != null and altitude() < atm.top: return false
	if chute_open != null: return false
	return true

## A body's primary: the smallest Hill sphere it is inside, r_Hill = d·(m/3M)^⅓,
## else the dominant mass. Not "strongest pull": the Sun pulls the Moon twice as hard
## as the Earth does. Getting it wrong puts the Moon's SOI at 129 000 km around an
## Earth inside it, and the handover oscillates.
func primary_of(body: Body):
	return _primary_map().get(body)

func _primary_map() -> Dictionary:
	var ordered: Array=bodies.filter(func(b):return b.alive)
	ordered.sort_custom(func(a,b):return a.mass>b.mass)
	var parents: Dictionary={};var hills: Dictionary={}
	if ordered.is_empty():return parents
	var root: Body=ordered[0]
	parents[root]=null;hills[root]=INF
	# Resolve heavier bodies first, so every candidate's Hill sphere is measured
	# about its own primary. A Galilean moon's solar Hill sphere would incorrectly
	# enclose its neighbours and inflate their encounter regions by orders of magnitude.
	for body: Body in ordered.slice(1):
		var best: Body=root;var best_hill:=INF
		for candidate: Body in parents:
			if candidate==root or candidate.mass<=body.mass:continue
			var hill: float=hills[candidate]
			if hill<best_hill and body.pos.distance_to(candidate.pos)*Rocketry.AU_M<hill:
				best=candidate;best_hill=hill
		parents[body]=best
		hills[body]=body.pos.distance_to(best.pos)*Rocketry.AU_M*U.cbrt(body.mass/(3.0*best.mass))
	return parents

## SOI radius of `body` about its own primary, in metres.
func soi_of(body: Body) -> float:
	return _soi_in(body,_primary_map())

func _soi_in(body: Body,parents: Dictionary) -> float:
	var p = parents.get(body)
	if p == null: return INF
	return Orbit.sphere_of_influence(body.pos.distance_to(p.pos) * Rocketry.AU_M, body.mass, p.mass)

## Patched-conic handover: left the parent's SOI, or entered a smaller nested one
## (the smallest enclosing wins).
func check_soi() -> void:
	if bodies.is_empty(): return
	var R := r.length()

	# entering: the deepest SOI that contains us and is not the parent's own
	var best = null
	var best_soi := INF
	var parents:=_primary_map()
	for b in bodies:
		if b == parent or not b.alive: continue
		var soi := _soi_in(b,parents)
		if not is_finite(soi): continue
		body_offset(b, _a)
		if r.distance_to(_a) < soi and soi < best_soi:
			best = b; best_soi = soi
	# leaving: outside the parent's own SOI
	var own := _soi_in(parent,parents)
	if R > own:
		var up = parents.get(parent)
		# Only climb out if the parent above isn't itself a smaller, closer option.
		if up != null and not (best != null and best_soi < own):
			rebase(up)
			return
	if best != null and best_soi < own:
		rebase(best)

## Rebase onto a new parent, offsetting position and velocity in orrery axes and
## turning everything kept in the frame onto the new parent's pole.
func rebase(body: Body) -> void:
	if body == parent: return
	_a.sub_vectors(parent.pos, body.pos).scale_in(Rocketry.AU_M)
	_b.sub_vectors(parent.vel, body.vel).scale_in(Rocketry.AU_M / Rocketry.YR_S)
	to_world(r, r).add_in(_a); to_world(v, v).add_in(_b)
	var old := parent.name
	var old_frame := frame.clone()
	set_parent(body, bodies)
	to_local(r, r); to_local(v, v)
	# turn = new local ← old local
	var turn := _unframe.clone().multiply(old_frame)
	if 1.0 - absf(turn.w) > 1e-15:
		q.premultiply(turn).normalize_in()
		for d: DVec3 in [omega, _hold, _prev_dir, _w_t, _roll_axis]: DQuat.rotate(d, turn)
		if rolling != null: DQuat.rotate(rolling.heading, turn)
		if on_rebase.is_valid(): on_rebase.call(turn)
	log_event("Sphere of influence — %s → %s" % [old, body.name])

## Ground contact: a landing if the legs are down and vertical speed is within the
## gear rating, otherwise a crash.
func contact(dt: float) -> void:
	if phase == PHASE.ROLLOUT:
		_roll(dt)
		return
	var alt := height_above_ground()
	# Off the stack, a geared stage touches down on its wheels (contact_altitude).
	var gear_off := 0.0
	if phase != PHASE.PRELAUNCH:
		gear_off = contact_altitude() - alt
		alt += gear_off
	# Held down on the mount: before the airborne branch, since the integrator moves
	# the vehicle a few cm before contact() runs.
	if phase == PHASE.PRELAUNCH and held_down:
		DQuat.set_len(r, ground_r(r))
		_c.set_v(0.0, -env.rotRate, 0.0).cross_vectors(_c, r)
		v.copy_from(_c)
		return
	if catch_tower != null and phase != PHASE.LANDED and phase != PHASE.PRELAUNCH:
		var outcome: String = catch_tower.contact(self)
		if outcome == "caught":
			throttle = 0.0
			omega.set_v(0.0, 0.0, 0.0)
			phase = PHASE.LANDED
			up_now(_a)
			ground_velocity(r, v, _vrel)
			var vv := _vrel.dot(_a)
			var vh := _b.copy_from(_vrel).add_scaled_in(_a, -vv).length()
			landed_at = { "met": met, "vVert": vv, "vHoriz": vh, "caught": true }
			log_event("Caught by the tower — %s m/s vertical, %s m/s lateral" % [U.fixed(absf(vv), 2), U.fixed(vh, 2)])
			return
		if outcome != "":
			destroy(outcome)
			return
	# A vehicle built to float goes to the sea's own physics a few metres up; it is held there afterwards.
	if sea != null and sea.adopted and sea.floater == null and phase != PHASE.PRELAUNCH and alt < SurfaceSea.HANDOFF:
		var first = _first_attached()
		sea.take(self, float(first.spec.L) if first != null else 0.0)
		phase = PHASE.LANDED
		throttle = 0.0
		landed_at = { "met": met, "vVert": v.dot(DQuat.nrm(_a.copy_from(r))), "vHoriz": 0.0, "afloat": true }
	if afloat() or flown:
		DQuat.set_len(r, ground_r(r) if flown else surface_r(r))
		_c.set_v(0.0, -env.rotRate, 0.0).cross_vectors(_c, r)
		v.copy_from(_c)
		omega.set_v(0.0, 0.0, 0.0)
		return
	if alt > 0.0:
		# Liftoff is detected here: at TWR 1.4 the vehicle is off the pad in one step.
		if phase == PHASE.PRELAUNCH:
			phase = PHASE.ASCENT; t0 = met; log_event("Liftoff")
		return
	var up := DQuat.nrm(_a.copy_from(r))
	ground_velocity(r, v, _vrel)
	var v_vert := v.dot(up)
	if phase == PHASE.PRELAUNCH:
		# held down on the pad until thrust exceeds weight
		DQuat.set_len(r, ground_r(r))
		var w: float = mass * env.gSurf
		var s := Sample.new()
		accel(r, v, _b, s)
		# Hold-downs release once thrust exceeds weight, so a failed spin-up is a scrub.
		if s.thrust > w and not held_down:
			phase = PHASE.ASCENT; log_event("Liftoff"); t0 = met
		else:
			_c.set_v(0.0, -env.rotRate, 0.0).cross_vectors(_c, r); v.copy_from(_c)
		return
	# Gear rating is per vehicle (Apollo 3 m/s; Falcon 9 about twice that).
	var geared = null
	for s2 in stages:
		if s2.attached and s2.spec.get("legs", 0):
			geared = s2; break
	var legs := geared != null
	var rate: Dictionary = geared.spec.gear if (geared != null and geared.spec.get("gear") != null) else { "vVert": 3.0, "vHoriz": 1.2 }
	# Lateral speed against the ground (240 m/s of difference at Mars's equator).
	var v_horiz := _b.copy_from(_vrel).add_scaled_in(up, -_vrel.dot(up)).length()
	var limit_v: float = rate.vVert if legs else 1.0
	var limit_h: float = rate.vHoriz if legs else 0.5
	if v_vert < -limit_v or v_horiz > limit_h * 3.0:
		destroy("impact at %s m/s vertical, %s m/s lateral — gear rated to %s m/s" % [U.fixed(absf(v_vert), 1), U.fixed(v_horiz, 1), js_num(limit_v)])
		return
	if geared != null and geared.spec.get("rollout") != null and phase != PHASE.LANDED and v_horiz > 1.0:
		_touchdown_roll(geared, up, v_vert, v_horiz)
		return
	DQuat.set_len(r, ground_r(r) - gear_off)
	_c.set_v(0.0, -env.rotRate, 0.0).cross_vectors(_c, r)
	v.copy_from(_c)
	omega.set_v(0.0, 0.0, 0.0)
	if phase != PHASE.LANDED:
		phase = PHASE.LANDED
		landed_at = { "met": met, "vVert": v_vert, "vHoriz": v_horiz, "bridle": bridle }
		log_event("Touchdown — %s m/s vertical, %s m/s lateral" % [U.fixed(absf(v_vert), 2), U.fixed(v_horiz, 2)])

## Main-gear touchdown of a stage with `rollout` data: the rollout starts, down the
## runway along the ground track, at the pitch it touched down with.
func _touchdown_roll(st, up: DVec3, v_vert: float, v_horiz: float) -> void:
	phase = PHASE.ROLLOUT
	landed_at = { "met": met, "vVert": v_vert, "vHoriz": v_horiz, "vAir": airspeed(r, v, _vrel).length() }
	log_event("Main gear touchdown — %s m/s sink, %s m/s" % [U.fixed(absf(v_vert), 2), U.fixed(v_horiz, 1)])
	var rs := Rollout.new()
	rs.spec = st.spec.rollout
	ground_velocity(r, v, _vrel)
	DQuat.nrm(rs.heading.copy_from(_vrel).add_scaled_in(up, -_vrel.dot(up)))
	rs.theta = asin(clampf(forward(_e).dot(up), -1.0, 1.0))
	rs.theta_td = rs.theta
	var gp: Array = st.spec.gear.point
	var gn: Array = st.spec.gear.nose
	var dy := float(gn[1]) - float(gp[1])
	var dz := float(gn[2]) - float(gp[2])
	rs.theta_3pt = -atan2(dz, dy)
	rs.nose_arm = sqrt(dy * dy + dz * dz)
	# Static moments about the c.g. split the push between the main and nose wheels.
	rs.main_share = (float(gn[1]) - float(rs.spec.cgY)) / dy
	rolling = rs
	omega.set_v(0.0, 0.0, 0.0)
	_roll(0.0)

## One step of the rollout after the integrator has moved the vehicle: flight control's
## pitch rate about the main wheels until the nose wheels are down; the main wheels
## kept on the runway, with no speed into it or sideways (the tyres' side force); the
## drag chute's inflation; and wheel stop.
func _roll(dt: float) -> void:
	var rs := rolling
	var up := DQuat.nrm(_w1.copy_from(r))
	DQuat.apply_axis_angle(rs.heading, _w2.set_v(0.0, -1.0, 0.0), env.rotRate * dt)
	DQuat.nrm(rs.heading.add_scaled_in(up, -rs.heading.dot(up)))
	rs.t += dt
	var ramp := deg_to_rad(float(rs.spec.pitchAccel)) * dt
	rs.rate += clampf(rs.rate_cmd - rs.rate, -ramp, ramp)
	rs.theta += rs.rate * dt
	if not rs.nose and rs.theta <= rs.theta_3pt:
		rs.nose = true
		var gs := ground_velocity(r, v, _vrel).length()
		var eas := airspeed(r, v, _vrel).length() * sqrt(Rocketry.density(env.atm, maxf(altitude(), 0.0)) / 1.225)
		rs.ngtd = { "eas": eas, "gs": gs, "sink": -rs.rate * rs.nose_arm, "x": rs.x, "t": rs.t }
		log_event("Nose gear touchdown — %s KEAS, %s m/s sink, %s m from main-gear touchdown" % [
			U.fixed(eas / 0.514444, 0), U.fixed(-rs.rate * rs.nose_arm, 2), U.fixed(rs.x, 0)])
	if rs.nose:
		rs.theta = rs.theta_3pt; rs.rate = 0.0; rs.rate_cmd = 0.0
	# Down the runway at that pitch, wings level: body +Y forward, +Z the top, +X = Y × Z.
	var ct := cos(rs.theta)
	var stt := sin(rs.theta)
	var fwd := _w2.copy_from(rs.heading).scale_in(ct).add_scaled_in(up, stt)
	var top := _w3.copy_from(rs.heading).scale_in(-stt).add_scaled_in(up, ct)
	var side := _e.cross_vectors(fwd, top)
	q.set_from_basis_columns(side, fwd, top).normalize_in()
	omega.set_v(0.0, 0.0, 0.0)
	var h := contact_altitude()
	if h < 0.0: r.add_scaled_in(up, -h)
	ground_velocity(r, v, _vrel)
	var vn := _vrel.dot(up)
	if h < 0.01 and vn < 0.0: _vrel.add_scaled_in(up, -vn)
	_vrel.add_scaled_in(side, -_vrel.dot(side))
	_c.set_v(0.0, -env.rotRate, 0.0).cross_vectors(_c, r)
	v.copy_from(_c).add_in(_vrel)
	var u := _vrel.dot(rs.heading)
	rs.x += u * dt
	if rs.chute_t >= 0.0 and not rs.chute_gone:
		rs.chute_t += dt
		chute_deploy = drag_chute_area(rs.chute_t, _first_attached().spec.dragChute)
	if u < 0.3:
		v.copy_from(_c)
		phase = PHASE.LANDED
		rs.stop = { "x": rs.x, "t": rs.t }
		log_event("Wheel stop — %s m (%s ft) from main-gear touchdown, %s s" % [
			U.fixed(rs.x, 0), U.fixed(rs.x / 0.3048, 0), U.fixed(rs.t, 0)])

## Fire the drag chute's mortar during the rollout; false without one, or a second time.
func deploy_drag_chute() -> bool:
	var st = _first_attached()
	if rolling == null or rolling.chute_t >= 0.0 or st == null or st.spec.get("dragChute") == null: return false
	var dc: Dictionary = st.spec.dragChute
	rolling.chute_t = 0.0
	chute_open = { "Cd": float(dc.Cd) * float(dc.wake), "area": PI * float(dc.D0) * float(dc.D0) / 4.0 }
	chute_deploy = 0.0
	log_event("Drag chute deploy — %s KEAS" % U.fixed(sqrt(2.0 * float(telemetry.get("q", 0.0)) / 1.225) / 0.514444, 0))
	return true

func jettison_drag_chute() -> void:
	if rolling == null or rolling.chute_t < 0.0 or rolling.chute_gone: return
	rolling.chute_gone = true
	rolling.chute_gone_met = met
	chute_open = null
	chute_deploy = 0.0
	log_event("Drag chute jettison — %s kt ground speed" % U.fixed(ground_velocity(r, v, _vrel).length() / 0.514444, 0))

## The drag chute's share of its full drag area `t` s after the deploy command: nothing
## until the mortar, out and reefed by `reefed`, full a `fill` after the disreef.
static func drag_chute_area(t: float, dc: Dictionary) -> float:
	if t < float(dc.reefed):
		return float(dc.reef) * smoothstep(float(dc.mortar), float(dc.reefed), t)
	return lerpf(float(dc.reef), 1.0, smoothstep(float(dc.disreef), float(dc.disreef) + float(dc.fill), t))

# Telemetry
## Refresh `telemetry` (and the records) from the current state. `s` is the
## last integration sample, or null to take a fresh one. Returns telemetry.
func sample(dt: float, s: Sample = null) -> Dictionary:
	if s == null:
		s = Sample.new()
		accel(r, v, _b, s)
	var m := maxf(mass, 1.0)
	var alt := altitude()
	airspeed(r, v, _vrel)
	# g-load is what an accelerometer reads: every force EXCEPT gravity, which
	# is why a coasting vessel reads zero however hard it is falling.
	var a_net: float = absf(s.thrust - s.drag - s.wheel) / m
	var fwd := forward(_e)
	var va := _vrel.length()
	# Angle of attack is unsigned: entry vehicles fly heat shield first, α ≈ 180° signed.
	var alpha := acos(DQuat.jclamp(absf(fwd.dot(_vrel)) / va, 0.0, 1.0)) if va > 1.0 else 0.0
	var el := Orbit.elements(r, v, Rocketry.effective_mu(env.get("zonal"), env.mu, r, v))
	if s.q > max_q:
		max_q = s.q; max_q_t = met - t0; max_q_alt = alt; max_q_mach = s.mach
	if s.mach > max_mach: max_mach = s.mach
	if a_net / Rocketry.G0 > max_g: max_g = a_net / Rocketry.G0
	if s.thrust > 0.0 and dt > 0.0:
		var sp := v.length()
		var vh := DQuat.nrm(_c.copy_from(v)) if sp > 1e-3 else fwd
		var g := gravity(r, _d)
		var tm := s.thrust / m
		dv_ideal += tm * dt
		loss_gravity += -g.dot(vh) * dt
		loss_steering += tm * (1.0 - DQuat.jclamp(fwd.dot(vh), -1.0, 1.0)) * dt
		loss_drag += s.drag / m * dt
	if launch_site != null:
		var site_r: DVec3 = site_at(coord, launch_site.r)
		# great-circle distance from the pad, along the surface
		var ang := DQuat.angle_between(site_r, r)
		downrange = ang * env.radius
	var t := telemetry
	t.alt = alt; t.altKm = alt / 1000.0
	t.speed = v.length(); t.airspeed = va
	t.vertical = v.dot(DQuat.nrm(_a.copy_from(r)))
	t.horizontal = sqrt(maxf(t.speed * t.speed - t.vertical * t.vertical, 0.0))
	t.q = s.q; t.mach = s.mach; t.drag = s.drag; t.heat = s.heat
	t.thrust = s.thrust; t.isp = s.isp; t.mdot = s.mdot
	t.wheel = s.wheel; t.normal = s.normal; t.radiation = s.radiation
	t.dvIdeal = dv_ideal; t.lossGravity = loss_gravity; t.lossSteering = loss_steering; t.lossDrag = loss_drag
	t.boiloff = boil_rate
	var shs = shield_state()
	t.recession = shs[0] if shs != null else 0.0
	# The sensed acceleration along and across the body axis (gravity is not felt).
	_c.set_v(0.0, 0.0, 0.0)
	if s.thrust > 0.0: _c.add_scaled_in(fwd, s.thrust / m)
	if s.drag > 0.0 and va > 1.0: _c.add_scaled_in(_vrel, -s.drag / (m * va))
	var ax := _c.dot(fwd)
	var sl := slosh(ax, _c.add_scaled_in(fwd, -ax).length())
	t.sloshHz = sl[0]; t.sloshTilt = sl[1]
	t.plume = s.plume; t.engines = s.engines
	t.mass = m; t.gees = a_net / Rocketry.G0; t.alpha = alpha
	var rl2 := r.length_sq()
	t.twr = s.thrust / (m * env.mu / (rl2 if rl2 != 0.0 else 1.0))
	t.el = el
	t.apo = el.ra - env.radius; t.peri = el.rp - env.radius
	t.period = el.period; t.ecc = el.e; t.inc = el.inc * 180.0 / PI
	t.pressure = s.pa
	t.dv = delta_v_remaining(s.pa)
	t.downrange = downrange
	t.gSurf = env.mu / (rl2 if rl2 != 0.0 else 1.0)
	t.centrifuge = Centrifuge.telemetry(stages,met)
	# The gate the structure checks are made against.
	s.gees = t.gees; s.alpha = alpha
	if dt > 0.0: check_structure(s, dt)
	if dt > 0.0: _milestones(t)
	if pending_stage:
		pending_stage = false
		stage()
	return t
