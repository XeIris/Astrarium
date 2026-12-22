extends RefCounted

const HELPERS := ["Elbow","Ulna","Crook","Biceps"]

# The course shares the imported bind pose with the wardrobe. Keep
# the extra deformation bones and weights local to the moving actor.
static func extend(skeleton: Skeleton3D, side: String) -> void:
	var fore := skeleton.find_bone("Forearm"+side)
	for part in HELPERS:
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
		for part in HELPERS:
			skin.add_named_bind(part+side,skin.get_bind_pose(fore))
		arms[upper] = [upper,middle,middle+1,fore,middle+2,middle+3]
		arms[fore] = arms[upper]
		arms[binds["Deltoid"+side]] = arms[upper]
	var source := node.mesh
	var mesh := ArrayMesh.new()
	var surfaces: Array[Material] = []
	for i in source.get_surface_count():
		surfaces.append(node.get_surface_override_material(i))
		var data := source.surface_get_arrays(i)
		_weights(data,arms,node.name!=&"Figure")
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		mesh.surface_set_material(i,source.surface_get_material(i))
	node.skin = skin
	node.mesh = mesh
	for i in surfaces.size(): node.set_surface_override_material(i,surfaces[i])

static func _weights(data: Array, arms: Dictionary, sleeve: bool) -> void:
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
	var stride := bones.size()/points.size()
	assert(stride>=5)
	for j in points.size():
		var p := points[j]
		if p.y<=.95 or p.y>=1.345: continue
		var k := j*stride
		# Select by authored influences. The jacket and ribs are very
		# close to the inside of the arms in the standing pose.
		if not arms.has(bones[k]): continue
		var ids: Array = arms[bones[k]]
		# Fill the transition below the deltoid without lifting the
		# seam on top of the shoulder or changing the armpit weights.
		if p.y>=1.161:
			var slot := k+stride-1
			if weights[slot]>0.: continue
			for n in range(k,slot):
				if bones[n]!=ids[0] or weights[n]==0.: continue
				var cap := smoothstep(1.161,1.28,p.y)*(1.-smoothstep(1.30,1.345,p.y))
				bones[slot] = ids[5]
				weights[slot] = weights[n]*cap
				weights[n] *= 1.-cap
				break
			continue
		var total := 0.
		for n in stride:
			if bones[k+n]==ids[0] or bones[k+n]==ids[3]: total += weights[k+n]
		if total<.999: continue
		# Measure across the tilted joint. Spread the fold farther
		# up the inside so adjacent sleeve rings stay in order.
		var along := 1.08-p.y+.19*(absf(p.x)-.21)+.08*(p.z+.026)
		var inside := smoothstep(-.05,.009,p.z-.19*(absf(p.x)-.21))
		var span := .052+.042*inside
		var t := smoothstep(-span,span,along)
		var mid := 3.*t*(1.-t)
		var roll := smoothstep(1.04,.95,p.y)
		# Gather fabric on either side of the inner crease. Both
		# helpers coincide at rest, so the gathers flatten on extension.
		var fold := inside
		if sleeve:
			var bias := along+.26*(absf(p.x)-.21)
			fold *= 1.-.33*exp(-pow(bias/.012,2))-.16*exp(-pow((absf(bias)-.042)/.013,2))
		for n in 5: bones[k+n] = ids[n]
		weights[k] = pow(1.-t,3)
		weights[k+1] = mid*(1.-fold)
		weights[k+2] = t*t*t*(1.-roll)
		weights[k+3] = t*t*t*roll
		weights[k+4] = mid*fold
		for n in range(5,stride): weights[k+n] = 0.
	data[Mesh.ARRAY_BONES] = bones
	data[Mesh.ARRAY_WEIGHTS] = weights
