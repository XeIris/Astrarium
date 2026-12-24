class_name Terrace
extends Footing

# The spaceport terrace in its own metres: the sea is toward -z, the planning room up
# three steps toward +z, the shuttle's apron toward +x. One list of blocks is both what
# is drawn (Campus) and what stops her, so neither can drift from the other.

const BODY := .26
const BOOT := .10
## Half-widths of the steps, the porch and the doorway.
const STAIR := 2.4
const PORCH := 6.6
const DOOR := 1.05
const STEPS := 3
const FLOOR := STEPS*RISE
const FIRST := 6.
const LIP := FIRST+(STEPS-1)*DEPTH
const FRONT := 8.2
const BACK := 16.8
const CEILING := FLOOR+3.1
const EDGE := 9.
const SEA := -7.
## The apron's far corner, and the gate to it in the terrace's rail.
const APRON := Vector2(34.,12.)
const APRON_SEA := -13.
const GATE := Vector2(.2,3.6)
const TABLE := Vector3(0.,FLOOR,12.5)
## The equipment case beside where a new expedition begins. Her helmet goes on it.
const CASE := Vector3(1.14,.80,-2.75)
const LOCKER := Vector3(-6.05,FLOOR,11.6)
## The shuttle stands nose to the sea with its port side to the terrace. Its craft frame
## has +y to the nose and +z up, and its wheels touch 1.77 m below its origin.
const SHUTTLE := Transform3D(Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP),Vector3(20.6,1.77,8.6))

## {box: AABB, mat, solid, sight}: `solid` stops her, `sight` stops the camera and the sun.
var blocks: Array[Dictionary] = []
var solids: Array[AABB] = []
var screens: Array[AABB] = []
## How far the planning room's doors stand open, 0 to 1.
var door := 0.

func _init(shuttle: Dictionary = {}) -> void:
	first = FIRST
	for i in STEPS: risers.append(Vector2(FIRST+i*DEPTH,RISE))
	_terrace()
	_room()
	if not shuttle.is_empty(): _hull(shuttle)
	for b in blocks:
		if b.solid: solids.append(b.box)
		if b.sight: screens.append(b.box)

func block(x: Vector2, y: Vector2, z: Vector2, mat: String, solid := true, sight := true) -> void:
	blocks.append({"box": AABB(Vector3(x.x,y.x,z.x),Vector3(x.y-x.x,y.y-y.x,z.y-z.x)), "mat": mat, "solid": solid, "sight": sight})

## The same block on both sides of the middle line.
func pair(x: Vector2, y: Vector2, z: Vector2, mat: String, solid := true, sight := true) -> void:
	block(x,y,z,mat,solid,sight)
	block(Vector2(-x.y,-x.x),y,z,mat,solid,sight)

