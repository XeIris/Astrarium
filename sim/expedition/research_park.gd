class_name ResearchPark
extends District

# Research, forty-five metres up at the mountain's foot: a village of timber round a garden of pines and moss.
# The lab, where readings are put beside what was predicted; the shop, where instruments are made; a dish that
# hears the far ones; and the cable car to the top. A covered walk joins them. Research_dress.gd has what it is
# dressed with, research_sky.gd what it knows of the sky.

const Dress := preload("res://sim/expedition/research_dress.gd")
const Sight := preload("res://sim/expedition/research_sky.gd")

const OWN := {
	"pine_floor": {"map": "vinyl", "tint": "63665f", "tile": .8, "gloss": .74, "spec": .3, "slab": Vector2(2.,20.), "joint": .002, "vary": .01, "lip": 0., "heave": 0., "fill": "6a6e6a"},
	"pine_plank": {"map": "wood", "tint": "86684a", "tile": 1., "gloss": .72, "slab": Vector2(.18,2.1), "joint": .002, "vary": .13, "lip": .003, "heave": .006, "fill": "2a1f17", "spec": .3},
	"pine_beam": {"map": "wood", "tint": "8a6a4a", "tile": 1.1, "gloss": .70, "vary": .10, "drift": .06, "bare": ["a88a66",.2]},
	"pine_boards": {"map": "wood", "tint": "9a7c5b", "tile": 1.1, "gloss": .66, "slab": Vector2(.14,4.), "joint": .0035, "vary": .12, "lip": .004, "heave": .008, "fill": "17110d"},
	"pine_shake": {"map": "pine_shake", "tint": "706a62", "tile": 1.6, "gloss": .86, "drift": .12, "grime": .08, "spec": .3},
	"pine_rubble": {"map": "pine_rubble", "tint": "81796d", "tile": 2., "gloss": .90, "spec": .3},
	"pine_flag": {"map": "stone", "tint": "8b867c", "gloss": .74, "slab": Vector2(1.1,.7), "joint": .012, "vary": .16, "lip": .004, "heave": .005, "grime": .16, "drift": .08, "fill": "3a3a2c"},
	"pine_bark": {"map": "green_bark", "tile": 1.1, "tint": "7d5842", "gloss": .94, "spec": .25},
	"pine_moss": {"shader": "moss", "map": "pine_moss", "sheet": "pine_litter_a"},
	"pine_brook": {"shader": "brook", "map": "green_ripple", "sheet": "green_gravel_a"},
	"pine_pool": {"shader": "brook", "map": "green_ripple", "sheet": "green_gravel_a", "speed": 0.},
	"pine_core": {"map": "pine_cores", "tint": "9a958c", "tile": 1., "gloss": .72, "vary": .06},
	"pine_print": {"shader": "print", "map": "pine_print", "gloss": .84, "spec": .4},
	"pine_slate": {"shader": "print", "map": "pine_print", "across": 2.6, "gloss": .92, "spec": .2},
	"pine_blank": {"map": "paint", "tint": "9fb3ae", "gloss": .16, "coat": 1., "coat_rough": .10, "swing": .2, "relief": .1},
	"pine_slurry": {"map": "concrete", "tint": "aaa296", "gloss": .24, "relief": .3},
	"pine_panel": {"map": "paint", "tint": "d6d5cf", "gloss": .50, "vary": .05},
	"pine_back": {"map": "paint", "tint": "8f9392", "gloss": .62},
}
const MODELS: Array[String] = ["pine_bay","pine_knuckle","pine_gate","pine_fount","pine_lantern","pine_boots","pine_coats","pine_kitchen","pine_stool","pine_chair","pine_table","pine_lamp","pine_logs",
	"pine_bench","pine_micro","pine_glove","pine_saw","pine_hood","pine_drawers","pine_rack","pine_tray","pine_slate_a","pine_slate_b","pine_notice",
	"pine_optic","pine_lathe","pine_drill","pine_grind","pine_solder","pine_bins","pine_vice","pine_show_a","pine_show_b","pine_show_c",
	"pine_dish_foot","pine_dish_yoke","pine_dish_bowl","pine_tree_a","pine_tree_a_mid","pine_tree_b","pine_tree_b_mid","pine_dwarf"]
const FAR := [[AABB(Vector3(30.,0.,98.),Vector3(72.,7.,46.)),"pine_clad"],[AABB(Vector3(31.,0.,280.),Vector3(70.,7.,44.)),"pine_clad"],
	[AABB(Vector3(38.,7.,97.),Vector3(8.,3.,48.)),"shed_roof"],[AABB(Vector3(62.,7.,97.),Vector3(8.,3.,48.)),"shed_roof"],[AABB(Vector3(86.,7.,97.),Vector3(8.,3.,48.)),"shed_roof"],
	[AABB(Vector3(39.,7.,279.),Vector3(8.,3.,46.)),"shed_roof"],[AABB(Vector3(62.,7.,279.),Vector3(8.,3.,46.)),"shed_roof"],[AABB(Vector3(85.,7.,279.),Vector3(8.,3.,46.)),"shed_roof"],
	[AABB(Vector3(-35.,7.,202.),Vector3(16.,4.,20.)),"shed_roof"],[AABB(Vector3(78.,4.,42.),Vector3(20.,20.,20.)),"pine_white"]]
const COURT := Rect2(20.,152.,98.,122.)
## The garden's own ground, between the covered walks and the street.
const GARDEN := Rect2(26.4,149.8,91.6,124.4)
const AXIS := Rect2(26.4,209.3,91.6,5.4)
const DISH := Vector3(88.,LEVEL,52.)
## The dish's axle over the ground, and as low as it is let down, in degrees.
const AXLE := 14.56
const LOW := 12.
## The gravel ways: points along each, and its half-width.
const PATHS := [
	[[Vector2(50.,209.4),Vector2(46.,199.),Vector2(47.,188.),Vector2(57.,178.),Vector2(66.,166.),Vector2(66.,150.)],1.3],
	[[Vector2(104.,209.4),Vector2(106.,197.),Vector2(100.,186.),Vector2(86.,176.),Vector2(74.,169.),Vector2(66.,163.)],1.3],
	[[Vector2(26.4,177.),Vector2(33.,180.),Vector2(40.,185.),Vector2(47.,188.)],1.],
	[[Vector2(76.,209.4),Vector2(77.,199.),Vector2(84.,190.),Vector2(93.,181.)],1.],
	[[Vector2(98.,214.6),Vector2(97.,225.),Vector2(88.,235.),Vector2(76.,243.),Vector2(68.,256.),Vector2(66.,274.)],1.3],
	[[Vector2(48.,214.6),Vector2(44.,224.),Vector2(46.,236.),Vector2(54.,248.),Vector2(68.,256.)],1.3],
	[[Vector2(26.4,243.),Vector2(34.,241.),Vector2(46.,236.)],1.],
	[[Vector2(97.,225.),Vector2(105.,238.),Vector2(104.,254.),Vector2(94.,264.),Vector2(80.,262.),Vector2(68.,256.)],1.],
]
## Level rounds of gravel: the chalkboards' and the tables'.
const ROUNDS := [[Vector2(92.,190.),6.2],[Vector2(38.,252.),5.2],[Vector2(105.,246.),3.4]]
const POOL := Vector2(62.,193.)
## Where she can sit out of doors: at, and which way she looks (0 is +z, a quarter turns it to +x).
const SEATS := [[Vector3(95.4,0.,188.),3],[Vector3(95.4,0.,191.8),3],[Vector3(105.,0.,243.4),0],[Vector3(38.,0.,250.45),0],[Vector3(38.,0.,253.55),2],[Vector3(34.,0.,254.6),1],
	[Vector3(49.4,0.,193.4),1],[Vector3(72.,0.,166.2),3],[Vector3(86.,0.,238.4),0],[Vector3(110.,0.,207.8),0],[Vector3(84.,0.,216.1),2],[Vector3(60.,0.,216.1),2],[Vector3(36.,0.,207.8),0],[Vector3(62.,0.,251.3),1]]
