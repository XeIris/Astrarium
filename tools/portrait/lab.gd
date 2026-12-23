extends Node3D

const Dialogue := preload("res://tools/portrait/dialogue.gd")
const ORAL := {"Cavity":17,"Teeth":18,"Tongue":19,"LipReturn":20}
const MODEL := "res://tools/portrait/terrace.glb"
const SURFACE := preload("res://tools/portrait/portrait.gdshader")
const FACE_SHADER := preload("res://tools/portrait/face.gdshader")
const INK := preload("res://tools/portrait/ink.gdshader")
# Parts of the head that carry a line, with its colour.
const LINED := {"Hair":Color("1c1522"),"Fringe":Color("1c1522"),"Face":Color("7a3b38"),"Ears":Color("7a3b38")}
const STROKES := preload("res://tools/portrait/strokes.glb")
const FRINGE_DEPTH := preload("res://tools/portrait/fringe_depth.png")
const FACE_PARTS := {"Face":1,"Sclera":2,"Iris":3,"Brow":8,"Liner":11,"Umber":12,
	"Crease":13,"Mouth":14,"Waterline":16}
const KINDS := {"Face":1,"Sclera":2,"Iris":3,"Neck":4,"Rib":5,"Piping":6,"Stud":6,
	"Ears":7,"Brow":8,"Hair":9,"Fringe":9,"Pin":6,"Lining":10,"Canvas":10,"Edge":10}
# Offset on the curved iris surface in portrait drawing units (0.76 mm).
const IRIS_LIFT := 1.75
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
var portrait_nodes: Array[MeshInstance3D] = []
var original_face := {}
var new_face := {}
var refined := true
var watch_camera := false
var corners := Vector2.ZERO
var part_lips := 0.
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
var voice := AudioStreamPlayer.new()
var line := Dialogue.new()
var speaking := false
var speaking_time := 0.
var output_latency := 0.
var talk_requested := false
var head_nodes: Array[MeshInstance3D] = []
var reel := false
var review := -1
const REVIEW_ANGLES := [Vector2(45,0), Vector2(45,-22), Vector2(0,-22),
	Vector2(-45,-22), Vector2(-45,0), Vector2.ZERO]
const FPS := 30
const DURATION := 12

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "cel": cel = true
		if arg == "original": refined = false
		if arg == "reel": reel = true
		if arg == "talk": talk_requested = true
		if arg.begins_with("dump="): dump = arg.trim_prefix("dump=")
	if not ResourceLoader.exists(MODEL):
		push_error("Build the portrait with tools/portrait/source/terrace.py first.")
		get_tree().quit(1)
		return
	model = load(MODEL).instantiate()
	add_child(model)
	var details := STROKES.instantiate()
	for node: MeshInstance3D in model.find_children("*","MeshInstance3D"):
		portrait_nodes.append(node)
		var mat := ShaderMaterial.new()
		mat.shader = SURFACE
		var src: StandardMaterial3D = node.mesh.surface_get_material(0)
		var rgb := src.albedo_color
		mat.set_shader_parameter("base",Vector3(rgb.r,rgb.g,rgb.b))
		var id := str(node.name)
		mat.set_shader_parameter("part",KINDS.get(id,0))
		materials[id] = mat
		node.material_override = mat
		var lock := id in ["Hair","Fringe"]
		if LINED.has(id): mat.next_pass = ink(LINED[id],lock,.0005 if lock else .0009)
		if id=="Face": mat.next_pass.set_shader_parameter("face",true)
		if id in FACE_PARTS:
			original_face[id] = [node.mesh,mat]
			var replacement := details.get_node_or_null(id) as MeshInstance3D
			var paint := ShaderMaterial.new()
			paint.shader = FACE_SHADER
			paint.set_shader_parameter("part",FACE_PARTS[id])
			paint.set_shader_parameter("hair_depth",FRINGE_DEPTH)
			paint.next_pass = mat.next_pass
			new_face[id] = [replacement.mesh if replacement else node.mesh,paint]
	# These parts share the portrait origin, behind the lip aperture.
	for id in ORAL:
		var node: MeshInstance3D = details.get_node(id)
		node.hide()
		node.owner = null
		node.reparent(model,false)
		var mat := ShaderMaterial.new()
		mat.shader = FACE_SHADER
		mat.set_shader_parameter("part",ORAL[id])
		node.material_override = mat
		materials[id] = mat
		portrait_nodes.append(node)
	for node in portrait_nodes:
		if str(node.name) not in ["Neck","Rib","Piping","Lining","Canvas","Edge"]:
			head_nodes.append(node)
	details.free()
	voice.stream = Dialogue.VOICE
	add_child(voice)
	voice.finished.connect(stop_line)
	if talk_requested and dump.is_empty(): start_line.call_deferred()
	select_face(refined)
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

