extends "res://tools/portrait/lab.gd"

const Guides := preload("res://tools/wardrobe/guides.gd")
const FIGURE := preload("res://tools/wardrobe/foundation.glb")
const FIBRE := preload("res://tools/wardrobe/foundation.gdshader")
const FOOTBED := .034
const BODY := "res://tools/wardrobe/wardrobe.glb"
const CLOTH := preload("res://tools/wardrobe/cloth.gdshader")
const FINISH := {"Tape":1, "Bound":1, "Alloy":2, "Brass":2, "Glove":3, "Hide":3,
	"Rubber":4, "Crepe":4, "Skin":5, "Nail":5, "Knit":6, "Glass":7}
const EYES := 1.578
const VIEWS := [Vector2(.852,1.92),Vector2(1.302,.915),Vector2(1.286,.602),
	Vector2(.779,.873),Vector2(.218,.518),Vector2(EYES,.344)]
var clothes: Node3D
var flight := true
var fitting := true
var split := false
var divider := .5
var guides := false
var marks: Guides
var choices: Array[Button] = []
var figure: Node3D
var fit_materials: Array[ShaderMaterial] = []
var framing := 0
var pivot := 0.
var shadow := ShaderMaterial.new()
var floor_card := MeshInstance3D.new()

func _ready() -> void:
	super()
	if not model: return
	if not ResourceLoader.exists(BODY):
		push_error("Build the wardrobe with tools/wardrobe/source/wardrobe.py first.")
		get_tree().quit(1)
		return
	for id in ["Neck","Rib","Piping","Lining","Canvas","Edge"]:
		model.get_node(id).hide()
	# Pitch in camera space so a profile stays upright when viewed from below.
	model.rotation_order = EULER_ORDER_XYZ
	clothes = load(BODY).instantiate()
	model.add_child(clothes)
	clothes.position.y = -EYES
	for node: MeshInstance3D in clothes.find_children("*","MeshInstance3D"):
		var id := str(node.name).trim_prefix(str(node.get_parent().name))
		var mat := ShaderMaterial.new()
		mat.shader = CLOTH
		var src: StandardMaterial3D = node.mesh.surface_get_material(0)
		var rgb := src.albedo_color
		mat.set_shader_parameter("base",Vector3(rgb.r,rgb.g,rgb.b))
		mat.set_shader_parameter("finish",FINISH.get(id,0))
		mat.set_shader_parameter("eye_height",EYES)
		materials[str(node.name)] = mat
		node.material_override = mat
		fit_materials.append(mat)
	figure = FIGURE.instantiate()
	model.add_child(figure)
	figure.position.y = FOOTBED-EYES
	var shell := figure.get_node("Figure") as MeshInstance3D
	for i in shell.mesh.get_surface_count():
		var id := shell.mesh.surface_get_material(i).resource_name
		var mat := ShaderMaterial.new()
		mat.shader = FIBRE
		mat.set_shader_parameter("eye_height",EYES-FOOTBED)
		mat.set_shader_parameter("fabric",["Skin","Jersey","Binding","Elastic"].find(id))
		shell.set_surface_override_material(i,mat)
		fit_materials.append(mat)
		materials["Figure"+id] = mat
	fitting = dump.is_empty() and not talk_requested
	var card := QuadMesh.new()
	card.size = Vector2(1.4,.85)
	floor_card.mesh = card
	shadow.shader = preload("res://tools/wardrobe/shadow.gdshader")
	floor_card.material_override = shadow
	add_child(floor_card)
	if ui: _fitting_controls()
	paused = true
	frame_view(0)
	apply()

func _fitting_controls() -> void:
	marks = Guides.new()
	ui.add_child(marks)
	marks.theme = HudTheme.theme()
	marks.crown = EYES+model.get_node("Hair").get_aabb().end.y
	var column := VBoxContainer.new()
	var bar := studio_bar(column)
	bar.position = Vector2(14.,14.)
	var labels := ["Body","Base uniform","Flight suit","Compare","Heights"]
	for i in labels.size():
		var button := Button.new()
		button.text = labels[i]
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(104.,30.)
		button.pressed.connect(_choose.bind(i))
		column.add_child(button)
		choices.append(button)

