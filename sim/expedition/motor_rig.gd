class_name MotorRig
extends Node3D

# One car as it is drawn: its body on four wheels that turn, and, near enough to see into, the cabin, the glass, the
# wheel and its screens. Further off a dark pane stands in for all of that.

## The driver's door's hinge, and how far it opens.
const HINGE := Vector3(-.812,.30,-.728)
const SWING := 1.05
## The colours a car may be.
const TINTS := ["motor_paint","motor_paint_b","motor_paint_c","motor_paint_d"]
## What a car of the towns' streets wears: the accents of town_near.gdshaderinc, in their order.
const STREET := "motor_street_%d"
## And the number plate each carries.
const PLATES := ["motor_plate","motor_plate_b","motor_plate_c","motor_plate_d"]
## What a lamp's finish changes to when it is lit.
const LIT := {"motor_head": "motor_head_lit", "motor_tail": "motor_tail_lit", "motor_blink_l": "motor_blink_lit", "motor_blink_r": "motor_blink_lit", "motor_lamp": "motor_lamp_lit"}
## A turn signal's period, s.
const BLINK := .74
## Its live screens: what each shows, the middle of its glass, how far that is turned up and to the left, its size
## and its pixels.
const SCREENS := {
	"motor": [["dash",Vector3(-.37,1.02,-.519),.21,0.,Vector2(.26,.10),Vector2i(520,200)],["guide",Vector3(0.,.93,-.499),.26,-.17,Vector2(.24,.15),Vector2i(560,350)]],
	"coach": [["dash",Vector3(-.58,1.3053,-3.0441),.349,0.,Vector2(.30,.11),Vector2i(546,200)],
		["route",Vector3(0.,2.37,-3.121),0.,PI,Vector2(1.30,.22),Vector2i(1040,176)],["onward",Vector3(-.55,2.235,-1.879),0.,0.,Vector2(.55,.18),Vector2i(660,216)]],
}
## The minibus's passenger doors: where they meet, half a leaf, how far each comes out and then goes along.
const LEAVES := [-.10,.29325,.11,.575]

var campus: Campus
var door := 0.
var _parts := {}
var _wheels: Array[Node3D] = []
var _helm: Node3D = null
var _glow: OmniLight3D = null
var _leaf: Node3D = null
# The minibus's two leaves, front then rear.
var _leaves: Array[Node3D] = []
var _near := false
var _shows: Array[MeshInstance3D] = []
var _kind := "motor"
# Where each finish that changes is: [instance, surface] by name, and what each shows now.
var _skins := {}
var _worn := {}
var _beat := 0.
var _tint := ""
var _plate := ""

func _init(for_: Campus, car: Motorcar) -> void:
	campus = for_
	_kind = car.kind
	name = car.id.replace(":","_")
	_tint = TINTS[absi(hash(car.id))%TINTS.size()]
	_plate = PLATES[TINTS.find(_tint)]
	var own := Towns.held().coloured(car.id) if Motorpool.town(car.id) else -1
	if own>=0: _tint = STREET % own
	_part("body")
	_part("shade",self,false)
	_part("door")
	if _parts.has("door"): _parts.door.position = HINGE
	for i in 2 if _kind=="coach" else 0:
		var leaf := Node3D.new()
		add_child(leaf)
		_leaves.append(leaf)
		_part("leaf",leaf)
	for i in 4:
		var hub := Node3D.new()
		add_child(hub)
		_wheels.append(hub)
		var it := _part("wheel",hub,false)
		if it!=null and i%2==1: it.rotation.y = PI

func _part(id: String, into: Node3D = self, shadow := true) -> MeshInstance3D:
	# What a car has none of its own of is the runabout's.
	var mesh: Mesh = campus.models.get(_kind+"_"+id)
	if mesh==null and _kind!="coach": mesh = campus.models.get("motor_"+id)
	if mesh==null: return null
	var it := MeshInstance3D.new()
	it.mesh = mesh
	it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	into.add_child(it)
	_parts[id] = it
	for i in mesh.get_surface_count():
		var made := mesh.surface_get_material(i)
		if made==null or not (made.resource_name in ["motor_paint","motor_plate"] or LIT.has(made.resource_name)): continue
		if not _skins.has(made.resource_name): _skins[made.resource_name] = []
		_skins[made.resource_name].append([it,i])
	if _kind!="coach":
		_wear("motor_paint",_tint,true)
		_wear("motor_plate",_plate,true)
	return it

