extends RefCounted

# What the Academic area's screens say: the course's own lessons, one to a lecture, the sky over the planetarium as
# the campus's sun and clock have it, and the Moon's map on the atlas.

## When a lecture begins, and the shows under the dome, h. A lecture lasts 50 minutes and a show 30.
const LECTURES := [9.,11.,14.,16.]
const STARS := [10.,13.,17.,20.,21.5]
const LASTS := 50./60.
const SHOW := .5
## The sidereal time, degrees, when the campus's day begins at 06:24: at 28.6 N the sun stands 15.6 degrees up in the
## east-north-east (Campus.SUN), so its declination is 18.1 and it is 5 h 27 min short of noon, which is late July's.
const TURN := 47.3
const START := 6.4
const NORTH := 28.6

const DEEP := Color(.043,.063,.082)
const CARD := Color(.075,.105,.130)
const SAND := Color(.86,.80,.68)
## Named places on the Moon (IAU): latitude and longitude east, and whether a crew has landed there.
const MOON := [["Mare Imbrium",32.8,-15.6],["Mare Serenitatis",28.,17.5],["Mare Tranquillitatis",8.5,31.4],["Oceanus Procellarum",18.4,-57.4],["Mare Crisium",17.,59.1],["Mare Nubium",-21.3,-16.6],
	["Mare Orientale",-19.4,-92.8],["Tycho",-43.3,-11.2],["Mare Moscoviense",27.3,147.9],["Tsiolkovskiy",-20.4,129.1],["Apollo basin",-36.1,-151.8]]
const LANDED := [["11",.674,23.473],["12",-3.012,-23.422],["14",-3.645,-17.471],["15",26.132,3.634],["16",-8.973,15.5],["17",20.191,30.772]]

static func sidereal(hour: float) -> float:
	return fposmod(TURN+15.0411*(hour-START),360.)

## The lectures from `hour` on, the one being given first: {at, on, module, lesson}.
static func lectures(hour: float, count: int) -> Array:
	return _slots(hour,LECTURES,LASTS,count).map(func(s: Array) -> Dictionary:
		var row: Dictionary = Lessons.find_lesson(Lessons.LESSON_ORDER[posmod(s[1],Lessons.LESSON_ORDER.size())].key)
		return {"at": s[0], "on": s[0]<=hour, "module": row.module, "lesson": row.lesson})

# The next `count` of what comes at `times` each day and `lasts` hours: [when, how many there were before].
static func _slots(hour: float, times: Array, lasts: float, count: int) -> Array:
	var out := []
	var day := floori(hour/24.)
	while out.size()<count:
		for k in times.size():
			if out.size()<count and 24.*day+times[k]+lasts>hour: out.append([24.*day+times[k],day*times.size()+k])
		day += 1
	return out

static func tell(show: String, campus: Campus, on: Academy) -> Variant:
	var hour: float = campus.screens.now.hour
	var clock := Screens.time(hour)
	if show.begins_with("acad_part"):
		var part := int(show.trim_prefix("acad_part"))
		# When each lesson of this part is given next.
		var when := {}
		for row: Dictionary in lectures(hour,Lessons.LESSON_ORDER.size()):
			if row.module==Lessons.MODULES[part]: when[row.lesson.id] = [row.at,row.on]
		return {"part": part, "when": when, "day": floori(hour/24.)}
	match show:
		"acad_board","acad_today":
			var out := {"time": clock, "rows": _rows(lectures(hour,4)), "stars": _slots(hour,STARS,SHOW,2).map(func(s: Array) -> String: return "Now" if s[0]<=hour else Screens.time(s[0]))}
			if show=="acad_today": out.merge({"sky": campus.screens.now.sky, "trains": Screens.departures("terrace",hour,2).map(func(r: Array) -> Array: return [Screens.time(r[0]),Crescent.STOPS[r[1][0]].name])})
			return out
		"acad_stage":
			var row: Dictionary = lectures(hour,1)[0]
			var steps: Array = row.lesson.steps.map(func(s: Dictionary) -> String: return _plain(s.title))
			return {"time": clock, "at": Screens.time(row.at), "on": row.on, "part": row.module.title, "title": row.lesson.title, "goal": _plain(row.lesson.goal), "steps": steps,
				"step": clampi(floori((hour-row.at)/LASTS*steps.size()),0,steps.size()-1) if row.on else -1}
		"acad_sky","acad_up":
			return {"time": clock, "next": Screens.time(_slots(hour,STARS,0.,1)[0][0]), "turn": floori(sidereal(hour)*4.), "rows": overhead(sidereal(hour)).slice(0,8)}
		"acad_trains":
			return Screens.departures("terrace",hour,2).map(func(r: Array) -> Array: return [Screens.time(r[0]),Crescent.STOPS[r[1][0]].name,maxi(1,ceili((r[0]-hour)*60.))])
		"acad_atlas": return on.moon!=null
	return 0

