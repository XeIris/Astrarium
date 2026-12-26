class_name Towns
extends RefCounted

# Where people live and work round the island's stations, in the terrace's metres: quarters of streets and blocks, and
# what stands on each block. The plan is cheap and comes first, since whatever is planted or laid elsewhere has to keep
# off it; what stands there (Lot) is worked out by settle(), on a worker thread. Drawn by TownView from the same rows
# that stop her, and the streets by town.gdshaderinc on the ground itself, so nothing lies over it.

## What a block's ground is. The shader has the same numbers.
enum {NONE, PAVED, GARDENS, LAWN, PARK, FIELD, PANELS, MOON, MARS, WORKS}
## How its streets are made: with pavements, as paths, as farm tracks, or not at all.
enum {STREETS, PATHS, TRACKS, OPEN}
const KIND_GROUND := {"shop": PAVED, "home": GARDENS, "flats": GARDENS, "office": PAVED, "tower": PAVED, "lab": LAWN, "cottage": GARDENS, "field": FIELD, "solar": PANELS, "moon": MOON, "mars": MARS}

## Each quarter: `poly` in km east and north of Pad A, filled with blocks of `block` metres (along its streets and across)
## that a `street` parts, along the bearing `heads`. `ease` is how much of the country's own rise and fall is left under
## it (island.py). `mid` is where its streets are measured from, if not the middle of it, and `keep` a way that is kept clear. `stands` is what takes a whole block instead: [what, km]. One with a `plan` has its blocks spelled out
## instead, from the north-west, each letter a row of MARKS.
const QUARTERS := {
	"oldtown": {"name": "Old town", "kind": "shop", "heads": 333., "block": Vector2(115.,62.), "street": 18., "ease": .7,
		"mid": Vector2(-15.1667,-4.6233), "keep": [-15.5507,-4.8526, -15.4806,-4.9966, -15.3841,-5.1941, -15.0446,-5.7032],
		"poly": [-15.78,-3.55, -14.90,-3.62, -14.86,-5.25, -15.02,-5.62, -15.28,-5.45, -15.60,-4.75], "stands": [["square",-15.12,-4.62],["square",-15.16,-3.98]]},
	"quayside": {"name": "Old town", "kind": "shop", "heads": 350., "block": Vector2(115.,62.), "street": 18., "ease": .8,
		"poly": [-16.02,-3.30, -15.78,-3.30, -15.72,-4.10, -15.98,-4.12]},
	"downtown": {"name": "Downtown", "kind": "tower", "heads": 333., "block": Vector2(118.,92.), "street": 30., "ease": .35,
		"poly": [-14.92,-3.62, -13.95,-3.50, -13.60,-4.35, -13.80,-5.10, -14.92,-5.15], "stands": [["park",-14.30,-4.42],["concert",-14.42,-4.30],["hotel",-14.16,-4.52],["square",-14.52,-4.72]]},
	"southbeach": {"name": "Southbeach", "kind": "home", "heads": 325., "block": Vector2(120.,70.), "street": 20., "ease": .7,
		"poly": [-15.05,-6.02, -14.30,-6.00, -13.35,-6.75, -12.75,-8.05, -13.20,-8.62, -14.20,-7.62, -15.0,-6.50],
		"stands": [["school",-14.55,-6.42],["pitch",-13.95,-6.95],["pitch",-13.84,-7.09],["park",-13.55,-7.55],["square",-14.20,-6.95]]},
	"northbeach": {"name": "Northbeach", "kind": "home", "heads": 350., "block": Vector2(120.,70.), "street": 22., "ease": .8,
		"poly": [-16.42,-.55, -15.95,-.55, -15.72,-3.05, -16.10,-3.05], "stands": [["park",-16.05,-1.75]]},
	"eastside": {"name": "Eastside", "kind": "flats", "heads": 333., "block": Vector2(120.,70.), "street": 22., "ease": .15,
		"poly": [-13.50,-3.55, -12.60,-4.12, -12.85,-4.85, -13.70,-5.00], "stands": [["hospital",-13.12,-4.25],["park",-13.02,-4.42]]},
	"shore": {"name": "North Shore", "kind": "home", "heads": 302., "block": Vector2(115.,70.), "street": 20., "ease": .7,
		"poly": [-1.95,10.95, -1.45,10.92, -.42,10.12, .12,9.98, .72,9.50, .42,9.12, -.35,9.32, -1.15,9.50, -1.95,10.05],
		"stands": [["square",-1.12,9.86],["school",-.13,9.71],["park",-1.52,10.38],["clinic",-.94,9.92]]},
	"eastshore": {"name": "North Shore", "kind": "home", "heads": 318., "block": Vector2(115.,70.), "street": 22., "ease": .7,
		"poly": [.52,9.12, .85,9.42, 1.62,8.55, 1.35,8.05, .75,8.35], "stands": [["park",1.12,8.72]]},
	"colleges": {"name": "Colleges", "kind": "home", "heads": 8., "block": Vector2(100.,74.), "street": 30., "ease": .6,
		"poly": [-.30,6.86, .42,6.96, .46,7.72, -.28,7.78], "stands": [["park",.06,7.34]]},
	"university": {"name": "University", "heads": 0., "block": Vector2(110.,100.), "street": 22., "ease": 0., "streets": PATHS, "at": Vector2(-.88,7.10),
		"plan": [".pLg.","eQ_Qg","eQ_Qe","eQ_Qf",".H_U."]},
	"research": {"name": "Research", "kind": "lab", "heads": 355., "block": Vector2(112.,84.), "street": 34., "ease": 0.,
		"poly": [-7.42,10.95, -6.55,10.85, -6.28,10.10, -6.45,9.42, -7.15,9.30, -7.45,9.80], "stands": [["square",-7.02,10.24],["park",-6.80,10.02]]},
	"baywick": {"name": "Baywick", "kind": "cottage", "heads": 5., "block": Vector2(90.,62.), "street": 24., "ease": 1.,
		"poly": [-5.80,2.70, -5.32,2.70, -5.22,3.60, -5.70,3.60], "stands": [["square",-5.52,3.16]]},
	"northwick": {"name": "Northwick", "kind": "cottage", "heads": 105., "block": Vector2(90.,62.), "street": 24., "ease": 1.,
		"poly": [-9.6,15.62, -8.75,15.35, -8.85,14.98, -9.65,15.2], "stands": [["square",-9.2,15.3]]},
	"westwick": {"name": "Westwick", "kind": "cottage", "heads": 355., "block": Vector2(90.,62.), "street": 24., "ease": 1.,
		"poly": [-18.15,9.6, -17.85,9.6, -17.85,8.8, -18.05,8.8]},
	"southwick": {"name": "Southwick", "kind": "cottage", "heads": 30., "block": Vector2(90.,62.), "street": 24., "ease": .8,
		"poly": [-6.35,-9.00, -5.70,-8.60, -5.50,-8.15, -5.95,-8.10, -6.40,-8.55], "stands": [["square",-5.95,-8.5]]},
	"farms": {"name": "Farms", "kind": "field", "heads": 14., "block": Vector2(230.,150.), "street": 12., "ease": 1., "streets": TRACKS,
		"poly": [-14.7,1.9, -13.7,1.9, -13.2,.6, -13.4,-.6, -14.6,-.6, -15.1,.6]},
	"solar": {"name": "Solar fields", "kind": "solar", "heads": 90., "block": Vector2(180.,110.), "street": 14., "ease": .9, "streets": TRACKS,
		"poly": [-7.2,-4.9, -5.7,-4.7, -5.5,-6.0, -6.8,-6.4]},
	"museum": {"name": "Museum of spaceflight", "heads": 90., "block": Vector2(320.,190.), "street": 20., "ease": 0., "streets": OPEN, "at": Vector2(-8.20,.86), "plan": ["M"]},
	"power": {"name": "Power station", "heads": 350., "block": Vector2(400.,560.), "street": 20., "ease": 0., "streets": OPEN, "at": Vector2(-16.80,4.12), "plan": ["N"]},
	"moonyard": {"name": "Moon yard", "heads": 90., "block": Vector2(430.,330.), "street": 20., "ease": .3, "streets": OPEN, "at": Vector2(-10.72,-.42), "plan": ["m"]},
	"marsyard": {"name": "Mars yard", "heads": 90., "block": Vector2(430.,330.), "street": 20., "ease": .3, "streets": OPEN, "at": Vector2(-10.76,-.86), "plan": ["r"]},
}
## What a plan's letters stand for: [what stands there, or "", and its ground].
const MARKS := {"Q": ["quad",LAWN], "H": ["great_hall",LAWN], "U": ["union",PAVED], "L": ["library",PAVED], "e": ["lab",LAWN], "f": ["pitch",LAWN], "_": ["",LAWN], "g": ["park",PARK], "p": ["park",PARK],
	"M": ["museum",PAVED], "N": ["power",WORKS], "m": ["moon",MOON], "r": ["mars",MARS]}
