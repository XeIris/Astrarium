extends RefCounted

# A maglev station, the same at every area: a platform hall under a ribbed vault, its glass
# front toward the area. In a Plot whose origin is the docked car, u runs along the track
# and w across the platform, from the car's doors to the street.

const Plot := preload("res://sim/expedition/plot.gd")
const Masonry := preload("res://sim/expedition/masonry.gd")
const HALF := 46.
const EDGE := 1.86
const SCREEN := 2.14
const FRONT := 12.
const FAR := -3.4
const PORTAL := 3.067
const TALL := 3.5
## From arch to arch; the panes and mullions divide it in three.
const RIB := 92./15.
const BENCHES := [-31.,-19.,19.,31.]
## Where the vault's first purlin is, which is what the signs hang from (station_props.py).
const LANE := 5.996
## Its own finishes (Finishes) and models (assets/campus/props/).
const FINISHES := {
	"hall_floor": {"shader": "platform", "map": "terrazzo",
		"tile": .8, "depth": 1.1, "tint": "a8a39a", "gloss": .29, "vary": .035, "drift": .04, "border": "57534f", "brass": "b9a988"},
	"hall_edge": {"map": "stone", "tint": "8f8c88", "gloss": .60, "slab": Vector2(.62,1.226), "joint": .003, "vary": .07, "grime": .10, "bond": 0., "fill": "3c3a37"},
	"hall_tactile": {"map": "hall_tactile", "tile": .4, "tint": "95876a", "gloss": .66, "grime": .10, "vary": 0.},
	"hall_guide": {"map": "hall_guide", "tile": .4, "tint": "6d6a66", "gloss": .62, "grime": .08, "vary": 0.},
	"hall_mat": {"map": "hall_mat", "tile": .3, "tint": "616366", "gloss": .90, "vary": 0., "depth": 1.},
	"hall_tread": {"map": "hall_mat", "tile": .16, "tint": "6f7376", "gloss": .80, "vary": 0., "depth": 1.},
	"hall_grate": {"map": "hall_grate", "tile": .4, "tint": "5c6063", "gloss": .42, "vary": 0., "depth": 1.},
	"hall_form": {"shader": "weathered", "map": "hall_form", "tile": 2.4, "tint": "98948c", "gloss": .82, "drift": .08, "streak": .5},
	"hall_beam": {"shader": "weathered", "map": "concrete", "tile": 2.4, "tint": "a09d96", "gloss": .80, "relief": .8, "drift": .09, "streak": .7},
	"hall_pier": {"shader": "weathered", "map": "hall_form", "tile": 2.4, "tint": "a09d96", "gloss": .80, "drift": .09, "streak": .7, "tide": 1.},
	"hall_cast": {"map": "concrete", "tint": "aaa69e", "gloss": .72, "relief": .5, "drift": .07, "grime": .08, "vary": .07},
	"hall_ballast": {"map": "asphalt", "tile": 5., "tint": "77716a", "gloss": .92, "relief": 1.3},
	"hall_soil": {"map": "asphalt", "tile": 1.1, "tint": "2f2924", "gloss": .96, "relief": 1.6},
	"hall_frame": {"map": "paint", "tint": "c3c0b9", "gloss": .50, "bare": ["9a9890",.25], "vary": .03, "drift": .06},
	"hall_bar": {"map": "paint", "tint": "b4b5b2", "gloss": .44, "bare": ["cfd0ce",.3], "vary": .03},
	"hall_case": {"map": "paint", "tint": "383b41", "gloss": .46, "bare": ["6c737d",.4]},
	"hall_steel": {"map": "brushed", "tint": "9da1a3", "gloss": .42, "metal": 1., "depth": .45, "swing": .6, "drift": .05, "bare": ["d2d4d5",.4]},
	"hall_rail": {"map": "brushed", "tint": "8b8986", "gloss": .44, "metal": 1., "drift": .10, "depth": .4, "swing": .6},
	"hall_lam": {"map": "hall_lam", "tile": 1.28, "tint": "82705d", "gloss": .56, "spec": .4, "depth": 2.},
	"hall_lining": {"shader": "lining", "map": "hall_slat",
		"tile": .6, "depth": 1., "tint": "ccc8bf", "gloss": .50, "vary": .02, "drift": .03},
	"hall_pane": {"shader": "glazing", "dots": Vector2(1.02,1.52)},
	"hall_roof": {"shader": "glazing", "hold": .16, "tilt": .02},
	"hall_sedge": {"shader": "sedge"},
	"hall_void": {"light": Color(.004,.005,.008)},
	"hall_map": {"shader": "sign", "sheet": "hall_signs", "on": Vector4(-.4,.59,.8,1.3), "cut": Vector4(0.,0.,600.,976.)},
	"hall_next_launch": {"shader": "sign", "sheet": "hall_signs", "on": Vector4(-.95,2.8595,1.9,.401), "cut": Vector4(620.,0.,900.,190.), "glow": 1.3, "gloss": .12},
	"hall_next_academic": {"shader": "sign", "sheet": "hall_signs", "on": Vector4(-.95,2.8595,1.9,.401), "cut": Vector4(620.,200.,900.,190.), "glow": 1.3, "gloss": .12},
	"hall_ways": {"shader": "sign", "sheet": "hall_signs", "on": Vector4(-.75,2.7715,1.5,.497), "cut": Vector4(620.,400.,900.,298.), "glow": .6},
	"hall_clock": {"shader": "sign", "sheet": "hall_signs", "on": Vector4(-.29,2.83,.58,.58), "cut": Vector4(1540.,0.,400.,400.), "glow": .25},
	"hall_number_1": {"shader": "sign", "sheet": "hall_signs", "on": Vector4(-.86,2.36,1.72,.3), "cut": Vector4(620.,830.,516.,90.), "glow": .9},
	"hall_number_2": {"shader": "sign", "sheet": "hall_signs", "on": Vector4(-.86,2.36,1.72,.3), "cut": Vector4(620.,926.,516.,90.), "glow": .9},
	"hall_help": {"shader": "sign", "sheet": "hall_signs", "on": Vector4(-.088,1.07,.176,.4), "cut": Vector4(1820.,410.,176.,400.)},
	"hall_labels": {"shader": "sign", "sheet": "hall_signs", "on": Vector4(-.463,.78,.926,.11), "cut": Vector4(620.,710.,926.,110.)},
}
const PROPS: Array[String] = ["hall_rib","hall_bay","hall_verge","hall_planter","hall_sedge","hall_door_1","hall_door_2","hall_map","hall_help","hall_bins",
	"hall_next_launch","hall_next_academic","hall_ways","hall_clock","hall_girder","hall_girder_far","hall_pier","hall_bed","hall_mouth"]

