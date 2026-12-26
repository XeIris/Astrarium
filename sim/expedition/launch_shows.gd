class_name LaunchShows
extends RefCounted

# What the Launch area's screens say, and how each is drawn: the vehicles on the pads, from the flights' own
# data, the day's practice count, the wind against its limits, the vans, the planets and the plan on the
# overlook. LaunchPark hands tell() and paint() on to here.

const S := preload("res://sim/expedition/screens.gd")
## How tall each vehicle stands on its pad, m: the published figures, not checked against a source yet.
const TALL := {"saturnv": 110.6, "falcon9": 70., "starship": 124.}
const COUNT := ["No","One","Two","Three","Four","Five","Six","Seven","Eight","Nine"]
const BACK := Color(.043,.058,.073)
const LINE := Color(.16,.20,.23)
const PALE := Color(.72,.76,.77)
const YELLOW := Color(.93,.72,.33)

## The hour of the day's practice count, and the pad it is for.
const ZERO := 10.
const COUNTED := "pad-b"
## What is done when before it, s. From 38 minutes in it follows a Falcon 9's published count, not checked against a source yet.
const STEPS := [[10800,"The pad clears"],[2280,"Go for propellant load"],[2100,"Kerosene and oxygen begin"],[960,"Oxygen, second stage"],
	[420,"Engines chilled"],[60,"Tanks to flight pressure"],[45,"Go for launch"],[3,"Ignition"],[0,"Held here: this is practice"]]
## Metres a second. Over the first, by the campus's own rule, nobody works on a tower. NASA launches no crew on a
## Falcon 9 when the wind is over the second (30 mph) at the third, 162 ft up; not checked against a source yet.
const GUST := 18.
const CREW := 13.4
const CREW_AT := 49.
## A van's pace on the pads' road, km/h.
const PACE := 40.

# WHAT IS SO

static func short(vehicle: String) -> String:
	return str(Vehicles.get_vehicle(vehicle).name).get_slice(" /",0)

## 2970 as "2 970".
static func figures(v: float) -> String:
	var n := roundi(v)
	return "%d" % n if n<1000 else "%d %03d" % [n/1000,n%1000]

static func _many(n: int) -> String:
	return COUNT[n] if n<COUNT.size() else str(n)

static func _tall(vehicle: String) -> String:
	return "%s m" % ("%.1f" % TALL[vehicle]).trim_suffix(".0")

## Three lines on what stands there.
static func summary(vehicle: String) -> Array:
	var v: Dictionary = Vehicles.get_vehicle(vehicle)
	var first: Dictionary = v.stages[0]
	return ["%s tall, %s t with its tanks full" % [_tall(vehicle),figures(Vehicles.gross_mass(v)/1000.)],
		"%s %s engines" % [_many(first.count),first.engine.name],
		"%.1f MN of thrust as it leaves the pad" % (Vehicles.liftoff_thrust(v)/1e6)]

## How far a pad is from the forecourt, km.
static func away(id: String) -> float:
	return Crescent.map(Crescent.frame("launch")*LaunchPark.VAN).distance_to(Crescent.PADS[id].at)

## Seconds to the practice count's zero, below 0 once it is past. By the afternoon it is tomorrow's.
static func to_zero(hour: float) -> float:
	var left := ZERO-fposmod(hour,24.)
	return (left if left>-3. else left+24.)*3600.

static func clock_(seconds: float) -> String:
	var n := floori(absf(seconds)+1e-3)
	return "%s%02d:%02d:%02d" % ["T-" if seconds>0. else "T+",n/3600,n/60%60,n%60]

static func wind_at(at_ten: float, high: float) -> float:
	return at_ten*pow(maxf(high,1.)/10.,1./7.)

## The sun as it stands over the area: how high, and its bearing, degrees.
static func sun(campus: Campus) -> Vector2:
	var home := (campus._frame.basis*campus.sun_way).normalized()
	var far := Crescent.map(home*1000.)-Crescent.map(Vector3.ZERO)
	return Vector2(rad_to_deg(asin(home.y)),fposmod(rad_to_deg(atan2(far.x,far.y)),360.))

static func compass(bearing: float) -> String:
	return ["N","NNE","NE","ENE","E","ESE","SE","SSE","S","SSW","SW","WSW","W","WNW","NW","NNW"][posmod(roundi(bearing/22.5),16)]

static func tell(show: String, campus: Campus) -> Variant:
	var now := campus.screens.now
	var minute := S.time(now.hour)
	var sky: Dictionary = now.sky
	# What an exhibit's sign says does not change.
	if show.begins_with("ex "): return 1
	match show:
		"pad-a","pad-b","pad-c": return {"id": show, "time": minute}
		"wall": return {"time": minute, "calm": _gust(sky)<GUST}
		"zero": return floori(to_zero(now.hour)+.999)
		"count":
			var left := to_zero(now.hour)
			return {"left": ceilf(left/60.-.001)*60. if absf(left)>600. else floorf(left), "time": minute}
		"wind": return {"time": minute, "wind": snappedf(sky.get("wind",3.),.5), "gust": snappedf(_gust(sky),.5), "from": sky.get("from","SW")}
		"vans": return {"time": minute, "calm": _gust(sky)<GUST}
		"trains":
			return {"time": minute, "rows": S.departures("launch",now.hour,5)}
		"planets": return {"time": minute, "at": campus.table.get_shader_parameter("world"), "n": campus.table.get_shader_parameter("count")}
		"air": return {"time": minute, "sky": sky, "sun": sun(campus).round()}
		"dress": return {"time": minute, "on": now.get("outfit","flight")=="pressure"}
		"plan": return {"time": minute, "calm": _gust(sky)<GUST, "train": Crescent.map(campus._frame*campus.train.transform.origin).snappedf(.05)}
	return 0

