# The Event Horizon Telescope and M87*

The `m87` event: the source (`KerrRay`, `M87Image`), the array and its data (`EhtArray`,
`VlbiSim`, `M87Campaign`), the imaging (`VlbiClean`, `VlbiMap`, `RingFit`), the run (`M87Run`),
the source up close (`M87View`) and the desk's millimetre instruments (`MmInstruments`, `MmSky`,
`MmArray`, `MmEht`). `tools/vlbicheck.gd` holds them to the numbers here. Papers I–VI are the EHT
Collaboration's 2019 series, ApJL 875, L1–L6.

## What is published, modelled and chosen

- **Published**: station positions (paper II) and sensitivities (paper III), nightly opacities
  (paper III table 1), which nights were called and why two were not (paper II), the results a
  measurement is compared with (papers I, IV, VI).
- **Computed**: the light paths round the hole, the redshift, the photon ring, the baselines,
  the noise, and everything after them.
- **Tuned to the observation**: the emission's profile with radius, and a patch that turns the
  2017 bright side. They were chosen so the ray-traced image has the published diameter, nulls
  and bright side. **The source's ring size is therefore not independent evidence for the mass.**
  What the event tests is whether the player's data and reduction give back what is in the sky.
- **Estimates**: how far forecasts miss, the weather of 12–14 April, pointing drift between
  calibrators, shipping time, slew times.

The reduction is blind: `VlbiClean` and `RingFit` receive visibilities and never see the source.

## The rays

Kerr hole, G = c = M = 1, observer at infinity. A pixel at impact parameters (α, β) has
λ = −α sin i and η = (α² − a²) cos²i + β². In Mino time cos θ is an elliptic function, so the
time of each crossing of the equator is known in closed form (Gralla & Lupsasca 2020). With
u = 1/r the radial equation is

    (du/dτ)² = 1 + (a² − λ² − η) u² + 2[η + (λ − a)²] u³ − a²η u⁴

solved by Biermann's formula with Weierstrass's ℘, whatever the roots are. The polar part of φ
is an elliptic integral of the third kind; the radial part is integrated numerically.

Checked against: the Schwarzschild shadow √27; the critical curve (rays 0.3% either side of it
go round the hole, rays well inside and outside do not); a Runge–Kutta integration of the same
equations (radius and azimuth to a part in 10⁴).

## The source

| Quantity | Value | From |
|---|---|---|
| Mass, distance | 6.5 × 10⁹ M☉, 16.8 Mpc | paper VI |
| GM/(c²D) | 3.82 µas | computed |
| Inclination, spin axis | 163°, 108° E of N | paper V: jet at 17° and 288° |
| Spin | 0.9375 | one of paper V's models; not measured |
| Compact flux | 0.66 Jy | paper IV |
| Extended flux | 0.55 Jy, seen only inside a site | total about 1.2 Jy, paper IV |

Light comes from the equator with emissivity log-normal in radius, peak 3.8 GM/c² and width
0.34 in ln r (tuned). The gas flows halfway between free fall and Keplerian (Pu et al. 2016);
brightness goes as the cube of the redshift. The second and third images count two thirds
(Chael et al. 2021). Seen through a 20 µas beam the ring is 41 µas across with nulls at 3.5 and
8.3 Gλ; the papers have 42 ± 3 µas, 3.4 and 8.3 Gλ. Its peak at 6 Gλ is 22% of the compact flux
against about 15% published: the main known mismatch.

Beaming alone puts the bright side near position angle 216°, which matches 2018 and 2021. In
2017 it was at 150–200°, so a patch brightens the disc by up to 55% on one side, and turns by
16° between 6 and 10 April as the published angle does. It moves against the flow, so it is not
one orbiting spot; it stands for turbulence nobody has modelled in detail.

## The campaign

Ten nights, five to use. The call is open 16–20h UT on the day before. Nights that were
observed have their published opacity with 5% scatter; the 8th has its thunderstorm, wind and
engineering tests; the 9th's forecast came true with probability 0.7 (nobody recorded whether it
did); the rest are drawn. A forecast misses ln τ by 0.16 for tonight and 0.12 more a day ahead.

