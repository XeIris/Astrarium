class_name SiteRelief
extends RefCounted

# The ground of a site that has no surveyed tile: a reconstruction, not a survey. Published
# summits and spot heights come out exact; valley floors, saddles and the slopes between are
# estimated, and the finest detail is noise cut by a drainage model. Method, sources and which
# numbers are estimates: docs/physics/observatory.md#reconstructed-ground.

const EARTH_R := 6371008.8
const WGS_A := 6378137.0
const WGS_E2 := 0.00669437999

# Degrees north and east, metres above sea level.
# summits: published points, met exactly. Every other list is an estimate of the ground between.
# ridges: crests through summits (by name) or [lat, lon, m]. valleys: floors, downhill.
# plains: [lat, lon, m, radius m]. domes: [summit, foot radius m, foot m, power, crater radius m, crater depth m].
# rough: relief of the noise per unit slope. erode: stream cutting. flat: the noise on level ground, m.
const DATA := {
	"lascampanas": {
		"rough": 0.1, "erode": 0.05, "round": 110.0, "flat": 8.0, "outer": true, "near": [251, 2500.0],
		"summits": {"Manqui": [-29.0144, -70.6930, 2400.0], "Alcaíno": [-29.0285, -70.6863, 2410.0], "Las Campanas": [-29.0482, -70.6831, 2551.0],
			"La Silla": [-29.2567, -70.7377, 2400.0], "El Toro": [-29.148, -69.80, 6168.0], "El Potro": [-28.38, -69.60, 5879.0]},
		"ridges": [
			[[-28.985, -70.712, 2060.0], [-29.0074, -70.7040, 2275.0], [-29.0120, -70.7002, 2282.0], [-29.0138, -70.6962, 2262.0], "Manqui", "Alcaíno", "Las Campanas", [-29.075, -70.678, 2280.0], [-29.110, -70.690, 2050.0]],
			[[-29.0547, -70.7383, 2060.0], [-29.0805, -70.7364, 2080.0], [-29.0844, -70.7159, 2120.0], [-29.0896, -70.6905, 2180.0]],
			[[-29.0040, -70.6430, 2250.0], [-29.0409, -70.6419, 2420.0], [-29.0526, -70.6461, 2440.0], [-29.0713, -70.6349, 2480.0]],
			[[-29.0369, -70.6120, 2750.0], [-29.0463, -70.6001, 2850.0], [-29.0515, -70.5668, 3050.0], [-29.0444, -70.5525, 3120.0], [-29.0161, -70.5156, 3250.0], [-29.0006, -70.5330, 3150.0]],
			[[-29.0043, -70.6071, 2620.0], [-29.0120, -70.5872, 2760.0], [-29.0444, -70.5525, 3120.0]],
		],
		"valleys": [
			[[-29.045, -70.716, 1950.0], [-29.020, -70.728, 1800.0], [-28.985, -70.742, 1620.0], [-28.93, -70.77, 1400.0]],
			[[-29.062, -70.662, 2060.0], [-29.030, -70.665, 1930.0], [-28.990, -70.672, 1760.0], [-28.93, -70.70, 1520.0]],
			[[-29.120, -70.725, 1700.0], [-29.10, -70.78, 1480.0], [-29.08, -70.88, 1150.0]],
			[[-29.030, -70.625, 2350.0], [-28.985, -70.632, 2000.0], [-28.93, -70.645, 1700.0]],
		],
	},
	"chajnantor": {
		"rough": 0.06, "erode": 0.02, "round": 80.0, "flat": 9.0, "outer": true,
		"summits": {"Toco": [-22.9462, -67.7754, 5604.0], "Rocas Negras": [-22.9596, -67.7373, 5229.0], "Chajnantor": [-22.9868, -67.7420, 5640.0],
			"Chajnantor Chico": [-23.0058, -67.7704, 5124.0], "Chascón": [-23.0109, -67.6874, 5703.0], "Agua Amarga": [-23.0192, -67.7163, 5058.0],
			"Purico": [-23.0702, -67.7542, 5375.0], "Áspero": [-23.0880, -67.7053, 5262.0], "Punas": [-23.1076, -67.7125, 5462.0], "Negro": [-23.0167, -67.85, 5016.0],
			"Licancabur": [-22.8337, -67.8826, 5916.0], "Juriques": [-22.8463, -67.8244, 5704.0], "Sairecabur": [-22.72, -67.892, 5971.0],
			"Acamarachi": [-23.30, -67.62, 6046.0], "Láscar": [-23.37, -67.73, 5592.0], "Aguas Calientes": [-23.36, -67.68, 5924.0], "Colachi": [-23.24, -67.65, 5631.0],
			"Zapaleri": [-22.81, -67.18, 5653.0], "Miñiques": [-23.82, -67.77, 5910.0], "Miscanti": [-23.73, -67.75, 5622.0], "Uturuncu": [-22.27, -67.18, 6008.0],
			"Putana": [-22.557, -67.853, 5890.0], "Quimal": [-23.113, -68.67, 4278.0],
			# APEX's own ground, from its antenna position.
			"APEX": [-23.0057778, -67.7591389, 5062.0]},
		"ridges": [
			["Purico", [-23.0722, -67.7652, 5310.0], [-23.0826, -67.7748, 5260.0], [-23.0904, -67.7812, 5230.0], [-23.1000, -67.8018, 5120.0]],
			[[-23.0623, -67.7412, 5290.0], "Purico"], ["Áspero", "Punas"],
			["Toco", [-22.951, -67.756, 5330.0], "Rocas Negras"],
		],
		"valleys": [
			[[-22.8801, -67.7984, 4480.0], [-22.905, -67.86, 4350.0], [-22.92, -67.95, 3650.0], [-22.911, -68.200, 2407.0]],
			[[-23.06, -67.84, 4760.0], [-23.10, -67.92, 3900.0], [-23.19, -68.00, 2475.0], [-23.30, -68.12, 2330.0]],
			[[-23.00, -67.715, 4900.0], [-22.9715, -67.7030, 4800.0], [-22.90, -67.68, 4600.0], [-22.80, -67.70, 4400.0]],
		],
		"plains": [[-23.0292, -67.7548, 5030.0, 1000.0], [-23.040, -67.735, 5000.0, 700.0], [-23.040, -67.785, 4960.0, 500.0], [-23.02, -67.81, 4880.0, 500.0],
			[-22.9715, -67.7030, 4800.0, 1200.0], [-23.35, -68.25, 2305.0, 16000.0], [-23.07, -67.98, 2900.0, 0.0], [-22.79, -67.82, 4310.0, 1200.0], [-22.80, -67.77, 4350.0, 1500.0],
			[-23.03, -67.28, 4390.0, 8000.0], [-23.237, -67.02, 4200.0, 3000.0], [-23.0, -67.55, 4650.0, 3000.0], [-23.15, -67.60, 4650.0, 2000.0]],
		"domes": [["Toco", 5600.0, 4920.0, 1.6, 0.0, 0.0], ["Chajnantor", 4600.0, 4960.0, 1.8, 0.0, 0.0], ["Chascón", 3600.0, 4860.0, 1.05, 0.0, 0.0], ["Purico", 5200.0, 4900.0, 1.4, 0.0, 0.0],
			["Negro", 2600.0, 4650.0, 1.2, 0.0, 0.0], ["Punas", 4200.0, 4850.0, 1.3, 0.0, 0.0],
			["Licancabur", 4700.0, 4400.0, 1.12, 225.0, 60.0], ["Juriques", 4600.0, 4500.0, 1.2, 750.0, 220.0], ["Sairecabur", 7500.0, 4500.0, 1.4, 0.0, 0.0],
			["Acamarachi", 5200.0, 4300.0, 1.1, 0.0, 0.0], ["Láscar", 5500.0, 4400.0, 1.2, 350.0, 200.0], ["Aguas Calientes", 5200.0, 4500.0, 1.2, 0.0, 0.0], ["Colachi", 5500.0, 4500.0, 1.4, 0.0, 0.0],
			["Miñiques", 7000.0, 4300.0, 1.3, 0.0, 0.0], ["Miscanti", 6000.0, 4300.0, 1.3, 0.0, 0.0], ["Zapaleri", 9000.0, 4500.0, 1.4, 0.0, 0.0], ["Putana", 7000.0, 4600.0, 1.3, 0.0, 0.0], ["Uturuncu", 11000.0, 4500.0, 1.4, 0.0, 0.0]],
	},
	"picoveleta": {
		"rough": 0.09, "erode": 0.04, "round": 60.0, "flat": 5.0, "outer": true, "near": [251, 2500.0],
		"summits": {"Veleta": [37.0561, -3.3655, 3396.0], "Machos": [37.0572, -3.3574, 3324.0], "Mulhacén": [37.0533, -3.3114, 3479.0], "Alcazaba": [37.0627, -3.3043, 3371.0],
			"Loma Pelada": [37.0530, -3.3323, 3183.0], "Caldera": [37.0575, -3.3246, 3226.0], "Crestones": [37.0547, -3.3425, 3121.0], "Tajos de la Virgen": [37.0470, -3.3744, 3239.0],
			"Nevero": [37.0433, -3.3857, 3186.0], "Cartujo": [37.0395, -3.4049, 3152.0], "Tajos Altos": [37.0308, -3.4143, 3117.0], "Caballo": [37.0119, -3.4398, 3011.0],
			"Cuerda Alta": [37.0348, -3.3993, 3078.0], "Tajo de los Machos": [37.0126, -3.4102, 3056.0], "Cerrillo Redondo": [36.9973, -3.4213, 2912.0], "Cuna": [36.9716, -3.4346, 2292.0],
			"Morra": [36.9886, -3.4642, 2523.0], "Peña Caballera": [36.9650, -3.4741, 2188.0], "Loma de Dílar": [37.0628, -3.3856, 2884.0], "Peñón de Dílar": [37.0752, -3.4307, 2466.0],
			"Mirador": [37.0888, -3.4503, 2067.0], "Mojón del Trigo": [37.0907, -3.3820, 2609.0], "Veta Grande": [37.0632, -3.3531, 3084.0], "Resbaladiza": [37.0821, -3.3421, 2674.0],
			"Bermeja": [37.0997, -3.3168, 2323.0], "Sabinar": [37.0368, -3.3635, 2961.0], "Púlpito": [37.0445, -3.3515, 2979.0], "Terreras": [37.0339, -3.3444, 2803.0], "Fraile": [37.0163, -3.3424, 2171.0],
			"Mulhacén II": [37.0443, -3.3120, 3362.0], "Prado Llano": [36.9874, -3.3205, 2578.0], "Globo": [37.0604, -3.2982, 3288.0], "Cuervo": [37.0974, -3.2865, 3147.0], "Justicia": [37.1029, -3.2777, 3141.0],
			"Pelado": [37.1033, -3.2536, 3182.0], "Juntillas": [37.1147, -3.2577, 3143.0], "Ladrones": [37.1127, -3.2413, 2944.0], "Horcajo": [37.1001, -3.2245, 2878.0], "Muerto": [37.0647, -3.2176, 2866.0],
			"Knoll": [37.0654, -3.3917, 2869.0]},
		"ridges": [
			["Caballo", [37.0205, -3.4333, 2972.0], [37.0263, -3.4240, 2996.0], "Tajos Altos", "Cartujo", "Nevero", "Tajos de la Virgen", "Veleta", "Machos", "Crestones", "Loma Pelada", "Caldera", "Mulhacén", "Alcazaba", "Globo"],
			["Alcazaba", [37.078, -3.294, 2990.0], "Cuervo", "Justicia", "Juntillas", "Pelado", "Ladrones", "Horcajo", "Muerto", [37.0356, -3.2220, 2537.0]],
			["Veleta", [37.0605, -3.377, 3080.0], "Loma de Dílar", [37.0642, -3.3847, 2896.0], "Knoll", [37.0714, -3.3993, 2752.0], "Peñón de Dílar", "Mirador", [37.105, -3.50, 1500.0]],
			["Machos", "Veta Grande", [37.0790, -3.3646, 2869.0], [37.0858, -3.3614, 2625.0], "Mojón del Trigo", [37.115, -3.40, 1900.0]],
			["Veta Grande", "Resbaladiza", [37.093, -3.338, 2300.0]],
			["Veleta", "Púlpito", "Sabinar", "Terreras", "Fraile"], ["Mulhacén", "Mulhacén II", [37.02, -3.317, 2950.0], "Prado Llano", [36.9614, -3.3587, 1436.0]],
			["Cartujo", "Cuerda Alta", "Tajo de los Machos", "Cerrillo Redondo", "Cuna"], ["Caballo", [36.9990, -3.4525, 2691.0], "Morra", "Peña Caballera"],
			["Alcazaba", "Bermeja"],
		],
		"valleys": [
			[[37.0722, -3.3897, 2680.0], [37.0800, -3.3925, 2400.0], [37.0959, -3.3969, 2100.0], [37.11, -3.45, 1400.0], [37.135, -3.54, 800.0]],
			[[37.052, -3.375, 2850.0], [37.0577, -3.41, 2300.0], [37.069, -3.45, 1700.0], [37.07, -3.53, 1050.0], [37.07, -3.60, 880.0]],
			[[37.0716, -3.3577, 2700.0], [37.0850, -3.3500, 2050.0], [37.1052, -3.3432, 1550.0], [37.15, -3.38, 1250.0], [37.16, -3.44, 1088.0], [37.178, -3.598, 738.0]],
			[[37.0783, -3.3246, 2256.0], [37.1052, -3.3432, 1550.0]],
			[[37.045, -3.36, 2700.0], [37.0183, -3.3563, 2200.0], [36.993, -3.3587, 1600.0], [36.925, -3.36, 700.0]],
			[[37.03, -3.405, 2700.0], [36.993, -3.4443, 1900.0], [36.93, -3.47, 700.0]],
			[[36.993, -3.4022, 2200.0], [36.90, -3.42, 450.0], [36.90, -3.55, 250.0], [36.74, -3.53, 5.0]],
			[[37.0897, -3.2269, 2500.0], [37.0422, -3.2429, 1900.0], [37.0, -3.266, 1476.0], [36.92, -3.30, 900.0]],
		],
		"plains": [[37.19, -3.68, 640.0, 7000.0], [37.33, -3.15, 1000.0, 5000.0]],
	},
	"sierranegra": {
		"rough": 0.06, "erode": 0.025, "round": 50.0, "flat": 8.0, "outer": true, "near": [251, 2500.0],
		"summits": {"Sierra Negra": [18.98578, -97.31478, 4580.0], "Orizaba": [19.0304, -97.2699, 5636.0], "Colorado": [19.0153, -97.3027, 4465.0], "Tecomale": [19.0663, -97.2499, 4123.0],
			"Chichimeco": [19.0615, -97.2371, 4160.0], "Chipes": [19.0033, -97.3468, 3212.0], "Tetele": [19.0037, -97.3682, 3094.0], "Loma Banco": [18.9925, -97.3494, 3232.0], "San Isidro": [18.9785, -97.3750, 2840.0],
			"Cofre de Perote": [19.492, -97.148, 4282.0], "Malinche": [19.231, -98.032, 4461.0], "Popocatépetl": [19.023, -98.628, 5426.0], "Iztaccíhuatl": [19.179, -98.642, 5230.0]},
		"ridges": [[[19.0304, -97.2699, 5500.0], "Colorado", [18.9958, -97.3010, 4040.0]], ["Tecomale", "Chichimeco"]],
		"plains": [[18.9958, -97.3010, 4040.0, 60.0], [18.99, -97.45, 2540.0, 5000.0], [19.15, -97.45, 2400.0, 9000.0], [19.05, -97.60, 2350.0, 8000.0]],
		"domes": [["Orizaba", 15000.0, 2500.0, 2.25, 225.0, 150.0], ["Sierra Negra", 9000.0, 2650.0, 1.9, 0.0, 0.0], ["Cofre de Perote", 16000.0, 2300.0, 1.8, 0.0, 0.0],
			["Malinche", 14000.0, 2300.0, 2.1, 0.0, 0.0], ["Popocatépetl", 17000.0, 2300.0, 2.0, 300.0, 200.0], ["Iztaccíhuatl", 16000.0, 2400.0, 1.7, 0.0, 0.0]],
	},
	"mtgraham": {
		"rough": 0.1, "erode": 0.045, "round": 90.0, "flat": 5.0, "outer": true, "near": [251, 2500.0],
		"summits": {"Graham": [32.7015, -109.8715, 3269.0], "Hawk": [32.6994, -109.8822, 3237.0], "Plain View": [32.6928, -109.8650, 3161.0], "Webb": [32.7112, -109.9227, 3050.0],
			"Grand View": [32.7199, -109.9423, 2930.0], "Merrill": [32.7040, -109.9605, 2804.0], "Clark": [32.7217, -109.9850, 2747.0], "Blue Jay": [32.7432, -110.0303, 2695.0], "West": [32.7373, -110.0385, 2639.0],
			"Trap": [32.7281, -109.8429, 2472.0], "Deadman": [32.7314, -109.8018, 1935.0], "Deadman Mesa": [32.7474, -109.8015, 1355.0], "Grant Hill": [32.6647, -109.8891, 2886.0], "Eagle Rock": [32.6581, -109.8463, 2851.0],
			"Heliograph": [32.6499, -109.8491, 3050.0], "Ladybug": [32.6219, -109.8188, 2656.0], "Cyclone Hill": [32.6944, -109.7543, 1217.0], "Metate": [32.6801, -109.7395, 1193.0], "Stowe Knoll": [32.7850, -109.9583, 1607.0],
			"Shingle Mill": [32.7595, -109.9166, 1911.0], "Dead Steer": [32.8100, -109.9866, 1186.0], "Goat Hill": [32.8033, -109.9160, 1146.0],
			"Dos Cabezas": [32.22, -109.59, 2550.0], "Turnbull": [33.07, -110.27, 2520.0], "Chiricahua": [31.846, -109.29, 2975.0], "Lemmon": [32.443, -110.788, 2791.0]},
		"ridges": [
			["Ladybug", "Heliograph", "Eagle Rock", [32.671, -109.866, 2780.0], "Plain View", "Graham", "Hawk", [32.70142, -109.88904, 3221.0], [32.70161, -109.89125, 3185.0], [32.70132, -109.89206, 3178.0], [32.7030, -109.9000, 3060.0], [32.704, -109.907, 2900.0], "Webb", "Grand View", "Clark", "Blue Jay", "West", [32.77, -110.08, 1900.0]],
			["Hawk", [32.682, -109.886, 2790.0], "Grant Hill"], ["Grand View", "Merrill"], ["Graham", "Trap", "Deadman"], ["Webb", "Shingle Mill"], ["Clark", "Stowe Knoll"],
			["Ladybug", [32.58, -109.79, 1900.0]],
		],
		"valleys": [
			[[32.75, -109.55, 960.0], [32.834, -109.707, 888.0], [32.90, -109.83, 850.0], [33.04, -109.96, 826.0]],
			[[32.712, -109.880, 2750.0], [32.735, -109.868, 1900.0], [32.765, -109.85, 1200.0], [32.84, -109.80, 880.0]],
			[[32.688, -109.905, 2650.0], [32.665, -109.925, 1900.0], [32.64, -109.95, 1500.0]],
			[[32.690, -109.840, 2300.0], [32.700, -109.80, 1550.0], [32.72, -109.75, 1060.0]],
		],
		"plains": [[32.622, -109.943, 1494.0, 600.0], [32.57, -110.00, 1370.0, 4000.0], [32.70, -110.10, 1390.0, 3000.0], [32.73, -109.71, 1000.0, 2500.0], [32.60, -109.68, 1130.0, 3000.0], [32.86, -109.95, 1000.0, 2500.0], [32.45, -109.95, 1330.0, 9000.0]],
	},
	"southpole": {"rough": 0.0, "erode": 0.0, "flat": 0.6, "outer": false, "level": 2835.0},
	"hanford": {
		"rough": 0.06, "erode": 0.012, "round": 120.0, "flat": 5.0, "outer": true, "near": [301, 4500.0],
		"summits": {"Rattlesnake": [46.4065, -119.6119, 1076.0], "Gable": [46.598, -119.461, 331.0]},
		"ridges": [
			[[46.440, -119.680, 960.0], "Rattlesnake", [46.3970, -119.5984, 1000.0], [46.3810, -119.5766, 900.0], [46.3688, -119.5418, 700.0], [46.366, -119.49, 420.0]],
			[[46.603, -119.517, 300.0], "Gable", [46.590, -119.425, 230.0]], [[46.607, -119.625, 225.0], [46.6046, -119.6098, 240.0], [46.601, -119.595, 215.0]],
			[[46.70, -119.95, 780.0], [46.70, -119.75, 700.0], [46.69, -119.55, 560.0], [46.67, -119.42, 330.0]],
			[[46.640, -119.375, 270.0], [46.575, -119.320, 275.0], [46.52, -119.245, 265.0]],
			[[46.52, -119.85, 1100.0], [46.440, -119.680, 960.0]],
		],
		"valleys": [[[46.6317, -119.7735, 122.0], [46.6477, -119.4135, 114.0], [46.5799, -119.3497, 110.0], [46.5240, -119.2742, 107.0], [46.4600, -119.2655, 106.0], [46.4040, -119.2684, 105.0], [46.28, -119.26, 104.0]],
			[[46.42, -119.50, 150.0], [46.382, -119.428, 135.0], [46.36, -119.30, 115.0]]],
		"plains": [[46.45515, -119.40766, 162.7, 5200.0], [46.54, -119.52, 195.0, 4500.0], [46.55, -119.38, 140.0, 2500.0], [46.43, -119.31, 125.0, 1800.0]],
	},
	# The Serra da Meruoca, north-west of the town, is the one height near Sobral; both its points are estimates.
	"sobral": {
		"rough": 0.09, "erode": 0.04, "round": 200.0, "flat": 3.0, "outer": false, "near": [201, 3000.0],
		"summits": {"Meruoca": [-3.545, -40.455, 900.0], "Alcântaras": [-3.585, -40.545, 860.0]},
		"ridges": [["Meruoca", [-3.560, -40.495, 800.0], "Alcântaras"], ["Meruoca", [-3.590, -40.430, 520.0]]],
		"plains": [[-3.6925, -40.3542, 70.0, 5200.0], [-3.66, -40.30, 75.0, 4000.0], [-3.76, -40.36, 90.0, 5000.0], [-3.62, -40.38, 90.0, 1500.0], [-3.70, -40.45, 110.0, 3000.0], [-3.50, -40.35, 80.0, 5000.0]],
	},
	# An island of old volcanoes: a table-land in the north, where the roça stands, and peaks in the south.
	"principe": {
		"rough": 0.16, "erode": 0.08, "round": 90.0, "flat": 6.0, "outer": false, "level": -60.0, "near": [201, 3000.0],
		"summits": {"Pico do Príncipe": [1.5810, 7.3800, 948.0], "Papagaio": [1.6170, 7.3930, 680.0], "Mesa": [1.5830, 7.3480, 537.0]},
		"ridges": [["Mesa", "Pico do Príncipe", [1.590, 7.402, 620.0]], ["Pico do Príncipe", [1.600, 7.390, 520.0], "Papagaio"]],
		"plains": [[1.66667, 7.38333, 152.0, 700.0], [1.655, 7.400, 140.0, 700.0], [1.645, 7.415, 90.0, 600.0], [1.680, 7.400, 90.0, 400.0], [1.640, 7.375, 150.0, 400.0],
			[1.720, 7.395, -40.0, 2000.0], [1.700, 7.350, -40.0, 1700.0], [1.655, 7.335, -40.0, 1700.0], [1.610, 7.310, -40.0, 1700.0], [1.555, 7.310, -40.0, 2500.0], [1.510, 7.360, -40.0, 2500.0],
			[1.530, 7.430, -40.0, 2500.0], [1.590, 7.475, -40.0, 2500.0], [1.640, 7.465, -40.0, 1500.0], [1.690, 7.455, -40.0, 2500.0], [1.80, 7.40, -60.0, 9000.0], [1.40, 7.40, -60.0, 9000.0], [1.60, 7.60, -60.0, 9000.0], [1.60, 7.18, -60.0, 9000.0]],
	},
	"livingston": {
		"rough": 0.05, "erode": 0.0, "flat": 1.6, "outer": false, "near": [301, 4500.0],
		"plains": [[30.5628943, -90.7742404, 19.4, 5200.0]],
	},
	"cascina": {
		"rough": 0.1, "erode": 0.04, "round": 80.0, "flat": 0.6, "outer": true, "near": [235, 3510.0],
		"summits": {"Serra": [43.7510, 10.5534, 917.0], "Cascetto": [43.7560, 10.5424, 902.0], "Santallago": [43.7617, 10.5255, 870.0], "Faeta": [43.7580, 10.4955, 830.0], "Verruchino": [43.7520, 10.5014, 775.0],
			"Conserva": [43.7597, 10.4824, 581.0], "Pruno": [43.7440, 10.5547, 871.0], "Ceragiola": [43.7347, 10.5479, 684.0], "Cimone": [43.7305, 10.5533, 705.0], "Lombardona": [43.7125, 10.5541, 629.0], "Verruca": [43.7070, 10.5340, 537.0],
			"Formicosa": [43.7753, 10.5385, 628.0], "Vallone": [43.7851, 10.5348, 542.0], "Pianezzori": [43.7616, 10.5572, 678.0], "Sassabodda": [43.7657, 10.5630, 591.0], "Aspro": [43.7380, 10.5885, 474.0], "Lecci": [43.7546, 10.5939, 401.0],
			"Roncali": [43.7189, 10.5872, 377.0], "Le Corna": [43.7711, 10.4885, 552.0], "Stipareccia": [43.7431, 10.5051, 584.0], "Spuntone": [43.7315, 10.4956, 242.0],
			"Pania della Croce": [44.035, 10.322, 1858.0], "Tambura": [44.10, 10.22, 1890.0], "Pisanino": [44.135, 10.21, 1947.0], "Prado": [44.25, 10.40, 2054.0]},
		"ridges": [["Conserva", "Faeta", [43.7586, 10.5173, 822.0], "Santallago", "Cascetto", "Serra", "Pruno", "Cimone", "Lombardona", "Verruca"], ["Faeta", "Verruchino", "Stipareccia", "Spuntone"], ["Pruno", "Aspro", "Roncali"],
			["Santallago", "Formicosa", "Vallone"], ["Faeta", "Le Corna"], ["Pania della Croce", "Tambura", "Pisanino"]],
		"valleys": [[[43.746, 10.532, 380.0], [43.733, 10.525, 90.0], [43.715, 10.510, 12.0]]],
		"plains": [[43.6314145, 10.5044966, 5.0, 5200.0], [43.665, 10.455, 5.0, 4500.0], [43.715, 10.40, 4.0, 4500.0], [43.62, 10.37, 2.5, 6000.0], [43.66, 10.60, 12.0, 3600.0], [43.80, 10.42, 9.0, 3000.0],
			[43.843, 10.505, 19.0, 4500.0], [43.72, 10.64, 9.0, 3500.0], [43.60, 10.60, 14.0, 1500.0], [43.76, 10.32, 1.5, 4000.0]],
	},
}

