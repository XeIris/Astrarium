class_name M87Console
extends EventConsole

# The console of the M87 campaign, one desk at a time: the nights and the array, the
# correlator's fringe search, and the imaging. It draws from M87Run and keeps nothing.

const KIND_NAMES := {"residual": "Residual", "beam": "Beam", "image": "Image"}
## Coverage and amplitudes are coloured by which part of the array made them.
const FAMILY := {
	"short": [EventPlot.DIM, "same mountain"], "america": [EventPlot.GREEN, "Arizona and Mexico"], "chile": [EventPlot.BLUE, "to Chile"],
	"spain": [EventPlot.AMBER, "to Spain"], "hawaii": [EventPlot.VIOLET, "to Hawaiʻi"],
}

var ev: M87Run:
	get: return run as M87Run
var table: M87Charts.AirTable
var globe: M87Charts.Globe
var uv: EventPlot
var amp: EventPlot
var fmap: EventPlot
var sky: M87Charts.SkyMap
var beam_map: M87Charts.SkyMap
var rest_map: M87Charts.SkyMap
var go_b: HudButton
var no_b: HudButton
var outs := {}
var uses := {}
var others := {}
var tools: Array = []
var auto_b: HudButton
var measure_b: HudButton
var fit_b: HudButton
var _stamp := -1
var _globe_t := 0.0
var _uv_key := ""
var _day := -1
var _seen := ""

func build() -> void:
	table = null; globe = null; uv = null; amp = null; fmap = null; sky = null; beam_map = null; rest_map = null; go_b = null; measure_b = null
	outs = {}; uses = {}; others = {}; tools = []
	_stamp = -1
	_uv_key = ""
	_day = -1
	_seen = ev.view
	if ev.view == "source":
		_build_source()
		return
	choice(self, "desk", M87Run.DESKS, func(d): ev.set_desk(d))
	match ev.desk:
		"plan": _build_plan()
		"corr": _build_corr()
		"image": _build_image()

## Columns side by side when there is room, one under another when docked.
func _cols(widths: Array) -> Array:
	if not wide:
		var out := []
		for i in widths.size(): out.append(self)
		return out
	var g := Hud.grid(self, widths, 22.0, 0.0, 4.0, 0.0)
	return widths.map(func(_w): return Hud.stack(g))

## Only the likely next step is lit.
static func _next(row: Array, which: int) -> void:
	for i in row.size():
		var kind := "Primary" if i == which else "Add"
		if row[i].kind != kind: row[i].set_kind(kind)

# THE CAMPAIGN

func _build_plan() -> void:
	var c := _cols([1.0, 1.12])
	head(c[0], "The call", true)
	note(c[0], "", "call")
	var g := Hud.grid(c[0], [1.0, 1.0], 8.0, 0.0, 0.0, 10.0)
	go_b = button(g, "Primary", "Go", func(): ev.call_night(true), "Spend one of the five nights on this one")
	no_b = button(g, "Add", "Stand down", func(): ev.call_night(false), "Leave this night and wait for a better one")
	table = M87Charts.AirTable.new(EhtArray.ORDER.filter(func(k): return k != "spt"))
	c[0].add_child(HudStack.m(table, 0.0, 6.0))
	note(c[0], "τ is the opacity straight up at 1.3 mm. Colour compares it with each site's usual April. Forecasts are drawn for this run, about the published weather.")
	head(c[0], "Schedule")
	choice(c[0], "plan", [["equal", "1 : 1", "As many scans of 3C 279 as of M87: the fewest M87 scans, the best watched pointing"], ["twice", "2 : 1", "Two scans of M87 for each of 3C 279"], ["only", "M87 only", "The most M87 scans, with nothing to show when a dish drifts off"]], func(p): ev.set_plan(p))
	note(c[0], "", "plan")
	head(c[0], "Taking part")
	var o := Hud.grid(c[0], [1.0, 1.0, 1.0, 1.0], 6.0, 6.0, 0.0, 8.0)
	for k: String in EhtArray.ORDER:
		if k == "spt": continue
		outs[k] = button(o, "Toggle", String(EhtArray.STATIONS[k].name).replace(" 30 m", ""), func(): ev.set_out(k, not ev.campaign.out.has(k)), "%s. Click to keep it out of the scans, or let it back in" % EhtArray.STATIONS[k].place)
	head(c[1], "The Earth from M87", wide)
	var two := Hud.grid(c[1], [1.0, 1.0], 14.0, 0.0, 0.0, 8.0)
	globe = M87Charts.Globe.new()
	two.add_child(globe)
	uv = _uv_plot(two)
	note(c[1], "Left: what each pair of dishes measures depends on how far apart they look from M87. Right: those lengths, in billions of wavelengths, as the Earth turns. East is right on the globe, which we see from outside, and left on the sky.")
	facts(c[1], [["nights", "Nights used"], ["scans", "Scans tonight"], ["points", "Points of coverage"], ["longest", "Longest baseline"]])