func ink(tint: Color, hair_part := false, width := .0011) -> ShaderMaterial:
	var line_mat := ShaderMaterial.new()
	line_mat.shader = INK
	line_mat.set_shader_parameter("ink",Vector3(tint.r,tint.g,tint.b))
	line_mat.set_shader_parameter("width",width)
	line_mat.set_shader_parameter("hair",hair_part)
	return line_mat

func line_view() -> void:
	camera.size = .338
	yaw = 0.
	tilt = 0.
	roll = 0.

func start_line() -> void:
	line_view()
	sample_line(0.)
	output_latency = AudioServer.get_output_latency()
	voice.play()

func sample_line(seconds: float) -> void:
	if not speaking:
		if not refined: select_face(true)
		paused = true
		watch_camera = false
		speaking = true
		set_expression(1)
	speaking_time = seconds
	line.sample(seconds)
	gaze = line.aim
	lids = Vector2.ONE*line.blink
	smile = line.smile
	corners = line.corners

func stop_line() -> void:
	if not speaking: return
	speaking = false
	voice.stop()
	set_expression(1)
	lids = Vector2.ZERO
	gaze = Vector2.ZERO
	for node in head_nodes:
		node.transform = Transform3D.IDENTITY
	apply()

func _advance_line() -> void:
	# Subtract output latency, then guard against a stale mixer position
	# moving the face backwards at an audio buffer boundary.
	var seconds := voice.get_playback_position()+AudioServer.get_time_since_last_mix()
	sample_line(maxf(speaking_time,seconds-output_latency))

func _capture_line() -> void:
	if frame==0: line_view()
	sample_line(float(frame)/Dialogue.FPS)
	apply()
	# Let the new camera and head transforms reach the renderer, then
	# draw explicitly even if the studio window is occluded.
	pending = true
	await get_tree().process_frame
	RenderingServer.force_draw(false)
	var img := get_viewport().get_texture().get_image()
	if img.save_png(dump.path_join("%03d.png"%frame))!=OK:
		get_tree().quit(1)
		return
	frame += 1
	if frame>=ceili(voice.stream.get_length()*Dialogue.FPS):
		print("DIALOGUE DONE ",frame)
		get_tree().quit()
	else:
		pending = false

func face_label() -> String:
	return "Terrace XI" if refined else "Terrace X"

func select_face(enabled: bool) -> void:
	refined = enabled
	var parts := new_face if refined else original_face
	# Shape indices belong to the mesh, not its node. Resolve by name
	# on swap so an expression survives a change of line topology.
	controls.clear()
	for node in portrait_nodes:
		var id := str(node.name)
		if parts.has(id):
			node.mesh = parts[id][0]
			node.material_override = parts[id][1]
			materials[id] = node.material_override
		for i in node.get_blend_shape_count():
			var key := str(node.mesh.get_blend_shape_name(i))
			if not controls.has(key): controls[key] = []
			controls[key].append([node,i])

func set_expression(index: int) -> void:
	smile = 1. if index==2 else 0.
	focus = 1. if index==3 else 0.
	corners = Vector2(1.,.12) if index==4 else Vector2.ZERO
	part_lips = 1. if index==5 else 0.

func set_key(key: String, amount: float) -> void:
	for entry: Array in controls[key]:
		var weight := amount
		# Both lids follow a vertical glance. Let the blink take over
		# at closure while the iris holds its aim under the lid.
		var lid: bool = entry[0].name in [&"Face",&"Waterline",&"Liner",&"Crease",&"Umber"]
		if lid and (key in ["LookUp","LookDown"] or (refined and key=="Smile")):
			weight *= 1.-minf(lids.x,lids.y)
		entry[0].set_blend_shape_value(entry[1],weight)

func _camera_aim() -> Vector2:
	# Parallel rays in the two orthographic studios. Clamp the travel
	# before the far iris meets the corner of the socket.
	var ray := model.basis.transposed()*camera.basis.z
	return Vector2(ray.x*1.38,-ray.y*2.).limit_length(.92)

