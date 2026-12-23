class_name Sn1987aLight
extends RefCounted

# SN 1987A for any telescope and the naked eye (Transients): the published light curve, and
# the star Sk −69 202 at the same place before it.

static func transients(jd: float, band: String) -> Array:
	var days := jd - SnData.BURST_JD
	return [{"name": "SN 1987A" if days > 0.0 else "Sk −69 202", "dir": SnData.direction(), "m": SnData.mag(band, days),
		"teff": BrightStars.bv_teff(SnData.mag("B", days) - SnData.mag("V", days))}]
