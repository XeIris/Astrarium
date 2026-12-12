extends SceneTree

# Gravity-field, aerothermal, wind and planner models of the flight frame, each
# against an analytic expectation or a finer integration.
# Godot --headless --path . --script res://tools/flightphysicscheck.gd

var fails := 0

func check(name: String, ok: bool, value = null) -> void:
	if not ok: fails += 1
	print("%s %s%s" % ["ok  " if ok else "FAIL", name, "" if value == null else "  (%s)" % str(value)])

func body(name: String, mass_sun: float, radius_km: float, pos_m: DVec3 = DVec3.new(), vel_ms: DVec3 = DVec3.new()) -> Body:
	var b := Body.new()
	b.name = name; b.mass = mass_sun; b.radius = radius_km * Physics.AU_PER_KM; b.alive = true
	b.pos = pos_m.scaled(1.0 / Rocketry.AU_M)
	b.vel = vel_ms.scaled(Rocketry.YR_S / Rocketry.AU_M)
	return b

func vessel_at(parent: Body, bodies: Array) -> Vessel:
	return Vessel.new({ "vehicle": Vehicles.VEHICLES.ioncruiser, "parent": parent, "bodies": bodies, "payload": 0.0 })

## Right ascension of the ascending node about the flight pole (−Y), rad.
static func node_of(r: DVec3, v: DVec3) -> float:
	var h := DVec3.new().cross_vectors(r, v)
	return atan2(h.x, -h.z)

func zonal_native_parity() -> void:
	if not Orbit.native_zonal_available(): return
	var samples := 0
	var matched := true
	for field in [["Earth", 3.986e14], ["Moon", 4.903e12], ["Mars", 4.283e13], ["Jupiter", 1.267e17]]:
		var zonal: Dictionary = Rocketry.ZONAL[field[0]]
		var mu: float = field[1]
		var r := DVec3.new(1.04 * float(zonal.R), 0.03 * float(zonal.R), 0.01 * float(zonal.R))
		var speed := sqrt(mu / r.length())
		var v := DVec3.new(-0.021 * speed, 0.6 * speed, 0.77 * speed)
		for model in [null, zonal]:
			for peak in [false, true]:
				var native := Orbit.zonal_extremes(r, v, mu, model, 4600.25, peak, 7.0)
				var fallback := Orbit._zonal_extremes_gd(r, v, mu, model, 4600.25, peak, 7.0)
				matched = matched and native.to_byte_array() == fallback.to_byte_array()
				samples += 1
			for target in [0.0, 1.025 * float(zonal.R), 0.1 * float(zonal.R)]:
				var nr := r.clone(); var nv := v.clone()
				var gr := r.clone(); var gv := v.clone()
				var native := Orbit.zonal_coast(nr, nv, mu, model, 3600.125, nr, nv, target, 10.0)
				var fallback := Orbit._zonal_coast_gd(gr, gv, mu, model, 3600.125, gr, gv, target, 10.0)
				var n := PackedFloat64Array([native, nr.x, nr.y, nr.z, nv.x, nv.y, nv.z])
				var g := PackedFloat64Array([fallback, gr.x, gr.y, gr.z, gv.x, gv.y, gv.z])
				matched = matched and n.to_byte_array() == g.to_byte_array()
				samples += 1
	check("native and script zonal predictions agree byte for byte (%d cases)" % samples, matched)

func zonal_unresolved() -> void:
	var r := DVec3.new(7e6, 0.0, 0.0)
	var v := DVec3.new(0.0, 0.0, 7500.0)
	var r_out := DVec3.new()
	var v_out := DVec3.new()
	var mu := 3.986e14
	for h in [0.0, 1e-20]:
		var limits := Orbit.zonal_extremes(r, v, mu, null, 100.0, false, h)
		var t := Orbit.zonal_coast(r, v, mu, null, 100.0, r_out, v_out, 0.0, h)
		check("unresolvable zonal step returns no prediction", is_nan(limits[0]) and is_nan(limits[1])
			and t == INF and r_out.distance_to(r) == 0.0 and v_out.distance_to(v) == 0.0, h)

func wait_transfer(search: Mission.TransferSearch) -> bool:
	var deadline := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < deadline:
		if search.poll(): return true
		OS.delay_msec(1)
	search.finish()
	return false

## The largest relative difference across two priced windows' grids, best cost and
## departure v∞; INF if either is missing or the grids' shapes or failed cells differ.
static func window_drift(a: Dictionary, b: Dictionary) -> float:
	if a.is_empty() or b.is_empty() or a.get("pending", false) or b.get("pending", false): return INF
	if a.grid.size() != b.grid.size(): return INF
	var worst := maxf(absf(a.cost - b.cost) / absf(b.cost), a.v_dep.distance_to(b.v_dep) / b.v_dep.length())
	for i in a.grid.size():
		var ra: PackedFloat64Array = a.grid[i]
		var rb: PackedFloat64Array = b.grid[i]
		if ra.size() != rb.size(): return INF
		for j in ra.size():
			if is_inf(ra[j]) or is_inf(rb[j]):
				if ra[j] != rb[j]: return INF
				continue
			worst = maxf(worst, absf(ra[j] - rb[j]) / absf(rb[j]))
			if is_nan(worst): return INF
	return worst if not is_nan(worst) else INF

func transfer_worker(p_e: DVec3, v_e: DVec3, p_m: DVec3, v_m: DVec3) -> void:
	var sun := body("Sun", 1.0, 695700.0)
	var earth := body("Earth", Rocketry.M_EARTH_SUN, 6371.0, p_e, v_e)
	var mars := body("Mars", 3.227e-7, 3389.5, p_m, v_m)
	var v := vessel_at(earth, [sun, earth, mars])
	var search := Mission.TransferSearch.new()
	var rp := Mission.park_radius(earth)
	var ra := Mission.park_radius(mars)
	var pending := Mission.porkchop_window(v, earth, mars, sun, rp, ra, 40, 15, search)
	check("a cold transfer returns pending to the caller", pending.get("pending", false))
	var ready := wait_transfer(search)
	check("the transfer worker publishes the completed window", ready)
	if not ready: return
	# Inside the cache's lifetime, the clock can pass the cached winner's departure.
	var window: Mission.TransferWindow = Mission._pork_cache.values()[0]
	var first := window.price(rp, ra, window.now)
	var later := window.price(rp, ra, window.now + float(first.t_dep) + 86400.0)
	check("a departure that has passed cannot remain the cached best transfer",
		not later.is_empty() and float(later.t_dep) > 0.0, "next departure in %.1f d" % (float(later.get("t_dep", 0.0)) / 86400.0))
	var stale := Mission.porkchop_window(v, earth, mars, sun, rp, ra, 40, 15, search)
	var priced := Mission.porkchop_window(v, earth, mars, sun, rp + 100000.0, ra, 40, 15, search)
	Mission._pork_cache.clear()
	var direct := Mission.porkchop_window(v, earth, mars, sun, rp + 100000.0, ra)
	# Bit-identical on macOS and Linux. On Windows the worker's libm results can
	# differ from the main thread's in the last bits, so compare to 1e-12. The stale
	# price at the old radius differs by ~1e-2.
	var drift := window_drift(priced, direct)
	var moved := window_drift(stale, direct)
	check("a changed parking radius reprices the worker's arcs and matches the synchronous grid",
		drift <= 1e-12 and moved > 1e-6 and priced.t_dep == direct.t_dep and priced.tof == direct.tof,
		"relative drift %s, stale price %s" % [String.num_scientific(drift), String.num_scientific(moved)])
	var new_v := vessel_at(earth, [sun, earth, mars])
	var cold := Mission.porkchop_window(new_v, earth, mars, sun, rp, ra, 40, 15, search)
	check("a new vessel starts with a fresh transfer window", cold.get("pending", false) and wait_transfer(search))
	# A live vessel reuses its cached window across a 2-day drift (well within synodic/50).
	earth.pos.add_in(earth.vel.scaled(2.0 / 365.25))
	new_v.coord += 2.0 * 86400.0
	var reused := Mission.porkchop_window(new_v, earth, mars, sun, rp, ra, 40, 15, search)
	check("a live vessel reuses its transfer window within synodic/50", not reused.get("pending", false) and not reused.is_empty())
	# A shared Hangar scratch key shares across vessels at the same state, and invalidates on velocity edit.
	var h1 := vessel_at(earth, [sun, earth, mars]); h1.set_meta(&"transfer_cache_key", "hangar:test")
	var h2 := vessel_at(earth, [sun, earth, mars]); h2.set_meta(&"transfer_cache_key", "hangar:test")
	var w1 := Mission.porkchop_window(h1, earth, mars, sun, rp, ra, 20, 8)
	var before_size := Mission._pork_cache.size()
	var w2 := Mission.porkchop_window(h2, earth, mars, sun, rp, ra, 20, 8, search)
	check("shared transfer_cache_key hits across distinct scratch vessels",
		not w1.is_empty() and not w2.get("pending", false) and Mission._pork_cache.size() == before_size)
	earth.vel.scale_in(-1.0)
	var w3 := Mission.porkchop_window(h2, earth, mars, sun, rp, ra, 20, 8, search)
	check("shared transfer_cache_key misses when body velocity changes", w3.get("pending", false) and wait_transfer(search))
	earth.vel.scale_in(-1.0)
	sun.mass *= 1.1
	cold = Mission.porkchop_window(v, earth, mars, sun, rp, ra, 40, 15, search)
	check("a changed primary mass starts a fresh transfer window", cold.get("pending", false))
	Mission.invalidate_transfers()
	var finished := wait_transfer(search)
	check("an invalidated worker cannot repopulate the transfer cache", finished and Mission._pork_cache.is_empty())
	search.finish()

