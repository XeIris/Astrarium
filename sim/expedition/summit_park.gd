class_name SummitPark
extends District

# The observatory at 1,800 metres, at the top of the cable car: stone laid among the rocks and dwarf pines, the
# big telescope in its dome, a refuge with a fire, and a walk on stilts out to where the whole island comes into
# view. Its axes are Research's (Crescent.SIGHTS).

const Dress := preload("res://sim/expedition/research_dress.gd")
const Sight := preload("res://sim/expedition/research_sky.gd")

const OWN := {
	"pine_terrace": {"map": "stone", "tint": "8a857c", "gloss": .78, "slab": Vector2(1.3,.85), "joint": .014, "vary": .18, "lip": .005, "heave": .006, "grime": .16, "drift": .10, "fill": "35352a"},
	"pine_dry": {"map": "pine_rubble", "tint": "7f786d", "tile": 2., "gloss": .92, "spec": .3},
	"pine_split": {"map": "pine_shake", "tint": "6f6a63", "tile": 1.6, "gloss": .86, "drift": .12, "spec": .3},
	"pine_timber": {"map": "wood", "tint": "7f654b", "tile": 1.1, "gloss": .74, "vary": .10, "drift": .08},
	"pine_deal": {"map": "wood", "tint": "86684a", "tile": 1., "gloss": .74, "slab": Vector2(.18,2.1), "joint": .002, "vary": .13, "lip": .003, "heave": .006, "fill": "2a1f17", "spec": .3},
	"pine_card": {"shader": "print", "map": "pine_print", "gloss": .84, "spec": .4},
	"pine_fell": {"shader": "fell", "map": "green_rock"},
	"pine_shell": {"map": "paint", "tint": "d3d1ca", "gloss": .46, "vary": .05, "drift": .05, "grime": .08},
	"pine_inner": {"map": "paint", "tint": "4a4d50", "gloss": .8, "spec": .2},
}
const MODELS: Array[String] = ["pine_mount","pine_tube","pine_watch","pine_stove","pine_bar","pine_screen","pine_mast","pine_dial","pine_cairn","pine_boots","pine_coats","pine_chair","pine_table","pine_lamp","pine_logs",
	"pine_lantern","pine_fount","pine_dwarf","pine_stool"]
const FAR := [[AABB(Vector3(-103.,0.,193.),Vector3(26.,7.,26.)),"dome"],[AABB(Vector3(-100.,7.,196.),Vector3(20.,6.,20.)),"dome"],[AABB(Vector3(-95.,13.,201.),Vector3(10.,4.,10.)),"dome"],
	[AABB(Vector3(-77.,0.,252.),Vector3(30.,3.6,13.)),"pine_clad"],[AABB(Vector3(-68.,3.6,251.),Vector3(12.,3.,15.)),"shed_roof"]]
const TERRACE := Rect2(-112.,170.,80.,84.)
const DOME := Vector3(-90.,LEVEL,206.)
const ROUND := 13.
const WALL := 6.
## What is paved: the way in, round the dome, before the refuge, the ways between and a corner that looks north.
const STONE := [Rect2(-74.,201.,42.,22.),Rect2(-109.,187.,35.,38.),Rect2(-80.,236.,34.,16.),Rect2(-66.,223.,9.,13.),Rect2(-46.,223.,12.,31.),Rect2(-68.,173.,26.,11.),Rect2(-58.,184.,7.,17.)]
## The walk on stilts: out of the terrace's corner to where the shoulder of the mountain no longer hides the island.
const DECKS := [Rect2(-41.6,254.,3.2,38.),Rect2(-45.,292.,11.,9.),Rect2(-34.,294.4,42.,3.2),Rect2(8.,289.,13.,14.)]
const DIAL := Vector3(14.6,LEVEL,296.)
## Low walls of field stone, to lean on and to keep the wind off: from corner to corner.
const DRY := [Rect2(-68.,172.4,26.,.55),Rect2(-68.5,172.4,.5,11.),Rect2(-42.,172.4,.55,11.),Rect2(-80.,235.6,14.,.55),Rect2(-34.,226.,.55,26.),Rect2(-109.6,187.,.55,38.),Rect2(-73.6,186.6,15.6,.55),Rect2(-51.,200.4,19.,.55)]
const PIER := 2.4

var refuge: Plot
var _shell: Node3D
var _mount: Node3D
var _tube: Node3D

func _init() -> void:
	super("summit")
	pines = 0

func _arrive() -> void:
	tracked = false

