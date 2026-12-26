class_name Crescent
extends RefCounted

# The campus island's map: its coast, stations and pads, the maglev that joins them (Line) and
# the roads (Road). The layout is docs/expedition.md#the-campus, in kilometres east and north of
# Pad A. Everything drawn uses the terrace's own metres instead (Terrace), which at() gives.

## The terrace, and the way it looks out to sea, radians east of north.
const TERRACE := Vector2(-.959,6.032)
const FACES := deg_to_rad(145.)
const SUMMIT := Vector3(-12.3,10.4,1.8)
## Pads: {at, vehicle, name, clear (km emptied before a launch), rise (its mound, m)}.
const PADS := {
	"pad-a": {"at": Vector2(0.,0.), "vehicle": "saturnv", "name": "Pad A", "clear": 1.83, "rise": 12.8},
	"pad-b": {"at": Vector2(.1,-2.9), "vehicle": "falcon9", "name": "Pad B", "clear": .82, "rise": 12.8},
	"pad-c": {"at": Vector2(-.3,-6.4), "vehicle": "starship", "name": "Pad C", "clear": 1.83, "rise": .6},
}
## Where the rocket road reaches the launch island, which every pad's own road comes from.
const PAD_FROM := Vector2(-2.7,-3.3)
const WATER := -5.2
## Every floor she walks on at an area, and the low country between them.
const LEVEL := .396
const COUNTRY := -.6
## Where a docked train's middle car stands in the metres of either station. They are the
## same, so she can walk aboard at one and off at the other without being moved.
const DOCK := Vector3(154.,LEVEL,212.)

## The stations, in the order the line runs, which is clockwise with every area on the seaward side.
## `at` is where the middle of a docked train stands, km, `heads` which way the train then points,
## degrees east of north, and `up` how far the area is above the low country's, m. Academic is where
## the terrace is, and Launch where the leg to it ends. `own` is the ground an area draws itself, in its
## own metres, which the country is baked to stay under, and `core` the part it needs level.
const STOPS := {
	"terrace": {"name": "Academic", "own": Rect2(-420.,-78.,940.,622.)},
	"launch": {"name": "Launch", "own": Rect2(-370.,-268.,960.,960.)},
	"make": {"name": "Manufacturing", "at": Vector2(-6.2,-1.9), "heads": 275., "up": 0., "own": Rect2(-460.,-260.,1000.,940.), "core": Rect2(-310.,30.,470.,385.)},
	# The runway is on its seaward side, and the City on the other.
	"air": {"name": "Airport", "at": Vector2(-11.7,-4.56), "heads": 233., "up": 0., "own": Rect2(-660.,-260.,1200.,940.), "core": Rect2(-520.,-90.,690.,620.)},
	"trade": {"name": "Trade & Recreation", "at": Vector2(-15.61,-4.82), "heads": 333., "up": 0., "own": Rect2(-330.,-260.,650.,940.), "core": Rect2(-170.,-110.,330.,480.)},
	# Its axis points at the summit, so the cable car leaves straight up the middle of the area.
	"research": {"name": "Research", "at": Vector2(-7.7,10.3), "heads": 1.245, "up": 45., "own": Rect2(-430.,-260.,760.,940.), "core": Rect2(-44.,30.,204.,375.)},
}
## Where else she can go that has ground of its own. The summit's metres have Research's axes, so that the
## cable car's cabin is at the same place in both.
const SIGHTS := {"summit": {"name": "The observatory", "up": 1800., "own": Rect2(-270.,12.,400.,400.)}}
## The middle of the summit's terrace in its own metres, which stands on SUMMIT.
const TOP := Vector2(-66.,212.)
## How the line gets from one to the next: the corners it rounds, km, with how wide it may go round
## each, m, and where it climbs: from and to in metres along (from the far end if below 0), and how far up. The country
## climbs with it, but for a viaduct's (true), which stands clear of it so that a tram can go under.
const LEGS := {
	"terrace": {"rises": [[500.,1900.,9.],[3300.,5000.,-9.]]},
	"launch": {"run": [1.3,1.4], "wide": [900.,1500.], "rises": [[700.,1500.,6.],[-2300.,-1500.,-6.]]},
	"make": {"run": [1.6,1.0], "wide": [5000.,8000.]},
	"air": {"run": [1.0,2.2], "wide": [8000.,1700.], "rises": [[570.,1000.,5.6,true],[-1000.,-570.,-5.6,true]]},
	"trade": {"run": [2.2,2.3], "via": [Vector2(-13.4,4.6)], "wide": [5000.,8000.,5000.], "rises": [[-2600.,-420.,45.]]},
	"research": {"run": [1.5,2.2], "via": [Vector2(-3.9,10.4)], "wide": [1700.,3200.,3200.], "rises": [[420.,2600.,-45.],[-2300.,-1800.,5.6,true],[-1000.,-570.,-5.6,true]]},
}

