class_name LaunchPark
extends Precinct

# The Launch area, in the metres its station shares with Academic's (Crescent.DOCK). The
# pads are out toward -x, and Pad A round to +z. The forecourt is the way between the
# train, the suit-up building, launch control and the crew van.

const Plot := preload("res://sim/expedition/plot.gd")
## Its own finishes (Finishes): the suit-up building's, launch control's, the forecourt's with the
## halls', the van's and the pads'.
const FINISHES := {
	"suit_shell": {"map": "paint", "tint": "c9c6bf", "gloss": .34, "coat": .5, "coat_rough": .10},
	"suit_cloth": {"map": "cloth", "tile": .13, "tint": "b9b5ab", "gloss": .92, "spec": .25},
	"suit_dark": {"map": "vinyl", "tile": .30, "tint": "31373e", "gloss": .60},
	"suit_ring": {"map": "brushed", "tint": "557d86", "gloss": .32, "metal": 1., "bare": ["a9b4b6",.4], "rubbed": .2},
	"suit_visor": {"map": "paint", "tint": "262a30", "gloss": .06, "swing": .15, "relief": 0., "coat": 1., "spec": .8},
	"suit_vinyl": {"map": "vinyl", "tile": .42, "tint": "3b4c54", "gloss": .50},
	"suit_case": {"map": "paint", "tint": "b7b4ac", "gloss": .50, "bare": ["8b8c8a",.35]},
	"suit_hose": {"map": "paint", "tint": "5d6b71", "gloss": .62},
	"suit_panel": {"map": "paint", "tint": "b4b1a9", "gloss": .46, "slab": Vector2(1.2,2.796), "bond": 0., "joint": .003, "lip": .003, "heave": .004, "vary": .02, "fill": "4a4844"},
	"suit_ceiling": {"map": "acoustic", "tint": "d9d6cf", "gloss": .88, "slab": Vector2(1.2,.6), "bond": 0., "joint": .007, "lip": 0., "heave": .002, "vary": .02, "fill": "e6e3dc"},
	"suit_border": {"map": "terrazzo", "tile": .8, "depth": 1.2, "tint": "5b5e5c", "gloss": .58, "slab": Vector2(1.8,1.8), "joint": .0015, "vary": .02, "lip": 0., "heave": .001, "fill": "8a7347"},
	"suit_zone": {"map": "vinyl", "tile": 1.1, "depth": .5, "relief": .25, "tint": "78847f", "gloss": .44, "slab": Vector2(1.9,30.), "joint": .002, "vary": .01, "lip": 0., "heave": 0., "fill": "5c6662"},
	"ctrl_case": {"map": "paint", "tint": "5a6065", "gloss": .52, "bare": ["8f9497",.4]},
	"ctrl_top": {"map": "vinyl", "tile": .24, "relief": .6, "tint": "2f3438", "gloss": .62},
	"ctrl_black": {"map": "paint", "tint": "26292d", "gloss": .56, "relief": 2.5},
	"ctrl_key": {"map": "paint", "tint": "3a3f44", "gloss": .60},
	"ctrl_lit": {"light": Color(.10,.30,.34)},
	"ctrl_warn": {"light": Color(.62,.27,.05)},
	"ctrl_mesh": {"map": "cloth", "tint": "2b3036", "gloss": .95, "spec": .25},
	"ctrl_seat": {"map": "cloth", "tint": "3d4d59", "gloss": .95, "spec": .25},
	"ctrl_blue": {"map": "vinyl", "tint": "34505f", "gloss": .55},
	"ctrl_tea": {"map": "paint", "tint": "3a2112", "gloss": .08, "relief": 0.},
	"ctrl_carpet": {"map": "carpet", "tint": "4a545d", "gloss": .98, "spec": .15, "slab": Vector2(.5,.5), "bond": 0., "joint": .0008, "lip": .001, "heave": 0., "vary": .07, "fill": "363d44"},
	"ctrl_fabric": {"map": "cloth", "tile": .34, "tint": "65727a", "gloss": .96, "spec": .2, "slab": Vector2(1.2,1.398), "bond": 0., "joint": .006, "lip": .010, "heave": .006, "vary": .05, "fill": "23272b"},
	"suit_glass": {"map": "paint", "tint": "7d8487", "gloss": .05, "metal": 1., "swing": .15, "relief": 0., "depth": 0.},
	"court_pave": {"map": "stone", "tint": "979590", "gloss": .66, "slab": Vector2(1.2,.8), "joint": .0045, "vary": .11, "grime": .12, "drift": .07, "fill": "4b4946"},
	"court_oak": {"map": "wood", "tint": "6a5541", "gloss": .54, "vary": .09, "bare": ["8b765a",.2], "rubbed": .44},
	"court_steel": {"map": "brushed", "tint": "8f9497", "gloss": .38, "metal": 1., "spec": .5},
	"court_frame": {"map": "paint", "tint": "2f3438", "gloss": .44, "spec": .3, "bare": ["6d7276",.35]},
	"court_gasket": {"map": "rubber", "tint": "26282b", "gloss": .82, "relief": .2, "depth": .4},
	"court_rubber": {"map": "rubber", "tile": .2, "tint": "2a2b2d", "gloss": .86, "relief": .5, "depth": .8},
	"court_flash": {"map": "paint", "tint": "7b8083", "gloss": .44, "vary": .03, "bare": ["9a9fa2",.4]},
	"court_soffit": {"map": "wood", "tint": "7d5b40", "gloss": .56, "slab": Vector2(.14,2.4), "joint": .0035, "vary": .12, "lip": .003, "heave": .006, "fill": "17120e"},
	"court_base": {"map": "concrete", "tint": "6f6c68", "gloss": .80, "grime": .2, "drift": .08},
	"court_mat": {"map": "carpet", "tint": "34383c", "gloss": .97, "spec": .15, "slab": Vector2(.036,40.), "bond": 0., "joint": .0035, "lip": 0., "heave": 0., "vary": .03, "fill": "8b8f91"},
	"court_dim": {"map": "paint", "tint": "262b31", "gloss": .06, "swing": .15, "relief": 0., "coat": 1.},
	"court_red": {"map": "paint", "tint": "8e2a22", "gloss": .36, "coat": .4},
	"court_go": {"light": Color(.05,.36,.18)},
	"court_letterlit": {"light": Color(1.1,1.2,1.1)},
	"court_letter": {"map": "paint", "tint": "2b3034", "gloss": .40},
	"court_paint": {"map": "paint", "tint": "3b4741", "gloss": .46, "bare": ["7b7f7c",.5]},
	"court_cast": {"map": "concrete", "tile": .5, "tint": "3f4042", "gloss": .58, "grime": .15, "bare": ["6b6d6f",.5]},
	"court_grating": {"map": "court_grating", "tile": .3, "tint": "5b5e60", "gloss": .52, "drift": .10},
	"court_blister": {"map": "court_blister", "tile": .4, "tint": "9a8f7c", "gloss": .76, "drift": .10, "grime": .12},
	"court_sett": {"map": "stone", "tint": "706e6a", "gloss": .72, "slab": Vector2(.2,.1), "joint": .005, "vary": .20, "lip": .006, "heave": .03, "grime": .10, "fill": "2e2b27"},
	"court_walk": {"map": "stone", "tint": "a9a59d", "gloss": .66, "slab": Vector2(1.2,.6), "joint": .003, "vary": .07, "grime": .10, "fill": "4b4946"},
	"court_kerb": {"map": "stone", "tint": "8d8b87", "gloss": .70, "slab": Vector2(1.2,1.2), "bond": 0., "joint": .004, "vary": .12, "lip": .006, "grime": .12, "fill": "3a3835"},
	"court_wall": {"map": "concrete", "tint": "8e877e", "gloss": .82, "drift": .08, "grime": .22, "bare": ["a8a196",.3]},
	"court_mulch": {"map": "asphalt", "tile": .55, "relief": 1.9, "tint": "35271c", "gloss": .97, "drift": .14},
	"court_blade": {"shader": "clump", "low": "1d2a12", "high": "7d8648", "tall": .6, "sway": .030},
	"court_straw": {"shader": "clump", "low": "7a6640", "high": "b89f70", "tall": .9, "sway": .045},
	"court_leaf": {"shader": "clump", "low": "17230f", "high": "50682f", "tall": .55, "sway": .008},
	"court_line": {"shader": "marking", "tint": "b9b6ad", "wear": .30},
	"van_body": {"map": "paint", "tint": "cbc8c1", "gloss": .32, "relief": .5, "coat": 1., "coat_rough": .05},
	"van_lower": {"map": "paint", "tint": "2f404a", "gloss": .34, "relief": .5, "grime": .12, "coat": 1., "coat_rough": .06},
	"van_line": {"map": "paint", "tint": "b8521f", "gloss": .36, "coat": 1., "coat_rough": .05},
	"van_word": {"map": "paint", "tint": "2f404a", "gloss": .40},
	"van_glass": {"map": "paint", "tint": "1d2125", "gloss": .05, "swing": .15, "relief": 0., "depth": .3, "spec": .7},
	"van_trim": {"map": "paint", "tint": "26292d", "gloss": .66, "relief": 2., "spec": .2},
	"van_tyre": {"map": "rubber", "tile": .9, "relief": .4, "depth": .6, "tint": "24272c", "gloss": .90, "spec": .15, "grime": .08},
	"van_rim": {"map": "paint", "tint": "8f9396", "gloss": .40, "grime": .10},
	"van_lamp": {"map": "paint", "tint": "d6d6d1", "gloss": .06, "relief": 0., "coat": 1.},
	"van_tail": {"map": "paint", "tint": "80201a", "gloss": .10, "relief": 0., "coat": 1.},
	"van_amber": {"map": "paint", "tint": "b86f20", "gloss": .12, "relief": 0., "coat": 1.},
	"pad_deck": {"map": "concrete", "tint": "85837e", "gloss": .84, "slab": Vector2(6.,6.), "bond": 0., "joint": .014, "lip": .008, "heave": .003, "vary": .08, "drift": .16, "grime": .34, "fill": "26272a"},
	"pad_yellow": {"map": "paint", "tint": "b98d22", "gloss": .50, "bare": ["6f6a5c",.6], "grime": .12},
	"pad_red": {"map": "paint", "tint": "8a2a21", "gloss": .44, "bare": ["75706a",.4]},
	"pad_hosing": {"map": "cloth", "tint": "8a4430", "gloss": .85},
	"pad_line": {"shader": "marking", "tint": "b98d22", "wear": .46},
	"pad_white": {"shader": "marking", "tint": "b9b6ad", "wear": .44},
	"pad_tyre": {"shader": "marking", "tint": "1c1c1d", "wear": .52, "cover": .5},
}
## Read only when she is on her way here (Finishes.AREAS). The pads' own come first: what the flights' shapes
## are laid in there (LaunchDress.PADWORK).
const OWN := {
	"site_concrete": {"shader": "aged", "map": "concrete", "tint": "8d8a83", "gloss": .86, "relief": 1.5, "slab": Vector2(2.4,3.0), "joint": .018, "vary": .09, "drift": .13, "grime": .22, "fill": "35322e", "runs": Color("4b463f",.75)},
	"site_dark": {"shader": "aged", "map": "concrete", "tint": "67645e", "gloss": .88, "relief": 1.5, "slab": Vector2(3.6,2.4), "joint": .018, "vary": .09, "drift": .13, "grime": .26, "fill": "24221f", "runs": Color("3e3a35",.75)},
	"site_burnt": {"shader": "aged", "map": "concrete", "tint": "332f2b", "gloss": .93, "relief": 1.7, "drift": .2, "runs": Color("5a3b28",.5)},
	"site_plate": {"shader": "aged", "map": "paint", "tint": "767b7f", "gloss": .56, "relief": 1.4, "slab": Vector2(3.0,1.9), "joint": .012, "vary": .07, "drift": .10, "grime": .2, "fill": "33363a", "runs": Color("4a4540",.8), "rust": Color("6a3a20",.34)},
	"site_steel": {"shader": "aged", "map": "paint", "tint": "868c90", "gloss": .50, "relief": 1.2, "drift": .10, "grime": .18, "runs": Color("54504a",.6), "rust": Color("6d3d22",.30)},
	"site_white": {"shader": "aged", "map": "paint", "tint": "c3c1ba", "gloss": .54, "relief": 1.2, "slab": Vector2(6.,2.4), "joint": .010, "vary": .05, "drift": .08, "grime": .16, "fill": "6d6a64", "runs": Color("5d564c",.7), "rust": Color("7a4526",.22)},
	"site_red": {"shader": "aged", "map": "paint", "tint": "9a3524", "gloss": .62, "relief": 1.3, "drift": .16, "grime": .20, "runs": Color("4c3a34",.6), "rust": Color("52301f",.40)},
	"site_grey": {"shader": "aged", "map": "paint", "tint": "8f9497", "gloss": .56, "relief": 1.2, "drift": .11, "grime": .18, "runs": Color("4d4943",.65), "rust": Color("6d3d22",.34)},
	"site_clad": {"shader": "aged", "map": "paint", "tint": "33373b", "gloss": .50, "relief": 1.1, "slab": Vector2(1.2,3.6), "joint": .012, "vary": .10, "drift": .10, "fill": "17191b", "runs": Color("6b665e",.45)},
	"site_bright": {"shader": "aged", "map": "brushed", "tint": "a4a9ac", "gloss": .40, "metal": 1., "drift": .08, "grime": .14, "runs": Color("6d6a65",.55)},
	"site_yellow": {"shader": "aged", "map": "paint", "tint": "b98d22", "gloss": .52, "relief": 1.2, "drift": .12, "grime": .18, "runs": Color("5c4a2c",.6), "rust": Color("6d4a24",.30)},
	"site_pipe": {"shader": "aged", "map": "paint", "tint": "566a66", "gloss": .56, "relief": 1.2, "drift": .14, "grime": .2, "runs": Color("4a5550",.6), "rust": Color("6d3d22",.30)},
	"site_gravel": {"shader": "aged", "map": "asphalt", "tint": "8d8474", "tile": 1.6, "gloss": .95, "relief": 1.8, "drift": .18, "grime": .2, "runs": Color(0.,0.,0.,0.), "lift": 1., "under": -.02},
	"site_worn": {"shader": "worn", "map": "concrete"},
	"suit_silver": {"shader": "mirror"},
	"pad_skin": {"map": "paint", "tint": "aeb2ab", "gloss": .50, "bare": ["7c7f7b",.4], "grime": .22, "drift": .08},
	"pad_jacket": {"map": "cloth", "tile": .5, "tint": "bdbab1", "gloss": .72, "grime": .18, "drift": .08},
	"pad_green": {"map": "paint", "tint": "2d6a4c", "gloss": .42, "bare": ["6e746f",.4]},
	"pad_blue": {"map": "paint", "tint": "33536b", "gloss": .44, "bare": ["747a7e",.4]},
	"pad_ply": {"map": "wood", "tint": "8a7152", "gloss": .78, "vary": .12, "grime": .2},
	"pad_tread": {"map": "court_grating", "tile": .3, "tint": "6a6e70", "gloss": .50, "metal": 1., "drift": .10},
	"yard_white": {"map": "paint", "tint": "d3d2cc", "gloss": .44, "relief": .8, "drift": .06, "grime": .08},
	"yard_black": {"map": "paint", "tint": "1d1f21", "gloss": .46, "relief": .8, "drift": .06},
	"yard_carbon": {"map": "cloth", "tile": .35, "tint": "222427", "gloss": .34, "relief": .5, "drift": .06},
	"yard_nickel": {"map": "brushed", "tint": "8f8778", "gloss": .36, "metal": 1., "drift": .05, "grime": .16},
	"yard_soot": {"map": "concrete", "tint": "2b2724", "gloss": .88, "relief": .8},
	"yard_foil": {"map": "brushed", "tint": "a89a80", "gloss": .30, "metal": 1., "drift": .06, "grime": .12},
	"yard_char": {"map": "concrete", "tint": "5e4634", "gloss": .86, "relief": 1.2, "vary": .1},
	"yard_orange": {"map": "paint", "tint": "b4431c", "gloss": .44},
	"pad_sock": {"shader": "flutter", "map": "cloth", "tint": "c25a1e", "gloss": .9, "spec": .2, "stiff": 1.6},
}
const MODELS: Array[String] = ["pad_cabin","pad_stair","pad_rack","pad_valves","pad_shower","pad_bottles","pad_mast","pad_windsock","pad_anchor","pad_ramp","pad_drum","pad_board","pad_light","pad_steps","pad_cone",
	"yard_redstone","yard_falcon1","yard_electron","yard_goddard","yard_f1","yard_rs25","yard_j2","yard_raptor","yard_merlin","yard_sivb","yard_capsule","yard_plaque","yard_table","yard_fountain","yard_sign","yard_stop"]
