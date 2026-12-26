class_name TownSights
extends TownKit

# The museum of spaceflight with its garden of rockets, and the yards where crews practise. Their near models are model_sources/campus/town_sights.py.

const MODELS := {
	"museum": ["_museum",[],CURTAIN,180.,310.],
	"hall_side": ["_hall_side",[],GLASS,100.,2.],
	"hall_end": ["_hall_end",[],GLASS,62.,2.],
	"hall_roof": ["_hall_roof",[],GLASS,102.,66.],
	"hall_hung": ["_hall_hung",[],PLAIN,30.,20.],
	"stage_one": ["_stage_one",[],PLAIN,14.,42.],
	"stage_two": ["_stage_two",[],PLAIN,12.,26.],
	"stage_three": ["_stage_three",[],PLAIN,10.,20.],
	"engine": ["_engine",[],PLAIN,7.,7.],
	"capsules": ["_capsules",[],PLAIN,12.,6.],
	"globe": ["_globe",[],PLAIN,8.,8.],
	"lander": ["_lander",[],PLAIN,10.,10.],
	"moon_car": ["_moon_car",[],PLAIN,3.,4.],
	"suits": ["_suits",[],PLAIN,8.,2.],
	"missions": ["_missions",[],PLAIN,15.,2.],
	"hall_cafe": ["_hall_cafe",[],PLAIN,18.,18.],
	"hall_seat": ["_hall_seat",[],PLAIN,5.,2.],
	"garden_bed": ["_garden_bed",[],PLAIN,16.,7.],
	"rocket_v2": ["_rocket",["v2"],PLAIN,7.,8.],
	"rocket_redstone": ["_rocket",["redstone"],PLAIN,8.,9.],
	"rocket_vostok": ["_rocket",["vostok"],PLAIN,16.,17.],
	"rocket_titan": ["_rocket",["titan"],PLAIN,9.,10.],
	"rocket_soyuz": ["_rocket",["soyuz"],PLAIN,16.,17.],
	"rocket_ariane": ["_rocket",["ariane"],PLAIN,18.,19.],
	"rocket_falcon": ["_rocket",["falcon"],PLAIN,10.,11.],
	"rocket_saturn": ["_rocket",["saturn"],PLAIN,24.,25.],
	"rocket_shuttle": ["_shuttle",[],PLAIN,28.,29.],
	"moon": ["_moon",[],METAL,320.,420.],
	"mars": ["_mars",[],METAL,320.,420.],
}
## What stands beside a building as a building of its own: [which, where from the middle of its front (x, z), turned by, degrees].
## The way in between the halls runs on through the garden to the largest of the rockets, which grow taller on the way.
const BESIDE := {"museum": [
	["hall_end",Vector2(-48.,-20.),0.],["hall_end",Vector2(-48.,-120.),180.],["hall_side",Vector2(-80.,-70.),-90.],["hall_side",Vector2(-16.,-70.),90.],["hall_roof",Vector2(-15.2,-70.),90.],["hall_hung",Vector2(-59.,-18.4),0.],
	["stage_one",Vector2(-66.,-26.),0.],["stage_two",Vector2(-66.,-71.),0.],["stage_three",Vector2(-66.,-98.5),0.],
	["engine",Vector2(-39.,-35.),-90.],["capsules",Vector2(-39.,-49.),-90.],["globe",Vector2(-39.,-63.),-90.],["missions",Vector2(-18.4,-46.),-90.],["suits",Vector2(-19.4,-65.),-90.],
	["lander",Vector2(-35.,-81.),-90.],["moon_car",Vector2(-23.,-81.),-90.],["hall_cafe",Vector2(-38.,-106.),-90.],
	["hall_seat",Vector2(-41.,-42.),-90.],["hall_seat",Vector2(-41.,-56.),-90.],["hall_seat",Vector2(-41.,-71.),-90.],["hall_seat",Vector2(-41.,-92.),-90.],
	["rocket_v2",Vector2(-16.,-144.),90.],["rocket_redstone",Vector2(16.,-144.),-90.],["rocket_vostok",Vector2(-19.,-172.),90.],["rocket_titan",Vector2(18.,-170.),-90.],["rocket_soyuz",Vector2(-22.,-208.),90.],
	["rocket_ariane",Vector2(22.,-206.),-90.],["rocket_falcon",Vector2(-30.,-246.),90.],["rocket_shuttle",Vector2(28.,-250.),-90.],["rocket_saturn",Vector2(0.,-264.),0.],
	["garden_bed",Vector2(-9.,-157.),90.],["garden_bed",Vector2(9.,-157.),-90.],["garden_bed",Vector2(-9.,-190.),90.],["garden_bed",Vector2(9.,-190.),-90.],["garden_bed",Vector2(-12.,-228.),90.],["garden_bed",Vector2(12.,-228.),-90.],
	["garden_bed",Vector2(-66.,-9.),0.],["garden_bed",Vector2(-30.,-9.),0.]]}

