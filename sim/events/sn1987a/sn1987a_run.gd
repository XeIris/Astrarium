class_name Sn1987aRun
extends EventRun

# SN 1987A observed: two neutrino detectors taping whatever happens in their water, the
# astrograph of Las Campanas on the next night, and the light curve and gas ring over the
# years after. The run holds the campaign's state; the instruments are in the files beside
# it and the console draws them. docs/physics/sn1987a.md.

const DET := {"kamioka": "kii", "imb": "imb"}
const DAY := 86400.0
const OPEN := -941.374           # 07:20 UTC
const BREAKOUT := 6175.0         # s: the shock reaches the surface (0.0715 d)
const CIRCULAR := 140000.0       # s: IAU Circular 4316, near the end of 24 February
const END := 1300.0 * DAY

var tapes := {}
## Per detector: fewest and most tubes, window (s), least distance from the wall (m).
var cuts := {"kii": {"lo": 10, "hi": 948, "width": 60.0, "wall": 0.0}, "imb": {"lo": 15, "hi": 2048, "width": 60.0, "wall": 0.0}}
var searches := {}
var picked := {}                # det → tape index in hand
var marks := {"kii": {}, "imb": {}}
var reported := {}              # det → true once taken as the burst
var fit := {}
var mass := {}
var mass_try := 0.0
var luck := {}

var page := {"kamioka": "watch", "imb": "watch", "lascampanas": "plate"}

var field := "lmc"
var minutes := 60.0
var archive: AstroPlate          # last night's
var plates: Array = []           # tonight's, the last one in hand
var shutter := {}                # {plate, from, until}
var look_at := Vector2(1800.0, 9000.0)      # ″ from the plate's centre: the microscope
var loupes := []                 # [last night's, tonight's] textures' images at look_at
var loupe_at := Vector2(INF, INF)
var discovery := {}              # {p, radec, plate}
var comps := []                  # [diameter, B, x, y]
var reading := {}
var known := false               # it is news

var survey: SnSurvey
var tail := {}
var peak := {}
var ring := {}
var ring_pts := PackedVector2Array()
var oval := {}

var conditions := {}
var _sky_t := -INF
var _task := -1
var _box := {}
var _adopt := Callable()
var busy := ""

func begin() -> void:
	clock.t = OPEN
	station = "lascampanas"
	for det: String in ["kii", "imb"]:
		var t := NeutrinoTape.new(det, seed)
		t.generate()
		tapes[det] = t
		picked[det] = -1
	survey = SnSurvey.new(seed)
	AstroPlate.prepare()
	archive = AstroPlate.at(AstroPlate.FIELDS.lmc, hash(["archive", seed]))
	archive.expose(SnData.BURST_JD - 0.316 + 0.08 - 0.0417, 7200.0)
	note("Kamiokande-II and IMB have been taping since before midnight. Las Campanas is clear.")
	# Nobody has to wait for this one, so it does not count as busy.
	_job("", func(_b): archive.develop(), func(_b): pass)

func finish() -> void:
	_settle()

func idle() -> bool:
	return _task < 0

# A check may fly the run with no stage and no deck.
func _toast(msg: String) -> void:
	if events.deck != null: events.toast(msg)

func _rate(r: float) -> void:
	if events.deck != null: events.set_rate(r)

func _mount() -> void:
	if events.deck != null: events.deck.mount_console()

# WORK OFF THE MAIN THREAD

## Run `work(box)` on a worker and `adopt(box)` here when it is done, one job at a time.
func _job(what: String, work: Callable, adopt: Callable) -> void:
	_settle()
	busy = what
	_box = {}
	_adopt = adopt
	_task = WorkerThreadPool.add_task(work.bind(_box), false, "SN 1987A: " + what)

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
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task): _settle()
	if station == "lascampanas" and (absf(clock.t - _sky_t) > 120.0 or conditions.is_empty()): _look_up()
	if _task < 0 and page.lascampanas == "blink" and loupe_at != look_at and not plates.is_empty() and plates[-1].image != null: _loupes()

func _look_up() -> void:
	_sky_t = clock.t
	var f: Dictionary = AstroPlate.FIELDS[field]
	conditions = AstroPlate.sky_at(clock.jd(), EarthFrame.radec_vec(deg_to_rad(float(f.ra)), deg_to_rad(float(f.dec))))

# THE CLOCK

