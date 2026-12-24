class_name EventView
extends RefCounted

# What fills the frame when an event is not at a ground observatory: the source close up, a
# spacecraft, a detector underground. It is drawn by the orrery pass (its HDR, bloom, star
# field and black-hole lens) in place of the Solar System, in units of its own: the camera
# sits at the origin and `root` moves (docs/godot.md). Subclasses fill `root` in build().

var _run: WeakRef
var run: EventRun:
	get: return _run.get_ref() as EventRun
var stage:
	get: return run.stage
var root: Node3D = null
## The star field behind it; off for a cavern.
var sky := true
## Shown over the frame: what this is, and what about it is measured, modelled or illustrative.
var caption := ""
## The camera: an orbit about `target`, angles in radians, distance in the view's units.
var target := Vector3.ZERO
var radius := 10.0
var yaw := 0.6
var pitch := 0.25
var fov := 40.0
var min_radius := 0.1
var max_radius := 1e4
var near_k := 0.002     # near plane as a share of the distance
var _goal := -1.0

func attach(r: EventRun) -> void:
	_run = weakref(r)
	root = Node3D.new()
	root.name = "EventView"
	stage.pipe.world_root.add_child(root)
	build()

func build() -> void:
	pass

## `t` is the event's clock.
func update(_dt: float, _t: float) -> void:
	pass

func dispose() -> void:
	if is_instance_valid(root):
		root.get_parent().remove_child(root)
		root.free()
	root = null

## Holes for the lens pass (render/lens_pass.gd), or null: called after the camera is placed.
func lens() -> Variant:
	return null

## Labels pinned to the scene: [{at (Vector3, in root's space), text, sub, side (which way it stands off, up and right by default)}].
func labels() -> Array:
	return []

func eye() -> Vector3:
	return target + radius * Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw))

func basis() -> Basis:
	return Basis.looking_at(target - eye(), Vector3.UP)

func frame_camera(dt: float) -> void:
	if _goal > 0.0: radius = exp(lerpf(log(radius), log(_goal), 1.0 - exp(-dt * 10.0)))
	root.position = -eye()

func drag(dx: float, dy: float) -> void:
	yaw -= dx * 0.006
	pitch = clampf(pitch + dy * 0.006, -1.5, 1.5)

## `dy` as main._wheel's: about 100 a notch, positive outwards.
func wheel(dy: float) -> void:
	_goal = clampf((_goal if _goal > 0.0 else radius) * exp(dy * 0.0012), min_radius, max_radius)

func set_distance(r: float) -> void:
	radius = r
	_goal = -1.0
