class_name TownCollege
extends TownKit

# Where people learn and find things out: the university, the research town, a school and a clinic. Their near models are model_sources/campus/town_college.py.

const MODELS := {
	"quad": ["_quad",[],COLLEGE,104.,94.],
	"library": ["_library",[],COLLEGE,104.,94.],
	"great_hall": ["_great_hall",[],COLLEGE,104.,94.],
	"union": ["_union",[],TIMBER,104.,94.],
	"lab_a": ["_lab",[3,64.],TIMBER,64.,20.],
	"lab_b": ["_lab",[4,46.],TIMBER,46.,20.],
	"works": ["_shed",[],PANEL,40.,26.],
	"school": ["_school",[],BRICK,70.,60.],
	"clinic": ["_clinic",[],TIMBER,60.,40.],
}

# The near models read the tables below out of this file, so a door or a gable is moved for both at once.

# The tint of its stone, for walls with windows (COLLEGE) and without (PAINT), and the brick of BRICK's.
const STONEWORK := Color(.70,.585,.435)
## What is added to a building's own paint for the same stone without windows, for a hall that is all glass, and for the copper
## and the brick of the bell tower, from far off.
const ASHLAR := 2
const ROOM := 4
const VERDIGRIS := 6
const BRICKWORK := 8
const REDBRICK := Color(.33,.155,.10)
const LEAD := Color(.15,.165,.18)
const DOOR := Color(.10,.062,.036)
## A window that is lit all evening, since what is behind it is one large room.
const HALL_GLASS := Color(.11,.085,.05)

static func _at(x: float, z: float, turn: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,deg_to_rad(turn)),Vector3(x,0.,z))

# A piece of a wall that looks along `to`'s z.
static func _face(s: Shape, to: Transform3D, x0: float, x1: float, y0: float, y1: float, z: float, of: int, tint := WHITE) -> void:
	s.quad(to*Vector3(x0,y0,z),to*Vector3(x1,y0,z),to*Vector3(x1,y1,z),to*Vector3(x0,y1,z),to.basis.z,of,tint)

static func _tri(s: Shape, to: Transform3D, a: Vector2, b: Vector2, c: Vector2, z: float, of: int, tint := WHITE) -> void:
	var top := to*Vector3(c.x,c.y,z)
	s.quad(to*Vector3(a.x,a.y,z),to*Vector3(b.x,b.y,z),top,top,to.basis.z,of,tint)

static func _block(s: Shape, to: Transform3D, box: AABB, of: int, tint := WHITE) -> void:
	# The top of a string course is finer than a pixel from where this one is seen, and would glint there line by line.
	s.box(to*box,of,tint,-1 if box.size.y<.6 and box.size.z<.3 else of if of==PAINT else PLAIN,tint,-1,false)

# A lid from eaves a, b up to c over b and d over a, whichever way it leans.
static func _lean(s: Shape, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, of := ROOF) -> void:
	var n := (b-a).cross(d-a).normalized()
	s.quad(a,b,c,d,n if n.y>0. else -n,of,tint)

## How high the head of an opening is at `u` (0 in its middle, 1 at its sides), of 1: four-centred, a little pointed.
static func _head(u: float) -> float:
	return .86*pow(maxf(1.-pow(u,2.6),0.),.55)+.14*(1.-u)

# A wall with an opening in it whose head is an arch that springs at `spring`. It is open down to `sill`.
static func _arched(s: Shape, to: Transform3D, x0: float, x1: float, y0: float, y1: float, z: float, a: float, b: float, sill: float, spring: float, top: float, of: int, tint := WHITE) -> void:
	_face(s,to,x0,a,y0,y1,z,of,tint)
	_face(s,to,b,x1,y0,y1,z,of,tint)
	if sill>y0: _face(s,to,a,b,y0,sill,z,of,tint)
	const N := 8
	for i in N:
		var p := lerpf(a,b,float(i)/N)
		var q := lerpf(a,b,float(i+1)/N)
		var u := absf(2.*i/N-1.)
		var v := absf(2.*(i+1)/N-1.)
		s.quad(to*Vector3(p,spring+(top-spring)*_head(u),z),to*Vector3(q,spring+(top-spring)*_head(v),z),to*Vector3(q,y1,z),to*Vector3(p,y1,z),to.basis.z,of,tint)

## A college's walls, each: the middle of its foot (x, z), which way it looks, how wide it is, and by its bays where it has doors,
## chimney breasts, buttresses (at a bay's left end) and gabled dormers.
const QUAD := [
	[-22.,-.5,0.,34.,[],[],[3,6],[1,4,7]],
	[22.,-.5,0.,34.,[],[],[3,6],[1,4,7]],
	[51.5,-47.,90.,93.,[],[4,10,13,19],[1,23],[2,7,11,12,16,21]],
	[-51.5,-47.,-90.,93.,[],[4,10,13,19],[1,23],[2,7,11,12,16,21]],
	[0.,-93.5,180.,78.,[],[4,15],[],[2,7,12,17]],
	[-22.,-13.,180.,34.,[2,6],[],[],[1,4,7]],
	[22.,-13.,180.,34.,[2,6],[],[],[1,4,7]],
	[-39.,-47.,90.,68.,[2,8,14],[],[],[2,5,8,11,14]],
	[39.,-47.,-90.,68.,[2,8,14],[],[],[2,5,8,11,14]],
	[0.,-81.,0.,78.,[3,16],[],[],[2,7,12,17]],
]
## The gabled ends of its long wings, and the chimneys on its ridges: x, z, how it is turned.
const QUAD_ENDS := [[-45.25,-.5,0.],[45.25,-.5,0.],[45.25,-93.5,180.],[-45.25,-93.5,180.]]
const QUAD_STACKS := [[-27.7,-6.75,0.],[27.7,-6.75,0.],[-45.25,-30.,90.],[45.25,-30.,90.],[-45.25,-66.,90.],[45.25,-66.,90.],[-21.,-87.25,0.],[21.,-87.25,0.]]
## Creepers: which of its walls, from and to along it, and how high.
const QUAD_GREEN := [[0,-2.,9.,8.6],[7,-20.,-8.5,9.6],[6,-15.,-4.,7.4],[8,13.,24.,8.8],[9,-26.,-20.5,9.]]
## The bays of its cloister that are open to the court.
const QUAD_WAYS := [1,6,11]

