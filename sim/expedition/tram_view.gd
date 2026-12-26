class_name TramView
extends Node3D

# The trams as they are drawn: their tracks and stops, laid once on a worker thread, and the trams themselves, each where
# the clock has it (Trams). In the terrace's metres.

const Masonry := preload("res://sim/expedition/masonry.gd")
## Past this a tram is not drawn, m.
const SIGHT := 2200.
## The livery of each line, and of its trams' lower panels.
const COLOURS := {"city": Color(.52,.075,.05), "air": Color(.06,.17,.30), "north": Color(.055,.24,.15), "lake": Color(.05,.27,.32), "yards": Color(.50,.27,.05)}
## Where its doors are along a tram, from its middle, and how wide each is.
const DOORS := [-8.1,-2.7,2.7,8.1]
const DOOR := .68

var campus: Campus
var _cars := {}

func _init(for_: Campus) -> void:
	campus = for_
	name = "Trams"

## One line's track and stops. Safe on a worker thread.
static func track(for_: Campus, id: String) -> Node3D:
	var line := Trams.line(id)
	var node := Node3D.new()
	node.name = "Track"+id.capitalize()
	const PIECE := 40
	var n := line.way.points.size()
	for from in range(0,n-1,PIECE):
		var bed := Masonry.new()
		var rails := Masonry.new()
		var street := Street.new(line.point(from*line.way.length/(n-1)))
		_piece(line,from,mini(from+PIECE,n-1),bed,rails,street)
		street.place(node,for_)
		Roads._place(node,bed,for_,"Bed",3400.)
		Roads._place(node,rails,for_,"Rails",420.)
	var trunks := PackedVector3Array()
	for i in line.stops.size(): _stop(for_,line,i,node,trunks)
	node.set_meta("trunks",trunks)
	return node

# The bed in a town's streets, which is one surface of the towns' own material: setts between granite kerbs, and two grooved rails
# let into them. Its metres are round `base`, as the light of the street's lamps is worked out from there.
class Street:
	const NEAR := 128
	const GRANITE := NEAR+13
	const SETTS := NEAR+11
	const STEEL := NEAR+9
	const FELT := NEAR+14
	## Across a track from its left kerb: where each strip ends, m from the middle, what it is and its colour.
	const STRIPS := [[-1.13,GRANITE,Color(.36,.35,.32)],[-.755,SETTS,Color(.24,.225,.20)],[-.69,STEEL,Color(.30,.29,.28)],[-.65,FELT,Color(.012,.012,.013)],[.65,SETTS,Color(.24,.225,.20)],
		[.69,FELT,Color(.012,.012,.013)],[.755,STEEL,Color(.30,.29,.28)],[1.13,SETTS,Color(.24,.225,.20)],[1.25,GRANITE,Color(.36,.35,.32)]]
	var base := Vector3.ZERO
	var _points := PackedVector3Array()
	var _normals := PackedVector3Array()
	var _tints := PackedColorArray()
	var _uvs := PackedVector2Array()
	var _open := PackedVector2Array()
	var _index := PackedInt32Array()
	func _init(base_: Vector3) -> void:
		base = base_
	## A length of track from a to b, each the left and the right edge of its bed, `s` along the line.
	func add(a: Array, b: Array, s: float, long: float) -> void:
		var from := -1.25
		var up: Vector3 = ((a[1] as Vector3)-a[0]).cross(b[0]-a[0]).normalized()
		if up.y<0.: up = -up
		for row: Array in STRIPS:
			var first := _points.size()
			var u := Vector2(from,row[0])/2.5+Vector2(.5,.5)
			for p: Vector3 in [a[0].lerp(a[1],u.x),a[0].lerp(a[1],u.y),b[0].lerp(b[1],u.y),b[0].lerp(b[1],u.x)]:
				_points.append(p-base)
				_normals.append(up)
				_tints.append(Color(row[2].r,row[2].g,row[2].b,row[1]/255.))
				_open.append(Vector2(1.,0.))
			_uvs.append_array([Vector2(from+2.,s),Vector2(row[0]+2.,s),Vector2(row[0]+2.,s+long),Vector2(from+2.,s+long)])
			_index.append_array([first,first+2,first+1,first,first+3,first+2])
			from = row[0]
	func place(on: Node3D, campus_: Campus) -> void:
		if _index.is_empty(): return
		var rows := []
		rows.resize(Mesh.ARRAY_MAX)
		rows[Mesh.ARRAY_VERTEX] = _points
		rows[Mesh.ARRAY_NORMAL] = _normals
		rows[Mesh.ARRAY_COLOR] = _tints
		rows[Mesh.ARRAY_TEX_UV] = _uvs
		rows[Mesh.ARRAY_TEX_UV2] = _open
		rows[Mesh.ARRAY_INDEX] = _index
		var node := MeshInstance3D.new()
		node.name = "Setts"
		node.mesh = ArrayMesh.new()
		node.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,rows)
		node.material_override = campus_.finishes.town
		node.position = base
		node.visibility_range_end = 3400.
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		on.add_child(node)

