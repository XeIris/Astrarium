class_name Terrain
extends RefCounted

# TERRAIN & SURFACE CLIMATE, the CPU half. The model is shader code in
# shaders/bodies/terrain.gdshaderinc (with its derivation). Here:
#   crust_threshold(land)    the fBm level leaving `land` of the sphere above sea
#                            level (the inverse normal CDF)
#   terrain_uniforms(opts)   defaults for the include's uniforms, per-body overridable
#   cloud_global_z(cover)    the probit offset that gives `cover` of the globe opaque
#                            cloud under the zonal climatology (cloud_climate.gdshaderinc)
#   INCLUDE / NOISE_INCLUDE  the include paths

const INCLUDE := "res://shaders/bodies/terrain.gdshaderinc"
const NOISE_INCLUDE := "res://shaders/bodies/terrain_noise.gdshaderinc"

## Seven octaves of value noise are near-normal (mean 0.4970, sd 0.1065), so the level
## is the inverse normal CDF and 29% land gives 29% land. Abramowitz & Stegun 26.2.23,
## |error| < 4.5e-4 in z.
static func crust_threshold(land: float) -> float:
	var q := 1.0 - minf(maxf(land, 0.002), 0.998)
	# rational approximation to the standard normal quantile
	var tail := minf(q, 1.0 - q)
	var t := sqrt(-2.0 * log(tail))
	var z := t - (2.515517 + 0.802853 * t + 0.010328 * t * t) / \
			(1.0 + 1.432788 * t + 0.189269 * t * t + 0.001308 * t * t * t)
	if q < 0.5:
		z = -z
	return 0.4970 + 0.1065 * z

## Defaults for the uniforms terrain.gdshaderinc declares. A preset can
## override any of them per body. Keys are camelCase option names; values are
## what the shader receives.
static func terrain_uniforms(opts: VisualOpts) -> Dictionary:
	return {
		"uPlateScale": float(U.nz(opts.plate_scale, 2.6)),
		"uLandRelief": float(U.nz(opts.land_relief, 3.2)),
		# `oceanDepth` is the sea's mean depth (Climate). The abyssal plain lies below that
		# by Earth's ratio, its 4.6 km to its 3.7 km mean.
		"uOceanDepth": float(U.nz(opts.ocean_depth, 3.7)) * 4.6 / 3.7,
		"uCrustT": crust_threshold(float(U.nz(opts.continent, 0.35))),
		"uMeanK": 288.0,
		"uTransport": float(U.nz(opts.transport, 0.42)),
		"uArid": float(U.nz(opts.arid, 0.0)),
	}

# A world's cover moves most frames, so a look that eases reads this table instead of running
# cloud_global_z's Newton solve. Probit z runs off to ±8 at 0 and 1 but is nearly linear in logit(cover).
const _COVER_N := 128
const _COVER_LOGIT := 9.0
static var _cover_z := PackedFloat32Array()

## cloud_global_z from a table. 0 and 1 stay exact: they draw nothing and everything.
static func cloud_z_table(cover: float) -> float:
	if cover <= 0.0: return -8.0
	if cover >= 1.0: return 8.0
	if _cover_z.is_empty():
		_cover_z.resize(_COVER_N + 1)
		for i in _COVER_N + 1:
			var logit: float = -_COVER_LOGIT + 2.0 * _COVER_LOGIT * i / _COVER_N
			_cover_z[i] = cloud_global_z(1.0 / (1.0 + exp(-logit)))
	var x: float = (clampf(log(cover / (1.0 - cover)), -_COVER_LOGIT, _COVER_LOGIT) + _COVER_LOGIT) / (2.0 * _COVER_LOGIT) * _COVER_N
	var i := mini(int(x), _COVER_N - 1)
	return lerpf(_cover_z[i], _cover_z[i + 1], x - i)

## shaders/common/cloud_climate.gdshaderinc's cloud_zonal_z: phi is latitude, itcz the
## ITCZ's latitude (rad).
static func cloud_zonal_z(phi: float, itcz := 0.0) -> float:
	var a := absf(phi)
	var i := (phi - itcz) / 0.14
	var s := (a - 0.45) / 0.17
	var k := (a - 1.0) / 0.22
	return 0.30 * exp(-i * i) - 0.50 * exp(-s * s) + 0.72 * exp(-k * k)

## Standard normal CDF (Abramowitz & Stegun 7.1.26 through erf, |error| < 1.5e-7).
static func normal_cdf(z: float) -> float:
	var x := absf(z) / sqrt(2.0)
	var t := 1.0 / (1.0 + 0.3275911 * x)
	var e := 1.0 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t \
		+ 0.254829592) * t * exp(-x * x)
	return 0.5 * (1.0 + (e if z >= 0.0 else -e))

const _ZONAL_N := 45
const _INV_SQRT_2 := 0.7071067811865476
const _INV_SQRT_2PI := 0.3989422804014327
static var _zonal_w := PackedFloat64Array()
static var _zonal_z := PackedFloat64Array()

static func _init_zonal_quad() -> void:
	if not _zonal_w.is_empty(): return
	# Filled locally and published weights last: a caller that sees weights sees finished nodes.
	var w := PackedFloat64Array()
	var z := PackedFloat64Array()
	w.resize(_ZONAL_N)
	z.resize(_ZONAL_N)
	var wsum := 0.0
	for i in _ZONAL_N:
		# cloud_zonal_z(phi, 0) and cos(phi) are even in phi, so the 90-point rule folds in half.
		var phi := (i + 0.5) * (PI / 90.0)
		var c := cos(phi)
		w[i] = c
		z[i] = cloud_zonal_z(phi)
		wsum += c
	for i in _ZONAL_N:
		w[i] /= wsum
	_zonal_z = z
	_zonal_w = w

## The global probit offset whose area-weighted mean of Φ(z + cloud_zonal_z) is
## `cover` (the world's cloudCover: its fraction under opaque cloud).
## Saturates at ±8 for 0 and 1.
static func cloud_global_z(cover: float) -> float:
	if cover <= 0.0: return -8.0
	if cover >= 1.0: return 8.0
	_init_zonal_quad()
	var lo := -8.0
	var hi := 8.0
	var z := clampf(0.626 * log(cover / (1.0 - cover)), -7.5, 7.5)
	for _it in 24:
		var s := 0.0
		var ds := 0.0
		for i in _ZONAL_N:
			var u := z + _zonal_z[i]
			var x := absf(u) * _INV_SQRT_2
			var t := 1.0 / (1.0 + 0.3275911 * x)
			var ex := exp(-x * x)
			var e := 1.0 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t \
				+ 0.254829592) * t * ex
			var w := _zonal_w[i]
			s += w * (0.5 * (1.0 + (e if u >= 0.0 else -e)))
			ds += w * ex
		var err := s - cover
		if err < 0.0: lo = z
		else: hi = z
		if absf(err) < 1e-13 or hi - lo < 1e-11: return z
		var df := ds * _INV_SQRT_2PI
		var zn := z - err / df if df > 1e-15 else 0.5 * (lo + hi)
		z = zn if (zn > lo and zn < hi) else 0.5 * (lo + hi)
	return 0.5 * (lo + hi)
