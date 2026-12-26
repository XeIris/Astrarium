extends Node

# The orchestrator: the frame loop, the camera, the body lifecycle, structural
# events, and the wiring between modules. Rendering is render/pipeline.gd, the UI
# is ui/hud.gd (this file never builds a Control), and body derivation is
# sim/derive.gd.
#
# Floating origin: every camera sits at the origin, `cam_pos` (DVec3, scene units)
# is the camera's absolute position, and each object is placed at its scene
# position − cam_pos, subtracted in double (docs/godot.md). `b.scene_pos` is a
# body's absolute scene position.

const STEP_GUARD := 8000
const TRAIL_MAX := 600
const MESH_Y := -6.0
const Bindings = preload("res://ui/control_bindings.gd")
const JsonFile = preload("res://core/json_file.gd")

var state := SimState.new()
var pipe: RenderPipeline
var hud = null                    # Hud
var cam_pos := DVec3.new(0.0, 8.0, 24.0)
var cam_basis := Basis()
var cam_fov := 50.0
var cam_near := 0.01

var cam := OrreryCamera.new(cam_pos)

var spacetime_mesh = null         # SpacetimeMesh
var bright_stars: BrightStars = null
var painter = null                # Painter
var observer = null               # SurfaceObserver
var observatory: Observatory = null
var events: CosmicEvents = null
var expedition: Expedition = null
var showcase: Showcase = null
var galaxy: GalaxyScene = null
var sky_pass = null               # SkyPass
var flight = null                 # Spaceflight
var model_view = null             # ModelViewer
var lessons = null
var foundry = null
var inspector = null
var live_editor = null
var stage := {}                   # the course's API (see _build_stage)

var flashes: Array = []           # [{flash: Flash, abs: DVec3}]
var pending_collapse: Array = []
var keys := {}
var controls = Bindings.new()
var capture_action := ""
var capture_modifier := 0
var manual_dt = null
## False while physics is stepped without being looked at (a check, a screenshot's
## fast-forward): animate skips the presentation and keeps physics, structural events
## and everything physics reads unchanged. Set with set_drawn().
var drawn := true
var _held_dt := 0.0               # wall time skipped while undrawn, handed to the next drawn visual update
var model_open := false
var hangar: Hangar = null           # spaceflight's craft selection (ui/hangar.gd)
var voyager_replay: VoyagerReplay
var _voyager_saved_grain := 0.0
var hangar_open := false
var _hangar_launching := false
var _hangar_info_cache := {}
var _hangar_info_epoch := ""
var _world_rev := 0
var space_map: SpaceMap = null      # the M map (ui/space_map.gd)
var explore_map: ExploreMap = null  # planetary exploration's world picker (ui/explore_map.gd)
var saves_ui: SaveBrowser = null    # the save slots and the exit prompt (ui/save_browser.gd)
var _pending_capture := {}          # the scene as it was when Save game was chosen
var _after_save := Callable()       # what a save made from the exit prompt goes on to do
var model_restore = null
var xsec_open := false
var learn_entered := false
var last_craft := "saturnv"
var rest_spawn_angle := 0.0
var fps_count := 0
var fps_time := 0.0
var hud_acc := 0.0
var dragging := false
var drag_moved := false
var down_pos := Vector2.ZERO
var last_pos := Vector2.ZERO
var _world_placed: Array = []     # other nodes held at an absolute scene position [node, DVec3]
var _cmd := {}
var at_start := true
var title_reel: TitleReel
const HUD_MIN_SIZE := Vector2(900, 600)

static func fitted_window_scale(native_scale: float, usable_size: Vector2i) -> float:
	if usable_size.x <= 0 or usable_size.y <= 0: return native_scale
	return minf(native_scale, minf(usable_size.x / HUD_MIN_SIZE.x, usable_size.y / HUD_MIN_SIZE.y))

static func minimum_window_size(scale: float) -> Vector2i:
	# Fitted integer bounds can round one double ULP above a pixel.
	return Vector2i(ceili(HUD_MIN_SIZE.x * scale - 1e-9), ceili(HUD_MIN_SIZE.y * scale - 1e-9))

func configure_window_scale(scale: float) -> void:
	var win := get_window()
	win.content_scale_factor = scale
	win.min_size = minimum_window_size(scale)
	win.size = win.size.max(win.min_size)

# Scenario list groups: a scenario names its group; one that names none is not listed.
func _preset_group(id: String, label: String) -> Dictionary:
	return {"id": id, "label": label, "keys": Presets.PRESET_ORDER.filter(func(k): return Presets.PRESETS[k].get("group") == id)}

var PRESET_GROUPS: Array = []

# Spaceflight hides the orrery's controls: scenarios, editor, painter, spawner,
# body list, bands, camera modes and the time-scale slider. (SECTION_MODE /
# OPEN_BY_DEFAULT live in ui/hud.gd.)

# BOOT
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		_cmd[kv[0]] = kv[1] if kv.size() > 1 else ""
	# For checks: what they measure must not depend on what Settings last saved, and they
	# must not save over it. The temporary file exists only if the run saves a setting.
	if String(_cmd.get("settings", "")) == "default":
		AppIcon.file_path = OS.get_temp_dir().path_join("astrarium-settings-%d.json" % OS.get_process_id())
		controls = Bindings.new("")
		SaveStore.dir = OS.get_temp_dir().path_join("astrarium-saves-%d" % OS.get_process_id())
	# Closing the window asks whether to save first (request_quit_app).
	get_tree().set_auto_accept_quit(false)
	LaunchSite.use_authored_pads = String(_cmd.get("padmodels", "1")) != "0"
	if _cmd.has("winds"): Rocketry.winds_enabled = String(_cmd.winds) != "0"
	if _cmd.has("secular"): Physics.secular = String(_cmd.secular) != "0"
	if _cmd.has("pn"): Physics.post_newtonian = String(_cmd.pn) != "0"
	if _cmd.has("f107"): Rocketry.f107 = float(_cmd.f107)
	# Logical px, with the display scale as content scale. Screenshot mode takes
	# window pixels 1:1.
	var screen := DisplayServer.window_get_current_screen()
	var win := get_window()
	var usable_rect := DisplayServer.screen_get_usable_rect(screen)
	var usable := usable_rect.size - (win.get_size_with_decorations() - win.size)
	# Fit the automatic display scale without placing the logical minimum off-screen.
	var scale := fitted_window_scale(DisplayServer.screen_get_scale(screen), usable)
	configure_window_scale(1.0 if _cmd.has("out") else scale)
	if not _cmd.has("out") and usable.x > 0 and usable.y > 0:
		win.size = win.size.min(usable)
		var frame_offset := win.position - win.get_position_with_decorations()
		var frame_pos := win.get_position_with_decorations()
		var frame_limit := usable_rect.end - win.get_size_with_decorations()
		win.position = Vector2i(
			clampi(frame_pos.x, usable_rect.position.x, frame_limit.x),
			clampi(frame_pos.y, usable_rect.position.y, frame_limit.y)) + frame_offset

	# The course's own scenarios are in the list like everything else. A lesson
	# opens one, but nothing about them is only reachable through a lesson.
	PRESET_GROUPS = []
	for id in ScenarioFile.GROUPS: PRESET_GROUPS.append(_preset_group(id, ScenarioFile.GROUPS[id]))
	# The galactic scene's own scenarios: a different world, not orrery presets.
	PRESET_GROUPS.append({"id": "galaxies", "label": "Galaxies", "keys": GalModels.ORDER.duplicate()})
	_load_custom_scenarios()

	pipe = RenderPipeline.new()
	pipe.name = "Pipeline"
	add_child(pipe)
	var bg := CanvasLayer.new()
	bg.layer = -1
	add_child(bg)
	bg.add_child(pipe.display)
	SkyModel.init_sky_materials(pipe.sky_materials)

	spacetime_mesh = SpacetimeMesh.new()
	pipe.world_root.add_child(spacetime_mesh.node)

	painter = Painter.create_painter({
		"root": pipe.world_root,
		"get_body": func(id): return state.body_by_id(id),
		"get_scene_scale": func(): return state.scene_scale,
	})

	observer = SkyView.SurfaceObserver.new()
	sky_pass = SkyView.create_sky_pass()
	observatory = Observatory.new(self)
	events = CosmicEvents.new(self)
	expedition = Expedition.new(self)
	showcase = Showcase.new(self)
	galaxy = GalaxyScene.new(self)
	# Under the HUD, over the frame: the overlay is drawn in screen space.
	var sky_ui := CanvasLayer.new()
	sky_ui.layer = 0
	add_child(sky_ui)
	observatory.overlay = ConstellationOverlay.new()
	sky_ui.add_child(observatory.overlay)

	var ui_layer := CanvasLayer.new()
	ui_layer.layer = 1
	add_child(ui_layer)
	hud = Hud.new()
	hud.name = "Hud"
	ui_layer.add_child(hud)
	_bind_hud()

	flight = Spaceflight.create_spaceflight({
		"pipe": pipe, "state": state, "main": self,
		"panel": hud.mount("flightHud"),
		"console": hud.mount("flightConsole"),
		# The title reel flies vehicles too, silently.
		"toast": func(m): if not at_start: toast(m),
	})
	model_view = ModelViewer.create_model_viewer(pipe)
	hangar = Hangar.new()
	hangar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(hangar)
	hangar.pick.connect(_select_hangar)
	hangar.hover.connect(_on_craft_hover)
	hangar.start.connect(hangar_start)
	hangar.back.connect(quit_to_start)
	hangar.stage_moved.connect(_hangar_stage)
	space_map = SpaceMap.new()
	space_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	observatory.picker = SitePicker.new()
	observatory.picker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(observatory.picker)
	observatory.picker.step.connect(observatory.picker_step)
	observatory.picker.observe.connect(observatory.observe)
	observatory.picker.back.connect(quit_to_start)
	hud.add_child(space_map)
	space_map.fly.connect(func(d: String, g: String):
		close_map()
		flight.start_mission(d, g))
	space_map.skip.connect(func(d: String, g: String):
		close_map()
		var m = flight.start_mission(d, g)
		if m != null and m.failed == "": m.skip())
	space_map.abort.connect(func(): flight.abort_mission())
	space_map.closed.connect(func(): pipe.set_map_open(false))
	explore_map = ExploreMap.new()
	explore_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(explore_map)
	explore_map.explore.connect(enter_world)
	explore_map.back.connect(leave_explore_map)
	events.build_ui(hud)
	expedition.build_ui(hud)
	# Last, so it is over Settings, which it is opened from.
	saves_ui = SaveBrowser.new()
	saves_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(saves_ui)
	saves_ui.save_chosen.connect(save_game)
	saves_ui.load_chosen.connect(load_game)
	saves_ui.closed.connect(func():
		_pending_capture = {}
		_after_save = Callable())
	if flight.console != null: flight.console.action.connect(_on_console_action)
	_build_stage()
	lessons = LessonUI.create_lessons({"panel": hud.mount("courseMount"), "card": hud.mount("lessonCard"), "stage": stage})
	_build_foundry()

	hud.build_band_grid(Spectrum.BANDS)
	set_band(Spectrum.VISIBLE_BAND)
	hud.build_sky_settings(SkyModel.SKY_ENVIRONMENTS.keys(), SkyModel.SKY_PARAMS)
	set_mesh_style(state.mesh_style)
	hud.build_bindings(Bindings.GROUPS, controls.bindings)
	set_app_icon(AppIcon.saved(), false)
	_init_render_settings()
	render_preset_groups()
	render_craft_grid()
	hud.render_model_grid(model_view.list())
	var menu := []
	for k in FlightScenarios.vehicles():
		menu.append({"key": k, "name": FlightScenarios.NAMES[k], "scenarios": FlightScenarios.list(k)})
	hud.build_dev_page(menu, ["fxlab"] if ResourceLoader.exists(FXLAB) else [])
	hud.set_dev_mode(DevMode.enabled())
	MousePrefs.load_saved()
	hud.set_invert_y(MousePrefs.invert_y)

	# The panels only make sense once both simulators exist, so the initial mode
	# is applied here rather than where it is defined.
	for id in ["scenarioPanel", "controlPanel"]: set_panel_open(id, true)
	hud.set_settings_open(false)
	# The flight panel starts closed and only opens when there is a vessel.
	set_panel_open("flightPanel", false)
	# The cross-section starts closed and has no tab: it is opened from a focused
	# body, so there is nothing to come back to until one is focused.
	set_panel_open("xsecPanel", false)
	set_app_mode("sandbox", {"quiet": true})
	set_sky(state.sky)
	spacetime_mesh.node.visible = false
	hud.set_hud_hidden(true)

	get_viewport().size_changed.connect(resize)
	resize()
	# `preset=key` on the command line picks the scenario.
	title_reel = TitleReel.new(self)
	# `title=<shot>` holds the title on one shot (for screenshots), `title=0` keeps it still.
	if _cmd.has("scenario"):
		_scenario_pending = true
		_cli_scenario.call_deferred(String(_cmd.scenario))
	elif _cmd.has("title"):
		if _cmd.title != "0": title_reel.begin(String(_cmd.title))
		else: hud.set_title_veil(0.0)
	elif _cmd.has("preset") or _cmd.has("mode") or _cmd.has("out") or _cmd.has("eval"):
		var k: String = _cmd.get("preset", "solar" if _cmd.get("mode", "") in ["flight", "observatory", "showcase", "explore", "events", "expedition"] else "sandbox")
		load_preset(k if Presets.PRESETS.has(k) or GalaxyScene.has_preset(k) else "sandbox")
		if _cmd.has("craft"): last_craft = String(_cmd.craft)
		_start(String(_cmd.get("mode", "sandbox")), true)
	else:
		# Deferred: a harness that instantiates the stage and starts a mode at once
		# never builds the reel's scenes.
		(func(): if at_start and not title_reel.running: title_reel.begin()).call_deferred()
	var save_errors := []
	for error in [controls.last_error, lessons.last_error, AppIcon.last_error]:
		if error != "": save_errors.append(error)
	if not save_errors.is_empty(): toast(" ".join(save_errors), 6000)

# BODY CREATION
# Stars are coloured by blackbody temperature unless a preset overrides it.
func _star_color(b: Body):
	var spec := b.spec
	if spec.get("color") != null: return U.lin(int(spec.color))
	if b.teff != null: return Stellar.blackbody_color(float(b.teff))
	return null

# Build or rebuild a body's visual from its stored spec; the physics body survives.
func attach_visual(b: Body) -> void:
	var spec := b.spec
	var def := b.def
	var radius_scene := Derive.render_radius(b, spec, b.mass0, state.scene_scale, state.body_scale, state.true_scale)
	b.radius_scene = radius_scene
	b.contact_au = Derive.contact_au(b, spec)
	if spec.type == "bh": b.rs_scene = radius_scene

	var star_color = _star_color(b)
	var is_star_like: bool = spec.type == "star" or spec.type == "white-dwarf"
	# Rotational flattening and gravity darkening, from b.structure.
	var st: Dictionary = b.structure
	var gd = null
	if is_star_like and b.teff != null:
		gd = Structure.gravity_darkened_temps(float(b.teff), b.spin_frac)
	var flat: float = float(st.get("flattening", 0.0)) if st else 0.0
	var opts := VisualOpts.new()
	opts.radius_scene = radius_scene
	opts.oblate = 1.0 / (1.0 - flat) if flat else 1.0
	opts.spin_frac = b.spin_frac
	if gd: opts.t_pole = gd.tPole; opts.t_eq = gd.tEq; opts.gd_beta = gd.beta
	opts.radius_sun = b.radius_sun if b.radius_sun != null else (b.radius / Physics.AU_PER_RSUN if b.radius else null)
	opts.color = star_color if is_star_like else U.nz(spec.get("color"), def.color)
	opts.teff = b.teff
	opts.glow = U.nz(spec.get("glow"), def.glow)
	opts.spec_seed = spec.get("seed")
	opts.obliquity = spec.get("obliquity"); opts.tidal_lock = spec.get("tidalLock")
	opts.palette_name = spec.get("palette")
	opts.hot = spec.get("hot"); opts.atmosphere = spec.get("atmosphere"); opts.atm_color = spec.get("atmColor")
	opts.sea_level = spec.get("seaLevel"); opts.rings = spec.get("rings"); opts.ring_color = spec.get("ringColor")
	# Surface/atmosphere model parameters. Every one of them has a physical
	# default, so a preset only names the ones where the body is unusual.
	opts.land = spec.get("land"); opts.albedo = spec.get("albedo")
	opts.surface_k = spec.get("surfaceK"); opts.frost_k = spec.get("frostK"); opts.biota = spec.get("biota")
	opts.crater = spec.get("crater"); opts.regolith = spec.get("regolith"); opts.haze = spec.get("haze")
	opts.cloud_cover = spec.get("cloudCover"); opts.cloud_color = spec.get("cloudColor"); opts.atm_thick = spec.get("atmThick")
	opts.ring_inner = spec.get("ringInner"); opts.ring_outer = spec.get("ringOuter")
	opts.internal_heat = spec.get("internalHeat"); opts.vortices = spec.get("vortices")
	opts.transport = spec.get("transport"); opts.season = spec.get("season"); opts.arid = spec.get("arid")
	opts.plate_scale = spec.get("plateScale"); opts.land_relief = spec.get("landRelief"); opts.ocean_depth = spec.get("oceanDepth")
	var viz = Bodies.create_body_visual(b, opts)
	b.viz = viz
	_gate_band(b)
	var g: Node3D = viz.group
	# Non-star flattening: scale the group into the spheroid (structure.gd conserves
	# volume; Jupiter is 6.5% wider than tall). Star shaders deform their own mesh.
	if flat > 1e-4 and spec.type != "star" and spec.type != "white-dwarf":
		var k := float(st.radiusEqAU) / (float(st.radiusAU) if st.radiusAU else 1.0)
		g.scale = Vector3(k, k * (1.0 - flat), k)
	g.set_meta("body_id", b.id)
	# The full (possibly oblate) scale, kept so the size ease can multiply it
	# without flattening a spheroid back into a sphere.
	g.set_meta("base_vec", g.scale)
	b.size_k = 1.0
	g.position = b.scene_pos.rel_v3(cam_pos)
	pipe.world_root.add_child(g)

	# Point-source marker, carrying a true-scale body below a pixel. It lives in the
	# scene, not the group, so the visual's own transform never affects it.
	var emitter := is_star_like
	# A distant hole is seen as its disc, so the marker takes the disc's peak
	# temperature (dim in radio, bright in X-ray).
	var is_hole: bool = spec.type == "bh"
	var disc_t := Derive.disc_peak_temp(b.mass, float(b.structure.get("spin", 0.0))) if is_hole else 0.0
	var marker_color: Color
	if emitter:
		marker_color = star_color if star_color != null else (Stellar.blackbody_color(float(b.teff)) if b.teff != null else U.lin(0xfff2cc))
	elif is_hole:
		# the Planck colour fit saturates long before 10⁷ K; past ~40 000 K the eye
		# has nothing left to say beyond "blue-white", so clamp rather than extrapolate
		marker_color = Stellar.blackbody_color(minf(disc_t, 4.0e4))
	else:
		marker_color = U.lin(int(U.nz(spec.get("color"), def.color)))
	var gain := 2.2
	if spec.type == "star": gain = 26.0
	elif spec.type == "neutron" or spec.type == "white-dwarf" or is_hole: gain = 18.0
	b.marker = Marker.create_marker({
		"color": marker_color,
		"teff": disc_t if is_hole else float(U.nz(b.teff, 0.0)),
		# Emitters must stay bright enough to survive tone mapping and trip the
		# bloom; reflectors only need to be seen.
		"gain": gain,
	})
	b.marker.bv = float(BodyColour.BV.get(b.name, NAN))
	pipe.world_root.add_child(b.marker.mesh)

func detach_visual(b: Body) -> void:
	if b.viz != null:
		if b.viz.has_method("dispose"): b.viz.dispose()
		var g: Node3D = b.viz.group
		if is_instance_valid(g): g.queue_free()
		b.viz = null
	if b.marker != null:
		b.marker.dispose()
		if is_instance_valid(b.marker.mesh): b.marker.mesh.queue_free()
		b.marker = null

# Size easing: the mesh is rebuilt at the new radius, then started at its old size
# and grown geometrically over ~0.25 s.
func apply_size_ease(b: Body, dt: float) -> void:
	var e = b.size_ease
	if e == null: return
	e.t = minf(1.0, e.t + dt / 0.25)
	var k: float = pow(e.from, 1.0 - e.t)          # from → 1
	b.size_k = k
	if b.viz != null:
		var base: Vector3 = b.viz.group.get_meta("base_vec", Vector3.ONE)
		b.viz.group.scale = base * k
	if e.t >= 1.0:
		b.size_ease = null
		b.size_k = 1.0

# Swap every body between true and exaggerated size. Visuals bake radius into
# geometry and offsets, so they are rebuilt.
func rebuild_visuals() -> void:
	for b in state.bodies:
		detach_visual(b)
		attach_visual(b)
	# the follow distance was framed for the old size and is now meaningless
	var fb := state.body_by_id(state.follow_id)
	if fb: jump_cam_radius(frame_radius(fb))
	if state.cam_mode == "orbit": update_orbit_cam()

func refresh_structure(b: Body) -> Dictionary:
	return Derive.refresh_structure(b)

static func _normalized_body_spec(spec: Dictionary) -> Dictionary:
	var out := spec.duplicate()
	out.type = U.nz(out.get("type"), "planet")
	out.mass = U.nz(out.get("mass"), Derive.type_default(out.type).mass)
	return out

func _reject_body_input(reason: String, b: Body = null) -> void:
	toast("Cannot apply body: " + reason, 5000)
	if b != null and live_editor != null and live_editor.body == b: live_editor.reject_edit(b)

func spawn_body(spec: Dictionary) -> Body:
	spec = _normalized_body_spec(spec)
	var reason := Structure.input_error(spec)
	if not reason.is_empty():
		_reject_body_input(reason)
		return null
	var b := Derive.new_body(state.next_id, spec)
	state.next_id += 1
	b.scene_pos = b.pos.scaled(state.scene_scale)
	attach_visual(b)
	if spec.type == "world" and spec.get("home"): state.home_id = b.id

	# trail — compact bodies (tight, fast inspirals) get a short, faint trail so
	# the dense loops don't obscure what's happening; everything else gets a long one.
	var compact: bool = spec.type == "bh" or spec.type == "neutron"
	b.trail_max = 130 if compact else TRAIL_MAX
	b.trail_opacity = 0.28 if compact else 0.5
	b.trail_color = U.lin(int(U.nz(spec.get("color"), U.nz(b.def.get("glow"), 0x88aaff))))
	b.trail_buf = PackedFloat64Array()
	b.trail_buf.resize(b.trail_max * 3)
	b.trail_head = 0
	b.trail_count = 0
	b.trail = Trail.new(b.trail_max, b.trail_color, b.trail_opacity)
	pipe.world_root.add_child(b.trail.node)

	state.bodies.append(b)
	if not _climates_deferred: _sync_climate(b)
	_preset_clean = false
	_invalidate_hangar_cache()
	return b

# A preset's worlds draw from the light they start in, so they wait for all its stars.
var _climates_deferred := false
# The scene is the preset as loaded: no body spawned, edited or removed since (time may have
# run). Only then may a zoom-out replace it with the Galaxy (_at_galaxy_join).
var _preset_clean := false

# A rocky or ocean world has a climate and nothing else does; called wherever a type can change.
func _sync_climate(b: Body) -> void:
	if not ClimateInputs.applies(b.type): b.climate = null
	elif b.climate == null:
		b.climate = ClimateInputs.build(b, get_stars(), int(_cmd.get("seed", 0)))
		# Its visual was built before it had a climate, and an undrawn stage never updates it.
		var v = b.viz.inner if b.viz is Bodies.AccretionWrap else b.viz
		if v != null and v.has_method("snap_climate"): v.snap_climate()

## `refresh` false leaves the HUD to the caller: rebuilding its body list per removal
## makes emptying a scene N², and floods Godot's message queue past a few hundred.
func remove_body(id, refresh := true) -> void:
	var idx := -1
	for i in state.bodies.size():
		if state.bodies[i].id == id:
			idx = i
			break
	if idx < 0: return
	var b: Body = state.bodies[idx]
	if live_editor != null and is_same(live_editor.body, b):
		live_editor.sync(null)
		open_cross_section(false)
	b.alive = false
	_preset_clean = false
	detach_visual(b)
	if b.trail != null:
		b.trail.node.queue_free()
		b.trail = null
	state.bodies.remove_at(idx)
	_invalidate_hangar_cache()
	if state.focus_id == id:
		state.focus_id = null
		state.follow_id = null
	if refresh: refresh_ui()

# Empty the scene, including flashes and everything the painter tracks by id.
func clear_bodies() -> void:
	while not state.bodies.is_empty():
		remove_body(state.bodies[0].id, false)
	for f in flashes:
		f.flash.kill()
	flashes.clear()
	painter.clear()
	state.consumed = 0
	_invalidate_hangar_cache()
	refresh_ui()

# add a body orbiting the dominant mass (used by Spawn buttons)
func spawn_orbiting(type: String) -> void:
	var palette = ["jupiter", "saturn", "ice"][randi() % 3] if type == "gas-giant" else null
	spawn_body(place_spawn({"type": type, "palette": palette, "seed": randi() % 1000000000}))
	refresh_ui()

func _dominant() -> Body:
	var c: Body = null
	for b in state.bodies:
		if c == null or b.mass > c.mass: c = b
	return c

