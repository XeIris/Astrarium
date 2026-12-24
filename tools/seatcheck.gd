extends SceneTree

# The explorer in the Survey Shuttle's port seat: her eyes at the cabin's eye point, both
# hands and feet where the controls are, and no part of her or her clothes in anything
# hard. `assets=0` measures the procedural cabin, `verbose` lists every contact.

const Skinned := preload("res://tools/character/skinned.gd")
# Foam gives. Everything else in a cabin does not.
const SOFT := ["surveySeat","surveyWebbing","surveyCabinQuilt"]
const SINK := .034
const TOUCH := .004

var checks := 0
var failures := 0

func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("SEATCHECK FAIL ",what)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var vehicle: Dictionary = Vehicles.get_vehicle("ranger")
	var spec: Dictionary = vehicle.interior.seat
	var authored: bool = not args.has("assets=0") and ResourceLoader.exists(vehicle.interior.asset)
	var stage := Node3D.new()
	root.add_child(stage)
	var cabin: Node3D = (load(vehicle.interior.asset) as PackedScene).instantiate() if authored else RangerCraft.cabin(vehicle.stages[0],vehicle.interior)
	stage.add_child(cabin)
	var she := Explorer.new()
	stage.add_child(she)
	var s := Explorer.Sitting.new(spec)
	var room := AABB(Vector3(spec.at[0]-.62,spec.at[1]-.30,-.27),Vector3(1.24,1.35,1.40))
	var solids := Skinned.solids(cabin,stage,room)
	print("Cabin ","authored" if authored else "procedural",", ",solids.size()," solids within reach")
	expect(solids.size()>(60 if authored else 8),"the cabin has something to sit among")
	var worst := {}
	for outfit in she.wardrobe.outfits:
		var look := Appearance.standard()
		look.parts.outfit = outfit.to_lower()
		if outfit=="Pressure": look.parts.helmet = "on"
		she.wear(look)
		for glance: Vector2 in [Vector2.ZERO,Vector2(.9,-.2),Vector2(-.9,.25)]:
			s.look = glance
			for i in 40:
				s.advance(1./60.)
				she.sit(s)
			reach(she,s,vehicle,outfit)
			fit(she,stage,solids,outfit,worst,glance==Vector2.ZERO,args.has("verbose"))
	for key in worst: print("  ",key,"  ",worst[key])
	she.free()
	stage.free()
	print("SEATCHECK DONE checks=%d failures=%d"%[checks,failures])
	quit(1 if failures else 0)

func reach(she: Explorer, s: Explorer.Sitting, vehicle: Dictionary, outfit: String) -> void:
	var into := s.frame*Transform3D(Basis.IDENTITY,Vector3.UP*Explorer.FOOTBED)
	var rig := she.rig
	var eyes: Vector3 = into*(rig.pose.Head*Vector3(0.,Explorer.EYES-Explorer.FOOTBED,.072))
	var want := Vector3(vehicle.interior.eye[0],vehicle.interior.eye[1],vehicle.interior.eye[2])
	if s.look==Vector2.ZERO:
		print("%s eyes %.0f mm from the cabin's eye point (across %.0f, forward %.0f, up %.0f)"%[outfit,
			1000.*eyes.distance_to(want),1000.*(eyes.x-want.x),1000.*(eyes.y-want.y),1000.*(eyes.z-want.z)])
	# A turn of the head carries the eyes round the neck.
	expect(eyes.distance_to(want)<(.035 if s.look==Vector2.ZERO else .11),outfit+" eyes at the cabin's eye point")
	for i in 2:
		var side: String = rig.SUFFIX[i]
		var wrist: Vector3 = rig.pose["Hand"+side]*rig.pivot("Hand"+side)
		var goal: Vector3 = rig.local*s.palm[i]
		var a: Vector3 = rig.pose["UpperArm"+side]*rig.pivot("UpperArm"+side)
		var k: Vector3 = rig.pose["Forearm"+side]*rig.pivot("Forearm"+side)
		var bend := rad_to_deg((k-a).angle_to(wrist-k))
		if s.look==Vector2.ZERO: print("  hand %s %.1f mm off its control, elbow bent %.0f°, knee %.0f°"%[side,1000.*wrist.distance_to(goal),bend,rad_to_deg(rig.knee_bend[i])])
		expect(wrist.distance_to(goal)<.004,outfit+" hand"+side+" reaches its control")
		expect(bend>12. and bend<110.,outfit+" elbow"+side+" keeps a working bend")
		var ankle: Vector3 = rig.pose["Foot"+side]*rig.pivot("Foot"+side)
		var shin: Vector3 = rig.pose["Shin"+side]*rig.pivot("Shin"+side)
		expect(absf(ankle.distance_to(shin)-rig.pivot("Shin"+side).distance_to(rig.pivot("Foot"+side)))<.002,outfit+" foot"+side+" on its pedal without stretching")
		expect(rig.knee_bend[i]>.9 and rig.knee_bend[i]<1.75,outfit+" knee"+side+" bent as in a chair")

