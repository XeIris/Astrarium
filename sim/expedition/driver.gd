extends "res://sim/character/sitting.gd"

# At the wheel of a car or a minibus: her hands on its rim, her right foot on one pedal or the other. The seats are
# the models' (model_sources/campus/motor_props.py), in the car's metres with the nose toward -z.

## hips: the middle of them; deck: the floor under her heels; wheel: the middle of the steering wheel, how large it is
## and how far its face is turned up; go and stop: the two pedals.
const SEATS := {
	"motor": {"hips": Vector3(-.37,.60,.16), "deck": .30, "recline": .32, "wheel": Vector3(-.37,.90,-.30), "rim": .175, "tilt": .42, "go": Vector3(-.27,.42,-.66), "stop": Vector3(-.40,.42,-.66)},
	"coach": {"hips": Vector3(-.58,.98,-2.42), "deck": .52, "recline": .16, "wheel": Vector3(-.58,1.24,-2.86), "rim": .21, "tilt": .61, "go": Vector3(-.46,.62,-3.16), "stop": Vector3(-.62,.62,-3.16)},
}
## How far round her hands go with the wheel before it slips through them, rad.
const REACH := 1.15

var place: Dictionary
## The figure's frame in the car's metres: she faces -z.
var within: Transform3D
var turned := 0.
var _press := 0.

func _init(kind: String) -> void:
	place = SEATS[kind]
	var hip: Vector3 = place.hips
	# The base takes a craft's seat: +y forward, +z up, +x her right.
	super({"at": [0.,0.,hip.y-HIPS.y], "recline": place.recline, "deck": place.deck, "stick": [.1,.3,.6], "stickTilt": 0.,
		"pedal": [.11,hip.z-(place.go as Vector3).z-.06], "pedalPitch": .55, "armrest": [.1,.3,.6]})
	within = Transform3D(Basis(Vector3.UP,PI),Vector3(hip.x,place.deck,hip.z))
	hold = Vector2(1.,1.)
	hands()

## Follow the car: `car` puts its metres in the scene's, `helm` is how far the wheel is turned to the left.
func ride(car: Transform3D, helm: float, braking: float, dt: float) -> void:
	frame = car*within
	turned = clampf(helm,-REACH,REACH)
	_press = move_toward(_press,braking,dt*5.)
	var into := within.affine_inverse()
	var tread: Vector3 = into*(place.go as Vector3).lerp(place.stop,smoothstep(0.,1.,_press))
	for i in 2:
		if feet[i].side>0.: continue
		var heel := Vector3(tread.x,0.,tread.z-.07)
		feet[i].sole = Transform3D(Basis(Vector3.UP,-.10+.16*_press)*Basis(Vector3.RIGHT,-.62),heel).translated_local(Vector3.BACK*(.016-Step.HEEL))
		feet[i].anchor = feet[i].sole
		feet[i].target = feet[i].sole
	hands()

# At a quarter to three, and round with the rim from there.
func hands() -> void:
	if place.is_empty(): return
	var into := within.affine_inverse()
	var hub: Vector3 = into*(place.wheel as Vector3)
	# The wheel's own axes in her frame: its face looks back and up at her.
	var face := Basis(Vector3.RIGHT,-place.tilt)*Basis(Vector3.UP,PI)
	for i in 2:
		var side := 1. if i==0 else -1.
		var spin := Basis(Vector3.BACK,turned)
		var rim: Vector3 = hub+face*(spin*Vector3(-side*place.rim,0.,0.))
		var rod := face*spin*Basis(Vector3.UP,PI)
		palm_basis[i] = rod*Grasp.grip_frame(side,true)
		palm[i] = rim-rod*Grasp.offset(side,true)
	contact = [palm[0],palm[1]]
