class_name M87Run
extends EventRun

# The Event Horizon Telescope's April 2017 campaign on M87: call the nights from imperfect
# forecasts, record while the Earth turns, wait for the disks, find each station's clock in
# the correlator, then turn the visibilities into an image and measure it. The source is
# M87Image's ray trace; nothing after VlbiSim.correlate knows that. docs/physics/vlbi.md.

const DESKS := [["plan", "Campaign", "Choose the nights and watch the telescopes work"], ["corr", "Correlator", "Find each station's clock"], ["image", "Imaging", "Make the image and measure it"]]
## Days for the last modules to reach Haystack and Bonn (an estimate).
const SHIPPING := 14.0 * 86400.0
## Ring diameter over GM/(c²D) for these images; what theory leaves open in it, a tenth (papers I
## and VI); and the error on M87's distance.
const ALPHA := 11.0
const ALPHA_ERR := 1.1
const DIST_ERR := 0.8 / 16.8
## Paper IV table 7, DIFMAP: diameter, width, bright side, asymmetry (each with its error) and
## centre over ring, which is given to one figure and no error: half of that figure is taken.
const PUBLISHED := {
	5: [37.2, 2.4, 28.2, 2.9, 163.8, 6.5, 0.21, 0.03, 0.5], 6: [40.1, 7.4, 28.6, 3.0, 162.1, 9.7, 0.24, 0.08, 0.4],
	10: [40.2, 1.7, 27.5, 3.1, 175.8, 9.8, 0.20, 0.04, 0.4], 11: [40.7, 2.6, 29.0, 3.0, 173.3, 4.8, 0.23, 0.04, 0.5],
}
## Models that took part (stages in Facilities.DATA); an array's others follow the one named.
const LOOKS := {"alma": {"az": 40.0, "alt": 10.0, "fov": 62.0}, "apex": {"az": 0.0, "alt": 3.0, "fov": 14.0}, "pv": {"az": 314.0, "alt": 17.0, "fov": 60.0},
	"lmt": {"az": 7.0, "alt": 20.0, "fov": 66.0}, "smt": {"az": 323.0, "alt": 13.0, "fov": 60.0}, "spt": {"az": 240.0, "alt": 12.0, "fov": 60.0},
	# Both are behind a rise from where one stands on the summit, so they have places of their own.
	"jcmt": {"place": "jcmt", "az": 135.0, "alt": 12.0, "fov": 60.0}, "sma": {"place": "sma", "az": 166.0, "alt": 9.0, "fov": 60.0}}
const DISHES := ["alma12a", "apex", "iram30", "lmt", "smt", "jcmt", "sma", "spt"]
const CENTRE_ERR := 0.05
const TESTS := {"ring": "Even ring", "crescent": "Lopsided ring", "disc": "Filled disc", "double": "Two blobs"}

var campaign: M87Campaign
var desk := "plan"
## Goes up with anything the console must redraw.
var stamp := 0
var forecast_day := 0
var t_end := NAN
var t_ship := NAN
var _said := {}

# The correlator. Clock errors are in cells of the fringe search.
var night := 0
var raw := {}
var clock_err := {}
var known := {}                # {station: SNR of the fringe that fixed its clock}
var ref := "alma"
var other := "lmt"
var look := 0                  # which of the night's scans is searched
var fringe := {}               # {map, snr, at (the peak clicked), text}

# The image.
var clean: VlbiClean = null
var use := {}                  # {station: true}: in the image
var windows: Array = [[0.0, 0.0, VlbiClean.WINDOW]]
var window_r := VlbiClean.WINDOW
var gain := VlbiClean.GAIN
var map_kind := "residual"
var maps := {}                 # {residual, beam, image: PackedFloat64Array}
var stats := {}                # {flux, rms, chi2, iterations, rounds}
var ring := {}
var fit := {}
var blind := ""                # a test source's name while one is on the desk
var blind_said := ""
var _blinds := 0
var source: M87View = null
var _uv := {}                  # night → its baselines so far
var _task := -1
var _kind := ""
var _out: Variant = null
var _lock := Mutex.new()
var _live := {}                # the latest round of a long job, for the screen
var _stop := false

