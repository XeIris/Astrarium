class_name Gw170817Console
extends EventConsole

# The consoles of the GW170817 campaign: Fermi's burst monitor, an interferometer's data, and the
# Swope telescope. The pages of each are built and synced by name.

const PAGES := {
	"fermi": [["watch", "Watch", "The count rates as they come in"], ["burst", "Burst", "Choose the detectors and measure a burst"], ["direction", "Direction", "Where on the sky the rates put it"]],
	"gw": [["strain", "Data", "The spectrogram, and cutting out a glitch"], ["chirp", "Chirp", "Search for the two stars' masses"], ["sky", "Sky", "Where the wave came from"]],
	"lascampanas": [["plan", "Plan", "Choose what to photograph"], ["frames", "Pictures", "Look for a star that was not there"], ["light", "Light", "Follow the new star from night to night"], ["debris", "Debris", "Temperature, speed, mass, and the Hubble constant"]],
}
const BAND_COL := {"u": Color(0.72, 0.55, 1.0), "B": Color(0.45, 0.62, 1.0), "g": Color(0.42, 0.9, 0.86), "V": Color(0.55, 0.92, 0.5), "r": Color(1.0, 0.7, 0.35), "i": Color(1.0, 0.45, 0.35),
	"z": Color(0.95, 0.38, 0.5), "Y": Color(0.85, 0.38, 0.62), "J": Color(0.78, 0.42, 0.72), "H": Color(0.7, 0.45, 0.8), "K": Color(0.62, 0.48, 0.85)}

static var _click := "cut"
static var _curve := true
static var _map := "three"

var r: Gw170817Run:
	get: return run as Gw170817Run
var _page := ""
var _plots := {}
var _w := {}          # the page's own widgets
var _shown := {}
var _slow := 0.0
var _src := false
var _at := ""

func build() -> void:
	_plots.clear()
	_w.clear()
	_shown.clear()
	_src = r.view == "source"
	if _src:
		_page = "source"
		_build_source()
		return
	_at = _key()
	_page = r.page[_at]
	HudStack.m(choice(self, "page", PAGES[_at], func(p):
		if p != _page:
			r.page[_at] = p
			r.remount()), 0.0, 10.0)
	set_choice("page", _page)
	call("_build_" + _page)

func _key() -> String:
	return "gw" if Gw170817Run.SITE_DET.has(r.station) else r.station

func _columns(left := 1.25) -> Array:
	if not wide: return [self, self]
	var g := Hud.grid(self, [left, 1.0], 26.0, 0.0)
	return [Hud.stack(g), Hud.stack(g)]

func _plot(parent: Node, key: String, title: String, h: float, xl: String, yl: String) -> EventPlot:
	var p := EventPlot.new(0.0, h)
	p.title = title
	p.name = key
	p.x_label = xl
	p.y_label = yl
	parent.add_child(HudStack.m(p, 0.0, 10.0))
	_plots[key] = p
	return p

func _go(page: String) -> void:
	r.page[_key()] = page
	r.remount()

func sync() -> void:
	if r == null: return
	if (r.view == "source") != _src or not _src and r.page.get(_key(), "") != _page:
		r.remount()
		return
	call("_sync_" + _page)

func tick(dt: float) -> void:
	_slow += dt
	if _page == "watch" and _slow > 0.12:
		_slow = 0.0
		_live()

## True once per new value of `v` under `key`: redraw then and not ten times a second.
func _new(key: String, v: Variant) -> bool:
	var s := str(v)
	if _shown.get(key, "") == s: return false
	_shown[key] = s
	return true

# FERMI

func _build_watch() -> void:
	var c := _columns()
	head(c[0], "All twelve detectors", true)
	var s := KnCharts.Strips.new()
	c[0].add_child(HudStack.m(s, 0.0, 8.0))
	s.toggled.connect(func(d): r.toggle_det(d))
	_w.strips = s
	var p := _plot(c[0], "sum", "The ones switched on, together", 300.0 if wide else 170.0, "seconds ago", "counts a second").set_mode("pick")
	p.range_x(-30.0, 0.0)
	p.picked.connect(func(x, _y):
		r.looked = r.clock.t + x
		_go("burst"))
	p.tooltip_text = "Click on a bump to measure it"
	head(c[1], "Energy", not wide or false)
	choice(c[1], "band", [["10-50", "10–50 keV", "Soft X-rays"], ["50-300", "50–300 keV", "Where most bursts stand out"], ["300-1000", "300–1000 keV", "Hard gamma rays"]], func(b): r.act("band", b))
	choice(c[1], "bin", [["2", "64 ms", ""], ["8", "¼ s", ""], ["32", "1 s", ""]], func(b): r.act("bin", b))
	head(c[1], "Automatic trigger")
	choice(c[1], "arm", [["0.000", "All", "Sums over 64, 256, 512 and 1,024 ms side by side, as the flight software does"], ["0.064", "64 ms", "Watch for very short bursts"], ["0.256", "256 ms", "As the real trigger that day"], ["1.024", "1 s", "Watch for longer ones"]], func(w): r.act("arm", "width=" + w))
	slider(c[1], "Threshold", "Two detectors must rise this far above their own background. Lower catches more, and more noise.", 3.5, 8.0, 0.1, r.arm.sigma, func(v): r.arm.sigma = v, "sigma")
	facts(c[1], [["f_rate", "Rate now", "All the detectors switched on"], ["f_trig", "Trigger", "What the spacecraft caught by itself"]], 1)
	note(c[1], "The detectors stand round the spacecraft and look different ways. Each only counts well what is in front of it. The pointing directions and the background's level are published; the noise is drawn fresh each run.")
	button(c[1], "Primary", "Measure a burst", func(): _go("burst"), "Choose detectors and a stretch of time")

