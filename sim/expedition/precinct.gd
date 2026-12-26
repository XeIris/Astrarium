class_name Precinct
extends Footing

# One walkable place in its own metres, +y up. One list of blocks is both what is drawn
# (Campus) and what stops her, so neither can drift from the other. Sliding doors are gates.

const BODY := .26
const BOOT := .10
## Side of a cell of the map from floor to blocks, m.
const CELL := 8.
## Over how long a step on open ground its slope is judged, m, and the most it may rise and fall in a metre for her to
## try it: 32 and 44 degrees. CURB is a kerb, and DROP how far down she steps off a floor, m.
const AHEAD := .4
const CLIMB := .62
const DESCEND := .96
const CURB := .12
const DROP := .55

## Two leaves that slide apart: `at` the middle of the sill, `turned` when they run along z.
class Gate:
	var at := Vector3.ZERO
	var half := 1.
	var high := 2.36
	var turned := false
	## 0 shut, 1 open. A barred gate stays shut.
	var open := 0.
	var barred := false
	## Who draws it: "glass" doors are the place's, a "car" door is the train's.
	var kind := "glass"
	func _init(where: Vector3, half_: float, turned_ := false, high_ := 2.36) -> void:
		at = where
		half = half_
		turned = turned_
		high = high_
	func leaves() -> Array[AABB]:
		var out: Array[AABB] = []
		for side: float in [-1.,1.]:
			var x := side*(half*.5+open*(half+.02))
			var long := Vector3(half,high,.035)
			var from := Vector3(x-half*.5,.02,-.0175)
			if turned: out.append(AABB(at+Vector3(from.z,from.y,from.x),Vector3(long.z,long.y,long.x)))
			else: out.append(AABB(at+from,long))
		return out
	## She is close enough that it should be open.
	func called(p: Vector3) -> bool:
		var d := p-at
		var along := d.z if turned else d.x
		var across := d.x if turned else d.z
		return not barred and absf(along)<half+1.15 and absf(across)<2.9 and absf(d.y)<2.

## {box: AABB, mat, solid, sight}: `solid` stops her, `sight` stops the camera and the sun.
var blocks: Array[Dictionary] = []
var solids: Array[AABB] = []
var screens: Array[AABB] = []
var gates: Array[Gate] = []
## Where she may be: rectangles of floor in x and z.
var floors: Array[Rect2] = []
## Rooms with their own lamps, for the light on her.
var rooms: Array[AABB] = []
## How much light its rooms' own surfaces send back, against a room with one row of lamps.
var bounce := 1.
## Its station, or null, and the name over it.
var station: RefCounted = null
var title := ""
## Ceiling lamps: {at, reach}.
var lamps: Array[Dictionary] = []
## Models that stand here: {id, at: Transform3D, solids}. Only put() adds one, with what stops her.
var props: Array[Dictionary] = []
## Trees and lamp posts, which Campus draws: Vector3 at the foot.
var trees: Array[Vector3] = []
var posts: Array[Vector3] = []
## What she can use: {id, at, yaw, say}.
var spots: Array[Dictionary] = []
## Where cars stand: {id ("bay", or "bus" for a minibus), at, yaw (0 has the nose toward -z), taken}.
var bays: Array[Dictionary] = []
## What stops her that was not built here and may be gone the next moment, the cars round her: each [its metres in
## the place's, on the level, and the ground it covers in its own].
var movers: Array[Array] = []
## Who else is about, whom its doors open for as they do for her.
var callers := PackedVector3Array()
var _cells := {}
## The island round it, once there is one, and whether its own ground is there, to be asked what lies beyond its floors.
var campus: Campus = null
var laid := false
## Whether she may leave what is laid here for the open ground, whether the line runs through it, and how far over
## the water her feet stay, m.
var open := false
var tracked := false
var _wade := .25

# THE OPEN GROUND

## Its metres in the terrace's.
func frame() -> Transform3D:
	return Transform3D.IDENTITY

## Whether p is on a floor that was laid here, and not on the land.
func built(p: Vector2) -> bool:
	for r in floors: if r.has_point(p): return true
	return false

