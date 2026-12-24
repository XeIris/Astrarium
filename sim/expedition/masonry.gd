extends RefCounted

# Collects boxes, rods and curved shells into one mesh per material. A box's edges are rounded: its
# bevels share the faces' corners, so the normal turns across them, and a finish knows a worn edge by
# the normal it interpolates there. UVs are metres, u along the grain, which is a piece's longest side.

## Panes have a layer of their own, which no lamp shines on: it would light nothing and costs a lot.
const GLASS := 2

class Batch:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	## r how open it is to the sky, g 1 where nothing has worn it, b this piece's own number.
	var tints := PackedColorArray()
	var index := PackedInt32Array()
	## What the pieces being added have in common.
	var grain := Vector3.RIGHT
	var piece := .5
	var shift := Vector2.ZERO

	func start(along: Vector3, at: Vector3) -> void:
		grain = along
		piece = fposmod(sin(at.dot(Vector3(12.99,78.23,37.72)))*4375.85,1.)
		shift = Vector2(piece*7.3,fposmod(piece*91.7,1.)*5.1)

	# A tangent on the surface with normal n, as near the grain as it can be.
	func lie(n: Vector3) -> Vector3:
		var t := grain-n*grain.dot(n)
		if t.length_squared()<.04:
			var other := Vector3.UP if absf(n.y)<.7 else Vector3.RIGHT
			t = other-n*other.dot(n)
		return t.normalized()

	## A corner with its own place on the surface; the texture's up is n x t.
	func corner(p: Vector3, n: Vector3, t: Vector3, uv: Vector2) -> int:
		points.append(p)
		normals.append(n)
		tangents.append_array([t.x,t.y,t.z,1.])
		uvs.append(uv+shift)
		tints.append(Color(1.,1.,piece))
		return points.size()-1

	func flat(p: Vector3, n: Vector3, t: Vector3) -> int:
		return corner(p,n,t,Vector2(p.dot(t),-p.dot(n.cross(t))))

	## Join three corners, whichever way round they come, to face along n. Godot's front is clockwise.
	func face(a: int, b: int, c: int, n: Vector3) -> void:
		if (points[b]-points[a]).cross(points[c]-points[a]).dot(n)>0.: index.append_array([a,c,b])
		else: index.append_array([a,b,c])

	func tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
		var t := lie(n)
		var first := flat(a,n,t)
		flat(b,n,t)
		flat(c,n,t)
		face(first,first+1,first+2,n)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
		var t := lie(n)
		var first := flat(a,n,t)
		flat(b,n,t)
		flat(c,n,t)
		flat(d,n,t)
		face(first,first+1,first+2,n)
		face(first,first+2,first+3,n)

	## A patch of a curved surface, each corner with its own normal.
	func patch(p: Array[Vector3], n: Array[Vector3]) -> void:
		var out := n[0]+n[1]+n[2]+n[3]
		var first := points.size()
		var t := lie(out.normalized())
		for k in 4: corner(p[k],n[k],(t-n[k]*t.dot(n[k])).normalized(),Vector2(p[k].dot(t),-p[k].dot(out.normalized().cross(t))))
		face(first,first+1,first+2,out)
		face(first,first+2,first+3,out)

var batches := {}

func batch(mat: String) -> Batch:
	if not batches.has(mat): batches[mat] = Batch.new()
	return batches[mat]

const AXES := [Vector3.RIGHT,Vector3.UP,Vector3.BACK]

## `along` overrides which way the grain runs.
func box(at: AABB, mat: String, bevel := .012, along := Vector3.ZERO) -> void:
	var out := batch(mat)
	var c := at.get_center()
	var h := at.size*.5
	var e := minf(bevel,minf(h.x,minf(h.y,h.z))*.45)
	out.start(along if along!=Vector3.ZERO else AXES[at.size.max_axis_index()],c)
	var first := out.points.size()
	# Four corners to a face, faces in the order x-, x+, y-, y+, z-, z+; a corner's place in its face
	# is one bit for each of the other two axes.
	for axis in 3:
		var u := (axis+1)%3
		var v := (axis+2)%3
		for s: float in [-1.,1.]:
			var n := Vector3.ZERO
			n[axis] = s
			var t := out.lie(n)
			for k in 4:
				var p := c
				p[axis] += s*h[axis]
				p[u] += (h[u]-e)*(1. if k&1 else -1.)
				p[v] += (h[v]-e)*(1. if k&2 else -1.)
				out.flat(p,n,t)
	for i in BOX: out.index.append(first+i)

