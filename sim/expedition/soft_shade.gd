extends MultiMeshInstance3D

# What stands under her where the light has no one direction: a dark patch under each boot and a wide
# faint one under her body. Strip lights throw no shadow of their own, and without this she hovers.

func _init() -> void:
	name = "SoftShade"
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = 3
	material_override = ShaderMaterial.new()
	material_override.shader = load("res://shaders/expedition/shade.gdshader")
	cast_shadow = SHADOW_CASTING_SETTING_OFF

## `dark` 0 to 1 for the whole of it.
func follow(motion: Explorer.Motion, ground: Precinct, dark: float) -> void:
	visible = dark>.02
	if not visible: return
	var at := motion.pos
	_lay(0,at,ground,Vector2(.95,.80),Vector3.BACK,at.y,.42*dark)
	for i in 2:
		var sole: Transform3D = motion.feet[i].sole
		_lay(i+1,sole*Vector3(0.,0.,.05),ground,Vector2(.24,.42),sole.basis.z,sole.origin.y,.74*dark)

# A patch on the floor under p, fainter and wider the higher p is over it.
func _lay(i: int, p: Vector3, ground: Precinct, size: Vector2, way: Vector3, foot: float, dark: float) -> void:
	var y := ground.height(p.x,p.z)
	var up := maxf(foot-y,0.)
	var z := Vector3(way.x,0.,way.z).normalized()
	var wide := 1.+up*2.5
	var turn := Basis(Vector3.UP.cross(z)*size.x*wide,Vector3.UP,z*size.y*wide)
	multimesh.set_instance_transform(i,Transform3D(turn,Vector3(p.x,y+.004+.0015*i,p.z)))
	multimesh.set_instance_custom_data(i,Color(dark/(1.+up*9.),0.,0.))
