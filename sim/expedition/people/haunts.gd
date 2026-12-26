extends RefCounted

# What a place has for people to do: where they can sit, lean, look and stand talking, read off what stands there, and the
# ways between, worked out from the same solids that stop her. Nothing here changes once it is made, and a worker makes it.

const Moves := preload("res://sim/expedition/people/moves.gd")
## Side of a square of the walking grid, and how clear of anything solid its middle must be, m.
const CELL := .5
const CLEAR := .34
## How much further one would go to keep off grass, and to keep an arm's length from walls and furniture.
const GRASS := 3.5
const NEAR := 1.7
## Seats: the model, then each place on it as Expedition.SITS has it, and whether there is a table before it.
const SEATS := {"bench": [[-.44,.02,0],[.44,.02,0]], "quay_chair": [[0.,.10,1]], "quay_picnic": [[-.42,-.66,1],[.42,-.66,1],[-.42,-.66,-1],[.42,-.66,-1]]}
const TABLED := ["quay_chair","quay_picnic"]
## Models that people stop to look at: from which side, how far off and how many at once.
const SIGHTS := {"quay_blooms": [Vector3(0.,0.,1.),1.05,2], "quay_totem": [Vector3(0.,0.,1.),1.0,2]}

## One place for one person. `at` is where they stand to take it and stay, `via` the last point of the way there.
class Spot:
	var at := Vector2.ZERO
	var via := Vector2.ZERO
	var yaw := 0.
	var kind := ""
	var roof := false
	## The model it belongs to, for whoever wants to know what is under them.
	var of := -1

## Spots that go together, for one or for company: a bench, a length of rail, a ring to talk in.
class Stop:
	var kind := ""
	var spots := PackedInt32Array()
	var at := Vector2.ZERO
	var roof := false
	## How much it is liked for where it is, 0 to 1.
	var draw := 1.

var spots: Array[Spot] = []
var stops: Array[Stop] = []
## Where people come from and go to, out of sight: spots of kind "end".
var ends := PackedInt32Array()
var level := 0.
## The middle of where most of them stay.
var middle := Vector2.ZERO
var _grid := AStarGrid2D.new()
var _taken: Array[Vector2] = []

## `on` is the place, and `plan` what is its own: {rects, grass (where one would rather not walk), rails [[a, b, yaw]], rings [Vector2], waits [[at, yaw]], ends [[at, yaw]],
## hub, where most of them stay}.
func _init(on: Precinct, plan: Dictionary) -> void:
	level = plan.level
	middle = (plan.hub as Rect2).get_center()
	_lay(on,plan)
	_seats(on,plan.rects)
	for row: Array in plan.rails: _rail(row[0],row[1],row[2])
	for at: Vector2 in plan.rings: _ring(at)
	for row: Array in plan.waits: _stop("wait",[_spot("wait",row[0],row[0],row[1])])
	for row: Array in plan.ends:
		var s := _spot("end",row[0],row[0],row[1])
		if s!=null:
			ends.append(spots.size())
			spots.append(s)
	for s in spots: s.roof = _covered(on,s.at)
	for s in stops:
		s.roof = _all_covered(s)
		var hub: Rect2 = plan.hub
		s.draw = .12+.88*exp(-pow(s.at.distance_to(s.at.clamp(hub.position,hub.end))/38.,2.))

func _all_covered(s: Stop) -> bool:
	for i in s.spots: if not spots[i].roof: return false
	return true

func _covered(on: Precinct, p: Vector2) -> bool:
	var at := Vector3(p.x,level+1.,p.y)
	for box in on.shelters: if box.has_point(at): return true
	for box in on.rooms: if box.has_point(at): return true
	return false

func _cells(r: Rect2) -> Rect2i:
	var a := Vector2i((r.position/CELL).ceil())
	var b := Vector2i((r.end/CELL).floor())
	return Rect2i(a,(b-a+Vector2i.ONE).max(Vector2i.ZERO)).intersection(_grid.region)

