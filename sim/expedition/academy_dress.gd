extends RefCounted

# What the Academic area's buildings have besides their blocks: pitched roofs and their timbers, the planetarium's
# drum and the sky inside it, the bridge of land over the line, planting, paint and signs.

const Plot := preload("res://sim/expedition/plot.gd")
const Masonry := preload("res://sim/expedition/masonry.gd")
const Garden := preload("res://sim/expedition/garden.gd")
const Shows := preload("res://sim/expedition/academy_shows.gd")
const LEVEL := Crescent.LEVEL

static func dress(campus: Campus, on: Academy, node: Node3D) -> void:
	var out := Masonry.new()
	_library(on,out)
	_home(on,out)
	_lecture(on,out)
	_drum(out)
	var shell := Masonry.new()
	_shell(shell)
	_grounds(on,node,out)
	_arrival(on,out)
	_portal(campus,node,out)
	var from := node.get_child_count()
	out.build(node,campus._finish)
	# What is on the ground or inside casts nothing worth drawing; the roofs and the boards do.
	for i in range(from,node.get_child_count()):
		var it: GeometryInstance3D = node.get_child(i)
		if not SHADY.any(func(id: String) -> bool: return it.material_override==campus.finishes[id]): it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	from = node.get_child_count()
	shell.build(node,campus._finish)
	for i in range(from,node.get_child_count()): node.get_child(i).layers = OUTSIDE
	bridge(campus,node)
	_plant(campus,on,node)
	Garden.fringes(on.blocks,LEVEL,node)
	_names(on,node)
	_quiet(campus,node)
	var works := Works.new()
	works.name = "Works"
	works.campus = campus
	works.on = on
	for gate in on.gates:
		if gate.kind=="annex": works.doors.append([gate,campus._panels(gate,node),-1.])
	works.sky = _sky(campus,node)
	works.globe = _globe(campus,on,node)
	node.add_child(works)

## What stands round the dark room but is not in it: its probe would leave the dome's outside as dark as the inside.
const OUTSIDE := 8
## What the lamps shine on. They reach through walls, and lighting the grounds would cost more than lighting the rooms.
const INSIDE := 16
const LIT: Array[String] = ["room_floor","room_wall","room_soffit","room_mat","court_mat","acad_lam","acad_carpet","acad_floor","acad_white","acad_slat","acad_rug","acad_dusk"]
const SHADY: Array[String] = ["acad_zinc","acad_zinc_b","acad_lam","dome","acad_lap"]

## What moves or arrives late: the doors, which are drawn here and not with the terrace's, the sky under the dome and the Moon's map.
class Works:
	extends Node
	var campus: Campus
	var on: Academy
	var doors := []
	var sky: Node3D
	var globe: MeshInstance3D
	var _since := 1.

	func _ready() -> void:
		var me: WeakRef = weakref(self)
		PlanetMaps.load_planet_map("Moon",func(map: Dictionary) -> void:
			var it: Works = me.get_ref()
			if it!=null: it._moon(map.color))

	func _moon(map: Texture2D) -> void:
		on.moon = map
		var skin := StandardMaterial3D.new()
		skin.albedo_texture = map
		skin.albedo_color = Color(1.7,1.66,1.6)
		skin.roughness = .62
		globe.material_override = skin

	func _process(dt: float) -> void:
		for row: Array in doors:
			if row[0].open==row[2]: continue
			row[2] = row[0].open
			campus._hang(row[0],row[1])
		_since += dt
		if _since<.5: return
		_since = 0.
		sky.basis = Shows.frame(Shows.sidereal(campus.screens.now.hour))

# Lamps as wide as the rooms they stand for, a dark planetarium, and models that are not drawn where nobody could see them.
static func _quiet(campus: Campus, node: Node3D) -> void:
	var indoors := {}
	for id: String in ["acad_study_a","acad_study_b"]: indoors[campus.models[id]] = 26.
	for id: String in ["court_door","court_ext","court_exit","acad_side","acad_lamp","acad_round","ctrl_chair","ctrl_table","ctrl_monitor","room_shelf","room_chart_stars","acad_pin","acad_shelf","acad_curtain"]: indoors[campus.models[id]] = 45.
	for id: String in Academy.MODELS:
		if not id in ["acad_cafe","acad_bike","acad_dial","acad_fount","acad_paint"]: indoors.get_or_add(campus.models[id],70.)
	# Thin bright metal a long way off is a spark in one pixel.
	var thin := [campus.models.acad_bike,campus.models.court_hoop]
	var lit := LIT.map(func(id: String) -> Material: return campus.finishes[id])
	for child in node.get_children():
		if child is MultiMeshInstance3D and indoors.has(child.multimesh.mesh):
			child.visibility_range_end = indoors[child.multimesh.mesh]
			child.lod_bias = .6
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			child.layers |= INSIDE
		elif child is MultiMeshInstance3D and thin.has(child.multimesh.mesh): child.visibility_range_end = 60.
		elif child is MeshInstance3D and lit.has(child.material_override): child.layers |= INSIDE
		elif child is Light3D:
			child.light_cull_mask = INSIDE
			child.light_specular = .15
			if child is AreaLight3D: child.area_size.y = 2.4
		elif child is ReflectionProbe and Vector2(child.position.x-Academy.PLANET.x,child.position.z-Academy.PLANET.z).length()<16.:
			child.ambient_color = Color(.55,.50,.62)
			child.ambient_color_energy = .8 if child.size.x>12. else .5
			child.reflection_mask = 0xfffff&~OUTSIDE

# PIECES

# A square-cut length of timber or steel from a to b, `wide` across and `high` toward `up`.
static func beam(out: Masonry, a: Vector3, b: Vector3, wide: float, high: float, mat: String, up := Vector3.UP) -> void:
	var way := (b-a).normalized()
	var side := way.cross(up).normalized()*wide*.5
	var top := side.cross(way).normalized()*high*.5
	var batch := out.batch(mat)
	batch.start(way,a)
	for row: Array in [[side,top],[-side,top],[top,side],[-top,side]]:
		var n: Vector3 = row[0]
		var t: Vector3 = row[1]
		batch.quad(a+n+t,b+n+t,b+n-t,a+n-t,n.normalized())
	for end: Vector3 in [a,b]: batch.quad(end+side+top,end-side+top,end-side-top,end+side-top,way if end==b else -way)

