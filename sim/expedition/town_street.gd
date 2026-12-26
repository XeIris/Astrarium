class_name TownStreet
extends TownKit

# What stands in the streets, the squares and the parks. Their near models are model_sources/campus/town_street.py.

const MODELS := {
	"market": ["_market",[],SHOP,40.,22.],
	"fountain": ["_fountain",[],PLAIN,12.,12.],
	"bandstand": ["_bandstand",[],PLAIN,9.,9.],
	"goals": ["_goals",[],PLAIN,96.,60.],
	"bench": ["_block",[1.9,1.1,.62],PLAIN,1.9,.62],
	"bike_rack": ["_block",[2.,1.05,1.74],PLAIN,2.,1.75],
	"bike": ["_block",[1.72,1.05,.62],PLAIN,1.7,.6],
	"bin": ["_block",[.52,1.2,.54],PLAIN,.5,.5],
	"planter": ["_block",[.92,1.2,.92],PLAIN,.9,.9],
	"trough": ["_block",[1.92,.85,.6],PLAIN,1.9,.6],
	"bollards": ["_bollards",[],PLAIN,4.6,.2],
	"post_box": ["_block",[.54,1.44,.54],PLAIN,.5,.5],
	"name_0": ["_name",[],PLAIN,.6,.1], "name_1": ["_name",[],PLAIN,.6,.1], "name_2": ["_name",[],PLAIN,.6,.1], "name_3": ["_name",[],PLAIN,.6,.1],
	"name_4": ["_name",[],PLAIN,.6,.1], "name_5": ["_name",[],PLAIN,.6,.1], "name_6": ["_name",[],PLAIN,.6,.1], "name_7": ["_name",[],PLAIN,.6,.1],
	"name_8": ["_name",[],PLAIN,.6,.1], "name_9": ["_name",[],PLAIN,.6,.1], "name_10": ["_name",[],PLAIN,.6,.1], "name_11": ["_name",[],PLAIN,.6,.1],
	"drink": ["_block",[.56,.9,.6],PLAIN,.6,.6],
	"cafe": ["_cafe",[],PLAIN,2.2,1.6],
	"board": ["_block",[.62,1.,.47],PLAIN,.6,.5],
	"crates": ["_block",[1.16,.95,.5],PLAIN,1.2,.5],
	"blooms": ["_block",[1.16,1.2,.5],PLAIN,1.2,.5],
	"books": ["_block",[1.28,1.08,.54],PLAIN,1.3,.5],
	"grille": ["_grille",[],PLAIN,1.2,1.2],
	"kiosk": ["_kiosk",[],PLAIN,1.5,1.5],
	"notice": ["_notice",[],PLAIN,1.6,.4],
	"front_row": ["_front_row",[2],PLAIN,14.,2.],
	"front_one": ["_front_row",[1],PLAIN,7.,2.],
	"front_semi": ["_front_semi",[false],PLAIN,14.4,5.],
	"front_pair": ["_front_semi",[true],PLAIN,14.4,5.],
	"front_villa": ["_front_villa",[],PLAIN,14.,5.],
	"front_cottage": ["_front_cottage",[],PLAIN,9.6,6.],
	"hedge": ["_block",[11.4,.95,.62],PLAIN,11.4,.6],
	"shed": ["_shed",[],PLAIN,2.4,1.9],
	"washing": ["_block",[5.5,1.98,.96],PLAIN,5.4,.9],
	"patio": ["_patio",[],PLAIN,3.,3.],
	"beds": ["_beds",[],PLAIN,3.2,2.6],
	"swing": ["_block",[3.9,2.2,1.85],PLAIN,3.6,1.8],
	"picnic": ["_block",[1.82,.8,1.6],PLAIN,1.8,1.6],
	"boat": ["_block",[4.4,1.2,1.8],PLAIN,4.4,1.8],
	"pots": ["_block",[2.15,.8,1.3],PLAIN,2.1,1.3],
	"bales": ["_bales",[],PLAIN,4.4,1.7],
	"tractor": ["_tractor",[],PLAIN,3.4,1.9],
	"car_a": ["_car",[4.03,1.72,1.48,.98,-1.05],PLAIN,3.6,1.7],
	"car_b": ["_car",[4.39,1.81,1.95,1.02,-1.15],PLAIN,4.,1.8],
	"car_c": ["_car",[3.12,1.70,1.60,1.,-.85],PLAIN,2.8,1.7],
}
## Which car of hers (Motorcar.KINDS) each of those becomes when she comes up to it.
const DRIVEN := {"car_a": "hatch", "car_b": "van", "car_c": "city"}

# IN A SQUARE, A PARK OR A FIELD