static func _gust(sky: Dictionary) -> float:
	return sky.get("gust",sky.get("wind",3.))

# HOW IT IS DRAWN

static func paint(show: String, s: Sheet, d: Variant) -> void:
	if show.begins_with("ex "): _exhibit(s,show.trim_prefix("ex "))
	match show:
		"pad-a","pad-b","pad-c": _craft(s,d)
		"wall": _wall(s,d)
		"zero": _zero(s,d)
		"count": _count(s,d)
		"wind": _wind(s,d)
		"vans": _vans(s,d)
		"trains": _trains(s,d)
		"planets": _planets(s,d)
		"air": _air(s,d)
		"dress": _dress(s,d)
		"plan": _plan(s,d)

static func _head(s: Sheet, title: String, right: String, k := 1.) -> void:
	s.box(Rect2(Vector2.ZERO,s.size),BACK)
	s.words(Vector2(24.,30.)*k,title,roundi(27*k),S.WHITE,-1,700)
	s.words(Vector2(s.size.x-24.*k,30.*k),right,roundi(24*k),S.GREY,1)
	s.rule(Vector2(24.,56.)*k,Vector2(s.size.x-24.*k,56.*k),LINE,2.*k)

# A vehicle from the side, `scale` pixels to a metre, its foot at `foot`.
static func _stack(s: Sheet, vehicle: String, foot: Vector2, scale: float) -> void:
	var v: Dictionary = Vehicles.get_vehicle(vehicle)
	var y := 0.
	for i in v.stages.size():
		var stage: Dictionary = v.stages[i]
		if str(stage.key)=="f9pl": continue
		var half: float = .5*stage.D*scale
		var next: Dictionary = v.stages[i+1] if i+1<v.stages.size() else {}
		var tone := Color(.80,.82,.81) if i%2==0 else Color(.64,.67,.68)
		if vehicle=="starship" and stage.key=="ss": tone = Color(.36,.38,.40)
		var body: float = stage.L
		var last: bool = next.is_empty() or str(next.key)=="f9pl"
		if last or vehicle=="saturnv" and stage.key=="sivb": body *= .62
		s.box(Rect2(foot.x-half,foot.y-(y+body)*scale,2.*half,body*scale-1.),tone)
		if body<stage.L:
			var end: float = (0. if vehicle!="falcon9" else .12*half) if last else .5*next.D*scale
			s.draw_colored_polygon(PackedVector2Array([Vector2(foot.x-half,foot.y-(y+body)*scale),Vector2(foot.x+half,foot.y-(y+body)*scale),
				Vector2(foot.x+end+.5,foot.y-(y+stage.L)*scale),Vector2(foot.x-end-.5,foot.y-(y+stage.L)*scale)]),tone)
		y += stage.L
	# The tower that would pull the crew away.
	if vehicle=="saturnv": s.rule(Vector2(foot.x,foot.y-y*scale),Vector2(foot.x,foot.y-TALL[vehicle]*scale),Color(.80,.82,.81),maxf(1.5,1.2*scale))

# Metres up the side of a drawing.
static func _scale(s: Sheet, x: Vector2, foot: float, scale: float, k: float, words := true) -> void:
	for m: int in [0,50,100]:
		s.rule(Vector2(x.x,foot-m*scale),Vector2(x.y,foot-m*scale),LINE,1.5*k)
		if words: s.words(Vector2(x.x,foot-m*scale-12.*k),"%d m" % m,roundi(18*k),S.GREY)

static func _craft(s: Sheet, d: Dictionary) -> void:
	var pad: Dictionary = Crescent.PADS[d.id]
	var v: Dictionary = Vehicles.get_vehicle(pad.vehicle)
	_head(s,"%s   %s" % [pad.name,short(pad.vehicle)],d.time)
	_scale(s,Vector2(24.,176.),372.,2.35,1.)
	_stack(s,pad.vehicle,Vector2(122.,372.),2.35)
	var rows := [["Height",_tall(pad.vehicle)],["Full tanks",figures(Vehicles.gross_mass(v)/1000.)+" t"],["Thrust",("%.1f MN" % (Vehicles.liftoff_thrust(v)/1e6))],["Thrust to weight","%.2f" % Vehicles.pad_twr(v)]]
	for i in rows.size():
		s.words(Vector2(204.,84.+29.*i),rows[i][0],21,S.GREY)
		s.words(Vector2(446.,84.+29.*i),rows[i][1],22,S.WHITE,1)
	s.words(Vector2(480.,84.),"From the forecourt",20,S.GREY)
	s.words(Vector2(480.,116.),"%.1f km" % away(d.id),30,S.CYAN)
	for k in 4: s.words(Vector2([204.,416.,560.,680.][k],210.),["Stage","Engines","Burns, s","km/s"][k],19,S.GREY,-1 if k==0 else 1)
	s.rule(Vector2(204.,226.),Vector2(680.,226.),LINE)
	var y := 248.
	for i in v.stages.size():
		var stage: Dictionary = v.stages[i]
		if stage.engine==null: continue
		var flow: float = float(stage.engine.thrustVac)*stage.count/(float(stage.engine.ispVac)*9.80665)
		if stage.has("vacEngine"): flow += float(stage.vacEngine.thrustVac)*stage.vacCount/(float(stage.vacEngine.ispVac)*9.80665)
		s.words(Vector2(204.,y),str(stage.name).get_slice(" \"",0),21,S.WHITE)
		s.words(Vector2(416.,y),str(int(stage.count)+int(stage.get("vacCount",0))),21,PALE,1)
		s.words(Vector2(560.,y),figures(float(stage.prop)/flow),21,PALE,1)
		s.words(Vector2(680.,y),"%.1f" % (Vehicles.stage_delta_v(v,i)/1000.),21,S.CYAN,1)
		y += 30.
	s.words(Vector2(204.,372.),"In a vacuum, all of it burnt",18,S.GREY)

