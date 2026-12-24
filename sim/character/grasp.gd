extends RefCounted

const Ladder := preload("res://sim/character/ladder.gd")
# The hand is drafted at full size, then graded down around the wrist.
const WRIST := Vector3(.247,.848,.031)
const SCALE := .90
const RAIL := Ladder.RAIL_RADIUS*1000./SCALE
const CENTER := Vector3(-.014,.002,.091)
const X := Vector3.RIGHT
const Y := Vector3.UP
# The knuckles lie diagonally across the rail. Pitch the palm up
# from the wrist and keep the finger pads on the cylinder.
const PITCH := .57
# Knuckle centres from wardrobe/source/hands.py after the sleeve fit,
# in wrist-local millimetres (back of hand, thumb edge, fingertips).
const DIGITS := [
	[Vector3(26,29,111),Vector3(28,35,143),Vector3(23,36,164),Vector3(15,34,178)],
	[Vector3(28,10,112),Vector3(29,13,147),Vector3(20,14,171),Vector3(9,14,183)],
	[Vector3(26,-9,111),Vector3(25,-10,144),Vector3(14,-9,165),Vector3(2,-8,174)],
	[Vector3(22,-26,106),Vector3(17,-31,132),Vector3(7,-31,147),Vector3(-3,-28,156)],
	[Vector3(8,22,75),Vector3(0,37,93),Vector3(-1,45,116),Vector3(-3,43,134)],
]
# Angles around the rail at each joint. The thumb opposes the fingers.
const ARC := [[29.,90.,135.,166.],[30.,96.,145.,178.],[28.,90.,137.,166.],
	[22.,74.,111.,141.],[-32.,-70.,-114.,-149.]]
const PAD := [[14.,12.,10.,8.],[15.,13.,11.,8.],[14.,12.,10.,8.],
	[12.,10.,9.,7.],[18.,16.,13.,10.]]

var digits := []
var skins: Array[MeshInstance3D] = []

static func frame(side: float, vertical: bool) -> Basis:
	var slope := 0. if vertical else atan2(Ladder.RUN,Ladder.LIFT)
	return Basis(X,slope-PI*.5)*Basis(Y,side*atan2(.565,.825))

static func grip_frame(side: float, vertical: bool) -> Basis:
	return Basis(X,-PITCH)*frame(side,vertical)

static func offset(side: float, vertical: bool) -> Vector3:
	var slope := 0. if vertical else atan2(Ladder.RUN,Ladder.LIFT)
	return Basis(X,slope-PITCH)*Vector3(CENTER.x*side,CENTER.y,CENTER.z)*SCALE

func _init() -> void:
	for d in DIGITS.size():
		var links := []
		var prev := Vector3.ZERO
		for j in 4:
			var angle := deg_to_rad(ARC[d][j])
			var ring := Vector3(cos(angle),0.,sin(angle))
			var dst: Vector3 = CENTER*1000.+ring*(RAIL+PAD[d][j])
			dst.y = DIGITS[d][j].y
			if d==4: dst.y += [0.,2.,1.,-2.][j]
			if j>0:
				var src: Vector3 = DIGITS[d][j-1]
				var axis: Vector3 = DIGITS[d][j]-src
				var rotate := Basis(Quaternion(axis,dst-prev))
				links.append(Transform3D(rotate,(prev+dst-rotate*(2.*src+axis))*.5))
			prev = dst
		digits.append(links)

func _bend(p: Vector3, d: int) -> Transform3D:
	var links: Array = digits[d]
	var result: Transform3D = links[0]
	for j in [1,2]:
		var axis: Vector3 = DIGITS[d][j+1]-DIGITS[d][j-1]
		var t: float = (p-DIGITS[d][j]).dot(axis.normalized())
		# Interpolate at the joint, not the wrist. Blending transform
		# origins makes a ridge on the outside of a bent knuckle.
		var weight := smoothstep(-10.,10.,t)
		var next: Transform3D = links[j]
		var position := (result*p).lerp(next*p,weight)
		result.basis = result.basis.slerp(next.basis,weight)
		result.origin = position-result.basis*p
	return result

func _thumb(p: Vector3) -> float:
	var web := smoothstep(18.,29.,p.y)*smoothstep(14.,9.,p.x)
	return web*smoothstep(54.,96.,p.z)*(1.-smoothstep(144.,158.,p.z))