## The land at p by the rule it is made with, for who asks before it is there.
func lie(_p: Vector2) -> float:
	return 0.

## The land at p, with the roads over it.
func land_at(p: Vector2) -> float:
	var at := frame()
	var home := at*Vector3(p.x,0.,p.y)
	if laid: return campus.ground_at(home)-at.origin.y
	var q := Vector2(home.x,home.z)
	return Roads.held().over(q,maxf(Country.held().at(q),lie(p)+at.origin.y))-at.origin.y

func rough(p: Vector3) -> bool:
	if not open or built(Vector2(p.x,p.z)): return false
	const D := .4
	return Vector2(height(p.x+D,p.z)-height(p.x-D,p.z),height(p.x,p.z+D)-height(p.x,p.z-D)).length()/(2.*D)>.28

## Out there she keeps to dry land that is not too steep, and off the track. `out` is where she would go from `from`.
func roam(out: Vector3, from: Vector3) -> Vector3:
	if built(Vector2(out.x,out.z)) and built(Vector2(from.x,from.z)): return out
	if campus!=null:
		var at := frame()
		var push := at.basis.inverse()*_flat3(campus.cars.trunk(at*out,BODY))
		out += push
	var off := out.x-Crescent.DOCK.x
	if tracked and absf(off)<4.4 and height(out.x,out.z)<Crescent.LEVEL+3.: out.x += 4.4*(signf(from.x-Crescent.DOCK.x) if absf(from.x-Crescent.DOCK.x)>.01 else -1.)-off
	var way := Vector3(out.x-from.x,0.,out.z-from.z)
	var far := way.length()
	if far<1e-6: return out
	way /= far
	if _goes(from,way,maxf(far,AHEAD)): return out
	# Along the slope or the water's edge instead.
	var along := _beside(from,way)
	return Vector3(from.x+along.x*far,out.y,from.z+along.z*far)

## She does not set off up what is too steep, or into the sea, but along it if that is more or less her way.
func willing(p: Vector3, wish: Vector3) -> Vector3:
	if not open or _goes(p,wish,AHEAD): return wish
	return _beside(p,wish).normalized()

func grade(p: Vector3, along: Vector3) -> float:
	if not open or built(Vector2(p.x,p.z)): return 0.
	return (height(p.x+along.x*AHEAD,p.z+along.z*AHEAD)-height(p.x,p.z))/AHEAD

## Ground she would not try is as good as a wall, and she slows down for it as for one. What is thin, as a trunk or a
## post, has clear ground beyond it: she stands before it too unless she would slide round.
func room(p: Vector3, along: Vector3, far := 1.7) -> float:
	if super(p,along,.3)<.04: return 0.
	var clear := super(p,along,far)
	if not open: return clear
	var at := p
	var s := 0.
	var y := height(p.x,p.z)
	while s<clear:
		var q := at+along*AHEAD
		var to := height(q.x,q.z)
		if not _takes(at,q,y,to,AHEAD): return s
		at = q
		y = to
		s += AHEAD
	return clear

# The part of `way` that runs level round the slope at p, or nothing where that is little of it or no better.
func _beside(p: Vector3, way: Vector3) -> Vector3:
	const D := .3
	var up := Vector2(height(p.x+D,p.z)-height(p.x-D,p.z),height(p.x,p.z+D)-height(p.x,p.z-D))
	if up.length()<1e-4: return Vector3.ZERO
	up = up.normalized()
	var along := Vector3(-up.y,0.,up.x)*(-up.y*way.x+up.x*way.z)
	return along if along.length()>.34 and _goes(p,along.normalized(),AHEAD) else Vector3.ZERO

# Whether she goes `far` along `way` from p.
func _goes(p: Vector3, way: Vector3, far: float) -> bool:
	var q := p+way*far
	return _takes(p,q,height(p.x,p.z),height(q.x,q.z),far)

