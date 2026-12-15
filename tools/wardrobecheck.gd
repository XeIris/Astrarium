extends SceneTree

const LAB := preload("res://tools/wardrobe_lab.tscn")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("WARDROBE FAIL ",what)

func key(lab, code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	lab._input(e)
	lab.apply()

func inspect_fit(lab, name: String) -> void:
	var fit: Node3D = lab.clothes.get_node(name)
	expect(fit.is_visible_in_tree(),name+" selected")
	var low := Vector2(INF,INF)
	var tall := 0.
	var count := 0
	var jacket := name+("Canvas" if name=="Flight" else "Marine")
	var pants := name+("Canvas" if name=="Flight" else "Twill")
	var hands := name+("Glove" if name=="Flight" else "Skin")
	var fork := INF
	var tips := Vector2(INF,INF)
	var depth := Vector2(-INF,-INF)
	var peak := Vector2.ZERO
	var zipper := -INF
	for node: MeshInstance3D in fit.find_children("*","MeshInstance3D"):
		expect(node.skin!=null and node.get_node(node.skeleton)==lab.skeleton,str(node.name)+" uses the body rig")
		var local: Transform3D = lab.clothes.global_transform.affine_inverse()*node.global_transform
		var data := node.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var mask: Variant = data[Mesh.ARRAY_TEX_UV2]
		expect(mask != null and mask.size()==points.size(),str(node.name)+" imports the contact channel")
		var near := 0
		var clear := 0
		for i in points.size():
			var p: Vector3 = local*points[i]
			if not p.is_finite() or absf(p.x)>.35 or absf(p.z)>.25:
				expect(false,str(node.name)+" finite and in metres")
				break
			var side := int(p.x>0.)
			# Sample in the outfit frame, independent of zoom and rotation.
			var x := absf(p.x)
			if node.name==pants and x<.001 and p.y>.65:
				fork = minf(fork,p.y)
			if node.name==hands and x>.185 and p.y>.5:
				tips[side] = minf(tips[side],p.y)
			if node.name==jacket and p.y>1.17 and p.y<1.35:
				if x<.003:
					zipper = maxf(zipper,p.z)
				if x>.051 and x<.067 and p.z>depth[side]:
					depth[side] = p.z
					peak[side] = p.y
			low[side] = minf(low[side],p.y)
			tall = maxf(tall,p.y)
			if mask!=null:
				if mask[i].x>.25: near += 1
				if mask[i].x<.05: clear += 1
		if str(node.name)==name+"Canvas":
			expect(near>50 and clear>50,name+" fabric has contact shadows and clear areas")
		count += points.size()
	expect(count>0 and tall>1.5 and tall<lab.EYES,name+" reaches the head")
	expect(low.length()<.001,name+" left and right soles on the floor")
	expect(fork>.765 and fork<.80,name+" trouser fork")
	expect(zipper>.125 and zipper<.146,name+" zipper bridge")
	for side in 2:
		expect(tips[side]>.68 and tips[side]<.71,name+" relaxed hand height")
		expect(peak[side]>1.238 and peak[side]<1.28,name+" panel height")
		expect(depth[side]>zipper+.012 and depth[side]<zipper+.028,name+" chest curvature")
	print("%s fork %.3f m, panel depth %.3f m, zipper %.3f m"%[name,fork,depth.x,zipper])
	for id in ["Tape","Alloy","Hide","Rubber","Skin","Knit"]:
		var mat: ShaderMaterial = lab.materials.get(name+id)
		expect(mat!=null and mat.get_shader_parameter("finish")==lab.FINISH[id],name+" "+id+" finish")

func check_leg(points: PackedVector3Array) -> void:
	# Transverse sections in the barefoot frame keep the stance independent
	# of the camera and the folds on either set of trousers.
	var knee := Rect2(Vector2(.102,.0),Vector2.ZERO)
	var calf := Rect2(Vector2(.114,-.023),Vector2.ZERO)
	var ankle := Rect2(Vector2(.122,-.014),Vector2.ZERO)
	var heel := INF
	var toe := -INF
	var arch := INF
	var contacts := Vector2i.ZERO
	for p in points:
		var section := Vector2(absf(p.x),p.z)
		if absf(p.y-.457)<.003: knee = knee.expand(section)
		if absf(p.y-.325)<.003: calf = calf.expand(section)
		if absf(p.y-.125)<.003: ankle = ankle.expand(section)
		if p.y>.095: continue
		heel = minf(heel,p.z)
		toe = maxf(toe,p.z)
		if absf(p.z-.03)<.004: arch = minf(arch,p.y)
		if p.y<.0003:
			if p.z<-.025: contacts.x += 1
			if p.z>.077 and p.z<.12: contacts.y += 1
	expect(knee.size.x>.075 and knee.size.x<.086 and knee.end.y<.055,"knee width and forward reach")
	expect(ankle.get_center().distance_to(Vector2(.122,-.014))<.004 and ankle.size.x>.04,"ankle over boot")
	expect(calf.get_center().x>knee.get_center().x and calf.get_center().x<ankle.get_center().x,"calf stays inside stance")
	expect(calf.position.y<knee.position.y-.022 and calf.end.y<knee.end.y-.015,"calf fullness behind shin")
	expect(contacts.x>5 and contacts.y>5 and arch>.002 and arch<.009,"heel and ball planted with a raised arch")
	var length := toe-heel
	var fraction := (ankle.get_center().y-heel)/length
	expect(length>.235 and length<.255 and fraction>.225 and fraction<.265,"ankle position along sole")

func section(data: Array, height: float) -> PackedVector2Array:
	# Intersect the triangles at the tape height, independent of vertex spacing.
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var cut := PackedVector2Array()
	for i in range(0,indices.size(),3):
		var a := points[indices[i+2]]
		for j in 3:
			var b := points[indices[i+j]]
			if (a.y<height)!=(b.y<height):
				var p := a.lerp(b,(height-a.y)/(b.y-a.y))
				cut.append(Vector2(p.x,p.z))
			a = b
	return cut

func tape_length(cut: PackedVector2Array) -> float:
	# A taut tape spans concavities in the fabric.
	if cut.size()<3: return 0.
	var hull := Geometry2D.convex_hull(cut)
	var length := 0.
	for i in hull.size():
		length += hull[i].distance_to(hull[i-1])
	return length

func check_top(cut: PackedVector2Array, points: PackedVector3Array) -> void:
	var peak: Array[Vector2] = [Vector2.ZERO,Vector2.ZERO]
	var center := 0.
	for p in cut:
		var side := int(p.x>0.)
		if p.y>peak[side].y: peak[side] = p
		if absf(p.x)<.002: center = maxf(center,p.y)
	for point: Vector2 in peak:
		expect(absf(point.x)>.044 and absf(point.x)<.064,"top rounds outside the centre panel")
		expect(point.y-center>.004 and point.y-center<.009,"knit spans the sternum")
		var breadth := 0.
		for p in cut:
			if p.x*point.x>0. and p.y>=point.y-.01:
				breadth = maxf(breadth,absf(p.x))
		expect(breadth>.078 and breadth<.089,"broad leading curve of the training top")
		# The upper slope is longer than the turn into the lower band.
		var low := INF
		var high := -INF
		for p in points:
			if absf(p.x-point.x)<.002 and p.z>=point.y-.010 and p.y>1.:
				low = minf(low,p.y)
				high = maxf(high,p.y)
		expect(low>1.184 and low<1.196 and high>1.258 and high<1.271,"rounded side silhouette")

func check_body(lab) -> void:
	var shell: MeshInstance3D = lab.skeleton.get_node("Figure")
	expect(lab.fitting and shell.is_visible_in_tree(),"open on fitting body")
	expect(not lab.clothes.get_node("Flight").visible and not lab.clothes.get_node("Base").visible,"only body on entry")
	var height := shell.get_aabb().size.y
	expect(height>1.50 and height<1.52,"barefoot shell reaches portrait")
	expect(is_equal_approx(lab.figure.position.y-lab.clothes.position.y,lab.FOOTBED),"reference registered at boot footbed")
	var ranges := {}
	var bust := 0.
	var underbust := 0.
	var floor_y := Vector2(INF,INF)
	for i in shell.mesh.get_surface_count():
		var id := shell.mesh.surface_get_material(i).resource_name
		var data := shell.mesh.surface_get_arrays(i)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var mat: ShaderMaterial = shell.get_surface_override_material(i)
		expect(mat!=null and mat.get_shader_parameter("fabric")>=0,"mapped body material "+id)
		var layers := Vector2i.ZERO
		for p in points:
			if not p.is_finite():
				expect(false,"finite body vertex")
				break
			var side := int(p.x>0.)
			floor_y[side] = minf(floor_y[side],p.y)
			if absf(p.x)<.090 and p.z>.04:
				if p.y>.737 and p.y<.915: layers.x += 1
				if p.y>1.136 and p.y<1.266: layers.y += 1
		ranges[id] = layers
		if id=="Skin": check_leg(points)
		if id=="Jersey":
			var cut := section(data,1.220)
			check_top(cut,points)
			bust = tape_length(cut)
		if id=="Elastic":
			var cut := section(data,1.132)
			underbust = tape_length(cut)
			var front := 0.
			for p in cut: front = maxf(front,p.y)
			expect(front>.08 and front<.095,"lower edge returns to the ribs")
	print("Training top circumference %.1f cm, band %.1f cm"%[bust*100.,underbust*100.])
	expect(absf(underbust-.701)<.004 and absf(bust-.845)<.004,"standing fit tape lengths")
	expect(floor_y.length()<.0002,"both feet stand on the floor")
	expect(ranges.has("Binding") and ranges.has("Elastic"),"separate binding and elastic")
	expect(ranges.get("Skin")==Vector2i.ZERO,"covered front panels")
	var panels: Vector2i = ranges.get("Jersey",Vector2i.ZERO)
	expect(panels.x>200 and panels.y>200,"upper and lower panels present")
	var pose: Transform3D = lab.model.global_transform
	key(lab,KEY_M)
	expect(lab.guides and lab.marks.footbed==lab.FOOTBED,"barefoot height guides")
	key(lab,KEY_X)
	expect(lab.split and lab.figure.visible and lab.clothes.get_node("Flight").visible,"compare body and flight")
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.shift_pressed = true
	drag.position = Vector2(root.size.x*.37,20.)
	lab._input(drag)
	lab.apply()
	expect(absf(lab.divider-.37)<.01,"comparison divider moves")
	for id in ["FigureSkin","FlightCanvas","BaseMarine"]:
		expect(is_equal_approx(lab.materials[id].get_shader_parameter("divider"),lab.divider),"matching divider on "+id)
	key(lab,KEY_F)
	expect(lab.figure.visible and lab.clothes.get_node("Base").visible,"compare body and base")
	key(lab,KEY_F)
	key(lab,KEY_X)
	key(lab,KEY_U)
	expect(not lab.figure.visible and lab.clothes.get_node("Flight").visible,"switch to flight suit")
	expect(lab.model.global_transform==pose and lab.marks.footbed==0.,"keep pose with dressed floor")
	key(lab,KEY_M)


func skin_point(lab, skin: Skin, data: Array, index: int) -> Vector3:
	# Sample the imported binding rather than trusting joint positions
	# alone. A wrong arm weight can move the top with the wrist.
	var point: Vector3 = data[Mesh.ARRAY_VERTEX][index]
	var count: int = data[Mesh.ARRAY_BONES].size()/data[Mesh.ARRAY_VERTEX].size()
	var result := Vector3.ZERO
	for i in count:
		var w: float = data[Mesh.ARRAY_WEIGHTS][index*count+i]
		if w==0.: continue
		var bind: int = data[Mesh.ARRAY_BONES][index*count+i]
		var bone: int = lab.skeleton.find_bone(skin.get_bind_name(bind))
		if bone<0: return Vector3.INF
		result += w*(lab.skeleton.get_bone_global_pose(bone)*skin.get_bind_pose(bind)*point)
	return result

func garment_point(lab, fit: String, fabric: String, target: Vector3) -> Vector3:
	var item: MeshInstance3D = lab.clothes.get_node(fit+"/"+fit+fabric)
	var data := item.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var nearest := -1
	for i in vertices.size():
		# Sample the tread blocks that bear weight, past the raised arch.
		if fabric=="Rubber" and vertices[i].y>-.0338: continue
		if nearest<0 or vertices[i].distance_squared_to(target)<vertices[nearest].distance_squared_to(target):
			nearest = i
	if nearest<0: return Vector3.INF
	expect(vertices[nearest].distance_to(target)<.045,fit+" sample on "+fabric)
	return skin_point(lab,item.skin,data,nearest)

func check_suits(lab) -> void:
	# Switch during a single-arm reach. Each material combines several
	# pattern pieces, so sample both the sleeve and the centre front.
	lab._choose(1)
	key(lab,KEY_Y)
	lab.seek_motion(.31)
	var when: float = lab.elapsed
	var face: Transform3D = lab.model.get_node("Face").global_transform
	for fit in ["Base","Flight"]:
		lab._choose(1 if fit=="Base" else 2)
		var cloth := "Marine" if fit=="Base" else "Canvas"
		var hand := "Skin" if fit=="Base" else "Glove"
		expect(lab.motion==&"Reach" and lab.elapsed==when and not lab.running,"hold reach in "+fit)
		expect(lab.model.get_node("Face").global_transform==face,fit+" holds the head")
		var raised := garment_point(lab,fit,hand,Vector3(.255,.755,.048))
		var lowered := garment_point(lab,fit,hand,Vector3(-.255,.755,.048))
		expect(raised.y>1.83 and lowered.y<.85,fit+" hands follow opposite wrists")
		var sleeve := garment_point(lab,fit,cloth,Vector3(.225,1.205,.022))
		var front := garment_point(lab,fit,cloth,Vector3(.02,1.205,.135))
		expect(sleeve.y>1.40 and absf(front.y-1.205)<.027,fit+" arm moves independently of zip")
	key(lab,KEY_X)
	key(lab,KEY_W)
	lab.seek_motion(.21875)
	expect(lab.split and lab.figure.visible and lab.clothes.get_node("Flight").visible,"compare while walking")
	for fit in ["Flight","Base"]:
		lab._choose(2 if fit=="Flight" else 1)
		var heel := garment_point(lab,fit,"Rubber",Vector3(.122,-lab.FOOTBED,-.032))
		var swing := garment_point(lab,fit,"Rubber",Vector3(-.122,-lab.FOOTBED,-.032))
		expect(absf(heel.y+lab.FOOTBED)<.002 and swing.y>.035,fit+" boot contact and swing")
		expect(lab.split and lab.motion==&"Walk" and not lab.running,fit+" keeps comparison")
	key(lab,KEY_X)
	key(lab,KEY_F)
	expect(lab.flight and lab.motion==&"Walk" and not lab.fitting,"change suits without losing the walk")
	key(lab,KEY_U)
	expect(lab.fitting and lab.motion==&"Walk","return to moving body")
	key(lab,KEY_R)

func check_motion(lab) -> void:
	var shell: MeshInstance3D = lab.skeleton.get_node("Figure")
	var jersey: Array
	for i in shell.mesh.get_surface_count():
		var data := shell.mesh.surface_get_arrays(i)
		var n: int = data[Mesh.ARRAY_VERTEX].size()
		expect(data[Mesh.ARRAY_WEIGHTS]!=null and data[Mesh.ARRAY_WEIGHTS].size()>=4*n,"weighted surface")
		expect(data[Mesh.ARRAY_TEX_UV2]!=null and data[Mesh.ARRAY_TEX_UV2].size()==n,"bind coordinates")
		if shell.mesh.surface_get_material(i).resource_name=="Jersey": jersey = data
	var closest := INF
	var marker := -1
	for i in jersey[Mesh.ARRAY_VERTEX].size():
		var delta: float = jersey[Mesh.ARRAY_VERTEX][i].distance_to(Vector3(.052,1.22,.141))
		if delta<closest:
			closest = delta
			marker = i
	expect(closest<.004,"fabric marker at the front of the top")
	var rest := skin_point(lab,shell.skin,jersey,marker)
	expect(rest.distance_to(jersey[Mesh.ARRAY_VERTEX][marker])<.001,"rest pose skinning")
	key(lab,KEY_Y)
	expect(lab.motion==&"Reach" and lab.running and lab.fitting and not lab.split,"start reach on body")
	lab.seek_motion(.3)
	var wrist: int = lab.skeleton.find_bone("Hand.L")
	var other: int = lab.skeleton.find_bone("Hand.R")
	expect(lab.skeleton.get_bone_global_pose(wrist).origin.y>1.75 and lab.skeleton.get_bone_global_pose(other).origin.y<.95,"isolated lift")
	lab.seek_motion(.63)
	var raised := skin_point(lab,shell.skin,jersey,marker)
	var local: Vector3 = lab._skin_transform("Chest").affine_inverse()*raised
	expect(local.y-rest.y>.004 and local.distance_to(rest)<.02,"fabric rises locally while the rib cage turns")
	expect(lab.skeleton.get_bone_global_pose(other).origin.y>1.75,"both arms overhead")
	var frozen: float = lab.elapsed
	lab._process(.1)
	expect(lab.elapsed==frozen,"scrub holds the pose")
	key(lab,KEY_PERIOD)
	expect(is_equal_approx(lab.elapsed,frozen+1./30.),"step one frame")
	key(lab,KEY_W)
	expect(lab.motion==&"Walk" and lab.running,"start walk")
	lab.seek_motion(.15)
	var planted := Vector3(.122,0.,-.03)
	var start: Vector3 = lab._skin_transform("Foot.L")*planted
	lab.seek_motion(.34)
	var end: Vector3 = lab._skin_transform("Foot.L")*planted
	expect(absf(start.y)<.001 and absf(end.y)<.001 and absf(start.z-end.z-lab.STRIDE*.19)<.001,"planted heel follows ground")
	expect((lab._skin_transform("Foot.R")*Vector3(-.122,0.,-.03)).y>.03,"swing foot clears the floor")
	lab._advance_motion(.125,1.)
	expect(lab.heading>0. and lab.travelled.x>0.,"steer on the studio floor")
	lab.seek_motion(0.)
	var strike: Transform3D = lab._skin_transform("Shin.L")
	lab.seek_motion(1.)
	expect(lab._skin_transform("Shin.L").is_equal_approx(strike),"seamless walk loop")
	key(lab,KEY_R)
	expect(lab.motion==&"" and lab.heading==0. and lab.fitting,"return to standing fit")
	expect(skin_point(lab,shell.skin,jersey,marker).distance_to(rest)<.0001,"release deformation")
	expect(lab.model.get_node("Face").transform==Transform3D.IDENTITY,"release head pose")

func run() -> void:
	var lab = LAB.instantiate()
	root.add_child(lab)
	lab.set_process(false)
	if lab.clothes==null:
		quit(1)
		return
	for id in ["Neck","Rib","Piping","Lining","Canvas","Edge"]:
		expect(not lab.model.get_node(id).visible,"portrait crop hidden "+id)
	check_motion(lab)
	check_suits(lab)
	check_body(lab)
	var face: MeshInstance3D = lab.model.get_node("Face")
	var hair: MeshInstance3D = lab.model.get_node("Hair")
	var crown := hair.get_aabb().end.y
	var height: float = crown+lab.EYES
	var ratio := height/(crown-face.get_aabb().position.y)
	print("Standing height %.4f m, %.2f heads"%[height,ratio])
	expect(height>1.70 and height<1.76 and ratio>6.8 and ratio<7.6,"full standing proportions")
	key(lab,KEY_2)
	key(lab,KEY_V)
	var pose := face.global_transform
	var camera_size: float = lab.camera.size
	var eyes: float = lab.model.position.y-lab.clothes.global_position.y
	expect(eyes>1.57 and eyes<1.59,"eye height in metres")
	for id in ["Flight","Base"]:
		inspect_fit(lab,id)
		key(lab,KEY_F)
		expect(not lab.clothes.get_node(id).visible,"hide "+id)
		expect(face.global_transform==pose and lab.camera.size==camera_size,"same head and camera after swap")
		expect(face.get_blend_shape_value(face.find_blend_shape_by_name("Smile"))==1.,"keep expression")
	key(lab,KEY_4)
	var selected: bool = lab.flight
	key(lab,KEY_P)
	expect(not lab.materials.FlightSkin.get_shader_parameter("refined"),"original neck lighting")
	key(lab,KEY_P)
	expect(lab.materials.BaseSkin.get_shader_parameter("refined"),"shared face and neck lighting")
	expect(lab.flight==selected and lab.camera.size==camera_size,"comparison keeps wardrobe and framing")
	key(lab,KEY_L)
	key(lab,KEY_C)
	for id in ["Face","BaseMarine","FlightCanvas"]:
		var mat: ShaderMaterial = lab.materials[id]
		expect(mat.get_shader_parameter("cel")==lab.cel and mat.get_shader_parameter("sunset")==1.,"shared lighting "+id)
	for i in lab.VIEWS.size():
		key(lab,KEY_Z)
		expect(lab.framing==(i+1)%lab.VIEWS.size() and lab.camera.size>0.,"frame "+str(i))
	lab.yaw = PI*.5
	lab.tilt = .35
	lab.apply()
	expect(absf(lab.model.global_basis.y.x)<.0001,"pitch preserves the upright profile")
	key(lab,KEY_R)
	expect(lab.framing==0 and lab.yaw==0. and lab.tilt==0.,"reset framing and turn")
	lab.line_view()
	lab.sample_line(2.86)
	lab.apply()
	var held := face.global_transform
	key(lab,KEY_F)
	expect(lab.speaking and lab.speaking_time==2.86 and face.global_transform==held,"change outfit mid-line")
	expect(lab.framing==5 and lab.camera.size<.4,"dialogue framing")
	key(lab,KEY_R)
	expect(not lab.speaking and lab.framing==0,"reset stops dialogue")
	var instances: int = lab.model.get_child_count()
	var active := get_node_count()
	for i in 20:
		key(lab,KEY_U)
		key(lab,KEY_F)
		key(lab,KEY_X)
		key(lab,KEY_Z)
	expect(active==get_node_count() and instances==lab.model.get_child_count(),"reuse outfits and framing nodes")
	lab.free()
	var idle := get_node_count()
	for i in 4:
		var fitting = LAB.instantiate()
		root.add_child(fitting)
		key(fitting,KEY_F)
		fitting.free()
		expect(get_node_count()==idle,"release wardrobe on close")
	print("WARDROBECHECK DONE checks=%d failures=%d"%[checks,failures])
	quit(1 if failures else 0)
