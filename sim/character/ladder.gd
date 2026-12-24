extends RefCounted

# Two ladders to a deck STEPS rungs up: a vertical one against a wall and an inclined
# one. Everything is measured in metres from the foot, climbing toward +z.
const RAIL_RADIUS := .019
const POST_HEIGHT := 1.26
const WALL := .97
const APRON := WALL-.48
const RUN := .14
const LIFT := .27
const STEPS := 8
const TOP := RUN*STEPS+.32
const HIGH := LIFT*STEPS

static func rail(side: float, vertical: bool, level: float) -> Vector3:
	if vertical: return Vector3(.33*side,1.214+level*LIFT,WALL)
	return Vector3(.294*side,1.167+level*LIFT,.285+level*RUN)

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

static func deck_post(side: float) -> Vector3:
	# Leave the first hand room to swing clear of the intermediate post.
	return Vector3(.355*side,HIGH+POST_HEIGHT,TOP+(.48 if side>0. else .164))

static func middle_post(side: float) -> Vector3:
	return Vector3(.355*side,HIGH+POST_HEIGHT,TOP-.20)

static func landing_hold(side: float, vertical: bool) -> Vector3:
	if side<0.: return deck_post(side)-Vector3.UP*.105
	if not vertical: return rail(side,false,7.035)
	return middle_post(side)-Vector3.UP*.225

static func rung(i: int, side: float, vertical := false) -> Vector3:
	if i<=0: return Vector3(.092*side,0.,APRON if vertical else 0.)
	if i>=STEPS: return Vector3(.092*side,HIGH,TOP)
	if vertical: return Vector3(.129*side,i*LIFT,WALL-.143)
	return Vector3(.138*side,i*LIFT,i*RUN+.036)