func begin() -> void:
	campaign = M87Campaign.new(seed)
	clock.t = M87Campaign.start(M87Campaign.FIRST) + M87Campaign.CALL_FROM
	clock.follow = true
	station = "alma"
	forecast_day = M87Campaign.FIRST
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed, "clocks"])
	for k: String in EhtArray.ORDER: clock_err[k] = Vector2(r.randf_range(-19.0, 19.0), r.randf_range(-12.0, 12.0))
	clock_err.alma = Vector2.ZERO
	for k: String in EhtArray.ORDER: use[k] = true
	note("Ten nights are set aside, 5 to 14 April. The telescopes will give five of them.")
	_start("trace", func(): return M87Image.basis())

func finish() -> void:
	_stop = true
	wait()

func idle() -> bool:
	return _task < 0

# TIME

func advance(t0: float, t1: float) -> void:
	for e: Array in campaign.advance(t0, t1): _note_at(float(e[0]), e[1], e[2])
	if is_nan(t_end):
		var o := campaign.over(t1)
		if not is_nan(o):
			t_end = o
			t_ship = o + SHIPPING
			if campaign.recorded().is_empty(): _note_at(o, "The window has closed with nothing recorded. There is no image to make. Run the campaign again.", "bad")
			else: _note_at(o, "The campaign is over. The disk modules leave for Haystack and Bonn by air; the South Pole's must wait for spring.", "event")
	if not is_nan(t_ship) and t1 >= t_ship and not _said.has("ship") and not campaign.recorded().is_empty():
		_said.ship = true
		_note_at(t_ship, "The modules are at the correlators. The clocks at the stations differ by nanoseconds: find a fringe to fix each one.", "event")
		_best_night()
		set_desk("corr")
	for e: Array in [["leave", clock.at(2017, 11, 3), "The first cargo flights reach the South Pole. Its disks start north."],
			["spt", clock.at(2017, 12, 13, 15), "The South Pole's disks reach Haystack. M87 never rises there, so this image did not need them; the other sources did."],
			["news", clock.at(2019, 4, 10, 13, 7), "The collaboration publishes: a ring 42 ± 3 µas across."]]:
		if t0 < float(e[1]) and t1 >= float(e[1]) and not _said.has(e[0]):
			_said[e[0]] = true
			_note_at(float(e[1]), e[2], "event")
	var d := campaign.ahead(t1)
	if d != 0: forecast_day = d

## A note for a moment the clock may have run past.
func _note_at(t: float, text: String, kind := "") -> void:
	log.append({"t": t, "text": text, "kind": kind})
	events.deck_dirty()

func tick(_dt: float) -> void:
	_poll()
	if view == "site": _aim()

func timeline() -> Dictionary:
	var t0 := clock.at(2017, 4, 4, 15)
	var t1 := clock.at(2019, 4, 10, 13, 8)
	var marks := []
	for d in range(M87Campaign.FIRST, M87Campaign.LAST + 1):
		var n: Dictionary = campaign.nights[d]
		var tip := "The call for the night of %d April opens at 16h UT the day before" % d
		if n.call == "go": tip = "%d April: %d scans of M87" % [d, n.scans.size()]
		elif n.call == "no": tip = "%d April: stood down" % d
		marks.append({"t": M87Campaign.start(d) + M87Campaign.CALL_FROM, "label": "%d Apr" % d if d % 2 == 1 or d == 14 else "", "tip": tip, "hidden": false})
	if not is_nan(t_ship): marks.append({"t": t_ship, "label": "Disks in", "tip": "The disk modules reach the correlators", "hidden": false})
	marks.append({"t": clock.at(2017, 12, 13, 15), "label": "Pole's disks", "tip": "The South Pole's disks reach Haystack, 13 December 2017", "hidden": false})
	return {"t0": t0, "t1": t1, "marks": marks, "segments": [[t0, clock.at(2017, 4, 15), 0.74], [clock.at(2017, 4, 15), clock.at(2017, 5, 15), 0.08],
		[clock.at(2017, 5, 15), clock.at(2018, 1, 1), 0.1], [clock.at(2018, 1, 1), t1, 0.08]]}

