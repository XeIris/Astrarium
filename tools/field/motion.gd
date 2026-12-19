extends RefCounted

const Ground := preload("res://tools/field/ground.gd")
const Step := preload("res://tools/field/step.gd")
const UP := Vector3.UP
const WALK := 1.15
const BRISK := 1.70
const RUN := 3.05
const SPRINT := 4.15
const PREPARE := .19
const FLIGHT := .68
const RECOVER := .32
const MOUNT := .62
const CLIMB_TIME := 4.5
const CLIMB_END := MOUNT*2.+CLIMB_TIME

var feet: Array[Step] = [Step.new(1.),Step.new(-1.)]
var pos := Vector3.ZERO
var yaw := 0.
var speed := 0.
var period := .48
var phase := 1.16
var time := 0.
var drive := 0.
var stride := 0.
var acceleration := 0.
var turn := 0.
var crouch := 0.
var pitch := 0.
var settled := true
var stopping := false
var jump := -1.
var takeoff_pos := Vector3.ZERO
var leading := 0
var air := 0.
var braking := 0.
var compression := 0.
var launch := 0.
var jump_from: Array[Transform3D] = []
var jump_flex := Vector2.ZERO
var hand_open := Vector2.ZERO
var climb := -1.
var approach := false
var descend := false
var climbing := 0.
var level := 0.
var entry := Vector3.ZERO
var entry_yaw := 0.
var palm := [Vector3.ZERO,Vector3.ZERO]
var grip := Vector2.ZERO

func _init(start := 0.) -> void:
	pos.z = start
	pos.y = Ground.height(pos.x,pos.z)
	for foot in feet: foot.reset(pos,yaw)

func on_ladder() -> bool:
	return climb>=0.

func near_ladder() -> bool:
	return absf(pos.x)<.46 and (absf(pos.z-Ground.BASE)<.68 or absf(pos.z-Ground.TOP)<.68)

func label() -> String:
	if approach: return "Line up"
	if on_ladder(): return "Climb down" if descend else "Climb up"
	if jump>=0.:
		if jump<PREPARE: return "Push off"
		if jump<PREPARE+FLIGHT: return "Jump" if air<.5 else "Fall"
		return "Land"
	if crouch>.45: return "Crouch walk" if speed>.1 else "Crouch"
	if absf(turn)>.45: return "Turn"
	if stopping and not settled: return "Brake"
	if speed>.2 and Ground.steep(pos.z): return "Steps"
	if speed>3.6: return "Sprint"
	if speed>2.3: return "Run"
	if speed>1.43: return "Brisk walk"
	if speed>.03: return "Walk"
	return "Idle"

