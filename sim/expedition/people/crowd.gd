extends Node3D

# The people of a place, drawn. Where each is follows from the day and the clock (Rounds); what is decided here is only
# what she has to do with: they glance at her, step aside, wait, give way to her car. None of that is saved, and after a
# jump of the clock or a visit elsewhere they are where their day has them. In the place's metres, as its node is.

const Folk := preload("res://sim/expedition/people/folk.gd")
const Moves := preload("res://sim/expedition/people/moves.gd")
const Haunts := preload("res://sim/expedition/people/haunts.gd")
const Rounds := preload("res://sim/expedition/people/rounds.gd")
## The places that have people, and what each has for them.
const PLACES := {"trade": preload("res://sim/expedition/people/harbour_folk.gd")}
## How far from the place's middle there is still anybody, m, and how long before they come they are made, s.
const REACH := 330.
const EARLY := 90.
## Nearer than this to the middle she would see them arrive all at once, m.
const HERE := 210.
## How far off somebody has a line round them, a shadow, and is drawn at all, m.
const LINED := 34.
const SHADED := 55.
const DRAWN := 190.
## Nearer than this they move every frame, and further off every third, m.
const FINE := 45.
## How wide a berth a walker gives her, how near they come before they stop, and how long they put up with that, m and s.
const BERTH := .92
const CLOSE := .95
const PATIENCE := 4.

class Someone:
	var who := {}
	var node: MeshInstance3D
	var state := Rounds.State.new()
	## Where they are with what they do on their own account, and how far that is from where the day has them.
	var at := Vector2.ZERO
	var yaw := 0.
	var aside := Vector2.ZERO
	var side := 1.
	var drift := 0.
	var tread := 0.
	## What is shown: the clip, since when, the row before it and now, and how much of the new one.
	var clip := ""
	var since := 9.
	var before := 0.
	var row := 0.
	var share := 1.
	var gaze := Vector2.ZERO
	var glance := 0.
	var nod := 0.
	var rests := 0.
	var stops := false
	## She is in front of them, and they go round her.
	var meets := false
	var shown := false
	var lined := true
	## Seconds since they were last moved, which far ones are not at every frame.
	var waits := 0.

class Party:
	var visit: Rounds.Visit
	var bodies: Array[Someone] = []
	## How far behind their day they are, s; how far they have come to a stop, 0 to 1; and how long she has held them up.
	var lag := 0.
	var halt := 0.
	var held := 0.
	## There from the first, or walked in since, which nobody should see begin.
	var fresh := false
	var asked := false

var campus: Campus
var id := ""
var on: Precinct
var haunts: Haunts
var rounds: Rounds = null
var parties := {}
var mat: ShaderMaterial
var plain: ShaderMaterial
## Nobody is made while this is off; a check or a picture without people.
var open := true
var _build := {}
var _next := 0
var _plans := false
var _beat := 0
var _eye := Vector2.ZERO
var _last := -INF
var _jobs: Array[Array] = []
var _task := -1
var _out: Variant = null
var _done := Callable()
var _gates := PackedVector2Array()

## What a worker makes for it along with the place.
static func prepare(id_: String, on_: Precinct) -> Haunts:
	Folk.stock()
	return Haunts.new(on_,PLACES[id_].plan())

func _init(of: Campus, id_: String, on_: Precinct, haunts_: Haunts) -> void:
	name = "People"
	campus = of
	id = id_
	on = on_
	haunts = haunts_
	mat = Folk.material()
	plain = mat.duplicate()
	plain.next_pass = null
	for i in Moves.BUILDS.size(): _build[Moves.BUILDS[i]] = i
	for gate in on.gates: _gates.append(Vector2(gate.at.x,gate.at.z))

func _exit_tree() -> void:
	_clear()

# Everybody goes, and whatever a worker is still making.
func _clear() -> void:
	_jobs.clear()
	if _task>=0:
		_wait()
		_out = null
	for p: Party in parties.values(): for b in p.bodies: b.node.queue_free()
	parties.clear()
	on.callers.clear()
	rounds = null
	_plans = false

func _wait() -> void:
	# It asks the renderer things that this thread answers.
	while not WorkerThreadPool.is_task_completed(_task):
		RenderingServer.force_sync()
		OS.delay_usec(200)
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1

