class_name Gw170817Run
extends EventRun

# GW170817 observed: Fermi's burst monitor and three interferometers in the first minutes, then a
# 1 m telescope in Chile with an hour or two before the right patch of sky sets, then a week and a half of nights on
# whatever was found. The run holds the campaign's state; the instruments are in the files
# beside it and the consoles draw them. docs/physics/kilonova.md.

const DAY := 86400.0
const OPEN := -150.0
const END := 13.0 * DAY
const SITE_DET := {"hanford": "H1", "livingston": "L1", "cascina": "V1"}
## s: LIGO's automatic search lists Hanford's signal, about 12:47 UTC; the first notice to
## observers, 13:08:17 (docs/physics/kilonova.md#the-day).
const LISTED := 360.0
const NOTICE := 1633.0
## The time that search gave, 12:41:04.446.
const LISTED_AT := 0.016
## χ² per degree past which a match is no chirp: a clean one gives 1, half a second cut out of one 3 to 8.
const MISFIT := 20.0
## Enough data after the merger for the stretch the filters read.
const TAPE := 16.0
## Fermi's trigger is worked through in pieces of 16 bins.
const WATCH := 0.512
const LIGHT := ["B", "V", "g", "r", "i"]
## Bands other telescopes measured (Drout, Cowperthwaite, Tanvir, Smartt and others, 2017).
const OTHERS := ["u", "z", "Y", "J", "H", "K"]

var page := {"fermi": "watch", "gw": "strain", "lascampanas": "plan"}

var gbm: Gbm
var dets := {}                  # detector → chosen
var band := "50-300"
var bin := 8                    # of 32 ms
var arm := {"band": "50-300", "width": 0.0, "sigma": 4.5}   # width 0: every one of Gbm.WINDOWS at once
var trigger := {}               # what the flight software caught
var _watched := floorf(OPEN / WATCH) * WATCH
var looked := NAN               # the middle of the burst page's stretch of time
var stretch := []               # [a, b], the player's choice on it
var burst := {}
var gamma := {}

var strain: KnStrain
var gates := {"H1": [], "L1": [], "V1": []}
var gate_half := 0.1
var gate_ramp := 0.5
var span := 30.0                # s of spectrogram
var pictures := {}              # det → {key, tex, t0, t1}
var mc_try := 1.25
var tc := NAN                   # where the track ends, as listed or as clicked
var scan := []
var verdict := ""              # what the last search came to, when it found nothing
var mc := {}
var heard := []
var use_virgo := true
var use_gamma := false
var maps := {}                  # two, three, gamma: GwSky maps; <name>_img: their pictures
var far := []                   # Mpc: 5, 16, 50, 84, 95%

var hunt: SwopeHunt
var order := "best"
var exposure := 60.0
var night_exposure := 180.0
var night_bands := {"B": true, "V": true, "g": true, "r": true, "i": true}
var every := false
var _booked := {}               # evenings already asked for
var shown := -1                 # the frame in the viewer…
var which := 0                  # …and which of its galaxies
var cut := {}                   # {key, tex: [3], data}
var over := {}                  # {id, tex}
var mark := {}
var found := {}                 # the reported source
var light := []                 # [{band, t, m, err, snr, limit, evening}]
var nights := []                # blackbodies per evening
var ir := true
var ejecta := {}
var h0 := {}

var conditions := {}
var _sets := NAN
var _sky_t := -INF
var _task := -1
var _box := {}
var _adopt := Callable()
var _wait := []                 # jobs after this one
var busy := ""

func begin() -> void:
	clock.t = OPEN
	station = "fermi"
	gbm = Gbm.new(seed)
	var jd := KnData.DAY0 + KnData.SEC0 / DAY
	var off := SpaceVantage.saa_passages("fermi", jd, jd + 0.02)
	gbm.until = (float(off[0][0]) - jd) * DAY if not off.is_empty() else 134.0
	for d: String in Gbm.NAI: dets[d] = true
	strain = KnStrain.new(seed)
	hunt = SwopeHunt.new(seed)
	SwopeHunt.prepare()
	note("Fermi's burst monitor is watching. LIGO Hanford, LIGO Livingston and Virgo are recording.")

func finish() -> void:
	_wait.clear()
	_settle()

func idle() -> bool:
	return _task < 0 and _wait.is_empty()

# A check may fly the run with no stage and no deck.
func toast(msg: String) -> void:
	if events != null and events.deck != null: events.toast(msg)

func remount() -> void:
	if events != null and events.deck != null: events.deck.mount_console()

func note_at(t: float, text: String, kind := "") -> void:
	log.append({"t": t, "text": text, "kind": kind})
	events.deck_dirty()

# WORK OFF THE MAIN THREAD

## Run `work(box)` on a worker and `adopt(box)` here when it is done, one job at a time, in order.
func _job(what: String, work: Callable, adopt: Callable) -> void:
	_wait.append([what, work, adopt])
	if _task < 0: _next_job()

func _next_job() -> void:
	if _task >= 0 or _wait.is_empty(): return
	var j: Array = _wait.pop_front()
	busy = j[0]
	_box = {}
	_adopt = j[2]
	_task = WorkerThreadPool.add_task((j[1] as Callable).bind(_box), false, "GW170817: " + busy)

func _collect() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	busy = ""
	var f := _adopt
	_adopt = Callable()
	f.call(_box)
	events.deck_dirty()

## Wait for everything asked for.
func _settle() -> void:
	while _task >= 0 or not _wait.is_empty():
		if _task >= 0: _collect()
		_next_job()

func tick(_dt: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task): _collect()
	if _task < 0: _next_job()
	if absf(clock.t - _sky_t) > 60.0 or conditions.is_empty(): _look_up()
	if stage != null and station == "lascampanas" and view == "site" and stage.observatory.active and stage.observatory.site_scene != null and stage.observatory.site_key == "lascampanas":
		stage.observatory.site_scene.aim(0, float(conditions.az), clampf(float(conditions.alt), 15.0, 90.0))

