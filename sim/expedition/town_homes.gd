class_name TownHomes
extends TownKit

# Where people live, and the old town's shops. Their near models are model_sources/campus/town_homes.py.

const MODELS := {
	"shop_2": ["_shophouse",[2],SHUTTERS,5.6,14.],
	"shop_3": ["_shophouse",[3],SHUTTERS,5.6,14.],
	"shop_4": ["_shophouse",[4],SHUTTERS,5.6,14.],
	"town_a": ["_terrace",[3,0],TERRACE,7.,11.],
	"town_b": ["_terrace",[3,1],TERRACE,7.,11.],
	"town_c": ["_terrace",[4,2],TERRACE,7.,11.],
	"semi": ["_semi",[],TERRACE,14.4,9.6],
	"villa": ["_villa",[],TERRACE,11.,10.],
	"cottage": ["_cottage",[],TERRACE,9.6,7.2],
	"farmhouse": ["_farm",[],BRICK,44.,34.],
}

# A shop under a house: the upper floors stand out over the pavement on pillars, and people walk beneath.
static func _shophouse(s: Shape, floors: int) -> void:
	const W := 5.6
	const WALK := 2.5
	const GROUND := 3.9
	var top := GROUND+3.3*(floors-1)
	s.box(_v(-W*.5,-1.5,-14.,W,GROUND+1.5,14.-WALK),SHOP,WHITE,-1,WHITE,PAINT)
	s.box(_v(-W*.5,GROUND,-14.,W,top-GROUND,14.),SHUTTERS,WHITE,-1,WHITE,PAINT,false)
	s.hoods.append(_v(-W*.5,GROUND,-14.,W,top-GROUND,14.))
	for x: float in [-W*.5,W*.5-.42]: s.box(_v(x,-1.5,-.46,.42,GROUND+1.5,.46),PAINT,WHITE,-1)
	s.bit(_v(-W*.5,GROUND-.42,-.40,W,.42,.34),WHITE,PAINT)
	s.gable(_v(-W*.5,0.,-14.,W,top,14.),2.3,TILES)
	# A parapet and a cornice along the front, and a sill to each floor. The low one has a curved brow, and the tall one a balustrade
	# and a balcony whose bars are too thin to see.
	s.bit(_v(-W*.5,top-.40,-.02,W,.40,.32))
	if floors==4:
		s.bit(_v(-W*.5,top+.62,-.15,W,.10,.20))
		for x: float in [-W*.5,-.13,W*.5-.26]: s.bit(_v(x,top,-.18,.26,.74,.26))
		s.bit(_v(-W*.5+.05,GROUND-.01,0.,W-.1,.11,.56),STONE*1.3)
		s.bit(_v(-W*.5+.09,GROUND+1.0,.48,W-.18,.04,.04),DARK)
	else: s.bit(_v(-W*.5,top,-.18,W,.38,.26),WHITE,PAINT)
	if floors==2: s.bit(_v(-.95,top+.38,-.14,1.9,.52,.22),WHITE,PAINT)
	for k in range(1,floors): s.bit(_v(-W*.5+.35,GROUND+3.3*(k-1)+.72,-.02,W-.7,.10,.12))
	s.bit(_v(-W*.5+.5,GROUND-1.02,-WALK,W-1.,.62,.10),DARK)
	s.solids.append(_v(-2.72 if floors==4 else 1.86,-.2,-1.02,.86,1.2,.78))
	s.mass(_v(-W*.5,-1.5,-14.,W,top+1.5,14.),2.3,SHUTTERS)

