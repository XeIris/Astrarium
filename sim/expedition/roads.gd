class_name Roads
extends RefCounted

# The island road from Launch round to Academic, the rocket road to the pads and the runway: how high
# each runs, how to find it from any point, and what it is drawn as. In the terrace's metres. The way
# is the map's (Crescent.road); the height follows the country under it, eased, and stays over it.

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
## The rocket road's two beds, their bank and its fall, and what the runway stands up on.
const BED := 20.
const BED_BANK := 12.
const BED_FALL := 4.5
const STRIP_UP := 1.2
const STRIP_BANK := 16.
## The maglev's beam: half its width, and how far under a train's floor it reaches.
const BEAM := 1.45
const DEEP := 1.95
## Half as wide as the foot of a launch pad.
const PAD := 140.

static var _held: Roads = null

var way: Crescent.Way
var tall := PackedFloat32Array()
var road: Course
## The ways to the pads, and each one's heights.
var rockets: Array = []
var beds := Course.new()
## The underside of the maglev's beam.
var line := Course.new()
# The runway's middle, with -z along it.
var _runway := Transform3D.IDENTITY
var _off_runway := Transform3D.IDENTITY

# Ways with a height at each of their points, and which of them are near any place.
class Course:
	const CELL := 40.
	var points := PackedVector2Array()
	var tall := PackedFloat32Array()
	var length := 0.
	var _cells := {}

	## One more way, from end to end.
	func add(points_: PackedVector2Array, tall_: PackedFloat32Array, long: float) -> void:
		var first := points.size()
		points.append_array(points_)
		tall.append_array(tall_)
		length += long
		for i in range(first,points.size()-1):
			var key := Vector2i((points[i]/CELL).floor())
			if not _cells.has(key): _cells[key] = PackedInt32Array()
			_cells[key].append(i)

	## The nearest of it to p: {off (m from its middle, + to the right of the way it runs), s, y, right}, or {} if
	## that is more than `reach` cells away.
	func near(p: Vector2, reach := 1) -> Dictionary:
		var best := INF
		var at := -1
		var on := 0.
		var key := Vector2i((p/CELL).floor())
		for x in range(key.x-reach,key.x+reach+1):
			for z in range(key.y-reach,key.y+reach+1):
				for i: int in _cells.get(Vector2i(x,z),PackedInt32Array()):
					var a := points[i]
					var along := points[i+1]-a
					var t := clampf((p-a).dot(along)/along.length_squared(),0.,1.)
					var d := p.distance_squared_to(a+along*t)
					if d>=best: continue
					best = d
					at = i
					on = t
		if at<0: return {}
		var ahead := (points[at+1]-points[at]).normalized()
		return {"off": sqrt(best)*(1. if ahead.cross(p-points[at])>=0. else -1.), "s": length*(at+on)/(points.size()-1), "y": lerpf(tall[at],tall[at+1],on), "right": Vector2(-ahead.y,ahead.x)}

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
	raw = _over(way.points,raw,VERGE,.16)
	var stands: Array[Vector3] = []
	# At either end it runs into a car park, and at Launch the pads' road too, level with them.
	for id: String in Crescent.STOPS: stands.append(Crescent.stand(id).origin-Vector3.UP*(.01 if id in ["launch","terrace"] else KERB))
	for i in n:
		var y := raw[i]
		for at: Vector3 in stands:
			var off := Vector2(at.x,at.z).distance_to(way.points[i])
			if off<700.: y = lerpf(at.y,y,smoothstep(330.,700.,off))
		tall.append(y)
	road = Course.new()
	road.add(way.points,tall,way.length)
	for w: Crescent.Way in Crescent.rockets():
		var low := PackedFloat64Array()
		for p in w.points: low.append(maxf(country.at(p),Crescent.WATER+2.6)+.55)
		low = _over(w.points,Crescent.Way._smooth(low,6),BED,.2)
		var up := PackedFloat32Array(Array(low))
		rockets.append([w,up])
		beds.add(w.points,up,w.length)
	for row: Array in Crescent.legs():
		var leg: Crescent.Line = row[1]
		var under := PackedFloat32Array()
		for i in leg.points.size(): under.append(leg.height(leg.length*i/(leg.points.size()-1))-DEEP)
		line.add(leg.points,under,leg.length)
	var mid := Crescent.at(Crescent.RUNWAY.at.x,Crescent.RUNWAY.at.y)
	mid.y = country.at(_flat(mid))+STRIP_UP
	_runway = Transform3D(Basis.looking_at(Crescent.bearing(Crescent.RUNWAY.heads)),mid)
	_off_runway = _runway.affine_inverse()
	_taxiway()

