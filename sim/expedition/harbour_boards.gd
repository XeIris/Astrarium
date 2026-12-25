extends RefCounted

# What the screens of Trade and Recreation say: the area's own map, the weather for a boat and for a swim, the
# ferry, what each stall has today and until when, and the exhibition's labels.

const NIGHT := Color(.045,.062,.075)
const BLUE := Color(.075,.115,.135)
const WARM := Color(.115,.085,.062)
const SLATE := Color(.085,.095,.092)
const PALE := Color(.90,.88,.82)
const DIM := Color(.60,.61,.58)
const GOLD := Color(.96,.74,.40)
const GOOD := Color(.42,.78,.52)
const HOLD := Color(.88,.46,.20)
const LINE := Color(1.,1.,1.,.14)

## The night boat: when she sails, and when she comes back, h.
const SAILS := 22.5
const BACK := 5.75
const SHIP := "Tern"
## The hours of the market, of the kiosks and the café, and of the exhibition.
const OPEN := {"market": Vector2(7.,19.), "coffee": Vector2(6.,23.), "show": Vector2(8.,21.)}

## {stall: [its name, the hour from which what is left costs half (0 for never), [[what, how much of it, price]]]}
const WARES := {
	"fruit": ["Fruit",18.,[["Oranges","kg",2.4],["Apples","kg",2.1],["Lemons","each",.4],["Plums","kg",3.2],["Pears","kg",2.6]]],
	"greens": ["Vegetables",18.,[["Carrots","kg",1.4],["Lettuce","each",1.1],["Cucumbers","each",.8],["Cabbage","each",1.6],["Aubergines","kg",2.9]]],
	"bread": ["Bread",16.,[["Rye loaf","each",3.2],["Round loaf","each",2.8],["Long loaf","each",1.4],["Rolls","six",1.8],["Seed loaf","each",3.6]]],
	"fish": ["Fish",15.,[["Mackerel","kg",7.5],["Bream","kg",9.8],["Red mullet","kg",12.5],["Sardines","kg",4.6],["Ice","bag",.5]]],
	"cheese": ["Cheese and honey",0.,[["Hard cheese","100 g",1.9],["Young cheese","100 g",1.4],["Blue","100 g",2.2],["Heather honey","jar",5.5],["Cut to order","",0.]]],
	"tea": ["Tea",0.,[["Black","100 g",4.2],["Green","100 g",4.8],["Mint","50 g",1.9],["A cup, here","cup",1.2],["Cake","slice",1.8]]],
	"books": ["Books and maps",0.,[["Paperbacks","each",2.],["Hardbacks","each",4.5],["Sea charts","each",6.],["Star atlas","each",9.],["Three for two","",0.]]],
	"mender": ["Repairs",0.,[["Bicycle wheel","trued",6.],["Boots","soled",14.],["Radios","from",8.],["Knives","ground",2.5],["Ready","next day",0.]]],
	"flowers": ["Flowers",17.,[["Bunch","mixed",4.5],["Marigolds","ten",3.],["Asters","ten",3.6],["Lavender","pot",3.2],["Wrapped free","",0.]]],
	"coffee": ["Coffee",0.,[["Coffee","cup",1.6],["With milk","cup",2.],["Tea","pot",1.8],["Roll, filled","each",3.4],["Pastry","each",1.9]]],
}
## {label: [its heading, a line under it, the text]}
const LABELS := {
	"lm": ["Apollo Lunar Module","Full-size model","Six of them landed on the Moon, 1969 to 1972. The gold lower half stayed there. The upper half carried two people back to orbit."],
	"engine": ["F-1 rocket engine","Model, one third of its size","Five drove the first stage of the Saturn V. The bright tubes of the bell are full of fuel, which cools it on its way to be burnt."],
	"sputnik": ["Sputnik 1","Replica, actual size","The first satellite: launched 4 October 1957. A sphere 58 cm across, 83.6 kg. Its radio beeped for three weeks, and it fell back after three months."],
	"rock": ["Lunar basalt 15555","Cast","Called Great Scott, after David Scott, who picked it up by Hadley Rille on Apollo 15 in 1971. The rock weighs 9.6 kg. It cooled from lava 3.3 billion years ago."],
	"suit": ["Pressure suit","Worn by today's crews","The same suit you put on in Launch. It holds air round you, carries off your heat and lets you bend. The helmet locks on at the neck ring."],
	"dust": ["Moon ground","Made to match","Crushed basalt, ground as fine as the Moon's own soil. Press it: it keeps the shape of a boot, because no wind or water has rounded its grains."],
	"shore": ["Stones from this island","Picked up on the beach","Hold them beside the one from the Moon. Waves have rounded these. The Moon has no water, so its stones keep their edges until something strikes them."],
	"moon": ["Where people have stood","","The Moon as it is mapped from orbit. The six rings are the Apollo landings, all on the side that faces us."],
	"planets": ["The planets now","","Where each planet is today, seen from above, and how it goes round the Sun. It is the chart the planning room uses."],
	"wait0": ["Kept for the Moon","Nothing here yet","The first rock an expedition brings back will stand here."],
	"wait1": ["Kept for Mars","Nothing here yet","For the first stone from Mars that a person has picked up."],
	"wait2": ["Kept for an asteroid","Nothing here yet","For a piece older than any rock on Earth."],
	"wait3": ["Kept for a tool","Nothing here yet","For something that was used out there and came home."],
	"wait4": ["Kept for a picture","Nothing here yet","For what someone stopped to look at."],
	"wait5": ["Kept for a surprise","Nothing here yet","For whatever nobody thought to leave a place for."],
	"touch": ["For small hands","","Draw what you would take to the Moon. Climb on what is soft. Ask at the desk for more paper."],
}

