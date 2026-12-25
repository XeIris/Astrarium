class_name LaunchDress
extends RefCounted

# What the Launch area has besides its blocks: the ground round it, the road, the halls' linings, the
# displays in launch control, what grows in the beds, the compass that names the pads from the
# overlook, and what is painted on a pad's deck.

const Masonry := preload("res://sim/expedition/masonry.gd")
const Garden := preload("res://sim/expedition/garden.gd")
const LEVEL := Crescent.LEVEL
const ROUND := Rect2(-370.,-268.,960.,960.)

## Level where she walks, then down to the low country of the island.
static func height(p: Vector2, noise: FastNoiseLite) -> float:
	var g := Rect2(58.,144.,101.,122.)
	var out := p.distance_to(p.clamp(g.position,g.end))
	for r in LaunchYard.HARD: out = minf(out,p.distance_to(p.clamp(r.position,r.end)))
	var y := lerpf(LEVEL-.016,Crescent.COUNTRY,smoothstep(3.,46.,out))
	y += 2.4*maxf(0.,noise.get_noise_2d(p.x*1.1+400.,p.y*1.1))*smoothstep(40.,130.,out)*smoothstep(8.,40.,_track(p))*smoothstep(12.,40.,absf(p.y-LaunchPark.VAN.z))
	var gap := _track(p)
	if gap<8.: y = minf(y,lerpf(-1.35,y,smoothstep(3.6,8.,gap)))
	# Just under the island road and its verges.
	var aside := absf(p.x-Crescent.ROAD_FROM.x)
	if aside<12. and p.y<LaunchPark.VAN.z-3.4:
		var home := Crescent.frame("launch")*Vector3(p.x,0.,p.y)
		var road := Roads.held().near(Vector2(home.x,home.z))
		y = minf(y,lerpf((LEVEL if road.is_empty() else minf(LEVEL,road.y))-.075,y,smoothstep(4.5,6.5,aside)))
	var rim := minf(minf(p.x-ROUND.position.x,ROUND.end.x-p.x),minf(p.y-ROUND.position.y,ROUND.end.y-p.y))
	return y-.7*(1.-smoothstep(0.,60.,rim))

# From the guideway's middle, in this area's metres.
static func _track(p: Vector2) -> float:
	if p.y<=Crescent.DOCK.z: return absf(p.x-Crescent.DOCK.x)
	var line := Crescent.leg("terrace")
	var into := Crescent.frame("launch").affine_inverse()
	var s := line.length-(p.y-Crescent.DOCK.z)
	for k in 2:
		var at := into*line.place(s)
		s -= p.y-at.z
	var q := into*line.place(s)
	return Vector2(q.x,q.z).distance_to(p)

static func ground(campus: Campus, node: Node3D) -> void:
	var noise := campus._noise
	campus.turf(ROUND,Vector2i(161,161),func(p: Vector2) -> float: return height(p,noise),node,func(p: Vector2) -> bool:
		# Clear of the way to the pads, which is what the forecourt looks at.
		var g := Rect2(50.,130.,120.,140.)
		var bare := p.x<60. and p.y>40. or p.y>262. and p.x<230.
		if LaunchYard.HARD.any(func(r: Rect2) -> bool: return r.grow(12.).has_point(p)): return false
		return not g.has_point(p) and _track(p)>14. and not bare and p.distance_to(p.clamp(g.position,g.end))>14.,520,Rect2i(),campus.parks.launch)

static func dress(campus: Campus, on: LaunchPark, node: Node3D) -> void:
	var out := Masonry.new()
	_paving(out)
	_bay(out)
	for shell: LaunchPark.Hall.Shell in on.shells: LaunchPark.Hall.dress(shell,out)
	# A hall's one light is as wide as its rows of strips together.
	for light in node.get_children():
		for shell: LaunchPark.Hall.Shell in on.shells:
			if not light is AreaLight3D or not light.position.is_equal_approx(shell.light()): continue
			light.area_size.y = shell.wide()
			# So wide a light would be mirrored in the floor as one bright sheet.
			light.light_specular = .2
	_suits(on,out)
	_glass(campus,on,node)
	_control(on,out)
	for bed: Rect2 in LaunchPark.BEDS: _bed(out,bed)
	LaunchYard.dress(on,node,out)
	_rose(campus,node,out)
	var from := node.get_child_count()
	out.build(node,campus._finish)
	# All of it lies on blocks that cast their own shadows.
	for i in range(from,node.get_child_count()): node.get_child(i).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_plant(campus,node)
	Garden.fringes(on.blocks,LEVEL,node)
	_thrift(campus,node)

