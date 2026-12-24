class_name LocalView
extends RefCounted

# Metre-scale transparent flight pass with a second floating origin.
# Camera-relative placements subtract doubles before conversion to Vector3.
# Ground curvature, atmospheric lighting and cloud sampling contracts: AGENTS.md.
# Light energy compensates Lambert normalization; see docs/godot.md.

# THE TRANSPARENT QUEUE, declared (a centroid sort is noise within metres of the
# nozzle). Outside in:
#   sky    behind everything, depth-tested so the ground occludes it
#   smoke  ground cloud and deluge, which really hide what's behind them
#   flame  plume and entry sheath last: additive, so a flame lights the steam
# render_priority only sorts within the transparent list.
## The physical sky's energy at sea level; see where reflection_sky is built.
const SKY_ENERGY := 6.0
const ORDER := {"sky": -10, "clouds": -8, "sun": -6, "smoke": 10, "flame": 20, "flare": 40}

var pipe: RenderPipeline
var root: Node3D                 # everything in local space hangs under here
var camera: Camera3D             # pipe.local_cam — at the origin, rotation only
var sun: DirectionalLight3D
## The second sun (a binary companion or an interstellar destination): unshadowed,
## no disc.
var sun2: DirectionalLight3D
## Integrated starlight, already through the camera's exposure: an
## isotropic fill, the only light between the stars (see spaceflight.gd).
var _starlight := 0.0
var hemi: Array = []             # the hemisphere's ±Y pair
var ground: MeshInstance3D
var sky: MeshInstance3D
var ground_mat: ShaderMaterial
var sky_mat: ShaderMaterial
## The sun as the vehicle sees it (sun_disc.gdshader), independent of air.
var sun_disc: MeshInstance3D
var sun_mat: ShaderMaterial
var _sun_l := Vector3.UP
var _sun_rgb := Vector3.ONE        # the star's colour, luminance 1
var _tau0 := Vector3.ZERO          # sea-level zenith optical depth, per channel
var _airmass := 1.0                # along the sun line, from the observer
const SUN_DIST := 3.0e6
## The lens's ghosts (shaders/flight/lens_flare.gdshader), and the sun's
## radiance entering the lens before the clouds, which it is fed.
var flare: MeshInstance3D
var flare_mat: ShaderMaterial
var _sun_entering := Vector3.ZERO
var reflection_sky: Sky
var reflection_material: PhysicalSkyMaterial
## The cloud field's three noise volumes (shaders/flight/clouds.gdshaderinc)
## and the pass that marches them (shaders/flight/clouds.gdshader).
var cloud_shape: NoiseTexture3D
var cloud_worley: NoiseTexture3D
var cloud_detail: NoiseTexture3D
var clouds: MeshInstance3D
var cloud_mat: ShaderMaterial
## The same field on the CPU, for what the DirectionalLight cannot know: how
## much of the sun reaches the vehicle (CloudField's header).
var cloud_field: CloudField
## That fraction, eased, and applied to the sun light's energy.
var sun_through := 1.0
## The star's colour on the light before the air, sRGB.
var sun_tint := Color.WHITE
## What the air takes from the Sun at its altitude, per channel, relative to overhead (where
## the light's calibration stands). Never more than 1.
var sun_extinction := Vector3.ONE
## Under a haze like Titan's, its diffuse daylight on the craft (_set_ambient), linear irradiance; else zero.
var _haze_fill := Vector3.ZERO
## Dust a storm has lifted over what the sky model already holds: an optical depth, set by the site's weather
## (SurfaceWeather), and its colour, linear. Zero in clear air.
var dust_extra := 0.0
var dust_tint := Color(0.6, 0.42, 0.28)
## Most of a storm's dust is in its lowest few km (MGS TES and MCS profiles: a well-mixed layer about 10 km
## deep, with the lifted dust densest near the ground): this deep, as an exponential fog, m.
const DUST_LAYER_M := 3000.0

## What of the haze's fill the engine's ambient puts on every surface, in the ground shaders' skylight units.
func haze_ambient() -> float:
	return (_haze_fill.x + _haze_fill.y + _haze_fill.z) / 3.0 / PI
## Sine of the Sun's height over the horizon the vehicle actually has, which is below the local
## horizontal by the dip. Past the limb it goes negative.
var sun_over_limb := 1.0
## The second star's part in the planet's daylight (planet_day), relative to the key star's.
var _sun2_day := 0.0
## How much of the ambient comes from the physical sky on High and Ultra, 0..1; the rest is
## _set_ambient's colour. That sky is black once its sun has set, whatever its air is doing, and
## it only knows the key star.
var sky_ambient := 1.0
## The share of the day's light an eclipse leaves on the scene as it is drawn; 1 outside the Observatory.
var daylight := 1.0
## Sun's altitude (°) over which High's ambient goes from the colour fill to the physical sky.
const SKY_AMBIENT_FROM := 0.0
const SKY_AMBIENT_TO := 10.0
## _set_ambient's bounce with the planet below in the dark. By eye: the tone curve's toe takes
## everything under about 0.06, and this leaves a vehicle a dim shape rather than a hole in the stars.
const NIGHT_BOUNCE := 0.13
var night_bounce := NIGHT_BOUNCE
## Planet spin since the flight began and the local axes: the local → planet-fixed
## transform for clouds and ground detail.
var _to_planet := Basis()
const CLOUD_BASE := 1500.0
const CLOUD_TOP := 4600.0
const CLOUD_SIGMA := 0.03
## The upper-atmosphere cloud LOD, m: starts a few km over the tops, complete by the
## stratopause.
const CLOUD_LOD_LO := CLOUD_TOP + 3000.0
const CLOUD_LOD_HI := 45000.0
var _cloud_steps := 28
var _cloud_light := 3
var _cloud_detail := 0.0
## [coverage, Terrain.cloud_z_table(coverage)], recomputed only when the coverage changes.
var _cloud_cover_z := [-1.0, 0.0]
var render_quality := "medium"
var _reflection_body := ""
var _has_air := true
## Everything that belongs to the vehicle hangs off here, so the whole craft
## can be swapped without touching the world.
var craft_root: Node3D

## The local camera's position in the local frame, metres, DOUBLE. The render
## camera itself is at the origin; see the header.
var cam_pos := DVec3.new()
## The ground patch's own vertical offset.
var ground_y := 0.0
var _placed: Array = []          # [Node3D, DVec3]
var _earth_requested := false
var _earth_color: Texture2D = null
var _earth_land: Texture2D = null

const _POLE := Vector3(0, -1, 0)

## Build the local-space scene inside pipe.local_root.
static func create_local_view(p: RenderPipeline) -> LocalView:
	return LocalView.new(p)