## The crews that have landed: [flight, when, who stood there, hours on the ground].
const LANDINGS := [["Apollo 11","20 July 1969","Armstrong, Aldrin",21.6],["Apollo 12","19 November 1969","Conrad, Bean",31.5],["Apollo 14","5 February 1971","Shepard, Mitchell",33.5],
	["Apollo 15","30 July 1971","Scott, Irwin",66.9],["Apollo 16","21 April 1972","Young, Duke",71.0],["Apollo 17","11 December 1972","Cernan, Schmitt",75.0]]
## Gravity at the ground, m/s2, and how high a jump of 40 cm on Earth would go there.
const WORLDS := [["Earth",9.81,"5f9bd0"],["Mars",3.73,"d0754a"],["Mercury",3.70,"a89c8a"],["Moon",1.62,"c9c6bd"],["Titan",1.35,"d8a45a"]]

static func _open(hours: Vector2, hour: float) -> bool:
	return hour>=hours.x and hour<hours.y

static func tell(on: HarbourPark, show: String, campus: Campus) -> Variant:
	var now: Dictionary = campus.screens.now
	var hour := fposmod(float(now.hour),24.)
	var sky: Dictionary = now.sky
	var wind := {"name": sky.get("name","Fair"), "temp": roundi(sky.get("temp",14.)), "wind": roundi(sky.get("wind",3.)), "from": sky.get("from","SW"), "gust": roundi(sky.get("gust",sky.get("wind",3.))), "rain": snappedf(sky.get("rain",0.),.1)}
	if show.begins_with("stall "):
		var row: Array = WARES[show.substr(6)]
		var hours: Vector2 = OPEN["coffee" if show=="stall coffee" else "market"]
		return {"open": _open(hours,hour), "half": float(row[1])>0. and hour>=float(row[1]) and hour<hours.y}
	if show.begins_with("label "): return 1
	match show:
		"guide": return {"time": Screens.time(hour), "market": _open(OPEN.market,hour), "show": _open(OPEN.show,hour), "coffee": _open(OPEN.coffee,hour), "train": Screens.time(Screens.departures(on.id,now.hour,1)[0][0])}
		"ferry","boat": return {"time": Screens.time(hour), "board": hour>=SAILS-.75 and hour<SAILS, "late": hour>=SAILS or hour<BACK, "wind": wind}
		"harbour","bathing","air": return {"time": Screens.time(hour), "wind": wind, "day": hour>=8. and hour<19.}
	return 0

