extends SceneTree

const LAB := preload("res://tools/wardrobe_lab.tscn")
const Step := preload("res://sim/character/step.gd")
const Skinned := preload("res://tools/character/skinned.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("WARDROBE FAIL ",what)

func key(lab, code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	lab._input(e)
	lab.apply()

func inspect_fit(lab, name: String) -> void:
	var fit: Node3D = lab.clothes.get_node(name)
	expect(fit.is_visible_in_tree(),name+" selected")
	var low := Vector2(INF,INF)
	var tall := 0.
	var count := 0
	var jacket := name+("Canvas" if name=="Flight" else "Marine")
	var pants := name+("Canvas" if name=="Flight" else "Twill")
	var hands := name+("Glove" if name=="Flight" else "Skin")
	var fork := INF
	var tips := Vector2(INF,INF)
	var depth := Vector2(-INF,-INF)
	var peak := Vector2.ZERO
	var zipper := -INF
	for node: MeshInstance3D in fit.find_children("*","MeshInstance3D"):
		expect(node.skin!=null and node.get_node(node.skeleton)==lab.skeleton,str(node.name)+" uses the body rig")
		var local: Transform3D = lab.clothes.global_transform.affine_inverse()*node.global_transform
		var data := node.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var mask: Variant = data[Mesh.ARRAY_TEX_UV2]
		expect(mask != null and mask.size()==points.size(),str(node.name)+" imports the contact channel")
		var near := 0
		var clear := 0
		for i in points.size():
			var p: Vector3 = local*points[i]
			if not p.is_finite() or absf(p.x)>.35 or absf(p.z)>.25:
				expect(false,str(node.name)+" finite and in metres")
				break
			var side := int(p.x>0.)
			# Sample in the outfit frame, independent of zoom and rotation.
			var x := absf(p.x)
			if node.name==pants and x<.001 and p.y>.65:
				fork = minf(fork,p.y)
			if node.name==hands and x>.185 and p.y>.5:
				tips[side] = minf(tips[side],p.y)
			if node.name==jacket and p.y>1.20 and p.y<1.38:
				if x<.003:
					zipper = maxf(zipper,p.z)
			low[side] = minf(low[side],p.y)
			tall = maxf(tall,p.y)
			if mask!=null:
				if mask[i].x>.25: near += 1
				if mask[i].x<.05: clear += 1
		if node.name==jacket:
			for side in 2:
				var top := fullest(local*points,data[Mesh.ARRAY_INDEX],-1. if side==0 else 1.)
				peak[side] = top.x
				depth[side] = top.y
		if str(node.name)==name+"Canvas":
			expect(near>50 and clear>50,name+" fabric has contact shadows and clear areas")
		count += points.size()
	expect(count>0 and tall>1.5 and tall<lab.EYES,name+" reaches the head")
	expect(low.length()<.001,name+" left and right soles on the floor")
	expect(fork>.90 and fork<.94,name+" trouser fork")
	expect(zipper>.118 and zipper<.136,name+" zipper bridge")
	for side in 2:
		expect(tips[side]>.72 and tips[side]<.76,name+" relaxed hand height")
		expect(peak[side]>1.268 and peak[side]<1.308,name+" panel height")
		expect(depth[side]>zipper+.012 and depth[side]<zipper+.028,name+" chest curvature")
	print("%s fork %.3f m, panel depth %.3f m, zipper %.3f m"%[name,fork,depth.x,zipper])
	for id in ["Tape","Alloy","Hide","Rubber","Skin","Knit"]:
		var mat: ShaderMaterial = lab.materials.get(name+id)
		expect(mat!=null and mat.get_shader_parameter("finish")==lab.Wardrobe.FINISH[id],name+" "+id+" finish")

# Height and depth of the chest's fullest point on one side. The mesh is too
# coarse to trust its vertices, so follow the edges across a few planes.
func fullest(points: PackedVector3Array, index: PackedInt32Array, side: float) -> Vector2:
	var best := Vector2(0.,-INF)
	for i in index.size():
		var a := points[index[i]]
		var b := points[index[i-2 if i%3==2 else i+1]]
		for x in [.046,.049,.053,.057,.060]:
			var at: float = x*side
			if (a.x-at)*(b.x-at)>=0.: continue
			var p := a.lerp(b,(at-a.x)/(b.x-a.x))
			if p.y>1.20 and p.y<1.38 and p.z>best.y: best = Vector2(p.y,p.z)
	return best

func slice(points: PackedVector3Array, index: PackedInt32Array, height: float) -> Rect2:
	# Where the surface crosses a height, whatever the mesh density.
	var out := Rect2()
	var first := true
	for i in range(0,index.size(),3):
		for k in 3:
			var a := points[index[i+k]]
			var b := points[index[i+(k+1)%3]]
			if (a.y<height)==(b.y<height): continue
			var p := a.lerp(b,(height-a.y)/(b.y-a.y))
			if p.x<=0.: continue
			var at := Vector2(p.x,p.z)
			out = Rect2(at,Vector2.ZERO) if first else out.expand(at)
			first = false
	return out

func check_leg(points: PackedVector3Array, index: PackedInt32Array) -> void:
	# Transverse sections in the barefoot frame keep the stance independent
	# of the camera and the folds on either set of trousers.
	var knee := slice(points,index,.508)
	var calf := slice(points,index,.360)
	var ankle := slice(points,index,.125)
	var heel := INF
	var toe := -INF
	var arch := INF
	var contacts := Vector2i.ZERO
	for p in points:
		if p.y>.095: continue
		heel = minf(heel,p.z)
		toe = maxf(toe,p.z)
		if absf(p.z-.03)<.008: arch = minf(arch,p.y)
		if p.y<.0003:
			if p.z<-.025: contacts.x += 1
			if p.z>.077 and p.z<.12: contacts.y += 1
	expect(knee.size.x>.064 and knee.size.x<.076 and knee.end.y<.055,"knee width and forward reach")
	expect(ankle.get_center().distance_to(Vector2(.089,-.014))<.004 and ankle.size.x>.04,"ankle over boot")
	expect(calf.get_center().x>knee.get_center().x and calf.get_center().x<ankle.get_center().x,"calf stays inside stance")
	expect(calf.position.y<knee.position.y-.022 and calf.end.y<knee.end.y-.015,"calf fullness behind shin")
	expect(contacts.x>5 and contacts.y>5 and arch>.002 and arch<.009,"heel and ball planted with a raised arch")
	var length := toe-heel
	var fraction := (ankle.get_center().y-heel)/length
	expect(length>.210 and length<.230 and fraction>.225 and fraction<.265,"ankle position along sole")

func section(data: Array, height: float) -> PackedVector2Array:
	# Intersect the triangles at the tape height, independent of vertex spacing.
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var cut := PackedVector2Array()
	for i in range(0,indices.size(),3):
		var a := points[indices[i+2]]
		for j in 3:
			var b := points[indices[i+j]]
			if (a.y<height)!=(b.y<height):
				var p := a.lerp(b,(height-a.y)/(b.y-a.y))
				cut.append(Vector2(p.x,p.z))
			a = b
	return cut

func tape_length(cut: PackedVector2Array) -> float:
	# A taut tape spans concavities in the fabric.
	if cut.size()<3: return 0.
	var hull := Geometry2D.convex_hull(cut)
	var length := 0.
	for i in hull.size():
		length += hull[i].distance_to(hull[i-1])
	return length

func check_top(cut: PackedVector2Array, points: PackedVector3Array) -> void:
	var peak: Array[Vector2] = [Vector2.ZERO,Vector2.ZERO]
	var center := 0.
	for p in cut:
		var side := int(p.x>0.)
		if p.y>peak[side].y: peak[side] = p
		if absf(p.x)<.002: center = maxf(center,p.y)
	for point: Vector2 in peak:
		expect(absf(point.x)>.038 and absf(point.x)<.056,"top rounds outside the centre panel")
		expect(point.y-center>.004 and point.y-center<.009,"knit spans the sternum")
		var breadth := 0.
		for p in cut:
			if p.x*point.x>0. and p.y>=point.y-.01:
				breadth = maxf(breadth,absf(p.x))
		expect(breadth>.068 and breadth<.080,"broad leading curve of the training top")
		# The upper slope is longer than the turn into the lower band.
		var low := INF
		var high := -INF
		for p in points:
			if absf(p.x-point.x)<.002 and p.z>=point.y-.010 and p.y>1.:
				low = minf(low,p.y)
				high = maxf(high,p.y)
		expect(low>1.216 and low<1.234 and high>1.272 and high<1.290,"rounded side silhouette")

func check_body(lab) -> void:
	var shell: MeshInstance3D = lab.skeleton.get_node("Figure")
	expect(lab.fitting and shell.is_visible_in_tree(),"open on fitting body")
	expect(not lab.clothes.get_node("Flight").visible and not lab.clothes.get_node("Base").visible and not lab.clothes.get_node("Pressure").visible,"only body on entry")
	var height := shell.get_aabb().size.y
	expect(height>1.50 and height<1.52,"barefoot shell reaches portrait")
	expect(is_equal_approx(lab.figure.position.y-lab.clothes.position.y,lab.FOOTBED),"reference registered at boot footbed")
	var ranges := {}
	var bust := 0.
	var underbust := 0.
	var floor_y := Vector2(INF,INF)
	for i in shell.mesh.get_surface_count():
		var id := shell.mesh.surface_get_material(i).resource_name
		var data := shell.mesh.surface_get_arrays(i)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var mat: ShaderMaterial = shell.get_surface_override_material(i)
		expect(mat!=null and mat.get_shader_parameter("fabric")>=0,"mapped body material "+id)
		var layers := Vector2i.ZERO
		for p in points:
			if not p.is_finite():
				expect(false,"finite body vertex")
				break
			var side := int(p.x>0.)
			floor_y[side] = minf(floor_y[side],p.y)
			if absf(p.x)<.090 and p.z>.04:
				if p.y>.812 and p.y<.970: layers.x += 1
				if p.y>1.196 and p.y<1.284: layers.y += 1
		ranges[id] = layers
		if id=="Skin": check_leg(points,data[Mesh.ARRAY_INDEX])
		if id=="Jersey":
			var cut := section(data,1.250)
			check_top(cut,points)
			bust = tape_length(cut)
		if id=="Elastic":
			var cut := section(data,1.182)
			underbust = tape_length(cut)
			var front := 0.
			for p in cut: front = maxf(front,p.y)
			expect(front>.068 and front<.086,"lower edge returns to the ribs")
	print("Training top circumference %.1f cm, band %.1f cm"%[bust*100.,underbust*100.])
	expect(absf(underbust-.623)<.004 and absf(bust-.767)<.004,"standing fit tape lengths")
	expect(floor_y.length()<.0002,"both feet stand on the floor")
	expect(ranges.has("Binding") and ranges.has("Elastic"),"separate binding and elastic")
	expect(ranges.get("Skin")==Vector2i.ZERO,"covered front panels")
	var panels: Vector2i = ranges.get("Jersey",Vector2i.ZERO)
	expect(panels.x>200 and panels.y>200,"upper and lower panels present")
	var pose: Transform3D = lab.model.global_transform
	key(lab,KEY_M)
	expect(lab.guides and lab.marks.footbed==lab.FOOTBED,"barefoot height guides")
	key(lab,KEY_X)
	expect(lab.split and lab.figure.visible and lab.clothes.get_node("Flight").visible,"compare body and flight")
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.shift_pressed = true
	drag.position = Vector2(root.size.x*.37,20.)
	lab._input(drag)
	lab.apply()
	expect(absf(lab.divider-.37)<.01,"comparison divider moves")
	for id in ["FigureSkin","FlightCanvas","BaseMarine"]:
		expect(is_equal_approx(lab.materials[id].get_shader_parameter("divider"),lab.divider),"matching divider on "+id)
	key(lab,KEY_F)
	expect(lab.figure.visible and lab.clothes.get_node("Base").visible,"compare body and base")
	key(lab,KEY_F)
	key(lab,KEY_X)
	key(lab,KEY_U)
	expect(not lab.figure.visible and lab.clothes.get_node("Flight").visible,"switch to flight suit")
	expect(lab.model.global_transform==pose and lab.marks.footbed==0.,"keep pose with dressed floor")
	key(lab,KEY_M)


func skin_point(lab, skin: Skin, data: Array, index: int) -> Vector3:
	# Sample the imported binding rather than trusting joint positions
	# alone. A wrong arm weight can move the top with the wrist.
	var point: Vector3 = data[Mesh.ARRAY_VERTEX][index]
	var count: int = data[Mesh.ARRAY_BONES].size()/data[Mesh.ARRAY_VERTEX].size()
	var result := Vector3.ZERO
	for i in count:
		var w: float = data[Mesh.ARRAY_WEIGHTS][index*count+i]
		if w==0.: continue
		var bind: int = data[Mesh.ARRAY_BONES][index*count+i]
		var bone: int = lab.skeleton.find_bone(skin.get_bind_name(bind))
		if bone<0: return Vector3.INF
		result += w*(lab.skeleton.get_bone_global_pose(bone)*skin.get_bind_pose(bind)*point)
	return result

func garment_point(lab, fit: String, fabric: String, target: Vector3) -> Vector3:
	var item: MeshInstance3D = lab.clothes.get_node(fit+"/"+fit+fabric)
	var data := item.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var nearest := -1
	for i in vertices.size():
		# Sample the tread blocks that bear weight, past the raised arch.
		if fabric=="Rubber" and vertices[i].y>-.0338: continue
		if nearest<0 or vertices[i].distance_squared_to(target)<vertices[nearest].distance_squared_to(target):
			nearest = i
	if nearest<0: return Vector3.INF
	expect(vertices[nearest].distance_to(target)<.045,fit+" sample on "+fabric)
	return skin_point(lab,item.skin,data,nearest)

func check_suits(lab) -> void:
	# Switch during a single-arm reach. Each material combines several
	# pattern pieces, so sample both the sleeve and the centre front.
	lab._choose(1)
	key(lab,KEY_Y)
	lab.seek_motion(.31)
	var when: float = lab.elapsed
	var face: Transform3D = lab.model.get_node("Face").global_transform
	for fit in ["Base","Flight"]:
		lab._choose(1 if fit=="Base" else 2)
		var cloth := "Marine" if fit=="Base" else "Canvas"
		var hand := "Skin" if fit=="Base" else "Glove"
		expect(lab.motion==&"Reach" and lab.elapsed==when and not lab.running,"hold reach in "+fit)
		expect(lab.model.get_node("Face").global_transform==face,fit+" holds the head")
		var raised := garment_point(lab,fit,hand,Vector3(.228,.795,.042))
		var lowered := garment_point(lab,fit,hand,Vector3(-.228,.795,.042))
		expect(raised.y>1.83 and lowered.y<.85,fit+" hands follow opposite wrists")
		var sleeve := garment_point(lab,fit,cloth,Vector3(.185,1.215,.010))
		var front := garment_point(lab,fit,cloth,Vector3(.02,1.240,.125))
		expect(sleeve.y>1.40 and absf(front.y-1.240)<.027,fit+" arm moves independently of zip")
	key(lab,KEY_X)
	key(lab,KEY_W)
	lab.seek_motion(.21875)
	expect(lab.split and lab.figure.visible and lab.clothes.get_node("Flight").visible,"compare while walking")
	for fit in ["Flight","Base"]:
		lab._choose(2 if fit=="Flight" else 1)
		var heel := garment_point(lab,fit,"Rubber",Vector3(.089,-lab.FOOTBED,-.032))
		var swing := garment_point(lab,fit,"Rubber",Vector3(-.089,-lab.FOOTBED,-.032))
		expect(absf(heel.y+lab.FOOTBED)<.002 and swing.y>.035,fit+" boot contact and swing")
		expect(lab.split and lab.motion==&"Walk" and not lab.running,fit+" keeps comparison")
	key(lab,KEY_X)
	key(lab,KEY_F)
	expect(lab.flight and lab.motion==&"Walk" and not lab.fitting,"change suits without losing the walk")
	key(lab,KEY_U)
	expect(lab.fitting and lab.motion==&"Walk","return to moving body")
	key(lab,KEY_R)

func triangles(holder: Node) -> int:
	var total := 0
	for node in holder.find_children("*","MeshInstance3D",true,false):
		for i in node.mesh.get_surface_count():
			total += node.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size()/3
	return total

# What a game character can afford, and the channels that make up for it.
func check_cloth(lab) -> void:
	var body := triangles(lab.figure)
	var counts := {}
	for fit in lab.wardrobe.outfits:
		var suit: Node3D = lab.clothes.get_node(fit)
		counts[fit] = triangles(suit)
		var zones := {}
		var held := 0
		var stray := 0
		for node: MeshInstance3D in suit.get_children():
			if node in lab.wardrobe.panes(): continue
			var mat: ShaderMaterial = node.material_override
			var folds: Texture2D = mat.get_shader_parameter("folds")
			var flexed: Texture2D = mat.get_shader_parameter("flexed")
			expect(folds!=null and flexed!=null and folds.get_size()==flexed.get_size(),str(node.name)+" still and bent fold maps match")
			for i in node.mesh.get_surface_count():
				var data := node.mesh.surface_get_arrays(i)
				var extra: PackedFloat32Array = data[Mesh.ARRAY_CUSTOM0]
				var bind: PackedColorArray = data[Mesh.ARRAY_COLOR]
				var n := bind.size()
				if extra.size()!=4*n:
					expect(false,str(node.name)+" carries fold and swing channels")
					continue
				for j in n:
					var zone := roundi(extra[4*j+2])
					var loose := extra[4*j+3]
					var height := 2.*bind[j].r
					if zone<0 or zone>5 or loose<-.001 or loose>1.001 or extra[4*j]<-.001 or extra[4*j]>1.001 or extra[4*j+1]<-.001 or extra[4*j+1]>1.001:
						stray += 1
					zones[zone] = maxf(zones.get(zone,0.),loose)
					# Stitched into the boot shaft and the cuff. The bind
					# height is stored in steps of 8 mm.
					if (zone in [2,3] and height<.232) or (zone in [4,5] and height<.912):
						if loose>.001: held += 1
		expect(stray==0,fit+" fold coordinates and swing in range")
		expect(held==0,fit+" cloth held at the boot and cuff")
		for zone in [2,3,4,5]: expect(zones.get(zone,0.)>.35,fit+" loose cloth in zone %d"%zone)
	print("Triangles: body %d, suits %s"%[body,counts])
	expect(body>20000 and body<40000,"body triangle budget")
	expect(counts.Flight>40000 and counts.Flight<75000 and counts.Base>30000 and counts.Base<60000,"suit triangle budget")
	# The helmet is about 14,000 of these.
	expect(counts.Pressure>50000 and counts.Pressure<85000,"pressure suit triangle budget")

# The shader presses a crease in along the normals (swing.gdshaderinc). Piping whose own
# normals fan out would swell into a ball there, so press every trim fully and measure it.
func check_trim(lab) -> void:
	for fit in lab.wardrobe.outfits:
		var worst := 0.
		var where := ""
		for id in ["Light","Glass","Alloy","Brass","Lining"]:
			var node: MeshInstance3D = lab.clothes.get_node_or_null(fit+"/"+fit+id)
			if node==null: continue
			var data := node.mesh.surface_get_arrays(0)
			var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
			var bind: PackedColorArray = data[Mesh.ARRAY_COLOR]
			var extra: PackedFloat32Array = data[Mesh.ARRAY_CUSTOM0]
			var index: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			var pressed := points.duplicate()
			for i in points.size(): pressed[i] += press(roundi(extra[4*i+2]),bind[i],normals[i])
			for j in range(0,index.size(),3):
				for k in 3:
					var a := index[j+k]
					var b := index[j+(k+1)%3]
					var grown := pressed[a].distance_to(pressed[b])-points[a].distance_to(points[b])
					if grown>worst:
						worst = grown
						where = "%s at %.2f, an edge of %.1f mm"%[id,points[a].y,1000.*points[a].distance_to(points[b])]
		print("%s trim grows %.1f mm in a closed joint (%s)"%[fit,1000.*worst,where])
		expect(worst<.006,fit+" trim keeps its shape in a closed joint")

func press(zone: int, at: Color, normal: Vector3) -> Vector3:
	if zone<2: return Vector3.ZERO
	var knee := zone<4
	var inner := smoothstep(-.015,.035,.5-at.b) if knee else smoothstep(-.010,.030,at.b-.5)
	var along := absf(2.*at.r-(.508 if knee else 1.1))
	var fill := (.016 if knee else .006)*(1.-smoothstep(.015,.065,along))
	var give := (.010 if knee else .015)*smoothstep(.035,.085,along)*(1.-smoothstep(.12,.22,along))
	return normal*(fill-give)*inner

# Her hair is not simulated against the helmet, so the shell has to clear all of it.
func check_helmet(lab) -> void:
	var middle := Vector3(0.,1.56,-.02)
	var shell := PackedVector3Array()
	for id in ["Dome","Visor"]:
		var data: Array = lab.clothes.get_node("Pressure/Pressure"+id).mesh.surface_get_arrays(0)
		for i: int in data[Mesh.ARRAY_INDEX]: shell.append(data[Mesh.ARRAY_VERTEX][i]-middle)
	# The strands farthest out in each direction are the ones that could touch.
	var far := {}
	for id in ["Hair","Fringe","Pin"]:
		var node: MeshInstance3D = lab.model.get_node(id)
		for s in node.mesh.get_surface_count():
			for p: Vector3 in node.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var q: Vector3 = node.transform*p+Vector3.UP*(lab.EYES-lab.FOOTBED)-middle
				var key_ := Vector3i((q.normalized()*7.).round())
				if q.length_squared()>far.get(key_,Vector3.ZERO).length_squared(): far[key_] = q
	var least := INF
	var open := 0
	for q: Vector3 in far.values():
		var way := q.normalized()
		var reach := -1.
		for i in range(0,shell.size(),3):
			var hit = Geometry3D.ray_intersects_triangle(Vector3.ZERO,way,shell[i],shell[i+1],shell[i+2])
			if hit!=null and (reach<0. or hit.length()<reach): reach = hit.length()
		if reach<0.: open += 1
		else: least = minf(least,reach-q.length())
	print("Hair clears the helmet by %.1f mm over %d directions, %d of them out of the neck"%[1000.*least,far.size(),open])
	expect(far.size()>200 and least>.003,"hair stays inside the helmet")
	expect(open<far.size()/12,"the shell closes around her head")
	for node: MeshInstance3D in lab.wardrobe.shells()+lab.wardrobe.panes():
		var data := node.mesh.surface_get_arrays(0)
		var loose := 0
		for i in data[Mesh.ARRAY_WEIGHTS].size():
			if data[Mesh.ARRAY_WEIGHTS][i]>0. and String(node.skin.get_bind_name(data[Mesh.ARRAY_BONES][i]))!="Head": loose += 1
		expect(loose==0,str(node.name)+" is rigid and turns with the head")

# The helmet off her head: in her hand from her hip to its case, and through nothing.
func check_carry() -> void:
	const Carry := preload("res://sim/character/carry.gd")
	const HALF := Vector3(.174,.157,.157)
	var she := Explorer.new()
	root.add_child(she)
	var m := Explorer.Motion.new(0.)
	m.carry = Carry.new()
	var spot := Basis(Vector3.UP,-Expedition.START_YAW)*(Terrace.CASE-Expedition.START)
	m.carry.shelf = Carry.standing(spot,-1.35)
	m.carry.gaze = Vector3(-1.2,1.5,1.6)
	var carry := m.carry
	var slip := 0.
	var deep := 0.
	var gap := INF
	var where := ""
	for frame in 170:
		if frame==40: carry.laid = 0.
		m.advance(1./60.,Vector3.ZERO,0.,false,false,false)
		she.sample(m)
		if frame<39: continue
		var rig := she.rig
		if m.carry!=null and carry.laid<Carry.LAY:
			slip = maxf(slip,(rig.pose["Hand.R"]*rig.pivot("Hand.R")).distance_to(rig.local*m.palm[1]))
		if frame%6!=3: continue
		var into: Transform3D = carry.at.affine_inverse()*she.skeleton.global_transform
		for node: MeshInstance3D in she.clothes.get_node("Flight").get_children():
			for p in Skinned.posed(node,she.skeleton).points:
				var q: Vector3 = into*p-Carry.MIDDLE
				var off := ((q/HALF).length()-1.)*HALF.y
				if frame==39: gap = minf(gap,off)
				if -off>deep:
					deep = -off
					where = "%s at %.2f s"%[node.name,carry.laid]
	print("Helmet in hand: slips %.1f mm, %.1f mm into her clothes (%s), rests %.0f mm from them, stands %.1f mm off its case"%[
		1000.*slip,1000.*deep,where,1000.*gap,1000.*absf((carry.at*Vector3(0.,1.411,0.)).y-spot.y)])
	expect(slip<.002,"her hand stays on the helmet until it stands")
	expect(deep<.004,"the helmet passes through nothing she wears")
	expect(gap<.012,"it rests against her")
	expect(m.carry==null and absf((carry.at*Vector3(0.,1.411,0.)).y-spot.y)<.002,"it ends on its case and she lets go")
	expect(m.grip==Vector2.ZERO and m.hold==Vector2.ZERO,"and her hand is free")
	she.free()

# Bend the ball of each boot as far as the walk ever does and look for leather
# that turns inside out.
func check_boots(lab) -> void:
	var rig = lab.rig
	var angle: float = Step.BEND
	for fit in lab.wardrobe.outfits:
		var folded := 0.
		var bent := 0.
		for node: MeshInstance3D in lab.clothes.get_node(fit).get_children():
			for i in node.mesh.get_surface_count():
				var data := node.mesh.surface_get_arrays(i)
				var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
				var index: PackedInt32Array = data[Mesh.ARRAY_INDEX]
				var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
				var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
				var span := bones.size()/points.size()
				var share := PackedFloat32Array()
				share.resize(points.size())
				for j in bones.size():
					if String(node.skin.get_bind_name(bones[j])).begins_with("Toe"): share[j/span] += weights[j]
				var toe: Vector3 = rig.pivot("Toe.L")
				toe.y = Step.AXIS-lab.FOOTBED
				for j in range(0,index.size(),3):
					var w := (share[index[j]]+share[index[j+1]]+share[index[j+2]])/3.
					if w<=0.: continue
					var flat: Array[Vector3] = []
					var posed: Array[Vector3] = []
					for k in 3:
						var at := points[index[j+k]]
						flat.append(at)
						posed.append(at.lerp(toe+Basis(Vector3.RIGHT,-angle)*(at-toe),share[index[j+k]]))
					var before := (flat[1]-flat[0]).cross(flat[2]-flat[0])
					var after := (posed[1]-posed[0]).cross(posed[2]-posed[0])
					bent += before.length()*5000.
					if after.dot(Basis(Vector3.RIGHT,-angle*w)*before)<0.: folded += before.length()*5000.
		print("%s boots bent %.0f degrees: %.1f of %.0f cm2 inside out"%[fit,rad_to_deg(angle),folded,bent])
		expect(bent>300. and folded<4.,fit+" boots crease without folding through")

func check_motion(lab) -> void:
	var shell: MeshInstance3D = lab.skeleton.get_node("Figure")
	var jersey: Array
	for i in shell.mesh.get_surface_count():
		var data := shell.mesh.surface_get_arrays(i)
		var n: int = data[Mesh.ARRAY_VERTEX].size()
		expect(data[Mesh.ARRAY_WEIGHTS]!=null and data[Mesh.ARRAY_WEIGHTS].size()>=4*n,"weighted surface")
		expect(data[Mesh.ARRAY_TEX_UV2]!=null and data[Mesh.ARRAY_TEX_UV2].size()==n,"bind coordinates")
		if shell.mesh.surface_get_material(i).resource_name=="Jersey": jersey = data
	var closest := INF
	var marker := -1
	for i in jersey[Mesh.ARRAY_VERTEX].size():
		var delta: float = jersey[Mesh.ARRAY_VERTEX][i].distance_to(Vector3(.0448,1.250,.130))
		if delta<closest:
			closest = delta
			marker = i
	expect(closest<.004,"fabric marker at the front of the top")
	var rest := skin_point(lab,shell.skin,jersey,marker)
	expect(rest.distance_to(jersey[Mesh.ARRAY_VERTEX][marker])<.001,"rest pose skinning")
	key(lab,KEY_Y)
	expect(lab.motion==&"Reach" and lab.running and lab.fitting and not lab.split,"start reach on body")
	lab.seek_motion(.3)
	var wrist: int = lab.skeleton.find_bone("Hand.L")
	var other: int = lab.skeleton.find_bone("Hand.R")
	expect(lab.skeleton.get_bone_global_pose(wrist).origin.y>1.75 and lab.skeleton.get_bone_global_pose(other).origin.y<.95,"isolated lift")
	lab.seek_motion(.63)
	var raised := skin_point(lab,shell.skin,jersey,marker)
	var local: Vector3 = lab._skin_transform("Chest").affine_inverse()*raised
	expect(local.y-rest.y>.004 and local.distance_to(rest)<.02,"fabric rises locally while the rib cage turns")
	expect(lab.skeleton.get_bone_global_pose(other).origin.y>1.75,"both arms overhead")
	var frozen: float = lab.elapsed
	lab._process(.1)
	expect(lab.elapsed==frozen,"scrub holds the pose")
	key(lab,KEY_PERIOD)
	expect(is_equal_approx(lab.elapsed,frozen+1./30.),"step one frame")
	key(lab,KEY_W)
	expect(lab.motion==&"Walk" and lab.running,"start walk")
	lab.seek_motion(.125)
	var planted := Vector3(.089,0.,-.03)
	var start: Vector3 = lab._skin_transform("Foot.L")*planted
	lab.seek_motion(.30)
	var end: Vector3 = lab._skin_transform("Foot.L")*planted
	expect(absf(start.y)<.001 and absf(end.y)<.001 and absf(start.z-end.z-lab.STRIDE*.175)<.001,"planted heel follows ground")
	expect((lab._skin_transform("Foot.R")*Vector3(-.089,0.,-.03)).y>.03,"swing foot clears the floor")
	lab._advance_motion(.125,1.)
	expect(lab.heading>0. and lab.travelled.x>0.,"steer on the studio floor")
	lab.seek_motion(0.)
	var strike: Transform3D = lab._skin_transform("Shin.L")
	lab.seek_motion(1.)
	expect(lab._skin_transform("Shin.L").is_equal_approx(strike),"seamless walk loop")
	key(lab,KEY_R)
	expect(lab.motion==&"" and lab.heading==0. and lab.fitting,"return to standing fit")
	expect(skin_point(lab,shell.skin,jersey,marker).distance_to(rest)<.0001,"release deformation")
	expect(lab.model.get_node("Face").transform==Transform3D.IDENTITY,"release head pose")

func run() -> void:
	var lab = LAB.instantiate()
	root.add_child(lab)
	lab.set_process(false)
	if lab.clothes==null:
		quit(1)
		return
	for id in ["Neck","Rib","Piping","Lining","Canvas","Edge"]:
		expect(not lab.model.get_node(id).visible,"portrait crop hidden "+id)
	check_cloth(lab)
	check_boots(lab)
	check_trim(lab)
	check_helmet(lab)
	check_carry()
	check_motion(lab)
	check_suits(lab)
	check_body(lab)
	var face: MeshInstance3D = lab.model.get_node("Face")
	var hair: MeshInstance3D = lab.model.get_node("Hair")
	var crown := hair.get_aabb().end.y
	var height: float = crown+lab.EYES
	var ratio := height/(crown-face.get_aabb().position.y)
	print("Standing height %.4f m, %.2f heads"%[height,ratio])
	expect(height>1.70 and height<1.76 and ratio>6.8 and ratio<7.6,"full standing proportions")
	# Long legs, a short trunk and narrow shoulders carry the figure. Bones
	# are barefoot, so take the footbed off the standing height.
	var tall: float = height-lab.FOOTBED
	var at := func(bone: String) -> Vector3: return lab.rig.pivot(bone)
	var hip: float = at.call("Thigh.L").y/tall
	var knee: float = at.call("Shin.L").y/tall
	var shoulder: float = at.call("UpperArm.L").x/tall
	print("Hip %.1f%%, knee %.1f%%, shoulder %.1f%% of height"%[hip*100.,knee*100.,shoulder*100.])
	expect(hip>.535 and hip<.575 and knee>.285 and knee<.32,"leg proportions")
	expect(shoulder>.066 and shoulder<.082,"shoulder joints inside the rib cage line")
	key(lab,KEY_2)
	key(lab,KEY_V)
	var pose := face.global_transform
	var camera_size: float = lab.camera.size
	var eyes: float = lab.model.position.y-lab.clothes.global_position.y
	expect(eyes>1.57 and eyes<1.59,"eye height in metres")
	for id in ["Flight","Base"]:
		inspect_fit(lab,id)
		key(lab,KEY_F)
		expect(not lab.clothes.get_node(id).visible,"hide "+id)
		expect(face.global_transform==pose and lab.camera.size==camera_size,"same head and camera after swap")
		expect(face.get_blend_shape_value(face.find_blend_shape_by_name("Smile"))==1.,"keep expression")
	key(lab,KEY_4)
	var selected: bool = lab.flight
	key(lab,KEY_P)
	expect(not lab.materials.FlightSkin.get_shader_parameter("refined"),"original neck lighting")
	key(lab,KEY_P)
	expect(lab.materials.BaseSkin.get_shader_parameter("refined"),"shared face and neck lighting")
	expect(lab.flight==selected and lab.camera.size==camera_size,"comparison keeps wardrobe and framing")
	key(lab,KEY_L)
	key(lab,KEY_C)
	for id in ["Face","BaseMarine","FlightCanvas"]:
		var mat: ShaderMaterial = lab.materials[id]
		expect(mat.get_shader_parameter("cel")==lab.cel and mat.get_shader_parameter("sunset")==1.,"shared lighting "+id)
	for i in lab.VIEWS.size():
		key(lab,KEY_Z)
		expect(lab.framing==(i+1)%lab.VIEWS.size() and lab.camera.size>0.,"frame "+str(i))
	lab.yaw = PI*.5
	lab.tilt = .35
	lab.apply()
	expect(absf(lab.model.global_basis.y.x)<.0001,"pitch preserves the upright profile")
	key(lab,KEY_R)
	expect(lab.framing==0 and lab.yaw==0. and lab.tilt==0.,"reset framing and turn")
	lab.line_view()
	lab.sample_line(2.86)
	lab.apply()
	var held := face.global_transform
	key(lab,KEY_F)
	expect(lab.speaking and lab.speaking_time==2.86 and face.global_transform==held,"change outfit mid-line")
	expect(lab.framing==5 and lab.camera.size<.4,"dialogue framing")
	key(lab,KEY_R)
	expect(not lab.speaking and lab.framing==0,"reset stops dialogue")
	var instances: int = lab.model.get_child_count()
	var active := get_node_count()
	for i in 20:
		key(lab,KEY_U)
		key(lab,KEY_F)
		key(lab,KEY_X)
		key(lab,KEY_Z)
	expect(active==get_node_count() and instances==lab.model.get_child_count(),"reuse outfits and framing nodes")
	lab.free()
	var idle := get_node_count()
	for i in 4:
		var fitting = LAB.instantiate()
		root.add_child(fitting)
		key(fitting,KEY_F)
		fitting.free()
		expect(get_node_count()==idle,"release wardrobe on close")
	print("WARDROBECHECK DONE checks=%d failures=%d"%[checks,failures])
	quit(1 if failures else 0)
