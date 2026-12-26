extends RefCounted

# Who somebody is to look at: a build, a head, hair, clothes and their colours, all drawn from one number, and the mesh
# that makes of them. The parts come from model_sources/people/, in the order of slots its kit.py has.

const MODEL := "res://assets/people/people.glb"
const Moves := preload("res://sim/expedition/people/moves.gd")
const SLOTS := ["skin","face","hair","top","trim","under","bottom","belt","shoe","sole","bag","strap","metal","phone","screen","lining"]
## What the shader takes each slot for: 0 cloth, 1 skin, 2 a face, 3 hair, 4 leather and the like, 5 what gives light.
const KINDS := [1,2,3,0,0,0,0,4,4,4,4,4,4,4,5,0]
## What is only there while somebody holds it, and the number the shader knows it by.
const HELD := {"phone": 1., "cup": 2.}
## What they put down beside them when they sit, with straps that nobody would see then.
const DOWN := {"backpack": -1.}
const STRAP := 11
const SKINS := ["efc8b0","ecc3a8","e0af8f","cf9a78","b67d5b","96603f","744530","583527"]
const HAIRS := ["1d1717","2b1e1a","41291f","5f3d28","86593a","b98b58","d8b985","7a3420"]
const GREYS := ["8f8b88","b9b5b0","d9d5cf","6b6663"]
const IRISES := ["3f281a","4d3422","33251c","6d5232","5d7352","59809a","6f8a94"]
## What goes together: upper garment, its trim, what is under it, lower garment, shoes, bag.
const SETS := [
	["f1ece2","d9cfbf","ffffff","37486b","f3f1ec","8a5a3c"], ["2f4a6d","e9e3d6","f4f1ea","c9b68f","6b4630","6b4630"], ["b9543f","8f3b2d","f3ece0","2f3441","e9e5dd","3a3f4c"],
	["6f8068","55634f","f2ede2","3f3a35","d8d2c6","7c5a3c"], ["d9a441","b98527","fbf6ea","44546f","ffffff","5b6b52"], ["8a93a6","6f788c","ffffff","262b36","2b2b30","2b2b30"],
	["e4d5c3","c9b69e","fffaf2","5b4636","7b5a43","a0714b"], ["a9c1cf","88a5b6","ffffff","e8e2d4","f7f5f0","486072"], ["7b4a5c","5f3646","f1e6e4","33303a","2f2b30","5f3646"],
	["3c4043","e7e4dd","f5f3ee","8b7a62","efece6","59503f"], ["c8cfc0","a4af9b","fdfcf6","53634a","e7e2d6","7a6a50"], ["d98f7c","bd6f5d","fff6ef","4a5160","f6f1ea","8b5b4a"],
	["22354a","b8433a","eceff1","7f8893","e6e6e6","b8433a"], ["efe9dc","2f4a6d","ffffff","6b7f95","ffffff","c7a35c"], ["55708a","3f566c","f7f7f3","c4b7a0","8a6a4c","3f566c"],
	["9c8468","7d674e","f6f1e6","2e3a34","4b3627","4b3627"]]
## Wear for a day out by the sea, each upper with the lowers it goes with. The first list is warm days', the second cool ones'.
const TOPS := {"slight": [["tee","tee_in","shirt","shirt_in","dress","polo"],["jumper","cardigan","jacket","coat","blazer","hoodie"]],
	"broad": [["tee","polo","shirt","shirt_in"],["jumper","hoodie","jacket","blazer","cardigan","coat"]]}
const LOWERS := {"tee": ["straight","slim","shorts"], "tee_in": ["midi","wide","pencil","straight"], "shirt": ["slim","straight","shorts"], "shirt_in": ["midi","wide","pencil","straight"],
	"polo": ["straight","shorts"], "jumper": ["straight","slim","wide"], "hoodie": ["slim","straight"], "jacket": ["slim","straight"], "blazer": ["straight","wide","slim"],
	"cardigan": ["wide","straight","slim"], "coat": ["slim","straight"], "dress": [""]}
const SKIRTS := ["midi","pencil"]
const HAIR := {"slight": ["bob","flowing","tail","bun","curls","crop","swept","wrapped","hat"], "broad": ["crop","swept","crop","swept","curls","thinning","beanie","tail","hat"]}
const HEADS := {"slight": ["head_soft","head_round","head_long"], "broad": ["head_firm","head_lean","head_full"]}

static var _parts := {}

## Everything a crowd is made from. A worker thread may load none of it (Finishes.files).
static func files() -> PackedStringArray:
	return PackedStringArray([MODEL,Moves.FILE,"res://shaders/expedition/folk.gdshader","res://shaders/expedition/folk_ink.gdshader"])

