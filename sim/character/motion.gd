extends RefCounted

const Ladder := preload("res://sim/character/ladder.gd")
const Grasp := preload("res://sim/character/grasp.gd")
const Brake := preload("res://sim/character/brake.gd")
const Step := preload("res://sim/character/step.gd")
const Carry := preload("res://sim/character/carry.gd")
const Burden := preload("res://sim/character/burden.gd")
const UP := Vector3.UP
const WALK := 1.15
const BRISK := 1.70
const RUN := 3.05
const SPRINT := 4.15
## Flat out with room to run, which only a place without walls has.
const DASH := 5.6
# Seconds per step at a walk. Two steps are one cycle of the studio clip.
const WALK_PERIOD := .5
const PREPARE := .19
const FLIGHT := .68
const RECOVER := .46
const MOUNT := .62
const HANDOFF_SPAN := 2.2
const HANDOFF_DURATION := HANDOFF_SPAN*2.3
const CLIMB_TIME := .5*(Ladder.STEPS+1+HANDOFF_DURATION-HANDOFF_SPAN)
const CLIMB_END := MOUNT*2.+CLIMB_TIME

var ground: Footing
var feet: Array[Step] = []
var pos := Vector3.ZERO
var yaw := 0.
var speed := 0.
var period := .48
var phase := 1.16
var time := 0.
var drive := 0.
var sprint := 0.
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
var brace := Brake.new()
var plant_load := 0.
var look_turn := 0.
var push_off := 0.
var brace_side := 0.
var compression := 0.
var impact := 0.
var follow := 0.
var load_scale := 0.
var bank := 0.
var launch := 0.
var jump_from: Array[Transform3D] = []
var jump_flex := Vector2.ZERO
var hand_open := Vector2.ZERO
var hold := Vector2.ZERO
var spread := Vector2.ZERO
var contact := [Vector3.ZERO,Vector3.ZERO]
var climb := -1.
var approach := false
var descend := false
var vertical := false
var climbing := 0.
var level := 0.
var entry := Vector3.ZERO
var entry_yaw := 0.
var palm := [Vector3.ZERO,Vector3.ZERO]
var grip := Vector2.ZERO
var palm_basis := [Basis.IDENTITY,Basis.IDENTITY]
var withdraw := Vector2.ZERO
## Her helmet while it is in her hand, or null.
var carry: Carry = null
## What she carries by its mast in her right hand, or null.
var burden: Burden = null

func _init(start := 0., on: Footing = null) -> void:
	ground = on if on!=null else Footing.new()
	brace.ground = ground
	feet = [Step.new(1.,ground),Step.new(-1.,ground)]
	stand(Vector3(0.,0.,start),0.)

# Put her somewhere, at rest.
func stand(at: Vector3, heading: float) -> void:
	pos = Vector3(at.x,ground.height(at.x,at.z),at.z)
	yaw = heading
	# A stop half made would go on from where it began.
	brace.active = false
	jump = -1.
	launch = 0.
	impact = 0.
	follow = 0.
	compression = 0.
	speed = 0.
	for foot in feet: foot.reset(pos,yaw)

## Go on walking in another place whose floor is the same where she is.
func move_to(on: Footing) -> void:
	ground = on
	brace.ground = on
	for foot in feet: foot.ground = on

## Go on as she was in another place's metres, which `by` turns these into.
func recast(by: Transform3D, on: Footing) -> void:
	var turned := by.basis.get_euler().y
	pos = by*pos
	yaw = wrapf(yaw+turned,-PI,PI)
	for foot in feet:
		foot.sole = by*foot.sole
		foot.anchor = by*foot.anchor
		foot.target = by*foot.target
	brace.recast(by)
	takeoff_pos = by*takeoff_pos
	for i in jump_from.size(): jump_from[i] = by*jump_from[i]
	move_to(on)

# Slide the whole stance along the deck without a step.
func shift(by: Vector3) -> void:
	pos += by
	for foot in feet:
		foot.sole.origin += by
		foot.anchor.origin += by
		foot.target.origin += by

func on_ladder() -> bool:
	return climb>=0.

func near_ladder() -> bool:
	return _beside(ground.ladder) or _beside(ground.incline)

func _beside(foot: Variant) -> bool:
	if foot==null: return false
	return absf(pos.x-foot.x)<.46 and pos.z>foot.z-.68 and pos.z<foot.z+Ladder.TOP+.68