func _init(p: RenderPipeline) -> void:
	pipe = p
	camera = pipe.local_cam
	camera.fov = 55.0
	camera.near = 0.05
	camera.far = 4.0e6
	camera.transform = Transform3D.IDENTITY
	# Draw every triangle at every range (the imported meshes carry automatic LODs).
	pipe.local_vp.mesh_lod_threshold = 0.0
	root = Node3D.new()
	root.name = "LocalView"
	pipe.local_root.add_child(root)

	# Lights: a directional sun, a dim fill, and a hemisphere term for planetshine (a
	# large part of what lights a spacecraft in LEO).
	sun = DirectionalLight3D.new()
	sun.name = "sun"
	sun.light_color = Color.hex(0xfff4e2ff)
	sun.light_energy = 3.1 / PI
	sun.light_angular_distance = 0.53
	sun.shadow_enabled = false
	root.add_child(sun)
	sun2 = DirectionalLight3D.new()
	sun2.name = "sun2"
	sun2.shadow_enabled = false
	sun2.light_energy = 0.0
	root.add_child(sun2)
	# A physical sky that is never drawn: PBR metal reflects it, and on High it is
	# the ambient light. Its energy sets the skylight, because ambient_light_energy
	# does nothing while the sky contributes all of it. At 6 a white wall in shade
	# is about a fifth as bright as in sun, as a clear sky and the ground make it.
	reflection_sky = Sky.new()
	reflection_sky.radiance_size = Sky.RADIANCE_SIZE_64
	reflection_material = PhysicalSkyMaterial.new()
	reflection_material.turbidity = 3.0
	reflection_material.energy_multiplier = SKY_ENERGY
	reflection_sky.sky_material = reflection_material
	pipe.env_local.sky = reflection_sky
	for s in [1.0, -1.0]:
		var l := DirectionalLight3D.new()
		l.name = "bounce_up" if s > 0.0 else "bounce_down"
		l.light_negative = s < 0.0
		l.light_specular = 0.0
		l.shadow_enabled = false
		# s = +1 shines DOWN (lights n·y > 0); s = −1 shines UP, negative.
		l.basis = Basis.looking_at(Vector3(0, -s, 0), Vector3(0, 0, 1))
		root.add_child(l)
		hemi.append(l)
	_set_ambient(0.55)

	# ground: a unit disc re-tessellated radially so there are rings, not
	# one fan — 90 rings of 128.
	var rings := 90
	var segs := 128
	var pos := PackedVector3Array()
	var idx := PackedInt32Array()
	for r in rings + 1:
		var u := float(r) / rings
		for s in segs:
			var a := float(s) / segs * PI * 2.0
			pos.append(Vector3(cos(a) * u, 0.0, sin(a) * u))
	for r in rings:
		for s in segs:
			var a := r * segs + s
			var b := r * segs + (s + 1) % segs
			var c := (r + 1) * segs + s
			var d := (r + 1) * segs + (s + 1) % segs
			# (a, c, b), (b, c, d) — swapped once for Godot's winding
			idx.append_array([a, b, c, b, d, c])
	var nrm := PackedVector3Array()
	nrm.resize(pos.size())
	nrm.fill(Vector3.UP)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_INDEX] = idx
	var gm := ArrayMesh.new()
	gm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	ground_mat = ShaderMaterial.new()
	ground_mat.shader = load("res://shaders/flight/ground.gdshader")
	var gu := {
		"uRadius": 6.371e6, "uPatch": 4e4, "uEye": 0.0,
		"uGround": _v3(0x4a6b3f), "uRock": _v3(0x6b5a45), "uHaze": _v3(0x8fb6e8), "uSea": _v3(0x1b3a6b),
		"uSunDir": Vector3(0, 1, 0), "uScaleH": 8500.0, "uDensity": 2.4e-5, "uHasAir": 1.0,
		"uSeaLevel": 0.42, "uOceans": 1.0, "uSunI": 3.0, "uSkyI": 0.35, "uTemp": 288.0,
		"uGeoReady": 0.0, "uGeoFrame": Basis(), "uPadLocal": Vector2.ZERO,
	}
	for k in gu: ground_mat.set_shader_parameter(k, gu[k])
	# Opaque: in the transparent queue it could stamp out the plumes.
	ground = MeshInstance3D.new()
	ground.name = "ground"
	ground.mesh = gm
	ground.material_override = ground_mat
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# frustumCulled = false: the vertex shader stretches the unit disc to the
	# patch radius (up to 1.2e6 m) and drops it by the curvature.
	ground.custom_aabb = AABB(Vector3(-1.3e6, -2.0e5, -1.3e6), Vector3(2.6e6, 2.1e5, 2.6e6))
	root.add_child(ground)

	# sky dome: after the ground, no depth write (it hazes the ground near the
	# horizon), depth-tested. Radius 1.2e6, past the ground patch and inside far.
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/flight/sky_dome.gdshader")
	sky_mat.set_shader_parameter("uSunDir", Vector3(0, 1, 0))
	sky_mat.set_shader_parameter("uTint", _v3(0x4a7fd0))
	sky_mat.set_shader_parameter("uHaze", _v3(0x8fb6e8))
	sky_mat.set_shader_parameter("uEye", 0.0)
	sky_mat.set_shader_parameter("uScaleH", 8500.0)
	sky_mat.set_shader_parameter("uMS", SkyMS.texture())
	sky_mat.set_shader_parameter("uMSN", float(SkyMS.N_MU))
	sky_mat.set_shader_parameter("uGain", SkyMS.GAIN)
	sky_mat.set_shader_parameter("uHasAir", 1.0)
	sky_mat.set_shader_parameter("uThick", 1.05)
	sky_mat.render_priority = ORDER.sky
	sky = MeshInstance3D.new()
	sky.name = "sky"
	sky.mesh = CraftModel._to_mesh(CraftModel._sphere(3.0e6, 48, 28), sky_mat)
	sky.material_override = sky_mat
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky.custom_aabb = AABB(Vector3(-3.1e6, -3.1e6, -3.1e6), Vector3(6.2e6, 6.2e6, 6.2e6))
	root.add_child(sky)

	# cloud layer: a sphere round the camera marching the field per pixel and
	# stopping at the depth buffer.
	cloud_mat = ShaderMaterial.new()
	cloud_mat.shader = RenderPipeline.FULL_CLOUD_SHADER
	cloud_mat.render_priority = ORDER.clouds
	clouds = MeshInstance3D.new()
	clouds.name = "clouds"
	clouds.mesh = CraftModel._to_mesh(CraftModel._sphere(3000.0, 32, 16), cloud_mat)
	clouds.material_override = cloud_mat
	clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clouds.custom_aabb = AABB(Vector3(-3100, -3100, -3100), Vector3(6200, 6200, 6200))
	clouds.visible = false
	root.add_child(clouds)

	# the sun. After the sky and the clouds, before the smoke and flames,
	# so a launch cloud still passes in front of it.
	sun_mat = ShaderMaterial.new()
	sun_mat.shader = load("res://shaders/flight/sun_disc.gdshader")
	sun_mat.render_priority = ORDER.sun
	var sq := QuadMesh.new()
	sq.size = Vector2(1, 1)
	sun_disc = MeshInstance3D.new()
	sun_disc.name = "sun_disc"
	sun_disc.mesh = sq
	sun_disc.material_override = sun_mat
	sun_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the vertex shader turns and sizes it; never cull it
	sun_disc.custom_aabb = AABB(Vector3(-2.0e6, -2.0e6, -2.0e6), Vector3(4.0e6, 4.0e6, 4.0e6))
	root.add_child(sun_disc)
	# its ghosts: a full-screen pass, last of all, since they are in the
	# lens and in front of everything
	flare_mat = ShaderMaterial.new()
	flare_mat.shader = load("res://shaders/flight/lens_flare.gdshader")
	flare_mat.render_priority = ORDER.flare
	flare_mat.set_shader_parameter("uDist", SUN_DIST)
	flare = MeshInstance3D.new()
	flare.name = "lens_flare"
	flare.mesh = sq
	flare.material_override = flare_mat
	flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flare.custom_aabb = AABB(Vector3(-4.0e6, -4.0e6, -4.0e6), Vector3(8.0e6, 8.0e6, 8.0e6))
	root.add_child(flare)

	craft_root = Node3D.new()
	craft_root.name = "craft_root"
	root.add_child(craft_root)

	place(ground, DVec3.new())
	place(sky, DVec3.new())

# A world's stated dune field on the ground patch, about the eye's latitude (the pole is −Y in this frame).
func _set_dunes(d, east: DVec3, up: DVec3, north: DVec3, anchor) -> void:
	if d == null or (d as Dictionary).is_empty():
		ground_mat.set_shader_parameter("uDunes", Vector4.ZERO)
		return
	var b := deg_to_rad(float(d.bearing))
	ground_mat.set_shader_parameter("uDunes", Vector4(float(d.width), float(d.spacing), deg_to_rad(float(d.band)),
		asin(clampf(-up.y, -1.0, 1.0))))
	ground_mat.set_shader_parameter("uDuneAcross", Vector2(cos(b), -sin(b)))

# A world's stated seas on the ground patch: `maria` is [[unit centre (flight frame), angular radius rad], …].
func _set_maria(maria: Array, east: DVec3, up: DVec3, north: DVec3) -> void:
	var caps := PackedVector4Array()
	caps.resize(8)
	var n := mini(maria.size(), 8)
	for i in n:
		var c: DVec3 = maria[i][0]
		caps[i] = Vector4(c.dot(east), c.dot(up), c.dot(north), float(maria[i][1]))
	ground_mat.set_shader_parameter("uMariaN", n)
	if n > 0:
		ground_mat.set_shader_parameter("uMaria", caps)
		ground_mat.set_shader_parameter("uLiquid", MARIA_LIQUID)

## The far ground's colour for liquid methane under Titan's light: its deep reflectance (Liquid.deep_reflectance
## of Liquid.TITAN_SEA) with the haze's sky in it at methane's 1.7% normal reflectance. A shade, not a calculation.
const MARIA_LIQUID := Vector3(0.012, 0.016, 0.02)

## A haze's zenith optical depth from height `h` up, per channel, from the sky's own coefficients (SkyMS), for
## an air drawn by the physical sky; zero for any other.
static func haze_depth(atm, h: float) -> Vector3:
	if atm == null or not SkyMS.ATMOS.has(str(atm.get("scatter", ""))): return Vector3.ZERO
	var a: Dictionary = SkyMS.ATMOS[str(atm.scatter)]
	return (a.betaR as Vector3) * float(a.HR) * exp(-h / float(a.HR)) + (a.betaMExt as Vector3) * float(a.HM) * exp(-h / float(a.HM))

