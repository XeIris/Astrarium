class_name Eclipse1919Run
extends EventRun

# The eclipse of 29 May 1919: two camps, three cameras and five minutes each. The crews run the exposures the
# paper lists unless the player takes a camera in hand; the plates are developed that night, set against
# plates of the same stars without the Sun, and measured. docs/physics/eclipse1919.md.

const DAY := 86400.0
const ZERO := 11.0 * 3600.0 + 58.0 * 60.0 + 17.0    # the epoch: totality begins at Sobral
const OPEN := 10.0 * 3600.0 + 40.0 * 60.0 - ZERO
const CAMS := {"sobral": ["four", "sobral"], "principe": ["principe"]}
const DARKROOM := 22.0 * 3600.0 - ZERO              # plates are developed after dark, UT
const LETTERS := "KLMNOPQRSTUVWXYZ"
## Times plates of the bare field were taken: July before dawn at Sobral, January at Oxford.
const JULY := [10, 11, 12, 13, 14, 15, 16, 17, 18]

var ecl: SolarEclipse
var contacts := {}              # place → {c2, c3, c1, c4} in s of the clock
var cam := "four"
var page := "shoot"
## Per camera: plan [[t, s], …] still to come, shut {from, until} or {}, free (when the next may open), secs, plates.
var rolls := {}
var others := {}                # camera → plates without the Sun
var shaded := false             # the 16-inch mirror at Sobral kept in the shade until totality
var faults := {}                # camera → what its two campaigns differ by
var check_scale := 0.0          # the stretch between Oxford and Príncipe as the check plates gave it
var _sky := {}

var plate_at := {"four": 0, "sobral": 0, "principe": 0}
var star_at := -1               # EclPlate.stars' `i`
var readings := {}              # camera → plate → star i → {e, c}: where the wire was set, ″
var laid := {}                  # camera → plate → the plate in `others` its readings were made against
var dropped := {}               # camera → {"p<n>" or "s<i>": true}
var held := {"four": false, "sobral": false, "principe": true}
var sums := {}                  # camera → {fits, mean, points}
var told := {}                  # camera → the mean it was last reported with

var _task := -1
var _box := {}
var _adopt := Callable()
var busy := ""

func begin() -> void:
	clock.t = OPEN
	station = "sobral"
	EclPlate.prepare()
	ecl = SolarEclipse.at_new_moon(clock.day + 0.5)
	for k: String in CAMS:
		var p: Dictionary = EclData.PLACES[k]
		var l := ecl.local(p.lat, p.lon, p.h)
		contacts[k] = {}
		for c in ["c1", "c2", "c3", "c4"]: contacts[k][c] = _s(EarthFrame.civil_of_tt(l[c]))
	_draw_luck()
	for c: String in EclData.CAMERAS:
		rolls[c] = {"plan": theirs(c), "shut": {}, "free": -INF, "secs": {"four": 28.0, "sobral": 10.0, "principe": 10.0}[c], "plates": []}
		readings[c] = {}
		laid[c] = {}
		dropped[c] = {}
		others[c] = []
	for i in 7: _night_plate("principe", "oxford", Observatory.julian_day(1919, 1, 16 + i * 3) + EclData.at(20, 30 - i * 11) / DAY, 10.0, i)
	note("Two camps wait for the Moon's shadow: Crommelin and Davidson at Sobral, Eddington and Cottingham on Príncipe. Each camera has its programme.")

func finish() -> void:
	_settle()
	if stage != null: stage.observatory.veil.clear()

func idle() -> bool:
	return _task < 0

func _s(civil: float) -> float:
	return (civil - clock.day) * DAY - clock.sec

func _jd(t: float) -> float:
	return clock.day + (clock.sec + t) / DAY

func _toast(msg: String) -> void:
	if events.deck != null: events.toast(msg)

## The programme of 1919 on this clock.
func theirs(c: String) -> Array:
	return EclData.programme(c).map(func(r): return [r[0] - ZERO, r[1]])

# LUCK

