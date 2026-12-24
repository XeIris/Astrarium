extends "res://sim/character/motion.gd"

# At rest in a seat. The seat comes from its craft's `interior.seat` (sim/flight/
# vehicles.gd), in the stage's metres with +z up and +y forward. Poses use the figure's
# own frame: the origin on the deck under her hips, +y up, +z forward, +x her left.

# From where the backrest meets the cushion to the middle of the hips, forward and up.
const HIPS := Vector2(.118,.092)

## Where she looks inside the cabin: left and up, radians.
var look := Vector2.ZERO
## Puts the figure's frame in the stage's.
var frame := Transform3D.IDENTITY
var hips := Vector3.ZERO
var recline := 0.
var stick := Vector3.ZERO
var stick_basis := Basis.IDENTITY
var rest := Vector3.ZERO

func _init(spec: Dictionary) -> void:
	super()
	settled = true
	time = 0.
	recline = float(spec.recline)
	var at := Vector3(spec.at[0],spec.at[1],spec.at[2])
	var deck := float(spec.deck)
	frame = Transform3D(Basis(Vector3.LEFT,Vector3.BACK,Vector3.UP),Vector3(at.x,at.y+HIPS.x,deck))
	hips = Vector3(0.,at.z+HIPS.y-deck,0.)
	var into := frame.affine_inverse()
	stick = into*Vector3(spec.stick[0],spec.stick[1],spec.stick[2])
	stick_basis = Basis(Vector3.RIGHT,-float(spec.stickTilt))
	rest = into*Vector3(at.x-float(spec.armrest[0]),spec.armrest[1],spec.armrest[2])
	for i in 2:
		var side: float = feet[i].side
		var heel: Vector3 = into*Vector3(at.x-side*float(spec.pedal[0]),spec.pedal[1],deck)
		var tread := Transform3D(Basis(Vector3.UP,side*.06)*Basis(Vector3.RIGHT,-float(spec.pedalPitch)),heel)
		# The rounded back of the heel is what meets the deck.
		feet[i].sole = tread.translated_local(Vector3.BACK*(.016-Step.HEEL))
		feet[i].anchor = feet[i].sole
		feet[i].target = feet[i].sole
	hold = Vector2(.30,1.)
	grip = Vector2(1.,1.)
	hands()

## The left hand rests at the end of its armrest and the right one holds the stick.
func hands() -> void:
	# Palm down, fingers forward, thumb inward.
	palm_basis[0] = _flat()
	palm[0] = rest+Vector3(-.012,.030,.085)
	palm_basis[1] = stick_basis*Grasp.grip_frame(-1.,true)
	palm[1] = stick-stick_basis*Grasp.offset(-1.,true)
	contact = [rest,stick]

func _flat() -> Basis:
	# Rest points the fingers down with the palm toward the thigh.
	var turn := Basis(Vector3.UP,Vector3.FORWARD,Vector3.LEFT)
	return Basis(Vector3.UP,.18)*Basis(Vector3.RIGHT,.10)*turn

func advance(dt: float, _wish := Vector3.ZERO, _pace := 0., _low := false, _leap := false, _mount := false) -> void:
	time += dt
