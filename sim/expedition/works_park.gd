class_name WorksPark
extends District

# Manufacturing: from the station a garden court, then an avenue between two yards of hardware to the hall
# where a rocket is stacked, as big as Kennedy's. Payload hall and machine shop face each other over the
# court, and the hangar stands behind the north yard. A canteen looks down the avenue. Covered walks join
# the station to every door. What each place looks like beyond its blocks is WorksDress.

const OWN := {
	"works_ground": {"map": "concrete", "tint": "8a8883", "gloss": .84, "slab": Vector2(6.,6.), "bond": 0., "joint": .012, "vary": .07, "drift": .12, "grime": .2, "fill": "34353a"},
	"works_clad": {"map": "works_rib", "tile": 1.6, "tint": "aeb1ad", "gloss": .50, "drift": .07, "grime": .07, "vary": .03},
	"works_slate": {"map": "works_rib", "tile": 1.6, "tint": "4d5a61", "gloss": .48, "drift": .07, "grime": .05, "vary": .03},
	"works_pane": {"shader": "works_pane"},
	"works_lining": {"shader": "works_inside", "map": "works_rib", "tile": 1.6, "tint": "8f938e", "gloss": .62, "slab": Vector2(6.6,7.1), "joint": .02, "vary": .05, "fill": "555a58"},
	"works_steel": {"shader": "works_inside", "map": "paint", "tint": "7b8789", "gloss": .55, "vary": .05, "drift": .08},
	"works_red": {"shader": "works_inside", "map": "paint", "tint": "9a3a26", "gloss": .52, "vary": .05, "drift": .08},
	"works_pale": {"shader": "works_inside", "map": "paint", "tint": "b9bab4", "gloss": .46},
	"works_gold": {"shader": "works_inside", "map": "paint", "tint": "b98d22", "gloss": .48},
	"works_grey": {"shader": "works_inside", "map": "paint", "tint": "6b7175", "gloss": .52, "slab": Vector2(2.05,3.8), "joint": .012, "vary": .06, "drift": .09, "grime": .12, "fill": "3f4447"},
	"works_mesh": {"shader": "works_inside", "map": "court_grating", "tile": .3, "tint": "5d6264", "gloss": .55},
	"works_floor": {"shader": "works_inside", "map": "concrete", "tint": "8c8a84", "gloss": .30, "slab": Vector2(6.6,6.58), "joint": .006, "vary": .04, "drift": .09, "grime": .12, "fill": "4a4846"},
	"works_skin": {"shader": "works_craft"},
	"works_board": {"map": "wood", "tint": "80634a", "gloss": .46, "slab": Vector2(.19,2.4), "joint": .0025, "vary": .12, "lip": .002, "heave": .003, "fill": "1d1611"},
	"works_metal": {"map": "brushed", "tint": "8d9194", "gloss": .36, "metal": 1., "bare": ["b9bcbd",.4]},
	"works_iron": {"map": "concrete", "tile": .7, "tint": "6d6f70", "gloss": .56, "metal": 1., "relief": .5, "bare": ["a5a8a9",.4]},
	"works_nozzle": {"map": "brushed", "tint": "5f554c", "gloss": .46, "metal": 1., "drift": .16, "vary": .06},
	"works_tubes": {"map": "works_rib", "tile": .13, "tint": "7c756c", "gloss": .44, "metal": 1., "drift": .12},
	"works_copper": {"map": "brushed", "tint": "9c6a48", "gloss": .36, "metal": 1.},
	"works_foil": {"map": "works_foil", "tint": "b9812f", "gloss": .24, "metal": 1., "drift": .05},
	"works_blue": {"map": "paint", "tint": "3c5a6b", "gloss": .46, "bare": ["8a9296",.4]},
	"works_pool": {"shader": "works_pool", "map": "green_ripple"},
	"works_canvas": {"map": "cloth", "tint": "c9c0ab", "gloss": .95, "spec": .2},
	"works_flutter": {"shader": "flutter", "map": "cloth", "tint": "c9c0ab", "gloss": .95, "spec": .2, "hang": true},
	"works_flag_sea": {"shader": "flutter", "map": "cloth", "tint": "2f5b70", "gloss": .95, "spec": .2},
	"works_flag_pale": {"shader": "flutter", "map": "cloth", "tint": "cfc9ba", "gloss": .95, "spec": .2},
	"works_flag_ember": {"shader": "flutter", "map": "cloth", "tint": "a8512a", "gloss": .95, "spec": .2},
	"works_canvas_red": {"map": "cloth", "tint": "8e2f22", "gloss": .95, "spec": .2},
	"works_blue_cloth": {"map": "cloth", "tint": "33485e", "gloss": .96, "spec": .2},
	"works_rag": {"map": "cloth", "tint": "7d7466", "gloss": .97, "spec": .15, "drift": .15},
	"works_leather": {"map": "vinyl", "tint": "4a2f1f", "gloss": .52, "drift": .08},
	"works_cane": {"map": "cloth", "tile": .11, "tint": "a5814f", "gloss": .74, "relief": 1.6},
	"works_ember": {"map": "paint", "tint": "a1502a", "gloss": .46},
	"works_white": {"map": "paint", "tint": "d3d4d0", "gloss": .44},
	"works_green": {"map": "paint", "tint": "2f5d45", "gloss": .40},
	"works_slate_flat": {"map": "paint", "tint": "3f4a50", "gloss": .55},
	"works_mach": {"map": "paint", "tint": "6d7f7a", "gloss": .42, "bare": ["8f9595",.5], "rubbed": .3, "drift": .06},
	"works_mach_dark": {"map": "paint", "tint": "364246", "gloss": .45, "bare": ["8f9595",.4]},
	"works_ply": {"map": "wood", "tint": "a58258", "gloss": .72, "vary": .1},
	"works_card": {"map": "concrete", "tile": .8, "tint": "967650", "gloss": .92, "relief": .3},
	"works_cork": {"map": "asphalt", "tile": .5, "tint": "93683f", "gloss": .96, "relief": .5},
	"works_peg": {"map": "acoustic", "tint": "6f7c80", "gloss": .6},
	"works_scope": {"shader": "display", "size": Vector2(.2,.12)},
	"works_granite": {"map": "stone", "tint": "33363a", "gloss": .22, "relief": .15},
	"works_stone": {"map": "terrazzo", "tint": "b3aea4", "gloss": .30},
	"works_hull": {"map": "paint", "tint": "c5c8c8", "gloss": .34, "metal": .55, "drift": .05},
	"works_ablate": {"map": "concrete", "tile": .5, "tint": "5e3f2a", "gloss": .84},
	"works_gloss": {"map": "paint", "tint": "d9d8d2", "gloss": .30, "coat": .6},
	"works_china": {"map": "paint", "tint": "dedad0", "gloss": .22, "relief": 0.},
	"works_glassy": {"shader": "glazing", "tilt": 0.},
	"works_napkin": {"map": "cloth", "tint": "cbbd9c", "gloss": .97},
	"works_tray": {"map": "vinyl", "tint": "574536", "gloss": .5},
	"works_bread": {"map": "concrete", "tile": .4, "tint": "a8713a", "gloss": .86, "drift": .15},
	"works_stew": {"map": "asphalt", "tile": .3, "tint": "7a3a1e", "gloss": .34},
	"works_rice": {"map": "asphalt", "tile": .16, "tint": "ddd2b4", "gloss": .8},
	"works_greens": {"map": "asphalt", "tile": .3, "tint": "4f7a34", "gloss": .55},
	"works_soup": {"map": "paint", "tint": "b5672c", "gloss": .18},
	"works_cake": {"map": "asphalt", "tile": .3, "tint": "b58a4c", "gloss": .9},
	"works_clean": {"map": "vinyl", "tint": "b9c0c2", "gloss": .26, "slab": Vector2(1.2,1.2), "bond": 0., "joint": .003, "lip": 0., "heave": 0., "vary": .02, "fill": "8a9294"},
	"works_line": {"map": "paint", "tint": "b98d22", "gloss": .62, "drift": .12, "grime": .15},
}
const MODELS: Array[String] = [
	"works_bay","works_truss","works_frame","works_lut","works_swing","works_half","works_half_s","works_clamp","works_hook","works_ring","works_f1","works_j2",
	"works_stand","works_cradle","works_cradle_s","works_basin","works_canopy","works_down","works_table","works_parasol","works_valance","works_tap","works_pong",
	"works_lectern","works_totem","works_herbs","works_pole","works_flag_a","works_flag_b","works_flag_c","works_steps","works_ladder","works_bottles","works_crate",
	"works_pallet","works_drums","works_power","works_cabin","works_dome","works_chain","works_lathe","works_mill","works_drill","works_bench_a","works_bench_b",
	"works_stool","works_plate","works_bars","works_shelf","works_sink","works_specs","works_pins","works_coats","works_hats","works_counter","works_drawing","works_probe",
	"works_rover","works_lab","works_gown","works_plane","works_cowl","works_glider","works_capsule","works_diner_a","works_diner_b","works_chair","works_servery",
	"works_brew","works_dresser","works_pendant","works_lift","works_truck","works_crib","works_tier","works_case","works_panel"]
## What it is from far off: boxes in its own metres.
const FAR := [[AABB(Vector3(-300.,0.,103.),Vector3(158.,158.,218.)),"shed_skin"],[AABB(Vector3(30.,0.,292.),Vector3(76.,13.,48.)),"shed_skin"],
	[AABB(Vector3(12.,0.,68.),Vector3(106.,12.,64.)),"shed_skin"],[AABB(Vector3(-167.,0.,34.),Vector3(170.,24.,70.)),"shed_skin"]]
const HALL_HIGH := 158.
const AVENUE := Rect2(-142.,197.,156.,30.)
const YARDS := [Rect2(-130.,104.,134.,93.),Rect2(-130.,227.,124.,77.),Rect2(-6.,227.,20.,21.),Rect2(-6.,276.,20.,28.)]
const COURT := Rect2(14.,140.,104.,150.)

# The assembly hall in its plot's metres. works_hall.gdshaderinc has the same openings.
const HALF := 109.
const DEEP := 158.
const SHELL := .5
## Slots of channel glass: how far each is from the middle of its wall, half its width, and its foot and head.
const STRIPS := [38.,66.,94.]
const ENDS := [34.,54.]
const SLOT := 2.6
const TALL := Vector2(44.,146.)
## The glass the gallery stands behind.
const LOOK := Vector2(62.,9.6)
## The way out for a rocket: half its width and its height below, then above, and how far its leaves are up.
const MOUTH := [23.,36.,11.5,64.,139.]
## The rocket's axis, the height of its foot, and the deck it stands on.
const AXIS := Vector2(0.,79.)
const FOOT := 14.8
const DECK := 12.2