# A roof of two slopes over `half` to either side, its eaves at `low` and rising `pitch` to the metre, from w.x to w.y.
static func gable(out: Masonry, p: Plot, half: float, low: float, pitch: float, w: Vector2, top: String, under: String, thick := .24) -> void:
	var high := low+half*pitch
	for s: float in [-1.,1.]:
		var n: Vector3 = (p.turn*Vector3(s*pitch,1.,0.)).normalized()
		var at := func(u: float, y: float, k: float) -> Vector3: return p.at(s*u,y,k)
		var skin := out.batch(top)
		skin.start(p.turn*Vector3(s,-pitch,0.).normalized(),p.at(s,high,w.x))
		skin.quad(at.call(0.,high+thick,w.x),at.call(half,low+thick,w.x),at.call(half,low+thick,w.y),at.call(0.,high+thick,w.y),n)
		var boards := out.batch(under)
		boards.start(p.turn*Vector3(0.,0.,1.),p.at(s,high,w.x))
		boards.quad(at.call(0.,high,w.x),at.call(half,low,w.x),at.call(half,low,w.y),at.call(0.,high,w.y),-n)
		# The eaves with their gutter, and the boards that finish the ends.
		beam(out,at.call(half+.012,low+thick*.5,w.x),at.call(half+.012,low+thick*.5,w.y),.03,thick+.05,top)
		out.tube(PackedVector3Array([at.call(half+.10,low+thick*.55,w.x+.05),at.call(half+.10,low+thick*.55,w.y-.05)]),.065,"court_flash",10)
		for k: float in w_ends(w): beam(out,at.call(-.0,high+thick*.5,k),at.call(half+.03,low+thick*.5,k),.035,thick+.07,top,p.turn*Vector3(0.,1.,0.))
	beam(out,p.at(0.,high+thick+.01,w.x),p.at(0.,high+thick+.01,w.y),.30,.035,"court_flash")

static func w_ends(w: Vector2) -> Array:
	return [w.x-.012,w.y+.012]

# Whether a face of glass or boards fills the gable at depth w, over height `low`, both sides of it.
static func _infill(out: Masonry, p: Plot, half: float, from: float, low: float, pitch: float, w: float, mat: String, thick := .024) -> void:
	var peak := low+half*pitch
	var batch := out.batch(mat)
	batch.start(Vector3.UP,p.at(0.,from,w))
	for s: float in [-.5,.5]:
		var k := w+s*thick
		var n := p.turn*Vector3(0.,0.,signf(s))
		if low>from: batch.quad(p.at(-half,from,k),p.at(half,from,k),p.at(half,low,k),p.at(-half,low,k),n)
		batch.tri(p.at(-half,maxf(low,from),k),p.at(half,maxf(low,from),k),p.at(0.,peak,k),n)

static func _strip(out: Masonry, r: Rect2, up: float, mat: String) -> void:
	var y := LEVEL+up
	var batch := out.batch(mat)
	batch.start(Vector3.RIGHT if r.size.x>r.size.y else Vector3.BACK,Vector3(r.position.x,y,r.position.y))
	batch.quad(Vector3(r.position.x,y,r.position.y),Vector3(r.end.x,y,r.position.y),Vector3(r.end.x,y,r.end.y),Vector3(r.position.x,y,r.end.y),Vector3.UP)

static func _disc(out: Masonry, c: Vector3, r: Vector2, mat: String, n := 48) -> void:
	var batch := out.batch(mat)
	batch.start(Vector3.RIGHT,c)
	for i in n:
		var a := Vector3(cos(TAU*i/n),0.,sin(TAU*i/n))
		var b := Vector3(cos(TAU*(i+1)/n),0.,sin(TAU*(i+1)/n))
		if r.x>0.: batch.quad(c+a*r.x,c+b*r.x,c+b*r.y,c+a*r.y,Vector3.UP)
		else: batch.tri(c,c+a*r.y,c+b*r.y,Vector3.UP)

# THE LIBRARY

static func _library(on: Academy, out: Masonry) -> void:
	var p := on.library
	var half := Academy.NAVE
	var low := Academy.EAVES
	var pitch := Academy.PITCH
	var long := Academy.LONG
	var over := 1.3
	gable(out,p,half+over,low-over*pitch+.30,pitch,Vector2(-4.9,long+7.8),"acad_zinc","room_soffit")
	# Rafters on every pair of posts, tied across by a rod and hung from the ridge.
	var frames: Array[float] = [-4.2]
	for i in 11: frames.append(clampf(Academy.BAY*i,.2,long-.2))
	frames.append_array([long+4.2,long+7.])
	for w in frames:
		for s: float in [-1.,1.]: beam(out,p.at(s*(half+.13),low+.02,w),p.at(0.,low+(half+.13)*pitch+.02,w),.16,.42,"acad_lam",p.turn*Vector3(0.,1.,0.))
		out.rod(p.at(-half,low+.05,w),p.at(half,low+.05,w),.014,"metal",-1.,6)
		out.rod(p.at(0.,low+.05,w),p.at(0.,low+half*pitch-.1,w),.010,"metal",-1.,6)
	for s: float in [-1.,1.]:
		for u: float in [2.4,4.8,7.2]: beam(out,p.at(s*u,low+.16+(half-u)*pitch,-4.8),p.at(s*u,low+.16+(half-u)*pitch,long+7.7),.07,.14,"acad_lam",p.turn*Vector3(s*pitch,1.,0.))
		# The plate along the posts' heads, the clerestory's posts, and the rail over the aisle.
		beam(out,p.at(s*half,low-.06,-4.6),p.at(s*half,low-.06,long+7.4),.14,.26,"acad_lam")
		beam(out,p.at(s*half,Academy.AISLE+.42,0.),p.at(s*half,Academy.AISLE+.42,long),.16,.14,"acad_lam")
		for k in 41: beam(out,p.at(s*half,Academy.AISLE+.4,1.1*k),p.at(s*half,low-.1,1.1*k),.05,.09,"acad_lam",Vector3.FORWARD)
		# The aisle's eaves, and beams across under its boards.
		var e := s*(Academy.WIDE+.7)
		out.box(p.aabb(Vector2(minf(e,e+s*.03),maxf(e,e+s*.03)),Vector2(Academy.AISLE-.02,Academy.AISLE+.42),Vector2(-.93,long+.93)),"court_flash",.004)
		for w: float in [-.93,long+.9]: out.box(p.aabb(Vector2(minf(s*(half+1.2),e),maxf(s*(half+1.2),e)),Vector2(Academy.AISLE-.02,Academy.AISLE+.42),Vector2(w,w+.03)),"court_flash",.004)
		for i in range(1,10): beam(out,p.at(s*(half+.1),Academy.AISLE-.12,Academy.BAY*i),p.at(s*(Academy.WIDE-.1),Academy.AISLE-.12,Academy.BAY*i),.12,.24,"acad_lam")
	# The gables: glass to the rafters.
	for w: float in [.12,long-.12]:
		_infill(out,p,half,3.,low,pitch,w,"glass")
		for k in 9:
			var u := -7.6+1.9*k
			beam(out,p.at(u,3.,w),p.at(u,low+(half-absf(u))*pitch-.1,w),.06,.13,"acad_lam",p.turn*Vector3(0.,0.,1.))
		for y: float in [3.,5.9]: beam(out,p.at(-half,y,w),p.at(half,y,w),.13,.12,"acad_lam")
	# Lamps in the aisles' boards.
	for w in range(3,44,4):
		for u: float in [-19.4,-16.95,-14.5,-11.4,11.2,14.2,18.8]:
			var c := p.at(u,Academy.AISLE,w)
			out.rod(c,c-Vector3.UP*.012,.075,"court_steel",-1.,14)
			out.rod(c-Vector3.UP*.011,c-Vector3.UP*.014,.056,"lamp",-1.,14)
	# A plinth along the boards, and pipes from the gutters.
	out.box(p.aabb(Vector2(-Academy.WIDE-.03,-Academy.WIDE),Vector2(-.05,.24),Vector2(0.,long)),"court_base",.006)
	out.box(p.aabb(Vector2(Academy.WIDE,Academy.WIDE+.03),Vector2(-.05,.16),Vector2(0.,long)),"court_base",.006)
	for w: float in [.4,long-.4]:
		for s: float in [-1.,1.]: out.tube(PackedVector3Array([p.at(s*(Academy.WIDE+.10),Academy.AISLE,w),p.at(s*(Academy.WIDE+.10),.3,w),p.at(s*(Academy.WIDE+.22),.12,w)]),.045,"court_flash",10)
	# Brass lines where the floor changes, and the frames of its screens.
	for w: Vector2 in [Vector2(1.2,long-1.)]: out.box(p.aabb(Vector2(-half-.2,-half-.186),Vector2(0.,.010),w),"brass",0.)
	out.box(p.aabb(Vector2(13.55,14.35),Vector2(1.08,2.16),Vector2(9.66,9.70)),"court_frame",.004)
	out.box(p.aabb(Vector2(13.1,20.3),Vector2(0.,.09),Vector2(9.68,9.70)),"acad_lam",.002)

