class_name Vehicles
extends RefCounted

# Vehicle and engine catalogue in kg, N, m and s.
# Vacuum thrust/Isps are per engine; Rocketry derives pressure-dependent output.
# Stages share engine dictionaries by identity. Source record: web/docs/spaceflight-research.md.

# ENGINES. `throttleMin` is the real deep-throttle limit: a Merlin can't go below
# 57%, so an empty first stage lands by hoverslam. The Apollo DPS has a forbidden
# band from 60% to 92.5% (valve erosion) that the guidance must avoid.
static var ENGINES: Dictionary = _build_engines()

static func _build_engines() -> Dictionary:
	return {
		"F1": {
			"name": "F-1", "prop": "RP-1/LOX",
			"thrustVac": 7770e3, "ispSL": 263.0, "ispVac": 304.0, "throttleMin": 1.0, "gimbal": 5.15,
			"exitD": 3.53, "plume": "kerolox",
		},
		"J2": {
			"name": "J-2", "prop": "LH2/LOX",
			"thrustVac": 1033e3, "ispSL": 200.0, "ispVac": 421.0, "throttleMin": 1.0, "gimbal": 7.0,
			"exitD": 2.01, "plume": "hydrolox",
		},
		"MERLIN1D": {
			"name": "Merlin 1D", "prop": "RP-1/LOX",
			"thrustVac": 932e3, "ispSL": 282.0, "ispVac": 311.0, "throttleMin": 0.57, "gimbal": 5.0,
			"exitD": 0.92, "plume": "kerolox",
		},
		"MVAC": {
			"name": "Merlin 1D Vacuum", "prop": "RP-1/LOX",
			"thrustVac": 981e3, "ispSL": 200.0, "ispVac": 348.0, "throttleMin": 0.39, "gimbal": 5.0,
			"exitD": 3.30, "plume": "kerolox",
		},
		# Throttle 1 is 104.5% of rated power level, what the Block II engines flew (and
		# what thrustVac is): the 67% RPL floor is 67/104.5 and the 109% emergency level
		# 109/104.5, the headroom above it.
		"RS25": {
			"name": "RS-25 (SSME)", "prop": "LH2/LOX",
			"thrustVac": 2183.7e3, "ispSL": 366.0, "ispVac": 452.3, "throttleMin": 0.641, "gimbal": 10.5,
			"maxThrottle": 1.043, "exitD": 2.30, "plume": "hydrolox",
		},
		"SRB_RSRM": {
			"name": "RSRM solid booster", "prop": "APCP solid",
			# thrustVac is the grain's peak, 3.32 Mlbf (RSRM_PROFILE).
			"thrustVac": 14770e3, "ispSL": 242.0, "ispVac": 268.0, "throttleMin": 1.0, "gimbal": 8.0,
			# A solid follows its grain, not the throttle — see solid_thrust_fraction.
			"solid": true, "exitD": 3.75, "plume": "solid",
		},
		# Raptor 3, as flown on V3 (Flight 12 briefing): 250 tf at sea level, Isp 330 /
		# 350 s, so 2.60 MN in vacuum. 33 of them are the booster's 80.8 MN.
		"RAPTOR3": {
			"name": "Raptor 3", "prop": "CH4/LOX",
			"thrustVac": 2600e3, "ispSL": 330.0, "ispVac": 350.0, "throttleMin": 0.40, "gimbal": 15.0,
			"exitD": 1.30, "plume": "methalox",
		},
		# Raptor 3 Vacuum: 275 tf.
		"RAPTOR3_VAC": {
			"name": "Raptor 3 Vacuum", "prop": "CH4/LOX",
			"thrustVac": 2697e3, "ispSL": 200.0, "ispVac": 380.0, "throttleMin": 0.40, "gimbal": 0.0,
			"exitD": 2.40, "plume": "methalox",
		},
		"DPS": {
			"name": "LM Descent Engine", "prop": "Aerozine-50/N2O4",
			"thrustVac": 45040.0, "ispSL": 200.0, "ispVac": 311.0, "throttleMin": 0.10, "gimbal": 6.0,
			# The valve-erosion band. Guidance must sit either below 0.60 or above 0.925.
			"forbidden": [0.60, 0.925], "exitD": 1.52, "plume": "hypergolic",
		},
		"APS": {
			"name": "LM Ascent Engine", "prop": "Aerozine-50/N2O4",
			"thrustVac": 15600.0, "ispSL": 200.0, "ispVac": 311.0, "throttleMin": 1.0, "gimbal": 0.0,
			"exitD": 0.86, "plume": "hypergolic",
		},
		"SPS": {
			"name": "Service Propulsion System", "prop": "Aerozine-50/N2O4",
			"thrustVac": 91200.0, "ispSL": 200.0, "ispVac": 314.0, "throttleMin": 1.0, "gimbal": 6.0,
			"exitD": 2.24, "plume": "hypergolic",
		},
		"MLE": {
			"name": "Mars Descent Engine (MLE)", "prop": "Hydrazine",
			# Eight fixed MLEs steered by differential throttle, modelled as an equivalent
			# gimbal deflection.
			"thrustVac": 3060.0, "ispSL": 200.0, "ispVac": 210.0, "throttleMin": 0.20, "gimbal": 5.0,
			"exitD": 0.20, "plume": "monoprop",
		},
		"NEXT_ION": {
			"name": "NEXT gridded ion", "prop": "Xenon",
			# 237 mN at 6.9 kW, Isp 4190 s. Four orders of magnitude below a Merlin, and
			# that is the whole character of the vehicle it flies on.
			"thrustVac": 0.237, "ispSL": 4190.0, "ispVac": 4190.0, "throttleMin": 0.10, "gimbal": 2.0,
			"electric": true, "powerW": 6900.0, "exitD": 0.36, "plume": "ion",
		},
		"SPIN_DRIVE": {
			"name": "Astrophage spin drive", "prop": "Astrophage",
			# A PHOTON ROCKET, derived: astrophage stores ~9e16 J/kg, c² to two figures, so the
			# exhaust is light, v_e = c, Isp = c/g₀ = 3.06e7 s. Throttled to hold a constant
			# proper acceleration (1.5 g), so vessel.gd sets F = m·a and ṁ = F/c
			# (photon_output; cruise in relativity.gd). thrustVac is the plate's ceiling.
			"thrustVac": 3.1e7, "ispSL": 3.0570e7, "ispVac": 3.0570e7, "throttleMin": 0.001,
			# Aperture 1.64 m: thrust is P/c, so the exit is sized by radiated power, not an
			# expansion ratio. The plume scales from it too.
			"gimbal": 0.0, "photon": true, "holdAccel": 1.5 * 9.80665, "exitD": 1.64, "plume": "spin",
		},
		"BEETLE_DRIVE": {
			"name": "Beetle spin drive", "prop": "Astrophage",
			"thrustVac": 1.4e5, "ispSL": 3.0570e7, "ispVac": 3.0570e7, "throttleMin": 0.001,
			"gimbal": 0.0, "photon": true, "holdAccel": 1.5 * 9.80665, "exitD": 0.9, "plume": "spin",
		},
		"DRACO": {
			"name": "Draco RCS", "prop": "MMH/NTO",
			"thrustVac": 400.0, "ispSL": 150.0, "ispVac": 300.0, "throttleMin": 0.05, "gimbal": 0.0,
			"exitD": 0.09, "plume": "hypergolic",
		},
	}

# A stage as a table row. `look` is only for craftmodel, kept beside the masses so
# the stage is described once.
static func stage(o: Dictionary) -> Dictionary:
	var eng = o.get("engine")
	var s := {
		"gimbalDeg": eng.get("gimbal", 0.0) if eng != null else 0.0,
		"sep": "jettison",
	}
	for k in o:
		s[k] = o[k]
	# Reference area for drag: the stage's own frontal area unless something
	# wider is stacked on it. The vessel takes the maximum over live stages.
	s["area"] = o["area"] if o.get("area") != null else PI * pow(o.D / 2.0, 2.0)
	return s

