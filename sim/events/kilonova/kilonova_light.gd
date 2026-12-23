class_name KilonovaLight
extends RefCounted

# The kilonova of 17 August 2017 for any telescope on any date (Transients): the published
# magnitudes where there are any, so a frame taken then finds it at its brightness.

## Hubble's and other wheels' names for bands near the table's.
const LIKE := {"U": "u", "R": "r", "I": "i", "Ks": "K", "y": "Y"}

static func transients(jd: float, band: String) -> Array:
	var t := KnData.days(jd)
	if t <= 0.0 or t > 60.0: return []
	var b := String(LIKE.get(band, band))
	if not KnData.LIGHT.has(b):
		# "F555W" is 555 nm.
		var nm := band.trim_prefix("F").to_int()
		b = KnData.nearest(nm if nm > 200 else 550.0)
	return [{"name": "AT 2017gfo", "dir": KnData.dir(), "m": KnData.mag(b, t), "teff": temperature(t)}]

## The colour it has: its published blackbody fits, joined up.
static func temperature(t: float) -> float:
	var f: Array = KnData.FITS
	if t <= f[0][0]: return f[0][1]
	for i in range(1, f.size()):
		if t < f[i][0]: return exp(lerpf(log(f[i - 1][1]), log(f[i][1]), (t - f[i - 1][0]) / (f[i][0] - f[i - 1][0])))
	return f[-1][1]
