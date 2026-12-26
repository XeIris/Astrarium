extends Node3D

# The Crescent as it is seen from its areas and from the train, at its true size and place
# in the terrace's metres: the sea, the country and its mountain, the maglev, the roads, the woods
# along both, and a plain shape for each area and pad until it is near. Each area draws its own ground over this.

const Masonry := preload("res://sim/expedition/masonry.gd")
const Garden := preload("res://sim/expedition/garden.gd")
const WATER := Crescent.WATER
## How much of the legs either side goes with the first one, m: what is seen from its two stations.
const BEFORE := 150.
const AFTER := 900.
## A length of guideway, which is its model's, and how many of them stand between two piers.
const SPAN := 12.
const STRIDE := 3
## Past this its fittings are finer than a pixel and a plain beam does, m.
const CLOSE := 170.
## Past this so is the beam, and one ribbon a leg is what is left of it.
const BEAM := 2600.

var campus: Campus
var finish: Callable
var sea := MeshInstance3D.new()
## The pads and the areas as seen from afar, by name.
var far_pads := {}
var far_areas := {}
## What lights the rockets after dark (Skies).
var floods: Array[SpotLight3D] = []

func _init(finish_: Callable, water: ShaderMaterial) -> void:
	finish = finish_
	campus = finish_.get_object()
	name = "Island"
	_sea(water)
	add_child(Country.held().draw(finish.call("country"),water))
	add_child(leg("terrace"))
	_ribbons()
	for id: String in Crescent.PADS: _pad(id)

func _sea(water: ShaderMaterial) -> void:
	sea.mesh = _water()
	sea.custom_aabb = AABB(Vector3(-32000.,-3.,-32000.),Vector3(64000.,6.,64000.))
	sea.name = "Sea"
	sea.position.y = WATER
	sea.material_override = water
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)

## How far apart its corners are round the eye, m, where its waves break (sea.gdshader).
const FACET := 1.5
# A sheet to the horizon that is fine in the middle and ever coarser outward.
static func _water() -> ArrayMesh:
	var ticks := PackedFloat32Array([0.])
	var step := FACET
	while ticks[-1]<30000.:
		if ticks[-1]>=120.: step *= 1.28
		ticks.append(ticks[-1]+step)
	var line := PackedFloat32Array()
	for i in range(ticks.size()-1,0,-1): line.append(-ticks[i])
	line.append_array(ticks)
	var n := line.size()
	var points := PackedVector3Array()
	points.resize(n*n)
	var index := PackedInt32Array()
	index.resize((n-1)*(n-1)*6)
	var k := 0
	for j in n:
		for i in n:
			points[j*n+i] = Vector3(line[i],0.,line[j])
			if i==0 or j==0: continue
			var at := j*n+i
			index[k] = at-n-1
			index[k+1] = at-n
			index[k+2] = at
			index[k+3] = at-n-1
			index[k+4] = at
			index[k+5] = at-1
			k += 6
	var rows := []
	rows.resize(Mesh.ARRAY_MAX)
	rows[Mesh.ARRAY_VERTEX] = points
	rows[Mesh.ARRAY_INDEX] = index
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,rows)
	return out

# What is left of the line a long way off: a flat ribbon inside the beam's own depth.
func _ribbons() -> void:
	for row: Array in Crescent.legs():
		var line: Crescent.Line = row[1]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := ceili(line.length/60.)
		for i in n+1:
			var at := line.pose(line.length*i/n)
			for x: float in [-1.35,1.35]:
				for y: float in [-.55,-1.7]:
					st.set_normal(Vector3.UP if y>-1. else at.basis.x*signf(x))
					st.add_vertex(at*Vector3(x,y,0.))
			if i==0: continue
			var k := i*4
			for q: Vector2i in [Vector2i(0,2),Vector2i(1,0),Vector2i(2,3)]:
				for t: int in [k-4+q.x,k+q.x,k-4+q.y,k-4+q.y,k+q.x,k+q.y]: st.add_index(t)
		var node := _node(st.commit(),"Ribbon",finish.call("hall_beam"))
		node.extra_cull_margin = 10.

