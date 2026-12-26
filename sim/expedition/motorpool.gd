class_name Motorpool
extends Node3D

# The island's cars and minibuses: which stand where, the one she drives, what stops them, and how each is drawn. All of
# it is in the terrace's metres. A car belongs to the bay it was found in (Precinct.bays) or to its place in a town's
# street (Towns.parked) and is known by that, so a save keeps only those that have been moved. The town draws its own
# while she is far from them. One she comes up to on foot is taken over from it, and given back if she leaves it alone.

const Driver := preload("res://sim/expedition/driver.gd")
## Past this a car is not drawn, and within CLOSE one can see into it, m.
const SIGHT := 420.
const CLOSE := 24.
## How near its door she has to be.
const REACH := 1.7
## How near a town's car is taken over, and how far off it is given back, m.
const NEAR := 12.
const GONE := 18.
## The most that a save keeps.
const MOST := 64
const TREES := 20.

var campus: Campus
var cars := {}
var driven: Motorcar = null
## How much longer the door she uses is held open, s, where it is.
var doors := {}
var _rigs := {}
var _moved := {}
var _trunks := {}
var _stocked := {}
# Those that are taken over from the towns.
var _lent := {}
var _head := SpotLight3D.new()

func _init(for_: Campus) -> void:
	campus = for_
	name = "Cars"
	_head.spot_range = 95.
	_head.spot_angle = 38.
	_head.spot_attenuation = .45
	_head.spot_angle_attenuation = .55
	_head.light_color = Color(1.,.95,.86)
	_head.light_specular = .4
	_head.visible = false
	add_child(_head)
	# What another campus had taken over stands in its street again.
	for id: String in Towns.held().missing.keys(): Towns.held().miss(id,false)

## Put a car in each bay of a place that has one, but for those that stand elsewhere.
func stock(id: String, on: Precinct) -> void:
	if _stocked.has(id): return
	_stocked[id] = true
	var frame := Crescent.frame(id)
	var turn := frame.basis.get_euler().y
	for i in on.bays.size():
		var bay: Dictionary = on.bays[i]
		if not bay.get("taken",true): continue
		var key := "%s:%d" % [id,i]
		if cars.has(key): continue
		var car := Motorcar.new(key,"coach" if bay.id=="bus" else "motor",frame*(bay.at as Vector3),wrapf(turn+bay.yaw,-PI,PI))
		car.settle(campus.ground_at)
		cars[key] = car

# Put back the one car of a bay.
func _stock(key: String) -> void:
	var id := key.get_slice(":",0)
	_stocked.erase(id)
	if campus.has(id) or id=="terrace": stock(id,campus.ground if id=="terrace" else campus.parks[id])

## Take over what is parked in a town's street near her, one a frame, and give back what she has left behind.
func lend(her: Vector3) -> void:
	if not campus.has(Campus.CARS): return
	var towns := Towns.held()
	for id: String in _lent:
		if _moved.has(id) or cars[id]==driven or cars[id].at.distance_squared_to(her)<GONE*GONE: continue
		_lent.erase(id)
		_drop(id)
		towns.miss(id,false)
		return
	for row: Array in towns.parked(Vector2(her.x,her.z),NEAR):
		if cars.has(row[0]): continue
		_borrow(row)
		return

## Whether a map shows it: the campus's own, and of the towns' only what she has moved.
func kept(car: Motorcar) -> bool:
	return not _lent.has(car.id) or _moved.has(car.id)

func _borrow(row: Array) -> void:
	var car := Motorcar.new(row[0],row[1],Vector3.ZERO,(row[2] as Transform3D).basis.get_euler().y)
	car.at = (row[2] as Transform3D).origin-Basis(Vector3.UP,car.yaw).z*car.spec.aft
	car.settle(campus.ground_at)
	cars[car.id] = car
	_lent[car.id] = true
	Towns.held().miss(car.id,true)

func _drop(id: String) -> void:
	cars.erase(id)
	doors.erase(id)
	if _rigs.has(id):
		_rigs[id].queue_free()
		_rigs.erase(id)

