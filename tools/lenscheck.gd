extends Node

# Independent static-observer shadow geometry, rendered scale invariance, and the
# Kerr shadow against Bardeen's (1973) spherical-photon-orbit boundary.
const Catch = preload("res://tools/coursecheck.gd").Catch
var logger := Catch.new()
var failures := 0
var checks := 0
var lens: LensPass
signal pixels_ready(images: Array)

func check(label: String, ok: bool) -> void:
	checks += 1
	if not ok: failures += 1
	print("%s %s" % ["ok" if ok else "FAIL", label])

func read_pixels() -> void:
	var dev := RDU.rd()
	var images := []
	for texture in [lens._march0, lens._march1]:
		images.append(Image.create_from_data(512, 512, false, Image.FORMAT_RGBAH, dev.texture_get_data(texture, 0)))
	call_deferred("publish_pixels", images)

func publish_pixels(images: Array) -> void:
	pixels_ready.emit(images)

func shadow_radius(img: Image) -> float:
	for x in range(256, 512):
		if img.get_pixel(x, 256).a >= 0.5: return float(x - 256)
	return INF

## Distance (px) from the centre to the shadow's edge along a pixel direction.
func shadow_edge(img: Image, dx: int, dy: int) -> float:
	for i in range(0, 256):
		if img.get_pixel(256 + dx * i + mini(dx, 0), 256 + dy * i + mini(dy, 0)).a >= 0.5: return float(i)
	return INF

# outer = 0 leaves no disc: with spin, the ISCO falls inside 3 r_s.
func march(holes: Array, basis: Basis, fov: float, intensity := 0.0, outer := 0.0, time := 0.0, disc_temp := 0.5, disc_tpeak_phys := 1e7) -> Array:
	lens.dispatch({"holes": holes, "basis": basis, "fov": fov, "aspect": 1.0, "time": time,
		"disc_intensity": intensity, "disc_temp": disc_temp, "disc_tpeak_phys": disc_tpeak_phys, "disc_outer": outer})
	await RenderingServer.frame_post_draw
	RenderingServer.call_on_render_thread(read_pixels)
	return await pixels_ready

# Bardeen's critical impact parameters, units of M: ξ = L/E and η = Q/E² (Q, Carter's
# constant) of the spherical photon orbit at r.
static func bardeen_xi(r: float, a: float) -> float:
	return -(r * r * r - 3.0 * r * r + a * a * r + a * a) / (a * (r - 1.0))
static func bardeen_eta(r: float, a: float) -> float:
	return r * r * r * (4.0 * a * a - r * pow(r - 3.0, 2.0)) / (a * a * pow(r - 1.0, 2.0))

func luminance_sum(img: Image, x0: int, x1: int) -> float:
	var s := 0.0
	for y in img.get_height():
		for x in range(x0, x1):
			var c := img.get_pixel(x, y)
			s += 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
	return s