func vapour_profile_check() -> void:
	# Stepped 8-gon cylinder (vertices on 45° multiples) catches both COW write-back and octant boundary bugs.
	var craft := CraftModel.Craft.new()
	craft.height = 20.0
	craft.group = Node3D.new()
	craft.group.name = "test_oct_rocket"
	var st := CraftModel.CraftStage.new()
	st.key = "core"
	st.group = Node3D.new()
	craft.group.add_child(st.group)
	craft.stages.append(st)
	for seg in [[0.0, 10.0, 2.0, 2.0], [10.0, 20.0, 2.0, 0.5]]:
		var cm := CylinderMesh.new()
		cm.radial_segments = 8
		cm.rings = 1
		cm.bottom_radius = float(seg[2])
		cm.top_radius = float(seg[3])
		cm.height = float(seg[1]) - float(seg[0])
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		mi.position.y = 0.5 * (float(seg[0]) + float(seg[1]))
		st.group.add_child(mi)
	var prof := Vapour.radius_profile(craft, 40)
	var r: PackedFloat64Array = prof.r
	var body_r := r[10]
	var nose_r := r[35]
	var sh := Vapour.find_shoulders(r, prof.dy, prof.stage)
	check("Vapour.radius_profile resolves an 8-gon body and finds its shoulder",
		absf(body_r - 2.0) < 0.05 and nose_r < body_r - 0.5 and not sh.is_empty(),
		"body_r=%.3f nose_r=%.3f shoulders=%d" % [body_r, nose_r, sh.size()])
	craft.group.free()