# A college: four ranges round a court of grass, a gate in the front one with a tower over it, and a cloister across the back.
static func _quad(s: Shape) -> void:
	const TOP := 10.
	const RIDGE := 16.2
	for row: Array in QUAD:
		var to := _at(row[0],row[1],row[2])
		var w: float = row[3]
		var bay := w/maxf(floorf(w/3.9+.5),1.)
		var mid := func(i: float) -> float: return -w*.5+bay*(i+.5)
		_face(s,to,-w*.5,w*.5,-1.5,TOP,0.,COLLEGE,STONEWORK)
		_face(s,to,-w*.5,w*.5,TOP,TOP+.5,.04,PAINT,STONEWORK)
		for y: float in [4.9,9.8]: _block(s,to,_v(-w*.5,y,0.,w,.17,.09),PAINT,STONEWORK)
		for i: float in row[4]:
			_face(s,to,mid.call(i)-1.,mid.call(i)+1.,.5,4.2,.05,PAINT,STONEWORK)
			_face(s,to,mid.call(i)-.62,mid.call(i)+.62,.5,2.95,.08,PLAIN,DOOR)
			# Its steps. The lowest is no higher than she can step.
			for k in 2: s.solids.append(to*_v(mid.call(i)-1.05,-1.,-.1,2.1,1.51-.17*k,.52+.32*k))
		for i: float in row[5]:
			_block(s,to,_v(mid.call(i)-1.3,-1.5,0.,2.6,10.,.5),PAINT,STONEWORK)
			_block(s,to,_v(mid.call(i)-.8,8.5,-.55,1.6,8.7,.95),BRICK,REDBRICK)
			s.solids.append(to*_v(mid.call(i)-1.3,-1.5,-.2,2.6,10.,.7))
		for i: float in row[6]:
			_block(s,to,_v(-w*.5+bay*i-.35,-1.5,0.,.7,6.1,.5),PAINT,STONEWORK)
			_block(s,to,_v(-w*.5+bay*i-.35,4.6,0.,.7,4.2,.28),PAINT,STONEWORK)
			s.solids.append(to*_v(-w*.5+bay*i-.35,-1.5,-.3,.7,6.,.8))
		for i: float in row[7]:
			var x: float = mid.call(i)
			var peak := to*Transform3D(Basis.IDENTITY,Vector3(x,0.,0.))
			_face(s,peak,-1.5,1.5,TOP,12.85,.06,COLLEGE,STONEWORK)
			_tri(s,peak,Vector2(-1.7,12.85),Vector2(1.7,12.85),Vector2(0.,14.75),.06,PAINT,STONEWORK)
			for k: float in [-1.,1.]:
				s.quad(peak*Vector3(k*1.5,TOP+.2,0.),peak*Vector3(k*1.5,12.7,0.),peak*Vector3(k*1.5,12.7,-2.8),peak*Vector3(k*1.5,12.7,-2.8),peak.basis.x*k,PAINT,STONEWORK)
				_lean(s,peak*Vector3(k*1.6,12.6,.02),peak*Vector3(k*1.6,12.6,-2.72),peak*Vector3(0.,14.45,-4.6),peak*Vector3(0.,14.45,.02),SLATE)
	for row: Array in QUAD_ENDS:
		var to := _at(row[0],row[1],row[2])
		_face(s,to,-6.25,6.25,-1.5,TOP,0.,COLLEGE,STONEWORK)
		_tri(s,to,Vector2(-6.25,TOP),Vector2(6.25,TOP),Vector2(0.,RIDGE+.4),0.,PAINT,STONEWORK)
		_face(s,to,-1.95,1.95,TOP,13.3,.03,COLLEGE,STONEWORK)
		for y: float in [4.9,9.8]: _block(s,to,_v(-6.25,y,0.,12.5,.17,.09),PAINT,STONEWORK)
		for x: float in [-5.9,5.9]:
			_block(s,to,_v(x-.35,-1.5,0.,.7,7.,.5),PAINT,STONEWORK)
			s.solids.append(to*_v(x-.35,-1.5,-.3,.7,7.,.8))
	for row: Array in QUAD_STACKS: _block(s,_at(row[0],row[1],row[2]),_v(-1.,14.6,-.45,2.,4.6,.9),BRICK,REDBRICK)
	for row: Array in QUAD_GREEN:
		var to := _at(QUAD[row[0]][0],QUAD[row[0]][1],QUAD[row[0]][2])
		_tri(s,to,Vector2(row[1],0.),Vector2(row[2],0.),Vector2(lerpf(row[1],row[2],.45),row[3]),.10,PLAIN,GREEN)
	# The roofs, mitred where they meet over the corners.
	for k: float in [-1.,1.]:
		for row: Array in [[51.15,39.35],[39.35,51.15]]:
			_lean(s,Vector3(k*row[0],TOP+.2,-.6),Vector3(k*row[0],TOP+.2,-93.4),Vector3(k*45.25,RIDGE,-93.4),Vector3(k*45.25,RIDGE,-.6),SLATE)
		for z: float in [-.85,-12.65]: _lean(s,Vector3(k*4.9,TOP+.2,z),Vector3(k*39.35,TOP+.2,z),Vector3(k*45.25,RIDGE,-6.75),Vector3(k*4.9,RIDGE,-6.75),SLATE)
	for z: float in [-81.35,-93.15]: _lean(s,Vector3(-39.35,TOP+.2,z),Vector3(39.35,TOP+.2,z),Vector3(45.25,RIDGE,-87.25),Vector3(-45.25,RIDGE,-87.25),SLATE)
	s.slate = true
	for wing: AABB in [_v(-39.,-1.5,-13.,34.,11.9,12.5),_v(5.,-1.5,-13.,34.,11.9,12.5),_v(-39.,-1.5,-93.5,78.,11.9,12.5)]:
		s.solids.append(wing)
		s.mass(wing,5.8,COLLEGE,0,SLATED)
	for x: float in [-51.5,39.]:
		s.solids.append(_v(x,-1.5,-93.5,12.5,11.9,93.))
		s.mass(_v(x,-1.5,-93.5,12.5,11.9,93.),5.8,COLLEGE,0,SLATED,true)
	_gate(s)
	_cloister(s)

