class_name GW150914Run
extends EventRun

# GW150914 from the two LIGO control rooms, 14 September 2015 (docs/physics/gravitational-waves.md).
# The data are GwData's: noise with the measured density, the published source's wave crossing it at its
# time, and the seed's glitches. Everything the player reads off them is computed here from those samples.

## The injected source: the discovery papers' detector-frame masses and a published direction and
## polarisation. The inclination is chosen with the distance so that the network SNR is the published 24
## (the two cannot be told apart in these data).
const SOURCE := {"m1": 38.9, "m2": 31.6, "ra": 1.95, "dec": -1.27, "psi": 0.82, "iota": 143.0, "mpc": 470.0, "phi": 1.0}
const OPENS := -600.0
const ENDS := 86400.0
const YEAR := 31557600.0
const TEST_MIN := 25.0
## A 90% interval's half-width over this is a standard error.
const S90 := 1.645
const STEP := [0.75, 0.14, 0.3]
const SPANS := [32.0, 4.0, 1.0, 0.4]
const CHANCE := {"10m": 600.0, "1h": 3600.0, "4h": 14400.0, "all": 1e9}
const PIECE := 600.0

var data: GwData
var watch := {}            # H1, L1 → GwWatch
var jobs := GwJobs.new()
## The filter on every trace. Nothing is on at first: raw strain, as it comes.
var filt := {"lo": 0.0, "hi": 0.0, "white": false, "notch": false}
var noise_s := 64.0
## The window looked at: its middle and width (s), or following the clock.
var at := 0.0
var span := 32.0
var live := true
var traces := {}           # H1, L1 → GwPicture.window(), with `tex`
var trace_rev := 0
var minutes := {}          # "H1:<minute>" → PackedFloat64Array for the present filter
var _part := {}            # keys of `minutes` worked out before their minute was over
var tail := {}             # the last, unfinished minutes: H1, L1 → {t0, e}
var monitor_span := 600.0
var shift := 0.0           # s Hanford's trace is moved earlier over Livingston's
var turned := false
var tried_shifts := {}     # tenths of ms → correlation, for this window and sign
var template := {"mc": 12.0, "q": 0.6, "chi": 0.0}
var match_ := {}           # the present template's {t0, dt, H1, L1 (SNR series), k: [H1, L1]}
var tried: Array = []      # every template tried on this window
var scan := {}             # GwSearch.weigh() of the last scan
var scanned: Array = []
var best := {}             # the scan's best template on the data: {wave, k: [H1, L1]}
var show_fit := true
var chance := {}           # {seconds, total, event, n, with, pairs, use}
var chance_over := "10m"
var use_chi := true
var sky := {}              # GwSky.locate()
var derived := {}
var tab := "watch"
var scene: GwSourceView = null
## The source view's strain sheet.
var sheet := false
var sent_home := true      # Livingston's last test is left undone
var _trig := {}            # "<template>|H1|piece" → triggers
var _psd := {}
var _tail_t := -INF
var _page := INF
var _match_key := ""

const DETS := ["H1", "L1"]

func begin() -> void:
	data = GwData.new(clock.day, clock.sec, "O1", DETS, seed)
	data.add_signal(GwWaveform.bbh(SOURCE.m1, SOURCE.m2), EarthFrame.radec_vec(SOURCE.ra, SOURCE.dec),
		{"psi": SOURCE.psi, "cosi": cos(deg_to_rad(SOURCE.iota)), "mpc": SOURCE.mpc, "phi": SOURCE.phi})
	for d: String in DETS: watch[d] = GwWatch.new(d, "O1", seed, OPENS - 1800.0, 900.0)
	clock.t = OPENS
	clock.rate = 60.0
	station = "L1"
	view = "site"
	note("04:40 at Livingston, 02:40 at Hanford. Engineering run ER8: both detectors are locked, the first observing run starts in four days.", "event")
	note("The team disturbing Livingston on purpose has just left, with one test undone: a truck braking hard beside the hall. You could call them back.")
	_look()

func finish() -> void:
	jobs.stop()

func idle() -> bool:
	return not jobs.any()

# THE CLOCK

func advance(t0: float, t1: float) -> void:
	for d: String in DETS:
		for e: Array in (watch[d] as GwWatch).advance(t1):
			var who: String = GwDetector.DET[d].name
			var when := clock.t
			clock.t = e[0]
			match e[1]:
				"down": note("%s has lost lock. Nobody is recording there until it is brought back." % who, "bad")
				"observing": note("%s is locked and observing." % who, "good")
			clock.t = when

