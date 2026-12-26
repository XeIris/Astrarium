extends SceneTree

# Draws assets/people/moves.res, what passers-by do frame by frame (sim/expedition/people/moves.gd).
#   Godot --headless --path . --script tools/people/bake.gd

const Moves := preload("res://sim/expedition/people/moves.gd")
const Motion := preload("res://sim/character/motion.gd")
const Passenger := preload("res://sim/character/passenger.gd")
const Rig := preload("res://sim/character/rig.gd")
const MODEL := "res://assets/people/people.glb"
const TICKS := 480
## How long the end of a slow clip takes to become its beginning, s.
const SEAM := 1.6
const PACES := {"amble": .85, "behind": .85, "stroll": 1.15, "text": 1., "brisk": 1.70}

# The explorer's rig, told a few things more: how the trunk bends and turns, and where the face is.
class Actor extends Rig:
	var act := {}
	func _torso(m: Motion) -> void:
		glance *= act.get("glance",1.)
		weight = lerpf(weight,act.get("hip",0.),act.get("fixed",0.))
		super(m)
		_bend()
	func _sit(m: Rig.Sitting) -> void:
		super(m)
		var basis := Basis(X,act.get("tilt",-m.recline-.10))
		place("Pelvis",basis,m.hips-Y*SOLE)
		_bend(Basis(X,act.get("back",-m.recline)+.014*sin(m.time*1.55)))
	# Arms that hang closer than a flight suit's.
	func _swing(m: Motion, i: int) -> Array[float]:
		var out := super(m,i)
		out[1] -= .095
		out[2] -= .05
		out[3] -= .03
		return out
	func _bend(to: Variant = null) -> void:
		var low: Basis = pose.Pelvis.basis
		if act.has("away"):
			low = Basis(X,act.get("tilt",0.))*low
			place("Pelvis",low,pose.Pelvis*pivot("Pelvis")+act.away)
		var was: Basis = pose.Chest.basis
		var chest: Basis = to if to!=null else was
		chest = Basis(Y,act.get("twist",0.))*Basis(Z,act.get("tip",0.))*Basis(X,act.get("lean",0.))*chest
		lean += act.get("lean",0.)
		var head: Basis = Basis(Y,act.face.x)*Basis(Z,act.get("cock",0.))*Basis(X,act.face.y) if act.has("face") else chest*was.inverse()*(pose.Head.basis as Basis)
		chain("Spine","Pelvis",low.slerp(chest,.32))
		chain("Ribs","Spine",low.slerp(chest,.68))
		chain("Chest","Ribs",chest)
		chain("Neck","Chest",chest.slerp(head,.5))
		chain("Head","Neck",head)

var rig: Actor
var wide := 0.
var picture: Image
var seat_z := 0.
var standing := Vector3.ZERO

func _initialize() -> void:
	picture = Image.create_empty(Moves.JOINTS*3,Moves.rows*2,false,Image.FORMAT_RGBAH)
	var model := (load(MODEL) as PackedScene).instantiate()
	for b in 2:
		var bones: Skeleton3D = model.find_child(Moves.BUILDS[b].capitalize(),true,false).find_children("*","Skeleton3D",true,false)[0]
		rig = Actor.new(bones)
		if rig.names.size()!=Moves.JOINTS: return _fail("%d joints" % rig.names.size())
		wide = b*.036
		var still := Motion.new()
		rig.act = {}
		rig.apply(still)
		standing = rig.pose.Pelvis*rig.pivot("Pelvis")+Vector3.UP*Rig.SOLE
		seat_z = Passenger.new(Transform3D.IDENTITY).feet[0].sole.origin.z
		for id: String in Moves.CLIPS: _draw(id,b)
	model.free()
	print("PEOPLE BAKE ",picture.get_size()," seat ",seat_z," err ",ResourceSaver.save(picture,Moves.FILE,ResourceSaver.FLAG_COMPRESS))
	quit(0)

func _fail(why: String) -> void:
	printerr("PEOPLE BAKE FAILED: ",why)
	quit(1)

