extends RefCounted

# Collects boxes and rods into one mesh per material. Every box edge is bevelled, so it
# catches the light.

class Batch:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	func tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
		# Godot's front faces are clockwise.
		if (b-a).cross(c-a).dot(n)>0.: points.append_array([a,c,b])
		else: points.append_array([a,b,c])
		normals.append_array([n,n,n])
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
		tri(a,b,c,n)
		tri(a,c,d,n)

var batches := {}

func batch(mat: String) -> Batch:
	if not batches.has(mat): batches[mat] = Batch.new()
	return batches[mat]

func box(at: AABB, mat: String, bevel := .012) -> void:
	var out := batch(mat)
	var c := at.get_center()
	var h := at.size*.5
	var e := minf(bevel,minf(h.x,minf(h.y,h.z))*.45)
	for axis in 3:
		var u := (axis+1)%3
		var v := (axis+2)%3
		for s: float in [-1.,1.]:
			var n := Vector3.ZERO
			n[axis] = s
			var corners: Array[Vector3] = []
			for k: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
				var p := c
				p[axis] += s*h[axis]
				p[u] += k.x*(h[u]-e)
				p[v] += k.y*(h[v]-e)
				corners.append(p)
			out.quad(corners[0],corners[1],corners[2],corners[3],n)
			# The edge this face shares with the next axis, along the third.
			for t: float in [-1.,1.]:
				var m := Vector3.ZERO
				m[axis] = s
				m[u] = t
				var a := c
				a[axis] += s*h[axis]
				a[u] += t*(h[u]-e)
				var b := c
				b[axis] += s*(h[axis]-e)
				b[u] += t*h[u]
				var run := Vector3.ZERO
				run[v] = h[v]-e
				out.quad(a-run,a+run,b+run,b-run,m.normalized())
	for x: float in [-1.,1.]:
		for y: float in [-1.,1.]:
			for z: float in [-1.,1.]:
				var k := Vector3(x,y,z)
				var q := c+h*k
				out.tri(q-Vector3(0.,y,z)*e,q-Vector3(x,0.,z)*e,q-Vector3(x,y,0.)*e,k.normalized())

## A round bar from a to b, `end` its radius at b.
func rod(a: Vector3, b: Vector3, radius: float, mat: String, end := -1., sides := 12) -> void:
	var out := batch(mat)
	var top := end if end>=0. else radius
	var y := (b-a).normalized()
	var x := y.cross(Vector3.RIGHT if absf(y.x)<.9 else Vector3.BACK).normalized()
	var z := x.cross(y)
	for i in sides:
		var u := TAU*i/sides
		var v := TAU*(i+1)/sides
		var n0 := x*cos(u)+z*sin(u)
		var n1 := x*cos(v)+z*sin(v)
		var first := out.points.size()
		out.quad(a+n0*radius,a+n1*radius,b+n1*top,b+n0*top,((n0+n1)*.5).normalized())
		# Round the sides: each corner takes its own spoke.
		for k in range(first,out.points.size()):
			var p := out.points[k]
			var foot := a+y*(p-a).dot(y)
			if p.distance_squared_to(foot)>1e-8: out.normals[k] = (p-foot).normalized()
		out.tri(a,a+n0*radius,a+n1*radius,-y)
		if top>0.: out.tri(b,b+n0*top,b+n1*top,y)

## Everything as one mesh, coloured by material, for instancing.
func mesh(colours: Dictionary) -> ArrayMesh:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tint := PackedColorArray()
	for mat: String in batches:
		points.append_array(batches[mat].points)
		normals.append_array(batches[mat].normals)
		for i in batches[mat].points.size(): tint.append(colours[mat])
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = tint
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	batches.clear()
	return out

func build(parent: Node3D, finish: Callable) -> void:
	for mat: String in batches:
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = batches[mat].points
		data[Mesh.ARRAY_NORMAL] = batches[mat].normals
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		var node := MeshInstance3D.new()
		node.name = mat.capitalize()
		node.mesh = mesh
		node.material_override = finish.call(mat)
		if mat=="glass": node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)
	batches.clear()