func _live() -> void:
	if not _w.has("strips"): return
	var t := minf(r.clock.t, r.gbm.until)
	var step: int = r.bin
	var tick_ := floorf(t / (Gbm.BIN * step))
	if not _new("live", [tick_, r.dets, r.band, step, r.trigger.size()]): return
	var from := t - 30.0
	var s: KnCharts.Strips = _w.strips
	var sum := PackedFloat32Array()
	var c := {}
	var on := 0
	for d: String in Gbm.NAI:
		c = r.gbm.counts([d], r.band, from, t, step)
		s.traces[d] = c.n
		if r.dets[d]:
			on += 1
			if sum.is_empty(): sum.resize(c.n.size())
			for i in c.n.size(): sum[i] += c.n[i]
	s.chosen = r.dets.duplicate()
	s.hot = {}
	if not r.trigger.is_empty() and t < r.trigger.t + 30.0:
		for h: Array in r.trigger.det: s.hot[h[0]] = h[1]
	s.queue_redraw()
	var p: EventPlot = _plots.sum
	if sum.is_empty():
		p.show_items([{"kind": "text", "at": Vector2(-15.0, 0.5 * (p.y0 + p.y1)), "text": "no detector is switched on", "align": 1}])
		return
	var pts := PackedVector2Array()
	var m := 0.0
	for i in sum.size():
		var y: float = sum[i] / c.dt
		m += y / sum.size()
		pts.append(Vector2(c.t + i * c.dt - r.clock.t, y))
		pts.append(Vector2(c.t + (i + 1) * c.dt - r.clock.t, y))
	var w := 7.0 * sqrt(maxf(m / c.dt, 1.0))
	p.range_y(maxf(m - w, 0.0), m + 1.4 * w)
	var items := [{"kind": "line", "pts": pts, "col": EventPlot.BLUE}]
	if not r.trigger.is_empty(): items.append({"kind": "vline", "at": r.trigger.t - r.clock.t, "col": EventPlot.AMBER, "label": "trigger"})
	p.show_items(items)
	put("f_rate", "%d /s in %d" % [roundi(m), on])

func _sync_watch() -> void:
	set_choice("band", r.band)
	set_choice("bin", str(r.bin))
	set_choice("arm", "%.3f" % r.arm.width)
	put("sigma", "%.1fσ" % r.arm.sigma)
	put("f_trig", r.clock.stamp(r.trigger.t, 2).substr(11) if not r.trigger.is_empty() else "none yet" if r.clock.t < r.gbm.until else "none")
	_live()

func _build_burst() -> void:
	var c := _columns()
	var p := _plot(c[0], "burst", "Drag across the burst", 320.0 if wide else 230.0, "seconds after 12:41:00 UTC", "counts in 64 ms").set_mode("select")
	p.selected.connect(func(a, b): r.pick_stretch(a - _zero(), b - _zero()))
	var s := KnCharts.Strips.new()
	c[0].add_child(HudStack.m(s, 0.0, 8.0))
	s.toggled.connect(func(d): r.toggle_det(d))
	_w.strips = s
	var g := Hud.grid(c[0], [1.0, 1.0, 1.0], 6.0, 6.0, 0.0, 8.0)
	button(g, "Toggle", "All twelve", func(): r.choose_dets(Gbm.NAI), "Every detector, the ones that face away too")
	button(g, "Toggle", "Triggered", func(): r.choose_dets(r.trigger.det.map(func(d): return d[0]) if not r.trigger.is_empty() else []), "Only the detectors that rose")
	button(g, "Toggle", "None", func(): r.choose_dets([]), "Switch all off")
	choice(c[1], "band", [["10-50", "10–50 keV", "Soft X-rays"], ["50-300", "50–300 keV", "Where most bursts stand out"], ["300-1000", "300–1000 keV", "Hard gamma rays"]], func(b): r.act("band", b))
	var h := Hud.grid(c[1], [1.0, 1.0], 6.0, 6.0, 0.0, 8.0)
	button(h, "Toggle", "◀ Earlier", func(): _look(-8.0), "Eight seconds back along the recording")
	button(h, "Toggle", "Later ▶", func(): _look(8.0), "Eight seconds on along the recording")
	button(c[1], "Primary", "Measure it", func(): r.measure_burst(), "Fit the pulse in the stretch you chose, over the background on either side")
	facts(c[1], [["b_start", "Starts", "Where the pulse reaches a tenth of its height"], ["b_snr", "Above background"], ["b_t90", "Lasts (T90)", "The middle 90% of its counts"], ["b_net", "Extra counts"], ["b_hard", "Hard / soft", "Counts at 50–300 keV for each one at 10–50 keV"], ["b_delay", "After the merger", "Needs the wave's arrival too"]], 1)
	note(c[1], "", "b_words")

## The plot's zero is 12:41:00: the merger's own second is not known here yet.
func _zero() -> float:
	return fposmod(r.clock.sec, 60.0)

func _look(by: float) -> void:
	var w := r.burst_window()
	r.looked = clampf(0.5 * (float(w[0]) + float(w[1])) + by, Gw170817Run.OPEN + 12.0, minf(r.clock.t, r.gbm.until) - 4.0)
	r.events.deck_dirty()

func _sync_burst() -> void:
	set_choice("band", r.band)
	var win := r.burst_window()
	var on := r.chosen()
	if _new("burst", [win, on, r.band, r.stretch, r.burst.get("fit", {}), r.burst.get("dets", [])]):
		var s: KnCharts.Strips = _w.strips
		s.chosen = r.dets.duplicate()
		for d: String in Gbm.NAI: s.traces[d] = r.gbm.counts([d], r.band, win[0], win[1], 8).n
		s.hot = {}
		if not r.trigger.is_empty():
			for h: Array in r.trigger.det: s.hot[h[0]] = h[1]
		s.queue_redraw()
		var p: EventPlot = _plots.burst
		var z := _zero()
		p.range_x(win[0] + z, win[0] + 16.0 + z)
		if on.is_empty():
			p.show_items([{"kind": "text", "at": Vector2(p.x0 + 8.0, 0.5 * (p.y0 + p.y1)), "text": "no detector is switched on", "align": 1}])
		else:
			var c := r.gbm.counts(on, r.band, win[0], win[1], 2)
			var pts := PackedVector2Array()
			var top := 0.0
			var m := 0.0
			for i in c.n.size():
				pts.append(Vector2(c.t + (i + 0.5) * c.dt + z, c.n[i]))
				top = maxf(top, c.n[i])
				m += c.n[i] / c.n.size()
			var lo := maxf(m - 5.0 * sqrt(maxf(m, 1.0)), 0.0)
			p.range_y(lo, maxf(top * 1.05, 5.0))
			var items := []
			if not r.stretch.is_empty(): items.append({"kind": "vspan", "from": r.stretch[0] + z, "to": r.stretch[1] + z, "col": Color(EventPlot.BLUE, 0.14)})
			items.append({"kind": "bars", "pts": pts, "half": c.dt * 0.5, "col": Color(EventPlot.BLUE, 0.75)})
			if not r.burst.is_empty() and not r.burst.get("weak", false) and r.burst.dets == on and r.burst.band == r.band:
				var f: Dictionary = r.burst.fit
				var line := PackedVector2Array()
				for i in 200:
					var t: float = f.start - 1.0 + i * 0.015
					line.append(Vector2(t + z, m + 2.0 * Gbm.BIN * f.height * Gbm.shape(t, [0.0, f.peak, f.rise, f.decay])))
				items.append({"kind": "line", "pts": line, "col": EventPlot.AMBER, "w": 2.0})
				items.append({"kind": "vline", "at": f.start + z, "col": EventPlot.AMBER, "label": "start"})
			p.show_items(items)
	var b := r.burst
	var ok: bool = not b.is_empty() and not b.get("weak", false)
	put("b_start", "%s ± %d ms" % [r.clock.stamp(b.fit.start, 2).substr(11), roundi(b.fit.sigma * 1000.0)] if ok else "—")
	put("b_snr", "%.1fσ" % b.snr if not b.is_empty() else "—", HudTheme.ACCENT if ok or b.is_empty() else HudTheme.WARN)
	put("b_t90", "%.1f s" % b.t90 if ok and is_finite(b.t90) else "—")
	put("b_net", "%d ± %d" % [roundi(b.net), roundi(b.err)] if not b.is_empty() else "—")
	put("b_hard", "%.2f" % b.ratio if ok else "—")
	var d: Dictionary = r.measured.get("delay", {})
	put("b_delay", "%.2f ± %.2f s" % [d.value, d.sigma] if not d.is_empty() else "—")
	put("b_words", "The data are kept whether or not the trigger fired. Detectors that faced away add noise and nothing else: leave them out." if not ok else
		"A short, weak burst, with a softer glow after it." + (" The gamma rays came within two seconds of the wave after 130 million years: %s, if they set out up to 10 s after it." % d.note if not d.is_empty() else ""))