func _lay() -> void:
	hard.append(TERRACE)
	for r: Rect2 in STONE: pave(r,"pine_terrace")
	Gondola.deck(self,Rect2(-36.,201.,22.6,21.),false,"pine_deck")
	Gondola.station(self,false)
	# What shows of the deck where the bay runs out through its edge.
	for z: Vector2 in [Vector2(201.,pit.position.y),Vector2(pit.end.y,222.)]: block(Vector2(-13.62,-13.42),Vector2(LEVEL-1.9,LEVEL-.02),z,"pine_dry",false,false)
	for r: Rect2 in DRY:
		var x := Vector2(r.position.x,r.end.x)
		var z := Vector2(r.position.y,r.end.y)
		block(x,Vector2(LEVEL-.4,LEVEL+.66),z,"pine_dry",true,false)
		block(x+Vector2(-.05,.05),Vector2(LEVEL+.66,LEVEL+.74),z+Vector2(-.05,.05),"green_granite",true,false)
	_dome()
	_refuge()
	_lookout()
	_weather()
	spots.append({"id": "cable", "at": Vector3(-33.4,LEVEL,209.), "yaw": PI*.5, "say": "Ride down to Research"})
	spots.append({"id": "scope", "at": DOME+Vector3(4.6,0.,0.), "yaw": -PI*.5, "say": "Look through the telescope"})
	# When the cabin goes down again.
	block(Vector2(-37.1,-36.94),Vector2(LEVEL,LEVEL+2.35),Vector2(216.7,218.9),"works_dark",true,false)
	screen("descent",Transform3D(Basis(Vector3.UP,-PI*.5),Vector3(-37.115,LEVEL+1.72,217.8)),Vector2(2.,.94),800)
	for row: Array in [[Vector3(-40.,LEVEL,203.),0],[Vector3(-62.,LEVEL,202.),0],[Vector3(-47.,LEVEL,174.),0],[Vector3(-55.,LEVEL,174.),0],[Vector3(-63.,LEVEL,174.),0],[Vector3(-35.2,LEVEL,232.),3],[Vector3(-35.2,LEVEL,240.),3],[Vector3(-74.,LEVEL,237.2),0],[Vector3(-105.8,LEVEL,221.),1]]:
		put("bench",quarter(row[0],row[1]),Finishes.BENCH)
	for p: Vector2 in [Vector2(-42.,201.8),Vector2(-60.,222.4),Vector2(-73.,201.6),Vector2(-66.6,236.6),Vector2(-46.6,250.),Vector2(-58.6,183.),Vector2(-42.4,254.6)]: lamp_post(p.x,p.y)
	put("court_bin",quarter(Vector3(-44.6,LEVEL,202.),0),Dress.SOLID.court_bin,false)
	put("pine_fount",quarter(Vector3(-70.4,LEVEL,221.8),2),Dress.SOLID.pine_fount,false)
	put("court_scope",quarter(Vector3(-52.,LEVEL,173.6),2),Dress.SOLID.court_scope,false)
	Dress.lay(self,"pine_cairn",Vector3(-49.,LEVEL,192.),.4,1.2)
	Dress.lay(self,"pine_cairn",Vector3(-104.,LEVEL,234.),2.,1.)
	Dress.lay(self,"pine_cairn",Vector3(-26.,LEVEL,248.),1.1,1.1)
	for row: Array in [["boulder_a",Vector2(-64.,192.),2.2,.4],["boulder_b",Vector2(-67.4,194.4),1.7,2.],["boulder_c",Vector2(-61.6,190.),1.6,0.],["boulder_b",Vector2(-45.6,190.),1.8,1.],["boulder_a",Vector2(-51.4,230.),2.,2.4],["boulder_c",Vector2(-54.,228.),1.7,.6],["boulder_b",Vector2(-74.,230.),2.1,.2],["boulder_a",Vector2(-86.,234.),1.6,1.4],
		["boulder_a",Vector2(-92.,176.),2.3,.9],["boulder_b",Vector2(-84.,179.),1.6,2.7],["boulder_c",Vector2(-98.,180.),1.8,1.9]]:
		Dress.lay(self,row[0],Vector3(row[1].x,LEVEL-.05,row[1].y),row[3],row[2])

func paved(p: Vector2) -> bool:
	return over(p) or super(p)

## Whether p is on the walk on stilts.
func over(p: Vector2) -> bool:
	for r: Rect2 in DECKS: if r.has_point(p): return true
	return false

## The mountain comes up close to the stone. What is far under the walk stays there. The cable car's bay runs on out of
## the deck as a cutting, to where the hill has fallen away under the rope.
func land(p: Vector2) -> float:
	var y := _mountain(p)
	if p.x<pit.end.x: return y
	return minf(y,lerpf(LEVEL-Gondola.DEEP-.12,y,smoothstep(.4,6.5,maxf(pit.position.y-p.y,p.y-pit.end.y))))

func _mountain(p: Vector2) -> float:
	var out := out_of(p)
	var y := lerpf(LEVEL-.016,relief(p),smoothstep(1.5,16.,out)) if out<16. else relief(p)
	var rim := _rim(p)
	return lerpf(natural(p)+.06-.6*(1.-smoothstep(0.,8.,rim)),y,smoothstep(12.,90.,rim)) if rim<90. else y

## Nobody steps up on to the walk from the slope under it.
func limit(p: Vector3, from: Vector3) -> Vector3:
	var to := super(p,from)
	if over(Vector2(to.x,to.z))!=over(Vector2(from.x,from.z)) and absf(height(to.x,to.z)-height(from.x,from.z))>.4: return from
	return to

