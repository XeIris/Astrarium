class_name HarbourPark
extends District

# Trade and Recreation: from the station a square of small places round a basin, the exhibition on its left and
# the market on its right, then gardens, a promenade over the harbour wall, steps down to the water, a pier to
# the ferry, a mole with a light on its end that shelters the boats, and a beach. The sun goes down over all of it.

const Dress := preload("res://sim/expedition/harbour_dress.gd")
const Boards := preload("res://sim/expedition/harbour_boards.gd")
const OWN := {
	"quay_board": {"map": "wood", "tint": "8a7a68", "tile": 1.2, "gloss": .78, "slab": Vector2(3.6,.145), "joint": .006, "vary": .16, "lip": .004, "heave": .01, "drift": .10, "fill": "1a1613"},
	"quay_deck": {"map": "wood", "tint": "8d7c69", "tile": 1.2, "gloss": .78, "slab": Vector2(.145,3.6), "joint": .006, "vary": .16, "lip": .004, "heave": .01, "drift": .10, "fill": "1a1613"},
	"quay_stone": {"map": "stone", "tint": "a19a8e", "gloss": .72, "slab": Vector2(1.2,.6), "joint": .006, "vary": .12, "grime": .14, "drift": .07, "fill": "4a4640"},
	"quay_flag": {"map": "stone", "tint": "a9a193", "gloss": .70, "slab": Vector2(.6,.6), "bond": 0., "joint": .004, "vary": .15, "grime": .12, "fill": "777064"},
	"quay_cap": {"map": "concrete", "tint": "908b81", "gloss": .84, "slab": Vector2(4.,4.), "bond": 0., "joint": .012, "vary": .08, "grime": .16, "drift": .10, "fill": "45423d"},
	"quay_sett": {"map": "stone", "tint": "968c7e", "gloss": .76, "slab": Vector2(.2,.1), "joint": .005, "vary": .20, "lip": .005, "heave": .02, "grime": .10, "fill": "5a5349"},
	"quay_nose": {"map": "stone", "tint": "5f5b54", "gloss": .8},
	"quay_clad": {"map": "wood", "tint": "7f6a53", "tile": 1.1, "gloss": .74, "slab": Vector2(.16,12.), "bond": 0., "joint": .012, "vary": .18, "lip": .008, "heave": .01, "drift": .10, "fill": "1d1814"},
	"quay_floor": {"map": "terrazzo", "tile": .8, "depth": 1.2, "tint": "7c7871", "gloss": .44, "slab": Vector2(1.8,1.8), "joint": .0015, "vary": .02, "lip": 0., "heave": 0., "fill": "4b4945"},
	"quay_step": {"map": "stone", "tint": "aaa294", "gloss": .74, "slab": Vector2(6.,1.6), "bond": 0., "joint": .005, "vary": .10, "grime": .16, "drift": .08, "fill": "4a4640"},
	"quay_wall": {"shader": "tide", "map": "concrete", "tile": 2.4, "tint": "8f8a80", "gloss": .84, "drift": .10, "water": Crescent.WATER},
	"quay_lane": {"map": "asphalt", "tint": "7b4c3d", "gloss": .88, "slab": Vector2(400.,400.), "joint": 0., "heave": 0., "drift": .10},
	"quay_safe": {"map": "asphalt", "tile": .8, "tint": "808a7a", "gloss": .92, "slab": Vector2(1.,1.), "bond": 0., "joint": .002, "lip": 0., "heave": .001, "vary": .05, "fill": "4a5046"},
	"quay_sand": {"shader": "strand", "map": "quay_sand", "tile": 2.4, "tint": "b49f7b", "water": Crescent.WATER},
	"quay_brick": {"map": "concrete", "tile": .9, "tint": "84685a", "gloss": .84, "slab": Vector2(.225,.075), "joint": .005, "vary": .26, "lip": .003, "heave": .012, "drift": .08, "grime": .10, "fill": "9a9184"},
	"quay_zinc": {"map": "brushed", "tint": "747b7c", "gloss": .56, "metal": 1., "drift": .12, "grime": .12, "bare": ["9a9fa1",.3]},
	"quay_seam": {"map": "paint", "tint": "7f8687", "gloss": .50, "slab": Vector2(.55,60.), "bond": 0., "joint": .03, "lip": .02, "heave": .003, "vary": .05, "fill": "8b9293", "drift": .10, "grime": .08},
	"quay_green": {"map": "paint", "tint": "4b5f56", "gloss": .52, "drift": .06, "bare": ["8b7a63",.4]},
	"quay_plank": {"map": "wood", "tint": "8f775c", "tile": 1.2, "gloss": .70, "vary": .16, "bare": ["a99478",.25], "rubbed": .5},
	"quay_pale": {"map": "wood", "tint": "b49a75", "tile": 1.1, "gloss": .74, "vary": .14},
	"quay_stand": {"map": "wood", "tint": "6f7f74", "tile": 1.2, "gloss": .66, "vary": .12, "bare": ["9c8a70",.35]},
	"quay_paint": {"shader": "medley", "map": "paint", "tint": "4d7478", "tint_b": "b08944", "tint_c": "98503b", "tint_d": "c6bfaf", "hues": 4, "gloss": .46, "bare": ["8a857b",.4]},
	"quay_hut": {"shader": "medley", "map": "wood", "tile": 1.2, "depth": .5, "tint": "86a1ac", "tint_b": "bd8670", "tint_c": "93a384", "tint_d": "c9b17b", "hues": 4, "gloss": .62, "vary": .07, "drift": .06, "bare": ["a99a84",.3]},
	"quay_felt": {"map": "asphalt", "tile": .9, "tint": "55544f", "gloss": .92},
	"quay_awning": {"shader": "awning", "map": "cloth", "tile": .3, "tint": "a34f37", "tint_b": "46707a", "tint_c": "b98b3e", "tint_d": "5f7556", "cream": "d6cfbd", "hues": 4, "band": .13, "gloss": .95, "spec": .2, "drift": .05},
	"quay_canvas": {"shader": "awning", "map": "cloth", "tile": .3, "tint": "d3cbb8", "gloss": .95, "spec": .2, "drift": .05},
	"quay_linen": {"map": "cloth", "tile": .3, "tint": "cfc8b8", "gloss": .95, "spec": .2},
	"quay_iron": {"map": "concrete", "tile": .5, "tint": "33383b", "gloss": .55, "grime": .12, "bare": ["757a7c",.6], "rubbed": .30},
	"quay_rope": {"map": "cloth", "tile": .06, "tint": "a4926f", "gloss": .95, "spec": .2},
	"quay_cord": {"map": "cloth", "tile": .06, "tint": "8a4632", "gloss": .9, "spec": .25},
	"quay_net": {"map": "cloth", "tile": .06, "tint": "46685e", "gloss": .95},
	"quay_mesh": {"shader": "mesh", "map": "cloth", "tint": "3c5149"},
	"quay_floats": {"map": "paint", "tint": "b65a26", "gloss": .42},
	"quay_bright": {"map": "paint", "tint": "b4521f", "gloss": .44},
	"quay_wicker": {"map": "cloth", "tile": .11, "tint": "9b7a4e", "gloss": .80, "depth": 2.2},
	"quay_hide": {"map": "vinyl", "tile": .3, "tint": "6b4529", "gloss": .55},
	"quay_marble": {"map": "stone", "tile": .7, "depth": .5, "tint": "cdc9c0", "gloss": .24, "swing": .3, "relief": .2},
	"quay_grey": {"map": "paint", "tint": "7d8a90", "gloss": .5},
	"quay_petal": {"shader": "medley", "map": "plaster", "pieces": true, "tint": "b5482f", "tint_b": "c99a2f", "tint_c": "8d6aa0", "tint_d": "d5cdbd", "hues": 4, "gloss": .8, "spec": .2},
	"quay_marram": {"shader": "clump", "low": "5c5f3c", "high": "b3a873", "tall": .8, "sway": .05},
	"quay_leafy": {"shader": "clump", "low": "2c4a18", "high": "7d9a45", "tall": .3, "sway": 0.},
	"quay_play": {"shader": "medley", "map": "paint", "pieces": true, "tint": "a8432e", "tint_b": "c2953a", "tint_c": "3f7180", "tint_d": "c9c2b0", "hues": 4, "gloss": .5, "bare": ["9a8b74",.3]},
	"quay_play_nose": {"map": "paint", "tint": "a8432e", "gloss": .42},
	"quay_play_fin": {"map": "paint", "tint": "3f7180", "gloss": .46},
	"quay_play_seat": {"shader": "medley", "map": "cloth", "tint": "4d7478", "tint_b": "b08944", "tint_c": "98503b", "hues": 3, "gloss": .95, "spec": .2},
	"quay_flag_a": {"shader": "flutter", "map": "cloth", "tile": .3, "tint": "2f5563", "gloss": .9},
	"quay_flag_b": {"shader": "flutter", "map": "cloth", "tile": .3, "tint": "c28a3a", "gloss": .9},
	"quay_banner": {"shader": "flutter", "hang": true, "stiff": 5., "map": "cloth", "tile": .3, "tint": "9c4a33", "gloss": .9},
	"quay_pennant_a": {"shader": "flutter", "hang": true, "map": "cloth", "tile": .3, "tint": "a34f37", "gloss": .9},
	"quay_pennant_b": {"shader": "flutter", "hang": true, "map": "cloth", "tile": .3, "tint": "c09243", "gloss": .9},
	"quay_pennant_c": {"shader": "flutter", "hang": true, "map": "cloth", "tile": .3, "tint": "47717b", "gloss": .9},
	"quay_water": {"shader": "basin", "map": "green_ripple", "tint": "5a7570", "jets": Vector4(64.,212.,3.2,3.)},
	"quay_jet": {"shader": "jet", "map": "green_ripple"},
	# What floats, all of which rides alike.
	"quay_hull": {"shader": "medley", "map": "paint", "tint": "cfcdc6", "tint_b": "2f4354", "tint_c": "85382d", "tint_d": "4a6658", "hues": 4, "ride": .05, "gloss": .24, "swing": .3, "relief": .5},
	"quay_deep": {"shader": "medley", "map": "paint", "tint": "5c2a22", "ride": .05, "gloss": .7},
	"quay_gelcoat": {"shader": "medley", "map": "paint", "tint": "d0cec6", "ride": .05, "gloss": .30, "swing": .3, "relief": .5},
	"quay_teak": {"shader": "medley", "map": "wood", "tile": .9, "tint": "8d6b49", "ride": .05, "gloss": .62, "vary": .1},
	"quay_spar": {"shader": "medley", "map": "brushed", "tint": "a9adaf", "metal": 1., "ride": .05, "gloss": .40},
	"quay_cover": {"shader": "medley", "map": "cloth", "tile": .3, "tint": "33495b", "tint_b": "66776a", "tint_c": "9c8b6d", "hues": 3, "ride": .05, "gloss": .95, "spec": .2},
	"quay_port": {"shader": "medley", "map": "paint", "tint": "1f262b", "ride": .05, "gloss": .22, "swing": 0., "relief": 0.},
	"quay_line": {"shader": "medley", "map": "cloth", "tile": .06, "tint": "b5a88c", "ride": .05, "gloss": .95},
	"quay_buoy": {"shader": "medley", "map": "paint", "tint": "b45a28", "ride": .05, "gloss": .5},
	"quay_ship_white": {"shader": "medley", "map": "paint", "tint": "d2d1ca", "ride": .035, "heft": 9., "gloss": .34, "swing": .3, "drift": .05, "grime": .05},
	"quay_ship_blue": {"shader": "medley", "map": "paint", "tint": "2d4a5a", "ride": .035, "heft": 9., "gloss": .30, "swing": .3},
	"quay_ship_deep": {"shader": "medley", "map": "paint", "tint": "6a2f25", "ride": .035, "heft": 9., "gloss": .66},
	"quay_ship_dark": {"shader": "medley", "map": "rubber", "tint": "2b2e31", "ride": .035, "heft": 9., "gloss": .8, "relief": .3, "depth": .5},
	"quay_ship_deck": {"shader": "medley", "map": "paint", "tint": "5a6f66", "ride": .035, "heft": 9., "gloss": .72},
	"quay_ship_teak": {"shader": "medley", "map": "wood", "tile": 1.1, "tint": "927354", "ride": .035, "heft": 9., "gloss": .60, "vary": .1},
	"quay_ship_glass": {"shader": "medley", "map": "paint", "tint": "20282d", "ride": .035, "heft": 9., "gloss": .20, "swing": 0., "relief": 0., "spec": .8},
	"quay_ship_orange": {"shader": "medley", "map": "paint", "tint": "b85420", "ride": .035, "heft": 9., "gloss": .40},
	"quay_ship_cloth": {"shader": "medley", "map": "cloth", "tile": .3, "tint": "cdc6b5", "ride": .035, "heft": 9., "gloss": .95, "spec": .2},
	"quay_afloat": {"map": "wood", "tile": 1.1, "tint": "8a7a66", "gloss": .78, "vary": .16},
	"quay_float": {"shader": "tide", "map": "concrete", "tint": "86837c", "gloss": .85, "water": -.55},
	"quay_pile": {"map": "wood", "tile": 1.3, "tint": "4f4337", "gloss": .86, "grime": .2},
	"quay_render": {"map": "plaster", "tint": "d3cfc5", "gloss": .74, "drift": .06, "grime": .08},
	"quay_band": {"map": "paint", "tint": "9b3f2b", "gloss": .48, "drift": .05},
	"quay_black": {"map": "paint", "tint": "262b30", "gloss": .24, "swing": 0., "relief": 0.},
	"quay_lens": {"shader": "glazing"},
	"quay_beam": {"light": Color(1.7,1.4,.95)},
	# What is for sale.
	"quay_fruit": {"shader": "medley", "map": "vinyl", "relief": .2, "depth": .7, "tint": "a3301f", "tint_b": "c4701f", "tint_c": "8f9a35", "tint_d": "c9a02c", "hues": 4, "gloss": .36, "swing": .3, "vary": .12},
	"quay_roots": {"shader": "medley", "map": "vinyl", "relief": .3, "tint": "bf6722", "tint_b": "3b2438", "tint_c": "4b6a2b", "tint_d": "c4b58c", "hues": 4, "gloss": .5, "vary": .14},
	"quay_lemon": {"map": "vinyl", "relief": .4, "tint": "cba327", "gloss": .4},
	"quay_crust": {"map": "asphalt", "tile": .5, "depth": .8, "relief": .5, "tint": "a4662f", "gloss": .72, "vary": .26},
	"quay_flour": {"map": "plaster", "tint": "d6c8a6", "gloss": .9, "vary": .06},
	"quay_cheese": {"map": "plaster", "tint": "bf9345", "gloss": .5, "vary": .22},
	"quay_honey": {"map": "paint", "tint": "b26a16", "gloss": .22, "swing": 0., "relief": 0., "spec": .7},
	"quay_ice": {"map": "plaster", "tint": "c3ced4", "gloss": .32, "swing": .5, "spec": .7},
	"quay_scale": {"map": "brushed", "tile": .3, "tint": "87949b", "gloss": .24, "swing": .3, "metal": .5, "vary": .16},
	"quay_scale_b": {"map": "brushed", "tile": .3, "tint": "a9705e", "gloss": .28, "swing": .3, "metal": .3, "vary": .12},
	"quay_book": {"shader": "medley", "map": "cloth", "tile": .2, "pieces": true, "tint": "7c3a2b", "tint_b": "35505c", "tint_c": "b9a67c", "tint_d": "4f5f45", "hues": 4, "gloss": .8, "vary": .25},
	"quay_tin": {"shader": "medley", "map": "paint", "pieces": true, "tint": "35505c", "tint_b": "a77f3a", "tint_c": "7f3627", "tint_d": "c2bbaa", "hues": 4, "gloss": .4, "bare": ["98948a",.4]},
	"quay_glaze": {"shader": "medley", "map": "paint", "pieces": true, "tint": "c9c2b0", "tint_b": "46707a", "tint_c": "bd8a3c", "tint_d": "a34f37", "hues": 4, "gloss": .16, "swing": .3, "relief": .4},
	# The gallery's.
	"quay_basalt": {"map": "stone", "tile": .35, "depth": 1.4, "tint": "57524c", "gloss": .86, "relief": 2.},
	"quay_silver": {"map": "brushed", "tint": "c4c7c9", "gloss": .22, "swing": .2, "metal": 1., "depth": .2, "relief": .2},
	"quay_foil": {"map": "vinyl", "tile": .25, "tint": "b98b3c", "gloss": .28, "swing": .3, "metal": 1., "relief": 1.6},
	"quay_nozzle": {"map": "brushed", "tint": "a3988b", "gloss": .46, "metal": .55, "drift": .14, "bare": ["a89c8c",.4]},
	"quay_dust": {"map": "asphalt", "tile": 1.1, "tint": "7e7b76", "gloss": .98, "relief": 1.5},
	"quay_dark": {"map": "plaster", "tint": "4d646c", "gloss": .85},
	"quay_globe": {"shader": "globe", "map": "quay_moon", "size": Vector2(4.2,4.2), "count": 6,
		"spots": [Vector2(23.473,.674),Vector2(-23.422,-3.012),Vector2(-17.471,-3.645),Vector2(3.634,26.132),Vector2(15.500,-8.973),Vector2(30.772,20.191)]},
}
## Every model it puts down and the boxes that stop her there. What only hangs or lies has none.
const SOLID := {
	"quay_chair": [AABB(Vector3(-.2,0.,-.25),Vector3(.4,.86,.46))], "quay_table": [AABB(Vector3(-.36,0.,-.36),Vector3(.72,.89,.72))],
	"quay_parasol": [AABB(Vector3(-.05,0.,-.05),Vector3(.1,2.1,.1))], "quay_picnic": [AABB(Vector3(-.95,0.,-.84),Vector3(1.9,.77,1.68))],
	"quay_chess": [AABB(Vector3(-.43,0.,-.96),Vector3(.86,.85,1.92))], "quay_tub": [AABB(Vector3(-.62,0.,-.29),Vector3(1.22,.82,.58))],
	"quay_bike": [AABB(Vector3(-.23,0.,-.92),Vector3(.63,1.08,1.83))], "quay_mast": [AABB(Vector3(-.06,0.,-.06),Vector3(.12,4.3,.12))],
	"quay_festoon": [], "quay_bunting": [], "quay_banner": [], "quay_arm": [], "quay_ring": [], "quay_fender": [], "quay_pontoon": [],
	"quay_ship_house": [], "quay_ship_fit": [], "quay_basalt": [], "quay_icebed": [], "quay_cheeses": [],
	"quay_pole": [AABB(Vector3(-.09,0.,-.09),Vector3(.18,8.,.18))], "quay_flag": [AABB(Vector3(0.,0.,-.02),Vector3(1.8,1.1,.04))],
	"quay_kiosk": [AABB(Vector3(-1.55,0.,-1.25),Vector3(3.1,2.65,2.5)),AABB(Vector3(-1.83,1.,-.58),Vector3(.35,.06,1.8)),AABB(Vector3(-1.6,1.,1.15),Vector3(3.2,.06,.40))],
	"quay_post": [AABB(Vector3(-.07,0.,-.07),Vector3(.14,2.9,.14))], "quay_bitt": [AABB(Vector3(-.3,0.,-.3),Vector3(.6,.575,.6))],
	"quay_ladder": [AABB(Vector3(-.24,0.,-.55),Vector3(.48,.88,.68))], "quay_pile": [AABB(Vector3(-.27,0.,-.27),Vector3(.54,3.1,.54))],
	"quay_yacht": [AABB(Vector3(-1.47,0.,-4.86),Vector3(2.94,1.9,9.76))], "quay_dinghy": [AABB(Vector3(-.76,0.,-1.81),Vector3(1.52,.57,3.8))],
	"quay_launch": [AABB(Vector3(-1.35,0.,-3.9),Vector3(2.7,2.3,7.95))], "quay_ship_hull": [AABB(Vector3(-4.45,0.,-18.),Vector3(8.9,3.,37.7))],
	"quay_brow": [AABB(Vector3(-.61,0.,-.25),Vector3(1.22,1.09,3.2))],
	"quay_lamp_house": [AABB(Vector3(-2.75,0.,-2.75),Vector3(5.5,.62,5.5)),AABB(Vector3(-1.97,0.,-1.97),Vector3(3.94,8.,3.94)),AABB(Vector3(-.60,0.,1.6),Vector3(1.2,2.9,.5)),AABB(Vector3(-.85,0.,2.7),Vector3(1.7,.4,.3))],
	"quay_pots": [AABB(Vector3(-1.1,0.,-.4),Vector3(2.65,.79,1.28))], "quay_hut": [AABB(Vector3(-1.07,0.,-1.2),Vector3(2.14,2.9,2.4))],
	"quay_deckchair": [AABB(Vector3(-.3,0.,-.74),Vector3(.6,.94,1.2))], "quay_lounger": [AABB(Vector3(-.33,0.,-.96),Vector3(.66,.82,1.92))],
	"quay_guard": [AABB(Vector3(-.76,0.,-.84),Vector3(1.52,3.3,1.63))],
	"quay_volley": [AABB(Vector3(-4.87,0.,-.12),Vector3(.24,2.5,.24)),AABB(Vector3(4.63,0.,-.12),Vector3(.24,2.5,.24)),AABB(Vector3(-4.7,1.35,-.02),Vector3(9.4,1.1,.04))],
	"quay_shower": [AABB(Vector3(-.14,0.,-.1),Vector3(.28,2.4,.3))], "quay_boards": [AABB(Vector3(-1.6,0.,-.35),Vector3(3.2,2.2,.68))],
	"quay_kayak": [AABB(Vector3(-2.15,0.,-.39),Vector3(4.3,.83,.95))], "quay_windbreak": [AABB(Vector3(-1.82,0.,-.44),Vector3(3.64,1.32,.46))],
	"quay_towel": [AABB(Vector3(.05,0.,-.8),Vector3(.46,.33,.26))],
	"quay_rocket": [AABB(Vector3(-1.2,0.,-1.2),Vector3(2.4,4.,2.4)),AABB(Vector3(-1.57,0.,-1.57),Vector3(3.14,1.95,3.14)),AABB(Vector3(1.5,0.,-.28),Vector3(2.9,1.75,.56)),AABB(Vector3(-2.11,0.,-.7),Vector3(1.,1.55,1.4))],
	"quay_swing": [AABB(Vector3(-2.37,0.,-1.),Vector3(.45,2.4,2.)),AABB(Vector3(1.92,0.,-1.),Vector3(.45,2.4,2.)),AABB(Vector3(-1.1,.4,-.2),Vector3(.5,.2,.45)),AABB(Vector3(.62,.4,-.2),Vector3(.46,.25,.48))],
	"quay_rocker": [AABB(Vector3(-.62,0.,-.24),Vector3(1.42,.96,.48))],
	"quay_stall": [AABB(Vector3(-2.65,0.,-.9),Vector3(5.3,.83,.95)),AABB(Vector3(-2.65,0.,-2.9),Vector3(5.3,3.,.45)),AABB(Vector3(-2.65,0.,-.11),Vector3(.1,2.4,.1)),AABB(Vector3(-.05,0.,-.11),Vector3(.1,2.4,.1)),AABB(Vector3(2.55,0.,-.11),Vector3(.1,2.4,.1))],
	"quay_fruit": [AABB(Vector3(-.3,0.,-.2),Vector3(.6,.29,.43))], "quay_roots": [AABB(Vector3(-.3,0.,-.2),Vector3(.6,.36,.43))], "quay_greens": [AABB(Vector3(-.34,0.,-.2),Vector3(.68,.37,.46))],
	"quay_loaves": [AABB(Vector3(-.55,0.,-.31),Vector3(1.1,.68,.62))], "quay_blooms": [AABB(Vector3(-.8,0.,-.46),Vector3(1.6,1.,.95))],
	"quay_booktray": [AABB(Vector3(-.75,0.,-.31),Vector3(1.45,.6,.62))], "quay_mender": [AABB(Vector3(-1.03,0.,-.3),Vector3(2.56,.68,.73))],
	"quay_teas": [AABB(Vector3(-1.1,0.,-.3),Vector3(2.5,.49,.6))], "quay_scales": [AABB(Vector3(-.16,0.,-.16),Vector3(.32,.49,.32))],
	"quay_crates": [AABB(Vector3(-.3,0.,-.23),Vector3(1.2,.94,.46))], "quay_shade": [AABB(Vector3(-.31,0.,-.31),Vector3(.62,4.2,.62))],
	"quay_long": [AABB(Vector3(-1.7,0.,-.48),Vector3(3.4,1.1,.96))], "quay_counter": [AABB(Vector3(-2.15,0.,-.76),Vector3(4.3,1.65,.8))],
	"quay_backbar": [AABB(Vector3(-2.12,0.,-.3),Vector3(4.24,2.06,.62))], "quay_case": [AABB(Vector3(-.65,0.,-.35),Vector3(1.3,1.58,.7))],
	"quay_sputnik": [AABB(Vector3(-1.37,-1.37,-2.26),Vector3(2.74,2.74,2.55))], "quay_engine": [AABB(Vector3(-.66,0.,-.66),Vector3(1.4,2.02,1.32))],
	"quay_label": [AABB(Vector3(-.22,0.,-.15),Vector3(.44,1.14,.3))], "quay_guardrail": [AABB(Vector3(-1.04,0.,-.04),Vector3(2.08,.65,.08))],
	"quay_bookshop": [AABB(Vector3(-1.2,0.,-.16),Vector3(2.4,2.54,.32))], "quay_desk": [AABB(Vector3(-1.54,0.,-.8),Vector3(3.08,1.5,.84))],
	"quay_crayons": [AABB(Vector3(-.62,0.,-.62),Vector3(1.24,.71,1.24)),AABB(Vector3(.66,0.,-.22),Vector3(.4,.38,.44)),AABB(Vector3(-.75,0.,.45),Vector3(.5,.38,.5)),AABB(Vector3(-.6,0.,-1.02),Vector3(.52,.38,.5))],
	"quay_bricks": [AABB(Vector3(-.9,0.,-.7),Vector3(1.8,.3,1.2)),AABB(Vector3(-.32,0.,-.32),Vector3(.66,1.56,.66))], "quay_puff": [AABB(Vector3(-.45,0.,-.43),Vector3(.93,.62,.89))],
	"quay_board": [AABB(Vector3(-.36,-.28,-.09),Vector3(.72,.88,.09))], "quay_totem": [AABB(Vector3(-.57,0.,-.15),Vector3(1.14,2.37,.3))],
	"quay_rail": [AABB(Vector3(-1.5,0.,-.075),Vector3(3.,1.06,.15))], "quay_sail": [AABB(Vector3(-5.,0.,-4.5),Vector3(.3,4.9,.3)),AABB(Vector3(4.7,0.,-4.5),Vector3(.3,3.4,.3)),AABB(Vector3(4.7,0.,4.2),Vector3(.3,4.9,.3)),AABB(Vector3(-5.,0.,4.2),Vector3(.3,3.4,.3))],
}
const MODELS: Array[String] = ["quay_chair","quay_table","quay_parasol","quay_picnic","quay_chess","quay_tub","quay_flowers","quay_flowers_b","quay_marram","quay_bike",
	"quay_mast","quay_festoon","quay_bunting","quay_pole","quay_flag","quay_banner","quay_kiosk","quay_post","quay_arm","quay_bitt","quay_ladder","quay_ring","quay_fender",
	"quay_pontoon","quay_pile","quay_yacht","quay_dinghy","quay_launch","quay_ship_hull","quay_ship_house","quay_ship_fit","quay_brow","quay_lamp_house","quay_pots",
	"quay_hut","quay_deckchair","quay_lounger","quay_guard","quay_volley","quay_shower","quay_boards","quay_kayak","quay_windbreak","quay_towel","quay_rocket","quay_swing",
	"quay_rocker","quay_stall","quay_fruit","quay_roots","quay_greens","quay_loaves","quay_icebed","quay_blooms","quay_booktray","quay_mender","quay_teas","quay_cheeses",
	"quay_scales","quay_crates","quay_shade","quay_long","quay_counter","quay_backbar","quay_case","quay_basalt","quay_sputnik","quay_engine","quay_label","quay_guardrail",
	"quay_bookshop","quay_desk","quay_crayons","quay_bricks","quay_puff","quay_board","quay_totem","quay_rail","quay_sail","quay_jet"]