# A circular orbit about the dominant mass, shared by quick spawn and the Foundry.
## `plan` holds a bearing `ang`, a spread `off` and a chosen `a_au`, for a spawn previewed first.
func orbit_spec_around_dominant(spec: Dictionary, plan: Dictionary = {}) -> Dictionary:
	var center := _dominant()
	var Mc := maxf(center.mass, 1e-6) if center else 1.0
	var cpos := center.pos if center else DVec3.new()
	# Stay clear of whatever we are orbiting: outside its rendered disc, and
	# outside its horizon by a wide margin if it is a hole.
	var clear_au := maxf(maxf(center.radius_scene / state.scene_scale, center.rs * 8.0), center.radius) if center else 0.0
	var a_au := clear_au * 2.5 + (5.0 + float(plan.get("off", randf())) * 9.0) / state.scene_scale
	if plan.get("a_au") != null: a_au = maxf(float(plan.a_au), clear_au * 1.05)
	var ang: float = plan.get("ang", randf() * TAU)
	var pos := cpos.add(DVec3.new(cos(ang), 0.0, sin(ang)).scaled(a_au))
	var v := Physics.circular_speed(Mc + float(U.nz(spec.get("mass"), 0.0)), a_au)
	var tang := DVec3.new(-sin(ang), 0.0, cos(ang)).scaled(v)
	if center: tang.add_in(center.vel)
	var out := spec.duplicate()
	out.pos = pos.to_array()
	out.vel = tang.to_array()
	return out

# Place a spec at exactly zero velocity in front of the camera, offset so
# successive spawns don't overlap.
func rest_spec_at_rest(spec: Dictionary, advance := true) -> Dictionary:
	var centre := DVec3.new()
	var reach: float
	if state.cam_mode == "free":
		var fwd := DVec3.new(sin(cam.yaw) * cos(cam.pitch), sin(cam.pitch), cos(cam.yaw) * cos(cam.pitch))
		reach = maxf(cam.free_speed * 1.5, 2.0)
		centre.copy_from(cam_pos).add_scaled_in(fwd, reach)
	else:
		centre.copy_from(cam.target)
		reach = cam.radius
	# Fan successive spawns around the look-at point instead of stacking them.
	var angle := rest_spawn_angle + 2.399963           # golden angle, so they spread
	if advance: rest_spawn_angle = angle
	var off := reach * 0.32
	centre.x += cos(angle) * off
	centre.z += sin(angle) * off
	var pos_au := centre.scaled(1.0 / state.scene_scale)
	var out := spec.duplicate()
	out.pos = pos_au.to_array()
	out.vel = [0.0, 0.0, 0.0]
	return out

# At rest on the workbench, in orbit elsewhere; an empty scene is always at rest.
func place_spawn(spec: Dictionary, plan: Dictionary = {}) -> Dictionary:
	if state.spawn_at_rest or state.bodies.is_empty(): return rest_spec_at_rest(spec, plan.is_empty())
	return orbit_spec_around_dominant(spec, plan)

# Validate the complete request before changing live state or scene resources.
func edit_body(b: Body, patch: Dictionary):
	if b == null or not b.alive or not is_same(state.body_by_id(b.id), b): return null
	if patch.has("type") and (not patch.type is String or patch.type != b.type):
		_reject_body_input("Type changes are structural events; edits must keep the body's current type.", b)
		return null
	_preset_clean = false
	var spec := U.merged(b.spec, patch)
	spec.type = b.type
	spec.mass = U.nz(patch.get("mass"), b.mass)
	# Stored spawn vectors can be stale after integration. Unset edits keep live state.
	spec.pos = U.nz(patch.get("pos"), b.pos.to_array())
	spec.vel = U.nz(patch.get("vel"), b.vel.to_array())
	if patch.has("spinFrac") and not patch.has("spinHz"): spec.erase("spinHz")
	if patch.get("mass") != null:
		# Measured beats modelled — but a measurement describes ONE star. Once you
		# have changed its mass those numbers are no longer about this object.
		for k in Derive.MASS_EDIT_MEASUREMENTS: spec.erase(k)
	var reason := Structure.input_error(spec)
	if not reason.is_empty():
		_reject_body_input(reason, b)
		return null
	# No new visual or structure, and a tracked spin stays what the tides made it.
	if b.climate != null and ClimateInputs.climate_only(patch):
		b.spec = spec
		b.climate.apply_inputs(ClimateInputs.stated(spec))
		# So its era, cloud and ice answer while the clock is stopped.
		b.climate.step(1e-6, b, get_stars())
		refresh_ui()
		return b
	var old_mass := b.mass
	var old_softening := b.softening
	var old_type := b.type
	var moved: bool = b.pos.to_array() != Array(spec.pos)
	var accelerated: bool = b.vel.to_array() != Array(spec.vel)
	if patch.get("mass") != null:
		b.mass = float(spec.mass); b.mass0 = b.mass
		b.radius_sun = null
	b.pos.set_v(spec.pos[0], spec.pos[1], spec.pos[2])
	b.vel.set_v(spec.vel[0], spec.vel[1], spec.vel[2])
	b.scene_pos.copy_from(b.pos).scale_in(state.scene_scale)
	b.spec = spec
	var before := b.radius_scene
	var rotation_only := not patch.is_empty() and b.viz is StarVisual.StarViz
	for key in patch:
		if key not in ["spinFrac", "spinHz"]: rotation_only = false
	if not rotation_only: detach_visual(b)
	Derive.derive_body(b, spec)
	if rotation_only: b.viz.refresh_rotation()
	else: attach_visual(b)
	_sync_climate(b)
	if b.climate != null:
		b.climate.apply_inputs(ClimateInputs.stated(b.spec))
		b.climate.step(1e-6, b, get_stars())
	if moved and b.trail != null:
		# A teleport must not draw an orbit segment connecting unrelated positions.
		b.trail_head = 0
		b.trail_count = 0
		b.trail.pending = b.trail_max
		push_trail(b)
		b.trail.update(b, cam_pos)
	# Keep the followed body framed while it is being edited: the camera glides
	# and the mesh eases from its old size over the same time constant.
	var r := maxf(b.radius_scene, b.rs_scene)
	if before > 0.0 and r > 0.0:
		var jump := r / before
		if absf(log(jump)) > 0.01:
			b.size_ease = {"from": 1.0 / jump, "t": 0.0}
			if b.id == state.follow_id and state.cam_mode == "orbit":
				cam.radius_to = minf(frame_radius(b), 20000.0)
	# A verdict the sim only prints is a bug.
	b.m_check = null
	check_structural_limits(b)
	if moved or accelerated or b.mass != old_mass:
		Mission.invalidate_transfers()
	_invalidate_hangar_cache()
	if moved or accelerated or b.mass != old_mass or b.softening != old_softening or b.type != old_type:
		# Reclassification can change the pair potential.
		state.energy0 = null
	refresh_ui()
	return b

# STRUCTURAL CONSEQUENCES: when the interior model says a body can't hold itself
# up, it becomes something else (collapse, core collapse, reclassification).
func transmute(b: Body, new_type: String, why, remnant_spec: Dictionary = {}) -> void:
	var wpos := b.scene_pos.clone()
	# Measurements describe the original object, not its remnant or reclassification.
	if b.type != new_type:
		for key in ["radiusKm", "radiusSun", "contactAU", "rs", "teff", "luminosity", "spinHz", "visualSpinRadS"]:
			b.spec.erase(key)
		b.default_visual_spin_rad_s = null
		b.radius_sun = null; b.teff = null; b.luminosity = null; b.spectral = null
		b.rs = 0.0
	b.type = new_type
	Mission.invalidate_transfers()
	_invalidate_hangar_cache()
	# spinFrac rides in the spec because derive_body reads it from there.
	b.spec = U.merged(b.spec, {"type": new_type, "mass": b.mass, "spinFrac": b.spin_frac})
	b.spec.merge(remnant_spec, true)
	b.def = Derive.TYPE_DEFAULTS.get(new_type, Derive.TYPE_DEFAULTS.planet)
	if new_type == "bh":
		b.rs = Physics.schwarzschild(b.mass)
		b.radius = 0.0
		# A horizon has no photosphere; leaving a temperature behind would keep
		# re-imaging it as a star in the non-visible bands.
		b.teff = null; b.spectral = null; b.luminosity = null
		b.radius_sun = null
		spawn_flash(wpos, 0xffffff, maxf(_hole_render_radius(b) * 9.0, 0.6), 1.4)
		spawn_flash(wpos, 0x9fd0ff, maxf(_hole_render_radius(b) * 5.0, 0.4), 0.3)
	detach_visual(b)
	# Re-derive, don't just re-measure: building a body and editing one are the
	# same operation.
	Derive.derive_body(b, b.spec)
	attach_visual(b)
	_sync_climate(b)
	if why: toast(why, 5200)
	refresh_ui()

# A star at the end of its life. What it leaves behind is decided by
# end_state_of(), and in the pair-instability window it leaves nothing.
func core_collapse(b: Body) -> void:
	var end: Dictionary = Structure.end_state_of(b.mass, b.Z)
	var wpos := b.scene_pos.clone()
	var size := maxf(b.radius_scene * 22.0, 1.5)
	# Stand back far enough that the blast is something you watch rather than
	# something you are inside.
	recoil_camera(b, size)
	spawn_flash(wpos, 0xffffff, size, 0.55)
	spawn_flash(wpos, 0xffd0a0, size * 0.6, 0.16, {"kind": "shell", "grow": 12.0})
	state.consumed += 1
	if end.type == "none":
		toast("%s: pair-instability supernova — no remnant at all" % b.name, 6000)
		spawn_flash(wpos, 0x9fd8ff, size * 1.6, 0.10, {"kind": "shell", "grow": 18.0})
		remove_body(b.id)
		return
	b.mass = float(end.mass); b.mass0 = float(end.mass)
	b.spin_frac = minf(b.spin_frac + 0.55, 0.95)   # collapse spins it up
	# Asymmetric ejection kicks the remnant. The mass lost unbinds a companion anyway
	# when it exceeds half the system's (Blaauw 1961); the kick can do it with less.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([b.id, b.name, int(b.spec.get("seed", 0))])
	var kick := Structure.natal_kick_kms(String(end.type), b.mass, rng)
	if b.spec.has("kickKms"): kick = kick.normalized() * float(b.spec.kickKms) if kick != Vector3.ZERO else kick
	b.vel.add_scaled_in(DVec3.new(kick.x, kick.y, kick.z), 1000.0 / Rocketry.AU_M * Rocketry.YR_S)
	var kick_note := " — natal kick %s km/s" % U.fixed(kick.length(), 0) if kick != Vector3.ZERO else ""
	if end.type == "neutron":
		b.radius = Structure.neutron_radius_km(b.mass) * Physics.AU_PER_KM
		b.teff = null
		transmute(b, "neutron", "%s: core collapse → %s (%s)%s" % [b.name, end.label, CrossSection.fmt_mass(float(end.mass)), kick_note], {"visualSpinRadS": 30.0})
	elif end.type == "bh":
		transmute(b, "bh", "%s: core collapse → %s (%s)%s" % [b.name, end.label, CrossSection.fmt_mass(float(end.mass)), kick_note])
	else:
		b.radius_sun = Structure.white_dwarf_radius_sun(b.mass)
		b.radius = float(b.radius_sun) * Physics.AU_PER_RSUN
		b.teff = 30000.0
		transmute(b, "white-dwarf", "%s: envelope shed → %s (%s)" % [b.name, end.label, CrossSection.fmt_mass(float(end.mass))], {"teff": 30000.0})

# Stand back from an explosion you were watching from close up — but only for
# whoever was following the body, never pulling IN, and as a glide.
func recoil_camera(b: Body, blast_size: float) -> void:
	if b.id != state.follow_id or state.cam_mode != "orbit": return
	cam.radius_to = minf(maxf(cam.radius, blast_size * 2.4), 20000.0)

# Every mass change can cross a hard structural threshold, even a small merger.
## `near` indexes state.bodies at their current positions and masses; null builds one.
func check_structural_limits(b: Body, near: Neighbours = null) -> void:
	if not b.alive or b.type == "bh": return
	if _check_tidal_limit(b, near): return
	if _check_nova(b): return
	if Physics.secular and b.type == "star" and b.phase != null and float(b.phase) >= Structure.LIFE_CLOCK[-1][0]:
		core_collapse(b)
		return
	# Winds and overflow move masses a little every frame: the hard limits are tested
	# on every change, the structure re-derived once the mass or age has moved.
	var crossed := (b.type == "neutron" and b.mass > Structure.tov_limit(b.spin_frac)) \
		or (b.type == "white-dwarf" and b.mass >= Structure.LIMITS.chandrasekhar)
	var aged: bool = b.type == "star" and b.phase != null and absf(float(b.phase) - float(b.structure.get("phaseF", b.phase))) > 1e-4
	if not crossed and not aged and b.m_check != null and absf(b.mass - float(b.m_check)) <= 1e-9 * b.mass: return
	b.m_check = b.mass
	if aged: b.spec.phase = b.phase   # an edit re-derives from the spec
	var st := refresh_structure(b)

	if b.type == "neutron" and b.mass > Structure.tov_limit(b.spin_frac):
		transmute(b, "bh", "%s passed the TOV limit at %s — nothing can hold it up. Collapsed to a black hole." % [b.name, CrossSection.fmt_mass(b.mass)])
		return
	if b.type == "white-dwarf" and b.mass >= Structure.LIMITS.chandrasekhar:
		var wpos := b.scene_pos.clone()
		var blast := maxf(b.radius_scene * 40.0, 2.0)
		recoil_camera(b, blast)
		spawn_flash(wpos, 0xffffff, blast, 0.4)
		# The ejecta. A Type Ia unbinds the entire star at ~10 000 km/s, so this
		# is the one that must not still be sitting there looking like a star.
		spawn_flash(wpos, 0xbfe0ff, blast * 0.6, 0.12, {"kind": "shell", "grow": 14.0})
		toast("%s reached the Chandrasekhar mass — Type Ia supernova, nothing left" % b.name, 6000)
		state.consumed += 1
		remove_body(b.id)
		return
	# A body that has crossed an ignition threshold is a different object.
	if st.get("type") != b.type and st.get("reclassifiedFrom"):
		transmute(b, st.type, "%s: %s" % [b.name, st.verdict.detail])

# NOVAE. A white dwarf below the steady-burning rate keeps what Roche-lobe overflow
# brings until the envelope's base reaches ignition pressure, then throws it off
# (Structure.nova_ignition_mass). _step_secular accumulates the envelope.
func _check_nova(b: Body) -> bool:
	if b.type != "white-dwarf": return false
	var env := float(b.extra.get("novaEnvelope", 0.0))
	if env <= 0.0 or env < Structure.nova_ignition_mass(b.mass, b.radius): return false
	b.mass -= env
	b.extra.novaEnvelope = 0.0
	b.extra.novae = int(b.extra.get("novae", 0)) + 1
	spawn_flash(b.scene_pos.clone(), 0xfff1d0, maxf(b.radius_scene * 30.0, 1.0), 0.5)
	toast("%s: classical nova — %s of accreted hydrogen ignited and thrown off" % [b.name, CrossSection.fmt_mass(env)], 5000)
	b.m_check = null
	return false

# TIDES. The neighbour pulling hardest (largest M/d³) tears `b` apart inside
# Structure.disruption_radius. Contact handles anything closer, so only a radius
# outside contact is watched. A pass that dips inside it between two checks is caught
# when the radial velocity has turned outward, the osculating periapsis was inside,
# and the orbit's time since periapsis fits in the interval.
var _tidal_rv := {}   # "victim:primary" → [r·v, sim_years] at the last check
func _check_tidal_limit(b: Body, near: Neighbours = null) -> bool:
	var prim := (near if near != null else Neighbours.new(state.bodies)).strongest_pull(b)
	if prim == null: return false
	var r_d := Structure.disruption_radius(b.type, b.mass, b.radius, prim.mass)
	var contact := (prim.rs if prim.type == "bh" else (prim.contact_au if prim.contact_au != 0.0 else prim.radius)) \
		+ (b.contact_au if b.contact_au != 0.0 else b.radius)
	var key := "%d:%d" % [b.id, prim.id]
	if r_d <= contact:
		_tidal_rv.erase(key)
		return false
	var rel := DVec3.new().sub_vectors(b.pos, prim.pos)
	var vrel := DVec3.new().sub_vectors(b.vel, prim.vel)
	var d := rel.length()
	var rv := rel.dot(vrel)
	var inside := d < r_d
	var last: Array = _tidal_rv.get(key, [0.0, state.sim_years])
	if not inside and float(last[0]) < 0.0 and rv >= 0.0:
		inside = _passed_inside(d, vrel.length_sq(), rel.cross(vrel).length_sq(),
			Physics.G * (prim.mass + b.mass), r_d, state.sim_years - float(last[1]))
	_tidal_rv[key] = [rv, state.sim_years]
	if inside: tidal_disrupt(b, prim, r_d)
	return inside

## True when an outbound two-body orbit at distance d had its periapsis inside r_d
## within the last `dt` years (Kepler's equation in the orbit's own branch).
static func _passed_inside(d: float, v2: float, h2: float, mu: float, r_d: float, dt: float) -> bool:
	var energy := 0.5 * v2 - mu / d
	var e := sqrt(maxf(1.0 + 2.0 * energy * h2 / (mu * mu), 0.0))
	var q := h2 / (mu * (1.0 + e))
	if q >= r_d: return false
	var since: float
	if absf(e - 1.0) < 1e-6:
		var D := sqrt(maxf(d / q - 1.0, 0.0))
		since = sqrt(2.0 * q * q * q / mu) * (D + D * D * D / 3.0)
	elif e < 1.0:
		var a := -mu / (2.0 * energy)
		var E := acos(clampf((1.0 - d / a) / e, -1.0, 1.0))
		since = (E - e * sin(E)) * sqrt(a * a * a / mu)
	else:
		var a := mu / (2.0 * energy)
		var F := acosh(maxf((1.0 + d / a) / e, 1.0))
		since = (e * sinh(F) - F) * sqrt(a * a * a / mu)
	return since <= dt * 1.000001

# A world torn apart round a planet stays in orbit as a ring, so the planet keeps its
# mass. Round a star or a compact object, about half the debris is bound and falls back
# while the rest is flung out (Rees 1988).
func tidal_disrupt(b: Body, prim: Body, r_d: float) -> void:
	var ring := prim.type in ["planet", "world", "gas-giant"]
	var bound := 1.0 if ring else 0.5
	var dm := b.mass * bound
	prim.vel.scale_in(prim.mass / (prim.mass + dm))
	prim.vel.add_scaled_in(b.vel, dm / (prim.mass + dm))
	prim.mass += dm
	prim.mass0 = prim.mass
	prim.spec = U.merged(prim.spec, {"mass": prim.mass})
	var wpos := b.scene_pos.clone()
	var size := maxf(b.radius_scene * 18.0, 1.0)
	recoil_camera(b, size)
	spawn_flash(wpos, 0xffe2c0 if b.type == "star" else 0xd8c8b0, size, 0.6)
	spawn_flash(wpos, 0xffc890, size * 0.7, 0.14, {"kind": "shell", "grow": 8.0})
	var where := "%s's Roche limit (%s)" % [prim.name, CrossSection.fmt_length(r_d)]
	if ring:
		toast("%s passed inside %s and was torn apart. The debris stays in orbit as a ring." % [b.name, where], 7000)
		var span: Dictionary = Painter.ring_span(prim.mass, prim.radius if prim.radius else 1e-6, "rock")
		apply_paint_spec({"kind": "ring", "body": prim.name, "inner": span.inner, "outer": maxf(r_d, span.inner * 1.1),
			"tilt": 0.0, "color": 0xb8a890, "label": "debris of %s" % b.name})
	else:
		toast("%s passed inside %s: a tidal disruption. About half the debris is bound and falls onto %s; the rest is flung out." % [b.name, where, prim.name], 7000)
	if state.follow_id == b.id: set_follow(prim)
	state.consumed += 1
	remove_body(b.id)
	_tidal_rv.erase("%d:%d" % [b.id, prim.id])
	# The primary's mass moved: a neutron star fed past the TOV mass collapses.
	Derive.refresh_structure(prim)
	refresh_ui()

# FLASH SPRITES — sim/flash.gd holds the two kinds (light vs matter).
func spawn_flash(world_pos: DVec3, color: int, size: float, decay: float = 0.8, opt: Dictionary = {}) -> void:
	var f = Flash.create(color, size, decay, float(opt.get("grow", 2.0)), String(opt.get("kind", "flash")))
	pipe.world_root.add_child(f.node)
	f.node.position = world_pos.rel_v3(cam_pos)
	flashes.append({"flash": f, "abs": world_pos.clone()})

# PHYSICS STEP
func get_holes() -> Array:
	var hs := state.bodies.filter(func(b): return b.type == "bh")
	hs.sort_custom(func(a, b): return a.mass > b.mass)
	return hs

func get_stars() -> Array:
	# White dwarfs light a scene too — Sirius B is 25 000 K, hotter than Sirius A.
	return state.bodies.filter(func(b): return (b.type == "star" or b.type == "white-dwarf") and b.alive)

func get_home() -> Body:
	return state.body_by_id(state.home_id) if state.home_id != null else null

# Hottest emitter in the scene, in kelvin. The multi-wavelength imaging anchors
# its gain to this — see PostFX.set_scene_temp.
func scene_max_temp() -> float:
	var t := 0.0
	for b in state.bodies:
		if b.type == "star" or b.type == "white-dwarf": t = maxf(t, float(U.nz(b.teff, Stellar.effective_temp(b.mass))))
		elif b.type == "neutron": t = maxf(t, 1.0e6)
		elif b.type == "bh": t = maxf(t, Derive.disc_peak_temp(b.mass, float(b.structure.get("spin", 0.0))))
	return t if t else 5800.0

# The per-frame sun list for every lighting path. Intensity is the star's flux at
# the home world in solar constants, the same number the climate integrates.
func update_suns() -> void:
	var stars := get_stars()
	var home := get_home()
	state.suns.clear()
	for s in stars:
		var L: float = float(U.nz(s.luminosity, Stellar.luminosity(s.mass))) * (s.activity.bolometric if s.activity != null else 1.0)
		var d := maxf(home.pos.distance_to(s.pos), 1e-3) if home else 1.0
		var sun := VisualCtx.Sun.new()
		sun.body = s
		sun.pos_rel = s.scene_pos.rel_v3(cam_pos)
		sun.pos_abs = s.scene_pos
		sun.color = Stellar.blackbody_color(float(U.nz(s.teff, Stellar.effective_temp(s.mass))))
		sun.intensity = L / (d * d) if home else L
		sun.dist_au = d
		sun.ang_radius = atan(s.radius_scene / maxf(d * state.scene_scale, 1e-4))
		sun.ang_true = atan(Physics.stellar_radius(s.mass) / d)
		state.suns.append(sun)
	state.suns.sort_custom(func(a: VisualCtx.Sun, b: VisualCtx.Sun): return a.intensity > b.intensity)

# Smallest resolved-needs timescale among bodies — the dynamical time of the
# tightest/fastest pair (sim/derive.gd).
func dynamic_step() -> float:
	return Derive.dynamic_step(state.bodies, state.max_step)

# Returns the simulated time actually integrated (< sim_dt when the sub-step guard
# trips). Drive anything on the simulated clock from the return value.
func step_physics(sim_dt: float, coupled := false) -> float:
	if not coupled: state.last_resolution_limited = false
	if not is_finite(sim_dt) or not is_finite(state.sim_years) or (sim_dt > 0.0 and
		not state.can_advance_years(sim_dt)):
		state.last_resolution_limited = true
		if not coupled:
			state.last_steps = 0
			_commit_positions(false)
		return 0.0
	if sim_dt <= 0.0:
		if not coupled:
			state.last_steps = 0
			_commit_positions(false)
		return 0.0
	# The sub-step loop runs natively when native/ is built, in GDScript otherwise.
	var r := NBody.step_physics(state.bodies, sim_dt, state.max_step, state.gw_boost, handle_merger,
		state.last_steps if coupled else 0)
	var stepped: float = r.stepped
	state.last_steps = int(r.steps)
	state.last_resolution_limited = state.last_resolution_limited or bool(r.get("resolution_limited", false))
	# Advance the clock by what was actually integrated, not by what was asked
	# for: the deficit during a guarded close encounter is never repaid.
	state.advance_years(stepped)
	_step_secular(stepped)
	if coupled: return stepped
	_commit_positions(true)
	_step_climate(stepped)
	return stepped

# Stars age along their track; overflow's mass is booked by what the accretor does
# with it (Structure.accretion_regime); a tidally torqued star's spin_frac follows Ω.
func _step_secular(stepped: float) -> void:
	if not Physics.secular or stepped <= 0.0: return
	for b in state.bodies:
		if not b.alive: continue
		if b.type == "star" and b.phase != null:
			b.phase = Structure.phase_after(float(b.phase), stepped, float(b.structure.get("msLifetime", 0.0)))
			if b.spin_tracked:
				var crit := Structure.breakup_omega(b.mass, b.radius, "star") * Rocketry.YR_S
				var frac: float = clampf(absf(b.spin_omega) / crit, 0.0, 1.15) if crit > 0.0 else b.spin_frac
				if absf(frac - b.spin_frac) > 1e-3 * maxf(b.spin_frac, 1e-3):
					b.spin_frac = frac
					b.spec.spinFrac = frac
					b.m_check = null
		if b.gained > 0.0 and b.type == "white-dwarf":
			var fate := Structure.accretion_regime(b.mass, b.gained / stepped)
			match String(fate.regime):
				"nova": b.extra.novaEnvelope = float(b.extra.get("novaEnvelope", 0.0)) + b.gained
				"wind": b.mass -= b.gained - float(fate.retained) * stepped
			b.extra.accretionRegime = fate.regime
		b.extra.accretionRate = b.gained / stepped
		b.extra.overflowRate = b.shed / stepped
		b.gained = 0.0
		b.shed = 0.0