func rates() -> Array:
	return [["1 min/s", 60.0], ["10 min/s", 600.0], ["1 h/s", 3600.0]]

func auto_rate(t: float) -> float:
	if campaign.deciding(t) != 0: return 60.0
	var d := campaign.observing(t)
	if d != 0: return 600.0 if t >= M87Campaign.start(d) + M87Campaign.TRACK_FROM else 2400.0
	if is_nan(t_end): return 7200.0
	if t < t_ship: return 86400.0 * 4.0
	# The rest is desk work: time only runs on once it is done.
	return 86400.0 * 20.0 if measured.has("mass") or campaign.recorded().is_empty() else 1.0

# STATIONS

func stations() -> Array:
	var rows := []
	var now := campaign.states(clock.t)
	for k: String in EhtArray.ORDER:
		var s: Dictionary = now[k]
		var st: Dictionary = EhtArray.STATIONS[k]
		var line: String = s.text
		if not is_nan(t_end): line = "%s in the correlator" % ("clock found" if known.has(k) else "no clock yet") if not is_nan(t_ship) and clock.t >= t_ship and k != "spt" else "disks on their way"
		if k == "spt" and not _said.has("spt") and not is_nan(t_end): line = "disks wait for the spring"
		elif k == "spt" and _said.has("spt"): line = "disks in, M87 not on them"
		rows.append({"key": k, "name": st.name, "where": st.place, "site": st.site, "status": line, "ok": s.ok, "tip": "%s. %s" % [st.place, st.dish]})
	return rows

func station_look(key: String) -> Dictionary:
	var ae := EhtArray.azel(key, EhtArray.earth(clock.jd()), EhtArray.m87())
	# Towards the dishes, held left of the middle, where the console leaves room.
	if LOOKS.has(key): return LOOKS[key]
	return {"az": ae[0], "alt": clampf(ae[1] * 0.5, 8.0, 40.0), "fov": 60.0}

## The dishes that observed follow M87 while it is up, and wait at 15° until it is.
func _aim() -> void:
	if not stage.observatory.active: return
	var scene = stage.observatory.site_scene
	if scene == null: return
	var ae := EhtArray.azel(station, EhtArray.earth(clock.jd()), EhtArray.m87())
	for i in scene.parts.size():
		if String(scene.parts[i].stage) in DISHES: scene.aim(i, ae[0], maxf(ae[1], 15.0))

func source_view() -> EventView:
	source = M87View.new()
	return source

func build_console() -> EventConsole:
	return M87Console.new()

# THE CALL

func call_night(go: bool) -> bool:
	var d := campaign.deciding(clock.t)
	if d == 0: return false
	if not campaign.decide(d, go): return false
	note("%d April: %s" % [d, "go. %d of %d nights used." % [campaign.used(), M87Campaign.BUDGET] if go else "stand down."], "good" if go else "")
	touch()
	return true

func set_plan(p: String) -> void:
	if M87Campaign.PLANS.has(p): campaign.plan = p
	touch()

func set_out(key: String, away: bool) -> void:
	if away: campaign.out[key] = true
	else: campaign.out.erase(key)
	touch()

## The baselines of a night so far, for the coverage plots.
func coverage(d: int) -> Dictionary:
	var sc := campaign.scans(d)
	var c: Dictionary = _uv.get(d, {"n": -1})
	if c.n != sc.size():
		c = VlbiSim.baselines(sc, EhtArray.m87())
		c.n = sc.size()
		_uv[d] = c
	return c

# DESK

func touch() -> void:
	stamp += 1
	events.deck_dirty()

func set_desk(d: String) -> void:
	if desk == d: return
	desk = d
	stamp += 1
	if events.deck != null: events.deck.mount_console()

func arrived() -> bool:
	return _said.has("ship")

func _start(kind: String, job: Callable) -> void:
	wait()
	_kind = kind
	_live = {}
	_task = WorkerThreadPool.add_task(func(): _out = job.call(), false, "M87 " + kind)

