class_name DriveConsole
extends Control

# At a vehicle's controls on a world (SurfaceTraverse): what it is doing, and every key that drives it
# labelled from the live bindings, along the bottom of the frame as the flight console is.

const NAME := {"fs": 8.5, "ls": 2.4, "up": true, "c": HudTheme.ACCENT, "fw": 500}
const MODE := {"fs": 8.5, "ls": 1.6, "up": true, "c": HudTheme.ACCENT_2}
const STATUS := {"fs": 10.5, "c": HudTheme.TEXT}
const CAP := {"fs": 9.5, "c": HudTheme.TEXT, "fw": 500}
const DOES := {"fs": 9.5, "c": HudTheme.TEXT_DIM}

var panel: HudPanel
var name_l: Label
var mode_l: Label
var status_l: Label
var keys: HFlowContainer
var _legend := []

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel = HudPanel.new([10, 18, 12, 18], false)
	add_child(panel)
	var col := panel.body
	var top := Hud.hbox(col, 12.0, 0.0, 6.0)
	name_l = Hud.label(top, "", NAME)
	mode_l = Hud.label(top, "", MODE)
	status_l = Hud.label(col, "", STATUS)
	status_l.clip_text = true
	keys = HFlowContainer.new()
	keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	keys.add_theme_constant_override("h_separation", 16)
	keys.add_theme_constant_override("v_separation", 6)
	col.add_child(Hud.m(keys, 10.0))

func height() -> float:
	return panel.get_combined_minimum_size().y

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		panel.size = size

## `legend`: [[keys], what they do], as SurfaceTraverse.legend gives it.
func update(vehicle: String, mode: String, status: String, legend: Array) -> void:
	if name_l.text != vehicle: name_l.text = vehicle
	if mode_l.text != mode: mode_l.text = mode
	if status_l.text != status: status_l.text = status
	if legend == _legend: return
	_legend = legend.duplicate(true)
	for c in keys.get_children(): c.queue_free()
	for item: Array in legend:
		var row := Hud.hbox(keys, 4.0)
		for k: String in item[0]:
			var cap := Hud.label(null, k, CAP)
			row.add_child(Hud.frame(cap, {"bc": HudTheme.BORDER_STRONG, "rad": 3, "pad": [1, 6, 1, 6]}))
		var does := Hud.label(row, item[1], DOES)
		does.size_flags_vertical = Control.SIZE_SHRINK_CENTER

## The aim at the middle of the frame, and where the craft is going, while the mouse points a rotorcraft.
class Reticle extends Control:
	## Where the craft is going, as a fraction of the frame; shown when `going` is true.
	var to := Vector2(0.5, 0.5)
	var going := false
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func set_state(at: Vector2, on: bool) -> void:
		if at.is_equal_approx(to) and on == going: return
		to = at
		going = on
		queue_redraw()
	func _draw() -> void:
		var c := size * 0.5
		var col := Color(HudTheme.ACCENT, 0.75)
		# The aim: a ring with a gap at each quarter.
		for i in 4:
			var a := i * PI * 0.5 + 0.3
			draw_arc(c, 13.0, a, a + PI * 0.5 - 0.6, 10, col, 1.5, true)
		draw_circle(c, 1.5, col)
		if going:
			# The flight-path marker: a small circle with wings, where the velocity points.
			var p := to * size
			var g := Color(HudTheme.ACCENT_2, 0.9)
			draw_arc(p, 5.0, 0.0, TAU, 16, g, 1.5, true)
			draw_line(p + Vector2(5, 0), p + Vector2(13, 0), g, 1.5, true)
			draw_line(p - Vector2(5, 0), p - Vector2(13, 0), g, 1.5, true)
			draw_line(p - Vector2(0, 5), p - Vector2(0, 10), g, 1.5, true)