func advance(t0: float, t1: float) -> void:
	if not shutter.is_empty():
		var a := maxf(t0, float(shutter.from))
		var b := minf(t1, float(shutter.until))
		if b > a: (shutter.plate as AstroPlate).expose(SnData.BURST_JD + a / DAY, b - a)
		if t1 >= float(shutter.until): _close(float(shutter.until))
	survey.observe(t0 / DAY, t1 / DAY)
	if not known and discovery.is_empty() and t1 >= CIRCULAR:
		known = true
		log.append({"t": CIRCULAR, "text": "IAU Circular 4316: Ian Shelton at Las Campanas reports a star of magnitude 5 in the Large Magellanic Cloud, 18′ west and 10′ south of 30 Doradus. Oscar Duhalde and Albert Jones saw it too.", "kind": "event"})
		events.deck_dirty()
	if not survey.hubble.is_empty() and not survey.hubble.has("e"):
		survey.take_hubble()
		log.append({"t": SnSurvey.HUBBLE_DAY * DAY, "text": "Hubble's Faint Object Camera has photographed the ring round the supernova.", "kind": "event"})
		events.deck_dirty()

func _close(at: float) -> void:
	var p: AstroPlate = shutter.plate
	shutter = {}
	log.append({"t": at, "text": "Shutter closed after %d minutes. The plate is ready to develop." % roundi(p.open_s / 60.0), "kind": ""})
	events.deck_dirty()

func stations() -> Array:
	var out := []
	for k: String in ["kamioka", "imb"]:
		var det: String = DET[k]
		var i := (tapes[det] as NeutrinoTape).last(clock.t)
		var over := clock.t > NeutrinoTape.END
		var gap: bool = det == "kii" and clock.t > NeutrinoTape.GAP[0] and clock.t < NeutrinoTape.GAP[1]
		var status := "The tape has run to its end" if over else "Stopped for upkeep, 2 min" if gap else "Taping · %d triggers so far" % (i + 1)
		if reported.has(det): status = "Burst found: %d events" % marks[det].size()
		out.append({"key": k, "name": "Kamiokande-II" if k == "kamioka" else "IMB", "where": "Kamioka, Japan" if k == "kamioka" else "Fairport Harbor, Ohio", "site": "",
			"status": status, "ok": not gap, "tip": "Kamioka mine, Japan, 1000 m under the mountain: 2140 tonnes of water and 948 light sensors" if k == "kamioka" else "Morton salt mine, Ohio, 600 m down: 6800 tonnes of water and 2048 light sensors"})
	var c := conditions
	var st := "10-inch astrograph"
	if not c.is_empty(): st = "%s at %d° · %s" % [{"lmc": "LMC", "smc": "SMC", "carina": "Carina"}[field], roundi(c.alt), "daylight" if c.sun > -0.8 else "twilight" if c.sun > -18.0 else "dark"]
	if not shutter.is_empty(): st = "Exposing · %d of %d min" % [roundi((shutter.plate as AstroPlate).open_s / 60.0), roundi(minutes)]
	elif survey.every > 0: st = "%d nights measured" % survey.points.size()
	out.append({"key": "lascampanas", "name": "Las Campanas", "where": "Atacama, Chile", "site": "lascampanas", "status": st, "ok": c.is_empty() or c.sun < -12.0 or survey.every > 0,
		"tip": "Chile, 2280 m: the 10-inch astrograph, then the photometer, and the space telescopes' data"})
	return out

func station_look(key: String) -> Dictionary:
	if key != "lascampanas": return {}
	if not ObservatorySites.SITES.has("lascampanas"): stage.observatory.set_custom(float(AstroPlate.SITE.lat), float(AstroPlate.SITE.lon), float(AstroPlate.SITE.h))
	_look_up()
	return {"place": "astrograph", "az": conditions.az, "alt": clampf(float(conditions.alt) - 26.0, 12.0, 30.0), "fov": 62.0}

func station_view(key: String) -> EventView:
	if not DET.has(key): return null
	var v := SnTankView.new()
	v.det = DET[key]
	return v

func source_view() -> EventView:
	return SnSourceView.new()

func build_console() -> EventConsole:
	return Sn1987aConsole.new()

