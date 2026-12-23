class_name Transients
extends RefCounted

# Things in the sky that were there only for a while: the historical events' own light, so
# that any telescope pointed there on the right date finds it, in an event or out of one.
# A source is a script with `static func transients(jd: float, row: Dictionary) -> Array` of
# {name, dir (DVec3, J2000), m (magnitude in the row's filter, or V without one), teff (K)}, empty when nothing shows.

const SOURCES := ["res://sim/events/sn1987a/sn1987a_light.gd", "res://sim/events/kilonova/kilonova_light.gd"]

static var _loaded: Array = []

## Load the sources on the main thread, before a worker asks.
static func prepare() -> void:
	if not _loaded.is_empty(): return
	for p: String in SOURCES:
		if ResourceLoader.exists(p): _loaded.append(load(p))

static func at(jd: float, row := {}) -> Array:
	prepare()
	var out := []
	for s in _loaded: out.append_array(s.transients(jd, row))
	return out

## Those within `radius` (rad) of `c`.
static func near(c: DVec3, radius: float, jd: float, row := {}) -> Array:
	return at(jd, row).filter(func(t): return (t.dir as DVec3).dot(c) >= cos(radius))
