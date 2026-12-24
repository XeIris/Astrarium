extends Node3D

const Actor := preload("res://tools/field/actor.gd")
const Course := preload("res://tools/field/course.gd")
const Ground := preload("res://tools/field/ground.gd")
const Motion := preload("res://sim/character/motion.gd")
const Route := preload("res://tools/field/route.gd")
const STEP := 1./120.

var actor := Actor.new()
var camera := Camera3D.new()
var ground := Ground.new()
var motion := Motion.new(0.,ground)
var route := Route.new()
var guided := true
var frozen := false
var slow := false
var low := false
var brisk := false
var jump := false
var climb := false
var remainder := 0.
var bearing := 0.
var elevation := .19
var distance := 4.1
var orbit := false
var frame_y := 0.
var summary := Label.new()
var tour := Button.new()
var speed := Button.new()
var hold := Button.new()
var suit := Button.new()
var body := Button.new()
var compare := Button.new()
var focus := 0

func _ready() -> void:
	add_child(actor)
	add_child(Course.new())
	add_child(camera)
	camera.current = true
	camera.fov = 36.
	camera.near = .04
	camera.far = 420.
	_controls()
	display()

func _controls() -> void:
	actor.ui = CanvasLayer.new()
	actor.add_child(actor.ui)
	actor.status = Label.new()
	actor.status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	actor.status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var hints := actor.studio_bar(actor.status)
	hints.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hints.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var bar := HBoxContainer.new()
	var panel := actor.studio_bar(bar)
	panel.position = Vector2(14.,14.)
	summary.custom_minimum_size.x = 165.
	bar.add_child(summary)
	_button(bar,tour,_toggle_tour)
	for item in [["Sprint drill",Route.Mode.SPRINT],["Ladder",Route.Mode.LADDER]]:
		var button := Button.new()
		button.text = item[0]
		_button(bar,button,drill.bind(item[1]))
	_button(bar,hold,func(): frozen = not frozen)
	_button(bar,speed,func(): slow = not slow)
	_button(bar,suit,actor_change)
	body.text = "Body"
	compare.text = "Compare"
	_button(bar,body,_body)
	_button(bar,compare,_compare)
	var studio := Button.new()
	studio.text = "Wardrobe"
	_button(bar,studio,leave)

func _button(bar: HBoxContainer, button: Button, action: Callable) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(72.,30.)
	button.pressed.connect(action)
	bar.add_child(button)

func leave() -> void:
	get_tree().change_scene_to_file("res://tools/wardrobe_lab.tscn")

func actor_change() -> void:
	actor.fitting = false
	actor.dress(not actor.flight)

func _body() -> void:
	actor.split = false
	actor.fitting = not actor.fitting
	actor.dress(actor.flight)

func _compare() -> void:
	actor.fitting = false
	actor.split = not actor.split
	actor.dress(actor.flight)

func _focus() -> void:
	focus = (focus+1)%4
	orbit = focus!=0
	distance = [4.1,1.53,.455,.455][focus]
	elevation = .13
	bearing = motion.yaw+[0.,-.56,2.06,-2.06][focus]

func restart(index: int, watch: bool, vertical := false) -> void:
	guided = watch
	frozen = false
	orbit = false
	focus = 0
	low = false
	jump = false
	climb = false
	brisk = false
	remainder = 0.
	bearing = 0.
	elevation = .19
	distance = 4.1
	motion = Motion.new(Ground.STARTS[index],ground)
	if vertical: motion.stand(Vector3(Ground.LADDER_X,0.,motion.pos.z),0.)
	frame_y = motion.pos.y
	route = Route.new()
	display()

func drill(mode: Route.Mode) -> void:
	restart(4 if mode==Route.Mode.LADDER else 0,true,mode==Route.Mode.LADDER)
	route.mode = mode
	display()

func _toggle_tour() -> void:
	if guided and not route.done:
		manual()
	else:
		restart(0,true)

