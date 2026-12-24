class_name SnSurvey
extends RefCounted

# The months after: B and V from Las Campanas on the nights the weather allows, IUE's spectra
# of the gas ring lighting up, and Hubble's picture of it in 1990; and what they give: the
# half-life and mass behind the tail, the ring's size, and from it the distance.
# docs/physics/sn1987a.md#the-light-curve.

## Hubble's picture, 1990 Aug 23–24 (JD 2448127.6, Panagia et al. 1991), in days from the burst.
const HUBBLE_DAY := 2448127.6 - SnData.BURST_JD
const FIRST := 1.0               # days: the first night with a photometer
## The ring as it is drawn from: radius in light days, tilt, distance. Panagia (2003).
const RING_LD := 240.5
const RING_TILT := 42.0          # °
const RING_KPC := 51.4
const RING_PA := 86.0            # °, the long axis on the sky, east of north
const LD_CM := 2.99792458e10 * 86400.0
const A_V := 0.5
const LMC_KPC := 50.0
## Half-life read from V alone, days: the scatter of the published slopes (SAAO 77.5; CTIO 75.9 and 78.5).
const TAIL_SPREAD := 1.3
## Share of nights clear enough, January to December: an estimate for the southern Atacama's edge.
const CLEAR := [0.92, 0.92, 0.88, 0.78, 0.62, 0.52, 0.52, 0.58, 0.68, 0.80, 0.88, 0.92]
const FOC_PX := 0.0224           # ″
const FOC_N := 160

var seed := 1
var every := 0                  # nights between visits; 0 = not observing
var points: Array = []          # [day, V, σ, B, σ]
var lost := 0                   # nights clouded out
var iue: Array = []             # [day, flux, σ]
var hubble := {}                # {image, e}
var _last := -1e9
var _iue_next := 20.0

func _init(run_seed: int) -> void:
	seed = run_seed

static func _rng(parts: Array) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(parts)
	return r

# NIGHTS AT THE TELESCOPE

## Best moment of the night that begins on civil day `night` (JD at 0h UT): [jd, altitude °],
## or [] when it never gets dark enough with the supernova up.
static func best(night: float) -> Array:
	var out := []
	var n := night - 2451545.0
	var g := deg_to_rad(357.528 + 0.9856003 * n)
	var lam := deg_to_rad(280.46 + 0.9856474 * n + 1.915 * sin(g) + 0.02 * sin(2.0 * g))
	var eps := deg_to_rad(23.44)
	var sun_ra := atan2(cos(eps) * sin(lam), cos(lam))
	var sun_dec := asin(sin(eps) * sin(lam))
	var lat := deg_to_rad(float(AstroPlate.SITE.lat))
	for k in 23:
		var jd := night - 0.02 + k * 0.021
		var lst := deg_to_rad(280.46061837 + 360.98564736629 * (jd - 2451545.0) + float(AstroPlate.SITE.lon))
		if sin(lat) * sin(sun_dec) + cos(lat) * cos(sun_dec) * cos(lst - sun_ra) > -0.2: continue
		var d := deg_to_rad(SnData.DEC)
		var alt := rad_to_deg(asin(sin(lat) * sin(d) + cos(lat) * cos(d) * cos(lst - deg_to_rad(SnData.RA))))
		if out.is_empty() or alt > float(out[1]): out = [jd, alt]
	return out

## The nights between two moments, days since the burst: a point each time it is clear.
func observe(d0: float, d1: float) -> void:
	_archives(d0, d1)
	if every <= 0: return
	var k0 := ceilf(SnData.BURST_JD + maxf(d0, FIRST) - 0.5) - 0.5
	for i in 1500:
		var night := k0 + i - 1.0
		var b := best(night)
		if b.is_empty(): continue
		var day: float = float(b[0]) - SnData.BURST_JD
		if day > d1: break
		if day <= maxf(d0, FIRST) or day - _last < every - 0.4: continue
		_last = day
		var rng := _rng(["night", seed, int(night)])
		var month := int(TimeScales.calendar(night)[1])
		if rng.randf() > float(CLEAR[month - 1]):
			lost += 1
			continue
		if float(b[1]) < 12.0: continue
		var x := SkyConditions.airmass(float(b[1]))
		var row := [day]
		for band: String in ["V", "B"]:
			var m := SnData.mag(band, day)
			# The night's zero point, the air, and the star's own photons against the sky.
			var s := sqrt(0.010 * 0.010 + pow(0.006 * x, 2.0) + pow(0.02 * pow(10.0, 0.4 * (m - 14.5) * 0.7), 2.0))
			row.append_array([m + rng.randfn() * s, s])
		points.append(row)

