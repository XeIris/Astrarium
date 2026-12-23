class_name SkyPlaces
extends RefCounted

# Names the target box knows beside the planets, stars and radio sources: J2000 RA and Dec in
# degrees (NED, SIMBAD) and what stands there. `kind` "galaxy" is drawn by DeepSky.

const PLACES := {
	"M87": {"ra": 187.70593, "dec": 12.39112, "kind": "galaxy", "note": "Giant elliptical in Virgo, 16.8 Mpc. Drawn smooth, without its jet."},
	"Sgr A*": {"ra": 266.41684, "dec": -29.00781, "kind": "radio", "note": "The Milky Way's own black hole."},
	"SN 1987A": {"ra": 83.86675, "dec": -69.26974, "kind": "sky", "note": "In the Large Magellanic Cloud."},
	"NGC 4993": {"ra": 197.44875, "dec": -23.38389, "kind": "galaxy", "note": "Host of GW170817, 40 Mpc. Drawn smooth, without its shells and dust."},
	"3C 279": {"ra": 194.04653, "dec": -5.78931, "kind": "radio", "note": "Quasar in Virgo, z = 0.538."},
	"3C 273": {"ra": 187.27792, "dec": 2.05239, "kind": "radio", "note": "Quasar in Virgo, z = 0.158."},
	"OJ 287": {"ra": 133.70365, "dec": 20.10851, "kind": "radio", "note": "Blazar in Cancer, z = 0.306."},
	"Cen A": {"ra": 201.36506, "dec": -43.01911, "kind": "radio", "note": "The nearest radio galaxy, 3.8 Mpc."},
	"J1924-2914": {"ra": 291.21273, "dec": -29.24170, "kind": "radio", "note": "Quasar in Sagittarius, z = 0.353."},
	"NRAO 530": {"ra": 263.26127, "dec": -13.08043, "kind": "radio", "note": "Quasar in Ophiuchus, z = 0.902."},
	"NGC 1052": {"ra": 40.27000, "dec": -8.25576, "kind": "radio", "note": "Radio galaxy in Cetus, 19 Mpc."},
	"Orion KL": {"ra": 83.8104, "dec": -5.3751, "kind": "radio", "note": "Warm dust round young stars in Orion, 410 pc."},
}

## {name, dir, kind, note} for text naming a place, ignoring case, or {}.
static func find(text: String) -> Dictionary:
	for n: String in PLACES:
		if n.to_lower() == text.strip_edges().to_lower():
			var p: Dictionary = PLACES[n]
			return {"name": n, "kind": p.kind, "note": p.note, "dir": EarthFrame.radec_vec(deg_to_rad(float(p.ra)), deg_to_rad(float(p.dec)))}
	var g := DeepSky.find(text)
	if not g.is_empty(): return {"name": g.name, "kind": "galaxy", "note": "B %.1f, half its light inside %.0f″. Drawn smooth, without arms or dust%s." % [g.b, g.re, "; its size and shape are guessed from its brightness" if g.stand_in else ""], "dir": g.dir}
	return {}