func _draw(id: String, b: int) -> void:
	var n: int = Moves.CLIPS[id][0]
	var first: int = b*Moves.rows+Moves.starts[id]
	if PACES.has(id): return _walk(id,n,first)
	for i in n+1:
		if id in Moves.ONCE:
			_put(first+i,_pose(id,float(i)/n))
			continue
		var t: float = Moves.seconds(id)*i/n
		var now := _pose(id,t)
		if t<SEAM:
			var end := _pose(id,t+Moves.seconds(id))
			for k in now.size(): now[k] = _mix(end[k],now[k],smoothstep(0.,1.,t/SEAM))
		elif i==n: now = _pose(id,t)
		_put(first+i,now)

static func _mix(a: Transform3D, b: Transform3D, k: float) -> Transform3D:
	return Transform3D(Basis(a.basis.x.lerp(b.basis.x,k),a.basis.y.lerp(b.basis.y,k),a.basis.z.lerp(b.basis.z,k)),a.origin.lerp(b.origin,k))

func _put(row: int, pose: Array[Transform3D]) -> void:
	for k in Moves.JOINTS:
		var m := pose[k]
		for r in 3: picture.set_pixel(k*3+r,row,Color(m.basis.x[r],m.basis.y[r],m.basis.z[r],m.origin[r]))

# Every joint as it is, from a point of the model to the floor under whoever it is.
func _taken(back := 0.) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for name in rig.names: out.append((rig.pose[name] as Transform3D).translated(Vector3(0.,Rig.SOLE,-back)))
	return out

# The walk goes on a floor that is drawn back under it, as in tools/wardrobe/clips.gd.
func _walk(id: String, n: int, first: int) -> void:
	var pace: float = PACES[id]
	var tread := Motion.new(-3.)
	var step := func() -> void:
		tread.advance(1./TICKS,Vector3.BACK,pace,false,false,false)
		tread.shift(Vector3(0.,0.,-3.-tread.pos.z))
	for i in 6*TICKS: step.call()
	while tread.phase<1.: step.call()
	while tread.phase>=1.: step.call()
	rig.loop = true
	var cycle := roundi(Moves.seconds(id)*TICKS)
	var was := 0
	for i in n+1:
		while was<roundi(float(cycle)*i/n):
			step.call()
			was += 1
		var swing := TAU*i/n
		var here := Transform3D(Basis.IDENTITY,tread.pos)
		tread.grip = Vector2.ZERO
		rig.act = {}
		match id:
			"text":
				rig.act = {"face": Vector2(-.05+.02*sin(swing),.52), "lean": .05}
				_hold(tread,1,Vector3(-.105-wide*.6,1.075+.006*cos(2.*swing),.235+wide*.4),Vector3(.22,.42,.88),Vector3(.10,.86,-.50),here)
			"behind":
				rig.act = {"lean": .06, "face": Vector2(.05*sin(swing),.02)}
				_hold(tread,1,Vector3(-.055,.985,-.185-wide*.5),Vector3(.72,-.62,-.10),Vector3(.10,-.05,-1.),here)
				_hold(tread,0,Vector3(.060,1.005,-.150-wide*.5),Vector3(-.76,-.62,-.12),Vector3(.10,-.05,-1.),here)
		rig.apply(tread)
		_put(first+i,_taken())
	rig.loop = false

# Put a hand somewhere: its wrist, where its fingers point and which way its palm looks. Side 0 is the left.
func _hold(m: Motion, i: int, wrist: Vector3, fingers: Vector3, palm: Vector3, on := Transform3D.IDENTITY, share := 1.) -> void:
	var side := 1. if i==0 else -1.
	var f := fingers.normalized()
	var n := palm.slide(f).normalized()
	var t := f.cross(n)*-side
	# How the hand hangs: its palm in and a little back, its thumb in front.
	var hung := Basis(Vector3(0.,-1.,0.),Vector3(-.825*side,0.,-.565),Vector3(-.565*side,0.,.825))
	m.grip[i] = share
	m.palm[i] = on*wrist
	m.palm_basis[i] = (on.basis*Basis(f,n,t)*hung.transposed()).orthonormalized()

