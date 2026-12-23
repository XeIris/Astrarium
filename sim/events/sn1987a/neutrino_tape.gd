class_name NeutrinoTape
extends RefCounted

# What a detector's magnetic tape holds: one line per trigger, with its time, how many tubes
# saw light, the energy that makes and how far from the wall it began. The supernova's lines
# are the published events. Everything else is drawn from the detector's published rates.
# Nothing on it says which is which. Then the search the 1987 teams ran on it.

enum { LOW, MUON, NOVA }
const START := -9341.374       # 05:00:00 UTC, where IMB's published search begins
const END := 13698.626         # 11:24:00 UTC, 6.4 h later
## Kamiokande-II stopped for two minutes of upkeep shortly before; the minute is an estimate.
const GAP := [-300.0, -180.0]
## When Kamiokande-II's first event really came: 07:35:41.350 (Bozza et al. 2026), though its
## clock said 07:35:35.
const KII_FIRST := -0.024
## Around the burst the published record stands in for the drawn one, s of the detector's own time.
const KII_QUIET := [-17.0, 24.5]
const IMB_QUIET := [-0.4, 9.6]

var det := ""
var seed := 1
var t := PackedFloat64Array()       # true time, s
var n := PackedInt32Array()         # tubes
var e := PackedFloat32Array()       # MeV
var se := PackedFloat32Array()
var kind := PackedByteArray()
var wall := PackedFloat32Array()    # m
var row := PackedInt32Array()       # the published event's row, −1 for a drawn one
var _places := {}

func _init(detector: String, run_seed: int) -> void:
	det = detector
	seed = run_seed

## What the tape says the time was: the detector's own clock.
func stamp(i: int) -> float:
	return t[i] + float(SnData.DETECTORS[det].off)

func generate() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["tape", det, seed])
	var rows := []
	if det == "kii": _kii(rows, rng)
	else: _imb(rows, rng)
	rows.sort_custom(func(a, b): return a[0] < b[0])
	var m := rows.size()
	t.resize(m); n.resize(m); e.resize(m); se.resize(m); kind.resize(m); wall.resize(m); row.resize(m)
	for i in m:
		var r: Array = rows[i]
		t[i] = r[0]; n[i] = r[1]; e[i] = r[2]; se[i] = r[3]; kind[i] = r[4]; wall[i] = r[5]; row[i] = r[6]

static func _times(rate: float, a: float, b: float, rng: RandomNumberGenerator) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	var x := a
	while true:
		x -= log(maxf(rng.randf(), 1e-300)) / rate
		if x >= b: return out
		out.append(x)
	return out

func _kii(rows: Array, rng: RandomNumberGenerator) -> void:
	var off := KII_FIRST
	var quiet := [off + KII_QUIET[0], off + KII_QUIET[1]]
	# The quiet spectrum by its running sum.
	var es := PackedFloat64Array()
	var sum := PackedFloat64Array()
	var s := 0.0
	for i in 800:
		var x := 0.5 + i * 0.05
		s += SnData.kii_background(x) * 0.05
		es.append(x)
		sum.append(s)
	for x in _times(s, START, END, rng):
		if x > GAP[0] and x < GAP[1] or x > quiet[0] and x < quiet[1]: continue
		var en := es[mini(sum.bsearch(rng.randf() * s), 799)] + rng.randf_range(-0.025, 0.025)
		var tubes := maxi(roundi(SnData.kii_tubes(en)), 4)
		# Radon in the water is everywhere; gamma rays from the rock stop near the walls.
		var d := -0.6 * log(rng.randf()) if tubes >= 20 and rng.randf() < 0.8 else _wall_uniform(rng)
		rows.append([x, tubes, en, sqrt(0.6 * en), LOW, minf(d, 6.5), -1])
	for x in _times(float(SnData.DETECTORS.kii.muons), START, END, rng):
		if x > GAP[0] and x < GAP[1] or x > quiet[0] and x < quiet[1]: continue
		rows.append(_muon(x, rng))
	# Four muons before the burst and four after its last event, and none in between.
	for i in 4:
		rows.append(_muon(rng.randf_range(quiet[0], off - 0.5), rng))
		rows.append(_muon(rng.randf_range(off + 12.6, quiet[1]), rng))
	for i in SnData.KII.size():
		var r: Array = SnData.KII[i]
		var d := float(r[6])
		rows.append([off + float(r[0]), int(r[1]), float(r[2]), float(r[3]), LOW if i in SnData.KII_BACKGROUND else NOVA, d if not is_nan(d) else _wall_uniform(rng), i])