## How far a haze is past what the sky's table carries: 0 under a zenith depth of 2, 1 past 4 (sky_dome's
## deep_haze). Earth's is 0.1–0.3, Titan's about 5.
static func haze_weight(atm, h: float) -> float:
	var t := haze_depth(atm, h)
	return smoothstep(2.0, 4.0, (t.x + t.y + t.z) / 3.0)

## The sunlight a haze lets down diffusely to height `h`, per unit irradiance at the top, for a sun at cosine
## `mu0`: Eddington's two-stream, as sky_dome's deep_haze draws it.
static func haze_diffuse(atm, h: float, mu0: float) -> Vector3:
	var tau := haze_depth(atm, h)
	if tau == Vector3.ZERO: return Vector3.ONE
	var a: Dictionary = SkyMS.ATMOS[str(atm.scatter)]
	var tau_r: Vector3 = (a.betaR as Vector3) * float(a.HR) * exp(-h / float(a.HR))
	var tau_m: Vector3 = (a.betaM as Vector3) * float(a.HM) * exp(-h / float(a.HM))
	var out := Vector3.ZERO
	for i in 3:
		var ts := tau_r[i] + tau_m[i]
		var omega := ts / maxf(tau[i], 1e-9)
		var g := tau_m[i] * float((a.g as Vector3)[i]) / maxf(ts, 1e-9)
		var k := sqrt(3.0 * (1.0 - omega) * (1.0 - omega * g))
		out[i] = (0.5 + 0.75 * mu0) / (1.0 + 0.75 * (1.0 - g) * ts) * exp(-k * tau[i])
	return out

static func _v3(hex: int) -> Vector3:
	var c := U.lin(hex)
	return Vector3(c.r, c.g, c.b)

## Ambient 0x223044 × 0.30 plus a hemisphere (0x8899aa over 0x33302c, × bounce):
## see the header.
func _set_ambient(bounce: float) -> void:
	var fill := U.lin(0x223044)
	var skyc := U.lin(0x8899aa)
	var gnd := U.lin(0x33302c)
	# plus the starlight, isotropic and a little blue (the sky's mean star
	# is hotter than the Sun), on the same 3× scale as the sun's irradiance
	var sl := 3.0 * _starlight
	# Under a clear sky a wall facing away from the sun still gets ~15% of the sun's
	# light from the sky and the ground. The ±Y pair gives a vertical wall none, so
	# the isotropic part carries it.
	var k := bounce * (1.5 if _has_air else 0.5)
	var amb := Color(fill.r * 0.30 + (skyc.r + gnd.r) * k + sl * 0.85 + _haze_fill.x,
		fill.g * 0.30 + (skyc.g + gnd.g) * k + sl * 0.92 + _haze_fill.y,
		fill.b * 0.30 + (skyc.b + gnd.b) * k + sl * 1.0 + _haze_fill.z)
	var env := pipe.env_local
	# High takes the sky's directional irradiance from the physical sky.
	# Not under a haze like Titan's: the engine's sky does not know it, and its fill is in _haze_fill.
	var from_sky := sky_ambient if render_quality in ["high", "ultra"] and _has_air and _haze_fill == Vector3.ZERO else 0.0
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY if from_sky > 0.0 else Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_sky_contribution = from_sky
	var am := maxf(maxf(amb.r, amb.g), maxf(amb.b, 1e-6))
	# Environment colours are sRGB and converted like sRGB hex; these are
	# linear sums, so they go back through linear_to_srgb first.
	env.ambient_light_color = Color(amb.r / am, amb.g / am, amb.b / am).linear_to_srgb()
	env.ambient_light_energy = am / PI
	var half := Color((skyc.r - gnd.r) * 0.5, (skyc.g - gnd.g) * 0.5, (skyc.b - gnd.b) * 0.5)
	var hm := maxf(maxf(absf(half.r), absf(half.g)), maxf(absf(half.b), 1e-6))
	var hc := Color(absf(half.r) / hm, absf(half.g) / hm, absf(half.b) / hm).linear_to_srgb()
	for l: DirectionalLight3D in hemi:
		l.light_color = hc
		l.light_energy = hm * bounce / PI * (1.0 - from_sky)

## The Sun's shadow maps, for a vehicle on drawn ground (Spaceflight's surveyed site): on only then,
## since in the air nothing stands near enough to take a shadow. Four splits out to a few hundred metres;
## the ground's own shadows over longer reach are its shader's march.
const GROUND_SHADOW_REACH := 600.0
func set_ground_shadows(on: bool) -> void:
	sun.shadow_enabled = on
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = GROUND_SHADOW_REACH
	# Pack the near cascades tight around foreground vehicles and rocks, fading smoothly across splits.
	sun.directional_shadow_split_1 = 0.03
	sun.directional_shadow_split_2 = 0.12
	sun.directional_shadow_split_3 = 0.36
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_fade_start = 0.85
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 0.65
	sun.shadow_blur = 1.15

func set_render_quality(q: String) -> void:
	render_quality = q
	if q != "low" and cloud_shape == null:
		# Tiling noise volumes, built once on a worker thread. Worley is inverted so the
		# cells, not their edges, are dense (billows, not honeycomb).
		cloud_shape = _noise3d(96, 2731, FastNoiseLite.TYPE_PERLIN, 0.035, 4, false)
		cloud_worley = _noise3d(64, 977, FastNoiseLite.TYPE_CELLULAR, 0.05, 2, true)
		cloud_detail = _noise3d(48, 4410, FastNoiseLite.TYPE_CELLULAR, 0.09, 3, true)
		cloud_field = CloudField.new(cloud_shape, cloud_worley, cloud_detail)
		for m in [cloud_mat, ground_mat, sun_mat]:
			m.set_shader_parameter("uCloudShape", cloud_shape)
			m.set_shader_parameter("uCloudWorley", cloud_worley)
			m.set_shader_parameter("uCloudDetail", cloud_detail)
	# High: fine march, erosion, long light march. Medium: coarser. Low: no clouds.
	# _cloud_lod() cuts these with altitude.
	# Ultra: a finer march and a longer light march again.
	_cloud_steps = {"high": 64, "ultra": 104}.get(q, 28)
	_cloud_light = {"high": 6, "ultra": 9}.get(q, 3)
	_cloud_detail = 1.0 if q in ["high", "ultra"] else 0.0
	_cloud_lod(0.0)

static func _noise3d(size: int, seed: int, type: int, freq: float, octaves: int, invert: bool) -> NoiseTexture3D:
	var t := NoiseTexture3D.new()
	t.width = size; t.height = size; t.depth = size
	t.seamless = true
	t.invert = invert
	var n := FastNoiseLite.new()
	n.seed = seed
	n.noise_type = type
	n.frequency = freq
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	if type == FastNoiseLite.TYPE_CELLULAR:
		n.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
		n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	t.noise = n
	return t

## Keep `node` at local-frame position `p` (metres, double) under the local
## floating origin. `p` is held by reference: mutate it and the node follows.
func place(node: Node3D, p: DVec3) -> void:
	for pn in _placed:
		if pn[0] == node:
			pn[1] = p
			return
	_placed.append([node, p])

func unplace(node: Node3D) -> void:
	for i in range(_placed.size() - 1, -1, -1):
		if _placed[i][0] == node: _placed.remove_at(i)

## Put every placed node at (its local position − cam_pos), in double, and the
## render camera at the origin with the view's orientation.
func apply_origin(basis: Basis) -> void:
	camera.transform = Transform3D(basis, Vector3.ZERO)
	clouds.position = Vector3.ZERO
	var cl := cam_pos.to_v3()
	for m in [cloud_mat, ground_mat, sun_mat]: m.set_shader_parameter("uCamLocal", cl)
	pipe.prepare_clouds(cloud_mat, clouds.visible)
	# The sky column and ground haze run from the camera's height, not the vehicle's
	# (zero on the pad, which left rays below the horizontal with no path).
	var gy := 0.0
	for pn in _placed:
		if pn[0] == ground: gy = float((pn[1] as DVec3).y)
	var eye := maxf(float(cam_pos.y) - gy, 1.0)
	sky_mat.set_shader_parameter("uEye", eye)
	pipe.prepare_sky_lut(sky_mat, sky.visible, ground.visible)
	ground_mat.set_shader_parameter("uEye", eye)
	# The sun is at infinity: a fixed distance from the camera, whatever the
	# camera's position — which, here, is always the origin.
	sun_disc.position = _sun_l * SUN_DIST
	for pn in _placed:
		var n: Node3D = pn[0]
		if is_instance_valid(n):
			n.position = (pn[1] as DVec3).rel_v3(cam_pos)

