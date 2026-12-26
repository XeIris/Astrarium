class_name IslandMap
extends Control

# The Expedition's map of the island. A small one in the corner follows her, turned the way she looks. On a key
# it opens to the whole island, north up, to drag and to zoom. All of it is read from what is there: the ground from the
# heights she walks on (island_map.gdshader), and each area's floors, roofs and trees from its Precinct.

const SMALL := 216.0
const EDGE := 20.0
const STRIP := 24.0
## Metres to a pixel: on foot, at speed on the road, and on the line.
const ON_FOOT := .75
const ON_ROAD := 3.0
const ON_LINE := 9.0
## The nearest and the furthest the open map goes.
const NEAR := .4
const FAR := 60.0
const SEEN := [Expedition.At.FOOT, Expedition.At.DRIVE, Expedition.At.REST, Expedition.At.WINDOW]
const ROAD := Color("c9cbc6")
const LINE := Color("d8804a")
const PAVED := Color("6a6f6b")
const LAWN := Color("40593c")
const LEAF := Color("2b4529")
const ROOF := Color("c4c7c3")
const PALE := Color("e6eaf0")
const HER := Color("7fd4e8")

## What each place's parts are called and where, in its own metres.
const NAMES := {
	"terrace": [["Planning room", 0.0, 12.5], ["Shuttle", 20.6, 0.0], ["Library", 86.0, 74.0], ["Planetarium", -72.0, 62.0], ["Lecture hall", -74.0, 118.0], ["Her room", 127.0, 88.0], ["Station", 146.0, 212.0], ["Car park", 80.0, 284.0], ["The green", 22.0, 122.0]],
	"launch": [["Launch control", 86.0, 158.0], ["Suit-up", 120.0, 159.0], ["Station", 146.0, 212.0], ["Rocket garden", 101.0, 97.0], ["Car park", 42.0, 150.0], ["Overlook", 66.0, 230.0]],
	"make": [["Assembly hall", -188.0, 212.0], ["Station", 146.0, 212.0], ["Machine shop", 65.0, 100.0], ["Payload hall", 68.0, 316.0], ["Hangar", -82.0, 69.0], ["Canteen", -4.0, 262.0], ["Car park", 105.0, 366.0]],
	"air": [["Terminal", 39.0, 212.0], ["Station", 146.0, 212.0], ["Control tower", 34.0, 346.0], ["Hangars", -245.0, -6.0], ["Apron", -180.0, 230.0], ["Car park", 105.0, 332.0]],
	"trade": [["Market", 62.0, 132.0], ["Station", 146.0, 212.0], ["Exhibition hall", 66.0, 296.0], ["Harbour", -100.0, 300.0], ["Café", -22.0, 243.0], ["Beach", -22.0, -40.0], ["Lighthouse", -202.0, 257.0], ["Car park", 105.0, 366.0]],
	"research": [["Field lab", 66.0, 121.0], ["Station", 146.0, 212.0], ["Instrument shop", 66.0, 300.0], ["Ground station", 88.0, 52.0], ["Cable car", -19.0, 212.0], ["Pine court", 62.0, 193.0], ["Car park", 105.0, 366.0]],
	"summit": [["Observatory", -90.0, 206.0], ["Refuge", -62.0, 258.0], ["Lookout", 14.6, 296.0], ["Cable car", -20.0, 212.0]],
}

var expedition: Expedition
## Whether the whole island is open.
var wide := false
var _land := ColorRect.new()
var _world := Node2D.new()
var _marks := Marks.new()
var _plans := {}
var _beds := {}
var _bed := ""
var _campus: Campus = null
# What the open map shows: its middle, on the terrace's metres, and how many of them there are to a pixel.
var _middle := Vector2.ZERO
var _each := 0.0
var _small := ON_FOOT
var _north := 0.0
# Parts of the ways near enough to show, and what they were picked for.
var _ways: Array = []
var _picked := Vector3.INF
# The buildings of each block of a town that has been near enough to draw, and the blocks still to be drawn.
var _town := Node2D.new()
var _blocks := {}
var _wanted: Array = []
var _told := false

func _init() -> void:
	clip_contents = true
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_land.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.map = self
	_world.add_child(_town)
	for part: CanvasItem in [_land, _world, _marks]: add_child(part)
	_land.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var north := Crescent.bearing(0.0)
	_north = -PI*.5-atan2(north.z, north.x)

func open(on: bool) -> void:
	wide = on
	mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
	_picked = Vector3.INF
	follow(0.0)
	if on: _fit()