## The ground of what takes a whole block of a quarter.
const STAND_GROUND := {"square": PAVED, "park": PARK, "pitch": LAWN, "school": PAVED, "hospital": PAVED, "clinic": PAVED, "concert": PAVED, "hotel": PAVED}
## Where the wind turbines stand, km.
const WIND := [Vector2(-16.72,.1),Vector2(-16.80,.75),Vector2(-16.88,1.4),Vector2(-16.98,2.05),Vector2(-17.06,2.7),Vector2(-17.28,5.6),Vector2(-17.42,6.2),Vector2(-17.56,6.8)]

## The ways the power goes, from pylon to pylon: corners, km.
const CABLES := [[-16.52,3.95, -15.9,2.6, -15.55,1.2, -15.35,-1.2, -15.1,-2.6, -13.75,-3.15, -12.55,-3.55], [-7.25,-5.0, -7.9,-4.2, -8.3,-2.6, -10.2,-2.9, -12.3,-3.1, -12.55,-3.55]]
const SPAN := 270.
## The villages that have a jetty.
const JETTIES := ["baywick","northwick","westwick","southwick"]

static var _held: Towns = null

class Quarter:
	var id := ""
	var spec := {}
	## Its middle, and which way its streets run and cross.
	var at := Vector2.ZERO
	var along := Vector2.RIGHT
	var across := Vector2.DOWN
	var size := Vector2.ONE
	var pitch := Vector2.ONE
	## Block -> its ground, and what stands on it where that is one thing.
	var ground := {}
	var stands := {}
	## How far from its middle the furthest of it is, m, and whether a turn from `along` to `across` is to the left (1) or not.
	var reach := 0.
	var hand := 1.
	var streets := STREETS

	func to(p: Vector2) -> Vector2:
		return Vector2((p-at).dot(along),(p-at).dot(across))
	func from(q: Vector2) -> Vector2:
		return at+along*q.x+across*q.y
	func middle(cell: Vector2i) -> Vector2:
		return from(Vector2(cell)*pitch)
	func cell(p: Vector2) -> Vector2i:
		return Vector2i((to(p)/pitch).round())
	## How far a point of it is outside of a block's edge, m, under 0 within.
	func off(q: Vector2, cell_: Vector2i) -> float:
		var d := (q-Vector2(cell_)*pitch).abs()-size*.5
		return Vector2(maxf(d.x,0.),maxf(d.y,0.)).length()+minf(maxf(d.x,d.y),0.)
	func corners(cell_: Vector2i, grow := 0.) -> PackedVector2Array:
		var out := PackedVector2Array()
		for k: Vector2 in [Vector2(-.5,-.5),Vector2(.5,-.5),Vector2(.5,.5),Vector2(-.5,.5)]: out.append(from(Vector2(cell_)*pitch+k*(size+Vector2.ONE*2.*grow)))
		return out

