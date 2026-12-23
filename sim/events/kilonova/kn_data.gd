class_name KnData
extends RefCounted

# GW170817's published numbers: where and when, the kilonova's magnitudes, the
# neighbourhood's galaxies, and Villar et al. (2017)'s model of its light. Magnitudes are AB,
# as observed (not corrected for dust). Sources: docs/physics/kilonova.md.

const DAY := 86400.0
const C_CM := 2.99792458e10
const MPC_CM := 3.0856775814913673e24
const MSUN_G := 1.98892e33
const SB := 5.670374e-5
## The merger at Earth's centre: civil JD of its day's 0h, and the seconds into it.
const DAY0 := 2457982.5
const SEC0 := 45664.43
## The kilonova (Coulter et al. 2017) and its galaxy's nucleus (that less Hubble's offset, Levan et al. 2017).
const RA := 197.450354
const DEC := -23.381484
const HOST := "NGC 4993"
const HOST_RA := 197.448787
const HOST_DEC := -23.383962
## Surface-brightness-fluctuation distance (Cantiello et al. 2018), and the galaxy group's
## Hubble-flow velocity (Abbott et al. 2017, Nature 551, 85).
const MPC := 40.7
const MPC_SIGMA := 2.4
const FLOW := 3017.0
const FLOW_SIGMA := 166.0
## Seen from 29° off the axis, going round clockwise: cos ι of 151° (Abbott et al. 2019, with the known distance).
const COSI := -0.8746

## Days from the merger and magnitudes. One telescope's points differ from another's by up to
## 0.4 mag early and 0.9 late; these are middle values (docs/physics/kilonova.md#the-light).
const LIGHT := {
	"u": [0.64, 18.19, 0.98, 18.90, 1.45, 19.94, 2.45, 22.26, 3.45, 23.06],
	"B": [1.5057, 19.066, 3.4666, 21.719],
	"g": [0.47, 17.41, 0.88, 17.38, 1.45, 18.61, 2.45, 20.20, 3.45, 20.94, 4.45, 21.74, 5.45, 22.5, 7.45, 23.28],
	"V": [1.4663, 18.222, 3.4608, 20.521],
	"r": [0.47, 17.40, 0.88, 17.26, 1.45, 17.99, 2.45, 19.10, 3.45, 19.80, 4.45, 20.55, 5.45, 20.77, 6.45, 21.31, 7.45, 21.6, 8.45, 21.95, 9.45, 22.48, 10.45, 22.73, 12.45, 23.40],
	"i": [0.4529, 17.476, 0.70, 17.24, 1.45, 17.80, 2.45, 18.45, 3.45, 18.92, 4.45, 19.40, 5.45, 19.90, 6.45, 20.33, 7.45, 21.0],
	"z": [0.47, 17.59, 0.70, 17.26, 1.45, 17.65, 2.45, 18.22, 3.45, 18.65, 4.45, 18.95, 5.45, 19.17, 7.45, 19.89, 8.45, 20.40, 9.45, 21.1, 10.45, 22.06],
	"Y": [0.47, 17.59, 0.70, 17.38, 1.45, 17.33, 2.45, 17.77, 3.45, 18.05, 4.45, 18.35, 5.45, 18.83, 6.45, 19.06, 7.45, 19.44, 8.45, 20.06, 9.45, 20.5, 10.45, 21.67],
	"J": [0.47, 17.97, 1.45, 17.50, 2.45, 17.73, 3.45, 17.95, 4.45, 18.17, 6.45, 18.83, 7.45, 19.16, 8.45, 19.70, 9.45, 20.15, 10.45, 21.03],
	"H": [0.47, 18.26, 1.45, 17.58, 2.45, 17.60, 3.45, 17.71, 4.45, 17.97, 5.45, 17.94, 6.45, 18.12, 7.45, 18.76, 8.45, 19.22, 9.45, 19.67, 10.45, 20.10],
	"K": [0.47, 18.66, 1.45, 17.81, 2.45, 17.71, 3.45, 17.58, 4.45, 17.64, 6.45, 17.88, 7.45, 17.99, 8.45, 18.29, 9.45, 18.53, 10.45, 18.78, 12.45, 19.38, 14.45, 20.0, 17.45, 20.81, 20.4, 21.6],
}
## Effective wavelength (nm) and the Milky Way's dust in front of it (mag, E(B−V) = 0.11).
const BAND := {
	"u": [356.0, 0.54], "B": [440.0, 0.45], "g": [477.0, 0.39], "V": [550.0, 0.34], "r": [623.0, 0.28], "i": [763.0, 0.21], "z": [913.0, 0.16],
	"Y": [1020.0, 0.13], "J": [1250.0, 0.09], "H": [1650.0, 0.06], "K": [2150.0, 0.04],
}
const ORDER := ["u", "B", "g", "V", "r", "i", "z", "Y", "J", "H", "K"]

