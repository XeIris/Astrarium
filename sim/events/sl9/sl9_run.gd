class_name Sl9Run
extends EventRun

# Comet Shoemaker–Levy 9 falls on Jupiter: a week of Hubble's orbits to book from predictions
# that were minutes wrong, and Galileo's tape, played back at ten bits a second. The run holds
# the campaign; the instruments are in the files beside it and the console draws them.
# docs/physics/sl9.md.

const DAY := 86400.0
const OPEN := Sl9Plan.FROM
const END := 16942160.0          # s: 31 January 1995, the last of Galileo's playback
const KEEP := 24                 # developed frames held

var plan: Sl9Plan
var tape: Sl9Tape
var page := {"hubble": "plan", "galileo": "record"}

var scene: Sl9View                # the source view once it has been opened

# Hubble
var visit_n := 1
var site_key := "A"
var programme := "plume"
var filter := "F555W"
var texp := 0.3
## {id, t (start), key, chip, filter, texp, seed, radiation, visit}
var frames: Array = []
var frame := -1
var latest := true               # the frame in hand is the last one taken
var heights := {}                # site → {frame id: Sl9Measure.plume}
var rises := {}                  # site → Sl9Measure.ballistic
var cores := {}                  # site → {frame id: Sl9Measure.core}
var radii := {}                  # site → {frame id: Sl9Measure.ring + profile}
var spread := {}
var _due: Array = []
var _cache := {}
var _used: Array = []
var _hand := -INF                # the last exposure made by hand

# Galileo
var win_n := 0
## The window being set: where it opens, min from the prediction, and its length, min.
var rec := {"kind": "phot", "key": "G", "start": -5.0, "length": 10.0}
var reading := {}

var _jobs: Array = []
var _task := -1
var _job := {}

func begin() -> void:
	clock.t = OPEN
	station = "hubble"
	JupiterDisc.prepare()
	plan = Sl9Plan.new()
	tape = Sl9Tape.new()
	visit_n = int(plan.after(0.0).n)
	note("Twenty-one fragments will reach Jupiter over the next six days. The predicted times are good to a few minutes at best.")
	note("Hubble gives the comet %d visits this week. Galileo, on its way to Jupiter, has room on its tape and a slow link home." % Sl9Plan.BUDGET)

func finish() -> void:
	settle()

func idle() -> bool:
	return _task < 0 and _jobs.is_empty()

func _toast(msg: String) -> void:
	if events != null and events.deck != null: events.toast(msg)

func _mount() -> void:
	if events != null and events.deck != null: events.deck.mount_console()

# WORK OFF THE MAIN THREAD, one job at a time

func _queue(what: String, work: Callable, adopt: Callable) -> void:
	_jobs.append({"what": what, "work": work, "adopt": adopt, "box": {}})
	_next()

func _next() -> void:
	if _task >= 0 or _jobs.is_empty(): return
	_job = _jobs.pop_front()
	_task = WorkerThreadPool.add_task(_job.work.bind(_job.box), false, "SL9: " + _job.what)

func _adopt() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	var j := _job
	_job = {}
	j.adopt.call(j.box)
	events.deck_dirty()
	_next()

## Wait for everything in hand: for a check, the command line and the end of the run.
func settle() -> void:
	while _task >= 0: _adopt()

func busy() -> String:
	return String(_job.get("what", ""))

func tick(_dt: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task): _adopt()
	if _task < 0 and frame >= 0 and not _cache.has(frame) and view != "source": develop(frame)

# THE CLOCK

func advance(t0: float, t1: float) -> void:
	while not _due.is_empty() and float(_due[0].t) + float(_due[0].texp) <= t1:
		_expose(_due.pop_front())
	for v: Dictionary in plan.visits:
		if v.booked and float(v.to) > t0 and float(v.to) <= t1: _visit_over(v)
	for c: Array in tape.advance(t1): _tape_news(c[0], c[1])
	for k: String in Sl9Data.order():
		var f := Sl9Data.frag(k)
		var told: float = float(f.t) + 3600.0
		if told > t0 and told <= t1: _impact_news(f, told)

