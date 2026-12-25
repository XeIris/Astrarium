class_name WorksDress
extends RefCounted

# What Manufacturing has besides its blocks and models: the assembly hall's skin and the rocket that goes
# together in it, the ground's paving and planting, and the letters on its signs.

const Masonry := preload("res://sim/expedition/masonry.gd")
const Garden := preload("res://sim/expedition/garden.gd")
const Plot := preload("res://sim/expedition/plot.gd")
const Hall := preload("res://sim/expedition/hall.gd")
const LEVEL := Crescent.LEVEL

static func dress(campus: Campus, on: WorksPark, node: Node3D, out: Masonry) -> void:
	_paving(on,out)
	for bed: Rect2 in on.beds: _bed(out,bed)
	_plant(campus,on,node)
	# The hall's skin throws a shadow, unlike the rest of what lies on blocks.
	var skin := Masonry.new()
	_skin(on,skin,out)
	skin.build(node,campus._finish)
	_hall(on,out)
	_craft(campus,on,node)
	_orbiter(on,node)
	_name(on,out,node)
	_words(on,node)
	_flags(campus,on,node)
	_floors(on,out)
	_thrift(campus,node)

static func _strip(out: Masonry, x: Vector2, z: Vector2, up: float, mat: String) -> void:
	var y := LEVEL+up
	out.batch(mat).quad(Vector3(x.x,y,z.x),Vector3(x.y,y,z.x),Vector3(x.y,y,z.y),Vector3(x.x,y,z.y),Vector3.UP)

# THE GROUND

static func _paving(on: WorksPark, out: Masonry) -> void:
	# The way from the train to the hall, in long pale flags between two bands of setts.
	_strip(out,Vector2(-142.,118.),Vector2(207.,217.),.0020,"court_walk")
	for z: float in [206.4,217.]: _strip(out,Vector2(-142.,118.),Vector2(z,z+.6),.0025,"court_sett")
	_strip(out,Vector2(14.,118.),Vector2(218.6,222.),.0020,"court_walk")
	for z: Vector2 in [Vector2(140.,206.4),Vector2(222.,290.)]:
		_strip(out,Vector2(64.7,68.3),z,.0020,"court_walk")
		for x: float in [64.1,68.3]: _strip(out,Vector2(x,x+.6),z,.0025,"court_sett")
	# Where hardware stands in the yards, and the way a craft is towed from the hangar to the avenue.
	for r: Rect2 in [Rect2(-46.4,145.,12.8,38.),Rect2(-23.4,145.,6.8,24.),Rect2(-107.,163.,14.,30.),Rect2(-71.,168.,10.,23.),Rect2(-107.,232.,14.,47.),Rect2(-126.,147.,6.,44.)]:
		for x: float in [r.position.x,r.end.x]: _strip(out,Vector2(x-.06,x+.06),Vector2(r.position.y,r.end.y),.003,"works_line")
		for z: float in [r.position.y,r.end.y]: _strip(out,Vector2(r.position.x,r.end.x),Vector2(z-.06,z+.06),.003,"works_line")
	for k in 23: _strip(out,Vector2(-82.1,-81.9),Vector2(106.+4.*k,108.4+4.*k),.003,"works_line")
	var c := WorksPark.POOL
	_ring(out,c,Vector2(6.3,11.6),.0030,"court_sett")
	_ring(out,c,Vector2(11.6,11.9),.0035,"court_kerb")

# A flat band round `c`, from r.x out to r.y.
static func _ring(out: Masonry, c: Vector3, r: Vector2, up: float, mat: String, n := 64) -> void:
	var batch := out.batch(mat)
	var at := Vector3(c.x,LEVEL+up,c.z)
	for i in n:
		var a := Vector3(cos(TAU*i/n),0.,sin(TAU*i/n))
		var b := Vector3(cos(TAU*(i+1)/n),0.,sin(TAU*(i+1)/n))
		batch.quad(at+a*r.x,at+b*r.x,at+b*r.y,at+a*r.y,Vector3.UP)

