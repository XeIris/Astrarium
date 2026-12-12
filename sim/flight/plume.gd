class_name Plume
extends RefCounted

# Pressure-dependent plume shape and propellant-dependent colour.
# The local pass has no temperature channel: emitters add RGB with zero coverage,
# smoke covers with blend_mix. Transparent order comes from LocalView.ORDER.

const ORDER_SMOKE := 10
const ORDER_FLAME := 20

# Flame temperature and appearance per propellant. Chamber temperatures are the
# real ones; what is drawn is the plume, which is cooler. `water` is the exhaust's
# water by mass relative to kerosene's (≈30 %): hydrogen's is nearly all water,
# methane's about half, a solid's mostly alumina and HCl.
const PROPELLANT := {
	"kerolox":    { "T": 3400.0, "water": 0.30, "core": [1.00, 0.72, 0.34], "edge": [1.00, 0.36, 0.08], "soot": 0.85, "glow": 1.0 },
	"hydrolox":   { "T": 3200.0, "water": 1.00, "core": [0.72, 0.80, 1.00], "edge": [0.42, 0.36, 0.95], "soot": 0.06, "glow": 0.34 },
	"methalox":   { "T": 3500.0, "water": 0.45, "core": [0.62, 0.80, 1.00], "edge": [1.00, 0.55, 0.22], "soot": 0.30, "glow": 0.75 },
	"solid":      { "T": 3000.0, "water": 0.10, "core": [1.00, 0.90, 0.70], "edge": [1.00, 0.55, 0.20], "soot": 1.00, "glow": 1.35 },
	"hypergolic": { "T": 3050.0, "water": 0.35, "core": [1.00, 0.94, 0.72], "edge": [0.95, 0.72, 0.35], "soot": 0.18, "glow": 0.55 },
	# Hydrazine decomposed over a catalyst, not burnt: ammonia, nitrogen and hydrogen at about 1,000 K. The descent
	# stage's own camera saw no flame at all over Jezero, only the dust it raised.
	"monoprop":   { "T": 1100.0, "water": 0.0, "core": [1.00, 0.86, 0.66], "edge": [0.80, 0.60, 0.40], "soot": 0.0, "glow": 0.08 },
	# Not thermal at all: a beam of ions recombining, so it gets a low nominal
	# temperature and is dominated by line emission rather than a continuum.
	"ion":        { "T": 1200.0, "water": 0.0, "core": [0.55, 0.62, 1.00], "edge": [0.40, 0.20, 0.95], "soot": 0.0, "glow": 0.25, "beam": true },
	# The spin drive radiates at 25.98 µm; what's drawn is its faint visible tail.
	"spin":       { "T": 1500.0, "water": 0.0, "core": [1.00, 0.30, 0.18], "edge": [0.55, 0.06, 0.04], "soot": 0.0, "glow": 0.45, "beam": true },
}

# Emission per unit path in HDR, integrated along the ray by plume.gdshader:
#   kerolox     soot-luminous yellow-white core, orange afterburning layer, red
#               and brown-black smoke
#   hydrolox    nearly invisible in daylight: shock cells and a faint OH violet
#   methalox    blue CH/C₂ core, pink-orange fringe, little soot
#   solid       white-yellow alumina torch inside its own white cloud
#   hypergolic  pale peach, near-invisible in vacuum
#   ion         collimated xenon: dim, blue, steady
#   spin        a deep red haze on the axis (the drive is far infrared)
const LOOK := {
	"kerolox":    {"core": [1.40, 1.09, 0.63], "shock": [1.0, 0.92, 0.75], "mix": [1.0, 0.42, 0.10],
		"tail": [0.55, 0.14, 0.03], "smoke": [0.030, 0.024, 0.018], "afterburn": 1.0, "soot": 0.55,
		"coreLen": 4.0, "diamonds": 0.8, "machDisk": 0.15, "bright": 3.2},
	"hydrolox":   {"core": [0.16, 0.20, 0.36], "shock": [1.25, 1.05, 0.85], "mix": [0.09, 0.055, 0.12],
		"tail": [0.025, 0.015, 0.04], "smoke": [0.0, 0.0, 0.0], "afterburn": 0.4, "soot": 0.0,
		"coreLen": 5.0, "diamonds": 1.2, "machDisk": 0.8, "bright": 1.4},
	"methalox":   {"core": [0.40, 0.62, 1.00], "shock": [0.95, 1.0, 1.1], "mix": [1.0, 0.46, 0.26],
		"tail": [0.45, 0.13, 0.06], "smoke": [0.004, 0.004, 0.004], "afterburn": 0.9, "soot": 0.06,
		"coreLen": 4.5, "diamonds": 1.2, "machDisk": 0.35, "bright": 2.4},
	"solid":      {"core": [3.0, 2.8, 2.4], "shock": [1.0, 0.95, 0.85], "mix": [2.0, 1.44, 0.76],
		"tail": [1.2, 0.66, 0.26], "smoke": [0.60, 0.58, 0.55], "afterburn": 1.4, "soot": 0.85,
		"coreLen": 3.0, "diamonds": 0.35, "machDisk": 0.0, "bright": 2.6},
	"hypergolic": {"core": [0.60, 0.49, 0.37], "shock": [0.6, 0.54, 0.48], "mix": [0.35, 0.19, 0.12],
		"tail": [0.12, 0.045, 0.022], "smoke": [0.0, 0.0, 0.0], "afterburn": 0.35, "soot": 0.0,
		"coreLen": 4.0, "diamonds": 0.6, "machDisk": 0.2, "bright": 1.4},
	"monoprop":   {"core": [0.10, 0.08, 0.06], "shock": [0.08, 0.07, 0.06], "mix": [0.03, 0.025, 0.02],
		"tail": [0.01, 0.008, 0.006], "smoke": [0.0, 0.0, 0.0], "afterburn": 0.0, "soot": 0.0,
		"coreLen": 3.0, "diamonds": 0.0, "machDisk": 0.0, "bright": 0.25},
	"ion":        {"core": [0.21, 0.30, 0.60], "shock": [0, 0, 0], "mix": [0, 0, 0], "tail": [0, 0, 0],
		"smoke": [0, 0, 0], "afterburn": 0.0, "soot": 0.0, "coreLen": 99.0, "diamonds": 0.0,
		"machDisk": 0.0, "bright": 1.0, "beam": true},
	"spin":       {"core": [0.55, 0.10, 0.05], "shock": [0, 0, 0], "mix": [0, 0, 0], "tail": [0, 0, 0],
		"smoke": [0, 0, 0], "afterburn": 0.0, "soot": 0.0, "coreLen": 99.0, "diamonds": 0.0,
		"machDisk": 0.0, "bright": 1.0, "beam": true},
}

# Per-engine look. Published exit pressure and Mach against ambient give the
# pressure ratio the shape comes from: a Merlin (p_e ≈ 0.6 atm) shows soft diamonds
# at the pad, an RS-25 (≈ 0.16 atm) hangs a white Mach disk under each bell.
#   F-1   gas-generator exhaust film-cools the extension: a dark fuel-rich sleeve
#         that ignites raggedly downstream (`film`)
#   RSRM  alumina: white soot (LOOK.solid)
const ENGINE_LOOK := {
	"F-1": {"pe": 41000.0, "mach": 3.2, "film": 1.0, "soot": 0.95, "diamonds": 0.45, "coreLen": 3.0},
	"J-2": {"pe": 3000.0, "mach": 4.4},
	"Merlin 1D": {"pe": 60000.0, "mach": 3.5, "soot": 0.6},
	"Merlin 1D Vacuum": {"pe": 1000.0, "mach": 4.6, "soot": 0.12, "brightK": 0.7},
	"RS-25 (SSME)": {"pe": 16000.0, "mach": 4.4, "machDisk": 1.2, "diamonds": 1.4},
	"RSRM solid booster": {"pe": 62000.0, "mach": 3.0},
	"Raptor 3": {"pe": 70000.0, "mach": 3.6},
	"Raptor 3 Vacuum": {"pe": 800.0, "mach": 4.8, "brightK": 0.8},
	"LM Descent Engine": {"pe": 1500.0, "mach": 4.2},
	"LM Ascent Engine": {"pe": 1500.0, "mach": 4.0},
	"Service Propulsion System": {"pe": 900.0, "mach": 4.6},
	"Mars Descent Engine (MLE)": {"pe": 5000.0, "mach": 3.8},
	"Draco RCS": {"pe": 1000.0, "mach": 4.0},
}

## Local light level relative to full sun at Earth (set by spaceflight.gd); smoke is
## only as bright as the light on it.
static var daylight := 1.0
## Dynamic pressure of the air the vehicle is flying through, Pa (spaceflight.gd).
static var freestream_q := 0.0
## The vehicle's speed through the air, m/s (spaceflight.gd): it sets how much exhaust
## each metre of trail holds.
static var airspeed := 0.0
## Optical depth of a trail holding 1 kg/m of fully smoky exhaust across a 1 m radius
## (docs/physics/plumes.md#flame-then-smoke).
const SMOKE_K := 2.0
## Relative humidity of the air the vehicle is in, 0..1: whether the expansion round
## it condenses a vapour cone (Plume.VapourCone).
static var humidity := 0.6
## Raymarch steps scale with the rendering preset (1 at High).
static var detail := 1.0
## The exhaust smoke's reflectance: grey soot from kerosene, white alumina from a
## solid, near-white condensation from hydrogen.
static func smoke_grey(prop: Dictionary) -> float:
	if prop == PROPELLANT.solid: return 0.72
	return lerpf(0.72, 0.42, clampf(float(prop.soot), 0.0, 1.0))

## Smoke drawn as raymarched volumes (High and Ultra) rather than unmarched puffs of
## the trail's medium (smoke_puff.gdshader), and the march it takes: [steps, light steps].
static var smoke_volume := false
static var smoke_steps := [5, 0]
## Pad-cloud puffs a second at full power (fewer on High, where overdraw is the cost).
static var smoke_rate := 26.0
## Toward the sun in the local frame, and the deflected exhaust's glow 0..1
## (spaceflight.gd), for the volume smoke.
static var sun_local := Vector3.UP
static var fire_level := 0.0
## The light on exhaust smoke (smoke_column.gdshaderinc, smoke_volume.gdshader), set
## by spaceflight.gd each frame: the sun's, the sky's from above and the ground's from
## below, in HDR.
static var light_sun := Vector3.ONE
static var light_sky := Vector3(0.22, 0.28, 0.39)
static var light_ground := Vector3(0.1, 0.09, 0.07)
## The trail's march: [steps, light steps], and the finer noise octave.
static var trail_steps := [10, 0]
static var trail_fine := false

## The smoke's noise: tiling Perlin with about four features a tile, as
## smoke_column.gdshaderinc's smoke_noise assumes. Built once, on a worker thread.
static var _smoke_noise: NoiseTexture3D = null
static func smoke_noise() -> NoiseTexture3D:
	if _smoke_noise == null:
		_smoke_noise = LocalView._noise3d(64, 1187, FastNoiseLite.TYPE_PERLIN, 1.0 / 16.0, 3, false)
	return _smoke_noise

