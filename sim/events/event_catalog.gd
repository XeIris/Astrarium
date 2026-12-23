class_name EventCatalog
extends RefCounted

# The historical events that can be observed, with what the archive says of each. The run
# itself is the script at `run` (an EventRun). `epoch` is the UTC day and `epoch_s` the
# seconds into it that the clock counts from; `zero` says what that instant is.
# Numbers and their sources: docs/events.md and the page named by `doc`.

const ORDER := ["eclipse1919", "sn1987a", "sl9", "gw150914", "m87", "gw170817"]

const EVENTS := {
	"eclipse1919": {
		"title": "The eclipse that weighed light", "year": "1919", "date": "29 May 1919", "where": "Sobral, Brazil, and the island of Príncipe",
		"epoch": [1919, 5, 29], "epoch_s": 43097.0, "zero": " from totality at Sobral",
		"run": "res://sim/events/eclipse1919/eclipse1919_run.gd", "doc": "docs/physics/eclipse1919.md",
		"kind": "Total solar eclipse", "with": "Three cameras at two camps, and a microscope",
		"blurb": "Einstein said the Sun bends starlight by 1.75 arcseconds at its edge; Newton's law would give half. For five minutes the Moon hides the Sun in front of the Hyades. Photograph the stars beside it through the cloud, measure them against plates of the bare sky, and decide.",
	},
	"sn1987a": {
		"title": "Supernova 1987A", "year": "1987", "date": "23 February 1987", "where": "Large Magellanic Cloud · 168,000 light years",
		"epoch": [1987, 2, 23], "epoch_s": 27341.374, "zero": " from the first IMB neutrino",
		"run": "res://sim/events/sn1987a/sn1987a_run.gd", "doc": "docs/physics/sn1987a.md",
		"kind": "Core-collapse supernova", "with": "Kamiokande-II, IMB, a 10-inch astrograph at Las Campanas",
		"blurb": "Three hours before anyone could see it, a star's core collapsed and its neutrinos went through two underground water tanks. Find the burst in the noise, catch the star on a photographic plate, then follow its light until cobalt gives itself away.",
	},
	"sl9": {
		"title": "Shoemaker–Levy 9", "year": "1994", "date": "16–22 July 1994", "where": "Jupiter · 5.2 AU",
		"epoch": [1994, 7, 16], "epoch_s": 72640.0, "zero": " from fragment A",
		"run": "res://sim/events/sl9/sl9_run.gd", "doc": "docs/physics/sl9.md",
		"kind": "Comet impact", "with": "Hubble's WFPC2, the Galileo spacecraft",
		"blurb": "Twenty-one pieces of a broken comet fell on Jupiter in a week, all just behind the limb from Earth. Plan Hubble's orbits round the predicted times, catch a plume over the edge, and time the ring that runs out from the largest scar.",
	},
	"gw150914": {
		"title": "GW150914", "year": "2015", "date": "14 September 2015", "where": "1.3 billion light years",
		"epoch": [2015, 9, 14], "epoch_s": 35445.408, "zero": " from the merger's arrival",
		"run": "res://sim/events/gw/gw150914_run.gd", "doc": "docs/physics/gravitational-waves.md",
		"kind": "Binary black-hole merger", "with": "LIGO Hanford, LIGO Livingston",
		"blurb": "The first gravitational wave anyone detected lasted a fifth of a second and moved a mirror by a thousandth of a proton's width. Whiten the noise, find the same chirp at both sites 7 ms apart, and weigh two black holes with it.",
	},
	"m87": {
		"title": "The first image of a black hole", "year": "2017", "date": "5–11 April 2017", "where": "Messier 87 · 55 million light years",
		"epoch": [2017, 4, 5], "epoch_s": 0.0, "zero": " from the campaign's start",
		"run": "res://sim/events/vlbi/m87_run.gd", "doc": "docs/physics/vlbi.md",
		"kind": "Black-hole shadow", "with": "Eight stations of the Event Horizon Telescope",
		"blurb": "No single dish can see a ring 42 millionths of an arcsecond across. Choose the nights with dry air at every site, let the Earth's turn sweep the baselines through the image's Fourier plane, and rebuild the picture from what they caught.",
	},
	"gw170817": {
		"title": "GW170817", "year": "2017", "date": "17 August 2017", "where": "A galaxy 130 million light years away",
		"epoch": [2017, 8, 17], "epoch_s": 45664.43, "zero": " from the merger's arrival",
		"run": "res://sim/events/kilonova/gw170817_run.gd", "doc": "docs/physics/kilonova.md",
		"kind": "Neutron-star merger", "with": "LIGO, Virgo, Fermi, the Swope 1 m at Las Campanas",
		"blurb": "Two neutron stars collided, and 1.7 seconds later Fermi saw a gamma-ray flash. Cut the glitch out of Livingston, narrow the sky with three detectors, and choose which galaxies to photograph before the field sets.",
	},
}

static func available(id: String) -> bool:
	return EVENTS.has(id) and ResourceLoader.exists(EVENTS[id].run)

static func make(id: String) -> EventRun:
	return (load(EVENTS[id].run) as GDScript).new() if available(id) else null
