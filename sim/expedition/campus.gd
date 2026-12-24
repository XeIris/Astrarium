class_name Campus
extends Node3D

# What the terrace looks like: its blocks (Terrace), the coast around it, the sky, the
# dawn light and the parked shuttle. Local metres, drawn in the pipeline's model view.

const Masonry := preload("res://sim/expedition/masonry.gd")
const SUN := Vector3(-.89,.27,-.37)
const WATER := -5.2
const COLOURS := {"stone": "c9c1b8", "roof": "d8d2ca", "ceiling": "cfc9c2", "wall": "b9b3ae", "metal": "39424f", "brass": "b98c4e",
	"trim": "e2702a", "wood": "8a6547", "soil": "3a2f29", "panel": "2f3846", "cloth": "4c5a6c", "mirror": "8f9aa8",
	"dome": "e6e2dc", "shell": "e9e6e1", "dark": "232a35", "rust": "b4552c"}
const PLANETS := ["Mercury","Venus","Earth","Mars","Jupiter","Saturn","Uranus","Neptune"]
const TINTS := ["b9a48c","f0d6a0","62a8ff","ff7a4a","e7b98a","f0dca0","9fe8ee","5c7cff"]

var ground: Terrace
var env := Environment.new()
var sun := DirectionalLight3D.new()
var lamps: Array[OmniLight3D] = []
var panels: Array[MeshInstance3D] = []
var table := ShaderMaterial.new()
var shuttle: CraftModel.Craft
var vehicle := {}
var berth := Node3D.new()
var finishes := {}
var rng := RandomNumberGenerator.new()

func _init(on: Terrace) -> void:
	ground = on
	name = "Campus"
	rng.seed = 5
	_light()
	var solid := Masonry.new()
	for b in ground.blocks:
		if b.mat!="": solid.box(b.box,b.mat,.02 if b.mat in ["deck","apron","stone","roof"] else .008)
	_stairs(solid)
	solid.build(self,_finish)
	_doors()
	_table()
	_planters()
	_coast()
	berth.name = "Shuttle"
	add_child(berth)

func _finish(mat: String) -> Material:
	if finishes.has(mat): return finishes[mat]
	var out: Material
	match mat:
		"deck": out = _paving(Color("a9a19c"),Vector2(1.2,1.2),.004,.10,.62)
		"apron":
			out = _paving(Color("75787f"),Vector2(5.,5.),.011,.15,.78)
			out.set_shader_parameter("lane",Vector4(Terrace.EDGE,16.4,.5*(Terrace.GATE.x+Terrace.GATE.y),1.05))
		"floor": out = _paving(Color("8b7a6b"),Vector2(.22,2.4),.0016,.16,.42)
		"glass":
			var m := StandardMaterial3D.new()
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(.55,.72,.80,.10)
			m.roughness = .08
			m.metallic_specular = .8
			out = m
		"lamp":
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color(1.9,1.62,1.25)
			out = m
		_:
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(COLOURS.get(mat,"ff00ff"))
			m.roughness = {"metal": .42, "brass": .36, "mirror": .16, "cloth": .95, "panel": .5}.get(mat,.78)
			m.metallic = {"metal": .55, "brass": .8, "mirror": .75}.get(mat,0.)
			out = m
	out.resource_name = mat
	finishes[mat] = out
	return out