# The drum, whose solid is upright lengths round a circle, with a door on the terrace's side.
func _dome() -> void:
	const N := 36
	for i in N:
		var a := TAU*(i+.5)/N
		if absf(angle_difference(a,0.))<.16: continue
		var c := DOME+Vector3(cos(a),0.,sin(a))*ROUND
		block(Vector2(c.x-1.0,c.x+1.0),Vector2(LEVEL,LEVEL+WALL),Vector2(c.z-1.0,c.z+1.0),"",true)
	gates.append(Gate.new(DOME+Vector3(ROUND-.2,0.,0.),1.3,true,2.6))
	for s: float in [-1.,1.]: block(Vector2(DOME.x+ROUND-1.,DOME.x+ROUND+1.),Vector2(LEVEL,LEVEL+3.1),Vector2(DOME.z+minf(s*1.3,s*2.5),DOME.z+maxf(s*1.3,s*2.5)),"pine_dry")
	block(Vector2(DOME.x+ROUND-1.,DOME.x+ROUND+1.),Vector2(LEVEL+2.6,LEVEL+3.1),Vector2(DOME.z-1.3,DOME.z+1.3),"green_granite",false)
	block(Vector2(DOME.x+ROUND-1.2,DOME.x+ROUND+2.2),Vector2(LEVEL+3.1,LEVEL+3.24),Vector2(DOME.z-2.9,DOME.z+2.9),"room_zinc",false)
	block(Vector2(DOME.x-1.9,DOME.x+1.9),Vector2(LEVEL,LEVEL+PIER-.12),Vector2(DOME.z-1.9,DOME.z+1.9),"court_wall")
	block(Vector2(DOME.x-2.,DOME.x+2.),Vector2(LEVEL+PIER-.12,LEVEL+PIER),Vector2(DOME.z-2.,DOME.z+2.),"court_steel",false)
	rooms.append(AABB(DOME+Vector3(-ROUND+1.,-.2,-ROUND+1.),Vector3(2.*ROUND-2.,12.,2.*ROUND-2.)))
	var p := Plot.new(self,DOME,0)
	# A stair to the mirror's end, for who has the key to the chain across its foot.
	for k in 9: p.block(Vector2(-1.9,-1.),Vector2(.24*k+.18,.24*k+.22),Vector2(1.9+.27*(8-k),2.17+.27*(8-k)),"court_grating",false,false)
	for u: float in [-1.93,-.97]:
		p.block(Vector2(u-.02,u+.02),Vector2(3.22,3.26),Vector2(1.7,2.),"room_accent",false,false)
		p.block(Vector2(u-.02,u+.02),Vector2(0.,1.),Vector2(4.42,4.46),"room_accent",false,false)
	p.block(Vector2(-1.95,-.95),Vector2(0.,2.2),Vector2(1.9,4.46),"",true,false)
	# The desk, before a wall of its own that keeps its light off the telescope.
	p.block(Vector2(1.6,8.),Vector2(0.,3.),Vector2(-8.9,-8.7),"room_soffit")
	screen("tonight",Transform3D(Basis.IDENTITY,DOME+Vector3(4.8,1.94,-8.685)),Vector2(4.,2.),1200,.8)
	for u: float in [3.6,5.6]:
		Dress.stand(p,"ctrl_console",u,-6.7,2)
		Dress.stand(p,"ctrl_chair",u,-5.5,2)
	Dress.stand(p,"pine_lamp",7.4,-7.9,0,1.05)
	p.block(Vector2(6.8,7.9),Vector2(0.,1.05),Vector2(-8.6,-7.4),"room_oak")
	# What an observer sits on, warm things to put on, somewhere to wait for a gap in the cloud.
	Dress.stand(p,"pine_watch",-4.6,3.4,2)
	Dress.stand(p,"pine_watch",3.2,4.4,2)
	Dress.stand(p,"pine_table",-6.2,-6.4,0)
	for u: float in [-6.7,-5.7]: Dress.stand(p,"pine_chair",u,-5.6,2)
	Dress.stand(p,"pine_lamp",-6.8,-6.4,0,.75)
	Dress.stand(p,"room_cabinet",0.,-11.4,0)
	Dress.stand(p,"room_cabinet",-2.,-11.4,0)
	for u: float in [-2.4,2.4]: p.put("bench",u,0.,10.4,2,Finishes.BENCH)
	Dress.stand(p,"room_locker",0.,11.4,2)
	Dress.stand(p,"court_ext",11.2,3.2,3)
	Dress.stand(p,"court_exit",11.7,0.,3,3.)
	# A rail round the pier, open toward the door.
	for a: Array in [[Vector2(-3.6,-3.6),Vector2(3.6,-3.6)],[Vector2(-3.6,-3.6),Vector2(-3.6,1.8)],[Vector2(3.6,-3.6),Vector2(3.6,-1.4)]]:
		rail(Vector2(DOME.x,DOME.z)+a[0],Vector2(DOME.x,DOME.z)+a[1],LEVEL)
	lamps.append({"at": DOME+Vector3(4.8,4.9,-5.6), "reach": 8., "power": 1.3})
	lamps.append({"at": DOME+Vector3(5.,3.4,6.), "reach": 11., "power": 1.5})