func _look_up() -> void:
	_sky_t = clock.t
	conditions = SwopeHunt.sky(clock.t, _facing())

## What the telescope is looking at, or would.
func _facing() -> DVec3:
	if not hunt.now.is_empty(): return hunt.now.dir
	if not found.is_empty(): return found.dir
	if not hunt.plan.is_empty(): return hunt.plan[0].dir
	return EarthFrame.radec_vec(deg_to_rad(196.0), deg_to_rad(-21.0))

# THE CLOCK

func advance(t0: float, t1: float) -> void:
	# The flight software's windows start on a fixed grid, so the clock's steps do not matter to it.
	var widths: Array = Gbm.WINDOWS if arm.width == 0.0 else [float(arm.width)]
	if trigger.is_empty() and t1 > _watched + WATCH + float(widths[-1]):
		var to := minf(t1, gbm.until) - float(widths[-1])
		var end := _watched + floorf((to - _watched) / WATCH) * WATCH
		if end > _watched:
			trigger = gbm.first(_watched, end, arm.band, widths, arm.sigma)
			_watched = end
		if not trigger.is_empty():
			note_at(trigger.t, "Fermi's monitor has triggered itself: %s above %.1fσ in %d ms. A notice goes round the world in %d s." % [_and(trigger.det.map(func(d): return d[0])), arm.sigma, roundi(trigger.width * 1000.0), int(Gbm.NOTICE)], "event")
			if is_nan(looked): looked = trigger.t
	if t0 < LISTED and t1 >= LISTED:
		note_at(LISTED, "LIGO's automatic search lists a signal in Hanford at 12:41:04.4, like two neutron stars. Livingston is not on the list: something loud sits on its data there.", "event")
		if is_nan(tc): tc = LISTED_AT
		if is_nan(looked): looked = LISTED_AT + 2.0
		if trigger.is_empty(): note_at(LISTED, "Fermi's monitor sent no notice, but its data are on the ground: look round the same moment.")
	if t0 < NOTICE and t1 >= NOTICE: note_at(NOTICE, "The first notice goes to observers: two neutron stars, one detector, no place yet. The Sun sets in Chile at 22:21 UTC, and the search area follows it down.", "event")
	_nights(t0, t1)

## The telescope's part of a stretch of time, evening by evening.
func _nights(t0: float, t1: float) -> void:
	var t := t0
	for n in range(SwopeHunt.evening(t0), SwopeHunt.evening(t1) + 1):
		if every and not found.is_empty() and not _booked.has(n):
			var d := hunt.dusk(n)
			if d >= t0 and d < t1 and d > float(found.t):
				_take(hunt.advance(t, d))
				t = d
				_book(n)
	_take(hunt.advance(t, t1))

func _take(got: Array) -> void:
	if got.is_empty(): return
	var follow := got.filter(func(f): return f.follow)
	if follow.size() < got.size() and shown < 0: show_frame(got.filter(func(f): return not f.follow)[0].id)
	if not follow.is_empty(): _photometry(follow)
	events.deck_dirty()

static func _and(a: Array) -> String:
	if a.size() < 2: return "" if a.is_empty() else str(a[0])
	return ", ".join(a.slice(0, -1)) + " and " + str(a[-1])

func stations() -> Array:
	var st := "Counting gamma rays" if clock.t < gbm.until else "Data on the ground"
	if clock.t < gbm.until and not trigger.is_empty() and clock.t < trigger.t + 60.0: st = "Triggered"
	if not burst.is_empty(): st = "Burst measured"
	var out := [{"key": "fermi", "name": "Fermi burst monitor", "where": "low Earth orbit", "site": "fermi", "status": st, "ok": true, "tip": "Fourteen crystals 540 km up that count gamma rays from the whole sky"}]
	for k: String in SITE_DET:
		var det: String = SITE_DET[k]
		var s := "Recording" if clock.t < LISTED else "Listed by the search" if det == "H1" else "A glitch on the data" if det == "L1" else "Not listed"
		if not gates[det].is_empty(): s = "%d cut out" % gates[det].size()
		for h: Dictionary in heard:
			if h.det == det: s = "SNR %.1f" % h.snr if not h.quiet else "SNR %.1f: nothing stands out" % h.snr
		out.append({"key": k, "name": GwDetector.DET[det].name, "where": ObservatorySites.SITES[k].where, "site": k, "status": s, "ok": det != "L1" or clock.t < LISTED or not gates.L1.is_empty(),
			"tip": "Laser interferometer, arms %d km long" % int(GwDetector.DET[det].km)})
	var c := conditions
	var w := "Swope 1 m telescope"
	if not c.is_empty(): w = "Daylight" if c.sun > -0.8 else "Twilight" if c.sun > SwopeHunt.SUN else "Field at %d°" % roundi(c.alt) if c.alt > SwopeHunt.LOW else "Field has set"
	if not hunt.now.is_empty(): w = "Exposing · %d waiting" % hunt.plan.size() if clock.t < hunt.now.close else "Reading out · %d waiting" % hunt.plan.size()
	elif not light.is_empty(): w = "%d measurements" % light.size()
	out.append({"key": "lascampanas", "name": "Swope 1 m, Las Campanas", "where": "Atacama, Chile", "site": "lascampanas", "status": w, "ok": c.is_empty() or c.sun < SwopeHunt.SUN and c.alt > SwopeHunt.LOW,
		"tip": "A 1 m telescope whose camera sees half a degree at a time"})
	return out

func station_look(key: String) -> Dictionary:
	if key == "fermi": return {"az": 180.0, "alt": -15.0, "fov": 60.0}
	if key != "lascampanas":
		var v: Dictionary = Facilities.DATA[key].view
		return {"az": v.az, "alt": v.alt, "fov": 62.0}
	_look_up()
	return {"az": 222.0, "alt": 14.0, "fov": 62.0}

