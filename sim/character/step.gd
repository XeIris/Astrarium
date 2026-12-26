extends RefCounted

const UP := Vector3.UP
const AXLE := Vector3.RIGHT
const FORWARD := Vector3.BACK
# Tread edges ahead of and behind the ankle, and half the space between
# the feet standing, walking and running.
const BALL := .108
const HEEL := -.040
# A boot sole bends this far at the ball, about an axis inside it. Any more
# roll goes over the front edge of the tread.
const BEND := .47
const AXIS := .020
# Past that the toe rolls forward on its upturned front, close to an arc.
const ROCKER := .118
const RADIUS := .135
# Where the heel starts to lift, in steps before the foot leaves, and its
# pitch on leaving. The power keeps it speeding up until then.
const LIFT_SPAN := Vector2(.56,.40)
const OFF := .95
const OFF_POWER := 2.2
const STANCE := .090
const WALK_TRACK := .047
const RUN_TRACK := .030

var ground: Footing
var side: float
var sole: Transform3D
var anchor: Transform3D
var target: Transform3D
var flex := 0.
var planted := true
var release := 1.2
var strike := 0.
# Pitch of the foot, toe down positive, and its rate in radians per step.
var push := 0.
var rate := 0.
var extended := 0.
var lift := 0.
var approach := 0.

# How far ahead of the hips a foot lands. A walker reaches out to the heel. A
# runner lands nearly under the hips, or each step brakes, and pushes behind,
# but has to reach further once the steps are longer than a sprint's.
static func reach(step: float, drive: float) -> float:
	return lerpf(minf(.32,.47*step),.195+.085*smoothstep(1.27,1.62,step),drive)

func _init(sign_x: float, on: Footing) -> void:
	side = sign_x
	ground = on

func reset(p: Vector3, yaw: float) -> void:
	anchor = ground.plant(p+Basis(UP,yaw).x*STANCE*side,yaw)
	sole = anchor
	target = anchor
	flex = 0.
	extended = 0.
	release = 1.2
	strike = 0.
	push = 0.
	rate = 0.
	planted = true
	approach = 0.

# Share of a pitch taken by the sole. It eases into its limit.
static func bend(pitch: float) -> float:
	var over := clampf(pitch-.6*BEND,0.,.8*BEND)
	return clampf(minf(pitch,1.4*BEND)-over*over/(1.6*BEND),0.,BEND)

func _about(z: float, y: float, angle: float) -> Transform3D:
	var pivot := FORWARD*z+UP*y
	var turn := Basis(AXLE,angle)
	return Transform3D(turn,pivot-turn*pivot)

# Roll around a stationary edge of the tread. The toe bone takes the bend
# back out, so the toes stay flat until the tip takes over.
func roll_sole(base: Transform3D, angle: float) -> Transform3D:
	if angle<0.: return base*_about(HEEL,0.,angle)
	var folded := bend(angle)
	return fold_sole(base*_rock(angle-folded),folded)

func _rock(angle: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY,FORWARD*RADIUS*angle)*_about(ROCKER,RADIUS,angle)

# Bend at the ball alone, with the toes left where they are.
func fold_sole(base: Transform3D, angle: float) -> Transform3D:
	return base*_about(BALL,AXIS,angle)

func _pitch(t: float, trail: float, drive: float) -> float:
	var span := lerpf(LIFT_SPAN.x,LIFT_SPAN.y,drive)
	var x := clampf((t-release+span)/span,0.,1.)
	var timed := pow(x,OFF_POWER)*smoothstep(-.02,.16,trail)
	# A foot left far behind has to rise whatever the clock says.
	var pitch := OFF*maxf(timed,smoothstep(lerpf(.30,.22,drive),lerpf(.64,.56,drive),trail))
	# The heel strikes still turning, and the sole slaps down from there.
	if t<.2:
		var u := t/.2
		pitch += strike*(1.-u*u*(3.-2.*u))+_slap(strike)*.2*u*(1.-u)*(1.-u)
	return pitch

func _slap(at: float) -> float:
	return -2.9*at

func contact(t: float, p: Vector3, forward: Vector3, drive: float, pace: float) -> void:
	var trail := forward.dot(p-anchor.origin)
	push = _pitch(t,trail,drive)
	rate = (push-_pitch(t-.02,trail-.02*pace,drive))/.02 if t>.02 else 0.
	sole = roll_sole(anchor,push)
	flex = bend(push)

