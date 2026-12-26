class_name TownView
extends Node3D

# How the towns are drawn, a quarter at a time and each in tiles: near by the buildings as plain solids (TownKit), further off
# one box for each part of one, all of a tile's in a single draw. A tile goes from one to the other as a whole, by
# how far its middle is (_turn_over). What is far enough behind the haze is left out. The few round the eye are models with
# every window and door in them, which take the plain ones' places one by one (tend).

const Masonry := preload("res://sim/expedition/masonry.gd")
const Garden := preload("res://sim/expedition/garden.gd")
const TILE := 230.
## How far from a tile's middle its buildings are drawn as they are, its boxes, its trees, and what stands on its pavements, m.
const NEAR := 420.
const FAR := 14000.
const LEAVES := 1500.
const SMALL := 330.
## Trees nearer than this are models.
const TRUNK := 55.

## Anything as wide as WIDE along its street is drawn as it is so far instead: there are few of them, and people know their roofs.
const WIDE := 85.
const LARGE := 2600.
## How long a tile takes to go over from the one to the other, s, and how much nearer it has to be again to go back, m.
const TURN := .7
const BACK := 12.
## How much further or nearer than that all of it is, which the graphics settings choose (stretch).
static var detail := 1.
## Whether the buildings round the eye are models. Only the tool that times them turns it off.
static var modelled := true

var campus: Campus
var id := ""
# What goes over from buildings to boxes at a distance: [its middle, that distance, its buildings, its boxes, how far it has gone over
# from 0 to 1 or -1 before it is first seen].
var _turns: Array[Array] = []
var _from := Vector3.INF
## Rotors that the wind turns.
var rotors: Array[Node3D] = []
var trunks := PackedVector3Array()
# Every tree by the patch it stands in, and the few near the eye, which are models: a set for each kind, filled anew as the eye
# goes from one stride to the next. Set out for good they would be thousands of nodes.
const STEP := 60.
const STRIDE := 16.
## How near a building's walls are to the eye for its full model to be there, for its lighter one, and what stands about for, m.
const FULL := 26.
const LIGHT := 95.
const ABOUT := 120.
const PACE := 6.
var _stems := {}
var _grove := {}
var _tended := Vector2i(1<<20,0)
# Every building and thing by the patches it stands in, each [name, its place undone, the box it fills, its row of a MultiMesh, the plain
# model's MultiMesh or null, which one of that it is, what it is called if it is a car], and those whose plain model is put away.
var _stands := {}
var _about: Array[Array] = []
var _close := {}
var _away := {}
var _paced := Vector3.INF
# Which of the parked cars were away when it was last looked at (Towns.told).
var _told := 0

func _init(for_: Campus, id_: String) -> void:
	campus = for_
	id = id_
	name = id_.capitalize()

## A quarter, or what stands by itself ("land"). Safe on a worker thread.
static func draw(for_: Campus, id_: String) -> Node3D:
	var out := TownView.new(for_,id_)
	if id_=="land": out._land()
	else:
		for q in Towns.held().quarters:
			if q.id==id_: out._quarter(q)
	out.set_meta("trunks",out.trunks)
	return out

func _quarter(q: Towns.Quarter) -> void:
	var tiles := {}
	for cell: Vector2i in q.ground: tiles.get_or_add(Vector2i((Vector2(cell)*q.pitch/TILE).floor()),[]).append(cell)
	var mat: Material = campus.finishes.town
	for tile: Vector2i in tiles: _tile(q,tiles[tile],mat)

