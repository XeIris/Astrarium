class_name Terrace
extends Precinct

# The Academic area in the terrace's own metres: the sea is toward -z, the planning room
# up three steps toward +z, the shuttle's apron toward +x. Behind the room the green runs
# level to the maglev station.

const Plot := preload("res://sim/expedition/plot.gd")
const Station := preload("res://sim/expedition/station.gd")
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

## The green, from the back of the planning room to the station's front, and its walks
## from middle to middle: {from, to, half (width)}.
const GREEN := Rect2(-44.,BACK,186.,245.2)
const WALKS := [
	{"from": Vector2(0.,16.8), "to": Vector2(0.,212.), "half": 3.},
	{"from": Vector2(-3.,212.), "to": Vector2(142.,212.), "half": 3.},
	{"from": Vector2(2.,38.), "to": Vector2(138.,206.), "half": 1.7},
]
const SPHERE := Vector3(0.,FLOOR,122.)
## Its own finishes (Finishes) and models (assets/campus/props/).
const FINISHES := {
	"room_floor": {"map": "wood", "tint": "8a6c4e", "tile": 1., "depth": 1., "gloss": .42, "slab": Vector2(.18,2.1), "joint": .0009, "vary": .13, "lip": .003, "heave": .008, "fill": "2a1f17"},
	"room_wall": {"map": "plaster", "tint": "c9c4ba", "gloss": .84, "depth": .7, "relief": .7, "drift": .015},
	"room_ceiling": {"map": "acoustic", "tint": "cfccc5", "gloss": .92, "depth": .6, "slab": Vector2(1.2,.6), "joint": .003, "bond": 0., "vary": .015, "lip": .002, "heave": .002, "fill": "4a4844"},
	"room_clad": {"map": "wood", "tint": "7f7060", "tile": 1.1, "depth": 1.1, "gloss": .74, "slab": Vector2(.14,4.), "joint": .0035, "vary": .17, "lip": .005, "heave": .012, "drift": .10, "fill": "15100c"},
	"room_soffit": {"map": "wood", "tint": "957a5c", "tile": 1.1, "depth": 1., "gloss": .60, "slab": Vector2(.14,5.), "joint": .003, "vary": .13, "lip": .004, "heave": .008, "fill": "17110d"},
	"room_fascia": {"map": "concrete", "tint": "a8a59d", "gloss": .80, "depth": 1., "relief": .6, "drift": .03, "grime": .05, "slab": Vector2(2.4,6.), "joint": .005, "bond": 0., "vary": .03, "lip": .006, "fill": "3a3835"},
	"room_board": {"map": "room_board", "tile": 2.4, "tint": "9c9890", "gloss": .84, "depth": 1.2, "drift": .05, "grime": .08, "slab": Vector2(400.,400.), "joint": 0., "heave": 0.},
	"room_coping": {"map": "stone", "tint": "a8a39b", "gloss": .64, "depth": 1.2, "drift": .04, "grime": .06, "bare": ["bdb8af",.3], "rubbed": .55},
	"room_steel": {"map": "brushed", "tint": "a4a6a6", "tile": .3, "depth": .45, "relief": .6, "gloss": .34, "metal": 1., "bare": ["c4c6c6",.5], "rubbed": .22},
	"room_zinc": {"map": "brushed", "tint": "7f8588", "gloss": .52, "metal": 1., "drift": .12, "grime": .10, "bare": ["9a9fa1",.4]},
	"room_frame": {"map": "paint", "tint": "3d3a36", "gloss": .46, "bare": ["6e675d",.35], "rubbed": .34},
	"room_gasket": {"map": "rubber", "tint": "2a2c2f", "gloss": .82, "relief": .15, "spec": .4},
	"room_mat": {"map": "rubber", "tint": "303336", "gloss": .80, "spec": .4},
	"room_dark": {"map": "paint", "tint": "33373d", "gloss": .56, "bare": ["6b6f75",.4], "rubbed": .40},
	"room_powder": {"map": "paint", "tint": "b4b6b2", "gloss": .60, "bare": ["d0d0cb",.2]},
	"room_solid": {"map": "stone", "tint": "ccc8bf", "tile": .5, "depth": .35, "relief": .1, "gloss": .40, "drift": .02},
	"room_locker": {"map": "paint", "tint": "5d7378", "gloss": .54, "bare": ["9aa2a3",.5], "rubbed": .38},
	"room_oak": {"map": "wood", "tint": "94714c", "tile": 1.1, "depth": 1., "gloss": .50, "vary": .10, "bare": ["b39168",.3], "rubbed": .40},
	"room_rail": {"map": "wood", "tint": "7d5c3e", "tile": .9, "depth": 1.1, "gloss": .54, "vary": .12, "rubbed": .36},
	"room_cloth": {"map": "cloth", "tint": "6f7471", "gloss": .96, "spec": .25, "drift": .06},
	"room_weave": {"map": "cloth", "tint": "3f4a54", "tile": .16, "gloss": .96, "spec": .25},
	"room_accent_cloth": {"map": "cloth", "tint": "94552f", "tile": .24, "gloss": .97, "spec": .2, "drift": .06},
	"room_accent": {"map": "paint", "tint": "95502c", "gloss": .50, "bare": ["b0826a",.3]},
	"room_rug": {"map": "carpet", "tint": "77716a", "gloss": .98, "spec": .15, "drift": .08},
	"room_paper": {"map": "paint", "tint": "cbc5b6", "gloss": .92, "relief": .3},
	"room_moon": {"map": "concrete", "tint": "8d8a84", "tile": .5, "gloss": .85, "relief": 2.},
	"room_rock": {"map": "concrete", "tint": "5d554d", "tile": .35, "gloss": .88, "relief": 2.4, "vary": .30},
	"room_foil": {"map": "brushed", "tint": "b48a4a", "tile": .2, "gloss": .30, "metal": 1., "relief": 3.},
	"room_leaf": {"map": "paint", "tint": "3f5a34", "gloss": .46, "vary": .18, "drift": .20},
	"room_case": {"map": "paint", "tint": "56604f", "gloss": .62, "relief": 2., "bare": ["8b9084",.45], "rubbed": .44},
	"room_ring": {"map": "vinyl", "tint": "b34a22", "gloss": .56, "relief": .5},
	"room_beacon": {"map": "paint", "tint": "b3641c", "gloss": .18, "relief": 0.},
	"room_safety": {"map": "paint", "tint": "b98d2a", "gloss": .50, "drift": .08, "bare": ["6f6b62",.75], "rubbed": .40},
	"room_tread": {"map": "room_tread", "tile": .24, "tint": "94979a", "gloss": .42, "metal": 1., "grime": .15},
	"room_edge": {"map": "paint", "tint": "4f7a68", "gloss": .14, "relief": 0.},
	"room_tide": {"shader": "tide", "map": "room_board", "tile": 2.4, "tint": "9a968e", "gloss": .86, "drift": .08, "water": Crescent.WATER},
	"room_marking": {"shader": "marking", "tint": "b08a32", "wear": .34},
	"room_print": {"shader": "print", "map": "room_print", "gloss": .84, "spec": .4},
	"room_framed": {"shader": "print", "map": "room_print", "gloss": .06},
	"room_screen": {"shader": "print", "map": "room_print", "gloss": .16, "lit": 1.5},
	"room_books": {"shader": "print", "map": "room_books", "across": 1., "gloss": .72},
	"room_glass": {"shader": "glazing", "hold": .07},
	"room_door": {"shader": "glazing", "hold": .07, "ground": 0., "dots": Vector2(1.04,1.04)},
	"room_front_glass": {"shader": "glazing", "hold": .07, "ground": FLOOR, "dots": Vector2(1.04,1.04)},
}
const PROPS: Array[String] = ["room_table","room_desk","room_desk_a","room_desk_b","room_chair","room_seat","room_shelf","room_cabinet","room_locker","room_screen",
	"room_chart_site","room_chart_lander","room_chart_transfer","room_chart_stars","room_pendant","room_downlight","room_vent","room_front","room_back","room_plant",
	"room_case","room_post","room_bay","room_steprail","room_lifering","room_bollard","room_stairs","room_cart","room_chock","room_tiedown","room_drain",
	"room_sconce","room_service","room_pipe","room_stand","room_sign"]