## Troughs that carry the spring down the court beside its middle way.
const TROUGHS := [Vector2(30.,46.),Vector2(54.,73.),Vector2(80.,101.)]
const CHALK := [[Vector3(87.4,0.,191.8),1.75,"pine_slate_a"],[Vector3(89.2,0.,195.2),2.3,"pine_slate_b"]]
const HUT := Vector3(103.,LEVEL,40.)
## Rows of long lamps, in each hall's own axes.
const LAB_LAMPS := [Vector2(10.,5.3),Vector2(16.2,5.3),Vector2(22.4,5.3),Vector2(28.,5.3),Vector2(10.,10.7),Vector2(16.2,10.7),Vector2(22.4,10.7),Vector2(28.,10.7),Vector2(-9.4,3.6),Vector2(-14.8,3.6),Vector2(-20.2,3.6),Vector2(-25.6,3.6),Vector2(-10.6,8.6),Vector2(-16.,8.6),Vector2(-21.4,8.6),
	Vector2(-11.,18.1),Vector2(-19.,18.1),Vector2(-26.,18.1),Vector2(-11.,23.9),Vector2(-19.,23.9),Vector2(-26.,23.9),Vector2(-11.,29.7),Vector2(-19.,29.7),Vector2(-26.,29.7),Vector2(-12.,37.),Vector2(-20.,37.),Vector2(-28.,37.),
	Vector2(9.6,18.),Vector2(15.6,18.),Vector2(21.6,18.),Vector2(26.6,18.),Vector2(11.,26.6),Vector2(19.,26.6),Vector2(27.,26.6),Vector2(12.,33.),Vector2(22.,33.),Vector2(12.,37.6),Vector2(22.,37.6)]
## The same over the long tables down the middle, turned with them.
const LAB_LONG := [Vector2(0.,11.6),Vector2(0.,14.8),Vector2(0.,18.)]
const SHOP_LAMPS := [Vector2(10.,6.2),Vector2(16.,6.2),Vector2(22.,6.2),Vector2(28.,6.2),Vector2(10.,11.),Vector2(16.,11.),Vector2(22.,11.),Vector2(28.,11.),Vector2(10.,15.8),Vector2(16.,15.8),Vector2(22.,15.8),Vector2(28.,15.8),Vector2(10.,27.),Vector2(18.,27.),Vector2(25.,27.),Vector2(10.,33.6),Vector2(18.,33.6),Vector2(25.,33.6),
	Vector2(-10.,7.),Vector2(-16.,7.),Vector2(-22.,7.),Vector2(-10.,12.),Vector2(-16.,12.),Vector2(-22.,12.),Vector2(-10.,17.),Vector2(-16.,17.),Vector2(-22.,17.),Vector2(-32.8,8.),Vector2(-32.8,13.),Vector2(-14.,31.),Vector2(-24.,31.),Vector2(-12.,40.),Vector2(-20.,40.),Vector2(10.,41.),Vector2(18.,41.)]
const SHOP_LONG := [Vector2(0.,13.6),Vector2(0.,16.8)]
const HANG := 2.95

var lab: Shed.Frame
var bench: Shed.Frame
var pines_: Array[Transform3D] = []
var moss: Campus.Field = null
var _yoke: Node3D
var _bowl: Node3D

func _init() -> void:
	super("research")
	pines = 1600

func _lay() -> void:
	hard.append(COURT)
	floors.append(COURT)
	pave(AXIS,"pine_flag")
	_walks()
	_lab()
	_shop()
	_dish()
	_cable()
	_court()
	car_park(Vector2(92.,118.),Vector2(340.,400.))
	pave(Rect2(108.,274.,10.,66.),"court_walk")

# The covered walk: along both fronts, down the west side, and out through a gate to the cable car. `at` is where
# a run's first posts stand, `quarters` which way it goes on from there.
func _walks() -> void:
	const W := 24.5
	for z: float in [148.,276.]:
		_run(Vector3(W+1.6,LEVEL,z),62.4-W-1.6,0,12)
		_run(Vector3(102.6,LEVEL,z),33.,2,11)
		Dress.lay(self,"pine_gate",Vector3(66.,LEVEL,z))
		pave(Rect2(22.6,z-1.8,80.4,3.6),"pine_deck")
		pave(Rect2(22.6,144. if z<200. else z+1.8,80.4,2.2),"pine_flag")
	_run(Vector3(W,LEVEL,149.76),208.4-149.76,3,19)
	_run(Vector3(W,LEVEL,274.24),274.24-215.6,1,19)
	pave(Rect2(22.6,149.8,3.8,124.4),"pine_deck")
	put("pine_knuckle",quarter(Vector3(W,LEVEL,148.),0),Dress.SOLID.pine_knuckle,false)
	put("pine_knuckle",quarter(Vector3(W,LEVEL,276.),1),Dress.SOLID.pine_knuckle,false)
	put("pine_gate",quarter(Vector3(W,LEVEL,212.),1),Dress.SOLID.pine_gate,false)
	for z: float in [148.,212.,276.]: shelters.append(AABB(Vector3(W-2.7,LEVEL-.3,z-2.7),Vector3(5.4,2.8,5.4)))
	for z: float in [148.,276.]: shelters.append(AABB(Vector3(61.8,LEVEL-.3,z-2.5),Vector3(8.4,3.2,5.)))
	# On to the platform, lower than the hall it leads to.
	_run(Vector3(-11.6,LEVEL,212.),22.9+11.6,0,11)
	pave(Rect2(-14.,210.,36.6,4.),"pine_deck")
	hard.append(Rect2(-44.,196.,68.,32.))
	for x: float in [6.,-4.]:
		for side: float in [-1.,1.]: lamp_post(x,212.+side*5.)

func _run(from: Vector3, long: float, quarters: int, n: int) -> void:
	var step := long/n
	var turn := quarter(from,quarters)
	for i in n:
		var to := turn*Transform3D(Basis.from_scale(Vector3(step/3.,1.,1.)),Vector3(step*(i+.5),0.,0.))
		put("pine_bay",to,Dress.SOLID.pine_bay,false)
		if i%3==1: put("pine_lantern",turn*Transform3D(Basis.IDENTITY,Vector3(step*i,2.14-.05,0.)),Dress.SOLID.pine_lantern,false)
	var far := turn*Vector3(long,2.46,2.2)
	var near := turn*Vector3(0.,-.3,-2.2)
	shelters.append(AABB(near,Vector3.ZERO).expand(far))