static func _wall(s: Sheet, d: Dictionary) -> void:
	_head(s,"On the pads",d.time,1.5)
	var i := 0
	for id: String in Crescent.PADS:
		var pad: Dictionary = Crescent.PADS[id]
		var v: Dictionary = Vehicles.get_vehicle(pad.vehicle)
		var x := 36.+500.*i
		s.box(Rect2(x,108.,484.,540.),Color(.066,.087,.106),10.)
		_scale(s,Vector2(x+16.,x+196.),622.,3.7,1.35)
		_stack(s,pad.vehicle,Vector2(x+142.,622.),3.7)
		s.words(Vector2(x+214.,148.),pad.name,44,S.WHITE,-1,700)
		s.words(Vector2(x+214.,194.),short(pad.vehicle).replace(" Block 5",""),32,S.CYAN)
		var first: Dictionary = v.stages[0]
		var rows := [["Height",_tall(pad.vehicle)],["Mass",figures(Vehicles.gross_mass(v)/1000.)+" t"],["Thrust","%.1f MN" % (Vehicles.liftoff_thrust(v)/1e6)],["Engines","%d %s" % [first.count,str(first.engine.name).replace(" 1D","")]],["Fuel",str(first.engine.prop).get_slice("/",0).replace("RP-1","Kerosene").replace("CH4","Methane")],["Away","%.1f km" % away(id)]]
		for j in rows.size():
			s.words(Vector2(x+214.,250.+52.*j),rows[j][0],25,S.GREY)
			s.words(Vector2(x+468.,250.+52.*j),rows[j][1],27,S.WHITE,1)
		var calm: bool = d.calm
		s.box(Rect2(x+214.,572.,254.,56.),S.GREEN if calm else S.ORANGE,8.)
		s.words(Vector2(x+341.,600.),"On the pad" if calm else "Towers shut",29,BACK,0,700)
		i += 1

static func _zero(s: Sheet, left: int) -> void:
	s.box(Rect2(Vector2.ZERO,s.size),Color(.03,.034,.04))
	s.words(Vector2(34.,s.size.y*.5-26.),"Practice count",40,PALE,-1,600)
	s.words(Vector2(34.,s.size.y*.5+34.),"%s, zero at %s" % [Crescent.PADS[COUNTED].name,S.time(ZERO)],34,S.GREY)
	# Figures that keep their places as they change.
	var text := clock_(left)
	var x := 440.
	for c in text:
		var wide := 38. if c==":" else 74.
		s.words(Vector2(x+.5*wide,s.size.y*.5+(2. if c!=":" else -8.)),c,128,YELLOW,0,600)
		x += wide

static func _count(s: Sheet, d: Dictionary) -> void:
	_head(s,"Practice count, %s" % Crescent.PADS[COUNTED].name,d.time)
	var next := STEPS.size()-1
	for i in range(STEPS.size()-1,-1,-1):
		if d.left>=STEPS[i][0]: next = i
	if d.left<0.: next = STEPS.size()
	for i in STEPS.size():
		var y := 80.+33.5*i
		var step: Array = STEPS[i]
		if i==next: s.box(Rect2(14.,y-16.,s.size.x-28.,32.),Color(.12,.17,.20),6.)
		var tone := S.GREY if i<next else (S.WHITE if i==next else PALE)
		s.words(Vector2(30.,y),S.time(ZERO-step[0]/3600.) if step[0]%60==0 else "09:59",22,tone)
		s.words(Vector2(212.,y),clock_(step[0]) if step[0]>0 else "Zero",20,S.CYAN if i>=next else S.GREY,1)
		s.words(Vector2(240.,y),step[1],23,tone,-1,600 if i==next else 500)
		if i<next: s.path(PackedVector2Array([Vector2(652.,y),Vector2(659.,y+7.),Vector2(673.,y-8.)]),S.GREEN,3.)
		elif i==next and i<STEPS.size()-1:
			var left: float = d.left-step[0]
			s.words(Vector2(680.,y),"in %d min" % ceili(left/60.) if left>60. else "now",22,YELLOW,1)

