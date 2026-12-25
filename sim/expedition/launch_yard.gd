class_name LaunchYard
extends RefCounted

# Out of doors at Launch: the rocket garden behind the two halls and the passage to it, and the car park by
# the island road with the bus stop. lay() gives LaunchPark what stops her, dress() draws what does not.

const LEVEL := Crescent.LEVEL
const GARDEN := Rect2(62.,60.,78.,74.)
## Between launch control and the suit-up hall.
const PASSAGE := Rect2(101.,133.,6.,35.)
## Where cars are, with the walk beside them; and what is levelled for it all.
const CARS := Rect2(28.7,120.4,26.5,60.2)
## And the pads' road, so that wheels find it where it is drawn.
const HARD: Array[Rect2] = [GARDEN,PASSAGE,CARS,Rect2(-360.,180.6,420.,6.8)]
const ISLE := Crescent.ROAD_FROM.x
const EDGE := 3.7
const AISLE := Vector2(39.8,46.2)
const LINK := Vector2(120.4,126.8)
const ROWS := Vector2(126.8,172.8)
const ACROSS := Vector2(148.8,152.)
const BAY := Vector2(5.,2.6)
const ROAD := Vector2(180.6,187.4)

const PATHS: Array[Rect2] = [Rect2(101.5,100.,5.,20.),Rect2(101.5,67.,5.,17.),Rect2(69.,90.2,27.,3.6),Rect2(112.,90.2,21.,3.6),
	Rect2(66.,64.,70.,3.),Rect2(66.,67.,3.,56.),Rect2(133.,67.,3.,56.),Rect2(66.,123.,28.,3.),Rect2(114.,123.,22.,3.)]
const PLAZAS: Array[Rect2] = [Rect2(96.,84.,16.,16.),Rect2(94.,120.,20.,13.)]

## What is shown: the middle of its plinth, how big that is (x, z, high), and where its sign stands, facing
## south toward +z or north. `box` is what stops her, from the top of the plinth.
const SHOWN := {
	"redstone": {"at": Vector3(104.,0.,92.), "plinth": Vector3(4.6,4.6,.5), "sign": Vector2(104.,95.3), "south": true, "box": AABB(Vector3(-1.6,0.,-1.6),Vector3(3.2,2.4,3.2))},
	"falcon1": {"at": Vector3(115.5,0.,84.2), "plinth": Vector3(3.2,3.2,.5), "sign": Vector2(115.5,88.7), "south": true, "box": AABB(Vector3(-.90,0.,-.90),Vector3(1.84,8.,1.8))},
	"electron": {"at": Vector3(122.,0.,84.2), "plinth": Vector3(2.8,2.8,.5), "sign": Vector2(122.,88.7), "south": true, "box": AABB(Vector3(-.66,0.,-.66),Vector3(1.32,8.,1.32))},
	"goddard": {"at": Vector3(128.2,0.,85.4), "plinth": Vector3(2.4,2.4,.3), "sign": Vector2(128.2,88.7), "south": true, "box": AABB(Vector3(-.72,0.,-.74),Vector3(1.44,2.1,1.48))},
	"f1": {"at": Vector3(115.4,0.,98.6), "plinth": Vector3(4.8,4.8,.4), "sign": Vector2(115.4,95.4), "south": false, "box": AABB(Vector3(-1.80,0.,-1.80),Vector3(3.6,4.,3.6))},
	"rs25": {"at": Vector3(121.,0.,98.), "plinth": Vector3(3.4,3.4,.4), "sign": Vector2(121.,95.4), "south": false, "box": AABB(Vector3(-1.18,0.,-1.2),Vector3(2.36,4.,2.38))},
	"j2": {"at": Vector3(125.2,0.,97.8), "plinth": Vector3(3.,3.,.4), "sign": Vector2(125.2,95.4), "south": false, "box": AABB(Vector3(-1.03,0.,-1.03),Vector3(2.06,3.4,2.06))},
	"raptor": {"at": Vector3(128.6,0.,97.4), "plinth": Vector3(2.2,2.2,.4), "sign": Vector2(128.6,95.4), "south": false, "box": AABB(Vector3(-.68,0.,-.68),Vector3(1.36,3.,1.36))},
	"merlin": {"at": Vector3(131.2,0.,97.2), "plinth": Vector3(1.8,1.8,.4), "sign": Vector2(131.2,95.4), "south": false, "box": AABB(Vector3(-.49,0.,-.49),Vector3(1.08,2.,.98))},
	"sivb": {"at": Vector3(82.5,0.,81.6), "plinth": Vector3(20.,8.6,0.), "sign": Vector2(82.5,88.7), "south": true, "box": AABB(Vector3(-8.9,0.,-3.34),Vector3(17.8,7.2,6.7))},
	"capsule": {"at": Vector3(88.6,0.,99.4), "plinth": Vector3(5.,5.,.3), "sign": Vector2(88.6,95.4), "south": false, "box": AABB(Vector3(-1.95,0.,-1.95),Vector3(3.9,3.6,3.9))},
}
const LAMPS: Array[Vector2] = [Vector2(100.6,117.),Vector2(107.4,104.),Vector2(95.2,82.8),Vector2(112.8,101.2),Vector2(77.,95.),Vector2(130.4,89.),Vector2(107.4,70.),Vector2(70.,107.),Vector2(132.,113.),
	Vector2(101.8,160.),Vector2(106.2,143.),Vector2(54.7,126.),Vector2(54.7,145.),Vector2(54.7,170.4),Vector2(33.9,137.),Vector2(33.9,164.)]
