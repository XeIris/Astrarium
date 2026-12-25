class_name ResearchDress
extends RefCounted

# What Research and the summit are dressed with besides their blocks: timber roofs, the garden's ground and
# paths, chalk and signs, and what stops her at each of their models (model_sources/campus/research_props.py).

const Masonry := preload("res://sim/expedition/masonry.gd")
const Garden := preload("res://sim/expedition/garden.gd")
const Plot := preload("res://sim/expedition/plot.gd")
const LEVEL := Crescent.LEVEL

## What is solid of each model that goes down through put().
const SOLID := {
	"pine_bay": [AABB(Vector3(-1.58,0.,-1.68),Vector3(.16,2.4,.16)),AABB(Vector3(-1.58,0.,1.52),Vector3(.16,2.4,.16))],
	"pine_knuckle": [AABB(Vector3(-1.69,0.,-1.69),Vector3(.18,2.5,.18))],
	"pine_gate": [AABB(Vector3(-3.7,0.,-1.7),Vector3(.2,3.,.2)),AABB(Vector3(3.5,0.,-1.7),Vector3(.2,3.,.2)),AABB(Vector3(-3.7,0.,1.5),Vector3(.2,3.,.2)),AABB(Vector3(3.5,0.,1.5),Vector3(.2,3.,.2))],
	"pine_fount": [AABB(Vector3(-.36,0.,-.34),Vector3(.72,1.27,.66))],
	"pine_lantern": [AABB(Vector3(-.09,0.,-.09),Vector3(.18,.5,.18))],
	"pine_boots": [AABB(Vector3(-.80,0.,-.18),Vector3(1.86,.55,.66)),AABB(Vector3(.80,0.,-.18),Vector3(.26,1.24,.32))],
	"pine_coats": [AABB(Vector3(-1.1,.57,0.),Vector3(2.2,1.45,.28))],
	"pine_kitchen": [AABB(Vector3(-1.5,0.,-.32),Vector3(3.,1.79,.65))],
	"pine_stool": [AABB(Vector3(-.18,0.,-.18),Vector3(.36,.66,.36))],
	"pine_chair": [AABB(Vector3(-.21,0.,-.27),Vector3(.42,.84,.48))],
	"pine_table": [AABB(Vector3(-1.,0.,-.42),Vector3(2.,.75,.84))],
	"pine_lamp": [AABB(Vector3(-.11,0.,-.08),Vector3(.35,.48,.16))],
	"pine_logs": [AABB(Vector3(-.85,0.,-.20),Vector3(1.7,1.16,.40))],
	"pine_bench": [AABB(Vector3(-1.5,0.,-.39),Vector3(3.,1.64,.77))],
	"pine_micro": [AABB(Vector3(-.51,0.,-.2),Vector3(.88,.44,.39))],
	"pine_glove": [AABB(Vector3(-.88,0.,-.35),Vector3(1.98,1.91,.92))],
	"pine_saw": [AABB(Vector3(-.58,0.,-.43),Vector3(1.16,1.41,.85))],
	"pine_hood": [AABB(Vector3(-.9,0.,-.43),Vector3(1.8,2.42,.87))],
	"pine_drawers": [AABB(Vector3(-.62,0.,-.32),Vector3(1.24,1.16,1.07))],
	"pine_rack": [AABB(Vector3(-1.23,0.,-.29),Vector3(2.46,2.24,.59))],
	"pine_tray": [AABB(Vector3(-1.17,0.,-.40),Vector3(2.34,1.38,.80))],
	"pine_slate_a": [AABB(Vector3(-1.48,0.,-.35),Vector3(2.96,2.2,.70))],
	"pine_slate_b": [AABB(Vector3(-.96,0.,-.35),Vector3(1.92,2.15,.70))],
	"pine_notice": [AABB(Vector3(-.87,-.56,0.),Vector3(1.74,1.12,.04))],
	"pine_optic": [AABB(Vector3(-1.5,0.,-.6),Vector3(3.,1.07,1.22))],
	"pine_lathe": [AABB(Vector3(-.72,0.,-.29),Vector3(1.44,1.54,.62))],
	"pine_drill": [AABB(Vector3(-.21,0.,-.25),Vector3(.42,1.79,.57))],
	"pine_grind": [AABB(Vector3(-1.22,0.,-.9),Vector3(2.53,1.36,1.8))],
	"pine_solder": [AABB(Vector3(-1.,0.,-.39),Vector3(2.,1.71,.78))],
	"pine_bins": [AABB(Vector3(-.92,0.,-.2),Vector3(1.84,2.,.4))],
	"pine_vice": [AABB(Vector3(-1.2,0.,-.36),Vector3(2.4,1.86,.88))],
	"pine_show_a": [AABB(Vector3(-.52,0.,-.52),Vector3(1.04,1.66,1.12))],
	"pine_show_b": [AABB(Vector3(-.52,0.,-.52),Vector3(1.04,1.66,1.12))],
	"pine_show_c": [AABB(Vector3(-.52,0.,-.52),Vector3(1.04,1.66,1.12))],
	# Slices of the ring it is.
	"pine_dish_foot": [AABB(Vector3(-4.9,0.,-1.9),Vector3(9.8,2.5,3.8)),AABB(Vector3(-4.52,0.,1.9),Vector3(9.04,2.5,1.56)),AABB(Vector3(-4.52,0.,-3.46),Vector3(9.04,2.5,1.56)),
		AABB(Vector3(-3.47,0.,3.46),Vector3(6.94,2.5,1.04)),AABB(Vector3(-3.47,0.,-4.5),Vector3(6.94,2.5,1.04)),AABB(Vector3(-1.95,0.,4.5),Vector3(3.9,2.5,.4)),AABB(Vector3(-1.95,0.,-4.9),Vector3(3.9,2.5,.4))],
	"pine_watch": [AABB(Vector3(-.39,0.,-.68),Vector3(.78,1.72,1.09))],
	"pine_stove": [AABB(Vector3(-.85,0.,-.55),Vector3(1.7,1.2,1.2))],
	"pine_bar": [AABB(Vector3(-2.,0.,-.36),Vector3(4.,1.56,.72))],
	"pine_screen": [AABB(Vector3(-.41,0.,-.33),Vector3(.82,1.85,.66))],
	"pine_mast": [AABB(Vector3(-.22,0.,-.22),Vector3(.44,5.,.58)),AABB(Vector3(.79,0.,.39),Vector3(.22,.42,.22))],
	"pine_dial": [AABB(Vector3(-.9,0.,-.9),Vector3(1.8,.93,1.8))],
	"pine_cairn": [AABB(Vector3(-.55,0.,-.58),Vector3(1.1,1.45,1.13))],
	"boulder_a": [AABB(Vector3(-.56,0.,-.59),Vector3(1.40,.80,1.21))],
	"boulder_b": [AABB(Vector3(-.69,0.,-.82),Vector3(1.37,.57,1.34))],
	"boulder_c": [AABB(Vector3(-.50,0.,-.35),Vector3(1.48,.36,1.21))],
	"court_bin": [AABB(Vector3(-.23,0.,-.23),Vector3(.46,1.05,.46))],
	"court_hoop": [AABB(Vector3(-.40,0.,-.03),Vector3(.80,.80,.06))],
	"court_ext": [AABB(Vector3(-.11,.48,0.),Vector3(.21,1.12,.20))],
	"court_exit": [],
	"court_scope": [AABB(Vector3(-.22,0.,-.32),Vector3(.44,1.36,.77)),AABB(Vector3(-.29,1.10,.12),Vector3(.58,.22,.15))],
	"bench": Finishes.BENCH,
	"room_pendant": [],
	"room_locker": [AABB(Vector3(-2.,0.,0.),Vector3(4.,2.38,.38))],
	"room_plant": [AABB(Vector3(-.2,0.,-.23),Vector3(.47,1.18,.46))],
	"room_cabinet": [AABB(Vector3(-.9,0.,0.),Vector3(1.8,1.05,.42))],
	"ctrl_chair": [AABB(Vector3(-.32,0.,-.30),Vector3(.64,1.10,.62))],
	"ctrl_console": [AABB(Vector3(-.87,0.,-.43),Vector3(1.74,1.12,.86))],
}

