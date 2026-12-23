extends RefCounted

# The Las Campanas astrograph for the Observatory's desk: a photographic plate (AstroPlate) of
# any part of the sky on any night, SN 1987A or not. docs/physics/sn1987a.md#the-plate.

const INSTRUMENTS := {
	"lco_plate": {
		"kind": "plate", "site": "lascampanas", "part": 3, "name": "10-inch astrograph", "telescope": "Astrograph",
		"backend": "res://sim/events/sn1987a/sn_instruments.gd",
		"d": 0.254, "eps": 0.0, "pixel": 10.0, "fov": 36600.0,
		"min_alt": 12.0, "az_rate": 1.0, "el_rate": 1.0,
		"note": "Photographs on glass in blue light, 12.7° × 10.2°, shown as negatives. Give it minutes to an hour: SN 1987A was found on one of its plates.",
	},
}
const ORDER := ["lco_plate"]
const PX := 256
## B − V of the planets, to put their V on a blue plate (Mallama et al. 2017).
const PLANET_BV := {"Mercury": 0.97, "Venus": 0.81, "Mars": 1.43, "Jupiter": 0.87, "Saturn": 1.04, "Uranus": 0.56, "Neptune": 0.41}

static func request(desk: ObservatoryInstruments, _status: Dictionary, seed: int) -> Variant:
	var c: DVec3 = desk.target_dir()
	var bodies := []
	for b: Dictionary in desk._bodies(c, {"kind": "plate", "pixel": 160.0 / desk.binning()}):
		if b.name == "Moon": return "The Moon is on the plate and would blacken all of it."
		if PLANET_BV.has(b.name) and b.has("v"): bodies.append({"name": b.name, "dir": b.dir, "b": float(b.v) + float(PLANET_BV[b.name])})
	AstroPlate.prepare()
	return {"dir": c, "target": String(desk.target.name), "jd": desk.obs.civil(), "exposure": desk.exposure, "seed": seed,
		"px": float(desk.row().pixel) * desk.binning(), "bodies": bodies, "stamp": "%s UTC" % TimeScales.stamp(desk.obs.civil()), "name": desk.row().name}

static func expose(r: Dictionary) -> Dictionary:
	var c: DVec3 = r.dir
	var ra := fposmod(rad_to_deg(atan2(c.y, c.x)), 360.0)
	var plate := AstroPlate.at({"name": r.target, "ra": ra, "dec": rad_to_deg(asin(clampf(c.z, -1.0, 1.0)))}, r.seed)
	plate.expose(r.jd, r.exposure)
	for b: Dictionary in r.bodies:
		var p := plate.project(b.dir)
		if AstroPlate.on_plate(p): plate.extra[b.name] = [p.x, p.y, plate.light * pow(10.0, -0.4 * float(b.b))]
	var image := plate.view(Vector2.ZERO, r.px, PX, PX)
	var limit := plate.limit()
	return {"image": image, "field": float(r.px) * PX, "kind": "plate", "instrument": r.name, "target": r.target, "exposure": r.exposure, "stamp": r.stamp,
		"limit": limit, "seen": plate.extra.keys(),
		"text": "%s · %s\n%s · %s\nKodak 103a-O, blue light · %.0f″ to a dot\n%s" % [r.name, r.target, ObservatoryInstruments._time_text(r.exposure), r.stamp, r.px,
			"Faintest star about B %.1f · fog and sky %.1f density" % [limit, plate.sky_density()] if limit > 0.0 else "Too short: nothing but fog on the glass"]}
