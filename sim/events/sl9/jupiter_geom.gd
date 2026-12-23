class_name JupiterGeom
extends RefCounted

# Jupiter's oblate, turning figure as one observer sees it at one moment: pixels to latitude
# and longitude and back, what is in front of the limb and what the Sun reaches. Lengths are
# in equatorial radii, body axes x (0° longitude), y (90° E), z (north). The planet is shown
# as its light left it, one Earth light time before the clock.

const AU_KM := 149597870.7
const C_AU_DAY := 173.144632674
const Q := Sl9Data.FLAT_Q

## Body axes, and the unit vectors to the observer and the Sun in them.
var o := DVec3.new()
var s := DVec3.new()
## The frame's east and north in body axes.
var e := DVec3.new()
var n := DVec3.new()
## Equatorial radius and centre in the frame, pixels.
var r_px := 1.0
var cx := 0.0
var cy := 0.0
var ax: Array = []

## Jupiter and the Earth at TDB `tdb`: {o (Jupiter → Earth), s (Jupiter → Sun), au, lt (days),
## ax (axes at emission)}, GCRS unit vectors.
static func at(tdb: float) -> Dictionary:
	var t := (tdb - EarthFrame.J2000) / 36525.0
	var mu := 4.0 * PI * PI
	var j := DVec3.from_array(Presets.elements_state(mu, Presets.SOLAR_ELEMENTS.Jupiter, t).pos)
	var ea := DVec3.from_array(Presets.elements_state(mu, Presets.SOLAR_ELEMENTS.EMB, t).pos)
	var rel := ea.sub(j)
	var au := rel.length()
	return {"o": EarthFrame.from_scene(rel).normalized(), "s": EarthFrame.from_scene(j.scaled(-1.0)).normalized(),
		"au": au, "sun_au": j.length(), "lt": au / C_AU_DAY, "ax": PlanetDisc.axes("Jupiter", tdb - au / C_AU_DAY)}

## `obs_dir`, `sun_dir`, `east`, `north`: GCRS. `axes`: PlanetDisc.axes at emission.
static func make(axes: Array, obs_dir: DVec3, sun_dir: DVec3, east: DVec3, north: DVec3, radius_px: float, centre_x: float, centre_y: float) -> JupiterGeom:
	var g := JupiterGeom.new()
	g.ax = axes
	g.o = g.to_body(obs_dir)
	g.s = g.to_body(sun_dir)
	g.e = g.to_body(east)
	g.n = g.to_body(north)
	g.r_px = radius_px
	g.cx = centre_x
	g.cy = centre_y
	return g

## As seen from the Earth at clock `t`, `scale` arcseconds a pixel, centred at (x, y).
static func from_earth(t: float, scale: float, x: float, y: float) -> JupiterGeom:
	var a := at(Sl9Data.tdb_of_clock(t))
	var axes := Imager.sky_axes((a.o as DVec3).scaled(-1.0))
	return make(a.ax, a.o, a.s, axes[0], axes[1], Sl9Data.RE / (float(a.au) * AU_KM) / Imager.AS / scale, x, y)

func to_body(v: DVec3) -> DVec3:
	return DVec3.new(v.dot(ax[0]), v.dot(ax[1]), v.dot(ax[2]))

## Where the line of sight through pixel (px, py) meets the clouds: the body-frame point, or
## null off the disc.
func hit(px: float, py: float) -> DVec3:
	var a := (cx - px) / r_px
	var b := (cy - py) / r_px
	var p := e.scaled(a).add(n.scaled(b))
	var oz := o.z / Q
	var pz := p.z / Q
	var qa := o.x * o.x + o.y * o.y + oz * oz
	var qb := p.x * o.x + p.y * o.y + pz * oz
	var qc := p.x * p.x + p.y * p.y + pz * pz - 1.0
	var d := qb * qb - qa * qc
	if d < 0.0: return null
	return p.add(o.scaled((-qb + sqrt(d)) / qa))

## Outward unit normal at surface point `p`.
static func normal(p: DVec3) -> DVec3:
	return DVec3.new(p.x, p.y, p.z / (Q * Q)).normalized()

## [planetocentric latitude, east longitude] of a body-frame point, rad.
static func lat_lon(p: DVec3) -> Array:
	return [atan2(p.z, sqrt(p.x * p.x + p.y * p.y)), atan2(p.y, p.x)]

## The body-frame point `km` above the clouds at planetocentric latitude and east longitude (rad).
static func point(lat: float, lon: float, km := 0.0) -> DVec3:
	var c := cos(lat)
	var sl := sin(lat)
	var r := 1.0 / sqrt(c * c + sl * sl / (Q * Q))
	var p := DVec3.new(r * c * cos(lon), r * c * sin(lon), r * sl)
	return p if km == 0.0 else p.add(normal(p).scaled(km / Sl9Data.RE))

## Local east, north and up at a surface point.
static func local_axes(p: DVec3) -> Array:
	var up := normal(p)
	var east := DVec3.new(-p.y, p.x, 0.0).normalized()
	return [east, up.cross(east), up]

func px_of(p: DVec3) -> Vector2:
	return Vector2(cx - p.dot(e) * r_px, cy - p.dot(n) * r_px)

## Whether nothing of the planet stands between `p` and direction `d` (body axes).
static func clear(p: DVec3, d: DVec3) -> bool:
	var dz := d.z / Q
	var pz := p.z / Q
	var qa := d.x * d.x + d.y * d.y + dz * dz
	var qb := p.x * d.x + p.y * d.y + pz * dz
	if qb >= 0.0: return true
	return qb * qb - qa * (p.x * p.x + p.y * p.y + pz * pz - 1.0) < 0.0

func seen(p: DVec3) -> bool:
	return clear(p, o)

func sunlit(p: DVec3) -> bool:
	return clear(p, s)

## The height over (lat, lon) at which a point clears the planet toward `d`, km.
static func clear_height(lat: float, lon: float, d: DVec3) -> float:
	var lo := 0.0
	var hi := 30000.0
	if clear(point(lat, lon, 1.0), d): return 0.0
	for i in 40:
		var m := (lo + hi) * 0.5
		if clear(point(lat, lon, m), d): hi = m
		else: lo = m
	return hi