## What shows of the area from far off is the island's.
const FAR := []
const PROPS: Array[String] = ["suit_stand","suit_bay_a","suit_bay_b","suit_chair","suit_table","suit_cart","suit_rack","suit_mirror","suit_checklist",
	"ctrl_console","ctrl_monitor","ctrl_desk_a","ctrl_desk_b","ctrl_desk_c","ctrl_chair","ctrl_table","ctrl_rack","ctrl_wall","ctrl_clock","ctrl_rail",
	"court_door","court_ext","court_exit","court_vent","court_head","court_dial","court_bollard","court_bin","court_scope","court_board","court_hoop","court_cover",
	"court_seat","court_boom","court_grass","court_shrub","court_ahu","court_name_suits","court_name_control","van_crew",
	"pad_fence","pad_flood","pad_hose","pad_sign_a","pad_sign_b","pad_post"]
const Hall := preload("res://sim/expedition/hall.gd")
const Station := preload("res://sim/expedition/station.gd")
const LEVEL := Crescent.LEVEL
## The forecourt between the station's front, the overlook, the buildings and the open side.
const COURT := Rect2(60.,168.,82.,94.)
const VAN := Vector3(67.,LEVEL,184.)
## What stops her at the van: its body, and its nose a little narrower.
const BUS := [AABB(Vector3(-1.10,0.,-3.22),Vector3(2.20,2.4,6.45)),AABB(Vector3(-1.21,.28,-.16),Vector3(.2,.06,1.1))]
## Raised beds of grass and trees either side of the way from the station to the overlook.
const BEDS := [Rect2(86.,185.,40.,18.),Rect2(78.,221.,22.,30.),Rect2(105.,221.,22.,30.)]
const ROSE := Vector3(71.,LEVEL,212.)
const HIGH := 3.5
## The middle of each run of consoles, and of each row from the front.
const RUNS := [-8.5,.3]
const ROWS := [6.65,10.25,13.85]
const CONSOLE := [AABB(Vector3(-.875,0.,-.43),Vector3(1.75,1.12,.86))]
const DESK := [AABB(Vector3(-.78,.74,-.14),Vector3(1.6,.36,.57))]
const STAND := [AABB(Vector3(-.45,0.,-.25),Vector3(.83,1.80,.52))]
const DISPLAY := [AABB(Vector3(-2.70,-1.25,-.17),Vector3(5.40,2.50,.18))]
## What the consoles' other screens show, in turn.
const WORK := ["count","wind","vans","trains","planets"]
const NAME := {"court_name_suits": [AABB(Vector3(-2.41,0.,0.),Vector3(4.81,.31,.065))], "court_name_control": [AABB(Vector3(-2.15,0.,0.),Vector3(4.32,.31,.065))]}
const RACK := [AABB(Vector3(-.81,0.,-.26),Vector3(1.62,1.72,.52))]
const PLANT := [AABB(Vector3(-1.23,0.,-.69),Vector3(3.46,1.48,1.38))]
const CHAIR := [AABB(Vector3(-.32,0.,-.30),Vector3(.64,1.10,.62))]

