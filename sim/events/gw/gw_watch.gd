class_name GwWatch
extends RefCounted

# One interferometer's night: resonant ("locked") and observing until the ground, an instrument or
# a visitor knocks it out, then dark until somebody brings it back. How long locks last is drawn from the
# seed; their mean and the time to relock are estimates that reproduce the published duty cycles.

const LOCK_H := {"H1": 6.0, "L1": 4.0, "V1": 8.0}
const RELOCK_MIN := [25.0, 80.0]

var det := ""
var state := "observing"   # observing, test, down, locking
var since := 0.0
var spans: Array = []      # closed [from, to] stretches of good data
var _from := 0.0
var _next := INF
var _rng := RandomNumberGenerator.new()
var _range := 0.0

## Good data from `t0`; no lock is lost before `safe` (history: both held through the event).
func _init(key: String, observing: String, seed: int, t0: float, safe: float) -> void:
	det = key
	_rng.seed = hash([seed, key, "watch"])
	_from = t0
	since = t0
	_next = safe + _lock_time()
	_range = GwNoise.horizon(GwNoise.key(key, observing), GwWaveform.bns(1.4, 1.4)) / 2.2648

func _lock_time() -> float:
	return -log(maxf(_rng.randf(), 1e-9)) * LOCK_H[det] * 3600.0

## Let the time pass to `t`: returns what changed, [[t, new state], …].
func advance(t: float) -> Array:
	var out := []
	while _next <= t:
		var at := _next
		match state:
			"observing":
				spans.append([_from, at])
				state = "down"
				_next = INF
			"locking", "test":
				state = "observing"
				_from = at
				_next = at + _lock_time()
		since = at
		out.append([at, state])
	return out

func relock(t: float) -> bool:
	if state != "down": return false
	state = "locking"
	since = t
	_next = t + _rng.randf_range(RELOCK_MIN[0], RELOCK_MIN[1]) * 60.0
	return true

## Take it out of observing for `minutes` of work round it.
func test(t: float, minutes: float) -> bool:
	if state != "observing": return false
	spans.append([_from, t])
	state = "test"
	since = t
	_next = t + minutes * 60.0
	return true

func until() -> float:
	return _next

## Good stretches up to `t`.
func good(t: float) -> Array:
	return spans + ([[_from, t]] if state == "observing" and t > _from else [])

func observing_at(t: float, now: float) -> bool:
	return good(now).any(func(s): return t >= s[0] and t <= s[1])

## The distance (Mpc) at which it would see a neutron-star pair, averaged over directions; it breathes.
func reach(t: float) -> float:
	return _range * (1.0 + 0.02 * sin(t / 700.0 + hash(det) % 10) + 0.012 * sin(t / 163.0))

## Where two lists of stretches overlap.
static func both(a: Array, b: Array) -> Array:
	var out := []
	for x: Array in a:
		for y: Array in b:
			var lo := maxf(x[0], y[0])
			var hi := minf(x[1], y[1])
			if hi > lo: out.append([lo, hi])
	return out

static func length(spans_: Array) -> float:
	var s := 0.0
	for x: Array in spans_: s += x[1] - x[0]
	return s
