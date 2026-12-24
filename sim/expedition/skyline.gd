class_name Skyline
extends RefCounted

# The hills round a point, as an eye there has them against the sky: how high in each
# direction and how far off. It says when the Sun is behind one.

const SECTORS := 180
## The surveyed ground runs out to here, metres.
const FAR := 11000.
## A lander as something to hide behind: a drum this wide and tall.
const DRUM := 2.1
const TALL := 7.

var angles := PackedFloat32Array()
var ranges := PackedFloat32Array()

## Round `at`, `head` metres over the ground. `craft`: whether the lander hides things too.
func _init(ground: Regolith, at: Vector2, head: float, craft := true) -> void:
	angles.resize(SECTORS)
	ranges.resize(SECTORS)
	var eye := ground.height(at.x,at.y)+head
	for i in SECTORS:
		var out := Regolith.way(TAU*i/SECTORS)
		var hill := highest(ground,at,out,eye)
		var along := -at.dot(out)
		if craft and along>0. and (at+out*along).length()<DRUM:
			var near := maxf(along-DRUM,.3)
			var up := atan2(TALL-eye,near)
			if up>hill.x: hill = Vector2(up,near)
		angles[i] = hill.x
		ranges[i] = hill.y

## The angle and range of the highest ground from `at` along `out`, seen from height `eye`.
static func highest(ground: Regolith, at: Vector2, out: Vector2, eye: float) -> Vector2:
	var best := Vector2(-.2,FAR)
	var r := 1.5
	while r<FAR:
		var p := at+out*r
		var h := ground.site.height(-(p.x+ground.origin.x),p.y+ground.origin.z)
		if not is_nan(h):
			var up := atan2(h-ground.origin.y-eye,r)
			if up>best.x: best = Vector2(up,r)
		r *= 1.045
	return best

## Height of the skyline under a light in direction `to`, and how far off it is there.
func under(to: Vector3) -> Vector2:
	var turn := fposmod(atan2(to.x,to.z),TAU)/TAU*SECTORS
	var i := int(turn)%SECTORS
	var u := turn-floorf(turn)
	var j := (i+1)%SECTORS
	return Vector2(lerpf(angles[i],angles[j],u),ranges[i] if u<.5 else ranges[j])

## Share of the Sun's disc over the skyline. `disc` is its angular radius.
func seen(sun: Vector3, disc: float) -> float:
	return clear(asin(clampf(sun.normalized().y,-1.,1.))-under(sun).x,disc)

static func clear(over: float, disc: float) -> float:
	return smoothstep(-disc,disc,over)