static func paint(on: HarbourPark, show: String, s: Sheet, d: Variant) -> void:
	if show.begins_with("stall "): _stall(s,show.substr(6),d)
	elif show.begins_with("label "): _label(s,LABELS[show.substr(6)])
	else:
		match show:
			"guide": _guide(on,s,d)
			"ferry": _ferry(s,d)
			"boat": _boat(s,d)
			"landings": _landings(s)
			"descent": _descent(s)
			"rockets": _rockets(s)
			"jump": _jump(s)
			"air": _air(s,d,"Weather",[])
			"harbour":
				var rough: bool = d.wind.gust>=12
				_air(s,d,"Harbour",["Small boats stay in" if rough else "Fit for small boats","Wind over 12 m/s in the gusts" if rough else "Tell the office before you go out"],not rough)
			"bathing":
				var no: bool = d.wind.gust>=11 or d.wind.rain>=4.
				_air(s,d,"Beach",["No bathing" if no else "Good for bathing" if d.day else "No lifeguard now","Wind and swell are too strong" if no else "The lifeguard is here until 19:00" if d.day else "The lifeguard is here from 08:00"],not no and d.day)

static func _head(s: Sheet, title: String, right: String, back := NIGHT) -> void:
	s.box(Rect2(Vector2.ZERO,s.size),back)
	s.words(Vector2(36.,62.),title,46,PALE,-1,700)
	s.words(Vector2(s.size.x-36.,64.),right,32,DIM,1)
	s.rule(Vector2(36.,106.),Vector2(s.size.x-36.,106.),LINE)

static func _stall(s: Sheet, id: String, d: Dictionary) -> void:
	var row: Array = WARES[id]
	s.box(Rect2(Vector2.ZERO,s.size),WARM if id in ["bread","coffee","tea","cheese"] else SLATE)
	s.words(Vector2(26.,42.),row[0],38,GOLD,-1,700)
	var hours: Vector2 = OPEN["coffee" if id=="coffee" else "market"]
	var note := "Half price from %d:00" % int(row[1]) if float(row[1])>0. else "Open until %d:00" % int(hours.y)
	if d.half: note = "Half price until %d:00" % int(hours.y)
	if not d.open: note = "Opens at %d:00" % int(hours.x)
	s.rule(Vector2(26.,74.),Vector2(454.,74.),LINE)
	var y := 104.
	for what: Array in row[2]:
		s.words(Vector2(26.,y),what[0],27,PALE,-1,600)
		if float(what[2])>0.:
			s.words(Vector2(330.,y),what[1],21,DIM,1)
			s.words(Vector2(454.,y),"%.2f" % (float(what[2])*(.5 if d.half else 1.)),29,GOLD if d.half else PALE,1,600)
		elif what[1]!="": s.words(Vector2(454.,y),what[1],23,DIM,1)
		y += 42.
	s.words(Vector2(26.,336.),note,24,HOLD if not d.open else GOLD if d.half else DIM)

static func _label(s: Sheet, row: Array) -> void:
	var k := s.size.x/480.
	s.box(Rect2(Vector2.ZERO,s.size),Color(.055,.063,.070))
	s.words(Vector2(26.,44.)*k,row[0],roundi(34*k),PALE,-1,700)
	if row[1]!="": s.words(Vector2(26.,84.)*k,row[1],roundi(22*k),GOLD)
	s.passage(Vector2(26.,(110. if row[1]!="" else 78.))*k,row[2],s.size.x-52.*k,roundi(24*k),Color(.80,.80,.76))

