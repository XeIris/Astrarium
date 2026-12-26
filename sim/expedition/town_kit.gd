class_name TownKit
extends RefCounted

# What a town is built of: a few dozen buildings as plain solids. One function a building gives its mesh, the boxes that
# stop her there and the plainer shape it is from far off, so that none of the three can drift from the others. In the
# building's own metres: x along the street, +z out to it, its front at z = 0 and the ground at 0.
# What a surface is made of is worked out in town.gdshader from its class; windows are not geometry.

## Classes of surface, the same numbers as in town.gdshader. The first few have windows, and are also the styles a
## building is told by from far off.
enum {PLAIN, PAINT, TERRACE, SHUTTERS, FLATS, CURTAIN, RIBBON, TIMBER, SHOP, ROOF, GRAVEL, COLLEGE, PANEL, GLASS, SOLAR, METAL, BEACON, LAMP, BRICK, STAND}
const WHITE := Color(.80,.79,.75)
const STONE := Color(.50,.47,.41)
const DARK := Color(.045,.05,.056)
const CONCRETE := Color(.37,.36,.34)
const TILES := Color(.215,.098,.066)
const SLATE := Color(.075,.083,.095)
const WOOD := Color(.19,.115,.065)
const GREEN := Color(.055,.095,.038)
const COPPER := Color(.17,.33,.27)