const COPING := .42
## How wide the planting is along a bed that also has a lawn.
const BORDER := 2.3

static func _lawned(bed: Rect2) -> bool:
	return minf(bed.size.x,bed.size.y)>7.4

static func _bed(out: Masonry, bed: Rect2) -> void:
	if _lawned(bed):
		LaunchDress._bed(out,bed)
		var lawn := bed.grow(-BORDER)
		_strip(out,Vector2(lawn.position.x,lawn.end.x),Vector2(lawn.position.y,lawn.end.y),.42,"bed")
		return
	var y := LEVEL+.33
	var a := bed.position
	var b := bed.end
	for z: float in [a.y,b.y-COPING]: out.box(AABB(Vector3(a.x,y,z),Vector3(b.x-a.x,.07,COPING)),"court_kerb",.012)
	for x: float in [a.x,b.x-COPING]: out.box(AABB(Vector3(x,y,a.y+COPING),Vector3(COPING,.07,b.y-a.y-2.*COPING)),"court_kerb",.012)
	_strip(out,Vector2(a.x+COPING,b.x-COPING),Vector2(a.y+COPING,b.y-COPING),.375,"court_mulch")

# Grasses, shrubs and low cover in drifts, closer than they grow alone and thinner where two kinds meet.
static func _plant(campus: Campus, on: WorksPark, node: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var kinds := {"court_grass": [] as Array[Transform3D], "court_shrub": [] as Array[Transform3D], "shrub_a": [] as Array[Transform3D]}
	for bed: Rect2 in on.beds:
		var a := bed.grow(-COPING-.4)
		var lawn := bed.grow(-BORDER-.1)
		var n := Vector2i(ceili(a.size.x/1.08),ceili(a.size.y/.96))
		for i in n.x:
			for k in n.y:
				var q := a.position+a.size*Vector2((i+.5)/n.x,(k+.5)/n.y)+Vector2(rng.randf_range(-.16,.16),rng.randf_range(-.16,.16))
				if _lawned(bed) and lawn.has_point(q): continue
				var drift := sin(q.x*.55+q.y*.42)+.6*sin(q.x*.21-q.y*.33+2.)
				if drift<-1.2 or rng.randf()<.10: continue
				var id := "court_grass" if drift>.15 else "court_shrub"
				var big := rng.randf_range(.85,1.2)
				if rng.randf()<.16:
					id = "shrub_a"
					big = rng.randf_range(.26,.44)
				kinds[id].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*big),Vector3(q.x,LEVEL+.372,q.y)))
	for id: String in kinds: Garden.strew(campus.models[id],kinds[id],id.to_pascal_case(),node,16.,64.,null,id=="court_shrub")

# THE ASSEMBLY HALL

