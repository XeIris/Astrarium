extends Node

# Frames of eclipses, several in one run and without the HUD:
#   Godot --path . --resolution 1280x800 res://tools/eclipseshots.tscn -- shots=/abs/dir [set=beads|sky|places]
#         ["list=name;date;lat,lon,h or site;fov;Sun or az,alt|…"]
# or states of the 1919 event with its panels, one after another in one campaign:
#   … -- shots=/abs/dir seed=7 "event=name;view;act:arg,act:arg;frames|…"
# A shot's date is UT. The stage is stepped, not waited for, so a frame does not depend on the machine.

const SETS := {
	"beads": [["c2-6", "1919-05-29T14:13:10", "1.6667,7.3833,152", 1.6, "Sun"], ["c2-2", "1919-05-29T14:13:14", "1.6667,7.3833,152", 1.6, "Sun"],
		["c2+3", "1919-05-29T14:13:19", "1.6667,7.3833,152", 1.6, "Sun"], ["c2+9", "1919-05-29T14:13:25", "1.6667,7.3833,152", 1.6, "Sun"],
		["mid", "1919-05-29T14:15:49", "1.6667,7.3833,152", 3.0, "Sun"], ["c3+3", "1919-05-29T14:18:23", "1.6667,7.3833,152", 3.0, "Sun"]],
	"sky": [["day", "1919-05-29T12:30", "1.6667,7.3833,152", 90.0, "300,30"], ["half", "1919-05-29T13:35", "1.6667,7.3833,152", 90.0, "300,30"],
		["nine-tenths", "1919-05-29T14:07", "1.6667,7.3833,152", 90.0, "300,30"], ["last-minute", "1919-05-29T14:12:50", "1.6667,7.3833,152", 90.0, "300,30"],
		["totality", "1919-05-29T14:15:49", "1.6667,7.3833,152", 90.0, "300,30"], ["east", "1919-05-29T14:15:49", "1.6667,7.3833,152", 90.0, "100,20"]],
	"places": [["keck-1991", "1991-07-11T17:30:10", "maunakea", 80.0, "68,18"], ["dallas-2024", "2024-04-08T18:42:30", "32.78,-96.8,130", 90.0, "185,40"],
		["antarctica-2021", "2021-12-04T07:34:30", "-76.8,-45.7,500", 80.0, "Sun"], ["leon-2026", "2026-08-12T18:29:30", "42.6,-5.57,840", 60.0, "Sun"]],
}

var stage: Node

func _ready() -> void:
	stage = load("res://main.tscn").instantiate()
	add_child(stage)
	for i in 4: await get_tree().process_frame
	# From here _step() alone moves the clock.
	stage.set_process(false)
	var arg := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2: arg[kv[0]] = kv[1]
	if arg.has("event"):
		await _event(arg)
		return
	stage._start("observatory")
	stage.observatory.observe()
	stage.hud.visible = false
	var o: Observatory = stage.observatory
	o.overlay.visible = false
	o.set_rate("pause")
	var list: Array = SETS.get(String(arg.get("set", "beads")), [])
	if arg.has("list"): list = Array(String(arg.list).split("|", false)).map(func(l: String) -> Array: return Array(l.split(";")))
	for s: Array in list:
		if String(s[2]).contains(","):
			var p := String(s[2]).split_floats(",")
			o.set_custom(p[0], p[1], p[2])
		else: o.set_site(String(s[2]))
		o.tracking = ""
		o.set_date_text(String(s[1]))
		_step(3)
		stage.observer.fov = float(s[3])
		if String(s[4]).contains(","):
			var l := String(s[4]).split_floats(",")
			o.look(l[0], l[1])
		else: o.tracking = String(s[4])
		# The stars' gain follows the sky over a few seconds.
		_step(420)
		for i in 24:
			_step(1)
			await RenderingServer.frame_post_draw
		var got := []
		stage.pipe.capture_next(func(img: Image) -> void: got.append(img))
		_step(1)
		while got.is_empty(): await get_tree().process_frame
		var path := "%s/%s.png" % [arg.get("shots", "/tmp"), s[0]]
		(got[0] as Image).save_png(path)
		print("ECLIPSESHOTS %s" % path)
	get_tree().quit()

func _event(arg: Dictionary) -> void:
	stage._start("events")
	var ev: CosmicEvents = stage.events
	ev.start("eclipse1919", {"seed": arg.get("seed", "7"), "rate": "1"})
	for row: String in String(arg.event).split("|", false):
		var s := row.split(";")
		# An action may need the view, and may move to another station, which changes it.
		ev.set_view(s[1])
		for a: String in s[2].split(",", false):
			if not ev.run.act(a.get_slice(":", 0), a.substr(a.find(":") + 1) if a.contains(":") else ""): push_error("eclipseshots: cannot do %s" % a)
		ev.set_view(s[1])
		ev.deck.mount_console()
		_step(int(s[3]) if s.size() > 3 else 30)
		# The event stands still while its worker finishes and the panels are laid out and drawn.
		var held := ev.run.clock.held
		ev.run.clock.held = true
		for i in 20:
			_step(1)
			await RenderingServer.frame_post_draw
		while not ev.run.idle():
			await RenderingServer.frame_post_draw
			_step(1)
		ev.deck.sync()
		_step(1)
		await RenderingServer.frame_post_draw
		ev.run.clock.held = held
		var path := "%s/%s.png" % [arg.get("shots", "/tmp"), s[0]]
		get_viewport().get_texture().get_image().save_png(path)
		print("ECLIPSESHOTS %s" % path)
	get_tree().quit()

func _step(n: int) -> void:
	for i in n: stage.animate(1.0 / 60.0)
