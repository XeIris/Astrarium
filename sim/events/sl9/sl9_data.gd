class_name Sl9Data
extends RefCounted

# Comet Shoemaker–Levy 9's fragments: when, where and how hard each hit Jupiter, as published.
# Times are UTC as received at Earth, light time included, and never have it added again.
# Latitudes are jovicentric, longitudes System III WEST. Sources and which columns are
# estimates: docs/physics/sl9.md.

## The clock's zero: fragment A's accepted time (Chodas & Yeomans 1996).
const EPOCH_DAY := [1994, 7, 16]
const EPOCH_S := 72640.0
const RE := 71492.0          # km, equatorial radius at 1 bar (IAU)
const RP := 66854.0          # km, polar
const FLAT_Q := RP / RE
## Local radius near 44° S, km: one degree of latitude there is 1210 km.
const R_SITE := 69300.0
const GM := 1.26686534e8     # km³/s²
## Gravity the published plume ballistics use, km/s² (Harrington & Deming 2001).
const G_JUP := 23.25e-3
const SPIN := 870.536        # °/day, System III

# [fragment, day, accepted UTC [h, m, s], ± s, predicted [d, h, m, s], lat °, lon III °W,
#  degrees behind Earth's limb, class]. Class 1 is the largest scar, 4 left none, 0 was lost
# before it hit. Chodas & Yeomans (1996); classes: Crawford (1997), after Hammel et al.
const ROWS := [
	["A", 16, [20, 10, 40], 60.0, [16, 19, 59, 40], -43.35, 184.0, 7.7, "2a"],
	["B", 17, [2, 50, 0], 180.0, [17, 2, 54, 13], -43.22, 67.0, 8.8, "3"],
	["C", 17, [7, 10, 50], 60.0, [17, 7, 2, 14], -43.47, 222.0, 7.1, "2a"],
	["D", 17, [11, 52, 30], 60.0, [17, 11, 47, 0], -43.53, 33.0, 7.1, "3"],
	["E", 17, [15, 11, 40], 120.0, [17, 15, 5, 31], -43.54, 153.0, 6.9, "2a"],
	["F", 18, [0, 35, 45], 300.0, [18, 0, 29, 21], -43.68, 135.0, 7.7, "4"],
	["G", 18, [7, 33, 33], 3.0, [18, 7, 28, 32], -43.66, 26.0, 6.4, "1"],
	["H", 18, [19, 31, 59], 1.0, [18, 19, 25, 53], -43.79, 99.0, 6.1, "2a"],
	["J", 19, [1, 35, 0], 3600.0, [19, 2, 40, 0], -43.75, 316.0, 6.0, "0"],
	["K", 19, [10, 24, 17], 2.0, [19, 10, 18, 32], -43.86, 278.0, 5.5, "1"],
	["L", 19, [22, 16, 49], 1.0, [19, 22, 8, 53], -43.96, 348.0, 5.1, "1"],
	["M", 20, [6, 0, 0], 600.0, [20, 5, 45, 0], -43.93, 264.0, 5.0, "0"],
	["N", 20, [10, 29, 20], 2.0, [20, 10, 20, 2], -44.31, 71.0, 5.1, "3"],
	["P2", 20, [15, 21, 11], 300.0, [20, 15, 16, 20], -44.69, 249.0, 5.8, "4"],
	["P1", 20, [16, 32, 35], 800.0, [20, 16, 30, 0], -45.02, 293.0, 6.9, "0"],
	["Q2", 20, [19, 44, 0], 60.0, [20, 19, 47, 11], -44.32, 46.0, 4.7, "3"],
	["Q1", 20, [20, 13, 53], 1.0, [20, 20, 4, 9], -44.00, 63.0, 4.3, "2b"],
	["R", 21, [5, 34, 57], 10.0, [21, 5, 28, 50], -44.10, 42.0, 4.1, "2b"],
	["S", 21, [15, 16, 30], 60.0, [21, 15, 12, 49], -44.22, 33.0, 4.0, "2c"],
	["T", 21, [18, 9, 56], 300.0, [21, 18, 3, 45], -45.01, 141.0, 5.7, "4"],
	["U", 21, [22, 0, 2], 300.0, [21, 21, 48, 30], -44.48, 278.0, 4.5, "4"],
	["V", 22, [4, 23, 20], 60.0, [22, 4, 16, 53], -44.47, 149.0, 4.2, "4"],
	["W", 22, [8, 6, 16], 1.0, [22, 7, 59, 45], -44.13, 283.0, 3.4, "2c"],
]