func _node(mesh: Mesh, name_: String, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = name_
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

## One leg of the guideway, close up. The first has the ends of its neighbours that show from its
## stations; the others leave those out. Safe on a worker thread.
func leg(id: String) -> Node3D:
	var node := Node3D.new()
	node.name = "Leg"+id.capitalize()
	var line := Crescent.leg(id)
	var at: Array[Transform3D] = []
	if id=="terrace":
		var last := Crescent.leg("research")
		for i in range(ceili(BEFORE/SPAN),0,-1): at.append(last.pose(last.length-(i-.5)*SPAN))
	var from := AFTER if id=="launch" else 0.
	var to := line.length-(BEFORE if id=="research" else 0.)
	var n := roundi((to-from)/SPAN)
	for i in n: at.append(line.pose(lerpf(from,to,(i+.5)/n)))
	if id=="terrace":
		var next := Crescent.leg("launch")
		for i in ceili(AFTER/SPAN): at.append(next.pose((i+.5)*SPAN))
	# Under a station the platforms hide all but the top of it. Outside, each station stands in a cutting,
	# which has a floor of its own as far as the ground round it is drawn.
	var under: Array[Transform3D] = []
	var open: Array[Transform3D] = []
	var cut: Array[Transform3D] = []
	var stands := []
	for stop: String in Crescent.STOPS: stands.append([Crescent.frame(stop).affine_inverse(),Crescent.STOPS[stop].own,stop])
	for p in at:
		var docked := false
		var sunk := false
		for row: Array in stands:
			var there: Vector3 = row[0]*p.origin
			if there.distance_to(Crescent.DOCK)>700.: continue
			docked = docked or there.distance_to(Crescent.DOCK)<=36.
			sunk = sunk or (there.z>-36. and there.z<306. if row[2]=="terrace" else there.z>row[1].position.y+12. and there.z<row[1].end.y-12.)
		(under if docked else open).append(p)
		if sunk: cut.append(p)
	_rank(node,"hall_girder_far",under,"Under")
	_rank(node,"hall_girder",open,"Guideway",Vector2(0.,CLOSE))
	_rank(node,"hall_girder_far",open,"Far",Vector2(CLOSE,BEAM))
	_rank(node,"hall_bed",cut,"Cutting",Vector2(0.,CLOSE))
	var feet: Array[Transform3D] = []
	var deep := PackedFloat32Array()
	for i in range(STRIDE,n,STRIDE):
		var p := line.pose(lerpf(from,to,float(i)/n))
		# It stands upright under a beam that leans into the bend.
		var top := p*Vector3(0.,-1.92,0.)+Vector3.UP*1.92
		feet.append(Transform3D(Basis(Vector3.UP,atan2(p.basis.z.x,p.basis.z.z)),top))
		deep.append(WATER-top.y)
	_rank(node,"hall_pier",feet,"Piers",Vector2(0.,BEAM),deep)
	# The line's own feet stop a car as trees do.
	var trunks := PackedVector3Array()
	for foot in feet: trunks.append(Vector3(foot.origin.x,foot.origin.z,1.1))
	if id!="terrace":
		var grown := belt(id)
		trunks.append_array(grown.get_meta("trunks"))
		node.add_child(grown)
	node.set_meta("trunks",trunks)
	return node

# A row of one model, in pieces short enough to leave out behind her. `seen` is how near and how far from
# the middle of a piece it is drawn, 0 for no limit; `tide` where the water stands on each, for the finish
# that shows it.
func _rank(into: Node3D, id: String, at: Array[Transform3D], name_: String, seen := Vector2.ZERO, tide := PackedFloat32Array()) -> void:
	const PIECE := 10
	for from in range(0,at.size(),PIECE):
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = not tide.is_empty()
		many.mesh = campus.models[id]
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
		into.add_child(node)

## The cable to the summit: its towers, and the ropes from one station's rails to the other's.
func lift() -> Node3D:
	var node := Node3D.new()
	node.name = "Lift"
	var out := Masonry.new()
	var line := Crescent.lift()
	var side := line.axes*Vector3.FORWARD
	for bend in line.towers():
		var foot := bend[bend.size()/2]+side*.5*Crescent.Lift.BESIDE
		Gondola.tower(out,bend,side,Country.held().at(Vector2(foot.x,foot.z)))
	var rope := line.rope()
	for way: float in [0.,Crescent.Lift.BESIDE]:
		# Two that each cabin rides on, and between them the one that runs.
		for row: Vector3 in [Vector3(-Gondola.APART,0.,.05),Vector3(Gondola.APART,0.,.05),Vector3(-Gondola.HAUL.x,Gondola.HAUL.y,.035)]:
			var at := PackedVector3Array()
			for q in rope: at.append(q+Vector3.UP*(Gondola.OVER-row.y)+side*(way+row.x))
			out.tube(at,row.z,"works_dark",5)
	out.build(node,finish)
	return node

## What grows beside a leg and the road that goes with it, wherever the country is wooded, and scrub where
## it is not. Within sight of the road they are models, and pictures beyond.
func belt(id: String) -> Node3D:
	const PIECE := 800.
	const EACH := 640
	const NEAR := 70.
	var out := Node3D.new()
	out.name = "Belt"
	var line := Crescent.leg(id)
	var country := Country.held()
	var roads := Roads.held()
	var rng := RandomNumberGenerator.new()
	rng.seed = 31+hash(id)
	var owns := []
	for stop: String in Crescent.STOPS: owns.append([Crescent.frame(stop).affine_inverse(),(Crescent.STOPS[stop].own as Rect2).grow(-20.)])
	var home: Rect2 = Crescent.STOPS.terrace.own
	var trunks := PackedVector3Array()
	for part in ceili(line.length/PIECE):
		var far := Garden.Thicket.new()
		var close := {}
		var mid := line.place((part+.5)*PIECE)
		for i in EACH:
			var s := (part+rng.randf())*PIECE
			if s>line.length: continue
			var t := line.pose(s)
			var side := rng.randf()
			var off := lerpf(9.,70.,side*side*4.) if side<.5 else lerpf(70.,460.,(side-.5)*2.)
			var p := t.origin+t.basis.x*off*(1. if rng.randf()<.5 else -1.)
			var q := Vector2(p.x,p.z)
			var y := country.at(q)
			if y<WATER+1.6: continue
			var in_place := false
			for own: Array in owns:
				var there: Vector3 = own[0]*Vector3(p.x,0.,p.z)
				in_place = in_place or (own[1] as Rect2).has_point(Vector2(there.x,there.z))
			if in_place: continue
			var road := roads.near(q)
			var beside: float = absf(road.off) if not road.is_empty() else INF
			if roads.spare(q)<2.6: continue
			var wooded := country.woods(q)
			var kind := "shrub_a"
			# The hills round the terrace run out over the country's edge.
			if home.has_point(q): y = maxf(y,Campus.academic(q))
			y = roads.over(q,y)
			const D := 3.
			var slope := Vector2(country.at(q+Vector2(D,0.))-country.at(q-Vector2(D,0.)),country.at(q+Vector2(0.,D))-country.at(q-Vector2(0.,D))).length()/(2.*D)
			if slope>Garden.STEEP: wooded = 0.
			if rng.randf()<wooded*1.1:
				var die := rng.randf()
				kind = "spruce_a" if die<.42 else ("spruce_b" if die<.62 else ("tree_b" if die<.84 else "tree_c"))
				if beside<Roads.BANK or off<11.: continue
			elif rng.randf()<.45: continue
			var big := rng.randf_range(.8,1.5) if kind!="shrub_a" else rng.randf_range(.6,1.5)*(1.+.0012*off)
			var to := Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(big,big*rng.randf_range(.85,1.2),big)),Vector3(p.x,y-Garden.SUNK,p.z))
			if kind!="shrub_a": trunks.append(Vector3(p.x,p.z,Garden.KINDS[kind].stem*big))
			if beside<44. and kind!="shrub_a":
				var model := kind+"_mid" if kind.begins_with("tree") else kind
				close.get_or_add(model,[] as Array[Transform3D]).append(to)
				far.add(kind,to,NEAR,rng)
			else: far.add(kind,to,0.,rng)
		if not far.data.is_empty():
			var node := far.node(finish.call("green_far"))
			node.name = "Woods"
			# Its cards stand up in the shader, so its box has to be told.
			node.custom_aabb = AABB(mid-Vector3(1000.,60.,1000.),Vector3(2000.,160.,2000.))
			node.visibility_range_end = 3200.
			out.add_child(node)
		for model: String in close: Garden.strew(campus.models[model],close[model],"Tree",out,60.,NEAR+36.)
	out.set_meta("trunks",trunks)
	return out