const TREES: Array[Vector2] = [Vector2(73.,99.),Vector2(80.,104.5),Vector2(91.,107.),Vector2(72.5,113.),Vector2(84.,118.),Vector2(97.6,114.),Vector2(110.6,108.),Vector2(117.,107.5),Vector2(125.,106.),Vector2(119.,117.6),Vector2(128.6,118.),
	Vector2(72.,72.),Vector2(96.,71.4),Vector2(111.,71.2),Vector2(130.,72.4),Vector2(63.8,96.),Vector2(138.2,88.),
	Vector2(32.2,130.),Vector2(32.2,141.),Vector2(32.2,159.),Vector2(32.2,169.6),Vector2(48.7,123.6),Vector2(48.7,176.4),Vector2(35.,176.2)]
const TABLES: Array[Vector2] = [Vector2(76.,103.),Vector2(76.6,109.4),Vector2(87.,111.4),Vector2(93.6,111.),Vector2(80.4,113.6),Vector2(121.4,111.4),Vector2(125.6,113.)]
## Where, and which way they face in quarters from +z toward +x.
const BENCHES := [[99.6,106.,1],[99.6,113.,1],[108.4,97.5,3],[72.,94.8,0],[70.2,76.,1],[118.,69.,0],[90.,69.,0],[131.6,80.,1],[131.6,104.,1],[96.2,129.,1],[111.8,129.,1],[110.6,86.4,1],[97.4,97.6,1],
	[54.1,131.,1],[54.1,150.4,1],[54.1,163.,1]]
const BINS: Array[Vector2] = [Vector2(99.8,109.4),Vector2(95.,122.),Vector2(113.,122.),Vector2(90.,114.),Vector2(123.4,116.),Vector2(70.4,91.),Vector2(132.4,95.),Vector2(54.7,147.8),Vector2(33.6,153.9)]

static func lay(on: LaunchPark) -> void:
	_garden(on)
	_cars(on)
	for at in LAMPS:
		on.posts.append(Vector3(at.x,LEVEL,at.y))
		_solid(on,at,.07,3.)
	for at in TREES:
		on.trees.append(Vector3(at.x,LEVEL,at.y))
		_solid(on,at,.17,2.2)
	for row: Array in BENCHES: on.put("bench",Precinct.quarter(Vector3(row[0],LEVEL,row[1]),row[2]),Finishes.BENCH)
	for at in BINS: on.put("court_bin",Precinct.quarter(Vector3(at.x,LEVEL,at.y),0),[AABB(Vector3(-.23,0.,-.23),Vector3(.46,1.05,.46))])

