extends SceneTree

const LAB := preload("res://tools/portrait_lab.tscn")
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("PORTRAIT FAIL ",what)

func key(lab, code: Key, pressed := true) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = pressed
	lab._input(e)
	lab.apply()

func morph(node: MeshInstance3D, id: String) -> float:
	return node.get_blend_shape_value(node.find_blend_shape_by_name(id))

func eye_projection(lab) -> void:
	# Measure the opening in the orthographic studio. A deep outer
	# corner makes the near eye grow as the head turns.
	var rim: MeshInstance3D = lab.model.get_node("Waterline")
	var vertices: PackedVector3Array = rim.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var iris: MeshInstance3D = lab.model.get_node("Iris")
	var data := iris.mesh.surface_get_arrays(0)
	var disc: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	for side in [-1.,1.]:
		var inside := Vector3.ZERO
		var outside := Vector3.ZERO
		for i in disc.size():
			if disc[i].x*side <= 0.: continue
			if uvs[i].is_equal_approx(Vector2(.25,.5)): inside = disc[i]
			if uvs[i].is_equal_approx(Vector2(.75,.5)): outside = disc[i]
		var span := absf(outside.x-inside.x)
		expect(absf(span-.009348)<.00005,"frontal half-width of each iris")
		var drop := inside.z-outside.z
		expect(drop>.19*span and drop<.31*span,"iris turns gently across the pupil")
		var front := Vector2(INF,-INF)
		var turn := Vector2(INF,-INF)
		var lids := Vector2(INF,-INF)
		for p in vertices:
			if p.x*side <= 0.: continue
			if absf(absf(p.x)-.038)<.00001:
				lids = Vector2(minf(lids.x,p.y),maxf(lids.y,p.y))
			var x := (p.x+p.z)*sqrt(.5)
			front = Vector2(minf(front.x,p.x),maxf(front.y,p.x))
			turn = Vector2(minf(turn.x,x),maxf(turn.y,x))
		expect(absf(front.y-front.x-.038)<.00005,"frontal opening width")
		expect(absf(lids.x+.00589)<.00005 and absf(lids.y-.006688)<.00005,"lid heights at midspan")
		var ratio := (turn.y-turn.x)/(front.y-front.x)
		if side < 0.:
			expect(ratio>.80 and ratio<1.,"near opening narrows at 45 degrees")
		else:
			expect(ratio>.4 and ratio<.64,"far opening remains readable at 45 degrees")

func hair_contact(hair: MeshInstance3D) -> void:
	# Missing or constant UV2 values flatten the gaps between lifted locks.
	var arrays := hair.mesh.surface_get_arrays(0)
	var values: Variant = arrays[Mesh.ARRAY_TEX_UV2]
	if values == null:
		expect(false,"missing hair contact on "+str(hair.name))
		return
	var mask: PackedVector2Array = values
	var count := 0
	var shaded := 0
	var clear := 0
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		if vertices[i].y<.05: continue
		count += 1
		if mask[i].x>.55: shaded += 1
		if mask[i].x<.10: clear += 1
	expect(count>0 and shaded>count*.05 and clear>count*.05,"layer contrast on "+str(hair.name))

func fringe_continuity(fringe: MeshInstance3D) -> void:
	# Sharing one material can disguise detached locks. Walk triangles
	# across shared vertices in the imported mesh to check the crown.
	var mesh := MeshDataTool.new()
	if mesh.create_from_surface(fringe.mesh,0)!=OK:
		expect(false,"read fringe triangles")
		return
	var seen := PackedByteArray()
	seen.resize(mesh.get_face_count())
	# By area: a loose strand has as many triangles as a broad lock.
	var largest := 0.
	var total := 0.
	for start in mesh.get_face_count():
		if seen[start]: continue
		var pending: Array[int] = [start]
		seen[start] = 1
		var count := 0.
		while not pending.is_empty():
			var face: int = pending.pop_back()
			var a := mesh.get_vertex(mesh.get_face_vertex(face,0))
			var b := mesh.get_vertex(mesh.get_face_vertex(face,1))
			count += (b-a).cross(mesh.get_vertex(mesh.get_face_vertex(face,2))-a).length()
			total += (b-a).cross(mesh.get_vertex(mesh.get_face_vertex(face,2))-a).length()
			for corner in 3:
				var vertex := mesh.get_face_vertex(face,corner)
				for adjacent in mesh.get_vertex_faces(vertex):
					if seen[adjacent]: continue
					seen[adjacent] = 1
					pending.append(adjacent)
		largest = maxf(largest,count)
	expect(largest > total*.6,"a continuous sweep carries the fringe, %.2f of its area"%(largest/total))