func _paving(base: Color, slab: Vector2, joint: float, grain: float, gloss: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/expedition/deck.gdshader")
	m.set_shader_parameter("base",base)
	m.set_shader_parameter("slab",slab)
	m.set_shader_parameter("joint",joint)
	m.set_shader_parameter("grain",grain)
	m.set_shader_parameter("gloss",gloss)
	return m

func _shader(name_: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/expedition/%s.gdshader"%name_)
	return m

func _light() -> void:
	var air := _shader("sky")
	air.set_shader_parameter("sun_dir",SUN)
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = air
	env.sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = .9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled = true
	env.fog_light_color = Color(.86,.63,.60)
	env.fog_density = .0010
	env.fog_sky_affect = 0.
	sun.light_color = Color(1.,.80,.60)
	sun.light_energy = 2.1
	sun.shadow_enabled = true
	sun.shadow_bias = .03
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 60.
	sun.directional_shadow_split_1 = .07
	sun.directional_shadow_split_2 = .18
	sun.directional_shadow_split_3 = .45
	sun.basis = Basis.looking_at(-SUN.normalized())
	add_child(sun)
	for at: Vector3 in [Vector3(-3.6,Terrace.CEILING-.25,10.3),Vector3(3.6,Terrace.CEILING-.25,10.3),
			Vector3(-3.6,Terrace.CEILING-.25,14.5),Vector3(3.6,Terrace.CEILING-.25,14.5)]:
		var lamp := OmniLight3D.new()
		lamp.position = at
		lamp.light_color = Color(1.,.86,.68)
		lamp.light_energy = 1.15
		lamp.omni_range = 7.5
		lamp.omni_attenuation = .8
		add_child(lamp)
		lamps.append(lamp)

## A flight of steps up to the shuttle's side.
func _stairs(out: Masonry) -> void:
	var z := .5*(Terrace.GATE.x+Terrace.GATE.y)
	var foot := 14.9
	for i in 5:
		var x := foot+.27*i
		out.box(AABB(Vector3(x,.20*(i+1)-.035,z-.42),Vector3(.30,.035,.84)),"metal",.006)
		out.box(AABB(Vector3(x-.002,.20*(i+1)-.03,z-.42),Vector3(.035,.032,.84)),"trim",.004)
	for side: float in [-1.,1.]:
		var s := z+side*.45
		out.rod(Vector3(foot-.05,.05,s),Vector3(foot+1.42,1.08,s),.032,"metal")
		out.rod(Vector3(foot+.05,.1,s),Vector3(foot+.05,1.12,s),.02,"metal")
		out.rod(Vector3(foot+1.38,.05,s),Vector3(foot+1.38,2.05,s),.02,"metal")
		out.rod(Vector3(foot+.05,1.10,s),Vector3(foot+1.38,2.03,s),.024,"brass")

func _doors() -> void:
	for i in 2:
		var node := MeshInstance3D.new()
		var shape := Masonry.new()
		var w := Terrace.DOOR
		shape.box(AABB(Vector3(-w*.5,0.,0.),Vector3(w,2.36,.035)),"glass",.004)
		for x: float in [-w*.5,w*.5-.05]: shape.box(AABB(Vector3(x,0.,-.004),Vector3(.05,2.36,.043)),"metal",.006)
		for y: float in [0.,2.29]: shape.box(AABB(Vector3(-w*.5+.05,y,-.004),Vector3(w-.1,.07,.043)),"metal",.006)
		shape.box(AABB(Vector3((w*.5-.13) if i==0 else (-w*.5+.10),.85,-.02),Vector3(.03,.6,.075)),"brass",.008)
		shape.build(node,_finish)
		node.name = "Door%d"%i
		add_child(node)
		panels.append(node)
	slide()

## Put the door panels where the ground says they are.
func slide() -> void:
	var at := ground.doors()
	for i in 2: panels[i].position = Vector3(at[i].get_center().x,at[i].position.y,at[i].position.z)

func _table() -> void:
	table = _shader("table")
	var node := MeshInstance3D.new()
	var shape := PlaneMesh.new()
	shape.size = Vector2(2.5,1.12)
	node.mesh = shape
	node.position = Terrace.TABLE+Vector3.UP*.903
	# Its near edge is the side she comes in by.
	node.rotation.y = PI
	node.material_override = table
	node.name = "Display"
	add_child(node)
	for x: float in [-3.6,0.,3.6]:
		var screen := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(2.08,.98)
		screen.mesh = quad
		screen.position = Vector3(x,Terrace.FLOOR+1.55,Terrace.BACK-.275)
		screen.rotation.y = PI
		screen.material_override = table
		add_child(screen)

## Show these planets on the table: [{name, x, z}] in AU from the Sun.
func chart(rows: Array) -> void:
	var places := PackedVector3Array()
	var tints := PackedColorArray()
	for row: Dictionary in rows:
		var i := PLANETS.find(row.name)
		if i<0: continue
		places.append(Vector3(row.x,row.z,.0075 if i<4 else .0125))
		tints.append(Color(TINTS[i]))
	table.set_shader_parameter("count",places.size())
	while places.size()<PLANETS.size():
		places.append(Vector3.ZERO)
		tints.append(Color.BLACK)
	table.set_shader_parameter("world",places)
	table.set_shader_parameter("tint",tints)

func _planters() -> void:
	var blade := SurfaceTool.new()
	blade.begin(Mesh.PRIMITIVE_TRIANGLES)
	const ROWS := 4
	for i in ROWS+1:
		var t := float(i)/ROWS
		var w := .011*(1.-t*t)
		for s: float in [-1.,1.]:
			blade.set_normal(Vector3(0.,.4,.9).normalized())
			blade.set_uv(Vector2(.5+.5*s,t))
			blade.add_vertex(Vector3(s*w,t*.44,.16*t*t))
		if i>0:
			var n := i*2
			for k: int in [n-2,n-1,n,n-1,n+1,n]: blade.add_index(k)
	var tufts := MultiMesh.new()
	tufts.transform_format = MultiMesh.TRANSFORM_3D
	tufts.mesh = blade.commit()
	tufts.instance_count = 2600
	for i in tufts.instance_count:
		var side := -1. if i%2 else 1.
		var at := Vector3(side*rng.randf_range(Terrace.STAIR+.2,Terrace.PORCH-.2),Terrace.FLOOR+.40,rng.randf_range(5.5,Terrace.LIP-.2))
		# Clumps, not a lawn.
		at.x += .10*sin(at.x*9.)
		var tall := rng.randf_range(.55,1.35)*(.75+.35*sin(at.x*4.3+at.z*3.1))
		tufts.set_instance_transform(i,Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(1.,maxf(tall,.4),1.)),at))
	var node := MultiMeshInstance3D.new()
	node.name = "Grass"
	node.multimesh = tufts
	node.material_override = _shader("grass")
	add_child(node)

