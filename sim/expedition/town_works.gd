class_name TownWorks
extends TownKit

# What keeps the lights on: the power station and the wind. Their near models are model_sources/campus/town_works.py.

const MODELS := {
	"power": ["_power",[],PANEL,390.,550.],
	"turbine": ["_turbine",[],PLAIN,8.,8.],
}
## The trams' and their stops' (TramView).
const ALSO := ["tram_body","tram_body_end","tram_skin","tram_skin_end","tram_glass","tram_glass_end","tram_fold","tram_leaf","tram_leaf_glass","stop_shelter","stop_glass"]

# Two reactors under domes with a turbine hall across their front, the switchyard toward the island and the pump house toward
# the sea, whose water cools them. All of it is behind a double fence.
static func _power(s: Shape) -> void:
	const CONC := Color(.51,.47,.40)
	const CAST := Color(.27,.25,.22)
	const DEEP := Color(.147,.162,.150)
	const MIDDLE := Color(.301,.328,.296)
	const MIST := Color(.456,.479,.434)
	const PALE := Color(.716,.701,.644)
	const HOOD := Color(.109,.136,.147)
	const GALV := Color(.397,.418,.407)
	# The ground: a road in from the gate, grass on either side of it.
	var lie := func(x: Vector2, z: Vector2, y: float, tint: Color) -> void: s.quad(Vector3(x.x,y,z.x),Vector3(x.y,y,z.x),Vector3(x.y,y,z.y),Vector3(x.x,y,z.y),Vector3.UP,GRAVEL,tint)
	for r: Array in [[-7.,7.,-122.,0.,-.020],[-126.,128.,-122.,-108.,-.021],[-94.,-84.,-108.,-20.,-.021],[-84.,-7.,-30.,-20.,-.022],[7.,56.,-36.,-26.,-.021],[56.,108.,-36.,-14.,-.019]]: lie.call(Vector2(r[0],r[1]),Vector2(r[2],r[3]),r[4],Color(.091,.098,.105))
	for r: Array in [[-182.,-98.,-70.,-13.],[-80.,-11.,-58.,-34.],[-80.,-11.,-16.5,-13.],[11.,54.,-92.,-40.],[112.,182.,-104.,-13.],[11.,54.,-22.,-13.],[-184.,-70.,-538.,-312.],[70.,184.,-538.,-312.],[-18.,18.,-516.,-318.]]: lie.call(Vector2(r[0],r[1]),Vector2(r[2],r[3]),-.024,Color(.141,.162,.045))
	lie.call(Vector2(-128.,108.),Vector2(-156.,-123.),-.023,Color(.352,.323,.271))
	# A shed of ribbed sheet on a kerb, with a coping.
	var shed := func(box: AABB, tint: Color) -> void:
		s.box(box,PANEL,tint,GRAVEL)
		s.bit(AABB(Vector3(box.position.x-.07,-1.,box.position.z-.07),Vector3(box.size.x+.14,2.2,box.size.z+.14)),CAST)
		s.bit(AABB(Vector3(box.position.x-.12,box.end.y-.32,box.position.z-.12),Vector3(box.size.x+.24,.5,box.size.z+.24)),PALE)
		s.mass(box,0.,PANEL)
	for x: float in [-72.,72.]:
		var c := Vector3(x,-1.,-250.)
		s.drum(c,23.,45.,PLAIN,CONC,23.,28)
		s.dome(c+Vector3.UP*45.,23.,15.,Color(.597,.565,.491),PLAIN,28)
		s.drum(c+Vector3.UP*44.2,23.7,2.,PLAIN,CAST,23.7,28,false)
		s.drum(c+Vector3.UP*59.4,3.2,1.1,PLAIN,CAST,3.2,10,false)
		# The buttresses its cables are drawn up in, and the ribs of the dome.
		for k in 6:
			var out := Basis(Vector3.UP,TAU*(k+.5)/6.)
			for side: Vector3 in [Vector3.RIGHT,Vector3.BACK,Vector3.FORWARD]:
				var across := Vector3(0.,0.,1.9) if side==Vector3.RIGHT else Vector3(.5,0.,0.)
				var mid := Vector3(23.62,0.,0.) if side==Vector3.RIGHT else Vector3(23.12,0.,side.z*1.9)
				s.quad(c+out*(mid-across),c+out*(mid+across),c+out*(mid+across)+Vector3.UP*44.,c+out*(mid-across)+Vector3.UP*44.,out*side,PLAIN,CONC*.92)
		for k in 8:
			var out := Basis(Vector3.UP,TAU*k/8.)
			for i in 4:
				var a := PI*.5*(.02+.22*i)
				var b := PI*.5*(.02+.22*(i+1))
				var p := Vector3(23.*cos(a)+.26,45.+15.*sin(a)+.26,0.)
				var q := Vector3(23.*cos(b)+.26,45.+15.*sin(b)+.26,0.)
				s.quad(c+out*(p-Vector3(0.,0.,.4)),c+out*(p+Vector3(0.,0.,.4)),c+out*(q+Vector3(0.,0.,.4)),c+out*(q-Vector3(0.,0.,.4)),out*Vector3(p.y-q.y,q.x-p.x,0.).normalized()*-1.,PLAIN,CONC*.92)
		s.mass(_v(x-20.,-1.,-270.,40.,46.,40.),12.,PLAIN)
		shed.call(_v(x-46.,-1.,-262.,24.,27.,34.),MIDDLE)
		shed.call(_v(x+22.,-1.,-262.,24.,21.,34.),MIDDLE)
		shed.call(_v(x-20.,-1.,-302.,40.,19.,30.),DEEP)
		for z: float in [-10.5,-2.6,2.6,10.5]: if absf(z)<8.: s.bit(_v(x+z-.7,26.8,-226.6,1.4,1.4,13.),Color(.48,.50,.49),METAL)
		# What stands out from its foot toward the hall: the lock and the hatch.
		s.box(_v(x-10.8,-1.,-231.5,3.6,5.2,6.8),PLAIN,PALE,PLAIN,PALE)
		s.box(_v(x+1.8,-1.,-231.5,8.4,11.5,5.6),PLAIN,CONC,PLAIN,CONC)
		s.drum(Vector3(x-34.,25.,-232.),1.5,52.,PLAIN,PALE,1.2,12,false)
		for y: float in [62.,69.5]: s.drum(Vector3(x-34.,y,-232.),1.33,3.6,PLAIN,Color(.38,.042,.021),1.30,12,false)
		s.bit(_v(x-34.4,77.,-232.4,.8,.8,.8),Color(.6,.02,.01),BEACON)
	# The hall, darker toward its foot so that it sinks into the ground, and what breaks its length: columns, louvres, glass, doors.
	var hall := _v(-130.,-1.,-214.,260.,35.,44.)
	s.solids.append(hall)
	for r: Array in [[-1.,8.,DEEP],[9.2,12.3,MIDDLE],[21.5,12.5,MIST]]: s.box(_v(-130.,r[0],-214.,260.,r[1],44.),PANEL,r[2],-1,CONCRETE,-1,false)
	s.gable(hall,5.,Color(.371,.392,.376),PANEL,MIST,.6)
	s.bit(_v(-130.12,7.,-214.12,260.24,2.2,44.24),PALE)
	for i in 26:
		var c := -125.+10.*i
		for z: Array in [[-170.,Vector3.BACK],[-214.,Vector3.FORWARD]]:
			var at := Vector3(c,0.,z[0])
			var n: Vector3 = z[1]
			s.quad(at+Vector3(-4.3,14.,0.)+n*.05,at+Vector3(4.3,14.,0.)+n*.05,at+Vector3(4.3,18.6,0.)+n*.05,at+Vector3(-4.3,18.6,0.)+n*.05,n,GLASS,Color(.05,.07,.08))
			if i%2: s.quad(at+Vector3(-4.2,25.5,0.)+n*.05,at+Vector3(4.2,25.5,0.)+n*.05,at+Vector3(4.2,31.,0.)+n*.05,at+Vector3(-4.2,31.,0.)+n*.05,n,PLAIN,HOOD)
			else: s.bit(AABB(at+Vector3(-5.2,0.,-.3),Vector3(.44,33.4,.6)),HOOD)
	for c: float in [-75.,55.]: s.bit(_v(c-4.6,-.5,-170.1,9.2,11.8,.3),Color(.114,.195,.227))
	for i in 12: s.bit(_v(-129.+22.*i,38.4,-193.5,16.,1.9,3.),GALV)
	s.mass(hall,5.,PANEL)
	# Offices, stores, the visitors' centre by the gate.
	for row: Array in [[_v(-150.,-1.,-92.,54.,16.,18.),RIBBON],[_v(60.,-1.,-60.,44.,8.,20.),TIMBER]]:
		s.box(row[0],row[1],WHITE,GRAVEL)
		s.mass(row[0],0.,row[1])
	s.bit(_v(59.,6.6,-60.6,46.,.5,24.2),Color(.212,.352,.093),GRAVEL)
	for i in 5: s.box(_v(63.9+9.*i,0.,-37.,.2,6.6,.2),PLAIN,Color(.25,.13,.06),PLAIN,Color(.25,.13,.06))
	shed.call(_v(-60.,-1.,-88.,38.,9.,24.),Color(.485,.485,.434))
	shed.call(_v(-60.,-1.,-540.,120.,10.,20.),DEEP)
	# What it keeps in tanks, and the pipes from them on frames.
	for z: float in [-196.,-222.]:
		s.drum(Vector3(-160.,-1.,z),8.5,13.4,PLAIN,PALE,8.5,20)
		s.drum(Vector3(-160.,12.4,z),8.5,1.8,PLAIN,PALE,0.,20,false)
		# The foot of the stair round it.
		s.solids.append(_v(-153.6,-1.,z+2.8,2.5,3.6,3.5))
	s.bit(_v(-152.,5.1,-208.4,22.,.8,2.8),Color(.45,.47,.46),METAL)
	for x: float in [-149.,-141.,-133.5]: s.box(_v(x-.15,-1.,-208.6,.3,6.2,3.2),METAL,HOOD,-1)
	# The water it takes in and gives back, between walls.
	for x: float in [-46.,-20.,20.,46.]: s.box(_v(x-.6,-1.,-520.,1.2,2.2,206.),PLAIN,CONC,PLAIN,CAST)
	for x: float in [-45.4,20.6]: s.quad(Vector3(x,.35,-520.),Vector3(x+24.8,.35,-520.),Vector3(x+24.8,.35,-314.),Vector3(x,.35,-314.),Vector3.UP,PLAIN,Color(.03,.085,.10))
	# The switchyard: transformers behind the hall, gantries, and what hangs from them.
	for i in 4:
		var x := -116.+66.*i
		s.solids.append(_v(x,-1.,-166.,12.,8.,8.))
		s.bit(_v(x,-1.,-166.,12.,1.5,8.),CAST)
		s.bit(_v(x+3.,.5,-163.8,6.,4.5,3.6),HOOD)
		for z: float in [-165.8,-159.8]: s.bit(_v(x+2.6,1.1,z,6.6,3.4,1.2),Color(.156,.191,.198))
		for k: float in [3.9,5.7,7.5]: s.bit(_v(x+k-.18,5.,-162.18,.36,2.8,.36),Color(.195,.069,.039))
	for i in 6:
		for z: float in [-150.,-128.]:
			s.solids.append(_v(-122.+44.*i,-1.,z,.7,16.,.7))
			for k: Vector2 in [Vector2(0.,0.),Vector2(.6,0.),Vector2(0.,.6),Vector2(.6,.6)]: s.bit(_v(-122.+44.*i+k.x,-1.,z+k.y,.1,18.,.1),GALV,METAL)
			if i<5: for y: float in [14.2,14.8]: s.bit(_v(-122.+44.*i,y,z+.3,44.,.1,.1),GALV,METAL)
			for k in 3 if i<5 else 0: s.bit(_v(-110.75+44.*i+11.*k,13.2,z+(1.2 if z<-140. else -.7),.2,1.,.2),Color(.195,.069,.039))
		for k in 3 if i<5 else 0: s.box(_v(-110.95+44.*i+11.*k,-1.,-138.95,.6,6.3,.6),PLAIN,HOOD,PLAIN,HOOD)
	# The gate: a hut on an island between the two ways, and arms that stand up.
	s.box(_v(-1.6,-1.,-11.6,3.2,3.4,3.8),GLASS,Color(.10,.12,.12),-1)
	s.bit(_v(-2.1,2.45,-12.1,4.2,.27,4.8),PALE)
	for side: float in [-1.,1.]:
		s.box(_v(side*3.4-.25,-1.,-6.2,.5,2.15,.5),PLAIN,Color(.57,.32,.02),PLAIN,Color(.57,.32,.02))
		s.box(_v(side*14.-.35,-1.,-4.3,.7,4.3,.7),PLAIN,CONC,PLAIN,CONC)
	# What stands on the grass for visitors: an old rotor of the turbines; and the seats and the planters before their door.
	s.solids.append(_v(29.2,-1.,-48.,13.6,4.6,4.))
	for x: float in [66.5,73.5,91.,98.]: s.solids.append(_v(x-1.4,0.,-38.9,2.8,.46,.5))
	for x: float in [62.2,78.2,88.,101.6]: s.solids.append(_v(x-.7,0.,-37.9,1.4,1.05,.8))
	for at: Array in [[-9.,-24.],[9.,-46.],[-9.,-68.],[9.,-90.],[-9.,-106.],[54.6,-32.],[109.4,-32.],[-95.6,-60.],[-95.6,-100.],[60.,-105.6],[-44.,-105.6],[118.,-105.6]]: s.box(_v(at[0]-.12,0.,at[1]-.12,.24,7.,.24),METAL,HOOD,-1)
	# The fences, with their gate to the road.
	for run: AABB in [_v(-190.,0.,-546.,380.,3.,.12),_v(-190.,0.,-4.,176.,3.,.12),_v(14.,0.,-4.,176.,3.,.12),_v(-190.,0.,-546.,.12,3.,542.),_v(190.,0.,-546.,.12,3.,542.),_v(-184.,0.,-10.06,168.,2.4,.12),_v(16.,0.,-10.06,168.,2.4,.12)]:
		s.solids.append(run)
		var n := roundi(maxf(run.size.x,run.size.z)/9.)
		for i in n+1:
			var p := run.position+Vector3(run.size.x*i/n if run.size.x>1. else 0.,0.,run.size.z*i/n if run.size.z>1. else 0.)
			s.bit(AABB(p-Vector3(.05,0.,.05),Vector3(.1,run.size.y+.2,.1)),Color(.075,.095,.088),METAL)
		for y: float in [.1,run.size.y*.5,run.size.y-.05]: s.bit(AABB(run.position+Vector3(0.,y,0.),Vector3(maxf(run.size.x,.05),.04,maxf(run.size.z,.05))),Color(.075,.095,.088),METAL)

