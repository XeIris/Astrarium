extends RefCounted

# Terrace's head: its meshes, their paint and the expression keys. The studios and the
# game build it the same way. `sketch` holds the first study of the face, kept for the
# portrait studio's comparison.

const MODEL := "res://assets/character/terrace.glb"
const STROKES := "res://assets/character/strokes.glb"
const FRINGE_DEPTH := "res://assets/character/fringe_depth.png"
const SURFACE := "res://shaders/character/portrait.gdshader"
const FACE_SHADER := "res://shaders/character/face.gdshader"
const INK := "res://shaders/character/ink.gdshader"
const ORAL := {"Cavity":17,"Teeth":18,"Tongue":19,"LipReturn":20}
# Parts of the head that carry a line, with its colour.
const LINED := {"Hair":Color("1c1522"),"Fringe":Color("1c1522"),"Face":Color("7a3b38"),"Ears":Color("7a3b38")}
const FACE_PARTS := {"Face":1,"Sclera":2,"Iris":3,"Brow":8,"Liner":11,"Umber":12,
	"Crease":13,"Mouth":14,"Waterline":16}
const KINDS := {"Face":1,"Sclera":2,"Iris":3,"Neck":4,"Rib":5,"Piping":6,"Stud":6,
	"Ears":7,"Brow":8,"Hair":9,"Fringe":9,"Pin":6,"Lining":10,"Canvas":10,"Edge":10}
# The bust's own collar. A full figure wears an outfit instead.
const BUST := ["Neck","Rib","Piping","Lining","Canvas","Edge"]
# Offset on the curved iris surface in portrait drawing units (0.76 mm).
const IRIS_LIFT := 1.75

var model: Node3D
var materials := {}
var controls := {}
var nodes: Array[MeshInstance3D] = []
## What turns with the head.
var moving: Array[MeshInstance3D] = []
var sketch := {}
var painted := {}
var refined := true
var lids := Vector2.ZERO

func _init() -> void:
	model = (load(MODEL) as PackedScene).instantiate()
	var surface: Shader = load(SURFACE)
	var face: Shader = load(FACE_SHADER)
	var details := (load(STROKES) as PackedScene).instantiate()
	for node: MeshInstance3D in model.find_children("*","MeshInstance3D"):
		nodes.append(node)
		var mat := ShaderMaterial.new()
		mat.shader = surface
		var src: StandardMaterial3D = node.mesh.surface_get_material(0)
		var rgb := src.albedo_color
		mat.set_shader_parameter("base",Vector3(rgb.r,rgb.g,rgb.b))
		var id := str(node.name)
		mat.set_shader_parameter("part",KINDS.get(id,0))
		materials[id] = mat
		node.material_override = mat
		var lock := id in ["Hair","Fringe"]
		if LINED.has(id): mat.next_pass = ink(LINED[id],lock,.0005 if lock else .0009)
		if id=="Face": mat.next_pass.set_shader_parameter("face",true)
		if id in FACE_PARTS:
			sketch[id] = [node.mesh,mat]
			var replacement := details.get_node_or_null(id) as MeshInstance3D
			var paint := ShaderMaterial.new()
			paint.shader = face
			paint.set_shader_parameter("part",FACE_PARTS[id])
			paint.set_shader_parameter("hair_depth",load(FRINGE_DEPTH))
			paint.next_pass = mat.next_pass
			painted[id] = [replacement.mesh if replacement else node.mesh,paint]
	# These parts share the portrait origin, behind the lip aperture.
	for id in ORAL:
		var node: MeshInstance3D = details.get_node(id)
		node.hide()
		node.owner = null
		node.reparent(model,false)
		var mat := ShaderMaterial.new()
		mat.shader = face
		mat.set_shader_parameter("part",ORAL[id])
		node.material_override = mat
		materials[id] = mat
		nodes.append(node)
	for node in nodes:
		if str(node.name) not in BUST: moving.append(node)
	details.free()
	select(true)

static func ink(tint: Color, hair_part := false, width := .0011) -> ShaderMaterial:
	var line := ShaderMaterial.new()
	line.shader = load(INK)
	line.set_shader_parameter("ink",Vector3(tint.r,tint.g,tint.b))
	line.set_shader_parameter("width",width)
	line.set_shader_parameter("hair",hair_part)
	return line

## Swap between the painted face and the first study.
func select(enabled: bool) -> void:
	refined = enabled
	var parts := painted if refined else sketch
	# Shape indices belong to the mesh, not its node. Resolve by name
	# on swap so an expression survives a change of line topology.
	controls.clear()
	for node in nodes:
		var id := str(node.name)
		if parts.has(id):
			node.mesh = parts[id][0]
			node.material_override = parts[id][1]
			materials[id] = node.material_override
		for i in node.get_blend_shape_count():
			var key := str(node.mesh.get_blend_shape_name(i))
			if not controls.has(key): controls[key] = []
			controls[key].append([node,i])

func set_key(key: String, amount: float) -> void:
	for entry: Array in controls[key]:
		var weight := amount
		# Both lids follow a vertical glance. Let the blink take over
		# at closure while the iris holds its aim under the lid.
		var lid: bool = entry[0].name in [&"Face",&"Waterline",&"Liner",&"Crease",&"Umber"]
		if lid and (key in ["LookUp","LookDown"] or (refined and key=="Smile")):
			weight *= 1.-minf(lids.x,lids.y)
		entry[0].set_blend_shape_value(entry[1],weight)

# Offset of the hair tips across, up and forward, in portrait units.
func sway(id: String, amount: Vector3) -> void:
	materials[id].set_shader_parameter("sway",amount)
	if materials[id].next_pass: materials[id].next_pass.set_shader_parameter("sway",amount)

static func blink(t: float, at: float) -> float:
	return smoothstep(at-.098,at,t)*(1.-smoothstep(at+.025,at+.16,t))

## Eyes and mouth in one call. `aim` is right and down, -1 to 1.
func express(aim: Vector2, shut: Vector2, smile: float, focus: float) -> void:
	lids = shut
	set_key("BlinkL",shut.x)
	set_key("BlinkR",shut.y)
	set_key("LookLeft",maxf(-aim.x,0.))
	set_key("LookRight",maxf(aim.x,0.))
	set_key("LookUp",maxf(-aim.y,0.))
	set_key("LookDown",maxf(aim.y,0.))
	set_key("Smile",smile)
	set_key("Focus",focus)
	for id: String in FACE_PARTS:
		var mat: ShaderMaterial = materials[id]
		mat.set_shader_parameter("blink",shut)
		mat.set_shader_parameter("look_x",aim.x)
		mat.set_shader_parameter("look_y",aim.y)
		mat.set_shader_parameter("smile",smile)
		# Ease off the lift when following a downward glance.
		mat.set_shader_parameter("iris_lift",IRIS_LIFT*(1.-.56*maxf(0.,aim.y)))