func select_station(key: String) -> void:
	station = key
	_sky_t = -INF

func source_view() -> EventView:
	var path := "res://sim/events/kilonova/kn_source_view.gd"
	return (load(path) as GDScript).new() if ResourceLoader.exists(path) else null

func build_console() -> EventConsole:
	return Gw170817Console.new()

func timeline() -> Dictionary:
	var m := []
	if clock.t >= LISTED or not mc.is_empty(): m.append({"t": 0.0, "label": "Merger", "tip": "12:41:04.4 UTC, when the wave reached the Earth"})
	m.append({"t": LISTED, "label": "H1 listed", "tip": "LIGO's automatic search, about 12:47 UTC", "hidden": true})
	m.append({"t": NOTICE, "label": "Notice", "tip": "13:08:17 UTC", "hidden": true})
	for n in 12:
		var d := hunt.dusk(n)
		m.append({"t": d, "label": "Dusk" if n == 0 else "Night %d" % (n + 1), "tip": "The Sun is 12° down at Las Campanas: %s UTC" % clock.stamp(d, -1).substr(5)})
	if is_nan(_sets): _sets = hunt.lowest(0, EarthFrame.radec_vec(deg_to_rad(197.0), deg_to_rad(-22.0)))
	m.append({"t": _sets, "label": "Sets", "tip": "The middle of the search area sinks below 19.5°"})
	return {"t0": OPEN, "t1": END, "segments": [[OPEN, 30.0, 0.9], [30.0, 3600.0, 0.5], [3600.0, 36000.0, 0.5], [36000.0, 48600.0, 1.7], [48600.0, 3.0 * DAY, 1.1], [3.0 * DAY, END, 1.4]], "marks": m}

func rates() -> Array:
	return [["1×", 1.0], ["10 s/s", 10.0], ["1 min/s", 60.0], ["10 min/s", 600.0], ["1 h/s", 3600.0], ["6 h/s", 21600.0]]

func auto_rate(t: float) -> float:
	if view == "source": return KnRates.pace(t)
	if t < -12.0: return 12.0
	if t < 8.0: return 1.0
	if t < LISTED: return 40.0
	var n := SwopeHunt.evening(t)
	var d := hunt.dusk(n)
	if not hunt.now.is_empty(): return 35.0
	if not hunt.plan.is_empty(): return 35.0 if t >= d - 30.0 else clampf((d - t) / 3.0, 60.0, 7200.0)
	if t < d: return clampf((d - t) / 3.0, 60.0, 5400.0)
	# Nobody asked the telescope for anything: the night goes by, but slowly enough to do so.
	return 60.0 if found.is_empty() and t < d + 9000.0 else 7200.0

# THE GAMMA RAYS

func chosen() -> Array:
	return Gbm.NAI.filter(func(d): return dets[d])

func toggle_det(d: String) -> void:
	dets[d] = not dets[d]
	events.deck_dirty()

func choose_dets(list: Array) -> void:
	for d: String in Gbm.NAI: dets[d] = list.has(d)
	events.deck_dirty()

## The stretch of light curve the burst page shows.
func burst_window() -> Array:
	var c := looked if not is_nan(looked) else clampf(clock.t - 8.0, OPEN + 12.0, gbm.until - 8.0)
	return [c - 8.0, minf(c + 8.0, minf(clock.t, gbm.until))]

func pick_stretch(a: float, b: float) -> void:
	stretch = [a, b]
	events.deck_dirty()

func measure_burst() -> void:
	if stretch.is_empty():
		toast("Drag across the burst first.")
		return
	var on := chosen()
	if on.is_empty():
		toast("No detector is switched on.")
		return
	if stretch[1] + 34.0 > minf(clock.t, gbm.until):
		toast("The background after it is still being recorded: wait half a minute.")
		return
	var a: float = stretch[0]
	var b: float = stretch[1]
	var bnd := band
	_job("measuring the burst", func(x):
		var c := gbm.around(on, bnd, a, b)
		x.net = c.net; x.err = c.err
		x.fit = Gbm.fit_pulse(c, a, b, seed)
		x.snr = x.fit.sure
		x.t90 = Gbm.t90(gbm.around(on, bnd, x.fit.start - 0.5, x.fit.start + 3.0), x.fit.start - 0.5, x.fit.start + 3.0)[0]
		var soft := gbm.around(on, "10-50", a, b)
		var hard := gbm.around(on, "50-300", a, b)
		x.ratio = hard.net / maxf(soft.net, 1.0),
	func(x):
		burst = x
		burst.dets = on
		burst.band = bnd
		if not x.fit.ok or x.snr < 5.0:
			burst.weak = true
			note("That stretch holds %.1fσ in %s keV: too little to call a burst." % [x.snr, bnd.replace("-", "–")], "bad")
			measured.erase("delay")
			return
		note("Gamma-ray burst: it starts at %s UTC, ± %d ms." % [clock.stamp(x.fit.start, 2).substr(11), roundi(x.fit.sigma * 1000.0)], "good")
		_delay())

## Seconds from the wave to the gamma rays, once both are timed.
func _delay() -> void:
	if burst.is_empty() or burst.get("weak", false) or heard.is_empty(): return
	var t := merger()
	if is_nan(t[0]): return
	var d: float = burst.fit.start - t[0]
	var s := sqrt(pow(burst.fit.sigma, 2.0) + t[1] * t[1])
	measure("delay", d, s, speed_limit(d))

## The merger at the Earth's centre: [s, σ]. The best direction found gives each detector's share of the Earth's radius.
func merger() -> Array:
	var loud := heard.filter(func(k): return not k.quiet)
	if loud.is_empty(): return [NAN, NAN]
	var dir := place()
	var f := GwDetector.frame(clock.day + clock.sec / DAY)
	var w := 0.0
	var s := 0.0
	for k: Dictionary in loud:
		var e := 1.0 / pow(GwSearch.timing(k), 2.0)
		w += e
		s += e * (k.t - (GwDetector.delay(GwDetector.placed(k.det, f), dir) if dir != null else 0.0))
	return [s / w, 0.001 if dir != null else 0.012]

