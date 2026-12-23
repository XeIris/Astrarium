class_name M87Charts
extends RefCounted

# What the M87 console draws for itself: the forecast table, the globe as M87 sees it with
# the baselines on it, and the map of the sky a click puts CLEAN windows on.

static func text(c: CanvasItem, p: Vector2, s: String, fs: float, col: Color, align := 0) -> void:
	var f := HudTheme.text_font(HudTheme.style({"fs": fs, "ls": 0.4}))
	var n := HudTheme.px(fs * HudTheme.UI_SCALE)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
	c.draw_string(f, p - Vector2(w * 0.5 if align == 1 else w if align == 2 else 0.0, 0.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, n, col)

## Good air to bad for a station: 0 at its median opacity or better, 1 at two and a half times.
static func air_colour(key: String, tau: float) -> Color:
	var x := clampf((tau / float(EhtArray.TAU_REF[key]) - 1.0) / 1.5, 0.0, 1.0)
	return EventPlot.GREEN.lerp(EventPlot.AMBER, minf(x * 2.0, 1.0)).lerp(EventPlot.RED, maxf(x * 2.0 - 1.0, 0.0))

## A row for each station, a column for each night: forecast opacity, and the chance of losing it.
class AirTable extends HudCanvas:
	const ROW := 23.0
	const NAME_W := 96.0
	var cols: Array = []        # [{title, sub, cells: {station: {tau, risk, why}}}]
	var keys: Array = []

	func _init(k: Array) -> void:
		keys = k
		super(0.0, 36.0 + ROW * k.size())

	func show_cols(c: Array) -> void:
		cols = c
		queue_redraw()

	func _draw_content() -> void:
		if cols.is_empty(): return
		var w := (size.x - NAME_W) / cols.size()
		for i in cols.size():
			var x := NAME_W + i * w
			M87Charts.text(self, Vector2(x + w * 0.5, 12.0), cols[i].title, 10.0, HudTheme.ACCENT if i == 0 else HudTheme.TEXT_DIM, 1)
			M87Charts.text(self, Vector2(x + w * 0.5, 26.0), cols[i].sub, 8.5, HudTheme.TEXT_DIM, 1)
		for j in keys.size():
			var y := 34.0 + j * ROW
			M87Charts.text(self, Vector2(0.0, y + 15.0), EhtArray.STATIONS[keys[j]].name, 10.0, HudTheme.TEXT)
			for i in cols.size():
				var cell: Dictionary = cols[i].cells[keys[j]]
				var r := Rect2(NAME_W + i * w + 2.0, y, w - 4.0, ROW - 3.0)
				var col := M87Charts.air_colour(keys[j], cell.tau)
				var fade := 1.0 - 0.28 * i
				draw_rect(r, Color(col, 0.13 * fade))
				draw_rect(Rect2(r.position, Vector2(2.5, r.size.y)), Color(col, 0.9 * fade))
				M87Charts.text(self, r.position + Vector2(10.0, 14.0), "τ %.2f" % cell.tau, 10.0, Color(HudTheme.ACCENT, fade))
				if float(cell.risk) >= 0.15:
					M87Charts.text(self, Vector2(r.end.x - 6.0, r.position.y + 14.0), "%s %d%%" % [cell.why, roundi(float(cell.risk) * 20.0) * 5], 9.0, Color(HudTheme.WARN if float(cell.risk) > 0.45 else HudTheme.TEXT_DIM, fade), 2)

## The Earth from M87: what a baseline looks like from there is what it measures.
class Globe extends HudCanvas:
	const FILL := 0.96
	var _mat := ShaderMaterial.new()
	var _over := Control.new()
	var dots: Array = []        # [{at (−1..1), front, on, ok, name}]
	var _m := PackedFloat64Array()

	func _init() -> void:
		super(1.0, -1.0)
		_mat.shader = preload("res://shaders/events/m87_globe.gdshader")
		_mat.set_shader_parameter("day_map", preload("res://assets/planet-maps/earth-july.jpg"))
		_mat.set_shader_parameter("fill", FILL)
		var ball := ColorRect.new()
		ball.material = _mat
		ball.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ball.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(ball)
		_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_over.draw.connect(_draw_over)
		add_child(_over)

	## At civil date `jd`, with `on` saying what each station is doing (M87Campaign.states).
	func show_at(jd: float, on: Dictionary) -> void:
		var e := EhtArray.earth(jd)
		var s := EhtArray.m87()
		var ax := Imager.sky_axes(s)
		var a := EarthFrame.apply_t(e, ax[0])
		var b := EarthFrame.apply_t(e, ax[1])
		var c := EarthFrame.apply_t(e, s)
		_mat.set_shader_parameter("to_earth", Basis(a.to_v3(), b.to_v3(), c.to_v3()))
		_mat.set_shader_parameter("sun", _sun(jd))
		dots.clear()
		for k: String in EhtArray.ORDER:
			var p := EhtArray.seen(EhtArray.geocentric(k), e, s)
			dots.append({"at": Vector2(-p[0], -p[1]) / 6378137.0, "front": p[2] > 0.0, "on": on[k].on, "ok": on[k].ok, "name": EhtArray.STATIONS[k].name, "key": k})
		_over.queue_redraw()

	## The Sun's direction in Earth-fixed axes, to a degree: it only shades the globe.
	static func _sun(jd: float) -> Vector3:
		var n := jd - 2451545.0
		var g := deg_to_rad(357.53 + 0.98560028 * n)
		var l := deg_to_rad(280.46 + 0.9856474 * n + 1.915 * sin(g))
		var ra := atan2(cos(0.4091) * sin(l), cos(l))
		var dec := asin(sin(0.4091) * sin(l))
		var gst := deg_to_rad(fposmod(280.46061837 + 360.98564736629 * n, 360.0))
		return Vector3(cos(dec) * cos(ra - gst), cos(dec) * sin(ra - gst), sin(dec))

	func _px(p: Vector2) -> Vector2:
		return size * 0.5 + p * size * 0.5 * FILL

	func _draw_over() -> void:
		for i in dots.size():
			for j in range(i + 1, dots.size()):
				if dots[i].on and dots[j].on: _over.draw_line(_px(dots[i].at), _px(dots[j].at), Color(1.0, 0.72, 0.3, 0.85), 1.6, true)
		var sites := {}
		for d: Dictionary in dots:
			if not d.front: continue
			var q := _px(d.at)
			_over.draw_circle(q, 5.0, Color(0, 0, 0, 0.5), true, -1.0, true)
			_over.draw_circle(q, 3.4, EventPlot.AMBER if d.on else (EventPlot.BLUE if d.ok else EventPlot.RED), true, -1.0, true)
			# Stations on one mountain share a label.
			var site: String = EhtArray.STATIONS[d.key].site
			if not sites.has(site): sites[site] = [q, []]
			sites[site][1].append(d.name)
		for k: String in sites:
			var q: Vector2 = sites[k][0]
			var left: bool = q.x > size.x * 0.72
			M87Charts.text(_over, q + Vector2(-9.0 if left else 9.0, 3.5), " · ".join(sites[k][1]), 9.0, Color(1, 1, 1, 0.9), 2 if left else 0)

## A map of the sky round M87*, north up and east left, `half` µas to each edge.
class SkyMap extends HudCanvas:
	signal clicked(east: float, north: float)
	var tex: ImageTexture = null
	var half := 64.0
	var windows: Array = []
	var ring := {}
	var beam := 0.0
	var label := ""
	var sub := ""

	func _init() -> void:
		super(1.0, -1.0, Color.BLACK, HudTheme.BORDER)
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	func pickable(on: bool) -> SkyMap:
		mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
		mouse_default_cursor_shape = Control.CURSOR_CROSS if on else Control.CURSOR_ARROW
		return self

	func show_map(m: PackedFloat64Array, n: int, px: float, lo := 0.0, hi := NAN) -> void:
		half = n * px * 0.5
		var im := VlbiMap.to_image(m, n, lo, hi)
		if tex == null or tex.get_width() != n: tex = ImageTexture.create_from_image(im)
		else: tex.update(im)
		queue_redraw()

	func at(e: float, n: float) -> Vector2:
		return size * 0.5 + Vector2(-e, -n) * size.x * 0.5 / half

	func _draw_content() -> void:
		var r := inner()
		if tex != null: draw_texture_rect(tex, r, false)
		var k := size.x * 0.5 / half
		for w: Array in windows: draw_arc(at(w[0], w[1]), float(w[2]) * k, 0.0, TAU, 96, Color(EventPlot.BLUE, 0.7), 1.2, true)
		if ring.get("ok", false):
			var c := at(ring.east, ring.north)
			draw_arc(c, 0.5 * float(ring.d) * k, 0.0, TAU, 96, Color(1, 1, 1, 0.85), 1.4, true)
			for s: float in [-0.5, 0.5]: draw_arc(c, maxf(0.5 * float(ring.d) + s * float(ring.w), 0.0) * k, 0.0, TAU, 96, Color(1, 1, 1, 0.3), 1.0, true)
			var a := deg_to_rad(ring.pa)
			var d := Vector2(-sin(a), -cos(a))
			draw_line(c + d * 0.5 * float(ring.d) * k, c + d * (0.5 * float(ring.d) + 16.0) * k, Color(1, 1, 1, 0.85), 1.4, true)
		if beam > 0.0:
			draw_circle(Vector2(size.x - 14.0 - beam * 0.5 * k, size.y - 14.0 - beam * 0.5 * k), beam * 0.5 * k, Color(1, 1, 1, 0.22), true, -1.0, true)
		var bar := 50.0 * k
		draw_line(Vector2(14.0, size.y - 16.0), Vector2(14.0 + bar, size.y - 16.0), Color(1, 1, 1, 0.9), 1.6)
		M87Charts.text(self, Vector2(14.0, size.y - 22.0), "50 µas", 9.0, Color(1, 1, 1, 0.9))
		if label != "": M87Charts.text(self, Vector2(12.0, 18.0), label, 10.0, Color(1, 1, 1, 0.92))
		if sub != "": M87Charts.text(self, Vector2(12.0, 32.0), sub, 9.0, Color(1, 1, 1, 0.6))

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var q: Vector2 = (e.position - size * 0.5) * half / (size.x * 0.5)
			clicked.emit(-q.x, -q.y)
			accept_event()