# How many worlds other than the home world and the panel's step in one frame. Each of the
# rest owes its accepted years until its turn, so the clock is the same for all of them.
const CLIMATE_TURNS := 2
var _climate_frame := 0

## Advance the climates on the same simulated clock. The panel's world, read below, and
## the home world, whose sky is drawn, are exact every frame; the others take turns.
func _step_climate(stepped: float) -> void:
	if not stepped > 0.0: return
	var stars := get_stars()
	var home := climate_home()
	var shown := climate_world()
	var waiting := 0
	for b in state.bodies:
		if b.climate != null and b != home and b != shown: waiting += 1
	var rounds := maxi(1, ceili(float(waiting) / CLIMATE_TURNS))
	var turn := _climate_frame % rounds
	_climate_frame += 1
	var i := 0
	for b in state.bodies:
		if b.climate == null: continue
		if b == home or b == shown:
			b.climate.catch_up(stepped, b, stars)
		else:
			if i % rounds == turn: b.climate.catch_up(stepped, b, stars)
			else: b.climate.pending += stepped
			i += 1

## The world the climate panel reads: the focused body if it has a climate, else home.
func climate_world() -> Body:
	var focused := state.body_by_id(state.focus_id)
	if focused != null and focused.climate != null: return focused
	var home := climate_home()
	return home if home != null and home.climate != null else null

## The home world as the climates know it. A visit lends home_id to the world it stands on, for the
## sky; which worlds step exactly every frame must not follow it, or the climates step differently.
func climate_home() -> Body:
	var v: SurfaceVisit = showcase.visit if showcase != null else null
	if v != null and v.ready:
		var before = v.home_before()
		return state.body_by_id(before) if before != null else null
	return get_home()

# The panel follows climate_world(): shown or not, and sliders on that world's inputs.
func _sync_climate_panel() -> void:
	var w := climate_world()
	hud.set_shown("climatePanel", w != null)
	if w == null: return
	var cl: Climate = w.climate
	hud.set_slider("mixed", cl.mixed_layer, "%s m" % U.fixed(cl.mixed_layer, 0))
	var co2 := float(cl.pressures.pCO2)
	hud.set_slider("co2", U.log10(maxf(co2, 1e-6)), Hud.format_bar(co2))

func _advance_flight_world(coordinate_seconds: float) -> float:
	return step_physics(coordinate_seconds / Rocketry.YR_S, true) * Rocketry.YR_S

# commit scene positions + trails after the sub-steps
func _commit_positions(push: bool) -> void:
	var k := state.scene_scale
	var obs: DVec3 = cam_pos.scaled(1.0 / k) if Scale.light_time and k > 0.0 else null
	for b in state.bodies:
		# Light time t − d/c to first order: the body less its velocity times the delay.
		var tau: float = b.pos.distance_to(obs) / Physics.C if obs != null else 0.0
		b.scene_pos.set_v((b.pos.x - b.vel.x * tau) * k, (b.pos.y - b.vel.y * tau) * k, (b.pos.z - b.vel.z * tau) * k)
		if push: push_trail(b)

func handle_merger(ev: Dictionary) -> void:
	var surv: Body = ev.survivor
	var gone: Body = ev.absorbed
	var wpos := surv.pos.scaled(state.scene_scale)
	if surv.type == "bh" or gone.type == "bh":
		var was_bh := surv.type == "bh"
		if was_bh and gone.type == "bh":
			# Two holes: the remnant is lighter by what the waves carried off, spins,
			# and recoils in the orbital plane. The recoil's direction there is set by
			# the merger phase, which a Newtonian contact doesn't resolve; this uses
			# the lighter hole's motion.
			var m2 := gone.mass
			var m1 := surv.mass - m2
			var eta := m1 * m2 / (surv.mass * surv.mass)
			var kick := DVec3.new().sub_vectors(gone.vel, surv.vel)
			if kick.length() > 0.0:
				surv.vel.add_scaled_in(kick, Physics.merger_kick_kms(eta) / Rocketry.AU_M * 1000.0 * Rocketry.YR_S / kick.length())
			surv.mass *= 1.0 - Physics.merger_radiated_fraction(eta)
			surv.mass0 = surv.mass
			surv.spin_frac = Physics.merger_spin(eta)
			surv.spec = U.merged(surv.spec, {"mass": surv.mass, "spinFrac": surv.spin_frac})
		surv.type = "bh"
		surv.rs = Physics.schwarzschild(surv.mass)
		# The physics type changed, so the spec and the meshes have to follow it.
		if not was_bh:
			surv.spec = U.merged(surv.spec, {"type": "bh", "mass": surv.mass})
			for key in ["radiusSun", "radiusKm", "contactAU", "teff", "luminosity", "spinHz", "visualSpinRadS"]:
				surv.spec.erase(key)
			Derive.derive_body(surv, surv.spec)
			detach_visual(surv)
			attach_visual(surv)
			_sync_climate(surv)
		var rs_s := _hole_render_radius(surv)
		spawn_flash(wpos, 0xffffff, rs_s * 9.0, 1.6)             # bright ringdown burst
		spawn_flash(wpos, 0xffd2a0, rs_s * 5.0, 0.32)            # slow lingering afterglow
	elif surv.type == "neutron" and gone.type == "neutron":
		spawn_flash(wpos, 0xffffff, surv.radius_scene * 60.0, 1.4)
		# kilonova: the tidal tails and the disc wind, which really are ejecta
		spawn_flash(wpos, 0xbfe0ff, surv.radius_scene * 34.0, 0.28, {"kind": "shell", "grow": 10.0})
	else:
		spawn_flash(wpos, 0xffaa66, surv.radius_scene * 14.0, 0.8, {"kind": "shell", "grow": 6.0})
	# The next sub-step needs the merged body's physical contact radius.
	Derive.refresh_structure(surv)
	state.consumed += 1
	remove_body(gone.id)
	refresh_ui()

func push_trail(b: Body) -> void:
	if b.trail == null: return
	var M := b.trail_max
	var head := b.trail_head
	b.trail_buf[head * 3] = b.scene_pos.x
	b.trail_buf[head * 3 + 1] = b.scene_pos.y
	b.trail_buf[head * 3 + 2] = b.scene_pos.z
	b.trail_head = (head + 1) % M
	b.trail_count = mini(b.trail_count + 1, M)
	b.trail.pending += 1

# Public framing operations used by body events and course requests.
func jump_cam_radius(r: float) -> void:
	cam.jump_radius(r)

func frame_radius(b: Body) -> float:
	return cam.frame_radius(b)

func glide_target_to(p: DVec3) -> void:
	cam.glide_target_to(p)

func update_orbit_cam() -> void:
	cam_basis = cam.update_orbit(cam_basis)

func _hole_render_radius(b: Body) -> float:
	return Derive.hole_render_radius(b.rs, state.scene_scale, state.body_scale, state.true_scale)

func set_follow(body: Body) -> void:
	state.follow_id = body.id if body else null
	state.focus_id = body.id if body else null
	if body:
		jump_cam_radius(frame_radius(body))
		# Decide a long-distance cut using the destination's framing radius.
		glide_target_to(body.scene_pos)
		if state.cam_mode == "orbit": update_orbit_cam()
	refresh_ui()

func _view_size() -> Vector2:
	return Vector2(pipe.view_size)

func handle_pick(pos: Vector2) -> void:
	if state.cam_mode == "flight" or galaxy.active or events.drives_frame() or expedition.drives_frame(): return
	# At a vehicle's controls a click is the vehicle's, not a pick.
	var tr := showcase.traverse()
	if tr != null and tr.driving: return
	if observatory.active and state.cam_mode == "surface":
		if not observatory.picking: observatory.sky_click(pos, _view_size())
		return
	set_follow(cam.pick(state.bodies, pos, _view_size(), cam_fov, cam_basis))

# SHUTDOWN. Bodies and visuals hold each other, and the post chain and lens
# marcher own RenderingDevice RIDs, so tear down explicitly, in scenario-switch order.
func _exit_tree() -> void:
	# A frame on a worker reads the stage's statics; nothing may go while it runs.
	if observatory != null: observatory.desk.finish()
	if events != null: events.dispose()
	if expedition != null:
		expedition.close()
		expedition.collect()
	if galaxy != null: galaxy.leave()
	if flight != null: flight.release()
	if model_view != null: model_view.dispose()
	clear_bodies()
	_drop_lessons()
	if sky_pass != null: sky_pass.release()
	if pipe != null:
		pipe.postfx.release()
		pipe.lens.release()
	flight = null; model_view = null; lessons = null; foundry = null
	inspector = null; live_editor = null; painter = null; observer = null
	sky_pass = null; spacetime_mesh = null
	stage.clear(); flashes.clear(); pending_collapse.clear(); _world_placed.clear()
	state = null
	# the vehicle-model cache is orphan node trees, which nothing frees on its own
	CraftAssets.clear()
	PlanetMaps.finish_pending()

## The lesson card may be holding an instrument (the cutaway owns its own
## small world), so it is released through the card, not just dropped.
func _drop_lessons() -> void:
	if lessons != null: lessons._drop_cutaway()

func _unhandled_input(e: InputEvent) -> void:
	if at_start or hud.settings_open or voyager_replay != null or saves_open(): return
	if explore_map != null and explore_map.visible: return
	if events != null and events.active:
		if events.archive.visible: return
		if events.input(e):
			get_viewport().set_input_as_handled()
			return
	if expedition != null and expedition.active and e is InputEventKey and (e as InputEventKey).pressed:
		if expedition.input(e):
			get_viewport().set_input_as_handled()
			return
	# Pointing a rotorcraft: the captured mouse's own motion is the aim.
	if e is InputEventMouseMotion and showcase.aiming():
		showcase.traverse().aim((e as InputEventMouseMotion).relative)
		return
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			var tr := showcase.traverse()
			if tr != null: tr.set_mouse_held(mb.pressed)
			if mb.pressed:
				dragging = true; drag_moved = false
				down_pos = mb.position; last_pos = mb.position
			else:
				# Only interactions that began on the canvas are picks.
				var was := dragging
				dragging = false
				if was and not drag_moved and not model_open and not expedition.active: handle_pick(mb.position)
		elif mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			# A wheel notch is ~100 deltaY in a browser.
			var dy := -100.0 * mb.factor if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 100.0 * mb.factor
			_wheel(dy)
	elif e is InputEventPanGesture:
		_wheel((e as InputEventPanGesture).delta.y * 12.0)
	elif e is InputEventMouseMotion and dragging:
		var mm := e as InputEventMouseMotion
		var dx := mm.position.x - last_pos.x
		var dy := mm.position.y - last_pos.y
		if absf(mm.position.x - down_pos.x) + absf(mm.position.y - down_pos.y) > 4.0: drag_moved = true
		last_pos = mm.position
		if model_open:
			model_view.drag(dx, dy)
		elif events != null and events.drives_frame():
			events.view.drag(dx, dy)
		elif expedition != null and expedition.active:
			expedition.drag(dx, dy)
		elif state.cam_mode == "flight":
			flight.drag(dx, dy)
		elif state.cam_mode == "orbit":
			cam.drag_orbit(dx, dy)
			update_orbit_cam()
		elif state.cam_mode == "surface" and showcase.traverse() != null and showcase.traverse().driving:
			showcase.traverse().drag(dx, dy)
		elif state.cam_mode == "surface":
			# scale the look speed with the zoom, so a narrow FOV pans slowly
			var k: float = observer.fov / 62.0 * 0.0032
			observer.look(-dx * k, -dy * k)
			observatory.tracking = ""
			observatory.tracking_dir = null
		else:
			cam.drag_free(dx, dy)
	elif e is InputEventKey:
		_key(e as InputEventKey)

func _input(e: InputEvent) -> void:
	if not e is InputEventKey: return
	# The save card takes the keyboard whole: its own Esc, and a name being typed. A key let go meanwhile is still let
	# go, or a vehicle would read it as held once the card closes.
	if saves_open():
		var up := e as InputEventKey
		if not up.pressed: keys[up.physical_keycode if up.physical_keycode != 0 else up.keycode] = false
		return
	var key := e as InputEventKey
	if voyager_replay != null:
		if key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
			_return_from_voyager()
			get_viewport().set_input_as_handled()
		return
	if capture_action != "":
		_capture_key(key)
		get_viewport().set_input_as_handled()
		return
	if key.pressed and not key.echo and space_map != null and space_map.visible \
			and (key.keycode == KEY_ESCAPE or controls.matches("space_map", key)):
		close_map()
		get_viewport().set_input_as_handled()
		return
	if key.pressed and not key.echo and controls.matches("space_map", key) and not hud.settings_open \
			and flight != null and flight.active and flight.docking == null and not at_start:
		open_map()
		get_viewport().set_input_as_handled()
		return
	if key.pressed and not key.echo and observatory.picking and not hud.settings_open:
		var handled := true
		if controls.matches("site_previous", key): observatory.picker_step(-1)
		elif controls.matches("site_next", key): observatory.picker_step(1)
		elif controls.matches("site_observe", key) or key.keycode == KEY_KP_ENTER: observatory.observe()
		elif key.keycode == KEY_ESCAPE or controls.matches("settings", key): quit_to_start()
		else: handled = false
		if handled:
			get_viewport().set_input_as_handled()
			return
	if key.pressed and not key.echo and (explore_map.visible or events.archive.visible) and not hud.settings_open and key.keycode == KEY_ESCAPE:
		if explore_map.visible: leave_explore_map()
		else: quit_to_start()
		get_viewport().set_input_as_handled()
		return
	if key.pressed and not key.echo and key.keycode == KEY_ESCAPE and not hud.settings_open and expedition != null and expedition.active and expedition.panel.map.wide:
		expedition.panel.map.open(false)
		get_viewport().set_input_as_handled()
		return
	if key.pressed and not key.echo and (key.keycode == KEY_ESCAPE or controls.matches("settings", key)):
		# The title opens Settings from its menu; Esc only closes it there, or goes back a menu.
		if at_start and not hud.settings_open and key.keycode == KEY_ESCAPE and hud.title_back():
			pass
		elif not at_start or hud.settings_open:
			hud.set_settings_open(not hud.settings_open)
			keys.clear()
		get_viewport().set_input_as_handled()
		return
	if hud.settings_open or at_start and hud.start_screen.visible and hud.title_dial.key(key):
		get_viewport().set_input_as_handled()

func _capture_key(e: InputEventKey) -> void:
	if e.echo: return
	var code := e.physical_keycode if e.physical_keycode != 0 else e.keycode
	if code == KEY_SHIFT or code == KEY_CTRL or code == KEY_ALT:
		if e.pressed:
			capture_modifier = code
		elif capture_modifier == code:
			_finish_capture([code, false, false, false])
		return
	if not e.pressed: return
	if code == KEY_ESCAPE and capture_action != "settings":
		capture_action = ""
		hud.update_binding_labels(controls.bindings)
		return
	_finish_capture([code, e.shift_pressed, e.ctrl_pressed, e.alt_pressed])

func _finish_capture(binding: Array) -> void:
	var accepted: bool = controls.bind(capture_action, binding)
	capture_action = ""
	capture_modifier = 0
	hud.update_binding_labels(controls.bindings)
	keys.clear()
	if not accepted: toast(controls.last_error if controls.last_error != "" else "Choose a key not reserved for Settings", 6000)

func _choose_binding(action: String) -> void:
	capture_action = "" if capture_action == action else action
	capture_modifier = 0
	hud.update_binding_labels(controls.bindings)
	if capture_action != "": hud.show_binding_capture(capture_action)

func _wheel(delta_y: float) -> void:
	# The zoom floor only has to stay clear of float32 denormals.
	if model_open: model_view.wheel(delta_y)
	elif events != null and events.drives_frame(): events.view.wheel(delta_y)
	elif expedition != null and expedition.active: expedition.wheel(delta_y)
	elif state.cam_mode == "flight": flight.wheel(delta_y)
	elif state.cam_mode == "orbit":
		var before := cam.radius
		cam.zoom_orbit(delta_y)
		# The Solar System and the Galaxy meet at the Sun (GalaxyScene.JOIN_KPC): zooming past
		# either scene's limit there carries on in the other, looking the same way.
		if galaxy.active:
			if delta_y < 0.0 and galaxy.at_join(before):
				join_solar()
				return
			galaxy.clamp_radius()
		elif delta_y > 0.0 and _at_galaxy_join(before):
			join_galaxy()
			return
		update_orbit_cam()
	elif state.cam_mode == "surface" and showcase.traverse() != null and showcase.traverse().driving: showcase.traverse().wheel(delta_y)
	elif state.cam_mode == "surface": observer.zoom(1.0 + delta_y * 0.0012)
	else: cam.free_speed = maxf(0.5, cam.free_speed * (1.0 - delta_y * 0.001))

func _key(e: InputEventKey) -> void:
	var code := e.physical_keycode if e.physical_keycode != 0 else e.keycode
	if not e.pressed:
		keys[code] = false
		return
	keys[code] = true
	if e.echo: return
	# The orrery's keys would move a stage nobody is looking at.
	if expedition.active and controls.matches("foot_jump", e) and expedition.leaps(): return
	if expedition.active and not (controls.matches("pause", e) or controls.matches("hide_hud", e)): return
	# Flight takes the keys it needs first; everything it does not claim falls
	# through to the orrery's own bindings.
	if state.cam_mode == "flight":
		for action in ["dock_command", "stage", "warp_down", "warp_up", "throttle_cut", "throttle_full",
			"throttle_up", "throttle_down", "gear", "flight_camera", "flight_follow", "rover", "helicopter"]:
			if controls.matches(action, e) and flight.key_action(action):
				get_viewport().set_input_as_handled()
				sync_warp_label()
				return
	# The vehicles at a pin take theirs next.
	if state.cam_mode == "surface" and showcase.visit != null:
		for action in SurfaceTraverse.KEYS:
			if controls.matches(action, e) and showcase.vehicle_key(action):
				get_viewport().set_input_as_handled()
				return
	if controls.matches("reset_view", e):
		# The galactic scene has no orrery preset (state.preset is null there): its own framing.
		if galaxy.active: galaxy.frame("whole")
		else:
			cam.target.set_v(0, 0, 0); cam.offset.set_v(0, 0, 0); jump_cam_radius(float(state.preset.camRadius))
			cam.theta = PI / 2.0 - 0.35; cam.phi = PI / 2.0
		if state.cam_mode == "orbit": update_orbit_cam()
	if controls.matches("pause", e):
		state.paused = not state.paused
		get_viewport().set_input_as_handled()
	# The Observatory's camera is the site's; leaving the ground would leave the mode half-switched.
	if controls.matches("free_view", e) and not observatory.active: set_cam_mode("free" if state.cam_mode == "orbit" else "orbit")
	if controls.matches("surface_view", e) and not observatory.active: set_cam_mode("orbit" if state.cam_mode == "surface" else "surface")
	if controls.matches("hide_hud", e): set_hud_hidden(not state.hud_hidden)
	for i in range(Spectrum.BANDS.size()):
		if controls.matches("band_%d" % (i + 1), e): set_band(i)
	if controls.matches("delete_body", e) and state.focus_id != null: remove_body(state.focus_id)

func set_cam_mode(mode: String) -> void:
	if mode == "surface" and get_home() == null: mode = "orbit"   # nowhere to stand
	if mode == "flight" and not (flight and flight.active): mode = "orbit"
	# Leaving flight hands the camera back to the orrery, which needs its own
	# near plane and field of view restored — the flight pass drives both.
	if state.cam_mode == "flight" and mode != "flight":
		cam_fov = 50.0; cam_near = 0.01
		apply_sky_boost_all(Vector3.ZERO)
	if mode == "free" and state.cam_mode != "free":
		# seed yaw/pitch from current look direction
		cam.seed_free()
	var was_surface := state.cam_mode == "surface"
	state.cam_mode = mode
	if mode == "surface":
		cam_near = 0.002
		# At system speeds the planet spins tens of times a second and the sky is a
		# blur, so entering the surface view drops to a pace where a day is watchable.
		if not was_surface and not observatory.active and showcase.visit == null: apply_regime("day")
		aim_at_brightest_sun()
	elif was_surface:
		cam_near = 0.01
		cam_fov = 50.0
	hud.set_active("camOrbit", mode == "orbit")
	hud.set_active("camFree", mode == "free")
	hud.set_active("camSurface", mode == "surface")
	hud.set_shown("skyRow", mode == "surface")

# Turn the observer to face whichever sun is currently brightest overhead.
func aim_at_brightest_sun() -> void:
	var home := get_home()
	if home == null or state.suns.is_empty(): return
	_observe(home)
	var up: Vector3 = observer.up
	var north: Vector3 = observer.north
	var east := up.cross(north)
	# prefer a sun that is actually above the horizon
	var best = null
	var best_score := -INF
	for s: VisualCtx.Sun in state.suns:
		var d: Vector3 = (s.pos_abs as DVec3).sub(observer.eye).to_v3().normalized()
		var elev := d.dot(up)
		var score: float = s.intensity * (elev + 0.2) if elev > -0.05 else -1.0 + s.intensity * 1e-3
		if score > best_score:
			best_score = score
			best = d
	if best == null: return
	observer.azimuth = atan2(best.dot(east), best.dot(north))
	# If every sun is down, look at the horizon rather than at our own feet.
	var sun_elev := asin(clampf(best.dot(up), -1.0, 1.0))
	observer.elevation = 0.12 if sun_elev < 0.05 else clampf(sun_elev, 0.05, 1.1)

# PRESET LOADING
## A scenario file with warnings asks first; `force` is its Load anyway.
func load_preset(key: String, force := false) -> bool:
	if GalaxyScene.has_preset(key):
		cam.roll = 0.0
		return enter_galaxy(key)
	if not Presets.PRESETS.has(key): return false
	var p: Dictionary = Presets.PRESETS[key]
	if not p.get("errors", []).is_empty():
		hud.show_scenario_notice("%s no longer reads, so it was not loaded:\n%s" % [p.name, "\n".join(p.errors)],
			[["Remove", func(): request_remove_scenario(key)], ["Close", hud.hide_scenario_notice]])
		return false
	var warnings: Array = p.get("warnings", [])
	if not warnings.is_empty() and not force:
		hud.show_scenario_notice("⚠ %s\n%s" % [p.name, "\n".join(warnings)],
			[["Load anyway", func(): load_preset(key, true)], ["Cancel", hud.hide_scenario_notice]])
		return false
	hud.hide_scenario_notice()
	cam.roll = 0.0
	if not warnings.is_empty():
		_load_sliced(key, p)
		return true
	return load_preset_spec(key, p)

## A scenario that is not in the list (the title reel's), under its own key.
func load_preset_spec(key: String, p: Dictionary) -> bool:
	var specs = _preset_specs(key, p)
	if specs == null: return false
	_preset_begin(key, p)
	for spec in specs: spawn_body(spec)
	_preset_finish(p)
	return true

# A scenario's bodies, checked before anything on the stage changes; null if refused.
func _preset_specs(key: String, p: Dictionary) -> Variant:
	var sky_error := SkyModel.request_error(p.get("sky", {}))
	if not sky_error.is_empty():
		_reject_body_input("Preset %s: %s" % [key, sky_error])
		return null
	var built
	if _cmd.has("seed"):
		var rng := GiantVisual.Mulberry.new(int(_cmd.seed))
		Presets.rand_override = rng.next
		built = p.build.call()
		Presets.rand_override = Callable()
	else:
		built = p.build.call()
	if not built is Array:
		_reject_body_input("Preset bodies must be an array.")
		return null
	var specs: Array = []
	for source in built:
		if not source is Dictionary:
			_reject_body_input("Preset body must be a specification.")
			return null
		var spec := _normalized_body_spec(source)
		# A preset's `climate` block is what it states about its home world.
		if spec.type == "world" and spec.get("home") == true and p.get("climate"):
			var unknown := ClimateInputs.unknown_key(p.climate)
			if not unknown.is_empty():
				_reject_body_input("Preset %s: climate has no input %s." % [key, unknown])
				return null
			spec.merge(p.climate)
		var reason := Structure.input_error(spec)
		if not reason.is_empty():
			_reject_body_input("Preset %s: %s" % [key, reason])
			return null
		specs.append(spec)
	return specs

