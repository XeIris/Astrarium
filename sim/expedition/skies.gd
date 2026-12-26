class_name Skies
extends Node3D

# The island's hour and weather, and all that follows from them: the sun or the moon, the sky's colours, haze, how
# wet the ground is, rain and snow round the eye, how the wind moves things, and which lamps are lit. Left alone it is
# dawn when an expedition begins and the day goes on from there, with a new spell of weather every twenty
# minutes, which the clock alone decides. She may ask for another hour or another sky.

const KINDS := {
	"clear": {"name": "Clear", "cover": .04, "thick": .25, "wind": 2.4},
	"fair": {"name": "Fair", "cover": .3, "thick": 1., "wind": 1.89},
	"cloudy": {"name": "Cloudy", "cover": .75, "thick": 1.8, "grey": .42, "wind": 4.5, "haze": 11000.},
	"grey": {"name": "Overcast", "cover": 1., "thick": 1.8, "grey": 1., "wind": 4., "haze": 8000.},
	"rain": {"name": "Rain", "cover": 1., "thick": 1.8, "grey": 1., "gloom": .92, "rain": .5, "wind": 6.5, "haze": 3600., "cool": 3.},
	"storm": {"name": "Storm", "cover": 1., "thick": 1.8, "grey": 1., "gloom": .64, "rain": 1., "wind": 17., "haze": 2200., "cool": 5.},
	"windy": {"name": "Windy", "cover": .4, "thick": 1.25, "wind": 14.},
	"mist": {"name": "Mist", "cover": 1., "thick": 1.5, "grey": 1., "gloom": 1.12, "wind": .7, "haze": 150., "cool": 2.},
	"snow": {"name": "Snow", "cover": 1., "thick": 1.8, "grey": .95, "gloom": 1.1, "snow": 1., "wind": 3., "haze": 1500., "cool": 14.},
}
## The hours she can ask for.
const HOURS := {"dawn": ["Dawn",START], "morning": ["Morning",8.3], "noon": ["Midday",12.], "evening": ["Evening",17.7], "dusk": ["Dusk",18.62], "night": ["Night",22.]}
const START := 6.4
## Which spells come when nobody asks, each as likely as it is often here.
const ROUND := ["fair","fair","fair","clear","clear","cloudy","cloudy","grey","rain","rain","windy","mist","storm"]
const SPELL := 1200.
const LATITUDE := 32.
const DROPS := 6000
## Splashes there are at once, how far from the eye one can be made out, m, and how long it lasts, s.
const SPLASHES := 200
const SEEN := 9.
const LASTS := .38
const LAMPS := 7
const NUMBERS := ["cover","thick","grey","gloom","rain","snow","wind","haze","cool"]
const PLAIN := {"cover": .3, "thick": 1., "grey": 0., "gloom": 1., "rain": 0., "snow": 0., "wind": 1.89, "haze": 15000., "cool": 0.}

var campus: Campus
## What she has asked for: a kind, or "" for what comes; and how far on from the clock's own hour it is, h.
var asked := ""
var shift := 0.
## Seconds of the expedition's clock.
var clock := 0.
## The weather as it is, easing toward what is asked or due; and what it leaves on the ground, 0 to 1.
var now := PLAIN.duplicate()
var wet := 0.
var puddles := 0.
var lying := 0.
## The wind, m/s in the place's metres, with its gusts.
var wind := Vector3(1.6,0.,1.)
## Up to the sun, in the terrace's metres, and how far it is over the horizon, rad.
var sun_way := Campus.SUN
var high := 0.
## 0 by day, 1 by night.
var dark := 0.
var flash := 0.
var key := Vector3.ONE
var fill := Vector3.ONE
## How much of a lamp's light she stands in.
var lamplight := 0.
var _phase := 0.
var _fallen := 0.
var _shown := {}
var _fall: MultiMeshInstance3D
var _splash: MultiMeshInstance3D
var _lamps: Array[OmniLight3D] = []
var _next_flash := 6.
var _axis := Vector3.UP
var _dice := RandomNumberGenerator.new()

func _init(for_: Campus) -> void:
	campus = for_
	name = "Skies"
	var north := (Crescent.at(0.,1.)-Crescent.at(0.,0.)).normalized()
	_axis = (north*cos(deg_to_rad(LATITUDE))+Vector3.UP*sin(deg_to_rad(LATITUDE))).normalized()
	_dice.seed = 3
	_fall = _shower("fall",DROPS,_streak())
	_splash = _shower("splash",SPLASHES,_crown())
	for i in LAMPS:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.,.80,.56)
		lamp.omni_range = 16.
		lamp.light_specular = .35
		lamp.omni_attenuation = 1.1
		lamp.visible = false
		lamp.light_cull_mask &= ~(1<<(Campus.Masonry.GLASS-1))
		_lamps.append(lamp)
		add_child(lamp)