# All of the island, as large as it goes.
func _fit() -> void:
	var points := Crescent.coast(0)+Crescent.coast(1)
	var island := Rect2(points[0].rotated(_north), Vector2.ZERO)
	for p in points: island = island.expand(p.rotated(_north))
	_middle = island.get_center().rotated(-_north)
	_each = clampf(maxf(island.size.x/(size.x-60.0), island.size.y/(size.y-60.0)), NEAR, FAR)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask&MOUSE_BUTTON_MASK_LEFT:
		_middle -= (e.relative as Vector2).rotated(-_north)*_each
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom(.86 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0/.86, e.position)
	elif e is InputEventPanGesture: zoom(pow(1.06, e.delta.y), e.position)
	elif e is InputEventMagnifyGesture: zoom(1.0/e.factor, e.position)
	accept_event()

## Closer or further, with what is under `on` kept there.
func zoom(by: float, on: Vector2) -> void:
	var was := _each
	_each = clampf(_each*by, NEAR, FAR)
	_middle += (on-size*.5).rotated(-_north)*(was-_each)

## Once a frame: where she is, and what is there to be seen.
func follow(dt: float) -> void:
	var ex := expedition
	visible = ex != null and ex.active and ex.campus != null and ex.at in SEEN and ex.place != Expedition.MOON
	if not visible: return
	if ex.campus != _campus: _forget()
	var room := get_parent_area_size()
	if wide:
		# Clear of the prompt along the bottom.
		size = Vector2(minf(room.x-96.0, room.y*1.35), room.y-124.0).round()
		position = Vector2(roundf((room.x-size.x)*.5), 28.0)
	else:
		size = Vector2(SMALL, SMALL+STRIP)
		position = Vector2(room.x-SMALL-EDGE, EDGE)
	var home := here()
	var pace := absf(ex.campus.cars.driven.pace()) if ex.at == Expedition.At.DRIVE else 0.0
	var want := ON_LINE if ex.trip != null else lerpf(1.6, ON_ROAD, smoothstep(3.0, 20.0, pace)) if ex.at == Expedition.At.DRIVE else ON_FOOT
	_small = want if dt <= 0.0 else lerpf(_small, want, 1.0-exp(-dt*1.6))
	var mid := size*.5 if wide else Vector2(SMALL*.5, SMALL*.58)
	var each := _each if wide else _small
	var at := _middle if wide else Vector2(home.origin.x, home.origin.z)
	# The way she looks is up.
	var ahead := Basis(Vector3.UP, _looks()).z
	var turn := _north if wide else -PI*.5-atan2(ahead.z, ahead.x)
	_world.transform = Transform2D(turn, Vector2.ONE/each, 0.0, mid)*Transform2D(0.0, -at)
	_plan(at, each)
	_build(each)
	_ground(at, each, turn, mid)
	_pick(at, each)
	_marks.each = each
	_marks.turn = turn
	_marks.queue_redraw()

## Her, in the terrace's metres.
func here() -> Transform3D:
	var ex := expedition
	if ex.at == Expedition.At.DRIVE:
		var car := ex.campus.cars.driven
		return Transform3D(Basis(Vector3.UP, car.yaw+PI), car.at)
	return ex.campus._frame*Transform3D(Basis(Vector3.UP, ex.motion.yaw), ex.motion.pos)

# Which way the view goes, about the terrace's +y.
func _looks() -> float:
	var ex := expedition
	if ex.at == Expedition.At.DRIVE: return ex._trail+ex.aim.x if ex.outside else ex.campus.cars.driven.yaw+PI
	return ex.yaw+ex.campus._frame.basis.get_euler().y

func _forget() -> void:
	_campus = expedition.campus
	for id: String in _plans: _plans[id].queue_free()
	_plans.clear()
	for key: Array in _blocks: _blocks[key].queue_free()
	_blocks.clear()
	_wanted.clear()
	_told = false
	_beds.clear()
	_bed = ""
	_picked = Vector3.INF
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ui/island_map.gdshader")
	var country: ShaderMaterial = _campus.finishes.country
	for key: String in ["tall", "covers"]: mat.set_shader_parameter(key, country.get_shader_parameter(key))
	for key: String in ["country_x", "country_z"]: mat.set_shader_parameter(key, _campus.water.get_shader_parameter(key))
	mat.set_shader_parameter("level", Crescent.WATER)
	mat.set_shader_parameter("country_step", Country.held().step)
	_land.material = mat

