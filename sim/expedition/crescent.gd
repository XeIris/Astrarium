class_name Crescent
extends RefCounted

# The campus island's map, and the maglev line on it. The coast, stations and pads are the
# layout agreed in docs/expedition.md#the-campus, in kilometres east and north of Pad A.
# Everything drawn uses the terrace's own metres instead (Terrace), which at() gives.

## The terrace, and the way it looks out to sea, radians east of north.
const TERRACE := Vector2(-.959,6.032)
const FACES := deg_to_rad(145.)
const SUMMIT := Vector3(-12.3,10.4,1.8)
const MAKE := Vector2(-6.2,-1.9)
## Pads: {at, vehicle, name, clear (km emptied before a launch), rise (its mound, m)}.
const PADS := {
	"pad-a": {"at": Vector2(0.,0.), "vehicle": "saturnv", "name": "Pad A", "clear": 1.83, "rise": 12.8},
	"pad-b": {"at": Vector2(.1,-2.9), "vehicle": "falcon9", "name": "Pad B", "clear": .82, "rise": 12.8},
	"pad-c": {"at": Vector2(-.3,-6.4), "vehicle": "starship", "name": "Pad C", "clear": 1.83, "rise": .6},
}
const WATER := -5.2
## Every floor she walks on at an area, and the low country between them.
const LEVEL := .396
const COUNTRY := -.6
## Where a docked train's middle car stands in the metres of either station. They are the
## same, so she can walk aboard at one and off at the other without being moved.
const DOCK := Vector3(154.,LEVEL,212.)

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

static func coast(i: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in COASTS[i].size()/2:
		var p := at(COASTS[i][2*k],COASTS[i][2*k+1])
		out.append(Vector2(p.x,p.z))
	return out

static var _line: Line = null
## The leg from Academic to Launch.
static func line() -> Line:
	if _line==null: _line = Line.new()
	return _line

## The metres of a place, in the terrace's.
static func frame(place: String) -> Transform3D:
	match place:
		"launch": return line().frame(line().length)
		"pad-a","pad-b","pad-c":
			var pad: Vector2 = PADS[place].at
			var top: float = COUNTRY+PADS[place].rise
			# Its crawler road leaves toward -z, which is toward the assembly hall.
			var here := at(pad.x,pad.y,top)
			return Transform3D(Basis.looking_at(at(MAKE.x,MAKE.y,top)-here),here)
	return Transform3D.IDENTITY

# Straights joined by arcs, sampled every few metres. Speeds and times follow from the
# acceleration, the curves and the cruising speed of today's maglevs.
class Line:
	const STEP := 5.
	const CORNERS := [Vector2(154.,212.),Vector2(154.,-112.),Vector2(3900.,-3200.),Vector2(4840.,-5399.),Vector2(5336.,-5458.)]
	const RADII := [560.,6000.,700.]
	## Shanghai's quickest start, and what the Chuo line's 8 km curves ask at 505 km/h.
	const PULL := 1.5
	const TOP := 505./3.6
	const LATERAL := TOP*TOP/8000.
	## A long low hump over the bay, for boats.
	const HUMP := 9.
	const DWELL := 2.5
	var points := PackedVector2Array()
	var bends := PackedFloat64Array()
	var speeds := PackedFloat64Array()
	## Seconds from the start at each point.
	var times := PackedFloat64Array()
	var length := 0.
	var duration := 0.

	func _init() -> void:
		points.append(CORNERS[0])
		var from: Vector2 = CORNERS[0]
		for i in range(1,CORNERS.size()-1):
			var c: Vector2 = CORNERS[i]
			var u: Vector2 = (c-CORNERS[i-1]).normalized()
			var v: Vector2 = (CORNERS[i+1]-c).normalized()
			var a := u.angle_to(v)
			var r: float = RADII[i-1]
			var start := c-u*r*tan(absf(a)*.5)
			_run(from,start)
			var hub := start+u.orthogonal()*(-r*signf(a))
			var n := ceili(r*absf(a)/STEP)
			for k in range(1,n+1): points.append(hub+(start-hub).rotated(a*k/n))
			from = points[-1]
		_run(from,CORNERS[-1])
		_measure()

	func _run(a: Vector2, b: Vector2) -> void:
		var n := maxi(1,ceili(a.distance_to(b)/STEP))
		for k in range(1,n+1): points.append(a.lerp(b,float(k)/n))

	# Even the spacing out, ease the bends in and out, then work out the running.
	func _measure() -> void:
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
		const EASE := 24
		for i in points.size():
			var sum := 0.
			for k in range(-EASE,EASE+1): sum += bend[clampi(i+k,0,count)]*(EASE+1-absi(k))
			bends.append(sum/((EASE+1)*(EASE+1)))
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

	func _bend(s: float) -> float:
		var u := clampf(s/length,0.,1.)*(bends.size()-1)
		var i := mini(floori(u),bends.size()-2)
		return lerpf(bends[i],bends[i+1],u-i)

	## Height of the car's floor.
	func height(s: float) -> float:
		return LEVEL+HUMP*smoothstep(500.,1900.,s)*(1.-smoothstep(3300.,5000.,s))

	func place(s: float) -> Vector3:
		var u := clampf(s/length,0.,1.)*(points.size()-1)
		var i := mini(floori(u),points.size()-2)
		var p := points[i].lerp(points[i+1],u-i)
		return Vector3(p.x,height(s),p.y)

	## A car standing at s: -z toward Launch, leaning into the bend as fast trains do.
	func pose(s: float) -> Transform3D:
		var a := place(s-6.)
		var b := place(s+6.)
		var ahead := b-a if s>6. and s<length-6. else (place(length)-place(length-12.) if s>length*.5 else place(12.)-place(0.))
		var lean := atan(_bend(s)*speed(s)**2/9.81)*.8
		var out := Transform3D(Basis.looking_at(ahead.normalized()),place(s))
		out.basis = out.basis*Basis(Vector3.BACK,-lean)
		return out

	## The metres she walks in aboard a train at s. At the start they are the terrace's, at
	## the end Launch's.
	func frame(s: float) -> Transform3D:
		return Transform3D.IDENTITY if s<=0. else pose(s)*Transform3D(Basis.IDENTITY,-DOCK)