func _expose(d: Dictionary) -> void:
	d.id = frames.size()
	d.seed = hash([seed, "frame", roundi(float(d.t))])
	d.radiation = SpaceVantage.SAA_RATE if SpaceVantage.in_saa("hubble", Sl9Data.epoch_jd() + (float(d.t) + float(d.texp) * 0.5) / DAY) else 1.0
	frames.append(d)
	if latest: frame = d.id
	if events != null: events.deck_dirty()

func _visit_over(v: Dictionary) -> void:
	var n := 0
	var hit := 0
	for f: Dictionary in frames:
		if int(f.visit) != int(v.n): continue
		n += 1
		hit += int(float(f.radiation) > 1.0)
	log.append({"t": v.to, "text": "Visit %d is over: %d frames of site %s%s." % [v.n, n, v.key, ", %d of them ruined in the South Atlantic Anomaly" % hit if hit > 0 else ""], "kind": "" if hit == 0 else "bad"})
	events.deck_dirty()

func _impact_news(f: Dictionary, at: float) -> void:
	var text := ""
	if f.lost: text = "Nothing was seen where fragment %s should have struck. It had faded away." % f.key
	elif float(f.sigma) >= 300.0:
		text = "No one saw fragment %s strike. Its orbit puts it about %d minutes %s than predicted, give or take %d." % [f.key, absi(roundi((float(f.t) - float(f.pred)) / 60.0)), "later" if f.t > f.pred else "earlier", roundi(float(f.sigma) / 60.0)]
	else:
		text = "Reports are in: fragment %s struck about %d minutes %s than predicted." % [f.key, absi(roundi((float(f.t) - float(f.pred)) / 60.0)), "later" if f.t > f.pred else "earlier"]
		if f.key == "A": text += " The site has turned into view with a dark spot no one expected."
		if f.key == "G": text += " Its scar is wider than the Earth."
	log.append({"t": at, "text": text, "kind": "event" if f.key in ["A", "G", "W"] else ""})
	events.deck_dirty()

func _tape_news(w: Dictionary, l) -> void:
	if l == null:
		log.append({"t": w.to, "text": "Galileo has taped its window for fragment %s. A quick look is on its way at ten bits a second." % w.key, "kind": ""})
		return
	log.append({"t": l.done, "text": "Galileo: the %s of fragment %s has arrived." % ["quick look" if l.coarse else "full record", w.key], "kind": "event"})
	if win_n == 0: win_n = w.n
	_queue("reading Galileo's tape", func(b): b.data = _play(w, l), func(b): l.data = b.data)

func _play(w: Dictionary, l: Dictionary) -> Dictionary:
	var every: int = Sl9Galileo.COARSE[w.kind] if l.coarse else 1
	if w.kind == "phot": return Sl9Galileo.photometry(l.a, l.b, seed, every)
	var pics := Sl9Galileo.pictures(l.a, l.b, w.filter, w.texp, seed, every)
	return {"kind": "camera", "frames": pics, "curve": Sl9Galileo.light_curve(pics)}

## How late the impacts reported so far have come, s: the mean, and how many it is from.
func late() -> Array:
	var s := 0.0
	var n := 0
	for k: String in Sl9Data.order():
		var f := Sl9Data.frag(k)
		if clock.t < float(f.t) + 3600.0 or f.lost or float(f.sigma) > 60.0: continue
		s += float(f.t) - float(f.pred)
		n += 1
	return [s / n if n > 0 else 0.0, n]

## When a fragment is expected, or was seen to strike once that is known.
func expected(key: String) -> float:
	var f := Sl9Data.frag(key)
	if clock.t > float(f.t) + 3600.0 and not f.lost: return f.t
	return float(f.pred) + float(late()[0])

