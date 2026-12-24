class_name Sl9Scars
extends RefCounted

# The impact sites' dark debris at one moment, as an optical depth at 890 nm over Jupiter's
# latitude and longitude: a core, a streak and a crescent toward the south-east, and the
# expanding rings. Every telescope and the drawn planet read this one model
# (shaders/events/sl9_scars.gdshaderinc is the same formula). docs/physics/sl9.md.

## The ejecta's axis, degrees north through east (Harrington & Deming 2001): south-east.
const AXIS := 145.0
const RING_SIGMA := 170.0     # km, estimate
const RING_TAU := 0.55        # estimate
## Mean drift of the sites, °/day east in System III: the South South Temperate Current's.
const DRIFT := 0.6
## Spreading: the half-length grows this much (°/day), and the wind's shear leans it. Estimates,
## set by the near-continuous belt seen two months later.
const SPREAD := 0.8
const SHEAR := 0.06
const KM_DEG := Sl9Data.R_SITE * PI / 180.0
## Floats per site in `pack`, four vec4 a site.
const STRIDE := 16
const MAX_SITES := 20

var n := 0
## Per site: lon, lat, age (s), outer | inner, core, core τ, crescent τ | ring radius, τ, second
## ring radius, τ | stretch, shear, streak τ, phase. Longitudes east, rad; lengths km.
var pack := PackedFloat32Array()
## The smeared belt of the following months, optical depth at its middle.
var belt := 0.0
var _rows: Array = []
var _axis := Vector2(sin(deg_to_rad(AXIS)), cos(deg_to_rad(AXIS)))

static func at(t: float) -> Sl9Scars:
	var s := Sl9Scars.new()
	s._build(t)
	return s

## Core optical depth against its first value, `d` days on: 3.2 → 2.1 in five weeks, 0.3 by
## June 1996 (the published 890 nm depths).
static func fade(d: float) -> float:
	return 0.55 * exp(-d / 45.0) + 0.45 * exp(-d / 440.0)

static func ring_radius(key: String, age: float) -> float:
	return Sl9Data.RING_R0 + float(Sl9Data.RING_SITES.get(key, 0.0)) + Sl9Data.RING_V * age

## The site's east longitude at clock `t`, rad.
static func longitude(f: Dictionary, t: float) -> float:
	return deg_to_rad(-float(f.lon_w) + DRIFT * maxf(t - float(f.t), 0.0) / 86400.0)

func _build(t: float) -> void:
	var days := t / 86400.0
	var spread := smoothstep(15.0, 75.0, days)
	belt = 0.8 * spread * fade(days)
	for k: String in Sl9Data.order():
		var f := Sl9Data.frag(k)
		var age: float = t - float(f.t)
		if age <= 20.0 or float(f.core) <= 0.0 or spread >= 1.0: continue
		var d := age / 86400.0
		var out: float = f.out
		var stretch := 1.0 + SPREAD * d / (out / (KM_DEG * cos(deg_to_rad(float(f.lat)))))
		var tau: Array = f.tau
		var keep := fade(d) * (1.0 - spread)
		var laid := smoothstep(350.0, 1500.0, age) * keep / stretch
		var seen := smoothstep(2400.0, 3600.0, age) * (1.0 - smoothstep(9500.0, 12500.0, age))
		pack.append_array([longitude(f, t), deg_to_rad(float(f.lat)), age, out,
			f.inn, f.core, tau[0] * smoothstep(20.0, 240.0, age) * keep / sqrt(stretch), tau[2] * laid,
			ring_radius(k, age), RING_TAU * seen if Sl9Data.RING_SITES.has(k) else 0.0,
			Sl9Data.RING2_R0 + Sl9Data.RING2_V * age, RING_TAU * 0.8 * seen if k in Sl9Data.RING2_SITES else 0.0,
			stretch, SHEAR * d, tau[1] * laid, float(f.lon_w) * 0.37])
		var reach := maxf(out, 6500.0 if seen > 0.0 else 0.0) * 1.05
		_rows.append([reach / Sl9Data.R_SITE, (reach * stretch + absf(SHEAR * d) * reach) / Sl9Data.R_SITE / cos(deg_to_rad(absf(float(f.lat)) + rad_to_deg(reach / Sl9Data.R_SITE)))])
		n += 1

## Optical depth at 890 nm, straight down, at planetocentric latitude and east longitude (rad).
func tau(lat: float, lon: float) -> float:
	var s := 0.0
	if belt > 0.0:
		var b := (lat + 0.768) / 0.095
		s = belt * exp(-0.5 * b * b)
	for i in n:
		var o := i * STRIDE
		var dlat := lat - pack[o + 1]
		var r: Array = _rows[i]
		if absf(dlat) > r[0]: continue
		var dlon := wrapf(lon - pack[o], -PI, PI)
		if absf(dlon) > r[1]: continue
		s += site_tau(o, dlon * Sl9Data.R_SITE * cos(lat - dlat * 0.5), dlat * Sl9Data.R_SITE)
	return s

## One site's depth `x` km east and `y` km north of it.
func site_tau(o: int, x: float, y: float) -> float:
	var stretch := pack[o + 12]
	var xs := (x - pack[o + 13] * y) / stretch
	var r := sqrt(xs * xs + y * y)
	var core := pack[o + 5]
	var q := r / core
	var s := pack[o + 6] * exp(-0.693 * q * q * q) if q < 3.0 else 0.0
	var u := xs * _axis.x + y * _axis.y
	var v := xs * _axis.y - y * _axis.x
	var inn := pack[o + 4]
	if pack[o + 14] > 0.0 and u > 0.0 and u < inn * 1.1:
		var c := v / (0.32 * core)
		s += pack[o + 14] * exp(-0.5 * c * c) * smoothstep(0.0, core, u) * (1.0 - smoothstep(core, inn * 1.1, u))
	if pack[o + 7] > 0.0 and r > inn * 0.88:
		var out := pack[o + 3]
		var phi := atan2(v, u)
		var p := pack[o + 15]
		var ray := 0.82 + 0.18 * sin(9.0 * phi + p) * sin(23.0 * phi - 2.0 * p)
		s += pack[o + 7] * smoothstep(-0.35, 0.5, u / r) * smoothstep(inn * 0.88, inn * 1.12, r) * (1.0 - smoothstep(inn + (out - inn) * 0.3, out, r)) * ray
	var rr := sqrt(x * x + y * y)
	if pack[o + 9] > 0.0:
		var g := (rr - pack[o + 8]) / RING_SIGMA
		s += pack[o + 9] * exp(-0.5 * g * g)
	if pack[o + 11] > 0.0:
		var g := (rr - pack[o + 10]) / RING_SIGMA
		s += pack[o + 11] * exp(-0.5 * g * g)
	return s