func _refuge() -> void:
	refuge = Plot.new(self,Vector3(-62.,LEVEL,252.),0)
	var p := refuge
	var hall := Hall.lay(p,15.,13.,3.4,0.,[4.,9.],["left","right","back"],1.)
	hall.field = "pine_deal"
	halls.append(hall)
	shelters.append(AABB(p.at(-16.,-.3,-2.),Vector3(32.,3.6,16.)))
	# Boards under the ceiling, open where its lights are, and beams across.
	for w: Vector2 in [Vector2(.22,3.91),Vector2(4.09,8.91),Vector2(9.09,12.8)]: p.block(Vector2(-14.8,14.8),Vector2(3.186,3.199),w,"room_soffit",false,false)
	for k in 7: p.block(Vector2(-11.33+3.75*k,-11.17+3.75*k),Vector2(2.95,3.186),Vector2(.22,12.8),"pine_timber",false)
	# The fire, with the best seats round it, and wood for a week.
	p.block(Vector2(-4.8,-1.8),Vector2(-.1,.010),Vector2(3.4,9.4),"room_rug",false,false)
	Dress.stand(p,"pine_stove",-5.6,6.4,1)
	for w: float in [5.2,7.6]: p.put("bench",-2.3,0.,w,3,Finishes.BENCH)
	p.put("bench",-4.,0.,9.2,2,Finishes.BENCH)
	for w: float in [4.4,8.4]: Dress.stand(p,"pine_logs",-7.2,w,1)
	Dress.stand(p,"pine_boots",-4.6,1.2,0)
	lamps.append({"at": p.at(-4.3,.8,6.4), "reach": 5.5, "power": 1.1})
	# Soup.
	Dress.stand(p,"pine_bar",10.6,4.6,2)
	for k in 4: Dress.stand(p,"pine_stool",9.2+.95*k,3.7,0)
	p.block(Vector2(8.,14.),Vector2(0.,2.2),Vector2(6.6,6.7),"room_soffit")
	Dress.stand(p,"pine_coats",10.6,6.72,0)
	Dress.stand(p,"pine_lantern",9.2,4.8,0,2.5)
	Dress.stand(p,"pine_lantern",12.,4.8,0,2.5)
	# Long tables, that strangers share: by the glass, down the middle, and beyond the fire.
	for row: Array in [[Vector2(3.1,10.4),0],[Vector2(7.8,10.4),0],[Vector2(12.3,10.4),0],[Vector2(3.4,5.),1],[Vector2(6.4,5.),1],[Vector2(-12.,3.),0],[Vector2(-12.,6.4),0],[Vector2(-12.,9.8),0]]:
		var c: Vector2 = row[0]
		var along := Vector2(1.,0.) if row[1]==0 else Vector2(0.,1.)
		var off := Vector2(0.,1.) if row[1]==0 else Vector2(1.,0.)
		for s: float in [-1.,1.]:
			var t := c+along*s*1.01
			Dress.stand(p,"pine_table",t.x,t.y,row[1])
			for k: float in [-.5,.5]:
				if absf(fposmod(t.x*7.3+t.y*3.1+k*s*5.,1.)-.5)>.40: continue
				var q := t+along*k-off*.70
				Dress.stand(p,"pine_chair",q.x,q.y,row[1])
				q = t+along*(k+.05)+off*.74
				Dress.stand(p,"pine_chair",q.x,q.y,row[1]+2)
	for u: float in [-8.6,-4.6,0.]: p.put("bench",u,0.,11.9,0,Finishes.BENCH)
	for q: Vector2 in [Vector2(14.2,12.),Vector2(-14.2,12.),Vector2(-14.2,1.)]: Dress.stand(p,"room_plant",q.x,q.y,0)
	Dress.stand(p,"court_ext",13.9,6.72,0)
	Dress.stand(p,"court_exit",0.,.34,0,2.96)
	# Maps, and what the day will do, by the door.
	p.block(Vector2(2.2,5.6),Vector2(0.,2.4),Vector2(1.9,2.02),"room_soffit")
	screen("weather",p.frame()*Transform3D(Basis(Vector3.UP,PI),Vector3(3.1,1.62,1.885)),Vector2(1.5,.75),640)
	Dress.stand(p,"pine_lantern",2.8,-1.2,0,2.7)
	Dress.stand(p,"pine_lantern",-2.8,-1.2,0,2.7)

# Out over the slope on posts, and round at the end: the table that says what is what, glasses to look through, seats.
func _lookout() -> void:
	for x: float in [-38.,-36.6]: block(Vector2(x-.05,x+.05),Vector2(LEVEL,LEVEL+2.),Vector2(253.3,253.4),"pine_timber")
	for r: Rect2 in DECKS:
		block(Vector2(r.position.x,r.end.x),Vector2(LEVEL-.16,LEVEL),Vector2(r.position.y,r.end.y),"pine_deck",false,false)
		floors.append(r)
	var a := DECKS[0] as Rect2
	var b := DECKS[1] as Rect2
	var c := DECKS[2] as Rect2
	var d := DECKS[3] as Rect2
	for line: Array in [[a.position,Vector2(a.position.x,b.position.y)],[Vector2(a.end.x,a.position.y),Vector2(a.end.x,b.position.y)],
		[b.position,Vector2(a.position.x,b.position.y)],[Vector2(a.end.x,b.position.y),Vector2(b.end.x,b.position.y)],[b.position,Vector2(b.position.x,b.end.y)],[Vector2(b.position.x,b.end.y),b.end],[Vector2(b.end.x,b.position.y),Vector2(b.end.x,c.position.y)],[Vector2(b.end.x,c.end.y),b.end],
		[c.position,Vector2(c.end.x,c.position.y)],[Vector2(c.position.x,c.end.y),c.end],
		[d.position,Vector2(d.position.x,c.position.y)],[Vector2(d.position.x,c.end.y),Vector2(d.position.x,d.end.y)],[d.position,Vector2(d.end.x,d.position.y)],[Vector2(d.position.x,d.end.y),d.end],[Vector2(d.end.x,d.position.y),d.end]]:
		rail(line[0],line[1],LEVEL)
	put("pine_dial",quarter(DIAL,0),Dress.SOLID.pine_dial,false)
	for z: float in [291.6,300.4]: put("court_scope",quarter(Vector3(20.2,LEVEL,z),1),Dress.SOLID.court_scope,false)
	put("court_scope",quarter(Vector3(-39.6,LEVEL,300.2),0),Dress.SOLID.court_scope,false)
	put("bench",quarter(Vector3(10.6,LEVEL,301.8),2),Finishes.BENCH)
	put("bench",quarter(Vector3(10.6,LEVEL,290.2),0),Finishes.BENCH)
	put("bench",quarter(Vector3(17.6,LEVEL,293.),1),Finishes.BENCH)
	put("bench",quarter(Vector3(17.6,LEVEL,299.),1),Finishes.BENCH)
	put("bench",quarter(Vector3(-43.8,LEVEL,296.),1),Finishes.BENCH)

