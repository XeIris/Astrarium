class_name EventPlot
extends HudCanvas

# The plots of the event consoles: axes with round ticks (linear or log, either flipped),
# and lines, points with error bars, bands, bars, images and markers in data coordinates.
# A drag along x can select a stretch, a click reports where it fell.

signal picked(x: float, y: float)
signal selected(x0: float, x1: float)
signal hovered(x: float, y: float)

const GRID := Color(1, 1, 1, 0.06)
const FRAME := Color(1, 1, 1, 0.22)
const INK := HudTheme.TEXT
const DIM := HudTheme.TEXT_DIM
const BLUE := HudTheme.ACCENT_2
const AMBER := Color(1.0, 0.76, 0.38)
const RED := HudTheme.WARN
const GREEN := Color(0.56, 0.88, 0.75)
const VIOLET := Color(0.78, 0.66, 1.0)

var x0 := 0.0
var x1 := 1.0
var y0 := 0.0
var y1 := 1.0
var log_x := false
var log_y := false
var x_label := ""
var y_label := ""
var title := ""
## Tick text: Callable(value) -> String; unset uses a plain number.
var x_text := Callable()
var y_text := Callable()
## "" (none), "pick" (a click) or "select" (a drag along x).
var mode := ""
## [{kind, …}] drawn in order. line/points/bars: pts (PackedVector2Array), col, w, err
## (PackedFloat32Array, half-heights), label. band: pts upper, lo lower. vline/hline: at, label.
## vspan: from, to. image: tex, rect (Rect2 in data coordinates). text: at (Vector2), text.
var items: Array = []
var pad := [8.0, 10.0, 26.0, 40.0]   # top, right, bottom, left
var _sel := [NAN, NAN]
var _press := false
var _names: Array[Rect2] = []

func _init(asp := 0.6, h := -1.0) -> void:
	super(asp, h, Color(0, 0, 0, 0.35), HudTheme.CLEAR)

func set_mode(m: String) -> EventPlot:
	mode = m
	mouse_filter = Control.MOUSE_FILTER_STOP if m != "" else Control.MOUSE_FILTER_IGNORE
	mouse_default_cursor_shape = Control.CURSOR_CROSS if m != "" else Control.CURSOR_ARROW
	return self

func range_x(a: float, b: float, lg := false) -> EventPlot:
	x0 = a; x1 = b; log_x = lg
	return self

func range_y(a: float, b: float, lg := false) -> EventPlot:
	y0 = a; y1 = b; log_y = lg
	return self

func show_items(list: Array) -> void:
	items = list
	queue_redraw()

func box() -> Rect2:
	return Rect2(pad[3], pad[0], maxf(size.x - pad[3] - pad[1], 1.0), maxf(size.y - pad[0] - pad[2], 1.0))

static func _f(v: float, a: float, b: float, lg: bool) -> float:
	if lg: return (log(maxf(v, 1e-300)) - log(a)) / (log(b) - log(a))
	return (v - a) / (b - a)

func px(x: float) -> float:
	var r := box()
	return r.position.x + _f(x, x0, x1, log_x) * r.size.x

func py(y: float) -> float:
	var r := box()
	return r.end.y - _f(y, y0, y1, log_y) * r.size.y

func to_px(p: Vector2) -> Vector2:
	return Vector2(px(p.x), py(p.y))

func to_data(p: Vector2) -> Vector2:
	var r := box()
	var u := (p.x - r.position.x) / r.size.x
	var v := (r.end.y - p.y) / r.size.y
	return Vector2(x0 * pow(x1 / x0, u) if log_x else lerpf(x0, x1, u), y0 * pow(y1 / y0, v) if log_y else lerpf(y0, y1, v))

## Round values between `a` and `b`, about `n` of them (decades on a log axis).
static func ticks(a: float, b: float, n: int, lg := false) -> Array:
	var lo := minf(a, b)
	var hi := maxf(a, b)
	var out := []
	if lg:
		var d0 := ceili(U.log10(lo) - 1e-6)
		var d1 := floori(U.log10(hi) + 1e-6)
		var every := maxi(ceili(float(d1 - d0 + 1) / n), 1)
		for d in range(d0, d1 + 1):
			if posmod(d, every) == 0: out.append(pow(10.0, d))
		if out.size() < 2:
			for d in range(floori(U.log10(lo)), ceili(U.log10(hi)) + 1):
				for k in [1.0, 2.0, 5.0]:
					var v: float = k * pow(10.0, d)
					if v >= lo * 0.999 and v <= hi * 1.001 and not out.has(v): out.append(v)
			out.sort()
		return out
	var raw := (hi - lo) / maxf(n, 1.0)
	if raw <= 0.0: return out
	var p := pow(10.0, floorf(U.log10(raw)))
	var step := p
	for k in [1.0, 2.0, 5.0, 10.0]:
		if p * k >= raw * 0.999:
			step = p * k
			break
	# One label gives no scale: go finer until there are two.
	for k in [1.0, 0.5, 0.2, 0.1]:
		out.clear()
		var i := ceili(lo / (step * k) - 1e-6)
		while i * step * k <= hi + step * 1e-6:
			out.append(i * step * k)
			i += 1
		if out.size() > 1: break
	return out