const FAR := [[AABB(Vector3(26.,0.,268.),Vector3(80.,11.,52.)),"shed_skin"],[AABB(Vector3(27.,0.,110.),Vector3(70.,8.,46.)),"shed_skin"],
	[AABB(Vector3(-166.,-1.,205.),Vector3(114.,1.3,14.)),"room_tide"],[AABB(Vector3(-204.,-6.,340.),Vector3(152.,6.3,6.)),"room_tide"],[AABB(Vector3(-205.,0.,255.),Vector3(4.,11.,4.)),"shell"]]
const SQUARE := Rect2(14.,158.,104.,108.)
const WALK := Rect2(-52.,60.,66.,292.)
## The boards along the water end here.
const EDGE := -38.
const PIER := Rect2(-166.,205.,114.,14.)
## Broad steps from the promenade down to the water, and how high their foot is.
const STEPS := Rect2(-52.,228.,14.,24.)
const FOOT := LEVEL-5.04
const BASIN := Rect2(57.,205.,14.,14.)
## The mole, from the promenade's end out and then along, and the head it ends in.
const MOLE := [Rect2(-204.,342.,152.,4.),Rect2(-204.,264.,4.,82.),Rect2(-209.,251.,14.,13.)]
const LIGHT := Vector3(-202.,LEVEL,257.)
## The pontoon the boats lie at, its deck, and the way down to it.
const FLOAT := Rect2(-74.4,276.,2.4,54.)
const AFLOAT := Crescent.WATER+.58
const BROW := Rect2(-72.,299.2,20.,1.6)
const FERRY := Vector3(-128.,Crescent.WATER,224.2)
## The beach: where along z, where it is level at the top, and where it goes under.
const BEACH := Vector2(-118.,58.)
const TOP := 4.
const TIDE := -56.
const SAND := Rect2(-70.,-150.,112.,210.)
const TERRACE := Rect2(-16.,36.,28.,24.)
const BOARDWALK := Rect2(5.4,-84.,3.2,114.)
const SHELF := -.02