## Everything the skeleton needs, packed: 8 numbers a segment [x, y, dx, dy, 1/len², m, dm, r0].
class Skeleton:
	var segs := PackedFloat64Array()
	var line := PackedInt32Array()   # which crest, floor or point each segment belongs to
	## Which segments are stretches of a crest.
	var crest: Array[bool] = []
	var lines := 0
	var round2 := 0.0                # a crest's rounding, m²
	var domes: Array = []        # [x, y, top, radius, foot, power, crater r, crater depth]
	var pins: Array = []         # [x, y, m]: the published points
	var reach := 14000.0
	var base_w := 1.0 / 6000.0
	var base := PackedFloat32Array()
	var base_n := 0
	var base_half := 1.0
	var level := NAN

	func base_at(e: float, n: float) -> float:
		if not is_nan(level): return level
		var fx := clampf((e + base_half) / (2.0 * base_half), 0.0, 0.99999) * (base_n - 1)
		var fy := clampf((n + base_half) / (2.0 * base_half), 0.0, 0.99999) * (base_n - 1)
		var i := int(fx); var j := int(fy)
		var k := j * base_n + i
		return lerpf(lerpf(base[k], base[k + 1], fx - i), lerpf(base[k + base_n], base[k + base_n + 1], fx - i), fy - j)

	## The offsets of the segments within reach of a box, so a block of cells tests only those.
	func near(x0: float, y0: float, x1: float, y1: float) -> PackedInt32Array:
		var out := PackedInt32Array()
		for k in range(0, segs.size(), 8):
			var ax := segs[k]; var ay := segs[k + 1]
			var bx := ax + segs[k + 2]; var by := ay + segs[k + 3]
			var m := reach + segs[k + 7]
			if maxf(ax, bx) < x0 - m or minf(ax, bx) > x1 + m or maxf(ay, by) < y0 - m or minf(ay, by) > y1 + m: continue
			out.append(k)
		return out

	## Inverse-distance weights over crests, floors and points: straight slopes between a crest
	## and a floor, and the quarter-degree mean ground where nothing is near. Then the domes.
	func at(e: float, n: float, list: PackedInt32Array) -> float:
		var sw := base_w
		var sh := base_w * base_at(e, n)
		var ir := 1.0 / reach
		var i := 0
		while i < list.size():
			# One weight a line, by its nearest piece; its height there blends its pieces smoothly.
			var id := line[list[i] >> 3]
			var r0 := segs[list[i] + 7]
			var best := INF
			var q := 0.0
			var qh := 0.0
			while i < list.size() and line[list[i] >> 3] == id:
				var k := list[i]
				i += 1
				var px := e - segs[k]; var py := n - segs[k + 1]
				var dx := segs[k + 2]; var dy := segs[k + 3]
				var t := clampf((px * dx + py * dy) * segs[k + 4], 0.0, 1.0)
				px -= t * dx; py -= t * dy
				var d2 := px * px + py * py + 1.0
				if d2 < best: best = d2
				var u := 1.0 / (d2 * d2)
				q += u
				qh += u * (segs[k + 5] + t * segs[k + 6])
			var d := maxf(sqrt(best) - r0, 0.0)
			d = sqrt(d * d + round2)
			if d >= reach: continue
			var w := 1.0 / d - ir
			sw += w
			sh += w * qh / q
		var h := sh / sw
		for c: Array in domes:
			var px: float = e - c[0]; var py: float = n - c[1]
			var d := sqrt(px * px + py * py)
			if d >= c[3]: continue
			var y: float = c[4] + (c[2] - c[4]) * pow(1.0 - d / c[3], c[5])
			# A smooth maximum, 80 m wide, so the foot has no crease.
			var u := clampf(0.5 + (y - h) / 160.0, 0.0, 1.0)
			h = lerpf(h, y, u) + 80.0 * u * (1.0 - u)
			if c[6] > 0.0: h -= c[7] * (1.0 - smoothstep(0.55, 1.0, d / c[6]))
		return h