func _tile(q: Towns.Quarter, cells: Array, mat: Material) -> void:
	var towns := Towns.held()
	var near := {}
	var first := _about.size()
	# The boxes of the ordinary ones and of the large.
	var far: Array[PackedFloat32Array] = [PackedFloat32Array(),PackedFloat32Array()]
	var box := AABB()
	var leaves := Garden.Thicket.new()
	var posts := PackedFloat32Array()
	var panels := PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([q.id,cells[0]])
	var country := Country.held()
	for cell: Vector2i in cells:
		var mid := q.middle(cell)
		var here := AABB(Vector3(mid.x,country.at(mid),mid.y),Vector3.ZERO).grow(.5*q.size.length())
		box = here if box.size==Vector3.ZERO else box.merge(here)
		for lot in towns.lots(q,cell):
			var shape := TownKit.model(lot.id)
			var pose := lot.pose(q)
			var style: int = TownKit.row(lot.id)[2]
			var rows: PackedFloat32Array = near.get_or_add(lot.id,PackedFloat32Array())
			_note(lot.id,pose,Color(style,lot.paint,lot.seed,1.),shape.bounds(),lot.id,rows.size()/16)
			_put(rows,pose,Color(style,lot.paint,lot.seed,1.))
			for mass: Array in shape.masses:
				var b: AABB = mass[0]
				var turned := Basis(Vector3.UP,PI*.5)*Basis.from_scale(Vector3(b.size.z,b.size.y,b.size.x)) if mass[5] else Basis.from_scale(b.size)
				var to := pose*Transform3D(turned,Vector3(b.get_center().x,b.position.y,b.get_center().z))
				var lid: int = mass[4] if mass[4]>0 or not shape.slate else TownKit.SLATED
				_put(far[1 if _large(lot.id) else 0],to,Color(mass[2]+lid,lot.paint+mass[3],lot.seed,mass[1]))
				box = box.merge(AABB(to.origin,Vector3(0.,b.size.y+float(mass[1]),0.)))
		var about := towns.things(q,cell)
		for n in about.size():
			var lot := about[n]
			_note(lot.id,lot.pose(q),Color(TownKit.row(lot.id)[2],lot.paint,lot.seed,1.),TownKit.model(lot.id).bounds(),null,0,Towns.name_of(q,cell,n) if TownStreet.DRIVEN.has(lot.id) else "")
		for row: Array in towns.trees(q,cell):
			var at: Vector2 = row[1]
			var big: float = row[2]
			var to := Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*big*rng.randf_range(.9,1.1)),Vector3(at.x,country.at(at)-Garden.SUNK,at.y))
			if row[0]=="shrub_a":
				leaves.add(row[0],to,0.,rng)
				continue
			trunks.append(Vector3(at.x,at.y,Garden.KINDS[row[0]].stem*big))
			var kind: String = row[0]+"_mid" if str(row[0]).begins_with("tree") else row[0]
			_stems.get_or_add(Vector2i((at/STEP).floor()),[]).append([kind,to])
			leaves.add(row[0],to,TRUNK,rng)
		for p in towns.lamps(q,cell):
			var to := Transform3D(Basis.IDENTITY,Vector3(p.x,country.at(p),p.y))
			_note("lamp_post",to,Color(0.,0.,0.,1.),POST,"lamp_post",posts.size()/16)
			_put(posts,to,Color(0.,0.,0.,1.))
			trunks.append(Vector3(p.x,p.y,.08))
		if q.ground[cell]==Towns.PANELS: _panels(q,cell,panels)
	# What is large is large from further off.
	var turn := NEAR+maxf(0.,Vector2(box.size.x,box.size.z).length()*.5-190.)*1.3
	var whole: Array[Array] = [[],[]]
	for id_: String in near:
		var many := _many(TownKit.model(id_).mesh,near[id_],box,mat,"Near",0.,0.,true)
		_plain(first,id_,many)
		whole[1 if _large(id_) else 0].append(get_child(-1))
	for k in 2:
		if not far[k].is_empty(): _many(_box(),far[k],box,mat,"Far",0.,FAR,false)
		if not far[k].is_empty() or not whole[k].is_empty(): _turns.append([box.get_center(),[turn,maxf(turn,LARGE)][k],whole[k],null if far[k].is_empty() else get_child(-1),-1.])
	if not posts.is_empty(): _plain(first,"lamp_post",_many(_post(),posts,box,mat,"Lamps",0.,SMALL,false))
	if not panels.is_empty(): _many(_panel(),panels,box,mat,"Panels",0.,LEAVES,false)
	if not leaves.data.is_empty():
		var node := leaves.node(campus.finishes.green_far)
		node.name = "Leaves"
		node.set_meta("part","Leaves")
		# Its cards stand up in the shader, so its box has to be told.
		node.custom_aabb = box
		_reach(node,0.,LEAVES)
		add_child(node)

static func _large(id_: String) -> bool:
	return TownKit.row(id_)[3]>=WIDE