var suits: Plot
var _work := 0
var control: Plot
## The two halls' shells, for LaunchDress.
var shells: Array = []

func _init() -> void:
	title = "Launch"
	bounce = 1.6
	station = Plot.new(self,Crescent.DOCK,1)
	Station.lay(station)
	Carriage.lay(station)
	suits = Plot.new(self,Vector3(120.,LEVEL,168.),2)
	shells.append(Hall.lay(suits,13.,17.,HIGH,-3.,[5.,12.],[],2.6))
	_suits()
	control = Plot.new(self,Vector3(86.,LEVEL,168.),2)
	shells.append(Hall.lay(control,15.,19.,HIGH+.6,8.,[4.6,9.8,15.],["right"],2.8))
	shells[1].field = "ctrl_carpet"
	shells[1].margin = 2.6
	_control()
	for s: Hall.Shell in shells: _fitted(s)
	_court()
	LaunchYard.lay(self)
	settle()

func tell(show: String, campus: Campus) -> Variant:
	return LaunchShows.tell(show,campus)

func paint(show: String, sheet: Sheet, told: Variant) -> void:
	LaunchShows.paint(show,sheet,told)

## Whether somebody at `p` is where the pads' cameras are shown.
func watched(p: Vector3) -> bool:
	return control.aabb(Vector2(-15.,15.),Vector2(-1.,3.),Vector2(-1.,19.)).has_point(p)