static func _skin(on: WorksPark, skin: Masonry, out: Masonry) -> void:
	for row: Dictionary in on.skins:
		skin.box(row.box,row.mat,.02,Vector3.UP)
		var way: Vector3 = row.way
		var c: Vector3 = row.box.get_center()
		var h: Vector3 = row.box.size*.5
		var face := c+way*(h.dot(way.abs())+.012)
		var side := way.cross(Vector3.UP)
		var wide := h.dot(side.abs())
		out.batch("works_lining").start(Vector3.UP,Vector3.ZERO)
		out.batch("works_lining").quad(face-side*wide-Vector3.UP*h.y,face+side*wide-Vector3.UP*h.y,face+side*wide+Vector3.UP*h.y,face-side*wide+Vector3.UP*h.y,way)
	var p := on.assembly.plot
	# Channel glass in the slots, flush with the outside, and a frame round each.
	for way in 4:
		var mids: Array = []
		for d: float in (WorksPark.STRIPS if way<2 else WorksPark.ENDS):
			for s: float in [-1.,1.]: mids.append(s*d+(0. if way<2 else WorksPark.AXIS.y))
		var face: float = [.12,WorksPark.DEEP-.12,-WorksPark.HALF+.12,WorksPark.HALF-.12][way]
		var n: Vector3 = p.turn*[Vector3.FORWARD,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT][way]
		for m: float in mids:
			var at := func(a: float, y: float) -> Vector3: return p.at(a,y,face) if way<2 else p.at(face,y,a)
			out.batch("works_pane").quad(at.call(m-WorksPark.SLOT,WorksPark.TALL.x),at.call(m+WorksPark.SLOT,WorksPark.TALL.x),at.call(m+WorksPark.SLOT,WorksPark.TALL.y),at.call(m-WorksPark.SLOT,WorksPark.TALL.y),n)
			var t: Vector2 = [Vector2(-.35,.1),Vector2(WorksPark.DEEP-.1,WorksPark.DEEP+.35),Vector2(-WorksPark.HALF-.35,-WorksPark.HALF+.1),Vector2(WorksPark.HALF-.1,WorksPark.HALF+.35)][way]
			for s: float in [-1.,1.]:
				var a := Vector2(m+s*(WorksPark.SLOT+.45)-.45,m+s*(WorksPark.SLOT+.45)+.45)
				skin.box(p.aabb(a,Vector2(10.,WorksPark.HALL_HIGH),t) if way<2 else p.aabb(t,Vector2(10.,WorksPark.HALL_HIGH),a),"works_slate",.03,Vector3.UP)

# What of the hall is neither wall nor model: the lining under its roof, rails for its crane and paint on its floor.
static func _hall(on: WorksPark, out: Masonry) -> void:
	var p := on.assembly.plot
	var h := WorksPark.HALF-.5
	var y := WorksPark.HALL_HIGH-.05
	out.batch("works_lining").quad(p.at(-h,y,.5),p.at(h,y,.5),p.at(h,y,157.5),p.at(-h,y,157.5),Vector3.DOWN)
	for w: float in [3.,155.]: out.box(p.aabb(Vector2(-h,h),Vector2(137.,139.4),Vector2(w-.4,w+.4)),"works_steel",0.)

# The hall's name and its sign, a crescent and the star it holds, thirty metres across the bays over the porch.
static func _name(on: WorksPark, out: Masonry, node: Node3D) -> void:
	var p := on.assembly.plot
	const R := 15.
	const N := 40
	var mid := Vector2(0.,118.)
	var batch := out.batch("works_slate_flat")
	var at := func(q: Vector2) -> Vector3: return p.at(q.x,q.y,-.06)
	var n := p.turn*Vector3.FORWARD
	# Two arcs that meet in the horns: the outer about the middle, the inner about a point beside it.
	var horn := .62
	var off := 5.6
	var r := Vector2(R*cos(horn)-off,R*sin(horn)).length()
	var inner := atan2(R*sin(horn),R*cos(horn)-off)
	for i in N:
		var a := [Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO]
		for k in 2:
			var t := float(i+k)/N
			a[k] = mid+Vector2.from_angle(lerpf(horn,TAU-horn,t))*R
			a[3-k] = mid+Vector2(off,0.)+Vector2.from_angle(lerpf(inner,TAU-inner,t))*r
		batch.quad(at.call(a[0]),at.call(a[1]),at.call(a[2]),at.call(a[3]),n)
	var star := mid+Vector2(6.4,0.)
	for i in 4:
		var a := Vector2.from_angle(PI*.5*i)*4.2
		var b := Vector2.from_angle(PI*.5*i+PI*.25)*1.1
		var c := Vector2.from_angle(PI*.5*i-PI*.25)*1.1
		out.batch("works_ember").quad(at.call(star),at.call(star+c),at.call(star+a),at.call(star+b),n)
	for row: Array in [["ASSEMBLY",Vector3(0.,82.,-.05),8.2],["Assembly hall",Vector3(0.,WorksPark.PORCH.y+.25,-WorksPark.PORCH.z-.02),.30]]:
		var name_ := LaunchDress.sign_(row[0],200,row[2]/140.,Color(.16,.20,.23) if row[2]>1. else Color(.92,.90,.86))
		name_.transform = p.frame()*Transform3D(Basis(Vector3.UP,PI),row[1])
		node.add_child(name_)
	for row: Array in [[on.payload,"Payload hall",Vector3(0.,6.5,-.06)],[on.shop,"Machine shop",Vector3(0.,7.2,-.06)],[on.hangar,"Hangar",Vector3(-62.,5.2,-.06)]]:
		_plate(out,node,row[0].plot,row[2],row[1],.62)
	_plate(out,node,on.canteen,Vector3(4.,3.08,-Hall.EAVES-.05),"Canteen",.22)

