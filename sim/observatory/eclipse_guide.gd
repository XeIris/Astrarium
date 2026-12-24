class_name EclipseGuide
extends RefCounted

# Where and when to stand for a solar eclipse: the Observatory's Solar eclipses section. Nothing here is
# a prediction table: each date is only a place to start, and the times come from SolarEclipse.

## [date, what the list calls it, latitude, longitude, height (m)] or [date, name, site key]. Those at a site
## are the eclipses total there from 1919 to 2126, found by trying every new moon.
const PLACES := {
	"principe": ["1919-05-29", "1919 · Príncipe, where Eddington went", "principe"],
	"sobral": ["1919-05-29", "1919 · Sobral, where Crommelin went", "sobral"],
	"wallal": ["1922-09-21", "1922 · Wallal, Australia", -19.78, 120.64, 10.0],
	"cascina": ["1961-02-15", "1961 · Cascina, Tuscany", "cascina"],
	"hanford": ["1979-02-26", "1979 · Hanford, Washington", "hanford"],
	"maunakea": ["1991-07-11", "1991 · Mauna Kea", "maunakea"],
	"sierranegra": ["1991-07-11", "1991 · Sierra Negra, Mexico", "sierranegra"],
	"valcea": ["1999-08-11", "1999 · Râmnicu Vâlcea, Romania", 45.10, 24.37, 250.0],
	"hopkinsville": ["2017-08-21", "2017 · Hopkinsville, Kentucky", 36.87, -87.49, 170.0],
	"dallas": ["2024-04-08", "2024 · Dallas, Texas", 32.78, -96.80, 130.0],
	"leon": ["2026-08-12", "2026 · León, Spain", 42.60, -5.57, 840.0],
	"luxor": ["2027-08-02", "2027 · Luxor, Egypt", 25.69, 32.64, 76.0],
	"livingston": ["2078-05-11", "2078 · Livingston, Louisiana", "livingston"],
	"southpole": ["2094-01-16", "2094 · the South Pole", "southpole"],
	"lascampanas": ["2104-06-22", "2104 · Las Campanas", "lascampanas"],
}
## How long before totality, or a partial's middle, one arrives, s.
const EARLY := 100.0
const EARLY_PARTIAL := 900.0
## The Moon's shadow is on the Earth this long at most either side of the greatest eclipse, days.
const CROSSING := 0.13

var _obs: WeakRef
var _key := []
var _here := {}

func _init(o: Observatory) -> void:
	_obs = weakref(o)

## The eclipse nearest the clock as this place sees it (SolarEclipse.local), or {}.
func here() -> Dictionary:
	var o: Observatory = _obs.get_ref()
	if o == null or o.in_space() or o.eclipse == null or o.eclipse.kind == "": return {}
	var key := [o.eclipse.tt, o.lat, o.lon, o.h]
	if key != _key:
		_key = key
		_here = o.eclipse.local(o.lat, o.lon, o.h)
	return _here

func go(key: String) -> void:
	var o: Observatory = _obs.get_ref()
	var p: Array = PLACES[key]
	if p[2] is String: o.set_site(p[2])
	else: o.set_custom(p[2], p[3], p[4])
	var d := String(p[0]).split("-")
	_arrive(SolarEclipse.at_new_moon(Observatory.julian_day(int(d[0]), int(d[1]), int(d[2])) + 0.5))

## The next eclipse, or with `dir` −1 the one before, that this place sees any of.
func step(dir: int) -> bool:
	var o: Observatory = _obs.get_ref()
	if o.in_space(): return false
	# The date may have changed since the last frame.
	o._follow_eclipse()
	var seen := here()
	var from: float = o.tt()
	# The nearest one goes by its times here, which may lie hours to either side of the greatest eclipse that find() goes by.
	if not seen.is_empty() and seen.kind != "" and seen.up:
		if (from < float(seen.c1)) if dir > 0 else (from > float(seen.c4)):
			_arrive(o.eclipse)
			return true
		from = o.eclipse.tt + dir * 1.0
	var e := SolarEclipse.find(from, dir, func(x: SolarEclipse) -> bool:
		var l := x.local(o.lat, o.lon, o.h)
		return l.kind != "" and l.up)
	if e == null: return false
	_arrive(e)
	return true