## What the lamp over the table shines on: finishes of the room's blocks, then models. Everything else is outside,
## where its reach goes through the walls, or is the mirror, which would show only its glare.
const LIT: Array[String] = ["room_floor","room_wall","room_ceiling","room_powder","room_paper","room_oak","room_rug","room_mat",
	"room_table","room_desk","room_desk_a","room_desk_b","room_chair","room_seat","room_shelf","room_cabinet","room_locker","room_screen",
	"room_chart_site","room_chart_lander","room_chart_transfer","room_chart_stars","room_pendant","room_vent","room_front","room_back","room_plant"]
## Models that throw a shadow worth drawing. The sun comes only a little way into the room, and not at all behind it.
const SHADY: Array[String] = ["bench","room_front","room_case","room_post","room_bay","room_steprail","room_lifering","room_bollard","room_stairs","room_cart"]
## The wall screens' pictures: where their middles are.
const SCREENS := [Vector3(-3.6,FLOOR+1.70,BACK-.2),Vector3(3.6,FLOOR+1.70,BACK-.2)]

## How far the planning room's front doors stand open, 0 to 1.
var door: float:
	get: return gates[0].open
	set(v): gates[0].open = v

func _init(shuttle: Dictionary = {}) -> void:
	title = "Academic"
	open = true
	tracked = true
	first = FIRST
	for i in STEPS: risers.append(Vector2(FIRST+i*DEPTH,RISE))
	_terrace()
	_room()
	if not shuttle.is_empty(): _hull(shuttle)
	_green()
	station = Plot.new(self,Crescent.DOCK,1)
	Station.lay(station)
	Carriage.lay(station)
	floors.append_array([Rect2(-EDGE,SEA,2.*EDGE,FRONT-SEA),Rect2(-PORCH,FRONT,2.*PORCH,BACK-FRONT),Rect2(EDGE,APRON_SEA,APRON.x-EDGE,APRON.y-APRON_SEA)])
	settle()
	adjoin(Academy.new())

