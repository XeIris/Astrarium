extends SceneTree

# SN 1987A's physics and its campaign, with nothing drawn (docs/physics/sn1987a.md):
#   Godot --headless --path . --script res://tools/sn1987acheck.gd [-- seeds=6]
# The published expected counts, the tubes and the light on them, the tape and its search,
# the fits over many simulated bursts, the plate's magnitudes, the tail and the ring; then the
# whole campaign as a player works it, and as a careless one does.

var checks := 0
var failures := 0
var seeds := 4

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("SN1987ACHECK FAIL ", what)

func near(v: float, want: float, tol: float, what: String) -> void:
	check(absf(v - want) <= tol, "%s: %s, wanted %s ± %s" % [what, v, want, tol])

static func stats(x: Array) -> Array:
	var m := 0.0
	var s := 0.0
	for v: float in x: m += v / x.size()
	for v: float in x: s += (v - m) * (v - m) / maxf(x.size() - 1, 1)
	return [m, sqrt(s)]

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seeds="): seeds = maxi(int(a.substr(6)), 2)
	neutrinos()
	tank()
	tape()
	fits()
	light()
	plates()
	years()
	campaign()
	source()
	desk()
	print("SN1987ACHECK DONE checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)

# THE BURST'S PHYSICS

func neutrinos() -> void:
	# Fiorillo et al. 2023 and Vissani 2015 at T = 4 MeV, 5e52 erg in ν̄e, 50 kpc.
	near(NeutrinoFit.expected("kii", 4.0), 14.0, 0.25, "events expected in Kamiokande-II")
	near(NeutrinoFit.expected("imb", 4.0), 6.4, 0.25, "events expected in IMB")
	near(NeutrinoFit.expected("baksan", 4.0), 1.52, 0.05, "events expected at Baksan")
	near(NeutrinoFit.expected("kii", 4.0, 5e52, 100.0) / NeutrinoFit.expected("kii", 4.0), 0.25, 1e-6, "inverse square")
	# 2.57 s for 10 eV and 10 MeV over 50 kpc.
	near(NeutrinoFit.delay(10.0, 10.0), 2.572, 0.005, "a heavy neutrino's delay")
	var sum := 0.0
	for i in 4000: sum += SnData.kii_background(i * 0.02) * 0.02
	near(sum, 0.187, 0.01, "Kamiokande-II's quiet rate, Hz")
	near(SnData.kii_energy(26.0), 10.0, 0.4, "26 tubes are 10 MeV")
	near(SnData.kii_tubes(SnData.kii_energy(41.0)), 41.0, 1e-3, "tubes and energy invert")

func tank() -> void:
	var k := WaterTank.of("kii")
	var b := WaterTank.of("imb")
	check(k.count == 948 and b.count == 2048 and b.dead_n == 512, "the published tube counts: %d, %d, %d dead" % [k.count, b.count, b.dead_n])
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	# Light from the middle: the lit tubes lie on a cone of 41°.
	var ev := k.fire(Vector3.ZERO, Vector3(0, 0, 1), 20.0, 0.0, 58, rng)
	check(ev.idx.size() == 58, "exactly the tubes asked for")
	var on := 0
	for i: int in ev.idx:
		if absf(rad_to_deg(k.at[i].normalized().angle_to(Vector3(0, 0, 1))) - 41.2) < 20.0: on += 1
	check(on > 38, "most of them on the ring: %d of 58" % on)
	for t: WaterTank in [k, b]:
		var worst := 0.0
		for i in t.count: worst = maxf(worst, t.flat_of(t.at[i]).distance_to(t.flat[i]))
		check(worst < 1e-2, "%s: the flat map and its inverse agree: %s" % [t.key, worst])
		for i in 200:
			var p := t.point_in(rng)
			var d := WaterTank.random_dir(rng)
			check(absf(t.to_wall(p + d * t.to_exit(p, d))) < 1e-3, "%s: a line ends on the wall" % t.key) if i % 50 == 0 else null
	var hit := false
	for i in b.count:
		if b.dead[i] == 1 and b.fire(Vector3.ZERO, Vector3(0, 0, -1), 30.0, 0.0, 60, rng).idx.has(i): hit = true
		if i > 40: break
	check(not hit, "a dead tube never fires")

func tape() -> void:
	var a := NeutrinoTape.new("kii", 3)
	a.generate()
	var a2 := NeutrinoTape.new("kii", 3)
	a2.generate()
	var c := NeutrinoTape.new("kii", 4)
	c.generate()
	check(a.t == a2.t and a.n == a2.n, "the same seed writes the same tape")
	check(a.t != c.t, "another seed another one")
	var hours := (NeutrinoTape.END - NeutrinoTape.START) / 3600.0
	var muons := 0
	for i in a.t.size(): muons += int(a.kind[i] == NeutrinoTape.MUON)
	near(muons / hours / 3600.0, 0.37, 0.02, "muons a second in Kamiokande-II")
	# Its team's own cut: 20 tubes or more, ten seconds (Hirata et al. 1987: 0.0219 Hz above it).
	var s := a.search(NeutrinoTape.END, 20, 100, 10.0, 0.0)
	check(int(s.best.count) == 9 and s.expect < 1e-4, "nine triggers in ten seconds: %d, expect %s" % [s.best.count, s.expect])
	near(s.rate, 0.0219, 0.012, "rate of 20 tubes or more")
	check(a.row[s.sel[s.best.first]] == 0, "and the first of them is the published first")
	var all := a.search(NeutrinoTape.END, 5, 948, 10.0, 0.0)
	check(all.expect > 0.05, "with every trigger in, chance can do as much: %s" % all.expect)
	# The day before a burst has none: 40 quiet tapes give no window as surprising.
	var false_alarms := 0
	for k in 12:
		var q := NeutrinoTape.new("kii", 100 + k)
		q.generate()
		if q.search(-400.0, 20, 100, 10.0, 0.0).expect < 0.01: false_alarms += 1
	check(false_alarms <= 1, "quiet hours look quiet: %d false alarms in 12" % false_alarms)
	var im := NeutrinoTape.new("imb", 3)
	im.generate()
	var si := im.search(NeutrinoTape.END, 20, 100, 10.0, 0.0)
	check(int(si.best.count) >= 8 and si.expect < 0.05, "IMB's window: %d, %s" % [si.best.count, si.expect])
	near(NeutrinoTape.tail(3, 1.0), 0.0803, 1e-3, "Poisson's tail")
	counts()

## What the marking gives over many tapes: the whole window as the search finds it, and what a
## careful player keeps, who leaves out whatever came from outside the tank and looks for
## stragglers for thirteen seconds.
func counts() -> void:
	for d: Array in [["kii", 13.0, 11], ["imb", 6.0, 8]]:
		var all := []
		var careful := []
		var found := 0
		for k in 25:
			var x := NeutrinoTape.new(d[0], 500 + k)
			x.generate()
			var s := x.search(NeutrinoTape.END, 20, 100, d[1], 0.0)
			var inside := 0
			for j: int in x.around(float(s.best.t), 13.0, 100, NeutrinoTape.END):
				if x.n[j] >= 20 and x.wall[j] > 0.0 and x.t[j] >= float(s.best.t) - 1e-6: inside += 1
			# The window may open on a muon just before the first neutrino.
			found += int(float(s.best.t) > -float(d[1]) and float(s.best.t) < 1.0)
			all.append(float(s.best.count))
			careful.append(float(inside))
		print("  %s, %.0f s window, 25 tapes: %.2f ± %.2f triggers, %.2f ± %.2f kept by a careful player; the burst is the fullest window on %d" % [d[0], d[1], stats(all)[0], stats(all)[1], stats(careful)[0], stats(careful)[1], found])
		check(found == 25, "%s: the burst is the fullest window on every tape: %d" % [d[0], found])
		check(absf(stats(careful)[0] - d[2]) < 0.5, "%s: a careful player's count: %s" % [d[0], stats(careful)[0]])

func fits() -> void:
	var ev := {"kii": [], "imb": []}
	for j in SnData.KII.size():
		if not j in SnData.KII_BACKGROUND: ev.kii.append([SnData.KII[j][0], SnData.KII[j][2], SnData.KII[j][3]])
	for r: Array in SnData.IMB: ev.imb.append([r[0], r[2], r[3]])
	var f := NeutrinoFit.fit(ev)
	near(f.t, 3.9, 0.3, "the published events' temperature")
	near(f.e, 4.8, 1.0, "and energy, 1e52 erg")
	var m := NeutrinoFit.mass_limit(ev)
	near(m.limit, 8.6, 0.5, "mass limit, eV; published 5.7 with the background weighed too")
	# A 95 % limit that is below the truth far more often than one time in twenty is no such thing.
	var low := 0
	var lot := RandomNumberGenerator.new()
	lot.seed = 5
	for q in 60:
		var b := {}
		for det: String in ["kii", "imb"]:
			b[det] = NeutrinoFit.draw(det, 3.9, 4.8e52, lot, 50.0, 9.0)
		if NeutrinoFit.mass_limit(b).limit < 9.0: low += 1
	check(low <= 8, "a 9 eV neutrino is ruled out in %d of 60 bursts" % low)
	# Unbiased: the mean of many simulated bursts is the truth they were drawn from.
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for tk: float in [3.2, 4.4]:
		var ts := []; var es := []; var ns := []; var pull := 0
		for q in 60:
			var b := {"kii": NeutrinoFit.draw("kii", tk, 5e52, rng), "imb": NeutrinoFit.draw("imb", tk, 5e52, rng)}
			var g := NeutrinoFit.fit(b)
			if g.is_empty(): continue
			ts.append(g.t); es.append(g.e); ns.append(float(b.kii.size()))
			if g.t_lo <= tk and g.t_hi >= tk: pull += 1
		var st := stats(ts)
		var se := stats(es)
		print("  bursts at T %.1f: T %.2f ± %.2f, E %.2f ± %.2f, K-II %.1f events, true T inside the 1σ range %d of %d" % [tk, st[0], st[1], se[0], se[1], stats(ns)[0], pull, ts.size()])
		check(absf(st[0] - tk) < 3.0 * st[1] / sqrt(ts.size()) + 0.05, "temperature unbiased at %s: %s" % [tk, st[0]])
		# Its scatter is lopsided (few events, a long tail upward), so the middle one is judged.
		es.sort()
		check(absf(es[es.size() / 2] - 5.0) < 0.8, "energy unbiased at %s: %s" % [tk, es[es.size() / 2]])
		check(pull > ts.size() * 0.5 and pull < ts.size() * 0.85, "the quoted error is the scatter: %d" % pull)

# LIGHT

func light() -> void:
	near(SnData.mag("V", -1.0), 12.24, 1e-6, "the star before")
	near(SnData.mag("V", 0.12693), 6.36, 0.03, "McNaught's film")
	near(SnData.mag("V", 80.48), 2.96, 0.01, "near its brightest")
	near(SnData.mag("V", 202.79), 5.10, 0.01, "on the tail")
	near((SnData.mag("V", 256.55) - SnData.mag("V", 134.85)) / 121.7, 0.00975, 0.0003, "the published curve's slope")
	Transients.prepare()
	var t := Transients.near(SnData.direction(), 1e-4, SnData.BURST_JD + 84.0)
	check(t.size() == 1 and t[0].m < 3.0, "any telescope finds it on the right date")

func plates() -> void:
	AstroPlate.prepare()
	near(AstroPlate.density(0.0), AstroPlate.FOG, 1e-9, "no light, only fog")
	near(AstroPlate.undensity(AstroPlate.density(137.0)), 137.0, 1e-3, "the curve reads back")
	var d := SnData.direction()
	var s := AstroPlate.sky_at(SnData.BURST_JD, d)
	near(s.alt, 20.5, 1.5, "its altitude at Las Campanas as the neutrinos passed")
	check(s.sun < -30.0, "in a dark sky: Sun at %s" % s.sun)
	near(AstroPlate.sky_at(SnData.BURST_JD + 0.8035, d).alt, 43.0, 1.0, "and at Shelton's mid-exposure")
	var p0 := AstroPlate.at(AstroPlate.FIELDS.lmc, 1)
	for v: Vector2 in [Vector2(1000, 2000), Vector2(-15000, 9000)]:
		var rd := p0.radec(v)
		check(p0.project(EarthFrame.radec_vec(deg_to_rad(rd.x), deg_to_rad(rd.y))).distance_to(v) < 0.05, "positions on the plate invert")
	# The magnitude: many plates of different lengths, starts and grain.
	var off := []
	var pulls := []
	for k in seeds:
		var p := AstroPlate.at(AstroPlate.FIELDS.lmc, 50 + k)
		p.expose(SnData.BURST_JD + 0.73 + 0.02 * (k % 4), [1800.0, 3600.0, 7200.0, 10800.0][k % 4])
		var at := p.project(d)
		var um := p.diameter(p.centre(at + Vector2(20.0, -15.0)))
		var comps := []
		for r: Array in p.field():
			if r[2] > 7.0: break
			if not r[4] or absf(r[0]) > 20000.0 or absf(r[1]) > 16000.0: continue
			var q := p.diameter(Vector2(r[0], r[1]))
			if not q.is_empty(): comps.append([q[0], r[2]])
		comps.sort_custom(func(a, b): return absf(log(a[0] / um[0])) < absf(log(b[0] / um[0])))
		var g := AstroPlate.calibrate(comps.slice(0, 6), um[0], um[1])
		var truth := SnData.mag("B", p.mid_jd() - SnData.BURST_JD)
		off.append(g.b - truth)
		pulls.append((g.b - truth) / g.sigma)
	var o := stats(off)
	print("  plates: B %+.3f ± %.3f of the truth, pulls %.2f ± %.2f" % [o[0], o[1], stats(pulls)[0], stats(pulls)[1]])
	# Read against the Tarantula's outskirts it comes out a little faint; less than the error quoted.
	check(absf(o[0]) < 0.1, "plate magnitudes within their own error: %s" % o[0])
	check(o[1] < 0.2, "and good to a fifth of a magnitude: %s" % o[1])

func years() -> void:
	var got := {"half": [], "nickel": [], "peak": [], "radius": [], "theta": [], "tilt": [], "distance": []}
	var pulls := []
	for k in seeds * 2:
		var s := SnSurvey.new(300 + k)
		s.every = 2
		s.observe(0.5, 1300.0)
		s.take_hubble()
		var t := s.tail(134.0, 300.0)
		got.half.append(t.half); got.nickel.append(t.nickel); got.peak.append(s.peak().v)
		if k >= seeds: continue
		var f := SnSurvey.fit_ring(s.iue)
		var pts := PackedVector2Array()
		for i in 24: pts.append(s.ridge(Vector2(0.84 * cos(i / 24.0 * TAU), 0.62 * sin(i / 24.0 * TAU))))
		var e := SnSurvey.ellipse(pts)
		pulls.append((f.radius - SnSurvey.RING_LD) / f.radius_s)
		got.radius.append(f.radius); got.theta.append(e.a); got.tilt.append(e.tilt)
		got.distance.append(SnSurvey.distance(f.radius, f.radius_s, e.a, e.a_s)[0])
	var line := "  years:"
	for k: String in got: line += " %s %.4f ± %.4f," % [k, stats(got[k])[0], stats(got[k])[1]]
	print(line.trim_suffix(","))
	near(stats(got.half)[0], 77.5, 1.0, "the tail's half-life")
	near(stats(got.nickel)[0], 0.071, 0.006, "the nickel")
	near(stats(got.peak)[0], 2.96, 0.03, "the maximum")
	near(stats(got.radius)[0], SnSurvey.RING_LD, 9.0, "the ring in light days")
	check(stats(pulls)[1] < 1.7 and absf(stats(pulls)[0]) < 0.9, "the ring's quoted error is its scatter: pulls %s" % [stats(pulls)])
	near(stats(got.theta)[0], 0.808, 0.012, "the ring on the sky")
	near(stats(got.distance)[0], SnSurvey.RING_KPC, 2.5, "the distance")
	# The wrong stretch of the curve gives the wrong answer.
	var s := SnSurvey.new(9)
	s.every = 1
	s.observe(0.5, 700.0)
	check(absf(s.tail(100.0, 160.0).half - 77.2) > 10.0, "a line through the drop off the peak is not cobalt")
	check(s.lost > 60, "weather takes nights: %d" % s.lost)

# A CAMPAIGN

func start(run_seed: int) -> Sn1987aRun:
	var ev := CosmicEvents.new(null)
	var run := Sn1987aRun.new()
	ev.run = run
	run.set_meta("events", ev)
	run.setup(ev, "sn1987a", run_seed)
	run.begin()
	return run

## The run and its owner hold each other; let go of both.
func stop(run: Sn1987aRun) -> void:
	run.finish()
	var ev: CosmicEvents = run.get_meta("events")
	run.remove_meta("events")
	ev.run = null

func press(run: Sn1987aRun, line: String) -> void:
	for a in line.split(";", false):
		check(run.act(a.get_slice(":", 0), a.substr(a.find(":") + 1) if a.contains(":") else ""), "the run can do %s" % a)

## Take back whatever came in from outside the tank, as the wall map shows it.
func drop_muons(run: Sn1987aRun) -> void:
	for i in run.listed():
		if run.marks[run.det_now()].has(i) and run.tape_now().wall[i] <= 0.0: run.toggle_mark(i)

func campaign() -> void:
	var run := start(7)
	check(run.measured.is_empty() and run.hint().length() > 10, "it opens with nothing measured and something to do")
	press(run, "dark;minutes:60;expose;develop;aim:-1.05,0.47;new;comps:6;magnitude")
	check(not run.discovery.is_empty(), "the new star is found on the plate")
	check(run.measured.has("plate_b") and EventRun.off_by(run.results()[7], run.measured.plate_b) < 3.0, "and measured: %s" % str(run.measured.get("plate_b")))
	press(run, "station:kamioka;cut:lo=20;cut:hi=100;cut:width=13;search;look;mark_all;burst")
	check(run.measured.kii_n.value == 11.0, "eleven at Kamiokande-II: %s" % run.measured.kii_n.value)
	near(run.measured.kii_span.value, 12.439, 0.001, "over 12.4 s")
	near(run.measured.kii_time.value, 35.0, 0.1, "by a clock a few seconds slow")
	press(run, "station:imb;cut:lo=20;cut:hi=100;cut:width=6;search;look;mark_all")
	drop_muons(run)
	press(run, "burst;weigh;luck")
	check(run.measured.imb_n.value == 8.0, "eight at IMB: %s" % run.measured.imb_n.value)
	near(run.measured.imb_time.value, 41.374, 0.001, "at 07:35:41.37")
	near(run.measured.temp.value, 3.9, 0.5, "temperature")
	check(run.luck.rows.size() >= 35, "forty more bursts")
	press(run, "station:lascampanas;plan:3;skip:%d;tail:140,300;peak;ring;skip:%d" % [int(500 * 86400), int(1299 * 86400)])
	press(run, "ring_at:0.8,0;ring_at:-0.8,0.05;ring_at:0,0.6;ring_at:0,-0.6;ring_at:0.6,0.42;trace")
	for r: Dictionary in run.results():
		check(run.measured.has(r.key), "%s was measured" % r.key)
		var off := EventRun.off_by(r, run.measured.get(r.key, {}))
		check(is_nan(off) or off < 3.5, "%s within reach of the published value: %s" % [r.key, off])
	var first := str(run.measured)
	stop(run)
	# The same seed again, in other steps of the clock.
	var again := start(7)
	press(again, "dark;minutes:60;open")
	for i in 40: again.events.skip_to(again.clock.t + 100.0)
	press(again, "develop;aim:-1.05,0.47;new;comps:6;magnitude")
	near(again.measured.plate_b.value, run.measured.plate_b.value, 0.03, "the same seed, the same plate")
	stop(again)
	var other := start(8)
	press(other, "station:lascampanas;plan:3;skip:%d;tail:140,300;peak;ring" % int(500 * 86400))
	check(str(other.measured.half) != str(run.measured.half), "another seed, other nights")
	check(first != "" and other.known, "whoever misses the star reads of it in the circular")
	stop(other)
	# Careless: every trigger, a long window, a plate taken before the light came out.
	var bad := start(7)
	press(bad, "minutes:30;expose;develop;aim:-1.05,0.47;new")
	check(bad.discovery.is_empty(), "nothing new on a plate from before the breakout")
	press(bad, "skip:20000;station:kamioka;search")
	check(float(bad.searches.kii.expect) > 0.3, "an uncut tape shows no burst: %s" % bad.searches.kii.expect)
	press(bad, "burst")
	check(not bad.measured.has("kii_n"), "and nothing marked is nothing measured")
	stop(bad)

# THE STAR ITSELF, AND THE DESK

func source() -> void:
	near(SnSourceView.shock(SnSourceView.OUT) / SnData.STAR_R_CM, 1.0, 1e-6, "the shock is at the surface at breakout")
	var last := 0.0
	var falls := true
	for i in 200:
		var r := SnSourceView.shock(SnSourceView.OUT * pow(10.0, -5.0 + i * 0.025))
		falls = falls and r >= last
		last = r
	check(falls, "the shock never goes back")
	# Light by way of the ring's near and far sides: R(1 ∓ sin i).
	for q: Array in [[PI * 0.5, 1.0 - sin(deg_to_rad(SnSurvey.RING_TILT))], [-PI * 0.5, 1.0 + sin(deg_to_rad(SnSurvey.RING_TILT))]]:
		var p := SnSourceView.ring_point(q[0])
		near(p.length() - p.z, q[1], 1e-5, "the ring's light is late by its geometry")
	check(SnSourceView.ring_point(PI * 0.5).y > 0.0, "the near side is the northern one")
	near(SnSourceView.SKY.z.dot(-SkyModel.radec_to_scene(SnData.RA, SnData.DEC).to_v3()), 1.0, 1e-6, "the Earth is where the sky says")
	near(SnSourceView.SKY.determinant(), 1.0, 1e-5, "the view is not mirrored")

func desk() -> void:
	var path := "res://sim/events/sn1987a/sn_instruments.gd"
	var inst: GDScript = load(path)
	check(Telescopes.INSTRUMENTS.has("lco_plate") and Telescopes.at_site("lascampanas").has("lco_plate"), "the astrograph is on the desk")
	AstroPlate.prepare()
	var dark := {}
	# Both with the Moon down.
	for y in [1986, 1987]:
		var jd := Observatory.julian_day(y, 3 if y == 1986 else 2, 10 if y == 1986 else 25) + 1.5 / 24.0
		var f: Dictionary = inst.expose({"dir": SnData.direction(), "target": "SN 1987A", "jd": jd, "exposure": 1800.0, "seed": 5, "px": 30.0, "bodies": [], "stamp": "", "name": "x"})
		check(f.image.get_width() == inst.PX and f.kind == "plate" and f.text != "", "a plate from the desk")
		check(f.limit > 13.5 and f.limit < 16.5, "half an hour in the dark reaches B %s, published about 15" % f.limit)
		var n := 0
		for j in range(-4, 5):
			for i in range(-4, 5):
				if (f.image as Image).get_pixel(inst.PX / 2 + i, inst.PX / 2 + j).r < 0.25: n += 1
		dark[y] = n
	check(dark[1987] >= dark[1986] + 8, "a new star on the plate of 1987: %s" % dark)
	near(Transients.at(SnData.BURST_JD + 85.0)[0].m, 2.96, 0.05, "to the naked eye in May 1987")