## Ground that is not at LEVEL: a rectangle whose height goes from `a` to `b` along x or z, in `steps` or as a ramp.
class Slope:
	var on := Rect2()
	var along_z := false
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	var steps := 0
	func _init(on_: Rect2, along_z_: bool, a_: Vector2, b_: Vector2, steps_ := 0) -> void:
		on = on_
		along_z = along_z_
		a = a_
		b = b_
		steps = steps_
	func at(p: Vector2, smooth_ := false) -> float:
		var t := clampf(((p.y if along_z else p.x)-a.x)/(b.x-a.x),0.,1.)
		if steps>0 and not smooth_: t = minf(floorf(t*steps)+1.,steps)/steps
		return lerpf(a.y,b.y,t)

var slopes: Array[Slope] = []
## The sand as it is drawn, which is finer than the ground under it.
var sand: Campus.Field = null
var show: Shed.Frame
var market: Shed.Frame
var cafe: Plot

func _init() -> void:
	super("trade")

func _lay() -> void:
	_wade = .02
	_ground()
	_square()
	_market()
	_show()
	_promenade()
	_harbour()
	_beach()
	car_park(Vector2(92.,118.),Vector2(336.,396.))
	pave(Rect2(108.,266.,10.,70.),"court_walk")
	hedge(Vector2(90.6,336.),Vector2(90.6,396.))
	# Trees down the middle in kerbed squares, a way of eight metres between each two.
	for k in 6:
		var z := 342.+10.*k
		tree(106.6,z)
		_curb(Rect2(105.8,z-.8,1.6,1.6),.15,.15)
		block(Vector2(105.95,107.25),Vector2(LEVEL,LEVEL+.11),Vector2(z-.65,z+.65),"court_mulch",true,false)
	for z: float in [276.,300.,324.]:
		lamp_post(109.4,z)
		tree(112.4,z+12.)

## One of its own models, with what stops her there. `yaw` turns it, as quarter() does for a whole one.
func set_(id: String, at: Vector3, yaw := 0., sight := false) -> void:
	put(id,Transform3D(Basis(Vector3.UP,yaw),at),SOLID[id],sight)

func _q(id: String, at: Vector3, quarters := 0, sight := false) -> void:
	put(id,quarter(at,quarters),SOLID[id],sight)

func _ground() -> void:
	pave(SQUARE)
	# Boards along the water but for the steps, and stone behind them.
	for z: Vector2 in [Vector2(WALK.position.y,STEPS.position.y),Vector2(STEPS.end.y,WALK.end.y)]: pave(Rect2(WALK.position.x,z.x,EDGE-WALK.position.x,z.y-z.x),"quay_board")
	pave(Rect2(EDGE,WALK.position.y,WALK.end.x-EDGE,WALK.size.y),"quay_stone")
	pave(PIER,"quay_board")
	for r: Rect2 in MOLE: pave(r,"quay_cap")

# The harbour's rail between two points on one line, in lengths of about three metres.
func _rail(a: Vector2, b: Vector2, foot := LEVEL) -> void:
	var along := b-a
	var n := maxi(1,roundi(along.length()/3.))
	var turn := Basis(Vector3.UP,-along.angle())
	for i in 3: turn[i] = turn[i].round()
	for i in n:
		var p := a+along*((i+.5)/n)
		put("quay_rail",Transform3D(turn,Vector3(p.x,foot,p.y))*Transform3D(Basis.from_scale(Vector3(along.length()/n/3.,1.,1.)),Vector3.ZERO),SOLID.quay_rail,false)