# A name on a dark plate that stands off a building's front.
static func _plate(out: Masonry, node: Node3D, p: Plot, at: Vector3, text: String, tall: float) -> void:
	var name_ := LaunchDress.sign_(text,200,tall/140.)
	var wide := name_.font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,200).x*tall/140.
	out.box(p.aabb(Vector2(at.x-wide*.5-tall*.6,at.x+wide*.5+tall*.6),Vector2(at.y-tall,at.y+tall),Vector2(at.z-.06,at.z)),"works_dark",.01)
	name_.transform = p.frame()*Transform3D(Basis(Vector3.UP,PI),at-Vector3(0.,0.,.065))
	node.add_child(name_)

# Whatever is written on the area's signs.
static func _words(on: WorksPark, node: Node3D) -> void:
	for row: Dictionary in on.words:
		var it := LaunchDress.sign_(row.text,60,row.size/42.)
		if row.wide>0.:
			it.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			it.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		it.transform = row.at
		it.visibility_range_end = 700.*row.size
		node.add_child(it)

# One flag to a pole, each its own model so that the wind takes them at different times.
static func _flags(campus: Campus, on: WorksPark, node: Node3D) -> void:
	var k := 0
	for prop: Dictionary in on.props:
		if prop.id!="works_pole": continue
		var flag := MeshInstance3D.new()
		flag.mesh = campus.models[["works_flag_a","works_flag_b","works_flag_c"][k%3]]
		flag.transform = prop.at*Transform3D(Basis.IDENTITY,Vector3(.06,8.75,0.))
		node.add_child(flag)
		k += 1

# What is painted or laid on the halls' floors: ways to walk, what stands where, and the clean room's sheet.
static func _floors(on: WorksPark, out: Masonry) -> void:
	var mark := func(p: Plot, u: Vector2, w: Vector2, mat: String, up := .004) -> void:
		var b := p.aabb(u,Vector2(up,up),w)
		var y := b.position.y
		out.batch(mat).quad(Vector3(b.position.x,y,b.position.z),Vector3(b.end.x,y,b.position.z),Vector3(b.end.x,y,b.end.z),Vector3(b.position.x,y,b.end.z),Vector3.UP)
	var ring := func(p: Plot, r: Rect2, mat := "works_line") -> void:
		for u: float in [r.position.x,r.end.x]: mark.call(p,Vector2(u-.05,u+.05),Vector2(r.position.y,r.end.y),mat)
		for w: float in [r.position.y,r.end.y]: mark.call(p,Vector2(r.position.x,r.end.x),Vector2(w-.05,w+.05),mat)
	var p := on.assembly.plot
	for s: float in [-1.,1.]: mark.call(p,Vector2(s*2.8-.06,s*2.8+.06),Vector2(16.4,WorksPark.ROUTE.y),"works_gold")
	for r: Rect2 in [Rect2(36.6,28.6,10.8,10.8),Rect2(-49.4,28.6,10.8,10.8),Rect2(54.,112.,12.,12.),Rect2(-31.,57.5,51.5,43.)]: ring.call(p,r,"works_gold")
	mark.call(on.payload.plot,Vector2(-37.,37.),Vector2(24.1,47.5),"works_clean")
	ring.call(on.payload.plot,Rect2(12.4,3.8,7.2,8.4))
	var q := on.shop.plot
	for u: float in [-2.6,2.6]: mark.call(q,Vector2(u-.05,u+.05),Vector2(1.,62.),"works_line")
	for w: float in [16.4,18.2,24.6,26.2]: mark.call(q,Vector2(-50.,-5.),Vector2(w-.05,w+.05),"works_line")
	ring.call(q,Rect2(-44.,40.4,14.4,11.4))
	var h := on.hangar.plot
	for r: Rect2 in [Rect2(-14.,14.,28.,46.),Rect2(-42.,8.,16.,18.),Rect2(27.,10.,18.,17.)]: ring.call(h,r)
	mark.call(h,Vector2(-.1,.1),Vector2(-18.,60.),"works_line")