func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("crescent_air",Vector4(1.6,1.,0.,1.))
	RenderingServer.global_shader_parameter_set("crescent_rain",Vector4.ZERO)
	RenderingServer.global_shader_parameter_set("crescent_town",Vector4.ZERO)
	RenderingServer.global_shader_parameter_set("crescent_roof_at",Vector4(1e6,1e6,.001,.001))

func hour() -> float:
	return fposmod(hours(),24.)

## Hours since midnight of the day she set out, which the island's boards tell the day by.
func hours() -> float:
	return START+shift+clock/3600.

## The kind of weather there is or is on its way.
func kind() -> String:
	return asked if asked!="" else due(clock)

## The spell that the clock alone brings.
static func due(at: float) -> String:
	var n := floori(at/SPELL)
	if n<=0: return "fair"
	var dice := RandomNumberGenerator.new()
	dice.seed = 7919*n+17
	return ROUND[dice.randi()%ROUND.size()]

## Ask for a kind of weather and an hour, either "" for as it comes. It is there at once.
func ask(kind_: String, hour_ := "") -> void:
	asked = kind_
	if hour_=="natural": shift = 0.
	elif hour_!="": shift = fposmod(HOURS[hour_][1]-START-clock/3600.,24.)
	settle()

## Be what is asked, all of it, without the time that would take.
func settle() -> void:
	now = _wanted()
	wet = 1. if now.rain>.05 else (.35 if now.haze<400. else 0.)
	puddles = clampf(now.rain*1.6,0.,1.)
	lying = now.snow
	_shown = {}
	show_()
	campus.retake()

func _wanted() -> Dictionary:
	var out := PLAIN.duplicate()
	out.merge(KINDS[kind()],true)
	out.erase("name")
	return out

## `at` is where she is, `eye` the camera and `look` the way it faces.
func advance(dt: float, at: Vector3, eye: Vector3, look := Vector3.FORWARD) -> void:
	var to := _wanted()
	for key: String in NUMBERS: now[key] = move_toward(now[key],to[key],absf(to[key]-now[key])*dt/25.+dt*absf(float(PLAIN[key]) if key=="haze" else 1.)*.002)
	var raining: float = now.rain
	wet = move_toward(wet,1. if raining>.02 else (.35 if now.haze<400. else 0.),dt*(raining*.05+.0035))
	puddles = move_toward(puddles,clampf(raining*1.6,0.,1.),dt*(.012 if raining*1.6>puddles else .0022))
	lying = move_toward(lying,1. if now.snow>.3 else 0.,dt*.008)
	# Gusts: slow swells of the wind with quicker ones on them, stronger the harder it blows.
	_phase += dt*(.55+.24*float(now.wind))
	var gust: float = 1.+minf(.45,.03*float(now.wind))*(sin(_phase*.31)+.5*sin(_phase*.83+1.))
	wind = Vector3(.848,0.,.530)*float(now.wind)*gust
	_fallen += dt*(1.3 if now.snow>.05 else 8.5)
	_strike(dt)
	show_()
	_round(at,eye)
	_land(dt,eye,look)

# Lightning, somewhere behind the cloud.
func _strike(dt: float) -> void:
	flash = maxf(0.,flash-dt*3.4)
	if now.rain<.8: return
	_next_flash -= dt
	if _next_flash>0.: return
	flash = 1.
	_next_flash = _dice.randf_range(.12,.3) if _dice.randf()<.45 else _dice.randf_range(7.,24.)

## Set the light, the sky and the shaders. What costs a new picture of the sky waits until it would show.
func show_() -> void:
	RenderingServer.global_shader_parameter_set("crescent_air",Vector4(wind.x,wind.z,_phase,wind.length()/1.89))
	RenderingServer.global_shader_parameter_set("crescent_rain",Vector4(wet,puddles,now.rain,lying))
	RenderingServer.global_shader_parameter_set("crescent_town",Vector4(lamps(),at_home(hour()),at_work(hour()),0.))
	sun_way = Campus.SUN.normalized().rotated(_axis,-deg_to_rad(15.)*(hour()-START))
	high = asin(clampf(sun_way.y,-1.,1.))
	var up := rad_to_deg(high)
	dark = smoothstep(-2.,-10.,up)
	var day := smoothstep(17.,38.,up)
	var dusk := smoothstep(9.,0.,up)*(1.-dark)
	var grey: float = clampf(now.grey,0.,1.)
	var look := {"mood": Vector4(day,dusk,dark,grey), "sun": sun_way if up>-5. else moon_way(), "gloom": now.gloom+flash*1.6, "thick": now.thick, "haze": now.haze}
	var moved: bool = _shown.is_empty() or absf(flash-_shown.get("flash",0.))>.05 or (look.mood as Vector4).distance_to(_shown.mood)>.012 or (look.sun as Vector3).angle_to(_shown.sun)>.004 or absf(look.thick-_shown.thick)>.03 or absf(look.gloom-_shown.gloom)>.02 or absf(look.haze-_shown.haze)>.02*_shown.haze
	if not moved: return
	look.flash = flash
	_shown = look
	_light(look,day,dusk,grey)