## Blackbody fits others made: days, kelvin, radius (cm), its share of error, source. The errors are widened to what
## separates one paper's radius from another's; Smartt et al. quote 2 to 6 % on their own for days 1 to 4.
const FITS := [
	[0.49, 11000.0, 3.3e14, 0.17, "Shappee et al. 2017"], [0.638, 7600.0, 6.88e14, 0.3, "Smartt et al. 2017"], [1.033, 7300.0, 6.27e14, 0.25, "Smartt et al. 2017"],
	[1.427, 5950.0, 7.43e14, 0.12, "Smartt et al. 2017"], [2.417, 3800.0, 1.225e15, 0.12, "Smartt et al. 2017"], [3.413, 3000.0, 1.678e15, 0.12, "Smartt et al. 2017"],
	[4.403, 2900.0, 1.593e15, 0.12, "Smartt et al. 2017"], [7.383, 2200.0, 1.962e15, 0.4, "Smartt et al. 2017"], [8.358, 2400.0, 1.373e15, 0.4, "Smartt et al. 2017"], [10.39, 1900.0, 9.67e14, 0.4, "Smartt et al. 2017"],
]

static func dir() -> DVec3:
	return EarthFrame.radec_vec(deg_to_rad(RA), deg_to_rad(DEC))

static func host_dir() -> DVec3:
	return EarthFrame.radec_vec(deg_to_rad(HOST_RA), deg_to_rad(HOST_DEC))

## Days after the merger at a civil Julian date.
static func days(jd: float) -> float:
	return jd - (DAY0 + SEC0 / DAY)

# THE LIGHT

## The observed magnitude in a band, `t` days after the merger: the published points joined up;
## before the first and after the last, the model's change from there. INF before the merger.
static func mag(band: String, t: float) -> float:
	if t <= 0.0: return INF
	if not LIGHT.has(band): return INF
	if band in ["B", "V"]: return _between(band, t)
	var p: Array = LIGHT[band]
	var n := p.size()
	if t < p[0]: return float(p[1]) + model_mag(band, t) - model_mag(band, p[0])
	if t > p[n - 2]: return float(p[n - 1]) + model_mag(band, t) - model_mag(band, p[n - 2])
	for i in range(2, n, 2):
		if t <= p[i]: return lerpf(p[i - 1], p[i + 1], (t - float(p[i - 2])) / (float(p[i]) - float(p[i - 2])))
	return INF

## B and V were measured on two nights only: between their neighbours in wavelength, shifted
## to pass through those two.
static func _between(band: String, t: float) -> float:
	var p: Array = LIGHT[band]
	var off := func(k: int) -> float: return float(p[k + 1]) - _mix(band, p[k])
	return _mix(band, t) + lerpf(off.call(0), off.call(2), clampf((t - float(p[0])) / (float(p[2]) - float(p[0])), 0.0, 1.0))

static func _mix(band: String, t: float) -> float:
	var a := "g" if band == "V" else "u"
	var b := "r" if band == "V" else "g"
	var f: float = (log(BAND[band][0]) - log(BAND[a][0])) / (log(BAND[b][0]) - log(BAND[a][0]))
	return lerpf(mag(a, t), mag(b, t), f)

