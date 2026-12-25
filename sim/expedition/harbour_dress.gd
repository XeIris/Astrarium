extends RefCounted

# What Trade and Recreation has besides its blocks: the market's roof, what the exhibition shows, bands and lines in
# the paving, names over doors, the sand, and what grows in the beds, on the dunes and between the mole's rocks.

const Masonry := preload("res://sim/expedition/masonry.gd")
const Garden := preload("res://sim/expedition/garden.gd")
const Plot := preload("res://sim/expedition/plot.gd")
const LEVEL := Crescent.LEVEL
## The partitions either side of the exhibition, and the floor the lander stands on, half its side.
const SCREEN := 40.
const PAD := 5.6
const KEPT := [Vector2(-31.6,9.),Vector2(-27.8,9.),Vector2(-24.,9.),Vector2(-31.6,13.4),Vector2(-27.8,13.4),Vector2(-24.,13.4)]
## Room on the great wall for the Moon and for the planets.
const MOON := Vector3(-8.6,3.6,51.17)
const PLANETS := Vector3(5.6,3.7,51.17)

static func _label(on: HarbourPark, p: Plot, about: String, u: float, w: float, quarters: int) -> void:
	p.put("quay_label",u,0.,w,quarters,HarbourPark.SOLID.quay_label,false)
	var lean := Basis(Vector3.RIGHT,deg_to_rad(-38.))
	on.screen("label "+about,p.frame()*Precinct.quarter(Vector3(u,0.,w),quarters)*Transform3D(lean,Vector3(0.,1.02,0.)+lean.z*.0125),Vector2(.40,.27),480)