static func _wind(s: Sheet, d: Dictionary) -> void:
	_head(s,"Wind up the towers",d.time)
	var o := Vector2(82.,352.)
	var px := Vector2(16.4,2.15)
	for m: int in [0,50,100]:
		s.rule(Vector2(o.x,o.y-m*px.y),Vector2(o.x+24.*px.x,o.y-m*px.y),LINE)
		s.words(Vector2(o.x-10.,o.y-m*px.y),"%d m" % m,18,S.GREY,1)
	for v: int in [0,5,10,15,20]: s.words(Vector2(o.x+v*px.x,o.y+20.),str(v),18,S.GREY,0)
	s.words(Vector2(o.x+23.4*px.x,o.y+20.),"m/s",18,S.GREY,0)
	# The two limits.
	s.draw_dashed_line(Vector2(o.x+GUST*px.x,o.y),Vector2(o.x+GUST*px.x,84.),S.ORANGE,2.5,8.)
	var at := Vector2(o.x+CREW*px.x,o.y-CREW_AT*px.y)
	s.ring(at,8.,YELLOW,3.)
	var steady := PackedVector2Array()
	var gusts := PackedVector2Array()
	for i in 41:
		var h := 2.+3.1*i
		steady.append(o+Vector2(minf(wind_at(d.wind,h),24.)*px.x,-h*px.y))
		gusts.append(o+Vector2(minf(wind_at(d.gust,h),24.)*px.x,-h*px.y))
	if d.gust>d.wind+.2: s.path(gusts,Color(S.CYAN,.45),2.)
	s.path(steady,S.CYAN,4.)
	s.words(Vector2(500.,92.),"%s m/s" % str(d.wind).trim_suffix(".0"),36,S.WHITE)
	s.words(Vector2(500.,124.),"from the %s at 10 m" % d.from,20,S.GREY)
	s.words(Vector2(500.,152.),"%.1f at 49 m" % wind_at(d.wind,CREW_AT),20,S.GREY)
	s.ring(Vector2(509.,205.),7.,YELLOW,3.)
	s.passage(Vector2(526.,193.),"Falcon 9 with a crew: 13.4 at 49 m",166.,19,PALE)
	s.rule(Vector2(502.,277.),Vector2(518.,277.),S.ORANGE,3.)
	s.passage(Vector2(526.,265.),"Gusts of 18: off the towers",166.,19,PALE)
	var fine: bool = d.gust<GUST and wind_at(d.wind,CREW_AT)<CREW
	s.box(Rect2(500.,332.,180.,42.),S.GREEN if fine else S.ORANGE,7.)
	s.words(Vector2(590.,353.),"Within both" if fine else "Over a limit",23,BACK,0,700)

# The launch island and what is on it, `k` pixels to a km, with `mid` km at `at`.
static func _isle(s: Sheet, at: Vector2, mid: Vector2, k: float, land: Color, ink: Color, road: Color) -> Dictionary:
	var to := func(km: Vector2) -> Vector2: return at+Vector2(km.x-mid.x,mid.y-km.y)*k
	var coast := PackedVector2Array()
	for i in Crescent.COASTS[1].size()/2: coast.append(to.call(Vector2(Crescent.COASTS[1][2*i],Crescent.COASTS[1][2*i+1])))
	s.draw_colored_polygon(coast,land)
	coast.append(coast[0])
	s.path(coast,ink,2.)
	var out := {"here": to.call(Crescent.map(Crescent.frame("launch")*LaunchPark.VAN)), "to": to}
	for id: String in Crescent.PADS:
		out[id] = to.call(Crescent.PADS[id].at)
		s.path(PackedVector2Array([out.here,out[id]]),road,3.)
	return out

static func _vans(s: Sheet, d: Dictionary) -> void:
	_head(s,"Vans to the pads",d.time)
	var map := _isle(s,Vector2(112.,226.),Vector2(-1.,-3.6),25.,Color(.13,.17,.17),Color(.30,.36,.37),Color(.45,.40,.26))
	for id: String in Crescent.PADS:
		s.dot(map[id],7.,YELLOW)
		s.words(map[id]+Vector2(12.,0.),str(Crescent.PADS[id].name).right(1),20,S.WHITE,-1,700)
	s.dot(map.here,8.,S.ORANGE)
	s.dot(map.here,3.5,S.WHITE)
	var minutes := int(str(d.time).get_slice(":",1))
	s.words(Vector2(226.,92.),"The next leaves in",22,S.GREY)
	s.words(Vector2(680.,92.),"%d min" % (60-minutes),32,S.WHITE,1,700)
	for k in 3: s.words(Vector2([226.,520.,680.][k],138.),["To","km","min"][k],19,S.GREY,-1 if k==0 else 1)
	s.rule(Vector2(226.,154.),Vector2(680.,154.),LINE)
	var i := 0
	for id: String in Crescent.PADS:
		var y := 180.+38.*i
		s.words(Vector2(226.,y),"%s, %s" % [Crescent.PADS[id].name,short(Crescent.PADS[id].vehicle).replace(" Block 5","")],23,S.WHITE)
		s.words(Vector2(520.,y),"%.1f" % away(id),23,PALE,1)
		s.words(Vector2(680.,y),str(ceili(away(id)/PACE*60.)),23,PALE,1)
		i += 1
	s.passage(Vector2(226.,304.),"On the hour from the bay by the gate, and whenever a crew is ready." if d.calm else "The wind is over 18 m/s. Vans run, but nobody goes up a tower.",450.,21,S.GREY if d.calm else S.ORANGE)

static func _trains(s: Sheet, d: Dictionary) -> void:
	_head(s,"Trains from Launch",d.time)
	for i: int in d.rows.size():
		var y := 90.+60.*i
		var row: Array = d.rows[i]
		var left := roundi(row[0]*60.)-(int(str(d.time).get_slice(":",0))*60+int(str(d.time).get_slice(":",1)))
		s.words(Vector2(26.,y),S.time(row[0]),30,S.WHITE if i==0 else PALE,-1,700)
		s.words(Vector2(136.,y-11.),Crescent.STOPS[row[1][0]].name,24,S.WHITE if i==0 else PALE)
		s.words(Vector2(136.,y+14.),"then "+Crescent.STOPS[row[1][1]].name,19,S.GREY)
		s.words(Vector2(680.,y),"%d min" % posmod(left,1440),26,YELLOW if i==0 else S.GREY,1)
		if i<d.rows.size()-1: s.rule(Vector2(24.,y+31.),Vector2(680.,y+31.),LINE,1.5)