static var _cache := {}
static var _lock := Mutex.new()
static var _task := -1

static func has(key: String) -> bool:
	return DATA.has(key)

## The site's grids in SiteScene.read_grids' form, near first. The heights are the caller's own copy.
static func grids(key: String) -> Array:
	_lock.lock()
	var made = _cache.get(key)
	_lock.unlock()
	if made == null: made = _keep(key, build(key))
	var out := []
	for g: Dictionary in made: out.append({"n": g.n, "half": g.half, "h": (g.h as PackedFloat32Array).duplicate()})
	return out

static func _keep(key: String, made: Array) -> Array:
	_lock.lock()
	_cache[key] = made
	_lock.unlock()
	return made

## Make the next site's ground on one worker while the picker films this one.
static func prefetch(key: String) -> void:
	# The engine frees scripts at exit without waiting for a worker still running one, so the
	# window's going must wait for it.
	var tree := Engine.get_main_loop() as SceneTree
	if not DATA.has(key) or _cache.has(key) or tree == null: return
	if not tree.root.tree_exiting.is_connected(release): tree.root.tree_exiting.connect(release)
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task): return
		WorkerThreadPool.wait_for_task_completion(_task)
	PlanetElevation.of("Earth")
	_task = WorkerThreadPool.add_task(func(): _keep(key, build(key, true)), false, "site relief")