## What stops her at each model, where that is the same wherever it stands.
const BOXES := {
	"works_canopy": [AABB(Vector3(-.01,0.,-1.49),Vector3(.14,3.,.14))],
	"works_down": [AABB(Vector3(-.036,.05,-.146),Vector3(.072,2.4,.072))],
	"works_f1": [AABB(Vector3(-1.8,0.,-1.3),Vector3(3.6,2.4,2.6)),AABB(Vector3(-1.3,0.,-1.8),Vector3(2.6,2.4,3.6))],
	"works_stand": [AABB(Vector3(-2.2,0.,-1.5),Vector3(4.4,.41,3.)),AABB(Vector3(-1.5,0.,-2.2),Vector3(3.,.41,4.4))],
	"works_j2": [AABB(Vector3(-1.2,.02,-1.09),Vector3(2.4,2.9,2.18))],
	"works_cradle": [AABB(Vector3(-4.75,.02,-.82),Vector3(9.5,2.,1.64))],
	"works_cradle_s": [AABB(Vector3(-3.13,.02,-.69),Vector3(6.26,2.,1.38))],
	"works_clamp": [AABB(Vector3(-1.1,0.,-.9),Vector3(2.2,3.5,2.8))],
	"works_bay": [AABB(Vector3(-.5,0.,.2),Vector3(20.34,3.,2.48))],
	"works_frame": [AABB(Vector3(-4.81,-.31,-4.81),Vector3(9.62,3.31,9.62))],
	"works_lut": [AABB(Vector3(-5.66,-.12,-5.66),Vector3(11.32,3.12,11.32))],
	"works_swing": [AABB(Vector3(-.32,-.21,-.95),Vector3(10.37,3.21,1.9))],
	"works_half": [AABB(Vector3(-13.5,-1.7,0.),Vector3(27.,3.3,21.))],
	"works_half_s": [AABB(Vector3(-10.,-1.7,0.),Vector3(20.,3.3,14.))],
	"works_hook": [AABB(Vector3(-3.35,-.21,-3.35),Vector3(6.7,3.21,6.7))],
	"works_table": [AABB(Vector3(-.95,0.,-.87),Vector3(1.9,.76,1.74))],
	"works_parasol": [AABB(Vector3(-.09,0.,-.09),Vector3(.18,2.1,.18))],
	"works_tap": [AABB(Vector3(-.2,0.,-.17),Vector3(.41,1.11,.5))],
	"works_pong": [AABB(Vector3(-1.37,0.,-.87),Vector3(2.74,.92,1.74))],
	"works_lectern": [AABB(Vector3(-.48,0.,-.21),Vector3(.96,1.1,.45))],
	"works_totem": [AABB(Vector3(-.45,0.,-.17),Vector3(.9,2.48,.34))],
	"works_herbs": [AABB(Vector3(-1.2,0.,-.5),Vector3(2.4,.83,1.))],
	"works_pole": [AABB(Vector3(-.17,0.,-.17),Vector3(.34,2.4,.34))],
	"works_steps": [AABB(Vector3(-.46,0.,-1.29),Vector3(.92,3.,2.93))],
	"works_ladder": [AABB(Vector3(-.28,0.,-.54),Vector3(.55,2.02,1.05))],
	"works_bottles": [AABB(Vector3(-.75,0.,-.4),Vector3(1.5,1.61,.8))],
	"works_crate": [AABB(Vector3(-1.,0.,-.65),Vector3(2.,1.25,1.3))],
	"works_pallet": [AABB(Vector3(-.6,0.,-.5),Vector3(1.2,1.,1.))],
	"works_drums": [AABB(Vector3(-.65,0.,-.65),Vector3(1.3,1.57,1.3))],
	"works_power": [AABB(Vector3(-.98,0.,-.52),Vector3(3.05,1.5,1.06))],
	"works_cabin": [AABB(Vector3(-3.06,0.,-1.54),Vector3(6.12,2.76,3.41))],
	"works_dome": [AABB(Vector3(-5.05,0.,-5.05),Vector3(10.1,3.,10.1))],
	"works_chain": [AABB(Vector3(-.17,0.,-.17),Vector3(2.17,1.03,.34))],
	"works_lathe": [AABB(Vector3(-1.3,0.,-.36),Vector3(2.55,1.48,1.02))],
	"works_mill": [AABB(Vector3(-.74,0.,-.65),Vector3(1.47,2.25,1.54))],
	"works_drill": [AABB(Vector3(-.23,0.,-.56),Vector3(.46,1.9,.89))],
	"works_bench_a": [AABB(Vector3(-1.2,0.,-.4),Vector3(2.4,1.76,.96))],
	"works_bench_b": [AABB(Vector3(-1.2,0.,-.4),Vector3(2.4,1.76,.96))],
	"works_stool": [AABB(Vector3(-.2,0.,-.2),Vector3(.39,.64,.39))],
	"works_plate": [AABB(Vector3(-.8,0.,-.5),Vector3(1.6,1.44,1.01))],
	"works_bars": [AABB(Vector3(-1.99,0.,-.42),Vector3(3.98,2.1,1.06))],
	"works_shelf": [AABB(Vector3(-.91,0.,-.23),Vector3(1.82,2.22,.46))],
	"works_sink": [AABB(Vector3(-.75,0.,-.28),Vector3(1.55,2.02,.56))],
	"works_specs": [AABB(Vector3(-.65,1.,0.),Vector3(1.82,.9,.13))],
	"works_pins": [AABB(Vector3(-.78,1.03,0.),Vector3(1.56,1.05,.03))],
	"works_coats": [AABB(Vector3(-1.1,.72,0.),Vector3(2.21,1.31,.34))],
	"works_hats": [AABB(Vector3(-.45,0.,-.2),Vector3(.9,1.59,.42))],
	"works_counter": [AABB(Vector3(-1.6,0.,-.35),Vector3(3.21,1.12,.7))],
	"works_drawing": [AABB(Vector3(-.75,0.,-.51),Vector3(1.5,1.72,.95))],
	"works_probe": [AABB(Vector3(-2.2,0.,-2.),Vector3(4.62,3.,3.71))],
	"works_rover": [AABB(Vector3(-1.68,0.,-1.25),Vector3(2.93,2.45,3.41))],
	"works_lab": [AABB(Vector3(-1.2,0.,-.4),Vector3(2.4,1.75,.81))],
	"works_gown": [AABB(Vector3(-1.8,0.,-.43),Vector3(3.6,2.3,1.17))],
	"works_plane": [AABB(Vector3(-.96,0.,-3.22),Vector3(1.92,2.1,1.32)),AABB(Vector3(-.6,0.,-1.9),Vector3(1.2,2.1,6.43)),AABB(Vector3(-4.89,0.,-.97),Vector3(9.78,1.3,1.72)),AABB(Vector3(-1.6,1.3,3.4),Vector3(3.2,.4,1.1)),AABB(Vector3(.4,.7,.7),Vector3(.6,.7,.65))],
	"works_cowl": [AABB(Vector3(-.65,0.,-.63),Vector3(1.3,1.12,.95))],
	"works_glider": [AABB(Vector3(-.4,0.,-2.55),Vector3(.8,2.1,6.95)),AABB(Vector3(-7.47,.6,-.55),Vector3(14.97,1.4,1.)),AABB(Vector3(-1.4,1.9,3.4),Vector3(2.8,.3,.9)),AABB(Vector3(-1.,1.,-1.9),Vector3(1.3,1.1,1.6))],
	"works_capsule": [AABB(Vector3(-1.95,0.,-1.95),Vector3(3.9,3.,3.9))],
	"works_diner_a": [AABB(Vector3(-.9,0.,-.41),Vector3(1.8,1.08,.82))],
	"works_diner_b": [AABB(Vector3(-.9,0.,-.41),Vector3(1.8,1.08,.82))],
	"works_chair": [AABB(Vector3(-.21,0.,-.31),Vector3(.42,.83,.52))],
	"works_servery": [AABB(Vector3(-2.8,0.,-.33),Vector3(5.6,1.42,.86))],
	"works_brew": [AABB(Vector3(-1.8,0.,-.3),Vector3(3.6,1.43,.68))],
	"works_dresser": [AABB(Vector3(-1.5,1.4,-.14),Vector3(3.,.94,.52))],
	"works_lift": [AABB(Vector3(-1.17,0.,-.62),Vector3(2.34,2.5,1.24))],
	"works_truck": [AABB(Vector3(-.98,0.,-.57),Vector3(3.03,2.23,1.15))],
	"works_crib": [AABB(Vector3(-2.03,0.,-1.23),Vector3(4.06,2.4,2.53))],
	"works_tier": [AABB(Vector3(-3.,0.,-1.02),Vector3(6.01,1.26,1.87))],
	"works_case": [AABB(Vector3(-1.3,-1.65,-.45),Vector3(2.6,2.42,.8))],
	"works_panel": [AABB(Vector3(-.82,-.48,-.09),Vector3(1.64,.97,.09))],
	"ctrl_chair": LaunchPark.CHAIR,
	"bench": Finishes.BENCH,
	"room_plant": [AABB(Vector3(-.20,0.,-.20),Vector3(.42,1.18,.40))],
	"hall_planter": [AABB(Vector3(-2.3,0.,-.475),Vector3(4.6,.52,.95))],
	"hall_sedge": [AABB(Vector3(-2.2,.46,-.41),Vector3(4.4,.44,.82))],
	"hall_bins": [AABB(Vector3(-.5,0.,-.21),Vector3(1.,1.,.42))],
	"court_bin": [AABB(Vector3(-.23,0.,-.23),Vector3(.46,1.05,.46))],
	"court_hoop": [AABB(Vector3(-.40,0.,-.03),Vector3(.80,.80,.06))],
	"court_ext": [AABB(Vector3(-.11,.48,0.),Vector3(.21,1.12,.20))],
	"court_door": [AABB(Vector3(-.54,0.,0.),Vector3(1.08,2.16,.13))],
	"works_ring": [AABB(Vector3(-4.25,0.,-1.14),Vector3(8.5,2.6,2.28)),AABB(Vector3(-3.11,0.,-3.11),Vector3(6.22,2.6,6.22)),AABB(Vector3(-1.14,0.,-4.25),Vector3(2.28,2.6,8.5))],
	"suit_cart": [AABB(Vector3(-.40,0.,-.24),Vector3(.80,.93,.48))],
	"pad_flood": [AABB(Vector3(-.60,0.,-.43),Vector3(1.20,.74,.86)),AABB(Vector3(.33,0.,-.07),Vector3(.14,3.9,.14))],
}
const RAIL := [AABB(Vector3(-1.,0.,-.055),Vector3(2.,1.05,.11))]

