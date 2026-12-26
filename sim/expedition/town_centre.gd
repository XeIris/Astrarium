class_name TownCentre
extends TownKit

# The tall end of the city: flats, offices, towers, and what a city has one of. Their near models are model_sources/campus/town_centre.py,
# which builds on the same numbers: a change to a plan or a level here is a change there.

const MODELS := {
	"flats_5": ["_flats",[5],FLATS,32.,14.],
	"flats_7": ["_flats",[7],FLATS,32.,14.],
	"flats_12": ["_point",[12],FLATS,22.,22.],
	"mid_7": ["_precast",[],RIBBON,34.,32.],
	"mid_10": ["_piers",[],RIBBON,34.,32.],
	"mid_14": ["_finned",[],CURTAIN,34.,32.],
	"tower_a": ["_slabs",[],CURTAIN,42.,42.],
	"tower_b": ["_gardens",[],RIBBON,42.,42.],
	"tower_c": ["_facets",[],CURTAIN,42.,42.],
	"tower_d": ["_lens",[],CURTAIN,42.,42.],
	"tower_e": ["_stacked",[],TIMBER,42.,42.],
	"tower_f": ["_crowned",[],CURTAIN,42.,42.],
	"concert": ["_concert",[],CURTAIN,88.,80.],
	"hotel": ["_hotel",[],FLATS,88.,60.],
	"hospital": ["_hospital",[],FLATS,70.,104.],
}

## The towers from the lowest to the tallest, each step a few that take turns.
const TOWERS := [["tower_a"],["tower_b","tower_e"],["tower_c","tower_b","tower_f"],["tower_d","tower_c","tower_d"]]

## What fins and slab edges are made of, and what stands on a roof.
const PALE := Color(.58,.565,.52)
const BRONZE := Color(.17,.100,.052)
const PLANT := Color(.30,.31,.31)
const LAWN := Color(.075,.115,.045)

# ---- shapes that no box has

# A plan's corners in x and z, w by d round (cx,cz), from the front's left end on to its right and so round. Its corners are cut
# off `cut` metres from the end, straight or in `steps`.
static func _plan(w: float, d: float, cx: float, cz: float, cut := 0., steps := 1) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in 4:
		var mid := Vector2(cx+(w*.5-cut)*(1. if k in [1,2] else -1.),cz+(d*.5-cut)*(1. if k<2 else -1.))
		if cut<=0.: out.append(mid)
		else: for i in steps+1: out.append(mid+cut*Vector2.from_angle(PI-(k+float(i)/steps)*PI*.5))
	return out

# Walls over a plan from one height to another, each a wall of its own with its own bays, and a lid. `plan2` is what it has become at
# the top, `tops` how high each corner of that is if not all alike.
static func _shaft(s: Shape, plan: PackedVector2Array, from: float, to: float, of: int, tint := WHITE, top := GRAVEL, top_tint := CONCRETE, plan2 := PackedVector2Array(), tops := PackedFloat32Array(), under := false) -> void:
	var over := plan2 if not plan2.is_empty() else plan
	var n := plan.size()
	var high: Array[Vector3] = []
	for i in n: high.append(Vector3(over[i].x,tops[i] if not tops.is_empty() else to,over[i].y))
	for i in n:
		var j := (i+1)%n
		var a := Vector3(plan[i].x,from,plan[i].y)
		var b := Vector3(plan[j].x,from,plan[j].y)
		var along := b-a if a.distance_squared_to(b)>1e-4 else high[j]-high[i]
		if along.length_squared()<1e-4: continue
		var up := (high[i]+high[j]-a-b)*.5
		var out := Vector3(-along.z,0.,along.x)
		var normal := along.cross(up).normalized()
		s.quad(a,b,high[j],high[i],normal if normal.dot(out)>0. else -normal,of,tint)
	for i in range(1,n-1,2):
		if top>=0: s.quad(high[0],high[i],high[i+1],high[(i+2)%n],Vector3.UP,top,top_tint)
		if under: s.quad(Vector3(plan[0].x,from,plan[0].y),Vector3(plan[i].x,from,plan[i].y),Vector3(plan[i+1].x,from,plan[i+1].y),Vector3(plan[(i+2)%n].x,from,plan[(i+2)%n].y),Vector3.DOWN,PLAIN,tint)

# A tree on a roof or a terrace, from far enough off to be a lump.
static func _tree(s: Shape, x: float, y: float, z: float, r := 1.5, high := 4.) -> void:
	const SIDES := 5
	var tint := Color(.050,.088,.030).lerp(Color(.095,.130,.040),fposmod(x*.37+z*.71,1.))
	for k in SIDES:
		var a := TAU*(k+fposmod(x+z,1.))/SIDES
		var b := a+TAU/SIDES
		var p := Vector3(x+r*cos(a),y+high*.55,z+r*sin(a))
		var q := Vector3(x+r*cos(b),y+high*.55,z+r*sin(b))
		var out := Vector3(cos((a+b)*.5),.75,sin((a+b)*.5)).normalized()
		s.quad(p,q,Vector3(x,y+high,z),Vector3(x,y+high,z),out,PLAIN,tint)
		s.quad(p,q,Vector3(x,y+high*.2,z),Vector3(x,y+high*.2,z),Vector3(out.x,-.6,out.z).normalized(),PLAIN,tint*.7)

# Two boxes across each other, which is what a plan with its corners cut is from far off.
static func _crossed(s: Shape, w: float, d: float, cx: float, cz: float, cut: float, from: float, to: float, of: int) -> void:
	s.mass(_v(cx-w*.5,from,cz-d*.5+cut,w,to-from,d-2.*cut),0.,of)
	s.mass(_v(cx-w*.5+cut,from,cz-d*.5,w-2.*cut,to-from,d),0.,of)

# What stops her at the foot of a plan with its corners cut.
static func _stops(s: Shape, w: float, d: float, cx: float, cz: float, cut: float, high: float) -> void:
	s.solids.append(_v(cx-w*.5,-1.5,cz-d*.5+cut,w,high+1.5,d-2.*cut))
	s.solids.append(_v(cx-w*.5+cut,-1.5,cz-d*.5,w-2.*cut,high+1.5,d))