## First pixel right of centre brighter than 1% of the row's peak.
func inner_emission(img: Image) -> float:
	var lum := func(c: Color) -> float: return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
	var peak := 0.0
	for x in range(256, 512): peak = maxf(peak, lum.call(img.get_pixel(x, 256)))
	for i in range(0, 256):
		if lum.call(img.get_pixel(256 + i, 256)) > 0.01 * peak and peak > 0.0: return float(i)
	return INF

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("LENSCHECK requires a graphical RenderingDevice")
		get_tree().quit(1)
		return
	OS.add_logger(logger)
	get_tree().create_timer(60.0).timeout.connect(func(): get_tree().quit(1))
	lens = LensPass.new()
	lens.set_size(512, 512)
	lens.set_scale(1.0)
	await RenderingServer.frame_post_draw
	var radii := {}
	var fov := deg_to_rad(60.0)
	for fixture in [[7.0, 1.0], [7.0, 1e-7], [20.0, 1.0], [20.0, 1e-7]]:
		var observer: float = fixture[0]
		var rs: float = fixture[1]
		# sin(alpha) = (sqrt(27)/2) * sqrt(1 - rs/R) * rs/R.
		var sine := sqrt(27.0) * 0.5 * sqrt(1.0 - 1.0 / observer) / observer
		var expected := (sine / sqrt(1.0 - sine * sine)) * 256.0 / tan(fov * 0.5)
		lens.dispatch({"holes": [{"pos": Vector3(0, 0, -observer * rs), "rs": rs}],
			"basis": Basis.IDENTITY, "fov": fov, "aspect": 1.0, "time": 0.0,
			"disc_intensity": 0.0, "disc_temp": 0.5, "disc_tpeak_phys": 1e7, "disc_outer": 3.0})
		await RenderingServer.frame_post_draw
		RenderingServer.call_on_render_thread(read_pixels)
		var images: Array = await pixels_ready
		var radius := shadow_radius(images[0])
		var prior: float = radii.get(observer, radius)
		radii[observer] = radius
		check("horizon %s observer %s analytic shadow" % [rs, observer], absf(radius - expected) <= 1.5)
		check("horizon %s captured center / escaping edge" % rs,
			images[0].get_pixel(256, 256).a == 0.0 and images[0].get_pixel(511, 256).a == 1.0)
		check("horizon %s finite fields" % rs, images.all(func(img: Image):
			for y in img.get_height():
				for x in img.get_width():
					var c := img.get_pixel(x, y)
					if not is_finite(c.r) or not is_finite(c.g) or not is_finite(c.b) or not is_finite(c.a): return false
			return true))
		check("observer %s shadow scale invariance" % observer, absf(prior - radius) <= 1.0)
		print("LENSCHECK SHADOW rs=%s observer=%s measured_px=%s expected_px=%s" % [rs, observer, radius, expected])
	for rs in [1.0, 1e-7]:
		var distance: float = 1e8 * rs
		var weak_fov := 0.01
		lens.dispatch({"holes": [{"pos": Vector3(0, 0, -distance), "rs": rs}],
			"basis": Basis.IDENTITY, "fov": weak_fov, "aspect": 1.0, "time": 0.0,
			"disc_intensity": 0.0, "disc_temp": 0.5, "disc_tpeak_phys": 1e7, "disc_outer": 3.0})
		await RenderingServer.frame_post_draw
		RenderingServer.call_on_render_thread(read_pixels)
		var images: Array = await pixels_ready
		var ray := Vector3((384.5 / 256.0 - 1.0) * tan(weak_fov * 0.5), (1.0 - 256.5 / 256.0) * tan(weak_fov * 0.5), -1.0).normalized()
		var impact: float = distance * Vector2(ray.x, ray.y).length()
		# First-order bend from a finite observer to infinity; rs/impact < 4e-6.
		var expected: float = (rs / impact) * (1.0 + sqrt(1.0 - pow(impact / distance, 2.0)))
		var delta: Color = images[1].get_pixel(384, 256)
		var measured := Vector3(delta.r, delta.g, delta.b).length()
		check("horizon %s far weak-field bend" % rs, is_finite(measured) and absf(measured - expected) <= expected * 0.05)
		check("horizon %s far ray escapes" % rs, images[0].get_pixel(384, 256).a == 1.0)
		print("LENSCHECK WEAK rs=%s measured_rad=%s expected_rad=%s" % [rs, measured, expected])
	await kerr_checks()
	await binet_edge_checks()
	await kerr_asymptotic_and_scale_checks()
	await cache_checks()
	await hole_count_checks()
	lens.release()
	await RenderingServer.frame_post_draw
	var errors := logger.take()
	if not errors.is_empty(): failures += errors.size()
	for error in errors: printerr("LENSCHECK ENGINE ", error)
	OS.remove_logger(logger)
	print("LENSCHECK DONE checks=%d failures=%d" % [checks, failures])
	get_tree().quit(1 if failures else 0)

func cache_checks() -> void:
	var holes := [{"pos": Vector3(0, 0, -7), "rs": 1.0, "spin": 0.5}]
	var fov := deg_to_rad(60.0)
	var initial := await march(holes, Basis.IDENTITY, fov, 1.0, 15.0)
	var steady := await march(holes, Basis.IDENTITY, fov, 1.0, 15.0)
	check("identical inputs retain both lens fields", steady[0].get_data() == initial[0].get_data() and steady[1].get_data() == initial[1].get_data())
	lens.set_size(256, 256)
	await RenderingServer.frame_post_draw
	lens.set_size(512, 512)
	var resized := await march(holes, Basis.IDENTITY, fov, 1.0, 15.0)
	check("replacement textures are marched even with identical inputs", resized[0].get_data() == initial[0].get_data() and resized[1].get_data() == initial[1].get_data())
	var advanced := await march(holes, Basis.IDENTITY, fov, 1.0, 15.0, 1.0)
	check("advancing disc time refreshes the lens field", advanced[0].get_data() != resized[0].get_data())
	var selective := await march(holes, Basis.IDENTITY, fov, 1.0, 15.0, 2.0)
	check("a disc-only frame reuses the mask and still animates", lens._disc_mask_ready and selective[0].get_data() != advanced[0].get_data())
	var moved := Basis(Vector3.UP, 0.17)
	var turned := await march(holes, moved, fov, 1.0, 15.0, 2.0)
	check("moving the camera invalidates disc coverage", not lens._disc_mask_ready and turned[1].get_data() != selective[1].get_data())
	var full := await march(holes, Basis.IDENTITY, fov, 1.0, 15.0, 2.0)
	check("selective and full updates produce identical fields", full[0].get_data() == selective[0].get_data()
		and full[1].get_data() == selective[1].get_data())

