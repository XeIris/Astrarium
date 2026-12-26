# AGENTS.md

Astrarium: a relativistic orrery, a 36-lesson astronomy course and a spaceflight
simulator, in Godot 4.7 / GDScript at the repo root. [README.md](README.md) covers
running, exporting and the command-line options. [docs/godot.md](docs/godot.md)
covers the render pipeline, colour management, the temperature pass and GDScript
traps. `sim/flight/`, `model_sources/blender/` and `shaders/` have their own
AGENTS.md. Read `shaders/AGENTS.md` before editing how a body looks
(`sim/*_visual.gd`, `sim/terrain.gd`, `sim/prominence.gd`, `sim/sky.gd`).

## Git commits

Use descriptive conventional messages. Explain non-obvious changes in the commit
body.

## `web/` is frozen

`web/` is the archived Three.js build. Do not edit it and do not port changes
back to it. Some checks in `tools/` still run it as a numeric reference
(`physcheck.sh`, `flightcheck.gd` + `flightref.mjs`); that is its only remaining
use. [web/README.md](web/README.md) still describes the physics and scenario
design.

## Comments

- Comment *why*, not *what*: a non-obvious reason, a source for a number, a trap.
  One or two lines is the default.
- API documentation may state units, ownership, lifetime and failure behavior;
  avoid narrating assignments that the code already makes clear.
- A derivation longer than ~10 lines goes in `docs/physics/<topic>.md`, with a
  one-line pointer in the code.
- No history (what the code used to do, which bug a line fixed). That belongs in
  the commit message.
- No references to the web build beyond one line in a file header, and no banner
  separator lines.
- Many existing files are denser than this. Don't match their density.

## Units and precision

- Physics is in AU, M☉ and years, so `G = 4π²` exactly. Never put a scaling fudge
  in the physics; rendering exaggeration belongs in the preset's `sceneScale` /
  `bodyScale`. Scene units ≠ AU: `state.scene_scale` converts. Collision radii on
  a body are in AU; rendered radii are in scene units.
