class_name Sl9Console
extends EventConsole

# The consoles of the Shoemaker–Levy 9 week: Hubble's plan, frames, plumes and rings, and
# Galileo's recorder and flashes (Sl9GalileoPages).

const HUBBLE := [["plan", "Plan", "Which orbits to use, on what"], ["frames", "Frames", "Every exposure, and the camera by hand"], ["plume", "Plume", "How high it rose, how fast, and when the fragment struck"], ["ring", "Ring", "Where the site is and how fast its ring spreads"]]
const GALILEO := [["record", "Record", "When the tape runs"], ["flash", "Flash", "What came home of it"]]
const LOOKS := [["disc", "Disc", "The planet as the camera saw it"], ["limb", "Limb", "Stretched for faint light beyond the edge"], ["flat", "Contrast", "The broad shading divided out, for thin markings"]]
const H0 := Sl9Data.EPOCH_S / 3600.0
const LANE := Color(0.42, 0.62, 0.95, 0.42)

var r: Sl9Run:
	get: return run as Sl9Run
var _page := ""
var _plots := {}
var _tex := {}
var _shown := {}
var _look := "disc"
var _grid := true
var _sel := {}
var _in := {}
var _scene := false
var galileo: Sl9GalileoPages

func build() -> void:
	_plots.clear()
	_shown.clear()
	_sel.clear()
	galileo = null
	_scene = r.view == "source"
	if _scene:
		_build_scene()
		return
	var pages: Array = HUBBLE if r.station == "hubble" else GALILEO
	_page = String(r.page[r.station])
	var g := choice(self, "page", pages, func(p):
		r.page[r.station] = p
		if p != _page: r.events.deck.mount_console())
	HudStack.m(g, 0.0, 10.0)
	set_choice("page", _page)
	if r.station == "galileo": galileo = Sl9GalileoPages.new(self, _page)
	else: call("_build_" + _page)

func columns(left := 1.2) -> Array:
	if not wide: return [self, self]
	var g := Hud.grid(self, [left, 1.0], 26.0, 0.0)
	return [Hud.stack(g), Hud.stack(g)]

func plot(parent: Node, key: String, title: String, asp: float, xl: String, yl: String, h := -1.0) -> EventPlot:
	var p := EventPlot.new(asp, h)
	p.title = title
	p.name = key
	p.x_label = xl
	p.y_label = yl
	parent.add_child(HudStack.m(p, 0.0, 10.0))
	_plots[key] = p
	return p

func select(parent: Node, key: String, tip: String, on_pick: Callable) -> HudSelect:
	var s := HudSelect.new("FdSelect")
	s.tooltip_text = tip
	s.chosen.connect(func(v): on_pick.call(v))
	parent.add_child(HudStack.m(s, 0.0, 8.0))
	_sel[key] = s
	return s

func offer(key: String, opts: Array, now: String) -> void:
	var s: HudSelect = _sel.get(key)
	if s == null: return
	if s.options != opts: s.set_options(opts, now)
	elif s.value != now: s.set_value(now)

func sync() -> void:
	if r == null: return
	if (r.view == "source") != _scene:
		r.events.deck.mount_console()
		return
	if _scene:
		_sync_scene()
		return
	if String(r.page[r.station]) != _page:
		r.events.deck.mount_console()
		return
	if galileo != null: galileo.sync()
	else: call("_sync_" + _page)

## The fragments as choices; `only` keeps some.
static func fragments(only := Callable()) -> Array:
	var out := []
	for k: String in Sl9Data.order():
		if only.is_valid() and not only.call(k): continue
		out.append([k, "Fragment " + k])
	return out

func utc(t: float, dec := -1) -> String:
	return r.clock.stamp(t, dec).substr(11)

func date(t: float) -> String:
	return "%s July" % r.clock.stamp(t, -1).substr(8, 2) if t < 15.0 * 86400.0 else r.clock.stamp(t, -1).left(10)

## The one white button of a page is the likely next step.
static func lead(b: HudButton, on: bool) -> void:
	var k := "Primary" if on else "Toggle"
	if b.kind == k: return
	b.set_kind(k)
	b.set_label(b.get_label())

# THE SOURCE VIEW