var assembly: Shed.Frame
var payload: Shed.Frame
var shop: Shed.Frame
var hangar: Shed.Frame
var canteen: Plot
## Raised beds, planted round their edges, and lawns level with the paving.
var beds: Array[Rect2] = []
var lawns: Array[Rect2] = []
## What moves in the hall as a rocket goes together: its stages by key, the crane and its hook (WorksDress.hoist).
var moving := {}
## Lettering on signs and lecterns: {at, text, size of a capital in m, how wide it may run in m}.
var words: Array[Dictionary] = []
## The hall's skin: {box, mat} outside, which are solid too, and its inner face as {box, way}.
var skins: Array[Dictionary] = []

func _init() -> void:
	super("make")

func _lay() -> void:
	pave(COURT)
	pave(AVENUE)
	for yard: Rect2 in YARDS: pave(yard,"works_ground")
	_assembly()
	_payload()
	_shop()
	_hangar()
	_canteen()
	_walks()
	_court()
	_avenue()
	_yards()
	car_park(Vector2(92.,118.),Vector2(352.,412.))
	pave(Rect2(108.,290.,10.,62.),"court_walk")

func set_(id: String, at: Vector3, quarters := 0, sight := false) -> void:
	put(id,quarter(at,quarters),BOXES.get(id,[]),sight)

func turned(id: String, at: Vector3, degrees: float, sight := false) -> void:
	put(id,Transform3D(Basis(Vector3.UP,deg_to_rad(degrees)),at),BOXES.get(id,[]),sight)

## Models by [id, u, w, quarters, height] in a building's axes.
func furnish(p: Plot, rows: Array) -> void:
	for r: Array in rows: p.put(r[0],r[1],r[4] if r.size()>4 else 0.,r[2],r[3],BOXES.get(r[0],[]),false)

## `n` of a model in a line, `step` apart.
func line(p: Plot, ids: Array, from: Vector2, step: Vector2, n: int, quarters: int) -> void:
	for k in n: furnish(p,[[ids[k%ids.size()],from.x+step.x*k,from.y+step.y*k,quarters]])

## A screen in a case on a wall whose face is at `at`, facing `quarters`.
func hang(show: String, p: Plot, at: Vector3, quarters: int, glow := 1.) -> void:
	var to := p.frame()*quarter(at,quarters)*Transform3D(Basis.IDENTITY,Vector3(0.,0.,.09))
	put("works_panel",to,BOXES.works_panel,false)
	screen(show,to,Vector2(1.6,.95),960,glow)

## A screen on its own feet, to read standing.
func case_(show: String, p: Plot, u: float, w: float, quarters: int) -> void:
	var to := p.frame()*quarter(Vector3(u,1.65,w),quarters)
	put("works_case",to,BOXES.works_case,false)
	screen(show,to*Transform3D(Basis.IDENTITY,Vector3(0.,0.,.012)),Vector2(2.5,1.5),1000)

## A name hung over the floor, to be read from the front.
func over(p: Plot, text: String, u: float, w: float, y: float) -> void:
	var half := .15*text.length()+.35
	p.block(Vector2(u-half,u+half),Vector2(y,y+.62),Vector2(w,w+.05),"works_dark",false,false)
	for s: float in [-1.,1.]: p.block(Vector2(u+s*(half-.2)-.012,u+s*(half-.2)+.012),Vector2(y+.62,9.2),Vector2(w+.013,w+.037),"works_metal",false,false)
	words.append({"at": p.frame()*quarter(Vector3(u,y+.31,w-.006),2), "text": text, "size": .26, "wide": 0.})

## A sloping sign one leans over: a title and a few lines.
func lectern(to: Transform3D, title_: String, text: String) -> void:
	put("works_lectern",to,BOXES.works_lectern,false)
	var face := to*Transform3D(Basis(Vector3.RIGHT,deg_to_rad(-52.)),Vector3(0.,.93,.02))
	words.append({"at": face*Transform3D(Basis.IDENTITY,Vector3(-.40,.21,.026)), "text": title_, "size": .044, "wide": .8})
	words.append({"at": face*Transform3D(Basis.IDENTITY,Vector3(-.40,.115,.026)), "text": text, "size": .027, "wide": .8})

## A sign as tall as a door, for finding the way.
func totem(at: Vector3, quarters: int, title_: String, lines: String) -> void:
	set_("works_totem",at,quarters)
	var to := quarter(at,quarters)
	words.append({"at": to*Transform3D(Basis.IDENTITY,Vector3(-.36,2.30,.056)), "text": title_, "size": .075, "wide": .74})
	words.append({"at": to*Transform3D(Basis.IDENTITY,Vector3(-.36,1.98,.056)), "text": lines, "size": .044, "wide": .74})

func hoops(at: Vector3, along: Vector3, n: int, quarters: int) -> void:
	for k in n: set_("court_hoop",at+along*.95*k,quarters)

func bin_(x: float, z: float) -> void:
	set_("court_bin",Vector3(x,LEVEL,z))

## Boxes that together fill a drum of radius `r` about the origin.
static func drum(r: float, y: Vector2, n := 5) -> Array[AABB]:
	var out: Array[AABB] = []
	for k in n:
		var a := PI*.5*(k+.5)/n
		var h := Vector2(cos(a),sin(a))*r*1.019
		out.append(AABB(Vector3(-h.x,y.x,-h.y),Vector3(2.*h.x,y.y-y.x,2.*h.y)))
	return out

# WHAT JOINS IT

## Covered walks: from, to, along x or z, and the side their posts are on.
const WALKS := [[Vector2(116.,220.3),Vector2(16.,220.3)],[Vector2(12.,220.3),Vector2(-132.,220.3)],[Vector2(66.5,138.),Vector2(66.5,290.)],[Vector2(16.,222.),Vector2(16.,250.)]]

func _walks() -> void:
	for row: Array in WALKS:
		var a: Vector2 = row[0]
		var b: Vector2 = row[1]
		var along := absf(b.x-a.x)>absf(b.y-a.y)
		var n := roundi(a.distance_to(b)/4.)
		for k in n:
			var c := a.lerp(b,float(k)/n)
			# The two that meet leave the crossing to the one that goes across.
			if along and absf(c.x-2.-66.5)<3.: continue
			set_("works_canopy",Vector3(c.x,LEVEL,c.y),2 if along else 3)
			if k%3==1: set_("works_down",Vector3(c.x-.06,LEVEL,c.y+1.42) if along else Vector3(c.x+1.42,LEVEL,c.y+.06),2 if along else 3)
		var r := Rect2(a,Vector2.ZERO).expand(b).grow_individual(0. if along else 1.7,1.7 if along else 0.,0. if along else 1.7,1.7 if along else 0.)
		shelters.append(AABB(Vector3(r.position.x,LEVEL,r.position.y),Vector3(r.size.x,3.,r.size.y)))

# THE COURT

const POOL := Vector3(92.,LEVEL,190.)

func _bed(r: Rect2, feet: Array = []) -> void:
	block(Vector2(r.position.x+.03,r.end.x-.03),Vector2(LEVEL,LEVEL+.33),Vector2(r.position.y+.03,r.end.y-.03),"court_wall",true,false)
	block(Vector2(r.position.x,r.end.x),Vector2(LEVEL+.33,LEVEL+.40),Vector2(r.position.y,r.end.y),"",true,false)
	beds.append(r)
	for f: Vector2 in feet: trees.append(Vector3(f.x,LEVEL+.40,f.y))

func _lawn(r: Rect2) -> void:
	block(Vector2(r.position.x,r.end.x),Vector2(LEVEL-.02,LEVEL+.03),Vector2(r.position.y,r.end.y),"bed",false,false)
	lawns.append(r)

