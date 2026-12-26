class_name Motorcar
extends RefCounted

# A car, a van or a minibus that she drives: a sprung body on four tyres, each with its own load, its own slip and only so
# much grip. In SI and in the terrace's metres; the nose is -z, its left -x, and `at` the ground under its middle.
# It knows nothing of what is drawn: the ground, the walls and the weather come in with each step.
#
# A motor on each axle: with one alone, neither gets back up the road's own bank from the grass. Their full pull is for
# hills, so on the level a key asks for no more than `brisk`.
#
# mass kg; half and axle where its wheels stand out from the middle, m; high its centre of mass; spin the radii of
# gyration for pitch, roll and yaw, m; pull the motors' force at rest, N, brisk what they give of it on the level, m/s2,
# and power their limit, W; top m/s; lock rad; brake and grip in g;
# sway its springs' frequency, Hz; box its half width, half length and height, m; share how much of the pull the front
# wheels have; bite how sharply the front tyres and the rear answer to a slip: a car whose rear answers harder runs wide
# before it slides; quick how fast its wheel is turned; mid how far behind its models' origin the middle of its wheels
# is, and aft how far behind that the middle of its box, m.
const KINDS := {
	"motor": {"name": "runabout", "mass": 1180., "half": .73, "axle": 1.24, "high": .50, "spin": Vector3(1.12,.52,1.22), "pull": 6600., "brisk": 3.9, "power": 68000., "top": 33.,
		"lock": .61, "brake": 1., "grip": 1.02, "sway": 1.55, "damp": .42, "box": Vector3(.85,1.86,1.60), "radius": .31, "drag": .40, "ratio": 13.,
		"share": .42, "bite": Vector2(9.,9.), "quick": 1., "mid": 0., "aft": 0.},
	"coach": {"name": "minibus", "mass": 6400., "half": .92, "axle": 2.05, "high": .92, "spin": Vector3(2.15,.86,2.30), "pull": 29000., "brisk": 2.1, "power": 125000., "top": 24.,
		"lock": .75, "brake": .78, "grip": .84, "sway": 1.35, "damp": .50, "box": Vector3(1.08,3.65,2.86), "radius": .38, "drag": 1.9, "ratio": 17.,
		"share": .42, "bite": Vector2(9.,9.), "quick": 1., "mid": 0., "aft": 0.},
	# What stands along the towns' streets. Light and low, pulled by its front wheels, with stiff springs.
	"hatch": {"name": "hatchback", "mass": 1040., "half": .73, "axle": 1.281, "high": .45, "spin": Vector3(1.12,.50,1.20), "pull": 7000., "brisk": 4.7, "power": 88000., "top": 39.,
		"lock": .60, "brake": 1.06, "grip": 1.08, "sway": 1.95, "damp": .46, "box": Vector3(.86,2.015,1.50), "radius": .31, "drag": .36, "ratio": 11.5,
		"share": .62, "bite": Vector2(10.,11.5), "quick": 1.2, "mid": .041, "aft": -.066},
	# Two seats and a short wheelbase: it turns within 5 m and bobs over every joint, and is soon out of breath.
	"city": {"name": "town car", "mass": 760., "half": .73, "axle": 1.060, "high": .53, "spin": Vector3(.92,.50,.96), "pull": 4300., "brisk": 2.9, "power": 29000., "top": 23.,
		"lock": .80, "brake": .94, "grip": .93, "sway": 1.75, "damp": .30, "box": Vector3(.85,1.56,1.60), "radius": .30, "drag": .38, "ratio": 10.,
		"share": .30, "bite": Vector2(9.5,9.5), "quick": 1.35, "mid": -.180, "aft": -.007},
	# Tall and softly sprung: it leans, takes its time, and pushes wide if hurried.
	"van": {"name": "van", "mass": 1620., "half": .73, "axle": 1.330, "high": .76, "spin": Vector3(1.30,.62,1.42), "pull": 8800., "brisk": 2.5, "power": 62000., "top": 28.,
		"lock": .66, "brake": .88, "grip": .90, "sway": 1.22, "damp": .36, "box": Vector3(.905,2.195,1.95), "radius": .325, "drag": .66, "ratio": 15.,
		"share": .36, "bite": Vector2(7.,9.), "quick": .82, "mid": .090, "aft": .190},
}
const WEIGHT := Rocketry.G0
## How far a wheel moves up from where it rests before it meets its stop, m.
const TRAVEL := .075
## Sideways pull a keyboard's steering is held to, as a share of the grip there is.
const EASE := .92

