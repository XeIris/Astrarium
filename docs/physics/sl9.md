# Comet Shoemaker–Levy 9 and the space observatories

What `sim/events/sl9/` and `sim/observatory/space_vantage.gd` compute, where the numbers come
from, and how close the player's measurements get. Marks: *(digest)* is a number read in an
abstract, a review or a table copied from the paper, not in the paper itself; *(estimate)* is
ours. The clock's zero is 16 July 1994, 20:10:40 UTC, fragment A's accepted impact. **Every time
is as received at the Earth**, Galileo's too, so light time is never added.

## The fragments

`Sl9Data.ROWS`: accepted and predicted times, latitude, System III west longitude and degrees
behind the limb from Chodas & Yeomans (1996), in the Planetary Data System's copy *(digest)*. The
site classes are Hammel et al.'s, as tabulated by Crawford (1997). J, M and P1 were lost and
leave no flash or scar. The median fragment came about 7 minutes late.

They fell at 45° *(digest)* and 61 km/s from the south-south-east. The source view's path is a
parabola that meets the clouds so, coming from azimuth 163°: the ejecta's axis is 145° and lies
14–21° off the ground track (Harrington & Deming 2001).

`JupiterGeom` turns the spheroid (71,492 × 66,854 km) by the IAU pole and System III, from the
orrery's own ephemeris. It never reads the table's "behind the limb" column, and reproduces it to
0.8° for every fragment. The heights that clear the limb and the shadow follow from it: 566 and
2,226 km above site A, 438 and 1,963 km above G, 118 and 1,180 km above W.

## Flash and plume

- **Fireball** (`Sl9Plume.glow`): 7 km across and 8,000 K at first (Galileo on G, 1994), growing
  2.55 km/s, cooling as diameter^−0.6 *(estimate)*. That gives 160 km and 1,200 K after a minute;
  Carlson et al. (1997) *(digest)* have 160 km and about 1,000 K. Other fragments scale the size
  by the square root of their published peak in Galileo's photometer or camera, or by class
  *(estimate)*.
- **Plume** (`Sl9Plume.column`): all debris leaves at once, each grain on a parabola under
  23.25 m/s², with mass per speed ∝ v^1.55 inside 75° of an axis tipped 30° to the south-east
  (Harrington & Deming 2001). The tops are 3,000 km, 3,100 at G: Hammel et al. (1995) *(digest)*
  have about 3,000 ± 300 for all four plumes Hubble caught. 11.8 km/s carries debris that high.
- Its depth (3 through the middle at the top of its flight) and brightness are *estimates*.

## The scars

`Sl9Scars` gives the debris' optical depth at 890 nm at any place and time. The telescopes' disc
painter, the drawn planet (`shaders/events/sl9_scars.gdshaderinc`) and the check all use it.

| Part | Value | Source |
|---|---|---|
| Core of the largest sites | 2,500 km across, depth 3.2 | NASA on G, 1994; Harrington et al. 2004 *(digest)* |
| Crescent | 6,000 to 13,000 km from the core, to the south-east | Harrington & Deming 2001 |
| Expanding ring at A, E, G, Q1, R | 586 km + 454 m/s × t | Hammel et al. 1995; the start (± 125 km) is a *digest* |
| Second ring at E, G | about half as fast, 1,750 km at G | *digest* |
| Fading | 3.2 to 2.1 by late August, 0.3 by June 1996 | Harrington et al. 2004 *(digest)* |
| Drift 0.6° a day, spreading 0.8° a day, streak, ring's width and depth, smaller sites | | *estimates* |

The infrared ring at about 1.5 km/s is another feature and is not modelled. By mid-September the
sites have merged into a band round the planet.

## Jupiter through a filter

`JupiterDisc` paints the turning globe in the instrument's own band from the Cassini map of
December 2000, so the storms are not where they were in 1994. Limb darkening, belt contrast and
dark ultraviolet poles by wavelength are *estimates* set by published behaviour, as is the
debris' brightness per filter. At 890 nm methane swallows the light: the disc is dark, and the
polar hoods, the Great Red Spot and the debris, which stand above most of the gas, are bright.

WFPC2 (`space_instruments.gd`) has the handbook's pixels, read noise, full well and Vega zero
points; throughputs are derived from the zero points. Hubble's own exposures of that week (0.3 s
in F555W to 300 s in F255W) then come out below a full well. The charge per count is an
*estimate*, and so is the particle rate inside the South Atlantic Anomaly (150 times the usual).
The Galileo camera's aperture, pixels and frame time are published; its throughput and noise are
*estimates*. Jupiter at 51° of phase has 0.55 of its full light (Mallama & Hilton 2018, `Marker.planet_v`).
At 889 nm the gas above a fireball lets a third of its light through: a factor *set* so that N's
flash is the published 4% of Jupiter's (NASA's caption to the N frames). K, twice as bright in the
real frames, then comes to 11%.

