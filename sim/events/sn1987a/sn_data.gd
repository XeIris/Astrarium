class_name SnData
extends RefCounted

# SN 1987A in numbers: the neutrino events, the two detectors, the light curve, the star and
# its ring. Times count from IMB's first neutrino, 1987 Feb 23 07:35:41.374 UTC. Sources,
# and which values are estimates: docs/physics/sn1987a.md.

const DAY := 86400.0
const BURST_JD := 2446849.81645
const RA := 83.866750        # degrees, J2000 (SIMBAD)
const DEC := -69.269742
const C_CM := 2.99792458e10
const KPC_CM := 3.0856776e21

## Kamiokande-II, events 1–16: t (s from its first), tubes hit, energy ± (MeV), angle ± to the
## direction away from the supernova (°), distance to the nearest wall and along the track to
## the wall (m; NAN unpublished). Events 6 and 13–16 are background; the last four have no
## published tube count, so theirs follow from the energy.
const KII := [
	[0.000, 58, 20.0, 2.9, 18.0, 18.0, 2.00, 13.0], [0.107, 36, 13.5, 3.2, 40.0, 27.0, 0.09, 0.7],
	[0.303, 25, 7.5, 2.0, 108.0, 32.0, 0.10, 16.0], [0.324, 26, 9.2, 2.7, 70.0, 30.0, 0.01, 14.0],
	[0.507, 39, 12.8, 2.9, 135.0, 23.0, 0.70, 13.0], [0.686, 16, 6.3, 1.7, 68.0, 77.0, 2.00, 2.7],
	[1.541, 83, 35.4, 8.0, 32.0, 16.0, 0.13, 13.0], [1.728, 54, 21.0, 4.2, 30.0, 18.0, 0.03, 13.0],
	[1.915, 51, 19.8, 3.2, 38.0, 22.0, 5.00, 10.0], [9.219, 21, 8.6, 2.7, 122.0, 30.0, 0.02, 0.2],
	[10.433, 37, 13.0, 2.6, 49.0, 26.0, 3.00, 10.0], [12.439, 24, 8.9, 1.9, 91.0, 39.0, 3.00, 9.0],
	[17.641, 17, 6.5, 1.6, 103.0, 50.0, NAN, NAN], [20.257, 14, 5.4, 1.4, 110.0, 50.0, NAN, NAN],
	[21.355, 12, 4.6, 1.3, 120.0, 50.0, NAN, NAN], [23.814, 17, 6.5, 1.6, 112.0, 50.0, NAN, NAN],
]
const KII_BACKGROUND := [5, 12, 13, 14, 15]

## IMB-3: t (s), tubes hit, energy ± (MeV), angle ± (°), muon triggers before the next event.
const IMB := [
	[0.000, 47, 38.0, 7.0, 80.0, 10.0, 1], [0.412, 61, 37.0, 7.0, 44.0, 15.0, 2],
	[0.650, 49, 28.0, 6.0, 56.0, 20.0, 0], [1.141, 60, 39.0, 7.0, 65.0, 20.0, 1],
	[1.562, 52, 36.0, 9.0, 33.0, 15.0, 2], [2.684, 61, 36.0, 6.0, 52.0, 10.0, 5],
	[5.010, 44, 19.0, 5.0, 42.0, 20.0, 4], [5.582, 45, 22.0, 5.0, 104.0, 20.0, 0],
]

## The detectors. `protons` free protons in the water used, `k_e` σ² = k_e·E (MeV), `live` the
## share of the time it could record, `muons` and `low` its rates (Hz), `clock` how well its
## clock was set (s), `off` its clock's error in this simulation (s, Bozza et al. 2026's fit).
const DETECTORS := {
	"kii": {"name": "Kamiokande-II", "protons": 1.43e32, "k_e": 0.60, "live": 1.0, "muons": 0.37, "low": 0.187,
		"clock": 60.0, "off": -6.35, "lat": 36.4225, "lon": 137.3153, "tubes": 948},
	"imb": {"name": "IMB", "protons": 4.55e32, "k_e": 1.27, "live": 0.9055, "muons": 2.7, "low": 0.077,
		"clock": 0.05, "off": 0.0, "lat": 41.756, "lon": -81.286, "tubes": 2048},
	"baksan": {"name": "Baksan", "protons": 1.87e31, "k_e": 0.72, "live": 1.0, "muons": 15.0, "low": 0.033,
		"clock": 54.0, "off": 30.4, "lat": 43.2756, "lon": 42.6903, "tubes": 0},
}

