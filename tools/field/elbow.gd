extends RefCounted

# The course shares the imported bind pose with the wardrobe. Keep
# the extra deformation bones and weights local to the moving actor.
static func extend(skeleton: Skeleton3D, side: String) -> void:
	var fore := skeleton.find_bone("Forearm"+side)
	for part in ["Elbow","Ulna"]:
		var i := skeleton.add_bone(part+side)
		skeleton.set_bone_parent(i,skeleton.get_bone_parent(fore))
		skeleton.set_bone_rest(i,skeleton.get_bone_rest(fore))

static func fit(node: MeshInstance3D) -> void:
	var skin := node.skin.duplicate() as Skin
	var binds := {}
	for i in skin.get_bind_count():
		binds[String(skin.get_bind_name(i))] = i
	var arms := {}
	for side in [".L",".R"]:
		var upper: int = binds["UpperArm"+side]
		var fore: int = binds["Forearm"+side]
		var middle := skin.get_bind_count()
		for part in ["Elbow","Ulna"]:
			skin.add_named_bind(part+side,skin.get_bind_pose(fore))
		arms[upper] = [upper,middle,middle+1,fore]
		arms[fore] = arms[upper]
	var source := node.mesh
	var mesh := ArrayMesh.new()
	var surfaces: Array[Material] = []
	for i in source.get_surface_count():
		surfaces.append(node.get_surface_override_material(i))
		var data := source.surface_get_arrays(i)
		_weights(data,arms)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		mesh.surface_set_material(i,source.surface_get_material(i))
	node.skin = skin
	node.mesh = mesh
	for i in surfaces.size(): node.set_surface_override_material(i,surfaces[i])

static func _weights(data: Array, arms: Dictionary) -> void:
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
	var stride := bones.size()/points.size()
	for j in points.size():
		var p := points[j]
		if p.y<=.95 or p.y>=1.142: continue
		var k := j*stride
		# Select by authored influences. The jacket and ribs are very
		# close to the inside of the arms in the standing pose.
		if not arms.has(bones[k]): continue
		var ids: Array = arms[bones[k]]
		var total := 0.
		for n in stride:
			if bones[k+n]==ids[0] or bones[k+n]==ids[3]: total += weights[k+n]
		if total<.999: continue
		# Let the half-bend carry 70% at the joint to preserve the
		# outside curve. Finish the roll above the rigid wrist display.
		var t := smoothstep(1.142,1.018,p.y)
		var mid := 2.8*t*(1.-t)
		var roll := smoothstep(1.05,.95,p.y)
		for n in 4: bones[k+n] = ids[n]
		weights[k] = (1.-t)*(1.-mid)
		weights[k+1] = mid
		weights[k+2] = t*(1.-mid)*(1.-roll)
		weights[k+3] = t*(1.-mid)*roll
		for n in range(4,stride): weights[k+n] = 0.
	data[Mesh.ARRAY_BONES] = bones
	data[Mesh.ARRAY_WEIGHTS] = weights
