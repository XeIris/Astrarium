class_name WorksBoards
extends RefCounted

# What Manufacturing's own screens say. The figures are the flights' (Vehicles) and the steps are those the
# hall's crane goes through (WorksDress), so a board and what stands behind it never disagree.

const BACK := Color(.035,.055,.07)
const PANE := Color(.07,.115,.145)
const WHITE := Screens.WHITE
const GREY := Screens.GREY
const GOLD := Color(.93,.71,.30)
const BLUE := Color(.45,.74,.86)
const CREAM := Color(.95,.91,.82)
const ENGINES := {"F1": "S-IC", "J2": "S-II and S-IVB", "SPS": "Service module"}

static func tell(show: String, campus: Campus) -> Variant:
	var hour: float = campus.screens.now.hour
	match show:
		"works_stack": return _stack(hour)
		"works_crane":
			var out := _stack(hour)
			out.wind = roundi(campus.screens.now.sky.get("wind",3.))
			return out
		"works_menu": return [_meal(hour),floori(hour/24.),Screens.time(hour)]
		"works_going", "works_rocket", "works_engine": return show
	return 0

static func paint(show: String, s: Sheet, d: Variant) -> void:
	s.box(Rect2(Vector2.ZERO,s.size),BACK)
	match show:
		"works_stack": _paint_stack(s,d)
		"works_crane": _paint_crane(s,d)
		"works_menu": _paint_menu(s,d)
		"works_going": _paint_going(s)
		"works_rocket": _paint_rocket(s)
		"works_engine": _paint_engine(s)

static func _tonnes(kg: float) -> String:
	var t := kg/1000.
	return "%.1f t" % t if t<100. else "%d %03d t" % [floori(t/1000.),roundi(fmod(t,1000.))] if t>=1000. else "%d t" % roundi(t)

static func _spec(key: String) -> Dictionary:
	return WorksPark._stage("saturnv",key)

## What hangs from the hook on a day that lifts `key`: a stage goes up dry, the second with the ring under it.
static func _load(key: String) -> float:
	if key=="": return 0.
	return float(_spec(key).dry)+(float(_spec("sii_aft_is").dry) if key=="sii" else 0.)

static func _stack(hour: float) -> Dictionary:
	var today := WorksDress.day(hour)
	var key: String = WorksDress.DAYS[today][1]
	var h := fposmod(hour,24.)
	var left := WorksDress.held(hour)
	var state := "No lift today"
	if key!="":
		if h<WorksDress.LIFT[0]: state = "On its stand"
		elif h<WorksDress.LIFT[1]: state = "Going up"
		elif h<WorksDress.LIFT[2]: state = "Crossing the hall"
		elif left>0.: state = "Coming down"
		else: state = "Down, bolts going in"
	return {"day": today, "time": Screens.time(floorf(hour*60.)/60.), "state": state, "left": snappedf(left,.1), "over": h>=WorksDress.LIFT[2], "key": key}

static func _head(s: Sheet, k: float, title: String, right := "") -> void:
	s.words(Vector2(36.,46.)*k,title,roundi(38*k),WHITE,-1,600)
	if right!="": s.words(Vector2(s.size.x-36.*k,46.*k),right,roundi(38*k),GOLD,1,600)
	s.rule(Vector2(36.*k,80.*k),Vector2(s.size.x-36.*k,80.*k),Color(1.,1.,1.,.16),2.*k)

# The eight days of a stack, and how far today's stage has to go.
static func _paint_stack(s: Sheet, d: Dictionary) -> void:
	var k := s.size.y/600.
	_head(s,k,"Stacking the Saturn V",d.time)
	for i in WorksDress.DAYS.size():
		var y := (118.+43.*i)*k
		var now: bool = i==d.day
		if now: s.box(Rect2(28.*k,y-20.*k,s.size.x-56.*k,40.*k),PANE,8.*k)
		s.dot(Vector2(56.*k,y),8.*k,GOLD if now else BLUE if i<d.day else Color(1.,1.,1.,.20))
		s.words(Vector2(82.*k,y),"Day %d" % (i+1),roundi(24*k),GREY)
		s.words(Vector2(178.*k,y),WorksDress.DAYS[i][0],roundi(27*k),WHITE if i<=d.day else GREY,-1,600 if now else 500)
		s.words(Vector2(s.size.x-44.*k,y),d.state if now else "Done" if i<d.day else "",roundi(24*k),GOLD if now else GREY,1)
	var r := Rect2(36.*k,482.*k,s.size.x-72.*k,18.*k)
	if d.key!="":
		s.bar(r,1.-d.left/WorksDress.CLEAR if d.over else 0.,GOLD)
		s.words(Vector2(36.,542.)*k,"%s, %s dry" % [_spec(d.key).name,_tonnes(_load(d.key))],roundi(28*k),WHITE)
		s.words(Vector2(s.size.x-36.*k,542.*k),"%.1f m to go" % d.left if d.over and d.left>0. else "Down" if d.over else "Not over the stack yet",roundi(28*k),GOLD,1,600)
	else:
		s.bar(r,float(d.day+1)/WorksDress.DAYS.size(),BLUE)
		s.words(Vector2(36.,542.)*k,"All four parts are up. She stands complete.",roundi(28*k),WHITE)