func busy() -> String:
	return _kind if _task >= 0 else ""

## Let the job under way finish and take its answer.
func wait() -> void:
	if _task < 0: return
	WorkerThreadPool.wait_for_task_completion(_task)
	_adopt()

func _poll() -> void:
	if _task < 0: return
	if WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_adopt()
		return
	_lock.lock()
	var l := _live
	_live = {}
	_lock.unlock()
	if not l.is_empty(): _show(l)

func _adopt() -> void:
	_task = -1
	if _stop: return
	var o = _out
	_out = null
	match _kind:
		"load":
			raw = o
			fringe = {}
			_look_again()
			_relink()
		"clean":
			_show(o)
		"fit":
			fit = o
			_judge_fit()
	touch()

# THE CORRELATOR

func _best_night() -> void:
	var best := 0
	var top := -1
	for d: int in campaign.recorded():
		var n := 0
		for sc: Dictionary in campaign.scans(d): n += sc.on.size() * (sc.on.size() - 1) / 2
		if n > top:
			top = n
			best = d
	if best != 0: load_night(best)

## Correlate a night: what the disks hold, with the stations' clocks still to find.
func load_night(d: int) -> void:
	if not arrived() or campaign.scans(d).is_empty(): return
	night = d
	blind = ""
	blind_said = ""
	look = campaign.scans(d).size() / 2
	_correlate(func(): return M87Image.on_day(d), M87Image.EXTENDED, hash([seed, d, "vis"]))

func _correlate(make: Callable, extended: float, s: int) -> void:
	wait()
	var sc := campaign.scans(night).duplicate()
	clean = null
	ring = {}
	fit = {}
	maps = {}
	stats = {}
	_start("load", func(): return VlbiSim.correlate(sc, EhtArray.m87(), make.call(), M87Image.N, M87Image.PIXEL, extended, s))
	touch()

func set_ref(k: String) -> void:
	if known.size() > 1 and not known.has(k):
		note("%s has no clock yet, so it cannot be the reference." % EhtArray.STATIONS[k].name, "bad")
		return
	if known.size() <= 1: known = {k: INF}
	ref = k
	if other == k: other = "alma" if k != "alma" else "lmt"
	_look_again()

func set_other(k: String) -> void:
	if k == ref: return
	other = k
	_look_again()

func next_look() -> void:
	var n := campaign.scans(night).size()
	if n > 0: look = (look + maxi(n / 6, 1)) % n
	_look_again()

## The row of the night's data between two stations in a scan, or −1.
func _row(a: String, b: String, scan: int) -> int:
	if raw.is_empty(): return -1
	var i := mini(EhtArray.ORDER.find(a), EhtArray.ORDER.find(b))
	var j := maxi(EhtArray.ORDER.find(a), EhtArray.ORDER.find(b))
	for q in raw.u.size():
		if raw.scan[q] == scan and raw.a[q] == i and raw.b[q] == j: return q
	return -1

## Signal to noise of one look at a fringe.
func _look_snr(a: String, b: String, scan: int) -> float:
	var q := _row(a, b, scan)
	if q < 0 or raw.flag[q] != 0: return 0.0
	var on: Dictionary = campaign.scans(night)[scan].on
	return sqrt(raw.re[q] * raw.re[q] + raw.im[q] * raw.im[q]) / EhtArray.noise(on[a].sefd, on[b].sefd, VlbiSim.LOOK_SECS, VlbiSim.LOOK_BAND)

func _fringe_map(a: String, b: String, scan: int) -> PackedFloat64Array:
	var off: Vector2 = clock_err[b] - clock_err[a]
	# Outside the search range the fringe is simply not in the map.
	return VlbiSim.fringe(_look_snr(a, b, scan), off.x, off.y, hash([seed, night, a, b, scan]))

func _look_again() -> void:
	fringe = {}
	if known.is_empty(): known = {ref: INF}
	if raw.is_empty() or blind != "": return
	var up := _row(ref, other, look) >= 0
	fringe = {"map": _fringe_map(ref, other, look), "up": up, "text": "" if up else "The two were not both on M87 in this scan. Try another."}
	touch()

