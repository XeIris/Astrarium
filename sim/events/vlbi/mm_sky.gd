class_name MmSky
extends RefCounted

# What the sky holds at 1.3 mm: flux densities in 2017, sizes and shapes, for the desk's
# millimetre instruments. A source is a list of parts, {jy, e, n (″), fwhm (″)} for a Gaussian
# or {jy, e, n, r (″)} for an even disc. docs/physics/vlbi.md#free-play has the sources.

const FREQ := 230.0e9
const AS := PI / 648000.0
const LAMBDA := 299792458.0 / FREQ
const FLAT := 4.0 * log(2.0)

## J2000 degrees; jy: all of it, compact: what the long baselines can see, core: its size in µas
## (Röder et al. 2025, tables 1 and 2). "ring" sources are ray traced.
const COMPACT := {
	"M87": {"ra": 187.70593, "dec": 12.39112, "jy": 1.31, "compact": 0.66, "core": 42.0, "ring": true},
	"Sgr A*": {"ra": 266.41684, "dec": -29.00781, "jy": 2.45, "compact": 2.27, "core": 53.0, "ring": true},
	"3C 279": {"ra": 194.04653, "dec": -5.78931, "jy": 8.8, "compact": 7.89, "core": 25.0},
	"3C 273": {"ra": 187.27792, "dec": 2.05239, "jy": 7.56, "compact": 6.0, "core": 8.1},
	"OJ 287": {"ra": 133.70365, "dec": 20.10851, "jy": 4.27, "compact": 3.69, "core": 14.0},
	"Cen A": {"ra": 201.36506, "dec": -43.01911, "jy": 5.66, "compact": 1.75, "core": 30.0},
	"J1924-2914": {"ra": 291.21273, "dec": -29.24170, "jy": 3.2, "compact": 2.47, "core": 11.0},
	"NRAO 530": {"ra": 263.26127, "dec": -13.08043, "jy": 1.59, "compact": 0.68, "core": 13.0},
	"NGC 1052": {"ra": 40.27000, "dec": -8.25576, "jy": 0.40, "compact": 0.35, "core": 43.0},
}
## Wide sources. Cas A, the Crab and Cygnus A carry Telescopes.RADIO's spectra on to 1.3 mm;
## Orion KL's flux and sizes are estimates.
const WIDE := {"Cas A": 150.0, "Tau A": 0.0, "Cyg A": 60.0}
const ORION := {"ra": 83.8104, "dec": -5.3751}
## Mean brightness temperatures at 1.3 mm, K: rounded from memory of Planck's and ALMA's.
const KELVIN := {"Sun": 5900.0, "Moon": 230.0, "Mercury": 400.0, "Venus": 290.0, "Mars": 205.0, "Jupiter": 172.0, "Saturn": 145.0, "Uranus": 98.0, "Neptune": 92.0}

static func dir_of(s: Dictionary) -> DVec3:
	return EarthFrame.radec_vec(deg_to_rad(float(s.ra)), deg_to_rad(float(s.dec)))

## Jy from an even disc of radius `r` ″ at `kelvin`.
static func thermal(kelvin: float, r: float) -> float:
	return 2.0 * 1.380649e-23 * kelvin * PI * pow(r * AS, 2.0) / (LAMBDA * LAMBDA) * 1e26

## A star's photosphere from its V and B − V: as wide as a black disc of its temperature must be to shine so
## (550 nm, against the Sun's 959.6″, V −26.74 and 5772 K). [Jy, radius ″].
static func star(v: float, bv := 0.65) -> Array:
	var t := BrightStars.bv_teff(bv)
	var r := 959.6 * pow(10.0, -0.2 * (v + 26.74)) * sqrt((exp(26160.0 / t) - 1.0) / (exp(26160.0 / 5772.0) - 1.0))
	return [thermal(t, r), r]