# What is too small to see from far off is not drawn there, and what casts no shadow anyone would
# miss casts none: {model: [metres it shows from, whether it casts]}.
const THRIFT := {"court_vent": [34.,false], "court_head": [16.,false], "court_exit": [40.,false], "court_dial": [30.,false], "court_ext": [36.,false],
	"court_cover": [40.,false], "court_name_suits": [120.,false], "court_name_control": [120.,false], "ctrl_wall": [70.,false], "ctrl_clock": [70.,false],
	"ctrl_monitor": [60.,false], "ctrl_desk_a": [22.,false], "ctrl_desk_b": [22.,false], "ctrl_desk_c": [22.,false], "ctrl_rack": [45.,false], "ctrl_rail": [45.,false],
	"ctrl_console": [70.,false], "ctrl_chair": [45.,true], "suit_rack": [45.,true], "suit_checklist": [40.,false], "suit_mirror": [50.,false], "suit_bay_a": [60.,false], "suit_bay_b": [60.,false],
	"suit_cart": [45.,false], "suit_table": [50.,false], "court_door": [60.,false], "court_scope": [90.,true], "court_board": [90.,true]}

static func _thrift(campus: Campus, node: Node3D) -> void:
	var limits := {}
	for id: String in THRIFT: limits[campus.models[id]] = THRIFT[id]
	for child in node.get_children():
		if not child is MultiMeshInstance3D or not limits.has(child.multimesh.mesh): continue
		var row: Array = limits[child.multimesh.mesh]
		child.visibility_range_end = row[0]
		# At the usual bias a room of them holds more edges than it has pixels to show them.
		child.lod_bias = .5
		if not row[1]: child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# A thin box in a hall's own axes.
static func _lay(out: Masonry, p: LaunchPark.Plot, u: Vector2, y: Vector2, w: Vector2, mat: String, bevel := .003) -> void:
	out.box(p.aabb(u,y,w),mat,bevel)

# A strip of ground cover from corner to corner, `up` above the paving.
static func _strip(out: Masonry, x: Vector2, z: Vector2, up: float, mat: String) -> void:
	var y := LEVEL+up
	out.batch(mat).quad(Vector3(x.x,y,z.x),Vector3(x.y,y,z.x),Vector3(x.y,y,z.y),Vector3(x.x,y,z.y),Vector3.UP)

# Bands of small setts that carry the lines of the beds and the buildings across the forecourt, with
# the drains in them.
static func _paving(out: Masonry) -> void:
	var c := LaunchPark.COURT
	_strip(out,Vector2(74.4,133.),Vector2(c.position.y,170.4),.0020,"court_walk")
	# The way from the train to the overlook, between the beds.
	_strip(out,Vector2(78.6,c.end.x),Vector2(209.2,214.8),.0020,"court_walk")
	for z: float in [170.4,203.,208.6,214.8,220.4]: _strip(out,Vector2(74.4 if z<200. else 78.,c.end.x),Vector2(z,z+.6),.0025,"court_sett")
	for x: float in [77.4,102.2,127.6]:
		_strip(out,Vector2(x,x+.6),Vector2(221.,256.),.0025,"court_sett")
		_strip(out,Vector2(x,x+.6),Vector2(203.6,208.6),.0025,"court_sett")
		_strip(out,Vector2(x,x+.6),Vector2(215.4,220.4),.0025,"court_sett")
	for x: float in [85.4,126.]: _strip(out,Vector2(x,x+.6),Vector2(171.,203.),.0025,"court_sett")
	# Slot drains: a grating between two angles.
	for z: float in [170.7,203.3,220.7]:
		var x := Vector2(78.,140.)
		_strip(out,x,Vector2(z-.075,z+.075),.0040,"court_grating")
		for side: float in [-.082,.082]: out.box(AABB(Vector3(x.x,LEVEL-.02,z+side-.006),Vector3(x.y-x.x,.0255,.012)),"court_steel",0.)