func _build_scene() -> void:
	head(self, "Look at", true)
	choice(self, "look", Sl9View.KINDS, func(k):
		if r.scene != null: r.scene.look(k)
		sync(), 2)
	select(self, "scene", "The fragment to look at", func(k):
		r.site_key = k
		r.events.deck_dirty())
	_shown.lines = button(self, "Toggle", "Draw the lines of sight", func():
		if r.scene != null: r.scene.lines = not r.scene.lines
		sync(), "From the site to the Earth, to Galileo and to the Sun")
	head(self, "This fragment")
	note(self, "", "s_what")
	facts(self, [["s_far", "Above the clouds"], ["s_v", "Speed"], ["s_top", "Plume"], ["s_ring", "Ring"]])
	_shown.go = button(self, "Primary", "Go to its impact", func(): r.events.skip_to(float(Sl9Data.frag(r.site_key).t) - 12.0), "Run the clock to twelve seconds before it strikes")
	note(self, "Seen from the Earth the fragments fell just behind Jupiter's edge, where it was night. A plume had to climb some hundreds of kilometres to show over the edge, and further still into sunlight. Galileo, off to one side, looked straight at the place.")

func _sync_scene() -> void:
	set_choice("look", r.scene.held if r.scene != null else "")
	offer("scene", fragments(), r.site_key)
	if r.scene != null: (_shown.lines as HudButton).set_active(r.scene.lines)
	var f := Sl9Data.frag(r.site_key)
	var t: float = r.clock.t
	var age: float = t - float(f.t)
	lead(_shown.go, age < -20.0)
	(_shown.go as HudButton).set_enabled(age < -20.0)
	var far := "—"; var v := "—"; var top := "—"; var ring := "—"
	var what := ""
	if age < 0.0:
		what = "%s, %s." % ["It will fade away before it arrives" if f.lost else "It strikes in " + span(-age), "coming in from the south at 45°"]
		if r.scene != null:
			var d: float = r.scene.on_way(r.site_key, -age).length()
			far = "%s km" % thousands((d - (r.scene._way[r.site_key].p as Vector3).length()) * Sl9Data.RE)
			v = "%.1f km/s" % sqrt(2.0 * Sl9Data.GM / (d * Sl9Data.RE))
	elif f.lost: what = "It never struck: it had faded away."
	else:
		what = "It struck %s ago." % span(age)
		if float(f.plume) > 0.0 and age < 2.0 * Sl9Plume.speed(f.top) / Sl9Data.G_JUP: top = "%s km high" % thousands(Sl9Plume.top(f.top, age))
		elif float(f.plume) > 0.0: top = "fallen back"
		if Sl9Data.RING_SITES.has(r.site_key) and age > 2400.0 and age < 12500.0: ring = "%s km from the core" % thousands(Sl9Scars.ring_radius(r.site_key, age))
	put("s_what", what)
	put("s_far", far)
	put("s_v", v)
	put("s_top", top)
	put("s_ring", ring)

static func thousands(v: float) -> String:
	var s := str(roundi(v))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(-3)
	return s + out

static func span(s: float) -> String:
	if s < 120.0: return "%d s" % roundi(s)
	if s < 7200.0: return "%d min" % roundi(s / 60.0)
	if s < 172800.0: return "%.1f h" % (s / 3600.0)
	return "%.1f days" % (s / 86400.0)

# THE PLAN

func _build_plan() -> void:
	var c := columns(1.5)
	head(c[0], "Orbits", true)
	var p := plot(c[0], "plan", "", 0.42 if not wide else 0.5, "UTC", "").set_mode("pick").range_y(0.0, 3.0)
	p.x_text = func(v: float) -> String: return "%02d:%02d" % [int(fposmod(v, 24.0)), int(fposmod(v * 60.0, 60.0))]
	p.y_text = func(_v: float) -> String: return ""
	p.picked.connect(func(x, _y):
		var t: float = (x - H0) * 3600.0
		var near := INF
		var n: int = r.visit_n
		for v: Dictionary in r.plan.visits:
			var d := 0.0 if t >= v.from and t <= v.to else minf(absf(t - v.from), absf(t - v.to))
			if d < near:
				near = d
				n = v.n
		r.choose_visit(n))
	note(c[0], "Blue: Jupiter in sight. Red: inside the South Atlantic Anomaly, where particles ruin frames. Violet: the chosen site faces us in daylight. Amber: when each fragment is expected.")
	var g := Hud.grid(c[0], [1.0, 1.0, 1.0], 6.0, 6.0, 0.0, 10.0)
	button(g, "Toggle", "Earlier", func(): r.choose_visit(r.visit_n - 1), "The visit before")
	button(g, "Toggle", "Later", func(): r.choose_visit(r.visit_n + 1), "The visit after")
	button(g, "Toggle", "Next impact", func():
		var after: float = maxf(float(r.visit().get("to", r.clock.t)), r.clock.t)
		for v: Dictionary in r.plan.visits:
			if v.from <= after - 1.0: continue
			for k: String in Sl9Data.order():
				var t: float = r.expected(k)
				if t > float(v.from) - 300.0 and t < float(v.to) - 600.0:
					r.choose_visit(v.n)
					return
		r.events.toast("No later visit catches an impact."), "The next visit during which a fragment is expected")
	head(c[1], "This visit", wide)
	note(c[1], "", "visit")
	var row := Hud.grid(c[1], [1.0], 6.0, 0.0, 0.0, 8.0)
	select(row, "site", "The fragment whose site the telescope points at", func(k):
		r.site_key = k
		r.programme = Sl9Plan.suits(r.visit(), r.expected(k))
		r.events.deck_dirty())
	var opts := []
	for k: String in Sl9Plan.PROGRAMMES: opts.append([k, Sl9Plan.PROGRAMMES[k].name, Sl9Plan.PROGRAMMES[k].tip])
	choice(c[1], "programme", opts, func(k):
		r.programme = k
		r.events.deck_dirty(), 3 if not wide else 2)
	note(c[1], "", "programme")
	var b := Hud.grid(c[1], [1.0, 1.0], 6.0, 0.0, 0.0, 8.0)
	_shown.book = button(b, "Primary", "Book this visit", func(): r.book(), "Give this visit to the site and programme above")
	_shown.cancel = button(b, "Ghost", "Cancel it", func(): r.cancel(), "Free this visit for another")
	head(c[1], "The week")
	note(c[1], "", "week")
	button(c[1], "Ghost", "Suggest a week", func(): r.suggest(), "Book the remaining visits from the predictions as they stand now")