func _terrace() -> void:
	block(Vector2(-EDGE,EDGE),Vector2(-.6,0.),Vector2(SEA,FRONT),"deck",false)
	block(Vector2(EDGE,APRON.x),Vector2(-.7,0.),Vector2(APRON_SEA,APRON.y),"apron",false)
	for i in STEPS-1:
		var z := FIRST+i*DEPTH
		block(Vector2(-STAIR,STAIR),Vector2(0.,(i+1)*RISE),Vector2(z,LIP),"deck",false)
	for i in STEPS:
		var z := FIRST+i*DEPTH
		block(Vector2(-STAIR,STAIR),Vector2((i+1)*RISE-.03,(i+1)*RISE+.002),Vector2(z-.004,z+.05),"trim",false,false)
	block(Vector2(-PORCH,PORCH),Vector2(0.,FLOOR),Vector2(LIP,FRONT),"deck",false)
	pair(Vector2(STAIR,PORCH),Vector2(0.,FLOOR+.40),Vector2(5.3,LIP),"stone")
	pair(Vector2(STAIR+.12,PORCH-.12),Vector2(FLOOR+.34,FLOOR+.42),Vector2(5.42,LIP-.12),"soil",false,false)
	pair(Vector2(PORCH-.18,PORCH),Vector2(0.,FLOOR+.95),Vector2(LIP,FRONT),"stone")
	pair(Vector2(PORCH,EDGE),Vector2(0.,2.3),Vector2(FRONT-.2,FRONT),"stone")
	# Seats facing the sea, clear of the way to the steps.
	for x: float in [-5.6,5.6]:
		block(Vector2(x-1.05,x+1.05),Vector2(.38,.46),Vector2(-.9,-.42),"wood")
		for side: float in [-.78,.78]: block(Vector2(x+side-.06,x+side+.06),Vector2(0.,.38),Vector2(-.86,-.46),"metal")
	var c := CASE
	block(Vector2(c.x-.18,c.x+.18),Vector2(.03,c.y-.03),Vector2(c.z-.18,c.z+.18),"panel",true,false)
	block(Vector2(c.x-.19,c.x+.19),Vector2(c.y-.03,c.y),Vector2(c.z-.19,c.z+.19),"metal",false,false)
	block(Vector2(c.x-.184,c.x+.184),Vector2(c.y-.12,c.y-.09),Vector2(c.z-.184,c.z+.184),"trim",false,false)
	_rail(Vector2(-EDGE,SEA),Vector2(EDGE,SEA))
	_rail(Vector2(-EDGE,SEA),Vector2(-EDGE,FRONT-.2))
	_rail(Vector2(EDGE,SEA),Vector2(EDGE,GATE.x))
	_rail(Vector2(EDGE,GATE.y),Vector2(EDGE,FRONT-.2))
	_rail(Vector2(EDGE,APRON_SEA),Vector2(APRON.x,APRON_SEA))
	_rail(Vector2(EDGE,APRON_SEA),Vector2(EDGE,SEA))
	_rail(Vector2(APRON.x,APRON_SEA),Vector2(APRON.x,APRON.y))
	_rail(Vector2(EDGE,APRON.y),Vector2(APRON.x,APRON.y))
	_rail(Vector2(EDGE,FRONT),Vector2(EDGE,APRON.y))

# A glass balustrade between two corners, posts about every metre and a half.
func _rail(a: Vector2, b: Vector2) -> void:
	var along := b-a
	var n := maxi(1,roundi(along.length()/1.5))
	var half := Vector2(.03,.03)
	for i in n+1:
		var p := a+along*(float(i)/n)
		block(Vector2(p.x-half.x,p.x+half.x),Vector2(0.,1.02),Vector2(p.y-half.y,p.y+half.y),"metal",false,false)
	var lo := Vector2(minf(a.x,b.x),minf(a.y,b.y))
	var hi := Vector2(maxf(a.x,b.x),maxf(a.y,b.y))
	block(Vector2(lo.x-.035,hi.x+.035),Vector2(1.02,1.075),Vector2(lo.y-.035,hi.y+.035),"brass",false,false)
	block(Vector2(lo.x-.008,hi.x+.008),Vector2(.10,.94),Vector2(lo.y-.008,hi.y+.008),"glass",true,false)

