class_name Footing
extends RefCounted

# What a walking figure stands on, in the metres of the place it belongs to. This one is
# level and endless. A place overrides height() and limit(), and lists its stairs.
# Stairs run along z, with treads and risers of one size.

const Ladder := preload("res://sim/character/ladder.gd")
const DEPTH := .52
const RISE := .132

## Riser lines as Vector2(z, rise toward +z), and where the first tread starts.
var risers: Array[Vector2] = []
var first := 0.
## The foot of the vertical ladder, or null. An inclined one can stand beside it.
var ladder: Variant = null
var incline: Variant = null

func height(_x: float, _z: float) -> float:
	return 0.

## Height for the hips: a ramp through the stairs rather than their steps.
func support(x: float, z: float) -> float:
	return height(x,z)

## On or near a stair.
func steep(_p: Vector3) -> bool:
	return false

## Uneven ground, where a long stride would leave the outside boot behind.
func rough(_p: Vector3) -> bool:
	return false

## False where the ground a third of a metre away says nothing about the slope, as at a deck's edge.
func sloped(_p: Vector3) -> bool:
	return true

## Which way she sets off who would go along `wish` from p, both a metre long, or ZERO where she would not try.
func willing(_p: Vector3, wish: Vector3) -> Vector3:
	return wish

## How much the ground rises along `along` just ahead, as a share of the way.
func grade(_p: Vector3, _along: Vector3) -> float:
	return 0.

## Keep the body where it can stand. `from` is where it stood before.
func limit(p: Vector3, _from: Vector3) -> Vector3:
	return p

## Clear metres ahead along `along`, up to `far`, which is as far as a sprint looks.
func room(p: Vector3, along: Vector3, far := 1.7) -> float:
	return (limit(p+along*far,p)-p).dot(along)

## Keep a footfall on the same floor as the body at `from`.
func landing(p: Vector3, _from: Vector3) -> Vector3:
	return p

func plant(at: Vector3, yaw: float) -> Transform3D:
	var axes := Basis(Vector3.UP,yaw)
	# Keep the heel and toe on one tread where possible. When facing
	# across a stair, the width of the boot determines the clearance.
	for riser in risers:
		var gap := at.z-riser.x
		var clearance := .151*absf(axes.z.z)+.056*absf(axes.x.z)
		var center := gap+.061*axes.z.z
		if absf(center)<clearance:
			at.z += (clearance if center>=0. else -clearance)-center
	at.y = height(at.x,at.z)
	return Transform3D(axes,at)