## The car park has no wall round it, only roads and rough grass, where she does not go.
func limit(p: Vector3, from: Vector3) -> Vector3:
	var out := super(p,from)
	if _paved(out) or not _paved(from): return out
	for q: Vector3 in [Vector3(out.x,out.y,from.z),Vector3(from.x,out.y,out.z)]:
		if _paved(q): return super(q,from)
	return Vector3(from.x,p.y,from.z)

func _paved(p: Vector3) -> bool:
	for r in floors: if r.has_point(Vector2(p.x,p.z)): return true
	return false

func height(_x: float, _z: float) -> float:
	return LEVEL

func dress(campus: Campus, node: Node3D) -> void:
	LaunchDress.ground(campus,node)
	LaunchDress.dress(campus,self,node)

func plant(at: Vector3, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,yaw),Vector3(at.x,LEVEL,at.z))

func _court() -> void:
	var c := COURT
	var y := LEVEL
	floors.append(c)
	block(Vector2(c.position.x,c.end.x-.0),Vector2(y-.6,y),Vector2(c.position.y,c.end.y),"court_pave",false,false)
	# The overlook: glass where the pads are, but for the van's way out.
	rail(Vector2(c.position.x,c.position.y),Vector2(c.position.x,172.8),y)
	rail(Vector2(c.position.x,176.8),Vector2(c.position.x,VAN.z-3.6),y)
	rail(Vector2(c.position.x,VAN.z+3.6),Vector2(c.position.x,c.end.y),y)
	rail(Vector2(c.position.x,c.end.y),Vector2(c.end.x,c.end.y),y)
	put("court_boom",quarter(Vector3(c.position.x-.2,y,VAN.z+3.5),1),[AABB(Vector3(-.16,0.,-.18),Vector3(.32,1.08,.38)),AABB(Vector3(-.65,.80,.17),Vector3(.65,.22,.09)),AABB(Vector3(0.,.80,.17),Vector3(7.05,.22,.09)),AABB(Vector3(6.93,0.,.165),Vector3(.1,.98,.1))],false)
	# Beside and between the buildings.
	for x: Vector2 in [Vector2(c.position.x,71.),Vector2(133.,c.end.x)]:
		block(x,Vector2(y,y+1.05),Vector2(c.position.y-.9,c.position.y-.1),"hedge",true,false)
	for bed: Rect2 in BEDS: _bed(bed)
	for x: float in [82.,101.,120.]:
		for z: float in [206.,218.]:
			if x==101. and z==218.: continue
			posts.append(Vector3(x,y,z))
			block(Vector2(x-.07,x+.07),Vector2(y,y+3.),Vector2(z-.07,z+.07),"",true,false)
	for z: float in [198.,226.,240.]: put("bench",quarter(Vector3(65.,y,z),1),Finishes.BENCH)
	for at: Vector3 in [Vector3(65.,y,200.2),Vector3(65.,y,228.2),Vector3(102.6,y,222.4),Vector3(127.4,y,203.9)]:
		put("court_bin",quarter(at,0),[AABB(Vector3(-.23,0.,-.23),Vector3(.46,1.05,.46))])
	# What there is to look with, and at, from the rail.
	for z: float in [207.4,217.8]: put("court_scope",quarter(Vector3(60.75,y,z),1),[AABB(Vector3(-.22,0.,-.32),Vector3(.44,1.36,.77)),AABB(Vector3(-.29,1.10,.12),Vector3(.58,.22,.15))],false)
	var board := quarter(Vector3(60.75,y,212.6),1)
	put("court_board",board,[AABB(Vector3(-.76,0.,-.35),Vector3(1.52,1.16,.74))],false)
	# Its face is raked, and is read by daylight as paper is.
	screen("plan",board*Transform3D(Basis(Vector3.RIGHT,deg_to_rad(28.-90.)),Vector3(0.,.955,.02))*Transform3D(Basis.IDENTITY,Vector3(0.,0.,.0146)),Vector2(1.48,.78),1184,.22)
	panels[-1].paper = .8
	for at: Vector3 in [Vector3(98.4,y,206.1),Vector3(123.3,y,217.2),Vector3(80.4,y,176.2),Vector3(109.7,y,179.),Vector3(74.2,y,234.6)]: put("court_cover",quarter(at,0),[],false)
	for i in 5: put("court_hoop",quarter(Vector3(135.+.95*i,y,170.4),1),[AABB(Vector3(-.40,0.,-.03),Vector3(.80,.80,.06))],false)
	# The van, nose to the road, in a bay that posts keep clear.
	put("van_crew",quarter(VAN,1),BUS)
	spots.append({"id": "van", "at": VAN+Vector3(.4,0.,1.95), "yaw": PI, "say": "Ride out"})
	for x: float in [61.6,63.4,71.2]:
		for z: float in [179.2,189.0]: _bollard(Vector3(x,y,z))
	for x: float in [65.2,67.,68.8]: _bollard(Vector3(x,y,179.2))
	for z: float in [180.9,182.6,184.3,186.]: _bollard(Vector3(73.,y,z))