- `sim/flight/` is SI (metres, seconds), because an ascent in AU loses most of a
  float's mantissa. `Rocketry` supplies conversion constants (`GM☉ =
  1.32712440018e20 m³/s²`); vessel environments, guidance targets and Spaceflight
  convert world bodies at their boundaries. The frame coordinator converts
  accepted coordinate seconds to orrery years. Keep local integration in SI.
- Physics state is double: `DVec3`, never `Vector3`. Orrery and flight cameras
  sit at the origin and nodes are placed at `abs.rel_v3(cam_pos)` (a floating
  origin), so world space is camera-relative. The isolated model studio uses
  its own camera convention. See [docs/godot.md](docs/godot.md).
- Finite inputs do not guarantee resolved motion or diagnostics. Preserve accepted
  time on numerical stops and show unavailable energy explicitly; see
  [the numerical limits](docs/physics/numerics.md).

## What a body is

- `structure_of(spec)` in `sim/structure.gd` is the single source of truth for
  radius, shape, interior and stability. Every consumer reads `b.structure`.
  Call `refresh_structure(b)` whenever mass or spin changes, including after a
  merger. New thresholds go in `structure.gd`, never in a second place.
  Consumers treat each published structure dictionary as immutable; inspection
  reads it without deriving another. Even a small mass change can cross a limit.
- Measured beats modelled: a spec with `radiusSun` / `teff` / `luminosity` /
  `radiusKm` (e.g. from `sim/starcat.gd`) overrides the evolutionary track. A
  measured `radiusKm` is also the contact distance.
- Collision distance is physical: black holes use their mass-derived Schwarzschild
  scale (`Physics.schwarzschild`); a spec cannot override `rs`. Other bodies
  use an explicit `contactAU`, otherwise their physical radius. Scene/body scale and
  true-scale toggles must not change physics. Check conservation independently
  of the archived numeric reference; matching it can reproduce its defects.
- Pair gravity is Newtonian plus pairwise 1PN (weak field only), integrated by
  fourth-order Yoshida; it is not a strong-field binary model. Displayed ISCO/Kerr
  radii do not govern these orbits; GW drag is illustrative. Both kernels must stay
  bit-identical. See [the compact model](docs/physics/compact-dynamics.md).
- Tides, winds and Roche-lobe overflow are a secular pass after each accepted
  sub-step, in both kernels; ageing and novae run per frame in `main._step_secular`
  and `check_structural_limits`. See [secular evolution](docs/physics/secular.md).
- Spawning and editing validate complete requests before mutation and share
  `derive_body()` for intrinsic properties. The stage's edit boundary applies
  explicit position/velocity patches in double; omitted/null vectors preserve
  live integrated state. Derivation during mergers/reclassification must not
  restore stored spawn coordinates. Type changes belong to structural events.
- A structural limit is an event: `check_structural_limits()` in `main.gd` must
  act on it (a neutron star past the TOV mass collapses; a white dwarf at the
  Chandrasekhar mass detonates). Unsupported equilibrium requests are rejected
  before spawn/edit/preset mutation by `Structure.input_error`; near-limit
  warnings are not destruction commands. See [the model domain](docs/physics/structure.md#supported-requests-and-physical-events).
- Appearance is a consequence. `ClimateLook` turns a world's climate into uniforms that ease in
  without a rebuild; a stated spec value wins. A planet derives its insolation from where it is
  and which stars light it (`insolation_at`), then its temperature, ice line and
  biomes. A preset states a value only when it can't be derived (Venus's 737 K is
  stated; Mercury's temperature is not).
- A rocky or ocean world (`ClimateInputs.applies`) owns its `b.climate`. Its inputs are
  flat spec fields validated by `Structure.input_error`; what a spec leaves unstated is
  drawn once, seeded from the body and `seed=`, and does not move with later edits. The
  home world keeps `Climate.HOME_INPUTS` instead of a draw. See
  [a climate per world](docs/physics/climate.md#a-climate-per-world).
- The composition editor's expectation is the model on a scratch body (`Composition`), never a
  second formula, and it writes nothing on the stage. A new gas also reaches its row through
  `Atmosphere.GASES`.
- Outgoing longwave comes from the gas column (`Atmosphere`), and water from that
  world's inventory and gravity, never Earth's. A new gas is a row in `Atmosphere.GASES`
  and a domain in `ClimateInputs.DOMAIN`. Earth, Mars and Venus calibrate the fits, so
  matching them proves nothing; see [what tests it](docs/physics/climate.md#where-the-constants-come-from).
- Neutron `spinHz` is physical cycles per second and overrides modelled
  `spinFrac`. `visualSpinRadS` is an explicit display rate per unpaused render
  second; it must not alter structural support. See the visual contract.

## Size and the camera

- Rendered size goes through `render_radius`: the true radius (a black hole's
  horizon) under `state.true_scale`, and otherwise a magnified stand-in
  (`base_radius`, or `hole_render_radius` for black holes, scaled by real/reference
  radius so the mass slider still changes size). Lensing, the disc and mesh wells
  size from a hole's rendered horizon; contact never does. Switching conventions
  at runtime means `rebuild_visuals()`.
- A true-scale body is usually sub-pixel and is drawn by the point-source marker
  (`sim/marker.gd`). Picking, the near plane and the follow camera must work at a
  rendered radius of 1e-5. Check: `solar`, true scale, fly to Earth.
- An edited body eases into its new size (`size_ease`), and the follow camera
  glides (`radius_to`). Deliberate camera moves go through `jump_cam_radius`, or
  a glide already in progress drags the view back.
- Following a body is exact tracking plus a decaying offset (`track_follow`,
  `glide_target_to`), never a lerp toward it: a first-order lag rubber-bands.

## The crust

`sim/planet_relief.gd` is `shaders/bodies/terrain.gdshaderinc` on the CPU, hash included, so what a pin reads is
what the planet draws. Change both together; `pincheck gpu=1` compares them. A rocky surface's noise
uses an integer hash for this reason (`TERRAIN_EXACT`); cloud decks, giants and rings keep theirs.

## The surface

`sim/surface/` runs only while someone stands on a world (`Showcase.stand`), a vessel comes down on a dry
mapped one (`SurfaceGround`: the Moon, Mars), a vessel built to float comes down at sea (`SurfaceSea`, Earth's or a stated one: `StatedSeas`, Titan's maria), or a rover
drives off one or a rotorcraft flies over it (`Rover`, `Rotorcraft`), at a pin as well (`SurfaceTraverse`, made only when a vehicle is
chosen there). Nothing of it is created, and it computes nothing, in the orrery,
an Earth flight or the Observatory: `surfacecheck` holds `SurfaceStats` at zero through them and the object counts
flat after a visit, and `groundcheck` holds a landing's to its flight. It reads the world's gravity, air, water and temperature, and writes
nothing back: not to `Climate`, not to any body. Its scales come from the world, never from Earth's constants.
On Earth, Mars and the Moon the height at a pin and under its far grid is measured (`PlanetElevation`,
built by `tools/build_planet_relief.py`); the map's coast still decides land or sea.

## The Expedition

`sim/expedition/` is the explorer's own mode, in local metres in `pipe.model_root`; the orrery holds still
behind it and nothing of it exists until the title or the mode asks. Each place she walks in is a `Precinct`
(`Terrace`, `LaunchPark`, `PadDeck`, a `District` for each other area, the train's car, `Wayside` for open country): one list of blocks that both `Campus` draws and `Footing`
collides with, so never add a wall to one alone. `Crescent` is the island's map, and a place's metres go on it by
`Crescent.frame`; the docked car has the same metres (`DOCK`) in every place that holds it, so a ride moves the island
and never her. A model goes down only through `put()`, with the boxes that stop her. Off the paths she stands on what is
drawn (`Precinct.land_at`, `Campus.ground_at`, `Roads.over`): change drawn ground and these together. Materials are rows in `Finishes`, tiles and models come
from `model_sources/campus/` (its [AGENTS.md](model_sources/campus/AGENTS.md)), and `Finishes.files()` must reach every file,
since a worker thread may load none. What `Campus` makes on a worker thread shares its materials with the flights' craft: `finish()` comes
before anything else builds one. See [the campus](docs/expedition.md#what-is-built).

A board, clock or display there is a live `Sheet` that `Screens` draws from what is true now (`SHOWS`, `_tell_X` and
`_paint_X`): never print one. Weather and the hour are `Skies`, and only what the clock and a request say decides them. An
outdoor shader calls `soak()` and, if it can bend, `lean()`; a roof made only of a model goes in `Precinct.shelters`. A
town's streets, plots and trees come from `Towns` and a tram's place from `Trams` and the clock: ask them, never keep a second list. A
car is `Motorcar` (SI, no scene access), stopped by `Precinct.shove` and so by what stops her; a parked one is the town's until
`Motorpool.lend` takes it over (`Towns.missing`); keep a paved way at
least 6 m wide between a car park and the road. See [the weather](docs/expedition.md#the-hour-and-the-weather) and
[cars](docs/expedition.md#cars).

The people (`sim/expedition/people/`) follow from the day, the clock and the weather: `Rounds.at` must give the same for a second whether
or not the ones before it were asked for, so nothing of them is saved. What only she causes (a look, a step aside) stays in `Crowd` and fades.
Their seats, rails and ways are read off the place's own `props` and `solids`. See [the people](docs/expedition.md#the-people).

She is `sim/character/`, whose mesh
and folds are built by `tools/portrait/source/` and `tools/wardrobe/source/` (foundation before wardrobe: the
suits borrow its weights). An outfit, colour or shape is an id in `Appearance`, which a save stores: add ids,
never rename one. The pilot seats, sticks and pedals are `interior.seat` in `vehicles.gd`, read by Blender, the
procedural cabin and `Sitting` alike. See [stage 1](docs/expedition.md#stage-1-the-lead-and-the-walk).

On the Moon the flight owns the craft, its clock and its ground; `Moonwalk` has her body, the keys and the
camera; `Expedition` owns what is saved. Any other mode finds the expedition in `held`, taken by the capture a save
uses and put back by the same loading: a preview never reaches it. Her place there is in `Regolith`'s metres from
under the craft. See [stage 2](docs/expedition.md#who-owns-what).

## Cosmic events

`sim/events/` replays observed events on a UTC clock ([docs/events.md](docs/events.md)). The event is
physics on that clock and never waits for the player; what a run measures is computed from the
frames and traces it took, and the published value stands only in `results()` for comparison. A
published number carries its source in the event's physics page, and what is modelled or
illustrative says so on screen. `advance(t0, t1)` may span the whole campaign, so nothing there may
count frames. Random draws come from the run's seed. An instrument that belongs to an event is a row
in the Observatory's desk and works on any date; its light reaches other telescopes through `Transients`.

## Body visuals

A factory returns an object with `group: Node3D` and `update(dt, ctx)`, stored
on `b.viz`. The orchestrator owns `group.position` and `group.scale`, so a visual
puts its own offsets on inner nodes. Visual updates must not change physical
mass, position or velocity. `ctx` is a `VisualCtx`
([docs/godot.md](docs/godot.md#the-body-visual-contract)).

## Saved games

`sim/save_game.gd` decides what a save holds and puts it back. `sim/save_store.gd` holds
ten slots per kind (sandbox, spaceflight, planetary, expedition), and `sim/save_codec.gd` keeps
ints, non-finite floats and every double's bits through JSON. A save is validated whole
before the stage changes, and capture refuses a scene that would not load back. New
integrated state on a body, a climate or a vessel must be saved too, or a loaded game
diverges from the original: `gamesavecheck` plays a loaded sandbox on bit for bit.
Format and what is not kept: [docs/save-format.md](docs/save-format.md).

## Scenario files

Every orrery scenario that needs no code is a file in `scenarios/` (format:
[docs/scenario-format.md](docs/scenario-format.md)); `sim/presets.gd` keeps only
`solar` and `jovian_voyage`. A new scenario is a new file, not a builder. A file is
validated whole before the stage changes, and an unknown key is an error.
`tools/fixtures/scenario_states.json` pins each built-in's starting state bit for bit
(orbit-built bodies to 4 ulps, since libms round trig differently).

## The course

- `sim/lessons.gd` is data with no scene access. A step's `do` block is a
  declarative request that `sim/lessonui.gd` executes against the stage. An
  unavailable optional stage operation may be skipped at runtime; checks must
  reject unknown authored directives so spelling mistakes are visible.
- A `do` block is a patch, not a state: `apply_do` reloads only when the preset
  changes, then applies focus, then distances, then local time. The order is
  load-bearing.
- Prefer `focus` for body framing: it uses seven radii at either size convention.
  An explicit distance is appropriate for system-wide or pedagogical framing;
  check it under the size convention the step requests.
- Instruments in a lesson card (light curve, strain, HR diagram) measure the live
  bodies every frame, never a table.

## UI

- The HUD is native Controls styled by the Theme in `ui/theme.gd`; add a look
  as a kind in `KINDS`, not as per-node overrides. `ui/hud.gd` keeps the
  orchestrator's API (`set_text`, `set_active`, `set_shown`, `set_slider`,
  `mount`) and its static builders (`label`, `range_row`, `frame`, `stack`,
  `grid`, `hbox`) are what the Foundry, flight panel and course build with.
- The left column is a measured chain: each panel is placed from the previous
  one's measured bottom (`HudPanel.natural_height`). A collapsed panel leaves a
  tab, and nothing overlaps. Settings is an Esc overlay outside the chain, for
  settings that outlive a scenario.
- Wrapping text goes through `Hud.label(..., wrap)` (a `Prose`) and is set with
  `say()`, or it breaks a word early. Check HUD changes with
  `tools/hudcheck.tscn` (screenshots of named states, `htest=1` for the
  interaction walk).
- Key bindings: `ui/control_bindings.gd` owns the defaults, conflicts and
  `user://controls.json`. `main.gd` resolves keys before passing flight actions on.