## A model in a building's own axes, facing inward or turned by quarters, `y` up from the floor.
static func stand(p: Plot, id: String, u: float, w: float, quarters := 0, y := 0.) -> void:
	p.put(id,u,y,w,quarters,SOLID[id],false)

## The same in a place's own metres, turned by any angle.
static func lay(on: Precinct, id: String, at: Vector3, yaw := 0., big := 1.) -> void:
	on.put(id,Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*big),at),SOLID[id],false)

# TIMBER

## A squared timber from a to z, `wide` across and `high` deep.
static func plank(out: Masonry, a: Vector3, z: Vector3, wide: float, high: float, mat: String) -> void:
	var along := (z-a).normalized()
	var side := along.cross(Vector3.UP if absf(along.y)<.99 else Vector3.RIGHT).normalized()
	var up := side.cross(along)
	var batch := out.batch(mat)
	batch.start(along,a)
	var s := side*wide*.5
	var u := up*high*.5
	for face: Array in [[s,u,side],[-s,u,-side],[u,s,up],[-u,s,-up]]:
		batch.quad(a+face[0]+face[1],z+face[0]+face[1],z+face[0]-face[1],a+face[0]-face[1],face[2])
	batch.quad(a+s+u,a+s-u,a-s-u,a-s+u,-along)
	batch.quad(z+s+u,z+s-u,z-s-u,z-s+u,along)

