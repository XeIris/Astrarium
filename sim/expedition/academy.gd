class_name Academy
extends Precinct

# The rest of the Academic area, round the green: the lecture hall and the planetarium past its west hedge,
# the library with the atlas in it, her own room by the shore, and where the island road ends. In the
# terrace's metres. It is drawn once the title has gone (Campus), but the Terrace knows its walls from the start.

const Plot := preload("res://sim/expedition/plot.gd")
const Dress := preload("res://sim/expedition/academy_dress.gd")
const Shows := preload("res://sim/expedition/academy_shows.gd")
const LEVEL := Crescent.LEVEL
## Its own finishes and models (Finishes.AREAS).
const OWN := {
	"acad_lam": {"map": "wood", "tint": "9f7a50", "tile": 1.3, "depth": 1., "gloss": .56, "vary": .09},
	"acad_zinc": {"map": "brushed", "tint": "747b7e", "tile": .8, "gloss": .54, "metal": 1., "slab": Vector2(40.,.52), "bond": 0., "joint": .012, "lip": .02, "heave": .002, "vary": .05, "fill": "8d9497", "drift": .10, "grime": .10},
	"acad_zinc_b": {"map": "brushed", "tint": "6b7274", "tile": .8, "gloss": .56, "metal": 1., "slab": Vector2(.42,40.), "bond": 0., "joint": .012, "lip": .02, "heave": .002, "vary": .05, "fill": "858c8f", "drift": .10, "grime": .10},
	"acad_lap": {"map": "paint", "tint": "d5d1c6", "gloss": .62, "slab": Vector2(5.,.17), "joint": .004, "vary": .03, "lip": .010, "heave": .003, "fill": "6d6a63", "drift": .05, "grime": .07},
	"acad_white": {"map": "paint", "tint": "d3cfc4", "gloss": .54, "bare": ["b39a78",.25]},
	"acad_slat": {"map": "acad_slat", "tile": .6, "tint": "7d5e3f", "gloss": .62},
	"acad_cork": {"map": "acad_cork", "tile": .5, "tint": "a07a50", "gloss": .94, "spec": .25},
	"acad_rug": {"map": "acad_rug", "tile": .8, "tint": "7a665a", "gloss": .97, "spec": .15},
	"acad_wool": {"map": "acad_wool", "tile": .4, "tint": "8b7c6c", "gloss": .97, "spec": .15},
	"acad_wool_a": {"map": "cloth", "tint": "8d8a7d", "tile": .24, "gloss": .97, "spec": .2, "drift": .06},
	"acad_seat": {"map": "cloth", "tint": "4f6658", "tile": .2, "gloss": .96, "spec": .22, "drift": .05},
	"acad_dusk": {"map": "cloth", "tint": "323c57", "tile": .2, "gloss": .95, "spec": .2},
	"acad_drape": {"map": "cloth", "tint": "38405a", "tile": .3, "gloss": .96, "spec": .18},
	"acad_linen": {"map": "cloth", "tint": "c9c1b1", "tile": .16, "gloss": .95, "spec": .2},
	"acad_moss": {"map": "paint", "tint": "56665a", "gloss": .50, "bare": ["8f9a8d",.3]},
	"acad_tile": {"map": "paint", "tint": "c9ccc3", "gloss": .20, "slab": Vector2(.10,.10), "bond": 0., "joint": .003, "vary": .06, "lip": .002, "heave": .006, "fill": "86857d"},
	"acad_clay": {"map": "concrete", "tint": "9a5f42", "tile": .6, "gloss": .86, "relief": .5, "drift": .08},
	"acad_carpet": {"map": "carpet", "tint": "44585a", "gloss": .98, "spec": .15, "slab": Vector2(.5,.5), "bond": 0., "joint": .001, "vary": .05, "lip": 0., "heave": 0., "fill": "2f3c3e"},
	"acad_floor": {"map": "terrazzo", "tile": .8, "depth": 1.2, "tint": "a39e94", "gloss": .56, "slab": Vector2(1.8,1.8), "joint": .0015, "vary": .02, "lip": 0., "heave": .001, "fill": "8a7347"},
	"acad_dark": {"map": "paint", "tint": "1b1e27", "gloss": .92, "spec": .1},
	"acad_bikepaint": {"map": "paint", "tint": "3f6a6c", "gloss": .34, "coat": 1., "coat_rough": .08},
	"acad_books": {"shader": "print", "map": "acad_books", "across": 1.2, "gloss": .74, "spec": .35},
	"acad_print": {"shader": "print", "map": "acad_print", "across": 1., "gloss": .82, "spec": .35},
	"acad_glass": {"map": "paint", "tint": "b4c2c1", "gloss": .07, "swing": .15, "relief": 0., "depth": .2, "spec": .7},
	"acad_slate": {"map": "stone", "tint": "4c5053", "gloss": .66, "grime": .08},
	"acad_shade": {"light": Color(1.25,.92,.55)},
	"acad_ember": {"light": Color(1.7,.50,.12)},
	"acad_cove": {"light": Color(.42,.10,.05)},
	"acad_star": {"shader": "firmament"},
}
const MODELS: Array[String] = ["acad_case_a","acad_case_b","acad_low","acad_wallcase","acad_ladder","acad_table","acad_study_a","acad_study_b","acad_chair",
	"acad_easy","acad_side","acad_lamp","acad_window","acad_atlas","acad_desk","acad_trolley","acad_globe","acad_ring","acad_bar","acad_round","acad_rack","acad_plant",
	"acad_seat","acad_seat_b","acad_lectern","acad_demo","acad_coats","acad_fount","acad_recline","acad_star","acad_console","acad_curtain",
	"acad_bed","acad_work","acad_galley","acad_hooks","acad_pin","acad_shelf","acad_stove","acad_cafe","acad_bike","acad_dial","acad_paint"]
