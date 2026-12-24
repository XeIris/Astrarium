class_name Eclipse1919Console
extends EventConsole

# The two camps of 29 May 1919: a camera and its programme, the plates, the microscope over a plate and its
# partner, and what the stars' shifts say.

const PAGES := [["shoot", "Expose", "A camera and what it does in totality"], ["plates", "Plates", "What came out of the developer"], ["measure", "Measure", "Two plates of the same stars under one microscope"], ["fit", "Weigh", "How far gravity bent the light"]]

var r: Eclipse1919Run:
	get: return run as Eclipse1919Run
var _page := ""
var _cam := ""
var _src := false
var _have := []
var _plots := {}
var _shown := {}
var _tex := {}

func build() -> void:
	_plots.clear()
	_shown.clear()
	_tex.clear()
	_cam = r.cam
	_have = _there()
	_src = r.view == "source"
	if _src:
		_page = "source"
		_build_source()
		return
	_page = r.page
	HudStack.m(choice(self, "page", PAGES, func(p):
		r.page = p
		r.events.deck.mount_console()), 0.0, 10.0)
	set_choice("page", _page)
	if r.cameras().size() > 1:
		choice(self, "cam", r.cameras().map(func(c): return [c, EclData.CAMERAS[c].name, EclData.CAMERAS[c].note]), func(c):
			r.cam = c
			r.events.deck.mount_console())
		set_choice("cam", r.cam)
	call("_build_" + _page)

func _columns(left := 1.25) -> Array:
	if not wide: return [self, self]
	var g := Hud.grid(self, [left, 1.0], 26.0, 0.0)
	return [Hud.stack(g), Hud.stack(g)]

func _plot(parent: Node, key: String, title: String, asp: float, xl: String, yl: String) -> EventPlot:
	var p := EventPlot.new(asp)
	p.title = title
	p.x_label = xl
	p.y_label = yl
	parent.add_child(HudStack.m(p, 0.0, 10.0))
	_plots[key] = p
	return p

func sync() -> void:
	if r == null: return
	if (r.view == "source") != _src or not _src and (r.page != _page or r.cam != _cam or r.page != "shoot" and _there() != _have):
		r.events.deck.mount_console()
		return
	call("_sync_" + _page)

## What the pages past the first wait for: plates developed, and plates to lay them against.
func _there() -> Array:
	return [r.plate_now() != null, not r.others[r.cam].is_empty()]

# THE BENT LIGHT

func _build_source() -> void:
	head(self, "The light of the Hyades", true)
	note(self, "Light from thirteen stars passes the Sun on its way to Earth. The Sun's gravity turns each ray toward it, so each star seems to stand farther out than it does.")
	head(self, "Gravity")
	choice(self, "law", [["einstein", "Einstein", "Curved time and curved space: 1.75″ at the Sun's edge"], ["newton", "Newton", "Curved time alone, as if light fell like a stone: 0.87″"], ["none", "None", "Straight lines"]], func(k): r.act("zoom", k))
	slider(self, "Bending, times", "The real angle is about a millionth of a turn: far too small to see at one times", 0.0, 4.0, 0.05, 3.4, func(v):
		r.act("zoom", "times:%f" % v), "x_times")
	facts(self, [["x_star", "Closest star"], ["x_r", "Its light passes"], ["x_d", "It is turned by"], ["x_t", "Light crosses the Sun's width in"]], 1)
	choice(self, "seen", [["side", "From the side", "The rays passing the Sun"], ["earth", "From Earth", "The stars' places, seen and true"]], func(k): r.act("zoom", k))
	note(self, "The Sun and the rays' distances from it are to one scale; the stars and the Earth are far beyond the frame.")

func _sync_source() -> void:
	var v := r.events.view as EclSourceView
	if v == null: return
	set_choice("law", v.law)
	set_choice("seen", v.from)
	put("x_times", "%s×" % EventClock._round(v.factor()))
	put("x_star", v.nearest.name)
	put("x_r", "%.2f Sun radii from its centre" % v.nearest.r)
	put("x_d", "%.2f″" % (EclData.EINSTEIN * v.strength() / v.nearest.r))
	put("x_t", "4.6 s")

# THE CAMERA

