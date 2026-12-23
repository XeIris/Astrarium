class_name Sl9Tape
extends RefCounted

# Galileo's tape and its queue to Earth. A window is set in advance; what it recorded comes
# down first as a quick look, then, for the stretch asked for, in full.

## Commands go up at least this long ahead (a rule of the game; the real sequence was fixed
## weeks before).
const LEAD := 6.0 * 3600.0
const MOST := {"phot": 1200.0, "camera": 240.0}

## {n, kind, key, from, to, filter, texp, state "set"|"taped", looks [{coarse, a, b, done, data}]}
var windows: Array = []
var _free := 0.0        # the link is busy until then

func used() -> float:
	var s := 0.0
	for w: Dictionary in windows: s += Sl9Galileo.tape(w.kind, float(w.to) - float(w.from))
	return s

## "" when set, or why not. The camera's 0.05 s is short enough that a flash fills only its own pixel.
func add(now: float, kind: String, key: String, a: float, b: float, filter := "889", texp := 0.05) -> String:
	if b <= a: return "A window needs a length."
	if a < now + LEAD: return "Too late: commands must go up at least 6 hours before a window opens."
	b = minf(b, a + float(MOST[kind]))
	if used() + Sl9Galileo.tape(kind, b - a) > Sl9Galileo.TAPE_BITS: return "The tape has no room for that. Shorten it or delete another window."
	for w: Dictionary in windows:
		if a < float(w.to) and b > float(w.from): return "It overlaps the window for fragment %s." % w.key
	windows.append({"n": (int(windows[-1].n) if not windows.is_empty() else 0) + 1, "kind": kind, "key": key, "from": a, "to": b, "filter": filter, "texp": texp, "state": "set", "looks": []})
	return ""

func window(n: int) -> Dictionary:
	for w: Dictionary in windows:
		if int(w.n) == n: return w
	return {}

func erase(n: int) -> bool:
	for i in windows.size():
		if int(windows[i].n) == n and windows[i].state == "set":
			windows.remove_at(i)
			return true
	return false

## Queue a stretch for the link; returns when its last bit arrives.
func ask(now: float, w: Dictionary, a: float, b: float, coarse: bool) -> float:
	a = maxf(a, w.from)
	b = minf(b, w.to)
	_free = maxf(_free, now) + Sl9Galileo.link_days(w.kind, b - a, coarse) * 86400.0
	w.looks.append({"coarse": coarse, "a": a, "b": b, "done": _free, "data": null})
	return _free

## Tape what is due by `t`; [[window, look or null], …] of what changed.
func advance(t: float) -> Array:
	var out := []
	for w: Dictionary in windows:
		if w.state == "set" and t >= float(w.to):
			w.state = "taped"
			ask(w.to, w, w.from, w.to, true)
			out.append([w, null])
		for l: Dictionary in w.looks:
			if t >= float(l.done) and not l.has("told"):
				l.told = true
				out.append([w, l])
	return out

## The finest look that has come down, or {}.
static func best(w: Dictionary) -> Dictionary:
	var out := {}
	for l: Dictionary in w.get("looks", []):
		if l.data != null: out = l
	return out

static func pending(w: Dictionary) -> Dictionary:
	for l: Dictionary in w.get("looks", []):
		if l.data == null: return l
	return {}
