class_name GwWaveform
extends RefCounted

# Gravitational waveforms from compact binaries in the frequency domain, for the dominant
# (2,2) mode and spins along the orbit: IMRPhenomD (Khan et al. 2016; final state from Husa et
# al. 2016) for black holes, TaylorF2 with tides (Wade et al. 2014) for neutron stars. Masses
# are detector-frame, (1+z) times the source's. h̃₀(f) = |h̃|e^(−iφ) is the strain of a face-on
# source overhead; t = 0 is the peak of its strain for bbh() and coalescence for bns().
# Accuracy, sources and what is left out: docs/physics/gravitational-waves.md.

const MSUN_S := 4.925490947e-6       # GM☉/c³
const MPC_S := 3.0856775814913673e22 / 299792458.0
const GAMMA_E := 0.5772156649015329
const F_CUT := 0.2                   # Mf where PhenomD stops

## Each PhenomD coefficient's fit: λ00 λ10 | λ01 λ11 λ21 | λ02 λ12 λ22 | λ03 λ13 λ23 (Khan et
## al. 2016, Table V, at the full precision of the LIGO algorithm library).
const COEF := {
	"rho1": [3931.8979897196696, -17395.758706812805, 3132.375545898835, 343965.86092361377, -1216256.5819981997, -70698.00600428853, 1383907.177859705, -3966276.1890979446, -60017.52423652596, 803515.1181825735, -2091710.365941658],
	"rho2": [-40105.47653771657, 112253.0169706701, 23561.696065836168, -3476180.699403351, 11375936.70849482, 754313.1127166454, -13084760.44625268, 36444584.853928134, 596226.612472288, -7427790.1143564405, 18928977.514040343],
	"rho3": [83208.35471266537, -191237.7264145924, -210916.2454782992, 8717975.08352568, -26914942.420669552, -1988980.6527362722, 30888029.960154563, -83908702.79256162, -1453503.1953446497, 17063528.990822166, -42748659.731120914],
	"v2": [0.8149838730507785, 2.5747553517454658, 1.1610198035496786, -2.3627771785551537, 6.771038707057573, 0.7570782938606834, -2.7256896890432474, 7.1140380397149965, 0.1766934149293479, -0.7978690983168183, 2.1162391502005153],
	"gamma1": [0.006927402739328343, 0.03020474290328911, 0.006308024337706171, -0.12074130661131138, 0.26271598905781324, 0.0034151773647198794, -0.10779338611188374, 0.27098966966891747, 0.0007374185938559283, -0.02749621038376281, 0.0733150789135702],
	"gamma2": [1.010344404799477, 0.0008993122007234548, 0.283949116804459, -4.049752962958005, 13.207828172665366, 0.10396278486805426, -7.025059158961947, 24.784892370130475, 0.03093202475605892, -2.6924023896851663, 9.609374464684983],
	"gamma3": [1.3081615607036106, -0.005537729694807678, -0.06782917938621007, -0.6689834970767117, 3.403147966134083, -0.05296577374411866, -0.9923793203111362, 4.820681208409587, -0.006134139870393713, -0.38429253308696365, 1.7561754421985984],
	"sigma1": [2096.551999295543, 1463.7493168261553, 1312.5493286098522, 18307.330017082117, -43534.1440746107, -833.2889543511114, 32047.31997183187, -108609.45037520859, 452.25136398112204, 8353.439546391714, -44531.3250037322],
	"sigma2": [-10114.056472621156, -44631.01109458185, -6541.308761668722, -266959.23419307504, 686328.3229317984, 3405.6372187679685, -437507.7208209015, 1631817.1307344697, -7462.648563007646, -114585.25177153319, 674402.4689098676],
	"sigma3": [22933.658273436497, 230960.00814979506, 14961.083974183695, 1194018.1342318142, -3104223.9693052764, -3038.166617199259, 1872032.2849093592, -7309145.012085539, 42738.22871475411, 467502.018616601, -3064853.498512499],
	"sigma4": [-14621.71522218357, -377812.8579387104, -9608.682631509726, -1710892.5257214056, 4332924.601416521, -22366.683262266528, -2501971.6386377467, 10274495.902259542, -85360.30079034246, -570025.3441737515, 4396844.346849777],
	"beta1": [97.89747327985583, -42.659730877489224, 153.48421037904913, -1417.0620760768954, 2752.8614143665027, 138.7406469558649, -1433.6585075135881, 2857.7418952430758, 41.025109467376126, -423.680737974639, 850.3594335657173],
	"beta2": [-3.282701958759534, -9.051384468245866, -12.415449742258042, 55.4716447709787, -106.05109938966335, -11.953044553690658, 76.80704618365418, -155.33172948098394, -3.4129261592393263, 25.572377569952536, -54.408036707740465],
	"beta3": [-2.5156429818799565e-05, 1.9750256942201327e-05, -1.8370671469295915e-05, 2.1886317041311973e-05, 8.250240316860033e-05, 7.157371250566708e-06, -5.5780000112270685e-05, 0.00019142082884072178, 5.447166261464217e-06, -3.220610095021982e-05, 7.974016714984341e-05],
	"alpha1": [43.31514709695348, 638.6332679188081, -32.85768747216059, 2415.8938269370315, -5766.875169379177, -61.85459307173841, 2953.967762459948, -8986.29057591497, -21.571435779762044, 981.2158224673428, -3239.5664895930286],
	"alpha2": [-0.07020209449091723, -0.16269798450687084, -0.1872514685185499, 1.138313650449945, -2.8334196304430046, -0.17137955686840617, 1.7197549338119527, -4.539717148261272, -0.049983437357548705, 0.6062072055948309, -1.682769616644546],
	"alpha3": [9.5988072383479, -397.05438595557433, 16.202126189517813, -1574.8286986717037, 3600.3410843831093, 27.092429659075467, -1786.482357315139, 5152.919378666511, 11.175710130033895, -577.7999423177481, 1808.730762932043],
	"alpha4": [-0.02989487384493607, 1.4022106448583738, -0.07356049468633846, 0.8337006542278661, 0.2240008282397391, -0.055202870001177226, 0.5667186343606578, 0.7186931973380503, -0.015507437354325743, 0.15750322779277187, 0.21076815715176228],
	"alpha5": [0.9974408278363099, -0.007884449714907203, -0.059046901195591035, 1.3958712396764088, -4.516631601676276, -0.05585343136869692, 1.7516580039343603, -5.990208965347804, -0.017945336522161195, 0.5965097794825992, -2.0608879367971804],
}