static func _peak(m: PackedFloat64Array, x := -1, y := -1) -> Array:
	var best := [0.0, 0, 0]
	for j in VlbiSim.RATES:
		for i in VlbiSim.DELAYS:
			if x >= 0 and (absi(i - x) > 2 or absi(j - y) > 2): continue
			var v := m[j * VlbiSim.DELAYS + i]
			if v > float(best[0]): best = [v, i, j]
	return best

## Take the peak nearest cell (x, y) of the map as the fringe.
func pick_fringe(x: int, y: int) -> void:
	if fringe.is_empty() or not fringe.up: return
	var p := _peak(fringe.map, clampi(x, 0, VlbiSim.DELAYS - 1), clampi(y, 0, VlbiSim.RATES - 1))
	fringe.at = Vector2i(p[1], p[2])
	fringe.snr = p[0]
	var who: String = EhtArray.STATIONS[other].name
	if float(p[0]) < VlbiSim.DETECT:
		fringe.text = "%.1f times the noise. In %d cells noise alone reaches about 4: not a fringe until 7." % [p[0], VlbiSim.DELAYS * VlbiSim.RATES]
		known.erase(other)
		note("%s: no fringe at %.1fσ." % [who, p[0]], "bad")
	else:
		known[other] = p[0]
		fringe.text = "%.0f times the noise. %s's clock is fixed for the campaign." % [p[0], who]
		note("Fringe between %s and %s at %.0fσ." % [EhtArray.STATIONS[ref].name, who, p[0]], "good")
	_relink()
	touch()

## The machine's search for the stations left, against whichever already has a clock.
func fit_rest() -> void:
	if raw.is_empty(): return
	var found := []
	var grew := true
	while grew:
		grew = false
		for k: String in EhtArray.ORDER:
			if known.has(k): continue
			var best := [0.0, "", 0]
			for r: String in known:
				for s in campaign.scans(night).size():
					var x := _look_snr(r, k, s)
					if x > float(best[0]): best = [x, r, s]
			if float(best[0]) < VlbiSim.DETECT: continue
			var p := _peak(_fringe_map(best[1], k, best[2]))
			if float(p[0]) < VlbiSim.DETECT: continue
			known[k] = p[0]
			found.append("%s %.0fσ" % [EhtArray.STATIONS[k].name, p[0]])
			grew = true
	note("Fringes found: %s." % ", ".join(found) if not found.is_empty() else "No more fringes above 7σ.", "good" if not found.is_empty() else "")
	_relink()
	touch()

# THE IMAGE

## Rows of the night's data with a clock at both ends and both stations in use.
func usable() -> Dictionary:
	return VlbiSim.pick(raw, func(q):
		var a: String = EhtArray.ORDER[raw.a[q]]
		var b: String = EhtArray.ORDER[raw.b[q]]
		return raw.flag[q] == 0 and known.has(a) and known.has(b) and use[a] and use[b])

## A fresh start for the image with the stations as they now stand.
func _relink() -> void:
	wait()
	clean = null
	maps = {}
	stats = {}
	ring = {}
	fit = {}
	if raw.is_empty() or known.size() < 3: return
	var d := usable()
	var n := campaign.scans(night).size()
	if d.u.size() < 3: return
	var c := VlbiClean.new()
	var w := windows.duplicate(true)
	_start("clean", func():
		c.set_window(w)
		c.take(d, n)
		return _snapshot(c, 0))
	clean = c

func _snapshot(c: VlbiClean, rounds: int) -> Dictionary:
	return {"residual": c.dirty.duplicate(), "beam": c.beam, "image": c.restored(), "flux": c.model_flux(), "rms": c.window_rms(), "chi2": c.closure_chi2(),
		"iterations": c.iterations, "rounds": rounds, "rows": c.size()}

func _show(s: Dictionary) -> void:
	maps = {"residual": s.residual, "beam": s.beam, "image": s.image}
	stats = s
	stamp += 1