## How far off a model is still drawn, m, and whether it throws a shadow. The rest are drawn from anywhere.
const THRIFT := {"works_stool": [45.,false], "works_specs": [40.,false], "works_pins": [50.,false], "works_coats": [50.,false], "works_hats": [60.,true], "works_sink": [50.,false], "works_shelf": [80.,false],
	"works_diner_a": [50.,true], "works_diner_b": [50.,true], "works_chair": [50.,true], "works_servery": [60.,true], "works_brew": [50.,false], "works_dresser": [50.,false], "works_pendant": [60.,false],
	"works_lathe": [110.,true], "works_mill": [110.,true], "works_drill": [90.,false], "works_bench_a": [90.,true], "works_bench_b": [90.,true], "works_lab": [70.,false], "works_drawing": [70.,false], "works_counter": [80.,false],
	"works_plate": [70.,false], "works_bars": [80.,false], "works_gown": [70.,false], "works_rover": [120.,true], "works_probe": [120.,true], "works_capsule": [130.,true], "works_plane": [170.,true], "works_glider": [170.,true], "works_cowl": [90.,true],
	"works_bottles": [120.,true], "works_drums": [120.,true], "works_pallet": [120.,true], "works_crate": [140.,true], "works_chain": [90.,false], "works_ladder": [100.,true], "works_lectern": [90.,true], "works_tap": [80.,true], "works_herbs": [90.,true],
	"works_case": [100.,false], "works_panel": [60.,false], "works_down": [70.,false], "ctrl_rail": [70.,false], "ctrl_chair": [45.,false], "court_hoop": [80.,true], "court_ext": [40.,false], "court_exit": [40.,false], "room_plant": [60.,true], "suit_cart": [60.,true]}

static func _thrift(campus: Campus, node: Node3D) -> void:
	var limits := {}
	for id: String in THRIFT: limits[campus.models[id]] = THRIFT[id]
	for child in node.get_children():
		if not child is MultiMeshInstance3D or not limits.has(child.multimesh.mesh): continue
		var row: Array = limits[child.multimesh.mesh]
		child.visibility_range_end = row[0]
		child.lod_bias = .6
		if not row[1]: child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# THE ROCKET

## The days of a stack, and the stage each lifts. The first she sees is the third.
const DAYS := [["S-IC on the platform","sic"],["S-II onto the S-IC","sii"],["S-IVB onto the S-II","sivb"],["Spacecraft onto the S-IVB","csm"],
	["Umbilicals connected",""],["Power and leak checks",""],["Countdown rehearsal",""],["Ready to roll out",""]]
const FIRST := 2
## Hours at which a stage leaves its stand, is as high as it goes, is over the stack, and is down.
const LIFT := [3.,4.5,5.5,17.]
## How far it is held over the stack before it is let down, m.
const CLEAR := 14.
## How the ring of the hook fits each: across, along, and its height on the stage.
const RINGS := {"sii": [Vector3(1.,1.,1.),26.4], "sivb": [Vector3(.62,.8,.62),24.4], "csm": [Vector3(.62,2.7,.62),4.2]}