func hole_count_checks() -> void:
	var fov := deg_to_rad(60.0)
	var left := {"pos": Vector3(-5, 0, -25), "rs": 1.0}
	var right := {"pos": Vector3(5, 0, -25), "rs": 1.0}
	var one: Array = await march([left], Basis.IDENTITY, fov)
	var two: Array = await march([left, right], Basis.IDENTITY, fov)
	var spinning := U.merged(right, {"spin": 0.9})
	var mixed: Array = await march([left, spinning], Basis.IDENTITY, fov)
	var stopped: Array = await march([left, right], Basis.IDENTITY, fov)
	var again: Array = await march([left], Basis.IDENTITY, fov)
	var offset := roundi(256.0 * 5.0 / (25.0 * tan(fov * 0.5)))
	check("two holes cast separate shadows", two[0].get_pixel(256 - offset, 256).a == 0.0 and two[0].get_pixel(256 + offset, 256).a == 0.0)
	check("spinning up a member of the binary bends rays differently", mixed[1].get_data() != two[1].get_data())
	check("zero spin restores the original binary field", stopped[0].get_data() == two[0].get_data()
		and stopped[1].get_data() == two[1].get_data())
	check("switching back to a single hole removes the second shadow", one[0].get_pixel(256 + offset, 256).a == 1.0 and again[0].get_data() == one[0].get_data())

func kerr_checks() -> void:
	# A distant static observer in the disc plane (M = 0.5 scene units, R = 4000 M):
	# the edges at β = 0 are the equatorial photon orbits (η = 0), and α = 0 meets the
	# orbit with ξ = 0. The flattened, prograde edge is on the approaching (+x) side.
	var R := 4000.0
	var half := 9.0 / R
	var fov := 2.0 * atan(half)
	var px := 256.0 / half / R
	for a in [0.9, 0.998]:
		var images: Array = await march([{"pos": Vector3(0, 0, -R * 0.5), "rs": 1.0, "spin": a}], Basis.IDENTITY, fov)
		var r_pro := 2.0 * (1.0 + cos(2.0 / 3.0 * acos(-a)))
		var r_ret := 2.0 * (1.0 + cos(2.0 / 3.0 * acos(a)))
		var lo := r_pro
		var hi := r_ret
		for i in 60:
			var mid := 0.5 * (lo + hi)
			if bardeen_xi(lo, a) * bardeen_xi(mid, a) <= 0.0: hi = mid
			else: lo = mid
		var beta := sqrt(bardeen_eta(0.5 * (lo + hi), a))
		var right := shadow_edge(images[0], 1, 0)
		var left := shadow_edge(images[0], -1, 0)
		var up := shadow_edge(images[0], 0, -1)
		var down := shadow_edge(images[0], 0, 1)
		print("LENSCHECK KERR a=%s right_px=%s (%s) left_px=%s (%s) up_px=%s down_px=%s (%s)" % [
			a, right, bardeen_xi(r_pro, a) * px, left, -bardeen_xi(r_ret, a) * px, up, down, beta * px])
		check("a=%s prograde edge (Bardeen)" % a, absf(right - bardeen_xi(r_pro, a) * px) <= 1.5)
		check("a=%s retrograde edge (Bardeen)" % a, absf(left + bardeen_xi(r_ret, a) * px) <= 1.5)
		check("a=%s vertical extent (Carter constant)" % a, absf(up - beta * px) <= 1.5 and absf(down - beta * px) <= 1.5)
		# Pole-on, the shadow is a circle of radius √(η + a²) at the ξ = 0 orbit.
		var pole := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))
		images = await march([{"pos": Vector3(0, -R * 0.5, 0), "rs": 1.0, "spin": a}], pole, fov)
		var expect := sqrt(beta * beta + a * a) * px
		var edges := [shadow_edge(images[0], 1, 0), shadow_edge(images[0], -1, 0), shadow_edge(images[0], 0, 1), shadow_edge(images[0], 0, -1)]
		print("LENSCHECK KERR POLE a=%s edges_px=%s expected_px=%s" % [a, edges, expect])
		check("a=%s pole-on circular shadow" % a, edges.all(func(e): return absf(e - expect) <= 1.5))
	# The disc: the approaching limb is brighter, and spin moves the inner edge in.
	var side := Basis.from_euler(Vector3(deg_to_rad(-12.0), 0, 0))
	var cam := side * Vector3(0, 0, 30.0)
	var disc: Array = await march([{"pos": -cam, "rs": 1.0, "spin": 0.9}], side, deg_to_rad(40.0), 1.0, 8.0)
	var lr := luminance_sum(disc[0], 0, 256)
	var rr := luminance_sum(disc[0], 256, 512)
	print("LENSCHECK DISC receding=%s approaching=%s" % [lr, rr])
	check("disc Doppler: approaching (+x) limb brighter", rr > 2.0 * lr and lr > 0.0)
	# Pole-on from afar, a* = 0.9 puts the ISCO (2.32 M) inside the photon region, so the
	# disc is seen in front of the shadow; at a* = 0 (6 M) its inner edge stays outside it.
	var top := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))
	for a in [0.0, 0.9]:
		var bare: Array = await march([{"pos": Vector3(0, -R * 0.5, 0), "rs": 1.0, "spin": a}], top, fov)
		var lit: Array = await march([{"pos": Vector3(0, -R * 0.5, 0), "rs": 1.0, "spin": a}], top, fov, 1.0, 4.0)
		var shadow := shadow_edge(bare[0], 1, 0)
		var inner := inner_emission(lit[0])
		print("LENSCHECK DISC a=%s inner_px=%s shadow_px=%s" % [a, inner, shadow])
		check("a=%s disc inner edge %s the shadow" % [a, "inside" if a > 0.0 else "outside"],
			(inner < shadow - 3.0) if a > 0.0 else (inner >= shadow))
		check("a=%s disc fields finite" % a, all_finite(lit, 4))

