extends RefCounted

# A one-storey building in the planning room's manner: stone floor, three walls, a glass
# front with sliding doors, a deep roof. In a Plot whose origin is the middle of its sill.

const Plot := preload("res://sim/expedition/plot.gd")
const Masonry := preload("res://sim/expedition/masonry.gd")
## The ceiling hangs this far under the roof, and its lights stand in slots this wide.
const DROP := .20
const SLOT := .16
## How far the canopy reaches out over the front, and the height of the roof's edge.
const EAVES := 1.9
const FASCIA := .46

## What dress() needs to know of a hall that lay() made.
class Shell:
	var plot: Plot
	var half := 1.
	var deep := 1.
	var high := 3.
	var door := 0.
	var clear: Array = []
	## Where the rows of lights are, from the front.
	var rows: Array = []
	## The middle of the floor: its finish and how far in from the walls it begins.
	var field := "terrazzo"
	var margin := .9

	## The middle of its light, just under the ceiling, and how wide that is across the rows.
	func light() -> Vector3:
		return plot.at(0.,high-DROP-.02,.5*(float(rows[0])+float(rows[-1])))
	func wide() -> float:
		return rows[-1]-rows[0]+1.

## `half` its half-width, `deep` and `high` its size inside, `door` where its door is, `rows` its
## lights and `bright` how much each metre of them gives. `clear` names the walls that are glass too:
## "left" at -u, "right" at +u, "back" behind.
static func lay(p: Plot, half: float, deep: float, high: float, door: float, rows: Array, clear: Array = [], bright := 2.) -> Shell:
	var out := Shell.new()
	out.plot = p
	out.half = half
	out.deep = deep
	out.high = high
	out.door = door
	out.rows = rows
	out.clear = clear
	var u := Vector2(-half,half)
	p.block(u,Vector2(-.5,0.),Vector2(0.,deep),"",false)
	p.block(Vector2(-half-.8,half+.8),Vector2(high,high+.34),Vector2(-EAVES,deep+.4),"roof",false)
	var from := .16
	for w: float in rows+[deep-.2+SLOT*.5]:
		p.block(u,Vector2(high-DROP,high-DROP+.03),Vector2(from,w-SLOT*.5),"suit_ceiling",false)
		from = w+SLOT*.5
	if "back" in clear: _glaze(p,u,high,deep-.07,false,[])
	else: p.block(u,Vector2(0.,high),Vector2(deep-.2,deep),"wall")
	for side: float in [-1.,1.]:
		var x := Vector2(minf(side*half,side*(half-.2)),maxf(side*half,side*(half-.2)))
		if ("left" if side<0. else "right") in clear:
			_glaze(p,Vector2(0.,deep-.2),high,side*(half-.07),true,[])
		else: p.block(x,Vector2(0.,high),Vector2(0.,deep),"wall")
	_glaze(p,Vector2(-half,half),high,.07,false,[door-1.05,door+1.05])
	p.gate(door,.07,1.05)
	p.floor_(u,Vector2(-.3,deep))
	p.room(u,high,Vector2(0.,deep))
	# One light for all the rows: each more would cost what the whole room's furniture does.
	p.on.lamps.append({"at": out.light(), "reach": 8., "long": 2.*half-4., "power": bright*(2.*half-4.)})
	return out

# Panes between mullions along u at depth `at`, or along w at that u, with a gap for a door.
static func _glaze(p: Plot, run: Vector2, high: float, at: float, inward: bool, gap: Array) -> void:
	var put := func(a: Vector2, y: Vector2, b: float, mat: String, solid: bool) -> void:
		var thin := Vector2(at-b,at+b)
		if inward: p.block(thin,y,a,mat,solid,false)
		else: p.block(a,y,thin,mat,solid,false)
	var runs: Array[Vector2] = [run]
	if not gap.is_empty(): runs = [Vector2(run.x,gap[0]),Vector2(gap[1],run.y)]
	for r in runs:
		for a in _mullions(r): put.call(Vector2(a-.03,a+.03),Vector2(0.,high),.07,"court_frame",true)
		put.call(r,Vector2(.12,high),.012,"glass",true)
		put.call(r,Vector2(0.,.12),.06,"court_frame",true)
	put.call(run,Vector2(2.42,2.50),.055,"court_frame",false)

