extends RefCounted

# What grows on the campus and what is laid between: trees and bushes with their far pictures, the
# turf's blades, hedges, walks and kerbs, lamp posts and the green's armillary sphere.
# The models are model_sources/campus/scenery_props.py's, the tiles scenery.py's.

const Masonry := preload("res://sim/expedition/masonry.gd")
## Its own finishes (Finishes) and models (assets/campus/props/).
const FINISHES := {
	"green_leaf": {"shader": "leaf", "map": "green_leaves", "tint": "556b35", "through": "6f8232"},
	"green_fine": {"shader": "leaf", "map": "green_leaves", "tint": "667a3c", "through": "7f8a3c", "sway": .035},
	"green_needle": {"shader": "leaf", "map": "green_leaves", "tint": "3e5538", "through": "2c3c1a", "sway": .008, "edge_on": .16},
	"green_far": {"shader": "far", "map": "green_far"},
	"green_bark": {"bends": true, "map": "green_bark", "tile": 1.1, "tint": "5b4d40", "gloss": .94, "spec": .25},
	"green_birch": {"bends": true, "map": "green_bark", "tile": 1.1, "tint": "7a7469", "gloss": .88, "relief": .5, "spec": .08},
	"green_lawn": {"shader": "lawn", "map": "green_turf"},
	"green_tuft": {"shader": "tuft", "map": "green_clover"},
	"green_gravel": {"shader": "walk", "map": "green_gravel"},
	"green_sea": {"shader": "sea", "map": "green_ripple", "sun_dir": Campus.SUN},
	"green_sky": {"shader": "sky", "map": "green_sky", "sun_dir": Campus.SUN},
	"green_hedge": {"shader": "hedge", "map": "green_hedge"},
	"green_sprig": {"shader": "leaf", "map": "green_leaves", "tint": "4b6330", "through": "6d7f30", "sway": .004},
	"green_litter": {"map": "plaster", "tint": "7d6233", "gloss": .8, "vary": .55, "spec": .2},
	"green_rock": {"map": "green_rock", "tile": 2.6, "tint": "6f6860", "gloss": .88, "spec": .3},
	"green_granite": {"map": "stone", "tint": "938e86", "tile": .9, "depth": 1.1, "gloss": .74, "vary": .10, "grime": .16, "drift": .07},
	"green_joint": {"map": "concrete", "tint": "4c4842", "gloss": .95},
	"green_bronze": {"map": "brushed", "tint": "9a7746", "gloss": .44, "metal": 1., "grime": .35, "drift": .16, "bare": ["b98f52",.6], "rubbed": .26},
	"green_patina": {"map": "concrete", "tint": "4d6a5c", "gloss": .86, "tile": .9, "drift": .14},
	"green_post": {"map": "paint", "tint": "2e3437", "gloss": .50, "bare": ["7d8184",.35], "grime": .12},
}
const PROPS: Array[String] = ["tree_a","tree_a_mid","tree_b","tree_b_mid","tree_c","tree_c_mid","spruce_a","spruce_b","shrub_a","fringe","kerb","plinth","armillary",
	"lamp_post","boulder_a","boulder_b","boulder_c"]

## Plants: the side of the square each is painted in (FRAMES in scenery_props.py), its pictures on the
## green_far tile, the colour of its leaves there, and how near its middle anyone gets, m: a trunk, or a spruce's skirts.
const KINDS := {
	"tree_a": {"frame": 7.1, "cells": [0,1,14], "tint": Color("475a35"), "stem": .20},
	"tree_b": {"frame": 6.8, "cells": [2,3,13], "tint": Color("445631"), "stem": .20},
	"tree_c": {"frame": 8.4, "cells": [4,5], "tint": Color("56673a"), "stem": .20},
	"spruce_a": {"frame": 6.8, "cells": [6,7,15], "tint": Color("354a32"), "stem": .42},
	"spruce_b": {"frame": 5.4, "cells": [8,9], "tint": Color("394d35"), "stem": .42},
	"shrub_a": {"frame": 2.6, "cells": [10,11,12], "tint": Color("53633a"), "stem": 0.},
}
## The steepest a tree stands on, as a rise in a metre, and how far its foot is in the ground, m. On more, a spruce's
## skirts would be buried on the uphill side.
const STEEP := .55
const SUNK := .10
## Metres from the eye at which a model gives way to its coarser self and that to its picture.
const NEAR := 30.
const FAR := 64.