func _work(job: Callable, rounds := -1) -> void:
	if clean == null: return
	wait()
	if clean == null: return
	var c := clean
	ring = {}
	var r: int = int(stats.get("rounds", 0)) if rounds < 0 else rounds
	_start("clean", func():
		job.call(c)
		return _snapshot(c, r))
	touch()

func do_first() -> void:
	_work(func(c: VlbiClean): c.first_phases())

func do_clean(count: int) -> void:
	var g := gain
	_work(func(c: VlbiClean): c.clean(count, g, VlbiClean.FLUX))
	map_kind = "image"

func do_selfcal(amplitudes: bool) -> void:
	_work(func(c: VlbiClean): c.selfcal(amplitudes), int(stats.get("rounds", 0)) + 1)

func do_clear() -> void:
	_work(func(c: VlbiClean): c.clear())

func do_restart() -> void:
	_work(func(c: VlbiClean): c.restart(), 0)

## The whole fiducial sequence, a round at a time so it can be watched.
func do_auto() -> void:
	map_kind = "image"
	_work(func(c: VlbiClean):
		for k in VlbiClean.ROUNDS:
			if _stop: return
			c.round_of(k)
			var s := _snapshot(c, k + 1)
			_lock.lock()
			_live = s
			_lock.unlock(), VlbiClean.ROUNDS)

func set_windows(list: Array) -> void:
	windows = list
	var w := list.duplicate(true)
	if clean != null: _work(func(c: VlbiClean): c.set_window(w))
	touch()

func add_window(e: float, n: float) -> void:
	set_windows(windows + [[e, n, window_r]])

func set_use(k: String, on: bool) -> void:
	use[k] = on
	_relink()
	touch()

# WHAT IT SHOWS

func measure_ring() -> void:
	wait()
	if maps.is_empty() or float(stats.flux) <= 0.0:
		note("There is no light in the model yet. CLEAN first.", "bad")
		return
	ring = VlbiMap.ring(maps.image, VlbiClean.N, VlbiClean.PIXEL)
	if not ring.ok:
		note("No ring in this image.", "bad")
		touch()
		return
	if blind != "":
		touch()
		return
	var text := "%d April, %d stations" % [night, _in_image()]
	measure("d", ring.d, ring.sd, text)
	# What the method itself gets wrong, measured on known sources (vlbi.md, "The known bias").
	measure("w", ring.w, sqrt(ring.sw * ring.sw + 4.0), text)
	measure("pa", ring.pa, sqrt(ring.spa * ring.spa + 64.0), text)
	measure("asym", ring.asym, sqrt(ring.sa * ring.sa + 0.0144), text)
	measure("centre", ring.fc, ring.sfc, text)
	var m := M87Image.MASS / 1e9 * float(ring.d) / ALPHA / M87Image.theta_g()
	measure("mass", m, m * sqrt(pow(float(ring.sd) / float(ring.d), 2.0) + pow(ALPHA_ERR / ALPHA, 2.0) + DIST_ERR * DIST_ERR), "with α = 11.0 and 16.8 Mpc")
	note("Ring measured: %.1f µas across, %.1f billion Suns." % [ring.d, m], "good")
	touch()

func _in_image() -> int:
	return EhtArray.ORDER.filter(func(k): return use[k] and known.has(k) and _on(k)).size()

func _on(k: String) -> bool:
	for sc: Dictionary in campaign.scans(night):
		if sc.on.has(k): return true
	return false

func do_fit() -> void:
	if raw.is_empty() or known.size() < 3: return
	var d := usable()
	_start("fit", func(): return RingFit.fit(d))
	touch()

func _judge_fit() -> void:
	if not fit.get("ok", false):
		note("Too few closures to fit a ring.", "bad")
		return
	fit.d20 = RingFit.seen(fit, VlbiClean.BEAM)
	if fit.chi2 > RingFit.POOR:
		fit.ok = false
		note("No ring fits these closures: χ² is %.1f for each of %d, where a ring gives about 1." % [fit.chi2, fit.n], "bad")
		return
	if blind == "": measure("null", 2.404826 / (PI * float(fit.d) * VlbiMap.UAS) / 1e9, 0.0, "from the ring fitted to closures")
	note("Ring fitted to closures: %.1f ± %.1f µas through a 20 µas beam, χ² %.1f, no image needed." % [fit.d20, RingFit.SEEN_ERR, fit.chi2], "good")