func _terrace() -> void:
	block(Vector2(-EDGE,EDGE),Vector2(-.6,0.),Vector2(SEA,FRONT),"deck",false)
	block(Vector2(EDGE,APRON.x),Vector2(-.7,0.),Vector2(APRON_SEA,APRON.y),"apron",false)
	for i in STEPS-1:
		var z := FIRST+i*DEPTH
		block(Vector2(-STAIR,STAIR),Vector2(0.,(i+1)*RISE),Vector2(z,LIP),"deck",false)
	for i in STEPS:
		# A metal nosing with two lines of grip.
		var z := FIRST+i*DEPTH
		var y := (i+1)*RISE
		block(Vector2(-STAIR,STAIR),Vector2(y-.036,y+.0015),Vector2(z-.004,z+.050),"room_steel",false,false)
		for k: float in [.012,.030]: block(Vector2(-STAIR+.03,STAIR-.03),Vector2(y,y+.0035),Vector2(z+k,z+k+.009),"room_gasket",false,false)
	block(Vector2(-PORCH,PORCH),Vector2(0.,FLOOR),Vector2(LIP,FRONT),"deck",false)
	put("room_steprail",quarter(Vector3(0.,0.,FIRST),0),[AABB(Vector3(-2.52,.84,-.73),Vector3(.21,.55,2.08)),AABB(Vector3(2.31,.84,-.73),Vector3(.21,.55,2.08))],false)
	# The planters: board-marked concrete under a coping of honed stone.
	pair(Vector2(STAIR,PORCH),Vector2(0.,FLOOR+.40),Vector2(5.3,LIP),"room_board")
	pair(Vector2(STAIR+.12,PORCH-.12),Vector2(FLOOR+.36,FLOOR+.415),Vector2(5.42,LIP-.12),"soil",false,false)
	var cap := Vector2(FLOOR+.40,FLOOR+.46)
	for k in 4:
		var x := Vector2(STAIR-.02+1.06*k,STAIR-.02+1.06*(k+1)-.004)
		for z: Vector2 in [Vector2(5.28,5.43),Vector2(LIP-.14,LIP+.01)]: pair(x,cap,z,"room_coping",false,false)
	for x: Vector2 in [Vector2(STAIR-.02,STAIR+.13),Vector2(PORCH-.13,PORCH+.016)]:
		for z: Vector2 in [Vector2(5.434,6.163),Vector2(6.167,LIP-.144)]: pair(x,cap,z,"room_coping",false,false)
	pair(Vector2(PORCH-.18,PORCH),Vector2(0.,FLOOR+.95),Vector2(LIP,FRONT),"room_board")
	pair(Vector2(PORCH-.20,PORCH+.02),Vector2(FLOOR+.95,FLOOR+1.),Vector2(LIP+.012,FRONT),"room_coping",false,false)
	pair(Vector2(PORCH,EDGE),Vector2(0.,2.3),Vector2(FRONT-.2,FRONT),"room_board")
	for k in 2: pair(Vector2(PORCH+1.2*k,PORCH+1.2*(k+1)-.004),Vector2(2.3,2.36),Vector2(FRONT-.23,FRONT+.03),"room_coping",false,false)
	put("room_sign",quarter(Vector3(7.5,1.62,FRONT-.2),2),[])
	put("room_sconce",quarter(Vector3(7.5,1.98,FRONT-.2),2),[])
	for x in range(-6,7): put("room_drain",quarter(Vector3(x,0.,5.18),0),[])
	# Seats facing the sea, clear of the way to the steps.
	for x: float in [-5.6,5.6]: put("bench",quarter(Vector3(x,0.,-.66),0),Finishes.BENCH)
	var c := CASE
	put("room_case",quarter(Vector3(c.x,0.,c.z),3),[AABB(Vector3(-.19,0.,-.19),Vector3(.38,c.y,.38))],false)
	rail(Vector2(-EDGE,SEA),Vector2(EDGE,SEA))
	rail(Vector2(-EDGE,SEA),Vector2(-EDGE,FRONT-.2))
	rail(Vector2(EDGE,SEA),Vector2(EDGE,GATE.x))
	rail(Vector2(EDGE,GATE.y),Vector2(EDGE,FRONT-.2))
	rail(Vector2(EDGE,APRON_SEA),Vector2(APRON.x,APRON_SEA))
	rail(Vector2(EDGE,APRON_SEA),Vector2(EDGE,SEA))
	rail(Vector2(APRON.x,APRON_SEA),Vector2(APRON.x,APRON.y))
	rail(Vector2(EDGE,APRON.y),Vector2(APRON.x,APRON.y))
	rail(Vector2(EDGE,FRONT),Vector2(EDGE,APRON.y))
	put("room_lifering",quarter(Vector3(-5.25,.62,SEA+.035),0),[AABB(Vector3(-.36,-.36,0.),Vector3(.72,.74,.12))],false)
	for x: float in [-EDGE+.24,-3.,3.,EDGE-.24]: put("room_bollard",quarter(Vector3(x,0.,SEA+.20),0),[AABB(Vector3(-.06,0.,-.06),Vector3(.12,.62,.12))],false)
	_apron()