func _foot() -> Vector3:
	return ground.ladder if vertical else ground.incline

func label() -> String:
	if approach: return "Line up"
	if on_ladder(): return "Climb down" if descend else "Climb up"
	if jump>=0.:
		if jump<PREPARE: return "Push off"
		if jump<PREPARE+FLIGHT: return "Jump" if air<.5 else "Fall"
		return "Land"
	if crouch>.45: return "Crouch walk" if speed>.1 else "Crouch"
	if brace.active: return "Pivot" if brace.reversing else "Hard stop"
	if absf(turn)>.45: return "Turn"
	if stopping and not settled: return "Brake"
	if speed>.2 and ground.steep(pos): return "Steps"
	if speed>3.6: return "Sprint"
	if speed>2.3: return "Run"
	if speed>1.43: return "Brisk walk"
	if speed>.03: return "Walk"
	return "Idle"

func advance(dt: float, wish: Vector3, pace: float, low: bool, leap: bool, mount: bool) -> void:
	time += dt
	if carry!=null:
		carry.advance(dt)
		if carry.laid<0. or carry.busy(): wish = Vector3.ZERO
		if carry.done():
			carry = null
			grip = Vector2.ZERO
			hold = Vector2.ZERO
	if burden!=null:
		burden.advance(dt)
		if burden.busy(): wish = Vector3.ZERO
		pace = minf(pace,Burden.PACE)
	if mount and near_ladder() and jump<0. and not on_ladder() and not brace.active:
		approach = true
		vertical = _beside(ground.ladder)
		descend = pos.z>=_foot().z+Ladder.TOP-.01
	var face_rail := false
	if approach:
		var bottom := Ladder.APRON if vertical else 0.
		var at := _foot()+Vector3.BACK*(Ladder.TOP+.045 if descend else bottom-.045)
		var delta := Vector3(at.x-pos.x,0.,at.z-pos.z)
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
	if leap and jump<0. and crouch<.25 and not brace.active:
		jump = 0.
		leading = 0 if sin(PI*(phase+PREPARE/period))<0. else 1
	if wish!=Vector3.ZERO and jump<0.:
		var way := ground.willing(pos,wish.normalized())
		# Before what is too steep she turns to face it, and stands.
		if way==Vector3.ZERO: pace = 0.
		else: wish = way
	var airborne := jump>=PREPARE and jump<PREPARE+FLIGHT
	var old_speed := speed
	var old_yaw := yaw
	stopping = wish.length_squared()<.01
	var steer := 0. if stopping else angle_difference(yaw,atan2(wish.x,wish.z))
	if face_rail: steer = angle_difference(yaw,0.)
	# Two steps cannot stop a dash: it slows to a sprint first, still going straight on.
	var over := speed>SPRINT+.05 and (stopping or absf(steer)>2.4)
	if over: steer = 0.
	if not brace.active and not approach and jump<0. and speed>2.65 and not over and (stopping or absf(steer)>2.68):
		brace.begin(pos,yaw,speed,phase,period,not stopping)
	if brace.active and not brace.reversing and not stopping and brace.time<brace.contact-.14:
		if absf(steer)>2.68: brace.reverse()
		elif absf(steer)<.55: brace.active = false
	if brace.active:
		_stop(dt)
		return
	plant_load *= exp(-9.*dt)
	look_turn *= exp(-14.*dt)
	push_off *= exp(-3.8*dt)
	var rate := lerpf(4.4,3.4,smoothstep(.4,3.,speed))
	if airborne: rate = 1.2
	if burden!=null: rate = minf(rate,Burden.STEER)
	yaw = wrapf(yaw+clampf(steer,-rate*dt,rate*dt),-PI,PI)
	var most := maxf(pace,SPRINT)
	var goal := 0. if stopping or over else pace*clampf(1.-absf(steer)*.58,0.,1.)
	crouch = lerpf(crouch,float(low and jump<0.),1.-exp(-10.*dt))
	goal = minf(goal,lerpf(most,.86,crouch))
	var along := Basis(UP,yaw).z
	# From as far off as it takes to slow down for them.
	var stairs := ground.steep(pos) or ground.steep(pos+along*maxf(speed*.235,(speed*speed-1.4)/16.))
	if stairs: goal = minf(goal,1.19)
	# Shorten the approach on a cross-slope or a sustained tight turn.
	# Otherwise the outside boot gets left behind the rotating hip.
	if ground.rough(pos):
		goal = minf(goal,lerpf(2.24,1.30,smoothstep(.08,.22,-pitch)))
	# Uphill the steps shorten, down to a climber's.
	goal = minf(goal,lerpf(most,1.05,smoothstep(.20,.62,ground.grade(pos,along))))
	goal = minf(goal,lerpf(most,2.02,smoothstep(.27,.73,absf(turn))))
	# Slow down for the edge of the deck, or the wall stops a sprint dead.
	var room := ground.room(pos,along,1.7 if most<=SPRINT else 3.4)
	goal = minf(goal,sqrt(11.*maxf(0.,room)))
	var force := (13. if over else 8.) if goal<speed else 5.4+5.6*push_off
	speed = move_toward(speed,goal,dt*(1.2 if airborne else force))
	var previous := pos
	pos = ground.limit(pos+along*(.5*(speed+old_speed)*dt),pos)
	speed = minf(speed,2.*pos.distance_to(previous)/dt)
	if speed<.005 and absf(steer)<.02: stopping = true
	var smooth := 1.-exp(-10.*dt)
	turn = lerpf(turn,clampf(angle_difference(old_yaw,yaw)/(4.*dt),-1.,1.),smooth)
	acceleration = lerpf(acceleration,clampf((speed-old_speed)/(6.*dt),-1.,1.),smooth)
	braking = lerpf(braking,float(stopping and not settled),1.-exp(-6.*dt))
	drive = lerpf(drive,smoothstep(1.71,2.92,speed),smooth)
	sprint = lerpf(sprint,smoothstep(RUN,SPRINT,speed),smooth)
	stride = lerpf(stride,smoothstep(.0,.94,speed),smooth)
	var next := lerpf(WALK_PERIOD,.42,smoothstep(WALK,BRISK,speed))
	next = lerpf(next,.335,drive)-.032*smoothstep(RUN,SPRINT,speed)-.018*smoothstep(SPRINT,DASH,speed)
	if stairs and speed>.95 and speed<1.4: next = Footing.DEPTH/speed
	period = lerpf(period,next,smooth)
	var front := pos+along*.35
	var back := pos-along*.35
	var slope := ground.height(front.x,front.z)-ground.height(back.x,back.z)
	if not ground.sloped(pos): slope = 0.
	pitch = lerpf(pitch,clampf(slope,-.22,.22),smooth)
	var across := Basis(UP,yaw).x*.17
	var cross_slope := ground.height(pos.x+across.x,pos.z+across.z)-ground.height(pos.x-across.x,pos.z-across.z)
	bank = lerpf(bank,clampf(cross_slope,-.12,.12),smooth)
	if not airborne:
		var deck := ground.support(pos.x,pos.z)
		pos.y = lerpf(pos.y,deck,1.-exp(-25.*dt))
		_walk(dt,steer)
	if jump>=0.: _jump(dt)