class Shape:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()
	var uvs := PackedVector2Array()
	var index := PackedInt32Array()
	## What stops her, and what stops only the camera.
	var solids: Array[AABB] = []
	var hoods: Array[AABB] = []
	## What it is from far off: [box, height of the roof over it, its class, how far its paint is from the building's own in PAINTS
	## (town.gdshader), what covers it, whether its ridge lies along z].
	var masses: Array[Array] = []
	## Whether its first pitched roof is of slate, which its plain boxes are roofed with too.
	var slate := false
	var _roofed := false
	var mesh: ArrayMesh = null

	## A flat face, whichever way round its corners come, looking along n. `u` is measured from the middle of it.
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, of: int, tint := WHITE) -> void:
		var first := points.size()
		var side := (Vector3.UP.cross(n) if absf(n.y)<.98 else Vector3.RIGHT).normalized()
		var down := n.cross(side)
		var lo := INF
		var hi := -INF
		for p: Vector3 in [a,b,c,d]:
			lo = minf(lo,p.dot(side))
			hi = maxf(hi,p.dot(side))
		for p: Vector3 in [a,b,c,d]:
			points.append(p)
			normals.append(n)
			tints.append(Color(tint.r,tint.g,tint.b,of/255.))
			# How far along it, and how wide it is; a roof has how far down it instead.
			uvs.append(Vector2(p.dot(side)-.5*(lo+hi),p.dot(down) if of in [ROOF,GRAVEL,SOLAR] else hi-lo))
		for t: Vector3i in [Vector3i(0,1,2),Vector3i(0,2,3)]:
			var turn := (points[first+t.y]-points[first+t.x]).cross(points[first+t.z]-points[first+t.x]).dot(n)
			if absf(turn)<1e-9: continue
			index.append_array([first+t.x,first+t.z,first+t.y] if turn>0. else [first+t.x,first+t.y,first+t.z])

	## A box: its walls of one class, its top of another. `ends` is the class of the walls along x, if not the same.
	func box(at: AABB, of: int, tint := WHITE, top := GRAVEL, top_tint := CONCRETE, ends := -1, solid := true) -> void:
		var a := at.position
		var b := at.end
		quad(Vector3(a.x,a.y,b.z),Vector3(b.x,a.y,b.z),Vector3(b.x,b.y,b.z),Vector3(a.x,b.y,b.z),Vector3.BACK,of,tint)
		quad(Vector3(a.x,a.y,a.z),Vector3(b.x,a.y,a.z),Vector3(b.x,b.y,a.z),Vector3(a.x,b.y,a.z),Vector3.FORWARD,of,tint)
		for x: float in [a.x,b.x]: quad(Vector3(x,a.y,a.z),Vector3(x,a.y,b.z),Vector3(x,b.y,b.z),Vector3(x,b.y,a.z),Vector3(-1. if x==a.x else 1.,0.,0.),ends if ends>=0 else of,tint)
		if top>=0: quad(Vector3(a.x,b.y,a.z),Vector3(b.x,b.y,a.z),Vector3(b.x,b.y,b.z),Vector3(a.x,b.y,b.z),Vector3.UP,top,top_tint)
		if a.y>.3: quad(Vector3(a.x,a.y,a.z),Vector3(b.x,a.y,a.z),Vector3(b.x,a.y,b.z),Vector3(a.x,a.y,b.z),Vector3.DOWN,PLAIN,tint)
		if solid: solids.append(at)

	## Plain trim that nothing walks into.
	func bit(at: AABB, tint := WHITE, of := PLAIN) -> void:
		box(at,of,tint,of,tint,-1,false)

	## A pitched roof over a box whose top is at `y`, its ridge along x, with the gables under it. `out` is its eaves'.
	func gable(at: AABB, up: float, tint := TILES, wall := PAINT, wall_tint := WHITE, out := .35) -> void:
		_lid(tint)
		var y := at.end.y
		var z := at.get_center().z
		var half := at.size.z*.5
		var drop := out*up/half
		for s: float in [-1.,1.]:
			var n := Vector3(0.,half,s*up).normalized()
			var eave := z+s*(half+out)
			quad(Vector3(at.position.x-out*.5,y-drop,eave),Vector3(at.end.x+out*.5,y-drop,eave),Vector3(at.end.x+out*.5,y+up,z),Vector3(at.position.x-out*.5,y+up,z),n,ROOF,tint)
			var x := at.position.x if s<0. else at.end.x
			quad(Vector3(x,y,at.position.z),Vector3(x,y,at.end.z),Vector3(x,y+up,z),Vector3(x,y+up,z),Vector3(s,0.,0.),wall,wall_tint)

	## The same across the box, its ridge along z.
	func gable_z(at: AABB, up: float, tint := TILES, wall := PAINT, wall_tint := WHITE, out := .35) -> void:
		_lid(tint)
		var y := at.end.y
		var x := at.get_center().x
		var half := at.size.x*.5
		var drop := out*up/half
		for s: float in [-1.,1.]:
			var n := Vector3(s*up,half,0.).normalized()
			var eave := x+s*(half+out)
			quad(Vector3(eave,y-drop,at.position.z-out*.5),Vector3(eave,y-drop,at.end.z+out*.5),Vector3(x,y+up,at.end.z+out*.5),Vector3(x,y+up,at.position.z-out*.5),n,ROOF,tint)
			var z := at.position.z if s<0. else at.end.z
			quad(Vector3(at.position.x,y,z),Vector3(at.end.x,y,z),Vector3(x,y+up,z),Vector3(x,y+up,z),Vector3(0.,0.,s),wall,wall_tint)

	## Four slopes to a flat top `in_` metres in from the walls: a mansard, or a hip where they meet.
	func hip(at: AABB, up: float, in_: float, tint := SLATE, top := GRAVEL) -> void:
		_lid(tint)
		var y := at.end.y
		var a := at.position
		var b := at.end
		var c := Vector3(minf(a.x+in_,at.get_center().x),y+up,minf(a.z+in_,at.get_center().z))
		var d := Vector3(maxf(b.x-in_,at.get_center().x),y+up,maxf(b.z-in_,at.get_center().z))
		quad(Vector3(a.x,y,b.z),Vector3(b.x,y,b.z),Vector3(d.x,y+up,d.z),Vector3(c.x,y+up,d.z),Vector3(0.,b.z-d.z,up).normalized(),ROOF,tint)
		quad(Vector3(a.x,y,a.z),Vector3(b.x,y,a.z),Vector3(d.x,y+up,c.z),Vector3(c.x,y+up,c.z),Vector3(0.,c.z-a.z,-up).normalized(),ROOF,tint)
		quad(Vector3(a.x,y,a.z),Vector3(a.x,y,b.z),Vector3(c.x,y+up,d.z),Vector3(c.x,y+up,c.z),Vector3(-up,c.x-a.x,0.).normalized(),ROOF,tint)
		quad(Vector3(b.x,y,a.z),Vector3(b.x,y,b.z),Vector3(d.x,y+up,d.z),Vector3(d.x,y+up,c.z),Vector3(up,b.x-d.x,0.).normalized(),ROOF,tint)
		if d.x-c.x>.1 and d.z-c.z>.1: quad(Vector3(c.x,y+up,c.z),Vector3(d.x,y+up,c.z),Vector3(d.x,y+up,d.z),Vector3(c.x,y+up,d.z),Vector3.UP,top,CONCRETE)

	## A round thing standing at `c`, from radius `r` to `r2` at its top.
	func drum(c: Vector3, r: float, up: float, of := PLAIN, tint := WHITE, r2 := -1., sides := 16, solid := true) -> void:
		var top := r2 if r2>=0. else r
		for k in sides:
			var a := TAU*k/sides
			var b := TAU*(k+1)/sides
			var u := Vector3(cos(a),0.,sin(a))
			var v := Vector3(cos(b),0.,sin(b))
			var n := ((u+v).normalized()*up+Vector3.UP*(r-top)).normalized()
			quad(c+u*r,c+v*r,c+v*top+Vector3.UP*up,c+u*top+Vector3.UP*up,n,of,tint)
			if top>.05: quad(c+Vector3.UP*up,c+u*top+Vector3.UP*up,c+v*top+Vector3.UP*up,c+Vector3.UP*up,Vector3.UP,PLAIN,tint*.9)
		if solid:
			var w := maxf(r,top)*.924
			solids.append(AABB(c-Vector3(w,0.,w*.42),Vector3(2.*w,up,.84*w)))
			solids.append(AABB(c-Vector3(w*.42,0.,w),Vector3(.84*w,up,2.*w)))

	func dome(c: Vector3, r: float, up: float, tint := WHITE, of := PLAIN, sides := 16) -> void:
		const RINGS := 4
		for j in RINGS:
			var a := PI*.5*j/RINGS
			var b := PI*.5*(j+1)/RINGS
			drum(c+Vector3.UP*up*sin(a),r*cos(a),up*(sin(b)-sin(a)),of,tint,r*cos(b),sides,false)

	## The box that all of it fills, or if it is drawn only from near by, what stops her there.
	func bounds() -> AABB:
		if mesh!=null and mesh.get_surface_count()>0: return mesh.get_aabb()
		var out := AABB()
		for i in solids.size(): out = solids[i] if i==0 else out.merge(solids[i])
		return out

	func _lid(tint: Color) -> void:
		if not _roofed: slate = tint==SLATE
		_roofed = true

	## What it is from far off. Where nothing is said, that is its solids.
	func mass(at: AABB, roof := 0., of := PLAIN, paint := 0, lid := 0, across := false) -> void:
		masses.append([at,roof,of,paint,lid,across])

	func finish() -> void:
		mesh = ArrayMesh.new()
		if index.is_empty(): return
		var rows := []
		rows.resize(Mesh.ARRAY_MAX)
		rows[Mesh.ARRAY_VERTEX] = points
		rows[Mesh.ARRAY_NORMAL] = normals
		rows[Mesh.ARRAY_COLOR] = tints
		rows[Mesh.ARRAY_TEX_UV] = uvs
		rows[Mesh.ARRAY_INDEX] = index
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,rows)

