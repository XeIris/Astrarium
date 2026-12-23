class_name BandColour
extends RefCounted

# What a star's or a galaxy's V magnitude becomes through a filter. Johnson–Cousins colours against
# B − V, read off between bands in log wavelength, then put in the filter's own magnitudes: Vega's or
# AB. Good to a tenth or two. docs/physics/instruments.md#filters.

## Ordinary stars, dwarfs in the blue half and giants in the red: B − V, then U − B, V − R, V − I (rounded
## from the standard tables, from memory) and the 255 nm magnitude less V (estimates: the Sun's is 2.9).
const STARS := [
	[-0.30, -1.10, -0.13, -0.30, -2.0], [0.0, 0.0, 0.0, 0.0, 0.0], [0.30, 0.03, 0.17, 0.35, 0.9], [0.65, 0.18, 0.36, 0.70, 2.9],
	[1.00, 0.83, 0.52, 1.00, 5.2], [1.50, 1.80, 0.85, 1.65, 7.5], [1.85, 2.10, 1.25, 2.40, 8.5],
]
## Wavelength (nm) of each band.
const NM := {"UV": 255.0, "U": 350.0, "B": 440.0, "V": 550.0, "R": 640.0, "I": 790.0}
## AB magnitude less Vega magnitude, by wavelength (Blanton & Roweis 2007 and the WFPC2 handbook, rounded).
const AB := [[255.0, 1.7], [336.0, 1.2], [365.0, 0.79], [400.0, -0.1], [440.0, -0.09], [477.0, -0.08], [550.0, 0.02], [623.0, 0.16], [671.0, 0.25], [763.0, 0.37], [893.0, 0.51], [954.0, 0.6],
	[1250.0, 0.91], [1650.0, 1.39], [2150.0, 1.85]]

## {UV, U, B, V, R, I} of a star of this V and B − V, in Vega magnitudes.
static func star(v: float, bv: float) -> Dictionary:
	var b := clampf(bv, STARS[0][0], STARS[-1][0])
	var i := 0
	while i < STARS.size() - 2 and b > STARS[i + 1][0]: i += 1
	var f: float = (b - STARS[i][0]) / (STARS[i + 1][0] - STARS[i][0])
	var c := func(k: int) -> float: return lerpf(STARS[i][k], STARS[i + 1][k], f)
	return {"UV": v + c.call(4), "U": v + bv + c.call(1), "B": v + bv, "V": v, "R": v - c.call(2), "I": v - c.call(3)}

static func ab_offset(nm: float) -> float:
	var x := clampf(nm, AB[0][0], AB[-1][0])
	var i := 0
	while i < AB.size() - 2 and x > AB[i + 1][0]: i += 1
	return lerpf(AB[i][1], AB[i + 1][1], (x - AB[i][0]) / (AB[i + 1][0] - AB[i][0]))

## The magnitude in `row`'s filter of a thing with these Vega magnitudes ({band: magnitude}, V among them): V where the
## instrument has no filters. Beyond the outer bands the last one's stands.
static func through(mags: Dictionary, row: Dictionary) -> float:
	if not row.has("filter"): return mags.V
	var nm: float = float(row["lambda"]) * 1e9
	if row.get("band_name", "") == "V": return mags.V + (ab_offset(nm) if row.get("ab", false) else 0.0)
	var last := ""
	var m := NAN
	for k: String in NM:
		if not mags.has(k): continue
		if nm <= NM[k]:
			m = mags[k] if last == "" else lerpf(mags[last], mags[k], log(nm / NM[last]) / log(NM[k] / NM[last]))
			break
		last = k
	if is_nan(m): m = mags[last]
	return m + (ab_offset(nm) if row.get("ab", false) else 0.0)

## Magnitudes to add to a star's V for `row`'s filter.
static func offset(bv: float, row: Dictionary) -> float:
	return through(star(0.0, bv), row) if row.has("filter") else 0.0
