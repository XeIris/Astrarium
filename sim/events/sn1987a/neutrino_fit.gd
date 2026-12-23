class_name NeutrinoFit
extends RefCounted

# What the marked events say: the temperature and energy of the electron antineutrinos from
# how hard they hit (inverse beta decay, ν̄e + p → n + e⁺, through each detector's published
# efficiency), and how heavy a neutrino can be before the slow ones would have fallen behind.
# An event is [t (s), E, σ (MeV)]. docs/physics/sn1987a.md.

const MEV_ERG := 6.241509e5
const E_REF := 5.0e52          # erg in ν̄e the tables are built for
const DE := 1.0                # MeV
const N_E := 100
const T0 := 1.5
const DT := 0.1
const N_T := 86
static var _tables := {}

## Vissani 2015's fit to the inverse-beta cross section, cm², for a neutrino of `en` MeV.
static func cross_section(en: float) -> float:
	var ee := en - 1.293
	if ee <= 0.511: return 0.0
	var x := log(en)
	return 1e-43 * exp(-0.07056 * x + 0.02018 * x * x - 0.001953 * pow(x, 4.0)) * sqrt(ee * ee - 0.261121) * ee

## Positrons per MeV expected at true positron energy `ee`, for `erg` in ν̄e at temperature `tk`
## (MeV) and `kpc`: the fluence ∝ E² e^(−E/T), mean energy 3T.
static func spectrum(det: String, ee: float, tk: float, erg := E_REF, kpc := 50.0) -> float:
	var d: Dictionary = SnData.DETECTORS[det]
	var en := ee + 1.293
	var r := kpc * SnData.KPC_CM
	var flux := erg * MEV_ERG / (3.0 * tk) / (4.0 * PI * r * r) * en * en * exp(-en / tk) / (2.0 * pow(tk, 3.0))
	return float(d.protons) * flux * cross_section(en) * SnData.efficiency(det, ee)

## Events expected, dead time left out, as the published counts do.
static func expected(det: String, tk: float, erg := E_REF, kpc := 50.0) -> float:
	var s := 0.0
	for i in 1200: s += spectrum(det, (i + 0.5) * 0.1, tk, erg, kpc) * 0.1
	return s

## The spectrum on the grid of energies at every temperature, live time included, and its sum.
static func table(det: String) -> Array:
	if _tables.has(det): return _tables[det]
	var rows: Array[PackedFloat64Array] = []
	var sums := PackedFloat64Array()
	var live := float(SnData.DETECTORS[det].live)
	for k in N_T:
		var row := PackedFloat64Array()
		row.resize(N_E)
		var s := 0.0
		for i in N_E:
			row[i] = live * spectrum(det, (i + 0.5) * DE, T0 + k * DT) * DE
			s += row[i]
		rows.append(row)
		sums.append(s)
	_tables[det] = [rows, sums]
	return _tables[det]

## Maximum likelihood over temperature and energy for {"kii": [events], "imb": [events]}:
## {t, t_lo, t_hi, e (1e52 erg), e_lo, e_hi, n, curve ([T, ΔlnL]), mean}, or {} under 3 events,
## or {n, mean, none} when no temperature fits them.
## Each measured energy is a Gaussian about the true one, its σ scaled as √E.
static func fit(events: Dictionary) -> Dictionary:
	var total := 0
	var sum_e := 0.0
	for det: String in events:
		for ev: Array in events[det]:
			total += 1
			sum_e += float(ev[1])
	if total < 3: return {}
	var shape := PackedFloat64Array()   # Σ ln of each event's rate at the reference energy
	var need := PackedFloat64Array()    # events expected at the reference energy
	shape.resize(N_T)
	need.resize(N_T)
	for det: String in events:
		if (events[det] as Array).is_empty() and det != "kii" and det != "imb": continue
		var tab := table(det)
		for k in N_T: need[k] += (tab[1] as PackedFloat64Array)[k]
		for ev: Array in events[det]:
			var g := PackedFloat64Array()
			g.resize(N_E)
			var a := N_E
			var b := 0
			for i in N_E:
				var x := (i + 0.5) * DE
				var s := float(ev[2]) * sqrt(x / float(ev[1]))
				g[i] = exp(-0.5 * pow((float(ev[1]) - x) / s, 2.0)) / s
				if g[i] > 1e-9:
					a = mini(a, i)
					b = i
			for k in N_T:
				var row: PackedFloat64Array = tab[0][k]
				var p := 0.0
				for i in range(a, b + 1): p += row[i] * g[i]
				shape[k] += log(maxf(p, 1e-300))
	# At each temperature the best energy makes the expected count the observed one.
	var ln := PackedFloat64Array()
	ln.resize(N_T)
	var top := 0
	for k in N_T:
		ln[k] = shape[k] + total * log(total / need[k]) - total
		if ln[k] > ln[top]: top = k
	var tk := _peak(ln, top)
	var out := {"n": total, "mean": sum_e / total, "t": T0 + tk * DT}
	# The best fit at an end of the grid is no fit: muons, or the background, were marked.
	if top == 0 or top == N_T - 1: return {"n": total, "mean": sum_e / total, "none": true}
	out.t_lo = T0 + _cross(ln, top, -1, 0.5) * DT
	out.t_hi = T0 + _cross(ln, top, 1, 0.5) * DT
	out.e = 5.0 * total / _at(need, tk)
	# The energy's own error, the temperature free: ln L(A, T) = shape + n ln A − A·need.
	var best := ln[top]
	for side: float in [-1.0, 1.0]:
		var f := 1.0
		for i in 400:
			f += side * 0.01
			if f <= 0.02: break
			var a := out.e / 5.0 * f as float
			var got := -INF
			for k in N_T: got = maxf(got, shape[k] + total * log(a) - a * need[k])
			if best - got > 0.5: break
		out["e_lo" if side < 0.0 else "e_hi"] = out.e * f
	var curve := PackedVector2Array()
	for k in N_T: curve.append(Vector2(T0 + k * DT, ln[k] - best))
	out.curve = curve
	return out

