extends RefCounted

# Her helmet, off her head: held on her right hip as she stands on the title, then set
# down. The rig asks for it once the hips are placed. Positions are in barefoot metres.

## The middle of the helmet as it is worn.
const MIDDLE := Vector3(0.,1.572,-.027)
## Where the middle is on her hip, and how the helmet is turned there.
const HIP := Vector3(-.168,1.040,.236)
const TURN := Vector3(.10,-.26,-.16)
## Her hand on the shell: which way from the middle, and where the fingers point.
const SIDE := Vector3(-.91,-.26,-.30)
const FINGERS := Vector3(-.10,-.52,.85)
const SHELL := .168
const PALM := Vector2(.070,.030)
## Out and back, so the elbow stands behind the shell and not in it.
const POLE := Vector3(-.28,-.19,-1.)
const LAY := 1.05
const DONE := 1.75

## How far she is in the title's stance, and how far she bends to put the helmet down.
var poise := 1.
var stoop := 0.
## Seconds since she began to put it down, or -1.
var laid := -1.
## The helmet in the scene, as a move from where it is worn.
var at := Transform3D.IDENTITY
## Where it is set down. Turned a quarter to her right there, her hand is on its near side.
var shelf := Transform3D.IDENTITY
## What she looks at while posed, in the scene.
var gaze := Vector3.ZERO

## The helmet standing at `spot`, its lowest edge there, facing `yaw`.
static func standing(spot: Vector3, yaw: float) -> Transform3D:
	var turn := Basis(Vector3.UP,yaw)
	return Transform3D(turn,spot-turn*Vector3(MIDDLE.x,1.411,MIDDLE.z))

func advance(dt: float) -> void:
	if laid<0.: return
	laid += dt
	poise = 1.-smoothstep(0.,1.,laid)
	stoop = smoothstep(.05,LAY-.10,laid)*(1.-smoothstep(LAY+.05,DONE,laid))

func done() -> bool:
	return laid>DONE

## Whether her hand is still needed there, so she must not walk off.
func busy() -> bool:
	return laid>=0. and laid<LAY+.25

## Place the helmet against her hips, or on its way down, and her hand on it.
func hold(pelvis: Transform3D, local: Transform3D, m) -> void:
	var hip := Transform3D(Basis.from_euler(TURN),HIP)
	hip.origin -= hip.basis*MIDDLE
	var out := local.affine_inverse()
	var on_hip := out*pelvis*hip
	var u := smoothstep(.08,LAY,laid)
	at = on_hip
	if u>0.:
		at = Transform3D(on_hip.basis.slerp(shelf.basis,u),Vector3.ZERO)
		var from: Vector3 = on_hip*MIDDLE
		var to: Vector3 = shelf*MIDDLE
		# Out and over the edge, then down onto it.
		var way := from.lerp(to,u)+Vector3.UP*.07*sin(PI*u)
		at.origin = way-at.basis*MIDDLE
	# The hand keeps its place on the shell, whichever way the shell turns.
	var side := SIDE.normalized()
	var fingers := FINGERS.slide(side).normalized()
	var held := out.basis.orthonormalized()*Basis(fingers,-side,fingers.cross(-side))
	var bare := Basis(Vector3.DOWN,Vector3(cos(.6),0.,-sin(.6)),Vector3(sin(.6),0.,cos(.6)))
	var spin := at.basis*on_hip.basis.inverse()
	m.palm_basis[1] = spin*held*bare.transposed()
	m.palm[1] = at*MIDDLE+spin*out.basis*(side*(SHELL+PALM.y)-fingers*PALM.x)
	m.grip.y = 1.-smoothstep(LAY,DONE,laid)
	m.hold.y = .30*m.grip.y