static func _piece(line: Trams.Line, from: int, to: int, bed: Masonry, rails: Masonry, street: Street) -> void:
	var country := Country.held()
	var step := line.way.length/(line.way.points.size()-1)
	var towns := Towns.held()
	var tracks := [0] if line.loop else [1,-1]
	# Where a line ends its bed runs on under a buffer, and then goes down to the grass.
	if not line.loop:
		for end: int in [0,line.way.points.size()-1]:
			if end<from or end>to: continue
			var at := line.point(end*step)
			var ahead := (at-line.point((end+(2 if end==0 else -2))*step)).normalized()
			ahead = Vector3(ahead.x,0.,ahead.z).normalized()
			var side := ahead.cross(Vector3.UP)*Trams.BED
			var on_ := at+ahead*5.
			var foot_ := on_+ahead*Trams.BANK-Vector3.UP*Trams.FALL
			bed.batch("road_verge").quad(at-side,at+side,on_+side,on_-side,Vector3.UP)
			bed.batch("land").quad(on_-side,on_+side,foot_+side*3.,foot_-side*3.,(ahead*Trams.FALL+Vector3.UP*Trams.BANK).normalized())
			for k: float in [-1.,1.]:
				var out_ := side.normalized()*k
				bed.batch("land").quad(at+side*k,on_+side*k,on_+side*k+out_*Trams.BANK-Vector3.UP*Trams.FALL,at+side*k+out_*Trams.BANK-Vector3.UP*Trams.FALL,(out_*Trams.FALL+Vector3.UP*Trams.BANK).normalized())
				bed.rod(on_+side*k*.55-ahead*2.5,on_+side*k*.55-ahead*2.5+Vector3.UP*1.1,.12,"works_yellow",-1.,6)
			bed.rod(on_-side*.75-ahead*2.5+Vector3.UP*.95,on_+side*.75-ahead*2.5+Vector3.UP*.95,.14,"works_yellow",-1.,6)
	# A corner of the bed `off` metres to the right: in a street it lies on the ground, whichever way that is folded.
	var corner := func(s: float, off: float, y: float) -> Vector3:
		var p := line.point(s,off)
		return Vector3(p.x,maxf(p.y,country.at(Vector2(p.x,p.z))+.03)+y if absf(country.at(Vector2(p.x,p.z))-p.y)<.4 else p.y+y,p.z)
	for i in range(from,to):
		var on := towns.within(line.way.points[i],6.)
		var deep := country.at(line.way.points[i])
		var bridge := deep<Crescent.WATER+.4 or deep<line.tall[i]-Trams.FALL+.4
		var up := func(p: Array, mat: String, n := Vector3.UP) -> void: (bed if mat!="hall_rail" else rails).batch(mat).quad(p[0],p[1],p[2],p[3],n)
		# In shorter lengths round a bend, or a wheel would stand beside its rail.
		var far := (i+1)*step
		var long := step/(4 if _bends(line,i) else 1)
		for k in roundi(step/long):
			var s := i*step+k*long
			for side: int in tracks:
				var a := line.aside(s,side)
				var b := line.aside(s+long,side)
				if on and not bridge:
					street.add([corner.call(s,a-1.25,.026),corner.call(s,a+1.25,.026)],[corner.call(s+long,b-1.25,.026),corner.call(s+long,b+1.25,.026)],s,long)
					continue
				up.call([corner.call(s,a-1.25,.02),corner.call(s,a+1.25,.02),corner.call(s+long,b+1.25,.02),corner.call(s+long,b-1.25,.02)],"road_deck" if on or bridge else "road_stone")
				for rail: float in [-Trams.GAUGE,Trams.GAUGE]:
					up.call([corner.call(s,a+rail-.04,.036),corner.call(s,a+rail+.04,.036),corner.call(s+long,b+rail+.04,.036),corner.call(s+long,b+rail-.04,.036)],"hall_rail")
		if on: continue
		var s := i*step
		var half := Trams.BED if not line.loop else 2.
		up.call([corner.call(s,-half,0.),corner.call(s,half,0.),corner.call(far,half,0.),corner.call(far,-half,0.)],"road_verge" if not bridge else "road_deck")
		for side: float in [-1.,1.]:
			var p: Vector3 = corner.call(s,side*half,0.)
			var q: Vector3 = corner.call(far,side*half,0.)
			if bridge:
				# A deck on round piers, with a rail along it.
				var down := Vector3.UP*.8
				var out: Vector3 = (p-line.point(s)).normalized()
				up.call([p,p-down,q-down,q],"road_deck",Vector3(out.x,0.,out.z).normalized())
				bed.rod(p+Vector3.UP*1.05,q+Vector3.UP*1.05,.04,"court_steel",-1.,5)
				bed.rod(p,p+Vector3.UP*1.05,.03,"court_steel",-1.,4)
				if i%5==0 and side>0.:
					var mid := line.point(s)
					bed.rod(Vector3(mid.x,minf(deep,Crescent.WATER)-2.,mid.z),mid-Vector3.UP*.6,.85,"room_tide",.85,10)
				continue
			var foot := func(k: int) -> Vector3:
				var at := line.point(k*step,side*(half+Trams.BANK))
				return Vector3(at.x,at.y-Trams.FALL,at.z)
			var r: Vector3 = foot.call(i)
			var t: Vector3 = foot.call(i+1)
			var n: Vector3 = (t-p).cross(r-p).normalized()
			bed.batch("land").quad(p,r,t,q,n if n.y>0. else -n)
		if bridge: up.call([corner.call(s,-half,-.8),corner.call(s,half,-.8),corner.call(far,half,-.8),corner.call(far,-half,-.8)],"road_deck",Vector3.DOWN)

