extends RefCounted

# Where things stand in the island's sky and how the Sun shines on a place on the Moon, by the same
# astronomy the Observatory uses (sim/observatory/). Research's dish, its lab and the summit's dome go by it.
# Angles are in degrees, distances in AU.

const LAT := 28.6
const LON := -68.
## The date the Solar preset opens on, which is the island's until Screens.now says another ("day", a
## Julian date at the island's midnight).
const DAY := 2451544.5
const AU_S := 499.004784
## Where the Voyagers were at J2000 and their yearly motion, ecliptic axes, from trajectory.tres. With the Sun's
## pull this keeps within .1 AU of that file for ten years either way.
const VOYAGERS := {
	"Voyager 1": [Vector3(-20.36421,-59.42266,43.07285),Vector3(-.455202,-2.931375,2.119625)],
	"Voyager 2": [Vector3(15.79192,-51.87693,-25.18558),Vector3(.920822,-2.065924,-2.451558)],
}
const PLANETS: Array[String] = ["Mercury","Venus","Mars","Jupiter","Saturn","Uranus","Neptune"]
## Voyager's transmitter, W, its antenna's gain and its wavelength's band (X), and how much of what falls on a
## dish 26 m across is caught.
const SENDS := 22.4
const GAIN := 63000.
const CATCHES := .6*PI*13.*13.
const AU_M := 1.495978707e11
## Noise of a cooled receiver, W in each hertz: Boltzmann's constant at 25 K.
const NOISE := 1.380649e-23*25.

## The moment by the screens' `now`. Its hours are the Sun's at the island's longitude.
static func moment(now: Dictionary) -> float:
	return float(now.get("day",DAY))+float(now.hour)/24.-LON/360.

static func site(jd: float) -> Dictionary:
	return EarthFrame.site(jd,deg_to_rad(LAT),deg_to_rad(LON),0.)

## Everything's direction and distance from the Earth's middle: {name: DVec3}, orrery axes.
static func bodies(jd: float) -> Dictionary:
	var out := {"Sun": SolarTheory.position(jd), "Moon": LunarTheory.position(jd)}
	var state := Observatory.solar_state(jd)
	var here: DVec3 = state.Earth[0].sub(state.Sun[0])
	for id in PLANETS: out[id] = state[id][0].sub(state.Earth[0])
	var years := (jd-EarthFrame.J2000)/365.25
	for id: String in VOYAGERS:
		var at: Vector3 = VOYAGERS[id][0]
		var p: Vector3 = at+VOYAGERS[id][1]*years-at*(.5*4.*PI*PI*years*years/pow(at.length(),3.))
		out[id] = DVec3.new(p.x,-p.z,p.y).sub(here)
	return out

## [altitude, azimuth from north through east, distance] of an orrery vector from `from`, a site().
static func seen(from: Dictionary, v: DVec3) -> Array:
	var way := EarthFrame.from_scene(v).sub((from.offset as DVec3).scaled(1./AU_M))
	var far := way.length()
	way = way.scaled(1./far)
	return [rad_to_deg(EarthFrame.altitude(from,way)),rad_to_deg(EarthFrame.azimuth(from,way)),far]

## The same of a fixed direction, right ascension and declination.
static func fixed(from: Dictionary, ra: float, dec: float) -> Array:
	var way := EarthFrame.radec_vec(deg_to_rad(ra),deg_to_rad(dec))
	return [rad_to_deg(EarthFrame.altitude(from,way)),rad_to_deg(EarthFrame.azimuth(from,way)),INF]

## What the dish follows: the far ones first while they are up, a planet, or else a source to check itself by.
static func target(jd: float, low: float) -> Dictionary:
	var from := site(jd)
	var at := bodies(jd)
	for id: String in ["Voyager 1","Voyager 2","Jupiter","Saturn"]:
		var here := seen(from,at[id])
		if here[0]>low: return {"id": id, "alt": here[0], "az": here[1], "au": here[2]}
	for id: String in Telescopes.RADIO:
		var here := fixed(from,Telescopes.RADIO[id].ra,Telescopes.RADIO[id].dec)
		if here[0]>low: return {"id": id, "alt": here[0], "az": here[1], "au": INF}
	return {"id": "", "alt": 90., "az": 0., "au": INF}

