extends RefCounted

# Pattern coordinates are millimetres in the rest pose, facing +Z.
const SHADER := preload("res://tools/character/studio.gdshader")
var rig: Skeleton3D
var groups := {}
var joint := "chest"
var fabric := "cloth"
var part := "body"
var materials := {}

class Batch:
	var pos := PackedVector3Array()
	var normal := PackedVector3Array()
	var uv := PackedVector2Array()
	var pattern := PackedVector2Array()
	var colors := PackedColorArray()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()

	func mesh(mat: Material) -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = pos
		a[Mesh.ARRAY_NORMAL] = normal
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = pattern
		a[Mesh.ARRAY_COLOR] = colors
		a[Mesh.ARRAY_BONES] = bones
		a[Mesh.ARRAY_WEIGHTS] = weights
		a[Mesh.ARRAY_INDEX] = indices
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(0, mat)
		return m

func finish() -> void:
	var skin := rig.create_skin_from_rest_transforms()
	for key: String in groups:
		var material := ShaderMaterial.new()
		material.shader = SHADER
		var kind := key.get_slice("_", 1)
		material.set_shader_parameter("kind", ["cloth","skin","hair","eye","ink","metal","lash"].find(kind))
		materials[key] = material
		var node := MeshInstance3D.new()
		node.name = key
		node.mesh = groups[key].mesh(material)
		node.skin = skin
		node.skeleton = ^".."
		rig.add_child(node)
	groups.clear()

# The cuff and knee share weights with the underlying sleeve and trouser.
func _bind(b: Batch, p: Vector3, index: int) -> void:
	var next := index
	var k := 0.0
	if joint.begins_with("thigh"):
		if p.y > 790:
			next = rig.find_bone("hips")
			k = smoothstep(805.,965.,p.y)
		else:
			next = rig.find_bone(joint.replace("thigh","shin"))
			k = 1.-smoothstep(400.,530.,p.y)
	elif joint.begins_with("upper"):
		if p.y > 1230:
			next = rig.find_bone("chest")
			k = smoothstep(1260.,1400.,p.y)*0.64
		else:
			next = rig.find_bone(joint.replace("upper","lower"))
			k = 1.-smoothstep(989.,1110.,p.y)
	elif joint == "chest":
		next = rig.find_bone("hips")
		k = 1.-smoothstep(975.,1210.,p.y)
	elif joint == "head":
		next = rig.find_bone("chest")
		k = 1.-smoothstep(1400.,1470.,p.y)
	b.bones.append(index)
	b.bones.append(next)
	b.bones.append(0)
	b.bones.append(0)
	b.weights.append(1.-k)
	b.weights.append(k)
	b.weights.append(0.)
	b.weights.append(0.)

func grid(rows: int, cols: int, color: String, point: Callable, wrap := true) -> void:
	var key := part+"_"+fabric
	if not groups.has(key): groups[key] = Batch.new()
	var b: Batch = groups[key]
	var first := b.pos.size()
	var width := cols + 1
	var index := rig.find_bone(joint)
	assert(index >= 0)
	var tint := Color(color)
	for i in rows+1:
		for j in width:
			var u := float(j)/cols
			var v := float(i)/rows
			var p: Vector3 = point.call(u,v)
			b.pos.append(p*0.001)
			b.uv.append(Vector2(u,v))
			b.pattern.append(Vector2(p.x,p.y))
			b.colors.append(tint)
			_bind(b,p,index)
	for i in rows+1:
		for j in width:
			var a := first+i*width+j
			var left := a-1 if j else (a+cols-1 if wrap else a)
			var right := a+1 if j<cols else (a-cols+1 if wrap else a)
			var du := b.pos[right]-b.pos[left]
			var dv := b.pos[a+width if i<rows else a]-b.pos[a-width if i else a]
			b.normal.append(du.cross(dv).normalized())
			if i<rows and j<cols:
				for k in [a,a+width,a+1,a+1,a+width,a+width+1]:
					b.indices.append(k)

func oval(center: Vector3, radius: Vector3, color: String, n := 20) -> void:
	grid(n/2,n,color,func(u,v):
		var a: float = TAU*u
		var t: float = (v-.5)*(PI-.001)
		return center+radius*Vector3(sin(a)*cos(t),sin(t),cos(a)*cos(t)))

# Horizontal cutting planes [height, half-width, half-depth, forward, optional x].
func loft(profile: Array, color: String, n := 32) -> void:
	grid(profile.size()-1,n,color,func(u,v):
		var row: Array = profile[roundi(v*(profile.size()-1))]
		var x: float = row[4] if row.size()>4 else 0.
		return Vector3(x+sin(u*TAU)*row[1],row[0],row[3]+cos(u*TAU)*row[2]))

# Tapered sweep through [x,y,z,radius] knots, with a flattened cross section
# for locks of hair, piping and woven straps.
func sweep(knots: Array, color: String, depth := 1., steps := 4, n := 10, axis := Vector3.BACK) -> void:
	var centers := PackedVector3Array()
	var radii := PackedFloat32Array()
	var count := (knots.size()-1)*steps
	for i in count+1:
		var j := mini(i/steps,knots.size()-2)
		var t := float(i-j*steps)/steps
		var q: Array = knots[j]
		var r: Array = knots[j+1]
		var a: Array = knots[maxi(0,j-1)]
		var b: Array = knots[mini(knots.size()-1,j+2)]
		centers.append(Vector3(q[0],q[1],q[2]).cubic_interpolate(Vector3(r[0],r[1],r[2]),
			Vector3(a[0],a[1],a[2]),Vector3(b[0],b[1],b[2]),t))
		radii.append(lerpf(q[3],r[3],t))
	var across := PackedVector3Array()
	var out := PackedVector3Array()
	for i in count+1:
		var d := (centers[mini(count,i+1)]-centers[maxi(0,i-1)]).normalized()
		var side := d.cross(axis).normalized()
		if side.is_zero_approx(): side = d.cross(Vector3.RIGHT).normalized()
		across.append(side*radii[i])
		out.append(side.cross(d)*radii[i]*depth)
	grid(count,n,color,func(u,v):
		var i := roundi(v*count)
		return centers[i]+across[i]*sin(TAU*u)+out[i]*cos(TAU*u))