# The road out to the pads, and the bay where the van waits: kerbs flush with the paving, a strip
# underfoot that says where it begins, and what is painted on it.
static func _bay(out: Masonry) -> void:
	var c := LaunchPark.COURT
	var bay := LaunchPark.VAN
	out.box(AABB(Vector3(-360.,LEVEL-.6,bay.z-3.4),Vector3(c.position.x+360.,.594,6.8)),"asphalt",.0)
	out.box(AABB(Vector3(c.position.x,LEVEL-.3,bay.z-3.4),Vector3(11.4,.304,6.8)),"asphalt",.0)
	var end := c.position.x+11.4
	for z: float in [bay.z-3.55,bay.z+3.4]:
		out.box(AABB(Vector3(c.position.x,LEVEL-.1,z),Vector3(11.55,.108,.15)),"court_kerb",.006)
		_strip(out,Vector2(c.position.x+.4,end+.15),Vector2(z-.8,z) if z<bay.z else Vector2(z+.15,z+.95),.0045,"court_blister")
	out.box(AABB(Vector3(end,LEVEL-.1,bay.z-3.4),Vector3(.15,.108,6.8)),"court_kerb",.006)
	_strip(out,Vector2(end+.15,end+.95),Vector2(bay.z-4.35,bay.z+4.35),.0045,"court_blister")
	# The bay's box, and hatching where the door opens.
	var x0 := bay.x-3.75
	var x1 := bay.x+3.75
	for z: float in [bay.z-1.65,bay.z+1.55]: _strip(out,Vector2(x0,x1),Vector2(z,z+.10),.0065,"court_line")
	_strip(out,Vector2(x1,x1+.10),Vector2(bay.z-1.65,bay.z+1.65),.0065,"court_line")
	for i in 7:
		var x := bay.x-1.7+.62*i
		var y := LEVEL+.0065
		out.batch("court_line").quad(Vector3(x,y,bay.z+3.3),Vector3(x+.14,y,bay.z+3.3),Vector3(x+1.29,y,bay.z+1.75),Vector3(x+1.15,y,bay.z+1.75),Vector3.UP)
	# Edge lines and dashes down the road.
	_strip(out,Vector2(-160.,c.position.x-1.),Vector2(bay.z+3.03,bay.z+3.15),-.0025,"court_line")
	for x: Vector2 in [Vector2(-160.,16.3),Vector2(33.7,38.2),Vector2(47.8,c.position.x-1.)]: _strip(out,x,Vector2(bay.z-3.15,bay.z-3.03),-.0025,"court_line")
	for i in 14: _strip(out,Vector2(c.position.x-6.-9.*i,c.position.x-3.-9.*i),Vector2(bay.z-.06,bay.z+.06),-.0025,"court_line")
	# Where tyres and a sump have been.
	for z: float in [bay.z-.92,bay.z+.80]: _strip(out,Vector2(x0-3.,x1-.4),Vector2(z-.13,z+.13),.0055,"pad_tyre")

# Inside the suit-up building: panelled walls over a skirting, a floor that is easily washed under
# the chairs, and a way to stand before the mirror.
static func _suits(on: LaunchPark, out: Masonry) -> void:
	var p := on.suits
	var y := LaunchPark.HIGH-LaunchPark.Hall.DROP
	for u: Vector2 in [Vector2(-12.8,-12.782),Vector2(12.782,12.8)]:
		_lay(out,p,u,Vector2(.10,y),Vector2(.2,16.02),"suit_panel",.002)
	for u: Vector2 in [Vector2(-12.8,-12.772),Vector2(12.772,12.8)]: _lay(out,p,u,Vector2(0.,.10),Vector2(.2,16.02),"court_frame",.003)
	# A rail that trolleys hit instead of the wall.
	for u: Vector2 in [Vector2(-12.79,-12.745),Vector2(12.745,12.79)]:
		for w: Vector2 in ([Vector2(.5,3.7),Vector2(6.4,15.9)] if u.x<0. else [Vector2(.5,11.9),Vector2(13.3,15.9)]): _lay(out,p,u,Vector2(.86,.98),w,"court_oak",.008)
	for zone: Rect2 in [Rect2(2.6,5.9,9.2,7.5),Rect2(-11.2,6.9,6.6,6.)]:
		var u := Vector2(zone.position.x,zone.end.x)
		var w := Vector2(zone.position.y,zone.end.y)
		_lay(out,p,u,Vector2(0.,.0025),w,"suit_zone",0.)
		for x: float in [u.x-.006,u.y]: _lay(out,p,Vector2(x,x+.006),Vector2(0.,.004),w,"court_steel",0.)
		for z: float in [w.x-.006,w.y]: _lay(out,p,u,Vector2(0.,.004),Vector2(z,z+.006),"court_steel",0.)
	_lay(out,p,Vector2(.35,2.45),Vector2(0.,.008),Vector2(14.25,15.65),"court_rubber",.004)
	# Services to the chairs, down from a tray under the ceiling.
	_lay(out,p,Vector2(3.4,11.),Vector2(2.86,2.92),Vector2(8.80,9.05),"court_steel",.004)
	for u: float in [3.7,7.2,10.7]:
		for w: float in [8.83,9.02]: out.rod(p.at(u,2.92,w),p.at(u,y,w),.005,"court_steel",-1.,6)
	for u: float in [4.7,7.7,10.7]:
		out.tube(PackedVector3Array([p.at(u,2.89,8.9),p.at(u,2.72,8.82),p.at(u,1.95,8.80)]),.016,"suit_hose",8)
		out.rod(p.at(u,1.95,8.80),p.at(u,1.84,8.80),.024,"suit_ring",.020,12)