static func _globe(campus: Campus, on: Academy, node: Node3D) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = .44
	ball.height = .88
	ball.radial_segments = 48
	ball.rings = 24
	out.mesh = ball
	out.name = "Moon"
	out.position = on.library.at(5.4,1.16,6.6)
	out.rotation = Vector3(0.,.6,deg_to_rad(1.5))
	out.material_override = campus._finish("room_moon")
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(out)
	return out

# HER ROOM

static func _home(on: Academy, out: Masonry) -> void:
	var p := on.home
	var h := Academy.ROOM.x
	var d := Academy.ROOM.y
	var y := Academy.ROOM.z
	const PITCH := .62
	gable(out,p,h+.55,y-.55*PITCH+.04,PITCH,Vector2(-2.1,d+.45),"acad_zinc_b","acad_white",.20)
	for w: Vector2 in [Vector2(.1,.206),Vector2(d-.1,d-.206)]:
		_infill(out,p,h,y,y,PITCH,w.x,"acad_lap",.2)
		_infill(out,p,h,y,y,PITCH,w.y,"room_wall",.008)
	# Its rafters show, and a beam runs the length of it.
	beam(out,p.at(0.,y+h*PITCH-.16,-2.),p.at(0.,y+h*PITCH-.16,d+.4),.10,.26,"acad_lam")
	for i in 6:
		var w := -1.8+1.55*i
		for s: float in [-1.,1.]: beam(out,p.at(s*(h+.5),y-.5*PITCH-.03,w),p.at(0.,y+h*PITCH-.05,w),.07,.13,"acad_lam",p.turn*Vector3(0.,1.,0.))
	for w: float in [1.3,4.4]: beam(out,p.at(-h+.1,y+.02,w),p.at(h-.1,y+.02,w),.09,.18,"acad_lam")
	# Frames round the openings, a sill to put things on, corner boards, and a plinth of stones.
	var view := Academy.HOME_VIEW
	for w: float in [view.x-.03,view.y]: out.box(p.aabb(Vector2(h-.23,h+.03),Vector2(.60,2.50),Vector2(w,w+.04)),"acad_lam",.004)
	out.box(p.aabb(Vector2(h-.36,h+.05),Vector2(.58,.62),view+Vector2(-.05,.05)),"acad_lam",.006)
	out.box(p.aabb(Vector2(h-.23,h+.03),Vector2(2.45,2.50),view+Vector2(-.03,.04)),"acad_lam",.004)
	out.box(p.aabb(Vector2(2.14,3.26),Vector2(1.10,1.15),Vector2(-.05,.28)),"acad_lam",.006)
	for u: float in [2.16,3.20]: out.box(p.aabb(Vector2(u,u+.04),Vector2(1.15,2.24),Vector2(-.03,.23)),"acad_lam",.004)
	out.box(p.aabb(Vector2(2.16,3.24),Vector2(2.2,2.25),Vector2(-.03,.23)),"acad_lam",.004)
	for u: float in [-1.12,1.05]: out.box(p.aabb(Vector2(u,u+.07),Vector2(0.,2.28),Vector2(-.03,.23)),"acad_lam",.004)
	out.box(p.aabb(Vector2(-1.12,1.12),Vector2(2.2,2.28),Vector2(-.03,.23)),"acad_lam",.004)
	for u: float in [-h-.02,h-.09]:
		for w: float in [-.02,d-.09]: out.box(p.aabb(Vector2(u,u+.11),Vector2(0.,y),Vector2(w,w+.11)),"acad_white",.004)
	out.box(p.aabb(Vector2(-h-.03,h+.03),Vector2(-.05,.12),Vector2(d,d+.03)),"court_base",.006)
	out.box(p.aabb(Vector2(-h-.03,-h),Vector2(-.05,.12),Vector2(0.,d)),"court_base",.006)
	# Rail over the window for the curtains, a lamp over the bed's end and one on the porch.
	out.rod(p.at(h-.30,2.56,view.x-.2),p.at(h-.30,2.56,view.y+.2),.012,"brass",-1.,8)
	for at: Vector3 in [p.at(-1.75,1.55,d-.22),p.at(1.5,1.95,-.02)]:
		out.rod(at,at-p.turn*Vector3(0.,0.,.10),.010,"brass",-1.,8)
		out.rod(at-p.turn*Vector3(0.,.06,.10),at-p.turn*Vector3(0.,-.06,.10),.055,"acad_shade",.040,14)
	out.rod(p.at(0.,y+1.4,3.1),p.at(0.,2.38,3.1),.006,"metal",-1.,6)
	out.rod(p.at(0.,2.40,3.1),p.at(0.,2.16,3.1),.10,"acad_shade",.20,20)
	# The stove's pipe goes on up through a collar in the roof.
	var pipe := p.at(1.6,3.4,.64)
	out.rod(pipe,pipe+Vector3.UP*1.55,.075,"ctrl_black",-1.,14)
	out.rod(pipe+Vector3.UP*1.6,pipe+Vector3.UP*1.7,.13,"ctrl_black",.02,14)
	out.box(p.aabb(Vector2(-h,h+2.4),Vector2(-.16,.004),Vector2(-2.64,-2.6)),"acad_lam",.004)

# THE LECTURE HALL

