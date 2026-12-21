extends SceneTree

# Capture the same instant from pole to pole. See README for the runner command.
# Each lens gives the host preset, distance in kpc, vertical field in degrees and
# fixed eye adaptation. A neighbour's camera turns about that neighbour's axes.
const LENSES := {
	"m51": ["m51", 460.0, 2.8, 3.83],
	"ngc5195": ["m51", 21.0, 30.0, 3.83],
	"m104": ["m104", 100.0, 13.0, 0.45],
	"m87": ["m87", 23.0, 50.0, 1.13],
	"milkyway": ["milkyway", 60.0, 40.0, 5.0],
	"m31": ["milkyway", 126.0, 26.0, 3.76],
	"m33": ["milkyway", 48.0, 24.0, 4.65],
	"lmc": ["milkyway", 18.0, 40.0, 4.68],
	"smc": ["milkyway", 13.0, 38.0, 4.72],
	"antennae": ["antennae", 147.0, 50.0, 1.0],
	"pro_retro": ["pro_retro", 112.0, 50.0, 1.0],
	"mw_m31": ["mw_m31", 133.0, 50.0, 1.0],
}
const EPOCH_MYR := {"antennae": 408.5, "pro_retro": 265.0, "mw_m31": 4130.0}
# Only the optical inverse fits accept residual correction passes.
const CALIBRATABLE := ["m51", "ngc5195", "m31", "m33", "smc", "lmc"]
var stage: Node
var calibration := false

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	calibration = args.size() >= 2 and args[1] == "calibrate"
	if args.size() < 2 or not args[0].is_absolute_path() or (not calibration and (not args[1].is_valid_int() or int(args[1]) < 2)):
		printerr("Expected absolute output directory, frame count >= 2 or calibrate, and optional galaxy keys")
		quit(1)
		return
	for key in args.slice(2):
		if not LENSES.has(key) or (calibration and key not in CALIBRATABLE):
			printerr("Unknown galaxy ", key)
			quit(1)
			return
	var path := args[0]
	if not RDU.available() or DirAccess.make_dir_recursive_absolute(path) != OK:
		printerr("Need a rendering device and a writable output directory")
		quit(1)
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	stage = load("res://main.tscn").instantiate()
	stage._cmd["settings"] = "default"
	root.add_child(stage)
	await process_frame
	stage.set_process(false)
	stage._start("sandbox")
	stage.lessons.store = ""
	stage.set_hud_hidden(true)
	stage.hud.toast("", 1)
	await create_timer(0.45).timeout
	var host := ""
	var ok := true
	for key in LENSES:
		if args.size() > 2 and not args.slice(2).has(key): continue
		if calibration and key not in CALIBRATABLE: continue
		var lens: Array = LENSES[key]
		if host != lens[0]:
			host = lens[0]
			stage.load_preset("gal_" + host)
			stage.galaxy.wait_tracers()
			stage.state.paused = true
		if not await capture(key, lens, path, 1 if calibration else int(args[1])):
			printerr("Capture failed for ", key)
			ok = false
			break
		print("Captured ", key, " for calibration" if calibration else " from %s directions" % args[1])
	stage.leave_galaxy()
	stage.queue_free()
	await process_frame
	quit(0 if ok else 1)

func advance(g: GalaxyScene, epoch: float) -> bool:
	var e := g.encounter
	while e.time() < epoch - 1e-6:
		var before := e.time()
		e.step(roundi(minf(epoch - before, 10.0) / e.dt()))
		if e.time() <= before or (e.is_live() and e.live.failed): return false
	g._enc_snapshot()
	# Track the interacting pair when the third galaxy is well outside the frame.
	if e.count() == 3:
		g._enc_centre.copy_from(DVec3.from_v3((e.centre(0) + e.centre(1)) * 0.5))
	return absf(e.time() - epoch) < 1e-6

func capture(key: String, lens: Array, path: String, count: int) -> bool:
	var g: GalaxyScene = stage.galaxy
	if EPOCH_MYR.has(key) and not advance(g, EPOCH_MYR[key]): return false
	g.frame("whole")
	var basis := Basis.IDENTITY
	var found := key == String(lens[0])
	for nb in g.neighbours:
		nb.hide = nb.key != key
		nb.visual.group.visible = not nb.hide
		if not nb.hide:
			stage.cam.target.copy_from(nb.centre)
			basis = nb.basis
			found = true
	if not found: return false
	if g._lm_layer != null: g._lm_layer.hide()
	if g.visual != null:
		g.visual.group.visible = key == String(lens[0])
		g.visual.adapt_enabled = false
		g.visual.adaptation = lens[3]
	stage.jump_cam_radius(lens[1])
	stage.cam_fov = lens[2]
	# In calibration the camera's right axis is the line of nodes. Record
	# the actual lens for the offline luminosity fit, including any FOV clamp.
	var inclination := 0.0
	if calibration:
		var sky: Dictionary = GalModels.LOCAL_GROUP.get(key, GalModels.TYPES.get(key, {}))
		inclination = deg_to_rad(float(sky.i))
		var framing: Array = GalaxyScene.PORTRAITS.get(key, [lens[1], lens[2]])
		stage.jump_cam_radius(framing[0])
		stage.cam_fov = framing[1]
	for i in count:
		var fraction := 0.5 if calibration else float(i) / float(count - 1)
		# Avoid the singular look-at basis at either pole.
		var angle := inclination if calibration else lerpf(0.015, PI - 0.015, fraction)
		var az := PI * 0.5 + (fraction - 0.5) * 0.60
		var radial := Vector3(cos(az), 0.0, sin(az))
		var v := basis * (sin(angle) * radial + cos(angle) * Vector3.UP)
		var up := basis * (sin(angle) * Vector3.UP - cos(angle) * radial)
		stage.cam.theta = acos(clampf(v.y, -1.0, 1.0))
		stage.cam.phi = atan2(v.z, v.x)
		stage.cam.roll = OrreryCamera.roll_onto(Basis.looking_at(-v, Vector3.UP), up)
		for j in (6 if i == 0 else 1):
			stage.animate(0.0)
			# A covered macOS window may never present the next frame.
			RenderingServer.force_draw(true, 1.0 / 60.0)
			await process_frame
		var img := root.get_texture().get_image()
		if calibration:
			var info := FileAccess.open(path.path_join(key + ".json"), FileAccess.WRITE)
			if info == null: return false
			info.store_string(JSON.stringify([stage.cam.radius, stage.cam_fov]))
			return img.save_png(path.path_join(key + ".png")) == OK
		if img.save_jpg(path.path_join("%s-%03d.jpg" % [key, i]), 0.94) != OK: return false
	return true