## The campus being built, whose models and finishes these are (Campus._light).
static var campus: WeakRef = null

static func _model(id: String) -> ArrayMesh:
	return campus.get_ref().models[id]

static func _finish(id: String) -> Material:
	return campus.get_ref().finishes[id]

## The second and third tiles of the shaders that lay more than one. Only on the main thread, which may load.
static func skins(finishes: Dictionary) -> void:
	var tile := func(id: String) -> Texture2D: return load(Finishes.DIR+id+".webp")
	for id: String in ["green_lawn","bed"]:
		finishes[id].set_shader_parameter("clover",tile.call("green_clover_a"))
		finishes[id].set_shader_parameter("clover_weave",tile.call("green_clover_n"))
	finishes.green_lawn.set_shader_parameter("stones",tile.call("green_gravel_a"))
	finishes.green_tuft.set_shader_parameter("weave",tile.call("green_turf_n"))
	finishes.green_gravel.set_shader_parameter("slow",tile.call("green_turf_n"))
	for id: String in ["land","country"]:
		finishes[id].set_shader_parameter("sward",tile.call("green_turf_a"))
		finishes[id].set_shader_parameter("sward_weave",tile.call("green_turf_n"))
		finishes[id].set_shader_parameter("shingle",tile.call("green_gravel_a"))

## Trees with their feet at `feet`, of whichever kinds the ground favours. Each is a model near by, a coarser
## one farther off, which is also what casts its shadow, and beyond that a picture.
static func grove(feet: Array[Vector3], seed_: int, scale := Vector2(.85,1.25)) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var out := Node3D.new()
	out.name = "Trees"
	var far := Thicket.new()
	for p in feet:
		# Kinds keep together, as they were planted.
		var favour := sin(p.x*.047+1.3)+sin(p.z*.039+p.x*.013)+rng.randf_range(-1.1,1.1)
		var id := "tree_a" if favour>-.35 else ("tree_b" if favour>-1.4 else "tree_c")
		var big := rng.randf_range(scale.x,scale.y)
		var at := Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(big,big*rng.randf_range(.92,1.10),big)),p)
		stand(id,at,out,0.,NEAR,GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		stand(id+"_mid",at,out,0.,NEAR,GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
		stand(id+"_mid",at,out,NEAR,FAR)
		far.add(id,at,FAR,rng)
	out.add_child(far.node(_finish("green_far")))
	return out

## One plant as the model `id`, seen between `from` and `to` metres.
static func stand(id: String, at: Transform3D, into: Node3D, from: float, to: float, shadow := GeometryInstance3D.SHADOW_CASTING_SETTING_ON) -> void:
	var node := MeshInstance3D.new()
	node.name = "Plant"
	node.mesh = _model(id)
	node.transform = at
	node.visibility_range_begin = from
	node.visibility_range_end = to
	node.cast_shadow = shadow
	into.add_child(node)

## Plants as pictures of themselves, one card each, all in one draw.
class Thicket:
	var data := PackedFloat32Array()

	## `near` is how close a model stands in for it, m, or 0.
	func add(id: String, at: Transform3D, near: float, rng: RandomNumberGenerator) -> void:
		var kind: Dictionary = KINDS[id]
		var x: float = at.basis.x.length()*kind.frame
		var y: float = at.basis.y.length()*kind.frame
		var tone := rng.randf_range(.78,1.18)
		var warm := rng.randf_range(-.10,.14)
		var c: Color = kind.tint.srgb_to_linear()
		var cells: Array = kind.cells
		data.append_array([x,0.,0.,at.origin.x,0.,y,0.,at.origin.y,0.,0.,x,at.origin.z,
			c.r*tone*(1.+warm),c.g*tone,c.b*tone*(1.-warm),1.,cells[rng.randi()%cells.size()],near,0.,0.])

	func node(mat: Material) -> MultiMeshInstance3D:
		var card := ArrayMesh.new()
		var rows := []
		rows.resize(Mesh.ARRAY_MAX)
		rows[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-.5,0.,-.5),Vector3(.5,0.,.5),Vector3(-.5,1.,-.5),Vector3(.5,1.,.5)])
		rows[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP,Vector3.UP,Vector3.UP,Vector3.UP])
		rows[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0.,1.),Vector2(1.,1.),Vector2(0.,0.),Vector2(1.,0.)])
		rows[Mesh.ARRAY_INDEX] = PackedInt32Array([0,2,1,1,2,3])
		card.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,rows)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.use_custom_data = true
		many.mesh = card
		many.instance_count = data.size()/20
		many.buffer = data
		var out := MultiMeshInstance3D.new()
		out.name = "Far"
		out.multimesh = many
		out.material_override = mat
		out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return out