# What the shuttle's stand has on it. The steps go up to her side from the painted way.
func _apron() -> void:
	put("room_stairs",quarter(Vector3(14.9,0.,.5*(GATE.x+GATE.y)),0),[AABB(Vector3(-.03,0.,-.46),Vector3(1.43,1.6,.92))],false)
	put("room_cart",quarter(CART,2),[AABB(Vector3(-.72,0.,-.40),Vector3(1.44,1.03,.80))])
	for at: Vector2 in [Vector2(18.35,4.9),Vector2(22.85,4.9),Vector2(20.6,-5.2)]: put("room_chock",quarter(Vector3(at.x,0.,at.y),0),[])
	for at: Vector2 in [Vector2(12.6,-9.6),Vector2(28.6,-9.6),Vector2(16.4,9.4),Vector2(24.8,9.4),Vector2(28.6,1.)]: put("room_tiedown",quarter(Vector3(at.x,0.,at.y),0),[])
	put("room_stand",quarter(Vector3(EDGE-.012,.60,5.),3),[])

const CART := Vector3(15.7,0.,7.6)

func _room() -> void:
	rooms.append(AABB(Vector3(.2-PORCH,FLOOR-.2,FRONT+.1),Vector3(2.*PORCH-.4,CEILING-FLOOR+.2,BACK-FRONT-.3)))
	# The front doors, then the ones to the green.
	for z: float in [FRONT+.1075,BACK-.1]: gates.append(Gate.new(Vector3(0.,FLOOR,z),DOOR))
	_shell()
	_front()
	_furnish()