## The exhibition: the lander in the middle of the floor, engines on the left, suits and stones on the right, places
## kept for what is still to come, and a wall of displays at the far end with a long seat before it.
static func lay_show(on: HarbourPark, p: Plot) -> void:
	var solid := HarbourPark.SOLID
	# Outside: piers of brick along the glass, a porch, and cloth between them.
	for i in 10:
		var u := -39.7+8.822*i
		p.block(Vector2(u-.30,u+.30),Vector2(0.,11.),Vector2(-.42,0.),"quay_brick")
	for side: float in [-1.,1.]: p.block(Vector2(minf(side*2.5,side*3.5),maxf(side*2.5,side*3.5)),Vector2(0.,4.1),Vector2(-3.,0.),"quay_brick")
	p.block(Vector2(-4.2,4.2),Vector2(4.1,4.75),Vector2(-3.8,0.),"court_frame",false)
	p.block(Vector2(-4.1,4.1),Vector2(4.06,4.10),Vector2(-3.7,-.05),"court_soffit",false,false)
	for u: float in [-30.88,-22.06,-13.23,13.23,22.06,30.88]: p.put("quay_banner",u,8.8,-.62,2,[],false)
	for u: float in [-26.,0.,26.]:
		for w: Vector2 in [Vector2(6.,24.),Vector2(27.,45.)]:
			p.block(Vector2(u-2.,u+2.),Vector2(11.5,11.95),w,"court_flash",false,false)
			p.block(Vector2(u-1.8,u+1.8),Vector2(11.95,11.98),Vector2(w.x+.2,w.y-.2),"glass",false,false)
	on.lamps.append({"at": p.at(0.,8.1,26.), "reach": 17., "long": 70., "power": 120.})
	# A wall either side of the middle, which makes three rooms of it, with something to read on both its faces.
	for side: float in [-1.,1.]: p.block(Vector2(side*16.-.16,side*16.+.16),Vector2(0.,4.4),Vector2(18.6,33.4),"quay_dark")
	for row: Array in [["landings",-15.83,1],["descent",15.83,3],["rockets",-16.17,3],["jump",16.17,1]]:
		p.block(Vector2(row[1]-.03,row[1]+.03),Vector2(1.0,3.40),Vector2(23.9,28.1),"court_frame",false,false)
		on.screen(row[0],p.frame()*Transform3D(Basis(Vector3.UP,row[2]*PI*.5),Vector3(row[1]+(.032 if row[2]==1 else -.032),2.2,26.)),Vector2(4.,2.25),1280)
	for side: float in [-1.,1.]: p.put("bench",side*19.8,0.,26.,2+int(side),Finishes.BENCH)
	# The lander, on ground like the Moon's, a cord round it.
	p.block(Vector2(-PAD,PAD),Vector2(0.,.14),Vector2(26.-PAD,26.+PAD),"quay_dust",false,false)
	for side: float in [-1.,1.]:
		for k in 6:
			var at := -5.5+2.2*k
			p.put("quay_guardrail",at,0.,26.+side*6.6,0,solid.quay_guardrail,false)
			p.put("quay_guardrail",side*6.6,0.,26.+at,1,solid.quay_guardrail,false)
	p.block(Vector2(-3.2,3.2),Vector2(0.,7.),Vector2(22.8,29.2),"",true)
	_label(on,p,"lm",-2.4,18.9,2)
	for side: float in [-1.,1.]: p.put("bench",side*10.6,0.,26.,2+int(side),Finishes.BENCH)
	# The desk, and what it sells.
	p.put("quay_desk",11.6,0.,6.6,3,solid.quay_desk)
	for w: float in [4.2,6.8,9.4]: p.put("quay_bookshop",15.4,0.,w,3,solid.quay_bookshop)
	p.put("ctrl_chair",13.2,0.,6.4,3,LaunchPark.CHAIR,false)
	# A wall either side, for things to stand before.
	for side: float in [-1.,1.]: p.block(Vector2(minf(side*36.,side*17.),maxf(side*36.,side*17.)),Vector2(0.,4.4),Vector2(SCREEN,SCREEN+.3),"quay_dark")
	p.block(Vector2(-29.2,-24.8),Vector2(0.,.30),Vector2(30.8,35.2),"room_solid")
	p.put("quay_engine",-27.,.30,33.,3,solid.quay_engine)
	_label(on,p,"engine",-24.6,30.2,2)
	p.put("quay_sputnik",-13.4,4.9,14.,2,solid.quay_sputnik,false)
	_label(on,p,"sputnik",-13.4,11.8,2)
	p.block(Vector2(20.,33.),Vector2(0.,.30),Vector2(37.4,SCREEN-.02),"room_solid")
	for u: float in [22.6,26.5,30.4]: p.put("suit_stand",u,.30,39.2,2,LaunchPark.STAND,false)
	_label(on,p,"suit",26.5,36.6,2)
	for row: Array in [[21.4,20.,"rock"],[26.4,20.,"dust"],[31.4,20.,"shore"]]:
		p.put("quay_case",row[0],0.,row[1],2,solid.quay_case,false)
		_label(on,p,row[2],row[0]+1.1,row[1]-.5,2)
	p.put("quay_basalt",21.4,.872,20.,2,[],false)
	# Places kept, each under glass, each saying what for.
	for i in KEPT.size():
		var c: Vector2 = KEPT[i]
		p.block(Vector2(c.x-.27,c.x+.27),Vector2(0.,.06),Vector2(c.y-.27,c.y+.27),"court_frame")
		p.block(Vector2(c.x-.31,c.x+.31),Vector2(.06,1.02),Vector2(c.y-.31,c.y+.31),"room_solid")
		p.block(Vector2(c.x-.29,c.x+.29),Vector2(1.02,1.60),Vector2(c.y-.29,c.y+.29),"glass",true,false)
		for u: float in [-.285,.285]:
			for w: float in [-.285,.285]: p.block(Vector2(c.x+u-.011,c.x+u+.011),Vector2(1.02,1.60),Vector2(c.y+w-.011,c.y+w+.011),"court_frame",true,false)
		p.block(Vector2(c.x-.31,c.x+.31),Vector2(1.60,1.65),Vector2(c.y-.31,c.y+.31),"court_frame",true,false)
		p.block(Vector2(c.x-.28,c.x+.28),Vector2(.52,.90),Vector2(c.y-.33,c.y-.31),"court_frame",false,false)
		on.screen("label wait%d" % i,p.frame()*Transform3D(Basis(Vector3.UP,PI),Vector3(c.x,.71,c.y-.3315)),Vector2(.52,.351),480)
	for row: Array in [[-36.4,11.2,1],[-19.6,11.2,3]]: p.put("bench",row[0],0.,row[1],row[2],Finishes.BENCH)
	for u: float in [-36.,-20.]: p.put("quay_tub",u,0.,14.4,0,solid.quay_tub)
	# For children: a soft floor, paper, bricks, bags to sink into.
	p.block(Vector2(24.,38.6),Vector2(0.,.012),Vector2(2.,12.4),"quay_safe",false,false)
	p.put("quay_crayons",28.4,0.,6.,0,solid.quay_crayons)
	p.put("quay_bricks",34.4,0.,9.2,1,solid.quay_bricks)
	for row: Array in [[26.2,10.6,.4],[28.,11.2,2.],[37.4,4.6,1.1],[31.6,3.4,3.]]: on.put("quay_puff",p.frame()*Transform3D(Basis(Vector3.UP,row[2]),Vector3(row[0],0.,row[1])),solid.quay_puff)
	p.put("bench",38.,0.,8.,3,Finishes.BENCH)
	_label(on,p,"touch",23.,5.4,3)
	# The great wall.
	p.block(Vector2(-16.4,16.4),Vector2(0.,7.4),Vector2(51.2,51.62),"quay_dark")
	for row: Array in [["moon",-13.6],["planets",13.2]]: on.screen("label "+row[0],p.frame()*Transform3D(Basis(Vector3.UP,PI),Vector3(row[1],2.2,51.185)),Vector2(1.9,1.2825),760)
	for u: float in [-11.4,-9.,-6.6,3.2,5.6,8.]: p.put("bench",u,0.,44.6,0,Finishes.BENCH)
	# Behind the left wall a table to read at, behind the right one coffee.
	for u: float in [-33.,-30.,-24.,-21.]: p.put("quay_bookshop",u,0.,SCREEN+.48,0,solid.quay_bookshop)
	for u: float in [-26.,-20.]: on._shared(p,Vector2(u,46.4))
	for u: float in [22.,26.6]:
		p.put("quay_counter",u,0.,49.,2,solid.quay_counter)
		p.put("quay_backbar",u,0.,51.2,2,solid.quay_backbar)
	var hung := p.frame()*Precinct.quarter(Vector3(24.3,2.5,48.6),2)
	on.put("quay_board",hung,solid.quay_board,false)
	on.screen("stall coffee",hung*Transform3D(Basis.IDENTITY,Vector3(0.,0.,-.0015)),Vector2(.66,.50),480)
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	for at: Vector2 in [Vector2(21.,43.4),Vector2(24.8,43.),Vector2(28.8,43.6),Vector2(33.,43.2),Vector2(33.6,47.2)]:
		var q := p.at(at.x,0.,at.y)
		on._seats(q.x,q.z,rng,false,3)
	for row: Array in [[-4.6,1.4,0],[4.6,1.4,0],[-15.6,41.,1],[15.6,41.,1],[38.6,36.,1],[-38.6,24.,1]]: p.put("quay_tub",row[0],0.,row[1],row[2],solid.quay_tub)
	for u: float in [-6.4,18.6]: p.put("court_bin",u,0.,1.2 if u<0. else 41.4,0,[AABB(Vector3(-.23,0.,-.23),Vector3(.46,1.05,.46))])
	p.put("court_ext",3.2,0.,.36,0,[AABB(Vector3(-.11,.48,0.),Vector3(.21,1.12,.20))],false)