## Read the parts, on the main thread and once.
static func stock() -> void:
	if not _parts.is_empty(): return
	var model := (load(MODEL) as PackedScene).instantiate()
	for build: String in Moves.BUILDS:
		_parts[build] = {}
		var group := model.find_child(build.capitalize(),true,false)
		for node: MeshInstance3D in group.find_children("*","MeshInstance3D",true,false):
			var bones: Skeleton3D = node.get_node(node.skeleton)
			var from := node.mesh.surface_get_arrays(0)
			_parts[build][_name(node.name)] = _read(from,node.skin,bones,HELD.get(_name(node.name),DOWN.get(_name(node.name),0.)))
	model.free()

# Godot numbers a second node of the same name.
static func _name(node: StringName) -> String:
	return str(node).rstrip("0123456789")

static func _read(from: Array, skin: Skin, bones: Skeleton3D, held: float) -> Dictionary:
	var points: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
	var n := points.size()
	var ids: PackedInt32Array = from[Mesh.ARRAY_BONES]
	var shares: PackedFloat32Array = from[Mesh.ARRAY_WEIGHTS]
	var many := ids.size()/n
	var names := PackedByteArray()
	for i in skin.get_bind_count():
		var bone := skin.get_bind_bone(i)
		names.append(bone if bone>=0 else bones.find_bone(skin.get_bind_name(i)))
	var joints := PackedByteArray()
	var weights := PackedByteArray()
	joints.resize(4*n)
	weights.resize(4*n)
	for i in n:
		for k in mini(4,many):
			joints[4*i+k] = names[ids[many*i+k]]
			weights[4*i+k] = roundi(255.*shares[many*i+k])
	var second: PackedVector2Array = from[Mesh.ARRAY_TEX_UV2]
	var slots := PackedByteArray()
	var tone := PackedVector2Array()
	for uv in second:
		slots.append(roundi(uv.x))
		tone.append(Vector2(uv.y,held if held>=0. or slots[-1]!=STRAP else -2.))
	return {"points": points, "normals": from[Mesh.ARRAY_NORMAL], "uv": from[Mesh.ARRAY_TEX_UV], "slots": slots, "tone": tone, "joints": joints, "weights": weights, "indices": from[Mesh.ARRAY_INDEX]}

static func _pick(dice: RandomNumberGenerator, from: Array) -> Variant:
	return from[dice.randi()%from.size()]

## Somebody, from a number. `warm` is how likely they are to have come without a coat.
static func look(seed_: int, warm := .6) -> Dictionary:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([seed_,"folk"])
	var build: String = Moves.BUILDS[dice.randi()%2]
	var age := pow(dice.randf(),1.4)
	var old := age>.72
	var skin: int = dice.randi()%SKINS.size()
	var dark := skin>=5
	var hair: String = _pick(dice,GREYS) if old or age>.6 and dice.randf()<.4 else HAIRS[dice.randi()%(3 if dark else HAIRS.size())]
	var style: String = _pick(dice,HAIR[build])
	if dark and dice.randf()<.45: style = "curls"
	if old and build=="broad" and dice.randf()<.5: style = "thinning"
	if style=="thinning" and not old: style = "crop"
	var top: String = _pick(dice,TOPS[build][0 if dice.randf()<warm else 1])
	if style in ["hat"] and top in ["coat","jacket"]: style = "swept" if build=="broad" else "bob"
	var low: String = _pick(dice,LOWERS[top])
	if build=="broad" and low in SKIRTS: low = "straight"
	if old and low=="shorts": low = "straight"
	var bare := low in ["shorts","midi","pencil",""]
	var shoes: String = "flats" if low in SKIRTS+[""] and dice.randf()<.6 else _pick(dice,["trainers","trainers","loafers","boots"] if not bare else ["trainers","trainers","loafers"])
	var set_: Array = _pick(dice,SETS)
	var parts: Array[String] = [_pick(dice,HEADS[build]),style,"hands",top,shoes]
	if style=="hat": parts.append("bob" if build=="slight" else "crop")
	if style=="beanie" and build=="slight": parts.append("bob")
	if low!="": parts.append(low)
	if bare: parts.append("legs")
	if top in ["tee","tee_in","polo","dress"]: parts.append("arms")
	if low=="shorts" and shoes=="trainers": parts.append("socks")
	if build=="broad" and style!="wrapped" and dice.randf()<.34: parts.append("beard")
	if dice.randf()<(.5 if old else .22): parts.append("glasses")
	if top in ["coat","jacket"] and style!="wrapped" and dice.randf()<.45: parts.append("scarf")
	elif top in ["blazer","coat"] and style!="wrapped" and dice.randf()<.3: parts.append("roll")
	var load_ := dice.randf()
	if load_<.20 and top not in ["coat"] and style not in ["flowing","tail"]: parts.append("backpack")
	elif load_<.48: parts.append("satchel")
	var tall := dice.randfn(1.,.028) if build=="slight" else dice.randfn(1.065,.030)
	var lip := Color(SKINS[skin]).lerp(Color("a8443f"),.42 if build=="slight" else .24)
	var colours := {"skin": SKINS[skin], "face": SKINS[skin], "hair": hair, "top": set_[0], "trim": set_[1], "under": set_[2], "bottom": set_[3], "belt": Color(set_[3]).darkened(.35).to_html(false),
		"shoe": set_[4], "sole": "efebe2" if shoes=="trainers" else "3a302a", "bag": set_[5], "strap": Color(set_[5]).darkened(.22).to_html(false), "metal": _pick(dice,["2a2624","6b4a2c","b9b2a6"]),
		"phone": "17181c", "screen": "cfe3ff", "lining": set_[2]}
	if low in SKIRTS and dice.randf()<.5: colours.belt = colours.bottom
	if top=="dress": colours.belt = colours.trim
	return {"build": build, "parts": parts, "colours": colours, "age": age, "scale": clampf(tall-.02*float(old),.93,1.13), "light": skin<5,
		"eyes": Color(Color(IRISES[dice.randi()%(4 if dark else IRISES.size())]),clampf(dice.randfn(.72 if build=="slight" else .28,.14),.05,1.)),
		"brows": Color(Color(hair).darkened(.18),clampf(dice.randfn(.35 if build=="slight" else .72,.15),.1,1.)),
		"lips": Color(lip,clampf((age-.42)*1.6,0.,1.)),
		"mouth": dice.randfn(13.6 if build=="slight" else 17.,.7), "cast": Vector4(dice.randfn(17.8 if build=="slight" else 16.,.5),dice.randfn(17.4 if build=="slight" else 13.4,.8)-2.6*age,dice.randf_range(.1,1.2),dice.randf()*.9 if build=="broad" and dice.randf()<.5 else 0.)}