func _init() -> void:
	zonal_native_parity()
	zonal_unresolved()
	vapour_profile_check()
	# Zonal acceleration is minus the gradient of the zonal potential.
	for name in ["Earth", "Mars", "Moon"]:
		var z: Dictionary = Rocketry.ZONAL[name]
		var mu := 3.986e14 if name == "Earth" else (4.283e13 if name == "Mars" else 4.903e12)
		var worst := 0.0
		for p in [DVec3.new(7.0e6, -2.0e6, 1.0e6), DVec3.new(1.0e6, 6.9e6, -3.0e5), DVec3.new(-4.0e6, -4.5e6, 3.0e6)]:
			var pp: DVec3 = p.scaled(float(z.R) / 6.378e6 * 1.1)
			var a := Rocketry.zonal_accel(z, mu, pp, DVec3.new())
			var e := 1.0
			var g := DVec3.new(
				-(Rocketry.zonal_potential(z, mu, pp.clone().add_in(DVec3.new(e, 0, 0))) - Rocketry.zonal_potential(z, mu, pp.clone().sub_in(DVec3.new(e, 0, 0)))) / (2.0 * e),
				-(Rocketry.zonal_potential(z, mu, pp.clone().add_in(DVec3.new(0, e, 0))) - Rocketry.zonal_potential(z, mu, pp.clone().sub_in(DVec3.new(0, e, 0)))) / (2.0 * e),
				-(Rocketry.zonal_potential(z, mu, pp.clone().add_in(DVec3.new(0, 0, e))) - Rocketry.zonal_potential(z, mu, pp.clone().sub_in(DVec3.new(0, 0, e)))) / (2.0 * e))
			worst = maxf(worst, g.sub_in(a).length() / a.length())
		check("%s zonal acceleration is −∇Φ" % name, worst < 1e-5, worst)

	# ISS nodal regression: dΩ/dt = −3/2·n·J2·(R/a)²·cos i ≈ −5°/day.
	var earth := body("Earth", Rocketry.M_EARTH_SUN, 6371.0)
	for rails in [false, true]:
		var v := vessel_at(earth, [earth])
		v.place_in_orbit(400000.0, 51.6, 0.0)
		var a0 := v.r.length()
		var n0 := node_of(v.r, v.v)
		for i in 1440: v.step(60.0, { "rails": rails })
		var dnode := wrapf(node_of(v.r, v.v) - n0, -PI, PI) * 180.0 / PI
		var mu: float = v.env.mu
		var want := -1.5 * sqrt(mu / pow(a0, 3.0)) * 1.08262668e-3 * pow(6378137.0 / a0, 2.0) * cos(deg_to_rad(51.6)) * 86400.0 * 180.0 / PI
		check("ISS node regresses %.3f°/day (J2 alone: %.3f) %s" % [dnode, want, "on rails" if rails else "under RK4"],
			absf(dnode / want - 1.0) < 0.03 and dnode < -4.8 and dnode > -5.3)

	# Stage interpolation: a coast past a moving Moon, at the 60 s substep, against 1 s.
	var moon_r := 384400e3
	var mu_em := Rocketry.GM_SUN * Rocketry.M_EARTH_SUN * (1.0 + 0.0123)
	var w := sqrt(mu_em / pow(moon_r, 3.0))
	var finals := []
	for mode in ["fine", "interp", "end"]:
		var e2 := body("Earth", Rocketry.M_EARTH_SUN, 6371.0)
		var m2 := body("Moon", Rocketry.M_EARTH_SUN * 0.0123, 1737.4)
		var t := [0.0]
		var place := func() -> void:
			var th: float = w * t[0]
			m2.pos = DVec3.new(moon_r * cos(th), 0.0, moon_r * sin(th)).scale_in(1.0 / Rocketry.AU_M)
			m2.vel = DVec3.new(-moon_r * w * sin(th), 0.0, moon_r * w * cos(th)).scale_in(Rocketry.YR_S / Rocketry.AU_M)
		place.call()
		var v := vessel_at(e2, [e2, m2])
		v.place_in_orbit(300000e3, 0.0, 0.25)
		v.v.scale_in(0.9)
		v.interpolate_stages = mode != "end"
		var adv := func(sec: float) -> float:
			t[0] += sec
			place.call()
			return sec
		var frame := 1.0 if mode == "fine" else 600.0
		var total := 0.0
		while total < 2.0 * 86400.0 - 1e-6:
			total += v.step(frame, { "advance_world": adv })
		finals.append(v.r.clone())
	var err_i: float = (finals[1] as DVec3).clone().sub_in(finals[0]).length()
	var err_e: float = (finals[2] as DVec3).clone().sub_in(finals[0]).length()
	check("RK4 stages that see the Moon move cut the coast error (%s m vs %s m)" % [String.num_scientific(err_i), String.num_scientific(err_e)], err_i < 0.3 * err_e)

	# Radiative heating: none below the tables, rising steeply, Stardust-like at 12.6 km/s.
	var air = Rocketry.flight_env(earth).atm
	check("no shock-layer radiation at orbital speed", Rocketry.radiative_heat_flux(1e-4, 7800.0, 1.0, air) == 0.0)
	var q_sd := Rocketry.radiative_heat_flux(1e-4, 12600.0, 0.23, air) / 1e4
	check("Stardust-like entry radiates 100–300 W/cm² (%.0f)" % q_sd, q_sd > 100.0 and q_sd < 300.0)
	check("radiation grows with speed", Rocketry.radiative_heat_flux(3e-4, 11000.0, 2.0, air) > Rocketry.radiative_heat_flux(3e-4, 10000.0, 2.0, air))
	var mars := body("Mars", 3.2271e-7, 3389.5)
	var co2 = Rocketry.flight_env(mars).atm
	check("Mars entry at 7.5 km/s radiates in CO₂", Rocketry.radiative_heat_flux(3e-4, 7500.0, 1.0, co2) > 0.0)
	check("Mars and Venus use the CO₂ Sutton–Graves constant", Rocketry.heat_flux(1e-4, 6000.0, 1.0, co2) > Rocketry.heat_flux(1e-4, 6000.0, 1.0, air) * 1.08)

	# Wind: the jet at 12 km near 35°, easterly trades at the equator, still air aloft.
	check("a 35 m/s westerly jet at 12 km, 35° N", absf(Rocketry.zonal_wind(air, 12000.0, deg_to_rad(35.0)) - 35.0) < 1.0)
	check("easterly trade winds at the equator", Rocketry.zonal_wind(air, 500.0, 0.0) < -4.0)
	check("no wind at 60 km", absf(Rocketry.zonal_wind(air, 60000.0, deg_to_rad(35.0))) < 0.5)
	Rocketry.winds_enabled = true
	var vw := vessel_at(earth, [earth])
	vw.place_on_pad(35.0, 0.0)
	vw.r.scale_in((6371e3 + 12000.0) / vw.r.length())
	var still := DVec3.new().set_v(0.0, -float(vw.env.rotRate), 0.0).cross_vectors(DVec3.new().set_v(0.0, -float(vw.env.rotRate), 0.0), vw.r)
	var rel := vw.airspeed(vw.r, still, DVec3.new())
	check("the airspeed of a body turning with the ground is the jet", absf(rel.length() - 35.0) < 1.0, rel.length())
	check("the ground velocity of that body is zero: wheels and sites see no wind", vw.ground_velocity(vw.r, still, DVec3.new()).length() < 1e-9)
	Rocketry.winds_enabled = false
	check("winds are off unless asked for", vw.airspeed(vw.r, still, DVec3.new()).length() < 1e-6)

	# The coast's flown extremes: a conic's apsides without zonal terms; under J2 the
	# peak of a coast from 112 km moves by km (the cutoff's correction).
	var ve := vessel_at(earth, [earth])
	ve.place_in_orbit(112000.0, 28.5, 0.0)
	ve.v.scale_in(1.0062)
	var mu_e: float = ve.env.mu
	var el0 := Orbit.elements(ve.r, ve.v, mu_e)
	var flat := Orbit.zonal_extremes(ve.r, ve.v, mu_e, null, float(el0.period), false, 5.0)
	check("without zonal terms the flown extremes are the conic's apsides (%.1f, %.1f m)" % [flat[0] - float(el0.rp), flat[1] - float(el0.ra)],
		absf(flat[0] - float(el0.rp)) < 5.0 and absf(flat[1] - float(el0.ra)) < 5.0)
	var peak := Orbit.zonal_extremes(ve.r, ve.v, mu_e, ve.env.zonal, float(el0.period), true, 5.0)
	var el_j := Orbit.elements(ve.r, ve.v, Rocketry.effective_mu(ve.env.zonal, mu_e, ve.r, ve.v))
	check("under J2 the coast's peak differs from the averaged conic's apoapsis by km (%.0f m)" % (peak[1] - float(el_j.ra)),
		absf(peak[1] - float(el_j.ra)) > 500.0 and absf(peak[1] - float(el_j.ra)) < 15000.0)

	# The deorbit predictor's coast: the conic without zonal terms, stopping where the
	# radius falls through entry interface.
	var vd := vessel_at(earth, [earth])
	vd.place_in_orbit(290000.0, 51.6, 0.0)
	vd.v.scale_in(0.9915)
	var el_d := Orbit.elements(vd.r, vd.v, mu_e)
	var r_ei := float(vd.env.radius) + 121920.0
	var cr := DVec3.new(); var cv := DVec3.new(); var kr := DVec3.new(); var kv := DVec3.new()
	var t_k := Orbit.time_to_radius_descending(el_d, mu_e, r_ei)
	Orbit.propagate(vd.r, vd.v, mu_e, t_k, kr, kv)
	var t_c := Orbit.zonal_coast(vd.r, vd.v, mu_e, null, 6000.0, cr, cv, r_ei)
	check("the zonal coast without zonal terms reaches entry interface when the conic does (%.3f s, %.2f m off it)" % [t_c - t_k, cr.length() - r_ei],
		absf(t_c - t_k) < 0.01 and absf(cr.length() - r_ei) < 0.1)
	Orbit.zonal_coast(vd.r, vd.v, mu_e, null, float(el_d.period) * 0.4, cr, cv)
	Orbit.propagate(vd.r, vd.v, mu_e, float(el_d.period) * 0.4, kr, kv)
	check("and carries a state for a span as the conic does (%.2f m)" % cr.distance_to(kr), cr.distance_to(kr) < 5.0)

	# The sky's multiple scattering: positive, bluer than red at the ground by day, and a
	# gain below single scattering's 15 so the noon zenith keeps its calibration.
	var psi := func(j: int, i: int, c: int) -> float: return float(SkyMS.PSI[(j * SkyMS.N_MU + i) * 3 + c])
	check("multiple scattering lights the ground-level noon sky, bluer than red",
		psi.call(0, SkyMS.N_MU - 1, 1) > 0.0 and psi.call(0, SkyMS.N_MU - 1, 2) > psi.call(0, SkyMS.N_MU - 1, 0))
	check("the sky table is %d × %d RGB" % [SkyMS.N_MU, SkyMS.N_H], SkyMS.PSI.size() == SkyMS.N_MU * SkyMS.N_H * 3 and SkyMS.GAIN > 5.0 and SkyMS.GAIN < 15.0)

	# A stage's Cd table replaces the generic curve.
	var table := { "source": "test", "rows": [[0.0, 0.2], [1.0, 0.6], [3.0, 0.3]] }
	check("a Cd table interpolates by Mach", absf(Rocketry.drag_coefficient(2.0, table) - 0.45) < 1e-12 and Rocketry.drag_coefficient(9.0, table) == 0.3)
	var tables := 0
	var sourced := true
	for key in Vehicles.VEHICLES:
		for st in Vehicles.VEHICLES[key].stages:
			for k in ["cdTable", "cdBase"]:
				var t = st.get(k)
				if t == null: continue
				tables += 1
				var rows: Array = t.rows
				sourced = sourced and str(t.get("source", "")) != "" and rows.size() >= 2
				for i in range(1, rows.size()): sourced = sourced and float(rows[i][0]) > float(rows[i - 1][0])
	check("every vehicle drag table names its source and ascends in Mach (%d tables)" % tables, sourced and tables >= 4)
	check("the S-IC's table peaks transonic and turns negative with the plume past Mach 7",
		Rocketry.drag_coefficient(1.2, Vehicles.SATURN_SIC_CA) > 0.8 and Rocketry.drag_coefficient(7.5, Vehicles.SATURN_SIC_CA) < 0.0)

	# Porkchop against Hohmann on circular coplanar orbits.
	var mu_s := Rocketry.GM_SUN
	var r1 := Rocketry.AU_M
	var r2 := 1.524 * Rocketry.AU_M
	var h := Orbit.hohmann(mu_s, r1, r2)
	var p_e := DVec3.new(r1, 0.0, 0.0)
	var v_e := DVec3.new(0.0, 0.0, sqrt(mu_s / r1))
	var th0 := deg_to_rad(10.0)
	var p_m := DVec3.new(r2 * cos(th0), 0.0, r2 * sin(th0))
	var v_m := DVec3.new(-sin(th0), 0.0, cos(th0)).scale_in(sqrt(mu_s / r2))
	var deps := []
	for i in 120: deps.append(float(h.synodic) * 1.1 * i / 119.0)
	var tofs := []
	for j in 21: tofs.append(float(h.tof) * lerpf(0.8, 1.2, j / 20.0))
	var pc := Orbit.porkchop(p_e, v_e, mu_s, p_m, v_m, mu_s, mu_s, deps, tofs, func(a: float, b: float) -> float: return a + b)
	var wait := Mission.window_wait(th0, h.phase, sqrt(mu_s / pow(r1, 3.0)), sqrt(mu_s / pow(r2, 3.0)))
	check("porkchop's best Δv is within 3%% of Hohmann's (%.0f vs %.0f m/s)" % [pc.best.cost, h.dv], absf(pc.best.cost / h.dv - 1.0) < 0.03)
	check("porkchop's window opens with Hohmann's (%.1f vs %.1f d)" % [pc.best.t_dep / 86400.0, wait / 86400.0], absf(pc.best.t_dep - wait) < 0.03 * float(h.synodic))
	# Mars's real eccentricity moves the window and its cost away from the circular estimate.
	var e_m := 0.0934
	var rp := 1.5237 * Rocketry.AU_M * (1.0 - e_m)
	var p_me := DVec3.new(rp * cos(th0), 0.0, rp * sin(th0))
	var v_me := DVec3.new(-sin(th0), 0.0, cos(th0)).scale_in(sqrt(mu_s * (1.0 + e_m) / rp))
	var pce := Orbit.porkchop(p_e, v_e, mu_s, p_me, v_me, mu_s, mu_s, deps, tofs, func(a: float, b: float) -> float: return a + b)
	check("an eccentric Mars moves the best window by days (%.1f d)" % ((pce.best.t_dep - pc.best.t_dep) / 86400.0), absf(pce.best.t_dep - pc.best.t_dep) > 2.0 * 86400.0)
	transfer_worker(p_e, v_e, p_me, v_me)

	azimuths()
	aerocapture()
	aerobraking()
	figure()
	jupiter_j2()
	sail()
	losses()
	boiloff()
	ablation()
	lagrange()
	skies()
	tesseral()
	thermosphere()
	blackout()
	print("flightphysicscheck: %s" % ("PASS" if fails == 0 else "%d FAIL" % fails))
	quit(1 if fails > 0 else 0)