static func dress(on: HarbourPark, campus: Campus, node: Node3D, out: Masonry) -> void:
	_sand(on,campus,node)
	_roof(on,campus,node)
	_paving(out)
	_exhibits(on,campus,node,out)
	_names(on,node,out)
	_grow(on,campus,node)
	_rocks(on,campus,node)
	_thrift(campus,node)
	# Either hall has one light as wide as its floor, too wide to be mirrored in that.
	for light in node.get_children():
		if not light is AreaLight3D or light.area_size.x<50.: continue
		light.area_size.y = 34.
		light.light_specular = .12

# The beach as it is drawn: finer than the ground under it, and going down into that at its edges.
static func _sand(on: HarbourPark, campus: Campus, node: Node3D) -> void:
	var r := HarbourPark.SAND
	var grid := Vector2i(76,142)
	var step := r.size/Vector2(grid.x-1,grid.y-1)
	var points := PackedVector3Array()
	var tall := PackedFloat32Array()
	var n := grid.x*grid.y
	points.resize(n)
	tall.resize(n)
	for j in grid.y:
		for i in grid.x:
			var p := r.position+Vector2(i,j)*step
			var k := on._beach_at(p)
			var y := on.strand(p)
			if k<.96: y = lerpf(on.field.at(p)-.5,y,smoothstep(.35,.96,k))
			tall[j*grid.x+i] = y
			points[j*grid.x+i] = Vector3(p.x,y,p.y)
	var normals := PackedVector3Array()
	normals.resize(n)
	var index := PackedInt32Array()
	index.resize((grid.x-1)*(grid.y-1)*6)
	var at := 0
	for j in grid.y:
		for i in grid.x:
			var k := j*grid.x+i
			normals[k] = Vector3(tall[k-(1 if i>0 else 0)]-tall[k+(1 if i<grid.x-1 else 0)],2.*step.x,tall[k-(grid.x if j>0 else 0)]-tall[k+(grid.x if j<grid.y-1 else 0)]).normalized()
			if i==0 or j==0: continue
			for q: int in [k-grid.x-1,k-grid.x,k,k-grid.x-1,k,k-1]:
				index[at] = q
				at += 1
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var it := MeshInstance3D.new()
	it.name = "Sand"
	it.mesh = mesh
	it.material_override = campus._finish("quay_sand")
	it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(it)
	on.sand = Campus.Field.new(r,grid,tall)

# THE MARKET'S ROOF

# A squared timber from a to b, `wide` across and `deep` in the plane that holds `up`.
static func _beam(out: Masonry, a: Vector3, b: Vector3, wide: float, deep: float, mat: String, up := Vector3.UP) -> void:
	var batch := out.batch(mat)
	var along := (b-a).normalized()
	var side := along.cross(up).normalized()*wide*.5
	var top := side.cross(along).normalized()*deep*.5
	batch.start(along,a)
	for row: Array in [[side,top],[top,-side],[-side,-top],[-top,side]]:
		var n: Vector3 = row[0]
		var t: Vector3 = row[1]
		batch.quad(a+n-t,b+n-t,b+n+t,a+n+t,n.normalized())

