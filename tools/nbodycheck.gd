extends SceneTree
# Native equivalence needs the extension loaded, not its GDScript fallback.
# Godot --headless --path . --script res://tools/nbodycheck.gd

const REL_TOL := 1e-11
const ABS_TOL := 1e-13

func build(key: String) -> Array:
	if key == SECULAR: return build_secular()
	if key == NEON_EDGE: return build_neon_edge()
	var seq := [0]
	Presets.rand_override = func(): seq[0] += 1; return fposmod(float(seq[0]) * 0.6180339887, 1.0)
	var p: Dictionary = Presets.PRESETS[key]
	var out := []
	var id := 1
	for spec in p.build.call():
		var b := Derive.new_body(id, spec)
		id += 1
		b.contact_au = Derive.contact_au(b, spec)
		out.append(b)
	Presets.rand_override = Callable()
	return out

# Every secular term at once, exaggerated so each moves state within the run: an
# eccentric hot Jupiter with tides on both bodies, and a dwarf whose companion
# overflows its Roche lobe and blows a wind.
const SECULAR := "secular"
func build_secular() -> Array:
	var out := []
	var specs := [
		{"type": "star", "name": "Host", "mass": 1.0, "pos": [0.0, 0.0, 0.0], "vel": [0.0, 0.0, 0.0]},
		{"type": "gas-giant", "name": "Jupiter", "mass": 1e-3, "radiusKm": 1.0e5, "dayLength": 0.002,
			"pos": [0.04, 0.0, 0.0], "vel": [0.0, 0.0, 34.0]},
		{"type": "star", "name": "Donor", "mass": 0.6, "radiusSun": 0.6, "pos": [3.0, 0.0, 0.0], "vel": [0.0, 0.0, 3.6]},
		{"type": "white-dwarf", "name": "Dwarf", "mass": 1.0, "pos": [3.0075, 0.0, 0.0], "vel": [0.0, 0.0, 3.6 + 72.0]},
	]
	for i in specs.size():
		var b := Derive.new_body(i + 1, specs[i])
		b.contact_au = Derive.contact_au(b, specs[i])
		out.append(b)
	out[0].tide_lag *= 1e6
	out[1].tide_lag *= 1e5
	out[2].wind_mdot = 1e-5
	return out

# Odd-count (7-body) system exercising the NEON 2-wide loop + scalar tail, mixed BH 1PN +
# softened bodies, and an exact zero-relative-velocity pair at t = 0.
const NEON_EDGE := "neon_edge"
func build_neon_edge() -> Array:
	var out := []
	var specs := [
		{"type": "bh", "name": "BH1", "mass": 12.0, "pos": [0.0, 0.0, 0.0], "vel": [0.0, 0.0, 0.0]},
		{"type": "bh", "name": "BH2", "mass": 8.0, "pos": [0.35, 0.0, 0.0], "vel": [0.0, 0.0, 42.0]},
		{"type": "star", "name": "S1", "mass": 1.0, "pos": [1.8, 0.1, 0.0], "vel": [0.0, 0.0, 21.0]},
		{"type": "star", "name": "S2", "mass": 0.9, "pos": [1.95, 0.1, 0.0], "vel": [0.0, 0.0, 21.0]},
		{"type": "star", "name": "S3", "mass": 0.7, "pos": [-2.4, -0.2, 0.3], "vel": [1.0, 0.2, -18.0]},
		{"type": "rocky", "name": "P1", "mass": 3e-6, "pos": [0.0, 3.1, 0.1], "vel": [-15.0, 0.0, 0.0]},
		{"type": "gas-giant", "name": "P2", "mass": 1e-3, "pos": [-0.5, -3.5, -0.2], "vel": [14.0, -0.3, 0.5]},
	]
	for i in specs.size():
		var b := Derive.new_body(i + 1, specs[i])
		b.contact_au = Derive.contact_au(b, specs[i])
		out.append(b)
	return out

func near(a: float, b: float) -> bool:
	return is_finite(a) and is_finite(b) and absf(a - b) <= ABS_TOL + REL_TOL * maxf(absf(a), absf(b))