func _put(into: PackedFloat32Array, t: Transform3D, own: Color) -> void:
	for i in 3: into.append_array([t.basis.x[i],t.basis.y[i],t.basis.z[i],t.origin[i]])
	into.append_array([own.r,own.g,own.b,own.a])

func _many(mesh: Mesh, data: PackedFloat32Array, box: AABB, mat: Material, name_: String, from: float, to: float, shadow: bool) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = mesh
	many.instance_count = data.size()/16
	many.buffer = data
	var node := MultiMeshInstance3D.new()
	node.name = name_
	# Of siblings with one name all but the first are renamed.
	node.set_meta("part",name_)
	node.multimesh = many
	node.material_override = mat
	# All of a tile's share one box, so that one takes over just where another ends.
	node.custom_aabb = box
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_reach(node,from,to)
	add_child(node)
	return many

const POST := AABB(Vector3(-.3,0.,-.3),Vector3(.6,5.1,.6))
# Remember where something stands that has a model of its own near by, and the numbers that an instance of it has. `plain` is the
# MultiMesh of its plain one, or a name for that while it is not made yet, and `which` its place in it.
func _note(id_: String, pose: Transform3D, own: Color, box: AABB, plain: Variant, which: int, car := "") -> void:
	var data := PackedFloat32Array()
	_put(data,pose,own)
	var at := pose*box
	var i := _about.size()
	_about.append([id_,pose.affine_inverse(),box,data,plain,which,car])
	for x in range(floori(at.position.x/STEP),floori(at.end.x/STEP)+1):
		for y in range(floori(at.position.z/STEP),floori(at.end.z/STEP)+1): _stands.get_or_add(Vector2i(x,y),PackedInt32Array()).append(i)

# The plain model that some from the `first` on wait for is made.
func _plain(first: int, id_: String, many: MultiMesh) -> void:
	for i in range(first,_about.size()): if _about[i][4] is String and _about[i][4]==id_: _about[i][4] = many

# From and to how far it is drawn, as it is at a detail of 1.
func _reach(node: GeometryInstance3D, from: float, to: float) -> void:
	node.set_meta("reach",Vector2(from,to))
	_stretch(node)

static func _stretch(node: GeometryInstance3D) -> void:
	var reach: Vector2 = node.get_meta("reach")
	node.visibility_range_begin = _at(reach.x)
	node.visibility_range_end = _at(reach.y)

# A tile is 230 m across, so however little detail there is the one she stands in is whole.
static func _at(d: float) -> float:
	return 0. if d==0. else maxf(d*detail,250.)

## Show each tile as buildings (0), as boxes (1), some of each, or by how far it is (-1). Only the picture tool asks for the others.
static var shown := -1.

# Each tile's buildings or its boxes. One that has just come to its distance goes over in a moment, dot by dot, so that no roof leaps.
func _turn_over(home: Vector3, dt: float) -> void:
	# A cut to somewhere else shows what is there at once.
	var cut := dt<=0. or home.distance_squared_to(_from)>3600.
	_from = home
	for row: Array in _turns:
		var was: float = row[4]
		var far_: float = home.distance_to(row[0])
		var goal := shown if shown>=0. else 1. if far_>_at(row[1])-(BACK if was>=.5 else 0.) else 0.
		if was==goal: continue
		var now := goal if cut or was<0. or shown>=0. else move_toward(was,goal,dt/TURN)
		row[4] = now
		var on := now>0. and now<1.
		for node: GeometryInstance3D in row[2]:
			node.visible = now<1.
			node.material_override = campus.finishes.town_fading if on else campus.finishes.town
			if on: node.set_instance_shader_parameter("gone_over",now)
		if row[3]==null: continue
		row[3].visible = now>0.
		row[3].material_override = campus.finishes.town_fading if on else campus.finishes.town
		if on: row[3].set_instance_shader_parameter("gone_over",now-1.)

