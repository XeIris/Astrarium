extends RefCounted

const Ground := preload("res://tools/field/ground.gd")
const Motion := preload("res://tools/field/motion.gd")

var jumped := false
var reached := false
var landing_time := 0.
var pause_time := 0.
var done := false

# Drive the same inputs as free movement. Every mark is in world
# metres so changes to the gait still land on the intended obstacles.
func advance(m: Motion, dt: float) -> void:
	var z := m.pos.z
	var wish := Vector3.BACK if m.time>2.65 else Vector3.ZERO
	var pace := Motion.WALK
	if z>2.15: pace = Motion.BRISK
	if z>4.8: pace = Motion.RUN
	if z>6.55: pace = Motion.SPRINT
	if z>11.7: pace = Motion.BRISK
	if z>12.45: pace = Motion.WALK
	if z>21.5: pace = Motion.BRISK
	if z>29. and pause_time<1.75:
		wish = Vector3.ZERO
		pause_time += dt
	var low := pause_time>.5 and z<30.7
	if z>30.67: pace = Motion.WALK
	var leap := z>=8.2 and not jumped
	jumped = jumped or leap
	var climb := false
	if z>Ground.BASE-.13 and not reached:
		wish = Vector3.ZERO
		if m.settled:
			climb = true
			reached = true
	if m.on_ladder(): wish = Vector3.ZERO
	if z>Ground.TOP+1.8 or landing_time>0.:
		landing_time += dt
		wish = Vector3.FORWARD if landing_time<.85 else Vector3.ZERO
		done = landing_time>3.6
	m.advance(dt,wish,pace,low,leap,climb)
