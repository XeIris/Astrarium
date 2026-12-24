class_name Explorer
extends Node3D

# The explorer in a scene: one figure on one skeleton, whatever she wears and wherever
# she is. The owner advances a Motion and calls sample(), or seats her with sit(). Her
# origin is the ground under her, and she faces +z at yaw 0. Everything is in metres.

const Head := preload("res://sim/character/head.gd")
const Wardrobe := preload("res://sim/character/wardrobe.gd")
const Rig := preload("res://sim/character/rig.gd")
const Drape := preload("res://sim/character/drape.gd")
const Grasp := preload("res://sim/character/grasp.gd")
const Motion := preload("res://sim/character/motion.gd")
const Sitting := preload("res://sim/character/sitting.gd")
const EYES := Wardrobe.EYES
const FOOTBED := Wardrobe.FOOTBED
const VIEW_ORIGIN := Vector3.UP*(EYES-FOOTBED)
# Bare hands and the gloves that close with them.
const HANDS := ["Skin","Nail","Glove","Hide","Stone"]
# Hair hangs on a loose spring, about one swing a second.
const SPRING := 62.
const DAMPING := 6.2
const FOLLOW := .34

var head: Head
var wardrobe: Wardrobe
var rig: Rig
var cloth := Drape.new()
var grasp := Grasp.new()
var model: Node3D
var clothes: Node3D
var figure: Node3D
var skeleton: Skeleton3D
var materials := {}
var look := Appearance.standard()
## Direction to the light in the scene she stands in.
var sun := Vector3(-.55,.42,.94).normalized()
## Wind on her hair, in the scene's axes, metres per second.
var wind := Vector3.ZERO
var tips := Vector3.ZERO
var tips_speed := Vector3.ZERO
var crown := Vector3.ZERO
var crown_speed := Vector3.ZERO
var tips_time := -1.
## Her head in the model's frame, as last posed.
var facing := Transform3D.IDENTITY

func _init() -> void:
	head = Head.new()
	model = head.model
	add_child(model)
	wardrobe = Wardrobe.new(head)
	materials = head.materials
	materials.merge(wardrobe.materials)
	clothes = wardrobe.clothes
	figure = wardrobe.figure
	skeleton = wardrobe.skeleton
	rig = Rig.new(skeleton)
	var wrist := rig.pivot("Hand.L")
	grasp.bind(skeleton.get_node("Figure"),wrist)
	for fit in wardrobe.outfits:
		for id: String in HANDS:
			var node := clothes.get_node_or_null(fit+"/"+fit+id)
			if node!=null and _has_hand(node,wrist): grasp.bind(node,wrist)
	for node in head.nodes: node.extra_cull_margin = .3
	wear(look)

## Every file she is built from, for a loader that must not stall the frame.
static func files() -> PackedStringArray:
	var out := PackedStringArray([Head.MODEL,Head.STROKES,Head.FRINGE_DEPTH,Head.SURFACE,Head.FACE_SHADER,Head.INK,
		Wardrobe.FIGURE,Wardrobe.GARMENTS,Wardrobe.FIBRE,Wardrobe.CLOTH,Wardrobe.GLASS])
	for id: String in Appearance.PARTS.outfit:
		for map in ["folds","flex"]:
			if ResourceLoader.exists(Wardrobe.MAPS%[map,id]): out.append(Wardrobe.MAPS%[map,id])
	return out

## Whether her helmet is on. Only the pressure suit has one to wear.
func sealed() -> bool:
	return look.parts.outfit=="pressure" and look.parts.helmet=="on" and has_outfit("pressure")

func has_outfit(id: String) -> bool:
	return id.capitalize() in wardrobe.outfits

## Her helmet off her head, for the owner to place. Free it with her.
func spare_helmet() -> Node3D:
	var out := wardrobe.spare()
	materials.Shield = wardrobe.materials.Shield
	return out

## Through her own eyes the camera sits inside her head, so only its shadow is drawn.
func show_head(on: bool) -> void:
	for node: MeshInstance3D in head.moving+wardrobe.shells():
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	wardrobe.glaze(on)

## A camera at her eyes, in the frame she stands in.
func eyes() -> Transform3D:
	return model.transform*facing*Transform3D(Basis(Vector3.UP,PI),Vector3(0.,0.,.085))

# Only some outfits put a glove or a cuff past the wrist.
func _has_hand(node: MeshInstance3D, wrist: Vector3) -> bool:
	var box := node.mesh.get_aabb()
	return box.end.x>wrist.x-.02 and box.position.y<wrist.y-.05

## Put on a whole look. The caller has checked it with Appearance.error().
func wear(next: Dictionary) -> void:
	look = next.duplicate(true)
	wardrobe.show(_fit())
	wardrobe.helmet(look.parts.helmet=="on")
	rig.collared = .45 if sealed() else 0.
	for id: String in ["Hair","Fringe"]: materials[id].set_shader_parameter("dye",Appearance.shade(look,"hair"))
	materials.Iris.set_shader_parameter("stain",Appearance.shade(look,"iris"))
	for fit in wardrobe.outfits:
		for id in ["Lining","Crest"]:
			var mat: ShaderMaterial = materials.get(fit+id)
			if mat!=null: mat.set_shader_parameter("tint",Appearance.shade(look,"trim"))

