# GW170817

The `gw170817` event: Fermi's burst monitor (`Gbm`), the interferometers' data and the chirp
(`KnStrain`), the three-detector sky map (`KnSky`), the Swope telescope's search (`SwopeHunt`), what
the light says (`KnFit`), the published numbers (`KnData`), the source close up (`KnSourceView`) and
the run (`Gw170817Run`). `tools/kilonovacheck.gd` holds them to the numbers here. The noise,
waveforms and matched filters are [the gravitational-wave library's](gravitational-waves.md).

Time counts from the merger's arrival at the Earth's centre, 2017 August 17 12:41:04.43 UTC
(GPS 1187008882.43). Dates are when things reach the Earth.

## What is published, modelled and estimated

- **Published**: the chirp mass, masses, tilt, distance and place; the burst's spectrum, pulse
  shape and fluence; the detectors' pointing directions; the 88 galaxies searched, with their
  probabilities; the light curves in eleven bands; the group's velocity.
- **Drawn fresh each run**: all detector noise, the gamma-ray counts, the wave's polarisation and
  phase, the air over Las Campanas, every pixel of every picture.
- **Modelled**: the crystals' response, the galaxies' shapes, the kilonova between its measured
  points, everything in the source view past the orbit.
- **Estimates** are named below where they are used.

Every result a player sees is computed from that run's own data. The published values appear only
beside them.

## The day

| UTC | s | |
|---|---|---|
| 12:41:03.39 | −1.04 | Livingston's electronics saturate for a few milliseconds |
| 12:41:04.43 | 0 | the merger's wave passes |
| 12:41:06.17 | 1.74 | the gamma-ray burst starts |
| 12:41:06.47 | 2.04 | Fermi triggers; its notice goes out 14 s later |
| about 12:47 | 360 | the automatic search lists Hanford's signal alone |
| 13:08:17 | 1633 | the first notice to observers |
| 23:13 | 10.5 h | the Sun is 12° down at Las Campanas |
| 23:33 | 10.9 h | the Swope's ninth picture, with the new star in it |
| 01:27 | 12.8 h | the field sinks past three airmasses |

The trigger is not the start: the pulse reaches a tenth of its height 0.31 s before it. Over 42 seeds the
start read off the counts averages 1.72 ± 0.07 s with quoted errors of 0.06.

**The trigger barely fired, and here it sometimes does not.** The flight software watches several windows at
once, two crystals above 4.5σ; the run tries 0.064, 0.256, 0.512 and 1.024 s. It fires in 37 of 42 seeds. With
the 0.256 s window alone, the one that fired in 2017, it is nearer six in ten.

## The gamma rays

The burst is Goldstein et al. (2017, ApJ 848 L14)'s: a pulse exp(−((t − t_p)/σ)²) peaking 0.114 s
before the trigger, σ = 0.129 s rising and 0.306 s falling, with a cut-off power law (index −0.62,
peak 185 keV, 1.8 × 10⁻⁷ erg/cm² over its interval), then a 10.3 keV blackbody tail from 0.8 to
2.0 s with 0.61 × 10⁻⁷ erg/cm². `Gbm.fold` turns the fluences into counts through a 12.7 cm crystal.
How much a crystal stops at each energy is a rough curve, not the instrument's response matrix. Seen edge on
it keeps 0.2 of its face-on response, an estimate for its side and what scatters off the spacecraft.

Crystals point as in Meegan et al. (2009), table 1. The spacecraft's axes at that moment are solved
from the four places its notices gave both on the sky and in its own frame. The angles from the
burst that follow, 39°, 15° and 42° for detectors 1, 2 and 5, match the published ones.

**The orbit's phase is a reconstruction.** It is set so that Fermi passes over the published
sub-satellite point (321.53° E, 3.90° N, heading south) at the trigger. No orbital elements were
used. The solved attitude agrees with it independently: the spacecraft rocks 50.1° from the zenith,
square to its motion. From there the source stands 82° from the zenith, 29° clear of the Earth's
edge, and rose 462 s before the merger. Fermi enters the South Atlantic Anomaly about 120 s after it.
The data stop there.

The background, 320 counts/s for each crystal at 50–300 keV, is published. Its split between the
other bands and its slow drift are estimates. Direction comes from how twelve crystals share the
counts, widened by the published 7.6° of systematic error. Over fourteen seeds the 90% area averaged
1930 deg², where the published ones are 1100 to 1800. The simple response throws some information
away.

## The chirp

The signal is a TaylorF2 chirp of 1.1975 M☉ in the detectors' frame (Abbott et al. 2019, PRX 9,
011001; 1.186 at the source, which is 1% redshifted), mass ratio 0.87, tidal deformabilities of 300,
40.7 Mpc away and tilted 151°. It is added to second-run noise. The expected signal-to-noise is 16
at Hanford, 28 at Livingston and 3 at Virgo; the published values, with their own noise, are 18.8,
26.4 and 2.0.

