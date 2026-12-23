class_name EclData
extends RefCounted

# The eclipse of 29 May 1919 in numbers. Dyson, Eddington & Davidson 1920, Phil. Trans. R. Soc. A 220, 291,
# with its errata, unless a line says otherwise. docs/physics/eclipse1919.md.

## The mean equator of 1919.4 about which the stars' plates are measured, x east and y north. The paper's
## centre is 4h 19m 30s, +21° 43′; its own star coordinates put it 8.5 s to the west of that.
const FIELD := {"ra": 15.0 * (4.0 + 19.0 / 60.0 + 21.5 / 3600.0), "dec": 21.0 + 43.0 / 60.0, "equinox": 1919.4}
## The paper's unit of length on the plates, ″.
const UNIT := 3000.0
## [number, name, x, y] in that unit.
const STARS := [[1, "B.D. 21°641", 0.026, -0.200], [2, "Piazzi IV 82", 1.079, -0.328], [3, "κ² Tauri", 0.348, 0.360], [4, "κ¹ Tauri", 0.334, 0.472],
	[5, "Piazzi IV 61", -0.160, -1.107], [6, "υ Tauri", 0.587, 1.099], [7, "B.D. 20°741", -0.707, -0.864], [8, "B.D. 20°740", -0.727, -1.040],
	[9, "Piazzi IV 53", -0.483, -1.303], [10, "72 Tauri", 0.860, 1.321], [11, "66 Tauri", -1.261, -0.160], [12, "53 Tauri", -1.311, -0.918],
	[13, "B.D. 22°688", 0.089, 1.007]]

const EINSTEIN := 1.75
const NEWTON := 0.87

## A civil time of the day, s from 0h.
static func at(h: int, m: int, s := 0.0) -> float:
	return h * 3600.0 + m * 60.0 + s

## The cameras. `d` the aperture's diameter and `f` the focal length, m; `w`, `h` the plate, mm, x east–west;
## `mid` the plate's middle in the paper's unit; `fwhm` a star's image, ″; `pass` the light that gets through mirror
## and glass; `change` the least seconds between
## closing on one plate and opening on the next, as their times show it.
const CAMERAS := {
	# The seven stars it caught lie 2.34 by 2.43 units apart, which fits a 10 × 8 inch plate only with its long
	# side north–south; the middle is where they fit.
	"four": {"name": "4-inch lens", "place": "sobral", "d": 0.1016, "f": 5.79, "w": 203.2, "h": 254.0, "mid": [-0.09, 0.08], "fwhm": 3.6, "pass": 0.5, "change": 10.5,
		"note": "19 feet of focal length, lying flat, fed by an 8-inch mirror"},
	"sobral": {"name": "13-inch astrographic", "place": "sobral", "d": 0.2032, "f": 3.43, "w": 160.0, "h": 160.0, "mid": [0.0, 0.0], "fwhm": 4.0, "pass": 0.5, "change": 8.7,
		"note": "Greenwich's, stopped to 8 inches, fed by a 16-inch mirror"},
	"principe": {"name": "13-inch astrographic", "place": "principe", "d": 0.2032, "f": 3.43, "w": 160.0, "h": 160.0, "mid": [0.0, 0.0], "fwhm": 4.0, "pass": 0.5, "change": 7.0,
		"note": "Oxford's, stopped to 8 inches, fed by a 16-inch mirror"},
}

## Where they stood. Sobral's longitude as the errata correct it.
const PLACES := {
	"sobral": {"lat": -(3.0 + 41.0 / 60.0 + 33.0 / 3600.0), "lon": -15.0 * (2.0 + 41.0 / 60.0 + 25.0 / 3600.0), "h": 70.0, "hpa": 1003.0, "celsius": 27.0},
	"principe": {"lat": 1.0 + 40.0 / 60.0, "lon": 15.0 * 29.0 / 60.0 + 15.0 * 32.0 / 3600.0, "h": 152.0, "hpa": 993.0, "celsius": 25.0},
	"oxford": {"lat": 51.76, "lon": -1.26, "h": 64.0, "hpa": 1005.0, "celsius": 4.0},
}

## What they exposed: [seconds from 0h UT, length]. The 4-inch's first and last times are filled in at its even
## spacing; the astrographic's nineteen are spread evenly, alternating 5 and 10 s as the paper says.
static func programme(cam: String) -> Array:
	var out := []
	match cam:
		"four":
			for i in 8: out.append([at(11, 58, 21) + 38.6 * i, 28.0])
		"sobral":
			var t := at(11, 58, 20)
			for i in 19:
				out.append([t, 5.0 if i % 2 == 0 else 10.0])
				t += (5.0 if i % 2 == 0 else 10.0) + 8.7
		"principe":
			for r in [[13, 9, 5], [13, 28, 10], [13, 46, 3], [14, 1, 5], [14, 20, 10], [14, 44, 15], [15, 6, 5], [15, 30, 20], [15, 53, 3], [16, 13, 15],
				[16, 37, 10], [16, 56, 5], [17, 15, 10], [17, 33, 3], [17, 47, 2], [18, 1, 2]]: out.append([at(14, r[0], r[1]), float(r[2])])
	return out

## What each camera found at the Sun's edge, ″. The paper gives probable errors; σ is 1.4826 of one.
const PUBLISHED := {
	"four": {"value": 1.98, "sigma": 0.12 * 1.4826, "source": "Dyson et al. 1920, seven plates"},
	"sobral": {"value": 1.55, "sigma": 0.34, "source": "Harvey 1979, the same plates measured again. In 1920: 0.93″, or 1.52″ with the scale held"},
	"principe": {"value": 1.61, "sigma": 0.30 * 1.4826, "source": "Dyson et al. 1920, two plates"},
}