## What the delay says of the two speeds, over 26 Mpc, the near end of the wave's own distance.
static func speed_limit(d: float) -> String:
	var way := 26.0 * 3.0857e22 / 299792458.0
	return "speeds equal to %d parts in 10¹⁵" % roundi(maxf(absf(d), absf(d - 10.0)) / way * 1e15)

func locate_gamma() -> void:
	if burst.is_empty() or burst.get("weak", false):
		toast("Measure the burst first.")
		return
	var a: float = burst.fit.start - 0.05
	var b: float = burst.fit.start + 0.7
	_job("weighing the detectors' rates", func(x):
		x.map = gbm.locate("50-300", a, b)
		x.img = GwSkyMap.paint(GwSky.grid(x.map), PI),
	func(x):
		gamma = x.map
		maps.gamma = x.map
		maps.gamma_img = ImageTexture.create_from_image(x.img)
		note("The detectors' rates put the burst inside %d square degrees." % roundi(x.map.a90), "good")
		if maps.has("three"): _combine())

# THE WAVE

func det_now() -> String:
	return SITE_DET.get(station, "L1")

func has_tape() -> bool:
	return clock.t >= TAPE

## Ask for a detector's spectrogram as it stands.
func draw_picture(det: String) -> void:
	if not has_tape(): return
	var t1 := minf(span * 0.04 + 0.4, 4.0)
	var mid := tc if not is_nan(tc) else 0.0
	var key := str([gates[det], span, mid])
	if pictures.get(det, {}).get("key", "") == key or pictures.get(det, {}).get("asked", "") == key: return
	if not pictures.has(det): pictures[det] = {}
	pictures[det].asked = key
	var g: Array = gates[det].duplicate(true)
	var wide := span
	_job("drawing the spectrogram", func(x):
		var p := strain.prepare(det, g)
		x.m = KnStrain.picture(p, mid - wide, mid + t1, 25.0, 700.0, 110)
		x.img = KnStrain.paint(x.m),
	func(x):
		pictures[det] = {"key": key, "asked": key, "tex": ImageTexture.create_from_image(x.img), "t0": x.m.t0, "t1": x.m.t1})

func cut_glitch(t: float) -> void:
	var g: Array = gates[det_now()]
	g.append([t, gate_half, gate_ramp])
	note("%s: data within %d ms of %s cut out, eased in over %.2f s." % [GwDetector.DET[det_now()].name, roundi(gate_half * 1000.0), clock.stamp(t, 2).substr(11), gate_ramp])

func uncut() -> void:
	gates[det_now()] = []
	events.deck_dirty()

## Try a spread of chirp masses round the one on the slider.
func search() -> void:
	if not has_tape():
		toast("The data are still coming in.")
		return
	if is_nan(tc):
		toast("Nobody knows where to look yet: click the end of the track on a spectrogram, or wait for the automatic search.")
		return
	var g := gates.duplicate(true)
	var c := mc_try
	var at := tc
	var s := seed
	_job("trying 61 chirp masses", func(x):
		var preps := KnStrain.spread(3, func(i): return strain.prepare(KnStrain.DETS[i], g[KnStrain.DETS[i]]))
		var two := [preps[0], preps[1]]
		x.scan = KnStrain.scan(two, c, 0.02, 61, at, 0.03)
		var best: Dictionary = x.scan[0]
		for q: Dictionary in x.scan:
			if q.net > best.net: best = q
		x.best = best
		if best.net < 8.0: return
		var r := KnStrain.refine(two, best.mc, at)
		x.fine = KnStrain.refine(two, r.mc[0], at, true)
		x.heard = KnStrain.arrivals(preps, x.fine.best, at),
	func(x):
		scan = x.scan
		verdict = ""
		if not x.has("fine"):
			mc = {}
			heard = []
			verdict = "No chirp mass between %.2f and %.2f stands out of the noise. Move the slider so that the curve lies along the track." % [c - 0.02, c + 0.02]
			note(verdict, "bad")
			return
		var worst: Dictionary = x.heard[0] if x.heard[0].chi > x.heard[1].chi else x.heard[1]
		if worst.chi > MISFIT:
			mc = {}
			heard = []
			verdict = "A match %d times the noise at %s, but it does not build up over a minute as a chirp does: χ² is %d where 1 is good. That is a glitch. Cut it out." % [roundi(worst.snr), GwDetector.DET[worst.det].name, roundi(worst.chi)]
			note(verdict, "bad")
			return
		mc = x.fine
		heard = x.heard
		maps = {"gamma": maps.gamma, "gamma_img": maps.gamma_img} if maps.has("gamma") else {}
		far = []
		mc_try = snappedf(mc.mc[0], 0.0001)
		measure("mc", mc.mc[0], maxf(mc.mc[1], 0.00003), "in the detectors' frame")
		note("Chirp mass %.4f Suns. Hanford %.1f, Livingston %.1f, Virgo %.1f times the noise." % [mc.mc[0], heard[0].snr, heard[1].snr, heard[2].snr], "good")
		locate())