func advance(dt: float, wish: Vector3, pace: float, low: bool, leap: bool, mount: bool) -> void:
	time += dt
	if mount and near_ladder() and jump<0. and not on_ladder():
		approach = true
		descend = pos.z>Ground.BASE+.7
	var face_rail := false
	if approach:
		var at := Ground.TOP+.045 if descend else Ground.BASE-.045
		var delta := Vector3(-pos.x,0.,at-pos.z)
		face_rail = delta.length()<.054
		low = false
		leap = false
		wish = Vector3.ZERO if face_rail else delta.normalized()
		pace = minf(.94,delta.length()*4.)
		if face_rail and settled and absf(yaw)<.025:
			approach = false
			climb = 0.
			entry = pos
			entry_yaw = yaw
			for foot in feet: foot.anchor = foot.sole
	if on_ladder():
		_climb(dt)
		return
	if leap and jump<0. and crouch<.25:
		jump = 0.
		leading = 0 if sin(PI*(phase+PREPARE/period))<0. else 1
	var airborne := jump>=PREPARE and jump<PREPARE+FLIGHT
	var old_speed := speed
	var old_yaw := yaw
	stopping = wish.length_squared()<.01
	var steer := 0. if stopping else angle_difference(yaw,atan2(wish.x,wish.z))
	if face_rail: steer = angle_difference(yaw,0.)
	var rate := lerpf(4.4,3.4,smoothstep(.4,3.,speed))
	if airborne: rate = 1.2
	yaw = wrapf(yaw+clampf(steer,-rate*dt,rate*dt),-PI,PI)
	var goal := 0. if stopping else pace*clampf(1.-absf(steer)*.58,0.,1.)
	crouch = lerpf(crouch,float(low and jump<0.),1.-exp(-10.*dt))
	goal = minf(goal,lerpf(SPRINT,.86,crouch))
	var along := Basis(UP,yaw).z
	var stairs := Ground.steep(pos.z) or Ground.steep(pos.z+along.z*speed*.235)
	if stairs: goal = minf(goal,1.19)
	# Shorten the approach on a cross-slope or a sustained tight turn.
	# Otherwise the outside boot gets left behind the rotating hip.
	if pos.z>Ground.HILLS-1. and pos.z<Ground.FLAT+.4:
		goal = minf(goal,2.24)
	goal = minf(goal,lerpf(SPRINT,2.02,smoothstep(.27,.73,absf(turn))))
	var force := 8. if goal<speed else 5.4
	speed = move_toward(speed,goal,dt*(1.2 if airborne else force))
	var previous := pos
	pos = Ground.limit(pos+along*(.5*(speed+old_speed)*dt),pos.z)
	speed = minf(speed,2.*pos.distance_to(previous)/dt)
	if speed<.005 and absf(steer)<.02: stopping = true
	var smooth := 1.-exp(-10.*dt)
	turn = lerpf(turn,clampf(angle_difference(old_yaw,yaw)/(4.*dt),-1.,1.),smooth)
	acceleration = lerpf(acceleration,clampf((speed-old_speed)/(6.*dt),-1.,1.),smooth)
	braking = lerpf(braking,float(stopping and not settled),1.-exp(-6.*dt))
	drive = lerpf(drive,smoothstep(1.71,2.92,speed),smooth)
	stride = lerpf(stride,smoothstep(.0,.94,speed),smooth)
	var next := lerpf(.494,.390,smoothstep(WALK,BRISK,speed))
	next = lerpf(next,.32,drive)-.032*smoothstep(RUN,SPRINT,speed)
	if stairs and speed>.95 and speed<1.4: next = Ground.DEPTH/speed
	period = lerpf(period,next,smooth)
	var front := pos+along*.35
	var back := pos-along*.35
	var slope := Ground.height(front.x,front.z)-Ground.height(back.x,back.z)
	pitch = lerpf(pitch,clampf(slope,-.22,.22),smooth)
	if not airborne:
		var deck := Ground.support(pos.x,pos.z)
		pos.y = lerpf(pos.y,deck,1.-exp(-25.*dt))
		_walk(dt,steer)
	if jump>=0.: _jump(dt)

func _walk(dt: float, steer: float) -> void:
	if settled and (speed>.005 or absf(steer)>.02):
		settled = false
		phase = 1.16 if steer>=0. else .16
	if settled: return
	var closing := speed<.025 and absf(steer)<.02
	var rate := 1./(.315 if speed<.14 else period)
	var forward := cos(yaw)
	if Ground.steep(pos.z) and speed>1. and absf(forward)>.92:
		# Ease the cadence into one step per tread before the first lip.
		var ideal := (pos.z-Ground.FIRST)*signf(forward)/Ground.DEPTH
		var error := wrapf(ideal-phase,-.5,.5)
		rate *= 1.+clampf(error*1.16,-.22,.22)
	phase = fposmod(phase+dt*rate,2.)
	settled = closing
	for i in 2:
		var foot := feet[i]
		var t := fposmod(phase+i,2.)
		var aim := pos+Basis(UP,yaw).x*foot.side*(.107+.043*crouch)
		var rest := Ground.plant(Ground.landing(aim,pos.z),yaw)
		if closing and foot.planted and foot.anchor.origin.distance_to(rest.origin)<.044 and foot.anchor.basis.z.dot(rest.basis.z)>.94:
			foot.sole = foot.anchor
			foot.flex = 0.
			foot.release = 1.16
			continue
		settled = false
		foot.advance(t,pos,yaw,speed,period,drive,stride,stopping,crouch)