func apply() -> void:
	model.rotation = Vector3(tilt,yaw,roll)
	if speaking:
		# Pivot near the base of the skull. The collar and jacket stay put.
		var hinge := Vector3(0.,-.044,-.013)
		var turn := Basis.from_euler(line.head)
		for node in head_nodes:
			node.transform = Transform3D(turn,hinge-turn*hinge)
	var talking := speaking and speaking_time>.10 and speaking_time<9.99
	model.get_node("Mouth").visible = not talking
	for id in ORAL: model.get_node(id).visible = talking
	set_key("Curl",line.lips.w if speaking else 0.)
	var sunset := 1. if light == 1 else 0.
	backdrop.set_shader_parameter("evening",sunset)
	set_key("BlinkL",lids.x)
	set_key("BlinkR",lids.y)
	var aim := _camera_aim() if watch_camera else gaze
	set_key("LookLeft",maxf(-aim.x,0.))
	set_key("LookRight",maxf(aim.x,0.))
	set_key("LookUp",maxf(-aim.y,0.))
	set_key("LookDown",maxf(aim.y,0.))
	set_key("Smile",smile)
	set_key("Focus",focus)
	if refined:
		set_key("CornerL",corners.x)
		set_key("CornerR",corners.y)
		set_key("Part",part_lips)
	for id in materials:
		var mat: ShaderMaterial = materials[id]
		mat.set_shader_parameter("light_dir",LIGHTS[light][1].normalized())
		mat.set_shader_parameter("light_color",LIGHTS[light][2])
		mat.set_shader_parameter("fill_color",LIGHTS[light][3])
		mat.set_shader_parameter("sunset",sunset)
		mat.set_shader_parameter("cel",cel)
		if mat.shader != FACE_SHADER:
			mat.set_shader_parameter("refined",refined)
		else:
			mat.set_shader_parameter("speaking",talking)
			if talking:
				mat.set_shader_parameter("diction",line.lips)
				mat.set_shader_parameter("jaw",line.jaw)
				mat.set_shader_parameter("cheek_lift",line.cheeks)
				mat.set_shader_parameter("brow_lift",line.brows)
		if id in FACE_PARTS or id in ORAL:
			mat.set_shader_parameter("blink",lids)
			mat.set_shader_parameter("fringe",hair)
			mat.set_shader_parameter("look_y",aim.y)
			mat.set_shader_parameter("look_x",aim.x)
			mat.set_shader_parameter("smile",smile)
			if refined:
				mat.set_shader_parameter("corners",corners)
				mat.set_shader_parameter("part_lips",part_lips)
				# Ease off the lift when following a downward glance.
				mat.set_shader_parameter("iris_lift",IRIS_LIFT*(1.-.56*maxf(0.,aim.y)))
		if id in ["Hair","Fringe","Pin"]:
			_sway(id,Vector3(line.sway.x,0.,line.sway.y) if speaking else Vector3.ZERO)
			model.get_node(id).visible = hair

# Offset of the hair tips across, up and forward, in portrait units.
func _sway(id: String, amount: Vector3) -> void:
	materials[id].set_shader_parameter("sway",amount)
	if materials[id].next_pass: materials[id].next_pass.set_shader_parameter("sway",amount)

func _pose(idx: int) -> void:
	yaw = deg_to_rad([0,30,60,90,-30,-60,-90,0,0,0,0,0,0,0,0,0][idx])
	tilt = deg_to_rad(-14.) if idx==7 else 0.
	lids = Vector2.ONE*(.5 if idx==8 else (1. if idx==9 else 0.))
	gaze = Vector2(-.83,.65) if idx==10 else Vector2.ZERO
	set_expression(2 if idx==11 else (3 if idx==12 else 1))
	watch_camera = false
	light = maxi(0,idx-12)

# The labs share Astrarium's theme without loading the entire game HUD.
func studio_bar(content: Control) -> PanelContainer:
	var bar := PanelContainer.new()
	bar.theme = HudTheme.theme().duplicate()
	bar.theme.set_stylebox("panel","PanelContainer",HudTheme.stylebox({"bg":HudTheme.PANEL,"bw":0,"pad":[9,14,9,14]}))
	bar.add_child(content)
	ui.add_child(bar)
	return bar

func _panel() -> void:
	ui = CanvasLayer.new()
	status = Label.new()
	add_child(ui)
	var bar := studio_bar(status)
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
			stop_line()
			paused = true
			if watch_camera:
				gaze = _camera_aim()
				watch_camera = false
			gaze = (gaze+e.relative*.012).clamp(Vector2(-1,-1),Vector2.ONE)
	if e is InputEventKey and not e.echo:
		if e.pressed and e.keycode==KEY_T:
			if speaking:
				stop_line()
			else:
				start_line()
			return
		if speaking and e.pressed and e.keycode in [KEY_P,KEY_R,KEY_G,KEY_SPACE,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5]:
			stop_line()
		if e.keycode==KEY_B:
			if speaking: return
			lids = Vector2.ONE if e.pressed else Vector2.ZERO
			return
		if not e.pressed: return
		match e.keycode:
			KEY_ESCAPE: get_tree().quit()
			KEY_SPACE: paused = not paused
			KEY_P:
				paused = true
				select_face(not refined)
			KEY_G: watch_camera = not watch_camera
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
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:
				paused = true
				if e.keycode>=KEY_4 and not refined: select_face(true)
				set_expression(e.keycode-KEY_0)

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
	if talk_requested and not dump.is_empty():
		_capture_line()
		return
	if speaking: _advance_line()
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
		status.text = "P  %s    T  %s    %s  /  %s    C  %s    Drag  Turn    Right drag  Gaze    G  %s    V  Angles    B  Blink    1–5  Expression    H  Hair    L  Light    Space  Play    R  Reset    Tab  Hide" % [
			face_label(), "Stop" if speaking else "Talk", LIGHTS[light][0], "Still" if paused else "Turn", "Cel" if cel else "Soft", "Camera" if watch_camera else "Free gaze"]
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
