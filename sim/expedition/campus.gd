class_name Campus
extends Node3D

# What the campus looks like: each area's blocks (Precinct) and what dresses them, the
# island round them (Island), the sky, the dawn light, the train and the parked shuttle.
# Drawn in the pipeline's model view in the metres of the place she is in: lay() moves
# the rest of the world to where that place sees it.

const Masonry := preload("res://sim/expedition/masonry.gd")
const Garden := preload("res://sim/expedition/garden.gd")
const Island := preload("res://sim/expedition/island.gd")
const Station := preload("res://sim/expedition/station.gd")
const Crowd := preload("res://sim/expedition/people/crowd.gd")
const SUN := Vector3(-.89,.27,-.37)
const WATER := Crescent.WATER
## How bright the light that bounces round a room is, against the lamps and the sun.
const FILL := .50
const PLANETS := ["Mercury","Venus","Earth","Mars","Jupiter","Saturn","Uranus","Neptune"]
const TINTS := ["b9a48c","f0d6a0","62a8ff","ff7a4a","e7b98a","f0dca0","9fe8ee","5c7cff"]

var ground: Terrace
var env := Environment.new()
var sun := DirectionalLight3D.new()
var table := ShaderMaterial.new()
var shuttle: CraftModel.Craft
var vehicle := {}
var berth := Node3D.new()
var finishes := {}
## Each prop's mesh, by its id.
var models := {}
var rng := RandomNumberGenerator.new()
## What each area draws, by place, in its own metres.
var areas := {}
## Each area's sliding doors: [Precinct.Gate, its two panels].
var gates := {}
var island: Island
var train: Carriage
var water: ShaderMaterial
## The direction of the sun in the metres of the place she is in.
var sun_way := SUN.normalized()
## Which place that is.
var place := "terrace"
var screens: Screens
var _noise := District.noise
var _here: Node3D
## What is drawn of the ground round the terrace.
const HILLS := Rect2(-420.,-78.,940.,622.)
var _frame := Transform3D.IDENTITY

func _init(on: Terrace) -> void:
	ground = on
	ground.campus = self
	name = "Campus"
	rng.seed = 5
	screens = Screens.new(self)
	add_child(screens)
	_stock()
	_light()
	skies = Skies.new(self)
	add_child(skies)
	_now = weakref(self)
	cars = Motorpool.new(self)
	# Asked from here and from a worker thread, so they have to be there before either.
	Trams.course()
	trams = TramView.new(self)
	water = finishes.green_sea
	island = Island.new(_finish,water)
	add_child(island)
	train = Carriage.new(_finish)
	train.position = Crescent.DOCK
	add_child(train)
	_here = _area("terrace",ground)
	var solid := Masonry.new()
	_marks(solid)
	for walk: Dictionary in Terrace.WALKS: Garden.path(walk.from,walk.to,walk.half,Crescent.LEVEL-.004,solid)
	Garden.armillary(Terrace.SPHERE+Vector3.UP*2.55,1.25,solid)
	solid.build(_here,_finish)
	_table()
	_planters()
	_part()
	_coast()
	ground.laid = true
	_outlines()
	berth.name = "Shuttle"
	_here.add_child(berth)
	add_child(cars)
	add_child(trams)
	cars.stock("terrace",ground)
	for part: Node in island.get_children()+[_here]:
		if part.has_meta("trunks"): cars.root(part.get_meta("trunks"),Transform3D.IDENTITY)
	lay(Transform3D.IDENTITY,"terrace")

func _area(id: String, on: Precinct) -> Node3D:
	var node := _compose(id,on)
	_join(id,node)
	return node

# A place's blocks, doors, lamps, trees and station, in a node of its own.
func _compose(id: String, on: Precinct) -> Node3D:
	var node := Node3D.new()
	node.name = id.to_pascal_case()
	var solid := Masonry.new()
	for b in on.blocks:
		if b.mat!="": solid.box(b.box,b.mat,.02 if b.mat in ["deck","apron","stone","roof","hedge"] else .008)
	if on.station!=null:
		Station.dress(on.station,solid)
		var plate := LaunchDress.sign_(on.title,150,.0042,Color(.20,.24,.30))
		plate.transform = on.station.frame()*Transform3D(Basis.IDENTITY,Vector3(0.,Station.TALL+.21,Station.FRONT+.215))
		node.add_child(plate)
	Garden.posts(on.posts,solid)
	solid.build(node,_finish)
	stand(on.props,node)
	if not on.trees.is_empty(): node.add_child(Garden.grove(on.trees,9))
	for room in on.rooms:
		# The docked car has its own, wherever it is.
		if not room.has_point(Crescent.DOCK+Vector3.UP): node.add_child(probe(room,Color(1.,.96,.91),on.bounce))
	for row in on.lamps: node.add_child(_lamp(row))
	var doors := []
	for gate in on.gates:
		if gate.kind=="glass": doors.append([gate,_panels(gate,node)])
	node.set_meta("doors",doors)
	return node

# A strip lights as the rectangle it is, `long` metres along x or, turned, along z; without `long`
# a lamp is a point.
static func _lamp(row: Dictionary) -> Light3D:
	var out: Light3D
	if row.has("long"):
		var strip := AreaLight3D.new()
		strip.area_size = Vector2(row.long,.14)
		strip.area_range = row.reach
		strip.area_attenuation = 1.
		strip.basis = Basis(Vector3.UP,PI*.5 if row.get("turned",false) else 0.)*Basis(Vector3.RIGHT,-PI*.5)
		strip.light_energy = row.get("power",9.)
		out = strip
	else:
		var bulb := OmniLight3D.new()
		bulb.omni_range = row.reach
		bulb.omni_attenuation = .8
		bulb.light_energy = row.get("power",1.15)
		out = bulb
	out.position = row.at
	out.light_cull_mask = 0xffffffff&~Masonry.GLASS
	out.light_color = Color(1.,.88,.72)
	return out

func _join(id: String, node: Node3D) -> void:
	add_child(node)
	areas[id] = node
	gates[id] = node.get_meta("doors",[])
	node.remove_meta("doors")
	screens.hang(ground if id=="terrace" else parks.get(id,ground),node)

# A place being made on a worker thread. The finishes and the craft's own materials are
# shared, so it is one place at a time, and finish() comes before anything else builds a craft.
class Raising:
	var id := ""
	var task := -1
	var node: Node3D = null
	func work(make: Callable) -> void:
		node = make.call()
	# Some of what it asks of the renderer is answered on this thread, so a plain wait
	# would leave each waiting for the other.
	func wait() -> void:
		while not WorkerThreadPool.is_task_completed(task):
			RenderingServer.force_sync()
			OS.delay_usec(200)
		WorkerThreadPool.wait_for_task_completion(task)

## The ground an area draws, as the triangles have it: what stands there asks this.
class Field:
	var rect := Rect2()
	var grid := Vector2i.ZERO
	var tall := PackedFloat32Array()
	## The part of it that is not drawn, where a finer one lies.
	var gap := Rect2()
	func _init(rect_: Rect2, grid_: Vector2i, tall_: PackedFloat32Array, gap_ := Rect2i()) -> void:
		rect = rect_
		grid = grid_
		tall = tall_
		var step := rect.size/Vector2(grid-Vector2i.ONE)
		gap = Rect2(rect.position+Vector2(gap_.position)*step,Vector2(gap_.size)*step)
	func at(p: Vector2) -> float:
		var g := ((p-rect.position)/rect.size*Vector2(grid-Vector2i.ONE)).clamp(Vector2.ZERO,Vector2(grid)-Vector2(1.001,1.001))
		var i := Vector2i(g)
		var f := g-Vector2(i)
		var n := i.y*grid.x+i.x
		# Each square is cut from its first corner to its last.
		if f.x>=f.y: return tall[n]+f.x*(tall[n+1]-tall[n])+f.y*(tall[n+grid.x+1]-tall[n+1])
		return tall[n]+f.y*(tall[n+grid.x]-tall[n])+f.x*(tall[n+grid.x+1]-tall[n+grid.x])

const LEGS := "leg-"
const ACADEMY := "academy"
const ROADS := "roads"
const LIFT := "lift"
const CARS := Finishes.CARS
## The towns' streets, then each quarter and what stands by itself, and each tramway.
const STREETS := "streets"
const TOWN := "town-"
const TRAMS := "tram-"
var cars: Motorpool
var trams: TramView
## The people of the places that have any.
var crowds: Array[Crowd] = []
var towns: Array[TownView] = []
var _raising: Raising = null
var _due: Array[String] = []
## Every place asked for, whether it is there yet or not.
var parks := {}
## The ground each place draws, by its id.
var fields := {}
# The same, as ground_at() asks it: [its frame undone, its rectangle, the place, its height, its middle on the map, its reach squared].
var _yonder: Array[Array] = []
# What is drawn round the terrace: its hills, the finer shore, the headland and the islet, then the land laid over the line.
var _round: Array[Field] = []
var _hump: Academy.Dress.Hump = null
# Legs of the line and roads that are there, which belong to the island.
var _laid := {}
# Files that wait to be used, null while they load, and what of an area is still to be made of them.
var _files := {}
var _shelf: Array[Callable] = []
var _stocked := {}

## Start making a place, if it is not there yet: `on` its precinct. A leg of the line, the roads and a pad have none.
func raise(id: String, on: Precinct = null) -> void:
	if on!=null:
		parks[id] = on
		on.campus = self
		# On a worker thread two might each begin to make it.
		Roads.held()
	if areas.has(id) or _laid.has(id) or _due.has(id) or _raising!=null and _raising.id==id: return
	_due.append(id)
	for vehicle in _vehicles(id): CraftAssets.preload_craft(vehicle)
	for path in _wants(id):
		if _files.has(path): continue
		_files[path] = null
		if _threaded(path): ResourceLoader.load_threaded_request(path)

