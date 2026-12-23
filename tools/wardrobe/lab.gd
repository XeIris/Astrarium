extends "res://tools/portrait/lab.gd"

const Guides := preload("res://tools/wardrobe/guides.gd")
const FIGURE := preload("res://tools/wardrobe/foundation.glb")
const FIBRE := preload("res://tools/wardrobe/foundation.gdshader")
const FOOTBED := .034
const BODY := "res://tools/wardrobe/wardrobe.glb"
const CLOTH := preload("res://tools/wardrobe/cloth.gdshader")
const FOLDS := {"Base":preload("res://tools/wardrobe/folds_base.png"),
	"Flight":preload("res://tools/wardrobe/folds_flight.png")}
const FLEXED := {"Base":preload("res://tools/wardrobe/flex_base.png"),
	"Flight":preload("res://tools/wardrobe/flex_flight.png")}
const Rig := preload("res://tools/field/rig.gd")
const Clips := preload("res://tools/wardrobe/clips.gd")
const Drape := preload("res://tools/field/drape.gd")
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
var skeleton: Skeleton3D
var rig: Rig
var clips: Clips
var motion: StringName = &""
var elapsed := 0.
var motion_clock := 0.
var scrub: HSlider
var cloth := Drape.new()
var cloths: Array[ShaderMaterial] = []
var scrubbing := false
var transport: PanelContainer
var playback: Button
var speed: Button
var readout: Label
var running := true
var slow := false
var heading := 0.
var travelled := Vector2.ZERO
const STRIDE := Clips.STRIDE
const VIEW_ORIGIN := Vector3.UP*(EYES-FOOTBED)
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
	figure = FIGURE.instantiate()
	model.add_child(figure)
	figure.position.y = FOOTBED-EYES
	skeleton = figure.get_node("Terrace/Skeleton3D")
	rig = Rig.new(skeleton)
	clips = Clips.new(rig)
	# Both GLBs use the same barefoot bind matrices. Reuse the body
	# skeleton so an outfit change never seeks or restarts a clip.
	clothes = Node3D.new()
	model.add_child(clothes)
	clothes.position.y = -EYES
	for id in ["Base","Flight"]:
		var group := Node3D.new()
		group.name = id
		clothes.add_child(group)
		group.position.y = FOOTBED
	var wardrobe := load(BODY).instantiate() as Node3D
	for node: MeshInstance3D in wardrobe.find_children("*","MeshInstance3D"):
		var fit := "Base" if str(node.name).begins_with("Base") else "Flight"
		var id := str(node.name).trim_prefix(fit)
		node.owner = null
		node.reparent(clothes.get_node(fit),false)
		node.owner = clothes
		node.skeleton = node.get_path_to(skeleton)
		var mat := ShaderMaterial.new()
		mat.shader = CLOTH
		var src: StandardMaterial3D = node.mesh.surface_get_material(0)
		var rgb := src.albedo_color
		mat.set_shader_parameter("base",Vector3(rgb.r,rgb.g,rgb.b))
		mat.set_shader_parameter("finish",FINISH.get(id,0))
		mat.set_shader_parameter("eye_height",EYES)
		mat.set_shader_parameter("folds",FOLDS[fit])
		mat.set_shader_parameter("flexed",FLEXED[fit])
		materials[str(node.name)] = mat
		cloths.append(mat)
		node.material_override = mat
		fit_materials.append(mat)
		var tint: Color = rgb.darkened(.62).lerp(Color("2a1a26"),.45)
		mat.next_pass = ink(tint,false,.0008 if id in ["Skin","Nail"] else .0011)
		mat.next_pass.set_shader_parameter("keep",1.)
		mat.next_pass.set_shader_parameter("cloth",true)
		fit_materials.append(mat.next_pass)
	wardrobe.free()
	var shell := skeleton.get_node("Figure") as MeshInstance3D
	for i in shell.mesh.get_surface_count():
		var id := shell.mesh.surface_get_material(i).resource_name
		var mat := ShaderMaterial.new()
		mat.shader = FIBRE
		mat.set_shader_parameter("eye_height",EYES-FOOTBED)
		mat.set_shader_parameter("fabric",["Skin","Jersey","Binding","Elastic"].find(id))
		shell.set_surface_override_material(i,mat)
		fit_materials.append(mat)
		mat.next_pass = ink(Color("7a3b38") if id=="Skin" else Color("1d1825"))
		mat.next_pass.set_shader_parameter("keep",-1.)
		fit_materials.append(mat.next_pass)
		materials["Figure"+id] = mat
	fitting = dump.is_empty() and not talk_requested
	var card := QuadMesh.new()
	card.size = Vector2(8.,2.)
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
	var labels := ["Body","Base uniform","Flight suit","Compare","Heights","Raise arms","Walk","Field course"]
	for i in labels.size():
		var button := Button.new()
		button.text = labels[i]
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(104.,30.)
		button.pressed.connect(_choose.bind(i))
		column.add_child(button)
		choices.append(button)
	var row := HBoxContainer.new()
	transport = studio_bar(row)
	transport.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	transport.grow_horizontal = Control.GROW_DIRECTION_BOTH
	transport.grow_vertical = Control.GROW_DIRECTION_BEGIN
	transport.offset_bottom = -57
	transport.offset_top = -57
	playback = Button.new()
	speed = Button.new()
	for button in [playback,speed]:
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(76.,29.)
		row.add_child(button)
	playback.pressed.connect(func(): running = not running)
	speed.pressed.connect(func(): slow = not slow)
	scrub = HSlider.new()
	scrub.custom_minimum_size = Vector2(203.,24.)
	scrub.focus_mode = Control.FOCUS_NONE
	scrub.scrollable = false
	scrub.max_value = 1.
	scrub.step = .001
	scrub.value_changed.connect(seek_motion)
	scrub.drag_started.connect(func(): scrubbing = true)
	scrub.drag_ended.connect(func(_changed): scrubbing = false)
	row.add_child(scrub)
	readout = Label.new()
	readout.custom_minimum_size.x = 65.
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(readout)