func _fold(p: Vector3) -> Transform3D:
	var finger := 0 if p.y>20. else (1 if p.y>1. else (2 if p.y> -19. else 3))
	var bend := _bend(p,finger)
	# The palm and webbing are one continuous mesh. Feather the bases
	# of the fingers together, keeping the distal joints independent.
	var q := p.z-.36*(p.x-24.)
	var amount := smoothstep(77.,118.,q)
	var palm := p-X*(6.*smoothstep(62.,111.,p.z))
	var dest := palm.lerp(bend*p,amount)
	var rotate := Basis.IDENTITY.slerp(bend.basis,amount)
	var thumb := _thumb(p)
	if thumb>0.:
		var oppose := _bend(p,4)
		dest = dest.lerp(oppose*p,thumb)
		rotate = rotate.slerp(oppose.basis,thumb)
	var center := CENTER*1000.
	var tilt := Basis(X,PITCH*maxf(amount,thumb))
	rotate = tilt*rotate
	var radial := Basis(X,-PITCH)*tilt*(dest-center)
	var radius := Vector2(radial.x,radial.z)
	var clearance := RAIL+.35
	if radius.length()<clearance:
		var pad := radius.normalized()*clearance
		radial.x = pad.x
		radial.z = pad.y
	dest = center+Basis(X,PITCH)*radial
	return Transform3D(rotate,dest-rotate*p)

func bind(node: MeshInstance3D, wrist: Vector3) -> void:
	# Bake two independent poses once. Godot applies these before
	# skinning, so nails, pads and skin all follow the same wrist.
	var source := node.mesh
	var mesh := ArrayMesh.new()
	mesh.add_blend_shape("Grip.L")
	mesh.add_blend_shape("Grip.R")
	mesh.add_blend_shape("Release.L")
	mesh.add_blend_shape("Release.R")
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	var surfaces: Array[Material] = []
	for i in source.get_surface_count():
		surfaces.append(node.get_surface_override_material(i))
		var data := source.surface_get_arrays(i)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
		var shapes := []
		var releases := []
		for side: float in [1.,-1.]:
			var form := []
			form.resize(Mesh.ARRAY_MAX)
			var delta := PackedVector3Array()
			var normal := PackedVector3Array()
			var arc := PackedVector3Array()
			arc.resize(points.size())
			delta.resize(points.size())
			normal.resize(points.size())
			var mirror := Vector3(side,1.,1.)
			var axes := frame(1.,true)
			for k in points.size():
				var point := points[k]*mirror
				point = WRIST+(point-wrist)/SCALE
				if point.x<.194 or point.y>.804: continue
				var p := axes*(point-WRIST)*1000.
				var fold := _fold(p)
				delta[k] = ((fold*p-p)*axes)*mirror*.001*SCALE
				# Carry the tips around opposite sides of the cylinder during
				# opening. Linear interpolation through its chord cuts the rail.
				var thumb := _thumb(p)
				var knuckle := Vector3(24.,0.,104.)
				var open := smoothstep(85.,126.,p.z)
				var forward := (Basis(Y,-.61)*(p-knuckle)+knuckle-p)*open
				var base := Vector3(9.,21.,66.)
				var back := Basis(Y,-1.62)*(p-base)+base-p
				forward.z += 6.*open
				var extra := forward.lerp(back,thumb)*.001*SCALE
				extra.x += .044*SCALE*thumb*(1.-thumb)
				arc[k] = (extra*axes)*mirror
				var n := axes*(normals[k]*mirror)
				normal[k] = ((fold.basis*n-n)*axes)*mirror
			form[Mesh.ARRAY_VERTEX] = delta
			form[Mesh.ARRAY_NORMAL] = normal
			if data[Mesh.ARRAY_TANGENT]!=null:
				var tangent := PackedFloat32Array()
				tangent.resize(points.size()*4)
				form[Mesh.ARRAY_TANGENT] = tangent
			shapes.append(form)
			var release := form.duplicate()
			release[Mesh.ARRAY_VERTEX] = arc
			normal.fill(Vector3.ZERO)
			release[Mesh.ARRAY_NORMAL] = normal
			releases.append(release)
		shapes.append_array(releases)
		# The fold map's coordinates travel in a custom channel, which has to
		# name its layout again.
		var layout: int = source.surface_get_format(i)&(Mesh.ARRAY_FORMAT_CUSTOM_MASK<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,shapes,{},layout)
		mesh.surface_set_material(i,source.surface_get_material(i))
	node.mesh = mesh
	for i in surfaces.size(): node.set_surface_override_material(i,surfaces[i])
	skins.append(node)

func apply(curl: Vector2, spread: Vector2) -> void:
	for node in skins:
		node.set_blend_shape_value(0,curl.x)
		node.set_blend_shape_value(1,curl.y)
		node.set_blend_shape_value(2,spread.x)
		node.set_blend_shape_value(3,spread.y)