# Normalized Legendre values, −∇ of the tesseral potential, a turned body turning its
# field, and the size of the Moon's mascons and Earth's C22.
# WGS-84: the surface at the equator and pole, a pad's height and geodetic latitude,
# and ground contact on the ellipsoid.
func figure() -> void:
	var earth := body("Earth", Rocketry.M_EARTH_SUN, 6371.0088)
	var v := vessel_at(earth, [earth])
	var eq := Rocketry.surface_radius(v.env, DVec3.new(1.0, 0.0, 0.0))
	var po := Rocketry.surface_radius(v.env, DVec3.new(0.0, -1.0, 0.0))
	# The body's radius goes through AU, which costs a few metres.
	check("WGS-84 a %.3f km, b %.3f km" % [eq / 1000.0, po / 1000.0], absf(eq / 6378137.0 - 1.0) < 1e-6 and absf(po / 6356752.314 - 1.0) < 1e-6)
	v.place_on_pad(28.608402, -80.604201)
	var r := v.r.length()
	var psi := asin(-v.r.y / r)
	# Geocentric latitude from geodetic: tan ψ = (1 − f)²·tan φ.
	var want_psi := atan(pow(1.0 - 1.0 / 298.257223563, 2.0) * tan(deg_to_rad(28.608402)))
	check("KSC on the ellipsoid: altitude %.3f m, geocentric latitude %.4f° (want %.4f°), %.2f km from the centre" % [v.altitude(), rad_to_deg(psi), rad_to_deg(want_psi), r / 1000.0],
		absf(v.altitude()) < 1e-3 and absf(psi - want_psi) < 1e-9 and absf(r - 6373.29e3) < 50.0)
	# Dropped from 5 m over the pole (the ion cruiser breaks up past 200 Pa) it meets the
	# polar surface, 21 km inside the equatorial radius.
	var vp := vessel_at(earth, [earth])
	vp.r.set_v(0.0, -(po + 5.0), 0.0); vp.v.set_v(0.0, 0.0, 0.0)
	vp.phase = Vessel.PHASE.DESCENT
	var fell := 0.0
	while fell < 20.0:
		fell += vp.step(0.05)
		if vp.phase == Vessel.PHASE.LANDED or vp.phase == Vessel.PHASE.DESTROYED: break
	check("a fall at the pole meets the ground at the polar radius (%.1f m, within a step)" % vp.altitude(),
		vp.phase in [Vessel.PHASE.LANDED, Vessel.PHASE.DESTROYED] and absf(vp.r.length() - po) < 0.6)

# Jupiter's J2 (Juno): the node of a 2 R_J orbit at 30° regresses at −3/2·n·J2·(R/a)²·cos i.
func jupiter_j2() -> void:
	var jup := body("Jupiter", 9.5459e-4, 69911.0)
	var v := vessel_at(jup, [jup])
	v.place_in_orbit_radius(2.0 * 71492e3, 30.0, 0.0)
	var a0 := v.r.length()
	var n0 := node_of(v.r, v.v)
	var mu: float = v.env.mu
	var T := TAU * sqrt(pow(a0, 3.0) / mu)
	var t := 0.0
	while t < 2.0 * T: t += v.step(60.0)
	var dn := wrapf(node_of(v.r, v.v) - n0, -PI, PI)
	var want := -1.5 * sqrt(mu / pow(a0, 3.0)) * 0.0146965063 * 0.25 * cos(deg_to_rad(30.0)) * t
	check("Jupiter's J2 regresses a 2 R_J node %.3f° in two orbits (J2 alone %.3f°)" % [rad_to_deg(dn), rad_to_deg(want)],
		absf(dn / want - 1.0) < 0.05)

