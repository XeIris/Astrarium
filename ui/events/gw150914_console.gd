extends EventConsole

# The two control rooms' screens: Watch (every second's loudness), Look (traces and their time–frequency maps through the
# player's filter), Align, Match, Chance and Weigh. The run holds all state; this draws it.

const TABS := [["watch", "Watch", "How loud each second was at each site"], ["look", "Look", "The strain itself, through your filter"], ["align", "Align", "Slide one site's trace over the other's"],
	["match", "Match", "Compare the data with computed waveforms"], ["chance", "Chance", "How often noise does as well"], ["weigh", "Weigh", "Masses, distance and direction"]]
const DETS := ["H1", "L1"]

var g: GW150914Run
var p := {}          # plots by name
var s := {}          # sliders
var b := {}          # buttons
var _rev := -1
var _tab := ""
var _view := ""

func build() -> void:
	g = run as GW150914Run
	p.clear()
	s.clear()
	b.clear()
	_rev = -1
	_tab = g.tab
	var tabs := TABS.filter(func(t): return not wide or t[0] != "look")
	# On a narrow screen the docked panel cannot hold six names in a row.
	choice(self, "tab", tabs, func(k): _go(k), tabs.size() if wide or get_viewport_rect().size.x >= 1500.0 else 3)
	if wide:
		if _tab == "look": _tab = "watch"
		var cols := Hud.grid(self, [1.0, 1.0], 22.0, 0.0)
		var left := Hud.stack(cols)
		var right := Hud.stack(cols)
		_look(left)
		call("_" + _tab, right)
	else:
		if run.view == "source": _scene(self)
		call("_" + _tab, self)
	_view = run.view
	set_choice("tab", _tab)

## Whether a page's first heading follows the tabs directly.
func _top() -> bool:
	return not wide and run.view != "source"

func _go(k: String) -> void:
	g.set_tab(k)
	open(run, wide)

func _colour(d: String) -> Color:
	return GwDetector.DET[d].col

# THE SOURCE, in front of it

func _scene(to: Node) -> void:
	head(to, "The source")
	facts(to, [["ssep", "Distance apart", "Between the centres, from Kepler's rule at the wave's frequency"], ["sfreq", "Wave as received", "Twice the orbit's rate, stretched by the redshift"]])
	b.sheet = button(to, "Toggle", "Show the strain as a sheet", func(): run.act("sheet", "0" if g.sheet else "1"), "Draw the wave in the orbit's plane: an illustration, far too tall")

# WATCH

func _watch(to: Node) -> void:
	head(to, "Every second, both sites", _top())
	note(to, "Each dot is one second: how far its loudest tenth of a second stands above the noise, through the filter you set. Over hours, a dot is the loudest of a few seconds. Click one to look at it.")
	p.loud = EventPlot.new(0.0, 250.0).set_mode("pick")
	p.loud.name = "Loudness"
	p.loud.y_label = "loudness (SNR)"
	p.loud.x_text = func(v): return run.clock.stamp(v, 0).substr(11, 5)
	p.loud.picked.connect(func(x, _y): _pick_second(x))
	to.add_child(HudStack.m(p.loud, 0.0, 4.0))
	_legend(to)
	choice(to, "mspan", [[600.0, "10 min", "The last ten minutes"], [3600.0, "1 hour", "The last hour"], [14400.0, "4 hours", "The last four hours"]], func(v):
		g.monitor_span = v
		g._tail_t = -INF)
	head(to, "Keeping watch")
	facts(to, [["h1", "Hanford"], ["l1", "Livingston"], ["both", "Both recording for", "Coincident data are what the false-alarm rate is judged on"], ["blip", "Last lock"]])
	var r := Hud.grid(to, [1.0, 1.0], 6.0, 6.0, 0.0, 6.0)
	b.relock = button(r, "Toggle", "Bring it back", func(): _relock(), "Bring a detector that has lost lock back to resonance")
	b.truck = button(r, "Toggle", "Run the last test", func(): g.truck(), "Call the team back to brake a truck beside Livingston's hall: 25 minutes out of observing")
	note(to, "", "watchnote")