func manual() -> void:
	if not guided: return
	guided = false
	if not orbit:
		bearing = 0.
		elevation = .19
		distance = 4.1

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		if actor.split and event.shift_pressed:
			actor.divider = clampf(event.position.x/get_viewport().get_visible_rect().size.x,.02,.98)
			actor.dress(actor.flight)
			return
		orbit = true
		bearing -= event.relative.x*.006
		elevation = clampf(elevation+event.relative.y*.005,-.12,1.25)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			orbit = true
			distance = clampf(distance*(.91 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.1),.28,7.)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_TAB: actor.ui.visible = not actor.ui.visible
			KEY_ESCAPE: leave()
			KEY_R: restart(0,true)
			KEY_P: frozen = not frozen
			KEY_Z: slow = not slow
			KEY_F: actor_change()
			KEY_U: _body()
			KEY_X: _compare()
			KEY_V: _focus()
			KEY_PERIOD:
				frozen = true
				for i in 4: tick()
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6: restart(event.keycode-KEY_1,false)
			KEY_7: drill(Route.Mode.SPRINT)
			KEY_8: drill(Route.Mode.LADDER)
			KEY_9: restart(4,false,true)
			KEY_0: restart(5,false,true)
			KEY_W,KEY_A,KEY_S,KEY_D: manual()
			KEY_SPACE:
				manual()
				jump = true
			KEY_E:
				manual()
				climb = true
			KEY_C:
				manual()
				low = not low
			KEY_Q:
				manual()
				brisk = not brisk

func tick() -> void:
	if guided and not route.done:
		route.advance(motion,STEP)
	elif guided:
		motion.advance(STEP,Vector3.ZERO,0.,false,false,false)
	else:
		var x := float(Input.is_key_pressed(KEY_A))-float(Input.is_key_pressed(KEY_D))
		var z := float(Input.is_key_pressed(KEY_W))-float(Input.is_key_pressed(KEY_S))
		var dir := Basis(Vector3.UP,bearing)*Vector3(x,0.,z).normalized()
		var pace := Motion.BRISK if brisk else Motion.WALK
		if Input.is_key_pressed(KEY_SHIFT): pace = Motion.SPRINT if brisk else Motion.RUN
		motion.advance(STEP,dir,pace,low,jump,climb)
		jump = false
		climb = false
	frame_y = lerpf(frame_y,motion.pos.y,1.-exp(-STEP*(4. if motion.jump>=0. else 11.)))

func _director() -> void:
	var t := motion.time
	var z := motion.pos.z
	elevation = .145
	distance = 3.88
	if route.mode==Route.Mode.SPRINT:
		bearing = -1.57-.51*smoothstep(2.35,4.75,t)+.72*smoothstep(5.37,6.38,t)
		elevation = .093
		distance = 3.92+.6*smoothstep(6.3,6.84,t)-.6*smoothstep(7.7,8.3,t)
	elif route.mode==Route.Mode.LADDER:
		bearing = 1.38-.63*smoothstep(2.,7.1,t)
		elevation = .12+.14*smoothstep(5.,7.,t)
		distance = 4.09
	elif t<2.65:
		bearing = 3.49-.21*t
		elevation = .095
		distance = lerpf(2.3,3.88,smoothstep(.2,2.65,t))
	elif z<5.5:
		bearing = 2.93-.32*z
	elif z<12.5:
		bearing = 1.17+.073*(z-5.5)
		distance = 4.64
		elevation = .08
	elif z<17.6:
		bearing = 1.27-.13*(z-12.5)
		elevation = .27
	elif z<22.:
		bearing = 2.14+.16*(z-17.6)
		elevation = .185
	elif z<29.:
		bearing = -1.99+.23*(z-22.)
		elevation = .27
	elif z<31.:
		bearing = -.4-.65*(z-29.)
		distance = 3.83
	elif z<Ground.TOP-.01:
		bearing = -1.65+.2*(z-31.)
		elevation = .13
	elif motion.on_ladder():
		bearing = -.96
	else:
		bearing = -.96+.29*(z-Ground.TOP)
		elevation = .12

