extends RefCounted

# One ride, on a leg of the maglev or up the cable: from where to where, and how long ago the
# doors began to shut. Where the cabin is follows from its line, so a save needs nothing else.
# A train calls at every station; `bound` is the one she means to get out at.

## The doors shut, then it moves; it stands, then they open.
const SHUT := 2.4
const STAND := 1.2
## How long it waits at a station on the way, s.
const CALL := 9.

var from := "terrace"
var to := "launch"
var bound := "launch"
var clock := 0.

func _init(here: String, there: String, since := 0., last := "") -> void:
	from = here
	to = there
	bound = last if last!="" else there
	clock = since

static func name_of(place: String) -> String:
	return Crescent.about(place).name

## Whether two places are next to each other on the line, or are the two ends of the cable.
static func joined(a: String, b: String) -> bool:
	if a=="summit" or b=="summit": return a=="research" or b=="research"
	return Crescent.STOPS.has(a) and Crescent.STOPS.has(b) and (Crescent.after(a)==b or Crescent.after(b)==a)

## The station to ride to first on the quicker way round to `last`.
static func toward(here: String, last: String) -> String:
	var best := ""
	var least := INF
	for way: int in [1,-1]:
		var at := here
		var time := 0.
		while at!=last:
			var next := Crescent.after(at,way)
			time += Crescent.leg(at if way>0 else next).duration+CALL
			at = next
		if time<least:
			least = time
			best = Crescent.after(here,way)
	return best

func lifted() -> bool:
	return from=="summit" or to=="summit"

## Whether it runs the way its line does.
func ahead() -> bool:
	return to=="summit" if lifted() else Crescent.after(from)==to

## Crescent.Line or Crescent.Lift.
func line() -> RefCounted:
	return Crescent.lift() if lifted() else Crescent.leg(from if ahead() else to)

func total() -> float:
	return SHUT+line().duration+STAND

func done() -> bool:
	return clock>=total()

## Metres along its line.
func along() -> float:
	var s: float = line().reach(clock-SHUT)
	return s if ahead() else line().length-s

func speed() -> float:
	return line().speed(along())

## The metres she walks in aboard it.
func frame() -> Transform3D:
	return line().frame(along())

func left() -> int:
	return maxi(0,ceili(total()-STAND-clock))

## What the board in the car says.
func board() -> String:
	return "%s   %d:%02d   %d km/h" % [name_of(to),left()/60,left()%60,roundi(speed()*3.6)]

## Where a train's end cars are in the middle car's metres: they follow the bend.
static func trail(line_: Crescent.Line, s: float) -> Array[Transform3D]:
	const GAP := 2.*Carriage.LONG+.5
	var into := line_.pose(s).affine_inverse()
	var out: Array[Transform3D] = []
	for side: float in [1.,-1.]:
		var at := s+side*GAP
		var pose := line_.pose(clampf(at,0.,line_.length))
		if at<0. or at>line_.length: pose = pose.translated_local(Vector3(0.,0.,-(at-clampf(at,0.,line_.length))))
		out.append(into*pose)
	return out