func _choose(index: int) -> void:
	match index:
		0:
			split = false
			fitting = true
		1,2:
			if not split: fitting = false
			flight = index==2
		3:
			split = not split
			if split: divider = .5
		4:
			guides = not guides
			if guides: tilt = 0.
	apply()

func _update_guides() -> void:
	var active := [fitting or split, (not fitting or split) and not flight,
		(not fitting or split) and flight,split,guides]
	for i in choices.size():
		choices[i].theme_type_variation = &"ToggleOn" if active[i] else &"Toggle"
	marks.show_heights = guides
	marks.divider = divider if split else 0.
	marks.footbed = FOOTBED if fitting or split else 0.
	marks.pivot = pivot
	marks.scale_m = camera.size
	marks.tilted = absf(tilt)>.001
	marks.dark = light==1
	marks.queue_redraw()

func frame_view(index: int) -> void:
	framing = index
	pivot = VIEWS[index].x
	camera.size = VIEWS[index].y
	camera.position = Vector3(0.,0.,2.)

func line_view() -> void:
	super()
	frame_view(5)
	pivot = EYES+.016
	camera.size = .373

func apply() -> void:
	super()
	# Keep the chosen landmark fixed on screen through a pitch or an outfit change.
	model.position = model.basis*Vector3.UP*(EYES-pivot)
	figure.visible = fitting or split
	clothes.get_node("Flight").visible = flight and (not fitting or split)
	clothes.get_node("Base").visible = not flight and (not fitting or split)
	var cut := divider if split else 0.
	for mat: ShaderMaterial in fit_materials:
		mat.set_shader_parameter("divider",cut)
	if marks: _update_guides()
	var floor_y := FOOTBED if fitting and not split else 0.
	shadow.set_shader_parameter("divider",cut)
	shadow.set_shader_parameter("sole_shift",FOOTBED*model.basis.y.y)
	floor_card.position = model.basis*Vector3(0.,floor_y-pivot,.045)
	floor_card.position.z = -.65
	floor_card.visible = tilt>-.1
	var stride := model.basis.x*.122
	var toe := model.basis.z
	shadow.set_shader_parameter("stride",Vector2(stride.x,stride.y))
	shadow.set_shader_parameter("forward_dir",Vector2(toe.x,toe.y))

func _input(e: InputEvent) -> void:
	if not dump.is_empty() or not clothes: return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			camera.size = clampf(camera.size*(.92 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.08),.19,2.6)
			return
	if e is InputEventMouseMotion and split and e.shift_pressed and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		divider = clampf(e.position.x/get_viewport().size.x,.04,.96)
		return
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		pivot = clampf(pivot+camera.size*e.relative.y/get_viewport().size.y,0.,1.68)
		return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_U:
				fitting = split or not fitting
				split = false
			KEY_X: _choose(3)
			KEY_M: _choose(4)
			KEY_F:
				if not split: fitting = false
				flight = not flight
			KEY_Z: frame_view((framing+1)%VIEWS.size())
			KEY_R:
				super(e)
				divider = .5
				frame_view(0)
				return
	super(e)

func _process(dt: float) -> void:
	if pending or not clothes: return
	if talk_requested and not dump.is_empty():
		_capture_line()
		return
	if speaking: _advance_line()
	if dump.is_empty():
		if not paused:
			yaw = wrapf(yaw+dt*.48,-PI,PI)
			clock += dt
			lids = Vector2.ONE*maxf(_blink(fposmod(clock,3.2),1.8),float(Input.is_key_pressed(KEY_B)))
		var tool := "Shift + drag   Divider" if split else "M   Heights"
		status.text = "U   Body    F   Outfit    X   Compare    %s    Z   Frame    Drag   Turn    Wheel   Zoom    T   %s    L   %s    Space   Spin    R   Reset    Tab   Hide" % [
			tool,"Stop" if speaking else "Talk",LIGHTS[light][0]]
		apply()
		return
	var shot := frame%8
	flight = frame<8
	frame_view([0,0,0,0,1,2,3,4][shot])
	yaw = deg_to_rad([0,35,90,180,-24,12,37,62][shot])
	apply()
	pending = true
	await RenderingServer.frame_post_draw
	if get_viewport().get_texture().get_image().save_png(dump.path_join("%03d.png"%frame))!=OK:
		get_tree().quit(1)
		return
	frame += 1
	if frame==16:
		print("WARDROBE DONE ",frame)
		get_tree().quit()
	else:
		pending = false
