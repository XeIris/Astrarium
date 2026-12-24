class_name BodyColour
extends RefCounted

# What a planet's V magnitude becomes in another band: sunlight's photon spectrum times the
# planet's albedo there. Solar irradiance at 1 AU, W/m²/nm, is ASTM E490's rounded; the albedo
# ratios to V are estimates from published spectra (Karkoschka 1994, 1998 for the giants).

const SUN := [[255.0, 0.13], [300.0, 0.50], [336.0, 0.97], [380.0, 1.15], [410.0, 1.70], [439.0, 1.75], [500.0, 1.93], [555.0, 1.87],
	[606.0, 1.72], [675.0, 1.50], [814.0, 1.11], [893.0, 0.92], [953.0, 0.80], [1100.0, 0.60]]
const RATIO := {
	"Jupiter": [[255.0, 0.46], [336.0, 0.55], [410.0, 0.76], [439.0, 0.83], [555.0, 1.0], [675.0, 1.0], [814.0, 0.78], [953.0, 0.68]],
	"Saturn": [[255.0, 0.40], [336.0, 0.42], [410.0, 0.55], [439.0, 0.65], [555.0, 1.0], [675.0, 1.15], [814.0, 1.0], [953.0, 0.95]],
	"Mars": [[255.0, 0.22], [336.0, 0.25], [410.0, 0.32], [439.0, 0.42], [555.0, 1.0], [675.0, 1.9], [814.0, 2.0], [953.0, 1.95]],
	"Venus": [[255.0, 0.5], [336.0, 0.58], [410.0, 0.78], [555.0, 1.0], [953.0, 1.0]],
	"Uranus": [[255.0, 0.95], [336.0, 1.05], [439.0, 1.1], [555.0, 1.0], [675.0, 0.6], [814.0, 0.2], [953.0, 0.1]],
	"Neptune": [[255.0, 0.95], [336.0, 1.1], [439.0, 1.2], [555.0, 1.0], [675.0, 0.45], [814.0, 0.15], [953.0, 0.08]],
	"Moon": [[255.0, 0.5], [336.0, 0.65], [439.0, 0.83], [555.0, 1.0], [675.0, 1.17], [953.0, 1.4]],
	"Mercury": [[255.0, 0.5], [336.0, 0.65], [439.0, 0.83], [555.0, 1.0], [675.0, 1.17], [953.0, 1.4]],
}
## B − V of each planet as a whole (Mallama et al. 2017).
const BV := {"Mercury": 0.97, "Venus": 0.81, "Mars": 1.43, "Jupiter": 0.87, "Saturn": 1.04, "Uranus": 0.56, "Neptune": 0.41}
## In the 890 nm methane band against V: Karkoschka's giants, nearly black there.
const METHANE := {"Jupiter": 0.12, "Saturn": 0.27, "Uranus": 0.02, "Neptune": 0.03}

static func _at(tab: Array, nm: float) -> float:
	if nm <= tab[0][0]: return tab[0][1]
	for i in range(1, tab.size()):
		if nm <= tab[i][0]: return lerpf(tab[i - 1][1], tab[i][1], (nm - tab[i - 1][0]) / (tab[i][0] - tab[i - 1][0]))
	return tab[tab.size() - 1][1]

## Magnitudes to add to a body's V for `row`'s band: 0 for an instrument with no filters.
static func offset(body_name: String, row: Dictionary) -> float:
	if not row.has("filter") or row.get("band_name", "") == "V": return 0.0
	var nm: float = float(row.lambda) * 1e9
	var sun: float = _at(SUN, nm) * nm / float(row.get("photons", Telescopes.V_PHOTONS))
	var sun_v: float = _at(SUN, 550.0) * 550.0 / Telescopes.V_PHOTONS
	var ratio: float = METHANE.get(body_name, 1.0) if row.get("methane", false) else _at(RATIO.get(body_name, [[555.0, 1.0]]), nm)
	return -2.5 * U.log10(sun / sun_v * ratio)
