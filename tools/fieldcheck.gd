extends SceneTree

const LAB := preload("res://tools/field_lab.tscn")
const Ground := preload("res://tools/field/ground.gd")
const Motion := preload("res://sim/character/motion.gd")
const Rig := preload("res://sim/character/rig.gd")

var checks := 0
var failures := 0
var penetration := 0.
var hover := 0.
var rung_overlap := 0.
var loaded := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FIELD FAIL ",what)

func key(lab, code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	lab._unhandled_input(event)
	lab.display()

func tread(boot: MeshInstance3D, rig: Rig) -> Array:
	var data := boot.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
	var count := bones.size()/points.size()
	var samples := [[],[]]
	# Evaluate actual heel and ball vertices. The centre of a target
	# clearing a step does not imply the rest of the shoe clears it.
	for i in range(0,points.size(),5):
		if points[i].y>-.018: continue
		var row := []
		for k in count:
			var w := weights[i*count+k]
			if w<=0.: continue
			var bind := bones[i*count+k]
			var bone := String(boot.skin.get_bind_name(bind))
			row.append([bone,boot.skin.get_bind_pose(bind)*points[i],w])
		samples[int(points[i].x<0.)].append(row)
	expect(samples[0].size()>90 and samples[1].size()>90,"both boots have tread samples")
	for i in 2:
		var name: String = "Foot"+Rig.SUFFIX[i]
		expect(rig.skeleton.find_bone(name)>=0,"boot joint "+name)
	return samples

func contacts(rig: Rig, m: Motion, samples: Array) -> void:
	var transforms := {}
	var world := rig.local.affine_inverse()
	for name: String in rig.names:
		transforms[name] = world*rig.skeleton.get_bone_global_pose(rig.skeleton.find_bone(name))
	for i in 2:
		var lowest := INF
		for row: Array in samples[i]:
			var point := Vector3.ZERO
			for entry: Array in row:
				point += (transforms[entry[0]]*entry[1])*entry[2]
			var gap := point.y-Ground.surface(point.x,point.z)
			if m.on_ladder():
				for j in range(1,Ground.STEPS):
					var at := Ground.rung(j,0.)
					var dz := .0775-absf(point.z-at.z-.07)
					if m.vertical: dz = .041-absf(point.z-Ground.WALL)
					var dy := point.y-at.y
					if dz>0. and dy>-.046:
						rung_overlap = maxf(rung_overlap,minf(dz,minf(-dy,.046+dy)))
						gap = minf(gap,dy)
			lowest = minf(lowest,gap)
		penetration = maxf(penetration,-lowest)
		if m.feet[i].planted:
			loaded += 1
			hover = maxf(hover,lowest)

func tour(lab, boots: Array) -> void:
	var m: Motion = lab.motion
	var rig: Rig = lab.actor.rig
	var names := {}
	var lift := 0.
	var slope := 0.
	var reach := 0.
	var previous := rig.knee_bend
	var snap := 0.
	var drop := 0.
	var movement := 0.
	var idle_head: Transform3D = rig.pose.Head
	var locks := 0
	var skate := 0.
	var last_anchor := [Transform3D.IDENTITY,Transform3D.IDENTITY]
	var fixed := [false,false]
	for i in 5100:
		lab.tick()
		rig.apply(m)
		names[m.label()] = true
		snap = maxf(snap,previous.distance_to(rig.knee_bend))
		previous = rig.knee_bend
		drop = maxf(drop,rig.pelvis_drop)
		if m.time<2.5: movement = maxf(movement,idle_head.origin.distance_to(rig.pose.Head.origin))
		if m.jump>=0.: lift = maxf(lift,m.pos.y)
		for j in 2:
			var f := m.feet[j]
			if f.planted and m.pos.z>Ground.HILLS and m.pos.z<Ground.FLAT:
				slope = maxf(slope,f.sole.basis.y.angle_to(Vector3.UP))
			if m.grip[j]>.999:
				var wrist := rig.skeleton.find_bone("Hand"+Rig.SUFFIX[j])
				var hand := rig.local.affine_inverse()*rig.skeleton.get_bone_global_pose(wrist).origin
				reach = maxf(reach,hand.distance_to(m.palm[j]))
			if not m.on_ladder() and f.planted:
				if fixed[j]:
					skate = maxf(skate,last_anchor[j].origin.distance_to(f.anchor.origin))
					locks += 1
				last_anchor[j] = f.anchor
				fixed[j] = true
			else:
				fixed[j] = false
		if i%2==0: contacts(rig,m,boots[(i/2)%2])
		if lab.route.done: break
	for state in ["Walk","Brisk walk","Run","Sprint","Push off","Jump","Fall","Land","Steps",
			"Brake","Crouch","Crouch walk","Climb up","Turn","Idle"]:
		expect(names.has(state),"tour visits "+state)
	expect(lab.route.done and m.settled and m.pos.y>2.1,"arrive on deck and settle")
	expect(movement>.01,"idle head motion")
	expect(lift>.55 and lift<.59,"jump apex above the deck")
	expect(slope>.19,"banked boot")
	expect(reach<.002,"loaded hand holds its rail target")
	expect(locks>3000 and skate<.001,"no drifting stance anchors")
	expect(snap<.42 and drop<.10,"bounded joint changes and hip adjustment")
	expect(loaded>1500 and penetration<.005 and hover<.005,"boot contact and swing clearance")
	expect(rung_overlap<.001,"rung clearance")
	print("Knee step %.3f rad, hip drop %.1f mm"%[snap,drop*1000.])
	print("Tread samples in stance %d, sink %.2f mm, hover %.2f mm, rail error %.2f mm"%[
		loaded,penetration*1000.,hover*1000.,reach*1000.])

func sprint(lab, boots: Array) -> void:
	key(lab,KEY_7)
	var m: Motion = lab.motion
	var rig: Rig = lab.actor.rig
	var prev := m.pos
	var start := 0.
	var distance := 0.
	var peak := 0.
	var knee := 0.
	var height := 0.
	var dip := 0.
	var lean := 0.
	var twist := 0.
	var impact_at := 0.
	var follow_at := 0.
	var lag := 0.
	var turned := false
	var settled := false
	for i in 1250:
		lab.tick()
		rig.apply(m)
		if i%2==0: contacts(rig,m,boots[(i/2)%2])
		if m.time<1.81:
			peak = maxf(peak,m.speed)
			start = m.pos.z
			lean = maxf(lean,-rig.pose.Chest.basis.z.y)
			var shoulder: Basis = rig.pose["Clavicle.L"].basis
			twist = maxf(twist,shoulder.x.angle_to(rig.pose.Chest.basis.x))
		if m.time>1.81 and m.time<3.4:
			distance = maxf(distance,m.pos.z-start)
			settled = settled or (m.settled and m.speed<.002)
		if m.time>5. and m.time<6.65 and m.speed>4. and m.pos.z<prev.z and cos(m.yaw)<-.999:
			turned = true
		prev = m.pos
		if m.air==1. and m.jump>=0.:
			var y: float = (rig.pose.Pelvis*rig.pivot("Pelvis")).y
			if height==0.: height = y
			dip = maxf(dip,height-y)
			if m.impact>impact_at:
				impact_at = m.impact
				knee = m.time
			if m.follow>follow_at:
				follow_at = m.follow
				lag = m.time-knee
		if lab.route.done: break
	expect(peak>4.14 and distance>.65 and distance<1.42 and settled,"sprint to a planted stop")
	expect(lean>.30 and lean<.45 and twist>.13,"chest inclination and independent collar motion")
	expect(turned and lab.route.done and m.settled,"return to sprint and finish the drill")
	expect(dip>.104 and dip<.24 and lag>.025 and lag<.09 and m.impact==0. and m.follow==0.,"landing drop, delayed chest and recovery")
	print("Stop %.2f m, landing dip %.1f cm, follow-through %.0f ms, lean %.2f, collar %.2f rad"%[
		distance,dip*100.,lag*1000.,lean,twist])

func reversals(lab) -> void:
	var rig: Rig = lab.actor.rig
	var snap := 0.
	var drift := 0.
	var yaw_step := 0.
	var slip := 0.
	var plants := 0
	var sides := {}
	var stops := 0
	var turns := 0
	var shortest := INF
	var longest := 0.
	# Shift the command through a full stride, including the flight
	# between contacts. Either foot must be able to take the load.
	for reverse in [false,true]:
		for frame in range(157,228,2):
			var m := Motion.new(0.,Ground.new())
			for i in frame:
				m.advance(lab.STEP,Vector3.BACK,Motion.SPRINT,false,false,false)
			rig.apply(m)
			var initial := m.pos.z
			var end := initial
			for i in 195:
				var knee := rig.knee_bend
				var heading := m.yaw
				var wish := Vector3.FORWARD if reverse else Vector3.ZERO
				m.advance(lab.STEP,wish,Motion.SPRINT,false,false,false)
				rig.apply(m)
				snap = maxf(snap,knee.distance_to(rig.knee_bend))
				yaw_step = maxf(yaw_step,absf(angle_difference(heading,m.yaw)))
				end = maxf(end,m.pos.z)
				drift = maxf(drift,absf(m.pos.x))
				if reverse and m.brace.active and m.brace.time>=m.brace.contact:
					var index := m.brace.outside
					var ball := Vector3(0.,Motion.Step.AXIS,Motion.Brake.BALL)
					var anchor := m.brace.plants[index]*ball
					var sole := m.feet[index].sole*ball
					slip = maxf(slip,anchor.distance_to(sole))
					if m.feet[index].planted: plants += 1
					sides[index] = true
			if reverse and cos(m.yaw)<-.999 and m.speed>3.5 and m.pos.z<end-.84: turns += 1
			if not reverse:
				shortest = minf(shortest,end-initial)
				longest = maxf(longest,end-initial)
			if not reverse and m.settled and end-initial<1.42 and end-initial>.68: stops += 1
	expect(stops==36 and turns==36,"both commands work through a complete stride")
	expect(sides.size()==2 and plants>1350 and slip<.0001,"both pivot boots turn on a fixed ball")
	expect(drift<.01 and yaw_step<.09 and snap<.31,"no steering loop or sudden change of heading or knee bend")
	print("Reversals %d, stops %d, ball slip %.3f mm, peak knee delta %.3f rad, stop length %.2f to %.2f m"%[
		turns,stops,slip*1000.,snap,shortest,longest])

func cuts(lab) -> void:
	var rig: Rig = lab.actor.rig
	var drop := 0.
	var gap := 0.
	var snap := 0.
	var finished := 0
	for direction: Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD]:
		for frame in range(157,228,6):
			var m := Motion.new(0.,Ground.new())
			for i in frame:
				m.advance(lab.STEP,Vector3.BACK,Motion.SPRINT,false,false,false)
			var clean := false
			for i in 170:
				# A keyboard reversal often has a brief gap between key presses.
				var wish := Vector3.ZERO if direction==Vector3.FORWARD and i<13 else direction
				var a := m.feet[0].sole.origin
				var b := m.feet[1].sole.origin
				m.advance(lab.STEP,wish,Motion.SPRINT,false,false,false)
				rig.apply(m)
				drop = maxf(drop,rig.pelvis_drop)
				snap = maxf(snap,maxf(a.distance_to(m.feet[0].sole.origin),b.distance_to(m.feet[1].sole.origin)))
				for j in 2:
					var name: String = "Foot"+Rig.SUFFIX[j]
					var ankle: Vector3 = rig.pose[name]*rig.pivot(name)
					gap = maxf(gap,ankle.distance_to(rig.foot[j].origin))
				# She slows again before the edge of the deck.
				clean = clean or (Basis(Vector3.UP,m.yaw).z.dot(direction)>.995 and m.speed>3.)
			if clean: finished += 1
	expect(finished==36,"sharp left and right cuts and late reversals")
	expect(drop<.06 and snap<.09 and gap<.005,"boots stay reachable during cuts")
	print("Cuts: hip drop %.1f mm, boot step %.1f mm, ankle gap %.2f mm"%[drop*1000.,snap*1000.,gap*1000.])

