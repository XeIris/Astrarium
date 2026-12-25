class_name Roads
extends RefCounted

# The island road from Launch round to Academic, and the rocket road to the pads: how high each
# runs, how to find it from any point, and what it is drawn as. In the terrace's metres. The way
# is the map's (Crescent.road); the height follows the country under it, eased.

const Masonry := preload("res://sim/expedition/masonry.gd")
const Garden := preload("res://sim/expedition/garden.gd")
## Half the driven surface, then the verge beside it, then how far its bank reaches, m.
const HALF := 3.7
const VERGE := 5.2
const BANK := 14.
const FALL := 3.2
## How far over the water a bridge's deck is, and where the ground is too far down for a bank.
const DECK := 5.6
const DROP := 3.4
## How far under a station's floor the road passes it.
const KERB := .12
const CELL := 120.

static var _held: Roads = null

var way: Crescent.Way
var tall := PackedFloat32Array()
var _cells := {}

static func held() -> Roads:
	if _held==null: _held = Roads.new()
	return _held

static func release() -> void:
	_held = null

func _init() -> void:
	way = Crescent.road()
	var country := Country.held()
	var n := way.points.size()
	var raw := PackedFloat64Array()
	for p in way.points:
		var y := country.at(p)
		raw.append(maxf(y+.5,Crescent.WATER+DECK) if y<Crescent.WATER+1.4 else y+.5)
	# A bridge's climb begins well before its water, and no hump is shorter than a lorry minds.
	for k in 3: raw = Crescent.Way._smooth(raw,28)
	var stands: Array[Vector3] = []
	# At Launch it runs into the pads' road and the car park, level with both.
	for id: String in Crescent.STOPS: stands.append(Crescent.stand(id).origin-Vector3.UP*(.01 if id=="launch" else KERB))
	for i in n:
		var y := raw[i]
		for at: Vector3 in stands:
			var off := Vector2(at.x,at.z).distance_to(way.points[i])
			if off<700.: y = lerpf(at.y,y,smoothstep(330.,700.,off))
		tall.append(y)
	for i in n-1:
		var key := Vector2i((way.points[i]/CELL).floor())
		if not _cells.has(key): _cells[key] = PackedInt32Array()
		_cells[key].append(i)

## The nearest of the road to p: {off (m from its middle, + to the right of the way it runs), s, y}, or {} if
## it is more than a cell away.
func near(p: Vector2) -> Dictionary:
	var best := INF
	var out := {}
	var key := Vector2i((p/CELL).floor())
	for x in range(key.x-1,key.x+2):
		for z in range(key.y-1,key.y+2):
			for i: int in _cells.get(Vector2i(x,z),PackedInt32Array()):
				var a := way.points[i]
				var b := way.points[i+1]
				var t := clampf((p-a).dot(b-a)/(b-a).length_squared(),0.,1.)
				var d := p.distance_squared_to(a.lerp(b,t))
				if d>=best: continue
				best = d
				out = {"off": sqrt(d)*signf((b-a).cross(p-a)), "s": way.length*(i+t)/(way.points.size()-1), "y": lerpf(tall[i],tall[i+1],t)}
	return out

## How far along the road its nearest point to p is, however far that is.
func nearest(p: Vector2) -> float:
	var here := near(p)
	if not here.is_empty(): return here.s
	var best := 0
	for i in way.points.size():
		if way.points[i].distance_squared_to(p)<way.points[best].distance_squared_to(p): best = i
	return way.length*best/(way.points.size()-1)

## What is underfoot at p when the ground beside the road is at `y`: the road, its verge or its bank.
func over(p: Vector2, y: float) -> float:
	var here := near(p)
	if here.is_empty(): return y
	var off := absf(here.off)
	if off<=HALF: return here.y
	if off<=VERGE: return here.y-.05
	if off<BANK: return maxf(y,here.y-.05-FALL*(off-VERGE)/(BANK-VERGE))
	return y

## Whether the road is on a bridge there, between parapets.
func bridge(s: float) -> bool:
	return Country.held().at(way.points[clampi(roundi(s/way.length*(way.points.size()-1)),0,way.points.size()-1)])<height(s)-DROP

func height(s: float) -> float:
	var u := clampf(s/way.length,0.,1.)*(tall.size()-1)
	var i := mini(floori(u),tall.size()-2)
	return lerpf(tall[i],tall[i+1],u-i)