func timeline() -> Dictionary:
	var m := [
		{"t": clock.at(1987, 2, 24, 0, 55), "label": "Dark", "tip": "Las Campanas is dark again"},
		{"t": BREAKOUT, "label": "Breakout", "tip": "The shock reaches the star's surface (model; nobody saw it)", "hidden": true},
		{"t": 0.12693 * DAY, "label": "McNaught", "tip": "Robert McNaught's films, Siding Spring: the first light on record, developed only after the news", "hidden": true},
		{"t": CIRCULAR, "label": "Circular", "tip": "IAU Circular 4316 tells everyone", "hidden": true},
		{"t": 84.5 * DAY, "label": "Maximum", "tip": "Brightest, near V 3", "hidden": true},
		{"t": 80.0 * DAY, "label": "", "tip": "The near side of a ring of gas lights up", "hidden": true},
		{"t": SnSurvey.HUBBLE_DAY * DAY, "label": "Hubble", "tip": "The Faint Object Camera's picture, 23–24 August 1990", "hidden": true},
	]
	if reported.has("imb") or reported.has("kii"): m.push_front({"t": 0.0, "label": "Neutrinos", "tip": "The burst: 07:35:41 UTC"})
	return {"t0": OPEN, "t1": END, "segments": [[OPEN, 14400.0, 1.1], [14400.0, 2.0 * DAY, 1.3], [2.0 * DAY, 30.0 * DAY, 0.7], [30.0 * DAY, 500.0 * DAY, 2.0], [500.0 * DAY, END, 1.2]], "marks": m}

func rates() -> Array:
	return [["1×", 1.0], ["1 min/s", 60.0], ["15 min/s", 900.0], ["1 d/s", DAY], ["20 d/s", 20.0 * DAY]]

func auto_rate(t: float) -> float:
	if not shutter.is_empty(): return maxf(minutes * 60.0 / 8.0, 60.0)
	if view == "source": return SnSourceView.pace(t)
	if t < 14400.0: return 300.0
	if t < 3.0 * DAY: return 1800.0
	return clampf(t / 25.0, 3600.0, 25.0 * DAY)

# THE TAPES

func det_now() -> String:
	return DET.get(station, "kii")

func tape_now() -> NeutrinoTape:
	return tapes[det_now()]

## Look through the whole tape so far with the cuts chosen.
func search(det := "") -> void:
	if det == "": det = det_now()
	var c: Dictionary = cuts[det]
	var tape: NeutrinoTape = tapes[det]
	var until := clock.t
	_job("searching the tape", func(b): b.got = tape.search(until, int(c.lo), int(c.hi), float(c.width), float(c.wall)),
		func(b):
			searches[det] = b.got
			page["kamioka" if det == "kii" else "imb"] = "search")

## How likely chance alone is to fill a window as full as the fullest, in words.
static func chance_words(expect: float) -> String:
	if expect >= 0.3: return "Chance does this about %s times on a tape this long." % ("%.0f" % expect if expect >= 10.0 else "%.1f" % expect)
	if expect >= 0.001: return "Chance would do this on about one tape in %d." % roundi(1.0 / expect)
	if expect >= 1e-30: return "Chance would do this on about one tape in 10%s." % EventPlot._sup(roundi(-U.log10(expect)))
	return "Chance practically never does this."

func look_through() -> void:
	var det := det_now()
	if not searches.has(det) or int(searches[det].best.count) == 0: return
	page[station] = "events"
	var list := listed()
	picked[det] = list[0] if not list.is_empty() else -1
	for i in list:
		if tapes[det].t[i] >= float(searches[det].best.t) - 1e-6:
			picked[det] = i
			break

## The triggers laid out for a close look: those about the fullest window.
func listed() -> PackedInt32Array:
	var det := det_now()
	if not searches.has(det): return PackedInt32Array()
	var s: Dictionary = searches[det]
	return tape_now().around(float(s.best.t), float(s.width), int(s.hi), clock.t)

func toggle_mark(i := -1) -> void:
	var det := det_now()
	if i < 0: i = int(picked[det])
	if i < 0: return
	if marks[det].has(i): marks[det].erase(i)
	else: marks[det][i] = true
	events.deck_dirty()

## Mark every trigger of the fullest window that passes the search's own cuts.
func mark_all() -> void:
	var det := det_now()
	if not searches.has(det): return
	marks[det].clear()
	var s: Dictionary = searches[det]
	for k in int(s.best.count): marks[det][int(s.sel[int(s.best.first) + k])] = true
	events.deck_dirty()

