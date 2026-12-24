extends SceneTree

# Solar eclipses (sim/observatory/solar_eclipse.gd, docs/physics/eclipses.md):
#   Godot --headless --path . --script res://tools/eclipsecheck.gd [-- verbose=1]
# Dates, durations and places against NASA's catalogue, contacts against the 1919 paper, the light the Moon leaves
# and the sky it darkens, the Moon's edge, and the places the finder offers.

var checks := 0
var failures := 0
var verbose := OS.get_cmdline_user_args().has("verbose=1")

# NASA, Five Millennium Catalog of Solar Eclipses (Espenak & Meeus; eclipse.gsfc.nasa.gov/SEcat5):
# date, TD of greatest eclipse, type, gamma, magnitude, latitude and longitude, the Sun's altitude, path width (km), duration (s).
const CATALOGUE := [
	["1919-05-29", "13:08:55", "T", -0.2955, 1.0719, 4, -17, 73, 244, 411],
	["1922-09-21", "04:40:31", "T", -0.2130, 1.0678, -11, 105, 78, 226, 359],
	["2001-06-21", "12:04:46", "T", -0.5701, 1.0495, -11, 3, 55, 200, 297],
	["2002-12-04", "07:32:16", "T", -0.3020, 1.0244, -39, 60, 72, 87, 124],
	["2003-11-23", "22:50:22", "T", -0.9638, 1.0379, -73, 88, 15, 495, 117],
	["2005-04-08", "20:36:51", "H", -0.3473, 1.0074, -11, -119, 70, 27, 42],
	["2006-03-29", "10:12:23", "T", 0.3843, 1.0515, 23, 17, 67, 184, 247],
	["2008-08-01", "10:22:12", "T", 0.8307, 1.0394, 66, 72, 34, 237, 147],
	["2009-07-22", "02:36:25", "T", 0.0698, 1.0799, 24, 144, 86, 258, 399],
	["2010-07-11", "19:34:38", "T", -0.6788, 1.0580, -20, -122, 47, 259, 320],
	["2012-11-13", "22:12:55", "T", -0.3719, 1.0500, -40, -161, 68, 179, 242],
	["2013-11-03", "12:47:36", "H", 0.3272, 1.0159, 3, -12, 71, 58, 100],
	["2015-03-20", "09:46:47", "T", 0.9454, 1.0445, 64, -7, 18, 463, 167],
	["2016-03-09", "01:58:19", "T", 0.2609, 1.0450, 10, 149, 75, 155, 249],
	["2017-08-21", "18:26:40", "T", 0.4367, 1.0306, 37, -88, 64, 115, 160],
	["2019-07-02", "19:24:07", "T", -0.6466, 1.0459, -17, -109, 50, 201, 273],
	["2020-12-14", "16:14:39", "T", -0.2939, 1.0254, -40, -68, 73, 90, 130],
	["2021-12-04", "07:34:38", "T", -0.9526, 1.0367, -77, -46, 17, 419, 114],
	["2023-04-20", "04:17:56", "H", -0.3952, 1.0132, -10, 126, 67, 49, 76],
	["2024-04-08", "18:18:29", "T", 0.3431, 1.0566, 25, -104, 70, 198, 268],
	["2026-08-12", "17:47:06", "T", 0.8977, 1.0386, 65, -25, 26, 294, 138],
	["2027-08-02", "10:07:50", "T", 0.1421, 1.0790, 26, 33, 82, 258, 383],
	["2028-07-22", "02:56:40", "T", -0.6056, 1.0560, -16, 127, 53, 230, 310],
	["2030-11-25", "06:51:37", "T", -0.3867, 1.0468, -44, 71, 67, 169, 224],
	["2031-11-14", "21:07:31", "H", 0.3078, 1.0106, -1, -138, 72, 38, 68],
	["2033-03-30", "18:02:36", "T", 0.9778, 1.0462, 71, -156, 11, 781, 157],
	["2034-03-20", "10:18:45", "T", 0.2894, 1.0458, 16, 22, 73, 159, 249],
	["2035-09-02", "01:56:46", "T", 0.3727, 1.0320, 29, 158, 68, 116, 174],
]

