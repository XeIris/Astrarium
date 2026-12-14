extends Node3D

const MODEL := "res://tools/portrait/terrace.glb"
const SURFACE := preload("res://tools/portrait/portrait.gdshader")
const KINDS := {"Face":1,"Sclera":2,"Iris":3,"Neck":4,"Rib":5,"Piping":6,"Stud":6,
	"Ears":7,"Brow":8,"Hair":9,"Fringe":9,"Pin":6,"Lining":10,"Canvas":10,"Edge":10}
const LIGHTS := [
	["Window",Vector3(-.55,.42,.94),Vector3(1.02,1.,.99),Vector3(.9,.91,1.)],
	["Dawn",Vector3(.86,.24,.58),Vector3(1.11,.944,.82),Vector3(.80,.80,.94)],
	["Overhead",Vector3(.18,1.,.27),Vector3(1.,1.,1.03),Vector3(.91,.86,.88)],
	["Rim",Vector3(-.69,.28,-.8),Vector3(1.3,1.04,.8),Vector3(.92,.94,1.)],
]

var model: Node3D
var camera: Camera3D
var materials := {}
var controls := {}
var yaw := 0.
var tilt := 0.
var light := 0
var gaze := Vector2.ZERO
var lids := Vector2.ZERO
var smile := 0.
var focus := 0.
var hair := true
var cel := false
var clock := 0.
var frame := 0
var pending := false
var dump := ""
var paused := false
var backdrop := ShaderMaterial.new()
var ui: CanvasLayer
var status: Label
var roll := 0.
var reel := false
var review := -1
const REVIEW_ANGLES := [Vector2(45,0), Vector2(45,-22), Vector2(0,-22),
	Vector2(-45,-22), Vector2(-45,0), Vector2.ZERO]
const FPS := 30
const DURATION := 12

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "cel": cel = true
		if arg == "reel": reel = true
		if arg.begins_with("dump="): dump = arg.trim_prefix("dump=")
	if not ResourceLoader.exists(MODEL):
		push_error("Build the portrait with tools/portrait/source/terrace.py first.")
		get_tree().quit(1)
		return
	model = load(MODEL).instantiate()
	add_child(model)
	for node: MeshInstance3D in model.find_children("*","MeshInstance3D"):
		var mat := ShaderMaterial.new()
		mat.shader = SURFACE
		var src: StandardMaterial3D = node.mesh.surface_get_material(0)
		var rgb := src.albedo_color
		mat.set_shader_parameter("base",Vector3(rgb.r,rgb.g,rgb.b))
		mat.set_shader_parameter("part",KINDS.get(str(node.name),0))
		materials[str(node.name)] = mat
		node.material_override = mat
		for i in node.get_blend_shape_count():
			var key := str(node.mesh.get_blend_shape_name(i))
			if not controls.has(key): controls[key] = []
			controls[key].append([node,i])
	var wall := MeshInstance3D.new()
	wall.mesh = QuadMesh.new()
	wall.extra_cull_margin = 5.
	backdrop.shader = preload("res://tools/portrait/paper.gdshader")
	wall.material_override = backdrop
	add_child(wall)
	if dump.is_empty(): _panel()
	camera = Camera3D.new()
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = .344
	camera.position = Vector3(0.,-.006,1.)
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("d8d3ce")
	get_viewport().msaa_3d = Viewport.MSAA_4X

func set_key(key: String, amount: float) -> void:
	for entry: Array in controls[key]:
		var weight := amount
		# Both lids follow a vertical glance. Let the blink take over
		# at closure while the iris holds its aim under the lid.
		if key in ["LookUp","LookDown"] and entry[0].name != &"Iris":
			weight *= 1.-minf(lids.x,lids.y)
		entry[0].set_blend_shape_value(entry[1],weight)

func apply() -> void:
	model.rotation = Vector3(tilt,yaw,roll)
	var sunset := 1. if light == 1 else 0.
	backdrop.set_shader_parameter("evening",sunset)
	set_key("BlinkL",lids.x)
	set_key("BlinkR",lids.y)
	set_key("LookLeft",maxf(-gaze.x,0.))
	set_key("LookRight",maxf(gaze.x,0.))
	set_key("LookUp",maxf(-gaze.y,0.))
	set_key("LookDown",maxf(gaze.y,0.))
	set_key("Smile",smile)
	set_key("Focus",focus)
	for id in materials:
		var mat: ShaderMaterial = materials[id]
		mat.set_shader_parameter("light_dir",LIGHTS[light][1].normalized())
		mat.set_shader_parameter("light_color",LIGHTS[light][2])
		mat.set_shader_parameter("fill_color",LIGHTS[light][3])
		mat.set_shader_parameter("blink",lids)
		mat.set_shader_parameter("fringe",hair)
		mat.set_shader_parameter("sunset",sunset)
		mat.set_shader_parameter("look_y",gaze.y)
		mat.set_shader_parameter("look_x",gaze.x)
		mat.set_shader_parameter("cel",cel)
		mat.set_shader_parameter("smile",smile)
		if id in ["Hair","Fringe","Pin"]:
			model.get_node(id).visible = hair