# A solar sail at 1 AU: P(1 + ρ)A/m facing the Sun, P·A·cos α·[(1 − ρ)û + 2ρ cos α n̂]
# tilted, nothing edge on or in a planet's shadow; held facing the Sun on a circular
# orbit at the reduced gravity μ(1 − β), it stays circular.
func sail() -> void:
	var au := Rocketry.AU_M
	var sun := body("Sun", 1.0, 696000.0)
	sun.luminosity = 1.0
	var v := Vessel.new({ "vehicle": Vehicles.VEHICLES.solarsail, "parent": sun, "bodies": [sun], "payload": 0.0 })
	v.r.set_v(au, 0.0, 0.0); v.v.set_v(0.0, 0.0, 0.0)
	v.phase = Vessel.PHASE.ORBIT
	var m := v.mass
	var P := 3.828e26 / (4.0 * PI * au * au * Rocketry.C_MS)
	var face := func(dir: DVec3) -> void: v.q = DQuat.new().set_from_unit_vectors(Vessel.BODY_FWD, DQuat.nrm(dir.clone()))
	var rad := func() -> DVec3:
		var a := v.accel(v.r, v.v, DVec3.new())
		return a.sub_in(v.gravity(v.r, DVec3.new()))
	face.call(DVec3.new(-1.0, 0.0, 0.0))
	var a0: DVec3 = rad.call()
	var want := P * (1.0 + 0.91) * 1653.0 / m
	check("sail facing the Sun at 1 AU: %.4f mm/s² outward (want %.4f)" % [a0.x * 1000.0, want * 1000.0], absf(a0.x / want - 1.0) < 1e-9 and absf(a0.y) + absf(a0.z) < 1e-15)
	var al := deg_to_rad(35.0)
	face.call(DVec3.new(-cos(al), 0.0, sin(al)))
	var a1: DVec3 = rad.call()
	var n := DVec3.new(cos(al), 0.0, -sin(al))
	var w1 := DVec3.new(1.0, 0.0, 0.0).scale_in(P * 1653.0 * cos(al) * 0.09 / m).add_in(n.scale_in(P * 1653.0 * 2.0 * 0.91 * cos(al) * cos(al) / m))
	check("sail at 35°: absorbed along the light, reflected along the normal", a1.clone().sub_in(w1).length() < 1e-12 * want)
	face.call(DVec3.new(0.0, 0.0, 1.0))
	check("sail edge on: no push", (rad.call() as DVec3).length() < 1e-12 * want)
	var earth := body("Earth", Rocketry.M_EARTH_SUN, 6371.0, DVec3.new(au, 0.0, 0.0))
	var ve := Vessel.new({ "vehicle": Vehicles.VEHICLES.solarsail, "parent": earth, "bodies": [sun, earth], "payload": 0.0 })
	ve.r.set_v(-8000e3, 0.0, 0.0); ve.v.set_v(0.0, 0.0, 0.0); ve.phase = Vessel.PHASE.ORBIT
	ve.q = DQuat.new().set_from_unit_vectors(Vessel.BODY_FWD, DVec3.new(-1.0, 0.0, 0.0))
	var lit := ve.accel(ve.r, ve.v, DVec3.new()).sub_in(ve.gravity(ve.r, DVec3.new())).length()
	ve.r.set_v(8000e3, 0.0, 0.0)
	var dark := ve.accel(ve.r, ve.v, DVec3.new()).sub_in(ve.gravity(ve.r, DVec3.new())).length()
	check("sail in Earth's shadow: %s m/s² lit, %s in shadow" % [String.num_scientific(lit), String.num_scientific(dark)], lit > 0.9 * want and dark == 0.0)
	# β = a_rad·r²/μ; a circular orbit at v = √(μ(1 − β)/r) stays at 1 AU.
	var mu := Rocketry.GM_SUN
	var beta := want * au * au / mu
	v.r.set_v(au, 0.0, 0.0); v.v.set_v(0.0, 0.0, sqrt(mu * (1.0 - beta) / au))
	var r_lo := INF; var r_hi := -INF
	for i in 24 * 60:
		face.call(v.r.clone().negate_in())
		v.step(1800.0, { "rails": false })
		r_lo = minf(r_lo, v.r.length()); r_hi = maxf(r_hi, v.r.length())
	# Without the sail's push the same start would swing ~500 000 km.
	check("held facing the Sun at β = %s, a 30-day arc stays within %.0f km of 1 AU" % [String.num_scientific(beta), maxf(au - r_lo, r_hi - au) / 1000.0],
		maxf(au - r_lo, r_hi - au) < 100e3)

# Δv accounting: the LM burning from rest over the Moon, its thrust held 37° off the
# vertical, so gravity turns the velocity away from it: Δ|v| = ideal − gravity − steering.
func losses() -> void:
	var moon := body("Moon", Rocketry.M_EARTH_SUN * 0.0123, 1737.4)
	var v := Vessel.new({ "vehicle": Vehicles.VEHICLES.lm, "parent": moon, "bodies": [moon], "payload": 0.0 })
	v.r.set_v(0.0, 0.0, 1737.4e3 + 20000.0); v.v.set_v(0.0, 0.0, 0.0)
	v.q = DQuat.new().set_from_unit_vectors(Vessel.BODY_FWD, DVec3.new(0.6, 0.0, 0.8))
	v.phase = Vessel.PHASE.DESCENT
	v.throttle = 1.0
	for i in 600: v.step(1.0 / 60.0)
	var t := v.telemetry
	var rest := float(t.dvIdeal) - float(t.lossGravity) - float(t.lossSteering) - float(t.lossDrag)
	check("Δv losses: %.2f m/s gained = %.2f ideal − %.2f gravity − %.2f steering" % [v.v.length(), t.dvIdeal, t.lossGravity, t.lossSteering],
		absf(v.v.length() - rest) < 0.002 * float(t.dvIdeal) and float(t.lossGravity) > 5.0 and float(t.lossSteering) > 1.0)

# Boil-off: the S-IVB coasting an hour in orbit loses q″·A·(f/h_fuel + (1 − f)/h_ox),
# nothing on the pad or while it fires; slosh's first mode at ξ = 1.841.
func boiloff() -> void:
	var earth := body("Earth", Rocketry.M_EARTH_SUN, 6371.0)
	var v := Vessel.new({ "vehicle": Vehicles.VEHICLES.saturnv, "parent": earth, "bodies": [earth], "payload": 0.0 })
	v.stage(true); v.stage(true); v.stage(true)
	var sivb = v._first_attached()
	v.place_in_orbit(185000.0, 32.5, 0.0)
	var p0: float = sivb.prop
	var t := 0.0
	while t < 3600.0: t += v.step(10.0)
	var c: Dictionary = Vessel.CRYO["LH2/LOX"]
	var vf := 1.0 / float(c.fuel[0]); var vo := float(c.mr) / float(c.ox[0])
	var q := Vessel.BOIL_FLUX * PI * float(sivb.spec.D) * float(sivb.spec.L) * 0.85
	var want := q * (vf / (vf + vo) / float(c.fuel[1]) + vo / (vf + vo) / float(c.ox[1])) * t
	check("S-IVB boils %.1f kg in an hour's coast (q″·A/h_fg: %.1f)" % [p0 - sivb.prop, want], absf((p0 - sivb.prop) / want - 1.0) < 1e-6)
	var pad := Vessel.new({ "vehicle": Vehicles.VEHICLES.saturnv, "parent": earth, "bodies": [earth], "payload": 0.0 })
	pad.place_on_pad(28.6, 0.0)
	var pp: float = pad.stages[0].prop
	pad.step(60.0)
	check("nothing boils on the pad (the ground tops it up)", pad.stages[0].prop == pp)
	var R := float(sivb.spec.D) * 0.5
	var sl := v.slosh(9.8, 0.0)
	var h: float = sivb.prop / float(sivb.prop0) * float(sivb.spec.L) * 0.85
	var f1 := sqrt(1.841 * 9.8 / R * tanh(1.841 * h / R)) / TAU
	check("slosh's first mode at 1 g in the S-IVB: %.3f Hz" % sl[0], absf(sl[0] - f1) < 1e-9 and sl[0] > 0.2 and sl[0] < 0.4)
	check("no slosh mode unsettled in a coast", is_nan(v.slosh(0.0, 0.0)[1]))

# Ablation: MSL's PICA under 1 MW/m² for 100 s recedes (q − εσT_rr⁴)·t/(ρQ*), loses that
# depth over its area, and burns through once it has receded its thickness.
func ablation() -> void:
	var mars := body("Mars", 3.2271e-7, 3389.5)
	var v := Vessel.new({ "vehicle": Vehicles.VEHICLES.skycrane, "parent": mars, "bodies": [mars], "payload": 0.0 })
	var m0 := v.mass
	for i in 100: v._ablate(1.0e6, 1.0)
	var hs: Dictionary = v._first_attached().spec.heatShield
	var want := (1.0e6 - 0.85 * 5.670374419e-8 * pow(1500.0, 4.0)) * 100.0 / (float(hs.rho) * float(hs.qstar))
	var ss = v.shield_state()
	check("PICA at 1 MW/m² for 100 s recedes %.2f mm (want %.2f) and sheds %.1f kg" % [ss[0] * 1000.0, want * 1000.0, m0 - v.mass],
		absf(ss[0] / want - 1.0) < 1e-9 and absf((m0 - v.mass) - want * float(hs.rho) * float(hs.area)) < 1e-6)
	v._ablate(1.0e5, 1000.0)
	check("under its own re-radiation (0.1 MW/m²) it does not recede", absf(v.shield_state()[0] - ss[0]) < 1e-15)
	v.r.set_v(3389.5e3 + 50e3, 0.0, 0.0); v.phase = Vessel.PHASE.ENTRY
	v._first_attached().recession = float(hs.thickness)
	v.check_structure(Vessel.Sample.new(), 0.0)
	check("a shield receded through its thickness is a burn-through", v.phase == Vessel.PHASE.DESTROYED and str(v.failure).contains("burned through"))