## Point the local world at the vehicle's situation: +Y is local up and the origin
## is beneath it, so height above the patch is altitude.
## A physical sky's coefficients and multiple-scattering table (SkyMS.ATMOS), or the
## grey column. Off Earth the sky follows the star's flux through the exposure, as the
## ground does; Earth's stays at its noon calibration.
var _sky_kind := ""
func _sky_atmos(kind: String, star_flux: float) -> void:
	var on := SkyMS.ATMOS.has(kind)
	sky_mat.set_shader_parameter("uPhysical", 1.0 if on else 0.0)
	if not on: return
	sky_mat.set_shader_parameter("uSkyFlux", 1.0 if kind == "earth" else star_flux)
	if kind == _sky_kind: return
	_sky_kind = kind
	var a: Dictionary = SkyMS.ATMOS[kind]
	sky_mat.set_shader_parameter("uBetaR", a.betaR)
	sky_mat.set_shader_parameter("uBetaM", a.betaM)
	sky_mat.set_shader_parameter("uBetaMExt", a.betaMExt)
	sky_mat.set_shader_parameter("uMieG", a.g)
	sky_mat.set_shader_parameter("uBetaO", a.betaO)
	sky_mat.set_shader_parameter("uHR", float(a.HR))
	sky_mat.set_shader_parameter("uHM", float(a.HM))
	sky_mat.set_shader_parameter("uTop", float(a.top))
	sky_mat.set_shader_parameter("uMS", SkyMS.texture(kind))
	sky_mat.set_shader_parameter("uAirglow", 1.0 if kind == "earth" else 0.0)

## Earth's airglow and aurora: the geomagnetic pole in the dome's frame (from the
## site's geography), the storm's Kp, and the night display gain.
const MAG_POLE := Vector2(80.7, -72.7)   # IGRF-13, epoch 2020: geomagnetic north pole, °N °E
const NIGHT_GAIN := 3.0e5
func _night_emission(env: Dictionary, pad, map_site, east: DVec3, up: DVec3, north: DVec3, sun_l: Vector3, kp: float) -> void:
	var earth: bool = env.name == "Earth"
	# Night: the sun 6° or more below the eye's horizon, seen from the ground or orbit.
	var night := U.smooth(-sun_l.y, 0.0, 0.10) if earth else 0.0
	sky_mat.set_shader_parameter("uEmitGain", NIGHT_GAIN * night)
	sky_mat.set_shader_parameter("uKp", kp)
	var geo := earth and pad != null and map_site != null
	sky_mat.set_shader_parameter("uAurora", 1.0 if geo else 0.0)
	if not geo: return
	# The site's local axes in the geographic frame, as the ground's map uses them.
	var site_up := DQuat.nrm((pad as DVec3).clone())
	var pole := DVec3.new(0.0, -1.0, 0.0)
	var site_north := DQuat.nrm(pole.clone().add_scaled_in(site_up, -pole.dot(site_up)))
	var site_east := DQuat.nrm(site_north.cross(site_up))
	var lat := deg_to_rad(float(map_site.lat)); var lon := deg_to_rad(float(map_site.lon))
	var g_up := Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))
	var g_north := Vector3(-sin(lat) * cos(lon), cos(lat), -sin(lat) * sin(lon))
	var g_east := Vector3(-sin(lon), 0.0, cos(lon))
	var to_geo := func(v: DVec3) -> Vector3:
		return g_east * float(v.dot(site_east)) + g_up * float(v.dot(site_up)) + g_north * float(v.dot(site_north))
	var ml := deg_to_rad(MAG_POLE.x); var mo := deg_to_rad(MAG_POLE.y)
	var m := Vector3(cos(ml) * cos(mo), sin(ml), cos(ml) * sin(mo))
	sky_mat.set_shader_parameter("uMagPole", Vector3(m.dot(to_geo.call(east)), m.dot(to_geo.call(up)), m.dot(to_geo.call(north))))

## Zodiacal light round the ecliptic, and noctilucent clouds where and when they form:
## poleward of ~50° in the two months either side of the summer solstice (sub-solar
## latitude past ~+15° on the site's side; Gadsden & Schröder 1989).
func _upper_sky(o: Dictionary, env: Dictionary, up: DVec3, east: DVec3, north: DVec3) -> void:
	var earth: bool = env.name == "Earth"
	sky_mat.set_shader_parameter("uZodiac", 1.0 if earth else 0.0)
	var to_parent: Basis = (o.get("frame", Basis()) as Basis).inverse()
	var ecl := DVec3.from_v3(to_parent * Vector3.UP)
	sky_mat.set_shader_parameter("uEclPole", Vector3(ecl.dot(east), ecl.dot(up), ecl.dot(north)))
	var nlc := 0.0
	if earth:
		var lat := asin(clampf(-up.y, -1.0, 1.0))
		var sw: DVec3 = o.sunDirWorld
		var dec := asin(clampf(-sw.y / maxf(sw.length(), 1e-12), -1.0, 1.0))
		nlc = U.smooth(absf(rad_to_deg(lat)), 48.0, 58.0) * U.smooth(rad_to_deg(dec) * signf(lat), 12.0, 18.0)
	sky_mat.set_shader_parameter("uNLC", nlc)

