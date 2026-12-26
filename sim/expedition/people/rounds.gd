extends RefCounted

# A place's day: who comes, when, what they do there and when they go. The whole of it follows from the place, the day and
# whether it is wet, so that any moment can be asked for on its own (at()) and nothing of it is ever saved.

const Moves := preload("res://sim/expedition/people/moves.gd")
const Folk := preload("res://sim/expedition/people/folk.gd")
const Haunts := preload("res://sim/expedition/people/haunts.gd")
const HOUR := 3600.
## A day of theirs begins when hardly anybody is about, h.
const EARLY := 3.
## The share of the most people there ever are, from hour to hour.
const BUSY := [[0.,.05],[3.,.02],[5.,.03],[6.2,.16],[7.5,.42],[9.,.62],[11.,.80],[12.5,1.],[14.,.88],[16.,.92],[17.5,1.],[19.5,.86],[21.,.56],[22.5,.26],[24.,.05]]
## How likely each kind of stop is, and how long people stay there, s: from, to.
const DRAW := {"seat": .85, "rail": 1.5, "table": .6, "talk": 1.1, "look": .6, "wait": .8}
const STAY := {"seat": [90.,380.], "rail": [60.,240.], "table": [240.,760.], "talk": [80.,280.], "look": [16.,48.], "wait": [30.,130.]}
## Paces: which clip carries whom, and how fast that is for somebody of ordinary height, m/s.
const PACE := {"amble": .85, "behind": .85, "text": 1., "stroll": 1.15, "brisk": 1.70}
## Seconds to get up to a walk or stop from one, to turn round before a seat, and to sit down.
const START := .8
const TURN := .9
const SIT := 1.5
## Between one leaving a spot and the next being there, s.
const APART := 50.

class Leg:
	var from := 0.
	var to := 0.
	## Where it ends or, for a stay, where it is: a spot for each of them. Null when they only walk to an end.
	var spots := PackedInt32Array()
	var kind := ""
	## For a walk only.
	var path := PackedVector2Array()
	var run := PackedFloat32Array()
	var room := PackedFloat32Array()
	var long := 0.
	var pace := 1.
	## Where each of them sets off from, facing which way, and where each ends up.
	var a := PackedVector2Array()
	var a_yaw := PackedFloat32Array()
	var b := PackedVector2Array()
	var b_yaw := PackedFloat32Array()
	## Whoever sets off or ends up beside the others has a way of their own there, or null.
	var heads: Array[Own] = []
	var tails: Array[Own] = []

# A way that joins the one they share where that is `meet` m long.
class Own:
	var meet := 0.
	## How much faster they go than the others.
	var hurry := 1.
	var path := PackedVector2Array()
	var run := PackedFloat32Array()
	var long := 0.

class Visit:
	var id := 0
	var folk: Array[Dictionary] = []
	var from := 0.
	var to := 0.
	var pace := "stroll"
	## Before its ways are found, [when they set off, the stop's kind, a spot each, when they leave]; then its legs.
	var plan: Array[Array] = []
	var legs: Array[Leg] = []
	var ready := false

# What somebody is doing at a moment.
class State:
	var at := Vector2.ZERO
	var yaw := 0.
	var clip := "stand"
	var u := 0.
	## How far their walk has come up from standing, 0 to 1, and how fast they go, m/s.
	var going := 0.
	var speed := 0.
	## What is in their hand (Folk.HELD), whom of their company they look at or -1, and whether they are speaking.
	var held := 0.
	var looks := -1
	var speaks := false
	## Where they stand or sit, or -1, whether they sit, and which leg of their visit this is.
	var spot := -1
	var sits := false
	var leg := 0
	## How far along the way they are, m, for whoever steers them.
	var along := 0.

var haunts: Haunts
var day := 0
var wet := false
var most := 60.
var visits: Array[Visit] = []
var _booked := {}

func _init(of: Haunts, day_: int, wet_: bool, most_ := 60.) -> void:
	haunts = of
	day = day_
	wet = wet_
	most = most_
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([day,wet,"rounds"])
	var t := (day*24.+EARLY)*HOUR
	var end := t+24.*HOUR
	var there: Array[Visit] = []
	while t<end:
		there = there.filter(func(v: Visit) -> bool: return v.to>t)
		var many := 0
		for v in there: many += v.folk.size()
		# Before the day turns everybody goes home.
		var want := most*busy(t/HOUR)*(.34 if wet else 1.)*smoothstep(end,end-1.2*HOUR,t)
		for tries in 3:
			if many>=want-.5: break
			var v := _plan(dice,t+dice.randf()*80.,end)
			if v==null: continue
			visits.append(v)
			there.append(v)
			many += v.folk.size()
		t += 80.
	visits.sort_custom(func(a: Visit, b: Visit) -> bool: return a.from<b.from)