## One mesh of everything they have on, with what they may take in their hand. Call it on any thread once stock() is done.
static func mesh(who: Dictionary) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var tone := PackedVector2Array()
	var colours := PackedColorArray()
	var joints := PackedByteArray()
	var weights := PackedByteArray()
	var indices := PackedInt32Array()
	var paint: Array[Color] = []
	for i in SLOTS.size():
		var c := Color(who.colours[SLOTS[i]])
		c.a = KINDS[i]/255.
		paint.append(c)
	for id: String in who.parts+HELD.keys():
		var part: Dictionary = _parts[who.build][id]
		var from := points.size()
		points.append_array(part.points)
		normals.append_array(part.normals)
		uv.append_array(part.uv)
		tone.append_array(part.tone)
		joints.append_array(part.joints)
		weights.append_array(part.weights)
		for slot in part.slots as PackedByteArray: colours.append(paint[slot])
		for k in part.indices as PackedInt32Array: indices.append(from+k)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = tone
	arrays[Mesh.ARRAY_CUSTOM0] = joints
	arrays[Mesh.ARRAY_CUSTOM1] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	var flags := Mesh.ARRAY_CUSTOM_RGBA8_UNORM<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT|Mesh.ARRAY_CUSTOM_RGBA8_UNORM<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
	var thinned := ImporterMesh.new()
	thinned.add_surface(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},null,"",flags)
	thinned.generate_lods(60.,25.,[])
	var out := thinned.get_mesh()
	# The joints move it, which only the shader knows of.
	out.custom_aabb = AABB(Vector3(-.7,-.05,-1.),Vector3(1.4,1.95,1.7))
	return out

## The one material everybody wears.
static func material() -> ShaderMaterial:
	var out := ShaderMaterial.new()
	out.shader = load("res://shaders/expedition/folk.gdshader")
	var line := ShaderMaterial.new()
	line.shader = load("res://shaders/expedition/folk_ink.gdshader")
	var picture := ImageTexture.create_from_image(load(Moves.FILE))
	for mat: ShaderMaterial in [out,line]:
		mat.set_shader_parameter("moves",picture)
		mat.set_shader_parameter("moves_size",picture.get_size())
	out.next_pass = line
	return out

## A body to put in a scene. Its origin is the floor under it and it faces +z.
static func body(who: Dictionary, made: ArrayMesh, mat: ShaderMaterial) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.mesh = made
	out.material_override = mat
	for key in ["eyes","brows","lips"]:
		var c: Color = who[key]
		out.set_instance_shader_parameter(key,Vector4(c.r,c.g,c.b,c.a))
	out.set_instance_shader_parameter("cast",who.cast)
	out.set_instance_shader_parameter("mouth",who.mouth)
	return out
