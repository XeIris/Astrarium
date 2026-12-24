extends Node3D

# The Crescent as it is seen from its areas and from the train, at its true size and place
# in the terrace's metres: the sea, low country, the observatory's mountain, the assembly
# hall, the pads, and the guideway. Each area draws its own ground over this.

const Masonry := preload("res://sim/expedition/masonry.gd")
const Garden := preload("res://sim/expedition/garden.gd")
const WATER := Crescent.WATER
## The part of the main island that Campus draws in detail, in x and z.
const NEAR := Rect2(-345.,-300.,790.,770.)
const SKIRT := 55.
## How far the guideway goes on past each station.
const BEFORE := 150.
const AFTER := 900.
## A length of guideway, which is its model's, and how many of them stand between two piers.
const SPAN := 12.
const STRIDE := 3
## Past this its fittings are finer than a pixel and a plain beam does, m.
const CLOSE := 170.

var finish: Callable
var sea := MeshInstance3D.new()
## The pads as seen from afar, by name.
var far_pads := {}

func _init(finish_: Callable, water: ShaderMaterial) -> void:
	finish = finish_
	name = "Island"
	_sea(water)
	for i in Crescent.COASTS.size(): _country(i)
	_mountain()
	_guideway()
	_works()
	for id: String in Crescent.PADS: _pad(id)
	_scrub()

func _sea(water: ShaderMaterial) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(44000.,44000.)
	sea.mesh = plane
	sea.name = "Sea"
	sea.position.y = WATER
	sea.material_override = water
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)