## What stands in the way of a wheel out there: `at` in the metres of `frame`, each a trunk's x, z and radius.
func root(at: PackedVector3Array, frame: Transform3D) -> void:
	for t in at:
		var p := frame*Vector3(t.x,0.,t.y)
		var key := Vector2i(floori(p.x/TREES),floori(p.z/TREES))
		if not _trunks.has(key): _trunks[key] = PackedVector3Array()
		_trunks[key].append(Vector3(p.x,p.z,t.z))

## The way out of any trunk that a disc of radius r at p stands in, m.
func trunk(p: Vector3, r: float) -> Vector2:
	var out := Vector2.ZERO
	var key := Vector2i(floori(p.x/TREES),floori(p.z/TREES))
	for x in range(key.x-1,key.x+2):
		for z in range(key.y-1,key.y+2):
			for t: Vector3 in _trunks.get(Vector2i(x,z),PackedVector3Array()):
				var d := Vector2(p.x-t.x,p.z-t.y)
				var near := d.length()
				if near<r+t.z and near>1e-4: out += d/near*(r+t.z-near)
	return out

# DRIVING

## The way out of whatever a disc of radius `r` at p is in, whose foot is at height `foot` and which is `high` tall.
func walls(p: Vector3, r: float, foot: float, high: float) -> Vector2:
	var out := trunk(p,r)
	var id := campus.area_at(p)
	if id!="":
		var frame := Crescent.frame(id)
		var on: Precinct = campus.ground if id=="terrace" else campus.parks[id]
		var q := frame.affine_inverse()*Vector3(p.x,foot,p.z)
		var push := on.shove(q,r,high)
		# Nothing is driven onto the track.
		var off := q.x+push.x-Crescent.DOCK.x
		if id!="summit" and absf(off)<4.4+r and foot<frame.origin.y+Crescent.LEVEL+3.: push.x += (4.4+r)*signf(off)-off
		var home := frame.basis*Vector3(push.x,0.,push.y)
		out += Vector2(home.x,home.z)
	else:
		out += Roads.held().beam(Vector2(p.x,p.z),r,foot+high)+Roads.pad(Vector2(p.x,p.z),r)+Towns.held().shove(Vector2(p.x,p.z),r,foot,high)
		var road := Roads.held().road.near(Vector2(p.x,p.z))
		if not road.is_empty() and Roads.held().bridge(road.s) and absf(road.off)<Roads.VERGE+1.5 and absf(foot-road.y)<1.5:
			var over: float = absf(road.off)+r-Roads.VERGE
			if over>0.:
				out -= road.right*over*signf(road.off)
	for tram in campus.trams.round_her(p,Transform3D.IDENTITY,campus.skies.clock):
		var at := Vector2(p.x,p.z)
		out += (tram[0] as Transform2D)*Precinct._push((tram[0] as Transform2D).affine_inverse()*at,tram[1],r)-at
	for other: Motorcar in cars.values():
		if other==driven or other.at.distance_squared_to(p)>90. or absf(other.at.y-foot)>2.5: continue
		out += _apart(other,p,r)
	for who in people:
		var d := Vector2(p.x-who.x,p.z-who.z)
		var near := d.length()
		if near<r+PERSON and near>1e-4 and absf(who.y-foot)<2.: out += d/near*(r+PERSON-near)
	# The sea shoves back up the beach.
	var y := campus.ground_at(p)
	if y<Crescent.WATER+.2:
		var up := Vector2(campus.ground_at(p+Vector3(1.5,0.,0.))-campus.ground_at(p-Vector3(1.5,0.,0.)),campus.ground_at(p+Vector3(0.,0.,1.5))-campus.ground_at(p-Vector3(0.,0.,1.5)))/3.
		if up.length()>.002: out += up.normalized()*minf((Crescent.WATER+.2-y)/up.length(),.3)
	return out

# Out of another car, which is a box that lies at any angle.
static func _apart(other: Motorcar, p: Vector3, r: float) -> Vector2:
	var box: Vector3 = other.spec.box
	var turn := Basis(Vector3.UP,other.yaw)
	var q := turn.inverse()*(p-other.middle())
	var at := Vector2(q.x,q.z)
	var out := Precinct._push(at,Rect2(-box.x,-box.y,2.*box.x,2.*box.y),r)-at
	var home := turn*Vector3(out.x,0.,out.y)
	return Vector2(home.x,home.z)