func _weather() -> void:
	put("pine_mast",quarter(Vector3(-99.,LEVEL,244.),0),Dress.SOLID.pine_mast,false)
	put("pine_screen",quarter(Vector3(-93.,LEVEL,243.),2),Dress.SOLID.pine_screen,false)
	# A fence of posts and rails keeps coats and elbows off the instruments.
	for z: float in [240.6,246.]:
		for k in 4: block(Vector2(-95.25+1.4*k,-95.15+1.4*k),Vector2(LEVEL-.3,LEVEL+1.),Vector2(z-.05,z+.05),"pine_timber")
		for y: float in [.36,.80]: block(Vector2(-95.4,-90.8),Vector2(LEVEL+y,LEVEL+y+.09),Vector2(z-.02,z+.02),"pine_timber",true,false)

func _dress(campus: Campus, node: Node3D, out: RefCounted) -> void:
	_ground(campus,node)
	Gondola.hall(out,false)
	campus.bullwheel(node,false)
	_drum(out)
	for u: float in [-1.93,-.97]:
		var q := func(y: float, w: float) -> Vector3: return DOME+Vector3(u,y,w)
		Dress.plank(out,q.call(.02,4.36),q.call(2.3,1.86),.04,.20,"court_steel")
		out.tube(PackedVector3Array([q.call(.0,4.44),q.call(1.,4.44),q.call(3.24,1.98),q.call(3.24,1.3),q.call(PIER,1.3)]),.02,"room_accent",6)
	out.tube(PackedVector3Array([DOME+Vector3(-1.93,.86,4.45),DOME+Vector3(-1.45,.74,4.45),DOME+Vector3(-.97,.86,4.45)]),.012,"room_accent",5)
	_turning_shell(campus,node)
	_stilts(out)
	_rose(node,out)
	var p := refuge
	Dress.gables(out,p,15.,13.,3.74,1,3.6,"pine_split","pine_clad","pine_timber","room_soffit")
	Dress.plate(node,out,p.frame()*Transform3D(Basis(Vector3.UP,PI),Vector3(0.,4.3,-1.98)),"The refuge","Soup till the last cabin",2.2)
	Dress.plate(node,out,Transform3D(Basis(Vector3.UP,PI*.5),DOME+Vector3(ROUND+1.02,2.86,0.)),"Observatory","",1.9)
	Dress.plate(node,out,Transform3D(Basis(Vector3.UP,PI),Vector3(-37.3,LEVEL+1.72,253.285)),"The lookout","100 m, level all the way",1.7)
	out.rod(p.at(-5.6-.12,3.2,6.4),p.at(-5.6-.12,8.2,6.4),.13,"room_dark",-1.,14)
	out.rod(p.at(-5.6-.12,8.25,6.4),p.at(-5.6-.12,8.4,6.4),.26,"room_dark",.05,14)
	# The map everyone leans over, on the table by the wood.
	Dress.picture(out,"pine_card",p.frame()*Transform3D(Basis(Vector3.RIGHT,-PI*.5).rotated(Vector3.UP,.12),Vector3(-11.1,.756,6.42)),Rect2(1240.,912.,800.,640.),.8)
	Dress.picture(out,"pine_card",p.frame()*Transform3D(Basis(Vector3.UP,PI),Vector3(4.8,1.62,1.885)),Rect2(1780.,1564.,260.,360.),.52)
	for light in node.get_children(): if light is Light3D: light.light_specular = .1
	Dress.thrift(self,campus,node,{"pine_chair": [45.,false], "pine_table": [60.,false], "pine_stove": [50.,false], "pine_bar": [50.,false], "pine_boots": [40.,false], "pine_coats": [40.,false], "pine_logs": [50.,false], "pine_stool": [40.,false], "pine_lamp": [34.,false],
		"pine_watch": [45.,false], "room_cabinet": [40.,false], "room_locker": [45.,false], "ctrl_console": [45.,false], "ctrl_chair": [45.,false], "room_plant": [40.,false], "court_ext": [30.,false], "court_exit": [30.,false], "pine_lantern": [70.,false], "room_bay": [110.,false], "room_post": [110.,false]})

# The mountain's own ground in place of the island's meadow, and what holds on in it.
func _ground(campus: Campus, node: Node3D) -> void:
	var mat: ShaderMaterial = campus._finish("pine_fell")
	for key: String in ["sward","sward_weave","shingle"]: mat.set_shader_parameter(key,campus.finishes.land.get_shader_parameter(key))
	(node.find_child("Turf",false,false) as MeshInstance3D).material_override = mat
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var grass: Array[Transform3D] = []
	var dwarf: Array[Transform3D] = []
	var stone: Array[Transform3D] = []
	for k in 2600:
		var p := Vector2(rng.randf_range(-150.,60.),rng.randf_range(130.,330.))
		if STONE.any(func(r: Rect2) -> bool: return r.grow(.5).has_point(p)) or over(p) or Rect2(-37.,201.,25.,22.).has_point(p) or Rect2(-78.,250.,32.,16.).has_point(p): continue
		var y := field.at(p)
		var drift := noise.get_noise_2d(p.x*7.,p.y*7.)
		var big := rng.randf_range(.5,1.)
		var to := Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*big),Vector3(p.x,y-.03,p.y))
		if drift>.05: grass.append(to.scaled_local(Vector3.ONE*.8))
		elif drift<-.16 and rng.randf()<.42: dwarf.append(to.scaled_local(Vector3(1.1,.8,1.1)))
		elif rng.randf()<.22: stone.append(to.scaled_local(Vector3.ONE*lerpf(.2,1.5,rng.randf()**3.)))
	Garden.strew(campus.models.court_grass,grass,"Grass",node,24.,60.)
	Garden.strew(campus.models.pine_dwarf,dwarf,"Dwarf",node,40.,0.,null,true)
	Garden.strew(campus.models.boulder_b,stone,"Stone",node,40.,160.)

