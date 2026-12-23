class_name Sn1987aConsole
extends EventConsole

# The consoles of the SN 1987A campaign: a detector's tape at the two mines, and at Las
# Campanas the plates, the light curve and the ring.

const TAPE_PAGES := [["watch", "Watch", "What the detector sees now"], ["search", "Search", "Look for a burst on the tape"], ["events", "Events", "The triggers round the fullest window, one by one"], ["weigh", "Weigh", "Temperature, energy and the neutrino's mass"]]
const SKY_PAGES := [["plate", "Plate", "Photograph the sky"], ["blink", "Blink", "Compare two nights"], ["light", "Light curve", "Months of photometry"], ["ring", "Ring", "The gas the flash lit up"]]

var r: Sn1987aRun:
	get: return run as Sn1987aRun
var _page := ""
var _map: SnTankMap
var _plots := {}
var _shown := {}
var _blink := true
var _blink_t := 0.0
var _side := 1
var _tex := {}
var _slow := 0.0
var _hold := false
var _src := false

func build() -> void:
	_plots.clear()
	_shown.clear()
	_tex.clear()
	_map = null
	_src = r.view == "source"
	if _src:
		_page = "source"
		_build_source()
		return
	var pages: Array = TAPE_PAGES if Sn1987aRun.DET.has(r.station) else SKY_PAGES
	_page = String(r.page.get(r.station, pages[0][0]))
	var g := choice(self, "page", pages, func(p):
		r.page[r.station] = p
		if p != _page: r.events.deck.mount_console())
	HudStack.m(g, 0.0, 10.0)
	set_choice("page", _page)
	call("_build_" + _page)

## Two columns when there is room, else one: the parents for pictures and for controls.
func _columns(left := 1.25) -> Array:
	if not wide:
		return [self, self]
	var g := Hud.grid(self, [left, 1.0], 26.0, 0.0)
	return [Hud.stack(g), Hud.stack(g)]

func _plot(parent: Node, key: String, title: String, asp: float, xl: String, yl: String, h := -1.0) -> EventPlot:
	var p := EventPlot.new(asp, h)
	p.title = title
	p.x_label = xl
	p.y_label = yl
	parent.add_child(HudStack.m(p, 0.0, 10.0))
	_plots[key] = p
	return p

func sync() -> void:
	if r == null: return
	if (r.view == "source") != _src or not _src and String(r.page.get(r.station, _page)) != _page:
		r.events.deck.mount_console()
		return
	call("_sync_" + _page)

func tick(dt: float) -> void:
	_slow += dt
	if _page == "watch" and _slow > 0.3 and not _hold:
		_slow = 0.0
		_live()
	if _page == "blink":
		_blink_t += dt
		if _blink and _blink_t > 0.55:
			_blink_t = 0.0
			_side = 1 - _side
			_draw_blink()

# THE STAR ITSELF

func _build_source() -> void:
	head(self, "Sanduleak −69° 202", true)
	_vals["x_head"] = Hud.label(self, "", BIG)
	note(self, "", "x_words")
	head(self, "How close")
	choice(self, "zoom", [["core", "Core", "A hundred kilometres: the newborn neutron star"], ["layers", "Layers", "A hundred thousand kilometres: the star's inner shells"], ["star", "Star", "The whole star"], ["ejecta", "Debris", "The gas thrown off, light hours across"], ["ring", "Ring", "The ring of old gas, as Earth sees it"], ["follow", "Go along", "Keep whatever is happening in the frame"]],
		func(k): r.act("zoom", k), 3)
	facts(self, [["x_scale", "This view spans"], ["x_shock", "Shock"], ["x_r", "Surface"], ["x_t", "Temperature"], ["x_v", "Magnitude, V"], ["x_nu", "Neutrinos passing"]])
	note(self, "Scroll to move through twelve powers of ten. “Follow” under the timeline slows the clock for the collapse and the breakout. Every date is when the light or the neutrinos reach Earth.")

func _sync_source() -> void:
	var v := r.events.view as SnSourceView
	if v == null: return
	var t := r.clock.t
	var w := SnSourceView.scene_text(t)
	put("x_head", w[0])
	put("x_words", w[1])
	set_choice("zoom", v.held if not v.follows else "follow")
	put("x_scale", SnSourceView.size_text(pow(10.0, v.zoom) * 4.2))
	put("x_shock", SnSourceView.size_text(SnSourceView.shock(t)) if t >= 0.0 and t < SnSourceView.OUT else "not yet" if t < 0.0 else "has left the star")
	var ph := SnData.photosphere(t / 86400.0)
	put("x_r", SnSourceView.size_text(ph[0]) if t < 125.0 * 86400.0 else "none: the gas is thin")
	put("x_t", "%s K" % SnSourceView._group(ph[1]) if t < 125.0 * 86400.0 else "—")
	put("x_v", "%.1f" % SnData.mag("V", t / 86400.0))
	put("x_nu", "%d %% of the peak" % roundi(100.0 * SnSourceView.burst(t)) if t >= 0.0 and t < 14.0 else "none")

# THE TAPES

func _tank_name() -> String:
	return "Kamiokande-II" if r.det_now() == "kii" else "IMB"