func _legend(to: Node) -> void:
	var h := Hud.hbox(to, 14.0, 0.0, 8.0)
	for d: String in DETS: Hud.label(h, "● " + String(GwDetector.DET[d].name), {"fs": 9.5, "c": _colour(d)})

func _relock() -> void:
	for d: String in DETS:
		if g.watch[d].state == "down": g.relock(d)

func _pick_second(x: float) -> void:
	# The nearest dots' own second, a little inside it.
	var sec := floorf(x)
	var best_v := -1.0
	for d: String in DETS:
		for q: Array in g.loud(d):
			if absf(q[0] + 0.5 - x) < g.monitor_span / 90.0 and q[1] > best_v:
				best_v = q[1]
				sec = q[0]
	g.look_at(sec + 0.5, 4.0)
	if not wide: _go("look")

# LOOK

func _look(to: Node) -> void:
	head(to, "Strain", _top())
	var tall := 104.0 if not wide else 112.0
	for d: String in DETS:
		var t := EventPlot.new(0.0, tall).set_mode("pick")
		t.title = GwDetector.DET[d].name
		t.pad = [6.0, 8.0, 16.0, 46.0]
		t.picked.connect(func(x, _y): _centre(x))
		p["trace" + d] = t
		to.add_child(HudStack.m(t, 0.0, 3.0))
		var q := EventPlot.new(0.0, tall - 6.0).set_mode("pick").range_y(GwPicture.F0, GwPicture.F1, true)
		q.pad = [2.0, 8.0, 18.0, 46.0]
		q.y_text = func(v): return "%d" % v
		q.y_label = "Hz"
		q.picked.connect(func(x, _y): _centre(x))
		p["map" + d] = q
		to.add_child(HudStack.m(q, 0.0, 6.0))
	choice(to, "span", [[32.0, "32 s"], [4.0, "4 s"], [1.0, "1 s"], [0.4, "0.4 s"], [-1.0, "Live", "Follow the clock"]], func(v):
		if v < 0.0: g.look_at(NAN, g.span if g.span > 1.0 else 4.0)
		else: g.look_at(run.clock.t - v * 0.5 if g.live else g.at, v), 5)
	head(to, "Filter")
	s.lo = slider(to, "Low cut", "Leave out everything below this frequency", 0.0, 200.0, 1.0, g.filt.lo, func(v): _filter({"lo": v if v >= 5.0 else 0.0}), "lo")
	s.hi = slider(to, "High cut", "Leave out everything above this frequency", 60.0, 1000.0, 5.0, g.filt.hi if g.filt.hi > 0.0 else 1000.0, func(v): _filter({"hi": v if v < 1000.0 else 0.0}), "hi")
	var r := Hud.grid(to, [1.0, 1.0, 1.0], 6.0, 6.0, 0.0, 8.0)
	b.white = button(r, "Toggle", "Whiten", func(): _filter({"white": not g.filt.white}), "Divide every frequency by how noisy it is, so that all count alike")
	b.notch = button(r, "Toggle", "Notch lines", func(): _filter({"notch": not g.filt.notch}), "Cut out the power lines, calibration lines and the suspension fibres' notes")
	b.fit = button(r, "Toggle", "Show template", func():
		g.show_fit = not g.show_fit
		g._look(), "Draw your best template over the data, through the same filter")
	choice(to, "noise", [[4.0, "4 s", "Too short to know the noise from what is in it"], [16.0, "16 s"], [64.0, "64 s"], [256.0, "256 s"]], func(v):
		g.noise_s = v
		g._look())
	note(to, "", "looknote")
	note(to, "The strain is made for this run: noise with the detectors' published spectrum, and the wave computed for the published source. Agreement tests the analysis.")

func _centre(x: float) -> void:
	g.centre(x)

func _filter(c: Dictionary) -> void:
	g._set_filter(c)
	sync()

# ALIGN