func tick(_dt: float) -> void:
	jobs.tick()
	var now := clock.t
	if live:
		var page := _page_start(now)
		if page != _page: _look()
	if tab == "watch" and (now - _tail_t > 2.0 or now < _tail_t): _monitor()

## A live window is a page: it fills up to the clock and then turns.
func _page_start(now: float) -> float:
	return floorf((now + span * 0.7) / span) * span - span * 0.7

func good(d: String) -> Array:
	return (watch[d] as GwWatch).good(clock.t)

func coincident() -> Array:
	return GwWatch.both(good("H1"), good("L1"))

# THE TRACES

func _look() -> void:
	var now := clock.t
	var t0 := at - span * 0.5
	if live:
		t0 = _page_start(now)
		_page = t0
	var w := span
	var f := filt.duplicate()
	var secs := noise_s
	var fs: float = GwPicture.plan(w).fs
	var fit := {}
	if show_fit and not best.is_empty():
		for i in 2: fit[DETS[i]] = (best.k[i] as Dictionary).merged({"wave": best.wave})
	var dat := data
	# The noise is measured on data round the window that exist by now.
	var mid := snappedf(t0 + w * 0.5, 8.0) if secs >= 32.0 else t0 + w * 0.5
	var until := maxf(now, OPENS + secs)
	var known := {}
	var ids := {}
	for d: String in DETS:
		var end := minf(mid + secs * 0.5, until)
		ids[d] = "%s@%d:%d:%.1f" % [d, int(fs), int(secs), end if secs < 32.0 else snappedf(end - 4.0, 8.0)]
		if _psd.has(ids[d]): known[d] = _psd[ids[d]]
	jobs.run("trace", 2, func(i: int):
		var d: String = DETS[i]
		var psd = known.get(d)
		if f.white and psd == null: psd = GwPicture.noise(dat, d, mid, secs, until, fs)
		var out := GwPicture.window(dat, d, t0, w, f, psd, fit.get(d, {}))
		out.psd = psd
		return out,
		func(out: Array):
			for i in 2:
				if out[i] == null: return
				out[i].tex = ImageTexture.create_from_image(out[i].img)
				traces[DETS[i]] = out[i]
				if out[i].psd != null:
					if _psd.size() > 24: _psd.clear()
					_psd[ids[DETS[i]]] = out[i].psd
			tried_shifts.clear()
			trace_rev += 1,
		"trace %s %s %s" % [f.white, f.notch, not fit.is_empty()])

func _set_filter(changes: Dictionary) -> void:
	filt.merge(changes, true)
	minutes.clear()
	_part.clear()
	tail.clear()
	_tail_t = -INF
	_look()
	if tab == "watch": _monitor()

## Show `width` seconds about `t`; NAN goes back to following the clock.
func look_at(t: float, width: float) -> void:
	live = is_nan(t)
	if not live:
		if absf(t - at) > 0.3: _forget()
		at = t
	span = width
	_look()

## Centre on a place in the window as drawn, `x` seconds from its middle, and closer if it is long.
func centre(x: float) -> void:
	if traces.is_empty(): return
	var w: Dictionary = traces.values()[0]
	look_at(w.t0 + w.span * 0.5 + x, span if span < 4.0 else (1.0 if span <= 4.0 else 4.0))

## Another stretch of data: what was tried on the last one says nothing here.
func _forget() -> void:
	tried.clear()
	match_ = {}
	scanned = []
	scan = {}
	best = {}
	_match_key = ""

# THE MONITOR

func _monitor() -> void:
	if jobs.busy("monitor"): return
	var now := clock.t
	_tail_t = now
	var want := []
	for m in range(floori((now - monitor_span) / 60.0), floori(now / 60.0) + 1):
		for d: String in DETS:
			var k := "%s:%d" % [d, m]
			if not minutes.has(k) or _part.has(k): want.append([d, m])
	if want.is_empty(): return
	var f := filt.duplicate()
	var dat := data
	jobs.run("monitor", want.size(), func(i: int): return GwPicture.minute(dat, want[i][0], want[i][1] * 60.0, f, now),
		func(out: Array):
			if f != filt: return
			for i in out.size():
				if out[i] == null: continue
				var k := "%s:%d" % [want[i][0], want[i][1]]
				minutes[k] = out[i]
				# Worked out before the minute was over: it must be done again.
				if (want[i][1] + 1) * 60.0 + 2.0 > now: _part[k] = true
				else: _part.erase(k)
			trace_rev += 1)