## 64³ repeating R8 lattice noise for plume.gdshader's Hermite trilinear value noise.
static var _plume_noise: ImageTexture3D = null
static func plume_noise() -> ImageTexture3D:
	if _plume_noise == null:
		const N := 64
		var rng := RandomNumberGenerator.new()
		rng.seed = 314159
		var imgs: Array[Image] = []
		imgs.resize(N)
		var slice := PackedByteArray()
		slice.resize(N * N)
		for z in N:
			for i in N * N:
				slice[i] = rng.randi() & 0xff
			imgs[z] = Image.create_from_data(N, N, false, Image.FORMAT_R8, slice)
		_plume_noise = ImageTexture3D.new()
		_plume_noise.create(Image.FORMAT_R8, N, N, N, false, imgs)
	return _plume_noise

static func apply_smoke_light(m: ShaderMaterial) -> void:
	m.set_shader_parameter("uSmokeNoise", smoke_noise())
	m.set_shader_parameter("uSunDir", sun_local)
	m.set_shader_parameter("uSun", light_sun)
	m.set_shader_parameter("uSky", light_sky)
	m.set_shader_parameter("uGround", light_ground)

static var _sh := {}
static func shader(name: String) -> Shader:
	if not _sh.has(name):
		_sh[name] = load("res://shaders/flight/%s.gdshader" % name)
	return _sh[name]

static func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

static func _prop(name) -> Dictionary:
	return PROPELLANT.get(name, PROPELLANT.kerolox) if name != null else PROPELLANT.kerolox

## A closed unit cylinder, y from −1 to 0: the plume's bounding volume. Only back
## faces are drawn, so it covers every reachable pixel, inside or out.
static var _box: ArrayMesh = null
static func _box_mesh() -> ArrayMesh:
	if _box != null: return _box
	var g := CraftModel.Geo.new()
	var n := 24
	for ring in 2:
		var y := -float(ring)
		for i in n:
			var th := float(i) / n * TAU
			g.pos.append(Vector3(cos(th), y, sin(th))); g.nrm.append(Vector3(cos(th), 0.0, sin(th)))
	for i in n:
		var a := i; var b2 := (i + 1) % n; var c := n + i; var d := n + (i + 1) % n
		# Outward-facing; the shader culls front faces, so the far wall is drawn.
		g.idx.append_array([a, b2, c, b2, d, c])
	# caps
	var top := g.pos.size(); g.pos.append(Vector3(0, 0, 0)); g.nrm.append(Vector3.UP)
	var bot := g.pos.size(); g.pos.append(Vector3(0, -1, 0)); g.nrm.append(Vector3.DOWN)
	for i in n:
		g.idx.append_array([top, (i + 1) % n, i])
		g.idx.append_array([bot, n + i, n + (i + 1) % n])
	_box = CraftModel._to_mesh(g, null)
	return _box

static var _quad: QuadMesh = null
static func quad() -> QuadMesh:
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2(1, 1)
	return _quad

static var _sprite_mats := {}
## One material per (blend, kind): every sprite shares it and carries its own
## colour, opacity and rotation (sprite.gdshaderinc).
static func sprite_material(additive: bool, kind: int, priority: int) -> ShaderMaterial:
	var k := "%s:%d:%d" % [additive, kind, priority]
	if not _sprite_mats.has(k):
		var m := ShaderMaterial.new()
		m.shader = shader("sprite_add" if additive else "sprite_mix")
		m.set_shader_parameter("uKind", kind)
		if kind == 2: m.set_shader_parameter("uMap", smoke_texture())
		m.render_priority = priority
		_sprite_mats[k] = m
	return _sprite_mats[k]

## A lone sprite: a quad MeshInstance3D whose instance uniforms are its tint,
## opacity and rotation. Godot merges consecutive ones into one draw.
static func make_sprite(mat: ShaderMaterial) -> MeshInstance3D:
	var s := MeshInstance3D.new()
	s.mesh = quad()
	s.material_override = mat
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The quad turns to face the camera in the vertex shader, so its own AABB
	# (a flat square in XY) is not where it draws; the margin covers the turn.
	s.extra_cull_margin = 1.0
	s.set_instance_shader_parameter("opacity", 0.0)
	return s

## A set of sprites drawn in one call, in instance order. Instance colour is
## (tint, opacity) and custom.x the rotation (sprite.gdshaderinc).
class Sprites extends RefCounted:
	var node := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	## 20 floats per instance: a 3×4 transform, the colour, the custom data.
	var buf := PackedFloat32Array()

	func _init(mat: ShaderMaterial, count: int) -> void:
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = Plume.quad()
		mm.instance_count = count
		mm.visible_instance_count = 0
		node.visible = false
		buf.resize(count * 20)
		node.multimesh = mm
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The quad turns to face the camera in the vertex shader, so its own AABB
		# (a flat square in XY) is not where it draws; the margin covers the turn.
		node.extra_cull_margin = 1.0

	## Instance i: a sprite of size `s` at `p`. `extra` fills custom.yzw (the volume
	## smoke's sun transmittance, fire light and seed).
	func put(i: int, p: Vector3, s: float, tint: Color, opacity: float, rot: float, extra := Vector3.ZERO) -> void:
		var o := i * 20
		buf[o] = s; buf[o + 1] = 0.0; buf[o + 2] = 0.0; buf[o + 3] = p.x
		buf[o + 4] = 0.0; buf[o + 5] = s; buf[o + 6] = 0.0; buf[o + 7] = p.y
		buf[o + 8] = 0.0; buf[o + 9] = 0.0; buf[o + 10] = s; buf[o + 11] = p.z
		buf[o + 12] = tint.r; buf[o + 13] = tint.g; buf[o + 14] = tint.b; buf[o + 15] = opacity
		buf[o + 16] = rot; buf[o + 17] = extra.x; buf[o + 18] = extra.y; buf[o + 19] = extra.z

	## Draw the first n instances as put().
	func commit(n: int) -> void:
		mm.buffer = buf
		mm.visible_instance_count = n
		# an empty MultiMesh still costs a draw call
		node.visible = n > 0

# ONE ENGINE'S PLUME
class PlumeFx extends RefCounted:
	var mesh: Node3D               # the group hung on the gimbal pivot
	var jet: MeshInstance3D
	var glow: MeshInstance3D
	var material: ShaderMaterial
	var propellant: Dictionary
	var look: Dictionary
	## The jet's built length, reported (the pad flame goes out on it).
	var reach: float
	var exit_d: float
	var pe := 50000.0              # exit pressure, Pa
	var stage_key := ""
	var engine = null
	var beam := false
	## The flame's light on its surroundings — the vehicle's base, the deck,
	## the smoke — one per stage, on the plume that leads it. Null on the rest.
	var light: OmniLight3D = null
	var light_scale := 1.0
	## Vacuum thrust this plume carries at full throttle, N (a merged far field: all of it).
	var thrust := 0.0
	## Vacuum specific impulse, s: with the thrust, the mass the exhaust carries.
	var isp := 300.0
	var steps := 26
	## One engine of a merged cluster: the far field balloons for all of them.
	var near := false
	var temp_code := 0.32
	## Last update's box length, m.
	var last_len := 0.0
	## The column at the box's end, where the trail is laid: its radius scale
	## (smoke_column.gdshaderinc, m) and line density, τ·m (0 for a clean or near-field
	## plume).
	var trail_a := 0.0
	var trail_k := 0.0
	## The column from where it grows out of the flame to the box's end, which the trail
	## draws as its live end: fraction of the box length, radius scale (m), line density.
	var column_fx := PackedFloat64Array()
	var column_a := PackedFloat64Array()
	var column_k := PackedFloat64Array()

	## @param throttle 0..1 @param pa ambient pressure, Pa @param p0 reference (sea level)
	func update(throttle: float, pa: float, time: float, _p0: float = 101325.0) -> void:
		var on := throttle > 0.001
		mesh.visible = on
		if light != null: light.visible = on
		if not on:
			trail_k = 0.0
			return
		var pr := pe / maxf(pa, 1e-3)
		# Away from the pad the plume expands until its pressure meets what pushes on it,
		# the ambient air plus the freestream's dynamic pressure (docs/physics/plumes.md).
		var push := pa + Plume.freestream_q
		var r_eq := sqrt(thrust * throttle / (PI * 2.5 * maxf(push, 1.0))) if thrust > 0.0 else 0.0
		var balloon := maxf(r_eq / (exit_d * 0.5), 1.0)
		var swell := U.smooth(balloon, 2.5, 6.0)
		var hi := 0.0 if (beam or near) else swell
		# Shock heating where the freestream meets the boundary; none in vacuum.
		var shell_k := sqrt(clampf(push / 4000.0, 0.0, 1.0))
		material.set_shader_parameter("uBalloon", balloon)
		material.set_shader_parameter("uHi", hi)
		material.set_shader_parameter("uShellK", shell_k)
		material.set_shader_parameter("uSteps", int(roundf(steps * (1.0 + hi * 0.6) * Plume.detail)))
		material.set_shader_parameter("uThrottle", throttle)
		material.set_shader_parameter("uPR", pr)
		material.set_shader_parameter("uTime", time)
		var sm: Vector3 = Plume._v3(look.smoke) * Plume.daylight
		material.set_shader_parameter("uSmoke", sm)
		# The bounding cylinder follows the jet: a pencil at the pad, a wide bell in vacuum,
		# shorter when throttled. Its radius is the shader's jet_radius at the far end.
		var under := clampf(log(maxf(pr, 1.0)) / log(300.0), 0.0, 1.0)
		var re := exit_d * 0.5
		var L := reach * (1.0 + 1.3 * under) * (0.55 + 0.45 * throttle)
		if beam: L = reach
		# In air the afterburning burns out within about a vehicle length and the rest
		# is smoke.
		var air := clampf(pow(pa / 101325.0, 0.25), 0.0, 1.0) if not beam else 0.0
		var flame_len := exit_d * (8.0 + 30.0 * under)
		# The smoke is the exhaust laid along the path: mass flow over airspeed, kg/m,
		# times how smoky it is. Soot, plus the exhaust's own water: it condenses in
		# the humid lower air and freezes to ice above the tropopause (−55 °C), which
		# is why a trail stays bright to separation. Spread over the column's width it
		# hides τ ≈ SMOKE_K·line/radius.
		var cold := 1.0 - smoothstep(12000.0, 26000.0, pa)
		var water := float(propellant.get("water", 0.3)) / 0.3
		var smoky := 0.0 if (near or beam) else float(propellant.soot) + water * (0.3 * air + 0.7 * cold)
		var mdot := thrust * throttle / (maxf(isp, 1.0) * 9.80665)
		var line := Plume.SMOKE_K * smoky * mdot / maxf(Plume.airspeed, 60.0)
		var col_r := maxf(re * _rj(flame_len * 2.2 / exit_d, under, balloon) * 1.5, r_eq * 0.62 * hi)
		# The box carries the column past the flame, fading out with it rather than
		# switching off, so the length never jumps.
		var column := clampf(line / maxf(col_r, 0.1) / 0.08, 0.0, 1.0)
		L = maxf(L, flame_len * (1.0 + 1.2 * column))
		# The ballooned plume: widest a little downstream, trailing several widths.
		L = maxf(L, r_eq * 6.5 * hi)
		var lx := L / exit_d
		var rj := _rj(lx, under, balloon)
		if beam: rj = 1.0 + 0.03 * lx
		var R := maxf(re * rj * 1.9, r_eq * 1.45 * hi)
		var F := clampf(flame_len / L, 0.2, 1.0)
		material.set_shader_parameter("uFlame", F)
		material.set_shader_parameter("uTrailK", line)
		material.set_shader_parameter("uBox", Vector3(R, L, R))
		last_len = L
		# Denser where the column grows in, then on to the box's end.
		var fxs := [0.35 * F, 0.5 * F, 0.65 * F, 0.8 * F, 0.95 * F]
		for k in 3: fxs.append(lerpf(0.95 * F, 1.0, float(k + 1) / 3.0))
		column_fx.resize(fxs.size()); column_a.resize(fxs.size()); column_k.resize(fxs.size())
		for k in fxs.size():
			var c := _column(fxs[k], L, F, under, balloon, hi)
			column_fx[k] = fxs[k]; column_a[k] = c.x; column_k[k] = line * c.y
		trail_a = column_a[-1]
		trail_k = column_k[-1]
		jet.custom_aabb = AABB(Vector3(-R * 1.1, -L * 1.05, -R * 1.1), Vector3(R * 2.2, L * 1.05 + 1.0, R * 2.2))
		# Exit glow a little inside the exit plane, growing with the plume.
		if glow != null:
			glow.position.y = -exit_d * 0.08
			var s := exit_d * (1.6 + 2.4 * under) * (0.6 + 0.4 * throttle) * (0.35 if beam else 1.0)
			glow.scale = Vector3(s, s, s)
			# Inside a ballooned plume the exit is a source seen through its own fire.
			# A cluster's single engines swell too, though their far field is drawn merged.
			glow.set_instance_shader_parameter("opacity", (0.18 if beam else 0.75) * float(propellant.glow) * (0.45 + 0.55 * throttle) * (1.0 - 0.6 * (0.0 if beam else swell)))
		if light != null:
			light.light_energy = light_scale * throttle * (0.4 if beam else 1.0)

	## The jet's radius `lx` exit diameters downstream, in exit radii: as jet_radius in
	## plume.gdshader, at its far end.
	static func _rj(lx: float, under: float, balloon: float) -> float:
		var spread := lerpf(1.0 + 0.14 * lx, 1.0 + 0.05 * lx, under)
		return maxf(spread, minf(1.0 + under * 2.6 * pow(lx, 0.62), balloon))

	## The smoke column at `fx` of the box length: (radius scale a, m; share of the line
	## density). The near field's column widens with the jet; the balloon's fills it as it
	## narrows. They are weighted by uHi, and grow in as the flame burns out (the soot in
	## plume.gdshader fades on the near field's ramp).
	func _column(fx: float, L: float, F: float, under: float, balloon: float, hi: float) -> Vector2:
		var re := exit_d * 0.5
		var w_n := (1.0 - hi) * smoothstep(F * 0.35, F * 0.95, fx)
		var a_n := re * _rj(fx * L / exit_d, under, balloon) * (1.0 + 0.9 * smoothstep(F * 0.4, 1.0, fx))
		var w_b := hi * smoothstep(F * 0.55, F, fx)
		# balloon_radius in the shader, at fx·L in equilibrium radii
		var xr := fx * L / (balloon * re)
		var a_b := re * (1.0 + (balloon - 1.0) * (1.0 - exp(-xr * 2.6))) * (1.0 - 0.38 * smoothstep(1.2, 6.5, xr))
		var w := w_n + w_b
		return Vector2((w_n * a_n + w_b * a_b) / w if w > 0.0 else a_n, w)