static func lay(p: Plot) -> void:
	var u := Vector2(-HALF,HALF)
	# The slab, its terrazzo, and a course of granite at each edge.
	p.block(u,Vector2(-1.9,-.05),Vector2(EDGE+.02,FRONT+.28),"hall_form",false)
	p.block(u,Vector2(-.05,0.),Vector2(EDGE,2.42),"hall_edge",false)
	p.block(u,Vector2(-.05,0.),Vector2(2.42,FRONT-.1),"hall_floor",false)
	p.block(u,Vector2(-.05,0.),Vector2(FRONT-.1,FRONT+.3),"hall_edge",false)
	p.block(u,Vector2(-1.9,0.),Vector2(FAR,-EDGE),"hall_form",false)
	_far(p)
	_screen(p)
	_front(p)
	# The beams the arches stand on, and the vault.
	for i in 15:
		var a := -HALF+RIB*i
		p.block(Vector2(a+.006,a+RIB-.006),Vector2(TALL-.2,TALL+.1),Vector2(FAR,FAR+.46),"hall_frame",false)
		p.block(Vector2(a+.006,a+RIB-.006),Vector2(TALL,TALL+.42),Vector2(FRONT-.2,FRONT+.2),"hall_frame",false)
		p.put("hall_bay",a+.5*RIB,0.,0.,0,[])
	for i in 16: p.put("hall_rib",-HALF+RIB*i,0.,0.,0,[])
	for side: float in [-1.,1.]: p.put("hall_verge",side*(HALF+.14),0.,0.,0,[])
	for b: float in BENCHES:
		p.put("bench",b,0.,7.85,0,Finishes.BENCH)
		p.put("hall_planter",b,0.,FRONT-1.025,0,[AABB(Vector3(-2.3,0.,-.475),Vector3(4.6,.52,.95))])
		p.put("hall_sedge",b,0.,FRONT-1.025,0,[AABB(Vector3(-2.2,.46,-.41),Vector3(4.4,.44,.82))],false)
	# What a station needs, against the street's glass and overhead.
	p.put("hall_map",-5.1,0.,FRONT-.24,2,[AABB(Vector3(-.5,0.,-.06),Vector3(1.,2.,.12))])
	p.put("hall_help",5.1,0.,FRONT-.27,2,[AABB(Vector3(-.13,0.,-.09),Vector3(.26,1.53,.18))])
	for side: float in [-1.,1.]:
		p.put("hall_bins",side*13.3,0.,FRONT-.36,2,[AABB(Vector3(-.5,0.,-.21),Vector3(1.,1.,.42))])
		p.put("hall_ways",side*1.5*RIB,0.,LANE,2-int(side),[])
		p.put("hall_clock",side*3.*RIB,0.,LANE,1,[])
	p.put("hall_next_academic" if p.on.title=="Launch" else "hall_next_launch",0.,0.,LANE,0,[])
	p.floor_(Vector2(-HALF+.3,HALF-.3),Vector2(SCREEN,FRONT+.6))
	p.room(Vector2(-HALF,HALF),5.,Vector2(SCREEN,FRONT))
	for at: float in [-Carriage.DOOR,Carriage.DOOR]: p.floor_(Vector2(at-Carriage.WIDE,at+Carriage.WIDE),Vector2(Carriage.WALL-.1,SCREEN+.1))