## [east, north] of `d` from `c` in ″, or [] on the sky's other half.
static func offset(c: DVec3, d: DVec3) -> Array:
	var z := d.dot(c)
	if z <= 0.0: return []
	var ax := Imager.sky_axes(c)
	return [d.dot(ax[0]) / z / AS, d.dot(ax[1]) / z / AS]

## Every part within `reach` ″ of `c`, and what the compact source there is, if any.
static func parts(c: DVec3, reach: float, year: float, bodies: Array, target: Dictionary) -> Dictionary:
	var out := []
	var core := ""
	for n: String in COMPACT:
		var o := offset(c, dir_of(COMPACT[n]))
		if o.is_empty() or Vector2(o[0], o[1]).length() > reach: continue
		out.append({"jy": COMPACT[n].jy, "e": o[0], "n": o[1], "fwhm": 0.0})
		if Vector2(o[0], o[1]).length() < 1.0: core = n
	for n: String in WIDE:
		var src: Dictionary = Telescopes.RADIO[n]
		var o := offset(c, dir_of(src))
		if o.is_empty() or Vector2(o[0], o[1]).length() > reach + 300.0: continue
		var jy := Telescopes.radio_jy(src, FREQ, year)
		if n == "Tau A": out.append({"jy": jy, "e": o[0], "n": o[1], "fwhm": 260.0})
		elif n == "Cyg A":
			for s: float in [-1.0, 1.0]: out.append({"jy": jy * 0.5, "e": o[0] + s * 56.0, "n": o[1] - s * 22.0, "fwhm": 4.0})
		else:
			# A shell of knots, their places illustrative.
			for k in 40:
				var a := TAU * k / 40.0
				out.append({"jy": jy / 40.0 * (1.0 + 0.7 * sin(k * 2.4)), "e": o[0] + sin(a) * 110.0, "n": o[1] + cos(a) * 110.0, "fwhm": 34.0 + 14.0 * cos(k * 1.7)})
	var o := offset(c, dir_of(ORION))
	if not o.is_empty() and Vector2(o[0], o[1]).length() < reach + 100.0:
		# The hot core, the ridge along which it lies, and Orion South.
		for p: Array in [[12.0, 0.0, 0.0, 6.0], [25.0, 2.0, 12.0, 28.0], [20.0, -4.0, 40.0, 35.0], [18.0, -8.0, -90.0, 24.0]]:
			out.append({"jy": p[0], "e": o[0] + float(p[1]), "n": o[1] + float(p[2]), "fwhm": p[3]})
	for b: Dictionary in bodies:
		var at := offset(c, b.dir)
		if at.is_empty() or not KELVIN.has(b.name): continue
		var r: float = float(b.radius) / AS
		out.append({"jy": thermal(KELVIN[b.name], r), "e": at[0], "n": at[1], "r": r, "name": b.name})
	if target.get("kind") == "star" and is_finite(float(target.get("v", NAN))) and core == "":
		var s := star(float(target.v), float(target.get("bv", 0.65)))
		out.append({"jy": s[0], "e": 0.0, "n": 0.0, "r": s[1], "name": "star"})
	return {"parts": out, "core": core}

## J₁(x)·2/x: how an even disc's light falls with baseline (Abramowitz and Stegun 9.4.4, 9.4.6).
static func jinc(x: float) -> float:
	if x < 3.0:
		var t := x * x / 9.0
		return 2.0 * (0.5 + t * (-0.56249997 + t * (0.21093573 + t * (-0.03954289 + t * (0.00443319 + t * (-0.00031761 + t * 0.00001109))))))
	var q := 3.0 / x
	var f := 0.79788456 + q * (0.00000156 + q * (0.01659667 + q * (0.00017105 + q * (-0.00249511 + q * (0.00113653 - q * 0.00020033)))))
	var p := x - 2.35619449 + q * (0.12499612 + q * (0.0000565 + q * (-0.00637879 + q * (0.00074348 + q * (0.00079824 - q * 0.00029166)))))
	return 2.0 * f * cos(p) / (x * sqrt(x))