## One side of a roof: from the ridge a to b, falling by `fall` for each metre out, `wide` metres out. Its courses
## run level with the butts down.
static func slope(out: Masonry, a: Vector3, b: Vector3, fall: Vector3, wide: float, thick: float, top: String, under: String) -> void:
	var down := fall.normalized()
	var along := (b-a).normalized()
	var n := along.cross(down)
	if n.y<0.: n = -n
	var far := fall*wide
	var batch := out.batch(top)
	batch.start(n.cross(down),a)
	batch.quad(a,b,b+far,a+far,n)
	var deep := -n*thick
	out.batch(under).start(along,b)
	out.batch(under).quad(a+deep,b+deep,b+far+deep,a+far+deep,-n)
	var edge := out.batch("room_zinc")
	edge.start(along,a)
	edge.quad(a+far,b+far,b+far+deep,a+far+deep,Vector3(down.x,0.,down.z).normalized())
	for q: Vector3 in [a,b]: edge.quad(q,q+far,q+far+deep,q+deep,along*(1. if q==b else -1.))

## Gabled roofs side by side over a hall: `n` of them with their ridges running back from its front, `rise` over
## the flat deck at `base`. Each front gable is boards between timbers, with a tall slot of glass in it.
static func gables(out: Masonry, p: Plot, half: float, deep: float, base: float, n: int, rise: float, roof: String, skin: String, timber: String, under: String) -> void:
	var span := 2.*half/n
	const OVER := 1.5
	for i in n:
		var u := -half+span*(i+.5)
		var r := span*.5
		var fall := rise/r
		var beyond := .75
		for s: float in [-1.,1.]:
			# Two that meet share a gutter; the outermost run on over the wall.
			var wide := r+(beyond if (i==0 and s<0.) or (i==n-1 and s>0.) else 0.)
			slope(out,p.at(u,base+rise+.16,-OVER),p.at(u,base+rise+.16,deep+.9),p.turn*Vector3(s,-fall,0.),wide,.16,roof,under)
			for w: float in [-OVER-.02,deep+.92]: plank(out,p.at(u,base+rise+.10,w),p.at(u+s*wide,base+rise+.10-fall*wide,w),.05,.34,timber)
			for k in 5:
				var d := r*(k+.5)/5.
				plank(out,p.at(u+s*d,base+rise-.16-fall*d,-OVER+.1),p.at(u+s*d,base+rise-.16-fall*d,-.1),.12,.22,timber)
		for w: float in [-.30,deep+.30]:
			var way := p.turn*Vector3(0.,0.,-1. if w<0. else 1.)
			var batch := out.batch(skin)
			batch.start(Vector3.UP,p.at(u,base,w))
			batch.tri(p.at(u-r,base,w),p.at(u+r,base,w),p.at(u,base+rise,w),way)
		# The truss that stands before the boards, and the glass between its posts.
		plank(out,p.at(u-r,base+.04,-.42),p.at(u+r,base+.04,-.42),.20,.30,timber)
		for s: float in [-1.,1.]:
			plank(out,p.at(u+s*r*.98,base+.12,-.42),p.at(u,base+rise-.06,-.42),.20,.28,timber)
			plank(out,p.at(u+s*r*.18,base,-.42),p.at(u+s*r*.18,base+rise-fall*r*.18-.1,-.42),.16,.16,timber)
			plank(out,p.at(u+s*r*.18,base+.1,-.42),p.at(u+s*r*.56,base+rise-fall*r*.56-.1,-.42),.14,.18,timber)
		var top := base+rise-fall*r*.18-.35
		out.box(p.aabb(Vector2(u-r*.18+.08,u+r*.18-.08),Vector2(base+.2,top),Vector2(-.36,-.33)),"court_dim",0.)
		for y: float in [lerpf(base,top,.36),lerpf(base,top,.68)]: out.box(p.aabb(Vector2(u-r*.18+.08,u+r*.18-.08),Vector2(y-.03,y+.03),Vector2(-.42,-.34)),timber,0.)
		if i==0: continue
		var z0 := p.at(-half+span*i,base+.10,-OVER-.1)
		var z1 := p.at(-half+span*i,base+.10,deep+.9)
		plank(out,z0,z1,.44,.10,"room_zinc")
	# Water comes down from each gutter by a pipe at the wall.
	for i in range(1,n):
		var u := -half+span*i
		out.tube(PackedVector3Array([p.at(u,base,-OVER),p.at(u,base-.5,-1.1),p.at(u,base-.9,-.26),p.at(u,.2,-.26)]),.06,"room_zinc",8)