# Which corners a box's 44 triangles join, the same for every box.
static var BOX := _box_index()
static func _box_index() -> PackedInt32Array:
	var out := PackedInt32Array()
	var at := func(axis: int, s: Vector3i) -> int:
		return axis*8+(4 if s[axis]>0 else 0)+(1 if s[(axis+1)%3]>0 else 0)+(2 if s[(axis+2)%3]>0 else 0)
	var spot := func(i: int) -> Vector3:
		var axis := i/8
		var p := Vector3.ZERO
		p[axis] = 1. if i&4 else -1.
		p[(axis+1)%3] = .8 if i&1 else -.8
		p[(axis+2)%3] = .8 if i&2 else -.8
		return p
	var add := func(a: int, b: int, c: int) -> void:
		var p: Vector3 = spot.call(a)
		var q: Vector3 = spot.call(b)
		var r: Vector3 = spot.call(c)
		out.append_array([a,c,b] if (q-p).cross(r-p).dot(p+q+r)>0. else [a,b,c])
	for axis in 3:
		for s in 2:
			var f := axis*8+s*4
			add.call(f,f+1,f+3)
			add.call(f,f+3,f+2)
		# The bevels along this axis, between the other two faces.
		var u := (axis+1)%3
		var v := (axis+2)%3
		for i in 4:
			var lo := Vector3i.ZERO
			lo[u] = 1 if i&1 else -1
			lo[v] = 1 if i&2 else -1
			var hi := lo
			lo[axis] = -1
			hi[axis] = 1
			add.call(at.call(u,lo),at.call(u,hi),at.call(v,hi))
			add.call(at.call(u,lo),at.call(v,hi),at.call(v,lo))
	for i in 8:
		var s := Vector3i(1 if i&1 else -1,1 if i&2 else -1,1 if i&4 else -1)
		add.call(at.call(0,s),at.call(1,s),at.call(2,s))
	return out

## A round bar from a to b, `end` its radius at b.
func rod(a: Vector3, b: Vector3, radius: float, mat: String, end := -1., sides := 12) -> void:
	tube(PackedVector3Array([a,b]),radius,mat,sides,end)

## A bar bent through points, its joints mitred. `end` is its radius at the last of them.
func tube(points: PackedVector3Array, radius: float, mat: String, sides := 8, end := -1.) -> void:
	var out := batch(mat)
	var top := end if end>=0. else radius
	var y := (points[1]-points[0]).normalized()
	var x := y.cross(Vector3.RIGHT if absf(y.x)<.9 else Vector3.BACK).normalized()
	out.start(y,points[0])
	var last := points.size()-1
	var first := out.points.size()
	var far := 0.
	for i in points.size():
		var into := (points[i]-points[i-1]).normalized() if i>0 else y
		var away := (points[i+1]-points[i]).normalized() if i<last else into
		var mid := (into+away).normalized()
		# Carry the ring round the bend without twisting it, and slope it along the taper.
		x = (x-into*x.dot(into)).normalized()
		var z := x.cross(into)
		var r := lerpf(radius,top,float(i)/last)
		if i>0: far += points[i].distance_to(points[i-1])
		var lean := (radius-top)/maxf(points[0].distance_to(points[last]),1e-4)
		for k in sides+1:
			var a := TAU*k/sides
			var n := x*cos(a)+z*sin(a)
			var p := n*r-into*(n.dot(mid)/maxf(into.dot(mid),.3)*r)
			var m := (n-mid*n.dot(mid)+mid*lean).normalized()
			out.corner(points[i]+p,m,(mid-m*mid.dot(m)).normalized(),Vector2(far,a*r))
	for i in last:
		for k in sides:
			var q := first+i*(sides+1)+k
			var n := out.normals[q]+out.normals[q+1]
			out.face(q,q+1,q+sides+2,n)
			out.face(q,q+sides+2,q+sides+1,n)
	for i: int in [0,last]:
		var r := radius if i==0 else top
		if r<=0.: continue
		var n := (points[0]-points[1]).normalized() if i==0 else (points[last]-points[last-1]).normalized()
		var t := out.lie(n)
		var hub := out.flat(points[i],n,t)
		for k in sides+1: out.flat(out.points[first+i*(sides+1)+k],n,t)
		for k in sides: out.face(hub,hub+1+k,hub+2+k,n)