func _sync_plan() -> void:
	var v := r.visit()
	if v.is_empty(): return
	var p: EventPlot = _plots.plan
	var mid := (float(v.from) + float(v.to)) * 0.5
	var half := (4.6 if not wide else 8.0) * 3600.0
	var hour := func(t: float) -> float: return t / 3600.0 + H0
	p.range_x(hour.call(mid - half), hour.call(mid + half))
	p.x_label = "UTC, %s 1994" % date(mid)
	var items := [{"kind": "vspan", "from": hour.call(v.from), "to": hour.call(v.to), "col": Color(1, 1, 1, 0.07)}]
	var box := func(a: float, b: float, y: float, h: float, col: Color) -> Dictionary:
		var x0 := maxf(hour.call(a), p.x0)
		var x1 := minf(hour.call(b), p.x1)
		return {"kind": "band", "pts": PackedVector2Array([Vector2(x0, y + h), Vector2(x1, y + h)]), "lo": PackedVector2Array([Vector2(x0, y), Vector2(x1, y)]), "col": col}
	for w: Dictionary in r.plan.visits:
		if float(w.to) < mid - half or float(w.from) > mid + half: continue
		items.append(box.call(w.from, w.to, 1.95, 0.42, LANE if not w.booked else Color(0.42, 0.62, 0.95, 0.75)))
		for q: Array in w.saa: items.append(box.call(q[0], q[1], 1.95, 0.42, Color(EventPlot.RED, 0.8)))
		if w.booked:
			items.append(box.call(w.from, w.to, 1.3, 0.42, Color(EventPlot.GREEN, 0.55)))
			var at: float = (hour.call(w.from) + hour.call(w.to)) * 0.5
			if at > p.x0 and at < p.x1: items.append({"kind": "text", "at": Vector2(at, 1.44), "text": "%s %s" % [w.key, {"plume": "plume", "ring": "ring", "colour": "colours", "own": w.filter, "hand": "hand"}[w.programme]], "align": 1, "col": HudTheme.TEXT})
	var span := _view_of(r.site_key, mid - half)
	for s: Array in span: items.append(box.call(s[0], s[1], 0.85, 0.2, Color(EventPlot.VIOLET, 0.5)))
	for k: String in Sl9Data.order():
		var t: float = r.expected(k)
		if absf(t - mid) > half: continue
		items.append({"kind": "vline", "at": hour.call(t), "col": Color(EventPlot.AMBER, 0.95 if k == r.site_key else 0.55), "w": 1.6 if k == r.site_key else 1.0})
		items.append({"kind": "text", "at": Vector2(hour.call(t), 0.3), "text": k, "fs": 11.0, "off": Vector2(5, 0), "col": EventPlot.AMBER})
	items.append({"kind": "vline", "at": hour.call(r.clock.t), "col": Color.WHITE, "label": "now"})
	p.show_items(items)
	var gone: bool = r.clock.t > float(v.from)
	var when: float = r.expected(r.site_key) - float(v.from)
	var rel := "%s is expected %d min into it." % [r.site_key, roundi(when / 60.0)] if when > 0.0 and when < float(v.to) - float(v.from) else \
		"%s is expected %.1f h after it ends." % [r.site_key, (r.expected(r.site_key) - float(v.to)) / 3600.0] if when > 0.0 else "It opens %.1f h after %s." % [-when / 3600.0, r.site_key]
	put("visit", "Visit %d: %s, %s to %s UTC.%s %s" % [v.n, date(v.from), utc(v.from), utc(v.to), " It has begun or is over." if gone else "", rel])
	offer("site", fragments(), r.site_key)
	set_choice("programme", r.programme)
	var text: String = Sl9Plan.PROGRAMMES[r.programme].tip + "."
	if r.programme == "own": text = "%s for %s, every three minutes. Set them under Frames." % [r.filter, secs(r.texp)]
	var sun := false
	for s: Array in span: sun = sun or (float(s[0]) < float(v.to) - 900.0 and float(s[1]) > float(v.from) + 900.0)
	if not sun and r.programme != "plume": text += " This site is not in daylight and facing us during this visit."
	put("programme", text)
	var can: bool = not gone and (r.left() > 0 or v.booked)
	var same: bool = v.booked and v.key == r.site_key and v.programme == r.programme and (v.programme != "own" or (v.filter == r.filter and v.texp == r.texp))
	(_shown.book as HudButton).set_label("Book this visit" if not v.booked else "Booked" if same else "Change it")
	(_shown.book as HudButton).set_enabled(can and not same)
	lead(_shown.book, can and not same)
	(_shown.cancel as HudButton).set_enabled(not gone and v.booked)
	var l: Array = r.late()
	put("week", "%d of %d visits booked.%s" % [r.plan.booked().size(), Sl9Plan.BUDGET, "" if int(l[1]) == 0 else " The %d impacts timed so far came %.0f min after their predictions on average; the amber lines allow for it." % [l[1], l[0] / 60.0]])

