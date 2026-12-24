class_name EventDeck
extends Control

# The controls round a running event: the clock and views along the top, stations and the
# log on the left, the instrument on the right, the timeline and its rates along the bottom.
# The world shows in between; Data gives the instrument the whole frame instead.

signal archive()
signal view_chosen(view: String)
signal station_chosen(key: String)
signal rate_chosen(rate: float)
signal follow_chosen()
signal skip(t: float)
signal again(new_seed: bool)

const TITLE := {"fs": 13.0, "ls": 2.4, "up": true, "c": HudTheme.ACCENT}
const SUB := {"fs": 9.5, "c": HudTheme.TEXT_DIM, "ls": 0.6}
const CLOCK := {"fs": 19.0, "ls": 1.0, "c": HudTheme.ACCENT}
const LOG_T := {"fs": 9.0, "c": HudTheme.TEXT_DIM}
const LOG := {"fs": 10.0, "c": HudTheme.TEXT, "lh": 1.4}
const HINT := {"fs": 10.5, "c": HudTheme.ACCENT_2, "lh": 1.45}
const LEFT_W := 268.0
const TOP_H := 58.0
const FOOT_H := 78.0
const GAP := 12.0

var run: EventRun
var top: Panel
var foot: Panel
var left: HudPanel
var right: HudPanel
var back_b: HudButton
var title: Label
var sub: Label
var clock_l: Label
var offset_l: Label
var views := {}
var tabs: HudRow
var timeline: EventTimeline
var rate_row: HudRow
var rate_b := {}
var follow_b: HudButton
var rate_l: Label
var console: EventConsole
var curtain: ColorRect
var labels: Control
var caption: Prose
var caption_bg: ColorRect
var station_box: HudStack
var hint_l: Prose
var result_box: HudStack
var log_box: HudStack
var _log_n := -1
var _station_key := ""
var _station_b := {}
var _result_key := ""
var _acc := 0.0
var _wide := false

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	# Under everything: the Data view covers the world with it.
	curtain = ColorRect.new()
	curtain.color = Color(0.016, 0.02, 0.031)
	curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(curtain)
	labels = Control.new()
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	labels.draw.connect(_draw_labels)
	add_child(labels)
	caption_bg = ColorRect.new()
	caption_bg.color = Color(0.0, 0.0, 0.0, 0.5)
	caption_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caption_bg)
	caption = Hud.label(self, "", {"fs": 10.0, "c": HudTheme.TEXT, "lh": 1.45}, true) as Prose
	top = _bar()
	foot = _bar()
	left = HudPanel.new([13, 13, 13, 13])
	add_child(left)
	right = HudPanel.new([14, 16, 16, 16])
	add_child(right)
	back_b = HudButton.new("Console", "‹ Archive", "Leave this event for the list")
	back_b.pressed.connect(func(): archive.emit())
	add_child(back_b)
	title = Hud.label(self, "", TITLE)
	sub = Hud.label(self, "", SUB)
	clock_l = Hud.label(self, "", CLOCK)
	offset_l = Hud.label(self, "", SUB)
	tabs = HudRow.new(6.0)
	add_child(tabs)
	for v in [["site", "Station", "Stand at the instrument, under the sky it had"], ["source", "Source", "The event itself, close up"], ["data", "Instrument", "The instrument, full frame"]]:
		var b := HudButton.new("Console", String(v[1]), String(v[2]))
		b.pressed.connect(func(): view_chosen.emit(v[0]))
		tabs.add_child(b)
		views[v[0]] = b
	timeline = EventTimeline.new()
	timeline.skip.connect(func(t): skip.emit(t))
	add_child(timeline)
	rate_row = HudRow.new(5.0)
	add_child(rate_row)
	rate_l = Hud.label(self, "", SUB)
	station_box = HudStack.new(false)
	hint_l = Hud.label(null, "", HINT, true) as Prose
	result_box = HudStack.new(false)
	log_box = HudStack.new(false)
	_head(left.body, "Stations", true)
	left.body.add_child(station_box)
	_head(left.body, "Next")
	left.body.add_child(hint_l)
	_head(left.body, "Your measurements")
	left.body.add_child(result_box)
	_head(left.body, "Log")
	left.body.add_child(log_box)

func _bar() -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(HudTheme.PANEL, 0.86)
	sb.border_color = HudTheme.BORDER
	p.add_theme_stylebox_override("panel", sb)
	add_child(p)
	return p

