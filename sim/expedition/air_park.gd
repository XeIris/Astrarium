class_name AirPark
extends District

# The airport: from the station a forecourt and a long terminal that is open to walk through, and beyond it the apron,
# with airliners at their stands, the control tower, two hangars, and the taxiway (Roads.taxi) that leaves its far end.

const OWN := {
	"air_white": {"map": "paint", "tint": "dcdbd5", "gloss": .30, "tile": 3., "drift": .03},
	"air_grey": {"map": "paint", "tint": "959b9d", "gloss": .46, "drift": .06, "grime": .06},
	"air_alu": {"map": "brushed", "tint": "b6b9ba", "gloss": .34, "metal": 1., "drift": .06},
	"air_burnt": {"map": "brushed", "tint": "5f574f", "gloss": .44, "metal": 1., "drift": .14},
	"air_dark": {"map": "paint", "tint": "2b2f32", "gloss": .52},
	"air_seam": {"map": "paint", "tint": "858d90", "gloss": .5},
	"air_red": {"map": "paint", "tint": "a3301f", "gloss": .35},
	"air_orange": {"map": "paint", "tint": "c4561d", "gloss": .55, "grime": .1},
	"air_vehicle": {"map": "paint", "tint": "c99d2f", "gloss": .42, "bare": ["7d776a",.4], "grime": .10},
	"air_livery_a": {"map": "paint", "tint": "1f5a73", "gloss": .30},
	"air_livery_b": {"map": "paint", "tint": "a8482a", "gloss": .30},
	"air_livery_c": {"map": "paint", "tint": "3b6650", "gloss": .34},
	"air_livery_d": {"map": "paint", "tint": "bd8c2c", "gloss": .30},
	"air_livery_e": {"map": "paint", "tint": "8b9482", "gloss": .70, "drift": .10},
	"air_ribbed": {"map": "works_rib", "tile": .9, "tint": "c6c8c5", "gloss": .48, "drift": .06, "grime": .08},
	"air_folds": {"map": "cloth", "tint": "34383c", "gloss": .92, "spec": .2},
	"air_grate": {"map": "court_grating", "tile": .3, "tint": "6a6f71", "gloss": .55},
	"air_base": {"map": "concrete", "tint": "8a857c", "gloss": .80, "drift": .07, "grime": .14},
	"air_pale": {"map": "plaster", "tint": "cdc7bb", "gloss": .70, "relief": .5, "drift": .05},
	"air_shaft": {"map": "concrete", "tint": "bfb9ae", "gloss": .78, "relief": .7, "drift": .08, "grime": .10},
	"air_carpet": {"map": "carpet", "tint": "3f4a50", "gloss": .98, "spec": .15},
	"air_roof": {"map": "paint", "tint": "a9afb0", "gloss": .44, "drift": .06},
	"air_lining": {"shader": "lining", "map": "hall_slat", "tile": .6, "depth": 1., "tint": "d8d2c6", "gloss": .50, "vary": .02, "drift": .03,
		"slot": 11., "lit": Vector3(5.1,.06,.09)},
	"air_floor": {"map": "terrazzo", "tile": .46, "depth": .75, "tint": "b9b2a5", "gloss": .24, "slab": Vector2(2.,2.), "joint": .002, "vary": .02, "lip": 0., "heave": .001, "fill": "8a7347"},
	"air_inlay": {"map": "terrazzo", "tile": .46, "depth": .75, "tint": "6d7270", "gloss": .24, "slab": Vector2(2.,2.), "joint": .002, "vary": .02, "lip": 0., "heave": .001, "fill": "8a7347"},
	"air_beacon": {"light": Color(1.9,.10,.05)},
	"air_oak": {"map": "wood", "tint": "a9845c", "gloss": .50, "vary": .08, "bare": ["c2a27a",.3], "rubbed": .40},
	"air_case_red": {"map": "paint", "tint": "93382a", "gloss": .36, "bare": ["b06a5c",.4]},
	"air_case_blue": {"map": "paint", "tint": "33536b", "gloss": .34, "bare": ["6c8596",.4]},
	"air_case_sand": {"map": "paint", "tint": "bfa98a", "gloss": .42, "bare": ["d8c8b0",.4]},
	"air_bake": {"map": "concrete", "tile": .4, "tint": "a56a34", "gloss": .62},
	"air_cake": {"map": "concrete", "tile": .4, "tint": "6b4128", "gloss": .55},
	"air_bag": {"map": "concrete", "tile": .8, "tint": "967650", "gloss": .92, "relief": .3},
	"air_bottle": {"map": "paint", "tint": "2f4a38", "gloss": .12, "depth": 0.},
}
const MODELS: Array[String] = ["air_liner","air_paint_a","air_paint_b","air_paint_c","air_paint_d","air_paint_e","air_bridge","air_node","air_gate","air_tug","air_cart","air_loader",
	"air_bowser","air_stairs","air_cone","air_mast","air_tower","air_rib","air_bay","air_gable","air_desk","air_board","air_kiosk","air_seats","air_case","air_cases","air_trolley","air_rope",
	"air_carousel","air_coffee","air_table","air_chair","air_fig","air_stand"]