func ladder(lab, boots: Array) -> void:
	key(lab,KEY_8)
	var m: Motion = lab.motion
	var rig: Rig = lab.actor.rig
	var reach := 0.
	var holds := 0
	var error := 0.
	var previous := 0.
	var drop := 0.
	var high := 0.
	var steps := {}
	for i in 2200:
		lab.tick()
		rig.apply(m)
		if i%2==0: contacts(rig,m,boots[(i/2)%2])
		high = maxf(high,m.pos.y)
		if m.on_ladder() and m.vertical:
			var world := rig.local.affine_inverse()
			var y: float = (world*(rig.pose.Pelvis*rig.pivot("Pelvis"))).y
			if previous>0.: drop = maxf(drop,absf(y-previous))
			previous = y
			for j in 2:
				var name: String = Rig.SUFFIX[j]
				var ankle: Vector3 = rig.pose["Foot"+name]*rig.pivot("Foot"+name)
				error = maxf(error,ankle.distance_to(rig.foot[j].origin))
				if m.grip[j]>.999:
					var hand: Vector3 = world*(rig.pose["Hand"+name]*rig.pivot("Hand"+name))
					reach = maxf(reach,hand.distance_to(m.palm[j]))
					holds += 1
				if m.feet[j].planted:
					var at := m.feet[j].sole.origin
					var rung := roundi(at.y/Ground.LIFT)
					if rung>0 and rung<Ground.STEPS and absf(at.z-Ground.WALL)<.16:
						steps[Vector2i(rung,int(m.descend))] = true
		if lab.route.done: break
	expect(steps.size()==2*(Ground.STEPS-1),"each vertical rung takes weight both ways")
	expect(high>2.15 and lab.route.done and m.settled and m.pos.y==0.,"complete the ladder round trip")
	expect(holds>1500 and reach<.002 and error<.002,"vertical rail and ankle reach")
	expect(drop<.016,"smooth ladder weight transfer")
	print("Vertical ladder wrist %.2f mm, ankle %.2f mm, hip step %.2f mm"%[reach*1000.,error*1000.,drop*1000.])