func _lay(on: Precinct, plan: Dictionary) -> void:
	var all: Rect2 = plan.rects[0]
	for r: Rect2 in plan.rects: all = all.merge(r)
	_grid.region = Rect2i(Vector2i((all.position/CELL).floor()),Vector2i((all.size/CELL).ceil())+Vector2i.ONE)
	_grid.cell_size = Vector2(CELL,CELL)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	_grid.fill_solid_region(_grid.region,true)
	var laid := {}
	for r: Rect2 in plan.rects: for q in _cells_of(r): laid[q] = true
	# Not to the very edge of it.
	for q: Vector2i in laid: _grid.set_point_solid(q,not (laid.has(q+Vector2i(1,0)) and laid.has(q-Vector2i(1,0)) and laid.has(q+Vector2i(0,1)) and laid.has(q-Vector2i(0,1))))
	for r: Rect2 in plan.grass: _grid.fill_weight_scale_region(_cells(r),GRASS)
	var stops_ := []
	for box in on.solids:
		if box.end.y<level+.12 or box.position.y>level+1.8: continue
		var r := Rect2(box.position.x,box.position.z,box.size.x,box.size.z)
		if all.grow(1.).intersects(r): stops_.append(r)
	for bay in on.bays: stops_.append(Rect2(bay.at.x-1.5,bay.at.z-2.9,3.,5.8))
	for r: Rect2 in plan.get("shut",[]): stops_.append(r)
	for r: Rect2 in stops_:
		for q in _cells_of(r.grow(CLEAR+.45)): if _grid.get_point_weight_scale(q)<NEAR: _grid.set_point_weight_scale(q,NEAR)
	for r: Rect2 in stops_: _grid.fill_solid_region(_cells(r.grow(CLEAR)),true)

func _cells_of(r: Rect2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var on := _cells(r)
	for x in range(on.position.x,on.end.x): for y in range(on.position.y,on.end.y): out.append(Vector2i(x,y))
	return out

## Whether somebody can walk at p.
func opens(p: Vector2) -> bool:
	var q := Vector2i((p/CELL).round())
	return _grid.region.has_point(q) and not _grid.is_point_solid(q)

## The same between squares: all of those round p are free. Of one alone the corner may be a hand's breadth from a wall.
func clear(p: Vector2) -> bool:
	var a := Vector2i((p/CELL-Vector2(.001,.001)).floor())
	var b := Vector2i((p/CELL+Vector2(.001,.001)).ceil())
	a = a.max(b-Vector2i.ONE) if a!=b else a
	for q: Vector2i in [a,b,Vector2i(a.x,b.y),Vector2i(b.x,a.y)]: if not _grid.region.has_point(q) or _grid.is_point_solid(q): return false
	return true

func _weight(p: Vector2) -> float:
	return _grid.get_point_weight_scale(Vector2i((p/CELL).round()))

# How far one sees over the ground from p, to `most`.
func _run(p: Vector2, way: Vector2, most := 14.) -> float:
	var s := .5
	while s<most and opens(p+way*s): s += .5
	return s

func _spot(kind: String, at: Vector2, via: Vector2, yaw: float, of := -1) -> Spot:
	if not opens(via): return null
	var out := Spot.new()
	out.kind = kind
	out.at = at
	out.via = via
	out.yaw = yaw
	out.of = of
	return out

func _stop(kind: String, those: Array) -> void:
	var out := Stop.new()
	out.kind = kind
	for s: Variant in those:
		if s==null: continue
		out.spots.append(spots.size())
		out.at += s.at
		spots.append(s)
	if out.spots.is_empty(): return
	out.at /= out.spots.size()
	stops.append(out)

static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x,v.z)