var id := ""
var kind := "motor"
var spec: Dictionary
var at := Vector3.ZERO
var yaw := 0.
var pitch := 0.
var roll := 0.
var velocity := Vector3.ZERO
## About +y, then the pitch's and the roll's, rad/s.
var turning := 0.
var pitching := 0.
var rolling := 0.
## What is asked of it: -1 to 1 forward, -1 to 1 to the left, and the handbrake.
var ahead := 0.
var left := 0.
var hand := true
## The road wheels' angle to the left, rad, and the pedals as they are pressed, 0 to 1.
var steer := 0.
var press := 0.
var brake := 0.
var reversing := false
## Somebody is in its way: it brakes by itself and will not set off toward them, whatever the pedals say.
var wary := false
var lamps := false
## Each wheel: front left, front right, rear left, rear right. How far it stands up from where it rests, m, how
## far round it has turned, the load on it, N, and how much of its grip is used, 0 to 1 and over.
var lift := PackedFloat64Array([0.,0.,0.,0.])
var spun := PackedFloat64Array([0.,0.,0.,0.])
var load := PackedFloat64Array([0.,0.,0.,0.])
var used := PackedFloat64Array([0.,0.,0.,0.])
## How far it has been driven, m.
var run := 0.
## How hard the last blow was, m/s, until somebody has read it.
var blow := 0.

func _init(id_: String, kind_: String, place: Vector3, yaw_: float) -> void:
	id = id_
	kind = kind_
	spec = KINDS[kind]
	at = place
	yaw = yaw_

func basis() -> Basis:
	return Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)*Basis(Vector3.BACK,roll)

## Where its models' origin lies.
func pose() -> Transform3D:
	var on := basis()
	return Transform3D(on,at-on.z*spec.mid)

## The ground under the middle of its box, and `along` m ahead of that.
func middle(along := 0.) -> Vector3:
	return at+Basis(Vector3.UP,yaw).z*(spec.aft-along)

## Speed over the ground the way it points, m/s, below 0 backwards.
func pace() -> float:
	return -velocity.dot(Basis(Vector3.UP,yaw).z)

func still() -> bool:
	return velocity.length()<.35

static func corner(spec_: Dictionary, i: int) -> Vector3:
	return Vector3(spec_.half*(-1. if i%2==0 else 1.),0.,spec_.axle*(-1. if i<2 else 1.))

## Stand it on the ground as it lies there.
func settle(ground: Callable) -> void:
	velocity = Vector3.ZERO
	turning = 0.
	pitching = 0.
	rolling = 0.
	var y := PackedFloat64Array()
	var flat := Basis(Vector3.UP,yaw)
	for i in 4:
		var p := at+flat*corner(spec,i)
		y.append(ground.call(p))
		lift[i] = 0.
		load[i] = spec.mass*WEIGHT/4.
	at.y = (y[0]+y[1]+y[2]+y[3])*.25
	pitch = atan2(y[0]+y[1]-y[2]-y[3],4.*spec.axle)
	roll = atan2(y[1]+y[3]-y[0]-y[2],4.*spec.half)