# Three naves: zinc over boards on timber trusses, a band of glass either side of each ridge, and glazed gables.
# It is built apart from the rest because it throws the shade the market stands in.
static func _roof(on: HarbourPark, campus: Campus, node: Node3D) -> void:
	var p := on.market.plot
	var out := campus.masonry()
	var half := HarbourPark.NAVE*.5
	var y0 := HarbourPark.EAVES+.30
	var y1 := HarbourPark.RIDGE
	var w := Vector2(-1.5,on.market.deep+.5)
	var inward := p.at(0.,0.,1.)-p.at(0.,0.,0.)
	for nave in 3:
		var c := (nave-1)*HarbourPark.NAVE
		for side: float in [-1.,1.]:
			var on_ := func(t: float, w_: float, up := 0.) -> Vector3: return p.at(c+side*half*(1.-t),lerpf(y0,y1,t)+up,w_)
			var n: Vector3 = (p.at(side*(y1-y0),half,0.)-p.origin).normalized()
			for band: Vector2 in [Vector2(-.02,.58),Vector2(.86,1.)]:
				out.batch("quay_seam").start(inward,p.origin)
				out.batch("quay_seam").quad(on_.call(band.x,w.x,.15),on_.call(band.x,w.y,.15),on_.call(band.y,w.y,.15),on_.call(band.y,w.x,.15),n)
				out.batch("court_soffit").start(inward,p.origin)
				out.batch("court_soffit").quad(on_.call(band.x,w.x),on_.call(band.x,w.y),on_.call(band.y,w.y),on_.call(band.y,w.x),-n)
			out.batch("glass").quad(on_.call(.58,w.x,.13),on_.call(.58,w.y,.13),on_.call(.86,w.y,.13),on_.call(.86,w.x,.13),n)
			# Its edge over the gables, purlins, and the bars of the glass.
			for end: float in [w.x,w.y]: _beam(out,on_.call(-.02,end,.07),on_.call(1.,end,.07),.09,.30,"quay_green",n)
			for t: float in [.29,.58,.86]: _beam(out,on_.call(t,w.x,-.09),on_.call(t,w.y,-.09),.10,.18,"quay_plank",n)
			for k in 24: _beam(out,on_.call(.58,w.x+2.*k+.8,.12),on_.call(.86,w.x+2.*k+.8,.12),.05,.10,"quay_green",n)
		_beam(out,p.at(c,y1+.20,w.x),p.at(c,y1+.20,w.y),.34,.10,"quay_zinc")
		# Trusses: rafters, a tie of steel, a post and two struts.
		for i in 7:
			var at := minf(7.6*i,45.3)+.17
			for side: float in [-1.,1.]:
				_beam(out,p.at(c+side*half,y0-.24,at),p.at(c,y1-.24,at),.16,.34,"quay_plank")
				_beam(out,p.at(c+side*half*.5,(y0+y1)*.5-.30,at),p.at(c,y0+.75,at),.12,.14,"quay_plank")
				out.rod(p.at(c+side*half,y0-.10,at),p.at(c,y0+.62,at),.022,"court_steel",-1.,6)
			_beam(out,p.at(c,y0+.45,at),p.at(c,y1-.30,at),.14,.14,"quay_plank",inward)
		# The gables, glass on the street and boards behind.
		for end: Array in [[.18,"glass",-1.],[on.market.deep-.18,"quay_stand",1.]]:
			var a := p.at(c-half,HarbourPark.EAVES,end[0])
			var b := p.at(c+half,HarbourPark.EAVES,end[0])
			var top := p.at(c,y1,end[0])
			for face: float in ([end[2]] if end[1]=="glass" else [-1.,1.]):
				out.batch(end[1]).start(Vector3.UP,a)
				out.batch(end[1]).tri(a+inward*face*.02,b+inward*face*.02,top+inward*face*.02,inward*face)
			if end[1]!="glass": continue
			for k in 11:
				var u := -half+half*(k+.5)*2./11.
				_beam(out,p.at(c+u,HarbourPark.EAVES,end[0]),p.at(c+u,lerpf(y1,y0,absf(u)/half),end[0]),.07,.16,"quay_plank",inward)
		_beam(out,p.at(c-half,HarbourPark.EAVES+.06,.18),p.at(c+half,HarbourPark.EAVES+.06,.18),.42,.30,"quay_plank")
	# Gutters in the valleys and along the outer walls, and a cornice of timber.
	for u: float in [-1.5,-.5,.5,1.5]: _beam(out,p.at(u*HarbourPark.NAVE,y0-.02,w.x),p.at(u*HarbourPark.NAVE,y0-.02,w.y),.56,.22,"quay_zinc")
	for u: float in [-1.5,1.5]:
		for at: float in [.9,23.,45.]: out.tube(PackedVector3Array([p.at(u*HarbourPark.NAVE+signf(u)*.14,y0-.05,at),p.at(u*HarbourPark.NAVE+signf(u)*.14,.3,at)]),.06,"quay_zinc",8)
	for i in 7:
		for u: float in [-.5,.5]:
			var at := minf(7.6*i,45.3)+.17
			for side: float in [-1.,1.]: _beam(out,p.at(u*HarbourPark.NAVE,3.9,at),p.at(u*HarbourPark.NAVE+side*1.9,y0+.45,at),.14,.16,"quay_plank")
	out.build(node,campus._finish)

