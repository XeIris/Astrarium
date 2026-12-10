extends Node

# GROUND LOOK CHECK: the drawn ground at a landing against its CPU half (docs/physics/surface.md#the-ground-close-up).
# Windowed, because it judges the frame: the LM lands on the Moon under a low Sun, and every sampled pixel's
# ground point is found by marching its view ray over the site's triangles. Where SurfaceShadow says the
# Sun is hidden, the frame must be dark, and where it says the Sun is clear, lit; the LM's own shadow
# falls where the Sun's ray from it meets the ground. Fails on any SHADER ERROR the run raises.
#   Godot --path . --resolution 1280x720 res://tools/groundlookcheck.tscn -- [out=/abs/frame.png] [hour=-80]

const SAMPLES_X := 96
const SAMPLES_Y := 60

var main: Node
var args := {}
var failures := 0
var checks := 0

func check(what: String, ok: bool) -> void:
	checks += 1
	if ok: print("GROUNDLOOKCHECK ok   ", what)
	else:
		failures += 1
		printerr("GROUNDLOOKCHECK FAIL ", what)

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	PlanetMaps.synchronous = true
	main = Node.new()
	main.name = "Main"
	main.set_script(load("res://main.gd"))
	add_child(main)
	main.set_process(false)
	for i in 4: await get_tree().process_frame
	main.set_hud_hidden(true)
	await _run()
	print("GROUNDLOOKCHECK DONE checks=%d failures=%d" % [checks, failures])
	get_tree().quit(1 if failures > 0 else 0)