# What stands about the garden. Its ground is made with the place (_garden).
func _court() -> void:
	for row: Array in SEATS: put("bench",quarter(row[0]+Vector3.UP*LEVEL,row[1]),Finishes.BENCH)
	for row: Array in CHALK: Dress.lay(self,row[2],row[0]+Vector3.UP*LEVEL,row[1])
	put("pine_table",quarter(Vector3(38.,LEVEL,252.),0),Dress.SOLID.pine_table,false)
	put("pine_fount",quarter(Vector3(61.,LEVEL,153.),0),Dress.SOLID.pine_fount,false)
	for at: Vector3 in [Vector3(71.2,LEVEL,151.6),Vector3(107.6,LEVEL,216.),Vector3(71.2,LEVEL,272.4),Vector3(41.4,LEVEL,208.2)]: put("court_bin",quarter(at,0),Dress.SOLID.court_bin,false)
	for z: float in [152.,272.2]:
		pave(Rect2(74.,z-.9,7.,1.8),"pine_flag")
		for i in 6: put("court_hoop",quarter(Vector3(75.+1.*i,LEVEL,z),1),Dress.SOLID.court_hoop,false)
	for t: Vector2 in TROUGHS:
		for z: float in [206.5,207.3]: block(t,Vector2(LEVEL-.2,LEVEL+.42),Vector2(z-.07,z+.07),"green_granite",true,false)
		for x: float in [t.x,t.y]: block(Vector2(x-.07,x+.07),Vector2(LEVEL-.2,LEVEL+.42),Vector2(206.43,207.37),"green_granite",true,false)
	for p: Vector2 in [Vector2(44.,197.),Vector2(60.,172.),Vector2(103.,192.),Vector2(80.,170.5),Vector2(91.6,183.4),Vector2(99.,222.),Vector2(79.,244.2),Vector2(63.8,264.),Vector2(48.,243.),Vector2(107.6,250.),Vector2(33.,178.)]: lamp_post(p.x,p.y)
	for x: float in [40.,64.,90.,112.]: lamp_post(x,215.6)
	for at: Vector3 in [Vector3(112.6,LEVEL,216.6),Vector3(112.6,LEVEL,207.)]: put("court_bollard",quarter(at,0),[AABB(Vector3(-.06,0.,-.06),Vector3(.12,.95,.12))],false)
	# Pines stand where no way passes, thinner toward the middle so that the mountain shows between them.
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var lines := []
	for row: Array in PATHS: lines.append([Dress.curve(row[0],3.),row[1]])
	for k in 420:
		if pines_.size()>=44: break
		var p := Vector2(rng.randf_range(29.,115.),rng.randf_range(153.,271.))
		if absf(p.y-212.)<lerpf(8.,19.,clampf((110.-p.x)/60.,0.,1.)) or p.distance_to(POOL)<6.6: continue
		if ROUNDS.any(func(r: Array) -> bool: return p.distance_to(r[0])<r[1]+.8): continue
		if pines_.any(func(t: Transform3D) -> bool: return Vector2(t.origin.x,t.origin.z).distance_to(p)<5.): continue
		if SEATS.any(func(r: Array) -> bool: return Vector2(r[0].x,r[0].z).distance_to(p)<1.9): continue
		var clear := true
		for line: Array in lines:
			for i in line[0].size()-1:
				if Geometry2D.get_closest_point_to_segment(p,line[0][i],line[0][i+1]).distance_to(p)<line[1]+1.: clear = false
		if not clear: continue
		var big := rng.randf_range(.72,1.16)
		pines_.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(big,big*rng.randf_range(.9,1.1),big)),Vector3(p.x,LEVEL,p.y)))
		block(Vector2(p.x-.2,p.x+.2),Vector2(LEVEL-.2,LEVEL+3.),Vector2(p.y-.2,p.y+.2),"",true,false)
	for row: Array in [["boulder_a",Vector2(56.6,190.),1.5,.4],["boulder_b",Vector2(66.8,196.4),1.7,2.1],["boulder_a",Vector2(66.4,188.6),1.1,1.2],["boulder_c",Vector2(59.,198.6),1.3,0.],["boulder_b",Vector2(99.6,181.6),1.6,.7],["boulder_a",Vector2(41.,190.6),1.3,2.6],
		["boulder_a",Vector2(82.,228.),1.8,.2],["boulder_c",Vector2(84.6,226.),1.2,1.],["boulder_b",Vector2(56.,232.),1.9,1.7],["boulder_a",Vector2(110.6,228.),1.4,.9],["boulder_b",Vector2(88.,254.),1.5,2.8],["boulder_c",Vector2(73.,264.),1.3,.3],["boulder_a",Vector2(50.,168.),1.6,1.1],["boulder_b",Vector2(94.,166.),1.4,.4]]:
		Dress.lay(self,row[0],Vector3(row[1].x,LEVEL+.02,row[1].y),row[3],row[2])

func height(x: float, z: float) -> float:
	var p := Vector2(x,z)
	if GARDEN.has_point(p) and not AXIS.has_point(p) and moss!=null: return maxf(moss.at(p),LEVEL if p.distance_to(POOL)>4.6 else -1e9)
	return super(x,z)

# The grass is let down under the garden, which has ground of its own.
func land(p: Vector2) -> float:
	return super(p)-(.6 if GARDEN.grow(-6.).has_point(p) else 0.)