# DRAG TABLES. Cd against Mach on the stage's frontal area (`cdTable` nose first,
# `cdBase` falling base first); held beyond their ends.
# Boeing D5-15481-1, AS-504 Launch Vehicle Reference Trajectory vol. 1 (1968), fig. 3-2:
# total aerodynamic axial force at α = 0 on the 396 in diameter, F-1s firing, digitized
# from the ibiblio scan against its local gridlines (±0.01; below Mach 0.4 ±0.03). Its
# liftoff term (56.5 kN for the first 4 s) is left out.
const SATURN_SIC_CA := { "source": "Boeing D5-15481-1 fig. 3-2, S-IC flight configuration", "rows": [
	[0.0, 1.14], [0.05, 1.12], [0.08, 1.03], [0.10, 0.89], [0.13, 0.71], [0.15, 0.59], [0.18, 0.45],
	[0.20, 0.40], [0.25, 0.36], [0.30, 0.346], [0.35, 0.345], [0.40, 0.356], [0.50, 0.374],
	[0.60, 0.419], [0.70, 0.465], [0.80, 0.525], [0.90, 0.596], [1.00, 0.694], [1.10, 0.785],
	[1.20, 0.809], [1.30, 0.767], [1.40, 0.712], [1.50, 0.669], [1.75, 0.570], [2.00, 0.498],
	[2.25, 0.447], [2.50, 0.403], [2.75, 0.362], [3.00, 0.329], [3.50, 0.269], [4.00, 0.221],
	[4.50, 0.184], [5.00, 0.151], [5.50, 0.124], [6.00, 0.090], [6.50, 0.048], [7.00, -0.007],
	[7.50, -0.075], [8.00, -0.155]] }
const SATURN_SII_CA := { "source": "Boeing D5-15481-1 fig. 3-2, S-II flight configuration", "rows": [
	[5.0, 0.281], [6.0, 0.267], [7.0, 0.249], [8.0, 0.227]] }
# Bykerk & Horchler, CFD Analysis of a Re-Usable First Stage in the Transonic Regime,
# AFMC2024-35 (doi:10.5281/zenodo.14213423), table 2: total drag of DLR's RFZ model, a
# Falcon 9 first stage returning base first with engines off, on 10.52 m² (RANS).
const FALCON_S1_BASE_CD := { "source": "Bykerk & Horchler 2024 (AFMC2024-35) table 2, RFZ re-entry configuration", "rows": [
	[0.75, 1.014], [0.85, 1.063], [0.95, 1.178], [1.05, 1.502], [1.15, 1.616], [1.25, 1.664],
	[1.35, 1.699], [1.45, 1.725]] }

# VEHICLES
static var VEHICLES: Dictionary = _build_vehicles()