func tesseral() -> void:
	var sp := 0.3; var cp := sqrt(1.0 - sp * sp)
	var P := Rocketry._legendre(3, sp, cp)
	var want := [1.0, sqrt(3.0) * sp, sqrt(3.0) * cp, sqrt(5.0) * 0.5 * (3.0 * sp * sp - 1.0), sqrt(15.0) * sp * cp,
		sqrt(15.0) * 0.5 * cp * cp, 0.0, 0.0, 0.0, sqrt(35.0 / 8.0) * cp * cp * cp]
	var worst := 0.0
	for k in want.size():
		if k in [6, 7, 8]: continue
		worst = maxf(worst, absf(P[k] - float(want[k])))
	check("normalized P̄nm against closed forms", worst < 1e-12, worst)
	for name in ["Earth", "Moon"]:
		var f: Dictionary = Rocketry.TESSERAL[name]
		var mu := 3.986004418e14 if name == "Earth" else LunarGravity.GM
		var R := float(f.R)
		var bad := 0.0
		for p in [DVec3.new(1.05, -0.3, 0.4), DVec3.new(-0.2, 0.9, 0.6), DVec3.new(0.5, 0.1, -1.0)]:
			var pp: DVec3 = DQuat.nrm(p.clone()).scale_in(R * 1.06)
			var th := 0.7
			var a := Rocketry.tesseral_accel(f, mu, pp, th, DVec3.new())
			var e := 0.5
			var g := DVec3.new()
			for ax in 3:
				var d := DVec3.new(e if ax == 0 else 0.0, e if ax == 1 else 0.0, e if ax == 2 else 0.0)
				var u1 := Rocketry.tesseral_potential(f, mu, pp.clone().add_in(d), th)
				var u0 := Rocketry.tesseral_potential(f, mu, pp.clone().sub_in(d), th)
				g.set(["x", "y", "z"][ax], -(u1 - u0) / (2.0 * e))
			bad = maxf(bad, g.sub_in(a).length() / a.length())
			# Turning the body by δ and the point with it leaves the field's pull turned by δ.
			var dl := 0.4
			var q := DVec3.new(pp.x * cos(dl) - pp.z * sin(dl), pp.y, pp.x * sin(dl) + pp.z * cos(dl))
			var b := Rocketry.tesseral_accel(f, mu, q, th + dl, DVec3.new())
			var bb := DVec3.new(a.x * cos(dl) - a.z * sin(dl), a.y, a.x * sin(dl) + a.z * cos(dl))
			bad = maxf(bad, bb.sub_in(b).length() / a.length())
		check("%s tesseral field is −∇Φ and turns with the body" % name, bad < 1e-5, bad)
	# Mascons: the degree-16 field's pull 100 km over the Moon is a few hundred mGal.
	var moon: Dictionary = Rocketry.TESSERAL.Moon
	var big := 0.0
	for i in 64:
		var lon := TAU * i / 64.0
		for lat in [-0.6, -0.2, 0.2, 0.6]:
			var pp := DVec3.new(cos(lat) * cos(lon), -sin(lat), cos(lat) * sin(lon)).scale_in(LunarGravity.R_REF + 1.0e5)
			big = maxf(big, Rocketry.tesseral_accel(moon, LunarGravity.GM, pp, 0.0, DVec3.new()).length())
	check("the Moon's tesseral pull at 100 km peaks at 10–100 mGal·10 (%.0f mGal)" % (big * 1e5), big > 1e-3 and big < 1e-2)
	# Earth's C22 at LEO: 3·μ/r²·(R/r)²·C22 (unnormalized), within a factor of the
	# sectoral term alone.
	var e_f: Dictionary = Rocketry.TESSERAL.Earth
	var rr := DVec3.new(6.778e6, 0.0, 0.0)
	var c22 := Rocketry.tesseral_accel(e_f, 3.986004418e14, rr, 0.0, DVec3.new()).length()
	var c22u := sqrt(pow(2.43938357328e-6, 2.0) + pow(1.40027370385e-6, 2.0)) * sqrt(5.0 / 12.0)
	var expect := 3.0 * 3.986004418e14 / (rr.x * rr.x) * pow(6378136.3 / rr.x, 2.0) * c22u * 3.0
	check("Earth's C22 at 400 km is ~1e-4 m/s² (%s)" % U.expo(c22, 2), c22 > 0.2 * expect and c22 < 2.0 * expect)

# The thermosphere against US76 at F10.7 = 150, its spread with activity, and the
# decay of a 400 km orbit against da/dt = −ρ·√(μa)·C_dA/m.
func thermosphere() -> void:
	var atm: Dictionary = Rocketry.ATMOSPHERES.Earth
	var worst := 0.0
	for h in [200e3, 300e3, 400e3, 500e3, 600e3]:
		Rocketry.f107 = 0.0
		var us := Rocketry.density(atm, h)
		Rocketry.f107 = 150.0
		worst = maxf(worst, absf(Rocketry.density(atm, h) / us - 1.0))
	check("Bates–Walker at F10.7 = 150 follows US76 within 20%% at 200–600 km (%.2f)" % worst, worst < 0.2)
	Rocketry.f107 = 70.0
	var lo := Rocketry.density(atm, 400e3)
	Rocketry.f107 = 250.0
	var hi := Rocketry.density(atm, 400e3)
	check("400 km density spans 10–30× from solar minimum to maximum (%.1f×)" % (hi / lo), hi / lo > 10.0 and hi / lo < 30.0)
	# Decay on rails at 400 km over two days at three activities. Osculating a carries
	# km of J2 wobble, the same in each run, so the differences between runs are drag's:
	# they must scale as the densities' differences.
	var decay := {}
	var rho := {}
	for f in [70.0, 150.0, 250.0]:
		Rocketry.f107 = f
		rho[f] = Rocketry.density(atm, 400e3)
		var earth := body("Earth", Rocketry.M_EARTH_SUN, 6371.0)
		var v := vessel_at(earth, [earth])
		v.place_in_orbit(400000.0, 51.6, 0.0)
		var mu: float = v.env.mu
		var a0 := float(Orbit.elements(v.r, v.v, Rocketry.effective_mu(v.env.zonal, mu, v.r, v.v)).a)
		for i in 2 * 720: v.step(120.0, {"rails": true})
		decay[f] = a0 - float(Orbit.elements(v.r, v.v, Rocketry.effective_mu(v.env.zonal, mu, v.r, v.v)).a)
	var got := (float(decay[250.0]) - float(decay[70.0])) / (float(decay[150.0]) - float(decay[70.0]))
	var want := (float(rho[250.0]) - float(rho[70.0])) / (float(rho[150.0]) - float(rho[70.0]))
	check("an active Sun decays a 400 km orbit %.0f m more in 2 days than a quiet one; scaling %.2f against the densities' %.2f" % [
		float(decay[250.0]) - float(decay[70.0]), got, want], float(decay[250.0]) > float(decay[70.0]) + 100.0 and absf(got / want - 1.0) < 0.1)
	Rocketry.f107 = 0.0

