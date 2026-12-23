class_name EhtArray
extends RefCounted

# The Event Horizon Telescope as it stood in April 2017: where the eight stations are, how
# sensitive each was, and the baselines a turning Earth shows to a source. Positions are
# table 2 of the EHT's paper II, sensitivities table 2 of paper III (docs/physics/vlbi.md).

const C := 299792458.0
const FREQ := 229.1e9          # Hz, the high band's centre
const BANDWIDTH := 4.0e9       # Hz, both bands
const ETA_Q := 0.88            # two-bit sampling
## M87's core, J2000 (paper II), and 3C 279, the calibrator it was alternated with.
const M87_RA := 187.70593083
const M87_DEC := 12.39112333
const C279_RA := 194.04652917
const C279_DEC := -5.78931111

## xyz: geocentric m. sefd: Jy in April 2017 as delivered, tsys: K, both at the campaign's
## median air. gain: how far off the a priori amplitude scale can be (1σ). loss: how much
## amplitude a drifting pointing costs (LMT's in the evening). min_el: deg.
const STATIONS := {
	"alma": {"name": "ALMA", "code": "AA", "place": "Chajnantor, Chile", "site": "chajnantor", "dish": "37 × 12 m, phased", "xyz": [2225061.3, -5440061.7, -2481681.2],
		"sefd": 74.0, "tsys": 76.0, "gain": 0.05, "loss": 0.02, "min_el": 20.0},
	"apex": {"name": "APEX", "code": "AP", "place": "Chajnantor, Chile", "site": "chajnantor", "dish": "12 m", "xyz": [2225039.5, -5441197.6, -2479303.4],
		"sefd": 4800.0, "tsys": 118.0, "gain": 0.055, "loss": 0.03, "min_el": 10.0},
	"pv": {"name": "IRAM 30 m", "code": "PV", "place": "Pico Veleta, Spain", "site": "picoveleta", "dish": "30 m", "xyz": [5088967.8, -301681.2, 3825012.2],
		"sefd": 6900.0, "tsys": 226.0, "gain": 0.05, "loss": 0.04, "min_el": 10.0},
	"lmt": {"name": "LMT", "code": "LM", "place": "Sierra Negra, Mexico", "site": "sierranegra", "dish": "32.5 m of 50 m", "xyz": [-768715.6, -5988507.1, 2063354.9],
		"sefd": 4500.0, "tsys": 371.0, "gain": 0.11, "loss": 0.35, "min_el": 10.0},
	"smt": {"name": "SMT", "code": "AZ", "place": "Mount Graham, Arizona", "site": "mtgraham", "dish": "10 m", "xyz": [-1828796.2, -5054406.8, 3427865.2],
		"sefd": 17100.0, "tsys": 291.0, "gain": 0.035, "loss": 0.03, "min_el": 10.0},
	"jcmt": {"name": "JCMT", "code": "JC", "place": "Mauna Kea, Hawaiʻi", "site": "maunakea", "dish": "15 m", "xyz": [-5464584.7, -2493001.2, 2150654.0],
		"sefd": 10500.0, "tsys": 345.0, "gain": 0.06, "loss": 0.03, "min_el": 10.0},
	"sma": {"name": "SMA", "code": "SM", "place": "Mauna Kea, Hawaiʻi", "site": "maunakea", "dish": "6 × 6 m, phased", "xyz": [-5464555.5, -2492928.0, 2150797.2],
		"sefd": 6400.0, "tsys": 285.0, "gain": 0.05, "loss": 0.03, "min_el": 10.0},
	"spt": {"name": "SPT", "code": "SP", "place": "South Pole", "site": "southpole", "dish": "6 m of 10 m", "xyz": [809.8, -816.9, -6359568.7],
		"sefd": 19300.0, "tsys": 118.0, "gain": 0.075, "loss": 0.03, "min_el": 10.0},
}
const ORDER := ["alma", "apex", "pv", "lmt", "smt", "jcmt", "sma", "spt"]
## Stations that share a mountain: their short baseline sees all of M87's light.
const TWINS := {"alma": "apex", "apex": "alma", "jcmt": "sma", "sma": "jcmt"}
## The median air of the five nights, zenith opacity at 1.3 mm (paper III table 1).
const TAU_REF := {"alma": 0.05, "apex": 0.05, "pv": 0.14, "lmt": 0.21, "smt": 0.21, "jcmt": 0.08, "sma": 0.08, "spt": 0.07}
## For the air's own noise: receiver and atmosphere temperatures (K, estimates).
const T_RX := 60.0
const T_AIR := 260.0
const X_REF := 1.5

