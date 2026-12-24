extends Node

# The campus from fixed cameras, to compare how it looks and what it costs.
#   Godot --path . res://tools/campusshots.tscn -- settings=default title=0 shots=/abs/dir [area=train,room] [view=car_aisle]
# `perf=1` times each view with vsync off instead of only photographing it: median frame,
# draw calls and primitives, as JSON in the same directory. Needs a window. `quality=` and
# `lighting=` pick the settings (low|medium|high|ultra, low|medium|high). To try something without
# editing it: `env.ssao_enabled=true`, `finish.terrazzo.gloss=.1`, `finish.wall.tint=b0a090`.

const SIZE := Vector2i(1600, 900)
const BATCH := 24
## area -> {name: [place, camera, target, fov, options]}. Places are Expedition's; a camera is in the
## place's metres. `ride` is seconds since a ride's doors shut, `her` where she stands and faces.
const D := Crescent.DOCK
const VIEWS := {
	"train": {
		"car_aisle": ["train", D+Vector3(.15, 1.62, 9.6), D+Vector3(-.1, 1.05, -6.0), 58.0, {"ride": 40.0}],
		"car_seat": ["train", D+Vector3(.25, 1.35, 4.9), D+Vector3(-1.1, .55, 2.6), 42.0, {"ride": 40.0}],
		"car_window": ["train", D+Vector3(1.05, 1.3, .3), D+Vector3(-1.7, 1.15, -1.6), 50.0, {"ride": 62.0}],
		"car_door": ["train", D+Vector3(1.1, 1.5, -4.4), D+Vector3(-1.6, 1.1, -6.9), 52.0, {"ride": 1.0}],
		"car_end": ["train", D+Vector3(0.0, 1.55, -7.0), D+Vector3(0.0, 1.45, -12.4), 46.0, {"ride": 40.0}],
		"side_near": ["terrace", D+Vector3(-5.6, 1.7, -9.5), D+Vector3(-1.7, 1.1, -4.0), 52.0, {}],
		"nose": ["train", D+Vector3(-9.0, 2.6, -46.0), D+Vector3(0.0, .8, -33.0), 40.0, {"ride": 48.0}],
		"side_far": ["train", D+Vector3(-30.0, 6.0, -26.0), D+Vector3(0.0, 1.0, 2.0), 42.0, {"ride": 48.0}],
		"seat_near": ["train", D+Vector3(-.35, 1.25, 1.35), D+Vector3(-1.1, .62, 2.35), 48.0, {"ride": 40.0}],
		"seat_back": ["train", D+Vector3(.1, 1.2, 5.75), D+Vector3(-1.0, .55, 4.5), 46.0, {"ride": 40.0}],
		"door_near": ["train", D+Vector3(-.2, 1.5, -5.6), D+Vector3(-1.6, 1.35, -4.9), 50.0, {"ride": 1.0}],
		"ceiling": ["train", D+Vector3(.3, 1.3, 3.4), D+Vector3(-.5, 2.45, 6.2), 60.0, {"ride": 40.0}],
		"gangway": ["train", D+Vector3(-6.5, 1.2, -17.5), D+Vector3(-1.0, .5, -12.3), 40.0, {"ride": 48.0}],
		"lamps": ["train", D+Vector3(-3.6, 1.5, -39.5), D+Vector3(-.4, .3, -35.4), 40.0, {"ride": 48.0}],
		"side_doors": ["terrace", D+Vector3(-4.6, 1.2, -6.4), D+Vector3(-1.8, 1.15, -7.6), 58.0, {}],
		"roof": ["train", D+Vector3(-7.0, 7.0, -14.0), D+Vector3(0.0, 2.6, -4.0), 45.0, {"ride": 48.0}],
	},
	"station": {
		"hall": ["terrace", Vector3(146.5, 2.2, 192.0), Vector3(148.0, 1.9, 214.0), 60.0, {}],
		"front": ["terrace", Vector3(119.0, 2.1, 196.0), Vector3(142.0, 2.6, 211.0), 55.0, {}],
		"portal": ["terrace", Vector3(134.5, 1.9, 215.5), Vector3(143.0, 2.0, 211.0), 50.0, {}],
		"bench": ["terrace", Vector3(143.6, 1.35, 196.0), Vector3(147.4, .55, 192.6), 45.0, {}],
		"vault": ["terrace", Vector3(149.0, 1.7, 228.0), Vector3(147.0, 5.0, 214.0), 70.0, {}],
		"track": ["terrace", Vector3(149.6, 1.7, 168.8), Vector3(156.0, .2, 163.0), 55.0, {}],
		"outside": ["launch", Vector3(128.0, 9.0, 262.0), Vector3(148.0, 2.0, 216.0), 50.0, {}],
		"viaduct": ["train", D+Vector3(-22.0, 1.0, -30.0), D+Vector3(0.0, -3.0, -90.0), 50.0, {"ride": 60.0}],
		"pier": ["train", D+Vector3(-15.0, -5.0, -56.0), D+Vector3(0.0, -4.5, -74.0), 50.0, {"ride": 60.0}],
		"mouth": ["terrace", Vector3(152.2, 1.7, 258.3), Vector3(153.7, 1.7, 309.0), 24.0, {}],
		"screen": ["terrace", Vector3(149.4, 1.62, 203.2), Vector3(152.6, 1.35, 206.2), 55.0, {}],
		"edge": ["terrace", Vector3(149.9, 1.5, 200.4), Vector3(151.9, .1, 203.0), 48.0, {}],
		"foot": ["terrace", Vector3(146.4, 1.7, 221.0), Vector3(142.2, 4.1, 224.4), 40.0, {}],
		"lining": ["terrace", Vector3(148.6, 1.7, 199.0), Vector3(155.2, 6.2, 203.0), 50.0, {}],
		"map": ["terrace", Vector3(144.6, 1.6, 207.9), Vector3(142.2, 1.2, 206.7), 50.0, {}],
		"kit": ["terrace", Vector3(145.2, 1.6, 219.6), Vector3(142.1, .8, 217.1), 52.0, {}],
		"planter": ["terrace", Vector3(144.9, 1.45, 189.6), Vector3(143.0, .45, 192.4), 50.0, {}],
		"behind": ["terrace", Vector3(171.0, 3.4, 176.0), Vector3(156.0, 3.2, 200.0), 60.0, {}],
		"board": ["launch", Vector3(140.6, 1.7, 212.8), Vector3(148.0, 2.9, 212.0), 40.0, {}],
		"far": ["launch", Vector3(147.0, 1.7, 176.0), Vector3(150.0, 1.9, 205.0), 60.0, {}],
	},
	"room": {
		"terrace": ["terrace", Vector3(-7.4, 2.4, -5.6), Vector3(1.8, .9, 6.5), 60.0, {}],
		"steps": ["terrace", Vector3(-1.2, 1.7, 1.4), Vector3(.6, 1.2, 8.2), 55.0, {}],
		"inside": ["terrace", Vector3(5.3, 2.05, 9.0), Vector3(-3.0, 1.3, 14.4), 62.0, {}],
		"table": ["terrace", Vector3(-2.3, 2.2, 10.0), Vector3(.2, 1.2, 12.7), 48.0, {}],
		"desk": ["terrace", Vector3(-1.4, 1.95, 13.8), Vector3(-4.0, 1.2, 16.4), 48.0, {}],
		"locker": ["terrace", Vector3(-2.7, 1.9, 9.7), Vector3(-6.1, 1.5, 11.9), 48.0, {}],
		"back": ["terrace", Vector3(-7.5, 2.2, 27.0), Vector3(0.0, 1.9, 16.8), 50.0, {}],
		"apron": ["terrace", Vector3(8.2, 1.9, -3.5), Vector3(20.0, .8, 4.0), 60.0, {}],
		"rail": ["terrace", Vector3(-6.3, 1.5, -4.6), Vector3(-9.0, .7, -6.9), 45.0, {}],
		"title": ["terrace", Vector3(-.85, 1.36, -.95), Vector3(.35, 1.17, -4.6), 34.0, {}],
		"chart": ["terrace", Vector3(0.0, 2.998, 11.358), Vector3(0.0, 1.296, 12.5), 46.0, {}],
		"mirror": ["terrace", Vector3(-1.5, 1.5, 11.3), Vector3(-6.4, 1.35, 11.7), 36.0, {}],
		"case": ["terrace", Vector3(.05, 1.25, -1.9), Vector3(1.14, .55, -2.75), 42.0, {}],
		"sea_edge": ["terrace", Vector3(-3.6, 1.5, -4.9), Vector3(-5.4, .55, -7.0), 48.0, {}],
		"planter": ["terrace", Vector3(1.2, 1.5, 4.2), Vector3(3.6, .75, 6.4), 48.0, {}],
		"door": ["terrace", Vector3(.7, 1.75, 6.5), Vector3(-1.3, 1.5, 8.5), 50.0, {}],
		"stand": ["terrace", Vector3(17.2, 2.6, -12.8), Vector3(20.8, .2, -8.0), 58.0, {}],
		"seat": ["terrace", Vector3(2.9, 1.95, 10.4), Vector3(6.2, 1.25, 12.6), 55.0, {}],
		"shelf": ["terrace", Vector3(3.6, 1.95, 13.2), Vector3(6.2, 1.35, 15.0), 48.0, {}],
		"cabinet": ["terrace", Vector3(-3.7, 1.95, 13.6), Vector3(-6.4, 1.35, 14.8), 48.0, {}],
		"desk_b": ["terrace", Vector3(2.0, 1.95, 14.3), Vector3(4.1, 1.15, 16.4), 48.0, {}],
		"stairs": ["terrace", Vector3(13.4, 1.6, -.6), Vector3(15.9, .8, 2.4), 48.0, {}],
		"cart": ["terrace", Vector3(13.6, 1.6, 5.6), Vector3(16.0, .5, 7.8), 48.0, {}],
		"rear": ["terrace", Vector3(7.6, 1.75, 21.0), Vector3(1.2, 1.7, 16.8), 58.0, {}],
		"piers": ["terrace", Vector3(-24.0, 1.2, -22.0), Vector3(2.0, -2.0, -2.0), 45.0, {}],
	},
	"launch": {
		"forecourt": ["launch", Vector3(131.0, 2.1, 213.5), Vector3(90.0, 1.4, 208.0), 58.0, {}],
		"fronts": ["launch", Vector3(104.0, 2.1, 182.5), Vector3(114.0, 2.0, 168.0), 62.0, {}],
		"suits": ["launch", Vector3(131.0, 2.1, 164.5), Vector3(116.0, 1.2, 154.0), 62.0, {}],
		"lockers": ["launch", Vector3(119.4, 1.95, 156.3), Vector3(116.5, 1.4, 151.2), 50.0, {}],
		"control": ["launch", Vector3(98.0, 2.2, 165.5), Vector3(84.0, 1.4, 153.0), 62.0, {}],
		"consoles": ["launch", Vector3(83.2, 1.75, 162.8), Vector3(88.0, 1.0, 158.6), 48.0, {}],
		"van": ["launch", Vector3(74.6, 1.9, 190.6), Vector3(67.0, 1.3, 184.0), 48.0, {}],
		"beds": ["launch", Vector3(103.4, 1.6, 216.0), Vector3(96.0, .7, 224.0), 50.0, {}],
		"overlook": ["launch", Vector3(79.5, 2.0, 214.5), Vector3(60.0, .6, 210.5), 55.0, {}],
		"pad": ["pad-a", Vector3(-14.0, 1.8, -92.0), Vector3(-24.0, 1.2, -86.0), 55.0, {}],
		"bay": ["launch", Vector3(127.6, 2.0, 154.4), Vector3(129.6, 1.4, 151.6), 52.0, {}],
		"recliner": ["launch", Vector3(115.4, 1.95, 162.8), Vector3(112.4, .9, 160.0), 52.0, {}],
		"fitting": ["launch", Vector3(111.2, 1.95, 153.6), Vector3(113.0, 1.25, 156.0), 52.0, {}],
		"operator": ["launch", Vector3(86.9, 1.95, 159.3), Vector3(85.4, 1.2, 157.4), 55.0, {}],
		"wall": ["launch", Vector3(90.0, 2.0, 156.6), Vector3(88.6, 2.6, 149.2), 62.0, {}],
		"briefing": ["launch", Vector3(77.6, 2.0, 157.6), Vector3(73.6, 1.1, 161.6), 55.0, {}],
		"canopy": ["launch", Vector3(125.8, 1.9, 173.6), Vector3(122.4, 2.6, 168.0), 62.0, {}],
		"crew": ["launch", Vector3(61.8, 1.9, 189.0), Vector3(65.2, 1.4, 184.0), 50.0, {}],
		"seat": ["launch", Vector3(84.4, 1.9, 217.4), Vector3(81.6, .8, 221.6), 52.0, {}],
		"scope": ["launch", Vector3(63.9, 2.0, 216.2), Vector3(60.6, 1.3, 212.4), 52.0, {}],
		"trench": ["pad-a", Vector3(-28.6, 1.8, -73.4), Vector3(-33.6, .6, -76.4), 55.0, {}],
	},
	"scenery": {
		"green": ["terrace", Vector3(-1.6, 2.0, 22.0), Vector3(2.0, 1.6, 60.0), 55.0, {}],
		"trees": ["terrace", Vector3(-6.0, 1.7, 44.0), Vector3(6.0, 3.0, 58.0), 60.0, {}],
		"lawn": ["terrace", Vector3(-4.8, .9, 31.0), Vector3(-9.0, .4, 38.0), 50.0, {}],
		"path": ["terrace", Vector3(1.4, 1.2, 74.0), Vector3(-1.4, .4, 79.0), 50.0, {}],
		"sphere": ["terrace", Vector3(-5.4, 2.0, 113.5), Vector3(0.0, 2.4, 122.0), 50.0, {}],
		"hedge": ["terrace", Vector3(-39.0, 1.8, 90.0), Vector3(-44.0, .9, 97.0), 52.0, {}],
		"hills": ["terrace", Vector3(-38.0, 2.6, 60.0), Vector3(-120.0, 12.0, 150.0), 55.0, {}],
		"shore": ["terrace", Vector3(-8.4, 1.9, -6.4), Vector3(-60.0, -4.0, -24.0), 55.0, {}],
		"aerial": ["terrace", Vector3(-60.0, 46.0, -70.0), Vector3(60.0, 0.0, 140.0), 55.0, {}],
		"sea": ["terrace", Vector3(0.0, 1.9, -6.6), Vector3(60.0, -3.0, -120.0), 60.0, {}],
		"island": ["train", D+Vector3(-60.0, 18.0, 40.0), D+Vector3(60.0, -6.0, -200.0), 55.0, {"ride": 74.0}],
		"crown": ["terrace", Vector3(-4.2, 1.6, 40.5), Vector3(-8.0, 3.9, 45.5), 60.0, {}],
		"post": ["terrace", Vector3(-1.9, 1.7, 34.9), Vector3(-3.7, 1.75, 37.0), 62.0, {}],
		"kerb": ["terrace", Vector3(1.7, 1.25, 50.4), Vector3(3.5, .2, 52.6), 50.0, {}],
		"band": ["terrace", Vector3(-1.9, 1.75, 118.6), Vector3(-.1, 1.15, 120.8), 60.0, {}],
		"surf": ["terrace", Vector3(-8.3, 1.75, -5.9), Vector3(-17.0, -5.0, -13.0), 55.0, {}],
		"dome": ["terrace", Vector3(-8.0, 2.2, -3.0), Vector3(-98.0, 13.0, -40.0), 14.0, {}],
		"islet": ["terrace", Vector3(8.0, 2.2, -12.0), Vector3(262.0, 34.0, -344.0), 16.0, {}],
		"country": ["launch", Vector3(62.0, 2.0, 236.0), Vector3(-200.0, 4.0, 420.0), 55.0, {}],
	},
}