static func _lecture(on: Academy, out: Masonry) -> void:
	var p := on.lecture
	var f := Academy.FOYER
	var a := Academy.HALL
	# The floor that climbs, and the skirting that climbs with it.
	var u := a.x-.3
	var end := a.y-.3
	for s: Vector2 in [Vector2(f.y,Academy.SEATS.x),Academy.SEATS,Vector2(Academy.SEATS.y,end)]:
		var lo := Academy.rake(s.x)+.004
		var hi := Academy.rake(s.y)+.004
		var batch := out.batch("acad_carpet")
		batch.start(p.turn*Vector3.BACK,p.at(0.,lo,s.x))
		batch.quad(p.at(-u,lo,s.x),p.at(u,lo,s.x),p.at(u,hi,s.y),p.at(-u,hi,s.y),(p.at(0.,lo,s.x)-p.at(0.,hi,s.y)).cross(p.turn*Vector3.RIGHT).normalized()*signf((p.at(0.,lo,s.x)-p.at(0.,hi,s.y)).cross(p.turn*Vector3.RIGHT).y))
		for k: float in [-1.,1.]:
			beam(out,p.at(k*(u-.07),lo+.05,s.x),p.at(k*(u-.07),hi+.05,s.y),.02,.10,"acad_lam")
			# A light low on the wall shows where the floor goes.
			beam(out,p.at(k*(u-.08),lo+.18,s.x+.3),p.at(k*(u-.08),hi+.18,s.y-.1),.012,.016,"acad_shade")
	# Clouds of slats under the dark ceiling, with the lights between them.
	for i in 6:
		var w := 13.+2.9*i
		out.box(p.aabb(Vector2(-7.6,7.6),Vector2(a.z-1.35+.05*absf(i-2.),a.z-1.27+.05*absf(i-2.)),Vector2(w,w+2.1)),"acad_slat",.004)
		for k: float in [-6.,0.,6.]:
			for q: float in [.3,1.8]: out.rod(p.at(k,a.z-1.3,w+q),p.at(k,a.z-.05,w+q),.004,"metal",-1.,5)
		out.box(p.aabb(Vector2(-6.4,6.4),Vector2(a.z-1.16,a.z-1.12),Vector2(w+2.42,w+2.50)),"lamp",.004)
	# The screen's frame, and boards either side of it up to the ceiling.
	for k: float in [-1.,1.]:
		out.box(p.aabb(Vector2(minf(k*4.1,k*4.16),maxf(k*4.1,k*4.16)),Vector2(1.30,6.1),Vector2(f.y,f.y+.14)),"acad_lam",.004)
		out.box(p.aabb(Vector2(minf(k*4.4,k*6.1),maxf(k*4.4,k*6.1)),Vector2(.1,a.z-.4),Vector2(f.y,f.y+.05)),"acad_slat",.004)
		for w: float in [f.y-.27,f.y]:
			for q: float in [6.06,8.26]: out.box(p.aabb(Vector2(minf(k*q,k*(q+.08)),maxf(k*q,k*(q+.08))),Vector2(0.,2.54),Vector2(w-.02,w+.06)),"acad_lam",.004)
			out.box(p.aabb(Vector2(minf(k*6.06,k*8.34),maxf(k*6.06,k*8.34)),Vector2(2.46,2.54),Vector2(w-.02,w+.06)),"acad_lam",.004)
	for y: float in [1.29,6.05]: out.box(p.aabb(Vector2(-4.16,4.16),Vector2(y,y+.06),Vector2(f.y,f.y+.14)),"acad_lam",.004)
	# Outside: fins over the boards of the tall box, copings, gutters and pipes.
	for k: float in [-1.,1.]:
		for i in 15:
			var w := f.y+.6+1.5*i
			out.box(p.aabb(Vector2(minf(k*a.x,k*(a.x+.10)),maxf(k*a.x,k*(a.x+.10))),Vector2(.3,a.z),Vector2(w-.035,w+.035)),"acad_lam",.004,Vector3.UP)
		out.box(p.aabb(Vector2(minf(k*a.x,k*(a.x+.03)),maxf(k*a.x,k*(a.x+.03))),Vector2(-.05,.3),Vector2(f.y,a.y)),"court_base",.006)
		out.box(p.aabb(Vector2(minf(k*(a.x+.13),k*(a.x+.18)),maxf(k*(a.x+.13),k*(a.x+.18))),Vector2(a.z-.03,a.z+.46),Vector2(f.y-.43,a.y+.18)),"court_flash",.006)
		out.box(p.aabb(Vector2(minf(k*(f.x+.9),k*(f.x+.93)),maxf(k*(f.x+.9),k*(f.x+.93))),Vector2(f.z-.03,f.z+.46),Vector2(-2.83,f.y+.33)),"court_flash",.006)
		out.box(p.aabb(Vector2(minf(k*f.x,k*(f.x+.03)),maxf(k*f.x,k*(f.x+.03))),Vector2(-.05,.24),Vector2(0.,f.y)),"court_base",.006)
	out.box(p.aabb(Vector2(-a.x-.18,a.x+.18),Vector2(a.z-.03,a.z+.46),Vector2(f.y-.45,f.y-.40)),"court_flash",.006)
	out.box(p.aabb(Vector2(-f.x-.93,f.x+.93),Vector2(f.z-.03,f.z+.46),Vector2(-2.83,-2.80)),"court_flash",.006)
	for i in range(-12,13):
		out.box(p.aabb(Vector2(.78*i-.035,.78*i+.035),Vector2(f.z+.40,a.z),Vector2(f.y-.34,f.y-.24)),"acad_lam",.004,Vector3.UP)
	for k in 10:
		for w: float in [-1.5,1.6,6.6]:
			var c := p.at(-18.+4.*k,f.z,w)
			out.rod(c,c-Vector3.UP*.012,.075,"court_steel",-1.,14)
			out.rod(c-Vector3.UP*.011,c-Vector3.UP*.014,.056,"lamp",-1.,14)

# THE PLANETARIUM

const RIM := 2.7

static func _around(out: Masonry, mat: String, c: Vector3, r: float, y: Vector2, inside: bool, open := 0., n := 72) -> void:
	var batch := out.batch(mat)
	batch.start(Vector3.UP,c+Vector3(r,y.x,0.))
	for i in n:
		var a := TAU*i/n
		var b := TAU*(i+1)/n
		if open>0. and absf(angle_difference(.5*(a+b),PI*.5))*r<open: continue
		var na := Vector3(cos(a),0.,sin(a))
		var nb := Vector3(cos(b),0.,sin(b))
		var way := -1. if inside else 1.
		batch.patch([c+na*r+Vector3.UP*y.x,c+nb*r+Vector3.UP*y.x,c+nb*r+Vector3.UP*y.y,c+na*r+Vector3.UP*y.y],[na*way,nb*way,nb*way,na*way])

# Part of a sphere about `c`, from `low` radians up to its top.
static func _cap(out: Masonry, mat: String, c: Vector3, r: float, low: float, inside: bool, rings := 10, n := 64) -> void:
	var batch := out.batch(mat)
	batch.start(Vector3.UP,c+Vector3.UP*r)
	for j in rings:
		for i in n:
			var ns: Array[Vector3] = []
			for k: Vector2 in [Vector2(j,i),Vector2(j,i+1),Vector2(j+1,i+1),Vector2(j+1,i)]:
				var e := lerpf(low,PI*.5,k.x/rings)
				ns.append(Vector3(cos(e)*cos(TAU*k.y/n),sin(e),cos(e)*sin(TAU*k.y/n)))
			var ps: Array[Vector3] = []
			for q in ns: ps.append(c+q*r)
			if inside: for q in 4: ns[q] = -ns[q]
			batch.patch(ps,ns)