## How far a camera's scale is from what the reduction takes it to be when the scale is held, as a share: measured on
## Príncipe from plates of another field, only assumed at Sobral. And how far one plate's strays from its camera's.
## Set so that two Príncipe plates give the paper's own error (docs/physics/eclipse1919.md#the-reduction).
const SCALE_ERR := {"four": 1.0e-4, "sobral": 1.5e-4, "principe": 2.0e-5}
const WANDER := 2.0e-5

func _draw_luck() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash(["1919", seed])
	_sky = {
		# Cloud parted a minute before totality at Sobral, and a thin one crossed for about a minute halfway.
		"part": r.randf_range(-90.0, -35.0), "veil_at": r.randf_range(90.0, 210.0), "veil": r.randf_range(0.2, 0.6),
		# On Príncipe it thinned in the last third: here somewhere from the middle on.
		"thins": r.randf_range(140.0, 235.0), "thick": r.randf_range(3.6, 5.0), "thin": r.randf_range(0.7, 1.4),
		"wave": [r.randf() * TAU, r.randf() * TAU, r.randf() * TAU, r.randf() * TAU],
		"july": range(JULY.size()).map(func(_i): return r.randf() < 0.85)}
	var turn := func(scale: float) -> Dictionary:
		var b := []
		for i in 6: b.append(r.randfn())
		return {"scale": r.randfn(0.0, scale), "bend": b}
	faults = {"four": turn.call(SCALE_ERR.four), "sobral": turn.call(SCALE_ERR.sobral), "principe": turn.call(2.0e-4)}
	check_scale = float(faults.principe.scale) + r.randfn(0.0, SCALE_ERR.principe)

## The light a cloud lets through at a camp, by the clock.
func through_cloud(at: String, t: float) -> float:
	var x: float = t - float(contacts[at].c2)
	var w: Array = _sky.wave
	var ripple := 0.5 * sin(x / 19.0 + w[0]) + 0.3 * sin(x / 7.3 + w[1]) + 0.2 * sin(x / 3.1 + w[2])
	var tau := 0.03
	if at == "sobral":
		tau += 1.6 * (1.0 + 0.6 * ripple) * (1.0 - smoothstep(float(_sky.part) - 25.0, float(_sky.part) + 10.0, x))
		tau += float(_sky.veil) * (1.0 + 0.4 * ripple) * exp(-pow((x - float(_sky.veil_at)) / 30.0, 4.0))
	else:
		var thin := smoothstep(float(_sky.thins) - 70.0, float(_sky.thins) + 40.0, x)
		tau += lerpf(float(_sky.thick), float(_sky.thin), thin) * (1.0 + 0.35 * ripple)
		# It cleared, too late, after the shadow had gone.
		tau *= 1.0 - 0.9 * smoothstep(600.0, 2400.0, x)
	return exp(-maxf(tau, 0.0))

## How much the Sun has warmed the 16-inch mirror at Sobral out of its figure, 0 to 1. The paper blames that for
## the astrographic's blurred stars; the time it takes is a guess.
func warped() -> float:
	return 0.15 if shaded else 1.0

func _flaws(c: String, eclipse_side: bool, r: RandomNumberGenerator) -> Dictionary:
	var k: Dictionary = faults[c]
	var out := {"turn": r.randfn(0.0, 2.0e-4), "scale": r.randfn(0.0, WANDER), "dx": r.randfn(0.0, 3.0), "dy": r.randfn(0.0, 3.0)}
	if not eclipse_side: return out
	var warm := warped() if c == "sobral" else 1.0
	out.scale += float(k.scale) * warm
	# ″ at 50′: the warped mirror's own, and what a sound lens tilted a little adds.
	var size := 0.35 * warm if c == "sobral" else 0.03
	out.bend = (k.bend as Array).map(func(b): return b * size)
	return out

# THE CLOCK

