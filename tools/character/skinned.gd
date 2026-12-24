extends RefCounted

# Posed vertices on the CPU, for checks that measure a figure against solid things.

## {points, triangles} of a skinned mesh as drawn, in the space of its skeleton's root.
static func posed(node: MeshInstance3D, skeleton: Skeleton3D) -> Dictionary:
	var out := PackedVector3Array()
	var tris := PackedInt32Array()
	var skin := node.skin
	var turn: Array[Transform3D] = []
	for i in skin.get_bind_count():
		var bone := skin.get_bind_bone(i)
		if bone<0: bone = skeleton.find_bone(skin.get_bind_name(i))
		turn.append(skeleton.get_bone_global_pose(bone)*skin.get_bind_pose(i))
	for s in node.mesh.get_surface_count():
		var data := node.mesh.surface_get_arrays(s)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
		var span := bones.size()/points.size()
		if node.get_blend_shape_count()>0:
			var shapes: Array = node.mesh.surface_get_blend_shape_arrays(s)
			for k in shapes.size():
				var w := node.get_blend_shape_value(k)
				if w==0.: continue
				var delta: PackedVector3Array = shapes[k][Mesh.ARRAY_VERTEX]
				for i in points.size():
					if delta[i]!=Vector3.ZERO: points[i] += delta[i]*w
		var first := out.size()
		for i in points.size():
			var at := Vector3.ZERO
			for k in span:
				var w := weights[i*span+k]
				if w>0.: at += (turn[bones[i*span+k]]*points[i])*w
			out.append(at)
		for i: int in data[Mesh.ARRAY_INDEX]: tris.append(first+i)
	return {"points": out, "triangles": tris}

## The closed solids in a mesh tree that reach into `box`, in `space`'s coordinates:
## [{name, box, tris: PackedVector3Array}]. Sheets with open edges are left out.
static func solids(root: Node, space: Node3D, box: AABB) -> Array:
	var out := []
	for node: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if node.mesh==null or not node.is_visible_in_tree(): continue
		var into := space.global_transform.affine_inverse()*node.global_transform
		if not box.intersects(into*node.mesh.get_aabb()): continue
		for s in node.mesh.get_surface_count():
			var mat := node.mesh.surface_get_material(s)
			_split(node.mesh.surface_get_arrays(s),into,box,str(mat.resource_name) if mat!=null else str(node.name),out)
	return out

static func _split(data: Array, into: Transform3D, box: AABB, name: String, out: Array) -> void:
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = data[Mesh.ARRAY_INDEX] if data[Mesh.ARRAY_INDEX]!=null else PackedInt32Array(range(points.size()))
	# Weld on position, since normals and seams split the vertices.
	var weld := {}
	var id := PackedInt32Array()
	var place := PackedVector3Array()
	for p in points:
		var q := into*p
		var key := Vector3i((q*20000.).round())
		if not weld.has(key):
			weld[key] = place.size()
			place.append(q)
		id.append(weld[key])
	var parent := PackedInt32Array(range(place.size()))
	for i in range(0,index.size(),3):
		for k in [1,2]:
			var a := _root(parent,id[index[i]])
			var b := _root(parent,id[index[i+k]])
			if a!=b: parent[a] = b
	var groups := {}
	for i in range(0,index.size(),3):
		var r := _root(parent,id[index[i]])
		if not groups.has(r): groups[r] = PackedInt32Array()
		for k in 3: groups[r].append(id[index[i+k]])
	for r in groups:
		var tris: PackedInt32Array = groups[r]
		var at := AABB(place[tris[0]],Vector3.ZERO)
		for i in tris: at = at.expand(place[i])
		if not at.intersects(box): continue
		var edges := {}
		for i in range(0,tris.size(),3):
			for k in 3:
				var a := tris[i+k]
				var b := tris[i+(k+1)%3]
				if a==b: continue
				var e := Vector2i(mini(a,b),maxi(a,b))
				edges[e] = int(edges.get(e,0))+1
		var open := 0
		for e in edges:
			if edges[e]%2: open += 1
		if open>0: continue
		var corners := PackedVector3Array()
		for i in tris: corners.append(place[i])
		out.append({"name": name, "box": at, "tris": corners})

static func _root(parent: PackedInt32Array, i: int) -> int:
	while parent[i]!=i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i

# Off every axis. A ray through an edge counts it twice or not at all, so three vote.
const WAYS := [Vector3(.5773,.2113,.7887),Vector3(-.7071,.6123,.3535),Vector3(.1830,-.8365,-.5164)]

## How far inside `solid` a point is, in metres, or -1 when it is outside.
static func depth(solid: Dictionary, p: Vector3) -> float:
	var tris: PackedVector3Array = solid.tris
	var votes := 0
	for way: Vector3 in WAYS:
		var crossings := 0
		for i in range(0,tris.size(),3):
			if Geometry3D.ray_intersects_triangle(p,way,tris[i],tris[i+1],tris[i+2])!=null: crossings += 1
		votes += crossings%2
	if votes<2: return -1.
	var near := INF
	for i in range(0,tris.size(),3): near = minf(near,p.distance_squared_to(nearest(p,tris[i],tris[i+1],tris[i+2])))
	return sqrt(near)

static func nearest(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b-a
	var ac := c-a
	var n := ab.cross(ac)
	if n.length_squared()>1e-16:
		var q := p-n*((p-a).dot(n)/n.length_squared())
		if (b-a).cross(q-a).dot(n)>=0. and (c-b).cross(q-b).dot(n)>=0. and (a-c).cross(q-c).dot(n)>=0.: return q
	var best := a
	for pair in [[a,b],[b,c],[c,a]]:
		var q: Vector3 = Geometry3D.get_closest_point_to_segment(p,pair[0],pair[1])
		if q.distance_squared_to(p)<best.distance_squared_to(p): best = q
	return best