# Cast columns under two spans of zinc, each with a raised light along its ridge, and two rows of stalls under striped awnings.
static func _market(s: Shape) -> void:
	const IRON := Color(.045,.125,.095)
	const ZINC := Color(.127,.235,.205)
	for x: float in [-19.4,-9.7,0.,9.7,19.4]:
		for z: float in [-.4,-11.,-21.6]:
			s.box(_v(x-.12,-1.5,z-.12,.24,5.9,.24),PLAIN,IRON,-1,IRON,-1,false)
			s.solids.append(_v(x-.22,-1.5,z-.22,.44,6.,.44))
	for z: float in [-.4,-11.,-21.6]: s.bit(_v(-20.25,4.29,z-.08,40.5,.27,.16),IRON)
	for z: float in [-22.4,-11.2]:
		s.gable(_v(-20.4,0.,z,40.8,4.8,11.2),2.6,ZINC,GLASS,DARK,.5)
		s.bit(_v(-19.6,6.9,z+4.7,39.2,.55,1.8),Color(.42,.44,.38))
		s.gable(_v(-20.,0.,z+4.7,40.,7.6,1.8),.42,ZINC,PLAIN,Color(.42,.44,.38),.3)
	s.hoods.append(_v(-20.,4.8,-22.,40.,2.6,22.))
	s.bit(_v(-3.2,4.19,.55,6.4,.86,.10),Color(.017,.069,.053))
	const CLOTH := [Color(.48,.042,.034),Color(.58,.254,.027),Color(.07,.195,.122),Color(.105,.212,.042),Color(.645,.381,.042),Color(.05,.153,.238),Color(.036,.138,.262),Color(.645,.162,.027),Color(.093,.188,.102),Color(.527,.254,.023),Color(.262,.069,.042),Color(.195,.069,.168)]
	for i in 6:
		for back in 2:
			var z := -16.5 if back==1 else -6.
			var x := -17.2+6.2*i
			s.box(_v(x,-1.,z,3.6,1.84,1.5),PLAIN,WOOD*1.6,PLAIN,[Color(.35,.12,.04),Color(.12,.20,.05),Color(.40,.27,.06)][i%3],-1,false)
			s.solids.append(_v(x,-1.,z,3.6,2.6,1.5))
			# It is let down toward whoever buys, and what came in the morning is stacked at the back of it.
			var out := -1. if back==0 and i%2==1 else 1.
			s.bit(_v(x-.05,2.35,z-.4,3.7,.45,2.3),CLOTH[i+6*back])
			s.solids.append(_v(x+(.12 if out>0. else 2.84),-1.,z-.55 if out>0. else z+1.5,.64,1.9,.55))
	s.mass(_v(-20.,3.2,-22.,40.,1.8,22.),2.6,SHOP)

# What stops her at a round thing, a dozen steps to a quarter of it.
static func _round(s: Shape, c: Vector3, r: float, up: float) -> void:
	for a: float in [8.,22.,34.,45.,56.,68.,82.]:
		var k := Vector2.from_angle(deg_to_rad(a))*r*1.015
		s.solids.append(AABB(c-Vector3(k.x,0.,k.y),Vector3(2.*k.x,up,2.*k.y)))

const WATER := Color(.025,.109,.125)
static func _fountain(s: Shape) -> void:
	const C := Vector3(0.,0.,-6.)
	s.drum(C-Vector3(0.,1.,0.),5.6,1.46,PLAIN,STONE,5.6,24,false)
	s.drum(C+Vector3(0.,.44,0.),5.06,.03,PLAIN,WATER,5.06,24,false)
	_round(s,C-Vector3(0.,1.,0.),5.6,1.46)
	s.drum(C,.9,.6,PLAIN,STONE,.6,12)
	s.drum(C+Vector3(0.,.6,0.),.42,1.8,PLAIN,STONE,.42,10)
	s.drum(C+Vector3(0.,2.4,0.),.5,.46,PLAIN,STONE,1.86,18,false)
	s.drum(C+Vector3(0.,2.8,0.),.2,.75,PLAIN,STONE,.2,8,false)
	s.drum(C+Vector3(0.,3.52,0.),.3,.30,PLAIN,STONE,.86,14,false)
	s.drum(C+Vector3(0.,3.8,0.),.15,.5,PLAIN,STONE,.05,8,false)
	for k in 4:
		var u := Vector3(1.,0.,0.).rotated(Vector3.UP,PI*(.5*k+.25))*3.95
		s.drum(C+u,.6,.42,PLAIN,STONE,.4,10,false)
		s.drum(C+u+Vector3(0.,.4,0.),.2,1.,PLAIN,STONE,.08,7,false)
		s.solids.append(AABB(C+u-Vector3(.5,0.,.5),Vector3(1.,1.7,1.)))
	# Over the water her hands would be in what falls, so far as she could reach.
	s.solids.append(_v(-4.2,-.2,-10.2,8.4,1.6,8.4))
	_under(s,-6.2,-12.2,12.4,12.4)

# Eight sides, square to x and z, from one radius to another.
static func _eight(s: Shape, c: Vector3, r: float, up: float, of: int, tint: Color, r2: float) -> void:
	for k in 8:
		var u := Vector3.RIGHT.rotated(Vector3.UP,TAU*(k-.5)/8.)
		var v := Vector3.RIGHT.rotated(Vector3.UP,TAU*(k+.5)/8.)
		var n := ((u+v).normalized()*up+Vector3.UP*(r-r2)).normalized()
		s.quad(c+u*r,c+v*r,c+v*r2+Vector3.UP*up,c+u*r2+Vector3.UP*up,n,of,tint)

