class_name EventClock
extends RefCounted

# An event's clock: seconds from its reference instant, kept apart from the Julian date so
# a merger's fraction of a millisecond survives (a double near JD 2.4e6 holds 40 µs).
# The reference is a UTC day and the seconds into it; no run here crosses a leap second.

var day := 0.0          # civil JD at 0h UTC of the reference's day
var sec := 0.0          # UTC seconds into that day
var t := 0.0            # s from the reference
## Simulated seconds per real second; 0 is paused. In `follow` the run chooses the rate.
var rate := 1.0
var follow := false
var held := false
## The rate used in the last frame, for the readout.
var shown := 0.0

func _init(ymd: Array, seconds: float) -> void:
	day = Observatory.julian_day(int(ymd[0]), int(ymd[1]), int(ymd[2]))
	sec = seconds

func jd() -> float:
	return day + (sec + t) / 86400.0

## Seconds from the reference to a UTC date and time of day.
func at(y: int, mo: int, d: int, hh := 0, mm := 0, ss := 0.0) -> float:
	return (Observatory.julian_day(y, mo, d) - day) * 86400.0 + hh * 3600.0 + mm * 60.0 + ss - sec

## "2015-09-14 09:50:45.391" at `tt` seconds from the reference, to `dec` decimals (−1 drops the seconds).
func stamp(tt := NAN, dec := 0) -> String:
	var s := sec + (t if is_nan(tt) else tt)
	if dec >= 0:
		var q := pow(10.0, dec)
		s = floorf(s * q + 1e-6) / q
	var days := floorf(s / 86400.0)
	var in_day := s - days * 86400.0
	var c := TimeScales.calendar(day + days)
	var hh := int(in_day / 3600.0)
	var mm := int((in_day - hh * 3600.0) / 60.0)
	var ss := in_day - hh * 3600.0 - mm * 60.0
	var out := "%04d-%02d-%02d %02d:%02d" % [c[0], c[1], c[2], hh, mm]
	if dec < 0: return out
	return out + (":%02d" % int(ss) if dec == 0 else ":%0*.*f" % [dec + 3, dec, ss])

## "T+12.5 s", "T−3 h 04 m", "T+41 d".
static func offset_text(s: float) -> String:
	var a := absf(s)
	var sign := "−" if s < 0.0 else "+"
	var body := ""
	if a < 1.0: body = "%.1f ms" % (a * 1e3)
	elif a < 120.0: body = "%.2f s" % a if a < 10.0 else "%.1f s" % a
	elif a < 7200.0: body = "%d m %02d s" % [int(a / 60.0), int(fposmod(a, 60.0))]
	elif a < 172800.0: body = "%d h %02d m" % [int(a / 3600.0), int(fposmod(a / 60.0, 60.0))]
	elif a < 86400.0 * 1000.0: body = "%.1f d" % (a / 86400.0)
	else: body = "%.2f yr" % (a / 31557600.0)
	return "T%s%s" % [sign, body]

## A rate in words: "real time", "1 min/s", "1/1000 speed".
static func rate_text(r: float) -> String:
	if r <= 0.0: return "paused"
	if absf(r - 1.0) < 1e-6: return "real time"
	if r < 1.0: return "%s× slower" % _round(1.0 / r)
	if r < 60.0: return "%s s/s" % _round(r)
	if r < 3600.0: return "%s min/s" % _round(r / 60.0)
	if r < 86400.0: return "%s h/s" % _round(r / 3600.0)
	if r < 86400.0 * 400.0: return "%s d/s" % _round(r / 86400.0)
	return "%s yr/s" % _round(r / 31557600.0)

static func _round(x: float) -> String:
	if x >= 100.0: return str(roundi(x / 10.0) * 10) if x < 10000.0 else String.num_scientific(snappedf(x, pow(10.0, floorf(U.log10(x)) - 1.0)))
	if x >= 10.0 or absf(x - roundf(x)) < 0.05: return str(roundi(x))
	return "%.1f" % x