## One mesh at each of `at`, a draw to every `cell` metres so that what is behind or far off is left out.
static func strew(mesh: Mesh, at: Array[Transform3D], name_: String, into: Node3D, cell := 24., end := 0., mat: Material = null, shadow := false) -> void:
	var cells := {}
	for t in at: cells.get_or_add(Vector2i((Vector2(t.origin.x,t.origin.z)/cell).round()),[]).append(t)
	for key: Vector2i in cells:
		var rows: Array = cells[key]
		var data := PackedFloat32Array()
		data.resize(rows.size()*12)
		var k := 0
		for t: Transform3D in rows:
			for i in 3:
				data[k] = t.basis.x[i]
				data[k+1] = t.basis.y[i]
				data[k+2] = t.basis.z[i]
				data[k+3] = t.origin[i]
				k += 4
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = mesh
		many.instance_count = rows.size()
		many.buffer = data
		var node := MultiMeshInstance3D.new()
		node.name = name_
		node.multimesh = many
		node.material_override = mat
		node.visibility_range_end = end
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		into.add_child(node)

## The blades and flowers of a lawn round the eye (tuft.gdshader), standing at `level`.
static func blades(lawn: Rect2, plinth: Rect2, level: float, into: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var mat: ShaderMaterial = _finish("green_tuft")
	mat.set_shader_parameter("lawn",Vector4(lawn.position.x,lawn.position.y,lawn.end.x,lawn.end.y))
	mat.set_shader_parameter("plinth",Vector4(plinth.get_center().x,plinth.get_center().y,plinth.size.x*.5,plinth.size.y*.5))
	mat.set_shader_parameter("level",level)
	for row: Array in [["Blades",_tuft(rng),11000],["Flowers",_daisy(),520]]:
		var data := PackedFloat32Array()
		data.resize(row[2]*16)
		for i: int in row[2]:
			data[i*16] = 1.
			data[i*16+5] = 1.
			data[i*16+10] = 1.
			for k in range(12,16): data[i*16+k] = rng.randf()
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = row[1]
		many.instance_count = row[2]
		many.buffer = data
		var node := MultiMeshInstance3D.new()
		node.name = row[0]
		node.multimesh = many
		node.material_override = mat
		# They are placed by the shader, so say where they may be.
		node.custom_aabb = AABB(Vector3(lawn.position.x,level,lawn.position.y),Vector3(lawn.size.x,.2,lawn.size.y))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		into.add_child(node)

static func _flat(points: Array[Vector3], tones: Array[Color]) -> ArrayMesh:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	var where := PackedVector3Array(points)
	var plan := PackedVector2Array()
	var high := PackedVector2Array()
	for p in points:
		plan.append(Vector2(p.x,p.z))
		high.append(Vector2(p.y,0.))
	data[Mesh.ARRAY_VERTEX] = where
	data[Mesh.ARRAY_TEX_UV] = plan
	data[Mesh.ARRAY_TEX_UV2] = high
	data[Mesh.ARRAY_COLOR] = PackedColorArray(tones)
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return out

static func _tuft(rng: RandomNumberGenerator) -> ArrayMesh:
	var points: Array[Vector3] = []
	var tones: Array[Color] = []
	for k in 6:
		var a := TAU*k/6.+rng.randf()
		var foot := Vector3(cos(a),0.,sin(a))*rng.randf_range(.004,.045)
		var wide := Vector3(-sin(a+.7),0.,cos(a+.7))*rng.randf_range(.0026,.0044)
		var tip := foot*1.2+Vector3(cos(a),0.,sin(a))*rng.randf_range(.006,.024)+Vector3.UP*rng.randf_range(.6,1.)
		var tone := Color(1.,1.,1.) if k%3 else Color(1.18,1.08,.82)
		points.append_array([foot-wide,foot+wide,tip])
		tones.append_array([tone,tone,tone])
	return _flat(points,tones)

static func _daisy() -> ArrayMesh:
	var points: Array[Vector3] = []
	var tones: Array[Color] = []
	var add := func(a: Vector3, b: Vector3, c: Vector3, tone: Color) -> void:
		points.append_array([a,b,c])
		tones.append_array([tone,tone,tone])
	add.call(Vector3(-.0010,0.,0.),Vector3(.0010,0.,0.),Vector3(0.,.98,0.),Color(.13,.20,.06,0.))
	for k in 9:
		var a := TAU*k/9.
		var out := Vector3(cos(a),0.,sin(a))
		var side := Vector3(-sin(a),0.,cos(a))*.0030
		add.call(Vector3(0.,.98,0.),out*.0118+side+Vector3.UP*(1.04+.03*(k%2)),out*.0118-side+Vector3.UP*(1.04+.03*(k%2)),Color(.78,.77,.73,0.))
	for k in 5:
		var a := TAU*k/5.
		var b := TAU*(k+1)/5.
		add.call(Vector3(0.,1.12,0.),Vector3(cos(a)*.0036,1.05,sin(a)*.0036),Vector3(cos(b)*.0036,1.05,sin(b)*.0036),Color(.72,.46,.05,0.))
	return _flat(points,tones)

# Add a model to what a place is built of, `to` where it stands.
static func _pour(id: String, to: Transform3D, out: Masonry) -> void:
	var mesh := _model(id)
	var turn := Transform3D(to.basis.orthonormalized(),Vector3.ZERO)
	for i in mesh.get_surface_count():
		var batch := out.batch(mesh.surface_get_material(i).resource_name)
		var rows := mesh.surface_get_arrays(i)
		var first := batch.points.size()
		batch.points.append_array(to*(rows[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		batch.normals.append_array(turn*(rows[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		batch.tangents.append_array(rows[Mesh.ARRAY_TANGENT])
		batch.uvs.append_array(rows[Mesh.ARRAY_TEX_UV])
		batch.tints.append_array(rows[Mesh.ARRAY_COLOR])
		for k: int in rows[Mesh.ARRAY_INDEX]: batch.index.append(first+k)

static func posts(feet: Array[Vector3], out: Masonry) -> void:
	for p in feet: _pour("lamp_post",Transform3D(Basis.IDENTITY,p),out)

## An armillary sphere of bronze bands on its stand, `r` its radius.
static func armillary(c: Vector3, r: float, out: Masonry) -> void:
	_pour("armillary",Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*r/1.25),c),out)

## A strip of gravel from a to b, its top at the level of the grass beside it.
static func path(a: Vector2, b: Vector2, half: float, y: float, out: Masonry) -> void:
	var side := (b-a).normalized().orthogonal()*half
	var batch := out.batch("green_gravel")
	var long := a.distance_to(b)
	for s: float in [-1.,1.]:
		var first := batch.points.size()
		for k: Vector2 in [Vector2(0.,0.),Vector2(1.,0.),Vector2(1.,1.),Vector2(0.,1.)]:
			var q := a.lerp(b,k.x)+side*s*k.y
			batch.corner(Vector3(q.x,y,q.y),Vector3.UP,Vector3.RIGHT,Vector2(k.x*long,half*(1.-k.y)))
		batch.face(first,first+1,first+2,Vector3.UP)
		batch.face(first,first+2,first+3,Vector3.UP)

## Granite edging along both sides of each walk, a metre to a stone, open where another walk crosses.
static func kerbs(walks: Array, y: float, into: Node3D) -> void:
	var at: Array[Transform3D] = []
	for walk: Dictionary in walks:
		var along: Vector2 = (walk.to-walk.from).normalized()
		var side := along.orthogonal()
		var n := roundi(walk.from.distance_to(walk.to))
		var step: float = walk.from.distance_to(walk.to)/n
		for s: float in [-1.,1.]:
			for i in n:
				var p: Vector2 = walk.from+along*step*(i+.5)+side*s*(walk.half+.06)
				if walks.any(func(w: Dictionary) -> bool: return w!=walk and Geometry2D.get_closest_point_to_segment(p,w.from,w.to).distance_to(p)<w.half+.1): continue
				at.append(Transform3D(Basis(Vector3(along.x,0.,along.y)*step,Vector3.UP,Vector3(-along.y,0.,along.x)),Vector3(p.x,y,p.y)))
	strew(_model("kerb"),at,"Kerb",into,24.,80.)

## Leaves that have come down round each tree.
static func litter(feet: Array[Vector3], y: float, into: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var tints := PackedColorArray()
	for i in 46:
		var a := rng.randf()*TAU
		var c := Vector3(cos(a),0.,sin(a))*(.25+2.7*rng.randf()**.8)
		var turn := Basis(Vector3.UP,rng.randf()*TAU)*Basis(Vector3.RIGHT,rng.randfn()*.28)
		var big := rng.randf_range(.030,.052)
		var tone := Color(1.,1.,rng.randf())
		var n := (turn*Vector3.UP).normalized()
		# A leaf folded along its rib.
		var ring := [Vector3(0.,0.,-1.),Vector3(.52,.16,-.15),Vector3(0.,0.,1.),Vector3(-.52,.16,-.15)]
		for k: int in [0,1,2,0,2,3]:
			points.append(c+turn*(ring[k]*big)+Vector3.UP*.012)
			normals.append(n)
			uvs.append(Vector2(c.x+ring[k].x*big,c.z+ring[k].z*big))
			tints.append(tone)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_TEX_UV] = uvs
	data[Mesh.ARRAY_COLOR] = tints
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var at: Array[Transform3D] = []
	for p in feet:
		for k in 2: at.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU)*Basis.from_scale(Vector3(1.,1.,1.)*rng.randf_range(.7,1.25)),Vector3(p.x,y,p.z)))
	strew(mesh,at,"Litter",into,16.,30.,_finish("green_litter"))

## Sprigs along the hedges among `blocks`, which are boxes of a finish that has "hedge" in its name.
static func fringes(blocks: Array[Dictionary], ground: float, into: Node3D) -> void:
	var at: Array[Transform3D] = []
	for b in blocks:
		if not str(b.mat).contains("hedge"): continue
		var box: AABB = b.box
		var turned := box.size.x>box.size.z
		var long := maxf(box.size.x,box.size.z)
		var n := maxi(1,roundi(long/2.))
		var high := (box.end.y-ground)/1.2
		for i in n:
			var c := box.get_center()
			var off := -long*.5+long*(i+.5)/n
			var flip := -1. if i%2 else 1.
			var wide := minf(box.size.x,box.size.z)/.9
			var turn := Basis(Vector3(0.,0.,-wide*flip),Vector3(0.,high,0.),Vector3(long/n*.5*flip,0.,0.)) if turned else Basis(Vector3(wide*flip,0.,0.),Vector3(0.,high,0.),Vector3(0.,0.,long/n*.5*flip))
			at.append(Transform3D(turn,Vector3(c.x+(off if turned else 0.),ground,c.z+(0. if turned else off))))
	strew(_model("fringe"),at,"Fringe",into,16.,36.)

## Boulders along a shore: where the ground, whose heights are `tall` over `rect`, passes the water.
static func boulders(rect: Rect2, grid: Vector2i, tall: PackedFloat32Array, water: float, count: int, rng: RandomNumberGenerator, into: Node3D) -> void:
	var at := {"boulder_a": [], "boulder_b": [], "boulder_c": []}
	var step := rect.size/Vector2(grid.x-1,grid.y-1)
	var edge := PackedInt32Array()
	for i in tall.size():
		if tall[i]>water-.9 and tall[i]<water+1.6 and i%grid.x>0 and i%grid.x<grid.x-1: edge.append(i)
	if edge.is_empty(): return
	for i in count:
		var k := edge[rng.randi()%edge.size()]
		var p := rect.position+Vector2(k%grid.x+rng.randf_range(-.4,.4),k/grid.x+rng.randf_range(-.4,.4))*step
		var big := .35+1.5*rng.randf()**2.6
		var id: String = at.keys()[rng.randi()%3]
		at[id].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU)*Basis(Vector3.RIGHT,rng.randfn()*.22)*Basis.from_scale(Vector3(big,big*rng.randf_range(.8,1.2),big)),Vector3(p.x,tall[k]-.06*big,p.y)))
	for id: String in at:
		var rows: Array[Transform3D] = []
		rows.assign(at[id])
		strew(_model(id),rows,"Boulder",into,40.,190.)