func _bollard(at: Vector3) -> void:
	put("court_bollard",quarter(at,0),[AABB(Vector3(-.06,0.,-.06),Vector3(.12,.95,.12))],false)

# A wall under a coping, and inside it a border for planting round a lawn.
func _bed(bed: Rect2) -> void:
	var y := LEVEL
	block(Vector2(bed.position.x+.03,bed.end.x-.03),Vector2(y,y+.33),Vector2(bed.position.y+.03,bed.end.y-.03),"court_wall",true,false)
	block(Vector2(bed.position.x,bed.end.x),Vector2(y+.33,y+.40),Vector2(bed.position.y,bed.end.y),"",true,false)
	var lawn := bed.grow(-BORDER)
	block(Vector2(lawn.position.x,lawn.end.x),Vector2(y+.36,y+.42),Vector2(lawn.position.y,lawn.end.y),"bed",false,false)
	var n := Vector2i(roundi(bed.size.x/9.5),roundi(bed.size.y/9.5))
	for i in n.x:
		for k in n.y:
			if (i+k)%2==0: trees.append(Vector3(bed.position.x+bed.size.x*(i+.5)/n.x,y+.40,bed.position.y+bed.size.y*(k+.5)/n.y))
	# Seats let down over the coping where people wait, facing the way between the beds.
	var z := bed.end.y-.22 if bed.end.y<ROSE.z else bed.position.y+.22
	for i in floori(bed.size.x/7.): put("court_seat",quarter(Vector3(bed.position.x+3.6+7.2*i,y+.40,z),0),[],false)