## The player's own impact time for a site if they have one, else the reported one.
func impact_time(key: String) -> float:
	return float(rises[key].t0) if rises.has(key) else expected(key)

# STATIONS

func stations() -> Array:
	var v := plan.after(clock.t)
	var st := "The campaign's visits are over"
	var ok := true
	if not v.is_empty():
		if clock.t >= float(v.from):
			st = "Jupiter in sight for %d min more" % ceili((float(v.to) - clock.t) / 60.0)
			if Sl9Plan.in_saa(v, clock.t):
				st = "In the South Atlantic Anomaly"
				ok = false
		else: st = "Jupiter behind the Earth, back in %d min" % ceili((float(v.from) - clock.t) / 60.0)
	var g := "Tape %d%% used · 10 bits/s" % roundi(100.0 * tape.used() / Sl9Galileo.TAPE_BITS)
	return [
		{"key": "hubble", "name": "Hubble", "where": "low Earth orbit", "site": "hubble", "status": st, "ok": ok, "tip": "2.4 m telescope 595 km up. The Earth hides Jupiter for a third of every orbit"},
		{"key": "galileo", "name": "Galileo", "where": "238 million km from Jupiter", "site": "galileo", "status": g, "ok": true, "tip": "On its way to Jupiter with a jammed antenna. It sees the impacts directly"},
	]

func source_view() -> EventView:
	scene = Sl9View.new()
	return scene

func build_console() -> EventConsole:
	return Sl9Console.new()

func timeline() -> Dictionary:
	var m := []
	for k: String in Sl9Data.order():
		var f := Sl9Data.frag(k)
		var known: bool = clock.t > float(f.t) + 3600.0 and not f.lost
		m.append({"t": f.t if known else f.pred, "label": k if not k in ["J", "M", "P2", "P1", "Q2", "T"] else "",
			"tip": "Fragment %s: %s %s" % [k, "struck" if known else "predicted for", clock.stamp(f.t if known else f.pred, -1).substr(5)]})
	m.append({"t": 66.0 * DAY, "label": "Band", "tip": "The scars have run together into a dark band", "hidden": true})
	return {"t0": OPEN, "t1": END, "segments": [[OPEN, 0.0, 0.5], [0.0, 6.0 * DAY, 6.0], [6.0 * DAY, END, 1.0]], "marks": m}

func rates() -> Array:
	return [["1×", 1.0], ["1 min/s", 60.0], ["10 min/s", 600.0], ["2 h/s", 7200.0], ["2 d/s", 2.0 * DAY]]

func auto_rate(t: float) -> float:
	if view == "source": return Sl9View.pace(t)
	if station == "galileo":
		for w: Dictionary in tape.windows:
			if t > float(w.from) - 60.0 and t < float(w.to): return 30.0
	var next := INF
	for v: Dictionary in plan.visits:
		if not v.booked or t > float(v.to): continue
		next = minf(next, maxf(float(v.from) - t, 0.0))
		if t < float(v.from): continue
		var when := expected(v.key)
		return 60.0 if v.programme == "plume" and absf(t - when - 300.0) < 900.0 else 240.0
	if t > 8.0 * DAY: return 2.0 * DAY
	return clampf(next / 3.0, 240.0, 7200.0)

# HUBBLE'S PLAN

func visit() -> Dictionary:
	return plan.visit(visit_n)

func left() -> int:
	return Sl9Plan.BUDGET - plan.booked().size()

## Take up visit `n`, with the site and programme it suits best unless it is already booked.
func choose_visit(n: int) -> void:
	visit_n = clampi(n, 1, plan.visits.size())
	var v := visit()
	if v.booked:
		site_key = v.key
		programme = v.programme
	else:
		var k := Sl9Plan.best_key(v, late()[0])
		if k != "": site_key = k
		programme = Sl9Plan.suits(v, expected(site_key))
	events.deck_dirty()