func _court() -> void:
	# The first thing out of the station: an engine that has flown, in a round pool with seats about it.
	var solid := drum(6.24,Vector2(0.,.54),25)
	put("works_basin",quarter(POOL,0),solid,false)
	turned("works_f1",POOL+Vector3.UP*.54,200.,true)
	for k in 8:
		var a := TAU*(k+.5)/8.
		put("bench",Transform3D(Basis(Vector3.UP,-a+PI*.5),POOL+Vector3(cos(a),0.,sin(a))*9.4),Finishes.BENCH)
	for k in 6: tree(POOL.x+14.6*cos(TAU*(k+.25)/6.),POOL.z+14.6*sin(TAU*(k+.25)/6.))
	_bed(Rect2(73.,145.,17.,20.),[Vector2(78.,150.),Vector2(85.,160.)])
	_bed(Rect2(95.,145.,17.,20.),[Vector2(100.,160.),Vector2(107.,150.)])
	# A grove over gravel, where people bring their lunch.
	block(Vector2(20.,60.),Vector2(LEVEL-.02,LEVEL+.012),Vector2(148.,200.),"gravel",false,false)
	for i in 4:
		for k in 4: tree(25.+10.*i,154.+13.*k)
	# A lawn to lie on, and beds that keep the street off it.
	_lawn(Rect2(74.,230.,32.,36.))
	for at: Vector2 in [Vector2(78.,236.),Vector2(102.,260.),Vector2(79.,258.)]: tree(at.x,at.y)
	_bed(Rect2(110.,226.,6.,52.),[Vector2(113.,232.),Vector2(113.,245.),Vector2(113.,258.),Vector2(113.,271.)])
	_bed(Rect2(74.,272.,32.,10.),[Vector2(82.,277.),Vector2(97.,277.)])
	# The canteen's own garden.
	_bed(Rect2(36.,228.,22.,8.),[Vector2(42.,232.),Vector2(52.,232.)])
	_bed(Rect2(36.,268.,22.,14.),[Vector2(41.,272.),Vector2(53.,278.)])
	for x: float in [22.,46.,74.,112.]: lamp_post(x,205.4)
	for z: float in [152.,176.,240.,266.]: lamp_post(70.2,z)
	for at: Vector2 in [Vector2(62.,156.),Vector2(62.,182.),Vector2(108.,284.),Vector2(32.,252.)]: lamp_post(at.x,at.y)
	_bed(Rect2(49.,192.6,10.,6.),[Vector2(53.,195.6)])
	_bed(Rect2(21.,149.,10.,5.),[])
	_bed(Rect2(49.,149.,10.,5.),[])
	# Tables between the trees, a game, and herbs for the kitchen.
	for at: Vector2 in [Vector2(30.,160.5),Vector2(50.,160.5),Vector2(30.,186.5),Vector2(40.,186.5),Vector2(50.,173.5),Vector2(40.,160.5)]: set_("works_table",Vector3(at.x,LEVEL,at.y),int(at.x+at.y)%2)
	set_("works_pong",Vector3(40.,LEVEL,173.5))
	for x: float in [31.,34.,37.]: set_("works_herbs",Vector3(x,LEVEL,239.4))
	for at: Array in [[57.6,170.,3],[57.6,190.,3],[26.,194.,2],[40.,194.,2],[70.6,246.,1],[70.6,256.,1],[108.6,238.,3],[108.6,252.,3],[47.,239.,0],[41.,266.4,2],[53.,266.4,2],[80.,284.2,0],[94.,284.2,0]]:
		put("bench",quarter(Vector3(at[0],LEVEL,at[1]),at[2]),Finishes.BENCH)
	for at: Vector2 in [Vector2(61.,199.),Vector2(61.6,164.),Vector2(104.6,201.6),Vector2(72.,226.4),Vector2(20.,233.),Vector2(108.8,262.)]: bin_(at.x,at.y)
	set_("works_tap",Vector3(71.6,LEVEL,201.4),0)
	set_("works_tap",Vector3(107.6,LEVEL,224.4),2)
	# By the station, somewhere to wait for somebody out of the wind of the trains.
	for z: float in [194.,222.,234.]:
		_bed(Rect2(128.,z,5.,8.),[Vector2(130.5,z+4.)])
		put("bench",quarter(Vector3(134.2,LEVEL,z+4.),1),Finishes.BENCH)
	bin_(130.5,204.)
	hoops(Vector3(129.,LEVEL,170.),Vector3.BACK,8,1)
	# Bicycles by every door, and flags where the way in begins.
	hoops(Vector3(71.,LEVEL,135.4),Vector3.RIGHT,8,0)
	hoops(Vector3(74.4,LEVEL,288.6),Vector3.RIGHT,8,0)
	hoops(Vector3(19.4,LEVEL,254.),Vector3.BACK,7,1)
	for k in 5: set_("works_pole",Vector3(109.6,LEVEL,196.-7.4*k))
	totem(Vector3(112.6,LEVEL,204.6),1,"Manufacturing","Assembly hall\nand gallery  \u2191\n\nPayload hall  \u2190\n\nMachine shop  \u2192\n\nCanteen  \u2191\n\nHangar  \u2191")
	totem(Vector3(69.8,LEVEL,205.2),1,"The court","Assembly hall\n250 m  \u2191\n\nPayload hall  \u2190\n\nMachine shop  \u2192\n\nGrove, tables,\nwater  \u2192")
	totem(Vector3(20.,LEVEL,226.),1,"The avenue","Assembly hall\n160 m  \u2191\n\nEngines, tanks,\nhangar  \u2192\n\nCanteen  \u2190")
	lectern(quarter(POOL+Vector3(7.6,0.,3.4),1),"Walk round it","F-1, first stage of a Saturn V. Five of\nthem burned for two and a half minutes,\n7770 kN each in vacuum. The nozzle is\n%.2f m across at its lip." % Vehicles.ENGINES.F1.exitD)

# THE AVENUE

func _avenue() -> void:
	for k in 5: _bed(Rect2(-126.+26.*k,199.,15.,4.6),[Vector2(-122.5+26.*k,201.3),Vector2(-114.5+26.*k,201.3)])
	for k in 5:
		lamp_post(-105.5+26.*k,204.6)
		put("bench",quarter(Vector3(-103.5+26.*k,LEVEL,201.4),0),Finishes.BENCH)
	for k in 8: tree(-124.+17.*k,224.8)
	for k in 4: put("bench",quarter(Vector3(-116.+34.*k,LEVEL,223.6),2),Finishes.BENCH)
	for k in 3: bin_(-99.6+52.*k,204.4)
	for at: Array in [[-131.6,199.,1],[-131.6,225.,1]]: totem(Vector3(at[0],LEVEL,at[1]),at[2],"Assembly hall","Gallery\nOpen day and night\n\nHard hats past\nthe rail\n\nLifts under way:\nkeep to the marked\nfloor")
	hoops(Vector3(-128.,LEVEL,228.6),Vector3.RIGHT,10,0)

# THE YARDS

## Stages that lie in the yards: whose, which, where the middle of its foot is, its turn, and the cradle under it.
const LYING := [["saturnv","sic",Vector3(-100.,5.75,234.6),0.,"works_cradle"],["saturnv","sii",Vector3(-100.,5.75,191.),PI,"works_cradle"],["saturnv","sivb",Vector3(-66.,4.05,189.),PI,"works_cradle_s"]]

func _yards() -> void:
	for row: Array in LYING:
		var spec := _stage(row[0],row[1])
		var way := 1. if row[3]==0. else -1.
		var r: float = .5*spec.D
		var at: Vector3 = row[2]+Vector3.UP*LEVEL
		for f: float in [.22,.80]: set_(row[4],Vector3(at.x,LEVEL,at.z+way*spec.L*f),0,true)
		for k in 3:
			var y: float = [.35,.72,.93][k]*r
			var w := sqrt(r*r-y*y)
			var z := Vector2(at.z,at.z+way*spec.L)
			block(Vector2(at.x-w,at.x+w),Vector2(at.y-y,at.y+y),Vector2(minf(z.x,z.y),maxf(z.x,z.y)),"",true)
	for k in 3:
		var at := Vector3(-40.,LEVEL,150.+14.*k)
		set_("works_stand",at)
		turned("works_f1",at+Vector3.UP*.41,70.+100.*k,true)
	for k in 3: turned("works_j2",Vector3(-20.,LEVEL,148.+9.*k),20.*k-20.,true)
	lectern(quarter(Vector3(-35.4,LEVEL,164.),1),"F-1","Burns %s. One gives 7770 kN in vacuum,\nand a first stage has five. The tubes\nthat make its wall carry the fuel, which\nkeeps them from melting." % Vehicles.ENGINES.F1.prop)
	lectern(quarter(Vector3(-17.,LEVEL,157.),1),"J-2","Burns %s: 1033 kN, and lighter work\nfor its fuel, whose exhaust leaves at\n%.1f km/s. Five on the second stage,\none on the third, which lights twice." % [Vehicles.ENGINES.J2.prop,Vehicles.ENGINES.J2.ispVac*.00980665])
	lectern(quarter(Vector3(-93.4,LEVEL,231.),0),"S-IC, the first stage","42.0 m long and 10.1 m across. Empty it is\n%d t; full, %d t, nearly all of it oxygen\nand kerosene. It is spent in under three\nminutes." % [roundi(_stage("saturnv","sic").dry/1000.),roundi((_stage("saturnv","sic").dry+_stage("saturnv","sic").prop)/1000.)])
	lectern(quarter(Vector3(-93.4,LEVEL,194.),2),"S-II, the second stage","24.9 m of tank for liquid hydrogen and\noxygen with one wall between them.\n%.1f t empty, %d t full." % [_stage("saturnv","sii").dry/1000.,roundi((_stage("saturnv","sii").dry+_stage("saturnv","sii").prop)/1000.)])
	# What people work with, left where it was last used.
	for row: Array in [["works_steps",-45.6,156.,1],["works_ladder",-36.4,152.,3],["works_power",-46.6,167.,0],["works_bottles",-24.,162.,1],["works_dome",-6.,184.,0],["works_dome",-10.,134.,0],
		["works_steps",-107.4,184.,1],["works_steps",-92.8,240.,3],["works_ladder",-61.4,180.,3],["works_power",-109.,240.,1],["works_truck",-74.,196.,0],["works_lift",-72.6,176.,1],
		["works_drums",-26.,136.,0],["works_drums",-28.4,136.4,1],["works_bottles",-31.4,136.,0],["works_crate",-50.,190.,0],["works_crate",-47.6,190.4,0],["works_crate",-49.,188.2,1],
		["works_pallet",-124.,150.,0],["works_pallet",-124.,152.,0],["works_pallet",-122.2,151.,1],["works_crate",-124.4,155.4,1],["works_pallet",-82.,294.,0],["works_pallet",-80.2,294.2,0],["works_crate",-77.,294.,0],
		["works_crate",-86.,294.4,1],["works_drums",-89.4,294.,0],["works_bottles",-92.4,294.,2],["works_stand",-118.,170.,0],["works_stand",-118.,176.,0],["works_cradle_s",-118.,186.,1],["works_cradle",-118.,262.,1],["works_cradle",-112.4,262.,1]]:
		set_(row[0],Vector3(row[1],LEVEL,row[2]),row[3])
	for k in 6: set_("works_chain",Vector3(-46.,LEVEL,143.6+2.*k),3)
	# The yard crews' huts, with a door each and a bench in the sun.
	for k in 4: set_("works_cabin",Vector3(-60.+8.2*k,LEVEL,293.),2)
	for k in 3: put("bench",quarter(Vector3(-55.9+8.2*k,LEVEL,291.8),2),Finishes.BENCH)
	# A garden between the yard and the canteen, out of the wind.
	_lawn(Rect2(-66.,244.,46.,30.))
	hedge(Vector2(-68.,242.),Vector2(-68.,276.))
	for at: Vector2 in [Vector2(-60.,250.),Vector2(-46.,268.),Vector2(-30.,250.),Vector2(-24.,268.),Vector2(-58.,268.)]: tree(at.x,at.y)
	_bed(Rect2(-66.,234.,20.,5.),[Vector2(-61.,236.5),Vector2(-51.,236.5)])
	_bed(Rect2(-40.,234.,20.,5.),[Vector2(-35.,236.5),Vector2(-25.,236.5)])
	for x: float in [-62.,-52.,-36.,-26.]: put("bench",quarter(Vector3(x,LEVEL,240.4),0),Finishes.BENCH)
	for at: Vector2 in [Vector2(-15.,250.),Vector2(-15.,258.),Vector2(-15.,266.)]:
		set_("works_table",Vector3(at.x,LEVEL,at.y),1)
	for at: Vector2 in [Vector2(-18.,242.),Vector2(-84.,240.),Vector2(-52.,146.),Vector2(-28.,186.),Vector2(-112.,196.),Vector2(-30.,284.),Vector2(-84.,284.),Vector2(0.,150.)]: lamp_post(at.x,at.y)
	for at: Array in [[-30.,144.,0],[-52.,164.,1],[-84.,178.,3],[-12.,164.,3],[-110.,222.6,0]]: put("bench",quarter(Vector3(at[0],LEVEL,at[1]),at[2]),Finishes.BENCH)
	for at: Vector2 in [Vector2(-28.,144.),Vector2(-18.6,240.2),Vector2(-63.,290.6)]: bin_(at.x,at.y)
	for at: Vector2 in [Vector2(2.,116.),Vector2(2.,128.),Vector2(2.,140.),Vector2(2.,152.),Vector2(2.,164.)]: tree(at.x,at.y)