## Once a frame: `view` is the camera and `her` where she stands, both in the terrace's metres, or INF where she is in
## nobody's way.
func attend(dt: float, view: Transform3D, her: Vector3) -> void:
	var into := Crescent.frame(id).affine_inverse()
	view = into*view
	var middle := haunts.middle
	_eye = Vector2(view.origin.x,view.origin.z)
	if not open or _eye.distance_to(middle)>REACH:
		if rounds!=null: _clear()
		return
	var t := campus.skies.hours()*Rounds.HOUR
	_beat += 1
	var anew := absf(t-_last)>3.
	_keep(t)
	# She is in the midst of it and the view is dark, for another hour or a save: those round her are there when it comes back.
	if anew and _eye.distance_to(middle)<HERE: settle(500.)
	_work()
	var there := Vector3.INF if her==Vector3.INF else into*her
	if absf(there.y-haunts.level)>1.4: there = Vector3.INF
	var h := Vector2.INF if there==Vector3.INF else Vector2(there.x,there.z)
	(mat.next_pass as ShaderMaterial).set_shader_parameter("tone",minf(1.,1.5*campus.skies._tone().x))
	var car := campus.cars.driven
	var hood := []
	if car!=null:
		var c := into*car.middle()
		var v := into.basis*car.velocity
		if absf(c.y-haunts.level)<2.: hood = [Vector2(c.x,c.z),Vector2(v.x,v.z),into.basis*Basis(Vector3.UP,car.yaw).x,car.spec.box]
	var walkers: Array[Someone] = []
	for p: Party in parties.values(): for b in p.bodies: if b.shown: walkers.append(b)
	for p: Party in parties.values(): _tend(p,t,dt,h,hood,view,walkers)
	on.callers.clear()
	for b in walkers:
		if b.state.going>0.: for g in _gates: if b.at.distance_squared_to(g)<16.: on.callers.append(Vector3(b.at.x,haunts.level,b.at.y))
	campus.cars.people.clear()
	if not hood.is_empty():
		var home := Crescent.frame(id)
		for b in walkers: if b.at.distance_squared_to(hood[0])<900.: campus.cars.people.append(home*Vector3(b.at.x,haunts.level,b.at.y))

# WHO IS THERE

# The day it is, and those of it who are here or soon will be. Its plan is a worker's, as they are.
func _keep(t: float) -> void:
	var day := floori((t/Rounds.HOUR-Rounds.EARLY)/24.)
	var wet: bool = campus.skies.kind() in ["rain","storm"]
	if absf(t-_last)>3.: _clear()
	_last = t
	if _plans: return
	if rounds==null or rounds.day!=day or rounds.wet!=wet:
		_plans = true
		_jobs.clear()
		_jobs.append([func() -> Rounds: return Rounds.new(haunts,day,wet),_begin])
		return
	while _next<rounds.visits.size() and rounds.visits[_next].from<t+EARLY:
		_ask(rounds.visits[_next],false)
		_next += 1

func _begin(plan: Rounds) -> void:
	var was := rounds
	rounds = plan
	_plans = false
	_from(_last)
	if was==null:
		# Those near her first, who are missed at once.
		var them := rounds.there(_last)
		them.sort_custom(func(a: Rounds.Visit, b: Rounds.Visit) -> bool: return rounds.about(a,_last).distance_squared_to(_eye)<rounds.about(b,_last).distance_squared_to(_eye))
		for v in them: _ask(v,true)
	elif was.wet!=rounds.wet: _turn(_last)

func _from(t: float) -> void:
	_next = 0
	while _next<rounds.visits.size() and rounds.visits[_next].from<=t: _next += 1

# It begins to rain or stops: they go home, and who comes in this weather comes instead.
func _turn(t: float) -> void:
	var wet := rounds.wet
	var gone := {}
	for p: Party in parties.values():
		var after := (25. if wet else 300.)*Rounds._hash(p.visit.id,0,11)
		for i in p.visit.legs[clampi(p.bodies[0].state.leg,0,p.visit.legs.size()-1)].spots: gone[i] = t+after+20.
		_send_home(p,after,1.70 if wet else 1.15)
	for v in rounds.there(t):
		var late := rounds.late(v,t+8.+150.*Rounds._hash(v.id,0,12))
		if late!=null and not late.plan.any(func(row: Array) -> bool: return Array(row[2]).any(func(i: int) -> bool: return row[1]!="end" and gone.get(i,0.)>row[0])): _ask(late,false)

func _ask(v: Rounds.Visit, fresh: bool) -> void:
	_jobs.append([_make.bind(rounds,v),_come.bind(v,fresh)])