static func _v(x: float, y: float, z: float, w: float, h: float, d: float) -> AABB:
	return AABB(Vector3(x,y,z),Vector3(w,h,d))

## The districts, each of which keeps its own. A row of its MODELS is [what makes it, its arguments, its class from far off, its width
## along the street, its depth], a row of its BESIDE what stands with a building as one of its own, and
## ALSO names near models that no block has, such as a tram's.
static func kits() -> Array[GDScript]:
	return [TownHomes,TownCentre,TownCollege,TownSights,TownWorks,TownStreet]

static var _also := ["lamp_post","jetty","pylon"]
static var _rows := {}
static var _beside := {}
static var _of := {}

static func _read() -> void:
	_lock.lock()
	if _rows.is_empty():
		for kit in kits():
			var told := kit.get_script_constant_map()
			for id: String in told.MODELS: _of[id] = kit
			_beside.merge(told.get("BESIDE",{}))
			_also.append_array(told.get("ALSO",[]))
			_rows.merge(told.MODELS)
	_lock.unlock()

## A building's row, by its name.
static func row(id: String) -> Array:
	_read()
	return _rows[id]

static func names() -> Array:
	_read()
	return _rows.keys()

static func beside(id: String) -> Array:
	_read()
	return _beside.get(id,[])

## Its two near models, in full and lighter, are one file, if it has any (model_sources/campus/town_kit.py).
const NEAR := "res://assets/campus/town/"
static func files() -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in names()+_also: if ResourceLoader.exists(NEAR+id+".glb"): out.append(NEAR+id+".glb")
	return out

static var _made := {}
static var _lock := Mutex.new()

## A building by its name. Any thread may ask.
static func model(id: String) -> Shape:
	_read()
	_lock.lock()
	var out: Shape = _made.get(id)
	if out==null:
		out = Shape.new()
		_of[id].callv(_rows[id][0],[out]+_rows[id][1])
		if out.masses.is_empty():
			for box in out.solids: out.mass(box,0.,_rows[id][2])
		out.finish()
		_made[id] = out
	_lock.unlock()
	return out

static func release() -> void:
	_lock.lock()
	_made.clear()
	_lock.unlock()

## What covers a far box where it is not what its class has, on top of that class in what its instance says (town.gdshader).
enum {SLATED = 32, GLASSED = 64}

## The plainest building: a box one across whose ridge the shader lifts by as much as its instance says.
static func far_box() -> ArrayMesh:
	var s := Shape.new()
	const H := .5
	s.quad(Vector3(-H,0.,H),Vector3(H,0.,H),Vector3(H,1.,H),Vector3(-H,1.,H),Vector3.BACK,STAND)
	s.quad(Vector3(-H,0.,-H),Vector3(H,0.,-H),Vector3(H,1.,-H),Vector3(-H,1.,-H),Vector3.FORWARD,STAND)
	for x: float in [-H,H]:
		s.quad(Vector3(x,0.,-H),Vector3(x,0.,H),Vector3(x,1.,H),Vector3(x,1.,-H),Vector3(signf(x),0.,0.),STAND)
		# The gable: its last corner is the ridge's.
		s.quad(Vector3(x,1.,-H),Vector3(x,1.,H),Vector3(x,1.0001,0.),Vector3(x,1.0001,0.),Vector3(signf(x),0.,0.),STAND)
	for z: float in [-H,H]: s.quad(Vector3(-H,1.,z),Vector3(H,1.,z),Vector3(H,1.0001,0.),Vector3(-H,1.0001,0.),Vector3.UP,ROOF)
	s.finish()
	return s.mesh