## Final spin, M_f f and M_f/(2πτ) of the ℓ=m=2, n=0 mode: Leaver's continued fraction,
## agreeing with Berti, Cardoso & Will 2006, Table II.
const QNM := [
	[-0.990, 0.0464902, 0.0140140], [-0.950, 0.0468479, 0.0140305], [-0.900, 0.0473079, 0.0140503], [-0.800, 0.0482738, 0.0140872], [-0.700, 0.0493075, 0.0141198], [-0.600, 0.0504177, 0.0141476], [-0.500, 0.0516151, 0.0141698], [-0.400, 0.0529123, 0.0141857], [-0.300, 0.0543248, 0.0141942], [-0.200, 0.0558717, 0.0141938], [-0.100, 0.0575771, 0.0141829], [0.000, 0.0594717, 0.0141588], [0.100, 0.0615958, 0.0141180], [0.200, 0.0640034, 0.0140552], [0.300, 0.0667697, 0.0139625], [0.400, 0.0700030, 0.0138277], [0.450, 0.0718429, 0.0137384], [0.500, 0.0738675, 0.0136298], [0.550, 0.0761135, 0.0134967], [0.600, 0.0786297, 0.0133316], [0.620, 0.0797259, 0.0132545], [0.640, 0.0808809, 0.0131697], [0.660, 0.0821010, 0.0130764], [0.670, 0.0827376, 0.0130261], [0.680, 0.0833932, 0.0129731], [0.690, 0.0840689, 0.0129174], [0.700, 0.0847660, 0.0128586], [0.720, 0.0862292, 0.0127309], [0.740, 0.0877947, 0.0125880], [0.760, 0.0894770, 0.0124271], [0.780, 0.0912939, 0.0122448], [0.800, 0.0932675, 0.0120368], [0.820, 0.0954262, 0.0117975], [0.840, 0.0978069, 0.0115193], [0.860, 0.1004596, 0.0111920], [0.880, 0.1034536, 0.0108009], [0.900, 0.1068907, 0.0103243], [0.920, 0.1109302, 0.0097273], [0.940, 0.1158449, 0.0089495], [0.950, 0.1187805, 0.0084589], [0.960, 0.1221791, 0.0078676], [0.970, 0.1262430, 0.0071286], [0.980, 0.1313712, 0.0061482], [0.990, 0.1386069, 0.0046776], [0.995, 0.1441409, 0.0034872]
]