func _view_of(key: String, from: float) -> Array:
	var id := "%s:%d" % [key, roundi(from / 1800.0)]
	if not _in.has(id):
		_in.clear()
		var out := []
		var t := from - 5.0 * 3600.0
		for i in 3:
			var s := Sl9Plan.in_view(key, t)
			if s.is_empty(): break
			# Nothing to see before it struck.
			if float(s[1]) > r.expected(key): out.append([maxf(s[0], r.expected(key)), s[1]])
			t = float(s[1]) + 600.0
		_in[id] = out
	return _in[id]

static func secs(s: float) -> String:
	return "%.1f s" % s if s < 2.0 else "%d s" % roundi(s)

# THE FRAME IN HAND

func _viewer(parent: Node, h := -1.0) -> EventPlot:
	var p := plot(parent, "frame", "", 1.0 if not wide else 0.92, "", "", h)
	p.pad = [4.0, 4.0, 4.0, 4.0]
	p.x_text = func(_v: float) -> String: return ""
	p.y_text = func(_v: float) -> String: return ""
	return p

func _stepper(parent: Node, what: String) -> void:
	var g := Hud.grid(parent, [1.0, 2.6, 1.0], 6.0, 0.0, 0.0, 8.0)
	button(g, "Toggle", "Previous", func(): r.step_frame(-1, what), "The frame before")
	var l := Hud.label(g, "", {"fs": 10.0, "c": HudTheme.TEXT, "al": HORIZONTAL_ALIGNMENT_CENTER})
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vals["which"] = l
	button(g, "Toggle", "Next", func(): r.step_frame(1, what), "The frame after")