# A raised bed on a plaza, a bench along it, and its trees.
static func _bed(s: Shape, x: float, z: float, long: float, trees: int) -> void:
	s.bit(_v(x,-.5,z,long,1.02,1.55),STONE)
	s.solids.append(_v(x,-1.5,z,long,2.85,2.05))
	s.mass(_v(x,-1.5,z,long,2.02,1.55))
	for i in trees: _tree(s,x+long*(i+.5)/trees,.4,z+.8,1.5,4.6)

static func _mast(s: Shape, x: float, y: float, z: float, high: float, r := .45) -> void:
	s.drum(Vector3(x,y,z),r,high,PLAIN,Color(.62,.62,.60),r*.3,6,false)
	s.bit(_v(x-.35,y+high,z-.35,.7,.7,.7),Color(.6,.02,.01),BEACON)
	s.mass(_v(x-r*.7,y-2.,z-r*.7,r*1.4,high+2.,r*1.4))
	s.mass(_v(x-.5,y+high-.3,z-.5,1.,1.,1.),0.,BEACON)

# ---- towers. Their curtain walls have floors of 3.9 m from 11 m up over one tall storey, which the shader draws.

# Two slabs of glass either side of a core of concrete, the lower with a garden on it.
static func _slabs(s: Shape) -> void:
	const LOW := 77.3
	const TALL := 104.6
	s.box(_v(-16.,-1.5,-35.,32.,12.5,22.),CURTAIN,WHITE,-1)
	s.box(_v(-3.,-1.5,-34.6,6.,111.5,26.),PLAIN,PALE,PLAIN,PALE,-1,false)
	s.solids.append(_v(-3.,-1.5,-13.5,6.,12.5,4.9))
	for x: float in [-9.5,9.5]: s.solids.append(_v(x-1.4,-1.5,-13.,2.8,4.4,1.4))
	for x: float in [-17.,7.]: _bed(s,x,-3.5,10.,2)
	for row: Array in [[-19.,-37.2,LOW],[3.,-33.2,TALL]]:
		var at := _v(row[0],11.,row[1],16.,row[2]-11.,28.8)
		s.box(at,CURTAIN,WHITE,GRAVEL,LAWN if row[2]==LOW else CONCRETE,-1,false)
		s.hoods.append(at)
		s.mass(_v(row[0],-1.5,row[1],16.,row[2]+1.5,28.8),0.,CURTAIN)
		# Its frame: the edge of its floor and its roof, and a fin at each corner.
		for y: float in [10.2,row[2]-.2]: for z: float in [at.position.z-.5,at.end.z-.3]: s.bit(_v(row[0]-.4,y,z,16.8,1.,.8),PALE)
		for x: float in [row[0]-.4,row[0]+15.6]:
			for z: float in [at.position.z-.7,at.end.z-.3]: s.bit(_v(x,10.2,z,.8,row[2]-7.4,1.),PALE)
			for y: float in [10.2,row[2]-.2]: s.bit(_v(x,y,at.position.z,.8,1.,28.8),PALE)
			s.mass(_v(x-.1,-1.5,at.position.z-.6,1.,row[2]+4.3,.9))
			s.mass(_v(x-.1,-1.5,at.end.z-.3,1.,row[2]+4.3,.9))
		for x: float in [row[0]+1.2,row[0]+14.8]: s.drum(Vector3(x,-1.5,at.end.z-1.6),.55,11.7,PLAIN,PALE,.55,10)
	for p: Vector2 in [Vector2(-16.6,-12.),Vector2(-11.,-11.),Vector2(-6.,-13.),Vector2(-15.,-20.),Vector2(-7.,-22.),Vector2(-16.,-29.),Vector2(-10.,-33.),Vector2(-5.4,-30.)]: _tree(s,p.x,LOW,p.y,1.9,4.6)
	s.box(_v(5.4,TALL,-29.,11.2,3.6,20.),PANEL,PLANT,GRAVEL,CONCRETE,-1,false)
	s.mass(_v(-3.,-1.5,-34.6,6.,111.5,26.))
	_mast(s,0.,110.,-14.,13.)

# Round at its corners and banded in white, with two storeys left out twice for gardens in the sky.
static func _gardens(s: Shape) -> void:
	var y := func(floors: int) -> float: return 5.+3.8*floors
	_shaft(s,_plan(40.,37.,0.,-20.,7.,3),-1.5,y.call(1),RIBBON,WHITE,GRAVEL,LAWN)
	_stops(s,40.,37.,0.,-20.,2.2,8.8)
	_crossed(s,40.,37.,0.,-20.,3.,-1.5,y.call(1),RIBBON)
	_shaft(s,_plan(40.6,37.6,0.,-20.,7.3,3),4.55,5.15,PLAIN,PALE,PLAIN,PALE,PackedVector2Array(),PackedFloat32Array(),true)
	s.solids.append(_v(-1.4,-1.5,-1.5,2.8,4.4,1.4))
	s.bit(_v(-3.,3.62,-3.,6.,.36,3.4),PALE)
	const INNER := 23.
	_shaft(s,_plan(INNER,INNER,0.,-21.,4.,1),y.call(1),y.call(31),RIBBON,WHITE,-1)
	s.mass(_v(-INNER*.5,-1.5,-21.-INNER*.5,INNER,y.call(31)+1.5,INNER),0.,RIBBON)
	s.hoods.append(_v(-15.5,8.8,-36.5,31.,60.,31.))
	for row: Array in [[2,10],[12,21],[23,31]]:
		var from: float = y.call(row[0])
		var to: float = y.call(row[1])
		_shaft(s,_plan(31.,31.,0.,-21.,7.5,4),from,to,RIBBON,WHITE,-1)
		for at: float in [from-.55,to-.1]: _shaft(s,_plan(32.2,32.2,0.,-21.,8.1,4),at,at+.65,PLAIN,PALE,GRAVEL if at>from else PLAIN,LAWN if at>from else PALE,PackedVector2Array(),PackedFloat32Array(),true)
		_crossed(s,31.4,31.4,0.,-21.,3.2,from,to,RIBBON)
	for at: float in [y.call(10),y.call(21)]:
		for k in 8: _tree(s,13.2*cos(TAU*(k+.5)/8.),at+.5,-21.+13.2*sin(TAU*(k+.5)/8.),1.8,5.4)
	for k in 6: _tree(s,-15.+6.*k,y.call(1),-4.6 if k%5>0 else -7.,1.5,4.)
	_shaft(s,_plan(26.,26.,0.,-21.,6.,3),y.call(31),y.call(31)+5.,PANEL,PALE,GRAVEL,CONCRETE)
	_crossed(s,26.,26.,0.,-21.,2.6,y.call(31),y.call(31)+5.,PANEL)
	_mast(s,4.,y.call(31)+5.,-23.,9.)

