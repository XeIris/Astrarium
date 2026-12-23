class_name GwSkyMap
extends HudCanvas

# The whole sky in Mollweide's equal-area projection, right ascension rising to the left as seen from
# inside: catalogue stars, a probability map from GwSky.locate() and the circle an arrival-time
# difference allows.

const RIM := Color(1, 1, 1, 0.22)
const LINES := Color(1, 1, 1, 0.07)

static var _stars: Array = []

## Right ascension (rad) at the map's middle.
var centre := PI
var image: Texture2D = null
## [{axis (DVec3), half (rad), width (rad), col, label}]
var rings: Array = []
## [{dir (DVec3), text, col}]
var marks: Array = []

func _init(h := -1.0) -> void:
	super(0.52 if h < 0.0 else 0.0, h, Color(0, 0, 0, 0.35), HudTheme.CLEAR)

func box() -> Rect2:
	var w := minf(size.x - 8.0, (size.y - 8.0) * 2.0)
	return Rect2((size - Vector2(w, w * 0.5)) * 0.5, Vector2(w, w * 0.5))

## Mollweide: x, y in −1…1 for longitude −π…π from the centre.
static func project(lon: float, lat: float) -> Vector2:
	var th := lat
	for i in 8:
		var c := cos(th)
		if absf(c) < 1e-6: break
		th -= (2.0 * th + sin(2.0 * th) - PI * sin(lat)) / (4.0 * c * c)
	return Vector2(lon / PI * cos(th), sin(th))

func at(d: DVec3) -> Vector2:
	var lon := wrapf(atan2(d.y, d.x) - centre, -PI, PI)
	var p := project(lon, asin(clampf(d.z, -1.0, 1.0)))
	var r := box()
	return r.get_center() + Vector2(-p.x * r.size.x * 0.5, -p.y * r.size.y * 0.5)

## The map as an image (on a worker): amber where the likeliest 50% lies, dimmer out to 90%.
static func paint(grid: Dictionary, mid: float, w := 520) -> Image:
	var h := w / 2
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for j in h:
		var y := 1.0 - (j + 0.5) / h * 2.0
		var th := asin(y)
		var lat := asin(clampf((2.0 * th + sin(2.0 * th)) / PI, -1.0, 1.0))
		for i in w:
			var x := ((i + 0.5) / w * 2.0 - 1.0) / maxf(cos(th), 1e-6)
			if absf(x) > 1.0: continue
			var l := GwSky.level(grid, mid - x * PI, lat)
			if l >= 0.95: continue
			img.set_pixel(i, j, Color(1.0, lerpf(0.88, 0.5, l), lerpf(0.6, 0.2, l), lerpf(0.95, 0.25, clampf(l / 0.95, 0.0, 1.0))))
	return img

func _line(pts: Array, col: Color, w: float) -> void:
	var run := PackedVector2Array()
	var r := box()
	for p: Vector2 in pts:
		# Broken where it leaves one rim and comes in at the other.
		if run.size() > 0 and absf(run[-1].x - p.x) > r.size.x * 0.4:
			if run.size() > 1: draw_polyline(run, col, w, true)
			run = PackedVector2Array()
		run.append(p)
	if run.size() > 1: draw_polyline(run, col, w, true)

static func circle(axis: DVec3, half: float, n := 180) -> Array:
	var a := axis.normalized()
	var u := (DVec3.new(0, 0, 1) if absf(a.z) < 0.9 else DVec3.new(1, 0, 0)).cross(a).normalized()
	var v := a.cross(u)
	var out := []
	for i in n + 1:
		var t := TAU * i / n
		out.append(a.scaled(cos(half)).add(u.scaled(sin(half) * cos(t))).add(v.scaled(sin(half) * sin(t))))
	return out

func _draw_content() -> void:
	var r := box()
	var rim := PackedVector2Array()
	for i in 97: rim.append(r.get_center() + Vector2(cos(TAU * i / 96.0) * r.size.x * 0.5, sin(TAU * i / 96.0) * r.size.y * 0.5))
	draw_colored_polygon(rim.slice(0, 96), Color(0.02, 0.03, 0.05))
	for k in range(-2, 3):
		var pts := []
		for i in 61: pts.append(at(EarthFrame.radec_vec(centre - PI + 0.001 + (TAU - 0.002) * i / 60.0, k * PI / 6.0)))
		_line(pts, LINES, 1.0)
	for k in 6:
		var pts := []
		for i in 41: pts.append(at(EarthFrame.radec_vec(centre + (k - 2.5) * PI / 3.0, -PI * 0.5 + PI * i / 40.0)))
		_line(pts, LINES, 1.0)
	if _stars.is_empty():
		for s: Array in SkyField.catalogue(DVec3.new(0, 0, 1), PI, 2015.7):
			if s[1] < 4.0: _stars.append(s)
	for s: Array in _stars: draw_circle(at(s[0]), clampf(1.7 - 0.32 * float(s[1]), 0.45, 2.0), Color(0.86, 0.91, 1.0, clampf(0.95 - 0.16 * s[1], 0.25, 0.95)), true, -1.0, true)
	for g: Dictionary in rings:
		if g.get("width", 0.0) > 0.0:
			for k: float in [-1.0, 1.0]: _line(circle(g.axis, g.half + k * g.width).map(at), Color(g.col, 0.35), 1.0)
		_line(circle(g.axis, g.half).map(at), g.col, 1.4)
	if image != null: draw_texture_rect(image, r, false)
	draw_polyline(rim, RIM, 1.0, true)
	var f := HudTheme.text_font(HudTheme.style({"fs": 8.5, "ls": 0.4}))
	var n := HudTheme.px(8.5 * HudTheme.UI_SCALE)
	for m: Dictionary in marks:
		var p := at(m.dir)
		draw_circle(p, 3.0, m.col, false, 1.0, true)
		var w := f.get_string_size(m.text, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
		draw_string(f, p + Vector2(6.0 if p.x + w + 8.0 < size.x else -w - 6.0, 3.0), m.text, HORIZONTAL_ALIGNMENT_LEFT, -1, n, m.col)