func display() -> void:
	actor.sample(motion)
	if guided and not orbit: _director()
	var target := Vector3(motion.pos.x,frame_y+.9,motion.pos.z)
	if guided and not orbit and route.mode==Route.Mode.TOUR and motion.time<2.65:
		target.y = lerpf(1.22,.88,smoothstep(.2,2.65,motion.time))
	if focus==1:
		target = motion.pos+Vector3.UP*1.235
	elif focus>=2:
		var rig := actor.rig
		var joint: String = "Hand"+rig.SUFFIX[focus-2]
		var wrist: Transform3D = rig.local.affine_inverse()*rig.pose[joint]
		target = wrist*(rig.pivot(joint)-Vector3.UP*.087)
	var back := -Basis(Vector3.UP,bearing).z
	var eye := target+distance*(cos(elevation)*back+sin(elevation)*Vector3.UP)
	if focus>=2 and motion.on_ladder() and target.y<Ground.HIGH+.12:
		eye.z = minf(eye.z,Ground.TOP-.29)
	# Keep the chase view above the deck lip on a manual approach.
	if motion.pos.z<Ground.TOP-.2 and eye.z>Ground.TOP-.2 and target.y<Ground.HIGH+.2:
		var gap := Ground.TOP-.2-motion.pos.z
		eye.y = maxf(eye.y,target.y+(Ground.HIGH+.18-target.y)*(eye.z-motion.pos.z)/maxf(gap,.5))
	eye.y = maxf(eye.y,Ground.surface(eye.x,eye.z)+.16)
	camera.position = eye
	camera.look_at(target)
	var rate := "%.2f m/s"%motion.speed
	if motion.on_ladder(): rate = "%d / %d"%[mini(Ground.STEPS,floori(motion.level)),Ground.STEPS]
	summary.text = "%s    ·    %s"%[motion.label(),rate]
	tour.text = "Take over" if guided and not route.done else "Play tour"
	hold.text = "Resume" if frozen else "Pause"
	speed.text = "0.4×" if slow else "1×"
	suit.text = "Base uniform" if actor.flight else "Flight suit"
	for button: Button in [tour,hold,speed,suit]:
		button.theme_type_variation = &"ToggleOn" if (button==hold and frozen) or (button==speed and slow) else &""
	body.theme_type_variation = &"ToggleOn" if actor.fitting else &""
	compare.theme_type_variation = &"ToggleOn" if actor.split else &""
	if actor.split or actor.fitting or focus:
		actor.status.text = "U   Body     F   Outfit     X   Compare     Shift + drag   Divider     V   Focus     P   Pause     .   Step     Z   Slow     Tab   Hide"
	elif guided:
		actor.status.text = "WASD   Take over     1–6   Stations     7   Sprint     8   Ladder     V   Focus     Drag   Orbit     P   Pause     .   Step     R   Tour     Tab   Hide"
	elif motion.near_ladder() or motion.on_ladder():
		actor.status.text = "E   Climb up or down       5 / 6   Incline       9 / 0   Vertical       Drag   Orbit       Z   Slow       P   Pause       R   Tour"
	else:
		var pace := "Walk" if brisk else "Brisk"
		var run := "Sprint" if brisk else "Run"
		actor.status.text = "WASD   Move     Q   %s     Shift   %s     C   Crouch     Space   Jump     E   Climb     1–6   Stations     R   Tour     Tab   Hide"%[pace,run]

func _process(dt: float) -> void:
	if not frozen:
		remainder += minf(dt,.12)*(.4 if slow else 1.)
		while remainder>=STEP:
			tick()
			remainder -= STEP
	display()
