class_name GwDetector
extends RefCounted

# The interferometers as antennas: where they are, which way their arms point, and what a
# wave from any direction does to them (antenna patterns, arrival times). Earth's rotation is
# EarthFrame's, so directions are J2000 vectors (EarthFrame.radec_vec). Times are UTC Julian
# dates. Constants: LIGO algorithm library; docs/physics/gravitational-waves.md.

const C := 299792458.0

## Vertex (m) and arm directions in Earth-fixed axes (X through Greenwich, Z north); azimuths of
## the arms from north through east; geodetic position. `col` is the collaboration's colour.
const DET := {
	"H1": {"name": "LIGO Hanford", "site": "hanford", "km": 4.0, "lat": 46.455147, "lon": -119.407657, "h": 142.554, "az": [324.0006, 234.0006],
		"r": [-2.16141492636e6, -3.83469517889e6, 4.60035022664e6],
		"x": [-0.22389266154, 0.79983062746, 0.55690487831], "y": [-0.91397818574, 0.02609403989, -0.40492342125], "col": Color(0.95, 0.36, 0.28)},
	"L1": {"name": "LIGO Livingston", "site": "livingston", "km": 4.0, "lat": 30.562894, "lon": -90.774240, "h": -6.574, "az": [252.2835, 162.2835],
		"r": [-7.42760447238e4, -5.49628371971e6, 3.22425701744e6],
		"x": [-0.95457412153, -0.14158077340, -0.26218911324], "y": [0.29774156894, -0.48791033647, -0.82054461286], "col": Color(0.36, 0.68, 1.0)},
	"V1": {"name": "Virgo", "site": "cascina", "km": 3.0, "lat": 43.631414, "lon": 10.504497, "h": 51.884, "az": [19.4326, 289.4326],
		"r": [4.54637409900e6, 8.42989697626e5, 4.37857696241e6],
		"x": [-0.70045821479, 0.20848948619, 0.68256166277], "y": [-0.05379255368, -0.96908180549, 0.24080451708], "col": Color(0.76, 0.6, 1.0)},
}

## Row-major rotation taking Earth-fixed axes to J2000 ones at `jd` (UTC).
static func frame(jd: float) -> PackedFloat64Array:
	var tt := EarthFrame.tt_of_civil(jd)
	var t := (tt - EarthFrame.J2000) / 36525.0
	var nut := EarthFrame.nutation(t)
	var th := EarthFrame.gast(EarthFrame.ut1_of_tt(tt), t, nut)
	var m := EarthFrame.npb(t, nut)
	var c := cos(th)
	var s := sin(th)
	# npbᵀ · Rz(−θ)
	var out := PackedFloat64Array()
	out.resize(9)
	for i in 3:
		out[i * 3] = m[i] * c + m[3 + i] * s
		out[i * 3 + 1] = -m[i] * s + m[3 + i] * c
		out[i * 3 + 2] = m[6 + i]
	return out

static func _turn(f: PackedFloat64Array, v: Array) -> DVec3:
	var x: float = v[0]
	var y: float = v[1]
	var z: float = v[2]
	return DVec3.new(f[0] * x + f[1] * y + f[2] * z, f[3] * x + f[4] * y + f[5] * z, f[6] * x + f[7] * y + f[8] * z)

## The detector in J2000 axes at a frame(): {r (light seconds from the geocentre), x, y (arm
## unit vectors), d (response tensor xx yy zz xy xz yz)}. Reuse it: Earth turns 0.004° a second.
static func placed(key: String, f: PackedFloat64Array) -> Dictionary:
	var row: Dictionary = DET[key]
	var x := _turn(f, row.x)
	var y := _turn(f, row.y)
	return {"r": _turn(f, row.r).scaled(1.0 / C), "x": x, "y": y, "d": PackedFloat64Array([
		0.5 * (x.x * x.x - y.x * y.x), 0.5 * (x.y * x.y - y.y * y.y), 0.5 * (x.z * x.z - y.z * y.z),
		0.5 * (x.x * x.y - y.x * y.y), 0.5 * (x.x * x.z - y.x * y.z), 0.5 * (x.y * x.z - y.y * y.z)])}

## [F₊, F×] for a source in direction `n` (J2000 unit vector) with polarisation angle `psi`.
static func pattern(p: Dictionary, n: DVec3, psi: float) -> Array:
	# u southward and v eastward on the sky (bilby's convention).
	var s := sqrt(maxf(n.x * n.x + n.y * n.y, 1e-30))
	var cp := n.x / s
	var sp := n.y / s
	var ux := cp * n.z
	var uy := sp * n.z
	var uz := -s
	var c := cos(psi)
	var e := sin(psi)
	var mx := -ux * e + sp * c
	var my := -uy * e - cp * c
	var mz := -uz * e
	var nx := -ux * c - sp * e
	var ny := -uy * c + cp * e
	var nz := -uz * c
	var d: PackedFloat64Array = p.d
	var fp := d[0] * (mx * mx - nx * nx) + d[1] * (my * my - ny * ny) + d[2] * (mz * mz - nz * nz) \
		+ 2.0 * (d[3] * (mx * my - nx * ny) + d[4] * (mx * mz - nx * nz) + d[5] * (my * mz - ny * nz))
	var fx := 2.0 * (d[0] * mx * nx + d[1] * my * ny + d[2] * mz * nz + d[3] * (mx * ny + my * nx) + d[4] * (mx * nz + mz * nx) + d[5] * (my * nz + mz * ny))
	return [fp, fx]

## Seconds by which the wave reaches the detector after the geocentre (negative: before).
static func delay(p: Dictionary, n: DVec3) -> float:
	return -(p.r as DVec3).dot(n)

## [F₊, F×, delay] in one call, for a direction, polarisation and UTC Julian date.
static func response(key: String, n: DVec3, psi: float, jd: float) -> Array:
	var p := placed(key, frame(jd))
	var f := pattern(p, n, psi)
	return [f[0], f[1], delay(p, n)]

## Arrival at `a` minus arrival at `b` (s).
static func between(a: String, b: String, n: DVec3, jd: float) -> float:
	var f := frame(jd)
	return delay(placed(a, f), n) - delay(placed(b, f), n)

## Straight-line light time between two sites (s).
static func baseline(a: String, b: String) -> float:
	return DVec3.from_array(DET[a].r).sub(DVec3.from_array(DET[b].r)).length() / C

## The circle of directions giving `dt` = t_a − t_b at `jd`: {axis (J2000 unit vector), half (rad)}, or
## {} when no direction can.
static func ring(a: String, b: String, dt: float, jd: float) -> Dictionary:
	var f := frame(jd)
	var v: DVec3 = (placed(b, f).r as DVec3).sub(placed(a, f).r)
	var k := dt / v.length()
	if absf(k) > 1.0: return {}
	return {"axis": v.normalized(), "half": acos(k)}

## Response to the best direction and inclination averaged away: √((F₊(1+c²)/2)² + (F×c)²).
static func effective(f: Array, cosi: float) -> float:
	return sqrt(pow(f[0] * 0.5 * (1.0 + cosi * cosi), 2.0) + pow(f[1] * cosi, 2.0))

## GPS seconds of a UTC Julian date and back: whole days are exact, the rest in the seconds.
static func gps(day: float, sec: float) -> float:
	return (day - 2444244.5) * 86400.0 + sec + TimeScales.tai_minus_utc(day) - 19.0
