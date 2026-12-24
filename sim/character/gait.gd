extends RefCounted

# Timing in shares of a cycle from heel strike. Both feet are down for a tenth
# of it at each end, and the leg leaves the floor at 60%.
# https://ouhsc.edu/bserdac/dthompso/web/gait/KNMATICS/stance.htm
# Share of body weight on the leg. The two legs trade it in double support.
const LOAD_ON := .12
const LOAD_OFF := Vector2(.48,.60)
# The hips are highest a little after the feet pass, and lowest just after a
# heel strikes. Knee bend at those two moments, in radians.
const CREST := .285
const TALL := .19
const REACHED := .15

static func chord(upper: float, lower: float, bend: float) -> float:
	return sqrt(upper*upper+lower*lower+2.*upper*lower*cos(bend))

# Hip height over a level floor. One smooth wave, as tall as the front leg
# needs to reach its next heel strike. ahead is how far that ankle is in front.
static func hips(u: float, upper: float, lower: float, ankle: float, ahead: float) -> float:
	var high := ankle+chord(upper,lower,TALL)
	var reach := chord(upper,lower,REACHED)
	var low := minf(high,ankle+.007+sqrt(maxf(.09,reach*reach-ahead*ahead)))
	var swing := (high-low)/(1.-cos(2.*TAU*CREST))
	return high-swing*(1.-cos(2.*TAU*(u-CREST)))

# How far below its level height the hip rides on uneven ground. Going down,
# the loaded knee gives until the next foot lands. Going up, the leg strikes
# bent and lifts the body from the last foothold. Heights are over this foot.
static func give(u: float, last: float, next: float) -> float:
	return minf(0.,next)*smoothstep(0.,.46,u)+minf(0.,last)*(1.-smoothstep(.02,.42,u))

static func load_share(u: float) -> float:
	return smoothstep(0.,LOAD_ON,u)*(1.-smoothstep(LOAD_OFF.x,LOAD_OFF.y,u))