# Floor, walls and roof. Timber boards outside and plaster inside share each wall's thickness.
func _shell() -> void:
	block(Vector2(-PORCH,PORCH),Vector2(0.,FLOOR-.03),Vector2(FRONT,BACK),"room_board",false)
	block(Vector2(-PORCH,PORCH),Vector2(FLOOR-.03,FLOOR),Vector2(FRONT,BACK),"room_floor",false)
	var out := .7
	block(Vector2(-PORCH-out,PORCH+out),Vector2(CEILING,CEILING+.30),Vector2(FRONT-1.5,BACK+.3),"room_fascia",false)
	block(Vector2(-PORCH-out+.03,PORCH+out-.03),Vector2(CEILING-.022,CEILING),Vector2(FRONT-1.47,FRONT),"room_soffit",false)
	block(Vector2(-PORCH-out+.03,PORCH+out-.03),Vector2(CEILING-.022,CEILING),Vector2(BACK,BACK+.27),"room_soffit",false)
	pair(Vector2(PORCH,PORCH+out-.03),Vector2(CEILING-.022,CEILING),Vector2(FRONT,BACK),"room_soffit",false)
	# A flashing over the roof's edge, and the strip the rain drips from.
	for y: Vector3 in [Vector3(CEILING+.265,CEILING+.325,.018),Vector3(CEILING-.014,CEILING+.020,.008)]:
		for z: Vector2 in [Vector2(FRONT-1.5-y.z,FRONT-1.5+.05),Vector2(BACK+.25,BACK+.3+y.z)]: block(Vector2(-PORCH-out-y.z,PORCH+out+y.z),Vector2(y.x,y.y),z,"room_zinc",false,false)
		pair(Vector2(PORCH+out-.05,PORCH+out+y.z),Vector2(y.x,y.y),Vector2(FRONT-1.45,BACK+.25),"room_zinc",false,false)
	for x: float in [1.3,3.9,6.5]:
		for side: float in [-x,x]: put("room_downlight",quarter(Vector3(side,CEILING-.022,FRONT-.75),0),[],false)
	block(Vector2(-PORCH,PORCH),Vector2(CEILING-.03,CEILING),Vector2(FRONT+.14,BACK-.2),"room_ceiling",false)
	for x: float in [1.8,4.8]:
		for at: Vector2 in [Vector2(-x,9.6),Vector2(x,9.6),Vector2(-x,15.6),Vector2(x,15.6)]: put("room_downlight",quarter(Vector3(at.x,CEILING-.03,at.y),0),[],false)
	for x: float in [-3.3,3.3]: put("room_vent",quarter(Vector3(x,CEILING-.03,14.4),0),[],false)
	pair(Vector2(PORCH-.2,PORCH-.1),Vector2(FLOOR,CEILING),Vector2(FRONT+.07,BACK),"room_wall")
	pair(Vector2(PORCH-.2,PORCH-.1),Vector2(FLOOR,CEILING),Vector2(FRONT,FRONT+.07),"room_clad")
	pair(Vector2(PORCH-.1,PORCH),Vector2(FLOOR,CEILING),Vector2(FRONT,BACK),"room_clad")
	# The back wall, and the way through it to the green.
	for w: Array in [[Vector2(BACK-.2,BACK-.1),"room_wall"],[Vector2(BACK-.1,BACK),"room_clad"]]:
		pair(Vector2(DOOR+.02,PORCH-.1),Vector2(FLOOR,CEILING),w[0],w[1])
		block(Vector2(-DOOR-.02,DOOR+.02),Vector2(FLOOR+2.4,CEILING),w[0],w[1],false)
	put("room_back",quarter(Vector3(0.,FLOOR,BACK-.2),0),[AABB(Vector3(-DOOR-.12,0.,-.04),Vector3(.12,2.4,.28)),AABB(Vector3(DOOR,0.,-.04),Vector3(.12,2.4,.28))],false)
	block(Vector2(-DOOR-.13,DOOR+.13),Vector2(FLOOR+2.45,CEILING-.03),Vector2(BACK-.212,BACK-.2),"room_oak",false,false)
	# A course of concrete at its foot, and stones to drain what runs off the roof.
	pair(Vector2(DOOR+.14,PORCH+.024),Vector2(-.6,FLOOR+.17),Vector2(BACK,BACK+.024),"room_board",false,false)
	pair(Vector2(PORCH,PORCH+.024),Vector2(-.6,FLOOR+.17),Vector2(FRONT,BACK),"room_board",false,false)
	block(Vector2(-PORCH-1.,PORCH+1.),Vector2(-.6,FLOOR-.012),Vector2(BACK,17.9),"gravel",false,false)
	put("room_service",quarter(Vector3(-5.2,FLOOR,BACK+.024),0),[AABB(Vector3(-.47,0.,0.),Vector3(.94,1.36,.33)),AABB(Vector3(-.33,1.36,0.),Vector3(.14,1.2,.09))])
	for x: float in [-6.35,6.35]: put("room_pipe",quarter(Vector3(x,FLOOR,BACK+.024),0),[AABB(Vector3(-.05,0.,0.),Vector3(.10,2.9,.11))],false)
	for x: float in [-1.75,1.75]: put("room_sconce",quarter(Vector3(x,FLOOR+2.05,BACK),0),[])
	put("room_sign",quarter(Vector3(-2.7,FLOOR+1.62,BACK),0),[])
	put("bench",quarter(Vector3(4.3,FLOOR,17.32),0),Finishes.BENCH)