## The rockets as they stood, m, which town_sights_craft.py reads as well: "half" of the slab one stands on, how high its foot is held, and of its
## "hull" and what is "round" it rows of [foot, radius, top, radius, paint, more that its quarters take by turns, or the sectors of "by45" or
## "by22", "ribs"], from photographs that model_sources/campus/AGENTS.md names. Of a booster: how many, the first one's bearing, how far out, how far
## it leans in and its rows; of "fins": how many, the first one's bearing, how thick, their paints, their outline from the middle out and up, and
## what paint the near model has up to which height. "far" is what it is from far off: [radius, foot, top].
const CRAFT := {
	"v2": {"half": 3.0, "lift": 1.55,
		"hull": [[0.30,0.42,0.62,0.52,"3b434b"],[0.62,0.52,1.63,0.66,"3b434b"],[1.63,0.66,2.67,0.752,"dcdad4"],[2.67,0.752,4.53,0.819,"3b434b","dcdad4"],[4.53,0.819,5.60,0.8255,"3b434b","dcdad4"],[5.60,0.8255,7.74,0.823,"3b434b","dcdad4"],
			[7.74,0.823,9.20,0.775,"dcdad4","3b434b"],[9.20,0.775,10.60,0.655,"dcdad4","3b434b"],[10.60,0.655,12.10,0.434,"dcdad4","3b434b"],[12.10,0.434,13.00,0.27,"3f4347"],[13.00,0.27,13.70,0.11,"3f4347"],[13.70,0.11,14.03,0.0,"3f4347"]],
		"fins": [[4,0,0.14,["3b434b"],[[0.50,0.40],[1.20,0.0],[1.78,0.0],[1.78,1.75],[0.80,4.05]],[[1.63,"3b434b"],[2.67,"dcdad4"],[9.0,"3b434b"]]]],
		"far": [[0.8,0.0,10.5],[0.45,10.5,14.0]]},
	"redstone": {"half": 3.2, "lift": 1.55,
		"hull": [[0.35,0.80,0.80,0.89,"2a2c2f"],[0.80,0.89,1.75,0.89,"dcdad4","2a2c2f"],[1.75,0.89,3.10,0.89,"2a2c2f","dcdad4"],[3.10,0.89,9.40,0.89,"dcdad4"],[9.40,0.89,9.65,0.89,"2a2c2f"],[9.65,0.89,14.40,0.89,"dcdad4"],
			[14.40,0.89,14.85,0.89,"dcdad4","2a2c2f","by22"],[14.85,0.89,17.50,0.89,"2a2c2f","dcdad4","by22"],[17.50,0.89,17.95,0.89,"dcdad4","2a2c2f","by22"],[17.95,0.89,18.00,0.945,"4a2f28"],
			[18.00,0.945,18.70,0.72,"2b2e36"],[18.70,0.72,19.55,0.41,"2b2e36"],[19.55,0.41,20.25,0.41,"2b2e36"],[20.25,0.41,20.95,0.26,"2b2e36"]],
		"tower": [[20.95,0.36,23.30,0.17,"b5482c"],[23.30,0.19,24.85,0.19,"b5482c"],[24.85,0.09,25.41,0.0,"b5482c"]],
		"fins": [[4,45,0.12,["2a2c2f","dcdad4"],[[0.88,0.35],[1.98,0.12],[1.98,1.15],[0.88,2.60]],[[1.35,"dcdad4","2a2c2f"],[9.0,"2a2c2f","dcdad4"]]]],
		"far": [[0.89,0.0,18.6],[0.3,18.6,25.4]]},
	"vostok": {"half": 7.4, "lift": 2.3,
		"hull": [[1.00,1.03,13.00,1.03,"8b8e8c"],[13.00,1.03,19.00,1.475,"8b8e8c"],[19.00,1.475,20.40,1.475,"8b8e8c"],[20.40,1.475,27.50,1.30,"8b8e8c"],[28.60,1.28,31.20,1.28,"82868a"],
			[31.20,1.29,35.40,1.29,"7d8284"],[35.40,1.29,36.60,1.06,"7d8284"],[36.60,1.06,37.60,0.66,"7d8284"],[37.60,0.66,38.20,0.25,"7d8284"],[38.20,0.25,38.36,0.0,"7d8284"]],
		"truss": [27.50,1.24,28.60,1.22],
		"round": [[4,45,3.80,6.4,[[1.00,1.34,3.60,1.34,"7f8283"],[3.60,1.34,8.60,1.05,"8b8e8c"],[8.60,1.05,13.00,0.80,"8b8e8c"],[13.00,0.80,18.60,0.34,"8b8e8c"],[18.60,0.34,19.40,0.08,"8d9193"]]]],
		"far": [[2.6,0.0,10.0],[1.9,10.0,19.5],[1.35,19.5,36.0],[0.7,36.0,38.3]]},
	"titan": {"half": 3.6, "lift": 2.0,
		"hull": [[1.30,1.525,2.70,1.525,"dcdad4"],[2.70,1.525,4.30,1.525,"dcdad4"],[4.30,1.525,7.80,1.525,"dcdad4","2a2c2f","by45"],[7.80,1.525,9.20,1.525,"2a2c2f"],[9.20,1.525,12.30,1.525,"dcdad4"],[12.30,1.525,18.40,1.525,"a4a7a5"],[18.40,1.525,19.00,1.525,"c4c5c1"],
			[19.00,1.525,19.80,1.525,"2a2c2f","c4c5c1","by45"],[19.80,1.525,21.80,1.525,"dcdad4","2a2c2f","by45"],[21.80,1.525,22.05,1.525,"2a2c2f"],[22.05,1.525,27.00,1.525,"a4a7a5"],[27.00,1.525,27.40,1.525,"a89680"],
			[27.40,1.525,29.80,1.145,"dcdad4"],[29.80,1.145,31.90,0.49,"2b2e34"],[31.90,0.49,32.90,0.49,"2b2e34"],[32.90,0.49,33.20,0.30,"2b2e34"]],
		"far": [[1.45,0.0,28.0],[0.8,28.0,33.0]]},
	"soyuz": {"half": 7.4, "lift": 2.3,
		"hull": [[1.00,1.03,13.00,1.03,"74756b"],[13.00,1.03,19.00,1.475,"74756b"],[19.00,1.475,20.40,1.475,"74756b"],[20.40,1.475,27.80,1.33,"74756b"],[28.90,1.33,30.90,1.33,"c9782b"],[30.90,1.33,35.60,1.33,"67675e"],
			[35.60,1.33,36.40,1.50,"dedcd6"],[36.40,1.50,41.60,1.50,"dedcd6"],[41.60,1.50,43.00,1.16,"dedcd6"],[43.00,1.16,44.20,0.60,"dedcd6"],[44.20,0.42,47.00,0.42,"dedcd6"],[47.00,0.42,47.50,0.27,"dedcd6"],[47.50,0.27,48.90,0.27,"dedcd6"],[48.90,0.27,49.50,0.0,"dedcd6"]],
		"truss": [27.80,1.28,28.90,1.28],
		"round": [[4,45,3.80,6.4,[[1.00,1.34,3.60,1.34,"c9782b"],[3.60,1.34,8.60,1.05,"74756b"],[8.60,1.05,13.00,0.80,"74756b"],[13.00,0.80,18.60,0.34,"74756b"],[18.60,0.34,19.40,0.08,"8d9193"]]]],
		"far": [[2.6,0.0,10.0],[1.9,10.0,19.5],[1.4,19.5,43.0],[0.4,43.0,49.3]]},
	"ariane": {"half": 8.4, "lift": 2.6,
		"hull": [[2.60,2.10,4.00,2.70,"dedcd6"],[4.00,2.70,5.20,2.70,"dedcd6"],[5.20,2.70,25.80,2.70,"a3abb0"],[25.80,2.70,30.50,2.70,"dedcd6"],[30.50,2.70,31.60,2.70,"dedcd6"],[31.60,2.70,34.00,2.70,"b1b9be"],[34.00,2.70,34.60,2.70,"dedcd6"],
			[34.60,2.70,45.60,2.70,"dedcd6"],[45.60,2.70,48.40,2.28,"dedcd6"],[48.40,2.28,50.60,1.55,"dedcd6"],[50.60,1.55,52.00,0.75,"dedcd6"],[52.00,0.75,52.50,0.0,"dedcd6"]],
		"round": [[2,90,4.62,0,[[1.40,1.72,3.40,1.525,"dedcd6"],[3.40,1.525,27.00,1.525,"dedcd6"],[27.00,1.525,29.40,0.95,"dedcd6"],[29.40,0.95,30.90,0.35,"dedcd6"],[30.90,0.35,31.20,0.0,"dedcd6"]]]],
		"far": [[2.7,0.0,48.0],[1.4,48.0,52.4]]},
	"falcon": {"half": 4.4, "lift": 2.2,
		"hull": [[0.95,1.83,1.60,1.83,"3a3c3f"],[1.60,1.83,9.00,1.83,"aaa8a1"],[9.00,1.83,19.00,1.83,"bdbbb4"],[19.00,1.83,30.00,1.83,"cbc9c2"],[30.00,1.83,41.60,1.83,"d8d5cf"],[41.60,1.83,47.60,1.83,"2a2c2f"],[47.60,1.83,55.40,1.83,"dcd9d2"],[55.40,1.83,57.20,2.60,"dcd9d2"],[57.20,2.60,64.60,2.60,"dcd9d2"],
			[64.60,2.60,67.00,2.10,"dcd9d2"],[67.00,2.10,68.80,1.30,"dcd9d2"],[68.80,1.30,69.70,0.60,"dcd9d2"],[69.70,0.60,70.00,0.0,"dcd9d2"]],
		"far": [[1.8,0.0,56.0],[2.4,56.0,66.5],[1.2,66.5,70.0]]},
	"saturn": {"half": 11.5, "lift": 2.5,
		"hull": [[3.90,5.03,12.40,5.03,"2a2c2f","dcdad4","by45","ribs"],[12.40,5.03,19.40,5.03,"2a2c2f","dcdad4","by45"],[19.40,5.03,26.10,5.03,"dcdad4","ribs"],[26.10,5.03,39.00,5.03,"dcdad4"],[39.00,5.03,42.06,5.03,"2a2c2f","dcdad4","by45","ribs"],[42.06,5.03,48.50,5.03,"2a2c2f","dcdad4","by45","ribs"],[48.50,5.03,49.70,5.03,"2a2c2f","ribs"],
			[49.70,5.03,63.90,5.03,"dcdad4"],[63.90,5.03,66.90,5.03,"c4bfb0","ribs"],[66.90,5.03,69.90,4.135,"2a2c2f","dcdad4","ribs"],[69.90,4.135,72.70,3.30,"2a2c2f","dcdad4","dcdad4","dcdad4","ribs"],[72.70,3.30,75.00,3.30,"dcdad4","ribs"],[75.00,3.30,81.60,3.30,"dcdad4"],[81.60,3.30,82.90,3.30,"dcdad4","ribs"],[82.90,3.30,84.80,3.30,"2a2c2f","ribs"],
			[84.80,3.30,85.70,3.30,"2a2c2f","2a2c2f","2a2c2f","dcdad4"],[85.70,3.30,94.20,1.955,"dcdad4"],[94.20,1.955,98.90,1.955,"c3c5c4"],[98.90,1.955,100.20,1.42,"dcdad4"],[100.20,1.42,101.90,0.42,"dcdad4"]],
		"tower": [[101.90,0.55,105.00,0.36,"dcdad4"],[105.00,0.33,109.50,0.33,"dcdad4"],[109.50,0.33,110.64,0.0,"dcdad4"]],
		"round": [[4,45,4.35,0,[[2.60,1.90,4.10,1.78,"2a2c2f"],[4.10,1.78,10.90,0.20,"2a2c2f","dcdad4","dcdad4","2a2c2f"]]]],
		"fins": [[4,45,0.34,["dcdad4"],[[5.60,3.30],[9.30,2.90],[9.30,5.10],[5.30,9.40]]]],
		"far": [[5.6,2.0,11.0],[5.0,11.0,69.0],[3.3,69.0,89.0],[2.0,89.0,102.0],[0.5,102.0,112.8]]},
}
## The solid boosters and the tank of the winged ship, in the same rows, from model_sources/blender/shuttle.py: its boosters stand ±6.36 m from the tank.
const TANK := [[10.40,0.0,10.75,1.65,"b0722f"],[10.75,1.65,11.60,2.95,"b0722f"],[11.60,2.95,13.20,4.20,"b0722f"],[13.20,4.20,36.92,4.20,"b97a33"],[36.92,4.22,43.80,4.22,"b0722f","ribs"],[43.80,4.20,46.55,4.20,"b97a33"],[46.55,4.20,50.00,3.90,"b97a33"],[50.00,3.90,52.80,3.05,"b97a33"],[52.80,3.05,55.20,1.75,"b97a33"],[55.20,1.75,56.60,0.62,"b97a33"],[56.60,0.62,57.28,0.0,"a0622c"]]
const BOOSTER := [[0.80,2.69,4.34,1.855,"d8d5cf"],[4.34,1.855,37.00,1.855,"d8d5cf"],[37.00,1.855,40.30,1.855,"d8d5cf"],[40.30,1.855,42.24,1.37,"d8d5cf"],[42.24,1.37,44.20,0.80,"d8d5cf"],[44.20,0.80,45.10,0.40,"d8d5cf"],[45.10,0.40,45.46,0.0,"d8d5cf"]]

## Its orbiter, m over the foot of the boosters, out from the tank's middle and across: rows of [height, belly, back, half as wide, shoulder], the
## outline of half a wing (across, up), and that of the fin (out, up).
const ORBITER := [[40.65,6.91,6.93,0.01,6.92],[40.30,6.22,7.48,0.61,6.87],[39.66,5.91,8.01,0.99,7.00],[38.14,5.59,8.67,1.57,7.28],[36.23,5.46,9.35,2.04,7.68],[34.96,5.41,10.15,2.25,8.04],[33.69,5.36,10.87,2.45,8.45],[31.87,5.30,10.99,2.59,8.80],[13.45,4.98,11.11,2.59,8.80],[11.09,5.08,11.34,3.00,8.85],[7.83,5.39,11.72,3.33,8.80]]
const WING := [[2.41,33.82],[4.19,21.50],[7.62,17.80],[11.84,13.32],[11.89,10.03],[2.41,8.35]]
const FIN := [[11.09,14.19],[19.11,6.17],[19.11,3.41],[11.09,7.37]]