# The drum's round wall inside and out, on a foot of field stone, with the rail its dome runs on.
func _drum(out: RefCounted) -> void:
	const N := 48
	var ring := func(r: float, y: Vector2, face: float, mat: String, gap: bool) -> void:
		var batch: RefCounted = out.batch(mat)
		for i in N:
			var a := TAU*i/N
			var b := TAU*(i+1)/N
			if gap and absf(angle_difference(.5*(a+b),0.))<.17: continue
			var p := Vector3(cos(a),0.,sin(a))
			var q := Vector3(cos(b),0.,sin(b))
			var first: int = batch.points.size()
			batch.start(Vector3.RIGHT,DOME)
			batch.shift = Vector2.ZERO
			for k: Array in [[p,y.x,i],[q,y.x,i+1],[q,y.y,i+1],[p,y.y,i]]:
				batch.corner(DOME+k[0]*r+Vector3.UP*k[1],k[0]*face,Vector3(-k[0].z,0.,k[0].x)*-face,Vector2(-face*k[2]*TAU*r/N,-k[1]))
			batch.face(first,first+1,first+2,(p+q)*face)
			batch.face(first,first+2,first+3,(p+q)*face)
	var level := func(r: Vector2, y: float, mat: String) -> void:
		for i in N:
			var p := Vector3(cos(TAU*i/N),0.,sin(TAU*i/N))
			var q := Vector3(cos(TAU*(i+1)/N),0.,sin(TAU*(i+1)/N))
			out.batch(mat).quad(DOME+p*r.x+Vector3.UP*y,DOME+q*r.x+Vector3.UP*y,DOME+q*r.y+Vector3.UP*y,DOME+p*r.y+Vector3.UP*y,Vector3.UP)
	ring.call(ROUND+.62,Vector2(-.2,2.2),1.,"pine_dry",true)
	level.call(Vector2(ROUND+.3,ROUND+.70),2.2,"green_granite")
	ring.call(ROUND+.70,Vector2(2.08,2.2),1.,"green_granite",true)
	ring.call(ROUND+.42,Vector2(2.2,WALL),1.,"pine_shell",false)
	ring.call(ROUND-.72,Vector2(0.,2.9),-1.,"room_soffit",true)
	ring.call(ROUND-.70,Vector2(2.9,WALL),-1.,"pine_inner",false)
	level.call(Vector2(ROUND-.72,ROUND+.56),WALL,"shed_steel")
	ring.call(ROUND+.56,Vector2(WALL-.35,WALL),1.,"shed_steel",false)
	ring.call(ROUND-.72,Vector2(WALL-.35,WALL),-1.,"shed_steel",false)
	# Windows of a hand's width between buttresses.
	for i in 12:
		var a := TAU*(i+.5)/12.
		var way := Vector3(cos(a),0.,sin(a))
		Dress.plank(out,DOME+way*(ROUND+.52)+Vector3.UP*2.2,DOME+way*(ROUND+.52)+Vector3.UP*(WALL-.35),.34,.34,"pine_shell")
	# The floor is in two rings of boards round the pier.
	for r: Vector2 in [Vector2(0.,ROUND-.7)]:
		for i in N:
			var p := Vector3(cos(TAU*i/N),0.,sin(TAU*i/N))
			var q := Vector3(cos(TAU*(i+1)/N),0.,sin(TAU*(i+1)/N))
			var b: RefCounted = out.batch("pine_deal")
			b.start(Vector3.RIGHT,DOME)
			b.shift = Vector2.ZERO
			b.tri(DOME+Vector3.UP*.004,DOME+p*r.y+Vector3.UP*.004,DOME+q*r.y+Vector3.UP*.004,Vector3.UP)
	level.call(Vector2(4.9,5.),.008,"brass")
	level.call(Vector2(9.4,9.5),.008,"brass")