func advance(t0: float, t1: float) -> void:
	var said := []
	for c: String in rolls: _run_camera(c, t1)
	for i in JULY.size():
		for c: String in ["four", "sobral"]:
			var at := clock.at(1919, 7, JULY[i], 8, 15 + (12 if c == "sobral" else 0))
			if t0 < at and t1 >= at and _sky.july[i]: _night_plate(c, "sobral", _jd(at), 28.0 if c == "four" else 10.0, i)
	if t0 < clock.at(1919, 7, 18, 9) and t1 >= clock.at(1919, 7, 18, 9):
		said.append({"t": clock.at(1919, 7, 18, 9), "text": "Sobral has %d plates from each camera of the same stars, now in the sky before dawn, with no Sun near them." % others.four.size(), "kind": "event"})
	for k: String in contacts:
		for c in [["c2", "Totality has begun at %s."], ["c3", "The Sun is back at %s."]]:
			var at: float = contacts[k][c[0]]
			if t0 < at and t1 >= at: said.append({"t": at, "text": c[1] % {"sobral": "Sobral", "principe": "Príncipe"}[k], "kind": "event"})
	if t0 < DARKROOM and t1 >= DARKROOM: said.append({"t": DARKROOM, "text": "Dark enough to develop. The plates of both camps can be looked at.", "kind": "event"})
	# One step may cover it all, and still tells it in order.
	said.sort_custom(func(a, b): return a.t < b.t)
	log.append_array(said)
	events.deck_dirty()

## Open and close `c`'s shutter up to `t`. What a plate gets is worked out when it closes, so the size of the steps is nothing to it.
func _run_camera(c: String, t: float) -> void:
	var r: Dictionary = rolls[c]
	while true:
		if not r.shut.is_empty():
			if t < float(r.shut.until): return
			_close(c)
		var next = null
		for e: Array in r.plan:
			if next == null or e[0] < next[0]: next = e
		if next == null or t < float(next[0]): return
		r.plan.erase(next)
		# The last plate is still being changed: this one opens late, or not at all if it would run into the next.
		var from := maxf(float(next[0]), float(r.free))
		if from > float(next[0]) + 3.0: continue
		r.shut = {"from": from, "until": from + float(next[1])}

func _close(c: String) -> void:
	var r: Dictionary = rolls[c]
	var a: float = r.shut.from
	var b: float = r.shut.until
	r.shut = {}
	r.free = b + float(EclData.CAMERAS[c].change)
	if b - a < 0.2: return
	var at: String = EclData.CAMERAS[c].place
	var mid := (a + b) * 0.5
	var air := EclPlate.air(at, _jd(mid))
	var n := maxi(ceili((b - a) / 0.25), 1)
	var light := 0.0
	var leak := 0.0
	for i in n:
		var x := a + (i + 0.5) * (b - a) / n
		var clear := through_cloud(at, x) * air * (b - a) / n
		light += clear
		leak += clear * sunlight(at, x)
	var no: int = r.plates.size()
	var g := RandomNumberGenerator.new()
	g.seed = hash([seed, c, "sun", no])
	var p := EclPlate.take(c, at, _jd(mid), b - a, light, leak, ecl, _flaws(c, true, g), hash([seed, c, "glass", no]), 8.0 * warped() if c == "sobral" else 0.0)
	p.clear = light / (air * (b - a))
	p.label = LETTERS[no] if c == "principe" and no < LETTERS.length() else str(no + 1)
	r.plates.append(p)

func _night_plate(c: String, at: String, when: float, secs: float, no: int) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = hash([seed, c, "night", no])
	var p := EclPlate.take(c, at, when, secs, secs * EclPlate.air(at, when), 0.0, null, _flaws(c, false, g), hash([seed, c, "bare", no]))
	p.label = str(others[c].size() + 1)
	others[c].append(p)

## The share of the Sun's disc in sight at a camp.
func sunlight(at: String, t: float) -> float:
	if t > float(contacts[at].c2) and t < float(contacts[at].c3): return 0.0
	var p: Dictionary = EclData.PLACES[at]
	var q := ecl.seen(ecl.place(p.lat, p.lon, p.h), EarthFrame.tt_of_civil(_jd(t)), SolarEclipse.MOON_CONTACT_M)
	return EclipseSky.uncovered(float(q.rm) / float(q.rs), float(q.sep) / float(q.rs), EclipseSky.coefficients()).b

# THE CAMERAS

func cameras() -> Array:
	return CAMS[station]

func roll() -> Dictionary:
	return rolls[cam]