## The hall she walks into: half as wide as it is, how high its walls are and its roof at the ridge, and how high the axis of the rocket lies in it.
const HALL := {"half": 32.0, "eaves": 17.0, "ridge": 26.5, "axis": 7.35, "bays": 8, "long": 100.0}
## The rocket in it as rows from the mouths of its engines on, and where it is held.
const LYING := {
	"one": {"hull": [[3.90,5.03,12.40,5.03,"2a2c2f","dcdad4","by45","ribs"],[12.40,5.03,19.40,5.03,"2a2c2f","dcdad4","by45"],[19.40,5.03,26.10,5.03,"dcdad4","ribs"],[26.10,5.03,39.00,5.03,"dcdad4"],[39.00,5.03,42.06,5.03,"2a2c2f","dcdad4","by45","ribs"]], "held": [13.0,37.0], "half": 3.2},
	"two": {"hull": [[2.90,5.03,3.80,5.03,"2a2c2f","dcdad4","by45","ribs"],[3.80,5.03,5.00,5.03,"2a2c2f","ribs"],[5.00,5.03,21.87,5.03,"dcdad4"],[21.87,5.03,24.87,5.03,"c4bfb0","ribs"]], "held": [7.0,20.0], "half": 3.2},
	"three": {"hull": [[2.70,3.30,5.00,3.30,"dcdad4","ribs"],[5.00,3.30,11.60,3.30,"dcdad4"],[11.60,3.30,12.90,3.30,"dcdad4","ribs"],[12.90,3.30,14.80,3.30,"2a2c2f","ribs"],[14.80,3.30,15.70,3.30,"2a2c2f","2a2c2f","2a2c2f","dcdad4"]], "held": [6.0,13.0], "half": 2.2}
}

const GLAZED := Color(.045,.07,.08)
const TIMBERS := Color(.42,.25,.12)
const FOIL := Color(.52,.36,.12)

static func _ink(hex: String) -> Color:
	return Color(hex).srgb_to_linear()

# A round thing by its rows, turned and moved by `to`, in the paints that they say.
static func _skin(s: Shape, to: Transform3D, rows: Array, sides := 16) -> void:
	for row: Array in rows:
		var paints := row.slice(4).filter(func(p: String) -> bool: return p.length()==6)
		var sectors := 8 if "by45" in row else 16 if "by22" in row else 4
		for k in sides:
			var a := TAU*k/sides
			var b := TAU*(k+1)/sides
			var u := Vector3(sin(a),0.,cos(a))
			var v := Vector3(sin(b),0.,cos(b))
			var n: Vector3 = ((u+v).normalized()*(row[2]-row[0])+Vector3.UP*(row[1]-row[3])).normalized()
			s.quad(to*(u*row[1]+Vector3.UP*row[0]),to*(v*row[1]+Vector3.UP*row[0]),to*(v*row[3]+Vector3.UP*row[2]),to*(u*row[3]+Vector3.UP*row[2]),to.basis*n,PLAIN,_ink(paints[(k*sectors/sides)%paints.size()]))

# The end of a round thing, looking along `n`.
static func _disc(s: Shape, c: Vector3, r: float, n: Vector3, tint: Color, sides := 16) -> void:
	var u := n.cross(Vector3.UP if absf(n.y)<.9 else Vector3.RIGHT).normalized()
	var v := n.cross(u)
	for k in sides/2:
		var at := func(i: int) -> Vector3: return c+(u*cos(TAU*i/sides)+v*sin(TAU*i/sides))*r
		s.quad(c,at.call(2*k),at.call(2*k+1),at.call(2*k+2),n,PLAIN,tint)

# A flat outline of up to six corners, seen from both sides.
static func _leaf(s: Shape, p: Array, n: Vector3, tint: Color, under := Color(-1.,0.,0.)) -> void:
	for side: float in [-1.,1.]:
		for i in range(1,p.size()-1,2): s.quad(p[0],p[i],p[i+1],p[mini(i+2,p.size()-1)],n*side,PLAIN,under if side<0. and under.r>=0. else tint)

static func _bearing(degrees: float) -> Vector3:
	return Vector3(sin(deg_to_rad(degrees)),0.,cos(deg_to_rad(degrees)))

# The slab that a rocket stands on, with the panel before it, and the middle of it.
static func _slab(s: Shape, half: float) -> Vector3:
	var z := -1.2-half
	s.box(_v(-half,-1.,z-half,2.*half,1.45,2.*half),PLAIN,CONCRETE,PLAIN,CONCRETE,-1,false)
	s.solids.append(_v(-half,-1.,z-half,2.*half,2.4,2.*half))
	s.solids.append(_v(-.62,-1.,-.60,1.24,2.2,.62))
	return Vector3(0.,0.,z)

static func _rocket(s: Shape, which: String) -> void:
	var row: Dictionary = CRAFT[which]
	var c: Vector3 = _slab(s,row.half)+Vector3.UP*row.lift
	var at := Transform3D(Basis.IDENTITY,c)
	_skin(s,at,row.hull)
	_skin(s,at,row.get("tower",[]),6)
	if row.has("truss"): _skin(s,at,[row.truss+["3a3d40"]],8)
	for ring: Array in row.get("round",[]):
		for k: int in ring[0]:
			var a: float = ring[1]+360.*k/ring[0]
			_skin(s,at*Transform3D(Basis(Vector3.UP,deg_to_rad(a-90.)),_bearing(a)*ring[2])*Transform3D(Basis(Vector3.BACK,deg_to_rad(ring[3])),Vector3.ZERO),ring[4],12)
	for ring: Array in row.get("fins",[]):
		for k: int in ring[0]:
			var out := _bearing(ring[1]+360.*k/ring[0])
			_leaf(s,ring[4].map(func(p: Array) -> Vector3: return c+out*p[0]+Vector3.UP*p[1]),out.cross(Vector3.UP),_ink(ring[3][k%ring[3].size()]))
	# What holds it, and what is under it.
	s.bit(AABB(c-Vector3(row.half*.5,row.lift-.45,row.half*.5),Vector3(row.half,.35,row.half)),DARK*3.)
	var first: Array = row.hull[0]
	s.drum(Vector3(c.x,.5,c.z),first[1]*.6,c.y+first[0]-.5,PLAIN,DARK*2.,first[1]*.5,8,false)
	for far: Array in row.far: s.mass(_v(-far[0]*.88,row.lift+far[1] if far[1]>0. else -1.,c.z-far[0]*.88,far[0]*1.76,(far[2]-far[1]) if far[1]>0. else far[2]+row.lift+1.,far[0]*1.76),0.,METAL if which in ["vostok","titan"] else PLAIN)
	if which=="ariane": for x: float in [-4.62,4.62]: s.mass(_v(x-1.35,-1.,c.z-1.35,2.7,33.,2.7))

const SHUTTLE_HALF := 13.5
const SHUTTLE_LIFT := 1.4
static func _shuttle(s: Shape) -> void:
	var c := _slab(s,SHUTTLE_HALF)+Vector3(0.,SHUTTLE_LIFT,-7.4)
	_skin(s,Transform3D(Basis.IDENTITY,c),TANK)
	for x: float in [-6.36,6.36]: _skin(s,Transform3D(Basis.IDENTITY,c+Vector3(x,0.,0.)),BOOSTER,14)
	var white := _ink("dcd9d2")
	var black := _ink("2a2c2f")
	for i in ORBITER.size()-1:
		var a: Array = ORBITER[i+1]
		var b: Array = ORBITER[i]
		for side: float in [-1.,1.]:
			var ring := func(r: Array) -> Array: return [Vector3(0.,r[0],r[1]),Vector3(side*r[3]*.92,r[0],r[1]),Vector3(side*r[3],r[0],lerpf(r[1],r[4],.25)),Vector3(side*r[3],r[0],r[4]),Vector3(side*r[3]*.72,r[0],lerpf(r[4],r[2],.72)),Vector3(0.,r[0],r[2])]
			var lo: Array = ring.call(a)
			var hi: Array = ring.call(b)
			for k in 5:
				var n: Vector3 = [Vector3.FORWARD,Vector3(side,0.,-.6),Vector3(side,0.,0.),Vector3(side,0.,.8),Vector3(side*.45,0.,1.)][k]
				s.quad(c+lo[k],c+lo[k+1],c+hi[k+1],c+hi[k],(n.normalized()+Vector3.UP*(.5 if i<5 else 0.)).normalized(),PLAIN,black if k<2 or i==0 else white)
	var tail: Array = ORBITER[-1]
	s.quad(c+Vector3(-tail[3],tail[0],tail[1]),c+Vector3(tail[3],tail[0],tail[1]),c+Vector3(tail[3]*.7,tail[0],tail[2]),c+Vector3(-tail[3]*.7,tail[0],tail[2]),Vector3.DOWN,PLAIN,black)
	for side: float in [-1.,1.]:
		_leaf(s,WING.map(func(p: Array) -> Vector3: return c+Vector3(side*p[0],p[1],6.05)),Vector3.BACK,white,black)
		s.drum(c+Vector3(side*2.54,7.02,10.6),1.2,6.,PLAIN,white,1.05,8,false)
		s.drum(c+Vector3(side*2.54,13.02,10.6),1.05,2.3,PLAIN,white,.1,8,false)
		s.drum(c+Vector3(side*1.35,6.3,7.1),1.1,3.,PLAIN,DARK*2.,.5,10,false)
	s.drum(c+Vector3(0.,6.6,9.6),1.1,3.,PLAIN,DARK*2.,.5,10,false)
	_leaf(s,FIN.map(func(p: Array) -> Vector3: return c+Vector3(0.,p[1],p[0])),Vector3.RIGHT,white)
	for x: float in [-6.36,6.36]: s.bit(AABB(c+Vector3(x-2.3,.45-SHUTTLE_LIFT,-2.3),Vector3(4.6,1.75,4.6)),DARK*3.)
	# The tank from far off is of the class that is red where it is narrow.
	for x: float in [-3.7,0.]:
		for z: float in [-3.7,0.]: s.mass(AABB(c+Vector3(x,10.4,z),Vector3(3.7,42.,3.7)),0.,BRICK)
	s.mass(AABB(c+Vector3(-1.4,52.4,-1.4),Vector3(2.8,4.,2.8)),0.,BRICK)
	for x: float in [-6.36,6.36]: s.mass(AABB(c+Vector3(x-1.65,-2.,-1.65),Vector3(3.3,46.,3.3)))
	s.mass(AABB(c+Vector3(-2.5,7.,5.2),Vector3(5.,32.,6.)))
	s.mass(AABB(c+Vector3(-10.5,8.8,5.8),Vector3(21.,7.,.8)))
	s.mass(AABB(c+Vector3(-.2,4.,11.),Vector3(.4,7.,8.)))

