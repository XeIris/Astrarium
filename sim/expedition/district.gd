class_name District
extends Precinct

# What the areas beyond Academic and Launch have in common: the station on its dock (Crescent.DOCK), the
# street outside it with the island road running through, a court, a bus stop, a car park, and ground that is
# level where she walks and eases into the island's country. An area lays its own places in _lay().

const Plot := preload("res://sim/expedition/plot.gd")
const Hall := preload("res://sim/expedition/hall.gd")
const Shed := preload("res://sim/expedition/shed.gd")
const Station := preload("res://sim/expedition/station.gd")
const LEVEL := Crescent.LEVEL
## The middle of the street, which is the island road's, and how much of it is paved as a court.
const STREET := Crescent.DOCK.x-Crescent.ASIDE
const PAVED := Vector2(148.,276.)
const CROSSING := Vector2(207.,217.)

## What the areas' big buildings, their streets and the roads between them are made of.
const FINISHES := {
	"shed_skin": {"map": "paint", "tint": "a9adac", "gloss": .52, "slab": Vector2(1.,40.), "bond": 0., "joint": .02, "lip": .012, "heave": .004, "vary": .03, "fill": "6f7473", "drift": .06},
	"shed_roof": {"map": "paint", "tint": "7d8385", "gloss": .55, "drift": .08, "grime": .08},
	"shed_floor": {"map": "concrete", "tint": "8f8d88", "gloss": .38, "slab": Vector2(6.,6.), "bond": 0., "joint": .006, "lip": 0., "heave": .001, "vary": .04, "drift": .08, "grime": .10, "fill": "4a4846"},
	"shed_steel": {"map": "paint", "tint": "5d6a70", "gloss": .50, "bare": ["8f9597",.3]},
	"works_yellow": {"map": "paint", "tint": "b98d22", "gloss": .48, "bare": ["6f6a5c",.5]},
	"works_stage": {"map": "paint", "tint": "cdcac3", "gloss": .42, "coat": .4},
	"works_dark": {"map": "paint", "tint": "2a2e33", "gloss": .5},
	"pine_deck": {"map": "wood", "tint": "86705a", "tile": 1.2, "gloss": .74, "slab": Vector2(.145,3.6), "joint": .006, "vary": .15, "lip": .004, "heave": .009, "drift": .08, "fill": "191410"},
	"pine_clad": {"map": "wood", "tint": "6d5744", "tile": 1.1, "gloss": .72, "slab": Vector2(.14,4.), "joint": .0035, "vary": .15, "lip": .005, "heave": .012, "drift": .10, "fill": "15100c"},
	"pine_white": {"map": "paint", "tint": "d6d5cf", "gloss": .45},
	"pine_floor_a": {"map": "vinyl", "tint": "7f7466", "tile": .8, "gloss": .5, "slab": Vector2(2.,20.), "joint": .002, "vary": .01, "lip": 0., "heave": 0., "fill": "5a5248"},
	"country": {"shader": "country", "map": "green_rock"},
	"road": {"shader": "road", "map": "asphalt"},
	"road_verge": {"map": "asphalt", "tint": "8a7f6b", "tile": 1., "gloss": .94, "relief": 1.2},
	"road_stone": {"map": "asphalt", "tint": "9c8d74", "tile": 1.6, "gloss": .95, "relief": 1.6, "drift": .10},
	"road_deck": {"map": "concrete", "tint": "8f8c86", "gloss": .82, "drift": .08, "grime": .14},
	"road_runway": {"map": "concrete", "tint": "7d7d7c", "gloss": .85, "slab": Vector2(7.6,7.6), "bond": 0., "joint": .02, "vary": .06, "grime": .2, "fill": "2c2d30"},
}

var id := ""
## Paved or built ground, which the land is levelled to.
var hard: Array[Rect2] = []
## Halls and sheds, for what dresses them.
var halls: Array = []
var sheds: Array = []
## Where the floor is left out for a bay under it (Gondola.deck), which the land is left out of too.
var pit := Rect2()
## The heights its ground is drawn with, once it is.
var field: Campus.Field = null
static var noise := _slow()
## The ground it draws, and whether the line and the road run through it.
var own := Rect2()
var _back := Transform3D.IDENTITY
var _up := 0.