func _stop(dt: float) -> void:
	brace.advance(dt)
	var after := brace.time-brace.contact
	var axes := Basis(UP,brace.heading)
	var old := pos
	pos = ground.limit(brace.entry+axes.z*brace.travel(brace.time),old)
	pos.y = lerpf(old.y,ground.support(pos.x,pos.z),1.-exp(-25.*dt))
	speed = Vector2(pos.x-old.x,pos.z-old.z).length()/dt
	var u := smoothstep(maxf(-.22,brace.request-brace.contact),.012,after)
	yaw = wrapf(brace.heading+brace.spin*(.52*u+2.55*brace.pivot),-PI,PI)
	phase = fposmod(brace.phase+minf(brace.time,brace.contact)/brace.period+maxf(0.,after)/Brake.PIVOT,2.)
	var smooth := 1.-exp(-14.*dt)
	stopping = true
	turn = lerpf(turn,.64*brace.anticipation,smooth)
	acceleration = lerpf(acceleration,-smoothstep(.0,.8,speed),smooth)
	plant_load = brace.load_amount
	look_turn = brace.anticipation
	push_off = brace.rebound
	brace_side = feet[brace.outside].side
	braking = lerpf(braking,1.,smooth)
	drive = lerpf(drive,smoothstep(1.71,2.92,speed),smooth)
	sprint = lerpf(sprint,smoothstep(RUN,SPRINT,speed),smooth)
	stride = lerpf(stride,smoothstep(.0,1.7,speed),smooth)
	period = Brake.PIVOT
	for i in 2:
		var foot := feet[i]
		var t := fposmod(phase+i,2.)
		if after>=0. and i==brace.outside:
			if not foot.planted: brace.plants[i] = foot.target
			foot.planted = true
			foot.anchor = brace.plants[i]
			foot.release = 1. if brace.reversing else 1.12
			foot.strike = 0.
			if brace.reversing:
				brace.swivel(foot)
			else:
				foot.sole = foot.anchor
				foot.flex = 0.
				foot.push = 0.
				foot.rate = 0.
			continue
		foot.advance(t,pos,yaw,speed,period,drive,stride,true,crouch,brace.target(i))
		if i!=brace.outside and t<1.01 and foot.planted: foot.release = 1.06

