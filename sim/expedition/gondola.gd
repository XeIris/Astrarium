class_name Gondola
extends RefCounted

# The cable car from Research to the observatory: one cabin, as large as a room, on two ropes. Both its
# stations and the cabin under way hold it at the same metres (CAB), as the train's do, so a rider is
# never moved. The summit's metres have the same axes as Research's (Crescent.lift).

const Plot := preload("res://sim/expedition/plot.gd")
const LEVEL := Crescent.LEVEL
## The middle of the docked cabin's floor.
const CAB := Vector3(-24.,LEVEL,212.)
const LONG := 3.6
const WIDE := 1.9
const HIGH := 2.5
const DOOR := .9

## The cabin's walls and seats: `on` any place that holds it. They are `drawn` once, by the campus, wherever it is.
static func lay(on: Precinct, drawn := false) -> void:
	var p := Plot.new(on,CAB,0)
	# Its floor stands free of the deck round it, and a hair over it.
	p.block(Vector2(-LONG,LONG),Vector2(-.14,.012),Vector2(-WIDE,WIDE),"pine_floor_a",false)
	p.block(Vector2(-LONG,LONG),Vector2(HIGH,HIGH+.10),Vector2(-WIDE,WIDE),"lining",false)
	for side: float in [-1.,1.]:
		var w := Vector2(minf(side*WIDE,side*(WIDE-.08)),maxf(side*WIDE,side*(WIDE-.08)))
		p.block(Vector2(-LONG,LONG),Vector2(0.,.85),w,"works_stage",true,false)
		p.block(Vector2(-LONG,LONG),Vector2(.85,HIGH),Vector2(side*(WIDE-.04)-.01,side*(WIDE-.04)+.01),"glass",true,false)
		p.block(Vector2(-LONG+.5,LONG-.5),Vector2(0.,.40),Vector2(minf(side*(WIDE-.1),side*(WIDE-.55)),maxf(side*(WIDE-.1),side*(WIDE-.55))),"works_dark",true,false)
		# A door at each end: one for Research, one for the summit.
		for s: float in [-1.,1.]:
			var beside := Vector2(minf(s*DOOR,s*WIDE),maxf(s*DOOR,s*WIDE))
			p.block(Vector2(side*LONG-.04,side*LONG+.04),Vector2(0.,.85),beside,"works_stage",true,false)
			p.block(Vector2(side*LONG-.01,side*LONG+.01),Vector2(.85,HIGH),beside,"glass",true,false)
		var gate := p.gate(side*LONG,0.,DOOR,2.2,true)
		gate.kind = "cab"
		p.block(Vector2(side*LONG-.04,side*LONG+.04),Vector2(2.2,HIGH),Vector2(-DOOR,DOOR),"works_stage",false,false)
	p.floor_(Vector2(-LONG+.2,LONG-.2),Vector2(-WIDE+.6,WIDE-.6))
	if drawn: return
	for b in on.blocks: if b.box.get_center().distance_to(CAB)<LONG+3. and AABB(CAB+Vector3(-LONG-.1,-.2,-WIDE-.1),Vector3(2.*LONG+.2,HIGH+.4,2.*WIDE+.2)).encloses(b.box): b.mat = ""