func _lab() -> void:
	var p := Plot.new(self,Vector3(66.,LEVEL,144.),2)
	lab = Shed.lay(p,36.,46.,6.5,{"band": Vector2(1.2,4.4), "skin": "pine_clad", "floor": "pine_floor", "frame": "pine_beam", "doors": [[0.,1.6,2.6,"gate"]]})
	sheds.append(lab)
	_face(p,36.,1.6)
	_light(p,22.)
	# The way in: coats on one hand with boots under them, what is on this week on the other.
	for s: float in [-1.,1.]: Dress.screen(p,Vector2(s*4.2-.05,s*4.2+.05),Vector2(.4,5.4),2.6,2.55)
	Dress.stand(p,"pine_coats",4.13,2.9,3)
	Dress.stand(p,"pine_boots",3.72,2.7,3)
	Dress.stand(p,"pine_notice",-4.13,3.6,1,1.55)
	p.put("bench",-3.85,0.,3.6,1,Finishes.BENCH)
	Dress.stand(p,"room_plant",-3.8,1.2,0)
	Dress.stand(p,"court_ext",4.1,4.9,3)
	Dress.stand(p,"court_exit",0.,.5,0,2.95)
	screen("clock",p.frame()*Transform3D(Basis.IDENTITY,Vector3(0.,3.6,.42)),Vector2(.7,.7),256)
	# A long table down the middle, where whatever came in today is laid out; a way on either side of it.
	for i in 5:
		Dress.stand(p,"pine_table",0.,10.4+2.02*i,1)
		if i%2==0: Dress.stand(p,"pine_micro",0.,10.4+2.02*i,1,.75)
		else: Dress.stand(p,"pine_lamp",.1,10.2+2.02*i,1,.75)
	for w: float in [11.4,15.4,18.6]:
		Dress.stand(p,"pine_stool",.76,w,0)
		Dress.stand(p,"pine_stool",-.76,w-1.2,1)
	Dress.stand(p,"room_plant",0.,8.2,0)
	Dress.stand(p,"room_plant",0.,20.8,1)
	for s: float in [-1.,1.]: Dress.screen(p,Vector2(s*5.6-.05,s*5.6+.05),Vector2(24.,42.))
	# Microscopes by the north light, two and two.
	Dress.screen(p,Vector2(5.55,5.65),Vector2(5.4,11.6))
	for row: float in [4.8,10.2]:
		for i in 7:
			var u := 9.2+3.1*i
			for side in 2:
				var w := row+.94*side
				Dress.stand(p,"pine_bench",u,w,2-2*side)
				for k: float in ([-.85,.75] if (i+side)%3!=1 else [.2]): Dress.stand(p,"pine_stool",u+k,w+(-.72 if side==0 else .72),i)
				if (i+side)%2==0: Dress.stand(p,"pine_micro",u-.5,w+(-.08 if side==0 else .08),2-2*side,.9)
				else: Dress.stand(p,"pine_lamp",u+.9,w+(-.05 if side==0 else .05),2-2*side,.9)
	# Desks, where it is written up, on boards, with their backs to the cores.
	p.block(Vector2(7.,28.2),Vector2(-.1,.006),Vector2(14.6,22.9),"pine_plank",false,false)
	for i in 5:
		var u := 9.6+4.*i
		for side in 2:
			var w := 17.6+.86*side
			Dress.stand(p,"pine_table",u,w,0)
			for k: float in [-.5,.5]:
				if (i+side)%4!=3 or k>0.: Dress.stand(p,"ctrl_chair",u+k,w+(-1. if side==0 else 1.),0 if side==0 else 2)
		Dress.stand(p,"pine_lamp",u-.7,18.05,0,.75)
		if i%2==0: Dress.stand(p,"pine_micro",u+.4,18.3,2,.75)
	for i in 8: Dress.stand(p,"pine_drawers",8.2+1.3*i,22.5,2)
	# The cores: racks of them, and the tables where they are read.
	Dress.screen(p,Vector2(5.6,28.4),Vector2(22.95,23.05))
	for i in 5: Dress.stand(p,"pine_tray",9.+4.4*i,26.8,2)
	for i in 8: Dress.stand(p,"pine_drawers",8.2+1.3*i if i<4 else 16.+1.3*(i-4),23.5,0)
	for row: Array in [[30.4,2],[31.05,0],[35.,2],[35.65,0],[39.6,2],[40.25,0]]:
		for i in 10: Dress.stand(p,"pine_rack",8.8+2.52*i,row[0],row[1])
	# The saw has a room of its own, for the noise and the wet.
	Dress.screen(p,Vector2(28.35,28.45),Vector2(15.,23.),2.5,1.)
	Dress.screen(p,Vector2(28.4,31.),Vector2(14.95,15.05),2.5,1.)
	Dress.stand(p,"pine_saw",33.6,17.8,3)
	Dress.stand(p,"pine_saw",33.6,20.4,3)
	Dress.stand(p,"pine_drawers",30.,22.4,2)
	# Where soup is warmed and arguments are had, on boards too.
	p.block(Vector2(-34.6,-5.65),Vector2(-.1,.006),Vector2(.5,13.),"pine_plank",false,false)
	Dress.screen(p,Vector2(-5.65,-5.55),Vector2(8.4,13.))
	Dress.screen(p,Vector2(-34.6,-5.6),Vector2(12.95,13.05),2.5,2.45)
	for i in 3: Dress.stand(p,"pine_kitchen",-24.8+3.02*i,12.6,2)
	Dress.stand(p,"room_locker",-12.6,12.93,2)
	Dress.stand(p,"pine_coats",-8.,12.93,2)
	Dress.stand(p,"pine_notice",-28.4,12.94,2,1.6)
	for i in 4:
		for w: float in [3.6,8.6]:
			var u := -9.4-5.4*i-(1.2 if w>5. else 0.)
			if w>5. and i==3: continue
			Dress.stand(p,"pine_table",u-1.02,w,0)
			Dress.stand(p,"pine_table",u+1.02,w,0)
			for k in 4:
				if (i+k)%5==4: continue
				Dress.stand(p,"pine_chair",u-1.5+1.*k,w-.68-.05*(k%2),0)
				Dress.stand(p,"pine_chair",u-1.5+1.*k,w+.68+.08*((k+i)%2),2)
	for q: Vector2 in [Vector2(-7.,1.4),Vector2(-33.8,1.4),Vector2(-33.8,11.8)]: Dress.stand(p,"room_plant",q.x,q.y,1)
	p.put("bench",-33.8,0.,6.2,1,Finishes.BENCH)
	p.put("bench",-33.8,0.,9.2,1,Finishes.BENCH)
	# Clean work: hoods along the back wall, boxes of dry gas, benches with room between.
	for i in 9: Dress.stand(p,"pine_hood",-9.4-2.6*i,45.15,2)
	for i in 5: Dress.stand(p,"pine_glove",-9.6-4.8*i,37.6,2)
	for row: float in [17.6,23.4,29.2]:
		for i in 6:
			for side in 2:
				var u := -9.4-3.1*i-(2. if i>2 else 0.)
				var w := row+.94*side
				Dress.stand(p,"pine_bench",u,w,2-2*side)
				if (i+side)%3!=2: Dress.stand(p,"pine_stool",u+.7,w+(-.72 if side==0 else .72),i)
				if i%2==side: Dress.stand(p,"pine_micro",u-.6,w+(-.08 if side==0 else .08),2-2*side,.9)
	for i in 4: Dress.stand(p,"pine_drawers",-34.6,18.+1.3*i,1)
	Dress.stand(p,"court_ext",-35.6,28.,1)
	# At the end, the wall that puts a reading beside its prediction, with somewhere to sit and disagree.
	p.block(Vector2(-6.4,6.4),Vector2(0.,3.9),Vector2(43.4,43.7),"room_soffit")
	screen("compare",p.frame()*Transform3D(Basis(Vector3.UP,PI),Vector3(0.,2.2,43.385)),Vector2(6.,3.),1280)
	for s: float in [-1.,1.]:
		for w: float in [36.6,38.6]: p.put("bench",s*2.3,0.,w,0,Finishes.BENCH)
	Dress.stand(p,"pine_table",4.6,41.6,1)
	p.spot("compare",0.,40.6,0.,"Put the readings beside the prediction")
	Dress.pendants(p,LAB_LAMPS,HANG)
	Dress.pendants(p,LAB_LONG,HANG,1)

