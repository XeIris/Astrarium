extends Node

# Recorded walkthroughs of the Cosmic events, played with a mouse: a drawn cursor travels to
# each control and real input events do the clicking, so what is seen is what a player does.
#   Godot --path . --resolution 1920x1200 --write-movie /abs/tour.avi --fixed-fps 30 \
#         res://tools/events_tour.tscn -- settings=default tour=<id>
# A tour is a list of steps in tools/fixtures/event_tours.gd. `shots=/abs/dir` saves its stills.

const TOURS := preload("res://tools/fixtures/event_tours.gd")

class Cursor extends Control:
	var at := Vector2(800, 500)
	var ring := 1.0
	var down := false
	var caption := ""
	var shown := 0.0
	## The words stand on this line: the app's own caption, when there is one, is under it.
	var floor_y := 910.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	func _process(dt: float) -> void:
		ring = minf(ring + dt / 0.45, 1.0)
		shown = move_toward(shown, 1.0 if caption != "" else 0.0, dt * 4.0)
		queue_redraw()
	func _draw() -> void:
		if ring < 1.0: draw_arc(at, 6.0 + 26.0 * ring, 0.0, TAU, 40, Color(1.0, 0.82, 0.4, 1.0 - ring), 2.5, true)
		if down: draw_circle(at, 9.0, Color(1.0, 0.82, 0.4, 0.45))
		var arrow := PackedVector2Array([Vector2(0, 0), Vector2(0, 21), Vector2(5, 16.5), Vector2(8.5, 24.5), Vector2(12, 23), Vector2(8.6, 15.2), Vector2(15, 15)])
		for i in arrow.size(): arrow[i] = at + arrow[i] * 1.15
		draw_colored_polygon(arrow, Color.WHITE)
		arrow.append(arrow[0])
		draw_polyline(arrow, Color(0, 0, 0, 0.9), 1.4, true)
		if shown <= 0.0 or caption == "": return
		var f := HudTheme.text_font(HudTheme.style({"fs": 15.0, "ls": 0.3}))
		var lines := caption.split("\n")
		var w := 0.0
		for l in lines: w = maxf(w, f.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x)
		var h := 26.0 * lines.size()
		var box := Rect2(Vector2((size.x - w) * 0.5 - 20.0, floor_y - 12.0 - h - 18.0), Vector2(w + 40.0, h + 18.0))
		draw_rect(box, Color(0.0, 0.0, 0.0, 0.82 * shown))
		draw_rect(box, Color(1, 1, 1, 0.22 * shown), false, 1.0)
		for i in lines.size():
			var lw := f.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			draw_string(f, Vector2((size.x - lw) * 0.5, box.position.y + 28.0 + 26.0 * i), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, shown))