static func _landings(s: Sheet) -> void:
	_head(s,"Six landings","Hours on the Moon")
	for i in LANDINGS.size():
		var row: Array = LANDINGS[i]
		var y := 158.+92.*i
		s.words(Vector2(36.,y),row[0],38,PALE,-1,700)
		s.words(Vector2(260.,y-14.),row[1],25,DIM)
		s.words(Vector2(260.,y+17.),row[2],25,PALE)
		s.bar(Rect2(570.,y-13.,520.,26.),row[3]/80.,GOLD)
		s.words(Vector2(s.size.x-36.,y),"%.1f" % row[3],36,PALE,1,600)

# How the lander came down, from the program the simulator flies it by (Vehicles).
static func _descent(s: Sheet) -> void:
	var by: Dictionary = Vehicles.get_vehicle("lm").descent
	_head(s,"Twelve minutes down","Lunar Module")
	var to := func(range_: float, alt: float) -> Vector2: return Vector2(1190.-1090.*sqrt(range_/by.pdi.range),600.-420.*sqrt(alt/by.pdi.alt))
	var points := PackedVector2Array()
	for k in 41:
		var t := k/40.
		var range_ := lerpf(by.hiGate.range,by.pdi.range,(1.-t)**2)
		points.append(to.call(range_,by.hiGate.alt+(by.pdi.alt-by.hiGate.alt)*pow((range_-by.hiGate.range)/(by.pdi.range-by.hiGate.range),.62)))
	for gate: Vector2 in [Vector2(by.loGate.range,by.loGate.alt),Vector2.ZERO]: points.append(to.call(gate.x,gate.y))
	s.box(Rect2(36.,600.,s.size.x-72.,6.),DIM)
	s.path(points,GOLD,6.)
	for row: Array in [[by.pdi,"Engine lit",Vector2(-8.,68.),-1],[by.hiGate,"It tips up, and they see the ground",Vector2(-26.,22.),1],[by.loGate,"By hand from here",Vector2(-66.,-46.),1]]:
		var at: Vector2 = to.call(row[0].range,row[0].alt)
		s.dot(at,11.,PALE)
		var high: float = row[0].alt
		s.words(at+row[2],row[1],28,PALE,row[3],600)
		s.words(at+row[2]+Vector2(0.,32.),("%.1f km up" % (high/1000.) if high>1000. else "%d m up" % int(high)),25,GOLD,row[3])
	s.words(Vector2(36.,648.),"%d km to go when the engine is lit, at %.1f km a second" % [roundi(by.pdi.range/1000.),by.pdi.vHoriz/1000.],27,DIM)
	s.words(Vector2(36.,686.),"Heights and distances are drawn closer together the greater they are",22,DIM)

# What stands on the three pads, side by side at one scale, a person beside them.
static func _rockets(s: Sheet) -> void:
	_head(s,"On the pads","To one scale")
	var i := 0
	for id: String in Crescent.PADS:
		var car: Dictionary = Vehicles.get_vehicle(Crescent.PADS[id].vehicle)
		var x := 250.+390.*i
		var y := 610.
		var mass := 0.
		for stage: Dictionary in car.stages:
			var high: float = stage.L*3.7
			var wide: float = stage.D*3.7
			s.box(Rect2(x-wide*.5,y-high,wide,high-2.),PALE if stage!=car.stages[-1] else GOLD)
			y -= high
			mass += (float(stage.dry)+float(stage.prop))/1000.
		s.words(Vector2(x+40.,480.),str(car.name).get_slice(" /",0),32,PALE,-1,700)
		s.words(Vector2(x+40.,522.),"%s t" % String.num_uint64(roundi(mass)),30,GOLD,-1,600)
		s.words(Vector2(x+40.,560.),Crescent.PADS[id].name,25,DIM)
		i += 1
	s.box(Rect2(36.,610.,s.size.x-72.,4.),DIM)
	s.box(Rect2(90.,603.,2.5,7.),HOLD)
	s.words(Vector2(66.,560.),"You",25,HOLD)
	s.words(Vector2(36.,660.),"What each weighs on its pad, in tonnes. A block is a stage, and the gold one goes all the way.",27,DIM)