static func _mullions(r: Vector2) -> Array[float]:
	var out: Array[float] = []
	var n := maxi(1,roundi((r.y-r.x)/2.3))
	for i in n+1: out.append(lerpf(r.x+.03,r.y-.03,float(i)/n))
	return out

## What the blocks leave out: the floor's pattern, the slots' lights, the caps on the mullions, the
## roof's edge and the lining under it. None of it can be walked into.
static func dress(s: Shell, out: Masonry) -> void:
	var p := s.plot
	var put := func(u: Vector2, y: Vector2, w: Vector2, mat: String, bevel := .003) -> void: out.box(p.aabb(u,y,w),mat,bevel)
	var h := s.half
	var d := s.deep
	var high := s.high
	# The floor: a dark border let in along the walls, a brass strip, the field.
	var m := s.margin
	for u: Vector2 in [Vector2(-h,-h+m),Vector2(h-m,h)]: put.call(u,Vector2(-.04,0.),Vector2(0.,d),"suit_border",0.)
	for w: Vector2 in [Vector2(0.,m),Vector2(d-m,d)]: put.call(Vector2(-h+m,h-m),Vector2(-.04,0.),w,"suit_border",0.)
	put.call(Vector2(-h+m,h-m),Vector2(-.04,0.),Vector2(m,d-m),s.field,0.)
	for u: float in [-h+m,h-m]: put.call(Vector2(u-.006,u+.006),Vector2(0.,.0012),Vector2(m,d-m),"brass",0.)
	for w: float in [m,d-m]: put.call(Vector2(-h+m,h-m),Vector2(0.,.0012),Vector2(w-.006,w+.006),"brass",0.)
	# A mat well inside the door, and the sill the leaves run in.
	var door := s.door
	put.call(Vector2(door-1.25,door+1.25),Vector2(0.,.004),Vector2(.32,2.22),"court_steel",0.)
	put.call(Vector2(door-1.23,door+1.23),Vector2(.001,.006),Vector2(.34,2.20),"court_mat",0.)
	put.call(Vector2(door-1.05,door+1.05),Vector2(-.02,.003),Vector2(-.02,.16),"court_steel",0.)
	# Slots in the ceiling: cheeks, and a line of light in two lengths.
	var y := high-DROP
	for w: float in s.rows:
		for side: float in [-1.,1.]: put.call(Vector2(-h+.2,h-.2),Vector2(y,y+.13),Vector2(w+side*SLOT*.5-.006,w+side*SLOT*.5+.006),"lining",.0)
		put.call(Vector2(-h+.2,h-.2),Vector2(y+.125,y+.13),Vector2(w-SLOT*.5,w+SLOT*.5),"lining",0.)
		for u: Vector2 in [Vector2(-h+1.6,-.5),Vector2(.5,h-1.6)]: put.call(u,Vector2(y+.075,y+.10),Vector2(w-.035,w+.035),"lamp",.004)
	# The shadow gap round the ceiling, and the bulkhead over the glass.
	put.call(Vector2(-h+.02,h-.02),Vector2(y-.012,high),Vector2(.15,.17),"court_frame",.003)
	# Pressure caps outside the mullions, on their gaskets.
	for r: Vector2 in [Vector2(-h,door-1.05),Vector2(door+1.05,h)]:
		for a in _mullions(r):
			put.call(Vector2(a-.034,a+.034),Vector2(.0,high),Vector2(-.006,.001),"court_gasket",0.)
			put.call(Vector2(a-.027,a+.027),Vector2(.0,high),Vector2(-.026,-.006),"court_frame",.004)
		put.call(r,Vector2(2.435,2.485),Vector2(-.022,-.004),"court_frame",.004)
		put.call(r,Vector2(.0,.10),Vector2(-.020,.012),"court_frame",.004)
	# The doors' gear, and the light over them.
	put.call(Vector2(door-1.05,door+1.05),Vector2(2.37,2.55),Vector2(-.03,.20),"court_frame",.006)
	for side: String in s.clear:
		if side=="back": continue
		var x := -h if side=="left" else h
		var way := -1. if side=="left" else 1.
		for a in _mullions(Vector2(0.,d-.2)):
			put.call(Vector2(minf(x,x+way*.02),maxf(x,x+way*.02)),Vector2(0.,high),Vector2(a-.027,a+.027),"court_frame",.004)
	_outside(s,put,out)