## Per class: scar outer radius, crescent's inner radius and core radius (km), then the
## debris' vertical optical depth at 890 nm in the core, streak and crescent. Class limits, G's
## core and crescent and the 3.2 are published; the rest are estimates scaled from them.
const CLASSES := {
	"1": {"out": 13000.0, "inn": 6000.0, "core": 1250.0, "tau": [3.2, 1.9, 1.1], "plume": 1.0},
	"2a": {"out": 8000.0, "inn": 4200.0, "core": 1000.0, "tau": [2.6, 1.4, 0.75], "plume": 0.5},
	"2b": {"out": 7000.0, "inn": 3900.0, "core": 900.0, "tau": [2.2, 1.2, 0.6], "plume": 0.35},
	"2c": {"out": 6000.0, "inn": 3400.0, "core": 850.0, "tau": [2.0, 1.0, 0.5], "plume": 0.3},
	"3": {"out": 2600.0, "inn": 2600.0, "core": 700.0, "tau": [1.1, 0.0, 0.0], "plume": 0.06},
	"4": {"out": 0.0, "inn": 0.0, "core": 0.0, "tau": [0.0, 0.0, 0.0], "plume": 0.0},
	"0": {"out": 0.0, "inn": 0.0, "core": 0.0, "tau": [0.0, 0.0, 0.0], "plume": 0.0},
}

## The expanding dark ring: 586 ± 125 km + 454 ± 20 m/s × t (Hammel et al. 1995; Harrington
## et al. 2004), seen 1.0–2.5 h after five impacts. The offsets from that line are G's own
## measured radius (3,700–3,750 km at 1 h 46 min) and, at the others, an estimate that keeps
## the mean on it.
const RING_V := 0.454
const RING_R0 := 586.0
const RING_SITES := {"A": -60.0, "E": -80.0, "G": 270.0, "Q1": -70.0, "R": -60.0}
## The slower inner ring at G and E: about half the speed, through G's 1,750 km.
const RING2_V := 0.227
const RING2_R0 := 310.0
const RING2_SITES := ["E", "G"]

## Plume tops, km above the clouds: 3,000 ± 300 for all four that Hubble caught, G about 3,100.
const PLUME_KM := 3000.0
const PLUME_G_KM := 3100.0

## Each flash's size against G's: the square root of its peak in Galileo's photometer (G 0.87,
## H 0.67, L 1.00, Q1 0.42) or camera (K, N, W); the others are estimates by class.
const FLASH := {"G": 1.0, "H": 0.88, "L": 1.07, "Q1": 0.70, "K": 1.05, "N": 0.65, "W": 0.7}
const FLASH_CLASS := {"1": 1.0, "2a": 0.8, "2b": 0.65, "2c": 0.6, "3": 0.4, "4": 0.3, "0": 0.0}

static var _rows := {}
static var _order: Array = []

static func _load() -> void:
	if not _rows.is_empty(): return
	var rows := {}
	for r: Array in ROWS:
		var h: Array = r[2]
		var q: Array = r[4]
		var c: Dictionary = CLASSES[r[8]]
		rows[r[0]] = {
			"key": r[0], "t": (int(r[1]) - 16) * 86400.0 + h[0] * 3600.0 + h[1] * 60.0 + h[2] - EPOCH_S, "sigma": r[3],
			"pred": (int(q[0]) - 16) * 86400.0 + q[1] * 3600.0 + q[2] * 60.0 + q[3] - EPOCH_S,
			"lat": float(r[5]), "lon_w": float(r[6]), "behind": float(r[7]), "class": r[8],
			"lost": r[8] == "0", "out": c.out, "inn": c.inn, "core": c.core, "tau": c.tau, "plume": c.plume,
			"flash": FLASH.get(r[0], FLASH_CLASS[r[8]]),
			"top": PLUME_G_KM if r[0] == "G" else PLUME_KM,
		}
	_order = rows.keys()
	_rows = rows

static func all() -> Dictionary:
	_load()
	return _rows

static func order() -> Array:
	_load()
	return _order

static func frag(key: String) -> Dictionary:
	_load()
	return _rows.get(key, {})

## The civil Julian date of the clock's zero.
static func epoch_jd() -> float:
	return Observatory.julian_day(EPOCH_DAY[0], EPOCH_DAY[1], EPOCH_DAY[2]) + EPOCH_S / 86400.0

## Seconds on the event's clock at TDB `tdb`, for an observer at Earth.
static func clock_of_tdb(tdb: float) -> float:
	return (EarthFrame.civil_of_tt(EarthFrame.tt_of_tdb(tdb)) - epoch_jd()) * 86400.0

static func tdb_of_clock(t: float) -> float:
	return EarthFrame.tdb_of_tt(EarthFrame.tt_of_civil(epoch_jd() + t / 86400.0))