## What is under the car: how much of a dry road's grip it has, and how it drags.
func soil(p: Vector3) -> Dictionary:
	var sky := campus.skies
	var hard := campus.hard_at(p)
	var grip := 1. if hard else .62
	grip *= lerpf(1.,.70 if hard else .80,sky.wet)
	grip = lerpf(grip,.34,sky.lying)
	return {"grip": grip, "drag": (.012 if hard else .05)+.03*sky.lying+.01*sky.puddles}

func tick(dt: float) -> void:
	if driven==null: return
	driven.wary = _wary(driven)
	driven.step(dt,campus.ground_at,soil,walls)

## People near the car she drives, in the terrace's metres (Crowd).
var people := PackedVector3Array()
## How far from the middle of somebody a car's side must stay, m.
const PERSON := .30

# Whether somebody stands so near ahead of a car, or behind one that backs, that it must brake now to stop short of them.
func _wary(car: Motorcar) -> bool:
	if people.is_empty(): return false
	var v := car.pace()
	var way := signf(v) if absf(v)>.25 else signf(car.ahead)
	if way==0.: return false
	var box: Vector3 = car.spec.box
	var into := Transform3D(Basis(Vector3.UP,car.yaw),car.middle()).affine_inverse()
	var needs := v*v/(2.*5.5)+absf(v)*.12+.7
	# The way it is steered bends its path to a circle.
	var bend: float = tan(car.steer)/(2.*car.spec.axle)
	for p in people:
		var q := into*p
		var far := -q.z*way-box.y
		if absf(q.y)>2. or far<-.4 or far>needs: continue
		var along := far+box.y
		if absf(q.x+.5*bend*along*along)<box.x+PERSON+.12: return true
	return false

func take(id: String) -> void:
	driven = cars[id]
	driven.hand = false
	if not _moved.has(id) and _moved.size()>=MOST: _forget()
	_moved[id] = true

# The one furthest from her that she has moved goes back to where it was found.
func _forget() -> void:
	var far := ""
	for id: String in _moved: if far=="" or cars[id].at.distance_squared_to(driven.at)>cars[far].at.distance_squared_to(driven.at): far = id
	_moved.erase(far)
	_drop(far)
	if _lent.erase(far): Towns.held().miss(far,false)
	else: _stock(far)

func leave() -> void:
	if driven==null: return
	driven.hand = true
	driven.ahead = 0.
	driven.left = 0.
	driven.settle(campus.ground_at)
	driven = null

# GETTING IN

## Which side the door she uses is on: the driver's own in a car, the passengers' in a minibus. +1 is the right.
static func side(car: Motorcar) -> float:
	return 1. if car.kind=="coach" else -1.

## Where she stands to get in, or on the `other` side of it.
static func door(car: Motorcar, other := false) -> Vector3:
	var box: Vector3 = car.spec.box
	return car.at+Basis(Vector3.UP,car.yaw)*Vector3(side(car)*(-1. if other else 1.)*(box.x+.42),0.,-.10 if car.kind=="coach" else -.30-car.spec.mid)

## The car whose door she is at, or null. `p` is hers.
func beside(p: Vector3) -> Motorcar:
	var best: Motorcar = null
	var least := REACH
	for car: Motorcar in cars.values():
		if car.at.distance_squared_to(p)>36.: continue
		var d := door(car)
		var gap := Vector2(p.x-d.x,p.z-d.z).length()
		if gap<least and absf(car.at.y-p.y)<.8:
			least = gap
			best = car
	return best

## What stops her at the cars round p, for a place whose frame is `frame` (Precinct.movers).
func round_her(p: Vector3, frame: Transform3D) -> Array[Array]:
	var out: Array[Array] = []
	var into := frame.affine_inverse()
	for car: Motorcar in cars.values():
		if car==driven or car.at.distance_squared_to(p)>150.: continue
		var box: Vector3 = car.spec.box
		var pose := into*Transform3D(Basis(Vector3.UP,car.yaw),car.middle())
		if absf(pose.origin.y-(into*p).y)>2.: continue
		out.append([Transform2D(Vector2(pose.basis.x.x,pose.basis.x.z),Vector2(pose.basis.z.x,pose.basis.z.z),Vector2(pose.origin.x,pose.origin.z)),Rect2(-box.x,-box.y,2.*box.x,2.*box.y)])
	return out