## The taxiway, from the end of the airport's apron to the near end of the runway: half as wide as it is, how far its bank
## runs out and how far down that goes, m.
const TAXI := 11.5
const TAXI_BANK := 15.
const TAXI_FALL := 3.
var taxi := Course.new()

func _taxiway() -> void:
	var home := Crescent.frame("air")
	var from := home*Vector3(AirPark.APRON.position.x,Crescent.LEVEL,230.)
	var to := _runway*Vector3(0.,0.,(-.5 if (_runway*Vector3(0.,0.,-1600.)).distance_to(from)<(_runway*Vector3(0.,0.,1600.)).distance_to(from) else .5)*Crescent.RUNWAY.long)
	var in_ := (_runway.origin-to).normalized()
	var a := _flat(from)
	var b := _flat(from-home.basis.x*480.)
	var c := _flat(to-in_*520.)
	var d := _flat(to)
	const N := 112
	var points := PackedVector2Array()
	for i in N+1: points.append(a.bezier_interpolate(b,c,d,float(i)/N))
	var raw := PackedFloat64Array()
	var long := 0.
	for i in N+1:
		raw.append(Country.held().at(points[i])+.5)
		if i>0: long += points[i].distance_to(points[i-1])
	for k in 3: raw = Crescent.Way._smooth(raw,14)
	raw = _over(points,raw,TAXI,.16)
	var tall := PackedFloat32Array()
	for i in N+1:
		var end := lerpf(from.y-.01,_runway.origin.y-.01,smoothstep(.4,.6,float(i)/N))
		tall.append(lerpf(end,raw[i],smoothstep(0.,12.,i)*smoothstep(0.,12.,N-i)))
	taxi.add(points,tall,long)

# Heights along a way, lifted wherever the country beside its middle comes to within `spare` of them. That is drawn in
# flat pieces 64 m across, whose creases an eased height knows nothing of.
static func _over(points: PackedVector2Array, from: PackedFloat64Array, half: float, spare: float) -> PackedFloat64Array:
	const REACH := 12
	var country := Country.held()
	var n := points.size()
	var want := PackedFloat64Array()
	for i in n:
		var side := (points[mini(i+1,n-1)]-points[maxi(i-1,0)]).normalized().orthogonal()*half
		var top := -INF
		for k in 5: top = maxf(top,country.at(points[i]+side*(k*.5-1.)))
		want.append(maxf(0.,top+spare-from[i]))
	var most := PackedFloat64Array()
	for i in n:
		var here := 0.
		for k in range(maxi(i-REACH,0),mini(i+REACH,n-1)+1): here = maxf(here,want[k])
		most.append(here)
	# Eased over no more than it was spread, it is nowhere less than what is wanted.
	most = Crescent.Way._smooth(Crescent.Way._smooth(most,REACH/2),REACH/2)
	for i in n: most[i] += from[i]
	return most

## The nearest of the road to p (Course.near), or {} if it is more than some 120 m away.
func near(p: Vector2) -> Dictionary:
	return road.near(p,3)

## How far along the road its nearest point to p is, however far that is.
func nearest(p: Vector2) -> float:
	var here := near(p)
	if not here.is_empty(): return here.s
	const COARSE := 16
	var best := 0
	for i in range(0,way.points.size(),COARSE):
		if way.points[i].distance_squared_to(p)<way.points[best].distance_squared_to(p): best = i
	for i in range(maxi(best-COARSE,0),mini(best+COARSE,way.points.size())):
		if way.points[i].distance_squared_to(p)<way.points[best].distance_squared_to(p): best = i
	return way.length*best/(way.points.size()-1)

## How far p is from the nearest edge of a road's verge, a rocket road, the runway or the line's beam, m, for who
## would plant or build there. Under 0 on one of them.
func clear(p: Vector2) -> float:
	var q := _off_runway*Vector3(p.x,0.,p.y)
	var room := maxf(absf(q.x)-.5*Crescent.RUNWAY.wide,absf(q.z)-.5*Crescent.RUNWAY.long)
	for row: Array in [[road,VERGE],[beds,BED],[taxi,TAXI],[line,BEAM]]:
		var here: Dictionary = row[0].near(p)
		if not here.is_empty(): room = minf(room,absf(here.off)-row[1])
	return room

## The same, of the towns and the tramways too, for who plants.
func spare(p: Vector2) -> float:
	return minf(clear(p),minf(Towns.held().clear(p),Trams.clear(p)))