# The walls of a house: windows before and behind, and at its ends one to a floor, up to `lit`, a little way back from the street.
# Next door hides those but at a corner.
# `front` says whether there are any before, and `low` from what height there are at its left and its right end.
static func _walls(s: Shape, at: AABB, lit := 0., where := -3., front := true, low := [-1.5,-1.5]) -> void:
	var a := at.position
	var b := at.end
	for z: float in ([a.z,b.z] if front else [a.z]): s.quad(Vector3(a.x,a.y,z),Vector3(b.x,a.y,z),Vector3(b.x,b.y,z),Vector3(a.x,b.y,z),Vector3(0.,0.,1. if z==b.z else -1.),TERRACE)
	for x: float in [a.x,b.x]:
		var strip := func(z0: float, z1: float, y0: float, y1: float, of: int) -> void:
			s.quad(Vector3(x,y0,z0),Vector3(x,y0,z1),Vector3(x,y1,z1),Vector3(x,y1,z0),Vector3(1. if x==b.x else -1.,0.,0.),of)
		if lit<=0.: strip.call(a.z,b.z,a.y,b.y,PAINT)
		else:
			strip.call(a.z,where-1.2,a.y,b.y,PAINT)
			var from: float = low[0 if x==a.x else 1]
			strip.call(where-1.2,where+1.2,from,lit,TERRACE)
			if from>a.y: strip.call(where-1.2,where+1.2,a.y,from,PAINT)
			if b.y>lit: strip.call(where-1.2,where+1.2,lit,b.y,PAINT)
			strip.call(where+1.2,b.z,a.y,b.y,PAINT)
	s.solids.append(at)

# A house in a row. `kind` is what it is like: a pediment and dormers, a stepped gable to the street, or a mansard over a
# stone balcony.
static func _terrace(s: Shape, floors: int, kind: int) -> void:
	const W := 7.
	const DOOR := -7./3.
	var top := .7+3.1*floors
	var body := _v(-W*.5,-1.5,-11.,W,top+1.5,11.)
	_walls(s,body,10.)
	# Three steps up to its door, with a rail to them, and a stone round it that covers the window of that bay.
	s.box(_v(DOOR-.78,-.6,0.,1.56,1.05,.87),PLAIN,STONE,PLAIN,STONE,-1,false)
	s.solids.append(_v(DOOR-.80,-.6,0.,1.60,1.95,.90))
	s.bit(_v(DOOR-.76,.45,-.02,1.52,[3.0,3.15,3.15][kind],.10),STONE if kind==2 else WHITE)
	s.bit(_v(DOOR-.5,.45,.07,1.,2.1,.03),[Color(.02,.05,.06),Color(.10,.03,.028),Color(.02,.04,.05)][kind])
	s.bit(_v(DOOR-.5,2.6,.07,1.,.50,.02),DARK)
	s.bit(_v(-W*.5,-.6,-.02,W,1.,.07),STONE*.8)
	if kind==0:
		s.bit(_v(-W*.5,top-.42,-.02,W,.42,.32))
		s.bit(_v(-W*.5,3.88,-.02,W,.17,.06),STONE)
		s.gable(body,3.5,TILES,PAINT,WHITE,.3)
		for x: float in [-1.6,1.6]:
			s.box(_v(x-.72,top+.35,-2.9,1.44,1.55,2.3),TERRACE,WHITE,-1,WHITE,PLAIN,false)
			s.gable_z(_v(x-.72,top+.35,-4.,1.44,1.55,3.4),.7,TILES,PLAIN,WHITE,.14)
		s.solids.append(_v(DOOR+.75,-.2,.2,.58,1.3,.62))
	elif kind==1:
		# Bands of stone at the sills and over the windows.
		for j in 3:
			for y: float in [1.35,3.24]:
				var from := DOOR+.7 if j==0 else -W*.5
				s.bit(_v(from,y+3.1*j,-.02,W*.5-from,.12,.05),STONE*1.2)
		s.gable_z(_v(-W*.5,-1.5,-11.,W,top+1.5,10.7),3.6,SLATE,PAINT,WHITE,0.)
		for k in 5:
			s.box(_v(-W*.5+.7*k,top+.85*k,-.32,W-1.4*k,.87,.32),PAINT,WHITE,-1,WHITE,-1,false)
			for side: float in ([-1.,1.] if k<4 else [0.]): s.bit(_v(side*(W*.5-.35-.7*k)-(.39 if k<4 else .74),top+.85*(k+1),-.38,.78 if k<4 else 1.48,.10,.44),STONE*1.2)
		s.bit(_v(-.46,top+.78,-.02,.92,1.35,.04),DARK)
		s.bit(_v(-.07,top+2.63,.0,.13,.17,.88),WOOD)
		s.solids.append_array([_v(-.82,-.2,0.,1.64,1.12,.52),_v(.88,-.2,.05,.5,1.2,.5),_v(-1.4,-.2,.05,.46,1.2,.46)])
	else:
		s.bit(_v(-W*.5,top-.50,-.02,W,.48,.36),STONE*1.25)
		# The balcony, whose bars are too thin to see.
		s.bit(_v(-3.25,3.94,0.,6.5,.12,.60),STONE*1.25)
		s.bit(_v(-3.18,4.95,.52,6.36,.04,.04),DARK)
		# Slates before and behind, and party walls between.
		const UP := 2.7
		const IN := 1.15
		for z: float in [-1.,1.]:
			var foot := -5.5+z*5.52
			var head := -5.5+z*(5.5-IN)
			s.quad(Vector3(-W*.5,top,foot),Vector3(W*.5,top,foot),Vector3(W*.5,top+UP,head),Vector3(-W*.5,top+UP,head),Vector3(0.,IN,z*UP).normalized(),ROOF,SLATE)
			s.quad(Vector3(-W*.5,top+UP,head),Vector3(W*.5,top+UP,head),Vector3(W*.5,top+UP+.45,-5.5),Vector3(-W*.5,top+UP+.45,-5.5),Vector3(0.,5.5-IN,z*.45).normalized(),PLAIN,Color(.21,.24,.25))
			for x: float in [-1.,1.]: s.quad(Vector3(x*W*.5,top,foot),Vector3(x*W*.5,top,-5.5),Vector3(x*W*.5,top+UP+.65,-5.5),Vector3(x*W*.5,top+UP+.2,head),Vector3(x,0.,0.),PAINT)
		s.slate = true
		for x: float in [-7./3.,0.,7./3.]: s.box(_v(x-.56,top+.4,-1.1,1.12,1.68,.9),TERRACE,WHITE,PLAIN,Color(.21,.24,.25),PLAIN,false)
		for x: float in [-7./6.,7./6.]: s.solids.append(_v(x-.24,-.2,.10,.48,1.8,.48))
	if kind==2: s.bit(_v(2.7,top+1.6,-6.55,.62,2.9,1.9),Color(.23,.10,.07),BRICK)
	else: s.bit(_v(2.25,top+1.,-6.2,.8,3.5,1.2),Color(.23,.10,.07),BRICK)
	s.mass(body,[3.5,3.,2.9][kind],TERRACE)