func _seats(on: Precinct, rects: Array) -> void:
	var chairs := []
	for i in on.props.size():
		var prop: Dictionary = on.props[i]
		var at: Transform3D = prop.at
		if absf(at.origin.y-level)>.05 or not rects.any(func(r: Rect2) -> bool: return r.has_point(_flat(at.origin))): continue
		if SIGHTS.has(prop.id): _sight(prop,i)
		if not SEATS.has(prop.id): continue
		var sides := {}
		for row: Array in SEATS[prop.id]:
			var side: float = row[2]
			if side==0.:
				# It has no back: they look the way there is more to see.
				side = 1.
				var mid := _flat(at.origin)
				var way := _flat(at.basis.z).normalized()
				if _run(mid+way*.9,way)<_run(mid-way*.9,-way): side = -1.
			var seat := at*Vector3(row[0],0.,row[1]*side)
			var ahead := _flat(at.basis.z*side).normalized()
			var p := _flat(seat)+ahead*Moves.AHEAD
			var via := p
			if prop.id in TABLED: via = _by_table(_flat(seat),ahead,_flat(at.basis.x).normalized()*(signf(row[0]) if row[0]!=0. else 1.))
			var s := _spot("table" if prop.id in TABLED else "seat",p,via,atan2(ahead.x,ahead.y),i)
			if s==null: continue
			if not sides.has(side): sides[side] = []
			sides[side].append(s)
		if prop.id=="quay_chair": chairs.append_array(sides.values().map(func(a: Array) -> Variant: return a[0]))
		elif prop.id=="quay_picnic": _stop("table",sides.values().reduce(func(a: Array, b: Array) -> Array: return a+b,[]))
		else: for side: float in sides: _stop("seat",sides[side])
	# Chairs that face one table are one stop.
	while not chairs.is_empty():
		var first: Spot = chairs.pop_back()
		var middle := first.at+Vector2(sin(first.yaw),cos(first.yaw))*.34
		var those := [first]
		for k in range(chairs.size()-1,-1,-1):
			var other: Spot = chairs[k]
			if (other.at+Vector2(sin(other.yaw),cos(other.yaw))*.34).distance_to(middle)<.45: those.append(chairs.pop_at(k))
		_stop("table",those)

# Where they come in to a seat with a table before it: from whichever side is open and is not another's.
func _by_table(seat: Vector2, ahead: Vector2, across: Vector2) -> Vector2:
	for by: Vector2 in [across*.72,across*.80-ahead*.35,-across*.72,-across*.80-ahead*.35,-ahead*.80,across*.45-ahead*.85,-across*.45-ahead*.85]:
		var p := seat+by
		if not opens(p) or _taken.any(func(q: Vector2) -> bool: return q.distance_to(p)<.62): continue
		_taken.append(p)
		return p
	return seat

func _sight(prop: Dictionary, i: int) -> void:
	var row: Array = SIGHTS[prop.id]
	var at: Transform3D = prop.at
	var way := _flat(at.basis*(row[0] as Vector3)).normalized()
	var those := []
	for k: int in row[2]:
		var p: Vector2 = _flat(at.origin)+way*float(row[1])+way.orthogonal()*(k-.5*(row[2]-1))*.78
		those.append(_spot("look",p,p,atan2(-way.x,-way.y),i))
	_stop("look",those)

# Places in twos along a rail from a to b, which they face by `yaw`.
func _rail(a: Vector2, b: Vector2, yaw: float) -> void:
	var way := Vector2(sin(yaw),cos(yaw))
	var n := int(a.distance_to(b)/4.2)
	for i in n:
		var mid := a.lerp(b,(i+.5)/n)
		var those := []
		for k: float in [-.5,.5]:
			var p: Vector2 = mid+(b-a).normalized()*k*1.02-way*Moves.RAIL
			those.append(_spot("rail",p,p-way*.55,yaw))
		_stop("rail",those)

func _ring(at: Vector2) -> void:
	var turn := .7*at.x+.3*at.y
	var those := []
	for k in 3:
		var a := turn+TAU*k/3.
		var p := at+Vector2(sin(a),cos(a))*.62
		those.append(_spot("talk",p,p,a+PI))
	if those.has(null): return
	_stop("talk",those)

# THE WAYS

## A way from a to b as points no more than a few metres apart, its corners rounded and kept to the right of the middle, or
## nothing if there is none.
func way(a: Vector2, b: Vector2) -> PackedVector2Array:
	var from := Vector2i((a/CELL).round())
	var to := Vector2i((b/CELL).round())
	if not _grid.region.has_point(from) or not _grid.region.has_point(to): return PackedVector2Array()
	var raw := _grid.get_point_path(from,to)
	if raw.is_empty(): return raw
	raw[0] = a
	raw[-1] = b
	return _aside(_round(_pull(raw)))