func locate() -> void:
	var loud := heard.filter(func(k): return not k.quiet)
	var quiet := heard.filter(func(k): return k.quiet)
	if loud.size() < 2:
		note("Only one detector heard it well enough to time. One arrival gives no direction.", "bad")
		return
	var jd := clock.day + clock.sec / DAY
	var s := seed
	_job("asking where it came from", func(x):
		# Both LIGO sites first, then the third.
		var pair := loud.filter(func(k): return k.det != "V1")
		if pair.size() < 2: pair = loud
		x.two = GwSky.locate(pair, jd, 1.0, 400, s)
		var rest := quiet + loud.filter(func(k): return not pair.has(k))
		x.three = KnSky.locate(pair, rest, x.two, jd, 2, 200, s) if not x.two.pix.is_empty() else x.two
		for k: String in ["two", "three"]: x[k + "_img"] = GwSkyMap.paint(GwSky.grid(x[k]), PI),
	func(x):
		if x.three.pix.is_empty():
			note("No direction fits these arrival times. One of them is wrong.", "bad")
			return
		for k: String in ["two", "three"]:
			maps[k] = x[k]
			maps[k + "_img"] = ImageTexture.create_from_image(x[k + "_img"])
		far = GwSky.quantiles(x.three.dist, [0.05, 0.16, 0.5, 0.84, 0.95])
		measure("area", x.three.a90, 0.0)
		measure("dist", far[2], [far[2] - far[0], far[4] - far[2]])
		note("The two LIGO sites leave %d square degrees. Virgo's near silence cuts that to %d, about %d million light years away." % [roundi(x.two.a90), roundi(x.three.a90), roundi(far[2] * 3.2616)], "good")
		if maps.has("gamma"): _combine()
		_delay()
		_rank_t = -1)

func _combine() -> void:
	var a: Dictionary = maps.three
	var b: Dictionary = maps.gamma
	_job("adding the gamma rays", func(x):
		x.map = KnSky.product(a, b)
		if not x.map.pix.is_empty(): x.img = GwSkyMap.paint(GwSky.grid(x.map), PI),
	func(x):
		if x.map.pix.is_empty(): return
		maps.all = x.map
		maps.all_img = ImageTexture.create_from_image(x.img))

## The map the telescope works from, or {}.
func chart() -> Dictionary:
	if use_gamma and maps.has("all"): return maps.all
	return maps.get("three" if use_virgo else "two", {})

func chart_name() -> String:
	return "all" if use_gamma and maps.has("all") else "three" if use_virgo else "two"

## The middle of the likeliest tenth, or the reported source, or null.
func place() -> DVec3:
	if not found.is_empty(): return found.dir
	var m := chart()
	if m.is_empty() or m.pix.is_empty(): return null
	var c := DVec3.new()
	for q: Dictionary in m.pix:
		c = c.add((q.dir as DVec3).scaled(q.p))
		if q.sum > 0.1: break
	return c.normalized()

# THE HUNT

var _rank := PackedFloat64Array()
var _rank_t := -1
var _rank_key := ""

## Each catalogue galaxy's worth under the order chosen, adding up to 1.
func weights() -> PackedFloat64Array:
	var key := str([order, chart_name(), far, maps.has(chart_name()), mc.get("mc", [])])
	if key == _rank_key: return _rank
	_rank_key = key
	var m := chart()
	var grid := GwSky.grid(m) if not m.is_empty() and not m.pix.is_empty() else {}
	var dens := {}
	if not grid.is_empty():
		for q: Dictionary in m.pix: dens[int((PI * 0.5 - q.dec) / PI * grid.bands) * 1000 + int(q.ra / TAU * maxi(roundi(360.0 / m.step * cos(q.dec)), 1))] = q.p / q.get("omega", 1.0)
	var out := PackedFloat64Array()
	var sum := 0.0
	for g: Array in KnData.GALAXIES:
		var ra := deg_to_rad(g[1])
		var dec := deg_to_rad(g[2])
		var p := 1.0
		if not grid.is_empty():
			var i := int((PI * 0.5 - dec) / PI * grid.bands)
			var c := cos(PI * 0.5 - (i + 0.5) * PI / grid.bands)
			p = float(dens.get(i * 1000 + int(ra / TAU * maxi(roundi(360.0 / m.step * c), 1)), 0.0)) + 1e-9
		# A distance nobody listed is worth an average one; so is a brightness.
		var near := 0.4
		if g[4] > 0.0 and not far.is_empty(): near = exp(-0.5 * pow((g[4] - far[2]) / maxf(0.5 * (far[3] - far[1]), 3.0), 2.0))
		var lum := 0.25
		if g[4] > 0.0 and g[6] > 0.0: lum = pow(10.0, -0.4 * (g[6] - 5.0 * U.log10(g[4] / 41.0) - 13.0))
		var w: float = {"best": p * near * lum, "map": p, "near": near, "bright": lum}[order]
		out.append(w)
		sum += w
	for i in out.size(): out[i] /= maxf(sum, 1e-300)
	_rank = out
	return out

## The galaxies already asked for or photographed.
func covered() -> Dictionary:
	var out := {}
	for f: Dictionary in hunt.frames:
		if not f.follow:
			for i: int in f.galaxies: out[i] = true
	for f: Dictionary in hunt.plan + ([hunt.now] if not hunt.now.is_empty() else []):
		if not f.follow:
			for i: int in SwopeHunt.inside(f.dir): out[i] = true
	return out

## Queue the next `n` fields in the order chosen, each holding as much as one frame can.
func fill(n: int) -> void:
	var w := weights().duplicate()
	for i: int in covered(): w[i] = 0.0
	for k in n:
		var at := -1
		for i in w.size():
			if w[i] > 0.0 and (at < 0 or w[i] > w[at]): at = i
		if at < 0: break
		var f := SwopeHunt.field_for(at, w)
		hunt.add(f[0], "i", exposure)
		for i: int in f[1]: w[i] = 0.0
	_sky_t = -INF
	events.deck_dirty()

func add_field(ra: float, dec: float) -> void:
	hunt.add(EarthFrame.radec_vec(deg_to_rad(ra), deg_to_rad(dec)), "i", exposure)
	_sky_t = -INF
	events.deck_dirty()

func drop_field(i: int) -> void:
	if i < hunt.plan.size(): hunt.plan.remove_at(i)
	events.deck_dirty()

func searched() -> Array:
	return hunt.frames.filter(func(f): return not f.follow)