static func _stage(car: String, key: String) -> Dictionary:
	for spec: Dictionary in Vehicles.get_vehicle(car).stages: if spec.key==key: return spec
	return {}

func vehicles() -> Array:
	return ["saturnv","shuttle"]

# The hall's crane keeps the same hours as what its screens say.
func tell(show: String, campus: Campus) -> Variant:
	WorksDress.hoist(self,campus.screens.now.hour)
	return WorksBoards.tell(show,campus)

func paint(show: String, sheet: Sheet, told: Variant) -> void:
	WorksBoards.paint(show,sheet,told)

# THE ASSEMBLY HALL

# A piece of its wall, drawn as sheet by WorksDress. `way` is 0 for the front, 1 the back, 2 the -u end and 3 the +u.
func _clad(p: Plot, way: int, a: Vector2, y: Vector2, mat := "works_clad") -> void:
	var t: Vector2 = [Vector2(0.,SHELL),Vector2(DEEP-SHELL,DEEP),Vector2(-HALF,-HALF+SHELL),Vector2(HALF-SHELL,HALF)][way]
	var box := p.aabb(a,y,t) if way<2 else p.aabb(t,y,a)
	blocks.append({"box": box, "mat": "", "solid": true, "sight": true})
	skins.append({"box": box, "mat": mat, "way": (p.turn*[Vector3.BACK,Vector3.FORWARD,Vector3.RIGHT,Vector3.LEFT][way]).round()})

# A wall from a.x to a.y with its slots of glass, `from` where it begins.
func _wall(p: Plot, way: int, a: Vector2, mid: float, off: Array, from: float) -> void:
	var cuts: Array[float] = []
	for d: float in off: cuts.append_array([mid-d,mid+d])
	cuts.sort()
	var at := a.x
	for c in cuts:
		if c<a.x or c>a.y: continue
		_clad(p,way,Vector2(at,c-SLOT),Vector2(from,HALL_HIGH))
		_clad(p,way,Vector2(c-SLOT,c+SLOT),Vector2(from,TALL.x),"works_slate")
		_clad(p,way,Vector2(c-SLOT,c+SLOT),Vector2(TALL.y,HALL_HIGH),"works_slate")
		at = c+SLOT
	_clad(p,way,Vector2(at,a.y),Vector2(from,HALL_HIGH))

func _assembly() -> void:
	var p := Plot.new(self,Vector3(-142.,LEVEL,212.),1)
	assembly = Shed.Frame.new()
	assembly.plot = p
	assembly.half = HALF
	assembly.deep = DEEP
	assembly.high = HALL_HIGH
	assembly.own = true
	assembly.doors = [[0.,2.4,3.4,"gate"]]
	sheds.append(assembly)
	var u := Vector2(-HALF,HALF)
	p.block(u,Vector2(-.6,0.),Vector2(0.,DEEP),"works_floor",false)
	p.block(Vector2(-HALF-.4,HALF+.4),Vector2(HALL_HIGH,HALL_HIGH+.9),Vector2(-.4,DEEP+.4),"shed_roof",false)
	p.floor_(u,Vector2(-.3,DEEP+.3))
	p.room(Vector2(-HALF+.6,HALF-.6),HALL_HIGH-1.,Vector2(.6,DEEP-.6))
	# Its walls: glass to the gallery's height in front, the rocket's way out in the +u end.
	_wall(p,0,u,0.,STRIPS,LOOK.y)
	for s: float in [-1.,1.]: _clad(p,0,Vector2(minf(s*LOOK.x,s*HALF),maxf(s*LOOK.x,s*HALF)),Vector2(0.,LOOK.y))
	for r: Vector2 in [Vector2(-LOOK.x,-2.4),Vector2(2.4,LOOK.x)]:
		p.block(r,Vector2(.3,LOOK.y),Vector2(.23,.25),"glass",true,false)
		p.block(r,Vector2(0.,.3),Vector2(.05,.45),"court_base",true,false)
	p.block(Vector2(-2.4,2.4),Vector2(3.4,LOOK.y),Vector2(.23,.25),"glass",false,false)
	p.gate(0.,.24,2.4,3.4)
	# Fins on the frames' lines, which are what gives so big a wall a shadow.
	for k in 12:
		var c := clampf(-HALF+2.*HALF/11.*k,-HALF+.5,HALF-.5)
		# The middle two stop under the hall's name.
		p.block(Vector2(c-.5,c+.5),Vector2(0.,42.8 if absf(c)<12. else HALL_HIGH+.6),Vector2(-1.,0.),"works_clad",true,false)
		p.block(Vector2(c-.5,c+.5),Vector2(0.,HALL_HIGH+.6),Vector2(DEEP,DEEP+1.),"works_clad",true,false)
	for k in 9:
		var c := clampf(DEEP/8.*k,.5,DEEP-.5)
		p.block(Vector2(-HALF-1.,-HALF),Vector2(0.,HALL_HIGH+.6),Vector2(c-.5,c+.5),"works_clad",true,false)
		if absf(c-AXIS.y)>MOUTH[0]+.5: p.block(Vector2(HALF,HALF+1.),Vector2(0.,HALL_HIGH+.6),Vector2(c-.5,c+.5),"works_clad",true,false)
	_wall(p,1,u,0.,STRIPS,0.)
	_wall(p,2,Vector2(SHELL,DEEP-SHELL),AXIS.y,ENDS,0.)
	var m: Vector2 = Vector2(AXIS.y-MOUTH[0],AXIS.y+MOUTH[0])
	_wall(p,3,Vector2(SHELL,m.x),AXIS.y,ENDS,0.)
	_wall(p,3,Vector2(m.y,DEEP-SHELL),AXIS.y,ENDS,0.)
	for w: Vector2 in [Vector2(m.x,AXIS.y-MOUTH[2]),Vector2(AXIS.y+MOUTH[2],m.y)]: _clad(p,3,w,Vector2(MOUTH[1],HALL_HIGH))
	_clad(p,3,Vector2(AXIS.y-MOUTH[2],AXIS.y+MOUTH[2]),Vector2(MOUTH[4],HALL_HIGH))
	_mouth(p)
	_face(p)
	_frame(p)
	_stack(p)
	_gallery(p)
	_below(p)

# The rocket's way out: leaves drawn up over it, two that slide aside below, and its road.
func _mouth(p: Plot) -> void:
	for k in 5:
		var y := Vector2(MOUTH[3]+15.*k,MOUTH[3]+15.*(k+1)-.3)
		_clad(p,3,Vector2(AXIS.y-MOUTH[2],AXIS.y+MOUTH[2]),y,"works_slate")
		p.block(Vector2(HALF,HALF+.22),Vector2(y.y-.5,y.y),Vector2(AXIS.y-MOUTH[2],AXIS.y+MOUTH[2]),"works_dark",false,false)
	for s: float in [-1.,1.]:
		var w := Vector2(AXIS.y+s*(MOUTH[0]+.9),AXIS.y+s*(MOUTH[0]+23.9))
		w = Vector2(minf(w.x,w.y),maxf(w.x,w.y))
		p.block(Vector2(HALF+1.15,HALF+1.65),Vector2(.25,MOUTH[1]),w,"works_slate")
		for k in 3: p.block(Vector2(HALF+1.65,HALF+1.72),Vector2(11.*k+2.,11.*k+2.5),w,"works_dark",false,false)
		p.block(Vector2(HALF,HALF+1.1),Vector2(0.,MOUTH[1]),Vector2(AXIS.y+s*(MOUTH[0]+.4)-.4,AXIS.y+s*(MOUTH[0]+.4)+.4),"works_slate")
		p.block(Vector2(HALF,HALF+1.1),Vector2(MOUTH[1],MOUTH[4]),Vector2(AXIS.y+s*(MOUTH[2]+.4)-.4,AXIS.y+s*(MOUTH[2]+.4)+.4),"works_slate",false)
		put("pad_flood",p.frame()*quarter(Vector3(HALF+4.,0.,AXIS.y+s*30.),1),BOXES.pad_flood,false)
	p.block(Vector2(HALF,HALF+1.9),Vector2(MOUTH[1],MOUTH[1]+1.),Vector2(AXIS.y-47.,AXIS.y+47.),"works_slate",false)
	var x := -142.-AXIS.y
	pave(Rect2(x-46.,321.,92.,22.),"works_ground")
	pave(Rect2(x-18.,343.,36.,69.),"court_kerb")
	for s: float in [-1.,1.]: block(Vector2(x+s*11.-6.,x+s*11.+6.),Vector2(LEVEL-.02,LEVEL+.02),Vector2(343.,412.),"gravel",false,false)
	_lawn(Rect2(x-4.6,344.,9.2,67.))

## The roof over its front doors: half its width, its height, and how far out it reaches.
const PORCH := Vector3(12.,4.4,5.)