func _build_direction() -> void:
	var c := _columns()
	head(c[0], "Extra counts in each detector", true)
	var p := _plot(c[0], "share", "", 300.0 if wide else 150.0, "detector", "counts")
	p.range_x(-0.6, 11.6)
	p.x_text = func(v: float) -> String: return str(int(v)) if absf(v - roundf(v)) < 0.01 else ""
	button(c[0], "Primary", "Compare the rates", func(): r.locate_gamma(), "Ask which direction would share the counts out like this")
	head(c[1], "Where they put it")
	_w.sky = GwSkyMap.new(300.0 if wide else 230.0)
	c[1].add_child(HudStack.m(_w.sky, 0.0, 8.0))
	facts(c[1], [["d_50", "Likeliest half"], ["d_90", "90% inside"]])
	note(c[1], "", "d_words")

func _sync_direction() -> void:
	var g := r.gamma
	if _new("dir", [g.get("a90", 0.0), g.get("net", [])]):
		var p: EventPlot = _plots.share
		var sky: GwSkyMap = _w.sky
		var ax := Gbm.axes()
		sky.marks = Gbm.NAI.map(func(d): return {"dir": Gbm.on_sky(d, ax), "text": d.substr(1), "col": Color(EventPlot.BLUE, 0.8)})
		sky.image = r.maps.get("gamma_img")
		sky.queue_redraw()
		if g.is_empty():
			p.range_y(-40.0, 120.0)
			p.show_items([{"kind": "text", "at": Vector2(5.5, 40.0), "text": "not compared yet", "align": 1}])
		else:
			var pts := PackedVector2Array()
			var err := PackedFloat32Array()
			var top := 40.0
			for i in 12:
				pts.append(Vector2(i, g.net[i]))
				err.append(g.err[i])
				top = maxf(top, g.net[i] + g.err[i])
			p.range_y(-60.0, top * 1.1)
			p.show_items([{"kind": "hline", "at": 0.0, "col": Color(1, 1, 1, 0.3)}, {"kind": "bars", "pts": pts, "half": 0.3, "col": Color(EventPlot.BLUE, 0.5)}, {"kind": "points", "pts": pts, "err": err, "col": EventPlot.BLUE}])
	put("d_50", "%d deg²" % roundi(g.a50) if not g.is_empty() else "—")
	put("d_90", "%d deg²" % roundi(g.a90) if not g.is_empty() else "—")
	put("d_words", "A crystal cannot see where a gamma ray came from. Only the shares differ from one to the next, so the answer is a wide patch. The numbers on the map show where each detector looked. A published 7.6° of unavoidable error is included." if r.burst.is_empty() or not g.is_empty() else "Measured. Now compare how the twelve shared the burst.")

# THE INTERFEROMETERS

func _spectrogram(parent: Node, h: float) -> EventPlot:
	var p := _plot(parent, "spec", "", h, "seconds from 12:41:04.43 UTC", "frequency (Hz)").set_mode("pick")
	p.range_y(25.0, 700.0, true)
	return p

func _draw_spec(gated: bool) -> void:
	var det := r.det_now()
	r.draw_picture(det)
	var k: Dictionary = r.pictures.get(det, {})
	var p: EventPlot = _plots.spec
	if not _new("spec", [det, k.get("key", ""), r.gates[det], r.mc_try, _curve, r.tc, r.has_tape()]): return
	var items := []
	if not k.has("tex"):
		p.range_x(-r.span, 1.0)
		items.append({"kind": "text", "at": Vector2(-r.span * 0.5, 130.0), "text": "the data are still coming in" if not r.has_tape() else "drawing…", "align": 1})
	else:
		p.range_x(k.t0, k.t1)
		items.append({"kind": "image", "tex": k.tex, "rect": Rect2(k.t0, 25.0, k.t1 - k.t0, 675.0)})
		if gated:
			for g: Array in r.gates[det]:
				for e: float in [g[0] - g[1], g[0] + g[1]]: items.append({"kind": "vline", "at": e, "col": Color(1, 1, 1, 0.8)})
		if _curve and not is_nan(r.tc): items.append({"kind": "line", "pts": KnStrain.track(r.mc_try, r.tc), "col": Color(1, 1, 1, 0.75), "w": 1.4})
	p.show_items(items)

func _spans(parent: Node) -> void:
	choice(parent, "span", [["60", "1 min", "The whole slow climb"], ["30", "30 s", ""], ["8", "8 s", ""], ["2", "2 s", "The last orbits"]], func(s): r.act("span", s))

func _curve_button(parent: Node) -> void:
	_w.curve = button(parent, "Toggle", "Show the computed track", func():
		_curve = not _curve
		sync(), "The path a pair with the chirp mass on the slider would take")