## `o`: {env, altitude, surfaceR (m, the ground sphere under the eye), sunDirWorld, upWorld, northWorld (DVec3), starFlux,
## padWorld: DVec3|null, mapSite: {lat, lon}|null, frame: Basis}. "World" here is
## the vessel's parent frame; `frame` turns it into orrery axes. Returns {east, north, up}.
func update(o: Dictionary) -> Dictionary:
	var env: Dictionary = o.env
	var atm = env.atm
	var has_air := 1.0 if atm != null else 0.0
	_has_air = atm != null
	pipe.env_local.reflected_light_source = Environment.REFLECTION_SOURCE_SKY \
		if render_quality in ["high", "ultra"] and atm != null else Environment.REFLECTION_SOURCE_DISABLED
	# Near-field aerial perspective gives the tower and vehicle a shared air
	# volume. The long-range ground shader still handles the horizon.
	pipe.env_local.volumetric_fog_enabled = render_quality in ["high", "ultra"] and atm != null \
		and float(o.altitude) < 3000.0
	pipe.env_local.volumetric_fog_density = 0.00018
	pipe.env_local.volumetric_fog_length = 1100.0
	pipe.env_local.volumetric_fog_albedo = Color(0.82, 0.88, 0.95)
	pipe.env_local.volumetric_fog_anisotropy = 0.55
	pipe.env_local.volumetric_fog_sky_affect = 0.0
	# Lifted dust closes the view in every direction, the sky with it.
	# Thinning upward with the layer it is mixed through, so the view opens as a vehicle climbs out of it.
	var dust_here := dust_extra * exp(-maxf(float(o.altitude), 0.0) / DUST_LAYER_M)
	var dusty := dust_here > 0.02 and atm != null
	pipe.env_local.fog_enabled = dusty
	if dusty:
		pipe.env_local.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		pipe.env_local.fog_density = dust_here / DUST_LAYER_M
		pipe.env_local.fog_light_color = dust_tint.linear_to_srgb()
		# Lit by the day that reaches it: dark under a night sky.
		pipe.env_local.fog_light_energy = (0.6 + 0.5 * exp(-dust_here)) * clampf(sun_over_limb * 3.0, 0.01, 1.0)
		pipe.env_local.fog_sun_scatter = 0.25
		pipe.env_local.fog_sky_affect = 1.0
		pipe.env_local.fog_aerial_perspective = 0.0
	if atm != null and _reflection_body != str(env.name):
		_reflection_body = str(env.name)
		reflection_material.rayleigh_color = Color.hex((int(atm.tint) << 8) | 0xff)
		reflection_material.turbidity = clampf(float(atm.rho0) * 3.0, 1.0, 10.0)
	var h := maxf(float(o.altitude), 0.0)
	# Under a haze like Titan's an eye, or Huygens' cameras, adapts to the light that gets down to it.
	var haze_w := haze_weight(atm, h)
	if haze_w > 0.0:
		var t := haze_diffuse(atm, h, 1.0)
		o.starFlux = float(U.nz(o.get("starFlux"), 1.0)) / lerpf(1.0, maxf((t.x + t.y + t.z) / 3.0, 0.02), haze_w)
	var R_s := float(U.nz(o.get("surfaceR"), env.radius))
	# Horizon √(2Rh), floored, and capped where the orrery's planet mesh takes over.
	var horizon := sqrt(2.0 * R_s * maxf(h, 3.0)) * 1.35
	var patch := clampf(horizon, 2.5e4, 1.2e6)
	var sh := Rocketry.scale_height(atm, h) if atm != null else 1.0
	if atm != null:
		# Skylight comes from the air above, which thins with the pressure; the third
		# that stays stands in for the bright ground and cloud below.
		var column := clampf(Rocketry.pressure(atm, h) / maxf(Rocketry.pressure(atm, 0.0), 1e-9), 0.0, 1.0)
		var sky_e := SKY_ENERGY * (0.3 + 0.7 * column)
		# Every change re-integrates the radiance, so only a real one.
		if absf(sky_e - reflection_material.energy_multiplier) > 0.02 * SKY_ENERGY:
			reflection_material.energy_multiplier = sky_e
	ground_mat.set_shader_parameter("uPatch", patch)
	ground_mat.set_shader_parameter("uRadius", R_s)
	ground_mat.set_shader_parameter("uEye", h)
	ground_mat.set_shader_parameter("uHasAir", has_air)
	ground_mat.set_shader_parameter("uScaleH", sh)
	ground_mat.set_shader_parameter("uGround", _v3(int(env.ground)))
	ground_mat.set_shader_parameter("uRock", _v3(int(env.rock)))
	ground_mat.set_shader_parameter("uOceans", 1.0 if env.oceans else 0.0)
	ground_mat.set_shader_parameter("uSea", _v3(int(env.sea)))
	if atm != null:
		ground_mat.set_shader_parameter("uHaze", _v3(int(atm.haze)))
		sky_mat.set_shader_parameter("uTint", _v3(int(atm.tint)))
		sky_mat.set_shader_parameter("uHaze", _v3(int(atm.haze)))
		sky_mat.set_shader_parameter("uScaleH", sh)
		# Optical thickness scaled off the body's surface density, so Mars gets
		# its thin butterscotch sky and Venus a wall of it, from one number.
		# A world whose air comes from its climate says so from its Rayleigh depth.
		sky_mat.set_shader_parameter("uThick", clampf(float(atm.get("skyThick", float(atm.rho0) * 0.9)), 0.02, 6.0))
		_sky_atmos(str(atm.get("scatter", "")), float(U.nz(o.get("starFlux"), 1.0)))
		ground_mat.set_shader_parameter("uDensity", 2.6e-5 * clampf(float(atm.rho0), 0.02, 4.0))
	sky_mat.set_shader_parameter("uEye", h)
	sky_mat.set_shader_parameter("uRadius", R_s)
	sky_mat.set_shader_parameter("uHasAir", has_air)
	# The sun light and ground shader share one irradiance (starFlux arrives through
	# the camera's exposure).
	var flux := clampf(3.0 * float(U.nz(o.get("starFlux"), 1.0)), 0.0, 12.0)
	_starlight = float(U.nz(o.get("starlight"), 0.0))
	ground_mat.set_shader_parameter("uSunI", flux)
	ground_mat.set_shader_parameter("uTemp", maxf(float(env.get("teq", 255.0)), 30.0))
	# Skylight only exists where there is air to scatter in.
	ground_mat.set_shader_parameter("uSkyI", 0.42 * exp(-h / maxf(sh * 2.0, 1.0)) if atm != null else 0.03)
	# Ground fades out entirely once the orrery's planet takes over.
	ground.visible = h < 4.0e5
	# ...and the sky with it: the limb is the dome's (sky_dome.gdshader), and
	# it is most of what an ascent through 100–400 km looks like.
	sky.visible = atm != null and h < 4.0e5

	# Sun direction expressed in the local frame: its component along the local
	# up is what decides day, night and the colour of both.
	var up: DVec3 = DQuat.nrm((o.upWorld as DVec3).clone())
	var east := DQuat.nrm(DVec3.new().cross_vectors(up, o.northWorld))
	var north := DQuat.nrm(DVec3.new().cross_vectors(east, up))
	_set_maria(o.get("maria", []), east, up, north)
	_set_dunes(o.get("dunes"), east, up, north, o.get("anchorWorld"))
	ground_mat.set_shader_parameter("uGeoReady", 0.0)
	var pad = o.get("padWorld")
	# The planet-fixed point the ground's detail is laid out about: the pad
	# when there is one, else wherever the flight began (spaceflight.gd).
	var anchor = pad if pad != null else o.get("anchorWorld")
	if anchor != null:
		ground_mat.set_shader_parameter("uAnchor", Vector2((anchor as DVec3).dot(east), (anchor as DVec3).dot(north)))
	ground_mat.set_shader_parameter("uHasPad", 1.0 if pad != null else 0.0)
	var map_site = o.get("mapSite")
	if env.name == "Earth" and pad != null and map_site != null:
		if not _earth_requested:
			_earth_requested = true
			PlanetMaps.load_planet_map("Earth", func(m: Dictionary) -> void:
				_earth_color = m.color
				_earth_land = m.mask)
		if _earth_color != null and _earth_land != null:
			# Every frame: a dry world's flight puts its own map in the same material (_dry_map).
			ground_mat.set_shader_parameter("uEarthColor", _earth_color)
			ground_mat.set_shader_parameter("uEarthLand", _earth_land)
			ground_mat.set_shader_parameter("uDryMap", 0.0)
			var site_up := DQuat.nrm((pad as DVec3).clone())
			var pole := DVec3.new(0.0, -1.0, 0.0)
			var site_north := DQuat.nrm(pole.clone().add_scaled_in(site_up, -pole.dot(site_up)))
			var site_east := DQuat.nrm(site_north.cross(site_up))
			var lat: float = float(map_site.lat) * PI / 180.0
			var lon: float = float(map_site.lon) * PI / 180.0
			var geo_up := DVec3.new(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))
			var geo_north := DVec3.new(-sin(lat) * cos(lon), cos(lat), -sin(lat) * sin(lon))
			var geo_east := DVec3.new(-sin(lon), 0.0, cos(lon))
			var to_geo := func(v: DVec3) -> Vector3:
				return geo_east.scaled(v.dot(site_east)).add_scaled_in(geo_up, v.dot(site_up)) \
					.add_scaled_in(geo_north, v.dot(site_north)).to_v3()
			var gx: Vector3 = to_geo.call(east)
			var gy: Vector3 = to_geo.call(up)
			var gz: Vector3 = to_geo.call(north)
			# Matrix3.set() is row-major: its COLUMNS are gx, gy, gz.
			ground_mat.set_shader_parameter("uGeoFrame", Basis(gx, gy, gz))
			_hold_planet_map(env.body, site_up.to_v3(), lat, lon, o.get("frame", Basis()))
			ground_mat.set_shader_parameter("uPadLocal", Vector2((pad as DVec3).dot(east), (pad as DVec3).dot(north)))
			ground_mat.set_shader_parameter("uMapScale", 1.0)
			ground_mat.set_shader_parameter("uGeoReady", 1.0)
	elif env.name != "Earth" and o.get("geoTheta") != null and PlanetMaps.has_map(str(env.name)) \
			and int(PlanetMaps.SOURCES[str(env.name)].kind) == 2:
		_dry_map(str(env.name), float(o.geoTheta), east, up, north)
	var sw: DVec3 = o.sunDirWorld
	var sun_l := Vector3(sw.dot(east), sw.dot(up), sw.dot(north)).normalized()
	if haze_w > 0.0:
		# What diffuses down through it is the ground's skylight: π times the radiance sky_dome.gdshader's
		# deep_haze draws, at the sky's flux (a third of the ground's) and gain.
		var td := haze_diffuse(atm, h, maxf(sun_l.y, 0.0))
		var diffuse := flux / 3.0 * SkyMS.GAIN * maxf(sun_l.y, 0.0) * (td.x + td.y + td.z) / 3.0
		ground_mat.set_shader_parameter("uSkyI", maxf(float(ground_mat.get_shader_parameter("uSkyI")), diffuse))
		# And the craft's: the haze's own colour, all round.
		var hz := _v3(int(atm.haze))
		_haze_fill = hz / maxf(maxf(hz.x, hz.y), maxf(hz.z, 1e-3)) * diffuse * haze_w
	else:
		_haze_fill = Vector3.ZERO
	_night_emission(env, pad, map_site, east, up, north, sun_l, float(U.nz(o.get("kp"), 2.0)))
	_upper_sky(o, env, up, east, north)
	pipe.postfx.flight_exposure = 1.10 if env.name == "Earth" and sun_l.y > 0.10 else 1.0
	var sun_vis := _update_sun(o, env, atm, h, sun_l)
	# The light takes the star's colour, relative to the Sun's.
	sun_tint = _star_tint(float(U.nz(o.get("sunTeff"), 5772.0)))
	_update_sun2(o, h, R_s, east, up, north)
	_update_clouds(o, env, atm, h, sh, sun_l, east, up, north)
	# A star the vessel orbits, or none at all, has no limb in front of it: the direction to it is
	# straight down, and the disc's own visibility is for the disc.
	var unblocked: bool = o.get("sunUnblocked", false)
	if unblocked: sun_over_limb = 1.0
	_light_local(flux, 1.0 if unblocked else sun_vis, sun_l, h)
	flare.visible = sun_vis > 0.0
	flare_mat.set_shader_parameter("uSunLocal", sun_l)
	flare_mat.set_shader_parameter("uSunRGB", _sun_entering * sun_through)
	ground_mat.set_shader_parameter("uSunDir", sun_l)
	sky_mat.set_shader_parameter("uSunDir", sun_l)
	# A DirectionalLight3D shines along its own −Z; orient that axis toward the surface.
	if sun_l.length_squared() > 0.0:
		var ref := Vector3(0, 0, 1) if absf(sun_l.y) > 0.99 else Vector3.UP
		sun.basis = Basis.looking_at(-sun_l, ref)
	return {"east": east, "north": north, "up": up.clone(), "sun_local": sun_l, "sun_visible": sun_vis,
		"sun_over_limb": sun_over_limb}