## What else the cabin is made of: the frames of its windows, its seats and rails and lamps, the curve of its
## roof, the arm it hangs by and the carriage on the ropes.
static func dress(out: RefCounted) -> void:
	var put := func(x: Vector2, y: Vector2, z: Vector2, mat: String, bevel := .006) -> void:
		out.box(AABB(CAB+Vector3(x.x,y.x,z.x),Vector3(x.y-x.x,y.y-y.x,z.y-z.x)),mat,bevel)
	var bar := func(points: Array, r: float, mat: String) -> void:
		var line := PackedVector3Array()
		for q: Vector3 in points: line.append(CAB+q)
		out.tube(line,r,mat,10)
	for s: float in [-1.,1.]:
		var wall := func(off: Vector2) -> Vector2: return Vector2(minf(s*(WIDE-off.x),s*(WIDE-off.y)),maxf(s*(WIDE-off.x),s*(WIDE-off.y)))
		# Posts between the panes, a sill to lean on, a head, a skirt outside and a stripe along it.
		for x: float in [-LONG,-1.8,0.,1.8,LONG]: put.call(Vector2(x-.035,x+.035),Vector2(.85,HIGH),wall.call(Vector2(-.012,.085)),"court_frame")
		put.call(Vector2(-LONG,LONG),Vector2(.84,.89),wall.call(Vector2(-.02,.15)),"court_oak",.012)
		put.call(Vector2(-LONG,LONG),Vector2(HIGH-.12,HIGH+.02),wall.call(Vector2(-.02,.10)),"court_frame")
		put.call(Vector2(-LONG-.02,LONG+.02),Vector2(-.18,.05),wall.call(Vector2(-.03,.06)),"works_dark",.02)
		put.call(Vector2(-LONG-.01,LONG+.01),Vector2(.60,.70),wall.call(Vector2(-.004,.02)),"trim",.002)
		# The seat is slats on a box, with a heater's grating in its face.
		put.call(Vector2(-LONG+.9,LONG-.9),Vector2(.09,.25),wall.call(Vector2(.545,.556)),"court_grating",0.)
		for k in 4: put.call(Vector2(-LONG+.5,LONG-.5),Vector2(.40,.44),wall.call(Vector2(.105+.113*k,.205+.113*k)),"court_oak",.006)
		# A rail at hand height along each side and poles by the doors.
		bar.call([Vector3(-LONG+.4,2.05,s*(WIDE-.62)),Vector3(LONG-.4,2.05,s*(WIDE-.62))],.016,"court_steel")
		for x: float in [-LONG+.4,-1.2,1.2,LONG-.4]: bar.call([Vector3(x,HIGH,s*(WIDE-.62)),Vector3(x,2.05,s*(WIDE-.62))],.011,"court_steel")
		for x: float in [-1.,1.]: bar.call([Vector3(x*(LONG-.4),0.,s*(DOOR+.12)),Vector3(x*(LONG-.4),2.05,s*(WIDE-.62))],.016,"works_yellow")
		for x: float in [-2.7,-.9,.9,2.7]: bar.call([Vector3(x-.07,2.05,s*(WIDE-.62)),Vector3(x,1.86,s*(WIDE-.62)),Vector3(x+.07,2.05,s*(WIDE-.62))],.007,"court_rubber")
		put.call(Vector2(-LONG+.5,LONG-.5),Vector2(HIGH-.03,HIGH),Vector2(minf(s*.72,s*.82),maxf(s*.72,s*.82)),"lamp",.004)
		for x: float in [-1.,1.]:
			var end := Vector2(minf(x*(LONG-.05),x*(LONG+.05)),maxf(x*(LONG-.05),x*(LONG+.05)))
			put.call(end,Vector2(0.,HIGH),Vector2(minf(s*(DOOR-.01),s*(DOOR+.07)),maxf(s*(DOOR-.01),s*(DOOR+.07))),"court_frame")
			put.call(end,Vector2(.84,.89),Vector2(minf(s*DOOR,s*WIDE),maxf(s*DOOR,s*WIDE)),"court_frame")
	for x: float in [-1.,1.]:
		put.call(Vector2(minf(x*(LONG-.06),x*(LONG+.06)),maxf(x*(LONG-.06),x*(LONG+.06))),Vector2(2.2,2.27),Vector2(-DOOR,DOOR),"court_frame")
		put.call(Vector2(minf(x*(LONG-.55),x*LONG),maxf(x*(LONG-.55),x*LONG)),Vector2(0.,.006),Vector2(-DOOR,DOOR),"court_blister",0.)
	# The roof is drawn down at its edges.
	var over := PackedVector2Array()
	for k in 13:
		var a := PI*k/12.
		over.append(Vector2(cos(a)*(WIDE+.05),HIGH+.06+.30*pow(sin(a),.6)))
	out.sheet(over,Vector2(-LONG-.06,LONG+.06),"works_stage",.02,Transform3D(Basis(Vector3.UP,PI*.5),CAB))
	for x: float in [-LONG-.04,LONG+.04]:
		var way := Vector3(signf(x),0.,0.)
		out.batch("works_stage").start(Vector3.BACK,CAB)
		for k in 12: out.batch("works_stage").tri(CAB+Vector3(x,HIGH+.04,0.),CAB+Vector3(x,over[k].y,-over[k].x),CAB+Vector3(x,over[k+1].y,-over[k+1].x),way)
	# The arm, and eight wheels in two trucks on the ropes.
	for s: float in [-1.,1.]: bar.call([Vector3(s*1.3,HIGH+.30,0.),Vector3(s*.55,HIGH+1.5,0.),Vector3(0.,HIGH+3.55,0.)],.085,"shed_steel")
	for y: float in [HIGH+1.1,HIGH+2.1]: bar.call([Vector3(-.9+.62*(y-HIGH-.8),y,0.),Vector3(.9-.62*(y-HIGH-.8),y,0.)],.05,"shed_steel")
	put.call(Vector2(-1.5,1.5),Vector2(HIGH+.28,HIGH+.40),Vector2(-.30,.30),"shed_steel",.02)
	put.call(Vector2(-.32,.32),Vector2(HIGH+3.35,HIGH+3.75),Vector2(-.62,.62),"works_yellow",.04)
	for s: float in [-1.,1.]:
		put.call(Vector2(-2.3,2.3),Vector2(HIGH+3.62,HIGH+3.86),Vector2(s*.45-.06,s*.45+.06),"works_yellow",.03)
		for x: float in [-1.95,-1.3,1.3,1.95]: out.rod(CAB+Vector3(x,HIGH+4.18,s*.45-.05),CAB+Vector3(x,HIGH+4.18,s*.45+.05),.17,"works_dark",-1.,16)
		for x: float in [-1.62,1.62]: put.call(Vector2(x-.42,x+.42),Vector2(HIGH+3.86,HIGH+4.12),Vector2(s*.45-.09,s*.45-.06),"works_yellow",.01)