var m1 := 0.0            # detector-frame solar masses, m1 ≥ m2
var m2 := 0.0
var chi1 := 0.0
var chi2 := 0.0
var lam1 := 0.0
var lam2 := 0.0
var kind := "bbh"
var mtot := 0.0
var eta := 0.0
var mchirp := 0.0
var ms := 0.0            # total mass in seconds
var final_spin := 0.0
var radiated := 0.0      # share of the total mass
var f_ring := 0.0        # Mf
var f_damp := 0.0
var f_peak := 0.0
var f_end := 0.0         # Hz where the model stops
var _c := {}
var _ph := PackedFloat64Array()   # PN phase coefficients φ0…φ7
var _am := PackedFloat64Array()   # PN amplitude coefficients A0…A6
var _dl := PackedFloat64Array()   # the intermediate amplitude's quartic
var _b0 := 0.0
var _b1 := 0.0
var _a0 := 0.0
var _a1 := 0.0
var _shift := 0.0        # s taken off the phase's slope so that t = 0 is the peak
var _fa := 0.018
var _fb := 0.0
var _tide := [0.0, 0.0]

static func bbh(a: float, b: float, s1 := 0.0, s2 := 0.0) -> GwWaveform:
	var w := GwWaveform.new()
	w._setup(a, b, s1, s2)
	w._phenom()
	return w

static func bns(a: float, b: float, l1 := 0.0, l2 := 0.0, s1 := 0.0, s2 := 0.0) -> GwWaveform:
	var w := GwWaveform.new()
	w.kind = "bns"
	w.lam1 = l1 if a >= b else l2
	w.lam2 = l2 if a >= b else l1
	w._setup(a, b, s1, s2)
	var t := tidal(w.m1, w.m2, w.lam1, w.lam2)
	w._tide = [-39.0 / 2.0 * t[0], -3115.0 / 64.0 * t[0] + 6595.0 / 364.0 * sqrt(1.0 - 4.0 * w.eta) * t[1]]
	w.f_end = 1.0 / (pow(6.0, 1.5) * PI * w.ms)
	return w

## Component masses of a chirp mass and mass ratio q = m2/m1 ≤ 1.
static func masses(mc: float, q: float) -> Array:
	var a := mc * pow(1.0 + q, 0.2) / pow(q, 0.6)
	return [a, a * q]

static func chirp_mass(a: float, b: float) -> float:
	return pow(a * b, 0.6) / pow(a + b, 0.2)