## What lights the local scene. Nothing casts a shadow from the planet, so the Sun has to stop at
## the limb here; below it only the fill is left, and that stands for a sunlit planet and sky.
func _light_local(flux: float, sun_vis: float, sun_l: Vector3, h: float) -> void:
	sun.light_energy = flux / PI * sun_through * sun_vis
	var tint := sun_tint.srgb_to_linear()
	# A light's colour is sRGB and these are linear ratios: raw, the red sunset goes neon.
	sun.light_color = Color(tint.r * sun_extinction.x, tint.g * sun_extinction.y, tint.b * sun_extinction.z).linear_to_srgb()
	ground_mat.set_shader_parameter("uSunTint", sun_extinction)
	sky_ambient = smoothstep(SKY_AMBIENT_FROM, SKY_AMBIENT_TO, rad_to_deg(asin(clampf(sun_l.y, -1.0, 1.0)))) * daylight
	# Planetshine: strong in low orbit over a bright planet, gone in deep space, and from the
	# night side. Most of it comes from under the vehicle, so it follows the Sun there.
	var shine := clampf(0.75 * (1.0 - h / 8e5), 0.04, 0.75)
	var day := clampf(planet_day(sun_l.y) + _sun2_day, 0.0, 1.0) * daylight
	_set_ambient(lerpf(minf(night_bounce, shine), shine, day))

## How much of the planet under the vehicle a star at height `y` (sine) lights, 0..1.
static func planet_day(y: float) -> float:
	return smoothstep(-0.2, 0.1, y)

## Turn the orrery's planet so its map has the mapped site (lat, lon, rad) under
## the pad's direction `pad_up` in the parent frame, north on −Y, which `frame`
## turns into orrery axes. Seen from past the ground patch, the vehicle is then over
## the ground it launched from, turning at the real rate.
# A mapped dry world (Mars, the Moon, Io) under any vessel: the patch takes the map's colour, as Earth's does
# under a pad, scaled to the world's albedo as the globe is (PlanetMaps' `scale`), all of it land. The frame
# turns the patch's (east, up, north) into the map's, through the mesh frame at the body's angle `theta`.
var _dry_name := ""
var _dry_color: Texture2D = null
var _dry_land: Texture2D = null

func _dry_map(body_name: String, theta: float, east: DVec3, up: DVec3, north: DVec3) -> void:
	if _dry_name != body_name:
		_dry_name = body_name
		_dry_color = null
		PlanetMaps.load_planet_map(body_name, func(m: Dictionary) -> void:
			if _dry_name == body_name: _dry_color = m.color)
	if _dry_color == null: return
	if _dry_land == null:
		var img := Image.create(1, 1, false, Image.FORMAT_L8)
		img.fill(Color.WHITE)
		_dry_land = ImageTexture.create_from_image(img)
	var to_geo := func(v: DVec3) -> Vector3:
		var m := SurfaceGround.to_mesh(v, theta, DVec3.new())
		return Vector3(m.x, m.y, -m.z)
	ground_mat.set_shader_parameter("uDryMap", 1.0)
	ground_mat.set_shader_parameter("uEarthColor", _dry_color)
	ground_mat.set_shader_parameter("uEarthLand", _dry_land)
	ground_mat.set_shader_parameter("uGeoFrame", Basis(to_geo.call(east), to_geo.call(up), to_geo.call(north)))
	ground_mat.set_shader_parameter("uPadLocal", Vector2(1.0e9, 1.0e9))
	ground_mat.set_shader_parameter("uMapScale", float(PlanetMaps.SOURCES[body_name].scale))
	ground_mat.set_shader_parameter("uGeoReady", 1.0)

func _hold_planet_map(body, pad_up: Vector3, lat: float, lon: float, frame: Basis) -> void:
	if body == null: return
	var viz = (body as Body).viz
	if viz is Bodies.AccretionWrap: viz = viz.inner
	if not viz is RockyVisual.RockyViz: return
	# The surface mesh's map direction (RockyVisual.sphere_geometry): u = φ/2π, with
	# 0° longitude at u = ½, north on +Y.
	var phi := lon + PI
	var o_up := Vector3(-cos(phi) * cos(lat), sin(lat), sin(phi) * cos(lat))
	var frame_of := func(north: Vector3, up: Vector3) -> Basis:
		var e := north.cross(up).normalized()
		return Basis(e, up.cross(e), up)
	var B: Basis = frame * (frame_of.call(Vector3(0.0, -1.0, 0.0), pad_up) as Basis) * (frame_of.call(Vector3.UP, o_up) as Basis).transposed()
	(viz as RockyVisual.RockyViz).hold_surface(B)

## THE CLOUD LAYER, per frame: planet-fixed frame, lighting, and whether this world
## has one. Earth only: Venus's deck is a murk the dome already draws, and Mars's
## cirrus isn't modelled.
func _update_clouds(o: Dictionary, env: Dictionary, atm, h: float, sh: float, sun_l: Vector3,
		east: DVec3, up: DVec3, north: DVec3) -> void:
	var cover := 0.0
	# A site on another world says so; flight's other worlds keep what the dome draws.
	if render_quality != "low" and bool(o.get("cloudsOn", env.name == "Earth")) and atm != null and cloud_shape != null:
		# The world's own global fraction; the climatology spreads it by latitude.
		var spec: Dictionary = env.body.spec if env.get("body") != null else {}
		cover = clampf(float(U.nz(o.get("cloudCover"), U.nz(spec.get("cloudCover"), 0.5))), 0.0, 1.0)
	if cover != _cloud_cover_z[0]:
		_cloud_cover_z = [cover, Terrain.cloud_z_table(cover)]
	# Past a few hundred kilometres the orrery's planet (with its own cloud
	# deck) is the picture; the local layer only exists over the ground patch.
	clouds.visible = cover > 0.0 and h < 4.0e5
	var R := float(U.nz(o.get("surfaceR"), env.radius))
	# local → world has columns (east, up, north); world → planet-fixed undoes the spin
	# about −Y, i.e. a rotation about +Y.
	var fb := Basis(east.to_v3(), up.to_v3(), north.to_v3())
	_to_planet = Basis(Vector3.UP, float(U.nz(o.get("planetSpin"), 0.0))) * fb
	var wind: Vector3 = o.get("cloudWind", Vector3.ZERO)
	# The ITCZ follows the sub-solar latitude at about 0.4 of its swing (±10° over the
	# oceans to the sun's ±23°). North is −Y.
	var sun_w: DVec3 = o.sunDirWorld
	var itcz := 0.4 * asin(clampf(-sun_w.y / maxf(sun_w.length(), 1e-12), -1.0, 1.0))
	# the pad, planet-fixed, for the thinning round it
	var clear_at := Vector3.ZERO
	var clear_r := 0.0
	# A site high on a world's crust keeps its deck above it rather than standing in it.
	var lift := float(o.get("cloudLift", 0.0))
	var pad = o.get("padWorld")
	if pad != null:
		clear_at = _to_planet * Vector3((pad as DVec3).dot(east), R, (pad as DVec3).dot(north))
		clear_r = 9000.0
	for m in [cloud_mat, ground_mat, sun_mat]:
		m.set_shader_parameter("uClearAt", clear_at)
		m.set_shader_parameter("uClearR", clear_r)
		m.set_shader_parameter("uCloudCoverage", cover)
		m.set_shader_parameter("uCloudZ", _cloud_cover_z[1])
		m.set_shader_parameter("uCloudItcz", itcz)
		m.set_shader_parameter("uLocalToPlanet", _to_planet)
		m.set_shader_parameter("uPlanetR", R)
		m.set_shader_parameter("uCloudWind", wind)
		m.set_shader_parameter("uCloudBase", CLOUD_BASE + lift)
		m.set_shader_parameter("uCloudTop", CLOUD_TOP + lift)
		m.set_shader_parameter("uCloudSigma", CLOUD_SIGMA)
	# The vehicle's own sunlight, through the same field (see cloud_field):
	# sampled at the craft, the thing the camera is exposing for.
	var through := 1.0
	if cloud_field != null and cover > 0.0 and h < CLOUD_TOP + 2000.0:
		cloud_field.coverage = cover
		cloud_field.z_global = _cloud_cover_z[1]
		cloud_field.itcz = itcz
		cloud_field.base = CLOUD_BASE + lift; cloud_field.top = CLOUD_TOP + lift
		cloud_field.sigma = CLOUD_SIGMA; cloud_field.radius = R
		cloud_field.wind = wind
		cloud_field.clear_at = clear_at; cloud_field.clear_r = clear_r
		var craft_local := Vector3(0.0, h, 0.0)
		var pp := _to_planet * (craft_local + Vector3(0.0, R, 0.0))
		through = cloud_field.sun_transmittance(pp, (_to_planet * sun_l).normalized())
	sun_through += (through - sun_through) * (1.0 - exp(-float(U.nz(o.get("dt"), 0.016)) / 0.35))
	if not clouds.visible: return
	_cloud_lod(h)
	# The sun as it arrives at the middle of the layer: the same extinction as
	# the disc's (see _update_sun), for the column above 3 km.
	var flux := clampf(3.0 * float(U.nz(o.get("starFlux"), 1.0)), 0.05, 12.0)
	var T := Vector3.ONE
	if atm != null:
		var dens := clampf(float(atm.rho0) / 1.225, 0.0, 6.0)
		T = Vector3(exp(-_tau0.x * dens * exp(-3000.0 / 8500.0) * _airmass),
			exp(-_tau0.y * dens * exp(-3000.0 / 8500.0) * _airmass),
			exp(-_tau0.z * dens * exp(-3000.0 / 8500.0) * _airmass))
	# At full day: the pass applies each sample's own sun height (cloud_daylight).
	var sun_col := Vector3(_sun_rgb.x * T.x, _sun_rgb.y * T.y, _sun_rgb.z * T.z) * flux
	cloud_mat.set_shader_parameter("uSunDir", sun_l)
	cloud_mat.set_shader_parameter("uSunColor", sun_col)
	# MetalFX renders fewer rows than the viewport has; filter against those.
	cloud_mat.set_shader_parameter("uPixAngle",
		2.0 * tan(deg_to_rad(camera.fov * 0.5)) / float(RenderPipeline.render_extent(pipe.local_vp).y))
	# Skylight on the upper faces (the dome's own tint, at the brightness of a
	# clear sky) and the ground's bounce on the lower ones.
	var tint := _v3(int(atm.tint))
	cloud_mat.set_shader_parameter("uSkyTop", tint * 0.55)
	cloud_mat.set_shader_parameter("uSkyNight", tint * 0.01)
	cloud_mat.set_shader_parameter("uSkyBottom", tint * 0.05)
	cloud_mat.set_shader_parameter("uBounce", _v3(int(env.ground)) * flux * 0.30 / PI)
	cloud_mat.set_shader_parameter("uHaze", _v3(int(atm.haze)))
	cloud_mat.set_shader_parameter("uHazeDensity", 2.6e-5 * clampf(float(atm.rho0), 0.02, 4.0))
	cloud_mat.set_shader_parameter("uHazeRho", exp(-h / maxf(sh, 1.0)))
	cloud_mat.set_shader_parameter("uMaxDist", clampf(sqrt(2.0 * R * maxf(h, 3000.0)) * 1.6, 60000.0, 1.2e6))

