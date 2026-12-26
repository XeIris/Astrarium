class_name Screens
extends Node

# Every screen, board and clock of the campus. Each is a sheet drawn with the same few strokes, and only when
# what it says has changed. What it says is worked out from the campus as it is: its clock, the train she
# rides, the weather, the pads. An area has its own in tell() and paint() (Precinct), whose ids no other uses.

const NIGHT := Color(.047,.055,.071)
const PAPER := Color(.886,.871,.835)
const INK := Color(.149,.169,.204)
const GLOW := Color(1.,.77,.47)
const DIM := Color(.60,.49,.33)
const ORANGE := Color(.80,.36,.13)
const SEA := Color(.675,.745,.773)
const LAND := Color(.804,.776,.698)
const WHITE := Color(.90,.92,.92)
const GREY := Color(.52,.57,.60)
const GREEN := Color(.36,.80,.50)
const CYAN := Color(.35,.76,.86)
## Seconds between looks at whether a sheet still says what is so.
const BEAT := .25
## How far off a screen that is not part of a station is still kept right, m.
const NEAR := 70.

var campus: Campus
## What Expedition says of her each frame: hour, trip, next (the stop the docked train is for), sky.
var now := {"hour": 6.4, "trip": null, "next": "launch", "sky": {}}
var _sheets := {}
var _since := BEAT
const SHOWS: Array[String] = ["next","here","map","clock","weather","pads","camera","dash","guide","route","onward"]

func _init(for_: Campus) -> void:
	campus = for_
	name = "Screens"

## What a material shows from now on: `show` at `px` pixels, for the area `on` when it is one of its own.
func sheet(show: String, px: Vector2i, on: Precinct = null) -> Sheet:
	var key := "%s %s %s" % [show,px,"" if on==null or SHOWS.has(show) else on.title]
	if _sheets.has(key):
		if on==null: _sheets[key].always = true
		return _sheets[key]
	var port := SubViewport.new()
	port.size = px
	port.disable_3d = true
	port.transparent_bg = false
	port.render_target_update_mode = SubViewport.UPDATE_DISABLED
	port.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	var out := Sheet.new()
	out.size = px
	out.show = show
	out.on = on
	out.always = on==null
	out.board = self
	port.add_child(out)
	add_child(port)
	_sheets[key] = out
	return out

## A material that shows it on `size` metres about its model's middle.
func material(show: String, size: Vector2, px: Vector2i, on: Precinct = null, glow := 1.) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load(Finishes.SHADERS+"screen.gdshader")
	mat.set_shader_parameter("on",Vector4(-size.x*.5,-size.y*.5,size.x,size.y))
	fit(mat,sheet(show,px,on),glow)
	return mat

func fit(mat: ShaderMaterial, to: Sheet, glow: float) -> void:
	mat.set_shader_parameter("px",to.size)
	mat.set_shader_parameter("glow",glow)
	mat.set_shader_parameter("sheet",(to.get_parent() as SubViewport).get_texture())

## Hang an area's screens in its node.
func hang(on: Precinct, node: Node3D) -> void:
	if node.name.begins_with("Pad"): return
	# Those that show the same are one mesh, and so one draw.
	var quads := {}
	for row: Dictionary in on.panels:
		var kind := [row.show,row.size,row.px,row.get("glow",1.),row.get("gloss",.14)]
		if not quads.has(kind):
			var quad := QuadMesh.new()
			quad.size = row.size
			quad.material = material(row.show,row.size,row.px,on,row.get("glow",1.))
			quad.material.set_shader_parameter("paper",row.get("paper",0.))
			quad.material.set_shader_parameter("gloss",row.get("gloss",.14))
			quads[kind] = quad
		var it := MeshInstance3D.new()
		it.mesh = quads[kind]
		it.transform = row.at
		it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(it)
		sheet(row.show,row.px,on).spots.append([on,row.at.origin])

