extends Node

# TRAVERSE SHOTS: evidence frames of getting about at a pin (SurfaceTraverse), through the app's own path with its
# keys held: the LRV on the Moon, Perseverance on Mars, Ingenuity and the quadcopter pointed by the mouse, and the
# vehicles a pin offers with why the rest are refused. Windowed: it judges nothing, it draws.
#   Godot --path . --resolution 1600x1000 res://tools/traverseshots.tscn -- out=/abs/dir [only=lrv|perseverance|ingenuity|quadcopter|earth]

var stage: Node
var args := {}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	if not args.has("out"):
		printerr("TRAVERSESHOTS FAIL out=/abs/dir is required")
		get_tree().quit(1)
		return
	PlanetMaps.synchronous = true
	stage = load("res://main.tscn").instantiate()
	stage._cmd["settings"] = "default"
	add_child(stage)
	for i in 2: await get_tree().process_frame
	stage._start("sandbox")
	stage.set_process(false)
	for key in ["earth", "lrv", "perseverance", "ingenuity", "quadcopter"]:
		if args.has("only") and str(args.only) != key: continue
		await call("_" + key)
	print("TRAVERSESHOTS DONE failures=%d" % failures)
	get_tree().quit(1 if failures else 0)

func _frames(n: int) -> void:
	for i in n:
		stage.animate(1.0 / 60.0)
		await get_tree().process_frame

## Frames that could not be written: the run exits 1 if any were.
var failures := 0

func _save(name: String) -> void:
	var path: String = str(args.out).path_join(name + ".png")
	var made := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	RenderingServer.force_draw(true, 1.0 / 60.0)
	var err := get_viewport().get_texture().get_image().save_png(path) if made == OK else made
	if err != OK:
		failures += 1
		printerr("TRAVERSESHOTS FAIL %s not written: %s" % [path, error_string(err)])
		return
	print("TRAVERSESHOTS saved %s" % path)

## The first pin from `pin` on dry ground no steeper than `flat` degrees across 40 m, stood on in a low Sun.
func _stand(world: String, pin: int, preset := "solar", noon := 0.4, flat := 90.0) -> SurfaceVisit:
	stage.load_preset(preset)
	stage.set_app_mode("showcase", {"body": world})
	var s: Showcase = stage.showcase
	for n in range(pin, pin + 12):
		s.pins_dropped = n - 1
		s.drop_pin()
		if str(s.pin.ground.kind) in ["sea", "sea ice"]: continue
		s.stand()
		s.visit.site.finish_now()
		await _frames(6)
		if _slope(s.visit.site) <= flat: break
		s.leave_surface()
	if s.visit == null:
		s.stand()
		s.visit.site.finish_now()
		await _frames(6)
	# A low Sun, which shows the relief.
	s.visit.turn_to_noon(noon)
	await _frames(30)
	return s.visit

static func _slope(site: SurfaceSite) -> float:
	var h := func(e: float, n: float) -> float: return SiteScene.drawn_height(site.relief.grids, e, n, site.patch_y, site.relief.radius_m, false)
	var gx: float = (h.call(20.0, 0.0) - h.call(-20.0, 0.0)) / 40.0
	var gz: float = (h.call(0.0, 20.0) - h.call(0.0, -20.0)) / 40.0
	return rad_to_deg(atan(sqrt(gx * gx + gz * gz)))

func _hold(key: int, on: bool) -> void:
	stage.keys[key] = on

func _key(action: String) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = int(stage.controls.bindings[action][0])
	e.pressed = true
	stage._key(e)
	e.pressed = false
	stage._key(e)

func _earth() -> void:
	await _stand("Earth", 2)
	await _frames(20)
	await _save("earth_vehicles")
	stage.showcase.leave_surface()