## A wind turbine's tower and nacelle, a door at its foot. Its blades turn (TownView).
const HUB := 92.
const BLADE := Color(.716,.716,.665)

static func _turbine(s: Shape) -> void:
	s.drum(Vector3(0.,-3.,-4.),2.3,HUB+1.,PLAIN,BLADE,1.4,24,false)
	s.drum(Vector3(0.,-3.,-4.),3.4,3.2,PLAIN,Color(.27,.25,.22),3.3,16,false)
	# Most of them stand in the sea: a band that is seen from a boat, and a landing over the waves with a ladder down.
	s.drum(Vector3(0.,11.8,-4.),2.20,4.7,PLAIN,Color(.584,.323,.019),2.14,16,false)
	s.drum(Vector3(0.,16.28,-4.),4.2,.22,PLAIN,Color(.397,.418,.407),4.2,16,false)
	for z: float in [-4.88,-3.38]: s.bit(_v(-3.51,2.4,z,.26,13.8,.26),Color(.584,.323,.019))
	s.solids.append(_v(-2.2,-3.,-5.,4.4,9.,2.))
	s.solids.append(_v(-1.6,-3.,-5.6,3.2,HUB+3.,3.2))
	s.solids.append(_v(-1.,-3.,-6.2,2.,9.,4.4))
	# The nacelle, narrower toward the hub and the tail.
	var rows := [[-9.6,.80],[-8.9,.97],[-7.5,1.],[-.2,1.],[.9,.90],[1.45,.66]]
	var ring := []
	for k in 8: ring.append(Vector2(1.9 if k in [0,1,6,7] else -1.9,0.)*(1. if k in [0,3,4,7] else .62)+Vector2(0.,[1.2,1.95,1.95,1.2,-1.2,-1.95,-1.95,-1.2][k]))
	for i in rows.size()-1:
		for k in 8:
			var a: Vector2 = ring[k]
			var b: Vector2 = ring[(k+1)%8]
			var n := Vector3(b.y-a.y,a.x-b.x,0.).normalized()
			if n.x*(a.x+b.x)+n.y*(a.y+b.y)<0.: n = -n
			var to := func(p: Vector2, r: Array) -> Vector3: return Vector3(p.x*r[1],HUB-.05+p.y*r[1],r[0])
			s.quad(to.call(a,rows[i]),to.call(b,rows[i]),to.call(b,rows[i+1]),to.call(a,rows[i+1]),n,PLAIN,BLADE)
	for r: Array in [rows[0],rows[-1]]:
		for k: Array in [[0,1,2,3],[3,4,7,0],[4,5,6,7]]:
			var p: Array = k.map(func(j: int) -> Vector3: return Vector3(ring[j].x*r[1],HUB-.05+ring[j].y*r[1],r[0]))
			s.quad(p[0],p[1],p[2],p[3],Vector3(0.,0.,signf(r[0])),PLAIN,BLADE)
	for x: float in [-1.96,1.91]: s.bit(_v(x,91.6,-8.6,.05,1.36,3.),Color(.109,.136,.147))
	s.bit(_v(-1.5,93.9,-8.9,3.,1.2,.4),Color(.397,.418,.407))
	s.bit(_v(-.3,HUB+1.8,-6.6,.6,.5,.6),Color(.6,.02,.01),BEACON)
	# The door, a grid before it and the steps, and the cabinet that its current leaves by.
	s.bit(_v(-.60,.95,-2.0,1.2,2.45,.42),Color(.153,.243,.279))
	s.box(_v(-.75,0.,-1.8,1.5,1.06,1.2),METAL,Color(.397,.418,.407))
	for i in 5: s.box(_v(-.58,0.,-.62+.27*(4-i),1.16,.17*(i+1),.29),METAL,Color(.397,.418,.407))
	s.solids.append(_v(-.77,0.,-1.8,.08,2.1,1.2))
	s.solids.append(_v(.69,0.,-1.8,.08,2.1,1.2))
	for x: float in [-.61,.53]: s.solids.append(_v(x,0.,-.62,.08,1.05,1.40))
	s.box(_v(2.62,-1.,-3.08,1.16,2.8,1.58),PLAIN,Color(.205,.254,.216),PLAIN,Color(.147,.181,.156))
	s.mass(_v(-1.7,-3.,-5.7,3.4,HUB+4.,3.4),0.,PLAIN)