# The floors and roofs of each place that is there.
func _plan(at: Vector2, each: float) -> void:
	for id: String in NAMES:
		if not _plans.has(id):
			var on: Precinct = _campus.ground if id == "terrace" else _campus.parks.get(id)
			if on == null: continue
			var plan := Plan.new()
			plan.id = id
			plan.on = on
			plan.campus = _campus
			plan.transform = flat(Crescent.frame(id))
			_plans[id] = plan
			_world.add_child(plan)
			break
		_plans[id].visible = each < 24.0 and _plans[id].position.distance_to(at) < 900.0+size.length()*each

# A town's streets come with the ground they are painted on, and its buildings a few blocks at a time.
const HOUSES := 3.4
func _build(each: float) -> void:
	if not _told and _campus.finishes.country.get_shader_parameter("town_index") != null:
		_told = true
		for key: String in ["index", "blocks", "step", "at", "size", "from", "kind"]: _land.material.set_shader_parameter("town_"+key, _campus.finishes.country.get_shader_parameter("town_"+key))
	_town.visible = each < HOUSES
	if not _town.visible: return
	for i in mini(3, _wanted.size()):
		var key: Array = _wanted.pop_back()
		var block := Block.new()
		block.draw_of(key[0], key[1])
		_blocks[key] = block
		_town.add_child(block)

# What is within reach and not drawn yet, the nearest of it last.
func _want(at: Vector2, reach: float) -> void:
	_wanted.clear()
	for q in Towns.held().quarters:
		if q.at.distance_to(at) > q.reach+reach: continue
		for cell: Vector2i in q.ground:
			var gap := q.middle(cell).distance_to(at)
			if gap < reach and not _blocks.has([q, cell]): _wanted.append([q, cell, gap])
	_wanted.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	for i in _wanted.size(): _wanted[i] = [_wanted[i][0], _wanted[i][1]]

# The buildings of one block from above, as one list of triangles.
class Block extends Node2D:
	var _points := PackedVector2Array()
	var _tones := PackedColorArray()
	var _index := PackedInt32Array()

	func draw_of(q: Towns.Quarter, cell: Vector2i) -> void:
		for lot in Towns.held().lots(q, cell):
			var to := lot.pose(q)
			for mass: Array in TownKit.model(lot.id).masses:
				var box: AABB = mass[0]
				if box.end.y < 2.4: continue
				var first := _points.size()
				for p: Vector3 in [box.position, Vector3(box.end.x, 0.0, box.position.z), box.end, Vector3(box.position.x, 0.0, box.end.z)]:
					var home := to*p
					_points.append(Vector2(home.x, home.z))
					_tones.append(ROOF.darkened(.40-.38*clampf(box.end.y/70.0, 0.0, 1.0)))
				for k: int in [0, 1, 2, 0, 2, 3]: _index.append(first+k)
		if q.ground[cell] != Towns.PANELS and q.ground[cell] != Towns.FIELD:
			for row: Array in Towns.held().trees(q, cell):
				if row[0] == "shrub_a": continue
				var first := _points.size()
				for k in 6:
					_points.append((row[1] as Vector2)+Vector2.from_angle(TAU*k/6.0)*2.4)
					_tones.append(LEAF)
				for k in 4: _index.append_array([first, first+k+1, first+k+2])

	func _draw() -> void:
		if not _index.is_empty(): RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _index, _points, _tones)

static func flat(t: Transform3D) -> Transform2D:
	return Transform2D(Vector2(t.basis.x.x, t.basis.x.z), Vector2(t.basis.z.x, t.basis.z.z), Vector2(t.origin.x, t.origin.z))

