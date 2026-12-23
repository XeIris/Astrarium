class_name EclipseSky
extends RefCounted

# The Moon in front of the Sun, as the air and the ground feel it: how much sunlight is left at any
# point near the observer, for the sky's march (sky_dome.gdshader, sky_lut.glsl) and the site's light.
# The shadow is geometry: a point q metres away sees the Moon shifted by q/D against the Sun, so
# one table of the light left against the separation serves the whole sky. Derivation and the Monte
# Carlo the constants come from: docs/physics/eclipses.md#the-sky-in-the-shadow.

const N := 128
## How far scattered light carries, m, for the R, G, B primaries, and the rings it is averaged over:
## spaced in ratio, so 1/r² against the ring's area leaves each ring e^(−r/Λ).
const REACH := [137e3, 118e3, 102e3]
const RINGS := [5.096e3, 14.704e3, 42.426e3, 122.417e3, 353.222e3]
const SPOKES := 6
## The height most of the zenith's light comes from, m, and the share scattered once.
const ZENITH_H := 8000.0
const ZENITH_ONCE := 0.68
## The ground's skylight against the zenith's, with the bright ring round the horizon (the Monte Carlo's sky, over the
## cosine).
const GROUND := 1.7

## Whether any of the Sun is covered from within the sky's view.
var on := false
## The Moon's centre from the Sun's in Sun radii, site axes (LocalView's: x, up, north), and its radius.
var off := Vector3.ZERO
var k := 1.0
var sep := 0.0
var rs := 0.00465        # the Sun's angular radius, rad
## Sun radii the Moon shifts by per metre across the line of sight.
var per_m := 0.0
var sun := Vector3.UP
## The Sun's light left at the eye, and at the zenith's sky against the day's.
var left := Color(1, 1, 1)
var zenith := 1.0
var _k_tab := -1.0
var _tab := PackedFloat32Array()
var _tex: ImageTexture = null

## `s` and `m`: the Sun and Moon from the eye, metres, in the site's axes, doubles.
func update(s: DVec3, m: DVec3) -> void:
	var sn := s.normalized()
	var mn := m.normalized()
	rs = asin(SolarEclipse.SUN_M / s.length())
	var rm := asin(SolarEclipse.MOON_M / m.length())
	var d := mn.sub(sn).scaled(1.0 / rs)
	sep = d.length()
	sun = sn.to_v3()
	off = d.to_v3()
	k = rm / rs
	per_m = 1.0 / (m.length() * rs)
	# Past this the penumbra is beyond the farthest air on the horizon.
	on = sep < 1.0 + k + 1.2e6 * per_m
	if not on:
		clear()
		return
	# The table runs between the contacts, so its shape changes far slower than they do.
	if absf(k - _k_tab) > maxf(2e-4, 0.03 * absf(k - 1.0)): _table()
	left = light(sep)
	var up := Vector3.UP * ZENITH_H
	zenith = clampf(ZENITH_ONCE * light(_sep_at(up)).g + (1.0 - ZENITH_ONCE) * diffuse(up).g, 1e-6, 1.0)

func _sep_at(q: Vector3) -> float:
	return (off - (q - sun * q.dot(sun)) * per_m).length()

## The separation the table starts from, Sun radii. Inside its inner contacts a larger Moon leaves nothing, but a smaller one
## leaves a ring whose light changes as it crosses, because the Sun's edge is dimmer than its middle.
func _least() -> float:
	return maxf(k - 1.0, 0.0)

## The Sun's light left at separation `x` Sun radii, per primary.
func light(x: float) -> Color:
	var a := _least()
	var u := sqrt(clampf((x - a) / (1.0 + k - a), 0.0, 1.0)) * (N - 1)
	var i := mini(int(u), N - 2)
	var f := u - i
	return Color(lerpf(_tab[i * 4], _tab[i * 4 + 4], f), lerpf(_tab[i * 4 + 1], _tab[i * 4 + 5], f), lerpf(_tab[i * 4 + 2], _tab[i * 4 + 6], f))

## The same averaged over the air round a point `q` m from the eye, which lights it at second hand.
func diffuse(q: Vector3) -> Color:
	var out := Color(0, 0, 0)
	var sum := Color(0, 0, 0)
	for r: float in RINGS:
		var w := Color(exp(-r / REACH[0]), exp(-r / REACH[1]), exp(-r / REACH[2]))
		var ring := Color(0, 0, 0)
		for j in SPOKES:
			var a := (j + 0.5) * TAU / SPOKES
			ring += light(_sep_at(q + Vector3(cos(a), 0.0, sin(a)) * r))
		out += ring * w
		sum += w * SPOKES
	return Color(out.r / sum.r, out.g / sum.g, out.b / sum.b)

## The limb-darkened Sun's light left with a Moon of `k` Sun radii `x` off its centre, per primary.
static func uncovered(kk: float, x: float, ld: Array, steps := 48) -> Color:
	var seen := Color(0, 0, 0)
	var all := Color(0, 0, 0)
	# In μ, where the darkening is smooth and the limb is well sampled.
	for i in steps:
		var mu := (i + 0.5) / steps
		var r := sqrt(1.0 - mu * mu)
		var e := 1.0 - mu
		var c := Color(1.0 - ld[0] * e - ld[3] * e * e, 1.0 - ld[1] * e - ld[4] * e * e, 1.0 - ld[2] * e - ld[5] * e * e) * mu
		var cov := 0.0
		if x + r <= kk: cov = 1.0
		elif absf(x - r) < kk: cov = acos(clampf((r * r + x * x - kk * kk) / maxf(2.0 * r * x, 1e-12), -1.0, 1.0)) / PI
		all += c
		seen += c * (1.0 - cov)
	return Color(seen.r / all.r, seen.g / all.g, seen.b / all.b)

## The Sun's quadratic limb darkening [a_R, a_G, a_B, b_R, b_G, b_B].
static func coefficients() -> Array:
	var t: Array = LimbDark.TABLE
	for i in t.size() - 1:
		if float(t[i + 1][0]) < 5772.0: continue
		var f: float = (5772.0 - float(t[i][0])) / (float(t[i + 1][0]) - float(t[i][0]))
		return range(1, 7).map(func(j: int) -> float: return lerpf(t[i][j], t[i + 1][j], f))
	return []

func _table() -> void:
	_k_tab = k
	_tab.resize(N * 4)
	var a := _least()
	var ld := coefficients()
	for i in N:
		var u := i / float(N - 1)
		var c := uncovered(k, a + (1.0 + k - a) * u * u, ld)
		if i == N - 1: c = Color(1, 1, 1)
		_tab[i * 4] = c.r; _tab[i * 4 + 1] = c.g; _tab[i * 4 + 2] = c.b; _tab[i * 4 + 3] = 1.0
	var img := Image.create_from_data(N, 1, false, Image.FORMAT_RGBAF, _tab.to_byte_array())
	if _tex == null: _tex = ImageTexture.create_from_image(img)
	else: _tex.update(img)

## Hand the shadow to the sky dome's material.
func apply(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("uEclipse", 1.0 if on else 0.0)
	if not on: return
	mat.set_shader_parameter("uEclOff", off)
	mat.set_shader_parameter("uEclScale", Vector3(_least(), 1.0 + k, per_m))
	mat.set_shader_parameter("uEclTab", _tex)

## No eclipse.
func clear() -> void:
	on = false
	left = Color(1, 1, 1)
	zenith = 1.0