## A shell drawn along z from z.x to z.y. `profile` runs anticlockwise seen from +z, so its
## outside is on the right of its direction. With `thick` it has an inside and edges too.
func sheet(profile: PackedVector2Array, z: Vector2, mat: String, thick := 0., to := Transform3D.IDENTITY) -> void:
	var out := batch(mat)
	var t := to.basis.z.normalized()
	out.start(t,to*Vector3(profile[0].x,profile[0].y,z.x))
	var normals := PackedVector2Array()
	var arc := PackedFloat32Array([0.])
	for i in profile.size():
		var d := (profile[mini(i+1,profile.size()-1)]-profile[maxi(i-1,0)]).normalized()
		normals.append(Vector2(d.y,-d.x))
		if i>0: arc.append(arc[-1]+profile[i].distance_to(profile[i-1]))
	for face: float in ([1.] if thick==0. else [1.,-1.]):
		var first := out.points.size()
		for i in profile.size():
			var q := profile[i]-(normals[i]*thick if face<0. else Vector2.ZERO)
			var n := to.basis*Vector3(normals[i].x,normals[i].y,0.)*face
			for end: float in [z.x,z.y]: out.corner(to*Vector3(q.x,q.y,end),n,t,Vector2(end,arc[i]*face))
		for i in profile.size()-1:
			var k := first+i*2
			var n := out.normals[k]+out.normals[k+2]
			out.face(k,k+1,k+3,n)
			out.face(k,k+3,k+2,n)
	if thick==0.: return
	for i in profile.size()-1:
		for end: float in [z.x,z.y]:
			var a := profile[i]
			var b := profile[i+1]
			var c := b-normals[i+1]*thick
			var d := a-normals[i]*thick
			out.quad(to*Vector3(a.x,a.y,end),to*Vector3(b.x,b.y,end),to*Vector3(c.x,c.y,end),to*Vector3(d.x,d.y,end),to.basis*Vector3(0.,0.,1. if end==maxf(z.x,z.y) else -1.))
	for i: int in [0,profile.size()-1]:
		var a := profile[i]
		var b := a-normals[i]*thick
		var d := (profile[1]-profile[0] if i==0 else profile[-2]-profile[-1]).normalized()
		out.quad(to*Vector3(a.x,a.y,z.x),to*Vector3(b.x,b.y,z.x),to*Vector3(b.x,b.y,z.y),to*Vector3(a.x,a.y,z.y),to.basis*Vector3(-d.x,-d.y,0.))

## A skin over rows of as many points each, smooth, facing away from their middles.
func loft(rows: Array[PackedVector3Array], mat: String) -> void:
	var out := batch(mat)
	out.start(Vector3.BACK,rows[0][0])
	var first := out.points.size()
	var wide := rows[0].size()
	var down := PackedFloat32Array()
	down.resize(wide)
	for j in rows.size():
		var row := rows[j]
		var mid := Vector3.ZERO
		for p in row: mid += p/row.size()
		var run := 0.
		for i in wide:
			var u := row[mini(i+1,wide-1)]-row[maxi(i-1,0)]
			var v := rows[mini(j+1,rows.size()-1)][i]-rows[maxi(j-1,0)][i]
			var n := u.cross(v).normalized()
			if n.dot(row[i]-mid)<0.: n = -n
			if i>0: run += row[i].distance_to(row[i-1])
			if j>0: down[i] += row[i].distance_to(rows[j-1][i])
			# Along the rows' own direction, so the grain follows the length of the body.
			var t := (v-n*v.dot(n)).normalized()
			out.corner(row[i],n,t,Vector2(down[i],-run*signf(n.cross(t).dot(u))))
	for j in rows.size()-1:
		for i in wide-1:
			var k := first+j*wide+i
			var n := out.normals[k]+out.normals[k+1]+out.normals[k+wide]+out.normals[k+wide+1]
			out.face(k,k+1,k+wide+1,n)
			out.face(k,k+wide+1,k+wide,n)

## Everything as one mesh, coloured by material, for instancing.
func mesh(colours: Dictionary) -> ArrayMesh:
	var all := Batch.new()
	for mat: String in batches:
		var b: Batch = batches[mat]
		var first := all.points.size()
		all.points.append_array(b.points)
		all.normals.append_array(b.normals)
		for i in b.points.size(): all.tints.append(colours[mat])
		for i in b.index: all.index.append(first+i)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = all.points
	data[Mesh.ARRAY_NORMAL] = all.normals
	data[Mesh.ARRAY_COLOR] = all.tints
	data[Mesh.ARRAY_INDEX] = all.index
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	batches.clear()
	return out

func build(parent: Node3D, finish: Callable) -> void:
	for mat: String in batches:
		var b: Batch = batches[mat]
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = b.points
		data[Mesh.ARRAY_NORMAL] = b.normals
		data[Mesh.ARRAY_TANGENT] = b.tangents
		data[Mesh.ARRAY_TEX_UV] = b.uvs
		data[Mesh.ARRAY_COLOR] = b.tints
		data[Mesh.ARRAY_INDEX] = b.index
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		var node := MeshInstance3D.new()
		node.name = mat.capitalize()
		node.mesh = mesh
		node.material_override = finish.call(mat)
		if Finishes.clear(node.material_override):
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.layers = GLASS
		parent.add_child(node)
	batches.clear()