## Open the shutter now for the length chosen, or close it. The programme gives way.
func expose() -> void:
	var r := roll()
	if not r.shut.is_empty():
		r.shut.until = clock.t
		_close(cam)
		events.deck_dirty()
		return
	if clock.t < float(r.free):
		_toast("The next plate is not in yet: %d s." % ceili(float(r.free) - clock.t))
		return
	var until: float = clock.t + float(r.secs)
	r.plan = r.plan.filter(func(e): return e[0] >= until + float(EclData.CAMERAS[cam].change) or e[0] + e[1] < clock.t)
	r.shut = {"from": clock.t, "until": until}
	events.deck_dirty()

## What the camera does by itself from now on: "theirs", "even" (totality filled at the length chosen) or "none".
func set_plan(kind: String) -> void:
	var r := roll()
	var c: Dictionary = contacts[EclData.CAMERAS[cam].place]
	r.plan = []
	match kind:
		"theirs": r.plan = theirs(cam)
		"even":
			var t := maxf(float(c.c2) + 2.0, clock.t)
			while t + float(r.secs) < float(c.c3) - 2.0:
				r.plan.append([t, float(r.secs)])
				t += float(r.secs) + float(EclData.CAMERAS[cam].change)
	r.plan = r.plan.filter(func(e): return e[0] >= clock.t)
	events.deck_dirty()

func shade() -> void:
	if clock.t > float(contacts.sobral.c2):
		_toast("Too late: the mirror has been in the Sun all morning.")
		return
	shaded = not shaded
	events.deck_dirty()

func developed(c := "") -> Array:
	return rolls[cam if c == "" else c].plates if clock.t >= DARKROOM else []

func plate_now() -> EclPlate:
	var p := developed()
	return p[clampi(int(plate_at[cam]), 0, p.size() - 1)] if not p.is_empty() else null

## The plate without the Sun that an eclipse plate is laid against: the one it was read with, however many July adds.
func other_of(c: String, n: int) -> EclPlate:
	return others[c][laid[c].get(n, n % others[c].size())] if not others[c].is_empty() else null

# WORK OFF THE MAIN THREAD

func _job(what: String, work: Callable, adopt: Callable) -> void:
	_settle()
	busy = what
	_box = {}
	_adopt = adopt
	_task = WorkerThreadPool.add_task(work.bind(_box), false, "Eclipse 1919: " + what)

func _settle() -> void:
	if _task < 0: return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	busy = ""
	var f := _adopt
	_adopt = Callable()
	f.call(_box)
	events.deck_dirty()

func tick(_dt: float) -> void:
	_weather()
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task): _settle()
	if _task < 0 and page in ["plates", "measure"]:
		var p := plate_now()
		if p != null and p.image == null: _job("developing", func(_b): p.develop(), func(_b): pass)

## The cloud over the camp on view, while its day lasts.
func _weather() -> void:
	if stage == null or not stage.observatory.active: return
	var v: CloudVeil = stage.observatory.veil
	var x: float = clock.t - float(contacts[station].c2)
	if view != "site" or absf(x) > 5.0 * 3600.0: v.clear()
	else:
		v.depth = -log(through_cloud(station, clock.t))
		v.usual = maxf(v.depth * 0.45, 0.10 if station == "sobral" else 0.35)
		v.drift = Vector2(1.0, 0.35) * clock.t * 0.0075

# UNDER THE MICROSCOPE

## The stars on both an eclipse plate and its partner: [star there, star here].
func pairs(c: String, n: int) -> Array:
	return shared(rolls[c].plates[n], other_of(c, n))

static func shared(p: EclPlate, o: EclPlate) -> Array:
	if o == null: return []
	var out := []
	for s: Dictionary in p.stars:
		if not s.seen: continue
		for q: Dictionary in o.stars:
			if q.i == s.i and q.seen: out.append([s, q])
	return out

## The wire set by the player: `side` "e" (the eclipse plate) or "c", at `at` ″.
func set_wire(i: int, side: String, at: Vector2) -> void:
	# What the measurer hands over would replace it.
	if busy == "measuring":
		_toast("The plates are being measured. Set the wire once that is done.")
		return
	var n: int = plate_at[cam]
	if not readings[cam].has(n):
		readings[cam][n] = {}
		laid[cam][n] = n % others[cam].size()
	if not readings[cam][n].has(i): readings[cam][n][i] = {}
	readings[cam][n][i][side] = at
	reduce(cam)