# A square that is cut at its corners the more the higher it goes, so that it catches the light on eight long facets.
static func _facets(s: Shape) -> void:
	const TOP := 159.2
	const FOOT := 8.8
	var t0 := (FOOT+1.5)/(TOP+1.5)
	var mid := _plan(33.-8.*t0,33.-8.*t0,0.,-20.,3.+6.*t0)
	_shaft(s,_plan(33.,33.,0.,-20.,3.),-1.5,FOOT,CURTAIN,WHITE,-1,WHITE,mid)
	_shaft(s,mid,FOOT,TOP,CURTAIN,WHITE,GRAVEL,CONCRETE,_plan(25.,25.,0.,-20.,9.))
	_stops(s,33.,33.,0.,-20.,1.6,11.)
	s.solids.append(_v(-3.5,-1.5,-3.6,7.,4.4,1.5))
	for x: float in [-1.,1.]:
		s.solids.append(_v(x*9.-.35,-1.5,-3.6,.7,6.9,1.))
		s.solids.append(_v(x*11.3-1.7,-1.5,-2.7,3.4,2.85,1.95))
	s.hoods.append(_v(-15.,11.,-35.,30.,60.,30.))
	# A slab stands out over the doors, and thin edges run up its corners.
	s.bit(_v(-9.,5.4,-3.8,18.,.45,3.4),PALE)
	s.mass(_v(-9.,5.4,-3.8,18.,.45,3.4))
	var low := _plan(33.3,33.3,0.,-20.,3.1)
	var high := _plan(25.3,25.3,0.,-20.,9.1)
	for i in low.size():
		var a := Vector3(low[i].x,-1.5,low[i].y)
		var b := Vector3(high[i].x,TOP+1.4,high[i].y)
		var out := Vector3(a.x,0.,a.z+20.).normalized()
		var side := out.cross(Vector3.UP)*.28
		for k: float in [-1.,1.]: s.quad(a+side*k,b+side*k,b+out*.4,a+out*.4,(out+side.normalized()*k).normalized(),PLAIN,PALE)
	for k in 7:
		var t := float(k)/6.
		var w := 33.-8.*t
		_crossed(s,w,w,0.,-20.,2.+3.6*t,-1.5,TOP*maxf(t,.09),CURTAIN)
	_mast(s,0.,TOP,-20.,27.,1.)

# A lens in plan between two blades, its top cut on the slant.
const LENS := 8
static func _lens_half(x: float) -> float: return 3.4+7.2*(1.-(x/18.)*(x/18.))
static func _lens_top(x: float) -> float: return 171.+8.*x/18.
static func _lens(s: Shape) -> void:
	const Z := -21.
	const DECK := 8.2
	s.box(_v(-20.,-1.5,-39.,40.,DECK+1.5,37.4),SHOP,WHITE,GRAVEL,LAWN)
	s.mass(_v(-20.,-1.5,-39.,40.,DECK+1.5,37.4),0.,SHOP)
	s.solids.append(_v(1.,-1.5,-1.6,2.8,4.4,1.4))
	s.bit(_v(-20.5,3.85,-39.5,41.,.4,39.5),PALE)
	s.bit(_v(-20.3,DECK-.25,-39.3,40.6,.55,38.),PALE)
	s.bit(_v(-19.6,DECK+.32,-38.6,39.2,.02,36.6),LAWN,GRAVEL)
	var plan := PackedVector2Array()
	var tops := PackedFloat32Array()
	for k: float in [1.,-1.]:
		for i in LENS+1:
			var x := (-18.+36.*i/LENS)*k
			plan.append(Vector2(x,Z+k*_lens_half(x)))
			tops.append(_lens_top(x))
	_shaft(s,plan,DECK,0.,CURTAIN,WHITE,GRAVEL,CONCRETE,plan,tops)
	s.hoods.append(_v(-18.,DECK,Z-9.,36.,80.,18.))
	for i in LENS:
		var x := -18.+36.*(i+.5)/LENS
		var d := _lens_half(x)
		s.mass(_v(x-18./LENS,-1.5,Z-d,36./LENS,_lens_top(x)+1.5,2.*d),0.,CURTAIN)
		if i==0: continue
		x = -18.+36.*i/LENS
		d = _lens_half(x)
		for k: float in [Z-d-.45,Z+d-.15]: s.bit(_v(x-.17,DECK,k,.34,_lens_top(x)-DECK+1.2,.6),PALE)
	for x: float in [-18.9,18.]:
		var blade := _v(x,DECK,Z-4.9,.9,_lens_top(x)+4.-DECK,9.8)
		s.bit(blade,PALE)
		s.mass(_v(x,-1.5,Z-4.9,.9,_lens_top(x)+5.5,9.8))
	for k in 9: _tree(s,-17.6+4.4*k,DECK,-5.2 if k in [0,1,7,8] else -4.,1.5,4.2)
	for k in 6: _tree(s,-17.+6.8*k,DECK,-36.,1.7,4.6)
	_mast(s,15.,177.,Z,14.)