func _build_shoot() -> void:
	var c := _columns(1.0)
	var spec: Dictionary = EclData.CAMERAS[r.cam]
	if r.cameras().size() < 2: head(c[0], spec.name, true)
	note(c[0], "%s. %d × %d cm plates, %s to the millimetre." % [spec.note, roundi(spec.w / 10.0), roundi(spec.h / 10.0), "%d″" % roundi(206.264806 / spec.f)])
	facts(c[0], [["s_alt", "Sun's altitude"], ["s_left", "Sun left"], ["s_cloud", "Through the cloud", "How much of the light the cloud lets by"], ["s_when", "Totality"]])
	_plot(c[0], "plan", "", 0.42, "seconds from the start of totality", "light through").range_y(0.0, 1.0)
	slider(c[0], "Exposure", "Longer shows fainter stars and blackens the plate farther from the Sun", 1.0, 60.0, 1.0, r.roll().secs, func(v):
		r.roll().secs = v
		put("s_secs", "%d s" % v), "s_secs")
	put("s_secs", "%d s" % r.roll().secs)
	_vals["b_open"] = button(c[0], "Primary", "Open the shutter", func(): r.expose(), "Expose now for that long; the programme makes way")
	HudStack.m(note(c[0], "", "s_state"), 0.0, 8.0)
	head(c[1], "Programme", not wide)
	var b := Hud.hbox(c[1], 6.0, 0.0, 8.0)
	button(b, "Toggle", "Theirs", func(): r.set_plan("theirs"), "The exposures of 1919, by the second where the paper gives them")
	button(b, "Toggle", "Fill it evenly", func(): r.set_plan("even"), "One after another at the length chosen, for all of totality")
	button(b, "Toggle", "Clear", func(): r.set_plan("none"), "Nothing by itself")
	if r.cam == "sobral":
		_vals["b_shade"] = button(c[1], "Toggle", "Keep the mirror in the shade", func(): r.shade(), "Cover the mirror until totality, so that the Sun does not warm it out of shape. They did not")
		note(c[1], "The morning Sun warmed this camera's mirror, and its stars came out blurred. How fast a mirror warps is our guess; that it did is in the paper.")
	elif r.cam == "principe":
		note(c[1], "It rained that morning. The cloud is drawn afresh each run, thinning somewhere in the second half as it did in 1919: long plates for the thick of it, short ones if it clears.")
	else:
		note(c[1], "Brought along as a spare. Its long focus spreads the stars wide on the glass, so a tenth of an arcsecond is easier to see.")

func _sync_shoot() -> void:
	var c: Dictionary = r.contacts[r.station]
	var t := r.clock.t
	var p: Dictionary = EclData.PLACES[r.station]
	if absf(t - float(_shown.get("at", -INF))) > 5.0 or t > float(c.c2) - 60.0 and t < float(c.c3) + 60.0 and absf(t - float(_shown.get("at", -INF))) > 0.4:
		_shown.at = t
		var up := -1.0
		var left := 1.0
		if t < float(c.c4) + 3600.0:
			up = rad_to_deg(r.ecl.seen(r.ecl.place(p.lat, p.lon, p.h), EarthFrame.tt_of_civil(r.clock.jd())).alt)
			left = r.sunlight(r.station, t) if t > float(c.c1) and t < float(c.c4) else 1.0
		put("s_alt", "%d°" % roundi(up) if up > 0.0 else "—")
		put("s_left", "none" if left <= 0.0 else "%.1f %%" % (left * 100.0) if left < 0.1 else "%d %%" % roundi(left * 100.0))
		var cl := r.through_cloud(r.station, t)
		put("s_cloud", "%d %%" % roundi(cl * 100.0), HudTheme.ACCENT if cl > 0.5 else HudTheme.WARN)
	put("s_when", "in %s" % EventClock.offset_text(float(c.c2) - t).substr(2) if t < float(c.c2) else "%d s left" % roundi(float(c.c3) - t) if t < float(c.c3) else "over")
	var roll := r.roll()
	var open: bool = not roll.shut.is_empty()
	(_vals.b_open as HudButton).set_label("Close the shutter" if open else "Open the shutter")
	(_vals.b_open as HudButton).set_enabled(t < float(c.c4))
	put("s_state", "Exposing: %d of %d s." % [int(t - float(roll.shut.from)), roundi(float(roll.shut.until) - float(roll.shut.from))] if open else "Changing the plate: %d s." % ceili(float(roll.free) - t) if t < float(roll.free) else "%d plates taken, %d to come." % [roll.plates.size(), roll.plan.size()])
	if _vals.has("b_shade"): (_vals.b_shade as HudButton).set_active(r.shaded)
	var span: float = float(c.c3) - float(c.c2)
	var items := [{"kind": "vspan", "from": 0.0, "to": span, "col": Color(EventPlot.BLUE, 0.07)}]
	for e: Array in roll.plan: items.append({"kind": "vspan", "from": e[0] - c.c2, "to": e[0] + e[1] - c.c2, "col": Color(1, 1, 1, 0.13)})
	for q: EclPlate in roll.plates:
		var m := (q.jd - r.clock.day) * 86400.0 - r.clock.sec - float(c.c2)
		items.append({"kind": "vspan", "from": m - q.secs * 0.5, "to": m + q.secs * 0.5, "col": Color(EventPlot.AMBER, 0.45)})
	if open: items.append({"kind": "vspan", "from": float(roll.shut.from) - c.c2, "to": minf(t, roll.shut.until) - c.c2, "col": Color(EventPlot.GREEN, 0.6)})
	var line := PackedVector2Array()
	var x := -40.0
	while x <= minf(t - float(c.c2), span + 20.0):
		line.append(Vector2(x, r.through_cloud(r.station, x + float(c.c2))))
		x += 2.0
	if line.size() > 1: items.append({"kind": "line", "pts": line})
	if t < float(c.c3) + 20.0: items.append({"kind": "vline", "at": t - float(c.c2), "col": Color.WHITE})
	(_plots.plan as EventPlot).range_x(-40.0, span + 20.0).show_items(items)