## One engine's plume, scaled by `exit_d` and driven per frame. `engine` is the
## vehicles.gd entry; `role` is "single", "near" (one engine of a merged cluster) or
## "far" (the merged far field).
static func create_plume(propellant, exit_d: float, length_scale: float = 18.0,
		engine = null, role: String = "single", seed: float = 0.0) -> PlumeFx:
	var P := _prop(propellant)
	var look: Dictionary = (LOOK.get(propellant, LOOK.kerolox) as Dictionary).duplicate()
	var name := str(engine.get("name", "")) if engine is Dictionary else ""
	var over: Dictionary = ENGINE_LOOK.get(name, {})
	for k in over: look[k] = over[k]
	if role == "far":
		# a merged far field is turbulent flow with no nozzle of its own: its
		# shock cells and its core belong to the single jets upstream
		look.diamonds = 0.0; look.machDisk = 0.0; look.film = 0.0; look.coreLen = 0.6
	var beam: bool = look.get("beam", false)
	var L := exit_d * length_scale * (2.4 if beam else 1.0)
	var fx := PlumeFx.new()
	fx.propellant = P
	fx.look = look
	fx.beam = beam
	fx.reach = L
	fx.exit_d = exit_d
	fx.pe = float(look.get("pe", 1000.0 if beam else 50000.0))
	fx.thrust = float(engine.get("thrustVac", 0.0)) if engine is Dictionary else 0.0
	fx.isp = float(engine.get("ispVac", 300.0)) if engine is Dictionary else 300.0
	var m := ShaderMaterial.new()
	m.shader = shader("plume")
	m.set_shader_parameter("uNoise3D", plume_noise())
	m.set_shader_parameter("uRe", exit_d * 0.5)
	m.set_shader_parameter("uMach", float(look.get("mach", 3.6)))
	m.set_shader_parameter("uSeed", seed * 13.7)
	m.set_shader_parameter("uCore", _v3(look.core))
	m.set_shader_parameter("uShock", _v3(look.shock))
	m.set_shader_parameter("uMix", _v3(look.mix))
	m.set_shader_parameter("uTail", _v3(look.tail))
	m.set_shader_parameter("uCoreLen", float(look.coreLen))
	m.set_shader_parameter("uBright", float(look.bright) * float(look.get("brightK", 1.0)))
	m.set_shader_parameter("uDiamonds", float(look.diamonds))
	m.set_shader_parameter("uMachDisk", float(look.machDisk))
	m.set_shader_parameter("uAfterburn", float(look.afterburn))
	m.set_shader_parameter("uSoot", float(look.soot))
	m.set_shader_parameter("uFilm", float(look.get("film", 0.0)))
	m.set_shader_parameter("uBeam", 1.0 if beam else 0.0)
	m.set_shader_parameter("uNear", 1.0 if role == "near" else 0.0)
	m.set_shader_parameter("uFar", 1.0 if role == "far" else 0.0)
	fx.temp_code = clampf(log(maxf(float(P.T), 2.0)) / 25.33, 0.006, 0.984)
	m.set_shader_parameter("uTempCode", fx.temp_code)
	# a cluster's single engines only draw their first few diameters
	fx.steps = 14 if role == "near" else (22 if role == "far" else 26)
	fx.near = role == "near"
	m.set_shader_parameter("uSteps", fx.steps)
	m.render_priority = ORDER_FLAME
	fx.material = m
	var jet := MeshInstance3D.new()
	jet.mesh = _box_mesh()
	jet.material_override = m
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the vertex shader scales the unit box to the jet, up to ~50 exit radii
	# across in vacuum: never cull it on the unit box's own bounds
	jet.custom_aabb = AABB(Vector3(-L * 3.0, -L * 2.5, -L * 3.0), Vector3(L * 6.0, L * 2.6, L * 6.0))
	fx.jet = jet
	if role == "near":
		fx.reach = exit_d * 6.0

	var g := Node3D.new()
	g.name = "plume"
	g.add_child(jet)
	# The nozzle exit is a light source (not for a merged far field).
	if role != "far":
		var glow := make_sprite(sprite_material(true, 0, ORDER_FLAME))
		# color.setRGB(...) — floats, so NOT colour-converted
		glow.set_instance_shader_parameter("tint", Vector3(
			minf(1.0, P.core[0] * 1.1 + 0.25), minf(1.0, P.core[1] * 1.1 + 0.2), minf(1.0, P.core[2] * 1.1 + 0.15)))
		g.add_child(glow)
		fx.glow = glow
	g.visible = false
	# Not structure: what measures a craft's shape skips it (Fall).
	g.set_meta("fx", true)
	fx.mesh = g
	return fx

## The light a plume's flame throws: the mixing layer's colour, a few dozen exit
## diameters of reach.
static func add_flame_light(fx: PlumeFx, scale_d: float) -> void:
	var l := OmniLight3D.new()
	l.name = "flame_light"
	var c: Vector3 = _v3(fx.look.mix) + _v3(fx.look.core) * 0.3
	var mx := maxf(c.x, maxf(c.y, c.z))
	l.light_color = Color(c.x / mx, c.y / mx, c.z / mx) if mx > 0.0 else Color(1, 0.6, 0.3)
	l.omni_range = maxf(scale_d * 22.0, 40.0)
	l.omni_attenuation = 1.6
	l.light_specular = 0.35
	l.shadow_enabled = false
	l.position = Vector3(0.0, -scale_d * 1.5, 0.0)
	fx.light_scale = clampf(scale_d * 1.6, 1.5, 18.0) * float(fx.look.bright) * \
		(0.25 if fx.propellant == PROPELLANT.hydrolox else 1.0)
	l.visible = false
	fx.mesh.add_child(l)
	fx.light = l

# RCS — short, cold, translucent puffs. They matter because they are the only
# visible sign that the vehicle is holding attitude.
class RCSPuffs extends RefCounted:
	var group: Node3D
	var sprites: Plume.Sprites
	var tint := U.lin(0xbfd8ff)
	var pos := PackedVector3Array()
	var dir := PackedVector3Array()
	var life := PackedFloat64Array()
	var size := PackedFloat64Array()
	var next := 0

	## Fire a puff at a local position, in a local direction.
	func fire(p: Vector3, d: Vector3, s: float = 1.0) -> void:
		next = (next + 1) % life.size()
		pos[next] = p + d * (s * 0.6)
		life[next] = 1.0; dir[next] = d; size[next] = s

	func update(dt: float) -> void:
		var n := 0
		for i in life.size():
			if life[i] <= 0.0: continue
			life[i] -= dt * 4.5
			if life[i] <= 0.0: continue
			var k: float = size[i] * (1.0 + (1.0 - life[i]) * 2.2)
			pos[i] += dir[i] * (dt * size[i] * 4.0)
			sprites.put(n, pos[i], k, tint, life[i] * 0.55, 0.0)
			n += 1
		if n > 0 or sprites.mm.visible_instance_count > 0: sprites.commit(n)

static func create_rcs_puffs(count: int = 12) -> RCSPuffs:
	var o := RCSPuffs.new()
	o.group = Node3D.new()
	o.group.name = "rcs"
	o.sprites = Sprites.new(sprite_material(true, 1, ORDER_FLAME), count)
	o.group.add_child(o.sprites.node)
	o.pos.resize(count); o.dir.resize(count); o.life.resize(count); o.size.resize(count)
	o.size.fill(1.0)
	return o