# THE EXHIBITION

static func _display(node: Node3D, at: Transform3D, size: Vector2, mat: Material) -> void:
	var quad := QuadMesh.new()
	quad.size = size
	var it := MeshInstance3D.new()
	it.mesh = quad
	it.transform = at
	it.material_override = mat
	it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(it)

static func _exhibits(on: HarbourPark, campus: Campus, node: Node3D, out: Masonry) -> void:
	var p := on.show.plot
	var face := p.frame()*Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO)
	_display(node,Transform3D(face.basis,p.at(MOON.x,MOON.y,MOON.z)),Vector2(4.2,4.2),campus._finish("quay_globe"))
	_display(node,Transform3D(face.basis,p.at(PLANETS.x,PLANETS.y,PLANETS.z)),Vector2(9.2,4.12),campus.table)
	for row: Array in [[MOON,Vector2(4.2,4.2)],[PLANETS,Vector2(9.2,4.12)]]:
		var c: Vector3 = row[0]
		var h: Vector2 = row[1]*.5
		for side: float in [-1.,1.]:
			out.box(p.aabb(Vector2(c.x+side*(h.x+.04)-.04,c.x+side*(h.x+.04)+.04),Vector2(c.y-h.y-.08,c.y+h.y+.08),Vector2(51.12,51.2)),"court_frame",.004)
			out.box(p.aabb(Vector2(c.x-h.x,c.x+h.x),Vector2(c.y+side*(h.y+.04)-.04,c.y+side*(h.y+.04)+.04),Vector2(51.12,51.2)),"court_frame",.004)
	# The lander itself, as it is flown.
	var craft: Node3D = CraftModel.build_craft(Vehicles.get_vehicle("lm")).group
	var size := CraftModel.measure(craft)
	craft.position = p.at(0.,.14-size.position.y,26.)
	craft.rotation.y = PI
	for mesh in craft.find_children("*","GeometryInstance3D",true,false):
		mesh.visibility_range_end = 85.
		mesh.lod_bias = .5
	node.add_child(craft)
	# Wires that hold the satellite up, and dust in a case beside the stone.
	for a: Vector2 in [Vector2(-.22,.1),Vector2(.22,.1),Vector2(0.,-.24)]: out.rod(p.at(-13.4+a.x*.6,5.1,14.+a.y),p.at(-13.4+a.x*4.,10.6,14.+a.y*4.),.004,"court_steel",-1.,4)
	out.box(p.aabb(Vector2(25.9,26.9),Vector2(.872,.93),Vector2(19.76,20.24)),"court_frame",.004)
	out.box(p.aabb(Vector2(25.92,26.88),Vector2(.93,.942),Vector2(19.78,20.22)),"quay_dust",0.)
	var stones := {"boulder_a": Vector2(31.05,.13), "boulder_b": Vector2(31.45,.17), "boulder_c": Vector2(31.8,.11)}
	for id: String in stones:
		var box: AABB = campus.models[id].get_aabb()
		var big: float = stones[id].y/box.size.y
		Garden.strew(campus.models[id],[Transform3D(Basis.from_scale(Vector3.ONE*big),p.at(stones[id].x,.872-box.position.y*big,20.))] as Array[Transform3D],"Stone",node,24.,40.)
	# What each room is about, on its wall.
	for row: Array in [["Engines",-26.5],["Suits",26.5]]: _sign(node,row[0],face*Transform3D(Basis.IDENTITY,Vector3(-row[1],3.72,-SCREEN+.02)),.62)
	# What a thing would rest on, in the cases that wait for one.
	for c: Vector2 in KEPT:
		for k in 3: out.rod(p.at(c.x+.07*cos(TAU*k/3.),1.02,c.y+.07*sin(TAU*k/3.)),p.at(c.x+.05*cos(TAU*k/3.),1.13,c.y+.05*sin(TAU*k/3.)),.005,"brass",.003,6)
		out.rod(p.at(c.x,1.02,c.y),p.at(c.x,1.026,c.y),.13,"brass",-1.,20)
	# Skirtings, and rails of light over the walls.
	for side: float in [-1.,1.]:
		var u := Vector2(minf(side*36.,side*17.),maxf(side*36.,side*17.))
		out.box(p.aabb(u,Vector2(0.,.10),Vector2(SCREEN-.015,SCREEN)),"court_frame",.002)
		out.box(p.aabb(u,Vector2(4.4,4.44),Vector2(SCREEN-.03,SCREEN+.33)),"court_oak",.004)
		out.box(p.aabb(Vector2(u.x+1.,u.y-1.),Vector2(4.62,4.68),Vector2(SCREEN-1.4,SCREEN-1.34)),"court_frame",.004)
		for k in 6:
			var at := lerpf(u.x+2.,u.y-2.,k/5.)
			out.rod(p.at(at,4.62,SCREEN-1.37),p.at(at,4.44,SCREEN-1.28),.05,"court_frame",.062,10)
			out.rod(p.at(at,4.439,SCREEN-1.279),p.at(at,4.435,SCREEN-1.277),.045,"lamp",-1.,10)
			if k%5==0: out.rod(p.at(at,4.68,SCREEN-1.37),p.at(at,8.,SCREEN-1.37),.006,"court_steel",-1.,5)