func _shop() -> void:
	var p := Plot.new(self,Vector3(66.,LEVEL,280.),0)
	bench = Shed.lay(p,35.,44.,6.5,{"band": Vector2(1.2,4.4), "skin": "pine_clad", "floor": "pine_floor", "frame": "pine_beam", "doors": [[0.,1.6,2.6,"gate"]]})
	sheds.append(bench)
	_face(p,35.,1.6)
	_light(p,21.)
	# What was made here, or could have been, on the way in.
	for row: Array in [["pine_show_a",3.3,5.2,3],["pine_show_b",-3.3,5.2,1],["pine_show_c",3.3,8.8,3]]: Dress.stand(p,row[0],row[1],row[2],row[3])
	Dress.stand(p,"pine_notice",-4.6,.42,0,1.7)
	Dress.stand(p,"pine_coats",7.4,.40,0)
	Dress.stand(p,"court_exit",0.,.5,0,2.95)
	Dress.stand(p,"court_ext",2.3,.38,0)
	screen("clock",p.frame()*Transform3D(Basis.IDENTITY,Vector3(0.,3.6,.42)),Vector2(.7,.7),256)
	# Electronics.
	Dress.screen(p,Vector2(5.55,5.65),Vector2(5.,17.))
	for row: float in [5.7,10.5,15.3]:
		for i in 8:
			for side in 2:
				var u := 9.2+2.6*i+(1.4 if i>3 else 0.)
				var w := row+.92*side
				Dress.stand(p,"pine_solder",u,w,2-2*side)
				if (i+2*side)%3!=1: Dress.stand(p,"ctrl_chair",u+.1,w+(-.98 if side==0 else .98),0 if side==0 else 2)
	# A bench down the middle for whatever is being put together, a way on either side.
	for i in 3: Dress.stand(p,"pine_table",0.,13.2+2.02*i,1)
	Dress.stand(p,"pine_lamp",.1,13.,1,.75)
	Dress.stand(p,"pine_micro",0.,15.4,1,.75)
	for w: float in [13.6,16.2]: Dress.stand(p,"pine_stool",.76,w,0)
	# Light: tables that stand on air, behind a wall that keeps the sun off them.
	Dress.screen(p,Vector2(5.6,28.),Vector2(21.95,22.05),2.6,1.6)
	Dress.screen(p,Vector2(5.55,5.65),Vector2(24.6,40.),2.6,1.6)
	for i in 5:
		for w: float in [27.,33.6]: Dress.stand(p,"pine_optic",9.4+4.6*i,w,2 if w<30. else 0)
		Dress.stand(p,"pine_stool",10.+4.6*i,29.,0)
	for i in 5: Dress.stand(p,"pine_drawers",33.6,25.4+1.3*i,3)
	for i in 6: Dress.stand(p,"pine_bins",9.+1.95*i,39.4,0)
	# Metal: lathes, drills, and the benches where things are filed until they fit.
	Dress.screen(p,Vector2(-5.65,-5.55),Vector2(5.,17.))
	for w: float in [5.6,10.,14.4]:
		for i in 8:
			Dress.stand(p,"pine_lathe" if i!=int(w)%7 else "pine_drill",-8.-2.5*i,w,0)
			p.block(Vector2(-8.7-2.5*i,-7.3-2.5*i),Vector2(-.1,.012),Vector2(w+.5,w+1.3),"court_rubber",false,false)
	for i in 5: Dress.stand(p,"pine_vice",-34.2,5.6+3.3*i,1)
	for i in 4:
		Dress.stand(p,"pine_bins",-8.6-1.95*i,20.6,2)
		Dress.stand(p,"pine_bins",-20.4-1.95*i,20.6,2)
	# Glass: a mirror on its table, as long as it takes.
	Dress.screen(p,Vector2(-34.6,-10.),Vector2(20.95,21.05))
	Dress.screen(p,Vector2(-5.65,-5.55),Vector2(24.,40.))
	for i in 4:
		for w: float in [25.4,31.]:
			if i==3 and w>30.: continue
			Dress.stand(p,"pine_grind",-11.6-5.4*i,w,0)
			p.block(Vector2(-13.6-5.4*i,-9.8-5.4*i),Vector2(-.1,.012),Vector2(w-1.6,w+1.6),"court_rubber",false,false)
	for i in 3: Dress.stand(p,"pine_optic",-13.-5.4*i,36.6,2)
	for i in 4: Dress.stand(p,"pine_drawers",-9.4-1.3*i,21.5,0)
	Dress.stand(p,"pine_vice",-33.9,30.,1)
	for i in 5: Dress.stand(p,"pine_bins",-11.-1.95*i,43.3,2)
	Dress.stand(p,"room_locker",-28.,43.6,2)
	for i in 6: Dress.stand(p,"pine_bins",9.+1.95*i,43.3,2)
	for w: float in [22.,28.,34.]:
		p.put("bench",-5.2,0.,w,1,Finishes.BENCH)
		Dress.stand(p,"room_plant",5.2,w,0)
	# Lines on the floor keep the ways clear of what turns and what burns.
	for s: float in [-1.,1.]: p.block(Vector2(s*4.9-.04,s*4.9+.04),Vector2(-.1,.004),Vector2(5.,40.),"works_yellow",false,false)
	Dress.pendants(p,SHOP_LAMPS,HANG)
	Dress.pendants(p,SHOP_LONG,HANG,1)

# Posts before the glass and, by the door, what comes off or goes on there.
func _face(p: Plot, half: float, door: float) -> void:
	for i in 7:
		var u := lerpf(-half+.2,half-.2,i/6.)
		if absf(u)<door+.6: continue
		p.block(Vector2(u-.13,u+.13),Vector2(0.,6.5),Vector2(-.22,0.),"pine_beam",true,false)
	Dress.stand(p,"pine_boots",door+2.2,-.62,2)
	Dress.stand(p,"pine_logs",-door-2.4,-.42,2)
	Dress.stand(p,"pine_logs",-door-4.2,-.42,2)
	for u: float in [-half*.62,half*.62]: p.put("bench",u,0.,-.52,2,Finishes.BENCH)

# The dish at the end of a path through the trees, and the hut that says what it hears.
func _dish() -> void:
	hard.append(Rect2(104.,64.,8.,88.))
	pave(Rect2(106.4,64.,3.2,80.),"pine_flag")
	pave(Rect2(103.,144.,15.,5.8),"pine_flag")
	pave(Rect2(DISH.x-24.,DISH.z-20.,48.,40.),"gravel")
	put("pine_dish_foot",quarter(DISH,0),Dress.SOLID.pine_dish_foot,false)
	for z: float in [70.,88.,106.,124.,140.]: lamp_post(105.4,z)
	put("bench",quarter(Vector3(104.6,LEVEL,60.),3),Finishes.BENCH)
	put("bench",quarter(Vector3(110.8,LEVEL,98.),3),Finishes.BENCH)
	# Three walls under a deep roof, open to the dish.
	var p := Plot.new(self,HUT,3)
	p.block(Vector2(-3.2,3.2),Vector2(-.3,.04),Vector2(-1.8,3.6),"pine_deck",false)
	for u: float in [-3.1,3.1]:
		p.block(Vector2(u-.1,u+.1),Vector2(0.,2.7),Vector2(0.,3.6),"pine_clad")
		p.block(Vector2(u-.09,u+.09),Vector2(0.,2.7),Vector2(-1.7,-1.52),"pine_beam",true,false)
	p.block(Vector2(-3.2,3.2),Vector2(0.,2.7),Vector2(3.4,3.6),"pine_clad")
	p.block(Vector2(-3.6,3.6),Vector2(2.7,2.86),Vector2(-2.2,4.),"pine_beam",false)
	screen("dish",p.frame()*Transform3D(Basis(Vector3.UP,PI),Vector3(-.5,1.72,3.385)),Vector2(2.4,1.35),1024)
	Dress.stand(p,"ctrl_console",1.9,2.7,2,.04)
	Dress.stand(p,"ctrl_chair",1.9,1.6,0,.04)
	Dress.stand(p,"pine_stool",-1.9,1.9,0,.04)
	p.put("bench",-1.5,.04,-.4,2,Finishes.BENCH)
	lamps.append({"at": p.at(0.,2.5,1.2), "reach": 4.5, "power": 1.2})

func _cable() -> void:
	Gondola.deck(self,Rect2(-44.,198.,30.,27.),true,"pine_deck")
	Gondola.station(self,true)
	spots.append({"id": "cable", "at": Vector3(-15.,LEVEL,209.), "yaw": -PI*.5, "say": "Ride up to the observatory"})
	# The house beside the platform: a window to ask at, the board over it, and seats before it.
	var p := Plot.new(self,Vector3(-19.,LEVEL,220.8),0)
	p.block(Vector2(-6.,6.),Vector2(-.1,1.05),Vector2(0.,.2),"pine_rubble")
	for u: Vector2 in [Vector2(-6.,-1.5),Vector2(.5,6.)]: p.block(u,Vector2(1.05,3.4),Vector2(.04,.2),"pine_clad")
	p.block(Vector2(-1.5,.5),Vector2(2.1,3.4),Vector2(.04,.2),"pine_clad")
	p.block(Vector2(-1.5,.5),Vector2(1.05,2.1),Vector2(.10,.12),"glass",true,false)
	p.block(Vector2(-1.7,.7),Vector2(1.03,1.09),Vector2(-.24,.24),"wood")
	for u: float in [-6.,5.8]: p.block(Vector2(u,u+.2),Vector2(0.,3.4),Vector2(.2,4.2),"pine_clad")
	p.block(Vector2(-6.,6.),Vector2(0.,3.4),Vector2(4.,4.2),"pine_clad")
	p.block(Vector2(-6.2,6.2),Vector2(3.4,3.52),Vector2(-.3,4.4),"pine_beam",false)
	# What is seen through the window.
	Dress.stand(p,"ctrl_console",-.5,1.3,0)
	Dress.stand(p,"ctrl_chair",-.5,2.4,2)
	Dress.stand(p,"pine_lamp",-1.2,.55,0,1.05)
	p.block(Vector2(-3.,3.),Vector2(0.,2.4),Vector2(3.6,3.98),"room_soffit")
	lamps.append({"at": p.at(-.5,2.8,1.9), "reach": 3.4, "power": 1.4})
	screen("lift",p.frame()*Transform3D(Basis(Vector3.UP,PI),Vector3(-3.6,2.2,.03)),Vector2(2.4,1.12),900)
	screen("clock",p.frame()*Transform3D(Basis(Vector3.UP,PI),Vector3(-.5,2.76,.03)),Vector2(.8,.8),256)
	for u: float in [-3.6,4.4]: p.put("bench",u,0.,-.32,2,Finishes.BENCH)
	put("court_bin",quarter(Vector3(-16.4,LEVEL,220.3),0),Dress.SOLID.court_bin,false)
	Dress.stand(p,"pine_boots",2.2,-.4,2)

