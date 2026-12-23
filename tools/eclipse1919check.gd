extends SceneTree

# The eclipse of 29 May 1919 (sim/events/eclipse1919/, docs/physics/eclipse1919.md):
#   Godot --headless --path . --script res://tools/eclipse1919check.gd [-- part=model|weigh|half|play] [n=<campaigns>]
# The parts are independent, so the runner starts them side by side.
# The sky and the light's bending against the paper's own table, what the plates catch against what they caught,
# campaigns of plates measured and reduced in a world with Einstein's bending and in one with Newton's, and the
# event played, jumped over and spoiled.

var checks := 0
var failures := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("ECLIPSE1919CHECK FAIL ", what)

func near(a: float, b: float, tol: float, what: String) -> void:
	check(absf(a - b) <= tol, "%s: %s against %s ± %s" % [what, snappedf(a, 0.0001), b, tol])

func _initialize() -> void:
	var part := ""
	var n := 24
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="): part = a.substr(5)
		if a.begins_with("n="): n = int(a.substr(2))
	EclPlate.prepare()
	if part in ["", "model"]:
		table()
		bending()
		sky()
		air()
		solving()
		catches()
		desk()
	if part in ["", "weigh"]:
		weigh("four", n, 1.0, ApparentPlace.LIMB)
		weigh("sobral", n / 2, 1.0, ApparentPlace.LIMB)
	if part in ["", "half"]:
		weigh("four", n, 0.0, ApparentPlace.LIMB * 0.5)
		weigh("principe", n, 1.0, ApparentPlace.LIMB)
	if part in ["", "play"]: play()
	print("ECLIPSE1919CHECK DONE checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)

# THE PAPER'S TABLE

## Its deflections for 1.75″ at the edge, Sobral x and y, Príncipe x and y, signs restored from the geometry.
const PRINTED := [[-1.31, 0.20, -1.04, 0.09], [0.85, -0.09, 1.02, -0.16], [-0.12, 0.87, -0.28, 0.81], [-0.10, 0.73, -0.21, 0.70], [-0.31, -0.43, -0.31, -0.38],
	[0.04, 0.40, 0.01, 0.41], [-0.38, -0.20, -0.35, -0.17], [-0.33, -0.22, -0.29, -0.20], [-0.26, -0.30, -0.26, -0.27], [0.09, 0.32, 0.07, 0.34],
	[-0.32, 0.02, -0.30, 0.01], [-0.28, -0.10, -0.26, -0.09], [-0.17, 0.40, -0.14, 0.39]]
## Where it puts the Sun, in its unit: Sobral and Príncipe.
const SUNS := [[0.436, -0.263], [0.553, -0.246]]

func table() -> void:
	var off := 0
	for i in 13:
		for k in 2:
			var p := Vector2(EclData.STARS[i][2] - SUNS[k][0], EclData.STARS[i][3] - SUNS[k][1])
			# 0.55 is the paper's own 1.75″ × the Sun's radius in its unit.
			var d := p / p.length_squared() * 0.55
			for c in 2:
				var e := absf(d[c] - float(PRINTED[i][k * 2 + c]))
				if e > 0.0101:
					off += 1
					check(e < 0.065, "star %d's shift is near the printed one: %.3f against %.2f" % [i + 1, d[c], PRINTED[i][k * 2 + c]])
	check(off <= 3, "all but three of the 52 printed shifts to their last digit: %d" % off)

func bending() -> void:
	near(ApparentPlace.LIMB, 1.7512, 0.0005, "4GM/c²R in arcseconds")
	var sun := DVec3.new(ApparentPlace.AU_M, 0.0, 0.0)
	for r: float in [1.0, 2.0, 10.0]:
		var a := r * 6.957e8 / ApparentPlace.AU_M
		var n := DVec3.new(cos(a), sin(a), 0.0)
		var b := ApparentPlace.bend(n, sun)
		var out := (atan2(b.y, b.x) - a) * 206264.806
		near(out * r, ApparentPlace.LIMB, 0.0005, "falls as 1/r at %d radii" % r)
		near((atan2(ApparentPlace.bend(n, sun, 0.0).y, ApparentPlace.bend(n, sun, 0.0).x) - a) * 206264.806 * r, ApparentPlace.LIMB * 0.5, 0.0005, "half for Newton's light")
	# Hipparcos and every astrometric catalogue since: 4.07 mas at right angles to the Sun.
	var q := ApparentPlace.bend(DVec3.new(0.0, 1.0, 0.0), sun)
	near(atan2(-q.x, q.y) * 206264.806 * 1000.0, 4.072, 0.005, "at 90° from the Sun, mas")

func sky() -> void:
	var e := _eclipse()
	var c := EclPlate.axes()
	for k in 2:
		var at: String = ["sobral", "principe"][k]
		var p := _plate("sobral" if k == 0 else "principe", at, e)
		# The paper's Sun lies 20″ west of where the plates have it, the size of aberration: it seems to be the Sun's
		# apparent place among the stars' mean ones. With that put in, Sobral's agrees; Príncipe's x is 35″ off, unexplained.
		var tt := EarthFrame.tt_of_civil(p.jd)
		var mean := (p.sun + EclPlate.project(ApparentPlace.aberrate(c[2], ApparentPlace.earth_beta(tt)), c)) / EclData.UNIT
		near(mean.x, SUNS[k][0], 0.002 if k == 0 else 0.017, "the Sun's x at %s" % at)
		near(mean.y, SUNS[k][1], 0.002 if k == 0 else 0.003, "the Sun's y at %s" % at)
		# The Astronomical Almanac's short formula for the Sun's distance.
		var g := deg_to_rad(357.528 + 0.9856003 * (tt - 2451545.0))
		near(p.rs, 959.63 / (1.00014 - 0.01671 * cos(g) - 0.00014 * cos(2.0 * g)), 0.8, "the Sun's radius, ″")
	# The thirteen stars, from today's catalogue carried back to 1919 against the paper's places.
	var got := {}
	for s: Array in EclPlate._field:
		if s[2] > 0: got[s[2]] = EclPlate.project(s[0], c) / EclData.UNIT
	check(got.size() == 13, "all thirteen stars are in the catalogue: %d" % got.size())
	var worst := 0.0
	for s: Array in EclData.STARS:
		if got.has(s[0]): worst = maxf(worst, (got[s[0]] as Vector2).distance_to(Vector2(s[2], s[3])))
	check(worst < 0.004, "each within 12″ of the paper's place: %.4f of its unit" % worst)
	for r: Array in [["sobral", "c2", 11.0 * 3600.0 + 58.0 * 60.0 + 18.0], ["principe", "c2", 14.0 * 3600.0 + 13.0 * 60.0 + 5.0], ["principe", "c3", 14.0 * 3600.0 + 18.0 * 60.0 + 7.0]]:
		var here: Dictionary = EclData.PLACES[r[0]]
		var l := e.local(here.lat, here.lon, here.h)
		var t := fposmod(EarthFrame.civil_of_tt(l[r[1]]) + 0.5, 1.0) * 86400.0
		near(t, r[2], 15.0, "%s at %s, s of the day" % [r[1], r[0]])

func air() -> void:
	# Refraction near the zenith is close to 60.3″ tan z in standard air; and it is known() that takes the air and the Earth's motion off.
	var up := DVec3.new(0.0, 0.0, 1.0)
	for z: float in [30.0, 45.0, 60.0]:
		var n := DVec3.new(sin(deg_to_rad(z)), 0.0, cos(deg_to_rad(z)))
		var m := ApparentPlace.refract(n, up, 1010.0, 10.0)
		near((deg_to_rad(z) - atan2(m.x, m.z)) * 206264.806 / tan(deg_to_rad(z)), 59.0, 0.6, "lifted at %d°" % z)
	var b := ApparentPlace.earth_beta(EarthFrame.tt_of_civil(_noon())).length()
	near(b * 206264.806, 20.2, 0.25, "the Earth's motion, ″ (it was near its slowest)")
	var e := _eclipse()
	var p := _plate("four", "sobral", e)
	var o := EclPlate.take("four", "sobral", _july(), 28.0, 20.0, 0.0, null, NONE, 3)
	var idx := p.stars.map(func(s): return s.i).filter(func(i): return o.stars.any(func(q): return q.i == i))
	var known := EclPlate.known(idx, p, o)
	var rows := []
	for k in idx.size():
		var a: Dictionary = p.stars.filter(func(s): return s.i == idx[k])[0]
		var c: Dictionary = o.stars.filter(func(s): return s.i == idx[k])[0]
		rows.append([c.x, c.y, a.x - c.x - known[k].x, a.y - c.y - known[k].y])
	# With what is known taken off, only gravity and each star's own jitter are left: the largest shifts belong to the nearest.
	var f := EclFit.plate(rows, p.sun, p.rs)
	near(f.alpha, ApparentPlace.LIMB, 3.5 * f.sigma, "one faultless plate")

func solving() -> void:
	# Exact shifts with a camera's six constants and gravity on top give gravity back, whatever it is.
	var sun := Vector2(1300.0, -780.0)
	for a: float in [0.0, 0.87, 1.75, 5.0]:
		var rows := []
		for s: Array in EclData.STARS.slice(1, 12):
			var p := Vector2(s[2], s[3]) * EclData.UNIT
			var g := (p - sun) * 947.0 / (p - sun).length_squared() * a
			var u := p / EclData.UNIT
			rows.append([p.x, p.y, g.x + 0.7 * u.x - 0.3 * u.y + 2.0, g.y + 0.4 * u.x + 0.9 * u.y - 1.0])
		near(EclFit.plate(rows, sun, 947.0).alpha, a, 1e-5, "a camera's constants do not pass for gravity")
	# And a lone stretch is not free: held wrong by a ten-thousandth it moves the answer, as the 1920 paper argued.
	var pts := []
	for s: Array in EclData.STARS.slice(1, 6):
		var p := Vector2(s[2], s[3]) * EclData.UNIT
		var g := (p - sun) * 947.0 / (p - sun).length_squared() * 1.75 + p * 1.0e-4
		pts.append([p.x, p.y, g.x, g.y])
	near(EclFit.plate(pts, sun, 947.0, 1.0e-4).alpha, 1.75, 1e-5, "a scale that is known")
	check(EclFit.plate(pts, sun, 947.0, 0.0).alpha > 1.95, "a scale held wrong shows: %.2f" % EclFit.plate(pts, sun, 947.0, 0.0).alpha)
	check(EclFit.plate(pts.slice(0, 3), sun, 947.0).is_empty(), "three stars are too few")

# WHAT THE PLATES CATCH

const NONE := {"turn": 0.0, "scale": 0.0, "dx": 0.0, "dy": 0.0}

func _noon() -> float:
	return Observatory.julian_day(1919, 5, 29) + 0.5

func _july() -> float:
	return Observatory.julian_day(1919, 7, 14) + 8.25 / 24.0

func _eclipse() -> SolarEclipse:
	return SolarEclipse.at_new_moon(_noon())

func _middle(e: SolarEclipse, at: String) -> float:
	var here: Dictionary = EclData.PLACES[at]
	var l := e.local(here.lat, here.lon, here.h)
	return EarthFrame.civil_of_tt((float(l.c2) + float(l.c3)) * 0.5)

func _plate(cam: String, at: String, e: SolarEclipse, secs := 28.0, clear := 0.97, seed := 5) -> EclPlate:
	var jd := _middle(e, at)
	return EclPlate.take(cam, at, jd, secs, secs * clear * EclPlate.air(at, jd), 0.0, e, NONE, seed)

func catches() -> void:
	var e := _eclipse()
	var numbers := func(p: EclPlate) -> Array:
		var out := p.stars.filter(func(s): return s.seen).map(func(s): return s.no)
		out.sort()
		return out
	check(numbers.call(_plate("four", "sobral", e)) == [2, 3, 4, 5, 6, 10, 11], "the 4-inch catches the seven stars it caught: %s" % [numbers.call(_plate("four", "sobral", e))])
	var ast: Array = numbers.call(_plate("sobral", "sobral", e, 10.0))
	check(ast.size() >= 7 and ast.size() <= 12, "the astrographic 7 to 12, as in 1919: %s" % [ast])
	# Plates W and X, late in totality through thin cloud: five stars each.
	var thin: Array = numbers.call(_plate("principe", "principe", e, 10.0, 0.25))
	check(thin.size() >= 4 and thin.size() <= 8, "a few through Príncipe's cloud: %s" % [thin])
	check(numbers.call(_plate("principe", "principe", e, 10.0, 0.01)).size() < 3, "next to nothing through thick cloud")
	var p := _plate("four", "sobral", e)
	check(p.behind(p.sun + Vector2(p.rs * 1.2, 0.0)) > 20.0 * p.behind(p.sun + Vector2(p.rs * 4.0, 0.0)), "the corona fades outward")
	for s: Dictionary in p.stars:
		if not s.seen: continue
		var c := p.centre(Vector2(s.x, s.y))
		check(c.distance_to(Vector2(s.x, s.y)) < 1.2, "the wire lands on star %d: %.2f″ off" % [s.no, c.distance_to(Vector2(s.x, s.y))])

func desk() -> void:
	var inst: GDScript = load(Telescopes.INSTRUMENTS.ecl_four.backend)
	check(Telescopes.at_site("sobral") == ["ecl_four", "ecl_sobral"] and Telescopes.at_site("principe") == ["ecl_principe"], "the cameras are on their camps' desks")
	var c := EarthFrame.radec_vec(deg_to_rad(250.42), deg_to_rad(36.46))
	var got := []
	for secs: float in [30.0, 600.0]:
		var row: Dictionary = Telescopes.INSTRUMENTS.ecl_principe
		var f: Dictionary = inst.expose({"dir": c, "target": "M13", "jd": Observatory.julian_day(2024, 6, 6) + 0.5 / 24.0, "exposure": secs, "seed": 4, "camera": row.camera, "name": row.name, "px": 38.0,
			"list": [], "site": ObservatorySites.SITES.principe, "air": SkyConditions.SITES.principe, "stamp": ""})
		check(f.image.get_width() == inst.PX and f.kind == "plate", "a plate from the desk")
		got.append(f.limit)
	check(got[0] > 5.0 and got[1] > got[0] + 1.0 and got[1] < 14.0, "longer reaches fainter: B %s" % [got])

# WEIGHING LIGHT

## `n` campaigns of `cam`, each a day's plates against the bare field's, in a world where light bends by (1 + gamma)/2 of Einstein's.
func weigh(cam: String, n: int, gamma: float, want: float) -> void:
	EclPlate.world_gamma = gamma
	var e := _eclipse()
	var at: String = EclData.CAMERAS[cam].place
	var out := []
	var pull := 0.0
	for k in n:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(["weigh", cam, k])
		var fault := {"scale": rng.randfn(0.0, {"four": 1.0e-4, "sobral": 1.5e-4, "principe": 2.0e-4}[cam])}
		var fits := []
		for i in {"four": 7, "sobral": 8, "principe": 3}[cam]:
			var secs: float = {"four": 28.0, "sobral": 10.0, "principe": 10.0}[cam]
			var cloud := 0.97 if at == "sobral" else 0.4
			var jd: float = _middle(e, at) + (i - 3) * 38.0 / 86400.0
			var own := func(sc: float) -> Dictionary: return {"turn": rng.randfn(0.0, 2.0e-4), "scale": sc + rng.randfn(0.0, 5.0e-5), "dx": rng.randfn(0.0, 3.0), "dy": rng.randfn(0.0, 3.0)}
			var p := EclPlate.take(cam, at, jd, secs, secs * cloud * EclPlate.air(at, jd), 0.0, e, own.call(fault.scale), hash([k, i, "e"]))
			var home := at if at == "sobral" else "oxford"
			var when: float = _july() if home == "sobral" else Observatory.julian_day(1919, 1, 16) + 20.5 / 24.0
			var o := EclPlate.take(cam, home, when, secs, secs * EclPlate.air(home, when), 0.0, null, own.call(0.0), hash([k, i, "c"]))
			var idx := []
			var pos := []
			for s: Dictionary in p.stars:
				for q: Dictionary in o.stars:
					if q.i != s.i or not s.seen or not q.seen: continue
					var a := p.centre(Vector2(s.x, s.y))
					var b := o.centre(Vector2(q.x, q.y))
					if a.is_finite() and b.is_finite():
						idx.append(s.i)
						pos.append([a, b])
			if idx.is_empty(): continue
			var known := EclPlate.known(idx, p, o)
			var rows := []
			for j in idx.size():
				var d: Vector2 = pos[j][0] - pos[j][1] - known[j]
				rows.append([pos[j][1].x, pos[j][1].y, d.x, d.y])
			var f := EclFit.plate(rows, p.sun, p.rs, float(fault.scale) if cam == "principe" else NAN)
			if not f.is_empty(): fits.append(f)
		var m := EclFit.mean(fits)
		if m.is_empty(): continue
		out.append(m.alpha)
		pull += pow((float(m.alpha) - want) / float(m.sigma), 2.0)
	EclPlate.world_gamma = 1.0
	var mean := 0.0
	for a: float in out: mean += a / out.size()
	var sd := 0.0
	for a: float in out: sd += pow(a - mean, 2.0)
	sd = sqrt(sd / maxf(out.size() - 1, 1))
	pull = sqrt(pull / maxf(out.size(), 1))
	print("ECLIPSE1919CHECK %s in a world of %.3f″: %d campaigns give %.3f″, each ± %.3f″, %.2f of the errors they quote" % [cam, want, out.size(), mean, sd, pull])
	check(out.size() >= n * 0.8, "%s: most campaigns give an answer: %d of %d" % [cam, out.size(), n])
	near(mean, want, 3.5 * sd / sqrt(maxf(out.size(), 1)), "%s campaigns, on average" % cam)
	check(pull > 0.5 and pull < 1.7, "%s: the errors quoted are the errors made: %.2f" % [cam, pull])

# PLAYED

func fly(seed: int) -> Eclipse1919Run:
	var run := Eclipse1919Run.new()
	run.setup(_events, "eclipse1919", seed)
	_events.run = run
	run.begin()
	return run

func go(run: Eclipse1919Run, t: float) -> void:
	var from := run.clock.t
	run.clock.t = t
	run.advance(from, t)

## What a run has to show for itself, every number in it.
static func record(run: Eclipse1919Run) -> Array:
	var out := [run.log.map(func(l): return l.text)]
	for c: String in run.rolls:
		for p: EclPlate in run.rolls[c].plates + run.others[c]:
			out.append([c, p.label, p.jd, p.secs, p.light, p.leak, p.sun, p.stars.map(func(s): return [s.i, s.x, s.y, s.seen])])
	return out

var _events: CosmicEvents

func play() -> void:
	_events = CosmicEvents.new(null)
	var c2 := 0.0
	# The programmes run whatever the steps; seconds round the two totalities, hours between.
	var got := []
	for slow in [false, true]:
		var run := fly(4)
		c2 = run.contacts.sobral.c2
		if slow:
			for k: Array in [[-60.0, 340.0, 0.37], [8000.0, 8500.0, 1.9]]:
				go(run, k[0])
				while run.clock.t < float(k[1]): go(run, run.clock.t + float(k[2]))
		go(run, run.clock.at(1919, 7, 19))
		got.append(record(run))
		if slow:
			check(run.rolls.four.plates.size() == 8 and run.rolls.sobral.plates.size() == 19, "Sobral's programmes ran: %d and %d" % [run.rolls.four.plates.size(), run.rolls.sobral.plates.size()])
			check(run.rolls.principe.plates.size() >= 14, "Príncipe's too: %d of 16" % run.rolls.principe.plates.size())
			check(run.log.map(func(l): return l.t) == _sorted(run.log.map(func(l): return l.t)), "the log is in order")
		run.finish()
	check(got[0] == got[1], "played in small steps or jumped over, the same plates and the same log")
	near(c2, 0.0, 2.0, "the clock's zero is totality at Sobral")

	# The whole campaign, by the machine's hand.
	var run := fly(7)
	check(run.developed("four").is_empty(), "nothing is developed before dark")
	run.act("measure", "")
	check(run.readings.four.is_empty(), "nor measured")
	go(run, run.clock.at(1919, 7, 19))
	for c: String in ["four", "sobral", "principe"]:
		check(run.act("cam", c) and run.act("measure", "") and run.act("report", ""), "%s is measured and reported" % c)
	var all := {}
	for r: Dictionary in run.results(): all[r.key] = r
	check(all.size() == 4 and run.measured.has("all"), "four results to compare")
	if run.measured.has("four"): near(run.measured.four.value, ApparentPlace.LIMB, 3.5 * float(run.measured.four.sigma), "Sobral's 4-inch")
	var before: float = run.measured.four.value
	run.act("cam", "four")
	run.act("drop", "p0")
	check(absf(float(run.sums.four.mean.alpha) - before) > 1e-6, "a plate left out changes the answer")
	run.act("drop", "p0")
	near(run.sums.four.mean.alpha, before, 1e-9, "and put back restores it")
	run.finish()

	# By hand, and badly: open through third contact, and the Sun fogs the plate.
	run = fly(3)
	run.act("cam", "four")
	run.act("plan", "none")
	go(run, float(run.contacts.sobral.c3) - 10.0)
	run.act("secs", "30")
	run.act("expose", "")
	go(run, run.clock.t + 45.0)
	check(run.rolls.four.plates.size() == 1, "one plate, by hand")
	var fog: EclPlate = run.rolls.four.plates[0]
	check(fog.leak > 0.0 and fog.stars.filter(func(s): return s.seen).size() < 6, "the returning Sun fogs it: %d stars left" % fog.stars.filter(func(s): return s.seen).size())
	run.act("expose", "")
	go(run, run.clock.t + 3.0)
	run.act("expose", "")
	check(run.rolls.four.plates.size() == 2 and absf(run.rolls.four.plates[1].secs - 3.0) < 1e-6, "a shutter closed early makes a short plate")
	run.finish()

	# Two seeds are two days' weather.
	var a := fly(1)
	var b := fly(2)
	check(absf(a.through_cloud("principe", 8250.0) - b.through_cloud("principe", 8250.0)) > 1e-3, "the weather differs from run to run")
	for r: Eclipse1919Run in [a, b]:
		check(r.through_cloud("sobral", 30.0) > 0.85 and r.through_cloud("principe", 8130.0) < 0.2, "clear at Sobral, thick on Príncipe as totality began")
		r.finish()

static func _sorted(a: Array) -> Array:
	var out := a.duplicate()
	out.sort()
	return out
