class_name KilonovaLight
extends RefCounted

# The kilonova of 17 August 2017 for any telescope on any date (Transients): the published
# magnitudes where there are any, so a frame taken then finds it at its brightness.

## Its magnitudes are AB; a filter that counts from Vega gets them so.
static func transients(jd: float, row: Dictionary) -> Array:
	var t := KnData.days(jd)
	if t <= 0.0 or t > 60.0: return []
	var nm: float = float(row["lambda"]) * 1e9 if row.has("filter") else 550.0
	var b := String(row.get("band_name", ""))
	if not KnData.LIGHT.has(b): b = KnData.nearest(nm)
	var m := KnData.mag(b, t) - (0.0 if row.get("ab", false) else BandColour.ab_offset(nm))
	return [{"name": "AT 2017gfo", "dir": KnData.dir(), "m": m, "teff": temperature(t)}]

## The colour it has: its published blackbody fits, joined up.
static func temperature(t: float) -> float:
	var f: Array = KnData.FITS
	if t <= f[0][0]: return f[0][1]
	for i in range(1, f.size()):
		if t < f[i][0]: return exp(lerpf(log(f[i - 1][1]), log(f[i][1]), (t - f[i - 1][0]) / (f[i][0] - f[i - 1][0])))
	return f[-1][1]
