class_name Trams
extends RefCounted

# The island's trams: five lines through its quarters, that run by themselves on the expedition's clock. Where every
# tram is follows from the time and nothing else, so nothing of it is saved. A tram has a cab at both ends: at the end
# of a line it goes back the way it came, on the other track. In the terrace's metres.

## Kilometres east and north of Pad A, how wide the arc at each corner between the first and the last may be, m, and
## where it stops, which is the nearest of the track to the point given. A `loop` has one track and runs one way.
const LINES := {
	"city": {"name": "City loop", "top": 50., "loop": true,
		"way": [-15.5069,-4.9425, -15.5507,-4.8526, -15.3932,-4.8132, -14.9512,-4.5882, -14.8240,-4.7257, -14.1501,-4.3822, -13.8073,-5.0549, -14.8149,-5.8236, -14.9124,-5.9629, -14.9709,-6.0378, -14.7718,-6.1824, -14.2097,-6.9853, -13.9883,-6.8306, -13.4263,-7.6335, -13.7215,-7.8399, -14.6047,-6.5781, -14.6785,-6.6297, -15.0078,-6.1595, -15.1478,-5.8115, -15.1025,-5.7721, -15.0446,-5.7032, -15.3841,-5.1941, -15.5069,-4.9425],
		"wide": [19.,28.,28.,28.,28.,28.,28.,28.,28.,28.,28.,28.,28.,28.,28.,28.,28.,28.,28.,28.,28.],
		"stops": [["Trade station",-15.5133,-4.8433], ["Old town",-15.0724,-4.6499], ["Downtown",-14.3566,-4.4875], ["Concert hall",-14.0829,-4.5141], ["Southbeach school",-14.6112,-6.4118], ["Southbeach square",-14.1286,-6.9286], ["The park",-13.4985,-7.5302], ["The beach",-14.1229,-7.2663]]},
	"air": {"name": "Airport link", "top": 70., "loop": false,
		"way": [-14.2064,-4.2448, -13.6411,-3.9567, -13.6211,-4.5341, -12.8750,-4.1537, -12.2399,-4.4430, -11.7435,-4.3954, -11.6781,-4.4960],
		"wide": [28.,28.,28.,260.,28.],
		"stops": [["Downtown",-14.1955,-4.2393], ["Eastside",-13.3997,-4.4213], ["Hospital",-13.1128,-4.2749], ["Airport station",-11.6781,-4.4960]]},
	"north": {"name": "North line", "top": 50., "loop": false,
		"way": [-1.3711,6.4271, -1.3711,6.5171, -0.8800,6.7436, -0.9410,6.8360, -0.9410,6.8888, -0.9410,7.4458, -1.1242,7.8402, -1.2748,8.9600, -1.4979,9.7582, -1.3023,10.0710, 0.3351,9.0485, 0.5620,9.1355, 1.3048,8.3109],
		"wide": [28.,28.,28.,28.,28.,260.,260.,28.,28.,28.,28.],
		"stops": [["Academic station",-1.3711,6.4271], ["The quads",-0.9410,7.1160], ["Library",-0.9410,7.4300], ["North Shore square",-1.1764,9.9924], ["North Shore school",-0.3863,9.4990], ["East Shore",0.9838,8.6672]]},
	"lake": {"name": "Lake line", "top": 80., "loop": false,
		"way": [-6.1409,-1.8670, -6.1304,-1.7475, -6.5468,-1.2268, -6.9152,-0.6352, -7.5412,-0.1812, -8.0200,0.7000, -8.0200,1.0200, -7.1284,1.4884, -6.6716,1.8716, -6.0668,2.2268, -5.4102,2.8093, -5.3399,3.6159, -4.6346,4.4746, -4.0713,4.9913, -3.3258,5.8058, -2.4621,6.3821, -2.2477,6.6473, -2.0138,7.0782, -1.9237,7.1413, -1.8008,7.2273, -1.2155,7.1660, -1.0776,7.1660],
		"wide": [28.,260.,260.,260.,28.,28.,260.,260.,260.,28.,28.,260.,260.,260.,260.,260.,28.,28.,28.,28.],
		"stops": [["Manufacturing station",-6.1409,-1.8670], ["Museum",-8.0200,0.8600], ["Baywick",-5.3755,3.2069], ["University west",-1.0996,7.1660]]},
	"yards": {"name": "Yards line", "top": 70., "loop": false,
		"way": [-8.4200,1.0200, -8.4200,0.7000, -9.6853,-0.1546, -10.4000,-0.4500, -10.4000,-0.8500, -10.7276,-1.4724, -11.4386,-2.5614, -11.9659,-2.9941, -12.5972,-3.6677, -12.8105,-4.2802, -13.5648,-4.6648],
		"wide": [28.,260.,28.,28.,260.,260.,260.,260.,28.],
		"stops": [["Museum",-8.4200,0.8600], ["Moon yard",-10.4000,-0.4700], ["Mars yard",-10.4000,-0.8300], ["Hospital",-13.0483,-4.4014], ["Eastside",-13.3352,-4.5478]]},
}
## From the middle of the way to the middle of either track, and over how far a tram changes between them, m.
const APART := 1.75
## How much further apart they lie round a bend, where a tram's middle swings in and its joints swing out, m to each.
const ROOM := .38
const CROSS := 45.
## Half the width and the length of a tram, m, how high its floor and its roof are, and how far apart its middle's bogies. It bends at a
## joint JOINT from its middle toward either end, over HINGE to either side of that, and each end's own bogie is LEAD from the middle.
const BOX := Vector2(1.25,14.2)
const FLOOR := .36
const TALL := 3.35
const BOGIES := 9.4
const JOINT := 6.95
const HINGE := .23
const LEAD := 11.35
## How hard it pulls away and leans into a bend, m/s², how long it stands at a stop, and how long, about, until the next one.
const PULL := 1.
const LEAN := 1.15
const DWELL := 20.
const EVERY := 270.
## Its bed: half its width with both tracks, its bank and how far that falls, and how far over the water it bridges.
const BED := 3.6
const BANK := 12.4
const FALL := 4.6
## The steepest it climbs, outside of a town.
const CLIMB := .062
const DECK := 4.6
const GAUGE := .7175