# The dome turns with its slit toward what the telescope is on. Its own +z is where the slit opens.
func _turning_shell(campus: Campus, node: Node3D) -> void:
	const N := 60
	const RINGS := 11
	const SLIT := 1.9
	var r := ROUND+.30
	var out := campus.masonry()
	for j in RINGS:
		var p0 := PI*.5*j/RINGS
		var p1 := PI*.5*(j+1)/RINGS
		for i in N:
			var a := TAU*i/N
			var b := TAU*(i+1)/N
			var mid := Vector3(sin(.5*(a+b))*cos(.5*(p0+p1)),sin(.5*(p0+p1)),cos(.5*(a+b))*cos(.5*(p0+p1)))
			if absf(mid.x)*r<SLIT and mid.z>-.12: continue
			for face: float in [1.,-1.]:
				var ps: Array[Vector3] = []
				var ns: Array[Vector3] = []
				for k: Array in [[a,p0],[b,p0],[b,p1],[a,p1]]:
					var way := Vector3(sin(k[0])*cos(k[1]),sin(k[1]),cos(k[0])*cos(k[1]))
					ps.append(way*(r+.14*face))
					ns.append(way*face)
				out.batch("pine_shell" if face>0. else "pine_inner").patch(ps,ns)
	# Ribs, the arches either side of the slit, and the two shutters drawn back over the shell.
	for i in 12:
		var a := TAU*(i+.5)/12.
		var line := PackedVector3Array()
		for k in 9: line.append(Vector3(sin(a)*cos(PI*.5*k/9.),sin(PI*.5*k/9.),cos(a)*cos(PI*.5*k/9.))*(r-.18))
		out.tube(line,.07,"shed_steel",6)
	for s: float in [-1.,1.]:
		var arch := PackedVector3Array()
		for k in 18:
			var a := PI*.545*k/17.
			arch.append(Vector3(s*(SLIT+.05)/r,0.,0.)*(r+.1)+Vector3(0.,sin(a),cos(a))*sqrt(r*r-SLIT*SLIT)*1.012)
		out.tube(arch,.20,"pine_shell",8)
		for k in 14:
			var a0 := PI*.53*k/14.
			var a1 := PI*.53*(k+1)/14.
			var ps: Array[Vector3] = []
			var ns: Array[Vector3] = []
			for c: Array in [[SLIT+.25,a0],[SLIT+2.35,a0],[SLIT+2.35,a1],[SLIT+.25,a1]]:
				var flat := sqrt((r+.42)*(r+.42)-c[0]*c[0])
				var q := Vector3(s*c[0],sin(c[1])*flat,cos(c[1])*flat)
				ps.append(q)
				ns.append(q.normalized())
			out.batch("pine_shell").patch(ps,ns)
			var edge: Array[Vector3] = [ps[1],ps[2],ps[2]*.975,ps[1]*.975]
			out.batch("shed_steel").start(Vector3.UP,ps[1])
			out.batch("shed_steel").quad(edge[0],edge[1],edge[2],edge[3],Vector3(s,0.,0.))
	var skirt := PackedVector3Array()
	for k in 61: skirt.append(Vector3(cos(TAU*k/60.)*(r+.2),.10,sin(TAU*k/60.)*(r+.2)))
	out.tube(skirt,.16,"shed_steel",6)
	_shell = Node3D.new()
	_shell.name = "Shell"
	_shell.position = DOME+Vector3.UP*WALL
	out.build(_shell,campus._finish)
	node.add_child(_shell)
	_mount = ResearchPark._turning(node,campus.models.pine_mount,DOME+Vector3.UP*PIER)
	_tube = ResearchPark._turning(_mount,campus.models.pine_tube,Vector3.UP*2.6)
	_aim(Sight.subject(Sight.moment(campus.screens.now)))

func _aim(to: Dictionary) -> void:
	var way := Sight.way("summit",0.,to.az)
	_shell.rotation.y = atan2(way.x,way.z)
	_mount.rotation.y = _shell.rotation.y
	_tube.rotation.x = -deg_to_rad(to.alt)

# Posts and beams under the walk, down to the slope.
func _stilts(out: RefCounted) -> void:
	var foot := func(x: float, z: float) -> void:
		var y := minf(field.at(Vector2(x,z)),LEVEL-.4)-.5
		out.rod(Vector3(x,y,z),Vector3(x,LEVEL-.3,z),.13,"pine_timber",-1.,10)
		out.rod(Vector3(x,y,z),Vector3(x,y+.75,z),.24,"court_base",-1.,12)
	for r: Rect2 in DECKS:
		var long := r.size.y>r.size.x
		var n := maxi(1,roundi((r.size.y if long else r.size.x)/6.))
		for i in n+1:
			var t := lerpf(.35,(r.size.y if long else r.size.x)-.35,float(i)/n)
			var a := r.position+(Vector2(.25,t) if long else Vector2(t,.25))
			var b := r.position+(Vector2(r.size.x-.25,t) if long else Vector2(t,r.size.y-.25))
			foot.call(a.x,a.y)
			foot.call(b.x,b.y)
			Dress.plank(out,Vector3(a.x,LEVEL-.28,a.y),Vector3(b.x,LEVEL-.28,b.y),.16,.26,"pine_timber")
			var ya := minf(field.at(a),LEVEL-.4)
			if ya<LEVEL-2.4: Dress.plank(out,Vector3(a.x,ya+.6,a.y),Vector3(b.x,LEVEL-.4,b.y),.08,.14,"pine_timber")
		for s: float in [.12,.88]:
			var a := r.position+(Vector2(r.size.x*s,0.) if long else Vector2(0.,r.size.y*s))
			var b := a+(Vector2(0.,r.size.y) if long else Vector2(r.size.x,0.))
			Dress.plank(out,Vector3(a.x,LEVEL-.26,a.y),Vector3(b.x,LEVEL-.26,b.y),.12,.20,"pine_timber")

# The table's lines point where the areas are, and say how far.
func _rose(node: Node3D, out: RefCounted) -> void:
	var into := Crescent.frame("summit").affine_inverse()
	var y := Vector3.UP*.922
	var rows := []
	for id: String in Crescent.STOPS:
		var far := into*(Crescent.frame(id)*Crescent.DOCK)
		rows.append([Crescent.STOPS[id].name,Vector3(far.x-DIAL.x,0.,far.z-DIAL.z)])
	# A quarter that an area lies in as good as exactly would be written over it.
	for i in 3:
		var way := Sight.way("summit",0.,-90.*i)
		if not rows.any(func(row: Array) -> bool: return row[1].normalized().dot(way.normalized())>cos(deg_to_rad(9.))): rows.append([["North","West","South"][i],way])
	for row: Array in rows:
		var way: Vector3 = row[1].normalized()
		var side := way.cross(Vector3.UP)
		out.batch("brass").quad(DIAL+way*.05+side*.004+y,DIAL+way*.86+side*.004+y,DIAL+way*.86-side*.004+y,DIAL+way*.05-side*.004+y,Vector3.UP)
		# Read from the middle outward or from the rim inward, whichever is the right way up; how far goes under the line.
		var along := way if way.x>=0. else -way
		var high := along.cross(Vector3.DOWN)
		for word: Array in [[row[0],.034,.0012 if row[0].length()<14 else .00095],["" if row[1].length()<2. else "%.1f km" % (row[1].length()/1000.),-.030,.0009]]:
			if word[0]=="": continue
			var text := LaunchDress.sign_(word[0],48,word[2])
			text.transform = Transform3D(Basis(along,high,Vector3.UP),DIAL+way*.58+high*word[1]+y+Vector3.UP*.003)
			text.shaded = true
			text.visibility_range_end = 14.
			node.add_child(text)