func _build_watch() -> void:
	var c := _columns()
	head(c[0], "%s · the wall laid flat" % _tank_name(), true)
	_map = SnTankMap.new(r.det_now(), -1.0 if not wide else 520.0)
	c[0].add_child(HudStack.m(_map, 0.0, 8.0))
	if wide: head(c[1], "Last trigger", true)
	facts(c[1], [["w_t", "Time", "By the detector's own clock"], ["w_n", "Tubes lit", "How many light sensors saw something"], ["w_e", "Energy", "From the number of tubes, as if one positron made the light"], ["w_wall", "From the wall", "How far inside the light began"]])
	var p := _plot(c[1], "strip", "The last minute", 0.42, "seconds ago", "tubes lit")
	p.range_x(-60.0, 0.0).range_y(4.0, 2100.0, true)
	button(c[1], "Toggle", "Hold this one", func():
		_hold = not _hold, "Stop at the trigger on show")
	note(c[1], "Every dot is a light sensor; size and colour are the light it caught. A muon from the sky lights hundreds. A positron of a few MeV lights a few dozen, in a ring." if r.det_now() == "kii" else "Every dot is a light sensor; size and colour are the light it caught. The dark patch is the quarter whose power supply had failed that week; which quarter it was is a guess.")
	note(c[1], "The rates are published; the muons and the radioactivity are drawn fresh each run.")

func _event_text(i: int) -> String:
	var t := r.tape_now()
	return "%s\n%d tubes" % [r.clock.stamp(t.stamp(i), 2).substr(11), t.n[i]]

func _live() -> void:
	var t := r.tape_now()
	var i := t.last(r.clock.t)
	if i < 0: return
	if _shown.get("live", -1) != i:
		_shown.live = i
		_map.show_event(t.place(i), _event_text(i))
	var pts := PackedVector2Array()
	var big := PackedVector2Array()
	var k := i
	while k >= 0 and t.t[k] > r.clock.t - 60.0:
		(big if t.n[k] >= 100 else pts).append(Vector2(t.t[k] - r.clock.t, t.n[k]))
		k -= 1
	(_plots.strip as EventPlot).show_items([{"kind": "points", "pts": big, "col": EventPlot.AMBER, "w": 2.0}, {"kind": "points", "pts": pts, "col": EventPlot.BLUE, "w": 2.4}])

func _sync_watch() -> void:
	var t := r.tape_now()
	var i: int = _shown.get("live", -1)
	if i < 0: return
	put("w_t", r.clock.stamp(t.stamp(i), 2).substr(11))
	put("w_n", str(t.n[i]))
	put("w_e", "%.1f MeV" % t.e[i] if t.e[i] < 90.0 else "%.1f GeV, a muon" % (t.e[i] / 1000.0))
	put("w_wall", "%.1f m" % t.wall[i] if t.wall[i] > 0.0 else "from outside")

func _build_search() -> void:
	var c := _columns(0.8)
	var det := r.det_now()
	var cut: Dictionary = r.cuts[det]
	head(c[0], "Search the tape", true)
	var show := func(k: String) -> String:
		return {"lo": "%d" % cut.lo, "hi": "%d" % cut.hi if cut.hi < WaterTank.of(det).count else "any", "width": "%.1f s" % cut.width, "wall": "%.1f m" % cut.wall}[k]
	var row := func(k: String, label: String, tip: String, lo: float, hi: float, step: float) -> void:
		slider(c[0], label, tip, lo, hi, step, cut[k], func(v):
			cut[k] = int(v) if k in ["lo", "hi"] else v
			put("s_" + k, show.call(k)), "s_" + k)
		put("s_" + k, show.call(k))
	row.call("lo", "Fewest tubes", "Leave out weaker flashes: natural radioactivity lights a dozen tubes", 5.0, 60.0, 1.0)
	row.call("hi", "Most tubes", "Leave out stronger flashes: a cosmic-ray muon lights hundreds", 40.0, float(WaterTank.of(det).count), 4.0)
	row.call("width", "Window", "Every trigger opens a window this long, and the others in it are counted", 1.0, 60.0, 0.5)
	if det == "kii": row.call("wall", "From the wall, at least", "Leave out flashes that began near the rock", 0.0, 4.0, 0.1)
	button(c[0], "Primary", "Search the tape", func(): r.search(), "Slide the window along everything recorded so far")
	HudStack.m(facts(c[0], [["s_sel", "Triggers kept"], ["s_rate", "Usual rate"], ["s_best", "Fullest window"], ["s_when", "It starts"]]), 12.0, 6.0)
	note(c[0], "", "s_words")
	button(c[0], "Toggle", "Look through it", func():
		r.look_through()
		r.events.deck.mount_console(), "Go through the triggers of the fullest window one by one")
	_plot(c[1], "hist", "Windows by how many triggers they hold", 0.5, "triggers in the window", "windows").range_y(1e-6, 1e4, true)
	_plot(c[1], "tape", "The tape", 0.5, "hours, UTC", "tubes lit").range_x(5.0, 11.4).range_y(5.0, 2100.0, true)
	note(c[1], "The line is what chance gives at the usual rate. The burst stands off it once the muons and the weakest flashes are left out.")