## The table's band nearest a wavelength (nm).
static func nearest(nm: float) -> String:
	var best := "V"
	for b: String in ORDER:
		if absf(log(float(BAND[b][0]) / nm)) < absf(log(float(BAND[best][0]) / nm)): best = b
	return best

# THE MODEL (Villar et al. 2017): three shells of r-process ash, each heated by its decay

## Ejecta mass (M☉), speed (c), opacity (cm²/g), floor temperature (K).
const SHELLS := [[0.020, 0.266, 0.5, 674.0], [0.047, 0.152, 3.0, 1308.0], [0.011, 0.137, 10.0, 3745.0]]
const NAMES := ["blue", "purple", "red"]
## The distance the paper fitted with, Mpc.
const VILLAR_MPC := 39.5
## Barnes et al. (2016) table 1: a, b, d by mass (rows: 0.001, 0.005, 0.01, 0.05 M☉) and speed (0.1, 0.2, 0.3 c).
const HEAT := [[[2.01, 0.28, 1.12], [4.52, 0.62, 1.39], [8.16, 1.19, 1.52]], [[0.81, 0.19, 0.86], [1.90, 0.28, 1.21], [3.20, 0.45, 1.39]],
	[[0.56, 0.17, 0.74], [1.31, 0.21, 1.13], [2.19, 0.31, 1.32]], [[0.27, 0.10, 0.60], [0.55, 0.13, 0.90], [0.95, 0.15, 1.13]]]
const HEAT_M := [0.001, 0.005, 0.01, 0.05]
const T_LO := 0.01
const T_HI := 60.0
const T_N := 90

static var _curves := {}
static var _lock := Mutex.new()

## The share of the decay energy that stays in the gas, `t` days on.
static func trapped(m: float, v: float, t: float) -> float:
	var x := clampf(m, 0.001, 0.05)
	var y := clampf(v, 0.1, 0.3)
	var i := 0
	while i < 2 and x > HEAT_M[i + 1]: i += 1
	var j := 0 if y <= 0.2 else 1
	var fx := log(x / HEAT_M[i]) / log(HEAT_M[i + 1] / HEAT_M[i])
	var fy := (y - 0.1 * (j + 1)) / 0.1
	var k := []
	for n in 3: k.append(lerpf(lerpf(HEAT[i][j][n], HEAT[i + 1][j][n], fx), lerpf(HEAT[i][j + 1][n], HEAT[i + 1][j + 1][n], fx), fy))
	var q: float = 2.0 * k[1] * pow(t, k[2])
	return 0.36 * (exp(-k[0] * t) + (log(1.0 + q) / q if q > 1e-9 else 1.0))

## Decay heat of `m` solar masses (erg/s), `t` days on (Korobkin et al. 2012).
static func heating(m: float, t: float) -> float:
	# 1/2 − atan(x)/π is atan(1/x)/π, which keeps its digits when x is large.
	return 4e18 * m * MSUN_G * pow(atan2(0.11, t * DAY - 1.3) / PI, 1.3)

## How long light takes to work its way out of a shell, days.
static func diffusion(m: float, v: float, kappa: float) -> float:
	return sqrt(2.0 * kappa * m * MSUN_G / (13.4 * v * C_CM * C_CM)) / DAY

## log L (erg/s) of a shell on T_N log-spaced times between T_LO and T_HI days; cached.
static func _curve(m: float, v: float, kappa: float) -> PackedFloat64Array:
	var key := Vector3(snappedf(m, 1e-6), v, kappa)
	_lock.lock()
	var got: PackedFloat64Array = _curves.get(key, PackedFloat64Array())
	_lock.unlock()
	if not got.is_empty(): return got
	var td := diffusion(m, v, kappa)
	var out := PackedFloat64Array()
	var r := pow(T_HI / T_LO, 1.0 / (T_N - 1))
	# The integral carried along: each step decays what has been stored and adds the step's own.
	var acc := 0.0
	var x := 1e-5
	var f0 := heating(m, x) * trapped(m, v, x) * x / td
	for i in T_N:
		var t := T_LO * pow(r, i)
		var steps := 60 if i == 0 else 6
		var h := pow(t / x, 1.0 / steps)
		for k in steps:
			var y := x * h
			var f1 := heating(m, y) * trapped(m, v, y) * y / td
			acc = acc * exp((x * x - y * y) / (td * td)) + 0.5 * (y - x) * (f0 * exp((x * x - y * y) / (td * td)) + f1)
			x = y
			f0 = f1
		out.append(log(maxf(2.0 / td * acc, 1.0)))
	_lock.lock()
	if _curves.size() > 400: _curves.clear()
	_curves[key] = out
	_lock.unlock()
	return out

