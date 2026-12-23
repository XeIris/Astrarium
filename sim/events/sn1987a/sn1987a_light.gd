class_name Sn1987aLight
extends RefCounted

# SN 1987A for any telescope and the naked eye (Transients): the published light curve, and
# the star Sk −69 202 at the same place before it.

static func transients(jd: float, row: Dictionary) -> Array:
	var days := jd - SnData.BURST_JD
	var mags := {}
	for k: String in SnData.BANDS: mags[k] = SnData.mag(k, days)
	return [{"name": "SN 1987A" if days > 0.0 else "Sk −69 202", "dir": SnData.direction(), "m": BandColour.through(mags, row),
		"teff": BrightStars.bv_teff(mags.B - mags.V)}]