func _imb(rows: Array, rng: RandomNumberGenerator) -> void:
	for x in _times(float(SnData.DETECTORS.imb.muons), START, END, rng):
		if x > IMB_QUIET[0] and x < IMB_QUIET[1]: continue
		rows.append(_muon(x, rng))
	# Around the burst, the published muon counts between its events, the last a clipped corner.
	var clip := rng.randi_range(0, 14)
	var k := 0
	for i in SnData.IMB.size():
		var r: Array = SnData.IMB[i]
		rows.append([float(r[0]), int(r[1]), float(r[2]), float(r[3]), NOVA, _wall_uniform(rng), i])
		for j in int(r[6]):
			var m := _muon(lerpf(float(r[0]), float(SnData.IMB[i + 1][0]), rng.randf_range(0.05, 0.95)), rng, 1 if k == clip else 0)
			rows.append(m)
			k += 1

## How far from the nearest wall a point drawn evenly through the water is.
func _wall_uniform(rng: RandomNumberGenerator) -> float:
	return WaterTank.of(det).to_wall(WaterTank.of(det).point_in(rng))

## A muon through the tank. `clip` 1 makes it one that only cut a corner, 0 one that did not,
## −1 draws which: in IMB 0.077 of its 2.7 a second lit fewer than 100 tubes.
func _muon(x: float, rng: RandomNumberGenerator, clip := -1) -> Array:
	var tubes := 0
	var gev := 0.0
	if det == "kii":
		gev = 2.0 * clampf(rng.randfn(1.0, 0.35), 0.15, 1.6)
		tubes = int(948.0 * (1.0 - exp(-gev * 0.95)) * rng.randf_range(0.93, 1.0))
	else:
		var small := rng.randf() < 0.077 / 2.7 if clip < 0 else clip == 1
		if small: tubes = rng.randi_range(24, 99)
		else: tubes = clampi(int(rng.randfn(560.0, 190.0)), 101, 1240)
		gev = tubes / 560.0 * 2.4
		# One that clips a corner is booked like any small event, at its tubes' worth.
		if small: return [x, tubes, 0.62 * tubes, 0.12 * tubes, MUON, 0.0, -1]
	return [x, tubes, gev * 1000.0, gev * 200.0, MUON, 0.0, -1]

# ONE EVENT, IN THE WATER

## The direction a neutrino from the supernova travels at this detector at `jd`.
static func from_nova(detector: String, jd: float) -> Vector3:
	var d: Dictionary = SnData.DETECTORS[detector]
	var s := EarthFrame.site(EarthFrame.tt_of_civil(jd), deg_to_rad(float(d.lat)), deg_to_rad(float(d.lon)), 0.0)
	var v := SnData.direction()
	var alt := EarthFrame.altitude(s, v)
	var az := EarthFrame.azimuth(s, v)
	return -Vector3(-sin(az) * cos(alt), sin(alt), cos(az) * cos(alt))

## Where event `i` began, which way it went, and its tubes: {x, d, track, idx, pe, ns, angle}.
## No vertex was ever published as coordinates, so each is drawn; Kamiokande-II's keep their
## published distances to the walls and every supernova event its published angle.
func place(i: int) -> Dictionary:
	if _places.has(i): return _places[i]
	if _places.size() > 200: _places.clear()
	var tank := WaterTank.of(det)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["place", det, seed, i])
	var x := Vector3.ZERO
	var d := Vector3.UP
	var track := 0.0
	var angle := NAN
	var r := row[i]
	if kind[i] == MUON:
		var got := _muon_path(tank, rng, n[i])
		x = got[0]; d = got[1]; track = got[2]
	elif r >= 0:
		var p: Array = SnData.KII[r] if det == "kii" else SnData.IMB[r]
		angle = float(p[4])
		var nu := from_nova(det, SnData.BURST_JD)
		var out := float(p[7]) if det == "kii" else NAN
		var best := INF
		for k in (300 if not is_nan(out) else 1):
			var q := tank.point_near(wall[i], rng)
			var w := WaterTank.tipped(nu, deg_to_rad(angle), rng)
			var miss := absf(log(maxf(tank.to_exit(q, w), 0.05) / out)) if not is_nan(out) else 0.0
			if miss < best:
				best = miss
				x = q
				d = w
			if best < 0.05: break
	else:
		x = tank.point_near(wall[i], rng)
		d = WaterTank.random_dir(rng)
		angle = rad_to_deg(d.angle_to(from_nova(det, SnData.BURST_JD)))
	var out := tank.fire(x, d, e[i], track, n[i], rng)
	out.merge({"x": x, "d": d, "track": track, "angle": angle})
	_places[i] = out
	return out