## What stops her at each, in its own metres.
const COWLS := [AABB(Vector3(4.45,.60,.0),Vector3(2.3,2.3,4.88)),AABB(Vector3(-6.75,.60,.0),Vector3(2.3,2.3,4.88))]
const SOLID := {
	"air_liner": [AABB(Vector3(-1.98,1.30,-20.),Vector3(3.96,4.2,36.)),AABB(Vector3(2.0,0.,-1.6),Vector3(1.05,2.3,1.25)),AABB(Vector3(-3.05,0.,-1.6),Vector3(1.05,2.3,1.25)),
		AABB(Vector3(-.42,0.,10.5),Vector3(.84,1.8,1.6)),AABB(Vector3(4.45,.60,.0),Vector3(2.3,2.3,5.)),AABB(Vector3(-6.75,.60,.0),Vector3(2.3,2.3,5.))],
	"air_bridge": [AABB(Vector3(-1.5,2.55,0.),Vector3(3.,2.8,33.)),AABB(Vector3(-2.,2.5,32.7),Vector3(4.6,3.2,3.7)),AABB(Vector3(-.65,0.,11.25),Vector3(1.3,2.6,1.3)),
		AABB(Vector3(-2.0,0.,27.9),Vector3(4.,2.7,1.05)),AABB(Vector3(-2.96,0.,27.8),Vector3(1.1,2.9,5.5))],
	"air_node": [AABB(Vector3(-2.7,0.,0.),Vector3(5.4,6.2,3.7))],
	"air_gate": [AABB(Vector3(-1.80,0.,-.32),Vector3(3.60,3.8,.62)),AABB(Vector3(2.02,0.,-1.76),Vector3(1.46,1.45,.78))],
	"air_tug": [AABB(Vector3(-.67,0.,-1.48),Vector3(1.34,2.1,2.82))],
	"air_cart": [AABB(Vector3(-.76,0.,-1.40),Vector3(1.52,2.,2.80)),AABB(Vector3(-.06,0.,1.3),Vector3(.12,.6,.8))],
	"air_loader": [AABB(Vector3(-1.,0.,-3.4),Vector3(1.8,1.7,4.8)),AABB(Vector3(-.10,1.2,1.3),Vector3(.92,1.6,2.35))],
	"air_bowser": [AABB(Vector3(-1.40,0.,-4.46),Vector3(2.8,3.,8.92))],
	"air_stairs": [AABB(Vector3(-.90,0.,-2.86),Vector3(1.8,3.7,5.38))],
	"air_cone": [AABB(Vector3(-.18,0.,-.18),Vector3(.36,.7,.36))],
	"air_mast": [AABB(Vector3(-.42,0.,-.42),Vector3(.84,6.,.84))],
	"air_tower": [AABB(Vector3(-11.05,0.,-7.05),Vector3(22.1,4.8,14.1)),AABB(Vector3(-3.5,4.8,-3.5),Vector3(7.,33.,7.)),AABB(Vector3(-6.3,37.5,-6.3),Vector3(12.6,5.6,12.6))],
	"air_rib": [AABB(Vector3(-.2,0.,.56),Vector3(.4,11.,.4)),AABB(Vector3(-.2,0.,45.04),Vector3(.4,11.,.4))],
	"air_desk": [AABB(Vector3(-1.70,0.,-.80),Vector3(1.86,1.2,.98)),AABB(Vector3(.12,0.,-1.12),Vector3(1.02,.70,2.02)),AABB(Vector3(-1.70,0.,.82),Vector3(3.4,.55,.92))],
	"air_board": [AABB(Vector3(-6.85,0.,-.16),Vector3(13.7,3.6,.28))],
	"air_kiosk": [AABB(Vector3(-.27,0.,-.24),Vector3(.54,1.52,.48))],
	"air_seats": [AABB(Vector3(-1.35,0.,-.38),Vector3(2.7,.93,.67))],
	"air_case": [AABB(Vector3(-.24,0.,-.15),Vector3(.50,.78,.30))],
	"air_cases": [AABB(Vector3(-.66,0.,-.17),Vector3(1.54,.73,.39))],
	"air_trolley": [AABB(Vector3(-.29,0.,-.49),Vector3(.58,1.01,.96))],
	"air_rope": [AABB(Vector3(-.17,0.,-.17),Vector3(.34,1.01,.34)),AABB(Vector3(.0,0.,-.04),Vector3(1.8,1.,.08)),AABB(Vector3(1.63,0.,-.17),Vector3(.34,1.01,.34))],
	"air_carousel": [AABB(Vector3(-4.27,0.,-2.0),Vector3(8.54,1.16,4.)),AABB(Vector3(-3.2,0.,-2.57),Vector3(6.4,.9,5.14))],
	"air_coffee": [AABB(Vector3(-3.08,0.,-.90),Vector3(6.16,1.66,.94)),AABB(Vector3(-3.05,0.,.60),Vector3(6.1,3.,.76))],
	"air_table": [AABB(Vector3(-.36,0.,-.36),Vector3(.72,.80,.72))],
	"air_chair": [AABB(Vector3(-.24,0.,-.27),Vector3(.48,.82,.52))],
	"air_fig": [AABB(Vector3(-1.02,0.,-1.02),Vector3(2.04,.52,2.04)),AABB(Vector3(-.75,.4,-.75),Vector3(1.5,1.2,1.5))],
	"air_stand": [AABB(Vector3(-9.7,0.,-.1),Vector3(.2,5.4,.2)),AABB(Vector3(9.5,0.,-.1),Vector3(.2,5.4,.2))],
}
const HALF := 90.
const DEEP := 46.
const TALL := 12.5
## How far the vault's crown is over its springing, and how far apart its arches are (air_props.py).
const CROWN := 3.6
const BAY := 12.
const FRONT := 62.
const APRON := Rect2(-470.,20.,486.,400.)
## Where the bridges leave the terminal, along its front, and which airline's airliner is at each. One stand is free.
const GATES := [[-74.,"a"],[-34.5,""],[8.5,"b"],[47.5,"c"],[86.,"d"]]
## From a bridge to the middle of the airliner it serves.
const ASIDE := 4.6
const NOSE := -14.
const TOWER := Vector3(34.,0.,346.)
const FAR := [[AABB(Vector3(16.,0.,122.),Vector3(46.,13.,180.)),"shed_skin"],[AABB(Vector3(26.,13.,122.),Vector3(26.,2.6,180.)),"shed_skin"],[AABB(Vector3(30.5,0.,342.5),Vector3(7.,38.,7.)),"court_wall"],
	[AABB(Vector3(28.,37.6,340.),Vector3(12.,5.4,12.)),"court_wall"],
	[AABB(Vector3(-234.,0.,-32.),Vector3(68.,19.,52.)),"shed_skin"],[AABB(Vector3(-324.,0.,-32.),Vector3(68.,19.,52.)),"shed_skin"]]