func hand_samples(node: MeshInstance3D, side: int, joint: Vector3) -> Array:
	var mesh := node.mesh
	var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var shapes := mesh.surface_get_blend_shape_arrays(0)
	var closed: PackedVector3Array = shapes[side][Mesh.ARRAY_VERTEX]
	var release: PackedVector3Array = shapes[side+2][Mesh.ARRAY_VERTEX]
	var sign_x := 1. if side==0 else -1.
	var samples := []
	# Distal vertices are entirely on the hand bone. Use actual skin
	# positions, including the extra thickness of the flight glove.
	for i in range(0,points.size(),2):
		# In the frame the hand was drafted in, before it was graded down.
		var draft := (points[i]-joint)*Vector3(sign_x,1.,1.)/Motion.Grasp.SCALE
		if draft.x<-.052 or draft.y>-.059: continue
		var p := Motion.Grasp.frame(1.,true)*draft
		var d := 0 if p.y>.020 else (1 if p.y>.001 else (2 if p.y>-.019 else 3))
		if p.y>.028 and p.x<.013 and p.z<.145: d = 4
		samples.append([points[i],closed[i],d,release[i]])
	return samples

func arm_step(rig: Rig, previous: Dictionary) -> float:
	var peak := 0.
	for s: String in Rig.SUFFIX:
		for part in ["Clavicle","UpperArm","Forearm","Hand"]:
			var name: String = part+s
			var q: Quaternion = rig.pose[name].basis.get_rotation_quaternion()
			if previous.has(name): peak = maxf(peak,q.angle_to(previous[name]))
			previous[name] = q
	return peak

