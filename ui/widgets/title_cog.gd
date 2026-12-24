class_name TitleCog
extends BaseButton

# The title's Settings button: a cog drawn as strokes, in the wordmark's own line weight.

const TEETH := 8
## Root, root, tip, tip round each tooth, as shares of its arc.
const EDGE: Array[float] = [0.0, 0.34, 0.44, 0.90]

var _lit := 0.0

func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	tooltip_text = "Settings"
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func _process(dt: float) -> void:
	var to := 1.0 if is_hovered() else 0.0
	if absf(to - _lit) < 0.004: return
	_lit = lerpf(_lit, to, 1.0 - exp(-dt * 10.0))
	queue_redraw()

func _draw() -> void:
	var c := size * 0.5
	var r := size.x * 0.27
	var ring := PackedVector2Array()
	for i in TEETH * 4 + 1:
		var phase := i % 4
		var a := TAU * (floorf(i / 4.0) + EDGE[phase]) / TEETH + _lit * 0.35
		ring.append(c + Vector2(cos(a), sin(a)) * (r if phase < 2 else r * 1.30))
	var ink := Color(1, 1, 1, lerpf(0.82, 1.0, _lit))
	draw_polyline(ring, ink, maxf(1.5, size.x * 0.045), true)
	draw_arc(c, r * 0.48, 0.0, TAU, 32, ink, maxf(1.5, size.x * 0.045), true)
