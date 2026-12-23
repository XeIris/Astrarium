class_name CosmicEvents
extends RefCounted

# The Cosmic events mode: an archive of historical events, and one of them being observed.
# It owns the clock and the deck; the event is an EventRun. The station view is the
# Observatory's (site, sky, air, telescopes) driven by this clock; the source view is an
# EventView in the orrery pass, with the Solar System out of the frame. docs/events.md.

## A run's clock advances in at most this many pieces a frame when its rate is changing.
const FOLLOW_STEPS := 24

var stage        # main.gd
var active := false
var run: EventRun = null
var deck: EventDeck
var archive: EventArchive
## The EventView on screen, or null while the Observatory has the frame.
var view: EventView = null
var _views := {}         # "source" or "station:<key>" → EventView
var _site := ""          # the site the Observatory stands at for this run, "" before it does
var _hidden: Array = []  # world_root's children put away while a view is up
var _dirty := false
var _prev_seed := 0

func _init(main) -> void:
	stage = main

func build_ui(hud: Control) -> void:
	deck = EventDeck.new()
	deck.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(deck)
	archive = EventArchive.new()
	archive.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(archive)
	archive.chosen.connect(func(id): start(id))
	archive.back.connect(func(): stage.quit_to_start())
	deck.archive.connect(open_archive)
	deck.view_chosen.connect(set_view)
	deck.station_chosen.connect(select_station)
	deck.rate_chosen.connect(set_rate)
	deck.follow_chosen.connect(set_follow)
	deck.skip.connect(skip_to)

# THE MODE

## `opts`: event, view, station, t (s from the epoch), rate, seed and do ("action:arg;…").
func enter(opts: Dictionary = {}) -> void:
	active = true
	if stage.state.preset_key != "solar": stage.load_preset("solar")
	var id := String(opts.get("event", ""))
	if id != "" and EventCatalog.available(id): start(id, opts)
	else:
		if id != "": push_error("events: no such event: %s" % id)
		open_archive()

func leave() -> void:
	_end_run()
	archive.close()
	active = false

func open_archive() -> void:
	_end_run()
	archive.open()
	stage.pipe.set_map_open(true)

func start(id: String, opts: Dictionary = {}) -> void:
	if not EventCatalog.available(id): return
	_end_run()
	archive.close()
	stage.pipe.set_map_open(false)
	# A new seed each time: the same event, but never the same noise, weather or misses.
	var s := int(opts.get("seed", 0))
	if s == 0: s = 1 + (randi() % 99999)
	_prev_seed = s
	run = EventCatalog.make(id)
	run.setup(self, id, s)
	run.begin()
	if opts.has("t"): skip_to(float(opts.t))
	if opts.has("station"):
		if run.stations().any(func(r): return r.key == String(opts.station)): run.select_station(String(opts.station))
		else: push_error("events: %s has no station %s, only %s" % [id, opts.station, ", ".join(run.stations().map(func(r): return r.key))])
	run.view = String(opts.get("view", run.view))
	deck.open(run)
	if opts.has("rate"):
		if String(opts.rate) == "follow": set_follow()
		else: set_rate(float(opts.rate))
	_show()
	for a: String in String(opts.get("do", "")).split(";", false):
		if not run.act(a.get_slice(":", 0), a.substr(a.find(":") + 1) if a.contains(":") else ""): push_error("events: %s cannot do %s" % [id, a])
	deck.sync()

## The same event again, from its start; `new_seed` draws the noise and weather afresh.
func again(new_seed := true) -> void:
	if run == null: return
	start(run.id, {} if new_seed else {"seed": _prev_seed})

func _end_run() -> void:
	if run == null: return
	deck.close()
	_hide_view()
	for k in _views: (_views[k] as EventView).dispose()
	_views.clear()
	run.finish()
	run = null
	_site = ""
	if stage.observatory.active:
		stage.observatory.leave()
		if stage.state.cam_mode == "surface": stage.set_cam_mode("orbit")

func deck_dirty() -> void:
	_dirty = true

func toast(msg: String, ms := 3000) -> void:
	stage.toast(msg, ms)

# THE CLOCK

func set_rate(r: float) -> void:
	if run == null: return
	run.clock.held = r <= 0.0
	if r > 0.0:
		run.clock.follow = false
		run.clock.rate = r
	deck.sync()

func set_follow() -> void:
	if run == null: return
	run.clock.follow = true
	run.clock.held = false
	deck.sync()

func toggle_hold() -> void:
	if run == null: return
	run.clock.held = not run.clock.held
	deck.sync()

## Let the clock run on to `t`, now. It cannot go back.
func skip_to(t: float) -> void:
	if run == null: return
	var c := run.clock
	if t <= c.t:
		if c.t - t > 1e-6 and deck.visible: toast("That moment has passed. Run the event again to have another go at it.")
		return
	var from := c.t
	c.t = minf(t, float(run.timeline().t1))
	run.advance(from, c.t)
	_dirty = true

func _advance(dt: float) -> void:
	var c := run.clock
	c.shown = 0.0
	if c.held: return
	var end := float(run.timeline().t1)
	var from := c.t
	if c.follow:
		var h := dt / FOLLOW_STEPS
		for i in FOLLOW_STEPS: c.t += run.auto_rate(c.t) * h
	else: c.t += c.rate * dt
	c.t = minf(c.t, end)
	if c.t > from:
		c.shown = (c.t - from) / maxf(dt, 1e-9)
		run.advance(from, c.t)

