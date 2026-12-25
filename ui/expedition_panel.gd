class_name ExpeditionPanel
extends Control

# What the Expedition puts over the world: a prompt for what she can use, the locker's
# choices, what an instrument beside her has recorded, a line of keys that fades once
# read, and the cut to black for boarding.

signal chosen(group: String, id: String)
signal done()

const TITLE := {"fs": 13.0, "ls": 2.4, "up": true, "c": HudTheme.ACCENT}
const KEY := {"fs": 11.0, "c": HudTheme.ACCENT, "fw": 500}
const SAY := {"fs": 11.0, "c": HudTheme.TEXT, "ls": .4}
const HINT := {"fs": 10.0, "c": HudTheme.TEXT, "ls": .6}
const WIDE := 300.0
const HOLD := 9.0

var expedition: Expedition:
	set(v):
		expedition = v
		map.expedition = v
var map := IslandMap.new()
var prompt: PanelContainer
var prompt_key: Label
var prompt_say: Label
var hint_box: PanelContainer
var hint_l: Label
var locker: HudPanel
var sky: HudPanel
var sky_rows := {}
var rows := {}
var helmet_b: HudButton
var curtain: ColorRect
var card: PanelContainer
var card_now: Label
var card_sun: Label
var card_log: Label
var card_plot: LogPlot
var _plotted := []
var _hint_left := 0.0
var _shown := ""

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	# Under the curtain, so that it goes dark with the rest.
	add_child(map)
	curtain = ColorRect.new()
	curtain.color = Color(0.0, 0.0, 0.0, 0.0)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(curtain)
	var line := HudRow.new(9.0)
	prompt_key = Hud.label(null, "", KEY)
	line.add_child(Hud.frame(prompt_key, {"bg": HudTheme.LIT, "bc": HudTheme.BORDER_STRONG, "pad": [2, 8, 2, 8]}))
	prompt_say = Hud.label(line, "", SAY)
	prompt_say.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt = _box(line)
	hint_l = Hud.label(null, "", HINT)
	hint_box = _box(hint_l)
	var stack := HudStack.new()
	Hud.label(stack, "Light sensor", TITLE)
	card_now = Hud.label(stack, "", {"fs": 24.0, "c": HudTheme.TEXT, "fw": 300})
	card_sun = Hud.label(stack, "", HINT)
	card_plot = LogPlot.new()
	stack.add_child(HudStack.m(card_plot, 10.0, 6.0))
	card_log = Hud.label(stack, "", HINT)
	card = _box(stack)
	locker = HudPanel.new([16, 16, 16, 16])
	add_child(locker)
	_build_locker()
	sky = HudPanel.new([16, 16, 16, 16])
	sky.visible = false
	add_child(sky)
	_build_sky()
	resized.connect(_layout)

func _box(child: Control) -> PanelContainer:
	var f := Hud.frame(child, {"bg": Color(HudTheme.PANEL, .82), "bc": HudTheme.BORDER, "pad": [8, 14, 8, 12]})
	f.visible = false
	f.minimum_size_changed.connect(_layout)
	add_child(f)
	return f

func _build_locker() -> void:
	var body := locker.body
	Hud.label(body, "Locker", TITLE)
	_heading("Outfit")
	var outfits := Hud.grid(body, [1.0, 1.0], 6.0, 6.0)
	for id: String in Appearance.PARTS.outfit: _choice(outfits, "parts.outfit", id, Appearance.OUTFITS[id])
	helmet_b = HudButton.new("Toggle", "Helmet", "Wear the helmet or leave it in the locker")
	helmet_b.pressed.connect(func(): chosen.emit("parts.helmet", "off" if expedition.look.parts.helmet == "on" else "on"))
	outfits.add_child(helmet_b)
	for row: Array in [["hair", "Hair"], ["iris", "Eyes"], ["trim", "Suit trim"]]:
		_heading(row[1])
		var options: Dictionary = Appearance.PALETTE[row[0]]
		var grid := Hud.grid(body, [1.0, 1.0, 1.0] if options.size() > 4 else [1.0, 1.0], 6.0, 6.0)
		for id: String in options:
			var option: Array = options[id]
			_choice(grid, "palette."+row[0], id, option[0], Color(option[1]))
	var close_b := HudButton.new("Add", "Done", "Close the locker")
	close_b.pressed.connect(func(): done.emit())
	body.add_child(HudStack.m(close_b, 18.0, 0.0))

