class_name Carriage
extends Node3D

# The maglev: three cars round a guideway, the middle one walkable. Metres from the middle
# of its floor, -z the way the line runs, its doors on the -x side, which is the platform's at every
# station. lay() puts the same walls and seats into whatever place she is walking in; what
# is drawn is model_sources/campus/train_props.py's, in the same metres.

const Plot := preload("res://sim/expedition/plot.gd")
const Masonry := preload("res://sim/expedition/masonry.gd")
const LONG := 12.4
## Middle of each door along the car, and half its width.
const DOOR := 6.5
const WIDE := .8
const HIGH := 2.12
const WALL := 1.56
const ROWS := [2.2,3.3,4.4,8.7,9.8,10.9]
## The window seats, facing the way of travel: along the line, and back.
const SEAT := Vector3(-1.27,0.,2.2)
## Poles stand against the seats either side of the doors, inside what stops her there: x, z.
const POLES := [Vector2(.585,4.775),Vector2(.585,8.47)]
## Its own finishes (Finishes) and models (assets/campus/props/).
const FINISHES := {
	# The cabin, under the ceiling's two strips, which its shaders add up.
	"car_wall": {"shader": "cabin_side", "map": "paint", "depth": 0., "tint": "c4c2bd", "gloss": .50, "middle": Crescent.DOCK, "fill": FILL, "filled": Campus.FILL},
	"car_low": {"shader": "cabin_side", "map": "vinyl", "tint": "85878a", "gloss": .56, "relief": .35, "depth": .5, "tile": .3, "middle": Crescent.DOCK, "fill": FILL, "filled": Campus.FILL},
	"car_ceil": {"shader": "cabin_over", "map": "acoustic", "tint": "c8c6c1", "gloss": .74, "tile": .3, "middle": Crescent.DOCK, "fill": FILL, "filled": Campus.FILL},
	"car_sill": {"shader": "cabin_side", "map": "paint", "tint": "8f9294", "gloss": .42, "bare": ["b9b8b4",.3], "middle": Crescent.DOCK, "fill": FILL, "filled": Campus.FILL},
	"car_poly": {"shader": "cabin", "map": "vinyl", "tint": "363b41", "gloss": .52, "relief": .3, "depth": .5, "tile": .2, "bare": ["5d6269",.35], "middle": Crescent.DOCK},
	"car_shell": {"shader": "cabin", "map": "paint", "tint": "8d9295", "gloss": .40, "bare": ["a8acad",.3], "middle": Crescent.DOCK},
	"car_cloth": {"shader": "cabin", "map": "car_moquette", "tile": .24, "tint": "3f5a70", "gloss": .94, "spec": .2, "depth": 1., "relief": 2., "middle": Crescent.DOCK},
	"car_piping": {"shader": "cabin", "map": "cloth", "tint": "a4562f", "gloss": .8, "spec": .25, "middle": Crescent.DOCK},
	"car_vinyl": {"shader": "cabin", "map": "vinyl", "tint": "30373f", "gloss": .50, "tile": .3, "bare": ["4a525b",.4], "middle": Crescent.DOCK},
	"car_carpet": {"shader": "cabin", "map": "carpet", "tint": "59656e", "gloss": .98, "spec": .15, "middle": Crescent.DOCK},
	"car_sheet": {"shader": "cabin", "map": "car_fleck", "tile": .5, "tint": "6a6e71", "gloss": .50, "depth": 1., "middle": Crescent.DOCK},
	"car_studs": {"shader": "cabin", "map": "rubber", "depth": 2.4, "tint": "5c6166", "gloss": .66, "middle": Crescent.DOCK},
	"car_sign": {"shader": "cabin", "map": "paint", "tint": "d2d0ca", "gloss": .45, "middle": Crescent.DOCK},
	"car_red": {"shader": "cabin", "map": "paint", "tint": "9e2a22", "gloss": .38, "middle": Crescent.DOCK},
	"car_go": {"shader": "cabin", "map": "paint", "tint": "2f8a57", "gloss": .35, "middle": Crescent.DOCK},
	"car_nosing": {"shader": "cabin", "map": "rubber", "tile": .12, "tint": "b98a2c", "gloss": .7, "relief": .6, "middle": Crescent.DOCK},
	"car_grille": {"shader": "cabin", "map": "acoustic", "tile": .10, "tint": "3a3f45", "gloss": .5, "middle": Crescent.DOCK},
	"car_steel": {"map": "paint", "tint": "a9b4bb", "gloss": .24, "metal": 1., "depth": .4, "swing": .6},
	"car_alu": {"map": "paint", "tint": "98a3ab", "gloss": .42, "metal": 1., "depth": .4},
	# Outside: enamel under lacquer, dark glass, and what runs in the weather below.
	"car_body": {"map": "paint", "tint": "d0cdc7", "gloss": .42, "swing": .5, "drift": .02, "vary": .01, "coat": .9, "coat_rough": .05},
	"car_stripe": {"map": "paint", "tint": "b8501d", "gloss": .42, "swing": .5, "drift": .02, "vary": .01, "coat": .9, "coat_rough": .05},
	"car_roof": {"map": "paint", "tint": "bab9b5", "gloss": .55, "drift": .08, "vary": .03, "grime": .10},
	"car_skirt": {"map": "paint", "tint": "757b81", "gloss": .50, "drift": .08, "vary": .04, "grime": .10},
	"car_tint": {"map": "paint", "tint": "181c21", "gloss": .09, "swing": .05, "depth": 0., "relief": .1, "drift": 0., "vary": 0., "spec": .25},
	"car_screen": {"map": "paint", "tint": "20272f", "gloss": .04, "swing": .05, "depth": 0., "relief": .1, "drift": 0., "vary": 0., "spec": .7},
	"car_ink": {"map": "paint", "tint": "24282d", "gloss": .45},
	"car_rubber": {"map": "paint", "tint": "1f2225", "gloss": .72, "spec": .35},
	"car_bellows": {"map": "vinyl", "tint": "2b2e32", "gloss": .72, "spec": .35},
	"car_under": {"map": "paint", "tint": "41464c", "gloss": .58, "drift": .10, "grime": .25, "bare": ["70757a",.3]},
	"car_magnet": {"map": "paint", "tint": "585047", "gloss": .55, "drift": .10, "grime": .25, "bare": ["8a7f70",.3]},
	"car_lamp": {"light": Color(1.9,1.68,1.36)},
	"car_head": {"light": Color(2.6,2.5,2.2)},
	"car_tail": {"light": Color(1.9,.10,.05)},
	"car_pane": {"shader": "window", "tint": "9fb4bd", "veil": .10, "haze": .05},
	"car_shade": {"map": "paint", "tint": "808080"},
}
## What the car's own surfaces send back into it.
const FILL := Color(1.,.97,.94)
const PROPS: Array[String] = ["car_skin_r","car_skin_l","car_lining_r","car_lining_l","car_ceiling","car_signs","car_leaf","car_leaf_shade","car_panes","car_leaf_pane","car_roof",
	"car_floor","car_pole","car_seat","car_seat_far","car_end","car_gangway","car_nose","car_face","car_no1","car_no2","car_no3","car_bogie","car_shade","car_nose_shade"]
