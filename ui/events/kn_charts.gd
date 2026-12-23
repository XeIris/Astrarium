class_name KnCharts
extends RefCounted

# What the GW170817 console draws for itself: the burst monitor's twelve strips, the chart of the
# search area with its galaxies and pointings, and the pictures a new star is looked for in.

static func text(c: CanvasItem, p: Vector2, s: String, fs: float, col: Color, align := 0) -> void:
	M87Charts.text(c, p, s, fs, col, align)

## Twelve detectors' count rates over the last stretch, two to a row. A click switches one on or off.
class Strips extends HudCanvas:
	signal toggled(det: String)
	const ROW := 34.0
	var traces := {}      # det → PackedFloat32Array of counts
	var chosen := {}
	var hot := {}         # det → σ, those that triggered

	func _init() -> void:
		super(0.0, ROW * 6.0 + 2.0)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func cell(i: int) -> Rect2:
		var w := size.x * 0.5
		return Rect2(Vector2((i % 2) * w, (i / 2) * ROW), Vector2(w, ROW)).grow_individual(-1.0, -1.0, -3.0, -2.0)

	func _draw_content() -> void:
		for i in Gbm.NAI.size():
			var d: String = Gbm.NAI[i]
			var r := cell(i)
			var on: bool = chosen.get(d, false)
			var col := EventPlot.AMBER if hot.has(d) else EventPlot.BLUE if on else Color(HudTheme.TEXT_DIM, 0.5)
			draw_rect(r, Color(1, 1, 1, 0.045 if on else 0.015))
			var y: PackedFloat32Array = traces.get(d, PackedFloat32Array())
			if y.size() > 2:
				var m := 0.0
				for v in y: m += v / y.size()
				var s := 5.0 * sqrt(maxf(m, 1.0))
				var pts := PackedVector2Array()
				for k in y.size(): pts.append(Vector2(r.position.x + 34.0 + (r.size.x - 38.0) * k / (y.size() - 1), clampf(r.get_center().y + 5.0 - (y[k] - m) / s * r.size.y * 0.5, r.position.y + 1.0, r.end.y - 1.0)))
				draw_polyline(pts, col, 1.0, true)
			KnCharts.text(self, Vector2(r.position.x + 5.0, r.get_center().y + 4.0), "%d" % int(d.substr(1)), 10.0, col)

	func _get_tooltip(at: Vector2) -> String:
		for i in Gbm.NAI.size():
			if cell(i).has_point(at):
				var d: String = Gbm.NAI[i]
				return "Detector %d looks %d° from the spacecraft's axis. Click to switch it %s." % [i, roundi(Gbm.DET[d][1]), "off" if chosen.get(d, false) else "on"]
		return ""

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			for i in Gbm.NAI.size():
				if cell(i).has_point(e.position): toggled.emit(Gbm.NAI[i])
			accept_event()