# The glass front: one frame, its panes, and a beam above.
func _front() -> void:
	var top := FLOOR+2.4
	block(Vector2(-PORCH+.2,PORCH-.2),Vector2(top,CEILING),Vector2(FRONT,FRONT+.07),"room_clad")
	block(Vector2(-PORCH+.2,PORCH-.2),Vector2(top,CEILING),Vector2(FRONT+.07,FRONT+.14),"room_wall")
	var frame: Array[AABB] = []
	for side: float in [-1.,1.]:
		for x: float in [DOOR+.06,3.0,4.7,PORCH-.2]: frame.append(AABB(Vector3(side*x-.05,0.,0.),Vector3(.10,2.4,.14)))
		for x: Vector2 in [Vector2(DOOR+.11,2.95),Vector2(3.05,4.65),Vector2(4.75,PORCH-.2)]:
			frame.append(AABB(Vector3(x.x if side>0. else -x.y,0.,0.),Vector3(x.y-x.x,.10,.14)))
			frame.append(AABB(Vector3(x.x if side>0. else -x.y,.10,.06),Vector3(x.y-x.x,2.3,.02)))
	put("room_front",quarter(Vector3(0.,FLOOR,FRONT),0),frame,false)
	for x: Vector2 in [Vector2(DOOR+.11,2.95),Vector2(3.05,4.65),Vector2(4.75,PORCH-.2)]: pair(x,Vector2(FLOOR+.08,top-.05),Vector2(FRONT+.058,FRONT+.076),"room_front_glass",false,false)
	# Blinds, rolled most of the way up, beside where the doors run.
	for x: Vector2 in [Vector2(3.03,4.66),Vector2(4.74,PORCH-.24)]:
		pair(Vector2(x.x-.03,x.y+.03),Vector2(top+.01,top+.10),Vector2(FRONT+.14,FRONT+.23),"room_powder",false,false)
		pair(x,Vector2(top-.42,top+.02),Vector2(FRONT+.176,FRONT+.179),"room_paper",false,false)
		pair(x,Vector2(top-.445,top-.415),Vector2(FRONT+.168,FRONT+.187),"room_powder",false,false)