func book(n := 0) -> bool:
	if n > 0: visit_n = n
	var v := visit()
	if v.is_empty() or clock.t > float(v.from):
		_toast("That visit has begun. Choose a later one.")
		return false
	if not v.booked and left() <= 0:
		_toast("All %d visits are booked. Cancel one to free it." % Sl9Plan.BUDGET)
		return false
	v.booked = true
	v.key = site_key
	v.programme = programme
	v.filter = filter
	v.texp = texp
	_replan()
	return true

func cancel(n := 0) -> void:
	var v := plan.visit(n if n > 0 else visit_n)
	if v.is_empty() or clock.t > float(v.from): return
	v.booked = false
	_replan()

func suggest() -> void:
	plan.suggest(clock.t, late()[0])
	_replan()
	note("A suggested plan is booked: %d visits, from the predictions as they stand." % plan.booked().size())

func _replan() -> void:
	_due.clear()
	for v: Dictionary in plan.booked():
		if v.programme == "hand": continue
		for x: Array in Sl9Plan.exposures(v):
			if float(x[0]) >= clock.t: _due.append({"t": x[0], "key": v.key, "chip": v.chip, "filter": x[1], "texp": x[2], "visit": v.n})
	_due.sort_custom(func(a, b): return a.t < b.t)
	events.deck_dirty()

func can_expose() -> bool:
	var v := plan.after(clock.t)
	return not v.is_empty() and clock.t >= float(v.from) and clock.t + texp <= float(v.to) and (v.programme == "hand" if v.booked else left() > 0)

## One exposure now, with the filter and time set. It takes a visit if this one was not booked.
func expose() -> bool:
	var v := plan.after(clock.t)
	if v.is_empty() or clock.t < float(v.from):
		_toast("Jupiter is behind the Earth.")
		return false
	if v.booked and v.programme != "hand":
		_toast("This visit runs its own programme.")
		return false
	if clock.t + texp > float(v.to):
		_toast("Jupiter sets before that exposure would end.")
		return false
	if clock.t < _hand + Sl9Plan.GAP * 0.35:
		_toast("The camera is still reading out the last frame.")
		return false
	if not v.booked:
		if left() <= 0:
			_toast("All %d visits are used." % Sl9Plan.BUDGET)
			return false
		v.booked = true
		v.programme = "hand"
		v.key = site_key
	_hand = clock.t + texp
	latest = true
	_expose({"t": clock.t, "key": site_key, "chip": "wfpc2_pc", "filter": filter, "texp": texp, "visit": v.n})
	return true

# FRAMES

## Frames of the site in hand for a page: every one, those that may hold a plume, or its ring.
func listed(what := "") -> Array:
	var when := expected(site_key)
	var out := []
	for f: Dictionary in frames:
		if what == "": out.append(f.id)
		elif f.key == site_key:
			var a: float = float(f.t) - when
			if what == "plume" and a > -900.0 and a < 2100.0: out.append(f.id)
			elif what == "ring" and a > 3000.0 and a < 16000.0 and f.filter != "F255W": out.append(f.id)
	return out

func pick(id: int) -> void:
	if id < 0 or id >= frames.size(): return
	frame = id
	latest = id == frames.size() - 1
	events.deck_dirty()

func step_frame(d: int, what := "") -> void:
	var l := listed(what)
	if l.is_empty(): return
	var i := l.find(frame)
	pick(l[clampi(i + d, 0, l.size() - 1)] if i >= 0 else l[0 if d > 0 else -1])

## The frame in hand, developed, or {} while it is in the tank.
func shown() -> Dictionary:
	return _cache.get(frame, {})

func develop(id: int) -> void:
	if id < 0 or _cache.has(id): return
	var d: Dictionary = frames[id]
	_queue("developing", func(b): b.f = _develop(d), func(b): _store(id, b.f))

func _store(id: int, f: Dictionary) -> void:
	_cache[id] = f
	_used.erase(id)
	_used.append(id)
	if _used.size() > KEEP: _cache.erase(_used.pop_front())