## Have the trees and the buildings round an eye at `home` as models.
func tend(home: Vector3, dt := 0.) -> void:
	_turn_over(home,dt)
	_draw_near(home)
	var eye := Vector2(home.x,home.z)
	var here := Vector2i((eye/STRIDE).floor())
	if here==_tended or _stems.is_empty(): return
	_tended = here
	const REACH := TRUNK+STRIDE*1.5
	var rows := {}
	var from := Vector2i(((eye-Vector2.ONE*REACH)/STEP).floor())
	var to := Vector2i(((eye+Vector2.ONE*REACH)/STEP).floor())
	for x in range(from.x,to.x+1):
		for y in range(from.y,to.y+1):
			for row: Array in _stems.get(Vector2i(x,y),[]):
				var t: Transform3D = row[1]
				if Vector2(t.origin.x,t.origin.z).distance_squared_to(eye)<REACH*REACH: rows.get_or_add(row[0],[]).append(t)
	for kind: String in _grove: if not rows.has(kind): _grove[kind].visible = false
	for kind: String in rows:
		if not _grove.has(kind):
			var node := MultiMeshInstance3D.new()
			node.name = "Tree"+kind.capitalize().replace(" ","")
			node.multimesh = MultiMesh.new()
			node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			node.multimesh.mesh = campus.models[kind]
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.set_meta("part","Tree")
			add_child(node)
			_grove[kind] = node
		var data := PackedFloat32Array()
		for t: Transform3D in rows[kind]:
			for i in 3: data.append_array([t.basis.x[i],t.basis.y[i],t.basis.z[i],t.origin[i]])
		var many: MultiMesh = _grove[kind].multimesh
		many.instance_count = rows[kind].size()
		many.buffer = data
		_grove[kind].visible = true

# The buildings whose walls are near an eye at `home` in full, those a little further off lighter, and the plain ones put away
# that they stand for.
func _draw_near(home: Vector3) -> void:
	var towns := Towns.held()
	if home.distance_squared_to(_paced)<PACE*PACE and _told==towns.told or _about.is_empty(): return
	_paced = home
	_told = towns.told
	var wide := clampf(detail,.55,1.6)
	var reach := maxf(LIGHT,ABOUT)*wide+PACE
	var rows := {}
	var stay := {}
	var seen := {}
	for x in range(floori((home.x-reach)/STEP),floori((home.x+reach)/STEP)+1):
		for y in range(floori((home.z-reach)/STEP),floori((home.z+reach)/STEP)+1):
			for i: int in _stands.get(Vector2i(x,y),PackedInt32Array()):
				if seen.has(i): continue
				seen[i] = true
				var row := _about[i]
				if not modelled or not campus.close.has(row[0]) or towns.missing.has(row[6]): continue
				var box: AABB = row[2]
				var p: Vector3 = row[1]*home
				var gap := p.distance_to(p.clamp(box.position,box.end))
				if gap>(LIGHT if row[4]!=null else ABOUT)*wide: continue
				var key := [row[0],0 if gap<FULL*wide else 1,row[4]==null]
				if not rows.has(key): rows[key] = PackedFloat32Array()
				rows[key].append_array(row[3])
				if row[4]!=null: stay[i] = true
	for i: int in _away: if not stay.has(i): (_about[i][4] as MultiMesh).set_instance_custom_data(_about[i][5],_own(i,1.))
	for i: int in stay: if not _away.has(i): (_about[i][4] as MultiMesh).set_instance_custom_data(_about[i][5],_own(i,-1.))
	_away = stay
	for key: Array in _close: if not rows.has(key): _close[key].visible = false
	for key: Array in rows:
		if not _close.has(key):
			var node := MultiMeshInstance3D.new()
			node.name = (str(key[0])+("_full" if key[1]==0 else "_light")).to_pascal_case()
			node.multimesh = MultiMesh.new()
			node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			node.multimesh.use_custom_data = true
			node.multimesh.mesh = campus.close[key[0]][key[1]]
			node.material_override = campus.finishes.town
			# The plain model throws the shadow of a light one, and the light one that of a full one. What has no plain one throws its own.
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if key[1]==1 and key[2] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.set_meta("part","Close")
			add_child(node)
			_close[key] = node
			if key[1]==0:
				var shade := MultiMeshInstance3D.new()
				shade.name = node.name+"Shade"
				shade.multimesh = node.multimesh.duplicate()
				shade.multimesh.mesh = campus.close[key[0]][1]
				shade.material_override = node.material_override
				shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				node.add_child(shade)
		for node: MultiMeshInstance3D in [_close[key]]+_close[key].get_children():
			node.multimesh.instance_count = rows[key].size()/16
			node.multimesh.buffer = rows[key]
		_close[key].visible = true