func _build_strain() -> void:
	var c := _columns(1.6)
	_vals["s_head"] = Hud.label(c[0], "", {"fs": 13.0, "c": HudTheme.TEXT})
	var p := _spectrogram(c[0], 440.0 if wide else 250.0)
	p.picked.connect(func(x, _y):
		if _click == "cut": r.cut_glitch(x)
		else:
			r.tc = x
			r.events.deck_dirty())
	_spans(c[0])
	choice(c[1], "click", [["cut", "Click cuts data out", "Click on a glitch to remove it"], ["end", "Click marks the end", "Click where the rising track ends"]], func(v):
		_click = v
		sync())
	slider(c[1], "Cut, each side", "How much is thrown away on either side of the click", 0.01, 1.5, 0.01, r.gate_half, func(v): r.gate_half = v, "half")
	slider(c[1], "Eased in over", "A hard edge would ring in every frequency", 0.02, 1.5, 0.02, r.gate_ramp, func(v): r.gate_ramp = v, "ramp")
	_curve_button(c[1])
	var g := Hud.grid(c[1], [1.0, 1.0], 6.0, 6.0, 4.0, 8.0)
	button(g, "Toggle", "Undo the cuts", func(): r.uncut(), "Put this detector's data back as it was")
	button(g, "Primary", "To the search", func(): _go("chirp"), "Fit the two stars' masses")
	facts(c[1], [["s_cut", "Cut out"], ["s_lost", "Of the signal lost", "How much of the squared signal-to-noise falls in the cuts"]], 1)
	note(c[1], "", "s_words")

func _sync_strain() -> void:
	_draw_spec(true)
	var det := r.det_now()
	put("s_head", String(GwDetector.DET[det].name))
	set_choice("span", str(int(r.span)))
	(_w.curve as HudButton).set_active(_curve)
	set_choice("click", _click)
	put("half", "%d ms" % roundi(r.gate_half * 1000.0))
	put("ramp", "%.2f s" % r.gate_ramp)
	var g: Array = r.gates[det]
	put("s_cut", "nothing" if g.is_empty() else "%.2f s and its edges" % (2.0 * g[-1][1]))
	put("s_lost", "—" if g.is_empty() or is_nan(r.tc) else "%d %%" % roundi(100.0 * KnStrain.lost(g, r.tc, r.mc_try)))
	put("s_words", {"L1": "Livingston heard it best. But 1.1 s before the end its electronics overflowed for a few thousandths of a second, and the automatic search threw the detector out. The glitch reaches every frequency. Cut it out and the track runs straight through.",
		"H1": "Hanford is less sensitive. The automatic search found the chirp here first, about six minutes after it passed.",
		"V1": "Virgo joined sixteen days earlier. It should have seen this easily from most directions. A blank here means the wave came from one of its blind spots, and that says where to look."}[det] if r.has_tape() else "Nothing to see before the wave has passed.")

func _build_chirp() -> void:
	var c := _columns(1.4)
	var p := _spectrogram(c[0], 400.0 if wide else 230.0)
	p.picked.connect(func(x, _y):
		r.tc = x
		r.events.deck_dirty())
	p.tooltip_text = "Click where the track ends"
	_spans(c[0])
	_w.mc = slider(c[0], "Chirp mass", "Heavier pairs sweep up faster. Lay the curve along the track.", 0.9, 1.6, 0.001, r.mc_try, func(v): r.mc_try = v, "mc")
	_curve_button(c[0])
	button(c[0], "Primary", "Search round this mass", func(): r.search(), "Compare the data with 61 computed chirps within 0.02 of the slider, at Hanford and Livingston together")
	var q := _plot(c[1], "scan", "How well each mass matches", 260.0 if wide else 170.0, "chirp mass (Suns, as received)", "signal to noise")
	q.range_x(1.18, 1.22).range_y(0.0, 35.0)
	facts(c[1], [["c_mc", "Chirp mass", "A combination of the two masses: the one thing a slow chirp pins down"], ["c_two", "The two stars", "If neither turns quickly. The chirp fixes their ratio poorly."], ["c_h", "Hanford"], ["c_l", "Livingston"], ["c_v", "Virgo"], ["c_chi", "Livingston's misfit", "χ² per degree: 1 for a clean chirp in clean noise. A wide cut raises it."]], 1)
	note(c[1], "", "c_words")

func _sync_chirp() -> void:
	_draw_spec(false)
	set_choice("span", str(int(r.span)))
	(_w.curve as HudButton).set_active(_curve)
	put("mc", "%.3f" % r.mc_try)
	if _new("scan", [r.scan.size(), r.mc.get("mc", []), r.scan[0].mc if not r.scan.is_empty() else 0.0]):
		var p: EventPlot = _plots.scan
		if r.scan.is_empty(): p.show_items([{"kind": "text", "at": Vector2(1.2, 17.0), "text": "not searched yet", "align": 1}])
		else:
			var top := 10.0
			for q: Dictionary in r.scan: top = maxf(top, q.net)
			p.range_x(r.scan[0].mc, r.scan[-1].mc).range_y(0.0, top * 1.15)
			p.show_items([{"kind": "hline", "at": 8.0, "col": Color(1, 1, 1, 0.3), "label": "a detection"},
				{"kind": "line", "pts": PackedVector2Array(r.scan.map(func(q): return Vector2(q.mc, q.snr[0]))), "col": EventPlot.RED},
				{"kind": "line", "pts": PackedVector2Array(r.scan.map(func(q): return Vector2(q.mc, q.snr[1]))), "col": EventPlot.BLUE},
				{"kind": "line", "pts": PackedVector2Array(r.scan.map(func(q): return Vector2(q.mc, q.net))), "col": EventPlot.AMBER, "w": 2.0}])
	var ok := not r.mc.is_empty()
	put("c_mc", "%.4f ± %.4f M☉" % [r.mc.mc[0], maxf(r.mc.mc[1], 0.0001)] if ok else "—")
	if ok:
		# Redshift 0.0098 takes a hundredth off.
		var a := GwWaveform.masses(r.mc.mc[0] / 1.0098, 0.72)
		var b := GwWaveform.masses(r.mc.mc[0] / 1.0098, 1.0)
		put("c_two", "%.2f–%.2f and %.2f–%.2f M☉" % [b[0], a[0], a[1], b[1]])
	else: put("c_two", "—")
	for h: Dictionary in r.heard: put({"H1": "c_h", "L1": "c_l", "V1": "c_v"}[h.det], "SNR %.1f" % h.snr, HudTheme.ACCENT if not h.quiet else HudTheme.TEXT_DIM)
	if r.heard.is_empty():
		for k in ["c_h", "c_l", "c_v"]: put(k, "—")
	else: put("c_chi", "%.1f" % r.heard[1].chi, HudTheme.WARN if r.heard[1].chi > 6.0 else HudTheme.ACCENT)
	put("c_words", "Two neutron stars, not black holes: a pair this light circles for minutes in the detectors' hearing, some 3,000 waves, two to each turn, and every one counts towards the mass." if ok else
		"Red is Hanford, blue Livingston, amber both. A computed chirp that keeps step with the data for a minute stands out even where the eye sees nothing." if r.scan.is_empty() else r.verdict)