## A long building's face: field stone to the sill with a coping on it. What stands before it are blocks.
static func plinth(out: Masonry, p: Plot, half: float, deep: float, door: float, stone: String) -> void:
	for run: Vector2 in [Vector2(-half-.07,-door),Vector2(door,half+.07)]:
		out.box(p.aabb(run,Vector2(-.1,1.16),Vector2(-.09,0.)),stone,.02,p.turn.x)
		out.box(p.aabb(run,Vector2(1.16,1.24),Vector2(-.14,.02)),"green_granite",.012)
	for side: float in [-1.,1.]:
		var u := Vector2(minf(side*half,side*(half+.09)),maxf(side*half,side*(half+.09)))
		out.box(p.aabb(u,Vector2(-.1,1.16),Vector2(0.,deep)),stone,.02,p.turn.z)
	out.box(p.aabb(Vector2(-half,half),Vector2(-.1,1.16),Vector2(deep,deep+.09)),stone,.02,p.turn.x)

## A partition she sees over or through: boards to `low`, glass to `high`, posts, a cap. Along u at one w, or the reverse.
static func screen(p: Plot, u: Vector2, w: Vector2, high := 2.5, low := 1.) -> void:
	var along := u.y-u.x>w.y-w.x
	var run := u if along else w
	var at := .5*(w.x+w.y) if along else .5*(u.x+u.y)
	var put := func(a: Vector2, y: Vector2, t: float, mat: String, solid: bool, sight: bool) -> void:
		if along: p.block(a,y,Vector2(at-t,at+t),mat,solid,sight)
		else: p.block(Vector2(at-t,at+t),y,a,mat,solid,sight)
	put.call(run,Vector2(0.,low),.045,"room_soffit",true,true)
	put.call(run,Vector2(low,high),.010,"glass",true,false)
	put.call(run,Vector2(high,high+.08),.055,"court_oak",false,false)
	put.call(run,Vector2(low-.03,low+.03),.060,"court_oak",false,false)
	var n := maxi(1,roundi((run.y-run.x)/1.8))
	for i in n+1:
		var a := lerpf(run.x+.04,run.y-.04,float(i)/n)
		put.call(Vector2(a-.04,a+.04),Vector2(0.,high),.052,"court_oak",true,false)

## Rows of long lamps hung on wires from `roof`.
static func pendants(p: Plot, at: Array, y: float, quarters := 0) -> void:
	for q: Vector2 in at: stand(p,"room_pendant",q.x,q.y,quarters,y)

