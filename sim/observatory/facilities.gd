class_name Facilities
extends RefCounted

# The observatories as places: what stands where, how the ground is levelled under it
# and how the camera sees it. Models: model_sources/blender/observatories.py, with
# SiteFallback's blocks to the same datums. Coordinates are metres east and north of
# the site's datum (ObservatorySites), from each observatory's published positions;
# docs/physics/observatory.md lists the sources and which sizes are estimates.

## Where 1″ of latitude and longitude come to at the site, m (WGS-84, rounded).
const ARCSEC := {"jodrell": [30.9, 18.6], "maunakea": [30.7, 29.1], "paranal": [30.72, 28.17]}

# parts: {stage, e, n, y (null = on the levelled ground), yaw (rad, about up), pose}.
#   A part with "at": [[e, n]…] stands at each; "run": [first, step, count, scale] repeats it along its own
#   +z, each stretched by scale. Parts that share a "follow" name point together. "from" (decimal year): not there before.
# cover: roads and cleared pads ("tracks"), trees ("wood"), the snow line by month ("snow") and stones [count, largest m].
# flats: [e, n, half-width east, half-width north, yaw, height (null = the DEM there), blend].
#   An eighth value, true, makes a straight-edged strip in the datum's tangent plane, not the Earth's curve.
const DATA := {
	"jodrell": {
		"telescope": "Lovell Telescope", "kind": "76.2 m radio dish",
		"blurb": "The third-largest steerable dish in the world, built with gun-turret gears from two battleships. It tracked Sputnik's carrier rocket in 1957.",
		"facts": [["Bowl", "76.2 m, 1500 t"], ["Height", "89.0 m"], ["Focal length", "22.9 m"], ["Band", "radio, to about 5 cm"], ["Also here", "Mark II, 38 × 25 m"]],
		"patch_y": 60.0,
		"ground": "cheshire",
		"flats": [[0.0, 0.0, 74.0, 74.0, 0.0, 77.0, 45.0], [269.0, -329.0, 24.0, 24.0, 0.0, null, 25.0]],
		"parts": [
			{"stage": "lovell", "e": 0.0, "n": 0.0, "pose": {"az": 200.0, "el": 62.0}},
			# The 425 m baseline, on the bearing of the published coordinates.
			{"stage": "mark2", "e": 269.0, "n": -329.0, "pose": {"az": 200.0, "el": 62.0}},
		],
		"orbit": {"e": 0.0, "n": 0.0, "radius": 185.0, "height": 34.0, "look": 42.0, "secs": 40.0},
		"view": {"e": -125.0, "n": -105.0, "eye": 1.7, "az": 40.0, "alt": 22.0},
	},
	"maunakea": {
		"telescope": "W. M. Keck Observatory", "kind": "twin 10 m optical and infrared",
		"blurb": "Two telescopes of 36 hexagonal mirror segments each, 85 m apart, above most of the atmosphere's water vapour. Subaru and NASA's IRTF stand on the same ridge, the JCMT and the Submillimeter Array below it.",
		"facts": [["Mirrors", "2 × 10 m, 36 segments"], ["Altitude", "4145 m"], ["Focal length", "17.5 m"], ["Band", "optical, infrared"], ["Baseline", "85 m"], ["Not drawn", "the ridge's other domes; the Caltech dish by the JCMT"]],
		"patch_y": 0.0,
		"ground": "cinder",
		"flats": [[-3.0, -15.0, 95.0, 42.0, 0.64, 4145.0, 36.0], [-175.0, -92.0, 30.0, 30.0, 0.0, null, 20.0], [262.0, -31.0, 30.0, 22.0, 0.0, null, 20.0], [-270.6, -393.6, 34.0, 32.0, 0.0, null, 26.0], [-287.0, -314.0, 22.0, 15.0, 0.0, null, 16.0]],
		"parts": [
			{"stage": "keck", "e": -28.8, "n": -48.8, "pose": {"dome": 150.0, "az": 150.0, "el": 62.0, "open": 1.0}},
			{"stage": "keck", "e": 22.2, "n": 18.9, "pose": {"dome": 210.0, "az": 210.0, "el": 70.0, "open": 1.0}},
			# Between the two, on the baseline.
			{"stage": "keck_hall", "e": -3.3, "n": -15.0, "yaw": 0.93},
			{"stage": "subaru", "e": -175.0, "n": -92.0},
			{"stage": "irtf", "e": 262.0, "n": -31.0},
			# Submillimetre Valley: the JCMT, and the SMA on eight of its 24 pads.
			{"stage": "jcmt", "e": -270.6, "n": -393.6, "pose": {"az": 200.0, "el": 55.0, "dome": 200.0}},
			{"stage": "sma", "follow": "sma", "pose": {"az": 200.0, "el": 55.0},
				"at": [[-347.0, -227.0], [-396.0, -239.0], [-352.0, -251.0], [-324.0, -246.0], [-387.0, -209.0], [-392.0, -265.0], [-382.0, -284.0], [-399.0, -148.0]]},
			{"stage": "sma_hangar", "e": -287.0, "n": -314.0},
		],
		"orbit": {"e": 0.0, "n": -15.0, "radius": 150.0, "height": 22.0, "look": 18.0, "secs": 40.0},
		"view": {"e": 70.0, "n": -105.0, "eye": 1.7, "az": 325.0, "alt": 22.0},
		# Submillimetre Valley is behind a rise from there (Observatory.stand).
		"places": {"sma": {"e": -413.0, "n": -121.0, "eye": 1.7, "az": 166.0, "alt": 9.0, "glow": 12.0},
			"jcmt": {"e": -325.0, "n": -340.0, "eye": 1.7, "az": 135.0, "alt": 12.0, "glow": 12.0}},
	},
	"paranal": {
		"telescope": "Very Large Telescope", "kind": "four 8.2 m, four 1.8 m optical and infrared",
		"blurb": "Four Unit Telescopes and four movable Auxiliary Telescopes on a platform cut from the top of Cerro Paranal, combined by tunnel as one interferometer. VISTA is on the next summit.",
		"facts": [["Mirrors", "4 × 8.2 m, 4 × 1.8 m"], ["Altitude", "2635 m"], ["Focal length", "14.4 m"], ["Band", "optical, infrared"], ["Longest baseline", "130 m (UTs)"]],
		"patch_y": 0.0,
		"ground": "atacama",
		"flats": [[65.0, 20.0, 125.0, 170.0, 0.0, 2635.43, 42.0], [758.0, 1318.0, 42.0, 42.0, 0.0, null, 30.0]],
		"parts": [
			# ESO's coordinates for UT1–UT4, VST and VISTA; ATs on four of its stations.
			{"stage": "vlt_platform", "e": 0.0, "n": 0.0},
			{"stage": "ut", "e": 0.0, "n": 0.0, "pose": {"dome": 300.0, "az": 300.0, "el": 62.0, "slide": 6.8}},
			{"stage": "ut", "e": 24.8, "n": 50.3, "pose": {"dome": 300.0, "az": 300.0, "el": 62.0, "slide": 6.8}},
			{"stage": "ut", "e": 54.9, "n": 86.0, "pose": {"dome": 300.0, "az": 300.0, "el": 62.0, "slide": 6.8}},
			{"stage": "ut", "e": 113.2, "n": 63.9, "pose": {"dome": 300.0, "az": 300.0, "el": 62.0, "slide": 6.8}},
			{"stage": "vst", "e": 112.6, "n": 142.8, "pose": {"dome": 40.0}},
			{"stage": "vista", "e": 758.0, "n": 1318.0, "pose": {"dome": 200.0}},
			# Stations D0, A0, G1 and J1.
			{"stage": "at", "e": 25.6, "n": -24.9},
			{"stage": "at", "e": -4.8, "n": -35.3},
			{"stage": "at", "e": 76.6, "n": -74.6},
			{"stage": "at", "e": 116.6, "n": -19.0},
		],
		"orbit": {"e": 60.0, "n": 25.0, "radius": 235.0, "height": 55.0, "look": 12.0, "secs": 40.0},
		"view": {"e": 72.0, "n": -22.0, "eye": 1.7, "az": 340.0, "alt": 20.0},
	},
	"lascampanas": {
		"telescope": "Las Campanas Observatory", "kind": "1 m, 2.5 m and twin 6.5 m optical and infrared",
		"blurb": "Carnegie's observatory in the southern Atacama. Supernova 1987A was found on a plate from the small astrograph here, and the first light of a neutron-star merger with the Swope in 2017.",
		"facts": [["Mirrors", "Swope 1 m, du Pont 2.5 m, Magellan 2 × 6.5 m"], ["Altitude", "2282 m at the Swope"], ["Band", "optical, infrared"], ["Magellan twins", "60 m apart, there from 2000 and 2002"], ["Not drawn", "the Toronto and Warsaw domes"], ["Ground", "reconstructed, not surveyed"]],
		"patch_y": 0.0,
		"ground": "campanas",
		"flats": [[0.0, 0.0, 24.0, 24.0, 0.0, 2282.0, 30.0], [-370.0, 510.0, 32.0, 28.0, 0.0, null, 30.0], [-118.0, 194.0, 22.0, 22.0, 0.0, null, 24.0], [759.0, -249.0, 66.0, 30.0, 0.7, 2400.0, 40.0]],
		"parts": [
			{"stage": "lco_swope", "e": 0.0, "n": 0.0, "pose": {"dome": 30.0, "az": 30.0, "el": 60.0, "open": 1.0}},
			{"stage": "lco_dupont", "e": -370.0, "n": 510.0, "pose": {"dome": 330.0, "az": 330.0, "el": 60.0, "open": 1.0}},
			# Baade is the south-eastern of the two on Cerro Manqui.
			{"stage": "lco_magellan", "e": 759.0, "n": -249.0, "yaw": -0.7, "from": 2000.7, "pose": {"open": 1.0}},
			{"stage": "lco_astrograph", "e": -118.0, "n": 194.0, "pose": {"az": 170.0, "el": 45.0, "open": 1.0}},
		],
		"cover": {"stones": [4200, 0.32], "close": {"stones": 0.42, "size": 0.34, "a": 0x7a6250, "b": 0xb7a088}, "tracks": {"half": 1300.0, "width": 5.0, "colour": 0xb8a287, "clear": [[-133, 231, 16, 0.8], [173, -117, 22, 0.7], [390, -218, 22, 0.7]], "lines": [
				[[-269, 358], [-216, 252], [-136, 93], [-37, -57], [23, -79], [85, -75], [142, -88], [306, -124], [372, -150], [403, -181], [438, -243], [473, -296]],
				[[-233, 305], [-180, 261], [-79, 137], [-21, 93], [36, 26], [85, -40], [142, -88]], [[-12, 66], [-17, 40], [-11, 18], [10, 0]], [[94, -79], [155, -110], [226, -181], [261, -215], [310, -229]],
				[[473, -296], [526, -349], [703, -349], [756, -300], [747, -252]]]}},
		"orbit": {"e": -40.0, "n": 70.0, "radius": 165.0, "height": 42.0, "look": 3.0, "secs": 48.0},
		# North of the Swope: the way the Magellanic Clouds stand when they are high.
		"view": {"e": 9.0, "n": 33.0, "eye": 1.7, "az": 204.0, "alt": 14.0},
		# By the north wall, so that the telescope stands before the southern sky and no wall hides it.
		"places": {"astrograph": {"e": -117.7, "n": 196.55, "eye": 1.7, "az": 172.0, "alt": 14.0, "glow": 11.0}},
	},
	"chajnantor": {
		"telescope": "ALMA and APEX", "kind": "66 antennas for millimetre and submillimetre waves",
		"blurb": "Up to 66 antennas on a plain 5000 m up, moved between pads by two transporters and joined as one telescope. APEX stands 2.6 km to the north.",
		"facts": [["Antennas", "54 × 12 m, 12 × 7 m; APEX 12 m"], ["Altitude", "about 5000 m"], ["Band", "0.3 to 10 mm"], ["Layout drawn", "April 2017, approximate"], ["Ground", "reconstructed, not surveyed"]],
		"patch_y": 0.0,
		"ground": "altiplano",
		"flats": [[0.0, 0.0, 170.0, 170.0, 0.0, 5030.0, 420.0], [-450.0, 2593.0, 40.0, 40.0, 0.0, 5062.0, 60.0], [99.0, 647.0, 46.0, 30.0, 0.0, null, 50.0], [-48.0, 669.0, 26.0, 20.0, 0.0, null, 30.0]],
		"parts": [
			# A compact layout, as in April 2017. One "follow" name: the array points as one.
			{"stage": "alma12a", "follow": "alma", "pose": {"az": 200.0, "el": 55.0},
				"at": [[-100.0, 68.0], [-97.0, -184.0], [-54.0, -28.0], [-40.0, -41.0], [-37.0, 0.0], [-18.0, -146.0], [-14.0, 102.0], [-7.0, -127.0], [-5.0, -98.0], [5.0, -37.0], [20.0, 91.0], [21.0, -94.0], [22.0, -71.0], [22.0, 9.0], [29.0, -125.0], [33.0, 33.0], [41.0, 17.0], [43.0, -39.0], [68.0, -110.0], [70.0, 240.0], [99.0, -222.0], [128.0, 118.0]]},
			{"stage": "alma12b", "follow": "alma", "pose": {"az": 200.0, "el": 55.0},
				"at": [[-65.0, -3.0], [-56.0, 24.0], [-38.0, -106.0], [-34.0, 33.0], [-32.0, 63.0], [-23.0, -47.0], [-18.0, 73.0], [-11.0, -22.0], [-5.0, 26.0], [19.0, 65.0], [26.0, -22.0], [35.0, -146.0], [39.0, 102.0], [49.0, 33.0], [50.0, 60.0], [52.0, -92.0], [58.0, -48.0], [71.0, -56.0], [77.0, -1.0], [78.0, -19.0], [148.0, -46.0]]},
			# The compact array: four 12 m antennas round twelve of 7 m.
			{"stage": "alma12c", "follow": "alma", "pose": {"az": 200.0, "el": 55.0}, "at": [[-47.0, 177.0], [23.0, 179.0], [-43.0, 117.0], [24.0, 124.0]]},
			{"stage": "alma7", "follow": "alma", "pose": {"az": 200.0, "el": 55.0},
				"at": [[-8.0, 172.0], [-25.0, 156.0], [-7.0, 153.0], [-18.0, 136.0], [1.0, 132.0], [10.0, 165.0], [11.0, 148.0], [-16.0, 163.0], [-4.0, 143.0], [-36.0, 144.0], [-31.0, 131.0], [-11.0, 121.0]]},
			{"stage": "apex", "e": -450.0, "n": 2593.0, "pose": {"az": 200.0, "el": 55.0}},
			{"stage": "alma_aos", "e": 99.0, "n": 647.0},
		],
		"cover": {"stones": [4200, 0.24], "contrast": 0.8, "close": {"stones": 0.5, "size": 0.26, "a": 0x7f6a57, "b": 0xc4b198}, "tracks": {"half": 2900.0, "width": 9.0, "colour": 0xcab79e, "clear": [[10, -10, 128, 0.35], [-10, 150, 62, 0.45], [99, 647, 60, 0.7], [-450, 2593, 44, 0.7]],
				"lines": [
				[[-34, 236], [-49, 217], [-82, 197], [-124, 169], [-207, 115], [-379, 0], [-635, -191], [-691, -227]], [[127, 227], [160, 160], [183, 141], [278, 58], [392, 24], [435, 26]],
				[[129, 222], [132, 194], [160, 160], [139, 97], [139, 69], [178, 4], [234, -61], [271, -112], [270, -136], [251, -165]],
				[[-244, 87], [-240, 27], [-226, -71], [-229, -117], [-258, -182], [-254, -205], [-203, -236], [-59, -294], [-5, -368], [81, -468]],
				[[-5, -368], [73, -312], [151, -257], [183, -249], [209, -270], [211, -317], [199, -350]], [[-258, -182], [-351, -326], [-426, -468]], [[1, -203], [53, -283], [73, -312]],
				[[5, -298], [53, -275], [99, -238], [99, -222]], [[-5, -368], [-86, -452]], [[-165, -7], [-168, -72]], [[-226, -72], [-120, -72]], [[-192, -145], [-203, -236]], [[-97, -184], [-175, -249]],
				[[-175, -249], [-207, -296], [-249, -298], [-283, -285]], [[-80, 136], [-124, 169]], [[-100, 68], [-124, 169]], [[-217, 115], [-212, 69], [-170, 46], [-100, 43]], [[-331, 114], [-184, 132]],
				[[-161, 212], [-82, 197]], [[-281, -45], [-240, 27]], [[-463, -98], [-379, 0]], [[144, -130], [234, -61], [251, -42]], [[148, -46], [139, -20], [178, 4]], [[199, 61], [230, 13], [278, 58]],
				[[189, 227], [230, 180], [206, 129]], [[318, 146], [392, 97], [399, 59], [392, 24]], [[-76, -359], [-7, -452]], [[-548, 208], [-602, 208], [-691, 111]],
				[[7, 290], [-7, 236], [-34, 199], [-49, 69], [-68, -61], [-49, -145], [-3, -168], [44, -145], [90, -89], [104, -24], [86, 78], [67, 180], [72, 240]], [[70, 240], [74, 290]],
				[[4, 297], [7, 400], [67, 474], [141, 576], [178, 613], [262, 846], [268, 985], [323, 1167]], [[141, 576], [253, 493], [513, 390], [532, 353], [500, 312]],
				[[-7, 771], [-119, 679], [-184, 567], [-193, 535]], [[262, 846], [374, 837], [376, 768]], [[141, 576], [253, 520]], [[4, 297], [-35, 223], [-67, 149]],
				[[323, 1167], [230, 1600], [-60, 2050], [-330, 2380], [-430, 2570]]]}},
		"orbit": {"e": 0.0, "n": 0.0, "radius": 260.0, "height": 55.0, "look": 4.0, "secs": 48.0},
		"view": {"e": -62.0, "n": -84.0, "eye": 1.7, "az": 36.0, "alt": 9.0},
	},
	"picoveleta": {
		"telescope": "IRAM 30 m Telescope", "kind": "30 m millimetre dish",
		"blurb": "One of the largest and most sensitive telescopes for millimetre waves, on the ski slopes below the summit of Veleta. Its surface is true to a fraction of the width of a hair.",
		"facts": [["Dish", "30 m, surface true to 55 µm"], ["Altitude", "2850 m"], ["Band", "0.8 to 4 mm"], ["Moving weight", "800 t"], ["Ground", "reconstructed, not surveyed"]],
		"patch_y": 0.0,
		"ground": "nevada",
		"flats": [[-14.0, 5.0, 50.0, 34.0, 0.36, 2850.0, 36.0]],
		"parts": [
			# The control building stands west-north-west of the dish.
			{"stage": "iram30", "e": 0.0, "n": 0.0, "yaw": 2.79, "pose": {"az": 200.0, "el": 55.0}},
		],
		"cover": {"stones": [2600, 0.8], "close": {"stones": 0.8, "size": 0.5, "a": 0x4c4842, "b": 0x8f8a80, "ripple": 0.035, "downwind": 100.0}, "patch": 1000.0, "snow": [2350.0, 2300.0, 2450.0, 2750.0, 2950.0, 3300.0, 4200.0, 4600.0, 4200.0, 3500.0, 2900.0, 2450.0],
			"tracks": {"half": 900.0, "width": 6.0, "colour": 0x8f8778, "clear": [[-12, 5, 40, 0.6]], "lines": [[[-40, 14], [-95, 52], [-150, 40], [-240, 90], [-330, 70], [-460, 160], [-640, 150]]]}},
		"orbit": {"e": 0.0, "n": 0.0, "radius": 120.0, "height": 34.0, "look": 14.0, "secs": 40.0},
		"view": {"e": 44.0, "n": -36.0, "eye": 1.7, "az": 313.0, "alt": 17.0},
	},
	"sierranegra": {
		"telescope": "Large Millimeter Telescope", "kind": "50 m millimetre dish",
		"blurb": "The largest single-dish telescope made for its band, on an extinct volcano beside Pico de Orizaba, the highest mountain in Mexico. In April 2017 its inner 32.5 m was in use.",
		"facts": [["Dish", "50 m, 32.5 m in 2017"], ["Altitude", "4580 m"], ["Band", "0.85 to 4 mm"], ["On the horizon", "Pico de Orizaba, 5636 m"], ["Ground", "reconstructed, not surveyed"]],
		"patch_y": 0.0,
		"ground": "orizaba",
		"flats": [[0.0, 0.0, 52.0, 52.0, 0.0, 4580.0, 40.0]],
		"parts": [
			{"stage": "lmt", "e": 0.0, "n": 0.0, "pose": {"az": 200.0, "el": 55.0}},
		],
		"cover": {"stones": [4200, 0.34], "close": {"stones": 0.8, "size": 0.22, "a": 0x3a302c, "b": 0x7d6456}, "patch": 420.0, "snow": [4980.0, 5000.0, 5060.0, 5080.0, 5060.0, 5040.0, 5020.0, 5020.0, 5020.0, 5020.0, 5000.0, 4980.0],
			"tracks": {"half": 900.0, "width": 7.0, "colour": 0x9a8b78, "clear": [[0, 0, 54, 0.8]], "lines": [[[-40, 10], [-100, 60], [-120, 150], [-20, 190], [90, 170], [130, 230], [20, 290], [-130, 300], [-220, 380], [-120, 450], [60, 440]]]}},
		"orbit": {"e": 0.0, "n": 0.0, "radius": 165.0, "height": 48.0, "look": 22.0, "secs": 44.0},
		"view": {"e": 4.0, "n": -48.0, "eye": 1.7, "az": 7.0, "alt": 20.0},
	},
	"mtgraham": {
		"telescope": "Submillimeter Telescope", "kind": "10 m submillimetre dish",
		"blurb": "A dish in a barn that turns with it, among the spruce and fir on the crest of the Pinaleño Mountains. The Large Binocular Telescope and the Vatican's telescope stand close by, drawn here as plain blocks.",
		"facts": [["Dish", "10 m, surface true to 15 µm"], ["Altitude", "3185 m"], ["Band", "0.3 to 2 mm"], ["Close by", "LBT, 2 × 8.4 m; VATT, 1.8 m"], ["Ground", "reconstructed, not surveyed"]],
		"patch_y": 0.0,
		"ground": "pinaleno",
		"flats": [[-10.0, 0.0, 36.0, 28.0, 0.0, 3185.0, 24.0], [-76.0, -32.0, 22.0, 24.0, 0.0, 3178.0, 20.0], [207.0, -21.0, 32.0, 36.0, 0.0, null, 24.0]],
		"parts": [
			{"stage": "smt", "e": 0.0, "n": 0.0, "pose": {"az": 200.0, "el": 55.0, "dome": 200.0, "open": 1.0}},
			{"stage": "vatt", "e": -76.0, "n": -32.0},
			{"stage": "lbt", "e": 207.0, "n": -21.0},
		],
		"cover": {"patch": 700.0, "stones": [900, 0.5], "close": {"stones": 0.2, "size": 0.3, "a": 0x5d564b, "b": 0x8b8474, "tufts": 0.4, "tuft": 0x6a6a3c}, "plants": [["grass", 5000, 50.0, 0.7, 1.4, 0x7d7a48]], "snow": [2600.0, 2600.0, 2850.0, 3280.0, 3700.0, 9000.0, 9000.0, 9000.0, 9000.0, 9000.0, 3500.0, 2800.0],
			"wood": {"kind": "fir", "half": 3000.0, "cover": 0.86, "foot": 1900.0, "count": 13000, "reach": 1500.0, "size": [0.6, 1.2], "colour": 0x3b4630, "leaf": 0x3c4a30, "clear": 8.0, "glade": 11.0},
			"tracks": {"half": 700.0, "width": 6.0, "colour": 0x9d8f7a, "lines": [

				[[-468, -232], [-400, -205], [-311, -198], [-239, -137], [-179, -121], [-77, -127], [-35, -107], [-22, -77], [-22, -1], [-28, 84], [33, 178], [127, 220], [212, 254], [307, 263], [373, 161], [373, 42], [403, -120], [322, -179], [424, -349]],
				[[-22, -18], [42, -22], [127, -33], [169, -60], [216, -65], [235, -26], [186, 9], [150, -26], [165, -56]], [[-22, -16], [-56, -18]]]}},
		"orbit": {"e": 10.0, "n": -5.0, "radius": 115.0, "height": 40.0, "look": 12.0, "secs": 40.0},
		"view": {"e": 34.0, "n": -36.0, "eye": 1.7, "az": 323.0, "alt": 13.0},
	},
	"southpole": {
		"telescope": "South Pole Telescope", "kind": "10 m millimetre dish",
		"blurb": "A dish beside the Dark Sector Laboratory, on ice nearly 3 km thick and about 1 km from the pole. The Sun rises and sets once a year here, and the sources it watches never set.",
		"facts": [["Dish", "10 m"], ["Altitude", "2835 m"], ["Band", "1 to 3 mm"], ["Close by", "IceCube's laboratory, the station (plain blocks)"], ["Not drawn", "the small telescopes beside it"], ["Ground", "reconstructed, not surveyed"]],
		"patch_y": 2790.0,
		"ground": "antarctic",
		"flats": [[0.0, 0.0, 60.0, 60.0, 0.0, 2835.0, 60.0]],
		"parts": [
			{"stage": "spt", "e": 0.0, "n": 0.0, "pose": {"az": 200.0, "el": 55.0}},
			{"stage": "icecube_lab", "e": -349.0, "n": -90.0, "yaw": 0.4},
			{"stage": "pole_station", "e": 21.0, "n": -878.0, "yaw": 0.3},
		],
		"cover": {"contrast": 0.35, "close": {"ripple": 0.42, "downwind": 200.0}, "tracks": {"half": 1300.0, "width": 9.0, "colour": 0xd3dbe5, "clear": [[-10, 0, 45, 0.5]], "lines": [[[-20, -20], [-10, -300], [15, -700], [21, -860]], [[-30, -10], [-180, -60], [-340, -88]]]}},
		"orbit": {"e": -10.0, "n": 0.0, "radius": 95.0, "height": 22.0, "look": 9.0, "secs": 40.0},
		"view": {"e": 42.0, "n": 34.0, "eye": 1.7, "az": 239.0, "alt": 12.0},
	},
	"hanford": {
		"telescope": "LIGO Hanford", "kind": "4 km laser interferometer for gravitational waves",
		"blurb": "Two tubes 4 km long at a right angle, on the dry plain of the Hanford Site, north of Richland. Laser light in them measures how a passing wave stretches one arm and squeezes the other.",
		"facts": [["Arms", "4 km, toward N 36° W and S 54° W"], ["Altitude", "163 m"], ["Band", "about 10 to 5000 Hz"], ["Beam tube", "1.2 m wide, under vacuum"], ["Ground", "reconstructed, not surveyed"]],
		"patch_y": 0.0,
		"ground": "steppe",
		"flats": [[0.0, 0.0, 150.0, 150.0, 0.0, 162.4, 90.0, true], [-1193.2, 1642.3, 45.0, 2030.0, 5.65487, 162.4, 75.0, true], [-1642.3, -1193.2, 45.0, 2030.0, 4.08407, 162.4, 75.0, true]],
		"parts": [
			{"stage": "ligo_corner", "e": 0.0, "n": 0.0, "yaw": -5.65488},
			{"stage": "ligo_arm", "e": 0.0, "n": 0.0, "yaw": -5.65488, "run": [46.0, 196.550, 20, 0.98275]},
			{"stage": "ligo_arm", "e": 0.0, "n": 0.0, "yaw": -4.08408, "run": [49.5, 196.375, 20, 0.98188]},
			{"stage": "ligo_mid", "e": -1175.6, "n": 1618.0, "yaw": -5.65488},
			{"stage": "ligo_mid", "e": -1618.0, "n": -1175.6, "yaw": -4.08408},
			{"stage": "ligo_end", "e": -2347.9, "n": 3231.6, "yaw": -5.65488},
			{"stage": "ligo_end", "e": -3231.6, "n": -2347.9, "yaw": -4.08408},
		],
		"cover": {"stones": [700, 0.2], "close": {"stones": 0.12, "size": 0.12, "a": 0x7d745f, "b": 0xa79d84, "tufts": 0.42, "tuft": 0xa89a6c},
			"plants": [["sage", 1500, 140.0, 0.6, 1.5, 0x868c76], ["grass", 5200, 60.0, 0.7, 1.3, 0xb3a473]], "bare": [[0, 0, 78]], "tracks": {"half": 1300.0, "width": 7.0, "colour": 0xb3a78c, "clear": [[0, 0, 125, 0.42]], "lines": [[[59, -9], [198, -31], [649, -262], [1083, -625]]]}},
		"orbit": {"e": -90.0, "n": 0.0, "radius": 330.0, "height": 150.0, "look": 0.0, "secs": 52.0},
		# From behind the corner, one arm running off to the left.
		"view": {"e": -4.0, "n": -124.0, "eye": 1.7, "az": 9.0, "alt": 6.0},
	},
	"livingston": {
		"telescope": "LIGO Livingston", "kind": "4 km laser interferometer for gravitational waves",
		"blurb": "The second LIGO detector, in the pine woods of Louisiana, 3000 km from the first. A wave that reaches one and then the other within 10 ms is real, and the delay says where it came from.",
		"facts": [["Arms", "4 km, toward S 72° W and S 18° E"], ["Altitude", "19 m"], ["Band", "about 10 to 5000 Hz"], ["Light time to Hanford", "10 ms"], ["Ground", "reconstructed, not surveyed"]],
		"patch_y": 0.0,
		"ground": "pinewoods",
		"flats": [[0.0, 0.0, 150.0, 150.0, 0.0, 19.1, 90.0, true], [-1933.7, -617.7, 45.0, 2030.0, 4.40318, 19.1, 60.0, true], [617.7, -1933.7, 45.0, 2030.0, 2.83238, 19.1, 60.0, true]],
		"parts": [
			{"stage": "ligo_corner", "e": 0.0, "n": 0.0, "yaw": -4.40318},
			{"stage": "ligo_arm", "e": 0.0, "n": 0.0, "yaw": -4.40318, "run": [46.0, 196.550, 20, 0.98275]},
			{"stage": "ligo_arm", "e": 0.0, "n": 0.0, "yaw": -2.83238, "run": [49.5, 196.375, 20, 0.98188]},
			{"stage": "ligo_end", "e": -3805.1, "n": -1215.6, "yaw": -4.40318},
			{"stage": "ligo_end", "e": 1215.6, "n": -3805.1, "yaw": -2.83238},
		],
		"cover": {"close": {"tufts": 0.62, "tuft": 0x66733a}, "plants": [["grass", 9000, 70.0, 0.8, 1.6, 0x76803f]], "bare": [[0, 0, 78]],
			"wood": {"kind": "pine", "half": 4500.0, "cover": 0.93, "count": 14000, "reach": 2000.0, "size": [0.7, 1.25], "colour": 0x48512f, "leaf": 0x4a5a34, "clear": 35.0, "glade": 26.0, "lane": 105.0, "clump": 420.0},
			"tracks": {"half": 1300.0, "width": 7.0, "colour": 0xa9a08a, "clear": [[0, 0, 125, 0.38]], "lines": [[[27, 53], [100, 196], [450, 536], [717, 1024]]]}},
		"orbit": {"e": -40.0, "n": -80.0, "radius": 330.0, "height": 150.0, "look": 0.0, "secs": 52.0},
		"view": {"e": 117.0, "n": -41.0, "eye": 1.7, "az": 297.0, "alt": 6.0},
	},
	"sobral": {
		"telescope": "The camp at Sobral", "kind": "two eclipse cameras, May to July 1919",
		"blurb": "Andrew Crommelin and Charles Davidson set up here on the racecourse for the eclipse of 29 May 1919. Seven plates from the small lens, brought as a spare, gave the best measure of how the Sun bends light.",
		"facts": [["Lenses", "13 inch stopped to 8, and 4 inch"], ["Mirrors", "coelostats of 16 and 8 inches"], ["Focal lengths", "3.43 m and 5.79 m"], ["Tubes point", "111.6° from north, where a level coelostat beam must go"], ["Shown", "on any date"], ["Ground", "reconstructed, not surveyed"]],
		"patch_y": 0.0,
		"ground": "sertao",
		"flats": [[0.0, 0.0, 130.0, 90.0, 0.0, 70.0, 60.0]],
		# A coelostat's level beam lies where the Sun's declination meets the horizon, opposite: cos A = −sin δ / cos φ.
		"parts": [
			{"stage": "ecl_astrograph", "e": 0.0, "n": 0.0, "yaw": -1.94797},
			{"stage": "ecl_four", "e": 1.6, "n": 4.1, "yaw": -1.94797},
			{"stage": "ecl_table", "e": -1.9, "n": 2.4, "yaw": 0.5},
			{"stage": "ecl_grandstand", "e": -36.0, "n": -17.0, "yaw": -2.4},
		],
		"cover": {"close": {"tufts": 0.4, "tuft": 0x9a8a50}, "plants": [["grass", 5200, 70.0, 0.6, 1.2, 0x9c9150], ["sage", 260, 160.0, 0.6, 1.8, 0x6c7443]], "bare": [[2, 0, 9], [-36, -17, 14]],
			"wood": {"kind": "palm", "half": 3000.0, "cover": 0.2, "count": 1500, "reach": 1500.0, "size": [0.7, 1.15], "colour": 0x7b7a4a, "leaf": 0x5d6b38, "clear": 24.0, "glade": 20.0, "clump": 260.0},
			"tracks": {"half": 640.0, "width": 11.0, "colour": 0xcbb48c, "clear": [[2, 0, 13, 0.75]], "lines": [
				[[-190, 34], [-90, 26], [60, 26], [190, 34], [255, 75], [280, 135], [255, 195], [190, 236], [60, 246], [-90, 246], [-190, 236], [-255, 195], [-280, 135], [-255, 75], [-190, 34]],
				[[-36, -30], [-60, -80], [-140, -190], [-260, -420]]]}},
		"orbit": {"e": 2.0, "n": 1.0, "radius": 15.0, "height": 5.0, "look": 1.4, "secs": 46.0},
		"view": {"e": -5.4, "n": -4.6, "eye": 1.65, "az": 48.0, "alt": 14.0},
	},
	"principe": {
		"telescope": "The camp at Roça Sundy", "kind": "an eclipse camera, April to June 1919",
		"blurb": "Arthur Eddington and Edwin Cottingham stood here, on a cocoa plantation, and photographed the eclipse of 29 May 1919 through gaps in the cloud. Two of their sixteen plates showed enough stars to weigh Einstein's law against Newton's.",
		"facts": [["Lens", "13 inch stopped to 8"], ["Mirror", "a 16-inch coelostat"], ["Focal length", "3.43 m"], ["Tube points", "248.4° from north, for an afternoon Sun"], ["Shown", "on any date"], ["Ground", "reconstructed, not surveyed"]],
		"patch_y": 0.0,
		"ground": "cocoa",
		"flats": [[2.0, 4.0, 48.0, 42.0, 0.0, 152.0, 26.0]],
		"parts": [
			{"stage": "ecl_astrograph", "e": 0.0, "n": 0.0, "yaw": -4.33582},
			{"stage": "ecl_table", "e": 1.7, "n": 2.6, "yaw": 2.4},
			{"stage": "ecl_roca", "e": 27.0, "n": 6.0, "yaw": -1.45},
		],
		"cover": {"close": {"tufts": 0.7, "tuft": 0x5a7a33}, "plants": [["grass", 7000, 60.0, 0.6, 1.4, 0x5f7f38]], "bare": [[0, 0, 7], [27, 6, 17]],
			"wood": {"kind": "forest", "half": 3000.0, "cover": 0.94, "count": 5200, "reach": 800.0, "size": [0.7, 1.45], "colour": 0x33472a, "leaf": 0x3f5a2c, "clear": 6.0, "glade": 10.0, "clump": 300.0},
			"tracks": {"half": 640.0, "width": 5.0, "colour": 0x9a7350, "clear": [[2, -1, 9, 0.7]], "lines": [[[40, -12], [70, -60], [90, -140], [160, -260], [150, -420]]]}},
		"orbit": {"e": -2.0, "n": 0.0, "radius": 13.5, "height": 5.2, "look": 1.4, "secs": 46.0},
		"view": {"e": 5.2, "n": -4.6, "eye": 1.65, "az": 306.0, "alt": 14.0},
	},
	"cascina": {
		"telescope": "Virgo", "kind": "3 km laser interferometer for gravitational waves",
		"blurb": "Europe's detector, on farmland near Pisa below the Monte Pisano. When it joined the two in the United States in August 2017, the patch of sky a wave could have come from shrank to tens of square degrees.",
		"facts": [["Arms", "3 km, toward N 19° E and N 71° W"], ["Altitude", "5 m"], ["Band", "about 10 to 5000 Hz"], ["Light time to Hanford", "27 ms"], ["Not drawn", "the canal and the bridges over the arms"], ["Ground", "reconstructed, not surveyed"]],
		"patch_y": 0.0,
		"ground": "tuscany",
		"flats": [[0.0, 0.0, 170.0, 170.0, 0.0, 4.7, 90.0, true], [510.7, 1447.6, 45.0, 1535.0, 0.33916, 4.7, 60.0, true], [-1447.6, 510.7, 45.0, 1535.0, 5.05155, 4.7, 60.0, true]],
		"parts": [
			{"stage": "virgo_corner", "e": 0.0, "n": 0.0, "yaw": -0.33916},
			{"stage": "virgo_arm", "e": 0.0, "n": 0.0, "yaw": -0.33916, "run": [30.0, 197.333, 15, 0.98667]},
			{"stage": "virgo_arm", "e": 0.0, "n": 0.0, "yaw": -5.05155, "run": [30.0, 197.333, 15, 0.98667]},
			{"stage": "virgo_end", "e": 1000.9, "n": 2837.1, "yaw": -0.33916},
			{"stage": "virgo_end", "e": -2837.1, "n": 1000.9, "yaw": -5.05155},
		],
		"cover": {"close": {"tufts": 0.66, "tuft": 0x6d7a48, "rows": true}, "plants": [["grass", 9000, 70.0, 0.7, 1.4, 0x7c8755]], "bare": [[0, 0, 62]],
			"wood": {"kind": "broad", "half": 3500.0, "cover": 0.16, "count": 2600, "reach": 2600.0, "size": [0.6, 1.1], "colour": 0x566240, "leaf": 0x58683a, "clear": 60.0, "glade": 40.0, "lane": 110.0, "clump": 260.0},
			"tracks": {"half": 1300.0, "width": 6.0, "colour": 0x9b9484, "lines": [[[53, -108], [114, -234], [122, -689], [428, -1175]]]}},
		"orbit": {"e": -30.0, "n": 60.0, "radius": 320.0, "height": 130.0, "look": 0.0, "secs": 52.0},
		"view": {"e": -126.0, "n": -80.0, "eye": 1.7, "az": 64.0, "alt": 6.0},
	},
	# In space: no ground, parts or orbit film of their own (SpaceVantage, SpaceCraft).
	"hubble": {
		"telescope": "Hubble Space Telescope", "kind": "2.4 m telescope above the air", "space": true,
		"blurb": "Astronauts gave it a second camera and corrected its blurred mirror in December 1993, seven months before a comet hit Jupiter. The Earth hides most targets for a third of each 96-minute orbit.",
		"facts": [["Mirror", "2.4 m, 33% obscured"], ["Orbit", "about 595 km, 28.5°"], ["Length", "13.2 m"], ["Wings", "2 × 12 m, flexible"], ["Place in the orbit", "reconstructed for July 1994"]],
		"parts": [], "view": {"az": 180.0, "alt": -15.0},
	},
	"fermi": {
		"telescope": "Fermi Gamma-ray Space Telescope", "kind": "gamma-ray observatory", "space": true,
		"blurb": "Its burst monitor watches the whole sky the Earth leaves open. On 17 August 2017 it caught two seconds of gamma rays from two neutron stars, about two minutes before its orbit took it into the South Atlantic Anomaly.",
		"facts": [["Orbit", "about 540 km, 25.6°"], ["Burst monitor", "8 keV to 40 MeV"], ["Turn round the Earth", "96 min"], ["Place in the orbit", "reconstructed for August 2017"]],
		"parts": [], "view": {"az": 180.0, "alt": -15.0},
	},
	"galileo": {
		"telescope": "Galileo", "kind": "orbiter on its way to Jupiter", "space": true,
		"blurb": "The only camera with a direct view of the comet's impacts, from 238 million km. Its main antenna had jammed half open in 1991, so what it recorded came home at ten bits a second.",
		"facts": [["From Jupiter, July 1994", "1.59 AU"], ["From the Earth", "621 million km"], ["Jammed antenna", "4.8 m"], ["Data rate", "10 bits per second"], ["Path", "reconstructed, 1992 to 1995"]],
		"parts": [], "view": {"az": 180.0, "alt": 0.0},
	},
}