func seek_motion(fraction: float) -> void:
	if motion==&"": return
	running = false
	var duration: float = Clips.LENGTH[motion]
	var target := clampf(fraction,0.,1.)*duration
	_advance_motion(target-elapsed,0.)
	elapsed = target
	apply()

func _advance_motion(seconds: float, turn: float) -> void:
	var duration: float = Clips.LENGTH[motion]
	elapsed = fposmod(elapsed+seconds,duration)
	motion_clock += seconds
	if motion==&"Walk":
		var angle := 1.38*turn*seconds
		var mid := heading+.5*angle
		travelled += Vector2(sin(mid),cos(mid))*STRIDE*seconds/duration
		heading = wrapf(heading+angle,-PI,PI)
	if not Input.is_key_pressed(KEY_B):
		lids = Vector2.ONE*_blink(fposmod(motion_clock,3.41),.94)

func _choose(index: int) -> void:
	if index==7:
		get_tree().change_scene_to_file("res://tools/field_lab.tscn")
		return
	if index in [5,6]:
		var clip := &"Reach" if index==5 else &"Walk"
		play_motion(&"" if motion==clip else clip)
		return
	if index==4 and motion!=&"": play_motion(&"")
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
		(not fitting or split) and flight,split,guides,motion==&"Reach",motion==&"Walk",false]
	transport.visible = motion!=&""
	if transport.visible:
		playback.text = "Pause" if running else "Play"
		speed.text = "0.5×" if slow else "1×"
		scrub.set_value_no_signal(elapsed/Clips.LENGTH[motion])
		readout.text = "%.2f s"%elapsed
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
	if motion!=&"" and index==0:
		# Leave the entire stride above the playback strip.
		var viewport := get_viewport().get_visible_rect().size
		var reserve := minf(.32,120./viewport.y)
		var extent := 2.13 if motion==&"Reach" else 1.86
		camera.size = maxf(extent/(1.-reserve),1.69*viewport.y/viewport.x)
		pivot = extent*.5-(reserve*.5)*camera.size

func _skin_transform(bone: StringName) -> Transform3D:
	var i := skeleton.find_bone(bone)
	return skeleton.get_bone_global_pose(i)*skeleton.get_bone_global_rest(i).affine_inverse()

func play_motion(clip: StringName) -> void:
	stop_line()
	paused = true
	guides = false
	motion = clip
	elapsed = 0.
	motion_clock = 0.
	lids = Vector2.ZERO
	heading = 0.
	travelled = Vector2.ZERO
	running = true
	tilt = .155 if clip==&"Walk" else 0.
	frame_view(0)
	skeleton.reset_bone_poses()
	if motion==&"":
		for node in head_nodes: node.transform = Transform3D.IDENTITY
		cloth = Drape.new()
		rig.closed.fill(0.)
		rig.tight.fill(0.)
		_hang()
	apply()