## A platform: how wide it is and half as long as it is, how high, and how far from the track's middle it begins, m.
const STAND := Vector2(2.4,15.)
const RAISED := .26
const BESIDE := 1.34

static var _held := {}

class Line:
	var id := ""
	var name := ""
	var loop := false
	var way: Crescent.Way
	var tall := PackedFloat32Array()
	## [name, metres along] of each stop, in the order it comes to them going out.
	var stops: Array[Array] = []
	## Seconds from the first stop at each point, out and back, with its waits in it: [time, metres, +1 or -1].
	var _when := PackedFloat64Array()
	var _wider := PackedFloat64Array()
	var _where := PackedFloat64Array()
	var _way := PackedInt32Array()
	## Seconds until a tram is where it was, and how many there are.
	var period := 0.
	var count := 1

	func _init(id_: String, row: Dictionary) -> void:
		id = id_
		name = row.name
		loop = row.loop
		var corners := PackedVector2Array()
		for i in row.way.size()/2: corners.append(Towns.place(Vector2(row.way[2*i],row.way[2*i+1])))
		way = Crescent.Way.new(corners,row.wide)
		for s: Array in row.stops: stops.append([s[0],_nearest(Towns.place(Vector2(s[1],s[2])))])
		_raise()
		_time(row.top/3.6)

	func _nearest(p: Vector2) -> float:
		var best := 0
		for i in way.points.size(): if way.points[i].distance_squared_to(p)<way.points[best].distance_squared_to(p): best = i
		return clampf(way.length*best/(way.points.size()-1),1.+BOX.y,way.length-1.-BOX.y)

	# On a station's own ground it is as level as the paving.
	static func _level(p: Vector2, y: float) -> float:
		for id_: String in Crescent.STOPS:
			if id_ in ["terrace","launch"]: continue
			var home := Crescent.frame(id_)
			var there := home.affine_inverse()*Vector3(p.x,0.,p.y)
			var own: Rect2 = Crescent.STOPS[id_].own
			var rim := minf(minf(there.x-own.position.x,own.end.x-there.x),minf(there.z-own.position.y,own.end.y-there.z))
			if rim>0.: return lerpf(y,home.origin.y+Crescent.LEVEL,smoothstep(10.,70.,rim))
		return y

	# In a town it lies in the street. Outside it climbs no more steeply than a tram can, on a bank or over the water.
	func _raise() -> void:
		var country := Country.held()
		var towns := Towns.held()
		var n := way.points.size()
		var low := PackedFloat64Array()
		var near := PackedFloat64Array()
		for p in way.points:
			var y := _level(p,country.at(p))
			low.append(y if y>Crescent.WATER+1.2 else Crescent.WATER+DECK)
			near.append(1. if towns.within(p,14.) else 0.)
		var eased := low
		for k in 2: eased = Crescent.Way._smooth(eased,18)
		eased = Roads._over(way.points,eased,BED,.10)
		for i in n: eased[i] = _level(way.points[i],eased[i])
		# What is steeper than a tram climbs is filled up from below.
		var step := way.length/(n-1)
		for i in range(1,n): eased[i] = maxf(eased[i],eased[i-1]-CLIMB*step)
		for i in range(n-2,-1,-1): eased[i] = maxf(eased[i],eased[i+1]-CLIMB*step)
		eased = Crescent.Way._smooth(eased,4)
		near = Crescent.Way._smooth(near,8)
		for i in n:
			var y := lerpf(eased[i],low[i]+.02,smoothstep(.35,.85,near[i]))
			# It crosses the island road on the level.
			var road := Roads.held().road.near(way.points[i])
			if not road.is_empty(): y = lerpf(road.y+.01,y,smoothstep(Roads.VERGE+1.,Roads.VERGE+34.,absf(road.off)))
			tall.append(y)
		if loop:
			for k in 20: tall[n-1-k] = lerpf(tall[0],tall[n-1-k],k/20.)

	# How long each stretch takes, from how it may be driven: no quicker round a bend than anyone standing minds.
	func _time(top: float) -> void:
		var n := way.points.size()
		var step := way.length/(n-1)
		var marks := PackedInt32Array()
		for s in stops: marks.append(roundi(s[1]/step))
		var fast := PackedFloat64Array()
		# From how the track itself bends, which way.bends has only as a train leans to it.
		var bent := PackedFloat64Array()
		for i in n:
			var a := way.points[maxi(i-1,0)]
			var b := way.points[mini(i+1,n-1)]
			bent.append(0. if i==0 or i==n-1 else absf((way.points[i]-a).angle_to(b-way.points[i]))/step)
		bent = Crescent.Way._smooth(bent,2)
		for i in n:
			var most := 0.
			for k in range(-3,4): most = maxf(most,bent[clampi(i+k,0,n-1)])
			_wider.append(ROOM*clampf(most*28.,0.,1.))
		_wider = Crescent.Way._smooth(Crescent.Way._smooth(_wider,3),3)
		for i in n: fast.append(minf(top,sqrt(LEAN/maxf(bent[i],1e-6))))
		for i in marks: fast[i] = 0.
		if not loop:
			fast[0] = 0.
			fast[n-1] = 0.
		for i in range(1,2*n if loop else n): fast[i%n] = minf(fast[i%n],sqrt(fast[(i-1)%n]**2+2.*PULL*step))
		for i in range((2*n if loop else n)-2,-1,-1): fast[i%n] = minf(fast[i%n],sqrt(fast[(i+1)%n]**2+2.*PULL*step))
		if loop: _run(0,n-1,1,fast,marks)
		else:
			# It turns back at the last stop at either end.
			_run(marks[0],marks[-1],1,fast,marks)
			_run(marks[-1],marks[0],-1,fast,marks)
		_when.append(period)
		_where.append((n-1)*step if loop else marks[0]*step)
		_way.append(1)
		count = maxi(1,roundi(period/EVERY))

	# Point after point from one to another, standing at each stop.
	func _run(from: int, to: int, side: int, fast: PackedFloat64Array, marks: PackedInt32Array) -> void:
		var step := way.length/(fast.size()-1)
		for i in range(from,to,side):
			for k in 2 if marks.has(i) else 1:
				_when.append(period)
				_where.append(i*step)
				_way.append(side)
				if marks.has(i) and k==0: period += DWELL
			# From a stand it is half as quick, over the first of it, as what it gets to.
			period += step/maxf(.5*(fast[i]+fast[i+side]),1.)

	func height(s: float) -> float:
		var u := (fposmod(s/way.length,1.) if loop else clampf(s/way.length,0.,1.))*(tall.size()-1)
		var i := mini(floori(u),tall.size()-2)
		return lerpf(tall[i],tall[i+1],u-i)

	## Tram `k` at a time: {s, side (+1 going out), pace, i}.
	func at(k: int, clock: float) -> Dictionary:
		var t := fposmod(clock+k*period/count,period)
		var i := clampi(_when.bsearch(t,false)-1,0,_when.size()-2)
		var span := _when[i+1]-_when[i]
		var u := (t-_when[i])/maxf(span,1e-6)
		return {"s": lerpf(_where[i],_where[i+1],u), "side": _way[i], "pace": absf(_where[i+1]-_where[i])/maxf(span,1e-6), "t": t}

	## The stop a tram stands at, or the next one it comes to: [which of them, seconds until it stands there].
	func next(k: int, clock: float) -> Array:
		var now := at(k,clock)
		var best := -1
		var least := INF
		for i in stops.size():
			for side: int in [1,-1]:
				if loop and side<0: continue
				var due := _due(i,side)
				if due<0.: continue
				var wait := fposmod(due-now.t,period)
				# Until it has shut its doors it is still there.
				if wait>period-DWELL+4.: wait = 0.
				if wait<least:
					least = wait
					best = i
		return [best,least]

	var _dues := {}
	# When, in a tram's round, it comes to stand at a stop going out (+1) or back (-1).
	func _due(i: int, side: int) -> float:
		var key := i*side+(1000 if side<0 else 0)
		if _dues.has(key): return _dues[key]
		var out := -1.
		for k in _when.size()-1:
			if _way[k]==side and absf(_where[k]-stops[i][1])<3. and _where[k+1]==_where[k]:
				out = _when[k]
				break
		_dues[key] = out
		return out

	## How long until a tram next stands at stop `i` and leaves it going `side`, s, and which one.
	func wait(i: int, side: int, clock: float) -> Array:
		var due := _due(i,side)
		var best := [INF,-1]
		if due<0.: return best
		for k in count:
			var gap := fposmod(due-fposmod(clock+k*period/count,period),period)
			if gap>period-DWELL+4.: gap = 0.
			if gap<best[0]: best = [gap,k]
		return best

	## How far to the right of the way a tram going `side` is.
	func aside(s: float, side: int) -> float:
		if loop: return 0.
		# Not beside a platform, whose edge is straight.
		var u: float = clampf(s/way.length,0.,1.)*(_wider.size()-1)
		var i := mini(floori(u),_wider.size()-2)
		return (APART+lerpf(_wider[i],_wider[i+1],u-i))*side*smoothstep(0.,CROSS,minf(s-stops[0][1],stops[-1][1]-s)-STAND.y)

	# Along a curve through the way's points: straight from each to the next, a tram would turn by jerks.
	func _spot(s: float) -> Vector2:
		var n := way.points.size()-1
		var u := fposmod(s/way.length,1.)*n if loop else clampf(s/way.length,0.,1.)*n
		var i := mini(floori(u),n-1)
		var p := func(k: int) -> Vector2: return way.points[posmod(k,n) if loop else clampi(k,0,n)]
		return p.call(i).cubic_interpolate(p.call(i+1),p.call(i-1),p.call(i+2),u-i)

	func point(s: float, off := 0.) -> Vector3:
		var ahead := (_spot(s+1.)-_spot(s-1.)).normalized()
		var p := _spot(s)
		return Vector3(p.x-ahead.y*off,height(s),p.y+ahead.x*off)

	## A tram's own metres when it is at `s` going `side`: -z the way the line runs out, the rails at 0. Its two bogies are on
	## the track.
	func pose(s: float, side: int) -> Transform3D:
		var fore := s+BOGIES*.5
		var aft := s-BOGIES*.5
		var a := point(fore,aside(fore,side))
		var b := point(aft,aside(aft,side))
		return Transform3D(Basis.looking_at((a-b).normalized()),(a+b)*.5)

	func tram(k: int, clock: float) -> Transform3D:
		var now := at(k,clock)
		return pose(now.s,now.side)

	## The same for each of its three parts, the one toward -z first, in a tram's metres as if it did not bend. An end hangs on the
	## middle at its joint and has its own bogie on the track.
	func parts(s: float, side: int) -> Array[Transform3D]:
		var mid := pose(s,side)
		var out: Array[Transform3D] = [mid,mid,mid]
		for way_: float in [-1.,1.]:
			var pin := mid*Vector3(0.,0.,way_*JOINT)
			var on := s-way_*LEAD
			var turn := Basis.looking_at(((pin-point(on,aside(on,side)))*way_).normalized())
			out[1+int(way_)] = Transform3D(turn,pin-turn*Vector3(0.,0.,way_*JOINT))
		return out

	## Those of the floor she stands on, `z` along the tram: over a joint one part's turn to the other's.
	func aboard(k: int, clock: float, z: float) -> Transform3D:
		var now := at(k,clock)
		var all := parts(now.s,now.side)
		return hinged(all,z)

	static func hinged(all: Array[Transform3D], z: float) -> Transform3D:
		var way_ := signf(z)
		var over := smoothstep(-HINGE-.1,HINGE+.1,absf(z)-JOINT)
		if over<=0.: return all[1]
		var pin := all[1]*Vector3(0.,0.,way_*JOINT)
		var turn := Basis(all[1].basis.get_rotation_quaternion().slerp(all[1+int(way_)].basis.get_rotation_quaternion(),over))
		return Transform3D(turn,pin-turn*Vector3(0.,0.,way_*JOINT))