func _uv_plot(parent: Node) -> EventPlot:
	var p := EventPlot.new(1.0).range_x(9.5, -9.5).range_y(-9.5, 9.5)
	p.x_label = "u (Gλ), east on the left"
	p.y_label = "v (Gλ)"
	parent.add_child(p)
	return p

# THE SOURCE

func _build_source() -> void:
	head(self, "How far away", true)
	choice(self, "place", [["ring", "The ring", "From 38 GM/c², about 2400 AU"], ["base", "Foot of the jet", "From about a light year"], ["jet", "The jet", "From about a thousand light years"], ["galaxy", "The galaxy", "From about forty thousand light years"]], func(k): ev.source.go(k), 2)
	note(self, "Drag to go round it, scroll to come closer.")
	head(self, "Seen in")
	choice(self, "band", [["mm", "1.3 mm waves", "What the Event Horizon Telescope recorded, in false colour"], ["visible", "Visible light", "What an eye might see. No telescope can show the ring in visible light"]], func(k): ev.source.set_band(k))
	choice(self, "beam", [[false, "As sharp as you like", "The ray trace itself"], [true, "As the EHT could see it", "What an array the size of the Earth can resolve, from Earth's direction"]], func(k): ev.source.set_beam(k))
	head(self, "Size")
	choice(self, "scale", [[true, "Solar System on", "Lay the orbits of Neptune and Pluto and the distance of Voyager 1 over the hole"], [false, "Off", "Take them away"]], func(k): ev.source.set_scale_on(k))
	facts(self, [["dist", "Your distance"], ["shadow", "Shadow", "Where no light reaches us: 10 GM/c² across"], ["turn", "One orbit", "Of gas at 4 GM/c², where the glow peaks"], ["mass", "Mass"]])
	note(self, "From Earth the ring is 42 millionths of an arcsecond across. The Hubble telescope's finest detail is a thousand times coarser.")

func _sync_source() -> void:
	var s := ev.source
	if s == null: return
	set_choice("band", s.band)
	set_choice("scale", s.scale_on)
	set_choice("beam", s.beam_on)
	put("dist", M87View.length_text(s.radius))
	put("shadow", M87View.length_text(10.2))
	put("turn", "%.0f days" % (TAU * (pow(4.0, 1.5) + M87Image.SPIN) * M87View.SECS / 86400.0))
	put("mass", "6.5 × 10⁹ M☉")

# THE CORRELATOR