## Efficiency at true positron energy `e` (MeV): Fiorillo et al. 2023, eqs. A6, A2 and A9.
static func efficiency(det: String, e: float) -> float:
	match det:
		"kii": return 0.932 / sqrt(1.0 + pow(34.0 / (12.0 - 7.0 * e + e * e), 2.0)) if e > 4.0 else 0.0
		"imb":
			var x := e / 10.0
			if x < 1.9: return 0.0
			return 0.3975 * x - 0.02625 * x * x - 0.59 if x < 7.6 else 0.915
		"baksan": return 0.8 * (1.0 - exp(-pow(e / 10.17, 9.0)))
	return 0.0

## Kamiokande-II's quiet spectrum, events per MeV per second (Fiorillo et al. 2023, eq. A7).
static func kii_background(e: float) -> float:
	return 0.84 * e / pow(4.0 + pow(e - 6.0, 2.0), 3.0) + 0.001 / (5.0 + pow(e - 12.0, 2.0))

## Energy (MeV) of an event in the middle of Kamiokande-II from its tubes: a curve through
## 20 ↔ 7.5, 26 ↔ 10 and 73 ↔ 30 MeV (Costantini et al. 2006), and its inverse.
static func kii_energy(tubes: float) -> float:
	return 0.355 * tubes + 0.00077 * tubes * tubes

static func kii_tubes(e: float) -> float:
	return (sqrt(0.355 * 0.355 + 4.0 * 0.00077 * e) - 0.355) / (2.0 * 0.00077)

# THE LIGHT

## Before the first photoelectric point: t (days), V, B−V, U−B. V is the star's, then the
## breakout's (Höflich & Wheeler's model, to M_V + 19.0 and E(B−V) 0.16), then McNaught's,
## Zoltowski's and Shelton's plates; the colours are the model's.
const EARLY := [
	[0.0700, 12.24, 0.04, -0.65], [0.0715, 7.25, -0.14, -1.11], [0.0741, 8.01, -0.16, -1.16], [0.0810, 7.81, -0.17, -1.21],
	[0.0926, 7.54, -0.12, -1.11], [0.1270, 6.36, -0.13, -1.08], [0.3050, 6.11, -0.08, -0.90], [0.8000, 5.00, 0.02, -0.85],
	[1.1300, 4.81, 0.08, -0.83],
]
const STAR_MAG := {"U": 11.63, "B": 12.28, "V": 12.24, "R": 12.20, "I": 12.17}