## What stops her at each, in its own metres: [x, y, z, across, up, deep] a box.
const STOPS := {
	"acad_case_a": [[-1.22,0.,-.31,2.44,2.12,.62]], "acad_case_b": [[-1.22,0.,-.31,2.44,2.12,.62]], "acad_low": [[-1.22,0.,-.31,2.44,1.14,.62],[-1.,1.1,-.16,2.,.31,.32]],
	"acad_wallcase": [[-1.22,0.,0.,2.44,3.03,.48]], "acad_ladder": [[-.26,0.,.36,.52,2.70,.65]], "acad_table": [[-2.4,0.,-.62,4.8,1.21,1.24]],
	"acad_study_a": [[-.41,.74,-.36,.76,.11,.36]], "acad_study_b": [[-.31,.74,-.38,.67,.25,.38]], "acad_chair": [[-.24,0.,-.31,.48,.86,.56]],
	"acad_easy": [[-.39,0.,-.48,.78,1.01,.84]], "acad_side": [[-.27,0.,-.27,.54,.61,.54]], "acad_lamp": [[-.15,0.,-.15,.54,1.79,.54]],
	"acad_window": [[-1.92,0.,0.,3.84,.87,.75]], "acad_atlas": [[-1.85,0.,-1.05,3.70,.85,2.10]], "acad_desk": [[-1.88,0.,-.41,3.70,1.44,.82]],
	"acad_trolley": [[-.47,0.,-.22,.94,1.07,.44]], "acad_globe": [[-.60,0.,-.60,1.20,1.67,1.20]], "acad_bar": [[-1.73,0.,0.,3.46,1.77,.67]],
	"acad_round": [[-.39,0.,-.39,.78,.83,.78]], "acad_rack": [[-.58,0.,-.24,1.16,1.56,.48]], "acad_plant": [[-.46,0.,-.39,.95,1.38,.69]],
	"acad_seat": [[-.27,0.,-.32,.62,.98,.52]], "acad_seat_b": [[-.27,0.,-.32,.62,.98,.74]], "acad_lectern": [[-.38,0.,-.27,.76,1.49,.53]],
	"acad_demo": [[-1.71,0.,-.43,3.42,1.26,.86]], "acad_coats": [[-1.37,0.,-.03,2.75,2.07,.36]], "acad_fount": [[-.44,0.,-.24,.91,1.26,.48]],
	"acad_recline": [[-.35,0.,-.70,.70,.96,1.06]], "acad_star": [[-.64,0.,-.95,1.28,1.84,1.90]], "acad_console": [[-.89,0.,-.37,1.78,1.12,.67]],
	"acad_curtain": [[-.36,-2.38,-.08,.72,2.40,.16]], "acad_bed": [[-.71,0.,0.,1.42,.90,2.08]], "acad_work": [[-.86,0.,0.,1.72,1.27,.73]],
	"acad_galley": [[-.97,0.,0.,1.98,1.74,.66]], "acad_hooks": [[-.61,0.,-.03,1.22,1.80,.39]], "acad_pin": [[-1.3,-.62,0.,2.6,1.24,.04]],
	"acad_shelf": [[-1.3,-.20,0.,2.6,.26,.28]], "acad_stove": [[-.46,0.,-.39,1.28,.95,.78],[-.08,.9,-.16,.16,2.7,.16]], "acad_cafe": [[-1.03,0.,-1.15,2.06,.87,2.20]],
	"acad_bike": [[-.31,0.,-.90,.62,1.05,1.79]], "acad_dial": [[-.62,0.,-.62,1.24,1.2,1.24]], "acad_paint": [[-.29,0.,-.48,.58,1.63,.62]],
}
const BIN := [AABB(Vector3(-.23,0.,-.23),Vector3(.46,1.05,.46))]
const HOOP := [AABB(Vector3(-.40,0.,-.03),Vector3(.80,.80,.06))]
const FAR := [[AABB(Vector3(-90.,0.,108.),Vector3(26.,9.,20.)),"pine_clad"],[AABB(Vector3(-65.,0.,98.),Vector3(9.,4.2,40.)),"pine_clad"],[AABB(Vector3(-83.,0.,53.),Vector3(22.,12.6,22.)),"dome"],
	[AABB(Vector3(76.,0.,48.),Vector3(20.,8.,52.)),"shed_roof"],[AABB(Vector3(64.,0.,52.),Vector3(44.,4.3,44.)),"pine_clad"],[AABB(Vector3(120.,0.,84.3),Vector3(6.2,4.,7.4)),"pine_white"]]
## Level ground outside the hedges.
const PADS := [Rect2(-98.,48.,54.,106.),Rect2(66.,262.,62.,46.)]
## Where the west hedge is open, along z.
const WEST := Vector2(113.,123.)
const PLANET := Vector3(-72.,LEVEL,64.)
## What covers the grass of the green, which leaves it alone there (Campus._lawn).
const LAID := [Rect2(-44.4,115.,41.4,6.),Rect2(64.,40.,44.,70.),Rect2(82.6,110.,6.8,31.),Rect2(56.,100.,8.,5.),Rect2(108.,96.6,8.2,4.2),Rect2(113.,81.,14.6,19.8),Rect2(104.,215.,6.,47.6)]
## How far down the road she may walk.
const END := 299.
## Land laid over the line, which nothing under it may grow through (Dress.bridge).
const HUMP := Rect2(124.,296.,60.,78.)

## The library's nave: half as wide as between its posts, where its roof begins and how much it rises to the metre, and the ceiling of its aisles.
const NAVE := 9.5
const EAVES := 5.9
const PITCH := .347
const AISLE := 3.9
const BAY := 4.4
const LONG := 44.
const WIDE := 22.
## The lecture hall: the foyer's half-width, depth and height, the hall behind it, and where its seats begin and end.
const FOYER := Vector3(20.,9.,3.9)
const HALL := Vector3(9.8,31.,8.4)
const SEATS := Vector2(14.4,27.4)
const RAKE := .085
## Her room: half as wide, as deep, and the height of its walls.
const ROOM := Vector3(3.7,6.2,2.7)
const DOME := 9.4
## The window of her room that looks to the sea, along its side.
const HOME_VIEW := Vector2(1.,4.05)

var library: Plot
var lecture: Plot
var home: Plot
## The Moon's map, once it has been read (Dress.Works).
var moon: Texture2D = null

func _init() -> void:
	title = "Academic"
	bounce = 1.5
	_library()
	_home()
	_lecture()
	_planetarium()
	_west()
	_arrival()
	for row: Array in Dress.FINGERS: block(Vector2(row[0].x-.05,row[0].x+.05),Vector2(LEVEL,LEVEL+2.9),Vector2(row[0].y-.05,row[0].y+.05),"",true,false)

func height(x: float, z: float) -> float:
	return LEVEL+rake(-56.-x) if x<-65. and absf(z-118.)<HALL.x and x>-56.-HALL.y else LEVEL

## How far the lecture hall's floor has risen, `w` metres in from its front.
static func rake(w: float) -> float:
	return clampf(w-SEATS.x,0.,SEATS.y-SEATS.x)*RAKE

static func boxes(id: String) -> Array:
	return STOPS[id].map(func(b: Array) -> AABB: return AABB(Vector3(b[0],b[1],b[2]),Vector3(b[3],b[4],b[5])))

func pave(r: Rect2, mat := "court_walk", walk := true) -> void:
	block(Vector2(r.position.x,r.end.x),Vector2(LEVEL-.6,LEVEL),Vector2(r.position.y,r.end.y),mat,false,false)
	if walk: floors.append(r)

func hedge(r: Rect2, tall := 1.2) -> void:
	block(Vector2(r.position.x,r.end.x),Vector2(0.,LEVEL+tall),Vector2(r.position.y,r.end.y),"green_hedge",true,tall>1.5)

func bench(x: float, z: float, quarters := 0) -> void:
	put("bench",quarter(Vector3(x,LEVEL,z),quarters),Finishes.BENCH)

func bin(x: float, z: float) -> void:
	put("court_bin",quarter(Vector3(x,LEVEL,z),0),BIN)

func lamp_post(x: float, z: float) -> void:
	posts.append(Vector3(x,LEVEL,z))
	block(Vector2(x-.07,x+.07),Vector2(LEVEL,LEVEL+3.),Vector2(z-.07,z+.07),"",true,false)

func tree(x: float, z: float, foot := 0.) -> void:
	trees.append(Vector3(x,LEVEL+foot,z))
	block(Vector2(x-.17,x+.17),Vector2(LEVEL,LEVEL+2.2),Vector2(z-.17,z+.17),"",true,false)

## One of its own models at (x, z), turned by any angle.
func own(id: String, x: float, z: float, yaw := 0., y := 0.) -> void:
	put(id,Transform3D(Basis(Vector3.UP,yaw),Vector3(x,LEVEL+y,z)),boxes(id),false)

func _in(p: Plot, id: String, u: float, w: float, quarters := 0, y := 0.) -> void:
	p.put(id,u,y,w,quarters,boxes(id),false)

# The same, turned a little out of true.
func _loose(p: Plot, id: String, u: float, w: float, yaw: float, y := 0.) -> void:
	put(id,p.frame()*Transform3D(Basis(Vector3.UP,yaw),Vector3(u,y,w)),boxes(id),false)

func _door(p: Plot, u: float, w: float, half: float, high := 2.4, along_w := false) -> void:
	p.gate(u,w,half,high,along_w).kind = "annex"