# THE PLATES

func _nothing(parent: Node) -> bool:
	if r.plate_now() != null: return false
	var dark := r.clock.t < Eclipse1919Run.DARKROOM
	note(parent, "The plates wait in their holders. They are developed after dark." if dark else "This camera took no plates.")
	if dark: button(parent, "Primary", "Go on to the darkroom", func(): r.act("to", "darkroom"), "Let the clock run to that night; the other camp's programme runs too")
	_page = r.page
	return true

func _strip(parent: Node) -> void:
	var g := Hud.grid(parent, [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0], 4.0, 4.0, 0.0, 8.0)
	var row := {}
	for i in r.developed().size():
		var p: EclPlate = r.developed()[i]
		row[i] = button(g, "Toggle", p.label, func():
			r.plate_at[r.cam] = i
			_shown.clear()
			sync(), "%d s, %d stars" % [roundi(p.secs), p.stars.filter(func(s): return s.seen).size()])
		HudStack.m(row[i], 0.0, 0.0)
	_vals["choice:plate"] = row

func _sky_plot(parent: Node, key: String, p: EclPlate) -> EventPlot:
	var h := p.half_size() / 60.0
	var w := _plot(parent, key, "", h.y / h.x * 0.95 + 0.04, "arcminutes east of the middle", "")
	return w.range_x(h.x, -h.x).range_y(-h.y, h.y).set_mode("pick")

func _build_plates() -> void:
	if _nothing(self): return
	_strip(self)
	var c := _columns(1.3)
	var w := _sky_plot(c[0], "whole", r.plate_now())
	w.picked.connect(func(x, y): _take_star(Vector2(x, y) * 60.0))
	if wide: head(c[1], "This plate", true)
	facts(c[1], [["p_t", "Opened for"], ["p_when", "At"], ["p_c", "Through the cloud"], ["p_n", "Stars on it"]])
	note(c[1], "", "p_words")
	note(c[1], "Black is light. The corona blackens the middle; a star shows where it stands clear of that. The glass is blue-sensitive; its curve and grain are modelled.")

func _sync_plates() -> void:
	var p := r.plate_now()
	if p == null or not _plots.has("whole"): return
	set_choice("plate", r.developed().find(p))
	var seen := p.stars.filter(func(s): return s.seen)
	put("p_t", "%.0f s" % p.secs)
	put("p_when", r.clock.stamp((p.jd - r.clock.day) * 86400.0 - r.clock.sec, 0).substr(11))
	put("p_c", "%d %%" % roundi(p.clear * 100.0), HudTheme.ACCENT if p.clear > 0.5 else HudTheme.WARN)
	put("p_n", str(seen.size()), HudTheme.ACCENT if seen.size() > 4 else HudTheme.WARN)
	put("p_words", "Direct sunlight got in and fogged it." if p.leak > 1e-4 * p.light else "Too few stars to solve for a camera and for gravity: that takes four at least, and more to be sure." if seen.size() < 5 else "")
	_draw_sky(_plots.whole, p, true)