func measure_plate() -> void:
	_measure(cam, [int(plate_at[cam])])

func measure_all() -> void:
	_measure(cam, range(developed().size()))

func _measure(c: String, list: Array) -> void:
	if developed(c).is_empty() or others[c].is_empty():
		_toast("There is nothing to lay the plates against yet: Sobral photographs the bare stars in July." if clock.t >= DARKROOM else "The plates are developed after dark.")
		return
	# All read anew, so each may have a partner that was not there the last time.
	var with := {}
	for n: int in list: with[n] = n % others[c].size()
	var todo := list.map(func(n): return [n, rolls[c].plates[n], others[c][with[n]], shared(rolls[c].plates[n], others[c][with[n]])])
	_job("measuring", func(b):
		for t: Array in todo:
			b[t[0]] = {}
			for q: Array in t[3]:
				var e := (t[1] as EclPlate).centre(Vector2(q[0].x, q[0].y))
				var o := (t[2] as EclPlate).centre(Vector2(q[1].x, q[1].y))
				if e.is_finite() and o.is_finite(): b[t[0]][q[0].i] = {"e": e, "c": o},
		func(b):
			for n: int in b:
				readings[c][n] = b[n]
				laid[c][n] = with[n]
			reduce(c))

# THE REDUCTION

## The shifts of plate `n`, known effects taken off: [[x, y, Dx, Dy, star i], …].
func shifts(c: String, n: int) -> Array:
	var got: Dictionary = readings[c].get(n, {})
	var idx := got.keys().filter(func(i): return got[i].has("e") and got[i].has("c") and not dropped[c].has("s%d" % i))
	if idx.is_empty(): return []
	var known := EclPlate.known(idx, rolls[c].plates[n], other_of(c, n))
	var out := []
	for k in idx.size():
		var g: Dictionary = got[idx[k]]
		var d: Vector2 = g.e - g.c - known[k]
		out.append([g.c.x, g.c.y, d.x, d.y, idx[k]])
	return out

func reduce(c: String) -> void:
	var fits := []
	var rows := {}
	for n: int in readings[c]:
		if dropped[c].has("p%d" % n): continue
		var s := shifts(c, n)
		var p: EclPlate = rolls[c].plates[n]
		var f := EclFit.plate(s, p.sun, p.rs, (check_scale if c == "principe" else 0.0) if held[c] else NAN)
		if f.is_empty(): continue
		f.plate = n
		fits.append(f)
		var g := EclFit.gravity_only(s, f)
		for i in s.size():
			var from := Vector2(s[i][0], s[i][1]) - p.sun
			if not rows.has(s[i][4]): rows[s[i][4]] = []
			rows[s[i][4]].append([from.length() / p.rs, Vector2(g[i][2], g[i][3]).dot(from.normalized())])
	# Each star's mean shift straight out from the Sun, for the picture.
	var points := []
	for i: int in rows:
		var m := Vector2.ZERO
		for q: Array in rows[i]: m += Vector2(q[0], q[1]) / rows[i].size()
		var v := 0.0
		for q: Array in rows[i]: v += pow(q[1] - m.y, 2.0)
		points.append({"i": i, "r": m.x, "d": m.y, "e": sqrt(v / maxf(rows[i].size() - 1, 1) / rows[i].size()) if rows[i].size() > 1 else 0.3})
	sums[c] = {"fits": fits, "mean": EclFit.mean(fits, WANDER * sqrt(2.0), SCALE_ERR[c]) if held[c] else EclFit.mean(fits), "points": points}
	events.deck_dirty()

func toggle_drop(key: String) -> void:
	if dropped[cam].has(key): dropped[cam].erase(key)
	else: dropped[cam][key] = true
	reduce(cam)

func hold_scale(on: bool) -> void:
	held[cam] = on
	reduce(cam)