# THE HALL

# How high its roof is so far out from the ridge.
static func _vault(u: float) -> float:
	var rise: float = HALL.ridge-HALL.eaves
	var r := (HALL.half*HALL.half+rise*rise)/(2.*rise)
	return HALL.ridge-r+sqrt(r*r-u*u)

# One long wall, 100 m of glass between the feet of the arches, which are of laminated timber. Clear to look through, but for a band under the eaves.
static func _hall_side(s: Shape) -> void:
	var h: float = HALL.eaves
	s.box(_v(-50.,-1.,-.5,100.,1.45,.5),PLAIN,CONCRETE,PLAIN,CONCRETE,-1,false)
	s.solids.append(_v(-50.,-1.,-.5,100.,h+1.,.5))
	for i in 9: s.box(_v(minf(-50.+12.5*i,49.64)-(.18 if i in range(1,8) else 0.),-1.,-1.6,.36,h+.4,1.1),PLAIN,TIMBERS,PLAIN,TIMBERS)
	for y: float in [4.2,8.4,12.6,h-.35]: s.bit(_v(-50.,y,-.42,100.,.35 if y>16. else .16,.3),Color(.10,.11,.115))
	for i in 41: if i%5!=0: s.bit(_v(-50.+2.5*i-.04,.4,-.34,.08,h-.5,.14),Color(.10,.11,.115))
	s.quad(Vector3(-50.,12.7,-.2),Vector3(50.,12.7,-.2),Vector3(50.,h-.3,-.2),Vector3(-50.,h-.3,-.2),Vector3.BACK,GLASS,GLAZED)
	s.mass(_v(-49.,-1.,-1.6,98.,h+1.,1.))

# One end of it under the vault, with the way in.
const END := 30.4
static func _hall_end(s: Shape) -> void:
	for side: float in [-1.,1.]:
		s.box(_v(-END if side<0. else 4.,-1.,-.5,END-4.,1.45,.5),PLAIN,CONCRETE,PLAIN,CONCRETE,-1,false)
		s.solids.append(_v(-END if side<0. else 4.,-1.,-.5,END-4.,18.,.5))
		s.bit(_v(side*4.-.3+side*.3,-1.,-1.2,.6,6.4,1.6),TIMBERS)
		for y: float in [4.2]: s.bit(_v(-END if side<0. else 4.6,y,-.42,END-4.6,.16,.3),Color(.10,.11,.115))
	s.bit(_v(-4.6,5.,-1.2,9.2,.9,1.6),TIMBERS)
	s.hoods.append(_v(-4.6,5.,-1.2,9.2,20.,1.6))
	for y: float in [8.4,12.6,16.8]: s.bit(_v(-END,y,-.42,2.*END,.16,.3),Color(.10,.11,.115))
	for i in 25:
		var x := -30.+2.5*i
		if absf(x)>4.6: s.bit(_v(x-.04,.4,-.34,.08,_vault(x)-.6,.14),Color(.10,.11,.115))
		else: s.bit(_v(x-.04,5.9,-.34,.08,_vault(x)-6.1,.14),Color(.10,.11,.115))
	for i in 24:
		var a := -30.+2.5*i
		s.quad(Vector3(a,12.7,-.2),Vector3(a+2.5,12.7,-.2),Vector3(a+2.5,_vault(a+2.5)-.2,-.2),Vector3(a,_vault(a)-.2,-.2),Vector3.BACK,GLASS,GLAZED)
	s.mass(_v(-29.,-1.,-1.6,58.,HALL.eaves+1.,1.))
	s.mass(_v(-17.,HALL.eaves,-1.6,34.,7.,1.))

# The roof with its arches, and the floor. x runs along the hall here, and its middle is at z = MIDDLE.
const MIDDLE := -32.8
static func _hall_roof(s: Shape) -> void:
	const STEPS := 14
	const OPEN := 2.6
	var zinc := Color(.40,.42,.43)
	for side: float in [-1.,1.]:
		for i in STEPS/2:
			var u0 := lerpf(OPEN,33.6,i/(STEPS*.5))
			var u1 := lerpf(OPEN,33.6,(i+1)/(STEPS*.5))
			var y0 := _vault(u0)
			var y1 := _vault(minf(u1,32.))-(.55 if u1>32. else 0.)
			var n := Vector3(0.,u1-u0,side*(y0-y1)).normalized()
			for lid: Array in [[.35,1.,zinc,51.],[0.,-1.,TIMBERS*1.25,51.]]:
				var up := Vector3.UP*float(lid[0])
				var e: float = lid[3]
				s.quad(Vector3(-e,y0,MIDDLE+side*u0)+up,Vector3(e,y0,MIDDLE+side*u0)+up,Vector3(e,y1,MIDDLE+side*u1)+up,Vector3(-e,y1,MIDDLE+side*u1)+up,n*float(lid[1]),METAL if lid[1]>0. else PLAIN,lid[2])
			for e: float in [-51.,51.]: s.quad(Vector3(e,y0,MIDDLE+side*u0),Vector3(e,y1,MIDDLE+side*u1),Vector3(e,y1+.35,MIDDLE+side*u1),Vector3(e,y0+.35,MIDDLE+side*u0),Vector3(signf(e),0.,0.),PLAIN,zinc)
			# The arches under it.
			if u0<31.:
				for k in 9:
					var x := clampf(-50.+12.5*k,-49.64,49.64)
					var v1 := minf(u1,31.4)
					var w1 := _vault(v1)
					for f: float in [-.18,.18]: s.quad(Vector3(x+f,y0-1.1,MIDDLE+side*u0),Vector3(x+f,w1-1.1,MIDDLE+side*v1),Vector3(x+f,w1,MIDDLE+side*v1),Vector3(x+f,y0,MIDDLE+side*u0),Vector3(signf(f),0.,0.),PLAIN,TIMBERS)
					s.quad(Vector3(x-.18,y0-1.1,MIDDLE+side*u0),Vector3(x+.18,y0-1.1,MIDDLE+side*u0),Vector3(x+.18,w1-1.1,MIDDLE+side*v1),Vector3(x-.18,w1-1.1,MIDDLE+side*v1),-n,PLAIN,TIMBERS)
		s.bit(_v(-51.,_vault(OPEN),MIDDLE+side*OPEN-.15,102.,1.1,.3),zinc)
		s.quad(Vector3(-51.,_vault(33.)-.4,MIDDLE+side*33.6),Vector3(51.,_vault(33.)-.4,MIDDLE+side*33.6),Vector3(51.,_vault(32.)-.2,MIDDLE+side*33.6),Vector3(-51.,_vault(32.)-.2,MIDDLE+side*33.6),Vector3(0.,0.,side),PLAIN,zinc)
	# The light over the way through, open between its bars.
	for k in 9: s.bit(_v(clampf(-50.+12.5*k,-49.64,49.64)-.18,_vault(0.)-1.1,MIDDLE-OPEN,.36,1.1,2.*OPEN),TIMBERS)
	for k in 41: s.bit(_v(-50.+2.5*k-.05,_vault(OPEN)+.95,MIDDLE-OPEN,.10,.12,2.*OPEN),zinc)
	s.quad(Vector3(-50.,-.028,MIDDLE-32.),Vector3(50.,-.028,MIDDLE-32.),Vector3(50.,-.028,MIDDLE+32.),Vector3(-50.,-.028,MIDDLE+32.),Vector3.UP,PLAIN,Color(.42,.38,.32))
	s.hoods.append(_v(-51.,HALL.eaves,MIDDLE-33.6,102.,10.,67.2))
	# Where its power comes in.
	s.box(_v(-1.2,-1.,-.55,2.4,2.9,.5),METAL,Color(.20,.22,.22),PLAIN,Color(.20,.22,.22))
	s.mass(_v(-50.,-1.,MIDDLE-32.,100.,HALL.eaves+1.,64.),HALL.ridge-HALL.eaves,CURTAIN)

# A stage of the moon rocket on its side, its engines toward +z and its head away.
static func _lying(s: Shape, which: String, engines: int, r: float, out: float, long: float) -> void:
	var row: Dictionary = LYING[which]
	var to := Transform3D(Basis(Vector3.RIGHT,-PI*.5),Vector3(0.,HALL.axis,0.))
	_skin(s,to,row.hull,20)
	var top: Array = row.hull[-1]
	var foot: Array = row.hull[0]
	_disc(s,Vector3(0.,HALL.axis,-top[2]),top[3]*.98,Vector3.FORWARD,Color(.20,.21,.20),20)
	_disc(s,Vector3(0.,HALL.axis,-foot[0]),foot[1]*.98,Vector3.BACK,DARK*2.,20)
	for k in engines:
		var a := deg_to_rad(45.+90.*k)
		var c := Vector3(0.,HALL.axis,0.) if k==4 or engines==1 else Vector3(sin(a)*out,HALL.axis+cos(a)*out,0.)
		_skin(s,Transform3D(Basis(Vector3.RIGHT,-PI*.5),c),[[0.,r,long*.35,r*.84,"5c6064"],[long*.35,r*.84,long,r*.30,"5c6064"]],10)
		_skin(s,Transform3D(Basis(Vector3.RIGHT,-PI*.5),c),[[.1,r*.97,.2,r*.2,"33302b"]],10)
	var hull: float = foot[1]
	for z: float in row.held:
		var y: float = HALL.axis-sqrt(hull*hull-row.half*row.half)
		s.box(_v(-row.half,-1.,-z-.7,2.*row.half,1.9,1.4),PLAIN,CONCRETE,PLAIN,CONCRETE,-1,false)
		s.bit(_v(-row.half,.9,-z-.3,2.*row.half,HALL.axis-hull-.8,.6),Color(.20,.23,.26))
		for x: float in [-1.,1.]: s.bit(_v(x*row.half-.35-x*.35,.9,-z-.3,.7,y-.9,.6),Color(.20,.23,.26))
		s.solids.append(_v(-row.half,-1.,-z-.7,2.*row.half,2.9,1.4))
	# She walks under it, but the camera does not go in.
	s.hoods.append(_v(-hull*.7,HALL.axis-hull*.92,-top[2],hull*1.4,hull*1.84,top[2]-foot[0]))