func _vehicles(id: String) -> Array:
	if Crescent.PADS.has(id): return [Crescent.PADS[id].vehicle]
	return parks[id].vehicles() if parks.has(id) else []

func _wants(id: String) -> PackedStringArray:
	var out := PackedStringArray()
	if id==STREETS and not _stocked.has(id): out.append_array(TownKit.files())
	if Crescent.PADS.has(id): out.append_array(LaunchSite.files(Vehicles.get_vehicle(Crescent.PADS[id].vehicle)))
	if Crowd.PLACES.has(id) and not areas.has(id): out.append_array(Crowd.Folk.files())
	id = _stock_of(id)
	if Finishes.has(id) and not _stocked.has(id): out.append_array(Finishes.files(id))
	return out

# Whose finishes and models a place is made of: a pad is Launch's.
static func _stock_of(id: String) -> String:
	return "launch" if Crescent.PADS.has(id) else id

static func _threaded(path: String) -> bool:
	return DisplayServer.get_name()!="headless" and path.get_extension()!="gdshader"

# Have a place's files in memory, or say that they are still loading. Godot 4.7 leaks an
# object each time a load() on a worker opens a file, so the worker must find them all here.
func _loaded(id: String, now: bool) -> bool:
	for vehicle in _vehicles(id):
		if not now and not CraftAssets.arrived(vehicle): return false
		CraftAssets.craft_models_ready([vehicle])
	for path in _wants(id):
		if _files.get(path)!=null: continue
		if not _files.has(path) or not _threaded(path): _files[path] = load(path)
		elif not now and ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS: return false
		else: _files[path] = ResourceLoader.load_threaded_get(path)
	if id==STREETS and not _stocked.has(id):
		_stocked[id] = true
		for path in TownKit.files(): _shelf.append(_near_model.bind(path))
	var area := _stock_of(id)
	if Finishes.has(area) and not _stocked.has(area):
		_stocked[area] = true
		_fill(area)
	# A few of its models a frame, so that none is long.
	var since := Time.get_ticks_usec()
	while not _shelf.is_empty():
		if not now and Time.get_ticks_usec()-since>4000: return false
		(_shelf.pop_back() as Callable).call()
	return true

## Once a frame: bring in the place that is finished, or begin the next.
func attend(now := false) -> void:
	if _raising!=null:
		if _raising.task>=0:
			if not now and not WorkerThreadPool.is_task_completed(_raising.task): return
			_raising.wait()
		_settle_in(_raising.id,_raising.node)
		_raising = null
		if _due.is_empty(): _files.clear()
		lay(_frame,place)
		return
	if _due.is_empty(): return
	var id := _due[0]
	if not _loaded(id,now): return
	_due.pop_front()
	_raising = Raising.new()
	_raising.id = id
	var make := _maker(id)
	# DummyRenderer's mesh RID allocator races when headless workers build.
	if DisplayServer.get_name()=="headless": _raising.work(make)
	else: _raising.task = WorkerThreadPool.add_task(_raising.work.bind(make),false,"Expedition "+id)

func _maker(id: String) -> Callable:
	if id==ROADS: return Roads.held().draw.bind(self)
	if id==LIFT: return island.lift
	if id==STREETS: return _streets
	if id.begins_with(TOWN): return TownView.draw.bind(self,id.trim_prefix(TOWN))
	if id.begins_with(TRAMS): return TramView.track.bind(self,id.trim_prefix(TRAMS))
	if id==CARS: return func() -> Node3D: return Node3D.new()
	# The first leg is there from the start, but for what grows beside it.
	if id==LEGS+"terrace": return island.belt.bind("terrace")
	if id.begins_with(LEGS): return island.leg.bind(id.trim_prefix(LEGS))
	return _pad.bind(id) if Crescent.PADS.has(id) else _place.bind(id)

func _settle_in(id: String, node: Node3D) -> void:
	if node.has_meta("trunks"): cars.root(node.get_meta("trunks"),Crescent.frame(id))
	if id==STREETS: Towns.tell(finishes.country,node.get_meta("told"))
	if node is TownView: towns.append(node)
	if id not in [ROADS,LIFT,CARS,STREETS] and not id.begins_with(LEGS) and not id.begins_with(TOWN) and not id.begins_with(TRAMS):
		_join(id,node)
		if node.has_meta("haunts"):
			var crowd := Crowd.new(self,id,parks[id],node.get_meta("haunts"))
			node.remove_meta("haunts")
			node.add_child(crowd)
			crowds.append(crowd)
		if node.has_meta("hump"): _hump = node.get_meta("hump")
		if node.has_meta("field"):
			fields[id] = node.get_meta("field")
			var rect: Rect2 = fields[id].rect
			var mid: Vector3 = Crescent.frame(id)*Vector3(rect.get_center().x,0.,rect.get_center().y)
			_yonder.append([Crescent.frame(id).affine_inverse(),rect.grow(-1.),parks[id],mid.y,Vector2(mid.x,mid.z),rect.size.length_squared()*.25])
			parks[id].laid = true
		if parks.has(id): cars.stock("terrace" if id==ACADEMY else id,parks[id])
		return
	_laid[id] = true
	island.add_child(node)

func _streets() -> Node3D:
	var out := Node3D.new()
	out.name = "Streets"
	out.set_meta("told",Towns.held().picture())
	return out

## Begin the towns and the tramways, those nearest to a point of the terrace's metres first, and after whatever else
## has been asked for.
func settle_towns(home: Vector3) -> void:
	raise(STREETS)
	var near := []
	for q in Towns.held().quarters: near.append([q.at.distance_to(Vector2(home.x,home.z))-q.reach,TOWN+q.id])
	for l in Trams.lines(): near.append([l.point(0.).distance_to(home),TRAMS+l.id])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0]<b[0])
	for row: Array in near: raise(row[1])
	raise(TOWN+"land")

## Have one place now, ahead of the rest.
func need(id: String) -> void:
	if _due.has(id):
		_due.erase(id)
		_due.push_front(id)
	while not areas.has(id) and not _laid.has(id) and (_raising!=null or not _due.is_empty()): attend(true)

## Whether a place is there to be walked in.
func has(id: String) -> bool:
	return areas.has(id) or _laid.has(id)

## Give up what is not in the scene yet. The craft's materials are free to use after this.
func finish() -> void:
	_due.clear()
	_shelf.clear()
	if _raising!=null:
		if _raising.task>=0: _raising.wait()
		if _raising.node!=null: _raising.node.free()
		_raising = null
	# Only now is the worker done with them.
	for path: String in _files:
		if _files[path]==null and _threaded(path): ResourceLoader.load_threaded_get(path)
	_files.clear()

## What stops her round `home` that was not built here: cars, trams and people, for the place she is in (Precinct.movers).
func movers(home: Vector3) -> Array[Array]:
	var out := cars.round_her(home,_frame)+trams.round_her(home,_frame,skies.clock)
	for crowd in crowds: out.append_array(crowd.round_her(home,_frame))
	return out

func masonry() -> Masonry:
	return Masonry.new()

func _place(id: String) -> Node3D:
	var on: Precinct = parks[id]
	var node := _compose(id,on)
	on.dress(self,node)
	if Crowd.PLACES.has(id): node.set_meta("haunts",Crowd.prepare(id,on))
	return node

# What each area is from far off, until it is near and built.
func _outlines() -> void:
	for id: String in Finishes.AREAS: island.outline(id,Finishes.script_of(id).FAR)

# A launch complex as flights have it, with its rocket, from the top of its mound.
func _pad(id: String) -> Node3D:
	var pad: Dictionary = Crescent.PADS[id]
	var craft_spec: Dictionary = Vehicles.get_vehicle(pad.vehicle)
	var craft := CraftModel.build_craft(craft_spec)
	var tall: float = craft.height
	if tall==0.:
		for s: Dictionary in craft_spec.stages: tall += float(s.L)
	var site := LaunchSite.create_launch_site(craft_spec,tall,null,craft.group)
	var deck := PadDeck.new(id)
	var node := _compose(id,deck)
	site.steam.free()
	site.group.position.y = site.deck_height
	craft.group.position.y = site.deck_height
	node.add_child(site.group)
	node.add_child(craft.group)
	LaunchDress.weather(self,site.group,craft.group)
	var out := Masonry.new()
	LaunchDress.pad(out,Transform3D(Basis(Vector3.UP,PI*.5),PadDeck.VAN))
	LaunchDress.apparatus(self,id,node,out)
	out.build(node,_finish)
	return node

## The station whose train she would take from here.
var home_stop := "terrace"

## Draw everything from a place whose metres are `frame` in the terrace's. `id` is the area
## it is at, or "" on the way between them.
func lay(frame: Transform3D, id: String) -> void:
	place = id
	_frame = frame
	var back := frame.affine_inverse()
	island.transform = back
	cars.transform = back
	trams.transform = back
	for key: String in areas:
		areas[key].transform = Transform3D.IDENTITY if key==id else back*Crescent.frame(key)
		# A probe that moves is taken again, six more views of everything, and under way they all move.
		for eye_: ReflectionProbe in areas[key].find_children("*","ReflectionProbe",false,false): eye_.visible = key==id or key==ACADEMY and id=="terrace"
	if Crescent.STOPS.has(id): home_stop = id
	elif Crescent.PADS.has(id): home_stop = "launch"
	elif id=="summit": home_stop = "research"
	# The sea goes with her; its waves stay on the map.
	island.sea.position = Vector3(frame.origin.x,WATER,frame.origin.z)
	water.set_shader_parameter("middle",Vector2(frame.origin.x,frame.origin.z))
	water.set_shader_parameter("home",frame.basis)
	face(_sunward)
	env.sky_rotation = back.basis.get_euler()
	RenderingServer.global_shader_parameter_set("crescent_roof_at",Vector4(1e6,1e6,.001,.001))
	_cover(id if id!="" else "way")
	stand_train()
	_settle()