static func _rows(those: Array) -> Array:
	return those.map(func(r: Dictionary) -> Array: return [Screens.time(r.at),r.lesson.title,r.module.title,r.on])

static var _tags := RegEx.create_from_string("<[^>]*>")
static func _plain(html: String) -> String:
	return _tags.sub(html,"",true).replace("\n"," ").strip_edges()

static var _middles := []
## Constellations by how high their middles stand, highest first: [name, altitude, the way to look], degrees.
static func overhead(turn: float) -> Array:
	if _middles.is_empty():
		var said: Dictionary = figures()
		for id: String in said:
			var sum := Vector3.ZERO
			for l: Array in said[id].lines: sum += way(l[0],l[1])+way(l[4],l[5])
			_middles.append([said[id].name,sum.normalized()])
	var to := frame(turn)
	var out := []
	for row: Array in _middles:
		var at: Vector3 = to*(row[1] as Vector3)
		var high := rad_to_deg(asin(clampf(at.y,-1.,1.)))
		if high<20.: continue
		var from := fposmod(rad_to_deg(atan2(at.dot(Crescent.bearing(90.)),at.dot(Crescent.bearing(0.)))),360.)
		out.append([row[0],roundi(high),["N","NE","E","SE","S","SW","W","NW"][posmod(roundi(from/45.),8)] if high<80. else "overhead"])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1]>b[1])
	return out

static var _figures := {}
static func figures() -> Dictionary:
	if _figures.is_empty(): _figures = JSON.parse_string(FileAccess.get_file_as_string(ConstellationOverlay.DATA)).figures
	return _figures

static func way(ra: float, dec: float) -> Vector3:
	var a := deg_to_rad(ra)
	var d := deg_to_rad(dec)
	return Vector3(cos(d)*cos(a),cos(d)*sin(a),sin(d))

## From the equator's axes to the terrace's, with `turn` degrees of right ascension on the meridian.
static func frame(turn: float) -> Basis:
	var north := Crescent.bearing(0.)
	var lat := deg_to_rad(NORTH)
	var pole := north*cos(lat)+Vector3.UP*sin(lat)
	var south := Vector3.UP*cos(lat)-north*sin(lat)
	var west := Crescent.bearing(270.)
	var t := deg_to_rad(turn)
	return Basis(south*cos(t)+west*sin(t),south*sin(t)-west*cos(t),pole)

# DRAWING THEM

static func paint(show: String, s: Sheet, d: Variant, on: Academy) -> void:
	if show.begins_with("acad_part"): _part(s,d)
	else:
		match show:
			"acad_board": _board(s,d)
			"acad_today": _today(s,d)
			"acad_stage": _stage(s,d)
			"acad_sky": _sky(s,d)
			"acad_up": _up(s,d)
			"acad_trains": _trains(s,d)
			"acad_atlas": _atlas(s,on)

static func _ground(s: Sheet, c: Color) -> void:
	s.box(Rect2(Vector2.ZERO,s.size),c)

# A size of lettering that keeps `text` within `wide`.
static func _fit(text: String, px: int, wide: float, weight := 600) -> int:
	var is_ := HudTheme.font("disp",weight).get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	return px if is_<=wide else maxi(18,floori(px*wide/is_))