## Draw the frame in hand `look`-ed at, zoomed to `half` px round `at` (the middle when absent).
func _show_frame(look: String, half: float, extra: Array, what := "", at := Vector2(NAN, NAN)) -> void:
	var p: EventPlot = _plots.frame
	var ids: Array = r.listed(what)
	var f: Dictionary = r.shown()
	if ids.is_empty() or not ids.has(r.frame):
		put("which", "No frame yet" if ids.is_empty() else "%d frames" % ids.size())
		if not ids.is_empty() and what != "": r.pick(ids[0])
		p.show_items([{"kind": "text", "at": Vector2((p.x0 + p.x1) * 0.5, (p.y0 + p.y1) * 0.5), "text": "No frame of this kind yet" if ids.is_empty() else "Choose a frame", "align": 1, "col": EventPlot.DIM}])
		return
	var d: Dictionary = r.frames[r.frame]
	put("which", "%d of %d · %s · %s" % [ids.find(r.frame) + 1, ids.size(), d.filter, utc(d.t, 0)])
	if f.is_empty():
		p.show_items([{"kind": "text", "at": Vector2((p.x0 + p.x1) * 0.5, (p.y0 + p.y1) * 0.5), "text": "Developing", "align": 1, "col": EventPlot.DIM}])
		return
	var w: float = f.w
	var c := at if is_finite(at.x) else Vector2(w, w) * 0.5
	c = c.clamp(Vector2(half, half), Vector2(w - half, w - half))
	p.range_x(c.x - half, c.x + half).range_y(c.y + half, c.y - half)
	var key := "%d:%s:%d:%d:%d" % [f.id, look, c.x, c.y, half]
	if _tex.get("key", "") != key:
		var im: Image = f.pictures[look]
		var cut := im.get_region(Rect2i(int(c.x - half), int(c.y - half), int(half * 2.0), int(half * 2.0)))
		_tex = {"key": key, "tex": ImageTexture.create_from_image(cut), "grid": Sl9Sky.grid(f.reg.geom, w)}
	var a := Vector2(int(c.x - half), int(c.y - half))
	var items := [{"kind": "image", "tex": _tex.tex, "rect": Rect2(a, Vector2(half, half) * 2.0)}]
	if _grid:
		for l: PackedVector2Array in _tex.grid.lines: items.append({"kind": "line", "pts": l, "col": Color(1, 1, 1, 0.16), "w": 1.0})
		items.append({"kind": "line", "pts": _tex.grid.limb, "col": Color(EventPlot.AMBER, 0.55), "w": 1.0})
	p.show_items(items + extra)

func _build_frames() -> void:
	var c := columns(1.15)
	_viewer(c[0])
	_stepper(c[0], "")
	var g := choice(c[1], "look", LOOKS, func(k):
		_look = k
		sync())
	HudStack.m(g, 0.0, 4.0)
	set_choice("look", _look)
	button(c[1], "Ghost", "Limb and grid", func():
		_grid = not _grid
		sync(), "The planet's edge and its latitudes and longitudes every 30°, fitted to this frame")
	note(c[1], "", "about")
	facts(c[1], [["f_exp", "Exposure"], ["f_age", "After the impact", "From the reported time, or the prediction until there is one"], ["f_peak", "Brightest pixel", "Electrons; a pixel holds 53,000"], ["f_full", "Full pixels", "Pixels past the well's capacity: their brightness is lost"]])
	head(c[1], "Expose by hand")
	var fl := []
	for k: String in Telescopes.INSTRUMENTS.wfpc2_pc.filters:
		fl.append([k, k.replace("F", "").trim_suffix("W").trim_suffix("N").trim_suffix("M"), String(Telescopes.INSTRUMENTS.wfpc2_pc.filters[k].note)])
	choice(c[1], "filter", fl, func(k):
		r.filter = k
		r.events.deck_dirty(), 4)
	note(c[1], "", "filter")
	slider(c[1], "Exposure", "Time the shutter stays open", -1.0, 2.7, 0.05, U.log10(r.texp), func(v):
		r.texp = snappedf(pow(10.0, v), 0.1) if v < 1.0 else roundf(pow(10.0, v))
		r.events.deck_dirty(), "texp")
	_shown.expose = button(c[1], "Toggle", "Expose", func(): r.expose(), "Take one frame of the site in the plan now")

func _sync_frames() -> void:
	_show_frame(_look, 128.0, [])
	var f: Dictionary = r.shown()
	if r.frame >= 0:
		var d: Dictionary = r.frames[r.frame]
		var age: float = float(d.t) - r.expected(d.key)
		put("about", "Site %s, visit %d. A 256-pixel cut from Hubble's planetary camera, 0.0455″ a pixel.%s" % [d.key, d.visit, " Taken inside the South Atlantic Anomaly: the streaks are particles." if d.radiation > 1.0 else ""])
		put("f_exp", secs(d.texp))
		put("f_age", "%s%d min" % ["−" if age < 0.0 else "", absi(roundi(age / 60.0))] if absf(age) < 7200.0 else "%s%.1f h" % ["−" if age < 0.0 else "", absf(age) / 3600.0])
		put("f_peak", "—" if f.is_empty() else "%d e⁻" % roundi(f.peak))
		put("f_full", "—" if f.is_empty() else str(int(f.saturated)), HudTheme.WARN if not f.is_empty() and int(f.saturated) > 200 else HudTheme.ACCENT)
	else: put("about", "Frames appear here as the booked visits run. For one by hand, wait until Jupiter is in sight and press Expose.")
	lead(_shown.expose, r.can_expose())
	(_shown.expose as HudButton).set_enabled(r.can_expose())
	set_choice("filter", r.filter)
	put("filter", String(Telescopes.INSTRUMENTS.wfpc2_pc.filters[r.filter].note))
	put("texp", secs(r.texp))