const Glass := preload("res://sim/expedition/looking_glass.gd")

# The mirror she dresses at.
static func _glass(campus: Campus, on: LaunchPark, node: Node3D) -> void:
	for row in on.props:
		if row.id!="suit_mirror": continue
		var glass := Glass.new(Vector2(1.284,2.124),(campus._finish("suit_silver") as ShaderMaterial).shader)
		glass.transform = row.at.translated_local(Vector3(0.,1.17,-.0035))
		node.add_child(glass)

# Inside launch control: acoustic cloth and oak on the walls.
static func _control(on: LaunchPark, out: Masonry) -> void:
	var p := on.control
	var high := LaunchPark.HIGH+.6
	var y := high-LaunchPark.Hall.DROP
	_lay(out,p,Vector2(-14.8,-14.775),Vector2(.10,y),Vector2(.2,18.8),"ctrl_fabric",.002)
	_lay(out,p,Vector2(-14.8,-14.765),Vector2(0.,.10),Vector2(.2,18.8),"court_frame",.003)
	_lay(out,p,Vector2(-14.76,14.8),Vector2(0.,.10),Vector2(18.765,18.8),"court_frame",.003)
	# Oak battens either side of the displays and cloth above and below them.
	_lay(out,p,Vector2(-12.42,4.22),Vector2(.10,y),Vector2(18.775,18.8),"ctrl_fabric",.002)
	for run: Vector2 in [Vector2(-14.74,-12.46),Vector2(4.26,6.38),Vector2(7.62,14.7)]:
		_lay(out,p,run,Vector2(.10,y),Vector2(18.785,18.8),"court_gasket",0.)
		for i in roundi((run.y-run.x)/.118):
			var u := run.x+.118*(i+.5)
			_lay(out,p,Vector2(u-.034,u+.034),Vector2(.11,y),Vector2(18.745,18.79),"court_oak",.003)
	# Over the way to the rooms behind.
	_lay(out,p,Vector2(6.38,7.62),Vector2(2.17,y),Vector2(18.775,18.8),"ctrl_fabric",.002)
	# The seams between the panels that each display is made of.
	for i in 3:
		var c := -9.6+5.5*i
		for k: float in [-.8667,.8667]: _lay(out,p,Vector2(c+k-.0015,c+k+.0015),Vector2(1.10,3.38),Vector2(18.6040,18.6055),"court_gasket",0.)
		_lay(out,p,Vector2(c-2.6,c+2.6),Vector2(2.2385,2.2415),Vector2(18.6040,18.6055),"court_gasket",0.)

