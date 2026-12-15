extends Control

# Heights are stations in the shared outfit frame. A tilted view would
# foreshorten the ruler, so show it only when the camera is level.
const STATIONS := {"Eyes":1.578, "Chest":1.255, "Waist":1.042, "Hip":.868, "Knee":.491}
var show_heights := false
var divider := 0.
var footbed := 0.
var pivot := 0.
var scale_m := 1.
var crown := 0.
var tilted := false
var dark := false

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _draw() -> void:
	var ink := HudTheme.TEXT if dark else HudTheme.BG
	var font := get_theme_default_font()
	if divider>0.:
		var at := size.x*divider
		draw_line(Vector2(at,0.),Vector2(at,size.y),Color(ink,.42),1.)
	if not show_heights: return
	if tilted:
		draw_string(font,Vector2(size.x-174.,35.),"R   Level for heights",-1,-1,13,ink)
		return
	var marks := STATIONS.duplicate()
	marks["Height"] = crown
	marks["Floor"] = footbed
	var right := size.x-20.
	var end := right-128.
	var width := minf(size.x*.33,.34*size.y/scale_m)
	var left := minf(end-10.,size.x*.5+width)
	for id in marks:
		var h: float = marks[id]
		var y := roundf(size.y*(.5+(pivot-h)/scale_m))
		if y<20. or y>size.y-35.: continue
		draw_line(Vector2(left,y),Vector2(end,y),Color(ink,.44),1.)
		draw_line(Vector2(left,y-3),Vector2(left,y+3),ink,1.)
		draw_string(font,Vector2(end+8.,y+4.),id,HORIZONTAL_ALIGNMENT_LEFT,56.,12,ink)
		draw_string(font,Vector2(end+61.,y+4.),"%.1f cm"%[(h-footbed)*100.],HORIZONTAL_ALIGNMENT_RIGHT,67.,12,ink)