func free_arms(lab) -> void:
	var rig: Rig = lab.actor.rig
	var peak := 0.
	var land := 0.
	# Change which arm is back at launch and exercise a sudden stop
	# at the side boundary after a hard cut.
	for frame in range(157,228,6):
		for jump in [true,false]:
			var m := Motion.new(0.,Ground.new())
			for i in frame: m.advance(lab.STEP,Vector3.BACK,Motion.SPRINT,false,false,false)
			var previous := {}
			for i in 200:
				m.advance(lab.STEP,Vector3.BACK if jump else Vector3.LEFT,Motion.SPRINT,false,jump and i==0,false)
				rig.apply(m)
				var step := arm_step(rig,previous)
				peak = maxf(peak,step)
				if jump and absf(m.jump-Motion.PREPARE-Motion.FLIGHT)<.01:
					land = maxf(land,step)
	expect(land>0. and land<.09,"no arm snap on stride reset at touchdown")
	expect(peak<.17,"bounded upper-body motion through takeoff and abrupt stops")
	print("Arm step on jumps and cuts %.1f deg, at touchdown %.1f deg"%[rad_to_deg(peak),rad_to_deg(land)])

# Loose cloth and free arms over a tour, a sprint with its hard stop, and a climb.
func clothing(lab) -> void:
	var rig: Rig = lab.actor.rig
	var peak := 0.
	var flare := 0.
	var pace := 0.
	var deep := 0.
	var ranged := true
	for mode in [0,1,2]:
		if mode==0: lab.restart(0,true)
		else: lab.drill(mode)
		var last: PackedVector3Array = []
		for i in 1000:
			lab.tick()
			lab.actor.sample(lab.motion)
			var out: PackedVector3Array = lab.actor.cloth.out.duplicate()
			for k in out.size():
				if not out[k].is_finite(): ranged = false
				peak = maxf(peak,out[k].length())
				if last: pace = maxf(pace,out[k].distance_to(last[k]))
			last = out
			# The hem and collar never sag, so only a lag can move them.
			flare = maxf(flare,minf(out[0].length(),out[1].length()))
			for bend in rig.closed:
				if not (bend>=0. and bend<=1.): ranged = false
			for side in 2:
				if lab.motion.grip[side]>0.: continue
				var s: String = Rig.SUFFIX[side]
				var elbow: Vector3 = rig.pose["Forearm"+s]*rig.pivot("Forearm"+s)
				var wrist: Vector3 = rig.pose["Hand"+s]*rig.pivot("Hand"+s)
				for t in [.35,.7,1.]:
					# A little under the sleeve's radius, which leaves the cloth 5 mm to give.
					deep = maxf(deep,Rig.Clearance.trunk(rig.pose.Pelvis,rig.pose.Chest,elbow.lerp(wrist,t),.030).length())
	var m := Motion.new(0.,Ground.new())
	for i in 90: m.advance(lab.STEP,Vector3.BACK,Motion.SPRINT,false,false,false)
	for i in 400:
		m.advance(lab.STEP,Vector3.ZERO,0.,false,false,false)
		lab.actor.sample(m)
	var before: PackedVector3Array = lab.actor.cloth.out.duplicate()
	m.advance(lab.STEP,Vector3.ZERO,0.,false,false,false)
	lab.actor.sample(m)
	var drift := 0.
	for k in before.size(): drift = maxf(drift,before[k].distance_to(lab.actor.cloth.out[k]))
	print("Cloth swing %.1f mm, %.1f mm a tick, %.3f mm at rest, free arm in trunk %.1f mm"%[peak*1000.,pace*1000.,drift*1000.,deep*1000.])
	expect(ranged,"finite cloth and joint bends in range")
	expect(flare>.003 and peak<.0141 and pace<.007,"cloth swings and stays on the limb")
	expect(drift<.0002,"cloth settles")
	expect(deep<.003,"free arms pass outside the trunk")