func _draw_sky(w: EventPlot, p: EclPlate, names: bool) -> void:
	var key := str([p.label, p.image != null, r.star_at, r.dropped[r.cam].hash()])
	if _shown.get("sky") == key: return
	_shown.sky = key
	var h := p.half_size() / 60.0
	var items := []
	if p.image != null:
		if _tex.get("of") != p:
			_tex.of = p
			_tex.whole = ImageTexture.create_from_image(p.image)
		items.append({"kind": "image", "tex": _tex.whole, "rect": Rect2(-h, h * 2.0)})
	else: items.append({"kind": "text", "at": Vector2.ZERO, "text": "in the developer…", "align": 1})
	for s: Dictionary in p.stars:
		if not s.seen: continue
		var at := Vector2(s.x, s.y) / 60.0
		var col := Color(0.1, 0.35, 0.75) if s.i != r.star_at else Color(0.85, 0.25, 0.1)
		items.append({"kind": "points", "pts": PackedVector2Array([at]), "w": 7.0, "open": true, "col": col})
		if names: items.append({"kind": "text", "at": at, "off": Vector2(10, 3), "text": s.name if s.name != "" else "no name", "col": col, "fs": 8.0})
	w.show_items(items)

func _take_star(at: Vector2) -> void:
	var p := r.plate_now()
	var best := 400.0
	for s: Dictionary in p.stars:
		var d := Vector2(s.x, s.y).distance_to(at)
		if s.seen and d < best:
			best = d
			r.star_at = s.i
	_shown.clear()
	sync()

# UNDER THE MICROSCOPE

func _build_measure() -> void:
	if _nothing(self): return
	if r.others[r.cam].is_empty():
		note(self, "A star's place beside the Sun means nothing alone. It has to be set against its place when the Sun is elsewhere, and from Sobral the Hyades stand clear of the dawn only in July.")
		button(self, "Primary", "Go on to July", func(): r.act("to", "july"), "Crommelin and Davidson came back for this, 10 to 18 July")
		return
	_strip(self)
	var c := _columns(1.15)
	var g := Hud.grid(c[0], [1.0, 1.0], 8.0, 0.0, 0.0, 4.0)
	for side: Array in [["e", "Beside the Sun"], ["c", "Without it"]]:
		var w := EventPlot.new(1.0)
		w.title = side[1]
		w.pad = [6.0, 6.0, 20.0, 26.0]
		w.x_label = "″"
		var h := EclPlate.LOUPE * 0.5
		w.range_x(h, -h).range_y(-h, h).set_mode("pick")
		w.picked.connect(func(x, y): _wire(side[0], Vector2(x, y)))
		g.add_child(w)
		_plots["loupe_" + side[0]] = w
	note(c[0], "Click the middle of the star on each plate to set the wire there.", "m_words")
	var w := _sky_plot(c[0], "whole", r.plate_now())
	w.picked.connect(func(x, y): _take_star(Vector2(x, y) * 60.0))
	head(c[1], "Readings", not wide)
	facts(c[1], [["m_star", "Star"], ["m_b", "Magnitude, blue"], ["m_r", "From the Sun"], ["m_dx", "Moved east"], ["m_dy", "Moved north"], ["m_n", "Stars read here"]])
	button(c[1], "Toggle", "Measure this plate", func(): r.measure_plate(), "Every star on it, by a careful hand")
	button(c[1], "Primary", "Measure every plate", func(): r.measure_all(), "All the stars on all of this camera's plates")
	note(c[1], "", "m_state")
	note(c[1], "A shift mixes the camera's own turn and stretch with gravity's. The air's lift and the Earth's motion are worked out and already taken off.")

func _star(p: EclPlate) -> Dictionary:
	for s: Dictionary in p.stars:
		if s.i == r.star_at: return s
	return {}

func _wire(side: String, at: Vector2) -> void:
	var o := r.other_of(r.cam, r.plate_at[r.cam])
	# July may have brought this plate another partner since the picture clicked on was drawn.
	if side == "c" and o != _shown.get("against"):
		sync()
		return
	var s := _star(r.plate_now() if side == "e" else o)
	if s.is_empty(): return
	r.set_wire(r.star_at, side, _about(s) + at)
	_shown.clear()
	sync()

