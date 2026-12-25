class_name Gondola
extends RefCounted

# The cable car from Research to the observatory: two cabins, each as large as a room and on two ropes of its own.
# A third rope, which runs, goes round a wheel in each station, up one way and down the other, and a cabin takes hold of
# it to be off, so that as one goes up the other comes down. Both stations and the cabin under way hold the one she
# rides in at the same metres (CAB), as the train's do, so a rider is never moved. The summit's metres have the same
# axes as Research's (Crescent.lift).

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
## roof and the arm it hangs by.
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
	# A belly under the floor, and the arm it hangs by, to the pin.
	put.call(Vector2(-LONG+.25,LONG-.25),Vector2(-.30,-.13),Vector2(-WIDE+.30,WIDE-.30),"works_dark",.05)
	for s: float in [-1.,1.]: put.call(Vector2(-LONG+.1,LONG-.1),Vector2(-.24,-.13),Vector2(s*1.2-.06,s*1.2+.06),"shed_steel",.01)
	for s: float in [-1.,1.]: bar.call([Vector3(s*1.3,HIGH+.30,0.),Vector3(s*.55,HIGH+1.5,0.),Vector3(0.,PIN,0.)],.085,"shed_steel")
	for y: float in [HIGH+1.1,HIGH+2.1]: bar.call([Vector3(-.9+.62*(y-HIGH-.8),y,0.),Vector3(.9-.62*(y-HIGH-.8),y,0.)],.05,"shed_steel")
	put.call(Vector2(-1.5,1.5),Vector2(HIGH+.28,HIGH+.40),Vector2(-.30,.30),"shed_steel",.02)
	out.rod(CAB+Vector3(0.,PIN,-.20),CAB+Vector3(0.,PIN,.20),.11,"court_steel",-1.,16)

## The ropes over a cabin's floor, the pin it hangs from under them, and the haul rope: how far from the middle of the
## other two, and how much lower.
const OVER := HIGH+4.
const PIN := OVER-Crescent.Lift.PIN
const APART := .45
const HAUL := Vector2(.24,.10)

## The carriage, about the pin that it turns on: eight wheels on two ropes, with nothing under either, since that is
## where a tower holds them, and jaws on the third, which runs.
static func carriage(out: RefCounted) -> void:
	var y := Crescent.Lift.PIN
	var put := func(x: Vector2, y_: Vector2, z: Vector2, mat: String, bevel := .012) -> void:
		out.box(AABB(Vector3(x.x,y_.x,z.x),Vector3(x.y-x.x,y_.y-y_.x,z.y-z.x)),mat,bevel)
	put.call(Vector2(-.20,.20),Vector2(-.18,y+.24),Vector2(-.15,.09),"shed_steel",.03)
	for s: float in [-1.,1.]:
		put.call(Vector2(-1.72,1.72),Vector2(y+.10,y+.30),Vector2(s*.27-.035,s*.27+.035),"works_yellow",.02)
		put.call(Vector2(s*.45-.09,s*.45+.09),Vector2(y+.14,y+.28),Vector2(-.27,.27),"works_yellow",.02)
		for x: float in [-1.95,-1.30,1.30,1.95]:
			out.rod(Vector3(x,y+.21,s*APART-.055),Vector3(x,y+.21,s*APART+.055),.165,"works_dark",-1.,18)
			out.rod(Vector3(x,y+.21,s*.31),Vector3(x,y+.21,s*(APART+.075)),.045,"court_steel",-1.,10)
		for x: float in [-1.625,1.625]: put.call(Vector2(x-.44,x+.44),Vector2(y+.13,y+.29),Vector2(s*.345-.016,s*.345+.016),"works_yellow",.006)
	put.call(Vector2(-.42,.42),Vector2(y-HAUL.y-.01,y+.14),Vector2(HAUL.x-.075,HAUL.x+.075),"court_steel",.02)