# Its outside: a drum of concrete behind battens, and the dome.
static func _shell(out: Masonry) -> void:
	var c := Academy.PLANET
	_around(out,"court_wall",c,10.92,Vector2(-.3,4.),false,1.3)
	# Battens round it and along the lobby.
	for i in 120:
		var a := TAU*(i+.5)/120.
		var way := Vector3(cos(a),0.,sin(a))
		if way.z>0. and absf(way.x*10.9)<4.: continue
		beam(out,c+way*10.98+Vector3.UP*.45,c+way*10.98+Vector3.UP*3.72,.075,.10,"acad_lam",way)
	for s: float in [-1.,1.]:
		for i in 9: beam(out,c+Vector3(s*3.85,.45,10.9+.52*i),c+Vector3(s*3.85,2.97,10.9+.52*i),.075,.10,"acad_lam",Vector3(s,0.,0.))
		for i in 5: beam(out,c+Vector3(s*(1.52+.52*i),.45,15.45),c+Vector3(s*(1.52+.52*i),2.97,15.45),.075,.10,"acad_lam",Vector3.BACK)
	_around(out,"court_flash",c,11.12,Vector2(3.72,4.06),false)
	_disc(out,c+Vector3.UP*4.06,Vector2(10.6,11.12),"court_flash",72)
	const ROUND := 11.3
	var mid := c+Vector3.UP*1.26
	var low := asin(2.8/ROUND)
	_cap(out,"dome",mid,ROUND,low,false)
	for i in 24:
		var seam := PackedVector3Array()
		var way := Vector3(cos(TAU*i/24.),0.,sin(TAU*i/24.))
		for k in 9:
			var e := lerpf(low,PI*.48,k/8.)
			seam.append(mid+(way*cos(e)+Vector3.UP*sin(e))*(ROUND+.01))
		out.tube(seam,.028,"dome",5)
	out.rod(mid+Vector3.UP*(ROUND-.1),mid+Vector3.UP*(ROUND+.35),.7,"court_flash",.5,24)

static func _drum(out: Masonry) -> void:
	var c := Academy.PLANET
	# Inside: velvet to over her head, a ledge with a glow behind it, and the dome the sky is thrown on.
	_disc(out,c,Vector2(0.,10.4),"acad_carpet",72)
	_around(out,"acad_dusk",c,10.28,Vector2(.12,RIM-.2),true,1.3)
	_around(out,"acad_lam",c,10.26,Vector2(0.,.12),true,1.3)
	for i in 36:
		var a := TAU*(i+.5)/36.
		var way := Vector3(cos(a),0.,sin(a))
		if way.z>0. and absf(way.x*10.3)<1.7: continue
		beam(out,c+way*10.27+Vector3.UP*.12,c+way*10.27+Vector3.UP*(RIM-.2),.03,.02,"brass",way)
	_around(out,"acad_dark",c,10.28,Vector2(RIM-.2,RIM+.5),true)
	var dish := Academy.DOME
	_around(out,"acad_dark",c,dish+.10,Vector2(RIM-.12,RIM+.02),true)
	_around(out,"acad_cove",c,dish+.16,Vector2(RIM-.16,RIM-.04),false)
	_cap(out,"acad_dark",c+Vector3.UP*RIM,dish+.10,0.,true,12)
	# A strip along the edge of each way through the seats.
	for r: float in [3.0,8.75]:
		_disc(out,c+Vector3.UP*.006,Vector2(r,r+.03),"acad_cove",72)
	# The way in, with its curtains' rail.
	out.box(AABB(c+Vector3(-1.7,2.5,10.0),Vector3(3.4,.05,.08)),"brass",.004)
	out.box(AABB(c+Vector3(-3.8,2.52,10.1),Vector3(7.6,.5,.5)),"acad_dusk",.0)
	for x: float in [-1.5,1.42]: out.box(AABB(c+Vector3(x,0.,10.15),Vector3(.10,2.55,.75)),"acad_lam",.006)
	out.box(AABB(c+Vector3(-4.13,2.97,9.9),Vector3(8.26,.36,.03)),"court_flash",.004)
	out.box(AABB(c+Vector3(-4.13,2.97,17.0),Vector3(8.26,.36,.03)),"court_flash",.004)
	for x: float in [-4.13,4.10]: out.box(AABB(c+Vector3(x,2.97,10.2),Vector3(.03,.36,6.8)),"court_flash",.004)
	out.box(AABB(c+Vector3(-.80,1.06,12.495),Vector3(1.6,1.08,.012)),"court_frame",.004)
	for x: float in [-2.4,2.4]:
		out.rod(c+Vector3(x,3.,16.3),c+Vector3(x,2.985,16.3),.075,"court_steel",-1.,14)
		out.rod(c+Vector3(x,2.986,16.3),c+Vector3(x,2.982,16.3),.056,"lamp",-1.,14)