# A wall that can be sat on round something, `w` thick and `y` high: a coping on a base.
func _curb(r: Rect2, y := .42, w := .42, body := "court_wall") -> void:
	var a := r.position
	var b := r.end
	for x: Vector2 in [Vector2(a.x,a.x+w),Vector2(b.x-w,b.x)]:
		block(Vector2(x.x+.03,x.y-.03),Vector2(LEVEL,LEVEL+y-.07),Vector2(a.y+.03,b.y-.03),body,true,false)
		block(x,Vector2(LEVEL+y-.07,LEVEL+y),Vector2(a.y,b.y),"court_kerb",true,false)
	for z: Vector2 in [Vector2(a.y,a.y+w),Vector2(b.y-w,b.y)]:
		block(Vector2(a.x+w-.03,b.x-w+.03),Vector2(LEVEL,LEVEL+y-.07),Vector2(z.x+.03,z.y-.03),body,true,false)
		block(Vector2(a.x+w,b.x-w),Vector2(LEVEL+y-.07,LEVEL+y),z,"court_kerb",true,false)

## Beds of planting, for what grows in them (Dress): raised to sit on, and what they are full of.
var beds: Array[Dictionary] = []

func _bed(r: Rect2, kind: String) -> void:
	_curb(r)
	var in_ := r.grow(-.42)
	block(Vector2(in_.position.x,in_.end.x),Vector2(LEVEL,LEVEL+.36),Vector2(in_.position.y,in_.end.y),"court_mulch" if kind!="lawn" else "bed",true,false)
	beds.append({"rect": in_, "kind": kind})

# Grass level with the paving, to walk and lie on, a steel edge round it.
func _lawn(r: Rect2) -> void:
	block(Vector2(r.position.x,r.end.x),Vector2(LEVEL-.02,LEVEL+.012),Vector2(r.position.y,r.end.y),"bed",false,false)
	beds.append({"rect": r, "kind": "level"})

func _bench(x: float, z: float, quarters: int) -> void:
	put("bench",quarter(Vector3(x,LEVEL,z),quarters),Finishes.BENCH)

func _bin(x: float, z: float) -> void:
	put("court_bin",quarter(Vector3(x,LEVEL,z),0),[AABB(Vector3(-.23,0.,-.23),Vector3(.46,1.05,.46))])

# Somewhere to eat outside: a table under a parasol or not, and chairs drawn up to it as people left them.
func _seats(x: float, z: float, rng: RandomNumberGenerator, shade := true, chairs := 4) -> void:
	var at := Vector3(x,LEVEL,z)
	if shade:
		_q("quay_parasol",at+Vector3(0.,0.,-.62))
		shelters.append(AABB(at+Vector3(-1.3,0.,-1.92),Vector3(2.6,2.3,2.6)))
	_q("quay_table",at)
	var turn := rng.randf()*TAU
	for k in chairs:
		var a := turn+TAU*k/chairs+rng.randf_range(-.18,.18)
		if shade and absf(angle_difference(a,PI))<.55: continue
		set_("quay_chair",at+Vector3(sin(a),0.,cos(a))*rng.randf_range(.66,.86),a+PI+rng.randf_range(-.25,.25))

# Lamps on a cable from pole to pole, `spans` of eight metres from `a` along x or z.
func _lights(a: Vector3, spans: int, along_z := false, id := "quay_festoon", poles := true) -> void:
	for k in spans+1:
		var p := a+(Vector3.BACK if along_z else Vector3.RIGHT)*8.*k
		if poles: _q("quay_mast",p)
		if k<spans: _q(id,p+Vector3.UP*4.12,3 if along_z else 0)

# Raised beds either side of the way from the station to the sea, a seat and a lamp in each gap between them.
func _beds() -> void:
	for x: Vector2 in [Vector2(79.,92.5),Vector2(97.6,109.4)]:
		_bed(Rect2(x.x,202.2,x.y-x.x,3.),"flowers")
		_bed(Rect2(x.x,218.8,x.y-x.x,3.),"flowers")
	for x: Vector2 in [Vector2(27.,41.),Vector2(45.6,53.)]: _bed(Rect2(x.x,202.4,x.y-x.x,2.8),"flowers")
	for x: Vector2 in [Vector2(20.,33.),Vector2(37.6,50.)]: _bed(Rect2(x.x,218.8,x.y-x.x,2.8),"flowers")
	for x: float in [95.,43.3]:
		_bench(x,204.4,0)
		lamp_post(x,202.6)
	for x: float in [95.,35.3]:
		_bench(x,219.8,2)
		lamp_post(x,221.6)
	for at: Vector2 in [Vector2(77.4,204.6),Vector2(77.4,219.4),Vector2(110.8,221.6),Vector2(24.,204.6),Vector2(17.6,221.)]: lamp_post(at.x,at.y)

# Out of the station the way runs west to the pier. It goes round a basin with water playing in it, where the way
# between the two halls crosses. Each quarter that leaves is a place of its own.
func _square() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	_curb(BASIN,.44,.55,"court_kerb")
	var pool := BASIN.grow(-.55)
	block(Vector2(pool.position.x,pool.end.x),Vector2(LEVEL-.1,LEVEL+.30),Vector2(pool.position.y,pool.end.y),"quay_water",true,false)
	for i in 3:
		for k in 3: put("quay_jet",Transform3D(Basis.from_scale(Vector3(1.,1.35 if i==1 and k==1 else .8,1.)),Vector3(60.8+3.2*i,LEVEL+.29,208.8+3.2*k)),[AABB(Vector3(-.24,0.,-.24),Vector3(.48,1.26,.48))],false)
	for row: Array in [[54.4,212.,1],[73.6,212.,3],[64.,202.4,2],[64.,221.6,0]]: _bench(row[0],row[1],row[2])
	# By the station and the market: trees in gravel, chess, coffee.
	var grove := Rect2(76.,174.,36.,27.)
	block(Vector2(grove.position.x,grove.end.x),Vector2(LEVEL-.02,LEVEL+.008),Vector2(grove.position.y,grove.end.y),"gravel",false,false)
	for i in 4:
		for k in 3: tree(80.5+9.*i,178.+9.5*k)
	for at: Vector2 in [Vector2(85.,182.8),Vector2(94.,192.2),Vector2(85.,192.2)]: _q("quay_chess",Vector3(at.x,LEVEL,at.y),1)
	for row: Array in [[94.,182.8,0],[103.,182.8,0],[78.2,187.5,1],[78.2,197.,1],[94.,199.2,2],[104.6,199.2,2],[84.6,199.2,2]]: _bench(row[0],row[1],row[2])
	_q("quay_kiosk",Vector3(106.6,LEVEL,192.4),1,true)
	shelters.append(AABB(Vector3(104.4,LEVEL,190.),Vector3(4.8,2.6,4.8)))
	for at: Vector2 in [Vector2(102.6,196.8),Vector2(105.6,198.),Vector2(109.8,197.4),Vector2(111.4,188.6)]: _seats(at.x,at.y,rng,false,3)
	for z: float in [174.,200.8]: _lights(Vector3(78.,LEVEL,z),4)
	# Tables under parasols before the market, clear of the way to each of its doors, two trees among them.
	for x: float in [19.4,25.6,31.8,45.4,51.6]:
		for z: float in [175.6,181.8,188.,194.2]:
			if [x,z] in [[31.8,188.],[45.4,181.8]]: tree(x,z)
			else: _seats(x+rng.randf_range(-.4,.4),z+rng.randf_range(-.4,.4),rng,true,3+rng.randi()%2)
	for x: float in [16.6,56.6]: _lights(Vector3(x,LEVEL,173.4),3,true)
	for z: float in [177.4,185.4,193.4]:
		_q("quay_tub",Vector3(56.6,LEVEL,z),1)
		_q("quay_tub",Vector3(16.6,LEVEL,z),1)
	for x: float in [20.,27.,34.,44.,51.]: _q("quay_tub",Vector3(x,LEVEL,199.8))
	# Along the market's front: seats against the wall, flowers for sale, crates put out, pennants overhead.
	for x: float in [30.4,47.,53.4,71.2,77.6,93.4]: _bench(x,157.4,0)
	for x: float in [50.2,74.4]: _q("quay_tub",Vector3(x,LEVEL,157.2))
	for x: float in [57.2,69.4]: _q("quay_blooms",Vector3(x,LEVEL,158.6))
	for x: float in [44.6,80.2]: _q("quay_crates",Vector3(x,LEVEL,157.))
	for x: float in [26.,73.]: _lights(Vector3(x,LEVEL,166.),4,false,"quay_bunting")
	_beds()
	_play()
	_stage()
	# Along the way from the station: names and a map.
	_totem(Vector3(113.4,LEVEL,204.6),1,"guide")
	_totem(Vector3(113.4,LEVEL,219.6),1,"air")
	_finger(Vector3(111.4,LEVEL,204.2),[["Market",PI],["Harbour and pier",-PI*.5],["Exhibition",0.],["Station",PI*.5]])
	_finger(Vector3(16.6,LEVEL,205.2),[["Ferry",-PI*.5],["Beach",PI],["Sea steps",-1.1],["Station",PI*.5]])
	for at: Vector2 in [Vector2(75.,203.),Vector2(53.,221.),Vector2(75.,221.4),Vector2(96.4,204.4),Vector2(16.4,219.4)]: _bin(at.x,at.y)
	# Before the exhibition, seats between flowers either side of its door.
	for x: float in [57.4,70.6]:
		for z: float in [246.,258.]:
			_bench(x,z,1 if x<64. else 3)
			_q("quay_tub",Vector3(x,LEVEL,z+2.6),1)
	# Bicycles by the market's corner and the gallery's.
	for row: Array in [[Vector2(103.,161.),7],[Vector2(97.4,264.2),5]]:
		for i: int in row[1]:
			var at := Vector3(row[0].x+.95*i,LEVEL,row[0].y)
			put("court_hoop",quarter(at,1),[AABB(Vector3(-.40,0.,-.03),Vector3(.80,.80,.06))],false)
			if i%5 in [0,1,3]: set_("quay_bike",at+Vector3(.30,0.,.05),0. if i%2 else PI)

func _totem(at: Vector3, quarters: int, about: String) -> void:
	_q("quay_totem",at,quarters,true)
	screen(about,quarter(at,quarters)*Transform3D(Basis.IDENTITY,Vector3(0.,1.35,.0735)),Vector2(.90,1.60),540)

## Fingerposts' lettering, for Dress: {text, at}.
var words: Array[Dictionary] = []

# A post with an arm toward each place, [name, yaw from +z toward +x].
func _finger(at: Vector3, arms: Array) -> void:
	_q("quay_post",at)
	for i in arms.size():
		var way: float = arms[i][1]
		var to := Transform3D(Basis(Vector3.UP,way-PI*.5),at+Vector3.UP*(2.66-.19*i))
		put("quay_arm",to,[],false)
		words.append({"text": arms[i][0], "at": to*Transform3D(Basis.IDENTITY,Vector3(.52,0.,.015))})
		words.append({"text": arms[i][0], "at": to*Transform3D(Basis(Vector3.UP,PI),Vector3(.52,0.,-.015))})

