class_name M87Campaign
extends RefCounted

# The Event Horizon Telescope's ten-day window of April 2017: the air over each station, what
# the forecasts said about it, the call made each day, and the scans the telescopes that were
# up recorded. The five nights used have their published opacities and the two lost theirs;
# the last three, which nobody needed, are drawn. t is seconds from 5 April 0h UTC.
# docs/physics/vlbi.md, "The campaign".

const DAY := 86400.0
const FIRST := 5
const LAST := 14
const BUDGET := 5
## The call for a night: open from 16h UT on the day before, for four hours.
const CALL_FROM := -8.0 * 3600.0
const CALL_TO := -4.0 * 3600.0
## M87 is up over at least two of the sites between these.
const TRACK_FROM := 0.35 * 3600.0
const TRACK_TO := 8.0 * 3600.0
const SCAN := 300.0
## Schedules: s from one M87 scan to the next, and how far pointing drifts unwatched
## (estimates; the first is the published nights' own rhythm).
const PLANS := {
	"equal": {"cycle": 1080.0, "drift": 1.0},
	"twice": {"cycle": 780.0, "drift": 1.5},
	"only": {"cycle": 540.0, "drift": 2.4},
}
## Zenith opacity at 1.3 mm on the nights observed: paper III table 1.
const AIR := {
	5: {"alma": 0.06, "apex": 0.06, "smt": 0.21, "jcmt": 0.10, "sma": 0.10, "lmt": 0.13, "pv": 0.18, "spt": 0.04},
	6: {"alma": 0.04, "apex": 0.04, "smt": 0.28, "jcmt": 0.07, "sma": 0.07, "lmt": 0.16, "pv": 0.13, "spt": 0.05},
	7: {"alma": 0.05, "apex": 0.05, "smt": 0.23, "jcmt": 0.09, "sma": 0.09, "lmt": 0.21, "pv": 0.14, "spt": 0.07},
	10: {"alma": 0.03, "apex": 0.03, "smt": 0.19, "jcmt": 0.05, "sma": 0.05, "lmt": 0.26, "pv": 0.10, "spt": 0.08},
	11: {"alma": 0.06, "apex": 0.06, "smt": 0.16, "jcmt": 0.08, "sma": 0.08, "lmt": 0.24, "pv": 0.15, "spt": 0.07},
}
## Why the 8th and 9th were stood down (paper II), and how likely each was to come true: the
## 8th happened, the 9th was a forecast.
const LOST := {
	8: {"lmt": ["storm", 1.0], "smt": ["wind", 1.0], "alma": ["tests", 1.0]},
	9: {"smt": ["wind", 0.7], "lmt": ["snow", 0.7]},
}
const ERR0 := 0.16             # error of a forecast's ln(opacity) for tonight, and per day more
const ERR1 := 0.12

var seed := 1
## {day: {air: {station: τ}, lost: {station: reason}, call: "" | "go" | "no", next, scans, calibrated}}
var nights := {}
var plan := "equal"
## Stations told to stay out: {key: true}.
var out := {}
var _gain := {}

func _init(s: int) -> void:
	seed = s
	var r := _rng(["air"])
	for d in range(FIRST, LAST + 1):
		var air := {}
		var lost := {}
		for site: String in ["chajnantor", "picoveleta", "sierranegra", "mtgraham", "maunakea", "southpole"]:
			var known: bool = AIR.has(d)
			var k := exp(r.randfn(0.0, 0.05 if known else 0.4))
			for key: String in EhtArray.station_at(site): air[key] = float(AIR[d][key] if known else EhtArray.TAU_REF[key]) * k
		for key: String in LOST.get(d, {}):
			if r.randf() < float(LOST[d][key][1]): lost[key] = LOST[d][key][0]
			air[key] *= 1.9
		if d > 11:
			for q: Array in [["lmt", 0.2, "storm"], ["smt", 0.2, "wind"], ["pv", 0.12, "cloud"], ["jcmt", 0.08, "wind"]]:
				if r.randf() < float(q[1]):
					lost[q[0]] = q[2]
					air[q[0]] *= 1.8
			if lost.has("jcmt"): lost["sma"] = lost.jcmt
		nights[d] = {"air": air, "lost": lost, "call": "", "next": start(d) + TRACK_FROM, "scans": [], "calibrated": 0}
	for key: String in EhtArray.ORDER: _gain[key] = 1.0 + r.randfn(0.0, float(EhtArray.STATIONS[key].gain))