## A bed of planting under a low kerb, which Dress fills.
var beds: Array[Rect2] = []
func bed(r: Rect2) -> void:
	beds.append(r)
	block(Vector2(r.position.x,r.end.x),Vector2(LEVEL-.3,LEVEL+.38),Vector2(r.position.y,r.end.y),"court_wall",true,false)

## Glass between posts, along u at depth `at` or, `inward`, along w at that u, over a sill `foot` high.
## `gap` is a door's opening along it.
func glaze(p: Plot, run: Vector2, y: Vector2, at: float, inward := false, step := 2.2, foot := .16, gap := Vector2.ZERO) -> void:
	var lay := func(a: Vector2, up: Vector2, half: float, mat: String, solid: bool) -> void:
		if a.y-a.x<.03: return
		if inward: p.block(Vector2(at-half,at+half),up,a,mat,solid,false)
		else: p.block(a,up,Vector2(at-half,at+half),mat,solid,false)
	for r: Vector2 in [run] if gap==Vector2.ZERO else [Vector2(run.x,gap.x),Vector2(gap.y,run.y)]:
		var n := maxi(1,roundi((r.y-r.x)/step))
		for i in n+1:
			var c := lerpf(r.x+.035,r.y-.035,float(i)/n)
			lay.call(Vector2(c-.035,c+.035),y,.085,"acad_lam",true)
		lay.call(r,Vector2(y.x,y.x+foot),.07,"acad_lam",true)
		lay.call(r,Vector2(y.x+foot,y.y),.012,"glass",true)
	lay.call(run,Vector2(2.40,2.50),.08,"acad_lam",false)

# THE LIBRARY

# A nave of timber frames between two low aisles: books to the east, seats in the west windows, tables down the
# middle, and at the far end the atlas and the sea.
func _library() -> void:
	library = Plot.new(self,Vector3(86.,LEVEL,96.),2)
	var p := library
	p.block(Vector2(-WIDE,WIDE),Vector2(-.6,0.),Vector2(0.,LONG),"room_floor",false)
	p.floor_(Vector2(-WIDE,WIDE),Vector2(-14.,56.))
	p.room(Vector2(-WIDE+.15,WIDE-.15),9.,Vector2(.1,LONG-.1))
	shelters.append(p.aabb(Vector2(-NAVE-1.,NAVE+1.),Vector2(0.,EAVES-.4),Vector2(-4.4,LONG+7.)))
	# The aisles' roofs, and the boards under them.
	p.pair(Vector2(NAVE-.1,WIDE+.7),Vector2(AISLE+.02,AISLE+.36),Vector2(-.9,LONG+.9),"shed_roof",false)
	p.pair(Vector2(NAVE-.1,WIDE+.67),Vector2(AISLE,AISLE+.02),Vector2(-.87,LONG+.87),"room_soffit",false,false)
	# The posts, every bay.
	for i in 11:
		var w := clampf(BAY*i,.2,LONG-.2)
		p.pair(Vector2(NAVE-.13,NAVE+.13),Vector2(0.,EAVES),Vector2(w-.2,w+.2),"acad_lam")
		if i%2==0: p.pair(Vector2(WIDE-.30,WIDE-.08),Vector2(0.,AISLE),Vector2(w-.11,w+.11),"acad_lam")
	for w: float in [-4.2,LONG+4.2,LONG+7.]: p.pair(Vector2(NAVE-.13,NAVE+.13),Vector2(0.,EAVES),Vector2(w-.2,w+.2),"acad_lam")
	# Over the aisles, the clerestory.
	p.pair(Vector2(NAVE-.012,NAVE+.012),Vector2(AISLE+.36,EAVES-.1),Vector2(0.,LONG),"glass",false,false)
	# Both ends of the nave are glass to the ridge, with a way through.
	glaze(p,Vector2(-NAVE+.13,NAVE-.13),Vector2(0.,3.),.12,false,1.8,.16,Vector2(-1.62,1.62))
	glaze(p,Vector2(-NAVE+.13,NAVE-.13),Vector2(0.,3.),LONG-.12,false,1.8,.16,Vector2(-1.22,1.22))
	_door(p,0.,.12,1.6)
	_door(p,0.,LONG-.12,1.2)
	for u: float in [-1.62,1.62]: p.block(Vector2(u-.05,u+.05),Vector2(0.,2.5),Vector2(.0,.24),"acad_lam")
	# West: seats in the windows, and coffee behind the front glass.
	glaze(p,Vector2(NAVE+.13,WIDE-.1),Vector2(0.,AISLE),.12)
	p.block(Vector2(WIDE-.16,WIDE),Vector2(0.,.46),Vector2(0.,LONG),"pine_clad")
	glaze(p,Vector2(.1,LONG-.1),Vector2(.46,AISLE),WIDE-.10,true,2.2,.06)
	glaze(p,Vector2(NAVE+.13,WIDE-.1),Vector2(0.,AISLE),LONG-.12)
	# East: boards outside and books inside, with a strip of glass over them.
	p.block(Vector2(-WIDE,-WIDE+.24),Vector2(0.,3.12),Vector2(0.,LONG),"pine_clad")
	p.block(Vector2(-WIDE+.24,-WIDE+.28),Vector2(0.,3.12),Vector2(.2,LONG-.2),"room_wall",true,false)
	p.block(Vector2(-WIDE+.10,-WIDE+.124),Vector2(3.12,AISLE),Vector2(0.,LONG),"glass",false,false)
	p.block(Vector2(-WIDE,-NAVE-.13),Vector2(0.,AISLE),Vector2(0.,.24),"pine_clad")
	p.block(Vector2(-WIDE+.24,-NAVE-.13),Vector2(0.,AISLE),Vector2(.24,.28),"room_wall",true,false)
	p.block(Vector2(-WIDE,-17.),Vector2(0.,AISLE),Vector2(LONG-.24,LONG),"pine_clad")
	p.block(Vector2(-WIDE+.24,-17.),Vector2(0.,AISLE),Vector2(LONG-.28,LONG-.24),"room_wall",true,false)
	glaze(p,Vector2(-17.,-NAVE-.13),Vector2(0.,AISLE),LONG-.12)
	_stacks(p)
	_tables(p)
	_windows(p)
	# One light over the tables and one down each aisle stand for all the lamps there.
	lamps.append({"at": p.at(0.,4.7,21.), "reach": 10., "long": 30., "turned": true, "power": 52.})
	for u: float in [-15.8,15.4]: lamps.append({"at": p.at(u,AISLE-.06,22.), "reach": 6.5, "long": 36., "turned": true, "power": 26.})

func _stacks(p: Plot) -> void:
	p.block(Vector2(-WIDE+.28,-NAVE-.2),Vector2(0.,.008),Vector2(1.2,LONG-1.),"acad_carpet",false,false)
	for row in 13:
		var w := 8.+2.3*row
		for k in 3: _in(p,"acad_case_a" if (row+k)%2 else "acad_case_b",-18.15+2.45*k,w,0 if (row*3+k)%4<2 else 2)
	for k in 13:
		if k in [4,9]: continue
		_in(p,"acad_wallcase",-WIDE+.28,5.4+2.46*k,1)
	for w: float in [15.24,27.54]: p.put("bench",-WIDE+.62,0.,w,1,Finishes.BENCH)
	_in(p,"acad_ladder",-WIDE+.28,20.2,1)
	_in(p,"acad_ladder",-WIDE+.28,32.5,1)
	_loose(p,"acad_trolley",-10.05,15.4,1.5)
	_loose(p,"acad_trolley",-10.05,28.8,1.63)
	screen("clock",p.frame()*Transform3D(Basis.IDENTITY,Vector3(-16.4,2.75,.30)),Vector2(.56,.56),280)
	# Tools for whoever minds the books, and what every room has.
	p.put("court_ext",-NAVE-.6,0.,.28,0,[AABB(Vector3(-.11,.48,0.),Vector3(.21,1.12,.20))])
	p.put("court_door",-13.4,0.,.28,0,[AABB(Vector3(-.54,0.,0.),Vector3(1.08,2.16,.13))])
	p.put("court_door",-19.4,0.,.28,0,[AABB(Vector3(-.54,0.,0.),Vector3(1.08,2.16,.13))])