static func wires(out: Masonry, p: Plot, at: Array, y: float, roof: float, turned := false) -> void:
	for q: Vector2 in at:
		for s: float in [-1.2,1.2]:
			var u := q.x+(0. if turned else s)
			var w := q.y+(s if turned else 0.)
			out.rod(p.at(u,y,w),p.at(u,roof,w),.006,"court_steel",-1.,4)

# THE GARDEN

## A smooth line through `points`, a point about every `step`.
static func curve(points: Array, step := .8) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points.size()-1:
		var a: Vector2 = points[maxi(i-1,0)]
		var b: Vector2 = points[i]
		var c: Vector2 = points[i+1]
		var d: Vector2 = points[mini(i+2,points.size()-1)]
		var n := maxi(1,roundi(b.distance_to(c)/step))
		for k in n: out.append(b.cubic_interpolate(c,a,d,float(k)/n))
	out.append(points[-1])
	return out

## A strip along `line`, its UVs metres along it and in from its edge.
static func ribbon(out: Masonry, line: PackedVector2Array, half: float, y: float, mat: String) -> void:
	var batch := out.batch(mat)
	batch.start(Vector3.RIGHT,Vector3(line[0].x,y,line[0].y))
	batch.shift = Vector2.ZERO
	var first := batch.points.size()
	var far := 0.
	for i in line.size():
		var way := (line[mini(i+1,line.size()-1)]-line[maxi(i-1,0)]).normalized()
		var side := way.orthogonal()*half
		if i>0: far += line[i].distance_to(line[i-1])
		for k in 3:
			var q := line[i]+side*(k-1)
			batch.corner(Vector3(q.x,y,q.y),Vector3.UP,Vector3(way.x,0.,way.y),Vector2(far,half if k==1 else 0.))
	for i in line.size()-1:
		for k in 2:
			var q := first+i*3+k
			batch.face(q,q+1,q+4,Vector3.UP)
			batch.face(q,q+4,q+3,Vector3.UP)

## A round of gravel or water, `r` across from its middle.
static func round_(out: Masonry, c: Vector2, r: float, y: float, mat: String, wobble := 0.) -> void:
	const N := 28
	var batch := out.batch(mat)
	batch.start(Vector3.RIGHT,Vector3(c.x,y,c.y))
	batch.shift = Vector2.ZERO
	var first := batch.corner(Vector3(c.x,y,c.y),Vector3.UP,Vector3.RIGHT,Vector2(c.x,r))
	for k in N+1:
		var way := Vector2.from_angle(TAU*k/N)
		var p := c+way*r*(1.+wobble*sin(3.*TAU*k/N+c.x)+.6*wobble*sin(5.*TAU*k/N+c.y))
		batch.corner(Vector3(p.x,y,p.y),Vector3.UP,Vector3.RIGHT,Vector2(p.x,0.))
	for k in N: batch.face(first,first+1+k,first+2+k,Vector3.UP)