func _coast() -> void:
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(9000.,9000.)
	sea.mesh = plane
	sea.position.y = WATER
	sea.name = "Sea"
	var water := _shader("sea")
	water.set_shader_parameter("sun_dir",SUN)
	sea.material_override = water
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
	var far := Masonry.new()
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = .013
	noise.fractal_octaves = 5
	# The bluff the terrace is cut into, the observatory's headland and the launch island.
	_land(noise,Vector2(8.,78.),Vector2(128.,68.),19.,.0,true)
	_land(noise,Vector2(-104.,-34.),Vector2(58.,40.),13.,.62,true)
	_land(noise,Vector2(300.,-362.),Vector2(150.,50.),7.,.25,false)
	_land(noise,Vector2(-560.,-660.),Vector2(430.,140.),74.,.3,false)
	_land(noise,Vector2(700.,-960.),Vector2(560.,150.),104.,.3,false)
	_seawall(far)
	_observatory(far,Vector3(-98.,12.2,-40.))
	_tower(far,Vector3(262.,2.,-344.))
	far.build(self,_finish)

# The terrace stands on piers in the water.
func _seawall(out: Masonry) -> void:
	for x: float in [-8.2,-3.,2.4,7.8,14.,20.,26.,32.]:
		for z: float in [-6.2,0.] if x<9. else [-12.2,-5.]:
			out.box(AABB(Vector3(x-.6,WATER-3.,z-.6),Vector3(1.2,-WATER+2.45,1.2)),"stone",.04)
	out.box(AABB(Vector3(-9.2,WATER-2.,4.),Vector3(18.4,-WATER+1.42,14.)),"stone",.1)
	out.box(AABB(Vector3(9.,WATER-2.,2.),Vector3(25.2,-WATER+1.32,11.)),"stone",.1)

