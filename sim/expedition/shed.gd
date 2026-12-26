extends RefCounted

# A big hall: a steel frame in bays, clad above a concrete upstand, with a band of glass, doors as tall
# as what goes through them and a door for people beside. In a Plot whose origin is the middle of its front.

const Plot := preload("res://sim/expedition/plot.gd")
const Masonry := preload("res://sim/expedition/masonry.gd")
const THICK := .36

## What dress() needs to know of a shed that lay() made.
class Frame:
	var plot: Plot
	var half := 1.
	var deep := 1.
	var high := 10.
	## Metres between the frames across it.
	var bay := 8.
	## Openings in its front, its back and its ends: [middle, half, high, "gate" with doors that slide for her, or "open"], and true after
	## that where the band of glass goes on over it.
	var doors: Array = []
	var rear: Array = []
	var left: Array = []
	var right: Array = []
	## Bands of glass, [from, to] in height, on the front, the back and the ends.
	var band := Vector2(3.2,6.)
	var skin := "shed_skin"
	var floor := "shed_floor"
	## Its area lays and dresses it.
	var own := false
	## What the wall stands on, up to 1.2 m.
	var base := "court_base"
	## Without it the area makes its own roof, and what carries that.
	var roof := true
	## What its columns and trusses are made of.
	var frame := "shed_steel"

## `spec` overrides Frame's own values.
static func lay(p: Plot, half: float, deep: float, high: float, spec := {}) -> Frame:
	var f := Frame.new()
	f.plot = p
	f.half = half
	f.deep = deep
	f.high = high
	for key: String in spec: f.set(key,spec[key])
	p.block(Vector2(-half,half),Vector2(-.6,0.),Vector2(0.,deep),f.floor,false)
	if f.roof: p.block(Vector2(-half-.3,half+.3),Vector2(high,high+.5),Vector2(-.3,deep+.3),"shed_roof",false)
	_face(f,Vector2(-half,half),Vector2(0.,THICK),false,f.doors)
	_face(f,Vector2(-half,half),Vector2(deep-THICK,deep),false,f.rear)
	_face(f,Vector2(0.,deep),Vector2(-half,-half+THICK),true,f.left)
	_face(f,Vector2(0.,deep),Vector2(half-THICK,half),true,f.right)
	# The columns it all hangs from.
	for side: float in [-1.,1.]:
		for i in roundi(deep/f.bay)+1:
			var c := minf(f.bay*i,deep-.35)
			if (f.left if side<0. else f.right).any(func(h: Array) -> bool: return absf(c+.17-h[0])<h[1]+.3): continue
			p.block(Vector2(side*(half-.75)-.2,side*(half-.75)+.2),Vector2(0.,high),Vector2(c,c+.35),f.frame,true,false)
	p.floor_(Vector2(-half,half),Vector2(-.3,deep+.3))
	p.room(Vector2(-half,half),high,Vector2(0.,deep))
	return f

# One wall between its openings. `along` runs with u, or with w for an end; `thin` is its thickness.
static func _face(f: Frame, along: Vector2, thin: Vector2, end: bool, holes_: Array) -> void:
	var p := f.plot
	var put := func(a: Vector2, y: Vector2, t: Vector2, mat: String, solid := true, sight := true) -> void:
		if a.y-a.x<.04 or y.y-y.x<.02: return
		if end: p.block(t,y,a,mat,solid,sight)
		else: p.block(a,y,t,mat,solid,sight)
	var mid := .5*(thin.x+thin.y)
	var wall := func(a: Vector2) -> void:
		put.call(a,Vector2(0.,1.2),thin,f.base)
		put.call(a,Vector2(1.2,f.band.x),thin,f.skin)
		put.call(a,Vector2(f.band.x,f.band.y),Vector2(mid-.02,mid+.02),"glass",f.band.x<2.4,false)
		put.call(a,Vector2(f.band.y,f.high),thin,f.skin,false)
	var holes := holes_.duplicate()
	holes.sort_custom(func(a: Array, b: Array) -> bool: return a[0]<b[0])
	var from := along.x
	for hole: Array in holes:
		wall.call(Vector2(from,hole[0]-hole[1]))
		var over := Vector2(hole[0]-hole[1],hole[0]+hole[1])
		if hole.size()>4 and hole[4]:
			put.call(over,Vector2(hole[2],f.band.y),Vector2(mid-.02,mid+.02),"glass",false,false)
			put.call(over,Vector2(f.band.y,f.high),thin,f.skin,false)
		else: put.call(over,Vector2(hole[2],f.high),thin,f.skin)
		if hole[3]=="open":
			# A post at either side, from the floor to a head between them.
			var proud := Vector2(thin.x-.02,thin.y+.02)
			for side: float in [-1.,1.]:
				var at: float = hole[0]+side*hole[1]
				put.call(Vector2(minf(at,at-side*.085),maxf(at,at-side*.085)),Vector2(0.,hole[2]),proud,"court_frame",true,false)
			put.call(Vector2(hole[0]-hole[1]+.085,hole[0]+hole[1]-.085),Vector2(hole[2]-.10,hole[2]),proud,"court_frame",false,false)
		if hole[3]=="gate": p.gate(mid if end else hole[0],hole[0] if end else mid,hole[1],hole[2],end)
		from = hole[0]+hole[1]
	wall.call(Vector2(from,along.y))

## What cannot be walked into: trusses, purlins, the mullions of the glass, and a hood over each door.
static func dress(f: Frame, out: Masonry) -> void:
	if f.own: return
	var p := f.plot
	var deep := minf(2.6,f.half*.12)
	for i in (roundi(f.deep/f.bay)+1 if f.roof else 0):
		var w := minf(f.bay*i,f.deep-.35)+.17
		var y := f.high-.25
		for level: float in [y,y-deep]: out.box(p.aabb(Vector2(-f.half+.6,f.half-.6),Vector2(level-.12,level+.12),Vector2(w-.12,w+.12)),f.frame,0.)
		var n := maxi(4,roundi(2.*f.half/(deep*1.6)))
		for k in n:
			var a := lerpf(-f.half+.7,f.half-.7,float(k)/n)
			var b := lerpf(-f.half+.7,f.half-.7,float(k+1)/n)
			out.rod(p.at(a,y if k%2 else y-deep,w),p.at(b,y-deep if k%2 else y,w),.07,f.frame,-1.,6)
	for row: Array in [[f.doors,THICK*.5,false],[f.rear,f.deep-THICK*.5,false],[f.left,-f.half+THICK*.5,true],[f.right,f.half-THICK*.5,true]]:
		var end: bool = row[2]
		var bar := func(along: Vector2, y: Vector2, half: float) -> void:
			var thin := Vector2(row[1]-half,row[1]+half)
			out.box(p.aabb(thin if end else along,y,along if end else thin),"court_frame",0.)
		var from := 0. if end else -f.half
		for i in roundi((f.deep if end else 2.*f.half)/2.4)+1:
			var u := from+2.4*i
			# Over an opening there is only the glass above it to hold.
			var low := f.band.x
			for hole: Array in row[0]: if absf(u-hole[0])<hole[1]+.04: low = maxf(low,hole[2])
			if low<f.band.y-.05: bar.call(Vector2(u-.04,u+.04),Vector2(low,f.band.y),.09)
	for hole: Array in f.doors:
		if hole[3]=="gate": out.box(p.aabb(Vector2(hole[0]-hole[1]-.8,hole[0]+hole[1]+.8),Vector2(hole[2]+.25,hole[2]+.40),Vector2(-1.6,0.)),"court_flash",.01)