# GROUND AND SIGNS

static func _strip(out: Masonry, x: Vector2, z: Vector2, up: float, mat: String) -> void:
	var y := LEVEL+up
	out.batch(mat).quad(Vector3(x.x,y,z.x),Vector3(x.y,y,z.x),Vector3(x.y,y,z.y),Vector3(x.x,y,z.y),Vector3.UP)

# Paler stone where people walk through, setts along its edges and round the basin, drains beside them.
static func _paving(out: Masonry) -> void:
	var s := HarbourPark.SQUARE
	var pool := HarbourPark.BASIN.grow(2.6)
	for x: Vector2 in [Vector2(s.position.x,pool.position.x),Vector2(pool.end.x,s.end.x)]:
		_strip(out,x,Vector2(207.,217.),.002,"court_walk")
		for z: float in [206.4,217.]: _strip(out,x,Vector2(z,z+.6),.0025,"court_sett")
		for z: float in [206.1,217.75]: _strip(out,x+Vector2(1.,-1.),Vector2(z,z+.15),.004,"court_grating")
	for x: float in [30.,77.,95.,112.]: _strip(out,Vector2(x-.3,x+.3),Vector2(207.6,217.),.0030,"court_sett")
	for z: Vector2 in [Vector2(156.,pool.position.y),Vector2(pool.end.y,266.)]:
		_strip(out,Vector2(60.,68.),z,.002,"court_walk")
		for x: float in [59.4,68.]: _strip(out,Vector2(x,x+.6),z,.0025,"court_sett")
	for i in 2:
		_strip(out,Vector2(pool.position.x,pool.end.x),[Vector2(pool.position.y,pool.position.y+1.),Vector2(pool.end.y-1.,pool.end.y)][i],.003,"court_sett")
		_strip(out,[Vector2(pool.position.x,pool.position.x+1.),Vector2(pool.end.x-1.,pool.end.x)][i],Vector2(pool.position.y+1.,pool.end.y-1.),.003,"court_sett")
	# Before the market, where tables stand, small stone.
	_strip(out,Vector2(16.,57.4),Vector2(172.4,201.),.0015,"quay_sett")
	# The lane for bicycles, which gives way where people cross.
	for z: Vector2 in [Vector2(60.,206.),Vector2(218.,352.)]:
		_strip(out,Vector2(9.,12.),z,.003,"quay_lane")
		for x: float in [9.05,11.85]: _strip(out,Vector2(x,x+.10),z,.0045,"court_line")
		for k in floori((z.y-z.x)/6.): _strip(out,Vector2(10.46,10.54),Vector2(z.x+6.*k+1.,z.x+6.*k+3.),.0045,"court_line")
	for z: float in [205.2,218.]:
		_strip(out,Vector2(9.,12.),Vector2(z,z+.8),.0055,"court_blister")
	# The edge of the steps and of the pier, felt underfoot.
	var steps := HarbourPark.STEPS
	_strip(out,Vector2(steps.end.x,steps.end.x+.8),Vector2(steps.position.y,steps.end.y),.004,"court_blister")
	_strip(out,Vector2(-120.,-117.),Vector2(217.4,218.2),.004,"court_blister")
	# Each seat of the steps ends in a dark line, for whoever looks down them.
	var deep := (steps.size.x-2.4)/12.
	for k in 11:
		var x := steps.end.x-deep*(k+1)
		var y := -.42*(k+1)+.003
		_strip(out,Vector2(x+.02,x+.09),Vector2(steps.position.y+3.4,steps.end.y-3.4),y,"quay_nose")
		for i in 3:
			for z: Vector2 in [Vector2(steps.position.y,steps.position.y+3.4),Vector2(steps.end.y-3.4,steps.end.y)]: _strip(out,Vector2(x+deep*i/3.+.015,x+deep*i/3.+.065),z,y+.14*i,"quay_nose")
	# A handrail down each stair, but for the ways across to the seats.
	for z: float in [steps.position.y+3.4,steps.end.y-3.4]:
		for run: Vector2 in [Vector2(0.,4.),Vector2(6.,8.),Vector2(9.,12.)]:
			var a := Vector3(steps.end.x-deep*run.x,LEVEL-.42*run.x+.95,z)
			var b := Vector3(steps.end.x-deep*run.y+.1,LEVEL-.42*run.y+.95,z)
			out.rod(a,b,.024,"court_steel",-1.,8)
			for t: float in [.04,.5,.96]: out.rod(a.lerp(b,t),a.lerp(b,t)-Vector3.UP*1.3,.018,"court_steel",-1.,6)
	_orbits(out)
	# Steel where the stone meets the boards.
	out.box(AABB(Vector3(HarbourPark.EDGE-.03,LEVEL-.02,60.),Vector3(.06,.024,168.)),"court_steel",0.)
	out.box(AABB(Vector3(HarbourPark.EDGE-.03,LEVEL-.02,252.),Vector3(.06,.024,100.)),"court_steel",0.)

