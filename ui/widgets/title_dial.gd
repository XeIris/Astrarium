class_name TitleDial
extends Control

# The title's choices on a ring seen from the front. The one at the front is selected.
# Arrows, the wheel or a drag turn the ring, and a click brings a choice to the front or,
# once there, takes it. The ring closes on itself, so there is no first or last.

signal chosen(id: String)

const GOLD := Color(0.93, 0.76, 0.42)
const IVORY := Color(1.0, 0.975, 0.93)
## Angle between neighbours. Five choices then fill the front half of the ring.
const STEP := deg_to_rad(36.0)
## The front choice against the others.
const LARGER := 1.42
## A critically damped spring: about 0.7 s from one choice to the next.
const PULL := 62.0
## Wheel or trackpad travel for one choice.
const NOTCH := 90.0

class Choice extends BaseButton:
	var id := ""
	var text := ""
	var px := 20.0
	var lit := 0.0
	var _hover := 0.0

	func _init(id_: String, label: String) -> void:
		id = id_
		text = label
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func width(at: float) -> float:
		return TitleItem.face().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x * at * 0.01 + at * 0.11 * (text.length() - 1)

	func _process(dt: float) -> void:
		var to := 1.0 if is_hovered() else 0.0
		if absf(to - _hover) < 0.004: return
		_hover = lerpf(_hover, to, 1.0 - exp(-dt * 12.0))
		queue_redraw()

	func _draw() -> void:
		var font := TitleItem.face()
		# Whole font sizes keep the glyph cache small; the remainder is a scale of a few percent.
		var whole := maxi(1, int(ceilf(px)))
		var k := px / whole
		var x := (size.x - width(px)) * 0.5 / k
		var y := size.y * 0.5 / k + whole * 0.35
		var ink := Color(IVORY, lerpf(0.86, 1.0, maxf(lit, _hover)))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		for ch in text:
			draw_string(font, Vector2(x, y + 1.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, whole, Color(0, 0, 0, 0.45))
			draw_string(font, Vector2(x, y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, whole, ink)
			x += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, whole).x + whole * 0.11

var choices: Array[Choice] = []
var font_px := 20.0
## Where the ring stands and where it is going, in choices. Neither wraps, so a turn
## always goes the way it was asked.
var turn := 0.0
var goal := 0.0
## Seconds since the ring last came to rest.
var rested := 0.0
var _speed := 0.0
var _wheel := 0.0
var _held := false
var _dragged := false
var _grab_x := 0.0
var _grab_turn := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

## Put these [id, label] choices on the ring with `front` selected.
func fill(rows: Array, front := "") -> void:
	for c in choices:
		remove_child(c)
		c.queue_free()
	choices.clear()
	for row in rows:
		var c := Choice.new(str(row[0]), str(row[1]))
		choices.append(c)
		add_child(c)
		c.pressed.connect(_pressed.bind(c))
		c.gui_input.connect(_pointer.bind(c))
	turn = maxf(0.0, choices.map(func(c): return c.id).find(front))
	goal = turn
	_speed = 0.0
	_held = false
	rested = 0.0
	arrange()

func front() -> Choice:
	return null if choices.is_empty() else choices[posmod(roundi(goal), choices.size())]

func resting() -> bool:
	return turn == goal and not _held

## Turn by whole choices: +1 brings the one on the right to the front.
func step(by: int) -> void:
	goal = roundf(goal) + by
	rested = 0.0

## Bring a choice to the front, the short way round.
func show_choice(id: String) -> void:
	var i := choices.map(func(c): return c.id).find(id)
	if i >= 0: step(roundi(_offset(i, roundf(goal))))

func take() -> void:
	if not choices.is_empty(): chosen.emit(front().id)

func _pressed(c: Choice) -> void:
	if _dragged: return
	if c == front(): take()
	else: show_choice(c.id)

# How far choice `i` stands from the front, the ring wrapped so each shows once. With an
# even number the odd one out stands on the right.
func _offset(i: int, at: float) -> float:
	var n := choices.size()
	var low := -floorf((n - 1) * 0.5) - 0.5
	return fposmod(i - at - low, float(n)) + low

## Wide enough that no two neighbours touch, wherever the ring stops.
func radius() -> float:
	var n := choices.size()
	var least := 0.0
	for i in n:
		var pair := (choices[i].width(font_px) + choices[(i + 1) % n].width(font_px)) * 0.5 + font_px * 1.3
		least = maxf(least, pair / (sin(2.0 * STEP) - sin(STEP)))
	return minf(maxf(minf(size.x * 0.36, font_px * 28.0), least), size.x * 0.44)

func _process(dt: float) -> void:
	if turn != goal and not _held:
		# Exact for a critically damped spring, whatever the frame took.
		var w := sqrt(PULL)
		var gap := turn - goal
		var rate := _speed + w * gap
		var decay := exp(-w * dt)
		turn = goal + (gap + rate * dt) * decay
		_speed = (_speed - w * rate * dt) * decay
		if absf(turn - goal) < 0.0008 and absf(_speed) < 0.01:
			# Both stay small however long the title is left turning.
			goal = float(posmod(roundi(goal), maxi(choices.size(), 1)))
			turn = goal
			_speed = 0.0
		arrange()
	elif not _held: rested += dt

## Stand every choice where the ring has it.
func arrange() -> void:
	var n := choices.size()
	var middle := Vector2(size.x * 0.5, size.y * 0.5)
	for i in n:
		var c := choices[i]
		var d := _offset(i, turn)
		var a := d * STEP
		var near := maxf(0.0, 1.0 - absf(d))
		c.lit = near * near * (3.0 - 2.0 * near)
		c.px = font_px * lerpf(1.0 - 0.05 * maxf(absf(d) - 1.0, 0.0), LARGER, c.lit)
		var edge := n * 0.5 - absf(d + (0.0 if n % 2 == 1 else -0.5))
		c.modulate.a = smoothstep(0.0, 0.45, edge) * lerpf(0.62, 1.0, clampf(cos(a) * 1.2 - 0.05, 0.0, 1.0))
		c.size = Vector2(c.width(c.px) + font_px * 1.6, font_px * 2.6)
		c.position = middle + Vector2(sin(a) * radius(), -_rise(a)) - c.size * 0.5
		c.mouse_filter = Control.MOUSE_FILTER_STOP if c.modulate.a > 0.3 else Control.MOUSE_FILTER_IGNORE
		c.queue_redraw()
	queue_redraw()

# The far side of the ring stands higher, as an orbit does seen from a little above.
func _rise(a: float) -> float:
	return font_px * 1.5 * (1.0 - cos(a))

func _draw() -> void:
	if choices.is_empty(): return
	var foot := Vector2(size.x * 0.5, size.y * 0.5 + font_px * 1.42)
	var r := radius()
	var last := Vector2.ZERO
	for i in 97:
		var a := lerpf(-PI * 0.5, PI * 0.5, i / 96.0)
		var p := foot + Vector2(sin(a) * r * 1.08, -_rise(a))
		if i > 0: draw_line(last, p, Color(1, 1, 1, 0.20 * pow(cos(a), 0.8)), 1.0, true)
		last = p
	# Its light is on the ring's front, so it dims while the ring turns.
	var c := front()
	var on := lerpf(0.35, 1.0, c.lit)
	var half := c.width(font_px * LARGER) * 0.5 + font_px * 1.1
	for i in 40:
		var f0 := i / 40.0
		var f1 := (i + 1) / 40.0
		var ink := Color(GOLD, on * (1.0 - f0 * f0))
		for side: float in [-1.0, 1.0]:
			draw_line(foot + Vector2(side * lerpf(font_px * 0.55, half, f0), 0), foot + Vector2(side * lerpf(font_px * 0.55, half, f1), 0), ink, 1.6, true)
	draw_circle(foot, font_px * 0.75, Color(GOLD, 0.07 * on), true, -1.0, true)
	draw_colored_polygon(TitleLogo.star(foot, font_px * 0.40, font_px * 0.46), Color(GOLD.lerp(Color.WHITE, 0.25), on))

func _gui_input(e: InputEvent) -> void:
	_pointer(e, self)

func _pointer(e: InputEvent, from: Control) -> void:
	if choices.size() < 2: return
	if e is InputEventMouseButton:
		var b := e as InputEventMouseButton
		if b.button_index == MOUSE_BUTTON_LEFT:
			_held = false
			if b.pressed:
				_dragged = false
				_grab_x = from.position.x * float(from != self) + b.position.x
				_grab_turn = turn
			elif _dragged:
				goal = roundf(turn)
				rested = 0.0
			# Left unhandled, or the choice under it would never be pressed.
			return
		elif b.pressed and b.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT]: scroll(-NOTCH * maxf(b.factor, 0.05))
		elif b.pressed and b.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT]: scroll(NOTCH * maxf(b.factor, 0.05))
	elif e is InputEventPanGesture:
		var d := (e as InputEventPanGesture).delta
		scroll((d.x if absf(d.x) > absf(d.y) else d.y) * 12.0)
	elif e is InputEventMouseMotion and (e as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		var x := from.position.x * float(from != self) + (e as InputEventMouseMotion).position.x
		if not _dragged and absf(x - _grab_x) < 7.0: return
		_dragged = true
		_held = true
		_speed = 0.0
		# The choice under the pointer stays under it near the front.
		turn = _grab_turn - (x - _grab_x) / (radius() * sin(STEP))
		goal = roundf(turn)
		rested = 0.0
		arrange()
	else: return
	from.accept_event()

## Wheel travel adds up to whole choices, one at a time however hard it is spun.
func scroll(by: float) -> void:
	if absf(goal - turn) > 0.6:
		_wheel = 0.0
		return
	if signf(by) != signf(_wheel): _wheel = 0.0
	_wheel += by
	if absf(_wheel) >= NOTCH:
		step(int(signf(_wheel)))
		_wheel = 0.0

## A key while the title has the keyboard. True if it was the dial's.
func key(e: InputEventKey) -> bool:
	if not e.pressed or choices.is_empty(): return false
	match e.keycode:
		KEY_LEFT, KEY_UP: if absf(goal - turn) < 1.2: step(-1)
		KEY_RIGHT, KEY_DOWN: if absf(goal - turn) < 1.2: step(1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: if not e.echo: take()
		_: return false
	return true