# On a worker: their ways, and what they look like.
static func _make(of: Rounds, v: Rounds.Visit) -> Array:
	if not of.prepare(v): return []
	return v.folk.map(func(who: Dictionary) -> ArrayMesh: return Folk.mesh(who))

func _come(made: Array, v: Rounds.Visit, fresh: bool) -> void:
	if made.is_empty() or v.to<_last or parties.has(v.id): return
	var p := Party.new()
	p.visit = v
	p.fresh = fresh
	for k in made.size():
		var b := Someone.new()
		b.who = v.folk[k]
		b.node = Folk.body(b.who,made[k],mat)
		b.node.visible = false
		add_child(b.node)
		p.bodies.append(b)
	parties[v.id] = p

# One thing at a time, since a way is looked for on the one grid.
func _work() -> void:
	if _task>=0:
		if not WorkerThreadPool.is_task_completed(_task): return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		var then := _done
		_done = Callable()
		then.call(_out)
		_out = null
	if _jobs.is_empty(): return
	var job: Array = _jobs.pop_front()
	# DummyRenderer's mesh RID allocator races when headless workers build.
	if DisplayServer.get_name()=="headless":
		(job[1] as Callable).call((job[0] as Callable).call())
		return
	_done = job[1]
	_task = WorkerThreadPool.add_task(func() -> void: _out = (job[0] as Callable).call(),false,"People")

## Have everybody who is due there now, or as many as there are in `most` ms.
func settle(most := 1e9) -> void:
	var since := Time.get_ticks_msec()
	while (_task>=0 or not _jobs.is_empty()) and Time.get_ticks_msec()-since<most:
		if _task>=0 and not WorkerThreadPool.is_task_completed(_task):
			RenderingServer.force_sync()
			OS.delay_usec(200)
		else: _work()

func _send_home(p: Party, after: float, speed: float) -> void:
	if p.asked or p.bodies[0].state.leg>=p.visit.legs.size()-2: return
	p.asked = true
	var now := []
	for b in p.bodies:
		var s := Rounds.State.new()
		s.at = b.state.at
		s.yaw = b.state.yaw
		s.leg = b.state.leg
		now.append(s)
	_jobs.push_front([rounds.cut.bind(p.visit,_last-p.lag,now,after,speed),func(v: Rounds.Visit) -> void:
		p.asked = false
		p.held = 0.
		# Asked for while they were on their feet, it is where they still are only if they waited.
		if v!=null: p.visit = v])

# WHAT THEY DO

func _tend(p: Party, t: float, dt: float, her: Vector2, hood: Array, view: Transform3D, walkers: Array[Someone]) -> void:
	var stops := false
	for b in p.bodies: stops = stops or b.stops
	stops = stops or p.asked and p.bodies[0].state.going>0.
	p.halt = move_toward(p.halt,1. if stops else 0.,dt/.35)
	if p.halt>0.: p.lag += dt*p.halt
	elif p.lag>0.: p.lag = maxf(0.,p.lag-dt*.1)
	p.held = p.held+dt if stops and not p.asked else maxf(0.,p.held-dt)
	if p.held>PATIENCE:
		p.held = 0.
		_send_home(p,0.,Rounds.PACE[p.visit.pace])
	var now := t-p.lag
	if now<p.visit.from: return
	var over := now>=p.visit.to
	var left := over
	var last := p.visit.to-.001
	for k in p.bodies.size():
		var b := p.bodies[k]
		var eye := Vector2(view.origin.x,view.origin.z)
		b.waits += dt
		if b.shown and not over and b.at.distance_to(eye)>FINE and (_beat+k+p.visit.id)%3!=0: continue
		var step := b.waits
		b.waits = 0.
		rounds.at(p.visit,k,minf(now,last),b.state)
		_yield(p,b,step,her,hood,walkers)
		var far := b.at.distance_to(eye)
		if not b.shown and (p.fresh or not _seen(b.at,view)): b.shown = true
		if over and _seen(b.at,view): left = false
		b.node.visible = b.shown and far<DRAWN
		if b.node.visible: _show(p,b,k,now,step,her,far)
	if left:
		for b in p.bodies: b.node.queue_free()
		parties.erase(p.visit.id)

# Whether she would see somebody come or go at `at`.
func _seen(at: Vector2, view: Transform3D) -> bool:
	var head := Vector3(at.x,haunts.level+1.4,at.y)
	var d := head-view.origin
	var far := d.length()
	if far>85.: return false
	if far>2. and d.dot(-view.basis.z)<far*.42: return false
	return on.sight(view.origin,head)>=1.

