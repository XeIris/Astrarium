class_name M87View
extends EventView

# M87* from close enough to see the photon ring out to the galaxy's core, lengths in GM/c² of
# 6.5 billion Suns (64 AU). The view opens as Earth sees it: north up, east on the left. The
# light near the hole is the ray trace the campaign's data comes from (m87_source.gdshader).

const AU_PER_M := 64.16
const LY_PER_M := AU_PER_M / 63241.08
const PLACES := {"ring": 38.0, "base": 900.0, "jet": 9.0e5, "galaxy": 4.0e7}
## GM/c³ in seconds: 8.9 hours.
const SECS := 4.9254909e-6 * M87Image.MASS

var mat := ShaderMaterial.new()
var quad: MeshInstance3D
var band := "mm"
var scale_on := false
var beam_on := false
var _beam_day := NAN

func build() -> void:
	# Another galaxy's sky: ours is not in it.
	sky = false
	radius = PLACES.ring
	min_radius = 9.0
	max_radius = 1.5e8
	yaw = 0.0
	pitch = 0.0
	fov = 34.0
	mat.shader = preload("res://shaders/events/m87_source.gdshader")
	mat.render_priority = 100
	var m := QuadMesh.new()
	m.size = Vector2(2, 2)
	quad = MeshInstance3D.new()
	quad.mesh = m
	quad.material_override = mat
	# It covers the frame wherever it stands, so nothing may cull it.
	quad.custom_aabb = AABB(Vector3.ONE * -1e9, Vector3.ONE * 2e9)
	quad.ignore_occlusion_culling = true
	root.add_child(quad)
	# The spin points away from Earth (+Z here) at 163°, at its position angle on the sky.
	var pa := deg_to_rad(M87Image.SPIN_PA)
	var inc := deg_to_rad(M87Image.INC)
	var s := Vector3(-sin(pa) * sin(inc), cos(pa) * sin(inc), cos(inc))
	var x := (Vector3.BACK - s * s.z).normalized()
	mat.set_shader_parameter("hole", Basis(x, s.cross(x), s))
	mat.set_shader_parameter("spin", M87Image.SPIN)
	mat.set_shader_parameter("peak", M87Image.R_PEAK)
	mat.set_shader_parameter("wide", M87Image.R_WIDTH)
	mat.set_shader_parameter("kepler", M87Image.KEPLER)
	mat.set_shader_parameter("later", M87Image.LATER)
	set_band(band)

func set_band(b: String) -> void:
	band = b
	mat.set_shader_parameter("band", 1.0 if b == "visible" else 0.0)

func set_scale_on(on: bool) -> void:
	scale_on = on
	mat.set_shader_parameter("scale_on", 1.0 if on else 0.0)

## What reaches the array: the same trace seen from Earth through a 20 µas beam.
func set_beam(on: bool) -> void:
	beam_on = on
	mat.set_shader_parameter("beam_on", 1.0 if on else 0.0)
	if on:
		yaw = 0.0
		pitch = 0.0
		set_band("mm")
		set_distance(70.0)
		_beam_day = NAN

func go(place: String) -> void:
	if beam_on: set_beam(false)
	if PLACES.has(place): _goal = PLACES[place]

func drag(dx: float, dy: float) -> void:
	# The beam's map is Earth's view and no other.
	if beam_on: set_beam(false)
	super(dx, dy)

func update(_dt: float, t: float) -> void:
	mat.set_shader_parameter("cam", eye())
	var day := 5.0 + t / 86400.0
	var p := M87Image.patch(day)
	if beam_on and absf(day - _beam_day) > 0.2 or beam_on and is_nan(_beam_day):
		_beam_day = day
		var m := VlbiMap.blur(M87Image.on_day(day), M87Image.N, VlbiClean.BEAM / M87Image.PIXEL)
		var top := 0.0
		for v in m: top = maxf(top, v)
		var data := PackedFloat32Array()
		for v in m: data.append(v / top)
		mat.set_shader_parameter("beam_map", ImageTexture.create_from_image(Image.create_from_data(M87Image.N, M87Image.N, false, Image.FORMAT_RF, data.to_byte_array())))
		mat.set_shader_parameter("beam_span", M87Image.N * M87Image.PIXEL / M87Image.theta_g())
	mat.set_shader_parameter("patch_cs", Vector2(cos(p[1]), sin(p[1])) * float(p[0]))
	mat.set_shader_parameter("turn", t / SECS)
	if beam_on: caption = "The same source as Earth's array could at best see it: blurred to 20 millionths of an arcsecond. Computed from the ray trace, not from your data."
	elif radius < 200.0:
		caption = "The light's paths, the photon ring and the brightening of gas that moves towards us are computed. How the glow falls off with radius is tuned to the published ring, the brighter side to the published angles of 2017, and the streaks are illustrative. %s" % ("False colour: 1.3 mm radio waves, what the telescopes recorded." if band == "mm" else "Colour as an eye might have it: illustrative.")
	else:
		caption = "The jet's direction, 17° from our line of sight, and how it widens are published; its lumps and brightness are illustrative, and it is drawn brighter the further out you go." + (" The haze is the galaxy's stars." if radius > 1e5 and band == "visible" else "")

static func length_text(m: float) -> String:
	var au := m * AU_PER_M
	if au < 20000.0: return "%s AU" % _round(au)
	var ly := m * LY_PER_M
	if ly < 1.0: return "%.0f light-days" % (ly * 365.25)
	return "%s light years" % _round(ly)

static func _round(x: float) -> String:
	var v := snappedf(x, pow(10.0, floorf(U.log10(x)) - 1.0))
	return str(roundi(v)) if v >= 10.0 else String.num(v)

func labels() -> Array:
	var out := []
	var b := basis()
	if scale_on and radius < 120.0:
		for q: Array in [[0.615, -0.75, "Pluto's orbit", "40 AU from the Sun"], [2.15, 0.5, "Voyager 1 in 2017", "138 AU from the Sun"]]:
			out.append({"at": (b.x * cos(q[1]) + b.y * sin(q[1])) * float(q[0]), "text": q[2], "sub": q[3]})
	elif radius >= 120.0: out.append({"at": b.y * radius * 0.05, "text": "M87*", "sub": "frame %s across" % length_text(2.0 * radius * tan(deg_to_rad(fov * 0.5)) * 1.6)})
	return out
