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

const MASS_STEP := 1.0
const N_MASS := 27
## Energies tried within each event's error: out to 2.8σ, in 9 steps.
const _SPAN := 2.8
const _N_NODES := 9
## How the source fades: a share of the events in a fast phase, and the two phases' lengths, s.
const _FAST := [0.0, 0.2, 0.4, 0.6]
const _TAU_FAST := [0.3, 0.55, 1.0]
const _TAU_SLOW := [2.8, 4.65, 7.5]
const _N_FADE := 36

## The mass the arrival times allow, for a source that starts at once and fades in two phases. What is not
## known is averaged over and not fitted, as Loredo & Lamb (2002) did: each detector's start, the fading, and
## the energies, weighted by the spectrum at `tk` MeV. Every mass is as likely beforehand.
## {limit: 95 % of the probability lies below it (eV), curve ([m, probability per eV])}, or {}.
static func mass_limit(events: Dictionary, tk := 3.9) -> Dictionary:
	var used := 0
	for det: String in events: used += (events[det] as Array).size()
	if used < 5: return {}
	var lls := PackedFloat64Array()
	for i in N_MASS:
		var by_tau := PackedFloat64Array()
		by_tau.resize(_N_FADE)
		for det: String in events:
			if (events[det] as Array).is_empty(): continue
			var got := _mass_one(det, events[det], i * MASS_STEP, tk)
			for j in _N_FADE: by_tau[j] += got[j]
		lls.append(_ln_sum(by_tau))
	var best := -INF
	for x in lls: best = maxf(best, x)
	var sum := PackedFloat64Array([0.0])
	for i in range(1, N_MASS): sum.append(sum[-1] + 0.5 * MASS_STEP * (exp(lls[i] - best) + exp(lls[i - 1] - best)))
	var curve := PackedVector2Array()
	var limit := NAN
	for i in N_MASS:
		curve.append(Vector2(i * MASS_STEP, exp(lls[i] - best) / sum[-1]))
		var want := 0.95 * sum[-1]
		if i > 0 and is_nan(limit) and sum[i] >= want: limit = MASS_STEP * (i - 1 + (want - sum[i - 1]) / (sum[i] - sum[i - 1]))
	return {"limit": limit, "curve": curve}

static func _ln_sum(x: PackedFloat64Array) -> float:
	var top := -INF
	for v in x: top = maxf(top, v)
	var s := 0.0
	for v in x: s += exp(v - top)
	return top + log(s)

## ln of the probability of one detector's times at mass `m`, for each way of fading.
static func _mass_one(det: String, evs: Array, m: float, tk: float) -> PackedFloat64Array:
	var w := PackedFloat64Array()
	# When each would have left, at each energy within its error, and the last moment at which all could have.
	var left := PackedFloat64Array()
	var last := INF
	for ev: Array in evs:
		var wsum := 0.0
		for k in _N_NODES:
			var ee := maxf(float(ev[1]) + lerpf(-_SPAN, _SPAN, k / (_N_NODES - 1.0)) * float(ev[2]), 2.0)
			left.append(float(ev[0]) - delay(m, ee + 1.293))
			var s := float(ev[2]) * sqrt(ee / float(ev[1]))
			w.append(spectrum(det, ee, tk) * exp(-0.5 * pow((float(ev[1]) - ee) / s, 2.0)) / s)
			wsum += w[-1]
		for k in _N_NODES: w[w.size() - 1 - k] /= wsum
		last = minf(last, left[-1])
	var sums: Array[PackedFloat64Array] = []
	for j in _N_FADE: sums.append(PackedFloat64Array())
	var fast := PackedFloat64Array(); fast.resize(evs.size() * 3)
	var slow := PackedFloat64Array(); slow.resize(evs.size() * 3)
	for s in 36:
		var t0 := last - 0.02 * (pow(1.2, s) - 1.0)
		for i in evs.size():
			for q in 3:
				var ff := 0.0
				var ss := 0.0
				for k in _N_NODES:
					var x := left[i * _N_NODES + k] - t0
					if x < 0.0: continue
					ff += w[i * _N_NODES + k] * exp(-x / _TAU_FAST[q])
					ss += w[i * _N_NODES + k] * exp(-x / _TAU_SLOW[q])
				fast[i * 3 + q] = ff / _TAU_FAST[q]
				slow[i * 3 + q] = ss / _TAU_SLOW[q]
		for j in _N_FADE:
			var share: float = _FAST[j / 9]
			var l := s * log(1.2)
			for i in evs.size(): l += log(maxf(share * fast[i * 3 + (j / 3) % 3] + (1.0 - share) * slow[i * 3 + j % 3], 1e-9))
			sums[j].append(l)
	var out := PackedFloat64Array()
	for j in _N_FADE: out.append(_ln_sum(sums[j]))
	return out

# ANOTHER BURST LIKE IT

## A burst drawn from the same physics in detector `det`: events [t, E, σ], in time order. `m_ev` gives its neutrinos a mass.
## Two parts of the light curve, 0.55 s and 4.65 s long (Pagliaroli et al. 2009), 40 : 60.
static func draw(det: String, tk: float, erg: float, rng: RandomNumberGenerator, kpc := 50.0, m_ev := 0.0) -> Array:
	var rows := PackedFloat64Array()
	var s := 0.0
	for i in 400:
		s += spectrum(det, (i + 0.5) * 0.25, tk, erg, kpc) * 0.25
		rows.append(s)
	var out := []
	for i in int(Imager.poisson(rng, s * float(SnData.DETECTORS[det].live))):
		var e := (rows.bsearch(rng.randf() * s) + rng.randf()) * 0.25
		var seen := maxf(rng.randfn(e, sqrt(float(SnData.DETECTORS[det].k_e) * e)), 2.0)
		out.append([-log(maxf(rng.randf(), 1e-12)) * (0.55 if rng.randf() < 0.4 else 4.65) + delay(m_ev, e + 1.293, kpc), seen, sqrt(float(SnData.DETECTORS[det].k_e) * seen)])
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out