static func busy(hour: float) -> float:
	return Skies._by_hour(BUSY,fposmod(hour,24.))

static func _hash(a: int, b: int, c := 0) -> float:
	return float(hash([a,b,c,"folk"])%100003)/100003.

func _free(i: int, from: float, to: float) -> bool:
	for row: Vector2 in _booked.get(i,[]): if from<row.y+APART and to>row.x-APART: return false
	return true

func _pick_end(dice: RandomNumberGenerator, near := Vector2.INF) -> int:
	var best := -1
	var top := 0.
	for i in haunts.ends:
		var s := haunts.spots[i]
		if wet and not s.roof: continue
		var w := dice.randf()*(1. if near==Vector2.INF else exp(-s.at.distance_to(near)/160.))
		if best<0 or w>top:
			best = i
			top = w
	return best

func _plan(dice: RandomNumberGenerator, t: float, end: float) -> Visit:
	var out := Visit.new()
	out.id = hash([day,wet,visits.size()])
	out.from = t
	var roll := dice.randf()
	var n := 1 if roll<.50 else 2 if roll<.88 else 3
	var slow := 0.
	for k in n:
		var who := Folk.look(hash([out.id,k]),.12 if wet else .62)
		out.folk.append(who)
		slow = maxf(slow,who.age)
	if slow>.75: out.pace = "behind" if n==1 and dice.randf()<.4 else "amble"
	elif n==1 and dice.randf()<.16: out.pace = "text"
	elif n==1 and dice.randf()<.24 or wet: out.pace = "brisk"
	var here := _pick_end(dice)
	if here<0: return null
	var at := haunts.spots[here].at
	var now := t
	var speed: float = PACE[out.pace]
	out.plan.append([0.,"end",_same(here,n),t])
	for k in 3+dice.randi()%4:
		var found: Haunts.Stop = null
		var best := 0.
		var until := 0.
		var arrives := 0.
		for tries in 14:
			var stop := haunts.stops[dice.randi()%haunts.stops.size()]
			if stop.spots.size()<n or stop.kind=="talk" and n<2 or stop.kind=="wait" and n>1 or wet and not stop.roof: continue
			var far := stop.at.distance_to(at)
			if far<4.: continue
			var likes: float = DRAW[stop.kind]*exp(-far/95.)*stop.draw*dice.randf()
			if stop.kind=="rail" and absf(fposmod(now/HOUR,24.)-18.)<1.8: likes *= 1.8
			var there := now+far*1.45/speed+4.
			var stay: Array = STAY[stop.kind]
			var gone := there+dice.randf_range(stay[0],stay[1])*(1.4 if n>1 and stop.kind!="look" else 1.)
			if gone>end-600.: continue
			var fits := true
			for i in n: fits = fits and _free(stop.spots[i],now,gone)
			# Nobody sits down by a stranger while there is room elsewhere.
			for i in range(n,stop.spots.size()): if not _free(stop.spots[i],now,gone): likes *= .12
			if fits and likes>best:
				best = likes
				found = stop
				until = gone
				arrives = now
		if found==null: continue
		var taken := found.spots.slice(0,n)
		for i in taken:
			if not _booked.has(i): _booked[i] = []
			_booked[i].append(Vector2(arrives,until))
		out.plan.append([now,found.kind,taken,until])
		now = until
		at = found.at
	if out.plan.size()<2: return null
	var last := _pick_end(dice,at)
	out.plan.append([now,"end",_same(last,n),now+haunts.spots[last].at.distance_to(at)*1.45/speed+20.])
	out.to = out.plan[-1][3]
	return out