static func _planets(s: Sheet, d: Dictionary) -> void:
	_head(s,"The planets from here",d.time)
	if d.at==null or d.n==null or int(d.n)<3: return
	var at: PackedVector3Array = d.at
	var earth := Vector2(at[2].x,at[2].y)
	# Seen from the north, each ring drawn as the root of its distance so that all eight fit.
	var c := Vector2(152.,226.)
	s.dot(c,7.,YELLOW)
	for i in mini(int(d.n),8):
		var p := Vector2(at[i].x,at[i].y)
		var r := 15.*sqrt(p.length()/.39)
		s.ring(c,r,LINE,1.5)
		var here := c+Vector2(p.x,-p.y).normalized()*r
		s.dot(here,6. if i>3 else 5.,Color(Campus.TINTS[i]))
		if i==2: s.ring(here,9.,S.WHITE,2.)
	for k in 3: s.words(Vector2([412.,592.,680.][k],84.),["From the sun","AU","By light"][k],19,S.GREY,-1 if k==0 else 1)
	var row := 0
	for i in mini(int(d.n),8):
		if i==2: continue
		var y := 114.+37.5*row
		var g := Vector2(at[i].x,at[i].y)-earth
		var side := rad_to_deg(angle_difference(atan2(-earth.y,-earth.x),atan2(g.y,g.x)))
		s.dot(Vector2(312.,y),6.,Color(Campus.TINTS[i]))
		s.words(Vector2(326.,y),Campus.PLANETS[i],22,S.WHITE)
		# East of the sun a planet is up after it has set.
		s.words(Vector2(412.,y),"%d° %s" % [roundi(absf(side)),"evening" if side>0. else "morning"],19,S.GREY)
		s.words(Vector2(592.,y),"%.2f" % g.length(),22,PALE,1)
		var minutes := g.length()*8.3168
		s.words(Vector2(680.,y),"%d min" % roundi(minutes) if minutes<100. else "%.1f h" % (minutes/60.),22,S.CYAN,1)
		row += 1

static func _air(s: Sheet, d: Dictionary) -> void:
	_head(s,"Weather and light",d.time,1.5)
	var sky: Dictionary = d.sky
	s.words(Vector2(36.,150.),sky.get("name","Fair"),56,S.WHITE,-1,700)
	var wind: float = sky.get("wind",3.)
	var rows := [["Air","%d °C" % roundi(sky.get("temp",14.))],["Wind at 10 m","%d m/s from %s" % [roundi(wind),sky.get("from","SW")]],["At the top of Pad C","%d m/s" % roundi(wind_at(wind,TALL.starship))],
		["Rain","%.1f mm/h" % sky.rain if sky.get("rain",0.)>0. else "None"],["Cloud","%d%%" % roundi(100.*sky.get("cover",.3))]]
	for i in rows.size():
		s.words(Vector2(36.,234.+62.*i),rows[i][0],30,S.GREY)
		s.words(Vector2(690.,234.+62.*i),rows[i][1],32,S.WHITE,1)
		s.rule(Vector2(36.,264.+62.*i),Vector2(690.,264.+62.*i),LINE)
	# The sun over the horizon, from north round by east to north.
	var r := Rect2(790.,130.,730.,300.)
	var high := func(up: float) -> float: return r.end.y-r.size.y*up/60.
	for up: int in [0,30,60]:
		s.rule(Vector2(r.position.x,high.call(up)),Vector2(r.end.x,high.call(up)),LINE)
		s.words(Vector2(r.position.x,high.call(up)-18.),"%d°" % up,24,S.GREY)
	for k in 9: s.words(Vector2(r.position.x+r.size.x*k/8.,r.end.y+28.),["N","NE","E","SE","S","SW","W","NW","N"][k],26,S.GREY,0)
	var up: float = d.sun.x
	var at := Vector2(r.position.x+r.size.x*d.sun.y/360.,high.call(clampf(up,-6.,60.)))
	s.dot(at,30.,Color(1.,.78,.42,.18))
	s.dot(at,17.,Color(1.,.80,.46))
	# Which way each pad lies along the same horizon.
	var here := Crescent.map(Crescent.frame("launch")*LaunchPark.VAN)
	for id: String in Crescent.PADS:
		var way: Vector2 = Crescent.PADS[id].at-here
		var x := r.position.x+r.size.x*fposmod(rad_to_deg(atan2(way.x,way.y)),360.)/360.
		s.rule(Vector2(x,r.end.y),Vector2(x,r.end.y-34.),S.CYAN,5.)
		s.words(Vector2(x,r.end.y-54.),str(Crescent.PADS[id].name).right(1),28,S.CYAN,0,700)
	s.words(Vector2(790.,530.),"Sun",30,S.GREY)
	s.words(Vector2(1520.,530.),"%d° up in the %s" % [roundi(up),compass(d.sun.y)] if up>-.5 else "Down",32,S.WHITE,1)
	s.words(Vector2(790.,592.),"A metre stick throws",30,S.GREY)
	s.words(Vector2(1520.,592.),"%.1f m of shadow" % (1./tan(deg_to_rad(up))) if up>2. else "No shadow",32,S.WHITE,1)

static func _dress(s: Sheet, d: Dictionary) -> void:
	_head(s,"Pressure suit",d.time)
	var steps := ["Cooling garment and cap","Legs, then boots","Arms and head up through the rings","Waist ring shut, and locked","Gloves locked, left then right","Helmet locked, visor down","Leak check, five minutes in the chair"]
	for i in steps.size():
		var y := 86.+38.*i
		var done: bool = d.on and i<6
		var r := Rect2(30.,y-12.,24.,24.)
		s.box(r,S.GREEN if done else Color(.13,.17,.20),4.)
		if done: s.path(PackedVector2Array([Vector2(36.,y),Vector2(41.,y+6.),Vector2(49.,y-7.)]),BACK,3.5)
		s.words(Vector2(72.,y),steps[i],25,S.WHITE if done or not d.on and i==0 or d.on and i==6 else PALE)
	s.rule(Vector2(24.,350.),Vector2(s.size.x-24.,350.),LINE)
	s.words(Vector2(30.,380.),"On you, helmet and all" if d.on else "On its stand by the mirror",23,YELLOW)

