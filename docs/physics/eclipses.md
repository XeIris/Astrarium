# Solar eclipses

What the Observatory does when the Moon passes in front of the Sun: `solar_eclipse.gd`,
`eclipse_sky.gd`, `eclipse_view.gd`, `lunar_limb.gd` and `eclipse_guide.gd` in `sim/observatory/`,
with `shaders/observatory/eclipse_sun.gdshader`. Check: `tools/eclipsecheck.gd`. Nothing reads a
table of eclipses: a date gives the two bodies' places, and an eclipse is what follows. Marks:
*(estimate)* is ours, *(from memory)* is a published number we did not look up again.

## Where the shadow falls

`SolarEclipse` takes the Sun and Moon from `SolarTheory` (VSOP87's Earth as Meeus truncates it) and
`LunarTheory` (his ELP-2000/82 terms), with the Moon's light time and the Sun's aberration. They are
within about 1″ and 2″ of JPL Horizons at 1926, 2000 and 2126. The Sun is 959.63″ at 1 AU and the
Moon 1737.4 km; for the inner contacts the Moon is 0.272281 Earth radii, as NASA's predictions take
it, because the last light comes through valleys.

A site on the WGS-84 ellipsoid is turned with ΔT and the true sidereal time. Contacts are the roots
of separation = sum or difference of the two radii. Against NASA's *Five Millennium Catalog of Solar
Eclipses* (Espenak & Meeus), for 28 total and hybrid eclipses from 1919 to 2035:

| | worst | |
|---|---|---|
| kind | all agree | |
| greatest eclipse | 18 s | 8.1 s rms |
| longest duration | 0.67 s | the catalogue prints whole seconds |
| gamma | 0.0009 | |
| magnitude | 0.0006 | |
| place | 0.5° | the catalogue prints whole degrees |

The catalogue rests on an older lunar theory, so part of the 8 s is its own.

While an eclipse is on, `Observatory` sets the bodies from these sources every 0.004 days instead of
every day, so the drawn Moon and the computed one are the same.

## The sky in the shadow

The Moon's shadow is not a dimmer. A point of air q metres from the eye, across the line to the Sun,
sees the Moon shifted by q⊥/D against it. So one table, the light left against the separation of the
two centres, serves the whole sky (`EclipseSky.light`): limb darkening makes the last crescent red.

- **Light scattered once** takes that table's value at each step of the sky dome's march. In
  totality the air overhead is dark to its top and the horizon, 100 km or more away, is still in
  sunlight: the yellow ring is the red-poor light of an ordinary sunset seen through all that air.
- **Light scattered more than once** came from the air round about. The table is averaged over five
  rings of six points, weighted e^(−r/Λ) with Λ = 137, 118 and 102 km for red, green and blue.
  `tools/eclipse_sky_mc.c`, a backward Monte Carlo in a spherical shell of the same air, gave
  those lengths.

Zenith in mid-totality as a share of the day's, green, with 400,000 photons a direction (± 5%):

| Sun | shadow's radius | Monte Carlo | here |
|---|---|---|---|
| 44° | 112 km | 2.20e-4 | 2.16e-4 |
| 44° | 60 km | 5.00e-4 | 5.25e-4 |
| 44° | 30 km | 8.18e-4 | 8.98e-4 |
| 14° | 72 km | 3.83e-4 | 2.95e-4 |
| 70° | 112 km | 2.28e-4 | 2.89e-4 |

Two choices are by eye: the exposure opens a little less than an eye would (`ECLIPSE_EYE`), and the
ground gets 1.7 times the zenith's share, for the bright ring it also sees.

## The corona

Brightness falls from the limb by Baumbach's (1937) law, 0.0532 r^−2.5 + 1.425 r^−7 + 2.565 r^−17
millionths of the disc's centre *(from memory)*. Its shape follows the sunspot cycle: flattened with
long equatorial streamers near a minimum, round and spiky near a maximum. The dates of the turning points are
SILSO's to the maximum of 2024.8 and an 11-year guess after it. The Sun's pole is the IAU's.

**The streamers and prominences are drawn, not observed.** Their number and spread follow the cycle;
where each stands comes from a seed the eclipse's date gives, so an eclipse always looks the same.
On 29 May 1919 there is one great prominence, which both expeditions photographed; its place and
shape here are guesses.

The picture holds the inner corona down, as an eye does. A photograph of any one exposure would
burn it out or lose the outer part.

## The Moon's edge

`LunarLimb` finds, for 720 directions round the disc, the highest ground the eye can see there, from
LOLA's heights (`PlanetElevation`) at the libration of the moment. For Príncipe in 1919 it runs from 2.3″ below
the mean circle to 3.0″ above. The last sunlight comes through the lowest places, which makes
Baily's beads where the real valleys are. The grid is a quarter of a degree, 7.6 km, a median: beads
from smaller valleys are missing, and a peak's top is lost.

## The stars beside the Sun

`ApparentPlace` takes a star from the catalogue to where a telescope meets its light.

- **Bent by the Sun**: (1+γ) GM/(c²r) · cot(χ/2) away from it, for a Sun at distance r and an angle χ,
  the parametrised post-Newtonian first order. γ = 1 is general relativity and gives 1.751″ at the
  limb and 4.07 milliarcseconds at 90°. γ = 0 is the half that Newton's gravity gives light.
- **Aberration**, special-relativistic, from the Earth's velocity round the Sun: 20″, but alike for
  neighbours. Across a plate it differs by hundredths.
- **Refraction**: Smart's two terms with the ground's pressure and temperature *(from memory)*, good to a few
  hundredths of an arcsecond in the difference across a plate above 20°.

Only the 1919 event uses it. The drawn sky leaves all three out ([its budget](observatory.md#error-budget-inside-the-range)).

## Finding one

The Observatory's Solar eclipses panel goes to the next or last one seen from here, or to the middle
of the next total one anywhere, and lists fifteen from 1919 to 2104 where the check finds totality.
Seven of the game's own sites have a total eclipse in the two centuries it covers. The filter passes
1/2400 of the light, by eye; a real one passes about 1/100,000. **The panel's advice to look only
in totality holds outside too.**

## Not modelled

Clouds (but in the [1919 event](eclipse1919.md)), shadow bands, the temperature's fall and the wind,
earthshine on the Moon's face beyond a trace, and the zodiacal light. The polar motion of the Earth
and the difference between the Moon's centre of mass and of figure are ignored: a few tenths of a second.