## Published UBVRI against days since the burst: SAAO to day 616 (Menzies, Catchpole, Whitelock
## and co-workers), CTIO to day 1469 (Walker & Suntzeff 1991), then Suntzeff et al. 1992, 1997.
const CURVE := [
	[1.13, 4.06, 4.89, 4.81, NAN, NAN], [1.48, 3.95, 4.74, 4.63, 4.37, 4.29], [1.50, 3.99, 4.74, 4.62, 4.40, 4.34], [1.90, 4.21, 4.84, 4.63, NAN, NAN],
	[2.55, 4.21, 4.75, 4.52, 4.21, 4.12], [3.54, 4.52, 4.81, 4.45, 4.10, 4.00], [4.61, 5.21, 4.95, 4.43, 4.05, 3.95],
	[5.54, 5.76, 5.10, 4.45, 4.05, 3.91], [6.53, 6.19, 5.24, 4.47, 4.05, 3.88], [8.47, 6.74, 5.41, 4.44, 4.00, 3.79],
	[9.62, 6.93, 5.48, 4.41, 3.96, 3.72], [10.45, 7.09, 5.55, 4.40, 3.94, 3.68], [12.45, 7.32, 5.60, 4.32, 3.84, 3.56],
	[14.43, 7.47, 5.65, 4.28, 3.78, 3.47], [16.43, 7.58, 5.67, 4.25, 3.72, 3.36], [18.43, 7.66, 5.68, 4.22, 3.66, 3.27],
	[21.45, 7.74, 5.69, 4.18, 3.56, 3.16], [24.43, 7.78, 5.66, 4.10, 3.45, 3.06], [27.42, 7.79, 5.64, 4.06, 3.39, 2.98],
	[30.43, 7.81, 5.58, 3.99, 3.30, 2.90], [32.42, 7.80, 5.54, 3.94, 3.23, 2.84], [34.49, 7.78, 5.48, 3.88, 3.17, 2.79],
	[37.43, 7.77, 5.40, 3.79, 3.08, 2.70], [40.49, 7.75, 5.32, 3.71, 2.98, 2.61], [43.52, 7.75, 5.22, 3.59, NAN, 2.53],
	[45.43, 7.75, 5.19, 3.54, 2.85, 2.48], [49.42, 7.66, 5.07, 3.43, 2.74, 2.38], [53.42, 7.58, 4.95, 3.32, 2.67, 2.26],
	[57.42, 7.47, 4.85, 3.23, 2.58, 2.17], [60.41, 7.38, 4.77, 3.16, 2.51, 2.10], [66.42, 7.15, 4.60, 3.03, 2.41, 2.01],
	[69.40, 7.17, 4.62, 3.03, 2.38, 1.99], [73.40, 7.09, 4.57, 3.00, 2.33, 1.96], [75.44, 7.05, 4.53, 2.95, 2.28, 1.91],
	[80.48, 7.04, 4.53, 2.96, 2.27, 1.92], [84.39, 7.06, 4.55, 2.96, 2.29, 1.90], [86.39, 7.06, 4.54, 2.97, 2.28, 1.91],
	[91.39, 7.06, 4.54, 2.98, 2.30, 1.92], [93.38, 7.12, 4.61, 3.02, 2.30, 1.92], [97.39, 7.20, 4.70, 3.11, 2.39, 1.96],
	[99.39, 7.27, 4.78, 3.15, 2.43, 2.01], [102.38, 7.40, 4.91, 3.27, 2.50, 2.06], [105.38, 7.58, 5.07, 3.40, 2.59, 2.17],
	[109.38, 7.81, 5.28, 3.59, 2.77, 2.32], [112.37, 7.98, 5.49, 3.78, 2.94, 2.50], [115.39, 8.20, 5.67, 3.97, 3.06, 2.57],
	[118.37, 8.38, 5.83, 4.14, 3.22, 2.74], [120.86, 8.54, 5.91, 4.21, 3.31, 2.81], [125.86, 8.63, 6.00, 4.31, 3.38, 2.86],
	[130.39, 8.65, 6.07, 4.36, 3.42, 2.92], [134.85, 8.71, 6.11, 4.42, 3.48, 2.98], [147.86, 8.72, 6.22, 4.56, 3.60, 3.10],
	[163.84, 8.75, 6.35, 4.73, 3.73, 3.22], [181.80, 8.73, 6.48, 4.90, 3.87, 3.35], [202.79, 8.68, 6.63, 5.10, 4.03, 3.51],
	[223.80, 8.69, 6.78, 5.32, 4.21, 3.68], [240.75, 8.67, 6.88, 5.46, 4.34, 3.79], [256.55, 8.69, 7.00, 5.62, 4.49, 3.93],
	[273.47, 8.72, 7.12, 5.79, 4.62, 4.08], [291.52, 8.71, 7.23, 5.95, 4.81, 4.27], [312.76, 8.72, 7.36, 6.15, 4.99, 4.49],
	[332.63, 8.80, 7.51, 6.34, 5.23, 4.73], [353.62, 8.81, 7.64, 6.53, 5.44, 4.98], [374.49, 8.87, 7.80, 6.74, 5.68, 5.25],
	[401.42, 9.00, 8.00, 7.01, 5.99, 5.58], [430.55, 9.12, 8.24, 7.31, 6.35, 5.98], [461.44, 9.32, 8.57, 7.68, 6.76, 6.41],
	[484.42, 9.46, 8.76, 7.94, 7.08, 6.74], [503.84, 9.56, 8.93, 8.15, 7.37, 7.02], [524.83, 9.74, 9.22, 8.50, 7.74, 7.45],
	[544.82, 9.95, 9.52, 8.85, 8.13, 7.84], [566.67, 10.20, 9.87, 9.27, 8.60, 8.30], [585.72, 10.38, 10.17, 9.67, 9.05, 8.75],
	[602.66, 10.53, 10.44, 10.00, 9.41, 9.10], [614.58, 10.71, 10.65, 10.25, 9.67, 9.34], [680.18, 11.59, 11.70, 11.48, 10.92, 10.50],
	[723.18, 12.14, 12.35, 12.21, 11.53, 11.15], [750.18, 12.48, 12.59, 12.64, 11.92, 11.59], [790.18, 12.91, 13.07, 13.10, 12.42, 12.07],
	[845.18, 13.43, 13.64, 13.80, 13.04, 12.88], [940.18, 14.35, 14.69, 14.72, 13.85, 13.84], [1002.18, 14.82, 15.22, 15.27, 14.42, 14.45],
	[1046.18, NAN, 15.58, 15.61, 14.71, 14.77], [1147.18, NAN, 16.09, 16.06, 15.13, 15.23], [1254.18, 16.11, 16.66, 16.48, 15.55, 15.71],
	[1369.18, 16.40, 17.04, 16.73, 15.82, 15.94], [1469.18, NAN, 17.34, 17.14, NAN, 16.34], [1594.18, NAN, NAN, 17.34, NAN, NAN],
	[2927, NAN, 19.68, 19.72, 18.63, 19.07], [3267, 19.85, 19.93, 19.96, 18.88, 19.37],
]
const BANDS := {"U": 1, "B": 2, "V": 3, "R": 4, "I": 5}