func _build_sky() -> void:
	var c := _columns(1.5)
	_w.sky = GwSkyMap.new(440.0 if wide else 250.0)
	choice(c[0], "map", [["two", "Two LIGO sites", "Their arrival times, loudness and phases alone"], ["three", "With Virgo", "What Virgo's near silence adds"], ["gamma", "Gamma rays", "Fermi's own patch"], ["all", "All", "The wave's map weighed by the gamma rays'"]], func(m):
		_map = m
		sync())
	c[0].add_child(HudStack.m(_w.sky, 0.0, 8.0))
	facts(c[1], [["m_50", "Likeliest half"], ["m_90", "90% inside"], ["m_hl", "Hanford after Livingston", "The wave crossed Louisiana first"], ["m_d", "Distance", "The middle of the range"], ["m_range", "90% range"]], 1)
	button(c[1], "Primary", "Ask again", func(): r.locate(), "Work the direction out from the arrivals once more")
	note(c[1], "", "m_words")

func _sync_sky() -> void:
	set_choice("map", _map)
	var m: Dictionary = r.maps.get(_map, {})
	if _new("sky", [_map, m.get("a90", 0.0), r.found.size()]):
		var s: GwSkyMap = _w.sky
		s.image = r.maps.get(_map + "_img")
		s.marks = [{"dir": r.found.dir, "text": "new star", "col": EventPlot.GREEN}] if not r.found.is_empty() else []
		s.queue_redraw()
	put("m_50", "%d deg²" % roundi(m.a50) if not m.is_empty() else "—")
	put("m_90", "%d deg²" % roundi(m.a90) if not m.is_empty() else "—")
	put("m_hl", "%.1f ms" % ((r.heard[0].t - r.heard[1].t) * 1000.0) if r.heard.size() > 1 else "—")
	put("m_d", "%d Mpc · %d million light years" % [roundi(r.far[2]), roundi(r.far[2] * 3.2616)] if not r.far.is_empty() else "—")
	put("m_range", "%d to %d Mpc" % [roundi(r.far[0]), roundi(r.far[4])] if not r.far.is_empty() else "—")
	put("m_words", "Search for the chirp first: the map needs its arrival at two sites or more." if r.maps.get("three", {}).is_empty() else
		{"two": "Two arrival times give a ring on the sky. Loudness and phase leave two pieces of it.", "three": "Virgo should have heard it from almost anywhere in the longer piece. It hardly did, so the wave came from near one of Virgo's four blind spots.",
		"gamma": "Fermi's patch is wide, but it is an independent witness." if not m.is_empty() else "Compare the detectors' rates at Fermi to fill this in.", "all": "Both messengers point the same way." if not m.is_empty() else "Compare the detectors' rates at Fermi to fill this in."}[_map])

# THE TELESCOPE

func _build_plan() -> void:
	var c := _columns(1.5)
	var ch := KnCharts.Chart.new(460.0 if wide else 300.0)
	c[0].add_child(HudStack.m(ch, 0.0, 8.0))
	ch.picked.connect(func(ra, dec): r.add_field(ra, dec))
	if _shown.has("view"): ch.view = _shown.view
	_w.chart = ch
	choice(c[1], "order", [["best", "All together", "Map, distance and brightness multiplied"], ["map", "Map", "Only the wave's direction"], ["near", "Distance", "Only the wave's distance"], ["bright", "Brightness", "Big galaxies hold more old stars"]], func(o): r.act("order", o), 4 if wide else 2)
	choice(c[1], "chartmap", [["two", "LIGO", "The map without Virgo"], ["three", "+ Virgo", "The map with Virgo"], ["all", "+ Fermi", "And the gamma rays"]], func(m):
		r.act("virgo", "0" if m == "two" else "1")
		r.act("gammamap", "1" if m == "all" else "0"))
	slider(c[1], "Exposure", "Longer sees fainter, but the field is setting", 20.0, 180.0, 10.0, r.exposure, func(v): r.exposure = v, "exp")
	var g := Hud.grid(c[1], [1.0, 1.0, 1.0], 6.0, 6.0, 4.0, 8.0)
	button(g, "Primary", "Add 1 field", func(): r.fill(1), "The best field in this order that is not taken yet")
	button(g, "Primary", "Add 5", func(): r.fill(5), "The next five")
	button(g, "Toggle", "Clear", func():
		r.hunt.plan = r.hunt.plan.filter(func(f): return f.follow)
		r.events.deck_dirty(), "Take everything not yet begun off the list")
	facts(c[1], [["p_now", "Telescope"], ["p_wait", "Waiting"], ["p_need", "Time needed"], ["p_left", "Time tonight", "Until the middle of the search area sinks below 19.5°"], ["p_got", "Share covered", "Of everything in the list, in the order chosen"]], 1)
	head(c[1], "The list")
	for i in 8:
		var b := button(c[1], "Toggle", "", func(): _row(i), "Photograph this galaxy")
		HudStack.m(b, 0.0, 3.0)
		_w["row%d" % i] = b
	note(c[1], "The 88 galaxies the real team listed. Rings in violet have no distance in the catalogue. Eight fields took them twenty minutes.")

func _row(i: int) -> void:
	var list: Array = _shown.get("rows", [])
	if i < list.size():
		var g: Array = KnData.GALAXIES[list[i]]
		r.add_field(g[1], g[2])

static func _clock(s: float) -> String:
	if s < 0.0: return "none"
	return "%d h %02d min" % [int(s / 3600.0), int(fposmod(s / 60.0, 60.0))] if s >= 3600.0 else "%d min" % roundi(s / 60.0)

func _telescope() -> String:
	var h := r.hunt
	if not h.now.is_empty():
		if r.clock.t < h.now.open: return "Slewing"
		return "Exposing, %d s left" % ceili(h.now.close - r.clock.t) if r.clock.t < h.now.close else "Reading out"
	var n := SwopeHunt.evening(r.clock.t)
	var d := h.dusk(n)
	if r.clock.t < d: return "Dark in %s" % _clock(d - r.clock.t)
	return "Ready" if r.conditions.get("alt", 0.0) > SwopeHunt.LOW else "Field has set"