## To the ground under the middle of the next total eclipse anywhere, or the one before.
func total(dir: int) -> void:
	var o: Observatory = _obs.get_ref()
	var e := SolarEclipse.find(o.tt() + dir * CROSSING, dir, func(x: SolarEclipse) -> bool: return x.kind in ["total", "hybrid"] and not x.centre(x.tt).is_empty())
	if e == null: return
	var c := e.centre(e.tt)
	o.set_custom(c.lat, c.lon, 0.0)
	_arrive(e)

func _arrive(e: SolarEclipse) -> void:
	var o: Observatory = _obs.get_ref()
	var l := e.local(o.lat, o.lon, o.h)
	# Never before it begins: a graze lasts minutes, and step() takes an eclipse still to come for the next one.
	var t: float = float(l.c2) - EARLY / TimeScales.DAY_S if not is_nan(l.c2) \
		else maxf(float(l.max) - EARLY_PARTIAL / TimeScales.DAY_S, float(l.c1) + 1.0 / TimeScales.DAY_S)
	o.set_civil(EarthFrame.civil_of_tt(t))
	o.set_rate("1x")
	o.tracking = ""
	o.tracking_dir = null
	var s := e.seen(e.place(o.lat, o.lon, o.h), t)
	var f := EarthFrame.site(t, deg_to_rad(o.lat), deg_to_rad(o.lon), o.h)
	var d: DVec3 = (s.sun as DVec3).normalized()
	o.stage.hud.show_section("Solar eclipses")
	# The Sun in the upper half, with the horizon in the frame when it is low enough.
	o.look(rad_to_deg(EarthFrame.azimuth(f, d)), maxf(rad_to_deg(EarthFrame.altitude(f, d)) - 14.0, 12.0))
	o.stage.observer.fov = 70.0

## The section's lines: {head, title, times, now}.
func lines() -> Dictionary:
	var o: Observatory = _obs.get_ref()
	if o == null: return {}
	var l := here()
	if l.is_empty() or l.kind == "" or not l.up or absf(o.tt() - float(l.max)) > 0.2:
		return {"head": "", "title": "No eclipse here today", "times": "", "now": ""}
	var at := func(t: float) -> String: return TimeScales.stamp(EarthFrame.civil_of_tt(t)).right(8)
	var out := {"head": "%s today" % l.kind, "title": "%s eclipse here, magnitude %.3f" % [String(l.kind).capitalize(), l.mag], "times": "", "now": ""}
	var rows := ["Begins %s" % at.call(l.c1)]
	if not is_nan(l.c2):
		var s := (float(l.c3) - float(l.c2)) * TimeScales.DAY_S
		rows.append("%s %s to %s, %d min %02d s" % ["Totality" if l.kind == "total" else "The ring", at.call(l.c2), at.call(l.c3), int(s / 60.0), int(fposmod(s, 60.0))])
	else: rows.append("Deepest %s" % at.call(l.max))
	rows.append("Ends %s" % at.call(l.c4))
	out.times = "\n".join(rows)
	var left := o.shadow.left.g
	if l.kind == "total" and o.tt() > float(l.c2) and o.tt() < float(l.c3):
		out.now = "Totality: take the filter off." if o.solar_filter else "Totality. Only now is it safe to look."
	elif left < 1.0:
		out.now = "%.1f%% of the Sun's light is left.%s" % [left * 100.0, "" if o.solar_filter or o.stage.cam_fov > 20.0 else " Put the filter on to see its shape."]
	return out
