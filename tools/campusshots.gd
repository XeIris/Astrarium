extends Node

# The campus from fixed cameras, to compare how it looks and what it costs.
#   Godot --path . res://tools/campusshots.tscn -- settings=default title=0 shots=/abs/dir [area=train,room] [view=car_aisle]
# `skies=rain:noon,fair:night` takes each view under each of those (Skies.KINDS, Skies.HOURS).
# `perf=1` times each view with vsync off instead of only photographing it: median frame,
# draw calls and primitives, as JSON in the same directory. Needs a window. `quality=` and
# `lighting=` pick the settings (low|medium|high|ultra, low|medium|high). To try something without
# editing it: `env.ssao_enabled=true`, `finish.terrazzo.gloss=.1`, `finish.wall.tint=b0a090`,
# `shader.town=other` for the material's shader.
# `at="oldtown,shop_3,2;4.6,1.65,8.4;-1.6,3.7,-1;66"` takes a building of a quarter from a point of its own metres toward another, with
# a lens so many degrees high; more of them after a `|`, and `name=` what the pictures are called.
# `lod=1` also times each view with the towns drawn in other ways, and `load=1` how long the island takes to bring in.

const SIZE := Vector2i(1600, 900)
const BATCH := 24
## area -> {name: [place, camera, target, fov, options]}. Places are Expedition's; a camera is in the
## place's metres. `ride` is seconds since a ride's doors shut, `her` where she stands and faces.
const D := Crescent.DOCK
const VIEWS := {
	"train": {
		"car_aisle": ["train", D+Vector3(.15, 1.62, 9.6), D+Vector3(-.1, 1.05, -6.0), 58.0, {"ride": 40.0}],
		"car_seat": ["train", D+Vector3(.25, 1.35, 4.9), D+Vector3(-1.1, .55, 2.6), 42.0, {"ride": 40.0}],
		"car_window": ["train", D+Vector3(1.05, 1.3, .3), D+Vector3(-1.7, 1.15, -1.6), 50.0, {"ride": 62.0}],
		"car_door": ["train", D+Vector3(1.1, 1.5, -4.4), D+Vector3(-1.6, 1.1, -6.9), 52.0, {"ride": 1.0}],
		"car_end": ["train", D+Vector3(0.0, 1.55, -7.0), D+Vector3(0.0, 1.45, -12.4), 46.0, {"ride": 40.0}],
		"side_near": ["terrace", D+Vector3(-5.6, 1.7, -9.5), D+Vector3(-1.7, 1.1, -4.0), 52.0, {}],
		"nose": ["train", D+Vector3(-9.0, 2.6, -46.0), D+Vector3(0.0, .8, -33.0), 40.0, {"ride": 48.0}],
		"side_far": ["train", D+Vector3(-30.0, 6.0, -26.0), D+Vector3(0.0, 1.0, 2.0), 42.0, {"ride": 48.0}],
		"seat_near": ["train", D+Vector3(-.35, 1.25, 1.35), D+Vector3(-1.1, .62, 2.35), 48.0, {"ride": 40.0}],
		"seat_back": ["train", D+Vector3(.1, 1.2, 5.75), D+Vector3(-1.0, .55, 4.5), 46.0, {"ride": 40.0}],
		"door_near": ["train", D+Vector3(-.2, 1.5, -5.6), D+Vector3(-1.6, 1.35, -4.9), 50.0, {"ride": 1.0}],
		"ceiling": ["train", D+Vector3(.3, 1.3, 3.4), D+Vector3(-.5, 2.45, 6.2), 60.0, {"ride": 40.0}],
		"gangway": ["train", D+Vector3(-6.5, 1.2, -17.5), D+Vector3(-1.0, .5, -12.3), 40.0, {"ride": 48.0}],
		"lamps": ["train", D+Vector3(-3.6, 1.5, -39.5), D+Vector3(-.4, .3, -35.4), 40.0, {"ride": 48.0}],
		"side_doors": ["terrace", D+Vector3(-4.6, 1.2, -6.4), D+Vector3(-1.8, 1.15, -7.6), 58.0, {}],
		"roof": ["train", D+Vector3(-7.0, 7.0, -14.0), D+Vector3(0.0, 2.6, -4.0), 45.0, {"ride": 48.0}],
	},
	"academy": {
		"above": ["terrace", Vector3(-150.0, 70.0, -20.0), Vector3(20.0, 0.0, 130.0), 58.0, {}],
		"west": ["terrace", Vector3(-6.0, 2.2, 118.5), Vector3(-56.0, 3.0, 118.0), 60.0, {"her": Vector3(-50.0, 0, 110.0)}],
		"lib_front": ["terrace", Vector3(87.2, 2.2, 127.0), Vector3(84.0, 3.6, 96.0), 62.0, {"her": Vector3(80.0, 0, 88.0)}],
		"lib_in": ["terrace", Vector3(86.0, 2.1, 92.0), Vector3(86.0, 3.0, 60.0), 66.0, {"her": Vector3(80.0, 0, 88.0)}],
		"lib_stacks": ["terrace", Vector3(97.2, 2.0, 90.0), Vector3(97.6, 1.5, 60.0), 62.0, {"her": Vector3(80.0, 0, 88.0)}],
		"lib_window": ["terrace", Vector3(74.6, 2.0, 70.0), Vector3(64.0, 1.5, 77.0), 64.0, {"her": Vector3(80.0, 0, 88.0)}],
		"lib_atlas": ["terrace", Vector3(86.0, 2.5, 67.4), Vector3(86.0, 0.9, 60.0), 60.0, {"her": Vector3(80.0, 0, 88.0)}],
		"lib_cafe": ["terrace", Vector3(78.0, 2.1, 94.5), Vector3(68.0, 1.3, 87.0), 62.0, {"her": Vector3(80.0, 0, 88.0)}],
		"lib_porch": ["terrace", Vector3(94.0, 2.2, 50.0), Vector3(70.0, 1.4, 34.0), 62.0, {"her": Vector3(80.0, 0, 88.0)}],
		"lib_map": ["terrace", Vector3(86.0, 3.1, 65.2), Vector3(86.0, 0.8, 62.0), 66.0, {"her": Vector3(80.0, 0, 88.0)}],
		"home": ["terrace", Vector3(109.0, 2.2, 98.0), Vector3(124.0, 2.0, 87.0), 58.0, {"her": Vector3(114.0, 0, 88.0)}],
		"home_in": ["terrace", Vector3(120.4, 2.0, 88.4), Vector3(127.0, 1.5, 87.6), 70.0, {"her": Vector3(114.0, 0, 88.0)}],
		"home_desk": ["terrace", Vector3(125.4, 2.0, 90.8), Vector3(122.4, 1.4, 84.4), 66.0, {"her": Vector3(114.0, 0, 88.0)}],
		"home_galley": ["terrace", Vector3(125.6, 2.0, 86.0), Vector3(121.4, 1.4, 91.4), 68.0, {"her": Vector3(114.0, 0, 88.0)}],
		"court": ["terrace", Vector3(-46.6, 2.2, 101.0), Vector3(-60.0, 2.6, 124.0), 62.0, {"her": Vector3(-50.0, 0, 110.0)}],
		"foyer": ["terrace", Vector3(-57.4, 2.0, 127.0), Vector3(-64.4, 1.7, 110.0), 64.0, {"her": Vector3(-50.0, 0, 110.0)}],
		"course": ["terrace", Vector3(-59.4, 1.9, 131.4), Vector3(-64.7, 1.7, 132.2), 66.0, {"her": Vector3(-50.0, 0, 110.0)}],
		"hall": ["terrace", Vector3(-84.6, 3.1, 121.0), Vector3(-66.0, 2.8, 116.5), 60.0, {"her": Vector3(-50.0, 0, 110.0)}],
		"hall_seats": ["terrace", Vector3(-66.6, 2.1, 113.0), Vector3(-84.0, 2.2, 121.0), 62.0, {"her": Vector3(-50.0, 0, 110.0)}],
		"dome": ["terrace", Vector3(-52.0, 2.2, 91.0), Vector3(-72.0, 4.4, 68.0), 62.0, {"her": Vector3(-50.0, 0, 110.0)}],
		"lobby": ["terrace", Vector3(-70.2, 2.0, 78.6), Vector3(-72.6, 1.7, 74.0), 66.0, {"her": Vector3(-50.0, 0, 110.0)}],
		"dome_desk": ["terrace", Vector3(-81.6, 2.0, 67.2), Vector3(-79.6, 1.2, 65.8), 66.0, {"her": Vector3(-50.0, 0, 110.0)}],
		"dome_in": ["terrace", Vector3(-71.4, 2.1, 72.0), Vector3(-72.4, 3.6, 60.0), 74.0, {"her": Vector3(-50.0, 0, 110.0)}],
		"cutting": ["terrace", Vector3(148.0, 16.0, 392.0), Vector3(152.0, 0.0, 320.0), 60.0, {}],
		"bridge": ["terrace", Vector3(132.0, 3.0, 282.0), Vector3(156.0, 3.0, 318.0), 60.0, {"her": Vector3(108.0, 0, 266.0)}],
		"portal": ["terrace", Vector3(150.0, 2.4, 268.0), Vector3(154.6, 3.0, 318.0), 50.0, {"her": Vector3(108.0, 0, 266.0)}],
		"park": ["terrace", Vector3(124.0, 2.4, 298.0), Vector3(90.0, 1.2, 274.0), 60.0, {"her": Vector3(108.0, 0, 266.0)}],
		"bays": ["terrace", Vector3(103.0, 2.4, 285.6), Vector3(74.0, 0.4, 281.0), 62.0, {"her": Vector3(108.0, 0, 266.0)}],
		"shelter": ["terrace", Vector3(101.0, 2.2, 279.0), Vector3(98.6, 1.7, 266.0), 58.0, {"her": Vector3(108.0, 0, 266.0)}],
		"lane": ["terrace", Vector3(107.0, 2.2, 220.0), Vector3(107.0, 1.4, 268.0), 58.0, {"her": Vector3(108.0, 0, 266.0)}],
		"walk": ["terrace", Vector3(60.0, 2.2, 111.0), Vector3(86.0, 3.0, 96.0), 60.0, {"her": Vector3(80.0, 0, 88.0)}],
	},
	"weather": {
		"walk": ["terrace", Vector3(1.0, 2.1, 60.0), Vector3(0.0, 1.4, 112.0), 58.0, {"her": Vector3(-1.0, 0, 62.0)}],
		"court": ["launch", Vector3(128.0, 2.2, 236.0), Vector3(84.0, 2.4, 196.0), 60.0, {"her": Vector3(126.0, 0, 234.0)}],
		"deck": ["terrace", Vector3(6.8, 1.9, 4.6), Vector3(-5.0, .4, -7.0), 62.0, {"her": Vector3(4.0, 0, 2.0)}],
		"shore": ["terrace", Vector3(-7.0, 2.4, -4.0), Vector3(-60.0, -4.0, -40.0), 60.0, {}],
	},
	# With "about" the eye and what it looks at are in a car's own metres, nose toward -z. With "drive" she is at its
	# wheel, "road" metres along the road from the area's station, and the view is the game's own from behind it or, with
	# "eyes", hers.
	"cars": {
		"front": ["make", Vector3(-3.2, 1.6, -4.2), Vector3(0.0, .62, -.1), 42.0, {"about": "make:3"}],
		"side": ["make", Vector3(-5.6, 1.5, 0.0), Vector3(0.0, .72, 0.0), 42.0, {"about": "make:3"}],
		"back": ["make", Vector3(3.0, 1.7, 4.4), Vector3(0.0, .66, 0.0), 42.0, {"about": "make:3"}],
		"row": ["make", Vector3(-9.0, 1.9, -7.5), Vector3(5.0, .5, 1.0), 56.0, {"about": "make:1"}],
		"bus": ["make", Vector3(-6.0, 1.8, -8.4), Vector3(0.0, 1.2, -.6), 50.0, {"about": "make:0"}],
		"bus_side": ["make", Vector3(9.4, 1.7, .6), Vector3(0.0, 1.3, .2), 46.0, {"about": "make:0"}],
		"chase": ["make", Vector3.ZERO, Vector3.ZERO, 0.0, {"drive": "make:3", "road": 900.0}],
		"swing": ["make", Vector3.ZERO, Vector3.ZERO, 0.0, {"drive": "make:3", "road": 900.0, "aim": Vector2(2.3, -.05), "helm": .12}],
		"eyes": ["make", Vector3.ZERO, Vector3.ZERO, 0.0, {"drive": "make:3", "road": 900.0, "eyes": true, "helm": .06}],
		# The towns' own: "town" is which kind, a parked one of which is taken over and stood beside the others.
		"hatch": ["make", Vector3(-3.4, 1.6, -4.5), Vector3(0.0, .62, .1), 42.0, {"about": "town:0:0:0", "town": "hatch"}],
		"hatch_back": ["make", Vector3(3.3, 1.7, 4.8), Vector3(0.0, .66, .1), 42.0, {"about": "town:0:0:0", "town": "hatch"}],
		"hatch_eyes": ["make", Vector3.ZERO, Vector3.ZERO, 0.0, {"drive": "town:0:0:0", "town": "hatch", "road": 900.0, "eyes": true, "helm": .06}],
		"hatch_chase": ["make", Vector3.ZERO, Vector3.ZERO, 0.0, {"drive": "town:0:0:0", "town": "hatch", "road": 900.0}],
		"city": ["make", Vector3(-3.2, 1.6, -4.2), Vector3(0.0, .66, -.1), 42.0, {"about": "town:0:0:0", "town": "city"}],
		"city_back": ["make", Vector3(3.0, 1.7, 4.0), Vector3(0.0, .70, -.1), 42.0, {"about": "town:0:0:0", "town": "city"}],
		"city_eyes": ["make", Vector3.ZERO, Vector3.ZERO, 0.0, {"drive": "town:0:0:0", "town": "city", "road": 900.0, "eyes": true, "helm": .06}],
		"city_chase": ["make", Vector3.ZERO, Vector3.ZERO, 0.0, {"drive": "town:0:0:0", "town": "city", "road": 900.0}],
		"van": ["make", Vector3(-3.7, 1.8, -4.8), Vector3(0.0, .85, .3), 42.0, {"about": "town:0:0:0", "town": "van"}],
		"van_back": ["make", Vector3(3.6, 1.9, 5.6), Vector3(0.0, .92, .4), 42.0, {"about": "town:0:0:0", "town": "van"}],
		"van_eyes": ["make", Vector3.ZERO, Vector3.ZERO, 0.0, {"drive": "town:0:0:0", "town": "van", "road": 900.0, "eyes": true, "helm": .06}],
		"van_chase": ["make", Vector3.ZERO, Vector3.ZERO, 0.0, {"drive": "town:0:0:0", "town": "van", "road": 900.0}],
		"bus_chase": ["make", Vector3.ZERO, Vector3.ZERO, 0.0, {"drive": "make:0", "road": 1500.0}],
		"bus_eyes": ["make", Vector3.ZERO, Vector3.ZERO, 0.0, {"drive": "make:0", "road": 1500.0, "eyes": true}],
	},
	"make": {
		"arrive": ["make", Vector3(140.0, 2.1, 212.0), Vector3(60.0, 5.0, 210.0), 62.0, {}],
		"court": ["make", Vector3(112.0, 2.1, 214.0), Vector3(-60.0, 14.0, 206.0), 62.0, {}],
		"pool": ["make", Vector3(104.0, 2.1, 204.0), Vector3(90.0, 2.4, 188.0), 58.0, {}],
		"grove": ["make", Vector3(62.0, 2.1, 202.0), Vector3(36.0, 1.6, 172.0), 60.0, {}],
		"walk": ["make", Vector3(66.6, 2.1, 262.0), Vector3(66.0, 1.8, 180.0), 58.0, {}],
		"lawn": ["make", Vector3(70.0, 2.1, 226.0), Vector3(96.0, 1.2, 262.0), 60.0, {}],
		"back": ["make", Vector3(18.0, 2.1, 214.0), Vector3(120.0, 4.0, 206.0), 62.0, {}],
		"avenue": ["make", Vector3(6.0, 2.1, 212.0), Vector3(-142.0, 26.0, 212.0), 60.0, {}],
		"front": ["make", Vector3(-96.0, 2.1, 214.0), Vector3(-142.0, 14.0, 206.0), 66.0, {}],
		"yard": ["make", Vector3(-24.0, 2.1, 194.0), Vector3(-80.0, 3.0, 168.0), 60.0, {}],
		"engines": ["make", Vector3(-30.0, 2.1, 186.0), Vector3(-41.0, 2.4, 172.0), 55.0, {}],
		"stages": ["make", Vector3(-84.0, 2.1, 208.0), Vector3(-101.0, 5.0, 236.0), 62.0, {}],
		"above": ["make", Vector3(190.0, 120.0, 420.0), Vector3(-20.0, 0.0, 190.0), 50.0, {}],
		"street": ["make", Vector3(121.0, 2.4, 290.0), Vector3(120.0, 1.6, 200.0), 58.0, {}],
		"stack": ["make", Vector3(-146.0, 2.1, 211.0), Vector3(-222.0, 48.0, 212.0), 74.0, {"her": Vector3(-150.0, 0, 212.0)}],
		"gallery": ["make", Vector3(-150.0, 2.1, 240.0), Vector3(-190.0, 8.0, 200.0), 62.0, {"her": Vector3(-150.0, 0, 212.0)}],
		"beneath": ["make", Vector3(-216.4, 2.1, 213.4), Vector3(-221.4, 12.0, 211.6), 78.0, {}],
		"route": ["make", Vector3(-160.0, 2.1, 212.0), Vector3(-221.0, 18.0, 212.0), 70.0, {"her": Vector3(-150.0, 0, 212.0)}],
		"rail": ["make", Vector3(-154.4, 2.0, 222.0), Vector3(-160.0, 1.4, 226.0), 62.0, {"her": Vector3(-150.0, 0, 212.0)}],
		"board": ["make", Vector3(-154.4, 2.1, 200.4), Vector3(-157.2, 2.05, 200.4), 50.0, {"her": Vector3(-150.0, 0, 212.0)}],
		"crane": ["make", Vector3(-154.4, 2.1, 249.0), Vector3(-157.2, 2.05, 249.0), 50.0, {"her": Vector3(-150.0, 0, 232.0)}],
		"lectern": ["make", Vector3(-156.3, 2.1, 230.6), Vector3(-157.3, 1.4, 230.6), 50.0, {"her": Vector3(-150.0, 0, 212.0)}],
		"going": ["make", Vector3(68.0, 3.0, 311.6), Vector3(68.0, 5.0, 315.8), 50.0, {"her": Vector3(66.0, 0, 296.0)}],
		"porch": ["make", Vector3(-128.0, 2.1, 222.0), Vector3(-143.0, 4.0, 210.0), 66.0, {}],
		"mouth": ["make", Vector3(-205.0, 2.1, 372.0), Vector3(-221.0, 40.0, 300.0), 70.0, {}],
		"payload": ["make", Vector3(66.0, 2.1, 294.0), Vector3(72.0, 2.6, 330.0), 66.0, {"her": Vector3(66.0, 0, 296.0)}],
		"labs": ["make", Vector3(58.0, 2.0, 304.5), Vector3(44.0, 1.2, 299.0), 58.0, {}],
		"glass": ["make", Vector3(70.0, 2.0, 311.0), Vector3(74.0, 2.0, 330.0), 66.0, {"her": Vector3(66.0, 0, 296.0)}],
		"shop": ["make", Vector3(66.0, 2.1, 130.0), Vector3(66.0, 2.0, 100.0), 68.0, {"her": Vector3(58.0, 0, 128.0)}],
		"lathes": ["make", Vector3(70.0, 2.0, 115.2), Vector3(100.0, 1.0, 114.0), 58.0, {}],
		"benches": ["make", Vector3(46.0, 2.0, 115.6), Vector3(30.0, 1.0, 118.4), 58.0, {}],
		"tank": ["make", Vector3(84.0, 2.0, 100.0), Vector3(100.0, 1.6, 84.0), 60.0, {}],
		"hangar": ["make", Vector3(-64.0, 2.1, 112.0), Vector3(-86.0, 6.0, 70.0), 74.0, {}],
		"plane": ["make", Vector3(-41.0, 2.0, 96.0), Vector3(-50.0, 1.2, 84.0), 60.0, {}],
		"tiles": ["make", Vector3(-94.0, 1.9, 78.0), Vector3(-80.0, 4.0, 60.0), 70.0, {}],
		"canteen": ["make", Vector3(10.4, 2.1, 265.0), Vector3(-4.0, 1.2, 258.0), 66.0, {"her": Vector3(14.0, 0, 268.0)}],
		"counter": ["make", Vector3(3.6, 2.0, 262.0), Vector3(-4.6, 1.5, 266.6), 60.0, {"her": Vector3(14.0, 0, 268.0)}],
		"deck": ["make", Vector3(11.6, 2.1, 246.0), Vector3(-60.0, 5.0, 220.0), 62.0, {}],
		"huts": ["make", Vector3(-20.0, 2.1, 240.0), Vector3(-56.0, 1.0, 262.0), 62.0, {}],
		"door": ["make", Vector3(-190.0, 2.1, 366.0), Vector3(-221.0, 60.0, 321.0), 80.0, {}],
	},
	"trade": {
		"above": ["trade", Vector3(-210.0, 90.0, 330.0), Vector3(30.0, 0.0, 200.0), 52.0, {}],
		"folk": ["trade", Vector3(-41.0, 1.7, 158.0), Vector3(-47.0, 1.2, 200.0), 60.0, {"her": Vector3(-30.0, 0.0, 150.0)}],
		"folk_square": ["trade", Vector3(80.0, 1.8, 216.6), Vector3(56.0, 1.1, 210.0), 58.0, {"her": Vector3(82.0, 0.0, 218.6)}],
		"folk_tables": ["trade", Vector3(53.6, 1.9, 190.0), Vector3(34.0, 1.0, 184.0), 58.0, {"her": Vector3(58.0, 0.0, 192.0)}],
		"folk_rail": ["trade", Vector3(-45.6, 1.7, 122.0), Vector3(-52.0, 1.0, 138.0), 56.0, {"her": Vector3(-40.0, 0.0, 118.0)}],
		"folk_leans": ["trade", Vector3(1.9, 1.5, 1.2), Vector3(0.0, 1.05, 0.1), 50.0, {"folk": "rail"}],
		"folk_talks": ["trade", Vector3(1.6, 1.6, 2.3), Vector3(0.0, 1.1, 0.3), 50.0, {"folk": "hear"}],
		"folk_sits": ["trade", Vector3(1.0, 1.2, 1.9), Vector3(0.0, 0.8, 0.0), 50.0, {"folk": "sit"}],
		"folk_phones": ["trade", Vector3(-1.2, 1.4, 1.8), Vector3(0.0, 0.85, 0.0), 50.0, {"folk": "sit_phone"}],
		"folk_walks": ["trade", Vector3(1.5, 1.5, 2.4), Vector3(0.0, 0.95, 0.0), 50.0, {"folk": "stroll"}],
		"folk_face": ["trade", Vector3(0.35, 1.62, 1.25), Vector3(0.0, 1.42, 0.0), 40.0, {"folk": "stroll"}],
		"folk_her": ["trade", Vector3(0.5, 1.45, 2.5), Vector3(0.45, 1.0, 0.0), 50.0, {"folk": "stroll", "beside": Vector3(1.0, 0.0, 0.0), "seen": true}],
		"folk_over": ["trade", Vector3(-20.0, 26.0, 150.0), Vector3(-30.0, 0.0, 205.0), 62.0, {"her": Vector3(-30.0, 0.0, 150.0)}],
		"square": ["trade", Vector3(114.0, 2.6, 236.0), Vector3(20.0, 2.0, 200.0), 62.0, {}],
		"walk": ["trade", Vector3(-30.0, 2.1, 300.0), Vector3(-50.0, 1.2, 212.0), 60.0, {}],
		"beach": ["trade", Vector3(6.0, 2.6, 52.0), Vector3(-60.0, -4.0, -40.0), 62.0, {"her": Vector3(8.0, 0.0, 54.0)}],
		"arrive": ["trade", Vector3(118.0, 2.1, 212.0), Vector3(40.0, 2.4, 211.0), 64.0, {"her": Vector3(121.0, 0.0, 212.0)}],
		"basin": ["trade", Vector3(76.0, 2.0, 217.5), Vector3(56.0, 1.0, 206.0), 60.0, {"her": Vector3(78.0, 0.0, 219.0)}],
		"grove": ["trade", Vector3(112.0, 2.0, 200.5), Vector3(82.0, 1.4, 182.0), 62.0, {"her": Vector3(113.0, 0.0, 202.0)}],
		"tables": ["trade", Vector3(54.6, 2.0, 201.0), Vector3(30.0, 1.6, 172.0), 62.0, {}],
		"front": ["trade", Vector3(64.0, 2.0, 184.0), Vector3(60.0, 5.0, 150.0), 66.0, {"her": Vector3(64.0, 0.0, 190.0)}],
		"stalls": ["trade", Vector3(65.0, 2.0, 153.5), Vector3(58.0, 1.9, 130.0), 66.0, {"her": Vector3(65.0, 0.0, 156.0)}],
		"fish": ["trade", Vector3(56.6, 1.9, 135.0), Vector3(51.6, 1.3, 136.5), 58.0, {"her": Vector3(60.0, 0.0, 135.0)}],
		"play": ["trade", Vector3(109.0, 2.2, 236.4), Vector3(86.0, 1.4, 240.0), 62.0, {}],
		"stage": ["trade", Vector3(52.0, 2.0, 232.0), Vector3(14.0, 2.2, 240.0), 62.0, {}],
		"doors": ["trade", Vector3(64.0, 2.0, 240.0), Vector3(67.0, 4.0, 268.0), 66.0, {"her": Vector3(64.0, 0.0, 237.0)}],
		"gallery": ["trade", Vector3(66.0, 2.0, 270.5), Vector3(62.0, 3.0, 300.0), 70.0, {"her": Vector3(66.0, 0.0, 268.0)}],
		"engines": ["trade", Vector3(47.6, 2.0, 291.0), Vector3(37.0, 1.6, 303.0), 60.0, {"her": Vector3(47.0, 0.0, 288.0)}],
		"stones": ["trade", Vector3(86.4, 2.0, 285.0), Vector3(91.6, 1.0, 289.6), 60.0, {"her": Vector3(82.0, 0.0, 280.0)}],
		"wall": ["trade", Vector3(66.0, 2.0, 305.0), Vector3(64.0, 3.4, 320.0), 66.0, {"her": Vector3(66.0, 0.0, 302.0)}],
		"kids": ["trade", Vector3(87.0, 2.0, 282.0), Vector3(101.0, 1.0, 273.0), 62.0, {"her": Vector3(85.0, 0.0, 284.0)}],
		"garden": ["trade", Vector3(-11.0, 2.0, 158.0), Vector3(-14.0, 1.0, 130.0), 62.0, {}],
		"cafe": ["trade", Vector3(-33.0, 2.0, 229.0), Vector3(-16.0, 1.8, 243.0), 62.0, {"her": Vector3(-36.0, 0.0, 227.0)}],
		"steps": ["trade", Vector3(-37.0, 2.0, 224.5), Vector3(-49.0, -2.0, 242.0), 64.0, {}],
		"quay": ["trade", Vector3(-41.0, 2.0, 264.0), Vector3(-66.0, -1.0, 306.0), 62.0, {}],
		"pier": ["trade", Vector3(-58.0, 2.0, 212.0), Vector3(-130.0, 2.4, 213.0), 60.0, {"her": Vector3(-54.0, 0.0, 212.0)}],
		"ferry": ["trade", Vector3(-40.0, 2.0, 262.0), Vector3(-128.0, 2.0, 222.0), 36.0, {}],
		"wait": ["trade", Vector3(-103.0, 2.0, 215.0), Vector3(-106.0, 1.8, 206.0), 60.0, {"her": Vector3(-103.0, 0.0, 217.0)}],
		"sundown": ["trade", Vector3(-150.0, 2.0, 209.0), Vector3(-200.0, 3.0, 250.0), 60.0, {"her": Vector3(-146.0, 0.0, 208.0)}],
		"light": ["trade", Vector3(-200.8, 2.0, 281.0), Vector3(-202.4, 6.0, 257.0), 46.0, {}],
		"yard": ["trade", Vector3(-26.0, 2.0, 304.0), Vector3(-6.0, 1.2, 326.0), 62.0, {"her": Vector3(-28.0, 0.0, 302.0)}],
		"sands": ["trade", Vector3(-15.0, 0.4, 30.0), Vector3(-22.0, -0.6, -30.0), 62.0, {}],
		"huts": ["trade", Vector3(7.0, 1.8, 26.0), Vector3(9.0, 1.0, -30.0), 60.0, {}],
		"shore": ["trade", Vector3(-46.0, -2.6, -6.0), Vector3(-20.0, 0.2, 40.0), 62.0, {}],
		"kept": ["trade", Vector3(48.0, 2.0, 272.0), Vector3(36.0, 1.0, 281.0), 60.0, {"her": Vector3(50.0, 0.0, 272.0)}],
		"desk": ["trade", Vector3(71.5, 2.0, 279.0), Vector3(80.0, 1.4, 274.0), 58.0, {"her": Vector3(69.0, 0.0, 280.0)}],
		"price": ["trade", Vector3(72.6, 2.0, 139.6), Vector3(70.0, 1.7, 143.6), 60.0, {"her": Vector3(74.0, 0.0, 138.0)}],
		"map": ["trade", Vector3(116.4, 2.0, 206.6), Vector3(112.6, 1.6, 203.8), 56.0, {"her": Vector3(118.0, 0.0, 209.0)}],
		"jets": ["trade", Vector3(58.6, 1.9, 217.6), Vector3(63.0, 1.0, 211.0), 50.0, {}],
		"stand": ["trade", Vector3(43.0, 2.0, 295.0), Vector3(49.8, 2.1, 294.0), 50.0, {"her": Vector3(42.0, 0.0, 296.0)}],
		"down": ["trade", Vector3(75.4, 2.0, 295.0), Vector3(82.0, 2.1, 294.0), 50.0, {"her": Vector3(73.6, 0.0, 294.0)}],
		"tiers": ["trade", Vector3(-51.6, -2.6, 246.0), Vector3(-41.0, -1.6, 235.0), 64.0, {}],
		"seats": ["trade", Vector3(-36.6, 2.0, 243.0), Vector3(-50.0, -2.2, 236.0), 64.0, {}],
		"over": ["trade", Vector3(150.0, 46.0, 130.0), Vector3(40.0, 0.0, 220.0), 56.0, {}],
	},
	"research": {
		"above": ["research", Vector3(230.0, 90.0, 330.0), Vector3(20.0, 6.0, 190.0), 52.0, {}],
		"arrive": ["research", Vector3(139.0, 2.1, 212.0), Vector3(20.0, 6.0, 211.0), 62.0, {}],
		"court": ["research", Vector3(114.0, 2.6, 214.0), Vector3(-40.0, 12.0, 211.0), 62.0, {}],
		"cable": ["research", Vector3(-4.0, 2.2, 220.0), Vector3(-30.0, 3.0, 211.0), 60.0, {}],
		"dish": ["research", Vector3(112.0, 2.6, 96.0), Vector3(88.0, 12.0, 52.0), 55.0, {}],
		"hut": ["research", Vector3(97.0, 2.1, 46.0), Vector3(104.0, 1.8, 40.0), 60.0, {"her": Vector3(94.0, 0, 62.0)}],
		"path": ["research", Vector3(66.0, 2.1, 170.0), Vector3(66.0, 3.0, 144.0), 62.0, {}],
		"pool": ["research", Vector3(52.0, 2.1, 200.0), Vector3(66.0, 1.0, 190.0), 62.0, {}],
		"chalk": ["research", Vector3(96.0, 2.1, 194.6), Vector3(90.0, 1.6, 186.0), 60.0, {}],
		"slate": ["research", Vector3(91.6, 1.9, 188.4), Vector3(91.6, 1.75, 185.4), 62.0, {"her": Vector3(-10.0, 0, 212.0)}],
		"walk": ["research", Vector3(24.6, 2.1, 240.0), Vector3(24.4, 1.9, 200.0), 66.0, {"her": Vector3(-10.0, 0, 212.0)}],
		"south": ["research", Vector3(108.0, 2.1, 218.0), Vector3(66.0, 3.0, 276.0), 62.0, {}],
		"lab": ["research", Vector3(66.0, 2.1, 138.0), Vector3(66.0, 1.6, 100.0), 70.0, {"her": Vector3(66.0, 0, 120.0)}],
		"micro": ["research", Vector3(60.0, 2.0, 140.0), Vector3(50.0, 1.2, 135.0), 62.0, {}],
		"cores": ["research", Vector3(60.5, 2.0, 117.0), Vector3(46.0, 1.3, 112.0), 62.0, {}],
		"kitchen": ["research", Vector3(72.0, 2.0, 141.5), Vector3(90.0, 1.2, 133.0), 62.0, {}],
		"wet": ["research", Vector3(72.0, 2.0, 113.0), Vector3(92.0, 1.3, 102.0), 62.0, {}],
		"compare": ["research", Vector3(67.5, 1.9, 109.5), Vector3(66.0, 2.1, 100.6), 60.0, {"her": Vector3(66.0, 0, 112.0)}],
		"shop": ["research", Vector3(66.0, 2.1, 285.5), Vector3(66.0, 1.6, 324.0), 70.0, {}],
		"solder": ["research", Vector3(72.0, 2.0, 291.5), Vector3(84.0, 1.1, 288.5), 62.0, {}],
		"entry": ["research", Vector3(66.0, 2.0, 290.0), Vector3(66.0, 2.4, 280.0), 66.0, {}],
		"optics": ["research", Vector3(73.0, 2.0, 310.5), Vector3(86.0, 1.0, 306.0), 62.0, {}],
		"metal": ["research", Vector3(60.0, 2.0, 291.5), Vector3(46.0, 1.1, 289.0), 62.0, {}],
		"grind": ["research", Vector3(56.0, 2.0, 316.0), Vector3(48.0, .9, 310.0), 62.0, {}],
		"cabin": ["research", Vector3(-20.8, 2.0, 212.9), Vector3(-27.6, 1.5, 211.0), 74.0, {"her": Vector3(-10.0, 0, 212.0)}],
		"board": ["research", Vector3(-19.0, 2.1, 214.5), Vector3(-17.6, 2.0, 221.0), 66.0, {"her": Vector3(-10.0, 0, 212.0)}],
	},
	"summit": {
		"above": ["summit", Vector3(20.0, 40.0, 300.0), Vector3(-80.0, 4.0, 205.0), 50.0, {}],
		"view": ["summit", Vector3(-40.0, 2.2, 212.0), Vector3(400.0, -120.0, 320.0), 66.0, {}],
		"dome": ["summit", Vector3(-46.0, 2.2, 224.0), Vector3(-90.0, 6.0, 206.0), 60.0, {}],
		"south": ["summit", Vector3(-40.0, 2.2, 250.0), Vector3(-40.0, -20.0, 400.0), 66.0, {}],
		"east": ["summit", Vector3(-36.0, 2.2, 190.0), Vector3(100.0, -20.0, 160.0), 66.0, {}],
		"north": ["summit", Vector3(-70.0, 2.2, 174.0), Vector3(-70.0, -20.0, 0.0), 66.0, {}],
		"west": ["summit", Vector3(-108.0, 2.2, 230.0), Vector3(-300.0, -20.0, 250.0), 66.0, {}],
		"refuge": ["summit", Vector3(-58.0, 2.1, 249.0), Vector3(-66.0, 1.4, 262.0), 65.0, {}],
		"lookout": ["summit", Vector3(10.0, 2.1, 296.0), Vector3(200.0, -52.0, 360.0), 70.0, {"her": Vector3(12.0, 0, 296.0)}],
		"home": ["summit", Vector3(18.0, 2.1, 298.0), Vector3(200.0, -40.0, 298.0), 70.0, {"her": Vector3(12.0, 0, 296.0)}],
		"rose": ["summit", Vector3(13.6, 2.2, 295.2), Vector3(14.7, 1.2, 296.1), 60.0, {"her": Vector3(12.0, 0, 296.0)}],
		"back": ["summit", Vector3(-6.0, 2.1, 296.0), Vector3(-80.0, 5.0, 230.0), 62.0, {}],
		"fire": ["summit", Vector3(-59.4, 2.0, 262.6), Vector3(-68.0, 1.2, 257.0), 66.0, {"her": Vector3(-62.0, 0, 246.0)}],
		"soup": ["summit", Vector3(-64.0, 2.0, 255.0), Vector3(-50.0, 1.3, 260.0), 66.0, {"her": Vector3(-62.0, 0, 246.0)}],
		"tonight": ["summit", Vector3(-85.2, 2.0, 202.4), Vector3(-85.2, 1.9, 197.3), 62.0, {"her": Vector3(-79.0, 0, 206.0)}],
		"tower": ["summit", Vector3(20.0, 2.1, 290.0), Vector3(118.0, -10.0, 212.0), 40.0, {"her": Vector3(12.0, 0, 296.0)}],
		"mast": ["summit", Vector3(-86.0, 2.1, 236.0), Vector3(-97.0, 3.4, 245.0), 66.0, {}],
		"arrive": ["summit", Vector3(-35.0, 2.1, 212.0), Vector3(-90.0, 5.0, 214.0), 72.0, {}],
		"scope": ["summit", Vector3(-80.0, 2.1, 212.0), Vector3(-92.0, 4.4, 204.0), 70.0, {}],
		"ride": ["cable", Vector3(12.0, 4.0, 232.0), Vector3(-24.0, 2.0, 212.0), 50.0, {"ride": 180.0}],
		"rope": ["cable", Vector3(90.0, 14.0, 250.0), Vector3(-24.0, 6.0, 212.0), 50.0, {"ride": 300.0}],
	},
	"country": {
		"bridge": ["train", D+Vector3(-60.0, 14.0, 30.0), D+Vector3(0.0, 0.0, -60.0), 56.0, {"from": "launch", "to": "make", "ride": 48.0, "near": "make"}],
		"coast": ["train", D+Vector3(-40.0, 12.0, 50.0), D+Vector3(-10.0, 0.0, -80.0), 56.0, {"from": "trade", "to": "research", "ride": 45.0, "near": "research"}],
		"inland": ["train", D+Vector3(24.0, 8.0, 50.0), D+Vector3(-10.0, 2.0, -80.0), 56.0, {"from": "trade", "to": "research", "ride": 120.0, "near": "research"}],
		"north": ["train", D+Vector3(24.0, 8.0, 50.0), D+Vector3(-10.0, 2.0, -80.0), 56.0, {"from": "research", "to": "terrace", "ride": 70.0, "near": "research"}],
	},
	"station": {
		"hall": ["terrace", Vector3(146.5, 2.2, 192.0), Vector3(148.0, 1.9, 214.0), 60.0, {}],
		"front": ["terrace", Vector3(119.0, 2.1, 196.0), Vector3(142.0, 2.6, 211.0), 55.0, {}],
		"portal": ["terrace", Vector3(134.5, 1.9, 215.5), Vector3(143.0, 2.0, 211.0), 50.0, {}],
		"bench": ["terrace", Vector3(143.6, 1.35, 196.0), Vector3(147.4, .55, 192.6), 45.0, {}],
		"vault": ["terrace", Vector3(149.0, 1.7, 228.0), Vector3(147.0, 5.0, 214.0), 70.0, {}],
		"track": ["terrace", Vector3(149.6, 1.7, 168.8), Vector3(156.0, .2, 163.0), 55.0, {}],
		"outside": ["launch", Vector3(128.0, 9.0, 262.0), Vector3(148.0, 2.0, 216.0), 50.0, {}],
		"viaduct": ["train", D+Vector3(-22.0, 1.0, -30.0), D+Vector3(0.0, -3.0, -90.0), 50.0, {"ride": 60.0}],
		"pier": ["train", D+Vector3(-15.0, -5.0, -56.0), D+Vector3(0.0, -4.5, -74.0), 50.0, {"ride": 60.0}],
		"mouth": ["terrace", Vector3(152.2, 1.7, 258.3), Vector3(153.7, 1.7, 309.0), 24.0, {}],
		"screen": ["terrace", Vector3(149.4, 1.62, 203.2), Vector3(152.6, 1.35, 206.2), 55.0, {}],
		"edge": ["terrace", Vector3(149.9, 1.5, 200.4), Vector3(151.9, .1, 203.0), 48.0, {}],
		"foot": ["terrace", Vector3(146.4, 1.7, 221.0), Vector3(142.2, 4.1, 224.4), 40.0, {}],
		"lining": ["terrace", Vector3(148.6, 1.7, 199.0), Vector3(155.2, 6.2, 203.0), 50.0, {}],
		"map": ["terrace", Vector3(144.6, 1.6, 207.9), Vector3(142.2, 1.2, 206.7), 50.0, {}],
		"kit": ["terrace", Vector3(145.2, 1.6, 219.6), Vector3(142.1, .8, 217.1), 52.0, {}],
		"planter": ["terrace", Vector3(144.9, 1.45, 189.6), Vector3(143.0, .45, 192.4), 50.0, {}],
		"behind": ["terrace", Vector3(171.0, 3.4, 176.0), Vector3(156.0, 3.2, 200.0), 60.0, {}],
		"board": ["launch", Vector3(144.4, 1.9, 212.4), Vector3(148.0, 2.9, 212.0), 40.0, {}],
		"clock": ["launch", Vector3(148.4, 2.0, 192.6), Vector3(147.6, 3.0, 197.0), 34.0, {}],
		"far": ["launch", Vector3(147.0, 1.7, 176.0), Vector3(150.0, 1.9, 205.0), 60.0, {}],
	},
	"room": {
		"terrace": ["terrace", Vector3(-7.4, 2.4, -5.6), Vector3(1.8, .9, 6.5), 60.0, {}],
		"steps": ["terrace", Vector3(-1.2, 1.7, 1.4), Vector3(.6, 1.2, 8.2), 55.0, {}],
		"inside": ["terrace", Vector3(5.3, 2.05, 9.0), Vector3(-3.0, 1.3, 14.4), 62.0, {}],
		"table": ["terrace", Vector3(-2.3, 2.2, 10.0), Vector3(.2, 1.2, 12.7), 48.0, {}],
		"desk": ["terrace", Vector3(-1.4, 1.95, 13.8), Vector3(-4.0, 1.2, 16.4), 48.0, {}],
		"locker": ["terrace", Vector3(-2.7, 1.9, 9.7), Vector3(-6.1, 1.5, 11.9), 48.0, {}],
		"back": ["terrace", Vector3(-7.5, 2.2, 27.0), Vector3(0.0, 1.9, 16.8), 50.0, {}],
		"apron": ["terrace", Vector3(8.2, 1.9, -3.5), Vector3(20.0, .8, 4.0), 60.0, {}],
		"rail": ["terrace", Vector3(-6.3, 1.5, -4.6), Vector3(-9.0, .7, -6.9), 45.0, {}],
		"title": ["terrace", Vector3(-.85, 1.36, -.95), Vector3(.35, 1.17, -4.6), 34.0, {}],
		"chart": ["terrace", Vector3(0.0, 2.998, 11.358), Vector3(0.0, 1.296, 12.5), 46.0, {}],
		"mirror": ["terrace", Vector3(-1.5, 1.5, 11.3), Vector3(-6.4, 1.35, 11.7), 36.0, {}],
		"case": ["terrace", Vector3(.05, 1.25, -1.9), Vector3(1.14, .55, -2.75), 42.0, {}],
		"sea_edge": ["terrace", Vector3(-3.6, 1.5, -4.9), Vector3(-5.4, .55, -7.0), 48.0, {}],
		"planter": ["terrace", Vector3(1.2, 1.5, 4.2), Vector3(3.6, .75, 6.4), 48.0, {}],
		"door": ["terrace", Vector3(.7, 1.75, 6.5), Vector3(-1.3, 1.5, 8.5), 50.0, {}],
		"stand": ["terrace", Vector3(17.2, 2.6, -12.8), Vector3(20.8, .2, -8.0), 58.0, {}],
		"seat": ["terrace", Vector3(2.9, 1.95, 10.4), Vector3(6.2, 1.25, 12.6), 55.0, {}],
		"shelf": ["terrace", Vector3(3.6, 1.95, 13.2), Vector3(6.2, 1.35, 15.0), 48.0, {}],
		"cabinet": ["terrace", Vector3(-3.7, 1.95, 13.6), Vector3(-6.4, 1.35, 14.8), 48.0, {}],
		"desk_b": ["terrace", Vector3(2.0, 1.95, 14.3), Vector3(4.1, 1.15, 16.4), 48.0, {}],
		"stairs": ["terrace", Vector3(13.4, 1.6, -.6), Vector3(15.9, .8, 2.4), 48.0, {}],
		"cart": ["terrace", Vector3(13.6, 1.6, 5.6), Vector3(16.0, .5, 7.8), 48.0, {}],
		"rear": ["terrace", Vector3(7.6, 1.75, 21.0), Vector3(1.2, 1.7, 16.8), 58.0, {}],
		"piers": ["terrace", Vector3(-24.0, 1.2, -22.0), Vector3(2.0, -2.0, -2.0), 45.0, {}],
	},
	"launch": {
		"forecourt": ["launch", Vector3(131.0, 2.1, 213.5), Vector3(90.0, 1.4, 208.0), 58.0, {}],
		"fronts": ["launch", Vector3(104.0, 2.1, 182.5), Vector3(114.0, 2.0, 168.0), 62.0, {}],
		"suits": ["launch", Vector3(131.0, 2.1, 164.5), Vector3(116.0, 1.2, 154.0), 62.0, {"her": Vector3(122.0, 0, 165.0)}],
		"lockers": ["launch", Vector3(119.4, 1.95, 156.3), Vector3(116.5, 1.4, 151.2), 50.0, {"her": Vector3(122.0, 0, 165.0)}],
		"control": ["launch", Vector3(98.0, 2.2, 165.5), Vector3(84.0, 1.4, 153.0), 62.0, {"her": Vector3(97.0, 0, 164.0)}],
		"consoles": ["launch", Vector3(83.2, 1.75, 162.8), Vector3(88.0, 1.0, 158.6), 48.0, {"her": Vector3(97.0, 0, 164.0)}],
		"van": ["launch", Vector3(74.6, 1.9, 190.6), Vector3(67.0, 1.3, 184.0), 48.0, {"her": Vector3(78.0, 0, 219.0)}],
		"beds": ["launch", Vector3(103.4, 1.6, 216.0), Vector3(96.0, .7, 224.0), 50.0, {}],
		"overlook": ["launch", Vector3(79.5, 2.0, 214.5), Vector3(60.0, .6, 210.5), 55.0, {"her": Vector3(78.0, 0, 219.0)}],
		"pad": ["pad-a", Vector3(-14.0, 1.8, -92.0), Vector3(-24.0, 1.2, -86.0), 55.0, {}],
		"bay": ["launch", Vector3(127.6, 2.0, 154.4), Vector3(129.6, 1.4, 151.6), 52.0, {"her": Vector3(122.0, 0, 165.0)}],
		"recliner": ["launch", Vector3(115.4, 1.95, 162.8), Vector3(112.4, .9, 160.0), 52.0, {"her": Vector3(122.0, 0, 165.0)}],
		"fitting": ["launch", Vector3(111.2, 1.95, 153.6), Vector3(113.0, 1.25, 156.0), 52.0, {"her": Vector3(122.0, 0, 165.0)}],
		"operator": ["launch", Vector3(86.9, 1.95, 159.3), Vector3(85.4, 1.2, 157.4), 55.0, {"her": Vector3(97.0, 0, 164.0)}],
		"wall": ["launch", Vector3(90.0, 2.0, 156.6), Vector3(88.6, 2.6, 149.2), 62.0, {"her": Vector3(97.0, 0, 164.0)}],
		"briefing": ["launch", Vector3(77.6, 2.0, 157.6), Vector3(73.6, 1.1, 161.6), 55.0, {"her": Vector3(97.0, 0, 164.0)}],
		"canopy": ["launch", Vector3(125.8, 1.9, 173.6), Vector3(122.4, 2.6, 168.0), 62.0, {}],
		"crew": ["launch", Vector3(61.8, 1.9, 189.0), Vector3(65.2, 1.4, 184.0), 50.0, {"her": Vector3(78.0, 0, 219.0)}],
		"seat": ["launch", Vector3(84.4, 1.9, 217.4), Vector3(81.6, .8, 221.6), 52.0, {"her": Vector3(78.0, 0, 219.0)}],
		"scope": ["launch", Vector3(63.9, 2.0, 216.2), Vector3(60.6, 1.3, 212.4), 52.0, {"her": Vector3(78.0, 0, 219.0)}],
		"trench": ["pad-a", Vector3(-28.6, 1.8, -73.4), Vector3(-33.6, .6, -76.4), 55.0, {}],
		"pad_a": ["pad-a", Vector3(-15.0, 2.0, -84.0), Vector3(2.0, 34.0, 0.0), 78.0, {}],
		"pad_b": ["pad-b", Vector3(-15.0, 2.0, -84.0), Vector3(2.0, 24.0, 0.0), 74.0, {}],
		"pad_c": ["pad-c", Vector3(-15.0, 2.0, -84.0), Vector3(2.0, 34.0, 0.0), 78.0, {}],
		"foot_a": ["pad-a", Vector3(6.0, 2.0, -43.0), Vector3(-2.0, 8.0, 0.0), 60.0, {}],
		"foot_b": ["pad-b", Vector3(6.0, 2.0, -43.0), Vector3(-2.0, 7.0, 0.0), 60.0, {}],
		"foot_c": ["pad-c", Vector3(6.0, 2.0, -43.0), Vector3(-2.0, 10.0, 0.0), 60.0, {}],
		"screens": ["launch", Vector3(85.4, 1.66, 158.35), Vector3(85.4, 1.62, 157.3), 60.0, {"her": Vector3(97.0, 0, 164.0)}],
		"screens_b": ["launch", Vector3(90.65, 1.66, 158.35), Vector3(90.65, 1.62, 157.3), 60.0, {"her": Vector3(97.0, 0, 164.0)}],
		"front": ["launch", Vector3(90.1, 2.3, 154.0), Vector3(90.1, 2.7, 149.2), 78.0, {"her": Vector3(97.0, 0, 164.0)}],
		"board": ["launch", Vector3(62.0, 2.15, 212.6), Vector3(60.7, 1.35, 212.6), 58.0, {"her": Vector3(78.0, 0, 219.0)}],
		"checklist": ["launch", Vector3(116.6, 1.95, 157.3), Vector3(116.6, 1.78, 156.0), 40.0, {"her": Vector3(122.0, 0, 165.0)}],
		"garden": ["launch", Vector3(104.0, 2.1, 131.0), Vector3(104.0, 6.5, 92.0), 66.0, {"her": Vector3(104.0, 0, 134.0)}],
		"garden_row": ["launch", Vector3(108.5, 2.0, 92.0), Vector3(124.0, 3.4, 90.5), 72.0, {"her": Vector3(106.0, 0, 104.0)}],
		"garden_stage": ["launch", Vector3(97.0, 2.0, 92.0), Vector3(82.0, 2.6, 86.0), 66.0, {"her": Vector3(106.0, 0, 104.0)}],
		"garden_lawn": ["launch", Vector3(97.6, 2.0, 119.0), Vector3(82.0, 1.2, 106.0), 62.0, {"her": Vector3(106.0, 0, 104.0)}],
		"garden_sign": ["launch", Vector3(115.4, 2.0, 94.2), Vector3(115.4, 1.3, 96.0), 62.0, {"her": Vector3(106.0, 0, 104.0)}],
		"garden_capsule": ["launch", Vector3(92.4, 2.0, 94.2), Vector3(88.4, 1.9, 99.4), 58.0, {"her": Vector3(106.0, 0, 104.0)}],
		"garden_first": ["launch", Vector3(129.4, 2.0, 90.2), Vector3(127.6, 2.1, 85.4), 58.0, {"her": Vector3(106.0, 0, 104.0)}],
		"garden_up": ["launch", Vector3(104.0, 44.0, 158.0), Vector3(104.0, 0.0, 95.0), 62.0, {"her": Vector3(106.0, 0, 104.0)}],
		"passage": ["launch", Vector3(105.6, 2.1, 172.0), Vector3(103.6, 2.6, 140.0), 60.0, {}],
		"cars": ["launch", Vector3(53.4, 2.1, 174.0), Vector3(41.0, 1.0, 150.0), 66.0, {}],
		"cars_up": ["launch", Vector3(66.0, 34.0, 196.0), Vector3(36.0, 0.0, 156.0), 60.0, {}],
		"junction": ["launch", Vector3(24.0, 2.0, 160.0), Vector3(27.0, 1.2, 190.0), 62.0, {}],
		"shelter": ["launch", Vector3(23.0, 2.0, 156.0), Vector3(33.0, 1.4, 149.0), 60.0, {}],
		"shore": ["launch", Vector3(551.0, -2.9, -551.0), Vector3(600.0, -5.6, -560.0), 60.0, {}],
		"shore_up": ["launch", Vector3(535.0, 24.0, -535.0), Vector3(585.0, -5.2, -600.0), 60.0, {}],
		"shore_long": ["launch", Vector3(300.0, 60.0, -300.0), Vector3(620.0, -5.2, -620.0), 60.0, {}],
		"pad_crew": ["pad-a", Vector3(17.0, 2.0, -80.0), Vector3(30.0, 1.4, -76.0), 62.0, {}],
		"pad_board": ["pad-b", Vector3(-15.0, 2.0, -86.0), Vector3(-9.0, 1.7, -74.0), 58.0, {}],
		"pad_west": ["pad-c", Vector3(-21.0, 2.0, -62.0), Vector3(-34.0, 1.0, -52.0), 62.0, {}],
		"pad_south": ["pad-a", Vector3(20.0, 2.0, -52.0), Vector3(40.0, 3.0, -30.0), 62.0, {}],
		"mirror": ["launch", Vector3(119.6, 1.75, 156.6), Vector3(118.4, 1.35, 151.3), 58.0, {"her": Vector3(118.6, 0, 153.3), "seen": true}],
	},
	# The towns, from points of the map: km east and north of Pad A, and metres over the ground there.
	"town": {
		"oldtown": ["map", Vector3(-15.150, -4.665, 1.9), Vector3(-15.040, -4.610, 5.0), 62.0, {}],
		"square": ["map", Vector3(-15.165, -4.655, 2.2), Vector3(-15.110, -4.625, 3.0), 66.0, {}],
		"roofs": ["map", Vector3(-15.330, -5.020, 90.0), Vector3(-14.700, -4.500, 10.0), 58.0, {}],
		"downtown": ["map", Vector3(-14.420, -4.525, 2.0), Vector3(-14.200, -4.400, 60.0), 74.0, {}],
		"concert": ["map", Vector3(-14.360, -4.330, 14.0), Vector3(-14.420, -4.290, 10.0), 62.0, {}],
		"city": ["map", Vector3(-15.900, -5.500, 260.0), Vector3(-14.300, -4.350, 40.0), 52.0, {}],
		"southbeach": ["map", Vector3(-14.170, -6.990, 1.9), Vector3(-14.060, -7.150, 4.0), 62.0, {}],
		"south_up": ["map", Vector3(-15.150, -7.100, 180.0), Vector3(-14.000, -7.000, 0.0), 56.0, {}],
		"waterline": ["map", Vector3(-14.6085, -7.3075, 1.7), Vector3(-14.660, -7.340, 1.0), 58.0, {}],
		"eastside": ["map", Vector3(-13.330, -4.520, 24.0), Vector3(-13.050, -4.280, 12.0), 60.0, {}],
		"university": ["map", Vector3(-0.880, 6.700, 26.0), Vector3(-0.880, 7.200, 14.0), 62.0, {}],
		"court": ["map", Vector3(-1.030, 7.060, 2.0), Vector3(-1.000, 7.150, 10.0), 70.0, {}],
		"northshore": ["map", Vector3(-1.150, 9.830, 34.0), Vector3(-0.700, 10.050, 0.0), 58.0, {}],
		"research": ["map", Vector3(-7.300, 9.900, 30.0), Vector3(-6.900, 10.300, 0.0), 58.0, {}],
		"museum": ["map", Vector3(-7.960, 0.780, 34.0), Vector3(-8.200, 0.880, 10.0), 62.0, {}],
		"rockets": ["map", Vector3(-8.180, 0.800, 2.0), Vector3(-8.300, 0.890, 34.0), 76.0, {}],
		"power": ["map", Vector3(-16.380, 3.900, 60.0), Vector3(-16.800, 4.120, 20.0), 56.0, {}],
		"wind": ["map", Vector3(-16.300, 0.300, 30.0), Vector3(-16.900, 1.900, 60.0), 58.0, {}],
		"farms": ["map", Vector3(-14.900, 0.000, 70.0), Vector3(-14.000, 0.800, 0.0), 58.0, {}],
		"solar": ["map", Vector3(-6.900, -5.200, 30.0), Vector3(-6.500, -5.450, 0.0), 58.0, {}],
		"village": ["map", Vector3(-5.200, 3.000, 24.0), Vector3(-5.560, 3.200, 0.0), 60.0, {}],
		"jetty": ["map", Vector3(-5.1354, 3.0748, 3.6), Vector3(-5.1001, 3.0787, 1.0), 62.0, {}],
		"pier": ["map", Vector3(-5.1319, 3.0827, 3.2), Vector3(-5.0900, 3.0833, 1.6), 62.0, {}],
		"boats": ["map", Vector3(-5.1152, 3.0795, 3.0), Vector3(-5.1065, 3.0824, 0.6), 60.0, {}],
		"yards": ["map", Vector3(-10.300, -0.250, 60.0), Vector3(-10.740, -0.660, 0.0), 58.0, {}],
		"airport": ["air", Vector3(150.0, 95.0, 480.0), Vector3(-90.0, 0.0, 190.0), 60.0, {}],
		"apron": ["air", Vector3(-70.0, 2.1, 246.0), Vector3(20.0, 9.0, 216.0), 74.0, {}],
		"terminal": ["air", Vector3(112.0, 2.2, 226.0), Vector3(62.0, 6.0, 206.0), 74.0, {}],
		"hall": ["air", Vector3(56.0, 2.1, 214.0), Vector3(20.0, 3.6, 205.0), 74.0, {"her": Vector3(52.0, 0.0, 212.0)}],
		"gate": ["air", Vector3(23.4, 2.2, 256.4), Vector3(8.0, 2.0, 261.4), 62.0, {"her": Vector3(20.6, 0.0, 259.0)}],
		"gate_out": ["air", Vector3(-8.0, 3.4, 246.5), Vector3(2.0, 2.0, 260.5), 68.0, {"her": Vector3(-9.0, 0.0, 251.0)}],
		"air_ramp": ["air", Vector3(1.6, 3.0, 259.4), Vector3(-14.0, 4.2, 259.6), 66.0, {"her": Vector3(-1.6, 0.0, 259.7)}],
		"air_cab": ["air", Vector3(-15.6, 5.1, 259.9), Vector3(-20.0, 4.6, 260.4), 74.0, {"her": Vector3(-18.0, 3.3, 259.2)}],
		"air_stair": ["air", Vector3(-9.0, 2.0, 249.0), Vector3(-17.5, 3.0, 260.0), 66.0, {"her": Vector3(-11.0, 0.0, 255.0)}],
		"splash": ["air", Vector3(-30.0, 1.9, 236.0), Vector3(-34.0, 0.3, 236.6), 52.0, {"her": Vector3(-33.0, 0.0, 236.0)}],
		"engine": ["air", Vector3(-21.6, 2.1, 254.6), Vector3(-25.8, 2.1, 258.4), 52.0, {"her": Vector3(-23.4, 0.0, 257.4)}],
		"engine_back": ["air", Vector3(-36.4, 2.0, 273.0), Vector3(-29.0, 1.9, 269.7), 52.0, {"her": Vector3(-34.0, 0.0, 271.8)}],
		"taxiway": ["air", Vector3(-440.0, 30.0, 180.0), Vector3(-1200.0, 0.0, 420.0), 60.0, {}],
		"stop": ["tram", ["city", 2, 1], [Vector3(6.0, 1.9, 13.0), Vector3(-2.0, 1.4, -3.0)], 66.0, {}],
		"street": ["tram", ["city", 4, 1], [Vector3(1.6, 1.6, 26.0), Vector3(-2.0, 1.6, -8.0)], 66.0, {}],
		"shore": ["tram", ["north", 3, 1], [Vector3(7.0, 2.4, 16.0), Vector3(-2.0, 1.4, 0.0)], 62.0, {}],
		"lakeside": ["tram", ["lake", 1, 1], [Vector3(9.0, 3.4, 20.0), Vector3(-2.0, 1.4, 0.0)], 62.0, {}],
		"campus": ["tram", ["north", 0, 1], [Vector3(9.0, 3.4, 20.0), Vector3(-2.0, 1.4, 0.0)], 62.0, {}],
		"loop_end": ["tram", ["city", 0, 1], [Vector3(6.0, 34.0, 44.0), Vector3(4.0, 0.0, 26.0)], 66.0, {}],
		"bend": ["bend", ["city", 98, 1], [Vector3(20.0, 9.0, 4.0), Vector3(0.0, 1.0, 0.0)], 60.0, {}],
		"bend_top": ["bend", ["lake", 6752, 1], [Vector3(2.0, 34.0, 3.0), Vector3(0.0, 0.0, 0.0)], 60.0, {}],
		"bend_joint": ["bend", ["lake", 6752, 1], [Vector3(7.0, 2.6, 2.0), Vector3(0.0, 1.5, -7.0)], 56.0, {}],
		"bend_in": ["bend", ["lake", 6752, 1], [Vector3(0.0, 2.0, 3.5), Vector3(0.0, 1.5, -9.0)], 72.0, {}],
		"ride_sit": ["bend", ["lake", 6500, 1], [Vector3(0.0, 2.0, 3.5), Vector3(0.0, 1.5, -9.0)], 72.0, {"tram": {"z": -.4, "turn": 1.2, "sits": true}}],
		"ride_sit_end": ["bend", ["lake", 6752, 1], [Vector3(0.0, 2.0, 3.5), Vector3(0.0, 1.5, -9.0)], 72.0, {"tram": {"z": 10.4, "turn": -1.2, "sits": true}}],
		"ride_out": ["bend", ["lake", 6752, 1], [Vector3(0.0, 2.0, 3.5), Vector3(0.0, 1.5, -9.0)], 72.0, {"tram": {"z": 0.0, "out": true}}],
		"ride_out_city": ["bend", ["city", 3240, 1], [Vector3(0.0, 2.0, 3.5), Vector3(0.0, 1.5, -9.0)], 72.0, {"tram": {"z": 0.0, "sits": true, "out": true}}],
		"ride_stand": ["bend", ["lake", 6752, 1], [Vector3(0.0, 2.0, 3.5), Vector3(0.0, 1.5, -9.0)], 72.0, {"tram": {"z": -7.6, "turn": 2.9}}],
		"aboard": ["tram", ["city", 4, 1], [Vector3(-1.9, 2.0, -11.0), Vector3(-1.9, 1.6, 4.0)], 76.0, {}],
		"bridge": ["trade", Vector3(196.0, 7.0, 296.0), Vector3(158.0, 3.0, 262.0), 66.0, {}],
	},
	# One building of a quarter, from its own metres: [quarter, model, which one from the middle out], x along its street and z out
	# to it, from the middle of its front.
	"lot": {
		"shophouse": ["lot", ["oldtown", "shop_3", 3], [Vector3(4.6, 1.65, 8.4), Vector3(-1.6, 3.7, -1.0)], 66.0, {}],
		"arcade": ["lot", ["oldtown", "shop_3", 3], [Vector3(5.0, 1.62, -1.2), Vector3(-6.0, 1.7, -1.5)], 66.0, {}],
		"shopfront": ["lot", ["oldtown", "shop_3", 3], [Vector3(0.9, 1.6, 0.7), Vector3(-0.3, 1.5, -3.0)], 62.0, {}],
		"oldstreet": ["lot", ["oldtown", "shop_4", 2], [Vector3(16.0, 1.7, 7.6), Vector3(-30.0, 5.0, 4.0)], 60.0, {}],
		"terrace": ["lot", ["southbeach", "town_a", 4], [Vector3(6.4, 1.65, 9.6), Vector3(-1.4, 4.2, -1.0)], 66.0, {}],
		"door": ["lot", ["southbeach", "town_a", 4], [Vector3(0.6, 1.62, 3.6), Vector3(-1.7, 1.7, 0.0)], 56.0, {}],
		"gable": ["lot", ["southbeach", "town_b", 4], [Vector3(-6.0, 1.65, 11.0), Vector3(1.0, 6.0, -1.0)], 66.0, {}],
		"mansard": ["lot", ["shore", "town_c", 2], [Vector3(7.0, 1.65, 11.0), Vector3(-1.0, 6.4, -1.0)], 66.0, {}],
		"semi": ["lot", ["southbeach", "semi", 2], [Vector3(9.0, 1.65, 12.0), Vector3(-1.0, 3.6, -1.0)], 62.0, {}],
		"villa": ["lot", ["northbeach", "villa", 1], [Vector3(8.0, 1.65, 11.0), Vector3(-0.6, 3.0, -1.0)], 62.0, {}],
		"cottage": ["lot", ["baywick", "cottage", 1], [Vector3(7.0, 1.65, 9.0), Vector3(-0.6, 2.4, -1.0)], 62.0, {}],
		"farm": ["lot", ["farms", "farmhouse", 0], [Vector3(6.0, 1.75, 14.0), Vector3(-4.0, 3.4, -14.0)], 70.0, {}],
		"flats": ["lot", ["eastside", "flats_5", 1], [Vector3(16.0, 1.65, 17.0), Vector3(-3.0, 6.0, -1.0)], 68.0, {}],
		"flats_foot": ["lot", ["eastside", "flats_5", 1], [Vector3(7.0, 1.65, 6.4), Vector3(-4.0, 2.2, 0.0)], 66.0, {}],
		"point": ["lot", ["eastside", "flats_12", 0], [Vector3(20.0, 1.65, 26.0), Vector3(0.0, 16.0, -6.0)], 72.0, {}],
		"office": ["lot", ["downtown", "mid_10", 2], [Vector3(16.0, 1.65, 17.0), Vector3(-6.0, 7.0, -2.0)], 72.0, {}],
		"lobby": ["lot", ["downtown", "mid_10", 2], [Vector3(6.0, 1.65, 6.4), Vector3(-5.0, 2.2, -2.0)], 66.0, {}],
		"tower": ["lot", ["downtown", "tower_c", 0], [Vector3(20.0, 1.7, 22.0), Vector3(-2.0, 36.0, -18.0)], 80.0, {}],
		"tower_foot": ["lot", ["downtown", "tower_a", 0], [Vector3(12.0, 1.65, 9.0), Vector3(-6.0, 3.6, 0.0)], 68.0, {}],
		"skyline": ["lot", ["downtown", "tower_d", 0], [Vector3(-260.0, 40.0, 420.0), Vector3(10.0, 80.0, -40.0)], 58.0, {}],
		"hotel": ["lot", ["downtown", "hotel", 0], [Vector3(30.0, 1.7, 26.0), Vector3(-10.0, 14.0, -20.0)], 74.0, {}],
		"concert": ["lot", ["downtown", "concert", 0], [Vector3(38.0, 1.7, 26.0), Vector3(-6.0, 12.0, -30.0)], 74.0, {}],
		"hospital": ["lot", ["eastside", "hospital", 0], [Vector3(30.0, 1.7, 20.0), Vector3(-4.0, 9.0, -30.0)], 74.0, {}],
		"market": ["lot", ["oldtown", "market", 0], [Vector3(12.0, 1.65, 7.0), Vector3(-4.0, 2.0, -9.0)], 70.0, {}],
		"stalls": ["lot", ["oldtown", "market", 0], [Vector3(3.4, 1.62, -8.8), Vector3(-9.0, 1.1, -12.0)], 66.0, {}],
		"bench": ["lot", ["oldtown", "bench", 0], [Vector3(1.6, 1.4, 2.4), Vector3(0.0, 0.4, -0.3)], 56.0, {}],
		"fountain": ["lot", ["oldtown", "fountain", 0], [Vector3(8.0, 1.65, 6.0), Vector3(0.0, 1.2, -6.0)], 60.0, {}],
		"bandstand": ["lot", ["downtown", "bandstand", 0], [Vector3(9.0, 1.65, 9.0), Vector3(0.0, 2.2, -4.5)], 60.0, {}],
		"school": ["lot", ["southbeach", "school", 0], [Vector3(24.0, 1.7, 9.0), Vector3(-6.0, 4.0, -30.0)], 72.0, {}],
		"clinic": ["lot", ["shore", "clinic", 0], [Vector3(20.0, 1.7, 9.0), Vector3(-6.0, 3.0, -14.0)], 72.0, {}],
		"quad": ["lot", ["university", "quad", 0], [Vector3(12.0, 1.65, 12.0), Vector3(-4.0, 7.0, 0.0)], 74.0, {}],
		"court": ["lot", ["university", "quad", 0], [Vector3(20.0, 1.65, -24.0), Vector3(-20.0, 6.0, -70.0)], 74.0, {}],
		"hall": ["lot", ["university", "great_hall", 0], [Vector3(30.0, 1.7, -6.0), Vector3(0.0, 14.0, -44.0)], 76.0, {}],
		"library": ["lot", ["university", "library", 0], [Vector3(16.0, 1.7, 4.0), Vector3(-6.0, 9.0, -24.0)], 74.0, {}],
		"union": ["lot", ["university", "union", 0], [Vector3(20.0, 1.7, -4.0), Vector3(-10.0, 5.0, -30.0)], 74.0, {}],
		"lab": ["lot", ["research", "lab_a", 0], [Vector3(20.0, 1.7, 13.0), Vector3(-10.0, 5.0, -2.0)], 72.0, {}],
		"shed": ["lot", ["research", "works", 0], [Vector3(16.0, 1.7, 13.0), Vector3(-6.0, 3.6, -2.0)], 72.0, {}],
		"museum_in": ["lot", ["museum", "museum", 0], [Vector3(-46.0, 1.7, -24.0), Vector3(-58.0, 5.0, -90.0)], 76.0, {}],
		"museum_front": ["lot", ["museum", "museum", 0], [Vector3(-20.0, 1.7, 14.0), Vector3(-50.0, 10.0, -20.0)], 76.0, {}],
		"garden": ["lot", ["museum", "museum", 0], [Vector3(-90.0, 1.7, -140.0), Vector3(-40.0, 24.0, -200.0)], 80.0, {}],
		"moonyard": ["lot", ["moonyard", "moon", 0], [Vector3(-44.0, 1.7, -138.0), Vector3(-62.0, 3.0, -152.0)], 66.0, {}],
		"marsyard": ["lot", ["marsyard", "mars", 0], [Vector3(-30.0, 1.7, -108.0), Vector3(-60.0, 4.0, -150.0)], 70.0, {}],
		"reactor": ["lot", ["power", "power", 0], [Vector3(10.0, 1.8, 12.0), Vector3(-40.0, 22.0, -200.0)], 72.0, {}],
		"switchyard": ["lot", ["power", "power", 0], [Vector3(-60.0, 1.8, -104.0), Vector3(-90.0, 8.0, -160.0)], 72.0, {}],
	},
	"scenery": {
		"green": ["terrace", Vector3(-1.6, 2.0, 22.0), Vector3(2.0, 1.6, 60.0), 55.0, {}],
		"trees": ["terrace", Vector3(-6.0, 1.7, 44.0), Vector3(6.0, 3.0, 58.0), 60.0, {}],
		"lawn": ["terrace", Vector3(-4.8, .9, 31.0), Vector3(-9.0, .4, 38.0), 50.0, {}],
		"path": ["terrace", Vector3(1.4, 1.2, 74.0), Vector3(-1.4, .4, 79.0), 50.0, {}],
		"sphere": ["terrace", Vector3(-5.4, 2.0, 113.5), Vector3(0.0, 2.4, 122.0), 50.0, {}],
		"hedge": ["terrace", Vector3(-39.0, 1.8, 90.0), Vector3(-44.0, .9, 97.0), 52.0, {}],
		"hills": ["terrace", Vector3(-38.0, 2.6, 60.0), Vector3(-120.0, 12.0, 150.0), 55.0, {}],
		"shore": ["terrace", Vector3(-8.4, 1.9, -6.4), Vector3(-60.0, -4.0, -24.0), 55.0, {}],
		"aerial": ["terrace", Vector3(-60.0, 46.0, -70.0), Vector3(60.0, 0.0, 140.0), 55.0, {}],
		"sea": ["terrace", Vector3(0.0, 1.9, -6.6), Vector3(60.0, -3.0, -120.0), 60.0, {}],
		"island": ["train", D+Vector3(-60.0, 18.0, 40.0), D+Vector3(60.0, -6.0, -200.0), 55.0, {"ride": 74.0}],
		"crown": ["terrace", Vector3(-4.2, 1.6, 40.5), Vector3(-8.0, 3.9, 45.5), 60.0, {}],
		"post": ["terrace", Vector3(-1.9, 1.7, 34.9), Vector3(-3.7, 1.75, 37.0), 62.0, {}],
		"kerb": ["terrace", Vector3(1.7, 1.25, 50.4), Vector3(3.5, .2, 52.6), 50.0, {}],
		"band": ["terrace", Vector3(-1.9, 1.75, 118.6), Vector3(-.1, 1.15, 120.8), 60.0, {}],
		"surf": ["terrace", Vector3(-8.3, 1.75, -5.9), Vector3(-17.0, -5.0, -13.0), 55.0, {}],
		"dome": ["terrace", Vector3(-8.0, 2.2, -3.0), Vector3(-98.0, 13.0, -40.0), 14.0, {}],
		"islet": ["terrace", Vector3(8.0, 2.2, -12.0), Vector3(262.0, 34.0, -344.0), 16.0, {}],
		"country": ["launch", Vector3(62.0, 2.0, 236.0), Vector3(-200.0, 4.0, 420.0), 55.0, {}],
	},
}

