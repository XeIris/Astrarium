extends RefCounted

# Loose cloth on springs: jacket hem, collar, trouser legs and sleeves. Each
# follows a point on the body, lags behind its acceleration and sags off a limb
# that leaves the vertical. The cloth shader spreads it by how loose a vertex is.
const Rig := preload("res://sim/character/rig.gd")
const Y := Vector3.UP
# Bone, second bone, stiffness and damping per second, sag in metres.
const HANGS := [["Pelvis","Spine",330.,8.,0.],["Chest","Neck",520.,11.,0.],
	["Shin.L","Foot.L",300.,7.5,.0075],["Shin.R","Foot.R",300.,7.5,.0075],
	["Forearm.L","Hand.L",360.,8.5,.0070],["Forearm.R","Hand.R",360.,8.5,.0070]]
const LAG := .30
# No swing gets past this, however hard the stop.
const REACH := .014

var offset := PackedVector3Array()
var out := PackedVector3Array()
var speed := PackedVector3Array()
var point := PackedVector3Array()
var pace := PackedVector3Array()
var last := -1.

func _init() -> void:
	for a: PackedVector3Array in [offset,out,speed,point,pace]: a.resize(HANGS.size())
	for i in HANGS.size():
		offset[i] = Vector3.ZERO
		out[i] = Vector3.ZERO

# Pose in the character's frame, body places that frame in the world.
func update(rig: Rig, body: Transform3D, time: float, period := 0.) -> void:
	var dt := time-last
	if dt<0. and period>0.: dt += period
	var fresh := last<0. or dt<0. or dt>.1
	last = time
	var turn := body.basis.orthonormalized()
	for i in HANGS.size():
		var h: Array = HANGS[i]
		var a: Vector3 = body*(rig.pose[h[0]]*rig.pivot(h[0]))
		var b: Vector3 = body*(rig.pose[h[1]]*rig.pivot(h[1]))
		var at := a.lerp(b,.5)
		var sag: Vector3 = (-Y).slide((b-a).normalized())*h[4]
		if fresh:
			offset[i] = sag
			speed[i] = Vector3.ZERO
			pace[i] = Vector3.ZERO
		elif dt>0.:
			var v := (at-point[i])/dt
			var pull := ((v-pace[i])/dt).limit_length(38.)
			pace[i] = v
			# The stiffest spring needs a step below a sixtieth to stay calm.
			var steps := ceili(dt*120.)
			for k in steps:
				speed[i] += ((sag-offset[i])*h[2]-pull*LAG)*dt/steps
				speed[i] *= exp(-h[3]*dt/steps)
				offset[i] += speed[i]*dt/steps
		point[i] = at
		var soft: Vector3 = offset[i]/(1.+offset[i].length()/REACH)
		out[i] = turn.transposed()*soft
