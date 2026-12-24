class_name Appearance
extends RefCounted

# How the explorer looks, as plain data: which parts, which colours, how much of each
# face shape. A save keeps this dictionary, so an id here never changes its meaning.
# A new part or colour is a new id, and VERSION goes up when the shape of the
# dictionary does.

const VERSION := 1
const PARTS := {
	"head": ["terrace"],
	"hair": ["bob"],
	"outfit": ["flight","base","pressure"],
	"helmet": ["off","on"],
}
const COLORS := {"hair": "ink", "iris": "amber", "trim": "ember"}
## Resting weights of the sculpted face shapes.
const SHAPES := {"Smile": 0., "Focus": 0.}
# id: [label, swatch, what the paint is multiplied by]
const PALETTE := {
	"hair": {
		"ink": ["Ink","2b2634",Vector3(1.,1.,1.)],
		"umber": ["Umber","573a2c",Vector3(2.30,1.58,.94)],
		"rosewood": ["Rosewood","6b2a35",Vector3(2.62,1.03,1.10)],
		"slate": ["Slate","4a5a78",Vector3(1.62,2.12,2.18)],
		"ash": ["Ash","93858a",Vector3(3.55,3.75,2.95)]},
	"iris": {
		"amber": ["Amber","cf7a1e",Vector3(1.,1.,1.)],
		"sea": ["Sea","2f8f86",Vector3(.32,1.28,2.35)],
		"dusk": ["Dusk","6d62b8",Vector3(.62,.86,3.3)],
		"moss": ["Moss","7c8a2c",Vector3(.66,1.32,1.05)]},
	# The suits' orange. These replace the paint instead of multiplying it.
	"trim": {
		"ember": ["Ember","d1702f",Vector3(1.,1.,1.)],
		"signal": ["Signal","b8323a",Vector3(.79,.33,1.18)],
		"glacier": ["Glacier","3f8fb0",Vector3(.25,1.05,3.1)],
		"laurel": ["Laurel","6d8f4a",Vector3(.44,1.1,1.42)]},
}
const OUTFITS := {"flight": "Flight suit", "base": "Base uniform", "pressure": "Pressure suit"}

static func standard() -> Dictionary:
	return {"version": VERSION,
		"parts": {"head": "terrace", "hair": "bob", "outfit": "flight", "helmet": "off"},
		"palette": COLORS.duplicate(),
		"shapes": SHAPES.duplicate()}

## "" or why `look` cannot be worn. Everything is checked before anything is applied.
static func error(look: Variant) -> String:
	if not look is Dictionary: return "the look is missing"
	for key in look:
		if key not in ["version","parts","palette","shapes"]: return "the look has an unknown field \"%s\"" % str(key)
	if not look.get("version") is int: return "the look has no version"
	if look.version!=VERSION: return "the look is version %d, and this game reads %d" % [look.version,VERSION]
	var bad := _chosen(look.get("parts"),"parts",PARTS)
	if bad=="": bad = _chosen(look.get("palette"),"palette",PALETTE)
	if bad!="": return bad
	if not look.get("shapes") is Dictionary: return "the look has no shapes"
	for key in look.shapes:
		if not SHAPES.has(key): return "there is no face shape \"%s\"" % str(key)
	for key in SHAPES:
		var w: Variant = look.shapes.get(key)
		if not (w is float or w is int) or not is_finite(float(w)) or w<0. or w>1.: return "the face shape %s is not a weight from 0 to 1" % key
	return ""

static func _chosen(got: Variant, what: String, options: Dictionary) -> String:
	if not got is Dictionary: return "the look has no %s" % what
	for key in got:
		if not options.has(key): return "the look has an unknown part \"%s\"" % str(key)
	for key in options:
		if not got.has(key): return "the look has no %s" % key
		if not got[key] is String or not options[key].has(got[key]): return "there is no %s \"%s\"" % [key,str(got[key])]
	return ""

static func shade(look: Dictionary, what: String) -> Vector3:
	return PALETTE[what][look.palette[what]][2]