M87 is given the whole of its window, 0h21 to 8h UT. In 2017 it shared the nights with OJ 287,
3C 279 and Sgr A*, and 7 April had none of it. Scans are 5 minutes, one every 18 when 3C 279 is
observed in between, which gives the 25 scans of 6 April (published: 18 on the 5th, 7 on the
10th, 22 on the 11th; here every night can give 26). Fewer calibrators mean more scans and 1.5
or 2.4 times the pointing drift.

Tsys follows the opacity and the elevation from each station's 2017 value with a 60 K receiver
and 260 K air. The South Pole never sees M87 (12.3° below its horizon). Its disks left in
November and reached Haystack on 13 December 2017 (EHT status update, 15 December 2017).

## The data

Baselines come from station positions turned by `EarthFrame`, projected on the sky at M87. Noise
is √(SEFD₁ SEFD₂ / 2Bt) / 0.88 with 4 GHz: ALMA to the LMT is 2.3 mJy in 10 s. A visibility gets
a phase per station and scan, uniform over the circle; a gain per station (3.5–11%) with
pointing loss, worst at the LMT in the evening; 2% and 1° that no station explains. A station
too weak to be followed against the best one within 10 s gives nothing.

Closure phases (round a triangle) and closure amplitudes (over four stations) keep none of the
station errors. The check compares two skies' air on one source: the closures agree to the noise.

The fringe search is 30 s of 2 GHz over 48 delays and 32 rates. The map is a sinc peak on
independent noise, which is what the Fourier transform of a flat cross-spectrum gives. Noise
alone reaches about 4σ somewhere in it; a fringe counts from 7σ (paper III).

## Imaging

As paper IV's DIFMAP pipeline: uniform weights over σ, CLEAN in a disc window 60 µas across,
phase self-calibration and then amplitude, a 20 µas restoring beam, residuals left out. Phases
start from an even disc filling the window. Twenty rounds each CLEAN from nothing and calibrate
on the result; amplitudes join half way and may move by three times the station's calibration
error plus its pointing loss. ALMA's weight is cut to 0.4 (paper IV: 0.1), which brought
synthetic crescents, with and without a halo, back truer; M87's own image did not choose it. CLEAN stops at
0.6 Jy in the disc, where the paper's DIFMAP choice for these nights was 0.5.

The ring is measured as in paper IV, section 9: the centre that makes the radii of peak
brightness most nearly equal; twice their mean; the mean width at half height; the first
Fourier mode for the bright side. The middle's brightness is an upper limit, because the beam
spills light into it. Table 7 gives it to one figure without an error, so ±0.05 is used.

Mass = d / 11.0 × c²D/G. α = 11.0 is paper VI's for DIFMAP images; papers I and VI leave it open to
about a tenth for the source's structure, spin and tilt, and the mass's error carries that.

`RingFit` is the cross-check: a blurred ring with two Fourier modes of brightness, fitted to
closures alone. Its diameter is of a thin ring; blurring by w moves the peak inwards by
w²/(4 ln2 d), which is taken off before it is compared with the image. That leaves it 0.7–1.6 µas
wide on known rings, so it is quoted to ±1.5. χ² says whether a ring fits at all: 0.3–1.3 over
fifteen rings, 3.5 to 22 over ten discs and pairs of blobs, and past 2.5 the fit is refused.

**How well it does.** Recovered minus the source's own ring through the same beam, eight nights
with different noise: diameter −0.1 ± 0.5 µas, width −1 ± 2 µas, bright side +5 ± 3°, asymmetry
+0.12 ± 0.04. The mean recovered diameter is 41.1 µas (published 42 ± 3; by night with DIFMAP
37.2–40.7).

**The known bias.** The image comes out too lopsided: about 0.33 where the source has 0.20 and
the papers 0.20–0.24. An eighth of the source's light lies more than 34 µas out, beyond the
window. CLEAN cannot put it there, and the calibration bends towards the bright side to absorb
it: with that light cut from the source the asymmetry came back within 0.04. A crescent bright
in the east also came back turned by about 20°, because few baselines run that way. The player's
errors add 0.12 to the asymmetry, 8° to the bright side (it comes back 8° too far round on 5 and 6
April, 3° on the 10th and 11th) and 2 µas to the width for this.