static func _stage_one(s: Shape) -> void:
	_lying(s,"one",5,1.85,4.62,4.2)
	for ring: Array in CRAFT.saturn.fins:
		for k: int in ring[0]:
			var a := deg_to_rad(ring[1]+360.*k/ring[0])
			var out := Vector3(sin(a),cos(a),0.)
			_leaf(s,ring[4].map(func(p: Array) -> Vector3: return Vector3(0.,HALL.axis,-p[1])+out*p[0]),out.cross(Vector3.BACK),_ink("dcdad4"))
	for k in 4:
		var a := deg_to_rad(45.+90.*k)
		_skin(s,Transform3D(Basis(Vector3.RIGHT,-PI*.5),Vector3(sin(a)*4.35,HALL.axis+cos(a)*4.35,0.)),CRAFT.saturn.round[0][4],10)
	for x: float in [-6.75,5.45]: s.solids.append(_v(x,-1.,-6.9,1.3,3.3,4.2))
	s.solids.append(_v(-1.6,-1.,1.4,1.24,2.2,.62))
	s.bit(_v(-1.55,.8,1.52,1.14,.4,.45),Color(.02,.035,.05))
	s.mass(_v(-6.,3.,-42.,12.,9.,42.))

static func _stage_two(s: Shape) -> void:
	_lying(s,"two",5,1.02,2.65,2.9)
	s.mass(_v(-5.,3.,-25.,10.,9.,25.))

static func _stage_three(s: Shape) -> void:
	_lying(s,"three",1,1.02,0.,2.9)
	s.mass(_v(-3.3,4.,-16.,6.6,6.6,16.))

# A low slab with a rail and a panel, and the exhibits on it.
static func _stand(s: Shape, wide: float, deep: float, high := .3, from := -.8) -> void:
	s.box(_v(-wide*.5,-1.,from-deep,wide,1.+high,deep),PLAIN,Color(.30,.28,.25),PLAIN,Color(.42,.39,.34),-1,false)
	s.solids.append(_v(-wide*.5,-1.,from-deep,wide,2.4,deep))

static func _engine(s: Shape) -> void:
	_stand(s,5.6,5.6)
	s.solids.append(_v(-.62,-1.,-.60,1.24,2.2,.62))
	_skin(s,Transform3D(Basis.IDENTITY,Vector3(0.,1.2,-3.6)),[[0.,1.88,1.1,1.62,"4a4138"],[1.1,1.62,2.4,1.16,"8d8a84"],[2.4,1.16,3.4,.50,"8d8a84"],[3.4,.50,4.6,.62,"8d8a84"],[4.6,.62,5.4,.40,"6c7073"]],16)
	s.bit(_v(.7,4.1,-4.4,1.2,1.5,1.6),Color(.30,.31,.32))
	s.mass(_v(-1.7,-1.,-5.2,3.4,7.4,3.4))

static func _capsules(s: Shape) -> void:
	_stand(s,11.,4.6)
	for x: float in [-2.6,2.6]: s.solids.append(_v(x-.62,-1.,-.60,1.24,2.2,.62))
	s.dome(Vector3(-2.6,1.75,-3.1),1.15,1.15,Color(.20,.14,.09),PLAIN,14)
	s.drum(Vector3(-2.6,.75,-3.1),.55,1.,PLAIN,Color(.07,.05,.04),1.15,14,false)
	s.drum(Vector3(2.6,1.0,-3.1),.945,1.5,PLAIN,Color(.045,.05,.06),.41,14,false)
	s.drum(Vector3(2.6,2.5,-3.1),.41,1.3,PLAIN,Color(.045,.05,.06),.27,12,false)
	s.mass(_v(-5.,-1.,-5.,10.,4.,4.))

static func _globe(s: Shape) -> void:
	_stand(s,7.,7.)
	s.solids.append(_v(-.62,-1.,-.60,1.24,2.2,.62))
	var c := Vector3(0.,3.5,-4.3)
	for k in 8:
		var a := -PI*.5+PI*k/8.
		var b := -PI*.5+PI*(k+1)/8.
		s.drum(c+Vector3.UP*2.6*sin(a),2.6*cos(a),2.6*(sin(b)-sin(a)),PLAIN,Color(.30,.295,.28),2.6*cos(b),18,false)
	s.mass(_v(-2.4,-1.,-6.7,4.8,7.,4.8))

# A lunar module on its legs, its porch toward +z. `at` is the ground between its pads.
static func _module(s: Shape, at: Vector3, turn := 0.) -> void:
	var on := Transform3D(Basis(Vector3.UP,turn),at)
	var put := func(box: AABB, tint: Color, of: int) -> void:
		s.box(on*box,of,tint,of,tint,-1,false)
	put.call(_v(-2.1,1.5,-1.0,4.2,1.7,2.),FOIL,METAL)
	put.call(_v(-1.0,1.51,-2.1,2.,1.68,4.2),FOIL,METAL)
	put.call(_v(-1.75,1.505,-1.75,3.5,1.69,3.5),FOIL*.8,METAL)
	put.call(_v(-1.18,3.35,-1.3,2.36,2.5,2.5),Color(.33,.34,.33),PLAIN)
	put.call(_v(-2.,3.6,-.7,4.,1.5,1.5),Color(.30,.31,.30),PLAIN)
	put.call(_v(-.95,3.5,1.1,1.9,1.9,.55),Color(.20,.205,.20),PLAIN)
	put.call(_v(-.95,3.6,-2.,1.9,1.5,.8),DARK*1.4,PLAIN)
	s.drum(at+Vector3(0.,5.8,0.),.42,.7,PLAIN,Color(.33,.34,.33),.42,10,false)
	for k in 4:
		var out := Basis(Vector3.UP,k*PI*.5)*Vector3.BACK
		var a := at+out*2.1+Vector3.UP*3.
		var b := at+out*4.25+Vector3.UP*.2
		for w: Vector3 in [out.cross(Vector3.UP),(b-a).cross(out.cross(Vector3.UP)).normalized()]: for f: float in [-1.,1.]: s.quad(a-w*.09,a+w*.09,b+w*.09,b-w*.09,(b-a).cross(w).normalized()*f,METAL,FOIL)
		s.drum(at+out*4.25,.30,.18,METAL,FOIL,.46,10,false)
		s.solids.append(AABB(at+out*4.0-Vector3(.62,1.,.62),Vector3(1.24,2.7,1.24)))

static func _lander(s: Shape) -> void:
	s.solids.append(_v(-3.4,-1.,-.60,1.24,2.2,.62))
	_module(s,Vector3(0.,.06,-6.))
	s.drum(Vector3(0.,-.5,-6.),5.,.53,PLAIN,Color(.24,.235,.225),5.,20,false)
	s.solids.append(_v(-3.3,-1.,-9.3,6.6,2.4,6.6))
	s.mass(_v(-2.1,-1.,-8.1,4.2,7.6,4.2))

static func _car(s: Shape, on: Transform3D) -> void:
	s.box(on*_v(-.6,.42,-1.55,1.2,.12,3.1),METAL,CONCRETE,METAL,CONCRETE,-1,false)
	for z: float in [-1.15,1.15]: for x: float in [-.92,.92]: s.box(on*_v(x-.11,0.,z-.38,.22,.76,.76),METAL,CONCRETE*1.2,-1,CONCRETE,-1,false)
	for x: float in [-.34,.34]: s.box(on*_v(x-.23,.76,-.36,.46,.55,.5),PLAIN,WHITE*.8,PLAIN,WHITE*.8,-1,false)
	s.box(on*_v(-.5,.54,.85,1.,.3,.6),METAL,FOIL,PLAIN,WHITE,-1,false)

static func _moon_car(s: Shape) -> void:
	_car(s,Transform3D(Basis.IDENTITY,Vector3(0.,.0,-1.9)))
	s.solids.append(_v(-1.15,-1.,-3.65,2.3,2.4,3.5))
	s.mass(_v(-1.,-1.,-2.8,2.,2.2,2.4))

static func _suits(s: Shape) -> void:
	for x: float in [-2.6,0.,2.6]:
		s.box(_v(x-.6,-1.,-1.3,1.2,1.45,1.2),PLAIN,Color(.16,.17,.18),PLAIN,Color(.16,.17,.18),-1,false)
		s.solids.append(_v(x-.6,-1.,-1.3,1.2,3.6,1.2))
		s.drum(Vector3(x,.5,-.7),.24,1.5,PLAIN,[Color(.42,.16,.05),WHITE,WHITE][int((x+2.6)/2.6)],.30,8,false)
		s.drum(Vector3(x,2.,-.7),.17,.32,PLAIN,WHITE,.12,8,false)
		s.bit(_v(x-.6,2.5,-1.3,1.2,.12,1.2),Color(.16,.17,.18))
	s.mass(_v(-3.,-1.,-1.3,6.,3.6,1.2))

