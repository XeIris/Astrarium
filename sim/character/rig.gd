extends RefCounted

const Motion := preload("res://sim/character/motion.gd")
const Sitting := preload("res://sim/character/sitting.gd")
const Gait := preload("res://sim/character/gait.gd")
const Clearance := preload("res://sim/character/clearance.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const SOLE := .034
const SUFFIX := [".L",".R"]
# Limb radii at the bends, for the half joints that hold volume.
const KNEE_RADIUS := .032
const ELBOW_RADIUS := .010
const HIP_RADIUS := .050
const TOE_OUT := .10
## Which way a held arm's elbow points, out to its own side.
const POLE := Vector3(.34,-1.,-.75)

var skeleton: Skeleton3D
var rest := {}
var pose := {}
var names: Array[String] = []
var local: Transform3D
var foot := [Transform3D.IDENTITY,Transform3D.IDENTITY]
var breath := 0.
var weight := 0.
var glance := 0.
var lean := 0.
var cycle := 0.
var stride := 0.
var walk := 0.
var run := 0.
var still := 0.
var bob := 0.
var pelvis_drop := 0.
var knee_bend := Vector2.ZERO
# How far each joint has closed, 0 to 1, for the fold maps: knees, hips,
# elbows and shoulders, left then right.
var closed := PackedFloat32Array([0.,0.,0.,0.,0.,0.,0.,0.])
# How hard the back of each knee and the inside of each elbow is pressed.
var tight := PackedFloat32Array([0.,0.,0.,0.])
var lift := Vector2.ZERO
# Studio poses. A loop holds the slow idle motion so its ends meet.
var loop := false
var raised := Vector2.ZERO
# Share of the neck's bend that a helmet's ring holds back.
var collared := 0.
# Where her eyes turn, past where the head does, to meet what a posed figure looks at.
var regard := Vector2.ZERO

func _init(s: Skeleton3D) -> void:
	skeleton = s
	for i in s.get_bone_count():
		var name := String(s.get_bone_name(i))
		names.append(name)
		rest[name] = s.get_bone_global_rest(i)

func pivot(name: String) -> Vector3:
	return rest[name].origin

func place(name: String, basis: Basis, point: Vector3) -> void:
	pose[name] = Transform3D(basis,point-basis*pivot(name))

func chain(name: String, parent: String, basis: Basis) -> void:
	place(name,basis,pose[parent]*pivot(name))

func apply(m: Motion) -> void:
	local = Transform3D(Basis(Y,m.yaw),m.pos+Y*SOLE).affine_inverse()
	var clock := 0. if loop else m.time
	breath = 0. if loop else sin(clock*1.55)+.16*sin(clock*3.1-.4)
	cycle = PI*m.phase
	stride = m.stride*(1.-m.launch)
	# The leading foot picks a new gait phase on impact. Fade out
	# the old arm swing before that change and resume after contact.
	if m.jump>=0.:
		var after := m.jump-Motion.PREPARE-Motion.FLIGHT
		stride = m.stride*(1.-smoothstep(.01,.275,m.jump)*(1.-smoothstep(.0,.30,after)))
	walk = stride*(1.-m.drive)
	run = stride*m.drive
	still = (1.-m.stride)*(1.-m.climbing)*(1.-m.launch)
	if loop: still = 0.
	# Rest on one leg, then change over every few seconds.
	weight = tanh(2.6*sin(clock*.62+.55))*still*(1.-.7*m.crouch)
	glance = (.55*sin(.71*clock)+.45*sin(1.27*clock+.8))*still
	bob = sin(cycle)*stride
	var poise := m.carry.poise if m.carry!=null else 0.
	# On the title her weight is on the hip the helmet rests against.
	weight = lerpf(weight,-.80+.10*sin(clock*.52),poise)
	glance *= 1.-poise
	for i in 2:
		var base: Transform3D = local*m.feet[i].sole
		base.basis = base.basis*Basis(Y,m.feet[i].side*TOE_OUT*(1.-.75*m.drive)*(1.-m.climbing))
		foot[i] = base.translated_local(Y*(pivot("Foot"+SUFFIX[i]).y+SOLE))
	if m is Sitting: _sit(m)
	else:
		_torso(m)
		if m.carry!=null: m.carry.hold(pose.Pelvis,local,m)
		else:
			if m.burden!=null: m.burden.hold(pose.Chest,pivot("Chest"),local,m)
			_draw_in(m)
	for i in 2: _leg(m,i)
	# The arms clear both thighs, so the legs come first.
	for i in 2: _arm(m,i)
	# Convert global deformations once, in parent order.
	for i in names.size():
		var name := names[i]
		var transform: Transform3D = pose[name]*rest[name]
		var parent := skeleton.get_bone_parent(i)
		if parent>=0:
			var key := names[parent]
			transform = (pose[key]*rest[key]).affine_inverse()*transform
		skeleton.set_bone_pose(i,transform)

# Hip height that leaves this knee at the wanted bend over its foot.
func _stand(i: int, hip: Vector3, bend: float) -> float:
	var s: String = SUFFIX[i]
	var upper := pivot("Thigh"+s).distance_to(pivot("Shin"+s))
	var lower := pivot("Shin"+s).distance_to(pivot("Foot"+s))
	var span := upper*upper+lower*lower+2.*upper*lower*cos(bend)
	var flat := Vector2(foot[i].origin.x-hip.x,foot[i].origin.z-hip.z)
	return foot[i].origin.y+sqrt(maxf(.09,span-flat.length_squared()))-hip.y

func _torso(m: Motion) -> void:
	var climb := m.climbing
	var brace := m.plant_load
	var wind := m.look_turn
	var sprint := m.sprint*run
	var transfer := climb*sin(PI*(m.level+.16))
	var reach := climb*(m.hand_open.x-m.hand_open.y)
	# Pelvis. The hip over the loaded leg rides high, the swinging side
	# drops, and the leading side turns forward at heel strike.
	var strike := cos(cycle-.10)
	var list := .082*walk*sin(cycle+.30)+.072*run*sin(cycle-.30)+.072*weight
	var yaw := -(.098*walk+.128*run)*strike+.05*weight-.080*transfer
	var tilt := .045*walk+.125*run+.045*sprint+.28*m.crouch+.20*m.compression+.10*climb-.05*brace
	tilt += .018*stride*cos(2.*cycle-.6)
	var basis := Basis(Y,yaw)*Basis(Z,list+.38*m.bank)*Basis(X,tilt)
	var hips := pivot("Pelvis")
	var side := (.024*walk+.013*run)*sin(cycle-.04)+.034*weight
	side += .045*m.turn*stride-.052*wind-.044*m.bank
	# Fold back over the feet as the knees bend, or the body would topple.
	var balance := -.150*m.crouch-.095*m.compression+.016*run-.072*brace-.044*climb
	# She is quickest as the weight changes legs and slowest over one leg.
	var surge := .005*walk*sin(2.*(cycle-.44))
	var origin := Vector3(hips.x+side,0.,hips.z+balance+surge)
	var ground := 0.
	var share := 0.
	var upper := pivot("Thigh.L").distance_to(pivot("Shin.L"))
	var lower := pivot("Shin.L").distance_to(pivot("Foot.L"))
	# The ankle sits behind the heel strike by what the raised toe turns it.
	var ahead := maxf(0.,Motion.Step.reach(m.period*m.speed,0.)-.006)
	for i in 2:
		var hip: Vector3 = origin+basis*(pivot("Thigh"+SUFFIX[i])-hips)
		var u := fposmod(m.phase+i,2.)*.5
		var rest_load := clampf(.5+.62*weight*m.feet[i].side,.04,1.)
		var load := lerpf(rest_load,Gait.load_share(u)+.001,smoothstep(0.,.55,m.stride))
		var here := m.feet[i].anchor.origin.y
		var other := m.feet[1-i]
		var stand := _stand(i,hip,lerpf(.20,.06,rest_load))
		var step := here-m.pos.y+Gait.hips(u,upper,lower,pivot("Foot.L").y,ahead)
		step += Gait.give(u,other.anchor.origin.y-here,other.target.origin.y-here)
		ground += load*lerpf(stand,step,m.stride)
		share += load
	ground /= share
	# Running is a bounce: lowest at midstance, highest between footfalls.
	var free := hips.y-.020
	var bounce := free-.052-.018*sprint-.036*cos(TAU*(m.phase-.30))
	var height := lerpf(ground,bounce,m.drive*m.stride)
	height = lerpf(height,free-.030*m.air,m.launch)
	height = lerpf(height,hips.y-.075-.018*absf(transfer),climb)
	height -= .205*m.crouch+.135*m.compression+.075*brace+.024*m.impact+.039*m.braking*(1.-climb)
	height -= .080*absf(m.turn)*stride+.08*absf(m.pitch)*run
	if m.carry!=null: height -= .10*m.carry.stoop
	origin.y = height
	# Lower the pelvis to respect stance reach. The weight falls away
	# during swing so a retiring toe cannot drag the hips down.
	pelvis_drop = 0.
	for i in 2:
		var s: String = SUFFIX[i]
		var hip := pivot("Thigh"+s)
		var knee := pivot("Shin"+s)
		var length := hip.distance_to(knee)+knee.distance_to(pivot("Foot"+s))-.001
		var delta: Vector3 = foot[i].origin-origin-basis*(hip-hips)
		var leg_height := sqrt(maxf(0.,length*length-delta.x*delta.x-delta.z*delta.z))
		var held := 1. if m.feet[i].planted else m.feet[i].approach*(1.-m.launch)
		var clearance := delta.y+leg_height
		# Round the corner where the limit takes over.
		var margin := .004
		var over := pow(clampf(margin-clearance,0.,2.*margin),2)/(4.*margin)
		pelvis_drop = maxf(pelvis_drop,maxf(over,-clearance)*held)
	origin.y -= pelvis_drop
	place("Pelvis",basis,origin)
	# Aim the rib cage and head in body space, then share the turn over
	# the spine. Adding up offsets joint by joint lets the errors stack.
	lean = .030*walk+.200*run+.110*sprint+.13*m.acceleration*(1.-.4*m.drive)
	lean += .46*m.crouch+.34*m.compression+.30*m.follow+.10*m.launch
	lean += .62*maxf(0.,m.pitch)+.29*minf(0.,m.pitch)+.27*climb
	lean += .22*brace+.42*m.push_off+.05*absf(transfer)-.010*breath*(1.-stride)
	lean += .030*run*cos(2.*cycle-1.1)+.012*walk*cos(2.*cycle-.8)-.03*still
	# The shoulders turn against the hips and arrive a little after them.
	var twist := (.082*walk+.170*run)*cos(cycle-.46)
	twist += .069*m.turn+.41*wind+.09*glance-.045*weight+.10*transfer-.142*reach
	var tip := -.42*list*(1.-climb)-.168*m.turn*m.stride-.56*m.bank-.087*wind+.074*transfer+.067*reach
	if m.carry!=null:
		twist += -.06*m.carry.poise-.30*m.carry.stoop
		tip += .015*m.carry.poise+.24*m.carry.stoop
		lean += -.05*m.carry.poise+.40*m.carry.stoop
	var chest := Basis(Y,twist)*Basis(Z,tip)*Basis(X,lean)
	chain("Spine","Pelvis",basis.slerp(chest,.30))
	chain("Ribs","Spine",basis.slerp(chest,.66))
	chain("Chest","Ribs",chest)
	var nod := .20*lean+.02*still-.26*climb+.16*maxf(-m.pitch,0.)-.10*m.launch*(1.-m.air)
	nod += .020*stride*cos(2.*cycle-1.5)+.05*m.follow
	var look := .22*twist+.27*glance+.30*m.turn*m.stride+.50*wind
	var cock := .22*tip-.05*weight-.05*m.turn*m.stride+.015*bob
	if m.carry!=null:
		# Her face to whoever is looking, the last of the turn left to her eyes. Then
		# to the helmet, for as long as she is putting it down.
		var from: Vector3 = pose.Chest*pivot("Head")+Y*.09
		var to: Vector3 = local*m.carry.gaze-from
		var aim := atan2(to.x,to.z)
		look = lerpf(look,aim*.88,m.carry.poise)
		nod = lerpf(nod,-.045,m.carry.poise)
		cock = lerpf(cock,-.060,m.carry.poise)
		regard = Vector2(aim-look,-atan2(to.y,Vector2(to.x,to.z).length())-nod)*1.6
		var down: Vector3 = local*(m.carry.at*m.carry.MIDDLE)-from
		var watch: float = .75*m.carry.stoop
		look = lerpf(look,atan2(down.x,down.z)*.7,watch)
		nod = lerpf(nod,.42,watch)
	if m.burden!=null:
		# She watches what she sets down.
		look = lerpf(look,-.20,m.burden.stoop())
		nod = lerpf(nod,.95,m.burden.stoop())
	var head := Basis(Y,look)*Basis(Z,cock)*Basis(X,nod)
	head = chest.slerp(head,1.-collared)
	chain("Neck","Chest",chest.slerp(head,.48))
	chain("Head","Neck",head)

# The pan holds the hips and the backrest the ribs. The neck brings the eyes level.
func _sit(m: Sitting) -> void:
	var clock := m.time
	glance = 0.
	still = 1.
	weight = 0.
	pelvis_drop = 0.
	lean = -m.recline
	var turn := .16*m.look.x
	var basis := Basis(X,-m.recline-.10)
	place("Pelvis",basis,m.hips-Y*SOLE)
	var chest := Basis(Y,turn)*Basis(X,-m.recline+.016*sin(clock*1.55))
	chain("Spine","Pelvis",basis.slerp(chest,.34))
	chain("Ribs","Spine",basis.slerp(chest,.72))
	chain("Chest","Ribs",chest)
	var head := Basis(Y,.86*m.look.x+.02*sin(clock*.71))*Basis(X,-.72*m.look.y+.05+.010*sin(clock*1.1))
	head = chest.slerp(head,1.-collared)
	chain("Neck","Chest",chest.slerp(head,.55))
	chain("Head","Neck",head)

# Past the last rung the body, not a longer arm, closes the distance to a
# hand that is already holding the rail.
func _draw_in(m: Motion) -> void:
	if m.climbing<=0. and m.grip==Vector2.ZERO: return
	for pass_over in 4:
		var shift := Vector3.ZERO
		for i in 2:
			var held := smoothstep(.55,1.,m.grip[i])
			if held<=0.: continue
			var s: String = SUFFIX[i]
			var to: Vector3 = local*m.palm[i]-_collar(m,i,Vector3.ZERO)*pivot("UpperArm"+s)
			var arm := pivot("UpperArm"+s).distance_to(pivot("Forearm"+s))+pivot("Forearm"+s).distance_to(pivot("Hand"+s))
			# Start early and close gently, so the hips never jerk.
			var over := to.length()-arm+.030
			if over>0.: shift += to.normalized()*held*minf(over*over/.060,over-.015 if over>.030 else over)
		if shift.length()<.0002: return
		for name in ["Pelvis","Spine","Ribs","Chest","Neck","Head"]: pose[name].origin += shift

# The shoulder blade follows the arm: about a third of any lift past
# thirty degrees, and forward with a reach across the front.
func _collar(m: Motion, i: int, free: Vector3) -> Transform3D:
	var side := m.feet[i].side
	var s: String = SUFFIX[i]
	var held: float = m.grip[i]
	var chest: Transform3D = pose.Chest
	var aim := free
	if held>0.:
		var goal: Vector3 = (chest.affine_inverse()*(local*m.palm[i])-pivot("UpperArm"+s)).normalized()
		aim = goal if free==Vector3.ZERO else free.slerp(goal,held)
	var elevation := acos(clampf(-aim.y,-1.,1.))
	var shrug := .23*maxf(0.,elevation-.52)*smoothstep(.52,1.1,elevation)
	shrug += .010*breath*(1.-stride)+.030*m.follow-.025*m.impact+.018*run*side*sin(cycle+.3)-.05*weight*side*.5
	var forward := .22*clampf(aim.z,-.8,1.)+.05*held
	var collar := chest.basis*Basis(Y,-side*forward)*Basis(Z,side*shrug)
	lift[i] = shrug
	return Transform3D(collar,chest*pivot("Clavicle"+s)-collar*pivot("Clavicle"+s))

static func hinge(a: Vector3, b: Vector3, pole: Vector3, upper: float, lower: float) -> Vector3:
	var axis := (b-a).normalized()
	var length := maxf(.0001,a.distance_to(b))
	var along := (upper*upper-lower*lower+length*length)/(2.*length)
	return a+axis*along+pole.slide(axis).normalized()*sqrt(maxf(0.,upper*upper-along*along))

# Turn a bone from its bind direction to a new one, keeping its hinge
# axis on the given joint axis. A shortest arc would let the limb roll.
func _align(bind: Vector3, axis: Vector3, direction: Vector3, joint: Vector3) -> Basis:
	var along := bind.normalized()
	var across := axis.slide(along).normalized()
	var turn := joint.slide(direction).normalized()
	return Basis(turn,direction,turn.cross(direction))*Basis(across,along,across.cross(along)).transposed()

# A half joint takes half of the bend. Skin between two rigid bones cuts
# the corner, so deepen the joint front to back by what the corner loses.
# Every rest bone is axis-aligned, which keeps this scale free of shear.
func _half(name: String, a: Basis, b: Basis, at: Vector3, into: Vector3, out: Vector3, radius: float, depth: float) -> void:
	var bend := into.angle_to(out)
	var lost := 1.-cos(.5*bend)
	var corner := (into-out).normalized() if bend>.001 else Vector3.ZERO
	place(name,a.slerp(b,.5).scaled_local(Vector3(1.+.12*lost,1.,1.+depth*lost)),at+corner*radius*lost)

func _leg(m: Motion, i: int) -> void:
	var s: String = SUFFIX[i]
	var hip := pivot("Thigh"+s)
	var knee := pivot("Shin"+s)
	var ankle := pivot("Foot"+s)
	var pelvis: Transform3D = pose.Pelvis
	var a: Vector3 = pelvis*hip
	var upper := hip.distance_to(knee)
	var lower := knee.distance_to(ankle)
	var b: Vector3 = a+(foot[i].origin-a).limit_length(upper+lower-.0005)
	# The kneecap tracks over the toes, a little inside them when walking.
	var toe: Vector3 = foot[i].basis.z
	var pole := pelvis.basis.z.lerp(toe.slide(Y)+Z*.2,.5)
	pole += X*m.feet[i].side*(.02+.17*m.crouch+.21*m.climbing+.05*m.launch)
	pole = pole.lerp(toe,.48*m.plant_load)
	var k := hinge(a,b,pole,upper,lower)
	var down := (k-a).normalized()
	var shank := (b-k).normalized()
	knee_bend[i] = down.angle_to(shank)
	var joint := pole.slide((b-a).normalized()).normalized().cross((b-a).normalized())
	var thigh := _align(knee-hip,X,down,joint)
	var shin := _align(ankle-knee,X,shank,joint)
	place("Thigh"+s,thigh,a)
	place("Shin"+s,shin,k)
	closed[i] = smoothstep(.22,1.85,knee_bend[i])
	tight[i] = smoothstep(1.55,2.35,knee_bend[i])
	closed[2+i] = smoothstep(.18,1.45,(-pelvis.basis.y).angle_to(down)*signf(maxf(down.dot(pelvis.basis.z),0.)))
	_half("Knee"+s,thigh,shin,k,down,shank,KNEE_RADIUS,.7)
	_half("Hip"+s,pelvis.basis,thigh,a,-pelvis.basis.y,down,HIP_RADIUS,0.)
	place("Foot"+s,foot[i].basis,b)
	var ball := pivot("Toe"+s)-Y*(pivot("Toe"+s).y+SOLE-Motion.Step.AXIS)
	var toes := Basis(X,-m.feet[i].flex)
	pose["Toe"+s] = pose["Foot"+s]*Transform3D(toes,ball-toes*ball)

# Joint angles of an unsupported arm: raise forward, raise sideways, turn
# in, bend the elbow, roll the palm, bend the wrist. Radians.
func _swing(m: Motion, i: int) -> Array[float]:
	var side := m.feet[i].side
	# One at this side's heel strike, when the arm is farthest back.
	var pump := side*cos(cycle-.12)
	var late := side*cos(cycle-.62)
	var drag := side*sin(cycle-.35)
	var clock := 0. if loop else m.time
	var drift := sin(clock*.83+1.7*side)*still
	var loaded := .5+.5*weight*side
	var fast := m.sprint
	var bend := maxf(run,0.)
	var raise := -.030-.31*walk*pump-(.60+.20*fast)*bend*pump-.16*bend+.05*still+.022*drift
	var out := .085+.018*walk+.075*bend+.045*still*(1.-loaded)+.012*breath*still
	var turn := .16+.10*walk*(1.-pump)*.5+.34*bend*(1.-.75*pump)+.10*still
	var elbow := .235-.150*walk*late+.050*walk+(1.27+.12*fast)*bend-.30*bend*late+.07*still*(1.-loaded)
	var roll := .10+.30*bend
	var wrist := .06+.085*walk*drag-.05*bend*late
	# Crouch and braced steps carry the hands lower and wider.
	raise += .34*m.crouch+.10*m.compression
	elbow += .62*m.crouch+.45*m.plant_load+.55*m.push_off+.18*m.follow
	out += .14*m.crouch+.20*m.plant_load+.10*m.follow
	raise -= side*(.46*m.look_turn-.35*m.brace_side*m.plant_load+.37*m.brace_side*m.push_off)
	raise -= .16*m.impact-.10*m.follow
	# A bent arm drawn back past the belly opens at the armpit to clear it.
	out += .45*maxf(turn,0.)*elbow*(1.-smoothstep(-.05,.45,raise))
	if m.jump>=0.:
		# Wind back, throw the arms with the take-off, spread them to
		# balance the fall, then let them drop through the landing.
		var ready := smoothstep(0.,.62*Motion.PREPARE,m.jump)*(1.-smoothstep(.55*Motion.PREPARE,Motion.PREPARE+.05,m.jump))
		raise -= .50*ready*(1.-.5*m.stride)
		elbow += .20*ready
		var lead := 1. if i!=m.leading else -1.
		var up := lerpf(.62,.62*lead+.10,m.stride)
		var settle := smoothstep(.35,1.,m.air)
		raise += m.launch*(up*(1.-.55*settle)-.10*settle)
		out += m.launch*(.24+.34*settle)
		elbow += m.launch*(lerpf(.75,1.05,m.stride)-.42*settle)
		turn -= .12*m.launch*settle
	if not m.vertical: out -= .03*m.climbing*(1.-m.grip[i])
	return [raise,out,turn,maxf(elbow,.06),roll,wrist]

func _arm(m: Motion, i: int) -> void:
	var side := m.feet[i].side
	var s: String = SUFFIX[i]
	var held: float = m.grip[i]
	var shoulder := pivot("UpperArm"+s)
	var elbow := pivot("Forearm"+s)
	var wrist := pivot("Hand"+s)
	var u := elbow-shoulder
	var v := wrist-elbow
	var bend_axis := v.cross(u).normalized()
	var chest: Transform3D = pose.Chest
	var a := _swing(m,i)
	# Hang from gravity, not from the leaning rib cage.
	var hang := chest.basis*Basis(X,-lean*(.82-.30*m.crouch))
	var arm := hang*Basis(Z,side*a[1])*Basis(X,-a[0])*Basis(u.normalized(),side*a[2])
	var fore := arm*Basis(bend_axis,-a[3])
	var hand := fore*Basis(v.normalized(),side*a[4])*Basis(X,-a[5])
	if raised[i]>0.:
		var up := raised[i]
		var lifted := chest.basis*Basis(Z,side*2.55*up)*Basis(u.normalized(),-side*.85*up)
		arm = arm.slerp(lifted,smoothstep(0.,.25,up))
		fore = arm*Basis(bend_axis,-lerpf(a[3],.16,up)-.75*sin(PI*up))
		hand = fore*Basis(X,-a[5])
	pose["Clavicle"+s] = _collar(m,i,(chest.basis.transposed()*(arm*u)).normalized())
	var collar: Basis = pose["Clavicle"+s].basis
	var root: Vector3 = pose["Clavicle"+s]*shoulder
	if held>0.:
		var target: Vector3 = local*m.palm[i]-root
		var grip := _reach(m,i,target,u,v)
		# Blend the bend relative to the upper arm. An independent
		# wrist path can cross the shoulder and reverse the elbow.
		var bend := (arm.transposed()*fore).slerp(grip[0].transposed()*grip[1],held)
		var palm := (fore.transposed()*hand).slerp(grip[1].transposed()*grip[2],held)
		arm = arm.slerp(grip[0],held)
		# Sweep behind the rail before bringing the fingers round its
		# outer edge. Rotate the whole chain so both lengths stay fixed.
		var arc := sin(PI*held)
		if i==0 and m.level>8.: arc *= .35
		# The second hand comes up inside the deck post, not across it.
		var inside := .0
		if i==1 and m.level>8.: inside = .16*smoothstep(0.,.14,held)*(1.-smoothstep(.25,.55,held))
		arm = Basis(X,.47*arc)*Basis(Z,side*(.23*arc-inside))*Basis(Y,side*.18*arc)*arm
		fore = arm*bend
		hand = fore*palm
	if held<.999:
		var thighs := []
		for t: String in SUFFIX:
			var hip: Transform3D = pose["Thigh"+t]
			thighs.append([hip*pivot("Thigh"+t),hip*pivot("Shin"+t)])
		var clear := Clearance.arm(pose,thighs,root,[arm,fore,hand],u,v,bend_axis,1.-held)
		arm = clear[0]
		fore = clear[1]
		hand = clear[2]
	var k := root+arm*u
	var w := k+fore*v
	var down := (arm*u).normalized()
	var out := (fore*v).normalized()
	# Swing without roll at the shoulder. The roll builds up along the
	# upper arm, so the sleeve twists over its length and not at the seam.
	var swing := Basis(Quaternion((collar*u).normalized(),down))*collar
	place("ArmRoot"+s,swing,root)
	place("ArmMid"+s,swing.slerp(arm,.5),root)
	place("UpperArm"+s,arm,root)
	var opened := (collar*u).angle_to(arm*u)
	closed[4+i] = smoothstep(.40,2.0,down.angle_to(out))
	tight[2+i] = smoothstep(1.35,2.2,down.angle_to(out))
	closed[6+i] = smoothstep(.55,2.2,opened)
	var cap := collar.slerp(swing,.5)
	# Past level, the top of the shoulder bunches up instead of folding in.
	var heap := collar.y*.022*smoothstep(1.3,2.4,opened)
	place("Shoulder"+s,cap.scaled_local(Vector3.ONE*(1.+.17*sin(opened))),root+heap)
	# The point of the elbow stays on its hinge. The palm's roll builds
	# from there to the cuff, as the radius crosses the ulna.
	var hinge_axis := (arm*bend_axis).normalized()
	var ulna := _align(v,bend_axis,out,hinge_axis)
	place("Forearm"+s,ulna,k)
	var roll := _roll(ulna,hand,out)
	place("ForeMid"+s,Basis(out,.5*roll)*ulna,k)
	place("Wrist"+s,Basis(out,roll)*ulna,k)
	_half("Elbow"+s,arm,ulna,k,down,out,ELBOW_RADIUS,1.0)
	place("Hand"+s,hand,w)
	var bounce := .006*breath*(1.-stride)+.010*stride*sin(2.*cycle-1.9)
	place("Panel"+s,chest.basis,chest*(pivot("Panel"+s)+Y*(bounce+.026*lift[i]-.012*m.impact)))

# Rotation of the hand about the forearm, away from the elbow's hinge.
func _roll(from: Basis, to: Basis, axis: Vector3) -> float:
	var q := (to*from.transposed()).get_rotation_quaternion()
	return clampf(wrapf(2.*atan2(Vector3(q.x,q.y,q.z).dot(axis),q.w),-PI,PI),-1.5,1.5)

func _reach(m: Motion, i: int, target: Vector3, u: Vector3, v: Vector3) -> Array[Basis]:
	var side := m.feet[i].side
	# As the shoulder passes the last hold, ease the open arm back
	# to the side without aiming through the torso.
	var loose := 1.-m.grip[i]
	target.z = lerpf(target.z,maxf(.21,target.z),smoothstep(0.,.74,loose))
	target.y = lerpf(target.y,maxf(-.12,target.y),smoothstep(0.,.74,loose))
	var end := target.limit_length(u.length()+v.length()-.003)
	var pole := Vector3(.30*side,-1.,-.4) if m.vertical else POLE*Vector3(side,1.,1.)
	# Tuck each elbow inside its upright. Once the shoulder
	# overtakes the first grip, the elbow must trail the wrist.
	if m.vertical and i==0:
		pole.x -= .83*smoothstep(7.10,7.43,m.level)*(1.-smoothstep(7.93,8.5,m.level))
		var pass_rail := .32*smoothstep(7.93,8.63,m.level)*(1.-smoothstep(8.52,8.95,m.level))
		pole = pole.lerp(Vector3(.52,-.52,-1.3),pass_rail)
		pole = pole.lerp(Vector3(.06,0.,-1.),smoothstep(8.54,8.79,m.level))
	elif m.vertical:
		pole.z -= .28*smoothstep(7.7,7.89,m.level)*(1.-smoothstep(7.9,8.2,m.level))
	if m.carry!=null and i==1: pole = m.carry.POLE
	var bend := hinge(Vector3.ZERO,end,pole,u.length(),v.length())
	var upper := bend.normalized()
	var lower := (end-bend).normalized()
	var joint := lower.cross(upper).normalized()
	var axis := v.cross(u).normalized()
	var humerus := _align(u,axis,upper,joint)
	var ulna := _align(v,axis,lower,joint)
	var palm: Basis = m.palm_basis[i]
	var radius := Basis(lower,clampf(_roll(ulna,palm,lower),-1.35,1.35))*ulna
	# The fingers lead only while on the bar. A free wrist follows
	# the forearm during the recovery between holds.
	var free := maxf(m.hand_open[i],1.-m.grip[i])
	palm = palm.slerp(radius,maxf(.60*smoothstep(.15,.92,free),.69*m.withdraw[i]))
	return [humerus,ulna,palm]