func _dress(campus: Campus, node: Node3D, out: RefCounted) -> void:
	_garden(campus,node,out)
	Gondola.hall(out,true)
	campus.bullwheel(node,true)
	for f: Shed.Frame in sheds:
		var p := f.plot
		Dress.plinth(out,p,f.half,f.deep,1.75,"pine_rubble")
		Dress.gables(out,p,f.half,f.deep,7.,3,4.3,"pine_shake","pine_clad","pine_beam","pine_boards")
		out.batch("pine_boards").start(p.turn.z,p.origin)
		out.batch("pine_boards").quad(p.at(-f.half,6.49,0.),p.at(f.half,6.49,0.),p.at(f.half,6.49,f.deep),p.at(-f.half,6.49,f.deep),Vector3.DOWN)
		out.box(p.aabb(Vector2(-1.5,1.5),Vector2(0.,.014),Vector2(.5,2.6)),"court_mat",0.)
		var lit: Array = LAB_LAMPS if f==lab else SHOP_LAMPS
		Dress.wires(out,p,lit,HANG,6.3)
		Dress.wires(out,p,LAB_LONG if f==lab else SHOP_LONG,HANG,6.3,true)
		var name_: Array = ["Field lab","Readings and rocks"] if f==lab else ["Instrument shop","Light, metal, glass"]
		Dress.plate(node,out,p.frame()*Transform3D(Basis(Vector3.UP,PI),Vector3(0.,3.34,-6.62)),name_[0],name_[1],2.2)
	var q := lab.plot
	var sensor := LightSensor.model()
	sensor.transform = q.frame()*Transform3D(Basis(Vector3.UP,2.6),Vector3(4.6,.75,41.4))
	node.add_child(sensor)
	Dress.plate(node,out,q.frame()*Transform3D(Basis(Vector3.UP,PI),Vector3(0.,4.16,43.38)),"Readings beside the prediction","",3.4)
	var h := Plot.new(self,Vector3(-19.,LEVEL,220.8),0)
	Dress.plate(node,out,h.frame()*Transform3D(Basis(Vector3.UP,PI),Vector3(3.,2.86,.03)),"Cable car","To the observatory, 1,800 m",2.6)
	Dress.picture(out,"pine_print",h.frame()*Transform3D(Basis(Vector3.UP,PI),Vector3(3.6,1.86,.02)),Rect2(1240.,912.,800.,640.),1.7)
	Dress.slope(out,h.at(-6.6,4.9,1.9),h.at(6.6,4.9,1.9),Vector3(0.,-.48,-1.),2.5,.12,"pine_shake","pine_boards")
	Dress.slope(out,h.at(-6.6,4.9,1.9),h.at(6.6,4.9,1.9),Vector3(0.,-.48,1.),2.7,.12,"pine_shake","pine_boards")
	for u: float in [-6.,6.]:
		out.batch("pine_clad").start(Vector3.UP,h.origin)
		out.batch("pine_clad").tri(h.at(u,3.5,-.3),h.at(u,3.5,4.4),h.at(u,4.8,1.9),h.turn*Vector3(signf(u),0.,0.))
	var hut := Plot.new(self,HUT,3)
	Dress.slope(out,hut.at(-3.8,3.7,.6),hut.at(3.8,3.7,.6),Vector3(0.,-.28,-1.),3.1,.10,"pine_shake","pine_boards")
	Dress.slope(out,hut.at(-3.8,3.7,.6),hut.at(3.8,3.7,.6),Vector3(0.,-.28,1.),3.7,.10,"pine_shake","pine_boards")
	for u: float in [-3.2,3.2]:
		out.batch("pine_clad").start(Vector3.UP,hut.origin)
		out.batch("pine_clad").tri(hut.at(u,2.86,-2.2),hut.at(u,2.86,4.),hut.at(u,3.62,.6),hut.turn*Vector3(signf(u),0.,0.))
	# The dish itself, which turns.
	_yoke = _turning(node,campus.models.pine_dish_yoke,DISH+Vector3.UP*2.56)
	_bowl = _turning(_yoke,campus.models.pine_dish_bowl,Vector3.UP*(AXLE-2.56))
	_aim(Sight.target(Sight.moment(campus.screens.now),LOW))
	# So few lamps for so many pendants: their round glints would give them away.
	for light in node.get_children(): if light is OmniLight3D: light.light_specular = .05
	Dress.thrift(self,campus,node,THRIFT)

# What all the pendants of a hall give together, from a lamp over each quarter of it. One long lamp over the whole
# floor would cost half a millisecond more to draw.
func _light(p: Plot, deep: float) -> void:
	for u: float in [-18.,18.]:
		for w: float in [-11.,11.]: lamps.append({"at": p.at(u,5.2,deep+w), "reach": 27., "power": 4.2})

const THRIFT := {"pine_stool": [28.,false], "pine_chair": [34.,false], "pine_table": [50.,true], "pine_lamp": [26.,false], "pine_micro": [24.,false], "pine_bench": [56.,false], "pine_glove": [56.,false], "pine_hood": [56.,false],
	"pine_drawers": [44.,false], "pine_rack": [70.,false], "pine_tray": [44.,false], "pine_saw": [50.,false], "pine_kitchen": [46.,false], "pine_coats": [34.,false], "pine_notice": [36.,false], "pine_boots": [28.,false],
	"pine_optic": [50.,false], "pine_lathe": [46.,false], "pine_drill": [40.,false], "pine_grind": [50.,false], "pine_solder": [46.,false], "pine_bins": [46.,false], "pine_vice": [46.,false], "pine_show_a": [36.,false], "pine_show_b": [36.,false], "pine_show_c": [36.,false],
	"room_pendant": [54.,false], "room_locker": [46.,false], "room_plant": [32.,false], "court_ext": [24.,false], "court_exit": [24.,false], "ctrl_chair": [32.,false], "ctrl_console": [36.,false], "pine_lantern": [80.,false], "court_hoop": [45.,false], "pine_logs": [60.,true]}

static func _turning(into: Node3D, mesh: Mesh, at: Vector3) -> Node3D:
	var out := MeshInstance3D.new()
	out.mesh = mesh
	out.position = at
	into.add_child(out)
	return out

func _aim(to: Dictionary) -> void:
	var way := Sight.way("research",0.,to.az)
	_yoke.rotation.y = atan2(way.x,way.z)
	_bowl.rotation.x = -deg_to_rad(to.alt)

