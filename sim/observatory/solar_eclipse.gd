class_name SolarEclipse
extends RefCounted

# One solar eclipse, from the Sun's and Moon's apparent places: where the Moon's shadow axis
# meets the Earth, and what a site sees of it. The two bodies are computed at a few instants
# round the new moon and interpolated between, so a search over a site's afternoon is cheap.
# Vectors are GCRS, metres, from the geocentre; times are TT Julian dates.
# docs/physics/eclipses.md.

## The Sun's radius that gives the standard semi-diameter, 959.63″ at 1 AU (Auwers 1891), as
## every published prediction uses, and the Moon's mean (LOLA's datum).
const SUN_M := 6.96000e8
const MOON_M := 1.7374e6
## The Moon's radius as predictions take it for the inner contacts, 0.272281 Earth radii (the IAU's
## 0.2725076 less the depth of the valleys that let the last light through).
const MOON_CONTACT_M := 0.272281 * 6378137.0
const EARTH_A := 6378137.0
const EARTH_F := 1.0 / 298.257223563
## Light from the Moon is this old, s; from the Sun, aberration carries the same effect.
const MOON_LAG := 1.2825
const ABERRATION := 20.4898 * EarthFrame.AS2R
const SYNODIC := 29.530588861
const HOUR := 1.0 / 24.0
## Interpolation nodes, one an hour each side of the new moon.
const REACH := 4
## Sidereal turns per day of UT.
const TURN := TAU * 1.00273790935

## TT of the least distance between the shadow's axis and the Earth's centre.
var tt := 0.0
## That distance, Earth equatorial radii, positive north.
var gamma := 0.0
## "total", "annular", "hybrid" (total for part of the path), "partial", or "" for none.
var kind := ""
var _t0 := 0.0
var _sun: Array[DVec3] = []
var _moon: Array[DVec3] = []
var _npb := PackedFloat64Array()
var _gast := 0.0        # at _t0
var _dut := 0.0         # TT − UT1, days

## The Sun and Moon as seen from the geocentre at `t`: the Sun with annual aberration, the Moon
## with light time.
static func apparent(t: float) -> Array[DVec3]:
	var c := (t - EarthFrame.J2000) / 36525.0
	var e := SolarTheory.earth(t)
	var sun := LunarTheory.of_date(e[0] + PI - 0.09033 * EarthFrame.AS2R - ABERRATION / e[2], -e[1], e[2], c)
	var moon := LunarTheory.position(t - MOON_LAG / TimeScales.DAY_S)
	return [EarthFrame.from_scene(sun).scaled(Rocketry.AU_M), EarthFrame.from_scene(moon).scaled(Rocketry.AU_M)]

## The eclipse at the new moon nearest `near`, `kind` "" if the shadow misses the Earth.
static func at_new_moon(near: float) -> SolarEclipse:
	var e := SolarEclipse.new()
	# Mean new moons (Meeus ch. 49), then the instant of least separation by Newton steps: the Moon
	# gains 0.55″ a second on the Sun.
	var k := roundf((near - 2451550.09766) / SYNODIC)
	var t := 2451550.09766 + SYNODIC * k
	for i in 5:
		var a := apparent(t)
		var s := a[0].normalized()
		var m := a[1].normalized()
		var b := apparent(t + HOUR)
		var gain := b[1].normalized().sub(b[0].normalized()).sub(m.sub(s))
		var step := -m.sub(s).dot(gain) / gain.length_sq()
		t += clampf(step, -24.0, 24.0) * HOUR
		if absf(step) < 1e-3: break
	e._build(t)
	return e

## The next eclipse after `t` (or before it, with `dir` −1) of any kind that `want` accepts.
static func find(t: float, dir := 1, want := Callable()) -> SolarEclipse:
	# From the new moon nearest `t`, on either side: the mean one it is found by may be half a day from the true.
	var near := t
	for i in 400:
		var e := at_new_moon(near)
		if (e.tt - t) * dir > 1e-6 and e.kind != "" and (not want.is_valid() or want.call(e)): return e
		near = e._t0 + dir * SYNODIC
	return null