## [[t, loudness], …] of a detector's seconds in the monitor's range while it was observing; over hours, the loudest second
## of every few, so that a plot holds some 1200.
func loud(d: String) -> Array:
	var out := []
	var g := good(d)
	var from := clock.t - monitor_span
	var step := 1 if monitor_span < 1300.0 else 3 if monitor_span < 4000.0 else 12
	for m in range(floori(from / 60.0), floori(clock.t / 60.0) + 1):
		var got = minutes.get("%s:%d" % [d, m])
		if got == null: continue
		var e: PackedFloat64Array = got
		for i in range(0, 60, step):
			var k := i
			for j in range(i + 1, i + step): if e[j] > e[k]: k = j
			var t := m * 60.0 + k
			if e[k] < 0.0 or t < from: continue
			for s: Array in g:
				if t >= s[0] - 1.0 and t <= s[1]:
					out.append([t, e[k]])
					break
	return out

# LAYING ONE OVER THE OTHER

func can_align() -> bool:
	return traces.size() == 2 and span <= 1.0 and not live and clock.t >= at + 0.05

## The stretch compared: the middle of the window.
func overlap_range() -> Array:
	return [at - minf(span * 0.5, 0.12), minf(at + minf(span * 0.5, 0.08), clock.t)]

func correlation(s: float) -> float:
	if traces.size() < 2: return 0.0
	var r := overlap_range()
	return GwPicture.overlap(traces.H1, traces.L1, s, turned, r[0], r[1])

func set_shift(s: float) -> void:
	shift = clampf(s, -0.015, 0.015)
	if can_align(): tried_shifts[roundi(shift * 1e4)] = correlation(shift)

## Climb to the nearest best overlap.
func settle_shift() -> void:
	if not can_align(): return
	var h := 2e-4
	var v := correlation(shift)
	while h > 4e-6:
		var a := correlation(shift - h)
		var b := correlation(shift + h)
		if maxf(a, b) <= v or absf(shift) > 0.015: h *= 0.5
		elif a > b:
			shift -= h
			v = a
		else:
			shift += h
			v = b
	set_shift(shift)

func keep_shift() -> bool:
	if not can_align():
		events.toast("Zoom in on something seen at both sites first.")
		return false
	var e := GwPicture.align_error(traces.H1, traces.L1)
	var c := correlation(shift)
	if is_nan(e[0]) or c < 0.35:
		note("The two traces do not match at that shift (correlation %.2f). No delay kept." % c, "bad")
		return false
	var both := Vector2(e[0], e[1]).length()
	measure("delay", shift * 1e3, both * 1e3, "correlation %.2f%s" % [c, ", Hanford turned over" if turned else ""])
	note("Delay kept: Hanford %s Livingston by %.2f ms, correlation %.2f. Error %.2f ms from the noise and %.2f ms because the two sites need not see exactly opposite phases." % ["after" if shift >= 0.0 else "before",
		absf(shift) * 1e3, c, e[0] * 1e3, e[1] * 1e3], "good")
	return true

# MATCHED FILTER

func _prep_options(d: String) -> Dictionary:
	return {"det": d, "t": at - 0.5, "span": 4.0, "noise": noise_s, "until": maxf(clock.t, OPENS + noise_s), "white": filt.white,
		"lo": maxf(filt.lo, 15.0), "hi": filt.hi if filt.hi > 0.0 else 500.0}

func can_match() -> bool:
	return not live and clock.t > at + 0.4

func try_match() -> void:
	if not can_match(): return
	var o := [_prep_options("H1"), _prep_options("L1")]
	var key := str([template, o])
	if key == _match_key: return
	_match_key = key
	var dat := data
	var t := template.duplicate()
	var mid := at
	jobs.run("match", 1, func(_i: int): return _match(dat, o, t, mid),
		func(out: Array):
			if out[0] == null: return
			match_ = out[0]
			tried.append({"mc": t.mc, "q": t.q, "chi": t.chi, "net": match_.net, "snr": [match_.k[0].snr, match_.k[1].snr]})
			trace_rev += 1)

static func _match(dat: GwData, o: Array, t: Dictionary, mid: float) -> Dictionary:
	var m := GwWaveform.masses(t.mc, t.q)
	var w := GwWaveform.bbh(m[0], m[1], t.chi, t.chi)
	var p := [GwSearch.prepare(dat, o[0]), GwSearch.prepare(dat, o[1])]
	var f := [GwSearch.filter(p[0], w), GwSearch.filter(p[1], w)]
	var k := GwSearch.coincident(p[0], f[0], p[1], f[1], mid - 0.3, mid + 0.3)
	var out := {"wave": w, "k": k, "net": sqrt(k[0].snr ** 2 + k[1].snr ** 2), "series": [], "floor": maxf(GwSearch.floor_of(f[0]), GwSearch.floor_of(f[1]))}
	for i in 2:
		var pts := PackedVector2Array()
		for j in range(maxi(int((mid - 0.3 - f[i].t0) / f[i].dt), 0), mini(int((mid + 0.3 - f[i].t0) / f[i].dt), f[i].re.size())):
			pts.append(Vector2(j * f[i].dt + f[i].t0 - mid, sqrt(f[i].re[j] ** 2 + f[i].im[j] ** 2)))
		out.series.append(pts)
	return out