func _init() -> void:
	super("air")

func _lay() -> void:
	bounce = 1.9
	pave(Rect2(FRONT,PAVED.x,STREET-4.-FRONT,PAVED.y-PAVED.x))
	car_park(Vector2(98.,STREET-4.),Vector2(286.,376.))
	pave(APRON,"road_runway")
	_terminal()
	for row: Array in GATES: _stand(212.+row[0],row[1])
	_q("air_tower",TOWER+Vector3.UP*LEVEL,1)
	pave(Rect2(TOWER.x-14.,TOWER.z-14.,28.,28.),"court_walk")
	pave(Rect2(TOWER.x+14.,TOWER.z-1.6,50.,3.2),"court_walk")
	for x: float in [-200.,-290.]:
		var p := Plot.new(self,Vector3(x,LEVEL,20.),2)
		sheds.append(Shed.lay(p,34.,52.,18.,{"bay": 10., "band": Vector2(9.,14.), "doors": [[0.,26.,14.,"open"]], "rear": [[-28.,1.5,2.7,"gate"]]}))
	# In the hangar, one in primer with steps at its doors.
	_airliner(Vector3(-200.,LEVEL,-8.),0,"e")
	_q("air_stairs",Vector3(-194.6,LEVEL,4.1),3)
	_q("air_stairs",Vector3(-205.4,LEVEL,-18.6),1)
	for z: float in [122.6,202.6,282.6]: _q("air_mast",Vector3(10.4,LEVEL,z),3)
	for z in [160.,184.,240.,264.]: tree(110.,z)
	# The forecourt: two groves with seats under them, and green along the terminal's foot between its doors.
	for z: float in [168.,256.]:
		for k: float in [-9.,0.,9.]:
			tree(82.,z+k)
			tree(92.,z+k+4.5)
		for k: float in [-4.5,4.5]:
			put("bench",quarter(Vector3(82.,LEVEL,z+k),1),Finishes.BENCH)
			put("bench",quarter(Vector3(92.,LEVEL,z+k+4.5),3),Finishes.BENCH)
	for z: Vector2 in [Vector2(124.,161.4),Vector2(170.6,207.4),Vector2(216.6,253.4),Vector2(262.6,300.)]: hedge(Vector2(FRONT+.75,z.x),Vector2(FRONT+.75,z.y),.85)
	for z in range(156,276,20): lamp_post(70.,z)