func _sync_search() -> void:
	var det := r.det_now()
	var s: Dictionary = r.searches.get(det, {})
	if s.is_empty():
		put("s_words", "Nothing searched yet. Kamiokande-II's team did this on 27 and 28 February, by hand, on a printout." if det == "kii" else "Nothing searched yet.")
		return
	if is_same(_shown.get("search"), s): return
	_shown.search = s
	put("s_sel", str(s.sel.size()))
	put("s_rate", "%.3f a second" % s.rate if s.rate < 1.0 else "%.1f a second" % s.rate)
	put("s_best", "%d triggers" % s.best.count)
	put("s_when", r.clock.stamp(float(s.best.t) + float(SnData.DETECTORS[det].off), 0).substr(11))
	put("s_words", Sn1987aRun.chance_words(float(s.expect)))
	var bars := PackedVector2Array()
	var line := PackedVector2Array()
	var hist: PackedInt32Array = s.hist
	var top := 1.0
	for k in range(1, hist.size()):
		bars.append(Vector2(k, hist[k]))
		top = maxf(top, hist[k])
	var n := maxi(hist.size() + 1, 8)
	var expect := float(s.sel.size() - int(s.best.count))
	for k in range(1, n + 1):
		var y := expect * NeutrinoTape.pmf(k - 1, float(s.rate) * float(s.width))
		if y > 1e-5: line.append(Vector2(k, y))
	var h: EventPlot = _plots.hist
	h.range_x(0.0, n + 0.5).range_y(1e-5, top * 4.0, true)
	h.show_items([{"kind": "bars", "pts": bars, "half": 0.38, "col": Color(EventPlot.BLUE, 0.7)}, {"kind": "line", "pts": line, "col": EventPlot.AMBER}, {"kind": "text", "at": Vector2(s.best.count, 1.0), "off": Vector2(0, -8), "text": "fullest", "align": 1}])
	var tape: NeutrinoTape = r.tapes[det]
	var pts := PackedVector2Array()
	var sel: PackedInt32Array = s.sel
	var step := maxi(sel.size() / 5000, 1)
	for k in range(0, sel.size(), step): pts.append(Vector2((tape.t[sel[k]] + r.clock.sec) / 3600.0, tape.n[sel[k]]))
	(_plots.tape as EventPlot).show_items([{"kind": "points", "pts": pts, "w": 1.1, "col": Color(EventPlot.BLUE, 0.6)}, {"kind": "vline", "at": (float(s.best.t) + r.clock.sec) / 3600.0, "label": "fullest window", "col": EventPlot.AMBER}])

func _build_events() -> void:
	var c := _columns()
	var det := r.det_now()
	head(c[0], "One by one", true)
	_map = SnTankMap.new(det, -1.0 if not wide else 470.0)
	c[0].add_child(HudStack.m(_map, 0.0, 8.0))
	var p := _plot(c[1], "list", "Triggers round the fullest window", 0.5, "seconds from the window's start", "tubes lit").set_mode("pick")
	p.picked.connect(func(x, y): _pick(x, y))
	facts(c[1], [["e_t", "Time"], ["e_n", "Tubes lit"], ["e_e", "Energy"], ["e_wall", "From the wall"], ["e_a", "Away from the LMC", "Angle between the track and the line from the Large Magellanic Cloud: positrons fly off nearly at random, so this names no star"], ["e_m", "Marked"], ["e_b", "By chance", "How many triggers like these the usual rate puts in the marked stretch of time"]])
	note(c[1], "", "e_warn")
	var b := Hud.hbox(c[1], 6.0, 0.0, 8.0)
	button(b, "Toggle", "‹ Before", func(): _step(-1), "The trigger before")
	button(b, "Toggle", "After ›", func(): _step(1), "The next trigger")
	_vals["b_mark"] = button(b, "Toggle", "It belongs", func(): r.toggle_mark(), "Count this trigger as part of the burst, or not")
	var b2 := Hud.hbox(c[1], 6.0, 0.0, 8.0)
	button(b2, "Toggle", "Mark the whole window", func(): r.mark_all(), "Mark every trigger of the fullest window")
	button(b2, "Primary", "This is the burst", func(): r.report(), "Take the marked triggers as one burst")
	note(c[1], "Times, tube counts, energies and angles of the supernova's own events are the published ones. Where in the tank each began was never published in full, so its light is computed from a drawn place. The dotted line is where its cone meets the wall.")

func _pick(x: float, y: float) -> void:
	var t := r.tape_now()
	var p: EventPlot = _plots.list
	var best := 24.0
	var t0: float = r.searches[r.det_now()].best.t
	for i in r.listed():
		var d := p.to_px(Vector2(t.t[i] - t0, t.n[i])).distance_to(p.to_px(Vector2(x, y)))
		if d < best:
			best = d
			r.picked[r.det_now()] = i
	sync()

func _step(by: int) -> void:
	var l := r.listed()
	if l.is_empty(): return
	var at := l.find(int(r.picked[r.det_now()]))
	r.picked[r.det_now()] = l[clampi(at + by, 0, l.size() - 1)]
	sync()

func _sync_events() -> void:
	var det := r.det_now()
	var t := r.tape_now()
	if not r.searches.has(det):
		put("e_t", "Search first")
		return
	var i: int = r.picked[det]
	var list := r.listed()
	var key := str([i, r.marks[det], list.size(), r.searches[det].best.t])
	if _shown.get("events", "") == key: return
	_shown.events = key
	var t0: float = r.searches[det].best.t
	var a := PackedVector2Array(); var b := PackedVector2Array()
	var top := 30.0
	var last := 1.0
	for k in list:
		(b if r.marks[det].has(k) else a).append(Vector2(t.t[k] - t0, t.n[k]))
		top = maxf(top, t.n[k])
		last = maxf(last, t.t[k] - t0)
	var p: EventPlot = _plots.list
	p.range_x(-4.5, last + 1.0).range_y(0.0, minf(top * 1.15, 140.0))
	var items := [{"kind": "hline", "at": float(r.searches[det].lo), "col": Color(1, 1, 1, 0.25)}, {"kind": "points", "pts": a, "col": EventPlot.BLUE, "w": 3.0}, {"kind": "points", "pts": b, "col": EventPlot.AMBER, "w": 3.6}]
	if i >= 0: items.append({"kind": "points", "pts": PackedVector2Array([Vector2(t.t[i] - t0, t.n[i])]), "col": Color.WHITE, "w": 7.0, "open": true})
	p.show_items(items)
	if i < 0: return
	var ev := t.place(i)
	_map.show_event(ev, _event_text(i))
	put("e_t", r.clock.stamp(t.stamp(i), 2).substr(11))
	put("e_n", str(t.n[i]))
	put("e_e", "%.1f ± %.1f MeV" % [t.e[i], t.se[i]])
	put("e_wall", "%.1f m" % t.wall[i] if t.wall[i] > 0.0 else "came from outside", HudTheme.ACCENT if t.wall[i] > 0.0 else HudTheme.WARN)
	put("e_a", "%d°" % roundi(ev.angle) if not is_nan(ev.angle) else "a muon's track")
	put("e_m", "%d" % r.marks[det].size())
	var m := r.marked(det)
	put("e_b", "about %.1f" % (float(r.searches[det].rate) * (m[-1][0] - m[0][0])) if m.size() > 1 else "—")
	var out := r.intruders()
	put("e_warn", "" if out == 0 else "%d of the marked triggers came from outside the tank: a muon that clipped a corner. A neutrino's light begins inside." % out)
	(_vals.b_mark as HudButton).set_active(r.marks[det].has(i))