# What people meet at the foot of its front: a porch, doors of their own, louvres, a base that takes the knocks.
func _face(p: Plot) -> void:
	p.block(Vector2(-PORCH.x,PORCH.x),Vector2(PORCH.y,PORCH.y+.5),Vector2(-PORCH.z,.2),"works_slate",false,false)
	p.block(Vector2(-PORCH.x+.3,PORCH.x-.3),Vector2(PORCH.y-.03,PORCH.y),Vector2(-PORCH.z+.3,.2),"court_soffit",false,false)
	for k in 5: p.block(Vector2(-10.5+4.6*k,-7.9+4.6*k),Vector2(PORCH.y-.06,PORCH.y-.03),Vector2(-2.6,-2.4),"lamp",false,false)
	for u: float in [-11.4,11.4]: p.block(Vector2(u-.12,u+.12),Vector2(0.,PORCH.y),Vector2(-4.7,-4.46),"works_slate",true,false)
	for s: float in [-1.,1.]:
		p.block(Vector2(minf(s*LOOK.x,s*HALF),maxf(s*LOOK.x,s*HALF)),Vector2(0.,1.4),Vector2(-.12,0.),"court_base",true,false)
		for u: float in [73.4,79.6,86.,100.]:
			if u==79.6:
				p.put("court_door",s*u,0.,-.125,2,BOXES.court_door,false)
				p.block(Vector2(s*u-.9,s*u+.9),Vector2(2.7,2.82),Vector2(-1.2,0.),"works_slate",false,false)
				continue
			p.block(Vector2(s*u-2.2,s*u+2.2),Vector2(2.6,6.2),Vector2(-.06,.0),"works_dark",false,false)
			for k in 11: p.block(Vector2(s*u-2.2,s*u+2.2),Vector2(2.66+.32*k,2.78+.32*k),Vector2(-.16,-.02),"works_slate",false,false)
	# A gutter over the glass, and a line where each lift of sheet laps the one below.
	p.block(Vector2(-LOOK.x-.2,LOOK.x+.2),Vector2(LOOK.y,LOOK.y+.7),Vector2(-.5,0.),"works_slate",false,false)
	for y: float in [25.,42.8]: p.block(Vector2(-HALF,HALF),Vector2(y,y+.35),Vector2(-.14,0.),"works_slate",false,false)

# The hall's own steel.
func _frame(p: Plot) -> void:
	const COLUMN := [AABB(Vector3(-.5,0.,.2),Vector3(1.,157.,1.52))]
	var step := 2.*HALF/11.
	for k in 11:
		p.put("works_bay",-HALF+step*k,0.,SHELL,0,COLUMN,false)
		p.put("works_bay",-HALF+step*(k+1),0.,DEEP-SHELL,2,COLUMN,false)
	step = DEEP/8.
	for k in 8:
		p.put("works_bay",-HALF+SHELL,0.,step*(k+1),1,COLUMN,false)
		if step*(k+1)<AXIS.y-MOUTH[0] or step*k>AXIS.y+MOUTH[0]: p.put("works_bay",HALF-SHELL,0.,step*k,3,COLUMN,false)
	for k in 12:
		for i in 8: p.put("works_truss",-HALF+2.*HALF/11.*k,HALL_HIGH-1.,maxf(step*i,.7),3,[],false)

## Heights the platforms stand at round the stack: which model, how far back it is drawn, and whether it has a front half.
const FLOORS := [["works_half",28.,0.,false],["works_half",57.6,0.,true],["works_half",84.2,0.,true],["works_half_s",104.,7.,false],["works_half_s",118.,7.,false]]

# The rocket's platform and tower, and what stands round them.
func _stack(p: Plot) -> void:
	var y := Vector2(4.6,DECK)
	for r: Rect2 in [Rect2(-30.,58.5,23.,41.),Rect2(7.,58.5,12.5,41.),Rect2(-7.,58.5,14.,13.5),Rect2(-7.,86.,14.,13.5)]:
		p.block(Vector2(r.position.x,r.end.x),y,Vector2(r.position.y,r.end.y),"works_grey",false)
	for u: float in [-26.,-12.5,14.5]:
		for w: float in [62.,96.]: p.block(Vector2(u-1.4,u+1.4),Vector2(0.,4.6),Vector2(w-1.4,w+1.4),"works_grey")
	for u: float in [-9.6,9.6]: for w: float in [64.,75.,86.]: p.block(Vector2(u-.12,u+.12),Vector2(4.52,4.6),Vector2(w,w+8.),"lamp",false,false)
	for k in 11: p.put("works_lut",-20.6,DECK+9.*k,AXIS.y,1,[],false)
	for row: Array in [[52.,1],[64.,1],[80.,1],[97.,0],[108.,0],[118.,0]]:
		if row[1]==1: p.put("works_swing",-15.2,row[0],AXIS.y-1.2,0,BOXES.works_swing,false)
		else: p.put("works_swing",-17.,row[0],AXIS.y+5.4,3,BOXES.works_swing,false)
	for k in 4: p.on.put("works_clamp",p.frame()*Transform3D(Basis(Vector3.UP,PI*.5*k+PI*.25),Vector3(0.,DECK,AXIS.y))*Transform3D(Basis.IDENTITY,Vector3(0.,0.,5.3)),BOXES.works_clamp,false)
	for k in 6:
		for at: Vector2 in [Vector2(-15.,105.4),Vector2(15.,105.4),Vector2(-19.5,51.8),Vector2(19.5,51.8)]:
			p.put("works_frame",at.x,19.5*k,at.y,0 if at.y>AXIS.y else 2,BOXES.works_frame,false)
	for row: Array in FLOORS:
		p.put(row[0],AXIS.x,row[1],AXIS.y+row[2],0,BOXES[row[0]],false)
		if row[3]: p.put(row[0],AXIS.x,row[1],AXIS.y,2,BOXES[row[0]],false)
	for at: Vector2 in STANDS.values(): p.on.put("works_ring",p.frame()*Transform3D(Basis(Vector3.UP,.4),Vector3(at.x,0.,at.y)),BOXES.works_ring,false)

## Where a stage waits its turn, u and w.
const STANDS := {"sii": Vector2(60.,118.), "sivb": Vector2(42.,34.), "csm": Vector2(-44.,34.)}

## The marked way from the gallery to under the rocket: half its width, and how far in it goes.
const ROUTE := Vector2(3.2,70.)

# Along the front, for whoever has come to look: seats in steps, a rail to lean on, and what is being done on screens.
func _gallery(p: Plot) -> void:
	p.block(Vector2(-60.,60.),Vector2(0.,.012),Vector2(.6,16.),"works_board",false,false)
	for k in 29:
		for s: float in [-1.,1.]:
			if k>0: p.put("ctrl_rail",s*(3.+2.*k),0.,16.,0,RAIL,false)
	for s: float in [-1.,1.]: furnish(p,[["works_tier",s*15.,8.,0],["works_tier",s*22.,8.,0],["works_tier",s*42.,8.,0],["works_tier",s*49.,8.,0],["bench",s*32.,10.,0],["bench",s*7.6,3.,0],["room_plant",s*4.,1.6,0],["room_plant",s*28.,4.,0],["hall_bins",s*10.6,1.1,0],
		["works_hats",s*5.6,14.4,3 if s>0. else 1],["works_herbs",s*32.,6.,0]])
	case_("works_stack",p,-11.6,15.2,2)
	case_("works_rocket",p,11.6,15.2,2)
	case_("works_crane",p,37.,15.2,2)
	case_("works_stack",p,-37.,15.2,2)
	case_("weather",p,57.,13.,2)
	var tall: float = Vehicles.get_vehicle("saturnv").stages.reduce(func(sum: float, one: Dictionary) -> float: return sum+float(one.L)+float(one.get("look",{}).get("interstage",0.)),0.)
	for row: Array in [[-18.6,"The stack","Four parts go up in four days, the lowest\nfirst: %.0f m in all without the escape\ntower. Four days of joining up and\ntrying out follow, and she rolls out." % tall],
		[-26.,"The platforms","Five pairs of floors close round the rocket\nlike drawers, so that people can reach a\nvalve seventy metres up as if it were\non a bench."],
		[18.6,"The platform and tower","She stands on what she will fly from. Four\narms at her foot hold her until all five\nengines are up to thrust; the swing arms\nbring power, air and fuel."],
		[26.,"The crane","Two girders cross the whole hall. A stage is\nlet down the last metre by hand signals,\na few millimetres at a time, onto pins\nthat fit one way only."],
		[-51.,"Waiting their turn","On the rings to the left the spacecraft,\nto the right the third stage. Each has had\nits own tests before it came here."]]:
		lectern(p.frame()*quarter(Vector3(row[0],0.,15.3),2),row[1],row[2])

# The hall's floor: the way in under the rocket for visitors, and what the crews use, where they use it.
func _below(p: Plot) -> void:
	for s: float in [-1.,1.]:
		for k in 26:
			if k in [9,10]: continue
			p.put("works_chain",s*ROUTE.x,0.,17.+2.*k,3,BOXES.works_chain,false)
	lectern(p.frame()*quarter(Vector3(0.,0.,ROUTE.y),2),"Under the engines","Look up: five F-1 engines, and round them the\nopening their fire goes through. The deck\nshe stands on is %.1f m above this floor." % DECK+"")
	for s: float in [-1.,1.]: p.put("ctrl_rail",s*1.8,0.,ROUTE.y+.5,0,RAIL,false)
	furnish(p,[["works_crib",-13.,24.,1],["works_crib",-13.,30.,1],["works_cabin",13.,25.,3],["works_cabin",13.,33.,3],["works_truck",-9.,39.,3],["works_lift",9.6,42.,0],["works_lift",-12.,51.,1],["works_power",11.,48.,1],
		["works_crate",-20.,26.,0],["works_crate",-22.6,26.2,0],["works_crate",-21.,28.4,1],["works_pallet",-25.4,26.,0],["works_pallet",19.4,26.,0],["works_pallet",21.,26.2,1],["works_drums",20.,31.,0],["works_bottles",22.4,31.,2],
		["works_steps",48.4,34.,3],["works_ladder",42.,40.4,2],["works_power",48.,27.,0],["suit_cart",36.4,31.,1],["works_steps",-50.4,34.,1],["works_ladder",-44.,40.4,2],["works_lab",-44.,26.6,0],["ctrl_chair",-44.,27.8,2],["suit_cart",-37.6,36.,3],
		["works_bench_a",27.,43.,3],["works_bench_b",27.,46.,3],["works_shelf",28.,39.8,3],["works_stool",25.8,43.4,0],["works_bench_b",-27.,43.,1],["works_shelf",-28.,46.,1],["works_cabin",70.,24.,2],["works_cabin",78.,24.,2],["works_cabin",-72.,24.,2],
		["works_crate",62.,40.,0],["works_crate",64.6,40.,0],["works_crate",-64.,40.,1],["works_cradle",72.,60.,0],["works_cradle",72.,72.,0],["works_cradle_s",-74.,60.,0],["works_cradle_s",-74.,68.,0],["works_dome",-84.,92.,0],["works_ring",86.,92.,0],
		["works_truck",60.,92.,1],["works_drums",-60.,30.,0],["works_bottles",-62.4,30.,2]])

# THE OTHER HALLS