## The road's middle is this far on the seaward side of the track where it passes a station, m. In open
## country it wanders further off by up to WANDER, but for the legs where the sea is close.
const ASIDE := 32.
const WANDER := {"launch": 60., "make": 210., "air": 0., "trade": 0., "research": 160.}
## Where it begins, on the way out to the pads, and ends, behind the green: metres from the station.
const ROAD_FROM := Vector2(25.,184.)
const ROAD_TO := Vector2(122.,286.)
## The rocket road from the assembly hall's doors, km, and the runway: its middle, bearing and length.
const ROCKETS := [Vector2(-6.124,-2.283),Vector2(-5.2,-2.42),Vector2(-4.2,-2.9),Vector2(-2.7,-3.3)]
const RUNWAY := {"at": Vector2(-9.2,-7.2), "heads": 150., "long": 3200., "wide": 46.}

## Track that is straight either side of a station, which is what each area's own ground is shaped round, m.
const STRAIGHT := 560.

const COASTS := [
	[2.39,7.58,2.19,8.17,2.00,8.40,1.86,8.66,1.35,9.23,0.88,9.60,0.53,10.00,0.23,10.15,-0.31,10.26,-0.71,10.58,
		-1.54,11.11,-2.00,11.52,-3.09,12.20,-3.46,12.52,-3.78,13.02,-3.96,13.20,-4.90,13.90,-5.57,14.23,-6.46,14.95,-7.19,15.16,
		-7.81,15.44,-8.48,15.58,-9.00,15.93,-9.23,16.03,-9.72,16.12,-10.62,16.09,-11.63,16.22,-12.27,16.15,-12.93,16.16,-13.52,15.77,
		-14.32,15.68,-15.26,15.29,-16.26,14.54,-16.62,14.04,-17.21,13.71,-17.48,13.02,-18.05,11.89,-18.38,11.11,-18.51,10.66,-18.55,10.27,
		-18.28,9.58,-18.32,8.91,-18.17,8.24,-18.09,7.62,-17.64,6.54,-17.55,6.20,-17.59,5.48,-17.38,4.82,-17.30,4.12,-17.09,3.44,
		-17.01,2.02,-16.71,0.92,-16.56,0.17,-16.55,-1.15,-16.29,-2.02,-16.27,-3.21,-16.09,-4.28,-16.02,-4.50,-15.59,-5.34,-15.37,-6.13,
		-15.18,-6.49,-14.60,-7.30,-14.26,-7.86,-13.82,-8.33,-13.58,-8.84,-13.41,-8.99,-12.99,-9.18,-11.89,-9.84,-10.82,-10.37,-10.20,-10.49,
		-9.50,-10.43,-8.50,-10.65,-7.42,-10.40,-6.18,-9.61,-5.62,-9.37,-5.37,-9.16,-5.21,-8.96,-5.03,-8.58,-4.74,-8.22,-4.50,-7.29,
		-4.26,-6.89,-4.19,-6.70,-4.16,-6.25,-4.25,-5.28,-4.05,-4.38,-4.10,-3.83,-3.98,-3.27,-4.02,-2.84,-4.22,-2.31,-4.23,-1.32,
		-4.33,-0.68,-4.65,0.23,-5.07,0.84,-5.15,1.11,-5.07,1.95,-5.21,2.65,-5.07,3.50,-4.82,4.06,-4.44,4.49,-3.75,4.78,
		-3.11,5.29,-2.29,5.46,-2.06,5.66,-1.24,5.87,0.07,6.59,0.90,6.67,1.49,7.03,2.13,7.25],
	[0.83,1.45,1.03,1.16,1.12,0.79,1.09,-1.06,0.89,-2.06,0.99,-2.83,1.16,-3.39,0.99,-5.09,1.03,-5.50,0.92,-6.21,
		1.03,-6.83,1.03,-7.56,0.45,-8.73,0.23,-8.94,-0.31,-9.20,-0.62,-9.08,-0.87,-8.78,-1.16,-8.54,-1.39,-7.96,-1.60,-6.96,
		-1.74,-6.64,-1.98,-6.27,-2.26,-5.56,-2.40,-4.80,-2.62,-4.35,-2.58,-3.52,-2.80,-2.68,-3.10,-2.14,-3.03,-1.53,-3.05,-1.20,
		-2.87,-0.63,-2.88,-0.15,-2.50,0.65,-2.35,1.16,-1.81,1.83,-1.52,1.83,-1.27,1.88,-1.02,1.84,-0.73,1.94,-0.38,1.93,
		-0.16,2.00,0.06,1.97,0.31,2.06,0.76,1.76],
]

