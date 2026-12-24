extends RefCounted

# Something carried upright by its mast in her right hand, and the reach that sets it
# down or picks it up. The rig asks for it once the torso is placed. Metres.

const Grasp := preload("res://sim/character/grasp.gd")
## Where the mast is from the middle of her chest at the height of the grip, in her own
## heading: clear of the leg on that side at its widest swing.
const SIDE := Vector3(-.36,-.36,.20)
## Out and up when her knees come high in a run, and out again in a turn.
const RUNNING := Vector3(-.115,.045,-.02)
const TURNING := Vector3(-.155,.04,0.)
## Her chest comes down in a crouch and her thigh swings out: what she holds stays off the ground.
const LOW := Vector3(-.09,.17,.03)
## What she carries stands on three legs, one of them ahead. A quarter turn puts that one
## outside, and the other two either side of her knee's path.
const TURNED := -PI*.5
## Reaching down takes this long, and as long again to straighten up.
const REACH := 1.15
## With it in hand she does not run hard enough to brace for a stop, nor turn faster than
## her planted leg lets it round, rad/s.
const PACE := 2.6
const STEER := 1.5
const RISE := .85

## Height of the grip above the object's foot.
var grip := .47
var at := Transform3D.IDENTITY
## Where it stands, or will.
var stand := Transform3D.IDENTITY
## Seconds since she began to set it down or to reach for it, or -1 while she walks.
var time := -1.
var lifting := false

func reach_for(place: Transform3D) -> void:
	stand = place
	at = place
	lifting = true
	time = 0.

func set_down(place: Transform3D) -> void:
	stand = place
	lifting = false
	time = 0.

func advance(dt: float) -> void:
	if time<0.: return
	time += dt
	if lifting and time>REACH+RISE:
		time = -1.
		lifting = false

func busy() -> bool:
	return time>=0.

## Set down, and her hand is back.
func done() -> bool:
	return not lifting and time>REACH+RISE

## How far she is bent over it, 0 to 1.
func stoop() -> float:
	if time<0.: return 0.
	return smoothstep(0.,REACH*.9,time)*(1.-smoothstep(REACH+.06,REACH+RISE,time))

func hold(chest: Transform3D, middle: Vector3, local: Transform3D, m) -> void:
	var out := local.affine_inverse()
	var heading := Basis(Vector3.UP,m.yaw)
	var side: Vector3 = SIDE+LOW*m.crouch+RUNNING*m.drive+TURNING*minf(1.,absf(m.turn)*4./STEER)
	var hung := Transform3D(heading*Basis(Vector3.UP,TURNED),out*(chest*middle)+heading*side-Vector3.UP*grip)
	var u := 0. if time<0. else smoothstep(.10,REACH,time)
	var held := 1.
	if lifting:
		# Empty-handed on the way down, with it on the way up.
		held = smoothstep(0.,REACH*.8,time)
		at = stand
		if time>REACH: at = _between(stand,hung,smoothstep(REACH,REACH+RISE,time))
	elif time>=0.:
		held = 1.-smoothstep(REACH+.05,REACH+RISE*.8,time)
		at = _between(hung,stand,u)
	else: at = hung
	var vertical := Basis(heading)
	m.grip.y = held
	m.hold.y = smoothstep(.55,1.,held)
	m.palm_basis[1] = vertical*Grasp.grip_frame(-1.,true)
	m.palm[1] = at.origin+Vector3.UP*grip-vertical*Grasp.offset(-1.,true)

# Out and over, then down on its feet.
static func _between(a: Transform3D, b: Transform3D, u: float) -> Transform3D:
	var p := a.origin.lerp(b.origin,u)+Vector3.UP*.05*sin(PI*u)
	return Transform3D(a.basis.slerp(b.basis,u),p)