func _build_weigh() -> void:
	var c := _columns(1.0)
	head(c[0], "How hot, how much", true)
	note(c[0], "Each event is an antineutrino caught by a proton. The energies and the number together give the temperature of the collapsed core's surface and the energy it threw out, through each detector's published efficiency.")
	button(c[0], "Primary", "Fit the burst", func(): r.weigh(), "Uses the bursts you marked at both detectors")
	HudStack.m(facts(c[0], [["f_n", "Events used"], ["f_mean", "Mean energy"], ["f_t", "Temperature"], ["f_e", "In these antineutrinos"], ["f_all", "In all six kinds", "Six times as much, if each kind carries the same"], ["f_m", "Neutrino mass, at most", "95 %, one-sided"]]), 12.0, 6.0)
	_plot(c[0], "temp", "How well each temperature fits", 0.45, "temperature (MeV)", "Δ ln L").range_x(2.0, 8.0).range_y(-6.0, 0.4)
	button(c[0], "Toggle", "Draw 40 more bursts", func(): r.try_luck(), "What the same star would have given with other luck")
	note(c[0], "", "f_luck")
	if wide: head(c[1], "A heavy neutrino would come late", true)
	_plot(c[1], "late", "Energy against arrival", 0.6, "seconds from the first", "energy (MeV)").range_x(-0.5, 13.5).range_y(0.0, 45.0)
	slider(c[1], "Try a mass", "Where neutrinos that left together would lie if they had this mass", 0.0, 30.0, 0.5, r.mass_try, func(v):
		r.mass_try = v
		put("f_try", "%.1f eV" % v)
		_shown.erase("late")
		sync(), "f_try")
	put("f_try", "%.1f eV" % r.mass_try)
	_plot(c[1], "mass", "How likely each mass is", 0.45, "mass (eV)", "probability per eV").range_x(0.0, 20.0).range_y(0.0, 0.25)
	note(c[1], "After 168,000 years on the road a neutrino of 10 eV and 10 MeV would be 2.6 s behind light. The limit assumes a source that starts at once and dies away.")

func _sync_weigh() -> void:
	var f: Dictionary = r.fit
	if not f.is_empty() and not is_same(_shown.get("fit"), f):
		_shown.fit = f
		put("f_n", str(f.n))
		put("f_mean", "%.0f MeV" % f.mean)
		put("f_t", "%.1f +%.1f −%.1f MeV" % [f.t, f.t_hi - f.t, f.t - f.t_lo])
		put("f_e", "%.1f × 10⁵² erg" % f.e)
		put("f_all", "%.1f × 10⁵³ erg" % (f.e * 0.6))
		put("f_m", "%.1f eV" % r.mass.limit if r.mass.has("limit") and not is_nan(r.mass.limit) else "too few events")
		(_plots.temp as EventPlot).show_items([{"kind": "hline", "at": -0.5, "col": Color(1, 1, 1, 0.3), "label": "1σ"}, {"kind": "line", "pts": f.curve}, {"kind": "vline", "at": f.t, "col": EventPlot.AMBER}])
		if r.mass.has("curve"): (_plots.mass as EventPlot).show_items([{"kind": "vline", "at": r.mass.limit, "col": Color(1, 1, 1, 0.3), "label": "95 % below"}, {"kind": "line", "pts": r.mass.curve}])
	if not r.luck.is_empty() and not is_same(_shown.get("luck"), r.luck):
		_shown.luck = r.luck
		var st := 0.0; var s2 := 0.0; var lo := 99; var hi := 0
		for q: Array in r.luck.rows:
			st += q[2]; s2 += q[2] * q[2]
			lo = mini(lo, q[0]); hi = maxi(hi, q[0])
		var n := float(r.luck.rows.size())
		put("f_luck", "Forty simulated bursts from this temperature and energy: Kamiokande-II catches %d to %d events, and the fitted temperature scatters by %.1f MeV round %.1f." % [lo, hi, sqrt(maxf(s2 / n - pow(st / n, 2.0), 0.0)), st / n])
	var key := str([r.mass_try, r.marks.kii.size(), r.marks.imb.size()])
	if _shown.get("late", "") == key: return
	_shown.late = key
	var items := []
	var cols := {"kii": EventPlot.BLUE, "imb": EventPlot.AMBER}
	for det: String in cols:
		var m := r.marked(det)
		var pts := PackedVector2Array(); var err := PackedFloat32Array()
		for e: Array in m:
			pts.append(Vector2(e[0] - m[0][0], e[1])); err.append(e[2])
		items.append({"kind": "points", "pts": pts, "err": err, "col": cols[det], "w": 3.0})
	if r.mass_try > 0.0:
		var line := PackedVector2Array()
		for i in 100:
			var en := 3.0 + i * 0.45
			line.append(Vector2(NeutrinoFit.delay(r.mass_try, en + 1.3), en))
		items.append({"kind": "line", "pts": line, "col": EventPlot.RED})
	items.append({"kind": "text", "at": Vector2(9.0, 41.0), "text": "Kamiokande-II", "col": cols.kii})
	items.append({"kind": "text", "at": Vector2(9.0, 37.5), "text": "IMB", "col": cols.imb})
	(_plots.late as EventPlot).show_items(items)

