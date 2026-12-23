class_name M87Image
extends RefCounted

# M87* at 1.3 mm, ray traced: light from a thin disc in the hole's equator, beamed and
# redshifted by its flow, with every image of it that the hole bends towards us. Geometry,
# redshift and photon ring are computed. The emission's profile with radius is tuned to the
# published ring, and the 2017 patch to the published bright side (docs/physics/vlbi.md).
# Maps are square, north up and east left: column i from the left, row j from the top.

const UAS := PI / 648000.0 / 1e6
const MASS := 6.5e9            # M☉, Event Horizon Telescope Collaboration 2019, paper VI
const DIST := 16.8             # Mpc
const SPIN := 0.9375
const INC := 163.0             # deg; the spin points away from us, the near jet is at 17°
const SPIN_PA := 108.0         # deg east of north: opposite the jet's 288° (paper V)
const FLUX := 0.66             # Jy, the compact flux (paper IV)
const EXTENDED := 0.55         # Jy, the jet that only the baselines inside a site see
## The emissivity ln-normal in radius: peak (GM/c²) and width in ln r.
const R_PEAK := 3.8
const R_WIDTH := 0.34
const KEPLER := 0.5            # the flow, halfway from free fall to Keplerian
const LATER := 2.0 / 3.0       # weight of every image after the first (Chael et al. 2021)
const N := 128
const PIXEL := 1.0             # µas
## The patch: [day of April 2017, strength, azimuth in the disc (deg)]. Between nights it is
## interpolated; outside them the disc is smooth.
const PATCH := [[5.0, 0.55, -4.0], [6.0, 0.55, -4.0], [10.0, 0.45, -20.0], [11.0, 0.45, -20.0]]

static var _basis := {}

## GM/(c²D) in µas.
static func theta_g(mass := MASS, dist := DIST) -> float:
	return 1476.625 * mass / (dist * 3.0856776e22) / UAS

static func emissivity(r: float, peak := R_PEAK, width := R_WIDTH) -> float:
	var x := log(r / peak) / width
	return exp(-0.5 * x * x)

## (alpha, beta) in units of M at `east`, `north` µas from the hole.
static func to_plane(east: float, north: float, tg: float) -> Vector2:
	var p := deg_to_rad(SPIN_PA)
	return Vector2(-east * cos(p) + north * sin(p), east * sin(p) + north * cos(p)) / tg

## The images the nights are made of, {c0, c1, s1} in units of the smooth disc's total: the
## disc, and the same weighted by the cosine and sine of the azimuth where the light left it.
## `model` may replace n, pixel, tg, spin, inc, peak, width and kepler.
static func basis(model := {}) -> Dictionary:
	if model.is_empty() and not _basis.is_empty(): return _basis
	var m := {"n": N, "pixel": PIXEL, "tg": theta_g(), "spin": SPIN, "inc": INC, "peak": R_PEAK, "width": R_WIDTH, "kepler": KEPLER}
	m.merge(model, true)
	var rows := []
	rows.resize(m.n)
	var id := WorkerThreadPool.add_group_task(func(j: int): rows[j] = _row(m, j), m.n, -1, true, "M87 ray trace")
	WorkerThreadPool.wait_for_group_task_completion(id)
	var out := {"n": m.n, "pixel": m.pixel}
	var total := 0.0
	for r: Array in rows:
		for v in (r[0] as PackedFloat64Array): total += v
	for k in 3:
		var a := PackedFloat64Array()
		for r: Array in rows: a.append_array(r[k])
		for i in a.size(): a[i] /= total
		out[["c0", "c1", "s1"][k]] = a
	if model.is_empty(): _basis = out
	return out

static func _row(m: Dictionary, j: int) -> Array:
	var n: int = m.n
	var px: float = m.pixel
	var tg: float = m.tg
	var inc := deg_to_rad(m.inc)
	var c0 := PackedFloat64Array(); c0.resize(n)
	var c1 := PackedFloat64Array(); c1.resize(n)
	var s1 := PackedFloat64Array(); s1.resize(n)
	for i in n:
		var east: float = -(i + 0.5 - n * 0.5) * px
		var north: float = -(j + 0.5 - n * 0.5) * px
		var b := sqrt(east * east + north * north) / tg
		# The photon ring is thinner than a pixel: more rays where it can be.
		var ss := 4 if b > 3.5 and b < 7.5 else 2
		for q in ss:
			for p in ss:
				var at := to_plane(east + ((p + 0.5) / ss - 0.5) * px, north + ((q + 0.5) / ss - 0.5) * px, tg)
				var f := 1.0
				for h: Array in KerrRay.crossings(m.spin, inc, at.x, at.y):
					var e: float = f * emissivity(h[0], m.peak, m.width) / (ss * ss)
					f = LATER
					if e < 1e-7: continue
					e *= pow(KerrRay.redshift(m.spin, h, m.kepler), 3.0)
					c0[i] += e
					c1[i] += e * cos(h[1])
					s1[i] += e * sin(h[1])
	return [c0, c1, s1]

## The patch on `day` of April 2017 (UTC, a fraction allowed): [strength, azimuth (rad)].
static func patch(day: float) -> Array:
	if day < 4.0 or day > 15.0: return [0.0, 0.0]
	var i := 0
	while i < PATCH.size() - 2 and day > float(PATCH[i + 1][0]): i += 1
	var f := clampf((day - float(PATCH[i][0])) / (float(PATCH[i + 1][0]) - float(PATCH[i][0])), 0.0, 1.0)
	return [lerpf(PATCH[i][1], PATCH[i + 1][1], f), deg_to_rad(lerpf(PATCH[i][2], PATCH[i + 1][2], f))]

## The image in Jy per pixel, summing to `flux`.
static func image(strength: float, azimuth: float, flux := FLUX, b := {}) -> PackedFloat64Array:
	if b.is_empty(): b = basis()
	var c0: PackedFloat64Array = b.c0
	var c1: PackedFloat64Array = b.c1
	var s1: PackedFloat64Array = b.s1
	var ec := strength * cos(azimuth)
	var es := strength * sin(azimuth)
	var out := PackedFloat64Array(); out.resize(c0.size())
	var sum := 0.0
	for i in c0.size():
		out[i] = c0[i] + ec * c1[i] + es * s1[i]
		sum += out[i]
	for i in out.size(): out[i] *= flux / sum
	return out

static func on_day(day: float) -> PackedFloat64Array:
	var p := patch(day)
	return image(p[0], p[1])