# Whether the way turns about its i-th point or the next, or goes over to its own track there.
static func _bends(line: Trams.Line, i: int) -> bool:
	var p := line.way.points
	var n := p.size()-1
	for k in range(i,i+2):
		if k>0 and k<n and absf((p[k]-p[k-1]).angle_to(p[k+1]-p[k]))>.012: return true
	return false

# A stop: a platform to each track with a shelter on it (model_sources/campus/town_works.py), and its name on a board in the line's colour.
static func _stop(for_: Campus, line: Trams.Line, i: int, node: Node3D, trunks: PackedVector3Array) -> void:
	for side: int in ([1] if line.loop else [1,-1]):
		var at := Trams.platform(line,i,side)
		var w := Trams.STAND
		var board := TownKit.Shape.new()
		board.bit(AABB(Vector3(w.x-.36-.02,2.25,7.9),Vector3(.14,.75,1.02)),COLOURS[line.id])
		board.bit(AABB(Vector3(.496,2.715,-1.7),Vector3(.006,.14,3.4)),COLOURS[line.id])
		board.finish()
		for row: Array in [[for_.close.stop_shelter[0],0.,42.],[for_.close.stop_shelter[1],42.,700.],[for_.close.stop_glass[0],0.,220.],[board.mesh,0.,700.]]:
			var mesh := MeshInstance3D.new()
			mesh.name = "Stop"
			mesh.mesh = row[0]
			mesh.material_override = for_.finishes.town
			if row[2]==220.:
				mesh.material_override = for_.finishes.glass
				mesh.layers = Masonry.GLASS
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh.transform = at
			mesh.visibility_range_begin = row[1]
			mesh.visibility_range_end = row[2]
			node.add_child(mesh)
		# What stops her on it: posts, the seat and the rail as rows of rounds, the ends of the glass, the bin and the name's post.
		var rounds := [Vector3(1.9,-3.55,.2),Vector3(2.09,8.41,.08),Vector3(1.6,-4.6,.17),Vector3(1.6,4.6,.17),Vector3(1.95,-4.6,.17),Vector3(1.95,4.6,.17)]
		for k in 15: rounds.append(Vector3(1.98,-2.24+.32*k,.26))
		for z: float in [-4.2,-3.0,2.9,3.3,3.7,4.1]: rounds.append(Vector3(2.08,z,.16))
		for r: Vector3 in rounds:
			var p := at*Vector3(r.x,0.,r.y)
			trunks.append(Vector3(p.x,p.z,r.z))
		# Its name on the edge of the roof, toward the track, and down the platform.
		for row: Array in [[Vector3(.488,2.785,0.),-PI*.5,.0021],[Vector3(w.x-.4,2.62,8.41),-PI*.5,.0024],[Vector3(w.x-.22,2.62,8.41),PI*.5,.0024]]:
			var plate := LaunchDress.sign_(str(line.stops[i][0]),64,row[2],Color(.92,.91,.86))
			plate.transform = at*Transform3D(Basis(Vector3.UP,row[1]),row[0])
			if row[2]==.0024:
				plate.width = .9/row[2]
				plate.autowrap_mode = TextServer.AUTOWRAP_WORD
			if plate is GeometryInstance3D: plate.visibility_range_end = 120.
			node.add_child(plate)