## How wide a bed's planting is, from the outside of its coping.
const BORDER := 2.3
const COPING := .42

func _suits() -> void:
	var p := suits
	# Seven open bays along the back, a suit on its stand in each but one, and a mirror among them.
	var n := 0
	for i in 8:
		var u := -9.8+2.8*i
		if absf(u-1.4)<1.5: continue
		var left := n%2==0
		p.put("suit_bay_a" if left else "suit_bay_b",u,0.,16.4,2,[AABB(Vector3(-1.3,0.,-.4),Vector3(2.6,2.3,.8))])
		if n!=4: p.on.put("suit_stand",p.frame()*Transform3D(Basis(Vector3.UP,PI),Vector3(u+(.6375 if left else -.6375),.118,16.36)),STAND,false)
		n += 1
	p.put("suit_mirror",1.4,0.,16.72,2,[AABB(Vector3(-1.4,.02,-.05),Vector3(2.8,2.3,.08))])
	# Built in: the wall comes down to the bays' heads.
	p.block(Vector2(-11.12,11.12),Vector2(2.34,HIGH-Hall.DROP),Vector2(16.02,16.8),"suit_panel",false)
	for u: Vector2 in [Vector2(-12.8,-11.12),Vector2(11.12,12.8)]: p.block(u,Vector2(0.,HIGH-Hall.DROP),Vector2(16.02,16.8),"suit_panel")
	# Benches to change on, then the chairs where a suit is fitted, each with its trolley.
	for u: float in [-9.4,-6.4]:
		for w: float in [8.1,11.6]: p.put("bench",u,0.,w,0,Finishes.BENCH)
	p.put("suit_rack",-12.1,0.,9.85,1,RACK)
	p.put("suit_rack",6.6,0.,3.6,0,RACK)
	for u: float in [4.2,7.2,10.2]:
		p.put("suit_chair",u,0.,7.6,2,[AABB(Vector3(-.36,0.,-.86),Vector3(.72,1.12,1.72)),AABB(Vector3(-.63,0.,-.28),Vector3(.28,.82,.62)),AABB(Vector3(.10,0.,-.57),Vector3(.43,1.62,.62))])
		p.put("suit_cart",u+1.42,0.,8.5,2,[AABB(Vector3(-.40,0.,-.24),Vector3(.80,.93,.48))])
	p.put("suit_table",7.2,0.,12.2,0,[AABB(Vector3(-1.2,0.,-.40),Vector3(2.4,1.26,.80)),AABB(Vector3(.34,.90,-.32),Vector3(.74,.64,.32))])
	p.put("suit_checklist",3.4,1.385,12.0,2,[AABB(Vector3(-.274,-1.385,-.33),Vector3(.548,1.55,.40))])
	screen("dress",p.frame()*quarter(Vector3(3.4,1.385,12.-.0138),2),Vector2(.52,.305),704,1.2)
	# Matt, so that the floor's sun does not lie across it.
	panels[-1].gloss = .5
	# Along the walls: a way on to the pressure test, more cases, and what every room has.
	p.put("court_door",-12.8,0.,4.4,1,[AABB(Vector3(-.54,0.,0.),Vector3(1.08,2.16,.13))])
	p.put("court_door",12.8,0.,12.6,3,[AABB(Vector3(-.54,0.,0.),Vector3(1.08,2.16,.13))])
	p.put("court_ext",-12.78,0.,6.0,1,[AABB(Vector3(-.11,.48,0.),Vector3(.21,1.12,.20))])
	p.put("court_dial",12.78,2.45,8.4,3,[],false)
	p.spot("suit",1.4,14.9,0.,"Put on the pressure suit")