func _preset_begin(key: String, p: Dictionary) -> void:
	_cancel_scenario_load()
	Mission.invalidate_transfers()
	_invalidate_hangar_cache()
	# The Observatory is the solar preset on a date: another scenario ends the mode, so its
	# clock and observer never outlive the bodies they read.
	if observatory.active or showcase.active: set_app_mode("sandbox")
	if galaxy.active: leave_galaxy()
	clear_bodies()          # bodies, painted swarms and any flash still burning

	state.preset = p
	state.preset_key = key
	# The preset SEEDS the live sky spec; the settings panel owns it from here.
	set_sky(preset_sky(p.get("sky", {})))
	state.scene_scale = float(p.sceneScale)
	state.body_scale = float(p.get("bodyScale", 1.0))
	state.true_scale = bool(p.get("trueScale", false))
	hud.set_active("[data-view=scale]", state.true_scale)
	hud.set_button_text("[data-view=scale]", "Sizes: Real" if state.true_scale else "Sizes: Boosted")
	state.time_scale = float(p.get("timeScale", 2.0))
	state.max_step = float(p.get("maxStep", 5e-3))
	state.gw_boost = float(p.get("gwBoost", 0.0))
	state.disc_intensity = float(p.get("discIntensity", 0.9))
	hud.set_slider("disc", state.disc_intensity, U.fixed(state.disc_intensity, 2))
	# The drift readout's reference belongs to THIS scenario's initial conditions.
	state.energy0 = null
	sync_sim_controls()
	set_spawn_at_rest(bool(p.get("spawnAtRest", false)))
	state.lensing = bool(p.get("lensing", false))
	state.show_lens = state.lensing
	hud.set_active("[data-view=lens]", state.show_lens)
	hud.set_button_text("[data-view=lens]", "Lens ON" if state.show_lens else "Lens OFF")
	# Sim Speed and pause are user settings and carry over; timeScale is per scenario.
	state.consumed = 0
	state.focus_id = null; state.follow_id = null
	state.sim_years = 0.0
	state.epoch_jd = float(p.get("epochJD", NAN))
	state.home_id = null
	state.suns.clear()

	_climate_frame = 0
	_climates_deferred = true

func _preset_finish(p: Dictionary) -> void:
	_climates_deferred = false

	# Anything the scenario paints on: rings, belts, ejecta. Applied after the
	# bodies exist, since each decoration is pinned to one of them by name.
	for spec in p.get("paint", []): apply_paint_spec(spec)

	for b in state.bodies: _sync_climate(b)
	update_suns()
	_preset_clean = true

	# Camera reset. In a hierarchical system the total barycentre is nowhere near
	# the stars, so presets with a home world start the camera following it.
	cam.target.set_v(0, 0, 0); cam.offset.set_v(0, 0, 0); jump_cam_radius(float(p.camRadius))
	cam.theta = PI / 2.0 - 0.35; cam.phi = PI / 2.0
	set_cam_mode("orbit")
	if p.get("focus"):
		var f := state.body_named(String(p.focus))
		if f:
			set_follow(f)
			jump_cam_radius(float(p.camRadius))
	update_orbit_cam()
	# the spacetime slab is noise in a multi-star system; restore it elsewhere
	toggle_mesh(p.get("mesh") != false)

	# sync the time-scale slider to the preset's own pace
	hud.set_slider("timescale", U.log10(state.time_scale),
		("%s d/s" % U.fixed(state.time_scale * 365.25, 1)) if state.time_scale < 1.0 else ("%s yr/s" % U.fixed(state.time_scale, 1)))
	var home := get_home()
	if home: hud.set_slider("daylen", home.day_length * 365.25, "%s d" % U.fixed(home.day_length * 365.25, 1))

	# UI
	hud.set_text("presetName", String(p.name))
	hud.set_text("blurb", String(p.get("blurb", "")))
	hud.set_shown("massRow", p.get("massSlider") == true)
	hud.set_shown("discRow", state.lensing)
	hud.set_shown("tempRow", state.lensing)
	hud.set_shown("bhPanel", not get_holes().is_empty())
	hud.set_shown("starPanel", not get_stars().is_empty())
	hud.set_shown("camSurface", bool(p.get("surface", false)))
	# The button names the world you would be standing on.
	var hw := get_home()
	hud.set_button_text("camSurface", ("On %s" % hw.name) if hw else "Stand on it")
	spacetime_mesh.node.visible = state.show_mesh
	render_preset_groups()
	refresh_ui()

# A scenario file loaded anyway: its bodies spawn over several frames, under a deadline,
# with the clock held; past the deadline the previous scenario comes back.
var slice_ms := 30               # a check sets 0 to yield after every body
var slice_deadline_ms := 15000   # a check shortens it to reach the failure path
var _slice_generation := 0
var _loading := false
# After a load anyway, frames slower than 1 s; two of them pause the clock. −1: not watching.
var _watch_slow := -1
var _watch_until := 0

## Whatever takes the stage next owns it: a load still spawning stops at its next frame,
## and the slow-frame watch ends with the scenario that started it.
func _cancel_scenario_load() -> void:
	_slice_generation += 1
	_loading = false
	_climates_deferred = false
	_watch_slow = -1

func _load_sliced(key: String, p: Dictionary) -> void:
	var specs = _preset_specs(key, p)
	if specs == null: return
	var previous := state.preset_key
	_preset_begin(key, p)
	var generation := _slice_generation
	_loading = true
	var started := Time.get_ticks_msec()
	var slice := started
	for i in specs.size():
		spawn_body(specs[i])
		var now := Time.get_ticks_msec()
		if now - started > slice_deadline_ms:
			_loading = false
			var back: String = previous if Presets.PRESETS.has(previous) and Presets.PRESETS[previous].get("warnings", []).is_empty() \
				and Presets.PRESETS[previous].get("errors", []).is_empty() else "blank"
			if not (Presets.PRESETS.has(back) and load_preset_spec(back, Presets.PRESETS[back])): reset_stage()
			hud.show_scenario_notice("Loading %s failed: %d of %d bodies took longer than %s s, so it was stopped." % [
				p.name, i + 1, specs.size(), slice_deadline_ms / 1000.0], [["Close", hud.hide_scenario_notice]])
			return
		if now - slice >= slice_ms:
			hud.show_scenario_notice("Loading %s: %d of %d bodies…" % [p.name, i + 1, specs.size()])
			await get_tree().process_frame
			if generation != _slice_generation: return
			slice = Time.get_ticks_msec()
	_loading = false
	_preset_finish(p)
	hud.hide_scenario_notice()
	_watch_slow = 0
	_watch_until = Time.get_ticks_msec() + 3000

func _watch_frame(real_dt: float) -> void:
	if _watch_slow < 0: return
	if state.preset == null:
		_watch_slow = -1
		return
	if real_dt > 1.0: _watch_slow += 1
	if _watch_slow >= 2:
		_watch_slow = -1
		state.paused = true
		hud.show_scenario_notice("%s runs under 1 FPS here, so the simulation is paused. The scene stays loaded." % state.preset.name,
			[["Unload", func(): if not load_preset("blank"): reset_stage()], ["Close", hud.hide_scenario_notice]])
	elif Time.get_ticks_msec() > _watch_until:
		_watch_slow = -1

# UPLOADED SCENARIOS (sim/scenario_store.gd)
func _load_custom_scenarios() -> void:
	if String(_cmd.get("settings", "")) == "default":
		ScenarioStore.dir = OS.get_temp_dir().path_join("astrarium-scenarios-%d" % OS.get_process_id())
	var stored := ScenarioStore.load_all()
	for key in stored: Presets.PRESETS[key] = stored[key]
	_refresh_custom_group()

func _refresh_custom_group() -> void:
	var keys := Presets.PRESETS.keys().filter(func(k): return Presets.PRESETS[k].get("group") == ScenarioStore.GROUP)
	keys.sort_custom(func(a, b): return String(Presets.PRESETS[a].name).naturalnocasecmp_to(Presets.PRESETS[b].name) < 0)
	PRESET_GROUPS = PRESET_GROUPS.filter(func(g): return g.id != ScenarioStore.GROUP)
	PRESET_GROUPS.append({"id": ScenarioStore.GROUP, "label": "Custom scenarios", "keys": keys})

## Copies a scenario file into Custom and loads it; a file with errors is not copied.
func upload_scenario(path: String) -> bool:
	var r := ScenarioStore.add(path)
	if not r.ok:
		hud.show_scenario_notice("%s was not loaded:\n%s" % [path.get_file(), "\n".join(r.errors)], [["Close", hud.hide_scenario_notice]])
		return false
	Presets.PRESETS[r.key] = r.preset
	_refresh_custom_group()
	hud.open_preset_group(ScenarioStore.GROUP)
	render_preset_groups()
	return load_preset(r.key)

func request_remove_scenario(key: String) -> void:
	hud.show_scenario_notice("Remove %s from Custom scenarios? Its copy is deleted; the file you uploaded is not touched." % Presets.PRESETS[key].name,
		[["Remove", func(): remove_scenario(key)], ["Cancel", hud.hide_scenario_notice]])

func remove_scenario(key: String) -> void:
	if not key.begins_with(ScenarioStore.PREFIX) or not Presets.PRESETS.has(key): return
	ScenarioStore.remove(key)
	Presets.PRESETS.erase(key)
	_refresh_custom_group()
	hud.hide_scenario_notice()
	render_preset_groups()

# PAINTING: parameters come from the body (Roche limit for rings, resonances for
# belt gaps).
func apply_paint_spec(spec: Dictionary):
	var b: Body = state.body_named(String(spec.body)) if spec.get("body") else null
	if spec.get("body") and b == null: return null
	var common := {"bodyId": b.id if b else null, "sceneScale": state.scene_scale}
	# What it was made from, with its random parts drawn, so a save can make it again.
	spec = spec.duplicate(true)
	if spec.kind == "cloud" and spec.get("seed") == null: spec.seed = randf() * 100.0
	# A swarm's mean motion is set once from the mass it was made about; a reload keeps it.
	if spec.kind != "cloud" and spec.get("centralMass") == null: spec.centralMass = b.mass if b else 1.0
	var item = _paint_item(spec, b, common)
	if item != null: item.set_meta("save_spec", spec)
	return item

func _paint_item(spec: Dictionary, b: Body, common: Dictionary):
	if spec.kind == "cloud":
		return painter.add("cloud", U.merged(common, {
			"radius": U.nz(spec.get("radius"), 10.0), "lobes": U.nz(spec.get("lobes"), 1),
			"color": U.nz(spec.get("color"), 0xffcf9a), "density": U.nz(spec.get("density"), 0.7),
			"expandAUperYr": U.nz(spec.get("expand"), 0.0), "seed": U.nz(spec.get("seed"), randf() * 100.0),
			"label": U.nz(spec.get("label"), "ejecta"),
		}))
	var is_belt: bool = spec.kind == "belt"
	return painter.add("belt" if is_belt else "ring", U.merged(common, {
		"centralMass": float(U.nz(spec.get("centralMass"), b.mass if b else 1.0)),
		"inner": spec.get("inner"), "outer": spec.get("outer"),
		"count": U.nz(spec.get("count"), 11000 if is_belt else 26000),
		"ecc": U.nz(spec.get("ecc"), 0.14 if is_belt else 0.0025),
		"incl": U.nz(spec.get("incl"), 0.16 if is_belt else 0.001),
		"color": U.nz(spec.get("color"), 0xcdbb99),
		"sizePx": U.nz(spec.get("sizePx"), 2.4 if is_belt else 2.0),
		"tilt": U.nz(spec.get("tilt"), 0.0),
		"perturberA": spec.get("perturber"),
		"surfaceDensity": U.nz(spec.get("surfaceDensity"), -1.5),
		"label": U.nz(spec.get("label"), spec.kind),
	}))

# The "Ring" button. What it mostly does is REFUSE, when the body it was aimed
# at cannot have one — and saying why is the point of the button.
func paint_ring_on(b: Body) -> void:
	if b == null: return toast("Focus a body first (click it, or pick it from Bodies)")
	if b.type == "bh":
		return toast("A black hole has no surface for a ring to sit above — what it gets instead is an accretion disc, which the lensing pass already draws.", 6000)
	var span: Dictionary = Painter.ring_span(b.mass, b.radius if b.radius else 1e-6, "ice")
	if not span.get("outer"):
		return toast("%s is too diffuse for a ring: its Roche limit falls inside its own surface, so any orbiting debris is outside the tidal zone and would simply accrete into a moon." % b.name, 7000)
	apply_paint_spec({"kind": "ring", "body": b.name, "inner": span.inner, "outer": span.outer,
		"tilt": (randf() - 0.5) * 0.5, "color": 0xffd8b4 if b.type == "star" else 0xcdbb99})
	toast("Ring around %s: %s–%s km, i.e. from just above the surface out to the Roche limit at %s body radii. Outside that, this material would clump into a moon instead." % [
		b.name, U.fixed(span.inner / Physics.AU_PER_KM, 0), U.fixed(span.outer / Physics.AU_PER_KM, 0),
		U.fixed(span.roche / (b.radius if b.radius else 1.0), 2)], 8000)

func paint_belt_on(b: Body) -> void:
	if b == null: return toast("Focus a body first (click it, or pick it from Bodies)")
	# The belt goes around whatever this body orbits, not around the body — a
	# belt is a heliocentric structure. If the focus IS the dominant mass, use it.
	var central := _dominant()
	var host := b if b == central else central
	if host == null: return
	var r_host := maxf(host.radius, host.rs)
	# Place it where the solar system's is, in units of the host's own scale:
	# 2.1–3.3 AU about 1 M☉ scales as √M for a fixed orbital period.
	var k := sqrt(maxf(host.mass, 1e-6))
	var inner := maxf(2.1 * k, r_host * 4.0)
	var outer := maxf(3.4 * k, r_host * 7.0)
	# The nearest more massive body outside the belt is what clears the gaps.
	var perturber = null
	var best := INF
	for o in state.bodies:
		if o == host or o.mass < host.mass * 1e-5: continue
		var a: float = o.pos.distance_to(host.pos)
		if a > outer and a < best:
			best = a
			perturber = a
	apply_paint_spec({"kind": "belt", "body": host.name, "inner": inner, "outer": outer,
		"perturber": perturber, "color": 0x9a8d7c, "surfaceDensity": -1.0})
	if perturber != null:
		toast("Belt from %s to %s AU, with Kirkwood gaps cleared at the 3:1, 5:2, 7:3 and 2:1 resonances with the body at %s AU." % [U.fixed(inner, 2), U.fixed(outer, 2), U.fixed(perturber, 2)], 8000)
	else:
		toast("Belt from %s to %s AU. No body outside it to clear resonance gaps, so it is smooth — which is what the asteroid belt would look like without Jupiter." % [U.fixed(inner, 2), U.fixed(outer, 2)], 8000)

func paint_cloud_on(b: Body) -> void:
	if b == null: return toast("Focus a body first (click it, or pick it from Bodies)")
	var r := maxf((b.radius if b.radius else 0.01) * 12.0, 0.6 / state.scene_scale)
	apply_paint_spec({"kind": "cloud", "body": b.name, "radius": r, "lobes": 2, "density": 0.7,
		# 650 km/s, the measured expansion of Eta Carinae's Homunculus, in AU/yr.
		"expand": 0.137,
		"color": 0xbcd6ff if float(U.nz(b.teff, 0.0)) > 9000.0 else 0xffcf9a})
	toast("Ejecta shell around %s, expanding at 650 km/s — the measured speed of η Carinae's Homunculus. It limb-brightens into a rim because it is optically thin and hollow." % b.name, 7000)

# UI — everything the Hud shows is pushed from here; everything it does comes
# back as a signal (see _bind_hud).
func render_preset_groups() -> void:
	hud.render_preset_groups(PRESET_GROUPS, U.merged(Presets.PRESETS, GalModels.PRESETS), state.preset_key)

func refresh_ui() -> void:
	if hud == null: return
	var rows := []
	for b in state.bodies: rows.append({"id": b.id, "name": b.name})
	hud.render_body_list(rows, state.focus_id)
	hud.set_text("count", "(%d)" % state.bodies.size())
	hud.set_text("bc", str(state.bodies.size()))
	hud.set_text("cc", str(state.consumed))
	var holes := get_holes()
	var rs: float = holes[0].rs if not holes.is_empty() else 0.0
	hud.set_text("rs", fmt_radius_au(rs))
	hud.set_text("isco", fmt_radius_au(3.0 * rs))
	_sync_climate_panel()
	# focus panel
	var fb := state.body_by_id(state.focus_id)
	if fb:
		hud.set_shown("focusPanel", true)
		_sync_showcase_open()
		hud.set_text("focusName", "%s · %s M☉" % [fb.name, U.expo(fb.mass, 2) if fb.mass < 0.01 else U.fixed(fb.mass, 2)])
	else:
		hud.set_shown("focusPanel", false)

static func fmt_radius_au(radius: float) -> String:
	return U.expo(radius, 2) if radius > 0.0 and radius < 0.001 else U.fixed(radius, 3)

static func fmt_years(y: float) -> String:
	if y < 1.0: return "%s d" % U.fixed(y * 365.25, 1)
	if y < 1000.0: return "%s yr" % U.fixed(y, 2)
	return "%s kyr" % U.fixed(y / 1000.0, 2)

func update_hud(dt: float) -> void:
	hud_acc += dt
	if hud_acc < 0.1: return
	hud_acc = 0.0
	# The date alone: a full UTC · TDB readout would widen the column it heads.
	hud.set_text("simClock", fmt_years(state.sim_years) if is_nan(state.epoch_jd) \
		else TimeScales.readout(state.epoch_jd, state.sim_years).get_slice(" ", 0))

	if foundry != null and not at_start and not state.hud_hidden: foundry.tick()
	# Keep the open editor and diagram synchronized after physical events and edits.
	if xsec_open and not state.hud_hidden and not hud.is_collapsed("xsecPanel"):
		var fb := state.body_by_id(state.focus_id)
		if fb:
			show_cross_section(fb)
			if live_editor: live_editor.sync(fb)
		else:
			set_panel_open("xsecPanel", false)

	# --- star readout: what each sun actually is, and how bright it is here
	if not state.suns.is_empty():
		var rows := []
		for s: VisualCtx.Sun in state.suns:
			var b: Body = s.body
			rows.append({"name": b.name, "cls": U.nz(b.spectral, ""), "mass": b.mass, "teff": float(U.nz(b.teff, 0.0)),
				"dist_au": s.dist_au, "intensity": s.intensity, "color": s.color,
				"flaring": b.activity != null and b.activity.flux > 1.05})
		hud.render_sun_list(rows)

	update_sim_stats()

	var world := climate_world()
	if world == null or hud.is_collapsed("climatePanel"): return
	var cl: Climate = world.climate
	hud.update_climate({
		"world": world.name,
		"label": cl.era.label, "cls": cl.era.cls, "desc": cl.era.desc,
		# The humidity rule needs water; a dry world's deck is the one its preset states.
		"celsius": cl.celsius, "S": cl.S, "ice": cl.ice,
		"clouds": cl.clouds if cl.wet else float(U.nz(world.spec.get("cloudCover"), 0.0)),
		"tauYears": cl.tau_years, "Tmin": cl.extremes.Tmin, "Tmax": cl.extremes.Tmax,
		"history": cl.history, "hz": cl.habitable_zone(), "ocean": cl.ocean, "steam": cl.steam, "lost": cl.lost, "escape": cl.escape_flux,
		"air": cl.air.p_dry + cl.steam * cl.steam_bar, "wet": cl.wet, "depth": cl.ocean_depth, "salinity": cl.salinity,
		"iceEdge": cl.ice_edge, "snowball": cl.snowball,
	})

func toast(msg: String, ms: int = 2200) -> void:
	if hud: hud.toast(msg, ms)

func set_panel_open(id: String, open: bool) -> void:
	hud.set_panel_open(id, open)

func set_hud_hidden(hidden: bool) -> void:
	state.hud_hidden = hidden
	hud.set_hud_hidden(hidden)
	if hidden: toast("HUD hidden — press H to restore")

# APP MODE — the mode is a filter, not a separate application: the physics,
# the scene and the bodies are the same either way, and switching costs nothing.
func set_app_mode(mode: String, opts: Dictionary = {}) -> void:
	if voyager_replay != null: close_hangar()
	if mode != "explore": close_explore_map()
	var was: String = state.app_mode
	state.app_mode = mode
	hud.set_app_mode(mode)
	_sync_showcase_open()
	if mode != "learn" and lessons: lessons.close()
	if events.active: events.leave()
	if mode != "expedition" and expedition.active:
		# Looking elsewhere is not leaving: she, her craft and the clock wait as they are.
		expedition.set_aside()
		expedition.close()
	if mode != "observatory" and observatory.active:
		observatory.leave()
		if state.cam_mode == "surface": set_cam_mode("orbit")
	if mode != "showcase" and showcase.active: showcase.leave()
	# Flight, the Observatory and the showcase need the orrery's Solar System.
	if mode in ["flight", "observatory", "showcase", "explore", "events", "expedition"] and galaxy.active: leave_galaxy()
	if mode == "observatory":
		close_model_viewer()
		if flight.active: end_flight()
		set_panel_open("scenarioPanel", false)
		var ob := _observatory_cli()
		ob.picker = not opts.get("direct", false) or _cmd.get("picker", "0") == "1"
		observatory.enter(ob)
	elif mode == "events":
		close_model_viewer()
		if flight.active: end_flight()
		for id in ["scenarioPanel", "controlPanel", "xsecPanel"]: set_panel_open(id, false)
		xsec_open = false
		events.enter(_events_cli() if opts.get("direct", false) else {})
	elif mode == "expedition":
		close_model_viewer()
		if flight.active: end_flight()
		for id in ["scenarioPanel", "controlPanel", "xsecPanel"]: set_panel_open(id, false)
		xsec_open = false
		if not opts.has("saved") and not expedition.held.is_empty():
			restore_save("expedition", expedition.held)
			return
		if state.preset_key != "solar" and not opts.has("saved"): load_preset("solar")
		expedition.enter(opts.get("saved", {}))
	elif mode == "showcase":
		close_model_viewer()
		if flight.active: end_flight()
		var world: Body = opts.world if opts.get("world") is Body else showcase.pick_world(String(opts.get("body", _cmd.get("body", ""))))
		if world == null:
			toast("A showcase needs a rocky world, and this scenario has none.", 3500)
			set_app_mode("sandbox")
			return
		set_panel_open("scenarioPanel", false)
		set_panel_open("xsecPanel", false)
		xsec_open = false
		set_panel_open("controlPanel", true)
		if not showcase.active: showcase.came_from = was
		hud.set_button_text("scLeave", "Back to the map" if showcase.came_from == "explore" else "Leave showcase")
		showcase.enter(world)
	elif mode == "sandbox":
		close_model_viewer()
		if flight.active: end_flight()
		set_panel_open("scenarioPanel", true)
	elif mode == "explore":
		close_model_viewer()
		if flight.active: end_flight()
		set_panel_open("xsecPanel", false)
		xsec_open = false
		if state.preset == null or state.bodies.filter(func(b): return ExploreMap.explorable(b)).is_empty(): load_preset("solar")
		open_explore_map()
	elif mode == "learn":
		# The course replaces the scenario list rather than joining it.
		close_model_viewer()
		if flight.active: end_flight()
		set_panel_open("scenarioPanel", false)
		set_panel_open("coursePanel", true)
		# Settings is the tallest thing in the column and a beginner needs it
		# least of anyone, so it starts folded — its tab is right there.
		if not learn_entered:
			set_panel_open("settingsPanel", false)
			learn_entered = true
		if not opts.get("quiet", false) and not lessons.active: lessons.resume()
	elif opts.get("quiet", false):
		set_panel_open("scenarioPanel", false)
	else:
		set_panel_open("scenarioPanel", false)
		# Spaceflight starts on Earth's pad, so the scenario must contain an Earth.
		if state.body_named("Earth") == null: load_preset("solar")
		if opts.get("direct", false): launch_craft(last_craft)
		else: open_hangar()
	hud.layout_left_column()

## `direct`: straight onto the pad with last_craft, past the hangar (command-line runs).
func _start(m: String, direct := false) -> void:
	# The title's terrace is the Expedition's own: the camera walks on from it.
	var held := m == "expedition" and expedition.on_title()
	if at_start and title_reel.running:
		title_reel.stop(held)
		if not held: reset_stage()
	if at_start and state.preset == null and not galaxy.active:
		load_preset("solar" if m in ["flight", "observatory", "explore", "events", "expedition"] else "sandbox")
	at_start = false
	hud.dismiss_start()
	hud.set_hud_hidden(false)
	set_app_mode(m, {"direct": direct})
	# The console carries flight's controls; the orrery's column stays folded.
	if m == "flight": set_panel_open("controlPanel", false)

func quit_to_start() -> void:
	if events.active: events.leave()
	expedition.close()
	expedition.held = {}
	if observatory.active: observatory.leave()
	if showcase.active: showcase.leave()
	close_explore_map()
	if saves_open(): saves_ui.close()
	close_map()
	close_hangar()
	hud.set_settings_open(false)
	reset_stage()
	at_start = true
	hud.set_hud_hidden(true)
	hud.show_start()
	title_reel.begin()

## Back to an empty universe with the default camera and sky.
func reset_stage() -> void:
	_cancel_scenario_load()
	Mission.invalidate_transfers()
	_invalidate_hangar_cache()
	close_hangar()
	expedition.close()
	if showcase.active: showcase.leave()
	if galaxy.active: leave_galaxy()
	close_map()
	if flight.active: end_flight()
	close_model_viewer()
	if lessons: lessons.close()
	clear_bodies()
	state.preset = null
	state.preset_key = ""
	state.home_id = null
	state.focus_id = null
	state.follow_id = null
	state.suns.clear()
	state.show_lens = false
	state.show_mesh = false
	spacetime_mesh.node.visible = false
	set_cam_mode("orbit")
	cam_fov = 50.0
	cam.target.set_v(0, 0, 0)
	cam.offset.set_v(0, 0, 0)
	jump_cam_radius(24.0)
	update_orbit_cam()
	set_sky(SimState.new().sky)
	pipe.set_mode(RenderPipeline.Mode.ORRERY)

