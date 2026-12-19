extends "res://tools/wardrobe/lab.gd"

const Rig := preload("res://tools/field/rig.gd")
const Motion := preload("res://tools/field/motion.gd")
var rig: Rig
var gloves: Array[ShaderMaterial] = []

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
	rig = Rig.new(skeleton)
	for id in ["BaseSkin","BaseNail","FlightGlove","FlightHide"]:
		gloves.append(materials[id])
	fitting = false
	dress(true)

func dress(suit: bool) -> void:
	flight = suit
	figure.hide()
	clothes.get_node("Base").visible = not suit
	clothes.get_node("Flight").visible = suit

func sample(m: Motion) -> void:
	rig.apply(m)
	model.transform = Transform3D(Basis(Vector3.UP,m.yaw),m.pos+Vector3.UP*EYES)
	var curl := Vector2.ONE*(.085+.65*m.drive*(1.-m.launch)+.16*m.crouch)
	curl += m.grip*(Vector2.ONE-.89*m.hand_open)*.74
	for mat in gloves:
		mat.set_shader_parameter("finger_curl",curl)
		mat.set_shader_parameter("left_hand",rig.pose["Hand.L"].basis)
		mat.set_shader_parameter("right_hand",rig.pose["Hand.R"].basis)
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
	var wave := Vector2(-4.*m.turn-5.*m.look_turn+1.8*rig.bob,-2.*m.speed-4.*m.acceleration+6.*m.impact-4.*m.follow+1.44*sin(2.*rig.cycle)*m.stride)
	for id in ["Hair","Fringe","Pin"]: materials[id].set_shader_parameter("sway",wave)
	var key := (LIGHTS[0][1] as Vector3).normalized()
	var bounce := .31*model.basis.z+.14*Vector3.UP
	for mat: ShaderMaterial in materials.values():
		mat.set_shader_parameter("light_dir",(key+bounce).normalized())
