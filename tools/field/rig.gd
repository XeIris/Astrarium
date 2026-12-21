extends RefCounted

const Motion := preload("res://tools/field/motion.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const SOLE := .034
const SLEEVE := {"Shoulder":.31,"Deltoid":.64,"UpperArm":1.}
const SUFFIX := [".L",".R"]

var skeleton: Skeleton3D
var rest := {}
var pose := {}
var names: Array[String] = []
var local: Transform3D
var foot := [Transform3D.IDENTITY,Transform3D.IDENTITY]
var breath := 0.
var shift := 0.
var glance := 0.
var lean := 0.
var cycle := 0.
var swing := 0.
var bob := 0.
var stride := 0.
var pelvis_drop := 0.
var knee_bend := Vector2.ZERO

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

func turn(name: String, parent: String, angles: Vector3) -> void:
	var p: Transform3D = pose[parent]
	place(name,p.basis*Basis.from_euler(angles),p*pivot(name))

func apply(m: Motion) -> void:
	local = Transform3D(Basis(Y,m.yaw),m.pos+Y*SOLE).affine_inverse()
	breath = sin(m.time*1.88)+.18*sin(m.time*3.76-.33)
	shift = sin(m.time*1.07-.55)
	glance = (.5*sin(.92*m.time)+.5*sin(1.66*m.time))*(1.-m.stride)*(1.-m.climbing)
	cycle = PI*m.phase
	stride = m.stride*(1.-m.launch)
	swing = stride*cos(cycle-.17+.59*m.drive)
	bob = sin(cycle-.06)*stride
	for i in 2:
		var base: Transform3D = local*m.feet[i].sole
		foot[i] = base.translated_local(Y*(pivot("Foot"+SUFFIX[i]).y+SOLE))
	_torso(m)
	for i in 2:
		_leg(m,i)
		_arm(m,i)
	# Convert global deformations once, in parent order. The bind
	# axes in the GLB follow each bone, not the character's forward.
	for i in names.size():
		var name := names[i]
		var transform: Transform3D = pose[name]*rest[name]
		var parent := skeleton.get_bone_parent(i)
		if parent>=0:
			var key := names[parent]
			transform = (pose[key]*rest[key]).affine_inverse()*transform
		skeleton.set_bone_pose(i,transform)

func _torso(m: Motion) -> void:
	var climb := m.climbing
	var walk := (1.-m.drive)*stride
	var run := m.drive*stride
	var idle := (1.-m.stride)*(1.-climb)
	var twist := swing*(.097+.082*m.drive)
	var transfer := climb*sin(PI*(m.level+.16))
	var reach := climb*(m.hand_open.x-m.hand_open.y)
	var rebound := run*sin(2.*cycle-.91)
	var brace := m.plant_load
	var wind := m.look_turn
	var side := .026*bob*(1.-.48*m.drive)+.024*shift*idle+.045*m.turn*stride
	side -= .052*wind+.044*m.bank
	var down := walk*(.039+.016*cos(2.*cycle-.52))
	down += run*(.073+.031*cos(2.*cycle-1.62))
	down += .184*m.crouch+.129*m.compression+.068*climb+.26*absf(m.pitch)*stride+.006*idle+.042*absf(m.turn)*stride
	down += .059*m.launch+.039*m.braking*(1.-climb)
	down += .071*brace+.024*m.impact+.018*absf(transfer)
	var balance := -.135*m.crouch-.087*m.compression+.017*run-.072*brace-.044*climb
	var hips := pivot("Pelvis")
	var hinge_angle := .092*run+.049*climb+.068*m.compression-.047*brace
	var basis := Basis.from_euler(Vector3(hinge_angle,-twist+.049*shift*idle-.08*transfer,.034*bob-.036*shift*idle+.38*m.bank))
	var origin := hips+Vector3(side,-down,balance)
	# Lower the pelvis to respect stance reach. The weight falls away
	# during swing so a retiring toe cannot drag the hips down.
	var limit := INF
	for i in 2:
		var s: String = SUFFIX[i]
		var hip := pivot("Thigh"+s)
		var knee := pivot("Shin"+s)
		var length := hip.distance_to(knee)+knee.distance_to(pivot("Foot"+s))-.006
		var delta: Vector3 = foot[i].origin-origin-basis*(hip-hips)
		var leg_height := sqrt(maxf(0.,length*length-delta.x*delta.x-delta.z*delta.z))
		var weight := 1. if m.feet[i].planted else m.feet[i].approach*(1.-m.launch)
		var clearance := delta.y+leg_height
		var margin := .025
		if clearance<margin:
			limit = minf(limit,(clearance-pow(maxf(0.,margin-absf(clearance)),2)/(4.*margin))*weight)
	pelvis_drop = maxf(0.,-limit)
	origin.y -= pelvis_drop
	place("Pelvis",basis,origin)
	lean = .092*walk+.379*run+.119*m.acceleration+.47*m.crouch+.225*m.compression
	lean += .68*maxf(0.,m.pitch)+.29*minf(0.,m.pitch)+.28*climb+.106*m.launch+.014*breath
	lean += .135*m.follow+.029*run*sin(2.*cycle-.86)+.041*absf(transfer)+.206*brace+.465*m.push_off
	lean += .06*rebound+.048*climb*cos(TAU*(m.level-.21))
	var bank := -.168*m.turn*m.stride-.56*m.bank+.074*transfer-.087*wind
	var fold := .084*run+.083*climb+.082*m.follow+.04*brace+.031*rebound
	turn("Spine","Pelvis",Vector3(.53*lean-fold,twist+.18*wind+.11*transfer,.61*bank-.051*bob+.063*shift*idle))
	# Let the rib cage trail the stride and rotate toward the reaching
	# shoulder. Compensate at the neck to steady the gaze.
	var counter := .062*run*cos(cycle-.19)-.142*reach
	var tilt := .048*run*sin(cycle-.25)+.067*reach
	turn("Chest","Spine",Vector3(.47*lean+fold,twist+.069*m.turn+.098*glance+.23*wind+.098*transfer+counter,.39*bank-.026*bob+tilt))
	var level := lean+hinge_angle
	turn("Neck","Chest",Vector3(-.43*level,-.58*twist+.12*m.turn+.16*wind-.64*counter,-.28*bank-.68*tilt))
	turn("Head","Neck",Vector3(-.39*level-.21*climb+.115*maxf(-m.pitch,0.)+.016*sin(2.*cycle)*stride,
		-.42*twist+.18*glance+.16*m.turn+.32*wind,.034*bob-.44*bank-.039*shift*idle))

func hinge(a: Vector3, b: Vector3, pole: Vector3, upper: float, lower: float) -> Vector3:
	var axis := (b-a).normalized()
	var length := maxf(.0001,a.distance_to(b))
	var along := (upper*upper-lower*lower+length*length)/(2.*length)
	return a+axis*along+pole.slide(axis).normalized()*sqrt(maxf(0.,upper*upper-along*along))

func _leg(m: Motion, i: int) -> void:
	var s: String = SUFFIX[i]
	var hip := pivot("Thigh"+s)
	var knee := pivot("Shin"+s)
	var ankle := pivot("Foot"+s)
	var a: Vector3 = pose.Pelvis*hip
	var upper := hip.distance_to(knee)
	var lower := knee.distance_to(ankle)
	var b: Vector3 = a+(foot[i].origin-a).limit_length(upper+lower-.001)
	var pole := Z+X*(m.feet[i].side*(.076+.15*m.crouch+.21*m.climbing))
	pole = pole.lerp(foot[i].basis.z,.48*m.plant_load)
	var k := hinge(a,b,pole,upper,lower)
	knee_bend[i] = (k-a).angle_to(b-k)
	place("Thigh"+s,Basis(Quaternion(knee-hip,k-a)),a)
	place("Shin"+s,Basis(Quaternion(ankle-knee,b-k)),k)
	place("Foot"+s,foot[i].basis,b)
	var ball := pivot("Toe"+s)-Y*(.02+SOLE)
	var toes := Basis(X,-m.feet[i].flex)
	pose["Toe"+s] = pose["Foot"+s]*Transform3D(toes,ball-toes*ball)

func _align(bind: Vector3, axis: Vector3, direction: Vector3, joint: Vector3) -> Basis:
	var along := bind.normalized()
	return Basis(joint,direction,joint.cross(direction))*Basis(axis,along,axis.cross(along)).transposed()

func _arm(m: Motion, i: int) -> void:
	var sign_x := m.feet[i].side
	var s: String = SUFFIX[i]
	var reach: float = m.grip[i]
	var shoulder := pivot("UpperArm"+s)
	var elbow := pivot("Forearm"+s)
	var wrist := pivot("Hand"+s)
	var chest: Transform3D = pose.Chest
	var pump := sign_x*swing
	var run := m.drive*stride
	# Elevate the reaching shoulder and depress the loaded collar
	# as the torso passes the planted hand.
	var height: float = (local*m.palm[i]).y
	var lift := smoothstep(1.06,1.62,height)
	var raise := reach*(.006+.036*lift+.008*m.hand_open[i])
	var rise := .003*breath+raise+.011*run-.013*pump+.011*m.follow
	rise += .008*run*sign_x*sin(cycle+.32)-.011*m.impact
	var protract := reach*(.044+.033*lift)
	var pull := pump*(.021+.039*run)-.043*run-protract-.024*m.follow-.017*m.plant_load
	turn("Clavicle"+s,"Chest",Vector3(0.,sign_x*pull*4.,sign_x*rise*6.))
	var pivot_arm: Vector3 = pose["Clavicle"+s]*shoulder
	place("Panel"+s,chest.basis,chest*(pivot("Panel"+s)+Vector3(0.,rise*.53,.002*breath)))
	var toss := m.launch*(1. if i==m.leading else -1.)*(.7+.31*sin(PI*m.air))
	var back := (.342+.381*run)*pump+.245*run-.034*stride+.33*m.compression
	back += .77*toss-(.35-.34*m.air)*m.launch-.14*m.crouch-.56*lean+.032*sin(m.time*1.59+sign_x)
	var out := -.018+.071*run+.11*m.crouch+.31*m.launch+.09*m.compression
	var flex := .104+.119*stride+1.16*run-.134*pump+.61*m.launch+.43*m.crouch
	back += sign_x*(.53*m.look_turn-.45*m.brace_side*m.plant_load+.49*m.brace_side*m.push_off)+.21*m.impact-.17*m.follow
	out += .24*m.plant_load+.15*m.follow
	if not m.vertical: out -= .048*m.climbing*(1.-reach)
	flex += .69*m.plant_load+.84*m.push_off+.25*m.follow
	var arm := chest.basis*Basis(X,back)*Basis(Z,sign_x*out)
	var fore := arm*Basis(Y,-sign_x*(.025+.17*run*(1.-pump)))*Basis(X,-flex)
	var hand := fore*Basis(X,.089*pump+.068*sin(m.time*1.8))
	var k := pivot_arm+arm*(elbow-shoulder)
	var w := k+fore*(wrist-elbow)
	if reach>0.:
		var grip: Vector3 = local*m.palm[i]
		var u := shoulder.distance_to(elbow)
		var l := elbow.distance_to(wrist)
		var end := pivot_arm+(grip-pivot_arm).limit_length(u+l-.003)
		var bend := hinge(pivot_arm,end,Vector3(sign_x*.31,-1.,-.56),u,l)
		# Both bones share the elbow hinge. Independent shortest swings
		# can disagree by half a turn when the forearm points upward.
		var upper := (bend-pivot_arm).normalized()
		var lower := (end-bend).normalized()
		var joint := lower.cross(upper).normalized()
		var axis := (wrist-elbow).cross(elbow-shoulder).normalized()
		var humerus := _align(elbow-shoulder,axis,upper,joint)
		var radius := _align(wrist-elbow,axis,lower,joint)
		# Share pronation between forearm and wrist while preserving the
		# elbow plane and the wrist position.
		var grip_basis := Motion.Grasp.frame(sign_x,m.vertical)
		var q := (grip_basis*radius.transposed()).get_rotation_quaternion()
		var twist := wrapf(2.*atan2(Vector3(q.x,q.y,q.z).dot(lower),q.w),-PI,PI)
		radius = Basis(lower,clampf(.58*twist,-.78,.78))*radius
		arm = arm.slerp(humerus,reach)
		fore = fore.slerp(radius,reach)
		if reach<1.:
			# Keep the wrist behind the rail until the open palm has
			# passed it. Angular blending alone cuts through the ladder.
			var mixed := w.lerp(end,reach)
			var sweep := Vector3(.068*sign_x,.014,-.096)*sin(PI*reach)
			var target := pivot_arm+(mixed+sweep-pivot_arm).limit_length(u+l-.003)
			var raised := arm*(elbow-shoulder)
			var toward := raised+fore*(wrist-elbow)
			var swing_axis := Basis(Quaternion(toward,target-pivot_arm))*raised
			var tip := hinge(pivot_arm,target,swing_axis,u,l)
			arm = Basis(Quaternion(raised,tip-pivot_arm))*arm
			fore = Basis(Quaternion(fore*(wrist-elbow),target-tip))*fore
		hand = hand.slerp(grip_basis,reach)
		k = pivot_arm+arm*(elbow-shoulder)
		w = k+fore*(wrist-elbow)
	# The sleeve cap and inside fold share the swing with the collar.
	for part: String in SLEEVE:
		var weight: float = SLEEVE[part]
		var partial := chest.basis.slerp(arm,weight)
		place(part+s,partial,pivot_arm+partial*(pivot(part+s)-shoulder))
	var crease := pivot("Axilla"+s)
	place("Axilla"+s,chest.basis.slerp(arm,.34),chest*crease)
	place("Forearm"+s,fore,k)
	place("Hand"+s,hand,w)