func advance(t: float, p: Vector3, yaw: float, speed: float, period: float,
		drive: float, amount: float, stopping: bool, crouch: float,
		planned := Transform3D.IDENTITY, steer := 0.) -> void:
	var orientation := Basis(UP,yaw)
	approach = 0.
	if planted and t<release and t>.25:
		var trail := orientation.z.dot(p-anchor.origin)
		if trail>.50-.016*drive:
			contact(t,p,orientation.z,drive,period*speed)
			release = t
	if t<release:
		if not planted:
			anchor = target
			planted = true
			strike = extended
			release = lerpf(1.2,.60,drive)
		contact(t,p,orientation.z,drive,period*speed)
		return
	if planted:
		planted = false
		target = anchor
		lift = 0.
	var u := (t-release)/(2.-release)
	approach = maxf(smoothstep(.58,.96,u),1.-smoothstep(0.,.26,u))
	# Predict touchdown, then commit to it in late swing. Speed changes
	# alter the next stride without dragging the foot bearing weight.
	var width := lerpf(STANCE,lerpf(WALK_TRACK,RUN_TRACK,drive),amount)+.043*crouch
	var fore := reach(period*speed,drive)
	var ahead := (2.-t)*period*speed+fore
	if stopping: ahead = minf(ahead,speed*speed/15.)
	var aim := p+orientation.x*width*side+orientation.z*ahead
	var touchdown := yaw
	if absf(steer)>.001 and not stopping:
		# Aim through the bend. A straight-line prediction can put the
		# inside boot across the path of the other knee in a fast cut.
		var duration := (2.-t)*period
		var change := clampf(steer,-3.65*duration,3.65*duration)
		var heading := Basis(UP,yaw+change)
		var pace := minf(speed,maxf(2.02,speed-8.*duration))
		var distance := duration*.5*(speed+pace)
		var direction := Basis(UP,yaw+change*.56).z
		aim = p+direction*distance+heading.x*side*width
		aim += heading.z*minf(fore,.4*pace*period)
		touchdown += change
	var next := planned
	if next==Transform3D.IDENTITY: next = ground.plant(ground.landing(aim,p),touchdown)
	var lock := smoothstep(.05,.88,u)
	if u>.25 and ground.steep(target.origin) and absf(target.origin.y-next.origin.y)>.05:
		lock = 1.
	var weight := 1.-lock
	if u>.14:
		# A last-second change of input must not teleport the swinging
		# leg. Blend toward the new goal within the time left to plant.
		var travel := target.origin.distance_to(next.origin)
		var angle := target.basis.z.angle_to(next.basis.z)
		weight = minf(weight,.044/maxf(.044,travel))
		weight = minf(weight,.162/maxf(.162,angle))
	target = target.interpolate_with(next,weight)
	# Between two treads is no height to stand at, so it settles on the one it is over.
	target.origin.y = lerpf(target.origin.y,ground.height(target.origin.x,target.origin.z),smoothstep(.40,.90,u))
	extended = -.31*amount*(1.-drive)*(1.-crouch)
	if ground.steep(target.origin): extended *= .34
	var rise := target.origin.y-anchor.origin.y
	var stairs := ground.steep(target.origin) or ground.steep(anchor.origin)
	var mix := smoothstep(.0,1.,u)
	if stairs and rise>.05: mix = smoothstep(.128,1.,u)
	if stairs and rise<-.05: mix = smoothstep(.0,.95,u)
	var base := anchor.interpolate_with(target,mix)
	var slope := clampf(absf(rise)/Footing.RISE,0.,1.)
	var height_mix := smoothstep(.0,.46,u) if rise>0. else smoothstep(.55,1.,u)
	if ground.steep(base.origin):
		height_mix = smoothstep(.0,.32,u) if rise>0. else smoothstep(.50,1.,u)
	base.origin.y = anchor.origin.y+rise*height_mix
	var size := smoothstep(0.,.39,anchor.origin.distance_to(target.origin))
	var arc := sin(PI*u)
	lift = size*(.058+.018*slope)*arc*arc
	lift += drive*size*.262*pow(sin(PI*pow(u,.79)),2)
	base.origin.y += lift
	base.origin += orientation.x*side*lerpf(.026,.012,drive)*amount*arc*arc
	# Carry on from the pitch and rate the foot left with, and arrive at the
	# rate the heel strikes with. Starting from rest here reads as a pause.
	var span := 2.-release
	var v := 1.-u
	var pitch := push*(1.+2.*u)*v*v+rate*span*u*v*v
	pitch += extended*u*u*(3.-2.*u)-_slap(extended)*span*u*u*v
	pitch += (.04+.42*drive)*size*pow(sin(PI*smoothstep(0.,.68,u)),2)
	# The toes spring back while the roll moves from the toe to the heel.
	flex = bend(push)*(1.-smoothstep(0.,.42,u))
	sole = base*_rock(pitch-flex).interpolate_with(_about(HEEL,0.,pitch-flex),smoothstep(.12,.92,u))
	sole = fold_sole(sole,flex)
	# Check the full tread across a riser, including the boot tip
	# while the foot is leaving a lower step.
	var toes := fold_sole(sole,-flex)
	for z: float in [-.070,.09,.140,.177]:
		var pt := sole*Vector3(0.,0.,z) if z<BALL else toes*Vector3(0.,.013*float(z>.16),z)
		var y := ground.height(pt.x,pt.z)
		if ground.steep(pt) and u<.94:
			for riser in ground.risers:
				# Measured from the low side of the edge.
				var gap := (riser.x-pt.z)*signf(riser.y)
				if gap>0. and gap<.115:
					y += Footing.RISE*smoothstep(.115,0.,gap)*smoothstep(0.,.18,u)*smoothstep(.94,.6,u)
		# The rounded heel takes up some of the pitch.
		var spare := maxf(0.,HEEL-z)*maxf(0.,sin(-pitch))
		sole.origin.y += maxf(0.,y-pt.y-spare)