static func day(hour: float) -> int:
	return posmod(floori(hour/24.)+FIRST,DAYS.size())

## Where the foot of a stage stands on the stack, over the hall's floor.
static func rung(key: String) -> float:
	var y := WorksPark.FOOT
	for spec: Dictionary in Vehicles.get_vehicle("saturnv").stages:
		if spec.key==key: return y
		y += float(spec.L)+float(spec.get("look",{}).get("interstage",0.))
	return y

## How high over its place on the stack the stage being lifted is at `hour`, m.
static func held(hour: float) -> float:
	return CLEAR*(1.-clampf((fposmod(hour,24.)-LIFT[2])/(LIFT[3]-LIFT[2]),0.,1.))

# Where a stage's foot is at `hour`, in the hall's axes.
static func _where(key: String, hour: float) -> Vector3:
	var step := DAYS.find_custom(func(row: Array) -> bool: return row[1]==key)
	var today := day(hour)
	var up := Vector3(WorksPark.AXIS.x,rung(key),WorksPark.AXIS.y)
	if step<today or key=="sic": return up
	var stand: Vector2 = WorksPark.STANDS[key]
	var foot := Vector3(stand.x,3.75,stand.y)
	var h := fposmod(hour,24.)
	if step>today or h<LIFT[0]: return foot
	var high := up.y+CLEAR
	if h<LIFT[1]: return Vector3(foot.x,lerpf(foot.y,high,(h-LIFT[0])/(LIFT[1]-LIFT[0])),foot.z)
	if h<LIFT[2]: return Vector3(foot.x,high,foot.z).lerp(Vector3(up.x,high,up.z),(h-LIFT[1])/(LIFT[2]-LIFT[1]))
	return up+Vector3.UP*held(hour)

## Put the stages and the crane where the hour has them.
static func hoist(on: WorksPark, hour: float) -> void:
	if on.moving.is_empty() or not is_instance_valid(on.moving.crane): return
	var today := day(hour)
	var p := on.assembly.plot
	var hook := Vector3(-30.,128.,40.)
	for key: String in ["sic","sii","sivb","csm"]:
		var at := _where(key,hour)
		on.moving[key].position = p.at(at.x,at.y,at.z)
		if DAYS[today][1]==key and RINGS.has(key): hook = at+Vector3.UP*RINGS[key][1]
	var size: Vector3 = RINGS.get(DAYS[today][1],RINGS.sii)[0]
	on.moving.hook.transform = Transform3D(p.turn*Basis.from_scale(size),p.at(hook.x,hook.y,hook.z))
	on.moving.crane.position = p.at(hook.x,0.,0.)
	on.moving.trolley.position = p.at(hook.x,0.,hook.z)
	var from := hook.y+8.6*size.y
	on.moving.ropes.transform = Transform3D(Basis.from_scale(Vector3(1.,140.-from,1.)),p.at(hook.x,from,hook.z))