func _build_corr() -> void:
	var c := _cols([1.15, 1.0])
	head(c[0], "Fringe search", true)
	fmap = EventPlot.new(0.62).range_x(-12.25, 11.75).range_y(-550.0, 516.7).set_mode("pick")
	fmap.name = "Fringe map"
	fmap.x_label = "delay (ns)"
	fmap.y_label = "fringe rate (mHz)"
	fmap.tooltip_text = "Click the cell that stands out from the noise"
	fmap.picked.connect(func(x, y): ev.pick_fringe(roundi(x * 2.0 + VlbiSim.DELAYS * 0.5), roundi(y / 1000.0 * VlbiSim.LOOK_SECS + VlbiSim.RATES * 0.5)))
	c[0].add_child(HudStack.m(fmap, 0.0, 6.0))
	note(c[0], "", "fringe")
	var g := Hud.grid(c[0], [1.0, 1.0], 8.0, 0.0, 0.0, 8.0)
	button(g, "Toggle", "Another scan", func(): ev.next_look(), "Search a different scan of the night on the same baseline")
	button(g, "Toggle", "Fit the rest", func(): ev.fit_rest(), "Search the remaining stations by machine, against any that already have a clock")
	head(c[1], "Between", wide)
	note(c[1], "Reference")
	var refs := []
	var oth := []
	for k: String in EhtArray.ORDER:
		if k == "spt": continue
		var n := String(EhtArray.STATIONS[k].name).replace(" 30 m", "")
		refs.append([k, n, "Search against %s. The most sensitive station makes the best reference" % EhtArray.STATIONS[k].name])
		oth.append([k, n, "Look for %s's clock" % EhtArray.STATIONS[k].name])
	choice(c[1], "ref", refs, func(k): ev.set_ref(k), 4)
	note(c[1], "Station to find")
	choice(c[1], "other", oth, func(k): ev.set_other(k), 4)
	note(c[1], "", "clocks")
	_night_row(c[1])
	head(c[1], "Fringe strength")
	amp = _amp_plot(c[1], 0.5)
	note(c[1], "Each point is a scan on one baseline, before any gain is corrected.")

func _night_row(parent: Node) -> void:
	head(parent, "Night")
	var opts := []
	for d: int in ev.campaign.recorded(): opts.append([d, "%d April" % d, "Correlate and image the %d scans of %d April" % [ev.campaign.scans(d).size(), d]])
	if opts.is_empty(): note(parent, "No night has been recorded.")
	else: choice(parent, "night", opts, func(d): ev.load_night(d), 3 if not wide else 5)

func _amp_plot(parent: Node, asp: float) -> EventPlot:
	var p := EventPlot.new(asp).range_x(0.0, 9.0).range_y(0.003, 2.0, true)
	p.x_label = "baseline (Gλ)"
	p.y_label = "correlated flux (Jy)"
	parent.add_child(HudStack.m(p, 0.0, 6.0))
	return p

# THE IMAGE

