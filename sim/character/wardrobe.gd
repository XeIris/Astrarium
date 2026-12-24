extends RefCounted

# The figure under a head, and every outfit cut for it. All of them share one skeleton
# in one barefoot bind pose, so changing clothes never touches the pose.

const FIGURE := "res://assets/character/foundation.glb"
const GARMENTS := "res://assets/character/wardrobe.glb"
const FIBRE := "res://shaders/character/foundation.gdshader"
const CLOTH := "res://shaders/character/cloth.gdshader"
const GLASS := "res://shaders/character/visor.gdshader"
const MAPS := "res://assets/character/%s_%s.png"
const Head := preload("res://sim/character/head.gd")
const FINISH := {"Tape":1, "Bound":1, "Alloy":2, "Brass":2, "Glove":3, "Hide":3,
	"Rubber":4, "Crepe":4, "Skin":5, "Nail":5, "Knit":6, "Glass":7,
	"Dome":3, "Crest":3, "Seal":2, "Liner":4}
## The helmet's own opaque parts. They come off together, with the glass.
const HELMET := ["Dome","Liner","Crest","Seal"]
const EYES := 1.578
# Height of the foot inside a boot. The bare figure stands this much lower.
const FOOTBED := .034

var figure: Node3D
var clothes: Node3D
var skeleton: Skeleton3D
var outfits: Array[String] = []
var materials := {}
var cloths: Array[ShaderMaterial] = []
## Everything the studio's split comparison cuts.
var split: Array[ShaderMaterial] = []

## Dress `head`'s model. The model's origin is at the eyes.
func _init(head: Head) -> void:
	for id in Head.BUST: head.model.get_node(id).hide()
	figure = (load(FIGURE) as PackedScene).instantiate()
	head.model.add_child(figure)
	figure.position.y = FOOTBED-EYES
	skeleton = figure.get_node("Terrace/Skeleton3D")
	clothes = Node3D.new()
	clothes.name = "Clothes"
	head.model.add_child(clothes)
	clothes.position.y = -EYES
	var shader: Shader = load(CLOTH)
	var garments := (load(GARMENTS) as PackedScene).instantiate()
	for node: MeshInstance3D in garments.find_children("*","MeshInstance3D"):
		_sew(node,shader)
	garments.free()
	_skin(load(FIBRE))

func _sew(node: MeshInstance3D, shader: Shader) -> void:
	var src: StandardMaterial3D = node.mesh.surface_get_material(0)
	var id := str(src.resource_name)
	var fit := str(node.name).trim_suffix(id)
	if fit not in outfits:
		outfits.append(fit)
		var group := Node3D.new()
		group.name = fit
		clothes.add_child(group)
		group.position.y = FOOTBED
	node.owner = null
	node.reparent(clothes.get_node(fit),false)
	node.owner = clothes
	node.skeleton = node.get_path_to(skeleton)
	var mat := ShaderMaterial.new()
	var rgb := src.albedo_color
	if id=="Visor":
		mat.shader = load(GLASS)
		mat.set_shader_parameter("base",Vector3(rgb.r,rgb.g,rgb.b))
		materials[str(node.name)] = mat
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return
	mat.shader = shader
	mat.set_shader_parameter("base",Vector3(rgb.r,rgb.g,rgb.b))
	mat.set_shader_parameter("finish",FINISH.get(id,0))
	mat.set_shader_parameter("eye_height",EYES)
	mat.set_shader_parameter("folds",load(MAPS%["folds",fit.to_lower()]))
	mat.set_shader_parameter("flexed",load(MAPS%["flex",fit.to_lower()]))
	materials[str(node.name)] = mat
	cloths.append(mat)
	node.material_override = mat
	split.append(mat)
	var tint: Color = rgb.darkened(.62).lerp(Color("2a1a26"),.45)
	mat.next_pass = Head.ink(tint,false,.0008 if id in ["Skin","Nail"] else .0011)
	mat.next_pass.set_shader_parameter("keep",1.)
	mat.next_pass.set_shader_parameter("cloth",true)
	split.append(mat.next_pass)

func _skin(shader: Shader) -> void:
	var shell := skeleton.get_node("Figure") as MeshInstance3D
	for i in shell.mesh.get_surface_count():
		var id := shell.mesh.surface_get_material(i).resource_name
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("eye_height",EYES-FOOTBED)
		mat.set_shader_parameter("fabric",["Skin","Jersey","Binding","Elastic"].find(id))
		shell.set_surface_override_material(i,mat)
		split.append(mat)
		mat.next_pass = Head.ink(Color("7a3b38") if id=="Skin" else Color("1d1825"))
		mat.next_pass.set_shader_parameter("keep",-1.)
		split.append(mat.next_pass)
		materials["Figure"+id] = mat

## Show one outfit, or none for the bare figure.
func show(outfit: String) -> void:
	for id in outfits: clothes.get_node(id).visible = id==outfit
	figure.visible = outfit==""

## Put the helmet on or take it off, for whichever outfit has one.
func helmet(on: bool) -> void:
	for node in shells()+panes(): node.visible = on

## The helmet's opaque parts, and its glass.
func shells() -> Array: return _parts(HELMET)
func panes() -> Array: return _parts(["Visor"])

## The helmet by itself, off her head, with its sun shield down. Its parts share the worn
## one's paint and `materials` lists the shield, so it takes the same light and trim.
func spare() -> Node3D:
	var out := Node3D.new()
	if not materials.has("Shield"):
		materials.Shield = panes()[0].material_override.duplicate()
		materials.Shield.set_shader_parameter("shield",1.)
	out.name = "Helmet"
	for node: MeshInstance3D in shells()+panes():
		var part := MeshInstance3D.new()
		part.name = node.name
		part.mesh = node.mesh
		part.material_override = materials.Shield if node in panes() else node.material_override
		part.cast_shadow = node.cast_shadow
		out.add_child(part)
	return out

## Glass casts no shadow, so from inside the helmet it is taken off every camera's layer.
func glaze(on: bool) -> void:
	for node: MeshInstance3D in panes(): node.layers = 1 if on else 0

func _parts(ids: Array) -> Array:
	var out := []
	for fit in outfits:
		for id: String in ids:
			var node := clothes.get_node_or_null(fit+"/"+fit+id)
			if node!=null: out.append(node)
	return out

## Bend the fold maps and swing the loose cloth with the rig.
func hang(closed: PackedFloat32Array, tight: PackedFloat32Array, drape: PackedVector3Array) -> void:
	for mat in cloths:
		mat.set_shader_parameter("bend",closed)
		for layer: ShaderMaterial in [mat,mat.next_pass]:
			layer.set_shader_parameter("drape",drape)
			layer.set_shader_parameter("tight",tight)
