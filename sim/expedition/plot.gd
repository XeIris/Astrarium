extends RefCounted

# A building's own axes inside a place: u along its front, w inward from it, y up from
# its floor. It turns only by quarters, so its blocks stay square to the place's.

## The place, which keeps its plots, so held weakly.
var on: Precinct:
	get: return _on.get_ref()
var _on: WeakRef
var origin := Vector3.ZERO
var turn := Basis.IDENTITY

## `quarters` 0 faces -z, 1 +x, 2 +z, 3 -x.
func _init(place: Precinct, at_: Vector3, quarters: int) -> void:
	_on = weakref(place)
	origin = at_
	turn = Basis(Vector3.UP,-quarters*PI*.5).orthonormalized()
	for i in 3: turn[i] = turn[i].round()

func at(u: float, y: float, w: float) -> Vector3:
	return origin+turn*Vector3(u,y,w)

func frame() -> Transform3D:
	return Transform3D(turn,origin)

## Heading of someone facing `way` in this building's axes, where 0 looks inward.
func yaw(way := 0.) -> float:
	var z := turn*Basis(Vector3.UP,way).z
	return atan2(z.x,z.z)

func aabb(u: Vector2, y: Vector2, w: Vector2) -> AABB:
	var a := at(u.x,y.x,w.x)
	return AABB(a,Vector3.ZERO).expand(at(u.y,y.y,w.y))

## The ground it takes up between u and w.
func area(u: Vector2, w: Vector2) -> Rect2:
	var b := aabb(u,Vector2(0.,1.),w)
	return Rect2(b.position.x,b.position.z,b.size.x,b.size.z)

func block(u: Vector2, y: Vector2, w: Vector2, mat: String, solid := true, sight := true) -> void:
	on.blocks.append({"box": aabb(u,y,w), "mat": mat, "solid": solid, "sight": sight})

func pair(u: Vector2, y: Vector2, w: Vector2, mat: String, solid := true, sight := true) -> void:
	block(u,y,w,mat,solid,sight)
	block(Vector2(-u.y,-u.x),y,w,mat,solid,sight)

## Precinct.put() in this building's axes.
func put(id: String, u: float, y: float, w: float, quarters: int, solids: Array, sight := true) -> void:
	on.put(id,frame()*Precinct.quarter(Vector3(u,y,w),quarters),solids,sight)

func gate(u: float, w: float, half: float, high := 2.36, along_w := false) -> Precinct.Gate:
	var out := Precinct.Gate.new(at(u,0.,w),half,(absf(turn.x.z)>.5)!=along_w,high)
	on.gates.append(out)
	return out

func floor_(u: Vector2, w: Vector2) -> void:
	on.floors.append(area(u,w))

func room(u: Vector2, high: float, w: Vector2) -> void:
	on.rooms.append(aabb(u,Vector2(-.2,high),w))

func spot(id: String, u: float, w: float, way: float, say: String) -> void:
	on.spots.append({"id": id, "at": at(u,0.,w), "yaw": yaw(way), "say": say})
