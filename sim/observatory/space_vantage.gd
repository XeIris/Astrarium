class_name SpaceVantage
extends RefCounted

# Observatories that are not on the ground: where Hubble, Fermi and Galileo were, what the
# Earth hides from them, when they fly through its shadow or the South Atlantic Anomaly, and
# the frame the Observatory stands in there (EarthFrame.site()'s keys, GCRS, metres from the
# Earth's centre). The orbits are reconstructions that fit published facts, not tracking data:
# docs/physics/sl9.md#where-the-spacecraft-were says which, and for how long they hold.

const MU := 3.986004418e14
const RE := 6378137.0
const J2 := 1.08262668e-3
const AU := 1.495978707e11
## Air that still dims a star at the limb, m.
const AIR := 60000.0

## Circular orbits precessing under J2: altitude (m), inclination, node and argument of
## latitude (°) at civil `epoch`. `holds` is how many days either side the place in the orbit
## means anything; beyond it only the altitude and tilt do. `earth` hides what is behind it.
const LEO := {
	"hubble": {"alt": 594500.0, "inc": 28.47, "node": 124.0, "u": 48.0, "epoch": 2449550.3407407, "holds": 12.0},
	# From the burst notice's own fix, 321.53° E, 3.90° N (trigger 524666471), going south: that way
	# the attitude solved from the notices rocks 50.1° from the zenith with its axis square to the motion.
	"fermi": {"alt": 540000.0, "inc": 25.58, "node": 305.86, "u": 170.94, "epoch": 2457983.0285475, "holds": 2.0,
		# Its burst monitor switches off further north than Hubble's cameras: set to do so 2 min after that trigger, as published.
		"saa": [-45.0, -26.0, 38.0, 28.4]},
}
## Galileo's path from the Earth in December 1992 to Jupiter in December 1995: ecliptic J2000
## a (AU), e, i, node, perihelion, true anomaly (°) at `epoch` (TDB).
const GALILEO := {"a": 3.141028, "e": 0.687205, "inc": 1.574318, "node": 256.92337, "peri": 186.28016, "nu": 158.43284,
	"epoch": 2449552.5, "from": 2448970.0, "to": 2450058.0}
## How near the Earth's limb, sunlit and dark, and the Moon Hubble points (°; the HST Primer).
const LIMB := {"hubble": [15.5, 7.6, 9.0]}
## The South Atlantic Anomaly at 600 km as an ellipse in longitude and latitude, ° (an estimate).
const SAA := [-45.0, -26.0, 38.0, 24.0]

## Charged-particle rate inside it against a quiet stretch of orbit (an estimate).
const SAA_RATE := 150.0

static func has(key: String) -> bool:
	return LEO.has(key) or key == "galileo"

## [place, velocity] in low orbit, GCRS m and m/s, at civil Julian date `jd`.
static func orbit(key: String, jd: float) -> Array:
	var o: Dictionary = LEO[key]
	var a: float = RE + float(o.alt)
	var i := deg_to_rad(float(o.inc))
	var t: float = (jd - float(o.epoch)) * 86400.0
	var n := sqrt(MU / (a * a * a))
	var p := J2 * pow(RE / a, 2.0)
	var node := deg_to_rad(float(o.node)) - 1.5 * n * p * cos(i) * t
	var rate := n * (1.0 + 1.5 * p * (1.0 - 1.5 * pow(sin(i), 2.0))) + 0.75 * n * p * (5.0 * pow(cos(i), 2.0) - 1.0)
	var u := deg_to_rad(float(o.u)) + fposmod(rate * t, TAU)
	var cu := cos(u); var su := sin(u); var cn := cos(node); var sn := sin(node); var ci := cos(i); var si := sin(i)
	var r := DVec3.new(a * (cu * cn - su * ci * sn), a * (cu * sn + su * ci * cn), a * su * si)
	var turn := -1.5 * n * p * cos(i)
	return [r, DVec3.new(-turn * r.y, turn * r.x, 0.0).add(DVec3.new(a * rate * (-su * cn - cu * ci * sn), a * rate * (-su * sn + cu * ci * cn), a * rate * cu * si))]

## Seconds in one turn from node to node.
static func period(key: String) -> float:
	var o: Dictionary = LEO[key]
	var a: float = RE + float(o.alt)
	var p := J2 * pow(RE / a, 2.0)
	var i := deg_to_rad(float(o.inc))
	return TAU / (sqrt(MU / (a * a * a)) * (1.0 + 1.5 * p * (1.0 - 1.5 * pow(sin(i), 2.0)) + 0.75 * p * (5.0 * pow(cos(i), 2.0) - 1.0)))