## What the big telescope is on: a planet or the Moon well up and well clear of the Sun, or else the star that is highest.
static func subject(jd: float) -> Dictionary:
	var from := site(jd)
	var at := bodies(jd)
	for id: String in ["Jupiter","Saturn","Moon","Mars","Venus","Uranus","Neptune"]:
		var here := seen(from,at[id])
		if here[0]>22. and rad_to_deg(acos(clampf(at[id].dot(at.Sun)/(at[id].length()*at.Sun.length()),-1.,1.)))>20.: return {"id": id, "alt": here[0], "az": here[1]}
	var best := {"id": "", "alt": -90., "az": 0.}
	for id: String in Telescopes.STARS:
		var here := fixed(from,Telescopes.STARS[id][0],Telescopes.STARS[id][1])
		if here[0]>best.alt: best = {"id": id, "alt": here[0], "az": here[1]}
	return best

## Power the dish has of a Voyager `au` away, W.
static func caught(au: float) -> float:
	return SENDS*GAIN*CATCHES/(4.*PI*pow(au*AU_M,2.))

## Sunlight on a level plate on the Moon, W/m², with nothing in the way.
static func moonlit(jd: float, lat: float, lon: float) -> float:
	var up := PlanetDisc.surface(PlanetDisc.axes("Moon",jd),deg_to_rad(lat),deg_to_rad(lon))
	var sun := EarthFrame.from_scene(SolarTheory.position(jd).sub(LunarTheory.position(jd)))
	var far := sun.length()
	return LightSensor.SOLAR/(far*far)*maxf(0.,up.dot(sun)/far)

## When the Sun last rose there before `jd`.
static func sunrise(jd: float, lat: float, lon: float) -> float:
	var t := jd
	while moonlit(t,lat,lon)<=0. and t>jd-32.: t -= .5
	while moonlit(t,lat,lon)>0. and t>jd-64.: t -= .5
	var hi := t+.5
	for k in 9:
		var mid := .5*(t+hi)
		if moonlit(mid,lat,lon)>0.: hi = mid
		else: t = mid
	return hi

## How far a place's -z is turned from north toward the east.
static func turned(place: String) -> float:
	var frame := Crescent.frame(place)
	var way := Crescent.map(frame*Vector3(0.,0.,-1000.))-Crescent.map(frame*Vector3.ZERO)
	return rad_to_deg(atan2(way.x,way.y))

## A direction in the sky in that place's metres.
static func way(place: String, alt: float, az: float) -> Vector3:
	var a := deg_to_rad(az-turned(place))
	return Vector3(sin(a)*cos(deg_to_rad(alt)),sin(deg_to_rad(alt)),-cos(a)*cos(deg_to_rad(alt)))

static func compass(az: float) -> String:
	return ["N","NE","E","SE","S","SW","W","NW"][posmod(roundi(az/45.),8)]

static func date(jd: float) -> String:
	var c := TimeScales.calendar(jd)
	return "%d %s %d" % [int(c[2]),["January","February","March","April","May","June","July","August","September","October","November","December"][int(c[1])-1],int(c[0])]

static var _stars := PackedFloat32Array()
## The stars anyone sees: [right ascension, declination, magnitude] after one another, from the sky's own catalogue.
static func stars() -> PackedFloat32Array:
	if _stars.is_empty():
		var raw := FileAccess.get_file_as_bytes(BrightStars.DATA).to_float32_array()
		for i in range(0,raw.size(),BrightStars.RECORD/4):
			if raw[i+2]<4.3: _stars.append_array([raw[i],raw[i+1],raw[i+2]])
	return _stars