# A bed's coping in lengths, the soil inside it, and the steel that keeps the lawn out of it.
static func _bed(out: Masonry, bed: Rect2) -> void:
	var y := LEVEL+.33
	var c := LaunchPark.COPING
	var a := bed.position
	var b := bed.end
	for z: float in [a.y,b.y-c]: out.box(AABB(Vector3(a.x,y,z),Vector3(b.x-a.x,.07,c)),"court_kerb",.012)
	for x: float in [a.x,b.x-c]: out.box(AABB(Vector3(x,y,a.y+c),Vector3(c,.07,b.y-a.y-2.*c)),"court_kerb",.012)
	var lawn := bed.grow(-LaunchPark.BORDER)
	for z: Vector2 in [Vector2(a.y+c,lawn.position.y),Vector2(lawn.end.y,b.y-c)]: _strip(out,Vector2(a.x+c,b.x-c),z,.375,"court_mulch")
	for x: Vector2 in [Vector2(a.x+c,lawn.position.x),Vector2(lawn.end.x,b.x-c)]: _strip(out,x,Vector2(lawn.position.y,lawn.end.y),.375,"court_mulch")
	for z: float in [lawn.position.y,lawn.end.y]: out.box(AABB(Vector3(lawn.position.x,LEVEL+.36,z-.004),Vector3(lawn.size.x,.075,.008)),"court_steel",0.)
	for x: float in [lawn.position.x,lawn.end.x]: out.box(AABB(Vector3(x-.004,LEVEL+.36,lawn.position.y),Vector3(.008,.075,lawn.size.y)),"court_steel",0.)

# Grasses and shrubs in drifts round the beds, one draw to a kind and a bed's side, over low growth
# along the lawn. Only shrubs cast a shadow: a tussock's is lost in the soil's own dark.
static func _plant(campus: Campus, node: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var low: Array[Transform3D] = []
	var tall: Array[Transform3D] = []
	for bed: Rect2 in LaunchPark.BEDS:
		var a := bed.grow(-LaunchPark.COPING-.45)
		var lines := [[a.position,Vector2(a.end.x,a.position.y)],[Vector2(a.end.x,a.position.y),a.end],[a.end,Vector2(a.position.x,a.end.y)],[Vector2(a.position.x,a.end.y),a.position]]
		for line: Array in lines:
			var along: Vector2 = line[1]-line[0]
			var inward := along.normalized().rotated(PI*.5)
			var kinds := {"court_grass": [] as Array[Transform3D], "court_shrub": [] as Array[Transform3D]}
			var s := .2
			while s<along.length()-.6:
				var at: Vector2 = line[0]+along.normalized()*s
				# A drift of one, then the other, then a breath of bare soil.
				var drift := sin(at.x*.55+at.y*.42)+.6*sin(at.x*.21-at.y*.33+2.)
				var id := "court_grass" if drift>.0 else "court_shrub"
				for row in 2:
					if drift<-1.15 or rng.randf()<.12: continue
					var q := at+inward*(.62*row+rng.randf_range(-.14,.14))+along.normalized()*rng.randf_range(-.18,.18)
					var big := rng.randf_range(.75,1.15) if id=="court_grass" else rng.randf_range(.70,1.05)
					kinds[id].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*big),Vector3(q.x,LEVEL+.372,q.y)))
				s += .72 if id=="court_grass" else .86
			# One bush does for both: pressed flat it is the low growth, and here and there it stands over it.
			var edge := .9
			while edge<along.length()-1.:
				var q: Vector2 = line[0]+along.normalized()*edge+inward*(1.14+rng.randf_range(-.06,.06))
				var turn := Basis(Vector3.UP,rng.randf()*TAU)
				var flat := rng.randf_range(.26,.40)
				if rng.randf()<.8: low.append(Transform3D(turn.scaled(Vector3(flat,flat*.42,flat)),Vector3(q.x,LEVEL+.36,q.y)))
				if rng.randf()<.07: tall.append(Transform3D(turn.scaled(Vector3.ONE*rng.randf_range(.34,.52)),Vector3(q.x,LEVEL+.36,q.y)))
				edge += .75
			for id: String in kinds:
				var many := MultiMesh.new()
				many.transform_format = MultiMesh.TRANSFORM_3D
				many.mesh = campus.models[id]
				many.instance_count = kinds[id].size()
				for i in many.instance_count: many.set_instance_transform(i,kinds[id][i])
				var plants := MultiMeshInstance3D.new()
				plants.name = id.to_pascal_case()
				plants.multimesh = many
				if id=="court_grass": plants.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				node.add_child(plants)
	Garden.strew(campus.models.shrub_a,low,"Cover",node,16.,45.)
	Garden.strew(campus.models.shrub_a,tall,"Bush",node,24.,90.)

