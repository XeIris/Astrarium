# Third-party code and data

Astrarium's own code, documentation, Blender model scripts and generated
material textures are under the [MIT License](LICENSE). The files below come
from elsewhere and keep their own terms, which take precedence over the MIT
License for those files. Each entry says where the file came from and what it
asks of a redistributor.

## Code

| what | where | terms |
|---|---|---|
| Godot Engine 4.7 | not vendored; the editor and export templates are downloaded | MIT, © Godot Engine contributors. An exported build contains the engine, so ship Godot's licence notice and its third-party notices with it ([Godot: complying with licenses](https://docs.godotengine.org/en/stable/about/complying_with_licenses.html)) |
| GDExtension interface header | `native/gdextension_interface.h` | MIT, © Godot Engine contributors; the notice is kept in the file |
| three.js 0.160.0 | loaded from a CDN by the archived `web/` build; not vendored | MIT, © three.js authors |
| ERFA (IAU 2000B nutation series) | `sim/observatory/nutation2000b.gd`, built by `tools/build_nutation.py` from ERFA's `src/nut00b.c` | BSD-3-Clause, © 2013–2023 NumFOCUS Foundation; ERFA is derived from the IAU SOFA library. Full terms [below](#erfa); source: [liberfa/erfa](https://github.com/liberfa/erfa/blob/master/LICENSE) |
| d3-celestial (constellation boundaries) | `assets/sky/constellations.json` (`bounds`), built by `tools/build_constellations.py` from `data/constellations.bounds.json` | BSD-3-Clause, © 2015 Olaf Frohn; full terms [below](#d3-celestial); source: [ofrohn/d3-celestial](https://github.com/ofrohn/d3-celestial/blob/master/LICENSE); the boundaries themselves are the IAU's, from CDS VI/49 (Davenhall & Leggett 1989) |

## Data that carries conditions

| what | where | terms |
|---|---|---|
| Gaia DR3 stars, G 6.5–8 | `assets/sky/gaia_g8.bin`, built by `tools/build_gaia.py` | **[CC BY-NC 3.0 IGO](https://creativecommons.org/licenses/by-nc/3.0/igo/)**, ESA's licence for Gaia data ([Gaia licence](https://www.cosmos.esa.int/web/gaia-users/license), read 2026-11-11). **Credit: ESA/Gaia/DPAC** (Gaia Collaboration, Vallenari et al. 2023, A&A 674, A1). `gaia_g8.bin` (positions, magnitudes, colours and proper motions) is derived data, built by our tool from the Gaia archive. It stays non-commercial whatever the project's MIT licence says: anyone using it commercially needs ESA's permission (data.licences@esa.int, [ESDC terms](https://www.cosmos.esa.int/web/esdc/terms-and-conditions)). See [sky.md](docs/physics/sky.md#catalogue-stars) |
| The stars around the Sun in 3D | `assets/sky/neighbourhood.bin`, built by `tools/build_neighbourhood.py` | Derived data, built by our tool from Gaia DR3, the Hipparcos new reduction (van Leeuwen 2007, as the Gaia archive serves it) and BSC5 (below). Gaia and Hipparcos data are **[CC BY-NC 3.0 IGO](https://creativecommons.org/licenses/by-nc/3.0/igo/)** by ESA ([Gaia](https://www.cosmos.esa.int/web/gaia-users/license), [Hipparcos](https://www.cosmos.esa.int/web/hipparcos/catalogues), read 2026-11-11). **Credit: ESA/Gaia/DPAC** (Gaia Collaboration, Vallenari et al. 2023, A&A 674, A1); **Credit: ESA** for Hipparcos (van Leeuwen 2007, A&A 474, 653). The file stays non-commercial whatever the project's MIT licence says: anyone using it commercially needs ESA's permission. Built from queries run 2026-11-12; sha256 `30472e8fe5cd978ffb3837d8d5f55292876036f2fbc4b33da4bab9a957f6fffa` |
| The dust around the Sun in 3D | `assets/galaxy/local_dust.bin`, built by `tools/build_local_dust.py` | **[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)** (Zenodo record licence, read 2026-11-13). **Credit: Edenhofer, Zucker, Frank, Saydjari, Speagle, Finkbeiner & Enßlin (2024), A&A 685, A82**, "A parsec-scale Galactic 3D dust map out to 1.25 kpc from the Sun", data release [10.5281/zenodo.10658339](https://doi.org/10.5281/zenodo.10658339) v1.0.2, file `mean_and_std_healpix.fits` (md5 `10c823a5fcf81b47b6e15530bcdf54dc`). Changed: the posterior mean only, averaged from NSIDE 256 HEALPix onto 1440 × 458 cells even in l and sin b and from 516 radii onto 8 shells (each keeping its integral), the inner 69 pc integral added as a ninth shell, and each density stored as a logarithmic byte. Its units are E of Zhang, Green & Rix (2023), taken to A_V with their extinction curve ([10.5281/zenodo.7811871](https://doi.org/10.5281/zenodo.7811871), CC BY 4.0). sha256 `c3cc0b1cd42a69e7d1c9690ab051a45a7e37b51c6ee761fc939d7ee21a41f1de` as written by CPython's zlib; its header and payload, whatever zlib deflates them, sha256 `78077b9b9500b573620b0fcd1577c6633867d49038eeab039d50b4aae22e73cc`. Also `assets/galaxy/local_dust_grid.bin`, built by `tools/build_local_dust_grid.py` from the same file and under the same terms. Changed: the posterior mean averaged onto cubes in the Sun's galactic frame, 12.5 pc over a box 2.5 × 1 × 2.5 kpc and 2.5 pc within 200 pc of the Sun (100 pc vertically), each the mean of 8 points, stored as a logarithmic byte; sha256 `a6f76e560b19739e64b2d25e0c82764baf45a51ed4d4b4f018f7534bd5db4436` with CPython's zlib, content `cb7b5dd0bc663434cc19986663282c93307bb9d600f7c94f98007ae39e446409` |
| Copernicus DEM GLO-30 | `assets/sites/*.terrain`, built by `tools/build_site_terrain.py` | Free to use and redistribute with this notice: produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved ([Copernicus DEM](https://dataspace.copernicus.eu/explore-data/data-collections/copernicus-contributing-missions/collections-description/COP-DEM)) |

## Galaxy reference images

The six stellar catalogues below in `assets/galaxy/` are adaptations of these
images under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). See
[ESA/Hubble](https://esahubble.org/copyright/) and [ESO](https://www.eso.org/public/copyright/).
The builder registers the images, suppresses foreground sources, fits spherical
light distributions at several scales and estimates their depths. Please keep
the credits and licence with the data.

| Output | Publication JPEG to save locally | Source and credit |
|---|---|---|
| `m51_clusters.bin`, `ngc5195_clusters.bin` | [m51.jpg](https://cdn.esahubble.org/archives/images/publicationjpg/heic0506a.jpg) | [Whirlpool](https://esahubble.org/images/heic0506a/) · NASA, ESA, S. Beckwith (STScI), and The Hubble Heritage Team (STScI/AURA) |
| `m31_clusters.bin` | [m31.jpg](https://cdn.esahubble.org/archives/images/publicationjpg/heic1112f.jpg) | [Andromeda](https://esahubble.org/images/heic1112f/) · ESA/Hubble & Digitized Sky Survey 2. Acknowledgment to Davide De Martin (ESA/Hubble) |
| `m33_clusters.bin` | [m33.jpg](https://cdn.eso.org/images/publicationjpg/eso1424a.jpg) | [Triangulum](https://www.eso.org/public/images/eso1424a/) · ESO |
| `lmc_clusters.bin` | [large.jpg](https://upload.wikimedia.org/wikipedia/commons/e/e6/LMC_full_color_%28Large_Magellanic_Cloud%29.jpg) | [Large Magellanic Cloud](https://commons.wikimedia.org/wiki/File:LMC_full_color_%28Large_Magellanic_Cloud%29.jpg) · Harel Boren, 2024 |
| `smc_clusters.bin` | [smc.jpg](https://cdn.eso.org/images/publicationjpg/eso1008b.jpg) | [Small Magellanic Cloud](https://www.eso.org/public/images/eso1008b/) · ESO/Digitized Sky Survey 2. Acknowledgements to Davide De Martin |

### Galaxy survey data

The following FITS data constrain the depths in two stellar catalogues and
the five `*_dust.bin` volumes built by `tools/build_galaxy_clusters.py`. The builder converts sky coordinates, smooths
and resamples the fields, estimates vertical distributions and packs 3D
extinction coefficients. The Magellanic gas distributions are inferred from
the optical fit and relative distances. The original data files stay external.

| Output prefix | Survey input | Source and credit |
|---|---|---|
| `m31` | [S350 dust mass per area](https://www.astro.princeton.edu/~draine/m31dust/M31_S350_110_SSS_110_Model_All_SurfBr_Mdust.fits.gz) | [Draine et al. 2014, ApJ 780, 172](https://arxiv.org/abs/1306.2304), [Spitzer and Herschel model maps](https://www.astro.princeton.edu/~draine/m31dust/m31dust.html) |
| `m51`, `m33` | [PGC47404 W3 at 7.5″](https://irsa.ipac.caltech.edu/data/WISE/z0MGS/images/PGC47404/PGC47404_w3_gauss7p5.fits), [PGC5818 W3 at 15″](https://irsa.ipac.caltech.edu/data/WISE/z0MGS/images/PGC5818/PGC5818_w3_gauss15.fits) | [Leroy et al. 2019, ApJS 244, 24](https://doi.org/10.3847/1538-4365/ab3925), [z0MGS DR1](https://doi.org/10.26131/IRSA6) |
| `lmc`, `smc` | [Gaia DR3 red clump distances](https://raw.githubusercontent.com/slateroden/XMC_DistanceMap/main/MC_RC_Distance_Map_Oden25_galactic.fits) | [Oden et al., Warped and Hooked](https://doi.org/10.3847/1538-4357/ae5c9e), [Zenodo release](https://doi.org/10.5281/zenodo.18330355), [XMC_DistanceMap](https://github.com/slateroden/XMC_DistanceMap) |

The NASA/IPAC Infrared Science Archive at Caltech provided the WISE data.
NASA funds both the archive and the Wide-field Infrared Survey Explorer,
a joint project of UCLA and JPL/Caltech. The red clump map uses data from
[ESA's Gaia mission](https://www.cosmos.esa.int/gaia), processed by DPAC.

Save each FITS file with its original name alongside the five JPEGs. The
[rebuild procedure](docs/physics/galaxies.md#rebuilding-the-survey-models)
checks SHA-256 hashes for all nine files.

### Milky Way, Sombrero and M87 inputs

Save these files with the names in the first column for
[`tools/build_galaxy_surveys.py`](docs/physics/galaxies.md#three-additional-survey-models).
The linked VizieR queries include column headers, units and all rows. The
hash check excludes comments containing request times.

| Input | Data and attribution | Derived quantities |
|---|---|---|
| [clcfa.tsv](https://vizier.cfa.harvard.edu/viz-bin/asu-tsv?-source=J/ApJ/834/57/table1&-out.all&-out.max=unlimited) | [Miville-Deschênes, Murray & Lee 2017, ApJ 834, 57](https://arxiv.org/abs/1610.05918), VizieR J/ApJ/834/57 | Milky Way molecular cloud centres, sizes and masses |
| [cepheids.dat](https://www.astrouw.edu.pl/ogle/ogle4/MILKY_WAY_3D_MAP/Skowron2019_GalClassCephDist.dat) | [Skowron et al. 2019](https://arxiv.org/abs/1806.10653), [OGLE](https://www.astrouw.edu.pl/ogle/ogle4/MILKY_WAY_3D_MAP/) | Distribution of young stellar tracers |
| [W1.fits](https://irsa.ipac.caltech.edu/data/WISE/z0MGS/images/PGC42407/PGC42407_w1_gauss7p5.fits), [W3.fits](https://irsa.ipac.caltech.edu/data/WISE/z0MGS/images/PGC42407/PGC42407_w3_gauss7p5.fits) | [Leroy et al. 2019](https://doi.org/10.3847/1538-4365/ab3925), [z0MGS DR1](https://doi.org/10.26131/IRSA6), WISE via NASA/IPAC IRSA | M104 infrared residual and ring structure |
| [gccfa.tsv](https://vizier.cfa.harvard.edu/viz-bin/asu-tsv?-source=J/MNRAS/455/820/catalog&-out.all&-out.max=unlimited) | [Oldham & Auger 2016, MNRAS 455, 820](https://doi.org/10.1093/mnras/stv2244), VizieR J/MNRAS/455/820 | M87 globular cluster candidate positions, colours and light |
| [jet.jpg](https://cdn.esahubble.org/archives/images/screen/heic2411b.jpg) | [ESA/Hubble heic2411b](https://esahubble.org/images/heic2411b/), NASA, ESA, A. Lessing (Stanford University), E. Baltz (Stanford University), M. Shara (AMNH), J. DePasquale (STScI) | The fitted 3D optical jet in `m87_clusters.bin` is an adaptation under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |

This work used the VizieR catalogue access tool, CDS, Strasbourg, France
([Ochsenbein, Bauer & Marcout 2000](https://doi.org/10.1051/aas:2000169)).
The M104 cluster distribution uses the profile fit of
[Kang et al.](https://arxiv.org/abs/2209.14677).
The [Milky Way artist’s concept](https://www.jpl.nasa.gov/images/pia10748-our-milky-way-gets-a-makeover-artist-concept/)
by NASA/JPL-Caltech and R. Hurt (SSC/Caltech) is a visual comparison only.

The following notice covers Oden's XMC_DistanceMap.

```text
MIT License

Copyright (c) 2025 Slater J. Oden

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## Public-domain and freely usable data

These need no permission. The credits are given as their sources ask.

| what | where | source and credit |
|---|---|---|
| Voyager spacecraft | `assets/voyager/voyager.glb` | Derived from the [NASA VTAD model](https://science.nasa.gov/resource/voyager-3d-model/). Changes to scale, antennas and engraved cover are described in [Voyager](docs/voyager.md). |
| Voyager reference images | `assets/voyager/*.jpg` | NASA/JPL-Caltech (PIA14111, PIA21740 and the instrument layout), NASA/JPL (engraved cover). Per-image sources in [Voyager](docs/voyager.md). |
| Voyager mission and planetary vectors | `assets/voyager/trajectory.tres` | NASA/JPL Solar System Dynamics, [Horizons](https://ssd.jpl.nasa.gov/horizons/) and [NAIF Voyager encounter SPKs](https://naif.jpl.nasa.gov/pub/naif/VOYAGER/kernels/spk/). |
| Earth colour map | `assets/planet-maps/earth-july.jpg` | NASA Earth Observatory, Blue Marble: Next Generation. Credit: NASA Earth Observatory / Reto Stöckli |
| Earth land mask | `assets/planet-maps/earth-land.png` | Natural Earth 1:10m land polygons, public domain |
| Earth's measured height | `assets/planet-relief/earth.elev`, built by `tools/build_planet_relief.py` from `ETOPO_2022_v1_60s_N90W180_surface.nc` (quarter-degree means) | CC0-1.0, NOAA waiving its rights worldwide. Cite as: NOAA National Centers for Environmental Information, 2022: ETOPO 2022 Global Relief Model, https://doi.org/10.25921/fd45-gt74 |
| Summits, building places and roads at the new observing sites | typed into `sim/observatory/site_relief.gd` and `facilities.gd`; no map file is included | © OpenStreetMap contributors, Open Database License (https://www.openstreetmap.org/copyright) |
| Mars's measured height | `assets/planet-relief/mars.elev`, built by `tools/build_planet_relief.py` from MOLA MEGDR `megt90n000cb.img` (MGS-M-MOLA-5-MEGDR-L3-V1.0) | NASA, not subject to copyright in the US; NASA asks to be credited. Credit: NASA/GSFC MGS MOLA team (Smith et al.), via the PDS Geosciences Node |
| Moon's measured height | `assets/planet-relief/moon.elev`, built by `tools/build_planet_relief.py` from LOLA `ldem_4.img` (LRO-L-LOLA-4-GDR-V1.0) | NASA, not subject to copyright in the US; NASA asks to be credited. Credit: NASA/GSFC LRO LOLA team (Smith et al.), via the PDS Geosciences Node |
| Mars, Moon, Jupiter and Io maps | `assets/planet-maps/` | NASA/JPL-Caltech/USGS, NASA SVS (LRO), NASA PIA07782 (Cassini), JPL Planetary Image Atlas (Voyager/Galileo). Per-file credits and processing are in [assets/planet-maps/README.md](assets/planet-maps/README.md) |
| Yale Bright Star Catalogue, 5th ed. | `assets/sky/bsc5.bin` and the figure stars of `assets/sky/constellations.json`, built by `tools/build_starcat.py` and `tools/build_constellations.py` | Hoffleit & Warren (1991), via NASA HEASARC's BSC5P table |
| Measured ΔT | `sim/observatory/deltat.gd`, built by `tools/build_deltat.py` | U.S. Naval Observatory, IERS Rapid Service/Prediction Centre (`maia.usno.navy.mil/ser7/historic_deltat.data`, `deltat.data`), U.S. Government work |
| Lunar gravity field GL0420A | `sim/flight/lunar_gravity.gd`, built by `tools/build_lunar_gravity.py` | NASA GRAIL, PDS Geosciences Node (Konopliv et al. 2013) |
| Planetary gravity coefficients | `sim/flight/rocketry.gd` | Earth: EGM2008 (U.S. National Geospatial-Intelligence Agency); Mars: MRO120D (Konopliv et al. 2016); Jupiter: Juno (Iess et al. 2018) |
| US Standard Atmosphere 1976 | `sim/flight/rocketry.gd` | NOAA/NASA/USAF (NASA-TM-X-74335), public domain |

## Values from published papers

Tables and coefficients taken from the scientific literature are facts, used
with citations: for example Claret (2000) limb darkening (`sim/limbdark.gd`, from
VizieR J/A+A/363/1081), the Saturn V axial-force curves digitized from Boeing
D5-15481-1, DLR's Falcon 9 return drag (Bykerk & Horchler 2024), JPL's planetary
elements and DE440 masses, the ELP-2000/82 lunar terms as Meeus (Astronomical
Algorithms, ch. 47) truncates them (`sim/observatory/lunar.gd`), the Espenak & Meeus
ΔT polynomials, the IAU 2006 precession, and IAU, IERS and CODATA constants. The
Observatory's reference values come from JPL Horizons, the USNO's data services and
IAU SOFA (`tools/observatorycheck.gd`). The observatory models
(`model_sources/blender/observatories.py`) are this project's own, built from published
dimensions, with photographs and drawings used only as references (Wikimedia Commons, ESO)
and not redistributed. Each value's
source is cited where it is used, in the code and in [docs/physics/](docs/physics/).

The galactic scene ([galaxies.md](docs/physics/galaxies.md)) uses the same way: Bovy's
(2015) MWPotential2014 parameters, read with galpy's source (BSD-3-Clause; no galpy code
is included), the circular-speed measurements of Eilers, Hogg, Rix & Ness (2019) Table 1
(`sim/galaxy/gal_curve.gd`, drawn beside the model's curve), Maraston's (1998) fuel
consumption table (`sim/galaxy/gal_population.gd`), and parameters from Kalberla & Dedes
(2008), Bland-Hawthorn & Gerhard (2016), McKee, Parravano & Hollenbach (2015) and Kroupa
(2001). The papers were read on arXiv; none of their text or figures is redistributed.

## Designs from fiction

The Hail Mary and the Beetle probes are inspired by *Project Hail Mary*, and
future craft inspired by films are planned. These are our own models built from
our own Blender scripts. The MIT License covers that code and geometry only.
It grants no rights in the original works' names, designs or characters, which
belong to their owners.

## Licence texts

Reproduced as these licences require a redistribution to do.

### ERFA

As it stands in ERFA's `nut00b.c`:

```text
Copyright (C) 2013-2023, NumFOCUS Foundation.
All rights reserved.

This library is derived, with permission, from the International
Astronomical Union's "Standards of Fundamental Astronomy" library,
available from http://www.iausofa.org.

The ERFA version is intended to retain identical functionality to
the SOFA library, but made distinct through different function and
file names, as set out in the SOFA license conditions.  The SOFA
original has a role as a reference standard for the IAU and IERS,
and consequently redistribution is permitted only in its unaltered
state.  The ERFA version is not subject to this restriction and
therefore can be included in distributions which do not support the
concept of "read only" software.

Although the intent is to replicate the SOFA API (other than
replacement of prefix names) and results (with the exception of
bugs;  any that are discovered will be fixed), SOFA is not
responsible for any errors found in this version of the library.

If you wish to acknowledge the SOFA heritage, please acknowledge
that you are using a library derived from SOFA, rather than SOFA
itself.


TERMS AND CONDITIONS

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions
are met:

1 Redistributions of source code must retain the above copyright
  notice, this list of conditions and the following disclaimer.

2 Redistributions in binary form must reproduce the above copyright
  notice, this list of conditions and the following disclaimer in
  the documentation and/or other materials provided with the
  distribution.

3 Neither the name of the Standards Of Fundamental Astronomy Board,
  the International Astronomical Union nor the names of its
  contributors may be used to endorse or promote products derived
  from this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
"AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS
FOR A PARTICULAR PURPOSE ARE DISCLAIMED.  IN NO EVENT SHALL THE
COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT,
INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING,
BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT
LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN
ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
POSSIBILITY OF SUCH DAMAGE.
```

### d3-celestial

From the project's `LICENSE`:

```text
Copyright (c) 2015, Olaf Frohn
All rights reserved.

Redistribution and use in source and binary forms, with or without modification, are permitted provided that the following conditions are met:

1. Redistributions of source code must retain the above copyright notice, this list of conditions and the following disclaimer.

2. Redistributions in binary form must reproduce the above copyright notice, this list of conditions and the following disclaimer in the documentation and/or other materials provided with the distribution.

3. Neither the name of the copyright holder nor the names of its contributors may be used to endorse or promote products derived from this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```