# A rocket to climb, swings and gulls on a floor that is soft to fall on, seats all round for whoever waits.
func _play() -> void:
	var r := Rect2(77.,226.,32.,25.)
	block(Vector2(r.position.x,r.end.x),Vector2(LEVEL-.02,LEVEL+.010),Vector2(r.position.y,r.end.y),"quay_safe",false,false)
	_q("quay_rocket",Vector3(86.,LEVEL,239.),0,true)
	_q("quay_swing",Vector3(101.,LEVEL,244.))
	_q("quay_swing",Vector3(101.,LEVEL,235.))
	for row: Array in [[94.,229.6,.4],[97.4,230.2,-.5],[91.4,231.8,1.9]]: set_("quay_rocker",Vector3(row[0],LEVEL,row[1]),row[2])
	# A hedge keeps the small ones in, but for two ways through.
	for x: Vector2 in [Vector2(76.,90.),Vector2(95.,110.)]: hedge(Vector2(x.x,224.6),Vector2(x.y,224.6),.85)
	hedge(Vector2(110.4,225.),Vector2(110.4,252.),.85)
	hedge(Vector2(76.,252.4),Vector2(110.,252.4),.85)
	hedge(Vector2(75.6,232.),Vector2(75.6,252.),.85)
	for row: Array in [[82.,250.6,2],[91.,250.6,2],[100.,250.6,2],[108.6,231.,3],[108.6,240.,3],[80.,226.8,0]]: _bench(row[0],row[1],row[2])
	for at: Vector2 in [Vector2(79.,247.),Vector2(106.4,248.4),Vector2(106.,228.),Vector2(94.4,248.6)]: tree(at.x,at.y)
	_q("quay_picnic",Vector3(93.4,LEVEL,240.6),1)

# A low stage with its back to the evening, a lawn before it and seats on the lawn.
func _stage() -> void:
	var lawn := Rect2(29.,223.,25.,30.)
	_lawn(lawn)
	var s := Rect2(16.,230.,9.4,16.)
	block(Vector2(s.position.x,s.end.x),Vector2(LEVEL,LEVEL+.36),Vector2(s.position.y,s.end.y),"court_base",true,false)
	block(Vector2(s.position.x-.05,s.end.x+.05),Vector2(LEVEL+.36,LEVEL+.42),Vector2(s.position.y-.05,s.end.y+.05),"quay_deck",true,false)
	slopes.append(Slope.new(Rect2(s.position-Vector2(.05,.05),s.size+Vector2(.1,.1)),false,Vector2(0.,LEVEL+.42),Vector2(1.,LEVEL+.42)))
	# Two steps at its south end.
	for k in 2: block(Vector2(18.,22.),Vector2(LEVEL,LEVEL+.14*(k+1)),Vector2(s.end.y+.05+.36*(1-k),s.end.y+.05+.36*(2-k)),"court_kerb",false,false)
	slopes.append(Slope.new(Rect2(18.,s.end.y+.05,4.,.72),true,Vector2(s.end.y+.77,LEVEL),Vector2(s.end.y+.05,LEVEL+.28),2))
	_q("quay_sail",Vector3(20.7,LEVEL+.42,238.))
	shelters.append(AABB(Vector3(16.,LEVEL,234.),Vector3(9.4,3.6,8.)))
	for x: float in [32.6,36.4,40.2]:
		for z: float in [231.6,234.4,239.6,242.4]: _bench(x,z,3)
	for at: Vector2 in [Vector2(47.,227.),Vector2(51.4,233.4),Vector2(48.,240.4),Vector2(51.,248.6)]: tree(at.x,at.y)
	for at: Vector2 in [Vector2(45.4,232.),Vector2(47.4,245.)]: _q("quay_picnic",Vector3(at.x,LEVEL,at.y),1)
	_bed(Rect2(29.,255.4,25.,3.6),"flowers")
	_bed(Rect2(76.,255.4,16.,3.6),"flowers")

# Three naves under glass and timber, a great door in the gable of each.
const NAVE := 70./3.
## What is sold where: the kind, which row it stands in, how far in, and which way it looks.
const STALLS := [["fruit",-1,12.,1],["cheese",-1,20.,1],["books",-1,28.,1],["flowers",-1,12.,3],["fruit",-1,20.,3],["bread",-1,28.,3],
	["greens",1,12.,1],["cheese",1,20.,1],["fruit",1,28.,1],["bread",1,12.,3],["tea",1,20.,3],["mender",1,28.,3],
	["fish",0,12.4,1],["flowers",0,20.4,1],["greens",0,12.4,3],["bread",0,20.4,3]]
const EAVES := 5.2
const RIDGE := 10.4

func _market() -> void:
	var p := Plot.new(self,Vector3(62.,LEVEL,156.),2)
	market = Shed.lay(p,35.,46.,EAVES,{"roof": false, "bay": 7.6, "band": Vector2(1.2,4.4), "skin": "quay_brick", "base": "quay_brick", "floor": "quay_flag",
		"doors": [[-NAVE,4.6,4.4,"open"],[0.,4.6,4.4,"open"],[NAVE,4.6,4.4,"open"]], "rear": [[0.,2.4,3.,"gate"]], "left": [[29.,1.5,2.7,"gate"]], "right": [[29.,1.5,2.7,"gate"]]})
	sheds.append(market)
	rooms[-1] = p.aabb(Vector2(-35.,35.),Vector2(-.2,RIDGE),Vector2(0.,46.))
	# Its roof is Dress's, but stops the view and the sun as a block would.
	block(Vector2(27.,97.),Vector2(LEVEL+8.6,LEVEL+8.8),Vector2(110.,156.),"",false,true)
	# The columns the valleys stand on, where stalls are back to back.
	for u: float in [-NAVE*.5,NAVE*.5]:
		for i in 7: p.block(Vector2(u-.13,u+.13),Vector2(0.,EAVES),Vector2(minf(7.6*i,45.3)+.04,minf(7.6*i,45.3)+.30),"quay_green",true,false)
	for row: Array in STALLS: _stall(p,.5*row[1]*NAVE+(3.05 if row[3]==1 else -3.05),row[2],row[3],row[0])
	# Tables to share at the end of the middle aisle, and something green or something to look through down either side.
	for w: float in [28.4,33.,37.6]:
		for u: float in [-2.2,2.2]: _shared(p,Vector2(u,w))
	for side: float in [-1.,1.]:
		var u := side*NAVE
		for w: float in [13.6,26.4]: p.put("bench",u,0.,w,1,Finishes.BENCH)
		for w: float in [11.4,15.8,24.2,28.6]: p.put("quay_tub",u,0.,w,1,SOLID.quay_tub)
		p.put("quay_blooms",u,0.,20.6,1 if side<0. else 3,SOLID.quay_blooms)
		p.put("quay_crates",u,0.,18.4,1,SOLID.quay_crates)
	_corner(p)
	for u: float in [-NAVE,0.,NAVE]:
		for w: float in [8.,14.,20.,26.,32.,38.]:
			for k: float in ([-4.6,4.6] if u!=0. else [-3.2,3.2]): p.put("quay_shade",u+k,3.55,w,0,SOLID.quay_shade,false)
	# One light for all of those: each more would cost what the stalls do.
	lamps.append({"at": p.at(0.,5.6,22.), "reach": 15., "long": 60., "power": 60.})
	# Signs, a name, the hour, a way out.
	for u: float in [-2.9,2.9]: p.put("court_ext",u,0.,45.62,2,[AABB(Vector3(-.11,.48,0.),Vector3(.21,1.12,.20))])
	p.on.screen("clock",p.frame()*Transform3D(Basis(Vector3.UP,PI),Vector3(0.,7.2,-.06)),Vector2(1.5,1.5),400)
	p.on.screen("next",p.frame()*Transform3D(Basis(Vector3.UP,PI),Vector3(-6.4,2.5,45.60)),Vector2(2.7,.78),900)
	p.block(Vector2(-7.82,-4.98),Vector2(2.05,2.95),Vector2(45.61,45.66),"court_frame",false,false)

# A table for ten and a bench down either side.
func _shared(p: Plot, at: Vector2) -> void:
	p.put("quay_long",at.x,0.,at.y,1,SOLID.quay_long)
	for side: float in [-1.,1.]: p.put("bench",at.x+side*.78,0.,at.y,1,Finishes.BENCH)

## What each kind of stall has on its counter: [model, along it, back from its edge, up, quarters].
const WARES := {
	"fruit": [["quay_fruit",-2.2,-.34],["quay_fruit",-1.55,-.34],["quay_fruit",-.9,-.34],["quay_fruit",-.25,-.34],["quay_fruit",.4,-.34],["quay_fruit",1.05,-.34],["quay_scales",1.75,-.5],["quay_fruit",2.25,-.34]],
	"greens": [["quay_greens",-2.2,-.34],["quay_roots",-1.5,-.34],["quay_roots",-.85,-.34],["quay_greens",-.15,-.34],["quay_roots",.55,-.34],["quay_greens",1.25,-.34],["quay_scales",1.85,-.5],["quay_roots",2.3,-.34]],
	"bread": [["quay_loaves",-1.9,-.40],["quay_loaves",-.65,-.40],["quay_loaves",.65,-.40],["quay_scales",1.5,-.5]],
	"cheese": [["quay_cheeses",-1.1,-.40],["quay_cheeses",1.2,-.40]],
	"fish": [["quay_icebed",-1.5,-.40],["quay_icebed",.1,-.40],["quay_scales",1.4,-.5]],
	"tea": [["quay_teas",-1.2,-.40],["quay_loaves",1.4,-.40]],
	"books": [["quay_booktray",-1.7,-.42],["quay_booktray",0.,-.42],["quay_booktray",1.7,-.42]],
	"mender": [["quay_mender",-.9,-.42],["quay_booktray",1.7,-.42]],
	"flowers": [["quay_tub",-1.6,-.42]],
}

# A stall facing along u, its counter's front at `u`, with what it sells and its board.
func _stall(p: Plot, u: float, w: float, quarters: int, kind: String) -> void:
	var to := p.frame()*quarter(Vector3(u,0.,w),quarters)
	put("quay_stall",to,SOLID.quay_stall,false)
	for ware: Array in WARES[kind]: put(ware[0],to*Transform3D(Basis.IDENTITY,Vector3(ware[1],.822,ware[2])),SOLID[ware[0]],false)
	# What waits on the shelves behind and by the counter's end.
	match kind:
		"flowers": for x: float in [-1.55,.2,1.9]: put("quay_blooms",to*Transform3D(Basis.IDENTITY,Vector3(x,0.,.62)),SOLID.quay_blooms,false)
		"books": put("quay_bookshop",to*Transform3D(Basis.IDENTITY,Vector3(-1.3,0.,-2.3)),SOLID.quay_bookshop,false)
		"fruit","greens": for x: float in [-1.8,1.3]: put("quay_crates",to*Transform3D(Basis.IDENTITY,Vector3(x,0.,-2.1)),SOLID.quay_crates,false)
	for y: float in [.965,1.465]:
		for x: float in [-1.8,-.45,.45,1.8]:
			var id: String = {"fruit": "quay_fruit", "greens": "quay_roots", "bread": "quay_loaves", "cheese": "quay_cheeses", "tea": "quay_teas"}.get(kind,"")
			if id=="" or id in ["quay_loaves","quay_cheeses","quay_teas"] and absf(x)<1.: continue
			put(id,to*Transform3D(Basis.from_scale(Vector3.ONE*(.9 if id=="quay_fruit" else .62)),Vector3(x,y,-2.66)),SOLID[id],false)
	var hung := to*Transform3D(Basis.IDENTITY,Vector3(1.92,1.80,.42))
	put("quay_board",hung,SOLID.quay_board,false)
	screen("stall "+kind,hung*Transform3D(Basis.IDENTITY,Vector3(0.,0.,-.0015)),Vector2(.66,.50),480)