static func line(id: String) -> Line:
	if not _held.has(id): _held[id] = Line.new(id,LINES[id])
	return _held[id]

static func lines() -> Array[Line]:
	var out: Array[Line] = []
	for id: String in LINES: out.append(line(id))
	return out

static func release() -> void:
	_held.clear()
	_stands.clear()
	_course = null

## How far p is from the edge of the nearest track's bed, m, for who would plant there.
static func clear(p: Vector2) -> float:
	var here := course().near(p)
	return INF if here.is_empty() else absf(here.off)-BED

## Which stop tram `k` stands at with its doors open, or -1.
static func standing(l: Line, k: int, clock: float) -> int:
	var next := l.next(k,clock)
	return next[0] if next[1]<=0. else -1

## A stop's platform: x across it from the edge at the track, z along it, for the trams that go `side`.
static func platform(l: Line, i: int, side: int) -> Transform3D:
	var s: float = l.stops[i][1]
	# A platform is straight, so it lies along the chord that a standing tram does.
	var at := l.pose(s,side)
	var out := at.basis.x*(side if not l.loop else 1)
	var flat_ := Vector3(out.x,0.,out.z).normalized()
	return Transform3D(Basis(flat_,Vector3.UP,flat_.cross(Vector3.UP)),at.origin+flat_*BESIDE+Vector3.UP*RAISED)