static func release() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_cache.clear()

# WHERE THINGS ARE

## Metres east and north of a datum (azimuthal equidistant, with the ellipsoid's radii at the
## datum), which has no trouble at the pole.
static func offset(lat0: float, lon0: float, lat: float, lon: float) -> Vector2:
	var p0 := deg_to_rad(lat0); var p := deg_to_rad(lat); var dl := deg_to_rad(lon - lon0)
	var x := cos(p) * sin(dl)
	var y := cos(p0) * sin(p) - sin(p0) * cos(p) * cos(dl)
	var s := sqrt(x * x + y * y)
	if s < 1e-12: return Vector2.ZERO
	var c := atan2(s, sin(p0) * sin(p) + cos(p0) * cos(p) * cos(dl))
	var r := _radii(p0)
	return Vector2(r.x * c * x / s, r.y * c * y / s)

## Latitude and longitude, radians, of a place in the site's frame.
static func place(lat0: float, lon0: float, e: float, n: float) -> Vector2:
	var p0 := deg_to_rad(lat0)
	var r := _radii(p0)
	var x := e / r.x; var y := n / r.y
	var c := sqrt(x * x + y * y)
	if c < 1e-12: return Vector2(p0, deg_to_rad(lon0))
	var s := sin(c)
	return Vector2(asin(clampf(cos(c) * sin(p0) + y * s * cos(p0) / c, -1.0, 1.0)),
		deg_to_rad(lon0) + atan2(x * s, c * cos(p0) * cos(c) - y * sin(p0) * s))