# 1200 by 450, read from the door 8 m away.
static func _board(s: Sheet, d: Dictionary) -> void:
	_ground(s,Screens.NIGHT)
	s.words(Vector2(40.,44.),"Lectures",34,Screens.DIM,-1,600)
	s.words(Vector2(1160.,44.),d.time,40,Screens.GLOW,1,600)
	s.rule(Vector2(40.,78.),Vector2(1160.,78.),Color(.24,.20,.16))
	var first: Array = d.rows[0]
	s.words(Vector2(40.,136.),"Now" if first[3] else first[0],56,Screens.GLOW,-1,600)
	s.words(Vector2(240.,130.),first[1],_fit(first[1],56,920.),Screens.WHITE,-1,600)
	s.words(Vector2(242.,180.),first[2],28,Screens.DIM)
	for i in 3:
		var y := 246.+46.*i
		s.words(Vector2(40.,y),d.rows[i+1][0],32,Screens.DIM)
		s.words(Vector2(240.,y),d.rows[i+1][1],_fit(d.rows[i+1][1],32,900.,500),Color(.86,.68,.44))
	s.rule(Vector2(40.,378.),Vector2(1160.,378.),Color(.24,.20,.16))
	s.words(Vector2(40.,414.),"Planetarium",30,Screens.DIM)
	s.words(Vector2(240.,414.),"%s, then %s" % d.stars,30,Color(.86,.68,.44))

const HUES := [Color(.16,.25,.36),Color(.36,.20,.15),Color(.44,.34,.16),Color(.40,.22,.10),Color(.20,.30,.27),Color(.13,.14,.20),Color(.25,.20,.34),Color(.15,.30,.33)]

# 600 by 900: a part of the course, its lessons and when each is given.
static func _part(s: Sheet, d: Dictionary) -> void:
	var m: Dictionary = Lessons.MODULES[d.part]
	_ground(s,HUES[d.part])
	_emblem(s,d.part,Vector2(300.,212.))
	s.words(Vector2(36.,40.),"Part %d" % (d.part+1),24,Color(SAND,.75),-1,600)
	var y := 420.+s.passage(Vector2(36.,400.),m.title,528.,44,SAND,700)
	s.rule(Vector2(36.,y-4.),Vector2(564.,y-4.),Color(SAND,.35))
	for l: Dictionary in m.lessons:
		y += 38. if m.lessons.size()>6 else 44.
		var at: Array = d.when.get(l.id,[0.,false])
		var day: int = floori(at[0]/24.)-d.day
		var when := "Now" if at[1] else Screens.time(at[0]) if day==0 else "%s, tomorrow" % Screens.time(at[0]) if day==1 else "in %d days" % day
		s.words(Vector2(36.,y),when,19,Color(SAND,.7) if not at[1] else Screens.GLOW)
		s.words(Vector2(196.,y),l.title,_fit(l.title,22,372.),SAND,-1,600)

# What each part is about, in a few strokes.
static func _emblem(s: Sheet, part: int, c: Vector2) -> void:
	match part:
		0:
			for k in 9: s.draw_arc(c+Vector2(0.,110.),40.+26.*k,PI*1.03,PI*1.97-.12*(k%3),48,Color(SAND,.3+.07*k),2.5,true)
			s.rule(c+Vector2(-250.,112.),c+Vector2(250.,112.),SAND,4.)
		1:
			var orbit := PackedVector2Array()
			for k in 81: orbit.append(c+Vector2(200.*cos(TAU*k/80.),92.*sin(TAU*k/80.)))
			s.path(orbit,SAND,3.)
			s.dot(c+Vector2(150.,0.),24.,Screens.GLOW)
			s.dot(c+Vector2(-172.,-47.),10.,SAND)
		2:
			s.draw_colored_polygon(PackedVector2Array([c+Vector2(-70.,80.),c+Vector2(70.,80.),c+Vector2(0.,-50.)]),Color(SAND,.85))
			s.rule(c+Vector2(-260.,60.),c+Vector2(-36.,14.),SAND,5.)
			for k in 7: s.rule(c+Vector2(34.,12.),c+Vector2(260.,-10.+22.*k),Color.from_hsv(.02+.115*k,.55,.85),6.)
		3:
			s.dot(c,76.,Screens.GLOW)
			for k in 24: s.rule(c+Vector2.from_angle(TAU*k/24.)*92.,c+Vector2.from_angle(TAU*k/24.)*(112. if k%2 else 136.),SAND,4.)
		4:
			for k in 5: s.dot(c+Vector2(-200.+[0.,62.,140.,250.,400.][k],0.),[10.,16.,26.,48.,70.][k],Color(1.,.62+.07*(4-k),.36+.11*(4-k)))
		5:
			for k in 7: s.ring(c,70.+17.*k,Color(SAND,.85-.11*k),3.)
			s.dot(c,56.,Color(.02,.02,.03))
			s.ring(c,60.,Screens.GLOW,7.)
		6:
			for arm in 2:
				var line := PackedVector2Array()
				for k in 60: line.append(c+Vector2.from_angle(PI*arm+k*.115)*Vector2(1.,.62)*(14.+2.9*k))
				s.path(line,SAND,9.)
			s.dot(c,24.,Screens.GLOW)
		7:
			s.dot(c+Vector2(-60.,0.),92.,Screens.GLOW)
			s.dot(c+Vector2(-6.,18.),15.,Color(.05,.08,.10))
			var curve := PackedVector2Array()
			for k in 41: curve.append(c+Vector2(-250.+12.5*k,132.+26.*(smoothstep(12.,16.,k)-smoothstep(24.,28.,k))))
			s.path(curve,SAND,4.)