## Ground that swells between paths. `flat` says for each knot how far off the nearest path or edge is.
class Moss:
	const STEP := 1.
	const FAR := 7.
	var rect := Rect2()
	var grid := Vector2i.ZERO
	var off := PackedFloat32Array()
	var tall := PackedFloat32Array()

	func _init(over: Rect2) -> void:
		rect = over
		grid = Vector2i((over.size/STEP).round())+Vector2i.ONE
		off.resize(grid.x*grid.y)
		for j in grid.y:
			for i in grid.x: off[j*grid.x+i] = minf(FAR,minf(minf(i,grid.x-1-i),minf(j,grid.y-1-j))*STEP)

	## Keep it level within r of c.
	func level(c: Vector2, r: float) -> void:
		var at := (c-rect.position)/STEP
		var reach := (r+FAR)/STEP
		for j in range(maxi(0,ceili(at.y-reach)),mini(grid.y,floori(at.y+reach)+1)):
			for i in range(maxi(0,ceili(at.x-reach)),mini(grid.x,floori(at.x+reach)+1)):
				var d := maxf(0.,Vector2(i-at.x,j-at.y).length()*STEP-r)
				var k := j*grid.x+i
				if d<off[k]: off[k] = d

	func follow(line: PackedVector2Array, r: float) -> void:
		for i in range(0,line.size(),2): level(line[i],r)
		level(line[-1],r)

	## The heights over LEVEL, which are just under a path where one is.
	func swell(high: float, noise: FastNoiseLite) -> void:
		tall.resize(off.size())
		for j in grid.y:
			for i in grid.x:
				var k := j*grid.x+i
				var up := smoothstep(.35,FAR*.85,off[k])
				var p := rect.position+Vector2(i,j)*STEP
				tall[k] = -.03+up*high*(.62+.9*noise.get_noise_2d(p.x*4.,p.y*4.))+.06*smoothstep(.2,1.2,off[k])

	func field() -> Campus.Field:
		var up := PackedFloat32Array()
		up.resize(tall.size())
		for k in tall.size(): up[k] = LEVEL+tall[k]
		return Campus.Field.new(rect,grid,up)

	## `shade` says where needles lie thick: the trees.
	func node(trees: Array[Vector3], mat: Material) -> MeshInstance3D:
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var tints := PackedColorArray()
		points.resize(tall.size())
		normals.resize(tall.size())
		tints.resize(tall.size())
		for j in grid.y:
			for i in grid.x:
				var k := j*grid.x+i
				points[k] = Vector3(rect.position.x+i*STEP,LEVEL+tall[k],rect.position.y+j*STEP)
				var dx := tall[j*grid.x+mini(i+1,grid.x-1)]-tall[j*grid.x+maxi(i-1,0)]
				var dz := tall[mini(j+1,grid.y-1)*grid.x+i]-tall[maxi(j-1,0)*grid.x+i]
				normals[k] = Vector3(-dx,2.*STEP,-dz).normalized()
				tints[k] = Color(.12,1.-smoothstep(.0,1.1,off[k]),1.)
		for t in trees:
			var at := (Vector2(t.x,t.z)-rect.position)/STEP
			for j in range(maxi(0,ceili(at.y-4.)),mini(grid.y,floori(at.y+4.)+1)):
				for i in range(maxi(0,ceili(at.x-4.)),mini(grid.x,floori(at.x+4.)+1)):
					var k := j*grid.x+i
					tints[k].r = maxf(tints[k].r,1.05-.24*Vector2(i-at.x,j-at.y).length())
		var index := PackedInt32Array()
		for j in range(1,grid.y):
			for i in range(1,grid.x):
				var n := j*grid.x+i
				index.append_array([n-grid.x-1,n-grid.x,n,n-grid.x-1,n,n-1])
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = points
		data[Mesh.ARRAY_NORMAL] = normals
		data[Mesh.ARRAY_COLOR] = tints
		data[Mesh.ARRAY_INDEX] = index
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		var out := MeshInstance3D.new()
		out.name = "Moss"
		out.mesh = mesh
		out.material_override = mat
		out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return out