func _align(to: Node) -> void:
	head(to, "Hanford over Livingston", _top())
	note(to, "The same wave crosses both sites within 10 ms, the time light takes between them. Livingston's arms are turned about 90° from Hanford's, so one trace may come out upside down.")
	p.over = EventPlot.new(0.0, 190.0)
	p.over.y_label = "strain in noise units"
	p.over.x_label = "seconds from the middle of the window"
	to.add_child(HudStack.m(p.over, 0.0, 8.0))
	s.shift = slider(to, "Move Hanford", "Milliseconds Hanford's trace is moved earlier", -15.0, 15.0, 0.1, g.shift * 1e3, func(v):
		g.set_shift(v * 1e-3)
		_draw_align(), "shift")
	var r := Hud.grid(to, [1.0, 1.0, 1.0], 6.0, 6.0, 0.0, 8.0)
	b.turn = button(r, "Toggle", "Turn over", func():
		g.turned = not g.turned
		g.tried_shifts.clear()
		g.set_shift(g.shift)
		_draw_align(), "Flip Hanford's trace upside down")
	b.near = button(r, "Toggle", "Nearest best", func():
		g.settle_shift()
		s.shift.set_v(g.shift * 1e3)
		_draw_align(), "Climb to the best match next to where you are")
	b.keep = button(r, "Toggle", "Keep this delay", func(): g.keep_shift(), "Take this shift as your measurement")
	p.corr = EventPlot.new(0.0, 130.0).range_x(-15.0, 15.0).range_y(-1.0, 1.0)
	p.corr.x_label = "shift (ms)"
	p.corr.y_label = "correlation"
	to.add_child(HudStack.m(p.corr, 0.0, 8.0))
	note(to, "", "alignnote")