## What is underfoot at p when the ground there is at `y`: the road, its verge or its bank, the rocket road, the runway,
## or that ground.
func over(p: Vector2, y: float) -> float:
	var here := road.near(p)
	if not here.is_empty():
		var off := absf(here.off)
		if off<=HALF: return here.y
		if off<=VERGE: return here.y-.05
		# A bridge has none.
		if off<BANK and not bridge(here.s): y = maxf(y,here.y-.05-FALL*(off-VERGE)/(BANK-VERGE))
	var bed := beds.near(p)
	if not bed.is_empty():
		var off := absf(bed.off)-BED
		if off<BED_BANK: y = maxf(y,bed.y-BED_FALL*maxf(off,0.)/BED_BANK)
	var strip := taxi.near(p)
	if not strip.is_empty():
		var off := absf(strip.off)-TAXI
		if off<TAXI_BANK: y = maxf(y,strip.y-TAXI_FALL*maxf(off,0.)/TAXI_BANK)
	return maxf(maxf(y,runway(p)),Trams.bed(p,y))

## Height of the runway or its bank at p, or -INF.
func runway(p: Vector2) -> float:
	var q := _off_runway*Vector3(p.x,0.,p.y)
	var off := maxf(absf(q.x)-.5*Crescent.RUNWAY.wide,absf(q.z)-.5*Crescent.RUNWAY.long)
	if off>=STRIP_BANK: return -INF
	return _runway.origin.y-(STRIP_UP+.5)*maxf(off,0.)/STRIP_BANK

func strip_top() -> float:
	return _runway.origin.y

## The way out from under the maglev's beam for something as wide as `r` at p whose top is at height `top`, m.
func beam(p: Vector2, r: float, top: float) -> Vector2:
	var here := line.near(p)
	if here.is_empty() or here.y>top: return Vector2.ZERO
	var deep: float = BEAM+r-absf(here.off)
	return here.right*signf(here.off)*deep if deep>0. else Vector2.ZERO

## The way out of the stone foot of a launch pad for something `r` across at p, which is where a rocket road ends.
static func pad(p: Vector2, r: float) -> Vector2:
	for row: Dictionary in Crescent.PADS.values():
		var at := Crescent.at(row.at.x,row.at.y)
		var foot := Rect2(at.x-PAD,at.z-PAD,2.*PAD,2.*PAD)
		if foot.grow(r).has_point(p): return Precinct._push(p,foot,r)-p
	return Vector2.ZERO

## How far from `a` toward `b` a view gets before the maglev's beam, 0 to 1. In the terrace's metres.
func sight(a: Vector3, b: Vector3) -> float:
	if line.near(Vector2(a.x,a.z)).is_empty() and line.near(Vector2(b.x,b.z)).is_empty(): return 1.
	const TRIES := 24
	for i in range(1,TRIES+1):
		var p := a.lerp(b,float(i)/TRIES)
		var here := line.near(Vector2(p.x,p.z))
		if not here.is_empty() and absf(here.off)<BEAM+.25 and p.y>here.y-.2 and p.y<here.y+DEEP+.5: return float(i-1)/TRIES
	return 1.

## The highest a camera over p may be without going into the beam from below: it dips as it passes under.
func headroom(p: Vector3) -> float:
	var here := line.near(Vector2(p.x,p.z))
	if here.is_empty() or p.y>here.y+DEEP+.5: return INF
	return here.y-.4+1.1*maxf(0.,absf(here.off)-BEAM-.4)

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
	for row: Array in rockets:
		var m: int = row[0].points.size()
		for from in range(0,m-1,PIECE):
			var out := Masonry.new()
			_crawl(out,row[0],row[1],from,mini(from+PIECE,m-1))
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

# The rocket road: two broad beds of river stone with grass between.
func _crawl(out: Masonry, w: Crescent.Way, up: PackedFloat32Array, from: int, to: int) -> void:
	var edge := func(i: int, off: float) -> Vector3:
		var a := w.points[maxi(i-1,0)]
		var b := w.points[mini(i+1,w.points.size()-1)]
		var p: Vector2 = w.points[i]+(b-a).normalized().orthogonal()*-off
		return Vector3(p.x,up[i],p.y)
	for i in range(from,to,2):
		var k := mini(i+2,to)
		for x: Vector2 in [Vector2(-20.,-7.),Vector2(7.,20.)]:
			out.batch("road_stone").quad(edge.call(i,x.x),edge.call(i,x.y),edge.call(k,x.y),edge.call(k,x.x),Vector3.UP)
		out.batch("land").quad(edge.call(i,-7.),edge.call(i,7.),edge.call(k,7.),edge.call(k,-7.),Vector3.UP)
		for side: float in [-1.,1.]:
			var foot := func(j: int) -> Vector3: return edge.call(j,side*(BED+BED_BANK))-Vector3.UP*BED_FALL
			var p := [edge.call(i,side*20.),foot.call(i),foot.call(k),edge.call(k,side*20.)]
			var n: Vector3 = (p[2]-p[0]).cross(p[1]-p[0]).normalized()
			out.batch("land").quad(p[0],p[1],p[2],p[3],n if n.y>0. else -n)

