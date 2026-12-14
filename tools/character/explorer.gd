extends Skeleton3D

const Pattern := preload("res://tools/character/uniform.gd")
const LOOKS := [
	["Terrace", "272639", "ef9737"],
	["Aurora", "98857d", "4fcfc2"],
	["Ember", "743944", "8ba9ff"],
]
const STRIDE := 0.87
const PERIOD := 1.04
const STANCE := 0.58
var materials := {}
var cut := 0
var flight := true
var hair := 0
var eyes := 0

func _joint(id: String, parent: String, at: Vector3) -> void:
	var i := add_bone(id)
	if parent != "":
		var j := find_bone(parent)
		set_bone_parent(i,j)
		at -= get_bone_global_rest(j).origin
	set_bone_rest(i,Transform3D(Basis.IDENTITY,at))

func build() -> void:
	_joint("hips","",Vector3(0,.900,0))
	_joint("chest","hips",Vector3(0,1.105,0))
	_joint("head","chest",Vector3(0,1.437,0))
	for s in [-1,1]:
		var k := str(s)
		_joint("thigh"+k,"hips",Vector3(.093*s,.90,0))
		_joint("shin"+k,"thigh"+k,Vector3(.093*s,.47,0))
		_joint("foot"+k,"shin"+k,Vector3(.093*s,.09,0))
		_joint("upper"+k,"chest",Vector3(.184*s,1.30,0))
		_joint("lower"+k,"upper"+k,Vector3(.217*s,1.05,-.010))
	reset_bone_poses()
	var pattern := Pattern.new()
	pattern.rig = self
	pattern.portrait()
	pattern.outfit(false)
	pattern.outfit(true)
	pattern.finish()
	materials = pattern.materials
	style(0,0,true)

func style(hair_id: int, eye_id: int, suit: bool) -> void:
	hair = hair_id
	eyes = eye_id
	flight = suit
	materials.body_hair.set_shader_parameter("hair",Color(LOOKS[hair][1]))
	materials.body_eye.set_shader_parameter("iris",Color(LOOKS[eyes][2]))
	for node in get_children():
		node.visible = not String(node.name).begins_with("base_" if suit else "flight_")

func haircut(index: int) -> void:
	cut = index
	materials.body_hair.set_shader_parameter("length_offset",[0.,-.054,.024][cut])

func _turn(id: String, x: float, y := 0., z := 0.) -> void:
	set_bone_pose_rotation(find_bone(id),Quaternion.from_euler(Vector3(x,y,z)))

func pose(t: float, phase: float, walk: float) -> void:
	var beat := sin(phase*TAU)
	var rise := walk*(.019*cos((phase-.29)*TAU*2.)-.030)
	var sway := -.023*walk*beat
	set_bone_pose_position(0,Vector3(sway,.90+rise,0))
	_turn("chest",.016*sin(t*2.4)+walk*.045,-.11*walk*cos(phase*TAU),-.01*beat*walk+.007*sin(1.5*t)*(1.-walk))
	_turn("head",-.01+.016*sin(t*2.),.07*sin(t*.71)+.09*walk*cos(phase*TAU),.016*cos(.8*t))
	materials.body_hair.set_shader_parameter("sway",.002*sin(3.*t)+.005*walk*cos(phase*TAU-.6))
	var blink := 1.-smoothstep(.016,.092,absf(fposmod(t+.45,3.4)-1.7))
	for key in ["body_eye","body_lash"]:
		materials[key].set_shader_parameter("blink",blink)
	for s in [-1,1]:
		var k := str(s)
		var u := fposmod(phase+(.5 if s==1 else 0.),1.)
		var swing := clampf((u-STANCE)/(1.-STANCE),0.,1.)
		# Constant ground speed under the planted boot. Swing returns it for
		# the next contact with the same velocity at both ends.
		var z := STRIDE*(STANCE*.5-u+smoothstep(0.,1.,swing))*walk
		var up := .088*pow(sin(swing*PI),2.)*walk
		var down := .81+rise-up
		var planar := Vector2(z,down).length()
		var d := minf(.81,Vector2(planar,sway).length())
		var knee := acos(clampf((d*d-.43*.43-.38*.38)/(2.*.43*.38),-1.,1.))
		var aim := -atan2(z,down)
		var roll := -atan2(sway,planar)
		var hip_bend := atan2(.38*sin(knee),.43+.38*cos(knee))
		var femur := Basis(Vector3.RIGHT,aim)*Basis(Vector3.BACK,roll)*Basis(Vector3.RIGHT,-hip_bend)
		set_bone_pose_rotation(find_bone("thigh"+k),femur.get_rotation_quaternion())
		_turn("shin"+k,knee)
		var toe := up*2.7*sin(swing*TAU)
		var foot := Basis(Vector3.RIGHT,-knee)*femur.transposed()*Basis(Vector3.RIGHT,toe)
		set_bone_pose_rotation(find_bone("foot"+k),foot.get_rotation_quaternion())
		var arm := cos((u-.045)*TAU)*walk
		_turn("upper"+k,.31*arm+.035,0.,s*(.048+.012*sin(t*2.4)))
		_turn("lower"+k,-.105-.19*walk+.115*arm)
