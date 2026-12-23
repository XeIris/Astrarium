class_name Sl9Plan
extends RefCounted

# Hubble's week: each stretch of an orbit with Jupiter in sight is a visit that can be booked
# for a programme of exposures. Everything here uses the predictions of before the impacts.

const FROM := -29440.0            # 16 July 12:00 UTC
const TO := 8.0 * 86400.0
## Visits the telescope gives the comet in this game; the real share of the week was larger.
const BUDGET := 20
## Between the starts of exposures: reading out, moving the filters.
const GAP := 170.0

const PROGRAMMES := {
	"plume": {"name": "Plume watch", "tip": "The limb over the impact, a frame every three minutes through five filters", "steps": [["F893N", 30.0], ["F953N", 16.0], ["F555W", 0.3], ["F410M", 10.0], ["F953N", 16.0], ["F555W", 0.3]]},
	"ring": {"name": "Ring timing", "tip": "The site itself in the filters that show the thin ring best", "steps": [["F555W", 0.3], ["F410M", 10.0], ["F555W", 0.3], ["F336W", 18.0]]},
	"colour": {"name": "All filters", "tip": "Ultraviolet to methane, to compare how dark or bright the debris is", "steps": [["F255W", 300.0], ["F336W", 18.0], ["F410M", 10.0], ["F555W", 0.3], ["F675W", 0.3], ["F953N", 16.0], ["F893N", 30.0]]},
	"own": {"name": "One filter", "tip": "The filter and exposure set below, every three minutes", "steps": []},
	"hand": {"name": "By hand", "tip": "Nothing automatic: press Expose yourself during the visit", "steps": []},
}

## [{n, from, to, saa [[a, b]], booked, programme, key, chip, filter, texp}], seconds on the clock.
var visits: Array = []

func _init() -> void:
	var a := JupiterGeom.at(Sl9Data.tdb_of_clock(3.0 * 86400.0))
	var d := (a.o as DVec3).scaled(-1.0)
	var t0 := Sl9Data.epoch_jd()
	var n := 0
	for w: Array in SpaceVantage.windows("hubble", d, t0 + FROM / 86400.0, t0 + TO / 86400.0, 1.0):
		if float(w[1]) - float(w[0]) < 0.005: continue
		n += 1
		var saa := []
		for q: Array in SpaceVantage.saa_passages("hubble", w[0], w[1]): saa.append([(q[0] - t0) * 86400.0, (q[1] - t0) * 86400.0])
		visits.append({"n": n, "from": (w[0] - t0) * 86400.0, "to": (w[1] - t0) * 86400.0, "saa": saa, "booked": false, "programme": "", "key": "", "chip": "wfpc2_pc", "filter": "F555W", "texp": 0.3})

func visit(n: int) -> Dictionary:
	return visits[n - 1] if n >= 1 and n <= visits.size() else {}

## The visit under way or next after `t`.
func after(t: float) -> Dictionary:
	for v: Dictionary in visits:
		if float(v.to) > t: return v
	return {}

func booked() -> Array:
	return visits.filter(func(v): return v.booked)

static func in_saa(v: Dictionary, t: float) -> bool:
	for q: Array in v.saa:
		if t >= float(q[0]) and t <= float(q[1]): return true
	return false

## The programme that suits a visit and a fragment expected at `when`: its plume, its ring, or colours.
static func suits(v: Dictionary, when: float) -> String:
	if when > float(v.from) - 400.0 and when < float(v.to) - 200.0: return "plume"
	var mid := (float(v.from) + float(v.to)) * 0.5 - when
	return "ring" if mid > 3000.0 and mid < 10500.0 else "colour"

## The fragment a visit is best spent on, `late` seconds after its prediction: one expected
## during it, else the largest recent site in its ring's hours.
static func best_key(v: Dictionary, late: float) -> String:
	var best := ""
	var score := 0.0
	for k: String in Sl9Data.order():
		var f := Sl9Data.frag(k)
		var when: float = float(f.pred) + late
		var s := 0.0
		if suits(v, when) == "plume": s = 3.0 if k in ["A", "C", "E", "G", "H", "K", "L", "Q1", "R", "S", "W"] else 1.0
		elif suits(v, when) == "ring": s = 2.0
		if s > score:
			score = s
			best = k
	return best

## When fragment `key`'s place is on the lit, visible face within a day of `from`: [rise, set] on the clock.
static func in_view(key: String, from: float) -> Array:
	var f := Sl9Data.frag(key)
	var a := JupiterGeom.at(Sl9Data.tdb_of_clock(from))
	var g := JupiterGeom.make(a.ax, a.o, a.s, DVec3.new(1, 0, 0), DVec3.new(0, 1, 0), 1.0, 0.0, 0.0)
	var p := JupiterGeom.point(deg_to_rad(float(f.lat)), 0.0)
	var lon := deg_to_rad(-float(f.lon_w))
	var rate := deg_to_rad(Sl9Data.SPIN / 86400.0)
	var out := []
	var was := false
	for i in 900:
		var t := from + i * 60.0
		# The same pole all day: only the longitude turns.
		var q := JupiterGeom.point(deg_to_rad(float(f.lat)), lon + rate * (t - from))
		var now := JupiterGeom.normal(q).dot(g.o) > 0.1 and JupiterGeom.normal(q).dot(g.s) > 0.05
		if now and not was: out = [t]
		elif was and not now:
			out.append(t)
			return out
		was = now
	return out if out.size() == 2 else []

## The exposures of a booked visit: [[start, filter, seconds], …].
static func exposures(v: Dictionary) -> Array:
	var steps: Array = PROGRAMMES[v.programme].steps if v.programme != "own" else [[v.filter, v.texp]]
	var out := []
	var t: float = float(v.from) + 60.0
	var i := 0
	while true:
		var s: Array = steps[i % steps.size()]
		if t + float(s[1]) > float(v.to): break
		out.append([t, s[0], s[1]])
		t += maxf(GAP, float(s[1]) + 60.0)
		i += 1
	return out

## Book a sensible week from the predictions alone, `late` seconds behind them.
func suggest(t: float, late: float) -> void:
	var left := BUDGET - booked().size()
	for want: Array in [["plume", ["A", "E", "G", "W", "H", "K", "L", "Q1", "R", "C"]], ["ring", ["G", "E", "A", "Q1", "R"]], ["colour", ["G", "L", "K"]]]:
		for k: String in want[1]:
			if left <= 0: return
			var when: float = float(Sl9Data.frag(k).pred) + late
			for v: Dictionary in visits:
				if v.booked or float(v.from) < t or suits(v, when) != want[0]: continue
				if want[0] == "colour" and (float(v.from) < when + 9.0 * 3600.0 or float(v.from) > when + 30.0 * 3600.0): continue
				if want[0] == "colour":
					var seen := in_view(k, float(v.from) - 5400.0)
					if seen.is_empty() or float(seen[0]) > float(v.from) + 600.0 or float(seen[1]) < float(v.to) - 600.0: continue
				# A plume rises for twenty minutes: the start of it must not fall in the Anomaly.
				if want[0] == "plume" and (in_saa(v, when + 300.0) or in_saa(v, when + 600.0) or float(v.to) < when + 900.0): continue
				if want[0] == "ring" and in_saa(v, when + 5400.0): continue
				v.booked = true
				v.programme = want[0]
				v.key = k
				left -= 1
				break
