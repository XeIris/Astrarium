extends "res://sim/character/sitting.gd"

# At rest in a passenger's seat, both hands on her lap. `place` puts the seat in the scene:
# its origin the deck under the middle of the cushion's front half, +z the way she faces.

const CUSHION := .42

func _init(place: Transform3D, high := CUSHION) -> void:
	# The base takes a craft's seat: +y forward, +z up, +x her right.
	super({"at": [0.,-.17,high], "recline": .15, "deck": 0., "stick": [.1,.3,.6], "stickTilt": 0.,
		"pedal": [.11,.43], "pedalPitch": 0., "armrest": [.1,.3,.6]})
	frame = place*Transform3D(Basis.IDENTITY,Vector3(0.,0.,-.17+HIPS.x))
	hold = Vector2(.20,.20)
	grip = Vector2.ONE

## Which way she faces, about +y.
func facing() -> float:
	return atan2(frame.basis.z.x,frame.basis.z.z)

# Palms down on her thighs, thumbs inward.
func hands() -> void:
	var across := [Basis(Vector3.UP,Vector3.FORWARD,Vector3.LEFT),Basis(Vector3.DOWN,Vector3.FORWARD,Vector3.RIGHT)]
	for i in 2:
		var side := 1. if i==0 else -1.
		palm_basis[i] = Basis(Vector3.UP,-.22*side)*Basis(Vector3.RIGHT,.16)*across[i]
		palm[i] = hips+Vector3(.095*side,.105,.27)
	contact = [palm[0],palm[1]]