# THE PLATES

func _build_plate() -> void:
	var c := _columns(1.0)
	head(c[0], "10-inch astrograph", true)
	choice(c[0], "field", [["lmc", "LMC", "The Large Magellanic Cloud"], ["smc", "SMC", "The Small Magellanic Cloud"], ["carina", "Carina", "The Milky Way in Carina"]], func(k): r.act("field", k))
	facts(c[0], [["p_alt", "Altitude"], ["p_x", "Air", "Airmass: how much air the light crosses, 1 overhead"], ["p_sun", "Sun"], ["p_moon", "Moon"], ["p_sky", "Sky, B", "Magnitude of a square arcsecond of sky"], ["p_lim", "Clear sky will be", "Density of the plate between the stars after this exposure"]])
	slider(c[0], "Exposure", "Longer shows fainter stars, until the sky itself blackens the plate", 5.0, 240.0, 5.0, r.minutes, func(v):
		r.minutes = v
		put("p_min", "%d min" % v), "p_min")
	put("p_min", "%d min" % r.minutes)
	var b := Hud.hbox(c[0], 6.0, 4.0, 8.0)
	button(b, "Toggle", "Wait for dark", func(): r.wait_dark(), "Let the clock run to the next time this field is high in a dark sky")
	_vals["b_open"] = button(b, "Primary", "Open the shutter", func():
		if r.shutter.is_empty(): r.open_shutter()
		else: r.close_shutter(), "Expose a plate; it ends by itself")
	_vals["b_dev"] = button(b, "Toggle", "Develop", func(): r.develop(), "Seven minutes in the developer, twenty in all")
	note(c[0], "", "p_state")
	head(c[1], "The emulsion", not wide)
	_plot(c[1], "curve", "Kodak 103a-O", 0.5, "light, photons per µm²", "density").range_x(1.0, 1e5, true).range_y(0.0, 4.2)
	note(c[1], "Blue-sensitive glass, 8 × 10 inches, 10° by 13° of sky. Twice the time gives a little less than twice the effect. The curve and the grain are modelled on typical figures for this emulsion; the focal length is an estimate.")

static func _deg(v: float) -> String:
	return ("−%d°" if v <= -0.5 else "%d°") % absi(roundi(v))

func _sync_plate() -> void:
	set_choice("field", r.field)
	var c := r.conditions
	if c.is_empty(): return
	put("p_alt", _deg(c.alt), HudTheme.ACCENT if c.alt > 25.0 else HudTheme.WARN)
	put("p_x", "%.2f" % c.x)
	put("p_sun", _deg(c.sun), HudTheme.ACCENT if c.sun < -18.0 else HudTheme.WARN)
	put("p_moon", _deg(c.moon) if c.moon > 0.0 else "down")
	put("p_sky", "%.1f" % c.sky_b)
	var p := r.plate_now()
	var open := not r.shutter.is_empty()
	var e := AstroPlate.ZERO / AstroPlate.UM2 * pow(10.0, -0.4 * float(c.sky_b)) * r.minutes * 60.0 * pow(r.minutes / 10.0, AstroPlate.SCHWARZSCHILD - 1.0)
	var d := AstroPlate.density(e)
	put("p_lim", "%.1f, %s" % [d, "clear" if d < 1.3 else "grey" if d < 2.2 else "black"], HudTheme.ACCENT if d < 2.2 else HudTheme.WARN)
	(_vals.b_open as HudButton).set_label("Open the shutter" if not open else "Close the shutter")
	(_vals.b_dev as HudButton).set_enabled(not open and p != null and p.image == null)
	put("p_state", "The shutter is open: %d of %d minutes." % [roundi(p.open_s / 60.0), roundi(r.minutes)] if open else "" if p == null else "%s, %d minutes from %s UTC: %s." % [p.name, roundi(p.open_s / 60.0), r.clock.stamp((p.jd0 - SnData.BURST_JD) * 86400.0, -1), "not yet developed" if p.image == null else "developed"])
	var key := "%.2f" % U.log10(e)
	if _shown.get("curve", "") == key: return
	_shown.curve = key
	var pts := PackedVector2Array()
	for i in 101:
		var x := pow(10.0, i * 0.05)
		pts.append(Vector2(x, AstroPlate.density(x)))
	(_plots.curve as EventPlot).show_items([{"kind": "line", "pts": pts}, {"kind": "points", "pts": PackedVector2Array([Vector2(e, d)]), "col": EventPlot.AMBER, "w": 4.0}, {"kind": "text", "at": Vector2(e, d), "off": Vector2(8, 4), "text": "the sky", "col": EventPlot.AMBER}])