func _build_image() -> void:
	var c := _cols([1.0, 0.92])
	head(c[0], "The sky at M87*", true)
	sky = M87Charts.SkyMap.new().pickable(true)
	sky.tooltip_text = "Click to add a window for CLEAN to look in"
	sky.clicked.connect(func(e, n): ev.add_window(e, n))
	c[0].add_child(HudStack.m(sky, 0.0, 8.0))
	choice(c[0], "map", [["residual", "Residual", "What the model does not explain yet. At the start this is the dirty map"], ["beam", "Beam", "What a single point would look like through these baselines"], ["image", "Image", "The light found so far, through a 20 µas beam"]], func(k):
		ev.map_kind = k
		ev.touch())
	facts(c[0], [["flux", "Light found", "Of the 0.6 Jy CLEAN stops at"], ["rms", "Residual", "Scatter left inside the windows"], ["chi", "Closure χ²", "How far the image is from the closure phases, which no station's error can touch. 1 is a perfect fit; CLEAN rarely gets there"], ["rounds", "Rounds", "Rounds of self-calibration so far"]])
	head(c[1], "Make it", wide)
	var a := Hud.grid(c[1], [1.0, 1.0], 8.0, 8.0, 0.0, 8.0)
	auto_b = button(a, "Add", "Run %d rounds" % VlbiClean.ROUNDS, func(): ev.do_auto(), "Start phases, then CLEAN and self-calibrate %d times, amplitudes joining in half way" % VlbiClean.ROUNDS)
	tools.append(auto_b)
	tools.append(button(a, "Add", "Start over", func(): ev.do_restart(), "Forget the model and every correction"))
	var h := Hud.grid(c[1], [1.0, 1.0, 1.0], 6.0, 6.0, 0.0, 8.0)
	for t: Array in [["Start phases", func(): ev.do_first(), "Line the stations up on an even disc the size of the windows"], ["CLEAN 100", func(): ev.do_clean(100), "A hundred times: take a little of the brightest residual into the model"], ["Clear model", func(): ev.do_clear(), "Drop the light found but keep the corrections, to CLEAN again with better data"],
			["Cal phases", func(): ev.do_selfcal(false), "Turn each station's phase to agree with the model"], ["Cal all", func(): ev.do_selfcal(true), "Correct each station's phase and amplitude"], ["No windows", func(): ev.set_windows([]), "Remove every window. CLEAN needs at least one"]]:
		tools.append(button(h, "Toggle", t[0], t[1], t[2]))
	slider(c[1], "Loop gain", "The share of each peak CLEAN takes at once", 0.02, 0.3, 0.01, ev.gain, func(v):
		ev.gain = v
		ev.touch(), "gain")
	slider(c[1], "Window radius", "For the next window placed on the map", 5.0, 50.0, 1.0, ev.window_r, func(v):
		ev.window_r = v
		ev.touch(), "win")
	button(c[1], "Ghost", "Default window", func():
		ev.window_r = VlbiClean.WINDOW
		ev.set_windows([[0.0, 0.0, VlbiClean.WINDOW]]), "One window of 30 µas radius in the middle: the one the 2019 papers' CLEAN images used")
	head(c[1], "Stations in the image")
	var u := Hud.grid(c[1], [1.0, 1.0, 1.0, 1.0], 6.0, 6.0, 0.0, 6.0)
	for k: String in EhtArray.ORDER:
		if k == "spt": continue
		uses[k] = button(u, "Toggle", String(EhtArray.STATIONS[k].name).replace(" 30 m", ""), func(): ev.set_use(k, not ev.use[k]), "Leave %s out, or put it back, and start the image again" % EhtArray.STATIONS[k].name)
	head(c[1], "Measure it")
	var b := Hud.grid(c[1], [1.0, 1.0], 8.0, 8.0, 0.0, 6.0)
	measure_b = button(b, "Add", "Measure the ring", func(): ev.measure_ring(), "Find the ring's centre, diameter, width and bright side in this image")
	fit_b = button(b, "Add", "Fit closures", func(): ev.do_fit(), "Fit a ring to the closure phases and amplitudes, without any image")
	note(c[1], "", "ring")
	amp = _amp_plot(c[1], 0.46)
	note(c[1], "", "fit")
	_night_row(c[1])
	head(c[1], "Test yourself")
	note(c[1], "", "blind")
	var kinds := []
	for k: String in M87Run.TESTS: kinds.append([k, M87Run.TESTS[k], "Say the test source was this"])
	choice(c[1], "guess", kinds, func(k): ev.guess(k), 2)
	var e := Hud.grid(c[1], [1.0, 1.0], 8.0, 8.0, 0.0, 0.0)
	button(e, "Ghost", "Unnamed source", func(): ev.start_blind(), "Put a made-up source behind the same baselines and noise, and do not say which")
	button(e, "Ghost", "Back to M87", func(): ev.end_blind(), "Load the night's own data again")

# PER FRAME

func tick(dt: float) -> void:
	_globe_t -= dt
	if globe != null and _globe_t <= 0.0:
		_globe_t = 0.05
		globe.show_at(run.clock.jd(), ev.campaign.states(run.clock.t))

func sync() -> void:
	set_choice("desk", ev.desk)
	# The deck keeps the console from one docked view to the next; the source has its own.
	if (ev.view == "source") != (_seen == "source"):
		_seen = ev.view
		ev.events.deck.mount_console.call_deferred()
		return
	if _seen == "source":
		_sync_source()
		return
	match ev.desk:
		"plan": _sync_plan()
		"corr": _sync_corr()
		"image": _sync_image()