# PLANETARY EXPLORATION: the world picker (ui/explore_map.gd), then the showcase on the
# world chosen, which comes back to the picker when left.
func open_explore_map() -> void:
	close_map()
	close_hangar()
	for id in MODEL_WORLD: set_panel_open(id, false)
	hud.set_model_open(true)
	set_cam_mode("orbit")
	explore_map.open(state, str(state.preset.name) if state.preset is Dictionary else "")
	explore_map.back_b.text = "Back" if expedition.held.is_empty() else "Back to the expedition"
	if not expedition.held.is_empty(): toast("Looking only. She waits %s." % expedition.standing(), 4000)
	# The scenario's clock is a time-lapse (the Solar System's is 6 yr/s); the map keeps its own.
	var rate := explore_map.calm_rate()
	if rate > 0.0: set_time_scale(rate)
	pipe.set_map_open(true)

## Back to the title, or to the expedition that waits while the player looks round.
func leave_explore_map() -> void:
	if expedition.held.is_empty(): quit_to_start()
	else: set_app_mode("expedition")

func close_explore_map() -> void:
	if explore_map == null or not explore_map.visible: return
	explore_map.close()
	pipe.set_map_open(false)
	hud.set_model_open(false)

## `b` in full focus, its way onto the surface one click away; leaving comes back here.
func enter_world(b: Body) -> void:
	if b == null or not ExploreMap.explorable(b): return
	state.app_mode = "explore"
	set_app_mode("showcase", {"world": b})
	set_panel_open("controlPanel", true)
	hud.layout_left_column()

# SAVED GAMES (sim/save_game.gd holds what a save is, sim/save_store.gd the slots).
func saves_open() -> bool:
	return saves_ui != null and saves_ui.visible

## Settings › Saves: save this game, or list the saves of a kind to load one.
func _on_saves_action(action: String, kind: String) -> void:
	if action == "save": open_save_browser(SaveGame.kind_now(self), "save")
	else: open_save_browser(kind, "load")

## The slots of `kind`: to load from (`mode` "load"), or to save the scene into, as it is now.
func open_save_browser(kind: String, mode: String) -> void:
	if mode == "save":
		var cap := SaveGame.capture(self, kind)
		if not cap.ok:
			toast(str(cap.error), 5000)
			_after_save = Callable()
			return
		var then := _after_save
		saves_ui.open(kind, "save", {"name": cap.name, "summary": cap.summary})
		_pending_capture = cap
		_after_save = then
	else:
		# Anything in play asks before it is replaced, a lesson or the Observatory included.
		saves_ui.open(kind, "load", {}, not at_start)

func save_game(kind: String, slot: int, name: String) -> void:
	var cap := _pending_capture
	if cap.is_empty():
		cap = SaveGame.capture(self, kind)
		if not cap.ok:
			saves_ui.show_error(str(cap.error))
			return
	var r := SaveStore.write(kind, slot, name, str(cap.summary), cap.state)
	if not r.ok:
		saves_ui.show_error("Could not save: %s" % r.error)
		return
	var then := _after_save
	_after_save = Callable()
	saves_ui.close()
	toast("Saved “%s” in slot %d" % [name.strip_edges(), slot + 1])
	if then.is_valid(): then.call()

## Read, check and load a slot. Nothing on the stage changes unless the whole save is good.
func load_game(kind: String, slot: int) -> void:
	var r := SaveStore.read(kind, slot)
	if not r.ok:
		saves_ui.show_error("Could not load it: %s" % r.error)
		return
	var err := SaveGame.validate(kind, r.save.state)
	if err != "":
		saves_ui.show_error("Could not load it: %s" % err)
		return
	saves_ui.close()
	err = await restore_save(kind, r.save.state)
	toast(("Could not finish loading “%s”: %s" % [r.save.name, err]) if err != "" else ("Loaded “%s”" % r.save.name), 6000 if err != "" else 2200)

## Replace the stage with a saved game. Returns "" or why it was refused (nothing changed)
## or could not finish (the world is loaded, the flight is not).
func restore_save(kind: String, st: Dictionary) -> String:
	var err := SaveGame.validate(kind, st)
	if err != "": return err
	if not is_same(st, expedition.held): expedition.held = {}
	if at_start and title_reel.running: title_reel.stop()
	hud.set_settings_open(false)
	close_explore_map()
	close_hangar()
	reset_stage()
	at_start = false
	hud.dismiss_start()
	hud.set_hud_hidden(false)
	match kind:
		"sandbox": set_app_mode("sandbox")
		"spaceflight": set_app_mode("flight", {"quiet": true})
	SaveGame.restore_world(self, st.world)
	if kind == "spaceflight":
		set_panel_open("controlPanel", false)
		err = await SaveGame.restore_flight(self, st.flight)
		if err != "":
			# The world is loaded; a craft can still be chosen to fly in it.
			open_hangar()
			return err
		set_panel_open("flightPanel", false)
		set_cam_mode("flight")
		hud.set_shown("flightRow", true)
		sync_warp_label()
	elif kind == "planetary":
		SaveGame.restore_explore(self, st.explore)
	elif kind == "expedition":
		set_app_mode("expedition", {"saved": st.expedition})
		# Its place loads in the background.
		while expedition.active and (expedition.loading or not expedition.here()): await get_tree().process_frame
	hud.layout_left_column()
	return ""

## Quit to the title, asking first whether to save a game that can be saved.
func request_quit_to_start() -> void:
	_leave_asking(quit_to_start, "Quit to the title?")

func request_quit_app() -> void:
	_leave_asking(func(): get_tree().quit(), "Quit Astrarium?")

func _leave_asking(leave: Callable, title: String) -> void:
	# A second close while the prompt, or the save it led to, is open waits for the player.
	if saves_open() and (saves_ui.view == "prompt" or _after_save.is_valid()): return
	var kind := SaveGame.kind_now(self)
	if kind == "" or SaveGame.why_not(self, kind) != "":
		leave.call()
		return
	var label: String = SaveStore.KINDS[kind]
	saves_ui.prompt(label, title, "Save this %s game before you leave? Whatever is not saved is lost." % label.to_lower(), [
		["Save first…", "Primary", func():
			_after_save = leave
			open_save_browser(kind, "save")],
		["Leave without saving", "Action", func():
			saves_ui.close()
			leave.call()],
		["Cancel", "Ghost", saves_ui.close],
	])

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST: request_quit_app()

## Settings › Saves: what this game is, and whether it can be saved now.
func _sync_saves_page() -> void:
	var kind := SaveGame.kind_now(self)
	var why := SaveGame.why_not(self, kind)
	var text := why
	if kind != "":
		var what := ""
		if kind == "spaceflight" and flight.active and flight.vessel != null: what = flight.vessel.vehicle.name
		elif kind == "planetary" and showcase.body != null: what = showcase.body.name
		elif kind == "expedition": what = expedition.standing()
		elif state.preset is Dictionary: what = str(state.preset.get("name", ""))
		text = "%s%s%s" % [SaveStore.KINDS[kind], (" · " + what) if what != "" else "", (". " + why) if why != "" else ""]
	hud.set_prose("savesNow", text)
	hud.get_el("savesSave").disabled = kind == "" or why != ""

# IMAGING BAND
func set_band(i: int) -> void:
	var band: Dictionary = pipe.set_band(i)
	state.band = pipe.postfx.band
	hud.set_band(state.band, band)
	# The sky composites itself per band (docs/physics/sky.md), not through the remap.
	SkyModel.apply_sky_band(pipe.sky_materials, state.band)
	# Before the next draw, which may be a capture before the next animate.
	for b in state.bodies: _gate_band(b)

## A star's glare is visible light only; a new or rebuilt visual starts visible.
func _gate_band(b: Body) -> void:
	if b.viz != null and b.viz.has_method("set_band_visible"):
		b.viz.set_band_visible(state.band == Spectrum.VISIBLE_BAND)

# SETTINGS PANEL — the cross-cutting knobs, as against the scenario's own.
## A preset's `sky` as the live spec: `env: "disc"` widens to a weight map.
func preset_sky(spec = {}) -> Dictionary:
	if spec == null: spec = {}
	var pairs: Array = SkyModel.sky_env_weights(spec.get("env", "disc"))
	var env := {}
	for pw in (pairs if not pairs.is_empty() else [["disc", 1.0]]): env[pw[0]] = float(pw[1])
	var out: Dictionary = spec.duplicate()
	out.env = env
	out.tilt = float(spec.get("tilt", 0.34))
	out.roll = float(spec.get("roll", 0.9))
	return out

func apply_sky() -> void:
	SkyModel.apply_sky_environment(pipe.sky_materials, state.sky)
	# A scene on the real galactic frame gets the real naked-eye stars, if built.
	var catalogue: bool = state.sky.get("galactic") == "j2000" and BrightStars.available()
	if catalogue and bright_stars == null:
		bright_stars = BrightStars.new()
		pipe.world_root.add_child(bright_stars.node)
	elif not catalogue and bright_stars != null:
		bright_stars.dispose()
		bright_stars = null
	SkyModel._set_all(pipe.sky_materials, "uFirstTier", BrightStars.catalogue_tiers() if catalogue else 0)

## Replace the live sky wholesale and put the controls where it says.
func set_sky(spec: Dictionary) -> void:
	state.sky = spec
	apply_sky()
	sync_sky_controls()

## One environment's weight, as edited by its slider. 0 removes it entirely.
func set_env_weight(name: String, w: float) -> void:
	var env: Dictionary = state.sky.env.duplicate()
	if w > 0.0: env[name] = w
	else: env.erase(name)
	state.sky = U.merged(state.sky, {"env": env})
	apply_sky()
	sync_sky_controls(true)

## Write the live spec back into the controls. Amplitude rows show the effective
## value (blend or override).
func sync_sky_controls(skip_inputs := false) -> void:
	var eff := U.merged(SkyModel.blend_environments(state.sky.get("env")), state.sky)
	hud.sync_sky_controls(state.sky, eff, skip_inputs)

## The window/dock icon, remembered across launches (ui/app_icon.gd).
func set_app_icon(key: String, persist := true) -> void:
	if not AppIcon.apply(key, persist):
		if AppIcon.last_error != "": toast(AppIcon.last_error, 6000)
		return
	for icon in AppIcon.ICONS:
		hud.set_active("[data-app-icon=%s]" % icon[0], icon[0] == key)

const FX_ROWS := [["fxBloom", "bloom", 2], ["fxThreshold", "threshold", 2], ["fxRadius", "radius", 2], ["fxVignette", "vignette", 2], ["fxGrain", "grain", 3], ["fxExposure", "exposure", 2]]
const RENDER_QUALITY := {
	"low": {"render": 0.65, "lens": 0.30, "bloom": 0.25, "threshold": 1.25, "radius": 0.7, "vignette": 0.2, "grain": 0.0, "exposure": 1.0},
	"medium": {"render": 1.0, "lens": 0.5, "bloom": 0.55, "threshold": 1.0, "radius": 1.0, "vignette": 0.35, "grain": 0.02, "exposure": 1.0},
	"high": {"render": 1.5, "lens": 1.0, "bloom": 0.65, "threshold": 0.9, "radius": 1.15, "vignette": 0.3, "grain": 0.012, "exposure": 1.0},
	# Render scale is capped by the display's own pixel ratio (set_render_scale).
	"ultra": {"render": 2.0, "lens": 1.4, "bloom": 0.65, "threshold": 0.9, "radius": 1.2, "vignette": 0.3, "grain": 0.01, "exposure": 1.0},
}
var render_quality := "medium"
var lighting_quality := "low"
var lighting_effects := {"shadows": false, "ao": false, "reflections": false, "indirect": false}

func _init_render_settings() -> void:
	var requested_quality := String(_cmd.get("quality", render_quality))
	set_render_quality(requested_quality if RENDER_QUALITY.has(requested_quality) else render_quality)
	set_lighting_quality(String(_cmd.get("lighting", lighting_quality)))
	var metalfx_available := RenderPipeline.metalfx_available()
	var clouds_available := FlightCloudPass.available()
	hud.set_shown("metalFX", metalfx_available)
	hud.set_shown("flightClouds", clouds_available)
	var saved := JsonFile.read_dict(AppIcon.file_path)
	var data: Dictionary = saved.data if saved.error == OK else {}
	if metalfx_available:
		var requested := str(_cmd.get("metalfx", data.get("metalfx", "off")))
		set_metalfx(requested if RenderPipeline.METALFX_SCALES.has(requested) else "off", false)
	set_island_view(str(_cmd.get("islandview", data.get("island_view", "auto"))), false)
	if clouds_available:
		var requested := str(_cmd.get("flightclouds", data.get("flight_clouds", "full")))
		set_flight_clouds(requested == "fast", false)

func set_metalfx(preset: String, persist := true) -> void:
	if not RenderPipeline.METALFX_SCALES.has(preset) or not RenderPipeline.metalfx_available(): return
	pipe.set_metalfx(preset)
	for key in RenderPipeline.METALFX_SCALES:
		hud.set_active("[data-metalfx=%s]" % key, key == pipe.metalfx)
	if persist: _save_render_option("metalfx", preset, "MetalFX")

func set_flight_clouds(fast: bool, persist := true) -> void:
	if not FlightCloudPass.available(): return
	pipe.fast_clouds = fast
	hud.set_active("[data-flight-clouds=full]", not fast)
	hud.set_active("[data-flight-clouds=fast]", fast)
	if persist: _save_render_option("flight_clouds", "fast" if fast else "full", "Flight clouds")

## How far the Expedition's island keeps its detail: a share of what is usual, or by the rendering quality.
const ISLAND_VIEWS := {"auto": 0.0, "near": 0.5, "standard": 1.0, "far": 2.0}
var island_view := "auto"

func set_island_view(reach: String, persist := true) -> void:
	island_view = reach if ISLAND_VIEWS.has(reach) else "auto"
	for key: String in ISLAND_VIEWS: hud.set_active("[data-island-view=%s]" % key, key == island_view)
	Campus.set_reach(ISLAND_VIEWS[island_view] if island_view != "auto" else ISLAND_VIEWS[{"low": "near", "ultra": "far"}.get(render_quality, "standard")])
	if persist: _save_render_option("island_view", island_view, "Island view distance")

func _save_render_option(key: String, value: String, label: String) -> void:
	var saved := JsonFile.read_dict(AppIcon.file_path)
	if saved.pending or saved.error not in [OK, ERR_FILE_NOT_FOUND]:
		toast(label + " could not be saved. " + saved.message)
		return
	var data: Dictionary = saved.data if saved.error == OK else {}
	data[key] = value
	var result := JsonFile.write_dict(AppIcon.file_path, data)
	if result.error != OK: toast(label + " could not be saved. " + result.message)

func _sync_render_quality() -> void:
	for q in RENDER_QUALITY:
		hud.set_active("[data-render-quality=%s]" % q, render_quality == q)

func set_render_quality(q: String) -> void:
	if not RENDER_QUALITY.has(q): return
	render_quality = q
	MaterialDetail.set_enabled(q == "high" or q == "ultra")
	flight.set_render_quality(q)
	var aa: int = {"low": Viewport.MSAA_DISABLED, "medium": Viewport.MSAA_2X, "high": Viewport.MSAA_4X, "ultra": Viewport.MSAA_4X}[q]
	pipe.local_vp.msaa_3d = aa
	pipe.model_vp.msaa_3d = aa
	pipe.set_galaxy_glow_quality(q in ["low", "medium"])
	var settings: Dictionary = RENDER_QUALITY[q]
	var eff := pipe.set_render_scale(settings.render)
	resize()
	hud.set_slider("renderScale", settings.render, "%sx" % U.fixed(eff, 2))
	pipe.lens.set_scale(settings.lens)
	_apply_shadow_quality(q == "ultra")
	set_island_view(island_view, false)
	hud.set_slider("lensScale", settings.lens, "%sx" % U.fixed(settings.lens, 2))
	for row in FX_ROWS: _set_fx(row[0], settings[row[1]], true)
	_sync_render_quality()