## The hall is over both ways: its middle, how far its posts stand and its eaves reach from there, and how far it goes
## behind the cabin and beyond it.
const MID := -.5*Crescent.Lift.BESIDE
const BACK := 11.
const FORE := 9.6
const RIDGE := 11.4
const FALL := .36
const EAVE := 8.6
const POSTS := 7.4
## The bay the cabins hang in: how far it goes from the docked one's middle, back to its door and out under the rope at
## the foot and at the top, to either side, and down.
const DOCK := -3.70
const MOUTH: Array[float] = [12.,10.6]
const SIDES := Vector2(-Crescent.Lift.BESIDE-2.15,2.15)
const DEEP := 1.5
## What she stands on over the bay: the docked cabin's floor and the sills at its ends.
const AFLOAT := Rect2(CAB.x-LONG-.12,CAB.z-WIDE,2.*LONG+.24,2.*WIDE)

## The bay on the place's floor.
static func bay(foot: bool) -> Rect2:
	var way := -1. if foot else 1.
	var x := Vector2(CAB.x+way*DOCK,CAB.x+way*MOUTH[0 if foot else 1])
	return Rect2(minf(x.x,x.y),CAB.z+SIDES.x,absf(x.y-x.x),SIDES.y-SIDES.x)

## Boards over all of `r` but the bay.
static func deck(on: Precinct, r: Rect2, foot: bool, mat: String) -> void:
	var hole := bay(foot).intersection(r)
	on.pave(Rect2(r.position,Vector2(r.size.x,hole.position.y-r.position.y)),mat)
	on.pave(Rect2(r.position.x,hole.end.y,r.size.x,r.end.y-hole.end.y),mat)
	for x: Vector2 in [Vector2(r.position.x,hole.position.x),Vector2(hole.end.x,r.end.x)]:
		if x.y-x.x>.01: on.pave(Rect2(x.x,hole.position.y,x.y-x.x,hole.size.y),mat)
	on.hard.append(hole)
	on.pit = hole

