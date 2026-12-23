class_name SiteLamps
extends RefCounted

# What a laboratory leaves lit at night: lamps over its doors and car park, and windows where people
# are on shift. LIGO and Virgo only, since no light reaches a laser in a vacuum pipe. An observatory
# keeps its mountain dark, so no other site has a row here. Where the fittings hang is read from the
# models' own walls (model_sources/blender/gw_sites.py); which ones are lit is a guess.

# Per stage, in its frame. posts [x, y, z]; doors [x, floor, z, outward x, outward z];
# windows [first x, first z, last x, last z, outward x, outward z, sill, width, height, count].
const LAMPS := {
	"ligo_corner": {
		"posts": [[-80.0, 6.9, -84.0], [-58.0, 6.9, -84.0]],
		"doors": [[-6.5, 0.0, 41.3, -1, 0], [7.5, 0.0, 46.0, 0, 1], [-31.7, 0.0, 27.7, 0, 1], [-12.7, 0.0, 27.7, 0, 1], [-36.7, 0.0, 1.5, -1, 0], [-36.7, 0.0, 19.5, -1, 0],
			[27.8, 0.0, 16.5, 0, 1], [44.8, 0.0, 16.5, 0, 1], [49.5, 0.0, 9.5, 1, 0], [40.0, 0.0, -10.5, 0, -1], [6.7, 0.0, -31.0, 1, 0], [-23.8, 0.0, -49.0, 0, -1]],
		"windows": [[-33.0, -31.0, -64.0, -31.0, 0, 1, 1.05, 1.3, 1.25, 20], [-33.0, -43.0, -64.0, -43.0, 0, -1, 1.05, 1.3, 1.25, 20],
			[-79.0, -33.6, -79.0, -45.4, -1, 0, 0.4, 1.2, 3.6, 10], [-67.7, -56.0, -77.7, -56.0, 0, -1, 0.4, 1.2, 3.6, 8]]},
	"ligo_mid": {"doors": [[-18.7, 0.0, 3.5, -1, 0]]},
	"ligo_end": {"doors": [[-18.7, 0.0, -4.5, -1, 0], [-6.0, 0.0, 6.0, 0, 1]]},
	"virgo_corner": {
		"posts": [[62.0, 7.0, -98.5], [104.0, 7.0, -98.5], [128.0, 7.0, -98.5], [38.5, 7.0, -60.0]],
		"doors": [[90.0, 0.0, -79.0, 0, -1], [14.0, 0.0, -86.0, -1, 0]],
		"windows": [[109.5, -46.5, 142.5, -46.5, 0, 1, 1.1, 1.9, 1.3, 9], [109.5, -46.5, 142.5, -46.5, 0, 1, 4.4, 1.9, 1.3, 9], [108.5, -48.0, 108.5, -80.0, -1, 0, 1.1, 1.9, 1.3, 9],
			[108.5, -48.0, 108.5, -80.0, -1, 0, 4.4, 1.9, 1.3, 9], [110.0, -81.5, 142.0, -81.5, 0, -1, 1.1, 1.9, 1.3, 9], [110.0, -81.5, 142.0, -81.5, 0, -1, 4.4, 1.9, 1.3, 9],
			[87.5, -79.0, 87.5, -79.0, 0, -1, 0.3, 2.5, 7.8, 1], [81.0, -75.2, 81.0, -65.2, -1, 0, 1.2, 1.5, 1.2, 4], [81.0, -75.2, 81.0, -65.2, -1, 0, 4.4, 1.5, 1.2, 4], [81.0, -75.2, 81.0, -65.2, -1, 0, 7.4, 1.5, 1.2, 4]]},
	"virgo_end": {"posts": [[-14.0, 6.0, -14.0]]},
}
const WARM := Color(1.0, 0.74, 0.44)
const ROOM := Color(1.0, 0.86, 0.64)
## The Sun's altitude (sine) where the lamps come on, and where they are full.
const ON := 0.03
const FULL := -0.05
## A lamp's own brightness on the night's exposure, by eye. Vertex colours stop at 1.
const GLOW := 6.0

var _lights: Array[OmniLight3D] = []
var _power := PackedFloat32Array()
var _glow: StandardMaterial3D
var _shown: Array[Node3D] = []

func is_empty() -> bool:
	return _shown.is_empty()

## Hang a stage's lamps on `node`, which carries them with it.
func add(node: Node3D, stage: String) -> void:
	if not LAMPS.has(stage): return
	var row: Dictionary = LAMPS[stage]
	if _glow == null:
		_glow = StandardMaterial3D.new()
		_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glow.vertex_color_use_as_albedo = true
		_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Array in row.get("posts", []):
		_lamp(node, Vector3(p[0], p[1] - 0.25, p[2]), 46.0, 60.0)
		_pane(st, Vector3(p[0], p[1] - 0.1, p[2]), Vector3(0.25, 0.0, 0.0), Vector3(0.0, 0.0, 0.7), WARM)
	for p: Array in row.get("doors", []):
		var out := Vector3(p[3], 0.0, p[4])
		var at := Vector3(p[0], float(p[1]) + 2.8, p[2])
		_lamp(node, at + out * 0.9, 19.0, 8.0)
		_pane(st, at + out * 0.3, Vector3(p[4], 0.0, p[3]) * 0.16, Vector3(0.0, 0.1, 0.0), WARM * 0.8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(stage)
	for w: Array in row.get("windows", []):
		var a := Vector3(w[0], 0.0, w[1]); var b := Vector3(w[2], 0.0, w[3])
		var out := Vector3(w[4], 0.0, w[5])
		for i in int(w[9]):
			# A tall pane is a lobby or a stair and stays lit; an office mostly does not.
			if float(w[8]) < 3.0 and rng.randf() > 0.34: continue
			var at := a.lerp(b, i / maxf(float(w[9]) - 1.0, 1.0)) + out * 0.24
			at.y = float(w[6]) + 0.5 * float(w[8])
			_pane(st, at, Vector3(w[5], 0.0, w[4]).abs() * 0.5 * float(w[7]), Vector3(0.0, 0.5 * float(w[8]), 0.0), ROOM * rng.randf_range(0.015, 0.035) * (0.5 if float(w[8]) > 3.0 else 1.0))
			if float(w[8]) > 3.0 and i % 4 == 1: _lamp(node, at + out * 1.6, 15.0, 4.0)
	var panes := MeshInstance3D.new()
	panes.name = "lamps"
	panes.mesh = st.commit()
	panes.material_override = _glow
	panes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(panes)
	_shown.append(panes)

func _lamp(node: Node3D, at: Vector3, reach: float, power: float) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.omni_range = reach
	l.omni_attenuation = 1.4
	l.light_color = WARM
	l.light_specular = 0.2
	l.visible = false
	node.add_child(l)
	_lights.append(l)
	_power.append(power)

static func _pane(st: SurfaceTool, at: Vector3, u: Vector3, v: Vector3, c: Color) -> void:
	st.set_color(c)
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]: st.add_vertex(at + u * q.x + v * q.y)

## `sun_y`: the sine of the Sun's altitude.
func light(sun_y: float) -> void:
	if _shown.is_empty(): return
	var on := smoothstep(ON, FULL, sun_y)
	for i in _lights.size():
		_lights[i].visible = on > 0.0
		_lights[i].light_energy = _power[i] * on
	for n in _shown: n.visible = on > 0.0
	_glow.albedo_color = Color(on, on, on) * GLOW