## One step of `dt`, at most a hundredth of a second. `ground` gives the height under a point, `hold` the grip of what
## is there as a share of dry asphalt's and how it drags, `walls` what pushes a round body of radius r at a point
## away: called with (point, r, its foot's height, its height), it gives the way out, m.
func step(dt: float, ground: Callable, hold: Callable, walls: Callable) -> void:
	_controls(dt)
	var flat := Basis(Vector3.UP,yaw)
	var fore := -flat.z
	var side := flat.x
	var level := velocity*Vector3(1.,0.,1.)
	var v := level.dot(fore)
	var body := basis()
	var m: float = spec.mass
	var spring: float = m*pow(TAU*spec.sway,2.)*.25
	var damper: float = 2.*spec.damp*sqrt(spring*m*.25)
	var under := PackedFloat64Array()
	var far := []
	for i in 4:
		var c := corner(spec,i)
		var r := flat*c
		far.append(r)
		var y: float = ground.call(at+r)
		under.append(y)
		var was := lift[i]
		var now: float = y-(at.y+(body*c).y)
		lift[i] = clampf(now,-.12,.16)
		var push: float = m*WEIGHT*.25+spring*now+damper*clampf((now-was)/dt,-3.,3.)
		# Its stop.
		if now>TRAVEL: push += spring*9.*(now-TRAVEL)
		load[i] = clampf(push,0.,m*WEIGHT*2.4)
	var fall := Vector2((under[0]+under[1]-under[2]-under[3])/(4.*spec.axle),(under[1]+under[3]-under[0]-under[2])/(4.*spec.half))
	var soil: Dictionary = hold.call(at)
	var stick: float = spec.grip*soil.grip
	# What the motor gives, what the brakes take, and what the road and the air do.
	var pull := 0.
	if press>0.:
		var weight: float = m*WEIGHT*(maxf(0.,fall.x*(-1. if reversing else 1.))+soil.drag)
		pull = minf(minf(spec.pull,m*spec.brisk+weight),spec.power/maxf(absf(v),1.))*press
		var most: float = spec.top if not reversing else 5.5
		pull *= smoothstep(most,most*.94,absf(v))*(-.55 if reversing else 1.)
	var slow: float = brake*spec.brake*m*WEIGHT
	# Lifting off slows it a little, as the motor gives some back.
	if press<=0. and brake<=0. and absf(v)>.6: slow += .055*m*WEIGHT
	var rest := press<=0. and level.length()<.25
	if rest: slow = maxf(slow,.6*m*WEIGHT)
	var force := Vector3.ZERO
	var twist := 0.
	var total := maxf(load[0]+load[1]+load[2]+load[3],1.)
	for i in 4:
		var r: Vector3 = far[i]
		var here := level+turning*Vector3(r.z,0.,-r.x)
		var way := fore
		var across := side
		if i<2 and steer!=0.:
			# The inner wheel turns tighter.
			var a: float = atan(1./(1./tan(steer)+(.5 if i==1 else -.5)*spec.half/spec.axle)) if absf(steer)>1e-4 else 0.
			way = fore.rotated(Vector3.UP,a)
			across = side.rotated(Vector3.UP,a)
		var along := here.dot(way)
		var over := here.dot(across)
		var most := stick*load[i]
		var x: float = pull*.5*(spec.share if i<2 else 1.-spec.share)
		x -= signf(along)*minf(slow*load[i]/total,absf(along)*m*.25/dt)
		var z := -most*sin(1.35*atan((spec.bite.x if i<2 else spec.bite.y)*atan2(over,maxf(absf(along),1.6))))
		if hand and i>=2:
			# Locked: it slides, and rubs against whichever way it goes.
			var speed := maxf(Vector2(along,over).length(),.4)
			x = -most*.82*along/speed
			z = -most*.82*over/speed
		var asks := Vector2(x,z).length()
		used[i] = asks/maxf(most,1.)
		if asks>most:
			x *= most/asks
			z *= most/asks
		var f := way*x+across*z
		force += f
		twist += r.z*f.x-r.x*f.z
		# A slope pushes at right angles to itself.
		force -= load[i]*(fall.x*fore+fall.y*side)
		if not (hand and i>=2): spun[i] = fmod(spun[i]+along*dt/spec.radius,TAU)
	force -= level*(.6*spec.drag*level.length()+m*WEIGHT*soil.drag/maxf(level.length(),1.))
	var spin: Vector3 = spec.spin
	pitching += dt*((load[0]+load[1]-load[2]-load[3])*spec.axle+spec.high*force.dot(fore))/(m*spin.x*spin.x)
	rolling += dt*((load[1]+load[3]-load[0]-load[2])*spec.half+spec.high*force.dot(side))/(m*spin.y*spin.y)
	turning += dt*twist/(m*spin.z*spin.z)
	velocity += dt*(force/m+Vector3.UP*(total/m-WEIGHT))
	if rest and fall.length()<.25 and level.length()<.06:
		velocity = Vector3(0.,velocity.y,0.)
		turning = 0.
	at += velocity*dt
	run += level.length()*dt
	yaw = wrapf(yaw+turning*dt,-PI,PI)
	pitch = clampf(pitch+pitching*dt,-.7,.7)
	roll = clampf(roll+rolling*dt,-.6,.6)
	# However it came down, it does not go through the ground.
	var floor_ := (under[0]+under[1]+under[2]+under[3])*.25-.14
	if at.y<floor_:
		at.y = floor_
		velocity.y = maxf(velocity.y,0.)
	_meet(walls)