Livingston's glitch is a short spike with a ringing tail. Its height is an estimate from the published
spectrogram. The paper removed 0.2 s with half-second edges; the player chooses both. A cut takes signal
with it: about 16% of the squared signal-to-noise for theirs, half of it for two seconds.

The search compares the data once with a reference chirp, sums the product in some 180 blocks of
frequency, and tries every other chirp on those sums (Zackay, Dai & Venumadhav 2018). Then it averages
over masses, mass ratios from 0.7 to 1 and equal spins up to 0.05. The templates carry the signal's
own tidal term; leaving it out moves the mass by 10⁻⁴ M☉. Over eight seeds the error quoted (5 to 6 × 10⁻⁵)
matches the scatter. The answer sits 5 × 10⁻⁵ M☉ high even without noise: that is the pull of the flat
prior in ratio and spin, since each of them trades against the mass.

A match with χ² over 20 for each degree of freedom is not taken for a chirp. The glitch alone gives a match of
120 with a χ² near 5000; a clean chirp gives 1, and one with a second cut out of it 3 to 8.

## The sky maps

Two sites' arrival times, loudness and phases go through `GwSky.locate`. A third detector that
hardly heard the wave is no use as a peak: its loudest moment is as likely noise. `KnSky` reads its filter's
output at the moment each direction predicts and weighs that instead. This is how Virgo's silence
counts. The published 90% areas are 190 deg² with two sites and 31 deg² with three (GCN 21513;
28 and 16 deg² in later analyses). On a map 1° to the pixel for two sites and finer for three, ours
over eight seeds run from 168 to 229, 197 on average, and from 15 to 65, 29 on average, and the source
lies inside the 90% area each time. The median distance at the galaxy averages 40.4 Mpc for a true 40.7.

The distance is a median over direction and tilt. A face-on pair far off looks like a tilted one
nearer by, which is why the range is wide.

## The hunt

The list is Coulter et al. (2017, Science 358, 1556), table S1: 88 galaxies with their
probabilities and image numbers. Distances (50 of them) are from the CLU and GLADE lists that
circulated that day; the other 38 are shown as unknown, not filled in.

The telescope: 1.0 m, 29.7′ on a side at 0.435″ a pixel, 37 s to read out. Settling (50 s) and
slewing (1.5°/s) are estimates, set so that eight 60 s fields take the twenty minutes they took.
Seeing averages 1.05″ at the zenith, also an estimate. Nights end at 19.5° altitude and are always clear.

Pictures come from the Observatory's `Imager`, with the galaxies painted by `DeepSky`. The template
is a 25-minute frame of the same field weeks before, blurred to match and scaled. No such pictures were taken: the
real search compared by eye with archive images from other telescopes. Particle hits,
badly subtracted middles and noise peaks are what they are; none is placed. Stars that fill their
pixels, and the column they spill down, are masked. A reported position is
followed whether or not anything is there. Magnitudes carry a nightly zero-point error of 0.015 mag.

### The offset's direction

The new star is 10.31″ from the galaxy's middle: 5.18″ east and 8.92″ north. Two papers print the galaxy's
offset from the star, with the signs turned round. The first circular's i = 16.0 was replaced by 17.476.

## Galaxies in a frame

