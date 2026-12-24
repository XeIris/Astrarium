class_name TitleLogo
extends Control

# The ASTRARIUM wordmark: hairline geometric capitals (the A drawn as Λ), an orbit
# arc round the word with a planet on it, and a four-point star over the middle A.
# Drawn as strokes so it scales without a font. Units are cap heights, y down.

const WORD := "ASTRARIUM"
## Each letter's width, cap heights.
const WIDTH := {"A": 1.0, "S": 0.62, "T": 0.84, "R": 0.66, "I": 0.0, "U": 0.78, "M": 0.98}
## Gap between letters, cap heights; the wordmark is tracked very wide.
const GAP := 1.02
## The wordmark sits this many cap heights below the top: room for the arc and star.
const TOP := 4.1
const BOTTOM := 3.0
## Room above and below the word when it is `low`.
const LOW_TOP := 2.0
const LOW_BOTTOM := 0.5
## The letter the star stands on: the second A, whose apex points at it.
const STAR_OVER := 4

var color := Color(1.0, 1.0, 1.0, 0.94)
## For a corner: a shallow orbit over the end of the word, and no star.
var low := false

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

static func word_units() -> float:
	var w := 0.0
	for ch in WORD: w += WIDTH[ch]
	return w + GAP * (WORD.length() - 1)

## Height for a width, so the layout can size the control.
static func height_for(width: float, low_ := false) -> float:
	return width / word_units() * (1.0 + (LOW_TOP + LOW_BOTTOM if low_ else TOP + BOTTOM))

## A four-point star with hollow flanks, `sx` and `sy` from its centre to its points.
static func star(at: Vector2, sx: float, sy: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var tips := [Vector2(0, -sy), Vector2(sx, 0), Vector2(0, sy), Vector2(-sx, 0)]
	for i in 4:
		# A quadratic pulled toward the centre gives the concave flank.
		for j in 8:
			var f := float(j) / 8.0
			out.append(at + (1.0 - f) * (1.0 - f) * (tips[i] as Vector2) + f * f * (tips[(i + 1) % 4] as Vector2))
	return out

static func _arc(c: Vector2, rx: float, ry: float, a0: float, a1: float, n := 24) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / n)
		p.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return p

## A letter's strokes in its own box (x 0..WIDTH, y 0 top..1 baseline).
static func strokes(ch: String) -> Array:
	match ch:
		"A": return [PackedVector2Array([Vector2(0, 1), Vector2(0.5, 0), Vector2(1, 1)])]
		"S":
			var top := _arc(Vector2(0.31, 0.25), 0.31, 0.25, deg_to_rad(-28.0), deg_to_rad(-270.0))
			var low := _arc(Vector2(0.31, 0.75), 0.31, 0.25, deg_to_rad(-90.0), deg_to_rad(152.0))
			top.append_array(low.slice(1))
			return [top]
		"T": return [PackedVector2Array([Vector2(0, 0), Vector2(0.84, 0)]), PackedVector2Array([Vector2(0.42, 0), Vector2(0.42, 1)])]
		"R":
			var bowl := PackedVector2Array([Vector2(0, 1), Vector2(0, 0), Vector2(0.4, 0)])
			bowl.append_array(_arc(Vector2(0.4, 0.26), 0.26, 0.26, deg_to_rad(-90.0), deg_to_rad(90.0), 16))
			bowl.append(Vector2(0, 0.52))
			return [bowl, PackedVector2Array([Vector2(0.3, 0.52), Vector2(0.66, 1)])]
		"I": return [PackedVector2Array([Vector2(0, 0), Vector2(0, 1)])]
		"U":
			var u := PackedVector2Array([Vector2(0, 0)])
			u.append_array(_arc(Vector2(0.39, 0.61), 0.39, 0.39, PI, 0.0, 20))
			u.append(Vector2(0.78, 0))
			return [u]
		"M": return [PackedVector2Array([Vector2(0, 1), Vector2(0, 0), Vector2(0.49, 0.78), Vector2(0.98, 0), Vector2(0.98, 1)])]
	return []

func _draw() -> void:
	var cap := size.x / word_units()
	if cap <= 0.0: return
	var line := maxf(1.1, cap * 0.05)
	var base_y := (LOW_TOP if low else TOP) * cap
	var x := 0.0
	var star_x := 0.0
	for i in WORD.length():
		var ch := WORD[i]
		if i == STAR_OVER: star_x = x + WIDTH[ch] * 0.5 * cap
		for s: PackedVector2Array in strokes(ch):
			var pts := PackedVector2Array()
			for p in s: pts.append(Vector2(x, base_y) + p * cap)
			draw_polyline(pts, color, line, true)
		x += (WIDTH[ch] + GAP) * cap

	if low:
		_low_orbit(cap, base_y, line)
		return

	# The orbit: a circle round the middle of the word, bright over the top and
	# fading down each side, broken where it meets the planet.
	var c := Vector2(size.x * 0.5, base_y + cap * 0.5)
	var r := size.x * 0.255
	var n := 160
	var planet_a := deg_to_rad(-27.0)
	for i in n:
		var a0 := lerpf(deg_to_rad(-215.0), deg_to_rad(42.0), float(i) / n)
		var a1 := lerpf(deg_to_rad(-215.0), deg_to_rad(42.0), float(i + 1) / n)
		var am := (a0 + a1) * 0.5
		if absf(am - planet_a) < deg_to_rad(2.4): continue
		# Alpha: full over the top, falling to nothing at the ends.
		var k := clampf(1.0 - absf(am - deg_to_rad(-88.0)) / deg_to_rad(128.0), 0.0, 1.0)
		var alpha := pow(k, 1.6) * 0.85
		if alpha < 0.01: continue
		draw_line(c + Vector2(cos(a0), sin(a0)) * r, c + Vector2(cos(a1), sin(a1)) * r,
			Color(color, alpha), maxf(1.0, line * 0.7), true)
	var planet := c + Vector2(cos(planet_a), sin(planet_a)) * r
	draw_circle(planet, cap * 0.12, color, true, -1.0, true)

	# The star: four concave points, the vertical pair longer, and a faint halo.
	var sc := Vector2(star_x, base_y - cap * 1.05)
	var sy := cap * 0.62
	var sx := cap * 0.46
	draw_circle(sc, cap * 0.36, Color(color, 0.06), true, -1.0, true)
	draw_circle(sc, cap * 0.16, Color(color, 0.12), true, -1.0, true)
	draw_colored_polygon(star(sc, sx, sy), color)

# From over the T to a planet beside the M, brightest at the planet.
func _low_orbit(cap: float, base_y: float, line: float) -> void:
	var c := Vector2(size.x * 0.70, base_y + cap * 0.35)
	var r := Vector2(size.x * 0.245, cap * 1.75)
	var n := 72
	var last := Vector2.ZERO
	for i in n + 1:
		var a := deg_to_rad(lerpf(-172.0, -26.0, float(i) / n))
		var p := c + Vector2(cos(a), sin(a)) * r
		if i > 0: draw_line(last, p, Color(color, pow(float(i) / n, 0.8) * color.a), maxf(1.0, line * 0.8), true)
		last = p
	draw_circle(last, maxf(2.0, cap * 0.17), color, true, -1.0, true)