# An island or headland: `size` half-extents in x and z, `high` its crest, `flat` how
# much of the middle is a plateau.
func _land(noise: FastNoiseLite, at: Vector2, size: Vector2, high: float, flat: float, wooded: bool) -> void:
	const W := 111
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tall := PackedFloat32Array()
	for j in W:
		for i in W:
			var u := Vector2(2.*i/(W-1)-1.,2.*j/(W-1)-1.)
			var p := at+u*size
			var warp := noise.get_noise_2d(p.x*1.7+90.,p.y*1.7)
			var edge := 1.-clampf(u.length()+.34*warp,0.,1.)
			var rise := smoothstep(0.,lerpf(.85,.30,flat),edge)
			# Ridges and gullies, worn off where the top is level.
			var ridge := 1.-2.*absf(noise.get_noise_2d(p.x*1.9,p.y*1.9))
			var y := WATER-2.+(high-WATER+2.)*rise*lerpf(.42+.58*ridge*ridge,1.,flat)
			y += noise.get_noise_2d(p.x*8.,p.y*8.)*minf(high*.07,1.5)*(1.-flat)
			# Nothing rises through the terrace, the apron or the building.
			if p.x>-11.5 and p.x<37. and p.y<20.: y = minf(y,WATER-1.)
			tall.append(y)
			st.add_vertex(Vector3(p.x,y,p.y))
			if i>0 and j>0:
				var n := j*W+i
				for k: int in [n-W-1,n-W,n,n-W-1,n,n-1]: st.add_index(k)
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	if not finishes.has("land"): finishes.land = _shader("land")
	node.material_override = finishes.land
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	if wooded: _wood(at,size,tall,W)

# Pines on whatever is neither shore nor cliff.
func _wood(at: Vector2, size: Vector2, tall: PackedFloat32Array, w: int) -> void:
	if not finishes.has("pine"):
		var shape := Masonry.new()
		shape.rod(Vector3.ZERO,Vector3.UP*1.4,.13,"soil",.09,6)
		for k in 4:
			var y := .9+.95*k
			shape.rod(Vector3(0.,y,0.),Vector3(0.,y+1.7,0.),1.25-.24*k,"pine",.05,9)
		finishes.pine = shape.mesh({"soil": Color("4a3a30"), "pine": Color("33452c")})
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = .95
		m.metallic_specular = .1
		finishes.bark = m
	var spots: Array[Transform3D] = []
	for i in 900:
		var gx := rng.randi_range(2,w-3)
		var gz := rng.randi_range(2,w-3)
		var y := tall[gz*w+gx]
		var fall := Vector2(tall[gz*w+gx+1]-tall[gz*w+gx-1],tall[(gz+1)*w+gx]-tall[(gz-1)*w+gx])/(4.*size/(w-1))
		if y<WATER+4.5 or fall.length()>.85: continue
		var p := at+(Vector2(gx,gz)/(w-1)*2.-Vector2.ONE)*size
		# Clear of the building and the dome.
		if Vector2(p.x,p.y-10.).length()<17. or Vector2(p.x+98.,p.y+40.).length()<17.: continue
		var big := rng.randf_range(.75,1.45)
		spots.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(big,big*rng.randf_range(.9,1.25),big)),Vector3(p.x,y-.25,p.y)))
	var trees := MultiMesh.new()
	trees.transform_format = MultiMesh.TRANSFORM_3D
	trees.mesh = finishes.pine
	trees.instance_count = spots.size()
	for i in spots.size(): trees.set_instance_transform(i,spots[i])
	var node := MultiMeshInstance3D.new()
	node.name = "Pines"
	node.multimesh = trees
	node.material_override = finishes.bark
	add_child(node)

