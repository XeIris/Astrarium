# The Observatory: the sky from a site on a date

Code: `sim/observatory/` (`earthframe.gd`, `lunar.gd`, `observatory.gd`, `sites.gd`,
`facilities.gd`, `site_scene.gd`, `site_fallback.gd`, `constellation_overlay.gd`, and the
generated `deltat.gd` and `nutation2000b.gd`), `ui/site_picker.gd`, and the models in
`model_sources/blender/observatories.py`. Check: `tools/observatorycheck.gd`. Its simulated
telescopes are in [instruments.md](instruments.md); solar eclipses are in [eclipses.md](eclipses.md).

The Observatory mode is the `solar` preset seen from the ground. It sets a civil date,
stands the camera on Earth's WGS-84 surface at a site, and turns the observer with
Earth's true orientation on that date. Everything in the sky (Sun, Moon, planets,
catalogue stars, the procedural sky, the constellation overlay) stays in the
orrery's J2000 frame; only the observer moves. Seasons and which stars are up follow
from the date and the site.

## From a civil date to the sky

1. **Civil time to TT.** From 1972 the date is UTC and TT = UTC + ΔAT + 32.184 s
   (`TimeScales.LEAPS`, whose last offset holds after it). Before 1972 the date is
   UT1 (UTC did not exist in its present form) and TT = UT1 + ΔT. TDB adds the
   periodic terms of [time.md](time.md).
2. **The Solar System on the date** (`Observatory.solar_state`, `main.restate_solar`).
   Planets and the Earth–Moon barycentre come from the solar preset's own builder, JPL's
   mean elements (Standish, table 1). The Moon's offset from Earth is
   `LunarTheory.position`: ELP-2000/82 as Meeus truncates it (all of his tables: 60 terms in
   longitude and distance, 60 in latitude, and the A1–A3 terms), in the
   ecliptic of date, carried to J2000 by the IAU 2006 precession; its velocity is a
   ±30 min central difference. The mean elements alone leave out evection,
   variation and the annual equation and are 0.5°–2.2° off; this is within 0.0005° at the three
   epochs checked. The Earth's own place round the Sun is VSOP87's (`SolarTheory`, Meeus's
   terms), without the mean elements' 11″. The
   clock then runs the orrery's N-body integration (1PN, Yoshida) from that state,
   and each simulated day (`RESTATE_DAYS`) the bodies are set from these sources again.
   The integration alone is not this theory: the Moon leaves it by 0.18° in 30 days and
   2.25° in a year. With the restatement it stays within 0.005° over a 30-day run. During a solar
   eclipse the bodies are set every 0.004 days (`RESTATE_ECLIPSE`).
   Setting a date is a new epoch, so `sim_years` is assigned and its compensated
   remainder restarts (AGENTS.md).
3. **Earth's orientation** (`EarthFrame.site`). The GCRS → true-of-date matrix is
   the IAU 2006 Fukushima–Williams precession angles (γ̄, φ̄, ψ̄, frame bias included)
   with IAU 2000B nutation added to ψ and ε (SOFA's `iauPfw06`, `iauFw2m`, `iauNut00b`).
   Greenwich apparent sidereal time is the IAU 2006 GMST (`iauGmst06`, from the Earth
   rotation angle at UT1 = TT − ΔT) plus the equation of the equinoxes, Δψ cos ε_A and
   its two largest complementary terms (2.64 mas sin Ω, 0.06 mas sin 2Ω). Polar motion
   (≲ 0.3″) is ignored.
4. **The site.** The geodetic point (`Rocketry.geodetic_point` on WGS-84) at the local
   apparent sidereal angle gives the eye; the ellipsoid's normal is the zenith,
   north is along the meridian. All three go to GCRS through the transpose of step
   3's matrix, then to orrery axes. The camera stands at Earth's position plus that
   offset in true scale, so the Moon's ~1° topocentric parallax is real.
5. **The stars.** Each catalogue star moves along a great circle at its proper motion
   from its catalogue epoch (BSC5: FK5 J2000; Gaia DR3: 2016.0) to the date
   (`EarthFrame.proper_motion`, `BrightStars.set_epoch`). Linear proper motion is good
   over centuries; over millennia a nearby star's motion is not linear (perspective
   acceleration needs a radial velocity, which is not applied).