## The hall round a docked cabin. She gets in from the court's side at the foot and from the other at the top.
static func station(on: Precinct, foot: bool) -> void:
	lay(on)
	var p := Plot.new(on,CAB,0)
	var way := -1. if foot else 1.
	for t: float in FRAMES:
		for s: float in [-1.,1.]:
			var u := way*t
			var w := MID+s*POSTS
			p.block(Vector2(u-.16,u+.16),Vector2(0.,RIDGE-FALL*POSTS-.1),Vector2(w-.16,w+.16),"court_oak",true,false)
			p.block(Vector2(u-.24,u+.24),Vector2(0.,.34),Vector2(w-.24,w+.24),"court_base",true,false)
	on.shelters.append(AABB(CAB+Vector3(minf(-way*BACK,way*FORE),-.3,MID-EAVE),Vector3(BACK+FORE,RIDGE-FALL*EAVE,2.*EAVE)))
	# The bay: a floor, walls up to the boards, a coping at the edge she steps over and rubber where the cabin comes to rest.
	var r := bay(foot)
	var x := Vector2(r.position.x,r.end.x)
	var z := Vector2(r.position.y,r.end.y)
	var y := Vector2(LEVEL-DEEP-.14,LEVEL-DEEP)
	on.block(x,y,z,"court_base",false,false)
	for e: Vector2 in [Vector2(z.x-.16,z.x),Vector2(z.y,z.y+.16)]: on.block(x,Vector2(y.x,LEVEL-.02),e,"court_base",false,false)
	var door := CAB.x+way*DOCK
	var mouth: float = CAB.x+way*MOUTH[0 if foot else 1]
	on.block(Vector2(minf(door,door-way*.16),maxf(door,door-way*.16)),Vector2(y.x,LEVEL-.02),z,"court_base",false,false)
	on.block(Vector2(minf(door,door-way*.22),maxf(door,door-way*.22)),Vector2(LEVEL-.02,LEVEL+.004),z,"works_yellow",false,false)
	for w: float in [0.,-Crescent.Lift.BESIDE]:
		for s: float in [-1.,1.]: p.block(Vector2(minf(way*DOCK,way*(DOCK+.07)),maxf(way*DOCK,way*(DOCK+.07))),Vector2(-.62,-.20),Vector2(w+s*1.25-.18,w+s*1.25+.18),"court_rubber",false,false)
	# Rails round it, but for the way in. At the foot its end is closed as high as the others, for the cabin is well up by
	# there. At the top the hill falls away from it, and what closes it stands on its floor, under the cabin's path.
	var lo := z.x-.06
	var hi := z.y+.06
	var back := door-way*.08
	if foot: on.block(Vector2(minf(mouth,mouth+way*.16),maxf(mouth,mouth+way*.16)),Vector2(y.x,LEVEL-.02),z,"court_base",false,false)
	var end := mouth+way*(.08 if foot else -.12)
	for w: float in [lo,hi]: on.rail(Vector2(back,w),Vector2(end,w),LEVEL)
	on.rail(Vector2(back,lo),Vector2(back,CAB.z-1.02),LEVEL)
	on.rail(Vector2(back,CAB.z+1.02),Vector2(back,hi),LEVEL)
	on.rail(Vector2(end,z.x+.06 if not foot else lo),Vector2(end,z.y-.06 if not foot else hi),LEVEL if foot else LEVEL-DEEP)
	for t: float in LAMPS:
		for s: float in [-1.,1.]: on.lamps.append({"at": p.at(way*t,LOW-.25,MID+s*ASIDE), "reach": 10., "power": 2.4})
	# Studs to feel before the edge.
	on.block(Vector2(CAB.x-way*4.6-.4,CAB.x-way*4.6+.4),Vector2(LEVEL-.01,LEVEL+.006),Vector2(CAB.z-1.,CAB.z+1.),"court_blister",false,false)

## Its frames, from behind the wheel to the last one out over the bay.
const FRAMES: Array[float] = [-10.3,-3.9,2.5,8.9]
## Lamps hang over the boards on either side of the ways: where along the hall, how far from its middle and how high.
const LAMPS: Array[float] = [-6.1,-.4,5.7]
const ASIDE := 6.35
const LOW := 3.7
## The middle of the wheel, behind the cabin, and how large it is: from one way's haul rope to the other's.
const WHEEL := Vector3(-7.6,OVER-HAUL.y,HAUL.x+MID)
const ROUND := .5*Crescent.Lift.BESIDE