## Galileo from the Sun, AU, orrery axes. Held at the ends of the path it describes.
static func galileo(tdb: float) -> DVec3:
	var g := GALILEO
	var e: float = g.e
	var n := TAU / 365.25 / pow(float(g.a), 1.5)
	var e0 := 2.0 * atan(sqrt((1.0 - e) / (1.0 + e)) * tan(deg_to_rad(float(g.nu)) * 0.5))
	var m := e0 - e * sin(e0) + n * (clampf(tdb, float(g.from), float(g.to)) - float(g.epoch))
	var x := m
	for k in 30: x -= (x - e * sin(x) - m) / (1.0 - e * cos(x))
	var px: float = float(g.a) * (cos(x) - e)
	var py: float = float(g.a) * sqrt(1.0 - e * e) * sin(x)
	var w := deg_to_rad(float(g.peri)); var o := deg_to_rad(float(g.node)); var i := deg_to_rad(float(g.inc))
	var u := px * cos(w) - py * sin(w)
	var v := px * sin(w) + py * cos(w)
	var ecl := DVec3.new(u * cos(o) - v * cos(i) * sin(o), u * sin(o) + v * cos(i) * cos(o), v * sin(i))
	return DVec3.new(ecl.x, -ecl.z, ecl.y)

## Whether the date is inside what the reconstruction holds for.
static func holds(key: String, jd: float) -> bool:
	if key == "galileo": return jd > float(GALILEO.from) and jd < float(GALILEO.to)
	return absf(jd - float(LEO[key].epoch)) <= float(LEO[key].holds)

## Longitude (rad) of the prime meridian on the sky: the Earth rotation angle, UT1 ≈ UTC.
static func earth_angle(jd: float) -> float:
	return TAU * fposmod(0.7790572732640 + 1.00273781191135448 * (jd - 2451545.0), 1.0)

## [latitude, longitude] under a geocentric place, °.
static func under(r: DVec3, jd: float) -> Array:
	return [rad_to_deg(atan2(r.z, sqrt(r.x * r.x + r.y * r.y))), rad_to_deg(wrapf(atan2(r.y, r.x) - earth_angle(jd), -PI, PI))]

static func in_saa(key: String, jd: float) -> bool:
	if not LEO.has(key): return false
	var g := under(orbit(key, jd)[0], jd)
	var o: Array = LEO[key].get("saa", SAA)
	return pow(wrapf(float(g[1]) - float(o[0]), -180.0, 180.0) / float(o[2]), 2.0) + pow((float(g[0]) - float(o[1])) / float(o[3]), 2.0) < 1.0

## How far (°) direction `d` clears the Earth's air as seen from `r` (m from its centre);
## negative behind it.
static func clearance(r: DVec3, d: DVec3) -> float:
	var dist := r.length()
	return rad_to_deg(acos(clampf(-r.dot(d) / dist, -1.0, 1.0)) - asin(minf((RE + AIR) / dist, 1.0)))

## The Sun from the Earth, GCRS, to a hundredth of a degree: enough to say which limb is lit.
static func sun_dir(jd: float) -> DVec3:
	var n := jd - 2451545.0
	var g := deg_to_rad(357.528 + 0.9856003 * n)
	var l := deg_to_rad(280.460 + 0.9856474 * n + 1.915 * sin(g) + 0.020 * sin(2.0 * g))
	var eps := deg_to_rad(23.439)
	return DVec3.new(cos(l), cos(eps) * sin(l), sin(eps) * sin(l))

## How far (°) `d` must clear the Earth for the craft `key` at `r` to point there: more past a sunlit limb.
static func keep_off(key: String, r: DVec3, d: DVec3, sun: DVec3) -> float:
	if not LIMB.has(key): return 0.0
	var u := r.normalized()
	var side := d.sub(u.scaled(d.dot(u))).normalized()
	var s := RE / r.length()
	return LIMB[key][0] if u.scaled(s).add(side.scaled(sqrt(1.0 - s * s))).dot(sun) > 0.0 else LIMB[key][1]

## Whether the Sun (unit direction) reaches a craft at `r`: the shadow is taken as a cylinder.
static func sunlit(r: DVec3, sun: DVec3) -> bool:
	var along := r.dot(sun)
	return along > 0.0 or r.length_sq() - along * along > RE * RE

## When a target is in sight from low orbit between civil dates `a` and `b`:
## [[from, to], …], to about a second.
static func windows(key: String, d: DVec3, a: float, b: float) -> Array:
	var out := []
	var step := 90.0 / 86400.0
	var seen := func(t: float) -> bool:
		var r: DVec3 = orbit(key, t)[0]
		return clearance(r, d) > keep_off(key, r, d, sun_dir(t))
	var was: bool = seen.call(a)
	var from := a
	var t := a
	while t < b:
		var n := minf(t + step, b)
		var now: bool = seen.call(n)
		if now != was:
			var lo := t
			var hi := n
			for i in 7:
				var m := (lo + hi) * 0.5
				if seen.call(m) == was: lo = m
				else: hi = m
			if now: from = hi
			else: out.append([from, lo])
			was = now
		t = n
	if was: out.append([from, b])
	return out