# Where what goes up is made ready: benches of instruments, a rover up on blocks, and behind glass a clean
# room with a probe and a capsule in it.
func _payload() -> void:
	var p := Plot.new(self,Vector3(68.,LEVEL,292.),0)
	payload = Shed.lay(p,38.,48.,13.,{"band": Vector2(2.4,5.2), "doors": [[0.,1.6,2.6,"gate"]], "floor": "works_clean"})
	sheds.append(payload)
	p.block(Vector2(-37.6,37.6),Vector2(.1,6.),Vector2(24.,24.04),"glass",true,false)
	for u in range(-36,38,4): p.block(Vector2(u-.05,u+.05),Vector2(0.,6.),Vector2(23.95,24.09),"court_frame",true,false)
	for y: Vector2 in [Vector2(0.,.1),Vector2(3.,3.1),Vector2(6.,6.5)]: p.block(Vector2(-37.6,37.6),y,Vector2(23.94,24.10),"works_white",false,false)
	# The clean room has walls and a ceiling of its own, and light in rows.
	p.block(Vector2(-37.6,37.6),Vector2(6.3,6.5),Vector2(24.1,47.6),"suit_ceiling",false,false)
	p.block(Vector2(-37.6,37.6),Vector2(0.,6.3),Vector2(47.5,47.64),"works_white",true,false)
	for s: float in [-1.,1.]: p.block(Vector2(minf(s*37.62,s*37.),maxf(s*37.62,s*37.)),Vector2(0.,6.3),Vector2(24.1,47.6),"works_white",true,false)
	for k in 5:
		for u: Vector2 in [Vector2(-34.,-13.),Vector2(-10.5,10.5),Vector2(13.,34.)]: p.block(u,Vector2(6.26,6.30),Vector2(27.+4.4*k,27.3+4.4*k),"lamp",false,false)
	# One light for the whole hall: the glass lets it through, and each more costs what all the furniture does.
	lamps.append({"at": p.at(0.,6.2,26.), "reach": 23., "long": 32., "power": 40.})
	furnish(p,[["works_probe",0.,34.,0],["works_capsule",20.,36.,2],["works_steps",20.,31.6,0],["works_power",26.6,33.,1],["works_lab",-14.,45.8,2],["works_lab",-17.,45.8,2],["works_lab",-20.,45.8,2],
		["works_shelf",-26.,47.,2],["works_shelf",-28.,47.,2],["works_lift",-7.,38.,1],["suit_cart",-4.,31.,1],["suit_cart",4.6,37.,3],["works_crate",31.,44.,0],["works_crate",28.4,44.2,0],["works_ladder",3.4,31.2,3],
		["works_stool",-14.4,44.6,0],["works_stool",-17.3,44.5,0]])
	# In front of the glass: whoever builds the instruments, by the windows, and room to stand and look.
	for w: float in [8.,15.]:
		line(p,["works_lab"],Vector2(-32.6,w),Vector2(3.,0.),8,2)
		line(p,["works_lab"],Vector2(-32.6,w+.86),Vector2(3.,0.),8,0)
		for k in 8:
			p.on.put("ctrl_chair",p.frame()*Transform3D(Basis(Vector3.UP,.5*sin(k*2.1+w)),Vector3(-32.6+3.*k+.2*sin(k*3.),0.,w-.95)),LaunchPark.CHAIR,false)
			p.on.put("ctrl_chair",p.frame()*Transform3D(Basis(Vector3.UP,PI+.5*sin(k*1.7+w)),Vector3(-32.6+3.*k+.2*cos(k*3.),0.,w+1.85)),LaunchPark.CHAIR,false)
	furnish(p,[["hall_planter",-6.4,6.4,1],["hall_planter",-6.4,12.6,1],["hall_planter",6.4,6.4,1],["hall_planter",6.4,12.6,1],["hall_sedge",-6.4,6.4,1],["hall_sedge",-6.4,12.6,1],["hall_sedge",6.4,6.4,1],["hall_sedge",6.4,12.6,1],["bench",-5.2,9.5,1],["bench",5.2,9.5,3],["works_rover",15.,9.,1],["works_bench_a",12.,2.6,0],["works_bench_b",15.,2.6,0],["works_stool",12.4,3.6,0],["works_shelf",20.,1.2,0],["works_shelf",22.,1.2,0],["works_crate",25.6,6.,1],["works_crate",25.6,8.4,1],["works_pallet",25.4,10.6,1],
		["works_gown",28.,23.3,2],["works_gown",32.,23.3,2],["works_drawing",34.6,6.,3],["works_drawing",34.6,9.,3],["works_sink",34.,.8,0],
		["room_plant",-3.2,1.4,0],["room_plant",3.2,1.4,0],["bench",-4.4,19.4,0],["bench",4.4,19.4,0],["court_ext",37.0,12.6,3],["hall_bins",9.4,.8,0]])
	for k in 12:
		if absf(-11.+2.*k)>.5: p.put("ctrl_rail",-11.+2.*k,0.,22.4,0,RAIL,false)
	lectern(p.frame()*quarter(Vector3(-9.,0.,21.6),2),"Why behind glass","A fleck of dust can jam a hinge that has\nto open once, a billion kilometres away.\nThe air in there is changed every two\nminutes, and everyone wears a hood.")
	lectern(p.frame()*quarter(Vector3(0.,0.,21.6),2),"A deep-space probe","On its turning stand. The dish talks to\nEarth; the three finned cans make power\nfrom heat where the Sun is too faint. The\nhatch is off for its last wiring check.")
	lectern(p.frame()*quarter(Vector3(14.,0.,21.6),2),"A crew capsule","3.9 m across. Its panels are off while its\nlines are tested; the dark face below is\nthe heat shield, which burns away slowly\nso that the rest does not.")
	screen("works_going",p.frame()*quarter(Vector3(0.,4.6,23.80),2),Vector2(4.6,2.3),1200)
	p.block(Vector2(-2.4,2.4),Vector2(3.36,5.84),Vector2(23.82,23.94),"works_dark",false,false)
	_lights(payload,[6.,12.,18.],10.6,false)
	p.spot("payload",0.,14.,0.,"See what can go along")

## Rows of long lamps hung under a shed's trusses, and one light for all of them, which ends at the walls
## because nothing it does casts a shadow.
func _lights(f: Shed.Frame, rows: Array, y: float, lit := true) -> void:
	var p := f.plot
	var half := f.half
	for w: float in rows:
		var n := roundi(half*2./9.)
		for k in n:
			var u := -half+2.*half*(k+.5)/n
			p.block(Vector2(u-1.8,u+1.8),Vector2(y,y+.09),Vector2(w-.16,w+.16),"lamp",false,false)
			p.block(Vector2(u-1.9,u+1.9),Vector2(y+.09,y+.17),Vector2(w-.24,w+.24),"works_white",false,false)
	if not lit: return
	var reach := f.deep*.47
	lamps.append({"at": p.at(0.,y-.1,f.deep*.5), "reach": reach, "long": 2.*(half-reach), "power": half*1.6})

# Lathes, mills and benches with room for a person at each, and light from both sides.
func _shop() -> void:
	var p := Plot.new(self,Vector3(65.,LEVEL,132.),2)
	shop = Shed.lay(p,53.,64.,12.,{"band": Vector2(1.2,6.), "doors": [[0.,1.8,2.6,"gate"]]})
	sheds.append(shop)
	# Just inside, two screens of wall: what to put on, who is on when, coats behind.
	for s: float in [-1.,1.]:
		p.block(Vector2(minf(s*3.4,s*10.6),maxf(s*3.4,s*10.6)),Vector2(0.,2.6),Vector2(6.,6.16),"works_white",true,true)
		p.block(Vector2(minf(s*3.36,s*10.64),maxf(s*3.36,s*10.64)),Vector2(2.6,2.66),Vector2(5.96,6.20),"court_oak",false,false)
	furnish(p,[["works_specs",-4.7,6.,2],["works_pins",-7.4,6.,2],["works_coats",-4.8,6.16,0],["works_coats",-7.2,6.16,0],["works_sink",-9.6,6.46,0],["bench",-6.,7.6,0],
		["works_diner_b",6.,8.6,0],["works_diner_a",9.,8.6,0],["works_chair",5.6,7.9,0],["works_chair",6.5,7.9,0],["works_chair",5.6,9.3,2],["works_chair",8.6,7.9,0],["works_chair",9.4,9.3,2],["works_chair",8.6,9.4,2],
		["room_plant",3.,4.6,0],["room_plant",11.6,6.2,0],["room_plant",-3.,4.6,0],["court_ext",5.2,6.,2],["hall_bins",11.6,8.6,3]])
	hang("works_engine",p,Vector3(8.,1.75,6.),2)
	# Lathes back to back, then mills, then the drills: whoever works at one has the aisle behind.
	line(p,["works_lathe"],Vector2(-46.,13.),Vector2(4.9,0.),9,2)
	line(p,["works_lathe"],Vector2(-46.,13.9),Vector2(4.9,0.),9,0)
	line(p,["works_mill"],Vector2(-46.,20.4),Vector2(4.9,0.),9,2)
	line(p,["works_mill"],Vector2(-46.,21.9),Vector2(4.9,0.),9,0)
	line(p,["works_drill"],Vector2(-46.,28.),Vector2(2.4,0.),6,2)
	line(p,["works_shelf"],Vector2(-28.,28.2),Vector2(1.9,0.),4,2)
	line(p,["works_shelf"],Vector2(-28.,28.7),Vector2(1.9,0.),4,0)
	# Benches in the light of the other side, and drawings between them.
	line(p,["works_bench_a","works_bench_b"],Vector2(8.6,13.),Vector2(4.4,0.),10,2)
	line(p,["works_bench_b","works_bench_a"],Vector2(8.6,13.82),Vector2(4.4,0.),10,0)
	for k in 10:
		furnish(p,[["works_stool",9.+4.4*k,11.8,0]] if k%3!=1 else [["suit_cart",10.2+4.4*k,11.9,1]])
		if k%2: furnish(p,[["works_stool",8.4+4.4*k,15.1,0]])
	line(p,["works_drawing"],Vector2(8.6,20.),Vector2(3.4,0.),6,2)
	line(p,["works_pallet","works_crate"],Vector2(36.,20.),Vector2(3.2,0.),4,0)
	# A glass room kept at one temperature, where the finished parts are measured.
	for u: float in [32.,48.]: p.block(Vector2(u-.04,u+.04),Vector2(0.,3.),Vector2(34.,46.),"glass",true,false)
	for w: float in [34.,46.]:
		for a: Vector2 in ([Vector2(32.,39.),Vector2(41.,48.)] if w<40. else [Vector2(32.,48.)]): p.block(a,Vector2(0.,3.),Vector2(w-.02,w+.02),"glass",true,false)
		p.block(Vector2(31.9,48.1),Vector2(3.,3.14),Vector2(w-.08,w+.08),"court_frame",false,false)
		for u: float in [32.,36.,39.,41.,44.,48.]: p.block(Vector2(u-.05,u+.05),Vector2(0.,3.),Vector2(w-.05,w+.05),"court_frame",true,false)
	for u: float in [32.,48.]: p.block(Vector2(u-.08,u+.08),Vector2(3.,3.14),Vector2(34.,46.),"court_frame",false,false)
	furnish(p,[["works_plate",36.,38.,2],["works_plate",44.,38.,2],["works_plate",36.,42.,2],["works_stool",36.4,36.9,0],["works_stool",44.3,36.8,0],["works_lab",42.6,45.2,2],["works_lab",45.4,45.2,2],["works_shelf",34.,45.6,2],["ctrl_chair",42.6,44.2,0]])
	# The tool store: a counter, and shelves behind it to the wall.
	line(p,["works_counter"],Vector2(9.,40.),Vector2(3.3,0.),3,2)
	for w: float in [44.,47.2,50.4]:
		line(p,["works_shelf"],Vector2(8.,w),Vector2(1.9,0.),5,2)
		line(p,["works_shelf"],Vector2(8.,w+.48),Vector2(1.9,0.),5,0)
	furnish(p,[["works_stool",10.,41.4,0],["works_ladder",6.2,48.6,1]])
	# Along the back, bars and sheet as they come, and what they are for: a tank's end on its stand.
	line(p,["works_bars"],Vector2(-46.,62.4),Vector2(5.2,0.),9,2)
	line(p,["works_bars"],Vector2(10.,62.4),Vector2(5.2,0.),4,2)
	furnish(p,[["works_dome",-38.,46.,0],["works_steps",-31.4,46.,3],["works_ladder",-38.,39.6,0],["works_lift",-31.,51.,0],["works_j2",-6.4,31.,0],["works_j2",-6.4,35.,1],["works_ring",-12.,45.,0],["works_steps",-18.6,45.,1],["works_power",-24.,38.,0],["works_pallet",4.6,25.,0],["works_crate",5.,29.,1],["works_pallet",4.6,32.6,1],
		["works_truck",-9.,56.,0],["works_crate",-20.,56.,0],["works_crate",-17.6,56.2,0],["works_pallet",-23.,56.,0],["works_drums",-48.,56.,0],["works_bottles",-45.,56.4,2],["bench",36.,56.,2]])
	# What is done where, over the way in.
	for row: Array in [["Turning",-9.,10.],["Milling",-9.,18.4],["Drilling",-9.,26.],["Fitting",9.,10.],["Drawings",9.,18.4],["Measuring",40.,33.6],["Tool store",12.,38.]]: over(p,row[0],row[1],row[2],4.6)
	_lights(shop,[13.4,21.,29.,42.,52.],8.6)