## [Λ̃, δΛ̃] of a neutron-star pair, a ≥ b (Wade et al. 2014, eqs 5 and 6).
static func tidal(a: float, b: float, l1: float, l2: float) -> Array:
	var e := a * b / ((a + b) * (a + b))
	var d := sqrt(maxf(1.0 - 4.0 * e, 0.0))
	return [8.0 / 13.0 * ((1.0 + 7.0 * e - 31.0 * e * e) * (l1 + l2) + d * (1.0 + 9.0 * e - 11.0 * e * e) * (l1 - l2)),
		0.5 * (d * (1.0 - 13272.0 / 1319.0 * e + 8944.0 / 1319.0 * e * e) * (l1 + l2)
			+ (1.0 - 15910.0 / 1319.0 * e + 32850.0 / 1319.0 * e * e + 3380.0 / 1319.0 * e * e * e) * (l1 - l2))]

func _setup(a: float, b: float, s1: float, s2: float) -> void:
	m1 = maxf(a, b)
	m2 = minf(a, b)
	chi1 = s1 if a >= b else s2
	chi2 = s2 if a >= b else s1
	mtot = m1 + m2
	eta = minf(m1 * m2 / (mtot * mtot), 0.25)
	mchirp = chirp_mass(m1, m2)
	ms = mtot * MSUN_S
	var d := sqrt(maxf(1.0 - 4.0 * eta, 0.0))
	var cs := (chi1 + chi2) / 2.0
	var ca := (chi1 - chi2) / 2.0
	var e2 := eta * eta
	var e3 := e2 * eta
	var p2 := PI * PI
	# Khan et al. 2016, appendix B. The logarithms of φ5 and φ6 are added where f is known.
	_ph = PackedFloat64Array([1.0, 0.0, 3715.0 / 756.0 + 55.0 / 9.0 * eta,
		-16.0 * PI + 113.0 / 3.0 * d * ca + (113.0 / 3.0 - 76.0 / 3.0 * eta) * cs,
		15293365.0 / 508032.0 + 27145.0 / 504.0 * eta + 3085.0 / 72.0 * e2 + (-405.0 / 8.0 + 200.0 * eta) * ca * ca - 405.0 / 4.0 * d * ca * cs + (-405.0 / 8.0 + 2.5 * eta) * cs * cs,
		38645.0 / 756.0 * PI - 65.0 / 9.0 * PI * eta + d * (-732985.0 / 2268.0 - 140.0 / 9.0 * eta) * ca + (-732985.0 / 2268.0 + 24260.0 / 81.0 * eta + 340.0 / 9.0 * e2) * cs,
		11583231236531.0 / 4694215680.0 - 6848.0 / 21.0 * GAMMA_E - 640.0 / 3.0 * p2 + (-15737765635.0 / 3048192.0 + 2255.0 / 12.0 * p2) * eta + 76055.0 / 1728.0 * e2 - 127825.0 / 1296.0 * e3
			+ 2270.0 / 3.0 * PI * d * ca + (2270.0 * PI / 3.0 - 520.0 * PI * eta) * cs,
		77096675.0 / 254016.0 * PI + 378515.0 / 1512.0 * PI * eta - 74045.0 / 756.0 * PI * e2 + d * (-25150083775.0 / 3048192.0 + 26804935.0 / 6048.0 * eta - 1985.0 / 48.0 * e2) * ca
			+ (-25150083775.0 / 3048192.0 + 10566655595.0 / 762048.0 * eta - 1042165.0 / 3024.0 * e2 + 5345.0 / 36.0 * e3) * cs])
	_am = PackedFloat64Array([1.0, 0.0, -323.0 / 224.0 + 451.0 / 168.0 * eta,
		27.0 / 8.0 * d * ca + (27.0 / 8.0 - 11.0 / 6.0 * eta) * cs,
		-27312085.0 / 8128512.0 - 1975055.0 / 338688.0 * eta + 105271.0 / 24192.0 * e2 + (-81.0 / 32.0 + 8.0 * eta) * ca * ca - 81.0 / 16.0 * d * ca * cs + (-81.0 / 32.0 + 17.0 / 8.0 * eta) * cs * cs,
		-85.0 / 64.0 * PI + 85.0 / 16.0 * PI * eta + d * (285197.0 / 16128.0 - 1579.0 / 4032.0 * eta) * ca + (285197.0 / 16128.0 - 15317.0 / 672.0 * eta - 2227.0 / 1008.0 * e2) * cs,
		-177520268561.0 / 8583708672.0 + (545384828789.0 / 5007163392.0 - 205.0 / 48.0 * p2) * eta - 3248849057.0 / 178827264.0 * e2 + 34473079.0 / 6386688.0 * e3
			+ (1614569.0 / 64512.0 - 1873643.0 / 16128.0 * eta + 2167.0 / 42.0 * e2) * ca * ca + (31.0 / 12.0 * PI - 7.0 / 3.0 * PI * eta) * cs
			+ (1614569.0 / 64512.0 - 61391.0 / 1344.0 * eta + 57451.0 / 4032.0 * e2) * cs * cs + d * ca * (31.0 / 12.0 * PI + (1614569.0 / 32256.0 - 165961.0 / 2688.0 * eta) * cs)])

