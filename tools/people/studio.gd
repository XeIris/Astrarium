extends Node3D

# Passers-by in a plain studio, to look them over without the island.
#   Godot --path . res://tools/people/studio.tscn -- shots=/abs/dir [seed=0] [shot=line,faces,moves,parts]

const Folk := preload("res://sim/expedition/people/folk.gd")
const Moves := preload("res://sim/expedition/people/moves.gd")
var args := {}
var mat: ShaderMaterial
var cam := Camera3D.new()
var crowd: Array[MeshInstance3D] = []

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if "=" in a: args[a.get_slice("=",0)] = a.trim_prefix(a.get_slice("=",0)+"=")
	DirAccess.make_dir_recursive_absolute(args.shots)
	get_window().size = Vector2i(1800,1000)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("9fb4c2")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("aebccd")
	env.environment.ambient_light_energy = .62
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX if args.has("agx") else Environment.TONE_MAPPER_LINEAR
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-.75,float(args.get("sun","-.6")),0.)
	sun.light_color = Color(1.,.94,.86)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)
	var floor_ := MeshInstance3D.new()
	floor_.mesh = PlaneMesh.new()
	floor_.mesh.size = Vector2(60.,60.)
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color("b7b0a4")
	floor_.material_override = grey
	add_child(floor_)
	get_viewport().msaa_3d = Viewport.MSAA_4X
	add_child(cam)
	Folk.stock()
	mat = Folk.material()
	var seed_ := int(args.get("seed","0"))
	for shot: String in args.get("shot","line,faces,moves,parts").split(","):
		await call(shot,seed_)
		if shot=="cost": continue
		for i in 5: await get_tree().process_frame
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png(str(args.shots).path_join(shot+".png"))
		for b in crowd: b.free()
		crowd.clear()
	print("STUDIO DONE")
	get_tree().quit()

func _add(who: Dictionary, at: Vector3, yaw: float, clip: String, u: float, mind := Vector4(0,0,.3,0), held := 0.) -> MeshInstance3D:
	var began := Time.get_ticks_usec()
	var body := Folk.body(who,Folk.mesh(who),mat)
	if crowd.is_empty(): print("made in ",(Time.get_ticks_usec()-began)/1000.," ms, ",body.mesh.get_faces().size()/3," triangles")
	body.transform = Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*who.scale),at)
	body.set_instance_shader_parameter("act",Vector4(Moves.row(clip,u,Moves.BUILDS.find(who.build)),.5,1.,held))
	body.set_instance_shader_parameter("mind",mind)
	add_child(body)
	crowd.append(body)
	return body

func _view(from: Vector3, to: Vector3, lens: float) -> void:
	cam.look_at_from_position(from,to)
	cam.fov = lens

func line(seed_: int) -> void:
	for i in 18: _add(Folk.look(seed_+i),Vector3(-4.+(i%9)*1.,0.,-1.6*(i/9)+.0),PI+PI+.25*sin(i*2.),"stand" if i%3 else "stroll",.13*i)
	_view(Vector3(0.,2.1,7.4),Vector3(0.,.86,-.4),32.)

func faces(seed_: int) -> void:
	for i in 10: _add(Folk.look(seed_+i),Vector3(-1.75+i*.62-(3.1 if i>4 else 0.),0. if i<5 else -9.,0. if i<5 else 0.),.0+.35*sin(i*1.7),"stand",.0,Vector4(0,0,.31*i+.2,0))
	_view(Vector3(-.5,1.42,4.6),Vector3(-.5,1.36,0.),12.)

func moves(seed_: int) -> void:
	var ids := Moves.CLIPS.keys()
	for i in ids.size()*2:
		var who := Folk.look(seed_+(i%2)+2*(i/12))
		var id: String = ids[i/2]
		_add(who,Vector3(-5.6+(i%12)*1.02,0.,-2.*(i/12)),.75,id,.45 if i%2 else .2,Vector4(0,0,.4,0),1. if id.ends_with("phone") or id=="text" else 2. if id=="sip" else 0.)
	_view(Vector3(0.,3.6,11.5),Vector3(0.,.55,-1.7),34.)

func parts(seed_: int) -> void:
	var who := Folk.look(seed_)
	for i in 4: _add(who,Vector3(-1.5+i,0.,0.),i*PI*.5,args.get("clip","stand"),.1)
	_view(Vector3(0.,1.3,4.7),Vector3(0.,.86,0.),26.)

# What so many of them add to a frame, near enough to be whole and with the sun's shadows.
func cost(seed_: int) -> void:
	_view(Vector3(0.,2.2,9.),Vector3(0.,.8,-2.),50.)
	print("COST none ",_time())
	for n in 60:
		_add(Folk.look(seed_+n),Vector3(-5.5+(n%12)*1.,0.,2.-2.6*(n/12)),PI*.3*sin(n*3.),"stroll",.07*n)
		if args.has("noshade"): crowd[-1].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if args.has("bias"): crowd[-1].lod_bias = float(args.bias)
		if args.has("noink"): mat.next_pass = null
		if n+1 not in [1,12,24,60]: continue
		for k in 3: await get_tree().process_frame
		var began := Time.get_ticks_usec()
		for k in 100: for b in crowd: b.set_instance_shader_parameter("act",Vector4(40.+k*.1,50.,.5,0.))
		var told := (Time.get_ticks_usec()-began)/100000.
		print("COST ",n+1," ",_time()," ms, set in ",snappedf(told,.001)," ms, ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," draws, ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)," triangles")

func _time() -> float:
	var spent := []
	for batch in 6:
		var t := Time.get_ticks_usec()
		for i in 24: RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image()
		if batch>0: spent.append((Time.get_ticks_usec()-t)/24000.)
	spent.sort()
	return snappedf(spent[2],.01)
