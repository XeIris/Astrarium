class_name MousePrefs
extends RefCounted

# Settings › Controls › Mouse, saved in user://app.json beside the app icon and the Developer switch
# (AppIcon.file_path). Read once at start; `invert_y` is what the vehicles read.

const JsonFile = preload("res://core/json_file.gd")
## Pointing a rotorcraft: true pulls the nose up as the mouse comes toward you, as a flight stick does.
static var invert_y := false
static var last_error := ""

static func _valid(data: Dictionary) -> bool:
	return not data.has("invertMouseY") or data.invertMouseY is bool

static func load_saved() -> void:
	var result := JsonFile.read_dict(AppIcon.file_path, _valid)
	invert_y = result.error == OK and bool(result.data.get("invertMouseY", false))

## Set and remember it. False when the file could not be written (last_error says why); it still applies.
static func set_invert_y(on: bool) -> bool:
	invert_y = on
	last_error = ""
	var result := JsonFile.read_dict(AppIcon.file_path, _valid)
	if result.pending or (result.error != OK and result.error != ERR_FILE_NOT_FOUND):
		last_error = "Mouse setting not saved: repair %s first." % AppIcon.file_path
		return false
	var data: Dictionary = result.data if result.error == OK else {}
	data.invertMouseY = on
	result = JsonFile.write_dict(AppIcon.file_path, data)
	last_error = result.message
	return result.error == OK
