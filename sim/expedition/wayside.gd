class_name Wayside
extends Precinct

# Open country: wherever on the island she leaves a car that is none of the places. Its metres are the terrace's
# axes about a point near her, and its ground is the island's own, so that there is nothing here to build.

var middle := Vector3.ZERO

func _init(for_: Campus, about: Vector3) -> void:
	campus = for_
	middle = Vector3(roundf(about.x),0.,roundf(about.z))
	title = "Open country"
	open = true
	settle()

func frame() -> Transform3D:
	return Transform3D(Basis.IDENTITY,middle)

func height(x: float, z: float) -> float:
	return campus.ground_at(middle+Vector3(x,0.,z))

func plant(at: Vector3, yaw: float) -> Transform3D:
	var q := Vector2(middle.x+at.x,middle.z+at.z)
	# Flat on a pavement or a platform, whose edge is a step and no slope.
	if Towns.held().hard(q) or Trams.raised(q): return Transform3D(Basis(Vector3.UP,yaw),Vector3(at.x,height(at.x,at.z),at.z))
	return lay(at,yaw)

func limit(p: Vector3, from: Vector3) -> Vector3:
	var out := super(p,from)
	# Under the maglev where it is high enough for her.
	var push := Roads.held().beam(Vector2(middle.x+out.x,middle.z+out.z),BODY,height(out.x,out.z)+1.75)+Roads.pad(Vector2(middle.x+out.x,middle.z+out.z),BODY)
	push += _walls(out,BODY)
	return roam(out+Vector3(push.x,0.,push.y),from)

func landing(p: Vector3, from: Vector3) -> Vector3:
	var out := super(p,from)
	var push := _walls(out,BOOT)
	return out+Vector3(push.x,0.,push.y)

# Out of what a town has standing there.
func _walls(p: Vector3, r: float) -> Vector2:
	return Towns.held().shove(Vector2(middle.x+p.x,middle.z+p.z),r,height(p.x,p.z))

func sight(a: Vector3, b: Vector3) -> float:
	return minf(super(a,b),minf(Roads.held().sight(middle+a,middle+b),Towns.held().sight(middle+a,middle+b)))

## Whether a point of the island is out of the water, by what is there before anything is built.
static func dry(home: Vector3) -> bool:
	var q := Vector2(home.x,home.z)
	var y := Country.held().at(q)
	for id: String in Crescent.STOPS:
		var there := Crescent.frame(id).affine_inverse()*home
		var p := Vector2(there.x,there.z)
		if not (Crescent.STOPS[id].own as Rect2).has_point(p): continue
		match id:
			"terrace": y = maxf(y,Campus.academic(p))
			"launch": y = maxf(y,LaunchDress.height(p,District.noise))
			# The country is baked to lie about so far under what the others draw.
			_: y += 3.
	return Roads.held().over(q,y)>Crescent.WATER+.25