var main: Node
var cur: Cursor
var opts := {}
var failed := 0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.contains("="): opts[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	# The movie writer has already taken its frame size, and the app grows a small window on a
	# dense screen: put the size back, or every frame is cropped.
	var size := get_window().size
	main = load("res://main.tscn").instantiate()
	add_child(main)
	main.configure_window_scale(size.x / 1600.0)
	get_window().size = size
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	cur = Cursor.new()
	layer.add_child(cur)
	_play.call_deferred(String(opts.get("tour", "archive")))

func _process(_dt: float) -> void:
	var deck: EventDeck = main.events.deck if main != null and main.events != null else null
	var under: bool = deck != null and deck.visible and deck.caption_bg.visible
	var tall := get_viewport().get_visible_rect().size.y
	# The archive's own words fill the foot of the screen.
	if deck == null or not deck.visible: cur.floor_y = tall * 0.66
	else: cur.floor_y = deck.caption_bg.position.y if under else tall - 86.0
	# At the desk the frames and their readouts are under the middle.
	if main != null and main.observatory != null and main.observatory.active and (deck == null or not deck.visible): cur.floor_y = tall - 20.0

func _play(id: String) -> void:
	if not TOURS.TOURS.has(id):
		printerr("events_tour: no tour %s" % id)
		get_tree().quit(1)
		return
	for i in 20: await get_tree().process_frame
	for s: Array in TOURS.TOURS[id]: await _step(s)
	print("EVENTSTOUR DONE tour=%s failures=%d" % [id, failed])
	get_tree().quit(1 if failed > 0 else 0)

func wait(s: float) -> void:
	var left := s
	while left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time()

func _step(s: Array) -> void:
	match String(s[0]):
		"say": cur.caption = String(s[1])
		"wait": await wait(float(s[1]))
		"press": await _press(String(s[1]), int(s[2]) if s.size() > 2 else 0)
		"plot": await _plot(String(s[1]), Vector2(s[2], s[3]))
		# Where an expression on the run says: ["plot_at", title, text giving a Vector2].
		"plot_at":
			var ex := Expression.new()
			if ex.parse(String(s[2])) != OK: _fail("cannot read %s" % s[2])
			var at = ex.execute([], main.events.run)
			if at is Vector2: await _plot(String(s[1]), at)
			else: _fail("%s is not a place" % s[2])
		# The top of the comet's plume, where the eye would put it, in the next frame that shows one.
		"plume": await _plume()
		# Into a field of the HUD, by its id, and Enter: ["type", id, text]. A list's entry: ["choose", id, value].
		"type": await _type(String(s[1]), String(s[2]))
		"choose": await _choose(String(s[1]), String(s[2]))
		"key": _key(int(s[1]))
		# Take a frame at the Observatory's desk and wait for it.
		"expose": await _expose()
		# One of Fermi's detectors, by its row: ["strip", number].
		"strip": await _strip(int(s[1]))
		# Page through the night's pictures to the star that was not there before, and click on it.
		"newstar": await _newstar()
		"select": await _select(String(s[1]), float(s[2]), float(s[3]))
		"slide": await _slide(String(s[1]), float(s[2]))
		"look": await _drag_view(Vector2(s[1], s[2]), float(s[3]) if s.size() > 3 else 1.2)
		"zoom": await _zoom(int(s[1]), float(s[2]) if s.size() > 2 else 1.0)
		"act":
			if not main.events.run.act(String(s[1]), String(s[2]) if s.size() > 2 else ""): _fail("act %s" % str(s))
		"seed": seed(int(s[1]))
		"clicks":
			for p: Array in s[2]: await _plot(String(s[1]), Vector2(p[0], p[1]))
		# Let the clock pass to a time, by clicking the timeline there: ["jump", seconds].
		"jump":
			var tl: EventTimeline = main.events.deck.timeline
			await _click(tl.get_global_rect().position + Vector2(tl._x(tl.frac(float(s[1]))), tl.size.y - 16.0))
		# Until an expression on the run is true, or it is a failure: ["until", text, seconds at most].
		"until":
			var ex := Expression.new()
			if ex.parse(String(s[1])) != OK: _fail("cannot read %s" % s[1])
			var left := float(s[2])
			while left > 0.0 and not ex.execute([], main.events.run):
				await get_tree().process_frame
				left -= get_process_delta_time()
			if left <= 0.0: _fail("until %s" % s[1])
		"shot": await _shot(String(s[1]))
		_: _fail("step %s" % str(s))

func _fail(what: String) -> void:
	failed += 1
	printerr("events_tour: FAILED %s" % what)

func _shot(shot_name: String) -> void:
	if not opts.has("shots"): return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [opts.shots, shot_name])

# THE HAND

func _event(e: InputEvent) -> void:
	get_viewport().push_input(e, true)

func _motion(p: Vector2, held := false) -> void:
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	m.relative = p - cur.at
	if held: m.button_mask = MOUSE_BUTTON_MASK_LEFT
	cur.at = p
	_event(m)

func _button(down: bool) -> void:
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = down
	b.position = cur.at
	b.global_position = cur.at
	b.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	cur.down = down
	if down: cur.ring = 0.0
	_event(b)

func _travel(to: Vector2, held := false, secs := -1.0) -> void:
	var from := cur.at
	var T := secs if secs > 0.0 else clampf(from.distance_to(to) / 1500.0, 0.25, 0.85)
	var bow := (to - from).orthogonal() * (0.0 if held else 0.06)
	var u := 0.0
	while u < 1.0:
		await get_tree().process_frame
		u = minf(u + get_process_delta_time() / T, 1.0)
		var k := u * u * (3.0 - 2.0 * u)
		_motion(from.lerp(to, k) + bow * sin(PI * k), held)