func _pose(id: String, t: float) -> Array[Transform3D]:
	if id=="down": return _down(t)
	if id.begins_with("sit") or id=="sip": return _seated(id,t)
	var m := Motion.new()
	m.time = t+4.
	rig.act = {}
	var turn := TAU*t/Moves.seconds(id)
	match id:
		"stand": rig.act = {"glance": .8}
		"folded":
			rig.act = {"glance": .7, "lean": -.03}
			var z := .172+wide*.9
			_hold(m,1,Vector3(.055,1.155,z+.012),Vector3(.93,.22,-.30),Vector3(-.1,-.35,-1.))
			_hold(m,0,Vector3(-.050,1.135,z+.052),Vector3(-.94,.10,-.32),Vector3(.1,.20,-1.))
		"phone":
			rig.act = {"glance": .15, "face": Vector2(-.07+.03*sin(turn),.54+.02*sin(2.*turn)), "lean": .05}
			_hold(m,1,Vector3(-.105-wide*.6,1.090+.004*sin(3.*turn),.225+wide*.4),Vector3(.22,.42,.88),Vector3(.10,.86,-.50))
		"rail":
			rig.act = {"glance": .5, "fixed": .8, "hip": .8, "away": Vector3(.010,-.012,-.105), "tilt": .16, "lean": .40, "face": Vector2(.22*sin(turn)+.10*sin(2.*turn+1.),.06)}
			for i in 2:
				var side := 1. if i==0 else -1.
				_hold(m,i,Vector3(side*(.045+wide*.4),1.108+.010*(1-i),Moves.RAIL+.085+.030*i),Vector3(-side*.86,-.25,.42),Vector3(-side*.12,-.95,-.30))
		"tell","show":
			var beat := .5+.5*sin(turn*3.+.6)
			var up := smoothstep(-.45,.25,sin(turn+.4)) if id=="tell" else smoothstep(-.75,-.1,sin(turn-.8))
			var other := smoothstep(.15,.7,sin(turn-1.1)) if id=="tell" else smoothstep(-.2,.5,sin(turn-1.))
			rig.act = {"glance": .2, "face": Vector2(.05*sin(turn*2.),-.02+.06*sin(turn*3.+.5)*up), "cock": .05*sin(turn), "lean": .03+.03*up, "twist": .05*sin(turn)}
			_hold(m,1,Vector3(-.150-wide+.05*sin(turn*2.),1.075+.075*beat,.235+wide*.3+.045*sin(turn*2.+1.)),Vector3(.10+.35*sin(turn*2.),.45+.25*beat,.85),Vector3(.72,.62,-.10+.3*beat),Transform3D.IDENTITY,up)
			_hold(m,0,Vector3(.150+wide-.04*sin(turn*2.+.5),1.060+.065*(1.-beat),.230+wide*.3+.03*sin(turn*3.)),Vector3(-.15-.3*sin(turn*2.),.35+.3*(1.-beat),.86),Vector3(-.70,.66,0.),Transform3D.IDENTITY,other)
		"hear":
			var nod := maxf(0.,sin(turn*4.))*smoothstep(.2,.8,sin(turn-.4))
			rig.act = {"glance": .25, "face": Vector2(.05*sin(turn),.02+.10*nod), "cock": .06*sin(turn+.8), "lean": .02}
	rig.apply(m)
	return _taken()