func _q(id: String, at: Vector3, quarters := 0) -> void:
	put(id,quarter(at,quarters),SOLID.get(id,[]),true)

func _airliner(at: Vector3, quarters: int, livery: String) -> void:
	_q("air_liner",at,quarters)
	put("air_paint_"+livery,quarter(at,quarters),COWLS,false)

# A stand: the stair and the bridge from the terminal, and the airliner with what loads and fuels it.
func _stand(z: float, livery: String) -> void:
	for id: String in ["air_node","air_bridge"]: _q(id,Vector3(FRONT-DEEP,LEVEL,z),3)
	var c := Vector3(NOSE-16.6,LEVEL,z+ASIDE)
	if livery=="":
		# Kept clear, its cones by the kerb and a tractor waiting.
		for k in 4: _q("air_cone",Vector3(8.+.6*k,LEVEL,z+7.4),0)
		_q("air_tug",Vector3(5.,LEVEL,z+10.),1)
		return
	_airliner(c,1,livery)
	# On its right, away from the bridge: a belt at the hold, carts that wait behind a tractor.
	_q("air_loader",c+Vector3(6.4,0.,5.9),2)
	for k in 3: _q("air_cart",c+Vector3(9.6+3.62*k,0.,8.6),3)
	_q("air_tug",c+Vector3(5.9,0.,8.6),3)
	if livery in ["a","c"]: _q("air_bowser",c+Vector3(-9.6,0.,-10.),1)
	else: _q("air_stairs",c+Vector3(-10.6,0.,-4.7),0)
	# Cones where a wing tip or an engine is easy to walk into.
	for at: Vector2 in [Vector2(-7.6,18.),Vector2(-7.6,-18.),Vector2(6.2,5.6),Vector2(6.2,-5.6),Vector2(-21.8,0.)]: _q("air_cone",c+Vector3(at.x,0.,at.y))