# Coffee along the street side, and books and seats by the way out to the harbour.
func _corner(p: Plot) -> void:
	for w: float in [13.6,18.2]:
		p.put("quay_counter",-31.9,0.,w,1,SOLID.quay_counter)
		p.put("quay_backbar",-34.1,0.,w,1,SOLID.quay_backbar)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for w: float in [9.4,12.6,15.8,19.,22.2]:
		for side: float in ([1.,-1.] if w<11. or w>21. else [1.]):
			var at := p.at(-27.8 if side>0. else -31.4,0.,w)
			_seats(at.x,at.z,rng,false,3)
	var hung := p.frame()*quarter(Vector3(-31.6,2.5,15.9),1)
	put("quay_board",hung,SOLID.quay_board,false)
	screen("stall coffee",hung*Transform3D(Basis.IDENTITY,Vector3(0.,0.,-.0015)),Vector2(.66,.50),480)
	for w: float in [11.,13.6,16.2,18.8]: p.put("quay_bookshop",34.4,0.,w,3,SOLID.quay_bookshop)
	for w: float in [12.,17.6]: p.put("bench",31.6,0.,w,1,Finishes.BENCH)
	for row: Array in [[33.6,22.4,1],[33.8,23.6,1],[-33.6,37.6,1]]: p.put("quay_crates",row[0],0.,row[1],row[2],SOLID.quay_crates)
	# At the back: hands to wash, rooms beyond, more seats in the sun from the north light.
	for u: float in [-16.,-13.6,13.6,16.]: p.put("court_door",u,0.,45.64,2,[AABB(Vector3(-.54,0.,0.),Vector3(1.08,2.16,.13))])
	for u: float in [-24.,-20.,20.,24.]: _shared(p,Vector2(u,40.))
	for u: float in [-28.4,-11.7,11.7,28.4]: p.put("quay_tub",u,0.,44.6,0,SOLID.quay_tub)

func _show() -> void:
	var p := Plot.new(self,Vector3(66.,LEVEL,268.),0)
	show = Shed.lay(p,40.,52.,11.,{"band": Vector2(1.2,8.), "skin": "quay_clad", "base": "quay_brick", "floor": "quay_floor", "doors": [[0.,2.2,3.,"gate"]], "rear": [[-30.,1.5,2.7,"gate"]]})
	sheds.append(show)
	Dress.lay_show(self,p)
	p.spot("show",0.,8.,0.,"Look round the exhibition")

# The gardens between the square and the sea, a lane for bicycles along them, and the walk by the water.
func _promenade() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var x := Vector2(-26.,4.)
	# From the north: a lawn to eat on, a garden of flowers, trees in gravel with ice cream.
	_lawn(Rect2(x.x,74.,30.,38.))
	for at: Vector2 in [Vector2(-22.,79.),Vector2(-10.,84.),Vector2(-1.,78.),Vector2(-18.,96.),Vector2(-4.,100.),Vector2(-22.,107.)]: tree(at.x,at.y)
	for at: Vector2 in [Vector2(-16.,84.),Vector2(-6.,92.),Vector2(-14.,102.),Vector2(-21.,90.)]: set_("quay_picnic",Vector3(at.x,LEVEL,at.y),PI*.5*(rng.randi()%2))
	for at: Vector2 in [Vector2(-10.,78.),Vector2(-2.,87.),Vector2(-10.,97.4)]:
		for k in 2: set_("quay_deckchair",Vector3(at.x+1.1*k,LEVEL,at.y+.2*k),-PI*.5-.25+.3*k)
	for z: Vector2 in [Vector2(122.,135.),Vector2(141.,154.)]:
		for u: Vector2 in [Vector2(-26.,-14.),Vector2(-8.,4.)]: _bed(Rect2(u.x,z.x,u.y-u.x,z.y-z.x),"flowers")
	for row: Array in [[-11.,127.,3],[-11.,149.,3],[-20.,138.,0],[-2.,138.,0]]: _bench(row[0],row[1],row[2])
	tree(-11.,138.)
	_curb(Rect2(-12.6,136.4,3.2,3.2),.42,.42)
	block(Vector2(-12.2,-9.8),Vector2(LEVEL,LEVEL+.36),Vector2(136.8,139.2),"court_mulch",true,false)
	var g := Rect2(x.x,170.,30.,26.)
	block(Vector2(g.position.x,g.end.x),Vector2(LEVEL-.02,LEVEL+.008),Vector2(g.position.y,g.end.y),"gravel",false,false)
	for i in 3:
		for k in 3: if i+k!=2 or i==1: tree(-21.5+10.*i,174.4+8.6*k)
	_q("quay_kiosk",Vector3(-22.2,LEVEL,181.),3,true)
	shelters.append(AABB(Vector3(-24.4,LEVEL,178.6),Vector3(4.2,2.6,4.8)))
	for at: Vector2 in [Vector2(-28.6,176.8),Vector2(-28.8,185.4),Vector2(-17.,178.6),Vector2(-16.6,187.)]: _seats(at.x,at.y,rng)
	for row: Array in [[-6.4,178.6,3],[-6.4,187.4,3],[.6,192.,3],[-12.,193.8,2]]: _bench(row[0],row[1],row[2])
	# Where the way to the pier crosses: flags, and tickets for the boat.
	for z: float in [203.4,220.6]:
		for i in 3:
			var at := Vector3(-31.+11.*i,LEVEL,z)
			_q("quay_pole",at)
			put("quay_flag",Transform3D(Basis.IDENTITY,at+Vector3(.04,6.75,0.)),SOLID.quay_flag,false)
	_q("quay_kiosk",Vector3(-31.,LEVEL,225.4),2,true)
	shelters.append(AABB(Vector3(-33.2,LEVEL,223.3),Vector3(4.4,2.6,4.2)))
	_cafe(rng)
	# South of it: a lawn, a garden, then the yard where boats are looked after.
	_lawn(Rect2(x.x,268.,30.,20.))
	for at: Vector2 in [Vector2(-22.,272.),Vector2(-8.,284.),Vector2(0.,271.6),Vector2(-20.,285.)]: tree(at.x,at.y)
	for at: Vector2 in [Vector2(-13.,274.),Vector2(-14.,281.),Vector2(-3.,278.)]: _q("quay_picnic",Vector3(at.x,LEVEL,at.y),1)
	for u: Vector2 in [Vector2(-26.,-14.),Vector2(-8.,4.)]: _bed(Rect2(u.x,292.,12.,6.),"flowers")
	_yard()
	# By the water: benches that look at it, lamps, flowers and bins between them.
	for k in 24:
		var z := 66.+12.*k
		if absf(z-212.)<11. or z>224. and z<256. or absf(z-300.)<3.: continue
		_bench(-35.,z,3)
		if k%2==0: lamp_post(-36.4,z+6.)
		else: _q("quay_tub",Vector3(-35.6,LEVEL,z+6.),1)
		if k%4==1: _bin(-35.,z+2.1)
	# Out on the boards, beach grass in long boxes with a seat either side of each.
	for z: float in [74.,98.,122.,146.,170.,194.,266.,290.,316.,338.]:
		_bed(Rect2(-46.4,z-3.2,2.2,6.4),"marram")
		_bench(-47.4,z,3)
		_bench(-43.2,z,1)
	for z: float in [88.,136.,184.,278.,326.]: set_("quay_pots",Vector3(-49.6,LEVEL,z),1.4)
	for z: float in [101.,147.,193.,263.,317.]: put("court_scope",quarter(Vector3(-49.6,LEVEL,z),1),[AABB(Vector3(-.22,0.,-.32),Vector3(.44,1.36,.77)),AABB(Vector3(-.29,1.10,.12),Vector3(.58,.22,.15))],false)
	# Trees and lamps along the lane.
	for k in 24:
		var z := 66.+12.*k
		if absf(z-212.)<8. or absf(z-164.)<4.: continue
		tree(6.6,z) if k%2 else lamp_post(6.6,z)

# A room of glass that looks west, with tables before it.
func _cafe(rng: RandomNumberGenerator) -> void:
	cafe = Plot.new(self,Vector3(-14.,LEVEL,243.),3)
	halls.append(Hall.lay(cafe,10.,11.,3.4,4.,[3.6,8.],["left","right"],2.2))
	for u: float in [-6.4,-1.9]:
		cafe.put("quay_counter",u,0.,7.9,2,SOLID.quay_counter)
		cafe.put("quay_backbar",u,0.,10.4,2,SOLID.quay_backbar)
	var hung := cafe.frame()*quarter(Vector3(-4.1,2.5,7.6),2)
	put("quay_board",hung,SOLID.quay_board,false)
	screen("stall coffee",hung*Transform3D(Basis.IDENTITY,Vector3(0.,0.,-.0015)),Vector2(.66,.50),480)
	for at: Vector2 in [Vector2(-7.6,2.6),Vector2(-4.2,2.4),Vector2(-.8,2.8),Vector2(7.6,2.4),Vector2(7.4,5.6),Vector2(7.6,8.8)]:
		var q := cafe.at(at.x,0.,at.y)
		_seats(q.x,q.z,rng,false,3)
	cafe.put("court_door",4.6,0.,10.8,2,[AABB(Vector3(-.54,0.,0.),Vector3(1.08,2.16,.13))])
	for i in 2:
		for k in 4:
			if i==1 and k==3: continue
			_seats(-19.-6.2*i,234.6+5.6*k+rng.randf_range(-.4,.4),rng)
	for at: float in [-16.6,-29.4]: _lights(Vector3(at,LEVEL,231.4),3,true)
	for z: float in [231.4,255.4]:
		for u: float in [-25.6,-20.6]: _q("quay_tub",Vector3(u,LEVEL,z))
	hedge(Vector2(-1.6,232.),Vector2(-1.6,254.),1.2)

# Huts for gear, pots and nets by them, boats out of the water.
func _yard() -> void:
	for k in 5: put("quay_hut",quarter(Vector3(.4,LEVEL,308.+7.*k),3)*Transform3D(Basis.from_scale(Vector3.ONE*1.3),Vector3.ZERO),SOLID.quay_hut,true)
	for row: Array in [[-4.6,311.4,.2],[-3.8,325.4,1.4],[-5.2,338.6,-.3],[-24.,306.,1.5],[-23.4,343.,.1]]: set_("quay_pots",Vector3(row[0],LEVEL,row[1]),row[2])
	for z: float in [309.,313.4]: _q("quay_kayak",Vector3(-16.,LEVEL,z))
	# Ashore on baulks of timber, to be scraped and painted.
	for row: Array in [["quay_yacht",-20.,333.,.75,5.6],["quay_yacht",-13.4,343.4,.75,5.6],["quay_launch",-22.6,315.4,.62,4.4],["quay_dinghy",-12.,328.,.45,2.2],["quay_dinghy",-15.4,304.6,.45,2.2]]:
		var at := Vector3(row[1],LEVEL,row[2])
		_q(row[0],at+Vector3.UP*row[3],1,row[0]=="quay_yacht")
		for side: float in [-.5,.5]: block(Vector2(at.x+side*row[4]-.13,at.x+side*row[4]+.13),Vector2(LEVEL,LEVEL+row[3]-.10),Vector2(at.z-.8,at.z+.8),"quay_plank",true,false)
	_q("quay_picnic",Vector3(-9.6,LEVEL,320.),1)
	for z: float in [317.6,331.6]: _q("quay_crates",Vector3(-2.2,LEVEL,z),1)
	_bench(-24.,320.,3)
	_bin(-24.,322.2)
	_totem(Vector3(-28.4,LEVEL,303.4),3,"harbour")