func _head(parent: Node, text: String, first := false) -> void:
	var f := Hud.frame(Hud.label(null, text, Hud.H3), {"bw": 0, "bb": 1, "bc": HudTheme.BORDER, "pad": [0, 0, 6, 0]})
	parent.add_child(HudStack.m(f, 0.0 if first else 18.0, 8.0))

func open(r: EventRun) -> void:
	run = r
	visible = true
	title.text = String(r.meta.title).to_upper()
	sub.text = String(r.meta.where)
	timeline.clock = r.clock
	_log_n = -1
	_station_key = ""
	_station_b.clear()
	_result_key = ""
	for c in rate_row.get_children():
		rate_row.remove_child(c)
		c.queue_free()
	rate_b.clear()
	var stop := HudButton.new("TimeBtn", "❚❚", "Hold the clock (space)")
	stop.pressed.connect(func(): rate_chosen.emit(0.0))
	rate_row.add_child(stop)
	rate_b[0.0] = stop
	for row: Array in r.rates():
		var b := HudButton.new("TimeBtn", String(row[0]), EventClock.rate_text(float(row[1])))
		b.pressed.connect(func(): rate_chosen.emit(float(row[1])))
		rate_row.add_child(b)
		rate_b[float(row[1])] = b
	follow_b = HudButton.new("TimeBtn", "Follow", "Quick where nothing happens, slow where the event is")
	follow_b.pressed.connect(func(): follow_chosen.emit())
	rate_row.add_child(follow_b)
	for b: HudButton in rate_row.get_children(): b.custom_minimum_size.x = b.get_combined_minimum_size().x + 14.0
	mount_console()
	_layout()
	sync()

func close() -> void:
	visible = false
	run = null
	_drop_console()

func _drop_console() -> void:
	if console != null:
		right.body.remove_child(console)
		console.queue_free()
		console = null

func mount_console() -> void:
	_drop_console()
	console = run.build_console()
	right.body.add_child(console)
	_wide = run.view == "data"
	_layout()
	console.open(run, _wide)

func set_view(v: String) -> void:
	for k in views: (views[k] as HudButton).set_active(k == v)
	curtain.visible = v == "data"
	if (v == "data") != _wide: mount_console()
	_layout()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED: _layout()

func _layout() -> void:
	var W := size.x
	var H := size.y
	if W <= 0.0: return
	curtain.position = Vector2.ZERO
	curtain.size = size
	labels.position = Vector2.ZERO
	labels.size = size
	top.position = Vector2.ZERO
	top.size = Vector2(W, TOP_H)
	foot.position = Vector2(0, H - FOOT_H)
	foot.size = Vector2(W, FOOT_H)
	back_b.size = back_b.get_combined_minimum_size()
	back_b.position = Vector2(14.0, (TOP_H - back_b.size.y) * 0.5)
	var x := back_b.position.x + back_b.size.x + 18.0
	title.position = Vector2(x, 10.0)
	sub.position = Vector2(x, 33.0)
	tabs.size = tabs.get_combined_minimum_size()
	tabs.position = Vector2(W - 14.0 - tabs.size.x, (TOP_H - tabs.size.y) * 0.5)
	clock_l.reset_size()
	offset_l.reset_size()
	# Centred, unless the title or the tabs need the room.
	var cx := clampf(W * 0.5, x + title.get_combined_minimum_size().x + 24.0 + 130.0, tabs.position.x - 150.0)
	clock_l.position = Vector2(cx - 128.0, 7.0)
	offset_l.position = Vector2(cx - 128.0, 34.0)
	rate_row.size = rate_row.get_combined_minimum_size()
	rate_row.position = Vector2(14.0, H - FOOT_H + 12.0)
	rate_l.position = Vector2(16.0, H - 24.0)
	var tx := maxf(rate_row.position.x + rate_row.size.x + 26.0, 250.0)
	timeline.position = Vector2(tx, H - FOOT_H + 6.0)
	timeline.size = Vector2(W - tx - 20.0, FOOT_H - 10.0)
	var y0 := TOP_H + GAP
	var room := H - TOP_H - FOOT_H - GAP * 2.0
	left.position = Vector2(14.0, y0)
	left.size = Vector2(LEFT_W, 0.0)
	left.size = Vector2(LEFT_W, minf(left.natural_height(), room))
	var rx := 14.0 + LEFT_W + GAP
	var rw := W - rx - 14.0
	if not _wide:
		rw = clampf(W * 0.34, 400.0, 620.0)
		rx = W - 14.0 - rw
	right.position = Vector2(rx, y0)
	right.size = Vector2(rw, 0.0)
	right.size = Vector2(rw, room if _wide else minf(right.natural_height(), room))
	var cw := maxf(minf(rx - (14.0 + LEFT_W) - 60.0, 620.0), 120.0)
	caption.visible = caption.said() != "" and not _wide
	caption.size = Vector2(cw, 0.0)
	var ch := caption.get_combined_minimum_size().y
	caption.size = Vector2(cw, ch)
	caption.position = Vector2(14.0 + LEFT_W + 22.0, H - FOOT_H - 18.0 - ch)
	caption_bg.visible = caption.visible
	caption_bg.position = caption.position - Vector2(10.0, 7.0)
	caption_bg.size = caption.size + Vector2(20.0, 14.0)