# The gate: a tower over a way through that is open from the street to the court.
static func _gate(s: Shape) -> void:
	const TOP := 20.4
	for to: Transform3D in [_at(0.,0.,0.),_at(0.,-13.5,180.)]:
		_arched(s,to,-5.,5.,-1.5,TOP,0.,-2.2,2.2,-1.5,3.2,5.3,PAINT,STONEWORK)
		_face(s,to,-1.7,1.7,13.2,16.4,.05,LAMP,HALL_GLASS)
		for y: float in [6.,12.3,19.6]: _block(s,to,_v(-5.,y,0.,10.,.2,.12),PAINT,STONEWORK)
	for k: float in [-1.,1.]:
		_face(s,_at(k*5.,-6.75,k*90.),-6.75,6.75,9.,TOP,0.,PAINT,STONEWORK)
		_face(s,_at(k*5.,-6.75,k*90.),-1.,1.,17.2,19.2,.04,COLLEGE,STONEWORK)
		_face(s,_at(k*2.6,-6.75,-k*90.),-6.75,6.75,-1.5,5.6,0.,PAINT,Color(.6,.6,.6))
	s.quad(Vector3(-2.7,5.4,0.),Vector3(2.7,5.4,0.),Vector3(2.7,5.4,-13.5),Vector3(-2.7,5.4,-13.5),Vector3.DOWN,PAINT,Color(.5,.5,.5))
	s.quad(Vector3(-5.,TOP,0.),Vector3(5.,TOP,0.),Vector3(5.,TOP,-13.5),Vector3(-5.,TOP,-13.5),Vector3.UP,PLAIN,LEAD)
	s.quad(Vector3(-2.6,.03,0.),Vector3(2.6,.03,0.),Vector3(2.6,.03,-13.5),Vector3(-2.6,.03,-13.5),Vector3.UP,PLAIN,STONE*.8)
	for i in 5:
		for z: float in [-.4,-13.5]: _block(s,Transform3D.IDENTITY,_v(-4.9+2.2*i,TOP,z,1.,1.35,.4),PAINT,STONEWORK)
	for i in 6:
		for x: float in [-5.,4.6]: _block(s,Transform3D.IDENTITY,_v(x,TOP,-1.6-2.1*i,.4,1.35,1.),PAINT,STONEWORK)
	for k: float in [-1.,1.]:
		s.drum(Vector3(k*4.6,-1.5,-.72),1.2,25.,PAINT,STONEWORK,-1.,8,false)
		s.drum(Vector3(k*4.6,23.5,-.72),1.35,3.2,PLAIN,LEAD,.08,8,false)
	s.drum(Vector3(-4.7,-1.5,-13.1),1.25,27.,PAINT,STONEWORK,-1.,8,false)
	s.drum(Vector3(-4.7,25.5,-13.1),1.4,3.4,PLAIN,LEAD,.08,8,false)
	# Its oriel, over the arch.
	_block(s,Transform3D.IDENTITY,_v(-1.75,6.3,-.1,3.5,6.,.95),PAINT,STONEWORK)
	_face(s,_at(0.,.85,0.),-1.35,1.35,7.4,9.,.03,LAMP,HALL_GLASS)
	_face(s,_at(0.,.85,0.),-1.35,1.35,9.6,11.2,.03,LAMP,HALL_GLASS)
	for k: float in [-1.,1.]: s.solids.append(_v(k*4.-1.4,-1.5,-13.5,2.8,22.,13.5))
	for k: float in [-1.,1.]:
		s.solids.append(_v(k*4.-1.8,-1.5,-.95,3.6,8.,1.3))
		s.solids.append(_v(k*4.-1.8,-1.5,-13.6,3.6,8.,.9))
	s.solids.append(_v(-5.9,-1.5,-14.3,2.4,8.,1.4))
	s.hoods.append(_v(-5.,5.4,-13.5,10.,16.,13.6))
	s.mass(_v(-5.,3.,-13.5,10.,18.8,13.6),0.,PAINT,ASHLAR)

static func _cloister(s: Shape) -> void:
	for i in 13:
		var x := -39.+6.*i
		_arched(s,_at(x+3.,-76.8,0.),-3.,3.,-1.5,5.,0.,-2.2,2.2,-1.5 if i in QUAD_WAYS else .5,2.5,4.05,PAINT,STONEWORK)
		if i>0: _block(s,Transform3D.IDENTITY,_v(x-.3,-1.5,-76.8,.6,5.5,.4),PAINT,STONEWORK)
		if i>0: s.solids.append(_v(x-.8,-1.5,-77.25,1.6,6.,.85))
		if i not in QUAD_WAYS: s.solids.append(_v(x+.5,-1.5,-77.25,5.,2.,.45))
	_lean(s,Vector3(-39.,4.75,-76.9),Vector3(39.,4.75,-76.9),Vector3(39.,5.55,-81.),Vector3(-39.,5.55,-81.),SLATE)
	s.quad(Vector3(-39.,.03,-81.),Vector3(39.,.03,-81.),Vector3(39.,.03,-76.4),Vector3(-39.,.03,-76.4),Vector3.UP,PLAIN,STONE*.8)
	s.hoods.append(_v(-39.,4.2,-81.,78.,1.2,4.4))
	# The ways across the court, and what stands where they meet. A box under a path keeps trees from growing there.
	_paths(s,[[-1.4,-76.4,1.4,-13.5],[-37.,-48.2,37.,-45.8],[-39.,-76.4,-37.,-13.],[37.,-76.4,39.,-13.],[-37.,-15.,37.,-13.]])
	s.solids.append(_v(-6.,-1.5,-53.,12.,.5,12.))
	s.box(_v(-.6,-.5,-47.6,1.2,1.9,1.2),PLAIN,STONE,PLAIN,STONE)
	for at: Vector3 in QUAD_SEATS: s.solids.append(_at(at.x,at.z,at.y)*_v(-.95,-.5,-.64,1.9,1.35,.66))
	for p: Vector2 in QUAD_LAMPS: s.solids.append(_v(p.x-.14,-1.,p.y-.14,.28,4.4,.28))

## Where the seats of the court are, y being the way they face, and its lamps.
const QUAD_SEATS := [Vector3(3.4,-45.,-43.6),Vector3(-3.4,45.,-43.6),Vector3(3.4,-135.,-50.4),Vector3(-3.4,135.,-50.4),Vector3(-14.,0.,-14.9),Vector3(14.,0.,-14.9)]
const QUAD_LAMPS := [Vector2(-2.,-24.),Vector2(2.,-34.),Vector2(-2.,-60.),Vector2(2.,-70.)]