## The shore either side of the terrace in its own metres, finer than COASTS has it.
const SHORE := [Vector2(-620.,-88.),Vector2(-355.,-68.),Vector2(-242.,-55.),Vector2(-160.,-37.),Vector2(-78.,-21.),Vector2(4.,-9.),
	Vector2(58.,-3.),Vector2(166.,9.),Vector2(297.,21.),Vector2(421.,59.),Vector2(564.,125.),Vector2(700.,176.)]

static func shore(x: float) -> float:
	for i in SHORE.size()-1:
		if x<=SHORE[i+1].x: return lerpf(SHORE[i].y,SHORE[i+1].y,(x-SHORE[i].x)/(SHORE[i+1].x-SHORE[i].x))
	return SHORE[-1].y

## Metres from the terrace, +x to its right, +z behind it.
static func at(east: float, north: float, y := 0.) -> Vector3:
	var e := (east-TERRACE.x)*1000.
	var n := (north-TERRACE.y)*1000.
	return Vector3(-e*cos(FACES-PI)+n*sin(FACES-PI),y,-e*sin(FACES)-n*cos(FACES))

## Kilometres east and north of Pad A, which undoes at().
static func map(p: Vector3) -> Vector2:
	var a := FACES-PI
	return TERRACE+Vector2(-p.x*cos(a)+p.z*sin(a),p.x*sin(a)+p.z*cos(a))/1000.