# Beyond the track: a parapet, posts under the arches, and glass.
static func _far(p: Plot) -> void:
	var u := Vector2(-HALF,HALF)
	p.block(u,Vector2(0.,.90),Vector2(FAR+.02,FAR+.28),"hall_form")
	p.block(u,Vector2(.95,TALL-.2),Vector2(FAR+.13,FAR+.16),"",true,false)
	for i in 15:
		var a := -HALF+RIB*i
		p.block(Vector2(a+.003,a+RIB-.003),Vector2(.90,.95),Vector2(FAR,FAR+.3),"hall_cast")
		for k in 3: p.block(Vector2(a+RIB*k/3.+.02,a+RIB*(k+1)/3.-.02),Vector2(.95,TALL-.2),Vector2(FAR+.133,FAR+.157),"hall_pane",false,false)
	for i in 46:
		var wide := .06 if i%3==0 else .025
		p.block(Vector2(-HALF+RIB*i/3.-wide,-HALF+RIB*i/3.+wide),Vector2(.95,TALL-.2),Vector2(FAR+.145-wide*1.4,FAR+.145+wide*1.4),"hall_bar",false,false)

# The screen that keeps the platform from the track, open only at a docked train's doors.
static func _screen(p: Plot) -> void:
	for run: Vector2 in [Vector2(-HALF,-Carriage.DOOR-.86),Vector2(-Carriage.DOOR+.86,Carriage.DOOR-.86),Vector2(Carriage.DOOR+.86,HALF)]:
		p.block(run,Vector2(0.,2.3),Vector2(SCREEN-.04,SCREEN+.04),"",true,false)
		p.block(run,Vector2(0.,.09),Vector2(SCREEN-.04,SCREEN+.04),"hall_steel",false,false)
		p.block(run,Vector2(.09,.10),Vector2(SCREEN-.022,SCREEN+.022),"hall_case",false,false)
		var n := maxi(1,roundi((run.y-run.x)/2.3))
		for i in n+1:
			var at := run.x+(run.y-run.x)*i/n
			var end := i==0 or i==n
			var half := .045 if end and absf(at)<HALF-1. else .026
			p.block(Vector2(at-half,at+half) if not end else (Vector2(at-.03,at+half) if i==0 else Vector2(at-half,at+.03)),Vector2(0.,2.3),Vector2(SCREEN-.04,SCREEN+.04),"hall_bar" if not end else "hall_case",end,false)
			# A black gasket each side of the post.
			p.block(Vector2(at-half-.010,at+half+.010),Vector2(.09,2.3),Vector2(SCREEN-.019,SCREEN+.019),"hall_case",false,false)
			if i==n: continue
			var pane := Vector2(at,run.x+(run.y-run.x)*(i+1)/n)
			p.block(pane,Vector2(.09,2.3),Vector2(SCREEN-.011,SCREEN+.011),"hall_pane",false,false)
			# The cover of the machinery over it, in lengths that lift off.
			p.block(Vector2(pane.x+.003,pane.y-.003),Vector2(2.34,2.60),Vector2(SCREEN-.11,SCREEN+.11),"hall_bar",false,false)
		p.block(run,Vector2(2.28,2.34),Vector2(SCREEN-.05,SCREEN+.05),"hall_case",false,false)
	for side: float in [-1.,1.]:
		p.gate(side*Carriage.DOOR,SCREEN,.86,2.28)
		p.put("hall_door_1" if side<0. else "hall_door_2",side*Carriage.DOOR,0.,SCREEN,0,[])

