extends SceneTree

const LAB := preload("res://tools/field_lab.tscn")
const Ground := preload("res://tools/field/ground.gd")
const Motion := preload("res://tools/field/motion.gd")
const Rig := preload("res://tools/field/rig.gd")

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
			var gap := point.y-Ground.height(point.x,point.z)
			if m.on_ladder():
				for j in range(1,Ground.STEPS):
					var at := Ground.rung(j,0.)
					var dz := .0775-absf(point.z-at.z-.07)
					var dy := point.y-at.y
					if dz>0. and dy>-.046:
						rung_overlap = maxf(rung_overlap,minf(dz,minf(-dy,.046+dy)))
						gap = minf(gap,dy)
			lowest = minf(lowest,gap)
		penetration = maxf(penetration,-lowest)
		if m.feet[i].planted:
			loaded += 1
			hover = maxf(hover,lowest)

func tour(lab) -> void:
	var m: Motion = lab.motion
	var rig: Rig = lab.actor.rig
	var boots := []
	for fit in ["Flight","Base"]:
		boots.append(tread(lab.actor.clothes.get_node(fit+"/"+fit+"Rubber"),rig))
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
	print("Tread samples in stance %d, sink %.2f mm, hover %.2f mm, rail error %.2f mm"%[
		loaded,penetration*1000.,hover*1000.,reach*1000.])

func manual(lab) -> void:
	key(lab,KEY_5)
	expect(not lab.guided and lab.motion.near_ladder(),"lower station")
	for code in [KEY_5,KEY_6]:
		key(lab,code)
		var m: Motion = lab.motion
		m.pos.x = .34
		m.yaw = -2.7
		for f in m.feet: f.reset(m.pos,m.yaw)
		for i in 1500: m.advance(lab.STEP,Vector3.ZERO,0.,false,false,i==0)
		expect(not m.approach and not m.on_ladder() and m.settled,"off-axis approach finishes")
		var end := Ground.HIGH if code==KEY_5 else 0.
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
	key(lab,KEY_PERIOD)
	expect(is_equal_approx(lab.motion.time-clock,1./30.) and lab.frozen,"single frame advance")
	key(lab,KEY_D)
	expect(not lab.guided,"take over")

func run() -> void:
	var initial := get_node_count()
	var lab = LAB.instantiate()
	root.add_child(lab)
	lab.set_process(false)
	tour(lab)
	manual(lab)
	lab.free()
	expect(get_node_count()==initial,"release field scene")
	print("FIELDCHECK DONE checks=%d failures=%d"%[checks,failures])
	quit(1 if failures else 0)