# A SOURCE NOBODY NAMES

func start_blind() -> void:
	if not arrived() or night == 0: return
	_blinds += 1
	var kinds := TESTS.keys()
	blind = kinds[absi(hash([seed, "blind", _blinds])) % kinds.size()]
	blind_said = ""
	var k := blind
	_correlate(func(): return VlbiMap.test_image(k), 0.6, hash([seed, "blind", _blinds, "vis"]))

func guess(k: String) -> void:
	if blind == "" or blind_said != "": return
	blind_said = k
	note("The test source was: %s. You said: %s." % [TESTS[blind].to_lower(), TESTS[k].to_lower()], "good" if k == blind else "bad")
	touch()

func end_blind() -> void:
	load_night(night)

# WORDS

func hint() -> String:
	var t := clock.t
	if desk == "plan" or not arrived():
		var d := campaign.deciding(t)
		if d != 0:
			return "Read tonight's forecast in the console, then press Go or Stand down. ALMA, LMT and Spain matter most. %d of %d nights left." % [M87Campaign.BUDGET - campaign.used(), M87Campaign.BUDGET]
		var o := campaign.observing(t)
		if o != 0 and t < M87Campaign.start(o) + M87Campaign.TRACK_FROM: return "The night of %d April is on. M87 rises over Spain first; let the clock run." % o
		if o != 0: return "The turning Earth sweeps each pair of stations along a track. Watch the coverage fill in the console."
		if is_nan(t_end): return "Nothing to decide until 16h UT. Let the clock run to the next call."
		if campaign.recorded().is_empty(): return "Nothing was recorded, so there is nothing to image. Go back to the archive and try again."
		return "Let the clock run until the disks reach the correlators." if not arrived() else "The disks are in. Open the Correlator."
	if desk == "corr":
		if busy() == "load": return "The correlator is multiplying the recordings together."
		if known.size() < 2: return "A bright cell in the map is a fringe: click it. If none stands out, try another scan."
		if known.size() < 4: return "Find the other stations' clocks the same way, or press Fit the rest."
		return "The clocks are fixed. Open Imaging."
	if blind != "":
		if blind_said != "": return "Go back to M87, or try another test source."
		return "Image this source as you would M87, then say what it is."
	if known.size() < 3: return "The image needs at least three stations with clocks. Go back to the Correlator."
	if busy() == "clean": return "Each round takes light from the brightest residual, then corrects the stations to agree with it."
	if float(stats.get("flux", 0.0)) <= 0.0: return "Press Run 20 rounds, or work by hand: start phases, CLEAN, self-calibrate, clear, and again."
	if ring.is_empty() and not measured.has("d"): return "Press Measure the ring. If the image looks poor, start again with another window."
	if fit.is_empty(): return "Now check it without an image: press Fit closures."
	return "Try another night, leave a station out to see what it was worth, or test yourself on an unnamed source."

