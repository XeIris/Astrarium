class_name Sl9GalileoPages
extends RefCounted

# Galileo's two pages in Sl9Console: when the tape runs, and what came home of it.

var c: Sl9Console
var r: Sl9Run:
	get: return c.r
var _page := ""
var _rows: HudStack
var _row_key := ""
var _buttons := {}
var _span := [NAN, NAN]
var _pic := {}

func _init(console: Sl9Console, page: String) -> void:
	c = console
	_page = page
	call("_build_" + page)

func sync() -> void:
	call("_sync_" + _page)

func _build_record() -> void:
	var col := c.columns(1.0)
	c.head(col[0], "Window", true)
	c.select(col[0], "rec", "The fragment to watch for", func(k):
		r.rec.key = k
		r.events.deck_dirty())
	c.choice(col[0], "kind", [["phot", "Photometers", "Jupiter's whole light four times a second, in the ultraviolet and the near infrared"], ["camera", "Camera", "A picture every 2⅓ seconds. It fills the tape 285 times as fast"]], func(k):
		r.rec.kind = k
		r.rec.length = minf(r.rec.length, Sl9Tape.MOST[k] / 60.0)
		r.events.deck.mount_console())
	var p := c.plot(col[0], "late", "How late the impacts so far have come", 0.42, "minutes from the predicted time", "", 170.0 if not c.wide else -1.0).range_x(-12.0, 25.0)
	p.y_text = func(_v: float) -> String: return ""
	c.slider(col[0], "Opens", "Minutes from the predicted time; negative is before", -10.0, 20.0, 0.5, r.rec.start, func(v):
		r.rec.start = v
		r.events.deck_dirty(), "g_start")
	c.slider(col[0], "Runs for", "Length of the recording", 0.5, float(Sl9Tape.MOST[r.rec.kind]) / 60.0, 0.5, r.rec.length, func(v):
		r.rec.length = v
		r.events.deck_dirty(), "g_len")
	c.note(col[0], "", "g_when")
	_buttons["set"] = c.button(col[0], "Toggle", "Set this window", func(): r.set_window(), "Send the commands up. They must leave at least 6 hours ahead")
	c.head(col[1], "Tape", c.wide)
	c.note(col[1], "", "g_tape")
	_rows = Hud.stack(col[1])
	c.note(col[1], "Galileo saw the impacts straight on, from 238 million km. Times here are as received on Earth. The camera's and photometers' noise are estimates.")

func _sync_record() -> void:
	c.offer("rec", Sl9Console.fragments(), r.rec.key)
	c.set_choice("kind", r.rec.kind)
	var f := Sl9Data.frag(r.rec.key)
	var a: float = float(f.pred) + float(r.rec.start) * 60.0
	var items := [{"kind": "vspan", "from": r.rec.start, "to": float(r.rec.start) + float(r.rec.length), "col": Color(EventPlot.GREEN, 0.18)}, {"kind": "vline", "at": 0.0, "col": EventPlot.AMBER, "label": "predicted", "row": 1}]
	var known := []
	for k: String in Sl9Data.order():
		var g := Sl9Data.frag(k)
		if r.clock.t > float(g.t) + 3600.0 and not g.lost: known.append([k, (float(g.t) - float(g.pred)) / 60.0])
	var p: EventPlot = c._plots.late
	p.range_y(0.0, maxf(known.size() + 2.0, 4.0))
	for i in known.size():
		items.append({"kind": "points", "pts": PackedVector2Array([Vector2(known[i][1], i + 1.0)]), "col": EventPlot.BLUE, "w": 3.0})
		items.append({"kind": "text", "at": Vector2(known[i][1], i + 1.0), "text": known[i][0], "off": Vector2(6, 3)})
	if known.is_empty(): items.append({"kind": "text", "at": Vector2(12.0, 2.0), "text": "None yet", "col": EventPlot.DIM, "align": 1})
	p.show_items(items)
	c.put("g_start", "%+.1f min" % r.rec.start)
	c.put("g_len", "%.1f min" % r.rec.length)
	var need := Sl9Galileo.tape(r.rec.kind, float(r.rec.length) * 60.0) / Sl9Galileo.TAPE_BITS
	c.put("g_when", "Fragment %s is predicted for %s, %s UTC. This window opens at %s and takes %s of the tape.%s" % [r.rec.key, c.date(f.pred), c.utc(f.pred), c.utc(a), "%.1f%%" % (need * 100.0) if need < 0.1 else "%d%%" % roundi(need * 100.0),
		" It is too late to set it." if a < r.clock.t + Sl9Tape.LEAD else ""])
	var can: bool = a >= r.clock.t + Sl9Tape.LEAD
	(_buttons["set"] as HudButton).set_enabled(can)
	Sl9Console.lead(_buttons["set"], can and not r.tape.windows.any(func(w): return w.key == r.rec.key))
	c.put("g_tape", "%d%% of the tape is taken by %d windows." % [roundi(100.0 * r.tape.used() / Sl9Galileo.TAPE_BITS), r.tape.windows.size()] if not r.tape.windows.is_empty() else "The tape is empty.")
	_list()