## What is lit all evening through a great deal of clear glass.
const ROOM_GLASS := Color(.075,.068,.052)
const GLAZED := Color(.12,.16,.17)

# A flat roof with an edge of its own colour and gravel on top.
static func _eaves(s: Shape, at: AABB, tint: Color) -> void: s.box(at,PLAIN,tint,GRAVEL,CONCRETE,-1,false)

# A planted bed, which stops her as high as what grows in it.
static func _bed(s: Shape, box: AABB) -> void:
	s.box(box,PLAIN,WOOD,PLAIN,GREEN,-1,false)
	s.solids.append(AABB(box.position-Vector3(.1,0.,.1),box.size+Vector3(.2,.5,.2)))

# The library: a reading room under a long glass roof, between two books' worth of stone, behind six columns.
static func _library(s: Shape) -> void:
	for k: float in [-1.,1.]:
		for row: Array in [[k*33.,-16.,0.,26.],[k*46.,-41.,k*90.,50.],[k*33.,-66.,180.,26.]]:
			var to := _at(row[0],row[1],row[2])
			var w: float = row[3]
			var bays := roundi(w/3.9+.001)
			_face(s,to,-w*.5,w*.5,-1.5,18.,0.,COLLEGE,STONEWORK)
			_block(s,to,_v(-w*.5,17.5,0.,w,1.5,.12),PAINT,STONEWORK)
			for y: float in [4.7,17.5]: _block(s,to,_v(-w*.5-.2,y,0.,w+.4,.35,.35),PAINT,STONEWORK)
			for i in bays+1: _block(s,to,_v(clampf(-w*.5+w/bays*i-.4,-w*.5,w*.5-.8),5.,0.,.8,12.5,.2),PAINT,STONEWORK)
		_face(s,_at(k*20.,-41.,-k*90.),-25.,25.,-1.5,18.,0.,PAINT,STONEWORK)
		var x := 20. if k>0. else -46.
		s.quad(Vector3(x,18.,-66.),Vector3(x+26.,18.,-66.),Vector3(x+26.,18.,-16.),Vector3(x,18.,-16.),Vector3.UP,GRAVEL,CONCRETE)
		s.solids.append(_v(x-.2,-1.5,-66.2,26.4,19.5,50.4))
		s.mass(_v(x,-1.5,-66.,26.,20.3,50.),0.,COLLEGE)
		_face(s,_at(k*20.,-41.,k*90.),-21.,21.,18.,23.,0.,CURTAIN)
		_lean(s,Vector3(k*20.4,22.86,-61.9),Vector3(k*20.4,22.86,-20.1),Vector3(0.,30.,-20.1),Vector3(0.,30.,-61.9),GLAZED)
	for to: Transform3D in [_at(0.,-20.,0.),_at(0.,-62.,180.)]:
		_face(s,to,-20.,20.,-1.5,23.,0.,LAMP,ROOM_GLASS)
		_tri(s,to,Vector2(-20.,23.),Vector2(20.,23.),Vector2(0.,30.),0.,LAMP,ROOM_GLASS)
		for i in 9: _face(s,to,-20.+4.95*i,-19.6+4.95*i,0.,23.+7.*(1.-absf(i-4.)/4.),.05,PLAIN,Color(.09,.075,.05))
		for y: float in [6.2,11.8,17.4,22.9]: _face(s,to,-20.,20.,y,y+.35,.06,PLAIN,Color(.09,.075,.05))
	s.solids.append(_v(-20.,-1.5,-62.,40.,24.5,42.))
	s.mass(_v(-20.,-1.5,-62.,40.,24.5,42.),7.,PAINT,ROOM,GLASSED,true)
	s.mass(_v(-20.6,-1.5,-20.,41.2,20.5,3.4),0.,PAINT,ASHLAR)
	# The portico, up four steps.
	for i in 4:
		var step := _v(-21.,-1.,-20.,42.,1.17+.17*i,5.6-.36*i)
		_block(s,Transform3D.IDENTITY,step,PLAIN,STONE*1.2)
		if i>0: s.solids.append(step)
	for i in 6:
		var x := -18.1+7.24*i
		s.drum(Vector3(x,.68,-17.1),.80,15.,PAINT,STONEWORK,.68,14,false)
		_block(s,Transform3D.IDENTITY,_v(x-1.,15.6,-18.1,2.,.8,2.),PAINT,STONEWORK)
		s.solids.append(_v(x-.78,0.,-17.88,1.56,17.,1.56))
	_block(s,Transform3D.IDENTITY,_v(-20.6,16.4,-20.,41.2,2.6,4.1),PAINT,STONEWORK)
	_block(s,Transform3D.IDENTITY,_v(-21.1,19.,-20.,42.2,.5,4.7),PAINT,STONEWORK)
	_block(s,Transform3D.IDENTITY,_v(-2.6,.6,-20.2,5.2,6.6,.7),PAINT,STONEWORK)
	_face(s,_at(0.,-19.5,0.),-1.5,1.5,.6,5.4,.03,PLAIN,Color(.085,.062,.036))
	for x: float in [-9.9,0.,9.9]: s.solids.append(_v(x-2.5,-1.,-20.1,5.,5.,.7))
	s.hoods.append(_v(-21.,16.4,-20.,42.,3.,4.7))

## The sills of the great hall's tall windows, from its west end, at the front and at the back. One is raised for the porch.
const HALL_SILLS := [[4.2,9.6,4.2,4.2,4.2,4.2,4.2,4.2],[4.2,4.2,4.2,4.2,4.2,4.2,4.2,4.2]]

## The paths over its lawn: x and z, from and to.
const HALL_PATHS := [[-32.8,-28.,-30.,0.],[22.6,-94.,25.4,0.],[-30.,-23.4,22.6,-21.],[33.1,-38.,35.9,-21.],[25.4,-23.4,33.1,-21.]]

# What is paved over a lawn. A box under it keeps trees from growing there.
static func _paths(s: Shape, rows: Array) -> void:
	for row: Array in rows:
		var path := _v(row[0],-1.5,row[1],row[2]-row[0],1.53,row[3]-row[1])
		s.quad(Vector3(path.position.x,.03,path.position.z),Vector3(path.end.x,.03,path.position.z),path.end,Vector3(path.position.x,.03,path.end.z),Vector3.UP,PLAIN,STONE*.85)
		s.solids.append(AABB(path.position,Vector3(path.size.x,.5,path.size.z)))

