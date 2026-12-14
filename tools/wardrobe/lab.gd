extends "res://tools/portrait/lab.gd"

const BODY := "res://tools/wardrobe/wardrobe.glb"
const CLOTH := preload("res://tools/wardrobe/cloth.gdshader")
const FINISH := {"Tape":1, "Bound":1, "Alloy":2, "Brass":2, "Glove":3, "Hide":3,
	"Rubber":4, "Crepe":4, "Skin":5, "Nail":5, "Knit":6, "Glass":7}
const EYES := 1.578
const VIEWS := [Vector2(.852,1.92),Vector2(1.302,.915),Vector2(1.286,.602),
	Vector2(.779,.873),Vector2(.218,.518),Vector2(EYES,.344)]
var clothes: Node3D
var flight := true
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
	var card := QuadMesh.new()
	card.size = Vector2(1.4,.85)
	floor_card.mesh = card
	shadow.shader = preload("res://tools/wardrobe/shadow.gdshader")
	floor_card.material_override = shadow
	add_child(floor_card)
	paused = true
	frame_view(0)
	apply()

func frame_view(index: int) -> void:
	framing = index
	pivot = VIEWS[index].x
	camera.size = VIEWS[index].y
	camera.position = Vector3(0.,0.,2.)

func apply() -> void:
	super()
	# Keep the chosen landmark fixed on screen through a pitch or an outfit change.
	model.position = model.basis*Vector3.UP*(EYES-pivot)
	clothes.get_node("Flight").visible = flight
	clothes.get_node("Base").visible = not flight
	floor_card.position = model.basis*Vector3(0.,-pivot,.045)
	floor_card.position.z = -.65
	floor_card.visible = tilt>-.1
	var stride := model.basis.x*.165
	var toe := model.basis.z
	shadow.set_shader_parameter("stride",Vector2(stride.x,stride.y))
	shadow.set_shader_parameter("forward_dir",Vector2(toe.x,toe.y))

func _input(e: InputEvent) -> void:
	if not dump.is_empty() or not clothes: return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			camera.size = clampf(camera.size*(.92 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.08),.19,2.6)
			return
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		pivot = clampf(pivot+camera.size*e.relative.y/get_viewport().size.y,0.,1.68)
		return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_F: flight = not flight
			KEY_Z: frame_view((framing+1)%VIEWS.size())
			KEY_R:
				super(e)
				frame_view(0)
				return
	super(e)

func _process(dt: float) -> void:
	if pending or not clothes: return
	if dump.is_empty():
		if not paused:
			yaw = wrapf(yaw+dt*.48,-PI,PI)
			clock += dt
			lids = Vector2.ONE*maxf(_blink(fposmod(clock,3.2),1.8),float(Input.is_key_pressed(KEY_B)))
		status.text = "F   %s     P   %s     Z   Frame     Drag   Turn     Wheel   Zoom     Middle   Pan     G   %s     L   %s     C   %s     1–5   Expression     Space   Spin     R   Reset     Tab   Hide" % [
			"Flight suit" if flight else "Base uniform",face_label(),"Camera" if watch_camera else "Free gaze",LIGHTS[light][0],"Cel" if cel else "Soft"]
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