func _build_blink() -> void:
	var c := _columns(1.7)
	head(c[0], "Blink comparator", true)
	var h := AstroPlate.half_size() / 3600.0
	var p := SnSkyPlot.new(h.y / h.x * 0.98 + 0.03)
	p.name = "Plates"
	p.x_label = "degrees west of the centre"
	p.range_x(-h.x, h.x).range_y(-h.y, h.y).set_mode("pick")
	p.picked.connect(func(x, y):
		r.look_at = Vector2(x, y) * 3600.0
		if _comparing(): r.add_comp(r.look_at)
		_draw_blink())
	c[0].add_child(HudStack.m(p, 0.0, 6.0))
	_plots.whole = p
	var b := Hud.hbox(c[0], 6.0, 0.0, 8.0)
	_vals["b_blink"] = button(b, "Toggle", "Blink", func():
		_blink = not _blink
		sync(), "Flip between the two nights")
	_vals["b_a"] = button(b, "Toggle", "Last night", func(): _hold_side(0), "The plate of 23 February, 02 UT")
	_vals["b_b"] = button(b, "Toggle", "Tonight", func(): _hold_side(1), "Your plate")
	var two := Hud.grid(c[1], [1.0, 1.0], 12.0, 0.0) if not wide else null
	var side: Node = Hud.stack(two) if two != null else c[1]
	var l := SnSkyPlot.new(1.0)
	l.name = "Microscope"
	l.pad = [4.0, 4.0, 20.0, 26.0]
	l.range_x(-640.0, 640.0).range_y(-640.0, 640.0).set_mode("pick")
	l.x_label = "arcseconds"
	l.picked.connect(func(x, y):
		r.look_at += Vector2(x, y)
		sync())
	side.add_child(HudStack.m(l, 0.0, 8.0))
	_plots.loupe = l
	var rest: Node = Hud.stack(two) if two != null else c[1]
	button(rest, "Primary" if r.discovery.is_empty() else "Toggle", "This one is new", func(): r.mark_new(), "Say that the star under the crosswire was not there last night")
	note(rest, "", "b_state")
	head(c[1], "How bright")
	var pl := _plot(c[1], "calib", "Image size against magnitude", 0.45, "image diameter (µm)", "B magnitude", 170.0 if wide else -1.0)
	pl.range_x(600.0, 2600.0, true).range_y(8.0, 3.0)
	var b2 := Hud.hbox(c[1], 6.0, 0.0, 6.0)
	button(b2, "Toggle", "Start over", func():
		r.comps.clear()
		r._read(), "Forget the comparison stars")
	button(b2, "Primary", "Take this magnitude", func(): r.take_magnitude(), "Read the new star's magnitude off the line")
	note(c[1], "", "b_mag")
	note(c[0] if wide else c[1], "The bright catalogue stars are real. The fainter ones and the Cloud's glow are drawn from published star counts and brightness; the nebula's wisps are illustrative.")

func _comparing() -> bool:
	return not r.discovery.is_empty()

func _hold_side(k: int) -> void:
	_blink = false
	_side = k
	_draw_blink()
	sync()

func _texture(key: String, im: Image) -> Texture2D:
	if im == null: return null
	if not _tex.has(key) or not is_same(_tex[key][0], im): _tex[key] = [im, ImageTexture.create_from_image(im)]
	return _tex[key][1]

func _draw_blink() -> void:
	var tonight := r.plate_now()
	var both := tonight != null and tonight.image != null and tonight.name == r.archive.name
	var p := r.archive if _side == 0 and (both or tonight == null or tonight.image == null) else tonight if tonight != null and tonight.image != null else r.archive
	var whole: SnSkyPlot = _plots.whole
	var h := AstroPlate.half_size() / 3600.0
	var items := []
	var im := p.image
	if im != null: items.append({"kind": "image", "tex": _texture("whole%d" % (0 if p == r.archive else 1), im), "rect": Rect2(-h.x, -h.y, h.x * 2.0, h.y * 2.0)})
	var look := r.look_at / 3600.0
	items.append({"kind": "points", "pts": PackedVector2Array([look]), "col": EventPlot.RED, "w": 9.0, "open": true})
	if _comparing():
		var near := PackedVector2Array()
		for s: Array in r.plate_now().field():
			if s[2] > 7.0: break
			if s[4]: near.append(Vector2(s[0], s[1]) / 3600.0)
		items.append({"kind": "points", "pts": near, "col": Color(0.1, 0.35, 0.6, 0.8), "w": 6.0, "open": true})
		for q: Array in r.comps:
			items.append({"kind": "text", "at": Vector2(q[2], q[3]) / 3600.0, "off": Vector2(9, 4), "text": "%.1f" % q[1], "col": Color(0.05, 0.2, 0.45), "fs": 9.5})
	whole.title = ""
	items.append({"kind": "text", "at": Vector2(-h.x, h.y), "off": Vector2(8, 16), "text": "Last night, 23 February" if p == r.archive else "Your plate, %s" % r.clock.stamp((p.jd0 - SnData.BURST_JD) * 86400.0, -1).substr(5), "col": Color(0.05, 0.08, 0.12), "fs": 10.0})
	whole.show_items(items)
	var l: SnSkyPlot = _plots.loupe
	var li := []
	if r.loupes.size() == 2:
		var li_im: Image = r.loupes[0] if p == r.archive else r.loupes[1]
		if li_im != null: li.append({"kind": "image", "tex": _texture("loupe%d" % (0 if p == r.archive else 1), li_im), "rect": Rect2(-640, -640, 1280, 1280)})
	li.append({"kind": "line", "pts": PackedVector2Array([Vector2(-640, 0), Vector2(-150, 0)]), "col": Color(EventPlot.RED, 0.7), "w": 1.0})
	li.append({"kind": "line", "pts": PackedVector2Array([Vector2(150, 0), Vector2(640, 0)]), "col": Color(EventPlot.RED, 0.7), "w": 1.0})
	li.append({"kind": "line", "pts": PackedVector2Array([Vector2(0, -640), Vector2(0, -150)]), "col": Color(EventPlot.RED, 0.7), "w": 1.0})
	li.append({"kind": "line", "pts": PackedVector2Array([Vector2(0, 150), Vector2(0, 640)]), "col": Color(EventPlot.RED, 0.7), "w": 1.0})
	l.title = ""
	l.show_items(li)

