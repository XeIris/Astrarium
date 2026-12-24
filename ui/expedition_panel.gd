class_name ExpeditionPanel
extends Control

# What the Expedition puts over the world: a prompt for what she can use, the locker's
# choices, a line of keys that fades once read, and the cut to black for boarding.

signal chosen(group: String, id: String)
signal done()

const TITLE := {"fs": 13.0, "ls": 2.4, "up": true, "c": HudTheme.ACCENT}
const KEY := {"fs": 11.0, "c": HudTheme.ACCENT, "fw": 500}
const SAY := {"fs": 11.0, "c": HudTheme.TEXT, "ls": .4}
const HINT := {"fs": 10.0, "c": HudTheme.TEXT, "ls": .6}
const WIDE := 300.0
const HOLD := 9.0

var expedition: Expedition
var prompt: PanelContainer
var prompt_key: Label
var prompt_say: Label
var hint_box: PanelContainer
var hint_l: Label
var locker: HudPanel
var rows := {}
var helmet_b: HudButton
var curtain: ColorRect
var _hint_left := 0.0
var _shown := ""

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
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
	locker = HudPanel.new([16, 16, 16, 16])
	add_child(locker)
	_build_locker()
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

func _heading(text: String) -> void:
	var f := Hud.frame(Hud.label(null, text, Hud.H3), {"bw": 0, "bb": 1, "bc": HudTheme.BORDER, "pad": [0, 0, 5, 0]})
	locker.body.add_child(HudStack.m(f, 12.0, 7.0))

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
	set_veil(0.0)

func set_veil(a: float) -> void:
	curtain.color.a = a

## The keys, shown for a few seconds with why they matter.
func hint(lead := "") -> void:
	var c: ControlBindings = expedition.main.controls
	var name_of := func(action: String) -> String: return Hud.binding_label(c.bindings[action])
	var keys := "%s %s %s %s walk    %s run    %s crouch    drag to look round" % [name_of.call("foot_forward"), name_of.call("foot_left"),
		name_of.call("foot_back"), name_of.call("foot_right"), name_of.call("foot_run"), name_of.call("foot_crouch")]
	hint_l.text = (lead+"    " if lead != "" else "")+keys
	hint_box.visible = true
	hint_box.modulate.a = 1.0
	_hint_left = HOLD
	_layout()

## After the look, the place or the camera changed.
func refresh() -> void:
	if expedition == null or expedition.campus == null: return
	locker.visible = expedition.at == Expedition.At.LOCKER
	if expedition.at in [Expedition.At.LOCKER, Expedition.At.TABLE, Expedition.At.SEAT]:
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
	if expedition.campus == null: return
	var say := ""
	match expedition.at:
		Expedition.At.FOOT:
			var spot := expedition.near()
			if not spot.is_empty(): say = spot.say
		Expedition.At.TABLE: say = "Step back from the table"
		Expedition.At.SEAT: say = "Leave the shuttle"
	if expedition.fading > 0.0: say = ""
	var c: ControlBindings = expedition.main.controls
	if say != "" and expedition.at == Expedition.At.SEAT:
		say += "        %s  %s" % [Hud.binding_label(c.bindings.foot_view), "See the cabin" if expedition.own_eyes else "Look through her eyes"]
	if say == _shown: return
	_shown = say
	prompt.visible = say != ""
	prompt_say.text = say
	prompt_key.text = Hud.binding_label(c.bindings.foot_use)
	_layout()

func _process(dt: float) -> void:
	if not visible or _hint_left <= 0.0: return
	_hint_left -= dt
	hint_box.modulate.a = clampf(_hint_left, 0.0, 1.0)
	if _hint_left <= 0.0: hint_box.visible = false

func _layout() -> void:
	for box: Array in [[prompt, 46.0], [hint_box, 92.0]]:
		var c: Control = box[0]
		c.size = c.get_combined_minimum_size()
		c.position = Vector2(roundf((size.x-c.size.x)*.5), roundf(size.y-box[1]-c.size.y))
	locker.size.x = WIDE
	locker.size.y = minf(locker.natural_height(), size.y-32.0)
	locker.position = Vector2(16.0, maxf(16.0, roundf((size.y-locker.size.y)*.5)))