func _trace(w: Dictionary, shift: float, sign: float, mid: float, scale: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var x: PackedFloat64Array = w.x
	for i in x.size():
		var t: float = w.x0 + i * w.dt
		if t > run.clock.t: break
		out.append(Vector2(t - shift - mid, x[i] * sign * scale))
	return out

func _draw_align() -> void:
	if not p.has("over"): return
	if g.traces.size() < 2: return
	var h: Dictionary = g.traces.H1
	var l: Dictionary = g.traces.L1
	var mid: float = g.at if not g.live else l.t0 + l.span * 0.5
	var w: float = minf(l.span * 0.5, 0.2)
	var a := _trace(h, g.shift, -1.0 if g.turned else 1.0, mid, 1.0 / h.rms)
	var c := _trace(l, 0.0, 1.0, mid, 1.0 / l.rms)
	var top := 4.0
	for q in a: if absf(q.x) < w: top = maxf(top, absf(q.y))
	p.over.range_x(-w, w).range_y(-top * 1.1, top * 1.1).show_items([{"kind": "line", "pts": c, "col": _colour("L1"), "w": 1.4}, {"kind": "line", "pts": a, "col": _colour("H1"), "w": 1.4}])
	var pts := PackedVector2Array()
	var keys := g.tried_shifts.keys()
	keys.sort()
	for k: int in keys: pts.append(Vector2(k * 0.1, g.tried_shifts[k]))
	p.corr.show_items([{"kind": "vspan", "from": -10.0, "to": 10.0, "col": Color(1, 1, 1, 0.035)}, {"kind": "hline", "at": 0.0, "col": Color(1, 1, 1, 0.2)},
		{"kind": "points", "pts": pts, "col": EventPlot.GREEN, "w": 1.8}, {"kind": "vline", "at": g.shift * 1e3, "col": EventPlot.AMBER}])
	put("shift", "%+.1f ms" % (g.shift * 1e3))
	put("alignnote", "Zoom to 0.4 s or 1 s on something seen at both sites, then slide." if not g.can_align() else
		"Correlation %.2f here. Inside the paler band a wave could have crossed both sites; outside it, nothing that moves at light's speed." % g.correlation(g.shift))

# MATCH

func _match(to: Node) -> void:
	head(to, "Matched filter", _top())
	note(to, "A computed waveform is slid along the data, each frequency weighted by how quiet it is. Noise alone gives an SNR near 1 and rarely over 4.")
	p.snr = EventPlot.new(0.0, 150.0)
	p.snr.y_label = "SNR"
	p.snr.x_label = "seconds from the middle of the window"
	to.add_child(HudStack.m(p.snr, 0.0, 8.0))
	s.mc = slider(to, "Chirp mass", "The mass combination that sets how fast the tone climbs, as received here, in solar masses", log(3.0), log(80.0), 0.001, log(g.template.mc), func(v): g.set_template({"mc": exp(v)}), "mc")
	s.q = slider(to, "Mass ratio", "Lighter over heavier", 0.15, 1.0, 0.01, g.template.q, func(v): g.set_template({"q": v}), "q")
	s.chi = slider(to, "Spin", "The same spin for both, along the orbit's axis", -0.8, 0.8, 0.01, g.template.chi, func(v): g.set_template({"chi": v}), "chi")
	facts(to, [["mh", "Hanford SNR"], ["ml", "Livingston SNR"], ["mn", "Together"], ["mx", "χ² per freedom", "About 1 when the data look like the template; a glitch gives more"], ["mf", "Noise level", "The SNR plain noise gives here: 1.2 when the noise was measured well"]])
	b.scan = button(to, "Toggle", "Scan round this template", func(): g.scan_around(), "Try some 1,000 templates near this one and weigh them")
	p.map = EventPlot.new(0.0, 170.0).set_mode("pick").range_x(3.0, 80.0, true).range_y(0.1, 1.05)
	p.map.x_label = "chirp mass as received (solar masses)"
	p.map.y_label = "mass ratio"
	p.map.picked.connect(func(x, y): 
		g.set_template({"mc": x, "q": clampf(y, 0.15, 1.0)})
		_set_sliders())
	to.add_child(HudStack.m(p.map, 8.0, 6.0))
	note(to, "", "matchnote")

func _set_sliders() -> void:
	if s.has("mc"):
		s.mc.set_v(log(g.template.mc))
		s.q.set_v(g.template.q)
		s.chi.set_v(g.template.chi)

func _draw_match() -> void:
	if not p.has("snr"): return
	_set_sliders()
	var items := [{"kind": "hline", "at": 4.0, "col": Color(1, 1, 1, 0.25), "label": "noise rarely passes this"}]
	var top := 8.0
	if not g.match_.is_empty():
		for i in 2:
			items.append({"kind": "line", "pts": g.match_.series[i], "col": _colour(DETS[i]), "w": 1.2})
			top = maxf(top, g.match_.k[i].snr * 1.15)
	p.snr.range_x(-0.3, 0.3).range_y(0.0, top).show_items(items)
	var pts := g.tried
	var best_n := 0.0
	for t: Dictionary in pts: best_n = maxf(best_n, t.net)
	# By how much likelier the best one is, SNR² apart; far below it all look the same.
	var bins := [[], [], [], [], []]
	for t: Dictionary in pts:
		var gap: float = 0.5 * (best_n * best_n - t.net * t.net)
		(bins[4 if gap < 1.0 else 3 if gap < 4.0 else 2 if gap < 12.0 else 1 if gap < 60.0 else 0] as Array).append(Vector2(t.mc, t.q))
	var list := []
	for i in 5:
		if not bins[i].is_empty(): list.append({"kind": "points", "pts": PackedVector2Array(bins[i]), "col": Color(GwPicture.MAP[[1, 2, 4, 6, 8][i] if GwPicture.MAP.size() > 8 else mini(1 + i * 3 / 2, GwPicture.MAP.size() - 1)], 0.95), "w": 1.6 + 0.25 * i})
	list.append({"kind": "points", "pts": PackedVector2Array([Vector2(g.template.mc, g.template.q)]), "col": Color.WHITE, "w": 5.0, "open": true})
	p.map.show_items(list)

# CHANCE

func _chance(to: Node) -> void:
	head(to, "How often noise does as well", _top())
	note(to, "Slide one site's data against the other's by more than light needs to cross between them, and every pair that still lines up is chance. Each slide is a fresh stretch of noise as long as the data.")
	choice(to, "over", [["10m", "10 min"], ["1h", "1 hour"], ["4h", "4 hours"], ["all", "All of it", "Everything both sites recorded together. Many hours take a while."]], func(v):
		g.chance_over = v
		sync())
	var r := Hud.grid(to, [1.0, 1.0], 6.0, 6.0, 0.0, 8.0)
	b.judge = button(r, "Toggle", "Slide the data", func(): g.start_chance(), "Search the stretch with your best template and slide the two sites' triggers past each other")
	b.chi = button(r, "Toggle", "Mark down glitches", func():
		g.use_chi = not g.use_chi
		g._slide(), "Lower the SNR of triggers whose power is not where the template has it")
	p.hist = EventPlot.new(0.0, 230.0).range_x(5.5, 30.0).range_y(0.5, 1e5, true)
	p.hist.x_label = "combined SNR"
	p.hist.y_label = "false pairs"
	to.add_child(HudStack.m(p.hist, 0.0, 8.0))
	facts(to, [["ct", "Coincident data"], ["cb", "Noise it stands for"], ["cn", "Pairs as loud"], ["cw", "With its own triggers", "The signal at one site against noise at the other also makes false pairs. The papers quote both ways."]])
	note(to, "", "chancenote")

func _draw_chance() -> void:
	if not p.has("hist"): return
	var c := g.chance
	if not c.has("pairs"): return
	var pts := PackedVector2Array()
	var pairs: PackedFloat64Array = c.pairs
	var top := 10.0
	var hi := maxf(c.event * 1.15, 12.0)
	var x := 5.5
	while x < hi:
		var n := pairs.bsearch(x + 0.25) - pairs.bsearch(x)
		if n > 0: pts.append(Vector2(x + 0.125, n))
		top = maxf(top, n)
		x += 0.25
	p.hist.range_x(5.5, hi).range_y(0.5, top * 3.0, true).show_items([{"kind": "bars", "pts": pts, "half": 0.125, "col": Color(EventPlot.BLUE, 0.7)}, {"kind": "vline", "at": c.event, "col": EventPlot.AMBER, "w": 2.0, "label": "your signal"}])

# WEIGH

func _weigh(to: Node) -> void:
	head(to, "Where it came from", _top())
	p.sky = GwSkyMap.new(210.0)
	to.add_child(HudStack.m(p.sky, 0.0, 6.0))
	note(to, "", "skynote")
	b.weigh = button(to, "Toggle", "Locate and weigh it", func(): g.weigh(), "Find every direction, tilt and distance that fits the two sites' times, loudness and phases")
	head(to, "How far")
	p.dist = EventPlot.new(0.0, 170.0).range_x(0.0, 1000.0).range_y(0.0, 180.0)
	p.dist.x_label = "distance (megaparsecs)"
	p.dist.y_label = "tilt of the orbit (°)"
	to.add_child(HudStack.m(p.dist, 0.0, 6.0))
	facts(to, [["wd", "Distance"], ["wz", "Redshift"], ["w1", "Heavier hole"], ["w2", "Lighter hole"], ["wf", "Hole left behind"], ["we", "Radiated"], ["ws", "Separation at the peak", "Kepler's rule at the frequency of the loudest cycle, as the discovery paper reads it"], ["wv", "Speed then"]])
	note(to, "", "weighnote")

func _draw_weigh() -> void:
	if not p.has("sky"): return
	var rings := []
	if run.measured.has("delay"):
		var m: Dictionary = run.measured.delay
		var r := GwDetector.ring("H1", "L1", m.value * 1e-3, g.data.jd(g.at))
		if not r.is_empty():
			var w: float = m.sigma * 1e-3 / (GwDetector.baseline("H1", "L1") * maxf(sin(r.half), 0.1))
			rings.append({"axis": r.axis, "half": r.half, "width": w, "col": EventPlot.GREEN})
	p.sky.rings = rings
	p.sky.image = g.sky.get("tex")
	p.sky.marks = [{"dir": EarthFrame.radec_vec(deg_to_rad(80.9), deg_to_rad(-69.8)), "text": "Large Magellanic Cloud", "col": Color(1, 1, 1, 0.6)}]
	p.sky.queue_redraw()
	put("skynote", ("The green circle is every direction your delay allows. " if not rings.is_empty() else "Keep a delay on Align for the circle it allows on the sky. ") +
		("Loudness and phase pick out the amber part: 90%% of the chance lies in %.0f square degrees." % g.sky.a90 if g.sky.has("tex") else "Loudness and phase will narrow it to an arc."))
	if g.sky.has("scatter"): p.dist.show_items([{"kind": "points", "pts": g.sky.scatter, "col": Color(EventPlot.AMBER, 0.35), "w": 1.4}])
	if not g.derived.is_empty():
		var d := g.derived
		put("wd", "%.0f +%.0f −%.0f Mpc" % [d.d, d.hi - d.d, d.d - d.lo])
		put("wz", "%.3f ± %.3f" % [d.z, d.sz])
		for r: Array in [["w1", "m1"], ["w2", "m2"], ["wf", "final"]]: put(r[0], "%.1f ± %.1f M☉" % [d[r[1]][0], d[r[1]][1]])
		put("we", "%.1f ± %.1f M☉c²" % [d.energy[0], d.energy[1]])
		var f: float = 0.36 / (TAU * g.best.wave.ms) if g.best.has("wave") else 0.0
		if f > 0.0:
			put("ws", "%.0f km at %.0f Hz" % [GwWaveform.separation(d.total[0], f * (1.0 + d.z)), f])
			put("wv", "%.2f c" % GwWaveform.speed(g.best.wave.mtot, f))
		put("weighnote", "A tilted orbit is fainter, so a near one that is tilted and a far one seen face-on look alike. Two detectors with nearly parallel arms cannot tell them apart: the distance is a range.")

# EVERY FRAME

func tick(_dt: float) -> void:
	if g.tab != _tab and not (wide and g.tab == "look" and _tab == "watch") or not wide and (run.view == "source") != (_view == "source"): open(run, wide)
	if g.trace_rev != _rev:
		_rev = g.trace_rev
		_draw_traces()
		_draw_align()
		_draw_match()
		_draw_chance()
		_draw_weigh()
		_draw_loud()
	elif g.live or run.clock.t < g.at + g.span * 0.5: _draw_traces()

func _draw_loud() -> void:
	if not p.has("loud"): return
	var t := run.clock.t
	var items := []
	var top := 12.0
	for d: String in DETS:
		var pts := PackedVector2Array()
		for q: Array in g.loud(d):
			pts.append(Vector2(q[0] + 0.5, q[1]))
			top = maxf(top, q[1])
		items.append({"kind": "points", "pts": pts, "col": Color(_colour(d), 0.85), "w": 1.7 if g.monitor_span < 1000.0 else 1.2})
	for span_: Array in _gaps(t - g.monitor_span, t): items.push_front({"kind": "vspan", "from": span_[0], "to": span_[1], "col": Color(HudTheme.WARN, 0.10)})
	if not g.live: items.append({"kind": "vline", "at": g.at, "col": Color(EventPlot.AMBER, 0.6)})
	p.loud.range_x(t - g.monitor_span, t).range_y(0.0, minf(top * 1.1, 60.0)).show_items(items)

func _gaps(a: float, c: float) -> Array:
	var out := []
	var at := a
	for s_: Array in g.coincident():
		if s_[1] <= a: continue
		if s_[0] > at: out.append([at, minf(s_[0], c)])
		at = maxf(at, s_[1])
	if at < c - 1.0: out.append([at, c])
	return out

func _unit() -> Array:
	if g.filt.white: return [0.0, "noise units"]
	return [1e19, "strain ×10⁻¹⁹"] if g.filt.lo < 10.0 else [1e21, "strain ×10⁻²¹"]

func _draw_traces() -> void:
	if not p.has("traceH1"): return
	var now := run.clock.t
	for d: String in DETS:
		if not g.traces.has(d): continue
		var w: Dictionary = g.traces[d]
		var unit := _unit()
		var k: float = unit[0] if unit[0] > 0.0 else 1.0 / w.rms
		var mid: float = w.t0 + w.span * 0.5
		var x: PackedFloat64Array = w.x
		var pts := PackedVector2Array()
		var under := PackedVector2Array()
		var top := 0.0
		var n := x.size()
		# A short window as a line; a long one as the reach of each bin, so that no spike is skipped.
		var long: bool = w.span > 1.5
		var every := maxi(n / (360 if long else 1200), 1)
		for i in range(0, n - every + 1, every):
			var t: float = w.x0 + i * w.dt
			if t > now: break
			var lo := x[i]
			var hi := x[i]
			if long:
				for j in range(i + 1, i + every):
					lo = minf(lo, x[j])
					hi = maxf(hi, x[j])
				under.append(Vector2(t - mid, lo * k))
			pts.append(Vector2(t - mid, hi * k))
			top = maxf(top, maxf(absf(lo), absf(hi)) * k)
		top = maxf(top * 1.12, w.rms * k * 3.5)
		var items := []
		# Zero lies inside nearly every bin, so its reach is a bar up and a bar down.
		if long: items = [{"kind": "bars", "pts": pts, "half": 0.5 * every * w.dt, "col": _colour(d)}, {"kind": "bars", "pts": under, "half": 0.5 * every * w.dt, "col": _colour(d)}]
		else: items = [{"kind": "line", "pts": pts, "col": _colour(d), "w": 1.2}]
		if w.has("fit") and g.show_fit:
			var f := PackedVector2Array()
			for i in range(0, n, maxi(n / 1400, 1)): f.append(Vector2(w.x0 + i * w.dt - mid, w.fit[i] * k))
			items.append({"kind": "line", "pts": f, "col": Color(1, 1, 1, 0.8), "w": 1.1})
		var tr: EventPlot = p["trace" + d]
		tr.range_x(-w.span * 0.5, w.span * 0.5).range_y(-top, top)
		tr.y_label = unit[1]
		tr.show_items(items)
		var q: EventPlot = p["map" + d]
		q.range_x(-w.span * 0.5, w.span * 0.5)
		var list := [{"kind": "image", "tex": w.tex, "rect": Rect2(-w.span * 0.5, GwPicture.F0, w.span, GwPicture.F1 - GwPicture.F0)}]
		if now < mid + w.span * 0.5: list.append({"kind": "vspan", "from": now - mid, "to": w.span * 0.5, "col": Color(0.03, 0.04, 0.06)})
		q.show_items(list)

## The one button the player most likely wants next is the white one.
func _next(name: String, on: bool) -> void:
	var k := "Primary" if on else "Toggle"
	if b.has(name) and b[name].kind != k: b[name].set_kind(k)

func sync() -> void:
	if g == null: return
	set_choice("tab", _tab)
	set_choice("span", -1.0 if g.live else g.span)
	set_choice("noise", g.noise_s)
	set_choice("mspan", g.monitor_span)
	set_choice("over", g.chance_over)
	if b.has("sheet") and g.scene != null:
		b.sheet.set_active(g.sheet)
		var st := g.scene.state(run.clock.t)
		put("ssep", "%.0f km" % st[0] if st[0] > 0.0 else "one hole")
		put("sfreq", "%.0f Hz" % st[3] if st[3] < 1000.0 and run.clock.t < 0.05 else "silent")
	if b.has("white"):
		b.white.set_active(g.filt.white)
		b.notch.set_active(g.filt.notch)
		b.fit.set_active(g.show_fit and not g.best.is_empty())
		put("lo", "off" if g.filt.lo <= 0.0 else "%d Hz" % g.filt.lo)
		put("hi", "off" if g.filt.hi <= 0.0 else "%d Hz" % g.filt.hi)
		s.lo.set_v(g.filt.lo)
		s.hi.set_v(g.filt.hi if g.filt.hi > 0.0 else 1000.0)
		var where := "%s UTC" % run.clock.stamp(g.at, 2).substr(11) if not g.live else "the clock"
		put("looknote", "Window on %s. The noise is measured on %d s round it%s. Click a trace to centre on that moment." % [where, int(g.noise_s),
			"; so short a stretch is mostly what you are looking at, and dividing by it flattens that too" if g.noise_s < 10.0 else ""])
	if b.has("relock"):
		for d: String in DETS:
			var w: GwWatch = g.watch[d]
			put(d.to_lower(), {"observing": "observing", "test": "being tested", "down": "lock lost", "locking": "coming back"}[w.state], HudTheme.ACCENT if w.state == "observing" else HudTheme.WARN)
		put("both", GW150914Run.duration(GwWatch.length(g.coincident())))
		put("blip", GW150914Run.duration(run.clock.t - minf(g.watch.H1.since, g.watch.L1.since)))
		b.relock.set_enabled(g.watch.H1.state == "down" or g.watch.L1.state == "down")
		b.truck.set_enabled(g.sent_home and g.watch.L1.state == "observing")
		put("watchnote", "Working…" if g.jobs.busy("monitor") else "Nothing is filtered yet: slow drift hides everything else. Set a low cut and whiten %s." % ("under Filter" if wide else "on Look") if g.filt.lo <= 0.0 else
			"A wave from the sky is loud at both sites in the same second. A glitch is loud at one.")
	if b.has("turn"):
		b.turn.set_active(g.turned)
		b.keep.set_enabled(g.can_align())
		b.near.set_enabled(g.can_align())
		s.shift.set_v(g.shift * 1e3)
		put("shift", "%+.1f ms" % (g.shift * 1e3))
	if b.has("scan"):
		put("mc", "%.1f M☉" % g.template.mc)
		put("q", "%.2f" % g.template.q)
		put("chi", "%+.2f" % g.template.chi)
		var k: Array = g.match_.get("k", [])
		if not k.is_empty():
			put("mh", "%.1f" % k[0].snr)
			put("ml", "%.1f" % k[1].snr)
			put("mn", "%.1f" % g.match_.net)
			put("mf", "%.1f" % (g.match_.floor * 1.18), HudTheme.ACCENT if g.match_.floor < 2.0 else HudTheme.WARN)
			put("mx", "%.1f, %.1f" % [k[0].chi, k[1].chi])
		var busy := g.jobs.busy("scan") or g.jobs.busy("prep")
		b.scan.set_label("Scanning… %d%%" % int(100.0 * g.jobs.progress("scan")) if busy else "Scan round this template")
		b.scan.set_enabled(g.can_match() and not busy)
		put("matchnote", "Choose a recorded stretch first: the filter needs half a second of data after it." if not g.can_match() else
			"Chirp mass %.2f ± %.2f, total %.1f ± %.1f solar masses as received, from the templates that fit as well as the noise allows." % [g.scan.mc[0], g.scan.mc[1], g.scan.total[0], g.scan.total[1]] if g.scan.has("mc") and not g.best.is_empty() else
			"The answer runs past the masses tried. Scan again from here." if g.scan.get("edge", false) and g.best.is_empty() else
			"Brighter dots fitted better. Click the map to jump to a template.")
	if b.has("judge"):
		b.chi.set_active(g.use_chi)
		var busy := g.jobs.busy("chance")
		b.judge.set_label("Searching… %d%%" % int(100.0 * g.jobs.progress("chance")) if busy else "Slide the data")
		b.judge.set_enabled(not busy and not g.best.is_empty())
		var c := g.chance
		if c.has("pairs"):
			put("ct", GW150914Run.duration(c.total))
			put("cb", GW150914Run.duration(c.seconds))
			put("cn", str(c.n), HudTheme.ACCENT if c.n == 0 else HudTheme.WARN)
			put("cw", str(c.n_with))
			put("chancenote", ("Noise alone does this less than once in %s. " % GW150914Run.duration(c.seconds) if c.n == 0 else "Noise alone does this about once in %s. " % GW150914Run.duration(c.seconds / c.n)) +
				"The noise grows with the square of the data: the published 203,000 years came from 16 days, searched with 250,000 templates. This counts one template and says nothing about rarer glitches than your data hold.")
		else: put("chancenote", "Find the best template on Match first." if g.best.is_empty() else "%s of data from both sites so far." % GW150914Run.duration(GwWatch.length(g.coincident())))
	if b.has("weigh"):
		b.weigh.set_label("Working…" if g.jobs.busy("sky") else "Locate and weigh it")
		b.weigh.set_enabled(not g.best.is_empty() and not g.jobs.busy("sky"))
		if g.best.is_empty(): put("weighnote", "Scan templates on Match first: the direction and distance come from the SNR, phase and time at each site.")
	_next("relock", g.watch.H1.state == "down" or g.watch.L1.state == "down")
	_next("keep", g.can_align() and not run.measured.has("delay") and g.correlation(g.shift) > 0.35)
	_next("near", g.can_align() and not run.measured.has("delay") and g.correlation(g.shift) <= 0.35)
	_next("scan", g.can_match() and g.best.is_empty())
	_next("judge", not g.best.is_empty() and not g.chance.has("pairs"))
	_next("weigh", not g.best.is_empty() and g.derived.is_empty())
