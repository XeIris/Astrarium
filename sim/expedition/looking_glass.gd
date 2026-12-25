extends MeshInstance3D

# A mirror that shows what is before it, her too: an eye as far behind it as the viewer is before it looks out
# through it as through a window. It is drawn every other frame, and only while somebody can see it: further
# off it gives way to the polished finish it hangs on, which has the room's probe.

const NEAR := 8.
const FINE := 300.

var wide := Vector2.ONE
var _port: SubViewport
var _eye: Camera3D
var _mat := ShaderMaterial.new()
var _on := false

func _init(size: Vector2, shader: Shader) -> void:
	wide = size
	name = "Glass"
	var quad := QuadMesh.new()
	quad.size = size
	mesh = quad
	_mat.shader = shader
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _ready() -> void:
	_port = SubViewport.new()
	_port.size = Vector2i(wide*FINE)
	_port.use_hdr_2d = true
	_port.positional_shadow_atlas_size = 0
	# A picture a fifth as wide as the screen needs no more of a shape than this.
	_port.mesh_lod_threshold = 4.
	_port.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_eye = Camera3D.new()
	_port.add_child(_eye)
	add_child(_port)
	_mat.set_shader_parameter("seen",_port.get_texture())
	# Whoever places the camera has done so by then.
	process_priority = 900

func _process(_dt: float) -> void:
	var from := get_viewport().get_camera_3d()
	var p := global_transform.affine_inverse()*from.global_position if from!=null else Vector3.ZERO
	visible = p.z>.03 and p.length()<NEAR
	var on := visible and get_parent_node_3d().is_visible_in_tree() and _seen(from)
	if on and not _on:
		_eye.environment = from.environment.duplicate() if from.environment!=null else null
		if _eye.environment!=null: _eye.environment.ssao_enabled = false
	_on = on
	if not on or Engine.get_process_frames()%2==1: return
	_port.render_target_update_mode = SubViewport.UPDATE_ONCE
	_eye.global_transform = global_transform.orthonormalized()*Transform3D(Basis(Vector3.UP,PI),Vector3(p.x,p.y,-p.z))
	_eye.set_frustum(wide.y,Vector2(p.x,-p.y),p.z,40.)

func _seen(from: Camera3D) -> bool:
	for x in 3:
		for y in 4:
			if from.is_position_in_frustum(global_transform*Vector3(wide.x*(.5*x-.5),wide.y*(y/3.-.5),0.)): return true
	return false