func _tables(p: Plot) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 61
	_in(p,"acad_desk",-5.6,7.4,2)
	put("ctrl_chair",p.frame()*Transform3D(Basis(Vector3.UP,2.8),Vector3(-6.7,0.,8.4)),LaunchPark.CHAIR,false)
	_in(p,"acad_globe",5.4,6.6)
	for u: float in [-8.7,8.7]: _in(p,"acad_plant",u,1.1)
	_in(p,"acad_rack",-8.75,2.3,1)
	_in(p,"acad_rack",-8.75,3.55,1)
	p.block(Vector2(-1.7,1.7),Vector2(0.,.008),Vector2(.6,3.4),"court_mat",false,false)
	# Six long tables, a lamp between two readers, some of whom have left their things.
	for side: float in [-1.,1.]:
		for k in 3:
			var c := Vector2(side*4.7,13.+6.*k)
			_in(p,"acad_table",c.x,c.y,1)
			p.put("acad_ring",c.x,7.15,c.y,0,[],false)
			for s: float in [-1.,1.]:
				for i in 4:
					var w := c.y+1.18*(i-1.5)
					var out := rng.randf_range(.74,.80) if rng.randf()<.7 else rng.randf_range(.92,1.12)
					_loose(p,"acad_chair",c.x+s*out,w,-s*PI*.5+rng.randfn()*(.05 if out<.85 else .35))
					if rng.randf()<.42: _in(p,"acad_study_a" if rng.randf()<.55 else "acad_study_b",c.x+s*.60,w,1 if s>0. else 3)
	# Low cases down the middle, with something green at their ends.
	for w: float in [14.2,16.65,22.,24.45]: _in(p,"acad_low",0.,w,1)
	for w: float in [12.4,18.6,20.1,26.4]: _in(p,"acad_plant",0.,w)
	_in(p,"acad_atlas",0.,33.6)
	screen("acad_atlas",p.frame()*Transform3D(Basis(Vector3.UP,PI)*Basis(Vector3.RIGHT,-PI*.5),Vector3(0.,.802,33.6)),Vector2(3.44,1.72),1376,.9)
	# Chairs that face the sea.
	for side: float in [-1.,1.]:
		_loose(p,"acad_easy",side*3.7,40.6,side*.22)
		_loose(p,"acad_easy",side*5.7,40.9,-side*.12)
		_in(p,"acad_side",side*4.7,41.2)
		_in(p,"acad_lamp",side*8.6,41.6,0 if side<0. else 3)
		_loose(p,"acad_easy",side*7.7,40.7,-side*.34)
		p.block(Vector2(minf(side*2.6,side*8.4),maxf(side*2.6,side*8.4)),Vector2(0.,.010),Vector2(39.4,42.6),"acad_rug",false,false)

func _windows(p: Plot) -> void:
	for k in 7:
		var w := 13.2+BAY*k
		_in(p,"acad_window",WIDE-.18,w,3)
		# Low cases between them make each window a room of its own.
		if k<6: _in(p,"acad_low",WIDE-2.9,w+BAY*.5,0)
		if k%2==0:
			_loose(p,"acad_easy",16.7,w-.75,.55)
			_in(p,"acad_side",17.1,w+.25)
			_in(p,"acad_lamp",16.35,w-1.45,1)
		else:
			_in(p,"acad_round",17.3,w,0)
			_loose(p,"acad_chair",16.75,w-.45,.9)
			_loose(p,"acad_chair",16.8,w+.55,2.3)
	for k in 6: _in(p,"acad_low",12.,15.4+BAY*k,1)
	# Coffee, behind a wall as high as a door.
	p.block(Vector2(13.2,20.2),Vector2(0.,2.3),Vector2(9.7,9.86),"acad_white")
	p.block(Vector2(13.1,20.3),Vector2(2.3,2.36),Vector2(9.64,9.92),"acad_lam",false,false)
	_in(p,"acad_bar",16.,9.7,2)
	p.put("court_door",19.,0.,9.7,2,[AABB(Vector3(-.54,0.,0.),Vector3(1.08,2.16,.13))])
	for at: Vector2 in [Vector2(12.,2.3),Vector2(15.6,2.),Vector2(19.3,2.4),Vector2(13.8,5.2),Vector2(18.3,5.5)]:
		_in(p,"acad_round",at.x,at.y)
		for a: float in ([.3,3.3] if at.x<16. else [1.7,4.6,3.1]): _loose(p,"acad_chair",at.x-sin(a)*.62,at.y-cos(a)*.62,a)
	p.put("court_bin",12.4,0.,9.2,0,BIN)
	_in(p,"acad_plant",20.9,8.9)
	p.block(Vector2(NAVE+.3,WIDE-.3),Vector2(0.,.006),Vector2(.3,9.6),"acad_floor",false,false)
	screen("acad_today",p.frame()*Transform3D(Basis(Vector3.UP,PI),Vector3(13.95,1.62,9.655)),Vector2(.72,1.0),560)

	_garden(p)

# Its terrace to the south with a table or two in the sun, the porch to the sea, and the ways to both.
func _garden(p: Plot) -> void:
	pave(Rect2(64.,96.,44.,14.),"court_walk",false)
	pave(Rect2(82.6,110.,6.8,31.))
	pave(Rect2(56.,100.,8.,5.))
	p.block(Vector2(-WIDE,WIDE),Vector2(-.6,-.002),Vector2(LONG,56.),"pine_deck",false,false)
	for at: Vector2 in [Vector2(68.4,100.4),Vector2(73.4,99.6),Vector2(78.4,100.5),Vector2(94.8,99.6)]: own("acad_cafe",at.x,at.y,at.x*1.7)
	for at: Vector2 in [Vector2(70.2,46.4),Vector2(76.4,44.),Vector2(96.,43.8),Vector2(102.4,46.8)]: own("acad_cafe",at.x,at.y,at.x*2.3)
	for x: float in [80.6,86.,91.4]: bench(x,41.4)
	for x: float in [65.6,94.4]: bed(Rect2(x,40.2,12.,1.3))
	bed(Rect2(64.6,106.6,17.2,2.8))
	bed(Rect2(90.2,106.6,17.2,2.8))
	for x: float in [67.4,73.2,79.,93.,98.8,104.6]: tree(x,108.,.36)
	for x: float in [70.3,76.1,95.9,101.7]: put("court_seat",quarter(Vector3(x,LEVEL+.40,106.82),0),[],false)
	for i in 4: put("court_hoop",quarter(Vector3(98.4+.95*i,LEVEL,97.7),1),HOOP,false)
	own("acad_bike",98.65,97.8,.03)
	own("acad_bike",100.5,97.6,PI+.04)
	bin(80.8,97.2)
	bin(103.4,97.4)
	own("acad_fount",91.6,97.)
	for z: float in [118.,132.]:
		lamp_post(82.,z)
		lamp_post(90.,z-6.)
		bench(90.2,z-1.,1)
	for at: Vector2 in [Vector2(94.,119.),Vector2(96.8,128.),Vector2(76.6,123.),Vector2(71.4,117.6),Vector2(60.4,95.6),Vector2(58.6,84.),Vector2(59.6,70.),Vector2(58.,56.),Vector2(113.4,70.),Vector2(114.,56.),Vector2(104.,121.),Vector2(118.,112.),Vector2(127.,104.)]: tree(at.x,at.y)
	for x: float in [64.6,107.4]: lamp_post(x,40.8)
	lamp_post(60.,99.2)