func _room() -> void:
	block(Vector2(-PORCH,PORCH),Vector2(0.,FLOOR),Vector2(FRONT,BACK),"floor",false)
	block(Vector2(-PORCH-.7,PORCH+.7),Vector2(CEILING,CEILING+.30),Vector2(FRONT-1.5,BACK+.3),"roof",false)
	block(Vector2(-PORCH,PORCH),Vector2(CEILING-.03,CEILING),Vector2(FRONT+.14,BACK-.2),"ceiling",false)
	pair(Vector2(PORCH-.2,PORCH),Vector2(FLOOR,CEILING),Vector2(FRONT,BACK),"wall")
	block(Vector2(-PORCH,PORCH),Vector2(FLOOR,CEILING),Vector2(BACK-.2,BACK),"wall")
	# The glass front: jambs, mullions, panes and one beam above the door.
	var top := FLOOR+2.4
	block(Vector2(-PORCH+.2,PORCH-.2),Vector2(top,CEILING),Vector2(FRONT,FRONT+.14),"wall")
	for x: float in [DOOR+.06,3.0,4.7]: pair(Vector2(x-.05,x+.05),Vector2(FLOOR,top),Vector2(FRONT,FRONT+.14),"metal",true,false)
	for x: Vector2 in [Vector2(DOOR+.11,2.95),Vector2(3.05,4.65),Vector2(4.75,PORCH-.2)]:
		pair(x,Vector2(FLOOR+.10,top),Vector2(FRONT+.06,FRONT+.08),"glass",true,false)
		pair(x,Vector2(FLOOR,FLOOR+.10),Vector2(FRONT,FRONT+.14),"metal",true,false)
	pair(Vector2(1.5,5.8),Vector2(CEILING-.06,CEILING-.028),Vector2(10.2,10.34),"lamp",false,false)
	pair(Vector2(1.5,5.8),Vector2(CEILING-.06,CEILING-.028),Vector2(14.6,14.74),"lamp",false,false)
	# The planning table: a plinth, a rim and the display let into it.
	var t := TABLE
	block(Vector2(t.x-.95,t.x+.95),Vector2(FLOOR,FLOOR+.80),Vector2(t.z-.36,t.z+.36),"panel")
	block(Vector2(t.x-1.35,t.x+1.35),Vector2(FLOOR+.80,FLOOR+.90),Vector2(t.z-.66,t.z+.66),"stone")
	block(Vector2(t.x-1.36,t.x+1.36),Vector2(FLOOR+.835,FLOOR+.855),Vector2(t.z-.67,t.z+.67),"trim",false,false)
	# Desks along the back, with a screen above each.
	for x: float in [-3.6,0.,3.6]:
		block(Vector2(x-1.5,x+1.5),Vector2(FLOOR+.70,FLOOR+.76),Vector2(15.75,BACK-.2),"wood")
		for side: float in [-1.4,1.4]: block(Vector2(x+side-.04,x+side+.04),Vector2(FLOOR,FLOOR+.70),Vector2(15.85,BACK-.2),"metal")
		block(Vector2(x-1.1,x+1.1),Vector2(FLOOR+1.0,FLOOR+2.1),Vector2(BACK-.27,BACK-.2),"panel",false)
	# The locker's doors stand open on the west wall.
	var l := LOCKER
	block(Vector2(-PORCH+.2,l.x),Vector2(FLOOR,FLOOR+2.3),Vector2(l.z-1.3,l.z-1.22),"panel")
	block(Vector2(-PORCH+.2,l.x),Vector2(FLOOR,FLOOR+2.3),Vector2(l.z+1.22,l.z+1.3),"panel")
	block(Vector2(-PORCH+.2,l.x),Vector2(FLOOR+2.22,FLOOR+2.3),Vector2(l.z-1.22,l.z+1.22),"panel")
	block(Vector2(-PORCH+.2,l.x),Vector2(FLOOR,FLOOR+.14),Vector2(l.z-1.22,l.z+1.22),"panel")
	block(Vector2(-PORCH+.2,-PORCH+.24),Vector2(FLOOR+.14,FLOOR+2.22),Vector2(l.z-1.22,l.z+1.22),"mirror",false)
	block(Vector2(l.x-.02,l.x+.003),Vector2(FLOOR+2.235,FLOOR+2.285),Vector2(l.z-1.2,l.z+1.2),"lamp",false,false)
	# A long seat under the east wall.
	block(Vector2(5.5,PORCH-.2),Vector2(FLOOR+.10,FLOOR+.44),Vector2(9.9,13.6),"cloth")
	block(Vector2(6.12,PORCH-.2),Vector2(FLOOR+.44,FLOOR+.86),Vector2(9.9,13.6),"cloth",false)