# The stars of the Bright Star Catalogue down to the fifth magnitude, the figures between them and the Milky Way, in the
# equator's axes. Works turns them with the hour.
static func _sky(campus: Campus, node: Node3D) -> Node3D:
	var out := Node3D.new()
	out.name = "Sky"
	out.position = Academy.PLANET+Vector3.UP*RIM
	var r := Academy.DOME
	var mat: ShaderMaterial = campus._finish("acad_star")
	mat.set_shader_parameter("rim",out.position.y)
	mat.set_shader_parameter("gain",2.4)
	var raw := FileAccess.get_file_as_bytes(BrightStars.DATA).to_float32_array()
	var data := PackedFloat32Array()
	var wide := BrightStars.RECORD/4
	for i in raw.size()/wide:
		var v := raw[i*wide+2]
		if v>5.: continue
		var way := Shows.way(raw[i*wide],raw[i*wide+1])
		var x := way.cross(Vector3.BACK if absf(way.z)<.95 else Vector3.RIGHT).normalized()
		var y := way.cross(x)
		var big := .030+.075*pow(10.,-.16*v)
		var lit := 2.6*pow(10.,-.20*v)
		# Some have no colour in the catalogue.
		var warm := .6 if is_nan(raw[i*wide+3]) else clampf(raw[i*wide+3],-.3,1.8)
		var c := Color(.70,.80,1.).lerp(Color(1.,.72,.45),smoothstep(-.2,1.6,warm))*lit
		data.append_array([x.x*big,y.x*big,way.x*big,way.x*r,x.y*big,y.y*big,way.y*big,way.y*r,x.z*big,y.z*big,way.z*big,way.z*r,c.r,c.g,c.b,1.])
	var card := ArrayMesh.new()
	var rows := []
	rows.resize(Mesh.ARRAY_MAX)
	rows[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1.,-1.,0.),Vector3(1.,-1.,0.),Vector3(1.,1.,0.),Vector3(-1.,1.,0.)])
	rows[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(-1.,-1.),Vector2(1.,-1.),Vector2(1.,1.),Vector2(-1.,1.)])
	rows[Mesh.ARRAY_INDEX] = PackedInt32Array([0,1,2,0,2,3])
	card.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,rows)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = card
	many.instance_count = data.size()/16
	many.buffer = data
	var stars := MultiMeshInstance3D.new()
	stars.multimesh = many
	stars.material_override = mat
	out.add_child(stars)
	# Lines and band as one mesh, coloured at its corners.
	var points := PackedVector3Array()
	var tints := PackedColorArray()
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color) -> void:
		points.append_array([a,b,c,a,c,d])
		tints.append_array([ca,ca,cb,ca,cb,cb])
	var said := Shows.figures()
	for id: String in said:
		for l: Array in said[id].lines:
			var a := Shows.way(l[0],l[1])
			var b := Shows.way(l[4],l[5])
			# Not quite to the stars they join.
			var way := (b-a).normalized()
			var n := maxi(1,ceili(a.angle_to(b)/.14))
			var side := a.cross(b).normalized()*.0009
			for k in n:
				var p := a.slerp(b,lerpf(.04,.96,float(k)/n))
				var q := a.slerp(b,lerpf(.04,.96,float(k+1)/n))
				quad.call((p-side)*r,(q-side)*r,(q+side)*r,(p+side)*r,Color(.045,.075,.12),Color(.045,.075,.12))
	var pole := Shows.way(192.86,27.13)
	var heart := Shows.way(266.4,-28.94)
	var third := pole.cross(heart)
	const N := 72
	for i in N:
		for j in range(-5,5):
			var ring: Array[Vector3] = []
			var lit: Array[Color] = []
			for k: Vector2 in [Vector2(i,j),Vector2(i+1,j),Vector2(i+1,j+1),Vector2(i,j+1)]:
				var a := TAU*k.x/N
				var b := deg_to_rad(3.4*k.y+2.*sin(3.*a+1.))
				ring.append((heart*cos(a)*cos(b)+third*sin(a)*cos(b)+pole*sin(b))*(r+.03))
				var near := .5+.5*cos(a)
				var glow := (.010+.030*near*near)*exp(-.5*(k.y/2.1)**2)*(1.+.35*sin(7.*a+k.y)+.25*sin(17.*a+2.*k.y))*(1.-.55*exp(-(k.y-.3)**2*1.4)*near)
				lit.append(Color(.95,.97,1.1)*glow*(0. if absf(k.y)==5. else 1.))
			for k: int in [0,1,2,0,2,3]:
				points.append(ring[k])
				tints.append(lit[k])
	var shape := ArrayMesh.new()
	rows = []
	rows.resize(Mesh.ARRAY_MAX)
	rows[Mesh.ARRAY_VERTEX] = points
	rows[Mesh.ARRAY_COLOR] = tints
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,rows)
	var band := MeshInstance3D.new()
	band.mesh = shape
	band.material_override = mat
	out.add_child(band)
	for it: GeometryInstance3D in [stars,band]:
		it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		it.visibility_range_end = 40.
	node.add_child(out)
	for k in 4:
		var way := Crescent.bearing(90.*k)
		var letter := LaunchDress.sign_("NESW"[k],96,.0032,Color(.62,.20,.12))
		letter.transform = Transform3D(Basis.looking_at(way),Academy.PLANET+way*(r+.02)+Vector3.UP*(RIM+.30))
		letter.visibility_range_end = 40.
		node.add_child(letter)
	return out

# THE GROUNDS

static func _grounds(on: Academy, node: Node3D, out: Masonry) -> void:
	for r: Rect2 in on.beds:
		var a := r.position
		var b := r.end
		var y := LEVEL+.38
		for z: float in [a.y,b.y-.16]: out.box(AABB(Vector3(a.x-.02,y,z-.01),Vector3(r.size.x+.04,.055,.18)),"court_kerb",.010)
		for x: float in [a.x,b.x-.16]: out.box(AABB(Vector3(x-.01,y,a.y+.16),Vector3(.18,.055,r.size.y-.32)),"court_kerb",.010)
		_strip(out,r.grow(-.15),.40,"court_mulch")
	# The library's terrace and what is round it.
	var p := on.library
	_strip(out,Rect2(64.,96.,44.,14.),.002,"court_pave")
	_strip(out,Rect2(83.,96.6,6.,13.4),.004,"court_walk")
	for x: float in [82.7,89.]: _strip(out,Rect2(x,96.6,.3,13.4),.005,"court_sett")
	out.box(p.aabb(Vector2(-Academy.WIDE,Academy.WIDE),Vector2(-.3,.004),Vector2(Academy.LONG,56.)),"pine_deck",0.)
	for w: float in [55.96]: out.box(p.aabb(Vector2(-Academy.WIDE-.04,Academy.WIDE+.04),Vector2(-.3,.03),Vector2(w,w+.08)),"acad_lam",.006)
	# Kerbs along the ways over the grass.
	for z: float in [115.,120.88]: out.box(AABB(Vector3(-44.4,LEVEL-.2,z),Vector3(41.4,.212,.12)),"court_kerb",.006)
	for x: float in [82.6,89.28]: out.box(AABB(Vector3(x,LEVEL-.2,110.),Vector3(.12,.212,28.5 if x<85. else 31.)),"court_kerb",.006)
	for x: float in [104.,109.88]: out.box(AABB(Vector3(x,LEVEL-.2,215.),Vector3(.12,.212,54.)),"court_kerb",.006)
	# The court's own pattern: a band of setts that carries the path to the lecture hall's door.
	for z: float in [114.7,121.]: _strip(out,Rect2(-56.,z,11.1,.3),.003,"court_sett")
	for z: float in [84.4,88.5]: _strip(out,Rect2(-74.,z,24.7,.3),.003,"court_sett")
	_model(on,out)
	for row: Array in FINGERS: _finger(node,out,row)

# The Sun and its planets along the way to the lecture hall, 1.38 m to the Sun's distance: mean distances in AU.
const WAY := [["Mercury",.387],["Venus",.723],["Earth",1.],["Mars",1.524],["Jupiter",5.203],["Saturn",9.537],["Uranus",19.19],["Neptune",30.07]]
const STEP := 1.36
static func _model(_on: Academy, out: Masonry) -> void:
	var from := -45.2
	out.rod(Vector3(from,LEVEL,115.5),Vector3(from,LEVEL+.008,115.5),.22,"brass",-1.,28)
	for row: Array in WAY:
		var c := Vector3(from+row[1]*STEP,LEVEL,115.5)
		out.rod(c,c+Vector3.UP*.007,.075 if row[1]<2. else .16,"brass",-1.,20)

## Posts at the crossings: where, and [name, the way it points in x and z].
const FINGERS := [[Vector2(-4.7,113.9),[["Lecture hall",Vector2(-1.,0.)],["Planetarium",Vector2(-1.,-.25)],["Station",Vector2(0.,1.)],["Planning room",Vector2(0.,-1.)]]],
	[Vector2(81.2,141.6),[["Library",Vector2(0.,-1.)],["Station",Vector2(.63,.78)],["Planning room",Vector2(-.63,-.78)]]],
	[Vector2(103.1,207.6),[["Car park, bus",Vector2(0.,1.)],["Station",Vector2(1.,0.)],["Library",Vector2(-.2,-1.)]]],
	[Vector2(-46.4,91.),[["Planetarium",Vector2(-1.,-.1)],["Lecture hall",Vector2(0.,1.)]]],
	[Vector2(111.2,264.4),[["Station, library",Vector2(-.35,-1.)],["Bus",Vector2(-1.,.1)]]]]