func _site_picker(parent: Node, what: String) -> void:
	var s := select(parent, "seen", "The site to measure", func(k):
		r.site_key = k
		var l: Array = r.listed(what)
		if not l.is_empty(): r.pick(l[0])
		r.events.deck_dirty())
	s.set_meta("what", what)

func _offer_sites(what: String) -> void:
	var opts := []
	var keep: String = r.site_key
	for k: String in Sl9Data.order():
		r.site_key = k
		var n: int = r.listed(what).size()
		if n > 0 or k == keep: opts.append([k, "Site %s, %d frames" % [k, n]])
	r.site_key = keep
	offer("seen", opts, keep)

# THE PLUME

func _build_plume() -> void:
	var c := columns(1.0)
	_site_picker(c[0], "plume")
	var p := _viewer(c[0], -1.0 if wide else 330.0)
	p.set_mode("pick")
	p.picked.connect(func(x, y): r.read_plume(-1, Vector2(x, y)))
	_stepper(c[0], "plume")
	note(c[1 if wide else 0], "Click the plume's top. The program follows its edge there, takes off the telescope's blur, and turns pixels into kilometres above the clouds. The frames are simulated from published plume heights, so agreement tests the measuring.")
	var g := Hud.grid(c[1], [1.0, 1.0], 6.0, 0.0, 0.0, 8.0)
	_shown.rest = button(g, "Toggle", "Read the rest", func(): r.read_all("plume"), "Trace the plume in every other frame of this site")
	button(g, "Ghost", "Drop this reading", func(): r.drop_plume(r.frame), "Leave this frame out of the fit")
	var h := plot(c[1], "rise", "Height above the clouds", 0.5, "minutes after the predicted time", "km", -1.0 if wide else 210.0).set_mode("pick")
	h.picked.connect(func(x, _y):
		var t: float = x * 60.0 + float(Sl9Data.frag(r.site_key).pred)
		var best := -1
		for id: int in r.heights.get(r.site_key, {}):
			if best < 0 or absf(r.heights[r.site_key][id].t - t) < absf(r.heights[r.site_key][best].t - t): best = id
		r.pick(best))
	facts(c[1], [["p_now", "This frame"], ["p_top", "Greatest height"], ["p_v", "Launch speed", "The speed that carries it that high against Jupiter's gravity, 23.25 m/s²"], ["p_t0", "Impact time", "Where the curve starts from the clouds, UTC as seen from Earth"]])
	note(c[1], "", "p_note")

func _sync_plume() -> void:
	_offer_sites("plume")
	var got: Dictionary = r.heights.get(r.site_key, {})
	var f: Dictionary = r.shown()
	var extra := []
	var at := Vector2(NAN, NAN)
	if not f.is_empty() and f.key == r.site_key:
		var g: JupiterGeom = f.reg.geom
		var s := Sl9Data.frag(r.site_key)
		var foot := g.px_of(JupiterGeom.point(deg_to_rad(s.lat), deg_to_rad(-float(s.lon_w))))
		var tip := g.px_of(JupiterGeom.point(deg_to_rad(s.lat), deg_to_rad(-float(s.lon_w)), 4000.0))
		at = foot.lerp(tip, 0.4)
		if _grid: extra.append({"kind": "line", "pts": PackedVector2Array([foot, tip]), "col": Color(EventPlot.VIOLET, 0.5), "w": 1.0})
		for km in [1000, 2000, 3000]:
			var q := g.px_of(JupiterGeom.point(deg_to_rad(s.lat), deg_to_rad(-float(s.lon_w)), float(km)))
			var side := (tip - foot).normalized().orthogonal() * 1.2
			extra.append({"kind": "line", "pts": PackedVector2Array([q - side, q + side]), "col": EventPlot.VIOLET, "w": 1.0})
			extra.append({"kind": "text", "at": q + side * 1.4, "text": "%d km" % km, "col": Color(EventPlot.VIOLET, 0.9), "off": Vector2(3, 3)})
		if got.has(r.frame): extra.append({"kind": "points", "pts": PackedVector2Array([got[r.frame].at]), "col": EventPlot.GREEN, "w": 6.0, "open": true})
	_show_frame("limb", 44.0, extra, "plume", at)
	put("p_now", "%d ± %d km" % [roundi(got[r.frame].km), roundi(got[r.frame].sigma)] if got.has(r.frame) else "—")
	var p: EventPlot = _plots.rise
	var pred: float = Sl9Data.frag(r.site_key).pred
	var pts := PackedVector2Array(); var err := PackedFloat32Array()
	for q: Dictionary in got.values():
		pts.append(Vector2((q.t - pred) / 60.0, q.km))
		err.append(q.sigma)
	var fit: Dictionary = r.rises.get(r.site_key, {})
	p.range_x(-5.0, 32.0).range_y(0.0, 4000.0)
	var items := [{"kind": "vline", "at": 0.0, "col": Color(EventPlot.AMBER, 0.7), "label": "predicted", "row": 1}, {"kind": "points", "pts": pts, "err": err, "col": EventPlot.GREEN, "w": 3.0}]
	if not fit.is_empty():
		var line := PackedVector2Array()
		for i in 121:
			var tau := i / 120.0 * 2.0 * float(fit.v) / Sl9Data.G_JUP
			line.append(Vector2((float(fit.t0) + tau - pred) / 60.0, float(fit.v) * tau - 0.5 * Sl9Data.G_JUP * tau * tau))
		items.append({"kind": "line", "pts": line, "col": EventPlot.BLUE})
		items.append({"kind": "vline", "at": (float(fit.t0) - pred) / 60.0, "col": EventPlot.BLUE, "label": "impact", "row": 2})
	p.show_items(items)
	put("p_top", "—" if fit.is_empty() else "%d ± %d km" % [roundi(fit.top), roundi(fit.top_sigma)])
	put("p_v", "—" if fit.is_empty() else "%.2f ± %.2f km/s" % [fit.v, fit.v_sigma])
	put("p_t0", "—" if fit.is_empty() else "%s ± %d s" % [utc(fit.t0, 0), roundi(fit.t0_sigma)])
	var n := got.size()
	lead(_shown.rest, n >= 1 and n < r.listed("plume").size() and fit.is_empty())
	put("p_note", "Three heights are needed for a curve; %d so far." % n if fit.is_empty() else "A thrown stone's curve through %d heights: χ² %.1f for %d free readings. The heights count what is lit and dense enough to see." % [n, fit.chi2, n - 2])