static func _solid(on: LaunchPark, at: Vector2, half: float, tall: float) -> void:
	on.block(Vector2(at.x-half,at.x+half),Vector2(LEVEL,LEVEL+tall),Vector2(at.y-half,at.y+half),"",true,false)

static func _flat(on: LaunchPark, r: Rect2, mat: String, up := 0., deep := .3) -> void:
	on.block(Vector2(r.position.x,r.end.x),Vector2(LEVEL-deep,LEVEL+up),Vector2(r.position.y,r.end.y),mat,false,false)

static func _garden(on: LaunchPark) -> void:
	var y := LEVEL
	on.floors.append(GARDEN)
	on.floors.append(PASSAGE.grow_individual(0.,.2,0.,.2))
	# The grass is let in a finger under the paving that crosses it.
	_flat(on,GARDEN,"bed",-.012)
	for r in PATHS: _flat(on,r,"court_walk")
	for r in PLAZAS: _flat(on,r,"court_pave")
	_flat(on,PASSAGE,"court_walk")
	for x: Vector2 in [Vector2(GARDEN.position.x,PASSAGE.position.x+.3),Vector2(PASSAGE.end.x-.3,GARDEN.end.x)]: on.block(x,Vector2(y,y+1.05),Vector2(133.1,133.9),"hedge",true,false)
	on.block(Vector2(GARDEN.position.x,GARDEN.end.x),Vector2(y,y+1.05),Vector2(60.1,60.9),"hedge",true,false)
	for x: float in [62.1,139.1]: on.block(Vector2(x,x+.8),Vector2(y,y+1.05),Vector2(60.9,133.1),"hedge",true,false)
	for id: String in SHOWN:
		var it: Dictionary = SHOWN[id]
		var at: Vector3 = it.at+Vector3.UP*(y+it.plinth.z)
		var half := Vector2(it.plinth.x,it.plinth.y)*.5
		if it.plinth.z>0.:
			on.block(Vector2(at.x-half.x,at.x+half.x),Vector2(y-.1,at.y-.09),Vector2(at.z-half.y,at.z+half.y),"court_wall",true,false)
			on.block(Vector2(at.x-half.x-.04,at.x+half.x+.04),Vector2(at.y-.09,at.y),Vector2(at.z-half.y-.04,at.z+half.y+.04),"court_kerb",true,false)
		else: _flat(on,Rect2(at.x-half.x,at.z-half.y,it.plinth.x,it.plinth.y),"court_pave",-.004)
		on.put("yard_"+id,Precinct.quarter(at,0 if it.south else 2),[it.box])
		var sign_ := Precinct.quarter(Vector3(it.sign.x,y,it.sign.y),0 if it.south else 2)
		on.put("yard_plaque",sign_,[AABB(Vector3(-.35,0.,-.185),Vector3(.70,1.10,.35))],false)
		on.screen("ex "+id,sign_*Transform3D(Basis(Vector3.RIGHT,deg_to_rad(-52.)),Vector3(0.,.98,0.)),Vector2(.66,.40),660,.2)
		on.panels[-1].paper = .8
	for i in TABLES.size(): on.put("yard_table",Precinct.quarter(Vector3(TABLES[i].x,y,TABLES[i].y),i%2),[AABB(Vector3(-.95,0.,-.835),Vector3(1.9,.76,1.67))],false)
	on.put("yard_fountain",Precinct.quarter(Vector3(98.4,y,131.6),2),[AABB(Vector3(-.30,0.,-.22),Vector3(.99,1.42,.48))],false)
	_sign(on,Vector3(102.6,y,165.6),0)
	_sign(on,Vector3(109.4,y,121.4),0)

