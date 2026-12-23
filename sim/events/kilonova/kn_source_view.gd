class_name KnSourceView
extends EventView

# The merger itself: two neutron stars at their true size and distance, their collision, and the
# debris as it spreads from kilometres to light-days. The view's unit grows with it, a tenth of c·t, so
# the cloud keeps its size on the screen and the rings beside it, and the scale in the console, tell how large
# it has become. docs/physics/kilonova.md#the-source.

const DEBRIS := preload("res://shaders/events/kn_debris.gdshader")
const STARS := preload("res://shaders/events/kn_stars.gdshader")
const BAKE := preload("res://shaders/events/kn_bake.gdshader")
const JET := preload("res://shaders/events/kn_jet.gdshader")
const C_KM := 299792.458
## A neutron star's radius, km (Abbott et al. 2018: 11.9 ± 1.4), and the two masses, M☉, near the middle of what is allowed.
const STAR := 12.0
const MASSES := [1.48, 1.26]
## The jet's half-opening and our line of sight's angle to it (Mooley et al. 2018: 20 ± 5°; the notes' range 14–30°).
const OPENING := 5.0
const TILT := 24.0
## The burst came 1.74 s after the wave; the engine is taken to have run from 0.1 s to 1 s (modelled).
const ENGINE := [0.1, 1.0]
## How much a companion's tide lengthens a star: δR/R ≈ h₂ (M′/M) (R/a)³, with h₂ near 1 for so compact a body.
const TIDE := 1.0
## Known sizes to set beside the cloud: [radius in km, words].
const RULERS := [[60.0, "120 km: a large city"], [6378.0, "the Earth"], [69911.0, "Jupiter"], [384400.0, "the Moon's orbit"], [696000.0, "the Sun"], [1.496e8, "the Earth's orbit"], [7.785e8, "Jupiter's orbit"],
	[4.495e9, "Neptune's orbit"], [5.9e9, "Pluto's orbit"], [2.0e10, "four times Neptune's orbit"], [7.2e10, "the reach of the Kuiper Belt's scattered disc"]]

var pair: KnOrbit
var _debris: ShaderMaterial
var _stars: ShaderMaterial
var _ball: MeshInstance3D
var _core: MeshInstance3D
var _jets: Array = []
var _rings: Array = []
var _sight: MeshInstance3D
var _labels: Array = []
var _auto := true
var _zoom := 1.0
var _first := true
var _was := 0.0
var _unit := 10.0
var _sep := 0.0
var _hz := 0.0
var _fast := false

func build() -> void:
	fov = 40.0
	yaw = 0.75
	pitch = 0.42
	min_radius = 1.5
	max_radius = 300.0
	pair = KnOrbit.new(GwWaveform.bns(MASSES[0], MASSES[1], 300.0, 300.0))
	_debris = _mat(DEBRIS)
	_debris.set_shader_parameter("gas", _bake())
	_stars = _mat(STARS)
	_ball = _sphere(_debris, 5.5)
	_core = _sphere(_stars, 1.0)
	_core.material_override.render_priority = 1
	for k in 2:
		var j := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1.0, 1.0)
		j.mesh = q
		j.material_override = _mat(JET)
		j.material_override.render_priority = 2
		j.custom_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 40))
		root.add_child(j)
		_jets.append(j)
	for r: Array in RULERS:
		var m := MeshInstance3D.new()
		m.mesh = _circle()
		var s := StandardMaterial3D.new()
		s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.material_override = s
		root.add_child(m)
		_rings.append(m)
	_sight = MeshInstance3D.new()
	_sight.mesh = _dashes()
	var l := StandardMaterial3D.new()
	l.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	l.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	l.albedo_color = Color(0.55, 0.85, 0.72, 0.6)
	_sight.material_override = l
	_sight.basis = Basis(Vector3.BACK, -deg_to_rad(TILT))
	root.add_child(_sight)

## The debris' pattern, drawn once into a sheet of slices.
func _bake() -> ViewportTexture:
	var v := SubViewport.new()
	v.size = Vector2i(16 * 128, 8 * 128)
	v.disable_3d = true
	v.transparent_bg = true
	v.use_hdr_2d = true
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	var r := ColorRect.new()
	r.size = v.size
	r.material = _mat(BAKE)
	v.add_child(r)
	root.add_child(v)
	return v.get_texture()