## Where the loupe is centred for a star: near it, but not on it, so its middle has to be found.
func _about(s: Dictionary) -> Vector2:
	return Vector2(s.x, s.y).snapped(Vector2(12.0, 12.0))

func _sync_measure() -> void:
	var p := r.plate_now()
	if p == null or not _plots.has("loupe_e"): return
	var n := r.developed().find(p)
	set_choice("plate", n)
	var pairs := r.pairs(r.cam, n)
	if not pairs.any(func(q): return q[0].i == r.star_at): r.star_at = pairs[0][0].i if not pairs.is_empty() else -1
	put("m_state", r.busy.capitalize() + "…" if r.busy != "" else "")
	_draw_sky(_plots.whole, p, false)
	var got: Dictionary = r.readings[r.cam].get(n, {})
	put("m_n", "%d of %d" % [got.values().filter(func(g): return g.has("e") and g.has("c")).size(), pairs.size()])
	var o := r.other_of(r.cam, n)
	var key := str([n, r.star_at, got.hash()])
	if _shown.get("loupe") == key and _shown.get("against") == o: return
	_shown.loupe = key
	_shown.against = o
	var mine: Dictionary = got.get(r.star_at, {})
	for side: String in ["e", "c"]:
		var plate := p if side == "e" else o
		var s := _star(plate)
		var w: EventPlot = _plots["loupe_" + side]
		if s.is_empty():
			w.show_items([{"kind": "text", "at": Vector2.ZERO, "text": "no star in common", "align": 1}])
			continue
		var at := _about(s)
		var h := EclPlate.LOUPE * 0.5
		var items := [{"kind": "image", "tex": ImageTexture.create_from_image(plate.loupe(at)), "rect": Rect2(-h, -h, 2.0 * h, 2.0 * h)}]
		if mine.has(side):
			var q: Vector2 = mine[side] - at
			items.append({"kind": "vline", "at": q.x, "col": Color(0.8, 0.15, 0.05, 0.9)})
			items.append({"kind": "hline", "at": q.y, "col": Color(0.8, 0.15, 0.05, 0.9)})
		w.show_items(items)
	var s := _star(p)
	if s.is_empty(): return
	put("m_star", s.name if s.name != "" else "no name")
	put("m_b", "%.1f" % s.b)
	put("m_r", "%.2f Sun radii" % (Vector2(s.x, s.y).distance_to(p.sun) / p.rs))
	var both: bool = mine.has("e") and mine.has("c")
	put("m_dx", "%+.2f″" % (mine.e.x - mine.c.x) if both else "—")
	put("m_dy", "%+.2f″" % (mine.e.y - mine.c.y) if both else "—")

# WHAT IT SAYS

func _build_fit() -> void:
	if _nothing(self): return
	var c := _columns(1.35)
	var p := _plot(c[0], "bend", "", 0.66, "Sun radii from its centre", "moved out from the Sun, arcseconds")
	p.range_x(1.0, 7.0).set_mode("pick")
	p.picked.connect(func(x, y): _drop_star(Vector2(x, y)))
	note(c[0], "Click a star to leave it out. Its shift is its mean over the plates, after each plate's camera is taken off.")
	if wide: head(c[1], "At the Sun's edge", true)
	_vals["f_a"] = HudStack.m(Hud.label(c[1], "—", BIG), 2.0, 2.0)
	note(c[1], "", "f_words")
	_plot(c[1], "plates", "Plate by plate", 0.42, "plate", "″ at the edge").set_mode("pick").picked.connect(func(x, _y):
		var f: Array = r.sums.get(r.cam, {}).get("fits", [])
		var i := roundi(x) - 1
		if i >= 0 and i < r.developed().size() and (r.readings[r.cam].has(i)): r.toggle_drop("p%d" % i))
	choice(c[1], "scale", [[false, "Solve for the scale", "Let the stars say how much the camera stretched"], [true, "Hold it", "From plates of another field taken on Príncipe" if r.cam == "principe" else "Assume the camera did not change between May and July. Nobody measured that here, so the error grows"]], func(v): r.hold_scale(v))
	button(c[1], "Toggle", "Put everything back", func():
		r.dropped[r.cam].clear()
		r.reduce(r.cam), "Every star and every plate counts again")
	button(c[1], "Primary", "Take this as the result", func(): r.report(), "It goes beside the published one")
	note(c[1], "For each plate: a shift, a turn and a stretch for the camera, six numbers, and one for gravity, falling as 1 over the distance. The error is what the plates' scatter gives, and the held scale's own if it is held; any other fault they all share is not in it.")
	if r.bent(r.cam): note(c[1], "These stars are blurred: the Sun warmed the mirror out of shape, and it moved them alike on every plate. The error above cannot show that, so this camera is left out when your plates are put together.")