var quarters: Array[Quarter] = []

static func held() -> Towns:
	if _held==null: _held = Towns.new()
	return _held

static func release() -> void:
	_held = null

static func flat(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

static func place(km: Vector2) -> Vector2:
	return flat(Crescent.at(km.x,km.y))

static func outline(spec: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in spec.poly.size()/2: out.append(place(Vector2(spec.poly[2*i],spec.poly[2*i+1])))
	return out

func _init() -> void:
	for id: String in QUARTERS: quarters.append(_quarter(id,QUARTERS[id]))

# Whether a station's own ground is there.
static func _taken(p: Vector2) -> bool:
	for id: String in Crescent.STOPS:
		var there := Crescent.frame(id).affine_inverse()*Vector3(p.x,0.,p.y)
		if (Crescent.STOPS[id].own as Rect2).grow(6.).has_point(flat(there)): return true
	return false

func _quarter(id: String, spec: Dictionary) -> Quarter:
	var out := Quarter.new()
	out.id = id
	out.spec = spec
	out.along = flat(Crescent.bearing(spec.heads)).normalized()
	out.across = flat(Crescent.bearing(spec.heads+90.)).normalized()
	out.size = spec.block
	out.pitch = out.size+Vector2.ONE*spec.street
	out.hand = signf(Vector3.UP.cross(Vector3(out.along.x,0.,out.along.y)).dot(Vector3(out.across.x,0.,out.across.y)))
	out.streets = spec.get("streets",STREETS)
	if spec.has("plan"):
		out.at = place(spec.at)
		var rows: Array = spec.plan
		for j in rows.size():
			for i in str(rows[j]).length():
				var mark := str(rows[j])[i]
				if not MARKS.has(mark): continue
				var cell := Vector2i(rows.size()/2-j,i-str(rows[j]).length()/2)
				out.ground[cell] = MARKS[mark][1]
				if MARKS[mark][0]!="": out.stands[cell] = MARKS[mark][0]
				out.reach = maxf(out.reach,(Vector2(cell)*out.pitch).length()+out.pitch.length()*.5)
		return out
	var poly := outline(spec)
	for p in poly: out.at += p/poly.size()
	if spec.has("mid"): out.at = place(spec.mid)
	var keep := PackedVector2Array()
	for i in spec.get("keep",[]).size()/2: keep.append(place(Vector2(spec.keep[2*i],spec.keep[2*i+1])))
	var roads := Roads.held()
	var country := Country.held()
	var reach := Vector2i.ZERO
	for p in poly: reach = reach.max(Vector2i((out.to(p)/out.pitch).abs().ceil()))
	for i in range(-reach.x,reach.x+1):
		for j in range(-reach.y,reach.y+1):
			var cell := Vector2i(i,j)
			var fits := true
			for p in out.corners(cell)+PackedVector2Array([out.middle(cell)]):
				fits = fits and Geometry2D.is_point_in_polygon(p,poly) and country.at(p)>Crescent.WATER+1.2 and roads.clear(p)>16. and not _taken(p)
			for k in keep.size()-1:
				for p in out.corners(cell)+PackedVector2Array([out.middle(cell)]): fits = fits and Geometry2D.get_closest_point_to_segment(p,keep[k],keep[k+1]).distance_to(p)>8.
				fits = fits and not Geometry2D.is_point_in_polygon(keep[k].lerp(keep[k+1],.5),out.corners(cell))
			if not fits: continue
			out.ground[cell] = KIND_GROUND[spec.kind]
			out.reach = maxf(out.reach,(Vector2(cell)*out.pitch).length()+out.pitch.length()*.5)
	for row: Array in spec.get("stands",[]):
		var want := place(Vector2(row[1],row[2]))
		var best := Vector2i.ZERO
		var least := INF
		for cell: Vector2i in out.ground:
			if out.stands.has(cell): continue
			var gap := out.middle(cell).distance_squared_to(want)
			if gap<least:
				least = gap
				best = cell
		if least<INF:
			out.stands[best] = row[0]
			out.ground[best] = STAND_GROUND[row[0]]
	return out

# WHAT IS ASKED OF IT

## The quarter p is in or within `room` of, or null.
func near(p: Vector2, room := 40.) -> Quarter:
	var best: Quarter = null
	var least := room
	for q in quarters:
		if p.distance_squared_to(q.at)>(q.reach+room)**2: continue
		var gap := _gap(q,p)
		if gap<least:
			least = gap
			best = q
	return best

# How far p is from the nearest block of a quarter, m, under 0 on one, INF where none is about.
static func _gap(q: Quarter, p: Vector2) -> float:
	var on := q.to(p)
	var c := Vector2i((on/q.pitch).round())
	var out := INF
	for x in range(c.x-1,c.x+2):
		for y in range(c.y-1,c.y+2):
			var cell := Vector2i(x,y)
			if q.ground.has(cell): out = minf(out,q.off(on,cell))
	return out

## How far p is from the nearest block of any, or from the street that is painted round it, for who would plant or build
## there.
func clear(p: Vector2) -> float:
	var out := INF
	for q in quarters: if p.distance_squared_to(q.at)<(q.reach+80.)**2: out = minf(out,_gap(q,p)-(0. if q.streets==OPEN else float(q.spec.street)))
	return out

## Whether p is on a block or in a street, or within `room` of them, in a quarter that has streets.
func within(p: Vector2, room := 0.) -> bool:
	for q in quarters:
		if q.streets>PATHS or p.distance_squared_to(q.at)>(q.reach+60.)**2: continue
		if _gap(q,p)<q.spec.street*.5+room: return true
	return false

## Whether p is on paving there.
func hard(p: Vector2) -> bool:
	var q := near(p,34.)
	if q==null: return false
	var gap := _gap(q,p)
	if gap<0.: return q.ground[q.cell(p)] in [PAVED,WORKS]
	return q.streets<=TRACKS and gap<q.spec.street

## The name of the quarter p is in, or "".
func name_at(p: Vector2) -> String:
	var q := near(p,30.)
	return "" if q==null else str(q.spec.name)

var _parked := {}
## Which parked cars are not where the town has them, and how often that has changed.
var missing := {}
var told := 0

static func name_of(q: Quarter, cell: Vector2i, n: int) -> String:
	return "%s:%d:%d:%d" % [q.id,cell.x,cell.y,n]

func miss(id: String, gone: bool) -> void:
	if missing.has(id)==gone: return
	if gone: missing[id] = true
	else: missing.erase(id)
	told += 1

# The cars of a block, each [id (name_of), what it is to a Motorcar, where the middle of its box stands with its nose to -z, its colour].
func _cars(q: Quarter, cell: Vector2i) -> Array:
	var key := [q.id,cell]
	if _parked.has(key): return _parked[key]
	var out := []
	var all := things(q,cell)
	for n in all.size():
		if not TownStreet.DRIVEN.has(all[n].id): continue
		var kind: String = TownStreet.DRIVEN[all[n].id]
		out.append([name_of(q,cell,n),kind,all[n].pose(q)*Transform3D(Basis(Vector3.UP,PI*.5),Vector3(0.,0.,-Motorcar.KINDS[kind].box.x)),int(fposmod(all[n].seed*37.3,1.)*9.999)])
	_parked[key] = out
	return out

## The cars parked within `room` metres of p that nobody has taken.
func parked(p: Vector2, room: float) -> Array:
	var out := []
	for q in quarters:
		if p.distance_squared_to(q.at)>(q.reach+room+20.)**2: continue
		var c := Vector2i((q.to(p)/q.pitch).round())
		for x in range(c.x-1,c.x+2):
			for y in range(c.y-1,c.y+2):
				if not q.ground.has(Vector2i(x,y)): continue
				for row: Array in _cars(q,Vector2i(x,y)):
					if not missing.has(row[0]) and flat((row[2] as Transform3D).origin).distance_squared_to(p)<room*room: out.append(row)
	return out

## The colour of the car that is called so, one of ten, or -1.
func coloured(id: String) -> int:
	var bits := id.split(":")
	for q in quarters:
		if q.id!=bits[0] or not q.ground.has(Vector2i(int(bits[1]),int(bits[2]))): continue
		for row: Array in _cars(q,Vector2i(int(bits[1]),int(bits[2]))): if row[0]==id: return row[3]
	return -1

var _walls := {}
# What stands on a block, as rectangles of its quarter's own metres: [what stops her, what stops a view, what is over her head], each [on, from, to].
func _walled(q: Quarter, cell: Vector2i) -> Array:
	var key := [q.id,cell]
	if _walls.has(key): return _walls[key]
	var stop := []
	var hide := []
	var over := []
	var all := lots(q,cell)
	var plots := all.size()
	all.append_array(things(q,cell))
	for n in all.size():
		var lot := all[n]
		# A parked car can be driven away: whose it is goes with its boxes.
		var id := name_of(q,cell,n-plots) if n>=plots and TownStreet.DRIVEN.has(lot.id) else ""
		var shape := TownKit.model(lot.id)
		var r := lot.right(q)
		for k in 2:
			for box: AABB in (shape.solids if k==0 else shape.hoods):
				var a := lot.at+r*box.position.x+lot.face*box.position.z
				var b := lot.at+r*box.end.x+lot.face*box.end.z
				var row := [Rect2(a.min(b),(a-b).abs()),lot.y+box.position.y,lot.y+box.end.y,id]
				if k==0: stop.append(row)
				# A view goes over a bench, but not through the roof on a wall.
				if box.size[box.size.max_axis_index()]>1.8 and box.end.y>1.2: hide.append([row[0],row[1],lot.y+shape.bounds().end.y if box.end.y>.5*shape.bounds().end.y else row[2],id])
				if k==1 and box.position.y>1.9: over.append(row)
	_walls[key] = [stop,hide,over]
	return _walls[key]

## The roofs within `room` metres of p that she can be under: [middle, half of it one way, half of it the other, how high its top is].
func roofs(p: Vector2, room: float) -> Array[Array]:
	var out: Array[Array] = []
	for q in quarters:
		if p.distance_squared_to(q.at)>(q.reach+room)**2: continue
		var on := q.to(p)
		var from := Vector2i(((on-Vector2.ONE*room*1.42)/q.pitch).round())
		var to_ := Vector2i(((on+Vector2.ONE*room*1.42)/q.pitch).round())
		for x in range(from.x,to_.x+1):
			for y in range(from.y,to_.y+1):
				if not q.ground.has(Vector2i(x,y)): continue
				for row: Array in _walled(q,Vector2i(x,y))[2]:
					var box: Rect2 = row[0]
					out.append([q.from(box.get_center()),q.along*box.size.x*.5,q.across*box.size.y*.5,row[2]])
	return out

## The way out of whatever stands there for a disc of radius `r` at p, whose foot is at `foot` and which is `high` tall.
func shove(p: Vector2, r: float, foot: float, high := 1.6) -> Vector2:
	var out := Vector2.ZERO
	for q in quarters:
		if p.distance_squared_to(q.at)>(q.reach+60.)**2: continue
		var on := q.to(p+out)
		var was := on
		# What stands in a street belongs to the block on its side of it.
		var c := Vector2i((on/q.pitch).round())
		if not q.ground.has(c): continue
		var rows: Array = _walled(q,c)[0]
		for k in 2:
			for row: Array in rows:
				if row[1]<foot+high and row[2]>foot+.25 and not missing.has(row[3]): on = Precinct._push(on,row[0],r)
		out += q.along*(on.x-was.x)+q.across*(on.y-was.y)
	return out

## How far from a toward b a view gets before a wall, 0 to 1.
func sight(a: Vector3, b: Vector3) -> float:
	var q := near(flat(a),8.)
	if q==null: q = near(flat(b),8.)
	if q==null: return 1.
	var from := q.to(flat(a))
	var to_ := q.to(flat(b))
	var best := 1.
	var seen := {}
	for p: Vector2 in [from,to_,(from+to_)*.5]:
		var c := Vector2i((p/q.pitch).round())
		if seen.has(c) or not q.ground.has(c): continue
		seen[c] = true
		for row: Array in _walled(q,c)[1]:
			if missing.has(row[3]): continue
			var on: Rect2 = row[0]
			var box := AABB(Vector3(on.position.x,row[1],on.position.y),Vector3(on.size.x,row[2]-row[1],on.size.y)).grow(.12)
			var hit: Variant = box.intersects_segment(Vector3(from.x,a.y,from.y),Vector3(to_.x,b.y,to_.y))
			if hit!=null: best = minf(best,Vector3(from.x,a.y,from.y).distance_to(hit)/maxf(a.distance_to(b),1e-4))
	return best

# WHAT STANDS THERE

class Lot:
	## Which building (TownKit.row), the middle of its front in its quarter's metres, which way that looks, the ground there,
	## which of the paints it has, and its own number from 0 to 1.
	var id := ""
	var at := Vector2.ZERO
	var face := Vector2.DOWN
	var y := 0.
	var paint := 0
	var seed := 0.

	func right(q: Quarter) -> Vector2:
		return Vector2(-face.y,face.x)*q.hand
	func pose(q: Quarter) -> Transform3D:
		var p := q.from(at)
		var out := q.along*face.x+q.across*face.y
		var z := Vector3(out.x,0.,out.y)
		return Transform3D(Basis(Vector3.UP.cross(z),Vector3.UP,z),Vector3(p.x,y,p.y))

## Which paints a style may have, from and to (town.gdshader's PAINT).
const PAINTS := {"shop": Vector2i(0,8), "home": Vector2i(8,16), "village": Vector2i(12,16), "flats": Vector2i(16,20), "office": Vector2i(20,24), "stone": Vector2i(24,26)}

# The blocks of the farmland that have a farm on them: where the ground falls less than 1.3 m over the yard.
const FARMS: Array[Vector2i] = [Vector2i(-2,4),Vector2i(1,4),Vector2i(4,1),Vector2i(-2,-1),Vector2i(1,-1),Vector2i(0,0)]

## The same throws every time, for a block and for each use of it.
func dice(q: Quarter, cell: Vector2i, more := 0) -> RandomNumberGenerator:
	var out := RandomNumberGenerator.new()
	out.seed = hash([q.id,cell,more])
	return out

## A building, or a thing, of a name: `at` is the middle of its front in the quarter's own metres and `face` the way it looks.
func lot(q: Quarter, id: String, at: Vector2, face: Vector2, paints: String, die: RandomNumberGenerator) -> Lot:
	var out := Lot.new()
	out.id = id
	out.at = at
	out.face = face
	out.paint = die.randi_range(PAINTS[paints].x,PAINTS[paints].y-1)
	out.seed = die.randf()
	var deep: float = TownKit.row(id)[4]
	var wide: float = TownKit.row(id)[3]
	var r := out.right(q)
	var country := Country.held()
	# On a slope its front is level with the street, no end of it deeper than a step, and its back runs down into the ground or stands
	# on a foot. A whole yard lies in the middle.
	var sum := 0.
	var most := -INF
	var yard := deep>120.
	for k: Vector2 in [Vector2(-.5,0.),Vector2(.5,0.),Vector2(-.5,-1.),Vector2(.5,-1.),Vector2(0.,-.5)] if yard else [Vector2(-.5,0.),Vector2(-.25,0.),Vector2(0.,0.),Vector2(.25,0.),Vector2(.5,0.)]:
		var y := country.at(q.from(at+r*k.x*wide+face*k.y*deep))
		sum += y
		most = maxf(most,y)
	out.y = (sum/5. if yard else maxf(sum/5.,most-.15))+.04
	return out

## Everything on one block, the same every time it is asked.
func lots(q: Quarter, cell: Vector2i) -> Array[Lot]:
	var out := _planned(q,cell)
	if not _by_tram(q,cell): return out
	# Where a tramway cuts a corner, nothing is built.
	return out.filter(func(lot: Lot) -> bool:
		var to := lot.pose(q)
		for b in TownKit.model(lot.id).solids:
			if b.position.y>2.: continue
			for x: float in [b.position.x,b.get_center().x,b.end.x]:
				for z: float in [b.position.z,b.get_center().z,b.end.z]:
					if Trams.clear(flat(to*Vector3(x,0.,z)))<1.6: return false
		return true)

# Whether a tramway comes near enough to a block to matter to what stands on it.
func _by_tram(q: Quarter, cell: Vector2i) -> bool:
	var c := Vector2(cell)*q.pitch
	for x in 3:
		for y in 3: if Trams.clear(q.from(c+Vector2(x-1,y-1)*q.size*.5))<20.: return true
	return false

func _planned(q: Quarter, cell: Vector2i) -> Array[Lot]:
	var out: Array[Lot] = []
	var c := Vector2(cell)*q.pitch
	var half := q.size*.5
	var throw := dice(q,cell)
	if q.stands.has(cell): return _stand(q,cell,q.stands[cell],throw)
	if not q.spec.has("kind"): return out
	match str(q.spec.kind):
		"shop":
			for side: float in [-1.,1.]:
				var n := floori(q.size.x/5.6)
				for i in n:
					var die := throw.randf()
					out.append(lot(q,"shop_3" if die<.58 else ("shop_2" if die<.80 else "shop_4"),c+Vector2((i+.5-n*.5)*5.6,side*half.y),Vector2(0.,side),"shop",throw))
		"home","cottage":
			var how := throw.randf()
			var village: bool = q.spec.kind=="cottage"
			for side: float in [-1.,1.]:
				var x := -half.x+4.
				while true:
					var die := throw.randf()
					var id: String = "cottage" if village else ("semi" if how<.42 else ("villa" if how<.60 else ["town_a","town_b","town_c"][int(die*2.99)]))
					var wide: float = TownKit.row(id)[3]
					var room := 6.+7.*throw.randf() if village else (5.4 if id=="semi" else (9. if id=="villa" else 0.))
					if x+wide>half.x-3.: break
					var back := 5.5+(3.*throw.randf() if village else 0.) if room>0. else 2.6
					out.append(lot(q,id,c+Vector2(x+wide*.5,side*(half.y-back)),Vector2(0.,side),"village" if village else "home",throw))
					x += wide+room
					# A way through to the gardens now and then.
					if room==0. and out.size()%7==6: x += 3.4
		"flats":
			if throw.randf()<.22:
				for x: float in [-34.,2.,38.]:
					if absf(x)>30. or throw.randf()<.6: out.append(lot(q,"flats_12",c+Vector2(x,signf(x)*half.y-signf(x)*4.),Vector2(0.,signf(x)),"flats",throw))
			else:
				for side: float in [-1.,1.]:
					for x: float in [-38.,0.,38.]:
						if throw.randf()<.82: out.append(lot(q,"flats_7" if throw.randf()<.4 else "flats_5",c+Vector2(x,side*(half.y-4.)),Vector2(0.,side),"flats",throw))
		"tower":
			# The tall ones stand together in the middle, and it falls away to the streets round it.
			var from := c.length()/480.
			var side := 1. if throw.randf()<.5 else -1.
			if from<.42+.45*throw.randf():
				var tall := clampf(1.15-from+.35*(throw.randf()-.5),0.,1.)
				var like: Array = TownCentre.TOWERS[clampi(int(tall*TownCentre.TOWERS.size()),0,TownCentre.TOWERS.size()-1)]
				out.append(lot(q,like[posmod(cell.x*3+cell.y*5,like.size())],c+Vector2(side*30.,signf(throw.randf()-.5)*(half.y-2.)),Vector2(0.,1.),"office",throw))
				out[-1].face = Vector2(0.,signf(out[-1].at.y-c.y))
				for z: float in [-1.,1.]:
					out.append(lot(q,"mid_14" if throw.randf()<.35 else ("mid_10" if throw.randf()<.6 else "mid_7"),c+Vector2(-side*(12.+22.*throw.randf()),z*(half.y-2.)),Vector2(0.,z),"office",throw))
			else:
				for z: float in [-1.,1.]:
					for x: float in [-38.,0.,38.]:
						if throw.randf()<.86: out.append(lot(q,"mid_7" if throw.randf()<.55 else ("mid_10" if throw.randf()<.7 else "mid_14"),c+Vector2(x,z*(half.y-2.)),Vector2(0.,z),"office",throw))
		"lab":
			var side := signf(throw.randf()-.5)
			if throw.randf()<.16: out.append(lot(q,"works",c+Vector2(26.,side*(half.y-4.)),Vector2(0.,side),"office",throw))
			else: out.append(lot(q,"lab_a",c+Vector2(18.*side,side*(half.y-4.)),Vector2(0.,side),"office",throw))
			if throw.randf()<.75: out.append(lot(q,"lab_b",c+Vector2(-26.*side,-side*(half.y-4.)),Vector2(0.,-side),"office",throw))
		"field":
			if cell in FARMS: out.append(lot(q,"farmhouse",c+Vector2(q.size.x*.32,half.y-6.),Vector2(0.,1.),"home",throw))
	return out

func _stand(q: Quarter, cell: Vector2i, what: String, throw: RandomNumberGenerator) -> Array[Lot]:
	var out: Array[Lot] = []
	var c := Vector2(cell)*q.pitch
	match what:
		"square":
			out.append(lot(q,"market",c+Vector2(-q.size.x*.26,11.),Vector2(0.,1.),"shop",throw))
			out.append(lot(q,"fountain",c+Vector2(q.size.x*.2,6.),Vector2(0.,1.),"shop",throw))
			return out
		"park":
			out.append(lot(q,"bandstand",c+Vector2(8.,4.5),Vector2(0.,1.),"home",throw))
			return out
		"lab":
			for z: float in [-1.,1.]: out.append(lot(q,"lab_b",c+Vector2(0.,z*(q.size.y*.5-6.)),Vector2(0.,z),"stone",throw))
			return out
	var id: String = {"pitch": "goals"}.get(what,what)
	var wide: float = TownKit.row(id)[3]
	var deep: float = TownKit.row(id)[4]
	var face := Vector2(0.,1.)
	if what in ["library","museum","moon","mars"]: face = Vector2(-1.,0.) if what=="library" else Vector2(1.,0.)
	elif q.id=="university": face = Vector2(0.,-signf(cell.y+.01))
	elif wide>q.size.x+8. or deep>q.size.y+4.: face = Vector2(1.,0.)
	var from := q.size.x if face.x!=0. else q.size.y
	# The main one, and whatever stands beside it.
	out.append(lot(q,id,c+face*.5*(from if what in ["museum","power","moon","mars"] else minf(from,deep+6.)),face,"stone" if q.id=="university" else ("shop" if what in ["market","concert"] else "flats"),throw))
	var r := out[0].right(q)
	for row: Array in TownKit.beside(id):
		var turned := (r*sin(deg_to_rad(row[2]))+face*cos(deg_to_rad(row[2]))).normalized()
		out.append(lot(q,row[0],out[0].at+r*row[1].x+face*row[1].y,turned,"flats",throw))
		out[-1].y = out[0].y
	return out

## What stands about a block that only shows from near by: benches, planters, what is parked. TownStreet says what.
func things(q: Quarter, cell: Vector2i) -> Array[Lot]:
	var out: Array[Lot] = TownStreet.about(self,q,cell)
	return out.filter(func(lot: Lot) -> bool: return Trams.clear(q.from(lot.at))>1.9) if _by_tram(q,cell) else out

## What grows on a block and along its streets: [kind (Garden.KINDS), where, how big].
func trees(q: Quarter, cell: Vector2i) -> Array[Array]:
	var out: Array[Array] = []
	var c := Vector2(cell)*q.pitch
	var half := q.size*.5
	var throw := dice(q,cell,1)
	var walls: Array = _walled(q,cell)[0]
	var put := func(kind: String, p: Vector2, big: float) -> void:
		for row: Array in walls: if (row[0] as Rect2).grow(1.9*big).has_point(p): return
		out.append([kind,q.from(p),big])
	var leafy := func() -> String: return "tree_b" if throw.randf()<.6 else "tree_c"
	var g: int = q.ground[cell]
	if q.streets==STREETS or q.streets==PATHS:
		var each := 15. if g!=PAVED else 21.
		for side: float in [-1.,1.]:
			for i in int(q.size.x/each):
				put.call(leafy.call(),c+Vector2((i+.5)*each-half.x+throw.randf_range(-1.,1.),side*(half.y+2.05)),throw.randf_range(.42,.62) if g==PAVED else throw.randf_range(.55,.85))
	match g:
		PARK:
			for i in 34: put.call(leafy.call() if throw.randf()<.8 else "spruce_a",c+Vector2(throw.randf_range(-1.,1.),throw.randf_range(-1.,1.))*(half-Vector2(5.,5.)),throw.randf_range(.8,1.4))
			for i in 16: put.call("shrub_a",c+Vector2(throw.randf_range(-1.,1.),throw.randf_range(-1.,1.))*(half-Vector2(3.,3.)),throw.randf_range(.7,1.3))
		GARDENS:
			for i in 12: put.call(leafy.call() if throw.randf()<.7 else "shrub_a",c+Vector2(throw.randf_range(-1.,1.)*half.x*.95,throw.randf_range(-.36,.36)*q.size.y),throw.randf_range(.45,.95))
			for i in 10: put.call("shrub_a",c+Vector2(throw.randf_range(-1.,1.)*half.x*.95,signf(throw.randf()-.5)*(half.y-1.1)),throw.randf_range(.4,.75))
		LAWN:
			if q.stands.get(cell,"")=="quad":
				for i in 5: put.call(leafy.call(),c+Vector2(throw.randf_range(-.24,.24),throw.randf_range(-.2,.2))*q.size,throw.randf_range(.9,1.3))
			elif q.stands.get(cell,"")!="pitch":
				for i in 13: put.call(leafy.call() if throw.randf()<.6 else "spruce_b",c+Vector2(throw.randf_range(-1.,1.),throw.randf_range(-1.,1.))*(half-Vector2(5.,5.)),throw.randf_range(.7,1.2))
		FIELD:
			for i in 16: put.call(leafy.call() if throw.randf()<.45 else "shrub_a",c+(Vector2(throw.randf_range(-1.,1.),signf(throw.randf()-.5)*1.02) if throw.randf()<.6 else Vector2(signf(throw.randf()-.5)*1.01,throw.randf_range(-1.,1.)))*half,throw.randf_range(.6,1.1))
		WORKS:
			for i in 60: put.call("spruce_a" if throw.randf()<.5 else leafy.call(),c+Vector2(signf(throw.randf()-.5)*1.02,throw.randf_range(-1.,1.))*half,throw.randf_range(.7,1.2))
	if q.stands.get(cell,"")=="square":
		for i in 14: put.call(leafy.call(),c+Vector2((i%7-3)*13.,(-1. if i<7 else 1.)*(half.y-7.)),throw.randf_range(.5,.7))
	return out.filter(func(row: Array) -> bool: return Trams.clear(row[1])>1.4) if _by_tram(q,cell) else out

## The lamp posts along a block's streets.
func lamps(q: Quarter, cell: Vector2i) -> PackedVector2Array:
	var out := PackedVector2Array()
	if q.streets>PATHS: return out
	var c := Vector2(cell)*q.pitch
	for side: float in [-1.,1.]:
		for i in 4: out.append(q.from(c+Vector2(q.size.x*((i+.5)/4.-.5)+side*6.,side*(q.size.y*.5+2.6))))
	return PackedVector2Array(Array(out).filter(func(p: Vector2) -> bool: return Trams.clear(p)>.6)) if _by_tram(q,cell) else out

func count() -> Dictionary:
	var out := {}
	for q in quarters:
		var n := 0
		for cell: Vector2i in q.ground: n += lots(q,cell).size()
		out[q.id] = n
	return out

## The middles of the pylons' feet along a cable, each with the way it faces.
static func pylons(row: Array) -> Array[Transform3D]:
	var way := PackedVector2Array()
	for i in row.size()/2: way.append(place(Vector2(row[2*i],row[2*i+1])))
	var out: Array[Transform3D] = []
	var country := Country.held()
	var at: Array[Vector2] = []
	for i in way.size()-1:
		var n := maxi(1,roundi(way[i].distance_to(way[i+1])/SPAN))
		for k in n: at.append(way[i].lerp(way[i+1],float(k)/n))
	at.append(way[-1])
	for i in at.size():
		var ahead := (at[mini(i+1,at.size()-1)]-at[maxi(i-1,0)]).normalized()
		out.append(Transform3D(Basis.looking_at(Vector3(ahead.x,0.,ahead.y)),Vector3(at[i].x,maxf(country.at(at[i]),Crescent.WATER),at[i].y)))
	return out

## A village's jetty: where it leaves the shore, -z out to sea.
func jetty(id: String) -> Transform3D:
	var country := Country.held()
	for q in quarters:
		if q.id!=id: continue
		var best := Transform3D.IDENTITY
		var least := INF
		for k in 24:
			var way := Vector2.RIGHT.rotated(TAU*k/24.)
			var s := 0.
			while s<1400. and country.at(q.at+way*s)>Crescent.WATER+.1: s += 8.
			# Open water beyond it, and not a pond.
			if s<least and country.at(q.at+way*(s+90.))<Crescent.WATER-2.5 and country.at(q.at+way*(s+260.))<Crescent.WATER-4.:
				least = s
				var p := q.at+way*(s-14.)
				best = Transform3D(Basis.looking_at(Vector3(way.x,0.,way.y)),Vector3(p.x,Crescent.WATER+1.5,p.y))
		return best
	return Transform3D.IDENTITY

# WHAT THE GROUND IS TOLD

const FINE := 32.
## Which quarter each place is nearest to and what each block's ground is, as pictures, and the numbers that go with them,
## for town.gdshaderinc. In the metres of the country's grid.
func picture() -> Dictionary:
	var country := Country.held()
	var size := Vector2i((Vector2(country.size-Vector2i.ONE)*country.step/FINE).ceil())
	var index := Image.create(size.x,size.y,false,Image.FORMAT_R8)
	var gaps := {}
	var out := {"at": [], "size": [], "from": [], "kind": []}
	var rows := 0
	var wide := 1
	var boxes: Array[Rect2i] = []
	for q in quarters:
		var lo := Vector2i(9999,9999)
		var hi := -lo
		for cell: Vector2i in q.ground:
			lo = lo.min(cell)
			hi = hi.max(cell)
		boxes.append(Rect2i(lo,hi-lo+Vector2i.ONE))
		wide = maxi(wide,boxes[-1].size.x)
		rows += boxes[-1].size.y
	var blocks := Image.create(wide,rows,false,Image.FORMAT_R8)
	var from := 0
	var grid := func(p: Vector2) -> Vector2:
		var g := country.into*Vector3(p.x,0.,p.y)
		return Vector2(g.x,-g.z)
	for i in quarters.size():
		var q := quarters[i]
		var box := boxes[i]
		for cell: Vector2i in q.ground: blocks.set_pixel(cell.x-box.position.x,from+cell.y-box.position.y,Color(float(q.ground[cell])/255.,0.,0.))
		var mid: Vector2 = grid.call(q.at)
		var a: Vector2 = (grid.call(q.at+q.along)-mid).normalized()
		var b: Vector2 = grid.call(q.at+q.across)-mid
		out.at.append(Vector4(mid.x,mid.y,a.x,a.y))
		out.size.append(Vector4(q.size.x,q.size.y,q.pitch.x,q.pitch.y))
		out.from.append(Vector4(0.,from,box.position.x,box.position.y))
		out.kind.append(Vector4(q.streets,signf(Vector2(-a.y,a.x).dot(b)),box.size.x,box.size.y))
		from += box.size.y
		var home := country.into.affine_inverse()
		var g0 := Vector2i(((mid-Vector2.ONE*(q.reach+60.))/FINE).floor()).clamp(Vector2i.ZERO,size-Vector2i.ONE)
		var g1 := Vector2i(((mid+Vector2.ONE*(q.reach+60.))/FINE).floor()).clamp(Vector2i.ZERO,size-Vector2i.ONE)
		for y in range(g0.y,g1.y+1):
			for x in range(g0.x,g1.x+1):
				var p := flat(home*Vector3((x+.5)*FINE,0.,-(y+.5)*FINE))
				var gap := _gap(q,p)
				var key := Vector2i(x,y)
				if gap>q.spec.street+24. or gap>=gaps.get(key,INF): continue
				gaps[key] = gap
				index.set_pixel(x,y,Color((i+1)/255.,0.,0.))
	for key: String in ["at","size","from","kind"]: while out[key].size()<24: out[key].append(Vector4.ZERO)
	out.index = index
	out.blocks = blocks
	return out

static func tell(mat: ShaderMaterial, told: Dictionary) -> void:
	mat.set_shader_parameter("town_index",ImageTexture.create_from_image(told.index))
	mat.set_shader_parameter("town_blocks",ImageTexture.create_from_image(told.blocks))
	mat.set_shader_parameter("town_step",FINE)
	for key: String in ["at","size","from","kind"]: mat.set_shader_parameter("town_"+key,told[key])
