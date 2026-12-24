class_name GwMirrorView
extends EventView

# One of Advanced LIGO's end mirrors in its chamber, moved by the wave: half the change in arm length, drawn
# some 10¹⁵ times too large. Everything else that moves it (ground, heat, the light itself) is left out.

const STILL := 2.0          # s either side of the arrival held as samples
const FS := 4096.0
const ARM := 3994.5
## What this mirror, at the X arm's end, takes of the difference between the arms, seen from the corner: this
## wave stretches one arm by 0.88 of it while the other shrinks by 0.12.
const SHARE := 0.88
## The model's fibres clear their stops within this swing (m).
const REACH := 0.003
const LENGTH := 0.602       # m, from the mass above
const PROTON := 1.68e-15

## Far off the view is on the whole suspension; close in, on a peg of the cage 3.5 mm off the glass, the one thing
## beside the mirror that does not move.
const WHOLE := Vector3(0.0, 1.86, 0.0)
const PEG := Vector3(0.105, 1.806, 0.098)

var x := PackedFloat64Array()
var x0 := 0.0
var scale_up := 1.0
var data: GwData
var _hang: Array[Node3D] = []
var _rest: Array[Transform3D] = []
var _labels: Array = []

func setup(d: GwData) -> GwMirrorView:
	data = d
	return self

func build() -> void:
	sky = false
	# The same wave as the data's, without the noise.
	var own := GwData.new(run.clock.day, run.clock.sec, "O1", ["L1"], 0)
	own.signals = data.signals
	own.with_noise = false
	var s := own.strain("L1", -STILL, int(2.0 * STILL * FS), FS)
	x = s.x
	x0 = s.t0
	var top := 0.0
	for v in x: top = maxf(top, absf(v))
	scale_up = REACH / maxf(top * ARM * SHARE, 1e-30)
	var models := {}
	for q: String in ["bsc_cut", "quad"]:
		var n := SiteModels.stage(q, models)
		if n == null: continue
		root.add_child(n)
		_dress(n)
		if q == "quad":
			for part: String in ["mass_test", "mass_rtest"]:
				var m := n.find_child(part + "*", true, false) as Node3D
				if m != null:
					_hang.append(m)
					_rest.append(m.transform)
	SiteModels.close(models)
	if _hang.is_empty(): _plain()
	_beam()
	for l: Array in [[Vector3(-1.6, 3.4, 2.4), 1.7, Color(1.0, 0.95, 0.88)], [Vector3(2.4, 1.6, 1.4), 0.5, Color(0.75, 0.85, 1.0)], [Vector3(0.0, 1.9, -2.2), 0.35, Color(0.8, 0.88, 1.0)]]:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_energy = l[1]
		o.light_color = l[2]
		o.omni_range = 9.0
		o.light_specular = 0.15
		root.add_child(o)
	target = WHOLE
	radius = 1.35
	yaw = -0.62
	pitch = 0.1
	fov = 46.0
	min_radius = 0.16
	max_radius = 7.0
	near_k = 0.02

func _dress(n: Node) -> void:
	for c in n.get_children(): _dress(c)
	if not n is MeshInstance3D: return
	var m := n as MeshInstance3D
	for i in m.mesh.get_surface_count():
		var was := m.get_active_material(i) as BaseMaterial3D
		if was == null: continue
		if not (was.resource_name.contains("fused_silica") or was.resource_name.contains("mirror_coating")): continue
		var g := was.duplicate() as BaseMaterial3D
		var coat := was.resource_name.contains("coating")
		g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		g.albedo_color = Color(0.62, 0.40, 0.52, 0.38) if coat else Color(0.80, 0.92, 0.95, 0.16)
		g.metallic = 0.0
		g.roughness = 0.04
		# The lamps' own mirror images would hide the edge being watched.
		g.metallic_specular = 0.15
		g.rim_enabled = not coat
		g.rim = 0.8
		m.set_surface_override_material(i, g)

## Without the authored model: the mirror alone.
func _plain() -> void:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.17
	c.bottom_radius = 0.17
	c.height = 0.2
	m.mesh = c
	m.rotation.x = PI * 0.5
	var g := StandardMaterial3D.new()
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.albedo_color = Color(0.8, 0.92, 0.95, 0.4)
	g.roughness = 0.05
	m.material_override = g
	var hold := Node3D.new()
	hold.position = Vector3(0.0, 1.7 + LENGTH, 0.0)
	m.position.y = -LENGTH
	hold.add_child(m)
	root.add_child(hold)
	_hang.append(hold)
	_rest.append(hold.transform)

func _beam() -> void:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.062
	c.bottom_radius = 0.062
	c.height = 6.0
	m.mesh = c
	m.rotation.x = PI * 0.5
	m.position = Vector3(0.0, 1.7, 3.1)
	var g := StandardMaterial3D.new()
	g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	g.albedo_color = Color(1.0, 0.12, 0.05, 0.10)
	g.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = g
	root.add_child(m)

## The difference between the arms' changes in length (m) at `t`: what the detector measures.
func change(t: float) -> float:
	var i := (t - x0) * FS
	if i < 0.0 or i >= x.size() - 1: return 0.0
	return lerpf(x[int(i)], x[int(i) + 1], i - int(i)) * ARM

func update(_dt: float, t: float) -> void:
	target = PEG.lerp(WHOLE, smoothstep(0.2, 1.1, radius))
	var d := change(t)
	var a := d * SHARE * scale_up / LENGTH
	for i in _hang.size():
		_hang[i].transform = _rest[i] * Transform3D(Basis(Vector3.RIGHT, -a), Vector3.ZERO)
	_labels = [{"at": Vector3(0.105, 1.822, 0.1035) if radius < 0.6 else Vector3(0.0, 1.885, 0.1), "text": "Arms differ by %s" % ("%+.1f × 10⁻¹⁸ m" % (d * 1e18) if absf(d) > 5e-20 else "nothing"), "sub": "88% of it at this mirror"}]
	caption = "Livingston's end mirror, 40 kg, hanging in vacuum. The wave's own push, drawn %.0f × 10¹⁵ times too large: the two arms come to differ by %.1f × 10⁻¹⁸ m at most, 1/%d of a proton's width. Zoom in on the pegs beside the glass to see it move. The lamp, and the laser's colour, are for the picture; the real light is infrared." % [scale_up / 1e15, REACH / scale_up / SHARE * 1e18, roundi(PROTON / (REACH / scale_up / SHARE))]

func labels() -> Array:
	return _labels