static func _bandstand(s: Shape) -> void:
	const C := Vector3(0.,0.,-4.5)
	const IVORY := Color(.77,.74,.63)
	_eight(s,C-Vector3(0.,1.,0.),4.46,1.6,PLAIN,STONE,4.46)
	_eight(s,C+Vector3(0.,.6,0.),4.46,.001,PLAIN,Color(.35,.26,.14),0.)
	for i in 3: s.box(AABB(C+Vector3(-1.05,-.4,3.6),Vector3(2.1,.55+.15*i,1.52-.34*i)),PLAIN,STONE,PLAIN,STONE,-1,false)
	for k in 8:
		var u := Vector3.RIGHT.rotated(Vector3.UP,TAU*(k+.5)/8.)*3.95
		s.box(AABB(C+u+Vector3(-.06,.6,-.06),Vector3(.12,2.8,.12)),PLAIN,IVORY,-1,IVORY,-1,false)
	_eight(s,C+Vector3(0.,3.36,0.),3.98,.4,PLAIN,IVORY,3.98)
	_eight(s,C+Vector3(0.,3.62,0.),4.78,.72,ROOF,Color(.212,.376,.287),3.3)
	_eight(s,C+Vector3(0.,4.34,0.),3.3,1.2,ROOF,Color(.212,.376,.287),.55)
	_eight(s,C+Vector3(0.,5.5,0.),.42,.5,PLAIN,Color(.212,.376,.287),.42)
	_eight(s,C+Vector3(0.,6.,0.),.62,.44,ROOF,Color(.212,.376,.287),.06)
	# Nobody climbs on while the chairs are out for the band.
	for w: Vector2 in [Vector2(8.24,3.42),Vector2(7.2,4.46),Vector2(6.12,6.12),Vector2(4.46,7.2),Vector2(3.42,8.24)]:
		s.solids.append(AABB(C+Vector3(-.5*w.x,-1.,-.5*w.y),Vector3(w.x,1.6,w.y)))
		s.solids.append(AABB(C+Vector3(-.5*w.x,.6,-.5*w.y),Vector3(w.x,1.,w.y)))
	s.solids.append(AABB(C+Vector3(-1.05,-.4,4.),Vector3(2.1,.85,1.12)))
	s.mass(_v(-3.8,-1.,-8.3,7.6,4.6,7.6),2.2,PLAIN)

static func _goals(s: Shape) -> void:
	for x: float in [-45.,45.]:
		var back := signf(x)*1.84
		for z: float in [-33.7,-26.3]:
			s.box(_v(x-.06,-1.2,z-.06,.12,3.64,.12),PLAIN,WHITE,-1)
			s.solids.append(_v(minf(x,x+back),-.2,z-.06,1.84,2.2,.12))
		s.bit(_v(x-.06,2.38,-33.7,.12,.12,7.4))
		s.solids.append(_v(x+back-.55 if back>0. else x+back,-.2,-33.7,.55,2.2,7.4))
	for x: float in [-45.5,45.5]: for z: float in [-51.,-9.]: s.box(_v(x-.02,-.5,z-.02,.04,2.,.04),PLAIN,WHITE,-1)
	# The pavilion, its veranda, and steps of benches beside it.
	const CREAM := Color(.69,.64,.53)
	var house := _v(-12.,-1.8,-59.,24.,5.2,6.)
	s.box(house,TIMBER,WHITE,-1,CREAM,PAINT)
	s.gable(house,1.75,SLATE,PLAIN,CREAM,.6)
	s.box(_v(-1.1,3.,-54.3,2.2,1.55,1.9),PLAIN,CREAM,-1,CREAM,-1,false)
	s.gable_z(_v(-1.1,3.,-54.3,2.2,1.55,1.9),.95,SLATE,PLAIN,CREAM,.22)
	var fall := Vector3(0.,2.63,.58).normalized()
	s.quad(Vector3(-12.2,2.62,-50.35),Vector3(12.2,2.62,-50.35),Vector3(12.2,3.20,-52.98),Vector3(-12.2,3.20,-52.98),fall,ROOF,SLATE)
	s.quad(Vector3(-12.2,2.54,-50.35),Vector3(12.2,2.54,-50.35),Vector3(12.2,3.12,-52.98),Vector3(-12.2,3.12,-52.98),-fall,PLAIN,CREAM)
	s.bit(_v(-12.,-1.2,-53.,24.,1.235,2.5),Color(.35,.26,.14))
	for i in 9:
		var x := -11.85+23.7*i/8.
		s.box(_v(x-.05,-.2,-50.63,.10,2.8,.10),PLAIN,WHITE,-1)
		if i<8 and i not in [1,4,6]: s.solids.append(_v(x,-.2,-50.66,23.7/8.,1.3,.16))
	for x: float in [-17.4,17.4]:
		for k in 3: s.bit(_v(x-3.7,.37+.40*k,-51.57-.85*k,7.4,.05,.34),WOOD*1.5)
		s.solids.append(_v(x-3.72,-1.,-53.6,7.44,2.3,2.4))
	s.mass(house,1.75,TIMBER)

# WHAT STOPS HER AT WHAT IS DRAWN ONLY FROM NEAR BY, WHICH HAS NO PLAIN SOLIDS

# One box, its front at 0.
static func _block(s: Shape, w: float, h: float, d: float) -> void:
	s.solids.append(_v(-w*.5,-.2,-d,w,h+.2,d))

# What she can walk over, or that is planted there: it only says how far the thing reaches, or that a bed is not to be trodden.
static func _under(s: Shape, x: float, z: float, w: float, d: float) -> void:
	s.solids.append(_v(x,-.6,z,w,.3,d))
static func _bed(s: Shape, x: float, z: float, w: float, d: float) -> void:
	s.solids.append(_v(x,-.3,z,w,.8,d))

static func _bollards(s: Shape) -> void:
	for x: float in [-2.25,-.75,.75,2.25]: s.solids.append(_v(x-.09,-.2,-.19,.18,1.14,.18))

static func _name(s: Shape) -> void:
	s.solids.append(_v(-.06,-.2,-.11,.12,2.9,.12))
	s.solids.append(_v(-.55,2.3,-.07,1.1,.24,.04))