# A band round c, from r.x to r.y, or a whole disc when r.x is 0.
static func _round(out: Masonry, c: Vector2, r: Vector2, up: float, mat: String) -> void:
	var n := maxi(16,roundi(r.y*7.))
	var at := func(k: int, far: float) -> Vector3: return Vector3(c.x+far*cos(TAU*k/n),LEVEL+up,c.y+far*sin(TAU*k/n))
	for k in n: out.batch(mat).quad(at.call(k,r.x),at.call(k+1,r.x),at.call(k+1,r.y),at.call(k,r.y),Vector3.UP)

# Painted on the playground's soft floor: orbits to run round, and planets to stand on, in their order.
static func _orbits(out: Masonry) -> void:
	var c := Vector2(93.,239.)
	_round(out,c,Vector2(0.,1.5),.013,"works_yellow")
	for i in 4:
		var far := 4.+2.3*i
		_round(out,c,Vector2(far-.05,far+.05),.0125,"court_line")
		var a: float = [2.1,1.75,.1,2.6][i]
		_round(out,c+Vector2.from_angle(a)*far,Vector2(0.,[.42,.62,.66,.5][i]),.014,["quay_grey","quay_cheese","quay_play_fin","quay_band"][i])

const KIOSKS := ["Coffee","Ice cream","Ferry tickets","Beach kiosk"]
const INK := Color(.20,.24,.30)

static func _sign(node: Node3D, text: String, at: Transform3D, high: float, tint := Color(.92,.90,.86), end := 0.) -> void:
	var it := LaunchDress.sign_(text,96,high/70.,tint)
	it.transform = at
	it.shaded = tint==INK
	it.visibility_range_end = end
	node.add_child(it)

static func _names(on: HarbourPark, node: Node3D, out: Masonry) -> void:
	var back := Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO)
	var p := on.market.plot
	out.box(p.aabb(Vector2(-3.4,3.4),Vector2(4.62,5.62),Vector2(-.20,-.06)),"court_frame",.01)
	_sign(node,"Market",p.frame()*back.translated(Vector3(0.,5.12,-.206)),.62)
	p = on.show.plot
	_sign(node,"Exhibition",p.frame()*back.translated(Vector3(0.,4.43,-3.806)),.40)
	p = on.cafe
	_sign(node,"Harbour Café",p.frame()*back.translated(Vector3(4.,3.63,-1.94)),.26)
	out.box(AABB(Vector3(-106.9,LEVEL+2.96,210.36),Vector3(3.8,.52,.06)),"court_frame",.008)
	_sign(node,"Ferry",Transform3D(Basis.IDENTITY,Vector3(-105.,LEVEL+3.22,210.426)),.30)
	var k := 0
	var hut := 0
	for prop in on.props:
		if prop.id=="quay_kiosk":
			_sign(node,KIOSKS[k],prop.at*Transform3D(Basis.IDENTITY,Vector3(0.,2.52,1.212)),.105,INK,60.)
			k += 1
		elif prop.id=="quay_hut" and prop.at.basis.get_scale().x<1.1:
			hut += 1
			_sign(node,str(hut),prop.at*Transform3D(Basis.IDENTITY,Vector3(0.,2.38,1.130)),.13,Color(.92,.90,.86),40.)
	for row in on.words: _sign(node,row.text,row.at,.062,Color(.92,.90,.86),40.)

# WHAT GROWS, AND THE ROCKS

static func _turned(rng: RandomNumberGenerator, at: Vector3, big: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*big),at)