# Only the corners it needs.
func _pull(raw: PackedVector2Array) -> PackedVector2Array:
	var corners := PackedVector2Array([raw[0]])
	for i in range(1,raw.size()-1):
		if absf((raw[i]-raw[i-1]).normalized().cross((raw[i+1]-raw[i]).normalized()))>.01: corners.append(raw[i])
	corners.append(raw[-1])
	var out := PackedVector2Array([corners[0]])
	var i := 0
	while i<corners.size()-1:
		var k := mini(i+9,corners.size()-1)
		while k>i+1 and not _clear(corners[i],corners[k]): k -= 1
		out.append(corners[k])
		i = k
	return out

func _clear(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b)/(CELL*.5))
	var most := maxf(_weight(a),maxf(_weight(b),1.))
	for i in range(1,n):
		var p := a.lerp(b,float(i)/n)
		if not clear(p) or _weight(p)>most+.01: return false
	return true

func _round(p: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array([p[0]])
	for i in range(1,p.size()-1):
		var a := p[i-1]
		var b := p[i+1]
		var r := minf(1.6,.45*minf(p[i].distance_to(a),p[i].distance_to(b)))
		# What it goes round is on the inside of the bend.
		while r>.15:
			var bend := PackedVector2Array()
			var free_ := true
			var u := p[i].move_toward(a,r)
			var v := p[i].move_toward(b,r)
			for k in 5:
				var t := k/4.
				bend.append(u.lerp(p[i],t).lerp(p[i].lerp(v,t),t))
				free_ = free_ and clear(bend[-1])
			if free_:
				out.append_array(bend)
				break
			r *= .6
		if r<=.15: out.append(p[i])
	out.append(p[-1])
	# No stretch longer than this, so that nothing is missed between two points of it.
	var fine := PackedVector2Array([out[0]])
	for i in range(1,out.size()):
		var n := ceili(out[i-1].distance_to(out[i])/.8)
		for k in range(1,n+1): fine.append(out[i-1].lerp(out[i],float(k)/n))
	return fine

# To the right of the middle, as far as there is room and never by a sudden step.
func _aside(p: PackedVector2Array) -> PackedVector2Array:
	const SLOPE := .22
	var by := PackedFloat32Array([0.])
	for i in range(1,p.size()):
		var right := _right(p,i)
		var far := minf(.55,by[-1]+SLOPE*p[i].distance_to(p[i-1]))
		while far>.05 and not (clear(p[i]+right*(far+.1)) and clear(p[i]+right*far*.5)): far -= .1
		by.append(maxf(0.,far))
	by[-1] = 0.
	var out := p.duplicate()
	for i in range(p.size()-2,0,-1):
		by[i] = minf(by[i],by[i+1]+SLOPE*p[i].distance_to(p[i+1]))
		out[i] = p[i]+_right(p,i)*by[i]
	return out

static func _right(p: PackedVector2Array, i: int) -> Vector2:
	var along := (p[mini(i+1,p.size()-1)]-p[maxi(i-1,0)]).normalized()
	return Vector2(-along.y,along.x)

## How much room two have side by side at each point of a way, 0 or 1, and in between where it changes.
func room(p: PackedVector2Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in p.size():
		var right := _right(p,i)
		var free_ := true
		# Half way to its neighbours too, or a lamp post is missed.
		for q: Vector2 in [p[i],p[i].lerp(p[maxi(i-1,0)],.5),p[i].lerp(p[mini(i+1,p.size()-1)],.5)]: free_ = free_ and clear(q+right*.5) and clear(q-right*.5)
		out.append(1. if free_ else 0.)
	return gently(p,out)

## The same with no sudden change in it.
static func gently(p: PackedVector2Array, out: PackedFloat32Array) -> PackedFloat32Array:
	const SLOPE := .3
	for i in range(1,p.size()): out[i] = minf(out[i],out[i-1]+SLOPE*p[i].distance_to(p[i-1]))
	for i in range(p.size()-2,-1,-1): out[i] = minf(out[i],out[i+1]+SLOPE*p[i].distance_to(p[i+1]))
	return out