# THE RING

func _build_ring() -> void:
	var c := columns(1.0)
	_site_picker(c[0], "ring")
	var p := _viewer(c[0], -1.0 if wide else 330.0)
	p.set_mode("pick")
	p.picked.connect(func(x, y): _pick_ring(Vector2(x, y)))
	_stepper(c[0], "ring")
	note(c[1 if wide else 0], "", "r_do")
	var g := Hud.grid(c[1], [1.0, 1.0, 1.0], 6.0, 0.0, 0.0, 8.0)
	_shown.core = button(g, "Toggle", "Find core", func(): r.read_core(), "Find the dark spot at the site's middle")
	_shown.rest = button(g, "Toggle", "Read the rest", func(): r.read_all("ring"), "Find core and ring in every other frame of this site")
	button(g, "Ghost", "Drop", func(): r.drop_ring(r.frame), "Leave this frame out of the fit")
	var q := plot(c[1], "profile", "Brightness round the core", 0.36, "km from the core", "against surroundings", -1.0 if wide else 130.0).set_mode("pick").range_x(0.0, 8000.0)
	q.picked.connect(func(x, _y): r.read_ring(x))
	plot(c[1], "spread", "Ring radius", 0.42, "hours after the impact", "km", -1.0 if wide else 190.0)
	facts(c[1], [["r_now", "This frame"], ["r_v", "Speed", "The slope of radius against time, all sites together"], ["r_lat", "Core's latitude"], ["r_lon", "Longitude west"]])
	note(c[1], "", "r_note")

func _pick_ring(at: Vector2) -> void:
	var c: Dictionary = r.cores.get(r.site_key, {}).get(r.frame, {})
	var f: Dictionary = r.shown()
	if f.is_empty(): return
	if c.is_empty():
		r.read_core(-1, at)
		return
	var h: DVec3 = (f.reg.geom as JupiterGeom).hit(at.x, at.y)
	if h == null: return
	var km := h.sub(JupiterGeom.point(deg_to_rad(c.lat), deg_to_rad(-float(c.lon_w)))).length() * Sl9Data.RE
	if km < 900.0: r.read_core(-1, at)
	else: r.read_ring(km)