## THE UPPER-ATMOSPHERE LOD. From above, a pixel is tens of metres across a 3 km slab
## and the fine march resolves nothing on half the frame. From CLOUD_LOD_LO to the
## stratopause, in proportion:
##   · view march to a quarter of its steps (floor 10)
##   · light march to half its samples, with a longer first step (same reach)
##   · no erosion
##   · coverage re-read every 6 km of ray
##   · ground shadows march 3 samples instead of 6
## Below CLOUD_LOD_LO nothing changes.
func _cloud_lod(h: float) -> void:
	var k := smoothstep(CLOUD_LOD_LO, CLOUD_LOD_HI, h)
	var steps := int(round(lerpf(float(_cloud_steps), maxf(10.0, _cloud_steps * 0.25), k)))
	var light := _cloud_light if k < 0.35 else maxi(2, _cloud_light / 2)
	# Keep the light march's reach: 45 m·(2ⁿ − 1) at the quality's own n.
	var reach := 45.0 * (pow(2.0, _cloud_light) - 1.0)
	cloud_mat.set_shader_parameter("uSteps", steps)
	cloud_mat.set_shader_parameter("uLightSteps", light)
	cloud_mat.set_shader_parameter("uLightFirst", reach / (pow(2.0, light) - 1.0))
	cloud_mat.set_shader_parameter("uDetail", _cloud_detail * (1.0 - k))
	cloud_mat.set_shader_parameter("uCovReuse", 6000.0 * k if k > 0.0 else 0.0)
	ground_mat.set_shader_parameter("uShadowSteps", 6 if k < 0.35 else 3)

## Point and filter the sun sprite. Returns the fraction of the disc above the
## horizon, which also decides the daylight exposure. `o.sunAngR` and `o.sunTeff`
## default to the Sun from Earth.
func _update_sun(o: Dictionary, env: Dictionary, atm, h: float, sun_l: Vector3) -> float:
	_sun_l = sun_l
	var R := float(U.nz(o.get("surfaceR"), env.radius))
	var ang_r := float(U.nz(o.get("sunAngR"), 0.00465))
	# The horizon is depressed by acos(R / (R + h)) (5° at 25 km, 20° at 400 km); the
	# planet's occlusion has to be done here.
	var dip := acos(clampf(R / (R + h), -1.0, 1.0))
	var elev := asin(clampf(sun_l.y, -1.0, 1.0))
	var vis := U.smooth(elev, -dip - ang_r, -dip + ang_r)
	sun_disc.visible = vis > 0.0
	sun_mat.set_shader_parameter("uVisible", vis)
	sun_mat.set_shader_parameter("uAngR", ang_r)
	sun_mat.set_shader_parameter("uSunLocal", sun_l)

	sun_mat.set_shader_parameter("uDist", SUN_DIST)
	# Surface brightness is independent of distance (flux and solid angle both
	# go as 1/r²), so the disc's radiance goes only with the star's T⁴.
	var teff := float(U.nz(o.get("sunTeff"), 5772.0))
	var bb := Stellar.blackbody_color(teff)
	var lum := maxf(bb.r * 0.2126 + bb.g * 0.7152 + bb.b * 0.0722, 1e-4)
	sun_mat.set_shader_parameter("uColor", Vector3(bb.r, bb.g, bb.b) / lum)
	sun_mat.set_shader_parameter("uRadiance", 2400.0 * pow(teff / 5772.0, 4.0))
	# EXTINCTION. Sea-level zenith depths at 680 / 550 / 440 nm: Rayleigh
	# 0.042 / 0.097 / 0.235 and aerosol 0.08·(λ/550)^-1.3. The column falls as e^(−h/H);
	# air mass is Kasten & Young (1989), finite at the horizon.
	var tau := Vector3.ZERO
	var m := 1.0
	# The Sun's height over the limb. Past the zenith it comes down again only as a sine: from
	# high up the horizon is far below the local horizontal, and the Sun is never lower for it.
	var over := clampf(elev + dip, -0.02, PI / 2.0)
	var aerosol := 0.0
	_sun_rgb = Vector3(bb.r, bb.g, bb.b) / lum
	_tau0 = Vector3(0.042, 0.097, 0.235) + Vector3(0.061, 0.080, 0.109)
	if atm != null:
		var col := Rocketry.pressure(atm, h) / maxf(Rocketry.pressure(atm, 0.0), 1e-9)
		var dens := clampf(float(atm.rho0) / 1.225, 0.0, 6.0)
		tau = _tau0 * dens * col
		m = 1.0 / (sin(over) + 0.50572 * pow(rad_to_deg(over) + 6.07995, -1.6364))
		aerosol = col * dens * clampf(sqrt(m), 1.0, 6.0)
	# Under a haze like Titan's, its own depth (the sky's coefficients), and the whole of it: the Sun is gone
	# into the diffuse light, as Huygens found it.
	var haze_w := haze_weight(atm, h)
	var deep := Vector3.ZERO
	if haze_w > 0.0:
		deep = haze_depth(atm, h)
		tau = tau.lerp(deep, haze_w)
	# Lifted dust takes the Sun along the whole slant path, blue a little more than red (Mars' dust: Lemmon et
	# al. 2004's 0.88 µm and 0.44 µm depths differ by about a fifth).
	var dust := Vector3(0.9, 1.0, 1.1) * (dust_extra * exp(-h / DUST_LAYER_M) if atm != null else 0.0)
	var seen := tau + dust
	_airmass = m
	sun_mat.set_shader_parameter("uTau", seen)
	sun_mat.set_shader_parameter("uAirMass", m)
	sun_mat.set_shader_parameter("uAureole", aerosol)
	var T := Vector3(exp(-seen.x * m), exp(-seen.y * m), exp(-seen.z * m))
	# Overhead Kasten & Young's fit is a hair under 1.
	var excess := maxf(m - 1.0, 0.0)
	sun_extinction = Vector3(exp(-tau.x * excess), exp(-tau.y * excess), exp(-tau.z * excess))
	if haze_w > 0.0: sun_extinction = sun_extinction.lerp(T, haze_w)
	sun_extinction *= Vector3(exp(-dust.x * m), exp(-dust.y * m), exp(-dust.z * m))
	sun_over_limb = sin(minf(elev + dip, PI / 2.0))
	_sun_entering = _sun_rgb * T * 2400.0 * pow(teff / 5772.0, 4.0) * vis \
		* (ang_r * ang_r) / (0.00465 * 0.00465)
	return vis