func _node(mesh: Mesh, name_: String, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = name_
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

# Flat land inside a coast, with a slope of beach round it.
func _country(i: int) -> void:
	var edge := Crescent.coast(i)
	if i==0:
		var box := PackedVector2Array([NEAR.position,Vector2(NEAR.end.x,NEAR.position.y),NEAR.end,Vector2(NEAR.position.x,NEAR.end.y)])
		var best := PackedVector2Array()
		for part in Geometry2D.clip_polygons(edge,box):
			if part.size()>best.size(): best = part
		edge = best
	if Geometry2D.is_polygon_clockwise(edge): edge.reverse()
	var inner := PackedVector2Array()
	for k in edge.size():
		var a := edge[(k-1+edge.size())%edge.size()]
		var b := edge[(k+1)%edge.size()]
		var side := (b-a).normalized().orthogonal()*SKIRT
		var p := edge[k]+side
		inner.append(p if Geometry2D.is_point_in_polygon(p,edge) else edge[k]-side)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := Geometry2D.triangulate_polygon(inner)
	st.set_normal(Vector3.UP)
	for k in range(0,tri.size(),3):
		var p := [inner[tri[k]],inner[tri[k+1]],inner[tri[k+2]]]
		if (p[1]-p[0]).cross(p[2]-p[0])<0.: p = [p[0],p[2],p[1]]
		for q: Vector2 in p: st.add_vertex(Vector3(q.x,Crescent.COUNTRY,q.y))
	for k in edge.size():
		var m := (k+1)%edge.size()
		var a := Vector3(edge[k].x,WATER-2.,edge[k].y)
		var b := Vector3(edge[m].x,WATER-2.,edge[m].y)
		var c := Vector3(inner[m].x,Crescent.COUNTRY,inner[m].y)
		var d := Vector3(inner[k].x,Crescent.COUNTRY,inner[k].y)
		var n := (b-a).cross(d-a).normalized()
		if n.y<0.: n = -n
		st.set_normal(n)
		for q: Vector3 in ([a,b,c,a,c,d] if (b-a).cross(c-a).dot(n)<0. else [a,c,b,a,d,c]): st.add_vertex(q)
	_node(st.commit(),"Country%d"%i,finish.call("land"))

func _mountain() -> void:
	const RINGS := 30
	const SIDES := 110
	const WIDE := 5200.
	var foot := Crescent.at(Crescent.SUMMIT.x,Crescent.SUMMIT.y,Crescent.COUNTRY)
	var noise := FastNoiseLite.new()
	noise.seed = 4
	noise.frequency = .00042
	noise.fractal_octaves = 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in RINGS+1:
		var r := WIDE*pow(float(j)/RINGS,1.15)
		for i in SIDES+1:
			var a := TAU*(i%SIDES)/SIDES
			var way := Vector2(cos(a),sin(a))
			# Spurs run down from the top and spread with the slope.
			var spur := 1.-absf(noise.get_noise_2d(way.x*5200.+300.,way.y*5200.+r*.22))*1.6
			var reach := WIDE*(.80+.20*spur)
			var t := clampf(1.-r/reach,0.,1.)
			var y := Crescent.SUMMIT.z*1000.*pow(t,1.42)*lerpf(1.,.80+.24*spur,smoothstep(0.,.25,1.-t))
			y += 90.*noise.get_noise_2d(way.x*r*3.,way.y*r*3.)*smoothstep(0.,.2,t)*smoothstep(1.,.85,t)
			st.add_vertex(foot+Vector3(way.x*r,y-4.*(1.-smoothstep(0.,.02,t)),way.y*r))
			if i>0 and j>0:
				var n := j*(SIDES+1)+i
				for k: int in [n-SIDES-2,n-1,n,n-SIDES-2,n,n-SIDES-1]: st.add_index(k)
	st.generate_normals()
	_node(st.commit(),"Mountain",finish.call("land"))

func _guideway() -> void:
	var line := Crescent.line()
	var start := line.pose(0.)
	var end := line.pose(line.length)
	var n := roundi(line.length/SPAN)
	var at: Array[Transform3D] = []
	for i in range(ceili(BEFORE/SPAN),0,-1): at.append(start.translated_local(Vector3(0.,0.,(i-.5)*SPAN)))
	for i in n: at.append(line.pose(line.length*(i+.5)/n))
	for i in ceili(AFTER/SPAN): at.append(end.translated_local(Vector3(0.,0.,-(i+.5)*SPAN)))
	# Under a station the platforms hide all but the top of it. Outside, each station stands in a cutting,
	# which has a floor of its own as far as the ground round it is drawn.
	var into := Crescent.frame("launch").affine_inverse()
	var off := func(p: Transform3D) -> float: return minf(p.origin.distance_to(Crescent.DOCK),(into*p.origin).distance_to(Crescent.DOCK))
	var open := at.filter(func(p: Transform3D) -> bool: return off.call(p)>36.)
	_rank("hall_girder_far",at.filter(func(p: Transform3D) -> bool: return off.call(p)<=36.),"Under")
	_rank("hall_girder",open,"Guideway",Vector2(0.,CLOSE))
	_rank("hall_girder_far",open,"Far",Vector2(CLOSE,0.))
	_rank("hall_bed",open.filter(func(p: Transform3D) -> bool:
		var there := (into*p.origin).z
		return p.origin.z>-36. and p.origin.z<306. or there>-256. and there<680.),"Cutting",Vector2(0.,CLOSE))
	var feet: Array[Transform3D] = []
	var deep := PackedFloat32Array()
	for i in range(STRIDE,n,STRIDE):
		var p := line.pose(line.length*i/n)
		# It stands upright under a beam that leans into the bend.
		var top := p*Vector3(0.,-1.92,0.)+Vector3.UP*1.92
		feet.append(Transform3D(Basis(Vector3.UP,atan2(p.basis.z.x,p.basis.z.z)),top))
		deep.append(WATER-top.y)
	_rank("hall_pier",feet,"Piers",Vector2.ZERO,deep)

# A row of one model, in pieces short enough to leave out behind her. `seen` is how near and how far from
# the middle of a piece it is drawn, 0 for no limit; `tide` where the water stands on each, for the finish
# that shows it.
func _rank(id: String, at: Array[Transform3D], name_: String, seen := Vector2.ZERO, tide := PackedFloat32Array()) -> void:
	const PIECE := 10
	var scene: Node = (load(Finishes.PROPS+id+".glb") as PackedScene).instantiate()
	var shape: ArrayMesh = (scene.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D).mesh
	scene.free()
	for i in shape.get_surface_count(): shape.surface_set_material(i,finish.call(shape.surface_get_material(i).resource_name))
	for from in range(0,at.size(),PIECE):
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = not tide.is_empty()
		many.mesh = shape
		many.instance_count = mini(PIECE,at.size()-from)
		for i in many.instance_count:
			many.set_instance_transform(i,at[from+i])
			if not tide.is_empty(): many.set_instance_custom_data(i,Color(tide[from+i],0.,0.))
		var node := MultiMeshInstance3D.new()
		node.name = "%s%d"%[name_,from/PIECE]
		node.multimesh = many
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_begin = seen.x
		node.visibility_range_end = seen.y
		add_child(node)

func _many(mesh: Mesh, at: Array[Transform3D], name_: String, mat: Material) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = at.size()
	for i in at.size(): many.set_instance_transform(i,at[i])
	var node := MultiMeshInstance3D.new()
	node.name = name_
	node.multimesh = many
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

# The assembly hall at Manufacturing: as long, wide and high as Kennedy's.
func _works() -> void:
	var out := Masonry.new()
	var at := Crescent.at(Crescent.MAKE.x+.254,Crescent.MAKE.y+.228,Crescent.COUNTRY)
	out.box(AABB(at+Vector3(-109.,0.,-79.),Vector3(218.,160.,158.)),"shell",1.)
	for x: float in [-66.,-22.,22.,66.]: out.box(AABB(at+Vector3(x-11.,0.,-79.6),Vector3(22.,139.,.7)),"dark",.1)
	out.box(AABB(at+Vector3(109.,0.,-60.),Vector3(84.,64.,120.)),"shell",1.)
	out.build(self,finish)

func _pad(id: String) -> void:
	var pad: Dictionary = Crescent.PADS[id]
	var at := Crescent.at(pad.at.x,pad.at.y,Crescent.COUNTRY)
	var out := Masonry.new()
	out.box(AABB(at+Vector3(-140.,-1.,-140.),Vector3(280.,13.5,280.)),"stone",10.)
	var foot := at+Vector3.UP*12.
	var tower := {"pad-a": 132., "pad-b": 84., "pad-c": 146.}
	var stack := {"pad-a": [5.05,33.,3.3,111.], "pad-b": [1.85,68.,2.6,73.], "pad-c": [4.5,112.,4.5,121.]}
	var s: Array = stack[id]
	out.box(AABB(foot+Vector3(-25.,0.,-20.),Vector3(50.,14.,40.)),"dark",.4)
	out.box(AABB(foot+Vector3(-24.,14.,-6.),Vector3(11.,tower[id],12.)),"rust" if id=="pad-a" else "metal",.3)
	var up := foot+Vector3.UP*14.
	out.rod(up,up+Vector3.UP*s[1],s[0],"shell",s[0],20)
	out.rod(up+Vector3.UP*s[1],up+Vector3.UP*(s[3]*.86),s[2],"shell",s[2],20)
	out.rod(up+Vector3.UP*(s[3]*.86),up+Vector3.UP*s[3],s[2],"shell",.4,20)
	var node := Node3D.new()
	node.name = id.to_pascal_case()
	out.build(node,finish)
	add_child(node)
	far_pads[id] = node

# Bushes beside the line on the launch island, which are what shows how fast she is going.
func _scrub() -> void:
	var line := Crescent.line()
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var land := Crescent.coast(1)
	var far := Garden.Thicket.new()
	for i in 2600:
		var s := rng.randf_range(4700.,line.length-330.)
		var p := line.pose(s)
		var out := p.origin+p.basis.x*(rng.randf_range(9.,60.) if i%2 else rng.randf_range(60.,420.))*(1. if i%4<2 else -1.)
		if not Geometry2D.is_point_in_polygon(Vector2(out.x,out.z),land): continue
		var big := rng.randf_range(.8,2.2)*(1.+.0012*(out-p.origin).length())
		far.add("shrub_a",Transform3D(Basis.IDENTITY.scaled(Vector3(big,big*rng.randf_range(.7,1.),big)),Vector3(out.x,Crescent.COUNTRY-.10,out.z)),0.,rng)
	var node := far.node(finish.call("green_far"))
	node.name = "Scrub"
	add_child(node)
