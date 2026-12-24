class_name CloudVeil
extends RefCounted

# Cloud drawn over a site when something says what the weather is (an event's run): `depth` is the optical depth
# towards the Sun, `usual` the layer's own, `drift` how far the wind has carried it, in the shader's units.

var depth := 0.0
var usual := 0.0
var drift := Vector2.ZERO
var mesh: MeshInstance3D = null
var mat: ShaderMaterial = null

func clear() -> void:
	depth = 0.0
	usual = 0.0

func dispose() -> void:
	clear()
	if is_instance_valid(mesh): mesh.free()
	mesh = null
	mat = null

## After the sky is lit: `day` is LocalView.daylight, `shade` the Moon's shadow over the zenith (1 for none).
func update(local: LocalView, sun_l: Vector3, day: float, shade: float) -> void:
	var on := usual > 0.0 or depth > 0.02
	if not on:
		if mesh != null: mesh.visible = false
		return
	if mesh == null:
		mat = ShaderMaterial.new()
		mat.shader = load("res://shaders/observatory/cloud_veil.gdshader")
		mat.render_priority = LocalView.ORDER.sun + 1
		mesh = MeshInstance3D.new()
		mesh.name = "cloud_veil"
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = 48
		s.rings = 24
		mesh.mesh = s
		mesh.material_override = mat
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.custom_aabb = AABB(Vector3.ONE * -4.0e6, Vector3.ONE * 8.0e6)
		local.root.add_child(mesh)
	mesh.visible = true
	mat.set_shader_parameter("uSunDir", sun_l)
	mat.set_shader_parameter("uTau", depth)
	mat.set_shader_parameter("uMean", usual)
	mat.set_shader_parameter("uDrift", drift)
	# By eye: a grey a little brighter than the blue it hides, dimming with the light.
	var up := smoothstep(-0.12, 0.25, sun_l.y) * day
	mat.set_shader_parameter("uLight", Vector3(0.50, 0.53, 0.58) * up)
	mat.set_shader_parameter("uSilver", 1.0 if shade > 0.2 else shade * 5.0)
	# In the shadow the cloud's underside is lit from beyond it, low and warm.
	mat.set_shader_parameter("uGlow", Vector3(0.30, 0.19, 0.09) * (1.0 - smoothstep(0.0, 0.02, shade)))