## A place on the road: -z the way it runs, `off` metres to the right of its middle.
func pose(s: float, off := 0.) -> Transform3D:
	var a := way.place(s-4.)
	var b := way.place(s+4.)
	var ahead := Vector3(b.x-a.x,height(s+4.)-height(s-4.),b.z-a.z).normalized()
	var p := way.place(s)
	return Transform3D(Basis.looking_at(ahead),Vector3(p.x,height(s),p.z)).translated_local(Vector3(off,0.,0.))

# DRAWING

## Every road, in pieces. Safe on a worker thread.
func draw(campus: Campus) -> Node3D:
	var node := Node3D.new()
	node.name = "Roads"
	const PIECE := 80
	var n := way.points.size()
	for from in range(0,n-1,PIECE):
		var out := Masonry.new()
		_piece(out,from,mini(from+PIECE,n-1))
		_place(node,out,campus,"Road",5000.)
	_furnish(campus,node)
	for w: Crescent.Way in Crescent.rockets():
		var m := w.points.size()
		for from in range(0,m-1,PIECE):
			var out := Masonry.new()
			_crawl(out,w,from,mini(from+PIECE,m-1))
			_place(node,out,campus,"Crawlerway",9000.)
	_strip(campus,node)
	return node

static func _place(node: Node3D, out: Masonry, campus: Campus, name_: String, seen: float) -> void:
	var group := Node3D.new()
	group.name = name_
	out.build(group,campus._finish)
	for child: Node in group.get_children():
		if child is GeometryInstance3D:
			child.visibility_range_end = seen
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(group)

func _edge(i: int, off: float, y := 0.) -> Vector3:
	var a := way.points[maxi(i-1,0)]
	var b := way.points[mini(i+1,way.points.size()-1)]
	var right := (b-a).normalized().orthogonal()*-1.
	var p := way.points[i]+right*off
	return Vector3(p.x,tall[i]+y,p.y)

func _piece(out: Masonry, from: int, to: int) -> void:
	var country := Country.held()
	const STEP := 2
	for i in range(from,to,STEP):
		var k := mini(i+STEP,to)
		var over_water := country.at(way.points[i])<tall[i]-DROP
		var s := way.length*i/(way.points.size()-1)
		var on := way.length*k/(way.points.size()-1)
		_lane(out,i,k,s,on)
		for side: float in [-1.,1.]:
			_band(out,"road_verge" if not over_water else "road_deck",i,k,side,HALF,VERGE,0.,-.05 if not over_water else .0)
			if not over_water:
				_band(out,"land",i,k,side,VERGE,BANK,-.05,-.05-FALL)
				continue
			# A bridge: its edge beam, a parapet, and a rail along it.
			_band(out,"road_deck",i,k,side,VERGE,VERGE+.02,0.,.55)
			_band(out,"road_deck",i,k,side,VERGE+.02,VERGE+.30,.55,.55)
			_band(out,"road_deck",i,k,side,VERGE+.30,VERGE+.31,.55,-1.3)
			_band(out,"road_deck",i,k,side,VERGE+.31,0.,-1.3,-1.3)
			out.rod(_edge(i,side*(VERGE+.15),1.02),_edge(k,side*(VERGE+.15),1.02),.045,"court_steel",-1.,6)
			out.rod(_edge(i,side*(VERGE+.15),.5),_edge(i,side*(VERGE+.15),1.02),.03,"court_steel",-1.,6)
		if over_water and i%6==0:
			var foot := _edge(i,0.,-1.3)
			for side: float in [-3.2,3.2]:
				var top := _edge(i,side,-1.2)
				out.rod(Vector3(top.x,Crescent.WATER-5.,top.z),top,.75,"room_tide",.75,14)
			var way_ := (_edge(i,1.)-_edge(i,0.)).normalized()
			out.batch("road_deck")
			out.rod(foot-way_*4.6+Vector3.UP*.1,foot+way_*4.6+Vector3.UP*.1,.62,"road_deck",.62,8)

# The driven surface. Its uv is metres across and along, which the paint goes by.
func _lane(out: Masonry, i: int, k: int, s: float, on: float) -> void:
	var batch := out.batch("road")
	var first := batch.points.size()
	var ahead := (_edge(k,0.)-_edge(i,0.)).normalized()
	for row: Array in [[i,-HALF,s],[i,HALF,s],[k,HALF,on],[k,-HALF,on]]: batch.corner(_edge(row[0],row[1]),Vector3.UP,ahead,Vector2(row[2],row[1]))
	batch.face(first,first+1,first+2,Vector3.UP)
	batch.face(first,first+2,first+3,Vector3.UP)