# Moss that swells between the ways, the ways themselves, the pool and the troughs, and what grows.
func _garden(campus: Campus, node: Node3D, out: RefCounted) -> void:
	var ground := Dress.Moss.new(GARDEN)
	var lines := []
	for row: Array in PATHS:
		lines.append(Dress.curve(row[0]))
		ground.follow(lines[-1],row[1]+.25)
	for row: Array in ROUNDS: ground.level(row[0],row[1]+.3)
	for x in range(27,119,2): ground.level(Vector2(x,212.),3.2)
	for t: Vector2 in TROUGHS:
		for x in range(int(t.x),int(t.y)+1,2): ground.level(Vector2(x,206.9),.6)
	for row: Array in SEATS: ground.level(Vector2(row[0].x,row[0].z),1.5)
	for row: Array in CHALK: ground.level(Vector2(row[0].x,row[0].z),1.8)
	for p: Vector2 in [Vector2(61.,153.),Vector2(77.5,152.),Vector2(77.5,272.)]: ground.level(p,2.)
	ground.level(POOL,3.8)
	ground.swell(.95,noise)
	for j in ground.grid.y:
		for i in ground.grid.x:
			var d := (GARDEN.position+Vector2(i,j)).distance_to(POOL)
			if d<4.6: ground.tall[j*ground.grid.x+i] = minf(ground.tall[j*ground.grid.x+i],lerpf(-.42,.02,smoothstep(2.2,4.4,d)))
	var field_ := ground.field()
	var feet: Array[Vector3] = []
	for t in pines_: feet.append(t.origin)
	node.add_child(ground.node(feet,campus._finish("pine_moss")))
	for i in PATHS.size(): Dress.ribbon(out,lines[i],PATHS[i][1],LEVEL+.004+.0015*i,"green_gravel")
	for i in ROUNDS.size(): Dress.round_(out,ROUNDS[i][0],ROUNDS[i][1],LEVEL+.018+.001*i,"green_gravel")
	Dress.round_(out,POOL,4.3,LEVEL-.10,"pine_pool")
	for i in TROUGHS.size():
		var t: Vector2 = TROUGHS[i]
		var y := LEVEL+.34-.02*i
		Dress.ribbon(out,PackedVector2Array([Vector2(t.x+.05,206.9),Vector2(t.y-.05,206.9)]),.34,y,"pine_brook")
		# Each runs out by a lip of bronze, into the ground or the next.
		out.box(AABB(Vector3(t.y+.02,y-.03,206.82),Vector3(.34,.03,.16)),"brass",.004)
		out.rod(Vector3(t.y+.30,y-.01,206.9),Vector3(t.y+.38,LEVEL+.01,206.9),.025,"room_edge",.035,6)
		out.box(AABB(Vector3(t.y+.12,LEVEL-.02,206.6),Vector3(.6,.05,.6)),"court_grating",0.)
	for i in pines_.size():
		var to := pines_[i]
		to.origin.y = field_.at(Vector2(to.origin.x,to.origin.z))-.04
		Dress.pine("pine_tree_a" if i%2 else "pine_tree_b",to,node)
	# Low growth in drifts on the swells, and stones along the ways.
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	var grass: Array[Transform3D] = []
	var shrub: Array[Transform3D] = []
	var dwarf: Array[Transform3D] = []
	var stones: Array[Transform3D] = []
	for k in 1500:
		var i := rng.randi_range(2,ground.grid.x-3)
		var j := rng.randi_range(2,ground.grid.y-3)
		var off: float = ground.off[j*ground.grid.x+i]
		if off<.9: continue
		var p := GARDEN.position+Vector2(i,j)+Vector2(rng.randf(),rng.randf())-Vector2(.5,.5)
		if p.distance_to(POOL)<4.6: continue
		var drift := noise.get_noise_2d(p.x*9.+80.,p.y*9.)
		var at := Vector3(p.x,field_.at(p)-.03,p.y)
		var big := rng.randf_range(.55,1.)
		var turn := Basis(Vector3.UP,rng.randf()*TAU)
		if drift>.10: grass.append(Transform3D(turn.scaled(Vector3.ONE*big*.8),at))
		elif drift<-.14 and off>1.6: shrub.append(Transform3D(turn.scaled(Vector3.ONE*big),at))
		elif off>3. and absf(p.y-212.)>7. and rng.randf()<.10: dwarf.append(Transform3D(turn.scaled(Vector3.ONE*big*.9),at))
	for i in lines.size():
		var line: PackedVector2Array = lines[i]
		for k in line.size()-1:
			for s: float in [-1.,1.]:
				if rng.randf()<.35: continue
				var p: Vector2 = line[k]+(line[k+1]-line[k]).orthogonal().normalized()*s*(PATHS[i][1]+rng.randf_range(.0,.16))
				if AXIS.grow(.6).has_point(p) or not GARDEN.has_point(p) or lines.any(func(l: PackedVector2Array) -> bool: return l!=line and _near(l,p)<1.2): continue
				var big := rng.randf_range(.10,.24)
				stones.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(big,big*.8,big)),Vector3(p.x,LEVEL-.01,p.y)))
	for k in 40:
		var a := TAU*k/40.
		var big := rng.randf_range(.22,.5)
		var p := POOL+Vector2.from_angle(a)*(4.2+rng.randf_range(-.2,.35))
		stones.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(big,big*.7,big)),Vector3(p.x,LEVEL-.02,p.y)))
	Garden.strew(campus.models.court_grass,grass,"Grass",node,20.,46.)
	Garden.strew(campus.models.court_shrub,shrub,"Bracken",node,20.,46.)
	Garden.strew(campus.models.pine_dwarf,dwarf,"Dwarf",node,40.,0.,null,true)
	Garden.strew(campus.models.boulder_a,stones,"Stone",node,20.,50.)
	moss = field_

static func _near(line: PackedVector2Array, p: Vector2) -> float:
	var best := 1e9
	for i in range(0,line.size(),2): best = minf(best,line[i].distance_squared_to(p))
	return sqrt(best)

# WHAT ITS SCREENS SAY

func tell(show: String, campus: Campus) -> Variant:
	var now: Dictionary = campus.screens.now
	var jd := Sight.moment(now)
	match show:
		"lift": return Dress.tell_lift(campus,true)
		"dish":
			# It is pointed again every few seconds, as slowly as the sky turns.
			var to := Sight.target(snappedf(jd,5./86400.),LOW)
			if _yoke!=null: _aim(to)
			return {"time": Screens.time(now.hour), "date": Sight.date(jd), "id": to.id, "alt": snappedf(to.alt,.1), "az": snappedf(to.az,.1), "au": to.au}
		"compare": return _reading(now,snappedf(jd,1./24.))
	return 0

func paint(show: String, s: Sheet, d: Variant) -> void:
	match show:
		"lift": Dress.paint_lift(s,d)
		"dish": _paint_dish(s,d)
		"compare": _paint_compare(s,d)