## How long a blade is there, how thick against that, how far it is twisted from the plane it turns in, and how far it leans ahead of
## the tower, at a distance from the hub: a round root that becomes a wing, widest a fifth of the way out.
const SECTIONS := [[1.0,1.9,1.,.30,0.],[3.2,1.95,.96,.30,.02],[6.5,2.9,.52,.26,.05],[11.,3.5,.32,.20,.12],[18.,2.9,.25,.13,.32],[27.,2.2,.21,.075,.70],[37.,1.6,.18,.04,1.25],[46.,1.05,.16,.015,1.9],[50.6,.62,.15,0.,2.3],[52.,.12,.15,0.,2.42]]

static func blades() -> ArrayMesh:
	var s := Shape.new()
	# A wing's section round from its leading edge: along it, across it.
	var foil := [Vector2(.28,0.),Vector2(.18,.36),Vector2(-.05,.50),Vector2(-.38,.27),Vector2(-.72,0.),Vector2(-.38,-.14),Vector2(-.05,-.42),Vector2(.18,-.34)]
	var at := func(j: int, k: int) -> Vector3:
		var r: Array = SECTIONS[j]
		# Near the root it is a tube.
		var tube := clampf((r[2]-.30)/.66,0.,1.)
		var p: Vector2 = (foil[k] as Vector2).lerp(Vector2.from_angle(PI*k/4.)*.5,tube)*Vector2(r[1],r[1]*lerpf(r[2],1.,tube))
		p = p.rotated(r[3])
		return Vector3(p.x,r[0],p.y+r[4])
	for b in 3:
		var turn := Basis(Vector3.BACK,TAU*b/3.)
		for j in SECTIONS.size()-1:
			var mid := Vector3(0.,.5*(SECTIONS[j][0]+SECTIONS[j+1][0]),.5*(SECTIONS[j][4]+SECTIONS[j+1][4]))
			for k in 8:
				var p := [at.call(j,k),at.call(j,(k+1)%8),at.call(j+1,(k+1)%8),at.call(j+1,k)]
				var n: Vector3 = (p[2]-p[0]).cross(p[3]-p[1]).normalized()
				var about: Vector3 = (p[0]+p[1]+p[2]+p[3])*.25-mid-Vector3(-.18*SECTIONS[j][1],0.,0.)
				if n.dot(about)<0.: n = -n
				s.quad(turn*p[0],turn*p[1],turn*p[2],turn*p[3],turn*n,PLAIN,BLADE)
	# The spinner, whose axis is z.
	var nose := [[-.9,1.55],[.7,1.62],[1.7,1.30],[2.4,.75],[2.7,.02]]
	for i in nose.size()-1:
		for k in 14:
			var u := Vector3(cos(TAU*k/14),sin(TAU*k/14),0.)
			var v := Vector3(cos(TAU*(k+1)/14),sin(TAU*(k+1)/14),0.)
			var n: Vector3 = ((u+v).normalized()*(nose[i+1][0]-nose[i][0])+Vector3.BACK*(nose[i][1]-nose[i+1][1])).normalized()
			s.quad(u*nose[i][1]+Vector3.BACK*nose[i][0],v*nose[i][1]+Vector3.BACK*nose[i][0],v*nose[i+1][1]+Vector3.BACK*nose[i+1][0],u*nose[i+1][1]+Vector3.BACK*nose[i+1][0],n,PLAIN,BLADE)
	s.finish()
	return s.mesh