# The prime vertical's and the meridian's radii of curvature.
static func _radii(p: float) -> Vector2:
	var w := 1.0 - WGS_E2 * sin(p) * sin(p)
	return Vector2(WGS_A / sqrt(w), WGS_A * (1.0 - WGS_E2) / pow(w, 1.5))

## A site's skeleton in its own frame.
static func skeleton(key: String) -> Skeleton:
	var d: Dictionary = DATA[key]
	var s: Dictionary = ObservatorySites.SITES[key]
	var k := Skeleton.new()
	k.level = d.get("level", NAN)
	var summits: Dictionary = d.get("summits", {})
	k.round2 = pow(d.get("round", 60.0), 2.0)
	var domed := {}
	for c: Array in d.get("domes", []):
		var t: Array = summits[c[0]]
		var o := offset(s.lat, s.lon, t[0], t[1])
		k.domes.append([o.x, o.y, float(t[2]), c[1], c[2], c[3], c[4], c[5]])
		domed[c[0]] = true
	var linked := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	for kind in ["ridges", "valleys"]:
		for line: Array in d.get(kind, []):
			var pts := []
			for v in line:
				var q: Array = summits[v] if v is String else v
				if v is String: linked[v] = true
				var o := offset(s.lat, s.lon, q[0], q[1])
				pts.append([o.x, o.y, float(q[2])])
			for i in pts.size() - 1: _link(k, pts[i], pts[i + 1], kind == "ridges", rng)
			k.lines += 1
	for name: String in summits:
		var q: Array = summits[name]
		var o := offset(s.lat, s.lon, q[0], q[1])
		k.pins.append([o.x, o.y, float(q[2])])
		if not linked.has(name) and not domed.has(name): _add(k, [o.x, o.y, 0.0, 0.0, 0.0, float(q[2]), 0.0, 0.0])
	for q: Array in d.get("plains", []):
		var o := offset(s.lat, s.lon, q[0], q[1])
		_add(k, [o.x, o.y, 0.0, 0.0, 0.0, float(q[2]), 0.0, float(q[3])])
	k.pins.append([0.0, 0.0, float(s.h)])
	if is_nan(k.level):
		var elev := PlanetElevation.of("Earth")
		k.base_half = 170000.0
		k.base_n = 86
		k.base.resize(k.base_n * k.base_n)
		for j in k.base_n:
			for i in k.base_n:
				var ll := place(s.lat, s.lon, -k.base_half + i * 4000.0, -k.base_half + j * 4000.0)
				k.base[j * k.base_n + i] = elev.at(ll.x, ll.y) if elev != null else float(s.h)
	_true_up(k)
	return k