# Two houses under one roof, each with a bay of two floors that has a gable of its own, and a hood over its door.
static func _semi(s: Shape) -> void:
	const TOP := 6.7
	var body := _v(-7.2,-1.5,-9.6,14.4,TOP+1.5,9.6)
	var wall := func(a: Vector2, b: Vector2, y0: float, y1: float, of: int) -> void:
		s.quad(Vector3(a.x,y0,a.y),Vector3(b.x,y0,b.y),Vector3(b.x,y1,b.y),Vector3(a.x,y1,a.y),Vector3(a.y-b.y,0.,b.x-a.x).normalized(),of)
	_walls(s,body,TOP,-4.8,false)
	s.gable(body,3.6,TILES)
	wall.call(Vector2(-4.6,0.),Vector2(4.6,0.),-1.5,TOP,PAINT)
	for side: float in [-1.,1.]:
		wall.call(Vector2(side*5.9-1.3,0.),Vector2(side*5.9+1.3,0.),-1.5,3.8,PAINT)
		wall.call(Vector2(side*5.9-1.3,0.),Vector2(side*5.9+1.3,0.),3.8,TOP,TERRACE)
		var c := side*2.6
		for row: Array in [[c-1.5,.1,c-1.,1.1],[c-1.,1.1,c+1.,1.1],[c+1.,1.1,c+1.5,.1]]: wall.call(Vector2(row[0],row[1]),Vector2(row[2],row[3]),-1.5,TOP,TERRACE)
		s.bit(_v(c-1.,3.42,1.08,2.,.98,.05),Color(.26,.13,.085))
		s.gable_z(_v(c-1.5,TOP-.1,-2.,3.,.08,3.12),1.75,TILES,PLAIN,Color(.62,.60,.54),.16)
		s.bit(_v(c-1.42,TOP-.1,1.06,2.84,.20,.14),WOOD*.6)
		s.solids.append_array([_v(c-1.04,-1.5,0.,2.08,TOP+1.5,1.1),_v(c-1.3,-1.5,0.,2.6,TOP+1.5,.62),_v(c-1.5,-1.5,0.,3.,TOP+1.5,.22)])
		s.bit(_v(side*5.9-.62,.15,.0,1.24,2.57,.05))
		s.bit(_v(side*5.9-.5,.15,.03,1.,2.05,.03),Color(.10,.075,.045))
		s.gable_z(_v(side*5.9-.80,2.6,0.,1.6,.10,.98),.62,TILES,PLAIN,WHITE,.18)
		s.bit(_v(side*5.9-.85,-.6,0.,1.7,.75,.95),STONE)
		s.solids.append(_v(side*6.92-.24,-.2,.18,.48,1.1,.48))
		s.bit(_v(side*6.6-.31,TOP+1.,-6.8,.62,3.2,.8),Color(.23,.10,.07),BRICK)
	s.bit(_v(-.6,TOP+1.6,-5.5,1.2,3.15,.9),Color(.23,.10,.07),BRICK)
	s.mass(body,3.6,TERRACE)