static func _missions(s: Shape) -> void:
	s.box(_v(-7.,-1.,-.46,14.,4.4,.36),PLAIN,Color(.055,.085,.11),PLAIN,DARK)
	for i in 8: s.bit(_v(-6.75+1.72*i,1.0,-.10,1.46,1.9,.03),[Color(.42,.16,.05),Color(.08,.17,.28),Color(.36,.27,.10),Color(.10,.22,.18)][i%4])

# Tables by the way out to the garden, and a counter where there is coffee.
static func _hall_cafe(s: Shape) -> void:
	s.box(_v(-3.5,-1.,-14.6,7.,2.05,.8),PLAIN,Color(.09,.16,.15),PLAIN,Color(.42,.39,.34))
	s.box(_v(-3.5,-1.,-17.2,7.,4.,.6),PLAIN,TIMBERS,PLAIN,TIMBERS)
	for at: Vector2 in CAFE:
		s.bit(_v(at.x-.4,.70,at.y-.4,.8,.04,.8),TIMBERS)
		s.solids.append(_v(at.x-.95,-1.,at.y-.45,1.9,1.9,.9))
	s.solids.append(_v(-3.6,-1.,-14.6,7.2,2.4,.8))
	s.mass(_v(-3.5,-1.,-17.2,7.,4.,.6))
const CAFE: Array[Vector2] = [Vector2(-5.6,-2.4),Vector2(0.,-2.4),Vector2(5.6,-2.4),Vector2(-5.6,-7.4),Vector2(0.,-7.4),Vector2(5.6,-7.4)]

static func _hall_seat(s: Shape) -> void:
	s.solids.append(_v(-2.4,-1.,-1.,4.8,1.95,1.))

# What hangs in it, over where nobody can reach, and the board outside that says what there is.
static func _hall_hung(s: Shape) -> void:
	s.box(_v(-.7,-1.,-.42,1.4,3.5,.36),PLAIN,Color(.055,.085,.11),PLAIN,DARK)
	s.drum(Vector3(29.,12.6,-54.),.5,.5,PLAIN,WHITE,1.85,14,false)
	# The first of all beside it, what they hang by, and its arms and feelers.
	s.drum(Vector3(13.4,6.95,-17.),.2,.5,PLAIN,WHITE,.2,8,false)
	for cord: Vector3 in [Vector3(13.4,7.4,-17.),Vector3(28.1,13.3,-53.3),Vector3(29.9,13.3,-53.3),Vector3(29.,13.3,-55.3)]: _bar(s,cord,Vector3(cord.x,25. if cord.x<20. else 23.2,cord.z),.012,DARK)
	var on := Transform3D(Basis(Vector3.UP,deg_to_rad(-28.))*Basis(Vector3.RIGHT,deg_to_rad(34.)),Vector3(29.,12.9,-54.))
	for arm: Array in [[Vector3(.4,-.9,-.7),Vector3(3.,-1.6,-5.2)],[Vector3(-.4,-.9,-.7),Vector3(-3.,-1.6,-5.2)],[Vector3(0.,-.8,.8),Vector3(.6,-1.15,7.6)]]: _bar(s,on*arm[0],on*arm[1],.03,WHITE)
	s.mass(_v(13.3,6.9,-17.1,.2,18.,.2))
	s.mass(_v(26.,8.6,-60.,8.,8.,13.))

# Trees in a bed of low planting, with benches along it.
static func _garden_bed(s: Shape) -> void:
	s.box(_v(-8.,-1.,-6.6,16.,1.42,5.4),PLAIN,CONCRETE,PLAIN,GREEN,-1,false)
	s.solids.append(_v(-8.,-1.,-6.6,16.,2.4,5.4))
	for x: float in [-4.6,4.6]: s.solids.append(_v(x-1.25,-1.,-1.1,2.5,1.9,1.))
	for row: Array in BED:
		var foot := Vector3(row[0],0.,row[1])
		s.drum(foot+Vector3.UP*.3,.09,row[2]*.5,PLAIN,WOOD,.07,6,false)
		# A crown in tiers, as the near one's is.
		for tier: Array in [[.34,.12,.12,.25],[.46,.25,.16,.23],[.62,.23,.18,.14],[.80,.14,.17,.03]]: s.drum(foot+Vector3.UP*row[2]*tier[0],row[2]*tier[1],row[2]*tier[2],PLAIN,GREEN*(1.+tier[0]*.6),row[2]*tier[3],9,false)
	s.mass(_v(-7.,1.5,-6.,14.,4.,4.2),0.,ROOF)
const BED := [[-5.8,-4.2,6.4],[-1.9,-3.4,5.4],[1.7,-4.5,6.9],[5.7,-3.6,5.8]]

# THE HALL OF WORLDS, which is shut, and what is before the two.

const WORLDS := {"x0": 16.0, "x1": 76.0, "z0": -120.0, "z1": -20.0, "eaves": 18.0, "rise": 8.0, "deep": 11.0}
## What hangs behind its glass: [across, up, in, radius, colour, a ring round it].
const GLOBES := [[33.0,8.6,-26.2,2.9,"b98f63",false],[46.5,12.6,-27.0,2.3,"c9ae7c",true],[56.0,6.2,-25.4,1.25,"3f6a8c",false],[61.5,11.4,-26.4,1.55,"4c78a4",false],[40.6,5.0,-24.6,0.72,"a8583a",false],[51.4,5.4,-24.4,1.10,"c8b48a",false],[25.4,5.2,-24.8,0.5,"8d8984",false]]
static func _museum(s: Shape) -> void:
	var stone := _ink("b7aa94")
	var frame := Color(.10,.11,.115)
	var h: float = WORLDS.eaves
	var x0: float = WORLDS.x0
	var x1: float = WORLDS.x1
	var back: float = WORLDS.z1-WORLDS.deep
	var mid := (x0+x1)*.5
	var slant := func(x: float) -> float: return h+WORLDS.rise*(1.-absf(x-mid)/(x1-mid))
	# Its body, a gabled block of stone with slots of glass, and before that the glazed front, open behind the glass.
	var body := _v(x0,-1.,WORLDS.z0,x1-x0,h+1.,back-WORLDS.z0)
	s.box(body,PLAIN,stone,-1,WHITE,-1,false)
	s.gable_z(_v(x0,-1.,WORLDS.z0,x1-x0,h+1.,WORLDS.z1-WORLDS.z0),WORLDS.rise,Color(.33,.34,.35),PLAIN,Color(.10,.105,.11),1.2)
	s.solids.append(_v(x0,-1.,WORLDS.z0,x1-x0,h+1.,WORLDS.z1-WORLDS.z0))
	for x: float in [x0,x1-6.]: s.box(_v(x,-1.,back,6.,h+1.,WORLDS.deep),PLAIN,stone,-1,WHITE,-1,false)
	for side: float in [x0-.03,x1+.03]:
		for i in 10:
			var z: float = WORLDS.z0+4.+8.9*i
			s.quad(Vector3(side,1.,z),Vector3(side,1.,z+2.2),Vector3(side,14.2,z+2.2),Vector3(side,14.2,z),Vector3(signf(side-mid),0.,0.),GLASS,GLAZED)
	for i in 20:
		var x := x0+6.+2.4*i+1.2
		if absf(x-mid)>4.2: s.bit(_v(x-.05,.3,WORLDS.z1-.5,.1,slant.call(x)-.8,.3),frame)
		else: s.bit(_v(x-.05,3.4,WORLDS.z1-.5,.1,slant.call(x)-3.9,.3),frame)
	for y: float in [3.2,7.4,11.6,15.8]: s.bit(_v(x0+6.,y,WORLDS.z1-.5,x1-x0-12.,.18,.4),frame)
	# The boards under its roof, which are seen through the glass.
	for side: float in [-1.,1.]: s.quad(Vector3(mid,h+WORLDS.rise-.36,WORLDS.z1),Vector3(mid+side*30.,h-.36,WORLDS.z1),Vector3(mid+side*30.,h-.36,back),Vector3(mid,h+WORLDS.rise-.36,back),Vector3(0.,-1.,0.),PLAIN,TIMBERS)
	s.quad(Vector3(x0,h-.1,back),Vector3(x1,h-.1,back),Vector3(mid,h+WORLDS.rise-.36,back),Vector3(mid,h+WORLDS.rise-.36,back),Vector3(0.,0.,1.),PLAIN,_ink("31475c"))
	s.quad(Vector3(x0+6.,0.,back+.03),Vector3(x1-6.,0.,back+.03),Vector3(x1-6.,h-.1,back+.03),Vector3(x0+6.,h-.1,back+.03),Vector3(0.,0.,1.),PLAIN,_ink("31475c"))
	for g: Array in GLOBES:
		var r: float = g[3]
		for k in 6:
			var a := -PI*.5+PI*k/6.
			var b := -PI*.5+PI*(k+1)/6.
			s.drum(Vector3(g[0],g[1]+r*sin(a),g[2]),r*cos(a),r*(sin(b)-sin(a)),PLAIN,_ink(g[4]),r*cos(b),12,false)
	s.mass(_v(x0,-1.,WORLDS.z0,x1-x0,h+1.,WORLDS.z1-WORLDS.z0),0.,CURTAIN)
	for k in 3:
		var w: float = (x1-x0)*(.36-.10*k)
		s.mass(_v(mid-w,h+k*2.4,WORLDS.z0,2.*w,2.4,WORLDS.z1-WORLDS.z0),0.,PLAIN)
	# The roof over the way in between, with the name along it.
	s.box(_v(-15.,6.4,-26.,30.,.7,14.),PLAIN,WHITE,PLAIN,CONCRETE,-1,false)
	s.hoods.append(_v(-15.,6.4,-26.,30.,.7,14.))
	s.bit(_v(-6.6,6.3,-11.97,13.2,1.42,.14),Color(.018,.03,.042))
	for x: float in [-11.,11.]: for z: float in [-14.,-24.]: s.box(_v(x-.2,-1.,z-.2,.4,7.4,.4),PLAIN,TIMBERS,-1)
	s.mass(_v(-15.,6.4,-26.,30.,.7,14.))
	# A kiosk for tickets, flags, and benches.
	s.box(KIOSK,PLAIN,Color(.055,.11,.12),PLAIN,WHITE)
	for i in 7:
		var x := 24.+7.3*i
		s.box(_v(x-.45,-1.,-5.45,.9,1.4,.9),PLAIN,CONCRETE,PLAIN,CONCRETE,-1,false)
		s.solids.append(_v(x-.45,-1.,-5.45,.9,2.4,.9))
		s.drum(Vector3(x,.4,-5.),.07,11.2,PLAIN,WHITE,.04,6,false)
		s.bit(_v(x+.08,8.8,-5.02,2.6,1.7,.04),_ink(FLAGS[i]))
	for x: float in [34.,46.,58.]: s.solids.append(_v(x-1.25,-1.,-10.,2.5,1.9,1.))