var main: Node
var ex: Expedition
var args := {}
var rows := []
var _last := ""

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if "=" in a: args[a.get_slice("=", 0)] = a.trim_prefix(a.get_slice("=", 0)+"=")
	if DisplayServer.get_name() == "headless" or not args.has("shots"):
		printerr("CAMPUSSHOTS FAILED: needs a window and shots=/absolute/directory")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(args.shots)
	get_window().size = SIZE
	PlanetMaps.synchronous = true
	main = load("res://main.tscn").instantiate()
	add_child(main)
	main.set_process(false)
	for i in 3: await get_tree().process_frame
	if args.has("quality"): main.set_render_quality(args.quality)
	if args.has("lighting"): main.set_lighting_quality(args.lighting)
	ex = main.expedition
	main._start("expedition", true)
	while ex.building or ex.campus == null: await get_tree().process_frame
	if args.get("load", "0") == "1": await _brought_in()
	if args.has("shown"): TownView.shown = float(args.shown)
	if args.has("at"):
		var rows_: PackedStringArray = str(args.at).split("|")
		for i in rows_.size():
			var told := rows_[i].split(";")
			var which := told[0].split(",")
			var point := func(k: int) -> Vector3: return str_to_var("Vector3(%s)" % told[k])
			var row := ["lot", [which[0], which[1], int(which[2])], [point.call(1), point.call(2)], float(told[3]), {}]
			for sky: String in str(args.get("skies", "")).split(","): await take_row("lot", "%s%d" % [args.get("name", which[1]), i], row, sky)
	var areas: Array = [] if args.has("at") else Array(args.area.split(",")) if args.has("area") else VIEWS.keys()
	var only: Array = Array(args.view.split(",")) if args.has("view") else []
	for area: String in areas:
		for view: String in VIEWS.get(area, {}):
			if not only.is_empty() and view not in only: continue
			for sky: String in str(args.get("skies", "")).split(","): await take(area, view, sky)
	if args.get("perf", "0") == "1":
		var file := FileAccess.open(str(args.shots).path_join("perf.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify({"quality": main.render_quality, "lighting": main.lighting_quality, "rows": rows}, "\t"))
		file.close()
	main.quit_to_start()
	print("CAMPUSSHOTS DONE views=%d" % rows.size())
	get_tree().quit(0 if rows.size() > 0 else 1)

func tried() -> void:
	# lent=1 has the parked cars about the eye taken over, as they are when she walks there. She is elsewhere, and gave them back.
	if args.has("lent"):
		var eye: Vector3 = ex.campus._frame*main.pipe.model_cam.position
		for i in 6: ex.campus.cars.lend(eye)
		for town: TownView in ex.campus.towns: town.tend(eye)
		ex.campus.cars.attend(0.0, eye)
	for key: String in args:
		var part := key.split(".")
		if part[0] == "shader": ex.campus.finishes[part[1]].shader = load("res://shaders/expedition/%s.gdshader" % args[key])
		if part[0] not in ["env", "finish"]: continue
		var value: Variant = str_to_var(args[key])
		if value == null: value = Color(args[key])
		if part[0] == "env": ex.campus.env.set(part[1], value)
		elif part[0] == "finish": ex.campus.finishes[part[1]].set_shader_parameter(part[2], value)

func take(area: String, view: String, sky := "") -> void:
	await take_row(area, view, VIEWS[area][view], sky)

func take_row(area: String, view: String, row: Array, sky: String) -> void:
	var place: String = row[0]
	var options: Dictionary = row[4]
	if place == "tram":
		var line := Trams.line(row[1][0])
		var t := 0
		while Trams.standing(line, 0, t) != row[1][1] or line.at(0, t).side != row[1][2]: t += 1
		ex.clock = t+6.0
		var stand := Trams.platform(line, row[1][1], row[1][2])
		await _on_map(area, view, [place, stand*(row[2][0] as Vector3), stand*(row[2][1] as Vector3), row[3]], sky)
		return
	if place == "bend":
		var line := Trams.line(row[1][0])
		var t := 0.0
		while line.at(0, t).side != row[1][2] or absf(line.at(0, t).s-float(row[1][1])) > 1.5: t += .1
		ex.clock = t-.25
		var on := line.tram(0, t)
		await _on_map(area, view, ["tram", on*(row[2][0] as Vector3), on*(row[2][1] as Vector3), row[3]]+([{"tram": (row[4].tram as Dictionary).merged({"line": line})}] if row[4].has("tram") else []), sky)
		return
	if place == "lot":
		var pose := _lot(row[1])
		await _on_map(area, view, ["tram", pose*(row[2][0] as Vector3), pose*(row[2][1] as Vector3), row[3]], sky)
		return
	if place == "map":
		await _on_map(area, view, row, sky)
		return
	var stop: String = options.get("near", {"train": "launch", "cable": "summit"}.get(place, place))
	if place != "terrace" or area == "academy":
		ex._build_around(stop)
		while not ex.campus._due.is_empty() or ex.campus._raising != null: ex.campus.attend(true)
	await take_laid(area, view, row, sky)

# The camera beside somebody who does what is asked for: its place and what it looks at are in their metres, facing +z.
func _find(row: Array) -> Array:
	var n := int(args.get("nth", "0"))
	for p in ex.campus.crowds[0].parties.values():
		for b in p.bodies:
			if not b.shown or b.clip != row[4].folk: continue
			if n > 0:
				n -= 1
				continue
			var on := Transform3D(Basis(Vector3.UP, b.yaw), Vector3(b.at.x, Crescent.LEVEL, b.at.y))
			if row[4].has("beside"):
				ex.motion.stand(on*(row[4].beside as Vector3), b.yaw)
				ex.she.sample(ex.motion)
			return [row[0], on*(row[1] as Vector3), on*(row[2] as Vector3), row[3], row[4]]
	return row

func take_laid(area: String, view: String, row: Array, sky: String) -> void:
	var place: String = row[0]
	var options: Dictionary = row[4]
	ex.trip = null
	ex.outside = false
	ex.she.show_head(true)
	ex.campus.cars.clear()
	ex.at = Expedition.At.FOOT
	if place == "train":
		ex._go_to("train")
		ex.trip = Expedition.Trip.new(options.get("from", "terrace"), options.get("to", "launch"), float(options.ride))
	elif place == "cable":
		ex._go_to("cable")
		ex.trip = Expedition.Trip.new("research", "summit", float(options.ride))
	elif place != "road": ex._go_to(place)
	ex.motion.move_to(ex.ground)
	ex._doors_of_train()
	# Out of the picture, but somewhere she can stand.
	ex.motion.stand(options.get("her", {"terrace": Vector3(-3.0, 0, -3.0), "launch": Vector3(136.0, 0, 250.0), "train": D+Vector3(0.0, 0, 11.6), "cable": Gondola.CAB+Vector3(1.0, 0, 0.0), "summit": Vector3(-50.0, 0, 212.0)}.get(place, Vector3(20.0, 0, -50.0) if place.begins_with("pad") else Vector3(134.0, 0, 200.0))), 0.0)
	# Or every screen but the first view's is still black.
	ex.campus.screens._since = Screens.BEAT
	if sky != "": ex.campus.skies.ask(sky.get_slice(":", 0), sky.get_slice(":", 1) if ":" in sky else "natural")
	if options.has("town"): _town_car(options.town)
	if options.has("drive"): _drive(options)
	if options.has("tram"): _aboard(options.tram)
	# Time stands still for the picture, so the screens near her must be due a look now.
	ex.campus.screens._since = Screens.BEAT
	ex.veil = 0.0
	ex.fading = 0.0
	ex.panel.visible = false
	var cam: Camera3D = main.pipe.model_cam
	# The rooms' probes take some fifty frames to fill in all their levels.
	for i in 24 if place == _last else 90:
		main.animate(0.0 if i > 2 else 1.0/60.0)
		# What a camera took is on its screen a look later.
		if i in [5, 9]: ex.campus.screens.advance(1.0, ex.motion.pos)
		for crowd in ex.campus.crowds:
			crowd.open = args.get("people", "1") == "1"
			if i in [4, 6]: crowd.settle()
		if i==8 and options.has("folk"): row = _find(row)
		if not options.has("drive") and not options.has("tram"):
			ex.she.visible = options.has("seen")
			aim(cam, row)
		tried()
		main.pipe.prepare_frame(null, main.state.time)
		await get_tree().process_frame
		RenderingServer.force_draw(false)
	_last = place
	get_viewport().get_texture().get_image().save_png(str(args.shots).path_join("%s-%s%s.png" % [area, view, "" if sky == "" else "-"+sky.replace(":", "-")]))
	var out := {"view": area+"-"+view+("" if sky == "" else "-"+sky.replace(":", "-")), "draws": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)}
	if args.get("perf", "0") == "1": out.merge(timed())
	rows.append(out)
	print("CAMPUSSHOTS ", out)
	if args.get("lod", "0") == "1": _otherwise(out.view)

# What a frame takes now. macOS holds a presented window to the display's rate, so draw without presenting and end each batch by
# reading the picture back, which waits for the GPU.
func timed(batches := 7) -> Dictionary:
	var spent := []
	for batch in batches:
		var t := Time.get_ticks_usec()
		for i in BATCH:
			main.pipe.prepare_frame(null, main.state.time)
			RenderingServer.force_draw(false)
		main.pipe.model_vp.get_texture().get_image()
		if batch > 0: spent.append((Time.get_ticks_usec()-t)/1000.0/BATCH)
	spent.sort()
	return {"ms": snappedf(spent[spent.size()/2], .001), "spread": snappedf(spent[-1]-spent[0], .001)}

# The same view with the towns drawn in other ways: none of them, all as they are from near by, all as boxes, and at each of the
# distances the settings offer. Each is timed next to the usual way, since a machine that warms up slows down.
func _otherwise(view: String) -> void:
	var towns: Array = ex.campus.towns
	var parts := func(name_: String) -> Array: return towns.reduce(func(all: Array, t: TownView) -> Array: return all+t.get_children().filter(func(n: Node) -> bool: return n is GeometryInstance3D and n.get_meta("part", "Tree") == name_), [])
	var swell: Variant = ex.campus.island.sea.material_override.get_shader_parameter("open_")
	var shade: float = ex.campus.sun.directional_shadow_max_distance
	var usual := func() -> void:
		TownView.detail = 1.0
		TownView.shown = -1.0
		TownView.modelled = true
		ex.campus.sun.directional_shadow_max_distance = shade
		ex.campus.island.sea.material_override.set_shader_parameter("open_", swell)
		ex.campus._settle()
		for t: TownView in towns:
			t.visible = true
			for n in t.get_children(): if n is GeometryInstance3D: n.visible = true
			t.stretch()
			t.tend(ex.campus._frame*main.pipe.model_cam.position)
	var ways := {
		"no near models": func() -> void:
			TownView.modelled = false
			for t: TownView in towns:
				t.stretch()
				t.tend(ex.campus._frame*main.pipe.model_cam.position),
		"no towns": func() -> void: for t: TownView in towns: t.visible = false,
		"buildings whole at any distance": func() -> void:
			TownView.shown = 0.0
			for t: TownView in towns: t.tend(ex.campus._frame*main.pipe.model_cam.position),
		"boxes only": func() -> void:
			TownView.shown = 1.0
			for t: TownView in towns: t.tend(ex.campus._frame*main.pipe.model_cam.position),
		"no trees": func() -> void: for n: GeometryInstance3D in parts.call("Leaves")+parts.call("Tree"): n.visible = false,
		"half as far": func() -> void:
			TownView.detail = .5
			for t: TownView in towns: t.stretch(),
		"twice as far": func() -> void:
			TownView.detail = 2.0
			for t: TownView in towns: t.stretch(),
		"boxes to 5 km": func() -> void: for n: GeometryInstance3D in parts.call("Far"): n.visibility_range_end = 5000.0,
		"other places as outlines": _places_to.bind(0.0),
		"places to 1.2 km": _places_to.bind(1200.0),
		"every place whole": _places_to.bind(1e6),
		"no breakers": func() -> void: ex.campus.island.sea.material_override.set_shader_parameter("open_", null),
		"shadows to 140 m": func() -> void: ex.campus.sun.directional_shadow_max_distance = 140.0,
	}
	for name_: String in ways:
		if args.has("way") and name_ not in str(args.way).split(","): continue
		usual.call()
		var before: Dictionary = timed(4)
		ways[name_].call()
		var with: Dictionary = timed(4)
		print("CAMPUSLOD ", {"view": view, "way": name_, "usual": before.ms, "ms": with.ms, "saves": snappedf(before.ms-with.ms, .01), "draws": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), "primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)})
	usual.call()

# Where the so-many-th building of a kind stands in a quarter, counted from its middle.
func _lot(which: Array) -> Transform3D:
	var towns := Towns.held()
	for q in towns.quarters:
		if q.id != which[0]: continue
		var found := []
		for cell: Vector2i in q.ground:
			for lot in towns.lots(q, cell)+towns.things(q, cell):
				if lot.id == which[1]: found.append([snappedf(lot.at.length(), .1), lot.at.x, lot.pose(q)])
		found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
		return found[mini(which[2], found.size()-1)][2]
	return Transform3D.IDENTITY

func _places_to(reach: float) -> void:
	var campus: Campus = ex.campus
	for key: String in campus.areas: campus.areas[key].visible = key == campus.place or campus.areas[key].position.distance_to(campus.eye) < reach
	for far: Dictionary in [campus.island.far_pads, campus.island.far_areas]:
		for key: String in far: far[key].visible = not campus.areas.has(key) or not campus.areas[key].visible

# How long all of it takes to bring in while she could be walking, and what of that holds up a frame.
func _brought_in() -> void:
	var began := Time.get_ticks_usec()
	var held := {}
	var holds := {}
	var last := Performance.get_monitor(Performance.MEMORY_STATIC)
	if args.get("towns", "1") == "0": ex.campus._due = ex.campus._due.filter(func(id: String) -> bool: return not id.begins_with(Campus.TOWN) and not id.begins_with(Campus.TRAMS) and id != Campus.STREETS)
	var count: int = ex.campus._due.size()
	var before := [Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED), Performance.get_monitor(Performance.MEMORY_STATIC)]
	while not ex.campus._due.is_empty() or ex.campus._raising != null:
		var id: String = ex.campus._raising.id if ex.campus._raising != null else ex.campus._due[0]
		var t := Time.get_ticks_usec()
		ex.campus.attend()
		held[id] = maxf(held.get(id, 0.0), (Time.get_ticks_usec()-t)/1000.0)
		var now := Performance.get_monitor(Performance.MEMORY_STATIC)
		holds[id] = holds.get(id, 0.0)+(now-last)/1048576.0
		last = now
		await get_tree().process_frame
	var large := holds.keys()
	large.sort_custom(func(a: String, b: String) -> bool: return holds[a] > holds[b])
	var slow := held.keys()
	slow.sort_custom(func(a: String, b: String) -> bool: return held[a] > held[b])
	print("CAMPUSLOAD ", {"pieces": count, "places": ex.campus.areas.keys(), "seconds": snappedf((Time.get_ticks_usec()-began)/1e6, .01), "slowest ms": slow.slice(0, 8).map(func(k: String) -> String: return "%s %.1f" % [k, held[k]]),
		"largest MB": large.slice(0, 8).map(func(k: String) -> String: return "%s %.1f" % [k, holds[k]]), "video MB": snappedf((Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)-before[0])/1048576.0, .1), "memory MB": snappedf((Performance.get_monitor(Performance.MEMORY_STATIC)-before[1])/1048576.0, .1), "all video MB": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.0, 1.0)})