## The plain shape an area has until it is built: `rows` of [box in its own metres, finish].
func outline(id: String, rows: Array) -> void:
	var out := Masonry.new()
	var node := Node3D.new()
	node.name = id.capitalize()
	for row: Array in rows: out.box(row[0],row[1],0.)
	out.build(node,finish)
	for child: Node in node.get_children():
		if child is GeometryInstance3D: child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.transform = Crescent.frame(id)
	add_child(node)
	far_areas[id] = node

func _pad(id: String) -> void:
	var pad: Dictionary = Crescent.PADS[id]
	var at := Crescent.at(pad.at.x,pad.at.y,Crescent.COUNTRY)
	var out := Masonry.new()
	out.box(AABB(at+Vector3(-Roads.PAD,-1.,-Roads.PAD),Vector3(2.*Roads.PAD,13.5,2.*Roads.PAD)),"stone",10.)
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
	# From its masts at three corners, up the whole of it.
	var frame := Crescent.frame(id)
	for mast: Vector3 in [Vector3(-92.,16.,-88.),Vector3(92.,16.,-88.),Vector3(20.,16.,120.)]:
		var beam := SpotLight3D.new()
		var from_ := frame*mast
		beam.transform = Transform3D(Basis.looking_at(frame*Vector3(0.,tower[id]*.52,0.)-from_),from_)
		beam.spot_range = 320.
		beam.spot_angle = 38.
		beam.spot_attenuation = .35
		beam.light_color = Color(1.,.96,.88)
		beam.light_specular = .3
		beam.visible = false
		add_child(beam)
		floods.append(beam)
