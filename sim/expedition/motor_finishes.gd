class_name MotorFinishes
extends RefCounted

# What the cars and the minibus are made of (Finishes) and their models, from model_sources/campus/motor_props.py and,
# for those of the towns' streets, street_props.py.

const OWN := {
	# Enamel under lacquer. The dust that shows low down is its `bare`.
	"motor_paint": {"map": "paint", "tint": "5f8f8a", "gloss": .30, "swing": .5, "drift": .01, "vary": 0., "relief": .4, "coat": 1., "coat_rough": .035, "bare": ["93897a",.55], "rubbed": .55},
	# The other colours, laid over motor_paint.
	"motor_paint_b": {"map": "paint", "tint": "b9643a", "gloss": .30, "swing": .5, "drift": .01, "vary": 0., "relief": .4, "coat": 1., "coat_rough": .035, "bare": ["93897a",.55], "rubbed": .55},
	"motor_paint_c": {"map": "paint", "tint": "d8d4c8", "gloss": .30, "swing": .5, "drift": .01, "vary": 0., "relief": .4, "coat": 1., "coat_rough": .035, "bare": ["93897a",.55], "rubbed": .55},
	"motor_paint_d": {"map": "paint", "tint": "3d5a73", "gloss": .30, "swing": .5, "drift": .01, "vary": 0., "relief": .4, "coat": 1., "coat_rough": .035, "bare": ["93897a",.55], "rubbed": .55},
	# Those of the towns' streets, as the town paints them (ACCENTS in town_near.gdshaderinc).
	"motor_street_0": {"map": "paint", "tint": "305d50", "gloss": .30, "swing": .5, "drift": .01, "vary": 0., "relief": .4, "coat": 1., "coat_rough": .035, "bare": ["93897a",.55], "rubbed": .55},
	"motor_street_1": {"map": "paint", "tint": "2f4567", "gloss": .30, "swing": .5, "drift": .01, "vary": 0., "relief": .4, "coat": 1., "coat_rough": .035, "bare": ["93897a",.55], "rubbed": .55},
	"motor_street_2": {"map": "paint", "tint": "7e342f", "gloss": .30, "swing": .5, "drift": .01, "vary": 0., "relief": .4, "coat": 1., "coat_rough": .035, "bare": ["93897a",.55], "rubbed": .55},
	"motor_street_3": {"map": "paint", "tint": "3c7376", "gloss": .30, "swing": .5, "drift": .01, "vary": 0., "relief": .4, "coat": 1., "coat_rough": .035, "bare": ["93897a",.55], "rubbed": .55},
	"motor_street_4": {"map": "paint", "tint": "383a3d", "gloss": .30, "swing": .5, "drift": .01, "vary": 0., "relief": .4, "coat": 1., "coat_rough": .035, "bare": ["93897a",.55], "rubbed": .55},
	"motor_street_5": {"map": "paint", "tint": "9b7138", "gloss": .30, "swing": .5, "drift": .01, "vary": 0., "relief": .4, "coat": 1., "coat_rough": .035, "bare": ["93897a",.55], "rubbed": .55},
	"motor_street_6": {"map": "paint", "tint": "738476", "gloss": .30, "swing": .5, "drift": .01, "vary": 0., "relief": .4, "coat": 1., "coat_rough": .035, "bare": ["93897a",.55], "rubbed": .55},
	"motor_street_7": {"map": "paint", "tint": "73513b", "gloss": .30, "swing": .5, "drift": .01, "vary": 0., "relief": .4, "coat": 1., "coat_rough": .035, "bare": ["93897a",.55], "rubbed": .55},
	"motor_street_8": {"map": "paint", "tint": "616f7e", "gloss": .30, "swing": .5, "drift": .01, "vary": 0., "relief": .4, "coat": 1., "coat_rough": .035, "bare": ["93897a",.55], "rubbed": .55},
	"motor_street_9": {"map": "paint", "tint": "9e5238", "gloss": .30, "swing": .5, "drift": .01, "vary": 0., "relief": .4, "coat": 1., "coat_rough": .035, "bare": ["93897a",.55], "rubbed": .55},
	# Black, matt or where it is `bare` like glass: the shut lines, and what surrounds the panes.
	"motor_trim": {"map": "motor_plain", "tile": .2, "tint": "212428", "gloss": .62, "swing": 0., "drift": 0., "vary": .02, "bare": ["16181b",1.], "rubbed": .09},
	"motor_plate": {"map": "motor_plate_a", "tile": .6, "depth": 1., "tint": "d5d2c8", "gloss": .35, "vary": 0.},
	"motor_plate_b": {"map": "motor_plate_b", "tile": .6, "depth": 1., "tint": "d5d2c8", "gloss": .35, "vary": 0.},
	"motor_plate_c": {"map": "motor_plate_c", "tile": .6, "depth": 1., "tint": "d5d2c8", "gloss": .35, "vary": 0.},
	"motor_plate_d": {"map": "motor_plate_d", "tile": .6, "depth": 1., "tint": "d5d2c8", "gloss": .35, "vary": 0.},
	"motor_plate_coach": {"map": "motor_plate_coach", "tile": .6, "depth": 1., "tint": "d5d2c8", "gloss": .35, "vary": 0.},
	"motor_rim": {"map": "paint", "tint": "969b9d", "gloss": .34, "swing": .5, "vary": 0., "coat": .6, "coat_rough": .12},
	"motor_tyre": {"map": "motor_tread", "tile": .5, "depth": 1., "tint": "37393c", "gloss": .86, "spec": .25, "vary": 0.},
	"motor_glass": {"map": "paint", "tint": "14181c", "gloss": .05, "swing": .1, "relief": 0., "depth": 0., "spec": .9, "vary": 0., "coat": 1., "coat_rough": .03},
	"motor_pane": {"shader": "window", "tint": "8fa3a4", "veil": .10, "haze": .05},
	"motor_pane_red": {"shader": "window", "tint": "b0201a", "veil": .30, "haze": .10},
	"motor_head": {"map": "paint", "tint": "d9dbd8", "gloss": .08, "relief": 0., "coat": 1.},
	"motor_tail": {"map": "paint", "tint": "8c1c16", "gloss": .12, "relief": 0., "coat": 1.},
	"motor_blink_l": {"map": "paint", "tint": "b8702a", "gloss": .12, "relief": 0., "coat": 1.},
	"motor_blink_r": {"map": "paint", "tint": "b8702a", "gloss": .12, "relief": 0., "coat": 1.},
	# Lamps that are on, laid over the four above, and the minibus's strips of light.
	"motor_head_lit": {"light": Color(5.,4.7,4.1)},
	"motor_tail_lit": {"light": Color(1.1,.05,.03)},
	"motor_stop_lit": {"light": Color(4.2,.16,.09)},
	"motor_blink_lit": {"light": Color(4.,1.5,.12)},
	"motor_lamp_lit": {"light": Color(1.7,1.5,1.2)},
	# The minibus: white above, slate below, a line between.
	"motor_coach": {"map": "paint", "tint": "cfccc4", "gloss": .32, "swing": .5, "drift": .01, "vary": 0., "relief": .4, "coat": 1., "coat_rough": .04, "bare": ["93897a",.55], "rubbed": .55},
	"motor_coach_low": {"map": "paint", "tint": "35505c", "gloss": .34, "swing": .5, "drift": .01, "vary": 0., "relief": .4, "coat": 1., "coat_rough": .05, "bare": ["93897a",.55], "rubbed": .55},
	"motor_coach_line": {"map": "paint", "tint": "bf5a24", "gloss": .34, "swing": .5, "vary": 0., "relief": .4, "coat": 1., "coat_rough": .05},
	"motor_yellow": {"dry": true, "map": "paint", "tint": "c89a2c", "gloss": .42, "bare": ["a9884a",.4], "rubbed": .30},
	# Inside.
	"motor_tweed": {"dry": true, "map": "motor_tweed", "tile": .2, "tint": "a0978a", "gloss": .95, "spec": .2, "depth": .9, "relief": 1.4},
	"motor_moquette": {"dry": true, "map": "motor_tweed", "tile": .2, "tint": "4d7079", "gloss": .95, "spec": .2, "depth": .9, "relief": 1.4},
	"motor_hide": {"dry": true, "map": "vinyl", "tile": .45, "tint": "566069", "gloss": .56, "relief": .7, "bare": ["78818a",.25]},
	"motor_pipe": {"dry": true, "map": "cloth", "tile": .1, "tint": "a85e31", "gloss": .8, "spec": .25},
	"motor_soft": {"dry": true, "map": "vinyl", "tile": .30, "tint": "474d53", "gloss": .74, "relief": .7, "spec": .3},
	"motor_panel": {"dry": true, "map": "vinyl", "tile": .16, "tint": "928e85", "gloss": .66, "relief": .35, "depth": .5, "spec": .35},
	"motor_oak": {"dry": true, "map": "wood", "tint": "ab825c", "gloss": .46, "vary": .02},
	"motor_liner": {"dry": true, "map": "cloth", "tile": .12, "tint": "c4c0b6", "gloss": .97, "spec": .15, "depth": .5, "relief": .5},
	"motor_carpet": {"dry": true, "map": "carpet", "tile": .6, "tint": "5c6165", "gloss": .98, "spec": .15},
	"motor_mat": {"dry": true, "map": "rubber", "tile": .25, "tint": "3a3c3f", "gloss": .74, "relief": .3, "spec": .3, "bare": ["55544f",1.6], "rubbed": .48},
	"motor_grille": {"dry": true, "map": "acoustic", "tile": .10, "tint": "33373b", "gloss": .55},
	"motor_steel": {"dry": true, "map": "brushed", "tint": "a5adb1", "gloss": .30, "metal": 1., "bare": ["77797a",1.4], "rubbed": .52},
	"motor_belt": {"dry": true, "map": "cloth", "tile": .06, "tint": "3a3e43", "gloss": .72, "spec": .3},
	"motor_red": {"dry": true, "map": "paint", "tint": "a02c22", "gloss": .35},
	"motor_dark": {"dry": true, "map": "motor_plain", "tile": .2, "tint": "16181a", "gloss": .95, "swing": 0., "spec": .1, "vary": 0.},
	"motor_floor": {"dry": true, "map": "car_fleck", "tile": .5, "tint": "7a7e80", "gloss": .50, "depth": 1.},
	"motor_go": {"dry": true, "map": "paint", "tint": "2f8a57", "gloss": .4},
	"motor_lamp": {"dry": true, "map": "paint", "tint": "d9d4c6", "gloss": .4},
	"motor_blanket": {"dry": true, "map": "motor_tweed", "tile": .3, "tint": "8a4a36", "gloss": .98, "spec": .1},
	"motor_umbrella": {"dry": true, "map": "cloth", "tile": .08, "tint": "27475a", "gloss": .7, "spec": .3},
}

const MODELS := ["motor_body","motor_cabin","motor_panes","motor_shade","motor_door","motor_door_pane","motor_wheel","motor_helm",
	"coach_body","coach_cabin","coach_panes","coach_shade","coach_leaf","coach_leaf_pane","coach_wheel","coach_helm",
	"hatch_body","hatch_cabin","hatch_panes","hatch_shade","hatch_door","hatch_door_pane","hatch_wheel",
	"city_body","city_cabin","city_panes","city_shade","city_wheel","van_body","van_cabin","van_panes","van_shade","van_wheel"]