# THE TAIL

## Straight line through V between two days: {half (d), sigma, slope, rms, n, from, to, at, nickel, nickel_s}.
func tail(a: float, b: float, kpc := LMC_KPC) -> Dictionary:
	var n := 0
	var w := 0.0; var sx := 0.0; var sy := 0.0; var sxx := 0.0; var sxy := 0.0
	var mid := (a + b) * 0.5
	for p: Array in points:
		if p[0] < a or p[0] > b: continue
		var q := 1.0 / (float(p[2]) * float(p[2]))
		var x: float = p[0] - mid
		n += 1
		w += q; sx += q * x; sy += q * float(p[1]); sxx += q * x * x; sxy += q * x * float(p[1])
	if n < 5: return {}
	var det := w * sxx - sx * sx
	var slope := (w * sxy - sx * sy) / det
	var m0 := (sy - slope * sx) / w
	var chi := 0.0
	var rms := 0.0
	for p: Array in points:
		if p[0] < a or p[0] > b: continue
		var r: float = float(p[1]) - m0 - slope * (float(p[0]) - mid)
		chi += pow(r / float(p[2]), 2.0)
		rms += r * r
	# A curve that is not straight shows as extra scatter, and widens the error.
	var err := sqrt(w / det) * sqrt(maxf(chi / (n - 2), 1.0))
	var out := {"slope": slope, "slope_s": err, "rms": sqrt(rms / n), "chi": chi / (n - 2), "n": n, "from": a, "to": b, "m0": m0, "mid": mid}
	if slope <= 0.0: return out
	out.half = 0.752575 / slope
	# V is not all the light, so its slope depends on the photometer and the months chosen.
	out.sigma = sqrt(pow(0.752575 * err / (slope * slope), 2.0) + TAIL_SPREAD * TAIL_SPREAD)
	out.nickel = nickel(m0, mid, kpc)
	# The bolometric correction's 0.06, the reddening's 0.06 and the distance's 0.05 magnitude.
	out.nickel_s = out.nickel * 0.921 * sqrt(0.06 * 0.06 + 0.06 * 0.06 + 0.05 * 0.05)
	return out

## Nickel (M☉) behind a tail of V magnitude `v` on day `day` (Hamuy 2003, eqs. 1 and 2).
static func nickel(v: float, day: float, kpc: float) -> float:
	var l := (-(v - A_V + 0.26) + 5.0 * U.log10(kpc * SnData.KPC_CM) - 8.14) / 2.5
	return 7.866e-44 * pow(10.0, l) * exp((day - 6.1) / 111.26)

## Brightest V from a parabola through the points about it: {day, day_s, v, v_s}, or {}.
func peak() -> Dictionary:
	var top := -1
	for i in points.size():
		if points[i][0] > 20.0 and (top < 0 or points[i][1] < points[top][1]): top = i
	if top < 0 or points[-1][0] < points[top][0] + 14.0: return {}
	var c0: float = points[top][0]
	var m := []
	var n := 0
	# Two weeks either side, or a little more where cloud took the nights.
	for half: float in [1.4, 1.8, 2.2]:
		m = [[0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0]]
		n = 0
		for p: Array in points:
			var x: float = (p[0] - c0) / 10.0
			if absf(x) > half: continue
			n += 1
			var f := [1.0, x, x * x]
			for i in 3:
				for j in 3: m[i][j] += f[i] * f[j]
				m[i][3] += f[i] * float(p[1])
		if n >= 5: break
	if n < 5: return {}
	var s := solve3(m)
	if s.is_empty() or s[2] <= 0.0: return {}
	var x := -s[1] / (2.0 * s[2]) as float
	# A vertex beyond the points is no maximum they show.
	if absf(x) > 1.4: return {}
	return {"day": c0 + 10.0 * x, "day_s": 10.0 * 0.013 / (sqrt(float(n)) * s[2] * 0.7), "v": s[0] + 0.5 * s[1] * x, "v_s": 0.012 / sqrt(n / 3.0)}