func _sync_plan() -> void:
	set_choice("order", r.order)
	set_choice("chartmap", r.chart_name())
	put("exp", "%d s" % roundi(r.exposure))
	put("p_now", _telescope())
	var h := r.hunt
	put("p_wait", "%d field%s" % [h.plan.size(), "" if h.plan.size() == 1 else "s"])
	var need := 0.0
	for f: Dictionary in h.plan: need += h.cost(f.dir, f.exposure)
	put("p_need", _clock(need))
	var n := SwopeHunt.evening(r.clock.t)
	var mid := r.place()
	if mid == null: mid = EarthFrame.radec_vec(deg_to_rad(197.0), deg_to_rad(-22.0))
	if _new("sets", [n, r.maps.size(), r.found.size()]): _shown.low = h.lowest(n, mid)
	var left: float = _shown.low - maxf(r.clock.t, h.dusk(n))
	put("p_left", _clock(left) if left > 0.0 else "over for tonight", HudTheme.ACCENT if left > need else HudTheme.WARN)
	var w := r.weights()
	var got := r.covered()
	var sum := 0.0
	for i: int in got: sum += w[i]
	put("p_got", "%d %%" % roundi(sum * 100.0))
	if not _new("plan", [r._rank_key, h.plan.size(), h.frames.size(), h.now.is_empty(), got.size()]): return
	var ch: KnCharts.Chart = _w.chart
	var m := r.chart()
	ch.pix = m.get("pix", [])
	ch.step = m.get("step", 0.5)
	ch.weight = w
	var fields := []
	var k := 0
	for f: Dictionary in r.searched():
		k += 1
		fields.append({"dir": f.dir, "col": EventPlot.GREEN if f.seen else EventPlot.AMBER, "text": str(k)})
	if not h.now.is_empty() and not h.now.follow: fields.append({"dir": h.now.dir, "col": Color.WHITE, "text": "now"})
	for f: Dictionary in h.plan:
		if not f.follow: fields.append({"dir": f.dir, "col": EventPlot.BLUE, "text": ""})
	ch.fields = fields
	ch.queue_redraw()
	var list := range(w.size())
	list = list.filter(func(i): return not got.has(i))
	list.sort_custom(func(a, b): return w[a] > w[b])
	_shown.rows = list.slice(0, 8)
	for i in 8:
		var b: HudButton = _w["row%d" % i]
		b.visible = i < list.size()
		if b.visible:
			var g: Array = KnData.GALAXIES[list[i]]
			b.text = "%s · %s%s%s" % [g[0], "%.0f Mpc" % g[4] if g[4] > 0.0 else "distance unknown", " · B %.1f" % g[6] if g[6] > 0.0 else "", " · %.1f %%" % (w[list[i]] * 100.0)]

func _build_frames() -> void:
	if r.shown < 0 and not r.searched().is_empty(): r.show_frame(r.searched()[0].id)
	_vals["g_head"] = Hud.label(self, "", {"fs": 13.0, "c": HudTheme.TEXT})
	var p := KnCharts.Pictures.new()
	add_child(HudStack.m(p, 4.0, 8.0))
	var c := _columns(1.3)
	p.picked.connect(func(x, y): r.inspect(x, y))
	_w.pics = p
	var g := Hud.grid(c[0], [1.0, 1.0], 6.0, 6.0, 0.0, 8.0)
	button(g, "Toggle", "◀ Last galaxy", func(): r.step(-1), "The galaxy before, or the picture before")
	button(g, "Primary", "Next galaxy ▶", func(): r.step(1), "The next galaxy, or the next picture")
	facts(c[0], [["g_snr", "What you clicked"], ["g_m", "Magnitude, i"], ["g_wide", "Shaped like a star", "How closely its light is spread as a star's is in this air. A particle that hit the chip is sharper, or drawn out."], ["g_off", "From the middle"]], 2)
	note(c[0], "", "g_words")
	button(c[0], "Primary", "Report it as the new star", func(): r.report(), "Every telescope that can will turn to it. Be sure.")
	head(c[1], "The whole picture")
	_w.chip = KnCharts.Chip.new(260.0)
	c[1].add_child(HudStack.m(_w.chip, 0.0, 8.0))
	_w.chip.picked.connect(func(i): r.step(i - r.which))
	facts(c[1], [["g_t", "Taken"], ["g_see", "Star images", "Their width through this air"], ["g_exp", "Exposure"], ["g_n", "Pictures", "Looked at, of all"]])

func _sync_frames() -> void:
	var list := r.searched()
	var p: KnCharts.Pictures = _w.pics
	if r.shown < 0 and not list.is_empty(): r.show_frame(list[0].id)
	if list.is_empty() or r.shown < 0:
		put("g_head", "No pictures yet")
		put("g_words", "Choose fields under Plan. The telescope starts when the sky is dark.")
		return
	var f: Dictionary = r.hunt.frames[r.shown]
	var gi := r.galaxy_now()
	var no := list.find(f) + 1
	put("g_head", "Picture %d of %d · %s" % [no, list.size(), KnData.GALAXIES[gi][0] if gi >= 0 else "no catalogue galaxy here"])
	if _new("pic", [r.cut.get("key", ""), r.cut.has("tex"), r.mark.get("x", 0.0), r.mark.get("y", 0.0), r.over.has("tex")]):
		p.tex = r.cut.get("tex", [])
		p.waiting = not r.cut.has("tex")
		p.mark = Vector2(r.mark.x, r.mark.y) if not r.mark.is_empty() else Vector2.INF
		p.ring = r.cut.data.fwhm * 1.6 if r.cut.has("data") else 3.0
		p.queue_redraw()
		var chip: KnCharts.Chip = _w.chip
		chip.tex = r.over.get("tex")
		var ax := Imager.sky_axes(f.dir)
		chip.spots = []
		for i in f.galaxies.size():
			var g := SwopeHunt.galaxy_dir(f.galaxies[i])
			var k := g.dot(f.dir)
			chip.spots.append({"at": Vector2(0.5 - g.dot(ax[0]) / k / (SwopeHunt.FIELD * SwopeHunt.AS), 0.5 - g.dot(ax[1]) / k / (SwopeHunt.FIELD * SwopeHunt.AS)), "text": KnData.GALAXIES[f.galaxies[i]][0], "on": i == r.which})
		chip.queue_redraw()
	var m := r.mark
	put("g_snr", "%.1fσ" % m.snr if not m.is_empty() else "—", HudTheme.ACCENT if m.is_empty() or m.snr > 5.0 else HudTheme.WARN)
	put("g_m", "%.2f ± %.2f" % [m.m, m.m_err] if not m.is_empty() and m.snr > 3.0 else "fainter than %.1f" % m.limit if not m.is_empty() else "—")
	put("g_wide", "%d %%" % roundi(100.0 * m.like) if not m.is_empty() and m.snr > 4.0 else "—", HudTheme.ACCENT if m.is_empty() or m.like > 0.9 else HudTheme.WARN)
	put("g_off", "%.1f″ east, %.1f″ north" % [m.east, m.north] if not m.is_empty() else "—")
	put("g_words", "Look for a round dot in the difference, as wide as the stars. Then click on it." if m.is_empty() else "Nothing there above the noise." if m.snr < 4.0 else
		"A star stood here before, and brighter. This is what was left when it was taken away." if m.before > 0.25 else
		"Not spread as starlight is through this air: a particle hit the chip, most likely." if m.like < 0.9 and m.wide < 1.3 else "Too wide for a star: a flaw where a bright middle was taken away." if m.wide > 1.5 else "Shaped as a star, and not there before.")
	put("g_t", r.clock.stamp(f.t, -1).substr(5))
	put("g_see", "%.1f″" % (f.seeing * pow(f.x, 0.6)))
	put("g_exp", "%d s, i" % roundi(f.exposure))
	put("g_n", "%d of %d" % [list.filter(func(q): return q.seen).size(), list.size()])