static func _cafe(s: Shape) -> void:
	s.solids.append(_v(-.36,-.1,-1.15,.72,.95,.70))
	for x: float in [-1.08,.40]: s.solids.append(_v(x,-.1,-1.08,.68,1.,.56))
	s.solids.append(_v(-1.09,2.05,-1.89,2.18,.6,2.18))

# A tree stands wherever nothing solid does, and this lies round one.
static func _grille(s: Shape) -> void:
	s.bit(_v(-.62,-.01,-.62,1.24,.03,1.24),DARK)

static func _kiosk(s: Shape) -> void:
	s.solids.append(_v(-.70,-.3,-1.12,1.4,4.1,.76))
	s.solids.append(_v(-.38,-.3,-1.44,.76,4.1,1.4))

static func _notice(s: Shape) -> void:
	s.solids.append(_v(-.78,-.2,-.38,1.56,2.5,.16))

static func _front_row(s: Shape, houses: int) -> void:
	var from := -3.5*houses
	for i in houses:
		var x := 7.*i-3.5*houses+1.5
		s.solids.append(_v(from,-.3,-.22,x-.66-from,1.4,.22))
		from = x+.66
		s.solids.append(_v(x-.66,-.1,-1.34,.10,1.2,1.2))
		_bed(s,x+.75,-1.65,.45,.62)
		_bed(s,x+.72,-1.,3.9,.76)
		s.solids.append(_v(x-1.45,-.2,-1.,.8,.95,.78))
		_under(s,x-.6,-1.6,1.2,1.6)
	s.solids.append(_v(from,-.3,-.22,3.5*houses-from,1.4,.22))
	s.solids.append(_v(-3.5*houses,-.3,-2.4,.24,1.4,2.2))

static func _front_semi(s: Shape, drive: bool) -> void:
	s.solids.append(_v(-5.33,-.3,-.70,10.66,1.25,.6))
	for k: float in [-1.,1.]:
		for x: float in [5.16,6.72]: s.solids.append(_v(k*x-.2,-.3,-.50,.4,1.6,.4))
		s.solids.append(_v(k*6.55-.06,-.1,-1.5,.12,1.2,1.2))
		_under(s,k*5.94-.55,-5.3,1.1,5.3)
	s.solids.append(_v(-.22,-.3,-3.9,.44,1.05,3.2))
	if drive:
		s.solids.append(_v(7.,-.3,-.70,1.5,1.4,.6))
		s.solids.append(_v(11.3,-.3,-.70,1.2,1.4,.6))
		_under(s,8.8,-6.6,2.2,6.6)

static func _front_villa(s: Shape) -> void:
	for row: Vector2 in [Vector2(-5.5,-.63),Vector2(.63,5.93),Vector2(8.67,9.25)]: s.solids.append(_v(row.x,-.3,-.42,row.y-row.x,1.4,.42))
	s.solids.append(_v(-.66,-.1,-1.44,.10,1.2,1.2))
	s.solids.append(_v(-5.4,-.3,-.95,4.1,1.2,.6))
	for x: float in [1.6,4.]: s.solids.append(_v(x-.4,-.3,-.95,.8,1.2,.6))
	_under(s,5.9,-6.35,2.8,6.35)
	_under(s,-.65,-3.7,1.3,3.7)

static func _front_cottage(s: Shape) -> void:
	for k: float in [-1.,1.]:
		s.solids.append(_v(-4.8 if k<0. else .62,-.3,-.16,4.18,1.4,.16))
		s.solids.append(_v(k*.70-.10,-.3,-.68,.2,2.9,.66))
		_bed(s,-4.6 if k<0. else .92,-1.2,3.68,.9)
	s.solids.append(_v(-.64,-.1,-1.32,.10,1.1,1.2))
	_under(s,-.45,-6.6,.9,6.6)

static func _shed(s: Shape) -> void:
	s.solids.append(_v(-1.22,-.2,-1.90,2.44,2.5,1.86))
	s.solids.append(_v(1.24,-.1,-.85,.6,1.1,.6))

static func _patio(s: Shape) -> void:
	s.solids.append(_v(-.78,-.1,-2.52,1.56,1.,2.04))
	s.solids.append(_v(-1.48,-.1,-2.95,.5,.9,.5))
	s.solids.append(_v(.97,-.1,-.57,.5,.9,.5))
	_under(s,-1.5,-3.,3.,3.)

static func _beds(s: Shape) -> void:
	s.solids.append(_v(-1.62,-.1,-2.56,1.34,.75,2.54))
	s.solids.append(_v(.28,-.1,-2.56,1.36,2.2,2.54))

static func _bales(s: Shape) -> void:
	s.solids.append(_v(-1.36,-.1,-1.32,2.72,1.4,1.24))
	s.solids.append(_v(-.62,1.1,-1.30,1.28,1.2,1.2))
	s.solids.append(_v(1.55,-.1,-1.70,1.6,1.4,1.6))

static func _tractor(s: Shape) -> void:
	s.solids.append(_v(-1.76,-.1,-1.88,3.42,1.4,1.86))
	s.solids.append(_v(-.62,1.2,-1.60,1.98,1.27,1.3))

# A body and a cabin on it, that begins at `from`. Its nose is at -x.
static func _car(s: Shape, long: float, wide: float, high: float, body: float, from: float) -> void:
	s.solids.append(_v(-long*.5,-.1,-wide,long,body+.1,wide))
	s.solids.append(_v(from,body-.1,-wide+.12,long*.5-from-.02,high-body+.1,wide-.24))