static func _build_vehicles() -> Dictionary:
	var E := ENGINES
	return {
	"lander": {
		"id":"lander", "name":"Cargo Lander (Interstellar-inspired)", "role":"cruiser", "launchFrom":"Earth",
		"era":"Interstellar · inspired design", "orbitAltitude":1000e3,
		"blurb":"An angular cargo shuttle with a broad glazed cabin, deep side pods and six aft manoeuvring outlets. Reference-judged 21.4 × 18.6 m reconstruction. Six 90 kN engines at an estimated 370 s Isp support orbital manoeuvres. A dorsal collar seats into the Expedition Ring's transverse berth.",
		"limits":{"maxQ":10e3,"maxG":3.0,"qAlpha":1e6,"heatLoad":0.0},
		"stages":[stage({"key":"cargo","name":"Cargo Lander","dry":26000.0,"prop":18000.0,
			"engine":{"name":"Cargo OMS (estimate)","prop":"Storable propellant","thrustVac":90000.0,
				"ispSL":320.0,"ispVac":370.0,"throttleMin":.05,"gimbal":3.0,"exitD":.94,"plume":"hypergolic"},
			"count":6,"L":21.4,"D":18.6,"sep":"none",
			"rcs":{"thrust":1200.0,"isp":290.0,"prop":500.0,"count":16},
			"look":{"skin":"white","lander":true}})],
	},
	"endurance": {
		"id":"endurance", "name":"Expedition Ring (Endurance-inspired)", "role":"cruiser", "launchFrom":"Earth",
		"era":"Interstellar · inspired design", "aerobrake":false, "orbitAltitude":1000e3,
		"blurb":"Twin Rangers and two transverse cargo Landers share the central hub. One pressure tunnel leads to the twelve ring modules. The 65 m envelope is judged from the 1:15 shooting miniature. A 30.5 m floor at 5 rpm gives 0.85 g; spin is prescribed and its angular momentum is not coupled to the hull. Estimated high-power plasma propulsion: twelve 25 kN outlets at 2 000 s Isp. The developer scenarios include Ranger spin matching and a kinematic Kerr orbit.",
		"limits":{"maxQ":1.0,"maxG":2.0,"qAlpha":1.0,"heatLoad":0.0},
		"stages":[stage({"key":"expedition","name":"Expedition Ring","dry":100000.0,"prop":50000.0,
			"engine":{"name":"Plasma drive (estimate)","prop":"Plasma propellant","thrustVac":25000.0,
				"ispSL":2000.0,"ispVac":2000.0,"throttleMin":.05,"gimbal":2.0,"exitD":1.90,"plume":"hydrolox"},
			"count":12,"L":29.2,"D":65.0,"sep":"none",
			"rcs":{"thrust":1200.0,"isp":300.0,"prop":1600.0,"count":24},
			"centrifuge":{"radius":30.5,"rpm":5.0,"walkSpeed":1.4,"at":[0.0,19.5,0.0]},
			"look":{"skin":"white","endurance":true,"rotors":1,"hubBase":18.7,"hubTop":28.4,"hubRadius":1.64,"axialAdapter":.80,
				"cargoCrosshead":-5.9,"cargoReach":5.75,"rangerSpacing":5.3,
				"ring":{"at":19.5,"centerRadius":27.0,"moduleSize":[10.4,7.6,8.3]}}})],
	},
	"discovery": {
		"id":"discovery", "name":"Jupiter Explorer (Discovery One-inspired)", "role":"cruiser", "launchFrom":"Earth",
		"era":"2001: A Space Odyssey · inspired design",
		"aerobrake":false,
		"finiteDeparture":true,
		"orbitAltitude":1000e3, "arrivalAltitudes":{"Jupiter":100e6},
		"blurb":"A command sphere and three pod berths at the end of a long, repeating service spine. The 103 m length follows miniature proportions at the existing pod's scale; published fictional lengths conflict. Estimated gas-core nuclear drive: three 100 kN engines, 4 000 s Isp. An enclosed 4.6 m centrifuge turns at 8 rpm (0.33 g). Rotor angular momentum is not coupled to attitude. Select Jupiter in the mission planner.",
		"limits":{"maxQ":1.0,"maxG":2.0,"qAlpha":1.0,"heatLoad":0.0},
		"stages":[stage({"key":"explorer","name":"Jupiter Explorer","dry":80000.0,"prop":80000.0,
			"engine":{"name":"Twin-outlet nuclear module (estimate)","prop":"Hydrogen",
				"thrustVac":100000.0,"ispSL":4000.0,"ispVac":4000.0,"throttleMin":0.10,
				"gimbal":2.0,"exitD":1.27,"plume":"hydrolox"},
			"count":3,"L":103.0,"D":11.44,"sep":"none",
			"rcs":{"thrust":3000.0,"isp":300.0,"prop":1600.0,"count":16},
			"centrifuge":{"radius":4.6,"rpm":8.0,"walkSpeed":1.4,"at":[0.0,95.6,0.0]},
			"look":{"skin":"white","discovery":true,"doors":3,"doorSwing":2.09439510239,"spineModules":11,"rotors":1,
				"reactorAft":8.7,"reactorFore":24.0,"antennaAt":34.0,
				"noseSealAllowance":.05,"bayRadius":1.45,"baySpacing":3.07,"bayZ":-1.65}})],
	},
	"ranger": {
		"id": "ranger", "name": "Survey Shuttle (Ranger-inspired)", "role": "cruiser", "launchFrom": "Earth",
		"era": "Interstellar · inspired design",
		"blurb": "A slender lifting-body shuttle with a 22-window canopy and two-seat flight deck. Reference-judged 17.9 × 8.35 m visual reconstruction. Estimated chemical propulsion and Shuttle-derived aerodynamics support orbital manoeuvres and a gliding runway return; the film's single-stage ascent is not claimed. C enters the cockpit; G lowers the gear.",
		"limits": {"maxQ": 35e3, "maxG": 4.0, "qAlpha": 1e12, "heatLoad": 1.2e9},
		"interior": {"asset": "res://assets/craft/ranger_interior.glb", "stage": "ranger",
			"eye": [-0.72, 7.135, 0.826], "forward": [0.0, 1.0, 0.0],
			"up": [0.0, 0.0, 1.0], "pitch": 0.0,
			# The port seat, fitted to the explorer (tools/seatcheck.gd): where the backrest meets
			# the cushion, the grip's middle, and the heel line of a foot on its pedal. The canopy
			# frame is 1.04 m up here, so this is as high as a helmet lets her sit.
			"seat": {"at": [-0.72, 7.02, 0.14], "recline": 0.16, "pan": 0.42, "deck": -0.257,
				"stick": [-0.72, 7.455, 0.40], "stickTilt": 0.20, "stickRadius": 0.019,
				"pedal": [0.17, 7.66], "pedalPitch": 0.52, "armrest": [0.32, 7.27, 0.352]},
			"lighting": {"color": [0.86, 0.90, 1.0], "energy": 0.30, "range": 4.2,
				"keys": [1, 4], "keyColor": [1.0, 0.90, 0.76], "keyEnergy": 2.1, "sourceRadius": 0.075,
				"fill": [0.24, 8.08, 0.47], "fillEnergy": 0.16, "fillRange": 2.0}},
		"stages": [stage({"key": "ranger", "name": "Survey Shuttle", "dry": 14500.0, "prop": 6000.0,
			"engine": {"name": "Survey OMS (estimate)", "prop": "Methalox",
				"thrustVac": 45000.0, "ispSL": 290.0, "ispVac": 360.0, "throttleMin": 0.05,
				"gimbal": 4.0, "exitD": 0.72, "plume": "methalox"},
			"count": 2, "L": 17.9, "D": 9.7, "area": 15.0, "sep": "none",
			"wings": {"span": 9.7, "area": 85.0, "clMax": 1.4},
			"legs": 3, "gear": {"vVert": 3.0, "vHoriz": 116.0, "point": [0.0, 3.7, -1.77], "nose": [0.0, 13.8, -1.77]},
			"rollout": {"mu": 0.025, "brakes": 4, "brakeTorque": 5600.0, "tyreR": 0.32, "pitchAccel": 0.6, "cgY": 6.8},
			"rcs": {"thrust": 900.0, "isp": 290.0, "prop": 300.0, "count": 16},
			"look": {"skin": "white", "ranger": true, "hullSpan": 8.35, "gearSwing": 1.57079632679, "flaps": 7}})],
	},
	"evapod": {
		"id": "evapod", "name": "EVA Pod (2001-inspired)", "role": "cruiser", "launchFrom": null,
		"era": "2001: A Space Odyssey · inspired design",
		"blurb": "A one-person work pod with twin articulated manipulators and a compact illuminated cockpit. A 2.06 m pressure sphere reconstructed from film references; interior proportions adapted to fit. Estimated propulsion: 400 N, 220 s specific impulse, 120 kg propellant; 1 200 kg dry. G deploys the arms. Cycle the camera for Interior.",
		"limits": {"maxQ": 200.0, "maxG": 2.0, "qAlpha": 100.0, "heatLoad": 0.0},
		"interior": {"asset": "res://assets/craft/evapod_interior.glb", "stage": "pod",
			"eye": [0.0, 1.34, -0.30], "forward": [0.0, 0.0, 1.0],
			"lighting": {"color": [1.0, 0.23, 0.13], "energy": 0.15, "range": 1.72,
				"keys": [0, 4], "keyColor": [1.0, 0.66, 0.49], "keyEnergy": 0.59, "sourceRadius": 0.045,
				"fill": [0.11, 1.01, 0.30], "fillEnergy": 0.095, "fillRange": 1.25}},
		"stages": [
			stage({"key": "pod", "name": "EVA pressure cabin", "dry": 1200.0, "prop": 120.0,
				"engine": {"name": "Pod manoeuvring thruster (estimate)", "prop": "Monopropellant",
					"thrustVac": 400.0, "ispSL": 220.0, "ispVac": 220.0, "throttleMin": 0.01,
					"gimbal": 0.0, "exitD": 0.18, "plume": "hypergolic"},
				"count": 1, "L": 2.06, "D": 2.06, "sep": "none",
				"rcs": {"thrust": 25.0, "isp": 220.0, "prop": 20.0, "count": 12},
				"look": {"skin": "white", "evapod": true, "arms": 8}}),
		],
	},

	# SATURN V — the expendable superheavy. Three stages, and the only vehicle
	# here whose third stage restarts to leave Earth entirely.
	"saturnv": {
		"id": "saturnv", "name": "Saturn V / Apollo", "role": "launch", "launchFrom": "Earth",
		"era": "1967–1973",
		"blurb": "Three stages, 2 970 t on the pad, 111 m tall. The S-IVB restarts for translunar injection; the CSM and LM ride under the fairing.",
		"limits": { "maxQ": 42e3, "maxG": 4.5, "qAlpha": 5e3, "heatLoad": 0.0 },
		"target": { "apoapsis": 185e3, "inclination": 32.5 },
		"stages": [
			# Dry mass with the small interstage ring that leaves with it at the first plane
			# (615 kg, AS-510 flight evaluation table 16-9).
			stage({ "key": "sic", "name": "S-IC", "dry": 137615.0, "prop": 2077000.0,
				"engine": E.F1, "count": 5, "L": 42.0, "D": 10.06, "cdTable": SATURN_SIC_CA,
				"look": { "skin": "white", "pattern": "saturn", "fins": 4, "flatTop": true, "fixedGimbals": [0],
					# Separation (docs/physics/stage-separation.md): eight retros in pairs in the
					# engine fairings, 7.5° off the axis, firing forward out of the fairings' noses
					# (MSFC-MAN-503 fig. 4-25). `thrust` is per pair, N; sites are [y, r, az°].
					# The S-II's four ullage rockets push the stack meanwhile: 101 kN each, 10° out,
					# 3.7 s from 0.2 s before the separation signal.
					# The four outboard F-1s' thrust decay, as a fraction of their 7,067,700 lbf at
					# cutoff against s after it (AS-510 flight evaluation fig. 5-4, read off the
					# plot); the stage separates 0.7 s after cutoff.
					"sep": { "motors": { "thrust": 782.1e3, "web": 0.633, "cant": 7.5, "exitD": 0.39,
							"sites": [[10.8, 4.53, 45.0], [10.8, 4.53, 135.0], [10.8, 4.53, 225.0], [10.8, 4.53, 315.0]] },
						"stack": { "thrust": 397.8e3, "dir": [0.0, 1.0, 0.0], "start": -0.2, "time": 3.7 },
						"residual": { "thrust": 31.438e6, "from": 0.7, "curve": [[0.67, 0.030], [0.75, 0.0229],
							[0.83, 0.0208], [1.0, 0.0210], [1.19, 0.0233], [1.5, 0.0203], [2.0, 0.0162],
							[2.5, 0.0144], [3.0, 0.0131], [3.5, 0.0115], [4.0, 0.0094], [4.5, 0.0054],
							[4.85, 0.0]] } } } }),
			# The S-II's aft interstage: the dual-plane separation leaves it on the S-II, over
			# the J-2s, and drops it 30.5 s after S-IC cutoff, 29.8 s after the first plane
			# (MSFC-MAN-503 fig. 2-1). 3,504 kg (AS-510 table 16-9). The S-II's ullage
			# rockets ride on it.
			stage({ "key": "sii_aft_is", "name": "S-II aft interstage", "dry": 3504.0, "prop": 0.0,
				"engine": null, "count": 0, "L": 1.5, "D": 10.06, "cdTable": SATURN_SII_CA,
				"jettisonAt": { "afterBelow": 29.8 },
				"look": { "ring": true } }),
			stage({ "key": "sii", "name": "S-II", "dry": 36200.0, "prop": 443000.0,
				"engine": E.J2, "count": 5, "L": 24.9, "D": 10.06, "cdTable": SATURN_SII_CA,
				"rcs": { "thrust": 3300.0, "isp": 190.0, "prop": 400.0, "count": 8 },
				"look": { "skin": "white", "interstage": 2.0, "fixedGimbals": [0],
					# Four 154.8 kN retros, 1.52 s, 90° apart in the aft end of the S-IVB's
					# interstage (it stays with the S-II), nozzles 9.5° out (MSFC-MAN-503 p. 5-25).
					# Their clocking is unpublished. The S-IVB's two 15.1 kN ullage rockets push
					# the stack for 3.87 s from 0.1 s before the signal.
					"sep": { "motors": { "thrust": 154.8e3, "web": 1.52, "cant": 9.5, "exitD": 0.23,
							"sites": [[25.2, 4.75, 0.0], [25.2, 4.75, 90.0], [25.2, 4.75, 180.0], [25.2, 4.75, 270.0]] },
						"stack": { "thrust": 30.16e3, "dir": [0.0, 1.0, 0.0], "start": -0.1, "time": 3.87 } } } }),
			stage({ "key": "sivb", "name": "S-IVB", "dry": 13500.0, "prop": 109500.0,
				"engine": E.J2, "count": 1, "L": 17.8, "D": 6.60, "restarts": 1,
				# The auxiliary propulsion modules — also what settles the propellant
				# before the restart for translunar injection.
				"rcs": { "thrust": 654.0, "isp": 274.0, "prop": 250.0, "count": 6 },
				# The spacecraft-LM adapter: a cone from 6.6 m to 3.9 m, the LM folded inside.
				"look": { "skin": "white", "band": "black", "aftSkirt": true, "interstage": 6.5 } }),
			stage({ "key": "csm", "name": "CSM \"Columbia\"", "dry": 11900.0, "prop": 18410.0,
				"engine": E.SPS, "count": 1, "L": 11.0, "D": 3.9, "sep": "none",
				"rcs": { "thrust": 445.0, "isp": 290.0, "prop": 550.0, "count": 16 },
				"look": { "skin": "metal", "capsule": true, "dish": true, "radiators": true } }),
		],
		# Carried inside the spacecraft-LM adapter and extracted after TLI. It is a
		# vehicle in its own right (see `lm`), listed here so the stack has its mass.
		"carries": { "vehicle": "lm", "mass": 15200.0, "at": "sivb" },
	},

	# FALCON 9 BLOCK 5. The first stage separates at ~65 km with a third of its Δv left
	# for coming back.
	"falcon9": {
		"id": "falcon9", "name": "Falcon 9 Block 5", "role": "launch", "launchFrom": "Earth",
		"era": "2018–",
		"blurb": "Nine Merlins, a recoverable first stage with grid fins and legs, and a hoverslam that has to be solved for rather than scripted — minimum throttle gives TWR > 1, so it cannot hover.",
		"limits": { "maxQ": 45e3, "maxG": 6.0, "qAlpha": 5e3, "heatLoad": 180e6 },
		"target": { "apoapsis": 200e3, "inclination": 28.5 },
		"stages": [
			stage({ "key": "f9s1", "name": "Stage 1", "dry": 22200.0, "prop": 411000.0,
				"engine": E.MERLIN1D, "count": 9, "L": 41.2, "D": 3.66, "cdBase": FALCON_S1_BASE_CD,
				"recover": "droneship", "gridFins": 4, "legs": 4,
				# Legs rated above Apollo's: a hoverslam arrives with no margin.
				"gear": { "vVert": 6.0, "vHoriz": 2.0 },
				"rcs": { "thrust": 400.0, "isp": 70.0, "prop": 400.0, "count": 8 },
				# Reserve held back for boostback, entry and landing. Not invented: it
				# is what a droneship profile actually keeps, ~8% of the load.
				"reserve": 0.08,
				"look": { "skin": "white", "soot": true, "octaweb": true, "interstage": 4.0,
						"interstageSkin": "black" } }),
			stage({ "key": "f9s2", "name": "Stage 2", "dry": 4000.0, "prop": 111500.0,
				"engine": E.MVAC, "count": 1, "L": 13.8, "D": 3.66, "restarts": 2,
				# Cold-gas N₂ RCS: the gimbal only has authority while thrusting.
				"rcs": { "thrust": 220.0, "isp": 70.0, "prop": 400.0, "count": 8 },
				"look": { "skin": "white", "nozzleExt": true } }),
			stage({ "key": "f9fair", "name": "Payload fairing", "dry": 1900.0, "prop": 0.0,
				"engine": null, "count": 0, "L": 13.1, "D": 5.2, "sep": "fairing",
				# Free-molecular heating below ~1135 W/m² is the real criterion, not an
				# altitude — so a lofted ascent sheds it earlier, as it should.
				"jettisonAt": { "heat": 1135.0 },
				# Pneumatic pushers on the seam push the halves apart (Falcon User's Guide §2.4).
				# Their speed is unpublished; ~10 m/s for a 5.4 m Ariane 5 half stands in.
				"look": { "fairing": true, "sep": { "push": 10.0 } } }),
			stage({ "key": "f9pl", "name": "Payload", "dry": 13000.0, "prop": 0.0,
				"engine": null, "count": 0, "L": 5.0, "D": 3.4, "sep": "none",
				# The payload rides inside the fairing.
				"look": { "satellite": true, "arrays": 2, "arrayCover": "f9fair", "mount": { "y": 61.0 } } }),
		],
	},

	# SPACE SHUTTLE: the orbiter's engines light on the pad and burn to cutoff, fed from
	# a tank it throws away.
	"shuttle": {
		"id": "shuttle", "name": "Space Shuttle", "role": "launch", "launchFrom": "Earth",
		"era": "1981–2011",
		"blurb": "Two solids that cannot be shut down, three engines fed from a tank that is not part of the orbiter, and a wing that only matters for the last twenty minutes of the mission.",
		# The guidance holds 88% of maxG, which is the Shuttle's 3 g ascent limit.
		"limits": { "maxQ": 45e3, "maxG": 3.41, "qAlpha": 4e3, "heatLoad": 900e6 },
		"target": { "apoapsis": 300e3, "inclination": 51.6 },
		# Heads-down from tower clear, heads-up for TDRS late in the burn (flown from 1998).
		"ascentRoll": { "headsUpAt": 345.0 },
		# First-stage steering is an I-loaded attitude table against relative speed, held
		# at pad attitude until 127 ft/s (JSC-10559 §2.2). The table lofts: once the solids
		# go, the stack's thrust barely exceeds its weight, so they make the climb.
		# v₀ fits the nominal SRB staging state, 155,315 ft at T+124 s (table 2.2-I);
		# docs/physics/srb-separation.md#ascent.
		# The SSMEs' throttle bucket is an I-load too: 65% RPL from 658 to 1,358 ft/s relative
		# (table 2.2-I), as a fraction of full throttle (104.5% RPL). The engines' 67% floor
		# holds it there (docs/physics/srb-separation.md#ascent).
		"ascent": { "pitchStart": 38.7, "turnV0": 760.0,
			"bucketFrom": 200.56, "bucketTo": 413.92, "bucketLevel": 0.65 / 1.045 },
		"stages": [
			stage({ "key": "srb", "name": "SRB pair", "dry": 172000.0, "prop": 1004000.0,
				"engine": E.SRB_RSRM, "count": 2, "L": 45.5, "D": 3.71, "liftoff": true,
				# Side by side, the stack meets the air with its tank, both solids and the
				# orbiter: the sum of their frontal areas, m².
				"area": PI / 4.0 * (8.40 * 8.40 + 2.0 * 3.71 * 3.71 + 5.6 * 5.6),
				# A solid cannot be throttled or shut down. Once lit, it burns out.
				"look": { "skin": "white", "srb": true, "mount": { "y": 1.1 }, "pieces": 2,
					# Separation motors, four forward and four aft per booster (TM X-64967;
					# docs/physics/srb-separation.md): thrust per cluster of four, s timing; the
					# resultant is 40° off the axis and 20° off the inboard line toward the orbiter,
					# so each cluster's site [y, skin radius, az°] in the booster's frame sits at
					# az 160° (the starboard booster; port mirrors). XB 390 frustum, XB 1884.5 aft
					# skirt. `exitD` the cluster's merged exhaust, m; `cgY` the spent case's
					# mid-length (no published inert c.g.); `rates` the memo's nominal (P, Q, R)
					# deg/s 3 s after separation. `residual` each booster's own thrust at separation,
					# 30,000 lbf (memo §II.E), blowing down with the time constant its 50 psia cue
					# 2.5 s earlier implies (docs/physics/srb-separation.md#residual-thrust).
					"sep": { "motors": { "thrust": 332.1e3, "ignite": 0.09, "web": 0.75, "tail": 0.107,
							"cant": 40.0, "sites": [[40.67, 1.78, 160.0], [2.71, 2.25, 160.0]], "exitD": 0.65 },
						"cgY": 20.7, "rates": { "starboard": [-1.1, -11.96, 6.49], "port": [3.22, -8.21, 3.30] },
						"residual": { "thrust": 133.4e3, "tau": 1.33 } },
					# Recovery (Fall; docs/physics/srb-separation.md#recovery). Baroswitch
					# altitudes, m, from KSC FS-2004-07-012's timeline; `at` the attach height
					# on the booster, m (XB 326 frustum top, XB 402 forward skirt). Drag areas,
					# m², from flown states: the drogue from STS-1–3 at main deployment
					# (TM-82490), the 136 ft mains from their 75 ft/s nominal impact (Bacchus
					# 1985). Reefing [s after deployment, fraction of full drag area]: the
					# drogue's 60/80% and the drop-test disreef times (Bacchus fig. 3, fig. 16);
					# the mains' 20/40% are Ares I's, built like the SRB's (Schmidt 2009).
					# `reach` to the canopy apex: 250 ft for the mains (TM-82490), the others
					# scaled by diameter. `float` the forward end's height afloat (KSC).
					"fall": { "name": "booster", "noseCap": { "alt": 4877.0, "mass": 230.0 },
						"drogue": { "delay": 1.0, "CdA": 118.0, "D": 16.46, "reach": 30.2, "at": 42.30,
							"reef": [[0.0, 0.6], [6.86, 0.8], [11.86, 1.0]], "pilot": 3.51 },
						"frustum": { "alt": 1966.0, "mass": 2400.0 },
						"mains": { "count": 3, "delay": 2.33, "CdA": 2360.0, "D": 41.45, "reach": 76.2, "at": 40.37,
							"spread": 13.3, "reef": [[0.0, 0.2], [9.65, 0.4], [16.65, 1.0]] },
						"float": 9.14 } } }),
			stage({ "key": "et", "name": "External Tank + SSME", "dry": 26500.0, "prop": 719000.0,
				"engine": E.RS25, "count": 3, "L": 46.9, "D": 8.40,
				"area": PI / 4.0 * (8.40 * 8.40 + 5.6 * 5.6),
				# The SSMEs light with the solids and burn six minutes past them (`liftoff`).
				"liftoff": true, "engineOn": "orbiter",
				# The SSMEs can't relight, so the tank drops 18 s after MECO and OMS inserts at apogee.
				"sepAfterCutoff": 18.0,
				# MECO leaves the perigee in the air so the tank re-enters: STS-31 cut off on
				# 330 × 48 nmi (its mission report), and OMS-2 raised the perigee.
				"disposalPerigee": 88.9e3,
				"rcs": { "thrust": 3870.0, "isp": 289.0, "prop": 800.0, "count": 44 },
				# Its aft dome is 365 in above the solids' nozzle exits (XS 2169 vs 2534).
				"look": { "skin": "foam", "tank": true, "mount": { "y": 10.379 },
					# At separation the orbiter translates −Z (+Z here, out of the bay) on four
					# forward and six aft down-firing 3.87 kN jets until it has 4 ft/s
					# (JSC-10559 §2.6.1.3, §4.3.1.12). Nothing else pushes the tank.
					"sep": { "stack": { "thrust": 38.7e3, "dir": [0.0, 0.0, 1.0], "dv": 1.219 } },
					# On through entry (Fall): STS-31's tank tumbled at 8.6–8.8°/s in the air and
					# ruptured at 247,935 ft (Snyder & Pitts 1992; Maley's observation).
					"fall": { "name": "External Tank", "tumble": 8.7, "breakup": 75570.0 } } }),
			stage({ "key": "orbiter", "name": "Orbiter + payload", "dry": 99000.0, "prop": 10800.0,
				"engine": E.SPS, "count": 2, "L": 37.24, "D": 5.6, "sep": "none",
				"wings": { "span": 23.8, "area": 250.0, "clMax": 1.4 },
				# Nose and main gear. Main-gear sink rate 9.6 ft/s, tyres rated to 225 kt
				# (JSC-12770 vol. 10D); `point` is the main tyres' contact patch in the stage
				# frame (Xo 1180, Zo 150), `nose` the nose tyres' (Xo 470, Zo 160).
				"legs": 3, "gear": { "vVert": 2.9, "vHoriz": 116.0, "point": [0.0, 13.26, -6.35], "nose": [0.0, 31.30, -6.10] },
				# Rollout (JSC-23266 §4.8–4.14, App. C): rolling friction 0.025 on concrete;
				# four brakes at the nominal procedure's ~25,000 ft-lb each on 44.5 in tyres;
				# the derotation's pitch rate ramps in at the beep trim's 0.6°/s². `cgY` puts the
				# c.g. at Xo 1090 (1076.7–1109 flown, Meyerson AIAA 2001-2051).
				"rollout": { "mu": 0.025, "brakes": 4, "brakeTorque": 33895.0, "tyreR": 0.565,
					"pitchAccel": 0.6, "cgY": 15.55 },
				# Drag chute, flown from STS-49: a 40 ft conical ribbon canopy, free-stream C_D
				# 0.575 times a wake factor of 0.65–0.9 behind the orbiter, reefed to 40% of its
				# drag area (Meyerson). Seconds after the button: mortar 1, reefed 2.5, disreef 6
				# (JSC-23266 §5.3.6.7); the fill after disreef is an estimate.
				"dragChute": { "D0": 12.19, "Cd": 0.575, "wake": 0.8, "reef": 0.4,
					"mortar": 1.0, "reefed": 2.5, "disreef": 6.0, "fill": 0.5 },
				# Alone it flies at 40° α by design, under 2.5 g and ~16 kPa on the way down.
				"soloLimits": { "maxQ": 25e3, "maxG": 3.0, "qAlpha": 1e12, "heatLoad": 1.2e9 },
				"rcs": { "thrust": 3870.0, "isp": 289.0, "prop": 1460.0, "count": 44 },
				# The datum is the fin's tip (Xo 1702.2, L behind the Xo 236 nose). Xo = XS − 741
				# puts it 91 in above the solids' nozzle exits; the payload bay axis (Zo 400) is
				# 336.5 in off the tank's (News Reference, coordinate system). Doors: the
				# payload bay's two, open in orbit. Flaps: the body flap, the four elevons
				# and the speed brake's two halves.
				"look": { "skin": "tiles", "orbiter": true, "flaps": 7, "doors": 2, "gearSwing": 1.5708, "staticEngines": true,
					"mount": { "y": 3.414, "z": 8.547 } } }),
		],
	},

	# SUPER HEAVY / STARSHIP V3 (Block 3, first flown May 2026) — both halves come back,
	# which makes it the only vehicle here with two landings per flight. 124.4 m stacked.
	"starship": {
		"id": "starship", "name": "Starship / Super Heavy", "role": "launch", "launchFrom": "Earth",
		"era": "2026– (V3)",
		"blurb": "V3: 33 Raptor 3s under 3 650 t of methalox, the hot-staging interstage built into the booster and three grid fins that double as catch points. Both stages return: the booster to the tower, the ship belly-first through the atmosphere, flaps steering, then flipped upright in the last seconds.",
		"limits": { "maxQ": 45e3, "maxG": 4.0, "qAlpha": 6e3, "heatLoad": 1.4e9 },
		"target": { "apoapsis": 250e3, "inclination": 28.5 },
		"stages": [
			# 72.3 m with its engines (L is the body above them). Its dry mass is not
			# published: V2's 275 t, less the jettisoned ring and the engine shrouds.
			stage({ "key": "sh", "name": "Super Heavy", "dry": 265000.0, "prop": 3650000.0,
				"engine": E.RAPTOR3, "count": 33, "L": 70.9, "D": 9.0,
				"recover": "tower", "gridFins": 3, "reserve": 0.06,
				"rcs": { "thrust": 8000.0, "isp": 80.0, "prop": 3000.0, "count": 8 },
				# Returning alone (Vehicles.booster_return; docs/physics/booster-catch.md).
				# The V3 catch points are the port and starboard grid fins, 3.4 m below
				# the top (FIN_Y in model_sources/blender/starship.py): 67.5 / 70.9. The
				# tolerances, base clearance and landing propellant are estimates: none
				# are published.
				"catch": { "pinFrac": 0.952, "radius": 1.5, "vVert": 3.0, "vHoriz": 1.0,
					"baseClear": 8.0, "prop": 130000.0 },
				# Inner 13, then the centre 3 (SpaceX's flight descriptions).
				"landingEngines": [13, 3],
				# Falling engines first the load is axial: about 5 g peak on the flown
				# unpowered descent (webcast), well past the stack's 45 kPa ascent max-Q.
				# That descent peaks near 210 kPa in this drag model; the limit above it
				# is an estimate.
				"returnLimits": { "maxQ": 350e3, "maxG": 6.5, "qAlpha": 6e3, "heatLoad": 1.4e9 },
				"look": { "skin": "steel", "superHeavy": true, "fixedGimbals": range(13, 33) } }),
			# 1 600 t of propellant (V3). Dry mass unpublished; V2's was 85 t, and V3 is longer
			# in its tanks and carries docking hardware.
			stage({ "key": "ss", "name": "Starship", "dry": 100000.0, "prop": 1600000.0,
				"engine": E.RAPTOR3, "count": 3, "vacEngine": E.RAPTOR3_VAC, "vacCount": 3,
				"L": 52.1, "D": 9.0, "recover": "tower", "restarts": 3,
				"rcs": { "thrust": 6000.0, "isp": 300.0, "prop": 2000.0, "count": 12 },
				"flaps": 4, "heatShield": { "area": 400.0, "ablator": false, "tiles": true },
				# On its own it enters and falls broadside by design: no q·α limit; the
				# q and g ceilings are estimates (entry peaks near 15 kPa and 3 g).
				"soloLimits": { "maxQ": 60e3, "maxG": 6.0, "qAlpha": 1e12, "heatLoad": 1.4e9 },
				"look": { "skin": "steel", "starship": true } }),
		],
	},

	# APOLLO LM — the lander, and the only crewed vehicle ever built that could
	# not fly in an atmosphere at all.
	"lm": {
		"id": "lm", "name": "Apollo Lunar Module", "role": "lander", "launchFrom": "Moon",
		"era": "1969–1972", "airless": true,
		"blurb": "Two stages: a throttleable descent stage that lands, and an ascent stage that uses it as a launch pad. Descent follows the real P63 / P64 / P66 program sequence and its published gate conditions. Landed, U deploys the Lunar Roving Vehicle the J missions carried; W A S D drive it.",
		# Apollo 15–17 carried the LRV folded in the descent stage's quadrant 1 (sim/surface/rover.gd).
		"rover": "lrv",
		"limits": { "maxQ": 1e9, "maxG": 6.0, "qAlpha": 1e9, "heatLoad": 0.0 },
		"stages": [
			stage({ "key": "des", "name": "Descent stage", "dry": 2134.0, "prop": 8248.0,
				"engine": E.DPS, "count": 1, "L": 3.05, "D": 4.27, "legs": 4,
				"gear": { "vVert": 3.0, "vHoriz": 1.2 },       # the qualified Apollo rating
				"rcs": { "thrust": 445.0, "isp": 290.0, "prop": 287.0, "count": 16 },
				"look": { "skin": "mli-gold", "octagon": true, "legs": true, "fixedLegs": true, "ladder": true } }),
			stage({ "key": "asc", "name": "Ascent stage", "dry": 2150.0, "prop": 2376.0,
				"engine": E.APS, "count": 1, "L": 3.76, "D": 4.29, "sep": "none",
				"rcs": { "thrust": 445.0, "isp": 290.0, "prop": 287.0, "count": 16 },
				"look": { "skin": "mli-gold", "cabin": true, "windows": 2, "dish": true } }),
		],
		# Apollo's own descent program, with the gate conditions from LUMINARY 1A.
		"descent": {
			"pdi":    { "alt": 15240.0, "vHoriz": 1697.0, "range": 457000.0 },
			"hiGate": { "alt": 2377.0, "range": 7000.0, "vVert": -45.0, "vHoriz": 129.0 },
			"loGate": { "alt": 30.0, "range": 11.0 },
			"touchdown": { "vVert": -1.0, "vHoriz": 0.5 },
		},
	},

	# MARS SKY CRANE — an aeroshell, a supersonic parachute, a rocket-powered
	# descent stage and a rover on cables. Four separations in seven minutes.
	"skycrane": {
		"id": "skycrane", "name": "Mars EDL — Sky Crane", "role": "lander", "launchFrom": "Mars",
		"era": "2012, 2021",
		"blurb": "Entry at 5.8 km/s behind a heat shield, a supersonic chute at 420 m/s, a free fall out of the backshell, a powered divert clear of it to flat ground, then a descent stage that lowers the rover on cables and flies away to crash somewhere else. Down, U takes Perseverance's wheel: W A S D drive, G puts the arm's turret on the ground ahead, C cycles to the mast camera. Then I sets Ingenuity down and flies it: W S and A D, E to climb and Q to descend.",
		# The rover is the stage that touched down: it drives off from where it stands (sim/surface/rover.gd).
		"rover": "perseverance", "roverOffset": 0.0,
		# No authored model: the rover drawn is the one that drives (RoverModel), the descent stage and the
		# bridles CraftModel's and SkyCraneRig's.
		"procedural": true,
		# A Mars entry really does peak near 15 g — Curiosity's did — so the
		# structural limit has to be above the nominal entry, not at it.
		"limits": { "maxQ": 22e3, "maxG": 20.0, "qAlpha": 8e3, "heatLoad": 120e6 },
		"stages": [
			# 385 kg of heat shield, 349 of backshell and parachute, and the 150 of ballast whose offset trims it: an
			# MSL-like mission's 3152 kg at entry (Saranathan 2024, arXiv 2412.07960, table 3) to a kilogram.
			stage({ "key": "shell", "name": "Aeroshell", "dry": 884.0, "prop": 0.0,
				"engine": null, "count": 0, "L": 2.7, "D": 4.5, "sep": "jettison",
				# MSL's PICA tiles, 31.75 mm (Edquist et al. 2014); ρ 265 kg/m³ and an effective
				# heat of ablation of 50 MJ/kg, an estimate for a charring ablator at ~1 MW/m².
				"blunt": true, "heatShield": { "area": 15.9, "ablator": true, "mass": 385.0, "noseR": 1.125,
					"thickness": 0.03175, "rho": 265.0, "qstar": 5.0e7 },
				# An offset centre of mass trims the capsule to a lifting attitude.
				# L/D 0.24 is the flown value for the MSL aeroshell.
				"lift": { "LD": 0.24 }, "ballast": 150.0,
				# 21.5 m nominal diameter (NASA). Cd 0.62 is an estimate: on it the stack comes down at 81 m/s at
				# 2.1 km against the press kit's 85 (docs/physics/sky-crane.md).
				"chute": { "area": 363.0, "D0": 21.5, "deployMach": 1.7, "deployQ": 750.0, "Cd": 0.62 },
				# The backshell leaves on its parachute: its own drag, not the stack's acceleration alone.
				"look": { "skin": "ablator", "aeroshell": true, "sep": { "canopy": { "CdA": 225.0 } } } }),
			stage({ "key": "desc", "name": "Descent stage", "dry": 829.0, "prop": 390.0,
				"engine": E.MLE, "count": 8, "L": 2.0, "D": 3.2, "sep": "skycrane",
				"rcs": { "thrust": 60.0, "isp": 220.0, "prop": 25.0, "count": 8 },
				# Drawn in the aeroshell's stack above the rover (SkyCraneRig): the bridle plane on her deck.
				"look": { "skin": "metal", "skycrane": true, "enginesPerPivot": 2, "mount": { "y": 2.35 } } }),
			stage({ "key": "rover", "name": "Rover", "dry": 1025.0, "prop": 0.0,
				"engine": null, "count": 0, "L": 2.2, "D": 2.7, "sep": "none",
				# The six wheels ARE the landing gear — the rover is lowered onto them
				# on cables and they take the touchdown load. It has no other legs.
				"legs": 6, "gear": { "vVert": 3.0, "vHoriz": 1.0 },
				# Drawn under the descent stage inside the aeroshell, her wheels clear of the heat shield; once the
				# shell has gone the stack is drawn from her wheels (SkyCraneRig's datum).
				"look": { "skin": "metal", "rover": true, "fixedLegs": true, "rtg": true, "mount": { "y": 1.05 }, "datum": true } }),
		],
		"edl": {
			"entry":      { "alt": 125000.0, "v": 5800.0, "fpa": -15.5 },
			# Perseverance opened it at 420 m/s (press kit); its air at 11 km was not this model's, so not its Mach.
			"chute":      { "mach": 1.7, "speed": 420.0, "altMax": 11000.0 },
			# Above `alignV` (m/s) the lift is banked, at the angle that opens the parachute at Perseverance's entry + 240 s
			# (a constant bank standing in for range control's modulation); below it, where the review of Mars
			# entry guidance has range control end, heading alignment flies it mostly up.
			"entryBank":  { "range": 49.0, "alignV": 1100.0, "align": 15.0 },
			# Perseverance's press kit: the heat shield 20 s after the parachute, the backshell at 2.1 km.
			"shieldJett": { "after": 20.0 },
			# `drop`: Tianwen-1 lit its engine about 1 s after its backshell went (Huang et al. 2022).
			"backshell":  { "alt": 2100.0, "v": 50.0, "drop": 1.0 },
			# The divert leaves the old trajectory's plane by MSL's 300 m, and no more than the 600 m
			# Perseverance could shift its touchdown; then straight down at MSL's 32 m/s.
			"divert":     { "min": 300.0, "max": 600.0, "vVert": 32.0 },
			# MSL's rover separation: the descent stage 18.6 m up, 0.75 m/s, 7.5 m of bridle. `stageY` and
			# `wheelsY` are the mounts of the descent stage and the rover in the stack; `payout`, m/s, is an estimate.
			"skycrane":   { "alt": 18.6, "cable": 7.5, "vTouch": -0.75, "payout": 1.0, "stageY": 2.35, "wheelsY": 1.05 },
		},
	},

	# APOLLO COMMAND MODULE — the return: Apollo 11's entry, two drogues, three mains, and the
	# Pacific. It floats (sim/surface/surface_sea.gd): down, G inflates the uprighting bags.
	"apollocm": {
		"id": "apollocm", "name": "Apollo Command Module — return", "role": "lander", "launchFrom": "Earth",
		"era": "1968–1975",
		"blurb": "Columbia's return from the Moon: entry at 11 km/s with 0.3 of lift, two drogues at 7.3 km, three mains at 3.3 km, and the Pacific at 22 mph. It floats either way up, as Apollo 11 did, until G inflates the uprighting bags.",
		# No authored model: the outline that floats is the one drawn (sim/surface/capsule.gd).
		"procedural": true,
		"floats": true,
		# Apollo 11's entry peaked at 6.56 g (NASA SP-4029); the structure took far more.
		"limits": { "maxQ": 40e3, "maxG": 15.0, "qAlpha": 20e3, "heatLoad": 400e6 },
		"stages": [
			stage({ "key": "cm", "name": "Command Module \"Columbia\"", "dry": 4931.9, "prop": 0.0,
				"engine": null, "count": 0, "L": 3.2258, "D": 3.9116, "sep": "none",
				# Avcoat in a honeycomb, 2 in at the thickest (Wikipedia, "Apollo command and service
				# module"); ρ 512 kg/m³ and Q* 30 MJ/kg are estimates for it. The shield's sphere is the
				# stagnation radius.
				"blunt": true, "heatShield": { "area": 12.0, "ablator": true, "noseR": 4.694,
					"thickness": 0.0508, "rho": 512.0, "qstar": 3.0e7 },
				# Flown at L/D 0.30 (NASA SP-4029), banked to steer as the MSL aeroshell is.
				"lift": { "LD": 0.30 },
				# The drogues first; the mains are in `edl`.
				"chute": Capsule.DROGUE,
				"look": { "skin": "ablator", "cm": true } }),
		],
		"edl": {
			"entry": { "alt": 121920.0, "v": 11032.0, "fpa": -6.48 },
			# Baroswitches: drogues at 24,000 ft, mains at 10,700 ft (NASA).
			"chute": { "alt": 7315.0 },
			"mains": { "alt": 3261.0, "area": Capsule.MAINS.area, "Cd": Capsule.MAINS.Cd, "inflate": 8.0 },
		},
	},

	# DRAGONFLY — Titan's rotorcraft lander: Huygens' kind of entry, a parachute through 1.5 bar of
	# nitrogen, then out of the backshell to fly itself down (sim/surface/rotorcraft.gd).
	"dragonfly": {
		"id": "dragonfly", "name": "Dragonfly — Titan rotorcraft", "role": "lander", "launchFrom": "Titan",
		"era": "2034",
		"blurb": "NASA's octocopter for Titan: entry behind a heat shield, a parachute down through the haze, then out of its backshell 1.2 km up to fly itself to the dunes. Down, W S and A D fly it, E climbs and Q descends; in Titan's thick air and low gravity eight 1.35 m rotors lift 875 kg.",
		# No authored model: the flyer is drawn by RotorcraftModel once it is out of the shell.
		"procedural": true,
		"flyer": "dragonfly",
		"limits": { "maxQ": 30e3, "maxG": 25.0, "qAlpha": 10e3, "heatLoad": 200e6 },
		"stages": [
			# The entry system's mass and shield are estimates: a 3.75 m aeroshell, like the Mars ones.
			stage({ "key": "shell", "name": "Entry capsule", "dry": 1200.0, "prop": 0.0,
				"engine": null, "count": 0, "L": 2.2, "D": 3.75, "sep": "jettison",
				"blunt": true, "heatShield": { "area": 11.0, "ablator": true, "mass": 250.0, "noseR": 1.0,
					"thickness": 0.03, "rho": 265.0, "qstar": 5.0e7 },
				"chute": { "area": 120.0, "Cd": 0.6 },
				"look": { "skin": "ablator", "aeroshell": true } }),
			stage({ "key": "dragonfly", "name": "Dragonfly", "dry": 875.0, "prop": 0.0,
				"engine": null, "count": 0, "L": 1.75, "D": 3.85, "sep": "none",
				"look": { "dragonfly": true } }),
		],
		"edl": {
			# Huygens met Titan's air at 6.0 km/s, 65° down, at 1270 km (Lebreton et al. 2005). The flight's Titan
			# air is one 21 km scale height, steeper than the real extended upper air that held Huygens near
			# 12 g, so this enters at Huygens' speed but 30° down (an estimate: Dragonfly's angle is unpublished).
			"entry": { "alt": 600000.0, "v": 6000.0, "fpa": -30.0 },
			# Huygens' pilot chute opened at Mach 1.5 (Lebreton et al. 2005).
			"chute": { "mach": 1.5, "machOnly": true },
			# Out of the backshell at a height that is an estimate.
			"release": { "alt": 1200.0 },
		},
	},

	# TIME — the Titan Mare Explorer (Discovery finalist, 2012): Huygens' descent onto Ligeia Mare, then three
	# months afloat on liquid methane (sim/surface/time_capsule.gd).
	"time": {
		"id": "time", "name": "Titan Mare Explorer — Ligeia Mare", "role": "lander", "launchFrom": "Titan",
		"era": "proposed for 2023",
		"blurb": "The capsule NASA nearly sent to sail a sea of liquid methane: one 700 kg shape that enters behind its own heat shield, comes down under Huygens' kind of chutes for two hours, and floats on Ligeia Mare as a drifting buoy, rocking on waves that rise in Titan's light winds and low gravity.",
		# No authored model: the outline that floats is the one drawn.
		"procedural": true,
		"floats": "time",
		"limits": { "maxQ": 30e3, "maxG": 25.0, "qAlpha": 10e3, "heatLoad": 200e6 },
		"stages": [
			stage({ "key": "time", "name": "TiME capsule", "dry": 700.0, "prop": 0.0,
				"engine": null, "count": 0, "L": 1.6, "D": 2.9, "sep": "none",
				# Huygens' shield on its 2.7 m (AQ60 tiles, Lebreton et al. 2005) scaled to 2.9 m; ρ and Q* are
				# estimates. The nose sphere is the stagnation radius.
				"blunt": true, "heatShield": { "area": 6.6, "ablator": true, "noseR": 0.75,
					"thickness": 0.03, "rho": 280.0, "qstar": 5.0e7 },
				"chute": TimeCapsule.MAIN,
				"look": { "skin": "ablator", "time": true } }),
		],
		"edl": {
			# Huygens' speed at the top of the air, 30° down as Dragonfly's is here (the single-scale-height air).
			"entry": { "alt": 600000.0, "v": 6000.0, "fpa": -30.0 },
			# Huygens' main opened at Mach 1.5; its stabiliser took over 15 minutes later, near 110 km.
			"chute": { "mach": 1.5, "machOnly": true },
			"mains": { "alt": 110000.0, "area": TimeCapsule.STABILISER.area, "Cd": TimeCapsule.STABILISER.Cd, "inflate": 3.0 },
		},
	},

	# ION CRUISER — the interplanetary workhorse. 237 mN and months of burn: it
	# is the vehicle that makes the warp ladder necessary.
	"ioncruiser": {
		"id": "ioncruiser", "name": "Ion Cruiser (Dawn-class)", "role": "cruiser", "launchFrom": null,
		"era": "2007–",
		"blurb": "Three NEXT gridded ion engines and 425 kg of xenon. A quarter of a newton of thrust — a tenth the weight of a postcard — held for months at a time, which is why it can visit two main-belt worlds on one tank.",
		"limits": { "maxQ": 200.0, "maxG": 1.2, "qAlpha": 100.0, "heatLoad": 0.0 },
		"stages": [
			stage({ "key": "bus", "name": "Spacecraft bus", "dry": 747.0, "prop": 425.0,
				"engine": E.NEXT_ION, "count": 3, "L": 2.36, "D": 1.64, "sep": "none",
				"rcs": { "thrust": 0.9, "isp": 220.0, "prop": 45.0, "count": 12 },
				"solar": { "span": 19.7, "area": 36.4, "powerAU": 10000.0 },
				"look": { "skin": "mli-gold", "bus": true, "arrays": 2, "dish": true } }),
		],
	},

	# SOLAR SAIL, NASA's Solar Cruiser design (2019–2022): a 1653 m² aluminised
	# polyimide sail on four 29.5 m booms, about 100 kg in all. Its characteristic
	# acceleration at 1 AU, 2ρP/σ with ρ = 0.91, is 0.14 mm/s². No engine: starlight
	# alone (Vessel._radiation), steered by pointing the sail.
	"solarsail": {
		"id": "solarsail", "name": "Solar Sail (Solar Cruiser-class)", "role": "cruiser", "launchFrom": null,
		"procedural": true,    # no authored model: craftmodel's build_sail is the only one
		"era": "design, 2022",
		"blurb": "A sail forty metres on a side and thinner than a hair, on a spacecraft lighter than a person. Sunlight pushes on it with about 9 micronewtons per square metre at Earth's distance: a tenth of a millimetre per second squared, forever, with no propellant. Tilt it and the push turns with it; face it edge on and it stops.",
		"limits": { "maxQ": 1.0, "maxG": 0.1, "qAlpha": 1.0, "heatLoad": 0.0 },
		"stages": [
			stage({ "key": "sail", "name": "Sailcraft", "dry": 100.0, "prop": 0.0,
				"engine": null, "count": 0, "L": 0.9, "D": 0.9, "sep": "none",
				"rcs": { "thrust": 0.02, "isp": 70.0, "prop": 2.0, "count": 8 },
				"sail": { "area": 1653.0, "reflect": 0.91, "boom": 29.5 },
				"area": 1653.0,
				"look": { "skin": "mli-gold", "sail": true } }),
		],
	},

	# HAIL MARY, from the book and the 2026 film. With v_e = c, rapidity is
	# ln(mass ratio) = ln(21) = 3.05 (2000 t of fuel, a 100 t ship). Not enough to
	# flip-and-burn 11.9 ly to Tau Ceti (6.03 at 1.5 g), but enough to
	# accelerate–coast–decelerate: rapidity 1.52 (0.909 c, γ = 2.39), coast 10.1 ly,
	# turn over. 13.9 years Earth time, 6.6 ship time: the book's thirteen years.
	# relativity.gd solves for the coast fraction.
	"hailmary": {
		"id": "hailmary", "name": "Hail Mary", "role": "interstellar", "launchFrom": null,
		"era": "Project Hail Mary",
		"blurb": "104 m from drives to docking port: three astrophage tanks in a triangle round a drive drum, a train of crew modules (lab, dormitory, control room) between them, and two solar wings astern. Four spin drives on one thrust plane, 1.5 g and 2 000 t of fuel — enough to reach Tau Ceti in thirteen Earth years and six and a half aboard.",
		"limits": { "maxQ": 1e9, "maxG": 4.0, "qAlpha": 1e9, "heatLoad": 0.0 },
		"stages": [
			stage({ "key": "hm", "name": "Hail Mary", "dry": 100000.0, "prop": 2000000.0,
				# Four drives (one at each tank's tip, one on the axis), matching the model.
				# Proportions from the film; a suited figure on a module sets the scale.
				# D is the tanks' envelope; the wings span 104 m.
				"engine": E.SPIN_DRIVE, "count": 4, "L": 104.0, "D": 31.0, "sep": "none",
				"rcs": { "thrust": 2200.0, "isp": 300.0, "prop": 900.0, "count": 16 },
				"centrifuge": false,
				"look": { "skin": "panel-white", "hailmary": true, "tanks": 3, "beetles": 4 } }),
		],
		# Mission stars: distance in ly, J2000 `ra` (h) and `dec` (°) for the departure
		# direction (Spaceflight.mission_direction), and measured `lum`, `teff`, `radius`
		# since the star also lights the arrival.
		"missions": [
			{ "name": "Tau Ceti", "ly": 11.9, "accel": 1.5, "ra": 1.7345, "dec": -15.937,
			  "lum": 0.52, "teff": 5344.0, "radius": 0.793 },
			{ "name": "Proxima Centauri", "ly": 4.246, "accel": 1.5, "ra": 14.4953, "dec": -62.679,
			  "lum": 0.00155, "teff": 3042.0, "radius": 0.1542 },
			{ "name": "40 Eridani", "ly": 16.3, "accel": 1.5, "ra": 4.2544, "dec": -7.653,
			  "lum": 0.46, "teff": 5072.0, "radius": 0.812 },
		],
	},

	# BEETLE: the data-return probes, four in the Hail Mary's nose, small enough for the
	# trip home.
	"beetle": {
		"id": "beetle", "name": "Beetle probe", "role": "interstellar", "launchFrom": null,
		"era": "Project Hail Mary",
		"blurb": "A one-way courier: no crew, no life support, and a mass ratio the Hail Mary itself cannot reach. It is the only part of the mission that was always going to make it home.",
		"limits": { "maxQ": 1e9, "maxG": 20.0, "qAlpha": 1e9, "heatLoad": 0.0 },
		"stages": [
			stage({ "key": "beetle", "name": "Beetle", "dry": 850.0, "prop": 20000.0,
				"engine": E.BEETLE_DRIVE, "count": 1, "L": 4.2, "D": 2.4, "sep": "none",
				"rcs": { "thrust": 40.0, "isp": 240.0, "prop": 30.0, "count": 8 },
				"look": { "skin": "panel-white", "beetle": true } }),
		],
	},
	}