## The search area, east to the left: probability cells, the catalogue's galaxies, the telescope's fields. Wheel zooms,
## a drag moves, a click asks for a field there.
class Chart extends HudCanvas:
	signal picked(ra: float, dec: float)
	const MID := [197.6, -23.0]
	var pix: Array = []          # GwSky cells
	var step := 0.5
	var weight := PackedFloat64Array()
	var fields: Array = []       # [{dir, col, text}]
	var view := Vector3(0.0, 0.0, 20.0)   # middle (°, east and north of MID), height (°)
	var _down := Vector2.INF
	var _moved := false

	func _init(h: float) -> void:
		super(0.0, h, Color(0.02, 0.03, 0.05), Color(1, 1, 1, 0.16))
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true

	func scale_() -> float:
		return size.y / view.z

	func to_px(ra: float, dec: float) -> Vector2:
		var e := wrapf(ra - MID[0], -180.0, 180.0) * cos(deg_to_rad(MID[1]))
		return size * 0.5 + Vector2(-(e - view.x), -(dec - MID[1] - view.y)) * scale_()

	func to_sky(p: Vector2) -> Vector2:
		var q := (p - size * 0.5) / scale_()
		return Vector2(MID[0] + (view.x - q.x) / cos(deg_to_rad(MID[1])), MID[1] + view.y - q.y)

	func near(p: Vector2) -> int:
		var best := -1
		var d := 12.0
		for i in KnData.GALAXIES.size():
			var q := to_px(KnData.GALAXIES[i][1], KnData.GALAXIES[i][2]).distance_to(p)
			if q < d:
				d = q
				best = i
		return best

	func _draw_content() -> void:
		var clip := Rect2(Vector2.ZERO, size)
		for q: Dictionary in pix:
			if q.sum > 0.97: break
			var dec := rad_to_deg(q.dec)
			var half := 180.0 / maxi(roundi(360.0 / step * cos(q.dec)), 1)
			var a := to_px(rad_to_deg(q.ra) + half, dec + step * 0.5)
			var b := to_px(rad_to_deg(q.ra) - half, dec - step * 0.5)
			var r := Rect2(a, b - a).grow(0.3)
			if clip.intersects(r): draw_rect(r, Color(1.0, lerpf(0.8, 0.45, q.sum), 0.3, lerpf(0.5, 0.06, q.sum)))
		var grid := 5.0 if view.z > 8.0 else 1.0
		var lo := to_sky(size)
		var hi := to_sky(Vector2.ZERO)
		for k in range(ceili(lo.y / grid), floori(hi.y / grid) + 1):
			var y := to_px(0.0, k * grid).y
			draw_line(Vector2(0, y), Vector2(size.x, y), Color(1, 1, 1, 0.07), 1.0)
			KnCharts.text(self, Vector2(4.0, y - 3.0), "%d°" % int(k * grid), 8.0, Color(HudTheme.TEXT_DIM, 0.8))
		for k in range(ceili(lo.x / grid), floori(hi.x / grid) + 1):
			var x := to_px(k * grid, 0.0).x
			draw_line(Vector2(x, 0), Vector2(x, size.y), Color(1, 1, 1, 0.07), 1.0)
			KnCharts.text(self, Vector2(x + 3.0, size.y - 5.0), "%dh %02dm" % [int(k * grid / 15.0), int(fposmod(k * grid / 15.0, 1.0) * 60.0 + 0.5)], 8.0, Color(HudTheme.TEXT_DIM, 0.8))
		for f: Dictionary in fields:
			var ra := rad_to_deg(fposmod(atan2(f.dir.y, f.dir.x), TAU))
			var dec := rad_to_deg(asin(f.dir.z))
			var c := to_px(ra, dec)
			var h := SwopeHunt.FIELD / 7200.0 * scale_()
			var r := Rect2(c - Vector2(h, h), Vector2(h, h) * 2.0)
			draw_rect(r, Color(f.col, 0.12))
			draw_rect(r, f.col, false, 1.0)
			KnCharts.text(self, r.position + Vector2(2.0, -3.0), f.text, 8.5, f.col)
		var top := 1e-12
		for w in weight: top = maxf(top, w)
		for i in KnData.GALAXIES.size():
			var g: Array = KnData.GALAXIES[i]
			var p := to_px(g[1], g[2])
			if not clip.has_point(p): continue
			var w := sqrt(weight[i] / top) if i < weight.size() else 0.3
			draw_circle(p, 1.6 + 3.6 * w, Color(HudTheme.ACCENT if g[4] > 0.0 else EventPlot.VIOLET, 0.35 + 0.65 * w), g[4] > 0.0, -1.0 if g[4] > 0.0 else 1.2, true)
			if view.z < 8.0: KnCharts.text(self, p + Vector2(8.0, 3.0), g[0], 8.5, Color(HudTheme.TEXT, 0.85))

	func _get_tooltip(at: Vector2) -> String:
		var i := near(at)
		if i < 0: return "Click to photograph here. Wheel zooms, drag moves."
		var g: Array = KnData.GALAXIES[i]
		return "%s\n%s\n%s" % [g[0], "%.0f Mpc away" % g[4] if g[4] > 0.0 else "distance not in the catalogue", "blue magnitude %.1f" % g[6] if g[6] > 0.0 else "brightness not listed"]

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton:
			if e.button_index == MOUSE_BUTTON_LEFT:
				if e.pressed:
					_down = e.position
					_moved = false
				else:
					if not _moved and _down.is_finite():
						var i := near(e.position)
						var q := to_sky(e.position)
						if i >= 0: q = Vector2(KnData.GALAXIES[i][1], KnData.GALAXIES[i][2])
						picked.emit(q.x, q.y)
					_down = Vector2.INF
				accept_event()
			elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				var a := to_sky(e.position)
				view.z = clampf(view.z * (0.85 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 0.85), 1.5, 40.0)
				var b := to_sky(e.position)
				view.x += (a.x - b.x) * cos(deg_to_rad(MID[1]))
				view.y += a.y - b.y
				queue_redraw()
				accept_event()
		elif e is InputEventMouseMotion and _down.is_finite():
			if _moved or e.position.distance_to(_down) > 4.0:
				_moved = true
				view.x += e.relative.x / scale_()
				view.y += e.relative.y / scale_()
				queue_redraw()