# WHERE IT ALL STANDS

## Something that lies as the ground does: how much it rises along its right and toward its front.
class Laid extends Towns.Lot:
	var lean := Vector2.ZERO
	func pose(q: Towns.Quarter) -> Transform3D:
		var to := super(q)
		to.basis.x.y = lean.x
		to.basis.z.y = lean.y
		return to

## The trades of town_rooms.ROOMS, which a shop's number picks (trade_of in town_near.gdshaderinc).
enum {BAKERY, BOOKS, CAFE, GROCER, TAILOR, POTTER, FLORIST, CYCLES}
## What a shop of each puts out by its pillar.
const OUTSIDE := {BAKERY: "board", BOOKS: "books", CAFE: "board", GROCER: "crates", TAILOR: "board", POTTER: "trough", FLORIST: "blooms", CYCLES: "bike"}
const NAMES := 12
## A parking bay's length, and how far from a block's edge the pavement ends and a bay's cars stand. The shader has the same.
const BAY := 5.6
const KERB := 3.4
## How far from a corner nothing stands: people cross there.
const CORNER := 7.6

# One block while it is being laid out: four sides, 0 and 1 along its streets at -y and +y, 2 and 3 across them at -x and +x.
class Block:
	var towns: Towns
	var q: Towns.Quarter
	var cell: Vector2i
	var c := Vector2.ZERO
	var half := Vector2.ZERO
	var die: RandomNumberGenerator
	var out: Array[Towns.Lot] = []
	var by_tram := false
	## What of each side's pavement is taken, from and to, and the trees within: where, and how much room each needs.
	var taken: Array[PackedVector2Array] = [PackedVector2Array(),PackedVector2Array(),PackedVector2Array(),PackedVector2Array()]
	var grown := PackedVector3Array()
	var country := Country.held()

	func _init(towns_: Towns, q_: Towns.Quarter, cell_: Vector2i) -> void:
		towns = towns_
		q = q_
		cell = cell_
		c = Vector2(cell)*q.pitch
		half = q.size*.5
		die = towns.dice(q,cell,2)
		by_tram = towns._by_tram(q,cell)

	func chance(p: float) -> bool: return die.randf()<p

	## Put one down, its front at `at` from the block's middle. `like` is the number of a house whose colours and name it shares.
	func put(id: String, at: Vector2, face: Vector2, like := -1.) -> void:
		var it := Laid.new()
		it.id = id
		it.at = c+at
		it.face = face
		it.paint = die.randi_range(8,15)
		it.seed = die.randf() if like<0. else like
		var row := TownKit.row(id)
		var r: Vector2 = it.right(q)*.5*float(row[3])
		var back: Vector2 = -face*float(row[4])
		var w := country.at(q.from(it.at+back*.5-r))
		var e := country.at(q.from(it.at+back*.5+r))
		var f := country.at(q.from(it.at))
		var b := country.at(q.from(it.at+back))
		it.lean = Vector2((e-w)/float(row[3]),(f-b)/float(row[4]))
		it.y = .5*(w+e)+.5*(f-b)
		out.append(it)

	## A point beside a side's pavement, `gap` out from the block, and the way out there.
	func by(side: int, along: float, gap: float) -> Vector2:
		return Vector2(along,(side*2-1)*(half.y+gap)) if side<2 else Vector2((side*2-5)*(half.x+gap),along)
	static func way(side: int) -> Vector2:
		return Vector2(0.,side*2-1) if side<2 else Vector2(side*2-5,0.)
	func long(side: int) -> float: return half.x if side<2 else half.y

	func room(side: int, along: float, wide: float) -> bool:
		if absf(along)+wide*.5>long(side)-CORNER+1.6: return false
		for row in taken[side]: if along-wide*.5<row.y and along+wide*.5>row.x: return false
		return true

	## Stand something among the trees and lamps by the kerb, looking at the houses or away from them, near `along` if there is room.
	func kerb(id: String, side: int, along: float, gap: float, wide: float, out_ := false, like := -1.) -> bool:
		for k in 7:
			var x := along+(k+1)/2*(1. if k%2==0 else -1.)*1.3
			if not room(side,x,wide): continue
			taken[side].append(Vector2(x-wide*.5-.25,x+wide*.5+.25))
			put(id,by(side,x,gap),way(side)*(1. if out_ else -1.),like)
			return true
		return false
	func somewhere(side: int) -> float: return die.randf_range(-1.,1.)*(long(side)-CORNER)

	## Cars in the bays along a side, each bay taken as often as `full` says.
	func park(side: int, full: float) -> void:
		var n := floori((long(side)-CORNER-BAY*.5)/BAY)
		for k in range(-n,n+1):
			if not chance(full): continue
			# A tree with a wide crown wants the room.
			if side<2 and _shaded(side,k*BAY): continue
			var id := "car_a" if chance(.56) else ("car_c" if chance(.55) else "car_b")
			var at := by(side,k*BAY+die.randf_range(-.35,.35),KERB+.16+float(MODELS[id][1][1]))
			var ahead := Vector2(way(side).y,way(side).x)*2.2
			if by_tram and minf(Trams.clear(q.from(c+at+ahead)),Trams.clear(q.from(c+at-ahead)))<.9: continue
			put(id,at,way(side))

	func _shaded(side: int, along: float) -> bool:
		for t in grown: if t.z>1.46 and absf(t.y)>half.y and signf(t.y)==way(side).y and absf(t.x-along)<2.6+t.z: return true
		return false

	## Whether nothing grows within `wide` of a point of the block.
	func bare(at: Vector2, wide: float) -> bool:
		for t in grown: if at.distance_to(Vector2(t.x,t.y))<t.z+wide: return false
		return true

	# The trees and the lamps, thrown as Towns.trees() throws them: that one asks what is solid here, so it cannot be asked.
	func _grow() -> void:
		var throw := towns.dice(q,cell,1)
		var g: int = q.ground[cell]
		var paved := g==Towns.PAVED
		var each := 21. if paved else 15.
		for side in 2:
			for i in int(q.size.x/each):
				throw.randf()
				var x := (i+.5)*each-half.x+throw.randf_range(-1.,1.)
				var big := throw.randf_range(.42,.62) if paved else throw.randf_range(.55,.85)
				taken[side].append(Vector2(x-1.9*big-.1,x+1.9*big+.1))
				grown.append(Vector3(x,(side*2-1)*(half.y+2.05),1.9*big))
			for i in 4:
				var x := q.size.x*((i+.5)/4.-.5)+(side*2-1)*6.
				taken[side].append(Vector2(x-.35,x+.35))
		var many := 12 if g==Towns.GARDENS else (34 if g==Towns.PARK else (13 if g==Towns.LAWN and not q.stands.has(cell) else 0))
		for i in many:
			var leafy := throw.randf()<(.7 if g==Towns.GARDENS else (.8 if g==Towns.PARK else .6))
			if leafy: throw.randf()
			var at := Vector2(throw.randf_range(-1.,1.),throw.randf_range(-.36,.36)) if g==Towns.GARDENS else Vector2(throw.randf_range(-1.,1.),throw.randf_range(-1.,1.))
			at = at*Vector2(half.x*.95,q.size.y) if g==Towns.GARDENS else at*(half-Vector2(5.,5.))
			grown.append(Vector3(at.x,at.y,1.9*(throw.randf_range(.45,.95) if g==Towns.GARDENS else (throw.randf_range(.8,1.4) if g==Towns.PARK else throw.randf_range(.7,1.2)))))