func _walk(dt: float, steer: float) -> void:
	if settled and (speed>.005 or absf(steer)>.02):
		settled = false
		phase = 1.16 if steer>=0. else .16
	if settled: return
	var closing := speed<.025 and absf(steer)<.02
	var rate := 1./(.315 if speed<.14 else period)
	var forward := cos(yaw)
	if ground.steep(pos) and speed>1. and absf(forward)>.92:
		# Ease the cadence into one step per tread before the first lip.
		var ideal := (pos.z-ground.first)*signf(forward)/Footing.DEPTH
		var error := wrapf(ideal-phase,-.5,.5)
		rate *= 1.+clampf(error*1.16,-.22,.22)
	phase = fposmod(phase+dt*rate,2.)
	settled = closing
	for i in 2:
		var foot := feet[i]
		var t := fposmod(phase+i,2.)
		var aim := pos+Basis(UP,yaw).x*foot.side*(Step.STANCE+.043*crouch)
		var rest := ground.plant(ground.landing(aim,pos),yaw)
		if closing and foot.planted and foot.anchor.origin.distance_to(rest.origin)<.044 and foot.anchor.basis.z.dot(rest.basis.z)>.94:
			foot.sole = foot.anchor
			foot.flex = 0.
			foot.release = 1.2
			foot.push = 0.
			foot.rate = 0.
			continue
		settled = false
		foot.advance(t,pos,yaw,speed,period,drive,stride,stopping,crouch,Transform3D.IDENTITY,steer)

func _jump(dt: float) -> void:
	var prior := jump
	jump += dt
	air = clampf((jump-PREPARE)/FLIGHT,0.,1.)
	var after := jump-PREPARE-FLIGHT
	compression = sin(PI*smoothstep(0.,PREPARE,jump))
	# Impact reaches the knees first. The chest continues down for
	# another few frames before the body recovers over the next step.
	impact = load_scale*(1.-pow(1.-clampf(after/.107,0.,1.),2.))*(1.-smoothstep(.107,.383,after))
	follow = load_scale*smoothstep(.011,.159,after)*(1.-smoothstep(.159,RECOVER,after))
	compression += impact
	launch = smoothstep(.035,.30,jump)*(1.-smoothstep(-.12,.24,after))
	if prior<PREPARE and jump>=PREPARE:
		takeoff_pos = pos
		jump_from = [feet[0].sole,feet[1].sole]
		jump_flex = Vector2(feet[0].flex,feet[1].flex)
	if jump<PREPARE: return
	if prior<PREPARE+FLIGHT:
		var axes := Basis(UP,yaw)
		var landing := ground.limit(pos+axes.z*speed*FLIGHT*(1.-air),pos)
		var floor_y := ground.support(landing.x,landing.z)
		var fall_speed := .5*9.81*FLIGHT+(takeoff_pos.y-floor_y)/FLIGHT
		load_scale = clampf(.23*fall_speed+.062*speed,.56,1.18)
		pos.y = lerpf(takeoff_pos.y,floor_y,air)+.5*9.81*FLIGHT*FLIGHT*air*(1.-air)
		for i in 2:
			var foot := feet[i]
			var lead := i==leading
			var split := (.24 if lead else -.158)*stride
			var land := ground.plant(ground.landing(landing+axes*Vector3(lerpf(.085,.045,stride)*foot.side,0.,split),pos),yaw)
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
			foot.flex = jump_flex[i]*(1.-release)+Step.bend(foot_roll)*settle
			foot.planted = false
			foot.approach = 0.
			if air>=1.:
				foot.anchor = land
				foot.release = 1. if not lead else lerpf(1.2,.6,drive)
				foot.strike = 0.
				foot.push = foot_roll
				foot.rate = 0.
				foot.planted = true
				phase = float(leading)
				settled = false
	if after>=RECOVER: jump = -1.