static func _craft(campus: Campus, on: WorksPark, node: Node3D) -> void:
	var p := on.assembly.plot
	var mats := {}
	var craft := CraftModel.build_craft(Vehicles.get_vehicle("saturnv"))
	for stage: CraftModel.CraftStage in craft.stages:
		var group: Node3D = stage.group
		craft.group.remove_child(group)
		_lit(campus,group,mats)
		# The ring under the second stage goes up with it.
		if stage.key=="sii_aft_is":
			on.moving.ring = group
			continue
		on.moving[stage.key] = group
		group.position = Vector3.ZERO
		if stage.key=="sii":
			group.add_child(on.moving.ring)
			on.moving.ring.position = Vector3.DOWN*1.5
		node.add_child(group)
	on.moving.erase("ring")
	craft.group.free()
	# The crane: two girders from wall to wall, a trolley across them, ropes and the hook.
	var steel := Masonry.new()
	var turn := Transform3D(p.turn,Vector3.ZERO)
	for u: float in [-2.6,2.6]: steel.box(turn*AABB(Vector3(u-.7,139.4,1.6),Vector3(1.4,3.,154.8)),"works_gold",0.)
	for w: float in [1.6,154.8]: steel.box(turn*AABB(Vector3(-4.,139.4,w),Vector3(8.,1.2,1.6)),"works_gold",0.)
	on.moving.crane = _part(campus,node,steel)
	steel.box(turn*AABB(Vector3(-3.6,142.4,-2.6),Vector3(7.2,1.8,5.2)),"works_steel",0.)
	steel.box(turn*AABB(Vector3(-1.4,140.,-1.6),Vector3(2.8,2.4,3.2)),"works_gold",0.)
	on.moving.trolley = _part(campus,node,steel)
	for u: float in [-.45,.45]:
		for w: float in [-.3,.3]: steel.rod(Vector3(w,0.,u),Vector3(w,1.,u),.05,"works_steel",-1.,5)
	on.moving.ropes = _part(campus,node,steel)
	on.moving.hook = MeshInstance3D.new()
	on.moving.hook.mesh = campus.models.works_hook
	node.add_child(on.moving.hook)
	hoist(on,campus.screens.now.hour)
	# The stages that lie in the yards are in the open, in the materials flights give them.
	for row: Array in WorksPark.LYING:
		_stage(row[0],row[1],Transform3D(Basis(Vector3.UP,row[3])*Basis(Vector3.RIGHT,PI*.5)*Basis(Vector3.UP,PI*.25),row[2]+Vector3.UP*LEVEL),node)

# One stage of a flight's craft by itself, in the materials flights give it. `to` is where its foot goes.
static func _stage(car: String, key: String, to: Transform3D, node: Node3D) -> void:
	var craft := CraftModel.build_craft(Vehicles.get_vehicle(car))
	for stage: CraftModel.CraftStage in craft.stages:
		if stage.key!=key: continue
		craft.group.remove_child(stage.group)
		stage.group.transform = to
		node.add_child(stage.group)
	craft.group.free()

# The orbiter in the hangar, on its jacks, nose to the door. Its model stands on its tail with the belly toward -z.
static func _orbiter(on: WorksPark, node: Node3D) -> void:
	var p := on.hangar.plot
	var nose := p.turn*Vector3.FORWARD
	var lying := Basis(nose.cross(Vector3.UP),nose,Vector3.UP)
	const MIDDLE := Vector3(0.,18.4,-3.58)
	var at := WorksPark.ORBITER
	_stage("shuttle","orbiter",Transform3D(lying,p.at(at.x,at.y,at.z)-lying*MIDDLE),node)

static func _part(campus: Campus, node: Node3D, steel: Masonry) -> Node3D:
	var out := Node3D.new()
	steel.build(out,campus._finish)
	node.add_child(out)
	return out

# A craft in the hall's light: its own materials, over the shader that knows the hall.
static func _lit(campus: Campus, group: Node3D, mats: Dictionary) -> void:
	var shader: Shader = campus.finishes.works_skin.shader
	for it: MeshInstance3D in group.find_children("*","MeshInstance3D",true,false):
		for i in it.mesh.get_surface_count():
			var from := it.get_active_material(i) as BaseMaterial3D
			if from==null: continue
			if not mats.has(from):
				var to := ShaderMaterial.new()
				to.shader = shader
				to.set_shader_parameter("albedo",from.albedo_color)
				to.set_shader_parameter("rough",from.roughness)
				to.set_shader_parameter("metal",from.metallic)
				for pair: Array in [["colour",from.albedo_texture],["worn",from.roughness_texture],["relief",from.normal_texture]]:
					if pair[1]!=null: to.set_shader_parameter(pair[0],pair[1])
				mats[from] = to
			it.set_surface_override_material(i,mats[from])
