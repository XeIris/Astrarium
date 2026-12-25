extends RefCounted

const UP := Vector3.UP
const PIVOT := .34
const BALL := .108

var ground: Footing
var active := false
var reversing := false
var outside := 0
var spin := 0.
var time := 0.
var period := 0.
var contact := 0.
var initial_speed := 0.
var heading := 0.
var entry := Vector3.ZERO
var finish := Vector3.ZERO
var phase := 0.
var load_amount := 0.
var anticipation := 0.
var request := 0.
var pivot := 0.
var rebound := 0.
var plants: Array[Transform3D] = []

func begin(pos: Vector3, yaw: float, speed: float, cycle: float, cadence: float, reverse: bool) -> void:
	entry = pos
	heading = yaw
	phase = cycle
	period = clampf(cadence,.265,.34)
	initial_speed = speed
	time = 0.
	request = 0.
	active = true
	reversing = reverse
	# Catch the next footfall, then brace with the other foot. The
	# outside leg determines which way the hips open on an about-face.
	outside = floori(phase)
	spin = (1. if outside==1 else -1.) if reversing else 0.
	contact = (2.-fposmod(phase,1.))*period
	_plan()

func recast(by: Transform3D) -> void:
	entry = by*entry
	finish = by*finish
	heading = wrapf(heading+by.basis.get_euler().y,-PI,PI)
	for i in plants.size(): plants[i] = by*plants[i]

func reverse() -> void:
	request = time
	reversing = true
	spin = 1. if outside==1 else -1.
	_plan()

func _plan() -> void:
	var axes := Basis(UP,heading)
	finish = ground.limit(entry+axes.z*travel(contact+.06),entry)
	plants.clear()
	for i in 2:
		var brace := i==outside
		var side := 1. if i==0 else -1.
		var at := finish+axes.z*.19 if brace else entry+axes.z*(travel(contact-period)+.245)
		at += axes.x*side*(.125 if brace else .070)
		var turn := spin*(1.06 if brace else .17)
		plants.append(ground.plant(ground.landing(at,entry),heading+turn))

func travel(t: float) -> float:
	var duration := contact+.06
	var u := minf(t/duration,1.)
	return initial_speed*duration*(u-.5*u*u)

func advance(dt: float) -> void:
	time += dt
	var since := time-contact
	pivot = smoothstep(-.10,PIVOT+.015,since)
	load_amount = smoothstep(0.,contact+.018,time)*(1.-smoothstep(.09,.54,since))
	anticipation = spin*smoothstep(maxf(-.33,request-contact),-.017,since)*(1.-smoothstep(.048,.316,since))
	rebound = absf(spin)*smoothstep(-.029,.28,since)
	if since>=PIVOT: active = false

func target(i: int) -> Transform3D:
	if i==outside or time<contact: return plants[i]
	var axes := Basis(UP,heading+PI*spin)
	var side := 1. if i==0 else -1.
	var at := finish+axes.x*side*.100+axes.z*(.193 if reversing else -.04)
	return ground.plant(ground.landing(at,finish),heading+spin*2.86)

func swivel(foot) -> void:
	# Rotate on the ball of the planted boot as the inside foot passes.
	var u := smoothstep(.028,.278,time-contact)
	var anchor := plants[outside]
	var ball := Vector3.BACK*BALL
	var basis := anchor.basis.slerp(Basis(UP,heading+spin*2.42),u)
	foot.anchor = Transform3D(basis,anchor*ball-basis*ball)
	foot.flex = .45*smoothstep(.04,.303,time-contact)
	foot.sole = foot.fold_sole(foot.anchor,foot.flex)
	foot.push = foot.flex
	foot.rate = 0.