func _build(t: float) -> void:
	_t0 = t
	tt = t
	# No shadow reaches the Earth with the Moon over 1.6° from the Sun.
	var first := apparent(t)
	if first[0].normalized().distance_to(first[1].normalized()) > deg_to_rad(1.6): return
	for i in range(-REACH, REACH + 1):
		var a := first if i == 0 else apparent(t + i * HOUR)
		_sun.append(a[0])
		_moon.append(a[1])
	var c := (t - EarthFrame.J2000) / 36525.0
	var nut := EarthFrame.nutation(c)
	_npb = EarthFrame.npb(c, nut)
	_gast = EarthFrame.gast(EarthFrame.ut1_of_tt(t), c, nut)
	_dut = EarthFrame.delta_t(EarthFrame.year_of(t)) / TimeScales.DAY_S
	tt = least(func(x: float) -> float: return axis(x).length(), t - 0.1, t + 0.1)
	var g := axis(tt)
	gamma = g.length() / EARTH_A * signf(EarthFrame.apply(_npb, g).z)
	var c0 := cone(tt)
	# The penumbra's edge at the fundamental plane, and the Earth's flattened limb.
	if absf(gamma) > 0.9972 + float(c0[1]) / EARTH_A: return
	kind = "partial"
	var here := centre(tt)
	if here.is_empty():
		if absf(gamma) < 0.9972 + absf(float(c0[0])) / EARTH_A: kind = "total" if float(c0[0]) < 0.0 else "annular"
		return
	# Annular at the path's ends and total between, where the ground is nearer the Moon.
	var mid: bool = float(here.umbra) < 0.0
	var ends := [false, false]
	for side in 2:
		var dir := -1.0 if side == 0 else 1.0
		var lo := 0.0
		var hi := 4.0 * HOUR
		for i in 24:
			var x := (lo + hi) * 0.5
			if centre(tt + dir * x).is_empty(): hi = x
			else: lo = x
		ends[side] = float(centre(tt + dir * lo).umbra) < 0.0
	kind = "hybrid" if mid and not (ends[0] and ends[1]) else "total" if mid else "annular"

## The minimum of a smooth `f` between `a` and `b` (golden section), to about 0.02 s.
static func least(f: Callable, a: float, b: float) -> float:
	var g := (sqrt(5.0) - 1.0) / 2.0
	var x1 := b - g * (b - a)
	var x2 := a + g * (b - a)
	var f1: float = f.call(x1)
	var f2: float = f.call(x2)
	while b - a > 2e-7:
		if f1 < f2:
			b = x2; x2 = x1; f2 = f1
			x1 = b - g * (b - a); f1 = f.call(x1)
		else:
			a = x1; x1 = x2; f1 = f2
			x2 = a + g * (b - a); f2 = f.call(x2)
	return (a + b) * 0.5

func covers(t: float) -> bool:
	return kind != "" and absf(t - _t0) <= REACH * HOUR

func _at(row: Array[DVec3], t: float) -> DVec3:
	# Lagrange through all nine hourly nodes.
	var x := (t - _t0) / HOUR + REACH
	var out := DVec3.new()
	for i in row.size():
		var w := 1.0
		for j in row.size():
			if j != i: w *= (x - j) / float(i - j)
		out.add_scaled_in(row[i], w)
	return out

func sun(t: float) -> DVec3:
	return _at(_sun, t)

func moon(t: float) -> DVec3:
	return _at(_moon, t)

## The point of the shadow's axis nearest the Earth's centre, m.
func axis(t: float) -> DVec3:
	var m := moon(t)
	var a := m.sub(sun(t)).normalized()
	return m.sub(a.scaled(m.dot(a)))

## [umbral radius (negative inside a total eclipse's umbra), penumbral radius], m, where the axis
## passes the Earth's centre, moved `up` m towards the Moon.
func cone(t: float, up := 0.0) -> Array[float]:
	var s := sun(t)
	var m := moon(t)
	var d := s.sub(m).length()
	var a := m.sub(s).normalized()
	var along := -m.dot(a) - up
	var fu := asin((SUN_M - MOON_CONTACT_M) / d)
	var fp := asin((SUN_M + MOON_M) / d)
	return [along * tan(fu) - MOON_CONTACT_M / cos(fu), along * tan(fp) + MOON_M / cos(fp)]

## Where the axis meets the ground at `t`: {lat, lon (degrees), umbra (its radius there, m, negative for
## totality), alt (the Sun's, degrees)}, or {} when it misses.
func centre(t: float) -> Dictionary:
	if absf(t - _t0) > REACH * HOUR: return {}
	# In the true equator's frame, stretched so the ellipsoid is a sphere.
	var m := EarthFrame.apply(_npb, moon(t))
	var a := EarthFrame.apply(_npb, moon(t).sub(sun(t)).normalized())
	var k := 1.0 / (1.0 - EARTH_F)
	var o := DVec3.new(m.x, m.y, m.z * k)
	var d := DVec3.new(a.x, a.y, a.z * k)
	var aa := d.dot(d)
	var bb := o.dot(d)
	var disc := bb * bb - aa * (o.dot(o) - EARTH_A * EARTH_A)
	if disc < 0.0: return {}
	var s := (-bb - sqrt(disc)) / aa
	var p := m.add(a.scaled(s))
	var lon := atan2(p.y, p.x) - _sidereal(t)
	var lat := atan2(p.z, (1.0 - EARTH_F) * (1.0 - EARTH_F) * sqrt(p.x * p.x + p.y * p.y))
	var th := atan2(p.y, p.x)
	var up := DVec3.new(cos(lat) * cos(th), cos(lat) * sin(th), sin(lat))
	var foot := moon(t).sub(moon(t).sub(sun(t)).normalized().scaled(moon(t).dot(moon(t).sub(sun(t)).normalized())))
	var here := EarthFrame.apply_t(_npb, p)
	return {"lat": rad_to_deg(lat), "lon": rad_to_deg(wrapf(lon, -PI, PI)),
		"umbra": cone(t, here.sub(foot).dot(sun(t).sub(moon(t)).normalized()))[0],
		"alt": rad_to_deg(asin(clampf(-a.dot(up), -1.0, 1.0)))}