# RE-ENTRY PLASMA: the shock layer on the vehicle's own skin, and the wake it sheds.
# Brightness and colour follow the Sutton–Graves flux, the number that loads the
# shield, spread over the skin by incidence (docs/physics/entry-plasma.md).
## One body the air heats on its own: a stage of the craft, or a piece once it falls.
class EntryUnit extends RefCounted:
	var root: Node3D
	## Diameter, m: sets the layer's standoff, the noise and the wake.
	var size := 1.0
	## The radius the vessel's stagnation flux is computed for, m (Vessel's).
	var nose_r := 1.0
	## The shells, chained by next_pass; the first is every skin mesh's overlay.
	var mats: Array[ShaderMaterial] = []
	var meshes: Array[MeshInstance3D] = []
	## Points on the skin: the mesh each lies on, position and normal in its frame.
	var s_mesh: Array[MeshInstance3D] = []
	var s_pos := PackedVector3Array()
	var s_nrm := PackedVector3Array()
	var sampled := false
	## This frame's stagnation flux, W/m², and the world direction it moves through the air.
	var q := 0.0
	var motion := Vector3.ZERO
	var lit := false
	var wake: MultiMeshInstance3D
	var wake_mat: ShaderMaterial
	var buf := PackedFloat32Array()
	## Newtonian shelter for the layer: per column of the projection along the flow, the
	## most upstream skin depth (root frame), read by the shells; rows e1, e2, m of that
	## projection, root frame.
	var shelter_img: Image
	var shelter: ImageTexture
	var grid_rows := Basis()
	## Where the shock-layer gas leaves the skin (root frame), and the running sum of
	## their weights, to draw from.
	var edge_p := PackedVector3Array()
	var edge_cdf := PackedFloat32Array()
	var edge_t := 0.0
	var st_p := PackedVector3Array()
	var st_age := PackedFloat32Array()
	var st_life := PackedFloat32Array()
	var st_len := PackedFloat32Array()
	var st_w := PackedFloat32Array()
	var st_op := PackedFloat32Array()
	var st_seed := PackedFloat32Array()
	var acc := 0.0

class EntryGlow extends RefCounted:
	## Shells off the skin: standoff as a fraction of the diameter, share of the
	## emission, and 1 where the shell fades toward its own silhouette (the outermost,
	## or its edge would draw a line round the vehicle).
	const LAYERS := [[0.006, 0.5, 0.0], [0.045, 0.32, 0.0], [0.12, 0.18, 1.0]]
	const SAMPLES := 1200
	const STREAKS := 160
	const GRID := 28
	## Seconds between re-finding where the gas leaves; the attitude turns slowly.
	const EDGE_EVERY := 0.1
	## Visible above this stagnation flux, W/m² (with hysteresis).
	const Q_ON := 4400.0
	## A shelter-map column with no skin in it: nothing upstream.
	const NO_SHELTER := -1e6
	var units: Array[EntryUnit] = []
	var _rng := RandomNumberGenerator.new()
	## The layer's spectrum (PlasmaSpectrum.shader_terms) at shock temperature `_shock_T`
	## for stagnation flux `_shock_q`; empty for the imagery ramp.
	var _rgb := PackedVector3Array()
	var _pw := PackedVector2Array()
	var _shock_T := 0.0
	var _shock_q := 1.0

	## The equilibrium layer's emitters, from PlasmaSpectrum, for flux q (W/m²); null
	## state returns to the ramp. A unit at another flux takes T·(q_u/q)^¼.
	func spectrum(st, q: float) -> void:
		_rgb.clear(); _pw.clear()
		_shock_T = 0.0
		if st == null or q <= 0.0: return
		for t: Array in PlasmaSpectrum.shader_terms(st):
			var c: Color = t[0]
			_rgb.append(Vector3(c.r, c.g, c.b)); _pw.append(Vector2(float(t[1]), float(t[2])))
		while _rgb.size() < PlasmaSpectrum.EMITTER_SLOTS:
			_rgb.append(Vector3.ZERO); _pw.append(Vector2.ZERO)
		_shock_T = float(st.T)
		_shock_q = q

	## Heat the body under `root` this frame. Undriven units are dark.
	## @param q W/m² at the stagnation point (Rocketry.heat_flux)
	## @param motion world direction of the body's velocity through the air
	func drive(root: Node3D, q: float, motion: Vector3) -> void:
		for u in units:
			if u.root == root:
				u.q = q
				u.motion = motion.normalized()
				return

	## The body under `root` heats on its own from now on (a piece handed to Fall).
	## Its skin and samples leave whichever unit held them.
	func split(root: Node3D, size: float) -> void:
		for u in units:
			if u.root == root: return
		var n := EntryUnit.new()
		n.root = root
		n.size = maxf(size, 1.0)
		n.nose_r = n.size * 0.25
		var took_any := false
		var all_donors_sampled := true
		for u in units:
			var donated := false
			var keep: Array[MeshInstance3D] = []
			for mi in u.meshes:
				if mi == root or root.is_ancestor_of(mi):
					n.meshes.append(mi)
					donated = true
					if mi.material_overlay == u.mats[0]: mi.material_overlay = null
				else: keep.append(mi)
			u.meshes = keep
			if donated:
				took_any = true
				if not u.sampled: all_donors_sampled = false
			var i := 0
			while i < u.s_mesh.size():
				var mi := u.s_mesh[i]
				if mi == root or root.is_ancestor_of(mi):
					n.s_mesh.append(mi); n.s_pos.append(u.s_pos[i]); n.s_nrm.append(u.s_nrm[i])
					u.s_mesh.remove_at(i); u.s_pos.remove_at(i); u.s_nrm.remove_at(i)
				else: i += 1
			u.edge_t = 0.0
		n.sampled = took_any and all_donors_sampled and not n.s_mesh.is_empty()
		Plume._entry_unit_build(n, false)
		units.append(n)

	## @param time s, for the turbulence
	func update(dt: float, time: float) -> void:
		var i := 0
		while i < units.size():
			var u := units[i]
			if not is_instance_valid(u.root):
				units.remove_at(i)
				continue
			_update_unit(u, dt, time)
			u.q = 0.0
			i += 1

	func _update_unit(u: EntryUnit, dt: float, time: float) -> void:
		var q := u.q
		var on := q > (Q_ON * 0.5 if u.lit else Q_ON) and u.motion != Vector3.ZERO
		if on != u.lit:
			u.lit = on
			for mi in u.meshes:
				if is_instance_valid(mi): mi.material_overlay = u.mats[0] if on else null
		if not on:
			if u.wake.visible:
				u.st_age.fill(1e9)
				u.wake.multimesh.visible_instance_count = 0
				u.wake.visible = false
			return
		# 1 MW/m² is a hard entry; a shallow one is a visible glow and a lunar return is
		# blinding. The shock layer's temperature follows the flux, so it re-images in IR.
		var h := clampf(q / 1.1e6, 0.0, 2.5)
		var T := clampf(1400.0 + q * 0.006, 900.0, 12000.0)
		var origin := u.root.global_position
		var Ts := _shock_T * pow(q / _shock_q, 0.25) if _shock_T > 0.0 else 0.0
		var all: Array = u.mats.duplicate()
		all.append(u.wake_mat)
		for m: ShaderMaterial in all:
			m.set_shader_parameter("uShockT", Ts)
			if Ts > 0.0:
				m.set_shader_parameter("uLineRGB", _rgb)
				m.set_shader_parameter("uLineP", _pw)
		for m in u.mats:
			m.set_shader_parameter("uHeat", h)
			m.set_shader_parameter("uTemp", T)
			m.set_shader_parameter("uTime", time)
			m.set_shader_parameter("uMotion", u.motion)
			m.set_shader_parameter("uOrigin", origin)
		u.wake_mat.set_shader_parameter("uHeat", h)
		u.wake_mat.set_shader_parameter("uTemp", T)
		u.wake_mat.set_shader_parameter("uTime", time)
		var m_loc := (u.root.global_basis.inverse() * u.motion).normalized()
		u.edge_t -= dt
		if u.edge_t <= 0.0:
			u.edge_t = EDGE_EVERY
			_find_edges(u, m_loc)
		var to_grid := u.grid_rows * u.root.global_basis.inverse()
		for m in u.mats: m.set_shader_parameter("uToGrid", to_grid)
		_stream(u, dt, h, m_loc)

	## Where the gas leaves: windward skin samples the air reaches first (in their
	## column of the projection along the flow) and where the surface ends in the
	## direction the gas runs over it: a trailing edge or a heat shield's shoulder, not
	## a leading edge, mid-belly or anything in the body's lee. Weighted by the flux.
	func _find_edges(u: EntryUnit, m: Vector3) -> void:
		if not u.sampled:
			Plume._entry_sample(u)
			u.sampled = true
		u.edge_p.clear(); u.edge_cdf.clear()
		u.shelter_img.fill(Color(NO_SHELTER, 0.0, 0.0))
		var n := u.s_mesh.size()
		if n == 0:
			u.shelter.update(u.shelter_img)
			return
		var e1 := m.cross(Vector3.UP if absf(m.y) < 0.9 else Vector3.RIGHT).normalized()
		var e2 := m.cross(e1)
		var xfs := {}
		var P := PackedVector3Array(); P.resize(n)
		var N := PackedVector3Array(); N.resize(n)
		var C := PackedFloat32Array(); C.resize(n)
		var A := PackedFloat32Array(); A.resize(n)
		var B := PackedFloat32Array(); B.resize(n)
		var ok := PackedByteArray(); ok.resize(n)
		var lo := Vector2(INF, INF); var hi := Vector2(-INF, -INF)
		for i in n:
			var mi := u.s_mesh[i]
			if not xfs.has(mi):
				xfs[mi] = Plume._rel(u.root, mi) if is_instance_valid(mi) and mi.is_visible_in_tree() else null
			var xf = xfs[mi]
			if xf == null: continue
			var p: Vector3 = xf * u.s_pos[i]
			P[i] = p
			N[i] = ((xf as Transform3D).basis * u.s_nrm[i]).normalized()
			C[i] = N[i].dot(m)
			A[i] = p.dot(e1); B[i] = p.dot(e2)
			ok[i] = 1
			lo = Vector2(minf(lo.x, A[i]), minf(lo.y, B[i])); hi = Vector2(maxf(hi.x, A[i]), maxf(hi.y, B[i]))
		if not is_finite(lo.x):
			u.shelter.update(u.shelter_img)
			return
		var cell := maxf((hi - lo)[(hi - lo).max_axis_index()] / GRID, 1e-3)
		var nx := int((hi.x - lo.x) / cell) + 1
		var ny := int((hi.y - lo.y) / cell) + 1
		var occ := PackedByteArray(); occ.resize(nx * ny)
		var s_hi := PackedFloat32Array(); s_hi.resize(nx * ny); s_hi.fill(-INF)
		var K := PackedInt32Array(); K.resize(n)
		for i in n:
			if ok[i] == 0: continue
			K[i] = int((A[i] - lo.x) / cell) + nx * int((B[i] - lo.y) / cell)
			occ[K[i]] = 1
			s_hi[K[i]] = maxf(s_hi[K[i]], P[i].dot(m))
		var tol := maxf(u.size * 0.04, cell * 0.6)
		_shelter_map(u, s_hi, nx, ny)
		u.grid_rows = Basis(e1, e2, m).transposed()
		for mat in u.mats: mat.set_shader_parameter("uGrid", Vector4(lo.x, lo.y, cell, tol))
		var total := 0.0
		for i in n:
			# Windward, and the first of its column the air meets (not shadowed).
			if ok[i] == 0 or C[i] < 0.1 or P[i].dot(m) < s_hi[K[i]] - tol: continue
			# Over the skin the gas runs along the normal's part across the flow.
			var d := Vector2(N[i].dot(e1), N[i].dot(e2))
			if d.length_squared() < 1e-4: continue
			var q := Vector2(A[i], B[i]) + d.normalized() * (cell * 1.5)
			var ix := int(floor((q.x - lo.x) / cell)); var iy := int(floor((q.y - lo.y) / cell))
			if ix >= 0 and iy >= 0 and ix < nx and iy < ny and occ[ix + nx * iy] == 1: continue
			total += C[i] * C[i]
			u.edge_p.append(P[i])
			u.edge_cdf.append(total)

	## The columns' upstream depths as the layer's shelter texture. The samples are
	## sparse, so an empty column flanked by skin on both sides (within two cells, in
	## either grid direction) is a hole and takes the lower flank; the silhouette does
	## not grow.
	func _shelter_map(u: EntryUnit, s_hi: PackedFloat32Array, nx: int, ny: int) -> void:
		var at := func(x: int, y: int) -> float:
			return s_hi[x + nx * y] if x >= 0 and y >= 0 and x < nx and y < ny else -INF
		for y in ny:
			for x in nx:
				var v: float = s_hi[x + nx * y]
				if not is_finite(v):
					for d in [1, 2]:
						var a: float = at.call(x - d, y); var b: float = at.call(x + d, y)
						var c: float = at.call(x, y - d); var e: float = at.call(x, y + d)
						if is_finite(a) and is_finite(b): v = minf(a, b)
						elif is_finite(c) and is_finite(e): v = minf(c, e)
						if is_finite(v): break
				if is_finite(v): u.shelter_img.set_pixel(x, y, Color(v, 0.0, 0.0))
		u.shelter.update(u.shelter_img)

	func _stream(u: EntryUnit, dt: float, h: float, m: Vector3) -> void:
		var down := -m
		var reach := u.size * (2.5 + 4.0 * minf(h, 1.5))
		if not u.edge_p.is_empty():
			u.acc += dt * float(STREAKS) / 0.9
			var total: float = u.edge_cdf[-1]
			while u.acc >= 1.0:
				u.acc -= 1.0
				var j := u.st_age.size()
				for k in u.st_age.size():
					if u.st_age[k] >= u.st_life[k]:
						j = k; break
				if j == u.st_age.size(): break
				var e := u.edge_cdf.bsearch(_rng.randf() * total)
				var broad := _rng.randf() < 0.7
				u.st_p[j] = u.edge_p[mini(e, u.edge_p.size() - 1)]
				u.st_age[j] = 0.0
				u.st_life[j] = _rng.randf_range(0.6, 1.2)
				u.st_len[j] = reach * _rng.randf_range(0.35, 1.0) * (1.4 if broad else 1.0)
				u.st_w[j] = u.size * (_rng.randf_range(0.14, 0.28) if broad else _rng.randf_range(0.03, 0.06))
				u.st_op[j] = 0.22 if broad else 0.45
				u.st_seed[j] = _rng.randf() * 61.0
		var e1 := down.cross(Vector3.UP if absf(down.y) < 0.9 else Vector3.RIGHT).normalized()
		var e2 := down.cross(e1)
		var n := 0
		for k in u.st_age.size():
			if u.st_age[k] >= u.st_life[k]: continue
			u.st_age[k] += dt
			var f := clampf(u.st_age[k] / u.st_life[k], 0.0, 1.0)
			var L: float = u.st_len[k]
			var w: float = u.st_w[k]
			# The gas runs aft as it fades; the streak's own fade is the shader's.
			var p: Vector3 = u.st_p[k] + down * (L * 0.3 * f)
			var o := n * 20
			var a := down * L; var b := e1 * w; var c := e2 * w
			u.buf[o] = a.x; u.buf[o + 1] = b.x; u.buf[o + 2] = c.x; u.buf[o + 3] = p.x
			u.buf[o + 4] = a.y; u.buf[o + 5] = b.y; u.buf[o + 6] = c.y; u.buf[o + 7] = p.y
			u.buf[o + 8] = a.z; u.buf[o + 9] = b.z; u.buf[o + 10] = c.z; u.buf[o + 11] = p.z
			u.buf[o + 12] = 1.0; u.buf[o + 13] = 1.0; u.buf[o + 14] = 1.0
			u.buf[o + 15] = u.st_op[k] * sin(PI * f)
			u.buf[o + 16] = u.st_seed[k]; u.buf[o + 17] = f; u.buf[o + 18] = 0.0; u.buf[o + 19] = 0.0
			n += 1
		var mm := u.wake.multimesh
		mm.buffer = u.buf
		mm.visible_instance_count = n
		u.wake.visible = n > 0