# A hall with its front on the forecourt and its back on the apron, under one vault with glass along its crown: desks, then places to
# sit in front of the glass, coffee at one end and bags at the other.
func _terminal() -> void:
	var p := Plot.new(self,Vector3(FRONT,LEVEL,212.),1)
	var gates_ := [[-46.,2.4,3.,"gate"],[0.,2.4,3.,"gate"],[46.,2.4,3.,"gate"]]
	# The ways out to the apron stand between the bridges.
	var rear := [[-54.,2.4,3.,"gate"],[0.,2.4,3.,"gate"],[26.,2.4,3.,"gate"]]
	sheds.append(Shed.lay(p,HALF,DEEP,TALL,{"bay": 11.5, "band": Vector2(1.2,10.5), "doors": gates_, "rear": rear, "roof": false, "floor": "air_floor", "base": "air_base", "skin": "air_pale", "frame": "air_white"}))
	rooms[-1] = p.aabb(Vector2(-HALF,HALF),Vector2(-.2,TALL+CROWN),Vector2(0.,DEEP))
	for i in roundi(2.*HALF/BAY): _in(p,"air_bay",-HALF+BAY*(i+.5),0.)
	for i in roundi(2.*HALF/BAY)-1: _in(p,"air_rib",-HALF+BAY*(i+1),0.)
	for side: float in [-1.,1.]: _in(p,"air_gable",side*(HALF-.18),0.)
	# Two rows of lamps in the planks, and one light for both.
	lamps.append({"at": p.at(0.,10.6,23.), "reach": 17., "long": 150., "power": 130., "turned": true})
	# What the masts' floodlights throw on the apron and the airliners' backs, ending short of the hall.
	lamps.append({"at": Vector3(-24.,LEVEL+18.,222.), "reach": 38., "long": 150., "power": 85., "turned": true})
	# A canopy over the kerb, on posts, boarded under.
	p.block(Vector2(-74.,74.),Vector2(5.2,5.5),Vector2(-9.,-.3),"shed_roof",false)
	p.block(Vector2(-73.8,73.8),Vector2(5.14,5.19),Vector2(-8.8,-.4),"court_soffit",false,false)
	for i in 10:
		p.block(Vector2(-72.2+16.*i,-71.8+16.*i),Vector2(0.,5.14),Vector2(-8.2,-7.8),"air_white",true,false)
		if i<9: p.block(Vector2(-65.6+16.*i,-62.4+16.*i),Vector2(5.11,5.13),Vector2(-4.7,-4.5),"lamp",false,false)
	# Boards over each way in, and a band for the name.
	for u: float in [-46.,0.,46.]:
		p.block(Vector2(u-2.7,u+2.7),Vector2(5.5,10.6),Vector2(-.05,.0),"court_soffit",false,false)
		p.block(Vector2(u-2.7,u+2.7),Vector2(3.1,10.6),Vector2(.36,.42),"court_soffit",false,false)
	for hole: Array in rear:
		p.block(Vector2(hole[0]-2.7,hole[0]+2.7),Vector2(3.1,10.6),Vector2(DEEP-.42,DEEP-.36),"court_soffit",false,false)
		p.block(Vector2(hole[0]-2.7,hole[0]+2.7),Vector2(3.1,10.6),Vector2(DEEP,DEEP+.05),"court_soffit",false,false)
	p.block(Vector2(-10.4,10.4),Vector2(5.5,7.25),Vector2(-9.05,-8.93),"air_dark",false,false)
	for u: float in [-68.,-23.,23.,68.]:
		for i in 4: _in(p,"air_desk",u+(i-1.5)*3.4,13.8)
		_in(p,"air_board",u,17.3)
		for w: float in [8.1,9.7]:
			for k in 4: _in(p,"air_rope",u-4.4+1.8*k+(1.8 if w>9. else 0.),w)
	for side: float in [-1.,1.]:
		for w: float in [7.4,9.,10.6]: _in(p,"air_kiosk",side*12.,w,1 if side>0. else 3)
		for k in 4: _in(p,"air_trolley",side*(51.+.34*k),1.6,1)
		for u: float in [13.,34.,57.]: _in(p,"air_fig",side*u,22.8)
		for u: float in [18.4,28.6,39.4]: p.put("bench",side*u,0.,22.8,0,Finishes.BENCH)
	# Seats back to back, in blocks one can walk between, and green between the blocks and the way along the glass.
	for u: float in [-44.,-37.,-23.,-16.,14.,34.,41.]:
		for w: float in [29.2,35.4]:
			for s: float in [-1.36,1.36]:
				_in(p,"air_seats",u+s,w,2)
				_in(p,"air_seats",u+s,w+.80,0)
	for u: float in [-30.,-9.4,7.6,20.4]: _planter(p,u,32.6,1)
	for row: Array in [[-42.6,28.3,0],[-14.8,34.4,0],[15.1,28.2,0],[33.2,37.2,0]]: _in(p,"air_cases",row[0],row[1],row[2])
	# The gates themselves, each before its own stair.
	for row: Array in GATES: _in(p,"air_gate",row[0],DEEP-1.0)
	# Bags: two belts, trolleys by them.
	for u: float in [-80.4,-66.4]:
		_in(p,"air_carousel",u,32.,1)
		# Over each belt, which one it is.
		for x: float in [-1.5,1.5]: p.block(Vector2(u+x-.04,u+x+.04),Vector2(0.,3.4),Vector2(26.76,26.84),"air_dark",true,false)
		p.block(Vector2(u-1.7,u+1.7),Vector2(2.8,3.4),Vector2(26.74,26.86),"air_dark",false,false)
		for at: Array in [[-1.94,-1.2,"air_case",1],[1.96,.6,"air_case",3],[1.94,-1.4,"air_cases",3],[-1.94,1.4,"air_cases",1]]:
			# They lie back on the belt's slope.
			p.on.put(at[2],p.frame()*Transform3D(Basis(Vector3.UP,at[3]*PI*.5)*Basis(Vector3.RIGHT,.24),Vector3(u+at[0],.47,32.+at[1])),SOLID[at[2]],false)
	for k in 5: _in(p,"air_trolley",-73.4,25.4+.34*k,0)
	for w: float in [28.4,33.6]: _planter(p,-58.6,w,1)
	# Coffee, looking out at the airliners.
	_in(p,"air_coffee",68.,25.4,2)
	var way := [[0.,.72,2],[0.,-.72,0],[.72,0.,3],[-.72,0.,1]]
	for row: Array in [[60.6,30.,3],[65.2,31.6,2],[70.4,30.2,3],[75.8,31.8,2],[62.4,36.2,2],[67.8,37.,3],[73.4,36.4,2]]:
		_in(p,"air_table",row[0],row[1])
		for k: int in row[2]: _in(p,"air_chair",row[0]+way[k][0],row[1]+way[k][1],way[k][2])
	for u: float in [55.,81.4]: _planter(p,u,33.4,1)
	for u: float in [-49.4,48.6,83.6]: p.put("hall_bins",u,0.,22.8,0,[AABB(Vector3(-.5,0.,-.21),Vector3(1.,1.,.42))],false)
	# What is true now: the weather, the island and the trains. No flights are flown yet, so no board claims any. The map is a pixel
	# wider than the academy's: Screens would share one of the same size, and draws that only while she is there.
	_in(p,"air_stand",.6,20.08)
	for row: Array in [["weather",-6.,Vector2(4.2,2.1),900,4.1],["map",0.,Vector2(2.1,3.5),600,2.1],["next",6.6,Vector2(5.4,1.56),900,4.1]]:
		var half: Vector2 = row[2]*.5+Vector2.ONE*.12
		p.block(Vector2(row[1]-half.x,row[1]+half.x),Vector2(row[4]-half.y,row[4]+half.y),Vector2(20.,20.12),"air_dark",row[0]=="map",false)
		screen(row[0],p.frame()*Transform3D(Basis(Vector3.UP,PI),Vector3(row[1],row[4],19.98)),row[2],row[3])
	plot = p