static func _finger(node: Node3D, out: Masonry, row: Array) -> void:
	var foot := Vector3(row[0].x,LEVEL,row[0].y)
	out.rod(foot,foot+Vector3.UP*2.92,.036,"green_post",-1.,14)
	out.rod(foot,foot+Vector3.UP*.05,.10,"green_post",.05,18)
	out.rod(foot+Vector3.UP*2.92,foot+Vector3.UP*2.96,.046,"green_post",.02,14)
	for i: int in row[1].size():
		var way := Vector3(row[1][i][1].x,0.,row[1][i][1].y).normalized()
		var text: String = row[1][i][0]
		var long := .30+.062*text.length()
		var c := foot+Vector3.UP*(2.76-.20*i)
		beam(out,c+way*.03,c+way*(.03+long),.022,.165,"green_post")
		var side := way.cross(Vector3.UP)
		for s: float in [-1.,1.]:
			var said := LaunchDress.sign_(("%s  ›" if s>0. else "‹  %s") % text,64,.0016)
			said.transform = Transform3D(Basis.looking_at(-side*s),c+way*(.05+long*.5)+side*s*.013)
			said.visibility_range_end = 36.
			node.add_child(said)

# The names over the doors.
static func _names(on: Academy, node: Node3D) -> void:
	var p := on.library
	var lib := LaunchDress.sign_("Library",150,.0040,Color(.93,.90,.84))
	lib.transform = p.frame()*Transform3D(Basis(Vector3.UP,PI),Vector3(0.,5.42,-4.40))
	var q := on.lecture
	var hall := LaunchDress.sign_("Lecture hall",150,.0034,Color(.93,.90,.84))
	hall.transform = q.frame()*Transform3D(Basis(Vector3.UP,PI),Vector3(-5.,Academy.FOYER.z+.215,-2.845))
	var dome := LaunchDress.sign_("Planetarium",150,.0028,Color(.93,.90,.84))
	dome.transform = Transform3D(Basis.IDENTITY,Academy.PLANET+Vector3(0.,3.15,17.045))
	for it: Label3D in [lib,hall,dome]: node.add_child(it)
	for row: Array in [[p,-13.4,2.32,.30,0.,"Workroom"],[p,-19.4,2.32,.30,0.,"Toilets"],[p,19.,2.32,9.68,PI,"Kitchen"],
			[q,-19.72,2.32,7.2,PI*.5,"Toilets"],[q,19.72,2.32,7.2,-PI*.5,"Projection"],[q,-19.72,2.32,3.8,PI*.5,"Speakers"]]:
		var it := LaunchDress.sign_(row[5],64,.0017,Color(.20,.22,.25))
		it.transform = (row[0] as Plot).frame()*Transform3D(Basis(Vector3.UP,row[4]),Vector3(row[1],row[2],row[3]))
		it.visibility_range_end = 26.
		node.add_child(it)

# Where the road ends: a circle round a tree, the bays' lines, a crossing, and kerbs.
static func _arrival(on: Academy, out: Masonry) -> void:
	var c := Vector3(112.,LEVEL,283.4)
	_disc(out,c+Vector3.UP*-.003,Vector2(4.3,10.6),"asphalt")
	_disc(out,c+Vector3.UP*.002,Vector2(0.,4.3),"bed")
	for r: float in [4.3]:
		for i in 40:
			var a := Vector3(cos(TAU*i/40.),0.,sin(TAU*i/40.))
			var b := Vector3(cos(TAU*(i+1)/40.),0.,sin(TAU*(i+1)/40.))
			beam(out,c+a*r+Vector3.UP*.02,c+b*r+Vector3.UP*.02,.15,.18,"court_kerb")
	for bay in on.bays:
		if bay.id!="bay": continue
		var at: Vector3 = bay.at
		var z := at.z-2.5
		for x: float in [at.x-1.35,at.x+1.27]: _strip(out,Rect2(x,z,.08,5.),.003,"court_line")
		if bay.wide: _strip(out,Rect2(at.x-.5,at.z-.5,1.,1.),.003,"court_line")
		# A stop for the wheels.
		var end := at.z+(-2.05 if at.z<284. else 2.05)
		out.box(AABB(Vector3(at.x-.8,LEVEL,end-.07),Vector3(1.6,.10,.14)),"court_kerb",.02)
	# From the bays across to the shelter.
	for i in 8: _strip(out,Rect2(98.1,281.2+.82*i,2.6,.42),.004,"court_line")
	for i in 4: _strip(out,Rect2(98.1,272.95+.78*i,2.6,.42),.004,"court_line")
	out.box(AABB(Vector3(66.,LEVEL-.2,272.6),Vector3(47.,.212,.15)),"court_kerb",.006)
	for z: float in [271.7,276.1,280.1]: _strip(out,Rect2(98.,z,2.8,.8),.005,"court_blister")
	_strip(out,Rect2(104.,262.9,6.,.8),.005,"court_blister")
	for z: float in [275.85,293.]: out.box(AABB(Vector3(66.,LEVEL-.2,z),Vector3(28. if z<280. else 35.6,.27,.15)),"court_kerb",.02)
	# Where the bus stands.
	_strip(out,Rect2(100.9,275.9,9.,.10),.004,"court_line")
	_strip(out,Rect2(118.5,296.,7.,.3),.004,"court_line")

# THE BRIDGE OF LAND

# How high its ground is over the walk's level: level over the line, falling to either side and to both ends.
const TOP := 6.02
static func _rise(x: float, z: float, mid: float) -> float:
	return minf(TOP,minf(TOP-(x-10.)*.42,TOP-.55-.80*maxf(0.,z-mid)))

# The line goes through the rise behind the station in a lined cut with land laid over it, which trees grow on.
static func _portal(campus: Campus, node: Node3D, out: Masonry) -> void:
	var c := Vector3(Crescent.DOCK.x,LEVEL,PORTAL.x)
	var rows: Array[Dictionary] = [{"id": "hall_mouth", "at": Transform3D(Basis.IDENTITY,c)},{"id": "hall_mouth", "at": Transform3D(Basis(Vector3.UP,PI),Vector3(c.x,c.y,PORTAL.y))}]
	campus.stand(rows,node)
	var long := PORTAL.y-PORTAL.x-4.
	for side: float in [-1.,1.]: out.box(AABB(c+Vector3(side*3.4-.1,-2.3,2.),Vector3(.2,7.4,long)),"hall_void",0.)
	out.box(AABB(c+Vector3(-3.4,5.,2.),Vector3(6.8,.2,long)),"hall_void",0.)
	for k in 7:
		for side: float in [-1.,1.]: out.box(AABB(c+Vector3(side*3.24-.04,3.4,5.+6.8*k),Vector3(.08,.10,1.4)),"lamp",0.)

## Where the line goes in and comes out again, along z.
const PORTAL := Vector2(309.,361.)