## Ultra: soft (PCSS) shadows from the sun's real 0.53° disc, a larger shadow map,
## and full-quality ambient occlusion and indirect light (full size; the others halve it).
func _apply_shadow_quality(ultra: bool) -> void:
	RenderingServer.directional_shadow_atlas_set_size(8192 if ultra else 4096, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(
		RenderingServer.SHADOW_QUALITY_SOFT_ULTRA if ultra else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	RenderingServer.environment_set_ssao_quality(
		RenderingServer.ENV_SSAO_QUALITY_ULTRA if ultra else RenderingServer.ENV_SSAO_QUALITY_MEDIUM, not ultra, 0.5, 2, 50, 300)
	RenderingServer.environment_set_ssil_quality(
		RenderingServer.ENV_SSIL_QUALITY_ULTRA if ultra else RenderingServer.ENV_SSIL_QUALITY_MEDIUM, not ultra, 0.5, 4, 50, 300)

func _sync_lighting_quality() -> void:
	for q in ["low", "medium", "high", "custom"]:
		hud.set_active("[data-lighting-quality=%s]" % q, lighting_quality == q)
	hud.set_shown("lightingRaw", lighting_quality == "custom")
	for effect in lighting_effects:
		hud.set_active("[data-light-effect=%s]" % effect, lighting_effects[effect])

func set_lighting_quality(q: String) -> void:
	if not q in ["low", "medium", "high", "custom"]: return
	lighting_quality = q
	if q != "custom":
		lighting_effects.shadows = q != "low"
		lighting_effects.ao = q != "low"
		lighting_effects.reflections = q == "high"
		lighting_effects.indirect = q == "high"
	_apply_lighting_effects()
	_sync_lighting_quality()

func _toggle_lighting_effect(effect: String) -> void:
	if not lighting_effects.has(effect): return
	lighting_effects[effect] = not lighting_effects[effect]
	lighting_quality = "custom"
	_apply_lighting_effects()
	_sync_lighting_quality()

func _apply_lighting_effects() -> void:
	# The astronomical pass has custom emissive shaders; these effects apply
	# to the metre-scale flight scene and the PBR craft studio only.
	for env in [pipe.env_local, pipe.env_model]:
		env.ssao_enabled = lighting_effects.ao
		env.ssil_enabled = lighting_effects.indirect
	# Flight composites a transparent viewport; Godot disables SSR there.
	# The opaque craft-studio viewport can use it.
	pipe.env_model.ssr_enabled = lighting_effects.reflections
	flight.local.sun.shadow_enabled = lighting_effects.shadows
	model_view.key_l.shadow_enabled = lighting_effects.shadows

func _set_fx(id: String, v: float, write_slider := false) -> void:
	for row in FX_ROWS:
		if row[0] != id: continue
		pipe.postfx.set(row[1], v)
		if write_slider: hud.set_slider(id, v, U.fixed(v, row[2]))
		else: hud.set_text(id + "-val", U.fixed(v, row[2]))

func sync_sim_controls() -> void:
	hud.set_slider("maxStep", U.log10(state.max_step), "%s yr" % U.expo(state.max_step, 1))
	hud.set_slider("gwBoost", state.gw_boost, ("%s×" % U.fixed(state.gw_boost, 2)) if state.gw_boost else "off")

var _energy_due_us := 0

func update_sim_stats() -> void:
	# Say when step_physics hits STEP_GUARD: it then runs simulated time slow, silently.
	var capped := state.last_steps >= STEP_GUARD
	hud.set_text("setSteps", ("%d capped" % state.last_steps) if capped else str(state.last_steps))
	if state.last_resolution_limited:
		hud.set_text("setSteps", "%d · precision limit" % state.last_steps)
		hud.set_warn("setSteps", true, "Integration stopped at a numerical precision limit. Unsafe steps were not accepted. Check the body inputs and step cap; reduce the requested time scale for tiny systems. A larger step does not fix this limit.")
	else:
		hud.set_warn("setSteps", capped, "The integrator hit its 8000 sub-step guard. Only the integrated time advances the clock, so the simulation is running slower than the requested rate. Reduce the time scale to give each frame less work; increasing Max step trades accuracy for speed." if capped else "")
	# The energy is N² GDScript (~145 ms at 512 bodies). A read that costs more than 5 ms
	# waits 20 times its cost, so a large scene spends a twentieth of the wall clock on it
	# and a small one reads it on every call; a new or invalid reference is read at once.
	var started := Time.get_ticks_usec()
	var stale: bool = state.energy0 == null or not is_finite(float(state.energy0)) \
		or state.energy_n != state.bodies.size() or state.energy_pn != Physics.post_newtonian
	if started < _energy_due_us and not stale: return
	# Body creation/removal changes the energy budget independently of integration.
	var E := Derive.total_energy(state.bodies)
	var cost := Time.get_ticks_usec() - started
	_energy_due_us = started + 20 * cost if cost > 5000 else 0
	if not is_finite(E):
		state.energy0 = null
		state.energy_n = state.bodies.size()
		hud.set_text("setDrift", "unavailable")
		hud.set_warn("setDrift", true, "Energy cannot be represented reliably for these body inputs. The drift reference will restart when the diagnostic is available.")
		return
	# Toggling 1PN changes which energy is conserved.
	if state.energy0 == null or not is_finite(float(state.energy0)) or state.energy_n != state.bodies.size() \
			or state.energy_pn != Physics.post_newtonian:
		state.energy0 = E
		state.energy_n = state.bodies.size()
		state.energy_pn = Physics.post_newtonian
	if float(state.energy0) == 0.0 and E != 0.0:
		hud.set_text("setDrift", "unavailable")
		hud.set_warn("setDrift", true, "Relative energy drift is undefined for a zero-energy reference.")
		return
	var rel := absf((E - float(state.energy0)) / float(state.energy0)) if state.energy0 else 0.0
	if not is_finite(rel): rel = absf(E / float(state.energy0) - 1.0)
	if not is_finite(rel):
		hud.set_text("setDrift", "unavailable")
		hud.set_warn("setDrift", true, "The relative energy change exceeds the diagnostic's numerical range.")
		return
	var approximate := state.gw_boost != 0.0
	var drift := "0" if rel < 1e-12 else U.expo(rel, 1)
	hud.set_text("setDrift", ("≈ " if approximate else "") + drift)
	hud.set_warn("setDrift", approximate, "Energy change includes the illustrative gravitational-wave drag; it does not isolate integration error." if approximate else "")

# TIME CONTROL. The scale is logarithmic and backed by named regimes that are
# computed FROM the current world's day length and orbital period.
static func time_label(yr_per_sec: float) -> String:
	if yr_per_sec < 3e-3: return "%s hr/s" % U.fixed(yr_per_sec * 365.25 * 24.0, 2)
	if yr_per_sec < 1.0: return "%s d/s" % U.fixed(yr_per_sec * 365.25, 2)
	return "%s yr/s" % U.fixed(yr_per_sec, 1)

## 1PN (EIH) gravity on or off, as Settings › Sim's toggle.
func set_post_newtonian(on: bool) -> void:
	Physics.post_newtonian = on
	hud.sync_post_newtonian()

func set_time_scale(yr_per_sec: float) -> void:
	state.time_scale = clampf(yr_per_sec, 1e-5, 20.0)
	hud.set_slider("timescale", U.log10(state.time_scale), time_label(state.time_scale))

var _timescale_slider := -0.46
func apply_time_scale() -> void:
	set_time_scale(pow(10.0, _timescale_slider))

# Seconds of real time each regime should take for its characteristic event.
const TIME_REGIMES := {"sunset": 45.0, "day": 8.0, "season": 90.0, "era": 120.0}
func apply_regime(name: String) -> void:
	var home := get_home()
	var day := home.day_length if home else 0.011
	if name == "sunset": set_time_scale(day / TIME_REGIMES.sunset)
	elif name == "day": set_time_scale(day / TIME_REGIMES.day)
	elif name == "season": set_time_scale(1.69 / TIME_REGIMES.season)    # ~one orbit
	elif name == "era": set_time_scale(51.0 / TIME_REGIMES.era)          # ~one Gamma orbit
	for n in TIME_REGIMES: hud.set_active("[data-time=%s]" % n, n == name)

func set_spawn_at_rest(on: bool) -> void:
	state.spawn_at_rest = on
	hud.set_active("[data-view=spawnrest]", on)
	hud.set_button_text("[data-view=spawnrest]", "Spawn: At rest" if on else "Spawn: In orbit")

func toggle_mesh(on: bool) -> void:
	state.show_mesh = on
	spacetime_mesh.node.visible = on
	hud.set_active("[data-view=mesh]", on)
	hud.set_button_text("[data-view=mesh]", "Mesh ON" if on else "Mesh OFF")

func set_mesh_style(style: String) -> void:
	state.mesh_style = "dots" if style == "dots" else "lines"
	spacetime_mesh.set_style(state.mesh_style)
	hud.set_active("[data-mesh-style=lines]", state.mesh_style == "lines")
	hud.set_active("[data-mesh-style=dots]", state.mesh_style == "dots")

func set_true_scale(on: bool) -> void:
	state.true_scale = on
	hud.set_active("[data-view=scale]", on)
	hud.set_button_text("[data-view=scale]", "Sizes: Real" if on else "Sizes: Boosted")
	rebuild_visuals()
	refresh_ui()

func apply_sky_boost_all(beta: Vector3) -> void:
	SkyModel.apply_sky_boost(pipe.sky_materials, beta)

# THE HUD'S SIGNALS
func _bind_hud() -> void:
	controls.persistence_failed.connect(func(message: String): toast(message, 6000))
	hud.start_chosen.connect(_start)
	hud.load_chosen.connect(func(kind: String): open_save_browser(kind, "load"))
	hud.resume_chosen.connect(func(kind: String):
		var slot := SaveStore.latest(kind)
		if slot >= 0: load_game(kind, slot))
	hud.saves_action.connect(_on_saves_action)
	hud.quit_to_start.connect(request_quit_to_start)
	hud.quit_app.connect(request_quit_app)
	hud.binding_chosen.connect(_choose_binding)
	hud.app_icon_chosen.connect(set_app_icon)
	hud.bindings_reset.connect(func():
		controls.reset()
		capture_action = ""
		hud.update_binding_labels(controls.bindings))
	hud.panel_changed.connect(func(id, open):
		if id == "settingsPanel" and open: _sync_saves_page()
		if id == "settingsPanel" and not open and capture_action != "":
			capture_action = ""
			capture_modifier = 0
			hud.update_binding_labels(controls.bindings))
	hud.mesh_style_chosen.connect(set_mesh_style)
	hud.mode_chosen.connect(set_app_mode)
	hud.showcase_action.connect(_on_showcase_action)
	hud.preset_chosen.connect(load_preset)
	hud.scenario_file_chosen.connect(upload_scenario)
	hud.scenario_remove.connect(request_remove_scenario)
	hud.body_focus.connect(_on_body_focus)
	hud.body_remove.connect(remove_body)
	hud.spawn.connect(spawn_orbiting)
	hud.paint.connect(_on_paint)
	hud.clear_bodies.connect(clear_bodies)
	hud.delete_focus.connect(_on_delete_focus)
	hud.xsec_open.connect(open_cross_section.bind(true))
	hud.xsec_closed.connect(_on_xsec_closed)
	hud.cam_mode.connect(set_cam_mode)
	hud.view_toggle.connect(_on_view_toggle)
	hud.reset_view.connect(_on_reset_view)
	hud.band_chosen.connect(set_band)
	hud.time_regime.connect(apply_regime)
	hud.slider.connect(_on_slider)
	hud.obs_site.connect(_on_obs_site)
	hud.obs_action.connect(_on_obs_action)
	hud.galaxy_action.connect(_on_galaxy_action)
	galaxy.curve_chart = hud.get_el("galCurve")
	hud.render_quality_chosen.connect(set_render_quality)
	hud.metalfx_chosen.connect(set_metalfx)
	hud.flight_clouds_chosen.connect(set_flight_clouds)
	hud.island_view_chosen.connect(set_island_view)
	hud.lighting_quality_chosen.connect(set_lighting_quality)
	hud.lighting_effect_chosen.connect(_toggle_lighting_effect)
	hud.sky_solo.connect(_on_sky_solo)
	hud.sky_reset.connect(_on_sky_reset)
	hud.sky_adv_clear.connect(_on_sky_adv_clear)
	hud.fx_reset.connect(_on_fx_reset)
	hud.sim_reset.connect(_on_sim_reset)
	hud.climate_reset.connect(_on_climate_reset)
	hud.craft_launch.connect(launch_craft)
	hud.craft_hover.connect(_on_craft_hover)
	hud.flight_exit.connect(end_flight)
	hud.flight_cam_cycle.connect(_on_flight_cam_cycle)
	hud.warp_step.connect(_on_warp_step)
	hud.model_open.connect(_on_model_open)
	hud.model_close.connect(close_model_viewer)
	hud.model_show.connect(show_model)
	hud.model_deploy.connect(_on_model_deploy)
	hud.model_spin.connect(_on_model_spin)
	hud.model_backdrop.connect(func(light: bool): model_view.set_backdrop(light))
	hud.model_fly.connect(_on_model_fly)
	hud.dev_toggled.connect(set_dev_mode)
	hud.invert_y_toggled.connect(set_invert_y)
	hud.dev_action.connect(dev_action)

func _on_body_focus(id: int) -> void:
	var b := state.body_by_id(id)
	if b: set_follow(b)

func _on_paint(kind: String) -> void:
	var b := state.body_by_id(state.focus_id)
	match kind:
		"ring": paint_ring_on(b)
		"belt": paint_belt_on(b)
		"cloud": paint_cloud_on(b)
		"clear":
			painter.clear()
			toast("Cleared everything painted")

func _on_delete_focus() -> void:
	if state.focus_id != null: remove_body(state.focus_id)

func _on_xsec_closed() -> void:
	xsec_open = false

func _on_view_toggle(v: String) -> void:
	match v:
		"mesh": toggle_mesh(not state.show_mesh)
		"scale": set_true_scale(not state.true_scale)
		"spawnrest": set_spawn_at_rest(not state.spawn_at_rest)
		_:
			state.show_lens = not state.show_lens
			hud.set_active("[data-view=lens]", state.show_lens)
			hud.set_button_text("[data-view=lens]", "Lens ON" if state.show_lens else "Lens OFF")

func _on_obs_site(key: String) -> void:
	if key == "custom": observatory.set_custom(NAN, NAN, NAN)
	else: observatory.set_site(key)

func _on_obs_action(action: String, arg) -> void:
	match action:
		"now": observatory.set_civil(Observatory.now_jd())
		"date":
			if not observatory.set_date_text(String(arg)): toast("Not a date: write YYYY-MM-DD, optionally with HH:MM.", 3500)
		"rate": observatory.set_rate(String(arg))
		"view":
			observatory.set("show_" + String(arg), not bool(observatory.get("show_" + String(arg))))
			observatory.sync_hud()
		"face": observatory.face(float(arg))
		"picker": observatory.open_picker()
		"point": observatory.desk.set_target_text(String(arg))
		"wide": observatory.wide()
		"eclipse": observatory.guide.go(String(arg))
		"eclipse_here":
			if not observatory.guide.step(int(arg)): toast("No eclipse found from here.", 3500)
		"eclipse_total": observatory.guide.total(int(arg))
		"eclipse_sun":
			if observatory.point_at("Sun"): observer.fov = 2.4
		"solar_filter":
			observatory.solar_filter = not observatory.solar_filter
			observatory.sync_hud()
		"inst": observatory.desk.set_instrument(String(arg))
		"filter": observatory.desk.set_filter(String(arg))
		"target":
			if not observatory.desk.set_target_text(String(arg)): toast("No such target: try a planet, a bright star, Cyg A, or RA and Dec.", 3500)
		"expose":
			var why := observatory.desk.expose()
			if why != "": toast(why, 3500)
		"hold":
			if observatory.desk.held.is_empty(): observatory.desk.hold()
			else: observatory.desk.release_hold()
		"field":
			observatory.desk.field = String(arg)
			observatory.desk.sync()
		"nd":
			observatory.desk.nd = float(arg)
			observatory.desk.sync()

func _on_obs_slider(id: String, v: float) -> void:
	match id:
		"obsLat": observatory.set_custom(v, NAN, NAN)
		"obsLon": observatory.set_custom(NAN, v, NAN)
		"obsElev": observatory.set_custom(NAN, NAN, v)
		"obsYear": observatory.set_year(int(v))
		"obsDay": observatory.set_day_of_year(v)
		"obsTime": observatory.set_time_of_day(v)
		"obsExposure":
			observatory.desk.exposure = pow(10.0, v)
			observatory.desk.sync()
		"obsSeeing":
			observatory.desk.seeing = v
			observatory.desk.sync()
		"obsM1", "obsM2", "obsMpc":
			observatory.desk.binary[{"obsM1": "m1", "obsM2": "m2", "obsMpc": "mpc"}[id]] = pow(10.0, v) if id == "obsMpc" else v
			observatory.desk.sync()

## The Observatory's command-line options: site=<key>, date=<YYYY-MM-DD[THH:MM]>
## (UTC), look=<az>,<alt> (degrees), rate=pause|1x|60x|3600x, view=<the overlays
## shown: lines,names,bounds or none>.
func _observatory_cli() -> Dictionary:
	var o := {}
	if _cmd.has("site"): o.site = String(_cmd.site)
	if _cmd.has("eclipse"): o.eclipse = String(_cmd.eclipse)
	o.solar_filter = _cmd.get("solarfilter", "0") == "1"
	if _cmd.has("latlon"): o.latlon = Array(String(_cmd.latlon).split_floats(","))
	if _cmd.has("rate"): o.rate = String(_cmd.rate)
	if _cmd.has("date"): o.date = String(_cmd.date)
	if _cmd.has("view"): o.view = String(_cmd.view).split(",", false)
	if _cmd.has("orbit"): o.orbit = float(_cmd.orbit)
	if _cmd.has("point"): o.point = String(_cmd.point)
	for k in ["inst", "filter", "target", "exposure", "seeing", "field", "nd"]:
		if _cmd.has(k): o[k] = _cmd[k]
	if _cmd.get("expose", "0") == "1": o.expose = true
	if _cmd.has("look"):
		var p := String(_cmd.look).split(",")
		o.az = float(p[0])
		if p.size() > 1: o.alt = float(p[1])
	return o

## Cosmic events' command-line options: event=<id>, view=site|source|data, station=<key>,
## t=<seconds from the event's reference>, rate=<s/s or follow>, seed=<n>, do=<action:arg;…>.
func _events_cli() -> Dictionary:
	var o := {}
	for k in ["event", "view", "station", "t", "rate", "seed", "do"]:
		if _cmd.has(k): o[k] = _cmd[k]
	return o

## Put the Solar System where it is at TDB `tdb_jd` (Observatory.solar_state) and
## start the clock there. A new epoch, so the clock's compensated remainder starts
## again (AGENTS.md).
func restate_solar(tdb_jd: float) -> void:
	var at := Observatory.solar_state(EarthFrame.tt_of_tdb(tdb_jd))
	for n in at:
		var b := state.body_named(String(n))
		if b == null: continue
		b.pos.copy_from(at[n][0])
		b.vel.copy_from(at[n][1])
		if b.trail != null:
			b.trail_head = 0
			b.trail_count = 0
			b.trail.pending = b.trail_max
	state.sim_years = (tdb_jd - state.epoch_jd) * TimeScales.DAY_S / Rocketry.YR_S
	state.energy0 = null
	_commit_positions(true)
	update_suns()

func _on_reset_view() -> void:
	set_follow(null)
	if galaxy.active:
		set_cam_mode("orbit")
		galaxy.frame("whole")
		update_orbit_cam()
		return
	cam.target.set_v(0, 0, 0); cam.offset.set_v(0, 0, 0); jump_cam_radius(float(state.preset.camRadius))
	cam.theta = PI / 2.0 - 0.35; cam.phi = PI / 2.0
	set_cam_mode("orbit"); update_orbit_cam()

func _on_sky_solo(n: String) -> void:
	set_sky(U.merged(state.sky, {"env": {n: 1.0}}))

func _on_sky_reset() -> void:
	# Inside a galaxy the scene's own sky is the one enter_galaxy set.
	if galaxy.active: set_sky(preset_sky({"env": "intergalactic"}))
	else: set_sky(preset_sky(state.preset.get("sky", {}) if state.preset else {}))
	toast("Sky reset to the scenario’s own")

func _on_sky_adv_clear() -> void:
	set_sky({"env": state.sky.env, "tilt": state.sky.tilt, "roll": state.sky.roll})

func _on_fx_reset() -> void:
	set_render_quality("medium")
	set_metalfx("off")
	set_flight_clouds(false)
	set_lighting_quality("low")
	set_mesh_style("lines")

func _on_sim_reset() -> void:
	var p: Dictionary = state.preset if state.preset else {}
	state.max_step = float(p.get("maxStep", 5e-3))
	state.gw_boost = float(p.get("gwBoost", 0.0))
	state.disc_intensity = float(p.get("discIntensity", 0.9))
	hud.set_slider("disc", state.disc_intensity, U.fixed(state.disc_intensity, 2))
	sync_sim_controls()

# A lesson owns the stage while it runs: a showcase opened from its focus panel would end it.
func _sync_showcase_open() -> void:
	var fb := state.body_by_id(state.focus_id)
	hud.set_shown("showcaseOpen", fb != null and fb.climate != null and state.app_mode != "learn")

func _on_showcase_action(kind: String) -> void:
	if kind.begins_with("vehicle"):
		showcase.vehicle_action(kind)
		return
	match kind:
		"open": set_app_mode("showcase", {"body": ""})
		"leave": set_app_mode(showcase.came_from if showcase.came_from in ["sandbox", "learn", "observatory", "explore"] else "sandbox")
		"pin": showcase.drop_pin()
		"stand": showcase.stand()
		"back": showcase.leave_surface()
		"day":
			if showcase.visit != null: showcase.visit.turn_to_noon(0.65)
		"auto":
			state.pin_on_focus = not state.pin_on_focus
			hud.set_active("pinOnFocusToggle", state.pin_on_focus)
			hud.set_button_text("pinOnFocusToggle", ("☑" if state.pin_on_focus else "☐") + " Drop a pin on focus")
			showcase.sync_hud()

# THE GALACTIC SCENE (sim/galaxy/): its own world in kpc and Myr. The orrery's bodies
# are cleared on the way in; leaving restores the default sky and an empty stage.
func enter_galaxy(key: String) -> bool:
	_cancel_scenario_load()
	if observatory.active or showcase.active: set_app_mode("sandbox")
	close_map()
	if flight.active: end_flight()
	close_model_viewer()
	clear_bodies()
	state.preset = null
	state.preset_key = key
	state.home_id = null
	state.focus_id = null
	state.follow_id = null
	state.suns.clear()
	state.show_lens = false
	state.lensing = false
	state.show_mesh = false
	spacetime_mesh.node.visible = false
	set_cam_mode("orbit")
	cam_fov = 50.0
	# Between galaxies: no Milky Way in the background; the scene draws its own.
	set_sky(preset_sky({"env": "intergalactic"}))
	set_band(Spectrum.VISIBLE_BAND)
	galaxy.enter(key)
	pipe.set_galaxy_view(true)
	hud.set_galaxy_scene(true)
	hud.set_text("presetName", String(galaxy.preset.name))
	hud.set_text("blurb", String(galaxy.preset.get("blurb", "")))
	hud.set_slider("galExposure", 0.0, "1×")
	render_preset_groups()
	refresh_ui()
	return true

func leave_galaxy() -> void:
	galaxy.leave()
	pipe.set_galaxy_view(false)
	hud.set_galaxy_scene(false)
	state.preset_key = ""
	set_sky(SimState.new().sky)

func _on_galaxy_action(action: String, arg) -> void:
	if not galaxy.active: return
	match action:
		"rate":
			state.paused = float(arg) <= 0.0
			if float(arg) > 0.0: galaxy.set_rate(float(arg))
			galaxy.sync_hud()
		"frame": galaxy.frame(String(arg))
		"landmark": galaxy.fly(String(arg))
		"layer":
			var v := galaxy.visual
			if v == null and arg != "photo": return
			match String(arg):
				"tracers": v.show_tracers = not v.show_tracers
				"stars": v.show_stars = not v.show_stars
				"glow": v.show_glow = not v.show_glow
				"photo": galaxy.photographic = not galaxy.photographic
			galaxy.sync_hud()

func _on_climate_reset() -> void:
	var world := climate_world()
	if world != null: world.climate.reset(288.0)

func _on_craft_hover(k: String) -> void:
	if CraftAssets.CRAFT_ASSETS.has(k): CraftAssets.preload_craft(k)

func _on_flight_cam_cycle() -> void:
	var modes: Array = flight.camera_modes()
	flight.set_camera_mode(modes[(modes.find(flight.camera_mode()) + 1) % modes.size()])
	sync_warp_label()

func _on_warp_step(d: int) -> void:
	flight._manual_warp()
	flight.set_warp(flight.warp_index() + d)
	sync_warp_label()

# THE CONSOLE, THE MAP AND THE HANGAR

func _on_console_action(a: String) -> void:
	match a:
		"dock_command": flight.key_action("dock_command")
		"dock_retreat": flight.key_action("throttle_cut")
		"map": open_map()
		"systems":
			set_panel_open("flightPanel", hud.is_collapsed("flightPanel"))
			hud.layout_left_column()
		"camera": _on_flight_cam_cycle()
		"warp-": _on_warp_step(-1)
		"warp+": _on_warp_step(1)
		"autowarp": if flight.mission != null: flight.mission.auto_warp = true
		"abort": flight.abort_mission()
		"hangar": _leave_asking(open_hangar, "Back to the hangar?")
		"exit": request_quit_to_start()

func open_map() -> void:
	if not flight.active or flight.vessel == null: return
	if flight.docking != null: return
	if not flight.kerr_demo.is_empty():
		toast("The ordinary conic map is unavailable in the Kerr demonstration")
		return
	space_map.open(flight)
	pipe.set_map_open(true)

func close_map() -> void:
	if space_map != null and space_map.visible: space_map.close()

## The hangar: every panel folded, the studio on, the line-up down the left.
func open_hangar(selected := "") -> void:
	if voyager_replay != null: close_hangar()
	close_map()
	if flight.active: end_flight()
	if state.body_named("Earth") == null: load_preset("solar")
	if hangar.list.get_child_count() == 0:
		var rows := []
		for v in flight.vehicles: rows.append({"key": v.key, "name": v.name, "role": v.role})
		for k in VoyagerMissions.PROBES: rows.append({"key": k, "name": VoyagerMissions.PROBES[k]})
		hangar.set_crafts(rows)
	hangar_open = true
	hangar.visible = true
	for id in MODEL_WORLD: set_panel_open(id, false)
	hud.set_model_open(true)
	model_view.cam.spin = 0.07
	model_view.cam.held = false
	var key := selected if selected != "" else last_craft
	_select_hangar(key if hangar.items.has(key) else "saturnv")
	hangar._layout()

func _hangar_stage(frac: float) -> void:
	if hangar.visible: model_view.frame_offset = frac - 0.5

func close_hangar() -> void:
	if not hangar_open: return
	_close_voyager()
	model_view.release_voyager()
	model_view.clear_cache()
	hangar_open = false
	_hangar_launching = false
	_hangar_info_cache.clear()
	_hangar_info_epoch = ""
	hangar.set_loading("")
	hangar.visible = false
	model_open = false
	model_view.frame_offset = 0.0
	hud.set_model_open(false)
	pipe.set_mode(RenderPipeline.Mode.FLIGHT if (flight and flight.active) else RenderPipeline.Mode.ORRERY)

func _invalidate_hangar_cache() -> void:
	_world_rev += 1
	_hangar_info_cache.clear()
	_hangar_info_epoch = ""

func _hangar_epoch() -> String:
	return "%s|%d|%d|%d" % [state.preset_key, _world_rev, state.bodies.size(), roundi(state.sim_years * 1000.0)]

func _select_hangar(key: String) -> void:
	hangar.select(key)
	if VoyagerMissions.PROBES.has(key):
		hangar.set_loading("")
		model_view.load_voyager()
		last_craft = key
		model_open = true
		hangar.set_info(key, VoyagerMissions.hangar_info(key))
		return
	model_view.load_vehicle(key)
	model_open = true
	last_craft = key
	hangar.set_loading("Loading 3D model…" if model_view.is_loading_model() else "")
	var ep := _hangar_epoch()
	if ep != _hangar_info_epoch:
		_hangar_info_cache.clear()
		_hangar_info_epoch = ep
	if not _hangar_info_cache.has(key):
		_hangar_info_cache[key] = _hangar_info(key)
	hangar.set_info(key, _hangar_info_cache[key])

## A craft's numbers and the hangar's missions, each priced from its launch site by
## the same planner the map uses.
## The rocket equation's Δv is a rapidity: with exhaust at c it reaches c·tanh(Δv/c),
## so a photon ship's is shown as the speed it can reach from rest, in c.
func _hangar_dv(dv: float) -> String:
	if dv < 0.01 * Rocketry.C_MS: return FlightUI.fmt_speed(dv)
	return "%s c" % U.fixed(tanh(dv / Rocketry.C_MS), 3)

func _hangar_info(key: String) -> Dictionary:
	var veh: Dictionary = Vehicles.VEHICLES[key]
	var pay: float = float(veh.carries.mass) if veh.get("carries") != null else 0.0
	var home := state.body_named(str(veh.get("launchFrom", "Earth")))
	if home == null: home = state.body_named("Earth")
	var rows := [
		["Gross mass", FlightUI.fmt_mass_t(Vehicles.gross_mass(veh, pay))],
		["Stages", str(veh.stages.size())],
		["Δv, vacuum", _hangar_dv(Vehicles.total_delta_v(veh, pay))],
	]
	if veh.role == "launch":
		rows.append(["Liftoff thrust", "%s MN" % U.fixed(Vehicles.liftoff_thrust(veh) / 1e6, 1)])
		rows.append(["Pad TWR", U.fixed(Vehicles.pad_twr(veh, 9.80665, pay), 2)])
	rows.append(["Starts", ("on the pad, " if veh.role == "launch" else "in orbit, ") + (home.name if home else "—")])
	var missions := []
	var v = null
	if home != null:
		v = Vessel.new({"vehicle": veh, "parent": home, "bodies": flight.bodies(), "payload": pay})
		v.coord = state.sim_years * Rocketry.YR_S
		v.set_meta(&"transfer_cache_key", "hangar:%d" % home.id)
		if veh.role == "launch": v.place_on_pad(28.5, 0.0)
		else: v.place_in_orbit(15000.0 if veh.role == "lander" else 250000.0)
	for sc: Dictionary in FlightScenarios.list(key):
		if sc.base.kind == "dock" and sc.has("brief"):
			missions.append({"label":sc.title, "dest":sc.id, "goal":"dock", "ok":true,
				"brief":sc.brief, "why":"", "dv":0.0})
	for m in Hangar.MISSIONS:
		if m[1] == "":
			missions.append({"label": m[0], "dest": "", "goal": "", "ok": true, "why": "", "dv": 0.0})
			continue
		var b := state.body_named(m[1])
		if v == null or b == null:
			missions.append({"label": m[0], "dest": m[1], "goal": m[2], "ok": false, "why": "Not in this scenario", "dv": 0.0})
			continue
		# Skip aerobraking duration integration here; the hangar card shows Δv and flyability only.
		var p := Mission.plan_route(v, b, m[2], null, true, false)
		var why: String = str(p.why) if p.why != "" else ("" if p.flyable else "Needs %s; %s on board" % [FlightUI.fmt_speed(float(p.dv)), FlightUI.fmt_speed(float(p.dv_avail))])
		missions.append({"label": m[0], "dest": m[1], "goal": m[2], "ok": p.flyable, "why": why, "dv": float(p.dv)})
	return {"name": veh.name, "role": {"launch": "Launch vehicle", "lander": "Lander", "cruiser": "Ion cruiser", "interstellar": "Interstellar ship"}.get(veh.role, str(veh.role)),
		"blurb": veh.get("blurb", ""), "rows": rows, "missions": missions, "dv": v.delta_v_remaining(0.0) if v != null else 0.0}

## Start mission: onto the pad (or into orbit), and the autopilot takes the mission.
func hangar_start(key: String, dest: String, goal: String) -> void:
	if VoyagerMissions.PROBES.has(key):
		if goal == "voyager" and hangar_open and hangar.selected == key: _open_voyager(key)
		return
	if _hangar_launching: return
	var launch_rev := _world_rev
	var want_mission := hangar.mission
	if goal == "dock":
		var sc = FlightScenarios.find(key, dest)
		if sc == null or sc.base.kind != "dock" or not sc.has("brief"): return
		_hangar_launching = true
		hangar.set_loading("Preparing mission…")
		await get_tree().process_frame
		if not hangar_open or hud.settings_open or hangar.selected != key \
				or hangar.mission != want_mission or _world_rev != launch_rev:
			_hangar_launching = false
			if hangar_open: hangar.set_loading("")
			return
		CraftAssets.craft_models_ready([key, sc.base.carrier])
		close_hangar()
		scenario_world()
		var error := FlightScenarios.build(self, sc)
		if error != "":
			open_hangar()
			toast(error)
			return
		flight.docking.mission_title = sc.title
		flight.docking.command_hold()
		state.paused = false
		set_cam_mode("flight")
		flight.set_camera_mode("berth")
		set_panel_open("flightPanel", false)
		hud.set_shown("flightRow", true)
		sync_warp_label()
		return
	var veh = Vehicles.VEHICLES.get(key)
	var prep_msg := "Preparing launch pad…" if veh != null and veh.role == "launch" else "Preparing vehicle…"
	_hangar_launching = true
	hangar.set_loading(prep_msg)
	await get_tree().process_frame
	if not hangar_open or hud.settings_open or hangar.selected != key \
			or hangar.mission != want_mission or _world_rev != launch_rev:
		_hangar_launching = false
		if hangar_open: hangar.set_loading("")
		return
	CraftAssets.craft_models_ready([key])
	close_hangar()
	launch_craft(key)
	if dest != "" and flight.active: flight.start_mission(dest, goal)

func _open_voyager(key: String) -> void:
	if voyager_replay != null: return
	hangar.hide()
	_voyager_saved_grain = pipe.postfx.grain
	pipe.postfx.grain = 0.0
	voyager_replay = VoyagerReplay.new()
	voyager_replay.model_drag.connect(func(delta: Vector2): model_view.drag(delta.x, delta.y))
	voyager_replay.model_zoom.connect(model_view.wheel)
	voyager_replay.model_pose.connect(model_view.voyager_pose)
	voyager_replay.model_center.connect(func(fraction: float): model_view.frame_offset = fraction - 0.5)
	voyager_replay.view_changed.connect(func(inspecting: bool): pipe.set_map_open(not inspecting))
	voyager_replay.closed.connect(_return_from_voyager)
	hud.add_child(voyager_replay)
	voyager_replay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	voyager_replay.select_probe(VoyagerMissions.PROBES[key], VoyagerMissions.epoch(VoyagerMissions.LIGHT_DAY))

func _close_voyager() -> void:
	if voyager_replay == null: return
	pipe.set_map_open(false)
	pipe.postfx.grain = _voyager_saved_grain
	voyager_replay.hide()
	voyager_replay.queue_free()
	voyager_replay = null

func _return_from_voyager() -> void:
	var key: String = VoyagerMissions.PROBES.find_key(voyager_replay.probe)
	_close_voyager()
	hangar.show()
	_select_hangar(key)
	hangar._layout()

func _on_model_open() -> void:
	show_model(model_view.vehicle.key if model_view.vehicle else "saturnv")

func _on_model_deploy(on: bool) -> void:
	model_view.set_deploy(on)

func _on_model_spin(on: bool) -> void:
	model_view.cam.spin = 0.10 if on else 0.0
	model_view.cam.held = not on

func _on_model_fly() -> void:
	var k = model_view.vehicle.key if model_view.vehicle else null
	close_model_viewer()
	if k: launch_craft(k)

func _on_slider(id: String, v: float) -> void:
	if id == "galExposure":
		if galaxy.visual != null: galaxy.visual.exposure = pow(10.0, v)
		hud.set_text("galExposure-val", "%s×" % U.fixed(pow(10.0, v), 2 if v < 0.0 else 1))
		return
	if id.begins_with("obs"):
		_on_obs_slider(id, v)
		return
	if id.begins_with("env:"):
		set_env_weight(id.substr(4), v)
		return
	if id.begins_with("skyp:"):
		state.sky = U.merged(state.sky, {id.substr(5): v})
		apply_sky(); sync_sky_controls(true)
		return
	match id:
		"mass":
			state.mass = v
			hud.set_text("mass-val", U.fixed(v, 1))
			var holes := get_holes()
			if not holes.is_empty() and state.preset != null and state.preset.get("massSlider") == true:
				var bh: Body = holes[0]
				if edit_body(bh, {"mass": state.mass}) == null:
					state.mass = bh.mass
					hud.set_slider("mass", state.mass, U.fixed(state.mass, 1))
		"disc":
			state.disc_intensity = v; hud.set_text("disc-val", U.fixed(v, 2))
		"temp":
			state.disc_temp = v; hud.set_text("temp-val", U.fixed(v, 2))
		"speed":
			state.speed = v; hud.set_text("speed-val", U.fixed(v, 2))
		"timescale":
			_timescale_slider = v
			apply_time_scale()
		"lat":
			observer.latitude = deg_to_rad(v)
			hud.set_text("lat-val", "%d°" % int(U.jround(v)))
		"daylen":
			var home := get_home()
			if home: home.day_length = v / 365.25
			hud.set_text("daylen-val", "%s d" % U.fixed(v, 1))
		"mixed":
			var world := climate_world()
			if world != null: edit_body(world, {"mixedLayer": v})
			hud.set_text("mixed-val", "%s m" % U.fixed(v, 0))
		"co2":
			var world := climate_world()
			# The slider's foot is no CO₂ at all, not a microbar of it.
			var bar := 0.0 if v <= -6.0 else pow(10.0, v)
			if world != null: edit_body(world, {"pCO2": bar})
			hud.set_text("co2-val", Hud.format_bar(bar))
		"renderScale":
			render_quality = "custom"
			_sync_render_quality()
			# The slider asks; the display caps. Report what the framebuffer got.
			var eff := pipe.set_render_scale(v)
			resize()
			hud.set_text("renderScale-val", "%sx" % U.fixed(eff, 2))
		"lensScale":
			render_quality = "custom"
			_sync_render_quality()
			pipe.lens.set_scale(v)
			hud.set_text("lensScale-val", "%sx" % U.fixed(v, 2))
		"maxStep":
			state.max_step = pow(10.0, v)
			hud.set_text("maxStep-val", "%s yr" % U.expo(state.max_step, 1))
		"f107":
			# Below the quietest Sun on record the standard thermosphere stands in.
			Rocketry.f107 = v if v >= 60.0 else 0.0
			hud.set_text("f107-val", ("F10.7 = %d" % int(Rocketry.f107)) if Rocketry.f107 > 0.0 else "US76")
		"gwBoost":
			state.gw_boost = v
			hud.set_text("gwBoost-val", ("%s×" % U.fixed(v, 2)) if v else "off")
		# A hand-placed plane replaces a scene's real (J2000) galactic frame.
		"skyTilt":
			state.sky = U.merged(state.sky, {"tilt": v, "galactic": null}); apply_sky(); sync_sky_controls(true)
		"skyRoll":
			state.sky = U.merged(state.sky, {"roll": v, "galactic": null}); apply_sky(); sync_sky_controls(true)
		"mvExplode":
			model_view.set_explode(v)
		_:
			if id.begins_with("fx"):
				render_quality = "custom"
				_sync_render_quality()
				_set_fx(id, v)

# RESIZE
func resize() -> void:
	var s := get_viewport().get_visible_rect().size
	pipe.set_view_size(Vector2i(int(s.x), int(s.y)))
	# The PSF is pinned to the default fov, so zooming spreads a star as a telescope does.
	SkyModel.apply_sky_optics(pipe.sky_materials, deg_to_rad(cam_fov), float(pipe.render_size.y))
	if hud: hud.layout_left_column()

# SPACEFLIGHT: the feature lives in sim/flight/; this is the wiring. It takes the
# camera, the time scale and a render pass, and gives them back when it ends.
# The vehicle picker shows each vehicle's mass, Δv and pad TWR.
func render_craft_grid() -> void:
	var rows := []
	for v in flight.vehicles:
		var carries = v.get("carries")
		var pay: float = float(carries.mass) if carries else 0.0
		var dv := U.fixed(Vehicles.total_delta_v(v, pay) / 1000.0, 1)
		var m := Vehicles.gross_mass(v, pay)
		var mass := ("%s kt" % U.fixed(m / 1e6, 2)) if m > 1e5 else ("%s t" % U.fixed(m / 1000.0, 0))
		rows.append({"key": v.key, "name": v.name, "desc": "%s · %s km/s · %s" % [mass, dv, v.role], "blurb": v.get("blurb", "")})
	hud.render_craft_grid(rows)

func launch_craft(key: String) -> void:
	if VoyagerMissions.PROBES.has(key):
		open_hangar(key)
		hangar_start(key, "", "voyager")
		return
	var veh = null
	for v in flight.vehicles:
		if v.key == key: veh = v
	if veh == null: return
	# The authored models are a cache build_craft reads synchronously, so THIS
	# vehicle's mesh has to be in it before the first build. One vehicle, not nine.
	CraftAssets.craft_models_ready([key])
	last_craft = key
	# A launcher needs a body with a surface to leave; everything else is put in
	# orbit around whatever dominates the scenario.
	var v = flight.begin(key, {"mode": "pad" if veh.role == "launch" else "orbit"})
	if v == null: return
	set_panel_open("flightPanel", false)
	hud.layout_left_column()
	set_cam_mode("flight")
	hud.set_shown("flightRow", true)
	for vv in flight.vehicles: hud.set_active("[data-craft=%s]" % vv.key, vv.key == key)
	toast("%s — %s" % [veh.name, "ready on the pad" if v.phase == "prelaunch" else "in orbit"])
	sync_warp_label()

## Fly the current vessel to `dest` with no further input (sim/flight/mission.gd).
func start_mission(dest: String, goal: String = "orbit") -> void:
	if flight.active: flight.start_mission(dest, goal)

func skip_mission() -> void:
	if flight.active and flight.mission != null: flight.mission.skip()

func end_flight() -> void:
	close_map()
	# Ending a flight is not leaving the planet: in flight mode the camera stays
	# on Earth, framed.
	var was_flight_mode := state.app_mode == "flight"
	flight.teardown()
	set_cam_mode("orbit")
	if was_flight_mode:
		var home := state.body_named("Earth")
		if home: set_follow(home)
	set_panel_open("flightPanel", false)
	hud.set_shown("flightRow", false)
	for vv in flight.vehicles: hud.set_active("[data-craft=%s]" % vv.key, false)
	# hand the orrery's own pacing back
	apply_time_scale()

func sync_warp_label() -> void:
	hud.set_text("warpLabel", "%s×" % U.grouped(flight.warp()))
	var m: String = flight.camera_mode()
	hud.set_button_text("flightCam", "Cam: " + m.substr(0, 1).to_upper() + m.substr(1))

# THE MODEL VIEWER: its own scene and camera. It hides every panel and restores
# exactly what it hid.
const MODEL_WORLD := ["scenarioPanel", "controlPanel", "flightPanel", "xsecPanel"]

func show_model(key: String) -> void:
	var veh = model_view.load_vehicle(key)
	if veh == null: return
	hud.show_model_stats(model_view.stats())
	for row in model_view.list(): hud.set_active("[data-mv=%s]" % row.key, row.key == key)
	model_open = true
	hud.set_shown("modelPanel", true)
	open_model_world()

func open_model_world() -> void:
	if model_restore == null:
		model_restore = MODEL_WORLD.filter(func(id): return not hud.is_collapsed(id))
	hud.set_model_open(true)
	for id in MODEL_WORLD: set_panel_open(id, false)
	pipe.set_mode(RenderPipeline.Mode.MODEL)

func close_model_viewer() -> void:
	model_open = false
	if model_view != null and not hangar_open: model_view.clear_cache()
	hud.set_model_open(false)
	hud.set_shown("modelPanel", false)
	# Put back what the studio borrowed — and only what it borrowed.
	if model_restore != null:
		for id in model_restore: set_panel_open(id, true)
		model_restore = null
	pipe.set_mode(RenderPipeline.Mode.FLIGHT if (flight and flight.active) else RenderPipeline.Mode.ORRERY)
	hud.layout_left_column()

# DEVELOPER MODE: Settings › Developer (ui/developer.gd keeps the switch).
## The jump in progress, or null. While it flies, _process draws nothing.
var scenario_jump = null
var last_scenario := ""
var _dev_steps := 0

## Put the flight in a registered scenario (sim/flight/scenarios.gd), `spec` being
## "vehicle:id": a fresh solar system, the base built, then flown there undrawn with
## progress in the toast. Returns "" or why it failed (also toasted).
func jump_scenario(spec: String) -> String:
	var sc = FlightScenarios.parse(spec)
	if sc == null: return _dev_fail("Unknown scenario %s" % spec)
	var scenario_preset:=str(sc.base.get("preset","solar"))
	if not Presets.PRESETS.has(scenario_preset): return _dev_fail("Unknown scenario preset %s"%scenario_preset)
	if scenario_jump != null: return _dev_fail("A jump is already in progress")
	last_scenario = spec
	hud.set_settings_open(false)
	close_map()
	close_hangar()
	close_model_viewer()
	if at_start:
		if title_reel.running: title_reel.stop()
		at_start = false
		hud.dismiss_start()
		hud.set_hud_hidden(false)
	if state.app_mode != "flight":
		set_app_mode("flight", {"quiet": true})
		set_panel_open("controlPanel", false)
	if flight.active: end_flight()
	scenario_world(scenario_preset)
	var assets: Array=[sc.vehicle]
	if sc.base.kind=="dock":assets.append(sc.base.carrier)
	await CraftAssets.craft_models_ready(assets)
	var err := FlightScenarios.build(self, sc)
	if err != "": return _dev_fail("%s: %s" % [spec, err])
	last_craft = sc.vehicle
	state.paused = false
	set_cam_mode("flight")
	hud.set_shown("flightRow", true)
	for vv in flight.vehicles: hud.set_active("[data-craft=%s]" % vv.key, vv.key == sc.vehicle)
	var jump = FlightScenarios.Jump.new(self, sc)
	scenario_jump = jump
	if not jump.done: toast("Jumping to %s…" % sc.title, 60000)
	while not jump.step(60.0):
		await get_tree().process_frame
	scenario_jump = null
	if jump.error != "": return _dev_fail("%s: %s" % [sc.title, jump.error])
	flight.weather_stated = sc.get("weather", {})
	print("SCENARIO %s ready: %d frames, %s s flown (%s s on rails), %s ms" % [spec, jump.frames,
		U.fixed(jump.sim_s, 1), U.fixed(jump.rails_s, 1), U.fixed(jump.wall_ms(), 0)])
	toast("%s — %s" % [flight.vessel.vehicle.name, sc.title])
	sync_warp_label()
	return ""

## `scenario=<vehicle>:<id>`: straight into it. A bad name or a failed jump exits
## nonzero; a failed build would otherwise leave flight mode with no vessel.
var _scenario_pending := false
func _cli_scenario(spec: String) -> void:
	var err := await jump_scenario(spec)
	_scenario_pending = false
	if err != "":
		printerr("scenario=%s failed: %s" % [spec, err])
		get_tree().quit(1)

## Settings › Controls › Mouse: invert Y when pointing a rotorcraft, remembered between runs.
func set_invert_y(on: bool) -> void:
	if not MousePrefs.set_invert_y(on): toast(MousePrefs.last_error, 6000)
	hud.set_invert_y(MousePrefs.invert_y)

## Settings › Controls › Developer mode, remembered between runs.
func set_dev_mode(on: bool) -> void:
	hud.set_dev_mode(on)
	if not DevMode.save(on): toast(DevMode.last_error, 6000)

## The solar system a scenario flies in: the same planets every time, so its sky and
## Moon repeat.
func scenario_world(preset: String="solar") -> void:
	load_preset(preset)

func _dev_fail(why: String) -> String:
	push_warning(why)
	toast(why, 5000)
	return why

## The Developer page's controls. `arg` depends on the action.
func dev_action(action: String, arg = null) -> void:
	var v: Vessel = flight.vessel if flight.active else null
	match action:
		"jump": jump_scenario(str(arg))
		"reset": if last_scenario != "": jump_scenario(last_scenario)
		"pause": state.paused = not state.paused
		"step":
			state.paused = true
			_dev_steps += 1
		"warp":
			# Integrated at any rate, in the air or under thrust; the normal interlocks
			# are off until it is set back to 0.
			flight.dev_warp = float(arg)
			toast("Developer warp %s" % ("off" if float(arg) <= 0.0 else "%s× — interlocks off" % U.grouped(float(arg))))
		"teleport": if v != null: flight.teleport(float(arg[0]), float(arg[1]))
		"program":
			if v == null: return
			if str(arg) == "off": flight.autopilot.disengage()
			else: flight.run_program(str(arg))
		"stage": if v != null: v.stage(true)
		"quality": set_render_quality(str(arg))
		"model": _on_model_open()
		"title":
			quit_to_start()
			title_reel.begin(str(arg))
		"fxlab":
			if ResourceLoader.exists(FXLAB): get_tree().change_scene_to_file(FXLAB)

## The effects lab is a development tool; exports leave tools/ out.
const FXLAB := "res://tools/fxlab.tscn"

# OBJECT FOUNDRY + CROSS-SECTION
func _build_foundry() -> void:
	foundry = Foundry.create_foundry({"mount": hud.mount("foundry"), "on_spawn": _on_foundry_spawn, "site": place_spawn, "context": _foundry_context})
	inspector = Foundry.create_inspector({"mount": hud.mount("xsecCanvas")})
	# The live editor shares the cross-section panel.
	live_editor = Foundry.create_live_editor({"mount": hud.mount("liveEdit"), "on_edit": _on_live_edit, "context": _foundry_context})

## What the composition editor's preview reads of the stage: never anything it writes.
func _foundry_context() -> Dictionary:
	var ctx := {"stars": get_stars(), "run_seed": int(_cmd.get("seed", 0)),
		"at_rest": state.spawn_at_rest or state.bodies.is_empty()}
	var center := _dominant()
	if center != null: ctx.dominant = center.pos
	return ctx

func _on_foundry_spawn(spec: Dictionary, structure, plan: Dictionary = {}) -> void:
	var b := spawn_body(place_spawn(U.merged({"seed": randi() % 1000000000}, spec), plan))
	if b == null: return
	if not plan.is_empty(): rest_spawn_angle += 2.399963
	set_follow(b)
	# A star built at the end of its life collapses shortly after it is placed.
	if spec.type == "star" and float(spec.get("phase", 0.0)) >= 1.93:
		pending_collapse.append({"id": b.id, "at": state.time + 1.6})
		toast("%s is at core collapse — watch" % b.name, 3000)
	elif structure and structure.get("verdict", {}).get("state") == Structure.VERDICT.explode and spec.type == "star":
		toast(String(structure.verdict.label) + " — " + String(structure.verdict.detail).substr(0, 120) + "…", 7000)

func _on_live_edit(b: Body, patch: Dictionary) -> void:
	if b == null or not is_same(state.body_by_id(b.id), b): return
	edit_body(b, patch)
	# The body may no longer be the object it was — a neutron star dragged past
	# the TOV mass is now a black hole — so re-read whatever survived.
	var now := state.body_by_id(b.id)
	if now:
		show_cross_section(now)
		live_editor.sync(now)
	else:
		set_panel_open("xsecPanel", false)

# Delayed so the collapse is watched, not already over when the panel closes.
func run_pending_collapse() -> void:
	for i in range(pending_collapse.size() - 1, -1, -1):
		if state.time < pending_collapse[i].at: continue
		var b := state.body_by_id(pending_collapse[i].id)
		pending_collapse.remove_at(i)
		if b and b.alive: core_collapse(b)

func show_cross_section(b: Body) -> void:
	if inspector == null or b == null: return
	hud.set_text("xsecName", "#%d %s" % [b.id, b.name])
	inspector.show(b.structure, b.structure.get("label"), secular_facts(b))

## Inspector rows for the tides on `b` from its strongest tidal partner (largest
## M/d³), and for the mass it is giving or receiving by Roche-lobe overflow.
func secular_facts(b: Body) -> Array:
	var rows := []
	if not Physics.secular: return rows
	var prim := Neighbours.new(state.bodies).strongest_pull(b)
	if prim != null and b.tide_k2 > 0.0:
		var rel := DVec3.new().sub_vectors(b.pos, prim.pos)
		var vrel := DVec3.new().sub_vectors(b.vel, prim.vel)
		var mu := Physics.G * (b.mass + prim.mass)
		var r := rel.length()
		var a := 1.0 / (2.0 / r - vrel.length_sq() / mu)
		if a > 0.0:
			var t := Structure.tidal_timescales(b.mass, b.radius, b.tide_k2, b.tide_lag, b.tide_iom / maxf(b.radius * b.radius, 1e-300),
				prim.mass, a)
			var n := sqrt(mu / (a * a * a))
			var h := rel.cross(vrel).length()
			var e := sqrt(maxf(0.0, 1.0 - h * h / (mu * a)))
			var sync := b.spin_omega / n
			rows.append(["tides from", prim.name])
			rows.append(["spin / orbit", "%s (locked)" % U.fixed(sync, 3) if absf(sync - 1.0) < 0.01 else U.fixed(sync, 3)])
			if absf(sync - 1.0) >= 0.01: rows.append(["despins in", CrossSection.fmt_years(t.lock)])
			if e > 1e-3: rows.append(["circularises in", "%s (e = %s)" % [CrossSection.fmt_years(t.circ), U.fixed(e, 3)]])
	var given := float(b.extra.get("overflowRate", 0.0))
	if given > 0.0: rows.append(["Roche-lobe overflow", "%s M☉/yr" % U.expo(given, 1)])
	var got := float(b.extra.get("accretionRate", 0.0))
	if got > 0.0:
		rows.append(["accreting", "%s M☉/yr (%s)" % [U.expo(got, 1), b.extra.get("accretionRegime", "—")]])
		if b.type == "white-dwarf" and b.extra.get("accretionRegime") == "nova":
			rows.append(["nova envelope", "%s of %s" % [CrossSection.fmt_mass(float(b.extra.get("novaEnvelope", 0.0))),
				CrossSection.fmt_mass(Structure.nova_ignition_mass(b.mass, b.radius))]])
	if int(b.extra.get("novae", 0)) > 0: rows.append(["novae", str(b.extra.novae)])
	return rows

# Opening the cross-section is more than showing the panel: it has to be
# pointed at a body and told to keep tracking it.
func open_cross_section(on := true) -> bool:
	if not on:
		xsec_open = false
		set_panel_open("xsecPanel", false)
		return false
	var b := state.body_by_id(state.focus_id)
	if b == null: return false
	xsec_open = true
	set_panel_open("xsecPanel", true)
	show_cross_section(b)
	if live_editor: live_editor.sync(b)
	return true

# THE COURSE: sim/lessons.gd is data, sim/lessonui.gd executes it against the
# small stage API below. This is the whole coupling.
func _build_stage() -> void:
	stage = {
		"has_preset": _stage_has_preset,
		"current_preset": _stage_current_preset,
		"load_preset": load_preset,
		"set_focus": _stage_set_focus,
		"set_cam": _stage_set_cam,
		"set_band": set_band,
		"set_time_scale": set_time_scale,
		"set_post_newtonian": set_post_newtonian,
		"set_mesh": _stage_set_mesh,
		"set_true_scale": _stage_set_true_scale,
		"set_sky": _stage_set_sky,
		# Controls are driven through the Hud exactly as if the learner had moved
		# them, so every binding downstream fires and the slider visibly moves.
		"set_control": _stage_set_control,
		"set_panel": _stage_set_panel,
		"set_paused": _stage_set_paused,
		"flare": _stage_flare,
		"collapse": _stage_collapse,
		"set_local_time": set_local_time,
		"bodies": _stage_bodies,
		"focus_body": _stage_focus_body,
		"scene_scale": _stage_scene_scale,
		"sim_years": _stage_sim_years,
		"camera": pipe.scene_cam,
		"cam_pos": _stage_cam_pos,
		"main": self,
		"toast": toast,
		"galaxy": _stage_galaxy,
		"galaxy_curve": _stage_galaxy_curve,
	}

func _stage_has_preset(k: String) -> bool: return Presets.PRESETS.has(k) or GalaxyScene.has_preset(k)

## A lesson's request of the galactic scene (GalaxyScene.request_error validates it): a
## framing, a landmark to fly to, and a clock rate (0 pauses).
func _stage_galaxy(req: Dictionary) -> void:
	if not galaxy.active or not GalaxyScene.request_error(req, galaxy.model).is_empty(): return
	if req.has("frame"): galaxy.frame(String(req.frame))
	if req.has("landmark"): galaxy.fly(String(req.landmark))
	if req.has("rate"): _on_galaxy_action("rate", float(req.rate))

## What a rotation-curve instrument measures: the live tracers and the model's potential, or
## null outside a galaxy that has them.
func _stage_galaxy_curve():
	if not galaxy.active or galaxy.tracers == null or not galaxy.model.has("potential"): return null
	return [galaxy.tracers, galaxy.model.potential]
func _stage_current_preset() -> String: return state.preset_key
func _stage_bodies() -> Array: return state.bodies
func _stage_focus_body(): return state.body_by_id(state.focus_id)
func _stage_scene_scale() -> float: return state.scene_scale
func _stage_sim_years() -> float: return state.sim_years
func _stage_cam_pos() -> DVec3: return cam_pos
func _stage_set_mesh(on) -> void: toggle_mesh(bool(on))
func _stage_set_paused(p) -> void: state.paused = bool(p)
func _stage_set_control(id: String, value) -> void: hud.drive_slider(id, float(value))

## At the Solar System's widest view of the Sun, about to zoom out of it?
## Only from the Solar System as loaded, and not under a lesson card: the join replaces the
## scene, so it never takes someone's spawns or edits, or the stage a lesson is using.
func _at_galaxy_join(radius: float) -> bool:
	if state.preset_key != "solar" or not _preset_clean or (lessons != null and lessons.active): return false
	if radius < OrreryCamera.MAX_REQUEST_RADIUS * (1.0 - 1e-9): return false
	var sun := state.body_named("Sun")
	return sun != null and state.follow_id == sun.id and absf(state.scene_scale - 1.0) < 1e-12

## The camera's direction from its target, in the current scene's frame.
func _view_direction() -> Vector3:
	return Vector3(sin(cam.theta) * cos(cam.phi), cos(cam.theta), sin(cam.theta) * sin(cam.phi))

func _look_from(d: Vector3) -> void:
	var u := d.normalized()
	cam.theta = acos(clampf(u.y, -1.0, 1.0))
	cam.phi = atan2(u.z, u.x)

## Out of the Solar System into the Galaxy at the Sun: the same direction, the same 20 000 AU.
func join_galaxy() -> void:
	var d := _view_direction()
	var up := cam_basis.y
	if not load_preset("gal_milkyway"): return
	galaxy.frame("sun")
	if not galaxy.follow_sun: return
	var sun := galaxy.sun_basis()
	_look_from(GalaxyScene.solar_to_galaxy(d, sun))
	jump_cam_radius(GalaxyScene.JOIN_KPC)
	_match_roll(GalaxyScene.solar_to_galaxy(up, sun))

## From the Sun in the Galaxy into the Solar System, following the Sun from its widest view.
func join_solar() -> void:
	var d := GalaxyScene.galaxy_to_solar(_view_direction(), galaxy.sun_basis())
	var up := GalaxyScene.galaxy_to_solar(cam_basis.y, galaxy.sun_basis())
	if not load_preset("solar"): return
	var sun := state.body_named("Sun")
	if sun == null: return
	state.follow_id = sun.id
	state.focus_id = sun.id
	cam.target.set_v(sun.scene_pos.x, sun.scene_pos.y, sun.scene_pos.z)
	cam.offset.set_v(0, 0, 0)
	_look_from(d)
	jump_cam_radius(OrreryCamera.MAX_REQUEST_RADIUS)
	_match_roll(up)
	refresh_ui()

## The new scene's view turned about its line of sight to keep the old one's up, the turn
## then easing away (OrreryCamera.roll).
func _match_roll(up: Vector3) -> void:
	cam.roll = 0.0
	update_orbit_cam()
	cam.roll = OrreryCamera.roll_onto(cam_basis, up)
	update_orbit_cam()

func _stage_set_focus(n: String) -> void:
	var b := state.body_named(n)
	if b: set_follow(b)

func _stage_set_cam(o: Variant) -> bool:
	var error := OrreryCamera.request_error(o)
	if not error.is_empty():
		push_error("Course camera: " + error)
		return false
	if o.get("mode"): set_cam_mode(o.mode)
	cam.apply_request(o)
	if state.cam_mode == "orbit": update_orbit_cam()
	return true

func _stage_set_true_scale(on) -> void:
	if bool(on) != state.true_scale: set_true_scale(bool(on))

func _stage_set_sky(spec: Variant) -> bool:
	var error := SkyModel.request_error(spec)
	if not error.is_empty():
		push_error("Course sky: " + error)
		return false
	set_sky(preset_sky(U.merged(state.preset.get("sky", {}) if state.preset else {}, spec)))
	return true

func _stage_set_panel(id: String, open) -> void:
	# The cross-section is the one panel that is not just a box: see
	# open_cross_section. Everything else is a plain collapse.
	if id == "xsecPanel": open_cross_section(bool(open))
	else: set_panel_open(id, bool(open))

func _stage_flare(n: String) -> void:
	var b := state.body_named(n)
	if b == null:
		var st := get_stars()
		b = st[0] if not st.is_empty() else null
	if b == null or b.activity == null or b.activity.regions.is_empty(): return
	b.activity.ignite()
	if b.activity.flares.is_empty(): return
	# A real flare lasts hours and this one has to survive being looked at.
	b.activity.flares.back().duration = 0.15

func _stage_collapse(n: String) -> void:
	var b := state.body_named(n)
	if b: core_collapse(b)

# ---- local time. The observer's longitude is fixed to the home world's spin, so
# "daylight" means turning the planet. Noon is found by search because the local
# vertical carries the obliquity.
func set_local_time(when = "noon") -> void:
	var home := get_home()
	if home == null or home.viz == null or state.suns.is_empty(): return
	var sun: VisualCtx.Sun = state.suns[0]
	var g: Node3D = home.viz.group
	var q := g.global_transform.basis.get_rotation_quaternion()
	var sun_dir := (sun.pos_abs as DVec3).sub(home.scene_pos).to_v3().normalized()
	var cl := cos(observer.latitude); var sl := sin(observer.latitude)
	var best := -2.0; var noon := 0.0
	for i in 720:
		var phi := float(i) / 720.0 * TAU
		var up := q * Vector3(cl * cos(phi), sl, cl * sin(phi))
		var d := up.dot(sun_dir)
		if d > best:
			best = d; noon = phi
	# Fraction of a day, midnight = 0, noon = 0.5.
	var frac: float
	if when is float or when is int: frac = float(when)
	else: frac = {"midnight": 0.0, "dawn": 0.25, "noon": 0.5, "dusk": 0.75, "morning": 0.38}.get(when, 0.5)
	home.spin_phase = noon + (frac - 0.5) * TAU
	_observe(home)
	aim_at_brightest_sun()
	# ...and then look BESIDE it, and UP: the blue is a RATIO, and you only have
	# it while the path is still optically thin.
	observer.azimuth += 0.45
	observer.elevation = 0.34
	_observe(home)

# ANIMATION LOOP
## `history` keeps the flight's own presentation simulating while undrawn (plumes,
## smoke and its trail, the pad, the flight camera), so the first drawn frame after a
## fast-forward shows them as if every frame had been drawn. Without it a check skips
## those too. Presentation draws from the global generator and physics does not
## (Spaceflight.phase_rng), so skipping it cannot change a flight.
func set_drawn(on: bool, history := true) -> void:
	drawn = on
	flight.drawn = on
	flight.history = on or history

## Step one frame by hand at a fixed step, so a harness run is reproducible.
func frame(dt: float = 1.0 / 60.0) -> void:
	manual_dt = dt

func _process(real_dt: float) -> void:
	update_fps(real_dt)
	_watch_frame(real_dt)
	# Cap dt at 50 ms: a slow machine runs the sim slow rather than jumping.
	var dt: float = float(manual_dt) if manual_dt != null else minf(real_dt, 0.05)
	manual_dt = null
	# 1.0/60.0 exactly, as SIM.frame(1 / 60): "0.0166666667" is 1e-11 off, which
	# a flight at 10⁶× warp turns into whole seconds of MET.
	if _cmd.has("out"): dt = float(_cmd.dt) if _cmd.has("dt") else 1.0 / 60.0
	# A fast-forward steps the stage itself; it awaits frames only to keep the window alive.
	if _ff_running: return
	# A scenario jump owns the flight until it hands over; `frames=` count from there.
	if scenario_jump != null or _scenario_pending: return
	# Developer single-step: one frame unpaused.
	if _dev_steps > 0:
		_dev_steps -= 1
		state.paused = false
		animate(dt)
		state.paused = true
	else:
		animate(dt)
	_shot_tick()

func update_fps(real_dt: float) -> void:
	if at_start or real_dt <= 0.0: return
	fps_count += 1
	fps_time += real_dt
	if fps_time >= 0.5:
		hud.set_text("fps", str(int(U.jround(float(fps_count) / fps_time))))
		fps_count = 0
		fps_time = 0.0

# ---- command-line screenshot mode:
#   Godot --path . -- preset=vega band=5 frames=60 dt=0.0166 hud=0 \
#         eval=<method>[,<method>...] out=/abs/shot.png [shot3d=1]
#         focus=<body> truescale=1 cammode=surface|free localtime=noon
#         timescale=<yr/s> paused=1 panel=<id>[,<id>] closed=<id>[,<id>]
#         mode=flight craft=<key> program=<name> ff=alt:<m>|t:<s>|event:<text>
#         mode=observatory site=<key> date=YYYY-MM-DDTHH:MM look=<az>,<alt> rate=<key>
#         view=lines,names,bounds|none
# Runs `frames` fixed steps, writes the root viewport (`hud=0` hides the HUD,
# `shot3d=1` writes the 3D frame alone) and quits. `ff=` first steps undrawn to that
# point (see _fast_forward); `frames` then counts the drawn frames that settle it.
const DEVELOPMENT_CHECKS := ["_preset_check", "_leak_check", "_soak_check", "_shutdown_check"]

func _run_eval(method: String) -> bool:
	if DEVELOPMENT_CHECKS.has(method):
		var path := "res://tools/runtime_checks.gd"
		if not ResourceLoader.exists(path):
			printerr("Development checks are unavailable in this export: ", method)
			return false
		var script := load(path) as Script
		if script == null or not script.can_instantiate():
			printerr("Cannot load development checks: ", method)
			return false
		# Retain the check owner until its asynchronous method finishes.
		var checks: RefCounted = script.new(self)
		await checks.call(method)
	elif has_method(method):
		await call(method)
	else:
		printerr("Unknown eval method: ", method)
		return false
	return true

static func _save_shot(img: Image, out: String) -> void:
	if out.ends_with(".webp"): img.save_webp(out, true, 0.88)
	else: img.save_png(out)

var _shot_frame := 0
func _shot_tick() -> void:
	if not _cmd.has("out"):
		# `eval=` still runs without a screenshot (e.g. eval=_preset_check)
		if _shot_frame == 0 and _cmd.has("eval"):
			_shot_frame = 1
			for m in String(_cmd.eval).split(",", false):
				if not (await _run_eval(m)):
					get_tree().quit(1)
					return
		return
	_shot_frame += 1
	if _shot_frame == 1:
		if _cmd.has("band"): set_band(int(_cmd.band))
		if _cmd.get("hud", "1") == "0": set_hud_hidden(true); hud.toast("", 1)
		if _cmd.get("truescale", "0") == "1": set_true_scale(true)
		if _cmd.has("focus"): _stage_set_focus(String(_cmd.focus))
		if _cmd.has("cammode"): set_cam_mode(String(_cmd.cammode))
		if _cmd.has("localtime"): set_local_time(String(_cmd.localtime))
		if (_cmd.has("padaz") or _cmd.has("padel")) and flight.active:
			flight.pad_orbit(deg_to_rad(float(_cmd.get("padaz", "0"))),
				float(_cmd.get("padel", "0")), 1.0)
		if _cmd.has("timescale"): set_time_scale(float(_cmd.timescale))
		# The galactic scene: `galframe=whole|face|edge|sun|centre`, `galt=<Myr>` steps its
		# tracers that far first (undrawn), `galrate=<Myr/s>`, `galhide=<layers>`, `galexposure=<factor>`.
		if galaxy.active:
			galaxy.wait_tracers()
			if _cmd.has("galframe"): galaxy.frame(String(_cmd.galframe))
			# `gallandmark=<id>` flies to a landmark (GalLandmarks) and shows its card.
			if _cmd.has("gallandmark"): galaxy.fly(String(_cmd.gallandmark))
			if _cmd.has("galrate"): galaxy.set_rate(float(_cmd.galrate))
			# `galhide=tracers,stars,glow,photo` leaves layers out of an evidence frame.
			for l in String(_cmd.get("galhide", "")).split(",", false): _on_galaxy_action("layer", l)
			if _cmd.has("galexposure"): _on_slider("galExposure", U.log10(float(_cmd.galexposure)))
			if _cmd.has("galt") and galaxy.tracers != null:
				galaxy.tracers.step(int(round(float(_cmd.galt) / GalTracers.DT)))
				galaxy.t_myr = galaxy.tracers.t
		if _cmd.get("paused", "0") == "1": state.paused = true
		# Through the stage's panel verb, so `panel=xsecPanel` opens on the focused body.
		if _cmd.has("panel"):
			for pid in String(_cmd.panel).split(",", false): _stage_set_panel(pid, true)
		if _cmd.has("closed"):
			for pid in String(_cmd.closed).split(",", false): _stage_set_panel(pid, false)
		for m in String(_cmd.get("eval", "")).split(",", false):
			if not (await _run_eval(m)):
				get_tree().quit(1)
				return
		if (_cmd.has("program") or _cmd.has("ff")) and not await _ff_flight():
			get_tree().quit(1)
			return
		if _cmd.has("ff") and not await _fast_forward(String(_cmd.ff)):
			get_tree().quit(1)
			return
	if _shot_frame != int(_cmd.get("frames", "30")): return
	if _cmd.get("sunview", "0") == "1" and flight.active:
		var toward_sun: Vector3 = flight.local.sky_mat.get_shader_parameter("uSunDir")
		pipe.local_cam.transform = Transform3D(Basis.looking_at(toward_sun, Vector3.UP), Vector3.ZERO)
	var out := String(_cmd.out)
	if _cmd.get("shot3d", "0") == "1":
		pipe.capture_next(func(img: Image):
			_save_shot(img, out)
			print("main: saved ", out)
			get_tree().quit())
	else:
		await RenderingServer.frame_post_draw
		_save_shot(get_viewport().get_texture().get_image(), out)
		print("main: saved ", out)
		get_tree().quit()

var _ff_running := false
const FF_CAP := 216000    # an hour of flight at 1×

## The vehicle `mode=flight` is putting on the pad (its model loads first), running
## `program=` when given. True when there is one, or when no flight was asked for.
func _ff_flight() -> bool:
	if _cmd.get("mode", "") != "flight": return true
	_ff_running = true
	for i in 600:
		if flight.active and flight.vessel != null: break
		await get_tree().process_frame
	_ff_running = false
	if not flight.active or flight.vessel == null:
		printerr("main: no vehicle for the shot")
		return false
	if _cmd.has("program"): flight.run_program(String(_cmd.program))
	return true

## `ff=alt:<m>` until the vehicle crosses that altitude, `ff=t:<s>` until that long after
## liftoff (in flight) or that much stage time, `ff=event:<text>` until a vehicle event
## containing it (`staging` matches separations). Steps undrawn with the flight's history
## kept (set_drawn), so smoke, trail and pad are as if drawn throughout.
func _fast_forward(spec: String) -> bool:
	var kv := spec.split(":", true, 1)
	var kind := kv[0]
	var arg := kv[1] if kv.size() > 1 else ""
	var v: Vessel = flight.vessel if flight.active else null
	if not ["alt", "t", "event"].has(kind) or arg == "" or (kind != "t" and v == null):
		printerr("main: ff=%s needs alt:<m>, t:<s> or event:<text>, and alt/event a flight" % spec)
		return false
	var want := "separation" if arg.to_lower() == "staging" else arg.to_lower()
	var side := signf(v.altitude() - float(arg)) if kind == "alt" else 0.0
	var seen: int = v.events.size() if v != null else 0
	var dt := float(_cmd.dt) if _cmd.has("dt") else 1.0 / 60.0
	var t := 0.0
	var frames := 0
	var hit := false
	_ff_running = true
	set_drawn(false)
	while frames < FF_CAP and not hit:
		animate(dt)
		frames += 1
		t += dt
		if v != null and (not flight.active or flight.vessel != v): break
		match kind:
			"alt": hit = signf(v.altitude() - float(arg)) != side
			"t": hit = (v.met - v.t0 >= float(arg) and v.phase != Vessel.PHASE.PRELAUNCH) if v != null else t >= float(arg)
			"event":
				while seen < v.events.size() and not hit:
					hit = str(v.events[seen].msg).to_lower().contains(want)
					seen += 1
		if frames % 600 == 0: await get_tree().process_frame
	set_drawn(true)
	_ff_running = false
	if not hit:
		printerr("main: ff=%s not reached in %d frames" % [spec, frames])
		return false
	print("main: ff=%s reached after %d frames%s" % [spec, frames,
		" at %s km, T+%s s" % [U.fixed(v.altitude() / 1000.0, 2), U.fixed(v.met - v.t0, 1)] if v != null else ""])
	return true

func animate(dt: float) -> void:
	if voyager_replay != null:
		voyager_replay.advance(dt)
		if voyager_replay.inspecting:
			model_view.update(dt)
			pipe.set_mode(RenderPipeline.Mode.MODEL)
			pipe.prepare_frame(null, state.time)
		return
	if at_start:
		# Between shots (or with no reel) the title is the bare sky.
		if not title_reel.update(dt):
			pipe.prepare_frame(null, state.time)
			return
	var sim_dt := 0.0 if state.paused or _loading else dt * state.speed * state.time_scale
	state.time += dt
	events.step(dt)
	if events.drives_frame():
		# An event's own scene, in place of the orrery's.
		events.frame(dt)
		return
	if expedition.drives_frame():
		expedition.frame(dt)
		update_hud(dt)
		return

	var sim_stepped := 0.0
	if flight.active:
		var coordinate_seconds := step_flight(dt)
		sim_stepped = coordinate_seconds / Rocketry.YR_S
		flight.finish_frame(dt, coordinate_seconds)
	elif galaxy.active:
		# Its own clock in Myr; the orrery's years do not move.
		galaxy.step(dt)
	else:
		sim_stepped = step_physics(sim_dt)
	run_pending_collapse()
	painter.update(sim_stepped)
	pipe.postfx.set_scene_temp(scene_max_temp())

	if expedition.active: expedition.attend(dt)
	# ---- spaceflight. It owns the camera while it is active, so this runs
	# before the orrery's own camera update and that update is skipped.
	if flight.active:
		if flight.vessel != null and state.cam_mode != "flight": set_cam_mode("flight")
		# Relativistic aberration and Doppler of the star field, from the ship's
		# own velocity. Zero except in interstellar cruise, where it is the view.
		if drawn: apply_sky_boost_all(flight.boost)

	# camera follow / movement — BEFORE anything is placed (floating origin)
	var home := get_home()
	var reel_cam := at_start and title_reel.drives_camera()
	if reel_cam:
		title_reel.place_camera(dt)
	elif state.cam_mode == "flight":
		pass    # the flight pass has already placed it (flight.update)
	elif state.cam_mode == "surface" and home:
		_observe(home)
	elif state.cam_mode == "free":
		cam_basis = cam.update_free(dt, controls, keys)
	else:
		if state.follow_id != null:
			var fb := state.body_by_id(state.follow_id)
			if fb: cam.track_follow(fb, dt)
		cam.ease_radius(dt)
		cam.ease_roll(dt)
		update_orbit_cam()

	if state.cam_mode != "surface" and state.cam_mode != "flight" and not reel_cam:
		cam_near = cam.near_plane(state.bodies, state.cam_mode == "free", cam_near)
	_apply_camera()

	# ---- place everything relative to the camera (the floating origin)
	update_suns()
	var holes := []
	for h in get_holes(): holes.append(VisualCtx.Hole.of(h, h.scene_pos.rel_v3(cam_pos)))
	var ctx := VisualCtx.new()
	ctx.holes = holes; ctx.camera = pipe.scene_cam; ctx.cam_pos = cam_pos; ctx.time = state.time
	ctx.scene_scale = state.scene_scale; ctx.sim_dt = sim_stepped; ctx.suns = state.suns
	ctx.bodies = state.bodies; ctx.viewport_h = float(pipe.view_size.y)
	ctx.near = Neighbours.new(state.bodies)
	ctx.visible_band = state.band == Spectrum.VISIBLE_BAND
	var vis_dt := 0.0 if state.paused else dt
	if not drawn: _held_dt += vis_dt
	else:
		vis_dt += _held_dt
		_held_dt = 0.0
	for b in state.bodies:
		if b.type == "bh":
			b.rs_scene = _hole_render_radius(b)
			b.radius_scene = b.rs_scene
		if b.viz != null and drawn:
			b.viz.group.position = b.scene_pos.rel_v3(cam_pos)
			b.viz.update(vis_dt, ctx)
		elif not drawn and b.activity != null:
			# A star's visual steps its activity, whose flares the climate reads.
			b.activity.step(sim_stepped)
		apply_size_ease(b, dt)
	# Structural limits, on anything whose mass moved this frame. An event changes a mass
	# or the body list, and the next search needs an index of what is left.
	var near := ctx.near
	for b: Body in state.bodies.duplicate():
		var count := state.bodies.size()
		var mass := b.mass
		check_structural_limits(b, near)
		if state.bodies.size() != count or b.mass != mass: near = Neighbours.new(state.bodies)

	# Sample after this frame's camera and body updates: a photometer's line of
	# sight must match the image rather than lag a camera move by one frame.
	if lessons: lessons.update(dt)

	# ---- trails and painted swarms follow the floating origin
	for b in state.bodies:
		if b.trail != null and drawn:
			b.trail.update(b, cam_pos)
	if drawn: painter.place(cam_pos)

	# ---- point-source markers. Not in surface view: the sky pass draws the suns
	# itself, with real angular radii and atmospheric scattering.
	var lamp: Body = state.suns[0].body if not state.suns.is_empty() else null
	for b in state.bodies:
		if b.marker == null or not drawn: continue
		# The Observatory keeps the planets' markers: at true scale they are points. The Moon
		# never is, and a point would hide its phase.
		if state.cam_mode == "surface" and not ((observatory.active or showcase.visit != null) and b != home and b.type != "star" and b.name != "Moon"):
			b.marker.mesh.visible = false
			continue
		# The observer in AU: the camera's offset from the body, unscaled.
		var obs: DVec3 = b.pos.add(cam_pos.sub(b.scene_pos).scaled(1.0 / state.scene_scale))
		b.marker.magnitude = Marker.apparent_magnitude(b, obs, lamp)
		# (b.size_k) — during an edit the mesh is mid-glide, so the marker has to
		# hand over at the size actually being drawn or it pops.
		b.marker.update(pipe.scene_cam, b.scene_pos.rel_v3(cam_pos),
			maxf(b.radius_scene, b.rs_scene) * b.size_k, float(pipe.view_size.y), b.id == state.focus_id, observatory.active)
		# An eye open for sunlit ground sees no planet as a point.
		if expedition.walk != null and flight.sky_gain < 0.05 and b.type != "star": b.marker.mesh.visible = false

	# flashes
	for i in range(flashes.size() - 1, -1, -1):
		var fl = flashes[i]
		fl.flash.node.position = (fl.abs as DVec3).rel_v3(cam_pos)
		if not fl.flash.step(dt):
			fl.flash.kill()
			flashes.remove_at(i)
	if not drawn:
		_lens_time += sim_stepped
		return

	# mesh wells — recenter the slab under the camera's focus so fast/distant
	# bodies never wander off it
	var mc: DVec3 = cam_pos if state.cam_mode == "free" else cam.target
	spacetime_mesh.update(state.bodies, mc.x, mc.z, sim_stepped, cam_pos,
		Vector2(pipe.view_size), cam_fov)

	# ---- model viewer: a studio, not a view of the universe — the whole frame
	if model_open:
		model_view.update(dt)
		if hangar_open and not _hangar_launching and hangar.is_loading() and not model_view.is_loading_model():
			hangar.set_loading("")
		pipe.set_mode(RenderPipeline.Mode.MODEL)
		pipe.prepare_frame(null, state.time)
		update_hud(dt)
		return

	# lensing
	var use_lens: bool = state.show_lens and not holes.is_empty()
	var lens_params = null
	if use_lens:
		var n := mini(holes.size(), LensPass.MAX_HOLES)
		var hp := []
		for i in n: hp.append({"pos": holes[i].pos_rel, "rs": holes[i].rs_scene,
			"spin": float(holes[i].body.structure.get("spin", 0.0))})
		lens_params = {
			"holes": hp, "basis": cam_basis, "fov": deg_to_rad(cam_fov),
			"aspect": float(pipe.render_size.x) / float(pipe.render_size.y),
			"time": _lens_time + sim_stepped, "disc_intensity": state.disc_intensity,
			"disc_temp": state.disc_temp,
			# True peak disc temperature, for the multi-wavelength imaging.
			"disc_tpeak_phys": Derive.disc_peak_temp(holes[0].mass, float(holes[0].body.structure.get("spin", 0.0))),
			"disc_outer": float(state.preset.get("discOuter", 15.0)) if state.preset else 15.0,
		}
	_lens_time += sim_stepped

	# The footprint reference tracks the current fov (it recovers magnification).
	SkyModel.update_pix_angle(pipe.sky_materials, deg_to_rad(cam_fov), float(pipe.render_size.y))
	if bright_stars != null:
		# Visible light only: the catalogue holds V magnitudes, not other bands.
		var vis := SkyModel._band == Spectrum.VISIBLE_BAND
		bright_stars.node.visible = drawn and vis
		bright_stars.update(deg_to_rad(cam_fov), Vector2(pipe.render_size), SkyModel.star_gain())
		SkyModel._set_all(pipe.sky_materials, "uFirstTier", BrightStars.catalogue_tiers() if vis else 0)

	# ---- surface view: the sky composite runs over the scene, the home world is
	# hidden (we are standing on it) and so is the spacetime slab
	if state.cam_mode == "surface" and home:
		if observatory.local_pass() or showcase.local_pass(): pipe.surface_pass = null
		else:
			_surface_frame(home, dt)
			pipe.surface_pass = sky_pass
		# From a spacecraft the home world is the largest thing in the sky.
		home.viz.group.visible = observatory.active and observatory.in_space()
		spacetime_mesh.node.visible = false
	else:
		pipe.surface_pass = null
		if home and home.viz: home.viz.group.visible = true
		spacetime_mesh.node.visible = state.show_mesh and not (state.cam_mode == "flight" and flight.active) and not showcase.active

	observatory.update(dt)
	showcase.update(dt, sim_stepped)
	var local_pass: bool = (state.cam_mode == "flight" and flight.active) or (at_start and title_reel.local_overlay) or observatory.local_pass() or showcase.local_pass()
	pipe.set_mode(RenderPipeline.Mode.FLIGHT if local_pass else RenderPipeline.Mode.ORRERY)
	galaxy.update(dt)
	pipe.prepare_frame(lens_params, state.time)
	update_hud(dt)

var _lens_time := 0.0

## One frame of flight physics: the vessel, its guidance and the world under it, as
## animate() runs it and a scenario's fast-forward replays it undrawn. Returns the
## accepted coordinate seconds.
func step_flight(dt: float) -> float:
	state.last_steps = 0
	state.last_resolution_limited = false
	var coordinate_seconds: float = flight.update(dt, state.time, _advance_flight_world)
	var stepped := coordinate_seconds / Rocketry.YR_S
	_commit_positions(stepped > 0.0)
	_step_climate(stepped)
	return coordinate_seconds

func _apply_camera() -> void:
	var c := pipe.scene_cam
	c.transform = Transform3D(cam_basis, Vector3.ZERO)
	c.fov = cam_fov
	RenderPipeline.set_scene_clip(c, cam_near)

## The surface view's per-frame block: sun directions, eye adaptation, climate sky.
func _surface_frame(_home: Body, dt: float) -> void:
	var home := get_home()
	sky_pass.update_frame(observer, pipe.scene_cam, state.suns, home.climate if home != null else null, dt,
		float(pipe.render_size.x) / float(pipe.render_size.y))
	state.exposure = sky_pass.exposure

## Stand on the home world: the observer sets the camera's orientation, fov and
## near plane, and its eye (a DVec3) becomes the floating origin.
func _observe(home: Body) -> void:
	if observatory.active: observatory.place(observer, home, pipe.scene_cam)
	elif showcase.visit != null: showcase.visit.place(observer, home, pipe.scene_cam)
	else: observer.update(home, pipe.scene_cam)
	cam_pos.copy_from(observer.eye)
	cam_basis = pipe.scene_cam.transform.basis
	cam_fov = pipe.scene_cam.fov
	cam_near = pipe.scene_cam.near
