class_name EventRun
extends RefCounted

# One observing campaign on a historical event. The event itself is physics on the UTC
# clock: it happens whether or not anyone is looking. The player runs the instruments, and
# the noise, weather and errors are drawn from `seed`, so what they measure is theirs.
# CosmicEvents owns the run and calls it; docs/events.md is the contract.

const VIEWS := ["site", "source", "data"]

var _events: WeakRef
var events: CosmicEvents:
	get: return _events.get_ref() as CosmicEvents
var stage:
	get: return events.stage
var id := ""
var meta := {}          # its row in EventCatalog.EVENTS
var clock: EventClock
var seed := 1
var rng := RandomNumberGenerator.new()
## The station whose instrument is in hand: a key of stations().
var station := ""
## What fills the frame: one of VIEWS.
var view := "site"
## {t, text, kind}: kind "" (a note), "event", "good" or "bad".
var log: Array = []
## Measurements by row key: {value, sigma, note}. results() pairs them with the published ones.
var measured := {}

func setup(owner: CosmicEvents, event_id: String, run_seed: int) -> void:
	_events = weakref(owner)
	id = event_id
	meta = EventCatalog.EVENTS[event_id]
	seed = run_seed
	rng.seed = hash([event_id, run_seed])
	clock = EventClock.new(meta.epoch, float(meta.epoch_s))

## Start the campaign: set clock.t to where it opens, choose a station, draw the noise.
func begin() -> void:
	pass

## Release workers, viewports and anything the run put on the stage.
func finish() -> void:
	pass

## Whether no worker has a job of this run's.
func idle() -> bool:
	return true

## The clock went from `t0` to `t1` seconds, maybe across the whole event in one step.
func advance(_t0: float, _t1: float) -> void:
	pass

## Per frame, whatever the clock does.
func tick(_dt: float) -> void:
	pass

## [{key, name, where, site (ObservatorySites key, or "" when station_view() makes the view),
## status, ok}]: `status` is one short line, `ok` false draws it as a warning.
func stations() -> Array:
	return []

func select_station(key: String) -> void:
	station = key

## The view at a station with no sky over it (a mine, a spacecraft's own scene), or null for
## the Observatory standing at its `site`.
func station_view(_key: String) -> EventView:
	return null

## What the Observatory faces when the site view opens: {az, alt, fov} degrees, or {}.
func station_look(_key: String) -> Dictionary:
	return {}

## The source seen close up, or null. Built the first time it is shown.
func source_view() -> EventView:
	return null

func build_console() -> EventConsole:
	return EventConsole.new()

## {t0, t1, segments: [[t_from, t_to, width]], marks: [{t, label, tip, hidden}]}; the segments
## give each stretch of time its share of the line. A `hidden` mark shows once the clock passes it.
func timeline() -> Dictionary:
	return {"t0": 0.0, "t1": 1.0, "segments": [[0.0, 1.0, 1.0]], "marks": []}

## [[label, rate], …] offered under the timeline.
func rates() -> Array:
	return [["1×", 1.0], ["1 min/s", 60.0], ["1 h/s", 3600.0]]

## The rate for "Follow": slow where the event is quick, quick where nothing happens.
func auto_rate(_t: float) -> float:
	return 1.0

## One line on what an observer would do next, from the state of the run.
func hint() -> String:
	return ""

## [{key, label, unit, published, sigma (or [minus, plus]), source, digits}], in display order.
func results() -> Array:
	return []

## The command line's options for this event (`do=<action>:<arg>;…`), for checks and shots.
func act(_action: String, _arg: String) -> bool:
	return false

func note(text: String, kind := "") -> void:
	log.append({"t": clock.t, "text": text, "kind": kind})
	events.deck_dirty()

## `sigma` is one error, or [below, above].
func measure(key: String, value: float, sigma: Variant, text := "") -> void:
	measured[key] = {"value": value, "sigma": sigma, "note": text}
	events.deck_dirty()

## How far a measurement is from the published value in combined standard errors, or NAN. A row's `level` is how many
## standard errors its ranges hold: 1.645 for 90 %.
static func off_by(row: Dictionary, m: Dictionary) -> float:
	if m.is_empty() or is_nan(float(row.published)): return NAN
	var d := float(m.value) - float(row.published)
	var s = row.get("sigma", 0.0)
	var sp: float = (float(s[1]) if d > 0.0 else float(s[0])) if s is Array else float(s)
	# Errors on the side the other value lies.
	var own: float = float(m.sigma[0] if d > 0.0 else m.sigma[1]) if m.sigma is Array else float(m.sigma)
	var tot := sqrt(sp * sp + own * own)
	return absf(d) / tot * float(row.get("level", 1.0)) if tot > 0.0 else NAN