static func station_at(site: String) -> Array:
	return ORDER.filter(func(k): return STATIONS[k].site == site)

## Earth at civil Julian date `jd`: {m: ITRS → GCRS (9 doubles, row-major)}, polar motion ignored.
static func earth(jd: float) -> PackedFloat64Array:
	var tt := EarthFrame.tt_of_civil(jd)
	var t := (tt - EarthFrame.J2000) / 36525.0
	var nut := EarthFrame.nutation(t)
	var m := EarthFrame.npb(t, nut)
	var th := EarthFrame.gast(EarthFrame.ut1_of_tt(tt), t, nut)
	var c := cos(th)
	var s := sin(th)
	# Transpose of npb times the rotation that carries Greenwich round.
	var out := PackedFloat64Array(); out.resize(9)
	for i in 3:
		var a := m[i]
		var b := m[3 + i]
		out[i * 3] = a * c + b * s
		out[i * 3 + 1] = -a * s + b * c
		out[i * 3 + 2] = m[6 + i]
	return out

static func geocentric(key: String) -> DVec3:
	return DVec3.from_array(STATIONS[key].xyz)

static func source(ra: float, dec: float) -> DVec3:
	return EarthFrame.radec_vec(deg_to_rad(ra), deg_to_rad(dec))

static func m87() -> DVec3:
	return source(M87_RA, M87_DEC)

## Geodetic zenith of a geocentric position (GRS80), as a unit vector in the same axes.
static func zenith(p: DVec3) -> DVec3:
	var e2 := 0.00669438002290
	var rho := sqrt(p.x * p.x + p.y * p.y)
	var lat := atan2(p.z, rho * (1.0 - e2))
	for i in 5:
		var nn := 6378137.0 / sqrt(1.0 - e2 * sin(lat) * sin(lat))
		lat = atan2(p.z + e2 * nn * sin(lat), rho)
	var lon := atan2(p.y, p.x)
	return DVec3.new(cos(lat) * cos(lon), cos(lat) * sin(lon), sin(lat))

## [azimuth, elevation] in degrees of J2000 direction `s` at a station, with earth()'s matrix.
static func azel(key: String, e: PackedFloat64Array, s: DVec3) -> Array:
	var z := zenith(geocentric(key))
	var d := EarthFrame.apply_t(e, s)
	var east := DVec3.new(-z.y, z.x, 0.0).normalized()
	var north := z.cross(east)
	return [fposmod(rad_to_deg(atan2(d.dot(east), d.dot(north))), 360.0), rad_to_deg(asin(clampf(d.dot(z), -1.0, 1.0)))]

## A station as the source sees it: [east, north] of Earth's centre on the sky and depth
## towards the source, in metres. A baseline's (u, v) is a difference of these over λ.
static func seen(p: DVec3, e: PackedFloat64Array, s: DVec3) -> PackedFloat64Array:
	var g := EarthFrame.apply(e, p)
	var ax := Imager.sky_axes(s)
	return PackedFloat64Array([g.dot(ax[0]), g.dot(ax[1]), g.dot(s)])

## System temperature relative to the campaign's median, for zenith opacity `tau` at `el` deg.
static func tsys_ratio(key: String, tau: float, el: float) -> float:
	var x := 1.0 / maxf(sin(deg_to_rad(el)), 0.05)
	return _tstar(tau * x) / _tstar(float(TAU_REF[key]) * X_REF)

static func _tstar(t: float) -> float:
	return exp(t) * (T_RX + T_AIR * (1.0 - exp(-t)))

## Noise on one component of a visibility (Jy) after `secs` coherent seconds.
static func noise(sefd_a: float, sefd_b: float, secs: float, bandwidth := BANDWIDTH) -> float:
	return sqrt(sefd_a * sefd_b / (2.0 * bandwidth * secs)) / ETA_Q
