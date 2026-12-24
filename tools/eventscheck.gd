extends SceneTree

# The Cosmic events shell on the real stage (docs/events.md):
#   Godot --headless --path . --script res://tools/eventscheck.gd [-- only=<event>]
# The clock and the timeline's arithmetic, then every event in the archive: it starts, shows
# each view and station, lets its whole campaign pass in jumps, and leaves the stage as it
# found it. What an event measures is its own check's.

var stage: Node
var checks := 0
var failures := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("EVENTSCHECK FAIL ", what)

func frames(n := 2) -> void:
	for i in n:
		stage.animate(1.0 / 60.0)
		await process_frame

func _initialize() -> void:
	clock()
	timeline()
	plots()
	catalogue()
	stage = load("res://main.tscn").instantiate()
	root.add_child(stage)
	await process_frame
	stage.set_process(false)
	stage._start("events")
	await frames(3)
	check(stage.events.archive.visible and stage.events.run == null, "the mode opens on the archive")
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="): only = a.substr(5)
	for id: String in EventCatalog.ORDER:
		if only == "" or only == id:
			await event(id)
			await pace(id)
			if id == "eclipse1919":
				await waiting()
				await partners()
	await leaving()
	root.remove_child(stage)
	stage.free()
	print("EVENTSCHECK DONE checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)

func clock() -> void:
	var c := EventClock.new([2015, 9, 14], 35445.4)
	check(c.stamp(0.0, 1) == "2015-09-14 09:50:45.4", "the reference instant reads as its UTC: %s" % c.stamp(0.0, 1))
	check(c.stamp(86400.0 * 17, 0) == "2015-10-01 09:50:45", "seventeen days on, over the month's end")
	check(c.stamp(-35445.4 - 0.5, 1) == "2015-09-13 23:59:59.5", "back over midnight: %s" % c.stamp(-35445.9, 1))
	check(absf(c.at(2015, 9, 14, 9, 50, 45.4)) < 1e-6, "at() inverts the stamp")
	check(absf(c.at(2016, 9, 14, 9, 50, 45.4) - 366.0 * 86400.0) < 1e-6, "a leap year")
	c.t = 1e-4
	check(c.t == 1e-4 and c.jd() - (c.day + 35445.4 / 86400.0) < 1e-8, "a tenth of a millisecond is kept")
	check(EventClock.offset_text(-0.0069) == "T−6.9 ms", "milliseconds: %s" % EventClock.offset_text(-0.0069))
	check(EventClock.rate_text(0.001) == "1000× slower" and EventClock.rate_text(3600.0) == "1 h/s", "rates in words")

func timeline() -> void:
	var tl := EventTimeline.new()
	tl.spec = {"t0": -10.0, "t1": 1e6, "segments": [[-10.0, 0.0, 1.0], [0.0, 2.0, 2.0], [2.0, 1e6, 1.0]], "marks": []}
	check(is_equal_approx(tl.frac(0.0), 0.25) and is_equal_approx(tl.frac(2.0), 0.75) and tl.frac(1e7) == 1.0, "each stretch has its share")
	var worst := 0.0
	for i in 101:
		var f := i / 100.0
		worst = maxf(worst, absf(tl.frac(tl.time_at(f)) - f))
	check(worst < 1e-9, "a click lands where it was drawn: %s" % worst)
	tl.free()

func plots() -> void:
	check(EventPlot.ticks(0.0, 10.0, 5) == [0.0, 2.0, 4.0, 6.0, 8.0, 10.0], "round ticks: %s" % str(EventPlot.ticks(0.0, 10.0, 5)))
	check(EventPlot.ticks(20.0, 2000.0, 6, true) == [100.0, 1000.0], "decades: %s" % str(EventPlot.ticks(20.0, 2000.0, 6, true)))
	check(EventPlot.plain(1e-21) == "10⁻²¹" and EventPlot.plain(3e8) == "3×10⁸", "powers of ten: %s %s" % [EventPlot.plain(1e-21), EventPlot.plain(3e8)])
	var p := EventPlot.new(0.5).range_x(10.0, 1000.0, true).range_y(5.0, -5.0)
	p.size = Vector2(500, 250)
	var q := p.to_data(p.to_px(Vector2(123.0, 2.5)))
	check(absf(q.x - 123.0) < 0.05 and absf(q.y - 2.5) < 0.01, "to_data inverts to_px on a log and a flipped axis")
	p.free()

func catalogue() -> void:
	check(EventCatalog.ORDER.size() == EventCatalog.EVENTS.size(), "every event is listed")
	for id: String in EventCatalog.ORDER:
		var m: Dictionary = EventCatalog.EVENTS[id]
		check(EventCatalog.available(id), "%s has its run" % id)
		check(FileAccess.file_exists("res://" + String(m.doc)), "%s has its physics page" % id)
	# The archive opens on whichever event is first in it.
	var tours: Dictionary = load("res://tools/fixtures/event_tours.gd").TOURS
	for id: String in tours:
		if not EventCatalog.EVENTS.has(id): continue
		var pressed := (tours[id] as Array).filter(func(s): return s[0] == "press").map(func(s): return String(s[1]))
		var go := pressed.find("Observe")
		check(go > 0 and String(EventCatalog.EVENTS[id].title).to_lower().contains(pressed[go - 1].to_lower()), "the walkthrough of %s chooses it before observing" % id)
	check(EventRun.off_by({"published": 10.0, "sigma": [1.0, 2.0]}, {"value": 14.0, "sigma": 0.0}) == 2.0, "asymmetric errors take the side they are on")

func event(id: String) -> void:
	if not EventCatalog.available(id): return
	var ev: CosmicEvents = stage.events
	ev.start(id, {"seed": 7})
	await frames(3)
	var run := ev.run
	check(run != null and run.id == id, "%s starts" % id)
	if run == null: return
	var tl := run.timeline()
	check(run.clock.t >= float(tl.t0) - 1e-6 and run.clock.t < float(tl.t1), "%s starts inside its timeline" % id)
	var at := float(tl.t0)
	for s: Array in tl.segments:
		check(is_equal_approx(float(s[0]), at) and float(s[1]) > float(s[0]) and float(s[2]) > 0.0, "%s: its stretches join up" % id)
		at = float(s[1])
	check(is_equal_approx(at, float(tl.t1)), "%s: and end where it does" % id)
	check(run.hint().length() > 10, "%s tells a newcomer what to do" % id)
	check(run.results().size() >= 3, "%s asks for at least three measurements" % id)
	for r: Dictionary in run.results():
		check(r.has("published") and String(r.get("source", "")) != "", "%s: %s names its source" % [id, r.get("key", "?")])
	check(run.measured.is_empty(), "%s: nothing is measured before anyone looks" % id)
	for v: String in EventRun.VIEWS:
		ev.set_view(v)
		await frames(3)
		check(run.view == v, "%s shows %s" % [id, v])
	ev.set_view("site")
	for s: Dictionary in run.stations():
		ev.select_station(String(s.key))
		await frames(3)
		check(run.station == s.key, "%s: at %s" % [id, s.key])
	# A countdown on a button changes every second; a click must not lose the button it began on.
	var buttons: Array = ev.deck.station_box.get_children()
	for i in 3:
		ev.skip_to(run.clock.t + 1.0)
		ev.deck.sync()
	check(ev.deck.station_box.get_children() == buttons, "%s keeps its station buttons as the clock runs" % id)
	for m: Dictionary in tl.marks:
		if float(m.t) > run.clock.t: ev.skip_to(float(m.t) + 1e-3)
		await frames(1)
	ev.set_follow()
	await frames(5)
	ev.skip_to(float(run.timeline().t1))
	await frames(5)
	check(absf(run.clock.t - float(run.timeline().t1)) < 1.0, "%s runs to its end" % id)
	ev.open_archive()
	await frames(3)
	check(ev.run == null and ev.view == null and not stage.observatory.active, "%s ends cleanly" % id)
	# A second visit must cost no more than the first left behind.
	var n0 := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	ev.start(id, {"seed": 8, "view": "source"})
	await frames(3)
	ev.open_archive()
	await frames(4)
	var n1 := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	check(n1 - n0 <= 0.0, "%s leaves no nodes behind (%+d)" % [id, int(n1 - n0)])

## What to set going first, then a stretch and a step of it, seconds.
const PACE := {"sn1987a": ["", 0.0, 40000.0, 25.0], "sl9": ["suggest", -1300.0, 2700.0, 2.0], "gw150914": ["", -600.0, 1200.0, 1.0],
	"m87": ["call:go", 0.0, 30000.0, 15.0], "gw170817": ["", -60.0, 45000.0, 25.0],
	"eclipse1919": ["", -200.0, 9000.0, 5.0]}

## A stretch lived through at a playing pace leaves the same record as a jump over it.
func pace(id: String) -> void:
	if not EventCatalog.available(id): return
	var ev: CosmicEvents = stage.events
	var p: Array = PACE[id]
	var got := []
	for slow in [false, true]:
		ev.start(id, {"seed": 7})
		if p[0] != "": ev.run.act(String(p[0]).get_slice(":", 0), String(p[0]).get_slice(":", 1) if ":" in p[0] else "")
		ev.skip_to(p[1])
		if slow:
			while ev.run.clock.t < float(p[2]): ev.skip_to(ev.run.clock.t + float(p[3]))
		else: ev.skip_to(p[2])
		got.append(ev.run.log.map(func(e): return e.text))
		ev.open_archive()
		await frames(2)
	check(got[0] == got[1], "%s: the same record at a playing pace\n  jump: %s\n  steps: %s" % [id, got[0], got[1]])

## A page opened before there is anything for it fills in when there is, without being left and opened again.
func waiting() -> void:
	var ev: CosmicEvents = stage.events
	for r: Array in [["plates", "darkroom", "whole"], ["measure", "july", "loupe_e"], ["fit", "darkroom", "bend"]]:
		ev.start("eclipse1919", {"seed": 7})
		ev.set_view("data")
		if r[0] == "measure": ev.run.act("to", "darkroom")
		ev.run.page = r[0]
		ev.deck.sync()
		check(not ev.deck.console._plots.has(r[2]), "1919: %s has nothing to show yet" % r[0])
		ev.run.act("to", r[1])
		ev.deck.sync()
		check(ev.deck.console._plots.has(r[2]), "1919: %s shows its plots once they exist" % r[0])
		ev.open_archive()
		await frames(2)

## July brings an unmeasured plate another partner while the first is under the microscope: the picture follows, and a
## click made on the old one is not set down against the new.
func partners() -> void:
	var ev: CosmicEvents = stage.events
	ev.start("eclipse1919", {"seed": 7})
	ev.set_view("data")
	var run := ev.run as Eclipse1919Run
	run.page = "measure"
	var until := func(n: int) -> void:
		for d in range(10, 19):
			if run.others.four.size() < n: ev.skip_to(run.clock.at(1919, 7, d, 9))
	until.call(1)
	run.act("plate", "1")
	ev.deck.sync()
	var c: Eclipse1919Console = ev.deck.console
	var look := func(n: int) -> bool:
		var o := run.other_of("four", n)
		return c._plots.loupe_c.items[0].tex.get_image().get_data() == o.loupe(c._about(c._star(o))).get_data()
	var first := run.other_of("four", 1)
	check(look.call(1), "1919: the microscope shows the first July plate")
	until.call(2)
	ev.deck.sync()
	check(run.other_of("four", 1) != first and look.call(1), "1919: and the second, once that is the partner")
	run.act("plate", "2")
	ev.deck.sync()
	until.call(3)
	c._wire("c", Vector2.ZERO)
	check(run.readings.four.is_empty(), "1919: a click on a plate no longer there sets no wire")
	check(look.call(2), "1919: but brings its successor")
	c._wire("c", Vector2.ZERO)
	check(run.readings.four.get(2, {}).size() == 1, "1919: on which one does")
	until.call(5)
	ev.deck.sync()
	check(look.call(2) and run.other_of("four", 2) == run.others.four[2], "1919: and which it keeps")
	ev.open_archive()
	await frames(2)

func leaving() -> void:
	stage.set_app_mode("sandbox")
	await frames(3)
	check(not stage.events.active and not stage.events.archive.visible and not stage.events.deck.visible, "the sandbox puts it all away")
	check(stage.pipe.world_root.visible and stage.state.cam_mode == "orbit", "and has its own camera back")
	stage.quit_to_start()
	await frames(2)