static func solve3(m: Array) -> Array:
	for i in 3:
		var p := i
		for r in range(i + 1, 3):
			if absf(m[r][i]) > absf(m[p][i]): p = r
		if absf(m[p][i]) < 1e-15: return []
		var tmp = m[i]
		m[i] = m[p]
		m[p] = tmp
		for r in 3:
			if r == i: continue
			var f: float = m[r][i] / m[i][i]
			for c in 4: m[r][c] -= f * m[i][c]
	return [m[0][3] / m[0][0], m[1][3] / m[1][1], m[2][3] / m[2][2]]

# THE RING

func _archives(d0: float, d1: float) -> void:
	while _iue_next <= minf(d1, 800.0):
		var rng := _rng(["iue", seed, iue.size()])
		var f := ring_flux(_iue_next, RING_LD * (1.0 - sin(deg_to_rad(RING_TILT))), RING_LD * (1.0 + sin(deg_to_rad(RING_TILT))), 330.0) * 10.0
		var s := 0.35 + 0.05 * f
		iue.append([_iue_next, f + rng.randfn() * s, s])
		_iue_next += rng.randf_range(10.0, 18.0)
	if d0 < HUBBLE_DAY and d1 >= HUBBLE_DAY: hubble = {"due": true}

## Flux of the whole ring at `day` when its near edge shows on day `t1` and its far edge on
## `t2`: every part flashes up as the burst's light reaches us by way of it and then fades
## over `fade` days as its gas recombines. 1 is the whole ring freshly lit.
static func ring_flux(day: float, t1: float, t2: float, fade: float) -> float:
	var s := 0.0
	for k in 60:
		var lit := (t1 + t2) * 0.5 - (t2 - t1) * 0.5 * cos((k + 0.5) / 60.0 * PI)
		if day > lit: s += exp(-(day - lit) / fade) * (1.0 - exp(-(day - lit) / 12.0))
	return s / 60.0

## The two dates that fit IUE's points best: {t1, t2, s1, s2, fade, amp, radius (light days),
## radius_s, tilt, tilt_s}, or {} before the ring has stopped brightening.
static func fit_ring(obs: Array) -> Dictionary:
	if obs.size() < 12 or obs[-1][0] < 460.0: return {}
	var c := [85.0, 400.0, 350.0]
	var step := [30.0, 60.0, 120.0]
	var best_chi := INF
	var amp := 0.0
	var chi := func(p: Array) -> Array:
		var fm := 0.0; var mm := 0.0; var ff := 0.0
		for o: Array in obs:
			var m := ring_flux(o[0], p[0], p[1], p[2])
			var q := 1.0 / (float(o[2]) * float(o[2]))
			fm += q * m * float(o[1]); mm += q * m * m; ff += q * float(o[1]) * float(o[1])
		return [ff - fm * fm / maxf(mm, 1e-12), fm / maxf(mm, 1e-12)]
	for pass_n in 7:
		var here := c.duplicate()
		for i in range(-2, 3):
			for j in range(-2, 3):
				for k in range(-1, 2):
					var p := [c[0] + i * step[0] * 0.5, c[1] + j * step[1] * 0.5, c[2] + k * step[2]]
					if p[0] < 5.0 or p[1] < p[0] + 40.0 or p[2] < 60.0: continue
					var got: Array = chi.call(p)
					if got[0] < best_chi:
						best_chi = got[0]
						amp = got[1]
						here = p
		c = here
		for i in 3: step[i] *= 0.6
	# The covariance, from the misfit's curvature in all three at once: a late far side and a
	# quick fading look alike, so neither date's error can be read with the others held.
	# Steps of a few errors: the misfit is not a parabola close in.
	var h := [18.0, 32.0, 140.0]
	var hess := [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0], [0.0, 0.0, 0.0]]
	for i in 3:
		for j in range(i, 3):
			var v := 0.0
			for si: float in [1.0, -1.0]:
				for sj: float in [1.0, -1.0]:
					var p := c.duplicate()
					p[i] += si * h[i] * 0.5
					p[j] += sj * h[j] * 0.5
					v += si * sj * float(chi.call(p)[0])
			hess[i][j] = v / (h[i] * h[j])
			hess[j][i] = hess[i][j]
	var wide := maxf(best_chi / (obs.size() - 4), 1.0) * 2.0
	var cov := []
	for i in 2:
		var e := [0.0, 0.0, 0.0]
		e[i] = 1.0
		var col := solve3([hess[0] + [e[0]], hess[1] + [e[1]], hess[2] + [e[2]]])
		if col.is_empty(): return {}
		cov.append(col.map(func(x): return x * wide))
	var s1 := sqrt(clampf(cov[0][0], 1.0, 3600.0))
	var s2 := sqrt(clampf(cov[1][1], 1.0, 3600.0))
	var both := clampf(cov[0][1], -s1 * s2, s1 * s2)
	var sum: float = c[0] + c[1]
	var sin_i: float = (c[1] - c[0]) / sum
	var d1: float = -2.0 * c[1] / (sum * sum)
	var d2: float = 2.0 * c[0] / (sum * sum)
	var ds := sqrt(maxf(d1 * d1 * s1 * s1 + d2 * d2 * s2 * s2 + 2.0 * d1 * d2 * both, 0.0))
	return {"t1": c[0], "t2": c[1], "s1": s1, "s2": s2, "fade": c[2], "amp": amp, "radius": sum * 0.5, "radius_s": 0.5 * sqrt(maxf(s1 * s1 + s2 * s2 + 2.0 * both, 1.0)),
		"tilt": rad_to_deg(asin(sin_i)), "tilt_s": rad_to_deg(ds / sqrt(maxf(1.0 - sin_i * sin_i, 0.05)))}