# Floors of timber and glass in stacks that stand out over one another, and a garden wherever one steps back.
const STACKS := [[0,3,36.,32.,0.,-20.],[3,8,27.,27.,3.,-18.],[8,13,27.,27.,-3.,-21.5],[13,18,27.,25.5,2.5,-19.],[18,23,24.,24.,-2.,-21.],[23,27,21.,21.,1.5,-19.5]]
static func _stacked(s: Shape) -> void:
	for i in STACKS.size():
		var row: Array = STACKS[i]
		var from: float = -1.5 if i==0 else .2+3.9*row[0]
		var to: float = .2+3.9*row[1]
		var at := _v(row[4]-row[2]*.5,from,row[5]-row[3]*.5,row[2],to-from,row[3])
		s.box(at,TIMBER,WHITE,GRAVEL,LAWN,-1,i==0)
		if i>0: s.hoods.append(at)
		s.mass(at,0.,TIMBER)
		for y: float in ([to-.3] if i==0 else [from-.3,to-.3]): s.bit(_v(at.position.x-.7,y,at.position.z-.7,at.size.x+1.4,.55,at.size.z+1.4),PALE)
		if i==STACKS.size()-1: continue
		# Trees on what the next one leaves free.
		var on: Array = STACKS[i+1]
		var side := signf(row[4]-on[4]) if i>0 else -1.
		var x: float = row[4]+side*(row[2]*.5-1.8)
		for k in 4: _tree(s,x,to+.25,at.position.z+at.size.z*(k+.5)/4.,1.5,4.4)
		if on[5]<row[5] or i==0: for k in 3: _tree(s,row[4]+(k-1)*8.,to+.25,at.end.z-1.4,1.3,3.8)
	s.bit(_v(-18.6,4.1,-4.6,37.2,.35,2.8),PALE)
	for x: float in [-18.,-12.,-6.,6.,12.,18.]: s.solids.append(_v(x-.19,-1.5,-2.36,.38,5.6,.38))
	s.solids.append(_v(-1.4,-1.5,-4.,2.8,4.4,1.4))
	s.box(_v(-3.,105.5,-24.,9.,3.4,9.),PANEL,PLANT,GRAVEL,CONCRETE,-1,false)
	_mast(s,-5.,105.5,-14.,10.,.35)

# Square and slender behind fins that lean in over its roof.
static func _crowned(s: Shape) -> void:
	const W := 25.6
	const TOP := 139.7
	const Z := -20.
	s.box(_v(-9.6,-1.5,Z-9.6,19.2,12.5,19.2),CURTAIN,WHITE,-1)
	var body := _v(-W*.5,11.,Z-W*.5,W,TOP-11.,W)
	s.box(body,CURTAIN,WHITE,GRAVEL,CONCRETE,-1,false)
	s.hoods.append(body)
	s.mass(_v(-W*.5,-1.5,Z-W*.5,W,TOP+1.5,W),0.,CURTAIN)
	for k in 4:
		var out := Vector3.BACK.rotated(Vector3.UP,k*PI*.5)
		var along := Vector3.UP.cross(out)
		for i in 9:
			var a := (-1.+.25*i)*W*.5
			# Every second one comes down to the pavement as a column.
			var foot := Vector3(0.,-1.5 if i%2==0 else 10.6,Z)+along*a+out*(W*.5+.4)
			var over := Vector3(0.,TOP+15.,Z)+along*a*.52+out*(W*.5+.4)*.52
			for j: float in [-1.,1.]: s.quad(foot+along*.2*j-out*.5,foot+along*.2*j+out*.35,Vector3(foot.x,TOP,foot.z)+along*.2*j+out*.35,Vector3(foot.x,TOP,foot.z)+along*.2*j-out*.5,along*j,PLAIN,PALE)
			s.quad(foot-along*.2+out*.35,foot+along*.2+out*.35,Vector3(foot.x,TOP,foot.z)+along*.2+out*.35,Vector3(foot.x,TOP,foot.z)-along*.2+out*.35,out,PLAIN,PALE)
			var knee := Vector3(foot.x,TOP,foot.z)
			var way := (over-knee).normalized()
			var face := along.cross(way)
			for j: float in [-1.,1.]:
				s.quad(knee+along*.2*j-face*.4,knee+along*.2*j+face*.4,over+along*.2*j+face*.4,over+along*.2*j-face*.4,along*j,PLAIN,PALE)
				s.quad(knee-along*.2+face*.4*j,knee+along*.2+face*.4*j,over+along*.2+face*.4*j,over-along*.2+face*.4*j,face*j,PLAIN,PALE)
			if i%2==0 and i<8:
				var half := along.abs()*.34+out.abs()*.5
				s.solids.append(AABB(foot-half,half*2.+Vector3.UP*12.5))
		var ring := Vector3(0.,TOP+14.6,Z)+out*(W*.5+.4)*.52
		s.quad(ring-along*6.9,ring+along*6.9,ring+along*6.9+Vector3.UP*.8,ring-along*6.9+Vector3.UP*.8,out,PLAIN,PALE)
	s.solids.append(_v(-1.4,-1.5,Z+9.6,2.8,4.4,1.4))
	for x: float in [-12.,4.6]: _bed(s,x,-3.8,7.4,1)
	s.box(_v(-8.,TOP,Z-8.,16.,8.,16.),CURTAIN,WHITE,GRAVEL,CONCRETE,-1,false)
	for x: float in [-1.,1.]: for z: float in [-1.,1.]: s.mass(_v(x*(W*.5+.3)-.6,-1.5,Z+z*(W*.5+.3)-.6,1.2,TOP+1.5,1.2))
	for row: Vector2 in [Vector2(22.,5.),Vector2(18.,10.),Vector2(14.4,15.)]: s.mass(_v(-row.x*.5,TOP-1.,Z-row.x*.5,row.x,row.y+1.,row.x),0.,PANEL)
	_mast(s,0.,TOP+8.,Z,17.)

# ---- offices. Their floors are 3.8 m from 5 m up.