# Whether she goes from p, where the ground is at `y`, to q `far` away, where it is at `to`.
func _takes(p: Vector3, q: Vector3, y: float, to: float, far: float) -> bool:
	if absf(to-y)<.03 and to>Crescent.WATER+2.: return true
	var from := built(Vector2(p.x,p.z))
	var floor_ := built(Vector2(q.x,q.z))
	if from and floor_: return true
	var tide := Crescent.WATER-frame().origin.y+_wade
	if to<tide and to<=y: return false
	return to-y<CLIMB*far+(CURB if from or floor_ else .03) and y-to<DESCEND*far+(DROP if from else CURB)

static func _flat3(p: Vector2) -> Vector3:
	return Vector3(p.x,0.,p.y)

## A boot set down out there lies on the slope as far as an ankle lets it.
func lay(at: Vector3, yaw: float) -> Transform3D:
	const D := .11
	at.y = height(at.x,at.z)
	var up := Vector3(height(at.x-D,at.z)-height(at.x+D,at.z),2.*D,height(at.x,at.z-D)-height(at.x,at.z+D)).normalized()
	var off := up.angle_to(Vector3.UP)
	var axes := Basis(Vector3.UP,yaw)
	if off>.01: axes = Basis(Vector3.UP.cross(up).normalized(),minf(off,.38))*axes
	return Transform3D(axes,at)

# WHAT STANDS HERE

## What it draws besides its blocks and props, into `node`. On a worker thread for all but the terrace.
func dress(_campus: Campus, _node: Node3D) -> void:
	pass

## Roofs that only a model has, which rain does not come through: the box from the ground to the roof. Those of
## rooms and of blocks are known without.
var shelters: Array[AABB] = []

## The live screens hung in it: {show, at, size, px, glow}. What they show is Screens' or its own (tell, paint).
var panels: Array[Dictionary] = []

## Hang a screen, `at` its middle with +z out of it, `size` in metres and `px` how fine it is across.
func screen(show: String, at: Transform3D, size: Vector2, px := 640, glow := 1.) -> void:
	panels.append({"show": show, "at": at, "size": size, "px": Vector2i(px,roundi(px*size.y/size.x)), "glow": glow})

## What one of its own screens has to say just now. It is drawn again when this changes.
func tell(_show: String, _campus: Campus) -> Variant:
	return 0

func paint(_show: String, _sheet: Sheet, _told: Variant) -> void:
	pass

## The craft it shows, whose models are the flights'.
func vehicles() -> Array:
	return []

## Another precinct in the same metres, drawn apart from this one, whose walls and doors she meets here.
var annex: Precinct = null

func adjoin(other: Precinct) -> void:
	annex = other
	_stand_in(other.blocks)
	floors.append_array(other.floors)
	rooms.append_array(other.rooms)
	gates.append_array(other.gates)
	spots.append_array(other.spots)
	bays.append_array(other.bays)

## Call once every block is in.
func settle() -> void:
	_stand_in(blocks)

func _stand_in(those: Array) -> void:
	for b: Dictionary in those:
		if b.solid:
			var i := solids.size()
			solids.append(b.box)
			for x in range(floori(b.box.position.x/CELL),floori(b.box.end.x/CELL)+1):
				for z in range(floori(b.box.position.z/CELL),floori(b.box.end.z/CELL)+1):
					var key := Vector2i(x,z)
					if not _cells.has(key): _cells[key] = PackedInt32Array()
					_cells[key].append(i)
		if b.sight: screens.append(b.box)

func block(x: Vector2, y: Vector2, z: Vector2, mat: String, solid := true, sight := true) -> void:
	blocks.append({"box": AABB(Vector3(x.x,y.x,z.x),Vector3(x.y-x.x,y.y-y.x,z.y-z.x)), "mat": mat, "solid": solid, "sight": sight})

## The same block on both sides of the middle line.
func pair(x: Vector2, y: Vector2, z: Vector2, mat: String, solid := true, sight := true) -> void:
	block(x,y,z,mat,solid,sight)
	block(Vector2(-x.y,-x.x),y,z,mat,solid,sight)