static var _shore: Array[PackedVector2Array] = []

# The board at the overlook: the whole island, and what stands across the water.
static func _plan(s: Sheet, d: Dictionary) -> void:
	s.box(Rect2(Vector2.ZERO,s.size),S.PAPER)
	const K := 19.4
	var to := func(km: Vector2) -> Vector2: return Vector2(26.+(km.x+19.2)*K,600.-(km.y+11.6)*K)
	var frame := Rect2(20.,20.,460.,s.size.y-40.)
	s.box(frame,S.SEA)
	if _shore.is_empty():
		for i in Crescent.COASTS.size():
			var out := PackedVector2Array()
			for j in Crescent.COASTS[i].size()/2: out.append(to.call(Vector2(Crescent.COASTS[i][2*j],Crescent.COASTS[i][2*j+1])))
			_shore.append(out)
		for id: String in Crescent.stops():
			var line := Crescent.leg(id)
			var out := PackedVector2Array()
			for j in 61: out.append(to.call(Crescent.map(line.place(line.length*j/60.))))
			_shore.append(out)
	for i in _shore.size():
		if i<Crescent.COASTS.size():
			s.draw_colored_polygon(_shore[i],S.LAND)
			s.path(_shore[i]+PackedVector2Array([_shore[i][0]]),Color(.55,.54,.47),1.6)
		else: s.path(_shore[i],S.INK,4.)
	var here: Vector2 = to.call(Crescent.map(Crescent.frame("launch")*LaunchPark.ROSE))
	for id: String in Crescent.PADS:
		var p: Vector2 = to.call(Crescent.PADS[id].at)
		s.path(PackedVector2Array([here,p]),S.ORANGE,2.)
		s.dot(p,7.,S.ORANGE)
		s.words(p+Vector2(11.,0.),str(Crescent.PADS[id].name).right(1),21,S.INK,-1,700)
	for id: String in Crescent.stops():
		var p: Vector2 = to.call(Crescent.map(Crescent.frame(id)*Crescent.DOCK))
		s.dot(p,6.,S.INK)
		s.dot(p,2.5,S.PAPER)
		if id=="launch": continue
		var by: Array = {"terrace": [12.,-10.,-1], "research": [-13.,-2.,1], "trade": [-22.,41.,-1], "air": [11.,2.,-1]}.get(id,[0.,21.,0])
		s.words(p+Vector2(by[0],by[1]),Crescent.STOPS[id].name,18,S.INK,by[2],700)
	var train: Vector2 = to.call(d.train)
	s.dot(train,6.,S.PAPER)
	s.dot(train,4.,S.ORANGE)
	s.ring(here,12.,S.ORANGE,3.5)
	s.words(here+Vector2(-13.,-20.),"You are here",20,S.INK,1,700)
	s.words(Vector2(50.,70.),"N",22,S.INK,0,700)
	s.path(PackedVector2Array([Vector2(43.,42.),Vector2(50.,32.),Vector2(57.,42.)]),S.INK,3.)
	s.rule(Vector2(50.,56.),Vector2(50.,34.),S.INK,3.)
	s.rule(Vector2(40.,586.),Vector2(40.+5.*K,586.),S.INK,3.)
	s.words(Vector2(48.+5.*K,586.),"5 km",18,S.INK)
	# The right of it: each vehicle to one scale.
	s.words(Vector2(516.,48.),"What you are looking at",30,S.INK,-1,700)
	s.words(Vector2(s.size.x-28.,48.),d.time,24,S.INK,1)
	var base := 424.
	s.rule(Vector2(516.,base),Vector2(s.size.x-28.,base),S.INK,2.5)
	var i := 0
	for id: String in Crescent.PADS:
		var x := 516.+216.*i
		var pad: Dictionary = Crescent.PADS[id]
		_print(s,pad.vehicle,Vector2(x+34.,base),2.45)
		s.words(Vector2(x+66.,base-124.),pad.name,27,S.INK,-1,700)
		s.words(Vector2(x+66.,base-90.),short(pad.vehicle).replace(" Block 5",""),21,S.INK)
		s.words(Vector2(x+66.,base-60.),_tall(pad.vehicle)+" tall",19,S.INK)
		s.words(Vector2(x+66.,base-32.),"%.1f km off" % away(id),19,Color(.66,.28,.09))
		i += 1
	s.passage(Vector2(516.,448.),"Vans leave from the bay by the gate on the hour, and when a crew is ready. The next is in %d minutes." % (60-int(str(d.time).get_slice(":",1))) if d.calm
		else "It is blowing over 18 m/s. The towers are shut until it drops.",620.,22,S.INK)
	s.passage(Vector2(516.,526.),"Before a launch everyone is out of the way: 1.8 km from pads A and C, and 0.8 km from B. You are further off than that here.",620.,22,S.INK)

