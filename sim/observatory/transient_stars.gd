class_name TransientStars
extends RefCounted

# The naked-eye sky's visitors: whatever Transients holds on the Observatory's date, drawn as
# the catalogue's stars are (BrightStars' shader, flux scale and colours). It stands beside
# them in the orrery's world and is seen when they are.

## The catalogue's own floor.
const FAINTEST := 8.0
const ROOM := 8

var node: MultiMeshInstance3D = null
var count := 0
var _wait := 0.0

func update(stage, jd: float, dt: float) -> void:
	var stars: BrightStars = stage.bright_stars
	if stars == null or not is_instance_valid(stars.node):
		clear()
		return
	_wait -= dt
	if _wait <= 0.0:
		_wait = 0.2
		_fill(stage, stars, Transients.at(jd, "V").filter(func(t): return float(t.m) < FAINTEST))
	if node != null: node.visible = count > 0 and stars.node.visible

func _fill(stage, stars: BrightStars, list: Array) -> void:
	count = mini(list.size(), ROOM)
	if count == 0: return
	if node == null: _make(stage)
	node.material_override = stars.material
	var mm := node.multimesh
	mm.visible_instance_count = count
	for i in count:
		var t: Dictionary = list[i]
		var d := EarthFrame.to_scene(t.dir)
		mm.set_instance_color(i, Stellar.blackbody_color(clampf(float(t.teff), 2000.0, 40000.0)))
		mm.set_instance_custom_data(i, Color(d.x, d.y, d.z, SkyModel.STAR_FLUX * pow(10.0, -0.4 * (float(t.m) - SkyModel.STAR_FLUX_MAG))))

func _make(stage) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = ROOM
	for i in ROOM: mm.set_instance_transform(i, Transform3D.IDENTITY)
	node = MultiMeshInstance3D.new()
	node.name = "TransientStars"
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-1e6, -1e6, -1e6), Vector3(2e6, 2e6, 2e6))
	stage.pipe.world_root.add_child(node)

func clear() -> void:
	count = 0
	_wait = 0.0
	if is_instance_valid(node): node.queue_free()
	node = null