static func _develop(d: Dictionary) -> Dictionary:
	var f := Sl9Camera.take(d.t, d.key, d.chip, d.filter, d.texp, d.seed, d.radiation)
	f.id = d.id
	f.radiation = d.radiation
	f.reg = Sl9Measure.register(f)
	f.pictures = Sl9Picture.all(f)
	return f

## Run `work(frame, box)` on frame `id`, developing it first if it has to.
func _with(id: int, what: String, work: Callable, adopt: Callable) -> void:
	var d: Dictionary = frames[id]
	var have: Dictionary = _cache.get(id, {})
	_queue(what, func(b):
		b.f = have if not have.is_empty() else _develop(d)
		work.call(b.f, b),
		func(b):
			_store(id, b.f)
			adopt.call(b))

# THE PLUME

## Read the plume's top in a frame near a click (px), or wherever it stands.
func read_plume(id := -1, click := Vector2(NAN, NAN), quiet := false) -> void:
	if id < 0: id = frame
	if id < 0: return
	var key: String = frames[id].key
	_with(id, "tracing the plume", func(f, b): b.p = Sl9Measure.plume(f, f.reg.geom, click),
		func(b):
			if b.p.is_empty():
				if not quiet: _toast("Nothing stands clear of the limb there.")
				return
			if not heights.has(key): heights[key] = {}
			heights[key][id] = b.p
			_fit_plume(key))

func drop_plume(id: int) -> void:
	for k: String in heights:
		if heights[k].erase(id): _fit_plume(k)
	events.deck_dirty()

func _fit_plume(key: String) -> void:
	rises.erase(key)
	var pts: Array = heights[key].values()
	if pts.size() < 3: return
	var b := Sl9Measure.ballistic(pts, float(Sl9Data.frag(key).pred) + 420.0)
	if b.is_empty(): return
	rises[key] = b
	measure("top", b.top, b.top_sigma, "site " + key)
	measure("launch", b.v, b.v_sigma, "site " + key)
	_late(key, b.t0, b.t0_sigma)
	_fit_rings()

func _late(key: String, t0: float, sigma: float) -> void:
	var had: Dictionary = measured.get("late", {})
	if not had.is_empty() and had.note == "fragment " + key and float(had.sigma) * 60.0 < sigma: return
	measure("late", (t0 - float(Sl9Data.frag(key).pred)) / 60.0, sigma / 60.0, "fragment " + key)

# THE RING

## Find the site's dark core in a frame, near a click if there is one.
func read_core(id := -1, click := Vector2(NAN, NAN), quiet := false) -> void:
	if id < 0: id = frame
	if id < 0: return
	var key: String = frames[id].key
	_with(id, "finding the core", func(f, b):
		b.c = Sl9Measure.core(f, f.reg.geom, click)
		if not b.c.is_empty(): b.prof = Sl9Measure.profile(f, f.reg.geom, b.c),
		func(b):
			if b.c.is_empty():
				if not quiet: _toast("No spot stands out there.")
				return
			if not cores.has(key): cores[key] = {}
			b.c.prof = b.prof
			cores[key][id] = b.c
			_fit_place(key))

func _fit_place(key: String) -> void:
	var la := []; var lo := []
	var first: float = cores[key].values()[0].lon_w
	for c: Dictionary in cores[key].values():
		la.append(float(c.lat))
		lo.append(first + wrapf(float(c.lon_w) - first, -180.0, 180.0))
	var a := _mean(la, 0.2); var b := _mean(lo, 0.25)
	measure("lat", a[0], a[1], "site " + key)
	measure("lon", fposmod(b[0], 360.0), b[1], "site " + key)

## Mean and its error. One frame alone is good to a pixel or so, 0.35° there; `floor` is what
## the streak beside the core shifts it by in every frame alike.
static func _mean(a: Array, floor: float) -> Array:
	var m := 0.0
	for v: float in a: m += v / a.size()
	var s := 0.0
	for v: float in a: s += (v - m) * (v - m)
	return [m, sqrt(pow(maxf(sqrt(s / maxf(a.size() - 1, 1.0)), 0.35 if a.size() < 3 else 0.0), 2.0) / a.size() + floor * floor)]