- Integrator step size changes numerical accuracy. The HUD reports sub-steps,
  identifies approximate energy diagnostics, and distinguishes numerical stops
  from the `STEP_GUARD` work limit. Accepted time uses `state.advance_years`;
  assigning `sim_years` resets its compensated remainder.
  Drift rebases when the body count changes. FPS uses actual elapsed time,
  independently of simulation stepping.

## Camera and authored requests

`core/orrery_camera.gd` owns orbit/free motion; the stage keeps frame order and
flight/surface camera ownership. Authored camera/sky patches must pass their
shared validators before mutation. Explicit camera distances use the supported
1e-6–20000 scene-unit interval; derived focus framing has its own size rules.

## Developer scenarios

Settings › Controls › Developer mode adds the Dev page; `scenario=<vehicle>:<id>`
does the same from the command line (with `frames=… out=…`, frames count from the
hand-over). Scenarios are data in `sim/flight/scenarios.gd`: a base built directly,
then the real frame loop flown undrawn (`main.step_flight`, `Spaceflight.fast_forward`)
to a condition. Add a scenario there with its `expect` window, never a second way
in. A base built mid-flight states the flight it stands in for (`replay`) and is
compared with it; see [flight scenarios](docs/flight-scenarios.md). Check:
`tools/scenariocheck.tscn` (headless), `replay=1` after changing guidance or a base.