## A pine: the whole model near by, and past that the coarser one, which is also what casts its shadow.
static func pine(id: String, at: Transform3D, into: Node3D) -> void:
	const NEAR := 19.
	Garden.stand(id,at,into,0.,NEAR,GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	Garden.stand(id+"_mid",at,into,0.,NEAR,GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	Garden.stand(id+"_mid",at,into,NEAR,0.)

# SIGNS AND THRIFT

## A piece of a printed sheet (research.py), whose pixels are a millimetre each, drawn `wide` across.
static func picture(out: Masonry, mat: String, at: Transform3D, cell: Rect2, wide: float) -> void:
	var batch := out.batch(mat)
	batch.shift = Vector2.ZERO
	var high := wide*cell.size.y/cell.size.x
	var first := batch.points.size()
	for c: Vector2 in [Vector2(0.,0.),Vector2(1.,0.),Vector2(1.,1.),Vector2(0.,1.)]:
		batch.corner(at*Vector3((c.x-.5)*wide,(.5-c.y)*high,0.),at.basis.z,at.basis.x,(cell.position+c*cell.size)/1024.)
	batch.face(first,first+1,first+2,at.basis.z)
	batch.face(first,first+2,first+3,at.basis.z)

## A dark plate with pale letters, `wide` across, its middle at `at` and facing along at's +z.
static func plate(node: Node3D, out: Masonry, at: Transform3D, text: String, small := "", wide := 1.6) -> void:
	var high := .34 if small=="" else .46
	var x := at.basis.x*wide*.5
	var y := at.basis.y*high*.5
	var c := at.origin
	var n := at.basis.z
	var batch := out.batch("court_cast")
	batch.start(at.basis.x,c)
	batch.quad(c-x+y,c+x+y,c+x-y,c-x-y,n)
	for side: Array in [[x,y],[-x,y],[y,x],[-y,x]]: batch.quad(c+side[0]+side[1],c+side[0]-side[1],c+side[0]-side[1]-n*.03,c+side[0]+side[1]-n*.03,side[0].normalized())
	for row: Array in ([[text,0.,.00245]] if small=="" else [[text,.075,.00235],[small,-.125,.0013]]):
		var word := LaunchDress.sign_(row[0],72,row[2])
		word.transform = at*Transform3D(Basis.IDENTITY,Vector3(0.,row[1],.006))
		word.visibility_range_end = 60.
		node.add_child(word)

## What is small is not drawn from far off, and what is small or indoors casts no shadow anyone would miss.
static func thrift(on: Precinct, campus: Campus, node: Node3D, limits: Dictionary) -> void:
	var by := {}
	for id: String in limits: by[campus.models[id]] = limits[id]
	for child in node.get_children():
		if not child is MultiMeshInstance3D: continue
		var first: Vector3 = child.multimesh.get_instance_transform(0).origin
		if on.rooms.any(func(r: AABB) -> bool: return r.has_point(first+Vector3.UP*.1)): child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not by.has(child.multimesh.mesh): continue
		var row: Array = by[child.multimesh.mesh]
		child.visibility_range_end = row[0]
		child.lod_bias = .5
		if not row[1]: child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# THE CABLE CAR'S BOARD

## What it says at either end: when the cabin goes, and what it is like at the top, by the air's usual lapse.
static func tell_lift(campus: Campus, up: bool) -> Dictionary:
	var now: Dictionary = campus.screens.now
	var sky: Dictionary = now.get("sky",{})
	var line := Crescent.lift()
	var rise := line.b.y-line.a.y
	return {"up": up, "time": Screens.time(now.hour), "gone": now.get("trip")!=null, "minutes": roundi(line.duration/60.), "km": line.length/1000., "rise": roundi(rise),
		"wind": roundi(sky.get("wind",3.)), "from": sky.get("from","SW"), "temp": roundi(float(sky.get("temp",14.))-.0065*rise), "gust": sky.get("gust",sky.get("wind",3.)),
		"cover": sky.get("cover",.3), "rain": sky.get("rain",0.)}

static func paint_lift(s: Sheet, d: Dictionary) -> void:
	var k := s.size.y/420.
	s.box(Rect2(Vector2.ZERO,s.size),Screens.NIGHT)
	s.words(Vector2(28.,40.)*k,"Observatory" if d.up else "Research",roundi(44*k),Screens.GLOW)
	s.words(Vector2(s.size.x-28.*k,40.*k),d.time,roundi(32*k),Screens.GLOW,1)
	var state := "On its way" if d.gone else ("Held for wind" if d.gust>=20. else "Leaves when you are in")
	s.words(Vector2(28.,88.)*k,state,roundi(27*k),Color(.86,.68,.44))
	s.rule(Vector2(28.*k,116.*k),Vector2(s.size.x-28.*k,116.*k),Color(.24,.20,.16))
	# As far as the horizon is from that height, unless cloud or rain is in the way.
	var view := "In cloud" if d.cover>.85 else ("Rain" if d.rain>.2 else "%d km to the horizon" % roundi(3.57*sqrt(1800.)))
	var rows := [["The ride","%d min, %.1f km, %d m %s" % [d.minutes,d.km,absi(d.rise),"up" if d.up else "down"]],["Wind at the top","%d m/s %s" % [d.wind,d.from]],["Air at the top","%d °C" % d.temp],["The view",view]]
	for i in rows.size():
		var y: float = (156.+58.*i)*k
		s.words(Vector2(28.*k,y),rows[i][0],roundi(25*k),Screens.DIM)
		s.words(Vector2(s.size.x-28.*k,y),rows[i][1],roundi(27*k),Color(.90,.80,.64),1)
