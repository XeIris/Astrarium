extends Footing

# The deck, sole probes and route bounds all use these metre coordinates.
const WIDTH := 5.
const FIRST := 14.
const DOWN := FIRST+9.*DEPTH
const END := DOWN+4.*DEPTH
const HILLS := 22.
const FLAT := 30.
const BASE := 33.
const RAIL_RADIUS := Ladder.RAIL_RADIUS
const LADDER_X := -2.35
const WALL := BASE+Ladder.WALL
const APRON := BASE+Ladder.APRON
const RUN := Ladder.RUN
const LIFT := Ladder.LIFT
const STEPS := Ladder.STEPS
const TOP := BASE+Ladder.TOP
const HIGH := Ladder.HIGH
const STARTS := [0.,5.,12.7,21.5,BASE-.51,TOP+.6]

func _init() -> void:
	first = FIRST
	for i in 5:
		risers.append(Vector2(FIRST+i*DEPTH,RISE))
		risers.append(Vector2(DOWN+i*DEPTH,-RISE))
	ladder = foot(true)
	incline = foot(false)

static func foot(vertical: bool) -> Vector3:
	return Vector3(LADDER_X if vertical else 0.,0.,BASE)

static func rail(side: float, vertical: bool, level: float) -> Vector3:
	return foot(vertical)+Ladder.rail(side,vertical,level)

static func rung(i: int, side: float, vertical := false) -> Vector3:
	return foot(vertical)+Ladder.rung(i,side,vertical)

static func landing_hold(side: float, vertical: bool) -> Vector3:
	return foot(vertical)+Ladder.landing_hold(side,vertical)

static func rails(side: float, vertical: bool) -> Array:
	var at := foot(vertical)
	var tip := at+Ladder.rail_end(side,vertical)
	var end := at+Ladder.deck_post(side)
	var segments := [[at+Ladder.rail_start(side,vertical),tip],[end,Vector3(end.x,HIGH,end.z)]]
	if vertical:
		if side>0.:
			var mid := at+Ladder.middle_post(side)
			segments.append([mid,Vector3(mid.x,HIGH,mid.z)])
			segments.append([tip,mid])
			tip = mid
		segments.append([tip,end])
	else:
		# The inclined handrail ends below the passing elbow.
		var back := Vector3(end.x,end.y,TOP+.93)
		segments.append([end,back])
		segments.append([back,Vector3(back.x,HIGH,back.z)])
	return segments

static func surface(x: float, z: float) -> float:
	if z>=TOP-.2: return HIGH
	if z>=FIRST and z<DOWN:
		return RISE*minf(5.,1.+floorf((z-FIRST)/DEPTH))
	if z>=DOWN and z<END:
		return RISE*(4.-floorf((z-DOWN)/DEPTH))
	if z>HILLS and z<FLAT:
		var u := (z-HILLS)/(FLAT-HILLS)
		return pow(sin(PI*u),2)*(.17+.22*sin(TAU*1.6*u+.73*x)+.116*sin(14.*u-1.3*x))
	return 0.

func height(x: float, z: float) -> float:
	return surface(x,z)

func steep(p: Vector3) -> bool:
	return p.z>FIRST-1.1 and p.z<END+1.

func rough(p: Vector3) -> bool:
	return p.z>HILLS-1. and p.z<FLAT+.4

func sloped(p: Vector3) -> bool:
	return p.z<TOP-.01

func support(x: float, z: float) -> float:
	if not steep(Vector3(x,0.,z)): return height(x,z)
	var up := clampf((z-FIRST)/DEPTH+.5,0.,5.)
	var down := clampf((z-DOWN)/DEPTH+.5,0.,5.)
	return (up-down)*RISE

func limit(p: Vector3, from: Vector3) -> Vector3:
	p.x = clampf(p.x,-WIDTH+.5,WIDTH-.5)
	if from.z>BASE and from.z<TOP-.01:
		p.x = clampf(p.x,LADDER_X-.49,LADDER_X+.49)
	var lower := APRON if absf(p.x-LADDER_X)<=.491 else BASE
	p.z = clampf(p.z,TOP,39.5) if from.z>=TOP-.01 else clampf(p.z,-3.5,lower)
	return p

func landing(p: Vector3, from: Vector3) -> Vector3:
	# The root stops short of the rail to leave space for a stance.
	p.x = clampf(p.x,-WIDTH+.29,WIDTH-.29)
	var lower := APRON if absf(p.x-LADDER_X)<.73 else BASE
	p.z = clampf(p.z,TOP-.076,39.68) if from.z>=TOP-.01 else clampf(p.z,-3.69,lower+.04)
	return p

func plant(at: Vector3, yaw: float) -> Transform3D:
	var foot_at := super(at,yaw)
	if foot_at.origin.z<HILLS-.15 or foot_at.origin.z>FLAT+.15: return foot_at
	at = foot_at.origin
	var axes := foot_at.basis
	var along := axes.z*.126
	var side := axes.x*.052
	var heel := at-.067*axes.z
	var toe := heel+2.*along
	var hz := (height(toe.x,toe.z)-height(heel.x,heel.z))/.252
	var hx := (height(at.x+side.x,at.z+side.z)-height(at.x-side.x,at.z-side.z))/.104
	at.y = maxf(at.y,height(heel.x,heel.z)+.067*hz)
	var up := (Vector3.UP-hz*axes.z-hx*axes.x).normalized()
	var right := up.cross(axes.z).normalized()
	axes = Basis(right,up,right.cross(up))
	# A cross-slope can curve across the sole. Probe both edges of
	# the loaded heel and ball against the same surface as the deck.
	for sx in [-.04,.04]:
		for sz in [-.045,.132]:
			var contact := at+axes*Vector3(sx,0.,sz)
			at.y += maxf(0.,height(contact.x,contact.z)-contact.y)
	return Transform3D(axes,at)