static func _jump(s: Sheet) -> void:
	_head(s,"How high would you jump?","If it is 40 cm here")
	var most := 1.
	for row: Array in WORLDS: most = maxf(most,.4*9.81/row[1])
	for i in WORLDS.size():
		var row: Array = WORLDS[i]
		var high: float = .4*9.81/row[1]
		var x := 130.+238.*i
		var tall := 380.*high/most
		s.box(Rect2(x-52.,600.-tall,104.,tall),Color(row[2]),8.)
		s.words(Vector2(x,600.-tall-28.),"%.1f m" % high,34,PALE,0,700)
		s.words(Vector2(x,636.),row[0],32,PALE,0,600)
		s.words(Vector2(x,674.),"%.2f m/s²" % row[1],24,DIM,0)

# The area from above, the sea on the left as it is from here, and what is where.
static func _guide(on: HarbourPark, s: Sheet, d: Dictionary) -> void:
	s.box(Rect2(Vector2.ZERO,s.size),Screens.PAPER)
	s.box(Rect2(0.,0.,s.size.x,96.),Screens.INK)
	s.words(Vector2(30.,48.),"Trade & Recreation",40,Screens.PAPER,-1,700)
	var of := Rect2(-215.,-125.,375.,490.)
	var k := s.size.x/of.size.x
	var to := func(p: Vector2) -> Vector2: return Vector2(0.,96.)+(p-of.position)*k
	var area := func(r: Rect2, c: Color, round_ := 0.) -> void:
		var clip := r.intersection(of)
		s.box(Rect2(to.call(clip.position),clip.size*k),c,round_)
	s.box(Rect2(0.,96.,s.size.x,of.size.y*k),Screens.SEA)
	area.call(Rect2(-52.,60.,220.,320.),Screens.LAND)
	area.call(Rect2(-20.,-125.,190.,190.),Color(.70,.71,.58))
	area.call(Rect2(-54.,-122.,62.,182.),Color(.86,.80,.66))
	for r: Rect2 in HarbourPark.MOLE: area.call(r.grow(1.),Color(.52,.51,.48))
	for r: Rect2 in [HarbourPark.WALK,HarbourPark.SQUARE,HarbourPark.PIER]: area.call(r,Color(.93,.91,.86))
	area.call(HarbourPark.STEPS,Color(.74,.73,.69))
	area.call(HarbourPark.BASIN,Screens.SEA,6.)
	for r: Rect2 in [Rect2(27.,110.,70.,46.),Rect2(26.,268.,80.,52.),Rect2(-14.,233.,11.,20.),Rect2(142.,166.,14.,92.)]: area.call(r,Screens.INK,3.)
	area.call(HarbourPark.FLOAT.grow(.8),Color(.45,.38,.30))
	var names := [["Market",62.,133.,0,Screens.PAPER],["Exhibition",66.,294.,0,Screens.PAPER],["Ferry",-110.,192.,0,Screens.INK],["Beach",-22.,-30.,0,Screens.INK],["Sea steps",-56.,240.,1,Screens.INK],
		["Boats",-82.,300.,1,Screens.INK],["Light",-190.,257.,-1,Screens.INK],["Stage",22.,238.,-1,Screens.INK],["Play",96.,238.,0,Screens.INK],["Chess",94.,188.,0,Screens.INK],["Café",-16.,226.,0,Screens.INK]]
	for row: Array in names: s.words(to.call(Vector2(row[1],row[2])),row[0],24,row[4],row[3],700)
	var here: Vector2 = to.call(Vector2(113.4,204.6))
	s.dot(here,13.,Screens.PAPER)
	s.dot(here,9.,Screens.ORANGE)
	var y := 96.+of.size.y*k
	s.box(Rect2(0.,y,s.size.x,s.size.y-y),Screens.INK)
	y += 34.
	for row: Array in [["Next train",d.train],["Market","open until 19:00" if d.market else "opens at 07:00"],["Exhibition","open until 21:00" if d.show else "opens at 08:00"]]:
		s.words(Vector2(30.,y),row[0],25,Screens.PAPER)
		s.words(Vector2(s.size.x-30.,y),row[1],25,Screens.GLOW,1)
		y += 38.