const KIOSK := AABB(Vector3(5.2,-1.,-11.6),Vector3(4.6,4.2,3.4))
const FLAGS := ["b23a34","2f5d86","d9b25a","e4e0d4","3f7a5c","d07a3c","2f3f66"]

# THE YARDS. How the ground lies in each, m over the building's own nought: rows from its front back, 30 m apart, each from x = -165 on, 30 m
# apart. Measured from Country, and to be measured again if the island is shaped anew there.
const MOON_LIES := [
	[0.40,0.43,0.53,0.64,0.83,1.02,1.27,1.53,1.81,2.10,2.38,2.65],
	[0.29,0.32,0.43,0.55,0.76,0.95,1.24,1.49,1.81,2.11,2.42,2.70],
	[0.18,0.21,0.32,0.45,0.66,0.87,1.16,1.45,1.78,2.11,2.42,2.74],
	[0.03,0.07,0.19,0.32,0.54,0.76,1.07,1.36,1.71,2.04,2.38,2.70],
	[-0.12,-0.08,0.04,0.18,0.41,0.63,0.95,1.25,1.61,1.96,2.31,2.66],
	[-0.29,-0.25,-0.12,0.02,0.25,0.48,0.79,1.10,1.46,1.82,2.18,2.53],
	[-0.47,-0.43,-0.30,-0.15,0.08,0.31,0.63,0.94,1.30,1.66,2.02,2.38],
	[-0.67,-0.62,-0.49,-0.35,-0.12,0.11,0.42,0.74,1.09,1.45,1.80,2.16],
	[-0.88,-0.83,-0.70,-0.55,-0.33,-0.10,0.20,0.51,0.85,1.20,1.56,1.91],
	[-1.12,-1.06,-0.93,-0.79,-0.57,-0.35,-0.06,0.24,0.56,0.91,1.25,1.60],
	[-1.37,-1.31,-1.19,-1.05,-0.85,-0.63,-0.36,-0.08,0.23,0.56,0.89,1.22],
	[-1.64,-1.59,-1.47,-1.34,-1.14,-0.94,-0.69,-0.42,-0.13,0.18,0.49,0.81],
	[-1.95,-1.89,-1.79,-1.66,-1.50,-1.30,-1.08,-0.83,-0.57,-0.28,0.01,0.31],
	[-2.27,-2.22,-2.12,-2.02,-1.85,-1.69,-1.48,-1.26,-1.01,-0.75,-0.48,-0.20],
	[-2.64,-2.60,-2.52,-2.42,-2.30,-2.14,-1.97,-1.76,-1.55,-1.30,-1.06,-0.79],
]
const MARS_LIES := [
	[2.08,2.06,2.00,1.92,1.78,1.65,1.48,1.31,1.13,0.96,0.81,0.66],
	[2.06,2.03,1.96,1.86,1.73,1.58,1.40,1.22,1.04,0.85,0.70,0.54],
	[1.99,1.95,1.87,1.76,1.61,1.46,1.27,1.09,0.89,0.70,0.54,0.39],
	[1.91,1.86,1.78,1.66,1.51,1.34,1.14,0.94,0.75,0.55,0.39,0.23],
	[1.77,1.72,1.62,1.49,1.33,1.15,0.95,0.75,0.55,0.35,0.20,0.04],
	[1.64,1.58,1.47,1.33,1.16,0.98,0.77,0.56,0.36,0.16,0.00,-0.16],
	[1.45,1.37,1.25,1.11,0.93,0.74,0.53,0.32,0.12,-0.08,-0.23,-0.39],
	[1.27,1.18,1.05,0.89,0.70,0.51,0.29,0.08,-0.12,-0.32,-0.47,-0.62],
	[1.04,0.93,0.79,0.63,0.44,0.24,0.02,-0.20,-0.39,-0.59,-0.73,-0.88],
	[0.80,0.69,0.54,0.37,0.16,-0.04,-0.26,-0.48,-0.68,-0.87,-1.01,-1.14],
	[0.55,0.42,0.26,0.08,-0.13,-0.34,-0.56,-0.78,-0.98,-1.17,-1.30,-1.44],
	[0.27,0.14,-0.04,-0.22,-0.44,-0.65,-0.88,-1.09,-1.29,-1.48,-1.61,-1.74],
	[-0.01,-0.16,-0.34,-0.53,-0.75,-0.97,-1.20,-1.42,-1.61,-1.80,-1.94,-2.07],
	[-0.32,-0.47,-0.66,-0.86,-1.08,-1.30,-1.53,-1.75,-1.95,-2.14,-2.27,-2.40],
	[-0.62,-0.79,-0.98,-1.19,-1.41,-1.64,-1.87,-2.09,-2.29,-2.48,-2.62,-2.75],
]
static func _lie(rows: Array, x: float, z: float) -> float:
	var u := clampf((x+165.)/30.,0.,10.999)
	var v := clampf(-z/30.,0.,13.999)
	var a: Array = rows[int(v)]
	var b: Array = rows[int(v)+1]
	return lerpf(lerpf(a[int(u)],a[int(u)+1],fposmod(u,1.)),lerpf(b[int(u)],b[int(u)+1],fposmod(u,1.)),fposmod(v,1.))

## Rocks, by the yard: [x, z, how wide from the middle, how high].
const MOON_ROCKS := [[-78.0,-138.0,1.5,1.7],[-74.6,-135.4,0.7,0.7],[-38.0,-168.0,2.3,2.5],[-34.0,-165.0,1.0,0.9],[-90.0,-176.0,1.2,1.1],[-20.0,-120.0,1.1,1.2],[16.0,-140.0,2.8,3.4],[20.6,-143.6,1.4,1.2],[12.4,-144.4,0.9,0.9],[50.0,-118.0,1.3,1.4],[86.0,-150.0,1.9,1.8],[104.0,-210.0,2.4,2.2],[92.0,-292.0,1.6,1.7],[48.0,-256.0,1.2,1.1],[-8.0,-280.0,2.6,2.7],[-3.4,-283.0,1.1,1.0],[-60.0,-300.0,1.8,2.0],[-116.0,-250.0,2.2,2.4],[-120.0,-330.0,1.5,1.3],[30.0,-350.0,2.0,2.1],[110.0,-360.0,2.6,2.4]]
const MARS_ROCKS := [[-14.0,-112.0,1.4,1.1],[-10.6,-114.0,0.7,0.6],[-100.0,-128.0,2.1,1.7],[-96.0,-132.0,0.9,0.7],[8.0,-150.0,1.2,0.9],[24.0,-214.0,2.4,1.8],[28.0,-217.0,1.0,0.8],[-20.0,-228.0,1.7,1.5],[-86.0,-236.0,2.6,2.2],[-110.0,-300.0,1.8,1.5],[4.0,-300.0,3.0,2.6],[9.0,-303.0,1.3,1.1],[60.0,-330.0,2.0,1.4],[110.0,-240.0,1.5,1.3],[120.0,-120.0,2.2,1.6],[96.0,-90.0,1.1,0.9],[-140.0,-200.0,1.6,1.2],[40.0,-90.0,1.3,1.0]]
# What stops her at a round thing: boxes whose corners lie on its rim.
static func _rounded(s: Shape, foot: Vector3, r: float, high: float) -> void:
	var n := maxi(3,ceili(r*2.3))
	for i in n:
		var a := PI*.5*(i+1)/(n+1)
		s.solids.append(AABB(foot-Vector3(r*cos(a),0.,r*sin(a)),Vector3(2.*r*cos(a),high,2.*r*sin(a))))

static func _rocks(s: Shape, rows: Array, lies: Array, tint: Color) -> void:
	for row: Array in rows:
		var at := Vector3(row[0],_lie(lies,row[0],row[1])-.5,row[1])
		s.drum(at,row[2],.5+row[3]*.55,PLAIN,tint,row[2]*.84,9,false)
		_rounded(s,at-Vector3.UP,row[2]*1.09,1.5+row[3])
		s.drum(at+Vector3.UP*(.5+row[3]*.55),row[2]*.84,row[3]*.45,PLAIN,tint*1.08,row[2]*.38,9,false)