## A grid of templates round the present one, then more where they did well. The answer is what they say together.
func scan_around() -> bool:
	if not can_match():
		events.toast("Choose a stretch of recorded data first.")
		return false
	var o := [_prep_options("H1"), _prep_options("L1")]
	var dat := data
	var mid := at
	var c := template.duplicate()
	# Steps that suit the mass: a lighter binary is pinned down more finely. An answer that ran off the last grid gets a
	# wider one: some noise leaves a ridge of masses too long for the first.
	var step := [maxf(c.mc * (0.055 if scan.get("edge", false) else 0.035), 0.05), STEP[1], STEP[2]]
	var grid := []
	for a in 13:
		for b in 5:
			for s in 3: grid.append({"mc": c.mc + (a - 6) * step[0], "q": 0.35 + b * STEP[1], "chi": (s - 1) * STEP[2]})
	var preps := []
	jobs.run("prep", 2, func(i: int): return GwSearch.prepare(dat, o[i]),
		func(out: Array):
			preps.assign(out)
			jobs.run("scan", grid.size(), func(i: int): return GwSearch.try_template(preps, grid[i].mc, grid[i].q, grid[i].chi, mid - 0.3, mid + 0.3),
				func(got: Array): _scan_more(preps, got, step, mid, dat, o)))
	return true

func _scan_more(preps: Array, got: Array, step: Array, mid: float, dat: GwData, o: Array) -> void:
	scanned = got
	tried.append_array(got)
	trace_rev += 1
	var edge: bool = GwSearch.weigh(got).edge
	# Twice: the grid is coarse, and the second draw follows what the first one found.
	_refine(preps, GwSearch.around(got, step, 420, seed), mid, func(first: Array):
		_refine(preps, GwSearch.around(first, step.map(func(x): return x * 0.6), 420, seed + 1, 0.8), mid, func(fine: Array):
			scan = GwSearch.weigh(fine)
			scan.edge = edge
			template = {"mc": scan.best.mc, "q": scan.best.q, "chi": scan.best.chi}
			var t := template.duplicate()
			jobs.run("match", 1, func(_i: int): return _match(dat, o, t, mid), func(out: Array): _scan_done(out[0]))))

func _refine(preps: Array, more: Array, mid: float, then: Callable) -> void:
	jobs.run("scan", more.size(), func(i: int):
		var r := GwSearch.try_template(preps, more[i].mc, more[i].q, more[i].chi, mid - 0.3, mid + 0.3)
		r.w = more[i].w
		return r, then)

func _scan_done(m: Dictionary) -> void:
	match_ = m
	_match_key = ""
	trace_rev += 1
	var weak: bool = minf(m.k[0].snr, m.k[1].snr) < 5.0
	if m.floor > 2.0:
		note("Plain noise gives an SNR of %.0f here, not about 1: the noise was measured on so short a stretch that it holds the signal itself. No template kept." % (m.floor * 1.2), "bad")
		best = {}
		return
	if scan.edge or weak:
		note("Best template: chirp mass %.1f, SNR %.1f. %s" % [scan.best.mc, m.net, "The answer runs past the masses tried: scan again from there." if scan.edge else "Noise does this well often: there may be nothing here, or the filter hides it."], "bad")
		best = {}
		return
	best = {"wave": m.wave, "k": m.k}
	measure("snr", m.net, 1.0, "Hanford %.1f, Livingston %.1f" % [m.k[0].snr, m.k[1].snr])
	measure("mc", scan.mc[0], scan.mc[1])
	measure("spin", scan.spin[0], scan.spin[1])
	note("Best template: SNR %.1f at Hanford and %.1f at Livingston. Chirp mass %.1f ± %.1f solar masses as received." % [m.k[0].snr, m.k[1].snr, scan.mc[0], scan.mc[1]], "good")
	# Laying traces over each other takes the sites' phases for opposite; the filter fits each one's own.
	var dt: float = m.k[0].t - m.k[1].t
	var had: float = measured.delay.value if measured.has("delay") else NAN
	measure("delay", dt * 1e3, Vector2(GwSearch.timing(m.k[0]), GwSearch.timing(m.k[1])).length() * 1e3, "from the matched filter's arrival times")
	if not is_nan(had): note("The filter times each site with its own phase: the delay is %.2f ms, against %.2f ms by laying the traces over each other." % [dt * 1e3, had])
	sky = {}
	derived = {}
	_look()