# The same outline in one ink.
static func _print(s: Sheet, vehicle: String, foot: Vector2, scale: float) -> void:
	var v: Dictionary = Vehicles.get_vehicle(vehicle)
	var y := 0.
	for i in v.stages.size():
		var stage: Dictionary = v.stages[i]
		if str(stage.key)=="f9pl": continue
		var last: bool = i==v.stages.size()-1 or str(v.stages[i+1].key)=="f9pl"
		var half: float = .5*stage.D*scale
		var body: float = stage.L*(.62 if last else 1.)
		s.box(Rect2(foot.x-half,foot.y-(y+body)*scale,2.*half,body*scale-1.5),S.INK)
		if last: s.draw_colored_polygon(PackedVector2Array([Vector2(foot.x-half,foot.y-(y+body)*scale),Vector2(foot.x+half,foot.y-(y+body)*scale),Vector2(foot.x,foot.y-(y+stage.L)*scale)]),S.INK)
		y += stage.L
	if vehicle=="saturnv": s.rule(Vector2(foot.x,foot.y-y*scale),Vector2(foot.x,foot.y-TALL[vehicle]*scale),S.INK,2.)

# THE ROCKET GARDEN'S SIGNS

## What stands in the rocket garden (LaunchYard.SHOWN): its name, what it was, what it did. An engine has a row
## in Vehicles.ENGINES to give the figures. `shape` is its side from the foot up, half as wide as it is, m.
## The dates and sizes here have not been checked against a source yet.
const EXHIBITS := {
	"redstone": {"name": "Mercury-Redstone", "was": "25.4 m tall. Flew people in 1961", "did": ["It put Alan Shepard into space on 5 May 1961, for fifteen minutes. Its engine gave 347 kN, too little to reach orbit.","The tower on top would have pulled the capsule clear had the rocket failed."],
		"shape": [.60,0.,.60,.4,.89,.4,.89,17.1,.94,17.5,.41,19.2,.36,20.4,.17,20.5,.06,23.4,.19,23.5,.19,24.9,.04,25.4], "fins": [1.6,2.4]},
	"falcon1": {"name": "Falcon 1", "was": "21.3 m tall, 1.7 m across. Flew 2006 to 2009", "did": ["On 28 September 2008, at its fourth try, it became the first privately developed rocket on liquid fuel to reach orbit.","It left from Omelek, an island of three hectares in the Pacific."],
		"shape": [.42,0.,.12,.6,.84,.6,.84,17.3,.76,17.6,.76,19.6,.56,20.7,.12,21.3]},
	"electron": {"name": "Electron", "was": "18 m tall, 1.2 m across. First flew in 2017", "did": ["Its body is carbon fibre, and the pumps of its nine engines are turned by electric motors.","It takes satellites of a few hundred kilograms up from New Zealand. It first reached orbit in January 2018."],
		"shape": [.50,0.,.50,.34,.60,.36,.60,15.6,.55,16.7,.27,17.75,.03,18.]},
	"goddard": {"name": "Goddard's rocket", "was": "The first to fly on liquid fuel, 16 March 1926", "did": ["Robert Goddard burnt petrol and liquid oxygen. It flew for two and a half seconds, 12.5 m up, and came down 56 m away in a cabbage field.","Its motor is at the top. He thought that it would fly steadier for being pulled."],
		"shape": []},
	"f1": {"name": "F-1", "was": "Five of them lifted the Saturn V", "engine": "F1", "did": ["The most powerful engine on liquid fuel, of those with one chamber, that has flown. It first did on 9 November 1967."]},
	"rs25": {"name": "RS-25", "was": "Three to a Space Shuttle", "engine": "RS25", "did": ["It flew on all 135 Shuttle missions from 1981, and since 2022 on the SLS. The same engines were flown again and again."]},
	"j2": {"name": "J-2", "was": "Upper stages of the Saturn V", "engine": "J2", "did": ["It could be lit again in space: once to reach orbit, once more to leave for the Moon. It first flew in 1966."]},
	"raptor": {"name": "Raptor 3", "was": "33 of them lift Starship", "engine": "RAPTOR3", "did": ["All of its fuel and oxygen goes through its pumps' turbines first, then the chamber. Its pipes are inside its walls."]},
	"merlin": {"name": "Merlin 1D", "was": "Nine of them lift a Falcon 9", "engine": "MERLIN1D", "did": ["It throttles down to 57%, and is lit again to land the stage it flew with. It first flew in 2013."]},
	"sivb": {"name": "S-IVB", "was": "17.8 m long, 6.6 m across. Third stage of the Saturn V", "did": ["Its one J-2 burnt twice: to reach orbit, and to send three people to the Moon.","From Apollo 13 on, each spent stage was steered into the Moon, to shake the seismometers left there."],
		"shape": [1.,0.,.25,2.,.25,2.8,3.02,4.1,3.3,4.2,3.3,17.7,3.1,17.8], "lies": true},
	"capsule": {"name": "Apollo command module", "was": "3.9 m across and 3.2 m tall. Three people", "did": ["The only part of a Saturn V that came home. It met the air at 11 km/s, and its brown shield burnt away to carry off the heat.","Nine crews went to the Moon in one."],
		"shape": [.3,0.,1.76,.36,1.95,.56,1.93,.68,.42,2.92,.42,3.18,.3,3.23]},
}