## Marked triggers whose light began outside the tank: muons, not neutrinos.
func intruders() -> int:
	var k := 0
	for i: int in marks[det_now()]: k += int(tape_now().wall[i] <= 0.0)
	return k

func marked(det: String) -> Array:
	var ids: Array = marks[det].keys()
	ids.sort()
	return ids.map(func(i): return [tapes[det].t[i], tapes[det].e[i], tapes[det].se[i]])

## Take the marked triggers as one burst: how many, how long, when.
func report() -> void:
	var det := det_now()
	var m := marked(det)
	if m.size() < 3:
		_toast("Mark at least three triggers that belong together.")
		return
	reported[det] = true
	var s: Dictionary = searches.get(det, {})
	var span: float = m[-1][0] - m[0][0]
	var stray := float(s.get("rate", 0.0)) * span
	measure(det + "_n", m.size(), sqrt(stray))
	measure(det + "_span", span, 0.0)
	# The tape's clock: seconds past 07:35.
	var at: float = clock.sec + m[0][0] + float(SnData.DETECTORS[det].off) - (7.0 * 3600.0 + 35.0 * 60.0)
	measure(det + "_time", at, float(SnData.DETECTORS[det].clock))
	note("%s: %d events in %.1f s, starting %s by its own clock. Chance alone would put about %.1f triggers like these in that time; the ± on the count is the spread of that." % ["Kamiokande-II" if det == "kii" else "IMB", m.size(), span, clock.stamp(m[0][0] + float(SnData.DETECTORS[det].off), 1).substr(11), stray], "good")

func weigh() -> void:
	var ev := {}
	for det: String in ["kii", "imb"]:
		if reported.has(det): ev[det] = marked(det)
	if ev.is_empty():
		_toast("Find the burst on a tape first.")
		return
	_job("fitting", func(b):
		b.fit = NeutrinoFit.fit(ev)
		b.mass = NeutrinoFit.mass_limit(ev, b.fit.get("t", 3.9)),
		func(b):
			fit = b.fit
			mass = b.mass
			if fit.has("none"):
				note("No temperature fits these %d events, which average %.0f MeV. Some of them are not the supernova's: go back to “Search” and cut the muons." % [fit.n, fit.mean], "bad")
				for k in ["temp", "energy", "mass"]: measured.erase(k)
				fit = {}
				return
			if fit.is_empty(): return
			measure("temp", fit.t, (fit.t_hi - fit.t_lo) * 0.5)
			measure("energy", fit.e, (fit.e_hi - fit.e_lo) * 0.5)
			if mass.has("limit") and not is_nan(mass.limit): measure("mass", mass.limit, 0.0))

## Forty more bursts drawn from the fitted temperature and energy: how far luck alone moves the answer.
func try_luck() -> void:
	if fit.is_empty(): return
	var tk := float(fit.t)
	var erg := float(fit.e) * 1e52
	var s := hash(["luck", seed, clock.t])
	_job("drawing other bursts", func(b):
		var r := RandomNumberGenerator.new()
		r.seed = s
		b.rows = []
		for i in 40:
			var ev := {"kii": NeutrinoFit.draw("kii", tk, erg, r), "imb": NeutrinoFit.draw("imb", tk, erg, r)}
			var f := NeutrinoFit.fit(ev)
			if not f.is_empty(): b.rows.append([ev.kii.size(), ev.imb.size(), f.t, f.e]),
		func(b): luck = {"rows": b.rows})

# THE PLATES

## Let the clock run to the next time the field stands well up in a dark sky.
func wait_dark() -> void:
	var f: Dictionary = AstroPlate.FIELDS[field]
	var d := EarthFrame.radec_vec(deg_to_rad(float(f.ra)), deg_to_rad(float(f.dec)))
	var t := clock.t
	for i in 300:
		var s := AstroPlate.sky_at(clock.jd() + (t - clock.t) / DAY, d)
		if s.sun < -18.0 and s.alt > 32.0:
			if t > clock.t: events.skip_to(t)
			_look_up()
			return
		t += 600.0
	_toast("That field does not come up in the dark in the next two days.")

func open_shutter() -> void:
	if not shutter.is_empty(): return
	var p := AstroPlate.at(AstroPlate.FIELDS[field], hash(["plate", seed, plates.size()]))
	plates.append(p)
	if plates.size() > 6: plates.pop_front()
	shutter = {"plate": p, "from": clock.t, "until": clock.t + minutes * 60.0}
	comps.clear()
	reading = {}
	page.lascampanas = "plate"
	note("Shutter open on the %s for %d minutes." % [p.name, roundi(minutes)])
	# Time has to pass for light to gather: about eight seconds of yours.
	if not clock.follow: _rate(maxf(minutes * 60.0 / 8.0, 60.0))