func _state(w: Dictionary) -> String:
	if w.state == "set": return "%s %s" % [c.date(w.from).replace("July", "Jul"), c.utc(w.from)]
	var l := Sl9Tape.pending(w)
	if not l.is_empty(): return "%s %s" % ["look due" if l.coarse else "full due", r.clock.stamp(l.done, -1).substr(5)]
	return "full record" if not Sl9Tape.best(w).get("coarse", true) else "quick look"

func _list() -> void:
	if _rows == null: return
	var key := ""
	for w: Dictionary in r.tape.windows: key += "%d%s|" % [w.n, _state(w)]
	key += str(r.win_n)
	if key == _row_key: return
	_row_key = key
	for x in _rows.get_children():
		_rows.remove_child(x)
		x.queue_free()
	for w: Dictionary in r.tape.windows:
		var g := Hud.grid(_rows, [2.8, 1.0], 6.0, 0.0, 0.0, 5.0)
		c.button(g, "Toggle", "%s · %s · %s" % [w.key, "light" if w.kind == "phot" else "camera", _state(w)], func():
			r.win_n = w.n
			if w.state != "set": r.page.galileo = "flash"
			r.events.deck_dirty(), "Take up this window").set_active(int(w.n) == r.win_n)
		c.button(g, "Ghost", "Delete", func():
			r.tape.erase(w.n)
			r.events.deck_dirty(), "Free its tape; only before it has run").disabled = w.state != "set"

func _build_flash() -> void:
	var col := c.columns(1.4)
	c.select(col[0], "win", "The recording to look at", func(v):
		r.win_n = int(v)
		r.events.deck_dirty())
	var p := c.plot(col[0], "curve", "", 0.55, "seconds after the predicted time", "% of Jupiter's light").set_mode("select")
	p.selected.connect(func(a, b): _span = [a, b])
	c.note(col[0], "", "l_curve")
	var g := Hud.grid(col[1], [1.0, 1.0], 6.0, 6.0, 0.0, 8.0)
	_buttons.full = c.button(g, "Toggle", "Ask for it in full", func(): _ask(), "Queue the dragged stretch for the link at full rate")
	_buttons.wait = c.button(g, "Toggle", "Wait for it", func(): r.wait_link(), "Run the clock on to when the next piece has arrived")
	_buttons.read = c.button(col[1], "Toggle", "Read the flash", func(): r.read_flash(), "Its start, and from the two colours its temperature and size")
	c.note(col[1], "", "l_do")
	var q := c.plot(col[1], "cool", "", 0.5, "seconds after it began", "", 170.0 if not c.wide else -1.0)
	q.pad[0] = 18.0
	c.facts(col[1], [["l_on", "Began", "UTC as received on Earth"], ["l_late", "Late by", "After the predicted time"], ["l_t", "Temperature", "From the ratio of ultraviolet to infrared, as a glowing body"], ["l_d", "Diameter", "A glowing disc this wide would be that bright"]])

func _ask() -> void:
	var w := r.window()
	if w.is_empty(): return
	if is_nan(_span[0]):
		r.events.toast("Drag across the flash first, a minute or so.")
		return
	r.play_full(_span[0], _span[1])
	(c._plots.curve as EventPlot).clear_selection()
	_span = [NAN, NAN]