# The pedals and the wheel take a moment to move, and a key cannot ask for more lock than the tyres can use.
func _controls(dt: float) -> void:
	var v := pace()
	var wants := ahead
	var stopping := wants!=0. and (v>.6 and wants<0. or v<-.6 and wants>0.)
	if wants!=0. and not stopping: reversing = wants<0.
	press = move_toward(press,0. if stopping else absf(wants),dt*(2.6 if absf(wants)>press else 6.))
	brake = move_toward(brake,absf(wants) if stopping else 0.,dt*(3.6 if stopping else 7.))
	if wary:
		press = 0.
		brake = maxf(brake,minf(1.,brake+dt*12.+.3))
	var base: float = 2.*spec.axle
	var most: float = minf(spec.lock,atan(base*spec.grip*WEIGHT*EASE/maxf(v*v,.01)))
	var goal := left*most
	var rate: float = lerpf(1.7,.55,clampf(absf(v)/25.,0.,1.))*(1.5 if absf(goal)<absf(steer) or goal*steer<0. else 1.)
	steer = move_toward(steer,goal,dt*rate*spec.quick)

# Its body is a row of discs. What one runs into takes the speed it had that way, and turns it.
func _meet(walls: Callable) -> void:
	var box: Vector3 = spec.box
	var n := maxi(3,ceili(2.*box.y/box.x*.62))
	var flat := Basis(Vector3.UP,yaw)
	for i in n:
		var r := flat*Vector3(0.,0.,spec.aft+lerpf(-box.y+box.x,box.y-box.x,float(i)/(n-1)))
		var out: Vector2 = walls.call(at+r,box.x,at.y,box.z)
		if out==Vector2.ZERO: continue
		var way := Vector3(out.x,0.,out.y)
		var deep := way.length()
		way /= deep
		at += way*minf(deep,.25)
		var arm := r-way*box.x
		var here := velocity*Vector3(1.,0.,1.)+turning*Vector3(arm.z,0.,-arm.x)
		var into := here.dot(way)
		if into>=0.: continue
		blow = maxf(blow,-into)
		var m: float = spec.mass
		var gyre: float = m*spec.spin.z*spec.spin.z
		var lever := arm.z*way.x-arm.x*way.z
		var hit := -1.12*into/(1./m+lever*lever/gyre)
		var rub := here-way*into
		var push := way*hit-(rub.normalized()*minf(hit*.28,rub.length()*m*.5) if rub.length()>.05 else Vector3.ZERO)
		velocity += push/m
		turning += (arm.z*push.x-arm.x*push.z)/gyre

## What a save keeps of it.
func save() -> Dictionary:
	return {"id": id, "kind": kind, "at": [at.x,at.y,at.z], "yaw": yaw, "pace": pace()}