# A rounded crest falls short of the heights it was given, as its weight is finite there. Shift
# them until the skeleton passes through every one: named summits alone would stand up as knobs.
static func _true_up(k: Skeleton) -> void:
	var want := []
	for p: Array in k.pins: want.append(p)
	for i in k.crest.size():
		if not k.crest[i]: continue
		var q := i * 8
		want.append([k.segs[q], k.segs[q + 1], k.segs[q + 5]])
		want.append([k.segs[q] + k.segs[q + 2], k.segs[q + 1] + k.segs[q + 3], k.segs[q + 5] + k.segs[q + 6]])
	var holds := {}
	for p: Array in want:
		var id := Vector2i(roundi(p[0]), roundi(p[1]))
		if holds.has(id): continue
		var mine := []
		for q in range(0, k.segs.size(), 8):
			var from := absf(k.segs[q] - p[0]) + absf(k.segs[q + 1] - p[1])
			# A plain that the point stands on moves with it.
			if from < maxf(1.0, k.segs[q + 7]): mine.append([q, 0])
			if k.segs[q + 4] > 0.0 and absf(k.segs[q] + k.segs[q + 2] - p[0]) + absf(k.segs[q + 1] + k.segs[q + 3] - p[1]) < 1.0: mine.append([q, 1])
		if not mine.is_empty(): holds[id] = [p, mine, k.near(p[0], p[1], p[0], p[1])]
	for pass_ in 6:
		for row: Array in holds.values():
			var miss: float = row[0][2] - k.at(row[0][0], row[0][1], row[2])
			for m: Array in row[1]:
				# A segment holds its start's height and the rise to its end.
				if m[1] == 0:
					k.segs[m[0] + 5] += miss
					k.segs[m[0] + 6] -= miss
				else: k.segs[m[0] + 6] += miss