static func sign_(text: String, size: int, pixel: float, tint := Color(.92,.90,.86)) -> Label3D:
	var out := Label3D.new()
	out.text = text
	out.font = HudTheme.font("disp",500)
	out.font_size = size
	out.pixel_size = pixel
	out.outline_size = 0
	out.modulate = tint
	out.shaded = false
	out.double_sided = false
	return out

# A compass let into the paving at the overlook: a brass ring, and a line and a name toward each pad.
static func _rose(campus: Campus, node: Node3D, out: Masonry) -> void:
	var c := LaunchPark.ROSE
	var y := Vector3.UP*.006
	var batch := out.batch("brass")
	for band: Vector2 in [Vector2(4.6,4.72),Vector2(1.0,1.06)]:
		for i in 72:
			var a := Vector3(cos(TAU*i/72.),0.,sin(TAU*i/72.))
			var b := Vector3(cos(TAU*(i+1)/72.),0.,sin(TAU*(i+1)/72.))
			batch.quad(c+a*band.x+y,c+b*band.x+y,c+b*band.y+y,c+a*band.y+y,Vector3.UP)
	var into := Crescent.frame("launch").affine_inverse()
	for id: String in Crescent.PADS:
		var pad: Dictionary = Crescent.PADS[id]
		var far := into*Crescent.at(pad.at.x,pad.at.y)
		var way := Vector3(far.x-c.x,0.,far.z-c.z)
		var km := way.length()/1000.
		way = way.normalized()
		var side := way.cross(Vector3.UP)
		out.batch("trim").quad(c+way*1.06+side*.05+y,c+way*4.6+side*.05+y,c+way*4.6-side*.05+y,c+way*1.06-side*.05+y,Vector3.UP)
		var face := Basis(side,way,Vector3.UP)
		# Its name is in pale letters on an iron plate, so that it is read from standing height.
		var slab := c+way*5.42+Vector3.UP*.005
		out.batch("court_cast").quad(slab+side*.62-way*.52,slab+side*.62+way*.46,slab-side*.62+way*.46,slab-side*.62-way*.52,Vector3.UP)
		for row: Array in [[pad.name,.42,72],["%s   %.1f km" % [str(Vehicles.get_vehicle(pad.vehicle).name).get_slice(" /",0),km],.10,40]]:
			var text := sign_(row[0],row[2],.0052)
			text.transform = Transform3D(face,c+way*(5.0+row[1])+Vector3.UP*.012)
			text.shaded = true
			node.add_child(text)

## The flights' materials on a pad, by their names, and the campus's finishes that stand in for them here.
const PADWORK := {"concrete": "site_concrete", "darkcon": "site_dark", "scorch": "site_burnt", "grey": "site_plate", "ml-grey": "site_plate", "steel": "site_steel", "fac-steel": "site_steel", "weld": "site_steel",
	"white": "site_white", "tank-white": "site_white", "cladding": "site_white", "lut-red": "site_red", "paint": "site_red", "red": "site_red", "fss-grey": "site_grey", "roof": "site_grey",
	"dark-clad": "site_clad", "black": "site_clad", "stainless": "site_bright", "alu": "site_bright", "safety-yellow": "site_yellow", "crane-yellow": "site_yellow", "oxidized-copper": "site_pipe", "gravel": "site_gravel"}

## Dress a pad and its rocket for being looked at from their feet. Both share their meshes and materials with
## the flights, so only these instances are told what to wear.
static func weather(campus: Campus, site: Node3D, craft: Node3D) -> void:
	for node: GeometryInstance3D in site.find_children("*","GeometryInstance3D",true,false):
		var one := node as MeshInstance3D
		var mesh: Mesh = one.mesh if one!=null else (node as MultiMeshInstance3D).multimesh.mesh if node is MultiMeshInstance3D else null
		if mesh==null: continue
		for i in mesh.get_surface_count():
			var worn := node.material_override
			if worn==null and one!=null: worn = one.get_surface_override_material(i)
			if worn==null: worn = mesh.surface_get_material(i)
			var id := _padwork(worn,mesh)
			if id=="hidden": node.visible = false
			elif id=="": continue
			elif one==null or node.material_override!=null: node.material_override = campus._finish(id)
			else: one.set_surface_override_material(i,campus._finish(id))
	for node: MeshInstance3D in craft.find_children("*","MeshInstance3D",true,false):
		if node.mesh!=null and node.mesh.get_aabb().get_longest_axis_size()>3.: node.material_overlay = campus._finish("site_worn")