static func _peak(y: PackedFloat64Array, k: int) -> float:
	if k <= 0 or k >= y.size() - 1: return float(k)
	var d := y[k - 1] - 2.0 * y[k] + y[k + 1]
	return k + (0.5 * (y[k - 1] - y[k + 1]) / d if d < 0.0 else 0.0)

static func _at(y: PackedFloat64Array, x: float) -> float:
	var i := clampi(int(x), 0, y.size() - 2)
	return lerpf(y[i], y[i + 1], x - i)

static func _cross(y: PackedFloat64Array, top: int, step: int, drop: float) -> float:
	var k := top
	while k + step >= 0 and k + step < y.size():
		if y[top] - y[k + step] >= drop:
			return k + step * (drop - (y[top] - y[k])) / (y[k] - y[k + step])
		k += step
	return float(k)

# THE NEUTRINO'S MASS

## How far behind light a neutrino of `m_ev` and `e_mev` falls over `kpc`, s: (D/2c)(m/E)².
static func delay(m_ev: float, e_mev: float, kpc := 50.0) -> float:
	return kpc * SnData.KPC_CM / (2.0 * SnData.C_CM) * pow(m_ev / (e_mev * 1e6), 2.0)

const MASSES := [0.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 10.0, 12.0, 15.0, 20.0, 26.0]

## The mass above which the arrival times stop making sense, for a source that starts at once
## and dies away exponentially: −2 ln L for each mass, every start time and decay time allowed,
## the energies' errors included, and where it has risen by 2.71 (95 %, one-sided).
## {limit (eV), curve ([m, −2ΔlnL])}, or {}.
static func mass_limit(events: Dictionary) -> Dictionary:
	var used := 0
	for det: String in events: used += (events[det] as Array).size()
	if used < 5: return {}
	var lls := PackedFloat64Array()
	for m: float in MASSES:
		var by_tau := PackedFloat64Array()
		by_tau.resize(14)
		for det: String in events:
			var evs: Array = events[det]
			if evs.is_empty(): continue
			var got := _mass_one(evs, m)
			for j in 14: by_tau[j] += got[j]
		var top := -INF
		for j in 14: top = maxf(top, by_tau[j])
		lls.append(top)
	var best := -INF
	for x in lls: best = maxf(best, x)
	var curve := PackedVector2Array()
	var limit := NAN
	for i in MASSES.size():
		var y := 2.0 * (best - lls[i])
		if i > 0 and is_nan(limit) and y >= 2.71 and curve[i - 1].y < 2.71 and lls[i] < lls[i - 1]:
			limit = lerpf(MASSES[i - 1], MASSES[i], (2.71 - curve[i - 1].y) / (y - curve[i - 1].y))
		curve.append(Vector2(MASSES[i], y))
	return {"limit": limit, "curve": curve}

const _NODES := [-1.6, -0.8, 0.0, 0.8, 1.6]

## ln L of one detector's times at mass `m` for each of 14 decay times, its start time free.
static func _mass_one(evs: Array, m: float) -> PackedFloat64Array:
	var w := PackedFloat64Array()
	var wsum := 0.0
	for q: float in _NODES:
		w.append(exp(-0.5 * q * q))
		wsum += w[-1]
	# When each would have left, at each of five energies within its error.
	var left := PackedFloat64Array()
	var first := INF
	for ev: Array in evs:
		for q: float in _NODES:
			var en := maxf(float(ev[1]) + q * float(ev[2]), 2.0) + 1.293
			left.append(float(ev[0]) - delay(m, en))
		first = minf(first, float(ev[0]) - delay(m, float(ev[1]) + 1.293))
	var out := PackedFloat64Array()
	out.resize(14)
	out.fill(-INF)
	for s in 34:
		# Starts close below the first departure, then further and further before it.
		var t0 := first + 0.3 - 0.02 * (pow(1.2, s) - 1.0)
		for j in 14:
			var tau := 0.6 * pow(1.3, j)
			var l := 0.0
			for i in evs.size():
				var p := 0.0
				for k in 5:
					var x := left[i * 5 + k] - t0
					if x >= 0.0: p += w[k] * exp(-x / tau)
				l += log(maxf(p / wsum / tau, 1e-6))
			out[j] = maxf(out[j], l)
	return out

# ANOTHER BURST LIKE IT

## A burst drawn from the same physics in detector `det`: events [t, E, σ], in time order.
## Two parts of the light curve, 0.55 s and 4.65 s long (Pagliaroli et al. 2009), 40 : 60.
static func draw(det: String, tk: float, erg: float, rng: RandomNumberGenerator, kpc := 50.0) -> Array:
	var rows := PackedFloat64Array()
	var s := 0.0
	for i in 400:
		s += spectrum(det, (i + 0.5) * 0.25, tk, erg, kpc) * 0.25
		rows.append(s)
	var out := []
	for i in int(Imager.poisson(rng, s * float(SnData.DETECTORS[det].live))):
		var e := (rows.bsearch(rng.randf() * s) + rng.randf()) * 0.25
		var seen := maxf(rng.randfn(e, sqrt(float(SnData.DETECTORS[det].k_e) * e)), 2.0)
		out.append([-log(maxf(rng.randf(), 1e-12)) * (0.55 if rng.randf() < 0.4 else 4.65), seen, sqrt(float(SnData.DETECTORS[det].k_e) * seen)])
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out