`DeepSky` paints galaxies into optical frames of the Observatory. The 88 neighbours other than NGC 4993
have **stand-in** sizes, shapes and angles, estimated from their blue magnitudes, and where the
magnitude is unlisted, that is a guess too. The bright ones (Messier's and others) carry sizes,
axis ratios and colours typed from memory of the RC3 catalogue: they were not checked against it.
All are smooth: no arms, dust or bars. Their light is cut at ten half-light radii (more for ellipticals), and
the level there is taken off so that no edge shows. The faint stars round NGC 4993 are invented ones too.

## The light

`KnData.LIGHT` holds the published magnitudes, AB and as observed (Drout, Cowperthwaite, Smartt, Tanvir,
Arcavi, Valenti and others, 2017). Tanvir's were published with extinction removed, and it is put back. Between
points it interpolates; beyond them it uses the slope. The kilonova shows in any optical frame of the
Observatory on the right dates.

**Errors of the published fits.** `KnData.FITS`' radius errors are wider than the papers' own (Smartt et al. quote
2 to 6% for days 1 to 4): they are what separates one paper's radius from another's. The player's fit widens its
own by √(χ²/dof) when a blackbody fits badly.

The model beside it is Villar et al. (2017, ApJ 851 L21)'s three shells, heated by radioactive decay
(Korobkin et al. 2012) that partly escapes (Barnes et al. 2016), with light diffusing out as in
Arnett (1982):

| | Mass, M☉ | Speed, c | Opacity, cm²/g | Coolest, K |
|---|---|---|---|---|
| blue | 0.020 | 0.266 | 0.5 | 674 |
| purple | 0.047 | 0.152 | 3 | 1308 |
| red | 0.011 | 0.137 | 10 | 3745 |

## What the light says

- **Temperature and radius**: one blackbody through each night's magnitudes, allowing 0.08 mag for
  its not being one. The Swope has B V g r i. The u and near-infrared points are other telescopes'
  published values, marked as such, and can be left out.
- **Speed**: radius over time. It is compared with the published fit nearest in time, not with one number.
- **Mass**: the three shells with their masses scaled together to all the magnitudes. The model has a
  published scatter of 0.24 mag. Its limits: spheres one inside another, constant grey opacities, one
  speed each. Other models of the same light give 0.03 to 0.08 M☉.
- **Hubble's constant**: the wave's distance at the reported galaxy, with every tilt allowed, against the
  group's 3017 ± 166 km/s (Abbott et al. 2017, Nature 551, 85). The answer is the peak of a lopsided
  curve, with unequal errors either side of it. **It reads low on purpose.** The published estimator peaks where the
pair would be seen face-on, and this one is tilted: 40.7 Mpc and 3017 km/s are 74 km/s/Mpc, but over 26 seeds
the peak averages 66 ± 1.6, as the published 70 +12 −8 also sat below it. The value put in lies inside the
quoted range every time. For a wrong galaxy the velocity is
  its catalogue distance times 70 km/s/Mpc, which is circular and serves only to show a number.

## The instruments

`swope` (u B V g r i) and `fermi_gbm` stay in the Observatory after the event. The Swope's
throughput (0.20) is an estimate, argued from its published limits.

## The source

Lengths, masses, orbit and tides are computed: stars of 12 km (Abbott et al. 2018: 11.9 ± 1.4 km),
1.48 and 1.26 M☉ (a pair inside the published ranges with the right chirp mass), the orbit from the
waveform (`KnOrbit`), over a hundred turns in its last second, each star lengthened by (M′/M)(R/a)³. Their glow is raised; real ones would be almost dark.

After contact the shapes are modelled. Whether the remnant collapsed at once is unknown. The debris is
drawn in velocity, since each grain keeps its speed, so the cloud keeps its shape and the view widens
with c·t. Its three parts have the table's temperatures and optical depths, blue over the poles
and red round the equator. Colours are deepened and brightness is evened out: the real one fades a hundredfold.
In the first minutes the equator's debris is drawn blue-white and the poles white: both are far hotter than any
colour the eye tells apart. The pair bends the stars behind it at under half its true strength: the orrery's lens is a black hole's, with a
shadow that a neutron star does not have, and at this strength it stays hidden behind the star.
The knots, the jet's look and the gas around it are illustrative. The jet's narrowness and its angle to us, 15–30°, come
from radio interferometry (Mooley et al. 2018).
