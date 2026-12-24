class_name ObservatorySites
extends RefCounted

# Observing sites: geodetic latitude and east longitude (degrees, WGS-84) and height (m).
# Jodrell Bank: the Lovell Telescope, JBO "Lovell Telescope facts and figures"
#   (jb.man.ac.uk/aboutus/lovell/facts.html); the page gives no height, so 78 m is the
#   ground in Copernicus GLO-30 there.
# Mauna Kea: Keck, Wikidata Q210997 (Keck's own telescope page was unreachable).
# Paranal: VLT UT1 and the platform's 2635.43 m, ESO Paranal astroclimate site page
#   (eso.org/sci/facilities/paranal/astroclimate/site.html).
# The radio sites: Event Horizon Telescope Collaboration 2019, ApJL 875, L2, table 2, with heights
#   taken from the ellipsoid to sea level. LIGO and Virgo: the vertices in the detectors' own
#   geometry (gwosc.org/static/param/position.txt; LIGO T970117 for the heights).
# Las Campanas: the Swope, its place read from OpenStreetMap. Which heights are published and
#   which are estimates: docs/physics/observatory.md#the-sites.

const SITES := {
	"jodrell": {"name": "Jodrell Bank", "where": "Cheshire, UK", "lat": 53.0 + 14.0 / 60.0 + 10.50 / 3600.0,
		"lon": -(2.0 + 18.0 / 60.0 + 25.74 / 3600.0), "h": 78.0},
	"maunakea": {"name": "Mauna Kea", "where": "Hawaiʻi, USA", "lat": 19.0 + 49.0 / 60.0 + 35.0 / 3600.0,
		"lon": -(155.0 + 28.0 / 60.0 + 28.0 / 3600.0), "h": 4145.0},
	"paranal": {"name": "Cerro Paranal", "where": "Atacama, Chile", "lat": -(24.0 + 37.0 / 60.0 + 39.44 / 3600.0),
		"lon": -(70.0 + 24.0 / 60.0 + 18.27 / 3600.0), "h": 2635.43},
	"lascampanas": {"name": "Las Campanas", "where": "Atacama, Chile", "lat": -29.0120, "lon": -70.7002, "h": 2282.0},
	"chajnantor": {"name": "Llano de Chajnantor", "where": "Atacama, Chile", "lat": -23.029194, "lon": -67.754750, "h": 5030.0},
	"picoveleta": {"name": "Pico Veleta", "where": "Sierra Nevada, Spain", "lat": 37.066139, "lon": -3.392611, "h": 2850.0},
	"sierranegra": {"name": "Sierra Negra", "where": "Puebla, Mexico", "lat": 18.985778, "lon": -97.314778, "h": 4580.0},
	"mtgraham": {"name": "Mount Graham", "where": "Arizona, USA", "lat": 32.701611, "lon": -109.891250, "h": 3185.0},
	"southpole": {"name": "South Pole", "where": "Antarctica", "lat": -89.989694, "lon": -45.250083, "h": 2835.0},
	"hanford": {"name": "Hanford", "where": "Washington, USA", "lat": 46.4551468, "lon": -119.4076571, "h": 162.7},
	"livingston": {"name": "Livingston", "where": "Louisiana, USA", "lat": 30.5628943, "lon": -90.7742404, "h": 19.4},
	"cascina": {"name": "Cascina", "where": "Tuscany, Italy", "lat": 43.6314145, "lon": 10.5044966, "h": 5.0},
	# The camps of the 1919 eclipse: Dyson, Eddington & Davidson 1920, with Sobral's longitude from its errata.
	"sobral": {"name": "Sobral", "where": "Ceará, Brazil", "lat": -(3.0 + 41.0 / 60.0 + 33.0 / 3600.0), "lon": -15.0 * (2.0 + 41.0 / 60.0 + 25.0 / 3600.0), "h": 70.0},
	"principe": {"name": "Roça Sundy", "where": "Príncipe, Gulf of Guinea", "lat": 1.0 + 40.0 / 60.0, "lon": 15.0 * (29.0 / 60.0 + 32.0 / 3600.0), "h": 152.0},
	# In space (SpaceVantage): the place under them comes from the orbit, each frame.
	"hubble": {"name": "Hubble", "where": "low Earth orbit", "lat": 0.0, "lon": 0.0, "h": 594500.0, "space": true},
	"fermi": {"name": "Fermi", "where": "low Earth orbit", "lat": 0.0, "lon": 0.0, "h": 540000.0, "space": true},
	"galileo": {"name": "Galileo", "where": "on the way to Jupiter", "lat": 0.0, "lon": 0.0, "h": 0.0, "space": true},
}
const ORDER := ["jodrell", "maunakea", "paranal", "lascampanas", "chajnantor", "picoveleta", "sierranegra", "mtgraham", "southpole",
	"hanford", "livingston", "cascina", "sobral", "principe", "hubble", "fermi", "galileo"]

## "53.236° N, 2.307° W, 78 m".
static func describe(lat: float, lon: float, h: float) -> String:
	return "%.3f° %s, %.3f° %s, %d m" % [absf(lat), "N" if lat >= 0.0 else "S", absf(lon), "E" if lon >= 0.0 else "W", int(roundf(h))]