# From one point of the map toward another, standing in the open country under it.
func _on_map(area: String, view: String, row: Array, sky: String) -> void:
	var on := func(p: Vector3) -> Vector3:
		if row[0] == "tram": return p
		var at := Crescent.at(p.x, p.y)
		at.y = maxf(Country.held().at(Vector2(at.x, at.z)), Crescent.WATER)+p.z
		return at
	var eye: Vector3 = on.call(row[1])
	ex.trip = null
	ex._round_about(eye)
	# She stands in the open near by, on nobody's own ground, or she would take the view into it with her.
	var her := eye
	for k in 200:
		her = eye+Vector3(cos(k*2.4), 0.0, sin(k*2.4))*k*12.0
		if ex.campus.area_at(her) == "" and Wayside.dry(her) and Towns.held().clear(Vector2(her.x, her.z)) > 1.0: break
	ex._lay_road(her)
	while not ex.campus._due.is_empty() or ex.campus._raising != null: ex.campus.attend(true)
	var into := ex.campus._frame.affine_inverse()
	var laid := ["road", into*eye, into*(on.call(row[2]) as Vector3), row[3], {"her": Vector3.ZERO, "near": ""}]
	if row.size() > 4: laid[4].merge(row[4])
	await take_laid(area, view, laid, sky)