static var _bands := {}

## One band's published points as [days, magnitudes], the early ones first.
static func curve(band: String) -> Array:
	if _bands.has(band): return _bands[band]
	var t := PackedFloat64Array()
	var m := PackedFloat64Array()
	for r: Array in EARLY:
		var v := float(r[1])
		if r[0] >= 1.1: break
		# R and I early on: near a hot star's, easing to the first measured colours.
		var red := clampf(log(float(r[0]) / 0.07) / log(1.48 / 0.07), 0.0, 1.0)
		t.append(float(r[0]))
		m.append({"U": v + float(r[2]) + float(r[3]), "B": v + float(r[2]), "V": v, "R": v - lerpf(0.04, 0.26, red), "I": v - lerpf(0.07, 0.34, red)}[band])
	for r: Array in CURVE:
		var v := float(r[BANDS[band]])
		if is_nan(v): continue
		t.append(float(r[0]))
		m.append(v)
	_bands[band] = [t, m]
	return _bands[band]

## The magnitude in `band` as observed, `days` after the burst: the star before, the published
## curve after, a straight line in log time early on and in time later.
static func mag(band: String, days: float) -> float:
	if not BANDS.has(band): band = "V"
	if days <= float(EARLY[0][0]): return float(STAR_MAG[band])
	var c := curve(band)
	var t: PackedFloat64Array = c[0]
	var m: PackedFloat64Array = c[1]
	if days >= t[-1]: return m[-1]
	var i := t.bsearch(days, false) - 1
	i = clampi(i, 0, t.size() - 2)
	var f := (days - t[i]) / (t[i + 1] - t[i]) if days > 2.0 else log(days / t[i]) / log(t[i + 1] / t[i])
	return lerpf(m[i], m[i + 1], f)

## Photosphere: days, radius (cm), temperature (K). Höflich & Wheeler to day 0.13, Dessart &
## Hillier 2010 to day 21, then the measured luminosity at an assumed 5000–5300 K.
const PHOTOSPHERE := [
	[0.0715, 3.36e12, 788000.0], [0.0741, 4.20e12, 399450.0], [0.0810, 6.28e12, 282000.0], [0.0926, 9.56e12, 102000.0], [0.1249, 1.90e13, 56200.0],
	[0.30, 6.0e13, 38100.0], [0.53, 9.0e13, 26000.0], [0.78, 1.2e14, 18900.0], [1.05, 1.6e14, 16400.0], [1.55, 2.1e14, 13500.0],
	[2.10, 2.6e14, 10600.0], [3.05, 3.3e14, 8400.0], [4.05, 4.1e14, 7400.0], [5.39, 4.9e14, 6300.0], [7.18, 5.6e14, 5600.0],
	[9.60, 6.3e14, 5400.0], [12.9, 7.1e14, 5300.0], [15.6, 7.5e14, 5200.0], [20.8, 8.1e14, 5200.0], [30.8, 8.6e14, 5200.0],
	[58.7, 1.14e15, 5100.0], [80.7, 1.29e15, 5100.0], [98.7, 1.29e15, 5000.0], [122.7, 9.0e14, 5000.0],
]
const STAR_R_CM := 3.37e12     # 48.5 solar radii
const STAR_T := 15750.0

## [radius (cm), temperature (K)] at `days`: the star's until the shock comes out.
static func photosphere(days: float) -> Array:
	var p: Array = PHOTOSPHERE
	if days < float(p[0][0]): return [STAR_R_CM, STAR_T]
	for i in p.size() - 1:
		if days < float(p[i + 1][0]):
			var f := log(days / float(p[i][0])) / log(float(p[i + 1][0]) / float(p[i][0]))
			return [exp(lerpf(log(float(p[i][1])), log(float(p[i + 1][1])), f)), exp(lerpf(log(float(p[i][2])), log(float(p[i + 1][2])), f))]
	return [float(p[-1][1]), float(p[-1][2])]

static func direction() -> DVec3:
	return EarthFrame.radec_vec(deg_to_rad(RA), deg_to_rad(DEC))