func _own(i: int, there: float) -> Color:
	var data: PackedFloat32Array = _about[i][3]
	return Color(data[12],data[13],data[14],there)

## Draw all of it this much further off, or nearer.
func stretch() -> void:
	_paced = Vector3.INF
	for node in get_children(): if node.has_meta("reach"): _stretch(node)

static var _shapes := {}
static var _lock := Mutex.new()

static func _shape(id_: String, make: Callable) -> Mesh:
	_lock.lock()
	if not _shapes.has(id_): _shapes[id_] = make.call()
	var out: Mesh = _shapes[id_]
	_lock.unlock()
	return out

static func release() -> void:
	_shapes.clear()

static func _box() -> Mesh:
	return _shape("box",TownKit.far_box)

# A street lamp: a post, an arm, and a head that shines down and nowhere else.
static func _post() -> Mesh:
	return _shape("post",func() -> Mesh:
		var s := TownKit.Shape.new()
		s.drum(Vector3(0.,-.3,0.),.075,5.2,TownKit.PLAIN,TownKit.DARK,.05,6,false)
		s.bit(AABB(Vector3(-.22,4.82,-.22),Vector3(.44,.10,.44)),TownKit.DARK)
		s.bit(AABB(Vector3(-.16,4.76,-.16),Vector3(.32,.05,.32)),Color(1.,.74,.44),TownKit.LAMP)
		s.finish()
		return s.mesh)

static func _panel() -> Mesh:
	return _shape("panel",func() -> Mesh:
		var s := TownKit.Shape.new()
		var a := Vector3(-8.2,.7,1.7)
		var b := Vector3(-8.2,2.5,-1.7)
		var long := Vector3(16.4,0.,0.)
		var n := Vector3(0.,.88,.47).normalized()
		s.quad(a,a+long,b+long,b,n,TownKit.SOLAR,TownKit.DARK)
		s.quad(a,a+long,b+long,b,-n,TownKit.PLAIN,TownKit.CONCRETE)
		for x: float in [-6.,0.,6.]: s.box(AABB(Vector3(x-.06,-1.,-.4),Vector3(.12,2.6,.12)),TownKit.METAL,TownKit.CONCRETE,-1,TownKit.CONCRETE,-1,false)
		s.finish()
		return s.mesh)

# Rows of panels, each length of them at the height of its own ground, looking south.
func _panels(q: Towns.Quarter, cell: Vector2i, into: PackedFloat32Array) -> void:
	var country := Country.held()
	var south := Crescent.bearing(180.)
	var turn := Basis(Vector3.UP.cross(south),Vector3.UP,south)
	var c := Vector2(cell)*q.pitch
	# Its blocks run with the parallels.
	for j in int(q.size.y/7.)-1:
		for i in int(q.size.x/17.):
			var p := q.from(c+Vector2((i+.5)*17.-q.size.x*.5+4.,(j+1.)*7.-q.size.y*.5))
			var r := turn.x
			var slope := (country.at(p+Vector2(r.x,r.z)*8.)-country.at(p-Vector2(r.x,r.z)*8.))/16.
			_put(into,Transform3D(Basis(Vector3(r.x,slope,r.z),Vector3.UP,south),Vector3(p.x,country.at(p),p.y)),Color(0.,0.,0.,1.))

# WHAT STANDS BY ITSELF