static func _state(d: Dictionary) -> String:
	return "Boarding" if d.board else "Held in harbour" if d.late else "On time"

static func _ferry(s: Sheet, d: Dictionary) -> void:
	_head(s,"Ferry to the mainland",d.time)
	s.words(Vector2(36.,160.),"Night boat",30,DIM)
	s.words(Vector2(36.,222.),Screens.time(SAILS),76,GOLD,-1,700)
	s.words(Vector2(s.size.x-36.,222.),_state(d),44,HOLD if d.late else GOOD if d.board else PALE,1,600)
	s.rule(Vector2(36.,280.),Vector2(s.size.x-36.,280.),LINE)
	for i in 3:
		var row: Array = [["Boards from",Screens.time(SAILS-.75)],["Back here",Screens.time(BACK)],["Alongside",SHIP]][i]
		s.words(Vector2(36.+310.*i,322.),row[0],24,DIM)
		s.words(Vector2(36.+310.*i,362.),row[1],34,PALE,-1,600)
	s.words(Vector2(36.,420.),"Wind %s %d m/s, gusts %d" % [d.wind.from,d.wind.wind,d.wind.gust],24,DIM)

static func _boat(s: Sheet, d: Dictionary) -> void:
	_head(s,"Ferry",d.time)
	s.words(Vector2(36.,170.),"Mainland",40,PALE,-1,600)
	s.words(Vector2(36.,262.),Screens.time(SAILS),104,GOLD,-1,700)
	s.words(Vector2(36.,350.),_state(d),38,HOLD if d.late else GOOD if d.board else PALE,-1,600)
	s.rule(Vector2(36.,404.),Vector2(s.size.x-36.,404.),LINE)
	var y := 448.
	for row: Array in [["Boards from",Screens.time(SAILS-.75)],["Back here",Screens.time(BACK)],["Ship",SHIP],["Alongside at","the pier"],["Tickets","at the kiosk"]]:
		s.words(Vector2(36.,y),row[0],28,DIM)
		s.words(Vector2(s.size.x-36.,y),row[1],30,PALE,1,600)
		y += 58.
	s.rule(Vector2(36.,y),Vector2(s.size.x-36.,y),LINE)
	s.words(Vector2(36.,y+48.),"Wind %s %d m/s" % [d.wind.from,d.wind.wind],28,PALE)
	s.words(Vector2(36.,y+92.),"Gusts %d m/s" % d.wind.gust,28,DIM)

static func _air(s: Sheet, d: Dictionary, title: String, say: Array, good := true) -> void:
	_head(s,title,d.time,BLUE)
	s.words(Vector2(36.,196.),"%d°" % d.wind.temp,130,PALE,-1,600)
	s.words(Vector2(s.size.x-36.,196.),d.wind.name,38,GOLD,1,600)
	var y := 322.
	for row: Array in [["Wind","%d m/s %s" % [d.wind.wind,d.wind.from]],["Gusts","%d m/s" % d.wind.gust],["Rain","%.1f mm/h" % d.wind.rain if d.wind.rain>0. else "none"]]:
		s.rule(Vector2(36.,y-32.),Vector2(s.size.x-36.,y-32.),LINE)
		s.words(Vector2(36.,y),row[0],30,DIM)
		s.words(Vector2(s.size.x-36.,y),row[1],34,PALE,1,600)
		y += 64.
	if say.is_empty(): return
	s.box(Rect2(36.,y+4.,s.size.x-72.,190.),GOOD.darkened(.45) if good else HOLD.darkened(.30),12.)
	s.passage(Vector2(62.,y+28.),say[0],s.size.x-124.,38,PALE,700)
	s.passage(Vector2(62.,y+120.),say[1],s.size.x-124.,24,PALE)