func _sync_blink() -> void:
	(_vals.b_blink as HudButton).set_active(_blink)
	(_vals.b_a as HudButton).set_active(not _blink and _side == 0)
	(_vals.b_b as HudButton).set_active(not _blink and _side == 1)
	var p := r.plate_now()
	var state := "Expose and develop a plate first; this is last night's." if p == null or p.image == null else "Click the plate to put a star under the microscope."
	if not r.discovery.is_empty(): state = "Found: %d µm across tonight, %s. Now click ringed catalogue stars to compare." % [roundi(r.discovery.um), "nothing measurable there last night" if r.discovery.then.is_empty() else "%d µm last night" % roundi(r.discovery.then[0])]
	put("b_state", state)
	var key := str([r.comps.size(), r.reading, r.discovery.size(), r.look_at, r.loupe_at, p != null and p.image != null, r.archive.image != null])
	if _shown.get("blink", "") == key: return
	_shown.blink = key
	_draw_blink()
	var pts := PackedVector2Array()
	for q: Array in r.comps: pts.append(Vector2(q[0], q[1]))
	var items := [{"kind": "points", "pts": pts, "w": 3.0}]
	var words := ""
	if not r.discovery.is_empty(): words = "%d comparison stars. Three or more, on both sides in size, make a line." % r.comps.size()
	if not r.reading.is_empty():
		var line := PackedVector2Array()
		for i in 21:
			var x := 600.0 * pow(2600.0 / 600.0, i / 20.0)
			line.append(Vector2(x, float(r.reading.a) + float(r.reading.k) * U.log10(x / float(r.reading.um))))
		items.append({"kind": "line", "pts": line})
		items.append({"kind": "points", "pts": PackedVector2Array([Vector2(r.reading.um, r.reading.b)]), "err": PackedFloat32Array([r.reading.sigma]), "col": EventPlot.AMBER, "w": 4.0})
		words = "The line puts the new star at B = %.2f ± %.2f." % [r.reading.b, r.reading.sigma]
	put("b_mag", words)
	(_plots.calib as EventPlot).show_items(items)

# THE LIGHT CURVE

func _build_light() -> void:
	var c := _columns(1.6)
	head(c[0], "Photometry", true)
	var p := _plot(c[0], "light", "V (white) and B (blue)", 0.62 if not wide else 0.88, "days since the neutrinos", "magnitude").set_mode("select")
	p.selected.connect(func(a, b): r.set_tail(a, b))
	head(c[1], "Observing plan", wide)
	choice(c[1], "plan", [[0, "Off", "No photometry"], [1, "Nightly", "Every clear night"], [3, "Every 3rd", "Every third night"], [7, "Weekly", "Once a week"]], func(n): r.set_plan(n))
	facts(c[1], [["l_n", "Nights measured"], ["l_lost", "Lost to cloud"], ["l_now", "Last V"], ["l_bv", "B − V"]])
	var b := Hud.hbox(c[1], 6.0, 0.0, 8.0)
	button(b, "Toggle", "Measure the maximum", func(): r.take_peak(), "A parabola through the brightest month")
	head(c[1], "The fading tail")
	facts(c[1], [["l_win", "Chosen days"], ["l_rms", "Scatter about the line"], ["l_half", "Halves every", "Cobalt-56 halves every 77.2 days. V is one colour and not all the light, so its own slope comes to 77 to 79 days by the months chosen"], ["l_ni", "Nickel made", "The tail's light is the decay of cobalt-56, which came from nickel-56; its brightness says how much there was"]])
	button(c[1], "Primary", "Take this half-life", func(): r.take_tail(), "Keep the line through the chosen days")
	HudStack.m(note(c[1], "Drag across the part that falls in a straight line. The points scatter about the published light curve by a night's real errors. Weather is drawn from each month's usual share of clear nights."), 10.0, 6.0)

func _sync_light() -> void:
	set_choice("plan", r.survey.every)
	put("l_n", str(r.survey.points.size()))
	put("l_lost", str(r.survey.lost))
	var pts: Array = r.survey.points
	if not pts.is_empty():
		put("l_now", "%.2f" % pts[-1][1])
		put("l_bv", "%.2f" % (pts[-1][3] - pts[-1][1]))
	var t := r.tail
	put("l_win", "%d to %d" % [roundi(t.from), roundi(t.to)] if not t.is_empty() else "—")
	put("l_rms", "%.3f mag" % t.rms if not t.is_empty() else "—", HudTheme.ACCENT if t.is_empty() or t.chi < 2.5 else HudTheme.WARN)
	put("l_half", "%.1f ± %.1f d" % [t.half, t.sigma] if t.has("half") else "—")
	put("l_ni", "%.3f M☉" % t.nickel if t.has("nickel") else "—")
	var key := str([pts.size(), t])
	if _shown.get("light", "") == key: return
	_shown.light = key
	var v := PackedVector2Array(); var bb := PackedVector2Array()
	var lo := 2.4
	var hi := 5.5
	for q: Array in pts:
		v.append(Vector2(q[0], q[1])); bb.append(Vector2(q[0], q[3]))
		hi = maxf(hi, q[3] + 0.4)
	var p: EventPlot = _plots.light
	p.range_x(0.0, maxf(pts[-1][0] * 1.04, 30.0) if not pts.is_empty() else 30.0).range_y(hi, lo)
	var items := [{"kind": "points", "pts": bb, "col": EventPlot.BLUE, "w": 1.7}, {"kind": "points", "pts": v, "col": Color(0.95, 0.96, 1.0), "w": 1.7}]
	if t.has("slope"):
		items.append({"kind": "line", "pts": PackedVector2Array([Vector2(t.from, t.m0 + t.slope * (t.from - t.mid)), Vector2(t.to, t.m0 + t.slope * (t.to - t.mid))]), "col": EventPlot.AMBER, "w": 2.0})
	p.show_items(items)