func check_finish(lab) -> void:
	key(lab,KEY_R)
	var face: MeshInstance3D = lab.model.get_node("Face")
	var mouth: MeshInstance3D = lab.model.get_node("Mouth")
	var iris: MeshInstance3D = lab.model.get_node("Iris")
	var brow: MeshInstance3D = lab.model.get_node("Brow")
	var skull := face.mesh
	var strokes := mouth.mesh
	var finish: ShaderMaterial = lab.materials.Face
	expect(lab.refined and finish.shader==lab.FACE_SHADER,"new facial treatment by default")
	var map: Texture2D = finish.get_shader_parameter("hair_depth")
	expect(map!=null and map.get_size()==Vector2(512,384),"fringe depth bound")
	if map!=null:
		var img := map.get_image()
		expect(img.get_pixel(256,44).r>.35 and img.get_pixel(256,318).r<.01,"fringe above clear chin")
	expect(is_equal_approx(lab.materials.Iris.get_shader_parameter("iris_lift"),1.75),"neutral iris height")
	key(lab,KEY_4)
	for mesh in [mouth,brow]:
		expect(morph(mesh,"CornerL")>.9 and morph(mesh,"CornerR")<.2,"asymmetric expression on "+str(mesh.name))
	key(lab,KEY_5)
	expect(morph(mouth,"Part")==1. and morph(mouth,"CornerL")==0.,"part lips independently")
	expect(morph(brow,"Part")==1. and morph(brow,"CornerL")==0.,"raised brow follows pose")
	key(lab,KEY_2)
	key(lab,KEY_B)
	expect(morph(mouth,"Smile")==1. and morph(face,"Smile")==0.,"closed lids while smiling")
	key(lab,KEY_B,false)
	expect(morph(face,"Smile")==1.,"cheeks follow the smile after reopening")
	key(lab,KEY_V)
	key(lab,KEY_G)
	expect(morph(iris,"LookLeft")>.7 and morph(iris,"LookRight")==0.,"gaze counters right turn")
	lab.yaw = -lab.yaw
	lab.apply()
	expect(morph(iris,"LookRight")>.7 and morph(iris,"LookLeft")==0.,"gaze counters left turn")
	var pose := face.global_transform
	var count := get_node_count()
	for i in 4:
		key(lab,KEY_P)
		expect(not lab.refined and lab.materials.Face.shader==load(lab.Head.SURFACE),"original lighting")
		expect(mouth.mesh!=strokes and not lab.controls.has("Part"),"restore original expression meshes")
		expect(morph(mouth,"Smile")==1. and morph(iris,"LookRight")>.7,"keep expression and gaze")
		key(lab,KEY_P)
		expect(face.mesh==skull and face.global_transform==pose,"same head and orientation")
		expect(mouth.mesh==strokes and lab.materials.Face==finish,"reuse new strokes and material")
		expect(lab.controls.Part.size()==2,"rebind one brow and mouth")
	expect(count==get_node_count(),"no duplicate nodes on comparison")
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_RIGHT
	drag.relative = Vector2(0,65)
	lab._input(drag)
	lab.apply()
	expect(not lab.watch_camera and lab.materials.Iris.get_shader_parameter("iris_lift")<1.3,"downward manual glance")
	key(lab,KEY_R)
	expect(lab.corners==Vector2.ZERO and lab.part_lips==0. and lab.gaze==Vector2.ZERO,"reset new controls")