# THE TRAMS THEMSELVES

## Nearer than this a tram is all there, m. Further off it is its lighter model.
const FULL := 34.
static var _made := {}
## What a tram of a line is made of, each in full and lighter: the bodies of its middle and of an end, what is in the line's colour and the
## panes of each, a leaf of a door, the pane in that and a fold of its bellows (model_sources/campus/town_works.py).
static func body(campus_: Campus, id: String) -> Dictionary:
	if _made.has(id): return _made[id]
	var close := campus_.close
	_made[id] = {"pane": close.tram_leaf_glass, "fold": close.tram_fold, "leaf": close.tram_leaf.map(_livery.bind(COLOURS[id]))}
	for end: String in ["","_end"]: _made[id].merge({"body"+end: close["tram_body"+end], "glass"+end: close["tram_glass"+end], "skin"+end: close["tram_skin"+end].map(_livery.bind(COLOURS[id]))})
	return _made[id]

# The same mesh with every grey of it in a line's colour. What has a hue keeps it.
static func _livery(mesh: ArrayMesh, colour: Color) -> ArrayMesh:
	var rows := mesh.surface_get_arrays(0)
	var tints: PackedColorArray = rows[Mesh.ARRAY_COLOR]
	for i in tints.size():
		var c := tints[i]
		if c.r==c.g and c.g==c.b: tints[i] = Color(c.r*colour.r,c.g*colour.g,c.b*colour.b,c.a)
	rows[Mesh.ARRAY_COLOR] = tints
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,rows)
	return out

static func release() -> void:
	_made.clear()