## A stack's first stage flying home alone for a tower catch, with its landing
## propellant and descent limits, or null when that stage has no catch spec. `id`
## stays the stack's, so the authored model and the launch complex are its own.
static func booster_return(key: String):
	var stack = VEHICLES.get(key)
	if stack == null or stack.stages.is_empty(): return null
	var s0: Dictionary = stack.stages[0]
	if s0.get("catch") == null: return null
	var st := s0.duplicate(true)
	st.prop = float(s0.catch.prop)
	st.sep = "none"
	var veh: Dictionary = stack.duplicate(false)
	veh.name = "%s return" % s0.name
	veh.role = "booster"
	veh.limits = s0.get("returnLimits", stack.limits)
	veh.stages = [st]
	veh.erase("target")
	return veh

const VEHICLE_ORDER := [
	"saturnv", "falcon9", "shuttle", "starship", "lm", "skycrane", "apollocm", "dragonfly", "time",
	"ioncruiser", "solarsail", "hailmary", "beetle", "evapod", "ranger", "discovery", "endurance", "lander",
]

# Ideal Δv of one stage, carrying everything above it. Derived, never stored. `pa`
# selects sea level or vacuum.
static func stage_delta_v(vehicle: Dictionary, index: int, pa: float = 0.0, extra_payload: float = 0.0) -> float:
	var st: Array = vehicle.stages
	var above := extra_payload
	for i in range(index + 1, st.size()):
		above += st[i].dry + st[i].prop
	var s: Dictionary = st[index]
	if s.get("engine") == null or s.prop <= 0.0: return 0.0
	# Parallel boosters burn alongside the stage above them, so their propellant
	# is not available to it; serial stages carry theirs whole.
	var m0: float = s.dry + s.prop + above
	var m1: float = s.dry + above + (s.prop * s.reserve if s.get("reserve", 0.0) else 0.0)
	var ve := Rocketry.G0 * Rocketry.isp_at(s.engine, pa)
	return ve * log(m0 / maxf(m1, 1.0))