# The hour and the weather, each as it comes or as she would have it.
func _build_sky() -> void:
	Hud.label(sky.body, "Sky", TITLE)
	for row: Array in [["kind", "Weather", [["", "As it comes"]]+Skies.KINDS.keys().map(func(id): return [id, Skies.KINDS[id].name])],
			["hour", "Hour", [["natural", "As it goes"]]+Skies.HOURS.keys().map(func(id): return [id, Skies.HOURS[id][0]])]]:
		_heading(row[1], sky)
		var grid := Hud.grid(sky.body, [1.0, 1.0], 6.0, 6.0)
		for option: Array in row[2]:
			var b := HudButton.new("Toggle", option[1], "")
			b.pressed.connect(func():
				var skies := expedition.campus.skies
				expedition.ask_sky(option[0] if row[0] == "kind" else skies.asked, option[0] if row[0] == "hour" else "")
				_hour = option[0] if row[0] == "hour" else _hour
				show_sky(true))
			grid.add_child(b)
			sky_rows[row[0]+option[0]] = b
	var close_b := HudButton.new("Add", "Done", "Close")
	close_b.pressed.connect(func(): show_sky(false))
	sky.body.add_child(HudStack.m(close_b, 18.0, 0.0))

var _hour := "natural"

func sky_open() -> bool:
	return sky.visible

func show_sky(on: bool) -> void:
	sky.visible = on and expedition.campus != null and expedition.at != Expedition.At.LOCKER
	if sky.visible:
		var skies := expedition.campus.skies
		for id: String in sky_rows: sky_rows[id].set_active(id == "kind"+skies.asked or id == "hour"+(_hour if skies.shift != 0.0 else "natural"))
	_layout()

func _heading(text: String, to: HudPanel = null) -> void:
	var f := Hud.frame(Hud.label(null, text, Hud.H3), {"bw": 0, "bb": 1, "bc": HudTheme.BORDER, "pad": [0, 0, 5, 0]})
	(locker if to == null else to).body.add_child(HudStack.m(f, 12.0, 7.0))

func _choice(parent: Control, group: String, id: String, text: String, swatch := Color.TRANSPARENT) -> void:
	var line := HudRow.new(8.0)
	var b := BoxButton.new("Craft", line, "")
	if swatch != Color.TRANSPARENT:
		var chip := ColorRect.new()
		chip.color = swatch
		chip.custom_minimum_size = Vector2(12, 12)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(chip)
	b.tint(Hud.label(line, text, {"fs": 10.5, "c": HudTheme.TEXT, "ls": .4}))
	b.pressed.connect(func(): chosen.emit(group, id))
	parent.add_child(b)
	if not rows.has(group): rows[group] = {}
	rows[group][id] = b

func open() -> void:
	visible = true
	hint_box.visible = false
	_hint_left = 0.0
	refresh()

func close() -> void:
	visible = false
	map.open(false)
	set_veil(0.0)

func set_veil(a: float) -> void:
	curtain.color.a = a

## The keys, shown for a few seconds with why they matter.
func hint(lead := "") -> void:
	var c: ControlBindings = expedition.main.controls
	var name_of := func(action: String) -> String: return Hud.binding_label(c.bindings[action])
	var keys := "%s %s %s %s walk    %s run    %s crouch    %s jump    %s map    %s weather and hour    drag to look round" % [name_of.call("foot_forward"), name_of.call("foot_left"),
		name_of.call("foot_back"), name_of.call("foot_right"), name_of.call("foot_run"), name_of.call("foot_crouch"), name_of.call("foot_jump"), name_of.call("foot_map"), name_of.call("foot_sky")]
	hint_l.text = (lead+"    " if lead != "" else "")+keys
	hint_box.visible = true
	hint_box.modulate.a = 1.0
	_hint_left = HOLD
	_layout()

## After the look, the place or the camera changed.
func refresh() -> void:
	if expedition == null or not expedition.here(): return
	locker.visible = expedition.at == Expedition.At.LOCKER
	if locker.visible or expedition.campus == null: sky.visible = false
	if expedition.at in [Expedition.At.LOCKER, Expedition.At.TABLE, Expedition.At.SEAT, Expedition.At.ABOARD, Expedition.At.WINDOW, Expedition.At.SCREEN]:
		hint_box.visible = false
		_hint_left = 0.0
	var look := expedition.look
	for group: String in rows:
		var now: String = look[group.get_slice(".", 0)][group.get_slice(".", 1)]
		for id: String in rows[group]: rows[group][id].set_active(id == now)
	for id: String in rows["parts.outfit"]: rows["parts.outfit"][id].visible = expedition.she.has_outfit(id)
	helmet_b.visible = look.parts.outfit == "pressure"
	helmet_b.set_active(look.parts.helmet == "on")
	sync()
	_layout()

