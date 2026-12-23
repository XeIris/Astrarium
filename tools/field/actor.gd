extends "res://tools/wardrobe/lab.gd"

const Motion := preload("res://tools/field/motion.gd")
var grasp := preload("res://tools/field/grasp.gd").new()

# Hair hangs on a loose spring, about one swing a second.
const SPRING := 62.
const DAMPING := 6.2
const FOLLOW := .34
var tips := Vector3.ZERO
var tips_speed := Vector3.ZERO
var crown := Vector3.ZERO
var crown_speed := Vector3.ZERO
var tips_time := -1.

func _panel() -> void:
	pass

func _ready() -> void:
	super()
	set_process(false)
	set_process_input(false)
	for child in get_children():
		if child is MeshInstance3D and child.material_override==backdrop:
			child.hide()
	floor_card.hide()
	camera.current = false
	var wrist := rig.pivot("Hand.L")
	grasp.bind(skeleton.get_node("Figure"),wrist)
	for id in ["Base/BaseSkin","Base/BaseNail","Flight/FlightGlove","Flight/FlightHide","Flight/FlightStone"]:
		grasp.bind(clothes.get_node(id),wrist)
	fitting = false
	dress(true)

func dress(suit: bool) -> void:
	flight = suit
	figure.visible = fitting or split
	clothes.get_node("Base").visible = not suit and (not fitting or split)
	clothes.get_node("Flight").visible = suit and (not fitting or split)
	for mat: ShaderMaterial in fit_materials:
		mat.set_shader_parameter("divider",divider if split else 0.)

# The tips lag behind the head's own acceleration, overshoot and settle.
# Air drag bends them back at speed. Units are those of the hair shader.
func _trail(m: Motion, at: Vector3) -> Vector3:
	var turned := model.global_basis.orthonormalized()
	var drag := Vector3.UP*3.*m.launch*m.air-Vector3.BACK*2.6*m.speed
	var dt := m.time-tips_time
	if tips_time<0. or dt<0. or dt>.1:
		tips = drag
		tips_speed = Vector3.ZERO
		crown_speed = Vector3.ZERO
	elif dt>0.:
		var speed := (at-crown)/dt
		var pull := (speed-crown_speed)/dt
		crown_speed = speed
		# A new gait or a landing can jump the speed between two frames.
		pull = (pull.limit_length(26.)*turned)*1000./.76*FOLLOW
		tips_speed += (SPRING*(drag-tips)-pull)*dt
		tips_speed *= exp(-DAMPING*dt)
		tips += tips_speed*dt
	crown = at
	tips_time = m.time
	return tips/(1.+tips.length()/46.)*Vector3(1.,.55,1.)

func sample(m: Motion) -> void:
	rig.apply(m)
	model.transform = Transform3D(Basis(Vector3.UP,m.yaw),m.pos+Vector3.UP*EYES)
	cloth.update(rig,Transform3D(model.basis,m.pos),m.time)
	_hang()
	var curl := .08+.63*m.drive*(1.-m.launch)+.14*m.crouch
	grasp.apply((Vector2.ONE-m.grip)*curl+m.hold,m.spread)
	var head: Transform3D = rig.pose.Head
	head.origin += head.basis*VIEW_ORIGIN-VIEW_ORIGIN
	for node in head_nodes: node.transform = head
	var blink := _blink(fposmod(m.time,3.87),1.18)
	set_key("BlinkL",blink)
	set_key("BlinkR",blink)
	var look := .54*rig.glance+.42*m.turn+.55*m.look_turn
	set_key("LookLeft",maxf(-look,0.))
	set_key("LookRight",maxf(look,0.))
	set_key("LookUp",m.climbing*.47)
	set_key("LookDown",maxf(0.,-m.pitch)*1.8)
	set_key("Focus",.46*m.drive+.35*m.climbing+.31*m.plant_load+.21*m.impact)
	var wave := _trail(m,model.transform*(head*Vector3.ZERO))
	for id in ["Hair","Fringe","Pin"]: _sway(id,wave)
	var key := (LIGHTS[0][1] as Vector3).normalized()
	var bounce := .31*model.basis.z+.14*Vector3.UP
	for mat: ShaderMaterial in materials.values():
		mat.set_shader_parameter("light_dir",(key+bounce).normalized())