## Turn the light to come from `way`, which is in the terrace's metres.
func face(way: Vector3) -> void:
	_sunward = way
	sun_way = (_frame.basis.inverse()*way).normalized()
	sun.basis = Basis.looking_at(-sun_way)
var _sunward := SUN.normalized()

# THE WEATHER

var skies: Skies
var _covers := {}
const COVER := 512.

## What stands over each point of a place, the lowest first: its roofs, its rooms and its station.
func roofs(on: Precinct) -> Array[AABB]:
	var out: Array[AABB] = []
	for part: Precinct in [on,on.annex]:
		if part==null: continue
		for b in part.blocks:
			var box: AABB = b.box
			if box.size.x>1.6 and box.size.z>1.6 and box.position.y>Crescent.LEVEL+1.9 and box.size.x*box.size.z>5.: out.append(box)
		for room in part.rooms: out.append(room.grow(.25))
		out.append_array(part.shelters)
	if on.station!=null: out.append(on.station.aabb(Vector2(-Station.HALF,Station.HALF),Vector2(0.,Station.TALL+3.2),Vector2(-3.4,Station.FRONT+.4)))
	out.sort_custom(func(a: AABB, b: AABB) -> bool: return a.end.y<b.end.y)
	return out

# Tell the rain what stands over each point of the place she is in, half a metre at a time.
func _cover(id: String) -> void:
	_shed_at = Vector3.INF
	var on: Precinct = ground if id=="terrace" else parks.get(id)
	if id=="way": on = null
	elif on==null: return
	if not _covers.has(id):
		var over: Array[AABB] = []
		var mid := Vector2(Crescent.DOCK.x,Crescent.DOCK.z)
		if on==null: over.append(AABB(Crescent.DOCK+Vector3(-1.7,0.,-40.),Vector3(3.4,2.6,80.)))
		else:
			over = roofs(on)
			mid = Vector2(10.,150.) if id=="terrace" else (Crescent.about(id).get("core",Rect2(-120.,130.,240.,160.)) as Rect2).get_center() if not Crescent.PADS.has(id) else Vector2.ZERO
		var n := int(COVER*2.)
		var image := Image.create(n,n,false,Image.FORMAT_RF)
		image.fill(Color(-1e4,0.,0.))
		var corner := mid-Vector2.ONE*COVER*.5
		for box in over:
			var a := Vector2i(((Vector2(box.position.x,box.position.z)-corner)*2.).round())
			var b := Vector2i(((Vector2(box.end.x,box.end.z)-corner)*2.).round())
			image.fill_rect(Rect2i(a,b-a).intersection(Rect2i(0,0,n,n)),Color(box.end.y,0.,0.))
		_covers[id] = [ImageTexture.create_from_image(image),Vector4(corner.x,corner.y,1./COVER,1./COVER)]
	RenderingServer.global_shader_parameter_set("crescent_roofs",_covers[id][0])
	RenderingServer.global_shader_parameter_set("crescent_roof_at",_covers[id][1])

const SHED := 96.
var _shed: ImageTexture = null
var _shed_at := Vector3.INF
var _shed_map := Vector4.ZERO
## The same for the towns, which are too wide to be told whole: what stands over the metres round her, while it is wet.
func shelter(home: Vector3) -> void:
	if skies.wet<=0. and skies.now.rain<=0.: _shed_at = Vector3.INF
	elif home.distance_squared_to(_shed_at)>200.:
		_shed_at = home
		var n := int(SHED*2.)
		var corner := Vector2(roundf(home.x),roundf(home.z))-Vector2.ONE*SHED*.5
		var tops := PackedFloat32Array()
		tops.resize(n*n)
		tops.fill(-1e4)
		var mid := Towns.flat(home)
		for row in Towns.held().roofs(mid,SHED*.72)+Trams.roofs(mid,SHED*.72):
			var at: Vector2 = (row[0]-corner)*2.
			var a: Vector2 = row[1]*2.
			var b: Vector2 = row[2]*2.
			var tall := absf(a.y)+absf(b.y)
			for y in range(maxi(ceili(at.y-tall-.5),0),mini(floori(at.y+tall-.5),n-1)+1):
				# Where this line of the map enters it and leaves it.
				var from := -INF
				var to := INF
				for side: Vector2 in [a,b]:
					var half := side.length_squared()
					var off := (y+.5-at.y)*side.y
					if absf(side.x)<1e-4:
						if absf(off)>half: to = -INF
						continue
					var one := (-half-off)/side.x
					var two := (half-off)/side.x
					from = maxf(from,minf(one,two))
					to = minf(to,maxf(one,two))
				for x in range(maxi(ceili(at.x+from-.5),0),mini(floori(at.x+to-.5),n-1)+1) if to>=from else range(0): tops[y*n+x] = maxf(tops[y*n+x],row[3]-_frame.origin.y)
		_shed = ImageTexture.create_from_image(Image.create_from_data(n,n,false,Image.FORMAT_RF,tops.to_byte_array()))
		RenderingServer.global_shader_parameter_set("crescent_roofs",_shed)
		_shed_map = Vector4(corner.x-_frame.origin.x,corner.y-_frame.origin.z,1./SHED,1./SHED)
		RenderingServer.global_shader_parameter_set("crescent_roof_at",_shed_map)

## The rooms' reflections were taken under another sky: take them again.
func retake() -> void:
	for eye_: ReflectionProbe in find_children("*","ReflectionProbe",true,false):
		if not eye_.is_visible_in_tree(): continue
		_nudge = -_nudge
		eye_.position.y += _nudge
var _nudge := .002

## Where lamps stand in the place she is in.
## Where she is, in the metres of the place, for what is only looked for near her.
var _near_her := Vector3.ZERO

func posts_here() -> Array[Vector3]:
	var on: Precinct = ground if place=="terrace" else parks.get(place)
	var out: Array[Vector3] = []
	if on is Wayside:
		var q := Towns.held().near(Towns.flat(_frame.origin),700.)
		if q==null: return out
		var home := _frame*_near_her
		for x in 3:
			for y in 3:
				var cell := q.cell(Towns.flat(home))+Vector2i(x-1,y-1)
				if not q.ground.has(cell): continue
				for p in Towns.held().lamps(q,cell):
					if p.distance_squared_to(Towns.flat(home))<6400.: out.append(_frame.affine_inverse()*Vector3(p.x,Country.held().at(p)+2.,p.y))
		return out
	if on==null: return out
	out.append_array(on.posts)
	if on.annex!=null: out.append_array(on.annex.posts)
	return out

## Put the train where it waits for her, or round her when she is `aboard`.
func stand_train(aboard := false) -> void:
	train.transform = (Transform3D.IDENTITY if aboard or place==home_stop else _frame.affine_inverse()*Crescent.frame(home_stop)).translated_local(Crescent.DOCK)

# The cable car's cabin, there from the first time she is where it is seen from, and the other one, at the far end of the
# rope from it.
var cab: Node3D = null
var mate: Node3D = null
var _leaves: Array[MeshInstance3D] = []

func slide_cab(gates_: Array) -> void:
	if gates_.is_empty() and not areas.has("research"): return
	if cab==null:
		cab = Node3D.new()
		cab.name = "Cabin"
		var alone := Precinct.new()
		Gondola.lay(alone,true)
		var solid := Masonry.new()
		for b in alone.blocks: solid.box(b.box,b.mat,.01)
		Gondola.dress(solid)
		solid.build(cab,_finish)
		for gate in alone.gates:
			cab.set_meta("doors",cab.get_meta("doors",[])+[_panels(gate,cab)])
			_hang(gate,cab.get_meta("doors")[-1])
		cab.set_meta("shut",alone.gates)
		var over := Node3D.new()
		over.name = "Carriage"
		over.position = Gondola.CAB+Vector3.UP*Gondola.PIN
		solid = Masonry.new()
		Gondola.carriage(solid)
		solid.build(over,_finish)
		cab.add_child(over)
		for mesh: GeometryInstance3D in cab.find_children("*","GeometryInstance3D",true,false): mesh.visibility_range_end = SEEN
		mate = cab.duplicate()
		mate.name = "Mate"
		add_child(cab)
		add_child(mate)
	for i in 2: _hang(gates_[i] if i<gates_.size() else cab.get_meta("shut")[i],cab.get_meta("doors")[i])

const SEEN := 1600.
## How fast the rope runs while no cabin is on it, m/s: slow enough for one to take hold of.
const CREEP := 1.6
# Which way it runs past her cabin and how fast, + up, and how far it has.
var _pace := 0.
var _run := 0.

## Move the cable car on by `dt`: the rope and the wheels it goes round, both cabins, and the carriages over them, which
## lie along the rope. `trip` is the ride she is on, if she is.
func hoist(trip: RefCounted, dt: float) -> void:
	if cab==null: return
	var line := Crescent.lift()
	var riding: bool = trip!=null and trip.lifted()
	var up: bool = trip.ahead() if riding else place!="summit"
	var s: float = trip.along() if riding else (0. if up else line.length)
	# It is ready to go the way the next cabin will, and turns round for that once one has come in.
	var want := (1. if up else -1.)*maxf(CREEP,trip.speed() if riding else 0.)
	if not riding: _pace = clampf(_pace,-2.*CREEP,2.*CREEP)
	_pace = move_toward(_pace,want,dt*1.2)
	_run = fposmod(_run+_pace*dt,TAU*Gondola.ROUND)
	for id: String in ["research","summit"]:
		if areas.has(id) and areas[id].has_meta("wheel"): areas[id].get_meta("wheel").rotation.y = -_run/Gondola.ROUND
	# Where she is in neither station it stands at the foot.
	cab.transform = Transform3D.IDENTITY if riding or place in ["research","summit"] else _frame.affine_inverse()*Crescent.frame("research")
	cab.get_node("Carriage").rotation.z = -line.pitch(s)
	mate.transform = _frame.affine_inverse()*line.other(s)
	mate.get_node("Carriage").rotation.z = -line.pitch(line.length-s)