func _drop_star(at: Vector2) -> void:
	var w: EventPlot = _plots.bend
	var best := 22.0
	var hit := -1
	for q: Dictionary in r.sums.get(r.cam, {}).get("points", []):
		var d := w.to_px(Vector2(q.r, q.d)).distance_to(w.to_px(at))
		if d < best:
			best = d
			hit = q.i
	if hit >= 0: r.toggle_drop("s%d" % hit)

func _sync_fit() -> void:
	if not _plots.has("bend"): return
	set_choice("scale", r.held[r.cam])
	var s: Dictionary = r.sums.get(r.cam, {})
	var m: Dictionary = s.get("mean", {})
	if m.is_empty():
		put("f_a", "—")
		put("f_words", "Nothing measured yet: set the wires first, or have every plate measured." if r.readings[r.cam].is_empty() else "Not enough stars in common on any plate to solve it.")
	else:
		put("f_a", "%.2f″ ± %.2f″" % [m.alpha, m.sigma])
		put("f_words", "That is %s." % Eclipse1919Run.verdict(m.alpha, m.sigma))
	if is_same(_shown.get("fit"), s): return
	_shown.fit = s
	var items := []
	for law: Array in [[EclData.EINSTEIN, "Einstein", EventPlot.GREEN], [EclData.NEWTON, "Newton", EventPlot.VIOLET]]:
		items.append({"kind": "line", "pts": _curve(law[0]), "col": law[2]})
		items.append({"kind": "text", "at": Vector2(1.25, law[0] / 1.25), "clear": true, "text": law[1], "col": law[2]})
	items.append({"kind": "hline", "at": 0.0, "col": Color(1, 1, 1, 0.25)})
	if not m.is_empty(): items.append({"kind": "line", "pts": _curve(m.alpha), "col": EventPlot.AMBER, "w": 2.0})
	var pts := PackedVector2Array()
	var err := PackedFloat32Array()
	for q: Dictionary in s.get("points", []):
		pts.append(Vector2(q.r, q.d))
		err.append(q.e)
		items.append({"kind": "text", "at": Vector2(q.r, q.d), "clear": true, "text": EclPlate.name_of(q.i), "col": HudTheme.TEXT_DIM, "fs": 8.0})
	items.append({"kind": "points", "pts": pts, "err": err, "col": Color.WHITE, "w": 3.2})
	# Every star in the frame, however far off its plates put it.
	var low := -0.3
	var high := maxf(1.85, float(m.get("alpha", 0.0)) + 0.1)
	for i in pts.size():
		low = minf(low, pts[i].y - err[i] - 0.1)
		high = maxf(high, pts[i].y + err[i] + 0.1)
	(_plots.bend as EventPlot).range_y(low, high).show_items(items)
	var a := PackedVector2Array()
	var ae := PackedFloat32Array()
	for f: Dictionary in s.get("fits", []):
		a.append(Vector2(f.plate + 1, f.alpha))
		ae.append(f.sigma)
	var out := PackedVector2Array()
	for k: String in r.dropped[r.cam]:
		if k.begins_with("p"): out.append(Vector2(int(k.substr(1)) + 1, EclData.EINSTEIN))
	(_plots.plates as EventPlot).range_x(0.3, r.developed().size() + 0.7).range_y(-1.0, 4.5).show_items([
		{"kind": "hline", "at": EclData.EINSTEIN, "col": Color(EventPlot.GREEN, 0.7)}, {"kind": "hline", "at": EclData.NEWTON, "col": Color(EventPlot.VIOLET, 0.7)},
		{"kind": "points", "pts": a, "err": ae, "col": Color.WHITE, "w": 3.0}, {"kind": "points", "pts": out, "col": Color(1, 1, 1, 0.3), "w": 4.0, "open": true}])

static func _curve(a: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 61: out.append(Vector2(1.0 + i * 0.1, a / (1.0 + i * 0.1)))
	return out
