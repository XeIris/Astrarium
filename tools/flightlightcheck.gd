extends Node

# A vehicle lit only by what can reach it, measured in the final frame: nothing casts a shadow
# from the planet, so LocalView's Sun must stop at the limb itself, and the fill is what's left.
#   Godot --path . --resolution 1280x720 res://tools/flightlightcheck.tscn -- [dump=/abs/dir]
# First as numbers, where no limb is in the way or no air is left: far above the air, around a
# star, around one that a brighter star outshines, with no star. Then on the pad by day, at sunset, through twilight and at night, and in orbit by day, past the
# local horizontal with the Sun still over the limb, and in eclipse. Windowed: High takes its
# ambient from a sky the GPU integrates, and the limits are display luminance. They hold the
# look, not the physics.

const Catch = preload("res://tools/coursecheck.gd").Catch

const CRAFT := "falcon9"
const VIEW := Vector2i(1280, 720)
const ORBIT_ALT := 210e3
const ORBIT_INC := 28.5
## Wall luminance: readable in sunlight, a dim shape without it, and not a hole in the stars.
const WALL_LIT_MIN := 0.15
const WALL_DARK_MAX := 0.06
const WALL_DARK_MIN := 0.005
## What the air may leave of the Sun, per channel, once there is none to speak of.
const NO_AIR_EXTINCTION_MIN := 0.995
## Plume.daylight past the limb, where the twilight term still has a few degrees to fall.
const SMOKE_DARK_MAX := 0.15
## Linear red over blue of the Sun at +2°: the air takes the blue first.
const LOW_SUN_RED_MIN := 3.0

var logger := Catch.new()
var stage: Node
var f: Spaceflight
var failures := 0
var checks := 0
var dump := ""
signal captured(img: Image)
signal coverage_captured(img: Image)

func check(label: String, ok: bool) -> void:
	checks += 1
	if not ok: failures += 1
	print("%s %s" % ["ok" if ok else "FAIL", label])

func settle(frames: int) -> void:
	for i in frames:
		stage.animate(1.0 / 60.0)
		await RenderingServer.frame_post_draw

func capture() -> Image:
	stage.pipe.capture_next(func(img: Image): captured.emit.call_deferred(img))
	stage.animate(0.0)
	return await captured