# Radio blackout from the equilibrium shock layer: on along the Shuttle's and Apollo's
# entries where they lost contact, off in orbit and below Mach 8.
func blackout() -> void:
	var atm: Dictionary = Rocketry.ATMOSPHERES.Earth
	var crit := Ionisation.critical_density()
	check("S-band's critical density is 6.5e16 e⁻/m³", absf(crit / 6.49e16 - 1.0) < 0.01, crit)
	var cases := [["Shuttle 80 km, 7.4 km/s", 80e3, 7400.0, true], ["Shuttle 65 km, 6.2 km/s", 65e3, 6200.0, true],
		["Apollo 70 km, 10 km/s", 70e3, 10000.0, true], ["orbit 200 km, 7.8 km/s", 200e3, 7800.0, false],
		["Shuttle 40 km, 2.0 km/s", 40e3, 2000.0, false]]
	for c in cases:
		var ne := Ionisation.shock_layer_ne(atm, float(c[1]), float(c[2]))
		check("%s: %s (%s e⁻/m³)" % [c[0], "blackout" if c[3] else "contact", U.expo(ne, 1)], (ne > crit) == bool(c[3]))
	var sh := Ionisation.normal_shock(Rocketry.density(atm, 80e3), Rocketry.temperature(atm, 80e3), 10800.0)
	check("lunar-return shock layer near 10 000 K in equilibrium (%d K)" % int(sh.T), float(sh.T) > 8000.0 and float(sh.T) < 12500.0)
	check("Mars air is outside the model", Ionisation.shock_layer_ne(Rocketry.ATMOSPHERES.Mars, 40e3, 5000.0) == 0.0)

# Range-safety windows: the Cape's own targets, Vandenberg's south-going polar branch,
# Baikonur's floor of 51.6°, and the window's edge when a target is outside it.
func azimuths() -> void:
	var cases := [
		["Cape to 51.6°", 28.6, 51.6, 44.9, false], ["Cape to 32.5°", 28.6, 32.5, 73.9, false],
		["Cape to a polar orbit: held at 35°", 28.6, 90.0, 35.0, true],
		["Vandenberg to sun-synchronous 98°: south-southwest", 34.7, 98.0, 189.6, false],
		["Baikonur to 51.6°", 45.9, 51.6, 63.3, false], ["Baikonur to 46°: held at 63.3°", 45.9, 46.0, 63.3, true],
		["Starbase is unrestricted", 26.0, 28.5, 77.9, false]]
	for c in cases:
		var p := Rocketry.launch_azimuth(deg_to_rad(float(c[1])), float(c[2]))
		var az := rad_to_deg(float(p.az))
		check("%s (%.1f°)" % [c[0], az], absf(az - float(c[3])) < 0.6 and bool(p.limited) == bool(c[4]))

# Lagrange points: textbook distances, zero net force in the rotating frame at all
# five, and halo orbits that close with their known periods.
func lagrange() -> void:
	var mu_se := Rocketry.M_EARTH_SUN * 1.0123 / (1.0 + Rocketry.M_EARTH_SUN * 1.0123)
	var mu_em := 0.0121506
	var g_se := Lagrange.gammas(mu_se)
	var g_em := Lagrange.gammas(mu_em)
	check("Sun–Earth L2 lies 1.51 million km beyond Earth (%.0f km)" % (float(g_se[1]) * Rocketry.AU_M / 1000.0),
		absf(float(g_se[1]) * Rocketry.AU_M / 1.5077e9 - 1.0) < 0.005)
	check("Earth–Moon L1 lies 326 400 km from Earth (%.0f km)" % ((1.0 - float(g_em[0])) * 384400.0),
		absf((1.0 - float(g_em[0])) * 384400.0 - 326400.0) < 500.0)
	var worst := 0.0
	for xy in [[1.0 - mu_em - float(g_em[0]), 0.0], [1.0 - mu_em + float(g_em[1]), 0.0], [-mu_em - float(g_em[2]), 0.0],
			[0.5 - mu_em, sqrt(3.0) / 2.0], [0.5 - mu_em, -sqrt(3.0) / 2.0]]:
		var d := Lagrange._deriv(PackedFloat64Array([xy[0], xy[1], 0.0, 0.0, 0.0, 0.0]), mu_em)
		worst = maxf(worst, Vector2(d[3], d[4]).length())
	check("all five points are equilibria of the rotating frame", worst < 1e-12, worst)
	var h := Lagrange.halo(mu_se, 1, 5.0e8 / Rocketry.AU_M)
	var days := float(h.get("period", 0.0)) / TAU * 365.25
	check("a JWST-sized Sun–Earth L2 halo (Az 500 000 km) has a ~180 d period (%.1f d)" % days, days > 175.0 and days < 185.0)
	var e := Lagrange.halo(mu_em, 1, 1.5e7 / 3.844e8)
	var ed := float(e.get("period", 0.0)) / TAU * 27.3217
	check("a small Earth–Moon L2 halo has a ~14.8 d period (%.2f d)" % ed, ed > 14.0 and ed < 15.5)
	if not h.is_empty():
		var s: PackedFloat64Array = h.state
		var st := s
		var n := 4000
		for i in n: st = Lagrange._rk4(st, float(h.period) / n, mu_se)
		var miss := Vector3(st[0] - s[0], st[1] - s[1], st[2] - s[2]).length() * Rocketry.AU_M / 1000.0
		check("the halo closes after one period (%.1f km)" % miss, miss < 50.0)

# The physical skies' colours, single-scattered on the CPU from SkyMS.ATMOS as the dome
# does it: Earth's blue zenith, Mars's butterscotch noon and blue sunset round the sun,
# Titan's orange haze; and the storm index the aurora follows.
func _sky(a: Dictionary, R: float, d: Vector3, s: Vector3) -> Vector3:
	var top: float = R + float(a.top)
	var o := Vector3(0.0, R, 0.0)
	var b := o.dot(d)
	var t1 := -b + sqrt(b * b - (o.dot(o) - top * top))
	var mu := d.dot(s)
	var pr := 3.0 / (16.0 * PI) * (1.0 + mu * mu)
	var g: Vector3 = a.g
	var pm := Vector3.ZERO
	for c in 3: pm[c] = (1.0 - g[c] * g[c]) / (4.0 * PI * pow(maxf(1.0 + g[c] * g[c] - 2.0 * g[c] * mu, 1e-4), 1.5))
	var tau := Vector3.ZERO
	var L := Vector3.ZERO
	var n := 64
	for i in n:
		var ds := t1 / n
		var p := o + d * ((i + 0.5) * ds)
		var z := p.length() - R
		var dr := exp(-z / float(a.HR)); var dm := exp(-z / float(a.HM))
		var e: Vector3 = a.betaR * dr + a.betaMExt * dm
		# Sun path, 32 steps.
		var ts := Vector3.ZERO
		var bs := p.dot(s)
		var ts1 := -bs + sqrt(maxf(bs * bs - (p.dot(p) - top * top), 0.0))
		for k in 32:
			var q := p + s * ((k + 0.5) * ts1 / 32.0)
			var zq := q.length() - R
			ts += (a.betaR * exp(-zq / float(a.HR)) + a.betaMExt * exp(-zq / float(a.HM))) * (ts1 / 32.0)
		var tr := Vector3(exp(-tau.x - 0.5 * e.x * ds - ts.x), exp(-tau.y - 0.5 * e.y * ds - ts.y), exp(-tau.z - 0.5 * e.z * ds - ts.z))
		L += tr * (a.betaR * dr * pr + a.betaM * dm * pm) * ds
		tau += e * ds
	return L