func speech(lab) -> void:
	var mouth: MeshInstance3D = lab.model.get_node("Mouth")
	var face: MeshInstance3D = lab.model.get_node("Face")
	var tongue: MeshInstance3D = lab.model.get_node("Tongue")
	var length: float = lab.voice.stream.get_length()
	expect(length>10.0 and length<10.04,"reference dialogue duration")
	var last := -1.
	var ordered := true
	for cue: Array in lab.Dialogue.CUES:
		ordered = ordered and cue[0]>last and cue[0]<length
		last = cue[0]
	expect(ordered,"lip cues within the recording")
	var count := get_node_count()
	key(lab,KEY_P)
	lab.sample_line(2.34)
	lab.apply()
	expect(lab.refined and lab.speaking,"dialogue uses the expressive face")
	expect(not mouth.visible and tongue.visible,"show recessed mouth for speech")
	for time in [2.34,4.68,7.77]:
		lab.sample_line(time)
		expect(lab.line.lips.x==0. and lab.line.lips.z==0.,"sealed B or M at "+str(time))
	lab.sample_line(2.52)
	lab.apply()
	var rounded: Vector4 = lab.materials.Face.get_shader_parameter("diction")
	expect(rounded.y<-.9 and rounded.x>.24,"rounded blue vowel")
	lab.sample_line(2.86)
	lab.apply()
	var turn := face.transform
	expect(lab.line.jaw>.80 and lab.line.jaw<lab.line.lips.x and lab.line.lips.x>.9,"lips lead jaw on dot")
	expect(lab.model.get_node("Rib").transform==Transform3D.IDENTITY and turn!=Transform3D.IDENTITY,
		"head turns without moving collar")
	expect(turn==tongue.transform,"inside of mouth follows the skull")
	lab.sample_line(2.91)
	expect(lab.line.jaw>.92 and lab.line.lips.x>.9,"sustained open dot vowel")
	lab.sample_line(1.86)
	lab.apply()
	expect(morph(tongue,"Curl")>.9,"raised tongue on TH")
	lab.sample_line(1.42)
	expect(lab.gaze.x>.63 and absf(lab.line.head.y)<.03,"glance leads head")
	lab.sample_line(3.39)
	lab.apply()
	expect(morph(face,"BlinkL")==1. and morph(face,"Smile")==0.,"close lids in pause")
	lab.sample_line(5.85)
	lab.apply()
	expect(lab.smile>.8 and lab.line.cheeks.x>.5 and lab.line.cheeks.y>.5,"smiling cheeks")
	expect(lab.materials.Face.get_shader_parameter("cheek_lift")==lab.line.cheeks,"cheek shading follows pose")
	lab.sample_line(2.86)
	lab.apply()
	expect(face.transform==turn,"frame independent of playback order")
	lab.stop_line()
	expect(mouth.visible and not tongue.visible and not lab.speaking,"return to the still mouth")
	expect(face.transform==Transform3D.IDENTITY and lab.smile==0. and lab.lids==Vector2.ZERO,"neutral face after playback")
	expect(count==get_node_count(),"no nodes added by dialogue")