6. **The Moon's face.** The drawn Moon takes the IAU orientation on the date
   (`PlanetDisc.mesh_basis`), the same axes the instrument frames use, so its librations
   match them. Elsewhere its tidal lock keeps 0° longitude on Earth and map north on the
   orbit's north, with no librations, about 6° from the dated face on 2026-11-05. Earth's and
   the other planets' maps are not dated here; they keep the orrery's free spin.

Annual aberration (≤ 20″) and light deflection are not applied to the drawn sky: at
a 70° field a pixel is about 250″, but at the 1° floor it is about 3.5″, so these are
small visible errors when zoomed in. Nor is light time. Bodies are drawn at their
geometric places on the date, as JPL Horizons' geometric vectors give them, and the
delay would move a planet by up to 40″ (Mercury), 24″ (Venus), 18″ (Mars), 9″ (Jupiter)
and 7″ (Saturn), measured over 2026–27. The outer planets' mean elements are the larger
error: Jupiter is 0.10° and Saturn 0.16° from Horizons at J2000 (see the budget below), so a
1° view of them is centred on the model's planet, not the real one.

## ΔT

ΔT = TT − UT1 (`EarthFrame.delta_t`):

- **Measured** (1657 to the table's end, 2026.75 at build time): the USNO's tables
  (`tools/build_deltat.py`): `historic_deltat.data` half-yearly to 1973.0 with its
  standard errors, then `deltat.data` monthly, interpolated linearly.
- **Outside the table**: the Espenak & Meeus polynomials (NASA's Five Millennium
  Canon) with the 2005–3000 pieces of the 2014 EclipseWise update, shifted to meet the
  table at its nearest end, so ΔT(y) = ΔT_last + P(y) − P(y_last). At 2126.0 this is
  153.8 s.
- **Its 1σ** (`delta_t_sigma`): the table's own inside it; after it, Huber's random
  walk in the length of day from the last measurement,
  σ = 365.25 n √(n Q/3 (1 + n/2500)) / 1000 s with Q = 0.058 ms²/yr and n years past
  the table, the model NASA's uncertainty table uses (it gives 612 s at 2500 and
  1885 s at 3000 from a 2005 calibration); before the table, NASA's values (431 s at
  −500, Huber's walk beyond).

A ΔT error turns the whole sky by 15″ per second of time. At 2126 the forecast σ is
51 s, so the sky's rotation is uncertain by about 13′.

## The date range and its badge

The years 1926 to 2126 are supported (the present ± 100 years, issue 23). The badge
under the date reads:

| badge | when | says |
|---|---|---|
| Measured | inside the range and the ΔT table | the sources of the sky's orientation |
| Extrapolated | inside the range, after the ΔT table | ΔT is a forecast, its σ and the angle the sky may be turned by |
| Heavy approximation | outside 1926–2126 | the dominant error: Earth's rotation (ΔT σ and the angle), then that the planets' mean elements are fitted to 1800–2050 and that proper motion is linear |

Today is "Extrapolated" until the table is rebuilt: the USNO's monthly ΔT ends a
month or two behind the present.

## Error budget inside the range

| source | model | measured or stated error, 1926–2126 |
|---|---|---|
| precession and nutation | IAU 2006 + IAU 2000B | ≈ 1 mas (IAU 2000B's own accuracy); the SOFA test vectors are reproduced to 1e-12 rad |
| Earth rotation | measured ΔT, then forecast | ≈ 0.1 s (1.5″) measured; 51 s (13′) at 2126 |
| star places | BSC5 / Gaia DR3 + linear proper motion | Barnard's Star moves 10.4″/yr; linear motion is good to well under 1″ over the range |
| Sun | VSOP87, Meeus's terms | ≤ 0.0001° against Horizons at the three epochs below |
| Moon | ELP-2000/82, Meeus's terms | ≤ 0.0005° at the same epochs; Meeus gives 10″ (0.003°) in longitude at worst |
| planets | JPL mean elements, table 1 | Mercury–Mars ≤ 0.002°; Jupiter 0.14°, Saturn 0.47°, Uranus 0.15° by 2126 (table 1 is fitted to 1800–2050 and has no great inequality) |

## Constellations

`assets/sky/constellations.json`, built by `tools/build_constellations.py`:

- **Stick figures** are this project's own, written in the builder as chains of
  Bayer, Flamsteed or HR designations and resolved in BSC5 (88 constellations, 542
  segments). They carry each star's proper motion, so the figures move with the
  stars.
- **Boundaries** are the IAU's (Delporte 1930), as CDS catalogue VI/49 (Davenhall &
  Leggett 1989) gives them precessed to J2000, taken from d3-celestial's GeoJSON
  copy (BSD-3). Their edges are arcs of B1875 parallels and meridians, so each edge is
  filled at ≤ 1° steps in the B1875 frame (IAU 1976 precession) and carried back; a
  straight J2000 great circle would bow off a long parallel by up to a degree near the
  poles. Boundaries are fixed to the sky and do not move with the stars.