static func _slow() -> FastNoiseLite:
	var out := FastNoiseLite.new()
	out.seed = 11
	out.frequency = .013
	out.fractal_octaves = 5
	return out

func _init(which: String) -> void:
	id = which
	var about := Crescent.about(id)
	title = about.name
	own = about.own
	bounce = 1.4
	open = true
	tracked = true
	_back = Crescent.frame(id)
	_up = about.up
	_arrive()
	if tracked: _footbridge()
	_lay()
	# What is built on is not grown on.
	for hall in sheds: hard.append(hall.plot.area(Vector2(-hall.half,hall.half),Vector2(0.,hall.deep)))
	for hall in halls: hard.append(hall.plot.area(Vector2(-hall.half,hall.half),Vector2(0.,hall.deep)))
	settle()

## The station and the street outside it.
func _arrive() -> void:
	station = Plot.new(self,Crescent.DOCK,1)
	Station.lay(station)
	Carriage.lay(station)
	hard.append(Rect2(140.,DOCK_LOW-8.,16.,DOCK_HIGH-DOCK_LOW+16.))
	_street()

const DOCK_LOW := 166.
const DOCK_HIGH := 258.

## The footbridge over the line, from the street outside the station to the trams on the other side: how it lies along z, where each
## stair begins and ends, and how high its deck is over the paving, which a train's roof clears.
const ACROSS := Vector2(268.4,271.8)
const FLIGHT := Vector4(128.6,137.6,170.4,179.4)
const CLEARS := 5.4
const TREADS := 29
const TRAM_YARD := Rect2(179.4,252.,21.,30.)
const NEAR_BRIDGE := Rect2(FLIGHT.x,ACROSS.x,FLIGHT.w-FLIGHT.x,ACROSS.y-ACROSS.x)

func _footbridge() -> void:
	pave(TRAM_YARD)
	# At Trade the stop is a few steps on, past the loop's own bend.
	if id=="trade": pave(Rect2(TRAM_YARD.end.x,274.,14.,8.))
	var top := LEVEL+CLEARS
	block(Vector2(FLIGHT.y,FLIGHT.z),Vector2(top-.42,top),ACROSS,"court_walk",false)
	floors.append(NEAR_BRIDGE)
	for side: float in [-1.,1.]:
		for i in TREADS:
			var a := lerpf(FLIGHT.x if side<0. else FLIGHT.w,FLIGHT.y if side<0. else FLIGHT.z,float(i)/TREADS)
			var b := lerpf(FLIGHT.x if side<0. else FLIGHT.w,FLIGHT.y if side<0. else FLIGHT.z,float(i+1)/TREADS)
			var y := LEVEL+CLEARS*(i+1)/TREADS
			block(Vector2(minf(a,b),maxf(a,b)),Vector2(maxf(LEVEL-.3,y-.6),y),ACROSS,"court_walk",false,false)
	# Its walls stand on the ground, so that nobody walks in under a stair, and are glass where they are above her knees.
	for z: Vector2 in [Vector2(ACROSS.x-.16,ACROSS.x),Vector2(ACROSS.y,ACROSS.y+.16)]:
		for run: Vector4 in [Vector4(FLIGHT.x,FLIGHT.y,LEVEL,top),Vector4(FLIGHT.z,FLIGHT.w,top,LEVEL)]:
			const N := 6
			for i in N:
				var x := Vector2(lerpf(run.x,run.y,float(i)/N),lerpf(run.x,run.y,float(i+1)/N))
				var hi := maxf(lerpf(run.z,run.w,float(i)/N),lerpf(run.z,run.w,float(i+1)/N))
				block(x,Vector2(LEVEL-.3,hi+1.06),z,"court_wall")
		block(Vector2(FLIGHT.y,FLIGHT.z),Vector2(top-.42,top+.12),z,"court_frame",true,false)
		block(Vector2(FLIGHT.y,FLIGHT.z),Vector2(top+.12,top+1.1),Vector2(z.x+.06,z.x+.10),"glass",true,false)
		block(Vector2(FLIGHT.y,FLIGHT.z),Vector2(top+1.1,top+1.16),z,"court_steel",true,false)
	for x: float in [FLIGHT.y+.3,FLIGHT.z-.3]:
		for z: float in [ACROSS.x+.3,ACROSS.y-.3]: block(Vector2(x-.2,x+.2),Vector2(LEVEL-.4,top-.42),Vector2(z-.2,z+.2),"court_frame",false,false)
	lamp_post(TRAM_YARD.position.x+3.,TRAM_YARD.position.y+3.)
	lamp_post(TRAM_YARD.position.x+3.,TRAM_YARD.end.y-3.)