func report() -> void:
	var m: Dictionary = sums.get(cam, {}).get("mean", {})
	if m.is_empty():
		_toast("Measure some plates first.")
		return
	told[cam] = m
	measure(cam, m.alpha, m.sigma)
	# Of the results as taken, which the deck shows beside it, and not of what has been tried since.
	var w := 0.0
	var a := 0.0
	for c: String in told:
		if bent(c): continue
		var q: Dictionary = told[c]
		w += pow(q.sigma, -2.0)
		a += float(q.alpha) * pow(q.sigma, -2.0)
	if w > 0.0: measure("all", a / w, 1.0 / sqrt(w))
	note("%s: the stars at the Sun's edge would move %.2f″ ± %.2f″. That is %s." % [where_name(cam), m.alpha, m.sigma, verdict(m.alpha, m.sigma)] + (" The warmed mirror bent every plate alike, which that error cannot show, so it is left out of the sum." if bent(cam) else ""), "good")

## Whether a warmed mirror bent this camera's plates: alike on every one, so its error cannot show it.
func bent(c: String) -> bool:
	return rolls[c].plates.any(func(p: EclPlate): return p.blur > 4.0)

static func verdict(a: float, s: float) -> String:
	var e := absf(a - EclData.EINSTEIN) / s
	var n := absf(a - EclData.NEWTON) / s
	return "%.1f standard errors from Einstein's 1.75″ and %.1f from Newton's 0.87″" % [e, n]

static func where_name(c: String) -> String:
	return {"four": "Sobral, 4-inch", "sobral": "Sobral, astrographic", "principe": "Príncipe"}[c]

# WHAT THE DECK ASKS

func stations() -> Array:
	var out := []
	for k: String in CAMS:
		var c: Dictionary = contacts[k]
		var t := clock.t
		var cloud := through_cloud(k, t)
		var st := ""
		var ok := true
		if t < float(c.c1): st = "First contact in %s" % EventClock.offset_text(float(c.c1) - t).substr(2)
		elif t < float(c.c2): st = "Totality in %s · %s" % [EventClock.offset_text(float(c.c2) - t).substr(2), _cloud_word(cloud)]
		elif t < float(c.c3): st = "Totality · %d s left · %s" % [roundi(float(c.c3) - t), _cloud_word(cloud)]
		elif t < DARKROOM: st = "%d plates in their holders" % _taken(k)
		else: st = "%d plates developed" % _taken(k)
		if t < float(c.c3): ok = cloud > 0.5
		out.append({"key": k, "name": "Sobral" if k == "sobral" else "Roça Sundy", "where": "Ceará, Brazil" if k == "sobral" else "Príncipe, Gulf of Guinea", "site": k, "status": st, "ok": ok,
			"tip": "Crommelin and Davidson, on the racecourse of the Jockey Club" if k == "sobral" else "Eddington and Cottingham, on a cocoa plantation"})
	return out

func _taken(k: String) -> int:
	var n := 0
	for c: String in CAMS[k]: n += rolls[c].plates.size()
	return n

static func _cloud_word(x: float) -> String:
	return "clear" if x > 0.85 else "thin cloud" if x > 0.45 else "cloud" if x > 0.1 else "thick cloud"

func select_station(key: String) -> void:
	station = key
	if not cam in CAMS[key]: cam = CAMS[key][0]

func station_look(key: String) -> Dictionary:
	var p: Dictionary = EclData.PLACES[key]
	# Framed for totality, whenever one comes: the Sun moves into the picture and not out of it.
	var jd := _jd((float(contacts[key].c2) + float(contacts[key].c3)) * 0.5)
	var s := EarthFrame.site(EarthFrame.tt_of_civil(jd), deg_to_rad(p.lat), deg_to_rad(p.lon), p.h)
	var d := ecl.sun(EarthFrame.tt_of_civil(jd)).normalized()
	return {"az": rad_to_deg(EarthFrame.azimuth(s, d)), "alt": rad_to_deg(EarthFrame.altitude(s, d)) - 20.0, "fov": 72.0}

func source_view() -> EventView:
	return EclSourceView.new()

func build_console() -> EventConsole:
	return Eclipse1919Console.new()