# Where they are with what is in their way.
func _yield(p: Party, b: Someone, dt: float, her: Vector2, hood: Array, walkers: Array[Someone]) -> void:
	var s := b.state
	var way := Vector2(sin(s.yaw),cos(s.yaw))
	var right := Vector2(-way.y,way.x)
	var want := Vector2.ZERO
	var rate := .55
	b.stops = false
	b.meets = false
	var goes := s.going>0. and s.clip!="down"
	if goes and b.shown:
		var least := 3.4
		var gives := BERTH
		var lies := 0.
		if her!=Vector2.INF:
			var d := her-s.at
			var f := d.dot(way)
			if f>-.6 and f<least and absf(d.dot(right))<BERTH:
				least = f
				lies = d.dot(right)
				b.meets = true
			var e := her-b.at
			var ahead := e.dot(way)
			if ahead>-.1 and (e.length()<.64 or ahead<CLOSE and absf(e.dot(right))<.50): b.stops = true
			# She has the very place they are going to.
			var leg := p.visit.legs[s.leg]
			if leg.kind=="walk" and leg.long-s.along<1.7:
				for i in leg.spots: if haunts.spots[i].at.distance_to(her)<.62: b.stops = true
		for o in walkers:
			if o==b or p.bodies.has(o): continue
			var d := o.at-s.at
			if absf(d.x)>2.6 or absf(d.y)>2.6: continue
			var f := d.dot(way)
			var l := d.dot(right)
			if f<-.3 or f>minf(least,2.6) or absf(l)>.62: continue
			least = f
			lies = l
			gives = .64
			# Of two who cross, one lets the other by.
			if o.state.going>0. and f<.9 and absf(l)<.4 and f>.1 and o.node.get_instance_id()<b.node.get_instance_id() and not o.stops: b.stops = true
		if least<3.4:
			if absf(lies)>.12: b.side = -signf(lies)
			var by := right*(lies+b.side*gives)
			if not haunts.clear(s.at+by+way*maxf(least,0.)):
				var other := right*(lies-b.side*gives)
				if haunts.clear(s.at+other+way*maxf(least,0.)):
					b.side = -b.side
					by = other
				else: by = b.aside
			want = by
			rate = 1.05
	if not hood.is_empty() and not s.sits and s.clip!="down":
		var d := b.at-(hood[0] as Vector2)
		var v: Vector2 = hood[1]
		var speed := v.length()
		var box: Vector3 = hood[3]
		if speed>.5 and d.length()<speed*2.4+9.:
			var to := v/speed
			var ahead := d.dot(to)-box.y
			var off := d.dot(to.orthogonal())
			if ahead>-2.*box.y and ahead<speed*2.2+3. and absf(off)<box.x+1.05:
				var out := to.orthogonal()*(signf(off) if absf(off)>.05 else b.side)
				if not haunts.opens(b.at+out*.6): out = -out if haunts.opens(b.at-out*.6) and absf(off)<.5 else Vector2.ZERO
				want = b.aside+out*.8
				rate = 1.9
				if goes: b.stops = true
	var was := b.aside
	b.aside = b.aside.move_toward(want.limit_length(2.6),rate*dt)
	if b.aside!=was and b.aside.length()>was.length() and not haunts.opens(s.at+b.aside) and haunts.opens(s.at+was): b.aside = was
	b.drift = b.aside.distance_to(was)/maxf(dt,1e-4)
	b.at = s.at+b.aside
	b.yaw = s.yaw

func _show(p: Party, b: Someone, k: int, now: float, dt: float, her: Vector2, far: float) -> void:
	var s := b.state
	var build: int = _build[b.who.build]
	var clip := s.clip
	var u := s.u
	var share := 1.
	var stand := Moves.row("stand",now/9.+Rounds._hash(p.visit.id,k,1),build)
	var walks := Moves.stride(clip)>0.
	if walks: share = s.going*(1.-p.halt)
	elif b.drift>.06 and not s.sits:
		# They step back from something, which their day knows nothing of.
		clip = "amble"
		walks = true
		b.tread -= b.drift*dt/Moves.stride(clip)
		u = b.tread
		share = minf(1.,b.drift/.7)
	if clip!=b.clip:
		b.before = b.row if b.share>.5 or b.clip=="" else b.before
		if b.clip=="": b.since = 9.
		else: b.since = 0.
		b.clip = clip
	b.since += dt
	b.row = Moves.row(clip,u,build)
	if walks and b.since>.4 and (share>=1. or p.halt>0.): b.before = stand
	b.share = minf(share,smoothstep(0.,.4,b.since))
	_look(p,b,k,now,dt,her)
	var tall: float = b.who.scale
	var at := b.at
	var y := haunts.level
	if s.sits:
		# The seat is where it is, however tall they are.
		var down := smoothstep(.3,1.,s.u) if s.clip=="down" else 1.
		at += Vector2(sin(b.yaw),cos(b.yaw))*(tall-1.)*Moves.AHEAD*down
		y -= (tall-1.)*.42*down
	b.node.transform = Transform3D(Basis(Vector3.UP,b.yaw).scaled(Vector3.ONE*tall),Vector3(at.x,y,at.y))
	b.node.set_instance_shader_parameter("act",Vector4(b.row,b.before,b.share,(s.held if b.share>.5 or walks else 0.)+4.*float(s.sits)))
	var lined := far<(LINED if b.lined else LINED-3.)
	if lined!=b.lined:
		b.lined = lined
		b.node.material_override = mat if lined else plain
	b.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if far<SHADED else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# Where their eyes go: to whoever speaks, or for a moment to her.