## Checks

Checks and the `tools/check.py` suite runner are listed in
[README.md](README.md#verifying). Run the ones that cover your change, by
default through the fast path: `python3 tools/check.py --changed` (its mapping
is `CHANGED_RULES`; update it when you add a check or subsystem), or `dev`
(under a minute) while iterating. `--changed` skips a check that already passed
on inputs the mapping calls unchanged and prints it as `CACHED`; that is a pass.
Use `--fresh` only when a result depends on something outside the tree. Replay whole missions (`flight`) only when the
change can alter flight physics, guidance, staging or dropped stages. For a
visual before/after, fast-forward to the moment (`ff=alt:…|t:…|event:…`) or
shoot a whole fxlab matrix in one process instead of flying in real time.

- Run Godot through the runner, not bare: `python3 tools/check.py --only NAME` for a
  check, `python3 tools/check.py --timeout S --run <Godot args>` for anything else (a
  screenshot, an `eval=`, a probe script). It stops a child that errors and then idles
  or sits silent and idle (`--stall`), stops its process tree on a timeout or when the
  runner is signalled, and prints the failing lines. Godot exits 0 after many
  `SCRIPT ERROR`s; trust the runner's verdict, not the exit code. Give `--budget` a
  value under your shell tool's own limit so the report still prints, and run longer
  suites in the background (`--status --json` shows every run in the clone).
- A check that judges state or numbers runs `--headless`; open a window only to
  judge pixels, read a GPU result or catch `SHADER ERROR`s, and say why in
  `check.py`. Headless has no RenderingDevice: guard GPU paths with
  `RDU.available()` and fail a check that needs the result, never pass it.
- `main.set_drawn(false)` skips presentation while physics steps. Anything
  physics reads (falls, separation hand-offs, the pad's rotation, star activity)
  must stay outside the skipped paths; `missioncheck-parity-shuttle_fates`
  rejects a difference. The check runner prints each check's wall/CPU time;
  pass `--compare` with an earlier report when a change could slow a check.
A check must reject defects and incomplete runs with a nonzero exit;
printing a comparison alone is insufficient. Intentional differences from the
frozen numeric reference must be explained, never hidden by wider tolerances.

- a rule in this file that a pattern can state: add it to `tools/rulecheck.py`
  (in `fast`), with a bad and a good sample
- a new physical term or constant: give its likeliest mistake a mutation in
  `tools/mutationcheck.py` (`CORE`; a `-twin` when both kernels carry it) and run
  `python3 tools/mutationcheck.py --only core`; `check.py mutation` runs every group
- presets, structure or contact radii: `tools/presetcheck.sh`
- ordinary forces, collisions or the native kernel: `tools/invariantcheck.gd`,
  `tools/nbodycheck.gd` and `tools/numericalcheck.gd`; the secular terms:
  `tools/secularcheck.gd`
- flight time/integration guards: `tools/flighttimecheck.gd` and the flight checks
- flight cloud coverage or climatology: `tools/cloudcheck.gd`
- re-entry plasma colour or `Ionisation`: `tools/plasmacheck.gd`
- lessons, presets or the stage: `tools/coursecheck.tscn`
- spawn/edit/preset input domain: `tools/structureinputcheck.tscn`
- saved games, their slots, the save card, the title menus or Planetary exploration's
  world map: `tools/gamesavecheck.tscn` (`-- settings=default`)
- the Expedition, its place, locker, seat or save: `tools/expeditioncheck.tscn` (`-- settings=default title=0`);
  the campus beyond the terrace, its map, train, Launch area and pads: `tools/campuscheck.tscn` (the same, with `part=ride`, `round`, `places`, `sky`, `drive`, `ground`, `town`, `near` (a town's near models alone) or `tram`); how the cars and the minibus drive: `tools/motorcheck.gd`; the people: `tools/peoplecheck.tscn` (`part=day`, `meet` or `wheel`), and `tools/people/studio.tscn` to look them over; a model one can see through from behind: `tools/seethrough.gd`; how it looks and what a frame of it costs: `tools/campusshots.tscn` (`shots=/abs/dir perf=1`, in a window);
  its lander on the Moon, her walk, what she sets down, and what survives a look elsewhere: `tools/mooncheck.tscn` (the same);
  the explorer's mesh, outfits, motion or head: `tools/portraitcheck.gd`, `tools/wardrobecheck.gd` and
  `tools/fieldcheck.gd`; her fit in the shuttle's seat: `tools/seatcheck.gd`, with and without `assets=0`
- how the flat maps follow a body, or the picker's clock (`ExploreMap`, `SpaceMap`):
  `tools/mapcheck.tscn`
- scenario files, their reader, uploads or the Custom group: `tools/scenariofilecheck.tscn`
  (`snapshot=1` after an intended change to a built-in's starting state)
- inspector, mass graph or delayed live edits: `tools/editorcheck.tscn`
- the composition editor, its pie and its preview: `tools/compositioncheck.tscn`
- the ground, sea and weather at a pin (a dry world's dust and its devils too), and that they run nowhere else:
  `tools/surfacecheck.tscn`, and with
  `pixels=1 [quality=low|high]` the frames
- the showcase, a pin, or the crust on either side of the GPU: `tools/pincheck.tscn`, and with `gpu=1` the
  shader's height against the CPU's
- what a landing stands on (`SurfaceGround`, contact, landing guidance, the drawn site in flight):
  `tools/groundcheck.tscn`, which also flies the Sky Crane (`SkyCraneRig`, its landing map, `CraneFlyaway`) and holds a landing's dust (`PlumeDust`);
  how the site's ground draws (`shaders/surface/ground.gdshader`, `SurfaceShadow`):
  `tools/groundlookcheck.tscn`; the rover (`sim/surface/rover*.gd`): `tools/rovercheck.gd`, and the drive off a landed
  LM in `groundcheck`
- vehicles at a pin (`SurfaceTraverse`: what each world offers, the keys, point and fly, the clock): `tools/traversecheck.tscn`,
  and `tools/traverseshots.tscn` for the frames
- a rotorcraft (`Rotorcraft`): `tools/rotorcheck.gd`, Ingenuity off Perseverance in `groundcheck`; Titan, Dragonfly
  and the Survey Shuttle there: `tools/titancheck.tscn`, which also brings TiME down on Ligeia Mare
- the FFT sea, the liquids, Titan's stated seas and what floats (`OceanField`, `StatedSeas`, `Floater`, `Capsule`,
  `TimeCapsule`): `tools/oceancheck.gd`; the GPU's
  half of the sea against the CPU's: `tools/oceanlookcheck.tscn`; a splashdown (`SurfaceSea`): `tools/seacheck.tscn`
- how a world's look follows its climate: `tools/lookcheck.tscn`, and with `pixels=1` the frames
- tidal disruption, natal kicks, the disc model, the climate or its draw: `tools/realismcheck.tscn`
- the per-frame neighbour searches (tidal primary, eclipses, planetshine): `tools/neighbourcheck.gd`
- the Observatory's sky, dates or sites: `tools/observatorycheck.gd`; a site's reconstructed ground, layout or
  moving parts (`SiteRelief`, `Facilities`, `SiteScene`): `tools/sitereliefcheck.gd`; how the mode meets the
  stage: `tools/observatorystagecheck.gd`; a telescope's frames: `tools/imagingcheck.gd`;
  how the sky looks: `tools/observatorylookcheck.tscn`
- solar eclipses: where the shadow falls, the light it leaves, the Moon's edge, the finder: `tools/eclipsecheck.gd`
- Cosmic events, their clock, deck or archive: `tools/eventscheck.gd`, and each event's own check
  for what it measures (`tools/sn1987acheck.gd`, `tools/vlbicheck.gd`, `tools/gwcheck.gd`,
  `tools/kilonovacheck.gd`, `tools/eclipse1919check.gd`, and `tools/sl9check.gd`, which also
  holds the space observatories' orbits, `SpaceVantage`, and Jupiter as a telescope sees it, `JupiterDisc`)
- the galactic scene (`sim/galaxy/`): `tools/galaxycheck.gd` for its physics,
  `tools/galaxylookcheck.tscn` for how it draws; encounters and the live tree
  (`native/` too): `tools/encountercheck.gd`, and `tools/encounterlivecheck.gd` against
  van der Marel et al.'s N-body run
- the HUD: `tools/hudcheck.tscn` (`htest=1`, and screenshots of the states it
  touches)
- what lights a vehicle (the Sun, the fill, a low Sun's colour): `tools/flightlightcheck.tscn`
- Voyager mission history, trajectory data or model framing: `tools/voyagercheck.tscn` (and `-- title=0 shots=/absolute/directory` for pixels)
- flight scenarios, guidance or the fast-forward: `tools/scenariocheck.tscn`
  (`-- replay=1` for the comparison with a played flight)
- vehicles: `tools/crafttest.tscn -- audit` and `-- clearance`, with and without
  `assets=0`; `-- parity` requires all thirteen authored models and checks both poses
- launch complexes: `tools/padcheck.gd` (and `-- padmodels=0`); must report zero
- anything that creates or frees nodes, visuals or caches: `eval=_soak_check`;
  the counts must stay flat after the first round
- lens ray geometry: `tools/lenscheck.tscn`, plus focused visible/X-ray views
- point-source brightness or bloom: `tools/glowcheck.tscn`
- parse errors: `Godot --headless --path . --import`, then `--quit`. Shader
  errors print as `SHADER ERROR` on first render.

Recheck long-run Trisolaris bounds after changing forces or integration with
`python3 tools/check.py stability`; use `stability-study` for timestep/orientation
coverage after changing its design. Passing establishes sampled survival over
the tested duration, not indefinite stability or exact long-run phase.
Short reference agreement does not establish a long-run bound. For screenshots,
use `frames=60 out=/abs/shot.png` (see README).

Performance measurements and missing-GPU-timer handling are in
[docs/performance.md](docs/performance.md). Keep generated evidence under an
absolute output directory or ignored `tools/evidence/`; see
[docs/evidence.md](docs/evidence.md). Clean/platform CI does not replace rendered
or authored-asset checks.