## Her body goes up its stairs as if they were a ramp.
func support(x: float, z: float) -> float:
	return _step(x,true) if tracked and NEAR_BRIDGE.has_point(Vector2(x,z)) else height(x,z)

# How high she stands on what every station has on the far side of its line: the bridge to it, and a tram's platform on
# the paving there. -INF anywhere else.
func _beyond(p: Vector2) -> float:
	if not tracked or p.x<FLIGHT.x: return -INF
	if NEAR_BRIDGE.has_point(p): return _step(p.x)
	if p.x<FLIGHT.z or not paved(p): return -INF
	var home := _back*Vector3(p.x,0.,p.y)
	return Trams.bed(Vector2(home.x,home.z),LEVEL+_up)-_up

# How high the footbridge is at x along it.
func _step(x: float, smooth_ := false) -> float:
	var t := 1. if x>=FLIGHT.y and x<=FLIGHT.z else clampf((x-FLIGHT.x)/(FLIGHT.y-FLIGHT.x) if x<FLIGHT.y else (FLIGHT.w-x)/(FLIGHT.w-FLIGHT.z),0.,1.)
	return LEVEL+CLEARS*(t if smooth_ else minf(floorf(t*TREADS)+1.,TREADS)/TREADS)

## An area's own places.
func _lay() -> void:
	pass

func frame() -> Transform3D:
	return _back

## Level where it is paved, and the ground as it is drawn everywhere else.
func height(x: float, z: float) -> float:
	var p := Vector2(x,z)
	if pit.has_point(p): return LEVEL if Gondola.AFLOAT.has_point(p) else LEVEL-Gondola.DEEP
	return maxf(LEVEL if paved(p) else -INF if NEAR_BRIDGE.has_point(p) and tracked else ground(p),_beyond(p))

## The ground as it is drawn, with the road over it.
func ground(p: Vector2) -> float:
	var y := land(p) if field==null else field.at(p)
	if not tracked: return y
	var home := _back*Vector3(p.x,0.,p.y)
	# Toward its rim the country is drawn through it, in larger pieces.
	if _rim(p)<120.: y = maxf(y,Country.held().at(Vector2(home.x,home.z))-_up)
	return Roads.held().over(Vector2(home.x,home.z),y+_up)-_up

func built(p: Vector2) -> bool:
	return paved(p) or tracked and NEAR_BRIDGE.has_point(p)

func paved(p: Vector2) -> bool:
	for r in hard: if r.has_point(p): return true
	return false

func plant(at: Vector3, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,yaw),Vector3(at.x,height(at.x,at.z),at.z)) if built(Vector2(at.x,at.z)) else lay(at,yaw)

func limit(p: Vector3, from: Vector3) -> Vector3:
	var out := super(p,from)
	# Where there is no road off its own ground, she stays on it.
	if not tracked:
		var free := own.grow(-70.)
		out.x = clampf(out.x,free.position.x,free.end.x)
		out.z = clampf(out.z,free.position.y,free.end.y)
	return roam(out,from)

## Paving from corner to corner that she can walk on.
func pave(r: Rect2, mat := "court_pave", walk := true) -> void:
	block(Vector2(r.position.x,r.end.x),Vector2(LEVEL-.6,LEVEL),Vector2(r.position.y,r.end.y),mat,false,false)
	hard.append(r)
	if walk: floors.append(r)