static func _star_tint(teff: float) -> Color:
	var base := Color.hex(0xfff4e2ff)
	var bb := Stellar.blackbody_color(teff)
	var ref := Stellar.blackbody_color(5772.0)
	var c := Color(base.r * bb.r / maxf(ref.r, 1e-3), base.g * bb.g / maxf(ref.g, 1e-3), base.b * bb.b / maxf(ref.b, 1e-3))
	var m := maxf(c.r, maxf(c.g, c.b))
	return Color(c.r / m, c.g / m, c.b / m)

## The second sun: its own direction, flux and colour, and set behind the
## planet the same way the first one is (the limb is depressed by the dip),
## unless it is the star the vessel orbits, which is straight down with no limb in front of it.
func _update_sun2(o: Dictionary, h: float, R: float, east: DVec3, up: DVec3, north: DVec3) -> void:
	var w = o.get("sun2World")
	var f := float(U.nz(o.get("sun2Flux"), 0.0))
	_sun2_day = 0.0
	if w == null or f <= 0.0:
		sun2.light_energy = 0.0
		sun2.visible = false
		return
	var d: DVec3 = w
	var l := Vector3(d.dot(east), d.dot(up), d.dot(north)).normalized()
	var vis := 1.0
	if not o.get("sun2Unblocked", false):
		var dip := acos(clampf(R / (R + h), -1.0, 1.0))
		vis = U.smooth(asin(clampf(l.y, -1.0, 1.0)), -dip - 0.01, -dip + 0.01)
	# The fill's share of it: the key star is the brighter, and a faint companion lights little.
	_sun2_day = planet_day(l.y) * minf(f / maxf(float(U.nz(o.get("starFlux"), 1.0)), 1e-9), 1.0)
	sun2.visible = vis > 0.0
	sun2.light_color = _star_tint(float(U.nz(o.get("sun2Teff"), 5772.0)))
	sun2.light_energy = clampf(3.0 * f, 0.0, 12.0) / PI * vis
	var ref := Vector3(0, 0, 1) if absf(l.y) > 0.99 else Vector3.UP
	sun2.basis = Basis.looking_at(-l, ref)

func dispose() -> void:
	if is_instance_valid(root): root.queue_free()

# THE FLIGHT CAMERA
#   CHASE    behind and above; distance follows the vehicle's length
#   ORBIT    a free turntable, for inspection
#   COCKPIT  at the top of the stack, looking along the thrust axis
#   PAD      fixed on the ground, watching it go
# Positions are DVec3 in the local frame; directions Vector3.
class FlightCamera extends RefCounted:
	var state := {
		"mode": "chase", "dist": 1.0, "yaw": 2.2, "pitch": 0.28, "fov": 55.0, "userAimed": false,
		"padPos": DVec3.new(), "hasPad": false,
		"interiorYaw": 0.0, "interiorPitch": 0.0,
	}
	## The camera's pose after update(): position (local frame, DVec3), basis
	## (Godot: −Z forward), near plane.
	var pos := DVec3.new()
	var basis := Basis()
	var near := 0.05

	func set_mode(m: String) -> void:
		state.mode = m

	## The near plane is a fixed fraction of the distance to the subject, since the
	## frustum is float32 and far/near has to stay sane.
	func depth_range(craft_pos: DVec3, L: float) -> void:
		if state.mode == "interior":
			near = 0.01
			return
		var d := pos.distance_to(craft_pos)
		# Half a vehicle-length of headroom, so the camera can be inside the
		# stack (cockpit) without the nose clipping.
		var n := clampf(minf(d, maxf(d - L * 0.6, 0.05)) * 0.02, 0.05, 40.0)
		if absf(n / near - 1.0) > 0.02:
			near = n

	## Camera look-at basis: z = eye − target, x = up × z,
	## y = z × x, with a fixed nudge when up is parallel to the view.
	func look_at(target: DVec3, up: Vector3) -> void:
		var z := target.sub(pos).to_v3() * -1.0
		if z.length_squared() == 0.0: z = Vector3(0, 0, 1)
		z = z.normalized()
		var x := up.cross(z)
		if x.length_squared() == 0.0:
			if absf(up.z) == 1.0: z.x += 0.0001
			else: z.z += 0.0001
			z = z.normalized()
			x = up.cross(z)
		x = x.normalized()
		var y := z.cross(x)
		basis = Basis(x, y, z)

	## @param o {craftPos: DVec3 (local frame, m), craftBasis: Basis,
	##   length, up: Vector3, dt, sunLocal: Vector3}
	func update(o: Dictionary) -> void:
		place(o)
		depth_range(o.craftPos, maxf(float(o.length), 3.0))

	func place(o: Dictionary) -> void:
		var craft_pos: DVec3 = o.craftPos
		var cq: Basis = o.craftBasis
		var up: Vector3 = o.up
		var L := maxf(float(o.length), 3.0)
		var dt := float(o.dt)
		if state.mode == "interior" and not o.get("interior", {}).is_empty():
			var spec: Dictionary = o.interior
			var eye: Array = spec.eye
			var fw: Array = spec.forward
			var cabin_up: Array = spec.get("up", [0.0, 1.0, 0.0])
			var local_up := Vector3(cabin_up[0], cabin_up[1], cabin_up[2]).normalized()
			var local_forward := Vector3(fw[0], fw[1], fw[2]).normalized()
			pos.copy_from(craft_pos).add_in(DVec3.from_v3(cq * Vector3(eye[0], eye[1], eye[2])))
			var pitch_axis := local_up.cross(local_forward).normalized()
			var aim := Basis(local_up, float(state.interiorYaw)) * Basis(pitch_axis, float(state.interiorPitch))
			var forward := cq * aim * local_forward
			look_at(pos.clone().add_in(DVec3.from_v3(forward)), cq * local_up)
			return
		if state.mode == "pad" and state.hasPad:
			pos.copy_from(state.padPos)
			# Aim at the middle of the stack, not its origin (the engine bells).
			look_at(craft_pos.clone().add_in(DVec3.from_v3(up * (L * 0.45))), up)
			return
		if state.mode == "cockpit":
			var u := cq * Vector3(0, 1, 0)
			pos.copy_from(craft_pos).add_in(DVec3.from_v3(u * (L * 0.52)))
			look_at(pos.clone().add_in(DVec3.from_v3(u * L)), up)
			return
		# chase / orbit share a turntable; chase keeps the vehicle's own up.
		var d: float = state.dist * L
		# Basis from the vehicle's own axis, so the camera rolls with it in chase
		# mode and stays world-locked in orbit mode.
		var uu: Vector3 = (cq * Vector3(0, 1, 0)) if state.mode == "chase" else up
		uu = uu.normalized()
		var ref := Vector3(1, 0, 0) if absf(uu.y) > 0.95 else Vector3(0, 1, 0)
		var right := uu.cross(ref).normalized()
		var fwd := right.cross(uu).normalized()
		# Until the viewer takes over, ease round to the sunlit side.
		var sun_l = o.get("sunLocal")
		if sun_l != null and not state.userAimed:
			var want := atan2((sun_l as Vector3).dot(fwd), (sun_l as Vector3).dot(right))
			var e: float = want - state.yaw
			e = atan2(sin(e), cos(e))      # shortest way round
			state.yaw += e * (1.0 - exp(-maxf(dt, 0.0) * 1.2))
		var cy2 := cos(state.yaw); var sy2 := sin(state.yaw)
		var cp2 := cos(state.pitch); var sp2 := sin(state.pitch)
		var off := right * (d * cp2 * cy2) + fwd * (d * cp2 * sy2) + uu * (d * sp2)
		pos.copy_from(craft_pos).add_in(DVec3.from_v3(off))
		look_at(craft_pos, uu)

static func create_flight_camera() -> FlightCamera:
	return FlightCamera.new()