static func coast(i: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in COASTS[i].size()/2:
		var p := at(COASTS[i][2*k],COASTS[i][2*k+1])
		out.append(Vector2(p.x,p.z))
	return out

## The places the line stops at, in order.
static func stops() -> Array:
	return STOPS.keys()

static func about(place: String) -> Dictionary:
	return STOPS[place] if STOPS.has(place) else SIGHTS[place]

static func after(place: String, way := 1) -> String:
	var all := stops()
	return all[posmod(all.find(place)+way,all.size())]

static var _legs := {}

## Let go of every route, which the next call makes again.
static func release() -> void:
	_legs = {}
	_road = null
	_lift = null

## The line from one stop to the next one on.
static func leg(from: String) -> Line:
	if not _legs.has(from): _legs[from] = _first() if from=="terrace" else _leg(from)
	return _legs[from]

## Every leg, as [the stop it leaves, its line].
static func legs() -> Array:
	return stops().map(func(id: String) -> Array: return [id,leg(id)])

# Out of the terrace's station, over the bay and in to Launch.
static func _first() -> Line:
	return Line.new(PackedVector2Array([Vector2(DOCK.x,DOCK.z),Vector2(154.,-112.),Vector2(3900.,-3200.),Vector2(4840.,-5399.),Vector2(5336.,-5458.)]),
		[560.,6000.,700.],LEGS.terrace.rises,Vector2(LEVEL,LEVEL))

static func _leg(from: String) -> Line:
	var to := after(from)
	var way: Dictionary = LEGS[from]
	var a := stand(from)
	var b := stand(to)
	var corners := PackedVector2Array([_flat(a.origin),_flat(a.origin-a.basis.z*way.run[0]*1000.)])
	for via: Vector2 in way.get("via",[]): corners.append(_flat(at(via.x,via.y)))
	corners.append(_flat(b.origin+b.basis.z*way.run[1]*1000.))
	corners.append(_flat(b.origin))
	return Line.new(corners,way.wide,way.get("rises",[]),Vector2(a.origin.y,b.origin.y),STRAIGHT)

static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

## Which way a bearing points in the terrace's metres.
static func bearing(degrees: float) -> Vector3:
	var a := deg_to_rad(degrees)
	return at(TERRACE.x+sin(a)*.001,TERRACE.y+cos(a)*.001)

## A docked train's middle car at a stop: its floor's middle, -z the way the line runs on.
static func stand(place: String) -> Transform3D:
	match place:
		"terrace": return Transform3D(Basis.IDENTITY,DOCK)
		"launch": return leg("terrace").pose(leg("terrace").length)
	var stop: Dictionary = STOPS[place]
	return Transform3D(Basis.looking_at(bearing(stop.heads)),at(stop.at.x,stop.at.y,LEVEL+stop.up))

## The metres of a place, in the terrace's.
static func frame(place: String) -> Transform3D:
	if PADS.has(place):
		var pad: Vector2 = PADS[place].at
		var top: float = COUNTRY+PADS[place].rise
		# Its crawler road leaves toward -z.
		var here := at(pad.x,pad.y,top)
		return Transform3D(Basis.looking_at(at(PAD_FROM.x,PAD_FROM.y,top)-here),here)
	if place=="summit":
		var axes := stand("research").basis
		return Transform3D(axes,at(SUMMIT.x,SUMMIT.y,SIGHTS.summit.up)-axes*Vector3(TOP.x,0.,TOP.y))
	if not STOPS.has(place) or place=="terrace": return Transform3D.IDENTITY
	return stand(place)*Transform3D(Basis.IDENTITY,-DOCK)

static var _road: Way = null
## The island road from Launch round to Academic: beside the line, on its seaward side.
static func road() -> Way:
	if _road==null: _road = _beside()
	return _road

static func _beside() -> Way:
	var pts := PackedVector2Array()
	for id: String in ["launch","make","air","trade","research"]:
		var line := leg(id)
		var n := line.points.size()-1
		for i in range(0 if id=="launch" else 1,n+1,2):
			var s := line.length*i/n
			var ahead := (line.points[mini(i+1,n)]-line.points[maxi(i-1,0)]).normalized()
			var off: float = ASIDE+WANDER[id]*smoothstep(500.,1700.,s)*smoothstep(500.,1700.,line.length-s)*(.5-.5*cos(TAU*s/2300.))
			if id=="launch": off += (DOCK.x-ROAD_FROM.x-ASIDE)*(1.-smoothstep(420.,1100.,s))
			if id=="launch" and s<DOCK.z-ROAD_FROM.y or id=="research" and s>line.length-(ROAD_TO.y-DOCK.z): continue
			pts.append(line.points[i]+Vector2(ahead.y,-ahead.x)*off)
	return Way.new(pts,[])

## The rocket road, and what branches off it to each pad.
static func rockets() -> Array:
	var out := []
	var corners := PackedVector2Array(ROCKETS.map(func(p: Vector2) -> Vector2: return _flat(at(p.x,p.y))))
	out.append(Way.new(corners,[900.,900.]))
	for id: String in PADS:
		var to := frame(id)
		var foot := _flat(to*Vector3(0.,0.,-150.))
		out.append(Way.new(PackedVector2Array([corners[-1],foot]),[]))
	return out

static var _lift: Lift = null
## The cable from Research to the summit.
static func lift() -> Lift:
	if _lift==null: _lift = Lift.new(frame("research"),frame("summit"))
	return _lift

# A cabin on its ropes: as fast as today's large ones, and always level. The ropes go from tower to tower, which stand
# where a string drawn tight over the mountain, and clear of it, would touch. Through either station they run level.
class Lift:
	const TOP := 12.
	const PULL := .4
	## How far over the country the rope's cabin keeps, m: this much, and so much more for each metre from the nearer
	## station, up to CLEAR. The rope then sags into some of that between towers.
	const LOW := 3.
	const MORE := .12
	const CLEAR := 46.
	const STEP := 12.
	## How far the rope hangs under the straight from tower to tower, of its length.
	const SAG := .014
	## No two towers are nearer to each other than this, nor the first to a station than that, m.
	const APART := 170.
	const FIRST := 42.
	## Where the level through a station ends, from the docked cabin's middle, and how far to either side of there and of
	## a tower the rope takes to bend.
	const LEAD := 6.
	const TURN := 5.
	const SADDLE := 8.
	## Half the carriage's wheels stand this far before its middle, and the pin the cabin hangs from is this far under the ropes.
	const TRUCK := 1.62
	const PIN := .55
	## From one way's ropes to the other's, m, on the left of the way up.
	const BESIDE := 6.2
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	var axes := Basis.IDENTITY
	var length := 0.
	var duration := 0.
	## Where the rope is held: how far along level ground, and how high its cabin's floor is there. The two ends of either
	## station's level come first and last.
	var held := PackedVector2Array()
	var _way := Vector2.ZERO
	# The rope sampled along itself, and how far each sample is. It begins and ends a little beyond the docked cabins.
	var _far := PackedFloat64Array()
	var _points := PackedVector3Array()

	func _init(foot: Transform3D, top: Transform3D) -> void:
		axes = foot.basis
		a = foot*Gondola.CAB
		b = top*Gondola.CAB
		var level := Vector2(b.x-a.x,b.z-a.z)
		var whole := level.length()
		_way = level/whole
		var hull := PackedVector2Array([Vector2(LEAD,a.y)])
		var x := FIRST
		while x<whole-FIRST:
			_wrap(hull,Vector2(x,_ground(x)+minf(CLEAR,LOW+MORE*minf(x,whole-x))))
			x += STEP
		_wrap(hull,Vector2(whole-LEAD,b.y))
		# Two towers too close are one, higher, where the ropes beyond them would meet.
		var i := 1
		while i<hull.size()-2:
			if hull[i+1].x-hull[i].x<APART:
				var u := hull[i]-hull[i-1]
				var v := hull[i+2]-hull[i+1]
				hull[i] = hull[i-1]+u*((hull[i+1]-hull[i-1]).cross(v)/u.cross(v))
				hull.remove_at(i+1)
				i = maxi(1,i-1)
			else: i += 1
		held.append(Vector2(0.,a.y))
		held.append_array(hull)
		held.append(Vector2(whole,b.y))
		x = -LEAD
		while x<whole+LEAD:
			_points.append(_at(x))
			var step := 20.
			for at in held: if absf(x-at.x)<SADDLE+20.: step = .5
			# One sample falls just where the upper cabin stands.
			x = whole if x<whole and x+step>whole else x+step
		_points.append(_at(whole+LEAD))
		_far.append(0.)
		for k in range(1,_points.size()): _far.append(_far[-1]+_points[k].distance_to(_points[k-1]))
		var from := _nearest(a)
		length = _nearest(b)-from
		for k in _far.size(): _far[k] -= from
		duration = length/TOP+TOP/PULL

	static func _wrap(hull: PackedVector2Array, p: Vector2) -> void:
		while hull.size()>1 and (hull[-1]-hull[-2]).cross(p-hull[-2])>=0.: hull.remove_at(hull.size()-1)
		hull.append(p)

	# The highest of the country under both ways, x m out.
	func _ground(x: float) -> float:
		var y := WATER
		for off: float in [-2.,BESIDE*.5,BESIDE+2.]: y = maxf(y,Country.held().at(Vector2(a.x,a.z)+_way*x+Vector2(_way.y,-_way.x)*off))
		return y

	# How high the straight or the sagging rope between held[i] and the next is at x, and how steep.
	func _span(i: int, x: float) -> Vector2:
		var from := held[i]
		var to := held[i+1]-from
		var u := (x-from.x)/to.x
		var sag := SAG*4. if i>0 and i<held.size()-2 else 0.
		return Vector2(from.y+to.y*u-sag*u*(1.-u)*to.x,to.y/to.x-sag*(1.-2.*u))

	func _at(x: float) -> Vector3:
		var i := 0
		while i<held.size()-2 and x>held[i+1].x: i += 1
		var y := _span(i,x).x
		for k: int in [i,i+1]:
			if k==0 or k==held.size()-1: continue
			var half := TURN if k==1 or k==held.size()-2 else SADDLE
			var u := (x-held[k].x+half)/(2.*half)
			if u<=0. or u>=1.: continue
			var p := _span(k-1,held[k].x-half)
			var q := _span(k,held[k].x+half)
			y = (2.*u*u*u-3.*u*u+1.)*p.x+(u*u*u-2.*u*u+u)*2.*half*p.y+(3.*u*u-2.*u*u*u)*q.x+(u*u*u-u*u)*2.*half*q.y
		return Vector3(a.x+_way.x*x,y,a.z+_way.y*x)

	func _nearest(p: Vector3) -> float:
		var best := 0
		for k in _points.size(): if _points[k].distance_squared_to(p)<_points[best].distance_squared_to(p): best = k
		return _far[best]

	func reach(t: float) -> float:
		if t<=0.: return 0.
		if t>=duration: return length
		var up := TOP/PULL
		if t<up: return .5*PULL*t*t
		if t>duration-up: return length-.5*PULL*(duration-t)**2
		return TOP*(t-.5*up)

	func speed(s: float) -> float:
		return minf(TOP,sqrt(2.*PULL*maxf(0.,minf(s,length-s))))

	func _on(s: float) -> Vector3:
		var i := clampi(_far.bsearch(s),1,_far.size()-1)
		return _points[i-1].lerp(_points[i],clampf((s-_far[i-1])/(_far[i]-_far[i-1]),0.,1.))

	## How steeply the carriage climbs there, from its back wheels to its front ones, rad.
	func pitch(s: float) -> float:
		var way := _on(s+TRUCK)-_on(s-TRUCK)
		return atan2(way.y,Vector2(way.x,way.z).length())

	## The middle of the cabin's floor. It hangs from a pin square under the carriage, not under a point of the rope.
	func place(s: float) -> Vector3:
		var up := pitch(s)
		return (_on(s-TRUCK)+_on(s+TRUCK))*.5+Vector3(_way.x*sin(up),1.-cos(up),_way.y*sin(up))*PIN

	func frame(s: float) -> Transform3D:
		return Transform3D(axes,place(s)-axes*Gondola.CAB)

	## The other cabin, which comes down as this one goes up, on ropes of its own.
	func other(s: float) -> Transform3D:
		return frame(length-s).translated_local(Vector3(0.,0.,-BESIDE))

	## The rope between the stations' own rails, as high as the floor of a cabin on it, with a point wherever it bends.
	func rope() -> PackedVector3Array:
		var out := PackedVector3Array()
		for k in _points.size():
			if _far[k]<LEAD+TURN or _far[k]>length-LEAD-TURN: continue
			var way := _points[k]-(_points[k] if out.is_empty() else out[-1])
			var ahead := _points[mini(k+1,_points.size()-1)]-_points[k]
			if out.is_empty() or way.length()>36. or ahead.angle_to(way)>.008 or _far[k+1]>length-LEAD-TURN: out.append(_points[k])
		return out

	## How high the rope is over a docked cabin's at x m out from it, through the station at the foot or at the top.
	func rise(x: float, foot: bool) -> float:
		return _at(x).y-a.y if foot else _at(held[-1].x-x).y-b.y

	## Where the ropes bend over each tower: points of the rope, the middle one at the tower.
	func towers() -> Array[PackedVector3Array]:
		var out: Array[PackedVector3Array] = []
		for i in range(2,held.size()-2):
			var bend := PackedVector3Array()
			for k in 9: bend.append(_at(held[i].x+.65*(k-4)))
			out.append(bend)
		return out

# Straights joined by arcs, sampled every few metres, on the terrace's x and z.
class Way:
	const STEP := 5.
	var points := PackedVector2Array()
	var bends := PackedFloat64Array()
	var length := 0.

	## `corners` from end to end, and the widest arc that may round each one between, which leaves the
	## first and last `straight` metres be. Without any arcs, the corners are points of a curve already.
	func _init(corners: PackedVector2Array, wide: Array, straight := 0.) -> void:
		if wide.is_empty() and corners.size()>2:
			points = corners
			_even()
			return
		points.append(corners[0])
		var from := corners[0]
		var last := corners.size()-1
		for i in range(1,last):
			var c := corners[i]
			var u := (c-corners[i-1]).normalized()
			var v := (corners[i+1]-c).normalized()
			var a := u.angle_to(v)
			if absf(a)<1e-4: continue
			# Two arcs share the straight between them. The ones at the ends are all the one arc's.
			var before := c.distance_to(corners[i-1])
			var beyond := corners[i+1].distance_to(c)
			var room := minf(before-straight if i==1 else before*.5,beyond-straight if i==last-1 else beyond*.5)
			var r := minf(wide[i-1],room/tan(absf(a)*.5))
			var start := c-u*r*tan(absf(a)*.5)
			_run(from,start)
			var hub := start+u.orthogonal()*(-r*signf(a))
			var n := ceili(r*absf(a)/STEP)
			for k in range(1,n+1): points.append(hub+(start-hub).rotated(a*k/n))
			from = points[-1]
		_run(from,corners[last])
		_even()

	func _run(a: Vector2, b: Vector2) -> void:
		var n := maxi(1,ceili(a.distance_to(b)/STEP))
		for k in range(1,n+1): points.append(a.lerp(b,float(k)/n))

	# Even the spacing out, and ease the bends in and out.
	func _even() -> void:
		var raw := points
		var run := PackedFloat64Array([0.])
		for i in range(1,raw.size()): run.append(run[-1]+raw[i].distance_to(raw[i-1]))
		length = run[-1]
		var count := roundi(length/STEP)
		points = PackedVector2Array()
		var j := 0
		for i in count+1:
			var s := length*i/count
			while j<run.size()-2 and run[j+1]<s: j += 1
			points.append(raw[j].lerp(raw[j+1],(s-run[j])/maxf(run[j+1]-run[j],1e-9)))
		var bend := PackedFloat64Array()
		for i in points.size():
			var a := points[maxi(i-1,0)]
			var b := points[i]
			var c := points[mini(i+1,count)]
			bend.append(0. if i==0 or i==count else (b-a).angle_to(c-b)/STEP)
		# The mean over a window that slides, twice, is a ramp up and a ramp down.
		bends = _smooth(_smooth(bend,12),12)

	static func _smooth(from: PackedFloat64Array, half: int) -> PackedFloat64Array:
		var out := PackedFloat64Array()
		out.resize(from.size())
		var last := from.size()-1
		var sum := 0.
		for k in range(-half,half+1): sum += from[clampi(k,0,last)]
		for i in from.size():
			out[i] = sum/(2*half+1)
			sum += from[mini(i+half+1,last)]-from[maxi(i-half,0)]
		return out

	func _bend(s: float) -> float:
		var u := clampf(s/length,0.,1.)*(bends.size()-1)
		var i := mini(floori(u),bends.size()-2)
		return lerpf(bends[i],bends[i+1],u-i)

	func height(_s: float) -> float:
		return 0.

	func place(s: float) -> Vector3:
		var u := clampf(s/length,0.,1.)*(points.size()-1)
		var i := mini(floori(u),points.size()-2)
		var p := points[i].lerp(points[i+1],u-i)
		return Vector3(p.x,height(s),p.y)

# A leg of the maglev. Speeds and times follow from the acceleration, the curves and the
# cruising speed of today's maglevs.
class Line extends Way:
	## Shanghai's quickest start, and what the Chuo line's 8 km curves ask at 505 km/h.
	const PULL := 1.5
	const TOP := 505./3.6
	const LATERAL := TOP*TOP/8000.
	var speeds := PackedFloat64Array()
	## Seconds from the start at each point.
	var times := PackedFloat64Array()
	var duration := 0.
	## The height of its floor at each end, and the climbs between (Crescent.LEGS).
	var ends := Vector2.ZERO
	var rises: Array = []

	func _init(corners: PackedVector2Array, wide: Array, rises_: Array, ends_: Vector2, straight := 0.) -> void:
		super(corners,wide,straight)
		ends = ends_
		rises = rises_
		var count := points.size()-1
		for i in points.size(): speeds.append(minf(TOP,sqrt(LATERAL/maxf(absf(bends[i]),1e-9))))
		speeds[0] = 0.
		speeds[count] = 0.
		var step := length/count
		for i in range(1,count+1): speeds[i] = minf(speeds[i],sqrt(speeds[i-1]**2+2.*PULL*step))
		for i in range(count-1,-1,-1): speeds[i] = minf(speeds[i],sqrt(speeds[i+1]**2+2.*PULL*step))
		times.append(0.)
		for i in count: times.append(times[-1]+2.*step/(speeds[i]+speeds[i+1]))
		duration = times[-1]

	## How far along a train is `t` seconds after it starts to move, m.
	func reach(t: float) -> float:
		if t<=0.: return 0.
		if t>=duration: return length
		var i := times.bsearch(t)-1
		var step := length/(times.size()-1)
		var dt := t-times[i]
		var pull := (speeds[i+1]**2-speeds[i]**2)/(2.*step)
		return step*i+speeds[i]*dt+.5*pull*dt*dt

	func speed(s: float) -> float:
		var u := clampf(s/length,0.,1.)*(speeds.size()-1)
		var i := mini(floori(u),speeds.size()-2)
		return sqrt(lerpf(speeds[i]**2,speeds[i+1]**2,u-i))

	## Height of the car's floor, or of what the country keeps level with, without its viaducts.
	func height(s: float, viaducts := true) -> float:
		var y := ends.x
		for rise: Array in rises:
			if rise.size()>3 and not viaducts: continue
			var a: float = rise[0] if rise[0]>=0. else length+rise[0]
			var b: float = rise[1] if rise[1]>=0. else length+rise[1]
			y += rise[2]*smoothstep(a,b,s)
		return y

	## A car standing at s: -z the way the line runs, leaning into the bend as fast trains do.
	func pose(s: float) -> Transform3D:
		var a := place(s-6.)
		var b := place(s+6.)
		var ahead := b-a if s>6. and s<length-6. else (place(length)-place(length-12.) if s>length*.5 else place(12.)-place(0.))
		var lean := atan(_bend(s)*speed(s)**2/9.81)*.8
		var out := Transform3D(Basis.looking_at(ahead.normalized()),place(s))
		out.basis = out.basis*Basis(Vector3.BACK,-lean)
		return out

	## The metres she walks in aboard a train at s. At either end they are the station's.
	func frame(s: float) -> Transform3D:
		return pose(s)*Transform3D(Basis.IDENTITY,-DOCK)