# The way from the train to the court, over the street, which cars and people share.
func _street() -> void:
	pave(Rect2(STREET+4.,PAVED.x,142.-STREET-4.,PAVED.y-PAVED.x),"court_walk")
	block(Vector2(STREET-4.,STREET+4.),Vector2(LEVEL-.6,LEVEL),PAVED,"court_sett",false,false)
	hard.append(Rect2(STREET-4.,PAVED.x,8.,PAVED.y-PAVED.x))
	floors.append(Rect2(STREET-4.2,PAVED.x,8.4,PAVED.y-PAVED.x))
	for z in range(int(PAVED.x)+4,int(PAVED.y),6):
		if z>CROSSING.x-1. and z<CROSSING.y+1.: continue
		for x: float in [STREET-4.35,STREET+4.35]: _bollard(Vector3(x,LEVEL,z))
	# Where the bus stands, and who waits for it: a roof on posts over a seat, open to the street.
	var s := Vector3(STREET+7.4,LEVEL,186.)
	for z: float in [-2.9,2.9]:
		block(Vector2(s.x+.75,s.x+.87),Vector2(LEVEL,LEVEL+2.5),Vector2(s.z+z-.06,s.z+z+.06),"court_frame",true,false)
	block(Vector2(s.x+.80,s.x+.82),Vector2(LEVEL+.15,LEVEL+2.3),Vector2(s.z-2.84,s.z+2.84),"glass",true,false)
	block(Vector2(s.x-1.,s.x+1.1),Vector2(LEVEL+2.5,LEVEL+2.62),Vector2(s.z-3.3,s.z+3.3),"court_flash",false)
	put("bench",quarter(Vector3(s.x+.40,LEVEL,s.z),1),Finishes.BENCH)
	bays.append({"id": "bus", "at": Vector3(STREET+2.2,LEVEL,186.), "yaw": 0.})

func _bollard(at: Vector3) -> void:
	put("court_bollard",quarter(at,0),[AABB(Vector3(-.06,0.,-.06),Vector3(.12,.95,.12))],false)

func lamp_post(x: float, z: float) -> void:
	posts.append(Vector3(x,LEVEL,z))
	block(Vector2(x-.07,x+.07),Vector2(LEVEL,LEVEL+3.),Vector2(z-.07,z+.07),"",true,false)

func tree(x: float, z: float) -> void:
	trees.append(Vector3(x,LEVEL,z))
	block(Vector2(x-.17,x+.17),Vector2(LEVEL,LEVEL+2.2),Vector2(z-.17,z+.17),"",true,false)

## Rows of parking off the street, between `z.x` and `z.y`, and a car in the first of them.
func car_park(x: Vector2, z: Vector2) -> void:
	var r := Rect2(x.x,z.x,x.y-x.x,z.y-z.x)
	pave(r,"asphalt")
	floors.append(Rect2(minf(x.y,STREET-4.),z.x,absf(STREET-4.-x.y)+.2,z.y-z.x))
	var n := floori((z.y-z.x-2.)/2.9)
	for i in n:
		var at := z.x+1.+2.9*(i+.5)
		bays.append({"id": "bay", "at": Vector3(x.x+3.2,LEVEL,at), "yaw": -PI*.5, "taken": i%3!=1})

## A line of hedge she cannot cross, along one axis.
func hedge(a: Vector2, b: Vector2, tall := 1.1) -> void:
	var lo := a.min(b)
	var hi := a.max(b)
	if hi.x-lo.x<.1: block(Vector2(lo.x-.4,lo.x+.4),Vector2(LEVEL-.2,LEVEL+tall),Vector2(lo.y,hi.y),"hedge",true,false)
	else: block(Vector2(lo.x,hi.x),Vector2(LEVEL-.2,LEVEL+tall),Vector2(lo.y-.4,lo.y+.4),"hedge",true,false)

# THE GROUND ROUND IT

## What the land does out from the built ground, on LEVEL-1: an area's own hills or shore.
func relief(p: Vector2) -> float:
	return natural(p)+.5*noise.get_noise_2d(p.x*3.,p.y*3.)+.25*noise.get_noise_2d(p.x*11.,p.y*11.)

## The country there, but for how far it is baked to stay under this ground (island.py).
func natural(p: Vector2) -> float:
	var home := _back*Vector3(p.x,0.,p.y)
	return Country.held().at(Vector2(home.x,home.z))-_up+2.4*smoothstep(70.,130.,_rim(p))

func _rim(p: Vector2) -> float:
	return minf(minf(p.x-own.position.x,own.end.x-p.x),minf(p.y-own.position.y,own.end.y-p.y))

func out_of(p: Vector2) -> float:
	var best := 1e9
	for r in hard: best = minf(best,p.distance_to(p.clamp(r.position,r.end)))
	return best