static func plain(v: float) -> String:
	var a := absf(v)
	if a == 0.0: return "0"
	if a >= 1e5 or a < 1e-3:
		var e := floori(U.log10(a) + 1e-9)
		var m := v / pow(10.0, e)
		return ("10" if absf(m - 1.0) < 1e-6 else "%s×10" % _short(snappedf(m, 0.01))) + _sup(e)
	return _short(snappedf(v, pow(10.0, floorf(U.log10(a)) - 3.0)))

static func _short(v: float) -> String:
	return String.num(v).trim_suffix(".0")

static func _sup(e: int) -> String:
	var out := ""
	for ch in str(e): out += {"-": "⁻", "0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴", "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹"}[ch]
	return out

func _text(p: Vector2, s: String, fs: float, col: Color, align := 0, up := false) -> void:
	var st := HudTheme.style({"fs": fs, "ls": 0.4})
	var f := HudTheme.text_font(st)
	var n := HudTheme.px(fs * HudTheme.UI_SCALE)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
	var at := p - Vector2(w * 0.5 if align == 1 else w if align == 2 else 0.0, 0.0)
	if up:
		draw_set_transform(p, -PI * 0.5)
		draw_string(f, Vector2(-w * 0.5, 0.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, n, col)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, n, col)

## A point's name on whichever side of it is still free of other names.
func _clear_text(p: Vector2, it: Dictionary) -> void:
	var fs := float(it.get("fs", 8.5))
	var n := HudTheme.px(fs * HudTheme.UI_SCALE)
	var size := HudTheme.text_font(HudTheme.style({"fs": fs, "ls": 0.4})).get_string_size(String(it.text), HORIZONTAL_ALIGNMENT_LEFT, -1, n)
	var pick := Rect2()
	for at: Vector2 in [Vector2(7, -5), Vector2(7, 5 + n), Vector2(-7 - size.x, -5), Vector2(-7 - size.x, 5 + n), Vector2(7, -7 - n), Vector2(7, 7 + 2 * n)]:
		var r := Rect2(p + at - Vector2(0.0, n), Vector2(size.x, n + 1.0))
		if pick.size == Vector2.ZERO: pick = r
		if box().encloses(r) and not _names.any(func(q: Rect2): return q.intersects(r)):
			pick = r
			break
	_names.append(pick)
	_text(pick.position + Vector2(0.0, n), String(it.text), fs, it.get("col", INK))

func _draw_content() -> void:
	_names.clear()
	var r := box()
	for v: float in ticks(x0, x1, maxi(int(r.size.x / 70.0), 2), log_x):
		var x := roundf(px(v)) + 0.5
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), GRID)
		_text(Vector2(x, r.end.y + 12.0), x_text.call(v) if x_text.is_valid() else plain(v), 8.0, DIM, 1)
	for v: float in ticks(y0, y1, maxi(int(r.size.y / 34.0), 2), log_y):
		var y := roundf(py(v)) + 0.5
		draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), GRID)
		_text(Vector2(r.position.x - 5.0, y + 3.0), y_text.call(v) if y_text.is_valid() else plain(v), 8.0, DIM, 2)
	if x_label != "": _text(Vector2(r.get_center().x, size.y - 3.0), x_label, 8.5, DIM, 1)
	if y_label != "": _text(Vector2(10.0, r.get_center().y), y_label, 8.5, DIM, 0, true)
	for it: Dictionary in items: _draw_item(it, r)
	if not is_nan(_sel[0]):
		var a := clampf(px(_sel[0]), r.position.x, r.end.x)
		var b := clampf(px(_sel[1]), r.position.x, r.end.x)
		draw_rect(Rect2(minf(a, b), r.position.y, absf(b - a), r.size.y), Color(BLUE, 0.16))
	draw_rect(r, FRAME, false, 1.0)
	if title != "": _text(r.position + Vector2(7.0, 13.0), title, 9.0, INK)