func _rng(what: Array) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed, what])
	return r

static func start(day: int) -> float:
	return (day - FIRST) * DAY

static func jd(t: float) -> float:
	return Observatory.julian_day(2017, 4, FIRST) + t / DAY

func used() -> int:
	return nights.values().filter(func(n): return n.call == "go").size()

## The night whose call is open at `t`, or 0.
func deciding(t: float) -> int:
	for d: int in nights:
		if t >= start(d) + CALL_FROM and t < start(d) + CALL_TO and nights[d].call == "": return d if used() < BUDGET else 0
	return 0

## The night being observed at `t`, or 0.
func observing(t: float) -> int:
	for d: int in nights:
		if nights[d].call == "go" and t >= start(d) + CALL_FROM and t < start(d) + TRACK_TO: return d
	return 0

## The next night that can still be called at `t`, or 0 when the window or the nights are gone.
func ahead(t: float) -> int:
	if used() >= BUDGET: return 0
	for d: int in nights:
		if nights[d].call == "" and t < start(d) + CALL_TO: return d
	return 0

## When there is nothing left to record, or NAN before that.
func over(t: float) -> float:
	if ahead(t) != 0 or observing(t) != 0: return NAN
	var end := start(LAST) + CALL_TO
	var last := 0.0
	for d: int in nights:
		if nights[d].call == "go": last = maxf(last, start(d) + TRACK_TO)
	return last if used() >= BUDGET else maxf(last, end)

## What the forecast issued on the afternoon before night `from` says of night `day`:
## {station: {tau, risk (0–1), why}}. The further ahead, the less it knows.
func forecast(day: int, from: int) -> Dictionary:
	var res := {}
	var lead := maxi(day - from, 0)
	for site: String in ["chajnantor", "picoveleta", "sierranegra", "mtgraham", "maunakea", "southpole"]:
		var r := _rng(["forecast", day, from, site])
		var k := exp(r.randfn(0.0, ERR0 + ERR1 * lead))
		var blur := 0.12 * lead
		var luck := r.randf()
		for key: String in EhtArray.station_at(site):
			var why := String(nights[day].lost.get(key, LOST.get(day, {}).get(key, [""])[0]))
			var windy := key in ["lmt", "smt"]
			var risk: float = (0.6 + 0.35 * luck) if why != "" else (0.3 if windy else 0.1) * luck
			res[key] = {"tau": float(nights[day].air[key]) * k, "risk": lerpf(risk, 0.2, minf(blur * 2.0, 0.8)), "why": why if why != "" else "wind"}
	return res

func decide(day: int, go: bool) -> bool:
	if not nights.has(day) or nights[day].call != "" or go and used() >= BUDGET: return false
	nights[day].call = "go" if go else "no"
	return true

## What every station is doing at `t`: {station: {text, ok, on (recording M87), el, az, tau, tsys, sefd}}.
func states(t: float) -> Dictionary:
	var e := EhtArray.earth(jd(t))
	var res := {}
	for key: String in EhtArray.ORDER: res[key] = _state(key, t, e)
	return res