func elbow_ring(node: MeshInstance3D, rig: Rig, side: String) -> float:
	var data := node.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
	var stride := bones.size()/points.size()
	var joint := rig.pivot("Forearm"+side)
	var bent: Vector3 = rig.pose["Forearm"+side]*joint
	var minimum := 1.
	var maximum := 1.
	var count := 0
	var index: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var moved := {}
	# Cut the drawn triangles at the joint, so the ring is the one on screen.
	for i in range(0,index.size(),3):
		for c in 3:
			var ends := [index[i+c],index[i+(c+1)%3]]
			var a := points[ends[0]]
			var b := points[ends[1]]
			if (a.y<joint.y)==(b.y<joint.y): continue
			var t := (joint.y-a.y)/(b.y-a.y)
			var p := a.lerp(b,t)
			if p.distance_to(joint)>.071: continue
			for j: int in ends:
				if moved.has(j): continue
				var skinned := Vector3.ZERO
				var on_arm := false
				for n in stride:
					var k := j*stride+n
					if weights[k]<=0.: continue
					var name := String(node.skin.get_bind_name(bones[k]))
					if name=="Elbow"+side: on_arm = true
					var transform := rig.skeleton.get_bone_global_pose(rig.skeleton.find_bone(name))
					skinned += (transform*node.skin.get_bind_pose(bones[k])*points[j])*weights[k]
				moved[j] = [skinned,on_arm]
			if not (moved[ends[0]][1] or moved[ends[1]][1]): continue
			var at: Vector3 = moved[ends[0]][0].lerp(moved[ends[1]][0],t)
			var ratio := at.distance_to(bent)/p.distance_to(joint)
			minimum = minf(minimum,ratio)
			maximum = maxf(maximum,ratio)
			count += 1
	expect(count>=8,"skinned elbow samples on "+str(node.name)+side)
	expect(maximum<1.5,"no bulge at "+str(node.name)+side+" %.2f"%maximum)
	return minimum