static func _mat(s: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = s
	return m

func _sphere(m: ShaderMaterial, r: float) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 32
	s.rings = 16
	i.mesh = s
	i.material_override = m
	root.add_child(i)
	return i

static func _circle() -> ArrayMesh:
	var v := PackedVector3Array()
	for i in 193: v.append(Vector3(cos(TAU * i / 192.0), 0.0, sin(TAU * i / 192.0)))
	return _strip(v, Mesh.PRIMITIVE_LINE_STRIP)

## A dashed line up y from 0 to 1.
static func _dashes() -> ArrayMesh:
	var v := PackedVector3Array()
	for i in 40:
		v.append(Vector3(0.0, i / 40.0, 0.0))
		v.append(Vector3(0.0, (i + 0.5) / 40.0, 0.0))
	return _strip(v, Mesh.PRIMITIVE_LINES)

static func _strip(v: PackedVector3Array, kind: int) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(kind, a)
	return m

func wheel(dy: float) -> void:
	_zoom = clampf(_zoom * exp(dy * 0.0012), 0.12, 12.0)

## Kilometres in the view's unit.
static func unit(t: float) -> float:
	return maxf(10.0, 0.1 * C_KM * t)

## How far the debris' fronts have got, km: from the stars outwards at their own speed.
static func front(t: float, v := 0.3) -> float:
	return 14.0 + v * C_KM * maxf(t, 0.0)

func update(dt: float, t: float) -> void:
	_unit = unit(t)
	_labels.clear()
	var a := pair.angle(minf(t, 0.0))
	_hz = pair.frequency(minf(t, 0.0)) * 0.5
	_sep = GwWaveform.separation(pair.wave.mtot, _hz * 2.0) if t < 0.0 else 0.0
	var turn := t - _was
	_fast = not _first and absf(turn) * _hz > 0.3 and t < 0.0
	_was = t
	# The camera: the pair fills the frame until the debris does; while the engine runs the jets do.
	var want := 15.0
	if t < 0.0: want = clampf(4.4 * maxf(_sep, 2.2 * STAR) / _unit, 11.5, 260.0)
	else:
		var jet := smoothstep(0.06, 0.4, t) * (1.0 - smoothstep(8.0, 400.0, t))
		want = lerpf(lerpf(11.5, 15.0, smoothstep(0.0, 0.004, t)), 34.0, jet)
	want *= _zoom
	radius = want if _first else exp(lerpf(log(radius), log(want), 1.0 - exp(-dt * 3.0)))
	_first = false
	_pair(t, a)
	_cloud(t)
	_jet(t)
	_rulers(t)
	_sight.visible = t > 0.02
	var len := 0.62 * radius
	_sight.scale = Vector3(1, len, 1)
	if _sight.visible: _labels.append({"at": _sight.basis * Vector3.UP * len, "text": "to Earth", "sub": "%d° from the jet" % int(TILT), "col": Color(0.6, 0.9, 0.78)})
	caption = _caption(t)

func _pair(t: float, a: float) -> void:
	var k := STAR / _unit
	_core.visible = t < 0.6
	if not _core.visible: return
	_core.scale = Vector3.ONE * k
	var m: float = MASSES[0] + MASSES[1]
	var u := Vector3(cos(a), 0.0, sin(a))
	var sep := _sep / STAR
	var s := _stars
	var arms := 0.0
	var heat := 0.0
	var join := 0.0
	if t >= 0.0:
		# After contact: one drawn-out body that turns, settles and shrinks to round in some 20 ms (modelled).
		var x := 1.0 - exp(-t / 0.006)
		var spin := a + TAU * 900.0 * minf(t, 0.05)
		u = Vector3(cos(spin), 0.0, sin(spin))
		sep = lerpf(1.55, 0.25, x)
		join = lerpf(0.55, 1.2, x)
		arms = 2.5 + front(t, 0.22) / STAR * 0.9
		heat = 1.0
		s.set_shader_parameter("turn", spin)
	else:
		# They touch at two radii apart; the seam heats and arms start in the last turn.
		sep = maxf(sep, 1.55)
		join = 0.5 * smoothstep(2.7, 1.7, sep)
		heat = smoothstep(2.6, 1.7, sep)
		arms = 3.2 * heat
		s.set_shader_parameter("turn", a)
	var near := maxf(sep, 1.9)
	s.set_shader_parameter("one", u * (-sep * MASSES[1] / m))
	s.set_shader_parameter("two", u * (sep * MASSES[0] / m))
	s.set_shader_parameter("stretch", Vector2(MASSES[1] / MASSES[0], MASSES[0] / MASSES[1]) * TIDE / pow(near, 3.0))
	s.set_shader_parameter("size", Vector2(1.0, 1.0))
	s.set_shader_parameter("blend", join)
	s.set_shader_parameter("heat", heat * (1.0 - smoothstep(0.004, 0.05, t)))
	s.set_shader_parameter("arms", minf(arms, 24.0))
	var bound := maxf(0.62 * sep + 1.6, minf(arms, 24.0) * 1.3)
	s.set_shader_parameter("bound", bound)
	(_core.mesh as SphereMesh).radius = bound * 1.05
	(_core.mesh as SphereMesh).height = bound * 2.1
	s.set_shader_parameter("eye", eye() / k)
	s.set_shader_parameter("level", 1.15 * (1.0 - smoothstep(0.1, 0.6, t)))
	if t < 0.0:
		# The upper one is named above and the lower one below, so that neither name lies on a star.
		var up := basis().y
		var top := 0 if up.dot(u) < 0.0 else 1
		for i in 2:
			var at: Vector3 = u * (-sep * MASSES[1] / m if i == 0 else sep * MASSES[0] / m) * k
			_labels.append({"at": at + up * (1.35 if i == top else -1.6) * k, "text": "%.2f M☉" % MASSES[i], "sub": "%d km across" % int(2.0 * STAR)})

## The debris: its three parts' temperatures and depths from the published model.
func _cloud(t: float) -> void:
	_ball.visible = t > 0.0008
	if not _ball.visible: return
	# Speeds to the view's units, and the stars' own size while that still counts.
	var beta := C_KM * t / _unit
	var grown := front(t) / (0.3 * C_KM * t)
	_ball.scale = Vector3.ONE * beta * grown
	var d := maxf(t / 86400.0, 1e-9)
	var hot := PackedVector3Array()
	var cool := PackedVector3Array()
	var tau := Vector3.ZERO
	var top := 0.0
	for i in 3:
		var s: Array = KnData.SHELLS[i]
		var now := KnData.shell(s[0], s[1], s[2], s[3], maxf(d, 0.02))
		var tk: float = now[1] * pow(maxf(0.02 / d, 1.0), 0.6)
		# A shell's floor is where it turns to glowing nebula; what is inside it stays a little warmer.
		cool.append(_light(clampf(tk * 0.82, 900.0, 40000.0)))
		hot.append(_light(clampf(tk * 1.5, 1300.0, 45000.0)) * 1.7)
		top = maxf(top, tk)
		var r: float = s[1] * KnData.C_CM * maxf(t, 1.0)
		tau[i] = clampf(3.0 * s[2] * s[0] * 1.989e33 / (4.0 * PI * r * r), 0.0, 16.0)
	_debris.set_shader_parameter("hot", hot)
	_debris.set_shader_parameter("cool", cool)
	# It comes up as it leaves the stars, or the first milliseconds would be a dark ball.
	_debris.set_shader_parameter("tau", tau * smoothstep(0.001, 0.012, t))
	_debris.set_shader_parameter("eye", eye() / (beta * grown))
	_debris.set_shader_parameter("thick", 1.0 - smoothstep(1.0, 7.0, d))
	_debris.set_shader_parameter("bound", 0.55)
	(_ball.mesh as SphereMesh).radius = 0.58
	(_ball.mesh as SphereMesh).height = 1.16
	_debris.set_shader_parameter("cocoon", 1.3 * smoothstep(0.1, 0.6, t) * (1.0 - smoothstep(20.0, 1500.0, t)))
	# It fades by a thousand times in two weeks; the picture lets a little of that through.
	_debris.set_shader_parameter("level", (0.85 if d < 1.0 else 0.85 * pow(d, -0.32)) * smoothstep(0.001, 0.012, t))

## The colour of a body at `k` kelvin, its brightness evened out so that the eye can follow it.
static func _light(k: float) -> Vector3:
	var c := Stellar.blackbody_color(clampf(k, 1000.0, 40000.0))
	var l := pow(k / 6000.0, 0.45)
	# Eyes and screens wash such colours out: deepened by half.
	return Vector3(pow(c.r, 1.5), pow(c.g, 1.5), pow(c.b, 1.5)) * minf(l, 1.8)

func _jet(t: float) -> void:
	var on := smoothstep(0.03, 0.12, t) * (1.0 - smoothstep(20.0, 2000.0, t))
	for i in 2:
		var j: MeshInstance3D = _jets[i]
		j.visible = on > 0.0
		if not j.visible: continue
		var axis := Vector3.UP * (1.0 if i == 0 else -1.0)
		var full := C_KM * t / _unit
		var wide := 2.0 * full * tan(deg_to_rad(OPENING * 2.6))
		var mid := axis * full * 0.5
		var see := (eye() - mid).normalized()
		var side := axis.cross(see)
		side = side.normalized() if side.length() > 1e-3 else Vector3.RIGHT
		j.transform = Transform3D(Basis(axis * full, side * wide, axis.cross(side)), mid)
		var m: ShaderMaterial = j.material_override
		m.set_shader_parameter("from", clampf((t - ENGINE[1]) / t, 0.0, 0.97))
		m.set_shader_parameter("to", clampf((t - ENGINE[0] * 0.3) / t, 0.02, 0.995))
		m.set_shader_parameter("flow", t * 9.0 if t < 4.0 else 36.0)
		# Seen side on both would be alike; at β = 0.9, δ² for the one that comes this way.
		var cosv := axis.dot(eye().normalized())
		m.set_shader_parameter("near", clampf(pow(0.44 / (1.0 - 0.9 * cosv), 1.3) * 1.6, 0.25, 2.6))
		m.set_shader_parameter("power", 1.05 * on)

func _rulers(t: float) -> void:
	var named := 0.0
	var tag := {}
	for i in RULERS.size():
		var m: MeshInstance3D = _rings[i]
		var r: float = RULERS[i][0] / _unit
		var share := r / radius
		var a := smoothstep(0.035, 0.09, share) * (1.0 - smoothstep(0.33, 0.52, share)) * (0.0 if t < 0.0 and i > 0 else 1.0)
		m.visible = a > 0.01
		if not m.visible: continue
		m.scale = Vector3.ONE * r
		m.material_override.albedo_color = Color(0.6, 0.75, 1.0, 0.45 * a)
		if a > 0.4 and r > named and r > 1.1 * front(t) / _unit:
			named = r
			tag = ({"at": Vector3(cos(yaw + 0.5), 0.0, -sin(yaw + 0.5)) * r, "text": RULERS[i][1], "sub": "", "col": Color(0.65, 0.78, 1.0)})
	if named > 0.0: _labels.append(tag)

func _caption(t: float) -> String:
	if t < 0.0:
		return "Two neutron stars at a published size and masses, at their true distance apart. The orbit is the waveform's; the tides are computed. Their gravity bends the sky behind them, drawn at less than half its strength. Real ones would be almost dark: their glow is raised." + (" At this rate they go round faster than the screen can show." if _fast else "")
	if t < 0.06: return "The collision is modelled: nobody saw it, and no telescope could. Whether the remnant fell into a black hole at once or lived for a while is not known."
	if t < 3000.0: return "The jet's look is illustrative. That it was narrow, nearly as fast as light and pointed 15–30° away from us was measured later by radio telescopes. The view widens with the debris."
	return "Colours are those of the published model's temperatures, deepened; brightness is evened out. Which part went where is modelled, the knots are illustrative." + (" Most of its light is now infrared, beyond the eye." if t > 4.0 * 86400.0 else "")

## Leaned over, so that the axis runs across the frame.
func basis() -> Basis:
	return Basis(eye().normalized(), -0.32) * super()

## The two stars bend the sky. Afterwards an empty list still keeps the catalogue's stars in the sky, behind the gas.
func lens() -> Variant:
	if _sep <= 0.0: return {"holes": []}
	var u := Vector3(cos(pair.angle(_was)), 0.0, sin(pair.angle(_was))) * _sep / _unit
	var m: float = MASSES[0] + MASSES[1]
	# The lens draws holes. A neutron star is wider than the shadow a hole of its mass would have, but the lens lets
	# the other star push that shadow out from behind it: at this strength it stays hidden.
	var k := 10.0 * lerpf(0.25, 0.4, smoothstep(2.2, 9.0, _sep / STAR))
	return {"holes": [{"pos": root.position - u * MASSES[1] / m, "rs": GwSourceView._rs(MASSES[0]) * k, "spin": 0.0}, {"pos": root.position + u * MASSES[0] / m, "rs": GwSourceView._rs(MASSES[1]) * k, "spin": 0.0}],
		"time": _was, "disc_intensity": 0.0, "disc_temp": 6500.0, "disc_tpeak_phys": 1e5, "disc_outer": 0.0}

func labels() -> Array:
	return _labels

## The console's words and numbers at `t`.
func facts(t: float) -> Dictionary:
	var out := {"head": "", "words": "", "scale": size_text(2.0 * radius * tan(deg_to_rad(fov * 0.5)) * _unit), "sep": "%d km" % roundi(_sep) if t < 0.0 else "one body", "turn": "%.0f" % _hz if t < 0.0 else "—", "t": "—", "r": "—", "light": "—"}
	if t < -1.0:
		out.head = "Falling together"
		out.words = "They have circled for eleven billion years or so. Each turn now radiates away enough of the orbit to shorten the next."
	elif t < 0.0:
		out.head = "The last turns"
		out.words = "Each star raises a tide in the other. In the last second they go round %d times." % int(0.5 * (pair.angle(0.0) - pair.angle(-1.0)) / PI)
	elif t < 0.06:
		out.head = "Collision"
		out.words = "The stars meet at four-tenths of the speed of light. Arms of neutron matter fly off round the middle, and more is squeezed out over the poles."
	elif t < 1.74:
		out.head = "The jet"
		out.words = "Matter falling back drives two narrow jets along the axis."
	elif t < 6.0:
		out.head = "Gamma rays"
		out.words = "The flash that Fermi saw. We stood outside the jet's beam, so it looked thousands of times weaker than such bursts usually do."
	elif t < 20000.0:
		out.head = "Debris"
		out.words = "Freed from the stars' weight, neutron matter builds heavy nuclei in about a second: gold, platinum, uranium. Their decay heats the cloud from inside."
	elif t < 2.0 * 86400.0:
		out.head = "Blue"
		out.words = "Fast gas over the poles, poor in the heaviest elements, lets its light out first."
	elif t < 5.0 * 86400.0:
		out.head = "Turning red"
		out.words = "The blue lobes thin out and the belt behind them shows. Heavy elements with many spectral lines hold blue light in."
	else:
		out.head = "Embers"
		out.words = "What is left glows in the infrared."
	if t > 1000.0:
		var d := t / 86400.0
		var l := KnData.model_light(d)
		var best := [0.0, 0.0, 0.0]
		for s: Array in KnData.SHELLS:
			var q := KnData.shell(s[0], s[1], s[2], s[3], d)
			if q[0] > best[0]: best = q
		out.t = "%s K" % _group(roundi(best[1] / 100.0) * 100)
		out.light = "%s million Suns" % _group(roundi(l / 3.828e33 / 1e6))
	if t > 0.001: out.r = size_text(front(t))
	return out

static func _group(n: int) -> String:
	var s := str(n)
	return s if n < 10000 else s.left(-3) + "," + s.right(3)

static func size_text(km: float) -> String:
	if km < 1.0e4: return "%s km" % _group(roundi(km) if km < 1000.0 else roundi(km / 10.0) * 10)
	var ls := km / C_KM
	if ls < 1.0: return "%s km" % _group(roundi(km / 1000.0) * 1000)
	if ls < 90.0: return "%.1f light-seconds" % ls
	if ls < 5400.0: return "%.1f light-minutes" % (ls / 60.0)
	if ls < 129600.0: return "%.1f light-hours" % (ls / 3600.0)
	return "%.1f light-days" % (ls / 86400.0)
