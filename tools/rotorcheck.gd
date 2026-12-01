extends SceneTree

# The rotorcraft, headless: rotors against momentum theory and the flown record, and the flight software
# flying Ingenuity on Mars and Dragonfly on Titan over planes. docs/physics/rotorcraft.md#what-tests-it.
# Run: python3 tools/check.py --only rotorcheck

var checks := 0
var failures := 0

func ok(name: String, pass_: bool, detail: String) -> void:
	checks += 1
	if not pass_: failures += 1
	print("ROTORCHECK %s %s: %s" % ["ok" if pass_ else "FAIL", name, detail])

func note(name: String, detail: String) -> void:
	print("ROTORCHECK note %s: %s" % [name, detail])

func _init() -> void:
	_mars()
	_titan()
	_earth()
	_fly(Rotorcraft.INGENUITY, 3.71, 0.0165, 230.0, "Ingenuity on Mars")
	_fly(Rotorcraft.DRAGONFLY, 1.352, 5.4, 194.0, "Dragonfly on Titan")
	_fly(Rotorcraft.QUADCOPTER, 9.80665, 1.225, 340.3, "the quadcopter at sea level")
	print("ROTORCHECK DONE checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)

# Ingenuity's air: about 1.5% of Earth's at Jezero during its flights (NASA's "less than 1 percent as dense" is the
# datum's average; Jezero is 2.6 km under it). An input here.
const JEZERO_RHO := 0.0165

func _mars() -> void:
	var c := Rotorcraft.new(Rover.PlaneGround.new(), 3.71, JEZERO_RHO, 230.0, Rotorcraft.INGENUITY)
	var weight := 1.8 * 3.71
	var p := c.hover_power(weight)
	var rotor_area := PI * 0.605 * 0.605
	# Leishman & Syal's 1.28 is over two rotors each alone in the air with half the weight.
	var alone := pow(weight * 0.5, 1.5) / sqrt(2.0 * JEZERO_RHO * rotor_area)
	var induced := 0.0
	for r in c.rotors:
		var tip := r.omega * 0.605
		induced += r.power - 0.148 * 0.035 / 8.0 * JEZERO_RHO * rotor_area * tip * tip * tip
	ok("Ingenuity's induced power is 1.15 × 1.28 of two rotors' alone", absf(induced / (1.15 * 1.28 * 2.0 * alone) - 1.0) < 0.005,
		"%s W against %s W" % [U.fixed(induced, 1), U.fixed(1.15 * 1.28 * 2.0 * alone, 1)])
	_energy(Rotorcraft.INGENUITY, 3.71, JEZERO_RHO, 230.0, "Ingenuity")
	_energy(Rotorcraft.DRAGONFLY, 1.352, 5.4, 194.0, "Dragonfly")
	var elec := p / 0.75 + 30.0
	ok("Ingenuity hovers on the power it flew on", elec > 200.0 and elec < 500.0,
		"%s W at the battery (%s W at the shafts), collective %s°; NASA: about 350 W in flight" % [U.fixed(elec, 0), U.fixed(p, 0),
		U.fixed(rad_to_deg(c.rotors[0].theta), 1)])
	ok("its tips run near Mach 0.7", absf(c.tip_mach() - 0.7) < 0.05, "Mach %s at 2537 rpm" % U.fixed(c.tip_mach(), 2))
	# The most it can lift: collective at its stop.
	var lift := 0.0
	for m in range(10, 120):
		c.hover_power(m * 0.1 * 3.71)
		var sat := false
		for r in c.rotors: sat = sat or r.saturated
		if sat: break
		lift = m * 0.1
	note("Ingenuity's ceiling", "it can hover %s kg at Jezero's density, its collective at the stop" % U.fixed(lift, 1))

func _titan() -> void:
	var c := Rotorcraft.new(Rover.PlaneGround.new(), 1.352, 5.4, 194.0, Rotorcraft.DRAGONFLY)
	var weight := 875.0 * 1.352
	var p := c.hover_power(weight)
	# Lorenz et al. 2018: a 420 kg concept at about 10 m/s needs a little over 2 kW. The same rotors and air,
	# the concept's weight, in forward flight at 10 m/s: the induced power falls as the disc meets new air.
	var light := Rotorcraft.new(Rover.PlaneGround.new(), 1.352, 5.4, 194.0, Rotorcraft.DRAGONFLY)
	# Leaning into its drag, the air meets the shaft at v sin(lean).
	var drag := 0.5 * 5.4 * 0.8 * 100.0
	var lean := atan(drag / (420.0 * 1.352))
	for pp in 4: light._pair_state(pp, sqrt(pow(420.0 * 1.352, 2.0) + drag * drag) / 4.0, 0.0, 10.0 * sin(lean), 10.0 * cos(lean))
	var cruise := 0.0
	for r in light.rotors: cruise += r.power
	note("a 420 kg Dragonfly at 10 m/s", "%s kW at the shafts; Lorenz et al. 2018: a little over 2 kW" % U.fixed(cruise / 1000.0, 2))
	var area := 4.0 * PI * 0.675 * 0.675
	var ideal := pow(weight, 1.5) / sqrt(2.0 * 5.4 * area)
	note("Dragonfly hovering", "%s kW at the shafts, %s rpm; ideal %s kW on its four discs" % [U.fixed(p / 1000.0, 2),
		U.fixed(c.rotors[0].omega * 60.0 / TAU, 0), U.fixed(ideal / 1000.0, 2)])
	# A rotor's figure of merit, ideal over actual power, is 0.5–0.75 (Leishman); against two rotors' thrust on one disc
	# a coaxial pair's is up to √2/1.28 more, as the lower one draws air of its own.
	var fm := ideal / p
	var again := c.hover_power(weight)
	ok("and the same power asked again", absf(again / p - 1.0) < 1e-9, "%s and %s W" % [U.fixed(p, 1), U.fixed(again, 1)])
	var vi := sqrt(weight / (2.0 * 5.4 * area))
	ok("its discs' inflow is momentum theory's", absf(c.rotors[0].lam * c.rotors[0].omega * 0.675 / vi - 1.0) < 0.001,
		"%s against %s m/s" % [U.fixed(c.rotors[0].lam * c.rotors[0].omega * 0.675, 3), U.fixed(vi, 3)])
	ok("Dragonfly hovers within its rotors' limits on Titan", not c.rotors.any(func(r): return r.saturated) and fm > 0.5 and fm < 1.1 * sqrt(2.0) / 1.28,
		"%s kW, figure of merit %s, tip Mach %s" % [U.fixed(p / 1000.0, 2), U.fixed(fm, 2), U.fixed(c.tip_mach(), 2)])

# The quadcopter in sea-level air (the standard atmosphere's 1.225 kg/m³ and 340.3 m/s), against what DJI states for
# its class.
const SEA_RHO := 1.225
const SEA_G := 9.80665

func _earth() -> void:
	var q := Rotorcraft.QUADCOPTER
	var c := Rotorcraft.new(Rover.PlaneGround.new(), SEA_G, SEA_RHO, 340.3, q)
	var weight := float(q.mass) * SEA_G
	var p := c.hover_power(weight)
	var elec := p / float(q.efficiency) + float(q.avionics)
	var minutes := float(q.battery_wh) * 60.0 / elec
	ok("the quadcopter hovers about as long as DJI's 30 minutes", absf(minutes / 30.0 - 1.0) < 0.2,
		"%s W at the battery (%s W at the shafts), %s min on its 89.2 Wh, at %s rpm" % [U.fixed(elec, 0), U.fixed(p, 0), U.fixed(minutes, 1),
		U.fixed(c.rotors[0].omega * 60.0 / TAU, 0)])
	# A single rotor's figure of merit, ideal over actual power, is 0.5–0.75 (Leishman).
	var ideal := 4.0 * pow(weight / 4.0, 1.5) / sqrt(2.0 * SEA_RHO * PI * pow(float(q.radius), 2.0))
	ok("its propellers' figure of merit is a rotor's", ideal / p > 0.5 and ideal / p < 0.75,
		"%s, tip Mach %s" % [U.fixed(ideal / p, 2), U.fixed(c.tip_mach(), 2)])
	_energy(q, SEA_G, SEA_RHO, 340.3, "the quadcopter")
	# Its rotors have no partners, so it yaws by moving thrust between those that spin each way. A right turn wants
	# the body turned clockwise from above, the reaction of the anticlockwise rotors (spin +1): they carry more.
	var f := Rotorcraft.new(Rover.PlaneGround.new(), SEA_G, SEA_RHO, 340.3, q)
	f.place(0.0, 0.0, 0.0)
	f.armed = true
	f.cmd_climb = 1.0
	f.advance(3.0)
	f.cmd_climb = 0.0
	f.advance(8.0)
	f.cmd_yaw = 1.0
	f.advance(8.3)
	var anti := 0.0
	var clock := 0.0
	for r in f.rotors:
		if r.spin > 0.0: anti += r.thrust
		else: clock += r.thrust
	ok("turning right, its anticlockwise rotors carry more thrust", anti > 1.2 * clock,
		"%s N against %s N" % [U.fixed(anti, 2), U.fixed(clock, 2)])
	ok("and all four still carry its weight", absf((anti + clock) / weight - 1.0) < 0.03,
		"%s of it" % U.fixed((anti + clock) / weight, 3))
	# Its forward vision sees a rise coming: it holds its height over the highest ground ahead and climbs at the rate
	# its speed meets the slope, so it neither slows for the rise nor sinks toward it.
	var rise := Rover.PlaneGround.new(deg_to_rad(10.0), 0.0)
	var r := Rotorcraft.new(rise, SEA_G, SEA_RHO, 340.3, q)
	r.place(0.0, 0.0, 0.0)
	r.armed = true
	r.cmd_climb = 1.0
	r.advance(1.0)
	r.cmd_climb = 0.0
	r.advance(4.0)
	var hold := r.hold_agl
	r.cmd_fwd = 1.0
	var low := INF
	for i in 20:
		r.advance(5.0 + i + 1)
		if i >= 8: low = minf(low, r.pos.y - rise.height(-r.pos.x, r.pos.z))
	var speed := Vector2(r.vel.x, r.vel.z).length()
	ok("the quadcopter flies up a 10° rise at its top speed, no lower than it was", speed > 0.85 * float(q.v_max) and low > hold - 0.3,
		"%s m/s, %s m over the ground at the lowest, held at %s m" % [U.fixed(speed, 1), U.fixed(low, 2), U.fixed(hold, 2)])
	_yaw_shares(q)
	_drop_beyond_rise(q)

# Yawing while it pitches and rolls: the shares that yaw it move the same thrust on alike-spinning diagonals, so the
# total and both moments are the ones asked for; even with the yaw asked past what the least loaded rotor can give.
func _yaw_shares(q: Dictionary) -> void:
	var c := Rotorcraft.new(Rover.PlaneGround.new(), SEA_G, SEA_RHO, 340.3, q)
	var per := PackedFloat64Array([3.0, 4.5, 2.0, 5.5])
	var moments := func(t: PackedFloat64Array) -> Vector3:
		var m := Vector3.ZERO
		for p in t.size():
			var at := Vector3.ZERO
			var n := 0
			for r in c.rotors:
				if r.pair == p: at += r.at; n += 1
			at /= maxf(n, 1)
			m += Vector3(t[p] * at.z, t[p], t[p] * at.x)
		return m
	var want: Vector3 = moments.call(per)
	for k in [0.2, 0.4]:
		var ks := PackedFloat64Array()
		for p in per.size(): ks.append(-(c.rotors.filter(func(r): return r.pair == p)[0] as Rotorcraft.Rotor).spin * k)
		var got: PackedFloat64Array = c.lone_shares(per, ks)
		var m: Vector3 = moments.call(got)
		var moved := 0.0
		var least := INF
		for p in per.size():
			moved = maxf(moved, absf(got[p] - per[p]))
			least = minf(least, got[p])
		ok("yawing at split %s it keeps its total, roll and pitch" % k, m.is_equal_approx(want) and moved > 0.1 and least >= 0.0,
			"total %s against %s, moments %s against %s; %s N moved" % [U.fixed(m.y, 3), U.fixed(want.y, 3), str(Vector2(m.x, m.z)), str(Vector2(want.x, want.z)), U.fixed(moved, 2)])

# A rise near and a drop beyond it: the rise sets the clearance and the rate, and the drop cannot pull it down onto it.
class DropBeyondRise:
	var at := 0.0
	func height(_e: float, n: float) -> float:
		var ahead := n - at
		if ahead < 1.0: return 0.0
		if ahead < 12.0: return 4.0
		if ahead < 22.0: return 0.0
		return -30.0

func _drop_beyond_rise(q: Dictionary) -> void:
	var g := DropBeyondRise.new()
	var c := Rotorcraft.new(g, SEA_G, SEA_RHO, 340.3, q)
	c.pos = DVec3.new(0.0, 5.0, 0.0)
	var seen := c.seen_ahead(0.0, Vector2(0.0, 10.0))
	ok("the quadcopter climbs for a rise ahead though the ground drops beyond it", seen.x < 1.5 and seen.y > 0.0,
		"%s m clear of the rise, %s m/s" % [U.fixed(seen.x, 2), U.fixed(seen.y, 2)])
	var down := Rotorcraft.new(Rover.PlaneGround.new(deg_to_rad(-10.0), 0.0), SEA_G, SEA_RHO, 340.3, q)
	down.pos = DVec3.new(0.0, 5.0, 0.0)
	var follow := down.seen_ahead(0.0, Vector2(0.0, 10.0))
	ok("and follows ground falling away with nothing in the way", follow.y < -1.0,
		"%s m/s at 10 m/s down a 10° slope" % U.fixed(follow.y, 2))

# What the rotors do costs at least the work they do: climbing more than hovering by the weight raised, cruising at
# least what the drag takes, as flown.
func _energy(spec: Dictionary, g: float, rho: float, a: float, label: String) -> void:
	var c := Rotorcraft.new(Rover.PlaneGround.new(), g, rho, a, spec)
	c.place(0.0, 0.0, 0.0)
	c.armed = true
	c.cmd_climb = 1.0
	c.advance(8.0)
	c.cmd_climb = 0.0
	c.advance(20.0)
	var shafts := func() -> float:
		var p := 0.0
		for r in c.rotors: p += r.power
		return p
	var hover: float = shafts.call()
	c.cmd_climb = 1.0
	c.advance(26.0)
	var climb: float = shafts.call()
	var rate := c.vel.y
	c.cmd_climb = 0.0
	c.cmd_fwd = 1.0
	c.advance(90.0)
	var cruise: float = shafts.call()
	var v := c.vel.length()
	var drag := 0.5 * rho * float(spec.cda) * v * v * v
	ok("%s pays to climb" % label, climb - hover > 0.3 * float(spec.mass) * g * rate and climb - hover < 1.6 * float(spec.mass) * g * rate,
		"%s W hovering, %s W climbing at %s m/s; the weight raised is %s W" % [U.fixed(hover, 0), U.fixed(climb, 0), U.fixed(rate, 2), U.fixed(float(spec.mass) * g * rate, 0)])
	ok("%s pays its drag" % label, cruise > 1.05 * drag, "%s W at %s m/s, of which drag takes %s W" % [U.fixed(cruise, 0), U.fixed(v, 1), U.fixed(drag, 0)])
	# The same seconds, whatever frames they come in.
	var ends := []
	for hz in [20.0, 60.0, 144.0, 500.0]:
		var k := Rotorcraft.new(Rover.PlaneGround.new(), g, rho, a, spec)
		k.place(0.0, 0.0, 0.0)
		k.armed = true
		k.cmd_climb = 1.0
		for i in int(hz * 5.0): k.run(1.0 / hz)
		ends.append(k.t)
	ok("%s flies the flight's time at any frame rate" % label, ends.min() > 5.0 - 2.1 * Rotorcraft.DT and ends.max() < 5.0 + 1e-6, "%s s of 5 at 20, 60, 144 and 500 Hz" % str(ends))
	# Past the end of the ground it neither lands on nothing nor loses itself.
	var e := Rotorcraft.new(EndGround.new(), g, rho, a, spec)
	e.place(0.0, 0.0, 0.0)
	e.armed = true
	e.cmd_climb = 1.0
	e.advance(6.0)
	e.cmd_climb = 0.0
	e.cmd_fwd = 1.0
	e.advance(60.0)
	ok("%s stops where the ground ends" % label, is_finite(e.pos.length()) and not e.on_ground and not e.crashed and e.pos.z < 100.0 and e.vel.length() < 0.5,
		"%s m out, %s m up" % [U.fixed(e.pos.z, 0), U.fixed(e.pos.y, 1)])

class EndGround:
	func height(_e: float, n: float) -> float:
		return NAN if n > 40.0 else 0.0

func _fly(spec: Dictionary, g: float, rho: float, a: float, label: String) -> void:
	var c := Rotorcraft.new(Rover.PlaneGround.new(), g, rho, a, spec)
	c.place(0.0, 0.0, 0.0)
	c.armed = true
	var e0 := c.energy_wh
	c.advance(2.0)
	ok("%s rests on its legs" % label, c.on_ground and absf(c.vel.y) < 0.01, "%s m up" % U.fixed(c.height_above_ground(), 3))
	# Up at its climb rate for 4 s, then hold.
	c.cmd_climb = 1.0
	c.advance(6.0)
	c.cmd_climb = 0.0
	c.advance(12.0)
	var h := c.height_above_ground()
	c.advance(16.0)
	ok("%s climbs and holds its height" % label, h > 3.0 and absf(c.height_above_ground() - h) < 0.3 and absf(c.vel.y) < 0.1,
		"%s m after the climb, %s m four seconds later" % [U.fixed(h, 2), U.fixed(c.height_above_ground(), 2)])
	# Ahead at full stick, for long enough to get there at its tilt limit in its world's gravity.
	c.cmd_fwd = 1.0
	var reach := 15.0 + 2.0 * float(spec.v_max) / (g * tan(float(spec.tilt_max)))
	c.advance(16.0 + reach)
	var t_off := 16.0 + reach
	var v := Vector2(c.vel.x, c.vel.z).length()
	var hd := c.heading()
	ok("%s flies ahead at its top speed" % label, absf(v - float(spec.v_max)) < 0.15 * float(spec.v_max) and absf(hd) < 0.05,
		"%s m/s against %s, heading %s°" % [U.fixed(v, 2), spec.v_max, U.fixed(rad_to_deg(hd), 1)])
	# Let go, it comes back to a hover, and turns from there: a rotor's torque for its thrust, which yaws it, is less at speed.
	c.cmd_fwd = 0.0
	t_off += reach
	c.advance(t_off)
	ok("%s comes to a hover when let go" % label, c.vel.length() < 0.05 * float(spec.v_max), "%s m/s" % U.fixed(c.vel.length(), 2))
	c.cmd_yaw = 1.0
	# A quarter turn at its top rate. Fixed-pitch rotors yaw by their speed and take their time to get there:
	# Dragonfly's eight by the difference of their torques alone, the quadcopter most of a second to its 150°/s.
	var by_speed := str(spec.control) != "collective"
	var coaxial: bool = spec.rotors.size() > 1 + int(spec.rotors.map(func(r: Dictionary) -> int: return int(r.pair)).max())
	var t_turn := PI * 0.5 / float(spec.yaw_max) * (3.0 if by_speed else 1.0)
	var peak := 0.0
	var turned := 0.0
	var steps := int(ceil(t_turn / 0.05))
	for i in steps:
		var was := c.heading()
		c.advance(t_off + t_turn * (i + 1) / steps)
		peak = maxf(peak, absf(c.w.y))
		turned += rad_to_deg(wrapf(c.heading() - was, -PI, PI))
	ok("%s turns right when asked" % label, turned > 30.0 and turned < 1.15 * rad_to_deg(float(spec.yaw_max)) * t_turn,
		"%s° in %s s, at its top %s°/s" % [U.fixed(turned, 0), U.fixed(t_turn, 1), U.fixed(rad_to_deg(float(spec.yaw_max)), 0)])
	ok("%s turns at its top rate, no faster" % label, peak > 0.85 * float(spec.yaw_max) and peak < 1.15 * float(spec.yaw_max),
		"%s°/s at most, against %s°/s" % [U.fixed(rad_to_deg(peak), 1), U.fixed(rad_to_deg(float(spec.yaw_max)), 0)])
	c.cmd_yaw = 0.0
	# Centred, it stops turning rather than ringing: the yaw split's lead damps it (Rotorcraft.YAW_LEAD). Coaxial
	# fixed-pitch rotors stop as slowly as they started.
	var settle := 3.0 * (3.0 if by_speed and coaxial else 1.0)
	var ring := 0.0
	for i in 60:
		c.advance(t_off + t_turn + settle + 0.05 * (i + 1))
		ring = maxf(ring, absf(c.w.y))
	ok("%s stops turning when the stick is centred" % label, ring < 0.15 * float(spec.yaw_max),
		"%s°/s from %s s to %s s after" % [U.fixed(rad_to_deg(ring), 2), U.fixed(settle, 0), U.fixed(settle + 3.0, 0)])
	c.advance(maxf(c.t, t_off + 20.0))
	c.cmd_climb = -1.0
	c.advance(t_off + 44.0)
	c.cmd_climb = 0.0
	c.advance(t_off + 48.0)
	ok("%s comes down and stands" % label, c.on_ground and not c.crashed and c.vel.length() < 0.05,
		"on its legs %s, %s m/s" % [c.on_ground, U.fixed(c.vel.length(), 3)])
	note("%s's flight" % label, "%s of %s Wh in %s s, %s m from where it took off" % [U.fixed(e0 - c.energy_wh, 2), U.fixed(e0, 0), U.fixed(c.t, 0),
		U.fixed(Vector2(c.pos.x, c.pos.z).length(), 0)])