# One stretch of a crest or a floor. A long one bends, and a crest sags between its summits.
static func _link(k: Skeleton, a: Array, b: Array, crest: bool, rng: RandomNumberGenerator, depth := 0) -> void:
	var dx: float = b[0] - a[0]; var dy: float = b[1] - a[1]
	var len := sqrt(dx * dx + dy * dy)
	if len > 1400.0 and depth < 3:
		var bend := rng.randf_range(-0.13, 0.13)
		var sag := minf(len * 0.035, 90.0) / (1.0 + depth * 2.0) if crest else 0.0
		var m := [a[0] + dx * 0.5 - dy * bend, a[1] + dy * 0.5 + dx * bend, (a[2] + b[2]) * 0.5 - sag]
		_link(k, a, m, crest, rng, depth + 1)
		_link(k, m, b, crest, rng, depth + 1)
		return
	k.segs.append_array([a[0], a[1], dx, dy, 1.0 / maxf(len * len, 1.0), a[2], b[2] - a[2], 0.0])
	k.line.append(k.lines)
	k.crest.append(crest)

static func _add(k: Skeleton, seg: Array) -> void:
	k.segs.append_array(seg)
	k.line.append(k.lines)
	k.crest.append(false)
	k.lines += 1

# THE GRIDS

## Reconstruct a site: [{n, half, h}], near first. The same on every run and every machine's
## thread count. `serial` keeps it on the calling thread.
static func build(key: String, serial := false) -> Array:
	var d: Dictionary = DATA[key]
	var k := skeleton(key)
	var seed_ := absi(hash(key)) % 100000
	var out := []
	var outer := {}
	if d.outer:
		outer = {"n": 161, "half": 160000.0}
		var wide := _raw(k, 161, 160000.0, serial)
		outer.h = _roughen(wide, 161, 160000.0, d, seed_ + 3, 9000.0, serial)
		_crown(outer, wide, k.pins, 4000.0)
		_pin(outer, k.pins)
	var far := {"n": 251, "half": 40000.0}
	var bare := _raw(k, 251, 40000.0, serial)
	far.h = _roughen(bare, 251, 40000.0, d, seed_, 3200.0, serial)
	_erode(far.h, 251, 320.0, 4 if d.erode > 0.0 else 0, d.erode, serial)
	_crown(far, bare, k.pins, 1600.0)
	if not outer.is_empty(): _rim(far, outer)
	# What noise and streams changed, before the pins: those make up for this grid's own coarseness.
	var change := PackedFloat32Array()
	change.resize(251 * 251)
	for i in change.size(): change[i] = far.h[i] - bare[i]
	_pin(far, k.pins)
	# The near grid: the skeleton again at twice its spacing, plus what the far grid's noise and
	# streams changed there, so the two agree; then finer ground of its own.
	var spec: Array = d.get("near", [201, 3000.0])
	var n: int = spec[0]
	var half: float = spec[1]
	var coarse := (n + 1) / 2
	var skel := _raw(k, coarse, half, serial)
	var delta := {"n": 251, "half": 40000.0, "h": change}
	var step := 2.0 * half / (n - 1)
	var h := _rows(n, func(j: int) -> PackedFloat32Array:
		var row := PackedFloat32Array()
		row.resize(n)
		var fine := {"n": coarse, "half": half, "h": skel}
		for i in n:
			var e := clampf(-half + i * step, -half + 0.01, half - 0.01)
			var nn := clampf(-half + j * step, -half + 0.01, half - 0.01)
			row[i] = SiteScene.sample([fine], e, nn) + SiteScene.sample([delta], e, nn)
		return row, serial)
	var near := {"n": n, "half": half, "h": _roughen(h, n, half, d, seed_ + 7, 520.0, serial, 0.6)}
	_erode(near.h, n, step, 2 if d.erode > 0.0 else 0, d.erode * 0.6, serial)
	_crown(near, h, k.pins, 700.0)
	_rim(near, far)
	_pin(near, k.pins)
	out.append(near)
	out.append(far)
	if not outer.is_empty(): out.append(outer)
	return out

# `job` over rows, in parallel unless `serial`; each returns its own row.
static func _rows(count: int, job: Callable, serial: bool) -> PackedFloat32Array:
	var rows := []
	rows.resize(count)
	if serial:
		for j in count: rows[j] = job.call(j)
	else:
		U.share(count, func(j: int): rows[j] = job.call(j), "site relief")
	var out := PackedFloat32Array()
	for r: PackedFloat32Array in rows: out.append_array(r)
	return out

static func _raw(k: Skeleton, n: int, half: float, serial: bool) -> PackedFloat32Array:
	var step := 2.0 * half / (n - 1)
	return _rows(n, func(j: int) -> PackedFloat32Array:
		var row := PackedFloat32Array()
		row.resize(n)
		var y := -half + j * step
		for i0 in range(0, n, 16):
			var i1 := mini(i0 + 15, n - 1)
			var list := k.near(-half + i0 * step, y, -half + i1 * step, y)
			for i in range(i0, i1 + 1): row[i] = k.at(-half + i * step, y, list)
		return row, serial)