func _build_light() -> void:
	var c := _columns(1.5)
	var p := _plot(c[0], "lc", "Magnitude from night to night", 360.0 if wide else 260.0, "days after the merger", "magnitude")
	p.range_x(0.0, 13.0).range_y(24.0, 16.8)
	_w.key = _legend(c[0])
	head(c[1], "Tonight's exposures", wide)
	var g := Hud.grid(c[1], [1.0, 1.0, 1.0, 1.0, 1.0], 6.0, 6.0, 0.0, 8.0)
	for b: String in Gw170817Run.LIGHT:
		_w["b_" + b] = button(g, "Toggle", b, func():
			r.night_bands[b] = not r.night_bands[b]
			sync(), "Take a picture through the %s filter" % b)
	slider(c[1], "Each", "Longer keeps a fading star in reach", 30.0, 900.0, 30.0, r.night_exposure, func(v): r.night_exposure = v, "nexp")
	var h := Hud.grid(c[1], [1.0, 1.0], 6.0, 6.0, 4.0, 8.0)
	button(h, "Primary", "Take one set", func(): r.book(), "Tonight if there is time, or tomorrow at dusk")
	_w.every = button(h, "Toggle", "Every night", func():
		r.every = not r.every
		sync(), "Take a set each evening from now on")
	_w.ir = button(c[1], "Toggle", "Add u and near-infrared", func(): r.act("ir", "0" if r.ir else "1"), "Other telescopes' published magnitudes, shown as open circles")
	facts(c[1], [["l_now", "Telescope"], ["l_n", "Your measurements"], ["l_col", "Colour g − i", "Larger is redder"], ["l_fade", "Fading in g"]], 1)
	note(c[1], "", "l_words")

func _legend(parent: Node) -> HudGrid:
	var g := Hud.grid(parent, [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0], 4.0, 2.0, 0.0, 8.0)
	for b: String in ["u", "B", "g", "V", "r", "i", "z", "Y", "J", "H", "K"]: Hud.label(g, b, {"fs": 11.0, "c": BAND_COL[b], "fw": 600})
	return g

func _sync_light() -> void:
	for b: String in Gw170817Run.LIGHT: (_w["b_" + b] as HudButton).set_active(r.night_bands[b])
	(_w.every as HudButton).set_active(r.every)
	(_w.ir as HudButton).set_active(r.ir)
	put("nexp", "%d s" % roundi(r.night_exposure))
	put("l_now", _telescope())
	var good := r.light.filter(func(p): return p.snr > 3.0)
	put("l_n", "%d, and %d too faint" % [good.size(), r.light.size() - good.size()] if not r.light.is_empty() else "—")
	if _new("lc", [r.light.size(), r.ir, int(r.clock.t / 7200.0)]):
		var items := []
		var day := r.clock.t / 86400.0
		if r.ir and not r.found.is_empty():
			for b: String in Gw170817Run.OTHERS:
				var l: Array = KnData.LIGHT[b]
				var pts := PackedVector2Array()
				for i in range(0, l.size(), 2):
					if l[i] <= day: pts.append(Vector2(l[i], l[i + 1]))
				items.append({"kind": "points", "pts": pts, "col": Color(BAND_COL[b], 0.75), "open": true})
		for b: String in Gw170817Run.LIGHT:
			var own := good.filter(func(p): return p.band == b)
			if own.is_empty(): continue
			items.append({"kind": "line", "pts": PackedVector2Array(own.map(func(p): return Vector2(p.t, p.m))), "col": Color(BAND_COL[b], 0.4)})
			items.append({"kind": "points", "pts": PackedVector2Array(own.map(func(p): return Vector2(p.t, p.m))), "err": PackedFloat32Array(own.map(func(p): return p.err)), "col": BAND_COL[b], "w": 3.0})
		for p: Dictionary in r.light:
			if p.snr <= 3.0: items.append({"kind": "text", "at": Vector2(p.t, minf(p.limit, 23.8)), "text": "▽", "col": Color(BAND_COL[p.band], 0.6), "align": 1})
		if r.light.is_empty(): items.append({"kind": "text", "at": Vector2(6.5, 20.0), "text": "no source to follow yet" if r.found.is_empty() else "no measurements yet", "align": 1})
		_plots.lc.show_items(items)
	var gi := []
	var g_ := good.filter(func(p): return p.band == "g")
	for a: Dictionary in g_:
		for b: Dictionary in good:
			if b.band == "i" and b.evening == a.evening: gi.append([a.evening, a.m - b.m])
	put("l_col", "—" if gi.is_empty() else "%.1f" % gi[0][1] if gi[0][0] == gi[-1][0] else "%.1f → %.1f" % [gi[0][1], gi[-1][1]])
	put("l_fade", "%.1f mag a day" % ((g_[-1].m - g_[0].m) / (g_[-1].t - g_[0].t)) if g_.size() > 1 and g_[-1].t - g_[0].t > 0.5 else "—")
	put("l_words", "Find the new star first." if r.found.is_empty() else "Filled points are yours; ▽ marks what was too faint to see. No ordinary exploding star turns from blue to red and fades this fast." + (" Open circles are other telescopes' published values." if r.ir else ""))