func skies() -> void:
	var up := Vector3.UP
	var e: Vector3 = _sky(SkyMS.ATMOS.earth, 6.371e6, up, Vector3(cos(deg_to_rad(60.0)), sin(deg_to_rad(60.0)), 0.0))
	check("Earth's noon zenith is blue (B/R %.2f)" % (e.z / e.x), e.z / e.x > 2.0)
	var m: Vector3 = _sky(SkyMS.ATMOS.mars, 3.3895e6, up, Vector3(cos(deg_to_rad(60.0)), sin(deg_to_rad(60.0)), 0.0))
	check("Mars's noon zenith is butterscotch (B/R %.2f)" % (m.z / m.x), m.z / m.x < 0.75)
	var sun := Vector3(cos(deg_to_rad(2.0)), sin(deg_to_rad(2.0)), 0.0)
	var near: Vector3 = _sky(SkyMS.ATMOS.mars, 3.3895e6, Vector3(cos(deg_to_rad(7.0)), sin(deg_to_rad(7.0)), 0.0), sun)
	var away: Vector3 = _sky(SkyMS.ATMOS.mars, 3.3895e6, Vector3(-cos(deg_to_rad(20.0)), sin(deg_to_rad(20.0)), 0.0), sun)
	check("a Martian sunset is blue round the sun (B/R %.2f) and tan opposite (%.2f)" % [near.z / near.x, away.z / away.x],
		near.z / near.x > 1.0 and away.z / away.x < 0.6)
	var t: Vector3 = _sky(SkyMS.ATMOS.titan, 2.5747e6, up, Vector3(cos(deg_to_rad(50.0)), sin(deg_to_rad(50.0)), 0.0))
	check("Titan's haze leaves an orange zenith (G/R %.2f, B/R %.3f)" % [t.y / t.x, t.z / t.x], t.y / t.x < 0.6 and t.z / t.x < 0.1)
	var act := Stellar.ActivityModel.new(1.0, func(): return 0.5)
	check("a quiet Sun holds Kp at 2", Stellar.storm_kp(act) == 2.0)
	act.cmes.append({"t": 0.002, "energy": 3.0 * act.activity + 0.15})
	var before := Stellar.storm_kp(act)
	act.cmes[0].t = 0.0055
	var arrived := Stellar.storm_kp(act)
	act.cmes[0].t = 0.0055 + 0.0027 * 3.0
	var later := Stellar.storm_kp(act)
	check("a CME lifts Kp only once it arrives, then fades (%.1f, %.1f, %.1f)" % [before, arrived, later], before == 2.0 and arrived > 7.0 and later < 3.0)

# Aerocapture at Mars: the periapsis search leaves a 500 km apoapsis by its predictor,
# and the vessel's own integration through the same pass (heat shield first, every
# force accel() has) agrees with it.
func aerocapture() -> void:
	var mars := body("Mars", 3.2271e-7, 3389.5)
	# Starship's ship alone with landing propellant, the vehicle built to aerocapture at Mars.
	var v := Vessel.new({ "vehicle": Vehicles.VEHICLES.starship, "parent": mars, "bodies": [mars], "payload": 0.0 })
	v.stage(true)
	for st in v.stages:
		if st.attached: st.prop = minf(st.prop, 40000.0)
	var mu: float = v.env.mu
	var R := float(v.env.radius)
	# A 3 km/s hyperbola, 8000 km out and falling in.
	var vinf := 3000.0
	var r0 := 8.0e6
	var rp0 := R + 300e3
	var E := 0.5 * vinf * vinf
	var h := rp0 * sqrt(2.0 * (E + mu / rp0))
	var vr0 := sqrt(2.0 * (E + mu / r0))
	var vt := h / r0
	v.r.set_v(r0, 0.0, 0.0)
	v.v.set_v(-sqrt(vr0 * vr0 - vt * vt), 0.0, vt)
	v.phase = Vessel.PHASE.ORBIT
	var ra_want := R + 500e3
	var rp := Mission.aero_periapsis(v, v.r, v.v, mu, v.env, ra_want)
	check("Mars aerocapture corridor found (periapsis %.1f km)" % ((rp - R) / 1000.0), rp > R + 10e3 and rp < R + float(v.env.atm.top))
	# Aim the hyperbola there as the trim would, and fly it.
	v.v.copy_from(Mission.aimed_velocity(v.r, v.v, mu, rp))
	var pred := Orbit.aero_pass(v.r, v.v, mu, R, v.env.atm, float(v.env.rotRate), Mission.ballistic(v), v.diameter * 0.5, v.env.zonal)
	var ra_pred := float(Orbit.elements(pred.r, pred.v, mu).ra)
	var top := float(v.env.atm.top)
	var entered := false
	for i in 400000:
		var dir := DQuat.nrm(v.airspeed(v.r, v.v, DVec3.new()).scale_in(-1.0))
		v.q = DQuat.new().set_from_unit_vectors(Vessel.BODY_FWD, dir)
		v.omega.set_v(0.0, 0.0, 0.0)
		var alt := v.altitude()
		if alt < top: entered = true
		elif entered and v.r.dot(v.v) > 0.0: break
		v.step(0.5 if alt < top * 1.1 else 30.0)
		if v.phase == Vessel.PHASE.DESTROYED: break
	var ra_flown := float(Orbit.elements(v.r, v.v, mu).ra)
	check("the predictor's apoapsis %.0f km, flown %.0f km, asked %.0f km" % [(ra_pred - R) / 1000.0, (ra_flown - R) / 1000.0, (ra_want - R) / 1000.0],
		absf(ra_pred - ra_want) < 30e3 and absf(ra_flown - ra_pred) < 0.1 * (ra_pred - R) and v.phase != Vessel.PHASE.DESTROYED)

# Aerobraking at Mars without a heat shield: the walk-in periapsis peaks at the target
# pressure, and passes flown by the vessel take the apoapsis down by what the
# predictor says each one should.
func aerobraking() -> void:
	var mars := body("Mars", 3.2271e-7, 3389.5)
	var v := Vessel.new({ "vehicle": Vehicles.VEHICLES.ioncruiser, "parent": mars, "bodies": [mars], "payload": 0.0 })
	v.phase = Vessel.PHASE.ORBIT
	var mu: float = v.env.mu
	var R := float(v.env.radius)
	var ra := R + 10000e3
	var rp := Mission.aerobrake_periapsis(v.env, ra)
	var vp2 := mu * 2.0 * ra / (rp * (rp + ra))
	var q := 0.5 * Rocketry.density(v.env.atm, rp - R) * vp2
	check("aerobraking walk-in at %.1f km peaks at %.2f Pa" % [(rp - R) / 1000.0, q], absf(q / Mission.AEROBRAKE_Q - 1.0) < 0.02 and rp - R > 80e3)
	v.r.set_v(rp, 0.0, 0.0)
	v.v.set_v(0.0, 0.0, sqrt(vp2))
	var top := float(v.env.atm.top)
	var ras := [ra]
	var inside := false
	var guard := 0
	while ras.size() < 6 and guard < 2000000 and v.phase != Vessel.PHASE.DESTROYED:
		guard += 1
		var alt := v.altitude()
		if alt < top:
			var dir := DQuat.nrm(v.airspeed(v.r, v.v, DVec3.new()).scale_in(-1.0))
			v.q = DQuat.new().set_from_unit_vectors(Vessel.BODY_FWD, dir)
			v.omega.set_v(0.0, 0.0, 0.0)
			v.step(0.5)
			inside = true
		else:
			if inside:
				ras.append(float(Orbit.elements(v.r, v.v, mu).ra))
				inside = false
			v.step(minf(120.0, v.rail_step()), {"rails": true})
	var falling := v.phase != Vessel.PHASE.DESTROYED and ras.size() == 6
	for i in range(1, ras.size()): falling = falling and float(ras[i]) < float(ras[i - 1])
	check("five passes take the apoapsis down %.0f → %.0f km, intact" % [(float(ras[0]) - R) / 1000.0, (float(ras[ras.size() - 1]) - R) / 1000.0], falling)
	# The planner's closed-form pass: Δv = ρ_p v_p √(2π r_p H)/β.
	var H := Rocketry.scale_height(v.env.atm, rp - R)
	var dv := Rocketry.density(v.env.atm, rp - R) * sqrt(vp2) * sqrt(TAU * rp * H) / Mission.ballistic(v)
	var e := 0.5 * pow(sqrt(vp2) - dv, 2.0) - mu / rp
	var d_ra := ra - (2.0 * (-mu / (2.0 * e)) - rp)
	# The first pass started at periapsis, so it was half a pass; the second is whole.
	var flown := float(ras[1]) - float(ras[2])
	check("the planner's pass takes %.2f km off the apoapsis, the flown one %.2f km" % [d_ra / 1000.0, flown / 1000.0], absf(d_ra / flown - 1.0) < 0.35)