# The glass front and its portal, and the ends of the platform.
static func _front(p: Plot) -> void:
	for side: float in [-1.,1.]:
		var run := Vector2(minf(side*PORTAL,side*HALF),maxf(side*PORTAL,side*HALF))
		p.block(run,Vector2(0.,.35),Vector2(FRONT-.12,FRONT+.12),"",true,false)
		p.block(run,Vector2(.35,TALL),Vector2(FRONT-.015,FRONT+.015),"",true,false)
		for i in 21:
			var a := side*(PORTAL+RIB/3.*i)
			var b := side*(PORTAL+RIB/3.*(i+1))
			var span := Vector2(minf(a,b),maxf(a,b))
			p.block(span+Vector2(.002,-.002),Vector2(0.,.29),Vector2(FRONT-.10,FRONT+.10),"hall_cast",false,false)
			p.block(span+Vector2(.002,-.002),Vector2(.29,.35),Vector2(FRONT-.12,FRONT+.12),"hall_cast",false,false)
			for y: Vector2 in [Vector2(.40,2.40),Vector2(2.46,TALL)]:
				p.block(span,y,Vector2(FRONT-.012,FRONT+.012),"hall_pane",false,false)
			for y: Vector2 in [Vector2(.35,.40),Vector2(2.40,2.46),Vector2(TALL-.05,TALL)]:
				p.block(span,y,Vector2(FRONT-.045,FRONT+.045),"hall_bar",false,false)
				p.block(span,y+Vector2(-.009,.009),Vector2(FRONT-.02,FRONT+.02),"hall_case",false,false)
			if i==20: continue
			var post := i%3==2
			p.block(Vector2(b-.06,b+.06) if post else Vector2(b-.025,b+.025),Vector2(.35,TALL),Vector2(FRONT-.13,FRONT+.09) if post else Vector2(FRONT-.085,FRONT+.05),"hall_frame" if post else "hall_bar",false,false)
			p.block(Vector2(b-.036,b+.036) if not post else Vector2(b-.07,b+.07),Vector2(.40,TALL),Vector2(FRONT-.02,FRONT+.02),"hall_case",false,false)
		p.block(Vector2(side*PORTAL-.14,side*PORTAL+.14),Vector2(0.,TALL),Vector2(FRONT-.2,FRONT+.2),"hall_frame",true)
		p.block(Vector2(side*PORTAL-.145,side*PORTAL+.145),Vector2(.02,.24),Vector2(FRONT-.205,FRONT+.205),"hall_steel",false,false)
		# The ends of the platform.
		var end := side*HALF
		p.block(Vector2(end-.02,end+.02),Vector2(0.,TALL),Vector2(SCREEN,FRONT),"",true,false)
		var bays := [SCREEN,5.4,8.7,FRONT]
		for i in 4:
			p.block(Vector2(end-.05,end+.05),Vector2(0.,TALL),Vector2(bays[i]-.05,bays[i]+.05),"hall_bar",i<3,false)
			if i==3: continue
			p.block(Vector2(end-.012,end+.012),Vector2(.09,TALL-.08),Vector2(bays[i]+.05,bays[i+1]-.05),"hall_pane",false,false)
			for y: Vector2 in [Vector2(0.,.09),Vector2(TALL-.08,TALL)]: p.block(Vector2(end-.04,end+.04),y,Vector2(bays[i]+.05,bays[i+1]-.05),"hall_bar",false,false)

