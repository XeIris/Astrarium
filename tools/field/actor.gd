extends Explorer

# The explorer on the field course, with the studio's outfit and body comparisons.
var ui: CanvasLayer
var status: Label
var flight := true
var fitting := false
var split := false
var divider := .5
const KEY := Vector3(1.02,1.,.99)
const FILL := Vector3(.9,.91,1.)

func _ready() -> void:
	light(KEY,FILL,0.,1.,false)
	dress(true)

func dress(suit: bool) -> void:
	flight = suit
	figure.visible = fitting or split
	clothes.get_node("Base").visible = not suit and (not fitting or split)
	clothes.get_node("Flight").visible = suit and (not fitting or split)
	for mat: ShaderMaterial in wardrobe.split:
		mat.set_shader_parameter("divider",divider if split else 0.)

# The labs share Astrarium's theme without loading the entire game HUD.
func studio_bar(content: Control) -> PanelContainer:
	var bar := PanelContainer.new()
	bar.theme = HudTheme.theme().duplicate()
	bar.theme.set_stylebox("panel","PanelContainer",HudTheme.stylebox({"bg":HudTheme.PANEL,"bw":0,"pad":[9,14,9,14]}))
	bar.add_child(content)
	ui.add_child(bar)
	return bar