func show_frame(id: int) -> void:
	if id < 0 or id >= hunt.frames.size(): return
	shown = id
	which = 0
	mark = {}
	hunt.frames[id].seen = true
	_develop()

## The next or previous galaxy, on into the neighbouring frame.
func step(by: int) -> void:
	if shown < 0: return
	var g: Array = hunt.frames[shown].galaxies
	which += by
	mark = {}
	if which < 0 or which >= g.size():
		var list := searched()
		var i := -1
		for k in list.size():
			if list[k].id == shown: i = k
		i += signi(by)
		if i < 0 or i >= list.size():
			which = clampi(which, 0, maxi(g.size() - 1, 0))
			return
		shown = list[i].id
		hunt.frames[shown].seen = true
		which = 0 if by > 0 else maxi(hunt.frames[shown].galaxies.size() - 1, 0)
	_develop()

func galaxy_now() -> int:
	if shown < 0: return -1
	var g: Array = hunt.frames[shown].galaxies
	return g[which] if which < g.size() else -1

func _develop() -> void:
	var f: Dictionary = hunt.frames[shown]
	var g := galaxy_now()
	var c: DVec3 = SwopeHunt.galaxy_dir(g) if g >= 0 else f.dir
	var key := "%d:%d" % [shown, g]
	if cut.get("key", "") == key: return
	cut = {"key": key}
	if over.get("id", -1) != shown:
		var id := shown
		over = {"id": id}
		_job("reading the chip", func(x): x.img = Imager.to_image(SwopeHunt.overview(f)),
			func(x):
				if over.get("id", -1) == id: over.tex = ImageTexture.create_from_image(x.img))
	_job("taking the old picture from the new", func(x):
		x.k = SwopeHunt.cutout(f, c)
		x.img = SwopeHunt.images(x.k),
	func(x):
		if cut.get("key", "") != key: return
		cut.data = x.k
		cut.tex = x.img.map(func(i): return ImageTexture.create_from_image(i)))

## Look at what stands at (x, y) of the cutout, in its pixels.
func inspect(x: float, y: float) -> void:
	if not cut.has("data"): return
	mark = hunt.measure(cut.data, x, y)
	events.deck_dirty()

## Say that the marked spot is the new source: every later night goes on it, right or wrong.
func report() -> void:
	if mark.is_empty():
		toast("Click on something in the picture first.")
		return
	if mark.snr < 4.0:
		toast("There is nothing there above the noise.")
		return
	var g := galaxy_now()
	var f: Dictionary = hunt.frames[shown]
	found = {"dir": mark.dir, "t": clock.t, "taken": f.t, "m": mark.m, "err": mark.m_err, "galaxy": g, "east": mark.east, "north": mark.north, "frame": searched().find(f) + 1,
		"off": sqrt(mark.east * mark.east + mark.north * mark.north), "off_err": maxf(0.1, 0.6 * mark.fwhm / mark.snr)}
	light.clear()
	nights.clear()
	_booked.clear()
	ejecta = {}
	h0 = {}
	for k: String in ["host", "speed", "mass", "h0"]: measured.erase(k)
	var name: String = KnData.GALAXIES[g][0] if g >= 0 else "the field"
	note("Reported: a new star %.1f″ from the middle of %s, i = %.2f, in image %d, taken %.1f h after the merger." % [found.off, name, found.m, found.frame, f.t / 3600.0], "event")
	measure("host", found.off, found.off_err, name)
	hunt.plan = hunt.plan.filter(func(q): return q.follow)
	_photometry([f])
	_hubble()
	_delay()

# THE LIGHT

## Ask for tonight's frames of the source, one in each filter chosen.
func book(n := -1) -> void:
	if found.is_empty():
		toast("There is no source to follow yet.")
		return
	if n < 0:
		n = SwopeHunt.evening(clock.t)
		if clock.t > hunt.lowest(n, found.dir) - 600.0: n += 1
	_book(n)
	events.deck_dirty()

func _book(n: int) -> void:
	_booked[n] = true
	for b: String in LIGHT:
		if night_bands[b]: hunt.add(found.dir, b, night_exposure, true)

func _photometry(list: Array) -> void:
	if found.is_empty(): return
	var c: DVec3 = found.dir
	_job("measuring the source", func(x):
		x.got = KnStrain.spread(list.size(), func(i): return hunt.measure(SwopeHunt.cutout(list[i], c, 64), 32.0, 32.0, true)),
	func(x):
		if found.is_empty() or (found.dir as DVec3).sub(c).length() > 1e-12: return
		for i in list.size():
			var f: Dictionary = list[i]
			var q: Dictionary = x.got[i]
			light.append({"band": f.filter, "t": f.t / DAY, "m": q.get("m", NAN), "err": q.get("m_err", NAN), "snr": q.snr, "limit": q.limit, "evening": f.evening})
		light.sort_custom(func(a, b): return a.t < b.t)
		_explain())

## Points good enough to use: [[band, mag, err, days], …], the Swope's own.
func good(evening := -1) -> Array:
	return light.filter(func(p): return p.snr > 3.0 and (evening < 0 or p.evening == evening)).map(func(p): return [p.band, p.m, p.err, p.t])

## The distance the light is read with: the catalogue's for the chosen galaxy; for NGC 4993 the best published one.
func mpc() -> Array:
	var g: int = found.get("galaxy", -1)
	if g >= 0 and KnData.GALAXIES[g][0] == KnData.HOST: return [KnData.MPC, KnData.MPC_SIGMA]
	return [KnData.GALAXIES[g][4], 6.0] if g >= 0 and KnData.GALAXIES[g][4] > 0.0 else [41.0, 10.0]

