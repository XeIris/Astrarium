class_name ApparentPlace
extends RefCounted

# Where a telescope meets a star's light: bent by the Sun, aberrated by the Earth's motion, lifted by the
# air. Directions are GCRS unit vectors. docs/physics/eclipses.md#the-stars-beside-the-sun.

## GM☉/c², m.
const SUN_M := 1476.6250
const AU_M := 1.495978707e11
const C_AU_DAY := 173.144632674
## The bending at the Sun's edge for γ = 1, ″: 4GM/(c²R☉).
const LIMB := 4.0 * SUN_M / 6.957e8 * 206264.806

## `n` as seen from `sun` (m, observer to Sun): (1+γ)·GM/(c²r)·cot(χ/2) away from it. γ = 1 in general
## relativity; γ = 0 leaves Newton's half.
static func bend(n: DVec3, sun: DVec3, gamma := 1.0) -> DVec3:
	var r := sun.length()
	var s := sun.scaled(1.0 / r)
	var c := n.dot(s)
	if 1.0 - c < 1e-12: return n
	return n.add(n.scaled(c).sub(s).scaled((1.0 + gamma) * SUN_M / r / (1.0 - c))).normalized()

## The Earth's velocity round the Sun over that of light, GCRS.
static func earth_beta(tt: float) -> DVec3:
	var h := 0.05
	var a := EarthFrame.from_scene(SolarTheory.position(tt - h))
	var b := EarthFrame.from_scene(SolarTheory.position(tt + h))
	return a.sub(b).scaled(1.0 / (2.0 * h * C_AU_DAY))

static func aberrate(n: DVec3, beta: DVec3) -> DVec3:
	var g := sqrt(1.0 - beta.length_sq())
	var nb := n.dot(beta)
	return n.scaled(g).add(beta.scaled(1.0 + nb / (1.0 + g))).normalized()

## Raised toward `up` by the air: Smart's two-term refraction for blue light, `hpa` and `celsius` at the ground.
## Good to a few hundredths of an arcsecond in the difference across a plate above 20°.
static func refract(n: DVec3, up: DVec3, hpa := 1010.0, celsius := 10.0) -> DVec3:
	var c := n.dot(up)
	if c < 0.05: return n
	var side := n.sub(up.scaled(c))
	var s := side.length()
	if s < 1e-9: return n
	var t := s / c
	var r := (59.1 * t - 0.068 * t * t * t) * hpa / 1010.0 * 283.0 / (273.0 + celsius) / 206264.806
	return n.scaled(cos(r)).add(up.scaled(s).sub(side.scaled(c / s)).scaled(sin(r))).normalized()