## Height of its ground, in its own metres. It meets the country at its rim.
func land(p: Vector2) -> float:
	var out := out_of(p)
	var y := lerpf(LEVEL-.016,relief(p),smoothstep(2.5,34.,out)) if out<34. else relief(p)
	# The road comes in on a bank of its own, and the line in a cutting.
	var gap := absf(p.x-Crescent.DOCK.x) if tracked else 1e9
	var aside := absf(p.x-STREET) if tracked else 1e9
	if aside<30.: y = lerpf(LEVEL-.30-.7*smoothstep(90.,480.,absf(p.y-Crescent.DOCK.z)),y,smoothstep(7.,30.,aside))
	if gap<8.: y = minf(y,lerpf(-1.35,y,smoothstep(3.6,8.,gap)))
	# So do the airport's taxiway and a tram's.
	if id=="air" and p.x<-430.:
		var home := _back*Vector3(p.x,0.,p.y)
		var strip := Roads.held().taxi.near(Vector2(home.x,home.z))
		if not strip.is_empty(): y = lerpf(strip.y-_up-.6,y,smoothstep(Roads.TAXI+1.,Roads.TAXI+34.,absf(strip.off)))
	if tracked and p.x>FLIGHT.z:
		var home := _back*Vector3(p.x,0.,p.y)
		var tram := Trams.course().near(Vector2(home.x,home.z))
		if not tram.is_empty(): y = lerpf(tram.y-_up-.05,y,smoothstep(Trams.BED+1.,Trams.BED+16.,absf(tram.off)))
	var rim := _rim(p)
	return lerpf(natural(p)+.06-.6*(1.-smoothstep(0.,8.,rim)),y,smoothstep(12.,90.,rim)) if rim<90. else y

## Whether a wood may stand at p.
func wooded(p: Vector2) -> bool:
	return out_of(p)>12. and (not tracked or absf(p.x-Crescent.DOCK.x)>15. and absf(p.x-STREET)>12.)

## How many times a wood is begun there, for the ground it draws.
var pines := 700

func dress(campus: Campus, node: Node3D) -> void:
	const GRID := 160
	var step := own.size/GRID
	var hole := Rect2i()
	if pit.has_area():
		hole.position = Vector2i(((pit.position-own.position)/step).floor())
		hole.end = Vector2i(((pit.end-own.position)/step).ceil())
	field = campus.turf(own,Vector2i(GRID+1,GRID+1),land,node,wooded,pines,hole,self)
	var out := campus.masonry()
	for s: Hall.Shell in halls:
		Hall.dress(s,out)
		_wide(node,s.light(),s.wide())
	for s: Shed.Frame in sheds: Shed.dress(s,out)
	if tracked: _paint(out)
	_dress(campus,node,out)
	var from := node.get_child_count()
	out.build(node,campus._finish)
	# All of it lies on blocks that cast their own shadows.
	for i in range(from,node.get_child_count()):
		if node.get_child(i) is GeometryInstance3D: node.get_child(i).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Garden.fringes(blocks,LEVEL,node)

const Garden := preload("res://sim/expedition/garden.gd")

## An area's own dressing.
func _dress(_campus: Campus, _node: Node3D, _out: RefCounted) -> void:
	pass

# A hall's one light is as wide as its rows of strips together.
static func _wide(node: Node3D, at: Vector3, wide: float) -> void:
	for light in node.get_children():
		if not light is AreaLight3D or not light.position.is_equal_approx(at): continue
		light.area_size.y = wide
		light.light_specular = .2

# The crossing's bars and the edges of the street and of each bay.
func _paint(out: RefCounted) -> void:
	var y := LEVEL+.006
	var strip := func(x: Vector2, z: Vector2, mat: String) -> void:
		out.batch(mat).quad(Vector3(x.x,y,z.x),Vector3(x.y,y,z.x),Vector3(x.y,y,z.y),Vector3(x.x,y,z.y),Vector3.UP)
	for i in 7: strip.call(Vector2(STREET-3.6+1.08*i,STREET-3.06+1.08*i),CROSSING,"court_line")
	for x: float in [STREET-4.9,STREET+4.1]: strip.call(Vector2(x,x+.8),CROSSING,"court_blister")
	for bay in bays:
		if bay.id!="bay": continue
		var at: Vector3 = bay.at
		strip.call(Vector2(at.x-2.5,at.x+2.5),Vector2(at.z-1.49,at.z-1.41),"court_line")