## Metres the hall's roof reaches from the cabin's middle: behind it, and toward where the rope leaves.
const BACK := 11.
const FORE := 4.6
const RIDGE := 11.4
const FALL := .36
const EAVE := 9.4
const POSTS := 8.2

## The hall round a docked cabin. She gets in from the court's side at the foot and from the other at the top.
static func station(on: Precinct, foot: bool) -> void:
	lay(on)
	var p := Plot.new(on,CAB,0)
	var out := -1. if foot else 1.
	for u: float in _frames(out):
		for w: float in [-POSTS,POSTS]:
			p.block(Vector2(u-.16,u+.16),Vector2(0.,RIDGE-FALL*POSTS-.1),Vector2(w-.16,w+.16),"court_oak",true,false)
			p.block(Vector2(u-.24,u+.24),Vector2(0.,.34),Vector2(w-.24,w+.24),"court_base",true,false)
	var u0 := minf(-out*BACK,out*FORE)
	on.shelters.append(AABB(CAB+Vector3(u0,-.3,-EAVE),Vector3(BACK+FORE,RIDGE-FALL*EAVE,2.*EAVE)))
	# Whichever end the rope leaves by has a rail across it.
	for w: Vector2 in [Vector2(-9.,-2.2),Vector2(2.2,9.)]: on.rail(Vector2(CAB.x+out*9.,CAB.z+w.x),Vector2(CAB.x+out*9.,CAB.z+w.y),LEVEL)
	# Yellow studs where the cabin's floor begins.
	on.block(Vector2(CAB.x-out*4.9-.4,CAB.x-out*4.9+.4),Vector2(LEVEL-.01,LEVEL+.006),Vector2(CAB.z-1.6,CAB.z+1.6),"court_blister",false,false)

static func _frames(out: float) -> Array:
	return [-out*(BACK-.7),-out*5.2,out*(FORE-.7)]

## The hall's timber, its roof, and the wheel the rope goes round.
static func hall(out: RefCounted, foot: bool) -> void:
	var way := -1. if foot else 1.
	var at := func(u: float, y: float, w: float) -> Vector3: return CAB+Vector3(u,y,w)
	for u: float in _frames(way):
		for s: float in [-1.,1.]:
			ResearchDress.plank(out,at.call(u,RIDGE-FALL*EAVE-.28,s*EAVE),at.call(u,RIDGE-.28,0.),.22,.42,"court_oak")
			ResearchDress.plank(out,at.call(u,RIDGE-FALL*POSTS-2.2,s*POSTS),at.call(u,RIDGE-FALL*(POSTS-2.1)-.5,s*(POSTS-2.1)),.16,.22,"court_oak")
			ResearchDress.plank(out,at.call(u,7.9,s*POSTS),at.call(u,RIDGE-.7,s*.8),.10,.16,"court_steel")
	var ends := Vector2(minf(-way*BACK,way*FORE),maxf(-way*BACK,way*FORE))
	for s: float in [-1.,1.]:
		for w: float in [.3,2.4,4.6,6.8,9.1]:
			var y := RIDGE-FALL*w-.02
			ResearchDress.plank(out,at.call(ends.x,y,s*w),at.call(ends.y,y,s*w),.12,.18,"court_oak")
		ResearchDress.slope(out,at.call(ends.x,RIDGE+.10,0.),at.call(ends.y,RIDGE+.10,0.),Vector3(0.,-FALL,s),EAVE+.1,.10,"shed_roof","room_soffit")
		out.tube(PackedVector3Array([at.call(ends.x,RIDGE-FALL*EAVE-.02,s*(EAVE+.16)),at.call(ends.y,RIDGE-FALL*EAVE-.02,s*(EAVE+.16))]),.075,"room_zinc",8)
	# The wheel, level under the roof, its drive on a frame between the posts, and the ropes led on to it.
	var c: Vector3 = at.call(-way*7.6,HIGH+4.,-3.1)
	var rim := PackedVector3Array()
	for k in 41: rim.append(c+Vector3(cos(TAU*k/40.),0.,sin(TAU*k/40.))*3.1)
	out.tube(rim,.13,"works_yellow",8)
	for k in 8: out.rod(c,c+Vector3(cos(TAU*k/8.),0.,sin(TAU*k/8.))*3.05,.09,"works_yellow",.07,8)
	out.rod(c-Vector3.UP*.45,c+Vector3.UP*1.0,.34,"shed_steel",-1.,20)
	for s: float in [-1.,1.]: ResearchDress.plank(out,at.call(-way*7.6+s*.55,HIGH+5.1,-POSTS),at.call(-way*7.6+s*.55,HIGH+5.1,POSTS),.20,.36,"shed_steel")
	out.box(AABB(at.call(-way*7.6-.7,HIGH+5.3,-3.9),Vector3(1.4,.9,1.6)),"works_dark",.05)
	for w: float in [-.45,.45,-6.2]: out.rod(at.call(-way*7.6,HIGH+4.,w if w!=.45 else .0),at.call(0.,HIGH+4.,w),.035,"works_dark",-1.,6)

## Whether p is on its floor.
static func holds(p: Vector3) -> bool:
	var d := p-CAB
	return absf(d.x)<LONG and absf(d.z)<WIDE and absf(d.y)<1.