func fit(she: Explorer, stage: Node3D, solids: Array, outfit: String, worst: Dictionary, still: bool, verbose: bool) -> void:
	var parts: Array[MeshInstance3D] = []
	for node: MeshInstance3D in she.clothes.get_node(outfit).get_children():
		if node.visible: parts.append(node)
	var into := stage.global_transform.affine_inverse()*she.skeleton.global_transform
	# Lambdas copy plain numbers, so the tallies live in a dictionary.
	var most := {"foam": [0.,"nothing"], "hard": [0.,"nothing"], "head": [0.,"nothing"], "rested": 0}
	for node in parts:
		var points: PackedVector3Array = Skinned.posed(node,she.skeleton).points
		for i in points.size(): points[i] = into*points[i]
		_inside(points,solids,func(solid: Dictionary, p: Vector3, d: float) -> void:
			var kind := "foam" if solid.name in SOFT else "hard"
			if kind=="foam": most.rested += 1
			var label := "%s in %s"%[node.name,solid.name]
			if d>most[kind][0]: most[kind] = [d,"%s at %s"%[label,p]]
			if verbose and still and 1000.*d>worst.get(label,[2.])[0]: worst[label] = [1000.*d,p])
	# The head has no skeleton of its own.
	for node in she.head.moving:
		if not node.visible: continue
		var turn := stage.global_transform.affine_inverse()*node.global_transform
		var points: PackedVector3Array = node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in points.size(): points[i] = turn*points[i]
		_inside(points,solids,func(solid: Dictionary, p: Vector3, d: float) -> void:
			if d>most.head[0]: most.head = [d,"%s in %s at %s"%[node.name,solid.name,p]])
	if still: print("  sinks %.0f mm into the foam (%s), %.1f mm into anything hard (%s), head %.1f mm (%s)"%[
		1000.*most.foam[0],most.foam[1],1000.*most.hard[0],most.hard[1],1000.*most.head[0],most.head[1]])
	expect(most.rested>300,outfit+" rests on the seat")
	expect(most.foam[0]<SINK,"%s sinks no further than foam gives (%s)"%[outfit,most.foam[1]])
	expect(most.hard[0]<TOUCH,"%s stays out of everything hard (%s)"%[outfit,most.hard[1]])
	expect(most.head[0]<TOUCH,"%s head clears the cabin (%s)"%[outfit,most.head[1]])

func _inside(points: PackedVector3Array, solids: Array, found: Callable) -> void:
	var all := AABB(points[0],Vector3.ZERO)
	for p in points: all = all.expand(p)
	for solid: Dictionary in solids:
		var box: AABB = solid.box
		if not box.intersects(all): continue
		for p in points:
			if box.has_point(p):
				var d := Skinned.depth(solid,p)
				if d>0.: found.call(solid,p,d)