## Stand the model `id` where `to` puts it. `solids` are the boxes that stop her there, in the model's own
## metres, so that what is drawn and what is solid move as one. Turned by less than a quarter, each becomes
## the upright box around it.
func put(id: String, to: Transform3D, solids: Array, sight := true) -> void:
	props.append({"id": id, "at": to, "solids": solids})
	for box: AABB in solids: blocks.append({"box": (to*box).abs(), "mat": "", "solid": true, "sight": sight, "of": id})

## At `at`, its +z turned `quarters` toward +x.
static func quarter(at: Vector3, quarters: int) -> Transform3D:
	var turn := Basis(Vector3.UP,quarters*PI*.5)
	for i in 3: turn[i] = turn[i].round()
	return Transform3D(turn,at)

# A glass balustrade between two corners, posts about every metre and a half. Only the line of its
# glass is solid. Two that meet share a post, and their rails run on to close the corner.
func rail(a: Vector2, b: Vector2, foot := 0.) -> void:
	var along := b-a
	var n := maxi(1,roundi(along.length()/1.5))
	var step := along.length()/n
	var turn := Basis(Vector3.UP,-along.angle())
	for i in 3: turn[i] = turn[i].round()
	for i in n+1:
		var p := a+along*(float(i)/n)
		var at := Transform3D(turn,Vector3(p.x,foot,p.y))
		if not props.any(func(q: Dictionary): return q.id=="room_post" and q.at.origin.distance_squared_to(at.origin)<.001):
			put("room_post",at,[AABB(Vector3(-.008,0.,-.008),Vector3(.016,1.075,.016))],false)
		if i==n: break
		var from := -.034 if i==0 else 0.
		var to := step+(.034 if i==n-1 else 0.)
		put("room_bay",at*Transform3D(Basis.from_scale(Vector3(to-from,1.,1.)),Vector3(from,0.,0.)),[AABB(Vector3(.03,.10,-.008),Vector3(.94,.97,.016))],false)
	var lo := Vector2(minf(a.x,b.x),minf(a.y,b.y))
	var hi := Vector2(maxf(a.x,b.x),maxf(a.y,b.y))
	block(Vector2(lo.x-.008,hi.x+.008),Vector2(foot+.10,foot+.94),Vector2(lo.y-.008,hi.y+.008),"",true,false)

func limit(p: Vector3, from: Vector3) -> Vector3:
	return _clear(p,from,BODY)

func landing(p: Vector3, from: Vector3) -> Vector3:
	return _clear(p,from,BOOT)

## Whether she could stand at p: on a floor and clear of everything.
func standable(p: Vector3) -> bool:
	if not built(Vector2(p.x,p.z)) and not (open and height(p.x,p.z)>=Crescent.WATER-frame().origin.y+_wade): return false
	return limit(p,p).distance_to(p)<.005 and roomy(p)

## Whether nothing overlaps her at p. In a gap narrower than she is its two sides push her to and fro, and where the
## last of them leaves her limit() finds nothing to move.
func roomy(p: Vector3) -> bool:
	var on := Vector2(p.x,p.z)
	for box in _around(p,p,BODY):
		if _push(on,box,BODY).distance_to(on)>.005: return false
	return true

## Open the doors she is near and shut the rest. True if any moved.
func attend(p: Vector3, dt: float) -> bool:
	var moved := false
	for gate in gates:
		var was := gate.open
		var called := gate.called(p)
		for other in callers: called = called or gate.called(other)
		gate.open = move_toward(gate.open,1. if called else 0.,dt*2.4)
		moved = moved or gate.open!=was
	return moved

## How far she is under a roof with lamps, 0 to 1.
func indoors(p: Vector3) -> float:
	for room_ in rooms:
		if not room_.has_point(p+Vector3.UP): continue
		var a := p-room_.position
		var b := room_.end-p
		return smoothstep(0.,1.4,minf(minf(a.x,b.x),minf(a.z,b.z)))
	return 0.

