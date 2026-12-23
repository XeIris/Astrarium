extends RefCounted

# The deck, sole probes and route bounds all use these metre coordinates.
const WIDTH := 5.
const FIRST := 14.
const DEPTH := .52
const RISE := .132
const DOWN := FIRST+9.*DEPTH
const END := DOWN+4.*DEPTH
const HILLS := 22.
const FLAT := 30.
const BASE := 33.
const RAIL_RADIUS := .019
const POST_HEIGHT := 1.26
const LADDER_X := -2.35
const WALL := BASE+.97
const APRON := WALL-.48
const RUN := .14
const LIFT := .27
const STEPS := 8
const TOP := BASE+RUN*STEPS+.32
const HIGH := LIFT*STEPS
const STARTS := [0.,5.,12.7,21.5,BASE-.51,TOP+.6]

static func rail(side: float, vertical: bool, level: float) -> Vector3:
	if vertical: return Vector3(LADDER_X+.33*side,1.214+level*LIFT,WALL)
	return Vector3(.294*side,1.167+level*LIFT,BASE+.285+level*RUN)

static func rail_start(side: float, vertical: bool) -> Vector3:
	if not vertical: return rail(side,false,-1.2)
	var bottom := rail(side,true,0.)
	bottom.y = -.13
	return bottom

static func rail_end(side: float, vertical: bool) -> Vector3:
	if not vertical: return rail(side,false,7.19 if side>0. else 7.)
	var top := rail(side,true,0.)
	top.y = HIGH+POST_HEIGHT
	return top

static func deck_post(side: float, vertical: bool) -> Vector3:
	# Leave the first hand room to swing clear of the intermediate post.
	var run := .48 if side>0. else .164
	return Vector3((LADDER_X if vertical else 0.)+.355*side,HIGH+POST_HEIGHT,TOP+run)

static func middle_post(side: float) -> Vector3:
	return Vector3(LADDER_X+.355*side,HIGH+POST_HEIGHT,TOP-.20)

static func landing_hold(side: float, vertical: bool) -> Vector3:
	if side<0.: return deck_post(side,vertical)-Vector3.UP*.105
	if not vertical: return rail(side,false,7.035)
	return middle_post(side)-Vector3.UP*.225

static func rails(side: float, vertical: bool) -> Array:
	var tip := rail_end(side,vertical)
	var end := deck_post(side,vertical)
	var segments := [[rail_start(side,vertical),tip],[end,Vector3(end.x,HIGH,end.z)]]
	if vertical:
		if side>0.:
			var mid := middle_post(side)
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

static func height(x: float, z: float) -> float:
	if z>=TOP-.2: return HIGH
	if z>=FIRST and z<DOWN:
		return RISE*minf(5.,1.+floorf((z-FIRST)/DEPTH))
	if z>=DOWN and z<END:
		return RISE*(4.-floorf((z-DOWN)/DEPTH))
	if z>HILLS and z<FLAT:
		var u := (z-HILLS)/(FLAT-HILLS)
		return pow(sin(PI*u),2)*(.17+.22*sin(TAU*1.6*u+.73*x)+.116*sin(14.*u-1.3*x))
	return 0.

static func steep(z: float) -> bool:
	return z>FIRST-1.1 and z<END+1.

static func support(x: float, z: float) -> float:
	if not steep(z): return height(x,z)
	var up := clampf((z-FIRST)/DEPTH+.5,0.,5.)
	var down := clampf((z-DOWN)/DEPTH+.5,0.,5.)
	return (up-down)*RISE

static func limit(p: Vector3, from_z: float) -> Vector3:
	p.x = clampf(p.x,-WIDTH+.5,WIDTH-.5)
	if from_z>BASE and from_z<TOP-.01:
		p.x = clampf(p.x,LADDER_X-.49,LADDER_X+.49)
	var lower := APRON if absf(p.x-LADDER_X)<=.491 else BASE
	p.z = clampf(p.z,TOP,39.5) if from_z>=TOP-.01 else clampf(p.z,-3.5,lower)
	return p

static func landing(p: Vector3, from_z: float) -> Vector3:
	# The root stops short of the rail to leave space for a stance.
	p.x = clampf(p.x,-WIDTH+.29,WIDTH-.29)
	var lower := APRON if absf(p.x-LADDER_X)<.73 else BASE
	p.z = clampf(p.z,TOP-.076,39.68) if from_z>=TOP-.01 else clampf(p.z,-3.69,lower+.04)
	return p

static func plant(at: Vector3, yaw: float) -> Transform3D:
	var axes := Basis(Vector3.UP,yaw)
	# Keep the heel and toe on one tread where possible. When facing
	# across a stair, the width of the boot determines the clearance.
	for i in 5:
		for lip: float in [FIRST+i*DEPTH,DOWN+i*DEPTH]:
			var gap := at.z-lip
			var clearance := .151*absf(axes.z.z)+.056*absf(axes.x.z)
			var center := gap+.061*axes.z.z
			if absf(center)<clearance:
				at.z += (clearance if center>=0. else -clearance)-center
	at.y = height(at.x,at.z)
	if at.z>HILLS-.15 and at.z<FLAT+.15:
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

static func rung(i: int, side: float, vertical := false) -> Vector3:
	if vertical:
		if i<=0: return Vector3(LADDER_X+.092*side,0.,APRON)
		if i>=STEPS: return Vector3(LADDER_X+.092*side,HIGH,TOP)
		return Vector3(LADDER_X+.129*side,i*LIFT,WALL-.143)
	if i<=0: return Vector3(.092*side,0.,BASE)
	if i>=STEPS: return Vector3(.092*side,HIGH,TOP)
	return Vector3(.138*side,i*LIFT,BASE+i*RUN+.036)
