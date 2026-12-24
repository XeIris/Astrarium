class_name EventArchive
extends Control

# The Cosmic events tab: the events down the left by year, the chosen one's picture, story,
# instruments and numbers on the right, and Observe. Pictures are frames of the app's own
# source views (assets/events/<id>.webp, tools/event_stills.py); without one the sky stays dark.

signal chosen(id: String)
signal back()

const YEAR := {"fs": 11.0, "ls": 2.0, "c": HudTheme.TEXT_DIM}
const NAME := {"fs": 14.0, "ls": 1.2, "c": HudTheme.TEXT}
const KIND := {"fs": 10.0, "ls": 0.5, "c": HudTheme.TEXT_DIM}
const TITLE := {"fs": 34.0, "ls": 4.0, "up": true, "c": HudTheme.ACCENT, "lh": 1.15}
const LINE := {"fs": 12.0, "ls": 0.6, "c": HudTheme.TEXT}
const BLURB := {"fs": 12.0, "c": HudTheme.TEXT, "lh": 1.55}
const KICK := {"fs": 10.0, "ls": 4.0, "up": true, "c": HudTheme.TEXT_DIM, "fw": 500}

var picture: TextureRect
var shade: TextureRect
var shade_b: TextureRect
var kicker: Label
var intro: Prose
var list: VBoxContainer
var title: Prose
var line: Label
var with_l: Prose
var blurb: Prose
var go: TitleItem
var back_b: TitleItem
var rows := {}
var at := ""
var _fade: Tween = null

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0.012, 0.016, 0.026)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	picture = TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	shade = _gradient(Vector2(0, 0), Vector2(1, 0), 0.92, 0.12)
	shade_b = _gradient(Vector2(0, 0), Vector2(0, 1), 0.0, 0.92)
	kicker = Hud.label(self, "Cosmic events", KICK)
	intro = Hud.label(self, "What happened, when it happened. The event runs on its own clock; the observing is yours.", {"fs": 10.5, "c": HudTheme.TEXT_DIM, "lh": 1.5}, true) as Prose
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(list)
	for id: String in EventCatalog.ORDER:
		var m: Dictionary = EventCatalog.EVENTS[id]
		var c := VBoxContainer.new()
		c.add_theme_constant_override("separation", 2)
		var b := BoxButton.new("Craft", c, "")
		var h := HudRow.new(14.0)
		var y := Hud.label(h, String(m.year), YEAR)
		y.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Hud.label(h, String(m.title), NAME)
		c.add_child(h)
		Hud.label(c, String(m.kind), KIND)
		b.pressed.connect(func(): select(id))
		b.gui_input.connect(func(e): if e is InputEventMouseButton and e.double_click: _go())
		list.add_child(b)
		rows[id] = b
	title = Hud.label(self, "", TITLE, true) as Prose
	line = Hud.label(self, "", LINE)
	with_l = Hud.label(self, "", {"fs": 11.0, "c": HudTheme.ACCENT_2, "lh": 1.5}, true) as Prose
	blurb = Hud.label(self, "", BLURB, true) as Prose
	go = TitleItem.new("Observe")
	go.pressed.connect(_go)
	add_child(go)
	back_b = TitleItem.new("Back")
	back_b.pressed.connect(func(): back.emit())
	add_child(back_b)

func _gradient(a: Vector2, b: Vector2, k0: float, k1: float) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(0.012, 0.016, 0.026, k0))
	g.set_color(1, Color(0.012, 0.016, 0.026, k1))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = a
	gt.fill_to = b
	var r := TextureRect.new()
	r.texture = gt
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r

func open() -> void:
	visible = true
	grab_focus()
	select(at if at != "" else EventCatalog.ORDER[0], true)

func close() -> void:
	visible = false

func _go() -> void:
	if EventCatalog.available(at): chosen.emit(at)

func select(id: String, at_once := false) -> void:
	if id == at and not at_once: return
	at = id
	var m: Dictionary = EventCatalog.EVENTS[id]
	for k in rows: (rows[k] as BoxButton).set_active(k == id)
	title.say(String(m.title))
	line.text = "%s  ·  %s" % [m.date, m.where]
	with_l.say("Observed with %s" % m.with)
	blurb.say(String(m.blurb))
	go.disabled = not EventCatalog.available(id)
	go.modulate.a = 1.0 if not go.disabled else 0.35
	var path := "res://assets/events/%s.webp" % id
	picture.texture = load(path) if ResourceLoader.exists(path) else null
	if _fade: _fade.kill()
	if at_once: picture.modulate.a = 1.0
	else:
		picture.modulate.a = 0.0
		_fade = create_tween()
		_fade.tween_property(picture, "modulate:a", 1.0, 0.45)
	_layout()

func step(dir: int) -> void:
	select(EventCatalog.ORDER[posmod(EventCatalog.ORDER.find(at) + dir, EventCatalog.ORDER.size())])

func _gui_input(e: InputEvent) -> void:
	if not e is InputEventKey or not e.pressed: return
	match (e as InputEventKey).keycode:
		KEY_UP: step(-1)
		KEY_DOWN: step(1)
		KEY_ENTER, KEY_KP_ENTER: _go()
		_: return
	accept_event()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED: _layout()

func _layout() -> void:
	var W := size.x
	var H := size.y
	if W <= 0.0: return
	var m := roundf(clampf(W * 0.05, 28.0, 90.0))
	var lw := clampf(W * 0.24, 260.0, 380.0)
	picture.position = Vector2.ZERO
	picture.size = size
	shade.position = Vector2.ZERO
	shade.size = Vector2(W * 0.75, H)
	shade_b.position = Vector2(0, H * 0.35)
	shade_b.size = Vector2(W, H * 0.65)
	kicker.position = Vector2(m, H * 0.09)
	intro.size = Vector2(lw, 0.0)
	intro.position = Vector2(m, H * 0.09 + 26.0)
	list.size = Vector2(lw, 0.0)
	list.position = Vector2(m, H * 0.09 + 88.0)
	var x := m + lw + clampf(W * 0.05, 32.0, 90.0)
	var cw := clampf(W * 0.42, 300.0, 680.0)
	var fs := int(clampf(H * 0.024, 15.0, 24.0))
	go.set_font_size(fs)
	go.size = go.get_combined_minimum_size()
	back_b.set_font_size(int(fs * 0.72))
	back_b.size = back_b.get_combined_minimum_size()
	var bottom := H - roundf(clampf(H * 0.07, 20.0, 64.0))
	back_b.position = Vector2(m, bottom - back_b.size.y)
	go.position = Vector2(x, bottom - go.size.y)
	# The story runs up from the button.
	var y := go.position.y - 26.0
	for p: Prose in [blurb, with_l]:
		p.size = Vector2(cw, 0.0)
		var h := p.get_combined_minimum_size().y
		p.size = Vector2(cw, h)
		y -= h
		p.position = Vector2(x, y)
		y -= 12.0
	y -= 18.0
	line.position = Vector2(x, y)
	title.size = Vector2(cw + 60.0, 0.0)
	var th := title.get_combined_minimum_size().y
	title.size = Vector2(cw + 60.0, th)
	title.position = Vector2(x, y - th - 8.0)