# WHAT IS IN THE FRAME

func set_view(v: String) -> void:
	if run == null or not v in EventRun.VIEWS: return
	run.view = v
	_show()
	deck.sync()

func select_station(key: String) -> void:
	if run == null: return
	run.select_station(key)
	_show()
	deck.mount_console()
	deck.sync()

func caption() -> String:
	return view.caption if view != null else ""

func _station_row() -> Dictionary:
	for s: Dictionary in run.stations():
		if s.key == run.station: return s
	return {}

func _show() -> void:
	match run.view:
		"source": _show_view("source", func(): return run.source_view())
		"site":
			var row := _station_row()
			if String(row.get("site", "")) != "": _stand_at(String(row.site))
			elif not row.is_empty(): _show_view("station:" + run.station, func(): return run.station_view(run.station))
		"data":
			# The world stops being drawn under the curtain.
			pass
	stage.pipe.set_map_open(run.view == "data")
	deck.set_view(run.view)

func _show_view(key: String, make: Callable) -> void:
	var v: EventView = _views.get(key)
	if v == null:
		v = make.call()
		if v == null:
			toast("There is nothing to see there yet.")
			return
		v.attach(run)
		_views[key] = v
	if view == v: return
	_hide_view()
	view = v
	# Whatever else lives in the orrery's world waits out of sight; a bare star field stays.
	for c in stage.pipe.world_root.get_children():
		if c is Node3D and c.visible and c != v.root and not (stage.bright_stars != null and c == stage.bright_stars.node):
			c.visible = false
			_hidden.append(c)
	v.root.visible = true

func _hide_view() -> void:
	if view == null: return
	view.root.visible = false
	view = null
	for c in _hidden:
		if is_instance_valid(c): c.visible = true
	_hidden.clear()
	stage.pipe.set_galaxy_view(false)

## The Observatory at `site`, on this clock.
func _stand_at(site: String) -> void:
	_hide_view()
	var ob: Observatory = stage.observatory
	var look := run.station_look(run.station)
	if not ob.active or _site != site:
		if not ob.active:
			var o := {"site": site, "jd": run.clock.jd(), "rate": "pause", "view": []}
			o.merge(look)
			ob.enter(o)
		else: ob.set_site(site)
		_site = site
	ob.stand(String(look.get("place", "")))
	if look.has("az"): ob.look(float(look.az), float(look.get("alt", 25.0)))
	if look.has("fov"): stage.observer.fov = float(look.fov)

# PER FRAME

## True while an EventView has the whole frame, in place of the orrery's own.
func drives_frame() -> bool:
	return active and run != null and view != null and run.view == "source" or active and run != null and view != null and run.view == "site"

## Before anything is placed: move the clock, and the Observatory's date with it.
func step(dt: float) -> void:
	if not active or run == null: return
	_advance(dt)
	run.tick(dt)
	if stage.observatory.active: stage.observatory.follow_civil(run.clock.jd())
	deck.visible = not stage.state.hud_hidden
	if _dirty:
		_dirty = false
		deck.sync()

## One frame of the EventView, drawn by the orrery pass.
func frame(dt: float) -> void:
	var pipe = stage.pipe
	view.update(dt, run.clock.t)
	view.frame_camera(dt)
	stage.cam_basis = _beside_panels(view.basis(), view.fov)
	stage.cam_fov = view.fov
	stage.cam_near = maxf(view.radius * view.near_k, 1e-6)
	stage.cam_pos.set_v(0.0, 0.0, 0.0)
	stage._apply_camera()
	SkyModel.apply_day_gain(pipe.sky_materials, 1.0)
	SkyModel.update_pix_angle(pipe.sky_materials, deg_to_rad(view.fov), float(pipe.render_size.y))
	var l = view.lens()
	if stage.bright_stars != null:
		# The catalogue's points are drawn over the sky, not bent with it: behind a lens the sky shader's own stand in.
		var points: bool = view.sky and not l is Dictionary
		stage.bright_stars.node.visible = points
		if points: stage.bright_stars.update(deg_to_rad(view.fov), Vector2(pipe.render_size), SkyModel.star_gain())
		SkyModel._set_all(pipe.sky_materials, "uFirstTier", 0 if l is Dictionary else BrightStars.catalogue_tiers())
	pipe.surface_pass = null
	pipe.set_mode(RenderPipeline.Mode.ORRERY)
	if l is Dictionary:
		l.basis = stage.cam_basis
		l.fov = deg_to_rad(view.fov)
		l.aspect = float(pipe.render_size.x) / float(pipe.render_size.y)
		l = l if not (l.holes as Array).is_empty() else null
	pipe.prepare_frame(l, stage.state.time)

## The camera turned so that what it looks at stands midway between the panels.
func _beside_panels(b: Basis, fov: float) -> Basis:
	var size: Vector2 = stage.pipe.render_size
	return Basis(b.y, atan(deck.free_centre() * tan(deg_to_rad(fov * 0.5)) * size.x / size.y)) * b

# INPUT

## True when the event took it. Drags and the wheel move the view; keys work the clock.
func input(e: InputEvent) -> bool:
	if run == null: return false
	if e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode == KEY_SPACE:
		toggle_hold()
		return true
	return false

func dispose() -> void:
	_end_run()