## Read what the magnitudes say: each night's blackbody, the speed, the mass.
func _explain() -> void:
	nights.clear()
	var d := mpc()
	var evs := {}
	for p: Dictionary in light: evs[p.evening] = true
	var all := []
	for e: int in evs:
		var own := good(e)
		if own.is_empty(): continue
		var t := 0.0
		for p: Array in own: t += p[3] / own.size()
		var pts := own.map(func(p): return [p[0], p[1], p[2]])
		if ir:
			for b: String in OTHERS:
				var l: Array = KnData.LIGHT[b]
				if t >= l[0] - 0.1 and t <= l[-2] + 0.1: pts.append([b, KnData.mag(b, t), 0.06])
		for p: Array in pts: all.append([p[0], t, p[1], p[2]])
		var bb := KnFit.blackbody(pts, d[0])
		if bb.is_empty(): continue
		bb.t = t
		bb.pts = pts
		bb.own = own.size()
		bb.speed = bb.r / (t * DAY) / KnData.C_CM
		bb.speed_err = bb.speed * sqrt(pow(bb.r_err / bb.r, 2.0) + pow(d[1] / d[0], 2.0))
		nights.append(bb)
	nights.sort_custom(func(a, b): return a.t < b.t)
	# The first night with enough colours of the player's own to have a temperature.
	for n: Dictionary in nights:
		if n.own >= 3:
			measure("speed", n.speed, n.speed_err, "%s K on day %.1f" % [str(roundi(n.t_k / 100.0) * 100), n.t])
			break
	if evs.size() >= 3 and all.size() >= 6:
		_job("weighing the debris", func(x): x.m = KnFit.mass(all, d[0], d[1]),
		func(x):
			ejecta = x.m
			if not x.m.is_empty(): measure("mass", x.m.m, x.m.err))
	# A source that is not there any more says so.
	var gone := light.filter(func(p): return p.t > found.taken / DAY + 0.5)
	if gone.size() >= 3 and gone.all(func(p): return p.snr < 3.0) and not found.get("gone", false):
		found.gone = true
		note("Nothing is left at the place you reported. A particle hit, or a flaw in the subtraction, does not come back.", "bad")

## Hubble's constant: the wave gives the distance, the galaxy's group its speed.
func _hubble() -> void:
	if found.is_empty() or heard.is_empty(): return
	var loud := heard.filter(func(k): return not k.quiet)
	var quiet := heard.filter(func(k): return k.quiet)
	if loud.size() < 2: return
	var g: int = found.galaxy
	if g < 0: return
	var host: bool = KnData.GALAXIES[g][0] == KnData.HOST
	# The other galaxies' listed distances came from their redshifts, with H0 = 70.
	var v: float = KnData.FLOW if host else KnData.GALAXIES[g][4] * 70.0
	if v <= 0.0: return
	var c := SwopeHunt.galaxy_dir(g)
	var jd := clock.day + clock.sec / DAY
	var s := seed
	_job("measuring the Universe's expansion", func(x):
		x.dist = KnSky.distance(loud, quiet, c, jd, 12000, s)
		x.h = KnFit.hubble(x.dist, v, KnData.FLOW_SIGMA),
	func(x):
		h0 = x.h
		if h0.is_empty(): return
		h0.v = v
		h0.d = GwSky.quantiles(x.dist, [0.16, 0.5, 0.84])
		h0.host = host
		measure("h0", h0.h0, [h0.h0 - h0.lo, h0.hi - h0.h0]))

# WHAT TO DO NEXT, AND WHAT CAME OUT

func hint() -> String:
	if busy != "": return busy.capitalize().left(1) + busy.substr(1) + "…"
	if clock.t < gbm.until and trigger.is_empty() and clock.t < LISTED:
		return "At Fermi, watch the count rate in the detectors you choose. Something is about to happen somewhere in the sky, and most of the detectors face the wrong way."
	if (burst.is_empty() or burst.get("weak", false)) and hunt.frames.is_empty() and hunt.plan.is_empty():
		if clock.t < TAPE + 34.0: return "Something was there. Let the clock run another half minute, so there is a quiet stretch after it to compare with."
		return "At Fermi, open Burst: switch on the detectors that saw it, drag across the bump and measure it."
	if not has_tape() or is_nan(tc): return "The interferometers' data can be read too. At Livingston, look for a track that sweeps upwards and click where it ends, or wait for LIGO's own search at about 12:47."
	if gates.L1.is_empty() and mc.is_empty(): return "Livingston has a glitch a second before the merger. Go there, click on it in the spectrogram and cut it out, not too wide."
	if mc.is_empty(): return "Open Chirp: lay the curve along the track with the slider, then search that range of chirp masses."
	if maps.is_empty() or not maps.has("three"): return "The arrival times do not agree on a direction. Look at Livingston's data again: too narrow a cut leaves glitch, too wide a one takes the signal."
	if hunt.frames.is_empty() and hunt.plan.is_empty(): return "Go to the Swope telescope and choose what to photograph. The search area stands in the west at dusk and is too low some three hours later."
	if found.is_empty():
		if hunt.frames.is_empty(): return "Let the clock run to dusk. Each field costs about two and a half minutes."
		if searched().any(func(f): return not f.seen): return "Go through the new pictures. Look for a star in the difference that the old picture lacks, as wide as the other stars."
		if hunt.plan.is_empty() and hunt.now.is_empty(): return "Nothing yet? Queue more fields, or look again at the ones you have. It may be close to a galaxy's bright middle."
		return "The telescope is working through your fields. Look at each picture as it comes."
	if found.get("gone", false): return "What you reported has vanished. Go back to the pictures, or search again this evening: the real one is fainter and redder by now."
	if light.size() < 3: return "Take it in several filters tonight if there is time, then every night: its colour is its temperature."
	if nights.size() < 3: return "Keep following it. Three nights or more show how fast it cools, and how much debris there was."
	for q: Dictionary in results():
		if not measured.has(q.key): return "Still missing: %s." % String(q.label).to_lower() + (" Fermi's data are kept: go there and open Burst." if q.key == "delay" else "")
	return "The campaign is done. Compare your numbers with the published ones, or let the light fade for a week."