func _sync_flash() -> void:
	var opts := []
	for w: Dictionary in r.tape.windows: opts.append([str(w.n), "%s · %s" % [w.key, _state(w)]])
	if opts.is_empty(): opts = [["0", "No window has been set"]]
	c.offer("win", opts, str(r.win_n) if r.win_n > 0 else String(opts[0][0]))
	if r.win_n == 0 and not r.tape.windows.is_empty(): r.win_n = r.tape.windows[0].n
	var w := r.window()
	var l := Sl9Tape.best(w)
	var p: EventPlot = c._plots.curve
	var q: EventPlot = c._plots.cool
	var due := not Sl9Tape.pending(w).is_empty()
	var mine: bool = String(r.reading.get("key", "")) == w.get("key", "")
	_buttons.wait.set_enabled(due)
	_buttons.read.set_enabled(not l.is_empty())
	_buttons.full.set_enabled(not w.is_empty() and w.state == "taped")
	Sl9Console.lead(_buttons.wait, due)
	Sl9Console.lead(_buttons.read, not due and not l.is_empty() and not l.coarse and not (mine and r.reading.get("coarse", true) == false))
	Sl9Console.lead(_buttons.full, not due and not l.is_empty() and l.coarse)
	if l.is_empty():
		p.show_items([{"kind": "text", "at": Vector2((p.x0 + p.x1) * 0.5, (p.y0 + p.y1) * 0.5), "text": "Nothing has come down yet", "align": 1, "col": EventPlot.DIM}])
		q.show_items([])
		c.put("l_curve", "Set a window under Record first." if w.is_empty() else "Recorded data waits on the tape until the link has carried it.")
		return
	var pred: float = Sl9Data.frag(w.key).pred
	var d: Dictionary = l.data
	var items := []
	if d.kind == "phot":
		var uv := PackedVector2Array(); var ir := PackedVector2Array()
		var top := 3.0
		for i in d.t.size():
			uv.append(Vector2(d.t[i] - pred, 100.0 * d.uv[i] / d.uv_j))
			ir.append(Vector2(d.t[i] - pred, 100.0 * d.ir[i] / d.ir_j))
			top = maxf(top, maxf(uv[i].y, ir[i].y))
		p.range_x(l.a - pred, l.b - pred).range_y(-top * 0.08, top * 1.15)
		items = [{"kind": "line", "pts": uv, "col": EventPlot.VIOLET}, {"kind": "line", "pts": ir, "col": EventPlot.AMBER}]
		c.put("l_curve", "Extra light over Jupiter's own: ultraviolet, 292 nm, in violet; near infrared, 945 nm, in amber. %s" % ("This is every sixteenth sample. Drag across the flash and ask for it in full." if l.coarse else "Four samples a second."))
	else:
		var pts := PackedVector2Array()
		var top := 0.2
		for i in d.curve.t.size():
			pts.append(Vector2(d.curve.t[i] - pred, 100.0 * d.curve.share[i]))
			top = maxf(top, pts[i].y)
		p.range_x(l.a - pred, l.b - pred).range_y(-top * 0.1, top * 1.15)
		items = [{"kind": "line", "pts": pts, "col": Color(EventPlot.AMBER, 0.5)}, {"kind": "points", "pts": pts, "col": EventPlot.AMBER, "w": 2.6}]
		c.put("l_curve", "The brightest spot in each picture, methane filter at 889 nm, as a share of all Jupiter's light. %s" % ("One picture in five." if l.coarse else "A picture every 2⅓ seconds."))
	if mine: items.append({"kind": "vline", "at": float(r.reading.onset) - pred, "col": EventPlot.GREEN, "label": "began"})
	p.show_items(items)
	c.put("l_do", "The link is busy: the %s is due %s." % ["quick look" if Sl9Tape.pending(w).coarse else "full record", r.clock.stamp(Sl9Tape.pending(w).done, -1)] if not Sl9Tape.pending(w).is_empty() else "At ten bits a second, eight hours a day, one minute in full takes %.1f days." % Sl9Galileo.link_days(w.kind, 60.0, false))
	c.put("l_on", c.utc(r.reading.onset, 0) if mine else "—")
	c.put("l_late", "%.1f min" % ((float(r.reading.onset) - pred) / 60.0) if mine else "—")
	var full: bool = mine and r.reading.has("temp") and not r.reading.get("coarse", true)
	c.put("l_t", "%d ± %d K" % [roundi(r.reading.temp), roundi(r.reading.temp_s)] if full else "—")
	c.put("l_d", "%.1f ± %.1f km" % [r.reading.size, r.reading.size_s] if full else "—")
	if d.kind == "camera": _picture(q, d)
	elif full:
		q.title = "Temperature (amber, kK) and size (blue, 10 km)"
		var a := PackedVector2Array(); var b := PackedVector2Array()
		for row: Dictionary in r.reading.rows:
			if float(row.temp_s) > 0.35 * float(row.temp): continue
			a.append(Vector2(row.t - r.reading.onset, row.temp / 1000.0))
			b.append(Vector2(row.t - r.reading.onset, row.size / 10.0))
		q.range_x(0.0, 20.0).range_y(0.0, 10.0).show_items([{"kind": "points", "pts": a, "col": EventPlot.AMBER, "w": 2.4}, {"kind": "points", "pts": b, "col": EventPlot.BLUE, "w": 2.4}])
	else:
		q.title = ""
		q.show_items([{"kind": "text", "at": Vector2((q.x0 + q.x1) * 0.5, (q.y0 + q.y1) * 0.5), "text": "Temperature and size appear here from a full record", "align": 1, "col": EventPlot.DIM}])

## The picture in which the flash is brightest.
func _picture(q: EventPlot, d: Dictionary) -> void:
	var best := 0
	for i in d.curve.share.size():
		if d.curve.share[i] > d.curve.share[best]: best = i
	if _pic.get("d") != d:
		var im: Image = Sl9Picture.disc(d.frames[best])
		_pic = {"d": d, "tex": ImageTexture.create_from_image(im)}
	q.title = "The brightest picture, 889 nm"
	q.pad = [18.0, 10.0, 6.0, 10.0]
	q.x_label = ""
	q.x_text = func(_v: float) -> String: return ""
	q.y_text = func(_v: float) -> String: return ""
	var w := float(Sl9Galileo.CAM_W)
	var box := q.box()
	var wide := w * box.size.x / maxf(box.size.y, 1.0)
	q.range_x((w - wide) * 0.5, (w + wide) * 0.5).range_y(w, 0.0)
	var items := [{"kind": "image", "tex": _pic.tex, "rect": Rect2(0, 0, w, w)}]
	if d.curve.at.x >= 0: items.append({"kind": "points", "pts": PackedVector2Array([Vector2(d.curve.at) + Vector2(0.5, 0.5)]), "col": EventPlot.GREEN, "w": 7.0, "open": true})
	q.show_items(items)