# WHAT ITS SCREENS SAY

func tell(show: String, campus: Campus) -> Variant:
	var now: Dictionary = campus.screens.now
	match show:
		"descent": return Dress.tell_lift(campus,false)
		"tonight":
			var jd := Sight.moment(now)
			var on := Sight.subject(snappedf(jd,20./86400.))
			if _shell!=null: _aim(on)
			# What will be up at ten this evening, or is, once that has gone by.
			var hour := maxf(22.,float(now.hour)) if float(now.hour)>12. else 22.
			var then := now.duplicate()
			then.hour = snappedf(hour,.25)
			return {"time": Screens.time(now.hour), "on": on.id, "alt": roundi(on.alt), "az": roundi(on.az), "then": Sight.moment(then), "hour": then.hour, "date": Sight.date(jd)}
	return 0

func paint(show: String, s: Sheet, d: Variant) -> void:
	match show:
		"descent": Dress.paint_lift(s,d)
		"tonight": _paint_tonight(s,d)

const TONES := {"Moon": Color(.95,.93,.86), "Venus": Color(1.,.96,.80), "Mars": Color(1.,.55,.36), "Jupiter": Color(1.,.86,.68), "Saturn": Color(.96,.84,.56), "Mercury": Color(.82,.80,.76), "Uranus": Color(.62,.88,.90), "Neptune": Color(.45,.60,1.)}

func _paint_tonight(s: Sheet, d: Dictionary) -> void:
	var k := s.size.x/1200.
	s.box(Rect2(Vector2.ZERO,s.size),Color(.020,.024,.045))
	var c := Vector2(300.,300.)*k
	var r := 262.*k
	s.dot(c,r,Color(.030,.042,.085))
	for a: float in [30.,60.]: s.ring(c,r*(90.-a)/90.,Color(.12,.15,.24),1.5*k)
	s.ring(c,r,Color(.35,.40,.55),2.5*k)
	var from := Sight.site(d.then)
	# As one lies looking up: north at the top and east to the left.
	var on := func(p: Array) -> Vector2: return c+Vector2(-sin(deg_to_rad(p[1])),-cos(deg_to_rad(p[1])))*r*(90.-p[0])/90.
	var stars := Sight.stars()
	var up: DVec3 = from.up
	var north: DVec3 = from.north
	var east: DVec3 = from.east
	for i in range(0,stars.size(),3):
		var way := EarthFrame.radec_vec(deg_to_rad(stars[i]),deg_to_rad(stars[i+1]))
		var high := way.dot(up)
		if high<.02: continue
		var p := c+Vector2(-way.dot(east),-way.dot(north)).normalized()*r*(1.-asin(high)/(PI*.5))
		s.dot(p,maxf(.8,3.6-.75*stars[i+2])*k,Color(.80,.86,1.,clampf(1.15-.16*stars[i+2],.35,1.)))
	for i in 4: s.words(c+Vector2(-sin(i*PI*.5),-cos(i*PI*.5))*(r+20.*k),["N","E","S","W"][i],roundi(24*k),Screens.GREY,0,600)
	s.words(Vector2(640.,48.)*k,"Up tonight at %s" % Screens.time(d.hour),roundi(40*k),Screens.WHITE,-1,600)
	s.words(Vector2(640.,92.)*k,d.date,roundi(26*k),Screens.GREY)
	s.words(Vector2(1164.,48.)*k,d.time,roundi(34*k),Screens.GLOW,1)
	var at := Sight.bodies(d.then)
	var rows := []
	for id: String in ["Moon"]+Sight.PLANETS:
		var here := Sight.seen(from,at[id])
		if here[0]>2.: rows.append([id,here])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[1][0]>b[1][0])
	for id: String in Telescopes.STARS:
		var here := Sight.fixed(from,Telescopes.STARS[id][0],Telescopes.STARS[id][1])
		if here[0]>25. and rows.size()<7: rows.append([id,here])
	for i in rows.size():
		var y: float = (148.+46.*i)*k
		var tone: Color = TONES.get(rows[i][0],Color(.80,.86,1.))
		s.dot(Vector2(652.*k,y),8.*k,tone)
		s.words(Vector2(678.*k,y),rows[i][0],roundi(28*k),Screens.WHITE)
		s.words(Vector2(1164.*k,y),"%d° up, %s" % [roundi(rows[i][1][0]),Sight.compass(rows[i][1][1])],roundi(26*k),Screens.GREY,1)
		if TONES.has(rows[i][0]): s.dot(on.call(rows[i][1]),7.*k,tone)
		# Neighbours in the list are often neighbours in the sky: names go over and under by turns.
		s.words(on.call(rows[i][1])+Vector2(12.,-12. if i%2==0 else 16.)*k,rows[i][0],roundi(19*k),tone)
	s.rule(Vector2(640.*k,492.*k),Vector2(1164.*k,492.*k),Color(.20,.24,.34))
	s.words(Vector2(640.,530.)*k,"The telescope is on %s" % ("the Moon" if d.on=="Moon" else d.on),roundi(30*k),Screens.GLOW)
	s.words(Vector2(640.,568.)*k,"%d° up, %s" % [d.alt,Sight.compass(d.az)],roundi(24*k),Screens.GREY)