func timeline() -> Dictionary:
	var a: Dictionary = contacts.sobral
	var b: Dictionary = contacts.principe
	var july := clock.at(1919, 7, 10, 7)
	var end := clock.at(1919, 11, 6, 17)
	return {"t0": OPEN, "t1": end,
		"segments": [[OPEN, a.c2 - 90.0, 0.7], [a.c2 - 90.0, a.c3 + 60.0, 1.8], [a.c3 + 60.0, b.c2 - 90.0, 0.5], [b.c2 - 90.0, b.c3 + 60.0, 1.8], [b.c3 + 60.0, DARKROOM + 3600.0, 0.5], [DARKROOM + 3600.0, july, 0.4], [july, july + 9.0 * DAY, 0.6], [july + 9.0 * DAY, end, 0.4]],
		"marks": [{"t": a.c1, "label": "Sobral, first bite", "tip": "The Moon touches the Sun at Sobral"}, {"t": a.c2, "label": "Sobral", "tip": "Totality at Sobral, 5 min 13 s"},
			{"t": b.c2, "label": "Príncipe", "tip": "Totality on Príncipe, 5 min 4 s"}, {"t": DARKROOM, "label": "Darkroom", "tip": "The plates are developed that night"},
			{"t": july, "label": "Bare stars", "tip": "The same stars, before dawn in July, with the Sun far away"}, {"t": end, "label": "London", "tip": "6 November 1919: the Royal Society hears the result"}]}

func rates() -> Array:
	return [["1×", 1.0], ["10×", 10.0], ["1 min/s", 60.0], ["1 h/s", 3600.0], ["1 d/s", DAY]]

func auto_rate(t: float) -> float:
	for k: String in contacts:
		var c: Dictionary = contacts[k]
		if t > float(c.c2) - 40.0 and t < float(c.c3) + 15.0: return 1.0 if k == station else 30.0
		if t > float(c.c2) - 400.0 and t < float(c.c2): return clampf((float(c.c2) - 40.0 - t) * 0.5, 1.0, 180.0)
	if t < DARKROOM: return 240.0
	return clampf((t - DARKROOM) / 8.0, 900.0, 6.0 * DAY)

func hint() -> String:
	var c: Dictionary = contacts[station]
	if clock.t < float(c.c2) - 30.0: return "Choose a camera and what it does in totality. The programme of 1919 is loaded; “Follow” brings the shadow."
	if clock.t < float(c.c3): return "Five minutes. Open the shutter yourself, or let the programme run."
	if clock.t < DARKROOM: return "The plates are in their holders. Go on to the darkroom, or see totality at the other camp."
	if others[cam].is_empty(): return "To see a star move you need it where it belongs: go on to July, when Sobral photographs the same stars at night."
	if readings[cam].is_empty(): return "Lay each plate against its partner and set the wire on every star, or have them measured for you."
	if not told.has(cam): return "Seven unknowns, one of them gravity. Look at the stars' shifts against their distance, and take the result."
	return "One camera has answered. The others looked at the same stars."

func results() -> Array:
	var out := []
	for c: String in ["four", "sobral", "principe"]:
		var p: Dictionary = EclData.PUBLISHED[c]
		out.append({"key": c, "label": "%s, at the Sun's edge" % where_name(c), "unit": "″", "published": p.value, "sigma": p.sigma, "source": p.source, "digits": 2})
	out.append({"key": "all", "label": "Your plates together, against general relativity", "unit": "″", "published": ApparentPlace.LIMB, "sigma": 0.0, "source": "4GM/c²R; Newton's light would give half", "digits": 2})
	return out

func act(action: String, arg: String) -> bool:
	match action:
		"station": select_station(arg)
		"cam":
			cam = arg
			station = EclData.CAMERAS[arg].place
		"page": page = arg
		"skip": events.skip_to(float(arg))
		"to": events.skip_to({"sobral": float(contacts.sobral.c2) - 20.0, "principe": float(contacts.principe.c2) - 20.0, "darkroom": DARKROOM + 60.0, "july": clock.at(1919, 7, 18, 10), "end": clock.at(1919, 11, 6, 17)}[arg])
		"secs": roll().secs = float(arg)
		"expose": expose()
		"plan": set_plan(arg)
		"shade": shade()
		"plate": plate_at[cam] = int(arg)
		"star": star_at = int(arg)
		"measure":
			measure_all()
			_settle()
		"hold": hold_scale(arg == "1")
		"drop": toggle_drop(arg)
		"report": report()
		"zoom": (events.view as EclSourceView).act(arg)
		_: return false
	events.deck_dirty()
	return true
