class_name Sheet
extends Control

# One screen's picture, of its own size in pixels, and the strokes a show is drawn with (Screens, Precinct.paint).

var show := ""
## The area it belongs to, when that draws it.
var on: RefCounted = null
var told: Variant = null
## Where it hangs, in its area's metres.
var spots: Array[Array] = []
## Kept right wherever she is, as in a station.
var always := false
## What draws it otherwise.
var board: Node

func _draw() -> void:
	if told==null: return
	if board.has_method("_paint_"+show): board.call("_paint_"+show,self,told)
	else: on.paint(show,self,told)

func box(r: Rect2, c: Color, round_ := 0.) -> void:
	if round_<=0.: draw_rect(r,c)
	else:
		var style := StyleBoxFlat.new()
		style.bg_color = c
		style.set_corner_radius_all(roundi(round_))
		style.anti_aliasing = true
		draw_style_box(style,r)

## A line of lettering, its middle at `at`.y; `side` -1 begins at `at`.x, 0 is centred on it, 1 ends there.
func words(at: Vector2, text: String, px: int, c: Color, side := -1, weight := 500) -> float:
	var face := HudTheme.font("disp",weight)
	var wide := face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var base := at.y+.5*(face.get_ascent(px)-face.get_descent(px))
	draw_string(face,Vector2(at.x-wide*.5*(side+1),base),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)
	return wide

## Lettering of more than one line, from its top left, no wider than `wide`. Returns how tall it is.
func passage(at: Vector2, text: String, wide: float, px: int, c: Color, weight := 500) -> float:
	var face := HudTheme.font("disp",weight)
	draw_multiline_string(face,at+Vector2(0.,face.get_ascent(px)),text,HORIZONTAL_ALIGNMENT_LEFT,wide,px,-1,c)
	return face.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,wide,px).y

func rule(a: Vector2, b: Vector2, c: Color, wide := 2.) -> void:
	draw_line(a,b,c,wide,true)

func dot(at: Vector2, r: float, c: Color) -> void:
	draw_circle(at,r,c,true,-1.,true)

func ring(at: Vector2, r: float, c: Color, wide := 2.) -> void:
	draw_arc(at,r,0.,TAU,64,c,wide,true)

func path(points: PackedVector2Array, c: Color, wide := 2.) -> void:
	if points.size()>1: draw_polyline(points,c,wide,true)

## How much of something there is, `full` from 0 to 1.
func bar(r: Rect2, full: float, c: Color, back := Color(1.,1.,1.,.10)) -> void:
	box(r,back,r.size.y*.5)
	if full>.02: box(Rect2(r.position,Vector2(maxf(r.size.y,r.size.x*clampf(full,0.,1.)),r.size.y)),c,r.size.y*.5)