# Five windows wide under a hipped roof, a porch of columns with a balcony on it, and a coach house beside.
static func _villa(s: Shape) -> void:
	const TOP := 6.75
	var body := _v(-5.5,-1.5,-10.,11.,TOP+1.5,10.)
	_walls(s,body,TOP,-5.,true,[-1.5,3.8])
	s.hip(_v(-6.,TOP-.5,-10.5,12.,.2,11.),3.3,6.,TILES,ROOF)
	s.bit(_v(-5.5,TOP-.38,-.02,11.,.30,.06))
	s.bit(_v(-5.5,3.72,-.02,3.9,.18,.07),STONE*1.2)
	s.bit(_v(1.6,3.72,-.02,3.9,.18,.07),STONE*1.2)
	s.box(_v(-1.6,-1.,0.,3.2,1.30,1.55),PLAIN,STONE,PLAIN,STONE)
	s.box(_v(-.9,-1.,1.55,1.8,1.15,.31),PLAIN,STONE,PLAIN,STONE)
	for x: float in [-1.40,1.40]:
		s.box(_v(x-.12,.2,1.26,.24,2.85,.24),PLAIN,WHITE,-1,WHITE,-1,false)
		s.solids.append(_v(x-.18,.2,1.20,.36,2.85,.36))
	s.bit(_v(-1.68,3.05,0.,3.36,.37,1.68))
	# Too open to be a wall, and too thin to be left out: its balustrade is a rail and a foot.
	s.bit(_v(-1.66,4.17,1.42,3.32,.10,.20))
	for x: float in [-1.56,0.,1.56]: s.bit(_v(x-.13,3.42,1.39,.26,.85,.26))
	s.bit(_v(-.71,.30,.0,1.42,2.84,.05))
	s.bit(_v(-.46,.30,.03,.92,2.1,.04),Color(.09,.03,.03))
	for x: float in [-3.4,3.4]: s.bit(_v(x-.4,TOP+.8,-5.5,.8,3.3,1.),Color(.23,.10,.07),BRICK)
	var coach := _v(5.5,-1.5,-7.,3.6,4.25,6.)
	s.box(coach,PAINT,WHITE,-1)
	s.hip(_v(5.48,2.43,-7.25,3.87,.2,6.5),1.15,3.3,TILES,ROOF)
	s.bit(_v(5.98,.08,-1.02,2.64,2.17,.06),Color(.06,.05,.045))
	s.mass(body,3.1,TERRACE)
	s.mass(coach,.8,PAINT)