## The hall's timber and roof, the rails that take over from the ropes, and what drives the wheel.
static func hall(out: RefCounted, foot: bool) -> void:
	var way := -1. if foot else 1.
	var line := Crescent.lift()
	var at := func(t: float, y: float, w: float) -> Vector3: return CAB+Vector3(way*t,y,w)
	for t: float in FRAMES:
		for s: float in [-1.,1.]:
			ResearchDress.plank(out,at.call(t,RIDGE-FALL*EAVE-.28,MID+s*EAVE),at.call(t,RIDGE-.28,MID),.22,.42,"court_oak")
			ResearchDress.plank(out,at.call(t,RIDGE-FALL*POSTS-2.2,MID+s*POSTS),at.call(t,RIDGE-FALL*(POSTS-1.9)-.5,MID+s*(POSTS-1.9)),.16,.22,"court_oak")
			# Its ties are high enough for a carriage to go out under them.
			ResearchDress.plank(out,at.call(t,RIDGE-FALL*POSTS-.4,MID+s*POSTS),at.call(t,RIDGE-1.0,MID),.10,.16,"court_steel")
	for s: float in [-1.,1.]:
		ResearchDress.plank(out,at.call(FRAMES[0]-.4,RIDGE-FALL*POSTS-.42,MID+s*POSTS),at.call(FRAMES[-1]+.4,RIDGE-FALL*POSTS-.42,MID+s*POSTS),.20,.34,"court_oak")
		for w: float in [.3,2.3,4.4,6.5,8.3]:
			var y := RIDGE-FALL*w-.02
			ResearchDress.plank(out,at.call(-BACK,y,MID+s*w),at.call(FORE,y,MID+s*w),.12,.18,"court_oak")
		ResearchDress.slope(out,at.call(minf(-BACK*way,FORE*way)*way,RIDGE+.10,MID),at.call(maxf(-BACK*way,FORE*way)*way,RIDGE+.10,MID),Vector3(0.,-FALL,s),EAVE+.1,.10,"shed_roof","room_soffit")
		out.tube(PackedVector3Array([at.call(-BACK,RIDGE-FALL*EAVE-.02,MID+s*(EAVE+.16)),at.call(FORE,RIDGE-FALL*EAVE-.02,MID+s*(EAVE+.16))]),.075,"room_zinc",8)
	for t: float in LAMPS:
		for s: float in [-1.,1.]:
			var it: Vector3 = at.call(t,LOW,MID+s*ASIDE)
			out.rod(it+Vector3.UP*.16,at.call(t,RIDGE-FALL*ASIDE-.1,MID+s*ASIDE),.014,"works_dark",.014,6)
			out.rod(it,it+Vector3.UP*.18,.24,"works_dark",.07,20)
			out.rod(it-Vector3.UP*.035,it+Vector3.UP*.004,.17,"lamp",-1.,16)
	for w: float in [0.,-Crescent.Lift.BESIDE]:
		var haul := PackedVector3Array([at.call(WHEEL.x,OVER-HAUL.y,w+HAUL.x)])
		for s: float in [-1.,1.]:
			var on := PackedVector3Array()
			for k in 17:
				var t := lerpf(-4.6,Crescent.Lift.LEAD+Crescent.Lift.TURN,k/16.)
				on.append(at.call(t,OVER+line.rise(t,foot),w+s*APART))
			out.tube(on,.05,"court_steel",8)
			for k in 16: ResearchDress.plank(out,on[k]-Vector3.UP*.12,on[k+1]-Vector3.UP*.12,.09,.17,"shed_steel")
			# Each is held from outside, clear of the carriage, by the frames.
			for t: float in [-4.2,FRAMES[1],-.7,FRAMES[2],5.7,FRAMES[3]]:
				var q: Vector3 = at.call(t,OVER+line.rise(t,foot)-.14,w+s*APART)
				var top := Vector3(q.x,CAB.y+RIDGE-FALL*absf(w+s*.74-MID)-.2,q.z+s*.29)
				out.rod(q,Vector3(top.x,q.y,top.z),.045,"shed_steel",.045,8)
				out.rod(Vector3(top.x,q.y,top.z),top,.045,"shed_steel",.045,8)
		for k in 17:
			var t := lerpf(-1.,Crescent.Lift.LEAD+Crescent.Lift.TURN,k/16.)
			haul.append(at.call(t,OVER+line.rise(t,foot)-HAUL.y,w+HAUL.x))
		out.tube(haul,.035,"works_dark",6)
		# What steadies a cabin as it comes in.
		for s: float in [-1.,1.]:
			var z: float = w+s*(WIDE+.11)
			out.tube(PackedVector3Array([at.call(DOCK+.2,-.22,z),at.call(4.4,-.22,z),at.call(6.4,-.22,z+s*.10)]),.045,"works_yellow",8)
			for k in 5: out.rod(at.call(DOCK+.6+2.*k,-DEEP,z),at.call(DOCK+.6+2.*k,-.22,z),.035,"shed_steel",.035,8)
	# The rope's way round the wheel, on the side away from the cabin.
	var c: Vector3 = at.call(WHEEL.x,WHEEL.y,WHEEL.z)
	var bend := PackedVector3Array()
	for k in 25: bend.append(c+Vector3(-way*sin(PI*k/24.),0.,cos(PI*k/24.))*ROUND)
	out.tube(bend,.035,"works_dark",6)
	# Its shaft, and the drive over it on two beams between the eaves.
	out.rod(c-Vector3.UP*.42,c+Vector3.UP*1.05,.16,"court_steel",-1.,18)
	for s: float in [-1.,1.]: ResearchDress.plank(out,at.call(WHEEL.x+s*.55,OVER+1.0,MID-POSTS),at.call(WHEEL.x+s*.55,OVER+1.0,MID+POSTS),.20,.36,"shed_steel")
	out.box(AABB(c+Vector3(-.75,1.05,-.75),Vector3(1.5,.55,1.5)),"works_dark",.05)
	out.rod(c+Vector3(0.,1.6,0.),c+Vector3(0.,2.05,0.),.42,"works_yellow",-1.,20)
	out.box(AABB(c+Vector3(-.55,1.12,.8),Vector3(1.1,.62,1.5)),"works_dark",.05)