static func _padwork(worn: Material, mesh: Mesh) -> String:
	var mark := worn as ShaderMaterial
	if mark!=null:
		var path := mark.shader.resource_path.get_file()
		# The deck's own slabs have joints.
		if path=="ground_mark.gdshader" and mark.get_shader_parameter("uMode")==0: return "hidden"
		return "site_gravel" if path=="decal.gdshader" and mark.get_shader_parameter("uColor")==LaunchSite.GRAVEL().albedo_color else ""
	var id: String = PADWORK.get(worn.resource_name if worn!=null else "","")
	# The top of the mound goes on from the deck she walks on.
	if id=="site_concrete" and mesh.get_aabb().size.y<.01 and mesh.get_aabb().size.x>100.: return "pad_deck"
	return id

## A pad's deck where she walks: what is painted, laid and left on it. PadDeck.VAN is `to`'s place.
static func pad(out: Masonry, to: Transform3D) -> void:
	var r := PadDeck.ROOM
	var bay := to.origin
	var up := .012
	var strip := func(x: Vector2, z: Vector2, y: float, mat: String) -> void:
		out.batch(mat).quad(Vector3(x.x,y,z.x),Vector3(x.y,y,z.x),Vector3(x.y,y,z.y),Vector3(x.x,y,z.y),Vector3.UP)
	# The van's box and the hatching beside its door.
	for z: float in [bay.z-1.65,bay.z+1.55]: strip.call(Vector2(bay.x-3.75,bay.x+3.75),Vector2(z,z+.10),up,"pad_white")
	for x: float in [bay.x-3.75,bay.x+3.65]: strip.call(Vector2(x,x+.10),Vector2(bay.z-1.55,bay.z+1.55),up,"pad_white")
	for i in 7:
		var x := bay.x-1.7+.62*i
		out.batch("pad_line").quad(Vector3(x,up,bay.z+3.3),Vector3(x+.14,up,bay.z+3.3),Vector3(x+1.29,up,bay.z+1.75),Vector3(x+1.15,up,bay.z+1.75),Vector3.UP)
	# The way on foot, from the van toward the rocket, and a line she is not to cross.
	for x: float in [bay.x+5.2,bay.x+7.1]: strip.call(Vector2(x,x+.10),Vector2(bay.z-3.,r.end.y-3.),up,"pad_line")
	strip.call(Vector2(r.position.x+1.,r.end.x-1.),Vector2(r.end.y-1.6,r.end.y-1.4),up,"pad_line")
	# A trench of services across the deck, under its gratings, and the drains.
	for z: float in [-71.4,-52.6]:
		strip.call(Vector2(r.position.x+.6,r.end.x-.6),Vector2(z-.30,z+.30),.010,"court_grating")
		for side: float in [-.325,.325]: out.box(AABB(Vector3(r.position.x+.6,-.02,z+side-.025),Vector3(r.size.x-1.2,.033,.05)),"court_steel",.002)
		for i in 11: out.box(AABB(Vector3(r.position.x+.6+6.68*i-.012,-.02,z-.30),Vector3(.024,.032,.60)),"court_steel",.002)
	# Tyres: the van's, and something wider that went straight through.
	for z: float in [bay.z-.92,bay.z+.80]: strip.call(Vector2(bay.x-9.,bay.x+16.),Vector2(z-.13,z+.13),.0095,"pad_tyre")
	for x: float in [4.6,7.1]: strip.call(Vector2(x-.32,x+.32),Vector2(r.position.y+.5,r.end.y-.5),.0095,"pad_tyre")
	# The lead to the telephone at the far barrier, and from where.
	out.tube(PackedVector3Array([Vector3(-33.6,.03,-61.4),Vector3(-30.,.03,-61.8),Vector3(-24.,.03,-62.3),Vector3(-18.6,.03,-62.)]),.022,"ctrl_black",6)
	out.tube(PackedVector3Array([Vector3(-12.3,.03,-62.),Vector3(-6.,.03,-61.5),Vector3(1.,.03,-57.),Vector3(7.,.03,-49.),Vector3(11.6,.03,-41.4),Vector3(11.9,.03,-40.6)]),.022,"ctrl_black",6)