func _observatory(out: Masonry, p: Vector3) -> void:
	out.rod(p-Vector3.UP*6.,p+Vector3.UP*4.2,8.2,"stone",7.9,40)
	out.rod(p+Vector3.UP*4.2,p+Vector3.UP*4.9,8.5,"metal",8.5,40)
	# A dome of rings, its slit left open toward the sea.
	const RINGS := 9
	const SIDES := 48
	var c := p+Vector3.UP*4.9
	var shell := out.batch("dome")
	var dark := out.batch("dark")
	for j in RINGS:
		var a := PI*.5*j/RINGS
		var b := PI*.5*(j+1)/RINGS
		for i in SIDES:
			var u := TAU*i/SIDES
			var v := TAU*(i+1)/SIDES
			var ps: Array[Vector3] = []
			for k: Vector2 in [Vector2(a,u),Vector2(a,v),Vector2(b,v),Vector2(b,u)]:
				ps.append(Vector3(cos(k.x)*cos(k.y),sin(k.x),cos(k.x)*sin(k.y)))
			var mid := (ps[0]+ps[1]+ps[2]+ps[3]).normalized()
			var open := absf(mid.dot(Vector3(.62,0.,.785)))<.16 and mid.dot(Vector3(.785,0.,-.62))>-.12
			(dark if open else shell).quad(c+ps[0]*7.9,c+ps[1]*7.9,c+ps[2]*7.9,c+ps[3]*7.9,mid)
	out.rod(p+Vector3(11.,-6.,4.),p+Vector3(11.,3.,4.),3.2,"stone",3.2,24)
	out.rod(p+Vector3(11.,3.,4.),p+Vector3(11.,5.2,4.),3.3,"dome",.3,24)

func _tower(out: Masonry, p: Vector3) -> void:
	out.box(AABB(p+Vector3(-26.,-8.,-20.),Vector3(52.,10.,40.)),"stone",.4)
	var foot := p+Vector3.UP*2.
	const TALL := 74.
	const HALF := 5.
	for sx: float in [-1.,1.]:
		for sz: float in [-1.,1.]:
			out.rod(foot+Vector3(sx*HALF,0.,sz*HALF),foot+Vector3(sx*HALF*.8,TALL,sz*HALF*.8),.62,"rust",.5,8)
	for k in 9:
		var y := TALL*k/9.
		var r := HALF*(1.-.2*k/9.)
		var next := HALF*(1.-.2*(k+1)/9.)
		for s: float in [-1.,1.]:
			var turn: float = 1. if k%2 else -1.
			out.rod(foot+Vector3(-r*turn,y,s*r),foot+Vector3(next*turn,y+TALL/9.,s*next),.26,"rust",.26,6)
			out.rod(foot+Vector3(s*r,y,-r*turn),foot+Vector3(s*next,y+TALL/9.,next*turn),.26,"rust",.26,6)
		out.box(AABB(foot+Vector3(-r-.4,y-.2,-r-.4),Vector3(2.*r+.8,.5,2.*r+.8)),"metal",.05)
	for y: float in [24.,44.,62.]: out.box(AABB(foot+Vector3(-14.,y,-1.),Vector3(10.,1.5,2.)),"rust",.1)
	out.rod(foot+Vector3(0.,TALL,0.),foot+Vector3(0.,TALL+15.,0.),.35,"metal",.1,8)
	# The vehicle beside it.
	var stack := foot+Vector3(-19.,3.,0.)
	out.rod(stack,stack+Vector3.UP*44.,4.4,"shell",4.4,28)
	out.rod(stack+Vector3.UP*44.,stack+Vector3.UP*46.,4.4,"dark",3.5,28)
	out.rod(stack+Vector3.UP*46.,stack+Vector3.UP*58.,3.5,"shell",3.5,28)
	out.rod(stack+Vector3.UP*58.,stack+Vector3.UP*67.,3.5,"shell",.4,28)

## The shuttle's flight deck, whose frame is the vehicle data's.
func cabin() -> Node3D:
	return shuttle.stage(str(vehicle.interior.stage)).group

func shuttle_cabin(interior: CraftInterior) -> void:
	interior.set_enabled(true,shuttle,vehicle)
	interior.light_windows(sun,sun)

## Park the shuttle, once its model has loaded.
func park(craft: Dictionary) -> void:
	vehicle = craft
	shuttle = CraftModel.build_craft(vehicle)
	berth.transform = Terrace.SHUTTLE
	berth.add_child(shuttle.group)
	var key := str(vehicle.stages[0].key)
	shuttle.update({"dt": 4., "attached": {key: true}, "deploy": {key: 1.}, "gear": {key: 1.}, "gimbal": {"x": 0., "z": 0.}, "flap": 0.})