# WHAT IS DRAWN

## Once a frame. `eye` and `her` are in the terrace's metres.
func attend(dt: float, eye: Vector3) -> void:
	if not campus.has(Campus.CARS): return
	for car: Motorcar in cars.values():
		var far := car.at.distance_to(eye)
		if far>SIGHT and not (car==driven):
			if _rigs.has(car.id):
				_rigs[car.id].queue_free()
				_rigs.erase(car.id)
			continue
		if not _rigs.has(car.id):
			var rig := MotorRig.new(campus,car)
			_rigs[car.id] = rig
			add_child(rig)
		var rig: MotorRig = _rigs[car.id]
		var held: float = doors.get(car.id,0.)
		if held>0.: doors[car.id] = held-dt
		rig.door = move_toward(rig.door,1. if held>0. else 0.,dt*(.75 if car.kind=="coach" else 2.2))
		rig.show_(car,far<CLOSE or car==driven,car==driven,dt)
	var dark := campus.skies.lamps()
	_head.visible = driven!=null and dark>.05
	if _head.visible:
		_head.transform = driven.pose()*Transform3D(Basis(Vector3.RIGHT,-.045),Vector3(0.,.80 if driven.kind=="coach" else .72,driven.spec.mid+driven.spec.aft-driven.spec.box.y-.02))
		_head.light_energy = 60.*dark

func rig(id: String) -> MotorRig:
	return _rigs.get(id)

# WHAT IS SAVED

func save() -> Dictionary:
	var moved := []
	for id: String in _moved: moved.append((cars[id] as Motorcar).save())
	return {"driving": "" if driven==null else driven.id, "moved": moved}

func restore(from: Dictionary) -> void:
	driven = null
	for row: Dictionary in from.moved:
		var car := Motorcar.new(row.id,row.kind,Vector3(row.at[0],row.at[1],row.at[2]),row.yaw)
		car.settle(campus.ground_at)
		cars[row.id] = car
		_moved[row.id] = true
		if town(row.id):
			_lent[row.id] = true
			Towns.held().miss(row.id,true)
	if from.driving!="":
		take(from.driving)
		for row: Dictionary in from.moved:
			if row.id==from.driving: driven.velocity = Basis(Vector3.UP,driven.yaw)*Vector3(0.,0.,-row.pace)

## Back to an island where none has been moved.
func clear() -> void:
	driven = null
	doors.clear()
	for id: String in _moved: cars.erase(id)
	for id: String in _lent:
		cars.erase(id)
		Towns.held().miss(id,false)
	_lent.clear()
	_moved.clear()
	_stocked.clear()
	for id: String in _rigs: _rigs[id].queue_free()
	_rigs.clear()
	for id: String in campus.parks:
		if campus.has(id): stock(id,campus.parks[id])
	stock("terrace",campus.ground)

## Whether a car's id is that of one parked in a town, which Towns.parked made.
static func town(id: String) -> bool:
	return id.count(":")==3

static func _known(id: String) -> bool:
	var bits := id.split(":")
	for i in range(1,bits.size()): if not bits[i].is_valid_int(): return false
	return Crescent.STOPS.has(bits[0]) if bits.size()==2 else bits.size()==4 and Towns.QUARTERS.has(bits[0])

static func error(from: Variant) -> String:
	const BAD := "the cars are malformed."
	if not from is Dictionary or from.size()!=2 or not from.get("driving") is String or not from.get("moved") is Array or from.moved.size()>MOST: return BAD
	var ids := []
	for row: Variant in from.moved:
		if not row is Dictionary or row.size()!=5 or not row.get("id") is String or not Motorcar.KINDS.has(row.get("kind","")): return BAD
		if not _known(row.id) or row.id in ids: return BAD
		ids.append(row.id)
		if not row.get("at") is Array or row.at.size()!=3 or not row.at.all(Expedition._number) or not Expedition._number(row.get("yaw")) or not Expedition._number(row.get("pace")): return BAD
		if absf(row.pace)>60. or not Wayside.dry(Vector3(row.at[0],0.,row.at[2])): return "a car stands in the sea."
	return "" if from.driving=="" or from.driving in ids else "she drives a car that is not there."