func _lrv() -> void:
	var v := await _stand("Moon", 1, "solar", 0.3, 4.0)
	v.take_vehicle("lrv")
	# Along the slope's contour 60 m out, where the LRV's motors keep their speed (rovercheck notes them weak uphill).
	var site := v.site
	var h := func(e: float, n: float) -> float: return SiteScene.drawn_height(site.relief.grids, e, n, site.patch_y, site.relief.radius_m, false)
	var ge: float = h.call(60.0, 0.0) - h.call(-60.0, 0.0)
	var gn: float = h.call(0.0, 60.0) - h.call(0.0, -60.0)
	v.traverse.put_down("lrv", atan2(-gn, ge))
	await _frames(20)
	await _save("lrv_parked")
	_hold(KEY_W, true)
	await _frames(300)
	_hold(KEY_A, true)
	await _frames(70)
	_hold(KEY_A, false)
	await _frames(60)
	await _save("lrv_chase")
	_hold(KEY_W, false)
	await _frames(120)
	v.traverse.key_action("flight_camera")
	v.traverse.user_yaw = 2.2
	v.traverse.user_pitch = 0.1
	await _frames(10)
	await _save("lrv_orbit")
	v.traverse.key_action("flight_camera")
	v.traverse.user_yaw = 0.0
	v.traverse.user_pitch = 0.0
	await _frames(10)
	await _save("lrv_driver")
	stage.showcase.leave_surface()

func _perseverance() -> void:
	var v := await _stand("Mars", 3, "solar", 0.35)
	v.take_vehicle("perseverance")
	_key("warp_up")
	_key("warp_up")
	_hold(KEY_W, true)
	await _frames(900)
	_hold(KEY_D, true)
	await _frames(300)
	_hold(KEY_D, false)
	await _frames(200)
	_hold(KEY_W, false)
	await _frames(60)
	v.traverse.user_yaw = 2.6
	v.traverse.user_pitch = 0.15
	await _frames(2)
	await _save("perseverance_tracks")
	v.traverse.key_action("flight_camera")
	v.traverse.key_action("flight_camera")
	v.traverse.user_yaw = 0.0
	v.traverse.user_pitch = 0.0
	await _frames(10)
	await _save("perseverance_mastcam")
	stage.showcase.leave_surface()

func _ingenuity() -> void:
	var v := await _stand("Mars", 3, "solar", 0.45)
	v.take_vehicle("ingenuity")
	await _frames(20)
	await _save("ingenuity_ready")
	var t: SurfaceTraverse = v.traverse
	_hold(KEY_W, true)
	await _frames(200)
	# Pointed up and to the right, as a mouse would: the aim leads and the craft follows it.
	var px: float = 1.0 / (SurfaceTraverse.AIM_RATE * stage.observer.fov / 60.0)
	t.aim(Vector2(0.5 * px, -0.25 * px))
	await _frames(150)
	t.aim(Vector2(0.25 * px, 0.0))
	await _frames(25)
	await _save("ingenuity_point_and_fly")
	t.aim(Vector2(0.0, 0.3 * px))
	await _frames(300)
	_hold(KEY_W, false)
	await _frames(60)
	t.key_action("flight_camera")
	t.user_yaw = 1.8
	t.user_pitch = 0.2
	await _frames(10)
	await _save("ingenuity_chase")
	stage.showcase.leave_surface()

func _quadcopter() -> void:
	var v := await _stand("Earth", 2, "solar", 0.4, 10.0)
	v.take_vehicle("quadcopter")
	await _frames(20)
	await _save("quadcopter_ready")
	var t: SurfaceTraverse = v.traverse
	_hold(KEY_W, true)
	await _frames(120)
	# Up and round to the right, as a mouse would point it, then level along the new heading.
	var px: float = 1.0 / (SurfaceTraverse.AIM_RATE * stage.observer.fov / 60.0)
	t.aim(Vector2(0.6 * px, -0.3 * px))
	await _frames(150)
	t.aim(Vector2(0.0, 0.3 * px))
	await _frames(60)
	await _save("quadcopter_point_and_fly")
	_hold(KEY_W, false)
	await _frames(90)
	t.key_action("flight_camera")
	t.user_yaw = 2.0
	t.user_pitch = 0.15
	await _frames(10)
	await _save("quadcopter_chase")
	stage.showcase.leave_surface()