**Sizes are pulled towards 40 µas.** Even rings of 30.5, 40.2, 46.7 and 53.3 µas come back as 31.9,
40.2, 44.0 and 47.7 (three nights each). A window 80 µas across changes none of them by more than
the scatter, so the window is not the cause. M87's own ring sits where the pull is nil, which is
part of why it comes back unbiased. For this source, then, agreement with the published diameter shows
that the array and the imaging hold together; it is not a second measurement of the hole.

What a station is worth: without Hawaii the E–W null is not sampled and the middle fills in;
without the LMT nothing shorter than 2 Gλ fixes the total and the bright side is lost.

## The source up close

`shaders/events/m87_source.gdshader` integrates every pixel's ray through the same spacetime in
Mino time, from wherever the camera is, with the emission, flow and weights above. Its thin
bright ring is the second image of the gas. In a 1600 × 1000 frame from 38 GM/c² it lay where
`KerrRay` puts that image, to 0.3% in size (measured once by hand; no check repeats it).

- **Computed**: the light paths, the photon ring, the shadow, the redshift.
- **Tuned to the observation**: the glow's profile with radius, and the bright side of 2017.
- **Published**: the jet's direction, and its width growing as distance^0.58 out to about
  4 × 10⁵ GM/c².
- **Illustrative**: streaks in the gas, the jet's lumps and brightness (raised with distance so
  that it can be seen), the visible-light colours, the stars and the galaxy's glow.

"As the EHT could see it" is the source blurred to 20 µas, not the player's image.

## Free play

The desk's millimetre instruments work at 230 GHz on any date, with April 2017's sensitivities
and median air (`EhtArray`). They see what `MmSky` holds:

| Source | Flux and size | From |
|---|---|---|
| M87, Sgr A*, 3C 279, 3C 273, OJ 287, Cen A, J1924-2914, NRAO 530, NGC 1052 | total, compact, core size, April 2017 | Röder et al. 2025, tables 1 and 2; M87's compact flux is paper IV's |
| Cas A, the Crab, Cygnus A | the L-band spectrum carried on to 230 GHz | Baars et al. 1977; the shapes are illustrative |
| Orion KL | 12 Jy in the hot core, 63 Jy round it | estimate |
| Sun, Moon, planets | even discs, 92 K (Neptune) to 5900 K (Sun) | rounded from memory, not looked up |
| A star | a Sun-like star of its V magnitude, 6000 K | estimate; a red giant is far brighter |

- **A dish** maps through a Gaussian beam of 1.22 λ/D. The noise is the radiometer's over
  2 × 8 GHz, three times worse for the drifting air (an estimate). The exposure is per beam.
- **ALMA and the SMA** use the antennas where the site draws them. The map is the dirty map,
  with no CLEAN: a planet keeps its edge and loses its disc, and few antennas leave ripples.
- **The EHT** takes a scan every 20 minutes for 24 hours wherever two stations see the target,
  including the South Pole. It runs the campaign's correlator and half its rounds from three
  starts (even discs of radius 30, 12 and 42 µas) and keeps the image that fits the closure
  phases best. One start is not enough: the wide one splits a single core in two, and
  Sgr A*'s ring does not fit the window made for M87*. The published compact flux sets CLEAN's
  stopping point. With no fringes between sites it makes no image and says why.

Sgr A* is M87*'s ray trace scaled to θ_g = 4.8 µas (2022, paper I) and blurred by the gas on
the way (23.5 × 12 µas at 82°, from memory). **Its ring size is therefore put in, not
predicted.** A bright side goes round in 17 minutes, a choice inside the published 4–30. Over
three seeds the ring comes back at 51.5–51.8 µas (published 51.8 ± 2.3) and M87*'s at 40.9–41.9.
The other cores are Gaussians of the published size, without their jets.

Not modelled: weather other than April 2017's median, each telescope's Sun limits, spectral
lines, and changes of flux with date.

## Left out

Polarisation, frequency dependence, scattering for M87 (negligible), variability within a night,
bandpass and delay calibration beyond one clock per station, and the papers' other two pipelines.