static func _same(i: int, n: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(n)
	out.fill(i)
	return out

## Find the ways of a visit, on any thread but one at a time. False if one is missing, which a check would report.
func prepare(v: Visit) -> bool:
	if v.ready: return true
	var first: Array = v.plan[0]
	var n := v.folk.size()
	var from := PackedVector2Array()
	var yaw := PackedFloat32Array()
	for k in n:
		from.append(_place("end",first[2][k],k,n))
		yaw.append(haunts.spots[first[2][k]].yaw)
	v.legs = _on_from(v,haunts.spots[first[2][0]].via,from,yaw,v.plan[1][0],PACE[v.pace]*_tall(v))
	if v.legs.is_empty(): return false
	v.to = v.legs[-1].to
	v.ready = true
	return true

# Its legs from `here` at `t` through all but the first row of its plan.
func _on_from(v: Visit, here: Vector2, from: PackedVector2Array, yaw: PackedFloat32Array, t: float, speed: float) -> Array[Leg]:
	var out: Array[Leg] = []
	var n := v.folk.size()
	var vias := from.duplicate()
	vias[0] = here
	for row: Array in v.plan.slice(1):
		var walk := Leg.new()
		var stay := Leg.new()
		stay.kind = row[1]
		stay.spots = row[2]
		walk.kind = "walk"
		walk.spots = row[2]
		walk.from = t
		walk.pace = speed
		walk.a = from
		walk.a_yaw = yaw
		from = PackedVector2Array()
		yaw = PackedFloat32Array()
		for k in n:
			from.append(_place(row[1],row[2][k],k,n))
			yaw.append(_faces(stay,k))
		walk.b = from
		walk.b_yaw = yaw
		stay.b_yaw = yaw
		walk.path = haunts.way(here,haunts.spots[row[2][0]].via)
		if walk.path.size()<2: return []
		walk.run = _lengths(walk.path)
		walk.long = walk.run[-1]
		for k in n:
			walk.heads.append(_own_way(walk,vias[k],true))
			walk.tails.append(_own_way(walk,haunts.spots[row[2][k]].via,false))
		walk.room = haunts.room(walk.path)
		# Too short a way to get up to a walk on is taken slowly.
		if n>1: _closer(v,walk)
		var hurry := 1.2
		for own: Own in walk.heads+walk.tails: if own!=null: hurry = maxf(hurry,own.hurry)
		walk.pace = minf(speed*1.2/hurry,walk.long/(START*1.2))
		walk.to = walk.from+walk.long/walk.pace+START
		stay.from = walk.to
		stay.to = maxf(row[3],walk.to+(TURN+2.*SIT+10. if row[1] in ["seat","table"] else 6.))
		out.append(walk)
		out.append(stay)
		vias.clear()
		for k in n: vias.append(haunts.spots[row[2][k]].via)
		here = vias[0]
		t = stay.to
	return out

# Where one of them would still walk into something beside the way, they go one behind another.
func _closer(v: Visit, leg: Leg) -> void:
	for tries in 2:
		var hits := false
		for q in ceili(leg.long/.4):
			var s := .4*q
			for k in v.folk.size():
				var p := _own(v,leg,k,s)
				if haunts.clear(Vector2(p.x,p.y)): continue
				hits = true
				for i in range(maxi(0,leg.run.bsearch(s-1.4)),mini(leg.run.size(),leg.run.bsearch(s+1.4)+1)): leg.room[i] = 0.
		if not hits: return
		leg.room = Haunts.gently(leg.path,leg.room)

static func _lengths(path: PackedVector2Array) -> PackedFloat32Array:
	var out := PackedFloat32Array([0.])
	for i in range(1,path.size()): out.append(out[-1]+path[i].distance_to(path[i-1]))
	return out

func _own_way(leg: Leg, from: Vector2, head: bool) -> Own:
	if from.distance_to(leg.path[0 if head else -1])<.3: return null
	var best: Own = null
	var worst := 4.
	for share: float in [6.,10.,16.,1e6]:
		var out := Own.new()
		out.meet = minf(share,.5*leg.long)
		var at_ := _on(leg.path,leg.run,out.meet if head else leg.long-out.meet)
		out.path = haunts.way(from,at_) if head else haunts.way(at_,from)
		if out.path.size()>1:
			out.run = _lengths(out.path)
			out.long = out.run[-1]
			# They have as long for it as the others have for theirs.
			var hurry := maxf(out.long/out.meet,out.meet/maxf(out.long,.1))
			if hurry<worst:
				best = out
				worst = hurry
				out.hurry = out.long/out.meet
			if hurry<1.25: break
		if share>.5*leg.long: break
	return best

## The same people, but who go home at `t` or `after` s later, from where they are then: `now` has the State of each.
func cut(v: Visit, t: float, now: Array, after := 0., speed := 1.70) -> Visit:
	var out := Visit.new()
	out.id = v.id
	out.folk = v.folk
	out.pace = "brisk" if speed>1.5 else v.pace
	out.from = v.from
	var head: Array[Leg] = []
	var here := (now[0] as State).at
	var from := PackedVector2Array()
	var yaw := PackedFloat32Array()
	for s: State in now:
		from.append(s.at)
		yaw.append(s.yaw)
	var was := v.legs[clampi(now[0].leg,0,v.legs.size()-1)]
	if was.kind!="walk":
		# They finish the stay they are in, which seated people need to get up.
		var stay := Leg.new()
		stay.kind = was.kind
		stay.spots = was.spots
		stay.b_yaw = was.b_yaw
		stay.from = was.from
		stay.to = minf(was.to,t+after+(SIT if was.kind in ["seat","table"] else .1))
		head.append(stay)
		t = stay.to
		here = haunts.spots[was.spots[0]].via
		for k in v.folk.size(): from[k] = _place(was.kind,was.spots[k],k,v.folk.size())
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([v.id,"home"])
	var last := _pick_end(dice,here)
	out.plan = [[],[t,"end",_same(last,v.folk.size()),t]]
	var tail := _on_from(out,here,from,yaw,t,speed*_tall(v))
	if tail.is_empty(): return null
	out.legs = head
	out.legs.append_array(tail)
	out.to = out.legs[-1].to
	out.ready = true
	return out

## A visit whose people come only at `t`, for what is left of it then. Null if that is nothing.
func late(v: Visit, t: float) -> Visit:
	var left: Array[Array] = []
	for row: Array in v.plan.slice(1): if row[1]!="end" and row[3]>t+240.: left.append(row.duplicate())
	if left.is_empty(): return null
	var out := Visit.new()
	out.id = v.id
	out.folk = v.folk
	out.pace = v.pace
	out.from = t
	left[0][0] = t
	out.plan = [v.plan[0].duplicate()]
	out.plan[0][3] = t
	out.plan.append_array(left)
	out.plan.append(v.plan[-1])
	out.to = v.to
	return out

static func _tall(v: Visit) -> float:
	var sum := 0.
	for who in v.folk: sum += who.scale
	return sum/v.folk.size()

## Where somebody is in a visit at `t`, s since the first midnight: member `k`, into `out`. False once they have gone.
func at(v: Visit, k: int, t: float, out: State) -> bool:
	if not v.ready or t<v.from or t>v.to: return false
	var i := clampi(out.leg,0,v.legs.size()-1)
	while i>0 and v.legs[i].from>t: i -= 1
	while i<v.legs.size()-1 and v.legs[i].to<=t: i += 1
	out.leg = i
	out.looks = -1
	out.speaks = false
	out.held = 0.
	out.sits = false
	if v.legs[i].kind=="walk": _walks(v,k,t,i,out)
	else: _stays(v,k,t,i,out)
	return true

# Two walk side by side and a third a step behind, where there is room; else one behind another.
static func _beside(k: int, n: int) -> Vector2:
	if n==1: return Vector2.ZERO
	return [Vector2(-.40,0.),Vector2(.40,.12),Vector2(0.,1.05)][k]

func _walks(v: Visit, k: int, t: float, i: int, out: State) -> void:
	var leg := v.legs[i]
	var tau := t-leg.from
	var whole := leg.to-leg.from
	var s := 0.
	if tau<START: s = .5*leg.pace/START*tau*tau
	elif tau>whole-START: s = leg.long-.5*leg.pace/START*(whole-tau)*(whole-tau)
	else: s = leg.pace*(tau-.5*START)
	out.speed = leg.pace*minf(1.,minf(tau,whole-tau)/START)
	out.going = smoothstep(0.,1.,out.speed/leg.pace)
	var here := _own(v,leg,k,s)
	var ahead := _own(v,leg,k,s+.8)
	var back := _own(v,leg,k,s-.8)
	var way := (Vector2(ahead.x,ahead.y)-Vector2(back.x,back.y)).normalized()
	var p := Vector2(here.x,here.y)
	# From and to the very spot, over the length of a stride or two.
	var off := leg.a[k]-(leg.path[0] if leg.heads[k]==null else leg.heads[k].path[0])
	if off!=Vector2.ZERO: p += off*(1.-smoothstep(0.,minf(1.2+2.6*off.length(),.5*leg.long),s))
	off = leg.b[k]-(leg.path[-1] if leg.tails[k]==null else leg.tails[k].path[-1])
	if off!=Vector2.ZERO: p += off*smoothstep(leg.long-minf(1.2+2.6*off.length(),.5*leg.long),leg.long,s)
	out.at = p
	out.along = s
	out.spot = -1
	var yaw := atan2(way.x,way.y)
	# Round from how they were, and to how they are going to be. Before a seat they turn once they are there.
	if tau<START: yaw = lerp_angle(leg.a_yaw[k],yaw,smoothstep(0.,START,tau))
	if v.legs[i+1].kind not in ["seat","table"] and whole-tau<START: yaw = lerp_angle(leg.b_yaw[k],yaw,smoothstep(0.,START,whole-tau))
	out.yaw = yaw
	var who := v.folk[k]
	out.clip = _gait(v,k)
	out.held = 1. if out.clip=="text" else 0.
	out.u = here.z/(Moves.stride(out.clip)*who.scale)+_hash(v.id,k)
	if v.folk.size()>1: _company(v,k,t,out,false)

# In company each has a walk of their own at the pace of all.
func _gait(v: Visit, k: int) -> String:
	if v.pace!="amble" or v.folk[k].age<=.75: return v.pace
	return "behind" if _hash(v.id,k,9)<.35 else "amble"

# Where one of them is when the first has gone `s`, and in z how far they have come themselves.
func _own(v: Visit, leg: Leg, k: int, s: float) -> Vector3:
	var n := v.folk.size()
	var by := _beside(k,n)
	# In line where they set off and end up, and side by side between.
	var ease_ := 6. if n>1 else 1.
	var part := smoothstep(0.,ease_,s)*smoothstep(0.,ease_,leg.long-s)
	s -= by.y*part
	var head: Own = leg.heads[k]
	var tail: Own = leg.tails[k]
	var before := 0. if head==null else head.long-head.meet
	if head!=null and s<head.meet:
		var on := clampf(s*head.long/head.meet,0.,head.long)
		var p := _on(head.path,head.run,on)
		return Vector3(p.x,p.y,on)
	if tail!=null and s>leg.long-tail.meet:
		var on := clampf((s-leg.long+tail.meet)*tail.long/tail.meet,0.,tail.long)
		var p := _on(tail.path,tail.run,on)
		return Vector3(p.x,p.y,before+leg.long-tail.meet+on)
	s = clampf(s,0.,leg.long)
	var at_ := _on(leg.path,leg.run,s)
	if by.x!=0.:
		var way := _on(leg.path,leg.run,s+.8)-_on(leg.path,leg.run,s-.8)
		# Each comes into line only once they are on the way that all share.
		var from := 0. if head==null else head.meet
		var to := leg.long if tail==null else leg.long-tail.meet
		at_ += Vector2(-way.y,way.x).normalized()*by.x*_room(leg,s)*smoothstep(from,from+2.5,s)*smoothstep(to,to-2.5,s)
	return Vector3(at_.x,at_.y,before+s)

static func _on(path: PackedVector2Array, run: PackedFloat32Array, s: float) -> Vector2:
	s = clampf(s,0.,run[-1])
	var i := clampi(run.bsearch(s),1,run.size()-1)
	return path[i-1].lerp(path[i],(s-run[i-1])/maxf(run[i]-run[i-1],1e-5))

static func _room(leg: Leg, s: float) -> float:
	var i := clampi(leg.run.bsearch(s),1,leg.run.size()-1)
	return lerpf(leg.room[i-1],leg.room[i],(s-leg.run[i-1])/maxf(leg.run[i]-leg.run[i-1],1e-5))

# Where a stay has them come in: at a table from its side, and otherwise where they will be.
func _place(kind: String, spot: int, k: int, n: int) -> Vector2:
	var s := haunts.spots[spot]
	if kind=="end":
		var way := Vector2(sin(s.yaw),cos(s.yaw))
		return s.at+Vector2(-way.y,way.x)*(k-.5*(n-1))*.7
	return s.via if kind=="table" else s.at

func _faces(leg: Leg, k: int) -> float:
	var s := haunts.spots[leg.spots[k]]
	if leg.kind!="talk": return s.yaw
	# Toward the middle of those who are talking.
	var mid := Vector2.ZERO
	for j in leg.spots: mid += haunts.spots[j].at
	mid = mid/leg.spots.size()-s.at
	return atan2(mid.x,mid.y)

func _stays(v: Visit, k: int, t: float, i: int, out: State) -> void:
	var leg := v.legs[i]
	var who := v.folk[k]
	var tau := t-leg.from
	var left := leg.to-t
	var s := haunts.spots[leg.spots[k]]
	var n := v.folk.size()
	out.spot = leg.spots[k]
	out.going = 0.
	out.speed = 0.
	out.along = 0.
	out.at = _place(leg.kind,out.spot,k,n)
	out.yaw = leg.b_yaw[k]
	var beat := t+40.*_hash(v.id,k,1)
	if leg.kind in ["seat","table"]:
		# One after another.
		tau = maxf(0.,tau-.9*k)
		if tau<TURN:
			var walk := v.legs[i-1]
			var path := walk.path if walk.tails[k]==null else walk.tails[k].path
			var way := path[-1]-path[-2]
			out.yaw = lerp_angle(atan2(way.x,way.y),out.yaw,smoothstep(0.,TURN,tau))
			out.clip = "amble"
			out.going = .55*sin(PI*tau/TURN)
			out.u = tau/TURN*.5+_hash(v.id,k)
			return
		var up := left<SIT
		if tau<TURN+SIT or up:
			var u := (tau-TURN)/SIT if not up else left/SIT
			out.clip = "down"
			out.u = u
			out.at = out.at.lerp(s.at,smoothstep(0.,.62,u))
			out.sits = u>.3
			return
		out.at = s.at
		out.sits = true
		if n>1: _company(v,k,t,out,true)
		else:
			var turn := floori((t+60.*_hash(v.id,k,2))/38.)
			var pick := _hash(v.id,turn,3)
			var phones: float = .52*(1.-.8*who.age)
			out.clip = "sit_phone" if pick<phones else "sit_back" if pick<phones+.24 else "sip" if leg.kind=="table" and pick<phones+.55 else "sit"
		out.held = 1. if out.clip=="sit_phone" else 2. if out.clip=="sip" else 0.
		if out.clip!="sit_tell": out.u = beat/Moves.seconds(out.clip)
		return
	match leg.kind:
		"rail": out.clip = "rail"
		"look": out.clip = "stand"
		"talk": out.clip = "hear"
		_:
			var pick := _hash(v.id,k,4)
			out.clip = "phone" if pick<.5*(1.-.7*who.age) else "folded" if pick<.72 else "stand"
	if n>1: _company(v,k,t,out,false)
	if out.clip=="phone": out.held = 1.
	if out.clip not in ["tell","show"]: out.u = beat/Moves.seconds(out.clip)

# Whose turn it is to speak, and what the others do meanwhile.
func _company(v: Visit, k: int, t: float, out: State, sits: bool) -> void:
	var n := v.folk.size()
	var turn := floori(t/6.4)
	var on := fposmod(t,6.4)
	var speaker := int(_hash(v.id,turn,5)*n)%n
	var quiet := _hash(v.id,turn,6)<(.30 if out.going==0. else .52)
	var stands := out.going==0. and out.clip=="hear"
	if sits: out.clip = "sit"
	if quiet:
		if sits and _hash(v.id,turn/5,k)<.2: out.clip = "sit_back"
		return
	out.speaks = speaker==k
	out.looks = speaker if speaker!=k else (k+1+int(_hash(v.id,turn,7)*(n-1)))%n
	if out.speaks and (sits or stands):
		out.clip = "sit_tell" if sits else "tell" if _hash(v.id,turn,8)<.5 else "show"
		out.u = on/Moves.seconds(out.clip)

## Where a visit is about at `t`, before its ways are found: the place they are at or on their way to.
func about(v: Visit, t: float) -> Vector2:
	var out: Array = v.plan[0]
	for row in v.plan: if row[0]<=t: out = row
	return haunts.spots[out[2][0]].at

## Whoever may be there at `t`. Until their ways are found it is not known quite when they go.
func there(t: float) -> Array[Visit]:
	var out: Array[Visit] = []
	for v in visits: if v.from<=t and v.to+(0. if v.ready else 400.)>=t: out.append(v)
	return out