func _sync_plan() -> void:
	var t := run.clock.t
	var c := ev.campaign
	var d := c.deciding(t)
	_next([go_b], 0 if d != 0 else 1)
	go_b.set_enabled(d != 0)
	no_b.set_enabled(d != 0)
	var o := c.observing(t)
	var a := c.ahead(t)
	var left := M87Campaign.BUDGET - c.used()
	if d != 0: put("call", "Night of %d April: go or stand down? The call closes at 20h UT. %d of %d nights left." % [d, left, M87Campaign.BUDGET])
	elif o != 0: put("call", "Observing the night of %d April. %d nights left." % [o, left])
	elif a != 0: put("call", "The next call, for %d April, opens at 16h UT on the %dth." % [a, a - 1])
	else: put("call", "The campaign is over." if left > 0 else "All five nights are used.")
	var from := d if d != 0 else (a if a != 0 else M87Campaign.LAST)
	if from != _day:
		_day = from
		var cols := []
		for i in 3:
			var n: int = from + i
			if n > M87Campaign.LAST: break
			cols.append({"title": "%d April" % n, "sub": ("tonight" if d != 0 else "next call") if i == 0 else "+%d day%s" % [i, "" if i == 1 else "s"], "cells": c.forecast(n, from)})
		table.show_cols(cols)
	set_choice("plan", c.plan)
	put("plan", {"equal": "A scan of M87 every 18 minutes.", "twice": "A scan of M87 every 13 minutes. Dishes drift half as far again between checks.", "only": "A scan of M87 every 9 minutes. Nothing shows when a dish drifts off, and it will."}[c.plan])
	for k: String in outs: (outs[k] as HudButton).set_active(not c.out.has(k))
	put("nights", "%d of %d" % [c.used(), M87Campaign.BUDGET])
	# The night on show: the one under way, else the last one recorded.
	var rec := c.recorded()
	var show_d: int = o if o != 0 else (rec[-1] if not rec.is_empty() else 0)
	var n := c.scans(show_d).size()
	var key := "%d:%d" % [show_d, n]
	if key == _uv_key: return
	_uv_key = key
	_draw_uv(uv, ev.coverage(show_d) if show_d != 0 else {})
	put("scans", str(n))
	var cov := ev.coverage(show_d) if show_d != 0 else {}
	put("points", str(cov.u.size()) if cov.has("u") else "0")
	var far := 0.0
	if cov.has("u"):
		for q in cov.u.size(): far = maxf(far, sqrt(cov.u[q] * cov.u[q] + cov.v[q] * cov.v[q]))
	put("longest", "%.1f Gλ, %d km" % [far / 1e9, roundi(far * EhtArray.C / EhtArray.FREQ / 1000.0)] if far > 0.0 else "—")

static func family(a: int, b: int) -> String:
	var ka: String = EhtArray.ORDER[a]
	var kb: String = EhtArray.ORDER[b]
	if EhtArray.TWINS.get(ka, "") == kb: return "short"
	if "pv" in [ka, kb]: return "spain"
	if ka in ["jcmt", "sma"] or kb in ["jcmt", "sma"]: return "hawaii"
	return "chile" if ka in ["alma", "apex"] or kb in ["alma", "apex"] else "america"

func _draw_uv(p: EventPlot, d: Dictionary) -> void:
	var sets := {}
	for k: String in FAMILY: sets[k] = PackedVector2Array()
	if d.has("u"):
		for q in d.u.size():
			var at := Vector2(d.u[q], d.v[q]) / 1e9
			sets[family(d.a[q], d.b[q])].append(at)
			sets[family(d.a[q], d.b[q])].append(-at)
	var items := []
	for k: String in FAMILY: items.append({"kind": "points", "pts": sets[k], "col": FAMILY[k][0], "w": 1.7})
	var row := 0
	for k: String in ["spain", "hawaii", "chile", "america"]:
		items.append({"kind": "text", "at": Vector2(9.0, 8.6), "off": Vector2(0.0, 11.0 * row), "text": FAMILY[k][1], "col": FAMILY[k][0], "fs": 8.0})
		row += 1
	p.show_items(items)

