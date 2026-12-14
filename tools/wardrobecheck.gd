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

func run() -> void:
	var lab = LAB.instantiate()
	root.add_child(lab)
	lab.set_process(false)
	if lab.clothes==null:
		quit(1)
		return
	for id in ["Neck","Rib","Piping","Lining","Canvas","Edge"]:
		expect(not lab.model.get_node(id).visible,"portrait crop hidden "+id)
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
	var instances: int = lab.model.get_child_count()
	var active := get_node_count()
	for i in 20:
		key(lab,KEY_F)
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