func _ground(at: Vector2, each: float, turn: float, mid: Vector2) -> void:
	var best := "terrace"
	var least := INF
	for id: String in ["terrace"]+_campus.fields.keys():
		var gap := at.distance_to(_flat(Crescent.frame(id)*Vector3(60.0, 0.0, 200.0)))
		if gap < least:
			least = gap
			best = id
	var mat: ShaderMaterial = _land.material
	if best != _bed:
		_bed = best
		if not _beds.has(best):
			var of: Campus.Field = _campus.around() if best == "terrace" else _campus.fields[best]
			_beds[best] = [of, ImageTexture.create_from_image(Image.create_from_data(of.grid.x, of.grid.y, false, Image.FORMAT_RF, of.tall.to_byte_array()))]
		var field: Campus.Field = _beds[best][0]
		var step := field.rect.size/Vector2(field.grid-Vector2i.ONE)
		var to := Crescent.frame(best).affine_inverse()
		mat.set_shader_parameter("bed", _beds[best][1])
		mat.set_shader_parameter("bed_at", Vector4(field.rect.position.x-.5*step.x, field.rect.position.y-.5*step.y, field.grid.x*step.x, field.grid.y*step.y))
		mat.set_shader_parameter("bed_x", Vector3(to.basis.x.x, to.basis.z.x, to.origin.x))
		mat.set_shader_parameter("bed_z", Vector3(to.basis.x.z, to.basis.z.z, to.origin.z))
		mat.set_shader_parameter("bed_up", Crescent.frame(best).origin.y)
	mat.set_shader_parameter("size", size)
	mat.set_shader_parameter("pivot", mid)
	mat.set_shader_parameter("middle", at)
	mat.set_shader_parameter("each", each)
	mat.set_shader_parameter("turn", Vector2(cos(turn), sin(turn)))

static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)

# The stretches of road and line within sight, picked again only after going some way.
func _pick(at: Vector2, each: float) -> void:
	var reach := size.length()*each*.75
	if absf(_picked.z-reach) < reach*.2 and Vector2(_picked.x, _picked.y).distance_to(at) < reach*.25: return
	_picked = Vector3(at.x, at.y, reach)
	_ways.clear()
	var roads := Roads.held()
	var step := clampi(int(each*.5), 1, 12)
	for row: Array in roads.rockets: _take(row[0].points, step, at, reach*1.5, [Color("8f8263"), 40.0, 2.0])
	_take(roads.way.points, step, at, reach*1.5, [ROAD, 7.4, 2.4])
	for leg: Array in Crescent.legs(): _take(leg[1].points, step, at, reach*1.5, [LINE, 2.9, 2.0])
	for line in Trams.lines(): _take(line.way.points, step, at, reach*1.5, [tone(line.id), 2.4 if line.loop else 5.6, 1.4])
	if each < HOUSES: _want(at, reach)
	var cable := Crescent.lift()
	_take(PackedVector2Array([_flat(cable.a), _flat(cable.b)]), 1, at, INF, [LINE, 1.0, 1.0])

static func tone(line: String) -> Color:
	return (TramView.COLOURS[line] as Color).linear_to_srgb().lightened(.18)

func _take(points: PackedVector2Array, step: int, at: Vector2, reach: float, how: Array) -> void:
	var run := PackedVector2Array()
	for i in range(0, points.size()+step-1, step):
		var p := points[mini(i, points.size()-1)]
		if p.distance_squared_to(at) < reach*reach: run.append(p)
		elif not run.is_empty():
			_ways.append([run, how])
			run = PackedVector2Array()
	if run.size() > 1: _ways.append([run, how])

# One place from above, drawn once in its own metres.
class Plan extends Node2D:
	var id := ""
	var on: Precinct
	var campus: Campus

	func _draw() -> void:
		var laid: Array[Rect2] = []
		if on is Terrace:
			draw_rect(Terrace.GREEN, LAWN)
			for r: Rect2 in on.floors: if r.size.x*r.size.y < 20000.0: laid.append(r)
			for walk: Dictionary in Terrace.WALKS: draw_line(walk.from, walk.to, PAVED, 2.0*walk.half)
		elif on is District: laid.append_array(on.hard)
		elif on is LaunchPark:
			laid.append_array(on.floors)
			laid.append_array(LaunchYard.HARD)
		for r in laid: draw_rect(r, PAVED)
		if on is LaunchPark: for r: Rect2 in LaunchPark.BEDS: draw_rect(r, LAWN)
		for part: Precinct in [on, on.annex]:
			if part == null: continue
			for t in part.trees: draw_circle(Vector2(t.x, t.z), 2.6, LEAF)
		for box in campus.roofs(on):
			var r := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
			if r.size.x*r.size.y < 16.0: continue
			var c := ROOF.darkened(.30-.25*clampf(box.end.y/30.0, 0.0, 1.0))
			draw_rect(r, c)
			draw_polyline(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]), c, .8, true)