# 560 by 778, over the coffee.
static func _today(s: Sheet, d: Dictionary) -> void:
	_ground(s,Screens.PAPER)
	s.box(Rect2(0.,0.,560.,84.),Screens.INK)
	s.words(Vector2(30.,42.),"Today",38,Screens.PAPER,-1,700)
	s.words(Vector2(530.,42.),d.time,34,Screens.PAPER,1,600)
	var y := 124.
	s.words(Vector2(30.,y),"Lecture hall",24,Screens.ORANGE,-1,700)
	for i in 3:
		y += 42.
		s.words(Vector2(30.,y),"Now" if d.rows[i][3] else d.rows[i][0],24,Screens.INK,-1,700)
		s.words(Vector2(122.,y),d.rows[i][1],_fit(d.rows[i][1],24,410.,500),Screens.INK)
	y += 66.
	s.words(Vector2(30.,y),"Planetarium",24,Screens.ORANGE,-1,700)
	s.words(Vector2(530.,y),"%s, then %s" % d.stars,24,Screens.INK,1,600)
	y += 62.
	s.words(Vector2(30.,y),"Trains",24,Screens.ORANGE,-1,700)
	for row: Array in d.trains:
		y += 42.
		s.words(Vector2(30.,y),row[0],24,Screens.INK,-1,700)
		s.words(Vector2(122.,y),row[1],24,Screens.INK)
	y += 66.
	s.words(Vector2(30.,y),"Outside",24,Screens.ORANGE,-1,700)
	s.words(Vector2(530.,y),"%s, %d °C" % [d.sky.get("name","Fair"),roundi(d.sky.get("temp",14.))],24,Screens.INK,1,600)
	y += 60.
	s.rule(Vector2(30.,y-28.),Vector2(530.,y-28.),Color(Screens.INK,.25))
	s.passage(Vector2(30.,y-14.),"Cups go back on the shelf. Books may leave with you: tell the desk which.",500.,21,Screens.INK)

# 1280 by 720, read from the last row.
static func _stage(s: Sheet, d: Dictionary) -> void:
	_ground(s,DEEP)
	s.words(Vector2(70.,70.),d.part,32,Screens.CYAN,-1,600)
	s.words(Vector2(1210.,70.),d.time,42,Screens.WHITE,1,600)
	s.rule(Vector2(70.,112.),Vector2(1210.,112.),Color(1.,1.,1.,.14),3.)
	s.words(Vector2(70.,170.),"Now" if d.on else "Next lecture, %s" % d.at,34,Screens.GLOW,-1,600)
	var y := 210.+s.passage(Vector2(70.,206.),d.title,1140.,72,Screens.WHITE,700)
	y += s.passage(Vector2(70.,y+8.),d.goal,1000.,30,Color(.70,.77,.80))+44.
	for i in d.steps.size():
		if y>680.: break
		var here: bool = i==d.step
		s.dot(Vector2(84.,y),8. if here else 5.,Screens.GLOW if here else Screens.GREY)
		s.words(Vector2(112.,y),d.steps[i],_fit(d.steps[i],28,1060.,500),Screens.WHITE if here or d.step<0 else Screens.GREY,-1,600 if here else 500)
		y += 42.