# FINAL STATE

## The remnant's dimensionless spin (Husa et al. 2016, eq. 3.6).
static func spin_after(e: float, s1: float, s2: float) -> float:
	var d := sqrt(maxf(1.0 - 4.0 * e, 0.0))
	var a := (1.0 + d) / 2.0
	var b := (1.0 - d) / 2.0
	var s := a * a * s1 + b * b * s2
	return e * (3.4641016151377544 - 4.399247300629289 * e + 9.397292189321194 * e * e - 13.180949901606242 * e * e * e
		+ s * ((1.0 / e - 0.0850917821418767 - 5.837029316602263 * e) + (0.1014665242971878 - 2.0967746996832157 * e) * s
		+ (-1.3546806617824356 + 4.108962025369336 * e) * s * s + (-0.8676969352555539 + 2.064046835273906 * e) * s * s * s))

## The share of the total mass radiated (eqs 3.7 and 3.8; its spin variable is normalised differently).
static func radiated_after(e: float, s1: float, s2: float) -> float:
	var d := sqrt(maxf(1.0 - 4.0 * e, 0.0))
	var a := (1.0 + d) / 2.0
	var b := (1.0 - d) / 2.0
	var s := (a * a * s1 + b * b * s2) / (a * a + b * b)
	return (0.055974469826360077 * e + 0.5809510763115132 * e * e - 0.9606726679372312 * e * e * e + 3.352411249771192 * e * e * e * e) \
		* (1.0 + (-0.0030302335878845507 - 2.0066110851351073 * e + 7.7050567802399215 * e * e) * s) \
		/ (1.0 + (-0.6714403054720589 - 1.4756929437702908 * e + 7.304676214885011 * e * e) * s)

## [M_f f, M_f/(2πτ)] of a remnant of spin `a`.
static func ringdown(a: float) -> Array:
	var i := 0
	while i < QNM.size() - 2 and float(QNM[i + 1][0]) < a: i += 1
	var u := clampf((a - QNM[i][0]) / (QNM[i + 1][0] - QNM[i][0]), 0.0, 1.0)
	return [lerpf(QNM[i][1], QNM[i + 1][1], u), lerpf(QNM[i][2], QNM[i + 1][2], u)]

func final_mass() -> float:
	return mtot * (1.0 - radiated)

# PHENOMD

