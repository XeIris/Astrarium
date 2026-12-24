class_name LightSensor
extends RefCounted

# A light sensor she sets down: sunlight on a level plate, written down every half hour
# of the world's clock. It sees the Sun over the ground as surveyed, so a ridge or the
# craft that brought it can end its day early. Metres in the walk's frame (Regolith).

const EVERY := 1800.
const KEPT := 3000
const HEAD := .62
## Sunlight at 1 AU, W/m² (IAU 2015 nominal total solar irradiance).
const SOLAR := 1361.
const PLATE := {"white": "e8e6e0", "gold": "c79a45", "dark": "20242c", "steel": "9aa3ad"}

var id := ""
var at := Vector2.ZERO
var yaw := 0.
## Flight coordinate time it began, s, and when it last wrote.
var since := 0.
var last := 0.
## [seconds since `since`, W/m²], oldest first.
var log: Array = []
var sky: Skyline = null

## Sunlight on the plate now, W/m². `flux` is the star's, in units of the Earth's.
func reading(sun: Vector3, flux: float, disc: float) -> float:
	return SOLAR*flux*maxf(0.,sun.normalized().y)*sky.seen(sun,disc)

func survey(ground: Regolith) -> void:
	sky = Skyline.new(ground,at,HEAD)

func begin(now: float, sun: Vector3, flux: float, disc: float) -> void:
	since = now
	last = now
	log = [[0.,reading(sun,flux,disc)]]

## Everything due between the last frame and this one. The Sun's way across a long frame
## is taken as an arc, so a time-lapse writes what a slow watch would.
func advance(now: float, from: Vector3, sun: Vector3, before: float, flux: float, disc: float) -> void:
	while last+EVERY<=now and log.size()<KEPT:
		last += EVERY
		var u := clampf((last-before)/maxf(now-before,.001),0.,1.)
		log.append([last-since,reading(from.normalized().slerp(sun.normalized(),u),flux,disc)])

func capture() -> Dictionary:
	return {"id": id, "kind": "light", "at": [at.x,at.y], "yaw": yaw, "since": since, "last": last, "log": log.duplicate(true)}

static func restored(s: Dictionary) -> LightSensor:
	var out := LightSensor.new()
	out.id = s.id
	out.at = Vector2(s.at[0],s.at[1])
	out.yaw = float(s.yaw)
	out.since = float(s.since)
	out.last = float(s.last)
	out.log = (s.log as Array).duplicate(true)
	return out

## "" or what is wrong with a saved one.
static func error(s: Variant) -> String:
	if not s is Dictionary: return "an instrument is malformed"
	for key in s:
		if key not in ["id","kind","at","yaw","since","last","log"]: return "an instrument has an unknown field \"%s\"" % str(key)
	if s.get("kind")!="light" or not s.get("id") is String or s.id=="": return "an instrument is of a kind this game does not have"
	if not s.get("at") is Array or s.at.size()!=2 or not s.at.all(Expedition._number): return "an instrument does not say where it stands"
	for key in ["yaw","since","last"]:
		if not Expedition._number(s.get(key)): return "an instrument's %s is malformed" % key
	if s.last<s.since: return "an instrument's clock runs backward"
	if not s.get("log") is Array or s.log.is_empty() or s.log.size()>KEPT: return "an instrument's record is malformed"
	var before := -1.
	for row in s.log:
		if not row is Array or row.size()!=2 or not row.all(Expedition._number) or row[0]<=before or row[1]<0.: return "an instrument's record is malformed"
		before = row[0]
	return ""

static func paint(coat: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(PLATE[coat])
	mat.metallic = {"gold": .35, "steel": .5}.get(coat,0.)
	mat.roughness = {"gold": .62, "steel": .45, "dark": .5}.get(coat,.6)
	return mat

## The instrument itself: three legs, a housing with a gold lid, and the plate on its mast.
static func model() -> Node3D:
	var out := Node3D.new()
	out.name = "LightSensor"
	var part := func(mesh: Mesh, coat: String, place: Transform3D) -> void:
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.transform = place
		node.material_override = paint(coat)
		out.add_child(node)
	var box := func(size: Vector3) -> BoxMesh:
		var m := BoxMesh.new()
		m.size = size
		return m
	var rod := func(r: float, h: float) -> CylinderMesh:
		var m := CylinderMesh.new()
		m.top_radius = r
		m.bottom_radius = r
		m.height = h
		m.radial_segments = 20
		return m
	for i in 3:
		var turn := Basis(Vector3.UP,TAU*i/3.)
		var lean := turn*Basis(Vector3.RIGHT,-.52)
		part.call(rod.call(.009,.30),"steel",Transform3D(lean,turn*Vector3(0.,.13,.155)))
		part.call(rod.call(.035,.012),"steel",Transform3D(Basis.IDENTITY,turn*Vector3(0.,.006,.228)))
	part.call(box.call(Vector3(.24,.11,.18)),"white",Transform3D(Basis.IDENTITY,Vector3(0.,.30,0.)))
	part.call(box.call(Vector3(.25,.012,.19)),"gold",Transform3D(Basis.IDENTITY,Vector3(0.,.361,0.)))
	part.call(box.call(Vector3(.15,.05,.004)),"dark",Transform3D(Basis.IDENTITY,Vector3(0.,.305,.091)))
	part.call(rod.call(.010,.24),"steel",Transform3D(Basis.IDENTITY,Vector3(0.,.48,0.)))
	# The sleeve her glove closes on is as thick as a ladder's rail.
	part.call(rod.call(.019,.13),"dark",Transform3D(Basis.IDENTITY,Vector3(0.,.47,0.)))
	part.call(rod.call(.062,.018),"white",Transform3D(Basis.IDENTITY,Vector3(0.,.602,0.)))
	part.call(rod.call(.047,.006),"dark",Transform3D(Basis.IDENTITY,Vector3(0.,.614,0.)))
	return out