static func _paint_crane(s: Sheet, d: Dictionary) -> void:
	var k := s.size.y/600.
	_head(s,k,"Bridge crane",d.time)
	var rows := [["On the hook",_tonnes(_load(d.key)) if d.key!="" else "Nothing"],["What it is",_spec(d.key).name if d.key!="" else "Hook parked"],["Doing",d.state],
		["Above its seat","%.1f m" % d.left if d.over else "Not over it"],["Wind outside","%d m/s" % d.wind]]
	for i in rows.size():
		var y := (138.+88.*i)*k
		s.words(Vector2(36.*k,y),rows[i][0],roundi(28*k),GREY)
		s.words(Vector2(s.size.x-36.*k,y),rows[i][1],roundi(40*k),GOLD if i==0 else WHITE,1,600)
		if i<rows.size()-1: s.rule(Vector2(36.*k,y+44.*k),Vector2(s.size.x-36.*k,y+44.*k),Color(1.,1.,1.,.09),2.*k)

# The rocket on its side, to scale, over what each part of it weighs.
static func _paint_rocket(s: Sheet) -> void:
	var k := s.size.y/600.
	_head(s,k,"Saturn V","Metres and tonnes")
	var stages: Array = Vehicles.get_vehicle("saturnv").stages
	var whole := 0.
	for one: Dictionary in stages: whole += float(one.L)+float(one.get("look",{}).get("interstage",0.))
	var m := (s.size.x-96.*k)/whole
	var x := 48.*k
	var y := 172.*k
	for i in stages.size():
		var one: Dictionary = stages[i]
		var long: float = one.L*m
		var r: float = one.D*.5*m
		s.box(Rect2(x,y-r,long-2.*k,2.*r),WHITE if one.key!="sii_aft_is" else GREY)
		# The black bands that let a camera see her roll.
		if one.key in ["sic","sii"]: s.box(Rect2(x+long*.86,y-r,long*.05,2.*r),BACK)
		x += long
		var neck: float = one.get("look",{}).get("interstage",0.)*m
		if neck>0.:
			var to: float = stages[i+1].D*.5*m
			s.draw_colored_polygon(PackedVector2Array([Vector2(x,y-r),Vector2(x+neck-2.*k,y-to),Vector2(x+neck-2.*k,y+to),Vector2(x,y+r)]),GREY)
			x += neck
	s.words(Vector2(s.size.x*.5,254.*k),"%.1f m from the first stage's foot to the spacecraft's top" % whole,roundi(24*k),GREY,0)
	for i in 5: s.words(Vector2([36.,250.,430.,630.,s.size.x/k-36.][i]*k,306.*k),["Part","Length","Dry","Fuelled","Engines"][i],roundi(24*k),GREY,1 if i==4 else -1)
	var line := 0
	for one: Dictionary in stages:
		if one.key=="sii_aft_is": continue
		var at := (358.+58.*line)*k
		s.words(Vector2(36.*k,at),one.name.get_slice(" ",0),roundi(30*k),WHITE,-1,600)
		s.words(Vector2(250.*k,at),"%.1f m" % one.L,roundi(28*k),WHITE)
		s.words(Vector2(430.*k,at),_tonnes(one.dry),roundi(28*k),WHITE)
		s.words(Vector2(630.*k,at),_tonnes(one.dry+one.prop),roundi(28*k),WHITE)
		s.words(Vector2(s.size.x-36.*k,at),"%d × %s" % [one["count"],"F-1" if one.key=="sic" else "J-2" if one.key!="csm" else "SPS"],roundi(28*k),GOLD,1)
		line += 1

# What each rocket on the pads carries.
static func _paint_going(s: Sheet) -> void:
	var k := s.size.y/600.
	_head(s,k,"What goes up next","Dry mass")
	var rows := []
	for id: String in Crescent.PADS:
		var car: Dictionary = Vehicles.get_vehicle(Crescent.PADS[id].vehicle)
		var top: Dictionary = car.stages[-1]
		rows.append([top.name,car.name,Crescent.PADS[id].name,_tonnes(top.dry)])
	if rows.is_empty(): return
	var tall := 470./rows.size()
	for i in rows.size():
		var y := (100.+tall*i)*k
		s.box(Rect2(36.*k,y,s.size.x-72.*k,(tall-16.)*k),PANE,10.*k)
		s.words(Vector2(64.*k,y+(tall*.5-28.)*k),rows[i][0],roundi(40*k),WHITE,-1,600)
		s.words(Vector2(64.*k,y+(tall*.5+20.)*k),"On %s, from %s" % [rows[i][1],rows[i][2]],roundi(28*k),BLUE)
		s.words(Vector2(s.size.x-64.*k,y+(tall*.5-8.)*k),rows[i][3],roundi(44*k),GOLD,1,600)