# HER OWN ROOM

# One room under a steep little roof: a stove, a bed, a desk at the window to the sea, and a wall kept for what she brings back.
func _home() -> void:
	home = Plot.new(self,Vector3(120.,LEVEL,88.),3)
	var p := home
	var h := ROOM.x
	var d := ROOM.y
	var y := ROOM.z
	p.block(Vector2(-h,h),Vector2(-.6,0.),Vector2(0.,d),"room_floor",false)
	p.floor_(Vector2(-h,h+2.4),Vector2(-3.2,d+.4))
	p.room(Vector2(-h+.2,h-.2),4.2,Vector2(.2,d-.2))
	var wall := func(u: Vector2, up: Vector2, w: Vector2, inside: int) -> void:
		# Boards out and plaster in share its thickness; `inside` says which way the room is.
		p.block(u,up,w,"acad_lap")
		var q := [Vector2(u.y,u.y+.012),w] if inside==1 else [Vector2(u.x-.012,u.x),w] if inside==-1 else [u,Vector2(w.y,w.y+.012)] if inside==2 else [u,Vector2(w.x-.012,w.x)]
		p.block(q[0],up,q[1],"room_wall",false,false)
	# Front, with its door and one small window.
	wall.call(Vector2(-h,-1.06),Vector2(0.,y),Vector2(0.,.2),2)
	wall.call(Vector2(1.06,2.2),Vector2(0.,y),Vector2(0.,.2),2)
	wall.call(Vector2(2.2,3.2),Vector2(0.,1.15),Vector2(0.,.2),2)
	wall.call(Vector2(3.2,h),Vector2(0.,y),Vector2(0.,.2),2)
	p.block(Vector2(-1.06,1.06),Vector2(2.2,y),Vector2(0.,.2),"acad_lap",false)
	p.block(Vector2(2.2,3.2),Vector2(2.2,y),Vector2(0.,.2),"acad_lap",false)
	for u: Vector2 in [Vector2(-1.06,1.06),Vector2(2.2,3.2)]: p.block(u,Vector2(2.2,y),Vector2(.2,.212),"room_wall",false,false)
	glaze(p,Vector2(2.2,3.2),Vector2(1.15,2.2),.1,false,1.,.05)
	_door(p,0.,.1,1.05,2.2)
	# Back and the landward side are solid; the side to the sea is a window.
	wall.call(Vector2(-h,h),Vector2(0.,y),Vector2(d-.2,d),-2)
	wall.call(Vector2(-h,-h+.2),Vector2(0.,y),Vector2(.2,d-.2),1)
	var view := HOME_VIEW
	wall.call(Vector2(h-.2,h),Vector2(0.,y),Vector2(.2,view.x),-1)
	wall.call(Vector2(h-.2,h),Vector2(0.,y),Vector2(view.y,d-.2),-1)
	wall.call(Vector2(h-.2,h),Vector2(0.,.62),view,-1)
	p.block(Vector2(h-.2,h),Vector2(2.45,y),view,"acad_lap",false)
	p.block(Vector2(h-.212,h-.2),Vector2(2.45,y),view,"room_wall",false,false)
	glaze(p,view,Vector2(.62,2.45),h-.1,true,1.6,.05)
	# What is in it.
	_in(p,"acad_bed",-2.72,d-.24,2)
	_in(p,"acad_galley",-h+.215,2.1,1)
	_in(p,"acad_hooks",-1.85,.215,0)
	_in(p,"acad_stove",1.6,.72,0)
	_loose(p,"acad_easy",2.8,1.5,-.95)
	_in(p,"acad_work",h-.215,3.12,3)
	_loose(p,"acad_chair",2.3,3.1,1.75)
	p.put("room_shelf",h-.215,0.,5.02,3,[AABB(Vector3(-.90,0.,0.),Vector3(1.8,2.06,.36))],false)
	_in(p,"acad_pin",.3,d-.214,2,1.86)
	_in(p,"acad_shelf",.3,d-.214,2,1.02)
	_in(p,"acad_plant",2.35,d-.65)
	_in(p,"acad_side",-1.62,5.6)
	p.put("room_chart_stars",-h+.215,1.62,4.75,1,[AABB(Vector3(-.39,-.39,0.),Vector3(.78,.78,.026))],false)
	p.block(Vector2(-1.25,1.35),Vector2(0.,.012),Vector2(2.4,4.2),"acad_rug",false,false)
	p.block(Vector2(-.7,.7),Vector2(0.,.010),Vector2(.4,1.2),"room_mat",false,false)
	for w: float in [view.x+.22,view.y-.22]: p.put("acad_curtain",h-.30,2.56,w,3,boxes("acad_curtain"),false)
	lamps.append({"at": p.at(0.,2.2,3.1), "reach": 5.2, "power": 1.5})
	# The porch, a step up from the grass, and a deck round to the sea.
	p.block(Vector2(-h,h+2.4),Vector2(-.6,0.),Vector2(-2.6,0.),"pine_deck",false,false)
	p.block(Vector2(h,h+2.4),Vector2(-.6,0.),Vector2(0.,d),"pine_deck",false,false)
	for u: float in [-h+.1,h-.1]: p.block(Vector2(u-.06,u+.06),Vector2(0.,y),Vector2(-1.86,-1.74),"acad_lam")
	p.put("bench",h+1.7,0.,2.6,1,Finishes.BENCH)
	_in(p,"acad_paint",h+1.2,5.3,1)
	p.put("bench",2.5,0.,-.42,0,Finishes.BENCH)
	shelters.append(p.aabb(Vector2(-h-.4,h+.4),Vector2(0.,y),Vector2(-2.1,d+.4)))
	own("acad_bike",119.2,92.6,.05)
	# Its garden: a hedge between it and the way past, and herbs by the door.
	bed(Rect2(115.8,82.2,1.4,3.2))
	bed(Rect2(113.2,81.2,1.5,5.))
	pave(Rect2(108.,96.6,8.2,4.2),"court_walk")
	pave(Rect2(113.,86.5,4.4,10.1),"court_walk")
	tree(111.2,90.6)
	tree(112.6,78.)
	lamp_post(112.4,95.9)

# THE LECTURE HALL