func _band(out: Masonry, mat: String, i: int, k: int, side: float, a: float, b: float, ya: float, yb: float) -> void:
	var p := _edge(i,side*a,ya)
	var q := _edge(i,side*b,yb)
	var r := _edge(k,side*b,yb)
	var t := _edge(k,side*a,ya)
	var n := (r-p).cross(q-p).normalized()
	if n.length_squared()<.5: n = Vector3.UP
	# Its face is the side away from the road's own inside: up for what lies flat, out for what stands.
	var out_ := (_edge(i,side)-_edge(i,0.)).normalized()
	var want := Vector3.UP if absf(yb-ya)<absf(b-a) else out_*(1. if yb<ya else -1.)
	if n.dot(want)<0.: n = -n
	out.batch(mat).quad(p,q,r,t,n)

# Posts along the open road, lamps near a station, and a board before each area.
func _furnish(campus: Campus, node: Node3D) -> void:
	var out := Masonry.new()
	var stands := {}
	for id: String in Crescent.STOPS: stands[id] = near(_flat(Crescent.stand(id).origin)).get("s",-1.)
	var s := 30.
	var k := 0
	while s<way.length-20.:
		var away := INF
		for id: String in stands: away = minf(away,absf(s-stands[id]))
		if away>420.:
			var at := pose(s,VERGE-.35 if k%2 else -VERGE+.35)
			out.box(AABB(at.origin+Vector3(-.045,-.3,-.045),Vector3(.09,1.2,.09)),"court_flash",.01)
			out.box(AABB(at.origin+Vector3(-.05,.66,-.05),Vector3(.10,.12,.10)),"court_frame",0.)
		s += 30.
		k += 1
	_place(node,out,campus,"Posts",420.)

static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

# The rocket road: two broad beds of river stone with grass between, on the country as it lies.
func _crawl(out: Masonry, w: Crescent.Way, from: int, to: int) -> void:
	var country := Country.held()
	var edge := func(i: int, off: float) -> Vector3:
		var a := w.points[maxi(i-1,0)]
		var b := w.points[mini(i+1,w.points.size()-1)]
		var p: Vector2 = w.points[i]+(b-a).normalized().orthogonal()*-off
		return Vector3(p.x,maxf(country.at(w.points[i]),Crescent.WATER+2.6)+.55,p.y)
	for i in range(from,to,4):
		var k := mini(i+4,to)
		for x: Vector2 in [Vector2(-20.,-7.),Vector2(7.,20.)]:
			out.batch("road_stone").quad(edge.call(i,x.x),edge.call(i,x.y),edge.call(k,x.y),edge.call(k,x.x),Vector3.UP)
		out.batch("land").quad(edge.call(i,-7.),edge.call(i,7.),edge.call(k,7.),edge.call(k,-7.),Vector3.UP)
		for side: float in [-1.,1.]:
			var foot := func(j: int) -> Vector3: return edge.call(j,side*32.)-Vector3.UP*4.5
			var p := [edge.call(i,side*20.),foot.call(i),foot.call(k),edge.call(k,side*20.)]
			var n: Vector3 = (p[2]-p[0]).cross(p[1]-p[0]).normalized()
			out.batch("land").quad(p[0],p[1],p[2],p[3],n if n.y>0. else -n)

# The runway, its thresholds and centre line.
func _strip(campus: Campus, node: Node3D) -> void:
	var out := Masonry.new()
	var mid := Crescent.at(Crescent.RUNWAY.at.x,Crescent.RUNWAY.at.y)
	var ahead := Crescent.bearing(Crescent.RUNWAY.heads)
	var side := ahead.cross(Vector3.UP)
	var y := Country.held().at(_flat(mid))
	var half: float = .5*Crescent.RUNWAY.long
	var wide: float = .5*Crescent.RUNWAY.wide
	var lay := func(a: float, b: float, u: float, v: float, up: float, mat: String) -> void:
		var c := Vector3(mid.x,y+up,mid.z)
		out.batch(mat).quad(c+ahead*a+side*u,c+ahead*a+side*v,c+ahead*b+side*v,c+ahead*b+side*u,Vector3.UP)
	for i in 16: lay.call(-half+i*half/8.,-half+(i+1)*half/8.,-wide,wide,1.2,"road_runway")
	for i in 52: lay.call(-half+60.+i*60.,-half+90.+i*60.,-.45,.45,1.24,"court_line")
	for end: float in [-1.,1.]:
		for k in 8: lay.call(end*(half-12.),end*(half-42.),-wide+3.+k*5.4,-wide+5.+k*5.4,1.24,"court_line")
	_place(node,out,campus,"Runway",16000.)