## Seats further off than this are drawn from a coarser model, m.
const FAR := 6.5
## Where the outer glass is at a side board's height, across and up, m, and how far it leans in there, rad.
const SIDE := Vector3(1.631,1.90,0.203)
const HALF_TURN := Basis(Vector3(-1.,0.,0.),Vector3.UP,Vector3(0.,0.,-1.))

var campus: Campus
var ends: Array[Node3D] = []
var doors: Array[Node3D] = []
var boards: Array[Label3D] = []
## What cannot be seen from in the cabin.
var outside := Node3D.new()
var _faces: Array[MeshInstance3D] = []
var _gear: Array[Node3D] = []
var _shades: Array[Node3D] = []
var _sides: Array[Label3D] = []
var _docked := true

## The middle car's blocks. `p` faces the platform: its w is the car's -x and its u the car's z.
static func lay(p: Plot) -> void:
	for u: Vector2 in [Vector2(-LONG,-DOOR-WIDE),Vector2(-DOOR+WIDE,DOOR-WIDE),Vector2(DOOR+WIDE,LONG)]:
		p.block(u,Vector2(0.,2.6),Vector2(WALL,WALL+.18),"")
	p.block(Vector2(-LONG,LONG),Vector2(0.,2.6),Vector2(-WALL-.18,-WALL),"")
	p.pair(Vector2(LONG-.2,LONG),Vector2(0.,2.6),Vector2(-WALL,WALL),"")
	p.block(Vector2(-LONG,LONG),Vector2(2.40,2.5),Vector2(-WALL,WALL),"",false)
	for at: float in ROWS:
		for side: float in [-1.,1.]:
			for w: Vector2 in [Vector2(.60,1.50),Vector2(-1.50,-.60)]:
				p.block(Vector2(side*at-.24,side*at+.24),Vector2(0.,.44),w,"")
				# Every row faces the middle of the car.
				var back := side*(at+.29)
				p.block(Vector2(back-.05,back+.05),Vector2(0.,1.14),w,"",true,false)
	for u: float in [-DOOR,DOOR]:
		var gate := p.gate(u,WALL+.09,WIDE,HIGH)
		gate.kind = "car"
	p.floor_(Vector2(-LONG+.3,LONG-.3),Vector2(-WALL,WALL))
	p.room(Vector2(-LONG,LONG),2.4,Vector2(-WALL,WALL))