static var _stands: Array[Array] = []
# Every platform, its metres undone: [Transform3D, middle, height].
static func _platforms() -> Array[Array]:
	if _stands.is_empty():
		for l in lines():
			for i in l.stops.size():
				for side: int in ([1] if l.loop else [1,-1]):
					var at := platform(l,i,side)
					_stands.append([at.affine_inverse(),Vector2(at.origin.x,at.origin.z),at.origin.y])
	return _stands

## The roofs of the shelters within `room` metres of p, as Towns.roofs tells them.
static func roofs(p: Vector2, room: float) -> Array[Array]:
	var out: Array[Array] = []
	for row in _platforms():
		if p.distance_squared_to(row[1])>room*room: continue
		var at: Transform3D = (row[0] as Transform3D).affine_inverse()
		var mid := at*Vector3(1.4,2.86,0.)
		out.append([Vector2(mid.x,mid.z),Vector2(at.basis.x.x,at.basis.x.z)*.92,Vector2(at.basis.z.x,at.basis.z.z)*4.85,mid.y])
	return out

static var _course: Roads.Course = null
## Every line as one course, for who asks how high the nearest track is.
static func course() -> Roads.Course:
	if _course==null:
		_course = Roads.Course.new()
		for l in lines(): _course.add(l.way.points,l.tall,l.way.length)
	return _course

## Whether p is on a platform.
static func raised(p: Vector2) -> bool:
	return _platform_at(p)>-INF

static func _platform_at(p: Vector2) -> float:
	for row in _platforms():
		if p.distance_squared_to(row[1])>320.: continue
		var on: Vector3 = row[0]*Vector3(p.x,0.,p.y)
		if on.x>0. and on.x<STAND.x and absf(on.z)<STAND.y: return row[2]
	return -INF

## Height of a tram's bed or its bank at p, or -INF. `y` is the ground there: a bridge has no bank.
static func bed(p: Vector2, y: float) -> float:
	var stand := _platform_at(p)
	if stand>-INF: return stand
	var here := course().near(p)
	if here.is_empty(): return -INF
	var off := absf(here.off)-BED
	if off>BANK or off>0. and (y<here.y-FALL+.4 or y<Crescent.WATER+.4): return -INF
	return here.y-FALL*maxf(off,0.)/BANK-.01