func _run() -> void:
	# Where the descent lands unturned, then turned to land at `hour` from noon.
	var trial := await _land(0.0)
	if trial.is_empty(): return
	var turn := wrapf(float(trial.sun_lon) + deg_to_rad(float(args.get("hour", "-80"))) - float(trial.land_lon), -PI, PI)
	var run := await _land(turn)
	if run.is_empty(): return
	var f: Spaceflight = main.flight
	var site: SurfaceSite = f.ground_site
	check("the surveyed site is drawn", site != null and site.built)
	if site == null: return
	f.fly_cam.state.userAimed = true
	f.fly_cam.state.pitch = 0.35
	f.fly_cam.state.dist = 9.0
	var yaw := await _shaded_yaw(f, site)
	f.fly_cam.state.yaw = yaw
	for k in 30: await _frame()
	check("a RenderingDevice is available for GPU terrain shadow checks", RDU.available())
	if RDU.available():
		check("GPU terrain shadow map is active and dispatched",
			site._shadow_gpu != null and site._shadow_gpu.dispatched and float(site._mat.get_shader_parameter("uShadowMap")) > 0.5)
		if site._shadow_gpu != null and site._shadow_gpu.dispatched:
			var raw := site._shadow_gpu.read_back_near()
			var res := SurfaceShadowGPU.RES
			var sun_dir: Vector3 = site._mat.get_shader_parameter("uSunDir")
			var sun_ang := float(site._mat.get_shader_parameter("uSunAng"))
			var s_grids: Array = site.relief.grids
			var near_half := float((s_grids[0] as Dictionary).half)
			var far_half := float((s_grids[1] as Dictionary).half)
			var s_top := float(site._mat.get_shader_parameter("uTop"))
			var s_R: float = site.relief.radius_m
			var max_err := 0.0
			var mean_err := 0.0
			var n_cmp := 0
			var n_shadow := 0
			if raw.size() == res * res:
				for iy in range(16, res - 16, 22):
					for ix in range(16, res - 16, 22):
						var en := (Vector2(ix, iy) / float(res - 1) * 2.0 - Vector2.ONE) * near_half
						var cpu_v := SurfaceShadow.visibility(s_grids, en.x, en.y, 0.0, sun_dir, sun_ang, s_R, s_top)
						var gpu_v := float(raw[iy * res + ix]) / 255.0
						var err := absf(gpu_v - cpu_v)
						max_err = maxf(max_err, err)
						mean_err += err
						n_cmp += 1
						if cpu_v < 0.2: n_shadow += 1
			mean_err /= maxf(float(n_cmp), 1.0)
			check("GPU terrain shadow map matches SurfaceShadow.visibility texel for texel (mean %s, max %s, %d shadowed of %d)" % [
				U.fixed(mean_err, 4), U.fixed(max_err, 3), n_shadow, n_cmp],
				raw.size() == res * res and n_cmp >= 200 and n_shadow >= 5 and mean_err < 0.02 and max_err < 0.15)
			# Far-grid border texels (|en| == far_half) must evaluate true ground height, never a black -1e9 border.
			var raw_far := site._shadow_gpu.read_back_far()
			var border_lit := 0
			var border_n := 0
			if raw_far.size() == res * res:
				for idx in range(8, res - 8, 16):
					for pt in [Vector2i(0, idx), Vector2i(res - 1, idx), Vector2i(idx, 0), Vector2i(idx, res - 1)]:
						var gv := float(raw_far[pt.y * res + pt.x]) / 255.0
						border_n += 1
						if gv > 0.5: border_lit += 1
			check("far GPU shadow map borders remain lit rather than blacking out (%d/%d lit)" % [border_lit, border_n],
				raw_far.size() == res * res and border_n >= 40 and border_lit > border_n / 2)
	# Drawn now, not whenever the window manager next lets an unfocused window draw.
	RenderingServer.force_draw(true, 1.0 / 60.0)
	var img := get_viewport().get_texture().get_image()
	if args.has("out"): img.save_png(str(args.out))
	var cam: Camera3D = f.local.camera
	var inv := site.group.global_transform.affine_inverse()
	var sun: Vector3 = site._mat.get_shader_parameter("uSunDir")
	var ang := float(site._mat.get_shader_parameter("uSunAng"))
	var grids: Array = site.relief.grids
	var R: float = site.relief.radius_m
	var top := float(site._mat.get_shader_parameter("uTop"))
	var craft: Vector3 = inv * f.craft.group.global_position
	var vp_size := Vector2(cam.get_viewport().get_visible_rect().size)
	var im_size := Vector2(img.get_width(), img.get_height())
	# Each sample's class at the CPU's march: 1 lit, 0 dark, −1 unjudged (sky, the LM and its shadow's
	# path, a penumbra). Only a sample whose four neighbours share its class is judged, so a shadow's edge
	# a pixel away from where the march puts it is not counted against either.
	var cls := PackedInt32Array()
	cls.resize(SAMPLES_X * SAMPLES_Y)
	cls.fill(-1)
	var lum := PackedFloat32Array()
	lum.resize(SAMPLES_X * SAMPLES_Y)
	var o: Vector3 = inv * cam.global_position
	for sy in SAMPLES_Y:
		for sx in SAMPLES_X:
			var px := Vector2((sx + 0.5) / SAMPLES_X, 0.12 + 0.88 * (sy + 0.5) / SAMPLES_Y) * vp_size
			var d: Vector3 = (inv.basis * cam.project_ray_normal(px)).normalized()
			var hit = _hit(grids, o, d, R)
			if hit == null: continue
			var p: Vector3 = hit
			if p.distance_to(craft) < 12.0 or _toward(p, craft, sun) < 8.0: continue
			var vis := SurfaceShadow.visibility(grids, -p.x, p.z, p.y, sun, ang, R, top)
			if vis > 0.05 and vis < 0.95: continue
			var k := sy * SAMPLES_X + sx
			cls[k] = 1 if vis >= 0.95 else 0
			lum[k] = _lum(img, Vector2i((px / vp_size * im_size).round()))
	# Only a sample whose four neighbours share its class is judged, and a shadowed one against the lit
	# ground around it (within 6 samples): how bright lit ground is varies across the frame with its
	# incidence and distance, and a shadow is darker than its own surroundings, not than a number.
	var lit := []
	var dark := []
	var dark_ok := 0
	var contrast := []
	for sy in range(1, SAMPLES_Y - 1):
		for sx in range(1, SAMPLES_X - 1):
			var k := sy * SAMPLES_X + sx
			var c := cls[k]
			if c < 0 or cls[k - 1] != c or cls[k + 1] != c or cls[k - SAMPLES_X] != c or cls[k + SAMPLES_X] != c: continue
			if c == 1:
				lit.append(lum[k])
				continue
			dark.append(lum[k])
			var around := []
			for dy in range(-6, 7):
				for dx in range(-6, 7):
					var x := sx + dx
					var y := sy + dy
					if x < 0 or y < 0 or x >= SAMPLES_X or y >= SAMPLES_Y: continue
					if cls[y * SAMPLES_X + x] == 1: around.append(lum[y * SAMPLES_X + x])
			if around.size() < 8: continue
			around.sort()
			var local_lit: float = around[around.size() / 2]
			contrast.append(lum[k] / maxf(local_lit, 1e-6))
			if lum[k] < 0.5 * local_lit: dark_ok += 1
	check("the march finds lit and shadowed ground in the frame (%d lit, %d dark, %d with lit ground beside them)" % [lit.size(), dark.size(), contrast.size()],
		lit.size() >= 40 and contrast.size() >= 12)
	if lit.size() < 40 or contrast.size() < 12: return
	lit.sort()
	contrast.sort()
	var lit_med: float = lit[lit.size() / 2]
	check("where the CPU's march hides the Sun the frame is darker than the lit ground beside it: median %s of it, and under half at %d of %d" % [
		U.fixed(contrast[contrast.size() / 2], 2), dark_ok, contrast.size()],
		contrast[contrast.size() / 2] < 0.35 and dark_ok >= 0.75 * contrast.size())
	# The LM's shadow: from its middle along the Sun's ray back to the ground.
	var mid := craft + Vector3(0.0, 2.5, 0.0)
	var foot = _hit(grids, mid, -sun.normalized(), R)
	check("the LM's shadow meets the ground", foot != null)
	if foot == null: return
	var world: Vector3 = site.group.global_transform * (foot as Vector3)
	if cam.is_position_behind(world):
		check("the LM's shadow is in the frame", false)
		return
	var spx := cam.unproject_position(world)
	var spot := _lum(img, Vector2i((spx / vp_size * im_size).round()))
	var ground_vis := SurfaceShadow.visibility(grids, -(foot as Vector3).x, (foot as Vector3).z, (foot as Vector3).y, sun, ang, R, top)
	check("where it falls the ground is in the Sun (%s), and the frame is dark there: %s against %s lit" % [U.fixed(ground_vis, 2),
		U.fixed(spot, 3), U.fixed(lit_med, 3)], ground_vis > 0.9 and spot < 0.5 * lit_med)