static func _sign(on: LaunchPark, at: Vector3, turn: int) -> void:
	on.put("yard_sign",Precinct.quarter(at,turn),[AABB(Vector3(-.99,0.,-.11),Vector3(.21,2.7,.22)),AABB(Vector3(.78,0.,-.11),Vector3(.21,2.7,.22))],false)

static func _cars(on: LaunchPark) -> void:
	var y := LEVEL
	# In from the island road at the north, down between the bays, and out to the pads' road.
	for r: Rect2 in [Rect2(ISLE+EDGE,LINK.x,AISLE.y-ISLE-EDGE,LINK.y-LINK.x),Rect2(AISLE.x-BAY.x,ROWS.x,AISLE.y-AISLE.x+2.*BAY.x,ROWS.y-ROWS.x),Rect2(AISLE.x,ROWS.y,AISLE.y-AISLE.x,ROAD.x-ROWS.y)]:
		_flat(on,r,"asphalt")
		on.floors.append(r.grow(.1))
	var walk := AISLE.y+BAY.x
	for r: Rect2 in [Rect2(walk,LINK.x,4.,57.4),Rect2(walk+4.,ROWS.y,on.COURT.position.x-walk-4.,4.),Rect2(ISLE+EDGE+.1,145.6,AISLE.x-BAY.x-ISLE-EDGE-.1,9.6),Rect2(walk+4.,158.4,2.2,6.8)]:
		_flat(on,r,"court_walk")
		on.floors.append(r.grow(.1))
	for r: Rect2 in [Rect2(30.2,LINK.y,4.6,145.6-LINK.y),Rect2(30.2,155.2,4.6,17.6),Rect2(30.2,ROWS.y,AISLE.x-30.2,6.2),Rect2(AISLE.y,ROWS.y,BAY.x,6.2),Rect2(AISLE.y,LINK.x,BAY.x,LINK.y-LINK.x)]:
		_flat(on,r,"bed",-.012)
		on.floors.append(r)
	# And the grass between the walk and the garden's hedge.
	on.floors.append(Rect2(walk+4.,LINK.x,GARDEN.position.x-walk-4.,47.))
	var n := 0
	for from: float in [128.,ACROSS.y]:
		for i in 8:
			for side: float in [-1.,1.]:
				on.bays.append({"id": "bay", "at": Vector3(43.+side*(3.2+.5*BAY.x),y,from+BAY.y*(i+.5)), "yaw": -side*PI*.5, "taken": n*7%5<2})
				n += 1
	# The bus stops on the island road, its nose to the north and its door to the shelter.
	on.bays.append({"id": "bus", "at": Vector3(ISLE+1.9,y-.01,150.4), "yaw": 0.})
	var s := Vector3(32.,y,150.4)
	for z: float in [-2.9,2.9]: on.block(Vector2(s.x+.75,s.x+.87),Vector2(y,y+2.5),Vector2(s.z+z-.06,s.z+z+.06),"court_frame",true,false)
	on.block(Vector2(s.x+.80,s.x+.82),Vector2(y+.15,y+2.3),Vector2(s.z-2.84,s.z+2.84),"glass",true,false)
	on.block(Vector2(s.x-1.,s.x+1.1),Vector2(y+2.5,y+2.62),Vector2(s.z-3.3,s.z+3.3),"court_flash",false)
	on.put("bench",Precinct.quarter(Vector3(s.x+.40,y,s.z),1),Finishes.BENCH)
	on.put("yard_stop",Precinct.quarter(Vector3(30.3,y,146.2),1),[AABB(Vector3(-.1,0.,-.1),Vector3(.2,2.75,.2))],false)
	for i in 6: on.put("court_hoop",Precinct.quarter(Vector3(56.4,y,159.4+.95*i),0),[AABB(Vector3(-.40,0.,-.03),Vector3(.80,.80,.06))],false)
	_sign(on,Vector3(48.2,y,179.6),0)
	# Across the pads' road from where the island road comes in.
	_sign(on,Vector3(ISLE,y-.01,190.4),2)