# A low glass foyer across the front, and behind it a tall room whose floor climbs away from whoever is speaking.
func _lecture() -> void:
	lecture = Plot.new(self,Vector3(-56.,LEVEL,118.),1)
	var p := lecture
	var f := FOYER
	var a := HALL
	p.block(Vector2(-f.x,f.x),Vector2(-.6,0.),Vector2(0.,f.y),"acad_floor",false)
	p.floor_(Vector2(-f.x,f.x),Vector2(-.3,f.y))
	p.floor_(Vector2(-a.x,a.x),Vector2(f.y,a.y))
	p.room(Vector2(-f.x+.1,f.x-.1),f.z,Vector2(.1,f.y))
	p.room(Vector2(-a.x+.1,a.x-.1),a.z-.3,Vector2(f.y+.1,a.y-.1))
	p.block(Vector2(-f.x-.9,f.x+.9),Vector2(f.z+.02,f.z+.40),Vector2(-2.8,f.y-.24),"shed_roof",false)
	p.pair(Vector2(a.x,f.x+.9),Vector2(f.z+.02,f.z+.40),Vector2(f.y-.24,f.y+.3),"shed_roof",false)
	p.block(Vector2(-f.x-.87,f.x+.87),Vector2(f.z,f.z+.02),Vector2(-2.77,f.y-.24),"room_soffit",false,false)
	glaze(p,Vector2(-f.x,f.x),Vector2(0.,f.z),.12,false,2.,.16,Vector2(-1.82,1.82))
	_door(p,0.,.12,1.8)
	for u: float in [-1.82,1.82]: p.block(Vector2(u-.05,u+.05),Vector2(0.,2.5),Vector2(0.,.24),"acad_lam")
	for i in 5: p.pair(Vector2(4.*i+2.-.07,4.*i+2.+.07),Vector2(0.,f.z),Vector2(-2.27,-2.13),"acad_lam")
	p.pair(Vector2(f.x-.24,f.x),Vector2(0.,f.z),Vector2(0.,f.y),"pine_clad")
	p.pair(Vector2(f.x-.27,f.x-.24),Vector2(0.,f.z),Vector2(.24,f.y-.24),"acad_white",true,false)
	p.pair(Vector2(a.x,f.x),Vector2(0.,f.z),Vector2(f.y-.24,f.y),"pine_clad")
	p.pair(Vector2(a.x,f.x-.24),Vector2(0.,f.z),Vector2(f.y-.27,f.y-.24),"acad_white",true,false)
	# The hall: slats below, felt above, and a way in on either side of the screen.
	var gap := Vector2(6.1,8.3)
	p.block(Vector2(-gap.x,gap.x),Vector2(0.,a.z),Vector2(f.y-.24,f.y),"acad_white")
	p.pair(Vector2(gap.y,a.x),Vector2(0.,a.z),Vector2(f.y-.24,f.y),"acad_white")
	p.pair(gap,Vector2(2.5,a.z),Vector2(f.y-.24,f.y),"acad_white",false)
	p.pair(Vector2(a.x-.3,a.x),Vector2(0.,a.z),Vector2(f.y-.24,a.y),"pine_clad")
	p.block(Vector2(-a.x,a.x),Vector2(0.,a.z),Vector2(a.y-.3,a.y),"pine_clad")
	p.pair(Vector2(a.x-.36,a.x-.3),Vector2(0.,4.2),Vector2(f.y,a.y-.3),"acad_slat",true,false)
	p.pair(Vector2(a.x-.33,a.x-.3),Vector2(4.2,a.z-.3),Vector2(f.y,a.y-.3),"acad_dusk",false,false)
	p.block(Vector2(-a.x+.3,a.x-.3),Vector2(0.,a.z-.3),Vector2(a.y-.36,a.y-.3),"acad_slat",true,false)
	p.block(Vector2(-a.x-.15,a.x+.15),Vector2(a.z,a.z+.4),Vector2(f.y-.4,a.y+.15),"shed_roof",false)
	p.block(Vector2(-a.x+.3,a.x-.3),Vector2(a.z-.05,a.z),Vector2(f.y,a.y-.3),"acad_dark",false,false)
	for u: float in [-7.2,7.2]:
		p.put("acad_curtain",u-.78*signf(u),2.52,f.y+.10,0,boxes("acad_curtain"),false)
	_stage(p)
	_foyer(p)

func _stage(p: Plot) -> void:
	var a := HALL
	var back := FOYER.y
	p.block(Vector2(-5.9,5.9),Vector2(-.02,.012),Vector2(back+.3,SEATS.x-1.4),"room_floor",false,false)
	p.block(Vector2(-4.1,4.1),Vector2(1.35,6.05),Vector2(back,back+.10),"acad_dark",false,false)
	screen("acad_stage",p.frame()*Transform3D(Basis.IDENTITY,Vector3(0.,3.7,back+.106)),Vector2(8.,4.5),1280,.95)
	_in(p,"acad_demo",.9,back+2.6)
	_loose(p,"acad_lectern",-3.7,back+2.5,.32)
	put("ctrl_chair",p.frame()*Transform3D(Basis(Vector3.UP,.5),Vector3(3.6,0.,back+1.4)),LaunchPark.CHAIR,false)
	# Rows of seats that climb, an aisle up the middle and one along each wall.
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	for row in 9:
		var w := SEATS.x+.5+1.42*row
		for i in 20:
			var u := (.62*(i%10)+1.15)*(-1. if i<10 else 1.)
			var id := "acad_seat_b" if rng.randf()<.07 else "acad_seat"
			p.put(id,u,rake(w),w,2,boxes(id),false)
	# Where the light and the sound are seen to, behind the last row.
	p.block(Vector2(-2.6,2.6),Vector2(rake(99.),rake(99.)+1.05),Vector2(29.,29.08),"acad_slat")
	p.put("ctrl_table",0.,rake(99.),29.75,0,[AABB(Vector3(-1.4,0.,-.61),Vector3(2.8,.86,1.22))])
	for u: float in [-.5,.55]: p.put("ctrl_monitor",u,rake(99.)+.95,29.62,2,[],false)
	p.pair(Vector2(a.x-.52,a.x-.36),Vector2(0.,0.02),Vector2(back+4.,a.y-1.),"brass",false,false)
	p.put("court_exit",-7.2,2.72,back+.04,0,[],false)
	p.put("court_exit",7.2,2.72,back+.04,0,[],false)
	# Bulbs, not strips: in a room this dark a strip's cost buys nothing.
	for w: float in [14.5,23.5]: lamps.append({"at": p.at(0.,6.4,w), "reach": 15., "power": 2.6})

func _foyer(p: Plot) -> void:
	var back := FOYER.y-.27
	lamps.append({"at": p.at(0.,FOYER.z-.08,4.6), "reach": 6.5, "long": 34., "power": 30.})
	p.block(Vector2(-1.9,1.9),Vector2(0.,.008),Vector2(.6,2.8),"court_mat",false,false)
	screen("clock",p.frame()*Transform3D(Basis(Vector3.UP,PI),Vector3(9.9,2.55,back-.012)),Vector2(.56,.56),280)
	# What is on, over the way in; then the course, a board to each of its eight parts.
	screen("acad_board",p.frame()*Transform3D(Basis(Vector3.UP,PI),Vector3(0.,1.95,back+.018)),Vector2(4.8,1.8),1200)
	p.block(Vector2(-2.46,2.46),Vector2(.99,2.91),Vector2(back+.022,back+.03),"court_frame",false,false)
	for i in 8:
		var u := (11.2+2.*(i%4))*(1. if i>=4 else -1.)
		screen("acad_part%d" % i,p.frame()*Transform3D(Basis(Vector3.UP,PI),Vector3(u,1.72,back-.036)),Vector2(1.2,1.8),600,.9)
		p.block(Vector2(u-.64,u+.64),Vector2(.78,2.66),Vector2(back-.03,back),"court_frame",false,false)
	for u: float in [-4.35,4.35]: _in(p,"acad_coats",u,FOYER.y-.245,2)
	for u: float in [-12.2,-16.2,12.2,16.2]: p.put("bench",u,0.,5.6,0,Finishes.BENCH)
	for at: Vector2 in [Vector2(-7.6,3.3),Vector2(8.2,2.8),Vector2(5.,2.4),Vector2(-18.,2.2)]:
		_in(p,"acad_round",at.x,at.y)
		for k in 2: _loose(p,"acad_chair",at.x+(.66 if k else -.62),at.y+.12*k,-PI*.5 if k else PI*.5+.25)
	for u: float in [-19.1,19.1,-10.2,10.3]: _in(p,"acad_plant",u,.9)
	# Somewhere to read until it begins.
	p.block(Vector2(12.2,17.4),Vector2(0.,.012),Vector2(1.2,4.2),"acad_rug",false,false)
	for q: Vector3 in [Vector3(13.,2.,1.2),Vector3(13.2,3.6,1.9),Vector3(16.6,1.9,-1.3),Vector3(16.5,3.5,-1.9)]: _loose(p,"acad_easy",q.x,q.y,q.z)
	_in(p,"acad_side",14.8,2.7)
	_in(p,"acad_lamp",17.9,2.6,3)
	_in(p,"acad_low",-14.4,2.2)
	_in(p,"acad_rack",-11.4,1.3,0)
	_in(p,"acad_plant",18.9,3.4)
	_in(p,"acad_fount",19.3,5.2,3)
	for side: float in [-1.,1.]: p.put("court_door",side*(FOYER.x-.27),0.,7.2,1 if side<0. else 3,[AABB(Vector3(-.54,0.,0.),Vector3(1.08,2.16,.13))])
	p.put("court_door",-FOYER.x+.27,0.,3.8,1,[AABB(Vector3(-.54,0.,0.),Vector3(1.08,2.16,.13))])
	p.put("court_ext",-9.9,0.,back,2,[AABB(Vector3(-.11,.48,0.),Vector3(.21,1.12,.20))])
	p.put("court_bin",9.9,0.,back-.3,0,BIN)
	p.put("court_exit",0.,2.9,.3,0,[],false)