func close_shutter() -> void:
	if not shutter.is_empty(): _close(clock.t)

func plate_now() -> AstroPlate:
	return plates[-1] if not plates.is_empty() else null

func develop() -> void:
	var p := plate_now()
	if p == null or not shutter.is_empty() or p.image != null or p.open_s <= 0.0: return
	events.skip_to(clock.t + AstroPlate.DEVELOP)
	_rate(1.0)
	_job("developing", func(_b): p.develop(), func(_b):
		page.lascampanas = "blink"
		loupe_at = Vector2(INF, INF)
		note("The plate is out of the fixer."))

func _loupes() -> void:
	var p := plate_now()
	var at := look_at
	_job("", func(b): b.v = [archive.view(at, 5.0, 256, 256) if p.name == archive.name else null, p.view(at, 5.0, 256, 256)],
		func(b):
			loupes = b.v
			loupe_at = at)

## Say that the star under the crosswire was not there last night. The two plates decide.
func mark_new() -> void:
	var p := plate_now()
	if p == null or p.image == null: return
	if p.name != archive.name:
		_toast("There is no earlier plate of this field to compare with.")
		return
	var c := p.centre(look_at)
	var now := p.diameter(c)
	var then := archive.diameter(c)
	if now.is_empty():
		_toast("There is no star under the crosswire.")
		return
	if not then.is_empty() and float(now[0]) < float(then[0]) * 1.5:
		note("That star is on both plates: %d and %d micrometres across." % [roundi(then[0]), roundi(now[0])], "bad")
		_toast("That star was there last night too.")
		return
	look_at = c
	var rd := p.radec(c)
	discovery = {"p": c, "radec": rd, "um": now[0], "then": then}
	var near := rad_to_deg(acos(clampf(EarthFrame.radec_vec(deg_to_rad(rd.x), deg_to_rad(rd.y)).dot(SnData.direction()), -1.0, 1.0))) * 3600.0
	note("A new star at %02dh %04.1fm, −%d° %02d′. Last night the place held only Sanduleak −69° 202, magnitude 12, %d″ away." % [int(rd.x / 15.0), fposmod(rd.x / 15.0, 1.0) * 60.0, int(-rd.y), roundi(fposmod(-rd.y, 1.0) * 60.0), roundi(near)], "good")

## Measure a comparison star near `at` (″): one with a magnitude in the catalogue.
func add_comp(at: Vector2) -> void:
	var p := plate_now()
	if p == null or p.image == null: return
	var best := []
	var far := 900.0
	for s: Array in p.field():
		if s[2] > 9.0: break
		if not s[4]: continue
		var d := at.distance_to(Vector2(s[0], s[1]))
		if d < far:
			far = d
			best = s
	if best.is_empty():
		_toast("No catalogue star brighter than magnitude 9 there.")
		return
	for i in comps.size():
		if Vector2(comps[i][2], comps[i][3]).distance_to(Vector2(best[0], best[1])) < 5.0:
			comps.remove_at(i)
			_read()
			return
	var d := p.diameter(Vector2(best[0], best[1]))
	if d.is_empty(): return
	comps.append([d[0], best[2], best[0], best[1]])
	_read()

## The catalogue stars whose images are nearest the new star's in size, `n` of them.
func auto_comps(n := 6) -> void:
	if discovery.is_empty(): return
	var p := plate_now()
	comps.clear()
	var got := []
	for s: Array in p.field():
		if s[2] > 7.5: break
		if not s[4] or absf(s[0]) > AstroPlate.half_size().x - 1500.0 or absf(s[1]) > AstroPlate.half_size().y - 1500.0: continue
		var d := p.diameter(Vector2(s[0], s[1]))
		if not d.is_empty(): got.append([d[0], s[2], s[0], s[1]])
		if got.size() >= 14: break
	var um := float(discovery.um)
	got.sort_custom(func(a, b): return absf(log(a[0] / um)) < absf(log(b[0] / um)))
	comps = got.slice(0, n)
	_read()