# What lies over it, in pixels: the ways, the stations, the names, the cars, and her.
class Marks extends Control:
	var map: IslandMap
	var each := 1.0
	var turn := 0.0
	var _taken: Array[Rect2] = []

	func _draw() -> void:
		var ex := map.expedition
		if ex == null or ex.campus == null: return
		var to := map._world.transform
		var frame := Rect2(Vector2.ZERO, size if map.wide else Vector2(SMALL, SMALL))
		for row: Array in map._ways:
			var how: Array = row[1]
			draw_polyline(to*(row[0] as PackedVector2Array), how[0], maxf(how[1]/each, how[2]), true)
		if each < 6.0:
			for car: Motorcar in ex.campus.cars.cars.values():
				if car == ex.campus.cars.driven or not ex.campus.cars.kept(car): continue
				var p := to*Vector2(car.at.x, car.at.z)
				if not frame.has_point(p): continue
				draw_set_transform(p, turn-car.yaw)
				var half := Vector2(maxf(car.spec.box.x/each, 1.6), maxf(car.spec.box.y/each, 2.6))
				draw_rect(Rect2(-half, half*2.0), Color("e8c56a"))
			draw_set_transform(Vector2.ZERO)
		_taken.clear()
		if not map.wide: _taken.append(Rect2(_north_at(frame), Vector2.ZERO).grow(10.0))
		_places(to, frame)
		_her(to, frame)
		if map.wide: _word(Vector2(16.0, size.y-18.0), "drag to move    scroll to zoom    %s to close" % _key(), 11, HudTheme.TEXT_DIM, -1)
		else:
			draw_rect(Rect2(0.0, SMALL, SMALL, STRIP), Color(HudTheme.PANEL, .9))
			_word(Vector2(10.0, SMALL+STRIP*.5), _whereabouts(), 11, HudTheme.TEXT, -1)
			_word(Vector2(SMALL-10.0, SMALL+STRIP*.5), _key(), 11, HudTheme.TEXT_DIM, 1)
		_needle(frame)
		draw_rect(Rect2(Vector2.ZERO, size).grow(-.5), HudTheme.BORDER_STRONG, false, 1.0)

	func _key() -> String:
		return Hud.binding_label(map.expedition.main.controls.bindings.foot_map)

	func _whereabouts() -> String:
		var ex := map.expedition
		if not ex.tram.is_empty(): return "%s to %s" % [ex.tram.line.name, ex.tram.line.stops[ex._next_of(ex.tram.line, ex.tram.k)][0]]
		if ex.at == Expedition.At.DRIVE or ex.place == Expedition.ROAD:
			var town := Towns.held().name_at(IslandMap._flat(map.here().origin))
			if town != "": return town
		if ex.trip != null: return "To %s" % Expedition.Trip.name_of(ex.trip.bound)
		return ex.ground.title if ex.ground.title != "" else "Launch"

	# The stops and the pads by name, and close to, what is at each.
	func _places(to: Transform2D, frame: Rect2) -> void:
		var ex := map.expedition
		for id: String in Crescent.STOPS:
			var p := to*IslandMap._flat(Crescent.stand(id).origin)
			if each > 2.0: _spot(p, Crescent.STOPS[id].name, frame, 13 if map.wide else 11, true)
		if each < 14.0:
			for line in Trams.lines():
				for stop: Array in line.stops:
					var p := to*IslandMap._flat(line.point(stop[1]))
					if not frame.has_point(p): continue
					draw_circle(p, 3.4, Color(0.0, 0.0, 0.0, .5), true, -1.0, true)
					draw_circle(p, 2.4, IslandMap.tone(line.id).lightened(.35), true, -1.0, true)
				for k in line.count:
					var tram := line.tram(k, ex.clock)
					var p := to*IslandMap._flat(tram.origin)
					if not frame.has_point(p): continue
					draw_set_transform(p, turn-tram.basis.get_euler().y)
					var half := Vector2(maxf(Trams.BOX.x/each, 1.8), maxf(Trams.BOX.y/each, 4.5))
					draw_rect(Rect2(-half, half*2.0).grow(.8), Color(.02, .03, .04, .6))
					draw_rect(Rect2(-half, half*2.0), IslandMap.tone(line.id).lightened(.2))
					draw_set_transform(Vector2.ZERO)
		if each > 2.0: _spot(to*IslandMap._flat(Crescent.at(Crescent.SUMMIT.x, Crescent.SUMMIT.y)), "The observatory", frame, 11, true)
		for id: String in Crescent.PADS:
			if each < 24.0: _spot(to*IslandMap._flat(Crescent.frame(id).origin), Crescent.PADS[id].name, frame, 11, true)
		# Each town by name, once, though it may have two sets of streets.
		var named := {}
		if each > 1.4:
			for q in Towns.held().quarters:
				if named.has(q.spec.name) or each > 32.0 and q.reach < 700.0: continue
				named[q.spec.name] = true
				_spot(to*q.at, q.spec.name, frame, 12 if map.wide else 11, false)
		if each < 7.0:
			for line in Trams.lines():
				for stop: Array in line.stops:
					if named.has(stop[0]): continue
					named[stop[0]] = true
					_spot(to*IslandMap._flat(line.point(stop[1])), stop[0], frame, 10, false)
		if each > 4.5: return
		for id: String in NAMES:
			if not map._plans.has(id) or not map._plans[id].visible: continue
			for row: Array in NAMES[id]:
				if each > 2.0 and row[0] == "Station": continue
				_spot(to*(map._plans[id].transform*Vector2(row[1], row[2])), row[0], frame, 11 if map.wide else 10, false)

	func _spot(p: Vector2, name_: String, frame: Rect2, px: int, dot: bool) -> void:
		if not frame.grow(-4.0).has_point(p): return
		var face := HudTheme.font("disp", 600)
		var long := face.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
		var tries := [Vector2(-long.x*.5, 0.0)]
		if dot:
			draw_circle(p, 4.5, Color(0.0, 0.0, 0.0, .55), true, -1.0, true)
			draw_circle(p, 3.2, LINE.lightened(.25), true, -1.0, true)
			tries = [Vector2(9.0, 0.0), Vector2(-9.0-long.x, 0.0), Vector2(-long.x*.5, long.y*.5+7.0), Vector2(-long.x*.5, -long.y*.5-7.0)]
		# Within the frame and clear of the other names, on whichever side of its place that is.
		for off: Vector2 in tries:
			var x := p.x+off.x
			if not dot: x = clampf(x, frame.position.x+5.0, maxf(frame.position.x+5.0, frame.end.x-5.0-long.x))
			var on := Rect2(Vector2(x, p.y+off.y-long.y*.5), long)
			if not frame.grow(-2.0).encloses(on) or _taken.any(func(r: Rect2) -> bool: return r.intersects(on)): continue
			_taken.append(on.grow(2.0))
			_word(Vector2(x, p.y+off.y), name_, px, PALE, -1)
			return

	func _word(at: Vector2, text: String, px: int, c: Color, side: int) -> void:
		var face := HudTheme.font("disp", 600)
		var long := face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var p := Vector2(at.x-long*.5*(side+1), at.y+.5*(face.get_ascent(px)-face.get_descent(px))).round()
		draw_string_outline(face, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color(.02, .03, .04, .75))
		draw_string(face, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)

	# An arrow the way she faces, in a fan of what she sees.
	func _her(to: Transform2D, frame: Rect2) -> void:
		var home := map.here()
		var p := to*IslandMap._flat(home.origin)
		p = p.clamp(frame.position+Vector2.ONE*10.0, frame.end-Vector2.ONE*10.0)
		var ahead := func(yaw: float) -> Vector2: return Vector2(sin(yaw), cos(yaw)).rotated(turn)
		var looks: Vector2 = ahead.call(map._looks())
		var fan := PackedVector2Array([p])
		for k in 9: fan.append(p+looks.rotated(-.48+.12*k)*46.0)
		var fade := PackedColorArray([Color(HER, .34)])
		for k in 9: fade.append(Color(HER, 0.0))
		draw_polygon(fan, fade)
		var way: Vector2 = ahead.call(home.basis.get_euler().y)
		var side := way.orthogonal()
		var tip := func(k: float) -> PackedVector2Array: return PackedVector2Array([p+way*9.0*k, p+side*6.0*k-way*6.5*k, p-way*3.2*k, p-side*6.0*k-way*6.5*k])
		draw_colored_polygon(tip.call(1.35), Color(.02, .03, .04, .8))
		draw_colored_polygon(tip.call(1.0), Color.WHITE)

	# Which way north is, on the frame's edge.
	func _north_at(frame: Rect2) -> Vector2:
		var north := Crescent.bearing(0.0)
		var way := Vector2(north.x, north.z).normalized().rotated(turn)
		var room := frame.size*.5-Vector2.ONE*12.0
		return frame.get_center()+way*minf(room.x/maxf(absf(way.x), 1e-3), room.y/maxf(absf(way.y), 1e-3))

	func _needle(frame: Rect2) -> void:
		if map.wide: return
		var p := _north_at(frame)
		draw_circle(p, 8.5, Color(.02, .03, .04, .7), true, -1.0, true)
		_word(p, "N", 11, HudTheme.TEXT, 0)