## The wheel of one of the cable car's stations, into the area's own node, where hoist() finds it to turn.
func bullwheel(node: Node3D, foot: bool) -> void:
	var out := masonry()
	Gondola.wheel(out)
	var it := Node3D.new()
	it.name = "Bullwheel"
	it.position = Gondola.CAB+Gondola.WHEEL*Vector3(-1. if foot else 1.,1.,1.)
	out.build(it,_finish)
	node.add_child(it)
	node.set_meta("wheel",it)

## Height of what is underfoot at a point of the current place, along the island's up: an area's ground, the
## road, the country or the sea.
func land_under(p: Vector3) -> float:
	var home := _frame*p
	return ground_at(home)-home.y+p.dot(island.transform.basis.y)

## Where a drop that falls at p lands, in the metres of the place she is in.
func lands_at(p: Vector3) -> float:
	var on: Precinct = ground if place=="terrace" else parks.get(place)
	if on!=null and on.built(Vector2(p.x,p.z)): return on.height(p.x,p.z)
	# A tram on a hill tilts its metres with it.
	var home := _frame*p
	home.y = ground_at(home)
	return (_frame.affine_inverse()*home).y

## The same, in the terrace's metres throughout.
func ground_at(home: Vector3) -> float:
	var q := Vector2(home.x,home.z)
	var y := maxf(WATER,Country.held().at(q))
	if HILLS.has_point(q): y = maxf(y,_about(q))
	for row in _yonder:
		if q.distance_squared_to(row[4])>row[5]: continue
		var there: Vector3 = row[0]*home
		var p := Vector2(there.x,there.z)
		if not (row[1] as Rect2).has_point(p): continue
		var on: Precinct = row[2]
		if on.built(p): return row[3]+on.height(p.x,p.y)
		y = maxf(y,row[3]+(on.height(p.x,p.y) if on is District else (fields.launch as Field).at(p)))
	return Roads.held().over(q,y)

## All the ground that is drawn round the terrace, as coarse as a map needs.
func around() -> Field:
	const EVERY := 5.
	var grid := Vector2i((HILLS.size/EVERY).ceil())+Vector2i.ONE
	var tall := PackedFloat32Array()
	tall.resize(grid.x*grid.y)
	for n in tall.size(): tall[n] = maxf(-40.,_about(HILLS.position+HILLS.size*Vector2(n%grid.x,n/grid.x)/Vector2(grid-Vector2i.ONE)))
	return Field.new(HILLS,grid,tall)

# The highest of what is drawn round the terrace.
func _about(q: Vector2) -> float:
	var y := -INF
	for field in _round:
		if field.rect.has_point(q) and not field.gap.has_point(q): y = maxf(y,field.at(q))
	return y if _hump==null else maxf(y,_hump.at(q))

## The place whose own ground a point is on, "" in the open country or where none is there yet. In the terrace's metres.
func area_at(home: Vector3) -> String:
	for id: String in _yards():
		if id!="terrace" and not areas.has(id): continue
		var row: Array = _yards()[id]
		var there: Vector3 = row[0]*home
		if (row[1] as Rect2).has_point(Vector2(there.x,there.z)): return id
	return ""

static var _yard := {}
static func _yards() -> Dictionary:
	if _yard.is_empty():
		for id: String in Crescent.STOPS.keys()+Crescent.SIGHTS.keys(): _yard[id] = [Crescent.frame(id).affine_inverse(),Crescent.about(id).own]
	return _yard

## Whether what is underfoot there is made ground.
func hard_at(home: Vector3) -> bool:
	var q := Vector2(home.x,home.z)
	var road := Roads.held().road.near(q)
	if not road.is_empty() and absf(road.off)<Roads.HALF+.3: return true
	var bed := Roads.held().beds.near(q)
	if Towns.held().hard(q): return true
	var strip := Roads.held().taxi.near(q)
	if not strip.is_empty() and absf(strip.off)<Roads.TAXI: return true
	if not bed.is_empty() and absf(bed.off)<Roads.BED or Roads.held().runway(q)>=Roads.held().strip_top(): return true
	var id := area_at(home)
	if id=="": return false
	var there: Vector3 = _yards()[id][0]*home
	var on: Precinct = ground if id=="terrace" else parks[id]
	var p := Vector2(there.x,there.z)
	return on.built(p)

## Keep the fine part of the sea under an eye at `home`. Its corners stay put on the map, or its waves would swim.
func ebb(home: Vector3) -> void:
	var at := Vector2(snappedf(home.x,Island.FACET),snappedf(home.z,Island.FACET))
	water.set_shader_parameter("shift",at-Vector2(_frame.origin.x,_frame.origin.z))

## Where she is looking from, when that is not where she is.
var eye := Vector3.ZERO:
	set(v):
		if v.distance_to(eye)<100.: return
		eye = v
		_settle()

## How far off anything keeps its detail, as a share of what is usual (main.set_island_view).
static var reach := 1.
static var _now: WeakRef = null
static func set_reach(to: float) -> void:
	if to==reach: return
	reach = to
	TownView.detail = to
	var campus: Campus = _now.get_ref() if _now!=null else null
	if campus==null: return
	for town in campus.towns: town.stretch()
	campus._settle()

# Only what is near enough to see is worth drawing. What is further is an outline.
func _settle() -> void:
	for key: String in areas:
		areas[key].visible = key==place or areas[key].position.distance_to(eye)<(4300. if Crescent.PADS.has(key) else 3400.)*reach
	for key: String in island.far_pads: island.far_pads[key].visible = not areas.has(key) or not areas[key].visible
	for key: String in island.far_areas: island.far_areas[key].visible = not areas.has(key) or not areas[key].visible
	_soundings()

# Which area's ground the sea goes by for its shallows and its foam: the nearest that has any.
func _soundings() -> void:
	var best := ""
	for key: String in fields:
		if best=="" or areas[key].position.distance_to(eye)<areas[best].position.distance_to(eye): best = key
	if best==_sounded: return
	_sounded = best
	if best=="": return
	var field: Field = fields[best]
	var to := Crescent.frame(best).affine_inverse()
	water.set_shader_parameter("near_bed",ImageTexture.create_from_image(Image.create_from_data(field.grid.x,field.grid.y,false,Image.FORMAT_RF,field.tall.to_byte_array())))
	var step := field.rect.size/Vector2(field.grid-Vector2i.ONE)
	water.set_shader_parameter("near_at",Vector4(field.rect.position.x-.5*step.x,field.rect.position.y-.5*step.y,field.grid.x*step.x,field.grid.y*step.y))
	water.set_shader_parameter("near_x",Vector3(to.basis.x.x,to.basis.z.x,to.origin.x))
	water.set_shader_parameter("near_z",Vector3(to.basis.x.z,to.basis.z.z,to.origin.z))
	water.set_shader_parameter("near_level",WATER-Crescent.frame(best).origin.y)

var _sounded := ""

func _finish(mat: String) -> Material:
	return finishes[mat]

# Every finish and model is made on the main thread, so a worker only looks them up: here what every
# area shares, and an area's own (_fill) when she is on her way to it.
func _stock() -> void:
	_mix(Finishes.table())
	finishes["apron"].set_shader_parameter("lane",Vector4(Terrace.EDGE,16.4,.5*(Terrace.GATE.x+Terrace.GATE.y),1.05))
	for id in Finishes.props(): _model(id)

func _mix(table: Dictionary) -> void:
	for id: String in table:
		finishes[id] = Finishes.make(id,table[id])
		finishes[id].resource_name = id
		if table[id].has("live"): screens.fit(finishes[id],screens.sheet(table[id].live,table[id].px),table[id].get("glow",1.))

func _model(id: String) -> void:
	if models.has(id): return
	var scene: Node = (load(Finishes.PROPS+id+".glb") as PackedScene).instantiate()
	var shape: ArrayMesh = (scene.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D).mesh
	for i in shape.get_surface_count(): shape.surface_set_material(i,_finish(shape.surface_get_material(i).resource_name))
	models[id] = shape
	scene.free()

## The towns' buildings as they are from near by: a name's full model and its lighter one.
var close := {}
func _near_model(path: String) -> void:
	var scene: Node = (load(path) as PackedScene).instantiate()
	var pair := [null,null]
	for node: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false): pair[0 if str(node.name).begins_with("near") else 1] = node.mesh
	close[path.get_file().get_basename()] = pair
	scene.free()

func _fill(area: String) -> void:
	_mix(Finishes.table(area))
	for id in Finishes.props(area): _shelf.append(_model.bind(id))

## Models standing at `rows` of {id, at}, one draw for all of a kind within some 24 m, so that far ones
## can be coarser than near ones and what is out of sight is left out.
func stand(rows: Array[Dictionary], into: Node3D) -> void:
	var kinds := {}
	for row in rows: kinds.get_or_add([row.id,(row.at.origin/24.).round()],[]).append(row.at)
	for kind: Array in kinds:
		var id: String = kind[0]
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = models[id]
		many.instance_count = kinds[kind].size()
		for i in many.instance_count: many.set_instance_transform(i,kinds[kind][i])
		var node := MultiMeshInstance3D.new()
		node.name = id.to_pascal_case()
		node.multimesh = many
		into.add_child(node)