## The passages through the South Atlantic Anomaly between two civil dates.
static func saa_passages(key: String, a: float, b: float) -> Array:
	var out := []
	var from := NAN
	var step := 20.0 / 86400.0
	for i in ceili((b - a) / step) + 1:
		var t := minf(a + i * step, b)
		var now := in_saa(key, t)
		if now and is_nan(from): from = t
		elif not now and not is_nan(from):
			out.append([from, t])
			from = NAN
	if not is_nan(from): out.append([from, b])
	return out

## EarthFrame.site()'s frame at the craft. `earth_au` is the Earth from the Sun (AU, orrery
## axes), which only a craft on its own way round the Sun needs. Adds sub (lat, lon °), alt (m).
static func frame(key: String, tt: float, earth_au: DVec3) -> Dictionary:
	var jd := EarthFrame.civil_of_tt(tt)
	var r: DVec3
	if key == "galileo": r = EarthFrame.from_scene(galileo(EarthFrame.tdb_of_tt(tt)).sub(earth_au)).scaled(AU)
	else: r = orbit(key, jd)[0]
	var g := under(r, jd)
	var f := EarthFrame.site(tt, deg_to_rad(g[0]), deg_to_rad(g[1]), 0.0)
	# Galileo's "up" is its antenna's way, to the Earth; over the Earth it is the zenith.
	var up := r.normalized() if key != "galileo" else r.normalized().scaled(-1.0)
	var pole := DVec3.new(0.0, 0.0, 1.0)
	var north := pole.sub(up.scaled(pole.dot(up))).normalized()
	f.up = up
	f.north = north
	f.east = north.cross(up)
	f.offset = r
	f.sub = g
	f.alt = r.length() - RE
	return f

## What the panel says of the orbit and whether it means anything on this date.
static func describe(key: String, jd: float) -> String:
	if key == "galileo": return "on its path to Jupiter, a reconstruction" if holds(key, jd) else "held at the end of its path: it flew 1992–1995"
	var o: Dictionary = LEO[key]
	return "%d km up, tilted %.1f°%s" % [roundi(float(o.alt) / 1000.0), o.inc, "" if holds(key, jd) else "; its place in the orbit is only meant near %s" % TimeScales.stamp(float(o.epoch), false).left(10)]

## A date near `jd` to film the craft: sunlit, over the day side. Galileo's is the week of the impacts.
static func film_jd(key: String, jd: float) -> float:
	if key == "galileo": return 2449555.0
	var at := Observatory.solar_state(EarthFrame.tt_of_civil(jd))
	var sun := EarthFrame.from_scene((at.Sun[0] as DVec3).sub(at.Earth[0])).normalized()
	for i in 200:
		var t := jd + i / 1440.0
		var c: float = (orbit(key, t)[0] as DVec3).normalized().dot(sun)
		if c > 0.35 and c < 0.6: return t
	return jd

## The orrery-axes basis that lays the Earth's map as it was turned at `tt`.
static func earth_basis(tt: float) -> Basis:
	var x := EarthFrame.site(tt, 0.0, 0.0, 0.0)
	return Basis(EarthFrame.to_scene(x.up).to_v3(), EarthFrame.to_scene(x.north).to_v3(), EarthFrame.to_scene(x.east).scaled(-1.0).to_v3())

## Whether an instrument in orbit may take a target: ObservatoryInstruments.reachable's answer.
static func reach(key: String, row: Dictionary, jd: float, d: DVec3, sun_angle: float, moon_angle := 180.0) -> Dictionary:
	if sun_angle < float(row.get("sun_limit", 30.0)):
		return {"ok": false, "why": "Within %d° of the Sun: the aperture door must stay away from it." % int(row.get("sun_limit", 30.0))}
	if LEO.has(key):
		var r: DVec3 = orbit(key, jd)[0]
		var up := clearance(r, d)
		if up < 0.0: return {"ok": false, "why": "Behind the Earth for this part of the orbit."}
		if up < keep_off(key, r, d, sun_dir(jd)): return {"ok": false, "why": "%d° from the Earth's edge: too near its light to point there." % int(up)}
		if moon_angle < float(LIMB.get(key, [0.0, 0.0, 0.0])[2]): return {"ok": false, "why": "Within %d° of the Moon: too bright to point there." % int(LIMB[key][2])}
	return {"ok": true, "why": ""}

## The next times the target comes out from behind the Earth and goes back, in hours:
## instruments.gd's rise_set.
static func rise_set(key: String, jd: float, d: DVec3) -> Dictionary:
	if not LEO.has(key): return {"state": "up"}
	var w := windows(key, d, jd, jd + 200.0 / 1440.0)
	if w.is_empty(): return {"state": "down"}
	if float(w[0][1]) - float(w[0][0]) > 199.0 / 1440.0: return {"state": "up"}
	var out := {"state": "both", "rise_h": NAN, "set_h": (float(w[0][1]) - jd) * 24.0}
	for q: Array in w:
		if float(q[0]) > jd + 1e-6:
			out.rise_h = (float(q[0]) - jd) * 24.0
			break
	if is_nan(out.rise_h): out.rise_h = period(key) / 3600.0 + out.set_h
	return out