func _build_debris() -> void:
	var c := _columns(1.0)
	var p := _plot(c[0], "bb", "Temperature", 240.0 if wide else 160.0, "days after the merger", "kelvin")
	p.range_x(0.0, 13.0).range_y(1500.0, 14000.0, true)
	p.y_text = func(v: float) -> String: return "%d" % int(v)
	var q := _plot(c[0], "rad", "Radius of the glowing surface", 260.0 if wide else 160.0, "days after the merger", "billion km")
	q.range_x(0.0, 13.0).range_y(0.0, 15.0)
	facts(c[0], [["e_t", "First, last temperature"], ["e_v", "Speed", "Radius over time since the merger"], ["e_m", "Mass thrown out", "Three shells of debris, scaled together to your magnitudes"]], 1)
	var h := _plot(c[1], "h0", "The Hubble constant", 240.0 if wide else 170.0, "km/s for each megaparsec", "likelihood")
	h.range_x(40.0, 160.0).range_y(0.0, 0.05)
	facts(c[1], [["e_d", "Distance, by the wave"], ["e_w", "Speed away from us", "The galaxy's group, corrected for local motion: published"], ["e_h", "Hubble constant"]], 1)
	note(c[1], "", "e_words")

func _sync_debris() -> void:
	var n := r.nights
	if _new("bb", [n.size(), r.light.size(), r.ir, r.h0.get("h0", 0.0)]):
		var t := PackedVector2Array(n.map(func(q): return Vector2(q.t, q.t_k)))
		var te := PackedFloat32Array(n.map(func(q): return q.t_err))
		_plots.bb.show_items([{"kind": "points", "pts": t, "err": te, "col": EventPlot.AMBER, "w": 3.0}] if not n.is_empty() else [{"kind": "text", "at": Vector2(6.5, 4500.0), "text": "needs a night in two filters or more", "align": 1}])
		var top := 8.0
		for q: Dictionary in n: top = maxf(top, q.r / 1e14 * 1.2)
		_plots.rad.range_y(0.0, top)
		var items := []
		for v: float in [0.1, 0.2, 0.3]:
			var end := minf(13.0, top / (v * KnData.C_CM * 86400.0 / 1e14))
			items.append({"kind": "line", "pts": PackedVector2Array([Vector2.ZERO, Vector2(end, v * KnData.C_CM * 86400.0 * end / 1e14)]), "col": Color(1, 1, 1, 0.22)})
			items.append({"kind": "text", "at": Vector2(end * 0.7, v * KnData.C_CM * 86400.0 * end * 0.7 / 1e14), "off": Vector2(-5.0, -2.0), "text": "%.1f c" % v, "col": Color(1, 1, 1, 0.5), "align": 2})
		items.append({"kind": "points", "pts": PackedVector2Array(n.map(func(q): return Vector2(q.t, q.r / 1e14))), "err": PackedFloat32Array(n.map(func(q): return q.r_err / 1e14)), "col": EventPlot.BLUE, "w": 3.0})
		_plots.rad.show_items(items)
		if r.h0.is_empty(): _plots.h0.show_items([{"kind": "text", "at": Vector2(100.0, 0.025), "text": "needs the galaxy and the wave's distance", "align": 1}])
		else:
			var peak := 0.0
			for q: Array in r.h0.curve: peak = maxf(peak, q[1])
			_plots.h0.range_y(0.0, peak * 1.15)
			_plots.h0.show_items([{"kind": "vspan", "from": r.h0.lo, "to": r.h0.hi, "col": Color(EventPlot.BLUE, 0.13)}, {"kind": "line", "pts": PackedVector2Array(r.h0.curve.map(func(q): return Vector2(q[0], q[1]))), "col": EventPlot.BLUE, "w": 2.0},
				{"kind": "vline", "at": 67.4, "col": EventPlot.GREEN, "label": "Planck", "row": 1}, {"kind": "vline", "at": 73.0, "col": EventPlot.AMBER, "label": "supernovae", "row": 2}])
	put("e_t", "%d K → %d K" % [roundi(n[0].t_k / 100.0) * 100, roundi(n[-1].t_k / 100.0) * 100] if not n.is_empty() else "—")
	var v: Dictionary = r.measured.get("speed", {})
	put("e_v", "%.2f ± %.2f of light's" % [v.value, v.sigma] if not v.is_empty() else "needs three filters in one night")
	put("e_m", "%.3f ± %.3f M☉" % [r.ejecta.m, r.ejecta.err] if not r.ejecta.is_empty() else "needs three nights")
	put("e_d", "%d (%d–%d) Mpc" % [roundi(r.h0.d[1]), roundi(r.h0.d[0]), roundi(r.h0.d[2])] if not r.h0.is_empty() else "—")
	put("e_w", ("%d ± %d km/s" % [roundi(r.h0.v), int(KnData.FLOW_SIGMA)] if r.h0.host else "%d km/s: only its listed distance × 70" % roundi(r.h0.v)) if not r.h0.is_empty() else "—")
	put("e_h", "%d (%d to %d)" % [roundi(r.h0.h0), roundi(r.h0.lo), roundi(r.h0.hi)] if not r.h0.is_empty() else "—")
	put("e_words", "Each night's colours give a temperature, and temperature and brightness give a size. The mass uses Villar and others' published model: three shells that expand, are heated by radioactive nuclei and hold their own light in. Other models of the same light give 0.03 to 0.08 Suns. The Hubble constant needs no ladder of distances: the wave gives the distance by itself.")

# THE STARS THEMSELVES

func _build_source() -> void:
	head(self, "What happened there", true)
	_vals["x_head"] = Hud.label(self, "", BIG)
	note(self, "", "x_words")
	facts(self, [["x_scale", "This view spans"], ["x_sep", "Stars apart"], ["x_turn", "Turns a second"], ["x_t", "Debris temperature"], ["x_r", "Debris reaches"], ["x_light", "Shines like", "In Suns"]], 1)
	note(self, "Press Follow under the timeline to slow the clock for the last turns and speed it up again as the debris spreads. Every time is when the wave or the light reaches Earth.")

func _sync_source() -> void:
	var v = r.events.view
	if v == null or not v.has_method("facts"): return
	var f: Dictionary = v.facts(r.clock.t)
	put("x_head", f.head)
	put("x_words", f.words)
	for k in ["scale", "sep", "turn", "t", "r", "light"]: put("x_" + k, f[k])
