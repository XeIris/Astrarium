class_name Country
extends RefCounted

# The Crescent's open country: the grid of heights and woods baked by model_sources/campus/island.py,
# read by whatever stands or drives on it, and drawn from the same numbers by country.gdshader.
# Asked in the terrace's metres. Never written once read, so a worker thread may ask it too.

const FILE := "res://assets/campus/island.elev"
## Squares of the grid along a side of each piece that is drawn.
const PIECE := 25

static var _held: Country = null

var size := Vector2i.ZERO
var step := 64.
var tall := PackedFloat32Array()
var cover := PackedByteArray()
## How open the water there is to the swell.
var swell := PackedByteArray()
## The terrace's metres to metres east and south of the grid's north-pointing first corner.
var into := Transform3D.IDENTITY

static func held() -> Country:
	if _held==null: _held = Country.new()
	return _held

static func release() -> void:
	_held = null

func _init() -> void:
	var f := FileAccess.open(FILE,FileAccess.READ)
	var head := f.get_buffer(24)
	size = Vector2i(head.decode_s32(4),head.decode_s32(8))
	step = head.decode_float(20)
	var corner := Vector2(head.decode_float(12),head.decode_float(16))
	tall = f.get_buffer(size.x*size.y*4).to_float32_array()
	cover = f.get_buffer(size.x*size.y*4)
	swell = f.get_buffer(size.x*size.y)
	var out := Transform3D(Basis(Crescent.bearing(90.),Vector3.UP,Crescent.bearing(180.)).orthonormalized(),Crescent.at(corner.x,corner.y))
	into = out.affine_inverse()

## Height of the ground, or of the sea's floor, in the triangles it is drawn with.
func at(p: Vector2) -> float:
	var q := into*Vector3(p.x,0.,p.y)
	var g := Vector2(clampf(q.x/step,0.,size.x-1.001),clampf(-q.z/step,0.,size.y-1.001))
	var i := Vector2i(g)
	var f := g-Vector2(i)
	var n := i.y*size.x+i.x
	# Each square is cut from its north-west to its south-east corner.
	if f.x+f.y<=1.: return tall[n]+f.x*(tall[n+1]-tall[n])+f.y*(tall[n+size.x]-tall[n])
	return tall[n+size.x+1]+(1.-f.x)*(tall[n+size.x]-tall[n+size.x+1])+(1.-f.y)*(tall[n+1]-tall[n+size.x+1])

## How wooded it is, 0 to 1.
func woods(p: Vector2) -> float:
	var q := into*Vector3(p.x,0.,p.y)
	var i := Vector2i(clampi(roundi(q.x/step),0,size.x-1),clampi(roundi(-q.z/step),0,size.y-1))
	return cover[4*(i.y*size.x+i.x)]/255.

## All of it that stands out of the water, in pieces small enough to leave out behind her. `sea` is told
## how deep it lies.
func draw(mat: ShaderMaterial, sea: ShaderMaterial) -> Node3D:
	var heights := ImageTexture.create_from_image(Image.create_from_data(size.x,size.y,false,Image.FORMAT_RF,tall.to_byte_array()))
	mat.set_shader_parameter("tall",heights)
	sea.set_shader_parameter("tall",heights)
	var open_ := ImageTexture.create_from_image(Image.create_from_data(size.x,size.y,false,Image.FORMAT_R8,swell))
	sea.set_shader_parameter("open_",open_)
	mat.set_shader_parameter("open_",open_)
	# The map's metres to the grid's texture.
	var g := Transform3D(Basis.from_scale(Vector3(1./(step*size.x),1.,-1./(step*size.y))),Vector3(.5/size.x,0.,.5/size.y))*into
	sea.set_shader_parameter("country_x",Vector3(g.basis.x.x,g.basis.z.x,g.origin.x))
	sea.set_shader_parameter("country_z",Vector3(g.basis.x.z,g.basis.z.z,g.origin.z))
	mat.set_shader_parameter("covers",ImageTexture.create_from_image(Image.create_from_data(size.x,size.y,false,Image.FORMAT_RGBA8,cover)))
	mat.set_shader_parameter("step_",step)
	var out := Node3D.new()
	out.name = "Country"
	out.transform = into.affine_inverse()
	var sheet := _sheet()
	for j in ceili(float(size.y-1)/PIECE):
		for i in ceili(float(size.x-1)/PIECE):
			var lo := INF
			var hi := -INF
			for b in range(j*PIECE,mini((j+1)*PIECE,size.y-1)+1,2):
				for a in range(i*PIECE,mini((i+1)*PIECE,size.x-1)+1,2):
					var y := tall[b*size.x+a]
					lo = minf(lo,y)
					hi = maxf(hi,y)
			if hi<Crescent.WATER-4.: continue
			var node := MeshInstance3D.new()
			node.mesh = sheet
			node.material_override = mat
			node.position = Vector3(i,0.,-j)*PIECE*step
			node.set_instance_shader_parameter("corner",Vector2(i,j)*PIECE)
			node.custom_aabb = AABB(Vector3(0.,lo-60.,-PIECE*step),Vector3(PIECE*step,hi-lo+120.,PIECE*step))
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			out.add_child(node)
	return out

func _sheet() -> ArrayMesh:
	var points := PackedVector3Array()
	var index := PackedInt32Array()
	for j in PIECE+1:
		for i in PIECE+1:
			points.append(Vector3(i,0.,-j)*step)
			if i==0 or j==0: continue
			var n := j*(PIECE+1)+i
			var sw := n-PIECE-2
			index.append_array([sw,n-1,n-PIECE-1,n-PIECE-1,n-1,n])
	var rows := []
	rows.resize(Mesh.ARRAY_MAX)
	rows[Mesh.ARRAY_VERTEX] = points
	rows[Mesh.ARRAY_INDEX] = index
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,rows)
	return out
