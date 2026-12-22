extends Node3D

const Ground := preload("res://tools/field/ground.gd")
const STEEL := Color("354760")
const PAINT := Color("edf1ec")
const GOLD := Color("ff8a28")
const DARK := Color("1b2a3c")
const LIGHT := Color("7eabc1")
const Y := Vector3.UP
const Z := Vector3.BACK
const X := Vector3.RIGHT
var finishes := {}
var deck := ShaderMaterial.new()

func _ready() -> void:
	deck.shader = preload("res://tools/field/deck.gdshader")
	var world := WorldEnvironment.new()
	var env := Environment.new()
	world.environment = env
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var air := ShaderMaterial.new()
	air.shader = preload("res://tools/field/sky.gdshader")
	env.sky.sky_material = air
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b1c6ea")
	env.ambient_light_energy = .62
	env.fog_enabled = true
	env.fog_density = .0085
	env.fog_light_color = Color("dce7fd")
	env.fog_sky_affect = .0
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.96
	sun.light_color = Color("fff1d9")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 24.
	sun.shadow_bias = .026
	add_child(sun)
	sun.look_at(Vector3(.55,-.42,-.94))
	_runway()
	_ladder()
	_range()

func _mesh(shape: Mesh, p: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.position = p
	if color==Color.TRANSPARENT:
		node.material_override = deck
	else:
		if not finishes.has(color):
			var mat := StandardMaterial3D.new()
			mat.albedo_color = color
			mat.roughness = .72
			finishes[color] = mat
		node.material_override = finishes[color]
	add_child(node)
	return node

func box(p: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return _mesh(shape,p,color)

func rod(a: Vector3, b: Vector3, radius: float, color: Color, end := -1.) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.bottom_radius = radius
	shape.top_radius = end if end>=0. else radius
	shape.radial_segments = 24
	shape.height = (b-a).length()
	var node := _mesh(shape,(a+b)*.5,color)
	node.basis = Basis(Quaternion(Y,(b-a).normalized()))
	return node

func section(start: float, end: float, y: float) -> void:
	var thick := .46+y
	box(Vector3(0.,y-thick*.5,(start+end)*.5),Vector3(10.,thick,end-start),Color.TRANSPARENT)

func _runway() -> void:
	section(-4.,Ground.FIRST,0.)
	for i in 9:
		var start := Ground.FIRST+i*Ground.DEPTH
		section(start,start+Ground.DEPTH,Ground.height(0.,start+.01))
		if i<5: _lip(start,true)
	for i in 5:
		var start := Ground.DOWN+i*Ground.DEPTH
		_lip(start,false)
		if i<4: section(start,start+Ground.DEPTH,Ground.height(0.,start+.01))
	section(Ground.END,Ground.HILLS,0.)
	section(Ground.FLAT,Ground.BASE+.24,0.)
	section(Ground.TOP-.2,40.,Ground.HIGH)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const W := 161
	const D := 129
	for j in D:
		for i in W:
			var x := 10.*i/(W-1)-5.
			var z := lerpf(Ground.HILLS,Ground.FLAT,float(j)/(D-1))
			st.add_vertex(Vector3(x,Ground.height(x,z),z))
			if i>0 and j>0:
				var n := i+j*W
				for k: int in [n-W-1,n-W,n,n,n-1,n-W-1]: st.add_index(k)
	st.generate_normals()
	_mesh(st.commit(),Vector3.ZERO,Color.TRANSPARENT)
	for x in range(-5,6):
		for z in [-4.,40.]:
			var q := Vector3(x,Ground.height(x,z),z)
			box(q+.27*Y,Vector3(.07,.57,.07),STEEL)
			box(q+.58*Y,Vector3(.075,.055,.075),GOLD)
			if x<5:
				for h in [.23,.53]: rod(q+h*Y,q+X+h*Y,.02,STEEL)
	for side in [-1.,1.]:
		for z in range(-4,40,2):
			if z==34: continue
			var p := Vector3(4.92*side,Ground.height(4.92*side,z),z)
			box(p+.25*Y,Vector3(.10,.58,.10),STEEL)
			box(p+.56*Y,Vector3(.103,.075,.103),GOLD)
			if z==32: continue
			var next := Vector3(p.x,Ground.height(p.x,z+2),z+2)
			for h in [.22,.52]: rod(p+Y*h,next+Y*h,.018,STEEL)
	for n in Ground.STARTS.size():
		var z: float = Ground.STARTS[n]
		for side in [-1.,1.]:
			var p := Vector3(4.72*side,Ground.height(4.72*side,z),z)
			box(p+.44*Y,Vector3(.37,.89,.15),DARK)
			box(p+.9*Y,Vector3(.37,.066,.15),GOLD)
			var mark := Label3D.new()
			mark.text = "0%d"%(n+1)
			mark.font_size = 88
			mark.pixel_size = .0029
			mark.position = p+.61*Y-.078*Z
			mark.rotation.y = PI
			add_child(mark)

func _lip(z: float, up: bool) -> void:
	var sign_z := 1. if up else -1.
	var y := Ground.height(0.,z+sign_z*.04)
	box(Vector3(0.,y-.061,z),Vector3(10.,.122,.008),STEEL)
	box(Vector3(0.,y,z+.017*sign_z),Vector3(10.,.004,.034),GOLD)

func _ladder() -> void:
	var pad := Vector3(Ground.LADDER_X,0.,Ground.BASE+.49)
	box(pad-.083*Y,Vector3(1.85,.166,.50),STEEL)
	for i in range(1,Ground.STEPS):
		var bar := Ground.rung(i,0.,true)+.143*Z
		box(bar-.023*Y,Vector3(.66,.046,.082),DARK)
		box(bar-.012*Y-.036*Z,Vector3(.66,.024,.014),GOLD)
	for side in [-1.,1.]:
		var base := Ground.rail(side,true,0.)
		base.y = 0.
		var tip := Ground.rail_end(side,true)
		rod(Ground.rail_start(side,true),tip,Ground.RAIL_RADIUS,GOLD)
		for h: float in [.06,Ground.HIGH-.07]:
			var point := base+h*Y
			rod(point,point+Z*(.34 if h>.1 else -.34),.028,STEEL)
		rod(tip,tip+.34*Z,Ground.RAIL_RADIUS,GOLD)
		rod(tip+.34*Z,base+.34*Z+Ground.HIGH*Y,Ground.RAIL_RADIUS,GOLD)
	for i in range(1,Ground.STEPS):
		var p := Ground.rung(i,0.)+.056*Z
		box(p-.023*Y+.014*Z,Vector3(.825,.046,.155),DARK)
		box(p-.012*Y-.060*Z,Vector3(.83,.024,.015),GOLD)
	for side in [-1.,1.]:
		var p := Vector3(.409*side,-.12,Ground.BASE+.06)
		var slope := Vector3(0.,Ground.LIFT,Ground.RUN)
		rod(p,p+slope*8.3,.045,STEEL)
		var rail := Ground.rail(side,false,0.)
		rod(Ground.rail_start(side,false),Ground.rail_end(side,false),Ground.RAIL_RADIUS,GOLD)
		for i in [0,4,8]:
			rod(p+slope*i,rail+slope*(i-.5),.022,STEEL)
		var ledge := Vector3(side*2.81,Ground.HIGH,Ground.TOP-.2)
		box(ledge-.14*Y,Vector3(4.37,.28,.05),STEEL)
		box(ledge-.035*Y,Vector3(4.37,.028,.064),GOLD)

func _range() -> void:
	box(Vector3(0.,-12.,0.),Vector3(470.,.1,470.),Color("73abbf"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 836
	var noise := FastNoiseLite.new()
	noise.seed = rng.seed
	noise.frequency = .041
	noise.fractal_octaves = 5
	for layer in 3: _ridge(noise,layer)
	for p: Vector3 in [Vector3(-21.,0.,6.),Vector3(19.,0.,26.),Vector3(-16.,0.,42.),Vector3(14.,0.,-12.)]:
		_telescope(p)
	for i in 14:
		var x := rng.randf_range(12.,29.)*(1. if i%2 else -1.)
		var p := Vector3(x,rng.randf_range(-3.,.2),rng.randf_range(-15.,46.))
		box(p-6.*Y,Vector3(6.,12.,5.),STEEL)
		box(p,Vector3(6.2,.5,5.2),PAINT)
		rod(p,p+Y*4.,.062,STEEL,.024)
		rod(p+Y*3.8,p+Y*4.12,.044,GOLD)

func _ridge(noise: FastNoiseLite, layer: int) -> void:
	const SECTORS := 480
	const BANDS := 26
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := 76.+layer*48.
	for j in BANDS:
		var f := float(j)/(BANDS-1.)
		var radius := center-36.+f*48.
		for i in SECTORS:
			var a := TAU*i/SECTORS
			var q := Vector3(cos(a),0.,sin(a))*radius
			var crest := .53+.24*sin(6.*a+.047*center)+.19*sin(11.*a+.083*center)
			var ridge := 1.-absf(noise.get_noise_2d(q.x,q.z))
			var falloff := smoothstep(0.,.76,f)*(1.-smoothstep(.76,1.,f))
			var high := center*(crest*.085+.025*layer)+ridge*ridge*4.8
			q.y = lerpf(-13.,high,falloff)+noise.get_noise_2d(q.x*2.,q.z*2.)*1.3
			st.add_vertex(q)
			if j>0:
				var k := j*SECTORS+i
				var next := j*SECTORS+(i+1)%SECTORS
				for index: int in [k,next,k-SECTORS,next,next-SECTORS,k-SECTORS]:
					st.add_index(index)
	st.generate_normals()
	var hill := _mesh(st.commit(),Z*16.,[Color("526b80"),Color("8294af"),Color("c3cfe1")][layer])
	hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _telescope(p: Vector3) -> void:
	rod(p-13.*Y,p,4.5,LIGHT)
	rod(p,p+Y*1.7,3.48,PAINT)
	rod(p+Y*1.6,p+Y*2.5,3.52,DARK)
	rod(p+Y*2.42,p+Y*2.74,3.63,GOLD)
	var dome := SphereMesh.new()
	dome.radius = 3.57
	dome.height = 3.57
	dome.is_hemisphere = true
	_mesh(dome,p+Y*2.68,PAINT)
	var axis := Vector3(-signf(p.x),.79,-.53).normalized()
	var a := p+Y*2.4
	rod(a,a+axis*4.1,1.28,STEEL)
	rod(a+axis*4.,a+axis*5.,1.12,PAINT)
	rod(a+axis*5.,a+axis*5.03,1.,DARK)
	rod(a+axis*5.03,a+axis*5.05,.79,LIGHT)
	for i in 16:
		var offset := Basis(Y,TAU*i/16.)*X*3.52
		rod(p+offset,p+offset+Y*1.6,.045,STEEL)
	var mast := p+Z*3.4
	rod(mast,mast+Y*6.,.064,STEEL)
	for y in [5.2,5.5,5.8]: rod(mast+Y*y,mast+Y*(y+.15),.067,GOLD)