## Amplitudes against baseline length, with the fitted ring's curve when there is one.
func _draw_amp() -> void:
	if amp == null: return
	var items := []
	var d := ev.raw
	if not d.is_empty():
		var sets := {}
		for k: String in FAMILY: sets[k] = PackedVector2Array()
		for q in d.u.size():
			var a: String = EhtArray.ORDER[d.a[q]]
			var b: String = EhtArray.ORDER[d.b[q]]
			if d.flag[q] != 0 or not ev.known.has(a) or not ev.known.has(b) or not ev.use[a] or not ev.use[b]: continue
			sets[family(d.a[q], d.b[q])].append(Vector2(sqrt(d.u[q] * d.u[q] + d.v[q] * d.v[q]) / 1e9, sqrt(d.re[q] * d.re[q] + d.im[q] * d.im[q])))
		for k: String in FAMILY: items.append({"kind": "points", "pts": sets[k], "col": FAMILY[k][0], "w": 1.6})
	if ev.fit.get("ok", false):
		var lo := PackedVector2Array()
		var hi := PackedVector2Array()
		for i in 181:
			var g := i * 0.05
			var top := 0.0
			var bot := INF
			for a in 12:
				var v := RingFit.visibility(ev.fit.p, g * 1e9 * sin(PI * a / 12.0), g * 1e9 * cos(PI * a / 12.0))
				var x := 0.6 * sqrt(v[0] * v[0] + v[1] * v[1])
				top = maxf(top, x)
				bot = minf(bot, x)
			hi.append(Vector2(g, maxf(top, 0.003)))
			lo.append(Vector2(g, maxf(bot, 0.003)))
		items.append({"kind": "line", "pts": hi, "col": Color(1, 1, 1, 0.55)})
		items.append({"kind": "line", "pts": lo, "col": Color(1, 1, 1, 0.3)})
		if ev.measured.has("null") and ev.blind == "": items.append({"kind": "vline", "at": ev.measured["null"].value, "col": Color(1, 1, 1, 0.4), "label": "null"})
	amp.show_items(items)

func _sync_corr() -> void:
	set_choice("ref", ev.ref)
	set_choice("other", ev.other)
	set_choice("night", ev.night)
	if _stamp == ev.stamp: return
	_stamp = ev.stamp
	if ev.busy() == "load": put("fringe", "Correlating the night of %d April." % ev.night)
	elif ev.raw.is_empty(): put("fringe", "There are no recordings to correlate yet." if not ev.arrived() else "Choose a night.")
	var items := []
	if ev.fringe.get("up", false):
		var im := Image.create_empty(VlbiSim.DELAYS, VlbiSim.RATES, false, Image.FORMAT_RGB8)
		var top := 8.0
		for v: float in ev.fringe.map: top = maxf(top, v)
		for j in VlbiSim.RATES:
			for i in VlbiSim.DELAYS: im.set_pixel(i, VlbiSim.RATES - 1 - j, VlbiMap.colour(pow(ev.fringe.map[j * VlbiSim.DELAYS + i] / top, 0.8)))
		items.append({"kind": "image", "tex": ImageTexture.create_from_image(im), "rect": Rect2(-12.25, -550.0, 24.0, 1066.7)})
		if ev.fringe.has("at"):
			var at := Vector2((ev.fringe.at.x - VlbiSim.DELAYS * 0.5) * 0.5, (ev.fringe.at.y - VlbiSim.RATES * 0.5) / VlbiSim.LOOK_SECS * 1000.0)
			items.append({"kind": "points", "pts": PackedVector2Array([at]), "col": EventPlot.GREEN if float(ev.fringe.snr) >= VlbiSim.DETECT else EventPlot.RED, "w": 9.0, "open": true})
		put("fringe", String(ev.fringe.text) if String(ev.fringe.text) != "" else "%s to %s, scan %d, 30 s of 2 GHz. Click the cell that stands out." % [EhtArray.STATIONS[ev.ref].name, EhtArray.STATIONS[ev.other].name, ev.look + 1])
	elif not ev.fringe.is_empty(): put("fringe", ev.fringe.text)
	fmap.show_items(items)
	var have := []
	for k: String in ev.known: have.append(EhtArray.STATIONS[k].name + ("" if is_inf(ev.known[k]) else " %.0fσ" % ev.known[k]))
	put("clocks", "Clocks fixed: %s. A fringe counts from 7σ." % ", ".join(have) if not have.is_empty() else "No clock is fixed yet.")
	_draw_amp()

