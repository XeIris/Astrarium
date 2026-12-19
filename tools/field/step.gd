extends RefCounted

const Ground := preload("res://tools/field/ground.gd")
const UP := Vector3.UP
const AXLE := Vector3.RIGHT
const FORWARD := Vector3.BACK

var side: float
var sole: Transform3D
var anchor: Transform3D
var target: Transform3D
var flex := 0.
var planted := true
var release := 1.16
var strike := 0.
var push := 0.
var extended := 0.
var lift := 0.
var approach := 0.

func _init(sign_x: float) -> void:
	side = sign_x

func reset(p: Vector3, yaw: float) -> void:
	anchor = Ground.plant(p+Basis(UP,yaw).x*.107*side,yaw)
	sole = anchor
	target = anchor
	flex = 0.
	extended = 0.
	release = 1.16
	strike = 0.
	push = 0.
	planted = true
	approach = 0.

func roll_sole(base: Transform3D, angle: float) -> Transform3D:
	# Roll around a stationary edge of the tread. The toe bone takes
	# out the rotation at the ball until the foot leaves the floor.
	var pivot := FORWARD*(.121 if angle>=0. else -.043)
	var turn := Basis(AXLE,angle)
	return base*Transform3D(turn,pivot-turn*pivot)

func contact(t: float, p: Vector3, forward: Vector3, drive: float) -> void:
	var trail := forward.dot(p-anchor.origin)
	var behind := smoothstep(.0,.30,trail)
	var rolled := maxf(smoothstep(release-.53,release,t)*behind,smoothstep(.07,.378,trail))
	var pitch := strike*(1.-smoothstep(0.,.21,t)) + (.63+.20*drive)*rolled
	sole = roll_sole(anchor,pitch)
	flex = maxf(pitch,0.)
	push = flex

func advance(t: float, p: Vector3, yaw: float, speed: float, period: float,
		drive: float, amount: float, stopping: bool, crouch: float,
		planned := Transform3D.IDENTITY, steer := 0.) -> void:
	var orientation := Basis(UP,yaw)
	approach = 0.
	if planted and t<release and t>.25:
		var trail := orientation.z.dot(p-anchor.origin)
		if trail>.345+.065*drive: release = t
	if t<release:
		if not planted:
			anchor = target
			planted = true
			strike = extended
			release = lerpf(1.12,.60,drive)
		contact(t,p,orientation.z,drive)
		return
	if planted:
		planted = false
		target = anchor
		lift = 0.
	var u := (t-release)/(2.-release)
	approach = maxf(smoothstep(.58,.96,u),1.-smoothstep(0.,.26,u))
	# Predict touchdown, then commit to it in late swing. Speed changes
	# alter the next stride without dragging the foot bearing weight.
	var width := lerpf(.107,.074,amount)+.043*crouch
	var reach := minf(.292,.45*period*speed)
	var ahead := (2.-t)*period*speed+reach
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
		aim += heading.z*minf(reach,.4*pace*period)
		touchdown += change
	var next := planned
	if next==Transform3D.IDENTITY: next = Ground.plant(Ground.landing(aim,p.z),touchdown)
	var lock := smoothstep(.05,.88,u)
	if u>.25 and Ground.steep(target.origin.z) and absf(target.origin.y-next.origin.y)>.05:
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
	extended = -.16*amount*(1.-drive)*(1.-crouch)
	if Ground.steep(target.origin.z): extended *= .34
	var rise := target.origin.y-anchor.origin.y
	var stairs := Ground.steep(target.origin.z) or Ground.steep(anchor.origin.z)
	var mix := smoothstep(.0,1.,u)
	if stairs and rise>.05: mix = smoothstep(.128,1.,u)
	if stairs and rise<-.05: mix = smoothstep(.0,.95,u)
	var base := anchor.interpolate_with(target,mix)
	var slope := clampf(absf(rise)/Ground.RISE,0.,1.)
	var height_mix := smoothstep(.0,.46,u) if rise>0. else smoothstep(.55,1.,u)
	if Ground.steep(base.origin.z):
		height_mix = smoothstep(.0,.32,u) if rise>0. else smoothstep(.635,1.,u)
	base.origin.y = anchor.origin.y+rise*height_mix
	var size := smoothstep(0.,.39,anchor.origin.distance_to(target.origin))
	var arc := sin(PI*u)
	lift = size*(.058+.018*slope)*arc*arc
	lift += drive*size*.273*pow(sin(PI*pow(u,.79)),2)
	base.origin.y += lift
	base.origin += orientation.x*side*.018*arc*arc
	var bend := push*(1.-smoothstep(.07,.72,u))
	bend += (.12+.34*drive)*size*pow(sin(PI*smoothstep(0.,.68,u)),2)
	var pitch := bend+extended*smoothstep(.48,.89,u)
	sole = roll_sole(base,pitch)
	flex = maxf(pitch,0.)*(1.-smoothstep(.0,.38,u))
	# Check the full tread across a riser, including the boot tip
	# while the foot is leaving a lower step.
	for z: float in [-.078,.10,.198]:
		var pt := sole*Vector3(0.,0.,z)
		var y := Ground.height(pt.x,pt.z)
		if Ground.steep(pt.z) and u<.94:
			for j in 5:
				var front := Ground.FIRST+j*Ground.DEPTH-pt.z
				var back := pt.z-Ground.DOWN-j*Ground.DEPTH
				if front>0. and front<.115:
					y += Ground.RISE*smoothstep(.115,0.,front)*smoothstep(0.,.18,u)*smoothstep(.94,.6,u)
				if back>0. and back<.115:
					y += Ground.RISE*smoothstep(.115,0.,back)*smoothstep(0.,.18,u)*smoothstep(.94,.6,u)
		sole.origin.y += maxf(0.,y-pt.y-.062*flex*float(z>.12))