## What stands about a block of a town and is drawn only from near by. Everything here has a row of its own in MODELS.
static func about(towns: Towns, q: Towns.Quarter, cell: Vector2i) -> Array[Towns.Lot]:
	var none: Array[Towns.Lot] = []
	if q.streets==Towns.OPEN or q.ground[cell]==Towns.PANELS: return none
	var b := Block.new(towns,q,cell)
	if q.streets==Towns.TRACKS:
		_field(b)
		return b.out
	b._grow()
	var kind: String = q.spec.get("kind","college")
	var what: String = q.stands.get(cell,"")
	if q.streets==Towns.STREETS: _corners(b)
	match what:
		"square": _square(b)
		"park": _park(b)
		"":
			match kind:
				"shop": _shops(b)
				"home","cottage": _homes(b)
				"flats": _flats(b)
				"tower": _offices(b)
				"lab": _labs(b)
	if q.streets==Towns.PATHS: _college(b)
	elif kind!="shop" and what!="square":
		# What any street has.
		var busy: float = {"tower": .22,"flats": .30,"lab": .20,"cottage": .12}.get(kind,.18)
		for side in 4: b.park(side,busy*(1. if side<2 else .7))
		b.kerb("bin",die_side(b),b.somewhere(0),2.45,.6)
		if b.chance(.5): b.kerb("bench",die_side(b),b.somewhere(0),2.40,2.1)
		if b.chance(.16): b.kerb("post_box",die_side(b),b.somewhere(0),2.55,.6)
	return b.out

static func die_side(b: Block) -> int: return b.die.randi_range(0,1)

# The streets' names, on two corners of each block: the street's along it, and the lane's across.
static func _corners(b: Block) -> void:
	var from := hash(b.q.id)
	b.put("name_%d" % posmod(b.cell.y*5+from,6),b.half+Vector2(1.7,1.8),Vector2(0.,1.))
	b.put("name_%d" % (6+posmod((b.cell.x-1)*5+from,6)),-b.half-Vector2(1.8,1.7),Vector2(-1.,0.))

static func _shops(b: Block) -> void:
	for side in 4: b.park(side,.24 if side<2 else .14)
	for t in b.grown: if absf(t.y)>b.half.y: b.put("grille",Vector2(t.x,t.y),Vector2(0.,signf(t.y)))
	for side in 2:
		var shops := b.towns._planned(b.q,b.cell).filter(func(lot: Towns.Lot) -> bool: return lot.face.y==side*2-1)
		var last := -99.
		for lot: Towns.Lot in shops:
			var trade := int(fposmod(lot.seed*61.7,1.)*7.999)
			var x := lot.at.x-b.c.x
			if trade==CAFE:
				for k: float in [-1.35,1.35]: if b.chance(.62): b.kerb("cafe",side,x+k,1.62,2.3,false,lot.seed)
			elif trade==CYCLES and b.chance(.7): b.kerb("bike_rack",side,x,3.32,2.2,true)
			# By the pillar it shares with the next, so that nobody's way in is taken.
			if x-last>8. and b.chance(.42 if OUTSIDE[trade]!="board" else .20) and absf(x)<b.half.x-CORNER:
				b.put(OUTSIDE[trade],Vector2(x+2.8,(side*2-1)*(b.half.y+.62)),Vector2(0.,side*2-1),lot.seed)
				last = x
		b.kerb("bin",side,b.somewhere(side),2.45,.6)
		if b.chance(.7): b.kerb("bench",side,b.somewhere(side),2.40,2.1)
		if b.chance(.6): b.kerb("planter",side,b.somewhere(side),3.2,1.,true)
	var one := b.die.randf()
	if one<.22: b.kerb("post_box",die_side(b),b.somewhere(0),2.55,.6)
	elif one<.40: b.kerb("kiosk",die_side(b),b.somewhere(0),1.72,1.7)
	elif one<.56: b.kerb("drink",die_side(b),b.somewhere(0),2.45,.7)