## Look again at what each has to say. `at` is where she is.
func advance(dt: float, at: Vector3) -> void:
	_since += dt
	if _since<BEAT: return
	_since = 0.
	_at = at
	for one: Sheet in _sheets.values():
		if not one.always and not one.spots.any(func(spot: Array) -> bool: return _hers(spot[0]) and (spot[1] as Vector3).distance_squared_to(at)<NEAR*NEAR): continue
		var says: Variant = call("_tell_"+one.show) if SHOWS.has(one.show) else one.on.tell(one.show,campus)
		if one.told!=null and one.told==says: continue
		one.told = says
		one.queue_redraw()
		(one.get_parent() as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE

# Whether she is in that area, or in the one it adjoins.
func _hers(on: Precinct) -> bool:
	var here: Precinct = campus.ground if campus.place=="terrace" else campus.parks.get(campus.place)
	return here!=null and (here==on or here.annex==on)

static func time(hour: float) -> String:
	var minutes := floori(fposmod(hour,24.)*60.+1e-6)
	return "%02d:%02d" % [minutes/60,minutes%60]

# WHAT EVERY STATION HAS

## Minutes between trains one way round. Those the other way leave halfway between.
const EVERY := 12

## The trains after the one that stands here: [when, stops in order], the next one first. `hour` in hours.
static func departures(stop: String, hour: float, count := 4) -> Array:
	var out := []
	var minute := floori(hour*60.)
	# Every stop has its own minute, which is that of a train going round.
	var on := {1: 0., -1: EVERY*.5}
	for way: int in [1,-1]:
		var at := "terrace"
		while at!=stop:
			var next := Crescent.after(at,way)
			on[way] += (Crescent.leg(at if way>0 else next).duration+9.)/60.
			at = next
	var m := minute+1
	while out.size()<count:
		for way: int in [1,-1]:
			if posmod(m-floori(on[way]),EVERY)!=0: continue
			var stops := []
			var at := stop
			for i in 2:
				at = Crescent.after(at,way)
				stops.append(at)
			out.append([m/60.,stops])
		m += 1
	return out

func _tell_next() -> Dictionary:
	var stop := campus.home_stop
	var rows := []
	for row: Array in departures(stop,now.hour,2): rows.append([time(row[0]),Crescent.STOPS[row[1][0]].name,"then "+Crescent.STOPS[row[1][1]].name])
	return {"to": Crescent.STOPS[now.next].name if Crescent.STOPS.has(now.next) else "", "from": stop, "gone": now.trip!=null, "time": time(now.hour), "rows": rows}

func _paint_next(s: Sheet, d: Dictionary) -> void:
	s.box(Rect2(Vector2.ZERO,s.size),NIGHT)
	s.words(Vector2(28.,30.),"Platform 1",20,DIM)
	s.words(Vector2(872.,30.),d.time,24,GLOW,1)
	s.rule(Vector2(28.,50.),Vector2(872.,50.),Color(.24,.20,.16))
	s.words(Vector2(28.,80.),d.to,44,GLOW)
	s.words(Vector2(872.,80.),"Departed" if d.gone else "Boarding",30,GLOW,1)
	for i in d.rows.size():
		var y: float = 126.+34.*i
		s.words(Vector2(28.,y),d.rows[i][0],24,DIM)
		s.words(Vector2(118.,y),d.rows[i][1],24,Color(.86,.68,.44))
		s.words(Vector2(872.,y),d.rows[i][2],22,DIM,1)

# Which station this is, on the back of the sign to the trains.
func _tell_here() -> String:
	return Crescent.STOPS[campus.home_stop].name

func _paint_here(s: Sheet, name_: String) -> void:
	s.box(Rect2(Vector2.ZERO,s.size),Color("262b34"))
	s.words(Vector2(40.,s.size.y*.42),name_,86 if name_.length()<13 else 72,WHITE)
	s.words(Vector2(42.,s.size.y*.72),"Crescent line",34,GREY)

func _tell_clock() -> int:
	return floori(now.hour*3600.)

func _paint_clock(s: Sheet, second: int) -> void:
	var mid := s.size*.5
	var k := s.size.x/400.
	s.box(Rect2(Vector2.ZERO,s.size),INK)
	s.dot(mid,198.*k,Color(.91,.898,.867))
	for i in 60:
		var way := Vector2.from_angle(TAU*i/60.)*k
		s.rule(mid+way*(150. if i%5==0 else 172.),mid+way*186.,INK,(11. if i%5==0 else 4.)*k)
	for hand: Array in [[second/43200.,112.,17.,INK],[floorf(second/60.)/60.,164.,12.,INK],[second/60.,150.,4.,ORANGE]]:
		var way := Vector2.from_angle(TAU*float(hand[0])-PI*.5)*k
		s.rule(mid-way*34.,mid+way*float(hand[1]),hand[3],float(hand[2])*k)
	s.dot(mid,10.*k,ORANGE)

func _tell_map() -> Dictionary:
	var at := Crescent.map(campus._frame*Crescent.DOCK)
	return {"here": campus.home_stop, "at": at.snappedf(.05), "riding": now.trip!=null}

func _on_map(km: Vector2) -> Vector2:
	const K := 23.6
	return Vector2(12.+(km.x+20.6)*K,776.-(km.y+11.)*K)

var _shapes := {}
func _shape(id: String, make: Callable) -> PackedVector2Array:
	if not _shapes.has(id): _shapes[id] = make.call()
	return _shapes[id]

func _paint_map(s: Sheet, d: Dictionary) -> void:
	s.box(Rect2(Vector2.ZERO,s.size),PAPER)
	s.box(Rect2(0.,84.,600.,700.),SEA)
	for i in Crescent.COASTS.size():
		var coast := _shape("coast%d" % i,func() -> PackedVector2Array:
			var out := PackedVector2Array()
			for p in Crescent.coast(i): out.append(_on_map(Crescent.map(Vector3(p.x,0.,p.y))))
			return out)
		s.draw_colored_polygon(coast,LAND)
		s.path(coast+PackedVector2Array([coast[0]]),Color(.60,.58,.51),1.6)
	for id: String in Crescent.stops():
		s.path(_shape(id,func() -> PackedVector2Array:
			var line := Crescent.leg(id)
			var out := PackedVector2Array()
			for k in 81: out.append(_on_map(Crescent.map(line.place(line.length*k/80.))))
			return out),ORANGE,7.)
	var foot := _on_map(Crescent.STOPS.research.at)
	var top := _on_map(Vector2(Crescent.SUMMIT.x,Crescent.SUMMIT.y))
	s.draw_dashed_line(foot,top,INK,3.,9.)
	s.draw_colored_polygon(PackedVector2Array([top+Vector2(-13.,9.),top+Vector2(13.,9.),top+Vector2(0.,-14.)]),INK)
	s.words(top+Vector2(0.,-32.),"Observatory",20,INK,0,700)
	for id: String in Crescent.stops():
		var p := _on_map(Crescent.map(Crescent.frame(id)*Crescent.DOCK))
		var here: bool = id==d.here and not d.riding
		s.dot(p,14. if here else 11.,ORANGE if here else INK)
		s.dot(p,6.,PAPER)
		# Names lie clear of the line and of each other.
		var side := -1 if id in ["terrace","launch","air"] else 1
		var name_: String = Crescent.STOPS[id].name
		var wide := HudTheme.font("disp",700).get_string_size(name_,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x+18.
		var box_ := Rect2(p.x+(20. if side<0 else -20.-wide),p.y-17.,wide,34.)
		# Trade's goes under the bend, or it would run over the Airport, and Research's under the line, off the observatory.
		if id=="trade": box_.position = Vector2(p.x-34.,p.y+38.)
		elif id=="research": box_.position = Vector2(p.x+4.,p.y+26.)
		box_.position.x = clampf(box_.position.x,4.,596.-wide)
		s.box(box_,PAPER,5.)
		s.words(box_.position+Vector2(9.,17.),name_,23,INK,-1,700)
	if d.riding:
		var p := _on_map(d.at)
		s.dot(p,12.,PAPER)
		s.dot(p,8.,ORANGE)
	s.box(Rect2(0.,0.,600.,84.),INK)
	s.words(Vector2(30.,42.),"The Crescent",38,PAPER,-1,700)
	s.words(Vector2(556.,42.),"N",22,PAPER,0,700)
	s.rule(Vector2(556.,28.),Vector2(556.,10.),PAPER,4.)
	s.words(Vector2(30.,812.),"You are here: "+Crescent.STOPS[d.here].name if not d.riding else "Where this train is",24,INK,-1,700)
	var y := 845.
	for id: String in Crescent.stops():
		if id==d.here: continue
		var line_ := _quickest(d.here,id)
		s.words(Vector2(30.,y),Crescent.STOPS[id].name,20,INK)
		s.words(Vector2(570.,y),line_,20,INK,1)
		y += 26.

func _quickest(from: String, to: String) -> String:
	var least := INF
	for way: int in [1,-1]:
		var at := from
		var t := -9.
		while at!=to:
			var next := Crescent.after(at,way)
			t += Crescent.leg(at if way>0 else next).duration+9.
			at = next
		least = minf(least,t)
	return "%d min" % roundi(least/60.)

func _tell_weather() -> Dictionary:
	return {"time": time(now.hour), "sky": now.sky}

func _paint_weather(s: Sheet, d: Dictionary) -> void:
	var k := s.size.y/300.
	s.box(Rect2(Vector2.ZERO,s.size),Color(.05,.09,.13))
	s.words(Vector2(24.,40.)*k,d.sky.get("name","Fair"),roundi(40*k),WHITE,-1,600)
	s.words(Vector2(s.size.x-24.*k,40.*k),d.time,roundi(28*k),GREY,1)
	var rows := [["Air","%d °C" % roundi(d.sky.get("temp",14.))],["Wind","%d m/s %s" % [roundi(d.sky.get("wind",3.)),d.sky.get("from","SW")]],["Rain","%.1f mm/h" % d.sky.get("rain",0.) if d.sky.get("rain",0.)>0. else "None"],["Cloud","%d%%" % roundi(100.*d.sky.get("cover",.3))]]
	for i in rows.size():
		s.words(Vector2(24.,104.+46.*i)*k,rows[i][0],roundi(24*k),GREY)
		s.words(Vector2(s.size.x-24.*k,(104.+46.*i)*k),rows[i][1],roundi(26*k),WHITE,1)

func _tell_pads() -> Dictionary:
	var out := {"time": time(now.hour), "sky": now.sky, "rows": []}
	for id: String in Crescent.PADS:
		var pad: Dictionary = Crescent.PADS[id]
		var car: Dictionary = Vehicles.get_vehicle(pad.vehicle)
		out.rows.append([pad.name,car.name,"%.1f km" % (Crescent.frame("launch").origin.distance_to(Crescent.frame(id).origin)/1000.)])
	return out

func _paint_pads(s: Sheet, d: Dictionary) -> void:
	var k := s.size.y/450.
	s.box(Rect2(Vector2.ZERO,s.size),Color(.03,.055,.07))
	s.words(Vector2(30.,36.)*k,"The pads",roundi(30*k),WHITE,-1,600)
	s.words(Vector2(s.size.x-30.*k,36.*k),d.time,roundi(30*k),WHITE,1)
	# A gust over this and nobody works on the towers.
	var calm: bool = d.sky.get("gust",d.sky.get("wind",3.))<18.
	var wide := (s.size.x-90.*k)/3.
	for i in d.rows.size():
		var r := Rect2(Vector2(30.*k+(wide+15.*k)*i,72.*k),Vector2(wide,340.*k))
		s.box(r,Color(.07,.12,.15),10.*k)
		s.words(r.position+Vector2(22.,36.)*k,d.rows[i][0],roundi(30*k),WHITE,-1,700)
		s.words(r.position+Vector2(22.,80.)*k,d.rows[i][1],roundi(26*k),CYAN)
		s.box(Rect2(r.position+Vector2(22.,116.)*k,Vector2(wide-44.*k,52.*k)),GREEN if calm else ORANGE,8.*k)
		s.words(r.position+Vector2(wide*.5,142.*k),"On the pad" if calm else "Held for wind",roundi(26*k),Color(.03,.055,.07),0,700)
		for j in 3:
			var y := (208.+42.*j)*k
			s.words(r.position+Vector2(22.*k,y),["From here","Wind","Cloud"][j],roundi(23*k),GREY)
			s.words(r.position+Vector2(wide-22.*k,y),[d.rows[i][2],"%d m/s" % roundi(d.sky.get("wind",3.)),"%d%%" % roundi(100.*d.sky.get("cover",.3))][j],roundi(24*k),WHITE,1)

# THE PADS' CAMERAS

## How fine the picture is, and how long each pad has it, s.
const LENS := Vector2i(960,420)
const DWELL := 12
var _at := Vector3.ZERO
var _lens: Camera3D = null
var _shot := {}
var _taken := {}

# A picture a second of one pad after another, and only while she is in the room that shows it.
func _tell_camera() -> Dictionary:
	var park := campus.parks.get("launch") as LaunchPark
	var second := floori(now.hour*3600.)
	# The picture is there a beat after it was asked for.
	_shot = _taken
	if park==null or _taken.get("second")==second or not _taken.is_empty() and not park.watched(_at): return _shot
	var id: String = Crescent.PADS.keys()[posmod(second/DWELL,Crescent.PADS.size())]
	if not campus.areas.has(id): return _shot
	_shoot(id)
	_taken = {"second": second, "id": id}
	return _shot

func _shoot(id: String) -> void:
	if _lens==null:
		var port := SubViewport.new()
		port.size = LENS
		port.positional_shadow_atlas_size = 0
		port.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_lens = Camera3D.new()
		_lens.near = 1.
		_lens.far = 20000.
		_lens.fov = 30.
		port.add_child(_lens)
		add_child(port)
	# The campus's own light and haze as they are now, and the curve that the screen's picture otherwise gets from
	# postfx.gd.
	_lens.environment = campus.env.duplicate()
	_lens.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	_lens.environment.tonemap_exposure = .55
	var stand := campus.global_transform*campus._frame.affine_inverse()*Crescent.frame(id)
	var tall: float = {"pad-a": 125., "pad-b": 84., "pad-c": 146.}[id]
	var from_ := stand.origin+Basis(Vector3.UP,.62)*Vector3(campus.sun_way.x,0.,campus.sun_way.z).normalized()*tall*2.8+Vector3.UP*9.
	_lens.global_transform = Transform3D(Basis.looking_at(stand.origin+Vector3.UP*tall*.5-from_),from_)
	(_lens.get_parent() as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE
	# A pad too far off to be drawn for her is there for its camera.
	if campus.areas[id].visible: return
	campus.areas[id].visible = true
	campus.island.far_pads[id].visible = false
	RenderingServer.frame_post_draw.connect(campus._settle,CONNECT_ONE_SHOT)

func _paint_camera(s: Sheet, d: Dictionary) -> void:
	s.box(Rect2(Vector2.ZERO,s.size),Color(.03,.055,.07))
	if d.is_empty(): return
	var seen := (_lens.get_parent() as SubViewport).get_texture()
	# As much of it as the screen's own shape takes.
	var wide := minf(LENS.x,LENS.y*s.size.x/s.size.y)
	var tall := wide*s.size.y/s.size.x
	s.draw_texture_rect_region(seen,Rect2(Vector2.ZERO,s.size),Rect2(.5*(LENS.x-wide),.5*(LENS.y-tall),wide,tall))
	var k := s.size.y/400.
	var pad: Dictionary = Crescent.PADS[d.id]
	s.box(Rect2(0.,s.size.y-46.*k,s.size.x,46.*k),Color(.03,.045,.06,.78))
	s.words(Vector2(20.*k,s.size.y-23.*k),"%s   %s" % [pad.name,LaunchShows.short(pad.vehicle)],roundi(24*k),WHITE,-1,700)
	var second: int = posmod(d.second,86400)
	s.words(Vector2(s.size.x-20.*k,s.size.y-23.*k),"%02d:%02d:%02d" % [second/3600,second/60%60,second%60],roundi(24*k),WHITE,1)

# WHAT A CAR HAS

func _tell_dash() -> Dictionary:
	var car := campus.cars.driven
	if car==null: return {}
	return {"speed": roundi(absf(car.pace())*3.6), "gear": "P" if car.still() and car.hand else ("R" if car.reversing else "D"), "time": time(now.hour), "air": "%d °C" % roundi(now.sky.get("temp",14.)),
		"run": "%.1f km" % (car.run/1000.), "lamps": campus.skies.lamps()>.05, "hand": car.hand}

func _paint_dash(s: Sheet, d: Dictionary) -> void:
	var k := s.size.y/200.
	s.box(Rect2(Vector2.ZERO,s.size),Color(.012,.016,.022))
	if d.is_empty(): return
	var mid := s.size.x*.5
	# From her seat the wheel's rim is in front of the lower half.
	var wide := s.words(Vector2(mid,42.*k),str(d.speed),roundi(82*k),WHITE,0,600)
	s.words(Vector2(mid+wide*.5+10.*k,56.*k),"km/h",roundi(24*k),GREY)
	for i in 3:
		var on: bool = ["P","R","D"][i]==d.gear
		s.words(Vector2((38.+38.*i)*k,40.*k),["P","R","D"][i],roundi((40 if on else 28)*k),CYAN if on else Color(.25,.29,.32),0,700)
	s.words(Vector2(s.size.x-22.*k,40.*k),d.time,roundi(36*k),WHITE,1)
	s.words(Vector2(s.size.x-22.*k,84.*k),d.air,roundi(28*k),GREY,1)
	s.words(Vector2(24.*k,84.*k),d.run,roundi(28*k),GREY)
	if d.lamps: s.words(Vector2(s.size.x-22.*k,124.*k),"Lamps",roundi(26*k),GREEN,1)
	if d.hand and d.gear!="P": s.words(Vector2(24.*k,124.*k),"Brake",roundi(26*k),ORANGE)

func _tell_guide() -> Dictionary:
	var car := campus.cars.driven
	if car==null: return {}
	return {"at": Vector2(car.at.x,car.at.z).snappedf(12.), "yaw": snappedf(car.yaw,.05), "next": _ahead(car)}

# The stop the road leads to the way the car points, and how far it is.
func _ahead(car: Motorcar) -> Array:
	var roads := Roads.held()
	var s := roads.nearest(Vector2(car.at.x,car.at.z))
	var way := 1. if Basis(Vector3.UP,car.yaw).z.dot(roads.pose(s).basis.z)>0. else -1.
	var best := ["",INF]
	for id: String in _marks(): 
		var gap: float = (_marks()[id]-s)*way
		if gap>60. and gap<best[1]: best = [Crescent.STOPS[id].name,gap]
	return [best[0],"%.1f km" % (best[1]/1000.)] if best[0]!="" else ["The road ends here",""]

var _along := {}
func _marks() -> Dictionary:
	if _along.is_empty():
		for id: String in Crescent.STOPS:
			var at := Crescent.stand(id).origin
			_along[id] = Roads.held().nearest(Vector2(at.x,at.z))
	return _along

func _paint_guide(s: Sheet, d: Dictionary) -> void:
	# Metres to a pixel.
	const EACH := 5.
	s.box(Rect2(Vector2.ZERO,s.size),SEA.darkened(.55))
	if d.is_empty(): return
	var mid := s.size*Vector2(.5,.66)
	# The way it points is up.
	var turn := Transform2D(d.yaw,mid)*Transform2D(0.,Vector2.ONE/EACH,0.,Vector2.ZERO)*Transform2D(0.,-d.at)
	for i in Crescent.COASTS.size(): s.draw_colored_polygon(turn*Crescent.coast(i),Color(.16,.18,.19))
	var reach := s.size.length()*EACH
	for id: String in Crescent.stops():
		var line := Crescent.leg(id)
		s.path(turn*_near(line.points,d.at,reach),ORANGE.darkened(.25),4.)
	s.path(turn*_near(Roads.held().way.points,d.at,reach),Color(.86,.88,.88),9.)
	for id: String in Crescent.STOPS:
		var at := Crescent.frame(id)*Crescent.DOCK
		var p := turn*Vector2(at.x,at.z)
		if not Rect2(Vector2.ZERO,s.size).grow(-10.).has_point(p): continue
		s.dot(p,9.,ORANGE)
		s.words(p+Vector2(14.,0.),Crescent.STOPS[id].name,22,WHITE)
	s.draw_colored_polygon(PackedVector2Array([mid+Vector2(0.,-17.),mid+Vector2(12.,14.),mid+Vector2(0.,7.),mid+Vector2(-12.,14.)]),CYAN)
	s.box(Rect2(0.,0.,s.size.x,46.),Color(.03,.045,.06))
	s.words(Vector2(18.,23.),d.next[0],26,WHITE,-1,600)
	s.words(Vector2(s.size.x-18.,23.),d.next[1],26,CYAN,1,600)

# The part of a line within `reach` of a point, with one more at either end.
static func _near(points: PackedVector2Array, at: Vector2, reach: float) -> PackedVector2Array:
	var first := -1
	var last := -1
	for i in points.size():
		if points[i].distance_squared_to(at)>reach*reach: continue
		if first<0: first = i
		last = i
	return points.slice(maxi(first-1,0),last+2) if first>=0 else PackedVector2Array()

# The board in a minibus's brow, and the one inside.
func _tell_route() -> String:
	var car := campus.cars.driven
	return "Not in service" if car==null or car.kind!="coach" else _ahead(car)[0]

func _paint_route(s: Sheet, to: String) -> void:
	s.box(Rect2(Vector2.ZERO,s.size),Color(.01,.01,.012))
	s.words(s.size*.5,to,roundi(s.size.y*.52),Color(1.,.72,.30),0,600)

func _tell_onward() -> Dictionary:
	return {"time": time(now.hour), "to": _tell_route()}

func _paint_onward(s: Sheet, d: Dictionary) -> void:
	s.box(Rect2(Vector2.ZERO,s.size),NIGHT)
	s.words(Vector2(24.,s.size.y*.5),d.to,roundi(s.size.y*.34),GLOW,-1,600)
	s.words(Vector2(s.size.x-24.,s.size.y*.5),d.time,roundi(s.size.y*.30),DIM,1)