# A tall window under a pointed arch, lit from within after dark.
static func _lancet(s: Shape, to: Transform3D, x: float, half: float, sill: float, top: float, z := .06, tint := HALL_GLASS) -> void:
	var spring := top-half*1.732
	_face(s,to,x-half,x+half,sill,spring,z,LAMP,tint)
	for k: float in [-1.,1.]:
		for i in 3:
			var u := i/3.
			var v := (i+1)/3.
			s.quad(to*Vector3(x+k*half*u,spring,z),to*Vector3(x+k*half*v,spring,z),to*Vector3(x+k*half*v,spring+half*sqrt(4.-(1.+v)**2),z),to*Vector3(x+k*half*u,spring+half*sqrt(4.-(1.+u)**2),z),to.basis.z,LAMP,tint)

# The great hall and the bell tower that the whole of the north sees.
static func _great_hall(s: Shape) -> void:
	const WALL := 17.4
	var hall := _v(-44.,-1.5,-58.,64.,WALL+1.5,26.)
	for back in 2:
		var to := _at(-12.,-58. if back==1 else -32.,180.*back)
		_face(s,to,-32.,32.,-1.5,WALL+.9,0.,PAINT,STONEWORK)
		for y: float in [3.6,WALL]: _block(s,to,_v(-32.,y,0.,64.,.25,.16),PAINT,STONEWORK)
		for i in 8:
			var x := -27.125+7.75*i
			_lancet(s,to,-x if back==1 else x,2.1,HALL_SILLS[back][i],14.8)
		for i in 9:
			var x := -31.+7.75*i
			for row: Array in [[0.,1.6,7.],[6.,1.1,6.],[11.,.6,4.5]]: _block(s,to,_v(x-.6,row[0]-(1.5 if row[0]==0. else 0.),0.,1.2,row[2],row[1]),PAINT,STONEWORK)
			_block(s,to,_v(x-.45,WALL,-.5,.9,2.6,.9),PAINT,STONEWORK)
			s.solids.append(to*_v(x-.6,-1.5,-.3,1.2,15.,1.9))
	s.gable(AABB(hall.position,hall.size),10.6,SLATE,PAINT,STONEWORK,.0)
	s.solids.append(hall)
	s.mass(hall,10.6,PAINT,ASHLAR,SLATED)
	for to: Transform3D in [_at(-44.,-45.,-90.),_at(20.,-45.,90.)]: _face(s,to,-13.,13.,-1.5,WALL,0.,PAINT,STONEWORK)
	_lancet(s,_at(-44.,-45.,-90.),0.,4.6,6.4,21.5)
	_lancet(s,_at(20.,-45.,90.),0.,2.6,15.,23.)
	for x: float in [-44.,20.]:
		for z: float in [-57.4,-32.6]:
			_block(s,Transform3D.IDENTITY,_v(x-.7,-1.5,z-.7,1.4,23.,1.4),PAINT,STONEWORK)
			s.solids.append(_v(x-.95,-1.5,z-.95,1.9,9.,1.9))
	# A lantern of lead astride the ridge.
	s.drum(Vector3(-12.,25.,-45.),1.7,6.4,PAINT,Color(.62,.60,.54),-1.,8,false)
	s.drum(Vector3(-12.,31.4,-45.),2.1,9.4,PLAIN,LEAD,.05,8,false)
	# The porch.
	var porch := _at(-31.375,-28.4,0.)
	_block(s,porch,_v(-3.1,-1.5,-3.6,6.2,7.1,3.6),PAINT,STONEWORK)
	_arched(s,porch,-3.1,3.1,-1.5,5.6,.02,-1.5,1.5,-1.5,2.6,4.4,PAINT,STONEWORK)
	_face(s,porch,-1.5,1.5,-1.,4.2,.01,PLAIN,DOOR)
	_tri(s,porch,Vector2(-3.4,5.6),Vector2(3.4,5.6),Vector2(0.,9.2),.02,PAINT,STONEWORK)
	for k: float in [-1.,1.]: _lean(s,porch*Vector3(k*3.3,5.5,0.),porch*Vector3(k*3.3,5.5,-3.7),porch*Vector3(0.,9.,-3.7),porch*Vector3(0.,9.,0.),SLATE)
	for k: float in [-1.,1.]: s.solids.append(porch*_v(k*2.3-.8,-1.5,-3.6,1.6,8.,3.6))
	s.solids.append(porch*_v(-1.6,-1.5,-1.7,3.2,8.,.55))
	s.mass(porch*_v(-3.1,-1.5,-3.6,6.2,8.2,3.6),0.,PAINT,ASHLAR)
	_tower(s)
	_paths(s,HALL_PATHS)
	# The way through between the two.
	for to: Transform3D in [_at(24.,-44.,0.),_at(24.,-46.4,180.)]: _arched(s,to,-4.,4.,-1.5,8.2,0.,-1.9,1.9,-1.5,3.4,5.4,PAINT,STONEWORK)
	s.quad(Vector3(20.,8.2,-46.4),Vector3(28.,8.2,-46.4),Vector3(28.,8.2,-44.),Vector3(20.,8.2,-44.),Vector3.UP,PLAIN,STONE)
	for i in 4: _block(s,Transform3D.IDENTITY,_v(20.2+2.1*i,8.2,-44.5,1.3,1.1,.5),PAINT,STONEWORK)
	for k: float in [-1.,1.]:
		_face(s,_at(24.+k*1.9,-45.2,-k*90.),-1.2,1.2,-1.5,5.,0.,PAINT,Color(.6,.6,.6))
		s.solids.append(_v(24.+k*2.95-1.05,-1.5,-46.4,2.1,10.,2.4))
	s.hoods.append(_v(20.,5.2,-46.4,8.,4.,2.4))

