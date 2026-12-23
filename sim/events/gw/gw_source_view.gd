class_name GwSourceView
extends EventView

# Two black holes in their last orbits, with nothing round them: only the sky behind, bent by both
# (EventView.lens), and an optional sheet whose height is the strain. Lengths are true.

const SHEET := preload("res://shaders/events/gw_sheet.gdshader")
## km in a unit of length.
const KM := 100.0
const TALL := 15.0
const SHEET_R := 90.0

var pair: GwBinary
var masses := [0.0, 0.0, 0.0]      # at the source: the two and what is left
var spin := 0.0
var sheet_on := false
var sheet: MeshInstance3D
var _mat: ShaderMaterial
var _t := 0.0
var _auto := true
var _first := true
var _was := 0.0
var _holes: Array = []
var _labels: Array = []

func setup(w: GwWaveform, z: float) -> GwSourceView:
	pair = GwBinary.new(w, z)
	masses = [w.m1 / (1.0 + z), w.m2 / (1.0 + z), w.final_mass() / (1.0 + z)]
	spin = w.final_spin
	return self

func build() -> void:
	fov = 42.0
	pitch = 0.32
	yaw = 0.7
	min_radius = 6.0
	max_radius = 400.0
	_mat = ShaderMaterial.new()
	_mat.shader = SHEET
	var n: int = pair.parts[0].size()
	var w := 256
	var img := Image.create_empty(w, n / w, false, Image.FORMAT_RGF)
	for i in w * (n / w):
		var v := pair.reach(i) / KM
		img.set_pixel(i % w, i / w, Color(v.x, v.y, 0.0))
	_mat.set_shader_parameter("wave", ImageTexture.create_from_image(img))
	_mat.set_shader_parameter("t0", -GwBinary.LEAD)
	_mat.set_shader_parameter("len", w * (n / w) / GwBinary.FS)
	_mat.set_shader_parameter("slow", KM / 299792.458 * (1.0 + pair.z))
	_mat.set_shader_parameter("outer", SHEET_R)
	_mat.set_shader_parameter("gain", TALL)
	sheet = MeshInstance3D.new()
	sheet.mesh = _polar(150, 160)
	sheet.material_override = _mat
	sheet.custom_aabb = AABB(Vector3(-SHEET_R, -20, -SHEET_R), Vector3(2 * SHEET_R, 40, 2 * SHEET_R))
	root.add_child(sheet)

static func _polar(rings: int, spokes: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	for i in rings + 1:
		var r := 5.0 + (SHEET_R - 5.0) * i / rings
		for j in spokes: v.append(Vector3(cos(TAU * j / spokes) * r, 0.0, sin(TAU * j / spokes) * r))
	for i in rings:
		for j in spokes:
			var a := i * spokes + j
			var b := i * spokes + (j + 1) % spokes
			ix.append_array([a, b, a + spokes, b, b + spokes, a + spokes])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func wheel(dy: float) -> void:
	_auto = false
	super(dy)

func show_sheet(on: bool) -> void:
	sheet_on = on
	if _auto and on: pitch = maxf(pitch, 0.5)

## Schwarzschild radius in units of KM.
static func _rs(mass: float) -> float:
	return 2.0 * mass * GwWaveform.MSUN_S * 299792.458 / KM

## [separation (km), speed of each (c), wave frequency (Hz as received)].
func state(t: float) -> Array:
	var f := pair.frequency(t)
	var v := GwWaveform.speed(pair.wave.mtot, f)
	var m: float = masses[0] + masses[1]
	return [pair.separation(t), v * masses[1] / m, v * masses[0] / m, f]

func update(dt: float, t: float) -> void:
	_t = t
	var s := state(t)
	var sep: float = s[0] / KM
	var m: float = masses[0] + masses[1]
	var a := pair.angle(t)
	# Turning about −y, the axis the lens gives a spinning hole.
	var u := Vector3(cos(a), 0.0, sin(a))
	_holes.clear()
	_labels.clear()
	if sep > 0.0:
		var rel := [u * (-sep * masses[1] / m), u * (sep * masses[0] / m)]
		for i in 2:
			_holes.append({"at": rel[i], "rs": _rs(masses[i]), "spin": 0.0})
			# One label above and one below, so that they stay apart to the end.
			_labels.append({"at": rel[i] + Vector3.UP * (2.9 if i == 0 else -2.9) * _rs(masses[i]), "text": "%.0f M☉" % masses[i], "sub": "horizon %.0f km across · %.2f c" % [2.0 * KM * _rs(masses[i]), s[1 + i]]})
	else:
		# The common hole settles as the wave dies away.
		var k := 1.0 - exp(-(t - 8.0 * pair.unit()) / (10.0 * pair.unit()))
		var mass := lerpf(m, masses[2], clampf(k, 0.0, 1.0))
		_holes.append({"at": Vector3.ZERO, "rs": _rs(mass), "spin": spin * clampf(k, 0.0, 1.0)})
		_labels.append({"at": Vector3.ZERO, "text": "%.0f M☉" % masses[2], "sub": "one hole, spin %.2f" % spin})
	sheet.visible = sheet_on
	_mat.set_shader_parameter("t", t)
	if _auto:
		var want := maxf(4.6 * sep, 58.0 if sheet_on else 19.0)
		radius = want if _first else exp(lerpf(log(radius), log(want), 1.0 - exp(-dt * 4.0)))
	# Half a turn between frames and the eye is lost.
	var fast: bool = not _first and absf(t - _was) * s[3] > 0.6 and sep > 0.0
	_was = t
	_first = false
	caption = "Two black holes at the published masses, at their true size and distance apart. Each dark disc is a shadow, 2.6 times as wide as the horizon inside it. Orbit from the waveform; the fall together at the end is modelled. No light of their own: only the sky behind them is bent, and that sky is ours, as a stand-in."
	if sheet_on: caption += " Sheet: the strain in the orbit's plane times the distance, %d times too tall. An illustration, not something to be seen." % int(TALL)
	if fast: caption += " At this rate they go round faster than the screen can show."

func lens() -> Variant:
	var out := []
	for h: Dictionary in _holes: out.append({"pos": root.position + h.at, "rs": h.rs, "spin": h.spin})
	return {"holes": out, "time": _t, "disc_intensity": 0.0, "disc_temp": 6500.0, "disc_tpeak_phys": 1e5, "disc_outer": 0.0}

func labels() -> Array:
	return _labels