- **Names** sit at the mean direction of each boundary polygon (Serpens has two).

The overlay is drawn in screen space over the frame and cut at the horizon. Figures,
boundaries and names go behind the ground and buildings: they are masked by the flight
pass's alpha, where only opaque geometry reaches 1 because the sky's coverage stops at
`ConstellationOverlay.COVER_MAX`. The telescope's reticle stays in front.

## The Moon by day and by night

The flight pass's sky covers the orrery behind it in proportion to its radiance, which
hides the stars by day and would hide the Moon too. Air scatters in front of the Moon, so
over its disc (`uMoonDir`, `uMoonR` in `sky_dome.gdshader`) the coverage is the air's real
extinction, and the orrery's Moon adds to the sky: its night side is the sky's own colour.

The sky dome's radiance is per unit solar irradiance, times `SkyMS.GAIN`. By day the Moon's
surface gain is set so its whole disc adds the flux of its V on that scale (`_expose_moon`).
A full Moon comes to about the shared `RockyVisual.EXPOSURE`, as its surface really is about as
bright as a clear sky; a 15% crescent to about an eleventh, and its limb adds about a tenth to
the sky behind it. The gain follows the stars' own fall against the sky, which takes about eight
seconds, so after a jump from night to day the crescent starts brighter and fades to that.
`MOON_RADIANCE_PER_GAIN` was measured from the drawn map, not derived.

After dark the eye adapts to the Moon, not the sky, and a real Moon at this exposure would
be far past white. A disc 8 pixels wide or smaller is drawn at ten times the shared exposure, and one 80
pixels wide at the shared exposure. That is a choice by eye, so a thin crescent reads at a 70° field and
the maria still read when zoomed in. The two gains are blended in log gain over the stars' own
fall against the sky. It keeps no point-source marker in this mode: it is always a lit shape.

## Twilight

The sky dome's physical radiance is right, but with no adapted exposure it is too dark to read
at sunset, where the zenith is about 70 times dimmer than by day. `SkyConditions.twilight_exposure`
opens the exposure for scattered sunlight only as (L_day / L_zenith)^0.62, from `twilight_v`,
up to ×300. The exponent is a choice by eye: an eye or a meter follows the light only partly.
Airglow and zodiacal light are not scaled.

The stars dim with the same sky. `SkyConditions.star_gain` is √(L_dark / L_sky), a threshold
under the square root of the background, floored at the flight view's 1/400. That leaves the limit near
V 1–2 with the Sun at −6°. Planets dim by the same factor: by day Jupiter is a speck, Venus a faint point.