func check(ok: bool, what: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	printerr("ECLIPSECHECK FAIL " + what)

func near(a: float, b: float, tol: float, what: String) -> void:
	check(absf(a - b) <= tol, "%s: %s against %s ± %s" % [what, snappedf(a, 0.00001), b, tol])

func say(what: String) -> void:
	if verbose: print("    " + what)

func _initialize() -> void:
	catalogue()
	contacts()
	finder()
	cover()
	sky()
	limb()
	print("ECLIPSECHECK DONE checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)

static func jd(date: String, time: String) -> float:
	var d := date.split("-")
	var c := time.split(":")
	return Observatory.julian_day(int(d[0]), int(d[1]), int(d[2])) + (int(c[0]) * 3600.0 + int(c[1]) * 60.0 + float(c[2])) / 86400.0

func catalogue() -> void:
	var worst := {"t": 0.0, "g": 0.0, "m": 0.0, "d": 0.0, "p": 0.0}
	var sq := 0.0
	for r: Array in CATALOGUE:
		var want := jd(r[0], r[1])
		var e := SolarEclipse.at_new_moon(want)
		var c := e.centre(e.tt)
		check(not c.is_empty(), "%s: the axis meets the ground" % r[0])
		if c.is_empty(): continue
		var l := e.local(c.lat, c.lon)
		var dt := (e.tt - want) * 86400.0
		var dur := (float(l.c3) - float(l.c2)) * 86400.0
		var kind: String = {"T": "total", "H": "hybrid", "A": "annular"}[r[2]]
		check(e.kind == kind, "%s is %s, catalogued %s" % [r[0], e.kind, kind])
		sq += dt * dt
		worst.t = maxf(worst.t, absf(dt))
		worst.g = maxf(worst.g, absf(e.gamma - float(r[3])))
		worst.m = maxf(worst.m, absf(float(l.mag) - float(r[4])))
		worst.d = maxf(worst.d, absf(dur - float(r[9])))
		var off := maxf(absf(float(c.lat) - float(r[5])), absf(wrapf(float(c.lon) - float(r[6]), -180.0, 180.0)) * cos(deg_to_rad(c.lat)))
		worst.p = maxf(worst.p, off)
		say("%s %s %+.1f s, gamma %+.4f (%+.4f), %.1f° %.1f°, alt %.0f° (%d°), %.4f (%.4f), %.1f s (%d s)" % [
			r[0], e.kind, dt, e.gamma, r[3], c.lat, c.lon, c.alt, r[7], l.mag, r[4], dur, r[9]])
	print("    against NASA: rms %.1f s; worst %s" % [sqrt(sq / CATALOGUE.size()), worst])
	# The catalogue's own Moon and Sun are an older theory's, and it prints whole degrees.
	check(sqrt(sq / CATALOGUE.size()) < 10.0 and worst.t < 20.0, "greatest eclipse to a few seconds")
	check(worst.d < 1.0, "the longest totality to a second: %.2f" % worst.d)
	check(worst.g < 0.0012 and worst.m < 0.0008, "gamma and magnitude: %.5f, %.5f" % [worst.g, worst.m])
	check(worst.p < 1.0, "the place of greatest eclipse to the degree printed: %.2f" % worst.p)

## Dyson, Eddington & Davidson 1920: totality from 14:13:05 to 14:18:07 on Príncipe (calculated then), and from 11:58:18
## for 5 m 13 s at Sobral (by the chronometer).
func contacts() -> void:
	for r: Array in [["principe", 14 * 3600 + 13 * 60 + 5, 302.0], ["sobral", 11 * 3600 + 58 * 60 + 18, 313.0]]:
		var p: Dictionary = ObservatorySites.SITES[r[0]]
		var l := SolarEclipse.at_new_moon(jd("1919-05-29", "12:00:00")).local(p.lat, p.lon, p.h)
		near(fposmod(EarthFrame.civil_of_tt(l.c2) + 0.5, 1.0) * 86400.0, r[1], 15.0, "%s 1919, totality begins" % r[0])
		near((float(l.c3) - float(l.c2)) * 86400.0, r[2], 2.5, "%s 1919, its length" % r[0])

## Every place the finder offers is in the shadow on its date, with the Sun up; and the search goes on from each to the next.
func finder() -> void:
	for key: String in EclipseGuide.PLACES:
		var r: Array = EclipseGuide.PLACES[key]
		var at := [r[2], r[3], r[4]] if r[2] is float else [ObservatorySites.SITES[r[2]].lat, ObservatorySites.SITES[r[2]].lon, ObservatorySites.SITES[r[2]].h]
		var e := SolarEclipse.at_new_moon(jd(r[0], "12:00:00"))
		var l := e.local(at[0], at[1], at[2])
		check(l.kind == "total" and l.alt > 0.0 and String(r[1]).begins_with(String(r[0]).left(4)), "%s is total: %s at %.0f°" % [r[1], l.kind, l.alt])
		say("%s: %.0f s, Sun at %.0f°" % [r[1], (float(l.c3) - float(l.c2)) * 86400.0, l.alt])
	# The seven eclipses of any kind from 2026 to 2028, NASA's list.
	var got := []
	var t := jd("2026-01-01", "00:00:00")
	for i in 7:
		var e := SolarEclipse.find(t, 1)
		got.append("%s %s" % [TimeScales.stamp(EarthFrame.civil_of_tt(e.tt)).left(10), e.kind])
		t = e.tt + 1.0
	check(got == ["2026-02-17 annular", "2026-08-12 total", "2027-02-06 annular", "2027-08-02 total", "2028-01-26 annular", "2028-07-22 total", "2029-01-14 partial"], "seven in a row: %s" % [got])
	check(TimeScales.stamp(EarthFrame.civil_of_tt(SolarEclipse.find(t - 20.0, -1).tt)).left(10) == "2028-07-22", "and back again")
	# Hours away, on either side: the mean new moon the search starts from may lie on the other side of the clock.
	for r: Array in CATALOGUE:
		var want := jd(r[0], r[1])
		for dir: int in [1, -1]:
			var e := SolarEclipse.find(want - dir * 0.3, dir)
			check(absf(e.tt - want) < 0.01, "%s found from seven hours %s it: %+.1f days off" % [r[0], "before" if dir > 0 else "after", e.tt - want])

## The light left, against the overlap of two circles where the Sun has no limb darkening, and its own limits.
func cover() -> void:
	var flat := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	for r: Array in [[1.03, 0.5], [1.03, 1.0], [0.96, 1.5], [1.0, 0.2]]:
		var k: float = r[0]
		var x: float = r[1]
		var a := k * k * acos((x * x + k * k - 1.0) / (2.0 * x * k)) + acos((x * x + 1.0 - k * k) / (2.0 * x)) \
			- 0.5 * sqrt((-x + k + 1.0) * (x + k - 1.0) * (x - k + 1.0) * (x + k + 1.0))
		near(EclipseSky.uncovered(k, x, flat, 4000).g, 1.0 - a / PI, 2e-4, "two circles, k %.2f at %.1f" % [k, x])
	var ld := EclipseSky.coefficients()
	near(EclipseSky.uncovered(1.03, 0.02, ld).g, 0.0, 1e-9, "nothing in totality")
	near(EclipseSky.uncovered(1.03, 2.1, ld).g, 1.0, 1e-9, "all of it clear of the Moon")
	near(EclipseSky.uncovered(0.95, 0.0, flat, 4000).g, 1.0 - 0.95 * 0.95, 2e-4, "the ring of an annular one")
	var thin := EclipseSky.uncovered(1.03, 0.1, ld, 4000)
	check(thin.r > thin.g and thin.g > thin.b and thin.b > 0.0, "the last crescent is the limb's red")
	# The table the sky is lit from, right through the middle of a total and of an annular eclipse.
	for k: float in [1.03, 0.95]:
		var s := EclipseSky.new()
		var rs := asin(SolarEclipse.SUN_M / 1.496e11)
		s.update(DVec3.new(0.0, 1.496e11, 0.0), DVec3.new(0.0, SolarEclipse.MOON_M / sin(k * rs), 0.0))
		for x: float in [0.0, 0.01, 0.03, 0.05, 0.3, 1.0]:
			near(s.light(x).g, EclipseSky.uncovered(k, x, ld).g, 0.002, "the table for a Moon of %.2f at %.2f" % [k, x])

## The zenith in mid-totality against tools/eclipse_sky_mc.c (400 000 photons a direction): [Sun's altitude, the umbra's radius, m, share
## of the day's green light].
const MONTE_CARLO := [[44.0, 112e3, 2.20e-4], [44.0, 60e3, 5.00e-4], [44.0, 30e3, 8.18e-4], [14.0, 72e3, 3.83e-4], [70.0, 112e3, 2.28e-4]]

func sky() -> void:
	for r: Array in MONTE_CARLO:
		var s := EclipseSky.new()
		var up := deg_to_rad(r[0])
		var to_sun := DVec3.new(0.0, sin(up), cos(up))
		s.update(to_sun.scaled(1.496e11), _moon(to_sun, r[1]))
		check(s.on and s.left.g == 0.0, "the eye is in the shadow")
		check(s.zenith / float(r[2]) > 0.65 and s.zenith / float(r[2]) < 1.55, "the zenith under a shadow of %d km at %d°: %.6f against %.6f" % [r[1] / 1e3, r[0], s.zenith, r[2]])
		say("sun %d°, umbra %d km: zenith %.6f, Monte Carlo %.6f" % [r[0], r[1] / 1e3, s.zenith, r[2]])
	var away := EclipseSky.new()
	away.update(DVec3.new(0.0, 1.496e11, 0.0), DVec3.new(3.8e8, 1.0e7, 0.0))
	check(not away.on and away.zenith == 1.0 and away.left == Color(1, 1, 1), "no eclipse, no shadow")

## The Moon dead centre, as far off as gives the shadow that radius at the eye.
static func _moon(to_sun: DVec3, umbra: float) -> DVec3:
	var rs := asin(SolarEclipse.SUN_M / 1.496e11)
	return to_sun.scaled((SolarEclipse.MOON_M - umbra) / rs)

## The Moon's edge: heights of the right size, the same each time (its workers share one array), and not a circle.
func limb() -> void:
	var p: Dictionary = ObservatorySites.SITES.principe
	var e := SolarEclipse.at_new_moon(jd("1919-05-29", "12:00:00"))
	var l := e.local(p.lat, p.lon, p.h)
	var m: DVec3 = e.seen(e.place(p.lat, p.lon, p.h), l.max).moon
	var a := LunarLimb.seen(m, l.max)
	if PlanetElevation.of("Moon") == null:
		check(false, "the Moon's measured heights are in the project")
		return
	for i in 3: check(LunarLimb.seen(m, l.max).edge == a.edge, "the same edge again")
	var lo := INF
	var hi := -INF
	var sum := 0.0
	for x: float in a.edge:
		lo = minf(lo, x)
		hi = maxf(hi, x)
		sum += x / a.edge.size()
	say("limb: %.2f″ to %.2f″, mean %.2f″" % [lo * 1000.0, hi * 1000.0, sum * 1000.0])
	# Watts' charts of the whole edge run from about −3″ to +3″ on a radius of 940″.
	check(lo > -0.004 and lo < -0.0006 and hi < 0.004 and hi > 0.0006, "valleys and mountains of a second or two of arc: %.5f to %.5f" % [lo, hi])
	near(sum, 0.0, 0.0008, "about the mean circle")