func _control() -> void:
	var p := control
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	# Three rows of consoles facing the wall of displays, two runs of four to a row. A row has a pad to itself.
	for r in ROWS.size():
		for run: float in RUNS:
			for i in 4: _console(p,run+1.75*(i-1.5),ROWS[r],rng,true,["pad-a","pad-b","pad-c"][2-r])
	# A rail between them and the way past, open where the runs part.
	for u: float in [-12.,-10.,-8.,-6.,-2.,0.,2.]: p.put("ctrl_rail",u,0.,4.35,0,[AABB(Vector3(-1.,0.,-.055),Vector3(2.,1.05,.11))],false)
	for i in 3:
		p.put("ctrl_wall",-9.6+5.5*i,2.24,18.61,2,DISPLAY,false)
		# From where they sit the last is on the left.
		screen(["air","camera","wall"][i],p.frame()*quarter(Vector3(-9.6+5.5*i,2.24,18.606),2),Vector2(5.2,2.28),1560,.9)
	p.put("ctrl_clock",-4.1,3.71,18.68,2,[],false)
	screen("zero",p.frame()*quarter(Vector3(-4.1,3.71,18.678),2),Vector2(1.90,.34),1140)
	# The desk that has the pads' cameras.
	for u: float in [8.425,10.175]: _console(p,u,13.85,rng,false,"camera")
	p.on.put("ctrl_chair",p.frame()*Transform3D(Basis(Vector3.UP,-.7),Vector3(11.75,0.,12.95)),CHAIR,false)
	p.spot("cameras",9.3,12.9,0.,"Watch the pads")
	# Where a shift is briefed, by the glass that looks over the forecourt.
	p.put("ctrl_table",12.1,0.,6.7,1,[AABB(Vector3(-1.4,0.,-.61),Vector3(2.8,.86,1.22))])
	for side: float in [-1.,1.]:
		for k in 3: p.on.put("ctrl_chair",p.frame()*Transform3D(Basis(Vector3.UP,-side*PI*.5+rng.randf_range(-.2,.2)),Vector3(12.1+side*.98,0.,6.7+.9*(k-1))),CHAIR,false)
	# Machines along the far wall, and the doors to the rooms behind.
	for i in 5: p.put("ctrl_rack",-14.32,0.,13.2+.62*i,1,[AABB(Vector3(-.30,0.,-.45),Vector3(.60,2.06,.91))])
	p.put("court_door",-14.8,0.,7.4,1,[AABB(Vector3(-.54,0.,0.),Vector3(1.08,2.16,.13))])
	p.put("court_door",7.,0.,18.8,2,[AABB(Vector3(-.54,0.,0.),Vector3(1.08,2.16,.13))])
	p.put("court_ext",-14.78,0.,9.2,1,[AABB(Vector3(-.11,.48,0.),Vector3(.21,1.12,.20))])
	p.put("court_dial",10.4,2.55,18.78,2,[],false)