func luma(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b

## Sine of the Sun's height over the vessel's local horizontal.
func sun_y() -> float:
	return DQuat.nrm(f.vessel.r.clone()).dot(DQuat.nrm(f.sun_direction(DVec3.new())))

## The angle in 0..360 whose placement puts the Sun nearest `alt` degrees. `place` moves the
## vessel; the pad and the orbit each sweep their own angle.
func solve(alt: float, place: Callable, rising := true) -> float:
	var best := 0.0
	var err := INF
	var want := sin(deg_to_rad(alt))
	for i in 1440:
		var a := i * 0.25
		place.call(a)
		var y := sun_y()
		place.call(a + 0.25)
		if (sun_y() > y) != rising: continue
		if absf(y - want) < err:
			err = absf(y - want)
			best = a
	return best

## A clear sky: the sweep lands anywhere in the cloud field, and this judges the limb.
func cloudless() -> void:
	var earth: Body = stage.state.body_named("Earth")
	if earth != null: earth.spec["cloudCover"] = 0.0

func begin(opts: Dictionary) -> void:
	if f.active: stage.end_flight()
	stage.scenario_world()
	cloudless()
	f.begin(CRAFT, opts)
	stage.set_cam_mode("flight")
	stage.set_hud_hidden(true)

## The vehicle standing on a pad where the Sun is at `alt` degrees.
func on_pad(alt: float) -> void:
	begin({"mode": "pad"})
	var lat := float(f.vessel.launch_site.lat) * 180.0 / PI
	var lon := solve(alt, func(a: float): f.vessel.place_on_pad(lat, a))
	begin({"mode": "pad", "lon": lon})
	f.fly_cam.set_mode("chase")
	check("the pad has the Sun at %+.0f°: %+.2f°" % [alt, rad_to_deg(asin(sun_y()))], absf(rad_to_deg(asin(sun_y())) - alt) < 1.0)

## The vehicle coasting where the Sun is at `alt` degrees. Orbit's phase turns against the
## pad's longitude, so the same sweep finds the same side of the night.
func in_orbit(alt: float) -> void:
	begin({"mode": "orbit", "alt": ORBIT_ALT, "inc": ORBIT_INC, "phase": 0.0})
	var ph := deg_to_rad(solve(alt, func(a: float): f.vessel.place_in_orbit(ORBIT_ALT, ORBIT_INC, deg_to_rad(a))))
	begin({"mode": "orbit", "alt": ORBIT_ALT, "inc": ORBIT_INC, "phase": ph})
	check("the orbit has the Sun at %+.0f°: %+.2f°" % [alt, rad_to_deg(asin(sun_y()))], absf(rad_to_deg(asin(sun_y())) - alt) < 1.0)

## Median luminance along the stack, in the final frame, after the exposure and the chase
## camera have eased round to the sunward side.
func wall(tag: String) -> float:
	await settle(240)
	var img := await capture()
	if not dump.is_empty(): img.save_png(dump.path_join(tag + ".png"))
	var cam: Camera3D = f.local.camera
	var size := Vector2(stage.pipe.local_vp.size)
	var scale := Vector2(img.get_width(), img.get_height()) / size
	var g: Node3D = f.craft.group
	var axis := g.global_basis * Vector3.UP
	var seen: Array[float] = []
	for i in range(3, 9):
		var p := cam.unproject_position(g.global_position + axis * f.vessel.length * (i / 10.0)) * scale
		for dx in range(-3, 4):
			var x := int(p.x) + dx
			var y := int(p.y)
			if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
				seen.append(luma(img.get_pixel(x, y)))
	if seen.is_empty():
		check("%s: the vehicle is in frame" % tag, false)
		return -1.0
	seen.sort()
	return seen[seen.size() / 2]

## A flight in another scenario, drawn just long enough for its light to be set.
func flight_in(preset: String, opts: Dictionary) -> void:
	if f.active: stage.end_flight()
	stage.load_preset(preset)
	cloudless()
	f.begin(CRAFT, opts)
	stage.set_cam_mode("flight")
	await settle(3)

## Sun `zenith` degrees from overhead, `alt` m up, by moving the vessel in the frame it is in.
func high_above(alt: float, zenith: float) -> void:
	var sun := f.sun_direction(DVec3.new()).clone()
	var side := DQuat.nrm(DVec3.new().cross_vectors(sun, DVec3.new(0.0, 1.0, 0.0)))
	var a := deg_to_rad(zenith)
	f.vessel.r.copy_from(sun).scale_in(cos(a)).add_scaled_in(side, sin(a)).scale_in(f.vessel.env.radius + alt)
	await settle(2)

func clear_of_air(tag: String) -> void:
	var e: Vector3 = f.local.sun_extinction
	check("%s: the air takes nothing: (%.3f, %.3f, %.3f)" % [tag, e.x, e.y, e.z], minf(e.x, minf(e.y, e.z)) >= NO_AIR_EXTINCTION_MIN)
	check("%s: and the Sun lights the vehicle: %.3f" % [tag, f.local.sun.light_energy], f.local.sun.light_energy > 0.5)

## The cases a sweep at the pad and at 210 km never reach, as numbers.
func elsewhere() -> void:
	use_quality("medium")
	await flight_in("solar", {"mode": "orbit", "alt": 250e3, "inc": 0.0, "phase": 0.0})
	for alt in [1.2e6, 2.0e6, 3.6e7, 3.0e8]:
		for zenith in [0.0, 60.0]:
			await high_above(alt, zenith)
			clear_of_air("%.0f km, Sun %.0f° off overhead" % [alt / 1000.0, zenith])
	await high_above(3.6e7, 180.0)
	check("behind the planet from 36 000 km the Sun is out: %.3f" % f.local.sun.light_energy, f.local.sun.light_energy == 0.0)

	# Out of Earth's sphere of influence by the real handover: the Sun is now the parent.
	await flight_in("solar", {"mode": "orbit", "alt": 250e3, "inc": 0.0, "phase": 0.0})
	f.vessel.r.copy_from(DQuat.nrm(f.vessel.r.clone())).scale_in(2.0e9)
	await settle(1)
	f.vessel.check_soi()
	await settle(3)
	check("the vessel has handed over to the Sun: %s" % f.vessel.parent.name, f.vessel.parent.name == "Sun")
	check("the Sun is straight down from it: %.3f" % sun_y(), sun_y() < -0.99)
	clear_of_air("around the Sun")

	await flight_in("alphacen", {"mode": "orbit", "alt": 5.0e8, "inc": 0.0, "phase": 1.0})
	check("around a star, its parent: %s" % f.vessel.parent.type, f.vessel.parent.type == "star")
	clear_of_air("around Alpha Cen")

	await flight_in("bhmerger", {"mode": "orbit", "alt": 5.0e8, "inc": 0.0, "phase": 1.0})
	check("in a scenario with no star", f.light_sources().is_empty())
	clear_of_air("no star at all")

	# A limb that is still in the way: an airless world's night side.
	await flight_in("solar", {"mode": "orbit", "alt": 100e3, "inc": 0.0, "phase": 0.0, "body": "Moon"})
	var ph := deg_to_rad(solve(-80.0, func(a: float): f.vessel.place_in_orbit(100e3, 0.0, deg_to_rad(a))))
	f.vessel.place_in_orbit(100e3, 0.0, ph)
	await settle(3)
	check("the Moon's night side is dark: %.3f" % f.local.sun.light_energy, f.local.sun.light_energy == 0.0)

	await binary()
	await second_star_limb()

## A second star over a set first one: LocalView takes it directly, since no preset flies a
## launch vehicle under a binary from a pad.
func binary() -> void:
	await on_pad(-38.0)
	await settle(3)
	var v: Vessel = f.vessel
	var up := DQuat.nrm(v.r.clone())
	var north := DQuat.nrm(DVec3.new(0.0, -1.0, 0.0).add_scaled_in(up, up.y))
	var o := {"env": v.env, "altitude": 0.0, "surfaceR": v.surface_r(v.r), "sunDirWorld": f.sun_direction(DVec3.new()),
		"upWorld": up, "northWorld": north, "starFlux": 1.0, "dt": 1.0 / 60.0}
	var fill := func(sun2_flux: float) -> float:
		o["sun2World"] = up if sun2_flux > 0.0 else null
		o["sun2Flux"] = sun2_flux
		f.local.update(o)
		return float(stage.pipe.env_local.ambient_light_energy)
	var alone: float = fill.call(0.0)
	var faint: float = fill.call(0.001)
	var equal: float = fill.call(1.0)
	check("a star overhead brings the planet's day back: %.4f from %.4f" % [equal, alone], equal > 3.0 * alone)
	check("a faint companion does not: %.4f from %.4f" % [faint, alone], faint < 1.1 * alone)

## The second star's light has all of its flux behind it, nothing taken off at a limb.
func second_star_whole(tag: String) -> void:
	var s := f.light_sources()
	var want := clampf(3.0 * float(s[1].flux) * f.exposure, 0.0, 12.0) / PI
	var got: float = f.local.sun2.light_energy
	check("%s: it lights the vehicle in full: %.4f of %.4f" % [tag, got, want],
		f.local.sun2.visible and want > 0.0 and absf(got - want) <= 0.01 * want)

## A vessel around a star that another outshines, where the star it orbits is the second light.
func around_the_second_star(preset: String, body: String, alt: float, limb_reaches: bool) -> void:
	await flight_in(preset, {"mode": "orbit", "alt": alt, "inc": 0.0, "phase": 1.0, "body": body})
	var tag := "around %s" % body
	var s := f.light_sources()
	var v: Vessel = f.vessel
	check("%s: it is the parent: %s" % [tag, v.parent.name], v.parent.name == body)
	check("%s: and the second light, after %s" % [tag, s[0].body.name], s.size() > 1 and s[1].body == v.parent)
	check("%s: and straight down" % tag, DQuat.nrm(v.r.clone()).dot(s[1].dir) < -0.99)
	# Inside about 99 radii the limb test gives 0; past that the dip is nearly 90° and it gives ½.
	var R := v.surface_r(v.r)
	var dip := acos(R / v.r.length())
	check("%s: the limb test %s: dip %.2f°" % [tag, "would put it out" if limb_reaches else "would halve it", rad_to_deg(dip)],
		(PI / 2.0 - dip > 0.01) == limb_reaches)
	second_star_whole(tag)

## Which star is the vessel's parent decides it: a companion it does not orbit still sets behind
## the one it does.
func second_star_limb() -> void:
	await around_the_second_star("etacar", "Eta Carinae B", 7.5e11, true)
	await around_the_second_star("sirius", "Sirius B", 3.0e11, false)

	await flight_in("alphacen", {"mode": "orbit", "alt": 5.0e8, "inc": 0.0, "phase": 1.0, "body": "Alpha Centauri A"})
	var v: Vessel = f.vessel
	var s := f.light_sources()
	check("around Alpha Cen A, the companion is the second light: %s" % s[1].body.name, s[1].body.name == "Alpha Centauri B" and v.parent == s[0].body)
	var to_b: DVec3 = s[1].dir.clone()
	var r := v.r.length()
	v.r.copy_from(to_b).scale_in(r)
	await settle(2)
	second_star_whole("around Alpha Cen A, on the companion's side")
	v.r.copy_from(to_b).scale_in(-r)
	await settle(2)
	check("behind Alpha Cen A the companion is out: %.4f" % f.local.sun2.light_energy,
		f.local.sun2.light_energy == 0.0 and not f.local.sun2.visible)

func use_quality(quality: String) -> void:
	stage.set_render_quality(quality)
	stage.pipe.postfx.grain = 0.0
	stage.pipe.set_view_size(VIEW)

func pad(quality: String) -> void:
	use_quality(quality)
	var seen := {}
	for alt in [30.0, 12.0, 2.0, -3.0, -8.0, -20.0, -38.0]:
		await on_pad(alt)
		seen[alt] = await wall("%s-pad%+d" % [quality, int(alt)])
		var sun: DirectionalLight3D = f.local.sun
		print("  %s pad %+.0f°: sun %.2f°, light %.3f, wall %.3f" % [quality, alt, rad_to_deg(asin(sun_y())), sun.light_energy, seen[alt]])
		if alt >= 2.0:
			check("%s: the Sun at %+.0f° reaches the pad" % [quality, alt], sun.light_energy > 0.0)
		else:
			check("%s: the Sun at %+.0f° does not: %.3f" % [quality, alt, sun.light_energy], sun.light_energy == 0.0)
		if alt == 2.0:
			var c := sun.light_color.srgb_to_linear()
			check("%s: and a low Sun is red: red/blue %.1f" % [quality, c.r / maxf(c.b, 1e-4)],
				c.r / maxf(c.b, 1e-4) >= LOW_SUN_RED_MIN)
	check("%s: a white wall reads in daylight: %.3f" % [quality, seen[30.0]], seen[30.0] > WALL_LIT_MIN)
	check("%s: and is a dim shape at night: %.3f" % [quality, seen[-38.0]],
		seen[-38.0] < WALL_DARK_MAX and seen[-38.0] > WALL_DARK_MIN)
	# A handover that leaves a gap or a step would show here, whatever the end points do.
	var alts := [30.0, 12.0, 2.0, -3.0, -8.0, -20.0, -38.0]
	for i in alts.size() - 1:
		check("%s: and goes out steadily: %.3f at %+.0f°, then %.3f at %+.0f°" % [quality, seen[alts[i]], alts[i], seen[alts[i + 1]], alts[i + 1]],
			seen[alts[i + 1]] <= seen[alts[i]] + 0.01)

func orbit(quality: String) -> void:
	use_quality(quality)
	# The horizon at this height is 14.3° below the local horizontal.
	var seen := {}
	for alt in [40.0, -8.0, -20.0, -50.0]:
		await in_orbit(alt)
		seen[alt] = await wall("%s-orbit%+d" % [quality, int(alt)])
		var sun: DirectionalLight3D = f.local.sun
		print("  %s orbit %+.0f°: sun %.2f°, light %.3f, wall %.3f" % [quality, alt, rad_to_deg(asin(sun_y())), sun.light_energy, seen[alt]])
		if alt > -14.3:
			check("%s: in orbit the Sun at %+.0f° is over the limb and lights the vehicle: %.3f" % [quality, alt, seen[alt]],
				sun.light_energy > 0.0 and seen[alt] > WALL_LIT_MIN)
			check("%s: and smoke there is sunlit too: %.3f" % [quality, Plume.daylight], Plume.daylight > 0.3)
		else:
			check("%s: in eclipse, at %+.0f°, nothing shines through the planet: %.3f" % [quality, alt, sun.light_energy],
				sun.light_energy == 0.0)
			check("%s: and the vehicle is a dim shape: %.3f" % [quality, seen[alt]],
				seen[alt] < WALL_DARK_MAX and seen[alt] > WALL_DARK_MIN)
			check("%s: and smoke is not sunlit: %.3f" % [quality, Plume.daylight], Plume.daylight < SMOKE_DARK_MAX)

func read_coverage_rt() -> void:
	var coverage: RenderPipeline.LocalCoverage = stage.pipe._local_coverage
	var image: Image
	if coverage.texture.is_valid():
		var bytes := RDU.rd().texture_get_data(coverage.texture, 0)
		image = Image.create_from_data(coverage.size.x, coverage.size.y, false, Image.FORMAT_RH, bytes)
	coverage_captured.emit.call_deferred(image)

func metalfx_coverage() -> void:
	if not RenderPipeline.metalfx_available(): return
	stage.state.paused = true
	f.fly_cam.state.userAimed = true
	stage.set_metalfx("off", false)
	await settle(5)
	var native: Image = stage.pipe.local_vp.get_texture().get_image()
	stage.set_metalfx("performance", false)
	await settle(5)
	RenderingServer.call_on_render_thread(read_coverage_rt)
	var upscaled: Image = await coverage_captured
	check("MetalFX captures flight coverage at the input resolution", upscaled != null
		and upscaled.get_size() == native.get_size() / 2)
	if upscaled == null: return
	upscaled.resize(native.get_width(), native.get_height(), Image.INTERPOLATE_BILINEAR)
	var mixed := 0
	var error := 0.0
	for y in range(8, native.get_height(), 16):
		for x in range(8, native.get_width(), 16):
			var alpha := native.get_pixel(x, y).a
			if alpha > 0.005 and alpha < 0.95:
				mixed += 1
				error += absf(alpha - upscaled.get_pixel(x, y).r)
	check("MetalFX preserves mixed orbit coverage (%d samples)" % mixed, mixed > 40 and error / maxi(mixed, 1) < 0.03)

func sky_lut_and_opaque_checks() -> void:
	stage.set_metalfx("off", false)
	use_quality("medium")
	# Daytime pad (+30°): Sky LUT active, matches live march, and local-opaque skip triggers only when sky alpha == 1.
	await on_pad(30.0)
	await settle(6)
	var pipe: RenderPipeline = stage.pipe
	var lut_on := await capture()
	var lut_active := RDU.available() and pipe._sky_lut_pass != null and pipe._sky_lut_pass.dispatched
	check("daytime pad dispatches Sky LUT and engages local-opaque skip",
		(not RDU.available() or lut_active) and pipe._local_opaque)
	if lut_active:
		pipe.sky_lut_enabled = false
		await settle(3)
		var lut_off := await capture()
		pipe.sky_lut_enabled = true
		var diff := 0.0
		var max_rgb := 0.0
		var n := 0
		for y in range(16, lut_on.get_height() / 2, 16):
			for x in range(16, lut_on.get_width(), 16):
				var ca := lut_on.get_pixel(x, y)
				var cb := lut_off.get_pixel(x, y)
				var d := maxf(absf(ca.r - cb.r), maxf(absf(ca.g - cb.g), absf(ca.b - cb.b)))
				diff += d
				max_rgb = maxf(max_rgb, d)
				n += 1
		var mean_diff := diff / maxf(float(n), 1.0)
		check("Sky LUT matches live sky-dome march at +30° (mean RGB %.4f, max %.4f)" % [mean_diff, max_rgb],
			mean_diff < 0.015 and max_rgb < 0.08)
		# Low-sun (+4°) tests the Hillaire non-linear horizon mapping where gradients are steepest.
		await on_pad(4.0)
		await settle(6)
		var low_on := await capture()
		pipe.sky_lut_enabled = false
		await settle(3)
		var low_off := await capture()
		pipe.sky_lut_enabled = true
		var low_diff := 0.0
		var low_max := 0.0
		var low_n := 0
		for y in range(16, low_on.get_height() / 2, 16):
			for x in range(16, low_on.get_width(), 16):
				var ca := low_on.get_pixel(x, y)
				var cb := low_off.get_pixel(x, y)
				var d := maxf(absf(ca.r - cb.r), maxf(absf(ca.g - cb.g), absf(ca.b - cb.b)))
				low_diff += d
				low_max = maxf(low_max, d)
				low_n += 1
		var low_mean := low_diff / maxf(float(low_n), 1.0)
		check("Sky LUT matches live sky-dome march at +4° (mean RGB %.4f, max %.4f)" % [low_mean, low_max],
			low_mean < 0.02 and low_max < 0.10)
		# Switching to a new sky material while inactive then activating must still bind LUT textures.
		var fresh_mat := ShaderMaterial.new()
		fresh_mat.shader = stage.flight.local.sky_mat.shader
		fresh_mat.set_shader_parameter("uPhysical", 1.0)
		fresh_mat.set_shader_parameter("uHasAir", 1.0)
		fresh_mat.set_shader_parameter("uMS", stage.flight.local.sky_mat.get_shader_parameter("uMS"))
		pipe.prepare_sky_lut(fresh_mat, false)
		pipe.prepare_sky_lut(fresh_mat, true)
		check("Sky LUT binds textures when activating a material first seen inactive",
			fresh_mat.get_shader_parameter("uSkyLut0") == pipe._sky_lut_pass.lut0
			and fresh_mat.get_shader_parameter("uSkyLut1") == pipe._sky_lut_pass.lut1
			and fresh_mat.get_shader_parameter("uSkyLutTv") == pipe._sky_lut_pass.tv)
		pipe.prepare_sky_lut(stage.flight.local.sky_mat, true)
	# Twilight pad (-8°): local-opaque must stay off so stars remain visible through the sky.
	await on_pad(-8.0)
	await settle(4)
	check("twilight pad keeps background stars active (local_opaque=false)", not pipe._local_opaque)
	# Airless Moon: local-opaque must stay off.
	await flight_in("solar", {"mode": "orbit", "alt": 100e3, "inc": 0.0, "phase": 0.0, "body": "Moon"})
	check("airless Moon keeps background stars active (local_opaque=false)", not pipe._local_opaque)

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dump="): dump = a.substr(5)
	if not dump.is_empty() and DirAccess.make_dir_recursive_absolute(dump) != OK:
		printerr("FLIGHTLIGHTCHECK cannot create ", dump)
		get_tree().quit(1)
		return
	OS.add_logger(logger)
	get_tree().create_timer(600.0).timeout.connect(func():
		printerr("FLIGHTLIGHTCHECK timed out")
		get_tree().quit(1))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	PlanetMaps.synchronous = true
	stage = load("res://main.tscn").instantiate()
	stage._cmd["settings"] = "default"
	add_child(stage)
	await get_tree().process_frame
	stage.set_process(false)
	stage._start("flight", true)
	await get_tree().process_frame
	f = stage.flight
	await CraftAssets.craft_models_ready([CRAFT])
	await elsewhere()
	# Medium fills from a colour, High from a sky that is black below its horizon.
	for q in ["medium", "high"]:
		await pad(q)
		await orbit(q)
	await metalfx_coverage()
	await sky_lut_and_opaque_checks()
	for error in logger.take():
		failures += 1
		printerr("FLIGHTLIGHTCHECK ENGINE ", error)
	OS.remove_logger(logger)
	print("FLIGHTLIGHTCHECK DONE checks=%d failures=%d" % [checks, failures])
	get_tree().quit(1 if failures else 0)