func _read() -> void:
	reading = {}
	events.deck_dirty()
	if discovery.is_empty(): return
	var d := plate_now().diameter(discovery.p)
	if d.is_empty(): return
	reading = AstroPlate.calibrate(comps, d[0], d[1])
	if not reading.is_empty(): reading.um = d[0]

func take_magnitude() -> void:
	if reading.is_empty():
		_toast("Click at least three catalogue stars first.")
		return
	measure("plate_b", reading.b, reading.sigma)
	note("Photographic magnitude %.2f ± %.2f from %d comparison stars." % [reading.b, reading.sigma, comps.size()], "good")

# THE YEARS AFTER

func set_plan(n: int) -> void:
	survey.every = n
	if n > 0 and clock.t < DAY: note("The photometer's turn starts tomorrow night.")
	elif n > 0: note("Photometry every %s, weather allowing." % ("clear night" if n == 1 else "%d nights" % n))
	if n > 0 and clock.t < 400.0 * DAY and clock.rate < DAY: _rate(5.0 * DAY)
	events.deck_dirty()

func set_tail(a: float, b: float) -> void:
	tail = survey.tail(a, b, float(measured.distance.value) if measured.has("distance") else SnSurvey.LMC_KPC)
	events.deck_dirty()

func take_tail() -> void:
	if not tail.has("half"): return
	measure("half", tail.half, tail.sigma)
	measure("nickel", tail.nickel, tail.nickel_s)
	note("The light halves every %.1f ± %.1f days." % [tail.half, tail.sigma], "good")

func take_peak() -> void:
	peak = survey.peak()
	if peak.is_empty(): _toast("The maximum is not past yet, or too few nights cover it.")
	else:
		measure("peak_v", peak.v, peak.v_s)
		measure("peak_day", peak.day, peak.day_s)

func fit_ring() -> void:
	var obs := survey.iue.duplicate()
	if obs.size() < 12 or obs[-1][0] < 460.0:
		_toast("The ring is still brightening. Come back after day 460.")
		return
	_job("fitting the ring", func(b): b.r = SnSurvey.fit_ring(obs), func(b):
		ring = b.r
		if ring.is_empty(): return
		measure("radius", ring.radius, ring.radius_s)
		measure("tilt", ring.tilt, ring.tilt_s)
		_distance())

func ring_click(p: Vector2) -> void:
	if not survey.hubble.has("e"): return
	ring_pts.append(survey.ridge(p))
	oval = SnSurvey.ellipse(ring_pts)
	_distance()
	events.deck_dirty()

## Follow the ridge all the way round, starting from an ellipse through the clicks or, with
## too few, a circle as wide as the brightest ring of light.
func trace_ring() -> void:
	if not survey.hubble.has("e"): return
	var e := oval
	if e.is_empty():
		_toast("Click five or more places on the ring first.")
		return
	ring_pts = PackedVector2Array()
	for k in 32:
		var a := k / 32.0 * TAU
		ring_pts.append(survey.ridge((e.axis as Vector2) * cos(a) * float(e.a) + (e.axis as Vector2).orthogonal() * sin(a) * float(e.b), 0.12))
	oval = SnSurvey.ellipse(ring_pts)
	_distance()
	events.deck_dirty()

func _distance() -> void:
	if oval.is_empty(): return
	measure("theta", oval.a, oval.a_s)
	if ring.is_empty(): return
	var d := SnSurvey.distance(ring.radius, ring.radius_s, oval.a, oval.a_s)
	measure("distance", d[0], d[1])

# WHAT TO DO NEXT, AND WHAT IT CAME TO

