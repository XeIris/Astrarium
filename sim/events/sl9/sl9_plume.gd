class_name Sl9Plume
extends RefCounted

# One impact's plume: debris thrown out in an instant, every grain on its own parabola, so the
# cloud at time t is the launch velocities spread out: v = (x + ½ g t²) / t. Speeds follow
# Harrington & Deming (2001): dm/dv ∝ v^1.55 up to the top speed, inside a cone of 75° about an
# axis tipped 30° to the south-east. Local axes x east, y north, z up, km. docs/physics/sl9.md.

const ALPHA := 1.55
const CONE := 75.0
const TILT := 30.0
const ENTRY_V := 60.0        # km/s
const ENTRY_COS := 0.7071    # 45° from the vertical
## The fireball: 7 km across at first, 8,000 K (Galileo's G), growing 2.55 km/s and cooling
## as diameter^−0.6, which reproduces the photopolarimeter's two-second rise and ten-second peak.
const FB_D := 7.0
const FB_T := 8000.0
const FB_GROW := 2.55
const LAST := 1300.0
## What the methane above a fireball lets through at 889 nm: set so that N's flash comes to the published 4 % of
## Jupiter's light there. K, about twice N in the published frames, then comes to 11 %.
const METHANE := 0.33

static func speed(top_km: float) -> float:
	return sqrt(2.0 * Sl9Data.G_JUP * top_km)

## The top of the plume above the clouds, km, `t` seconds after the impact.
static func top(top_km: float, t: float) -> float:
	return maxf(speed(top_km) * t - 0.5 * Sl9Data.G_JUP * t * t, 0.0) if t > 0.0 else 0.0

static func axis() -> DVec3:
	var s := sin(deg_to_rad(TILT))
	var a := deg_to_rad(Sl9Scars.AXIS)
	return DVec3.new(s * sin(a), s * cos(a), cos(deg_to_rad(TILT)))

## The hot light: {z (km up), temp (K), d (km across)}, or {} when there is none. Before the
## impact it is the fragment's own trail through the upper air.
static func glow(f: Dictionary, t: float) -> Dictionary:
	if f.lost: return {}
	var k: float = f.flash
	if t < 0.0:
		var z := -t * ENTRY_V * ENTRY_COS
		if z > 250.0: return {}
		return {"z": z, "temp": FB_T, "d": FB_D * k * exp(-z / 90.0)}
	if t > 200.0: return {}
	var grown := FB_D + FB_GROW * t
	return {"z": 0.5 * speed(float(f.top)) * t, "temp": FB_T * pow(grown / FB_D, -0.6), "d": grown * k}

## Photons/s/cm²/Å at `dist_km` from a glowing disc `d` km across at `temp` K, wavelength `lam` (m).
static func photon_flux(temp: float, d: float, dist_km: float, lam: float) -> float:
	var x := 0.0143877 / (lam * temp)
	if x > 60.0: return 0.0
	# 2c/λ⁴ in photons/s/m²/sr/m, times the disc's solid angle; /1e4 cm², /1e10 Å.
	return 2.0 * 299792458.0 / pow(lam, 4.0) / (exp(x) - 1.0) * PI * 0.25 * d * d / (dist_km * dist_km) * 1e-14

## Column of sunlit and of all debris along a line of sight, optical depths: the line passes
## local point `p` along unit `o` (km); `lit(point)` and `front(point)` say what the Sun and the
## observer reach. `tau0` is the depth through the middle at the top of the flight.
static func column(vm: float, t: float, tau0: float, ax: DVec3, p: DVec3, o: DVec3, lit: Callable, steps := 18) -> Array:
	var drop := 0.5 * Sl9Data.G_JUP * t * t
	var big := vm * t
	var pz := p.z + drop
	var b := p.x * o.x + p.y * o.y + pz * o.z
	var c := p.x * p.x + p.y * p.y + pz * pz - big * big
	var disc := b * b - c
	if disc <= 0.0: return [0.0, 0.0]
	var half := sqrt(disc)
	var ds := 2.0 * half / steps
	var rise := vm / Sl9Data.G_JUP
	# Homologous: the depth falls as the area grows.
	var k := tau0 * pow(rise / t, 2.0) / (2.0 * big) * ds
	var cone := cos(deg_to_rad(CONE))
	var all := 0.0
	var sun := 0.0
	for i in steps:
		var s := -b - half + (i + 0.5) * ds
		var x := p.x + o.x * s
		var y := p.y + o.y * s
		var z := pz + o.z * s
		if z - drop + (x * x + y * y) / (2.0 * Sl9Data.R_SITE) < 0.0: continue
		var r := sqrt(x * x + y * y + z * z)
		var cosa := (x * ax.x + y * ax.y + z * ax.z) / maxf(r, 1e-6)
		if cosa < cone: continue
		var rho := k * pow(maxf(r / big, 0.12), ALPHA - 2.0) * smoothstep(cone, cone + 0.12, cosa)
		var seen: int = lit.call(x, y, z - drop)
		if seen & 1:
			all += rho
			if seen & 2: sun += rho
	return [sun, all]