func _harbour() -> void:
	var x := WALK.position.x
	# The wall in lengths, for there are ways through it, and a coping along its top.
	for z: Vector2 in [Vector2(WALK.position.y,STEPS.position.y),Vector2(STEPS.end.y,WALK.end.y)]:
		block(Vector2(x-1.4,x),Vector2(-10.,LEVEL),z,"quay_wall",false,false)
		block(Vector2(x-1.5,x-.7),Vector2(LEVEL-.02,LEVEL+.10),z,"court_kerb",false,false)
	block(Vector2(x,EDGE),Vector2(-10.,LEVEL),Vector2(STEPS.position.y-.5,STEPS.position.y),"quay_wall",false,false)
	block(Vector2(x,EDGE),Vector2(-10.,LEVEL),Vector2(STEPS.end.y,STEPS.end.y+.5),"quay_wall",false,false)
	block(Vector2(x-1.4,WALK.end.x),Vector2(-10.,LEVEL),Vector2(WALK.position.y-.6,WALK.position.y),"quay_wall",false,false)
	var from := WALK.position.y
	for gap: Vector2 in [Vector2(107.55,.45),Vector2(171.55,.45),Vector2(212.,7.),Vector2(240.,12.2),Vector2(300.,.9),Vector2(329.55,.45),Vector2(344.,2.)]:
		_rail(Vector2(x+.2,from),Vector2(x+.2,gap.x-gap.y))
		from = gap.x+gap.y
		if gap.y==.45: _q("quay_ladder",Vector3(x-.05,LEVEL,gap.x),3)
	_rail(Vector2(x+.2,from),Vector2(x+.2,WALK.end.y))
	_rail(Vector2(x+.2,WALK.position.y+.2),Vector2(TERRACE.position.x,WALK.position.y+.2))
	for z: float in [STEPS.position.y-.2,STEPS.end.y+.2]: _rail(Vector2(x+.2,z),Vector2(EDGE-.4,z))
	for k in 12:
		var z := 72.+24.*k
		if z>198. and z<256.: continue
		_q("quay_bitt",Vector3(x+1.3,LEVEL,z+.9))
		_q("quay_ring",Vector3(x-1.4,LEVEL-1.6,z+8.),3)
		if k%3==0: _ring(Vector3(x+.6,LEVEL,z+13.),1)
	_steps()
	_pier()
	_mole()
	# The boats' own walkway, floating between its piles.
	for k in 9: _q("quay_pontoon",Vector3(FLOAT.get_center().x,AFLOAT,FLOAT.position.y+3.+6.*k),1)
	slopes.append(Slope.new(FLOAT,true,Vector2(0.,AFLOAT),Vector2(1.,AFLOAT)))
	slopes.append(Slope.new(BROW,false,Vector2(BROW.end.x,LEVEL),Vector2(BROW.position.x,AFLOAT)))
	for z: float in [276.8,303.,329.2]: _q("quay_pile",Vector3(FLOAT.end.x+.34,Crescent.WATER,z))
	for side: float in [BROW.position.y-.03,BROW.end.y+.03]:
		for k in 10:
			var t := (k+.5)/10.
			var y := lerpf(LEVEL,AFLOAT,t)
			block(Vector2(BROW.end.x-2.*(k+1),BROW.end.x-2.*k),Vector2(y-.1,y+1.05),Vector2(side-.03,side+.03),"",true,false)
	for row: Array in [[279.4,3],[284.6,3],[289.8,3],[295.,1],[305.4,3],[310.6,3],[321.,3],[326.2,1]]: _q("quay_yacht",Vector3(FLOAT.position.x-5.5,Crescent.WATER,row[0]),row[1])
	for z: float in [278.,280.4,282.8,285.2,290.,292.4,306.4,308.8]: _q("quay_dinghy",Vector3(FLOAT.end.x+2.5,Crescent.WATER,z),1 if int(z)%3 else 3)
	_q("quay_launch",Vector3(-55.4,Crescent.WATER,322.),2)
	_q("quay_launch",Vector3(-55.6,Crescent.WATER,284.),0)
	for z: float in [280.,288.,318.,326.]: _q("quay_fender",Vector3(x-1.4,LEVEL,z),3)

# A life ring on a post, for whoever sees someone in the water.
func _ring(at: Vector3, quarters: int) -> void:
	block(Vector2(at.x-.05,at.x+.05),Vector2(at.y,at.y+1.62),Vector2(at.z-.05,at.z+.05),"court_frame",true,false)
	put("room_lifering",quarter(at+Vector3.UP*1.12,quarters)*Transform3D(Basis.IDENTITY,Vector3(0.,0.,.052)),[AABB(Vector3(-.36,-.36,0.),Vector3(.72,.74,.12))],false)

# Seats a step deep the length of the wall, a stair at each end, and the water at their foot.
func _steps() -> void:
	var s := STEPS
	var n := 12
	var run := s.size.x-2.4
	var deep := run/n
	var a := s.position.y+3.4
	var b := s.end.y-3.4
	for k in n:
		var x1 := s.end.x-deep*k
		var x0 := s.position.x-1.2 if k==n-1 else x1-deep
		var y := LEVEL-.42*(k+1)
		block(Vector2(x0,x1),Vector2(-10. if k==n-1 else y-.9,y),Vector2(a,b),"quay_step",true,false)
		for z: Vector2 in [Vector2(s.position.y,a),Vector2(b,s.end.y)]:
			for i in 3: block(Vector2(x0 if i==2 else x1-deep*(i+1)/3.,x1-deep*i/3.),Vector2(y-.9,y+.14*(2-i)),z,"quay_step",false,false)
		# Boards to sit on, here and there.
		if k<9:
			for i in 2:
				var at := a+1.2+fposmod(5.3*k+8.1*i,b-a-5.2)
				block(Vector2(x1-deep+.10,x1-.22),Vector2(y,y+.045),Vector2(at,at+2.6),"quay_plank",false,false)
		for z: float in [a,b]:
			if k in [4,5,8]: continue
			block(Vector2(x1-deep,x1),Vector2(y-.2,y+1.2),Vector2(z-.03,z+.03),"",true,false)
		for z: Vector2 in [Vector2(s.position.y,a),Vector2(b,s.end.y)]:
			for i in 3: block(Vector2(s.position.x-1.2,x1-deep*i/3.),Vector2(-10. if k==n-1 and i==2 else y-.42,y+.14*(2-i)),z,"quay_step",false,false)
	slopes.append(Slope.new(Rect2(s.position.x-1.2,a,s.size.x+1.2,b-a),false,Vector2(s.end.x,LEVEL),Vector2(s.end.x-run,FOOT),n))
	for z: Vector2 in [Vector2(s.position.y,a),Vector2(b,s.end.y)]: slopes.append(Slope.new(Rect2(s.position.x-1.2,z.x,s.size.x+1.2,z.y-z.x),false,Vector2(s.end.x,LEVEL),Vector2(s.end.x-run,FOOT),n*3))

# Out over deep water: somewhere to wait by the ferry, and seats at the end for the evening.
func _pier() -> void:
	for k in 14:
		for z: float in [207.,212.,217.]: block(Vector2(-164.+8.4*k-.35,-164.+8.4*k+.35),Vector2(-11.,LEVEL-.6),Vector2(z-.35,z+.35),"quay_wall",false,false)
	for z: float in [205.,218.6]: block(Vector2(PIER.position.x,PIER.end.x),Vector2(LEVEL-1.,LEVEL-.55),Vector2(z,z+.4),"quay_pile",false,false)
	_rail(Vector2(-165.8,205.2),Vector2(-52.,205.2))
	_rail(Vector2(-165.8,205.2),Vector2(-165.8,218.8))
	_rail(Vector2(-165.8,218.8),Vector2(-119.35,218.8))
	_rail(Vector2(-117.85,218.8),Vector2(-52.,218.8))
	_q("quay_ship_hull",FERRY,3)
	_q("quay_ship_house",FERRY,3)
	_q("quay_ship_fit",FERRY,3)
	_q("quay_brow",Vector3(-118.6,LEVEL,218.5))
	for x: float in [-146.,-112.]: _q("quay_bitt",Vector3(x,LEVEL,217.6),2)
	# The waiting room: glass on three sides, a roof, a long seat and the times.
	var r := Rect2(-112.,205.9,14.,3.6)
	for x: float in [r.position.x,r.position.x+4.67,r.position.x+9.33,r.end.x]:
		for z: float in [r.position.y,r.end.y]: block(Vector2(x-.06,x+.06),Vector2(LEVEL,LEVEL+2.7),Vector2(z-.06,z+.06),"court_frame",true,false)
	block(Vector2(r.position.x,r.end.x),Vector2(LEVEL+.12,LEVEL+2.6),Vector2(r.position.y-.015,r.position.y+.015),"glass",true,false)
	for x: float in [r.position.x,r.end.x]: block(Vector2(x-.015,x+.015),Vector2(LEVEL+.12,LEVEL+2.6),Vector2(r.position.y+.06,r.end.y-.06),"glass",true,false)
	for x: Vector2 in [Vector2(r.position.x+.06,r.position.x+4.6),Vector2(r.position.x+9.4,r.end.x-.06)]: block(x,Vector2(LEVEL+.12,LEVEL+2.6),Vector2(r.end.y-.015,r.end.y+.015),"glass",true,false)
	block(Vector2(r.position.x-.7,r.end.x+.7),Vector2(LEVEL+2.7,LEVEL+2.92),Vector2(r.position.y-.5,r.end.y+.9),"quay_green",false)
	block(Vector2(r.position.x-.6,r.end.x+.6),Vector2(LEVEL+2.66,LEVEL+2.70),Vector2(r.position.y-.4,r.end.y+.8),"court_soffit",false,false)
	for x: float in [-110.2,-107.8,-102.2,-99.8]: _bench(x,206.7,0)
	block(Vector2(-106.3,-103.7),Vector2(LEVEL+1.2,LEVEL+2.45),Vector2(206.0,206.08),"court_frame",true,false)
	screen("ferry",Transform3D(Basis.IDENTITY,Vector3(-105.,LEVEL+1.825,206.085)),Vector2(2.4,1.15),960)
	_totem(Vector3(-55.6,LEVEL,206.6),1,"boat")
	for x: float in [-67.,-83.,-131.,-145.]:
		_bench(x,211.3,2)
		_bench(x,212.7,0)
		for side: float in [-1.5,1.5]: _q("quay_tub",Vector3(x+side,LEVEL,212.),1)
	for row: Array in [[-75.,208.,.3],[-92.,217.,1.2],[-139.4,216.6,-.4]]: set_("quay_pots",Vector3(row[0],LEVEL,row[1]),row[2])
	for x: float in [-160.5,-155.5]: for z: float in [209.4,214.6]: _bench(x,z,3)
	put("court_scope",quarter(Vector3(-164.6,LEVEL,212.),1),[AABB(Vector3(-.22,0.,-.32),Vector3(.44,1.36,.77)),AABB(Vector3(-.29,1.10,.12),Vector3(.58,.22,.15))],false)
	for k in 7: lamp_post(-60.-16.*k,206.1 if k%2 else 217.9)
	for x: float in [-72.,-88.,-140.]: _bench(x,206.6,0)
	for x: float in [-76.,-98.6,-152.]: _bin(x,206.4)
	for x: float in [-68.,-130.]: _ring(Vector3(x,LEVEL,218.2),2)