func hint() -> String:
	if busy != "": return "Working: %s." % busy
	if DET.has(station): return _hint_tape()
	if not shutter.is_empty(): return "Light is gathering. The shutter closes by itself after %d minutes." % roundi(minutes)
	var p := plate_now()
	if discovery.is_empty() and not known:
		if p == null or p.name != archive.name:
			if conditions.is_empty() or conditions.sun > -18.0 or conditions.alt < 30.0: return "Press “Wait for dark”, then photograph the Large Magellanic Cloud, a small galaxy beside ours."
			return "It is dark. Choose an exposure of about an hour and press “Open the shutter”."
		if p.image == null: return "Press “Develop”. It takes twenty minutes in the dark."
		if p.mid_jd() < SnData.BURST_JD + BREAKOUT / DAY: return "Compare tonight's plate with last night's. If nothing has changed, take another tomorrow night."
		return "Blink the two plates. One star is there tonight and was not there last night. Click it, then press “This one is new”."
	if not discovery.is_empty() and not measured.has("plate_b"): return "Find its brightness: click catalogue stars whose images are a little larger and a little smaller, then press “Take this magnitude”."
	if not reported.has("kii"): return "A star has exploded. Its core must have collapsed hours earlier, with a flash of neutrinos. Go to Kamiokande-II and search its tape."
	if not reported.has("imb"): return "One detector could be fooled. See whether IMB in Ohio caught the same burst."
	if measured.is_empty() or not measured.has("temp"): return "Both detectors saw it. At either one, open “Weigh” and find how hot the collapse was."
	if survey.every == 0 and not measured.has("half"): return "Now follow the light. On the “Light curve” page choose how often to measure it and let the months pass."
	if not measured.has("half"):
		if clock.t < 260.0 * DAY: return "Let time run. After the maximum the light settles into a steady fade; you need about 100 days of that."
		return "Drag across the straight, fading part of the light curve and press “Take this half-life”."
	if clock.t < SnSurvey.HUBBLE_DAY * DAY:
		if not measured.has("radius") and clock.t > 460.0 * DAY: return "On the “Ring” page, fit the glow of the gas ring that the flash lit up."
		return "Let the years pass, to Hubble's picture in August 1990."
	if not measured.has("radius"): return "On the “Ring” page, fit the dates at which the ring's near and far sides lit up."
	if not measured.has("distance"): return "Click five places on the ring in Hubble's picture, then press “Trace it all round”."
	return "You have the star's death from its core to its distance. Compare your numbers with the published ones, or run it again with a different sky."

func _hint_tape() -> String:
	var det := det_now()
	var who := "Kamiokande-II" if det == "kii" else "IMB"
	if clock.t < 20.0: return "This is %s's water, and every flash goes on tape. Nothing announces a supernova here. Let the clock run past 07:36, or go on to the telescope first." % who
	if not searches.has(det): return "Search the tape for a burst: many small flashes close together. Cosmic-ray muons light hundreds of tubes, so limit the search to fewer than 100."
	var s: Dictionary = searches[det]
	if reported.has(det):
		if not reported.has("kii") or not reported.has("imb"): return "One detector could be fooled. Search the other one's tape too."
		if fit.is_empty(): return "Open “Weigh” and fit the temperature and the energy of the burst."
		return "The neutrinos came hours before the light. Go back to Las Campanas and follow the supernova as it fades."
	if float(s.expect) > 0.01:
		if int(s.hi) > 150: return "Muons swamp this. Set the most tubes to about 100 and search again."
		return "Chance can still do this. Try about 20 tubes at least and a window of about 10 seconds."
	if marks[det].is_empty(): return "That is no accident. Press “Look through it” and mark the triggers that belong to the burst."
	if det == "imb": return "Look at each one on the wall map. A muon that clipped a corner came from outside the tank: leave it out. Then press “This is the burst”."
	return "Look at each one on the wall map, and at the stragglers after the window. When the marked ones convince you, press “This is the burst”."