func _furnish() -> void:
	var wall := PORCH-.2
	# One light over the table, wall to wall, does for the room.
	for k in 4: put("room_pendant",quarter(Vector3(-4.35+2.9*k,CEILING-.03,TABLE.z),0),[],false)
	for x: float in [-3.3,3.3]: lamps.append({"at": Vector3(x,CEILING-.60,TABLE.z), "reach": 7.4, "power": 3.2})
	put("room_table",quarter(TABLE,0),[AABB(Vector3(-.95,0.,-.36),Vector3(1.9,.80,.72)),AABB(Vector3(-1.35,.80,-.66),Vector3(2.7,.10,1.32))])
	# Desks along the back, a chair at each and a screen above.
	for k in 2:
		var x: float = SCREENS[k].x
		put("room_desk",quarter(Vector3(x,FLOOR,BACK-.2),2),[AABB(Vector3(-1.5,0.,0.),Vector3(3.,.76,.70))])
		put("room_chair",quarter(Vector3(x+(.10 if k==0 else -.02),FLOOR,BACK-.73),2),[AABB(Vector3(-.27,0.,-.22),Vector3(.54,.95,.56))],false)
		put("room_screen",quarter(SCREENS[k],2),[AABB(Vector3(-1.07,-.52,0.),Vector3(2.14,1.04,.084))],false)
	put("room_desk_a",quarter(Vector3(-3.6,FLOOR,BACK-.2),2),[AABB(Vector3(-1.05,.75,.05),Vector3(2.4,.53,.65))],false)
	put("room_desk_b",quarter(Vector3(3.6,FLOOR,BACK-.2),2),[AABB(Vector3(-1.35,.75,.05),Vector3(2.7,.53,.62))],false)
	# The locker stands open on the west wall, its back a mirror.
	var l := LOCKER
	put("room_locker",quarter(Vector3(-wall,FLOOR,l.z),1),[AABB(Vector3(-1.30,0.,0.),Vector3(.08,2.3,.35)),AABB(Vector3(1.22,0.,0.),Vector3(.08,2.3,.35)),
		AABB(Vector3(-1.22,2.2,0.),Vector3(2.44,.18,.35)),AABB(Vector3(-1.22,0.,0.),Vector3(2.44,.14,.35)),AABB(Vector3(-2.01,0.,0.),Vector3(.71,2.3,.36)),AABB(Vector3(1.30,0.,0.),Vector3(.71,2.3,.36)),AABB(Vector3(-1.22,1.1,.08),Vector3(.07,.6,.16))])
	block(Vector2(-wall,-wall+.04),Vector2(FLOOR+.14,FLOOR+2.22),Vector2(l.z-1.22,l.z+1.22),"mirror",false)
	put("room_cabinet",quarter(Vector3(-wall,FLOOR,14.66),1),[AABB(Vector3(-.90,0.,0.),Vector3(1.8,.75,.42)),AABB(Vector3(-.65,.75,0.),Vector3(1.54,.33,.42))],false)
	put("room_chart_stars",quarter(Vector3(-wall,FLOOR+1.62,14.76),1),[AABB(Vector3(-.39,-.39,0.),Vector3(.78,.78,.026))],false)
	put("room_plant",quarter(Vector3(-5.98,FLOOR,8.78),0),[AABB(Vector3(-.20,0.,-.20),Vector3(.42,1.18,.40))],false)
	# A long seat under the east wall, charts over it, and books past its end.
	put("room_seat",quarter(Vector3(wall,FLOOR,11.75),3),[AABB(Vector3(-1.85,0.,0.),Vector3(3.7,.44,.90)),AABB(Vector3(-1.85,.44,0.),Vector3(3.7,.47,.50)),AABB(Vector3(-1.85,.44,.50),Vector3(.04,.12,.40)),AABB(Vector3(1.81,.44,.50),Vector3(.04,.12,.40))],false)
	for row: Array in [["site",11.75,.60],["lander",10.62,.29],["transfer",12.88,.29]]:
		put("room_chart_"+row[0],quarter(Vector3(wall,FLOOR+1.58,row[1]),3),[AABB(Vector3(-row[2],-.42,0.),Vector3(2.*row[2],.84,.026))],false)
	put("room_shelf",quarter(Vector3(wall,FLOOR,14.68),3),[AABB(Vector3(-.90,0.,0.),Vector3(1.8,2.06,.36))],false)
	block(Vector2(3.7,5.44),Vector2(FLOOR,FLOOR+.008),Vector2(9.75,13.75),"room_rug",false,false)
	block(Vector2(-1.15,1.15),Vector2(FLOOR,FLOOR+.005),Vector2(FRONT+.40,FRONT+1.35),"room_mat",false,false)
	block(Vector2(-1.15,1.15),Vector2(FLOOR,FLOOR+.005),Vector2(BACK-1.25,BACK-.45),"room_mat",false,false)
	pair(Vector2(wall-.014,wall),Vector2(FLOOR,FLOOR+.09),Vector2(FRONT+.14,BACK-.2),"room_powder",false,false)
	pair(Vector2(DOOR+.13,wall-.014),Vector2(FLOOR,FLOOR+.09),Vector2(BACK-.214,BACK-.2),"room_powder",false,false)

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

func _green() -> void:
	var g := GREEN
	floors.append(Rect2(g.position.x,BACK-.4,g.size.x,g.size.y+.4))
	# A low wall over the shore, and hedges round the rest.
	pair(Vector2(PORCH,-g.position.x),Vector2(-1.2,FLOOR+.86),Vector2(17.5,18.),"stone")
	block(Vector2(-g.position.x,g.end.x),Vector2(-1.2,FLOOR+.86),Vector2(17.5,18.),"stone")
	for z: Vector2 in [Vector2(17.5,Academy.WEST.x),Vector2(Academy.WEST.y,g.end.y)]: block(Vector2(g.position.x-.9,g.position.x),Vector2(0.,FLOOR+1.2),z,"green_hedge")
	for x: Vector2 in [Vector2(g.position.x,104.),Vector2(110.,g.end.x)]: block(x,Vector2(0.,FLOOR+1.2),Vector2(g.end.y,g.end.y+.9),"green_hedge")
	for z: Vector2 in [Vector2(18.,DOCK_LOW),Vector2(DOCK_HIGH,g.end.y)]: block(Vector2(g.end.x,g.end.x+.9),Vector2(0.,FLOOR+1.2),z,"green_hedge")
	# The armillary sphere on its plinth.
	put("plinth",quarter(SPHERE,0),[AABB(Vector3(-2.2,0.,-2.2),Vector3(4.4,.42,4.4)),AABB(Vector3(-1.2,.42,-1.2),Vector3(2.4,.48,2.4))])
	for side: float in [-1.,1.]:
		for z: float in [50.,82.,104.,140.,172.]:
			put("bench",quarter(Vector3(side*4.1,FLOOR,z),1),Finishes.BENCH)
	_plant()