# One place at the consoles: its screens, what is lying about on it, and a chair pushed back.
func _console(p: Plot, u: float, w: float, rng: RandomNumberGenerator, seat: bool, first: String) -> void:
	p.put("ctrl_console",u,0.,w,2,CONSOLE,false)
	var three := rng.randf()<.62 or not seat
	for k: float in ([-1.,0.,1.] if three else [-.5,.5]):
		var turn := -k*(.20 if three else .12)
		var at := p.frame()*Transform3D(Basis(Vector3.UP,PI+turn),Vector3(u+k*.572,1.27,w+.255-absf(k)*(.045 if three else .01)))
		p.on.put("ctrl_monitor",at,[],false)
		# Each place has its pad on one screen and its own work on the others.
		var show := first
		if k!=0. and k!=-.5:
			show = WORK[_work%WORK.size()]
			_work += 1
		screen(show,at.translated_local(Vector3(0.,0.,.0136)),Vector2(.528,.298),704,1.2)
		panels[-1].gloss = .42
	p.put(["ctrl_desk_a","ctrl_desk_b","ctrl_desk_c"][rng.randi()%3],u,0.,w,2,DESK,false)
	if seat: p.on.put("ctrl_chair",p.frame()*Transform3D(Basis(Vector3.UP,rng.randfn()*.35),Vector3(u+rng.randf_range(-.14,.14),0.,w-.74-.10*rng.randf())),CHAIR,false)

# What is let into either hall's ceiling, and the name over its front.
func _fitted(s: Hall.Shell) -> void:
	var p := s.plot
	var y := s.high-Hall.DROP
	var between: Array[float] = []
	for i in s.rows.size()-1: between.append(.5*(float(s.rows[i])+float(s.rows[i+1])))
	between.append(.5*(float(s.rows[-1])+s.deep))
	for w in between:
		for k in 4:
			p.put("court_vent",s.half*(-.75+.5*k),y,w,0,[],false)
			p.put("court_head",s.half*(-.62+.5*k),y,w+.6,0,[],false)
	p.put("court_exit",s.door,2.96,.34,0,[],false)
	var name_ := "court_name_suits" if s==shells[0] else "court_name_control"
	p.put(name_,s.door,s.high+.065,-Hall.EAVES-.03,2,NAME[name_],false)
	p.put("court_ahu",-s.half*.45,s.high+.34,s.deep*.62,0,PLANT,false)