func _click(at: Vector2) -> void:
	await _travel(at)
	await wait(0.18)
	_button(true)
	await wait(0.07)
	_button(false)
	await wait(0.25)

## Every control on screen that a player could press, with its words.
static func _words(c: Control) -> String:
	if c is TitleItem: return (c as TitleItem).text
	if c is BoxButton:
		var out := []
		for l in c.find_children("*", "Label", true, false): out.append((l as Label).text)
		return " ".join(out)
	if c is HudButton: return (c as HudButton).get_label()
	if c is OptionButton: return (c as OptionButton).text
	return ""

func _find(text: String, nth := 0) -> Control:
	var seen := nth
	var want := text.to_lower()
	for exact in [true, false]:
		for c in main.hud.find_children("*", "BaseButton", true, false):
			if not (c as Control).is_visible_in_tree() or (c as BaseButton).disabled: continue
			var w := _words(c).to_lower()
			if (w == want) if exact else (w != "" and w.contains(want)):
				if seen == 0: return c
				seen -= 1
	return null

## Bring a control inside its scrolling panel into view.
func _reveal(c: Control) -> void:
	var p := c.get_parent()
	while p != null and not p is ScrollContainer: p = p.get_parent()
	if p == null: return
	var sc := p as ScrollContainer
	var r := c.get_global_rect()
	var b := sc.get_global_rect()
	if r.position.y >= b.position.y + 8.0 and r.end.y <= b.end.y - 8.0: return
	var from := sc.scroll_vertical
	var to := from + int(r.get_center().y - b.get_center().y)
	await _travel(b.get_center())
	for i in 12:
		sc.scroll_vertical = int(lerpf(from, to, (i + 1) / 12.0))
		await get_tree().process_frame

func _press(text: String, nth: int) -> void:
	var c := _find(text, nth)
	if c == null:
		_fail("no button \"%s\"" % text)
		return
	await _reveal(c)
	await _click(c.get_global_rect().get_center())

func _find_plot(plot_title: String) -> EventPlot:
	for c in main.hud.find_children("*", "Control", true, false):
		if c is EventPlot and (c as Control).is_visible_in_tree() and ((c as EventPlot).title + " " + (c as EventPlot).name).to_lower().contains(plot_title.to_lower()): return c
	_fail("no plot \"%s\"" % plot_title)
	return null

func _plot(plot_title: String, at: Vector2) -> void:
	var p := _find_plot(plot_title)
	if p == null: return
	await _reveal(p)
	# A place along one axis only: half way up the other.
	if is_nan(at.y): at.y = (p.y0 + p.y1) * 0.5
	await _click(p.get_global_rect().position + p.to_px(at))

func _plume() -> void:
	var r = main.events.run
	for i in 8:
		var left := 8.0
		while left > 0.0 and r.shown().is_empty():
			await get_tree().process_frame
			left -= get_process_delta_time()
		var f: Dictionary = r.shown()
		var got: Dictionary = Sl9Measure.plume(f, f.reg.geom) if not f.is_empty() else {}
		if not got.is_empty() and got.km > 800.0:
			await _plot("frame", got.at)
			return
		await _press("Next", 0)
		await wait(0.4)
	_fail("no plume in any frame")

func _key(code: int, letter := 0) -> void:
	for down in [true, false]:
		var k := InputEventKey.new()
		k.keycode = code
		k.unicode = letter if down else 0
		k.pressed = down
		_event(k)

func _type(id: String, text: String) -> void:
	var e: LineEdit = main.hud.get_el(id)
	await _reveal(e)
	await _click(e.get_global_rect().get_center())
	e.select_all()
	for c in text:
		_key(0, c.unicode_at(0))
		await wait(0.05)
	await wait(0.25)
	_key(KEY_ENTER)
	await wait(0.3)

func _choose(id: String, v: String) -> void:
	var o: HudSelect = main.hud.get_el(id)
	await _reveal(o)
	await _click(o.get_global_rect().get_center())
	var p := o.get_popup()
	for i in o.options.size():
		if o.options[i][0] == v and p.visible:
			await _click(Vector2(p.position) + Vector2(minf(p.size.x * 0.5, 160.0), p.size.y * (i + 0.5) / o.options.size()))
			if o.value != v and p.visible: _fail("%s would not take %s" % [id, v])
			return
	_fail("no %s in %s" % [v, id])

