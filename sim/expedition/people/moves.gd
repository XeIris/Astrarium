extends RefCounted

# What people do, frame by frame, as a picture (assets/people/moves.res): a row a frame, three texels a joint, which
# are the rows of the matrix that takes a point of the model to where it is then. tools/people/bake.gd draws it by the
# explorer's own walk and joints. The origin is the floor under somebody who stands, and stays there while they sit.

const FILE := "res://assets/people/moves.res"
const JOINTS := 40
## What there is: its frames, how long it takes, s, and how far one goes in that time, m. The last three do not go round.
const CLIPS := {
	"amble": [32,1.,.85], "behind": [32,1.,.85], "stroll": [32,1.,1.15], "text": [32,1.,1.], "brisk": [28,.84,1.428],
	"stand": [72,9.,0.], "folded": [48,8.,0.], "phone": [48,8.,0.], "rail": [48,8.,0.], "tell": [84,7.,0.], "show": [84,7.,0.], "hear": [56,7.,0.],
	"sit": [48,8.,0.], "sit_phone": [48,8.,0.], "sit_tell": [84,7.,0.], "sit_back": [48,8.,0.], "sip": [72,9.,0.],
	"down": [36,1.5,0.],
}
const ONCE := ["down"]
const BUILDS := ["slight","broad"]
## How far in front of the middle of a cushion's front half somebody stands to sit down on it, m (Passenger's place).
const AHEAD := .42
## How far the middle of a rail is from somebody who leans on it, m.
const RAIL := .27

## The row each begins at, and how many rows there are for one build. Whatever goes round has its first frame again after its last.
static var starts := {}
static var rows := 0

static func _static_init() -> void:
	for id: String in CLIPS:
		starts[id] = rows
		rows += int(CLIPS[id][0])+1

## Which row of the picture a clip is at, `u` of the way through, 0 to 1. What goes round may be given any `u`.
static func row(id: String, u: float, build := 0) -> float:
	var on := clampf(u,0.,1.) if id in ONCE else fposmod(u,1.)
	return build*rows+starts[id]+on*float(CLIPS[id][0])+.5

static func seconds(id: String) -> float:
	return CLIPS[id][1]

## How far a stride of two steps takes somebody of ordinary height, m; 0 if it stays where it is.
static func stride(id: String) -> float:
	return CLIPS[id][2]