## The yards' landers and cars, [x, z, turned by], the masts of the gantry with how high its beam is, and the huts' places.
const MOON_LANDERS := [[-60.0,-150.0,0.0],[70.0,-270.0,-90.0]]
const GANTRY := {"x0": -20.0, "x1": 41.4, "z": -209.3, "high": 26.0}
static func _moon(s: Shape) -> void:
	for row: Array in MOON_LANDERS:
		var at := Vector3(row[0],_lie(MOON_LIES,row[0],row[1]),row[1])
		_module(s,at,deg_to_rad(row[2]))
		s.solids.append(AABB(at-Vector3(2.9,1.,2.9),Vector3(5.8,2.4,5.8)))
	_car(s,Transform3D(Basis(Vector3.UP,PI*.5),Vector3(-50.,_lie(MOON_LIES,-50.,-160.),-160.)))
	s.solids.append(AABB(Vector3(-51.8,-1.,-161.15),Vector3(3.6,2.9,2.3)))
	# What has been set down before the first of them.
	for at: Vector2 in [Vector2(-52.,-141.),Vector2(-56.,-138.6)]: s.solids.append(_v(at.x-.8,-1.,at.y-.6,1.6,1.9,1.2))
	for box: AABB in [_v(-130.,-2.,-40.,50.,9.,22.),_v(60.,-2.,-36.,30.,8.,16.)]:
		s.box(box,PANEL,Color(.55,.55,.53),GRAVEL)
		s.mass(box,0.,PANEL)
	# The gantry that carries most of her weight: two trestles, a beam, and what runs along it.
	for x: float in [GANTRY.x0,GANTRY.x1]:
		var foot := _lie(MOON_LIES,x,GANTRY.z)
		for z: float in [-5.,5.]:
			_bar(s,Vector3(x,foot-1.,GANTRY.z+z),Vector3(x,GANTRY.high,GANTRY.z+z*.16),.28,Color(.55,.33,.05))
			s.box(_v(x-1.,foot-1.,GANTRY.z+z-1.,2.,1.7,2.),PLAIN,CONCRETE,PLAIN,CONCRETE)
			s.solids.append(_v(x-.6,foot,GANTRY.z+z*.96-.7,1.2,2.6,1.4))
		for y: float in [6.,12.,18.]: _bar(s,Vector3(x,y,GANTRY.z-5.*(1.-.84*y/GANTRY.high)),Vector3(x,y,GANTRY.z+5.*(1.-.84*y/GANTRY.high)),.12,Color(.55,.33,.05))
		s.mass(_v(x-.5,-2.,GANTRY.z-2.,1.,GANTRY.high+2.,4.),0.,METAL)
	s.bit(_v(GANTRY.x0-1.,GANTRY.high,GANTRY.z-.7,GANTRY.x1-GANTRY.x0+2.,1.6,1.4),Color(.55,.33,.05))
	s.mass(_v(GANTRY.x0-1.,GANTRY.high,GANTRY.z-.7,GANTRY.x1-GANTRY.x0+2.,1.6,1.4),0.,METAL)
	s.bit(_v(9.,GANTRY.high-.9,GANTRY.z-1.,2.4,.9,2.),Color(.55,.55,.53))
	_rocks(s,MOON_ROCKS,MOON_LIES,Color(.23,.226,.215))
	# A lamp on a mast that stands low in the sky, as the Sun does where they land.
	var lamp := Vector3(-110.,_lie(MOON_LIES,-110.,-120.),-120.)
	s.box(AABB(lamp-Vector3(1.1,1.,1.1),Vector3(2.2,1.9,2.2)),PLAIN,CONCRETE,PLAIN,CONCRETE)
	_bar(s,lamp,lamp+Vector3.UP*13.,.22,CONCRETE)
	s.bit(AABB(lamp+Vector3(-.9,12.4,-1.7),Vector3(1.6,3.2,3.4)),Color(.62,.61,.57))
	s.mass(AABB(lamp-Vector3(.7,1.,.7),Vector3(1.4,16.,1.4)),0.,METAL)

# A square bar from a to b, half as thick as `w`.
static func _bar(s: Shape, a: Vector3, b: Vector3, w: float, tint: Color) -> void:
	var d := (b-a).normalized()
	var u := d.cross(Vector3.BACK if absf(d.z)<.8 else Vector3.UP).normalized()
	var v := d.cross(u)
	for k: Vector3 in [u,-u,v,-v]:
		var side := d.cross(k)
		s.quad(a+(k-side)*w,a+(k+side)*w,b+(k+side)*w,b+(k-side)*w,k,METAL,tint)

## The dwellings: [x, z, how wide from the middle, how high], and the ways between them, by their numbers.
const DOMES := [[-70.0,-150.0,13.0,9.0],[-36.0,-132.0,9.0,7.0],[-52.0,-190.0,8.0,6.0]]
const TUNNELS := [[0,1],[0,2]]
const GREENHOUSE := [40.0,-180.0,44.0,14.0]
const MARS_CAR := [-22.0,-158.0,0.0]
static func _mars(s: Shape) -> void:
	var white := _ink("d8d3c8")
	for row: Array in DOMES:
		var y := _lie(MARS_LIES,row[0],row[1])
		var c := Vector3(row[0],y,row[1])
		s.drum(c-Vector3.UP*1.5,row[2],3.7,PLAIN,_ink("a9a49a"),row[2]*.985,20,false)
		_rounded(s,c-Vector3.UP*1.5,row[2]+.1,5.)
		s.dome(c+Vector3.UP*2.2,row[2]*.985,row[3]-2.2,white,PLAIN,20)
		s.mass(AABB(c-Vector3(row[2]*.75,1.,row[2]*.75),Vector3(row[2]*1.5,row[3]*.6+1.,row[2]*1.5)),row[3]*.45,PLAIN)
		# The way in, toward the front.
		var from: float = row[1]+row[2]-1.4
		s.box(_v(row[0]-1.9,y-1.5,from,3.8,4.5,5.4),PLAIN,white,PLAIN,white,-1,false)
		s.solids.append(_v(row[0]-2.35,y-1.5,from,4.7,4.5,5.6))
	for pair: Array in TUNNELS:
		var a: Array = DOMES[pair[0]]
		var b: Array = DOMES[pair[1]]
		var from := Vector3(a[0],_lie(MARS_LIES,a[0],a[1])+1.45,a[1])
		var to := Vector3(b[0],_lie(MARS_LIES,b[0],b[1])+1.45,b[1])
		var way := (to-from).normalized()
		from += way*(a[2]-1.)
		to -= way*(b[2]-1.)
		_bar(s,from,to,1.25,white)
		var n := maxi(2,ceili(from.distance_to(to)/1.6))
		for i in n+1:
			var at := from.lerp(to,float(i)/n)
			s.solids.append(AABB(at-Vector3(1.4,2.5,1.4),Vector3(2.8,3.9,2.8)))
	var g := _v(GREENHOUSE[0],-1.,GREENHOUSE[1],GREENHOUSE[2],1.9,GREENHOUSE[3])
	s.box(g,PLAIN,_ink("a9a49a"),-1,WHITE,-1,false)
	s.solids.append(_v(GREENHOUSE[0],-1.,GREENHOUSE[1],GREENHOUSE[2],7.,GREENHOUSE[3]))

	for k in 8:
		var a := PI*k/8.
		var b := PI*(k+1)/8.
		var mid: float = GREENHOUSE[1]+GREENHOUSE[3]*.5
		var n := Vector3(0.,sin(.5*(a+b)),cos(.5*(a+b)))
		s.quad(Vector3(GREENHOUSE[0],.9+5.*sin(a),mid+7.*cos(a)),Vector3(GREENHOUSE[0]+GREENHOUSE[2],.9+5.*sin(a),mid+7.*cos(a)),Vector3(GREENHOUSE[0]+GREENHOUSE[2],.9+5.*sin(b),mid+7.*cos(b)),Vector3(GREENHOUSE[0],.9+5.*sin(b),mid+7.*cos(b)),n,GLASS,Color(.10,.17,.13))
		for x: float in [GREENHOUSE[0],GREENHOUSE[0]+GREENHOUSE[2]]: s.quad(Vector3(x,.9,mid),Vector3(x,.9+5.*sin(a),mid+7.*cos(a)),Vector3(x,.9+5.*sin(b),mid+7.*cos(b)),Vector3(x,.9,mid),Vector3(-1. if x==GREENHOUSE[0] else 1.,0.,0.),PLAIN,Color(.10,.17,.13))
	s.mass(_v(GREENHOUSE[0],-1.,GREENHOUSE[1],GREENHOUSE[2],5.4,GREENHOUSE[3]),1.5,GLASS)
	s.box(_v(-130.,-2.,-40.,46.,9.,20.),PANEL,Color(.55,.55,.53),GRAVEL)
	s.mass(_v(-130.,-2.,-40.,46.,9.,20.),0.,PANEL)
	for i in 6:
		var x := 84.+7.*(i%3)
		var z := -280.+8.*(i/3)
		var y := _lie(MARS_LIES,x,z)
		var u := Vector3(2.9,0.,0.)
		var v := Vector3(0.,-.95,1.6)
		var c := Vector3(x,y+1.75,z)
		s.quad(c-u-v,c+u-v,c+u+v,c-u+v,Vector3(0.,1.6,.95).normalized(),SOLAR,DARK)
		s.quad(c-u-v,c+u-v,c+u+v,c-u+v,-Vector3(0.,1.6,.95).normalized(),PLAIN,CONCRETE)
		s.solids.append(AABB(c-Vector3(2.95,2.75,1.7),Vector3(5.9,3.6,3.4)))
	var car := Vector3(MARS_CAR[0],_lie(MARS_LIES,MARS_CAR[0],MARS_CAR[1]),MARS_CAR[1])
	var on := Transform3D(Basis(Vector3.UP,deg_to_rad(MARS_CAR[2])),car)
	s.box(on*_v(-1.5,.9,-2.6,3.,1.9,5.2),PLAIN,white,PLAIN,white,-1,false)
	for x: float in [-1.6,1.6]: for z: float in [-1.9,0.,1.9]: s.box(on*_v(x-.25,0.,z-.6,.5,1.2,1.2),PLAIN,DARK*2.,PLAIN,DARK*2.,-1,false)
	s.solids.append(AABB(car-Vector3(1.9,1.,2.8),Vector3(3.8,3.8,5.6)))
	_rocks(s,MARS_ROCKS,MARS_LIES,Color(.27,.125,.065))