# A grid of precast concrete, three windows to a frame, over a walk with columns, and a pavilion on its roof.
static func _precast(s: Shape) -> void:
	const TOP := 24.
	s.box(_v(-15.6,-1.5,-28.,31.2,6.5,25.2),SHOP,WHITE,-1)
	s.solids.append(_v(-7.2,-1.5,-2.85,14.4,6.,.5))
	var body := _v(-16.6,5.,-29.2,33.2,TOP-5.,28.8)
	s.box(body,RIBBON,WHITE,GRAVEL,LAWN,-1,false)
	s.hoods.append(body)
	s.mass(_v(-17.,-1.5,-29.6,34.,TOP+2.1,29.6),0.,RIBBON)
	for k in 6: s.bit(_v(-17.,4.7+3.8*k,-29.6,34.,.6,29.6),WHITE,PAINT)
	for i in 8:
		var x := -16.6+33.2*i/7.
		for z: float in [-29.6,-.45]: s.bit(_v(clampf(x-.3,-17.,16.4),5.,z,.6,TOP-4.4,.45),WHITE,PAINT)
		s.box(_v(clampf(x-.3,-17.,16.4),-1.5,-.65,.6,6.3,.6),PAINT,WHITE,-1)
	for i in range(1,6):
		for x: float in [-17.,16.55]: s.bit(_v(x,5.,-29.5+4.8*i,.45,TOP-4.4,.6),WHITE,PAINT)
	s.box(_v(-12.8,TOP,-25.4,25.6,3.8,19.2),RIBBON,WHITE,GRAVEL,LAWN,-1,false)
	s.bit(_v(-14.6,TOP+3.8,-27.2,29.2,.4,23.4),PALE)
	s.bit(_v(-13.6,TOP+4.2,-26.2,27.2,.03,21.4),LAWN,GRAVEL)
	s.box(_v(-6.,TOP+4.2,-24.,12.,2.6,9.),PANEL,PLANT,GRAVEL,CONCRETE,-1,false)
	s.mass(_v(-14.,TOP,-27.,28.,4.2,23.),0.,RIBBON)
	s.mass(_v(-6.,TOP+4.2,-24.,12.,2.6,9.),0.,PANEL)
	for k in 7: _tree(s,-15.+5.*k,TOP+.6,-2.,1.1,2.6)

# Brick piers with deep windows between, arches at its foot, and its two highest floors standing back from the street.
static func _piers(s: Shape) -> void:
	const STEP := 31.6
	const TOP := 39.2
	s.box(_v(-16.3,-1.5,-29.15,32.6,STEP+1.5,28.8),RIBBON,WHITE,GRAVEL,LAWN,-1,false)
	s.solids.append(_v(-16.65,-1.5,-29.5,33.3,STEP+1.5,29.5))
	s.box(_v(-13.,STEP,-26.95,26.,TOP-STEP,22.4),RIBBON,WHITE,GRAVEL,CONCRETE,-1,false)
	for i in 11:
		var x := -16.3+3.26*i
		for z: float in [-29.5,-.35]: s.bit(_v(clampf(x-.42,-16.65,15.8),-1.5 if i%2==0 or z<-9. else 4.7,z,.84,STEP+(2.3 if i%2==0 or z<-9. else -3.9),.35),WHITE,PAINT)
	for i in range(1,9):
		for x: float in [-16.65,16.3]: s.bit(_v(x,-1.5,-29.57+3.2*i,.35,STEP+2.3,.84),WHITE,PAINT)
	for y: float in [4.55,STEP-.2]: s.bit(_v(-16.9,y,-29.75,33.8,.5,30.),PALE)
	s.bit(_v(-13.4,TOP-.2,-27.35,26.8,.6,23.2),PALE)
	s.box(_v(6.4,TOP,-20.,6.,4.6,8.),PAINT,WHITE,GRAVEL,CONCRETE,-1,false)
	s.drum(Vector3(-5.,TOP+1.6,-17.),2.3,3.6,PLAIN,WOOD,2.3,10,false)
	s.drum(Vector3(-5.,TOP+5.2,-17.),2.6,1.3,PLAIN,DARK,.1,10,false)
	for k in 7: _tree(s,-14.4+4.8*k,STEP+.3,-2.4,1.1,2.8)
	s.mass(_v(-16.6,-1.5,-29.5,33.2,STEP+1.8,29.5),0.,RIBBON)
	s.mass(_v(-13.,-1.5,-26.95,26.,TOP+1.5,22.4),0.,RIBBON)
	s.mass(_v(6.4,TOP,-20.,6.,4.6,8.),0.,PAINT)

# Glass behind bronze fins, round at the corners, over a garden that is open to the street.
static func _finned(s: Shape) -> void:
	const TOP := 53.9
	const Z := -15.7
	s.box(_v(-15.6,-1.5,-30.,31.2,6.5,28.4),SHOP,WHITE,GRAVEL,LAWN)
	s.solids.append(_v(-3.,-1.5,-1.6,2.8,4.4,1.4))
	s.bit(_v(-16.6,4.55,-31.,33.2,.6,31.),PALE)
	s.box(_v(-11.2,5.,-26.9,22.4,6.,22.4),CURTAIN,WHITE,-1,CONCRETE,-1,false)
	var plan := _plan(33.,30.,0.,Z,5.,3)
	_shaft(s,plan,11.,TOP,CURTAIN,WHITE,GRAVEL,CONCRETE,PackedVector2Array(),PackedFloat32Array(),true)
	s.hoods.append(_v(-16.5,11.,Z-15.,33.,TOP-11.,30.))
	for y: float in [10.6,TOP-.3]: _shaft(s,_plan(33.6,30.6,0.,Z,5.3,3),y,y+.6,PLAIN,BRONZE,-1,BRONZE,PackedVector2Array(),PackedFloat32Array(),true)
	for at: Array in _fins(plan):
		var p := Vector3(at[0].x,11.,at[0].y)
		var out := Vector3(at[1].x,0.,at[1].y)
		var side := out.cross(Vector3.UP)*.09
		var up := Vector3.UP*(TOP+3.2-11.)
		for k: float in [-1.,1.]: s.quad(p+side*k,p+side*k+out*.5,p+side*k+out*.5+up,p+side*k+up,side.normalized()*k,PLAIN,BRONZE)
		s.quad(p-side+out*.5,p+side+out*.5,p+side+out*.5+up,p-side+out*.5+up,out,PLAIN,BRONZE)
	for x: float in [-13.4,-4.5,4.5,13.4]: s.drum(Vector3(x,5.,-3.4),.45,6.,PLAIN,PALE,.45,8,false)
	for k in 6: _tree(s,-14.5+5.8*k,5.1,-1.9 if k%2 else -3.,1.5,4.4)
	s.box(_v(-9.,TOP,-23.,18.,2.8,14.),PANEL,PLANT,GRAVEL,CONCRETE,-1,false)
	s.mass(_v(-16.,-1.5,-30.4,32.,6.5,29.4),0.,SHOP)
	s.mass(_v(-11.2,5.,-26.9,22.4,6.,22.4),0.,CURTAIN)
	_crossed(s,33.8,30.8,0.,Z,2.2,11.,TOP+1.6,CURTAIN)

