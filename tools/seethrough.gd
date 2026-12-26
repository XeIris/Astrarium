extends SceneTree

# Whether anything the campus draws can be seen through: a surface whose back is toward whoever looks is not drawn, so a cup
# made without its inside, or one turned inside out, shows what is beyond it. Rays come at each model from every side that
# someone on foot or in a tram sees it from, and what they meet first has to face them. Models are read without their textures.
#
#   Godot --headless --path . --script res://tools/seethrough.gd [-- only=air_ rays=9000]

const DIRS := ["res://assets/campus/props/", "res://assets/campus/town/"]
## How much of a piece's back must show before it counts, m2.
const LEAST := .05
const EYE := 1.6
## Models whose backs nobody can come to see, and why.
const HIDDEN := {
	"car_ceiling": "the train's, behind its skin", "car_nose": "", "car_lining_l": "", "car_lining_r": "", "car_skin_l": "the lining is behind it", "car_skin_r": "", "car_roof": "", "car_face": "", "car_shade": "",
	"motor_body": "a car's body is lined by its cabin, and a cabin is seen from inside", "motor_cabin": "", "motor_door": "", "motor_shade": "", "motor_wheel": "",
	"hatch_body": "", "hatch_cabin": "", "hatch_door": "", "hatch_shade": "", "hatch_wheel": "", "city_body": "", "city_cabin": "", "city_shade": "", "city_wheel": "",
	"van_body": "", "van_cabin": "", "van_shade": "", "van_wheel": "", "van_crew": "", "coach_body": "", "coach_cabin": "", "coach_shade": "", "coach_wheel": "",
	"tram_body": "within tram_skin", "tram_body_end": "", "tram_glass": "", "tram_glass_end": "", "tram_leaf_glass": "",
	"air_paint_a": "the airliner is inside it", "air_paint_b": "", "air_paint_c": "", "air_paint_d": "", "air_paint_e": "",
	"room_downlight": "let into a ceiling",
}

## What still shows a little of its back, low down and in its own dark.
const LEFT := {"beds": "under the soil", "car_b": "within the wheel arches", "moon_car": "within the wheels", "grille": "down in the paving"}

var only := ""
var rays := 6000

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="): only = a.trim_prefix("only=")
		if a.begins_with("rays="): rays = int(a.trim_prefix("rays="))
	var both := two_sided()
	var rows: Array[Dictionary] = []
	for dir: String in DIRS:
		for file in ResourceLoader.list_directory(dir):
			if file.ends_with(".glb") and file.begins_with(only): rows.append(look(dir+file, both))
	var bad := 0
	for row in rows:
		var over: bool = not row.pieces.is_empty() and not HIDDEN.has(row.id) and not LEFT.has(row.id)
		bad += int(over)
		if not over: continue
		row.pieces.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.area > b.area)
		for it: Dictionary in row.pieces.slice(0, 4): print("FAIL %-18s %7.3f m2 of %-14s %3d%% backs, near %s, %s across" % [row.id, it.area, it.mat, it.share*100.0, it.at.snapped(Vector3.ONE*.01), it.size.snapped(Vector3.ONE*.01)])
		if row.pieces.size() > 4: print("     %-18s and %d more" % [row.id, row.pieces.size()-4])
	print("SEETHROUGH DONE models=%d failures=%d" % [rows.size(), bad])
	quit(1 if bad > 0 or rows.is_empty() else 0)

# The finishes that are drawn from both sides.
func two_sided() -> Dictionary:
	var out := {}
	for area: String in [""]+Finishes.AREAS+[Finishes.CARS]:
		var table := Finishes.table(area)
		for id: String in table:
			var row: Dictionary = table[id]
			if row.has("light"): continue
			var path: String = Finishes.SHADERS+str(row.get("shader", "finish"))+".gdshader"
			if FileAccess.get_file_as_string(path).get_slice(";", 1).contains("cull_disabled"): out[id] = true
	return out

func look(path: String, both: Dictionary) -> Dictionary:
	var scene: Node = (load(path) as PackedScene).instantiate()
	var out := {"id": path.get_file().get_basename(), "pieces": []}
	# A town's model holds two, for near and for further off.
	for it: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var faces := PackedVector3Array()
		var mats := PackedStringArray()
		for s in it.mesh.get_surface_count():
			var arrays := it.mesh.surface_get_arrays(s)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var mat := it.mesh.surface_get_material(s)
			var name_ := mat.resource_name if mat != null else ""
			for i: int in arrays[Mesh.ARRAY_INDEX]: faces.append(it.transform*points[i])
			for i in arrays[Mesh.ARRAY_INDEX].size()/3: mats.append(name_)
		if not mats.is_empty(): _walk_round(out, faces, mats, both, path.contains("/town/"))
	scene.free()
	return out

