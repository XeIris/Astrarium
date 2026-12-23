# Gravitational waves

What `sim/events/gw/` computes, where its numbers come from, and how close it gets. It serves
the GW150914 and GW170817 events and the interferometers on the Observatory's desk.

## Library

Static functions on `PackedFloat64Array`s, safe on workers. Load by class name. Times are seconds;
in a `GwData` they count from the event's reference instant (arrival at Earth's centre).
Directions are J2000 `DVec3`s (`EarthFrame.radec_vec`, radians). Masses are detector-frame, (1+z) times the source's.
Spectral densities are one-sided. Transforms are in strain/Hz: x̃(f) = Σ x e^(−2πift)/fs.

| Script | What it gives |
|---|---|
| `GwWaveform` | `bbh(m1, m2, chi1, chi2)` (IMRPhenomD), `bns(m1, m2, Λ1, Λ2)` (TaylorF2 with tides). `tilde(df, n, mpc, t, f_low)` → [re, im]; `series(fs, n, at, mpc)` → h(t)'s two phases; `time_of(f)` the track of the chirp; `project(F₊, F×, cos ι, φ)`; `final_mass()`, `final_spin`, `radiated`; `masses(mc, q)`, `tidal()` |
| `GwDetector` | `DET` (H1, L1, V1: place, arms, colour); `frame(jd)` then `placed(key, frame)`, `pattern()`, `delay()`; or `response(key, dir, psi, jd)` and `between(a, b, dir, jd)`; `ring(a, b, dt, jd)`; `gps(day, sec)` |
| `GwNoise` | `asd()`, `curve()` (with lines), `psd()`, `horizon(key, wave)`; `stretch(det, "O1"/"O2", seed, gps, at, n, fs)`; `blips()`; `add_glitch()` with kinds blip, scatter, saturation |
| `GwData` | A network's data: `GwData.new(jd_day, utc_seconds, "O2", ["H1","L1","V1"], seed)`, `add_signal(wave, dir, {psi, cosi, phi, mpc, t})`, `glitches`, then `strain(det, t0, n, fs)` → {x, t0} for any stretch, always the same samples |
| `GwDsp` | `cfft`, `rfft`, `irfft`, `spectrum`, `welch`, `gain` and `filter` (band, notches, whitening), `matched`, `peak`, `chisq`, `q_map`, `excess`, `gate` |
| `GwSearch` | `prepare(data, {det, t, span, noise, lo, hi, until, gates})` then `filter(prep, wave)`, `loudest()`, `coincident()`; `try_template()`, `around()`, `weigh()` for the masses; `triggers()` and `slides()` for the false-alarm rate |
| `GwSky` | `locate([loudest(), …], jd, step, draws)` → sky map, areas, distance samples; `quantiles()`, `grid()` and `level()`; `redshift(mpc)` |

Typical use, on a worker:

```gdscript
var d := GwData.new(clock.day, clock.sec, "O2", ["H1", "L1", "V1"], seed)
d.add_signal(GwWaveform.bns(1.46, 1.29, 300, 300), dir, {"cosi": -0.9, "mpc": 40.0}, 20.0)
var p := GwSearch.prepare(d, {"det": "L1", "t": -30.0, "span": 64.0, "noise": 256.0, "fs": 2048.0, "lo": 30.0, "hi": 900.0})
var k := GwSearch.loudest(p, GwSearch.filter(p, template), -0.1, 0.1)   # {t, snr, chi, phase, …}
```

A neutron-star binary spends 55 s above 30 Hz and 160 s above 20 Hz: `span` must hold the template,
which ends at t, so the stretch's middle goes before the merger. Rates are powers of two, 512–4096 Hz. Cost on one M5 core:
a 65536-point complex FFT 45 ms; 64 s of noise at 1024 Hz 60 ms; a black-hole template tried on two detectors 15 ms;
`triggers()` 0.35 s per detector-minute; `locate()` for two detectors 1.7 s. O2's Livingston glitch is
`glitches.append({"det": "L1", "kind": "saturation", "t": …, "amp": …, "tau": …, "f": …, "ring": …})`.

## The waveforms