class Car extends Node3D:
	var line: Trams.Line
	var number := 0
	var leaves: Array[Node3D] = []
	var open := 0.
	## Its three parts, the one toward -z first, and the folds at its two joints.
	var _bits: Array[Node3D] = []
	var _folds: Array[MultiMeshInstance3D] = []
	const FOLDS := 9
	## Its parts in full, and lighter.
	var _full: Array[MeshInstance3D] = []
	var _light: Array[MeshInstance3D] = []
	var _boards: Array[Label3D] = []
	func _init(campus: Campus, line_: Trams.Line, number_: int) -> void:
		line = line_
		number = number_
		name = "Tram%s%d"%[line.id.capitalize(),number]
		var parts := TramView.body(campus,line.id)
		for i in 3:
			var bit := Node3D.new()
			add_child(bit)
			_bits.append(bit)
			var on := bit
			if i==0:
				# Either end is the same model, turned round.
				on = Node3D.new()
				on.rotation.y = PI
				bit.add_child(on)
			for key: String in ["body","skin","glass"]: _put(campus,on,parts[key+("" if i==1 else "_end")],key=="glass")
		for i in 2:
			var fold := MultiMeshInstance3D.new()
			fold.multimesh = MultiMesh.new()
			fold.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			fold.multimesh.instance_count = FOLDS
			fold.material_override = campus.finishes.town
			fold.set_meta("pair",parts.fold)
			fold.custom_aabb = AABB(Vector3(-2.,0.,-Trams.JOINT-1.),Vector3(4.,3.4,2.*Trams.JOINT+2.))
			add_child(fold)
			_folds.append(fold)
		for side: float in [-1.,1.]:
			for door: float in TramView.DOORS:
				for half: float in [-1.,1.]:
					var leaf := Node3D.new()
					_put(campus,leaf,parts.leaf,false)
					_put(campus,leaf,parts.pane,true)
					leaf.set_meta("shut",Vector3(side*(Trams.BOX.x-.01),0.,door+half*TramView.DOOR*.5))
					leaf.set_meta("way",Vector3(side*.05,0.,half*(TramView.DOOR-.04)))
					leaf.set_meta("side",side)
					_bits[1 if absf(door)<Trams.JOINT else 1+int(signf(door))].add_child(leaf)
					leaves.append(leaf)
		# Over the glass at either end: where it goes, or of a loop, which it is.
		for end: float in [-1.,1.]:
			var plate := LaunchDress.sign_(line.name,48,.0024,Color(1.,.74,.36))
			plate.transform = Transform3D(Basis(Vector3.UP,0. if end>0. else PI)*Basis(Vector3.RIGHT,-.52),Vector3(0.,2.51,end*13.72))
			plate.visibility_range_end = 90.
			_bits[1+int(end)].add_child(plate)
			_boards.append(plate)
		near(false)
	## Bend it as the track does (Trams.Line.parts).
	func bend(all: Array[Transform3D]) -> void:
		transform = all[1]
		var into := all[1].affine_inverse()
		var own: Array[Transform3D] = []
		for i in 3:
			own.append(into*all[i])
			_bits[i].transform = own[i]
		for i in 2:
			var way := -1. if i==0 else 1.
			var from := own[1]*Vector3(0.,0.,way*(Trams.JOINT-Trams.HINGE))
			var to := own[2*i]*Vector3(0.,0.,way*(Trams.JOINT+Trams.HINGE))
			var turn := own[2*i].basis.get_rotation_quaternion()
			for k in FOLDS:
				var u := float(k)/(FOLDS-1)
				_folds[i].multimesh.set_instance_transform(k,Transform3D(Basis(Quaternion.IDENTITY.slerp(turn,u)),from.lerp(to,u)))
	## Say where it goes: the last stop on its way out (+1), or on its way back.
	func tell(side: int) -> void:
		var to: String = line.name if line.loop else line.stops[-1 if side>0 else 0][0]
		for plate in _boards: if plate.text!=to: plate.text = to
	func _put(campus: Campus, on: Node3D, pair: Array, clear: bool) -> void:
		for i in 2:
			var node := MeshInstance3D.new()
			node.mesh = pair[i]
			node.material_override = campus.finishes.glass if clear else campus.finishes.town
			# The lighter model throws the shadow of both.
			if clear: node.layers = Masonry.GLASS
			if clear or i==0: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			on.add_child(node)
			(_full if i==0 else _light).append(node)
	## Whether it is there in full.
	func near(yes: bool) -> void:
		for node in _full: node.visible = yes
		for fold in _folds:
			var mesh: Mesh = fold.get_meta("pair")[0 if yes else 1]
			if fold.multimesh.mesh!=mesh: fold.multimesh.mesh = mesh
		for node in _light:
			if node.layers==Masonry.GLASS: node.visible = not yes
			else: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if yes else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	## Open the doors on one side of it (+1 its right), or shut them.
	func doors(side: float, to: float, dt: float) -> void:
		open = move_toward(open,to,dt*1.1)
		for leaf in leaves:
			var out: Vector3 = leaf.get_meta("way")
			var by := open if leaf.get_meta("side")==side else 0.
			leaf.position = (leaf.get_meta("shut") as Vector3)+Vector3(out.x*minf(by*5.,1.),0.,out.z*by)