func all_finite(images: Array, step := 2) -> bool:
	for im: Image in images:
		for y in range(0, im.get_height(), step):
			for x in range(0, im.get_width(), step):
				var c := im.get_pixel(x, y)
				if not (is_finite(c.r) and is_finite(c.g) and is_finite(c.b) and is_finite(c.a)):
					return false
	return true

func binet_edge_checks() -> void:
	# 1. Super-critical outward rays (anti-shadow cone): observer at R0 = 7 r_s looking away from hole.
	var fov := deg_to_rad(60.0)
	var f := tan(fov * 0.5)
	var out_imgs := await march([{"pos": Vector3(0, 0, 7.0), "rs": 1.0}], Basis.IDENTITY, fov)
	var px := 300
	var py := 256
	var ndc := Vector2((float(px) + 0.5) / 512.0 * 2.0 - 1.0, (1.0 - (float(py) + 0.5) / 512.0) * 2.0 - 1.0)
	var rd := Vector3(ndc.x * f, ndc.y * f, -1.0).normalized()
	var er := Vector3(0.0, 0.0, -1.0)
	var cos_a := rd.dot(er)
	var perp := rd - er * cos_a
	var sin_a := perp.length()
	var et := perp / sin_a
	var u0 := 1.0 / 7.0
	var du0 := -(cos_a / sin_a) * u0 * sqrt(1.0 - u0)
	var inv_b2 := du0 * du0 + u0 * u0 * (1.0 - u0)
	var phi_ref := 0.0
	var du_step := u0 / 128.0
	for k in 128:
		var u := (float(k) + 0.5) * du_step
		phi_ref += du_step / sqrt(inv_b2 - u * u * (1.0 - u))
	var delta_ref := (er * cos(phi_ref) + et * sin(phi_ref)).normalized() - rd
	var c_out: Color = out_imgs[1].get_pixel(px, py)
	var delta_err := (Vector3(c_out.r, c_out.g, c_out.b) - delta_ref).length()
	check("binet outward super-critical cone finite and escaping", all_finite(out_imgs, 2) and out_imgs[0].get_pixel(px, py).a == 1.0 and inv_b2 > 4.0 / 27.0)
	check("binet outward super-critical deflection matches exact integral (err=%s)" % U.expo(delta_err, 2), delta_err < 1.5e-3)

	# 2. Observer inside the photon sphere (R0 = 1.25 r_s, u0 = 0.8): inward rays capture, outward escape cone matches analytic barrier.
	var wide_fov := deg_to_rad(150.0)
	var in_fwd := await march([{"pos": Vector3(0, 0, -1.25), "rs": 1.0}], Basis.IDENTITY, wide_fov)
	check("inside photon sphere forward hemisphere captured", all_finite(in_fwd, 2)
		and in_fwd[0].get_pixel(256, 256).a == 0.0 and in_fwd[0].get_pixel(400, 256).a == 0.0)
	var in_back := await march([{"pos": Vector3(0, 0, 1.25), "rs": 1.0}], Basis.IDENTITY, wide_fov)
	var esc_r := INF
	for x in range(256, 512):
		if in_back[0].get_pixel(x, 256).a < 0.5:
			esc_r = float(x - 256)
			break
	var sin_c := sqrt(27.0) * 0.5 * 0.8 * sqrt(1.0 - 0.8)
	var expect_r := (sin_c / sqrt(1.0 - sin_c * sin_c)) * 256.0 / tan(wide_fov * 0.5)
	check("inside photon sphere outward escape cone matches analytic radius (got=%s expect=%s)" % [esc_r, expect_r],
		all_finite(in_back, 2) and in_back[0].get_pixel(256, 256).a == 1.0 and in_back[0].get_pixel(511, 256).a == 0.0 and absf(esc_r - expect_r) <= 2.0)

	# 3. Exact radial center ray (sinA == 0) facing an equatorial foreground disc must shade smoothly with no center hole.
	var dfov := deg_to_rad(50.0)
	var df := tan(dfov * 0.5)
	var ndc_c := Vector2((256.5 / 512.0) * 2.0 - 1.0, (1.0 - 256.5 / 512.0) * 2.0 - 1.0)
	var rd_c := Vector3(ndc_c.x * df, ndc_c.y * df, -1.0).normalized()
	var eq_imgs := await march([{"pos": rd_c * 15.0, "rs": 1.0}], Basis.IDENTITY, dfov, 1.0, 14.0)
	var lum := func(c: Color) -> float: return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
	var lc: float = lum.call(eq_imgs[0].get_pixel(256, 256))
	var ln: float = lum.call(eq_imgs[0].get_pixel(257, 256))
	check("binet exact radial foreground-disc pixel finite and bright (center=%s neighbor=%s)" % [U.fixed(lc, 3), U.fixed(ln, 3)],
		all_finite(eq_imgs, 2) and lc > 0.05 and absf(lc - ln) <= 0.35 * maxf(lc, ln))

	# 3b. Distant low-inclination radial ray (R0 = 60 r_s, 2°): height at R0 exceeds disc thickness
	# but height at r_in..discOuter intersects the foreground disc — center pixel must not black out.
	var dist_tilt := Basis.from_euler(Vector3(deg_to_rad(-2.0), 0.0, 0.0))
	var dist_rd_c := (dist_tilt * rd_c).normalized()
	var dist_imgs := await march([{"pos": dist_rd_c * 60.0, "rs": 1.0}], dist_tilt, dfov, 1.0, 14.0)
	var dlc: float = lum.call(dist_imgs[0].get_pixel(256, 256))
	var dln: float = lum.call(dist_imgs[0].get_pixel(257, 256))
	check("binet distant low-inclination radial ray hits foreground disc (center=%s neighbor=%s)" % [U.fixed(dlc, 3), U.fixed(dln, 3)],
		all_finite(dist_imgs, 2) and dlc > 0.05 and absf(dlc - dln) <= 0.35 * maxf(dlc, dln))

	# 4. Low-inclination (2.5°) Binet Schwarzschild disc matches full 3D Kerr integrator at a* = 1e-4 (total + left/right).
	var low_tilt := Basis.from_euler(Vector3(deg_to_rad(-2.5), 0.0, 0.0))
	var low_cam := low_tilt * Vector3(0.0, 0.0, 20.0)
	var binet_low := await march([{"pos": -low_cam, "rs": 1.0, "spin": 0.0}], low_tilt, dfov, 1.0, 14.0)
	var full_low := await march([{"pos": -low_cam, "rs": 1.0, "spin": 1e-4}], low_tilt, dfov, 1.0, 14.0)
	var l_bin := luminance_sum(binet_low[0], 0, 512)
	var l_full := luminance_sum(full_low[0], 0, 512)
	var l_bin_l := luminance_sum(binet_low[0], 0, 256)
	var l_full_l := luminance_sum(full_low[0], 0, 256)
	check("binet low-inclination disc matches 3D march (binet=%s full=%s left_ratio=%s)" % [
		U.fixed(l_bin, 1), U.fixed(l_full, 1), U.fixed(l_bin_l / maxf(l_full_l, 1e-6), 3)],
		all_finite(binet_low, 2) and l_bin > 0.0 and absf(l_bin / maxf(l_full, 1e-6) - 1.0) < 0.08
		and absf(l_bin_l / maxf(l_full_l, 1e-6) - 1.0) < 0.08)

	# 5. Stationary Schwarzschild Binet cache skips pass 1 and matches a full 2-pass rebuild bit for bit.
	var tilt := Basis.from_euler(Vector3(deg_to_rad(-12.0), 0.0, 0.0))
	var cam := tilt * Vector3(0.0, 0.0, 20.0)
	var hole := [{"pos": -cam, "rs": 1.0, "spin": 0.0}]
	var b0 := await march(hole, tilt, dfov, 1.0, 14.0, 0.0)
	var b1 := await march(hole, tilt, dfov, 1.0, 14.0, 1.5)
	check("binet stationary frame skips pass 1 and animates disc",
		lens._was_binet and lens._binet_ray_skipped and b1[0].get_data() != b0[0].get_data())
	await march(hole, Basis(Vector3.UP, 0.2) * tilt, dfov, 1.0, 14.0, 1.5)
	var b1_full := await march(hole, tilt, dfov, 1.0, 14.0, 1.5)
	check("binet cached disc pass matches full two-pass render",
		b1_full[0].get_data() == b1[0].get_data() and b1_full[1].get_data() == b1[1].get_data())
	var b2 := await march(hole, tilt, dfov, 1.0, 14.0, 1.5, 0.85, 3e7)
	check("binet disc temperature edit skips pass 1 and updates disc",
		lens._was_binet and lens._binet_ray_skipped and b2[0].get_data() != b1_full[0].get_data())