## The full moon, across the sky from the sun and never quite down.
func moon_way() -> Vector3:
	var out := -sun_way
	out.y = maxf(out.y,.35)
	return out.normalized()

func _light(look: Dictionary, day: float, dusk: float, grey: float) -> void:
	var sky: ShaderMaterial = campus.finishes.green_sky
	var sea: ShaderMaterial = campus.finishes.green_sea
	for mat: ShaderMaterial in [sky,sea]:
		mat.set_shader_parameter("sun_dir",look.sun)
		mat.set_shader_parameter("mood",look.mood)
		mat.set_shader_parameter("gloom",look.gloom)
	sky.set_shader_parameter("thick",look.thick)
	var env := campus.env
	var sun := campus.sun
	var clear_ := pow(1.-grey,1.4)
	var up := rad_to_deg(high)
	if up>-5.:
		var tone := Color(1.,.80,.60).lerp(Color(1.,.95,.87),day).lerp(Color(1.,.48,.24),dusk)
		sun.light_color = tone
		sun.light_energy = lerpf(lerpf(2.1,lerpf(1.7,1.32,smoothstep(38.,70.,up)),day),1.5,dusk)*smoothstep(-1.5,3.,up)*clear_
		var ray := Vector3(2.1,1.24,.62).lerp(Vector3(2.3,2.1,1.8),day).lerp(Vector3(1.9,.62,.20),dusk)*smoothstep(-1.5,3.,up)*clear_
		sea.set_shader_parameter("ray",ray)
	else:
		sun.light_color = Color(.60,.72,1.)
		sun.light_energy = 1.15*dark*clear_
		sea.set_shader_parameter("ray",Vector3(.10,.12,.15)*dark*clear_)
	sun.shadow_opacity = 1.
	campus.face(look.sun)
	# What the open sky gives, as a share of the dawn's.
	var level := lerpf(lerpf(lerpf(1.,1.15,day),.42,dusk),.035,dark)*lerpf(1.,.80*float(look.gloom),grey)
	sea.set_shader_parameter("daylight",Vector3(1.,1.,1.).lerp(Vector3(1.05,1.1,1.1),day)*level)
	sea.set_shader_parameter("chop",clampf(float(now.wind)/1.89*.45+.55,.7,2.4))
	var fog := Color(.86,.63,.60).lerp(Color(.66,.76,.87),day).lerp(Color(.36,.22,.30),dusk).lerp(Color(.013,.019,.032),dark)
	var lead := Color(.55,.56,.60).lerp(Color(.60,.65,.70),day).lerp(Color(.17,.17,.23),dusk).lerp(Color(.105,.110,.128),dark)*float(look.gloom)
	env.fog_light_color = fog.lerp(lead,grey)
	# Over the clouds that lie on the coast the summit stands clear.
	var haze: float = float(look.haze)*(9. if campus.place=="summit" and look.haze<400. else 1.)
	env.fog_depth_end = haze
	var thick := clampf(1.-haze/6000.,0.,1.)
	env.fog_density = lerpf(.80,1.,thick)
	env.fog_depth_curve = lerpf(.42,.62,thick)
	env.fog_aerial_perspective = lerpf(.85,.35,thick)
	# The eye opens as the light goes. A colour of its own does that, since the engine scales no light that it takes
	# from the sky.
	var low := maxf(dusk,dark)
	env.ambient_light_sky_contribution = 1.-.5*low
	env.ambient_light_color = Color(.17,.135,.21).lerp(Color(.020,.032,.066),dark).lerp(Color(.12,.12,.15).lerp(Color(.21,.21,.25),dark),grey).linear_to_srgb()
	env.ambient_light_energy = lerpf(1.08,2.,low)
	# What falls on her, against what falls on her at dawn: from the sun, and from everywhere else.
	key = Vector3(sun.light_color.r,sun.light_color.g/.80,sun.light_color.b/.60)*sun.light_energy/2.1
	key = key.min(Vector3.ONE*1.2)
	# The eye opens to the dark, for her as for everything round her.
	fill = Vector3(.86,.92,1.1).lerp(Vector3.ONE,1.-dark)*lerpf(lerpf(level,.66,dusk),.34,dark)