var main: Node
var ex: Expedition
var args := {}
var rows := []
var _last := ""

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if "=" in a: args[a.get_slice("=", 0)] = a.trim_prefix(a.get_slice("=", 0)+"=")
	if DisplayServer.get_name() == "headless" or not args.has("shots"):
		printerr("CAMPUSSHOTS FAILED: needs a window and shots=/absolute/directory")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(args.shots)
	get_window().size = SIZE
	PlanetMaps.synchronous = true
	main = load("res://main.tscn").instantiate()
	add_child(main)
	main.set_process(false)
	for i in 3: await get_tree().process_frame
	if args.has("quality"): main.set_render_quality(args.quality)
	if args.has("lighting"): main.set_lighting_quality(args.lighting)
	ex = main.expedition
	main._start("expedition", true)
	while ex.building or ex.campus == null: await get_tree().process_frame
	var areas: Array = Array(args.area.split(",")) if args.has("area") else VIEWS.keys()
	var only: Array = Array(args.view.split(",")) if args.has("view") else []
	for area: String in areas:
		for view: String in VIEWS.get(area, {}):
			if only.is_empty() or view in only: await take(area, view)
	if args.get("perf", "0") == "1":
		var file := FileAccess.open(str(args.shots).path_join("perf.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify({"quality": main.render_quality, "lighting": main.lighting_quality, "rows": rows}, "\t"))
		file.close()
	main.quit_to_start()
	print("CAMPUSSHOTS DONE views=%d" % rows.size())
	get_tree().quit(0 if rows.size() > 0 else 1)

func tried() -> void:
	for key: String in args:
		var part := key.split(".")
		if part[0] not in ["env", "finish"]: continue
		var value: Variant = str_to_var(args[key])
		if value == null: value = Color(args[key])
		if part[0] == "env": ex.campus.env.set(part[1], value)
		elif part[0] == "finish": ex.campus.finishes[part[1]].set_shader_parameter(part[2], value)

func take(area: String, view: String) -> void:
	var row: Array = VIEWS[area][view]
	var place: String = row[0]
	var options: Dictionary = row[4]
	if place != "terrace":
		ex._build_launch()
		for id: String in ["launch", "pad-a", "pad-b", "pad-c"]: ex.campus.need(id)
	ex.trip = null
	ex.outside = false
	ex.at = Expedition.At.FOOT
	if place == "train":
		ex._go_to("train")
		ex.trip = Expedition.Trip.new("launch", float(options.ride))
	else: ex._go_to(place)
	ex.motion.move_to(ex.ground)
	# Out of the picture, but somewhere she can stand.
	ex.motion.stand({"terrace": Vector3(-3.0, 0, -3.0), "launch": Vector3(136.0, 0, 250.0), "train": D+Vector3(0.0, 0, 11.6)}.get(place, Vector3(20.0, 0, -50.0)), 0.0)
	ex.veil = 0.0
	ex.fading = 0.0
	ex.panel.visible = false
	var cam: Camera3D = main.pipe.model_cam
	# The rooms' probes take some fifty frames to fill in all their levels.
	for i in 24 if place == _last else 90:
		main.animate(0.0 if i > 2 else 1.0/60.0)
		ex.she.visible = false
		aim(cam, row)
		tried()
		main.pipe.prepare_frame(null, main.state.time)
		await get_tree().process_frame
		RenderingServer.force_draw(false)
	_last = place
	get_viewport().get_texture().get_image().save_png(str(args.shots).path_join("%s-%s.png" % [area, view]))
	var out := {"view": area+"-"+view, "draws": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)}
	if args.get("perf", "0") == "1":
		# macOS holds a presented window to the display's rate, so draw without presenting and end each
		# batch by reading the picture back, which waits for the GPU.
		var spent := []
		for batch in 7:
			var t := Time.get_ticks_usec()
			for i in BATCH:
				main.pipe.prepare_frame(null, main.state.time)
				RenderingServer.force_draw(false)
			main.pipe.model_vp.get_texture().get_image()
			if batch > 0: spent.append((Time.get_ticks_usec()-t)/1000.0/BATCH)
		spent.sort()
		out.ms = snappedf(spent[spent.size()/2], .001)
		out.spread = snappedf(spent[-1]-spent[0], .001)
	rows.append(out)
	print("CAMPUSSHOTS ", out)

func aim(cam: Camera3D, row: Array) -> void:
	cam.position = row[1]
	cam.near = .05
	cam.look_at(row[2])
	cam.fov = row[3]