## The wheel itself, about its middle: a rim with a lined groove, spokes and a hub.
static func wheel(out: RefCounted) -> void:
	var r := ROUND
	for row: Array in [[r-.10,-.075,.055,"works_yellow"],[r-.10,.075,.055,"works_yellow"],[r-.13,0.,.085,"works_dark"],[1.15,0.,.05,"works_yellow"]]:
		var rim := PackedVector3Array()
		for k in 49: rim.append(Vector3(cos(TAU*k/48.)*row[0],row[1],sin(TAU*k/48.)*row[0]))
		out.tube(rim,row[2],row[3],8)
	for k in 8:
		var way := Vector3(cos(TAU*k/8.),0.,sin(TAU*k/8.))
		for y: float in [-.14,.14]: out.rod(way*.30+Vector3.UP*y,way*(r-.14)+Vector3.UP*y*.3,.055,"works_yellow",.045,8)
		# One is marked, so that whoever watches it can count it round.
		if k==0: out.rod(way*1.5+Vector3.UP*.095,way*2.5+Vector3.UP*.06,.075,"court_steel",.066,10)
	out.rod(Vector3.DOWN*.24,Vector3.UP*.24,.36,"works_yellow",-1.,24)
	out.rod(Vector3.DOWN*.30,Vector3.UP*.30,.24,"works_dark",-1.,20)