func hands(lab) -> void:
	var rig: Rig = lab.actor.rig
	var previous := {}
	var wrist_angle := 0.
	var radius := 1.
	var sampled := {}
	var roll := 0.
	var elbow_roll := 0.
	var snap := 0.
	var error := 0.
	var misses := 0
	var checks_per_side := [0,0]
	var moving := 0.
	var worst := ""
	var unsupported := 0
	var slip := 0.
	var clearance := INF
	var transfers := {}
	var points := [[],[]]
	for side in 2:
		for node in [lab.actor.skeleton.get_node("Figure"),lab.actor.clothes.get_node("Base/BaseSkin"),
				lab.actor.clothes.get_node("Flight/FlightGlove")]:
			points[side].append(hand_samples(node,side,rig.pivot("Hand"+Rig.SUFFIX[side])))
	for mode in [KEY_5,KEY_6,KEY_8]:
		key(lab,mode)
		var m: Motion = lab.motion
		previous.clear()
		var anchors := {}
		for frame in 2200:
			if mode!=KEY_8:
				m.advance(lab.STEP,Vector3.ZERO,0.,false,false,frame==0)
			else: lab.tick()
			if not m.on_ladder():
				previous.clear()
				anchors.clear()
				continue
			lab.actor.sample(m)
			snap = maxf(snap,arm_step(rig,previous))
			# Check the feet independently of the clock driving the hands.
			var on_deck := true
			for foot in m.feet:
				var sole := foot.sole.origin
				if not foot.planted or sole.z<Ground.TOP-.2 or absf(sole.y-Ground.HIGH)>.001:
					on_deck = false
			if m.level>0. and not on_deck and maxf(m.hold.x,m.hold.y)<.9999:
				unsupported += 1
			for side in 2:
				var s: String = Rig.SUFFIX[side]
				var upper: Basis = rig.pose["UpperArm"+s].basis
				var lower: Basis = rig.pose["Forearm"+s].basis
				var cuff: Basis = rig.pose["Wrist"+s].basis
				var palm: Basis = rig.pose["Hand"+s].basis
				# The cuff carries the forearm's roll. What is left bends the wrist.
				wrist_angle = maxf(wrist_angle,cuff.get_rotation_quaternion().angle_to(palm.get_rotation_quaternion()))
				var arm := upper*(rig.pivot("Forearm"+s)-rig.pivot("UpperArm"+s))
				var fore := lower*(rig.pivot("Hand"+s)-rig.pivot("Forearm"+s))
				if not sampled.has(s) and arm.angle_to(fore)>deg_to_rad(123.):
					sampled[s] = true
					for node in [lab.actor.skeleton.get_node("Figure"),lab.actor.clothes.get_node("Base/BaseMarine"),
							lab.actor.clothes.get_node("Flight/FlightCanvas"),lab.actor.clothes.get_node("Flight/FlightIndigo")]:
						radius = minf(radius,elbow_ring(node,rig,s))
				var aligned := Basis(Quaternion(arm,fore))*upper
				elbow_roll = maxf(elbow_roll,aligned.get_rotation_quaternion().angle_to(lower.get_rotation_quaternion()))
				roll = maxf(roll,lower.get_rotation_quaternion().angle_to(cuff.get_rotation_quaternion()))
				var locked := m.hold[side]>=.9999
				var sign_x := m.feet[side].side
				var wrist: Transform3D = rig.local.affine_inverse()*rig.pose["Hand"+s]
				var axes := wrist.basis*Motion.Grasp.frame(sign_x,true).transposed()
				var joint := wrist*rig.pivot("Hand"+s)
				var rails := Ground.rails(sign_x,m.vertical)
				if m.level>6.5:
					var elbow := joint-rig.local.basis.transposed()*fore
					for bar in rails:
						var pair := Geometry3D.get_closest_points_between_segments(elbow,joint,bar[0],bar[1])
						clearance = minf(clearance,pair[0].distance_to(pair[1])-Ground.RAIL_RADIUS)
				if locked:
					var center := Motion.Grasp.CENTER*Motion.Grasp.SCALE
					center.x *= sign_x
					var at := joint+axes*center
					if not anchors.has(side): anchors[side] = at
					slip = maxf(slip,at.distance_to(anchors[side]))
					slip = maxf(slip,at.distance_to(m.contact[side]))
					if m.level>8.95 and m.level<9. and side==1:
						transfers[Vector2i(int(m.vertical),int(m.descend))] = true
						slip = maxf(slip,at.distance_to(Ground.landing_hold(sign_x,m.vertical)))
					for skin in lab.actor.grasp.skins:
						if skin.get_blend_shape_value(side)<.999: misses += 1
				else: anchors.erase(side)
				if frame%5: continue
				if locked:
					checks_per_side[side] += 1
				var hand: MeshInstance3D = lab.actor.grasp.skins[0]
				var curl := hand.get_blend_shape_value(side)
				var release := hand.get_blend_shape_value(side+2)
				# Check the entire return rail while changing holds. The
				# palm can swivel around an upright without sliding along it.
				var bars := []
				for bar in rails:
					if joint.distance_to(Geometry3D.get_closest_point_to_segment(joint,bar[0],bar[1]))<.24:
						bars.append(bar)
				for look in points[side]:
					var pads := [INF,INF,INF,INF,INF]
					for row in look:
						var p: Vector3 = wrist*(row[0]+row[1]*curl+row[3]*release)
						for bar in bars:
							var radial := p-Geometry3D.get_closest_point_to_segment(p,bar[0],bar[1])
							var gap := radial.length()-Ground.RAIL_RADIUS
							if not locked:
								if -gap>moving:
									moving = -gap
									worst = "level %.2f, hand %d, digit %d, spread %.2f, vertical %s, down %s"%[m.level,side,row[2],m.spread[side],m.vertical,m.descend]
								continue
							error = maxf(error,-gap)
							if radial.dot(axes.x)*sign_x<-.004:
								pads[row[2]] = minf(pads[row[2]],gap)
					if locked and pads.max()>.005: misses += 1
	expect(unsupported==0 and transfers.size()==4,"one closed grip until both boots land, in both directions")
	expect(slip<.002,"loaded grip stays on the same point")
	expect(is_finite(clearance) and clearance>.038,"forearm clears posts during the handoff")
	print("Forearm axis to landing rail surface %.2f mm"%(clearance*1000.))
	print("Unsupported ticks %d, grip drift %.2f mm"%[unsupported,slip*1000.])
	expect(checks_per_side.min()>55,"sample both hands during loaded grips")
	expect(misses==0 and error<.001,"four finger pads and opposing thumb wrap each rail on all looks")
	expect(moving<.0015,"finger clearance including mount and release")
	print("Moving finger overlap %.2f mm at %s"%[moving*1000.,worst])
	expect(sampled.size()==2 and radius>.81,"elbow volume through a deep bend")
	expect(wrist_angle<deg_to_rad(52.),"wrist angle including unloaded reaches")
	print("Wrist rotation %.1f deg, minimum elbow radius %.1f%%"%[rad_to_deg(wrist_angle),radius*100.])
	# The elbow is a hinge. Turning the palm belongs to the two forearm
	# bones, which cross through a little under a right angle each way.
	expect(elbow_roll<.45 and roll<1.52,"palm roll spread along the forearm, not at the elbow")
	expect(snap<.112,"continuous arm rotation")
	print("Arm step %.1f deg, roll at the elbow %.1f deg, along the forearm %.1f deg, grip overlap %.2f mm, loose grips %d"%[
		rad_to_deg(snap),rad_to_deg(elbow_roll),rad_to_deg(roll),error*1000.,misses])