## What the blocks leave out: what is let into the floor. Each is laid from its own corner, so that no
## blister or bar is cut.
static func dress(p: Plot, out: Masonry) -> void:
	_inlay(p,out,"hall_tactile",Vector2(-HALF+.2,HALF-.2),Vector2(2.42,2.82))
	_inlay(p,out,"hall_guide",Vector2(-.2,.2),Vector2(2.82,FRONT-1.9),true)
	_inlay(p,out,"hall_mat",Vector2(-2.4,2.4),Vector2(FRONT-1.8,FRONT-.3))
	for side: float in [-1.,1.]: _inlay(p,out,"hall_grate",Vector2(minf(side*3.4,side*(HALF-.2)),maxf(side*3.4,side*(HALF-.2))),Vector2(FRONT-.36,FRONT-.16))
	# The frames that hold the mat and the drain.
	for row: Array in [[Vector2(-2.42,2.42),Vector2(FRONT-1.82,FRONT-1.8)],[Vector2(-2.42,2.42),Vector2(FRONT-.3,FRONT-.28)],[Vector2(-2.42,-2.4),Vector2(FRONT-1.8,FRONT-.3)],[Vector2(2.4,2.42),Vector2(FRONT-1.8,FRONT-.3)],
			[Vector2(-HALF+.2,-3.4),Vector2(FRONT-.372,FRONT-.36)],[Vector2(3.4,HALF-.2),Vector2(FRONT-.372,FRONT-.36)]]:
		out.box(p.aabb(row[0],Vector2(-.01,.005),row[1]),"hall_steel",.002)

static func _inlay(p: Plot, out: Masonry, mat: String, u: Vector2, w: Vector2, across := false) -> void:
	var batch := out.batch(mat)
	var t := p.turn*(Vector3.BACK if across else Vector3.RIGHT)
	batch.start(t,p.at(u.x,0.,w.x))
	batch.shift = Vector2.ZERO
	var first := batch.points.size()
	for c: Vector2 in [Vector2(u.x,w.x),Vector2(u.y,w.x),Vector2(u.y,w.y),Vector2(u.x,w.y)]:
		batch.corner(p.at(c.x,.003,c.y),Vector3.UP,t,Vector2(c.y-w.x,c.x-u.x) if across else c-Vector2(u.x,w.x))
	batch.face(first,first+1,first+2,Vector3.UP)
	batch.face(first,first+2,first+3,Vector3.UP)
