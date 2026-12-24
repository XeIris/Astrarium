extends SceneTree

# GW170817's physics and its campaign, with nothing drawn (docs/physics/kilonova.md):
#   Godot --headless --path . --script res://tools/kilonovacheck.gd [-- seeds=3 only=light,gamma,wave,hunt,campaign]
# The published light curves and the model beside them, the burst monitor's counts and fits, the chirp
# through a gate, the three-detector map, the telescope's night and its photometry; then the campaign as a player
# works it, and as a careless one does. Raise `seeds` to judge the pipelines' bias.

const PARTS := ["light", "gamma", "wave", "hunt", "campaign"]
var checks := 0
var failures := 0
var seeds := 2

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("KILONOVACHECK FAIL ", what)

func near(v: float, want: float, tol: float, what: String) -> void:
	check(absf(v - want) <= tol, "%s: %s, wanted %s ± %s" % [what, v, want, tol])

static func stats(x: Array) -> Array:
	var m := 0.0
	var s := 0.0
	for v: float in x: m += v / x.size()
	for v: float in x: s += (v - m) * (v - m) / maxf(x.size() - 1, 1)
	return [m, sqrt(s)]

func _init() -> void:
	var parts: Array = PARTS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seeds="): seeds = maxi(int(a.substr(6)), 2)
		if a.begins_with("only="): parts = a.substr(5).split(",")
	for p: String in parts:
		var t := Time.get_ticks_msec()
		call(p)
		print("  %s: %.1f s" % [p, (Time.get_ticks_msec() - t) / 1000.0])
	print("KILONOVACHECK DONE checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)

# THE LIGHT

func light() -> void:
	near(KnData.mag("i", 0.4529), 17.476, 0.03, "the discovery magnitude")
	# Villar et al. (2017)'s model as the notes work it out at 1.45 days.
	near(KnData.model_mag("g", 1.45), 18.78, 0.05, "the model's g at 1.45 d")
	check(KnData.mag("g", 3.4) - KnData.mag("g", 1.4) > 2.0, "it fades fast in the blue")
	check(KnData.mag("K", 3.4) - KnData.mag("K", 1.4) < 0.5, "and hardly in the infrared")
	check(KnData.GALAXIES.size() == 88 and KnData.GALAXIES.filter(func(g): return g[4] > 0.0).size() == 50, "88 galaxies, 50 with distances")
	var sum := 0.0
	for g: Array in KnData.GALAXIES: sum += g[3]
	check(sum < 1.02 and sum > 0.5, "the published probabilities add up: %.3f" % sum)
	# Blackbodies through the published magnitudes come out as the published fits did.
	for d: float in [0.6, 1.4, 2.5, 4.5]:
		var pts := []
		for b: String in KnData.LIGHT:
			var l: Array = KnData.LIGHT[b]
			if d >= l[0] - 0.1 and d <= l[-2] + 0.1: pts.append([b, KnData.mag(b, d), 0.06])
		var f := KnFit.blackbody(pts, KnData.MPC)
		var want := Gw170817Run.published_speed(d)
		near(f.r / (d * 86400.0) / KnData.C_CM, want[0], 0.35 * float(want[0]), "speed on day %.1f" % d)
		if d < 1.0: check(f.t_k > 6500.0, "hot at first: %d K" % f.t_k)
		if d > 4.0: check(f.t_k < 3600.0, "cool later: %d K" % f.t_k)
	# The mass fit gives back the mass that made the magnitudes.
	for s: float in [0.6, 1.0, 1.5]:
		var pts := []
		for d: float in [0.5, 1.5, 2.5, 3.5, 5.5]:
			for b: String in ["g", "r", "i", "J", "K"]: pts.append([b, d, KnData.model_mag(b, d, s, 40.0), 0.05])
		near(KnFit.mass(pts, 40.0, 2.0).scale, s, 0.04 * s, "the mass comes back")
	# H0 = v/d for a distance known well.
	var dist := []
	for i in 400: dist.append([43.0 + 0.002 * (i - 200), 1.0, 0.0, 0.0, 0.0])
	near(KnFit.hubble(dist, 3010.0, 30.0).h0, 70.0, 1.0, "H0 of a sharp distance")

# THE GAMMA RAYS

func gamma() -> void:
	var d := Gbm.to_craft(KnData.dir(), Gbm.axes())
	for r: Array in [["n1", 39.0], ["n2", 15.0], ["n5", 42.0]]: near(Gbm.off_axis(r[0], d), r[1], 3.0, "%s's angle to the burst" % r[0])
	check(Gbm.response("n8", d) < 0.1 and Gbm.response("n11", d) < 0.1, "the far side sees nothing")
	var jd := KnData.DAY0 + KnData.SEC0 / 86400.0
	near(SpaceVantage.clearance(SpaceVantage.orbit("fermi", jd)[0], KnData.dir()), 29.0, 6.0, "the source stands clear of the Earth")
	var starts := []
	var errs := []
	var fired := 0
	var far := []
	var n := seeds * 3
	for s in n:
		var g := Gbm.new(100 + s)
		var on := ["n1", "n2", "n5"]
		var c := g.around(on, "50-300", 1.3, 2.9)
		var f := Gbm.fit_pulse(c, 1.3, 2.9, s, 24)
		starts.append(f.start)
		errs.append(f.sigma)
		if not g.first(-20.0, 20.0, "50-300", Gbm.WINDOWS, 4.5).is_empty(): fired += 1
		check(g.first(-60.0, -2.0, "50-300", Gbm.WINDOWS, 5.5).is_empty(), "nothing triggers before it (seed %d)" % s)
		if s < seeds:
			var none := Gbm.fit_pulse(g.around(["n6", "n8", "n11"], "50-300", 1.3, 2.9), 1.3, 2.9, s, 4)
			check(none.sure < 5.0, "detectors that look away do not show it: %.1f" % none.sure)
			var m := g.locate("50-300", f.start - 0.05, f.start + 0.7)
			far.append(m.a90)
			check(m.best.dot(KnData.dir()) > cos(deg_to_rad(35.0)), "the rates point near it (seed %d)" % s)
	var st := stats(starts)
	var se := stats(errs)
	print("  burst starts %.3f ± %.3f s (own errors %.3f), triggers in %d of %d, 90%% areas %s" % [st[0], st[1], se[0], fired, n, far.map(func(a): return roundi(a))])
	near(st[0], 1.735, 0.03 + 3.0 * maxf(st[1], se[0]) / sqrt(n), "the burst's start is not biased")
	check(fired * 10 >= n * 7, "the flight trigger mostly fires: %d of %d" % [fired, n])
	for a: float in far: check(a > 500.0 and a < 6000.0, "a wide patch: %d deg²" % a)

# THE WAVE

func wave() -> void:
	near(GwNoise.horizon("H1:O2", GwWaveform.bns(1.4, 1.4)), 107.0, 6.0, "Hanford's horizon")
	near(GwNoise.horizon("L1:O2", GwWaveform.bns(1.4, 1.4)), 218.0, 12.0, "Livingston's")
	near(GwNoise.horizon("V1:O2", GwWaveform.bns(1.4, 1.4)), 58.0, 5.0, "Virgo's")
	var tr := KnStrain.track(KnStrain.MC, 0.0, 30.0, 300.0)
	near(tr[0].x, -55.0, 4.0, "a minute above 30 Hz")
	# The readout against a noiseless chirp through the filter with its data cut and not.
	var clean := KnStrain.new(3)
	clean.data.with_noise = false
	clean.data.glitches = []
	for half: float in [0.1, 1.0]:
		var snr := []
		for g: Array in [[], [[KnStrain.GLITCH, half, 0.5]]]:
			var p := clean.prepare("L1", g)
			p.s = GwNoise.psd("L1:O2", p.df, p.s.size())
			snr.append(GwSearch.loudest(p, GwSearch.filter(p, KnStrain.template(KnStrain.MC, KnStrain.Q)), -0.05, 0.05).snr)
		near(KnStrain.lost([[KnStrain.GLITCH, half, 0.5]], 0.015, KnStrain.MC), 1.0 - pow(snr[1] / snr[0], 2.0), 0.1, "what a cut of %.1f s each side loses" % half)
	var jd := KnData.DAY0 + KnData.SEC0 / 86400.0
	var pull := []
	var off := []
	var level := []
	var a2 := []
	var a3 := []
	var there := []
	for s in seeds:
		var w := KnStrain.new(300 + s)
		var p := KnStrain.spread(3, func(i): return w.prepare(KnStrain.DETS[i], [[KnStrain.GLITCH, 0.1, 0.5]] if i == 1 else []))
		var r := KnStrain.refine([p[0], p[1]], KnStrain.MC + 0.0002 * (s % 3 - 1), 0.017, true)
		off.append(r.mc[0] - KnStrain.MC)
		pull.append((r.mc[0] - KnStrain.MC) / r.mc[1])
		var k := KnStrain.arrivals(p, r.best, 0.017)
		check(not k[0].quiet and not k[1].quiet and k[2].snr < 6.0, "two hear it and Virgo hardly: %.1f %.1f %.1f" % [k[0].snr, k[1].snr, k[2].snr])
		near(k[0].t - k[1].t, w.truth.response.H1.delay - w.truth.response.L1.delay, 0.0008, "the delay between the sites")
		var two := GwSky.locate([k[0], k[1]], jd, 1.0, 300, s)
		var three := KnSky.locate([k[0], k[1]], [k[2]], two, jd, 2, 140, s)
		a2.append(two.a90)
		a3.append(three.a90)
		level.append(GwSky.level(GwSky.grid(three), deg_to_rad(KnData.HOST_RA), deg_to_rad(KnData.HOST_DEC)))
		there.append(GwSky.quantiles(KnSky.distance([k[0], k[1]], [k[2]], KnData.host_dir(), jd, 4000, s), [0.5])[0])
	print("  chirp mass off by %s, in its own σ %s" % [stats(off), stats(pull)])
	print("  90%% areas: two sites %s, with Virgo %s; the source at levels %s; distances there %s" % [a2.map(func(a): return roundi(a)), a3.map(func(a): return roundi(a)), level.map(func(a): return snappedf(a, 0.01)), there.map(func(a): return snappedf(a, 0.1))])
	near(stats(off)[0], 0.0, 0.0002, "the chirp mass is not biased")
	for i in a2.size():
		check(a2[i] > 60.0 and a2[i] < 800.0 and a3[i] < 0.6 * a2[i], "Virgo narrows the map: %d to %d" % [a2[i], a3[i]])
	check(level.min() < 0.9 or seeds < 2, "the source lies inside the maps")
	near(stats(there)[0], KnData.MPC, 16.0, "the distance at the galaxy")

# THE TELESCOPE

func hunt() -> void:
	SwopeHunt.prepare()
	var h := SwopeHunt.new(3)
	var ut := func(t: float) -> float: return fposmod((t + KnData.SEC0) / 3600.0, 24.0)
	near(ut.call(h.dusk(0)), 23.22, 0.03, "the Sun 12° down at 23:13 UTC")
	near(ut.call(h.lowest(0, KnData.dir())), 1.45, 0.06, "the galaxy sets at 01:27 UTC")
	var w := PackedFloat64Array()
	for g: Array in KnData.GALAXIES: w.append(g[3])
	for k in 8:
		var at := 0
		for i in w.size():
			if w[i] > w[at]: at = i
		var f := SwopeHunt.field_for(at, w)
		check(f[1].has(at), "a field holds the galaxy it was made for")
		h.add(f[0])
		for i: int in f[1]: w[i] = 0.0
	var got := h.advance(0.0, 60000.0)
	check(got.size() == 8, "eight fields taken: %d" % got.size())
	near((got[-1].until - got[0].from) / 60.0, 20.0, 3.0, "in the twenty minutes they took")
	# The same queue in small steps of the clock is the same night.
	var again := SwopeHunt.new(3)
	for f: Dictionary in got: again.add(f.dir)
	var t := 0.0
	while t < 60000.0:
		again.advance(t, t + 97.0)
		t += 97.0
	near(again.frames[-1].t, got[-1].t, 1e-6, "the clock's steps do not matter")
	# Photometry of the known source against the table, over many frames.
	for r: Array in [["g", 0.47, 0.01], ["i", 0.47, 0.01], ["r", 2.45, 0.03], ["i", 3.45, 0.04]]:
		var n := 10 * seeds
		var q := KnStrain.spread(n, func(i): return h.measure(SwopeHunt.cutout({"dir": KnData.dir(), "filter": r[0], "exposure": 180.0, "t": float(r[1]) * 86400.0, "x": 1.4, "sky_v": 21.5, "seeing": 1.1, "evening": i, "seed": i * 7 + 1}, KnData.dir(), 64), 32.0, 32.0, true))
		var off := stats(q.map(func(m): return m.m - KnData.mag(r[0], r[1])))
		var own: float = stats(q.map(func(m): return m.m_err))[0]
		near(off[0], 0.0, r[2] + 3.0 * off[1] / sqrt(n), "%s on day %.2f is not biased" % [r[0], r[1]])
		check(off[1] < 1.6 * own and off[1] > 0.55 * own, "and scatters as it says: %.3f, %.3f" % [off[1], own])

# A CAMPAIGN

func start(run_seed: int) -> Gw170817Run:
	var ev := CosmicEvents.new(null)
	var run := Gw170817Run.new()
	ev.run = run
	run.set_meta("events", ev)
	run.setup(ev, "gw170817", run_seed)
	run.begin()
	return run

## The run and its owner hold each other; let go of both.
func stop(run: Gw170817Run) -> void:
	run.finish()
	var ev: CosmicEvents = run.get_meta("events")
	run.remove_meta("events")
	ev.run = null

func press(run: Gw170817Run, line: String) -> void:
	for a in line.split(";", false):
		check(run.act(a.get_slice(":", 0), a.substr(a.find(":") + 1) if a.contains(":") else ""), "the run can do %s" % a)

## Go through the pictures as a player would: the first leftover that is shaped like a star and was not there before.
## With `careless`, the first that is not.
func look(run: Gw170817Run, careless := false) -> bool:
	for f: Dictionary in run.searched():
		press(run, "frame:%d" % f.id)
		for k in f.galaxies.size():
			var c: Dictionary = run.cut.data
			var gone := []
			for peak in 4:
				var best := Vector2.ZERO
				var top := 0.0
				for i in c.diff.size():
					var x: float = c.diff[i] / c.noise[i]
					if x > top:
						var p := Vector2(i % int(c.w) + 0.5, i / int(c.w) + 0.5)
						if gone.all(func(q): return q.distance_to(p) > 6.0):
							top = x
							best = p
				gone.append(best)
				run.act("inspect", "%f,%f" % [best.x, best.y])
				if run.mark.snr > 8.0 and (run.mark.like < 0.8 if careless else run.mark.like > 0.93) and run.mark.before < 0.25: return true
			press(run, "next")
	return false

func campaign() -> void:
	var run := start(7)
	check(run.measured.is_empty() and run.hint().length() > 10, "it opens with nothing measured and something to do")
	press(run, "skip:60;dets:n1,n2,n5;stretch:1.3,2.9;burst;gamma;station:livingston;skip:400;gate:-1.04,0.1,0.5;mc:1.2;search;gammamap:1")
	check(run.maps.has("all"), "the three detectors' map and the gamma rays' together")
	press(run, "station:lascampanas;fill:14;skip:48000")
	check(run.hunt.frames.size() >= 10, "the night's pictures: %d" % run.hunt.frames.size())
	check(look(run), "the new star is in one of them")
	press(run, "report;every:1;tonight;skip:%d" % int(12.0 * 86400.0))
	var first := str(run.measured)
	for r: Dictionary in run.results():
		check(run.measured.has(r.key), "%s was measured" % r.key)
		var off := EventRun.off_by(r, run.measured.get(r.key, {}))
		check(is_nan(off) or off < 3.5, "%s within reach of the published value: %s" % [r.key, off])
	near(run.found.off, 10.31, 0.25, "from the galaxy's middle, ″")
	check(run.nights.size() >= 3 and run.nights[0].t_k > run.nights[-1].t_k, "and it cools")
	stop(run)
	# The same seed again, in small steps of the clock.
	var again := start(7)
	for i in 420: again.events.skip_to(again.clock.t + 0.5)
	press(again, "dets:n1,n2,n5;stretch:1.3,2.9;burst;station:livingston;skip:400;gate:-1.04,0.1,0.5;mc:1.2;search")
	near(again.measured.mc.value, run.measured.mc.value, 1e-9, "the same seed, the same mass")
	near(again.burst.fit.start, run.burst.fit.start, 1e-9, "and the same burst")
	near(again.trigger.t, run.trigger.t, 1e-9, "and the same trigger")
	# Reporting a particle hit: the nights that follow find nothing there.
	press(again, "station:lascampanas;fill:14;skip:48000")
	check(look(again, true), "a particle hit in one of the pictures")
	press(again, "report;every:1;skip:350000")
	check(again.found.get("gone", false) and not again.measured.has("speed") and not again.measured.has("mass"), "what was never a star does not come back")
	stop(again)
	# Careless: the glitch left in, the wrong detectors, the wrong galaxies.
	var bad := start(8)
	press(bad, "skip:60;dets:n7,n8,n10,n11;stretch:-3.0,-1.5;burst")
	check(not bad.measured.has("delay") and bad.burst.weak, "no burst where there is none")
	press(bad, "station:livingston;skip:400;mc:1.4;search")
	check(bad.mc.is_empty(), "no chirp at the wrong mass")
	press(bad, "mc:1.2;search")
	check(bad.mc.is_empty() and not bad.measured.has("mc"), "a glitch left in is no chirp either")
	press(bad, "gate:-1.04,1.5,1.0;search")
	check(bad.heard.size() == 3 and bad.heard[1].snr < 23.0, "too wide a cut takes the signal")
	press(bad, "station:lascampanas;field:205,-28;skip:43000;frame:0;inspect:40,40")
	check(bad.mark.snr < 6.0, "empty sky is empty")
	bad.report()
	check(bad.found.is_empty() or bad.mark.snr >= 4.0, "and cannot be reported")
	check(first != str(bad.measured), "another seed, other numbers")
	stop(bad)