func _paint_dish(s: Sheet, d: Dictionary) -> void:
	var k := s.size.x/1024.
	s.box(Rect2(Vector2.ZERO,s.size),Color(.035,.055,.060))
	var far: bool = str(d.id).begins_with("Voyager")
	s.words(Vector2(40.,56.)*k,"Listening to" if far else "Pointed at",roundi(28*k),Screens.GREY)
	s.words(Vector2(40.,112.)*k,d.id if d.id!="" else "Nothing: stowed",roundi(62*k),Screens.WHITE,-1,600)
	s.words(Vector2(s.size.x-40.*k,50.*k),d.time,roundi(34*k),Screens.WHITE,1)
	s.words(Vector2(s.size.x-40.*k,90.*k),d.date,roundi(24*k),Screens.GREY,1)
	# The sky from straight overhead, its rim the horizon, north up and east to the left as one lies looking at it.
	var c := Vector2(800.,350.)*k
	var r := 178.*k
	s.dot(c,r,Color(.06,.10,.13))
	for a: float in [0.,30.,60.]: s.ring(c,r*(90.-a)/90.,Color(.20,.28,.32),2.*k)
	for i in 4: s.words(c+Vector2(-sin(i*PI*.5),-cos(i*PI*.5))*(r+20.*k),["N","E","S","W"][i],roundi(22*k),Screens.GREY,0,600)
	s.ring(c,r*(90.-LOW)/90.,Color(.55,.30,.16),2.*k)
	if d.id!="":
		var p: Vector2 = c+Vector2(-sin(deg_to_rad(d.az)),-cos(deg_to_rad(d.az)))*r*(90.-d.alt)/90.
		s.rule(c,p,Color(.30,.55,.60),2.*k)
		s.ring(p,17.*k,Screens.CYAN,3.*k)
		s.dot(p,6.*k,Screens.WHITE)
	var rows := [["Height","%.1f°" % d.alt],["Bearing","%.1f° %s" % [d.az,Sight.compass(d.az)]]]
	if is_finite(d.au):
		var t: float = d.au*Sight.AU_S
		rows.append(["Distance","%.2f AU" % d.au])
		rows.append(["Light takes","%d h %02d min" % [floori(t/3600.),floori(fmod(t,3600.)/60.)] if t>=3600. else "%d min" % roundi(t/60.)])
	else: rows.append(["Kind","Radio source, to check by"])
	if far:
		# The transmitter's power spread over a sphere that wide, and what a cooled receiver hisses with.
		var got := Sight.caught(d.au)
		var n := floori(log(got)/log(10.))
		rows.append(["We catch","%.1f × 10^%d W" % [got/pow(10.,n),n]])
		rows.append(["Over the noise","%d times, in 1 Hz" % roundi(got/Sight.NOISE)])
	for i in rows.size():
		var y: float = (188.+52.*i)*k
		s.words(Vector2(40.*k,y),rows[i][0],roundi(27*k),Screens.GREY)
		s.words(Vector2(530.*k,y),rows[i][1],roundi(30*k),Screens.WHITE,1)
	s.words(Vector2(40.,s.size.y/k-38.)*k,"The dish turns with it" if d.id!="" else "Nothing it follows is %d° up" % LOW,roundi(23*k),Screens.DIM)

# The Sun over the place where her light sensor stands, or where the lander comes down, since it last rose there; and
# what the sensor wrote, if it has. A row of Screens.now.sensors is LightSensor's own capture with where on the Moon
# it is ("lat", "lon") and the Julian date it began ("jd").
var _curve := {}
func _reading(now: Dictionary, jd: float) -> Dictionary:
	var rows: Array = now.get("sensors",[])
	var row: Dictionary = rows[-1] if not rows.is_empty() else {}
	var lat: float = row.get("lat",FlightScenarios.LUNAR_SITE.over[0])
	var lon: float = row.get("lon",FlightScenarios.LUNAR_SITE.over[1])
	var about: float = row.get("jd",jd)
	if _curve.get("key")!=[lat,lon,snappedf(about,1.)]:
		var rose := Sight.sunrise(about,lat,lon)
		var out := PackedVector2Array()
		for i in 75: out.append(Vector2(.4*i,Sight.moonlit(rose+.4*i,lat,lon)))
		_curve = {"key": [lat,lon,snappedf(about,1.)], "rose": rose, "points": out}
	var got := PackedVector2Array()
	var off := 0.
	var lit := 0
	for pair: Array in row.get("log",[]):
		var t: float = row.jd+pair[0]/86400.
		# The sheet is one lunar day wide.
		if t-_curve.rose>29.6: break
		got.append(Vector2(t-_curve.rose,pair[1]))
		var due := Sight.moonlit(t,lat,lon)
		if due<=0.: continue
		off += pair[1]-due
		lit += 1
	return {"lat": lat, "lon": lon, "rose": _curve.rose, "points": _curve.points, "at": jd-_curve.rose, "now": roundi(Sight.moonlit(jd,lat,lon)), "got": got, "off": off/maxi(1,lit)}

func _paint_compare(s: Sheet, d: Dictionary) -> void:
	var k := s.size.x/1280.
	s.box(Rect2(Vector2.ZERO,s.size),Color(.035,.050,.062))
	s.words(Vector2(44.,46.)*k,"Sunlight on a level plate on the Moon",roundi(38*k),Screens.WHITE,-1,600)
	s.words(Vector2(44.,88.)*k,"%.1f° N  %.1f° W, near Aristarchus" % [d.lat,-d.lon] if d.got.is_empty() else "%.2f°  %.2f°, where the sensor stands" % [d.lat,d.lon],roundi(25*k),Screens.GREY)
	s.words(Vector2(1236.,46.)*k,"%d W/m²" % d.now,roundi(38*k),Screens.GLOW,1,600)
	s.words(Vector2(1236.,88.)*k,"predicted there now",roundi(25*k),Screens.GREY,1)
	var frame := func(top: float, tall: float, head: String, c: Color) -> Callable:
		var r := Rect2(Vector2(130.,top)*k,Vector2(1106.,tall)*k)
		s.box(r,Color(.055,.080,.095))
		var on := func(p: Vector2) -> Vector2: return r.position+Vector2(p.x/29.6,1.-p.y/1450.)*r.size
		for y: float in [0.,500.,1000.]:
			s.rule(on.call(Vector2(0.,y)),on.call(Vector2(29.6,y)),Color(.16,.21,.24),1.5*k)
			s.words(on.call(Vector2(0.,y))-Vector2(14.*k,0.),"%d" % y,roundi(21*k),Screens.GREY,1)
		s.words(r.position+Vector2(r.size.x-18.*k,24.*k),head,roundi(25*k),c,1,600)
		return on
	var above: Callable = frame.call(122.,214.,"Predicted from the Sun's place",Screens.GLOW)
	var below: Callable = frame.call(356.,190.,"Measured",Screens.CYAN)
	var line := PackedVector2Array()
	var faint := PackedVector2Array()
	for p: Vector2 in d.points:
		line.append(above.call(p))
		faint.append(below.call(p))
	s.path(line,Screens.GLOW,4.*k)
	for i in range(0,faint.size()-1,2): s.rule(faint[i],faint[i+1],Color(.42,.33,.22),2.*k)
	if d.at>=0. and d.at<29.6:
		s.rule(above.call(Vector2(d.at,0.)),above.call(Vector2(d.at,1450.)),Color(.55,.60,.62),2.*k)
		s.dot(above.call(Vector2(d.at,d.now)),8.*k,Screens.WHITE)
	if d.got.is_empty():
		var mid: Vector2 = below.call(Vector2(14.8,760.))
		s.words(mid,"Waiting for a reading",roundi(32*k),Screens.WHITE,0,600)
		s.words(mid+Vector2(0.,38.*k),"A light sensor's record is drawn here once it is home from the Moon",roundi(24*k),Screens.GREY,0)
	else:
		var trace := PackedVector2Array()
		for p: Vector2 in d.got: trace.append(below.call(p))
		s.path(trace,Screens.CYAN,4.*k)
		s.dot(trace[-1],7.*k,Screens.WHITE)
	for day in range(0,30,5): s.words(below.call(Vector2(day,0.))+Vector2(0.,22.*k),str(day),roundi(21*k),Screens.GREY,0 if day>0 else -1)
	s.words(Vector2(44.,614.)*k,"Days since the Sun rose there, %s" % Sight.date(d.rose),roundi(24*k),Screens.GREY)
	if not d.got.is_empty(): s.words(Vector2(1236.,614.)*k,"Measured less predicted: %+.0f W/m² on average by day" % d.off,roundi(24*k),Screens.WHITE,1)