# Where a wall of glass has its fins: at every other mullion of a plan's longer sides and at each corner, with the way they stand out.
static func _fins(plan: PackedVector2Array) -> Array:
	var out := []
	for i in plan.size():
		var a := plan[i]
		var b := plan[(i+1)%plan.size()]
		var bays := maxi(1,int((b-a).length()/1.6+.5))
		var way := (b-a).normalized()
		var n := Vector2(-way.y,way.x)
		var each := 2 if bays>3 else 1
		for k in range(0,bays,each): out.append([a.lerp(b,float(k)/bays),n])
	return out

# ---- flats. Their floors are 3.1 m from 4.2 m up.

const RAIL := Color(.13,.145,.15)

# A slab in two wings either side of its stair, shops at its foot, its balconies changing places from floor to floor.
static func _flats(s: Shape, floors: int) -> void:
	var top := 4.2+3.1*(floors-1)
	for x: float in [-16.,1.6]: s.box(_v(x,-1.5,-14.,14.4,top+1.5,14.),FLATS,WHITE,GRAVEL,LAWN)
	s.box(_v(-1.6,-1.5,-14.2,3.2,top+4.,14.55),PAINT,WHITE)
	for x: float in [-4.6,1.95]: s.solids.append(_v(x,-1.5,.55,2.65,2.85,.6))
	s.bit(_v(-.95,4.4,.33,1.9,top-3.6,.06),Color(.05,.065,.07),GLASS)
	for k in range(1,floors):
		var y := 4.2+3.1*(k-1)
		for side: float in [-1.,1.]:
			for bay: float in ([0.,2.] if k%2 else [1.,3.]):
				var x := side*(14.2-3.6*bay)-1.75
				s.bit(_v(x,y-.18,0.,3.5,.18,1.5),PALE)
				s.bit(_v(x,y+.05,1.42,3.5,1.,.05),RAIL)
				for e: float in [x,x+3.45]: s.bit(_v(e,y+.05,0.,.05,1.,1.45),RAIL)
	for x: float in [-16.,1.6]:
		s.bit(_v(x,3.45,0.,14.4,.22,1.7),DARK)
		s.bit(_v(x-.1,top-.15,-14.1,14.6,.55,14.3),PALE)
		s.bit(_v(x+.2,top+.41,-13.8,14.,.02,13.7),LAWN,GRAVEL)
	# Somewhere to sit on the roof, under a frame with something growing over it.
	for x: float in [4.,11.6]: for z: float in [-10.,-4.]: s.bit(_v(x-.08,top,z-.08,.16,2.7,.16),WOOD)
	for z: float in [-10.6,-9.4,-8.2,-7.,-5.8,-4.6,-3.4]: s.bit(_v(3.4,top+2.7,z,8.8,.16,.1),WOOD)
	for p: Vector2 in [Vector2(-13.6,-3.),Vector2(-8.,-10.6),Vector2(-4.6,-4.),Vector2(14.,-11.6)]: _tree(s,p.x,top+.4,p.y,1.1,2.6)
	s.mass(_v(-16.,-1.5,-14.,32.,top+1.8,14.),0.,FLATS)
	s.mass(_v(-1.6,-1.5,-14.2,3.2,top+4.,14.6),0.,PAINT)

# Flats round a stair: as deep as it is wide, a balcony round each corner and the highest floor standing back.
static func _point(s: Shape, floors: int) -> void:
	const HALF := 10.2
	const Z := -11.
	var top := 4.2+3.1*(floors-2)
	s.box(_v(-HALF,-1.5,Z-HALF,2.*HALF,top+1.5,2.*HALF),FLATS,WHITE,GRAVEL,LAWN)
	for k in range(1,floors):
		var y := 4.2+3.1*(k-1)
		for x: float in [-1.,1.]:
			for z: float in [-1.,1.]:
				var a := Vector2(x*(HALF-3.4),Z+z*HALF)
				var b := Vector2(x*(HALF+1.4),Z+z*(HALF+1.4))
				var c := Vector2(x*HALF,Z+z*(HALF-3.4))
				for row: Array in [[a,b],[Vector2(c.x,c.y),Vector2(b.x,Z+z*HALF)]]:
					var r := Rect2(row[0],Vector2.ZERO).expand(row[1])
					s.bit(_v(r.position.x,y-.18,r.position.y,r.size.x,.18,r.size.y),PALE)
				if k==floors-1: continue
				s.bit(_v(minf(a.x,b.x),y+.05,b.y-(.05 if z>0. else 0.),absf(b.x-a.x),1.,.05),RAIL)
				s.bit(_v(b.x-(.05 if x>0. else 0.),y+.05,minf(b.y,c.y),.05,1.,absf(b.y-c.y)),RAIL)
	s.box(_v(-HALF+1.7,top,Z-HALF+1.7,2.*HALF-3.4,3.1,2.*HALF-3.4),FLATS,WHITE,GRAVEL,LAWN,-1,false)
	for y: float in [top-.15,top+3.]: s.bit(_v(-HALF-.2,y,Z-HALF-.2,2.*HALF+.4,.45,2.*HALF+.4),PALE)
	s.box(_v(-4.,top+3.4,Z-4.,8.,2.6,8.),PANEL,PLANT,GRAVEL,CONCRETE,-1,false)
	s.bit(_v(-3.,3.5,Z+HALF,6.,.25,2.2),PALE)
	for x: float in [-3.,1.7]: s.solids.append(_v(x,-1.5,Z+HALF+.35,1.3,2.85,.6))
	s.mass(_v(-HALF,-1.5,Z-HALF,2.*HALF,top+4.9,2.*HALF),0.,FLATS)
	s.mass(_v(-4.,top+3.4,Z-4.,8.,2.6,8.),0.,PANEL)

# ---- what there is one of