# In a tram, `z` along it, sitting if `sits` and seen by the outside view if `out`.
func _aboard(how: Dictionary) -> void:
	ex._on_tram(how.line, 0)
	ex.motion.stand(Vector3(0, Trams.FLOOR, how.z), how.get("turn", 0.0))
	ex.yaw = how.get("turn", 0.0)
	ex._ride_tram()
	while not ex.campus._due.is_empty() or ex.campus._raising != null: ex.campus.attend(true)
	if how.get("sits", false): ex._rest(ex.near())
	if how.get("out", false): ex._look_from(true)
	if how.has("aim"): ex.aim = how.aim

# One of the kinds that stand in the towns, in the place of the campus's own at the stop.
func _town_car(kind: String) -> void:
	var cars := ex.campus.cars
	var bay: Motorcar = cars.cars["make:3"]
	var car := Motorcar.new("town:0:0:0", kind, bay.at, bay.yaw)
	cars._drop("make:3")
	car.settle(ex.campus.ground_at)
	cars.cars[car.id] = car

func _drive(options: Dictionary) -> void:
	ex._take_wheel(options.drive)
	var car := ex.campus.cars.driven
	var stand := Crescent.stand("make" if options.has("town") else options.drive.get_slice(":", 0)).origin
	var at := Roads.held().pose(Roads.held().nearest(Vector2(stand.x, stand.z))+options.road, 1.8)
	car.at = at.origin
	car.yaw = at.basis.get_euler().y
	car.settle(ex.campus.ground_at)
	car.steer = options.get("helm", 0.0)
	ex._trail = car.yaw+PI
	ex._follow_car(0.0)
	while not ex.campus._due.is_empty() or ex.campus._raising != null: ex.campus.attend(true)
	ex._face_road(not options.get("eyes", false))
	ex.aim = options.get("aim", Vector2.ZERO)

func aim(cam: Camera3D, row: Array) -> void:
	if row[4].has("about"):
		var pose := ex.campus._frame.affine_inverse()*(ex.campus.cars.cars[row[4].about] as Motorcar).pose()
		cam.position = pose*(row[1] as Vector3)
		cam.look_at(pose*(row[2] as Vector3))
		cam.fov = row[3]
		return
	cam.position = row[1]
	cam.near = .05
	cam.look_at(row[2])
	cam.fov = row[3]
