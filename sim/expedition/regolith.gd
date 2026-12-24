class_name Regolith
extends Footing

# The surveyed ground round a landed craft, as a walking figure stands on it: the same
# triangles the flight draws and lands on, measured in metres from under the craft. +x is
# west, +y up and +z north, as the site is laid out. The craft and what has been set down
# stand in her way as circles.

const BODY := .30
## The craft's footpads and the struts up to its body: from its middle, metres.
const PADS := 4.30
const PAD := .52
const HULL := 2.45
## A leg's strut, from its foot to the hull: [out from the middle, up].
const FOOT := Vector2(4.35,.30)
const HIP := Vector2(2.30,4.60)
const STRUT := .26
## Where its braces meet, on the inner side.
const JOINT := Vector2(3.10,1.65)
## What the camera keeps between itself and all of these, metres.
const ROOM := .28
## How far from the craft she may go: about as far as an Apollo crew went on foot (14, to
## Cone crater).
const REACH := 1500.

var site: Rover.SiteGround
## The point under the craft, in the site's own frame.
var origin := Vector3.ZERO
## [middle, radius] in x and z.
var posts: Array = []
var _turn := 0.

func _init(on: Rover.SiteGround, under: Vector2, heading: float) -> void:
	site = on
	origin = Vector3(under.x,0.,under.y)
	origin.y = site.height(-under.x,under.y)
	_turn = heading
	posts.append([Vector2.ZERO,HULL])
	for i in 4:
		var out := way(heading+i*PI*.5)
		for k in 4: posts.append([out*lerpf(HULL,PADS,k/3.),PAD])

## The unit vector along a yaw, where 0 is north and a quarter turn is west.
static func way(yaw: float) -> Vector2:
	return Vector2(sin(yaw),cos(yaw))

func height(x: float, z: float) -> float:
	var h := site.height(-(x+origin.x),z+origin.z)
	return 0. if is_nan(h) else h-origin.y

func slope(p: Vector3) -> Vector2:
	const D := .30
	return Vector2(height(p.x+D,p.z)-height(p.x-D,p.z),height(p.x,p.z+D)-height(p.x,p.z-D))/(2.*D)

func rough(p: Vector3) -> bool:
	return slope(p).length()>.16

func limit(p: Vector3, _from: Vector3) -> Vector3:
	var at := Vector2(p.x,p.z)
	for round_ in 2:
		for post: Array in posts:
			var off: Vector2 = at-post[0]
			var least: float = post[1]+BODY
			if off.length()<least: at = post[0]+(off.normalized() if off.length()>.001 else Vector2.RIGHT)*least
	at = at.limit_length(REACH)
	return Vector3(at.x,p.y,at.y)

func standable(p: Vector3) -> bool:
	return limit(p,p).distance_to(p)<.02 and not is_nan(site.height(-(p.x+origin.x),p.z+origin.z))

## Whether the craft stands between `p` and a light in direction `to`.
func shaded(p: Vector3, to: Vector3) -> bool:
	var flat := Vector2(to.x,to.z)
	if flat.length()<.01: return Vector2(p.x,p.z).length()<HULL
	var along := -Vector2(p.x,p.z).dot(flat)/flat.length_squared()
	if along<0.: return false
	return (Vector2(p.x,p.z)+flat*along).length()<2.1 and p.y+to.y*along<7.

## How far `p` is from the craft's hull and legs, metres. Below 0 it is inside.
func clearance(p: Vector3) -> float:
	var least := maxf(Vector2(p.x,p.z).length()-HULL,p.y-7.)
	for i in 4:
		var out := way(_turn+i*PI*.5)
		var foot := _on_leg(out,FOOT)
		var hip := _on_leg(out,HIP)
		var joint := _on_leg(out,JOINT)
		least = minf(least,p.distance_to(Geometry3D.get_closest_point_to_segment(p,foot,hip))-STRUT)
		least = minf(least,p.distance_to(Geometry3D.get_closest_point_to_segment(p,joint,foot.lerp(hip,.4)))-STRUT)
	return least

static func _on_leg(out: Vector2, at: Vector2) -> Vector3:
	return Vector3(out.x*at.x,at.y,out.y*at.x)

## How much of the way from `a` to `b` keeps ROOM off the craft, 0 to 1. Close to
## `a`, which may stand beside it, less room will do.
func sight(a: Vector3, b: Vector3) -> float:
	var long := a.distance_to(b)
	const STEPS := 40
	for i in STEPS+1:
		var u := i/float(STEPS)
		if clearance(a.lerp(b,u))<ROOM*minf(1.,u*long*.8): return maxf(0.,u-1./STEPS)
	return 1.