# Craft at full size, nose out: an orbiter on jacks, a light aeroplane with its engine bare, a glider rigged to fly.
const ORBITER := Vector3(0.,2.6,36.)
func _hangar() -> void:
	var p := Plot.new(self,Vector3(-82.,LEVEL,104.),2)
	hangar = Shed.lay(p,85.,70.,24.,{"bay": 10., "band": Vector2(14.,20.), "doors": [[0.,44.,17.,"open"],[-62.,1.6,2.6,"gate"]]})
	sheds.append(hangar)
	# Jacks where its belly is strongest.
	for at: Vector2 in [Vector2(0.,23.),Vector2(-5.,47.),Vector2(5.,47.)]:
		p.block(Vector2(at.x-.7,at.x+.7),Vector2(0.,.14),Vector2(at.y-.7,at.y+.7),"works_yellow",false,false)
		p.block(Vector2(at.x-.24,at.x+.24),Vector2(.14,1.7),Vector2(at.y-.24,at.y+.24),"works_yellow",true,false)
		p.block(Vector2(at.x-.12,at.x+.12),Vector2(1.7,ORBITER.y+.35),Vector2(at.y-.12,at.y+.12),"works_metal",false,false)
	furnish(p,[["works_plane",-34.,18.,0],["works_cowl",-31.4,11.8,0],["works_ladder",-36.4,16.4,1],["works_power",-28.6,17.,1],["works_bench_a",-40.6,24.,1],["works_stool",-39.4,24.,0],
		["works_glider",36.,20.,0],["works_crate",30.,11.,0],["works_stool",34.6,16.,0],
		["works_steps",-5.6,20.,1],["works_steps",5.4,27.,3],["works_lift",-9.,41.,0],["works_lift",8.6,54.,1],["works_power",9.,21.,1],["works_truck",-12.,27.,1],["works_ladder",-3.4,30.,1],["suit_cart",3.8,22.,0],["works_bottles",12.,46.,3],["works_pallet",13.4,50.,0]])
	# Along the walls: benches, stores, and huts for whoever writes it all down.
	line(p,["works_bench_a","works_bench_b","works_shelf"],Vector2(-78.,68.6),Vector2(3.2,0.),12,2)
	line(p,["works_bench_b","works_bench_a","works_shelf"],Vector2(42.,68.6),Vector2(3.2,0.),12,2)
	line(p,["works_stool"],Vector2(-77.6,67.4),Vector2(9.6,0.),4,0)
	line(p,["works_bars","works_crate"],Vector2(-8.,68.8),Vector2(4.8,0.),5,2)
	furnish(p,[["works_cabin",-81.8,20.,1],["works_cabin",-81.8,28.,1],["works_pins",-84.6,36.,1],["works_coats",-84.6,39.,1],["works_sink",-84.3,42.,1],["works_specs",-84.6,45.,1],["bench",-83.6,33.4,1],["court_ext",-84.6,47.2,1],
		["works_drums",82.6,20.,0],["works_drums",82.6,22.,1],["works_bottles",83.4,25.,3],["works_crate",82.4,30.,1],["works_crate",82.4,33.,1],["works_pallet",83.,36.,1],["works_diner_b",-76.,24.,1],["works_chair",-76.7,24.4,1],["works_chair",-75.3,23.6,3],["room_plant",-78.6,16.4,0]])
	for k in 5: furnish(p,[["works_chain",-14.4,24.+2.*k,3],["works_chain",14.4,24.+2.*k,3]])
	lectern(p.frame()*quarter(Vector3(-9.6,0.,12.),2),"An orbiter","%.1f m long, 23.8 m from tip to tip, %d t\nwithout its cargo. The black tiles under it\nshed the heat of coming home: each has\nits own number, and its own place." % [_stage("shuttle","orbiter").L,roundi(_stage("shuttle","orbiter").dry/1000.)])
	lectern(p.frame()*quarter(Vector3(-30.,0.,9.6),2),"In for its yearly check","A two-seater the flying club shares. The\ncowling is off its engine and a hatch\nopen behind the seats, so that somebody\ncan look at every cable and hinge.")
	_lights(hangar,[14.,30.,46.,62.],18.4)

# Somewhere to eat, with the avenue to look at.
func _canteen() -> void:
	canteen = Plot.new(self,Vector3(12.,LEVEL,262.),1)
	var p := canteen
	halls.append(Hall.lay(canteen,14.,17.,3.5,4.,[5.,12.],["left"],2.4))
	halls[-1].field = "works_board"
	# The counter, what is brewed behind it, and what there is.
	furnish(p,[["works_servery",4.6,12.7,2],["works_brew",4.6,16.4,2],["works_dresser",4.6,16.8,2],["works_coats",13.8,3.4,3],["works_coats",13.8,5.8,3],["works_pins",13.8,8.4,3],["hall_bins",13.4,10.6,3],["court_exit",4.,.34,0,2.96],["court_ext",13.8,10.0,3],
		["room_plant",-13.2,1.,0],["room_plant",.4,1.,0],["room_plant",7.8,1.,0],["room_plant",-13.2,15.8,0],["works_sink",12.6,16.42,2],["bench",10.4,1.1,0]])
	p.block(Vector2(-13.8,13.8),Vector2(0.,1.1),Vector2(16.76,16.8),"court_oak",false,false)
	p.block(Vector2(13.76,13.8),Vector2(0.,1.1),Vector2(.4,16.76),"court_oak",false,false)
	hang("works_menu",p,Vector3(-1.,2.,16.8),2,.9)
	hang("weather",p,Vector3(-3.4,2.,16.8),2,.9)
	hang("works_menu",p,Vector3(9.4,2.,16.8),2,.9)
	for i in 3:
		for k in 4:
			var at := Vector2(-11.2+3.7*i,3.4+3.2*k)
			_table(p,at,["works_diner_a","works_diner_b"][(i+k)%2],i*4+k)
	_table(p,Vector2(10.4,4.6),"works_diner_a",13)
	_table(p,Vector2(10.4,8.2),"works_diner_b",14)
	# Its terrace, on boards, for looking down the avenue.
	var deck := Rect2(-7.,234.5,20.,13.4)
	block(Vector2(deck.position.x,deck.end.x),Vector2(LEVEL-.02,LEVEL+.05),Vector2(deck.position.y,deck.end.y),"works_board",false,false)
	for i in 3:
		for k in 2:
			var at := Vector3(-3.6+6.4*i,LEVEL+.05,237.8+5.6*k)
			set_("works_table",at)
			if (i+k)%2==0:
				set_("works_parasol",at)
				set_("works_valance",at+Vector3.UP*2.2)
				shelters.append(AABB(at-Vector3(1.4,0.,1.4),Vector3(2.8,2.2,2.8)))
	for x: float in [-5.4,-1.,3.4]: set_("works_herbs",Vector3(x,LEVEL+.05,235.1))
	put("bench",quarter(Vector3(10.6,LEVEL+.05,235.4),2),Finishes.BENCH)

# One table laid, its four chairs not quite as they were left, and the lamp over it.
func _table(p: Plot, at: Vector2, id: String, k: int) -> void:
	furnish(p,[[id,at.x,at.y,0],["works_pendant",at.x,at.y,0,3.3]])
	for s: float in [-1.,1.]:
		for i in 2:
			var push := .10*absf(sin(k*2.3+i*1.9+s))
			p.on.put("works_chair",p.frame()*Transform3D(Basis(Vector3.UP,(0. if s<0. else PI)+.22*sin(k*1.3+i*2.+s*3.)),Vector3(at.x-.42+.84*i,0.,at.y+s*(.60+push))),BOXES.works_chair,false)

func _dress(campus: Campus, node: Node3D, out: RefCounted) -> void:
	WorksDress.dress(campus,self,node,out)