# A wall of rock with a way along its sheltered side, a parapet to its seaward one, and the light.
func _mole() -> void:
	block(Vector2(-204.6,-52.),Vector2(-2.,LEVEL+1.05),Vector2(346.,346.7),"quay_wall")
	block(Vector2(-204.7,-52.),Vector2(LEVEL+1.05,LEVEL+1.15),Vector2(345.9,346.8),"court_kerb",true,false)
	block(Vector2(-204.7,-204.),Vector2(-2.,LEVEL+1.05),Vector2(264.,346.),"quay_wall")
	block(Vector2(-204.8,-203.9),Vector2(LEVEL+1.05,LEVEL+1.15),Vector2(264.,346.8),"court_kerb",true,false)
	# Its inner face goes straight down, for boats to lie against.
	block(Vector2(-200.6,-52.),Vector2(-11.,LEVEL-.6),Vector2(342.,346.),"quay_wall",false,false)
	block(Vector2(-204.,-200.),Vector2(-11.,LEVEL-.6),Vector2(264.,346.),"quay_wall",false,false)
	block(Vector2(-209.,-195.),Vector2(-11.,LEVEL-.6),Vector2(251.,264.),"quay_wall",false,false)
	var h: Rect2 = MOLE[2]
	_rail(Vector2(h.position.x+.2,h.position.y+.2),Vector2(h.end.x-.2,h.position.y+.2))
	_rail(Vector2(h.position.x+.2,h.position.y+.2),Vector2(h.position.x+.2,h.end.y-.2))
	_rail(Vector2(h.end.x-.2,h.position.y+.2),Vector2(h.end.x-.2,h.end.y-.2))
	_rail(Vector2(h.position.x+.2,h.end.y-.2),Vector2(-204.8,h.end.y-.2))
	_rail(Vector2(-199.8,h.end.y-.2),Vector2(h.end.x-.2,h.end.y-.2))
	_q("quay_lamp_house",LIGHT,0,true)
	_bench(-207.4,257.,1)
	_bench(-197.,254.,3)
	for k in 5: _bench(-74.-30.*k,345.3,2)
	for k in 3: _bench(-203.2,330.-22.*k,1)
	for k in 5: lamp_post(-60.-30.*k,345.6)
	for k in 3: lamp_post(-203.6,320.-22.*k)

# From the promenade's end a terrace over the sand, then boards along the foot of the dunes to the huts.
func _beach() -> void:
	var t := TERRACE
	block(Vector2(t.position.x,t.end.x),Vector2(LEVEL-.14,LEVEL),Vector2(t.position.y,t.end.y),"quay_board",false,false)
	block(Vector2(t.position.x+.1,t.end.x-.1),Vector2(LEVEL-.44,LEVEL-.14),Vector2(t.position.y+.1,t.end.y),"quay_pile",false,false)
	floors.append(t)
	slopes.append(Slope.new(t,false,Vector2(0.,LEVEL),Vector2(1.,LEVEL)))
	for i in 5:
		for k in 5: block(Vector2(t.position.x+.3+6.7*i,t.position.x+.55+6.7*i),Vector2(-6.,LEVEL-.44),Vector2(t.position.y+.3+5.4*k,t.position.y+.55+5.4*k),"quay_pile",true,false)
	# Down to the sand by steps on the side of the sea, and by a ramp on to the boards.
	var foot := strand(Vector2(t.position.x-5.6,46.))-.05
	var n := roundi((LEVEL-foot)/.155)
	var deep := .34
	for k in n: block(Vector2(t.position.x-deep*(k+1),t.position.x-deep*k),Vector2(LEVEL-.155*(k+1)-.09,LEVEL-.155*(k+1)),Vector2(42.,50.),"quay_plank",false,false)
	slopes.append(Slope.new(Rect2(t.position.x-deep*n,42.,deep*n,8.),false,Vector2(t.position.x,LEVEL),Vector2(t.position.x-deep*n,LEVEL-.155*n),n))
	var b := BOARDWALK
	slopes.append(Slope.new(Rect2(b.position.x,b.end.y,b.size.x,t.position.y-b.end.y),true,Vector2(t.position.y,LEVEL),Vector2(b.end.y,SHELF+.10)))
	slopes.append(Slope.new(b,true,Vector2(0.,SHELF+.10),Vector2(1.,SHELF+.10)))
	block(Vector2(b.position.x,b.end.x),Vector2(SHELF-.10,SHELF+.10),Vector2(b.position.y,b.end.y),"quay_deck",false,false)
	_rail(Vector2(t.position.x+.2,WALK.position.y),Vector2(t.position.x+.2,50.2))
	_rail(Vector2(t.position.x+.2,41.8),Vector2(t.position.x+.2,t.position.y+.2))
	_rail(Vector2(t.position.x+.2,t.position.y+.2),Vector2(b.position.x-.2,t.position.y+.2))
	_rail(Vector2(b.end.x+.2,t.position.y+.2),Vector2(t.end.x-.2,t.position.y+.2))
	_rail(Vector2(t.end.x-.2,t.position.y+.2),Vector2(t.end.x-.2,WALK.position.y))
	var rng := RandomNumberGenerator.new()
	rng.seed = 47
	_q("quay_kiosk",Vector3(8.4,LEVEL,54.6),3,true)
	shelters.append(AABB(Vector3(6.4,LEVEL,52.2),Vector3(4.2,2.6,4.8)))
	for at: Vector2 in [Vector2(2.4,55.6),Vector2(2.6,50.),Vector2(-3.6,54.),Vector2(-9.6,56.)]: _seats(at.x,at.y,rng)
	_q("quay_boards",Vector3(-2.4,LEVEL,37.6),0)
	_q("quay_boards",Vector3(-6.4,LEVEL,37.6),0)
	_q("quay_shower",Vector3(1.8,LEVEL,38.4))
	for z: float in [40.,54.]: _bench(-14.2,z,3)
	_bin(3.8,42.)
	_totem(Vector3(10.6,LEVEL,45.4),3,"bathing")
	# The huts, each open on the sea, and what people have carried down from them.
	for k in 13: _sit("quay_hut",Vector2(10.4,24.-7.6*k),-PI*.5,.13)
	for row: Array in [[-14.,20.],[-18.,11.],[-13.4,1.],[-19.4,-9.],[-15.,-21.],[-20.6,-33.],[-14.4,-46.],[-19.,-58.]]:
		var at := Vector2(row[0],row[1])
		_sit("quay_parasol",at,0.,-.06)
		shelters.append(AABB(Vector3(at.x-1.3,strand(at)-.3,at.y-1.3),Vector3(2.6,2.6,2.6)))
		_sit("quay_lounger",at+Vector2(.6,1.2),-PI*.5+rng.randf_range(-.12,.12))
		_sit("quay_lounger",at+Vector2(.5,-1.3),-PI*.5+rng.randf_range(-.12,.12))
	for row: Array in [[-24.,26.,.2],[-9.,14.,-.2],[-26.,3.,.1],[-8.,-14.,.3],[-27.,-19.,-.2],[-9.4,-38.,0.],[-25.4,-48.,.2]]:
		var at := Vector2(row[0],row[1])
		_sit("quay_windbreak",at+Vector2(1.6,0.),-PI*.5+row[2])
		_sit("quay_towel",at,-PI*.5+row[2])
		_sit("quay_deckchair",at+Vector2(-.1,1.35),-PI*.5+row[2])
	_sit("quay_guard",Vector2(-33.,-4.),-PI*.5)
	_sit("quay_volley",Vector2(-18.,-76.),PI*.5)
	_sit("quay_kayak",Vector2(-37.,28.),.5)
	_sit("quay_kayak",Vector2(-36.,31.6),.3)
	_sit("quay_dinghy",Vector2(-42.,20.),-PI*.5+.2,.10)

# One of its models on the sand, which it stands `up` clear of.
func _sit(id: String, at: Vector2, yaw := 0., up := 0.) -> void:
	set_(id,Vector3(at.x,strand(at)+up,at.y),yaw,id=="quay_hut")

# THE GROUND

## The beach's own height: level by the huts, then steadily down and under, with dunes behind.
func strand(p: Vector2) -> float:
	var down := clampf((TOP-p.x)/(TOP-TIDE),0.,1.6)
	var y := SHELF-lerpf(0.,SHELF-Crescent.WATER+.1,.62*down+.38*down*down)
	y += .05*noise.get_noise_2d(p.x*5.,p.y*5.)*smoothstep(0.,.1,down)
	var back := smoothstep(13.,25.,p.x)*(1.-smoothstep(31.,46.,p.x))
	return y+back*(1.5+2.2*noise.get_noise_2d(p.x*1.4+60.,p.y*1.4))

# How far the ground is the beach's.
func _beach_at(p: Vector2) -> float:
	return smoothstep(BEACH.x-34.,BEACH.x,p.y)*(1.-smoothstep(BEACH.y+1.,BEACH.y+5.,p.y))*(1.-smoothstep(34.,50.,p.x))*smoothstep(SAND.position.x-30.,SAND.position.x,p.x)

func land(p: Vector2) -> float:
	var y := super(p)
	var k := _beach_at(p)
	if k>0.: y = lerpf(y,maxf(strand(p),-10.)-.14,k)
	# The wall stands in water deep enough for the ferry, and so do the steps let into it.
	if p.y>BEACH.y+1. and p.x<(-34. if absf(p.y-STEPS.get_center().y)<22. else -49.): y = minf(y,lerpf(-10.,y,smoothstep(WALK.end.y+22.,WALK.end.y+80.,p.y)))
	# Rock heaped against the mole's seaward side.
	var out := INF
	if p.x<-44.: out = minf(out,absf(p.y-349.5)-1.5 if p.x>-207.5 else Vector2(p.x+207.5,p.y-349.5).length()-1.5)
	if p.y>250.: out = minf(out,absf(p.x+207.5)-1.5 if p.y<349.5 else INF)
	if out<18.: y = maxf(y,-1.2-maxf(out,0.)/1.35)
	return y

func out_of(p: Vector2) -> float:
	# Nothing is banked up under the pier or the mole, or against the sea wall.
	var best := 1e9
	for r in hard:
		if r==PIER or r in MOLE: continue
		best = minf(best,p.distance_to(p.clamp(r.position,r.end)))
	return best if p.x>WALK.position.x or p.y<WALK.position.y else maxf(best,34.)

func wooded(p: Vector2) -> bool:
	return super(p) and _beach_at(p)<=0. and p.x>-40.

func _slope(p: Vector2) -> Slope:
	for s in slopes: if s.on.has_point(p): return s
	return null

func built(p: Vector2) -> bool:
	return super(p) and not STEPS.has_point(p) and _slope(p)==null

func height(x: float, z: float) -> float:
	var p := Vector2(x,z)
	var s := _slope(p)
	if s!=null: return s.at(p)
	if p.x>=FLIGHT.x: return super(x,z)
	if paved(p) and not STEPS.has_point(p): return LEVEL
	var y := ground(p)
	if not SAND.has_point(p): return y
	return maxf(y,strand(p) if sand==null else sand.at(p))

## Her body goes down a stair as if it were a ramp.
func support(x: float, z: float) -> float:
	var p := Vector2(x,z)
	var s := _slope(p)
	if s==null: return super(x,z)
	return height(x,z) if s==null or s.steps<13 and s.steps>2 else s.at(p,true)

func vehicles() -> Array:
	return ["lm"]

# WHAT ITS SCREENS SAY

func tell(show_: String, campus: Campus) -> Variant:
	return Boards.tell(self,show_,campus)

func paint(show_: String, s: Sheet, told: Variant) -> void:
	Boards.paint(self,show_,s,told)

func _dress(campus: Campus, node: Node3D, out: RefCounted) -> void:
	Dress.dress(self,campus,node,out)