# WHAT IS DRAWN

static func dress(on: LaunchPark, node: Node3D, out: LaunchDress.Masonry) -> void:
	var up := .006
	# Setts along the ways, where they meet the grass and at the plazas.
	for r in PATHS:
		if r.size.x>r.size.y:
			for z: float in [r.position.y,r.end.y-.2]: LaunchDress._strip(out,Vector2(r.position.x,r.end.x),Vector2(z,z+.2),.0025,"court_sett")
		else:
			for x: float in [r.position.x,r.end.x-.2]: LaunchDress._strip(out,Vector2(x,x+.2),Vector2(r.position.y,r.end.y),.0025,"court_sett")
	for r in PLAZAS:
		for z: float in [r.position.y,r.end.y-.4]: LaunchDress._strip(out,Vector2(r.position.x,r.end.x),Vector2(z,z+.4),.0025,"court_sett")
		for x: float in [r.position.x,r.end.x-.4]: LaunchDress._strip(out,Vector2(x,x+.4),Vector2(r.position.y+.4,r.end.y-.4),.0025,"court_sett")
	for x: float in [PASSAGE.position.x+.3,PASSAGE.end.x-.7]: LaunchDress._strip(out,Vector2(x,x+.4),Vector2(PASSAGE.position.y,PASSAGE.end.y),.0025,"court_sett")
	# A drain down the middle of the passage, which takes both roofs' water.
	LaunchDress._strip(out,Vector2(103.925,104.075),Vector2(PASSAGE.position.y+.4,PASSAGE.end.y-.4),.004,"court_grating")
	# The bays: their lines, a stop for the wheels, and two kept wide by the crossing.
	for bay in on.bays:
		if bay.id!="bay": continue
		var at: Vector3 = bay.at
		var x := Vector2(at.x-.5*BAY.x+.05,at.x+.5*BAY.x-.05)
		for z: float in [at.z-.5*BAY.y,at.z+.5*BAY.y]: LaunchDress._strip(out,x,Vector2(z-.05,z+.05),up,"court_line")
		var head := at.x+signf(at.x-43.)*(.5*BAY.x-.55)
		out.box(AABB(Vector3(head-.075,LEVEL-.02,at.z-.85),Vector3(.15,.12,1.7)),"court_kerb",.02)
	for side: float in [-1.,1.]:
		for i in 5: LaunchDress._strip(out,Vector2(43.+side*5.7-2.4,43.+side*5.7+2.4),Vector2(ACROSS.x+.25+.6*i,ACROSS.x+.55+.6*i),up,"court_line")
	for i in 6: LaunchDress._strip(out,Vector2(AISLE.x+.3+1.05*i,AISLE.x+.85+1.05*i),ACROSS,up,"court_line")
	LaunchDress._strip(out,Vector2(AISLE.y+BAY.x+.05,AISLE.y+BAY.x+.85),ACROSS,.0045,"court_blister")
	LaunchDress._strip(out,Vector2(ISLE+EDGE+.45,ISLE+EDGE+1.25),Vector2(147.2,153.6),.0045,"court_blister")
	for z: float in [131.,158.]:
		_arrow(out,Vector2(43.,z),up)
	# Where a road gives way to another, a broken line; and its corners, eased.
	for i in 5: LaunchDress._strip(out,Vector2(AISLE.y-.55-.65*i,AISLE.y-.2-.65*i),Vector2(180.,180.25),up,"court_line")
	for i in 5: LaunchDress._strip(out,Vector2(ISLE-3.4+.68*i,ISLE-3.05+.68*i),Vector2(ROAD.x+.12,ROAD.x+.37),-.002,"court_line")
	for row: Array in [[ISLE+EDGE,ROAD.x,1.,-1.,5.],[ISLE-EDGE,ROAD.x,-1.,-1.,5.],[AISLE.x,ROAD.x,-1.,-1.,1.6],[AISLE.y,ROAD.x,1.,-1.,1.6],[ISLE+EDGE,LINK.y,1.,1.,3.5]]: _corner(out,Vector2(row[0],row[1]),Vector2(row[2],row[3]),row[4])
	# Kerbs flush with the ground, as they are at the van's bay.
	for z: Vector2 in [Vector2(LINK.y,145.6),Vector2(155.2,ROWS.y)]: out.box(AABB(Vector3(34.68,LEVEL-.1,z.x),Vector3(.15,.108,z.y-z.x)),"court_kerb",.006)
	out.box(AABB(Vector3(AISLE.y+BAY.x-.03,LEVEL-.1,LINK.x),Vector3(.15,.108,57.4)),"court_kerb",.006)
	for x: Vector2 in [Vector2(34.8,AISLE.x),Vector2(AISLE.y,AISLE.y+BAY.x)]: out.box(AABB(Vector3(x.x,LEVEL-.1,ROWS.y-.03),Vector3(x.y-x.x,.108,.15)),"court_kerb",.006)
	_words(node,Vector3(102.6,LEVEL,165.6),0,["Rocket garden","Straight on, 35 m"],["Launch","The forecourt and the train"])
	_words(node,Vector3(109.4,LEVEL,121.4),0,["Rocket garden","Eleven that flew, or that came before"],["Way out","Launch and the train"])
	_words(node,Vector3(48.2,LEVEL,179.6),0,["Visitors' cars","32 bays, and 110 m to the train"],["Give way","To what comes from the pads"])
	_words(node,Vector3(ISLE,LEVEL-.01,190.4),2,["←   Launch and cars","Pads to the right, crews only"],["Academic","The island road, north"])