func _pose_rig() -> void:
	clips.pose(motion,elapsed)
	cloth.update(rig,Transform3D.IDENTITY,elapsed,Clips.LENGTH[motion])
	_hang()
	var head := _skin_transform(&"Head")
	head.origin += head.basis*VIEW_ORIGIN-VIEW_ORIGIN
	for node in head_nodes: node.transform = head

func line_view() -> void:
	if motion!=&"": play_motion(&"")
	super()
	frame_view(5)
	pivot = EYES+.016
	camera.size = .373

func _hang() -> void:
	for mat in cloths:
		mat.set_shader_parameter("bend",rig.closed)
		for layer: ShaderMaterial in [mat,mat.next_pass]:
			layer.set_shader_parameter("drape",cloth.out)
			layer.set_shader_parameter("tight",rig.tight)

func apply() -> void:
	super()
	if motion!=&"":
		model.rotation = Vector3(tilt,yaw+heading,roll)
		_pose_rig()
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
	var walking := motion==&"Walk"
	shadow.set_shader_parameter("walking",walking)
	if walking:
		shadow.set_shader_parameter("path",travelled.posmod(.56))
		shadow.set_shader_parameter("view",Vector3(cos(yaw),sin(yaw),sin(tilt)))
		for side in [".L",".R"]:
			var sole := _skin_transform("Foot"+side)*Vector3(rig.pivot("Foot"+side).x,0.,.013)
			var at := model.basis*Vector3(sole.x,0.,sole.z)
			shadow.set_shader_parameter("left" if side==".L" else "right",Vector3(at.x,at.y,sole.y))
	floor_card.position = model.basis*Vector3(0.,floor_y-pivot,0. if walking else .045)
	floor_card.position.z = -.65
	floor_card.visible = tilt>-.1
	var stride := model.basis.x*rig.pivot("Foot.L").x
	var toe := model.basis.z
	shadow.set_shader_parameter("stride",Vector2(stride.x,stride.y))
	shadow.set_shader_parameter("forward_dir",Vector2(toe.x,toe.y))

func _input(e: InputEvent) -> void:
	if not dump.is_empty() or not clothes: return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			camera.size = clampf(camera.size*(.92 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.08),.19,2.6)
			return
	if e is InputEventMouseMotion and (scrubbing or (transport and transport.visible and transport.get_global_rect().has_point(e.position))):
		return
	if e is InputEventMouseMotion and split and e.shift_pressed and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		divider = clampf(e.position.x/get_viewport().size.x,.04,.96)
		return
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		pivot = clampf(pivot+camera.size*e.relative.y/get_viewport().size.y,0.,1.68)
		return
	if e is InputEventKey and e.pressed and not e.echo:
		if motion!=&"":
			match e.keycode:
				KEY_SPACE:
					running = not running
					return
				KEY_COMMA,KEY_PERIOD:
					seek_motion(clampf((elapsed+(-1. if e.keycode==KEY_COMMA else 1.)/FPS)/Clips.LENGTH[motion],0.,1.))
					return
				KEY_R: play_motion(&"")
		match e.keycode:
			KEY_Y: _choose(5)
			KEY_W: _choose(6)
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
		if motion!=&"" and running:
			var turn := float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A))
			_advance_motion(dt*(.5 if slow else 1.),turn)
		if not paused:
			yaw = wrapf(yaw+dt*.48,-PI,PI)
			clock += dt
			lids = Vector2.ONE*maxf(_blink(fposmod(clock,3.2),1.8),float(Input.is_key_pressed(KEY_B)))
		var tool := "Shift + drag   Divider" if split else "M   Heights"
		status.text = "U   Body    F   Outfit    X   Compare    %s    Z   Frame    Drag   Turn    Wheel   Zoom    T   %s    L   %s    Space   Spin    R   Reset    Tab   Hide" % [
			tool,"Stop" if speaking else "Talk",LIGHTS[light][0]]
		if motion!=&"":
			var steer := "A / D   Turn     " if motion==&"Walk" else ""
			status.text = "F   Outfit    U   Body    X   Compare    %sSpace   Pause    , / .   Step    Z   Frame    R   Rest    Tab   Hide"%steer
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