func compare(a: Array, b: Array) -> String:
	if a.size() != b.size(): return "body counts %d/%d" % [a.size(), b.size()]
	for i in a.size():
		var x: Body = a[i]
		var y: Body = b[i]
		if x.id != y.id or x.type != y.type or x.alive != y.alive:
			return "body identity/state differs at index %d" % i
		if not near(x.mass, y.mass): return "mass differs for body %d" % x.id
		if not near(x.spin_omega, y.spin_omega): return "spin differs for body %d" % x.id
		if not near(x.gained, y.gained) or not near(x.shed, y.shed): return "overflow differs for body %d" % x.id
		for axis in ["x", "y", "z"]:
			if not near(x.pos.get(axis), y.pos.get(axis)): return "position.%s differs or is nonfinite for body %d" % [axis, x.id]
			if not near(x.vel.get(axis), y.vel.get(axis)): return "velocity.%s differs or is nonfinite for body %d" % [axis, x.id]
	return ""

func check(key: String, frames: int) -> bool:
	var p: Dictionary = Presets.PRESETS[key] if (key != SECULAR and key != NEON_EDGE) else ({"timeScale": 0.06, "maxStep": 2e-5} if key == SECULAR else {"timeScale": 0.02, "maxStep": 5e-4})
	var a := build(key)
	var b := build(key)
	var sim_dt := float(p.get("timeScale", 2.0)) / 60.0
	var gd_us := 0
	var native_us := 0
	var steps := 0
	var merges := 0
	for f in frames:
		var gd_events := []
		var native_events := []
		var gd_merger := func(ev):
			gd_events.append([ev.survivor.id, ev.absorbed.id])
			Derive.refresh_structure(ev.survivor)
			a.erase(ev.absorbed)
		var native_merger := func(ev):
			native_events.append([ev.survivor.id, ev.absorbed.id])
			Derive.refresh_structure(ev.survivor)
			b.erase(ev.absorbed)
		var t0 := Time.get_ticks_usec()
		var ra := Derive.step_physics(a, sim_dt, float(p.get("maxStep", 5e-3)), float(p.get("gwBoost", 0.0)), gd_merger)
		gd_us += Time.get_ticks_usec() - t0
		t0 = Time.get_ticks_usec()
		var rb := NBody.step_physics(b, sim_dt, float(p.get("maxStep", 5e-3)), float(p.get("gwBoost", 0.0)), native_merger)
		native_us += Time.get_ticks_usec() - t0
		var problem := compare(a, b)
		if ra.steps != rb.steps: problem = "sub-step counts %d/%d" % [ra.steps, rb.steps]
		if not near(ra.stepped, rb.stepped): problem = "integrated time differs or is nonfinite"
		if gd_events != native_events: problem = "merger identities/order differ"
		if not problem.is_empty():
			printerr("NBODYCHECK FAIL %s frame %d: %s" % [key, f + 1, problem])
			return false
		steps += ra.steps
		merges += gd_events.size()
	if key == SECULAR:
		# The run must have exercised what it compares.
		var moved: bool = absf(a[1].spin_omega / (TAU / 0.002) - 1.0) > 1e-6 \
			and a[3].gained > 0.0 and a[2].mass < 0.6
		if not moved:
			printerr("NBODYCHECK FAIL secular: tides, overflow or wind did not act (spin %s, gained %s, donor %s)" % [a[1].spin_omega, a[3].gained, a[2].mass])
			return false
	print("NBODYCHECK PASS %-12s gd %.3f ms/frame native %.3f ms/frame steps %d merges %d bodies %d" % [
		key, gd_us / 1000.0 / frames, native_us / 1000.0 / frames, steps, merges, a.size()])
	return true