# The runway, its thresholds and centre line.
func _strip(campus: Campus, node: Node3D) -> void:
	var out := Masonry.new()
	var mid := Crescent.at(Crescent.RUNWAY.at.x,Crescent.RUNWAY.at.y)
	var ahead := Crescent.bearing(Crescent.RUNWAY.heads)
	var side := ahead.cross(Vector3.UP)
	var y := _runway.origin.y-STRIP_UP
	var half: float = .5*Crescent.RUNWAY.long
	var wide: float = .5*Crescent.RUNWAY.wide
	var lay := func(a: float, b: float, u: float, v: float, up: float, mat: String) -> void:
		var c := Vector3(mid.x,y+up,mid.z)
		out.batch(mat).quad(c+ahead*a+side*u,c+ahead*a+side*v,c+ahead*b+side*v,c+ahead*b+side*u,Vector3.UP)
	for i in 16: lay.call(-half+i*half/8.,-half+(i+1)*half/8.,-wide,wide,1.2,"road_runway")
	var bank := func(a: Vector2, b: Vector2) -> void:
		# From a to b along its edge, and down to the grass.
		var top := func(p: Vector2, out_: float) -> Vector3:
			var q := p+Vector2(signf(p.x),signf(p.y))*out_
			return _runway*Vector3(q.x,-(STRIP_UP+.5)*out_/STRIP_BANK,q.y)
		var n: Vector3 = (top.call(b,STRIP_BANK)-top.call(a,0.)).cross(top.call(a,STRIP_BANK)-top.call(a,0.)).normalized()
		out.batch("land").quad(top.call(a,0.),top.call(a,STRIP_BANK),top.call(b,STRIP_BANK),top.call(b,0.),n if n.y>0. else -n)
	for i in 16:
		for side_: float in [-1.,1.]: bank.call(Vector2(side_*wide,-half+i*half/8.),Vector2(side_*wide,-half+(i+1)*half/8.))
	for end: float in [-1.,1.]: bank.call(Vector2(-wide,end*half),Vector2(wide,end*half))
	for i in 52: lay.call(-half+60.+i*60.,-half+90.+i*60.,-.45,.45,1.24,"court_line")
	var beside := func(i: int, off: float, drop: float) -> Vector3:
		var to := (taxi.points[mini(i+1,taxi.points.size()-1)]-taxi.points[maxi(i-1,0)]).normalized().orthogonal()*-off
		return Vector3(taxi.points[i].x+to.x,taxi.tall[i]-drop,taxi.points[i].y+to.y)
	for i in taxi.points.size()-1:
		out.batch("road_runway").quad(beside.call(i,-TAXI,0.),beside.call(i,TAXI,0.),beside.call(i+1,TAXI,0.),beside.call(i+1,-TAXI,0.),Vector3.UP)
		out.batch("works_yellow").quad(beside.call(i,-.2,-.04),beside.call(i,.2,-.04),beside.call(i+1,.2,-.04),beside.call(i+1,-.2,-.04),Vector3.UP)
		for side_: float in [-1.,1.]:
			var p: Array[Vector3] = [beside.call(i,side_*TAXI,0.),beside.call(i,side_*(TAXI+TAXI_BANK),TAXI_FALL),beside.call(i+1,side_*(TAXI+TAXI_BANK),TAXI_FALL),beside.call(i+1,side_*TAXI,0.)]
			var n := (p[2]-p[0]).cross(p[1]-p[0]).normalized()
			out.batch("land").quad(p[0],p[1],p[2],p[3],n if n.y>0. else -n)
	for end: float in [-1.,1.]:
		for k in 8: lay.call(end*(half-12.),end*(half-42.),-wide+3.+k*5.4,-wide+5.+k*5.4,1.24,"court_line")
	_place(node,out,campus,"Runway",16000.)