# The faults of a stiff walk: knees that never straighten, a trunk in one
# piece, arms and legs in step, and feet planted wide of the body.
func gait(lab) -> void:
	var rig: Rig = lab.actor.rig
	for pace: float in [Motion.WALK,Motion.SPRINT]:
		var m := Motion.new(0.,Ground.new())
		for i in 360: m.advance(lab.STEP,Vector3.BACK if m.pos.z<30. else Vector3.ZERO,pace,false,false,false)
		var knee := Vector2(INF,-INF)
		var stance := INF
		var rise := Vector2(INF,-INF)
		var turn := 0.
		var width := 0.
		var arms := Vector2.ZERO
		var opposed := 0.
		var samples := 0
		m.shift(Vector3.BACK*(-3.-m.pos.z))
		for i in 240:
			m.advance(lab.STEP,Vector3.BACK,pace,false,false,false)
			rig.apply(m)
			knee = Vector2(minf(knee.x,rig.knee_bend.x),maxf(knee.y,rig.knee_bend.x))
			var u := m.phase*.5
			if u>.25 and u<.45: stance = minf(stance,rig.knee_bend.x)
			var y: float = (rig.pose.Pelvis*rig.pivot("Pelvis")).y
			rise = Vector2(minf(rise.x,y),maxf(rise.y,y))
			var hips: Vector3 = rig.pose.Pelvis.basis.x
			var ribs: Vector3 = rig.pose.Chest.basis.x
			turn = maxf(turn,absf(atan2(hips.z,hips.x)-atan2(ribs.z,ribs.x)))
			if m.feet[0].planted: width = maxf(width,absf((rig.local*m.feet[0].anchor.origin).x))
			var hand: float = (rig.pose["Hand.L"]*rig.pivot("Hand.L")).z-(rig.pose["Hand.R"]*rig.pivot("Hand.R")).z
			var boot: float = rig.foot[0].origin.z-rig.foot[1].origin.z
			arms = Vector2(minf(arms.x,hand),maxf(arms.y,hand))
			opposed += hand*boot
			samples += 1
		var name := "walk" if pace==Motion.WALK else "sprint"
		var bounce := rise.y-rise.x
		print("%s: knee %.0f to %.0f deg, hips rise %.1f cm, trunk turn %.1f deg, half track %.1f cm, hands %.0f cm"%[name.capitalize(),
			rad_to_deg(knee.x),rad_to_deg(knee.y),bounce*100.,rad_to_deg(turn),width*100.,(arms.y-arms.x)*50.])
		expect(opposed<0.,name+" swings each arm with the other leg")
		expect(turn>deg_to_rad(6.) and turn<deg_to_rad(28.),name+" turns the ribs against the hips")
		if pace==Motion.WALK:
			expect(stance<deg_to_rad(12.),"the standing knee straightens at mid stance")
			expect(knee.y>deg_to_rad(52.) and knee.y<deg_to_rad(75.),"walking knee folds to clear the floor")
			expect(bounce>.015 and bounce<.055 and width<.075,"walk rises over each leg on a narrow track")
		else:
			expect(knee.y>deg_to_rad(90.) and knee.y<deg_to_rad(128.),"sprint recovers the heel high")
			expect(bounce>.03 and bounce<.11 and width<.06,"sprint bounces on a narrow track")