static func _outside(s: Shell, put: Callable, out: Masonry) -> void:
	var p := s.plot
	var h := s.half
	var d := s.deep
	var high := s.high
	# The roof's edge: folded metal in lengths, a coping turned over it, boards under the eaves.
	var e := h+.8
	var top := high+FASCIA
	put.call(Vector2(-e-.03,e+.03),Vector2(high-.04,top),Vector2(-EAVES-.03,-EAVES),"court_flash",.004)
	put.call(Vector2(-e-.03,e+.03),Vector2(high-.04,top),Vector2(d+.4,d+.43),"court_flash",.004)
	for side: float in [-1.,1.]: put.call(Vector2(side*e-.015,side*e+.015),Vector2(high-.04,top),Vector2(-EAVES,d+.4),"court_flash",.004)
	put.call(Vector2(-e-.045,e+.045),Vector2(top,top+.03),Vector2(-EAVES-.045,-EAVES+.16),"court_flash",.006)
	for side: float in [-1.,1.]: put.call(Vector2(side*(e-.05)-.095,side*(e-.05)+.095),Vector2(top,top+.03),Vector2(-EAVES+.16,d+.44),"court_flash",.006)
	var n := roundi(2.*e/3.2)
	for i in range(1,n): put.call(Vector2(-e+2.*e*i/n-.004,-e+2.*e*i/n+.004),Vector2(high-.04,top),Vector2(-EAVES-.034,-EAVES-.028),"court_gasket",0.)
	put.call(Vector2(-e+.01,e-.01),Vector2(high-.022,high-.002),Vector2(-EAVES+.01,-.03),"court_soffit",0.)
	for a in _mullions(Vector2(-h,h)).slice(1,-1):
		var c := p.at(a,high-.024,-1.05)
		out.rod(c,c-Vector3.UP*.006,.075,"court_steel",-1.,18)
		out.rod(c-Vector3.UP*.0055,c-Vector3.UP*.008,.056,"lamp",-1.,18)
	# Solid walls: a plinth, a joint every bay, and a pipe down from the gutter.
	for side: float in [-1.,1.]:
		if ("left" if side<0. else "right") in s.clear: continue
		var x := side*h
		put.call(Vector2(minf(x,x+side*.03),maxf(x,x+side*.03)),Vector2(-.05,.32),Vector2(0.,d),"court_base",.008)
		for w: float in [d*.33,d*.67]: put.call(Vector2(minf(x,x+side*.002),maxf(x,x+side*.002)),Vector2(.32,high),Vector2(w-.007,w+.007),"court_gasket",0.)
		var q := func(y: float, off: float) -> Vector3: return p.at(x+side*off,y,.55)
		out.tube(PackedVector3Array([q.call(high,.10),q.call(.42,.10),q.call(.24,.20)]),.05,"court_flash",12)
		for y: float in [.9,2.2,high-.35]: out.box(p.aabb(Vector2(minf(x,x+side*.10),maxf(x,x+side*.10)),Vector2(y,y+.03),Vector2(.49,.61)),"court_flash",.003)