The site's direct light passes through the same exposure. `LocalView` has already taken the disc's
extinction relative to overhead (`LocalView.sun_extinction`, airmass from Kasten & Young) and cut the
light as the limb crosses the local horizon, which the site's height depresses by about 1.6° at Paranal
([flight's lighting](flight.md#the-suns-light)). `Observatory._light_site` recolours it with the exposure
as well, holding the brightest channel at noon's (`SkyConditions.sunlight`), and takes the fill further
down than a flight's: by the Sun's −12° what is left of it reads as black, so a wall is a silhouette that
hides the stars behind it.

Terrain shadows are not modelled, so a ridge to the east does not put the site out early.

## The ground and the facilities

The mode draws in the flight pass (`LocalView`, [flight](flight.md)): the same physical
sky, sun, planet patch and lighting as a launch, in metres, x west, y up, z north, from
sea level. Its camera is slaved to the orrery's, so the stars and planets lie behind the
terrain and buildings. Clouds are off until the weather phase.

**Terrain** (`tools/build_site_terrain.py`, `SiteScene`). Copernicus GLO-30, packed per
site into a near grid (±3 km at the DEM's 30 m) and a far one (±40 km at 320 m; ±20 km at
160 m round Jodrell Bank, which stops at its tile's edge). Vertices fall by r²/2R as the
planet curves. The DEM is a surface model, with buildings and trees in it, so each
facility's footprint is levelled (`flats`) with a blended edge. Below 0.5 m the mesh dips
under the planet patch, which draws the sea. Heights are orthometric and the patch is the
ellipsoid; the geoid's 20–40 m there is ignored. The check holds Armazones, Mauna Kea's
summit and Paranal's datum to their published heights, which also proves the axes.

**Models** are script-built and drawn from published numbers where those exist, from
photographs otherwise:

| structure | from published figures | read from photographs (estimates) |
|---|---|---|
| Lovell | bowl 76.2 m, focal length 22.9 m, elevation axis 50.5 m, 89.0 m overall (the model reaches 89.6 m), wheel girder radius 38.5 m, track 107.5 m, 25 ft elevation gear | the drum's bays, tower legs, machine houses, rim plane 9 m above the axis |
| Mark II | ellipse 38.1 × 25.4 m, focal length 12.2 m, 425 m from the Lovell | pylons, drum, mast; its bearing from coordinates rounded to 1″ |
| Keck | 36 segments 1.8 m across, focal length 17.5 m, 85 m apart, domes "about 100 ft" high | dome radius 15.5 m, drum, shared building |
| VLT UT | 8.2 m primary, 14.4 m focus, slit "almost 12 m", ESO's coordinates | enclosure 29 m × 28.5 m (ESO gives both 25 m and 35 m for its height) |
| VLT platform | ESO's coordinates for the UTs, VST, VISTA and 30 AT stations | rail layout between stations, control building, VLTI lab |
| AT | 1.8 m mirror | sphere 4.7 m, transporter 3.6 m |
| Subaru, IRTF | positions rounded to 1″ | shapes |

None of this is a survey. Interiors are simplified, and roads other than Paranal's
perimeter are not modelled. Photographs were references only: nothing from them is in the
repository. Without `build.sh observatories` the same datums and pivots come from
`SiteFallback`'s blocks.

### Reconstructed ground

Eleven sites have no surveyed tile: Las Campanas, Chajnantor, Pico Veleta, Sierra Negra, Mount
Graham, the South Pole, LIGO Hanford, LIGO Livingston, Virgo, and the two camps of 1919. Their ground is **a
reconstruction, not a survey** (`SiteRelief`), and each site's card says so. Published heights are
met; everything between them is modelled. Do not read a slope or a gully off it.

1. A typed table per site gives summits, crest lines, valley floors, plains and volcanoes, each
   with a position and a height. Each point is placed by azimuthal equidistant projection on
   WGS-84, which has no trouble at the pole.
2. The height at a place is a weighted mean of every line and point, with weight (1/d − 1/reach)
   and one weight per crest or valley, whatever its number of pieces. ETOPO 2022's quarter-degree
   mean, the one measured height for all of it, enters with a constant weight of 1/6000 m⁻¹. A
   volcano is a cone or shield profile joined by a smooth maximum.
3. Crests are rounded, which lowers them. Their listed heights are then shifted until the
   skeleton passes through all of them.
4. Noise is added in proportion to slope, no finer than the grid holds, and never so high that
   the ground round a summit rises over it. A few steps of stream-power erosion cut the gullies.
5. Up to three grids are built: near (±2.5 to 4.5 km at 20 to 30 m), far (±40 km at 320 m) and,
   where the horizon needs it, outer (±160 km at 2 km). Each blends into the next at its rim. Last,
   each published point and the site's datum are pinned to their heights.

The result is the same on every run and any number of threads. It takes 0.15 to 0.7 s on an M5,
and the picker prepares the next site on a worker.

| from | what |
|---|---|
| OpenStreetMap (© OpenStreetMap contributors, ODbL) | most summits and spot heights near a site, building offsets, ALMA's pads, the roads at ALMA, Las Campanas and Mount Graham |
| checked against a second source | Sairecabur, Láscar, Aguas Calientes, Miñiques, Putana, Zapaleri |
| **from memory** | Acamarachi, Uturuncu, Colachi, Miscanti, Quimal, El Toro, El Potro, La Silla, the other Mexican volcanoes, the far Arizona ranges, the Apuan peaks, Rattlesnake Mountain's neighbours, the peaks of Príncipe |
| a compromise | Cerro Manqui at 2400 m: sources give 2380 to 2450 m |
| **estimates** | every valley floor, saddle and plain, the feet of the volcanoes, unnamed crest heights, the roads at Pico Veleta, Sierra Negra, the pole, LIGO and Virgo, snow lines by month, tree cover, the Serra da Meruoca near Sobral and Príncipe's coast |

Compared by eye with photographs: ALMA's plain with Cerro Chajnantor and Cerro Toco, and Las
Campanas' ridge. The other horizons were checked only against the geometry of their peaks.

**Layouts.** ALMA is drawn as in April 2017, 47 antennas of 12 m and 12 of 7 m on real pads within
463 m; which pads were occupied is an estimate. LIGO's and Virgo's arms have their published
azimuths and lengths, and their tubes run straight in the tangent plane while the ground curves
away. The SMA's eight pads are a plausible choice of its 24. The VATT, the LBT, IceCube's
laboratory and the pole station are plain blocks sized by eye.

**Close ground.** Stones, tufts, crop rows and wind-cut snow near the camera are drawn by
`site_terrain.gdshader` with a few thousand instanced stones and plants round the viewpoint. They
are illustrative.

**Night.** LIGO and Virgo have lamps over doors and car parks and some lit windows (`SiteLamps`);
which are lit is a guess. No other site has any, as an observatory keeps its mountain dark. At the
new sites, and at the SMA's standing place, the sky's own glow is drawn 11 to 17 times brighter than in flight, without colour, and
the ground returns its albedo's share, so that a telescope is a silhouette on a moonless night.
That is by eye and for the picture only: a telescope's frame uses the published sky brightness.
**Moonlight** lights the ground, the buildings and the sky and hides the faint stars, from the Moon's
real phase and altitude (Krisciunas & Schaefer 1991). It is drawn far weaker than it measures, as an
eye that adapts sees it; the level is by eye.
**Buildings of their time.** The Magellan telescopes do not stand on Las Campanas before 2000 (first
light 15 September 2000 and 7 September 2002). Every other structure is drawn on any date, and an
instrument chosen before its first light, or after its end, says so (`Telescopes.SERVED`).
**Not drawn**, and said on each site's card: the other domes on Mauna Kea's ridge and the Caltech
Submillimeter Observatory beside the JCMT, the Toronto and Warsaw domes at Las Campanas, the small
telescopes at the South Pole, the canal and bridges at Virgo.
**From orbit** the Earth's air is an 80 km shell; the clouds and seas are the orrery's.
The first three sites keep their darker night from their own viewpoints
(`observatorylookcheck` holds Paranal's).

**The picker** is the mode's front door. It films one facility on a 40 s turn at a height
and radius from `facilities.gd`, starting this evening with the Sun at +17° and running
the clock at 1 min/s, so the light falls through the turn; the arrows or ←/→ change
facility behind a fade. **Observe the sky** goes to the ground at the present moment, at
the facility's viewpoint. The film starts on 21 December where the Sun stays below 3° all day.
A site can have further standing places (`"places"`, `Observatory.stand`): the SMA has one, since a
rise hides it from Mauna Kea's viewpoint.

## Sites

| site | latitude, longitude, height | source |
|---|---|---|
| Jodrell Bank (Lovell Telescope) | 53°14′10.50″ N, 2°18′25.74″ W, 78 m | JBO "Lovell Telescope facts and figures"; the page gives no height, 78 m is the ground in GLO-30 |
| Mauna Kea (Keck) | 19°49′35″ N, 155°28′28″ W, 4145 m | Wikidata Q210997 (Keck's telescope page was unreachable) |
| Cerro Paranal (VLT UT1) | 24°37′39.44″ S, 70°24′18.27″ W, 2635.43 m | ESO, Paranal astroclimate site page |

### The sites

Reconstructed ones. Heights are above sea level.

| site | latitude, longitude, height | source |
|---|---|---|
| Las Campanas (Swope) | 2282 m | position from OpenStreetMap; the height is **from memory** (the observatory is quoted at 2380 m) |
| Chajnantor (ALMA), APEX | 5030 m, 5062 m | EHT Collaboration 2019, ApJL 875 L2, table 2, less a geoid height of 42 m **from memory** |
| Pico Veleta (IRAM 30 m) | 2850 m | the same table for the position; IRAM's altitude |
| Sierra Negra (LMT) | 4580 m | the same table; OpenStreetMap has 4640 m |
| Mount Graham (SMT) | 3185 m | the same table; the telescope's published altitude |
| South Pole (SPT) | 2835 m | the same table; NSF's height for the station |
| LIGO Hanford, Livingston | 162.7 m, 19.4 m | [LAL's constants](https://gwosc.org/static/param/position.txt); heights from LIGO-T970117 |
| Virgo | 5 m | LAL's constants |
| Sobral, Roça Sundy (the camps of 1919, drawn on any date) | 70 m, 152 m | Dyson, Eddington & Davidson 1920 and its errata |

The positions are in `sites.gd`. JCMT and SMA on Mauna Kea come from the same EHT table.

A custom site takes any latitude, longitude and height on WGS-84.

The Hubble, Fermi and Galileo spacecraft are sites too (`SpaceVantage`): no air, no twilight, and the
Earth in the way instead of a horizon. Their orbits are reconstructions, each meant for its own
event's dates: [sl9.md](sl9.md#where-the-spacecraft-were).

## Checks

`tools/sitereliefcheck.gd` (headless, in the fast suite) holds the reconstructed sites: every listed
summit and datum met to 1 m, the same ground on one thread as on many, no slope over 63° near a
site, no open seam between grids, eight landmarks at the altitude their height and distance give,
LIGO's and Virgo's arms, ALMA's spacing, every mount pointing where it is told, each site opening
on its telescope, and the app quitting cleanly while a site is being prepared.

`tools/observatorycheck.gd` (headless, in the fast suite):

- the IAU SOFA test vectors (t_sofa_c.c) for `iauObl06`, `iauPfw06`, `iauNut00b`,
  `iauEra00` and `iauGmst06`;
- ΔT continuous where the table and the polynomials meet, the USNO's own values at
  1926.0 (23.95 s) and 2000 Jan 1 (63.8285 s), Huber's walk against NASA's table,
  the badges at the range's edges, and civil time ↔ TT round trips in both eras;
- Polaris: the middle of its daily altitude range equals each site's latitude to
  0.01° in 1926, 2026 and 2126;
- the noon Sun at the 2026 solstices (USNO "Earth's Seasons"): 90° − |φ ∓ ε| to
  0.02° at every site on the ground;
- Sirius's rise, transit and set at all three sites: 1926 Jan 1 and 2050 Dec 31
  against the USNO's rise/set/transit service (printed to the minute; worst 0.68 min,
  in 2050, where the USNO's own ΔT forecast enters), and 2126 Jan 1 against IAU SOFA
  through pyerfa with the same ΔT (`tools/observatory_ref.py`; worst 2 s);
- the Sun, Moon and planets against JPL Horizons (DE441, geometric geocentric) at
  1926, 2000 and 2126, with the limits set just above the errors in the table above;
- the terrain tiles against Armazones, Mauna Kea's summit, Paranal's datum and the sea
  on the correct sides;
- the published separations (Keck I–II 85 m, Lovell–Mark II 425 m, UT1–UT4 130 m) and each
  structure's height, in the authored and fallback builds, with its pivots;
- at those dates, the composed precession–nutation matrix and each site's GCRS offset
  against IAU SOFA through pyerfa (`tools/observatory_ref.py`, which reaches sidereal
  time by the equation of the origins where the code uses the equinoxes), and the
  topocentric Moon and its parallax against Horizons' place less SOFA's site;
- the offset's closed form: Earth's centre leans from a geodetic zenith by
  a e² sin φ cos φ / √(1 − e² sin² φ) (north −20.5 km at Jodrell Bank) with no east part.

`tools/hudcheck.tscn -- htest=1` walks the picker with real input and holds the afternoon
Sun to the local west at Paranal, which proves the local frame's handedness.

`tools/observatorystagecheck.gd` (headless, in the fast suite) runs the mode on the real
stage: the scenario list hidden and another scenario ending the mode, the view keys
ignored, the clock, pause, field of view and Earth restored on leaving, stars carried to
the date after the catalogue is rebuilt, and the Moon on `LunarTheory` over 30 days at the
clock with the camera at the site.
