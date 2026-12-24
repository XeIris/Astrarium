extends RefCounted

# The Swope telescope's camera and Fermi's burst monitor for the Observatory's desk. Sources and
# estimates: docs/physics/kilonova.md#the-instruments.

## [centre (nm), width (Å), whole-system throughput, dark sky against V's (mag), air's extinction against V's, note]
const WHEEL := {
	"u": [356.0, 600.0, 0.06, 0.4, 0.38, "Near ultraviolet, 356 nm."],
	"B": [440.0, 900.0, 0.17, 0.7, 0.11, "Blue, 440 nm."],
	"V": [540.0, 900.0, 0.21, 0.0, 0.0, "Green, 540 nm."],
	"g": [477.0, 1400.0, 0.20, 0.3, 0.06, "Blue-green, 477 nm."],
	"r": [623.0, 1400.0, 0.24, -0.7, -0.04, "Red, 623 nm."],
	"i": [763.0, 1300.0, 0.20, -1.7, -0.08, "Far red, 763 nm: the search was made in this one."],
}

static func _filters() -> Dictionary:
	var out := {}
	for k: String in WHEEL:
		var f: Array = WHEEL[k]
		# AB magnitudes: 3631 Jy is 5.48 million photons/s/cm²/Å over the wavelength in Å.
		out[k] = {"name": k, "lambda": f[0] * 1e-9, "band": f[1], "tau": f[2], "photons": 5.4796e6 / (f[0] * 10.0), "ab": true, "sky_dv": f[3], "k_dv": f[4], "band_name": k, "note": f[5]}
	return out

static var INSTRUMENTS := {
	"swope": {
		"kind": "optical", "site": "lascampanas", "part": 0, "name": "Swope CCD", "telescope": "Swope",
		"d": 1.0, "eps": 0.5, "pixel": 0.435, "fov": 1782.0, "read": 3.2, "dark": 0.001, "full": 65000.0,
		"tau": 0.20, "band": 1300.0, "lambda": 763e-9, "filters": _filters(), "filter0": "i",
		# About 70 particle hits a minute on the whole chip.
		"cosmic": 0.045, "min_alt": 19.5, "az_rate": 1.5, "el_rate": 1.5,
		"note": "1 m, 0.435″ per pixel over 29.7′, with the filters u B V g r i.",
	},
	"fermi_gbm": {
		"kind": "gamma", "site": "fermi", "part": 0, "name": "Fermi GBM", "telescope": "Fermi",
		"backend": "res://sim/events/kilonova/gbm_desk.gd", "min_alt": -90.0, "az_rate": 1.0, "el_rate": 1.0,
		"note": "Twelve sodium iodide and two bismuth germanate crystals that watch the whole sky at once: a light curve, not a picture. It needs no pointing.",
	},
}
const ORDER := ["swope", "fermi_gbm"]