# THE RING

func _build_ring() -> void:
	var c := _columns(1.0)
	head(c[0], "When it lit up · IUE", true)
	_plot(c[0], "iue", "Ultraviolet lines of the ring", 0.55, "days since the neutrinos", "flux").range_x(0.0, 800.0).range_y(-0.8, 9.0)
	button(c[0], "Primary", "Fit the two dates", func(): r.fit_ring(), "The day its near side lit up and the day its far side did")
	HudStack.m(facts(c[0], [["r_1", "Near side"], ["r_2", "Far side"], ["r_r", "Radius"], ["r_i", "Tilt"]]), 12.0, 6.0)
	note(c[0], "The flash reached the whole ring at once, 240 days after it left the star. We see the near side of a tilted ring first and the far side last. The fluxes are made from the ring's published size and tilt, with an assumed fading.")
	head(c[1], "How big it looks · Hubble", wide)
	var p := SnSkyPlot.new(1.0 if not wide else 0.94)
	p.title = "Faint Object Camera, [O III]"
	p.x_label = "arcseconds west"
	p.range_x(-1.79, 1.79).range_y(-1.79, 1.79).set_mode("pick")
	p.picked.connect(func(x, y): r.ring_click(Vector2(x, y)))
	c[1].add_child(HudStack.m(p, 0.0, 8.0))
	_plots.foc = p
	var b := Hud.hbox(c[1], 6.0, 0.0, 8.0)
	button(b, "Toggle", "Start over", func():
		r.ring_pts = PackedVector2Array()
		r.oval = {}
		sync(), "Forget the clicked places")
	button(b, "Primary", "Trace it all round", func(): r.trace_ring(), "Follow the bright ridge from your ellipse")
	facts(c[1], [["r_a", "Half its length"], ["r_b", "Half its width"], ["r_t", "Tilt from its shape"], ["r_d", "Distance"]])
	note(c[1], "", "r_note")

func _sync_ring() -> void:
	var key := str([r.survey.iue.size(), r.ring.get("t1", 0.0), r.ring_pts, r.survey.hubble.has("e")])
	if _shown.get("ring", "") == key: return
	_shown.ring = key
	var pts := PackedVector2Array(); var err := PackedFloat32Array()
	for q: Array in r.survey.iue:
		pts.append(Vector2(q[0], q[1])); err.append(q[2])
	var items := [{"kind": "points", "pts": pts, "err": err, "w": 2.4}]
	var g := r.ring
	if not g.is_empty():
		var line := PackedVector2Array()
		for i in 161: line.append(Vector2(i * 5.0, SnSurvey.ring_flux(i * 5.0, g.t1, g.t2, g.fade) * g.amp))
		items.append({"kind": "line", "pts": line, "col": EventPlot.AMBER})
		items.append({"kind": "vline", "at": g.t1, "col": Color(EventPlot.AMBER, 0.5), "label": "near side", "row": 1})
		items.append({"kind": "vline", "at": g.t2, "col": Color(EventPlot.AMBER, 0.5), "label": "far side", "row": 1})
		put("r_1", "day %d ± %d" % [roundi(g.t1), roundi(g.s1)])
		put("r_2", "day %d ± %d" % [roundi(g.t2), roundi(g.s2)])
		put("r_r", "%d ± %d light days" % [roundi(g.radius), roundi(g.radius_s)])
		put("r_i", "%d ± %d°" % [roundi(g.tilt), roundi(g.tilt_s)])
	(_plots.iue as EventPlot).show_items(items)
	var foc := []
	var im: Image = r.survey.hubble.get("image")
	if im != null: foc.append({"kind": "image", "tex": _texture("foc", im), "rect": Rect2(-1.792, -1.792, 3.584, 3.584)})
	else: foc.append({"kind": "text", "at": Vector2(0, 0), "text": "Hubble takes this picture on 23–24 August 1990", "align": 1, "col": HudTheme.TEXT_DIM})
	foc.append({"kind": "points", "pts": r.ring_pts, "col": EventPlot.RED, "w": 2.6})
	var e := r.oval
	if not e.is_empty():
		var line := PackedVector2Array()
		for k in 73:
			var a := k / 72.0 * TAU
			line.append((e.axis as Vector2) * cos(a) * float(e.a) + (e.axis as Vector2).orthogonal() * sin(a) * float(e.b))
		foc.append({"kind": "line", "pts": line, "col": Color(EventPlot.AMBER, 0.8)})
		put("r_a", "%.3f ± %.3f″" % [e.a, e.a_s])
		put("r_b", "%.3f″" % e.b)
		put("r_t", "%d°" % roundi(e.tilt))
	else:
		for k in ["r_a", "r_b", "r_t"]: put(k, "—")
	put("r_d", "%.1f ± %.1f kpc" % [r.measured.distance.value, r.measured.distance.sigma] if r.measured.has("distance") else "—")
	put("r_note", "Click five or more places on the ring; each click finds the bright ridge near it. Radius in light days over radius on the sky gives the distance, with nothing else to calibrate. The picture is simulated from the published ring, the stars beside it and the flawed mirror's blur." if im != null else "")
	(_plots.foc as EventPlot).show_items(foc)