static func _paint_engine(s: Sheet) -> void:
	var k := s.size.y/600.
	_head(s,k,"Engines we look after")
	var x := [36.,250.,440.,690.]
	for i in 4: s.words(Vector2(x[i]*k,124.*k),["Engine","In vacuum","Exhaust speed","Fuel"][i],roundi(26*k),GREY)
	var line := 0
	for key: String in ENGINES:
		var one: Dictionary = Vehicles.ENGINES[key]
		var y := (196.+136.*line)*k
		s.box(Rect2(24.*k,y-48.*k,s.size.x-48.*k,120.*k),PANE,10.*k)
		s.words(Vector2(x[0]*k+12.*k,y-8.*k),"F-1" if key=="F1" else "J-2" if key=="J2" else "SPS",roundi(42*k),WHITE,-1,600)
		s.words(Vector2(x[1]*k,y-8.*k),"%d kN" % roundi(one.thrustVac/1000.),roundi(32*k),GOLD,-1,600)
		s.words(Vector2(x[2]*k,y-8.*k),"%d m/s" % roundi(one.ispVac*9.80665),roundi(32*k),WHITE)
		s.words(Vector2(x[3]*k,y-8.*k),one.prop,roundi(28*k),WHITE)
		s.words(Vector2(x[0]*k+12.*k,y+40.*k),ENGINES[key],roundi(25*k),BLUE)
		line += 1

# THE CANTEEN

## From which hour, what it is called, until when, and what there is. Two of the dishes change with the day.
const MEALS := [[6.,"Breakfast","until 10:30",["Porridge, fruit and honey","Bread from the oven, butter, jam","Eggs as you like them","Yoghurt and berries"]],
	[10.5,"Coffee","until 11:30",["Coffee, tea, hot chocolate","Seed cake","Fruit"]],
	[11.5,"Lunch","until 14:30",["Soup of the day: %s","Stew of %s, with rice","Greens with garlic","Four salads, bread"]],
	[14.5,"Coffee and cake","until 17:00",["Coffee, tea, hot chocolate","Seed cake, plum cake","Sandwiches"]],
	[17.,"Supper","until 21:00",["Soup of the day: %s","Stew of %s, with rice","Baked potatoes, greens","Bread, cheese, pickles"]],
	[21.,"Night shift","until 06:00",["Soup is on the hob: %s","Bread, cheese, fruit","Tea and coffee: help yourself"]]]
const SOUPS: Array[String] = ["leek and potato","tomato","fish","pumpkin","split pea","onion","mushroom"]
const STEWS: Array[String] = ["beans and squash","chicken","lentils","beef and barley","root vegetables","fish and fennel","chickpeas"]

static func _meal(hour: float) -> int:
	var h := fposmod(hour,24.)
	var out := MEALS.size()-1
	for i in MEALS.size(): if h>=MEALS[i][0]: out = i
	return out

static func _paint_menu(s: Sheet, d: Array) -> void:
	var k := s.size.y/600.
	s.box(Rect2(Vector2.ZERO,s.size),Color(.085,.07,.06))
	var meal: Array = MEALS[d[0]]
	s.words(Vector2(48.,72.)*k,meal[1],roundi(66*k),CREAM,-1,600)
	s.words(Vector2(s.size.x-48.*k,56.*k),d[2],roundi(40*k),GOLD,1,600)
	s.words(Vector2(s.size.x-48.*k,100.*k),meal[2],roundi(26*k),Color(.70,.62,.50),1)
	s.rule(Vector2(48.*k,136.*k),Vector2(s.size.x-48.*k,136.*k),Color(.95,.85,.65,.30),2.*k)
	# After midnight it is still the night before's soup.
	var day: int = d[1]-(1 if d[0]==MEALS.size()-1 and d[2]<"06:00" else 0)
	for i in meal[3].size():
		var line: String = meal[3][i]
		if "%s" in line: line = line % (SOUPS if line.begins_with("Soup") else STEWS)[posmod(day,7)]
		s.words(Vector2(48.*k,(190.+82.*i)*k),line,roundi(42*k),CREAM)
	s.words(Vector2(48.,556.)*k,"Take a tray. Cups go back to the hatch.",roundi(26*k),Color(.70,.62,.50))
