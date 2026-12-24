class_name LunarLimb
extends RefCounted

# The Moon's edge as a place on Earth sees it: for each direction round the disc, how far its
# mountains stand above or its valleys fall below the mean circle, from LOLA's measured heights
# (PlanetElevation) at the libration of the moment. The last sunlight of an eclipse comes through
# the valleys: Baily's beads. The grid's quarter degree is 7.6 km, a median, so a real peak's last
# few hundred metres are smoothed away (docs/physics/eclipses.md#the-moons-edge).

const N := 720
## How far round the edge the horizon can be, rad, and the step across it.
const DEEP := 0.075
const STEP := 0.0045

## The limb's radius over the mean circle's, less 1, from celestial north through east.
var edge := PackedFloat32Array()
var texture: ImageTexture = null

## `m`: the Moon from the eye (GCRS, m) at TDB `tdb`. On the main thread, for the elevation grid.
static func seen(m: DVec3, tdb: float) -> LunarLimb:
	var out := LunarLimb.new()
	out.edge.resize(N)
	var relief := PlanetElevation.of("Moon")
	if relief != null:
		var ax := PlanetDisc.axes("Moon", tdb)
		var d := m.length()
		var to_eye := m.scaled(-1.0 / d)
		var axes := sky_axes(m)
		var edge := out.edge
		U.share(8, func(part: int) -> void:
			for i in range(part * N / 8, (part + 1) * N / 8):
				edge[i] = _horizon(relief, ax, to_eye, axes, d, TAU * i / N), "the Moon's edge")
		out.edge = edge
	out.texture = ImageTexture.create_from_image(Image.create_from_data(N, 1, false, Image.FORMAT_RF, out.edge.to_byte_array()))
	return out

## Celestial north and east on the sky at direction `v` (GCRS).
static func sky_axes(v: DVec3) -> Array[DVec3]:
	var u := v.normalized()
	var e := DVec3.new(0, 0, 1).cross(u).normalized()
	return [u.cross(e), e]

static func _horizon(relief: PlanetElevation, ax: Array, to_eye: DVec3, axes: Array[DVec3], d: float, a: float) -> float:
	var t := axes[0].scaled(cos(a)).add(axes[1].scaled(sin(a)))
	# The body-fixed components of the two directions the great circle turns between.
	var up := PackedFloat64Array([to_eye.dot(ax[0]), to_eye.dot(ax[1]), to_eye.dot(ax[2])])
	var side := PackedFloat64Array([t.dot(ax[0]), t.dot(ax[1]), t.dot(ax[2])])
	var r0 := SolarEclipse.MOON_M
	var mid := acos(r0 / d)
	var best := 0.0
	var psi := mid - DEEP
	while psi < mid + DEEP:
		var c := cos(psi)
		var s := sin(psi)
		var z := up[2] * c + side[2] * s
		var r := r0 + relief.at(asin(clampf(z, -1.0, 1.0)), atan2(up[1] * c + side[1] * s, up[0] * c + side[0] * s))
		best = maxf(best, r * s / (d - r * c))
		psi += STEP
	return atan(best) / asin(r0 / d) - 1.0

## At position angle `a`, rad from celestial north through east.
func at(a: float) -> float:
	var f := fposmod(a / TAU, 1.0) * N
	var i := int(f) % N
	return lerpf(edge[i], edge[(i + 1) % N], f - floorf(f))