static func _homes(b: Block) -> void:
	var village: bool = b.q.spec.kind=="cottage"
	var gate := b.half.y
	for side in 2:
		var s := side*2.-1.
		var row := b.towns.lots(b.q,b.cell).filter(func(lot: Towns.Lot) -> bool: return lot.face.y==s)
		var back := 0.
		var i := 0
		while i<row.size():
			var lot: Towns.Lot = row[i]
			var x := lot.at.x-b.c.x
			var id := lot.id
			i += 1
			if id.begins_with("town_"):
				back = 13.6
				var twin: bool = i<row.size() and absf(row[i].at.x-lot.at.x-7.)<.1
				b.put("front_row" if twin else "front_one",Vector2(x+(3.5 if twin else 0.),s*gate),Vector2(0.,s),lot.seed)
				if twin: i += 1
			elif id=="semi":
				back = 15.1
				# The way in lies to the right of the pair, as seen from the houses' doors.
				var right := lot.right(b.q).x
				var beside: bool = row.any(func(other: Towns.Lot) -> bool: return absf(other.at.x-lot.at.x-right*19.8)<.1)
				b.put("front_pair" if beside else "front_semi",Vector2(x,s*gate),Vector2(0.,s),lot.seed)
				if beside and b.chance(.45): b.put("car_a" if b.chance(.7) else "car_c",Vector2(x+right*9.9+.85,s*(gate-3.9)),Vector2(1.,0.))
			elif id=="villa":
				back = 15.5
				b.put("front_villa",Vector2(x,s*gate),Vector2(0.,s),lot.seed)
				if b.chance(.4): b.put("car_a",Vector2(x+lot.right(b.q).x*7.3+.85,s*(gate-3.4)),Vector2(1.,0.))
			elif id=="cottage":
				back = 15.7
				b.put("front_cottage",Vector2(x,s*gate),Vector2(0.,s),lot.seed)
		if row.is_empty(): continue
		# Behind some of them: a shed by the lane, what is grown, what is hung out, where they sit.
		var from := gate-back
		for k in (4 if village else 3):
			var lot: Towns.Lot = row[b.die.randi_range(0,row.size()-1)]
			var x := lot.at.x-b.c.x+b.die.randf_range(-1.,1.)
			var die := b.die.randf()
			if die<.30: _behind(b,"shed",Vector2(x,s*3.3),Vector2(0.,s),1.4)
			elif die<.52: _behind(b,"washing",Vector2(x,s*(from-6.5)),Vector2(0.,s),2.6)
			elif die<.72: _behind(b,"beds",Vector2(x,s*(from-7.5)),Vector2(0.,s),1.8)
			elif die<.90: _behind(b,"patio",Vector2(x,s*(from-3.8)),Vector2(0.,-s),1.5)
			else: _behind(b,"swing",Vector2(x,s*(from-7.)),Vector2(0.,s),2.)
	if village:
		if b.chance(.5): b.kerb("boat",die_side(b),b.somewhere(0),3.35,4.6,true)
		if b.chance(.6): b.kerb("pots",die_side(b),b.somewhere(0),3.25,2.3,true)
		if b.chance(.25): b.kerb("notice",die_side(b),b.somewhere(0),2.7,1.8)
	elif b.chance(.14): b.kerb("notice",die_side(b),b.somewhere(0),2.7,1.8)

# Something in a garden, if there is room among the trees and what is there already.
static func _behind(b: Block, id: String, at: Vector2, face: Vector2, room: float) -> void:
	var mid := at-face*float(TownKit.row(id)[4])*.5
	if absf(at.x)>b.half.x-3. or not b.bare(mid,room): return
	b.put(id,at,face)
	b.grown.append(Vector3(mid.x,mid.y,room+.4))

static func _flats(b: Block) -> void:
	for lot in b.towns.lots(b.q,b.cell):
		if lot.id=="flats_12": continue
		var side := 1 if lot.face.y>0. else 0
		var x := lot.at.x-b.c.x
		for k: float in [-9.3,9.3]: b.put("hedge",Vector2(x+k,lot.face.y*b.half.y),lot.face)
		if b.chance(.6): b.put("bike_rack",Vector2(x+lot.right(b.q).x*2.3,lot.face.y*(b.half.y-1.7)),lot.face)
	_behind(b,"swing",Vector2(b.die.randf_range(-40.,40.),6.),Vector2(0.,1.),2.2)
	_behind(b,"picnic",Vector2(b.die.randf_range(-40.,40.),-5.),Vector2(0.,1.),1.2)
	for k in 2: _behind(b,"washing",Vector2(b.die.randf_range(-44.,44.),8.*(k*2-1)),Vector2(0.,1.),2.6)