func _sync_ring() -> void:
	_offer_sites("ring")
	var f: Dictionary = r.shown()
	var c: Dictionary = r.cores.get(r.site_key, {}).get(r.frame, {})
	var ring: Dictionary = r.radii.get(r.site_key, {}).get(r.frame, {})
	var extra := []
	var at := Vector2(NAN, NAN)
	if not f.is_empty() and f.key == r.site_key:
		var g: JupiterGeom = f.reg.geom
		var s := Sl9Data.frag(r.site_key)
		at = g.px_of(JupiterGeom.point(deg_to_rad(s.lat), deg_to_rad(-float(s.lon_w))))
		if not c.is_empty():
			at = c.at
			var m: Vector2 = c.at
			for d in [Vector2(3, 0), Vector2(0, 3)]: extra.append({"kind": "line", "pts": PackedVector2Array([m - d, m + d]), "col": EventPlot.AMBER, "w": 1.2})
			if not ring.is_empty():
				var line := PackedVector2Array()
				for i in 73:
					var a := i * TAU / 72.0
					line.append(Sl9Measure.offset_px(g, deg_to_rad(c.lat), deg_to_rad(-float(c.lon_w)), float(ring.x) + float(ring.km) * sin(a), float(ring.y) + float(ring.km) * cos(a)))
				extra.append({"kind": "line", "pts": line, "col": Color(EventPlot.GREEN, 0.75), "w": 1.0})
	_show_frame("flat", 50.0, extra, "ring", at)
	lead(_shown.core, not f.is_empty() and c.is_empty())
	lead(_shown.rest, not ring.is_empty() and r.spread.is_empty())
	put("r_do", "Click the dark spot in the middle of the site, or press Find core." if c.is_empty() else "Now click the thin dark ring round it, here or at the dip in the profile." if ring.is_empty() else "Ring marked. Step to the next frame, or press Read the rest.")
	var p: EventPlot = _plots.profile
	if not c.is_empty():
		var prof: Dictionary = c.prof
		var pts := PackedVector2Array()
		var lo := INF; var hi := -INF
		for i in prof.r.size():
			if is_nan(prof.v[i]): continue
			pts.append(Vector2(prof.r[i], prof.v[i]))
			if prof.r[i] > 1500.0:
				lo = minf(lo, prof.v[i]); hi = maxf(hi, prof.v[i])
		if hi > lo: p.range_y(lo - 0.15 * (hi - lo), hi + 0.15 * (hi - lo))
		var items := [{"kind": "line", "pts": pts, "col": EventPlot.BLUE}]
		if not ring.is_empty(): items.append({"kind": "vline", "at": ring.km, "col": EventPlot.GREEN, "label": "%d km" % roundi(ring.km)})
		p.show_items(items)
	else: p.show_items([])
	p = _plots.spread
	var items := []
	p.range_x(0.0, 4.0).range_y(0.0, 7000.0)
	var cols := [EventPlot.GREEN, EventPlot.BLUE, EventPlot.AMBER, EventPlot.VIOLET, EventPlot.RED]
	var n := 0
	var total := 0
	for k: String in r.radii:
		if r.radii[k].is_empty(): continue
		var col: Color = cols[n % cols.size()]
		var t0: float = r.impact_time(k)
		var pts := PackedVector2Array(); var err := PackedFloat32Array()
		for q: Dictionary in r.radii[k].values():
			pts.append(Vector2((q.t - t0) / 3600.0, q.km))
			err.append(q.sigma)
		total += pts.size()
		items.append({"kind": "points", "pts": pts, "err": err, "col": col, "w": 3.0})
		items.append({"kind": "text", "at": pts[pts.size() - 1], "text": k, "off": Vector2(6, 3), "col": col})
		if not r.spread.is_empty() and r.spread.r0.has(k):
			var a: float = r.spread.r0[k]
			items.append({"kind": "line", "pts": PackedVector2Array([Vector2(0, a), Vector2(4, a + float(r.spread.v) * 14.4)]), "col": Color(col, 0.5)})
		n += 1
	p.show_items(items)
	put("r_now", "%d ± %d km" % [roundi(ring.km), roundi(ring.sigma)] if not ring.is_empty() else "—")
	put("r_v", "%d ± %d m/s" % [roundi(r.spread.v), roundi(r.spread.sigma)] if not r.spread.is_empty() else "—")
	var here: Dictionary = r.measured.get("lat", {})
	var mine: bool = String(here.get("note", "")) == "site " + r.site_key
	put("r_lat", "%.2f ± %.2f°" % [here.value, here.sigma] if mine else "—")
	put("r_lon", "%.1f ± %.1f°" % [r.measured.lon.value, r.measured.lon.sigma] if mine else "—")
	var text := "Three radii at different times are needed for a speed; %d so far." % total if r.spread.is_empty() else "One speed through %d radii%s." % [r.spread.n, "" if (r.spread.dropped as Array).is_empty() else "; %d far off the line left out" % r.spread.dropped.size()]
	if not Sl9Data.RING_SITES.has(r.site_key): text += " No ring was ever found at this site; the clear ones are A, E, G, Q1 and R."
	put("r_note", text + " The frames are simulated from the published ring, so agreement tests the measuring.")
