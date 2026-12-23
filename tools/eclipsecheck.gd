extends SceneTree

# Solar eclipses (sim/observatory/solar_eclipse.gd) against NASA's catalogue and the timings observers
# published, headless. docs/physics/eclipses.md.

var fails := 0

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
	if ok: return
	fails += 1
	printerr("ECLIPSECHECK FAIL " + what)

func _initialize() -> void:
	catalogue()
	places()
	print("ECLIPSECHECK %s" % ("PASS" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)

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
		print("ECLIPSECHECK %s %s %+.1f s, gamma %+.4f (%+.4f), %.1f° %.1f°, alt %.0f° (%d°), %.4f (%.4f), %.1f s (%d s)" % [
			r[0], e.kind, dt, e.gamma, r[3], c.lat, c.lon, c.alt, r[7], l.mag, r[4], dur, r[9]])
	print("ECLIPSECHECK against NASA: rms %.1f s; worst %s" % [sqrt(sq / CATALOGUE.size()), worst])

# Contacts at places: [name, date, lat, lon, h, c2, c3 (UT), what they are].
const PLACES := [
	["Principe 1919", "1919-05-29", 1.0 + 40.0 / 60.0, (29.0 * 60.0 + 32.0) / 240.0, 152.0, "14:13:05", "14:18:07"],
	["Sobral 1919", "1919-05-29", -(3.0 + 41.0 / 60.0 + 33.0 / 3600.0), -(2.0 * 3600.0 + 41.0 * 60.0 + 25.0) / 240.0, 70.0, "11:58:18", ""],
	["Mauna Kea 1991", "1991-07-11", 19.8264, -155.4744, 4145.0, "", ""],
	["Las Campanas 2019", "2019-07-02", -29.0120, -70.7002, 2282.0, "", ""],
]

func places() -> void:
	for r: Array in PLACES:
		var e := SolarEclipse.at_new_moon(jd(r[1], "12:00:00"))
		var l := e.local(r[2], r[3], r[4])
		var at := func(t: float) -> String: return "—" if is_nan(t) else TimeScales.stamp(EarthFrame.civil_of_tt(t))
		print("ECLIPSECHECK %s: %s mag %.4f alt %.1f° c1 %s c2 %s (%s) max %s c3 %s (%s) c4 %s, %.1f s" % [r[0], l.kind, l.mag, l.alt, at.call(l.c1), at.call(l.c2), r[5], at.call(l.max), at.call(l.c3), r[6], at.call(l.c4), (float(l.c3) - float(l.c2)) * 86400.0])
