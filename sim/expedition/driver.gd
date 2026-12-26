extends "res://sim/character/sitting.gd"

# At the wheel of a car or a minibus: her hands on its rim, her right foot on one pedal or the other. The seats are
# the models' (model_sources/campus/motor_props.py), in the car's metres with the nose toward -z.

## The street's cars are the runabout round their driver.
## hips: the middle of them; deck: the floor under her heels; wheel: the middle of the steering wheel, how far out its rim's own middle is
## and how far its face is turned up; go and stop: the two pedals.
const SEATS := {
	"motor": {"hips": Vector3(-.37,.60,.16), "deck": .30, "recline": .32, "wheel": Vector3(-.37,.947,-.195), "rim": .161, "tilt": .42, "go": Vector3(-.27,.42,-.66), "stop": Vector3(-.40,.42,-.66)},
	"coach": {"hips": Vector3(-.58,.98,-2.42), "deck": .52, "recline": .16, "wheel": Vector3(-.58,1.280,-2.803), "rim": .195, "tilt": .61, "go": Vector3(-.46,.62,-3.16), "stop": Vector3(-.62,.62,-3.16)},
}
## How far round her hands go with the wheel before it slips through them, rad.
const REACH := .9
## Her arm from shoulder to elbow and on to the wrist, how far her shoulders are up her back and to either side, and
## how much less than the seat's back they lean, as her rig has them, m and rad.
const ARM := Vector2(.226,.231)
const SHOULDER := Vector2(.134,.394)
const UPRIGHT := .03
## How far a hand turns about the rim before the thumb would leave it, rad.
const SWIVEL := .8

static func seat_of(kind: String) -> Dictionary:
	return SEATS.get(kind,SEATS.motor)

var place: Dictionary
## The figure's frame in the car's metres: she faces -z.
var within: Transform3D
var turned := 0.
var _press := 0.

func _init(kind: String) -> void:
	place = seat_of(kind)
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

# At a quarter to three, and round with the rim from there. A hand can lie at any angle round what it grips: each lies
# at the one that goes straight on from the forearm, so that no wrist is bent to hold on.
func hands() -> void:
	if place.is_empty(): return
	var into := within.affine_inverse()
	var hub: Vector3 = into*(place.wheel as Vector3)
	# The wheel as the car has it (MotorRig), in her frame: its face looks back and up at her.
	var face := into.basis*Basis(Vector3.RIGHT,-place.tilt)
	for i in 2:
		var side := 1. if i==0 else -1.
		var spin := Basis(Vector3.BACK,turned)
		var rim: Vector3 = hub+face*(spin*Vector3(-side*place.rim,0.,0.))
		var rod := face*spin*Basis(Vector3.UP,PI)
		var held := rod
		var shoulder := hips+Vector3(side*SHOULDER.x,SHOULDER.y*cos(place.recline-UPRIGHT),-SHOULDER.y*sin(place.recline-UPRIGHT))
		# Where the elbow is follows from the wrist, and the wrist from how the hand lies.
		for k in 4:
			var wrist := rim-held*Grasp.offset(side,true)
			var out := wrist-Explorer.Rig.hinge(shoulder,wrist,Explorer.Rig.POLE*Vector3(side,1.,1.),ARM.x,ARM.y)
			held = Basis(rod.y,clampf(rod.z.signed_angle_to(out.slide(rod.y),rod.y),-SWIVEL,SWIVEL))*rod
		palm_basis[i] = held*Grasp.grip_frame(side,true)
		palm[i] = rim-held*Grasp.offset(side,true)
	contact = [palm[0],palm[1]]