static func _grow(on: HarbourPark, campus: Campus, node: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 29
	var kinds := {}
	for id: String in ["court_grass","court_shrub","quay_flowers","quay_flowers_b","quay_marram"]: kinds[id] = [] as Array[Transform3D]
	for bed in on.beds:
		if not bed.kind in ["flowers","marram"]: continue
		var r: Rect2 = bed.rect.grow(-.35)
		var n := Vector2i((r.size/.86).round()).max(Vector2i.ONE)
		for i in n.x+1:
			for j in n.y+1:
				if rng.randf()<.08: continue
				var at := r.position+r.size*Vector2(i,j)/Vector2(n)+Vector2(rng.randf_range(-.2,.2),rng.randf_range(-.2,.2))
				# Drifts of each, the tall ones toward the middle.
				var drift := sin(at.x*.62+at.y*.31)+.8*sin(at.x*.23-at.y*.51+2.)+.35*rng.randf()
				var deep := minf(minf(at.x-r.position.x,r.end.x-at.x),minf(at.y-r.position.y,r.end.y-at.y))
				var id := "quay_flowers" if drift>.75 else "quay_flowers_b" if drift<-.75 else "court_shrub" if drift<.05 else "court_grass"
				if deep<.5 and id=="court_grass": id = "quay_flowers"
				if bed.kind=="marram" and drift>-.9: id = "quay_marram"
				kinds[id].append(_turned(rng,Vector3(at.x,LEVEL+.36,at.y),rng.randf_range(.8,1.2) if id.begins_with("quay") else rng.randf_range(.62,1.)))
	# Marram holds the dunes, thick on their tops and thin on the way down to the huts.
	for i in 1500:
		var at := Vector2(rng.randf_range(13.,46.),rng.randf_range(-128.,33.))
		if rng.randf()>smoothstep(12.,24.,at.x)*(.35+.65*smoothstep(-.3,.3,on.noise.get_noise_2d(at.x*4.,at.y*4.))): continue
		kinds.quay_marram.append(_turned(rng,Vector3(at.x,on.height(at.x,at.y)-.05,at.y),rng.randf_range(.8,1.5)))
	for id: String in kinds: Garden.strew(campus.models[id],kinds[id],id.to_pascal_case(),node,18.,110. if id=="quay_marram" else 75.,null,id=="court_shrub")

# What the mole is heaped with toward the sea.
static func _rocks(on: HarbourPark, campus: Campus, node: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 37
	var kinds := {"boulder_a": [] as Array[Transform3D], "boulder_b": [] as Array[Transform3D], "boulder_c": [] as Array[Transform3D]}
	for i in 520:
		var s := rng.randf()*250.
		var out := rng.randf()**1.3*9.
		var at := Vector2(-54.-s,347.6+out) if s<152. else Vector2(-205.8-out,346.-(s-152.)*.86)
		var big := rng.randf_range(1.1,2.3)
		var y := -1.5-out/1.35+rng.randf_range(-.2,.4)
		kinds[kinds.keys()[i%3]].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU)*Basis(Vector3.RIGHT,rng.randfn()*.5)*Basis.from_scale(Vector3(big,big*rng.randf_range(.7,1.1),big)),Vector3(at.x,y,at.y)))
	for id: String in kinds: Garden.strew(campus.models[id],kinds[id],"Armour",node,40.,420.)

# What is too small to see from far off is not drawn there, and what casts no shadow anyone would
# miss casts none: {model: [metres it shows from, whether it casts]}.
const THRIFT := {"quay_fruit": [27.,false], "quay_roots": [27.,false], "quay_greens": [27.,false], "quay_loaves": [27.,false], "quay_icebed": [27.,false], "quay_booktray": [27.,false],
	"quay_mender": [27.,false], "quay_teas": [27.,false], "quay_cheeses": [27.,false], "quay_scales": [27.,false], "quay_blooms": [38.,false], "quay_bookshop": [36.,false],
	"quay_counter": [38.,false], "quay_backbar": [34.,false], "quay_board": [45.,false], "quay_shade": [48.,false], "quay_long": [45.,true], "quay_crates": [40.,false], "quay_stall": [120.,false],
	"quay_basalt": [30.,false], "quay_case": [50.,false], "quay_label": [40.,false], "quay_guardrail": [45.,false], "quay_engine": [60.,true], "quay_sputnik": [70.,false],
	"quay_desk": [50.,false], "quay_crayons": [40.,false], "quay_bricks": [50.,true], "quay_puff": [50.,true], "quay_chair": [52.,true], "quay_table": [60.,true],
	"quay_chess": [60.,true], "quay_tub": [62.,true], "quay_bike": [50.,true], "quay_festoon": [75.,false], "quay_ring": [50.,false], "quay_ladder": [70.,false], "quay_fender": [90.,false],
	"quay_arm": [70.,false], "quay_towel": [60.,true], "quay_pots": [80.,true], "quay_rail": [190.,true], "quay_bitt": [110.,true], "quay_jet": [120.,false], "suit_stand": [55.,false], "bench": [85.,true],
	"court_hoop": [45.,true], "room_lifering": [80.,false], "court_scope": [90.,true], "quay_deckchair": [110.,true], "quay_lounger": [110.,true], "quay_windbreak": [150.,true], "quay_banner": [160.,false], "quay_bunting": [90.,false], "quay_parasol": [240.,true], "quay_kiosk": [300.,true], "quay_picnic": [110.,true],
	"quay_yacht": [460.,true], "quay_hut": [380.,true]}

static func _thrift(campus: Campus, node: Node3D) -> void:
	var limits := {}
	for id: String in THRIFT: limits[campus.models[id]] = THRIFT[id]
	for child in node.get_children():
		if not child is MultiMeshInstance3D or not limits.has(child.multimesh.mesh): continue
		var row: Array = limits[child.multimesh.mesh]
		child.visibility_range_end = row[0]
		child.lod_bias = .5
		if not row[1]: child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
