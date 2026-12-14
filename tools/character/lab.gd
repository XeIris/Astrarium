extends Node3D

const Explorer := preload("res://tools/character/explorer.gd")
var actor := Explorer.new()
var cam := Camera3D.new()
var info := Label.new()
var bg := ShaderMaterial.new()
var view_height := .59
var angle := .24
var walk := false
var blend := 0.
var elapsed := 0.
var phase := 0.
var dump := ""
var frame := 0
var recording := false
var pending := false

func _ready() -> void:
	add_child(actor)
	actor.build()
	if actor.materials.is_empty():
		get_tree().quit(1)
		return
	add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	get_viewport().msaa_3d = Viewport.MSAA_4X
	var wall := MeshInstance3D.new()
	wall.mesh = QuadMesh.new()
	wall.extra_cull_margin = 10.
	add_child(wall)
	bg.shader = preload("res://tools/character/backdrop.gdshader")
	wall.material_override = bg
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(info)
	info.position = Vector2(32,28)
	info.theme = HudTheme.theme()
	var help := Label.new()
	var bar := Hud.frame(help,{"bg":HudTheme.PANEL,"bw":0,"bt":1,"pad":[8,10,8,10]})
	layer.add_child(bar)
	bar.theme = info.theme
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.text = "1 – 3   Preset       H   Hair color       B   Bob length       E   Eyes       F   Outfit       Space   Walk       C   Camera       Drag   Orbit       Scroll   Zoom"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("dump="): dump = arg.trim_prefix("dump=")
		if arg == "clean": layer.hide()
		if arg == "reel": recording = true
	_refresh()

func _refresh() -> void:
	info.text = "A S T R A R I U M    /    CHARACTER LAB\n\n%s   ·   %s\nHair   %s     Eyes   %s" % [
		"Flight suit" if actor.flight else "Base uniform","Walk" if walk else "Idle",
		Explorer.LOOKS[actor.hair][0], Explorer.LOOKS[actor.eyes][0]]

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		angle -= event.relative.x*.008
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: view_height = maxf(.36,view_height*.9)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN: view_height = minf(2.05,view_height/.9)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE: get_tree().quit()
			KEY_1,KEY_2,KEY_3: _preset(event.keycode-KEY_1)
			KEY_B: actor.haircut((actor.cut+1)%3)
			KEY_H: actor.style((actor.hair+1)%3,actor.eyes,actor.flight)
			KEY_E: actor.style(actor.hair,(actor.eyes+1)%3,actor.flight)
			KEY_F: actor.style(actor.hair,actor.eyes,not actor.flight)
			KEY_C: view_height = 1.98 if view_height < 1. else .59
			KEY_SPACE: walk = not walk
		_refresh()

func _preset(id: int) -> void:
	actor.style(id,id,actor.flight)
	actor.haircut(id)

func _study() -> void:
	var shot := frame/60 if recording else frame
	var u := float(frame%60)/60. if recording else 0.4
	var look: int = [0,1,2,0,0,0,0,0][shot]
	walk = shot >= 4
	blend = 1. if walk else 0.
	view_height = .59 if shot < 3 else 1.98
	angle = lerpf(-.48,.50,u)
	if shot == 1: angle = lerpf(.46,-.36,u)
	if shot == 2: angle = lerpf(-.76,.02,u)
	if shot == 3: angle = lerpf(.65,-.08,u)
	if shot == 4: angle = lerpf(-.08,-1.36,u)
	if shot == 5: angle = lerpf(1.52,.18,u)
	if shot == 6: angle = 3.05
	if shot == 7: angle = -1.50
	var suit := shot in [0,2,5,6]
	if look != actor.hair or actor.flight != suit:
		actor.style(look,look,suit)
		actor.haircut(look)
	_refresh()

func _process(dt: float) -> void:
	if pending: return
	if dump != "":
		dt = 1./30.
		_study()
	elapsed += dt
	blend = move_toward(blend,1. if walk else 0.,dt*3.5)
	phase = fposmod(phase+dt*blend/Explorer.PERIOD,1.)
	actor.pose(elapsed,phase,blend)
	actor.rotation.y = angle
	cam.size = view_height
	var aim := 1.51-(view_height-.59)*.455
	cam.position = Vector3(0,aim,3)
	bg.set_shader_parameter("floor_y",.5+aim/view_height)
	bg.set_shader_parameter("stride",phase*Explorer.STRIDE/view_height)
	if dump != "":
		pending = true
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		if image.save_png(dump.path_join("%03d.png"%frame)) != OK:
			get_tree().quit(1)
			return
		frame += 1
		if frame == (360 if recording else 8):
			print("CHARACTER STUDY frames=",frame)
			get_tree().quit()
		else:
			pending = false
