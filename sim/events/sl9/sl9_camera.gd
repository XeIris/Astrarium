class_name Sl9Camera
extends RefCounted

# Hubble's exposures of one impact site: the request the Imager develops, and the geometry the
# observer knows about it. The telescope points a pixel or two off where it was asked, so the
# header's centre is not quite the truth and a measurement starts by finding the planet's edge.

const W := 256
## One axis' pointing error, arcseconds: guide-star positions on the sky, an estimate.
const POINTING := 0.07

## The nominal geometry of a frame of `key`'s site taken mid-exposure at `t`: {geom, row, dir,
## au, centre}. The frame is centred on the site, or on the limb beside it while it is hidden.
static func aim(t: float, key: String, chip: String, w := W) -> Dictionary:
	var row: Dictionary = Telescopes.INSTRUMENTS[chip]
	var a := JupiterGeom.at(Sl9Data.tdb_of_clock(t))
	var d := (a.o as DVec3).scaled(-1.0)
	var axes := Imager.sky_axes(d)
	var km: float = float(a.au) * JupiterGeom.AU_KM
	var pix: float = float(row.pixel) * Imager.AS
	var g := JupiterGeom.make(a.ax, a.o, a.s, axes[0], axes[1], Sl9Data.RE / km / pix, w * 0.5, w * 0.5)
	var f := Sl9Data.frag(key)
	var s := JupiterGeom.point(deg_to_rad(float(f.lat)), Sl9Scars.longitude(f, t))
	var x := s.dot(g.e)
	var y := s.dot(g.n)
	g.cx += x * g.r_px
	g.cy += y * g.r_px
	return {"geom": g, "row": row, "dir": d, "au": a.au, "sun_au": a.sun_au, "axes": axes, "off": Vector2(x, y) * g.r_px * pix, "o": a.o, "s": a.s, "pix": pix, "km": km}

## The Imager's request for an exposure starting at `t`.
static func request(t: float, key: String, chip: String, filt: String, texp: float, frame_seed: int, radiation := 1.0, w := W) -> Dictionary:
	var a := aim(t + texp * 0.5, key, chip, w)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([frame_seed, "point"])
	var off: Vector2 = a.off
	var ex := off.x + rng.randfn(0.0, POINTING) * Imager.AS
	var ey := off.y + rng.randfn(0.0, POINTING) * Imager.AS
	var centre := (a.dir as DVec3).add((a.axes[0] as DVec3).scaled(ex)).add((a.axes[1] as DVec3).scaled(ey)).normalized()
	var v: float = -9.395 + 5.0 * U.log10(float(a.au) * float(a.sun_au))
	var tdb := Sl9Data.tdb_of_clock(t)
	return {"row": Telescopes.with_filter(a.row, filt), "centre": centre, "x": 1.0, "k_v": 0.0, "sky_v": 22.5, "seeing": 0.0, "exposure": texp,
		"w": w, "seed": frame_seed, "year": 1994.5, "tdb": tdb, "jd": Sl9Data.epoch_jd() + t / 86400.0, "radiation": radiation,
		"bodies": [{"name": "Jupiter", "dir": a.dir, "radius": 69911.0 / a.km, "o": a.o, "to_sun": a.s, "v": v}],
		"target_v": NAN, "extended": true, "stars": [], "target_name": "Site " + key, "stamp": ""}

## Expose and develop: {e, w, t (mid-exposure), key, chip, filter, texp, saturated, geom, ...}.
static func take(t: float, key: String, chip: String, filt: String, texp: float, frame_seed: int, radiation := 1.0) -> Dictionary:
	var out := Imager.expose(request(t, key, chip, filt, texp, frame_seed, radiation))
	out.t = t + texp * 0.5
	out.key = key
	out.chip = chip
	out.filter = filt
	out.geom = aim(out.t, key, chip).geom
	return out