# The garment group for the look, or the first one if this outfit was never built.
func _fit() -> String:
	var name: String = str(look.parts.outfit).capitalize()
	return name if name in wardrobe.outfits else wardrobe.outfits[0]

## How the scene lights her: the key and fill she is mixed under, how much warm rim, and
## the scene's light relative to a studio's. `graded` undoes the game's tone curve.
func light(key: Vector3, fill: Vector3, warm: float, level: float, graded: bool) -> void:
	for mat: ShaderMaterial in materials.values():
		for layer: ShaderMaterial in [mat,mat.next_pass]:
			if layer==null: continue
			layer.set_shader_parameter("graded",graded)
			layer.set_shader_parameter("level",level)
		mat.set_shader_parameter("light_color",key)
		mat.set_shader_parameter("fill_color",fill)
		mat.set_shader_parameter("sunset",warm)
		mat.set_shader_parameter("refined",true)
	for id in ["Face"]: materials[id].set_shader_parameter("fringe",true)

func _axes() -> Basis:
	return model.global_basis.orthonormalized() if is_inside_tree() else model.basis

# The tips lag behind the head's own acceleration, overshoot and settle.
# Air drag bends them back at speed. Units are those of the hair shader.
func _trail(now: float, drag: Vector3, at: Vector3) -> Vector3:
	var turned := _axes()
	var dt := now-tips_time
	if tips_time<0. or dt<0. or dt>.1:
		tips = drag
		tips_speed = Vector3.ZERO
		crown_speed = Vector3.ZERO
	elif dt>0.:
		var speed := (at-crown)/dt
		var pull := (speed-crown_speed)/dt
		crown_speed = speed
		# A new gait or a landing can jump the speed between two frames.
		pull = (pull.limit_length(26.)*turned)*1000./.76*FOLLOW
		tips_speed += (SPRING*(drag-tips)-pull)*dt
		tips_speed *= exp(-DAMPING*dt)
		tips += tips_speed*dt
	crown = at
	tips_time = now
	return tips/(1.+tips.length()/46.)*Vector3(1.,.55,1.)

# A light breeze comes in gusts a few seconds apart.
func _breeze(now: float) -> Vector3:
	if wind==Vector3.ZERO: return Vector3.ZERO
	var gust := .55+.30*sin(.83*now)+.22*sin(1.97*now+1.3)+.10*sin(5.3*now)
	return (wind*_axes())*2.6*maxf(gust,0.)

## Stand, walk or climb as `m` has it.
func sample(m: Motion) -> void:
	rig.apply(m)
	model.transform = Transform3D(Basis(Vector3.UP,m.yaw),m.pos+Vector3.UP*EYES)
	var curl := .08+.63*m.drive*(1.-m.launch)+.14*m.crouch
	grasp.apply((Vector2.ONE-m.grip)*curl+m.hold,m.spread)
	var sight := Vector2(.54*rig.glance+.42*m.turn+.55*m.look_turn,-m.climbing*.47+maxf(0.,-m.pitch)*1.8)
	var focus := .46*m.drive+.35*m.climbing+.31*m.plant_load+.21*m.impact
	var drag := Vector3.UP*3.*m.launch*m.air-Vector3.BACK*2.6*m.speed
	var smile := 0.
	if m.carry!=null:
		sight = sight.lerp(rig.regard,m.carry.poise)
		smile = .62*m.carry.poise
	settle(Transform3D(model.basis,m.pos),m.time,sight,focus,drag,smile)

## In a seat. She stands in the stage's frame, so parent her to the stage.
func sit(s: Sitting) -> void:
	rig.apply(s)
	model.transform = s.frame*Transform3D(Basis.IDENTITY,Vector3.UP*EYES)
	grasp.apply(s.hold,s.spread)
	settle(s.frame,s.time,Vector2(-.55*s.look.x,-.6*s.look.y),0.,Vector3.ZERO)

## The rest of a posed figure: loose cloth, face, hair and light. `body` places the
## ground under her in the scene.
func settle(body: Transform3D, now: float, sight: Vector2, focus: float, drag: Vector3, smile := 0.) -> void:
	cloth.update(rig,body,now)
	wardrobe.hang(rig.closed,rig.tight,cloth.out)
	var turn: Transform3D = rig.pose.Head
	turn.origin += turn.basis*VIEW_ORIGIN-VIEW_ORIGIN
	facing = turn
	for node in head.moving: node.transform = turn
	var blink := Head.blink(fposmod(now,3.87),1.18)
	head.express(sight,Vector2.ONE*blink,maxf(look.shapes.Smile,smile),maxf(focus,look.shapes.Focus))
	var wave := _trail(now,drag+_breeze(now),model.transform*(turn*Vector3.ZERO))
	# Nothing moves the air inside a helmet.
	if sealed(): wave = Vector3.ZERO
	for id in ["Hair","Fringe","Pin"]: head.sway(id,wave)
	# Keep a little of the light in front of her, so her face reads from every side.
	var key := (sun+.31*_axes().z+.14*Vector3.UP).normalized()
	for mat: ShaderMaterial in materials.values(): mat.set_shader_parameter("light_dir",key)