static func total_delta_v(vehicle: Dictionary, extra_payload: float = 0.0) -> float:
	# First stage at sea level, the rest in vacuum: the usual quoted figure, within a
	# few percent of an integrated ascent.
	var a := 0.0
	for i in vehicle.stages.size():
		a += stage_delta_v(vehicle, i, 101325.0 * 0.4 if i == 0 else 0.0, extra_payload)
	return a

static func gross_mass(vehicle: Dictionary, extra_payload: float = 0.0) -> float:
	var a := extra_payload
	for s in vehicle.stages:
		a += s.dry + s.prop
	return a

## Pad thrust-to-weight (real launchers sit at 1.2–1.5).
static func pad_twr(vehicle: Dictionary, g_surf: float = 9.80665, extra_payload: float = 0.0, pa: float = 101325.0) -> float:
	return liftoff_thrust(vehicle, pa) / (gross_mass(vehicle, extra_payload) * g_surf)

## Sea-level thrust of everything lit at T-0. The launch check won't release below
## TWR 1.0.
static func liftoff_thrust(vehicle: Dictionary, pa: float = 101325.0) -> float:
	var F := 0.0
	var st: Array = vehicle.stages
	for i in st.size():
		var s: Dictionary = st[i]
		if s.get("engine") == null or not (i == 0 or s.get("liftoff", false)): continue
		# Through engine_output, which owns the pressure and grain terms (an RSRM starts at
		# 0.95 of its rating).
		F += Rocketry.engine_output(s.engine, s.count, pa, 1.0, 0.0).F
	return F

## A vehicle Dictionary by id (null if unknown).
static func get_vehicle(key: String):
	return VEHICLES.get(key)
