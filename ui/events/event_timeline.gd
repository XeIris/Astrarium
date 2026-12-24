class_name EventTimeline
extends Control

# The event's clock as a line: stretches of time each given a share of the width
# (EventRun.timeline().segments), the marks on it, and where the clock is. A click ahead of
# the clock lets the time pass to there; nothing goes back, because nobody could.

signal skip(t: float)

const INK := Color(1, 1, 1, 0.75)
var spec := {"t0": 0.0, "t1": 1.0, "segments": [[0.0, 1.0, 1.0]], "marks": []}
var now := 0.0
var clock: EventClock
var _hover := -1.0
var _f: Font

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_f = HudTheme.text_font(HudTheme.style({"fs": 8.5, "ls": 0.6}))
	mouse_exited.connect(func(): _hover = -1.0; queue_redraw())

## Where `t` falls along the line, 0–1.
func frac(t: float) -> float:
	var total := 0.0
	for s: Array in spec.segments: total += float(s[2])
	var at := 0.0
	for s: Array in spec.segments:
		if t <= float(s[1]): return (at + clampf((t - float(s[0])) / maxf(float(s[1]) - float(s[0]), 1e-12), 0.0, 1.0) * float(s[2])) / total
		at += float(s[2])
	return 1.0

func time_at(f: float) -> float:
	var total := 0.0
	for s: Array in spec.segments: total += float(s[2])
	var want := clampf(f, 0.0, 1.0) * total
	for s: Array in spec.segments:
		if want <= float(s[2]): return lerpf(float(s[0]), float(s[1]), want / maxf(float(s[2]), 1e-12))
		want -= float(s[2])
	return float(spec.t1)

func show_time(t: float, s: Dictionary) -> void:
	now = t
	spec = s
	queue_redraw()

func _x(f: float) -> float:
	return 6.0 + f * (size.x - 12.0)

func _draw() -> void:
	var y := size.y - 16.0
	draw_line(Vector2(6.0, y), Vector2(size.x - 6.0, y), Color(1, 1, 1, 0.2), 1.0)
	var x := _x(frac(now))
	draw_line(Vector2(6.0, y), Vector2(x, y), INK, 2.0)
	# A change of scale is a tick across the line, or its marks would seem evenly timed.
	var total := 0.0
	for s: Array in spec.segments: total += float(s[2])
	var at := 0.0
	for s: Array in spec.segments:
		at += float(s[2])
		if at < total - 1e-6: draw_line(Vector2(_x(at / total), y - 3.0), Vector2(_x(at / total), y + 4.0), Color(1, 1, 1, 0.35), 1.0)
	var n := HudTheme.px(8.5 * HudTheme.UI_SCALE)
	var ends := [-1e9, -1e9]
	for m: Dictionary in spec.marks:
		var past := now >= float(m.t)
		if m.get("hidden", false) and not past: continue
		var mx := _x(frac(float(m.t)))
		var col := Color(1.0, 0.76, 0.38, 0.95 if past else 0.6)
		draw_colored_polygon(PackedVector2Array([Vector2(mx, y - 5), Vector2(mx + 4, y), Vector2(mx, y + 5), Vector2(mx - 4, y)]), col)
		var text := String(m.label)
		var w := _f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
		var tx := clampf(mx - w * 0.5, 0.0, maxf(size.x - w, 0.0))
		# Two rows of labels; one that fits neither goes without, and keeps its tooltip.
		for row in 2:
			if tx > float(ends[row]) + 10.0:
				ends[row] = tx + w
				draw_string(_f, Vector2(tx, y - 10.0 - row * 13.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, n, Color(1, 1, 1, 0.8 if past else 0.5))
				break
	draw_circle(Vector2(x, y), 4.5, Color.WHITE, true, -1.0, true)
	if _hover >= 0.0:
		var hx := _x(_hover)
		draw_line(Vector2(hx, y - 7.0), Vector2(hx, y + 7.0), Color(HudTheme.ACCENT_2, 0.8), 1.0)
		if clock != null:
			var s := clock.stamp(time_at(_hover), 0)
			var w := _f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
			draw_string(_f, Vector2(clampf(hx - w * 0.5, 0.0, size.x - w), size.y - 1.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, n, HudTheme.ACCENT_2)

## The mark under the pointer, or {}.
func _mark_at(x: float) -> Dictionary:
	for m: Dictionary in spec.marks:
		if m.get("hidden", false) and now < float(m.t): continue
		if absf(_x(frac(float(m.t))) - x) < 8.0: return m
	return {}

func _get_tooltip(p: Vector2) -> String:
	var m := _mark_at(p.x)
	return "" if m.is_empty() else "%s\n%s" % [m.label, m.get("tip", "")]

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_hover = clampf((e.position.x - 6.0) / maxf(size.x - 12.0, 1.0), 0.0, 1.0)
		queue_redraw()
	elif e is InputEventMouseButton and e.pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var m := _mark_at(e.position.x)
		skip.emit(float(m.t) if not m.is_empty() else time_at(clampf((e.position.x - 6.0) / maxf(size.x - 12.0, 1.0), 0.0, 1.0)))
		accept_event()