## A path through the tank from above, short when few tubes fired.
static func _muon_path(tank: WaterTank, rng: RandomNumberGenerator, tubes: int) -> Array:
	var want_short := tubes < 100
	var best := [Vector3.ZERO, Vector3.DOWN, 1.0]
	var score := INF
	for k in 60:
		# Deep underground they come mostly from overhead: cos²-weighted.
		var c := pow(rng.randf(), 1.0 / 4.0)
		var a := rng.randf() * TAU
		var d := Vector3(sqrt(1.0 - c * c) * cos(a), -c, sqrt(1.0 - c * c) * sin(a))
		var p := tank.point_in(rng)
		var x := p - d * tank.to_exit(p, -d)
		var track := tank.to_exit(p, d) + tank.to_exit(p, -d)
		var miss := track if want_short else absf(track - 5.0 - tubes / 80.0)
		if miss < score:
			score = miss
			best = [x, d, track]
		if not want_short and score < 1.0: break
	return best

# THE SEARCH

## Every trigger so far with `lo` to `hi` tubes that began at least `off_wall` m from a wall
## opens a window of `width` s; how many fall in it is counted. {sel, rate, span, hist, best
## (the fullest: first, count, t), expect (windows as full by chance), per_hist}.
func search(until: float, lo: int, hi: int, width: float, off_wall: float) -> Dictionary:
	var sel := PackedInt32Array()
	var m := t.bsearch(until, false)
	for i in m:
		if n[i] >= lo and n[i] <= hi and wall[i] >= off_wall: sel.append(i)
	var span := maxf(minf(until, END) - START, 1.0)
	if det == "kii": span -= clampf(until - GAP[0], 0.0, GAP[1] - GAP[0])
	var hist := PackedInt32Array()
	hist.resize(2)
	var best := {"first": -1, "count": 0, "t": 0.0}
	var b := 0
	for a in sel.size():
		b = maxi(b, a)
		while b + 1 < sel.size() and t[sel[b + 1]] <= t[sel[a]] + width: b += 1
		var k := b - a + 1
		if k >= hist.size(): hist.resize(k + 1)
		hist[k] += 1
		if k > int(best.count): best = {"first": a, "count": k, "t": t[sel[a]]}
	# The rate without the fullest window, or a burst would vouch for itself.
	var rate := maxf(sel.size() - int(best.count), 0.0) / maxf(span - width, 1.0)
	var out := {"sel": sel, "rate": rate, "span": span, "hist": hist, "best": best, "width": width, "lo": lo, "hi": hi, "off_wall": off_wall, "until": until}
	out.expect = rate * span * tail(int(best.count) - 1, rate * width) if best.count > 0 else 0.0
	return out

## P(k or more | mean `mu`), Poisson.
static func tail(k: int, mu: float) -> float:
	if k <= 0: return 1.0
	if mu <= 0.0: return 0.0
	# Summed upward from k, so a very small chance does not vanish against 1.
	var term := -mu + k * log(mu)
	for i in range(2, k + 1): term -= log(i)
	var p := exp(term)
	var s := 0.0
	for i in 400:
		s += p
		p *= mu / (k + 1 + i)
		if p < s * 1e-15: break
	return minf(s, 1.0)

static func pmf(k: int, mu: float) -> float:
	if mu <= 0.0: return 1.0 if k == 0 else 0.0
	var l := -mu + k * log(mu)
	for i in range(2, k + 1): l -= log(i)
	return exp(l)

## The triggers to look through round a window: all under `hi` tubes from a little before it to
## some way after, as tape indices.
func around(at: float, width: float, hi: int, until: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var a := t.bsearch(at - 4.0)
	while a < t.size() and t[a] <= minf(at + maxf(width, 10.0) + 6.0, until):
		if n[a] <= hi: out.append(a)
		a += 1
	return out

## The last trigger at or before `x`, or −1.
func last(x: float) -> int:
	return t.bsearch(x, false) - 1