func run() -> void:
	var lab = LAB.instantiate()
	root.add_child(lab)
	lab.set_process(false)
	if lab.model == null:
		quit(1)
		return
	var face: MeshInstance3D = lab.model.get_node("Face")
	var iris: MeshInstance3D = lab.model.get_node("Iris")
	var mouth: MeshInstance3D = lab.model.get_node("Mouth")
	var outline: MeshInstance3D = lab.model.get_node("Liner")
	var total := 0
	for node in lab.model.find_children("*","MeshInstance3D",true,false):
		expect(not str(node.name).containsn("nostril"),"no nostrils under the nose")
		for i in node.mesh.get_surface_count():
			var index = node.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX]
			if index!=null: total += index.size()/3
	print("Head %d triangles"%total)
	expect(total>20000 and total<45000,"head triangle budget")
	expect(absf(face.get_aabb().size.y-.21219)<.001,"head height in metres")
	expect(absf(face.get_aabb().size.z-.2105)<.001,"skull and facial projection in profile")
	# Walk down the midline. Two lips with a crease between them, set well
	# behind the nose, over a chin that comes forward again.
	var skin: PackedVector3Array = face.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var ahead := func(mm: float) -> float:
		var front := -INF
		for p in skin:
			if absf(p.x)<.0035 and absf(p.y+mm*.001)<.0011: front = maxf(front,p.z)
		return front*1000.
	var nose: float = ahead.call(26.6)
	var upper: float = ahead.call(50.2)
	var crease: float = ahead.call(51.7)
	var lower: float = ahead.call(55.)
	var hollow: float = ahead.call(63.)
	print("Profile: nose %.1f mm past the lips, crease %.1f mm, hollow %.1f mm"%[nose-upper,upper-crease,lower-hollow])
	expect(nose-upper>9. and nose-upper<17.,"nose length over the lips")
	expect(upper-crease>.3 and lower-crease>-.6 and absf(upper-lower)<3.,"two lips in profile")
	expect(lower-hollow>1. and lower-hollow<8.,"lips do not jut over the chin")
	expect(iris.get_aabb().position.z > .035,"iris in front of the head origin")
	# The underside should rise toward the ear even when viewed from below.
	var chin := face.get_aabb().position.y
	var underside := INF
	var points: PackedVector3Array = face.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for point in points:
		if absf(point.z)<.001:
			underside = minf(underside,point.y)
	expect(underside-chin>.020 and underside-chin<.030,"jaw rises behind the chin")
	var height := iris.get_aabb().get_center().y-chin
	expect(height>.081 and height<.086,"eye line to chin")
	for name in ["BlinkL","BlinkR","LookLeft","LookRight","LookUp","LookDown","Focus","Smile"]:
		expect(lab.controls.has(name),"imported "+name)
	if failures:
		lab.free()
		quit(1)
		return

	check_finish(lab)
	eye_projection(lab)
	fringe_continuity(lab.model.get_node("Fringe"))
	for section in ["Hair","Fringe"]:
		hair_contact(lab.model.get_node(section))
	key(lab,KEY_R)
	for angle in [Vector2(45,0),Vector2(45,-22),Vector2(0,-22),Vector2(-45,-22),Vector2(-45,0),Vector2.ZERO]:
		key(lab,KEY_V)
		var pose := Vector2(rad_to_deg(lab.yaw),rad_to_deg(lab.tilt))
		expect(lab.paused and pose.is_equal_approx(angle),"review angle "+str(angle))
	key(lab,KEY_R)
	key(lab,KEY_B)
	expect(morph(face,"BlinkL")==1. and morph(outline,"BlinkR")==1.,"lid and lash close together")
	expect(iris.find_blend_shape_by_name("BlinkL")==-1,"blink cannot flatten the iris")
	key(lab,KEY_B,false)
	expect(morph(face,"BlinkR")==0. and morph(outline,"BlinkL")==0.,"release blink")
	key(lab,KEY_2)
	expect(morph(mouth,"Smile")==1. and morph(face,"Smile")==1.,"smile moves lips and cheeks")
	key(lab,KEY_3)
	expect(morph(mouth,"Smile")==0. and morph(lab.model.get_node("Brow"),"Focus")==1.,"focus replaces smile")
	var e := InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_RIGHT
	e.relative = Vector2(52,-62)
	lab._input(e)
	lab.apply()
	expect(morph(iris,"LookUp")>.7 and morph(iris,"LookRight")>.5,"gaze changes independently")
	expect(morph(iris,"LookLeft")==0. and lab.yaw==0.,"no opposing look or head turn")
	key(lab,KEY_B)
	expect(morph(iris,"LookUp")>.7 and morph(face,"LookUp")==0.,"closed lids ignore the upward glance")
	expect(morph(outline,"LookUp")==0.,"closed lashes stay with the lid")
	key(lab,KEY_B,false)
	expect(morph(face,"LookUp")>.7 and morph(outline,"LookUp")>.7,"reopen into the held gaze")
	key(lab,KEY_H)
	for name in ["Hair","Fringe","Pin"]:
		expect(not lab.model.get_node(name).visible,"hide "+name)
	key(lab,KEY_H)
	expect(lab.model.get_node("Hair").visible,"restore hair")
	var style: bool = lab.cel
	var before: Transform3D = lab.model.transform
	var look: Vector2 = lab.gaze
	key(lab,KEY_C)
	for part in ["Face","Fringe","Hair"]:
		expect(lab.materials[part].get_shader_parameter("cel") != style,"shade switch on "+part)
	expect(before==lab.model.transform and look==lab.gaze,"same pose for lighting comparison")
	expect(is_equal_approx(lab.materials.Iris.get_shader_parameter("look_x"),look.x),"glint follows gaze")
	key(lab,KEY_C)
	expect(lab.cel==style,"restore shading")
	for i in 4:
		key(lab,KEY_L)
		expect(lab.light==(i+1)%4,"cycle light")
	key(lab,KEY_R)
	expect(morph(iris,"LookRight")==0. and morph(face,"Smile")==0.,"reset pose")
	for i in 16:
		lab._pose(i)
		lab.apply()
		expect(lab.model.transform.is_finite(),"valid view %d"%i)
	speech(lab)
	lab.free()
	print("PORTRAITCHECK DONE checks=%d failures=%d"%[checks,failures])
	quit(1 if failures else 0)
