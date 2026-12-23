extends RefCounted

# The space observatories' cameras for the desk: Hubble's WFPC2, both of its chips, and
# Galileo's SSI. Zero points are the WFPC2 Data Handbook's (VEGAMAG, gain 7, epoch 1994), so an
# exposure collects what the real camera did; docs/physics/sl9.md lists what is an estimate.

## A 2.4 m mirror, 33% obscured, cm².
const AREA := 14400.0 * PI * (1.0 - 0.33 * 0.33)
## Electrons per data number at the handbook's gain.
const GAIN := 7.12

## [label, central wavelength (nm), effective width (Å), Vega photons/s/cm²/Å, zero point PC1, WF3, tip]
const WFPC2 := {
	"F255W": ["255W UV", 258.6, 393.0, 456.0, 17.019, 17.037, "Ultraviolet, 259 nm: Jupiter's poles are dark and the debris is darkest. Needs minutes."],
	"F336W": ["336W U", 334.2, 381.0, 547.0, 19.429, 19.460, "Near ultraviolet, 334 nm: high haze and debris are dark."],
	"F410M": ["410M violet", 409.0, 147.0, 1524.0, 19.635, 19.669, "Violet, 409 nm: the belts' brown stands out."],
	"F439W": ["439W blue", 430.0, 473.0, 1450.0, 20.884, 20.916, "Blue, 430 nm."],
	"F555W": ["555W green", 539.8, 1226.0, 1019.0, 22.545, 22.561, "Broad green, 540 nm: 0.3 s is enough on Jupiter."],
	"F675W": ["675W red", 671.7, 866.0, 666.0, 22.042, 22.042, "Red, 672 nm."],
	"F893N": ["893N methane", 893.0, 54.9, 391.0, 0.0, 0.0, "Methane's absorption band, 893 nm: Jupiter goes dark, and only high haze, plumes and fresh debris shine."],
	"F953N": ["953N near IR", 954.5, 52.5, 365.0, 16.076, 16.186, "Near infrared outside the methane band, 954 nm."],
}
## The methane filter has no zero point in the handbook's table: its throughput is the
## instrument handbook's 2.9%, referred to the open mirror.
const METHANE_TAU := 0.0292 / (1.0 - 0.33 * 0.33)

const START := {"F255W": 300.0, "F336W": 18.0, "F410M": 10.0, "F439W": 1.0, "F555W": 0.3, "F675W": 0.3, "F893N": 30.0, "F953N": 16.0}

static func _filters(chip: int) -> Dictionary:
	var out := {}
	for k: String in WFPC2:
		var f: Array = WFPC2[k]
		var tau: float = METHANE_TAU if f[4] == 0.0 else pow(10.0, 0.4 * float(f[4 + chip])) * GAIN / (float(f[3]) * float(f[2]) * AREA)
		out[k] = {"name": f[0], "lambda": float(f[1]) * 1e-9, "band": f[2], "photons": f[3], "tau": tau, "band_name": k, "note": f[6], "methane": k == "F893N",
			# Hubble's own exposures of Jupiter that week, shorter for the coarser chip's larger pixels.
			"start": START[k] if chip == 0 else maxf(snappedf(START[k] / 4.8, 0.01), 0.11)}
	return out

static func _wfpc2(chip: int, label: String, pixel: float, note: String) -> Dictionary:
	var f := _filters(chip)
	return {
		"kind": "optical", "site": "hubble", "part": 0, "name": label, "telescope": "Hubble", "space": true,
		"d": 2.4, "eps": 0.33, "pixel": pixel, "fov": pixel * 800.0, "read": 7.02, "dark": 0.0045, "full": 53000.0,
		"tau": f.F555W.tau, "band": f.F555W.band, "lambda": f.F555W["lambda"], "filters": f, "filter0": "F555W",
		# Hits a second on the 800 × 800 chip, and in the South Atlantic Anomaly.
		"cosmic": 1.8, "min_alt": 0.0, "sun_limit": 50.0, "az_rate": 0.1, "el_rate": 0.1, "note": note,
	}

## Galileo's camera: 1,500 mm at f/8.5 on an 800 × 800 chip, 10.16 µrad a pixel. Its overall
## throughput and noise are estimates.
static func _ssi() -> Dictionary:
	var f := {
		"GRN": {"name": "Green 559", "lambda": 559e-9, "band": 650.0, "photons": 1000.0, "tau": 0.17, "band_name": "V", "note": "Green, 559 nm.", "start": 0.05},
		"889": {"name": "Methane 889", "lambda": 889e-9, "band": 160.0, "photons": 395.0, "tau": 0.12, "band_name": "I", "note": "Methane's band, 889 nm: a dark Jupiter and a bright flash.", "methane": true, "start": 0.4},
		"RED": {"name": "Red 671", "lambda": 671e-9, "band": 600.0, "photons": 666.0, "tau": 0.18, "band_name": "R", "note": "Red, 671 nm.", "start": 0.05},
	}
	return {
		"kind": "optical", "site": "galileo", "part": 0, "name": "Galileo SSI", "telescope": "Galileo", "space": true,
		"d": 0.1765, "eps": 0.4, "pixel": 2.0956, "fov": 1676.0, "read": 30.0, "dark": 0.01, "full": 100000.0,
		"tau": 0.17, "band": 650.0, "lambda": 559e-9, "filters": f, "filter0": "GRN", "cosmic": 1.8,
		"min_alt": 0.0, "sun_limit": 20.0, "az_rate": 0.5, "el_rate": 0.5, "note": "The spacecraft's camera: 17.6 cm, 2.1″ per pixel over 28′.",
	}

static var INSTRUMENTS := {
	"wfpc2_pc": _wfpc2(0, "Hubble WFPC2 PC1", 0.0455, "2.4 m above the air, 0.0455″ per pixel over 36″."),
	"ssi": _ssi(),
	"wfpc2_wf": _wfpc2(1, "Hubble WFPC2 WF3", 0.0996, "2.4 m above the air, 0.0996″ per pixel over 80″."),
}
const ORDER := ["wfpc2_pc", "wfpc2_wf", "ssi"]