# A foot that stops turning as it leaves the floor reads as a pause, and a
# joint that changes speed within one tick reads as a snap.
func flow(lab) -> void:
	var rig: Rig = lab.actor.rig
	const TICK := 1./480.
	for pace: float in [.7,Motion.WALK,1.7,3.05,Motion.SPRINT]:
		var m := Motion.new(0.,Ground.new())
		for i in 480*4:
			m.advance(TICK,Vector3.BACK,pace,false,false,false)
			if m.pos.z>12.: m.shift(Vector3.BACK*(-3.-m.pos.z))
		m.shift(Vector3.BACK*(-3.-m.pos.z))
		var rows: Array[Vector3] = []
		var hips: Array[float] = []
		var down: Array[bool] = []
		for i in roundi(4.*m.period/TICK):
			rig.apply(m)
			var foot: Basis = rig.pose["Foot.L"].basis
			rows.append(Vector3(atan2(-foot.z.y,foot.y.y),rig.knee_bend.x,m.phase*.5))
			hips.append((rig.pose.Pelvis*rig.pivot("Pelvis")).y)
			down.append(m.feet[0].planted)
			m.advance(TICK,Vector3.BACK,pace,false,false,false)
		var slowest := INF
		var snap := 0.
		var drop := 0.
		var off := -1.
		for i in rows.size()-1:
			if down[i] and not down[i+1]: off = rows[i].z
		for i in range(1,rows.size()-1):
			var rate := (rows[i+1]-rows[i])/TICK
			if absf(rows[i].z-off)<.09: slowest = minf(slowest,absf(rate.x)+absf(rate.y))
			snap = maxf(snap,absf(rows[i+1].y-2.*rows[i].y+rows[i-1].y)/TICK)
			drop = maxf(drop,absf(hips[i+1]-hips[i])/TICK)
		print("%.2f m/s: toe-off %.0f%%, trailing leg never under %.0f deg/s, knee snap %.0f deg/s, hips %.2f m/s"%[
			pace,off*100.,rad_to_deg(slowest),rad_to_deg(snap),drop])
		expect(off>0. and slowest>deg_to_rad(110.),"trailing leg keeps moving through toe-off at %.2f m/s"%pace)
		expect(snap<deg_to_rad(520.) and drop<1.2,"knee and hips change speed smoothly at %.2f m/s"%pace)
		if pace==Motion.WALK: expect(off>.57 and off<.63,"walk leaves the floor at three fifths of a stride")

func manual(lab) -> void:
	key(lab,KEY_5)
	expect(not lab.guided and lab.motion.near_ladder(),"lower station")
	for code in [KEY_5,KEY_6,KEY_9,KEY_0]:
		key(lab,code)
		var m: Motion = lab.motion
		m.pos.x += .34
		m.yaw = -2.7
		for f in m.feet: f.reset(m.pos,m.yaw)
		for i in 1500: m.advance(lab.STEP,Vector3.ZERO,0.,false,false,i==0)
		expect(not m.approach and not m.on_ladder() and m.settled,"off-axis approach finishes")
		var end := Ground.HIGH if code in [KEY_5,KEY_9] else 0.
		expect(absf(m.pos.y-end)<.001,"climb in both directions")
	key(lab,KEY_2)
	key(lab,KEY_SPACE)
	lab.tick()
	expect(lab.motion.jump>=0.,"stationary jump")
	for i in 190: lab.motion.advance(lab.STEP,Vector3.ZERO,0.,false,false,false)
	expect(lab.motion.jump<0. and lab.motion.pos.y==0.,"standing landing")
	key(lab,KEY_R)
	for i in 800: lab.tick()
	key(lab,KEY_P)
	var held: Transform3D = lab.actor.model.get_node("Face").global_transform
	var clock: float = lab.motion.time
	lab._process(.05)
	key(lab,KEY_F)
	expect(not lab.actor.flight and lab.actor.clothes.get_node("Base").visible,"uniform swap")
	expect(clock==lab.motion.time and held==lab.actor.model.get_node("Face").global_transform,"pose holds through swap")
	key(lab,KEY_U)
	expect(lab.actor.figure.visible and not lab.actor.clothes.get_node("Base").visible,"training body reference")
	key(lab,KEY_X)
	expect(lab.actor.figure.visible and lab.actor.clothes.get_node("Base").visible,"split reference")
	for i in 4: key(lab,KEY_V)
	expect(lab.focus==0 and lab.motion.time==clock and held==lab.actor.model.get_node("Face").global_transform,"focus cycle preserves pose")
	key(lab,KEY_X)
	key(lab,KEY_PERIOD)
	expect(is_equal_approx(lab.motion.time-clock,1./30.) and lab.frozen,"single frame advance")
	key(lab,KEY_D)
	expect(not lab.guided,"take over")

func run() -> void:
	var initial := get_node_count()
	var lab = LAB.instantiate()
	root.add_child(lab)
	lab.set_process(false)
	var boots := []
	for fit in ["Flight","Base"]:
		boots.append(tread(lab.actor.clothes.get_node(fit+"/"+fit+"Rubber"),lab.actor.rig))
	tour(lab,boots)
	sprint(lab,boots)
	reversals(lab)
	cuts(lab)
	gait(lab)
	flow(lab)
	ladder(lab,boots)
	print("All routes %d samples, sink %.2f mm, gap %.2f mm, rung overlap %.2f mm"%[
		loaded,penetration*1000.,hover*1000.,rung_overlap*1000.])
	expect(loaded>3900 and penetration<.005 and hover<.005 and rung_overlap<.001,"all routes clear the deck and rungs")
	manual(lab)
	free_arms(lab)
	clothing(lab)
	hands(lab)
	lab.free()
	expect(get_node_count()==initial,"release field scene")
	print("FIELDCHECK DONE checks=%d failures=%d"%[checks,failures])
	quit(1 if failures else 0)