func _phenom() -> void:
	var chi := (m1 * chi1 + m2 * chi2) / mtot - 38.0 * eta / 113.0 * (chi1 + chi2)
	var x := chi - 1.0
	for k: String in COEF:
		var l: Array = COEF[k]
		_c[k] = l[0] + l[1] * eta + x * (l[2] + l[3] * eta + l[4] * eta * eta) + x * x * (l[5] + l[6] * eta + l[7] * eta * eta) \
			+ x * x * x * (l[8] + l[9] * eta + l[10] * eta * eta)
	final_spin = spin_after(eta, chi1, chi2)
	radiated = radiated_after(eta, chi1, chi2)
	var r := ringdown(final_spin)
	f_ring = r[0] / (1.0 - radiated)
	f_damp = r[1] / (1.0 - radiated)
	f_end = F_CUT / ms
	var g2: float = _c.gamma2
	var g3: float = _c.gamma3
	f_peak = absf(f_ring + f_damp * g3 * ((sqrt(1.0 - g2 * g2) - 1.0) if g2 < 1.0 else -1.0) / g2)
	# The quartic between the inspiral's and the merger's amplitudes: two values, two slopes
	# and the fitted value halfway.
	var f1 := 0.014
	var h := 1e-7
	var rows := []
	for row: Array in [[f1, _a_ins(f1)], [0.5 * (f1 + f_peak), _c.v2], [f_peak, _a_mr(f_peak)]]:
		rows.append([1.0, row[0], pow(row[0], 2.0), pow(row[0], 3.0), pow(row[0], 4.0), row[1]])
	for row: Array in [[f1, (_a_ins(f1 + h) - _a_ins(f1 - h)) / (2.0 * h)], [f_peak, (_a_mr(f_peak + h) - _a_mr(f_peak - h)) / (2.0 * h)]]:
		rows.append([0.0, 1.0, 2.0 * row[0], 3.0 * pow(row[0], 2.0), 4.0 * pow(row[0], 3.0), row[1]])
	_dl = PackedFloat64Array(_solve(rows))
	# The three pieces of the phase meet with equal value and slope.
	_fb = 0.5 * f_ring
	_b1 = _p_ins(_fa)[1] - _p_int(_fa)[1]
	_b0 = _p_ins(_fa)[0] - _p_int(_fa)[0] - _b1 * _fa
	var j := _p_int(_fb)
	var m := _p_mr(_fb)
	_a1 = j[1] + _b1 - m[1]
	_a0 = j[0] + _b0 + _b1 * _fb - m[0] - _a1 * _fb
	_shift = _p_mr(f_peak)[1] * ms / TAU + _a1 * ms / TAU
	_shift += _strain_peak()

## Where |h(t)| peaks once the phase's slope at f_peak is taken off: some milliseconds early.
func _strain_peak() -> float:
	# 8000 M hold the signal from Mf = 0.006, or its start would wrap onto the merger.
	var df := 1.0 / (8000.0 * ms)
	var n := 4096
	var z := tilde(df, n / 2, 1.0, 0.0, 0.006 / ms, 0.003 / ms)
	var re: PackedFloat64Array = (z[0] as PackedFloat64Array).duplicate()
	var im: PackedFloat64Array = (z[1] as PackedFloat64Array).duplicate()
	re.resize(n)
	im.resize(n)
	z = GwDsp.cfft(re, im, true)
	re = z[0]
	im = z[1]
	var at := 0
	var best := -1.0
	for i in n:
		var e := re[i] * re[i] + im[i] * im[i]
		if e > best:
			best = e
			at = i
	var a := sqrt(re[(at + n - 1) % n] ** 2 + im[(at + n - 1) % n] ** 2)
	var b := sqrt(best)
	var c := sqrt(re[(at + 1) % n] ** 2 + im[(at + 1) % n] ** 2)
	var i := at + 0.5 * (a - c) / (a - 2.0 * b + c)
	if i > n / 2: i -= n
	return i / (n * df)

static func _solve(r: Array) -> Array:
	var n := r.size()
	for i in n:
		var j := i
		for k in range(i, n):
			if absf(r[k][i]) > absf(r[j][i]): j = k
		var t: Array = r[i]
		r[i] = r[j]
		r[j] = t
		for k in n:
			if k == i: continue
			var q: float = r[k][i] / r[i][i]
			for l in range(i, n + 1): r[k][l] -= q * r[i][l]
	return range(n).map(func(i): return r[i][n] / r[i][i])

