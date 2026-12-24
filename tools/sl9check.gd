extends SceneTree

# Comet Shoemaker–Levy 9 and the space observatories (sim/events/sl9/, docs/physics/sl9.md):
#   Godot --headless --path . --script res://tools/sl9check.gd [-- part=model|plumes|rings|play] [seeds=<n>]
# The parts are independent, so the runner starts them side by side.
# Jupiter's geometry against the published impact table, the plume and scars against published
# sizes, WFPC2's counts against its handbook, the spacecraft's orbits against what each saw,
# the measurements against the truth over many frames, and a campaign played, lost and repeated.

const EXPOSURES := [["F893N", 30.0], ["F953N", 16.0], ["F555W", 0.3], ["F410M", 10.0], ["F336W", 18.0], ["F255W", 300.0]]

var verbose := OS.get_cmdline_user_args().has("verbose=1")
var checks := 0
var failures := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("SL9CHECK FAIL ", what)

func near(a: float, b: float, tol: float, what: String) -> void:
	check(absf(a - b) <= tol, "%s: %s against %s ± %s" % [what, snappedf(a, 0.001), b, tol])

static func stats(a: Array) -> Array:
	var m := 0.0
	for v: float in a: m += v / a.size()
	var s := 0.0
	for v: float in a: s += (v - m) * (v - m)
	return [m, sqrt(s / maxf(a.size() - 1, 1.0))]