## What a room's surfaces reflect, taken once when the place is first drawn: its own walls and
## the view from its windows. Outdoor light stops at its walls; `fill` is what bounces inside.
static func probe(box: AABB, fill: Color, bounce := 1.) -> ReflectionProbe:
	var out := ReflectionProbe.new()
	var all := box.grow(.1)
	out.position = all.get_center()
	out.size = all.size
	out.origin_offset = Vector3(0.,clampf(box.position.y+1.7-all.get_center().y,-all.size.y*.4,all.size.y*.4),0.)
	out.box_projection = true
	out.blend_distance = .1
	out.max_distance = 400.
	out.update_mode = ReflectionProbe.UPDATE_ONCE
	out.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	out.ambient_color = fill
	out.ambient_color_energy = FILL*bounce
	out.enable_shadows = true
	return out

func _shader(name_: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/expedition/%s.gdshader"%name_)
	return m

func _light() -> void:
	Garden.campus = weakref(self)
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = finishes.green_sky
	env.sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.08
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled = true
	env.fog_light_color = Color(.86,.63,.60)
	# Haze that is thin near by and never quite closes, so the pads show across the bay.
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 0.
	env.fog_depth_end = 15000.
	env.fog_depth_curve = .42
	env.fog_density = .80
	# Far things take the colour of the sky behind them.
	env.fog_aerial_perspective = .85
	env.fog_sky_affect = 0.
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.6
	env.ssao_power = 1.5
	env.ssao_light_affect = .12
	sun.light_color = Color(1.,.80,.60)
	sun.light_energy = 2.1
	sun.shadow_enabled = true
	sun.shadow_bias = .03
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 60.
	# The far ones are thinner than a pixel seen level, and break up into dashes.
	sun.directional_shadow_fade_start = .55
	sun.directional_shadow_split_1 = .07
	sun.directional_shadow_split_2 = .18
	sun.directional_shadow_split_3 = .45
	sun.basis = Basis.looking_at(-SUN.normalized())
	add_child(sun)
	# The camera brings its own; the rooms' probes see by the world's.
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

# Paint on the shuttle's stand, and the lead from the power cart to her belly.
func _marks(out: Masonry) -> void:
	var x := Terrace.SHUTTLE.origin.x
	var paint := out.batch("room_marking")
	var patch := func(a: Vector2, b: Vector2) -> void:
		paint.start(Vector3.BACK,Vector3(a.x,0.,a.y))
		paint.quad(Vector3(a.x,.004,a.y),Vector3(b.x,.004,a.y),Vector3(b.x,.004,b.y),Vector3(a.x,.004,b.y),Vector3.UP)
	# The line she is brought in along, where her nose wheel stops, and the stand's number.
	patch.call(Vector2(x-.075,-11.2),Vector2(x+.075,Terrace.APRON.y-.4))
	patch.call(Vector2(x-.9,-6.10),Vector2(x+.9,-5.95))
	patch.call(Vector2(x+1.05,-11.9),Vector2(x+1.35,-9.9))
	patch.call(Vector2(x+.70,-11.6),Vector2(x+1.05,-11.3))
	patch.call(Vector2(x+.70,-10.15),Vector2(x+1.70,-9.9))
	# Round the cart, where it is kept.
	var c := Terrace.CART
	for side: float in [-1.,1.]:
		patch.call(Vector2(c.x-1.05,c.z+side*.75-.05),Vector2(c.x+1.05,c.z+side*.75+.05))
		patch.call(Vector2(c.x+side*1.05-.05,c.z-.70),Vector2(c.x+side*1.05+.05,c.z+.70))
	var lead := Curve3D.new()
	for q: Vector3 in [Vector3(-.10,.52,-.40),Vector3(-.10,.20,-.50),Vector3(-.02,.018,-.72),Vector3(.5,.018,-1.05),Vector3(1.3,.018,-.95),Vector3(2.2,.018,-1.3),Vector3(3.1,.018,-1.9),Vector3(3.5,.018,-2.1),Vector3(3.62,.30,-2.12),Vector3(3.66,1.2,-2.12)]: lead.add_point(c+q)
	# Each bend eased toward the points either side of it.
	for i in range(1,lead.point_count-1):
		var pull := (lead.get_point_position(i+1)-lead.get_point_position(i-1))/6.
		lead.set_point_in(i,-pull)
		lead.set_point_out(i,pull)
	out.tube(lead.tessellate(3,6.),.016,"room_gasket",8)

# Two leaves of glass in a metal frame, a pull on each side of both.
func _panels(gate: Precinct.Gate, into: Node3D) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for i in 2:
		var node := MeshInstance3D.new()
		var shape := Masonry.new()
		var w := gate.half
		var h := gate.high
		var meet := 1. if i==0 else -1.
		shape.box(AABB(Vector3(-w*.5+.03,.05,.0125),Vector3(w-.06,h-.09,.010)),"room_door",.0)
		for x: float in [-w*.5,w*.5-.045]: shape.box(AABB(Vector3(x,0.,-.003),Vector3(.045,h,.041)),"room_frame",.004)
		for y: Vector2 in [Vector2(0.,.09),Vector2(h-.06,h)]: shape.box(AABB(Vector3(-w*.5+.045,y.x,-.003),Vector3(w-.09,y.y-y.x,.041)),"room_frame",.004)
		# Rubber where the glass is held and where the leaves meet, a brush along the floor.
		for z: float in [.005,.023]:
			for y: float in [.09,h-.067]: shape.box(AABB(Vector3(-w*.5+.045,y,z),Vector3(w-.09,.007,.007)),"room_gasket",.0)
			for x: float in [-w*.5+.045,w*.5-.052]: shape.box(AABB(Vector3(x,.09,z),Vector3(.007,h-.15,.007)),"room_gasket",.0)
		shape.box(AABB(Vector3(meet*w*.5-.004,0.,.006),Vector3(.008,h,.023)),"room_gasket",.002)
		shape.box(AABB(Vector3(-w*.5,-.014,.010),Vector3(w,.016,.015)),"room_gasket",.0)
		# Flat enough to pass the glass beside the door.
		for z: float in [-.012,.038]:
			shape.box(AABB(Vector3(meet*(w*.5-.030)-.011,.72,z),Vector3(.022,.90,.009)),"room_steel",.003)
			shape.box(AABB(Vector3(meet*(w*.5-.030)-.014,.36,z+.004),Vector3(.028,.028,.005)),"room_steel",.002)
		shape.build(node,_finish)
		node.name = "Door%d"%i
		if gate.turned: node.rotation.y = -PI*.5
		into.add_child(node)
		out.append(node)
	_hang(gate,out)
	return out

func _hang(gate: Precinct.Gate, pair: Array[MeshInstance3D]) -> void:
	var at := gate.leaves()
	for i in 2:
		var c := at[i].get_center()
		pair[i].position = Vector3(at[i].end.x,at[i].position.y,c.z) if gate.turned else Vector3(c.x,at[i].position.y,at[i].position.z)

## Put the door panels where the place she is in says they are.
func slide() -> void:
	for row: Array in gates.get(place,[]): _hang(row[0],row[1])

const OUTSIDE := 4
# Keep the room's lamp to the room, which is most of what it costs, and shadows to what is seen to throw one.
func _part() -> void:
	for node in _here.get_children():
		if node is OmniLight3D:
			node.light_cull_mask &= ~OUTSIDE
			# A long lamp drawn as three points: their round glints would give them away.
			node.light_specular = .22
		var id := ""
		if node is MeshInstance3D: id = str(finishes.find_key(node.material_override))
		elif node is MultiMeshInstance3D:
			id = str(models.find_key(node.multimesh.mesh))
			if not Terrace.SHADY.has(id): node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else: continue
		if not Terrace.LIT.has(id) and node.layers==1: node.layers = OUTSIDE

func _table() -> void:
	table = _shader("table")
	table.set_shader_parameter("skin",finishes.room_print.get_shader_parameter("skin"))
	var node := MeshInstance3D.new()
	var shape := PlaneMesh.new()
	shape.size = Vector2(2.5,1.12)
	node.mesh = shape
	node.position = Terrace.TABLE+Vector3.UP*.8965
	# Its near edge is the side she comes in by.
	node.rotation.y = PI
	node.material_override = table
	node.name = "Display"
	_here.add_child(node)
	# One wall screen shows the same, the other the ground at the next landing.
	var plan: ShaderMaterial = finishes.room_screen.duplicate()
	plan.set_shader_parameter("cell",Vector4(0.,1612.,776.,366.)/2048.)
	plan.set_shader_parameter("lit",1.1)
	for k in 2:
		var screen := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(2.09,.99)
		screen.mesh = quad
		screen.position = Terrace.SCREENS[k]+Vector3(0.,0.,-.0835)
		screen.rotation.y = PI
		screen.material_override = table if k==0 else plan
		_here.add_child(screen)

## Show these planets on the table: [{name, x, z}] in AU from the Sun.
func chart(rows: Array) -> void:
	var places := PackedVector3Array()
	var tints := PackedColorArray()
	for row: Dictionary in rows:
		var i := PLANETS.find(row.name)
		if i<0: continue
		places.append(Vector3(row.x,row.z,.0075 if i<4 else .0125))
		tints.append(Color(TINTS[i]))
	table.set_shader_parameter("count",places.size())
	while places.size()<PLANETS.size():
		places.append(Vector3.ZERO)
		tints.append(Color.BLACK)
	table.set_shader_parameter("world",places)
	table.set_shader_parameter("tint",tints)

# Three kinds to a bed: tall grass at the back, lavender through it, and low leaves that spill over the coping.
func _planters() -> void:
	var beds := func(z: Vector2) -> Vector3:
		return Vector3((-1. if rng.randf()<.5 else 1.)*rng.randf_range(Terrace.STAIR+.20,Terrace.PORCH-.20),Terrace.FLOOR+.40,rng.randf_range(z.x,z.y))
	for row: Array in [["Grass",_tuft(12,.48,.21,.015,0.),240,Vector2(5.9,Terrace.LIP-.22)],["Lavender",_tuft(13,.37,.11,.0045,1.),180,Vector2(5.65,6.7)],["Creeper",_tuft(11,.13,.17,.036,2.),190,Vector2(5.46,5.72)]]:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = row[1]
		many.instance_count = row[2]
		for i in many.instance_count:
			var at: Vector3 = beds.call(row[3])
			# Drifts of one kind, not a lawn.
			if row[0]=="Lavender": at.x += .30*sin(at.x*2.6)
			var big := rng.randf_range(.75,1.2)
			many.set_instance_transform(i,Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(big,big*rng.randf_range(.8,1.15),big)),at))
		var node := MultiMeshInstance3D.new()
		node.name = row[0]
		node.multimesh = many
		node.material_override = _shader("grass")
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_here.add_child(node)