func _seated(id: String, t: float) -> Array[Transform3D]:
	var m := Passenger.new(Transform3D.IDENTITY)
	m.time = t
	var turn := TAU*t/Moves.seconds(id)
	var h := m.hips
	rig.act = {"face": Vector2(.18*sin(turn)+.08*sin(2.*turn+1.),.04)}
	for i in 2: m.palm[i].x += (.5 if i==0 else -.5)*wide
	match id:
		"sit": _feet(m,Vector2(.02,-.05),Vector2(.0,.04))
		"sit_phone":
			_feet(m,Vector2(-.10,.0),Vector2(.05,.0))
			rig.act = {"face": Vector2(-.05+.02*sin(turn),.56), "back": .03}
			_hold(m,1,h+Vector3(-.085-wide*.6,.325+.004*sin(3.*turn),.255),Vector3(.20,.50,.85),Vector3(.10,.84,-.54))
		"sit_back":
			_feet(m,Vector2(.13,.0),Vector2(.17,-.05))
			m.hips += Vector3(0.,-.004,.030)
			rig.act = {"back": -.30, "tilt": -.42, "face": Vector2(.25*sin(turn),-.02)}
		"sit_tell":
			var beat := .5+.5*sin(turn*3.)
			var up := smoothstep(-.6,.1,sin(turn+.2))
			rig.act = {"face": Vector2(.05*sin(turn*2.),.02+.05*sin(turn*3.)*up), "cock": .05*sin(turn), "back": -.05+.08*up, "twist": .06*sin(turn)}
			var rest: Vector3 = m.palm[1]
			_hold(m,1,rest.lerp(h+Vector3(-.17-wide+.05*sin(turn*2.),.33+.07*beat,.30),up),Vector3(.10+.3*sin(turn*2.),-.05+.55*up,.85),Vector3(.72*up,lerpf(-1.,.62,up),.05))
		"sip":
			# On the table, up to the mouth, and back.
			var up := smoothstep(.10,.24,t/9.)*(1.-smoothstep(.36,.52,t/9.)) if t<=9. else 0.
			rig.act = {"face": Vector2(.16*sin(turn)*(1.-up),.03-.10*up), "back": .02-.06*up}
			var table := h+Vector3(-.10-wide*.6,.300,.330)
			var mouth := h+Vector3(-.050-wide*.2,.575,.200)
			_hold(m,1,table.lerp(mouth,up)+Vector3(0.,0.,.05*sin(PI*up)),Vector3(.55,.10+.12*up,.80).lerp(Vector3(.80,.30,.42),up),Vector3(.80,-.05+.30*up,-.55))
	rig.apply(m)
	return _taken(seat_z)

func _feet(m: Passenger, left: Vector2, right: Vector2) -> void:
	for i in 2:
		var by := left if i==0 else right
		m.feet[i].sole.origin += Vector3(by.y,0.,by.x)

# From standing to sitting, `u` of the way.
func _down(u: float) -> Array[Transform3D]:
	var m := Passenger.new(Transform3D.IDENTITY)
	m.time = 0.
	var from := standing+Vector3(0.,0.,seat_z)
	var bend := sin(PI*smoothstep(0.,1.,pow(u,.85)))
	var goes := smoothstep(.02,.80,u)
	var drops := smoothstep(.12,.96,u)
	m.hips = Vector3(0.,lerpf(from.y,m.hips.y,drops),lerpf(from.z,m.hips.z,goes))
	var k := smoothstep(.45,1.,u)
	rig.act = {"tilt": lerpf(0.,-m.recline-.10,k)+.42*bend, "back": lerpf(0.,-m.recline,k)+.62*bend, "face": Vector2(0.,.04+.18*bend)}
	for i in 2:
		var side := 1. if i==0 else -1.
		m.palm[i].x += side*.5*wide
		var stood := Vector3(side*lerpf(Motion.Step.STANCE,absf(m.feet[i].sole.origin.x),smoothstep(0.,.5,u)),0.,m.feet[i].sole.origin.z)
		m.feet[i].sole = Transform3D(Basis(Vector3.UP,side*lerpf(0.,.06,u)),stood)
		m.palm[i] = (m.palm[i] as Vector3).lerp(m.hips+Vector3(side*(.13+wide*.5),.06,.20),1.-smoothstep(.75,1.,u))
	var held := smoothstep(.12,.55,u)
	m.grip = Vector2(held,held)
	rig.apply(m)
	return _taken(seat_z)