# THE PLANETARIUM

# A drum with a sky in it. Two doors with a turn between them keep the day out.
func _planetarium() -> void:
	var c := PLANET
	block(Vector2(c.x-11.,c.x+11.),Vector2(LEVEL-.6,LEVEL-.004),Vector2(c.z-11.,c.z+11.),"",false,false)
	floors.append(Rect2(c.x-10.,c.z-10.,20.,20.))
	rooms.append(AABB(c+Vector3(-10.4,-.2,-10.4),Vector3(20.8,12.4,20.8)))
	for i in 132:
		var a := TAU*(i+.5)/132.
		var at := c+Vector3(cos(a),0.,sin(a))*10.6
		if at.z>c.z and absf(at.x-c.x)<1.3: continue
		block(Vector2(at.x-.25,at.x+.25),Vector2(LEVEL,LEVEL+4.),Vector2(at.z-.25,at.z+.25),"")
	# The lobby.
	var y := Vector2(LEVEL,LEVEL+3.)
	var z := Vector2(c.z+10.2,c.z+15.4)
	floors.append(Rect2(c.x-3.6,c.z+9.6,7.2,6.4))
	block(Vector2(c.x-3.8,c.x+3.8),Vector2(LEVEL-.6,LEVEL),Vector2(c.z+9.6,z.y),"acad_carpet",false,false)
	for side: float in [-1.,1.]: block(Vector2(minf(side*3.5,side*3.8)+c.x,maxf(side*3.5,side*3.8)+c.x),y,z,"court_wall")
	for x: Vector2 in [Vector2(-3.8,-1.22),Vector2(1.22,3.8)]: block(x+Vector2.ONE*c.x,y,Vector2(z.y-.24,z.y),"court_wall")
	block(Vector2(c.x-1.22,c.x+1.22),Vector2(LEVEL+2.42,y.y),Vector2(z.y-.24,z.y),"court_wall",false)
	block(Vector2(c.x-4.1,c.x+4.1),Vector2(y.y,y.y+.3),Vector2(z.x,z.y+1.6),"shed_roof",false)
	block(Vector2(c.x-1.7,c.x+1.7),Vector2(LEVEL,LEVEL+2.7),Vector2(c.z+12.4,c.z+12.5),"acad_slat")
	for side: float in [-1.,1.]: block(Vector2(minf(side*3.44,side*3.5)+c.x,maxf(side*3.44,side*3.5)+c.x),Vector2(LEVEL,LEVEL+2.98),Vector2(c.z+10.9,z.y-.24),"acad_slat",false,false)
	block(Vector2(c.x-3.5,c.x+3.5),Vector2(LEVEL+2.96,LEVEL+3.),Vector2(c.z+10.6,z.y-.24),"acad_white",false,false)
	lamps.append({"at": c+Vector3(0.,2.7,14.), "reach": 5.5, "power": 1.6})
	rooms.append(AABB(Vector3(c.x-3.5,LEVEL-.2,c.z+10.9),Vector3(7.,3.2,4.3)))
	var door := Gate.new(Vector3(c.x,LEVEL,z.y-.12),1.2,false,2.4)
	door.kind = "annex"
	gates.append(door)
	put("bench",quarter(Vector3(c.x-3.1,LEVEL,c.z+13.9),1),Finishes.BENCH)
	screen("acad_sky",Transform3D(Basis.IDENTITY,Vector3(c.x,LEVEL+1.6,c.z+12.512)),Vector2(1.5,1.),720,1.8)
	for x: float in [-1.28,1.28]: put("acad_curtain",quarter(Vector3(c.x+x*1.28,LEVEL+2.52,c.z+10.05),0),boxes("acad_curtain"),false)
	# Just enough to find a seat by.
	lamps.append({"at": c+Vector3.UP*3.4, "reach": 13., "power": 3.2})
	# Three rings of seats round the projector, and three ways through them.
	own("acad_star",c.x,c.z,.6109)
	for ring_: Vector2 in [Vector2(3.9,20.),Vector2(5.75,30.),Vector2(7.6,40.)]:
		for i in int(ring_.y):
			var a := TAU*(i+.5)/ring_.y
			var way := Vector3(cos(a),0.,sin(a))
			if [PI*.5,PI*.5+TAU/3.,PI*.5-TAU/3.].any(func(q: float) -> bool: return absf(angle_difference(a,q))*ring_.x<1.05): continue
			own("acad_recline",c.x+way.x*ring_.x,c.z+way.z*ring_.x,atan2(-way.x,-way.z))
	own("acad_console",c.x-8.4,c.z+2.6,-1.25)
	put("ctrl_chair",Transform3D(Basis(Vector3.UP,1.9),Vector3(c.x-9.15,LEVEL,c.z+2.85)),LaunchPark.CHAIR,false)
	screen("acad_up",Transform3D(Basis(Vector3.UP,-1.25)*Basis(Vector3.RIGHT,-.87),Vector3(c.x-8.4,LEVEL,c.z+2.6)+Basis(Vector3.UP,-1.25)*Vector3(-.28,.906,-.225)),Vector2(.80,.27),720,1.1)
	put("bench",quarter(c+Vector3(9.95,0.,0.),1),Finishes.BENCH)
	put("bench",quarter(c+Vector3(0.,0.,-9.95),0),Finishes.BENCH)

# THE GROUNDS BETWEEN