const DOCK_LOW := 166.
const DOCK_HIGH := 258.

# Two rows of trees by the long walks and loose ones on the grass, off every path.
func _plant() -> void:
	var want: Array[Vector2] = []
	for k in 12:
		for side: float in [-1.,1.]: want.append(Vector2(side*8.5,30.+15.*k))
	for k in 9:
		for side: float in [-1.,1.]: want.append(Vector2(16.+14.*k,212.+side*8.5))
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for k in 70: want.append(Vector2(rng.randf_range(-40.,136.),rng.randf_range(26.,256.)))
	for at in want:
		if WALKS.any(func(w): return Geometry2D.get_closest_point_to_segment(at,w.from,w.to).distance_to(at)<w.half+2.): continue
		if absf(at.x)<14. and absf(at.y-SPHERE.z)<13.: continue
		if at.x>126. and absf(at.y-212.)>12.: continue
		if [Rect2(58.,34.,82.,108.),Rect2(-44.,100.,44.,26.)].any(func(r: Rect2) -> bool: return r.has_point(at)): continue
		if trees.any(func(t: Vector3): return Vector2(t.x,t.z).distance_to(at)<8.5): continue
		trees.append(Vector3(at.x,FLOOR,at.y))
		block(Vector2(at.x-.17,at.x+.17),Vector2(FLOOR,FLOOR+2.2),Vector2(at.y-.17,at.y+.17),"",true,false)
	for k in 7: _post(Vector2(3.7 if k%2 else -3.7,37.+26.*k))
	for k in 5: _post(Vector2(24.+24.*k,208. if k%2 else 216.))
	for k in 5: _post(WALKS[2].from.lerp(WALKS[2].to,.12+.19*k)+Vector2(-1.9,1.9))

func _post(at: Vector2) -> void:
	posts.append(Vector3(at.x,FLOOR,at.y))
	block(Vector2(at.x-.07,at.x+.07),Vector2(FLOOR,FLOOR+3.),Vector2(at.y-.07,at.y+.07),"",true,false)

## The annex's rooms are its own to draw and to light: here they would be drawn with the title. They still keep rain off.
func adjoin(other: Precinct) -> void:
	var mine := rooms.duplicate()
	super(other)
	rooms = mine
	shelters.append_array(other.rooms)
	shelters.append_array(other.shelters)

func limit(p: Vector3, from: Vector3) -> Vector3:
	return roam(super(p,from),from)

func lie(p: Vector2) -> float:
	return Campus.academic(p)

func height(x: float, z: float) -> float:
	if not built(Vector2(x,z)): return land_at(Vector2(x,z))
	if z>=BACK: return FLOOR if annex==null else annex.height(x,z)
	if z<FIRST or absf(x)>PORCH: return 0.
	if z>=LIP: return FLOOR
	return RISE*(1.+floorf((z-FIRST)/DEPTH)) if absf(x)<STAIR else 0.

func support(x: float, z: float) -> float:
	if absf(x)>=STAIR: return height(x,z)
	return clampf((z-FIRST)/DEPTH+.5,0.,STEPS)*RISE

func steep(p: Vector3) -> bool:
	return absf(p.x)<STAIR+.2 and p.z>FIRST-1.1 and p.z<LIP+1.

func plant(at: Vector3, yaw: float) -> Transform3D:
	if not built(Vector2(at.x,at.z)): return lay(at,yaw)
	if absf(at.x)<STAIR+.2: return super(at,yaw)
	at.y = height(at.x,at.z)
	return Transform3D(Basis(Vector3.UP,yaw),at)

## The planning room's lamps reach past its door.
func indoors(p: Vector3) -> float:
	var room_ := smoothstep(FRONT-.6,FRONT+1.2,p.z)*(1.-smoothstep(BACK-1.2,BACK+.6,p.z)) if absf(p.x)<PORCH else 0.
	return maxf(room_,maxf(super(p),0. if annex==null else annex.indoors(p)))

## The two panels of the planning room's front door where they stand now.
func doors() -> Array[AABB]:
	return gates[0].leaves()