# Rain, snow and the lamps go with her.
func _round(at: Vector3, eye: Vector3) -> void:
	var foot := at.y-.9
	var snow: bool = now.snow>.05
	_fall.visible = now.rain>.02 or snow
	if _fall.visible:
		var mat: ShaderMaterial = _fall.material_override
		mat.set_shader_parameter("flake",snow)
		mat.set_shader_parameter("fallen",_fallen)
		mat.set_shader_parameter("speed",1.3 if snow else 8.5)
		mat.set_shader_parameter("amount",now.snow*.8 if snow else clampf(.25+.75*float(now.rain),0.,1.))
		mat.set_shader_parameter("tone",Vector3(1.,1.02,1.06)*(.85 if dark<.5 else .12) if snow else _tone())
		mat.set_shader_parameter("foot",foot)
		mat.set_shader_parameter("hood",Projection(hood.affine_inverse()))
		mat.set_shader_parameter("hood_size",hood_size)
	_light_lamps(at,eye)

var _patter := 0.
var _ends := PackedFloat32Array()
# In the island's metres.
var _spots := PackedVector3Array()
var _fell := Transform3D.IDENTITY

# Where drops land in the view: each splash is over in a moment, and the next stands on the ground at another spot.
func _land(dt: float, eye: Vector3, look: Vector3) -> void:
	var under := campus.lands_at(eye) if now.rain>.02 else -INF
	_splash.visible = eye.y-under<SEEN
	if not _splash.visible: return
	_patter += dt
	var many := _splash.multimesh
	if _ends.is_empty():
		_ends.resize(SPLASHES)
		_spots.resize(SPLASHES)
		for i in SPLASHES: _ends[i] = _patter+LASTS*i/SPLASHES
	# All round the eye when it looks down, else no wider than the view.
	var wide := lerpf(.95,PI,smoothstep(.45,.85,-look.y))
	var way := atan2(look.x,look.z)
	# They stay where they fell on the island while a tram or a train carries the place along.
	var home := campus._frame
	var back := home.affine_inverse()
	var moved := home!=_fell
	_fell = home
	for i in SPLASHES:
		if _patter<_ends[i]:
			if moved: many.set_instance_transform(i,Transform3D(Basis.IDENTITY,back*_spots[i]))
			continue
		_ends[i] = _patter+LASTS*_dice.randf_range(.75,1.25)
		var a := way+_dice.randf_range(-wide,wide)
		var p := eye+Vector3(sin(a),0.,cos(a))*SEEN*sqrt(_dice.randf())
		p.y = campus.lands_at(p)
		_spots[i] = home*p
		many.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))
		many.set_instance_custom_data(i,Color(_patter,_ends[i],_dice.randf(),0.))
	var mat: ShaderMaterial = _splash.material_override
	mat.set_shader_parameter("clock",_patter)
	mat.set_shader_parameter("amount",now.rain)
	mat.set_shader_parameter("tone",_tone())

## Where the splashes in the view are, in the place's metres.
func splashes() -> PackedVector3Array:
	var out := PackedVector3Array()
	if not _splash.visible: return out
	for i in SPLASHES: if _patter<_ends[i] and _spots[i]!=Vector3.ZERO: out.append(campus._frame.affine_inverse()*_spots[i])
	return out

func _tone() -> Vector3:
	return Vector3.ONE*(.62 if dark<.5 else .16)*lerpf(1.,.5,smoothstep(9.,0.,rad_to_deg(high)))

## How far the lamps are up, 0 to 1.
func lamps() -> float:
	var lit := smoothstep(4.,-5.,rad_to_deg(high))
	return maxf(lit,.5) if now.grey>.8 and now.gloom<.6 else lit

## The share of a town's windows that are lit, from hour to hour. Homes go dark as people go to bed. Offices are
## emptied by eight, and from then on their towers show next to nothing, so that the observatory has its sky.
static func at_home(hour_: float) -> float:
	return _by_hour([[0.,.09],[1.5,.025],[5.,.03],[6.6,.34],[8.5,.14],[16.5,.20],[18.5,.52],[21.,.58],[22.5,.34],[24.,.09]],hour_)