## The concert hall's shells: the middle of the mouth, half its width, how high, and where behind it all of it springs from.
const SHELLS := [[Vector2(-17.5,-27.),16.5,26.,-68.],[Vector2(17.,-23.),20.,32.,-71.],[Vector2(-2.,-10.5),10.5,14.5,-38.]]
const DECK := 4.6
# A point of one: `u` from -1 to 1 round its mouth, `t` from its foot at 0 to its rim at 1.
static func _shell(row: Array, u: float, t: float) -> Vector3:
	var c := sin(u*PI*.5)
	var wide: float = row[1]*sin(t*1.45)/sin(1.45)
	var up: float = row[2]*sin(t*1.25)/sin(1.25)*pow(maxf(1.-pow(absf(c),1.45),0.),.62)
	var mouth: Vector2 = row[0]
	return Vector3(mouth.x+wide*c,DECK+up,lerpf(row[3],mouth.y,t)+row[2]*.17*t*t*up/row[2])

static func _concert(s: Shape) -> void:
	s.box(_v(-38.,-1.5,-72.,76.,DECK+1.1,62.),SHOP,Color(.9,.9,.9),GRAVEL,CONCRETE)
	s.bit(_v(-39.6,DECK-.45,-73.6,79.2,.5,66.8),PALE)
	s.mass(_v(-39.,-1.5,-73.,78.,DECK+1.5,65.),0.,SHOP)
	for i in 10:
		s.solids.append(_v(-38.05+8.4*i,-1.5,-7.95,.5,DECK+1.,.5))
		s.bit(_v(-37.93+8.4*i,-.5,-7.83,.26,DECK+.1,.26),PALE)
	for x: float in [-34.,-20.,10.,24.]: _bed(s,x,-4.6,10.,2)
	for x: float in [-6.4,5.4]: s.box(_v(x,-1.5,-3.96,1.,4.6,.32),PLAIN,DARK)
	s.solids.append(_v(23.1,-1.5,-10.,5.,2.6,.4))
	const RIBS := 14
	const RINGS := 5
	for row: Array in SHELLS:
		for i in RIBS:
			var u := -1.+2.*i/RIBS
			var v := u+2./RIBS
			for j in RINGS:
				var a := _shell(row,u,float(j)/RINGS)
				var b := _shell(row,v,float(j)/RINGS)
				var c := _shell(row,v,float(j+1)/RINGS)
				var d := _shell(row,u,float(j+1)/RINGS)
				var n := (c-a).cross(d-b if j>0 else d-a).normalized()
				var out := (a+c)*.5-Vector3(row[0].x,DECK-3.,((a+c)*.5).z)
				s.quad(a,b,c,d,n if n.dot(out)>0. else -n,PLAIN,PALE*(1.14 if i%2 else 1.02))
				# What is seen under its rim is lined with wood.
				if j==RINGS-1: s.quad(a,b,c,d,n if n.dot(out)<0. else -n,PLAIN,Color(.26,.15,.075))
			var lip := func(w: float) -> Vector3: return _shell(row,w,1.).lerp(Vector3(row[0].x,DECK,row[0].y),.045)
			s.quad(_shell(row,u,1.),_shell(row,v,1.),lip.call(v),lip.call(u),Vector3.BACK,PLAIN,PALE*1.15)
			# The glass stands a little way in.
			var p := _shell(row,u,.90)
			var q := _shell(row,v,.90)
			var z := _shell(row,0.,.90).z-1.2
			s.quad(Vector3(p.x,DECK,z),Vector3(q.x,DECK,z),Vector3(q.x,q.y,z),Vector3(p.x,p.y,z),Vector3.BACK,TIMBER)
		var mid: Vector2 = row[0]
		var w: float = row[1]
		var h: float = row[2]
		var deep: float = mid.y-row[3]
		s.hoods.append(_v(mid.x-w*.8,DECK,row[3]+deep*.3,w*1.6,h*.7,deep*.75))
		for part: Vector3 in [Vector3(1.9,.42,.9),Vector3(1.5,.70,.72),Vector3(.9,.90,.48)]:
			s.mass(_v(mid.x-w*part.x*.5,DECK-1.,mid.y-deep*part.z,w*part.x,h*part.y+1.-h*.1,deep*part.z),h*.1,PLAIN)