func _pose(idx: int) -> void:
	yaw = deg_to_rad([0,30,60,90,-30,-60,-90,0,0,0,0,0,0,0,0,0][idx])
	tilt = deg_to_rad(-14.) if idx==7 else 0.
	lids = Vector2.ONE*(.5 if idx==8 else (1. if idx==9 else 0.))
	gaze = Vector2(-.83,.65) if idx==10 else Vector2.ZERO
	smile = 1. if idx==11 else 0.
	focus = 1. if idx==12 else 0.
	light = maxi(0,idx-12)

func _panel() -> void:
	ui = CanvasLayer.new()
	status = Label.new()
	add_child(ui)
	var bar := Hud.frame(status,{"bg":HudTheme.PANEL,"bw":0,"pad":[9,14,9,14]})
	ui.add_child(bar)
	bar.theme = HudTheme.theme()
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _input(e: InputEvent) -> void:
	if not dump.is_empty() or not model: return
	if e is InputEventMouseButton:
		if e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			camera.size = clampf(camera.size*(1.08 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else .93),.135,.37)
	if e is InputEventMouseMotion:
		if e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			paused = true
			yaw = clampf(yaw+.007*e.relative.x,-PI,PI)
			tilt = clampf(tilt+.006*e.relative.y,-.39,.39)
		if e.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			paused = true
			gaze = (gaze+e.relative*.012).clamp(Vector2(-1,-1),Vector2.ONE)
	if e is InputEventKey and not e.echo:
		if e.keycode==KEY_B:
			lids = Vector2.ONE if e.pressed else Vector2.ZERO
			return
		if not e.pressed: return
		match e.keycode:
			KEY_ESCAPE: get_tree().quit()
			KEY_SPACE: paused = not paused
			KEY_H: hair = not hair
			KEY_C: cel = not cel
			KEY_L: light = (light+1)%LIGHTS.size()
			KEY_TAB: ui.visible = not ui.visible
			KEY_V:
				paused = true
				review = (review+1)%REVIEW_ANGLES.size()
				var pose: Vector2 = REVIEW_ANGLES[review]
				yaw = deg_to_rad(pose.x)
				tilt = deg_to_rad(pose.y)
				roll = 0.
			KEY_R:
				paused = true
				review = -1
				_pose(0)
				camera.size = .344
			KEY_1,KEY_2,KEY_3:
				paused = true
				smile = 1. if e.keycode==KEY_2 else 0.
				focus = 1. if e.keycode==KEY_3 else 0.

func _blink(t: float, at: float) -> float:
	return smoothstep(at-.098,at,t)*(1.-smoothstep(at+.025,at+.16,t))

func _film(t: float) -> void:
	# Hold the light through each turn so the silhouette and shadow can be compared.
	hair = t>=3.
	yaw = 0.
	tilt = 0.
	roll = 0.
	lids = Vector2.ZERO
	gaze = Vector2.ZERO
	focus = 0.
	smile = 0.
	light = 0
	camera.size = .33
	if t<3.:
		yaw = lerpf(-.6,PI*.5,smoothstep(0.,2.85,t))
		lids = Vector2.ONE*_blink(t,1.26)
	elif t<7.:
		yaw = lerpf(PI*.5,-1.31,smoothstep(3.,7.2,t))
		tilt = -.06*sin(t-3.)
		gaze.x = -.51*sin(t-3.)
		lids = Vector2.ONE*_blink(t,5.78)
	elif t<9.5:
		camera.size = .218
		focus = 1.-smoothstep(7.65,8.34,t)
		gaze = Vector2(-.52,.8).lerp(Vector2(.47,-.29),smoothstep(7.78,8.03,t))
		yaw = lerpf(-.17,.31,smoothstep(7.96,8.72,t))
		tilt = lerpf(.13,-.07,smoothstep(7.99,8.68,t))
		lids = Vector2.ONE*_blink(t,7.88)
		smile = .68*smoothstep(8.23,9.,t)
	else:
		light = 1
		camera.size = lerpf(.353,.317,smoothstep(9.5,12.,t))
		yaw = lerpf(.49,.21,smoothstep(9.64,11.5,t))
		roll = -.064
		tilt = -.09
		lids = Vector2.ONE*_blink(t,10.33)
		gaze.x = lerpf(.2,-.58,smoothstep(10.26,10.45,t))
		smile = .3+.68*smoothstep(10.49,11.4,t)

func _process(dt: float) -> void:
	if pending or model == null: return
	if not dump.is_empty():
		if reel:
			_film(float(frame)/FPS)
		else:
			_pose(frame%16)
			hair = frame>=16
	else:
		if not paused:
			clock += dt
			yaw = sin(clock*.67)*1.4
			lids = Vector2.ONE*maxf(_blink(fposmod(clock,3.2),1.8),float(Input.is_key_pressed(KEY_B)))
			gaze = Vector2(-.44*sin(clock*.67),.29*sin(1.5*clock))
		status.text = "%s   /   %s    C   %s     Drag   Turn      Right drag   Gaze      V   Angles      B   Blink      1-3   Expression      H   Hair      L   Light      Space   Play      R   Reset      Tab   Hide" % [
			LIGHTS[light][0], "Still" if paused else "Turn", "Cel" if cel else "Soft"]
	apply()
	if not dump.is_empty():
		pending = true
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img.save_png(dump.path_join("%03d.png"%frame)) != OK:
			get_tree().quit(1)
			return
		frame += 1
		if frame==(DURATION*FPS if reel else 32):
			print("PORTRAIT DONE ",frame)
			get_tree().quit()
		else:
			pending = false