# Show finish `to` wherever the models say `from`.
func _wear(from: String, to: String, again := false) -> void:
	if not again and _worn.get(from,from)==to: return
	_worn[from] = to
	var mat: Material = campus.finishes.get(to)
	for spot: Array in _skins.get(from,[]): (spot[0] as MeshInstance3D).set_surface_override_material(spot[1],mat)

func _open_up() -> void:
	_part("cabin",self,false)
	_part("panes",self,false)
	_leaf = Node3D.new()
	_leaf.position = HINGE
	add_child(_leaf)
	_part("door_pane",_leaf,false)
	for leaf in _leaves: _shows.append(_part("leaf_pane",leaf,false))
	_helm = Node3D.new()
	add_child(_helm)
	_part("helm",_helm,false)
	for row: Array in SCREENS["coach" if _kind=="coach" else "motor"]: _screen(row)
	if _kind!="coach": return
	# The strips' light, as one lamp between them.
	_glow = OmniLight3D.new()
	_glow.position = Vector3(0.,2.05,.4)
	_glow.omni_range = 4.2
	_glow.omni_attenuation = 1.2
	_glow.light_color = Color(1.,.88,.70)
	_glow.light_energy = .9
	_glow.light_specular = .3
	add_child(_glow)

func _screen(row: Array) -> void:
	var quad := QuadMesh.new()
	quad.size = row[4]
	quad.material = campus.screens.material(row[0],row[4],row[5])
	var it := MeshInstance3D.new()
	it.mesh = quad
	it.transform = Transform3D(Basis(Vector3.UP,row[3])*Basis(Vector3.RIGHT,-row[2]),row[1])
	it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(it)
	_shows.append(it)

## Stand it as the car stands. `near` shows what is inside it, and `hers` that she drives it.
func show_(car: Motorcar, near: bool, hers: bool, dt: float) -> void:
	transform = car.pose()
	for i in 4:
		var c := Motorcar.corner(car.spec,i)
		var turn := car.steer if i<2 else 0.
		_wheels[i].transform = Transform3D(Basis(Vector3.UP,turn)*Basis(Vector3.RIGHT,-car.spun[i]),Vector3(c.x,car.spec.radius+clampf(car.lift[i],-.09,.09),c.z+car.spec.mid))
	if near and _helm==null: _open_up()
	if near!=_near:
		_near = near
		for id: String in ["cabin","panes","helm","door_pane"]:
			if _parts.has(id): _parts[id].visible = near
		for it in _shows: it.visible = near
	if _parts.has("shade"): _parts.shade.visible = not near
	var swung := Basis(Vector3.UP,-SWING*smoothstep(0.,1.,door))
	if _parts.has("door"): _parts.door.basis = swung
	if _leaf!=null: _leaf.basis = swung
	for i in _leaves.size():
		var along: float = LEAVES[1]+LEAVES[3]*smoothstep(.24,1.,door)
		_leaves[i].position = Vector3(LEAVES[2]*smoothstep(0.,.3,door),0.,LEAVES[0]+(along if i==1 else -along))
	_lamps(car,hers,dt)
	if _helm!=null:
		var seat := Motorpool.Driver.seat_of(_kind)
		_helm.transform = Transform3D(Basis(Vector3.RIGHT,-seat.tilt)*Basis(Vector3.BACK,car.steer*car.spec.ratio if hers else 0.),seat.wheel)

func _lamps(car: Motorcar, hers: bool, dt: float) -> void:
	var dark := campus.skies.lamps()>.05
	_wear("motor_head","motor_head_lit" if hers and dark else "motor_head")
	_wear("motor_tail","motor_stop_lit" if hers and (car.brake>.05 or car.hand) else ("motor_tail_lit" if hers and dark else "motor_tail"))
	# A minibus is lit inside after dark, a car while its door is open.
	_wear("motor_lamp","motor_lamp_lit" if dark and (_kind=="coach" or door>.05) else "motor_lamp")
	if _glow!=null: _glow.visible = dark and _near
	# It signals while she holds the wheel over at a crossing's pace.
	var over := car.left if hers and car.pace()<9. else 0.
	_beat = _beat+dt if absf(over)>.1 else 0.
	var on := _beat>.25 and fmod(_beat-.25,BLINK)<BLINK*.5
	_wear("motor_blink_l","motor_blink_lit" if on and over>0. else "motor_blink_l")
	_wear("motor_blink_r","motor_blink_lit" if on and over<0. else "motor_blink_r")
