extends RefCounted

# One ride on the maglev: which way, and how long ago the doors began to shut. Where the
# train is follows from the line, so a save needs nothing else.

## The doors shut, then it moves; it stands, then they open.
const SHUT := 2.4
const STAND := 1.2
const NAMES := {"terrace": "Academic", "launch": "Launch"}

var to := "launch"
var clock := 0.

func _init(there: String, since := 0.) -> void:
	to = there
	clock = since

static func total() -> float:
	return SHUT+Crescent.line().duration+STAND

func done() -> bool:
	return clock>=total()

## Metres from Academic.
func along() -> float:
	var line := Crescent.line()
	var s := line.reach(clock-SHUT)
	return s if to=="launch" else line.length-s

func speed() -> float:
	return Crescent.line().speed(along())

## What the board in the car says.
func board() -> String:
	var left := maxi(0,ceili(total()-STAND-clock))
	return "%s   %d:%02d   %d km/h" % [NAMES[to],left/60,left%60,roundi(speed()*3.6)]

## Where the end cars are in the middle car's metres: they follow the bend.
static func trail(s: float) -> Array[Transform3D]:
	var line := Crescent.line()
	const GAP := 2.*Carriage.LONG+.5
	var into := line.pose(s).affine_inverse()
	var out: Array[Transform3D] = []
	for side: float in [1.,-1.]:
		var at := s+side*GAP
		var pose := line.pose(clampf(at,0.,line.length))
		if at<0. or at>line.length: pose = pose.translated_local(Vector3(0.,0.,-(at-clampf(at,0.,line.length))))
		out.append(into*pose)
	return out