static func _mirror(half: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(half.size()-1,-1,-1): out.append(Vector2(-half[i].x,half[i].y))
	return out

## `finish_` is the campus's own, whose models these are.
func _init(finish_: Callable) -> void:
	campus = finish_.get_object()
	name = "Train"
	add_child(outside)
	for id: String in ["car_skin_r","car_skin_l","car_roof","car_no2"]: _put(id,outside)
	for id: String in ["car_lining_r","car_lining_l","car_ceiling","car_floor"]: _put(id,self)
	_put("car_panes",self).layers = Masonry.GLASS
	_shade("car_shade",self)
	for side: float in [-1.,1.]:
		var turned := Transform3D(Basis.IDENTITY if side>0. else HALF_TURN,Vector3.ZERO)
		_put("car_end",self,turned)
		_put("car_gangway",outside,turned)
		var signs := _put("car_signs",self,Transform3D(Basis.IDENTITY,Vector3(0.,0.,side*DOOR)))
		# Lettering loses its shape long before anything else does.
		signs.lod_bias = 6.
		signs.visibility_range_end = 14.
	_seats()
	_bogies(outside,0.,8)
	add_child(Campus.probe(AABB(Vector3(-WALL,-.05,-LONG),Vector3(2.*WALL,2.75,2.*LONG)),FILL))
	for side: float in [-1.,1.]:
		var car := Node3D.new()
		car.name = "Front" if side<0. else "Rear"
		var turned := Transform3D(Basis.IDENTITY if side<0. else HALF_TURN,Vector3.ZERO)
		var body := Node3D.new()
		body.name = "Body"
		car.add_child(body)
		for id: String in ["car_nose","car_no1" if side<0. else "car_no3"]: _put(id,body,turned)
		_faces.append(_put("car_face",body,turned))
		var shade := _shade("car_nose_shade",car)
		shade.transform = turned
		_shades.append(shade)
		_bogies(body,side*-3.6,5)
		car.position.z = side*(2.*LONG+.5)
		add_child(car)
		ends.append(car)
	_leaves()
	_lead(-1.)
	for side: float in [-1.,1.]:
		boards.append(_board(self,Transform3D(Basis(Vector3.UP,PI if side>0. else 0.),Vector3(0.,2.115,side*(LONG-.235)))))
		# Behind the glass left of each door, which leans in at this height.
		_sides.append(_board(outside,Transform3D(Basis(Vector3.UP,-PI*.5)*Basis(Vector3.RIGHT,-SIDE.z),Vector3(-SIDE.x-.004,SIDE.y,side*DOOR-1.2))))
	for board in _sides: board.pixel_size = .0011
	say("Crescent line")

func _board(into: Node3D, at: Transform3D) -> Label3D:
	var board := Label3D.new()
	board.font = HudTheme.font("disp",500)
	board.font_size = 56
	board.pixel_size = .0014
	board.outline_size = 0
	board.modulate = Color(1.5,1.18,.75)
	board.shaded = false
	board.transform = at
	into.add_child(board)
	return board

func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam==null: return
	var p := global_transform.affine_inverse()*cam.global_position
	var out := absf(p.x)>1.66 or absf(p.z)>LONG or p.y<-.1 or p.y>2.6
	outside.visible = out
	for car in ends: car.get_node("Body").visible = out
	# On the ride there is nothing for the end cars to shade that a passenger can see.
	for shade in _shades: shade.visible = out or _docked

# A model of this car's. Only the coarse ones from _shade() throw a shadow.
func _put(id: String, into: Node3D, at := Transform3D.IDENTITY) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = id.to_pascal_case()
	node.mesh = campus.models[id]
	node.transform = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	into.add_child(node)
	return node

func _shade(id: String, into: Node3D) -> MeshInstance3D:
	var node := _put(id,into)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return node

# Copies of the models in `rows`, whose places are measured from `at`.
func _many(rows: Array[Dictionary], into: Node3D, at: Vector3) -> Node3D:
	var group := Node3D.new()
	group.position = at
	into.add_child(group)
	campus.stand(rows,group)
	for node: GeometryInstance3D in group.get_children(): node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return group

# Pairs of seats with the aisle on their left as modelled, and on their right in a mirror, and the poles.
func _seats() -> void:
	for flip: float in [1.,-1.]:
		var half := Node3D.new()
		half.name = "Seats" if flip>0. else "SeatsMirrored"
		half.scale.x = flip
		add_child(half)
		for side: float in [-1.,1.]:
			var turn := Basis.IDENTITY if side>0. else HALF_TURN
			for k in 2:
				var middle: float = ROWS[3*k+1]
				var here := Vector3(side*1.045,0.,side*middle)
				_many([{"id": "car_pole", "at": Transform3D(turn,Vector3(side*(POLES[k].x-1.045),0.,side*(POLES[k].y-middle)))}],half,here)
				for id: String in ["car_seat","car_seat_far"]:
					var rows: Array[Dictionary] = []
					for i in 3: rows.append({"id": id, "at": Transform3D(turn,Vector3(0.,0.,side*(ROWS[3*k+i]-middle)))})
					for node: GeometryInstance3D in _many(rows,half,here).get_children():
						if id=="car_seat": node.visibility_range_end = FAR
						else: node.visibility_range_begin = FAR

func _bogies(into: Node3D, from: float, count: int) -> void:
	var rows: Array[Dictionary] = []
	for i in count: rows.append({"id": "car_bogie", "at": Transform3D(Basis.IDENTITY,Vector3(0.,0.,3.04*(i-.5*(count-1))))})
	_gear.append(_many(rows,into,Vector3(0.,0.,from)))

func _leaves() -> void:
	for u: float in [-DOOR,DOOR]:
		for side: float in [-1.,1.]:
			var node := Node3D.new()
			node.name = "Leaf"
			_put("car_leaf",node)
			_shade("car_leaf_shade",node)
			_put("car_leaf_pane",node).layers = Masonry.GLASS
			node.set_meta("rest",Vector2(u,side))
			add_child(node)
			doors.append(node)
	slide([] as Array[Precinct.Gate])

## Put the doors where their gates have them. They hang inside the skin.
func slide(gates: Array[Precinct.Gate]) -> void:
	for node in doors:
		var rest: Vector2 = node.get_meta("rest")
		var open := 0.
		for gate in gates:
			if absf(gate.at.z-Crescent.DOCK.z-rest.x)<.1: open = gate.open
		node.position.z = rest.x+rest.y*(WIDE*.5+open*WIDE)

func say(text: String) -> void:
	for board in boards: board.text = text
	for board in _sides: board.text = text.get_slice("   ",0)

## Put the end cars where they are on a ride, or in line at a platform when there is none.
func follow(trip: Expedition.Trip) -> void:
	var s: float = 0. if trip==null else trip.along()
	var line: Crescent.Line = Crescent.leg(home) if trip==null else trip.line()
	var at := Expedition.Trip.trail(line,s)
	for i in 2: ends[i].transform = at[i]
	if trip!=null: _lead(-1. if trip.ahead() else 1.)
	# A platform hides what runs below its edge.
	_docked = trip==null or s<=0. or s>=line.length
	for node in _gear: node.visible = not _docked

## The station it stands at.
var home := "terrace"

# White lamps ahead and red behind. `way` is -1 toward Launch.
func _lead(way: float) -> void:
	for i in 2:
		var ahead := (i==0)==(way<0.)
		var face := _faces[i]
		for k in face.mesh.get_surface_count():
			var id := face.mesh.surface_get_material(k).resource_name
			if id in ["car_head","car_tail"]: face.set_surface_override_material(k,null if (id=="car_head")==ahead else campus.finishes.car_tint)