func _jump(dt: float) -> void:
	var prior := jump
	jump += dt
	air = clampf((jump-PREPARE)/FLIGHT,0.,1.)
	var after := jump-PREPARE-FLIGHT
	compression = sin(PI*smoothstep(0.,PREPARE,jump))
	compression += sin(PI*clampf(after/RECOVER,0.,1.))
	launch = smoothstep(.035,.30,jump)*(1.-smoothstep(-.12,.24,after))
	if prior<PREPARE and jump>=PREPARE:
		takeoff_pos = pos
		jump_from = [feet[0].sole,feet[1].sole]
		jump_flex = Vector2(feet[0].flex,feet[1].flex)
	if jump<PREPARE: return
	if prior<PREPARE+FLIGHT:
		var axes := Basis(UP,yaw)
		var landing := Ground.limit(pos+axes.z*speed*FLIGHT*(1.-air),pos.z)
		var floor_y := Ground.support(landing.x,landing.z)
		pos.y = lerpf(takeoff_pos.y,floor_y,air)+.5*9.81*FLIGHT*FLIGHT*air*(1.-air)
		for i in 2:
			var foot := feet[i]
			var lead := i==leading
			var split := (.24 if lead else -.158)*stride
			var land := Ground.plant(Ground.landing(landing+axes*Vector3(.087*foot.side,0.,split),pos.z),yaw)
			var crest := sin(PI*air)
			var tuck := Vector3(.103*foot.side,.108+.157*crest,.134+.163*air)
			if not lead: tuck = Vector3(.117*foot.side,.182+.135*crest,-.385+.115*air)
			var lifted := Transform3D(axes*Basis(Vector3.RIGHT,.25-.24*air if lead else 1.11-.22*air),pos+axes*tuck)
			var release := smoothstep(0.,.46,air)
			var settle := smoothstep(.42,1.,air)
			var start := jump_from[i].translated(pos-takeoff_pos)
			var foot_roll := (0. if lead else .51*stride)
			var finish := foot.roll_sole(land,foot_roll).translated(pos-Vector3(landing.x,floor_y,landing.z))
			foot.sole = start.interpolate_with(lifted,release).interpolate_with(finish,settle)
			foot.flex = jump_flex[i]*(1.-release)+foot_roll*settle
			foot.planted = false
			foot.approach = 0.
			if air>=1.:
				foot.anchor = land
				foot.release = 1. if not lead else lerpf(1.12,.6,drive)
				foot.strike = 0.
				foot.push = foot_roll
				foot.planted = true
				phase = float(leading)
				settled = false
	if after>=RECOVER: jump = -1.

func _climb(dt: float) -> void:
	climb += dt
	var t := CLIMB_END-climb if descend else climb
	var align := smoothstep(0.,MOUNT,climb)
	speed = 0.
	turn = 0.
	acceleration = 0.
	drive *= exp(-dt*8.)
	stride *= exp(-dt*8.)
	crouch *= exp(-dt*8.)
	pitch = 0.
	climbing = smoothstep(.0,MOUNT,t)*(1.-smoothstep(CLIMB_END-MOUNT,CLIMB_END,t))
	level = clampf((t-MOUNT)/CLIMB_TIME,0.,1.)*(Ground.STEPS+1)
	# The hips follow the average support level with a small lateral
	# transfer once the leading foot has taken weight.
	var rung := clampf(level-.88,0.,Ground.STEPS)
	var center := Vector3(-.043*sin(PI*level),Ground.LIFT*rung,Ground.BASE+Ground.RUN*rung)
	center.z += .32*smoothstep(7.9,9.,level)-.082*climbing
	pos = entry.lerp(center,align)
	yaw = lerp_angle(entry_yaw,0.,align)
	for i in 2:
		var foot := feet[i]
		var n := floori((level-i)*.5)*2+i
		var u := clampf(level-n,0.,1.)
		var start := Ground.rung(n-1,foot.side)
		var end := Ground.rung(n+1,foot.side)
		var step := start.lerp(end,smoothstep(.35,1.,u))
		step.y = lerpf(start.y,end.y,smoothstep(.0,.73,u))+.058*pow(sin(PI*u),2.)
		step.z -= .144*pow(sin(PI*pow(u,.9)),2.)
		foot.sole = foot.anchor.interpolate_with(Transform3D(Basis.IDENTITY,step),align)
		foot.flex = 0.
		foot.planted = u>=1. or u<=0.
		# Reach with the hand opposite the rising knee.
		var hand_level := level+.25
		var a := floori((hand_level-1+i)*.5)*2+1-i
		var v := clampf(hand_level-a,0.,1.)
		hand_open[i] = sin(PI*v)
		var h := lerpf(maxf(a-1,0.),a+1,smoothstep(0.,1.,v))
		palm[i] = Vector3(.308*foot.side,1.138+h*Ground.LIFT,Ground.BASE+.207+h*Ground.RUN-.085*sin(PI*v))
		grip[i] = smoothstep(.12+i*.14,MOUNT,t)*(1.-smoothstep(6.25+i*.43,7.95+i*.43,level))
	if climb>=CLIMB_END:
		climb = -1.
		settled = true
		for foot in feet: foot.reset(pos,yaw)