# Brick, with stone at its foot, its corners and its head: a clock to each side, bells behind open arches, and a spire of copper.
static func _tower(s: Shape) -> void:
	var mid := Vector3(34.5,0.,-45.5)
	for q in 4:
		var to := Transform3D(Basis(Vector3.UP,q*PI*.5),mid)
		_face(s,to,-6.5,6.5,-1.5,7.,6.5,PAINT,STONEWORK)
		for x: float in [-6.5,4.3]: _face(s,to,x,x+2.2,7.,52.,6.5,BRICK,REDBRICK)
		for x: float in [-4.3,0.]: _face(s,to,x,x+4.3,7.,41.,6.15,BRICK,REDBRICK)
		for k: float in [-1.,1.]: s.quad(to*Vector3(k*4.3,7.,6.15),to*Vector3(k*4.3,7.,6.5),to*Vector3(k*4.3,41.,6.5),to*Vector3(k*4.3,41.,6.15),-to.basis.x*k,PLAIN,REDBRICK*.8)
		_face(s,to,-4.3,4.3,41.,52.,6.45,PAINT,STONEWORK)
		for y: float in [7.,24.,41.,51.4]: _block(s,to,_v(-6.7,y,6.,13.4,.5,.75),PAINT,STONEWORK)
		for x: float in [-2.15,2.15]:
			for y: float in [10.,27.]: _lancet(s,to,x,.55,y,y+10.,6.2,DARK)
		# The clock.
		for i in 8:
			var a := TAU*i/8.
			var b := TAU*(i+1)/8.
			var c := Vector3(0.,46.3,6.62)
			s.quad(to*c,to*(c+Vector3(cos(a),sin(a),0.)*2.6),to*(c+Vector3(cos(b),sin(b),0.)*2.6),to*(c+Vector3(cos(b),sin(b),0.)*2.6),to.basis.z,LAMP,Color(.62,.57,.45))
		_face(s,to,-.16,.16,46.1,48.4,6.66,PLAIN,DARK)
		s.quad(to*Vector3(0.,46.1,6.66),to*Vector3(-1.5,47.0,6.66),to*Vector3(-1.5,47.3,6.66),to*Vector3(0.,46.5,6.66),to.basis.z,PLAIN,DARK)
		# The belfry's arches, dark within.
		_face(s,to,-5.4,5.4,51.9,63.,5.4,PAINT,STONEWORK)
		for x: float in [-2.3,2.3]: _lancet(s,to,x,1.35,53.6,60.6,5.46,DARK)
		_block(s,to,_v(-5.7,62.6,5.,11.4,.9,.75),PAINT,STONEWORK)
		s.drum(to*Vector3(5.1,51.9,5.1),.75,14.4,PAINT,STONEWORK,-1.,6,false)
		s.drum(to*Vector3(5.1,66.3,5.1),.85,2.6,PLAIN,STONE*1.2,.04,6,false)
	s.quad(mid+Vector3(-6.5,52.,-6.5),mid+Vector3(6.5,52.,-6.5),mid+Vector3(6.5,52.,6.5),mid+Vector3(-6.5,52.,6.5),Vector3.UP,PLAIN,STONE)
	s.drum(mid+Vector3.UP*63.,4.9,1.6,PLAIN,COPPER,4.3,8,false)
	s.drum(mid+Vector3.UP*64.6,4.3,14.4,PLAIN,COPPER,.10,8,false)
	s.bit(AABB(mid+Vector3(-.07,78.8,-.07),Vector3(.14,3.2,.14)),DARK)
	s.solids.append(_v(28.,-1.5,-52.,13.,53.5,13.))
	s.solids.append(_v(33.,-1.5,-39.2,3.,2.01,.6))
	s.mass(_v(28.,-1.5,-52.,13.,53.5,13.),0.,PAINT,BRICKWORK)
	s.mass(_v(29.1,52.,-50.9,10.8,11.,10.8),0.,PAINT,ASHLAR)
	# From far off a spire is a few steps.
	for i in 8: s.mass(AABB(mid+Vector3(-3.9+.46*i,63.+2.*i,-3.9+.46*i),Vector3(7.8-.92*i,2.,7.8-.92*i)),0.,PAINT,VERDIGRIS)

## The students' union: the way its stair goes up from the deck to the terrace on the roof, [x at its foot, x at its head, z], and how
## far apart the timber posts are.
const UNION_STAIR := [-25.5,-38.6,-19.9]

# The union: two long boxes of timber and glass laid across each other, a cafe under the upper one, a deck, and a terrace on the roof.
static func _union(s: Shape) -> void:
	for row: Array in [[_v(-42.,-1.5,-46.,50.,9.5,26.),TIMBER],[_v(-10.,8.,-52.,48.,7.8,26.),TIMBER],[_v(14.,-1.5,-46.,24.,9.5,18.),SHOP]]:
		s.box(row[0],row[1],WHITE,GRAVEL)
		s.mass(row[0],0.,row[1])
	for x: float in [11.75,21.75,31.75,37.25]:
		s.box(_v(x,-1.5,-26.7,.5,9.5,.5),PLAIN,WOOD,-1)
	_eaves(s,_v(-42.6,8.,-46.6,51.2,.4,27.2),WOOD)
	_eaves(s,_v(-10.7,15.8,-52.7,49.4,.42,27.4),WOOD)
	s.box(_v(-40.,-.6,-20.,46.,1.,10.),PLAIN,WOOD,PLAIN,WOOD)
	s.bit(_v(-2.,16.2,-46.,14.,2.2,8.),Color(.42,.44,.44),PANEL)
	# The stair.
	var foot: float = UNION_STAIR[0]
	var top: float = UNION_STAIR[1]
	var z: float = UNION_STAIR[2]
	_lean(s,Vector3(foot,.4,z),Vector3(foot,.4,z+1.7),Vector3(top,8.4,z+1.7),Vector3(top,8.4,z),WOOD,PLAIN)
	s.quad(Vector3(foot,.4,z+1.7),Vector3(foot-.6,.4,z+1.7),Vector3(top,8.,z+1.7),Vector3(top,8.4,z+1.7),Vector3.BACK,PLAIN,WOOD)
	s.bit(_v(top-1.6,8.1,z,1.6,.3,1.7),WOOD)
	for i in 6: s.solids.append(_v(lerpf(foot,top,(i+1)/6.),-.6,z,(foot-top)/6.,1.+8.*(i+1)/6.,1.7))
	s.solids.append(_v(top-1.6,-.6,z,1.6,9.,1.7))
	for row: Array in UNION_TABLES: s.solids.append(_v(row[0]-.55,-1.,row[1]-.55,1.1,2.1,1.1))
	for box: AABB in UNION_BEDS: _bed(s,box)
	s.hoods.append(_v(8.,8.,-52.,30.,1.,26.))