func _a_ins(f: float) -> float:
	var u := pow(PI * f, 1.0 / 3.0)
	var s := 0.0
	for i in range(6, -1, -1): s = s * u + _am[i]
	return s + _c.rho1 * pow(f, 7.0 / 3.0) + _c.rho2 * pow(f, 8.0 / 3.0) + _c.rho3 * f * f * f

func _a_mr(f: float) -> float:
	var w: float = _c.gamma3 * f_damp
	return _c.gamma1 * w / ((f - f_ring) * (f - f_ring) + w * w) * exp(-_c.gamma2 * (f - f_ring) / w)

## [φ, dφ/d(Mf)] of the inspiral: the PN series, and PhenomD's four further terms.
func _p_ins(f: float) -> Array:
	var v := pow(PI * f, 1.0 / 3.0)
	var l := log(PI * f)
	var s := 0.0
	var d := 0.0
	var p := 1.0
	for i in 8:
		var c := _ph[i]
		var extra := 0.0
		if i == 5:
			extra = _ph[5]
			c += _ph[5] * l
		elif i == 6:
			extra = -6848.0 / 63.0
			c += extra * (l + log(64.0))
		s += c * p
		d += ((i - 5.0) / 3.0 * c + extra) * p
		p *= v
	if kind == "bns":
		# x⁵ and x⁶ of the tidal phase over the same leading term, x = v².
		s += _tide[0] * pow(v, 10.0) + _tide[1] * pow(v, 12.0)
		d += 5.0 / 3.0 * _tide[0] * pow(v, 10.0) + 7.0 / 3.0 * _tide[1] * pow(v, 12.0)
	var k := 3.0 / (128.0 * eta) * pow(v, -5.0)
	s = -PI / 4.0 + k * s
	d = k * d / f
	if kind == "bbh":
		var c3 := pow(f, 1.0 / 3.0)
		s += (_c.sigma1 * f + 0.75 * _c.sigma2 * f * c3 + 0.6 * _c.sigma3 * f * c3 * c3 + 0.5 * _c.sigma4 * f * f) / eta
		d += (_c.sigma1 + _c.sigma2 * c3 + _c.sigma3 * c3 * c3 + _c.sigma4 * f) / eta
	return [s, d]

func _p_int(f: float) -> Array:
	return [(_c.beta1 * f + _c.beta2 * log(f) - _c.beta3 / 3.0 * pow(f, -3.0)) / eta, (_c.beta1 + _c.beta2 / f + _c.beta3 * pow(f, -4.0)) / eta]

func _p_mr(f: float) -> Array:
	var u: float = f - _c.alpha5 * f_ring
	return [(_c.alpha1 * f - _c.alpha2 / f + 4.0 / 3.0 * _c.alpha3 * pow(f, 0.75) + _c.alpha4 * atan(u / f_damp)) / eta,
		(_c.alpha1 + _c.alpha2 / (f * f) + _c.alpha3 * pow(f, -0.25) + _c.alpha4 * f_damp / (f_damp * f_damp + u * u)) / eta]

## φ and its slope at Mf = `f`, with nothing taken off.
func phase(f: float) -> Array:
	if kind == "bns" or f < _fa: return _p_ins(f)
	if f < _fb:
		var i := _p_int(f)
		return [i[0] + _b0 + _b1 * f, i[1] + _b1]
	var m := _p_mr(f)
	return [m[0] + _a0 + _a1 * f, m[1] + _a1]