## The plasma for every stage of `craft`; Spaceflight drives each by its own flux.
static func create_entry_glow(craft) -> EntryGlow:
	var o := EntryGlow.new()
	o._rng.seed = 7
	for cs in craft.stages:
		var u := EntryUnit.new()
		u.root = cs.group
		u.size = maxf(float(cs.spec.get("D", 3.0)), 1.0)
		var hs = cs.spec.get("heatShield")
		u.nose_r = float(hs.noseR) if hs != null and hs.get("noseR") != null else u.size * 0.25
		_entry_unit_build(u, true)
		o.units.append(u)
	return o

## Materials and wake for `u`; with `collect`, also its skin meshes and samples.
static func _entry_unit_build(u: EntryUnit, collect: bool) -> void:
	# A projection is at most GRID + 1 cells each way.
	u.shelter_img = Image.create_empty(EntryGlow.GRID + 1, EntryGlow.GRID + 1, false, Image.FORMAT_RF)
	u.shelter_img.fill(Color(EntryGlow.NO_SHELTER, 0.0, 0.0))
	u.shelter = ImageTexture.create_from_image(u.shelter_img)
	var prev: ShaderMaterial = null
	for L in EntryGlow.LAYERS:
		var m := ShaderMaterial.new()
		m.shader = shader("entry_glow")
		m.render_priority = ORDER_FLAME
		m.set_shader_parameter("uStandoff", float(L[0]) * u.size)
		m.set_shader_parameter("uWeight", float(L[1]))
		m.set_shader_parameter("uEdge", float(L[2]))
		m.set_shader_parameter("uScale", u.size)
		m.set_shader_parameter("uNoseR", u.nose_r)
		m.set_shader_parameter("uShelter", u.shelter)
		if prev != null: prev.next_pass = m
		prev = m
		u.mats.append(m)
	if collect:
		_entry_skin(u.root, u.meshes)
		# Defer triangle-CDF skin sampling until the unit actually experiences re-entry heating.
		u.sampled = false
	var n := EntryGlow.STREAKS
	u.wake_mat = ShaderMaterial.new()
	u.wake_mat.shader = shader("entry_wake")
	u.wake_mat.render_priority = ORDER_FLAME
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad()
	mm.instance_count = n
	mm.visible_instance_count = 0
	var r := u.size * 30.0
	mm.custom_aabb = AABB(-Vector3.ONE * r, Vector3.ONE * (2.0 * r))
	u.wake = MultiMeshInstance3D.new()
	u.wake.name = "entry_wake"
	u.wake.multimesh = mm
	u.wake.material_override = u.wake_mat
	u.wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	u.wake.visible = false
	u.root.add_child(u.wake)
	u.buf.resize(n * 20)
	for a in [u.st_age, u.st_life, u.st_len, u.st_w, u.st_op, u.st_seed]: a.resize(n)
	u.st_p.resize(n)
	u.st_age.fill(1e9)

## The skin: lit triangle meshes. Not decals (a painted band lies on the skin and
## would double it), and not anything with its own shader (frost, plumes).
static func _entry_skin(n: Node, out: Array[MeshInstance3D]) -> void:
	var mi := n as MeshInstance3D
	if mi != null and mi.mesh != null and mi.material_override == null:
		var skin := true
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s) as BaseMaterial3D
			if mat != null and (mat.resource_name.ends_with("_decal") or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED):
				skin = false
		if skin: out.append(mi)
	for c in n.get_children(): _entry_skin(c, out)

## Area-weighted points on the skin, a fixed number per unit whatever the meshes' density.
static func _entry_sample(u: EntryUnit) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(u.root.name)
	var surf: Array = []
	var total := 0.0
	for mi in u.meshes:
		if not is_instance_valid(mi) or mi.mesh == null: continue
		# Areas in the root's frame: the mesh's own times its scale squared.
		var k2 := pow(absf(_rel(u.root, mi).basis.determinant()), 2.0 / 3.0)
		for s in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: continue
			var arr := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ix := PackedInt32Array()
			if arr[Mesh.ARRAY_INDEX] != null: ix = arr[Mesh.ARRAY_INDEX]
			else:
				ix.resize(v.size())
				for i in v.size(): ix[i] = i
			var nt := ix.size() / 3
			if nt == 0: continue
			var cdf := PackedFloat32Array(); cdf.resize(nt)
			var run := 0.0
			for t in nt:
				var p0 := v[ix[t * 3]]
				run += (v[ix[t * 3 + 1]] - p0).cross(v[ix[t * 3 + 2]] - p0).length() * 0.5
				cdf[t] = run
			var nr = arr[Mesh.ARRAY_NORMAL]
			surf.append({"mi": mi, "v": v, "n": nr if nr != null and (nr as PackedVector3Array).size() == v.size() else null,
				"ix": ix, "cdf": cdf, "a": run * k2})
			total += run * k2
	if total <= 0.0: return
	for sf: Dictionary in surf:
		var v: PackedVector3Array = sf.v
		var ix: PackedInt32Array = sf.ix
		var cdf: PackedFloat32Array = sf.cdf
		for j in int(roundf(EntryGlow.SAMPLES * float(sf.a) / total)):
			var t := mini(cdf.bsearch(rng.randf() * cdf[-1]), cdf.size() - 1)
			var i0 := ix[t * 3]; var i1 := ix[t * 3 + 1]; var i2 := ix[t * 3 + 2]
			var r1 := sqrt(rng.randf()); var r2 := rng.randf()
			var w0 := 1.0 - r1; var w1 := r1 * (1.0 - r2); var w2 := r1 * r2
			# Godot's front faces wind clockwise.
			var nn: Vector3 = (v[i2] - v[i0]).cross(v[i1] - v[i0])
			if sf.n != null:
				var nr: PackedVector3Array = sf.n
				nn = nr[i0] * w0 + nr[i1] * w1 + nr[i2] * w2
			u.s_mesh.append(sf.mi)
			u.s_pos.append(v[i0] * w0 + v[i1] * w1 + v[i2] * w2)
			u.s_nrm.append(nn.normalized())