func _expose() -> void:
	var desk = main.observatory.desk
	var was: Dictionary = desk.frame
	# The button's word goes with the instrument: Expose, Integrate, Read out.
	var go: Control = main.hud.get_el("obsExpose")
	await _reveal(go)
	await _click(go.get_global_rect().get_center())
	var left := 40.0
	while left > 0.0 and (desk.is_exposing() or is_same(desk.frame, was)):
		await get_tree().process_frame
		left -= get_process_delta_time()
	if left <= 0.0: _fail("no frame of %s: %s" % [desk.target.get("name", "nothing"), desk.status().get("why", "")])

func _strip(i: int) -> void:
	for c in main.hud.find_children("*", "Control", true, false):
		if c is KnCharts.Strips and (c as Control).is_visible_in_tree():
			await _reveal(c)
			await _click(c.get_global_rect().position + (c.cell(i) as Rect2).get_center())
			return
	_fail("no detectors to switch")

func _newstar() -> void:
	var r = main.events.run
	for i in 90:
		var left := 12.0
		while left > 0.0 and not r.cut.has("data"):
			await get_tree().process_frame
			left -= get_process_delta_time()
		if left <= 0.0: break
		await wait(0.25)
		var at := _odd(r.cut.data)
		if at.is_finite():
			for c in main.hud.find_children("*", "Control", true, false):
				if not (c is KnCharts.Pictures and (c as Control).is_visible_in_tree()): continue
				var cell: Rect2 = c.cell(2)
				await _click(c.get_global_rect().position + cell.position + at / float(r.cut.data.w) * cell.size)
				return
		await _press("Next galaxy", 0)
	_fail("no new star in any picture")

## A leftover as round as the stars, where nothing stood before; or INF.
func _odd(c: Dictionary) -> Vector2:
	var gone := []
	for peak in 4:
		var best := Vector2.ZERO
		var top := 0.0
		for i in c.diff.size():
			var x: float = c.diff[i] / c.noise[i]
			if x <= top: continue
			var p := Vector2(i % int(c.w) + 0.5, i / int(c.w) + 0.5)
			if gone.all(func(q): return q.distance_to(p) > 6.0):
				top = x
				best = p
		gone.append(best)
		var m: Dictionary = main.events.run.hunt.measure(c, best.x, best.y)
		if m.snr > 8.0 and m.like > 0.93 and m.before < 0.25: return best
	return Vector2.INF

func _select(plot_title: String, a: float, b: float) -> void:
	var p := _find_plot(plot_title)
	if p == null: return
	await _reveal(p)
	var o := p.get_global_rect().position + Vector2(0.0, p.box().get_center().y)
	await _travel(o + Vector2(p.px(a), 0.0))
	_button(true)
	await _travel(o + Vector2(p.px(b), 0.0), true, 0.7)
	_button(false)
	await wait(0.2)

func _slide(text: String, v: float) -> void:
	for s in main.hud.find_children("*", "Range", true, false):
		if not s is HudSlider or not (s as Control).is_visible_in_tree(): continue
		var label := ""
		for l in s.get_parent().find_children("*", "Label", true, false): label += (l as Label).text + " "
		if not label.to_lower().contains(text.to_lower()): continue
		await _reveal(s)
		var r := (s as Control).get_global_rect()
		var x := func(q: float) -> float: return r.position.x + 6.0 + (q - s.min_value) / (s.max_value - s.min_value) * (r.size.x - 12.0)
		await _travel(Vector2(x.call(s.value), r.get_center().y))
		_button(true)
		await _travel(Vector2(x.call(v), r.get_center().y), true, 0.6)
		_button(false)
		await wait(0.2)
		return
	_fail("no slider \"%s\"" % text)

func _drag_view(by: Vector2, secs: float) -> void:
	await _travel(Vector2(660, 480))
	_button(true)
	await _travel(cur.at + by, true, secs)
	_button(false)

func _zoom(notches: int, secs: float) -> void:
	await _travel(Vector2(660, 480))
	for i in absi(notches):
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_WHEEL_UP if notches < 0 else MOUSE_BUTTON_WHEEL_DOWN
		b.pressed = true
		b.factor = 1.0
		b.position = cur.at
		b.global_position = cur.at
		_event(b)
		await wait(secs / absi(notches))