## A(Mf), dimensionless.
func amplitude(f: float) -> float:
	var a := 0.0
	# TaylorF2 as the searches use it: the leading-order amplitude.
	if kind == "bns": a = 1.0
	elif f < 0.014: a = _a_ins(f)
	elif f < f_peak: a = _dl[0] + f * (_dl[1] + f * (_dl[2] + f * (_dl[3] + f * _dl[4])))
	else: a = _a_mr(f)
	return a * sqrt(2.0 * eta / 3.0) * pow(PI, -1.0 / 6.0) * pow(f, -7.0 / 6.0)

## Strain per Hz of a face-on source overhead at `mpc`, for A = 1.
func scale(mpc: float) -> float:
	return 2.0 * sqrt(5.0 / (64.0 * PI)) * ms * ms / (MPC_S * mpc)

# WHAT THE REST USES

## h̃₀ on bins 0…n−1 of `df`: [re, im], strain/Hz, for luminosity distance `mpc`. The signal's
## t = 0 falls `t` seconds after the stretch's start; nothing below `f_low`, from where it comes in
## over `soft` Hz (a hard edge there rings through h(t); a matched filter's template needs none).
func tilde(df: float, n: int, mpc: float, t := 0.0, f_low := 20.0, soft := 0.0) -> Array:
	var re := PackedFloat64Array()
	var im := PackedFloat64Array()
	re.resize(n)
	im.resize(n)
	var g := scale(mpc)
	var slope := TAU * (t - _shift)
	for k in range(maxi(ceili(f_low / df), 1), mini(n, int(f_end / df) + 1)):
		var f := k * df
		var x := f * ms
		var a := g * amplitude(x)
		if f < f_low + soft: a *= 0.5 - 0.5 * cos(PI * (f - f_low) / soft)
		var p: float = phase(x)[0] + slope * f
		re[k] = a * cos(p)
		im[k] = -a * sin(p)
	return [re, im]

## Seconds from t = 0 at which the inspiral passes gravitational-wave frequency `f_hz`
## (stationary phase; past the merger it stops meaning a time).
func time_of(f_hz: float) -> float:
	return phase(f_hz * ms)[1] * ms / TAU - _shift

## The complex factor [a, b] that a detector's response puts on h̃₀: h̃ = (a + ib) h̃₀, from
## F₊, F×, the cosine of the inclination and the orbital phase at coalescence.
static func project(fp: float, fx: float, cosi: float, phi := 0.0) -> Array:
	var a := fp * 0.5 * (1.0 + cosi * cosi)
	var b := -fx * cosi
	return [a * cos(phi) + b * sin(phi), b * cos(phi) - a * sin(phi)]

## h(t): the two phases of h₀ a quarter-cycle apart, [cosine, sine], sampled at `fs` over `n`
## samples with t = 0 at sample `at`. Needs n/fs longer than the signal from `f_low`.
func series(fs: float, n: int, at: float, mpc: float, f_low := 20.0) -> Array:
	var z := tilde(fs / n, n / 2 + 1, mpc, at / fs, f_low, 0.3 * f_low)
	var re: PackedFloat64Array = z[0]
	var im: PackedFloat64Array = z[1]
	var qr := PackedFloat64Array()
	var qi := PackedFloat64Array()
	qr.resize(re.size())
	qi.resize(re.size())
	# −i h̃₀
	for k in re.size():
		qr[k] = im[k]
		qi[k] = -re[k]
	return [GwDsp.series(re, im, n, fs), GwDsp.series(qr, qi, n, fs)]

## Kepler's separation (km) for the binary's detector-frame mass at gravitational-wave
## frequency `f_hz`: the rule of the discovery paper's Fig. 2. Not a coordinate distance near merger.
static func separation(m: float, f_hz: float) -> float:
	return pow(m * MSUN_S / pow(PI * f_hz, 2.0), 1.0 / 3.0) * 299792.458

## (G M π f / c³)^(1/3), the effective velocity over c of the same figure.
static func speed(m: float, f_hz: float) -> float:
	return pow(m * MSUN_S * PI * f_hz, 1.0 / 3.0)