# Walk from `from` toward p a decimetre at a time and slide along whatever is in the way.
func _clear(p: Vector3, from: Vector3, r: float) -> Vector3:
	var near := _around(p,from,r)
	if near.is_empty() and movers.is_empty(): return p
	var at := Vector2(from.x,from.z)
	var span := Vector2(p.x,p.z)-at
	var n := maxi(1,ceili(span.length()/.1))
	for i in n:
		at += span/n
		for k in 2:
			for box in near: at = _push(at,box,r)
			for car in movers: at = car[0]*_push((car[0] as Transform2D).affine_inverse()*at,car[1],r)
	return Vector3(at.x,p.y,at.y)

# What stands in the way of anything `r` wide on its way between two places, doors with it.
func _around(p: Vector3, from: Vector3, r: float) -> Array[Rect2]:
	var base := height(from.x,from.z)
	var lo := Vector2(minf(p.x,from.x)-r,minf(p.z,from.z)-r)
	var hi := Vector2(maxf(p.x,from.x)+r,maxf(p.z,from.z)+r)
	var near: Array[Rect2] = []
	var seen := {}
	for x in range(floori(lo.x/CELL),floori(hi.x/CELL)+1):
		for z in range(floori(lo.y/CELL),floori(hi.y/CELL)+1):
			for i: int in _cells.get(Vector2i(x,z),PackedInt32Array()):
				if seen.has(i): continue
				seen[i] = true
				_stop(near,solids[i],lo,hi,base)
	for gate in gates:
		var d := Vector2(gate.at.x-from.x,gate.at.z-from.z)
		if absf(d.x)>gate.half*2.+3. or absf(d.y)>gate.half*2.+3.: continue
		for leaf in gate.leaves(): _stop(near,leaf,lo,hi,base)
	return near

## The way out of whatever a disc of radius `r` at p is in, for something `high` that stands there.
func shove(p: Vector3, r: float, high: float) -> Vector2:
	var lo := Vector2(p.x-r,p.z-r)
	var hi := Vector2(p.x+r,p.z+r)
	var near: Array[Rect2] = []
	var seen := {}
	for x in range(floori(lo.x/CELL),floori(hi.x/CELL)+1):
		for z in range(floori(lo.y/CELL),floori(hi.y/CELL)+1):
			for i: int in _cells.get(Vector2i(x,z),PackedInt32Array()):
				if seen.has(i): continue
				seen[i] = true
				_stop(near,solids[i],lo,hi,p.y,high)
	for gate in gates:
		if absf(gate.at.x-p.x)>gate.half*2.+3. or absf(gate.at.z-p.z)>gate.half*2.+3.: continue
		for leaf in gate.leaves(): _stop(near,leaf,lo,hi,p.y,high)
	var at := Vector2(p.x,p.z)
	for k in 2:
		for box in near: at = _push(at,box,r)
	return at-Vector2(p.x,p.z)

static func _stop(out: Array[Rect2], b: AABB, lo: Vector2, hi: Vector2, base: float, high := 1.6) -> void:
	if b.position.x>hi.x or b.end.x<lo.x or b.position.z>hi.y or b.end.z<lo.y: return
	if b.position.y>base+high or b.end.y<base+.25: return
	out.append(Rect2(b.position.x,b.position.z,b.size.x,b.size.z))

static func _push(at: Vector2, box: Rect2, r: float) -> Vector2:
	var q := at.clamp(box.position,box.end)
	var d := at-q
	var far := d.length_squared()
	if far>=r*r: return at
	if far>1e-9: return q+d/sqrt(far)*r
	var sides := [at.x-box.position.x,box.end.x-at.x,at.y-box.position.y,box.end.y-at.y]
	match sides.find(sides.min()):
		0: at.x = box.position.x-r
		1: at.x = box.end.x+r
		2: at.y = box.position.y-r
		_: at.y = box.end.y+r
	return at

## How far along a to b the view is clear, 0 to 1.
func sight(a: Vector3, b: Vector3) -> float:
	var best := 1.
	var span := a.distance_to(b)
	for box in screens:
		var hit: Variant = box.grow(.08).intersects_segment(a,b)
		if hit!=null: best = minf(best,a.distance_to(hit)/span)
	return best