- **Black holes**: IMRPhenomD ([Khan et al. 2016](https://arxiv.org/abs/1508.07253)), the dominant (2,2) mode with
  spins along the orbit. The remnant's spin and the radiated share are the fits of
  [Husa et al. 2016](https://arxiv.org/abs/1508.07250). Time zero is the peak of the strain.
- **Neutron stars**: TaylorF2 with the tidal terms of [Wade et al. 2014](https://arxiv.org/abs/1402.5156), with the
  leading-order amplitude; cut at the last stable orbit's frequency.
- **Left out**: precession, eccentricity, higher modes and memory.

## The detectors' noise

One-sided densities are broken power laws typed from the published O1 and O2 curves (P1500238, G1801950, G1801952),
with the strongest power, calibration and suspension lines. Noise is made in 16 s blocks, half overlapped under a
power-complementary window and numbered by GPS time, so any stretch asked for twice is the same to the last bit.
Blips come at the published rate per day. **Estimates**: line widths, the scatter of the lines' amplitudes, the blips'
SNR distribution, the length of locks and the time to regain one.

## GW150914

The published source is put into that noise: detector-frame masses 38.9 and 31.6 M☉, RA 1.95, Dec −1.27, ψ 0.82
([arXiv:1905.00869](https://arxiv.org/abs/1905.00869)). **An estimate**: tilt 143° at 470 Mpc, chosen together because they
give the published network SNR of 24; the data cannot separate the two. The clock's zero is the arrival at Earth's
centre, 09:50:45.408 UTC. Nothing the player reads comes from this list: each number is worked out from the samples.

| Step | Method | Error quoted |
|---|---|---|
| Delay by overlay | Best correlation of the band-passed, whitened traces, one turned over | noise from the slope of the traces, plus 0.29 rad of phase (below) |
| Template | Matched filter, Allen's χ² in 8 bands, SNR marked down as in Usman et al. 2016 | |
| Masses, spin | 195 templates on a grid, then 420 drawn where they did well and 420 more where those did, weighted by exp(SNR²/2), a prior flat in the two masses and the volume each could be heard in; common spin within about ±0.5 | half of the middle 68% round the median |
| Chance | Slides of 0.1 s; pairs within 15 ms | counts: 1/(1 + n) of the time slid |
| Sky, distance | The two sites' times, phases and SNRs against every direction, tilt and polarisation, prior ∝ distance² | 16% to 84% of the draws |
| Source masses | Divided by 1 + z of the distance found (H₀ 67.9, Ωm 0.3065) | both added in quadrature |

**The overlay reads 0.3 ms long.** Sliding one trace over the other takes the sites to see opposite phases. For this
source they miss by 0.287 rad, and without any noise the overlay gives 7.29 ms where the true delay is 6.98 ms. Over
sources with such a delay, weighted by how far they are seen, 69% lie within 0.29 rad: the overlay's quoted error holds that
much. The matched filter fits each site's phase and has no such error, so its delay replaces the overlay's.

**The weights.** A pair that can be heard to a distance r had r³ more room to be in, and its distance is known no
better than its SNR ρ allows: together r³/ρ⁴. An answer that runs off the masses tried asks for another scan, on a wider grid.

**One noise in thirty misleads.** With 64 s of noise and all the band, 40 seeds give 30.4 ± 0.6 M☉ with quoted
errors of 0.66, a pull of −0.1 ± 0.9. Seed 102 of `gwcheck only=weighing` is the exception: its noise truly fits a lighter,
spinning pair better, by a factor above e⁶, and no weighing can know.

**False alarms.** T of coincident data slid in steps of 0.1 s stands for T²/0.1 of noise: 10 minutes for 42 days, an hour
for 4 years. The published 203,000 years came from 16 days and a bank of some 250,000 templates; the player's
number counts one template.

Recovered through the player's own actions over 16 seeds (`gwcheck only=campaigns seeds=16`): mean ± scatter, the mean
of the errors the run quotes, and what was put in.

| | Recovered | Own error | Put in |
|---|---|---|---|
| Delay, matched filter (ms) | 7.00 ± 0.21 | 0.24 | 6.98 |
| Delay, overlay (ms) | 7.30 ± 0.13 | 0.36 | 7.29 (method) |
| Network SNR | 23.4 ± 1.1 | 1.0 | 24.2 |
| Chirp mass as received (M☉) | 30.2 ± 2.0 | 1.5 | 30.5 |
| Final spin | 0.664 ± 0.047 | 0.042 | 0.681 |
| Heavier, lighter (M☉) | 38.1 ± 2.7, 27.2 ± 3.4 | 3.2, 3.6 | 35.4, 28.8 |
| Final mass (M☉) | 62.1 ± 2.9 | 2.7 | 61.1 |
| Radiated (M☉c²) | 3.0 ± 0.4 | 0.3 | 3.0 |
| Distance (Mpc) | 435 ± 65 | 115 | 470 |

The chirp mass and spin come out within 1.5 standard errors of what was put in. The masses still lean apart: the
true ratio, 0.81, is near the end of its range at 1, so more of what the data allow lies below it than above. The SNR
is 3% low, because the band starts at 35 Hz and the noise is measured, not known. The sky map's 90% area averages 290 deg²,
half the 610 deg² first published. That figure allowed 10% and 10° of calibration error in the sites' strain; with the
better calibration of the run's end it was 230 deg², and with none 150 ([arXiv:1304.0670](https://arxiv.org/abs/1304.0670)). Ours assumes none.

## The source and the mirror

`GwBinary` takes the orbit's phase and rate from the waveform itself and the separation from Kepler's rule at that rate, as
the discovery paper's figure 2 does. **Modelled**: the last 8 M after the peak, a plain fall together. Sizes and distances are
true; both holes bend the sky by the orrery's two-hole lens, whose superposition is itself
illustrative ([lensing](lensing.md)). The merged hole's wobble is not drawn. The sky behind is ours, as a stand-in.
**Illustrative**: the sheet, whose height is the plus polarisation in the orbit's plane times the distance, 15 times too
tall, each point delayed by the light's travel and faded out near the holes, where there is no wave yet.

The mirror view moves one end mirror of Livingston's by its share of the difference between the arms, about 2 × 10¹⁵ times too
large. The wave came so that 88% of the difference was in that arm and 12% in the other. The noise, far
larger than the wave at low frequencies, is left out.

## Free play

`GwInstruments` puts LIGO Hanford, LIGO Livingston and Virgo on the Observatory's desk for the first two observing runs
(12 September 2015 to 19 January 2016; 30 November 2016 to 25 August 2017, Virgo from 1 August). GW150914 and GW170817 are
there at their times (GW170817 without Livingston's glitch); the runs' other events are not. With *The observing runs* the strain is made for the run, not LIGO's own recording, and a small bank
of black-hole templates closes in on the loudest, plus one neutron-star template. With *Add a test binary* the search uses the
binary's own waveform, so it does as well as any search could. Heard means two sites past SNR 5 and 10 together: the
desk's own rule. Both detectors are taken to be observing all the time.