func _state(key: String, t: float, e: PackedFloat64Array) -> Dictionary:
	var ae := EhtArray.azel(key, e, EhtArray.m87())
	var res := {"az": ae[0], "el": ae[1], "ok": true, "on": false, "text": "", "tau": NAN, "tsys": NAN, "sefd": NAN}
	var st: Dictionary = EhtArray.STATIONS[key]
	if key == "spt":
		res.text = "M87 never rises here"
		return res
	var d := observing(t)
	if d == 0:
		res.text = "M87 up, no call tonight" if res.el > st.min_el else "M87 below the horizon" if res.el < 0.0 else "M87 too low"
		return res
	var n: Dictionary = nights[d]
	res.tau = n.air[key]
	if out.has(key):
		res.text = "standing by at your word"
		return res
	if n.lost.has(key):
		res.text = "lost: %s" % n.lost[key]
		res.ok = false
		return res
	if res.el < float(st.min_el):
		res.text = "waiting, M87 at %.0f°" % res.el
		return res
	var ratio := EhtArray.tsys_ratio(key, res.tau, res.el)
	res.tsys = float(st.tsys) * ratio
	res.sefd = float(st.sefd) * ratio
	if t < start(d) + TRACK_FROM:
		res.text = "checking pointing"
		return res
	# The scan under way ends at `next` + SCAN; the rest of the cycle belongs to 3C 279.
	var to_scan: float = float(n.next) - t
	if to_scan <= 0.0:
		res.on = true
		res.text = "on M87 at %.0f°, Tsys %.0f K" % [res.el, res.tsys]
	elif to_scan < 90.0 or plan == "only": res.text = "slewing to M87"
	else: res.text = "on 3C 279, calibrating"
	return res

## Let the night run from `t0` to `t1`. Returns what happened: [[t, text, kind], …].
func advance(t0: float, t1: float) -> Array:
	var said := []
	for d: int in nights:
		var n: Dictionary = nights[d]
		var s := start(d)
		if n.call == "" and t1 >= s + CALL_TO and t0 < s + CALL_TO:
			if used() < BUDGET: said.append([s + CALL_TO, "No call was made for %d April. The telescopes went back to other work." % d, "bad"])
			n.call = "no"
		if n.call != "go": continue
		if t0 < s + TRACK_FROM and t1 >= s + TRACK_FROM:
			var gone := []
			for key: String in n.lost: gone.append("%s (%s)" % [EhtArray.STATIONS[key].name, n.lost[key]])
			said.append([s + TRACK_FROM, "%d April: recording begins.%s" % [d, "" if gone.is_empty() else " Lost: %s." % ", ".join(gone)], "" if gone.is_empty() else "bad"])
		while float(n.next) + SCAN <= minf(t1, s + TRACK_TO):
			var sc := _scan(d, float(n.next) + 0.5 * SCAN, n.scans.size())
			if sc.on.size() > 1: n.scans.append(sc)
			if plan != "only": n.calibrated += 1
			n.next = float(n.next) + float(PLANS[plan].cycle)
		if t0 < s + TRACK_TO and t1 >= s + TRACK_TO:
			said.append([s + TRACK_TO, "%d April: M87 has set. %d scans on disk." % [d, n.scans.size()], "event" if n.scans.size() > 0 else "bad"])
	return said

func _scan(d: int, t: float, index: int) -> Dictionary:
	var n: Dictionary = nights[d]
	var e := EhtArray.earth(jd(t))
	var on := {}
	var hour := (t - start(d)) / 3600.0
	for key: String in EhtArray.ORDER:
		if out.has(key) or n.lost.has(key) or key == "spt": continue
		var st: Dictionary = EhtArray.STATIONS[key]
		var el: float = EhtArray.azel(key, e, EhtArray.m87())[1]
		if el < float(st.min_el): continue
		var r := _rng(["scan", d, index, key])
		# LMT's surface settles through its evening: the loss fades towards 4h UT.
		var loss: float = float(st.loss) * float(PLANS[plan].drift) * (clampf(1.3 - 0.25 * hour, 0.3, 1.0) if key == "lmt" else 1.0)
		on[key] = {"el": el, "tau": n.air[key], "sefd": float(st.sefd) * EhtArray.tsys_ratio(key, n.air[key], el),
			"gain": float(_gain[key]) * maxf(1.0 - absf(r.randfn(0.0, loss * 0.6)), 0.15)}
	return {"jd": jd(t), "t": t, "secs": SCAN, "on": on}

func scans(day: int) -> Array:
	return nights[day].scans if nights.has(day) else []

## The nights with anything on disk.
func recorded() -> Array:
	return nights.keys().filter(func(d): return nights[d].scans.size() > 0)