# The land over the line as it is drawn: rows of points along z, closer where the mouths are, with the first and the last
# row on its south and its north edge.
class Hump:
	var middle := Vector2.ZERO
	## Where each column is, across the line, and how far out from the middle its ends are.
	var xs := PackedFloat32Array()
	var ends := PackedFloat32Array()
	var rows := 0
	var points := PackedVector3Array()

	## Its height at p, or -INF off it.
	func at(p: Vector2) -> float:
		var x := p.x-middle.x
		if absf(x)>=xs[-1]: return -INF
		var i := clampi(xs.bsearch(x)-1,0,xs.size()-2)
		var u := clampf((x-xs[i])/(xs[i+1]-xs[i]),0.,1.)
		var z := p.y-middle.y
		if absf(z)>=lerpf(ends[i],ends[i+1],u): return -INF
		return lerpf(_down(i,z),_down(i+1,z),u)

	func _down(i: int, z: float) -> float:
		var j := (1.-signf(z)*pow(minf(absf(z)/ends[i],1.),1./.72))*.5*(rows-1)
		var k := clampi(floori(j),0,rows-2)
		return lerpf(points[k*xs.size()+i].y,points[(k+1)*xs.size()+i].y,j-k)

static func bridge(campus: Campus, node: Node3D) -> void:
	var c: Vector2 = Vector2(Crescent.DOCK.x,.5*(PORTAL.x+PORTAL.y))
	var half := .5*(PORTAL.y-PORTAL.x)
	# Columns close together where the wings of the mouths are, wider beyond them.
	var xs := PackedFloat32Array([0.,3.,5.9,6.3,6.8,7.3,7.8,8.3,8.8,9.3,9.8,11.,12.5,14.,16.,18.,20.,22.,25.,28.])
	const ROWS := 26
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var index := PackedInt32Array()
	var noise := campus._noise
	var wide := xs.size()*2-1
	var hump := Hump.new()
	hump.middle = c
	hump.rows = ROWS*2+1
	for j in ROWS*2+1:
		var t := 1.-float(j)/ROWS
		for i in wide:
			var x := xs[absi(i-xs.size()+1)]*signf(i-xs.size()+1)
			# Behind the face over the opening, and beside it out along the wing.
			var out_ := half-.4 if absf(x)<6.2 else half+minf((absf(x)-6.2)/.445,7.6)
			if absf(x)>9.6: out_ = half+7.6
			if j==0:
				hump.xs.append(x)
				hump.ends.append(out_)
			var z := out_*signf(t)*pow(absf(t),.72)
			var p := c+Vector2(x,z)
			var y := _rise(absf(x),absf(z),half-1.)
			var loose := smoothstep(6.5,13.,absf(x))
			y += loose*(.9*noise.get_noise_2d(p.x*5.,p.y*5.)+.3*noise.get_noise_2d(p.x*17.,p.y*17.))
			points.append(Vector3(p.x,LEVEL+maxf(y,-2.4),p.y))
	hump.points = points
	node.set_meta("hump",hump)
	for j in ROWS*2+1:
		for i in wide:
			var k := j*wide+i
			var dx := points[k+(1 if i<wide-1 else 0)]-points[k-(1 if i>0 else 0)]
			var dz := points[k+(wide if j<ROWS*2 else 0)]-points[k-(wide if j>0 else 0)]
			var n := dx.cross(dz).normalized()
			normals.append(n if n.y>0. else -n)
			if i==0 or j==0: continue
			for q: int in [k-wide-1,k-wide,k,k-wide-1,k,k-1]: index.append(q)
	# Godot's front is clockwise.
	if (points[index[1]]-points[index[0]]).cross(points[index[2]]-points[index[0]]).y>0.:
		for k in range(0,index.size(),3):
			var q := index[k+1]
			index[k+1] = index[k+2]
			index[k+2] = q
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var land := MeshInstance3D.new()
	land.name = "Bridge"
	land.mesh = mesh
	land.material_override = campus._finish("land")
	node.add_child(land)
	# What grows on it, thickest along its sides.
	var rng := RandomNumberGenerator.new()
	rng.seed = 83
	var far := Garden.Thicket.new()
	var trunks := PackedVector3Array()
	for k in 120:
		var q := Vector2(rng.randf_range(-24.,24.),rng.randf_range(-half-3.,half+3.))
		if absf(q.x)<12. and absf(q.y)>half-5. or absf(q.x)<9.6 and absf(q.y)>half-2.: continue
		var y := _rise(absf(q.x),absf(q.y),half-1.)
		if y<.6: continue
		var die := rng.randf()
		var id := "shrub_a" if die<.42 or absf(q.x)<4. and die<.7 else ("tree_b" if die<.62 else ("tree_c" if die<.74 else ("spruce_a" if die<.90 else "spruce_b")))
		var big := rng.randf_range(.65,1.15)
		var on := c+q
		var stem: float = Garden.KINDS[id].stem
		var lean := Vector2(hump.at(on+Vector2.RIGHT)-hump.at(on-Vector2.RIGHT),hump.at(on+Vector2.DOWN)-hump.at(on-Vector2.DOWN))*.5
		if not lean.is_finite() or stem>0. and lean.length()>Garden.STEEP or Roads.held().road.near(on).get("off",INF)<Roads.VERGE+2.6: continue
		far.add(id,Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(big,big*rng.randf_range(.9,1.2),big)),Vector3(on.x,maxf(hump.at(on),Campus.academic(on))-Garden.SUNK,on.y)),0.,rng)
		if stem>0.: trunks.append(Vector3(on.x,on.y,stem*big))
	node.set_meta("trunks",trunks)
	var wood := far.node(campus._finish("green_far"))
	wood.name = "Wood"
	node.add_child(wood)

# PLANTING

static func _plant(campus: Campus, on: Academy, node: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 29
	var grass: Array[Transform3D] = []
	var shrub: Array[Transform3D] = []
	var low: Array[Transform3D] = []
	for r: Rect2 in on.beds:
		var n := roundi(r.get_area()*1.9)
		for k in n:
			var q := r.position+Vector2(rng.randf_range(.38,r.size.x-.38),rng.randf_range(.38,r.size.y-.38))
			var drift := sin(q.x*.9+q.y*.7)+.6*sin(q.x*.31-q.y*.53+2.)
			var turn := Basis(Vector3.UP,rng.randf()*TAU)
			if drift>.25: grass.append(Transform3D(turn.scaled(Vector3.ONE*rng.randf_range(.65,1.05)),Vector3(q.x,LEVEL+.39,q.y)))
			elif drift>-.75: shrub.append(Transform3D(turn.scaled(Vector3.ONE*rng.randf_range(.6,.95)),Vector3(q.x,LEVEL+.39,q.y)))
			else: low.append(Transform3D(turn.scaled(Vector3(.34,.15,.34)*rng.randf_range(.8,1.2)),Vector3(q.x,LEVEL+.38,q.y)))
	# A line of it at the foot of the buildings, and in the turning circle.
	for k in 9: shrub.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*rng.randf_range(.8,1.1)),Vector3(112.+2.6*cos(k*.698),LEVEL,283.4+2.6*sin(k*.698))))
	Garden.strew(campus.models.court_grass,grass,"Grass",node,20.,60.)
	Garden.strew(campus.models.court_shrub,shrub,"Shrub",node,20.,90.,null,true)
	Garden.strew(campus.models.shrub_a,low,"Cover",node,20.,45.)