func check_energy_native() -> bool:
	var bodies := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	# 24 bodies (>= 16 native dispatch threshold): mixed BH + stars + planets, plus a close softened pair.
	bodies.append(Derive.new_body(1, {"type": "bh", "name": "BH1", "mass": 15.0, "pos": [0.0, 0.0, 0.0], "vel": [0.1, -0.05, 0.2]}))
	bodies.append(Derive.new_body(2, {"type": "bh", "name": "BH2", "mass": 9.0, "pos": [0.4, 0.1, -0.2], "vel": [-0.2, 0.3, 18.0]}))
	for i in range(3, 25):
		var r := rng.randf_range(0.5, 12.0)
		var th := rng.randf() * TAU
		var z := rng.randf_range(-1.0, 1.0)
		var t := "star" if i < 12 else ("gas-giant" if i < 18 else "rocky")
		var m := rng.randf_range(0.2, 2.0) if t == "star" else (1e-3 if t == "gas-giant" else 3e-6)
		bodies.append(Derive.new_body(i, {"type": t, "name": "B%d" % i, "mass": m,
			"pos": [r * cos(th), z, r * sin(th)],
			"vel": [rng.randf_range(-12.0, 12.0), rng.randf_range(-3.0, 3.0), rng.randf_range(-12.0, 12.0)]}))
	bodies[5].softening = 0.05
	var saved_pn := Physics.post_newtonian
	# Also test strong-field PN_LIMIT cutoff (GM/(r c²) > 0.05) and > 256-body heap path.
	var strong := bodies.duplicate()
	strong.append(Derive.new_body(25, {"type": "bh", "name": "BH3", "mass": 50.0, "pos": [0.002, 0.0, 0.0], "vel": [0.0, 40.0, 0.0]}))
	var big := bodies.duplicate()
	for i in range(25, 270):
		var r := rng.randf_range(2.0, 25.0)
		var th := rng.randf() * TAU
		big.append(Derive.new_body(i, {"type": "rocky", "name": "R%d" % i, "mass": 1e-6,
			"pos": [r * cos(th), rng.randf_range(-0.5, 0.5), r * sin(th)],
			"vel": [rng.randf_range(-5.0, 5.0), 0.0, rng.randf_range(-5.0, 5.0)]}))
	for set_pair in [["24", bodies], ["strong_pn", strong], ["269_heap", big]]:
		var label: String = set_pair[0]
		var bs: Array = set_pair[1]
		for pn in [false, true]:
			Physics.post_newtonian = pn
			Derive.energy_use_native = false
			var gd_e := Derive.total_energy(bs)
			Derive.energy_use_native = true
			var nat_e := Derive.total_energy(bs)
			var same := PackedFloat64Array([gd_e]).to_byte_array() == PackedFloat64Array([nat_e]).to_byte_array()
			if not same:
				Physics.post_newtonian = saved_pn
				printerr("NBODYCHECK FAIL energy_native %s pn=%s: gd=%s native=%s" % [label, str(pn), String.num_scientific(gd_e), String.num_scientific(nat_e)])
				return false
	Physics.post_newtonian = saved_pn
	print("NBODYCHECK PASS energy_native (24, strong_pn, 269_heap, pn=false/true bit-exact)")
	return true

func _init() -> void:
	if not NBody.native_available():
		printerr("NBODYCHECK FAIL: native extension unavailable; equivalence cannot be checked")
		quit(1)
		return
	var frame_arg := OS.get_environment("FRAMES")
	var frames := int(frame_arg) if frame_arg != "" else 240
	var keys: PackedStringArray = OS.get_environment("KEYS").split(",", false) if OS.get_environment("KEYS") != "" else PackedStringArray(["solar", "alphacen", "trisolaris", "stellar_zoo", "bhmerger", "nsmerger", "sirius", "feeding", "threebody", SECULAR, NEON_EDGE])
	if frames <= 0 or (frame_arg != "" and not frame_arg.is_valid_int()) or keys.is_empty():
		printerr("NBODYCHECK FAIL: FRAMES must be positive and KEYS nonempty")
		quit(1)
		return
	for key in keys:
		if key != SECULAR and key != NEON_EDGE and not Presets.PRESETS.has(key):
			printerr("NBODYCHECK FAIL: unknown preset ", key)
			quit(1)
			return
	var failed := 0
	if not check_energy_native(): failed += 1
	for key in keys:
		# solar's 2e-4 yr cap makes ~500 substeps a frame; 60 frames still compares
		# 30 000 of them, and keeps the GDScript side inside the CI timeout.
		if not check(key, mini(frames, 60) if key in ["solar", SECULAR, NEON_EDGE] else frames): failed += 1
	print("NBODYCHECK DONE %d presets, %d failed (abs tolerance %s, relative tolerance %s)" % [keys.size(), failed, ABS_TOL, REL_TOL])
	quit(1 if failed > 0 else 0)
