extends SceneTree

const Explorer := preload("res://tools/character/explorer.gd")
var failures := 0
var checks := 0

func expect(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	if failures <= 8: printerr("CHARACTER FAIL ",label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var actor := Explorer.new()
	root.add_child(actor)
	actor.build()
	if actor.materials.is_empty():
		quit(1)
		return
	var count := actor.get_child_count()
	for id in Explorer.LOOKS.size():
		for suit in [true,false]:
			actor.style(id,id,suit)
			actor.haircut(id)
			expect(actor.get_node("flight_cloth").visible == suit,"flight visibility")
			expect(actor.get_node("base_cloth").visible != suit,"base visibility")
			expect(actor.get_node("body_eye").visible,"face visible")
			expect(actor.get_child_count() == count,"outfit change retains the same meshes")
			expect(actor.materials.body_eye.get_shader_parameter("iris") == Color(Explorer.LOOKS[id][2]),"eye palette")
	for mesh: MeshInstance3D in actor.get_children():
		expect(mesh.skin.get_bind_count() == actor.get_bone_count(),"shared bind pose")
		var arrays := mesh.mesh.surface_get_arrays(0)
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var valid := not points.is_empty()
		for i in points.size():
			var idx := 4*i
			var sum := 0.
			for j in 4:
				sum += weights[idx+j]
				valid = valid and indices[idx+j] >= 0 and indices[idx+j] < actor.get_bone_count()
			valid = valid and points[i].is_finite() and absf(sum-1.) < .0001
			# A shoulder strap bound to the preceding leg can look fine at rest.
			if points[i].y > 1.2:
				valid = valid and not actor.get_bone_name(indices[idx]).begins_with("thigh")
		expect(valid,"weights for "+mesh.name)
	for step in 121:
		var phase := step/120.
		actor.pose(phase*Explorer.PERIOD,phase,1.)
		for side in [-1,1]:
			var foot := actor.get_bone_global_pose(actor.find_bone("foot"+str(side)))
			var u := fposmod(phase+(.5 if side==1 else 0.),1.)
			if u <= Explorer.STANCE:
				var target := Vector3(.093*side,.09,Explorer.STRIDE*(Explorer.STANCE*.5-u))
				expect(foot.origin.distance_to(target)<.0001,"planted boot at "+str(phase))
				expect(foot.basis.y.distance_to(Vector3.UP)<.0001,"sole angle")
			else:
				expect((foot*Vector3(0,-.09,.19)).y>=-.0001,"toe above ground")
				expect((foot*Vector3(0,-.09,-.07)).y>=-.0001,"heel above ground")
	actor.free()
	print("CHARACTERCHECK DONE checks=%d failures=%d"%[checks,failures])
	quit(1 if failures else 0)