## Fit the ring near `km` from the core of a frame whose core is found.
func read_ring(km := NAN, id := -1, quiet := false) -> void:
	if id < 0: id = frame
	if id < 0: return
	var key: String = frames[id].key
	_with(id, "fitting the ring", func(f, b):
		var c: Dictionary = cores.get(key, {}).get(id, {})
		if c.is_empty():
			c = Sl9Measure.core(f, f.reg.geom)
			if c.is_empty(): return
			c.prof = Sl9Measure.profile(f, f.reg.geom, c)
		b.c = c
		b.r = Sl9Measure.ring(f, c.prof, km),
		func(b):
			if b.has("c"):
				if not cores.has(key): cores[key] = {}
				cores[key][id] = b.c
				_fit_place(key)
			if b.get("r", {}).is_empty():
				if not quiet: _toast("No ring stands out from the clouds there.")
				return
			if not radii.has(key): radii[key] = {}
			radii[key][id] = b.r
			_fit_rings())

func drop_ring(id: int) -> void:
	for k: String in radii: radii[k].erase(id)
	_fit_rings()
	events.deck_dirty()

func _fit_rings() -> void:
	var pts := []
	for k: String in radii:
		var t0 := impact_time(k)
		for r: Dictionary in radii[k].values(): pts.append({"key": k, "age": float(r.t) - t0, "km": r.km, "sigma": r.sigma, "id": r.get("id", -1)})
	spread = {}
	if pts.size() < 3: return
	var b := Sl9Measure.ring_fit(pts)
	if b.is_empty() or int(b.n) < 3: return
	b.pts = pts
	spread = b
	measure("ring", b.v, b.sigma, "%d frames of %s" % [b.n, ", ".join(PackedStringArray(radii.keys()))])

## Trace every frame of the page that has not been read.
func read_all(what: String) -> void:
	for id: int in listed(what):
		if what == "plume" and not heights.get(site_key, {}).has(id): read_plume(id, Vector2(NAN, NAN), true)
		if what == "ring" and not radii.get(site_key, {}).has(id): read_ring(NAN, id, true)

# GALILEO

func set_window() -> bool:
	var f := Sl9Data.frag(rec.key)
	var a: float = float(f.pred) + float(rec.start) * 60.0
	var why := tape.add(clock.t, rec.kind, rec.key, a, a + float(rec.length) * 60.0)
	if why != "":
		_toast(why)
		return false
	win_n = tape.windows[-1].n
	note("Galileo will record %d min from %s UTC for fragment %s." % [roundi(float(rec.length)), clock.stamp(a, -1).substr(5), rec.key])
	return true

func window() -> Dictionary:
	return tape.window(win_n)

## Ask for a stretch in full, seconds after the predicted time.
func play_full(from: float, to: float) -> void:
	var w := window()
	if w.is_empty() or w.state != "taped" or not is_finite(from): return
	var pred: float = Sl9Data.frag(w.key).pred
	var a := pred + from
	var b := pred + to
	if minf(b, w.to) - maxf(a, w.from) < 2.0:
		_toast("Galileo recorded nothing then.")
		return
	var at := tape.ask(clock.t, w, a, b, false)
	note("Asked Galileo for %d s in full: it will all be here by %s." % [roundi(minf(b, w.to) - maxf(a, w.from)), clock.stamp(at, -1)])

## Run the clock on to when the next stretch has come down.
func wait_link() -> void:
	var l := Sl9Tape.pending(window())
	if l.is_empty(): return
	if events != null: events.skip_to(float(l.done) + 1.0)