## Where the middle of the uncovered frame is, as a share of the half width from the centre.
func free_centre() -> float:
	if _wide or size.x <= 0.0: return 0.0
	return clampf((left.position.x + left.size.x + right.position.x) / size.x - 1.0, -0.5, 0.5)

func _process(dt: float) -> void:
	if not visible or run == null: return
	_acc += dt
	if console != null: console.tick(dt)
	clock_l.text = run.clock.stamp(NAN, _decimals()) + " UTC"
	offset_l.text = EventClock.offset_text(run.clock.t) + String(run.meta.get("zero", ""))
	timeline.show_time(run.clock.t, run.timeline())
	labels.queue_redraw()
	if _acc >= 0.1:
		_acc = 0.0
		sync()
	_layout()

## Decimals of a second worth showing at this rate.
func _decimals() -> int:
	var r := run.clock.shown
	if absf(run.clock.t) > 86400.0 or r >= 60.0: return 0
	return 3 if r < 2.0 else 1

func sync() -> void:
	if run == null: return
	if console != null: console.sync()
	_sync_stations()
	_sync_results()
	_sync_log()
	var h := run.hint()
	if hint_l.said() != h: hint_l.say(h)
	var c := run.events.caption()
	if caption.said() != c: caption.say(c)
	for r: float in rate_b: (rate_b[r] as HudButton).set_active(not run.clock.follow and (run.clock.rate == r if not run.clock.held else r == 0.0))
	follow_b.set_active(run.clock.follow and not run.clock.held)
	rate_l.text = EventClock.rate_text(run.clock.shown if not run.clock.held else 0.0)
	for v in views: (views[v] as HudButton).set_active(v == run.view)
	(views.source as HudButton).visible = run.meta.get("has_source", true)

func _sync_stations() -> void:
	var rows := run.stations()
	var key := str(rows) + run.station
	if key == _station_key: return
	_station_key = key
	# A countdown changes every second, and a click lost with its button would do nothing.
	if _station_b.size() == rows.size() and rows.all(func(s): return _station_b.has(String(s.key))):
		for s: Dictionary in rows:
			var had: Array = _station_b[String(s.key)]
			(had[0] as BoxButton).set_active(String(s.key) == run.station)
			_station_status(had[1], s)
		return
	_clear(station_box)
	_station_b.clear()
	for s: Dictionary in rows:
		var content := VBoxContainer.new()
		content.add_theme_constant_override("separation", 1)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var b := BoxButton.new("Craft", content, String(s.get("tip", s.where)))
		Hud.label(content, String(s.name), {"fs": 11.0, "c": HudTheme.ACCENT})
		var l := Hud.label(content, "", {"fs": 9.5})
		_station_status(l, s)
		_station_b[String(s.key)] = [b, l]
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.set_active(String(s.key) == run.station)
		b.pressed.connect(func(): station_chosen.emit(String(s.key)))
		station_box.add_child(HudStack.m(b, 0.0, 5.0))

static func _station_status(l: Label, s: Dictionary) -> void:
	l.text = String(s.status)
	HudTheme.apply_label(l, {"fs": 9.5, "c": HudTheme.TEXT_DIM if s.get("ok", true) else HudTheme.WARN})