func results() -> Array:
	var t: float = nights[0].t if not nights.is_empty() else 1.43
	for n: Dictionary in nights:
		if n.own >= 3:
			t = n.t
			break
	var v := published_speed(t)
	return [
		{"key": "mc", "label": "Chirp mass", "unit": "M☉", "published": KnStrain.MC, "sigma": 0.0001, "digits": 4, "source": "Abbott et al. 2019 (in the detectors' frame)", "tip": "As it reaches the Earth, stretched by 1% by the expansion of the Universe. Abbott et al. 2019."},
		{"key": "delay", "label": "Gamma rays after the wave", "unit": "s", "published": 1.74, "sigma": 0.05, "digits": 2, "source": "Abbott et al. 2017, ApJ 848 L13", "tip": "From the merger to the start of the burst. Over 130 million years, it holds the two speeds equal to a few parts in 10¹⁵."},
		{"key": "area", "label": "Sky area, 90%", "unit": "deg²", "published": 31.0, "sigma": 0.0, "digits": 0, "source": "LIGO and Virgo, GCN 21513", "tip": "The rapid map with three detectors. With the two LIGO sites alone it was 190."},
		{"key": "dist", "label": "Distance, 90% range", "unit": "Mpc", "published": 40.0, "sigma": [14.0, 8.0], "digits": 0, "source": "Abbott et al. 2017, PRL 119, 161101", "level": 1.645, "tip": "From the wave's strength alone. A pair seen edge-on and near looks like one seen face-on and far."},
		{"key": "host", "label": "New star, from its galaxy's middle", "unit": "″", "published": 10.31, "sigma": 0.01, "digits": 1, "source": "Levan et al. 2017", "tip": "Measured with Hubble."},
		{"key": "speed", "label": "Speed of the debris, day %.1f" % t, "unit": "c", "published": v[0], "sigma": v[1], "digits": 2, "source": v[2], "tip": "Radius of the glowing surface over the time since the merger: a published blackbody fit of about the same day (%s). Published fits differ by a tenth or two among themselves: they find different temperatures for the same light." % v[2]},
		{"key": "mass", "label": "Mass thrown out", "unit": "M☉", "published": 0.078, "sigma": 0.02, "digits": 3, "source": "Villar et al. 2017 (other models 0.03–0.08)", "tip": "Three shells of radioactive debris with one mass scale. Other models of the same light give 0.03 to 0.08; the ± is an estimate of that."},
		{"key": "h0", "label": "Hubble constant", "unit": "km/s/Mpc", "published": 70.0, "sigma": [8.0, 12.0], "digits": 0, "source": "Abbott et al. 2017, Nature 551, 85", "tip": "The galaxy group's published speed over the wave's distance: the likeliest value and the narrowest 68 %, as published. This pair's orbit is tilted, and the likeliest value supposes less tilt, so most runs come out near 66 for the 74 put in; the range covers it."},
	]

## The published radius nearest `t` days over the time since the merger: [c, σ, source].
static func published_speed(t: float) -> Array:
	var f: Array = KnData.FITS
	var i := 0
	while i < f.size() - 2 and t > f[i + 1][0]: i += 1
	var u := clampf((log(t) - log(f[i][0])) / (log(f[i + 1][0]) - log(f[i][0])), 0.0, 1.0)
	var r := exp(lerpf(log(f[i][2]), log(f[i + 1][2]), u))
	var v := r / (t * DAY) / KnData.C_CM
	return [v, v * lerpf(f[i][3], f[i + 1][3], u), f[i][4] if u < 0.5 else f[i + 1][4]]

func act(action: String, arg: String) -> bool:
	_settle()
	var ok := _act(action, arg)
	_settle()
	return ok

func _act(action: String, arg: String) -> bool:
	match action:
		"station":
			if events.deck != null: events.select_station(arg)
			else: select_station(arg)
		"page":
			page["gw" if SITE_DET.has(station) else station] = arg
			remount()
		"dets": choose_dets(arg.split(","))
		"band": band = arg
		"bin": bin = int(arg)
		"arm":
			if arg.contains("="): arm[arg.get_slice("=", 0)] = float(arg.get_slice("=", 1)) if not arg.begins_with("band") else arg.get_slice("=", 1)
		"look": looked = float(arg)
		"stretch": pick_stretch(float(arg.get_slice(",", 0)), float(arg.get_slice(",", 1)))
		"burst": measure_burst()
		"gamma": locate_gamma()
		"span":
			span = float(arg)
			draw_picture(det_now())
		"picture": draw_picture(det_now())
		"gate":
			var p := arg.split(",")
			if p.size() > 1: gate_half = float(p[1])
			if p.size() > 2: gate_ramp = float(p[2])
			cut_glitch(float(p[0]))
		"uncut": uncut()
		"tc": tc = float(arg)
		"mc": mc_try = float(arg)
		"search": search()
		"virgo": use_virgo = arg != "0"
		"gammamap": use_gamma = arg != "0"
		"order": order = arg
		"exposure": exposure = float(arg)
		"fill": fill(int(arg))
		"field": add_field(float(arg.get_slice(",", 0)), float(arg.get_slice(",", 1)))
		"drop": drop_field(int(arg))
		"skip": events.skip_to(float(arg))
		"dusk": events.skip_to(hunt.dusk(int(arg)) - 60.0)
		"frame": show_frame(int(arg))
		"next": step(1)
		"prev": step(-1)
		"inspect": inspect(float(arg.get_slice(",", 0)), float(arg.get_slice(",", 1)))
		"report": report()
		"night_exposure": night_exposure = float(arg)
		"bands":
			for b: String in LIGHT: night_bands[b] = arg.split(",").has(b)
		"tonight": book()
		"every": every = arg != "0"
		"ir":
			ir = arg != "0"
			_explain()
		_: return false
	return true