# CHANCE

func start_chance(over := "") -> bool:
	if over != "": chance_over = over
	if best.is_empty():
		events.toast("Find a template first: the question is how often noise does as well with it.")
		return false
	var left: float = CHANCE[chance_over]
	var t := {"mc": best.wave.mchirp, "m1": best.wave.m1, "m2": best.wave.m2, "chi": best.wave.chi1}
	var id := "%.3f/%.3f/%.2f/%.0f/%.0f/%s" % [t.m1, t.m2, t.chi, filt.lo, filt.hi, filt.white]
	var want := []
	var pieces := []
	# The latest good data first, on a fixed grid so that a longer look keeps the shorter one's work.
	var spans := coincident()
	spans.reverse()
	for s: Array in spans:
		var b: float = s[1]
		while b - s[0] > 70.0 and left > 60.0:
			var a := maxf(maxf(ceilf(b / PIECE - 1.0) * PIECE, s[0]), b - left)
			if b - a >= 60.0:
				pieces.append([a, b])
				left -= b - a
			b = a
	for d: String in DETS:
		for p: Array in pieces:
			var k := "%s|%s|%.1f|%.1f" % [id, d, p[0], p[1]]
			if not _trig.has(k): want.append([k, d, p])
	var w: GwWaveform = best.wave
	var dat := data
	var lo := maxf(filt.lo, 20.0)
	var hi: float = filt.hi if filt.hi > 0.0 else 500.0
	var white: bool = filt.white
	var done := func(out: Array):
		for i in out.size():
			if out[i] == null: return
			_trig[want[i][0]] = out[i]
		_judge(id, pieces)
	if want.is_empty(): done.call([])
	else: jobs.run("chance", want.size(), func(i: int): return GwSearch.triggers(dat, want[i][1], w, want[i][2][0], want[i][2][1], 4.0, lo, hi, 64.0, 0.25, white), done)
	return true

func _judge(id: String, pieces: Array) -> void:
	var lists := {"H1": [], "L1": []}
	var total := 0.0
	for p: Array in pieces: total += p[1] - p[0]
	for d: String in DETS:
		for p: Array in pieces: (lists[d] as Array).append_array(_trig["%s|%s|%.1f|%.1f" % [id, d, p[0], p[1]]])
	chance = {"lists": lists, "total": total, "pieces": pieces.size(), "id": id}
	_slide()

func _slide() -> void:
	if chance.is_empty(): return
	var t0: float = best.k[0].t if not best.is_empty() else NAN
	var col := 3 if use_chi else 1
	var lists: Dictionary = chance.lists
	var total: float = chance.total
	var k: Array = best.get("k", [])
	if k.is_empty(): return
	var a := float(k[0].snr) if not use_chi else GwDsp.reweighted(k[0].snr, k[0].chi)
	var b := float(k[1].snr) if not use_chi else GwDsp.reweighted(k[1].snr, k[1].chi)
	var ev := sqrt(a * a + b * b)
	jobs.run("slides", 1, func(_i: int): return GwSearch.slides(lists.H1, lists.L1, total, col, t0), func(out: Array):
		if out[0] == null: return
		chance.merge(out[0], true)
		chance.event = ev
		chance.n = GwSearch.above(chance.pairs, ev)
		chance.n_with = GwSearch.above(chance.with, ev)
		var yr: float = chance.seconds / YEAR
		measure("far", yr / (1.0 + chance.n), 0.0, "%d false pairs as loud in %s of slid data" % [chance.n, duration(chance.seconds)])
		note("%s of coincident data, slid %s times: %s of noise. %s" % [duration(total), _thousands(total / GwSearch.SLIDE), duration(chance.seconds),
			"Nothing in it is as loud as SNR %.1f." % ev if chance.n == 0 else "%d false pairs are at least as loud as SNR %.1f." % [chance.n, ev]], "good" if chance.n == 0 else "bad")
		trace_rev += 1)

static func duration(s: float) -> String:
	if s < 120.0: return "%.0f s" % s
	if s < 7200.0: return "%.0f minutes" % (s / 60.0)
	if s < 172800.0: return "%.1f hours" % (s / 3600.0)
	if s < 2.0 * YEAR: return "%.0f days" % (s / 86400.0)
	return "%.1f years" % (s / YEAR) if s < 100.0 * YEAR else "%s years" % _thousands(s / YEAR)