static func at_work(hour_: float) -> float:
	return _by_hour([[0.,.012],[5.5,.02],[7.5,.45],[9.,.62],[17.5,.60],[19.,.30],[20.,.10],[22.,.03],[24.,.012]],hour_)
static func _by_hour(rows: Array, hour_: float) -> float:
	for i in rows.size()-1:
		if hour_<=rows[i+1][0]: return lerpf(rows[i][1],rows[i+1][1],(hour_-rows[i][0])/(rows[i+1][0]-rows[i][0]))
	return rows[-1][1]

## A roof that moves, over whoever is under it: its metres in the place's, half its width and length, and its
## height. No rain falls through it.
var hood := Transform3D.IDENTITY
var hood_size := Vector3.ZERO

# The lamp posts nearest her give light once it is dark; the others only glow.
func _light_lamps(her: Vector3, eye: Vector3) -> void:
	var lit := lamps()
	lamplight = 0.
	for beam in campus.island.floods:
		beam.visible = lit>.05
		beam.light_energy = 13.*lit
	for lamp in _lamps: lamp.visible = lit>.02
	if lit<=.02: return
	var posts := campus.posts_here()
	for post in posts: lamplight = maxf(lamplight,lit*smoothstep(9.,2.5,Vector2(post.x-her.x,post.z-her.z).length()))
	# Those the view is of matter more than those behind it.
	var at := eye.lerp(her,.5)
	posts.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(at)<b.distance_squared_to(at))
	for i in LAMPS:
		if i>=posts.size():
			_lamps[i].visible = false
			continue
		_lamps[i].position = posts[i]+Vector3.UP*2.85
		# The furthest is faint, so that none is seen to come on.
		var edge: float = posts[mini(LAMPS,posts.size()-1)].distance_to(at) if posts.size()>LAMPS else 60.
		_lamps[i].light_energy = 6.*lit*smoothstep(edge,edge-9.,posts[i].distance_to(at))

## How much of the sun or the moon gets through to throw a shadow, 0 to 1.
func direct() -> float:
	return clampf(campus.sun.light_energy/.6,0.,1.)

## What the boards say of it.
func report() -> Dictionary:
	var up := rad_to_deg(high)
	return {"name": KINDS[kind()].name, "kind": kind(), "wind": now.wind, "gust": float(now.wind)*(1.+minf(.45,.03*float(now.wind))*1.5), "from": "SW", "rain": 0. if now.rain<.02 else 14.*pow(now.rain,1.6),
		"snow": now.snow>.05, "cover": now.cover, "temp": 11.+9.*clampf(up/60.,-.3,1.)-float(now.cool), "dark": dark}

func save() -> Dictionary:
	return {"kind": asked, "shift": shift}

func restore(from: Dictionary) -> void:
	asked = from.get("kind","")
	shift = float(from.get("shift",0.))
	settle()

static func error(from: Variant) -> String:
	if not from is Dictionary: return "the sky is malformed."
	if not (from.get("kind","") is String and (from.get("kind","")=="" or KINDS.has(from.kind))): return "there is no such weather."
	if from.size()!=2 or not from.has("kind") or not from.has("shift"): return "the sky is malformed."
	var by: Variant = from.shift
	if not (by is float or by is int) or not is_finite(by) or by<0. or by>=24.: return "the hour is malformed."
	return ""

# MESHES

func _shower(shader: String, count: int, mesh: Mesh) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = mesh
	many.instance_count = count
	var dice := RandomNumberGenerator.new()
	dice.seed = count
	for i in count:
		many.set_instance_transform(i,Transform3D.IDENTITY)
		many.set_instance_custom_data(i,Color(dice.randf(),dice.randf(),dice.randf(),dice.randf()))
	many.custom_aabb = AABB(Vector3(-1e5,-1e5,-1e5),Vector3(2e5,2e5,2e5))
	var out := MultiMeshInstance3D.new()
	out.multimesh = many
	out.material_override = ShaderMaterial.new()
	out.material_override.shader = load(Finishes.SHADERS+shader+".gdshader")
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.visible = false
	add_child(out)
	return out

static func _streak() -> Mesh:
	var out := QuadMesh.new()
	out.size = Vector2.ONE
	return out

# An open cone, six-sided: UV.y is 0 at its foot.
static func _crown() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a := TAU*i/6.
		var b := TAU*(i+1)/6.
		for row: Array in [[a,.5,0.],[b,.5,0.],[b,1.,1.],[a,.5,0.],[b,1.,1.],[a,1.,1.]]:
			tool.set_uv(Vector2(0.,row[2]))
			tool.add_vertex(Vector3(cos(row[0])*row[1],row[2],sin(row[0])*row[1]))
	return tool.commit()