func results() -> Array:
	var b := SnData.mag("B", (plate_now().mid_jd() if plate_now() != null and not discovery.is_empty() else SnData.BURST_JD + 0.804) - SnData.BURST_JD)
	return [
		{"key": "kii_n", "label": "Events, Kamiokande-II", "unit": "", "published": 11.0, "sigma": 0.0, "source": "Hirata et al. 1987, 1988", "digits": 0, "tip": "Hirata et al. 1987, 1988: 12 triggers, one of them background. Your ± is the spread of the chance triggers expected in that time"},
		{"key": "kii_time", "label": "Burst past 07:35 there", "unit": "s", "published": 41.374, "sigma": 0.0, "source": "IMB's clock. Kamiokande-II's own was set by hand, to a minute", "digits": 0},
		{"key": "imb_n", "label": "Events, IMB", "unit": "", "published": 8.0, "sigma": 0.0, "source": "Bratton et al. 1988", "digits": 0, "tip": "Bratton et al. 1988. Your ± is the spread of the chance triggers expected in that time"},
		{"key": "imb_time", "label": "Burst past 07:35 there", "unit": "s", "published": 41.374, "sigma": 0.05, "source": "Bratton et al. 1988, clock good to 50 ms", "digits": 2},
		{"key": "temp", "label": "Antineutrino temperature", "unit": "MeV", "published": 3.9, "sigma": [0.3, 0.5], "source": "Vissani 2015", "digits": 1},
		{"key": "energy", "label": "Energy in them", "unit": "×10⁵² erg", "published": 4.8, "sigma": [1.0, 2.3], "source": "Vissani 2015, at 50 kpc; six kinds of neutrino carry about six times this", "digits": 1},
		{"key": "mass", "label": "Neutrino mass, at most", "unit": "eV", "published": 5.7, "sigma": 0.0, "source": "Loredo & Lamb 2002, 95 %", "digits": 1, "tip": "Loredo & Lamb 2002, 95 %. They also weighed how likely each event was to be background, which tightens it"},
		{"key": "plate_b", "label": "Plate magnitude (B)", "unit": "", "published": b, "sigma": 0.15, "source": "The published light curve at your plate's time (Shelton 1993 had 5.0)", "digits": 2},
		{"key": "peak_v", "label": "Brightest, V", "unit": "", "published": 2.96, "sigma": 0.03, "source": "SAAO: Catchpole et al. 1987", "digits": 2},
		{"key": "half", "label": "Half-life in the tail", "unit": "d", "published": 77.2, "sigma": 0.0, "source": "Cobalt-56 in the laboratory: 77.2 days", "digits": 1},
		{"key": "nickel", "label": "Nickel made", "unit": "M☉", "published": 0.071, "sigma": 0.003, "source": "Seitenzahl et al. 2014", "digits": 3},
		{"key": "radius", "label": "Ring radius", "unit": "light days", "published": 240.5, "sigma": 3.1, "source": "Panagia 2003: 6.23 × 10¹⁷ cm", "digits": 0},
		{"key": "tilt", "label": "Ring tilt", "unit": "°", "published": 42.8, "sigma": 2.6, "source": "Panagia et al. 1991", "digits": 0},
		{"key": "theta", "label": "Ring radius on the sky", "unit": "″", "published": 0.808, "sigma": 0.017, "source": "Panagia 2003", "digits": 3},
		{"key": "distance", "label": "Distance", "unit": "kpc", "published": 51.4, "sigma": 1.2, "source": "Panagia 2003", "digits": 1},
	]

func act(action: String, arg: String) -> bool:
	_settle()
	match action:
		"station":
			if events.deck != null: events.select_station(arg)
			else: select_station(arg)
		"page":
			page[station] = arg
			_mount()
		"cut":
			var k := arg.get_slice("=", 0)
			if not cuts[det_now()].has(k): return false
			cuts[det_now()][k] = int(arg.get_slice("=", 1)) if k in ["lo", "hi"] else float(arg.get_slice("=", 1))
		"search": search()
		"look": look_through()
		"pick":
			var l := listed()
			if int(arg) < l.size(): picked[det_now()] = l[int(arg)]
		"mark": toggle_mark()
		"mark_all": mark_all()
		"burst": report()
		"weigh": weigh()
		"luck": try_luck()
		"dark": wait_dark()
		"field":
			if not AstroPlate.FIELDS.has(arg): return false
			field = arg
			conditions = {}
		"minutes": minutes = clampf(float(arg), 1.0, 240.0)
		"open": open_shutter()
		"close": close_shutter()
		"expose":
			open_shutter()
			events.skip_to(clock.t + minutes * 60.0)
		"develop": develop()
		"aim": look_at = Vector2(float(arg.get_slice(",", 0)), float(arg.get_slice(",", 1))) * 3600.0
		"new": mark_new()
		"comp": add_comp(Vector2(float(arg.get_slice(",", 0)), float(arg.get_slice(",", 1))) * 3600.0)
		"comps": auto_comps(maxi(int(arg), 3))
		"magnitude": take_magnitude()
		"plan": set_plan(int(arg))
		"tail":
			set_tail(float(arg.get_slice(",", 0)), float(arg.get_slice(",", 1)))
			take_tail()
		"peak": take_peak()
		"ring": fit_ring()
		"ring_at": ring_click(Vector2(float(arg.get_slice(",", 0)), float(arg.get_slice(",", 1))))
		"trace": trace_ring()
		"skip": events.skip_to(float(arg))
		"distance": if events.view != null: events.view.set_distance(float(arg))
		"zoom": return events.view is SnSourceView and (events.view as SnSourceView).jump(arg)
		_: return false
	_settle()
	events.deck_dirty()
	return true
