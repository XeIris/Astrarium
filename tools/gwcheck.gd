extends SceneTree

# The gravitational-wave library and GW150914 (sim/events/gw/, docs/physics/gravitational-waves.md):
#   Godot --headless --path . --script res://tools/gwcheck.gd [-- only=<part or group>] [seeds=N]

var checks := 0
var failures := 0
var first := 1                  # the first of campaigns()' seeds
var seeds := 10

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("GWCHECK FAIL ", what)

func near(a: float, b: float, tol: float, what: String) -> void:
	check(absf(a - b) <= tol, "%s: %s against %s ± %s" % [what, a, b, tol])

## Only on request: `campaigns` takes some ten seconds a seed.
const ASKED := ["campaigns"]
const PARTS := ["transforms", "waveform", "tides", "geometry", "noise", "filter", "weighing", "sky", "chance", "stars", "campaign", "repeat", "careless", "desk"]
## What check.py runs side by side.
const GROUPS := {"library": ["transforms", "waveform", "tides", "geometry", "noise", "filter", "sky", "chance", "stars"], "rest": ["careless", "desk"]}

func _init() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="): only = a.substr(5)
		if a.begins_with("seeds="): seeds = int(a.substr(6))
		if a.begins_with("from="): first = int(a.substr(5))
	for p: String in PARTS + ASKED:
		if only == p or only == "" and p in PARTS or p in GROUPS.get(only, []):
			var t0 := Time.get_ticks_msec()
			await call(p)
			print("  %s %.2f s" % [p, (Time.get_ticks_msec() - t0) / 1000.0])
	print("GWCHECK DONE checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)

func rnd(n: int, s: int) -> PackedFloat64Array:
	var r := RandomNumberGenerator.new()
	r.seed = s
	var x := PackedFloat64Array()
	x.resize(n)
	for i in n: x[i] = r.randfn()
	return x

func transforms() -> void:
	for n: int in [2, 8, 16, 32, 64]:
		var x := rnd(n, n)
		var z := GwDsp.rfft(x)
		var worst := 0.0
		for k in n / 2 + 1:
			var a := 0.0
			var b := 0.0
			for i in n:
				a += x[i] * cos(TAU * i * k / n)
				b -= x[i] * sin(TAU * i * k / n)
			worst = maxf(worst, absf(a - z[0][k]) + absf(b - z[1][k]))
		check(worst < 1e-11, "rfft of %d against the sum: %s" % [n, worst])
		var y := GwDsp.irfft(z[0], z[1], n)
		worst = 0.0
		for i in n: worst = maxf(worst, absf(x[i] - y[i]))
		check(worst < 1e-13, "irfft of %d undoes it: %s" % [n, worst])
	near(GwDsp.median_bias(1), 1.0, 1e-12, "median of one")
	near(GwDsp.median_bias(31), log(2.0), 0.02, "median of many exponentials")
	var p := GwDsp.welch(rnd(65536, 5), 1024.0, 1024)
	var m := 0.0
	for k in range(10, 500): m += p.s[k] / 490.0
	near(m, 2.0 / 1024.0, 0.02 * 2.0 / 1024.0, "Welch on white noise")

func waveform() -> void:
	var w := GwWaveform.bbh(38.9, 31.6)
	# An independent Python version, itself checked against the published tables.
	near(w.final_spin, 0.6804965222, 1e-9, "final spin")
	near(w.radiated, 0.04738844407, 1e-10, "radiated share")
	near(w.f_ring, 0.08757664313, 2e-5, "ringdown frequency")
	near(w.f_peak, 0.0775537516, 2e-5, "f_peak")
	for row: Array in [["rho1", 4022.775505], ["sigma4", 4355.412052], ["beta2", -2.380214121], ["alpha5", 0.9930181501], ["gamma2", 0.8500384233], ["v2", 0.8702458651]]:
		near(w._c[row[0]] / row[1], 1.0, 1e-8, row[0])
	for r: Array in [[0.004, 198.71609, 57.951683, -54887.025], [0.012, 49.318662, -44.206159, -2132.4444], [0.018, 28.588435, -51.020915, -557.66291], [0.03, 15.254012, -53.501384, -20.298479],
			[0.05, 10.125182, -51.821112, 150.20314], [0.07, 8.3427352, -48.074391, 222.45037], [0.09, 4.5504814, -42.790826, 289.98391], [0.12, 0.18927582, -34.993447, 245.44479]]:
		near(w.amplitude(r[0]) / r[1], 1.0, 3e-3 if r[0] > 0.08 else 3e-4, "A(%s)" % r[0])
		near(w.phase(r[0])[0], r[2], 0.01, "φ(%s)" % r[0])
		near(w.phase(r[0])[1] / r[3], 1.0, 1e-3, "φ′(%s)" % r[0])
	near(w.f_ring / w.ms, 252.0, 2.0, "ringdown Hz (published 251 ± 8)")
	near(1e3 * w.ms / (TAU * w.f_damp), 4.07, 0.05, "ringdown ms (published 4.0 ± 0.3)")
	near(w.radiated * 65.0, 3.08, 0.01, "solar masses radiated (published 3.0 ± 0.5)")
	near(GwWaveform.separation(70.6, 150.0), 348.0, 1.0, "Kepler's 350 km at 150 Hz")
	# The time series: peak where it was asked for, and the frequency there.
	var fs := 8192.0
	var h := w.series(fs, 16384, 12000.0, 410.0)
	var best := 0
	var top := 0.0
	for i in 16384:
		var e: float = h[0][i] ** 2 + h[1][i] ** 2
		if e > top:
			top = e
			best = i
	check(absi(best - 12000) <= 1, "the strain peaks at t = 0: sample %d" % best)
	var a := atan2(h[1][best + 4], h[0][best + 4]) - atan2(h[1][best - 4], h[0][best - 4])
	# Numerical relativity: Mω of the (2,2) mode at its peak is 0.36 for equal masses without spin.
	near(fposmod(a, TAU) * fs / 8.0 / TAU, 0.36 / (TAU * w.ms), 6.0, "frequency at the peak")
	near(-w.time_of(35.0), 0.129, 0.012, "35 Hz to the peak")
	near(sqrt(top) / 2.0e-21, 1.0, 0.35, "face-on peak strain at 410 Mpc: %s" % sqrt(top))

func tides() -> void:
	var t := GwWaveform.tidal(1.6, 1.2, 300.0, 700.0)
	var e := 16.0 / 13.0 * ((1.6 + 14.4) * pow(1.6, 4.0) * 300.0 + (1.2 + 19.2) * pow(1.2, 4.0) * 700.0) / pow(2.8, 5.0)
	near(t[0], e, 1e-9 * e, "Λ̃ against its other form")
	near(GwWaveform.tidal(1.4, 1.4, 400.0, 400.0)[0], 400.0, 1e-9, "Λ̃ of equal stars")
	var w := GwWaveform.bns(1.46, 1.29)
	near(w.f_end, 4397.0 / 2.75, 3.0, "ISCO")
	near(-w.time_of(30.0), 5.0 / 256.0 * pow(PI * 30.0, -8.0 / 3.0) * pow(w.mchirp * GwWaveform.MSUN_S, -5.0 / 3.0), 2.0, "leading-order time from 30 Hz")
	var d: float = GwWaveform.bns(1.46, 1.29, 400.0, 400.0).phase(0.02)[0] - w.phase(0.02)[0]
	check(d < -1.0 and d > -30.0, "tides advance the phase: %s rad at Mf 0.02" % d)
	# The slope of the phase is its derivative.
	for x: Array in [[w, 0.01], [GwWaveform.bns(1.46, 1.29, 400.0, 300.0, 0.02, 0.01), 0.015], [GwWaveform.bbh(60.0, 20.0, 0.5, -0.3), 0.012]]:
		var f: float = x[1]
		var g: float = (x[0].phase(f * 1.00001)[0] - x[0].phase(f * 0.99999)[0]) / (2e-5 * f)
		near(x[0].phase(f)[1] / g, 1.0, 1e-6, "phase slope")

func geometry() -> void:
	near(GwDetector.baseline("H1", "L1") * 1e3, 10.0128, 1e-3, "H–L light time")
	near(GwDetector.baseline("H1", "V1") * 1e3, 27.288, 1e-3, "H–V light time")
	near(GwDetector.baseline("L1", "V1") * 1e3, 26.448, 1e-3, "L–V light time")
	var day := Observatory.julian_day(2015, 9, 14)
	near(GwDetector.gps(day, 35445.4), 1126259462.4, 1e-5, "GPS time of the event")
	near(GwDetector.gps(Observatory.julian_day(2017, 8, 17), 45664.43), 1187008882.43, 1e-5, "GPS time of GW170817")
	var jd := day + 35445.4 / 86400.0
	var n := EarthFrame.radec_vec(1.95, -1.27)
	# The references leave out precession since J2000 (0.2°).
	near(GwDetector.between("H1", "L1", n, jd) * 1e3, 6.98, 0.05, "Hanford's delay")
	var h := GwDetector.response("H1", n, 0.82, jd)
	var l := GwDetector.response("L1", n, 0.82, jd)
	for r: Array in [[h[0], 0.579], [h[1], -0.451], [l[0], -0.527], [l[1], 0.205]]: near(r[0], r[1], 0.01, "antenna pattern")
	print("    t_H1 − t_geo %.3f ms" % (h[2] * 1e3))
	var r := GwDetector.ring("H1", "L1", 0.0069, jd)
	near(rad_to_deg(r.half), 46.44, 0.05, "the ring's half-angle")
	near(rad_to_deg(atan2(r.axis.y, r.axis.x)), 102.23, 0.3, "the ring's axis, RA")
	near(rad_to_deg(asin(r.axis.z)), -27.29, 0.3, "the ring's axis, Dec")
	# Overhead, along the arms' own axes: ±1.
	for d: String in GwDetector.DET:
		var p := GwDetector.placed(d, GwDetector.frame(jd))
		var up: DVec3 = p.x.cross(p.y).normalized()
		var best := 0.0
		for i in 90:
			best = maxf(best, absf(GwDetector.pattern(p, up, i * PI / 90.0)[0]))
		near(best, 1.0, 2e-3, "%s overhead" % d)
		check(absf(p.x.dot(p.y)) < 1e-3, "%s arms at right angles" % d)

func noise() -> void:
	# One stretch, however it is cut and at any rate.
	var a := GwNoise.stretch("H1", "O1", 3, 1126259400, 0, 8192, 2048.0)
	var b := GwNoise.stretch("H1", "O1", 3, 1126259400, 1000, 500, 2048.0)
	var worst := 0.0
	for i in 500: worst = maxf(worst, absf(a[1000 + i] - b[i]))
	check(worst == 0.0, "a stretch cut differently has the same samples")
	check(GwNoise.stretch("H1", "O1", 4, 1126259400, 0, 8, 2048.0) != a.slice(0, 8), "another seed, other noise")
	for q: Array in [["H1", "O1", 7.2e-23], ["L1", "O1", 7.2e-23], ["V1", "O2", 2e-22]]:
		var k := GwNoise.key(q[0], q[1])
		var x := GwNoise.stretch(q[0], q[1], 5, 1126259000, 0, 1 << 18, 2048.0)
		var p := GwDsp.welch(x, 2048.0, 8192)
		var r := 0.0
		var m := 0
		for i in range(int(30.0 / p.df), int(400.0 / p.df)):
			var f: float = i * p.df
			var want := GwNoise.asd(k, f)
			if absf(GwNoise.curve(k, f) / want - 1.0) > 1e-6 or _near_line(k, f, 2.0): continue
			r += log(sqrt(p.s[i]) / want)
			m += 1
		near(r / m, 0.0, 0.02, "%s: the noise has its published density (mean log ratio, %d bins)" % [k, m])
		var peak := 0.0
		for i in range(int(59.0 / p.df), int(61.0 / p.df)): peak += p.s[i] * p.df
		# A steady line is the same in every segment, so the median's correction does not apply to it.
		if q[1] == "O1": near(sqrt(2.0 * peak * GwDsp.median_bias(p.n)) / (0.831 * GwNoise.LINES[k][2][1]), 1.0, 0.12, "%s: the mains line's amplitude" % k)
	var w := GwWaveform.bns(1.4, 1.4)
	near(GwNoise.horizon("H1:O1", w), 165.5, 4.0, "H1 O1 horizon (GWOSC 169)")
	near(GwNoise.horizon("L1:O1", w), 148.3, 4.0, "L1 O1 horizon (GWOSC 147)")
	near(GwNoise.horizon("H1:O2", w), 107.0, 3.0, "H1 on 17 August 2017 (published 107)")
	near(GwNoise.horizon("L1:O2", w), 218.0, 4.0, "L1 (published 218)")
	near(GwNoise.horizon("V1:O2", w), 58.0, 2.0, "V1 (published 58)")
	var n := 0
	for s in 40: n += GwNoise.blips("H1", "O1", s, 1126259400.0, 1126259400.0 + 86400.0).size()
	near(n / 40.0, 39.0, 3.0, "blips a day")

func _near_line(k: String, f: float, w: float) -> bool:
	for l: Array in GwNoise.LINES[k]:
		if absf(f - l[0]) < w: return true
	return false

## The published source, on the published curves.
func _event(s: int) -> GwData:
	var d := GwData.new(Observatory.julian_day(2015, 9, 14), 35445.408, "O1", ["H1", "L1"], s)
	d.add_signal(GwWaveform.bbh(38.9, 31.6), EarthFrame.radec_vec(1.95, -1.27), {"psi": 0.82, "cosi": cos(deg_to_rad(143.0)), "mpc": 470.0, "phi": 1.0})
	d.with_blips = false
	return d

func filter() -> void:
	var fs := 1024.0
	var n := 8192
	var df := fs / n
	var w := GwWaveform.bbh(38.9, 31.6)
	var h := w.tilde(df, n / 2 + 1, 100.0, 0.0, 20.0)
	var d0 := _event(1)
	var ex := {"H1": d0.expected_snr(d0.signals[0], "H1"), "L1": d0.expected_snr(d0.signals[0], "L1")}
	print("    expected SNR H1 %.2f L1 %.2f network %.2f" % [ex.H1, ex.L1, sqrt(ex.H1 ** 2 + ex.L1 ** 2)])
	near(sqrt(ex.H1 ** 2 + ex.L1 ** 2), 24.0, 1.0, "network SNR (published 24)")
	var got := {"H1": [], "L1": []}
	var late := []
	var chi := []
	var pure := 0.0
	var tail := 0
	var cells := 0
	for s in range(1, seeds + 1):
		var d := _event(s)
		var at := {}
		for q: String in d.dets:
			var whole := d.strain(q, -34.0, int(64 * fs), fs)
			var p := GwDsp.welch(whole.x, fs, 4096)
			var i0 := int(30 * fs)
			var x: PackedFloat64Array = whole.x.slice(i0, i0 + n)
			var t0: float = whole.t0 + 30.0
			var z := GwDsp.spectrum(GwDsp.taper(x, int(fs)), fs)
			var ps := GwDsp.resample(p, df, n / 2 + 1)
			var m := GwDsp.matched(z, h, ps, df, int(20.0 / df), int(500.0 / df), 8192)
			var pk := GwDsp.peak(m, z, h, ps, df, int(20.0 / df), int(500.0 / df), -t0 - 0.05, -t0 + 0.05)
			got[q].append(pk.snr)
			at[q] = pk.t + t0
			chi.append(GwDsp.chisq(z, h, ps, df, int(20.0 / df), int(500.0 / df), m.sigma, pk.t))
			# Off the signal: each part a unit normal.
			for i in range(int(5.0 / m.dt), int(6.9 / m.dt)):
				var e: float = m.re[i] ** 2 + m.im[i] ** 2
				pure += e
				if e > 9.21: tail += 1
				cells += 1
		late.append((at.H1 - at.L1) * 1e3)
	for q: String in got:
		var ms := stats(got[q])
		print("    %s SNR %.2f ± %.2f (expected %.2f)" % [q, ms[0], ms[1], ex[q]])
		# A noise curve measured on 64 s, and the lines' skirts, cost a real filter about 2%.
		near(ms[0], 0.98 * ex[q], 0.02 * ex[q] + 3.0 / sqrt(seeds), "%s: SNR recovered" % q)
		near(ms[1], 1.05, 3.2 / sqrt(2.0 * seeds), "%s: SNR scatter of one" % q)
	var dl := stats(late)
	print("    delay %.3f ± %.3f ms" % dl)
	var want: float = (d0.signals[0].response.H1.delay - d0.signals[0].response.L1.delay) * 1e3
	near(dl[0], want, 3.0 * dl[1] / sqrt(seeds) + 0.02, "the delay, without bias")
	check(dl[1] < 0.6, "the delay's scatter")
	near(stats(chi)[0], 1.0, 0.25, "χ² of the right template")
	near(pure / cells, 2.0, 0.35, "noise alone: ⟨ρ²⟩ = 2")
	near(100.0 * tail / cells, 1.0, 1.0, "noise alone: 1% above ρ² = 9.21")

func _preps(d: GwData, o := {}) -> Array:
	return d.dets.map(func(q):
		var r := {"det": q, "t": -1.0}
		r.merge(o)
		return GwSearch.prepare(d, r))

## Masses from the data over many seeds: no bias, and errors that mean what they say.
func weighing() -> void:
	var seeds := mini(seeds, 8) if seeds == 10 else seeds
	var jobs := []
	for s in seeds: jobs.append({"seed": 100 + s})
	var id := WorkerThreadPool.add_group_task(func(i: int):
		var p := _preps(_event(jobs[i].seed), {"noise": 64.0})
		var tried := []
		for a in 13:
			for b in 5:
				for c in 3: tried.append(GwSearch.try_template(p, 24.6 + a * 1.05, 0.35 + b * 0.15, -0.3 + c * 0.3, -0.05, 0.05))
		# As the run does it: a second draw round what the first one found.
		var step := [1.05, 0.15, 0.3]
		for round_ in 2:
			var fine := []
			for c: Dictionary in GwSearch.around(tried, step, 420, 1 + round_, [0.4, 0.8][round_]):
				var r := GwSearch.try_template(p, c.mc, c.q, c.chi, -0.05, 0.05)
				r.w = c.w
				fine.append(r)
			tried = fine
			step = step.map(func(x): return x * 0.6)
		jobs[i].got = GwSearch.weigh(tried), seeds)
	WorkerThreadPool.wait_for_group_task_completion(id)
	var pull := []
	for k: Array in [["mc", 30.47], ["total", 70.5], ["final", 67.16], ["spin", 0.6805]]:
		var v := []
		var e := []
		for j: Dictionary in jobs:
			v.append(j.got[k[0]][0])
			e.append(j.got[k[0]][1])
			if k[0] == "mc": pull.append((j.got.mc[0] - 30.47) / j.got.mc[1])
		var m := stats(v)
		print("    %s %.3f ± %.3f (true %.3f, own error %.3f)" % [k[0], m[0], m[1], k[1], stats(e)[0]])
		near(m[0], k[1], 3.0 * m[1] / sqrt(seeds) + 0.35 * stats(e)[0], "%s from the data" % k[0])
	print("    effective templates %.0f, chi %.3f, q %.3f" % [stats(jobs.map(func(j): return j.got.count))[0], stats(jobs.map(func(j): return j.got.chi[0]))[0], stats(jobs.map(func(j): return j.got.q[0]))[0]])
	print("    pull of the chirp mass %.2f ± %.2f" % stats(pull))
	# By count, not by scatter: one noise in thirty (seed 102 here) truly fits a lighter, spinning pair better, by e⁶ or more.
	pull.sort()
	check(absf(pull[seeds / 2]) < 0.9 and pull.filter(func(x): return absf(x) < 1.0).size() * 2 >= seeds and pull.filter(func(x): return absf(x) > 3.0).size() * 6 <= seeds,
		"the chirp mass's own error covers its scatter: %s" % [pull])

func sky() -> void:
	near(GwSky.luminosity_distance(0.09), 425.0, 6.0, "z 0.09")
	near(GwSky.luminosity_distance(GwSky.redshift(470.0)), 470.0, 0.01, "redshift inverts it")
	var jobs := []
	for s in seeds: jobs.append({"seed": 200 + s})
	var w := GwWaveform.bbh(38.9, 31.6)
	var id := WorkerThreadPool.add_group_task(func(i: int):
		var d := _event(jobs[i].seed)
		var p := _preps(d)
		var k := GwSearch.coincident(p[0], GwSearch.filter(p[0], w), p[1], GwSearch.filter(p[1], w), -0.05, 0.05)
		var t0 := Time.get_ticks_msec()
		var m := GwSky.locate(k, d.jd(), 2.0, 400, jobs[i].seed)
		jobs[i].ms = Time.get_ticks_msec() - t0
		jobs[i].map = m
		jobs[i].at = GwSky.level(GwSky.grid(m), 1.95, -1.27)
		jobs[i].d = GwSky.quantiles(m.dist, [0.05, 0.5, 0.95])
		jobs[i].k = k, seeds)
	WorkerThreadPool.wait_for_group_task_completion(id)
	var inside := 0
	var held := 0
	var areas := []
	var mids := []
	for j: Dictionary in jobs:
		if j.at < 0.9: inside += 1
		if j.d[0] < 470.0 and j.d[2] > 470.0: held += 1
		areas.append(j.map.a90)
		mids.append(j.d[1])
	print("    truth inside 90%% in %d of %d; 90%% area %.0f ± %.0f deg²; distance %.0f (%.0f–%.0f), median over seeds %.0f ± %.0f Mpc; %d ms" % ([inside, seeds] + stats(areas) + [jobs[0].d[1], jobs[0].d[0], jobs[0].d[2]] + stats(mids) + [jobs[0].ms]))
	check(inside >= ceili(seeds * 0.65), "the 90% region holds the source")
	check(held >= ceili(seeds * 0.65), "the 90% distance range holds the source")
	check(stats(areas)[0] > 150.0 and stats(areas)[0] < 1600.0, "the size of the region (published 600 deg²)")

## Triggers in noise and the time slides.
func chance() -> void:
	var d := _event(7)
	d.with_blips = true
	var w := GwWaveform.bbh(38.9, 31.6)
	var got := {}
	var id := WorkerThreadPool.add_group_task(func(i: int): got[i] = GwSearch.triggers(d, d.dets[i / 5], w, -600.0 + (i % 5) * 240.0, -600.0 + (i % 5 + 1) * 240.0), 10)
	WorkerThreadPool.wait_for_group_task_completion(id)
	var a := []
	var b := []
	for i in 5:
		a.append_array(got[i])
		b.append_array(got[5 + i])
	print("    20 minutes: %d and %d triggers above 4" % [a.size(), b.size()])
	var r := GwSearch.slides(a, b, 1200.0, 3, 0.0)
	near(r.seconds, 1200.0 * 11999.0, 1300.0, "time the slides stand for")
	var ev := 0.0
	for x: Array in r.real: if absf(x[0]) < 0.1: ev = maxf(ev, x[1])
	near(ev, 24.0, 3.5, "the event among the real coincidences")
	check(GwSearch.above(r.pairs, ev) == 0, "no slide does as well")
	check(r.pairs.size() > 5, "the slides find false pairs: %d" % r.pairs.size())
	# A wrong template: neutron stars' chirp finds nothing like it.
	var p := _preps(d, {"span": 8.0})
	var ns := GwWaveform.bbh(8.0, 6.0)
	var m := GwSearch.loudest(p[0], GwSearch.filter(p[0], ns), -0.5, 0.5)
	check(m.snr < 13.0 and m.chi > 2.0, "a 14-solar-mass template on it: SNR %.1f, χ² %.1f" % [m.snr, m.chi])

## A neutron-star pair as in GW170817, long template and all, with a glitch on it at Livingston.
func stars() -> void:
	var d := GwData.new(Observatory.julian_day(2017, 8, 17), 45664.43, "O2", ["H1", "L1", "V1"], 11)
	var g := {"det": "L1", "kind": "saturation", "t": -1.1, "amp": 2e-19, "tau": 0.004, "f": 60.0, "ring": 0.15}
	d.glitches.append(g)
	d.with_blips = false
	var w := GwWaveform.bns(1.475, 1.283, 300.0, 300.0)
	var sig := d.add_signal(w, EarthFrame.radec_vec(deg_to_rad(197.4503), deg_to_rad(-23.3815)), {"cosi": cos(deg_to_rad(152.0)), "mpc": 40.0, "psi": 0.4}, 24.0)
	var want := {"H1": 18.8, "L1": 26.4, "V1": 2.0}
	var got := {}
	var id := WorkerThreadPool.add_group_task(func(i: int):
		var k: String = ["H1", "L1", "V1", "gated"][i]
		var o := {"det": "L1" if k == "gated" else k, "t": -28.0, "span": 64.0, "noise": 128.0, "fs": 2048.0, "lo": 30.0, "hi": 900.0}
		if k == "gated": o.gates = [[-1.1, 0.1]]
		var p := GwSearch.prepare(d, o)
		got[k] = GwSearch.loudest(p, GwSearch.filter(p, w), -0.1, 0.1), 4)
	WorkerThreadPool.wait_for_group_task_completion(id)
	for k: String in want: print("    GW170817 %s: expected %.1f, found %.1f (published %.1f)" % [k, d.expected_snr(sig, k, 30.0), got[k].snr, want[k]])
	print("    L1 with the glitch gated: %.1f, χ² %.2f; ungated %.1f, χ² %.2f" % [got.gated.snr, got.gated.chi, got.L1.snr, got.L1.chi])
	near(got.gated.snr, d.expected_snr(sig, "L1", 30.0), 3.0, "L1 with the glitch cut out")
	near(got.H1.snr, d.expected_snr(sig, "H1", 30.0), 3.0, "H1's neutron-star binary")
	check(got.gated.chi < 3.0, "the gated trigger is consistent with its template")

class Stage extends RefCounted:
	func toast(_m: String, _ms := 0) -> void: pass

var _owners := []

func _run(s: int) -> GW150914Run:
	var e := CosmicEvents.new(Stage.new())
	_owners.append(e)
	var r := GW150914Run.new()
	e.run = r
	r.setup(e, "gw150914", s)
	r.begin()
	return r

func _pass(r: GW150914Run, t: float) -> void:
	var from := r.clock.t
	r.clock.t = t
	r.advance(from, t)
	r.tick(0.02)

func _do(r: GW150914Run, list: String) -> bool:
	var ok := true
	for a: String in list.split(";"): ok = r.act(a.get_slice(":", 0), a.substr(a.find(":") + 1) if a.contains(":") else "") and ok
	return ok

## The whole campaign through the player's own actions.
func campaign() -> void:
	var r := _run(3)
	check(r.hint().contains("Raw strain"), "the first hint: %s" % r.hint())
	_do(r, "band:35-350;white:1;tab:watch")
	_pass(r, 60.0)
	_do(r, "monitor:600")
	var loudest := {}
	for d: String in ["H1", "L1"]:
		loudest[d] = [0.0, 0.0]
		for q: Array in r.loud(d): if q[1] > loudest[d][1]: loudest[d] = q
	print("    loudest seconds H1 %s L1 %s" % [loudest.H1, loudest.L1])
	near(loudest.H1[0], -1.0, 1.5, "Hanford's loudest second is the event's")
	near(loudest.L1[0], -1.0, 1.5, "and Livingston's")
	# As a mouse does it: the second, then the blip in its trace, then closer.
	_do(r, "look:-0.5,4;centre:0.5")
	near(r.at, 0.0, 1e-6, "a click on a trace centres on that moment")
	near(r.span, 1.0, 1e-6, "and comes closer")
	_do(r, "span:0.4;tab:align;align:6,turned;nearest")
	check(_do(r, "keep"), "a delay is kept")
	_do(r, "tab:match;template:26,0.7;scan")
	check(r.measured.has("mc"), "the scan finds it")
	_pass(r, 1500.0)
	_do(r, "chance:1h")
	check(r.chance.get("n", 1) == 0 and r.chance.get("seconds", 0.0) > 3e7 and r.chance.total > 2000.0, "no slid pair in %s" % r.chance.get("seconds", 0.0))
	_do(r, "weigh")
	for row: Dictionary in r.results():
		check(r.measured.has(row.key), "measured %s" % row.key)
		if not r.measured.has(row.key): continue
		var m: Dictionary = r.measured[row.key]
		var off := EventRun.off_by(row, m)
		print("    %-34s %9.2f ± %6.2f  published %9.2f  %s" % [row.label, m.value, m.sigma, row.published, "%.1fσ" % off if not is_nan(off) else ""])
		if row.key != "far": check(off < 3.5, "%s within 3.5σ of the published value" % row.label)
	check(r.measured.snr.value > 18.0 and r.measured.snr.value < 30.0, "network SNR %.1f" % r.measured.snr.value)
	r.finish()

## The same seed again, and another; then a day unattended.
func repeat() -> void:
	var r: GW150914Run = null
	for s: int in [3, 4]:
		var q := _run(s)
		_do(q, "band:35-350;white:1")
		_pass(q, 60.0)
		_do(q, "look:0,0.4;template:30,0.8")
		if s == 3: r = q
		else:
			check(absf(q.match_.net - r.match_.net) > 1e-6, "another seed, other data")
			q.finish()
	var again := _run(3)
	_do(again, "band:35-350;white:1")
	_pass(again, 60.0)
	_do(again, "look:0,0.4;template:30,0.8")
	check(again.match_.net == r.match_.net, "the same seed, the same SNR to the last bit")
	again.finish()
	r.finish()
	# A whole day in one step, lock lost and brought back.
	var d := _run(5)
	_pass(d, 86400.0)
	var before := GwWatch.length(d.coincident())
	check(before > 900.0 and before < 86400.0, "unattended, the detectors stay dark after a lost lock: %.0f s" % before)
	check(d.watch.H1.state == "down" or d.watch.L1.state == "down", "and nobody brings them back")
	d.finish()

## The desk's instruments: the real signals on their dates, and test binaries near and far.
func desk() -> void:
	var day := Observatory.julian_day(2015, 9, 14)
	var req := {"det": "H1", "name": "", "jd": day + 35445.0 / 86400.0, "run": "O1", "dets": ["H1", "L1"], "len": 1.0, "add": false, "binary": {"m1": 36.0, "m2": 29.0, "mpc": 150.0},
		"dir": EarthFrame.radec_vec(1.95, -1.27), "target": "", "seed": 1, "stamp": ""}
	var out := GwInstruments.expose(req)
	check(out.text.contains("A pair merged at +0.4") and out.image.get_size() == Vector2i(256, 256), "GW150914 is there on its date: %s" % out.text)
	req.jd = day + 40000.0 / 86400.0
	check(GwInstruments.expose(req).text.contains("Nothing here"), "and nothing an hour later")
	req.add = true
	check(GwInstruments.expose(req).text.contains("The network hears it"), "a pair at 150 Mpc is heard")
	req.binary.mpc = 6000.0
	check(GwInstruments.expose(req).text.contains("Too faint"), "one at 6000 Mpc is not")
	for k: String in GwInstruments.ORDER: check(Telescopes.INSTRUMENTS.has(k) and ObservatorySites.SITES.has(GwInstruments.INSTRUMENTS[k].site), "%s is on the desk at its site" % k)

## The player's own path over many seeds: recovered numbers, their scatter and their own errors.
func campaigns() -> void:
	# Overlaid traces read 7.29 ms without any noise: this source's phases at the two sites miss a half turn by 0.29 rad.
	var truth := {"overlay": 7.29, "delay": 6.981, "mc": 30.47, "spin": 0.6805}
	var got := {}
	var scans := []
	for i in seeds:
		var r := _run(first + i)
		_do(r, "band:35-350;white:1")
		_pass(r, 60.0)
		_do(r, "look:0,0.4;align:6,turned;nearest;keep")
		var kept: Dictionary = r.measured.get("delay", {})
		_do(r, "template:26,0.7;scan")
		var n := 1
		while r.best.is_empty() and n < 5:
			_do(r, "scan")
			n += 1
		scans.append(n)
		_do(r, "weigh")
		if not kept.is_empty(): r.measured.overlay = kept
		for k: String in r.measured:
			if not got.has(k): got[k] = [[], []]
			got[k][0].append(r.measured[k].value)
			got[k][1].append(r.measured[k].sigma)
		r.finish()
	print("    scans needed %s" % [scans])
	check(got.has("mc") and got.mc[0].size() == seeds, "every seed settles: %d of %d" % [got.mc[0].size() if got.has("mc") else 0, seeds])
	for k: String in got:
		var m := stats(got[k][0])
		print("    %-8s %8.3f ± %.3f, own error %.3f, of %d" % [k, m[0], m[1], stats(got[k][1])[0], got[k][0].size()])
		if truth.has(k): near(m[0], truth[k], 3.0 * m[1] / sqrt(seeds) + 0.35 * stats(got[k][1])[0], "%s over seeds" % k)

## Each way of being careless fails in its own way.
func careless() -> void:
	var r := _run(3)
	_pass(r, 60.0)
	_do(r, "look:0,0.4;tab:align;align:7,turned")
	check(not _do(r, "keep"), "raw strain gives no delay (correlation %.2f)" % r.correlation(0.007))
	_do(r, "white:0;template:30,0.8")
	var raw: float = r.match_.net
	_do(r, "band:35-350;white:1;noise:4;template:30,0.8")
	var short: float = r.match_.floor
	_do(r, "template:30,0.8;scan")
	check(r.best.is_empty(), "noise measured on 4 s round the signal gives no result")
	_do(r, "noise:64;template:30,0.8")
	var good: float = r.match_.net
	_do(r, "band:150-350;template:30,0.8")
	var narrow: float = r.match_.net
	_do(r, "band:35-350;template:8,0.8")
	var wrong: float = r.match_.net
	print("    network SNR %.1f; unwhitened %.1f, noise from 4 s puts the floor at %.1f, 150–350 Hz %.1f, chirp mass 8 %.1f" % [good, raw, short, narrow, wrong])
	check(raw < 0.7 * good and short > 3.0 and narrow < 0.85 * good and wrong < 0.6 * good, "each mistake costs SNR")
	# The wrong moment.
	_do(r, "look:-200,0.4;template:30,0.8;scan")
	check(r.best.is_empty(), "a scan of plain noise keeps nothing")
	r.finish()
	# The last test at Livingston, over the event.
	var t := _run(3)
	_do(t, "truck;band:35-350;white:1")
	_pass(t, 60.0)
	check(not t.watch.L1.observing_at(0.0, 60.0) and t.coincident().size() == 1 and t.coincident()[0][1] <= -599.0, "the test takes Livingston out over the event")
	t.finish()

static func stats(v: Array) -> Array:
	var m := 0.0
	for x: float in v: m += x / v.size()
	var s := 0.0
	for x: float in v: s += (x - m) ** 2
	return [m, sqrt(s / maxf(v.size() - 1, 1))]