## `n`'s transform in `root`'s frame, from the local transforms between them.
static func _rel(root: Node3D, n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var p: Node = n
	while p != null and p != root:
		if p is Node3D: xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf

# LAUNCH SMOKE: the pad cloud thrown out of the flame trench, and the exhaust
# trail laid along the climb. Both are fixed to the ground and air, not to the
# vehicle: spaceflight.gd re-expresses them in the moving local frame each frame
# (reframe). The pad cloud is drawn as sprites, or on High and Ultra as raymarched
# volumes; the trail is one tube of smoke along nodes laid in the air
# (smoke_trail.gdshader) on every preset.
class SmokeColumn extends RefCounted:
	const PAD_N := 620
	const VENT_N := 320
	const N := PAD_N + VENT_N
	## Trail nodes: each strand lays at most eight a second (spaceflight.gd spaces them)
	## for 110 s; room for three (the Shuttle's two SRBs and its SSMEs) and separation
	## motors' short strands. With LIVE_N, under the sort key's 4096 slots.
	const NODE_N := 3072
	## Room for the live columns' segments (eight samples each, PlumeFx.column_fx).
	const LIVE_N := 256
	const STEAM_KIND := 0
	const SOOT_KIND := 1
	const VENT_KIND := 3
	var group: Node3D
	## The live puffs, back to front, split where the deluge sorts: `far` draws
	## before it and `near` after, as each puff would if it were its own object.
	var far: Plume.Sprites
	var near: Plume.Sprites
	var pos := PackedVector3Array()
	var vel := PackedVector3Array()
	var life := PackedFloat64Array()
	var rate := PackedFloat64Array()
	var spin := PackedFloat64Array()
	var rot := PackedFloat64Array()
	var size0 := PackedFloat64Array()
	var size := PackedFloat64Array()
	var age := PackedFloat64Array()
	## Turbulent diffusion: the puff's width goes as √(1 + grow·age).
	var grow := PackedFloat64Array()
	## How fast a new puff condenses in, 1/s.
	var fade_in := PackedFloat64Array()
	var op0 := PackedFloat64Array()
	var color := PackedColorArray()
	var kind := PackedByteArray()
	var seed := PackedFloat64Array()
	## Transmittance toward the sun through the rest of the cloud, smoothed. Refreshed a
	## slice per frame from a sample of the other puffs (an all-pairs sum would cost
	## more than the drawing).
	var shade := PackedFloat64Array()
	var _shade_at := 0
	var _pad_next := 0
	var _vent_next := PAD_N
	var _pad_acc := 0.0
	## Where the deflected exhaust burns, in the group's frame.
	var fire_pos := Vector3.ZERO
	## The fuelled vehicle as a vertical cylinder that shades its own boil-off:
	## a point on its axis (group frame) and its radius, m. INF when there is none.
	var body_axis := Vector3.INF
	var body_r := 0.0
	## The wind the smoke drifts with, m/s in the local frame.
	var wind := Vector3.ZERO
	## The exhaust trail: nodes in the group's frame, a ring in the order laid, several
	## strands interleaved. Each node links to its neighbours in its strand by slot and
	## sequence number (`t_prev`, `t_nxt`), so a reused slot breaks the link. A free slot
	## has t_life 0. `t_a` is the column's radius scale and `t_k` its line density
	## (τ·m) when laid.
	var trail: Plume.Sprites
	var t_pos := PackedVector3Array()
	var t_vel := PackedVector3Array()
	var t_age := PackedFloat64Array()
	var t_life := PackedFloat64Array()
	var t_a := PackedFloat64Array()
	var t_k := PackedFloat64Array()
	var t_grey := PackedFloat64Array()
	var t_seq := PackedInt64Array()
	var t_prev := PackedInt32Array()
	var t_prevseq := PackedInt64Array()
	var t_nxt := PackedInt32Array()
	var t_nxtseq := PackedInt64Array()
	var _t_next := 0
	var _t_seq := 0
	## The strands being laid this frame, by plume.
	var _strands := {}
	## The air's own frame, for the trail's noise: air = air_basisᵀ·x + air_c for x in
	## the group's frame, carried through reframe() and the wind, wrapped by AIR_WRAP.
	var air_basis := Basis()
	var air_c := Vector3.ZERO
	## A whole number of periods of every noise octave up to 4·2¹² m
	## (smoke_column.gdshaderinc), so wrapping never moves the pattern.
	const AIR_WRAP := 16384.0
	var _tkeys := PackedInt64Array()
	var _tbuf := PackedFloat32Array()
	var _ns := 0
	var _near_d := INF
	var _eye_g := Vector3.ZERO
	var _cp := PackedVector3Array()
	var _ca := PackedFloat64Array()
	var _ck := PackedFloat64Array()
	var _depth := PackedFloat64Array()
	var _keys := PackedInt64Array()
	# White steam from the deluge (most of the pad cloud's volume, condensing out
	# fastest) and soot or alumina from the exhaust (what is left a minute later).
	var STEAM := U.lin(0xe8eaec)
	## Soot as a volume scatters many times; its effective albedo is ~0.2, not black.
	## Every tier lights it that way (smoke_volume, smoke_puff).
	var SOOT_VOLUME := U.lin(0xa09281)

	func _slot_pad() -> int:
		_pad_next = (_pad_next + 1) % PAD_N
		return _pad_next

	func _spawn(i: int, p: Vector3, v: Vector3, s: float, c: Color, k: int, r: float, g: float, op: float) -> void:
		pos[i] = p; vel[i] = v; size0[i] = s; size[i] = s; age[i] = 0.0
		color[i] = c; kind[i] = k; rate[i] = r; grow[i] = g; op0[i] = op
		life[i] = 1.0
		fade_in[i] = 2.0
		rot[i] = randf() * TAU
		# Rolling, because a puff that holds its orientation while it grows reads as
		# a decal rather than a turbulent lump.
		spin[i] = (randf() - 0.5) * 0.4
		seed[i] = randf() * 17.0
		shade[i] = 1.0

	## The pad cloud. `axis` is the flame trench (zero for an open deflector, which
	## throws it every way); `spread` is the plume's scale, m; `power` the thrust fraction.
	func emit(origin: Vector3, power: float, spread: float, dt: float, soot: float = 0.7, axis := Vector3.ZERO) -> void:
		# Many small eddies that grow into each other (smoke_rate a second at full
		# power), each living ~15 s within its share of the buffer.
		_pad_acc += power * Plume.smoke_rate * dt
		while _pad_acc >= 1.0:
			_pad_acc -= 1.0
			var i := _slot_pad()
			var trench := axis.length_squared() > 0.0 and randf() < 0.8
			var d: Vector3
			var p: Vector3
			if trench:
				# Out of either end of the trench, already far from the vehicle, at speed.
				var side := 1.0 if randf() < 0.5 else -1.0
				var lat := axis.cross(Vector3.UP).normalized()
				d = (axis * side + lat * (randf() - 0.5) * 0.5).normalized()
				p = origin + d * spread * (0.8 + randf() * 2.2) + Vector3(0.0, randf() * spread * 0.3, 0.0)
			else:
				var a := randf() * TAU
				d = Vector3(cos(a), 0.0, sin(a))
				p = origin + d * spread * (0.3 + randf() * 0.9) + Vector3(0.0, randf() * spread * 0.2, 0.0)
			# It rolls OUTWARD first and only then rises: the deflected exhaust leaves at
			# the speed of sound.
			var v := d * spread * (1.2 + randf() * 1.6) + Vector3(0.0, spread * 0.3 * randf(), 0.0)
			var is_soot := randf() < soot * (0.75 if trench else 0.45)
			var c: Color = SOOT_VOLUME if is_soot else STEAM
			# No two puffs the same value, or several hundred read as one flat sheet.
			var k2 := 0.82 + randf() * 0.3
			c = Color(c.r * k2, c.g * k2, c.b * k2)
			# Soot survives; steam condenses out. The difference leaves a dark column
			# standing after the white has gone.
			_spawn(i, p, v, spread * (0.32 + randf() * 0.45), c, SOOT_KIND if is_soot else STEAM_KIND,
				0.05 if is_soot else 0.06, 2.4, 0.62 if is_soot else 0.5)

	## Call before a frame's trail_to calls; trail_finish after them ends the strands
	## whose plume was not laid this frame.
	func trail_begin() -> void:
		for st: Strand in _strands.values(): st.seen = false

	func trail_finish() -> void:
		for key in _strands.keys():
			var st: Strand = _strands[key]
			if st.seen: continue
			# The plume has gone: its column is left in the air as the strand's end.
			if _alive(st.last):
				var prev := st.last
				for i in range(st.p.size() - 1, -1, -1):
					prev = _lay(st.p[i], st.a[i], st.k[i], st.grey, wind, prev)
			_strands.erase(key)

	## Lay the exhaust trail behind the plume `key` this frame, at `spacing` m along its
	## path. The plume's exit is `at` and its axis `dir` (downstream), its box `L` long;
	## `fx`, `col_a` and `col_k` are its column (PlumeFx.column_*), whose last sample is
	## the box's end, where the nodes are laid. `v0` is the exhaust's velocity.
	func trail_to(key: String, at: Vector3, dir: Vector3, L: float, fx: PackedFloat64Array,
			col_a: PackedFloat64Array, col_k: PackedFloat64Array, grey: float, v0: Vector3, spacing: float) -> void:
		var st: Strand = _strands.get(key)
		if st == null:
			st = Strand.new()
			_strands[key] = st
		st.seen = true
		var n := fx.size()
		var end := at + dir * L
		var a := col_a[n - 1]
		var k := col_k[n - 1]
		if not _alive(st.last):
			st.last = _lay(end, a, k, grey, v0, -1)
		else:
			# Per distance travelled, interpolated along the frame's path, so the nodes
			# are evenly spaced however fast the vehicle goes.
			for c in 64:
				var from := t_pos[st.last]
				var d := end - from
				var len := d.length()
				if len < spacing: break
				# More than a frame can carry (time warp): the rest is one segment.
				var q := end if c == 63 else from + d * (spacing / len)
				st.last = _lay(q, lerpf(t_a[st.last], a, spacing / len), k, grey, v0, st.last)
		st.grey = grey
		st.p.resize(n)
		for i in n: st.p[i] = at + dir * (L * fx[i])
		st.a = col_a.duplicate()
		st.k = col_k.duplicate()

	## A node's frame (global transform) → the air-fixed noise space the trail is drawn in.
	func air_from(node_xf: Transform3D) -> Projection:
		var t := Transform3D(air_basis.transposed(), air_c) * group.global_transform.affine_inverse() * node_xf
		t.origin = _wrap(t.origin)
		return Projection(t)

	## A node after `prev` in its strand (−1 to start one). Returns its slot.
	func _lay(p: Vector3, a: float, k: float, grey: float, v: Vector3, prev: int) -> int:
		var i := _t_next
		_t_next = (_t_next + 1) % NODE_N
		t_pos[i] = p; t_vel[i] = v; t_age[i] = 0.0
		# Each node disperses on its own clock, so an old trail breaks up raggedly.
		t_life[i] = 70.0 + randf() * 40.0
		t_a[i] = a; t_k[i] = k; t_grey[i] = grey
		t_seq[i] = _t_seq; _t_seq += 1
		t_nxt[i] = -1
		t_prev[i] = prev
		t_prevseq[i] = t_seq[prev] if prev >= 0 else -1
		if prev >= 0:
			t_nxt[prev] = i
			t_nxtseq[prev] = t_seq[i]
		return i

	func _alive(i: int) -> bool:
		return i >= 0 and t_life[i] > 0.0

	## A strand being laid: its newest node, and its live column from where it grows
	## out of the flame (index 0) to the box's end (the last), carried by the vehicle.
	class Strand extends RefCounted:
		var last := -1
		var p := PackedVector3Array()
		var a := PackedFloat64Array()
		var k := PackedFloat64Array()
		var grey := 0.5
		var seen := false

	## Boil-off from a tank vent: cold, so it sinks as it spreads and soon evaporates.
	func emit_vent(p: Vector3, v: Vector3, s: float, opacity: float) -> void:
		_vent_next = PAD_N + (_vent_next - PAD_N + 1) % VENT_N
		var k2 := 0.95 + randf() * 0.08
		_spawn(_vent_next, p, v, s, Color(STEAM.r * k2, STEAM.g * k2, STEAM.b * k2), VENT_KIND,
			1.0 / (2.0 + randf() * 2.0), 10.0, opacity)
		shade[_vent_next] = _body_shade(p)

	## Sunlight reaching `p` past the vehicle: vapour on its far side is in its shadow.
	func _body_shade(p: Vector3) -> float:
		if body_axis == Vector3.INF: return 1.0
		var sun := Vector2(Plume.sun_local.x, Plume.sun_local.z)
		if sun.length_squared() < 1e-6: return 1.0
		sun = sun.normalized()
		var d := Vector2(p.x - body_axis.x, p.z - body_axis.z)
		if d.dot(sun) > 0.0: return 1.0
		var miss := absf(d.x * sun.y - d.y * sun.x)
		# Not to black: thin vapour takes light scattered round the vehicle's edges.
		return lerpf(0.35, 1.0, smoothstep(body_r * 0.7, body_r * 1.3, miss))

	## The frame moved: positions and velocities through the affine map `A·x + t`.
	func reframe(A: Basis, t: Vector3) -> void:
		for i in N:
			if life[i] <= 0.0: continue
			pos[i] = A * pos[i] + t
			vel[i] = A * vel[i]
		for i in NODE_N:
			if t_life[i] <= 0.0: continue
			t_pos[i] = A * t_pos[i] + t
			t_vel[i] = A * t_vel[i]
		for st: Strand in _strands.values():
			for i in st.p.size(): st.p[i] = A * st.p[i] + t
		air_basis = (A * air_basis).orthonormalized()
		air_c = _wrap(air_c - air_basis.transposed() * t)

	static func _wrap(c: Vector3) -> Vector3:
		return Vector3(fposmod(c.x, AIR_WRAP), fposmod(c.y, AIR_WRAP), fposmod(c.z, AIR_WRAP))

	func update(dt: float) -> void:
		if dt <= 0.0: return
		_shade_slice(PAD_N / 10)
		for i in NODE_N:
			if t_life[i] <= 0.0: continue
			t_age[i] += dt
			if t_age[i] >= t_life[i]:
				t_life[i] = 0.0
				continue
			t_pos[i] += t_vel[i] * dt
			# Left behind in still air: it slows to the wind.
			t_vel[i] += (wind - t_vel[i]) * minf(dt * 0.6, 1.0)
		# The air, and the noise fixed in it, moves with the wind.
		air_c = _wrap(air_c - air_basis.transposed() * (wind * dt))
		for i in N:
			if life[i] <= 0.0: continue
			life[i] -= dt * rate[i]
			if life[i] <= 0.0: continue
			age[i] += dt
			pos[i] += vel[i] * dt
			var v := vel[i]
			if kind[i] == VENT_KIND:
				# Colder and denser than the air: it slumps down the vehicle as it drifts.
				v += (wind * 0.6 - v) * minf(dt * 0.8, 1.0) + Vector3(0.0, -1.4 * dt, 0.0)
				shade[i] = lerpf(shade[i], _body_shade(pos[i]), minf(dt * 4.0, 1.0))
			else:
				var hv := Vector3(v.x, 0.0, v.z)
				hv += (Vector3(wind.x, 0.0, wind.z) - hv) * minf(dt * 0.45, 1.0)
				# Hot, so it rises; drag holds it to a few metres a second.
				v = Vector3(hv.x, v.y + dt * (2.4 - v.y * 0.5), hv.z)
			vel[i] = v
			size[i] = size0[i] * sqrt(1.0 + grow[i] * age[i])
			rot[i] += spin[i] * dt
			# Entrained air dilutes the soot, so a puff pales as it ages: the dark core
			# is dark because it is young.
			if kind[i] == SOOT_KIND: color[i] = color[i].lerp(STEAM, dt * 0.04)

	## Sun transmittance for `n` pad puffs, estimated from 40 others each and scaled up.
	func _shade_slice(n: int) -> void:
		var sun := Plume.sun_local.normalized()
		for k in n:
			var i := _shade_at
			_shade_at = (_shade_at + 1) % PAD_N
			if life[i] <= 0.0: continue
			var od := 0.0
			var tried := 0
			for m in 40:
				var j := randi() % PAD_N
				if j == i or life[j] <= 0.0: continue
				tried += 1
				var d := pos[j] - pos[i]
				var along := d.dot(sun)
				if along <= 0.0: continue
				var r := size[j] * 0.5
				var perp2 := (d - sun * along).length_squared()
				if perp2 >= r * r: continue
				od += sqrt(1.0 - perp2 / (r * r)) * pow(life[j], 1.4) * op0[j] * 1.6
			if tried > 0: od *= float(PAD_N) / 40.0
			shade[i] = lerpf(shade[i], exp(-od), 0.35)

	## Order the live puffs back to front for `camera`. `deluge` is the launch
	## site's steam, the one other object in this render_priority.
	func draw(camera: Camera3D, deluge: GeometryInstance3D) -> void:
		var xf := group.global_transform
		var eye := camera.global_position
		var fwd := -camera.global_basis.z
		_keys.clear()
		for i in N:
			if life[i] <= 0.0: continue
			_depth[i] = fwd.dot(xf * pos[i] - eye)
			if _depth[i] < -size[i]: continue
			# depth to 1/1024 m, then the slot: one native sort, farthest first
			_keys.append(int(floor(-_depth[i] * 1024.0)) * 2048 + i)
		_keys.sort()
		var split := -INF
		if deluge != null and deluge.is_visible_in_tree():
			split = fwd.dot(deluge.global_transform * deluge.custom_aabb.get_center() - eye)
		var nf := 0; var nn := 0
		for key in _keys:
			var i := key & 2047
			# A new puff condenses in over half a second rather than appearing whole.
			var op := pow(life[i], 1.4) * op0[i] * minf(age[i] * fade_in[i], 1.0)
			# Nearly gone: not worth a raymarch.
			if op < 0.05: continue
			# The fire lights the low, near puffs from underneath.
			var fd := (pos[i] - fire_pos).length() / maxf(size[i], 1.0)
			# custom.z < 0 marks boil-off vapour, drawn as wisps (smoke_volume, smoke_puff).
			var fire := -1.0 if kind[i] == VENT_KIND else Plume.fire_level * exp(-fd * 0.7)
			var ex := Vector3(shade[i], fire, seed[i])
			if _depth[i] > split:
				far.put(nf, pos[i], size[i], color[i], op, rot[i], ex); nf += 1
			else:
				near.put(nn, pos[i], size[i], color[i], op, rot[i], ex); nn += 1
		if not Plume.smoke_volume:
			var pm := Plume.smoke_puff_material()
			Plume.apply_smoke_light(pm)
			pm.set_shader_parameter("uAir", air_from(camera.global_transform))
		if nf > 0 or far.mm.visible_instance_count > 0: far.commit(nf)
		if nn > 0 or near.mm.visible_instance_count > 0: near.commit(nn)
		_draw_trail(camera, xf, eye, fwd)
		# Sorted by origin (sorting_use_aabb_center off): the depth Godot sorts
		# on is near-plane distance − sorting_offset, so these put each set just
		# either side of the deluge.
		if is_finite(split):
			var d0 := fwd.dot(xf.origin - eye)
			var eps := maxf(absf(split), absf(d0)) * 1.0e-4 + 1.0e-3
			far.node.sorting_offset = d0 - split - eps
			near.node.sorting_offset = d0 - split + eps

	func clear() -> void:
		life.fill(0.0)
		_pad_acc = 0.0
		t_life.fill(0.0)
		_strands.clear()
		air_basis = Basis()
		air_c = Vector3.ZERO
		far.commit(0)
		near.commit(0)
		trail.commit(0)

	## The live node after i in its strand, or −1.
	func _next_of(i: int) -> int:
		var j := t_nxt[i]
		return j if _alive(j) and t_seq[j] == t_nxtseq[i] else -1

	## Whether a live node precedes i in its strand.
	func _has_prev(i: int) -> bool:
		var h := t_prev[i]
		return _alive(h) and t_seq[h] == t_prevseq[i]

	## A node's radius scale now: turbulent diffusion widens it as √(1 + 0.35·age).
	func _node_a(i: int) -> float:
		return t_a[i] * sqrt(1.0 + 0.35 * t_age[i])

	## Its line density now, dispersing over the last 40 % of its life.
	func _node_k(i: int) -> float:
		return t_k[i] * (1.0 - smoothstep(0.6 * t_life[i], t_life[i], t_age[i]))

	## The trail's segments for this camera, back to front, and the air frame its noise
	## is fixed in.
	func _draw_trail(camera: Camera3D, xf: Transform3D, eye: Vector3, fwd: Vector3) -> void:
		var mat := trail.node.material_override as ShaderMaterial
		Plume.apply_smoke_light(mat)
		mat.set_shader_parameter("uAir", air_from(camera.global_transform))
		_tkeys.clear()
		_ns = 0
		_near_d = INF
		_eye_g = xf.affine_inverse() * eye
		var tails := {}
		for st: Strand in _strands.values():
			if _alive(st.last): tails[st.last] = st
		# Each strand as a chain of points, oldest first; one being laid ends in its column.
		for i in NODE_N:
			if t_life[i] <= 0.0 or _has_prev(i): continue
			_cp.clear(); _ca.clear(); _ck.clear()
			var j := i
			while true:
				_cp.append(t_pos[j]); _ca.append(_node_a(j)); _ck.append(_node_k(j))
				var nx := _next_of(j)
				if nx < 0: break
				j = nx
			var st: Strand = tails.get(j)
			if st != null:
				for li in range(st.p.size() - 1, -1, -1):
					_cp.append(st.p[li]); _ca.append(st.a[li]); _ck.append(st.k[li])
			_chain(t_grey[i], xf, eye, fwd)
		_tkeys.sort()
		var n := 0
		for key in _tkeys:
			var s := key & 4095
			for f in 20: trail.buf[n * 20 + f] = _tbuf[s * 20 + f]
			n += 1
		if n > 0 or trail.mm.visible_instance_count > 0: trail.commit(n)
		# Sorted against the pad cloud by its nearest segment, the part that overlaps it.
		if n > 0: trail.node.sorting_offset = fwd.dot(xf.origin - eye) - maxf(_near_d, 0.0)

	## The segments of the chain in _cp/_ca/_ck. Each ends on the plane bisecting the
	## bend into its neighbour, so neighbours share that plane: no gap and no overlap,
	## since two volumes composited one over the other are not one medium.
	func _chain(grey: float, xf: Transform3D, eye: Vector3, fwd: Vector3) -> void:
		var n := _cp.size()
		for k in n - 1:
			if _ns >= trail.mm.instance_count: return
			var d_prev := (_cp[k] - _cp[k - 1]).normalized() if k > 0 else Vector3.ZERO
			var d_next := (_cp[k + 2] - _cp[k + 1]).normalized() if k + 2 < n else Vector3.ZERO
			_seg(_cp[k], _cp[k + 1], _ca[k], _ca[k + 1], _ck[k], _ck[k + 1], grey, d_prev, d_next, xf, eye, fwd)

	## The tilt of the plane bisecting the bend from `d_in` to `d` (unit), as its normal
	## d + τ with τ ⟂ d; zero at an open end. Held under 45° so the box contains it.
	static func _tilt(d_in: Vector3, d: Vector3) -> Vector3:
		if d_in == Vector3.ZERO: return Vector3.ZERO
		var m := d_in + d
		var c := m.dot(d)
		if c < 1e-3: return Vector3.ZERO
		var t := m / c - d
		return t.limit_length(0.9)

	## A segment from n0 to n1 (group frame) into the staging buffer, with a sort key.
	## The box reaches one radius past each node, so it holds the tilted end planes.
	func _seg(n0: Vector3, n1: Vector3, a0: float, a1: float, k0: float, k1: float, grey: float,
			d_prev: Vector3, d_next: Vector3, xf: Transform3D, eye: Vector3, fwd: Vector3) -> void:
		var d := n1 - n0
		var len := d.length()
		var am := maxf(a0, a1)
		if len < 1e-3 or am <= 0.0 or maxf(k0, k1) <= 0.0: return
		# The profile's ragged edge reaches 1.85 radius scales.
		var rb := 1.9 * am
		var mid := (n0 + n1) * 0.5
		var depth := fwd.dot(xf * mid - eye)
		if depth < -(len * 0.5 + rb): return
		var dn := d / len
		var t0 := _tilt(d_prev, dn)
		var t1 := _tilt(dn, d_next)
		# The box's x axis along the far end's tilt, so that one is a single number.
		var xh := t1.normalized() if t1.length_squared() > 1e-10 else dn.cross(Vector3.UP)
		if xh.length_squared() < 1e-6: xh = dn.cross(Vector3.RIGHT)
		xh = xh.normalized()
		var zh := xh.cross(dn)
		var x := xh * rb
		var z := zh * rb
		var y := dn * (len * 0.5 + rb)
		var o := _ns * 20
		_tbuf[o] = x.x; _tbuf[o + 1] = y.x; _tbuf[o + 2] = z.x; _tbuf[o + 3] = mid.x
		_tbuf[o + 4] = x.y; _tbuf[o + 5] = y.y; _tbuf[o + 6] = z.y; _tbuf[o + 7] = mid.y
		_tbuf[o + 8] = x.z; _tbuf[o + 9] = y.z; _tbuf[o + 10] = z.z; _tbuf[o + 11] = mid.z
		_tbuf[o + 12] = grey; _tbuf[o + 13] = t1.length(); _tbuf[o + 14] = t0.dot(xh); _tbuf[o + 15] = t0.dot(zh)
		_tbuf[o + 16] = a0; _tbuf[o + 17] = a1; _tbuf[o + 18] = k0; _tbuf[o + 19] = k1
		# By the distance to the segment's nearest point, not its middle: along a chain that
		# draws each neighbour behind the one between it and the eye.
		var u := clampf((_eye_g - n0).dot(dn), 0.0, len)
		var dist := _eye_g.distance_to(n0 + dn * u)
		_tkeys.append(int(floor(-dist * 1024.0)) * 4096 + _ns)
		_ns += 1
		_near_d = minf(_near_d, depth)

static func create_smoke_column() -> SmokeColumn:
	var o := SmokeColumn.new()
	var n := SmokeColumn.N
	assert(n <= 2048)    # the sort key's slot bits
	o.group = Node3D.new()
	o.group.name = "smoke"
	var mat := smoke_puff_material()
	o.far = Sprites.new(mat, n)
	o.near = Sprites.new(mat, n)
	for sp in [o.far, o.near]:
		sp.node.sorting_use_aabb_center = false
		o.group.add_child(sp.node)
	# Packed arrays are values: resizing them through a list would resize copies.
	o.pos.resize(n); o.vel.resize(n); o.life.resize(n); o.rate.resize(n)
	o.spin.resize(n); o.rot.resize(n); o.size0.resize(n); o.size.resize(n); o.age.resize(n)
	o.grow.resize(n); o.fade_in.resize(n); o.op0.resize(n); o.color.resize(n); o.kind.resize(n)
	o.seed.resize(n); o.shade.resize(n); o._depth.resize(n)
	o.shade.fill(1.0)
	var m := SmokeColumn.NODE_N
	assert(m + SmokeColumn.LIVE_N <= 4096)    # the trail's sort key's slot bits
	o.t_pos.resize(m); o.t_vel.resize(m); o.t_age.resize(m); o.t_life.resize(m); o.t_a.resize(m)
	o.t_k.resize(m); o.t_grey.resize(m); o.t_seq.resize(m)
	o.t_prev.resize(m); o.t_prevseq.resize(m); o.t_nxt.resize(m); o.t_nxtseq.resize(m)
	o.t_prev.fill(-1); o.t_nxt.fill(-1)
	o.t_life.fill(0.0)
	# The live column's segments past the laid nodes.
	o.trail = Sprites.new(trail_material(), m + SmokeColumn.LIVE_N)
	var box := BoxMesh.new()
	box.size = Vector3(2.0, 2.0, 2.0)
	o.trail.mm.mesh = box
	o.trail.node.sorting_use_aabb_center = false
	o.group.add_child(o.trail.node)
	o._tbuf.resize((m + SmokeColumn.LIVE_N) * 20)
	return o

## The exhaust trail's material (smoke_trail.gdshader), with this preset's march.
static var _trail_mat: ShaderMaterial = null
static func trail_material() -> ShaderMaterial:
	if _trail_mat == null:
		_trail_mat = ShaderMaterial.new()
		_trail_mat.shader = shader("smoke_trail")
		_trail_mat.render_priority = ORDER_SMOKE
	_trail_mat.set_shader_parameter("uSteps", int(trail_steps[0]))
	_trail_mat.set_shader_parameter("uLightSteps", int(trail_steps[1]))
	_trail_mat.set_shader_parameter("uFine", trail_fine)
	return _trail_mat

## The shared material for volumetric smoke; spaceflight.gd sets its light.
static var _volume_mat: ShaderMaterial = null
static func smoke_volume_material(noise: Texture3D) -> ShaderMaterial:
	if _volume_mat == null:
		_volume_mat = ShaderMaterial.new()
		_volume_mat.shader = shader("smoke_volume")
		_volume_mat.render_priority = ORDER_SMOKE
	if noise != null: _volume_mat.set_shader_parameter("uNoise", noise)
	_volume_mat.set_shader_parameter("uSteps", int(smoke_steps[0]))
	_volume_mat.set_shader_parameter("uLightSteps", int(smoke_steps[1]))
	_volume_mat.set_shader_parameter("uFine", smoke_steps[0] > 6)
	return _volume_mat

## The pad cloud on Low and Medium: unmarched puffs of the trail's medium.
static var _puff_mat: ShaderMaterial = null
static func smoke_puff_material() -> ShaderMaterial:
	if _puff_mat == null:
		_puff_mat = ShaderMaterial.new()
		_puff_mat.shader = shader("smoke_puff")
		_puff_mat.render_priority = ORDER_SMOKE
	return _puff_mat

## Draw `column` as volumes (with this noise) or as puffs of the trail's medium.
static func set_smoke_volume(column: SmokeColumn, on: bool, noise: Texture3D) -> void:
	smoke_volume = on and noise != null
	var mat := smoke_volume_material(noise) if smoke_volume else smoke_puff_material()
	for sp in [column.far, column.near]:
		sp.node.material_override = mat
	# The volume's light; the sprites carry theirs baked into the texture.
	if smoke_volume:
		# A puff is drawn a fifth larger than the sphere it marches.
		for sp in [column.far, column.near]: sp.node.extra_cull_margin = 2.0

# A smoke puff: value-noise alpha (sin·cos is separable and cross-hatches) and a
# baked light-side gradient.
static var _smoke_tex: ImageTexture = null
static func smoke_texture() -> ImageTexture:
	if _smoke_tex != null: return _smoke_tex
	var s := 128
	var seed := PackedFloat32Array()
	seed.resize(64 * 64)
	for i in seed.size(): seed[i] = randf()
	var at := func(a: int, b: int) -> float:
		return seed[posmod(b, 64) * 64 + posmod(a, 64)]
	var vnoise := func(x: float, y: float) -> float:
		var xi := int(floor(x)); var yi := int(floor(y))
		var fx := x - xi; var fy := y - yi
		fx = fx * fx * (3.0 - 2.0 * fx); fy = fy * fy * (3.0 - 2.0 * fy)
		return lerpf(lerpf(at.call(xi, yi), at.call(xi + 1, yi), fx),
			lerpf(at.call(xi, yi + 1), at.call(xi + 1, yi + 1), fx), fy)
	var data := PackedByteArray()
	data.resize(s * s * 4)
	for y in s:
		for x in s:
			var dx := (x - s / 2.0) / (s / 2.0); var dy := (y - s / 2.0) / (s / 2.0)
			var d := sqrt(dx * dx + dy * dy)
			var n := 0.0; var amp := 0.5; var f := 3.5
			for o in 5:
				n += amp * vnoise.call(float(x) / s * f, float(y) / s * f)
				amp *= 0.5; f *= 2.13
			# The noise scales the radius rather than the alpha, then a power: mostly holes and
			# tendrils.
			var bite := pow(maxf(0.0, 1.0 - d * (0.58 + 0.95 * n)), 1.35)
			var a := bite * (0.18 + 1.15 * n * n)
			# Self-shading, as if lit from the upper left. Ambient occlusion in
			# the middle of the puff, highlight on the shoulder.
			var lit := 0.55 + 0.45 * maxf(0.0, -dx * 0.7 - dy * 0.7) + 0.25 * n
			var v := mini(255, int(U.jround(235.0 * minf(lit, 1.25))))
			var i := (y * s + x) * 4
			data[i] = v; data[i + 1] = v; data[i + 2] = mini(255, v + 4)
			data[i + 3] = mini(255, int(a * 255.0))
	var img := Image.create_from_data(s, s, false, Image.FORMAT_RGBA8, data)
	img.generate_mipmaps()
	_smoke_tex = ImageTexture.create_from_image(img)
	return _smoke_tex

# THE GROUND FLAME: the jet turned 90° by the deflector into a horizontal sheet.
# It exists while the jet still reaches the deck (height < reach) and spreads as the
# vehicle climbs. A flattened dome, brightest at the rim where the path is longest.
class GroundFlame extends RefCounted:
	var mesh: MeshInstance3D
	var material: ShaderMaterial
	var scale: float
	## Fan plan shape (x, z): a trench throws it along the trench axis; an open
	## deflector (Starship) in every direction.
	var aspect := Vector2.ONE

	##   throttle  0..1
	##   height    vehicle height above the deck, m
	##   reach     the plume's length, m
	func update(throttle: float, height: float, reach: float, time: float) -> void:
		# It is on while the jet still lands on the deck, and it dies as the
		# vehicle climbs out of its own exhaust. Nothing here is a timer.
		var hit := clampf(1.0 - height / maxf(reach, 1.0), 0.0, 1.0)
		var power := throttle * hit * hit
		mesh.visible = power > 0.004
		if not mesh.visible: return
		material.set_shader_parameter("uPower", power)
		material.set_shader_parameter("uTime", time)
		# The fan opens out as the vehicle rises: the jet arrives wider, and
		# more of it is turned before it gets there.
		var rad := scale * (1.0 + 1.8 * (1.0 - hit))
		# Flat. The fan is a sheet running along the ground, not a fireball —
		# it is the vertical momentum that has been taken OUT of the jet.
		mesh.scale = Vector3(rad * aspect.x, rad * 0.22, rad * aspect.y)

static func create_ground_flame(propellant, scale: float) -> GroundFlame:
	var P := _prop(propellant)
	var o := GroundFlame.new()
	o.scale = scale
	var m := ShaderMaterial.new()
	m.shader = shader("ground_flame")
	m.set_shader_parameter("uCore", _v3(P.core))
	m.set_shader_parameter("uEdge", _v3(P.edge))
	m.set_shader_parameter("uSoot", float(P.soot))
	m.set_shader_parameter("uTemp", float(P.T) * 0.82)   # it has already done work turning the corner
	m.render_priority = ORDER_FLAME
	o.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = CraftModel._to_mesh(CraftModel._sphere(1.0, 40, 14, 0.0, TAU, 0.0, PI * 0.5), m)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	o.mesh = mi
	return o