# A clump of blades `tall` that lean out by `lean`, `wide` at the middle. `kind` tells the shader what they are:
# grass, a stalk that flowers, or a leaf.
func _tuft(blades: int, tall: float, lean: float, wide: float, kind: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A stalk is thin up to where its head begins.
	var rows := [0.,.58,.70,1.] if kind>.5 and kind<1.5 else [0.,1./3.,2./3.,1.]
	for k in blades:
		var a := TAU*k/blades+rng.randf()*.7
		var out := Vector3(cos(a),0.,sin(a))
		var side := Vector3(-out.z,0.,out.x)
		var long := tall*rng.randf_range(.55,1.1)
		var far := lean*rng.randf_range(.35,1.2)
		var foot := out*rng.randf()*.05
		var die := rng.randf()
		for i in rows.size():
			var t: float = rows[i]
			var w := wide*(1.-t*t) if kind<.5 else wide*(.30+smoothstep(.58,.70,t)*2.1)*(1.-.75*smoothstep(.8,1.,t)) if kind<1.5 else wide*sin(PI*minf(.12+t*.88,1.))
			for s: float in [-1.,1.]:
				st.set_normal((Vector3.UP*.9+out*(.3+.5*t)+side*s*.35).normalized())
				st.set_uv(Vector2(.5+.5*s,t))
				st.set_color(Color(die,kind*.5,0.))
				st.add_vertex(foot+out*far*t*t+Vector3.UP*long*(t if kind<1.5 else sin(t*2.2)*.9)+side*s*w)
			if i>0:
				var n := k*rows.size()*2+i*2
				for q: int in [n-2,n-1,n,n-1,n+1,n]: st.add_index(q)
	return st.commit()

func _coast() -> void:
	Garden.skins(finishes)
	var far := Masonry.new()
	# The shore and the hills round the green, the observatory's headland and the tower's islet.
	_lawn(Rect2(Terrace.GREEN.position.x,17.8,Terrace.GREEN.size.x,Terrace.GREEN.end.y-17.8),_here)
	# The shore in sight of the terrace is in finer pieces, laid over a gap in the rest and a piece past its edge.
	const GRID := Vector2i(205,136)
	const FINE := Rect2i(63,4,48,16)
	var step := HILLS.size/Vector2(GRID-Vector2i.ONE)
	turf(HILLS,GRID,academic,_here,Callable(),1500,FINE.grow(-1))
	var strand := Rect2(HILLS.position+Vector2(FINE.position)*step,Vector2(FINE.size)*step)
	turf(strand,FINE.size*3+Vector2i.ONE,_strand.bind(strand),_here,Callable(),0)
	_land(_noise,Vector2(-104.,-34.),Vector2(58.,40.),13.,.62,true,111)
	# Planted once all of the ground is there, since pieces of it overlap.
	_wood(_round[0],_here,func(p: Vector2) -> bool: return _apart(p)>9. and Vector2(p.x+98.,p.y+40.).length()>19. and track(p)>9. and not Academy.HUMP.has_point(p),1500,ground)
	_wood(_round[2],_here,func(p: Vector2) -> bool: return Vector2(p.x+98.,p.y+40.).length()>17.,900,ground)
	_land(_noise,Vector2(258.,-352.),Vector2(112.,52.),7.,.25,false,61)
	_seawall(far)
	_observatory(far,Vector3(-98.,12.2,-40.))
	_tower(far,Vector3(262.,2.,-344.))
	far.build(_here,_finish)

# Mown grass, level with the paths, with blades standing on it wherever the eye is.
func _lawn(rect: Rect2, into: Node3D) -> void:
	var plane := PlaneMesh.new()
	plane.size = rect.size
	var node := MeshInstance3D.new()
	node.name = "Lawn"
	node.mesh = plane
	node.position = Vector3(rect.get_center().x,Crescent.LEVEL-.010,rect.get_center().y)
	node.material_override = _finish("green_lawn")
	node.material_override.set_shader_parameter("middle",rect.get_center())
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	into.add_child(node)
	var walks := []
	for walk: Dictionary in Terrace.WALKS: walks.append(Vector4(walk.from.x,walk.from.y,walk.to.x,walk.to.y))
	for id: String in ["green_lawn","green_tuft"]:
		finishes[id].set_shader_parameter("walks",walks)
		finishes[id].set_shader_parameter("halves",Vector3(Terrace.WALKS[0].half,Terrace.WALKS[1].half,Terrace.WALKS[2].half))
		finishes[id].set_shader_parameter("laid",Academy.LAID.map(func(r: Rect2) -> Vector4: return Vector4(r.position.x,r.position.y,r.end.x,r.end.y)))
		finishes[id].set_shader_parameter("floors",Academy.LAID.size())
	Garden.kerbs(Terrace.WALKS,Crescent.LEVEL+.010,into)
	Garden.litter(ground.trees,Crescent.LEVEL-.010,into)
	Garden.fringes(ground.blocks,Crescent.LEVEL-.010,into)
	Garden.blades(rect,Rect2(Terrace.SPHERE.x-2.2,Terrace.SPHERE.z-2.2,4.4,4.4),Crescent.LEVEL-.012,into)

# How far a point is outside the green and the station, m.
static func _apart(p: Vector2) -> float:
	var g := Rect2(Terrace.GREEN.position.x,17.,Terrace.GREEN.size.x+17.,Terrace.GREEN.size.y)
	var best := p.distance_to(p.clamp(g.position,g.end))
	for r: Rect2 in Academy.PADS: best = minf(best,p.distance_to(p.clamp(r.position,r.end)))
	return best

## How far a point is from the middle of the guideway near the terrace, m.
static func track(p: Vector2) -> float:
	var line := Crescent.leg("terrace")
	if p.y>=Crescent.DOCK.z: return absf(p.x-Crescent.DOCK.x)
	var at := line.place(clampf(Crescent.DOCK.z-p.y,0.,line.length))
	at = line.place(clampf(Crescent.DOCK.z-p.y+(at.z-p.y)*.9,0.,line.length))
	return Vector2(at.x,at.z).distance_to(p)

# The same ground near by, with the knolls and gullies that its coarser pieces leave out.
func _strand(p: Vector2, over: Rect2) -> float:
	var y := academic(p)
	var in_ := minf(minf(p.x-over.position.x,over.end.x-p.x),minf(p.y-over.position.y,over.end.y-p.y))
	if y<WATER-.9: return y
	return y+(1.1*_noise.get_noise_2d(p.x*13.,p.y*13.)+.5*_noise.get_noise_2d(p.x*31.,p.y*31.))*smoothstep(0.,9.,in_)*(1.-smoothstep(-1.4,-.7,y))

## Height of the ground round the terrace.
static func academic(p: Vector2) -> float:
	var _noise := District.noise
	var inland := p.y-Crescent.shore(p.x)+11.*_noise.get_noise_2d(p.x*1.7+90.,p.y*1.7)
	var y := lerpf(WATER-3.,Crescent.COUNTRY-.1,smoothstep(-8.,27.,inland))
	var out := _apart(p)
	# Hills beyond the hedges, lower toward the edges of what is drawn here.
	var rim := minf(minf(p.x+420.,520.-p.x),544.-p.y)
	var broad := .5+.9*_noise.get_noise_2d(p.x*.30+40.,p.y*.30)
	var ridge := 1.-1.6*absf(_noise.get_noise_2d(p.x*.42,p.y*.42))
	# The line and the road come through the hill in a cutting. The land that crosses the line is laid by academy_dress.gd.
	var gap := track(p)
	var cut := smoothstep(5.,34.,minf(gap,absf(p.x-122.) if p.y>262. else INF))
	y += 34.*clampf(broad,.12,1.)*(.62+.38*ridge)*smoothstep(8.,150.,out)*smoothstep(12.,95.,inland)*smoothstep(0.,110.,rim)*cut
	y += .8*_noise.get_noise_2d(p.x*8.,p.y*8.)*smoothstep(4.,30.,out)*smoothstep(0.,20.,inland)
	if out<14.: y = lerpf(Crescent.LEVEL-.016,y,smoothstep(1.5,14.,out))
	# The island road runs in to the car park over it.
	var aside := absf(p.x-Crescent.ROAD_TO.x)
	if aside<16. and p.y>Academy.END: y = minf(y,lerpf(y,Crescent.LEVEL-.45,smoothstep(Academy.END,Academy.END+5.,p.y)*(1.-smoothstep(8.,16.,aside))))
	if rim<45.: y -= .7*(1.-rim/45.)
	if gap<8. and p.y>-40.: y = minf(y,lerpf(-1.35,y,smoothstep(3.6,8.,gap)))
	# Nothing rises through the terrace or the apron.
	if p.x>-11.5 and p.x<37. and p.y<15.: y = minf(y,WATER-1.)
	return y

## A patch of ground `rect` wide, `grid` points across, its heights from `height`. Pines
## stand where `wooded` allows. `gap` is squares of the grid to leave out.
func turf(rect: Rect2, grid: Vector2i, height: Callable, into: Node3D, wooded: Callable, pines := 1500, gap := Rect2i(), on: Precinct = null) -> Field:
	var points := PackedVector3Array()
	var tall := PackedFloat32Array()
	points.resize(grid.x*grid.y)
	tall.resize(grid.x*grid.y)
	var step := rect.size/Vector2(grid.x-1,grid.y-1)
	for j in grid.y:
		for i in grid.x:
			var p := rect.position+Vector2(i,j)*step
			var y: float = height.call(p)
			points[j*grid.x+i] = Vector3(p.x,y,p.y)
			tall[j*grid.x+i] = y
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for j in grid.y:
		for i in grid.x:
			var dx := (tall[j*grid.x+mini(i+1,grid.x-1)]-tall[j*grid.x+maxi(i-1,0)])/(2.*step.x)
			var dz := (tall[mini(j+1,grid.y-1)*grid.x+i]-tall[maxi(j-1,0)*grid.x+i])/(2.*step.y)
			normals[j*grid.x+i] = Vector3(-dx,1.,-dz).normalized()
	var index := PackedInt32Array()
	index.resize((grid.x-1)*(grid.y-1)*6)
	var at := 0
	for j in range(1,grid.y):
		for i in range(1,grid.x):
			if gap.has_point(Vector2i(i-1,j-1)): continue
			var n := j*grid.x+i
			for k: int in [n-grid.x-1,n-grid.x,n,n-grid.x-1,n,n-1]:
				index[at] = k
				at += 1
	index.resize(at)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var node := MeshInstance3D.new()
	node.name = "Turf" if not into.has_node("Turf") else "TurfShore"
	node.mesh = mesh
	node.material_override = _finish("land")
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	into.add_child(node)
	var out := Field.new(rect,grid,tall,gap)
	if into!=_here:
		into.set_meta("field",out)
		if pines>0: _wood(out,into,wooded,pines,on)
		return out
	_round.append(out)
	_shoal("bed" if pines>0 else "strand",rect,grid,tall)
	Garden.boulders(rect,grid,tall,WATER,320 if pines>0 else 170,rng,into)
	return out

# The terrace stands on piers in the water, a head on each under the slab.
func _seawall(out: Masonry) -> void:
	for x: float in [-8.2,-3.,2.4,7.8,14.,20.,26.,32.]:
		for z: float in [-6.2,0.] if x<9. else [-12.2,-5.]:
			out.box(AABB(Vector3(x-.55,WATER-3.,z-.55),Vector3(1.1,-WATER+1.95,1.1)),"room_tide",.04,Vector3.UP)
			out.box(AABB(Vector3(x-.85,-1.05,z-.75),Vector3(1.7,.46,1.5)),"room_tide",.05)
	out.box(AABB(Vector3(-9.2,WATER-2.,4.),Vector3(18.4,-WATER+1.42,14.)),"room_tide",.1)
	out.box(AABB(Vector3(9.,WATER-2.,2.),Vector3(25.2,-WATER+1.32,11.)),"room_tide",.1)

# An island or headland: `size` half-extents in x and z, `high` its crest, `flat` how
# much of the middle is a plateau, `W` points to a side.
func _land(noise: FastNoiseLite, at: Vector2, size: Vector2, high: float, flat: float, wooded: bool, W: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tall := PackedFloat32Array()
	for j in W:
		for i in W:
			var u := Vector2(2.*i/(W-1)-1.,2.*j/(W-1)-1.)
			var p := at+u*size
			var warp := noise.get_noise_2d(p.x*1.7+90.,p.y*1.7)
			var edge := 1.-clampf(u.length()+.34*warp,0.,1.)
			var rise := smoothstep(0.,lerpf(.85,.30,flat),edge)
			# Ridges and gullies, worn off where the top is level.
			var ridge := 1.-2.*absf(noise.get_noise_2d(p.x*1.9,p.y*1.9))
			var y := WATER-2.+(high-WATER+2.)*rise*lerpf(.42+.58*ridge*ridge,1.,flat)
			y += noise.get_noise_2d(p.x*8.,p.y*8.)*minf(high*.07,1.5)*(1.-flat)
			tall.append(y)
			st.add_vertex(Vector3(p.x,y,p.y))
			if i>0 and j>0:
				var n := j*W+i
				for k: int in [n-W-1,n-W,n,n-W-1,n,n-1]: st.add_index(k)
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.name = "Headland" if wooded else "Islet"
	node.mesh = st.commit()
	node.material_override = _finish("land")
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_here.add_child(node)
	_round.append(Field.new(Rect2(at-size,size*2.),Vector2i(W,W),tall))
	Garden.boulders(Rect2(at-size,size*2.),Vector2i(W,W),tall,WATER,170,rng,_here)
	if wooded: _shoal("head",Rect2(at-size,size*2.),Vector2i(W,W),tall)

# Tell the sea how the ground lies under it, which is what its colour and its foam go by.
func _shoal(name_: String, rect: Rect2, grid: Vector2i, tall: PackedFloat32Array) -> void:
	water.set_shader_parameter(name_,ImageTexture.create_from_image(Image.create_from_data(grid.x,grid.y,false,Image.FORMAT_RF,tall.to_byte_array())))
	# The first and last heights are at the edges of the ground but in the middle of their pixels.
	var step := rect.size/Vector2(grid-Vector2i.ONE)
	water.set_shader_parameter(name_+"_at",Vector4(rect.position.x-.5*step.x,rect.position.y-.5*step.y,grid.x*step.x,grid.y*step.y))

# Whether the ground of `on` is bare for `r` round p: nothing laid there, and no road, runway or line across it.
static func _bare(on: Precinct, p: Vector2, r: float) -> bool:
	var home := on.frame()*Vector3(p.x,0.,p.y)
	if Roads.held().spare(Vector2(home.x,home.z))<r or on.built(p): return false
	for k in 8: if on.built(p+Vector2.from_angle(TAU*k/8.)*r): return false
	return true

# The highest of what is drawn at p of a place whose own ground is `field`, in its metres. Asked while that is made,
# when ground_at() does not know of it yet, but for the terrace, whose ground is in pieces.
func _soil(field: Field, frame: Transform3D, p: Vector2) -> float:
	var home := frame*Vector3(p.x,0.,p.y)
	if field in _round: return ground_at(home)
	var q := Vector2(home.x,home.z)
	return Roads.held().over(q,maxf(field.at(p)+frame.origin.y,Country.held().at(q)))-frame.origin.y

# Woods on whatever is neither shore nor cliff, thick in some places and open in others, with bushes
# along their edges. Within sight of her feet they are models, and pictures beyond.
func _wood(field: Field, into: Node3D, may: Callable, count: int, on: Precinct) -> void:
	const CLOSE := 34.
	var rect := field.rect
	var grid := field.grid
	var tall := field.tall
	var frame := on.frame()
	# A wood of one's own dice, since two places may be made at once.
	var rng := self.rng if into==_here else RandomNumberGenerator.new()
	if into!=_here: rng.seed = 5+hash(on.title)
	var far := Garden.Thicket.new()
	var trunks: PackedVector3Array = into.get_meta("trunks",PackedVector3Array())
	var step := rect.size/Vector2(grid.x-1,grid.y-1)
	for i in count:
		var p := rect.position+Vector2(rng.randf_range(.02,.98),rng.randf_range(.02,.98))*rect.size
		var thick := _noise.get_noise_2d(p.x*.8+700.,p.y*.8)*2.+rng.randf_range(-.25,.25)
		if thick<-.45 or not may.call(p): continue
		for k in 2 if thick<0. else 5:
			var q := p+Vector2(rng.randfn(),rng.randfn())*(5. if thick<0. else 7.)
			var g := (q-rect.position)/step
			var n := Vector2i(roundi(g.x),roundi(g.y))
			if n.x<2 or n.y<2 or n.x>grid.x-3 or n.y>grid.y-3: continue
			var at := n.y*grid.x+n.x
			var slope := Vector2(tall[at+1]-tall[at-1],tall[at+grid.x]-tall[at-grid.x])/(2.*step)
			if field.at(q)<WATER+4.1 or slope.length()>.85 or not may.call(q): continue
			var die := rng.randf()
			var id := "shrub_a" if thick<-.05 or die<.12 else ("spruce_a" if die<.55 else ("spruce_b" if die<.80 else ("tree_b" if die<.92 else "tree_c")))
			var stem: float = Garden.KINDS[id].stem
			if not _bare(on,q,2.6 if stem>0. else 1.2) or stem>0. and slope.length()>Garden.STEEP: continue
			var big := rng.randf_range(.75,1.45)
			var y := _soil(field,frame,q)
			var to := Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(big,big*rng.randf_range(.9,1.25),big)),Vector3(q.x,y-Garden.SUNK,q.y))
			var close := on.floors.any(func(r: Rect2) -> bool: return q.distance_to(q.clamp(r.position,r.end))<CLOSE)
			if close: Garden.stand(id+"_mid" if id.begins_with("tree") else id,to,into,0.,CLOSE)
			far.add(id,to,CLOSE if close else 0.,rng)
			if stem>0.: trunks.append(Vector3(q.x,q.y,stem*big))
	into.set_meta("trunks",trunks)
	# Low scrub over the open country on the way to the pads, where nothing tall may stand.
	if on is LaunchPark:
		for i in 1100:
			var g := Vector2(rng.randf_range(2.,grid.x-3.),rng.randf_range(2.,grid.y-3.))
			var q := rect.position+g*step
			var thick := _noise.get_noise_2d(q.x*1.6+300.,q.y*1.6)
			if thick<rng.randf_range(-.2,.25) or LaunchDress._track(q)<11. or absf(q.y-LaunchPark.VAN.z)<8.: continue
			if on.floors.any(func(r: Rect2) -> bool: return q.distance_to(q.clamp(r.position,r.end))<16.) or not _bare(on,q,1.2): continue
			var big := rng.randf_range(.45,1.15)
			far.add("shrub_a",Transform3D(Basis.from_scale(Vector3(big*1.3,big*.8,big*1.3)),Vector3(q.x,_soil(field,frame,q)-.06,q.y)),0.,rng)
	var node := far.node(_finish("green_far"))
	node.name = "Woods"
	into.add_child(node)