func _sidereal(t: float) -> float:
	return _gast + TURN * (t - _t0)

## A place on the ground as local() and seen() take it: geodetic degrees and metres.
func place(lat: float, lon: float, h: float) -> Dictionary:
	var la := deg_to_rad(lat)
	var n := EARTH_A / sqrt(1.0 - EARTH_F * (2.0 - EARTH_F) * sin(la) * sin(la))
	return {"rho": (n + h) * cos(la), "z": (n * (1.0 - EARTH_F) * (1.0 - EARTH_F) + h) * sin(la), "lat": la, "lon": deg_to_rad(lon)}

## What `p` sees at `t`: {sep, rs, rm (rad), alt (rad), mag (the share of the Sun's diameter covered),
## sun, moon (GCRS, m, from the place)}. `moon_m` is the Moon's radius to use.
func seen(p: Dictionary, t: float, moon_m := MOON_M) -> Dictionary:
	var th: float = float(p.lon) + _sidereal(t)
	var o := EarthFrame.apply_t(_npb, DVec3.new(float(p.rho) * cos(th), float(p.rho) * sin(th), float(p.z)))
	var up := EarthFrame.apply_t(_npb, DVec3.new(cos(p.lat) * cos(th), cos(p.lat) * sin(th), sin(p.lat)))
	var s := sun(t).sub(o)
	var m := moon(t).sub(o)
	var rs := asin(SUN_M / s.length())
	var rm := asin(moon_m / m.length())
	var sn := s.normalized()
	var mn := m.normalized()
	var sep := 2.0 * asin(clampf(sn.distance_to(mn) * 0.5, 0.0, 1.0))
	return {"sep": sep, "rs": rs, "rm": rm, "alt": asin(clampf(sn.dot(up), -1.0, 1.0)), "mag": magnitude(sep, rs, rm), "sun": s, "moon": m}

## The share of the Sun's diameter that is covered; past 1, or in an annular eclipse's middle, the
## ratio of the two, as the catalogues give it.
static func magnitude(sep: float, rs: float, rm: float) -> float:
	if sep <= absf(rm - rs): return rm / rs
	return maxf((rs + rm - sep) / (2.0 * rs), 0.0)

## The eclipse at a place: {max (TT), mag, alt (degrees, at maximum), kind ("total", "annular", "partial",
## "" for none), c1, c2, c3, c4 (TT, NAN where there is none), up (whether the Sun is above the horizon
## for any of it)}. The inner contacts use the predictions' smaller Moon.
func local(lat: float, lon: float, h := 0.0) -> Dictionary:
	var p := place(lat, lon, h)
	var f := func(t: float) -> float: return float(seen(p, t).sep)
	# A coarse sweep first: the site's own turning can put a second dip in the separation.
	var best := _t0
	var low := INF
	for i in 33:
		var t := _t0 + (i / 16.0 - 1.0) * REACH * HOUR
		var v: float = f.call(t)
		if v < low: low = v; best = t
	var mid := least(f, maxf(best - 0.012, _t0 - REACH * HOUR), minf(best + 0.012, _t0 + REACH * HOUR))
	var s := seen(p, mid)
	var out := {"max": mid, "mag": s.mag, "alt": rad_to_deg(s.alt), "kind": "", "c1": NAN, "c2": NAN, "c3": NAN, "c4": NAN, "up": false}
	if float(s.mag) <= 0.0: return out
	out.kind = "partial"
	var outer := func(t: float) -> float:
		var a := seen(p, t)
		return float(a.sep) - float(a.rs) - float(a.rm)
	out.c1 = _cross(outer, mid, mid - 0.13)
	out.c4 = _cross(outer, mid, mid + 0.13)
	var inner := func(t: float) -> float:
		var a := seen(p, t, MOON_CONTACT_M)
		return float(a.sep) - absf(float(a.rm) - float(a.rs))
	if float(inner.call(mid)) < 0.0:
		out.kind = "total" if float(seen(p, mid, MOON_CONTACT_M).rm) > float(s.rs) else "annular"
		out.c2 = _cross(inner, mid, mid - 0.013)
		out.c3 = _cross(inner, mid, mid + 0.013)
	for t: float in [mid, out.c1, out.c4]:
		if not is_nan(t) and float(seen(p, t).alt) > 0.0: out.up = true
	return out

## Where `f` turns positive on the way from `a` to `b`, by bisection, or NAN.
static func _cross(f: Callable, a: float, b: float) -> float:
	if float(f.call(b)) < 0.0: return NAN
	for i in 32:
		var m := (a + b) * 0.5
		if float(f.call(m)) < 0.0: a = m
		else: b = m
	return (a + b) * 0.5