func _initialize() -> void:
	JupiterDisc.prepare()
	var n := 5
	var part := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seeds="): n = int(a.substr(6))
		if a.begins_with("part="): part = a.substr(5)
	if part in ["", "model"]:
		table()
		geometry()
		plumes()
		scars()
		camera()
		orbits()
		flashes()
		strays()
	if part in ["", "plumes"]:
		measure_plumes(n)
		blank()
	if part in ["", "rings"]: measure_rings(n)
	if part in ["", "play"]:
		small_steps()
		careful()
		careless()
	print("SL9CHECK DONE checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)

func table() -> void:
	check(Sl9Data.order().size() == 23, "23 fragments, P and Q twice: %d" % Sl9Data.order().size())
	near(Sl9Data.frag("A").t, 0.0, 1e-6, "the clock starts at fragment A")
	near(Sl9Data.frag("W").t, 5.0 * 86400.0 + 11.0 * 3600.0 + 55.0 * 60.0 + 36.0, 1e-6, "W is 5 d 11 h 55 m 36 s after A")
	var late := []
	for k: String in Sl9Data.order():
		var f := Sl9Data.frag(k)
		if not f.lost and float(f.sigma) <= 60.0: late.append((float(f.t) - float(f.pred)) / 60.0)
	near(stats(late)[0], 7.0, 1.0, "the impacts came about 7 min after the predictions")

func geometry() -> void:
	# Chodas & Yeomans' degrees behind the limb, from this file's own ephemeris and pole.
	var off := []
	var worst := 0.0
	for k: String in Sl9Data.order():
		var f := Sl9Data.frag(k)
		if f.lost: continue
		var g := JupiterGeom.from_earth(f.t, 0.0455, 0.0, 0.0)
		var lat := deg_to_rad(float(f.lat))
		var lon := Sl9Scars.longitude(f, f.t)
		check(not g.seen(JupiterGeom.point(lat, lon, 1.0)), "%s falls out of the Earth's sight" % k)
		check(not g.sunlit(JupiterGeom.point(lat, lon, 1.0)), "%s falls in the night" % k)
		var behind := rad_to_deg(acos(JupiterGeom.point(lat, lon).normalized().dot(g.o))) - 90.0
		off.append(behind - float(f.behind))
		worst = maxf(worst, absf(behind - float(f.behind)))
	check(worst < 0.8, "degrees behind the limb are the published ones: worst %.2f" % worst)
	near(stats(off)[0], 0.0, 0.4, "and not shifted")
	var a := JupiterGeom.at(Sl9Data.tdb_of_clock(0.0))
	near(float(a.lt) * 1440.0, 42.7, 0.2, "light took 42.7 min")
	near(2.0 * Sl9Data.RE / (float(a.au) * JupiterGeom.AU_KM) / Imager.AS, 38.4, 0.15, "the disc was 38.4 arcseconds wide")
	# Pixels to the clouds and back.
	var g := JupiterGeom.from_earth(30000.0, 0.0455, 128.0, 128.0)
	var h := g.hit(200.0, -90.0)
	var ll := JupiterGeom.lat_lon(h)
	check(g.px_of(JupiterGeom.point(ll[0], ll[1])).distance_to(Vector2(200.0, -90.0)) < 1e-2, "a pixel's latitude and longitude lead back to it")
	# A site turns out of the night with the planet, to the sunlit side.
	var w := Sl9Data.frag("G")
	var later := JupiterGeom.from_earth(float(w.t) + 6500.0, 0.0455, 0.0, 0.0)
	var p := JupiterGeom.point(deg_to_rad(float(w.lat)), Sl9Scars.longitude(w, w.t))
	check(later.seen(p) and later.sunlit(p), "G's site has turned into view an hour and three quarters later")
	# Galileo saw them all directly.
	for k: String in ["G", "K", "W"]:
		var f := Sl9Data.frag(k)
		var tdb := Sl9Data.tdb_of_clock(f.t)
		var ge := JupiterGeom.from_earth(f.t, 0.0455, 0.0, 0.0)
		var t := (tdb - EarthFrame.J2000) / 36525.0
		var jup := DVec3.from_array(Presets.elements_state(4.0 * PI * PI, Presets.SOLAR_ELEMENTS.Jupiter, t).pos)
		var to := ge.to_body(EarthFrame.from_scene(SpaceVantage.galileo(tdb).sub(jup)).normalized())
		check(JupiterGeom.clear(JupiterGeom.point(deg_to_rad(float(f.lat)), Sl9Scars.longitude(f, f.t), 1.0), to), "Galileo looks straight at %s's impact" % k)

func plumes() -> void:
	near(Sl9Plume.speed(3000.0), 11.81, 0.02, "3,000 km needs 11.8 km/s (Harrington & Deming)")
	near(Sl9Plume.speed(3000.0) / Sl9Data.G_JUP, 508.0, 2.0, "and tops out at 508 s")
	near(Sl9Plume.top(3000.0, 1015.0), 0.0, 60.0, "back down at 1,015 s")
	var g: Dictionary = Sl9Plume.glow(Sl9Data.frag("G"), 60.0)
	check(float(g.temp) > 900.0 and float(g.temp) < 1400.0, "the fireball cools to about 1,000 K in a minute: %.0f" % g.temp)
	near(float(g.d), 160.0, 12.0, "and is about 160 km across (Carlson et al. 1997)")
	check(Sl9Plume.glow(Sl9Data.frag("J"), 5.0).is_empty(), "J was lost: no flash")

func scars() -> void:
	var f := Sl9Data.frag("G")
	var t: float = float(f.t) + 6500.0
	var s := Sl9Scars.at(t)
	var o := -1
	for i in s.n:
		if absf(s.pack[i * Sl9Scars.STRIDE + 2] - 6500.0) < 1.0: o = i * Sl9Scars.STRIDE
	check(o >= 0, "G's scar is there")
	check(s.site_tau(o, 0.0, 0.0) > 3.0 and s.site_tau(o, 0.0, 0.0) < 3.4, "G's core is 3.2 deep at 890 nm")
	near(Sl9Scars.ring_radius("G", 6343.0), 3735.0, 40.0, "G's ring is 7,500 km across at 1 h 46 min")
	near(Sl9Data.RING2_R0 + Sl9Data.RING2_V * 6343.0, 1750.0, 40.0, "with the slower one at 1,750 km")
	var a := deg_to_rad(Sl9Scars.AXIS)
	check(s.site_tau(o, 8500.0 * sin(a), 8500.0 * cos(a)) > 0.6 and s.site_tau(o, -8500.0 * sin(a), -8500.0 * cos(a)) < 0.01, "the crescent lies to the south-east only")
	check(s.site_tau(o, 14000.0 * sin(a), 14000.0 * cos(a)) < 0.01, "and ends by 13,000 km")
	var mean := 0.0
	for k: String in Sl9Data.RING_SITES: mean += float(Sl9Data.RING_SITES[k]) / Sl9Data.RING_SITES.size()
	near(mean, 0.0, 1.0, "the rings' own offsets leave the published starting radius")
	near(Sl9Scars.fade(38.0) * 3.2, 2.1, 0.15, "3.2 thins to 2.1 by late August")
	near(Sl9Scars.fade(690.0) * 3.2, 0.3, 0.05, "and to 0.3 by June 1996")
	# Two months on, a belt all the way round.
	var late := Sl9Scars.at(66.0 * 86400.0)
	var lo := INF
	for i in 72: lo = minf(lo, late.tau(deg_to_rad(-44.0), i * TAU / 72.0))
	check(lo > 0.1, "by 20 September the debris goes right round: thinnest %.2f" % lo)
	check(Sl9Scars.at(-100.0).tau(deg_to_rad(-44.0), 1.0) == 0.0, "nothing before the first impact")

func camera() -> void:
	var pc: Dictionary = Telescopes.INSTRUMENTS.wfpc2_pc
	for k: String in ["F336W", "F555W", "F953N"]:
		var r := Telescopes.with_filter(pc, k)
		near(Telescopes.zero_point(r) - 2.5 * U.log10(7.12), {"F336W": 19.429, "F555W": 22.545, "F953N": 16.076}[k], 0.002, "WFPC2 %s's zero point" % k)
	check(Telescopes.with_filter(pc, "nonsense").filter == "F555W" and not Telescopes.with_filter(Telescopes.INSTRUMENTS.fors2, "F555W").has("filter"), "an unknown filter falls back; a row without a wheel is untouched")
	near(BodyColour.offset("Jupiter", Telescopes.INSTRUMENTS.fors2), 0.0, 0.0, "no colour term without a filter")
	near(Imager.psf_for(Telescopes.with_filter(pc, "F555W"), 0.0, 1.0).fwhm / Imager.AS, 0.0475, 0.004, "diffraction-limited in green")
	# The published exposures (WFPC2's own log of the week) must neither starve nor saturate.
	var t: float = float(Sl9Data.frag("G").t) + 6500.0
	for x: Array in EXPOSURES:
		var f := Sl9Camera.take(t, "G", "wfpc2_pc", x[0], x[1], 7)
		var e: PackedFloat32Array = f.e
		var mid := e[128 * 256 + 128 + 40]
		check(mid > 1500.0 and float(f.saturated) < 0.02 * e.size(), "%s for %s s: %d e⁻ beside the site, %d px full" % [x[0], x[1], int(mid), f.saturated])
	# Dark in the continuum, bright in methane.
	for x: Array in [["F555W", 0.3, -1.0], ["F336W", 18.0, -1.0], ["F893N", 30.0, 1.0]]:
		var f := Sl9Camera.take(t, "G", "wfpc2_pc", x[0], x[1], 9)
		var g: JupiterGeom = Sl9Measure.register(f).geom
		var s := Sl9Data.frag("G")
		var at := Sl9Measure.offset_px(g, deg_to_rad(float(s.lat)), Sl9Scars.longitude(s, t), 0.0, 0.0)
		var by := Sl9Measure.offset_px(g, deg_to_rad(float(s.lat)), Sl9Scars.longitude(s, t), -5200.0, 0.0)
		check((Sl9Measure._px(f, at.x, at.y) - Sl9Measure._px(f, by.x, by.y)) * float(x[2]) > 0.0, "%s shows the core %s" % [x[0], "bright" if x[2] > 0.0 else "dark"])

func orbits() -> void:
	near(SpaceVantage.period("hubble") / 60.0, 96.3, 0.2, "Hubble goes round in 96 min")
	var a := JupiterGeom.at(Sl9Data.tdb_of_clock(0.0))
	var d := (a.o as DVec3).scaled(-1.0)
	var t0 := Sl9Data.epoch_jd()
	var w := SpaceVantage.windows("hubble", d, t0, t0 + 1.0)
	var len := []
	for i in range(1, w.size() - 1): len.append((float(w[i][1]) - float(w[i][0])) * 1440.0)
	check(stats(len)[0] > 45.0 and stats(len)[0] < 60.0, "Hubble can hold Jupiter for some 50 minutes of each orbit: %.1f min" % stats(len)[0])
	# Every published frame time of the week falls while Jupiter was up and outside the Anomaly.
	for x: Array in [["A", [156.0, 1356.0]], ["E", [456.0, 2420.0]], ["G", [-197.0, 1843.0, 5443.0, 7663.0]], ["W", [-660.0, 1800.0]]]:
		for s: float in x[1]:
			var jd := t0 + (float(Sl9Data.frag(x[0]).t) + s) / 86400.0
			check(SpaceVantage.reach("hubble", Telescopes.INSTRUMENTS.wfpc2_pc, jd, d, 99.0).ok and not SpaceVantage.in_saa("hubble", jd), "Hubble could take %s %+d s" % [x[0], int(s)])
	var o := SpaceVantage.orbit("hubble", t0 + 0.3)
	var o2 := SpaceVantage.orbit("hubble", t0 + 0.3 + 1.0 / 86400.0)
	near(((o2[0] as DVec3).sub(o[0])).length(), (o[1] as DVec3).length(), 2.0, "its velocity is its place's rate")
	# Fermi: two minutes from the Anomaly when the neutron stars met.
	var gw := Observatory.julian_day(2017, 8, 17) + (12.0 * 3600.0 + 41.0 * 60.0 + 6.5) / 86400.0
	var p := SpaceVantage.saa_passages("fermi", gw, gw + 0.05)
	near((float(p[0][0]) - gw) * 86400.0, 120.0, 25.0, "Fermi enters the Anomaly 2 min after GW170817's gamma rays")
	var ngc := EarthFrame.radec_vec(deg_to_rad(197.4503), deg_to_rad(-23.3815))
	check(SpaceVantage.clearance(SpaceVantage.orbit("fermi", gw)[0], ngc) > 0.0, "with NGC 4993 above its limb")
	# Galileo, 22 July 1994: 238 million km from Jupiter, 621 from the Earth.
	var tdb := EarthFrame.tdb_of_tt(EarthFrame.tt_of_civil(Observatory.julian_day(1994, 7, 22) + 0.34))
	var t := (tdb - EarthFrame.J2000) / 36525.0
	var jup := DVec3.from_array(Presets.elements_state(4.0 * PI * PI, Presets.SOLAR_ELEMENTS.Jupiter, t).pos)
	var ear := DVec3.from_array(Presets.elements_state(4.0 * PI * PI, Presets.SOLAR_ELEMENTS.EMB, t).pos)
	var g := SpaceVantage.galileo(tdb)
	near(g.sub(jup).length() * 149.5979, 238.0, 1.5, "Galileo to Jupiter, million km")
	near(g.sub(ear).length() * 149.5979, 621.0, 3.0, "Galileo to the Earth, million km")
	var ph := rad_to_deg(acos(g.sub(jup).normalized().dot(jup.scaled(-1.0).normalized())))
	near(ph, 51.0, 1.5, "Galileo's phase angle")

## Plume heights against the ballistic truth, then the speed and impact time fitted to them.
func measure_plumes(n: int) -> void:
	var dh := []; var pull := []; var dv := []; var dt := []; var pv := []; var pt := []
	for key: String in ["A", "E", "G", "W"]:
		var f := Sl9Data.frag(key)
		for s in n:
			var pts := []
			for q: Array in [[310.0, "F953N", 16.0], [430.0, "F555W", 0.3], [560.0, "F410M", 10.0], [680.0, "F953N", 16.0]]:
				var fr := Sl9Camera.take(float(f.t) + float(q[0]), key, "wfpc2_pc", q[1], q[2], hash([key, s, q[0]]))
				var p := Sl9Measure.plume(fr, Sl9Measure.register(fr).geom)
				if p.is_empty(): continue
				dh.append(float(p.km) - Sl9Plume.top(f.top, float(fr.t) - float(f.t)))
				pull.append(dh[-1] / float(p.sigma))
				pts.append(p)
			check(pts.size() == 4, "%s's plume is found in all four frames" % key)
			var b := Sl9Measure.ballistic(pts, float(f.pred) + 420.0)
			if b.is_empty(): continue
			dv.append(float(b.v) - Sl9Plume.speed(f.top)); dt.append(float(b.t0) - float(f.t))
			pv.append(dv[-1] / float(b.v_sigma)); pt.append(dt[-1] / float(b.t0_sigma))
	print("SL9CHECK plume height off by %.0f ± %.0f km (pull %.2f ± %.2f), speed by %.3f ± %.3f km/s (%.2f ± %.2f), impact time by %.1f ± %.1f s (%.2f ± %.2f), %d plumes" % (
		stats(dh) + stats(pull) + stats(dv) + stats(pv) + stats(dt) + stats(pt) + [dv.size()]))
	near(stats(dh)[0], 0.0, 80.0, "plume heights are unbiased, km")
	near(stats(dv)[0], 0.0, 0.1, "launch speeds are unbiased, km/s")
	near(stats(dt)[0], 0.0, 15.0, "impact times are unbiased, s")

## One false reading among five does not spoil a plume's curve, and the fireball's site is not behind the planet.
func strays() -> void:
	var v := Sl9Plume.speed(3000.0)
	var pts := []
	for t: float in [310.0, 430.0, 560.0, 680.0, 800.0]: pts.append({"t": t, "km": v * t - 0.5 * Sl9Data.G_JUP * t * t, "sigma": 60.0})
	pts[3].km = 250.0
	var b := Sl9Measure.ballistic(pts, 20.0)
	near(b.top, 3000.0, 1.0, "a stray height is left out, km")
	check(int(b.get("dropped", -1)) == 3, "and is the one dropped")
	for k: String in ["A", "G", "W"]:
		var la := deg_to_rad(float(Sl9Data.frag(k).lat))
		var p := Vector3(cos(la), sin(la), 0.0) * (1.0 / sqrt(pow(cos(la), 2.0) + pow(sin(la) / Sl9Data.FLAT_Q, 2.0)))
		check(not Sl9View._hidden(p, p * 1.5), "%s is in sight from straight above it" % k)
		check(Sl9View._hidden(p, -p * 1.5), "and not from the other side")

## A limb with nothing above it reads as nothing, whatever struck the chip.
func blank() -> void:
	var false_n := []
	for q: Array in [["A", -800.0, "F893N", 30.0], ["E", -800.0, "F953N", 16.0], ["E", 1500.0, "F953N", 16.0], ["G", -300.0, "F410M", 10.0]]:
		for s in 6:
			var fr := Sl9Camera.take(float(Sl9Data.frag(q[0]).t) + float(q[1]), q[0], "wfpc2_pc", q[2], q[3], hash([s, q[0], q[1], q[2]]))
			var p := Sl9Measure.plume(fr, Sl9Measure.register(fr).geom)
			if not p.is_empty(): false_n.append("%s %d %s: %d km" % [q[0], q[1], q[2], p.km])
	check(false_n.is_empty(), "no plume where there is none: %s" % [false_n])

## Ring radii against the model's, then the speed fitted to them.
func measure_rings(n: int) -> void:
	var dr := []; var dv := []; var pv := []; var dlat := []; var dlon := []
	for key: String in Sl9Data.RING_SITES:
		var f := Sl9Data.frag(key)
		for s in maxi(n - 1, 2):
			var pts := []
			for q: Array in [[4200.0, "F555W", 0.3], [5100.0, "F410M", 10.0], [6000.0, "F555W", 0.3], [6900.0, "F336W", 18.0], [7800.0, "F555W", 0.3]]:
				var fr := Sl9Camera.take(float(f.t) + float(q[0]), key, "wfpc2_pc", q[1], q[2], hash([key, s, q[0]]))
				var g: JupiterGeom = Sl9Measure.register(fr).geom
				var c := Sl9Measure.core(fr, g)
				if c.is_empty(): continue
				var r := Sl9Measure.ring(fr, Sl9Measure.profile(fr, g, c))
				if r.is_empty(): continue
				dlat.append(float(c.lat) - float(f.lat))
				dlon.append(wrapf(float(c.lon_w) - float(f.lon_w), -180.0, 180.0))
				dr.append(float(r.km) - Sl9Scars.ring_radius(key, float(fr.t) - float(f.t)))
				pts.append({"key": key, "age": float(fr.t) - float(f.t), "km": r.km, "sigma": r.sigma})
			var b := Sl9Measure.ring_fit(pts)
			check(not b.is_empty() and int(b.n) >= 3, "%s's ring is found in most frames" % key)
			if b.is_empty(): continue
			dv.append(float(b.v) - 454.0)
			if verbose: print("  ", key, " ", s, " v ", b.v, " ", pts.map(func(q): return "%d:%+d" % [q.age, q.km - Sl9Scars.ring_radius(key, q.age)]))
			pv.append(dv[-1] / float(b.sigma))
	print("SL9CHECK ring radius off by %.0f ± %.0f km, speed by %.1f ± %.1f m/s (pull %.2f ± %.2f), %d rings; core's latitude by %.2f ± %.2f°, longitude by %.2f ± %.2f°" % (
		stats(dr) + stats(dv) + stats(pv) + [dv.size()] + stats(dlat) + stats(dlon)))
	near(stats(dv)[0], 0.0, 12.0, "ring speeds are unbiased, m/s")
	near(stats(dlat)[0], 0.0, 0.3, "sites' latitudes")
	near(stats(dlon)[0], 0.0, 0.5, "sites' longitudes")

## Galileo's photometer: the first light's temperature and size from two channels.
func flashes() -> void:
	near(Sl9Galileo.colour_temperature(Sl9Galileo.glow_flux(7000.0, 9.0, 2.4e8, Sl9Galileo.BANDS[0]), Sl9Galileo.glow_flux(7000.0, 9.0, 2.4e8, Sl9Galileo.BANDS[1])), 7000.0, 1.0, "two channels give a glowing body's temperature")
	var f := Sl9Data.frag("G")
	var temp := []; var size := []; var on := []
	for s in 24:
		var q := Sl9Galileo.read_flash(Sl9Galileo.photometry(float(f.t) - 20.0, float(f.t) + 40.0, s))
		check(not q.is_empty(), "the flash is found")
		if q.is_empty(): continue
		temp.append(q.temp); size.append(q.size); on.append(float(q.onset) - float(f.t))
	# What the samples round the peak really held: the mean over that quarter of a second or so.
	var truth := Sl9Plume.glow(f, 0.4)
	print("SL9CHECK G's flash %.0f ± %.0f K, %.1f ± %.1f km, begins %.1f ± %.1f s from the impact; the model at 0.4 s has %.0f K and %.1f km" % (stats(temp) + stats(size) + stats(on) + [truth.temp, truth.d]))
	near(stats(temp)[0], truth.temp, 350.0, "the temperature read is the fireball's, K")
	near(stats(size)[0], truth.d, 0.8, "and so is the size, km")
	near(stats(on)[0], 0.0, 2.0, "it begins with the impact, s")
	# The camera's N flash is the published 4 % of Jupiter's light, and K brighter; both begin with the impact.
	var peak := {}
	for k: String in ["N", "K"]:
		var h := Sl9Data.frag(k)
		var c := Sl9Galileo.light_curve(Sl9Galileo.pictures(float(h.t) - 25.0, float(h.t) + 30.0, "889", 0.05, 5))
		near(Sl9Galileo.onset(c), h.t, 1.5, "%s's flash in the camera begins with the impact, s" % k)
		peak[k] = 0.0
		for x: float in c.share: peak[k] = maxf(peak[k], 100.0 * x)
	near(peak.N, 4.0, 0.6, "N's flash, % of Jupiter at 889 nm")
	check(peak.K > 1.7 * peak.N and peak.K < 3.2 * peak.N, "K's is about twice that: %.1f %%" % peak.K)
	check(Sl9Galileo.read_flash(Sl9Galileo.photometry(float(f.t) - 400.0, float(f.t) - 300.0, 1)).is_empty(), "and nothing is found in Jupiter's own light")
	near(Sl9Galileo.link_days("camera", 60.0, false) * 8.0 * 3600.0 * 10.0, 64.0 * 64.0 * 8.0 * 60.0 / (7.0 / 3.0), 1.0, "a minute of the camera is its pixels at ten bits a second")
	var tape := Sl9Tape.new()
	check(tape.add(0.0, "phot", "G", 3600.0, 4000.0) != "", "a window cannot be set an hour ahead")
	check(tape.add(0.0, "camera", "G", 30000.0, 30240.0) == "" and tape.add(0.0, "phot", "H", 30100.0, 30300.0) != "", "nor two at once")
	check(tape.add(0.0, "camera", "K", 60000.0, 60240.0) != "", "and the tape fills")
	var a := Sl9Galileo.photometry(100.0, 110.0, 5)
	var b := Sl9Galileo.photometry(100.0, 110.0, 5, Sl9Galileo.COARSE.phot)
	check(b.uv.size() > 0 and a.uv.has(b.uv[0]), "a quick look is part of the full record")

# A CAMPAIGN, with no stage

func fly(run_seed: int) -> Sl9Run:
	var ev := CosmicEvents.new(null)
	owners.append(ev)
	var run := Sl9Run.new()
	run.setup(ev, "sl9", run_seed)
	run.begin()
	return run

func go(run: Sl9Run, to: float) -> void:
	var from := run.clock.t
	run.clock.t = to
	run.advance(from, to)
	run.settle()

var owners := []

## A visit watched at 60 times real speed gives every frame that a jump over it does.
func small_steps() -> void:
	var got := []
	for slow in [false, true]:
		var run := fly(4)
		run.act("suggest", "")
		go(run, -1300.0)
		if slow:
			while run.clock.t < 2700.0:
				var from := run.clock.t
				run.clock.t += 2.0
				run.advance(from, run.clock.t)
		else: go(run, 2700.0)
		got.append(run.frames.map(func(f): return [f.t, f.filter, f.seed]))
		run.finish()
	check(got[0].size() > 15 and got[0] == got[1], "frames taken in a jump %d, in small steps %d" % [got[0].size(), got[1].size()])

func careful() -> void:
	var runs := []
	for s: int in [1, 1, 2]:
		var run := fly(s)
		check(run.act("suggest", ""), "a week can be suggested")
		check(run.plan.booked().size() >= 8 and run.plan.booked().size() <= Sl9Plan.BUDGET, "within the visits given: %d" % run.plan.booked().size())
		check(run.act("record", "phot,H,0,12") and run.act("set", ""), "Galileo's window is set")
		go(run, 3.0 * 86400.0)
		check(absf(run.late()[0] / 60.0 - 7.0) < 2.5, "the first impacts show how late the rest will be: %.1f min" % (run.late()[0] / 60.0))
		run.act("site", "G")
		check(run.act("list", "plume,3") and run.act("plume", "all"), "G's plume frames are read")
		run.act("list", "ring,2")
		run.act("core", "")
		var c: Dictionary = run.cores.G.values()[0]
		# The ring where its own dip is, picked out on the profile near the place expected of it.
		run.act("ring", "")
		if s == 1: run.act("ring", "all")
		else:
			for i in [6, 10, 14]:
				run.act("list", "ring,%d" % i)
				run.act("ring", "")
		check(c.has("prof"), "the core comes with its profile")
		run.act("full", "%f,%f" % [float(Sl9Data.frag("H").t) - float(Sl9Data.frag("H").pred) - 25.0, float(Sl9Data.frag("H").t) - float(Sl9Data.frag("H").pred) + 35.0])
		go(run, 20.0 * 86400.0)
		run.act("flash", "")
		for r: Dictionary in run.results():
			var m: Dictionary = run.measured.get(r.key, {})
			check(not m.is_empty(), "%s was measured" % r.key)
			if not m.is_empty() and not is_nan(float(r.published)): check(EventRun.off_by(r, m) < 3.5, "%s: %s ± %s against %s" % [r.key, m.value, m.sigma, r.published])
		runs.append(run)
	var same := true
	var other := false
	for k: String in runs[0].measured:
		same = same and runs[0].measured[k].value == runs[1].measured[k].value
		other = other or runs[0].measured[k].value != runs[2].measured[k].value
	check(same, "the same seed gives the same week")
	check(other, "and another seed another")
	for run: Sl9Run in runs: run.finish()

## What a poor plan costs: nothing booked, the Anomaly, a window in the wrong place, a full well.
func careless() -> void:
	var run := fly(3)
	# Galileo's window ends before the late fragment arrives.
	run.act("record", "phot,H,-10,8")
	run.act("set", "")
	# A visit after the predictions alone, to a fragment that comes an hour after it ends.
	var v := {}
	for q: Dictionary in run.plan.visits:
		if not q.saa.is_empty() and float(q.from) > 0.0 and v.is_empty(): v = q
	run.act("site", "A")
	run.act("filter", "F555W")
	run.act("texp", "30")
	run.act("programme", "own")
	check(run.book(int(v.n)), "any visit can be booked")
	go(run, 4.0 * 86400.0)
	run.act("list", "all,0")
	check(int(run.shown().saturated) > 5000, "30 s in green fills the pixels: %d" % int(run.shown().saturated))
	check(run.frames.any(func(f): return f.radiation > 1.0), "part of the visit is lost to the Anomaly")
	run.act("plume", "all")
	check(not run.measured.has("top"), "no plume without a frame of one")
	go(run, 6.0 * 86400.0)
	run.win_n = 1
	run.read_flash()
	check(run.reading.is_empty(), "and no flash in a window that closed too soon")
	check(run.measured.is_empty(), "a careless week measures nothing")
	run.finish()