static func _thousands(x: float) -> String:
	var s := str(roundi(x))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(-3)
	return s + out

# WHERE, HOW FAR, HOW HEAVY

func weigh() -> bool:
	if best.is_empty() or scan.is_empty():
		events.toast("Scan templates on a coincident signal first.")
		return false
	var k: Array = best.k
	var when := data.jd(at)
	var s := seed
	jobs.run("sky", 1, func(_i: int): return _locate(k, when, s), func(out: Array):
		if out[0] == null: return
		sky = out[0]
		if (sky.pix as Array).is_empty():
			note("No direction in the sky gives those two arrival times: the pair cannot be one wave.", "bad")
			return
		sky.tex = ImageTexture.create_from_image(sky.img)
		_derive())
	return true

static func _locate(k: Array, when: float, s: int) -> Dictionary:
	var m := GwSky.locate(k, when, 2.0, 640, s)
	if (m.pix as Array).is_empty(): return m
	m.grid = GwSky.grid(m)
	m.img = GwSkyMap.paint(m.grid, PI)
	# Draws in proportion to their weight, for a scatter plot.
	var pts := PackedVector2Array()
	var sum := 0.0
	for r: Array in m.dist: sum += r[1]
	var acc := 0.5
	for r: Array in m.dist:
		acc += r[1] / sum * 900.0
		while acc >= 1.0:
			acc -= 1.0
			pts.append(Vector2(r[0], rad_to_deg(acos(r[2]))))
	m.scatter = pts
	return m

func _derive() -> void:
	var q := GwSky.quantiles(sky.dist, [0.16, 0.5, 0.84])
	var d: float = q[1]
	var sd: float = 0.5 * (q[2] - q[0])
	var z := GwSky.redshift(d)
	var sz := 0.5 * (GwSky.redshift(q[2]) - GwSky.redshift(q[0]))
	var at_source := func(m: Array) -> Array: return [m[0] / (1.0 + z), Vector2(m[1] / (1.0 + z), m[0] * sz / pow(1.0 + z, 2.0)).length()]
	derived = {"d": d, "sd": sd, "lo": q[0], "hi": q[2], "z": z, "sz": sz, "m1": at_source.call(scan.m1), "m2": at_source.call(scan.m2), "final": at_source.call(scan.final), "total": at_source.call(scan.total)}
	# The share radiated and the total go up and down almost independently.
	var e: float = scan.share[0] * derived.total[0]
	derived.energy = [e, Vector2(scan.share[1] * derived.total[0], scan.share[0] * derived.total[1]).length()]
	measure("dist", d, sd, "inclination unknown")
	for r: String in ["m1", "m2", "final"]: measure(r, derived[r][0], derived[r][1])
	measure("energy", derived.energy[0], derived.energy[1])
	note("%.0f + %.0f solar masses became %.0f, %.0f megaparsecs away. The other %.1f left as gravitational waves." % [derived.m1[0], derived.m2[0], derived.final[0], d, e], "good")
	trace_rev += 1

# WHAT THE SHELL ASKS

func stations() -> Array:
	var out := []
	for d: String in DETS:
		var w: GwWatch = watch[d]
		var line: String = {"observing": "Observing · sees neutron stars to %.0f Mpc" % w.reach(clock.t), "test": "Test under way · not observing",
			"down": "Lock lost · dark", "locking": "Bringing it back · dark"}[w.state]
		out.append({"key": d, "name": GwDetector.DET[d].name, "where": "Washington" if d == "H1" else "Louisiana", "site": GwDetector.DET[d].site, "status": line, "ok": w.state == "observing",
			"tip": "Two 4 km arms at right angles. The range is for a pair of neutron stars, averaged over directions."})
	out.append({"key": "mirror", "name": "End mirror", "where": "Livingston, inside the vacuum", "site": "", "status": "40 kg of glass on glass fibres", "ok": watch.L1.state == "observing",
		"tip": "The mirror at the far end of one arm, and how far the wave moves it"})
	return out

func station_view(key: String) -> EventView:
	return GwMirrorView.new().setup(data) if key == "mirror" else null

func source_view() -> EventView:
	var w := GwWaveform.bbh(SOURCE.m1, SOURCE.m2)
	scene = GwSourceView.new().setup(w, GwSky.redshift(SOURCE.mpc))
	scene.sheet_on = sheet
	return scene