# Integrate a slower cadence over the last two steps. The short
# ramps keep the hips moving continuously in either direction.
func _climb_progress(t: float) -> float:
	const RAMP := .8
	var steps := (t-MOUNT)*2.
	var x := clampf(steps-6.4,0.,HANDOFF_DURATION+RAMP)
	var ramp_in := maxf(0.,RAMP-x)
	var ramp_out := maxf(0.,x-HANDOFF_DURATION)
	var delay := x-.5*RAMP+(ramp_in*ramp_in-ramp_out*ramp_out)/(2.*RAMP)
	return steps-delay*(1.-HANDOFF_SPAN/HANDOFF_DURATION)

func _climb(dt: float) -> void:
	climb += dt
	var t := CLIMB_END-climb if descend else climb
	var align := smoothstep(0.,MOUNT,climb)
	speed = 0.
	turn = 0.
	acceleration = 0.
	drive *= exp(-dt*8.)
	sprint *= exp(-dt*8.)
	stride *= exp(-dt*8.)
	crouch *= exp(-dt*8.)
	pitch = 0.
	bank = 0.
	braking *= exp(-dt*9.)
	climbing = smoothstep(.0,MOUNT,t)*(1.-smoothstep(CLIMB_END-MOUNT,CLIMB_END,t))
	var progress := _climb_progress(t)
	level = clampf(progress,0.,Ladder.STEPS+1)
	# The hips follow the average support level with a small lateral
	# transfer once the leading foot has taken weight.
	var rung := clampf(level-.88,0.,Ladder.STEPS)
	var center := Vector3(-.043*sin(PI*level),Ladder.LIFT*rung,Ladder.RUN*rung)
	center.z += .32*smoothstep(7.9,9.,level)-.082*climbing
	if vertical:
		center.y = Ladder.LIFT*clampf(level-1.16,0.,Ladder.STEPS)
		center.y = lerpf(center.y,Ladder.HIGH,smoothstep(8.,9.,level))
		center.z = Ladder.APRON+.068*climbing
		center.z = lerpf(center.z,Ladder.TOP,.68*smoothstep(7.02,8.94,level)+.32*smoothstep(8.24,9.,level))
		center.z -= .076*smoothstep(7.52,7.85,level)*(1.-smoothstep(7.85,8.18,level))
	pos = entry.lerp(_foot()+center,align)
	yaw = lerp_angle(entry_yaw,0.,align)
	for i in 2:
		var foot := feet[i]
		var n := floori((level-i)*.5)*2+i
		var u := clampf(level-n,0.,1.)
		var start := Ladder.rung(n-1,foot.side,vertical)
		var end := Ladder.rung(n+1,foot.side,vertical)
		var step := start.lerp(end,smoothstep(.35,1.,u))
		step.y = lerpf(start.y,end.y,smoothstep(.0,.73,u))+.058*pow(sin(PI*u),2.)
		step.z -= .144*pow(sin(PI*pow(u,.9)),2.)
		if vertical:
			# Withdraw before lifting past the next rung. Land from above
			# even on the last long step over the edge of the deck.
			var retreat := minf(minf(start.z,end.z),Ladder.WALL-.294)
			step.z = lerpf(start.z,retreat,smoothstep(0.,.24,u))
			step.z = lerpf(step.z,end.z,smoothstep(.61,1.,u))
			step.y = lerpf(start.y,end.y,smoothstep(.19,.74,u))+.047*pow(sin(PI*u),2.)
			if n==Ladder.STEPS:
				step.z = lerpf(start.z,end.z,smoothstep(.08,.95,u))
				step.y = lerpf(start.y,end.y,smoothstep(0.,.56,u))+.09*pow(sin(PI*u),2.)
			foot.approach = 1.-smoothstep(.12,.33,u)+smoothstep(.72,.96,u)
		foot.sole = foot.anchor.interpolate_with(Transform3D(Basis.IDENTITY,_foot()+step),align)
		foot.flex = 0.
		foot.planted = u>=1. or u<=0.
		_climb_hand(i,t,progress)
	if climb>=CLIMB_END:
		climb = -1.
		settled = true
		for foot in feet: foot.reset(pos,yaw)