func read_flash() -> void:
	var l := Sl9Tape.best(window())
	if l.is_empty(): return
	var key: String = window().key
	if l.data.kind == "camera":
		var c: Dictionary = l.data.curve
		var t0 := Sl9Galileo.onset(c)
		if is_nan(t0):
			_toast("No flash in this record.")
			return
		reading = {"key": key, "onset": t0, "camera": true}
		_late(key, t0, Sl9Galileo.FRAME_S * 0.5 * (Sl9Galileo.COARSE.camera if l.coarse else 1))
		return
	var r := Sl9Galileo.read_flash(l.data)
	if r.is_empty():
		_toast("No flash in this record." if not l.coarse else "Too coarse to read. Drag across the flash and ask for it in full.")
		return
	reading = r
	reading.key = key
	reading.coarse = l.coarse
	_late(key, r.onset, 1.0 if not l.coarse else 4.0)
	if l.coarse:
		note("The quick look puts fragment %s's flash near %s. Its temperature needs the full record." % [key, clock.stamp(r.onset, 0).substr(11)])
		return
	measure("temp", r.temp, r.temp_s, "fragment " + key)
	measure("size", r.size, r.size_s, "fragment " + key)

# WHAT COMES OF IT

func results() -> Array:
	var on := func(k: String) -> String: return String(measured.get(k, {}).get("note", "")).get_slice(" ", 1)
	var top_key: String = on.call("top")
	var late_key: String = on.call("late") if measured.has("late") else "G"
	var place: String = on.call("lat") if measured.has("lat") else "G"
	var f := Sl9Data.frag(late_key)
	var s := Sl9Data.frag(place)
	# Galileo's published reading is of G alone.
	var of_g: bool = not measured.has("temp") or on.call("temp") == "G"
	return [
		{"key": "late", "label": "Fragment %s came late by" % late_key, "unit": "min", "published": (float(f.t) - float(f.pred)) / 60.0, "sigma": float(f.sigma) / 60.0, "source": "Chodas & Yeomans 1996", "digits": 2},
		{"key": "top", "label": "Plume height", "unit": "km", "published": Sl9Data.PLUME_G_KM if top_key == "G" else Sl9Data.PLUME_KM, "sigma": 300.0, "source": "Hammel et al. 1995", "digits": 0},
		{"key": "launch", "label": "Launch speed", "unit": "km/s", "published": 11.8, "sigma": 0.6, "source": "Harrington & Deming 2001; error from the height's", "digits": 2, "tip": "Harrington & Deming 2001; error from the height's. Height and speed are one measurement seen two ways: how high a stone goes is set by how fast it left"},
		{"key": "ring", "label": "Ring speed", "unit": "m/s", "published": Sl9Data.RING_V * 1000.0, "sigma": 20.0, "source": "Hammel et al. 1995", "digits": 0},
		{"key": "lat", "label": "Site %s latitude" % place, "unit": "°", "published": s.lat, "sigma": 0.2, "source": "Chodas & Yeomans 1996; error assumed", "digits": 2},
		{"key": "lon", "label": "Site %s longitude" % place, "unit": "° W", "published": s.lon_w, "sigma": 0.5, "source": "Chodas & Yeomans 1996; error assumed", "digits": 1},
		{"key": "temp", "label": "Flash temperature", "unit": "K", "published": 8000.0 if of_g else NAN, "sigma": 1000.0, "source": "Galileo on G, 1994: 8,000 K or more; error assumed" if of_g else "published for G only: 8,000 K or more", "digits": 0},
		{"key": "size", "label": "Flash diameter", "unit": "km", "published": 7.0 if of_g else NAN, "sigma": 1.0, "source": "Galileo on G, 1994: about 7 km; error assumed" if of_g else "published for G only: about 7 km", "digits": 1},
	]

