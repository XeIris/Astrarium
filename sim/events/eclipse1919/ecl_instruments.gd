extends RefCounted

# The eclipse cameras of 1919 for the Observatory's desk: a photographic plate (EclPlate) of any part of the
# night sky, on any date. docs/physics/eclipse1919.md#the-plates.

const PATH := "res://sim/events/eclipse1919/ecl_instruments.gd"
const INSTRUMENTS := {
	"ecl_four": {
		"kind": "plate", "site": "sobral", "part": 1, "name": "4-inch lens", "telescope": "4-inch lens", "backend": PATH, "camera": "four",
		"d": 0.1016, "eps": 0.0, "pixel": 3.0, "fov": 7238.0, "min_alt": 12.0, "az_rate": 1.0, "el_rate": 1.0,
		"note": "19 feet of focal length on slow blue-sensitive glass, 2.0° × 2.5°, shown as negatives. Give it minutes: in 1919 it reached sixth magnitude in 28 s.",
	},
	"ecl_sobral": {
		"kind": "plate", "site": "sobral", "part": 0, "name": "13-inch astrographic", "telescope": "13-inch lens", "backend": PATH, "camera": "sobral",
		"d": 0.2032, "eps": 0.0, "pixel": 5.0, "fov": 9620.0, "min_alt": 12.0, "az_rate": 1.0, "el_rate": 1.0,
		"note": "Greenwich's lens for the photographic map of the sky, stopped to 8 inches, on slow blue-sensitive glass, 2.7° across, shown as negatives.",
	},
	"ecl_principe": {
		"kind": "plate", "site": "principe", "part": 0, "name": "13-inch astrographic", "telescope": "13-inch lens", "backend": PATH, "camera": "principe",
		"d": 0.2032, "eps": 0.0, "pixel": 5.0, "fov": 9620.0, "min_alt": 12.0, "az_rate": 1.0, "el_rate": 1.0,
		"note": "Oxford's lens for the photographic map of the sky, stopped to 8 inches, on slow blue-sensitive glass, 2.7° across, shown as negatives.",
	},
}
const ORDER := ["ecl_four", "ecl_sobral", "ecl_principe"]
const PX := 256

static func request(desk: ObservatoryInstruments, _status: Dictionary, seed: int) -> Variant:
	var row: Dictionary = desk.row()
	var c: DVec3 = desk.target_dir()
	var list := []
	for b: Dictionary in desk._bodies(c, {"kind": "plate", "pixel": 40.0 / desk.binning()}):
		if b.name == "Moon" and EclPlate.reaches(row.camera, c, b.dir, b.radius): return "The Moon is on the plate and would blacken all of it."
		if BodyColour.BV.has(b.name) and b.has("v"): list.append([b.dir, float(b.v) + float(BodyColour.BV[b.name]), b.name])
	SkyField.prepare()
	Transients.prepare()
	AstroPlate.grain()
	var site: Dictionary = ObservatorySites.SITES[row.site]
	return {"dir": c, "target": String(desk.target.name), "jd": desk.obs.civil(), "exposure": desk.exposure, "seed": seed, "camera": row.camera, "name": row.name,
		"px": float(row.pixel) * desk.binning(), "list": list, "site": site, "air": SkyConditions.SITES[row.site], "stamp": "%s UTC" % TimeScales.stamp(desk.obs.civil())}

static func expose(r: Dictionary) -> Dictionary:
	var c: DVec3 = r.dir
	var mid: float = r.jd + float(r.exposure) * 0.5 / 86400.0
	var sky := AstroPlate.sky_at(mid, c, r.site, r.air)
	var stars: Array = r.list
	for s: Array in SkyField.catalogue(c, deg_to_rad(2.3), 2000.0 + (mid - 2451545.0) / 365.25): stars.append([s[0], float(s[1]) + float(s[2]), ""])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([c.x, c.y])
	for s: Array in SkyField.faint(c, deg_to_rad(2.3), 14.0, 8000): stars.append([s[0], float(s[1]) + clampf(rng.randfn(0.7, 0.3), -0.1, 1.6), ""])
	for t: Dictionary in Transients.at(mid, {"filter": "B", "lambda": 440e-9}): stars.append([t.dir, float(t.m), t.name])
	var p := EclPlate.of_field(r.camera, c, stars, mid, r.exposure, float(sky.trans), pow(10.0, -0.4 * (float(sky.sky_b) + EclPlate.K_B * float(sky.x))), r.seed)
	var limit := p.limit()
	return {"image": p.view(Vector2.ZERO, r.px, PX, PX, p.sky_density()), "field": float(r.px) * PX, "kind": "plate", "instrument": r.name, "target": r.target, "exposure": r.exposure,
		"stamp": r.stamp, "limit": limit, "seen": p.stars.filter(func(s): return s.seen and s.name != "").map(func(s): return s.name),
		"text": "%s · %s\n%s · %s\nBlue-sensitive glass of 1919 · %.0f″ to a dot\n%s" % [r.name, r.target, ObservatoryInstruments._time_text(r.exposure), r.stamp, r.px,
			"Faintest star about B %.1f · fog and sky %.1f density" % [limit, p.sky_density()] if limit > -3.0 else "Too short: nothing but fog on the glass"]}