# 720 by 480, in the planetarium's lobby, dim enough not to spoil anyone's eyes.
static func _sky(s: Sheet, d: Dictionary) -> void:
	_ground(s,Color(.02,.016,.018))
	var red := Color(.82,.34,.22)
	s.words(Vector2(34.,46.),"The sky over this roof",32,red,-1,600)
	s.words(Vector2(686.,46.),d.time,32,red,1,600)
	s.passage(Vector2(34.,78.),"These stars are up at this moment, whatever the daylight hides. A guided show begins at %s." % d.next,650.,22,Color(red,.75))
	for i in mini(6,d.rows.size()):
		var at := Vector2(34.+330.*(i%2),206.+64.*(i/2))
		s.words(at,d.rows[i][0],26,red,-1,600)
		s.words(at+Vector2(0.,28.),"%d° up, %s" % [d.rows[i][1],d.rows[i][2]] if d.rows[i][2]!="overhead" else "Overhead",20,Color(red,.7))
	s.rule(Vector2(34.,418.),Vector2(686.,418.),Color(red,.35))
	s.words(Vector2(34.,448.),"Please let your eyes get used to the dark in here first",20,Color(red,.75))

static func _up(s: Sheet, d: Dictionary) -> void:
	_ground(s,Color(.02,.012,.012))
	var red := Color(.78,.26,.16)
	var turn: float = d.turn/60.
	s.words(Vector2(20.,34.),"Sidereal %02d:%02d" % [floori(turn),floori(fposmod(turn,1.)*60.)],30,red,-1,600)
	s.words(Vector2(700.,34.),d.time,30,red,1,600)
	for i in mini(6,d.rows.size()):
		var at := Vector2(20.+352.*(i%2),92.+44.*(i/2))
		s.words(at,d.rows[i][0],24,red)
		s.words(at+Vector2(318.,0.),"%d°" % d.rows[i][1],24,Color(red,.75),1)

static func _trains(s: Sheet, rows: Array) -> void:
	_ground(s,Screens.NIGHT)
	for i in rows.size():
		var y := s.size.y*(.29+.42*i)
		s.words(Vector2(28.,y),rows[i][0],52,Screens.DIM)
		s.words(Vector2(200.,y),rows[i][1],52,Screens.GLOW,-1,600)
		s.words(Vector2(772.,y),"%d min" % rows[i][2],52,Screens.GLOW,1)

# 1376 by 688: the whole Moon, a quarter of a degree to a pixel.
static func _atlas(s: Sheet, on: Academy) -> void:
	_ground(s,Color(.02,.022,.026))
	if on.moon==null: return
	s.draw_texture_rect(on.moon,Rect2(Vector2.ZERO,s.size),false,Color(.62,.62,.63))
	var at := func(lat: float, lon: float) -> Vector2: return Vector2((lon+180.)/360.,(90.-lat)/180.)*s.size
	for k in range(-150,180,30): s.rule(at.call(90.,k),at.call(-90.,k),Color(1.,1.,1.,.16 if k else .34),1.5)
	for k in range(-60,90,30): s.rule(at.call(k,-180.),at.call(k,180.),Color(1.,1.,1.,.16 if k else .34),1.5)
	for row: Array in MOON: s.words(at.call(row[1],row[2]),row[0],20,Color(.92,.93,.94),0,600)
	for row: Array in LANDED:
		var p: Vector2 = at.call(row[1],row[2])
		s.dot(p,6.,Screens.ORANGE)
		s.ring(p,11.,Screens.ORANGE,2.5)
		s.words(p+Vector2(16.,-1.) if row[0]!="14" else p+Vector2(15.,13.),row[0],22,Screens.GLOW,-1,700)
	s.box(Rect2(24.,s.size.y-78.,470.,54.),Color(.02,.022,.026,.82),8.)
	s.dot(Vector2(50.,s.size.y-51.),6.,Screens.ORANGE)
	s.ring(Vector2(50.,s.size.y-51.),11.,Screens.ORANGE,2.5)
	s.words(Vector2(74.,s.size.y-51.),"Where the six Apollo crews landed",24,Screens.WHITE)
	s.words(Vector2(s.size.x*.5,26.),"Near side",24,Screens.WHITE,0,600)
	s.words(Vector2(s.size.x-30.,26.),"Far side",24,Screens.WHITE,1,600)