# Blocks under the shuttle's skin wherever it hangs lower than her head, a metre at a time.
func _hull(spec: Dictionary) -> void:
	var rows := {}
	for face: Dictionary in RangerCraft.geometry(spec).faces:
		for v: Array in face.vertices:
			var p := SHUTTLE*Vector3(v[0],v[1],v[2])
			if p.y>1.75: continue
			var k := floori(p.z)
			var r: Vector2 = rows.get(k,Vector2(INF,-INF))
			rows[k] = Vector2(minf(r.x,p.x),maxf(r.y,p.x))
	for k: int in rows:
		var r: Vector2 = rows[k]
		block(r,Vector2(0.,1.75),Vector2(k,k+1.),"",true,false)

func height(x: float, z: float) -> float:
	if z<FIRST or absf(x)>PORCH: return 0.
	if z>=LIP: return FLOOR
	return RISE*(1.+floorf((z-FIRST)/DEPTH)) if absf(x)<STAIR else 0.

func support(x: float, z: float) -> float:
	if absf(x)>=STAIR: return height(x,z)
	return clampf((z-FIRST)/DEPTH+.5,0.,STEPS)*RISE

func steep(p: Vector3) -> bool:
	return absf(p.x)<STAIR+.2 and p.z>FIRST-1.1 and p.z<LIP+1.

func plant(at: Vector3, yaw: float) -> Transform3D:
	if absf(at.x)<STAIR+.2: return super(at,yaw)
	at.y = height(at.x,at.z)
	return Transform3D(Basis(Vector3.UP,yaw),at)

func limit(p: Vector3, from: Vector3) -> Vector3:
	return _clear(p,from,BODY)

func landing(p: Vector3, from: Vector3) -> Vector3:
	return _clear(p,from,BOOT)

## Whether she could stand at p: on a floor, inside the rails and clear of everything.
func standable(p: Vector3) -> bool:
	var deck := absf(p.x)<EDGE and p.z>SEA and p.z<FRONT
	var room_ := absf(p.x)<PORCH and p.z>=FRONT and p.z<BACK
	var apron := p.x>=EDGE and p.x<APRON.x and p.z>APRON_SEA and p.z<APRON.y
	return (deck or room_ or apron) and limit(p,p).distance_to(p)<.005

## The two sliding panels where they stand now.
func doors() -> Array[AABB]:
	var out: Array[AABB] = []
	for side: float in [-1.,1.]:
		var x := side*(DOOR*.5+door*(DOOR+.02))
		out.append(AABB(Vector3(x-DOOR*.5,FLOOR+.02,FRONT+.09),Vector3(DOOR,2.36,.035)))
	return out

# Walk from `from` toward p a decimetre at a time and slide along whatever is in the way.
func _clear(p: Vector3, from: Vector3, r: float) -> Vector3:
	var base := height(from.x,from.z)
	var lo := Vector2(minf(p.x,from.x)-r,minf(p.z,from.z)-r)
	var hi := Vector2(maxf(p.x,from.x)+r,maxf(p.z,from.z)+r)
	var near: Array[Rect2] = []
	for b in solids:
		if b.position.x>hi.x or b.end.x<lo.x or b.position.z>hi.y or b.end.z<lo.y: continue
		if b.position.y>base+1.6 or b.end.y<base+.25: continue
		near.append(Rect2(b.position.x,b.position.z,b.size.x,b.size.z))
	if hi.y>FRONT and lo.y<FRONT+.2:
		for b in doors(): near.append(Rect2(b.position.x,b.position.z,b.size.x,b.size.z))
	if near.is_empty(): return p
	var at := Vector2(from.x,from.z)
	var span := Vector2(p.x,p.z)-at
	var n := maxi(1,ceili(span.length()/.1))
	for i in n:
		at += span/n
		for k in 2:
			for box in near: at = _push(at,box,r)
	return Vector3(at.x,p.y,at.y)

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