func _sync_image() -> void:
	set_choice("map", ev.map_kind)
	set_choice("night", ev.night if ev.blind == "" else -1)
	set_choice("guess", ev.blind_said)
	for k: String in uses: (uses[k] as HudButton).set_active(ev.use[k] and ev.known.has(k))
	if _stamp == ev.stamp: return
	_stamp = ev.stamp
	var ready := ev.clean != null and not ev.maps.is_empty()
	for b: HudButton in tools: b.set_enabled(ready)
	measure_b.set_enabled(ready)
	fit_b.set_enabled(ready)
	var step := 0 if float(ev.stats.get("flux", 0.0)) <= 0.0 else (1 if ev.ring.is_empty() else (2 if ev.fit.is_empty() and ev.blind == "" else 3))
	_next([auto_b, measure_b, fit_b], step if ready and ev.busy() == "" else 3)
	put("gain", "%.2f" % ev.gain)
	put("win", "%.0f µas" % ev.window_r)
	if ready:
		var what: PackedFloat64Array = ev.maps[ev.map_kind]
		var big := ev.map_kind == "beam"
		var n := VlbiClean.N * (2 if big else 1)
		var top := 0.0
		for v in what: top = maxf(top, v)
		sky.show_map(what, n, VlbiClean.PIXEL, 0.0 if ev.map_kind == "image" else -0.35 * top, maxf(top, 1e-9))
		sky.windows = ev.windows if not big else []
		sky.ring = ev.ring if ev.map_kind == "image" else {}
		sky.beam = VlbiClean.BEAM if ev.map_kind == "image" else 0.0
		sky.label = "%s, %s" % [KIND_NAMES[ev.map_kind], "unnamed source" if ev.blind != "" else "%d April 2017" % ev.night]
		sky.sub = "" if ev.map_kind != "image" else "peak %.1f × 10⁹ K" % (VlbiMap.kelvin(VlbiClean.PIXEL * VlbiClean.PIXEL) * top / 1e9)
	else:
		sky.tex = null
		sky.windows = []
		sky.ring = {}
		sky.label = "Correlating" if ev.busy() == "load" else "Working" if ev.known.size() >= 3 else "No stations with clocks yet"
		sky.sub = ""
	sky.queue_redraw()
	var s := ev.stats
	put("flux", "%.2f Jy" % float(s.get("flux", 0.0)))
	put("rms", "%.1f mJy" % (float(s.rms) * 1000.0) if s.has("rms") else "—")
	put("chi", "%.1f" % s.chi2 if s.has("chi2") and float(s.flux) > 0.0 else "—")
	put("rounds", str(int(s.get("rounds", 0))))
	var r := ev.ring
	if r.get("ok", false): put("ring", "%.1f ± %.1f µas across, %.0f wide, brightest at %.0f°. The middle is %.0f%% as bright as the ring, at most: the beam spills light into it." % [r.d, r.sd, r.w, r.pa, float(r.fc) * 100.0])
	elif r.has("ok"): put("ring", "There is no ring in this image: no centre has its brightest light all at one distance.")
	else: put("ring", "Measured in the image as the 2019 papers did: the centre that makes the peaks most nearly a circle.")
	var f := ev.fit
	if f.get("ok", false): put("fit", "Closures alone give a thin ring of %.1f µas blurred by %.0f, brightest at %.0f°. Through the image's beam that peaks at %.1f µas." % [f.d, f.w, f.pa, f.d20])
	else: put("fit", "Correlated flux against baseline. A ring dips where its two sides cancel.")
	if ev.blind == "": put("blind", "A made-up source, one of four, seen by the same stations through the same noise. Image it, then say what it is.")
	elif ev.blind_said == "": put("blind", "An unnamed source is on the desk. Image it, then choose below.")
	else: put("blind", "It was: %s." % String(M87Run.TESTS[ev.blind]).to_lower())
	_draw_amp()
