class_name Finishes
extends RefCounted

# Every material the campus is made of, by name, as data: a surface from assets/campus/surface/
# and how it is worn, tinted and lit. An area keeps its own in its FINISHES, so a name says
# the same thing in Campus, in Masonry and on a prop's mesh.
#
# What an area keeps to itself is read only when she sets out for it (AREAS).
#
# {map, tint, tile (m, the tile's own size if absent), gloss (roughness), metal, spec, depth, relief,
#  swing, drift, vary, grime, bare [colour, how much], rubbed} are shaders/expedition/finish.gdshaderinc's.
# {slab, joint, bond, lip, heave, fill, lane} lay it as slabs (deck.gdshader); {coat, coat_rough}
# lacquer it (coated.gdshader); {shader} is a shader of its own, whose `map` it lays itself and whose other
# keys are its uniforms;
# {light} glows. Clear glass is the shader glazing.

const DIR := "res://assets/campus/surface/"
const PROPS := "res://assets/campus/props/"
const SHADERS := "res://shaders/expedition/"
## Metres across each tile, as surfaces.py makes them.
const TILES := {"concrete": 2.4, "plaster": 1.6, "stone": 1.2, "terrazzo": 1., "wood": 1.3, "cloth": .2, "carpet": .9,
	"brushed": .8, "paint": 1.1, "rubber": .5, "vinyl": .6, "asphalt": 1.4, "acoustic": .6}
const SHARED := {
	"deck": {"map": "stone", "tint": "9d9892", "gloss": .62, "slab": Vector2(1.2,1.2), "joint": .004, "vary": .09, "grime": .10, "fill": "4a4642"},
	"terrazzo": {"map": "terrazzo", "tile": .8, "depth": 1.2, "tint": "a9a59d", "gloss": .26, "slab": Vector2(1.8,1.8), "joint": .0015, "vary": .02, "lip": 0., "heave": .001, "fill": "8a7347"},
	"gravel": {"map": "asphalt", "tint": "8f826d", "tile": 1., "gloss": .92, "slab": Vector2(400.,400.), "joint": 0., "heave": 0., "relief": 1.2},
	"asphalt": {"map": "asphalt", "tint": "3b3d41", "gloss": .88, "slab": Vector2(400.,400.), "joint": 0., "heave": 0., "drift": .10},
	"apron": {"map": "concrete", "tint": "87898c", "gloss": .80, "slab": Vector2(5.,5.), "joint": .011, "vary": .07, "grime": .16, "fill": "24252a", "bond": 0.},
	"stone": {"map": "concrete", "tint": "a39b92", "gloss": .78, "relief": .8, "drift": .06, "grime": .10},
	"roof": {"map": "concrete", "tint": "a6a098", "gloss": .74, "relief": .6, "drift": .05},
	"wall": {"map": "plaster", "tint": "bdb7ae", "gloss": .80, "relief": 1.2},
	"metal": {"map": "paint", "tint": "3f4751", "gloss": .44, "bare": ["8f949a",.55], "rubbed": .34, "spec": .5},
	"brass": {"map": "brushed", "tint": "b08a52", "gloss": .34, "metal": 1., "bare": ["d0b070",.4], "rubbed": .22},
	"mirror": {"map": "paint", "tint": "d8dcdf", "gloss": .04, "metal": 1., "swing": .15, "relief": 0., "depth": 0.},
	"trim": {"map": "paint", "tint": "b8521f", "gloss": .48, "bare": ["7e6a58",.5]},
	"wood": {"map": "wood", "tint": "80593c", "gloss": .50, "vary": .08, "bare": ["b08a62",.35], "rubbed": .40},
	"soil": {"map": "asphalt", "tint": "3a2a20", "gloss": .96, "relief": 1.6, "tile": .7},
	"dark": {"map": "paint", "tint": "262b34", "gloss": .40},
	"cloth": {"map": "cloth", "tint": "434e5a", "gloss": .95, "spec": .25},
	"seat": {"map": "cloth", "tint": "4b6a80", "gloss": .95, "spec": .25},
	"carpet": {"map": "carpet", "tint": "545f68", "gloss": .98, "spec": .15},
	"dome": {"map": "paint", "tint": "c8c4bc", "gloss": .42, "tile": 6.},
	"shell": {"map": "paint", "tint": "cac7c1", "gloss": .55, "tile": 6.},
	"lining": {"map": "paint", "tint": "bfbab1", "gloss": .52},
	"rust": {"map": "concrete", "tint": "8f4a28", "gloss": .80, "drift": .12},
	"land": {"shader": "land", "map": "green_rock"},
	"town": {"shader": "town", "sheets": ["town_tiles","town_relief","town_rooms","town_signs"]},
	"town_fading": {"shader": "town", "with": "FADING", "sheets": ["town_tiles","town_relief","town_rooms","town_signs"]},
	"hedge": {"shader": "hedge", "map": "green_hedge"},
	"bed": {"shader": "lawn", "map": "green_turf"},
	"glass": {"shader": "glazing"},
	"lamp": {"light": Color(1.9,1.62,1.25)},
}