func _observatory(out: Masonry, p: Vector3) -> void:
	out.rod(p-Vector3.UP*6.,p+Vector3.UP*4.2,8.2,"stone",7.9,40)
	out.rod(p+Vector3.UP*4.2,p+Vector3.UP*4.9,8.5,"metal",8.5,40)
	# A dome of rings, its slit left open toward the sea.
	const RINGS := 9
	const SIDES := 48
	const ACROSS := Vector3(.62,0.,.785)
	const OUTWARD := Vector3(.785,0.,-.62)
	var c := p+Vector3.UP*4.9
	var shell := out.batch("dome")
	var dark := out.batch("dark")
	for j in RINGS:
		var a := PI*.5*j/RINGS
		var b := PI*.5*(j+1)/RINGS
		for i in SIDES:
			var u := TAU*i/SIDES
			var v := TAU*(i+1)/SIDES
			var n: Array[Vector3] = []
			for k: Vector2 in [Vector2(a,u),Vector2(a,v),Vector2(b,v),Vector2(b,u)]:
				n.append(Vector3(cos(k.x)*cos(k.y),sin(k.x),cos(k.x)*sin(k.y)))
			var mid := (n[0]+n[1]+n[2]+n[3]).normalized()
			var ps: Array[Vector3] = []
			for k in n: ps.append(c+k*7.9)
			(dark if absf(mid.dot(ACROSS))<.16 and mid.dot(OUTWARD)>-.12 else shell).patch(ps,n)
	# The slit's rails, the seams of the plating, and a gallery and windows round the drum.
	for s: float in [-.18,.18]:
		var rail := PackedVector3Array()
		for k in 13:
			var a := lerpf(.02,PI*.5+.2,k/12.)
			rail.append(c+(ACROSS*s+(OUTWARD*cos(a)+Vector3.UP*sin(a))*.984)*8.)
		out.tube(rail,.20,"metal",6)
	for i in 16:
		var out_ := Vector3(cos(TAU*(i+.5)/16.),0.,sin(TAU*(i+.5)/16.))
		if absf(out_.dot(ACROSS))<.3 and out_.dot(OUTWARD)>0.: continue
		var seam := PackedVector3Array()
		for k in 8: seam.append(c+(out_*cos(PI*.46*k/7.)+Vector3.UP*sin(PI*.46*k/7.))*7.93)
		out.tube(seam,.06,"dome",4)
	out.rod(p+Vector3.UP*1.5,p+Vector3.UP*1.75,9.5,"stone",9.5,40)
	var ring := PackedVector3Array()
	for i in 41: ring.append(p+Vector3(cos(TAU*i/40.)*9.35,2.8,sin(TAU*i/40.)*9.35))
	out.tube(ring,.04,"metal",4)
	for i in 20:
		var out_ := Vector3(cos(TAU*i/20.),0.,sin(TAU*i/20.))
		out.rod(p+out_*9.35+Vector3.UP*1.75,p+out_*9.35+Vector3.UP*2.8,.035,"metal",.035,4)
		if i%2: out.rod(p+out_*7.7+Vector3.UP*3.,p+out_*8.05+Vector3.UP*3.,.42,"dark",.42,12)
	out.rod(p+Vector3(11.,-6.,4.),p+Vector3(11.,3.,4.),3.2,"stone",3.2,24)
	out.rod(p+Vector3(11.,3.,4.),p+Vector3(11.,3.3,4.),3.45,"metal",3.45,24)
	out.rod(p+Vector3(11.,3.3,4.),p+Vector3(11.,5.2,4.),3.3,"dome",.3,24)

