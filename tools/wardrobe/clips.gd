extends RefCounted

# The studio's walk and reach, posed by the field course's rig. The walk
# runs the field controller on a treadmill, so there is one gait to tune.
const Motion := preload("res://sim/character/motion.gd")
const Rig := preload("res://sim/character/rig.gd")
# Fine enough that the floor under a planted heel stays within a millimetre.
const TICKS := 480
const LENGTH := {&"Walk":2.*Motion.WALK_PERIOD, &"Reach":6.}
const STRIDE := Motion.WALK*2.*Motion.WALK_PERIOD
const START := -3.

var rig: Rig
var tread: Motion
var tick := 0

func _init(r: Rig) -> void:
	rig = r

func _step() -> void:
	tread.advance(1./TICKS,Vector3.BACK,Motion.WALK,false,false,false)

# Settle into a steady stride, then stop at the next left heel strike.
func _warm() -> void:
	tread = Motion.new(START)
	for i in 5*TICKS: _step()
	while tread.phase<1.: _step()
	while tread.phase>=1.: _step()
	tick = 0

func pose(clip: StringName, seconds: float) -> void:
	rig.loop = true
	rig.raised = Vector2.ZERO
	if clip==&"Walk":
		if tread==null: _warm()
		var cycle := roundi(LENGTH[clip]*TICKS)
		var goal := posmod(roundi(seconds*TICKS),cycle)
		while tick!=goal:
			var from := tread.pos.z
			_step()
			tick += 1
			if tick==cycle: tick = 0
			# Pull the floor back under the feet by what this step covered.
			tread.shift(Vector3(0.,0.,from-tread.pos.z))
		rig.apply(tread)
		return
	var t: float = seconds/LENGTH[clip]
	# One loaded shoulder first, then both for comparison.
	rig.raised.x = smoothstep(.04,.245,t)*(1.-smoothstep(.74,.965,t))
	rig.raised.y = smoothstep(.36,.57,t)*(1.-smoothstep(.71,.935,t))
	rig.apply(Motion.new())