## The new picture, the old one and what is left when one is taken from the other. A click asks what is there.
class Pictures extends HudCanvas:
	signal picked(x: float, y: float)
	const NAMES := ["Tonight", "Weeks before", "Difference"]
	var tex: Array = []
	var mark := Vector2.INF
	var ring := 3.0
	var waiting := false
	var _over := Vector2.INF

	func _init() -> void:
		super(0.0, 0.0)
		aspect = 0.36
		fixed_h = -1.0
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_CROSS

	func cell(i: int) -> Rect2:
		var g := 6.0
		var w := (size.x - 2.0 * g) / 3.0
		return Rect2(Vector2(i * (w + g), 16.0), Vector2(w, minf(w, size.y - 16.0)))

	func _notification(what: int) -> void:
		super(what)
		if what == NOTIFICATION_MOUSE_EXIT:
			_over = Vector2.INF
			queue_redraw()

	func _draw_content() -> void:
		for i in 3:
			var r := cell(i)
			KnCharts.text(self, Vector2(r.position.x, 10.0), NAMES[i], 9.0, HudTheme.TEXT_DIM)
			draw_rect(r, Color(0.03, 0.03, 0.04))
			if i < tex.size():
				texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				draw_texture_rect(tex[i], r, false)
				var n: float = tex[i].get_width()
				if mark.is_finite(): draw_circle(r.position + mark / n * r.size, maxf(ring / n * r.size.x, 7.0), EventPlot.AMBER, false, 1.4, true)
				if _over.is_finite(): draw_circle(r.position + _over * r.size, 9.0, Color(EventPlot.BLUE, 0.7), false, 1.0, true)
			elif waiting: KnCharts.text(self, r.get_center(), "working…", 9.0, HudTheme.TEXT_DIM, 1)
			draw_rect(r, Color(1, 1, 1, 0.16), false, 1.0)

	func _gui_input(e: InputEvent) -> void:
		if not (e is InputEventMouse): return
		_over = Vector2.INF
		for i in 3:
			var r := cell(i)
			if r.has_point(e.position):
				_over = (e.position - r.position) / r.size
				if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and i < tex.size():
					var n: float = tex[i].get_width()
					picked.emit(_over.x * n, _over.y * n)
					accept_event()
		queue_redraw()

## The whole chip, with a frame about each catalogue galaxy on it. A click opens the nearest.
class Chip extends HudCanvas:
	signal picked(i: int)
	var tex: Texture2D = null
	var spots: Array = []        # [{at (0…1), text, on}]

	func _init(h: float) -> void:
		super(0.0, h)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func box() -> Rect2:
		var w := minf(size.x, size.y)
		return Rect2(Vector2((size.x - w) * 0.5, 0.0), Vector2(w, w))

	func _draw_content() -> void:
		var r := box()
		draw_rect(r, Color(0.03, 0.03, 0.04))
		if tex != null: draw_texture_rect(tex, r, false)
		draw_rect(r, Color(1, 1, 1, 0.16), false, 1.0)
		for s: Dictionary in spots:
			var p: Vector2 = r.position + s.at * r.size
			var h := 35.0 / SwopeHunt.FIELD * r.size.x * 1.6
			var col := EventPlot.AMBER if s.on else Color(EventPlot.BLUE, 0.8)
			draw_rect(Rect2(p - Vector2(h, h), Vector2(h, h) * 2.0), col, false, 1.2)
			var right := p.x < r.get_center().x
			KnCharts.text(self, p + Vector2(h + 4.0 if right else -h - 4.0, 3.0), s.text, 8.5, col, 0 if right else 2)

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			var r := box()
			var best := -1
			var d := INF
			for i in spots.size():
				var q: float = (r.position + spots[i].at * r.size).distance_to(e.position)
				if q < d:
					d = q
					best = i
			if best >= 0: picked.emit(best)
			accept_event()