func station_look(key: String) -> Dictionary:
	if not GwDetector.DET.has(key): return {}
	# Along the first arm, a little above it.
	return {"az": GwDetector.DET[key].az[0] + 45.0, "alt": 6.0, "fov": 75.0}

func timeline() -> Dictionary:
	var marks := [{"t": 0.0, "label": "Arrival", "tip": "The wave's peak passes Earth's centre. Livingston had it 8 ms later, Hanford 15 ms later.", "hidden": true},
		{"t": 180.0, "label": "Online search", "tip": "Within three minutes an automatic search for bursts had flagged the time.", "hidden": true}]
	return {"t0": OPENS, "t1": ENDS, "segments": [[OPENS, -10.0, 1.3], [-10.0, -0.5, 0.7], [-0.5, 0.5, 1.4], [0.5, 60.0, 0.8], [60.0, 3600.0, 1.2], [3600.0, ENDS, 1.4]], "marks": marks}

func rates() -> Array:
	return [["1/1000", 0.001], ["1/50", 0.02], ["1×", 1.0], ["1 min/s", 60.0], ["1 h/s", 3600.0]]

func auto_rate(t: float) -> float:
	return clampf(0.25 * absf(t + 0.001), 0.001, 1800.0)

func results() -> Array:
	return [
		{"key": "delay", "label": "Hanford after Livingston", "unit": "ms", "published": 6.9, "sigma": [0.4 / S90, 0.5 / S90], "digits": 2, "source": "Abbott et al. 2016, PRL 116, 061102: 6.9 +0.5 −0.4 ms (90%), given here as one standard error"},
		{"key": "snr", "label": "Network SNR", "unit": "", "published": 24.0, "sigma": 0.0, "digits": 1, "source": "Abbott et al. 2016, PRL 116, 061102"},
		{"key": "far", "label": "Noise does this once in more than", "unit": "yr", "published": 203000.0, "sigma": 0.0, "digits": 1, "source": "Abbott et al. 2016: 203,000 years, from 16 days of data and a whole bank of templates"},
		{"key": "mc", "label": "Chirp mass as received", "unit": "M☉", "published": 30.4, "sigma": [1.9 / S90, 2.1 / S90], "digits": 1, "source": "Abbott et al. 2016, PRL 116, 241102: 30.4 +2.1 −1.9 (90%)"},
		{"key": "m1", "label": "Heavier hole", "unit": "M☉", "published": 35.8, "sigma": [3.9 / S90, 5.3 / S90], "digits": 1, "source": "PRL 116, 241102: 35.8 +5.3 −3.9 (90%), at the source"},
		{"key": "m2", "label": "Lighter hole", "unit": "M☉", "published": 29.1, "sigma": [4.3 / S90, 3.8 / S90], "digits": 1, "source": "PRL 116, 241102: 29.1 +3.8 −4.3 (90%), at the source"},
		{"key": "final", "label": "Hole left behind", "unit": "M☉", "published": 62.0, "sigma": [3.7 / S90, 4.1 / S90], "digits": 1, "source": "PRL 116, 241102: 62.0 +4.1 −3.7 (90%), at the source"},
		{"key": "spin", "label": "Its spin", "unit": "", "published": 0.67, "sigma": [0.07 / S90, 0.05 / S90], "digits": 2, "source": "PRL 116, 241102: 0.67 +0.05 −0.07 (90%)"},
		{"key": "energy", "label": "Radiated", "unit": "M☉c²", "published": 3.0, "sigma": [0.4 / S90, 0.5 / S90], "digits": 1, "source": "PRL 116, 241102: 3.0 +0.5 −0.4 (90%)"},
		{"key": "dist", "label": "Distance", "unit": "Mpc", "published": 410.0, "sigma": [180.0 / S90, 160.0 / S90], "digits": 0, "source": "PRL 116, 241102: 410 +160 −180 Mpc (90%). A face-on source farther off looks the same as a tilted one nearer."},
	]