func _look(p: Party, b: Someone, k: int, now: float, dt: float, her: Vector2) -> void:
	var s := b.state
	var to := Vector2.INF
	b.rests -= dt
	b.glance -= dt
	if her!=Vector2.INF and b.at.distance_squared_to(her)<11.:
		var off := absf(_turn_to(b,her))
		if b.rests<=0. and off<1.5 and s.held!=1.:
			b.rests = 40.
			if b.meets or Rounds._hash(p.visit.id,k,21)<.55:
				b.glance = .8
				if Rounds._hash(p.visit.id,k,22)<.5 and s.looks<0: b.nod = .7
		if b.glance>0. and off<1.7: to = her
	if to==Vector2.INF and s.looks>=0: to = p.bodies[s.looks].at
	var want := Vector2.ZERO
	if to!=Vector2.INF: want.x = clampf(_turn_to(b,to),-1.1,1.1)
	b.nod = maxf(0.,b.nod-dt)
	if b.nod>0.: want.y += .20*sin(PI*b.nod/.7)
	b.gaze = b.gaze.lerp(want,1.-exp(-dt*6.5))
	var mouth := 0.
	if s.speaks: mouth = clampf(.35+.5*sin(now*11.3+k)*sin(now*4.1+2.*k)+.25*sin(now*17.9),0.,1.)
	b.node.set_instance_shader_parameter("mind",Vector4(b.gaze.x,b.gaze.y,Rounds._hash(p.visit.id,k,23),mouth))

func _turn_to(b: Someone, p: Vector2) -> float:
	var d := p-b.at
	return wrapf(atan2(d.x,d.y)-b.yaw,-PI,PI)

# WHAT SHE MEETS

## What stops her at the people round p, for a place whose frame is `frame` (Precinct.movers). Nobody holds her fast: who
## is already on top of her, or one of several who shut her in, is no obstacle.
func round_her(p: Vector3, frame: Transform3D) -> Array[Array]:
	var out: Array[Array] = []
	if parties.is_empty(): return out
	var into := Crescent.frame(id).affine_inverse()*p
	if absf(into.y-haunts.level)>1.6: return out
	var h := Vector2(into.x,into.z)
	var turn := frame.affine_inverse()*Crescent.frame(id)
	var near := 0
	for party: Party in parties.values():
		for b in party.bodies:
			if not b.shown or b.state.spot>=0 and haunts.spots[b.state.spot].kind=="end": continue
			var gap := b.at.distance_to(h)
			if gap>4. or gap<.33: continue
			if gap<.9: near += 1
			var at := turn*Vector3(b.at.x,0.,b.at.y)
			var axes := turn.basis*Basis(Vector3.UP,b.yaw)
			out.append([Transform2D(Vector2(axes.x.x,axes.x.z),Vector2(axes.z.x,axes.z.z),Vector2(at.x,at.z)),Rect2(-.17,-.12,.34,.24)])
	if near>=4: out.clear()
	return out

## How far along a seat people sit, x of each in its own metres, on the side that `side` is. `seat` is in the terrace's.
func sitters(seat: Transform3D, side: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var into := seat.affine_inverse()*Crescent.frame(id)
	for party: Party in parties.values():
		for b in party.bodies:
			if not b.state.sits: continue
			var q := into*Vector3(b.at.x,haunts.level,b.at.y)
			if absf(q.x)<1.6 and q.z*side>0. and q.z*side<1.4: out.append(q.x)
	return out