## A tower between the two ways, clear of the cabins on both. `bend` is the rope over it, as high as a cabin's floor,
## `side` toward the way down, `foot` what it stands in.
static func tower(out: RefCounted, bend: PackedVector3Array, side: Vector3, foot: float) -> void:
	const HALF := Vector2(.42,.80)
	const SPREAD := .075
	var ahead := Vector3(bend[-1].x-bend[0].x,0.,bend[-1].z-bend[0].z).normalized()
	var mid := bend[bend.size()/2]+side*.5*Crescent.Lift.BESIDE
	var neck := mid.y-2.6
	var arm := mid.y+OVER+1.75
	var leg := func(s: float, t: float, y: float) -> Vector3:
		var out_ := SPREAD*maxf(0.,neck-y)
		return Vector3(mid.x,y,mid.z)+side*s*(HALF.x+out_)+ahead*t*(HALF.y+out_)
	var corners := [Vector2(-1.,-1.),Vector2(-1.,1.),Vector2(1.,1.),Vector2(1.,-1.)]
	var rows := [arm]
	var y := arm
	while y>foot+4.:
		# Panels as tall as they are wide, more or less.
		y = maxf(foot,y-clampf(2.4+SPREAD*2.6*maxf(0.,neck-y),2.4,7.5))
		rows.append(y)
	for c: Vector2 in corners:
		out.rod(leg.call(c.x,c.y,foot-1.),leg.call(c.x,c.y,neck),.17,"shed_steel",.13,10)
		out.rod(leg.call(c.x,c.y,neck),leg.call(c.x,c.y,arm),.13,"shed_steel",.12,10)
		out.rod(leg.call(c.x,c.y,foot-3.),leg.call(c.x,c.y,foot+1.4),.75,"court_base",.6,14)
	for i in range(1,rows.size()):
		for k in 4:
			var c: Vector2 = corners[k]
			var d: Vector2 = corners[(k+1)%4]
			out.rod(leg.call(c.x,c.y,rows[i]),leg.call(d.x,d.y,rows[i]),.055,"shed_steel",.055,6)
			if (i+k)%2==0: out.rod(leg.call(c.x,c.y,rows[i]),leg.call(d.x,d.y,rows[i-1]),.05,"shed_steel",.05,6)
			else: out.rod(leg.call(d.x,d.y,rows[i]),leg.call(c.x,c.y,rows[i-1]),.05,"shed_steel",.05,6)
	# Two arms over both ways, tied to a head above them, a grating to stand on between them, and a rail.
	var top := Vector3(mid.x,arm,mid.z)
	var reach := .5*Crescent.Lift.BESIDE+1.15
	var head := top+Vector3.UP*2.3
	for t: float in [-1.,1.]:
		var on := ahead*t*1.2
		ResearchDress.plank(out,top+on-side*reach,top+on+side*reach,.18,.34,"shed_steel")
		out.rod(top+ahead*t*HALF.y,head,.11,"shed_steel",.09,8)
		for s: float in [-1.,1.]:
			out.rod(head,top+on+side*s*(reach-.3),.045,"shed_steel",.045,6)
			out.rod(top+on*1.05+side*s*reach+Vector3.UP*1.2,top+on*1.05+Vector3.UP*1.2,.025,"works_yellow",.025,5)
		for k in 7: out.rod(top+on*1.05+side*reach*(k/3.-1.)+Vector3.UP*.16,top+on*1.05+side*reach*(k/3.-1.)+Vector3.UP*1.2,.02,"works_yellow",.02,5)
	ResearchDress.plank(out,top-side*reach+Vector3.UP*.20,top+side*reach+Vector3.UP*.20,2.0,.05,"works_dark")
	for t: float in [-.2,.2]: out.rod(leg.call(1.,.0,foot)+side*.2+ahead*t,leg.call(1.,0.,arm)+side*.2+ahead*t,.022,"works_yellow",.022,5)
	# What each rope lies in goes with it over the top. It is held from outside, for the carriage and its arm pass between.
	for way: float in [0.,Crescent.Lift.BESIDE]:
		var from := bend.duplicate()
		for k in bend.size(): from[k] += Vector3.UP*OVER+side*way
		for s: float in [-1.,1.]:
			var shoe := PackedVector3Array()
			for q in from: shoe.append(q+side*s*APART-Vector3.UP*.105)
			out.tube(shoe,.07,"works_dark",8)
			for t: float in [-1.,1.]:
				var q := from[from.size()/2+int(t)*2]+side*s*APART-Vector3.UP*.14
				var up := Vector3(q.x,arm,q.z)+side*s*.30
				out.rod(q,q+side*s*.30,.05,"shed_steel",.05,8)
				out.rod(q+side*s*.30,up,.055,"shed_steel",.055,8)
		# Rollers for the rope that runs, from the shoe on that side.
		for k in 3:
			var q := from[1+3*k]-side*HAUL.x-Vector3.UP*(HAUL.y+.035+.13)
			out.rod(q-side*.035,q+side*.035,.13,"court_steel",-1.,14)
			out.rod(q-side*(APART-HAUL.x),q,.025,"shed_steel",.025,6)

## Whether p is on its floor.
static func holds(p: Vector3) -> bool:
	var d := p-CAB
	return absf(d.x)<LONG and absf(d.z)<WIDE and absf(d.y)<1.