# The camera's yaw of sixteen that has the most ground in shadow before it, by the CPU's march on a coarse lattice:
# where the terrain's shadows fall is the survey's, not this check's, to say.
func _shaded_yaw(f: Spaceflight, site: SurfaceSite) -> float:
	var best := 2.4
	var most := -1
	for k in 16:
		f.fly_cam.state.yaw = TAU * k / 16.0
		for i in 3: await _frame()
		var cam: Camera3D = f.local.camera
		var inv := site.group.global_transform.affine_inverse()
		var sun: Vector3 = site._mat.get_shader_parameter("uSunDir")
		var ang := float(site._mat.get_shader_parameter("uSunAng"))
		var R: float = site.relief.radius_m
		var top := float(site._mat.get_shader_parameter("uTop"))
		var craft: Vector3 = inv * f.craft.group.global_position
		var size := Vector2(cam.get_viewport().get_visible_rect().size)
		var o: Vector3 = inv * cam.global_position
		var dark := 0
		for y in 16:
			for x in 24:
				var px := Vector2((x + 0.5) / 24.0, 0.12 + 0.88 * (y + 0.5) / 16.0) * size
				var hit = _hit(site.relief.grids, o, (inv.basis * cam.project_ray_normal(px)).normalized(), R)
				if hit == null or (hit as Vector3).distance_to(craft) < 12.0 or _toward(hit, craft, sun) < 8.0: continue
				if SurfaceShadow.visibility(site.relief.grids, -hit.x, hit.z, hit.y, sun, ang, R, top) <= 0.05: dark += 1
		if dark > most:
			most = dark
			best = f.fly_cam.state.yaw
	return best

# The first point where `d` from `o` meets the ground's triangles, in the site's frame, or null.
func _hit(grids: Array, o: Vector3, d: Vector3, R: float):
	var t := 0.5
	var prev := 0.0
	for k in 400:
		var p := o + d * t
		var g := SurfaceShadow.ground_y(grids, -p.x, p.z, R)
		if is_nan(g): return null
		if p.y < g:
			var lo := prev
			var hi := t
			for b in 30:
				var m := 0.5 * (lo + hi)
				var q := o + d * m
				if q.y < SurfaceShadow.ground_y(grids, -q.x, q.z, R): hi = m
				else: lo = m
			return o + d * hi
		prev = t
		t = t * 1.02 + 0.2
		if t > 30000.0: return null
	return null

# How far the Sun's ray from `p` passes from `c`, m.
static func _toward(p: Vector3, c: Vector3, sun: Vector3) -> float:
	var s := sun.normalized()
	var v := c - p
	var along := maxf(v.dot(s), 0.0)
	return (v - s * along).length()

# Mean luminance of a 3 × 3 block, linear.
static func _lum(img: Image, at: Vector2i) -> float:
	var sum := 0.0
	var n := 0
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var q := Vector2i(clampi(at.x + dx, 0, img.get_width() - 1), clampi(at.y + dy, 0, img.get_height() - 1))
			sum += img.get_pixelv(q).srgb_to_linear().get_luminance()
			n += 1
	return sum / n

func _land(turn: float) -> Dictionary:
	var err: String = await main.jump_scenario("lm:powered_descent")
	if err != "":
		check("lm:powered_descent jump (%s)" % err, false)
		return {}
	main.hud.toast("", 1)
	var f: Spaceflight = main.flight
	var v: Vessel = f.vessel
	if turn != 0.0:
		var dq := DQuat.new()
		dq.set_from_axis_angle(DVec3.new(0.0, -1.0, 0.0), turn)
		for d: DVec3 in [v.r, v.v, v.omega]: DQuat.rotate(d, dq)
		v.q.premultiply(dq).normalize_in()
		if v.on_rebase.is_valid(): v.on_rebase.call(dq)
	main.set_drawn(false)
	var n := 0
	while v.phase != Vessel.PHASE.LANDED and v.phase != Vessel.PHASE.DESTROYED and n < 60000:
		if turn != 0.0 and v.height_above_ground() < 300.0: break
		main.step_flight(0.05)
		n += 1
	main.set_drawn(true)
	while v.phase != Vessel.PHASE.LANDED and v.phase != Vessel.PHASE.DESTROYED and n < 120000:
		await _frame()
		n += 1
	if v.phase != Vessel.PHASE.LANDED:
		check("the LM lands (%s)" % v.failure, false)
		return {}
	var sun := f.sun_direction(DVec3.new())
	return {"sun_lon": atan2(sun.z, sun.x), "land_lon": atan2(v.r.z, v.r.x)}

func _frame() -> void:
	main.animate(1.0 / 60.0)
	await get_tree().process_frame