func sync() -> void:
	if not expedition.here() and not expedition.loading: return
	var c: ControlBindings = expedition.main.controls
	var offer := expedition.offer()
	var say: String = offer.get("say", "")
	for more: Array in offer.get("more", []): say += "        %s  %s" % [Hud.binding_label(c.bindings[more[0]]), more[1]]
	if offer.has("note"): say += "        " + offer.note
	say = say.strip_edges()
	_read()
	if say == _shown: return
	_shown = say
	prompt.visible = say != ""
	prompt_say.text = say
	prompt_key.get_parent().visible = offer.get("key", true)
	prompt_key.text = Hud.binding_label(c.bindings.foot_use)
	_layout()

# What the light sensor beside her has written down so far.
func _read() -> void:
	var s: LightSensor = expedition.walk.beside() if expedition.at == Expedition.At.OUT and expedition.walk != null else null
	if card.visible != (s != null):
		card.visible = s != null
		_layout()
	if s == null: return
	var now: float = s.reading(expedition.walk.sun, expedition.walk.flux, expedition.walk.disc)
	card_now.text = "%d W/m²" % roundi(now)
	var up := rad_to_deg(asin(clampf(expedition.walk.sun.y, -1.0, 1.0)))
	card_sun.text = "Sun %.1f° %s the horizontal" % [absf(up), "over" if up >= 0.0 else "under"]
	if _plotted == [s.id, s.log.size()]: return
	_plotted = [s.id, s.log.size()]
	card_log.text = "First reading, then one each half hour" if s.log.size() == 1 else "%d readings over %.1f h" % [s.log.size(), float(s.log[-1][0])/3600.0]
	card_plot.show_log(s.log)

func _process(dt: float) -> void:
	if not visible: return
	map.follow(dt)
	if _hint_left <= 0.0: return
	_hint_left -= dt
	hint_box.modulate.a = clampf(_hint_left, 0.0, 1.0)
	if _hint_left <= 0.0: hint_box.visible = false

func _layout() -> void:
	for box: Array in [[prompt, 46.0], [hint_box, 92.0]]:
		var c: Control = box[0]
		c.size = c.get_combined_minimum_size()
		c.position = Vector2(roundf((size.x-c.size.x)*.5), roundf(size.y-box[1]-c.size.y))
	card.size = card.get_combined_minimum_size()
	card.position = Vector2(size.x-card.size.x-24.0, roundf((size.y-card.size.y)*.5))
	for side: HudPanel in [locker, sky]:
		side.size.x = WIDE
		side.size.y = minf(side.natural_height(), size.y-32.0)
		side.position = Vector2(16.0, maxf(16.0, roundf((size.y-side.size.y)*.5)))

## Sunlight against time, from an instrument's own record.
class LogPlot extends Control:
	var rows: Array = []

	func _init() -> void:
		custom_minimum_size = Vector2(230.0, 84.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_log(from: Array) -> void:
		rows = from.duplicate()
		queue_redraw()

	func _draw() -> void:
		var floor_y := size.y-1.0
		draw_line(Vector2(0.0, floor_y), Vector2(size.x, floor_y), HudTheme.BORDER_STRONG, 1.0)
		for k in 2: draw_line(Vector2(0.0, floor_y*(k*.5)), Vector2(size.x, floor_y*(k*.5)), HudTheme.BORDER, 1.0)
		if rows.is_empty(): return
		var span := maxf(float(rows[-1][0]), LightSensor.EVERY*4.0)
		var high := 160.0
		for row: Array in rows: high = maxf(high, float(row[1])*1.25)
		var at := PackedVector2Array()
		for row: Array in rows: at.append(Vector2(float(row[0])/span*size.x, floor_y*(1.0-float(row[1])/high)))
		if at.size() > 1: draw_polyline(at, HudTheme.ACCENT, 1.5, true)
		draw_circle(at[-1], 2.6, HudTheme.ACCENT)
