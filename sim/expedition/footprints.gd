class_name Footprints
extends RefCounted

# Where her boots have pressed: one quad a print, relit as relief in the ground's own
# shading (shaders/surface/bootprint.gdshader). No wind takes them, so a save keeps them.

const SHADER := preload("res://shaders/surface/bootprint.gdshader")
const KEPT := 1200
const LONG := .335
const WIDE := .150
const LIFT := .006

var node := MultiMeshInstance3D.new()
## [x, z, yaw], left boots negative in `sides`. Oldest first.
var marks := PackedFloat32Array()
var sides := PackedByteArray()
var _mat := ShaderMaterial.new()
var _drawn := -1
var _made := 0

func _init() -> void:
	node.name = "Footprints"
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := PlaneMesh.new()
	quad.size = Vector2(WIDE,LONG)
	_mat.shader = SHADER
	quad.material = _mat
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = quad
	many.instance_count = KEPT
	many.visible_instance_count = 0
	node.multimesh = many
	# The prints run far past any one of them.
	node.custom_aabb = AABB(Vector3(-2000.,-400.,-2000.),Vector3(4000.,800.,4000.))

func press(sole: Transform3D, left: bool) -> void:
	var p := sole*Vector3(0.,0.,.060)
	marks.append_array([p.x,p.z,atan2(sole.basis.z.x,sole.basis.z.z)])
	sides.append(1 if left else 0)
	_made += 1
	if sides.size()>KEPT:
		marks = marks.slice(3)
		sides = sides.slice(1)

func draw(sun: Vector3, ground: Regolith) -> void:
	_mat.set_shader_parameter("uSun",sun)
	if _drawn==_made: return
	var many := node.multimesh
	# Only the new ones, unless a load or a full book moved them all.
	var from := sides.size()-(_made-_drawn) if _drawn>=0 and _made<=KEPT else 0
	for i in range(maxi(from,0),sides.size()):
		var x := marks[i*3]
		var z := marks[i*3+1]
		var slope := ground.slope(Vector3(x,0.,z))
		var up := Vector3(-slope.x,1.,-slope.y).normalized()
		var ahead := Vector3(sin(marks[i*3+2]),0.,cos(marks[i*3+2])).slide(up).normalized()
		many.set_instance_transform(i,Transform3D(Basis(up.cross(ahead),up,ahead),Vector3(x,ground.height(x,z)+LIFT,z)))
		many.set_instance_custom_data(i,Color(1. if sides[i]==1 else -1.,fposmod(x*7.3+z*3.1,1.),0.,0.))
	many.visible_instance_count = sides.size()
	_drawn = _made

func capture() -> Array:
	var out := []
	for i in sides.size():
		out.append([snappedf(marks[i*3],.001),snappedf(marks[i*3+1],.001),snappedf(marks[i*3+2],.001),int(sides[i])])
	return out

func restore(rows: Array) -> void:
	marks.clear()
	sides.clear()
	for row: Array in rows:
		marks.append_array([float(row[0]),float(row[1]),float(row[2])])
		sides.append(int(row[3]))
	_made = sides.size()
	_drawn = -1

## "" or what is wrong with a saved book of them.
static func error(rows: Variant) -> String:
	if not rows is Array or rows.size()>KEPT: return "her footprints are malformed"
	for row in rows:
		if not row is Array or row.size()!=4 or not row.all(Expedition._number) or row[3] not in [0,1]: return "a footprint is malformed"
	return ""