## One shell `t` days on: [L (erg/s), T (K), R (cm)].
static func shell(m: float, v: float, kappa: float, floor_k: float, t: float) -> Array:
	var c := _curve(m, v, kappa)
	var u := clampf(log(maxf(t, T_LO) / T_LO) / log(T_HI / T_LO) * (T_N - 1), 0.0, T_N - 1.001)
	var i := int(u)
	var l := exp(lerpf(c[i], c[i + 1], u - i))
	var r := v * C_CM * t * DAY
	var k := pow(l / (4.0 * PI * SB * r * r), 0.25)
	if k < floor_k:
		k = floor_k
		r = sqrt(l / (4.0 * PI * SB * pow(k, 4.0)))
	return [l, k, r]

## Planck's flux density B_ν × π (erg/s/cm²/Hz) at `nm` and `t` K.
static func planck(nm: float, t: float) -> float:
	var nu := C_CM / (nm * 1e-7)
	return TAU * 6.62607e-27 * nu * nu * nu / (C_CM * C_CM) / (exp(minf(6.62607e-27 * nu / (1.380649e-16 * t), 700.0)) - 1.0)

static func ab(f_nu: float) -> float:
	return -2.5 * U.log10(maxf(f_nu, 1e-99)) - 48.6

## The model's observed magnitude, with every mass scaled by `scale`, at `mpc`.
static func model_mag(band: String, t: float, scale := 1.0, mpc := VILLAR_MPC) -> float:
	var f := 0.0
	for s: Array in SHELLS:
		var p := shell(s[0] * scale, s[1], s[2], s[3], t)
		f += planck(BAND[band][0], p[1]) * pow(p[2] / (mpc * MPC_CM), 2.0)
	return ab(f) + float(BAND[band][1])

## The model's light in all, erg/s.
static func model_light(t: float, scale := 1.0) -> float:
	var l := 0.0
	for s: Array in SHELLS: l += shell(s[0] * scale, s[1], s[2], s[3], t)[0]
	return l

# THE GALAXIES (Coulter et al. 2017, table S1)