# What a sign says on its face, and on its back.
static func _words(node: Node3D, at: Vector3, turn: int, face: Array, back: Array) -> void:
	for k in 2:
		var says: Array = [face,back][k]
		var on := Precinct.quarter(at,turn+2*k)
		for row: Array in [[says[0],110,.0021,2.43],[says[1],60,.0017,2.215]]:
			var line := LaunchDress.sign_(row[0],row[1],row[2])
			line.shaded = true
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			line.transform = on*Transform3D(Basis.IDENTITY,Vector3(-.76,row[3],.027))
			line.visibility_range_end = 60.
			node.add_child(line)

# The ground between two roads' edges and a quarter circle that meets both.
static func _corner(out: LaunchDress.Masonry, at: Vector2, way: Vector2, r: float) -> void:
	var mid := at+way*r
	var y := LEVEL-.003
	var last := Vector2(at.x,mid.y)
	for i in range(1,9):
		var a := PI*.5*i/8.
		var next := mid-Vector2(way.x*cos(a),way.y*sin(a))*r
		var q := [Vector3(at.x,y,at.y),Vector3(last.x,y,last.y),Vector3(next.x,y,next.y)]
		if way.x*way.y>0.: q = [q[0],q[2],q[1]]
		out.batch("asphalt").quad(q[0],q[1],q[2],q[2],Vector3.UP)
		last = next

# An arrow each way on the aisle, on its own side of it.
static func _arrow(out: LaunchDress.Masonry, at: Vector2, up: float) -> void:
	var y := LEVEL+up
	for way: float in [-1.,1.]:
		# Cars keep to the right: north on the east side.
		var x := at.x-1.6*way
		LaunchDress._strip(out,Vector2(x-.07,x+.07),Vector2(at.y-.9,at.y+.9),up,"court_line")
		var tip := at.y+1.5*way
		var a := Vector3(x,y,tip)
		var l := Vector3(x-.28,y,tip-.75*way)
		var r := Vector3(x+.28,y,tip-.75*way)
		if way>0.: out.batch("court_line").quad(a,l,r,r,Vector3.UP)
		else: out.batch("court_line").quad(a,r,l,l,Vector3.UP)