func hint() -> String:
	var now := clock.t
	for d: String in DETS:
		if watch[d].state == "down": return "%s has lost lock. Choose it on the left and bring it back, or no more coincident data come in." % GwDetector.DET[d].name
	if watch.L1.state == "test": return "Livingston is being shaken on purpose. Its data are no use until the test ends."
	if filt.lo <= 0.0 or not (filt.white or filt.notch):
		return "Raw strain is slow drift and power-line hum. %s, cut the low frequencies and whiten, and see what is left." % ("Under Filter" if view == "data" else "On Look")
	if now < 5.0: return "Both sites are recording. Let the clock run and watch for anything loud at both at once."
	if live or absf(at) > 1.0 and best.is_empty():
		if now > 3600.0: return "An online search flagged 09:50:45 UTC three minutes after it was recorded. Click that second on Watch."
		return "On Watch, click a second that stands out at both sites. One site alone is a glitch."
	if span > 1.0: return "Zoom in to 0.4 s and look for a tone that climbs."
	if not measured.has("delay"): return "On Align, slide Hanford's trace over Livingston's. The arms point differently, so try it turned over too."
	if best.is_empty(): return "On Match, try templates by chirp mass until both sites answer, then scan round the best."
	if chance.is_empty(): return "On Chance, slide one site's data against the other's to see how often noise does as well."
	if chance_over == "10m" and GwWatch.length(coincident()) > 1500.0: return "More data make a stronger statement. Judge again over an hour or more."
	if derived.is_empty(): return "On Weigh, turn the delay, loudness and phase into a place on the sky, a distance and masses."
	return "Everything is measured. Let more data come in and judge the chance again, or run the event with other noise."

func build_console() -> EventConsole:
	return load("res://ui/events/gw150914_console.gd").new()

# ACTIONS

func relock(d: String) -> void:
	if (watch[d] as GwWatch).relock(clock.t): note("Bringing %s back into resonance. It takes half an hour or more." % GwDetector.DET[d].name)

## Livingston's last disturbance test: the hall is shaken every few seconds while it runs.
func truck() -> void:
	var w: GwWatch = watch.L1
	if not sent_home or not w.test(clock.t, TEST_MIN): return
	sent_home = false
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed, "truck"])
	var bangs := data.glitches.duplicate()
	var t := clock.t + 5.0
	while t < clock.t + TEST_MIN * 60.0:
		bangs.append({"det": "L1", "kind": "blip", "t": t, "f": r.randf_range(25.0, 70.0), "q": r.randf_range(1.5, 4.0), "snr": r.randf_range(15.0, 90.0), "phase": r.randf() * TAU})
		t += r.randf_range(0.4, 4.0)
	data.glitches = bangs
	minutes.clear()
	_part.clear()
	note("The truck is on its way round. Livingston is out of observing for %d minutes." % int(TEST_MIN), "bad")

func set_tab(k: String) -> void:
	tab = k
	if k == "watch": _tail_t = -INF
	if k == "match": try_match()

func set_template(changes: Dictionary) -> void:
	template.merge(changes, true)
	template.mc = clampf(template.mc, 3.0, 80.0)
	template.q = clampf(template.q, 0.15, 1.0)
	template.chi = clampf(template.chi, -0.8, 0.8)
	try_match()

func act(action: String, arg: String) -> bool:
	# Each step may rest on the last one's result.
	jobs.settle()
	var ok := true
	match action:
		"band":
			if arg == "off": _set_filter({"lo": 0.0, "hi": 0.0})
			else: _set_filter({"lo": float(arg.get_slice("-", 0)), "hi": float(arg.get_slice("-", 1))})
		"white": _set_filter({"white": arg != "0"})
		"notch": _set_filter({"notch": arg != "0"})
		"noise":
			noise_s = float(arg)
			_look()
		"tab":
			if not arg in ["watch", "look", "align", "match", "chance", "weigh"]: return false
			set_tab(arg)
		"look": look_at(NAN if arg.begins_with("live") else float(arg.get_slice(",", 0)), float(arg.get_slice(",", 1)) if arg.contains(",") else span)
		"span": look_at(NAN if live else at, float(arg))
		"centre": centre(float(arg))
		"monitor":
			monitor_span = float(arg)
			_monitor()
		"align":
			turned = arg.contains("turned")
			tried_shifts.clear()
			set_shift(float(arg.get_slice(",", 0)) * 1e-3)
		"sweep":
			for i in range(-150, 151, 2): set_shift(i * 1e-4)
		"nearest": settle_shift()
		"keep": ok = keep_shift()
		"template":
			var p := arg.split(",")
			set_template({"mc": float(p[0]), "q": float(p[1]) if p.size() > 1 else template.q, "chi": float(p[2]) if p.size() > 2 else template.chi})
		"scan": ok = scan_around()
		"chance":
			if arg != "" and not CHANCE.has(arg): return false
			ok = start_chance(arg)
		"chi":
			use_chi = arg != "0"
			_slide()
		"weigh": ok = weigh()
		"relock":
			if not watch.has(arg): return false
			relock(arg)
		"truck": truck()
		"sheet":
			sheet = arg != "0"
			if scene != null: scene.show_sheet(sheet)
		"wait": pass
		_: return false
	jobs.settle()
	return ok