## Hubble's Faint Object Camera through its [O III] filter, 3.6″ across, with the flawed
## mirror's spread: a sharp middle holding a sixth of the light and a skirt of an arcsecond.
func take_hubble() -> void:
	var rng := _rng(["foc", seed])
	var n := FOC_N
	var a_as := RING_LD * LD_CM / (RING_KPC * SnData.KPC_CM) * 206264.806
	var b_as := a_as * cos(deg_to_rad(RING_TILT))
	var pa := deg_to_rad(RING_PA)
	var e := PackedFloat32Array()
	e.resize(n * n)
	var add := func(x: float, y: float, f: float, s: float) -> void:
		# x west, y north, ″ from the frame's middle.
		var cx := x / FOC_PX + n * 0.5
		var cy := n * 0.5 - y / FOC_PX
		var sp := s / FOC_PX
		var r := ceili(3.5 * sp)
		for j in range(maxi(int(cy) - r, 0), mini(int(cy) + r + 1, n)):
			for i in range(maxi(int(cx) - r, 0), mini(int(cx) + r + 1, n)):
				var d2 := pow(i + 0.5 - cx, 2.0) + pow(j + 0.5 - cy, 2.0)
				e[j * n + i] += f / (TAU * sp * sp) * exp(-0.5 * d2 / (sp * sp))
	for k in 360:
		var phi := (k + 0.5) / 360.0 * TAU
		var knots := 1.0 + 0.28 * sin(phi * 2.0 + 0.6) + 0.15 * sin(phi * 5.0 + 1.3)
		for q in 3:
			# A tenth of its radius thick.
			var f := 1.0 + (q - 1) * 0.05
			var u := a_as * f * cos(phi)
			var v := b_as * f * sin(phi)
			var x := -(u * sin(pa) + v * cos(pa))
			var y := u * cos(pa) - v * sin(pa)
			add.call(x, y, 55.0 * knots, 0.040)
	var points_in := [[0.0, 0.0, 14000.0, 0.055], [2.91, 318.0, 30000.0, 0.035], [1.63, 118.0, 16000.0, 0.035]]
	for s: Array in points_in:
		var t := deg_to_rad(float(s[1]))
		add.call(-float(s[0]) * sin(t), float(s[0]) * cos(t), float(s[2]) * 0.18, float(s[3]))
		add.call(-float(s[0]) * sin(t), float(s[0]) * cos(t), float(s[2]) * 0.6, 0.55)
	add.call(0.0, 0.0, 55.0 * 1080.0 * 1.6, 0.75)
	var top := 0.0
	for i in e.size():
		e[i] = Imager.poisson(rng, e[i] + 2.0)
		top = maxf(top, e[i])
	var out := PackedByteArray()
	out.resize(n * n)
	for i in e.size(): out[i] = int(255.0 * clampf(pow(maxf(e[i] - 4.0, 0.0) / 90.0, 0.62), 0.0, 1.0))
	hubble = {"e": e, "image": Image.create_from_data(n, n, false, Image.FORMAT_L8, out)}

