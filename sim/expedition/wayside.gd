class_name Wayside
extends Precinct

# Open country: wherever on the island she leaves a car that is none of the places. Its metres are the terrace's
# axes about a point near her, and its ground is the island's own, so that there is nothing here to build.

## A slope she can still climb.
const STEEP := .75

var campus: Campus
var middle := Vector3.ZERO

func _init(for_: Campus, about: Vector3) -> void:
	campus = for_
	middle = Vector3(roundf(about.x),0.,roundf(about.z))
	title = "Open country"
	settle()

func frame() -> Transform3D:
	return Transform3D(Basis.IDENTITY,middle)

func height(x: float, z: float) -> float:
	return campus.ground_at(middle+Vector3(x,0.,z))

func limit(p: Vector3, from: Vector3) -> Vector3:
	var out := super(p,from)
	var push := campus.cars.trunk(middle+out,BODY)
	out += Vector3(push.x,0.,push.y)
	var y := height(out.x,out.z)
	if y<Crescent.WATER+.25 or y-from.y>STEEP*Vector2(out.x-from.x,out.z-from.z).length()+.35: return from
	return out

func standable(p: Vector3) -> bool:
	return dry(middle+p) and limit(p,p).distance_to(p)<.005

## Whether a point of the island is out of the water, by what is there before anything is built.
static func dry(home: Vector3) -> bool:
	var q := Vector2(home.x,home.z)
	return Roads.held().over(q,Country.held().at(q))>Crescent.WATER+.25