## Where the spacecraft were

| Site | Orbit | Meant |
|---|---|---|
| `hubble` | 594.5 km, 28.47°, circular, node turned by the Earth's bulge | July 1994 |
| `fermi` | 540 km, 25.58°, the same | August 2017 |
| `galileo` | one Kepler arc round the Sun | 1992 to 1995 |

**These are reconstructions, not published elements.** Hubble's node and phase were chosen so that
the published times of its frames of A, E, G and W fall while Jupiter was in sight and outside the
Anomaly. Other choices fit too. Fermi's were chosen so that it enters the Anomaly two minutes
after GW170817's gamma rays, with NGC 4993 above the Earth's edge. Galileo's arc is 238 million km
from Jupiter and 621 million from the Earth on 22 July 1994, as published. On other dates the
orbits run on, but the place in them means nothing. The Anomaly is one ellipse *(estimate)*.
`SpaceVantage.windows` finds when the Earth leaves a target clear.

## What the player measures

- **Every frame** is developed from the model through the telescope's blur, noise and particles,
  and points up to a pixel or two off. The measurement first finds the planet's edge in it.
- **Plume height**: brightness squared runs straight to zero at a thin ball's edge. The blur's
  share is found on a model edge and taken off. Three heights or more are fitted by a thrown
  stone's curve, which gives the speed and the impact time. With four or more, one that is far off
  the others' curve is dropped: about 3 blank frames in 500 give a false plume.
- **Ring**: the brightness round the core, averaged over azimuth away from the ejecta, has a dip.
  Its radius goes against time with one speed for all sites and a start for each. A reading far
  off the line is dropped. ± 14 m/s a site is added for the clouds beneath, which no number of
  frames averages away.
- **Flash**: the ratio of Galileo's 292 and 945 nm channels gives a glowing body's temperature,
  the brightness its size. The light of five samples round the ultraviolet peak is added up
  first. The published 8,000 K is "or more", and for G alone.
- **Impact time from the camera**: half way between the two frames where the light jumps most. What
  shows before that is the fragment's own trail.

`tools/sl9check.gd` compares these with what was put in, over seeds:

| | off by | scatter |
|---|---|---|
| Height in one frame (48 plumes, 192 frames) | +15 km | 61 km |
| Launch speed | +0.02 km/s | 0.06 km/s |
| Impact time | −4 s | 10 s |
| Ring speed from five frames (50 rings) | +4 m/s | 18 m/s |
| Site latitude, longitude | −0.09°, +0.04° | 0.12°, 0.23° |
| Flash (60 of G), against the light it added up | temperature −16 K, size −0.4 km | 64 K, 0.2 km |
| Impact time from the camera (G, K, N, W) | −1.2 to +0.5 s | nil between seeds |

**A known bias.** The dark streak to the south-east blurs into the core and pulls every site south:
by 0.07° at Q1 and 0.22° at G. Looking closer in did not cure it, so the latitude's error carries
0.2° for it. Ring speeds at E come out 34 ± 11 m/s high, because the clouds behind its ring are the
same in every run.

## Rules of the game

The tape holds 8 × 10⁸ bits (JPL: about 100 megabytes), the low-gain antenna sends ten bits a
second, and playback ends in January 1995 (NASA's comet pages, 1994) *(digests)*. The rest are
choices: twenty Hubble visits, windows for Galileo set at least six hours ahead, a link open
eight hours a day, one tape frame per picture (the real camera packed many onto one), and a
downlink that carries only the 64-pixel cut with Jupiter in it.

## The source view

Jupiter, the train, the plume and the sight lines are at true scale and in their true
directions. The comae are drawn larger than they were and the haze at the edge deeper, the knots
in the plume and the wisps in the scars are illustrative, and brightness is compressed: an 8,000 K fireball outshines sunlit
Jupiter by millions.

## Left out

The glow of the plume falling back, which was the brightest part in the infrared; the
atmosphere's chemistry; the moons, and the flashes some observers looked for on them; the
fragments' own sizes, whose published values run from 300 m to 1 km for G; Hubble's guide stars. At 336 nm
the crescents come out darker than in Hubble's pictures, and the thin arc seen at 07:51 on 18 July, outside G's ring, is
not drawn. Jupiter's clouds and Great Red Spot are the December 2000 map's, in every filter; the contrast of its belts in the
ultraviolet is too strong.