static func _exhibit(s: Sheet, id: String) -> void:
	var it: Dictionary = EXHIBITS[id]
	const RUST := Color(.62,.25,.08)
	s.box(Rect2(Vector2.ZERO,s.size),S.PAPER)
	s.words(Vector2(26.,44.),it.name,40,S.INK,-1,700)
	s.words(Vector2(26.,86.),it.was,22,RUST)
	s.rule(Vector2(26.,108.),Vector2(s.size.x-26.,108.),S.INK,2.)
	var y := 126.
	if it.has("engine"):
		var e: Dictionary = Vehicles.ENGINES[it.engine]
		var kn := func(n: float) -> String: return "%s kN" % figures(n/1000.)
		var burnt := str(e.prop).replace("RP-1","kerosene").replace("LH2","liquid hydrogen").replace("CH4","liquid methane").replace("/LOX"," and oxygen")
		for row: Array in [["Thrust at sea level" if e.ispSL>205. else "Thrust in a vacuum",kn.call(e.thrustVac*e.ispSL/e.ispVac if e.ispSL>205. else e.thrustVac)],["Burns","%s kg a second" % figures(e.thrustVac/(e.ispVac*9.80665))],["Specific impulse, vacuum","%d s" % roundi(e.ispVac)],["Across the bell","%.2f m" % e.exitD]]:
			s.words(Vector2(26.,y+12.),row[0],21,S.INK)
			s.words(Vector2(430.,y+12.),row[1],22,S.INK,1,700)
			y += 31.
		s.words(Vector2(26.,y+12.),burnt.capitalize().to_lower().left(1).to_upper()+burnt.substr(1),21,RUST)
		y += 40.
		s.passage(Vector2(26.,y),it.did[0],s.size.x-52.,21,S.INK)
		_bell(s,e,Vector2(548.,262.))
		return
	for line: String in it.did: y += s.passage(Vector2(26.,y),line,400.,21,S.INK)+14.
	var base := 366.
	var shape: Array = it.shape
	var foot := Vector2(560.,base)
	if shape.is_empty():
		_nell(s,Vector2(548.,base),66.)
		_somebody(s,Vector2(632.,base),66.)
	elif it.has("lies"):
		var k := 11.
		var line := PackedVector2Array()
		for side: float in [1.,-1.]:
			for i in shape.size()/2:
				var j: int = i if side>0. else shape.size()/2-1-i
				line.append(Vector2(438.+shape[2*j+1]*k,base-3.9*k-side*shape[2*j]*k))
		s.draw_colored_polygon(line,S.INK)
		for x: float in [5.5,15.5]: s.box(Rect2(438.+x*k-6.,base-1.2*k,12.,1.2*k),S.INK)
		_somebody(s,Vector2(424.,base),k)
	else:
		var tall: float = shape[-1]
		var k := minf(240./tall,30.)
		var line := PackedVector2Array()
		for side: float in [1.,-1.]:
			for i in shape.size()/2:
				var j: int = i if side>0. else shape.size()/2-1-i
				line.append(foot+Vector2(side*shape[2*j],-shape[2*j+1])*k)
		s.draw_colored_polygon(line,S.INK)
		if it.has("fins"): s.draw_colored_polygon(PackedVector2Array([foot+Vector2(-it.fins[0],0.)*k,foot+Vector2(it.fins[0],0.)*k,foot+Vector2(it.fins[0],-1.05)*k,foot+Vector2(.85,-it.fins[1])*k,foot+Vector2(-.85,-it.fins[1])*k,foot+Vector2(-it.fins[0],-1.05)*k]),S.INK)
		_somebody(s,Vector2(foot.x+maxf(2.4*k,34.),base),k)
	s.rule(Vector2(430. if it.has("lies") else 470.,base+1.),Vector2(s.size.x-22.,base+1.),S.INK,2.)

# Somebody of 1.7 m, to show how big the rest is.
static func _somebody(s: Sheet, foot: Vector2, k: float) -> void:
	const RUST := Color(.62,.25,.08)
	s.dot(foot-Vector2(0.,1.58*k),maxf(.12*k,1.6),RUST)
	s.box(Rect2(foot.x-.2*k,foot.y-1.42*k,.4*k,.72*k),RUST,.08*k)
	s.box(Rect2(foot.x-.14*k,foot.y-.76*k,.28*k,.76*k),RUST)

# An engine's bell against somebody beside it.
static func _bell(s: Sheet, e: Dictionary, base: Vector2) -> void:
	var k := minf(120./(1.5*e.exitD),46.)
	var half: float = .5*e.exitD*k
	var line := PackedVector2Array()
	for side: float in [1.,-1.]:
		for i in 9:
			var t := (i if side>0. else 8-i)/8.
			line.append(base+Vector2(side*half*(1.-.78*(.62*t**1.75+.38*t)),-1.05*e.exitD*k*t))
	s.draw_colored_polygon(line,S.INK)
	var top: float = base.y-1.05*e.exitD*k
	s.box(Rect2(base.x-.26*half,top-.36*e.exitD*k,.52*half,.36*e.exitD*k+1.),S.INK,3.)
	_somebody(s,Vector2(base.x+half+maxf(.5*k,14.),base.y),k)
	s.rule(Vector2(base.x-half-16.,base.y+1.),Vector2(minf(base.x+half+k+16.,s.size.x-20.),base.y+1.),S.INK,2.)

# Goddard's, which is pipes: its frame, its motor over it and its tanks inside.
static func _nell(s: Sheet, foot: Vector2, k: float) -> void:
	for side: float in [-1.,1.]:
		s.rule(foot+Vector2(side*.70,0.)*k,foot+Vector2(side*.16,-2.05)*k,S.GREY,2.5)
		s.rule(foot+Vector2(side*.17,-1.3)*k,foot+Vector2(side*.17,-3.4)*k,S.INK,2.)
	s.rule(foot+Vector2(-.52,-.7)*k,foot+Vector2(.52,-.7)*k,S.GREY,2.)
	for r: Array in [[-3.42,.45,.045],[-1.6,.5,.062],[-1.02,.55,.062]]: s.box(Rect2(foot.x-r[2]*k,foot.y+r[0]*k,2.*r[2]*k,r[1]*k),S.INK)
	s.rule(foot+Vector2(-.17,-3.4)*k,foot+Vector2(.17,-3.4)*k,S.INK,2.)