static func _offices(b: Block) -> void:
	for t in b.grown: if absf(t.y)>b.half.y: b.put("grille",Vector2(t.x,t.y),Vector2(0.,signf(t.y)))
	for side in 2:
		b.kerb("bike_rack",side,b.somewhere(side),3.32,2.2,true)
		for k in 2: b.kerb("trough" if b.chance(.5) else "planter",side,b.somewhere(side),3.2,2.,true)
		b.kerb("bench",side,b.somewhere(side),2.40,2.1)
	if b.chance(.35): b.kerb("kiosk",die_side(b),b.somewhere(0),1.72,1.7)
	if b.chance(.3): b.kerb("cafe",die_side(b),b.somewhere(0),1.62,2.3)

static func _labs(b: Block) -> void:
	for side in 2:
		b.kerb("bike_rack",side,b.somewhere(side),3.32,2.2,true)
		b.kerb("bench",side,b.somewhere(side),2.40,2.1)
	for k in 2: _behind(b,"picnic",Vector2(b.die.randf_range(-20.,20.)-30.*(k*2-1),(k*2-1)*(b.half.y-9.)),Vector2(0.,1.),1.6)

static func _college(b: Block) -> void:
	for side in 2:
		b.kerb("bench",side,b.somewhere(side),2.40,2.1)
		b.kerb("bench",side,b.somewhere(side),2.40,2.1)
		b.kerb("bike_rack",side,b.somewhere(side),3.32,2.2,true)
	b.kerb("bin",die_side(b),b.somewhere(0),2.45,.6)
	b.kerb("notice",die_side(b),b.somewhere(0),2.7,1.8)

# The market is to the west of it and the fountain to the east (Towns._stand). Benches look out over both, there is coffee
# by the market's end, and nothing that has wheels comes further than the bollards.
static func _square(b: Block) -> void:
	var f := Vector2(b.q.size.x*.2,0.)
	var clear := func(p: Vector2, r: float) -> bool:
		for i in 14: if p.distance_to(Vector2((i%7-3)*13.,(-1. if i<7 else 1.)*(b.half.y-7.)))<r+1.33: return false
		return absf(p.x)<b.half.x-1. and absf(p.y)<b.half.y-.8
	for i in 6: b.put("bench",Vector2((i%3-1)*26.+6.5,(-1. if i<3 else 1.)*(b.half.y-5.)),Vector2(0.,1. if i<3 else -1.))
	for k in 8:
		var way := Vector2.from_angle(TAU*(k+.5)/8.)
		if k%2==0: b.put("planter",f+way*8.6,way)
		elif clear.call(f+way*9.,1.2): b.put("bench",f+way*8.2,-way)
	var shop := b.die.randf()
	for i in 6:
		var p := Vector2(b.q.size.x*.2-15.5+(i%2)*3.1,(i/2-1)*3.2+.8)
		if p.x>-b.q.size.x*.26+21.: b.put("cafe",p,Vector2(0.,1.),shop)
	for side in 2:
		for x: float in [-.30,-.10,.10,.30]: b.put("bollards",Vector2(x*b.q.size.x,(side*2-1)*(b.half.y+.35)),Vector2(0.,side*2-1))
	b.put("kiosk",Vector2(b.half.x-6.,-b.half.y+12.),Vector2(-1.,0.))
	b.put("drink",Vector2(b.half.x-5.,b.half.y-14.),Vector2(-1.,0.))
	b.put("bike_rack",Vector2(b.half.x-3.,4.),Vector2(1.,0.))
	b.put("bike_rack",Vector2(b.half.x-3.,-2.),Vector2(1.,0.))
	for p: Vector2 in [Vector2(b.half.x-4.,b.half.y-4.),Vector2(-b.half.x+4.,-b.half.y+4.)]: b.put("bin",p,Vector2(0.,-signf(p.y)))
	b.put("post_box",Vector2(-b.half.x+3.,b.half.y-3.),Vector2(0.,-1.))

# Along the path that goes round it (the shader's), looking in over the grass.
static func _park(b: Block) -> void:
	for k in 8:
		var a := TAU*(k+.35)/8.
		var on := Vector2(cos(a),sin(a))*b.q.size*.33
		var way := (on/(b.q.size*b.q.size)).normalized()
		if b.bare(on+way*2.4,1.1): b.put("bench" if k%4!=3 else "picnic",on+way*2.,-way)
	for k in 3:
		var on := Vector2.from_angle(TAU*(k+.1)/3.)*b.q.size*.33
		if b.bare(on*1.09,.4): b.put("bin",on*1.09,-on.normalized())
	_behind(b,"drink",Vector2(b.half.x*.52,3.),Vector2(-1.,0.),.5)
	_behind(b,"notice",Vector2(b.half.x-6.,b.half.y-6.),Vector2(0.,1.),1.)
	_behind(b,"swing",Vector2(b.half.x*.38,-b.half.y*.42),Vector2(0.,1.),2.2)

# In one field in three somebody has been at work.
static func _field(b: Block) -> void:
	if b.towns._planned(b.q,b.cell).size()>0:
		b.put("tractor",Vector2(b.q.size.x*.32-3.,b.half.y-9.),Vector2(0.,1.))
		b.put("bales",Vector2(b.q.size.x*.32+27.,b.half.y-12.),Vector2(-1.,0.))
		return
	var die := b.die.randf()
	if die<.34: for k in 3: b.put("bales",Vector2(b.die.randf_range(-.8,.8),b.die.randf_range(-.7,.7))*b.half,Vector2.from_angle(b.die.randf()*TAU))
	elif die<.42: b.put("tractor",Vector2(b.die.randf_range(-.5,.5)*b.half.x,b.half.y-6.),Vector2(0.,1.))