## Name, J2000 RA and Dec (°), the paper's probability of holding the source, distance (Mpc, 0 unknown),
## whose (1 the CLU list, 2 GLADE, circulated that day), B magnitude (0 unknown), the Swope's image number.
const GALAXIES := [
	["NGC 4830", 194.3662, -19.6911, 0.086207, 47.9, 1, 12.68, 1],
	["ESO 575-G029", 193.9988, -19.2686, 0.028818, 45.21, 1, 13.27, 1],
	["ESO 575-G035", 194.2612, -19.5181, 0.005319, 56, 2, 14.48, 1],
	["PGC 044312", 194.3862, -19.7003, 0.00266, 52.39, 1, 16.18, 1],
	["PGC 044234", 194.2521, -17.3203, 0.044248, 56.79, 1, 13.97, 2],
	["PGC 044023", 193.8350, -17.0961, 0.002639, 56.69, 1, 0, 2],
	["PGC 043966", 193.7063, -16.0522, 0.019531, 48.02, 1, 14.95, 3],
	["PGC 043808", 193.3912, -15.8789, 0.006061, 0, 0, 0, 3],
	["NGC 4756", 193.2192, -15.4133, 0.037037, 56.139, 2, 13.09, 4],
	["PGC 043664", 193.1067, -15.5172, 0.026316, 53.87, 1, 14.25, 4],
	["PGC 043625", 193.0225, -15.4581, 0.011403, 0, 0, 0, 4],
	["PGC 043720", 193.2129, -15.4914, 0.009615, 52.26, 1, 15.38, 4],
	["PGC 043662", 193.1225, -15.4992, 0.006536, 0, 0, 0, 4],
	["IC 0829", 193.1375, -15.5167, 0.005682, 0, 0, 0, 4],
	["PGC 043823", 193.4262, -15.2822, 0.003401, 0, 0, 0, 4],
	["PGC 043663", 193.1142, -15.5186, 0.003195, 53.87, 1, 14.25, 4],
	["PGC 043711", 193.2038, -15.5892, 0.002695, 0, 0, 0, 4],
	["IC 3799", 192.2488, -14.3989, 0.073529, 49.583, 2, 12.55, 5],
	["PGC 043424", 192.5196, -14.7333, 0.034014, 53.528, 2, 13.21, 5],
	["NGC 4724", 192.7233, -14.3317, 0.018116, 57, 2, 13.41, 5],
	["IC 3827", 192.7175, -14.4917, 0.012453, 57, 2, 13.58, 5],
	["IC 3822", 192.5946, -14.3217, 0.004425, 0, 0, 0, 5],
	["IC 3831", 192.8275, -14.5733, 0.019531, 51, 2, 13.8, 6],
	["NGC 4726", 192.8850, -14.2211, 0.004525, 0, 0, 0, 6],
	["ESO 575-G055", 196.6662, -22.4556, 0.018762, 44.49, 1, 15.15, 7],
	["ESO 575-G053", 196.2704, -22.3836, 0.005102, 36.37, 1, 13.98, 7],
	["ESO 508-G004", 196.7192, -22.8414, 0.005952, 41.37, 1, 14.67, 8],
	["PGC 169673", 196.5808, -22.9800, 0.005747, 41.51, 1, 15.71, 8],
	["ESO 508-G011", 196.9371, -22.8578, 0.004608, 37.29, 1, 12.88, 8],
	["PGC 803966", 196.8788, -23.1706, 0.001736, 40, 2, 17.26, 8],
	["NGC 4993", 197.4488, -23.3840, 0.021463, 41.66, 1, 12.87, 9],
	["ESO 508-G014", 197.1346, -23.3469, 0.009174, 46.61, 1, 15.71, 9],
	["ESO 508-G019", 197.4654, -24.2394, 0.025773, 41.79, 1, 13.6, 10],
	["ESO 508-G015", 197.3288, -24.3847, 0.006211, 41.03, 1, 13.85, 10],
	["PGC 045565", 197.1750, -24.3828, 0.001905, 0, 0, 0, 10],
	["6dF J1309178-242256", 197.3237, -24.3819, 0.00152, 40.36, 1, 13.85, 10],
	["NGC 4970", 196.8904, -24.0086, 0.083333, 46.5, 1, 12.68, 11],
	["ESO 508-G010", 196.9075, -23.5786, 0.027855, 43.04, 1, 14.21, 11],
	["IC 4197", 197.0179, -23.7969, 0.021368, 43.24, 1, 12.87, 11],
	["NGC 4968", 196.7742, -23.6769, 0.012225, 42.24, 1, 13.18, 11],
	["IC 4180", 196.7354, -23.9169, 0.010776, 42.46, 1, 13.07, 11],
	["PGC 797164", 197.1771, -23.7756, 0.007634, 41.39, 1, 15.22, 11],
	["PGC 183552", 196.9071, -23.9381, 0.005848, 49.73, 1, 15.59, 11],
	["Abell 1664-11", 196.8921, -23.8150, 0.00142, 42.8, 1, 17.4, 11],
	["ESO 508-G024", 197.6912, -23.8656, 0.020243, 40.82, 1, 12.64, 12],
	["ESO 508-G020", 197.4992, -23.7142, 0.002045, 0, 0, 0, 12],
	["NGC 4763", 193.3633, -17.0050, 0.077519, 54.417, 2, 12.76, 13],
	["PGC 043908", 193.6204, -16.3508, 0.015152, 55, 2, 14.9, 14],
	["PGC 044500", 194.6900, -17.5431, 0.013812, 54, 2, 14.87, 15],
	["ESO 508-G033", 199.0971, -26.5617, 0.009091, 45.59, 1, 13.95, 16],
	["PGC 044478", 194.6433, -16.8044, 0.007246, 52, 2, 14.81, 17],
	["PGC 044021", 193.8304, -14.9500, 0.00578, 48.56, 1, 14.31, 18],
	["ESO 575-G047", 195.2883, -18.1975, 0.005556, 0, 0, 0, 19],
	["ESO 575-G048", 195.3617, -19.9644, 0.004762, 0, 0, 0, 20],
	["PGC 045006", 195.6079, -17.6797, 0.004149, 0, 0, 0, 21],
	["PGC 046026", 198.5737, -26.5828, 0.00339, 54.7, 1, 14.63, 22],
	["ESO 508-G003", 196.6000, -24.1639, 0.00295, 40.52, 1, 13.78, 23],
	["NGC 5124", 201.2096, -30.3075, 0.00234, 53, 2, 12.7, 24],
	["NGC 5051", 199.0838, -28.2858, 0.00229, 59, 2, 13.07, 25],
	["NGC 5078", 199.9588, -27.4100, 0.00163, 29.51, 1, 10.97, 26],
	["ESO 444-G012", 200.2092, -29.4794, 0.00158, 0, 0, 0, 27],
	["ESO 444-G026", 201.1208, -30.4317, 0.00156, 52, 2, 13.45, 28],
	["NGC 5114", 201.0071, -32.3439, 0.0013, 35, 2, 12.45, 29],
	["NGC 5135", 201.4333, -29.8333, 0.00126, 0, 0, 0, 30],
	["ESO 444-G021", 200.8775, -30.1142, 0.00125, 0, 0, 0, 31],
	["NGC 5048", 199.0350, -28.4103, 0.00116, 0, 0, 0, 32],
	["NGC 5193", 202.9729, -33.2342, 0.0011, 0, 0, 0, 33],
	["ESO 383-G005", 202.3483, -34.2711, 0.000937, 0, 0, 0, 34],
	["NGC 5140", 201.5904, -33.8686, 0.000914, 0, 0, 0, 35],
	["2MASX J13245297-3020059", 201.2208, -30.3344, 0.000429, 0, 0, 0, 36],
	["ESO 444-G019", 200.7762, -32.2447, 0.000328, 0, 0, 0, 37],
	["IC 4296", 204.1629, -33.9658, 0.00029, 49.125, 2, 11.24, 38],
	["ESO 221-G035", 214.0183, -52.6083, 0.000188, 0, 0, 0, 39],
	["ESO 221-G030", 212.6712, -52.1839, 0.000171, 0, 0, 0, 40],
	["ESO 175-G002", 212.1500, -53.3528, 0.000149, 0, 0, 0, 41],
	["ESO 383-G027", 203.7704, -35.2689, 0.000141, 0, 0, 0, 42],
	["ESO 324-G033", 203.1137, -38.1681, 0.000103, 0, 0, 0, 43],
	["ESO 383-G047", 204.4608, -36.0500, 7.7e-05, 0, 0, 0, 44],
	["ESO 324-G044", 204.5258, -39.8403, 6.6e-05, 0, 0, 0, 45],
	["ESO 221-G020", 209.5962, -48.4761, 6e-05, 0, 0, 0, 46],
	["PGC 141857", 212.6396, -52.3172, 5.5e-05, 0, 0, 0, 47],
	["PGC 2800412", 214.2917, -55.6197, 5.1e-05, 0, 0, 0, 48],
	["PGC 141859", 215.0979, -55.0686, 5.1e-05, 0, 0, 0, 49],
	["PGC 166335", 214.0083, -53.7164, 4.3e-05, 0, 0, 0, 50],
	["NGC 5365A", 209.1646, -44.0089, 3.8e-05, 0, 0, 0, 51],
	["PGC 463082", 210.8721, -50.7769, 3.7e-05, 0, 0, 0, 52],
	["PGC 166323", 211.1421, -52.6969, 3.5e-05, 0, 0, 0, 53],
	["ESO 175-G005", 214.4458, -52.8317, 3.3e-05, 0, 0, 0, 54],
]