# A fisherman's: low walls with small windows, a porch, a slate roof with two dormers and a stack at each end.
static func _cottage(s: Shape) -> void:
	const TOP := 3.2
	const LAMPLIT := Color(.13,.085,.05)
	var body := _v(-4.8,-1.5,-7.2,9.6,TOP+1.5,7.2)
	# Painted before and behind, and of bare stone at its ends.
	const BARE := Color(.49,.44,.36)
	var b := body.end
	for z: float in [body.position.z,b.z]: s.quad(Vector3(-b.x,-1.5,z),Vector3(b.x,-1.5,z),Vector3(b.x,b.y,z),Vector3(-b.x,b.y,z),Vector3(0.,0.,1. if z==b.z else -1.),PAINT)
	for x: float in [-b.x,b.x]: s.quad(Vector3(x,-1.5,body.position.z),Vector3(x,-1.5,b.z),Vector3(x,b.y,b.z),Vector3(x,b.y,body.position.z),Vector3(signf(x),0.,0.),PLAIN,BARE)
	s.solids.append(body)
	s.gable(body,3.3,SLATE,PLAIN,BARE,.32)
	var porch := _v(-1.1,-1.,0.,2.2,3.3,1.5)
	s.box(porch,PLAIN,BARE,-1)
	s.gable_z(porch,1.1,SLATE,PLAIN,BARE,.18)
	s.bit(_v(-.6,.05,1.46,1.2,2.17,.055))
	s.bit(_v(-.48,.10,1.5,.96,2.,.03),Color(.05,.07,.08))
	# Its windows are smaller than any the shader draws. One of them is lit after dark.
	for z: float in [-7.22,-.03]:
		for x: float in [-3.2,3.2]:
			s.bit(_v(x-.58,.90,z,1.16,1.36,.05))
			s.bit(_v(x-.42,1.02,z-.01,.84,1.08,.07),LAMPLIT if x>0. else DARK,LAMP if x>0. else PLAIN)
	for x: float in [-2.75,2.75]:
		s.box(_v(x-.60,TOP+.3,-2.1,1.2,1.22,1.68),PLAIN,WHITE,-1,WHITE,-1,false)
		s.gable_z(_v(x-.60,TOP+.3,-3.,1.2,1.22,2.58),.55,SLATE,PLAIN,WHITE,.14)
		s.bit(_v(x-.28,TOP+.6,-.45,.56,.78,.04),DARK)
	for x: float in [-4.375,3.525]: s.bit(_v(x,TOP+1.9,-4.175,.85,2.4,.85),Color(.57,.54,.46))
	# The creels, the bench, the butt and the pots at its door.
	s.solids.append_array([_v(-3.25,-.5,.05,1.55,1.22,.62),_v(2.45,-.2,0.,1.5,1.12,.52),_v(4.10,-.4,.02,.64,1.85,.64),_v(1.2,-.2,.05,.9,1.2,.56)])
	s.mass(body,3.3,TERRACE)