# From the long walk through the west hedge: the way to the lecture hall, its court, and the planetarium's garden.
func _west() -> void:
	pave(Rect2(-44.4,115.,41.4,6.))
	pave(Rect2(-56.,96.,11.1,44.))
	pave(Rect2(-74.,79.4,4.,5.))
	pave(Rect2(-74.,84.4,29.1,4.4))
	pave(Rect2(-49.3,88.8,4.4,7.2))
	floors.append(Rect2(-80.,78.9,35.1,17.1))
	floors.append(Rect2(-45.,WEST.x,1.1,WEST.y-WEST.x))
	for i in 3:
		tree(-36.+13.*i,111.2)
		tree(-30.+13.*i,124.8)
	for x: float in [-38.,-22.,-9.]:
		bench(x,114.2,0)
		lamp_post(x+3.,122.)
	for x: float in [-30.,-15.]: bench(x,121.8,2)
	bin(-20.2,114.2)
	bin(-46.2,111.6)
	# The court: beds with a tree to each, seats at their edges, and where bicycles are left.
	for z: float in [99.,127.]:
		bed(Rect2(-51.6,z,4.4,9.))
		tree(-49.4,z+2.6,.36)
		tree(-49.4,z+6.6,.36)
		put("court_seat",quarter(Vector3(-51.4,LEVEL+.38,z+4.5),1),[],false)
		put("court_seat",quarter(Vector3(-47.4,LEVEL+.38,z+4.5),1),[],false)
	for z: float in [112.6,124.2]: lamp_post(-46.,z)
	for i in 5: put("court_hoop",quarter(Vector3(-54.6,LEVEL,137.8-.9*i),0),HOOP,false)
	own("acad_bike",-54.35,137.35,PI*.5+.03)
	own("acad_bike",-54.5,134.6,-PI*.5+.05)
	own("acad_dial",-50.4,111.2,PI-deg_to_rad(35.))
	# The garden before the planetarium, and somewhere to wait there.
	for x: float in [-66.,-56.]:
		bench(x,89.6,2)
		lamp_post(x+5.,83.7)
	bed(Rect2(-68.6,80.,8.,3.2))
	bed(Rect2(-59.4,80.,8.4,3.2))
	bench(-76.8,86.6,1)
	bin(-75.4,83.)
	for at: Vector2 in [Vector2(-63.,92.4),Vector2(-52.5,92.6),Vector2(-78.4,91.),Vector2(-57.,75.),Vector2(-49.,74.),Vector2(-54.,68.),Vector2(-88.,80.),Vector2(-56.,57.)]: tree(at.x,at.y)
	# Hedges all round it.
	hedge(Rect2(-68.2,78.1,23.3,.9))
	hedge(Rect2(-79.4,77.9,3.6,.9),1.7)
	hedge(Rect2(-80.3,77.9,.9,17.4))
	hedge(Rect2(-80.3,94.4,30.1,.9))
	hedge(Rect2(-57.,95.3,.9,2.7),1.7)
	hedge(Rect2(-57.,138.,.9,2.9),1.7)
	hedge(Rect2(-57.,140.,13.,.9))

# Where the island road ends: a circle to turn in, bays for cars, a shelter for the bus, and the way through the hedge.
func _arrival() -> void:
	floors.append(Rect2(66.,262.4,62.,END-262.4+1.))
	block(Vector2(66.,101.6),Vector2(LEVEL-.6,LEVEL-.004),Vector2(276.,293.),"asphalt",false,false)
	block(Vector2(94.,113.),Vector2(LEVEL-.6,LEVEL-.004),Vector2(272.75,276.),"asphalt",false,false)
	block(Vector2(101.6,106.),Vector2(LEVEL-.6,LEVEL-.004),Vector2(280.,288.),"asphalt",false,false)
	pave(Rect2(98.,276.,2.8,5.))
	block(Vector2(112.,125.7),Vector2(LEVEL-.6,LEVEL-.004),Vector2(275.,302.),"asphalt",false,false)
	pave(Rect2(66.,269.,47.,3.6))
	pave(Rect2(104.,215.,6.,54.))
	for z: Vector2 in [Vector2(276.,281.),Vector2(288.,293.)]:
		for i in 11:
			var x := 69.+2.7*i
			if i==5: continue
			bays.append({"id": "bay", "at": Vector3(x,LEVEL,.5*(z.x+z.y)), "yaw": 0. if z.x<280. else PI, "taken": i%3!=1, "wide": z.x<280. and i>8})
	bays.append({"id": "bus", "at": Vector3(105.4,LEVEL,274.5), "yaw": PI*.5})
	for z: float in [276.,288.]:
		bed(Rect2(81.35,z+.1,2.3,4.7))
		tree(82.5,z+2.4,.36)
	# The shelter, its back to the hedge.
	var s := Vector3(98.2,LEVEL,267.6)
	pave(Rect2(94.6,265.6,7.2,3.4))
	for x: float in [-2.9,2.9]:
		for z: float in [-1.,.95]: block(Vector2(s.x+x-.05,s.x+x+.05),Vector2(LEVEL,LEVEL+2.45),Vector2(s.z+z-.05,s.z+z+.05),"court_frame",true,false)
		block(Vector2(s.x+x-.012,s.x+x+.012),Vector2(LEVEL+.2,LEVEL+2.2),Vector2(s.z-.95,s.z+.3),"glass",true,false)
	block(Vector2(s.x-2.85,s.x+2.85),Vector2(LEVEL+.2,LEVEL+2.2),Vector2(s.z-1.012,s.z-.988),"glass",true,false)
	block(Vector2(s.x-3.4,s.x+3.4),Vector2(LEVEL+2.45,LEVEL+2.58),Vector2(s.z-1.4,s.z+1.6),"court_flash",false)
	block(Vector2(s.x-3.35,s.x+3.35),Vector2(LEVEL+2.43,LEVEL+2.45),Vector2(s.z-1.35,s.z+1.55),"acad_lam",false,false)
	bench(s.x-1.2,s.z-.62)
	bench(s.x+1.2,s.z-.62)
	block(Vector2(s.x-.66,s.x+.66),Vector2(LEVEL+2.02,LEVEL+2.42),Vector2(s.z+1.24,s.z+1.34),"court_frame",false,false)
	screen("acad_trains",Transform3D(Basis.IDENTITY,s+Vector3(0.,2.22,1.352)),Vector2(1.24,.34),800,1.2)
	bin(102.6,267.8)
	# The map stands where the paths meet.
	block(Vector2(111.0,112.0),Vector2(LEVEL,LEVEL+2.2),Vector2(267.62,267.72),"court_frame")
	screen("map",Transform3D(Basis.IDENTITY,Vector3(111.5,LEVEL+1.38,267.728)),Vector2(.90,1.5),600)
	for i in 6: put("court_hoop",quarter(Vector3(88.2+.95*i,LEVEL,267.8),1),HOOP,false)
	for row: Array in [[88.45,267.7,.04],[91.3,267.9,PI-.03],[92.2,267.75,.02]]: own("acad_bike",row[0],row[1],row[2])
	bench(80.,268.2)
	bench(74.,268.2)
	bench(115.6,268.6)
	bin(77.,268.)
	for x: float in [72.,86.4,103.,113.6]: lamp_post(x,273.2 if x<100. else 268.)
	for x: float in [70.6,84.,96.]: lamp_post(x,294.)
	for at: Vector2 in [Vector2(70.,265.8),Vector2(77.,265.4),Vector2(84.6,265.8),Vector2(117.6,265.6),Vector2(124.4,267.),Vector2(72.,297.),Vector2(80.,298.),Vector2(90.,296.8),Vector2(99.,298.),Vector2(107.6,298.4)]: tree(at.x,at.y)
	tree(112.,283.4)
	for z: float in [222.,234.,246.,258.]:
		lamp_post(103.2 if int(z)%24==6 else 110.8,z)
		if z>222.: bench(110.9 if int(z)%24==6 else 103.1,z-3.,1)
	hedge(Rect2(65.1,262.,.9,39.))
	hedge(Rect2(66.,300.1,51.,.9))
	hedge(Rect2(127.2,262.9,.9,38.1))

# WHAT ITS SCREENS SAY

func tell(show: String, campus: Campus) -> Variant:
	return Shows.tell(show,campus,self)

func paint(show: String, sheet: Sheet, told: Variant) -> void:
	Shows.paint(show,sheet,told,self)

func dress(campus: Campus, node: Node3D) -> void:
	Dress.dress(campus,self,node)