func _land() -> void:
	var country := Country.held()
	var mat: Material = campus.finishes.town
	var out := Masonry.new()
	# The wind comes from the sea.
	for km: Vector2 in Towns.WIND:
		var p := Towns.place(km)
		var way := Crescent.bearing(250.)
		var at := Transform3D(Basis(Vector3.UP.cross(way),Vector3.UP,way),Vector3(p.x,country.at(p),p.y))
		var data := PackedFloat32Array()
		_put(data,at,Color(0.,0.,0.,1.))
		var box := at*AABB(Vector3(-60.,-5.,-60.),Vector3(120.,160.,120.))
		_note("turbine",at,Color(0.,0.,0.,1.),TownKit.model("turbine").bounds(),_many(TownKit.model("turbine").mesh,data,box,mat,"Turbine",0.,FAR,false),0)
		var rotor := MeshInstance3D.new()
		rotor.name = "Rotor"
		rotor.mesh = _shape("blades",TownWorks.blades)
		rotor.material_override = mat
		rotor.transform = at*Transform3D(Basis.IDENTITY,Vector3(0.,TownWorks.HUB,2.4))
		rotor.set_meta("still",rotor.transform)
		rotor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_reach(rotor,0.,FAR)
		add_child(rotor)
		rotors.append(rotor)
		trunks.append(Vector3(p.x+way.x*-4.,p.y+way.z*-4.,2.4))
	# Pylons, and the cables that sag between each two.
	for row: Array in Towns.CABLES:
		var feet := Towns.pylons(row)
		for from in range(0,feet.size(),6):
			var data := PackedFloat32Array()
			var box := AABB(feet[from].origin,Vector3.ZERO)
			for i in range(from,mini(from+6,feet.size())):
				_put(data,feet[i],Color(0.,0.,0.,1.))
				box = box.merge(AABB(feet[i].origin,Vector3(0.,50.,0.)))
				for k: Vector2 in [Vector2(-3.,-3.),Vector2(3.,-3.),Vector2(3.,3.),Vector2(-3.,3.)]:
					var leg := feet[i]*Vector3(k.x,0.,k.y)
					trunks.append(Vector3(leg.x,leg.z,.3))
			var many := _many(_shape("pylon",_pylon),data,box.grow(12.),mat,"Pylons",0.,6000.,false)
			for i in many.instance_count: _note("pylon",feet[from+i],Color(0.,0.,0.,1.),AABB(Vector3(-3.2,0.,-3.2),Vector3(6.4,42.,6.4)),many,i)
			var wires := Masonry.new()
			for i in range(from,mini(from+6,feet.size()-1)):
				for hang: Vector2 in [Vector2(-8.4,26.),Vector2(8.4,26.),Vector2(-6.2,33.),Vector2(6.2,33.),Vector2(0.,41.)]:
					var a := feet[i]*Vector3(hang.x,hang.y,0.)
					var b := feet[i+1]*Vector3(hang.x,hang.y,0.)
					var line := PackedVector3Array()
					for k in 9: line.append(a.lerp(b,k/8.)-Vector3.UP*(7. if hang.x!=0. else 4.)*(1.-pow(k/4.-1.,2.)))
					wires.tube(line,.045,"works_dark",3)
			Roads._place(self,wires,campus,"Wires",1100.)
	for id_: String in Towns.JETTIES: _jetty(Towns.held().jetty(id_),mat)

