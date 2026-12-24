class_name SiteModels
extends RefCounted

# The authored structures (model_sources/blender/*_sites.py, observatory_craft.py), one
# stage_<name> node each in six libraries under assets/sites/. Those files are built, not
# committed: a caller that gets null stands up its own blocks (SiteFallback).

const DIR := "res://assets/sites/%s.glb"
const STAGES := {
	"radio_sites": ["alma12a", "alma12b", "alma12c", "alma7", "alma_aos", "apex", "iram30", "jcmt", "sma", "sma_hangar", "lmt", "smt", "spt", "spt_dsl", "maser_rack"],
	"gw_sites": ["ligo_corner", "ligo_arm", "ligo_mid", "ligo_end", "virgo_corner", "virgo_arm", "virgo_end", "quad", "bsc", "bsc_cut", "beamtube", "beamsplitter_table"],
	"sn_sites": ["kamiokande", "pmt20", "pmt20_lod", "imb", "pmt8", "pmt8_lod", "lco_astrograph", "lco_swope", "lco_dupont", "lco_magellan", "blink", "plate"],
	"eclipse_sites": ["ecl_astrograph", "ecl_four", "ecl_table", "ecl_grandstand", "ecl_roca"],
	"observatory_craft": ["hubble", "galileo", "fermi"],
}

static func library_of(stage_name: String) -> String:
	for lib: String in STAGES:
		if (STAGES[lib] as Array).has(stage_name): return lib
	return "observatories"

## A copy of a structure with identity transform, or null when its library is not built.
## `open` keeps the libraries instanced between calls: pass one dictionary, then close() it.
static func stage(stage_name: String, open: Dictionary) -> Node3D:
	var lib := library_of(stage_name)
	if not open.has(lib):
		open[lib] = null
		if ResourceLoader.exists(DIR % lib):
			var packed := load(DIR % lib) as PackedScene
			var node := packed.instantiate() as Node3D if packed != null else null
			if node != null: CraftAssets._prepare(node)
			open[lib] = node
	if open[lib] == null: return null
	var src := (open[lib] as Node3D).find_child("stage_" + stage_name, true, false) as Node3D
	if src == null: return null
	var copy := src.duplicate() as Node3D
	copy.transform = Transform3D.IDENTITY
	copy.name = stage_name
	return copy

static func close(open: Dictionary) -> void:
	for lib in open:
		if open[lib] != null: (open[lib] as Node3D).free()
	open.clear()

## One structure on its own.
static func one(stage_name: String) -> Node3D:
	var open := {}
	var n := stage(stage_name, open)
	close(open)
	return n

## A structure's moving part, by its pivot's name in the model.
static func pivot(node: Node3D, stage_name: String, part: String) -> Node3D:
	return node.find_child("door_%s_%s" % [stage_name, part], true, false) as Node3D