func _climb_hand(i: int, t: float, progress: float) -> void:
	var side := feet[i].side
	var hand_level := minf(level+.17*smoothstep(0.,.7,level),7.+i)
	var a := floori((hand_level-1+i)*.5)*2+1-i
	var v := clampf(hand_level-a,0.,1.)
	var h := lerpf(maxf(a-1,0.),a+1,smoothstep(.116,.884,v))
	var rail := _foot()+Ladder.rail(side,vertical,h if vertical else h-.30)
	# Stagger the transfer to the landing posts so the other hand
	# carries the load. Reverse the same contacts on descent.
	var transfer := clampf((progress-6.81)/.826 if i==0 else (progress-7.61)/.83,0.,1.)
	var post := smoothstep(.20,.82,transfer)
	hand_open[i] = pow(maxf(sin(PI*v),sin(PI*transfer)),2.)
	var mount_time := t-.067*i
	var release := progress-(8.411 if i==0 else 9.02)
	grip[i] = smoothstep(.0,.46,mount_time)*(1.-smoothstep(.20,1.26 if i==0 else 1.14,release))
	contact[i] = rail.lerp(_foot()+Ladder.landing_hold(side,vertical),post)
	# Swivel about the cylinder, keeping the grip centre fixed as
	# the palm turns to pass the inside edge of the rail.
	var swivel := Basis.IDENTITY
	if vertical:
		var turn_in := smoothstep(.60,.82,transfer)
		var swing := smoothstep(6.52+.85*i,6.97+.85*i,progress)*(1.-turn_in)
		var twist := (.97 if i==0 else 1.24)*swing
		if i==0:
			twist += .65*turn_in*(1.-smoothstep(7.65,8.35,progress))
			twist += .67*smoothstep(8.03,8.47,progress)
		swivel = Basis(UP,side*twist)
	var upright := post if i==1 else 0.
	palm_basis[i] = swivel*Grasp.grip_frame(side,vertical).slerp(Grasp.grip_frame(side,true),upright)
	palm[i] = contact[i]-swivel*Grasp.offset(side,vertical).lerp(Grasp.offset(side,true),upright)
	withdraw[i] = smoothstep(.044,.27,release)
	var free := maxf(hand_open[i],1.-smoothstep(.23,.55,mount_time))
	free = maxf(free,smoothstep(0.,.38,release))
	hold[i] = 1.-smoothstep(.002,.32,free)
	spread[i] = (1.-hold[i])*(1.-smoothstep(.34,.75,free))
	var outside := smoothstep(.10,.48,free)
	var back := smoothstep(.34,1.,free)
	palm[i] += swivel*Vector3(side*((.044+.005*withdraw[i])*outside-.009*back),0.,-.059*back)
	# The first hand clears the sloped rail above its tip or
	# passes between the body and the intermediate upright.
	if i==0:
		palm[i].z += (.34 if vertical else .29)*smoothstep(.18,.96,release)
		if not vertical:
			palm[i].y += .205*smoothstep(.22,.54,release)*(1.-smoothstep(.65,1.,release))
		else:
			palm[i].x -= .123*smoothstep(.14,.41,release)*(1.-smoothstep(.50,.86,release))
			palm[i].y -= .155*smoothstep(.06,.44,release)
			palm[i].z -= .036*smoothstep(.11,.27,release)*(1.-smoothstep(.25,.61,release))
	if vertical:
		var tuck := smoothstep(.155,.38,transfer)*(1.-smoothstep(.57,.79,transfer))
		var leave := smoothstep(.16,.285,transfer)*(1.-smoothstep(.31,.5,transfer))
		var arrive := smoothstep(.55,.69,transfer)*(1.-smoothstep(.69,.83,transfer))
		palm[i].x -= side*(.086 if i==0 else .105)*tuck
		if i==1: palm[i].y -= .177*smoothstep(.14,.365,transfer)*(1.-smoothstep(.51,.82,transfer))
		palm[i].z -= (.075 if i==0 else .077)*leave+.085*arrive