# A crescent of rooms with a balcony to each, over a garden with a pool.
static func _hotel_at(x: float, back := 0.) -> Vector2: return Vector2(x,-35.-back+x*x/160.)
static func _hotel(s: Shape) -> void:
	const BASE := 7.3
	const TOP := 60.
	const SEGMENTS := 10
	s.box(_v(-40.,-1.5,-50.5,80.,BASE+1.5,46.5),SHOP,WHITE,GRAVEL,LAWN)
	s.mass(_v(-40.,-1.5,-50.5,80.,BASE+1.5,46.5),0.,SHOP)
	s.bit(_v(-40.5,BASE-.3,-51.,81.,.7,47.5),PALE)
	s.bit(_v(-39.5,BASE+.41,-34.,79.,.02,29.5),LAWN,GRAVEL)
	var front := PackedVector2Array()
	var plan := PackedVector2Array()
	for i in SEGMENTS+1: front.append(_hotel_at(-34.+68.*i/SEGMENTS))
	plan.append_array(front)
	for i in SEGMENTS+1: plan.append(_hotel_at(34.-68.*i/SEGMENTS,15.))
	for i in SEGMENTS:
		var a := front[i]
		var b := front[i+1]
		var c := _hotel_at(b.x,15.)
		var d := _hotel_at(a.x,15.)
		_shaft(s,PackedVector2Array([a,b,c,d]),BASE,TOP,FLATS,WHITE,GRAVEL,LAWN)
		s.hoods.append(_v(a.x,BASE,minf(c.y,d.y),b.x-a.x,TOP-BASE,14.8))
		s.mass(_v(a.x,-1.5,(c.y+d.y)*.5,b.x-a.x,TOP+1.5,15.),0.,FLATS)
		var n := Vector2(a.y-b.y,b.x-a.x).normalized()
		for k in 18:
			var y := BASE+3.1*k
			if k==0: continue
			var p := Vector3(a.x,y,a.y)
			var q := Vector3(b.x,y,b.y)
			var out := Vector3(n.x,0.,n.y)*1.5
			s.quad(p,q,q+out,p+out,Vector3.UP,PLAIN,PALE)
			s.quad(p+Vector3.DOWN*.2,q+Vector3.DOWN*.2,q+out+Vector3.DOWN*.2,p+out+Vector3.DOWN*.2,Vector3.DOWN,PLAIN,PALE)
			s.quad(p+out+Vector3.DOWN*.2,q+out+Vector3.DOWN*.2,q+out,p+out,out.normalized(),PLAIN,PALE)
			if k<17: s.quad(p+out,q+out,q+out+Vector3.UP,p+out+Vector3.UP,out.normalized(),PLAIN,RAIL)
	for x: float in [-34.9,34.]: s.bit(_v(x,BASE,-43.6,.9,TOP+2.-BASE,17.6),PALE)
	# The pool, its deck, and shade for whoever lies beside it.
	s.bit(_v(-27.,BASE+.4,-25.4,36.,.16,16.8),Color(.33,.23,.14))
	s.bit(_v(-24.,BASE+.5,-22.,30.,.1,10.),Color(.045,.27,.32))
	for k in 5: s.drum(Vector3(-23.+7.*k,BASE+2.5,-10.4),1.5,.7,PLAIN,PALE,.1,6,false)
	for p: Vector2 in [Vector2(14.,-10.),Vector2(20.,-15.),Vector2(27.,-9.),Vector2(33.,-14.),Vector2(16.,-22.),Vector2(30.,-20.),Vector2(-33.,-9.),Vector2(-36.,-16.),Vector2(-32.,-22.)]: _tree(s,p.x,BASE+.4,p.y,1.9,4.8)
	s.box(_v(-12.,TOP,-47.,24.,3.6,9.),PANEL,PLANT,GRAVEL,CONCRETE,-1,false)
	s.bit(_v(-9.,4.3,-4.,18.,.5,3.9),PALE)
	s.mass(_v(-9.,4.3,-4.,18.,.5,3.9))
	for x: float in [-8.2,-2.9,2.9,8.2]: s.box(_v(x-.27,-1.5,-1.02,.54,5.8,.54),PLAIN,BRONZE,-1)
	for x: float in [-37.,-26.5,11.,27.]: s.solids.append(_v(x,-1.5,-3.3,7.,2.85,1.))
	s.solids.append(_v(-1.4,-1.5,-4.,2.8,4.4,1.4))

## Lawns before the wards: from where along x and in z, and how long.
const BEDS := [[-31.,-9.,8.6],[-19.2,-9.,8.6],[-31.,-17.4,8.6],[-19.2,-17.4,8.6],[-31.,-25.8,8.6],[-19.2,-25.8,8.6]]
# Wards round a garden, the way in under a roof of wood, and a place for a helicopter on top.
static func _hospital(s: Shape) -> void:
	for row: Array in [[_v(-32.,-2.,-98.,64.,33.5,20.),FLATS],[_v(-32.,-2.,-78.,24.,21.5,46.),FLATS],[_v(-8.,-2.,-60.,40.,10.8,44.),RIBBON]]:
		s.box(row[0],row[1],WHITE,GRAVEL,LAWN)
		s.mass(row[0],0.,row[1])
		var b: AABB = row[0]
		s.bit(_v(b.position.x-.25,b.end.y-.2,b.position.z-.25,b.size.x+.5,.6,b.size.z+.5),PALE)
		s.bit(_v(b.position.x+.3,b.end.y+.41,b.position.z+.3,b.size.x-.6,.02,b.size.z-.6),LAWN,GRAVEL)
	# A shade over each floor's windows.
	for k in range(1,9): s.bit(_v(-7.8,4.2+3.1*k-.6,-78.,39.8,.12,.9),PALE)
	for k in range(1,5): s.bit(_v(-32.,4.2+3.1*k-.6,-32.,24.,.12,.9),PALE)
	s.bit(_v(2.,4.2,-16.,20.,.5,10.),WOOD)
	s.mass(_v(2.,4.2,-16.,20.,.5,10.))
	for x: float in [2.6,21.]: s.box(_v(x,-1.5,-6.6,.4,5.7,.4),PLAIN,CONCRETE,-1)
	# Where ambulances come, and beds of flowers with benches along them.
	s.bit(_v(23.4,3.75,-16.,8.,.42,5.),Color(.44,.045,.03))
	for x: float in [23.8,31.]: s.box(_v(x-.17,-1.5,-11.52,.34,5.25,.34),PLAIN,WHITE,-1)
	for x: float in [4.,15.4]: s.solids.append(_v(x,-1.5,-8.4,4.6,2.85,1.65))
	for row: Array in BEDS:
		var at := _v(row[0],-.5,row[1],row[2],.94,4.6)
		s.bit(at,LAWN)
		s.mass(at)
		s.solids.append(_v(row[0],-1.5,row[1],row[2],2.85,4.6))
		_tree(s,row[0]+2.3,.4,row[1]+2.6,1.8,5.2)
		_tree(s,row[0]+6.4,.4,row[1]+2.,1.4,4.2)
	for p: Vector2 in [Vector2(-3.,-50.),Vector2(4.,-22.),Vector2(12.,-30.),Vector2(24.,-24.),Vector2(27.,-48.),Vector2(10.,-52.)]: _tree(s,p.x,9.2,p.y,1.4,3.4)
	for p: Vector2 in [Vector2(-28.,-70.),Vector2(-14.,-44.),Vector2(-26.,-38.),Vector2(-12.,-62.)]: _tree(s,p.x,19.9,p.y,1.4,3.4)
	# Where a helicopter comes down, on the roof.
	s.drum(Vector3(0.,31.9,-88.),8.,.6,PLAIN,Color(.20,.22,.23),8.,20,false)
	for k: AABB in [_v(-2.2,32.52,-90.6,.9,.03,5.2),_v(1.3,32.52,-90.6,.9,.03,5.2),_v(-1.3,32.52,-88.45,2.6,.03,.9)]: s.bit(k)
	for k: AABB in [_v(-1.,24.,-77.96,2.,6.,.1),_v(-3.,26.,-77.96,6.,2.,.1)]: s.bit(k,Color(.03,.30,.18),LAMP)