## Props that more than one area puts down, from shared_props.py, and what stops her at each.
const COMMON: Array[String] = ["bench"]
const BENCH := [AABB(Vector3(-1.05,0.,-.22),Vector3(2.1,.45,.44))]

## The areas whose own finishes (OWN) and models (MODELS) are read only when she is on her way there.
const AREAS: Array[String] = ["academy","launch","make","air","trade","research","summit"]
## What the cars are made of, which is read after the first place she is in.
const CARS := "motors"

static func has(area: String) -> bool:
	return area in AREAS or area==CARS

static func script_of(area: String) -> GDScript:
	match area:
		"academy": return Academy
		CARS: return MotorFinishes
		"launch": return LaunchPark
		"make": return WorksPark
		"air": return AirPark
		"trade": return HarbourPark
		"research": return ResearchPark
	return SummitPark

## Every finish that is there from the start, or an area's own.
static func table(area := "") -> Dictionary:
	if area!="": return script_of(area).OWN
	var out := SHARED.duplicate()
	for rows in sets(): out.merge(rows)
	return out

static func sets() -> Array[Dictionary]:
	return [Carriage.FINISHES,Station.FINISHES,Terrace.FINISHES,LaunchPark.FINISHES,Garden.FINISHES,District.FINISHES]

const Station := preload("res://sim/expedition/station.gd")
const Garden := preload("res://sim/expedition/garden.gd")

static func surfaces(area := "") -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in table(area).values():
		if row.has("map") and not out.has(row.map): out.append(row.map)
	return out

## Every prop that is there from the start, or an area's own.
static func props(area := "") -> Array[String]:
	var out: Array[String] = []
	for ids: Array in ([script_of(area).MODELS] if area!="" else [COMMON,Carriage.PROPS,Station.PROPS,Terrace.PROPS,LaunchPark.PROPS,Garden.PROPS]):
		for id: String in ids:
			if not out.has(id): out.append(id)
	return out

## Everything the campus reads from disk for its looks, at the start or for one area. A worker thread may load none of it.
static func files(area := "") -> PackedStringArray:
	var out := PackedStringArray()
	for id in surfaces(area):
		for part: String in ["_a","_n"]: out.append(DIR+id+part+".webp")
	for id in props(area): out.append(PROPS+id+".glb")
	var rows := table(area).values()
	for row: Dictionary in rows:
		if row.has("sheet") and not out.has(DIR+str(row.sheet)+".webp"): out.append(DIR+str(row.sheet)+".webp")
		for each: String in row.get("sheets",[]): if not out.has(DIR+each+".webp"): out.append(DIR+each+".webp")
	if area=="":
		for id: String in ["finish","coated","deck"]: out.append(SHADERS+id+".gdshader")
	for row: Dictionary in rows:
		if row.has("shader") and not out.has(SHADERS+str(row.shader)+".gdshader"): out.append(SHADERS+str(row.shader)+".gdshader")
	return out

## Whether a material is clear glass, which no lamp should light and no sun should throw a shadow from.
static func clear(mat: Material) -> bool:
	return mat is ShaderMaterial and mat.shader.resource_path==SHADERS+"glazing.gdshader"

static func make(id: String, row: Dictionary) -> Material:
	if row.has("light"):
		var lit := StandardMaterial3D.new()
		lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lit.albedo_color = row.light
		return lit
	var out := ShaderMaterial.new()
	out.shader = load(SHADERS+str(row.get("shader","deck" if row.has("slab") else "coated" if row.has("coat") else "finish"))+".gdshader")
	if row.has("with"):
		# The same shader with a part of it that costs something, which only what needs it has.
		var other := Shader.new()
		other.code = out.shader.code.replace("shader_type spatial;","shader_type spatial;\n#define "+str(row.with))
		out.shader = other
	if row.has("map"):
		_skin(out,row.map)
		out.set_shader_parameter("tile",row.get("tile",TILES.get(row.map,1.)))
	if row.has("sheet"): out.set_shader_parameter("sheet",load(DIR+str(row.sheet)+".webp"))
	for each: String in row.get("sheets",[]): out.set_shader_parameter(each,load(DIR+each+".webp"))
	for key: String in row:
		if key in ["shader","map","tile","sheet","live","glow"] and row.has("live") or key in ["shader","with","map","tile","sheet","sheets"]: continue
		if key=="bare": out.set_shader_parameter("bare",Color(Color(row.bare[0]),row.bare[1]))
		else: out.set_shader_parameter(key,_value(row[key]))
	return out

static func _skin(out: ShaderMaterial, map: String) -> void:
	out.set_shader_parameter("skin",load(DIR+map+"_a.webp"))
	out.set_shader_parameter("weave",load(DIR+map+"_n.webp"))

static func _value(v: Variant) -> Variant:
	return Color(v) if v is String and Color.html_is_valid(v) else v
