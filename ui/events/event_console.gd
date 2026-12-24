class_name EventConsole
extends HudStack

# The instrument in hand: a column of standard HUD widgets and EventPlots that the deck
# docks beside the view, or gives the whole frame in the Data view (`wide`). It holds no
# state of the run, so the deck may throw it away and build() it again at another width.

const HEAD := {"fs": 10.0, "ls": 2.6, "up": true, "c": HudTheme.TEXT_DIM, "fw": 500}
const NOTE := {"fs": 10.0, "c": HudTheme.TEXT_DIM, "lh": 1.5}
const BIG := {"fs": 20.0, "c": HudTheme.ACCENT, "ls": 0.5}
const KEY := {"fs": 10.0, "c": HudTheme.TEXT_DIM}
const VAL := {"fs": 11.0, "c": HudTheme.ACCENT}

var _run: WeakRef
var run: EventRun:
	get: return _run.get_ref() as EventRun
var wide := false
var _vals := {}

func _init() -> void:
	super(false)

func open(r: EventRun, is_wide: bool) -> void:
	_run = weakref(r)
	wide = is_wide
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_vals.clear()
	build()
	sync()

## Fill the column for run.station (and `wide`).
func build() -> void:
	pass

## Per frame, for live traces.
func tick(_dt: float) -> void:
	pass

## Readouts and button states: called ten times a second and after any change.
func sync() -> void:
	pass

# PIECES

func head(parent: Node, text: String, first := false) -> void:
	var f := Hud.frame(Hud.label(null, text, HEAD), {"bw": 0, "bb": 1, "bc": HudTheme.BORDER, "pad": [0, 0, 6, 0]})
	parent.add_child(HudStack.m(f, 0.0 if first else 16.0, 9.0))

func note(parent: Node, text: String, key := "") -> Prose:
	var l := Hud.label(parent, text, NOTE, true) as Prose
	HudStack.m(l, 2.0, 8.0)
	if key != "": _vals[key] = l
	return l

func button(parent: Node, kind: String, text: String, on_press: Callable, tip := "") -> HudButton:
	var b := HudButton.new(kind, text, tip)
	b.as_written = text.length() == 1 or "0123456789¼½".contains(text.left(1))
	b.pressed.connect(on_press)
	parent.add_child(HudStack.m(b, 0.0, 8.0))
	return b

## A row of toggles for one choice: `opts` [[value, label, tip], …]; set_choice() lights one.
func choice(parent: Node, key: String, opts: Array, on_pick: Callable, cols := 0) -> HudGrid:
	var tracks := []
	for i in (cols if cols > 0 else opts.size()): tracks.append(1.0)
	var g := Hud.grid(parent, tracks, 6.0, 6.0, 0.0, 8.0)
	var row := {}
	for o: Array in opts:
		row[o[0]] = button(g, "Toggle", String(o[1]), on_pick.bind(o[0]), String(o[2]) if o.size() > 2 else "")
	_vals["choice:" + key] = row
	return g

func set_choice(key: String, value: Variant) -> void:
	var row: Dictionary = _vals.get("choice:" + key, {})
	for k in row: (row[k] as HudButton).set_active(k == value)

## Label and value pairs in two columns; put() fills them.
func facts(parent: Node, rows: Array, cols := 2) -> HudGrid:
	var tracks := []
	for i in cols: tracks.append(1.0)
	var g := Hud.grid(parent, tracks, 14.0, 5.0, 0.0, 10.0)
	for r: Array in rows:
		var h := Hud.hbox(g, 6.0)
		var k := Hud.label(h, String(r[1]), KEY)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if r.size() > 2:
			k.tooltip_text = String(r[2])
			k.mouse_filter = Control.MOUSE_FILTER_PASS
		_vals[r[0]] = Hud.label(h, "—", VAL)
	return g

func put(key: String, text: String, col := HudTheme.ACCENT) -> void:
	var l = _vals.get(key)
	if l == null: return
	if l is Prose: (l as Prose).say(text)
	elif (l as Label).text != text: (l as Label).text = text
	if not l is Prose: (l as Label).self_modulate = col if col != HudTheme.ACCENT else Color.WHITE

func slider(parent: Node, text: String, tip: String, lo: float, hi: float, step: float, v: float, on_move: Callable, key := "") -> HudSlider:
	var s := HudSlider.new(lo, hi, step, v)
	var row := Hud.range_row(parent, text, tip, s, "")
	if key != "": _vals[key] = row.get("val")
	s.moved.connect(on_move)
	return s