func _tower(out: Masonry, p: Vector3) -> void:
	out.box(AABB(p+Vector3(-26.,-8.,-20.),Vector3(52.,10.,40.)),"stone",.4)
	var foot := p+Vector3.UP*2.
	const TALL := 74.
	const HALF := 5.
	for sx: float in [-1.,1.]:
		for sz: float in [-1.,1.]:
			out.rod(foot+Vector3(sx*HALF,0.,sz*HALF),foot+Vector3(sx*HALF*.8,TALL,sz*HALF*.8),.62,"rust",.5,8)
	for k in 9:
		var y := TALL*k/9.
		var r := HALF*(1.-.2*k/9.)
		var next := HALF*(1.-.2*(k+1)/9.)
		for s: float in [-1.,1.]:
			var turn: float = 1. if k%2 else -1.
			out.rod(foot+Vector3(-r*turn,y,s*r),foot+Vector3(next*turn,y+TALL/9.,s*next),.26,"rust",.26,6)
			out.rod(foot+Vector3(s*r,y,-r*turn),foot+Vector3(s*next,y+TALL/9.,next*turn),.26,"rust",.26,6)
		out.box(AABB(foot+Vector3(-r-.4,y-.2,-r-.4),Vector3(2.*r+.8,.5,2.*r+.8)),"metal",.05)
	for y: float in [24.,44.,62.]:
		out.box(AABB(foot+Vector3(-14.,y,-1.),Vector3(10.,1.5,2.)),"rust",.1)
		# Hung from a chord above, with the lines it carries slung below.
		for s: float in [-.8,.8]: out.rod(foot+Vector3(-14.,y+1.4,s),foot+Vector3(-4.6,y+5.4,s*2.),.16,"rust",.16,5)
		out.tube(PackedVector3Array([foot+Vector3(-14.4,y,.5),foot+Vector3(-11.,y-1.3,.5),foot+Vector3(-7.,y-1.5,.5),foot+Vector3(-4.,y-.3,.5)]),.22,"dark",5)
	# The lift in its middle, a hoist at the top and the mast that takes the lightning.
	out.box(AABB(foot+Vector3(-1.4,0.,-1.4),Vector3(2.8,TALL+3.,2.8)),"metal",.1)
	out.rod(foot+Vector3(6.,TALL+4.,0.),foot+Vector3(-20.,TALL+4.,0.),.5,"rust",.3,6)
	out.rod(foot+Vector3(0.,TALL,0.),foot+Vector3(0.,TALL+9.,0.),.4,"rust",.4,6)
	out.rod(foot+Vector3(0.,TALL+8.6,0.),foot+Vector3(-15.,TALL+4.3,0.),.12,"metal",.12,4)
	out.rod(foot+Vector3(0.,TALL,0.),foot+Vector3(0.,TALL+15.,0.),.35,"metal",.1,8)
	# The vehicle beside it.
	var stack := foot+Vector3(-19.,3.,0.)
	out.rod(stack,stack+Vector3.UP*44.,4.4,"shell",4.4,28)
	out.rod(stack+Vector3.UP*44.,stack+Vector3.UP*46.,4.4,"dark",3.5,28)
	out.rod(stack+Vector3.UP*46.,stack+Vector3.UP*58.,3.5,"shell",3.5,28)
	out.rod(stack+Vector3.UP*58.,stack+Vector3.UP*67.,3.5,"shell",.4,28)
	# Where its tanks are joined, the ducts down its side, and the stand and engines under it.
	for y: float in [2.6,17.,30.,43.4]: out.rod(stack+Vector3.UP*y,stack+Vector3.UP*(y+.5),4.5,"metal",4.5,28)
	for y: float in [46.2,57.6]: out.rod(stack+Vector3.UP*y,stack+Vector3.UP*(y+.35),3.58,"metal",3.58,28)
	for z: float in [-1.,1.]: out.box(AABB(stack+Vector3(3.9,2.,z*1.6-.3),Vector3(.9,41.,.6)),"shell",.1)
	for k in 4:
		var way := Vector3(cos(PI*(k+.5)*.5),0.,sin(PI*(k+.5)*.5))
		out.rod(stack+way*4.+Vector3.DOWN*3.,stack+way*4.+Vector3.UP*2.,.7,"rust",.5,8)
		out.rod(stack+way*2.+Vector3.DOWN*2.2,stack+way*2.,1.3,"dark",.7,14)

## The shuttle's flight deck, whose frame is the vehicle data's.
func cabin() -> Node3D:
	return shuttle.stage(str(vehicle.interior.stage)).group

func shuttle_cabin(interior: CraftInterior) -> void:
	interior.set_enabled(true,shuttle,vehicle)
	interior.light_windows(sun,sun)

## Park the shuttle, once its model has loaded.
func park(craft: Dictionary) -> void:
	vehicle = craft
	shuttle = CraftModel.build_craft(vehicle)
	berth.transform = Terrace.SHUTTLE
	berth.add_child(shuttle.group)
	var key := str(vehicle.stages[0].key)
	shuttle.update({"dt": 4., "attached": {key: true}, "deploy": {key: 1.}, "gear": {key: 1.}, "gimbal": {"x": 0., "z": 0.}, "flap": 0.})