# Half the width of a plank jetty, how far out it goes, and how far its deck is over the water.
const JETTY := Vector2(1.6,64.)
func _jetty(at: Transform3D, mat: Material) -> void:
	var s := TownKit.Shape.new()
	s.box(AABB(Vector3(-JETTY.x,-.28,-JETTY.y),Vector3(2.*JETTY.x,.28,JETTY.y+12.)),TownKit.PLAIN,TownKit.WOOD*1.5,TownKit.PLAIN,TownKit.WOOD*1.6)
	s.box(AABB(Vector3(-6.,-.28,-JETTY.y),Vector3(12.,.28,3.)),TownKit.PLAIN,TownKit.WOOD*1.5,TownKit.PLAIN,TownKit.WOOD*1.6)
	for i in 9:
		for x: float in [-JETTY.x,JETTY.x]: s.drum(Vector3(x,-7.,-i*7.6-2.),.15,7.9,TownKit.PLAIN,TownKit.WOOD*.7,.15,6,false)
	# Boats lie along it, and a few at their moorings.
	for row: Array in [[Vector3(-3.6,0.,-22.),0.,Color(.60,.59,.55)],[Vector3(3.4,0.,-38.),PI,Color(.10,.19,.26)],[Vector3(-3.4,0.,-52.),0.,Color(.34,.07,.05)],[Vector3(26.,0.,-60.),.5,Color(.60,.59,.55)],[Vector3(-30.,0.,-74.),.3,Color(.12,.24,.20)]]:
		var turn := Transform3D(Basis(Vector3.UP,row[1]),row[0]+Vector3(0.,-1.5,0.))
		for side: float in [-1.,1.]:
			var p := [Vector3(side*1.15,.75,2.8),Vector3(side*1.2,.8,-.8),Vector3(0.,1.05,-3.8),Vector3(0.,-.4,-3.),Vector3(side*.7,-.5,2.6)]
			for t: Vector3i in [Vector3i(0,1,4),Vector3i(1,3,4),Vector3i(1,2,3)]:
				var n: Vector3 = (p[t.y]-p[t.x]).cross(p[t.z]-p[t.x]).normalized()
				if n.x*side<0.: n = -n
				s.quad(turn*p[t.x],turn*p[t.y],turn*p[t.z],turn*p[t.z],turn.basis*n,TownKit.PLAIN,row[2])
		s.quad(turn*Vector3(-1.1,.55,2.8),turn*Vector3(1.1,.55,2.8),turn*Vector3(1.15,.6,-.8),turn*Vector3(-1.15,.6,-.8),Vector3.UP,TownKit.PLAIN,TownKit.WOOD*1.4)
		s.quad(turn*Vector3(-1.15,.6,-.8),turn*Vector3(1.15,.6,-.8),turn*Vector3(0.,.8,-3.7),turn*Vector3(0.,.8,-3.7),Vector3.UP,TownKit.PLAIN,TownKit.WOOD*1.4)
		var cab := turn*AABB(Vector3(-.75,.5,-1.),Vector3(1.5,1.7,1.7))
		s.bit(cab)
	s.finish()
	var data := PackedFloat32Array()
	_put(data,at,Color(0.,0.,0.,1.))
	_note("jetty",at,Color(0.,0.,0.,1.),AABB(Vector3(-6.,-2.,-JETTY.y),Vector3(12.,3.,JETTY.y+12.)),_many(s.mesh,data,at*AABB(Vector3(-36.,-8.,-90.),Vector3(72.,16.,110.)),mat,"Jetty",0.,2400.,false),0)

# A lattice of four legs drawn as the bars that show.
static func _pylon() -> Mesh:
	var s := TownKit.Shape.new()
	var grey := Color(.36,.37,.37)
	var bar := func(a: Vector3, b: Vector3, w: float) -> void:
		var d := (b-a).normalized()
		var u := d.cross(Vector3.BACK if absf(d.z)<.8 else Vector3.RIGHT).normalized()*w
		var v := d.cross(u)
		for k: Vector3 in [u,-u,v,-v]:
			var side := d.cross(k)
			s.quad(a+k-side,a+k+side,b+k+side,b+k-side,k.normalized(),TownKit.METAL,grey)
	const LEVELS := [0.,9.,17.,24.,30.,36.,42.]
	var wide := func(y: float) -> float: return lerpf(3.1,.7,minf(y/26.,1.))
	for i in 6:
		var y0: float = LEVELS[i]
		var y1: float = LEVELS[i+1]
		var a: float = wide.call(y0)
		var b: float = wide.call(y1)
		for q in 4:
			var u := Basis(Vector3.UP,q*PI*.5)
			bar.call(u*Vector3(a,y0-(1. if i==0 else 0.),a),u*Vector3(b,y1,b),.11)
			bar.call(u*Vector3(a,y0,a),u*Vector3(-b,y1,b),.055)
	for y: Vector2 in [Vector2(27.6,8.6),Vector2(34.6,6.4)]:
		for x: float in [-1.,1.]:
			bar.call(Vector3(0.,y.x+1.6,0.),Vector3(x*y.y,y.x,0.),.09)
			bar.call(Vector3(0.,y.x-.4,0.),Vector3(x*y.y,y.x,0.),.09)
			bar.call(Vector3(x*(y.y-.2),y.x,0.),Vector3(x*(y.y-.2),y.x-1.6,0.),.05)
	s.finish()
	return s.mesh

var _turned := 0.
## Once a frame: the wind in the turbines, which stand still in a calm and are feathered in a storm.
func advance(dt: float, wind: float) -> void:
	if rotors.is_empty(): return
	_turned = fposmod(_turned+dt*(clampf(wind,0.,9.)*.16 if wind>1.2 and wind<15. else .04),TAU)
	for i in rotors.size(): rotors[i].transform = rotors[i].get_meta("still")*Transform3D(Basis(Vector3.BACK,-_turned-i*1.7),Vector3.ZERO)