func _walk_round(out: Dictionary, faces: PackedVector3Array, mats: PackedStringArray, both: Dictionary, buried: bool) -> void:
	var tree := TriangleMesh.new()
	tree.create_from_faces(faces)
	var box := AABB(faces[0], Vector3.ZERO)
	for p in faces: box = box.expand(p)
	var reach := box.size.length()+1.0
	# As much of each face is looked at as there is of it.
	var sum := PackedFloat32Array()
	var all := 0.0
	for i in mats.size():
		all += (faces[3*i+1]-faces[3*i]).cross(faces[3*i+2]-faces[3*i]).length()
		sum.append(all)
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	# What each look ends on: [its face, whether that is a back].
	var ends: Array[Vector2i] = []
	var planes := {}
	for k in rays:
		var i := mini(sum.bsearch(dice.randf()*all), mats.size()-1)
		var u := dice.randf()
		var v := dice.randf()
		if u+v > 1.0:
			u = 1.0-u
			v = 1.0-v
		var p := faces[3*i]+(faces[3*i+1]-faces[3*i])*u+(faces[3*i+2]-faces[3*i])*v
		var turn := dice.randf()*TAU
		# From below by someone on the ground, if it is over their head.
		var up := dice.randf_range(-.95 if k%2 == 1 and p.y > EYE+.3 else -.12, .8)
		var far := reach if up > -.12 else minf(reach, (p.y-EYE)/-up)
		var from := Vector3(cos(turn)*sqrt(1.0-up*up), up, sin(turn)*sqrt(1.0-up*up))
		# Not from within the hollow of a house.
		if up <= -.12 and not range(8).any(func(q: int) -> bool: return tree.intersect_ray(p+from*far, Vector3(cos(PI*(q+.3)/4.0), .02, sin(PI*(q+.3)/4.0)).normalized()).is_empty()): continue
		var hit := tree.intersect_ray(p+from*far, -from)
		if hit.is_empty() or buried and hit.position.y < -.005: continue
		var back := _back(faces, hit.face_index, -from) and not both.has(mats[hit.face_index])
		if back:
			if planes.is_empty(): for f in mats.size(): _on_plane(planes, faces, f)
			back = not _faced(planes, faces, hit.face_index, hit.position)
			# Or just beyond it, as a tray's bottom lies on what it stands on.
			var next := tree.intersect_ray(hit.position-from*.00005, -from)
			if back and not next.is_empty() and next.position.distance_to(hit.position) < .002: back = _back(faces, next.face_index, -from)
		ends.append(Vector2i(hit.face_index, int(back)))
	if not ends.any(func(e: Vector2i) -> bool: return e.y == 1): return
	# Piece by piece: a piece of which mostly the back is seen has no side for who looks at it.
	var corner := PackedInt32Array()
	var piece := _pieces(faces, corner)
	var seen := {}
	for e in ends:
		var key := piece[e.x]
		if not seen.has(key): seen[key] = [0, 0, mats[e.x], AABB(faces[3*e.x], Vector3.ZERO)]
		seen[key][e.y] += 1
		if e.y == 1: seen[key][3] = (seen[key][3] as AABB).expand((faces[3*e.x]+faces[3*e.x+1]+faces[3*e.x+2])/3.0)
	for key: int in seen:
		var row: Array = seen[key]
		var area: float = .5*all*row[1]/ends.size()
		# Fewer than that is a look down the gap between two sheets.
		if row[1] < 5 or row[1] < row[0] or area < LEAST: continue
		out.pieces.append({"mat": row[2], "area": area, "share": float(row[1])/(row[0]+row[1]), "at": (row[3] as AABB).get_center(), "size": (row[3] as AABB).size})

# Whether another face lies in the same plane at that spot and looks the other way, so that it is the one which is seen.
static func _faced(planes: Dictionary, faces: PackedVector3Array, f: int, at: Vector3) -> bool:
	var n := (faces[3*f+2]-faces[3*f]).cross(faces[3*f+1]-faces[3*f]).normalized()
	var way := Vector3i((-n*50.0).round())
	var off := roundi(-n.dot(at)*500.0)
	for k: int in [off-1, off, off+1]:
		for g: int in planes.get([way, k], []):
			var a := faces[3*g]
			var u := faces[3*g+1]-a
			var v := faces[3*g+2]-a
			var w := at-a
			var c := u.cross(v)
			var s := w.cross(v).dot(c)/c.length_squared()
			var t := u.cross(w).dot(c)/c.length_squared()
			if s > -.02 and t > -.02 and s+t < 1.02 and absf(w.dot(c))/c.length() < .0006: return true
	return false

static func _on_plane(planes: Dictionary, faces: PackedVector3Array, f: int) -> void:
	var c := (faces[3*f+2]-faces[3*f]).cross(faces[3*f+1]-faces[3*f])
	if c.length_squared() < 1e-14: return
	var n := c.normalized()
	var key := [Vector3i((n*50.0).round()), roundi(n.dot(faces[3*f])*500.0)]
	if not planes.has(key): planes[key] = PackedInt32Array()
	planes[key].append(f)

# Which piece each face belongs to: faces that share a corner are one.
static func _pieces(faces: PackedVector3Array, corner: PackedInt32Array) -> PackedInt32Array:
	var up := PackedInt32Array()
	var at := {}
	corner.resize(faces.size())
	for i in faces.size():
		var key := Vector3i((faces[i]*2000.0).round())
		if not at.has(key):
			at[key] = up.size()
			up.append(up.size())
		corner[i] = at[key]
	for i in range(0, faces.size(), 3):
		for k in [1, 2]:
			var a := corner[i]
			var b := corner[i+k]
			while up[a] != a:
				up[a] = up[up[a]]
				a = up[a]
			while up[b] != b:
				up[b] = up[up[b]]
				b = up[b]
			if a != b: up[maxi(a, b)] = mini(a, b)
	var out := PackedInt32Array()
	out.resize(faces.size()/3)
	for i in out.size():
		var a := corner[3*i]
		while up[a] != a: a = up[a]
		out[i] = a
	return out

# Godot's faces are wound clockwise to who sees them.
static func _back(faces: PackedVector3Array, i: int, way: Vector3) -> bool:
	return (faces[3*i+2]-faces[3*i]).cross(faces[3*i+1]-faces[3*i]).dot(way) > 0.0