## Its tables, x and z, those of the cafe first and then those on the deck, and its planted beds.
const UNION_TABLES := [[17.5,-24.6],[21.5,-25.0],[25.5,-24.6],[29.5,-25.0],[33.5,-24.6],[-20.,-15.2],[-15.5,-13.2],[-10.5,-15.4],[-6.,-13.0],[-1.,-15.2],[3.,-13.2],[-31.,-13.2],[-36.,-15.0]]
const UNION_BEDS := [AABB(Vector3(-40.,-.6,-10.9),Vector3(12.,1.55,.9)),AABB(Vector3(-6.,-.6,-10.9),Vector3(12.,1.55,.9))]

## Which way in is the door of a laboratory's front, a bay of its wall, by how wide it is.
const LAB_DOOR := {64.: 21,46.: 15}
## Where its bicycles stand, from its left.
const LAB_RACK := {64.: 5.2,46.: 5.2}
## How many bays its porch has: an odd number, or a post would stand before the door.
const LAB_BAYS := {64.: 11,46.: 7}
## The middles of the beds along the foot of its glass.
const LAB_BEDS := {64.: [-23.3,-11.7,11.6,23.2],46.: [-20.1,-8.7,14.2]}

# Low, of wood and glass, behind a porch as long as it is.
static func _lab(s: Shape, floors: int, wide: float) -> void:
	var top := .2+3.9*floors
	var body := _v(-wide*.5,-3.,-20.,wide,top+3.,17.4)
	s.box(body,TIMBER,WHITE,GRAVEL,CONCRETE,PAINT)
	for k: float in [-1.,1.]: _face(s,_at(k*wide*.5,-11.3,k*90.),-1.5,1.5,-1.,top,.03,TIMBER)
	for x: float in LAB_BEDS[wide]: _bed(s,_v(x-2.1,-1.,-2.6,4.2,1.3,.65))
	s.solids.append(_v(LAB_RACK[wide],-2.,-2.35,3.4,3.2,1.5))
	_eaves(s,_v(-wide*.5-.8,top,-20.8,wide+1.6,.42,20.8),WOOD)
	for i: int in LAB_BAYS[wide]+1: s.box(_v(-wide*.5+(wide-.24)*i/LAB_BAYS[wide],-3.,-.6,.24,top+3.,.24),PLAIN,WOOD,-1)
	s.box(_v(-wide*.24,top+.42,-15.,wide*.4,2.7,7.),PANEL,CONCRETE,GRAVEL,CONCRETE,-1,false)
	for i in 3: s.drum(Vector3(wide*(.22+.05*i),top+.4,-11.),.32,4.2,METAL,Color(.5,.5,.5),-1.,8,false)
	# The door, in the middle bays, under a canopy with the name of the place.
	var bays := roundf(wide/1.5+.001)
	var x := -wide*.5+wide/bays*(float(LAB_DOOR[wide])+.5)
	s.bit(_v(x-3.2,3.3,-2.6,6.4,.35,2.5),Color(.05,.055,.06))
	for k in 2: s.solids.append(_v(x-1.6,-2.,-2.7,3.2,2.2-.17*k,1.+.34*k))
	s.mass(_v(-wide*.5,-3.,-20.4,wide,top+3.4,20.),0.,TIMBER)
	# Its ends are rendered.
	s.mass(_v(-wide*.5-.1,-3.,-20.,wide+.2,top+3.3,17.4),0.,PAINT)

## The left sides of a workshop's three doors, each 5 m wide and high.
const SHED_DOORS := [-15.,-2.5,10.]

# A workshop: ribbed steel under a low roof, three doors that roll up, and a canopy over the yard in front of them.
static func _shed(s: Shape) -> void:
	const STEEL := Color(.42,.44,.44)
	var body := _v(-20.,-3.,-26.,40.,11.,23.6)
	s.box(body,PANEL,STEEL,-1)
	s.gable(body,2.4,Color(.20,.21,.215),PANEL,STEEL,.3)
	for x: float in SHED_DOORS: s.bit(_v(x,0.,-2.4,5.,5.,.08),Color(.16,.19,.20),PANEL)
	_lean(s,Vector3(-20.,5.5,0.),Vector3(20.,5.5,0.),Vector3(20.,6.3,-2.4),Vector3(-20.,6.3,-2.4),Color(.20,.21,.215))
	for i in 6: s.box(_v(-19.95+7.94*i,-3.,-.25,.2,8.5,.2),PLAIN,DARK,-1)
	for x: float in [-10.,0.,10.]: s.bit(_v(x-1.4,10.1,-14.9,2.8,.9,1.4),STEEL,PANEL)
	s.drum(Vector3(15.,9.,-17.5),.45,4.6,METAL,Color(.5,.5,.5),-1.,10,false)
	for box: AABB in SHED_CRATES: s.solids.append(box)
	s.mass(_v(-20.,-3.,-26.,40.,11.,25.6),2.4,PANEL)

## What stands in front of a workshop: its crates and drums, and its bicycles.
const SHED_CRATES := [AABB(Vector3(4.,-1.,-2.35),Vector3(1.3,2.25,1.3)),AABB(Vector3(5.4,-1.,-2.3),Vector3(1.1,1.95,1.1)),AABB(Vector3(-9.3,-1.,-1.9),Vector3(4.6,2.0,1.7))]

## A school's yard: its planted beds, its seats (y is the way they face), its hoop and its climbing frame. The court that the ground is
## painted with lies between, from x -12 to 8 and z -27 to -13.
const SCHOOL_BEDS := [AABB(Vector3(-21.2,-1.,-32.6),Vector3(6.,1.5,1.2)),AABB(Vector3(6.6,-1.,-32.6),Vector3(6.,1.5,1.2)),AABB(Vector3(-20.6,-1.,-9.4),Vector3(1.2,1.5,7.))]
const SCHOOL_SEATS := [Vector3(-13.6,90.,-24.),Vector3(-13.6,90.,-20.),Vector3(-13.6,90.,-16.),Vector3(-8.5,180.,-2.2),Vector3(9.,180.,-2.2)]
const SCHOOL_HOOP := [Vector2(9.7,-20.),Vector2(-12.9,-12.)]
const SCHOOL_FRAME := [AABB(Vector3(16.5,-1.,-10.),Vector3(7.,3.2,3.4))]