func _draw_item(it: Dictionary, r: Rect2) -> void:
	var col: Color = it.get("col", BLUE)
	match String(it.kind):
		"line":
			# Clipped to the box in x by the caller's data; in y here.
			var run := PackedVector2Array()
			for p: Vector2 in it.pts:
				var q := to_px(p)
				if q.is_finite() and q.x >= r.position.x - 1.0 and q.x <= r.end.x + 1.0:
					run.append(Vector2(q.x, clampf(q.y, r.position.y, r.end.y)))
				elif run.size() > 1:
					draw_polyline(run, col, float(it.get("w", 1.3)), true)
					run = PackedVector2Array()
				else: run = PackedVector2Array()
			if run.size() > 1: draw_polyline(run, col, float(it.get("w", 1.3)), true)
		"points":
			var err: PackedFloat32Array = it.get("err", PackedFloat32Array())
			var pts: PackedVector2Array = it.pts
			for i in pts.size():
				var q := to_px(pts[i])
				if not r.grow(1.0).has_point(q): continue
				if i < err.size():
					var a := clampf(py(pts[i].y - err[i]), r.position.y, r.end.y)
					var b := clampf(py(pts[i].y + err[i]), r.position.y, r.end.y)
					draw_line(Vector2(q.x, a), Vector2(q.x, b), Color(col, 0.6), 1.0)
				draw_circle(q, float(it.get("w", 2.2)), col, not it.get("open", false), 1.0 if it.get("open", false) else -1.0, true)
		"bars":
			var half: float = it.get("half", 0.0)
			var base := clampf(py(y0 if log_y else maxf(0.0, minf(y0, y1))), r.position.y, r.end.y)
			for p: Vector2 in it.pts:
				var a := clampf(px(p.x - half), r.position.x, r.end.x)
				var b := clampf(px(p.x + half), r.position.x, r.end.x)
				var y := clampf(py(p.y), r.position.y, r.end.y)
				if b > a: draw_rect(Rect2(a, minf(y, base), maxf(b - a - 0.5, 0.7), absf(base - y)), col)
		"band":
			var hi: PackedVector2Array = it.pts
			var lo: PackedVector2Array = it.lo
			var poly := PackedVector2Array()
			for p in hi: poly.append(to_px(p).clamp(r.position, r.end))
			for i in range(lo.size() - 1, -1, -1): poly.append(to_px(lo[i]).clamp(r.position, r.end))
			if poly.size() > 3 and not Geometry2D.triangulate_polygon(poly).is_empty(): draw_colored_polygon(poly, col)
		"vline":
			var x := px(float(it.at))
			if x < r.position.x - 1.0 or x > r.end.x + 1.0: return
			draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), col, float(it.get("w", 1.0)), true)
			if it.has("label"): _text(Vector2(x + 4.0, r.position.y + 11.0 + 11.0 * int(it.get("row", 0))), String(it.label), 8.0, col)
		"hline":
			var y := py(float(it.at))
			if y < r.position.y - 1.0 or y > r.end.y + 1.0: return
			draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), col, float(it.get("w", 1.0)), true)
			if it.has("label"): _text(Vector2(r.end.x - 4.0, y - 4.0), String(it.label), 8.0, col, 2)
		"vspan":
			var a := clampf(px(float(it.from)), r.position.x, r.end.x)
			var b := clampf(px(float(it.to)), r.position.x, r.end.x)
			draw_rect(Rect2(a, r.position.y, b - a, r.size.y), col)
		"image":
			var d: Rect2 = it.rect
			var a := to_px(Vector2(d.position.x, d.end.y))
			var b := to_px(Vector2(d.end.x, d.position.y))
			draw_texture_rect(it.tex, Rect2(a, b - a).abs(), false, it.get("tint", Color.WHITE))
		"text":
			if it.get("clear", false): _clear_text(to_px(it.at), it)
			else: _text(to_px(it.at) + it.get("off", Vector2.ZERO), String(it.text), float(it.get("fs", 8.5)), it.get("col", INK), int(it.get("align", 0)))

func clear_selection() -> void:
	_sel = [NAN, NAN]
	queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if mode == "": return
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var d := to_data(e.position)
		if e.pressed:
			if not box().grow(4.0).has_point(e.position): return
			_press = true
			if mode == "select": _sel = [d.x, d.x]
			else: picked.emit(d.x, d.y)
		elif _press:
			_press = false
			if mode == "select" and absf(px(_sel[1]) - px(_sel[0])) > 3.0:
				selected.emit(minf(_sel[0], _sel[1]), maxf(_sel[0], _sel[1]))
			elif mode == "select": clear_selection()
		queue_redraw()
		accept_event()
	elif e is InputEventMouseMotion:
		var d := to_data(e.position)
		if _press and mode == "select":
			_sel[1] = d.x
			queue_redraw()
		hovered.emit(d.x, d.y)