## The terminal's own axes, for what is written in it.
var plot: Plot

func _in(p: Plot, id: String, u: float, w: float, quarters := 0) -> void:
	p.put(id,u,0.,w,quarters,SOLID.get(id,[]),id in ["air_board","air_node"])

func _planter(p: Plot, u: float, w: float, quarters: int) -> void:
	p.put("hall_planter",u,0.,w,quarters,[AABB(Vector3(-2.31,0.,-.48),Vector3(4.62,.52,.96))],false)
	p.put("hall_sedge",u,0.,w,quarters,[AABB(Vector3(-2.2,.46,-.45),Vector3(4.4,.46,.90))],false)

func _dress(campus: Campus, node: Node3D, out: RefCounted) -> void:
	# The yellow line each airliner follows to its stand, and the one they all share.
	var y := LEVEL+.006
	var line := func(x: Vector2, z: Vector2) -> void: out.batch("works_yellow").quad(Vector3(x.x,y,z.x),Vector3(x.y,y,z.x),Vector3(x.y,y,z.y),Vector3(x.x,y,z.y),Vector3.UP)
	line.call(Vector2(-92.3,-91.7),Vector2(60.,330.))
	for row: Array in GATES:
		var z: float = 212.+ASIDE+row[0]
		line.call(Vector2(-92.,NOSE-2.),Vector2(z-.3,z+.3))
		# Where the nose wheel stops, and the edges of what must be kept clear.
		line.call(Vector2(-20.,-19.6),Vector2(z-1.6,z+1.6))
		for side: float in [-1.,1.]: out.batch("court_line").quad(Vector3(-54.,y,z+side*19.6-.1),Vector3(-6.,y,z+side*19.6-.1),Vector3(-6.,y,z+side*19.6+.1),Vector3(-54.,y,z+side*19.6+.1),Vector3.UP)
	line.call(Vector2(APRON.position.x,-92.),Vector2(229.7,230.3))
	var name_ := LaunchDress.sign_("Crescent Airport",128,.014,Color(.93,.92,.88))
	name_.transform = Transform3D(Basis(Vector3.UP,PI*.5),Vector3(FRONT+9.07,LEVEL+6.42,212.))
	node.add_child(name_)
	# The light is as wide as its two rows of lamps, and too wide to glint.
	for light in node.get_children():
		if not light is AreaLight3D: continue
		light.area_size.y = 20. if light.position.x>FRONT-DEEP else 4.
		light.light_specular = .1
	# Darker bands let into the floor between brass, along the hall and in from each door.
	var lay_ := func(u: Vector2, w: Vector2) -> void:
		for row: Array in [["brass",.0015,0.],["air_inlay",.0025,.02]]:
			var a: Vector3 = plot.at(u.x+row[2],row[1],w.x+row[2])
			var b: Vector3 = plot.at(u.y-row[2],row[1],w.y-row[2])
			out.batch(row[0]).quad(Vector3(a.x,a.y,a.z),Vector3(b.x,a.y,a.z),Vector3(b.x,a.y,b.z),Vector3(a.x,a.y,b.z),Vector3.UP)
	for w: float in [19.0,26.4]: lay_.call(Vector2(-86.,86.),Vector2(w,w+.6))
	for u: float in [-46.,0.,46.]:
		for side: float in [-1.,1.]: lay_.call(Vector2(u+side*2.7-.3,u+side*2.7+.3),Vector2(1.2,19.))
	# What each part of the hall is, over it, and each gate's number.
	var say := func(text: String, u: float, y_: float, w: float, tall: float, back := true) -> void:
		var it := LaunchDress.sign_(text,96,tall/72.,Color(.94,.93,.89))
		it.transform = plot.frame()*Transform3D(Basis(Vector3.UP,PI if back else 0.),Vector3(u,y_,w))
		node.add_child(it)
	for u: float in [-68.,-23.,23.,68.]: say.call("Check-in",u,3.08,17.19,.34)
	for i in GATES.size(): say.call("Gate %d"%(i+1),GATES[i][0],3.45,DEEP-1.262,.36)
	for i in 2:
		say.call("Bags %d"%(i+1),[-80.4,-66.4][i],3.10,26.73,.34)
		say.call("Bags %d"%(i+1),[-80.4,-66.4][i],3.10,26.87,.34,false)
	say.call("Coffee",68.,3.05,26.18,.09,false)