func kerr_asymptotic_and_scale_checks() -> void:
	# 1. Kerr asymptotic outgoing tail beyond escR = 40 r_s (a* = 0.998, R0 = 100 r_s, b ~ 45 r_s).
	var fov := deg_to_rad(60.0)
	var f := tan(fov * 0.5)
	var k_far := await march([{"pos": Vector3(0, 0, -100.0), "rs": 1.0, "spin": 0.998}], Basis.IDENTITY, fov)
	var px := 480
	var py := 256
	var ndc := Vector2((float(px) + 0.5) / 512.0 * 2.0 - 1.0, (1.0 - (float(py) + 0.5) / 512.0) * 2.0 - 1.0)
	var rd := Vector3(ndc.x * f, ndc.y * f, -1.0).normalized()
	var b_imp := 100.0 * Vector2(rd.x, rd.y).length()
	var expect := (1.0 / b_imp) * (1.0 + sqrt(1.0 - pow(b_imp / 100.0, 2.0)))
	var c: Color = k_far[1].get_pixel(px, py)
	var got := Vector3(c.r, c.g, c.b).length()
	check("kerr a=0.998 asymptotic tail bends inward accurately (got=%s expect=%s dx=%s)" % [U.expo(got, 3), U.expo(expect, 3), U.expo(c.r, 2)],
		all_finite(k_far, 2) and c.r < 0.0 and absf(got - expect) <= expect * 0.05)

	# 2. Kerr disc scale invariance at rs = 1e-7 (verifies scale-invariant slab entry and Boyer-Lindquist outer bound).
	var side := Basis.from_euler(Vector3(deg_to_rad(-12.0), 0.0, 0.0))
	var big := await march([{"pos": -(side * Vector3(0, 0, 30.0)), "rs": 1.0, "spin": 0.9}], side, deg_to_rad(40.0), 1.0, 8.0)
	var small := await march([{"pos": -(side * Vector3(0, 0, 30.0 * 1e-7)), "rs": 1e-7, "spin": 0.9}], side, deg_to_rad(40.0), 1.0, 8.0)
	var l_big := luminance_sum(big[0], 0, 512)
	var l_small := luminance_sum(small[0], 0, 512)
	check("kerr disc scale invariant at rs=1e-7 (rs1=%s rs1e-7=%s)" % [U.fixed(l_big, 1), U.fixed(l_small, 1)],
		all_finite(small, 4) and l_big > 0.0 and absf(l_small / l_big - 1.0) < 0.03)