# A farmhouse, its barn and a pair of silos round a yard with a wall before it, whose gate stands open.
static func _farm(s: Shape) -> void:
	const RED := Color(.27,.055,.035)
	const ROOFING := Color(.15,.16,.17)
	const FLAGS := Color(.27,.25,.23)
	var home := _v(-21.,-1.5,-9.,13.,8.2,8.)
	_walls(s,home,6.7,-5.)
	s.gable(home,3.4,SLATE,PAINT,WHITE,.32)
	s.mass(home,3.4,TERRACE)
	s.box(_v(-21.,-1.5,-1.,13.,1.66,1.),PLAIN,FLAGS,PLAIN,FLAGS)
	s.bit(_v(-15.6,.16,-1.02,1.36,2.8,.07),STONE*1.2)
	s.bit(_v(-15.1,.30,-1.,.36+.62,2.1,.07),Color(.06,.05,.045))
	s.bit(_v(-15.6,3.1,-1.,2.,.3,.75),SLATE)
	for x: float in [-20.65,-9.15]: s.bit(_v(x,8.9,-5.75,.8,2.6,1.1),Color(.23,.10,.07),BRICK)
	s.solids.append_array([_v(-20.6,.1,-.98,1.95,1.05,.58),_v(-12.1,.1,-.98,1.7,1.0,.56),_v(-9.75,.1,-.90,.85,1.0,.74),_v(-14.8,.1,-.70,.52,.9,.60),_v(-13.6,.1,-.70,.52,.9,.60)])
	# The barn's roof has two pitches a side.
	var barn := _v(2.,-1.5,-32.,18.,7.5,24.)
	s.box(barn,PANEL,RED,-1)
	const RISE := [Vector2(9.45,5.52),Vector2(6.42,9.36),Vector2(0.,11.18)]
	for x: float in [-1.,1.]:
		for k in 2:
			var a: Vector2 = RISE[k]
			var b: Vector2 = RISE[k+1]
			s.quad(Vector3(11.+x*a.x,a.y,-7.5),Vector3(11.+x*a.x,a.y,-32.5),Vector3(11.+x*b.x,b.y,-32.5),Vector3(11.+x*b.x,b.y,-7.5),Vector3(x*(b.y-a.y),a.x-b.x,0.).normalized(),ROOF,ROOFING)
		for z: float in [-8.,-32.]:
			var way := Vector3(0.,0.,1. if z==-8. else -1.)
			s.quad(Vector3(11.,6.,z),Vector3(11.+x*9.,6.,z),Vector3(11.+x*6.3,9.3,z),Vector3(11.,11.1,z),way,PANEL,RED)
	s.box(_v(8.,-1.5,-8.,6.,1.55,2.2),PLAIN,CONCRETE,PLAIN,CONCRETE)
	s.bit(_v(7.75,.0,-8.02,2.95,4.65,.16),RED*.8)
	s.bit(_v(11.35,.0,-8.02,2.75,4.65,.16),RED*.8)
	s.bit(_v(10.7,.0,-8.02,.65,4.6,.04),DARK)
	for y: float in [.06,2.25,4.55]:
		s.bit(_v(7.8,y,-7.85,2.7,.16,.03))
		s.bit(_v(11.37,y,-7.85,2.7,.16,.03))
	s.bit(_v(10.05,6.6,-8.02,1.9,2.2,.06))
	for x: float in [4.55,16.35]: s.bit(_v(x-.0,1.8,-8.02,1.1,1.5,.05),WHITE*.8)
	s.bit(_v(2.,-1.5,-8.02,6.4,2.2,.08),FLAGS)
	s.bit(_v(13.6,-1.5,-8.02,6.4,2.2,.08),FLAGS)
	s.bit(_v(10.25,10.9,-20.75,1.5,1.7,1.5))
	s.hip(_v(10.,12.2,-21.,2.,.28,2.),.95,1.,ROOFING,ROOF)
	s.solids.append_array([_v(14.6,-.2,-8.,2.9,1.5,1.7),_v(6.1,-.5,-8.,.62,2.6,1.)])
	s.mass(barn,2.3,PANEL)
	for k in 2:
		var x: float = [-14.,-7.][k]
		s.drum(Vector3(x,-1.,-27.),2.9,13.,PLAIN,[Color(.51,.48,.41),Color(.065,.12,.16)][k])
		s.dome(Vector3(x,12.,-27.),2.98,1.75,[Color(.33,.37,.39),Color(.58,.61,.60)][k],PLAIN)
		# Two boxes leave out more of a round tower than she would believe.
		for w: Vector2 in [Vector2(2.4,1.63),Vector2(2.05,2.05),Vector2(1.63,2.4)]: s.solids.append(_v(x-w.x,-1.,-27.-w.y,2.*w.x,13.,2.*w.y))
		s.solids.append(_v(x-1.0,-1.,-24.4,1.85,13.,1.18))
	# The wall of the yard, the piers of its gate, the gate, and the trough.
	for at: AABB in [_v(-7.7,-1.5,-.46,3.,2.62,.42),_v(-1.3,-1.5,-.46,2.55,2.62,.42),_v(1.04,-1.5,-7.9,.42,2.62,7.8)]: s.box(at,PLAIN,STONE*.8,PLAIN,STONE)
	for x: float in [-4.6,-1.4]: s.box(_v(x-.25,-1.5,-.5,.5,3.,.5),PLAIN,STONE,PLAIN,STONE)
	s.solids.append_array([_v(-4.45,-.3,-1.65,.62,1.7,1.35),_v(-3.95,-.3,-2.95,.62,1.7,1.35)])
	s.box(_v(.31,-1.,-4.8,.62,1.55,2.2),PLAIN,STONE,PLAIN,DARK,-1,false)
	s.solids.append(_v(.31,-1.,-4.8,.75,2.2,2.2))