## Noise in proportion to the slope, so a plain stays a plain and a mountainside breaks up.
static func _roughen(h: PackedFloat32Array, n: int, half: float, d: Dictionary, seed_: int, wave: float, serial: bool, calm := 1.0) -> PackedFloat32Array:
	var step := 2.0 * half / (n - 1)
	var ridged := FastNoiseLite.new()
	ridged.seed = seed_
	ridged.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ridged.frequency = 1.0 / wave
	ridged.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	# No octave shorter than a few cells: the grid would turn it into spikes.
	var octaves := clampi(floori(log(wave / (2.6 * step)) / log(2.0)) + 1, 1, 4)
	ridged.fractal_octaves = octaves
	var soft := FastNoiseLite.new()
	soft.seed = seed_ + 1
	soft.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	soft.frequency = 0.7 / wave
	soft.fractal_octaves = octaves
	var rough: float = float(d.rough) * calm
	var flat: float = float(d.flat) * minf(wave / 3200.0, 1.0)
	return _rows(n, func(j: int) -> PackedFloat32Array:
		var row := PackedFloat32Array()
		row.resize(n)
		var y := -half + j * step
		var j0 := maxi(j - 1, 0) * n; var j1 := mini(j + 1, n - 1) * n
		for i in n:
			var x := -half + i * step
			var gx := (h[j * n + mini(i + 1, n - 1)] - h[j * n + maxi(i - 1, 0)]) / (2.0 * step)
			var gy := (h[j1 + i] - h[j0 + i]) / (2.0 * step)
			var slope := minf(sqrt(gx * gx + gy * gy), 0.8)
			row[i] = h[j * n + i] + rough * slope * wave * (0.7 * ridged.get_noise_2d(x, y) + 0.5 * soft.get_noise_2d(x, y)) + flat * soft.get_noise_2d(x + 9100.0, y)
		return row, serial)

## Cut valleys where water would gather: each cell drains to its steepest neighbour, and a
## stream-power law with area^½ is solved downstream first, which is stable at any strength.
static func _erode(h: PackedFloat32Array, n: int, cell: float, passes: int, strength: float, serial: bool) -> void:
	var nn := n * n
	var hop := PackedInt32Array([-n - 1, -n, -n + 1, -1, 1, n - 1, n, n + 1])
	var inv := PackedFloat32Array([0.70711, 1.0, 0.70711, 1.0, 1.0, 0.70711, 1.0, 0.70711])
	for pass_ in passes:
		var to := _rows(n, func(j: int) -> PackedFloat32Array:
			var row := PackedFloat32Array()
			row.resize(n)
			for i in n:
				var c := j * n + i
				row[i] = c
				if i == 0 or j == 0 or i == n - 1 or j == n - 1: continue
				var best := 0.0
				var y := h[c]
				for q in 8:
					var s := (y - h[c + hop[q]]) * inv[q]
					if s > best:
						best = s
						row[i] = c + hop[q]
			return row, serial)
		var order := PackedInt64Array()
		order.resize(nn)
		for c in nn: order[c] = (int((h[c] + 1000.0) * 64.0) << 20) | c
		order.sort()
		var area := PackedFloat32Array()
		area.resize(nn)
		area.fill(1.0)
		for q in range(nn - 1, -1, -1):
			var c := order[q] & 0xFFFFF
			var r := int(to[c])
			if r != c: area[r] += area[c]
		for q in nn:
			var c := order[q] & 0xFFFFF
			var r := int(to[c])
			if r == c: continue
			var f := strength * sqrt(area[c])
			h[c] = (h[c] + f * h[r]) / (1.0 + f)

## Bring a grid's rim onto the next one out, wholly by where that one starts to be drawn: a
## coarser cell would otherwise show through the finer ground.
static func _rim(g: Dictionary, next: Dictionary) -> void:
	var n: int = g.n
	var to: float = 1.0 - 2.2 * float(next.half) / (float(next.n) - 1.0) / float(g.half)
	var from := to - 0.14
	var half: float = g.half
	var step := 2.0 * half / (n - 1)
	var h: PackedFloat32Array = g.h
	for j in n:
		var y := -half + j * step
		for i in n:
			var x := -half + i * step
			var m := maxf(absf(x), absf(y)) / half
			if m <= from: continue
			h[j * n + i] = lerpf(h[j * n + i], SiteScene.sample([next], x, y), smoothstep(from, to, m))

## Noise must not lift the ground round a summit over the summit: where the skeleton lies below
## it, the finished ground keeps at least a third of that drop.
static func _crown(g: Dictionary, bare: PackedFloat32Array, pins: Array, reach: float) -> void:
	var n: int = g.n
	var half: float = g.half
	var step := 2.0 * half / (n - 1)
	var h: PackedFloat32Array = g.h
	for q in pins.size() - 1:
		var p: Array = pins[q]
		if maxf(absf(p[0]), absf(p[1])) >= half: continue
		var top: float = p[2]
		for j in range(maxi(ceili((p[1] - reach + half) / step), 0), mini(int((p[1] + reach + half) / step), n - 1) + 1):
			for i in range(maxi(ceili((p[0] - reach + half) / step), 0), mini(int((p[0] + reach + half) / step), n - 1) + 1):
				var c := j * n + i
				if bare[c] < top: h[c] = minf(h[c], lerpf(top, bare[c], 0.34))

## Raise or lower the ground round each published point until the grid reads its height there.
static func _pin(g: Dictionary, pins: Array) -> void:
	var n: int = g.n
	var half: float = g.half
	var step := 2.0 * half / (n - 1)
	var h: PackedFloat32Array = g.h
	var reach := 3
	# Bumps of close peaks overlap: go round until all of them hold.
	for pass_ in 80:
		var held := true
		for p: Array in pins:
			if maxf(absf(p[0]), absf(p[1])) >= half - step: continue
			var miss: float = p[2] - SiteScene.sample([g], p[0], p[1])
			if absf(miss) < 0.02: continue
			held = false
			var fx: float = (p[0] + half) / step
			var fy: float = (p[1] + half) / step
			var i0 := int(fx); var j0 := int(fy)
			# What a unit bump gives at the point itself, through the grid's own interpolation.
			var got := 0.0
			for b in 2:
				for a in 2:
					var w := (fx - i0 if a == 1 else 1.0 - fx + i0) * (fy - j0 if b == 1 else 1.0 - fy + j0)
					got += w * _bump(Vector2(i0 + a - fx, j0 + b - fy).length(), reach)
			for j in range(maxi(j0 - reach, 0), mini(j0 + reach + 2, n)):
				for i in range(maxi(i0 - reach, 0), mini(i0 + reach + 2, n)):
					h[j * n + i] += miss / got * _bump(Vector2(i - fx, j - fy).length(), reach)
		if held: break

static func _bump(cells: float, reach: int) -> float:
	var u := clampf(1.0 - cells / (reach + 0.5), 0.0, 1.0)
	return u * u