# How high the flights' launch mount is, where its stair stands (its foot, and which way round) and how many
# storeys it has.
const STAIRS := {"pad-a": [14.3,Vector3(-25.,0.,-22.1),5], "pad-b": [9.6,Vector3(4.6,0.,-7.2),3], "pad-c": [23.5,Vector3(6.4,0.,-17.),8]}

## What stands between a pad's barrier and its rocket, where nobody goes while one is there: the stair up to
## the mount, the pipes that come to it, floodlights; and the board that names the pad.
static func apparatus(campus: Campus, id: String, node: Node3D, out: Masonry) -> void:
	var rows: Array[Dictionary] = []
	var high: float = STAIRS[id][0]
	var foot: Vector3 = STAIRS[id][1]
	var n: int = STAIRS[id][2]
	for k in n: rows.append({"id": "pad_stair", "at": Transform3D(Basis.from_scale(Vector3(1.,high/(2.9*n),1.)),foot+Vector3.UP*high*k/n)})
	# In from the farms either side, short of the way a rocket is brought in by.
	for side: float in [-1.,1.]:
		for k in 8: rows.append({"id": "pad_rack", "at": Transform3D(Basis(Vector3.UP,0. if side<0. else PI),Vector3(side*(25.+6.*k),0.,-31.))})
		rows.append({"id": "pad_valves", "at": Transform3D(Basis(Vector3.UP,PI),Vector3(side*29.5,0.,-33.6))})
		for z: float in [-54.,50.]:
			var at := Vector3(side*56.,0.,z)
			rows.append({"id": "pad_light", "at": Transform3D(Basis.looking_at(Vector3(at.x,0.,at.z).normalized()),at)})
		# There they go down into a covered trench that runs in under the mount.
		for row: Array in [[-.55,.235,"pad_jacket"],[.05,.13,"site_yellow"],[.42,.07,"court_steel"],[.66,.07,"pad_blue"]]:
			var z: float = -31.-side*row[0]
			var y: float = .41+row[1]
			out.tube(PackedVector3Array([Vector3(side*22.,y,z),Vector3(side*21.2,y,z),Vector3(side*20.7,y-.3,z),Vector3(side*20.7,-.2,z)]),row[1],row[2],16 if row[1]>.1 else 10)
		out.box(AABB(Vector3(minf(side*19.9,side*21.4),0.,-32.1),Vector3(1.5,.14,2.2)),"site_concrete",.02)
		var x := Vector2(minf(side*19.9,side*15.),maxf(side*19.9,side*15.))
		_lid(out,x,Vector2(-31.6,-30.4))
		_lid(out,Vector2(side*15.6-.6,side*15.6+.6),Vector2(-30.4,-9.8 if id!="pad-a" else -20.))
	campus.stand(rows,node)
	_name(id,node)

# Gratings over a trench in a pad's deck, in lengths between two angles.
static func _lid(out: Masonry, x: Vector2, z: Vector2) -> void:
	var y := .014
	out.batch("court_grating").quad(Vector3(x.x,y,z.x),Vector3(x.y,y,z.x),Vector3(x.y,y,z.y),Vector3(x.x,y,z.y),Vector3.UP)
	for side: float in [x.x,x.y]: out.box(AABB(Vector3(side-.04,-.02,z.x),Vector3(.08,.045,z.y-z.x)),"court_steel",0.)
	for side: float in [z.x,z.y]: out.box(AABB(Vector3(x.x,-.02,side-.04),Vector3(x.y-x.x,.045,.08)),"court_steel",0.)

# Its name and what stands on it, from the vehicle's own data.
static func _name(id: String, node: Node3D) -> void:
	var pad: Dictionary = Crescent.PADS[id]
	var on := Precinct.quarter(PadDeck.BOARD,2)
	var y := 2.0
	for row: Array in [[pad.name,120,.0026,-1.16,.27],[LaunchShows.short(pad.vehicle),90,.0022,-1.16,.215]]+LaunchShows.summary(pad.vehicle).map(func(t: String) -> Array: return [t,60,.0021,-1.16,.16]):
		var line := sign_(row[0],row[1],row[2])
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.shaded = true
		line.transform = on*Transform3D(Basis.IDENTITY,Vector3(row[3],y,.032))
		node.add_child(line)
		y -= row[4]