## The panels of colour under a school's upper windows.
const SCHOOL_PANELS := ["e0b24c","5f9e98","cf7a55"]

# A school: a house of render under a tiled roof with a clock and a bell on it, a wing of brick to either side, and a yard.
static func _school(s: Shape) -> void:
	var house := _v(-34.,-1.5,-46.,68.,9.3,12.)
	const CREAM := Color(.69,.60,.43)
	s.box(house,BRICK,CREAM,-1)
	for i in range(4,14):
		var x := -34.+3.4*i
		_face(s,Transform3D(Basis.IDENTITY,Vector3(0.,0.,-34.)),x+.61,x+2.79,4.,5.35,.05,PLAIN,Color(SCHOOL_PANELS[i%3] as String).srgb_to_linear())
	s.gable(house,3.8,TILES,PAINT,CREAM,.45)
	s.mass(house,3.8,BRICK)
	for wing: AABB in [_v(-34.,-1.5,-34.,12.,10.4,24.),_v(14.,-1.5,-34.,20.,10.4,20.)]:
		s.box(wing,BRICK,REDBRICK,GRAVEL,CONCRETE)
		_eaves(s,_v(wing.position.x-.12,8.6,wing.position.z,wing.size.x+.24,.42,wing.size.z+.12),WHITE)
		s.mass(wing,0.,BRICK)
	# Its turret: a clock to each side under an open bell stage.
	s.bit(_v(-1.9,9.6,-41.9,3.8,3.9,3.8),WHITE,PAINT)
	for q in 4: _face(s,Transform3D(Basis(Vector3.UP,q*PI*.5),Vector3(0.,0.,-40.)),-.8,.8,11.2,12.8,1.93,LAMP,Color(.62,.57,.45))
	for x: float in [-1.5,1.3]:
		for z: float in [-41.5,-38.7]: s.bit(_v(x,13.5,z,.2,2.2,.2),WHITE)
	s.bit(_v(-1.9,15.6,-41.9,3.8,.2,3.8),WHITE)
	s.hip(_v(-1.9,13.,-41.9,3.8,2.8,3.8),2.6,1.9,COPPER)
	s.mass(_v(-1.9,9.6,-41.9,3.8,6.2,3.8),2.4,PAINT)
	# The way in.
	s.bit(_v(-3.2,3.5,-34.,6.4,.3,2.6),WHITE)
	for x: float in [-2.9,2.7]: s.box(_v(x,-1.5,-31.7,.2,5.,.2),PLAIN,WHITE,-1)
	for k in 2: s.solids.append(_v(-2.3,-2.,-34.1,4.6,2.51-.17*k,1.1+.32*k))
	# The yard's wall, with a gap to come in by, and what stands in the yard.
	for x: float in [-34.,3.2]:
		s.box(_v(x,-1.2,-.6,30.8,2.1,.4),BRICK,REDBRICK,PLAIN,STONE,-1,false)
		s.solids.append(_v(x,-1.2,-.7,30.8,2.8,.6))
	for x: float in [-3.6,3.2]: s.box(_v(x-.1,-1.2,-.7,.6,3.2,.6),BRICK,REDBRICK,PLAIN,STONE)
	for x: float in [-5.8,3.1]: s.solids.append(_v(x,-1.,-.95,2.7,2.5,.3))
	for box: AABB in SCHOOL_BEDS: _bed(s,box)
	for at: Vector3 in SCHOOL_SEATS: s.solids.append(_at(at.x,at.z,at.y)*_v(-.95,-1.,-.66,1.9,1.9,.68))
	s.solids.append(_v(SCHOOL_HOOP[0].x-.15,-1.,SCHOOL_HOOP[0].y-.15,.3,4.6,.3))
	for box: AABB in SCHOOL_FRAME: s.solids.append(box)

## A clinic's planted beds, its seats, and the posts of its canopy.
const CLINIC_BEDS := [AABB(Vector3(-8.6,-1.,-13.4),Vector3(4.6,1.45,1.3)),AABB(Vector3(4.2,-1.,-13.4),Vector3(22.,1.45,1.3)),AABB(Vector3(-8.4,-1.,-5.4),Vector3(1.3,1.45,3.4)),AABB(Vector3(7.4,-1.,-5.4),Vector3(6.,1.45,1.6))]
const CLINIC_SEATS := [Vector3(7.8,0.,-11.2),Vector3(11.2,0.,-11.2)]
const CLINIC_POSTS := [Vector2(-6.,-6.4),Vector2(0.,-6.4),Vector2(6.,-6.4),Vector2(-6.,-10.2),Vector2(6.,-10.2)]

# A clinic: timber and glass, one low wing brought forward, and a canopy to come in under.
static func _clinic(s: Shape) -> void:
	var house := _v(-28.,-1.5,-30.,56.,9.6,16.)
	var wing := _v(-28.,-1.5,-14.,18.,5.8,12.)
	for row: AABB in [house,wing]:
		s.box(row,TIMBER,WHITE,GRAVEL)
		_eaves(s,_v(row.position.x-.7,row.end.y,row.position.z-.7,row.size.x+1.4,.36,row.size.z+1.4),WOOD)
		s.mass(row,.0,TIMBER)
	_eaves(s,_v(-7.,3.5,-14.,14.,.32,8.4),WOOD)
	for p: Vector2 in CLINIC_POSTS: s.box(_v(p.x-.12,-1.5,p.y-.12,.24,5.,.24),PLAIN,WOOD,-1)
	for x: float in [-2.24,2.24]: s.solids.append(_v(x-.07,-1.5,-14.,.14,2.65,1.))
	for k in 2: s.solids.append(_v(-2.3,-2.,-14.1,4.6,2.2-.17*k,1.+.34*k))
	for box: AABB in CLINIC_BEDS: _bed(s,box)
	for at: Vector3 in CLINIC_SEATS: s.solids.append(_at(at.x,at.z,at.y)*_v(-.95,-1.,-.66,1.9,1.9,.68))
	s.bit(_v(17.,4.7,-13.94,2.4,2.4,.1))
	for box: AABB in [_v(17.9,4.95,-13.82,.6,1.9,.05),_v(17.25,5.6,-13.82,1.9,.6,.05)]: s.bit(box,Color(.03,.30,.18),LAMP)
