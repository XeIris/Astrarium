extends SceneTree

# The Event Horizon Telescope event (sim/events/vlbi), on numbers:
#   Godot --headless --path . --script res://tools/vlbicheck.gd [-- part=physics|pipeline|campaign|desk]
# The ray tracer against the critical curve and an integrated geodesic, the 2017 array against
# its published baselines and noise, closures, then the pipeline on sources it does not know,
# whole campaigns through act(), and the desk's millimetre instruments. docs/physics/vlbi.md.

var checks := 0
var failures := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("VLBICHECK FAIL ", what)

func near(a: float, b: float, tol: float, what: String) -> void:
	check(absf(a - b) <= tol, "%s: %s, want %s ± %s" % [what, a, b, tol])

func _init() -> void:
	var t := Time.get_ticks_msec()
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="): only = a.trim_prefix("part=")
	var parts := {"physics": [rays, source, array, globe, closures], "pipeline": [pipeline], "campaign": [campaign, careless], "desk": [dishes, arrays, everything]}
	check(only == "" or parts.has(only), "a part called %s" % only)
	for name: String in parts:
		if only != "" and name != only: continue
		for job: Callable in parts[name]: job.call()
		print("%s: %d ms" % [name, Time.get_ticks_msec() - t])
		t = Time.get_ticks_msec()
	print("VLBICHECK DONE checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)

# THE HOLE

func rays() -> void:
	# A slow hole's shadow is the Schwarzschild one, √27 GM/c² in radius.
	for p: Array in KerrRay.critical_curve(0.001, deg_to_rad(60.0), 9): near(Vector2(p[0], p[1]).length(), sqrt(27.0), 0.01, "critical radius at no spin")
	# Light from the plane's far images piles up on the critical curve and nowhere else.
	var a := M87Image.SPIN
	var inc := deg_to_rad(M87Image.INC)
	var c := KerrRay.critical_curve(a, inc, 9)
	var span := 0.0
	for p: Array in c:
		span = maxf(span, Vector2(p[0], p[1]).length())
		if absf(p[1]) < 0.3: continue
		for k: float in [0.997, 1.003]: check(KerrRay.crossings(a, inc, p[0] * k, p[1] * k, 3).size() == 3, "a ray at %.3f of the critical curve goes round" % k)
		check(KerrRay.crossings(a, inc, p[0] * 1.6, p[1] * 1.6, 3).size() < 3, "one well outside it does not")
		check(KerrRay.crossings(a, inc, p[0] * 0.5, p[1] * 0.5, 3).size() < 3, "nor one well inside, which falls in")
	near(2.0 * span * M87Image.theta_g(), 39.0, 1.5, "the shadow of 6.5e9 Suns at 16.8 Mpc (µas)")
	near(M87Image.theta_g(), 3.82, 0.01, "GM/(c²D)")
	for q: Array in [[5.5, 3.0], [-6.0, 2.0], [2.0, -7.0], [-3.0, -5.5]]:
		var got: Array = KerrRay.crossings(a, inc, q[0], q[1], 1)
		var want := _integrate(a, inc, q[0], q[1])
		near(got[0][0], want.x, 0.01, "radius where ray %s meets the disc" % str(q))
		near(cos(float(got[0][1]) - want.y), 1.0, 1e-4, "and its azimuth, %.3f against %.3f," % [got[0][1], want.y])

## The same ray by Runge and Kutta in Mino time, u = 1/r from 0: (r, φ) in the equator.
func _integrate(a: float, inc: float, alpha: float, beta: float) -> Vector2:
	var lam := -alpha * sin(inc)
	var eta := (alpha * alpha - a * a) * pow(cos(inc), 2.0) + beta * beta
	var k := eta + (lam - a) * (lam - a)
	var b := a * a - a * lam
	var f := func(y: PackedFloat64Array) -> PackedFloat64Array:
		var u := y[0]
		var s := sin(y[2])
		var co := cos(y[2])
		# (du/dτ)² = R(r)/r⁴ and (dθ/dτ)² = η + a²cos²θ − λ²cot²θ, differentiated.
		return PackedFloat64Array([y[1], (2.0 * b - k) * u + 3.0 * k * u * u + 2.0 * (b * b - a * a * k) * u * u * u, y[3], -a * a * co * s + lam * lam * co / (s * s * s),
			-(a * (1.0 + b * u * u) / (1.0 - 2.0 * u + a * a * u * u) - a + lam / (s * s))])
	var y := PackedFloat64Array([0.0, 1.0, inc, -beta, 0.0])
	var h := 0.0005
	for i in 4000:
		var k1: PackedFloat64Array = f.call(y)
		var k2: PackedFloat64Array = f.call(_step(y, k1, 0.5 * h))
		var k3: PackedFloat64Array = f.call(_step(y, k2, 0.5 * h))
		var k4: PackedFloat64Array = f.call(_step(y, k3, h))
		var n := y.duplicate()
		for j in 5: n[j] += h / 6.0 * (k1[j] + 2.0 * k2[j] + 2.0 * k3[j] + k4[j])
		if (n[2] - PI * 0.5) * (y[2] - PI * 0.5) <= 0.0:
			var x := (PI * 0.5 - y[2]) / (n[2] - y[2])
			return Vector2(1.0 / lerpf(y[0], n[0], x), lerpf(y[4], n[4], x))
		y = n
	return Vector2(NAN, NAN)

static func _step(y: PackedFloat64Array, k: PackedFloat64Array, h: float) -> PackedFloat64Array:
	var out := y.duplicate()
	for j in y.size(): out[j] += h * k[j]
	return out

func source() -> void:
	for day: float in [5.0, 6.0, 10.0, 11.0]:
		var e := M87Image.on_day(day)
		var sum := 0.0
		for v in e: sum += v
		near(sum, 0.66, 1e-6, "compact flux")
		var b := VlbiMap.blur(e, M87Image.N, 20.0)
		var r := VlbiMap.ring(b, M87Image.N, 1.0)
		near(r.d, 42.0, 3.0, "%d April: the source's ring through the beam" % day)
		check(r.pa > 145.0 and r.pa < 205.0, "%d April: bright in the south, %.0f°" % [day, r.pa])
		var top := 0.0
		for v in b: top = maxf(top, v)
		near(VlbiMap.kelvin(1.0) * top, 6e9, 2e9, "peak brightness temperature")

# THE ARRAY

func array() -> void:
	var jd := Observatory.julian_day(2017, 4, 11) + 3.0 / 24.0
	var far := {}
	for h in 32:
		var j := Observatory.julian_day(2017, 4, 11) + h * 0.25 / 24.0
		var e := EhtArray.earth(j)
		var on := {}
		for k: String in EhtArray.ORDER:
			var el: float = EhtArray.azel(k, e, EhtArray.m87())[1]
			if el > float(EhtArray.STATIONS[k].min_el): on[k] = {}
		var b := VlbiSim.baselines([{"jd": j, "on": on}], EhtArray.m87())
		for q in b.u.size():
			var key: String = EhtArray.ORDER[b.a[q]] + "-" + EhtArray.ORDER[b.b[q]]
			var x := sqrt(b.u[q] * b.u[q] + b.v[q] * b.v[q]) / 1e9
			var o: Array = far.get(key, [INF, 0.0])
			far[key] = [minf(o[0], x), maxf(o[1], x)]
	near(far["pv-sma"][1], 8.3, 0.1, "the longest baseline, Spain to Hawaii (Gλ)")
	near(far["lmt-smt"][1], 1.5, 0.05, "Mexico to Arizona")
	check(far["alma-lmt"][0] < 3.4 and far["alma-lmt"][1] > 3.9, "Chile to Mexico covers the null")
	near(EhtArray.azel("spt", EhtArray.earth(jd), EhtArray.m87())[1], -12.3, 0.2, "M87 is below the South Pole's horizon")
	near(EhtArray.noise(74.0, 4500.0, 10.0) * 1000.0, 2.3, 0.1, "noise from ALMA to the LMT in 10 s (mJy)")

static func _night(day: float, seed: int, drop := []) -> Array:
	var c := M87Campaign.new(seed)
	for k: String in drop: c.out[k] = true
	c.nights[int(day)].lost.clear()
	c.nights[int(day)].call = "go"
	c.advance(M87Campaign.start(int(day)) - 1.0, M87Campaign.start(int(day)) + M87Campaign.TRACK_TO)
	return c.scans(int(day))

## Seen from M87 the Earth has east on the right: Spain, then Mexico and Arizona to its left.
func globe() -> void:
	var g := M87Charts.Globe.new()
	var t := M87Campaign.start(11) + 3.0 * 3600.0
	g.show_at(M87Campaign.jd(t), M87Campaign.new(1).states(t))
	var x := {}
	for d: Dictionary in g.dots: x[d.key] = d.at.x if d.front else NAN
	check(x.pv > x.alma + 0.2 and x.alma > x.lmt and x.lmt > x.smt - 0.1, "Spain is right of Chile and Chile right of Mexico: %.2f, %.2f, %.2f" % [x.pv, x.alma, x.lmt])
	g.free()

func closures() -> void:
	var sc := _night(11.0, 3)
	check(sc.size() > 20 and sc.size() < 30, "a night holds the published 25 or so scans: %d" % sc.size())
	var e := M87Image.on_day(11.0)
	var a := VlbiSim.correlate(sc, EhtArray.m87(), e, M87Image.N, 1.0, 0.0, 1)
	var b := VlbiSim.correlate(sc, EhtArray.m87(), e, M87Image.N, 1.0, 0.0, 2)
	var ca := VlbiSim.closures(a)
	var cb := VlbiSim.closures(b)
	var chi := 0.0
	var raw := 0.0
	var n := 0
	for i in mini(ca.size(), cb.size()):
		if ca[i].tri != cb[i].tri or ca[i].sig > 30.0: continue
		chi += pow(wrapf(ca[i].deg - cb[i].deg, -180.0, 180.0), 2.0) / (pow(ca[i].sig, 2.0) + pow(cb[i].sig, 2.0) + 6.0)
		n += 1
	for q in a.u.size(): raw += absf(wrapf(atan2(a.im[q], a.re[q]) - atan2(b.im[q], b.re[q]), -PI, PI)) / a.u.size()
	near(chi / n, 1.0, 0.35, "closure phases survive another sky's air to within the noise")
	check(raw > 1.2, "which the phases themselves do not")
	# A blurred ring put in comes out of the closures.
	var d := VlbiSim.baselines(sc, EhtArray.m87())
	var p := PackedFloat64Array([44.0, 14.0, 0.2, -0.3, 0.05, 0.0])
	d.re = PackedFloat64Array(); d.im = PackedFloat64Array(); d.sig = PackedFloat64Array(); d.flag = PackedByteArray()
	for q in d.u.size():
		var v := RingFit.visibility(p, d.u[q], d.v[q])
		d.re.append(0.6 * v[0]); d.im.append(0.6 * v[1]); d.sig.append(0.001); d.flag.append(0)
	var f := RingFit.fit(d)
	near(f.d, 44.0, 0.1, "the closure fit's diameter on a ring it can be")
	near(f.w, 14.0, 0.5, "and width")
	near(f.pa, 304.0, 1.0, "and bright side")

# THE PIPELINE

static func _image(sc: Array, e: PackedFloat64Array, extended: float, seed: int) -> VlbiClean:
	var c := VlbiClean.new(VlbiSim.correlate(sc, EhtArray.m87(), e, 128, 1.0, extended, seed), sc.size())
	for k in VlbiClean.ROUNDS: c.round_of(k)
	return c

func pipeline() -> void:
	# Mean and scatter against the source's own ring seen through the same beam.
	var off := []
	for i in 8:
		var day: float = [5.0, 6.0, 10.0, 11.0][i % 4]
		var e := M87Image.on_day(day)
		var z := VlbiMap.ring(VlbiMap.blur(e, 128, 20.0), 128, 1.0)
		var r := VlbiMap.ring(_image(_night(day, 20 + i), e, M87Image.EXTENDED, 50 + i).restored(), VlbiClean.N, VlbiClean.PIXEL)
		check(r.ok, "%d April, seed %d: a ring" % [day, 20 + i])
		if r.ok: off.append([r.d - z.d, r.w - z.w, wrapf(r.pa - z.pa, -180.0, 180.0), r.asym - z.asym, r.d])
	var m := []
	var s := []
	for k in 5:
		var mean := 0.0
		for o: Array in off: mean += o[k] / off.size()
		var v := 0.0
		for o: Array in off: v += pow(o[k] - mean, 2.0) / maxf(off.size() - 1, 1)
		m.append(mean)
		s.append(sqrt(v))
	print("recovered minus true over %d nights: diameter %+.2f ± %.2f µas, width %+.1f ± %.1f, bright side %+.0f ± %.0f°, asymmetry %+.2f ± %.2f; mean diameter %.1f µas" % [off.size(), m[0], s[0], m[1], s[1], m[2], s[2], m[3], s[3], m[4]])
	check(absf(m[0]) < 1.0 and s[0] < 1.5, "the diameter comes back unbiased")
	check(absf(m[2]) < 12.0 and s[2] < 15.0, "so does the bright side")
	# Light outside the window has nowhere to go but the bright side (docs/physics/vlbi.md).
	check(m[3] > -0.05 and m[3] < 0.17, "how lopsided it is comes back high by about a tenth")
	# Sources that are not M87's, and one that is no ring at all.
	var sc := _night(11.0, 9)
	var ring := VlbiMap.ring(_image(sc, VlbiMap.test_image("ring"), 0.6, 4).restored(), VlbiClean.N, VlbiClean.PIXEL)
	var disc := VlbiMap.ring(_image(sc, VlbiMap.test_image("disc"), 0.6, 4).restored(), VlbiClean.N, VlbiClean.PIXEL)
	check(ring.ok and ring.asym < 0.15, "an even ring looks even: %.2f" % ring.get("asym", NAN))
	check(not disc.ok or disc.fc > ring.fc + 0.2, "a filled disc looks filled: %.2f against %.2f" % [disc.get("fc", NAN), ring.fc])
	check(not VlbiMap.ring(_image(sc, VlbiMap.test_image("double"), 0.6, 4).restored(), VlbiClean.N, VlbiClean.PIXEL).ok, "two blobs are not called a ring")
	# A larger ring must look larger, though sizes are pulled towards 40 µas (docs/physics/vlbi.md).
	var last := 0.0
	for rad: float in [18.0, 25.0]:
		var e2 := VlbiMap.test_image("ring", 128, 1.0, 0.6, rad)
		var z2 := VlbiMap.ring(VlbiMap.blur(e2, 128, 20.0), 128, 1.0)
		var r2 := VlbiMap.ring(_image(sc, e2, 0.6, 4).restored(), VlbiClean.N, VlbiClean.PIXEL)
		check(r2.ok and absf(r2.d - z2.d) < 4.0 and r2.d > last + 5.0, "a ring of %.1f µas comes back as %.1f" % [z2.d, r2.get("d", NAN)])
		last = r2.get("d", 0.0)
	# The closures know a ring from what is none.
	for k: String in ["ring", "crescent", "disc", "double"]:
		var x: float = RingFit.fit(VlbiSim.correlate(sc, EhtArray.m87(), VlbiMap.test_image(k), 128, 1.0, 0.6, 4)).chi2
		check((x < RingFit.POOR) == (k in ["ring", "crescent"]), "closures of the %s: χ² %.1f" % [k, x])
	# What Hawaii was worth: without it the hole in the middle fills.
	var e := M87Image.on_day(11.0)
	var full := VlbiMap.ring(_image(sc, e, 0.55, 4).restored(), VlbiClean.N, VlbiClean.PIXEL)
	var less := VlbiMap.ring(_image(_night(11.0, 9, ["jcmt", "sma"]), e, 0.55, 4).restored(), VlbiClean.N, VlbiClean.PIXEL)
	check(not less.ok or less.fc > full.fc + 0.1, "without Hawaii the middle fills in: %.2f against %.2f" % [less.get("fc", NAN), full.fc])

# WHOLE CAMPAIGNS

## Its runs hold the only reference to their stand-in for the mode, so they are dropped last.
func _run(seed: int, acts: Array) -> M87Run:
	var ev := CosmicEvents.new(null)
	var r := M87Run.new()
	r.setup(ev, "m87", seed)
	ev.run = r
	r.begin()
	r.set_meta("events", ev)
	for a: Array in acts: check(r.act(a[0], a[1] if a.size() > 1 else ""), "act %s" % str(a))
	return r

func campaign() -> void:
	var steps := [["nights", "5,6,7,10,11"], ["night", "11"], ["ref", "alma"], ["other", "lmt"], ["peak"], ["rest"], ["desk", "image"], ["auto"], ["measure"], ["fit"]]
	var a := _run(7, steps)
	var b := _run(7, steps)
	var c := _run(8, steps)
	check(a.campaign.used() == 5 and a.campaign.recorded().size() == 5, "five nights called, five recorded")
	check(a.known.size() == 7, "every station that saw M87 has a clock: %d" % a.known.size())
	for r: M87Run in [a, c]:
		check(r.measured.size() == 7, "everything is measured: %s" % str(r.measured.keys()))
		for row: Dictionary in r.results():
			var m: Dictionary = r.measured.get(row.key, {})
			if row.key in ["d", "mass"] and not m.is_empty(): check(EventRun.off_by(row, m) < 3.0, "%s is within 3σ of the published value: %.2f against %.2f" % [row.key, m.value, row.published])
		print("a campaign: %s" % ", ".join(r.measured.keys().map(func(k): return "%s %.2f ± %.2f" % [k, r.measured[k].value, r.measured[k].sigma])))
	check(str(a.measured) == str(b.measured), "the same seed measures the same")
	check(absf(a.measured.d.value - c.measured.d.value) > 1e-6, "another seed does not")
	near(a.fit.d20, a.measured.d.value, 4.0, "the closure fit agrees with the image")
	# How the time was cut up makes no difference to what was recorded.
	var one := M87Campaign.new(4)
	var many := M87Campaign.new(4)
	for x: M87Campaign in [one, many]: x.decide(6, true)
	var t0 := M87Campaign.start(6) - 100.0
	one.advance(t0, t0 + 40000.0)
	for i in 400: many.advance(t0 + i * 100.0, t0 + (i + 1) * 100.0)
	check(str(one.scans(6)) == str(many.scans(6)) and one.scans(6).size() > 20, "scans do not depend on the frame rate")
	for r: M87Run in [a, b, c]: _close(r)

func careless() -> void:
	# Nobody calls a night.
	var idle := _run(3, [])
	idle.events.skip_to(float(idle.timeline().t1))
	idle.act("measure", "")
	check(idle.campaign.recorded().is_empty() and idle.measured.is_empty(), "no call, no data, no result")
	# The two nights everyone else stood down for.
	var bad := _run(3, [["nights", "8"]])
	bad.act("rest", "")
	bad.act("auto", "")
	bad.act("measure", "")
	var gone: Dictionary = bad.campaign.nights[8].lost
	check(gone.has("lmt") and gone.has("smt") and gone.has("alma"), "the 8th loses three sites")
	check(bad.measured.is_empty() or absf(bad.measured.d.value - 41.0) > 4.0 or bad.measured.d.sigma > 5.0, "and does not give the ring: %s" % str(bad.measured.get("d", "nothing")))
	# M87 only: more scans, but dishes drift.
	var greedy := M87Campaign.new(5)
	var careful := M87Campaign.new(5)
	greedy.plan = "only"
	for x: M87Campaign in [greedy, careful]:
		x.decide(11, true)
		x.advance(M87Campaign.start(11), M87Campaign.start(11) + M87Campaign.TRACK_TO)
	var lost := []
	for x: M87Campaign in [greedy, careful]:
		var sum := 0.0
		var n := 0
		for sc: Dictionary in x.scans(11):
			if sc.on.has("lmt"):
				sum += sc.on.lmt.gain
				n += 1
		lost.append(sum / n)
	check(greedy.scans(11).size() > careful.scans(11).size() * 1.7 and lost[0] < lost[1], "skipping the calibrator buys scans and loses light: %.2f against %.2f" % lost)
	for r: M87Run in [idle, bad]: _close(r)

func _close(r: M87Run) -> void:
	r.finish()
	(r.get_meta("events") as CosmicEvents).run = null
	r.remove_meta("events")

# THE DESK'S MILLIMETRE INSTRUMENTS

## What request() would hand a worker, for `target` seen from above the site.
func _ask(key: String, target: String, seed := 3, exposure := 60.0, bodies := []) -> Dictionary:
	var r: Dictionary = MmInstruments.INSTRUMENTS[key]
	var p := SkyPlaces.find(target)
	var dir: DVec3 = p.dir if not p.is_empty() else EhtArray.source(180.0, 0.0)
	if not bodies.is_empty(): bodies = [{"name": bodies[0], "radius": float(bodies[1]) * MmSky.AS, "dir": dir}]
	var seen := MmSky.parts(dir, 60.0, 2017.27, bodies, {"kind": "star", "v": 0.0} if target == "star" else {})
	return MmInstruments.expose({"row": r, "dir": dir, "n": 48, "crop": true, "parts": seen.parts, "core": seen.core, "exposure": exposure, "sefd": r.sefd, "primary": 1.22 * MmSky.LAMBDA / float(r.d) / MmSky.AS,
		"az": 0.6, "alt": 0.9, "lat": -0.4, "jd": 2457854.5, "seed": seed, "target": target, "stamp": ""})

func dishes() -> void:
	var blank := _ask("iram30", "")
	var sq := 0.0
	for v in (blank.map as PackedFloat64Array): sq += v * v
	near(sqrt(sq / blank.map.size()) / float(blank.sigma), 1.0, 0.01, "a blank map's noise")
	near(float(blank.beam), 10.9, 0.3, "the 30 m's beam, ″")
	check(float(blank.peak) < 5.0 * float(blank.sigma), "nothing on blank sky")
	near(float(_ask("iram30", "3C 279").peak), 8.8, 0.15, "3C 279 through the 30 m, Jy per beam")
	near(float(_ask("iram30", "", 3, 240.0).sigma) / float(blank.sigma), 0.5, 1e-9, "four times as long halves the noise")
	# A source wider than the beam shows its temperature whatever its size; a small one all its light.
	var level := MmSky.thermal(172.0, 1.0) / PI * PI * pow(float(blank.beam), 2.0) / (4.0 * log(2.0))
	near(float(_ask("iram30", "", 3, 60.0, ["Jupiter", 22.0]).peak) / level, 1.0, 0.03, "Jupiter fills the 30 m's beam")
	near(MmInstruments.through({"jy": 1.0, "e": 0.0, "n": 0.0, "r": 0.5}, 20.0, 0.0, 0.0), 1.0, 0.01, "a small disc keeps its light")
	# The three ways of drawing a disc agree where they meet.
	for x: float in [0.4, 1.5]:
		var lo := MmInstruments.through({"jy": 1.0, "e": 0.0, "n": 0.0, "r": (x - 0.001) * 10.0}, 10.0, 0.0, 0.0)
		var hi := MmInstruments.through({"jy": 1.0, "e": 0.0, "n": 0.0, "r": (x + 0.001) * 10.0}, 10.0, 0.0, 0.0)
		near(lo / hi, 1.0, 0.03, "a disc %s beams in radius, either way" % x)

func arrays() -> void:
	var a := _ask("alma", "3C 279")
	near(float(a.peak), 8.8, 0.1, "3C 279 through ALMA, Jy per beam")
	near(float(_ask("sma", "3C 279").peak), 8.8, 0.15, "and through the SMA")
	var blank := _ask("alma", "")
	var sq := 0.0
	for v in (blank.map as PackedFloat64Array): sq += v * v
	near(sqrt(sq / blank.map.size()) / float(blank.sigma), 1.0, 0.15, "the noise of ALMA's map")
	# Jupiter is hundreds of Jy, nearly all of it smoother than the shortest baseline sees.
	var j := _ask("alma", "", 3, 60.0, ["Jupiter", 22.0])
	var whole := MmSky.thermal(172.0, 22.0)
	check(whole > 3000.0 and float(j.peak) < 0.01 * whole, "Jupiter's disc is resolved out: %.0f of %.0f Jy" % [j.peak, whole])
	near(MmSky.jinc(TAU * 0.6098), 0.0, 0.001, "a disc's first null")
	near(MmSky.jinc(2.9999) / MmSky.jinc(3.0001), 1.0, 0.001, "the two halves of the Bessel function meet")

func everything() -> void:
	var d := {"M87": [], "Sgr A*": []}
	for t: String in d:
		for seed in [3, 4, 5]:
			var f := _ask("eht", t, seed)
			check(f.ring.get("ok", false), "%s, seed %d: a ring" % [t, seed])
			if f.ring.get("ok", false): d[t].append(f.ring.d)
	print("the whole array, one day: M87 %s µas, Sgr A* %s µas" % [d.M87.map(func(x): return snappedf(x, 0.1)), d["Sgr A*"].map(func(x): return snappedf(x, 0.1))])
	for x: float in d.M87: near(x, 41.2, 2.5, "M87's ring, µas")
	for x: float in d["Sgr A*"]: near(x, 51.8, 4.0, "Sgr A*'s ring, µas")
	for t: String in ["3C 279", "J1924-2914", "3C 273"]:
		var f := _ask("eht", t)
		check(f.far > 100 and not f.ring.get("ok", false), "%s has fringes and is no ring" % t)
	var j := _ask("eht", "", 3, 60.0, ["Jupiter", 22.0])
	check(j.far == 0, "no fringes from Jupiter between sites")
	check(_ask("eht", "star").far == 0 and _ask("eht", "").far == 0, "none from a star, none from blank sky")