func results() -> Array:
	var p: Array = PUBLISHED.get(night, [])
	var src := "EHT 2019 paper IV, table 7 (DIFMAP, %d April)" % night if not p.is_empty() else "EHT 2019 papers I and IV, all nights"
	return [
		{"key": "d", "label": "Ring diameter", "unit": "µas", "published": p[0] if not p.is_empty() else 42.0, "sigma": p[1] if not p.is_empty() else 3.0, "digits": 1, "source": src,
			"tip": "The source here was made with the published ring's size, so this tests the array and the imaging, not the hole. " + src},
		{"key": "w", "label": "Ring width", "unit": "µas", "published": p[2] if not p.is_empty() else 28.3, "sigma": 3.0, "digits": 1, "source": src, "tip": "Full width at half height, through a 20 µas beam. " + src},
		{"key": "pa", "label": "Bright side", "unit": "° E of N", "published": p[4] if not p.is_empty() else 169.0, "sigma": p[5] if not p.is_empty() else 10.0, "digits": 0, "source": src},
		{"key": "asym", "label": "Lopsidedness", "unit": "", "published": p[6] if not p.is_empty() else 0.22, "sigma": p[7] if not p.is_empty() else 0.05, "digits": 2, "source": src, "tip": "0 is even all round; 0.5 has all the light on one side. An image made this way comes out about 0.12 too lopsided, and the ± allows for it. " + src},
		{"key": "centre", "label": "Centre over ring", "unit": "", "published": p[8] if not p.is_empty() else 0.45, "sigma": CENTRE_ERR, "digits": 2, "source": src, "tip": "Brightness of the middle over the ring's, through a 20 µas beam that spills light inwards: an upper limit on what is there. Published to one figure without an error, so half a figure is used. The papers' sharper methods give under 0.1. " + src},
		{"key": "null", "label": "First null", "unit": "Gλ", "published": 3.4, "sigma": 0.0, "digits": 1, "source": "EHT 2019 paper I", "tip": "The baseline at which a ring this size cancels itself. EHT 2019 paper I"},
		{"key": "mass", "label": "Black hole mass", "unit": "× 10⁹ M☉", "published": 6.5, "sigma": 0.7, "digits": 1, "source": "EHT 2019 paper VI", "tip": "Diameter over 11.0 GM/(c²D), at 16.8 Mpc. The source here was made with 6.5 billion Suns, so agreement shows that the measuring works. It does not weigh the hole again. EHT 2019 paper VI"},
	]

# THE COMMAND LINE

func act(action: String, arg: String) -> bool:
	match action:
		"call": return call_night(arg == "go")
		"nights":
			# Call these nights and let the campaign, and the flights, pass.
			var want := Array(arg.split(",", false)).map(func(x): return int(x))
			for d in range(M87Campaign.FIRST, M87Campaign.LAST + 1):
				var from := M87Campaign.start(d) + M87Campaign.CALL_FROM
				if clock.t > from + 14400.0: continue
				if clock.t < from + 1.0: events.skip_to(from + 1.0)
				if campaign.deciding(clock.t) == d: call_night(d in want)
			events.skip_to(M87Campaign.start(M87Campaign.LAST) + M87Campaign.TRACK_TO + 1.0)
			if not is_nan(t_ship): events.skip_to(t_ship + 1.0)
		"plan": set_plan(arg)
		"out": set_out(arg, not campaign.out.has(arg))
		"desk": set_desk(arg)
		"night": load_night(int(arg))
		"ref": set_ref(arg)
		"other": set_other(arg)
		"look": next_look()
		"peak":
			if fringe.is_empty(): return false
			var p := _peak(fringe.map)
			pick_fringe(int(arg.get_slice(",", 0)) if arg != "" else p[1], int(arg.get_slice(",", 1)) if arg != "" else p[2])
		"rest": fit_rest()
		"window":
			var w := Array(arg.split_floats(","))
			set_windows([[w[0], w[1], w[2]]] if w.size() == 3 else [])
		"use": set_use(arg, not use[arg])
		"map": map_kind = arg
		"first": do_first()
		"clean": do_clean(int(arg) if arg != "" else 100)
		"selfcal": do_selfcal(arg == "amp")
		"clear": do_clear()
		"restart": do_restart()
		"auto": do_auto()
		"measure": measure_ring()
		"fit": do_fit()
		"blind": start_blind()
		"guess": guess(arg)
		"end_blind": end_blind()
		"zoom", "band", "scale", "beam":
			if source == null: return false
			if action == "zoom": source.set_distance(float(arg) if arg.is_valid_float() else float(M87View.PLACES.get(arg, 27.0)))
			elif action == "band": source.set_band(arg)
			elif action == "beam": source.set_beam(arg != "off")
			else: source.set_scale_on(arg != "off")
		_: return false
	# Whatever that set going is finished before the next action.
	for i in 4: wait()
	return true