func _sync_results() -> void:
	var rows := run.results()
	var key := str(run.measured)
	if key == _result_key and result_box.get_child_count() > 0: return
	_result_key = key
	_clear(result_box)
	for r: Dictionary in rows:
		var m: Dictionary = run.measured.get(r.key, {})
		var h := Hud.hbox(result_box, 6.0, 0.0, 1.0)
		var k := Hud.label(h, String(r.label), {"fs": 10.0, "c": HudTheme.TEXT_DIM}, true)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		k.mouse_filter = Control.MOUSE_FILTER_PASS
		k.tooltip_text = String(r.get("tip", r.get("source", "")))
		Hud.label(h, value_text(m.value, m.sigma, r) if not m.is_empty() else "—", {"fs": 11.0, "c": HudTheme.ACCENT})
		# The published value stays covered until there is something to hold against it.
		var off := EventRun.off_by(r, m)
		if not m.is_empty():
			var line := "published %s" % value_text(float(r.published), r.get("sigma", 0.0), r) if not is_nan(float(r.published)) else String(r.get("source", ""))
			if not is_nan(off): line += " · %.1fσ off" % off
			var p := Hud.label(result_box, line, {"fs": 9.0, "c": HudTheme.TEXT_DIM if is_nan(off) or off < 3.0 else HudTheme.WARN}, true)
			HudStack.m(p, 0.0, 6.0)
		else: HudStack.m(h, 0.0, 6.0)

static func _grouped(v: float) -> String:
	var s := str(roundi(absf(v)))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(-3)
	return ("−" if v < 0.0 else "") + s + out

static func value_text(v: float, s: Variant, r: Dictionary) -> String:
	var d: int = r.get("digits", 1)
	var out := "%.*f" % [d, v] if absf(v) < 1e4 else _grouped(v)
	if s is Array: out += " +%.*f −%.*f" % [d, float(s[1]), d, float(s[0])]
	elif float(s) > 0.0: out += " ± %.*f" % [d, float(s)]
	return out + (" " + String(r.unit) if String(r.get("unit", "")) != "" else "")

func _sync_log() -> void:
	if run.log.size() == _log_n: return
	_log_n = run.log.size()
	_clear(log_box)
	for i in mini(_log_n, 40):
		var e: Dictionary = run.log[_log_n - 1 - i]
		var col: Color = {"event": Color(1.0, 0.76, 0.38), "good": Color(0.56, 0.88, 0.75), "bad": HudTheme.WARN}.get(e.kind, HudTheme.TEXT)
		Hud.label(log_box, run.clock.stamp(float(e.t), 0).substr(5), LOG_T)
		HudStack.m(Hud.label(log_box, String(e.text), U.merged(LOG, {"c": col}), true), 0.0, 7.0)

static func _clear(box: Node) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()

## Names pinned to things in the source view.
func _draw_labels() -> void:
	if run == null or run.events.view == null or _wide: return
	var v := run.events.view
	var cam: Camera3D = run.stage.pipe.scene_cam
	var f := HudTheme.text_font(HudTheme.style({"fs": 9.5, "ls": 0.8}))
	var n := HudTheme.px(9.5 * HudTheme.UI_SCALE)
	var tn := tan(deg_to_rad(cam.fov) * 0.5)
	for l: Dictionary in v.labels():
		var p: Vector3 = cam.transform.basis.transposed() * ((l.at as Vector3) + v.root.position)
		if p.z > -1e-6: continue
		var s := Vector2((p.x / (-p.z * tn * size.x / size.y) + 1.0) * 0.5 * size.x, (1.0 - p.y / (-p.z * tn)) * 0.5 * size.y)
		if s.x < left.position.x + LEFT_W + 8.0 or s.x > right.position.x - 8.0 or s.y < TOP_H + 10.0 or s.y > size.y - FOOT_H - 10.0: continue
		var col := Color(l.get("col", HudTheme.ACCENT_2), 0.95)
		var side: Vector2 = l.get("side", Vector2(1, -1))
		labels.draw_line(s + side * 5.0, s + side * 20.0, Color(col, 0.5), 1.0, true)
		for part: Array in [[String(l.text), -20.0, n, col], [String(l.get("sub", "")), -7.0, n - 1, Color(1, 1, 1, 0.7)]]:
			if part[0] == "": continue
			# Outlined, since a source can be brighter than its label.
			var at := s + Vector2(24.0 if side.x > 0.0 else -24.0 - f.get_string_size(part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, part[2]).x, part[1] + (0.0 if side.y < 0.0 else 38.0))
			labels.draw_string_outline(f, at, part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, part[2], 4, Color(0, 0, 0, 0.75))
			labels.draw_string(f, at, part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, part[2], part[3])