func _pixel(x: float, y: float) -> float:
	var e: PackedFloat32Array = hubble.e
	var i := int(x / FOC_PX + FOC_N * 0.5)
	var j := int(FOC_N * 0.5 - y / FOC_PX)
	return e[j * FOC_N + i] if i >= 0 and j >= 0 and i < FOC_N and j < FOC_N else 0.0

## The ridge of the ring along the line from the supernova through `p` (″), or the point itself.
func ridge(p: Vector2, reach := 0.16) -> Vector2:
	if not hubble.has("e") or p.length() < 0.25: return p
	var u := p.normalized()
	var side := u.orthogonal()
	var vals := []
	var low := INF
	for k in 29:
		var r := p.length() + (k - 14) / 14.0 * reach
		var s := 0.0
		for w in range(-2, 3):
			var q := u * r + side * (w * FOC_PX)
			s += _pixel(q.x, q.y)
		vals.append([r, s])
		low = minf(low, s)
	var sum := 0.0
	var at := 0.0
	var top := 0.0
	for v: Array in vals: top = maxf(top, v[1])
	for v: Array in vals:
		var w := maxf(v[1] - lerpf(low, top, 0.4), 0.0)
		sum += w
		at += w * float(v[0])
	return u * (at / sum) if sum > 0.0 else p

## An ellipse about the supernova through `pts`: {a, a_s, b, tilt, tilt_s, pa}, or {}.
static func ellipse(pts: PackedVector2Array) -> Dictionary:
	if pts.size() < 5: return {}
	var m := []
	for i in 3: m.append([0.0, 0.0, 0.0, 0.0])
	for p in pts:
		var f := [p.x * p.x, p.x * p.y, p.y * p.y]
		for i in 3:
			for j in 3: m[i][j] += f[i] * f[j]
			m[i][3] += f[i]
	var s := solve3(m)
	if s.is_empty(): return {}
	var q := sqrt(pow(s[0] - s[2], 2.0) + s[1] * s[1])
	var l1: float = (s[0] + s[2] - q) * 0.5
	var l2: float = (s[0] + s[2] + q) * 0.5
	if l1 <= 0.0: return {}
	var a := 1.0 / sqrt(l1)
	var b := 1.0 / sqrt(l2)
	var axis := Vector2(1, 0) if absf(s[1]) < 1e-9 and s[0] < s[2] else Vector2(s[1], 2.0 * (l1 - s[0])).normalized()
	var res := 0.0
	for p in pts:
		var u := p.dot(axis)
		var v := p.dot(axis.orthogonal())
		res += pow(p.length() * (1.0 - 1.0 / sqrt(u * u / (a * a) + v * v / (b * b))), 2.0)
	var rms := maxf(sqrt(res / maxf(pts.size() - 3.0, 1.0)), 0.004)
	# The camera's own scale was known to about a hundredth.
	var a_s := sqrt(pow(rms * sqrt(3.0 / pts.size()) * 1.4, 2.0) + pow(0.01 * a, 2.0))
	return {"a": a, "a_s": a_s, "b": b, "tilt": rad_to_deg(acos(b / a)), "tilt_s": rad_to_deg(sqrt(pow(rms / a, 2.0) + 0.015 * 0.015) / maxf(sin(acos(b / a)), 0.2)),
		"axis": axis, "rms": rms}

static func distance(radius_ld: float, radius_s: float, theta: float, theta_s: float) -> Array:
	var d := radius_ld * LD_CM / (theta / 206264.806) / SnData.KPC_CM
	return [d, d * sqrt(pow(radius_s / radius_ld, 2.0) + pow(theta_s / theta, 2.0))]