## Once a frame: every tram within sight of `eye`, by the expedition's clock. `aboard` is the one she rides, which
## stands still in her own metres while the island goes by.
func attend(dt: float, clock: float, eye: Vector3) -> void:
	for line in Trams.lines():
		if not campus.has(Campus.TRAMS+line.id): continue
		for k in line.count:
			var key := [line.id,k]
			var now := line.at(k,clock)
			var bent := line.parts(now.s,now.side)
			var at := bent[1]
			if at.origin.distance_to(eye)>SIGHT:
				if _cars.has(key):
					_cars[key].queue_free()
					_cars.erase(key)
				continue
			if not _cars.has(key):
				_cars[key] = Car.new(campus,line,k)
				add_child(_cars[key])
			var car: Car = _cars[key]
			car.bend(bent)
			car.tell(now.side)
			var there := at.affine_inverse()*eye
			car.near(Vector2(maxf(absf(there.x)-Trams.BOX.x,0.),maxf(absf(there.z)-Trams.BOX.y,0.)).length()<FULL)
			car.doors(float(now.side),1. if Trams.standing(line,k,clock)>=0 else 0.,dt)

## The trams near p as boxes in the metres of `frame`: [their metres in it, on the level, and what they cover].
func round_her(p: Vector3, frame: Transform3D, clock: float) -> Array[Array]:
	var out: Array[Array] = []
	var into := frame.affine_inverse()
	for line in Trams.lines():
		for k in line.count:
			var now := line.at(k,clock)
			if line.pose(now.s,now.side).origin.distance_squared_to(p)>900.: continue
			var all := line.parts(now.s,now.side)
			for i in 3:
				var pose := into*all[i]
				var from: float = [-Trams.BOX.y,-Trams.JOINT,Trams.JOINT][i]
				out.append([Transform2D(Vector2(pose.basis.x.x,pose.basis.x.z),Vector2(pose.basis.z.x,pose.basis.z.z),Vector2(pose.origin.x,pose.origin.z)),Rect2(-Trams.BOX.x,from,2.*Trams.BOX.x,2.*Trams.JOINT if i==1 else Trams.BOX.y-Trams.JOINT)])
	return out

# INSIDE ONE

## The tram she rides, as a place to stand in, in its own metres.
class Inside extends Precinct:
	const BAYS := [-10.9,-5.4,0.,5.4,10.9]
	const ROW := .82
	const BY := .94
	func _init(line: Trams.Line) -> void:
		title = line.name
		const W := Trams.BOX.x-.09
		const L := Trams.BOX.y-1.5
		floors.append(Rect2(-W,-L,2.*W,2.*L))
		for side: float in [-1.,1.]:
			block(Vector2(minf(side*W,side*(W+.1)),maxf(side*W,side*(W+.1))),Vector2(0.,3.),Vector2(-L,L),"")
			block(Vector2(-W,W),Vector2(0.,3.),Vector2(minf(side*L,side*(L+.2)),maxf(side*L,side*(L+.2))),"")
			for z: float in BAYS: block(Vector2(minf(side*W,side*(W-.9)),maxf(side*W,side*(W-.9))),Vector2(0.,1.2),Vector2(z-1.05,z+1.05),"",true,false)
		block(Vector2(-W,W),Vector2(2.62,3.),Vector2(-L,L),"",false)
		rooms.append(AABB(Vector3(-W,0.,-L),Vector3(2.*W,3.,2.*L)))
		settle()
	func height(_x: float, _z: float) -> float: return Trams.FLOOR

	## The window seat she is beside, as Expedition's spots are, or {}: in each bay two pairs of seats to either side face one another
	## (seats() in model_sources/campus/town_works.py). `way` is where she looks along the tram and across it.
	static func seat(p: Vector3, way: Vector2) -> Dictionary:
		var best := {}
		var least := .95
		for bay: float in BAYS:
			for side: float in [-1.,1.]:
				for row: float in [-ROW,ROW]:
					if absf(bay)>10. and row*bay>0.: continue
					var gap := Vector2(p.x+way.x*.35-side*.30,p.z+way.y*.35-bay-row).length()
					if absf(p.z-bay)>1.35 or gap>=least: continue
					least = gap
					var face := -signf(row)
					best = {"id": "sit", "say": "Sit down", "bench": Transform3D(Basis.IDENTITY,Vector3(side*BY,Trams.FLOOR,bay+row+face*.03)), "high": .44, "at": p, "yaw": 0. if face>0. else PI, "side": side}
		return best