func hint() -> String:
	var b := plan.booked()
	var known: int = late()[1]
	if station == "galileo":
		if tape.windows.is_empty(): return "Choose a fragment and set a recording window round its expected time, at least 6 hours ahead."
		var w := window()
		if w.is_empty() or w.state == "set": return "The window is set. Let the clock run past it; Galileo records by itself."
		var l := Sl9Tape.best(w)
		if l.is_empty(): return "The quick look is trickling down. Press Wait for it, or do Hubble's work meanwhile."
		if l.coarse and not Sl9Tape.pending(w).is_empty(): return "The full record is on its way. Press Wait for it."
		if l.coarse: return "Open Flash and drag across the flash, then ask for that stretch in full."
		if not measured.has("temp") and w.kind == "phot": return "The full record is here. Press Read the flash for its temperature and size."
		return "Compare the flash's start with the prediction, then look at Hubble's frames."
	if b.is_empty() and clock.t > 5.8 * DAY: return "The week went by with no visit booked. Run the event again to plan it, or let months pass and watch the scars merge."
	if b.is_empty(): return "Hubble needs a plan. Pick a visit during which a fragment is expected and book it, or press Suggest a week."
	if frames.is_empty(): return "Press Follow and let the clock run to your first visit. The camera works through its programme by itself."
	if known >= 2 and left() > 0 and clock.t < 5.0 * DAY and measured.is_empty(): return "The impacts run about %d minutes late. Check that your next visits still catch them." % roundi(late()[0] / 60.0)
	# The site in hand first, then the others in order.
	var seen := frames.filter(func(f): return f.key == site_key) + frames
	if not measured.has("top"):
		for f: Dictionary in seen:
			var a: float = float(f.t) - expected(f.key)
			if a > 200.0 and a < 900.0: return "Open Plume, choose site %s and click the top of the plume in three or more frames." % f.key
	if not measured.has("ring"):
		for f: Dictionary in seen:
			var a: float = float(f.t) - expected(f.key)
			if Sl9Data.RING_SITES.has(f.key) and a > 3600.0 and a < 10000.0: return "Open Ring, choose site %s, find the dark core and mark the thin ring round it in several frames." % f.key
	if tape.windows.is_empty() and clock.t < 5.5 * DAY: return "Set a recording window on Galileo as well: only it can see the flashes."
	if clock.t < 6.0 * DAY: return "Let the clock run on to the next visit, or change the visits still ahead."
	return "The bombardment is over. Read the remaining frames, or run on for months to see the scars merge."

func act(action: String, arg: String) -> bool:
	settle()
	var a := arg.split(",", false)
	match action:
		"page": page[station] = arg
		"visit": choose_visit(int(arg))
		"site": site_key = arg
		"programme": programme = arg
		"filter": filter = arg
		"texp": texp = float(arg)
		"book":
			if a.size() > 1: site_key = a[1]
			if a.size() > 2: programme = a[2]
			if not book(int(a[0]) if a.size() > 0 else 0): return false
		"cancel": cancel(int(arg))
		"suggest": suggest()
		"expose": return expose()
		"go": events.skip_to(float(arg))
		"frame":
			if arg == "last": pick(frames.size() - 1)
			else: pick(int(arg))
		"list":
			var l := listed(a[0] if a[0] != "all" else "")
			if l.is_empty(): return false
			pick(l[clampi(int(a[1]), 0, l.size() - 1)])
		"plume":
			if arg == "all": read_all("plume")
			else: read_plume(-1, Vector2(float(a[0]), float(a[1])) if a.size() == 2 else Vector2(NAN, NAN))
		"core": read_core(-1, Vector2(float(a[0]), float(a[1])) if a.size() == 2 else Vector2(NAN, NAN))
		"ring":
			if arg == "all": read_all("ring")
			else: read_ring(float(arg) if arg != "" else NAN)
		"record": rec = {"kind": a[0], "key": a[1], "start": float(a[2]), "length": float(a[3])}
		"set": return set_window()
		"window": win_n = int(arg)
		"wait": wait_link()
		"full": play_full(float(a[0]), float(a[1]))
		"flash": read_flash()
		"look":
			if scene == null: return false
			scene.look(arg)
		_: return false
	if frame >= 0: develop(frame)
	settle()
	_mount()
	return true
