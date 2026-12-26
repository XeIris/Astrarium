# Astrarium

The main version of Astrarium is a **Godot 4.7 / GDScript** relativistic orrery,
astronomy course, and spaceflight simulator. Open [project.godot](project.godot)
to run it. The original HTML/Three.js version is archived as a runnable project
in [web/](web/). Its [README](web/README.md) describes the physics and scenarios;
the shared engineering guidance is in [AGENTS.md](AGENTS.md), Godot-specific
decisions are in [docs/godot.md](docs/godot.md), and the initial migration's historical
verification record is in [PORT_REPORT.md](PORT_REPORT.md).

## Running it

You need Godot **4.7.x** (standard build — not the .NET one, and not a
double-precision build).

1. *(optional, once)* Build the authored vehicle, launchpad, launch-site facility and
   observatory meshes. They are build artifacts of `model_sources/blender/*.py`
   and are gitignored; without them the vehicles, launchpads, site buildings and
   observatories use their procedural fallbacks.
   ```sh
   model_sources/blender/build.sh       # needs Blender 4.1+; craft, pads, facilities, observatories
   tools/sync_assets.sh /abs/source     # optional: import existing GLBs from elsewhere
   ```
2. Open `project.godot` in the Godot editor and press **Play** (F5).
   The first open imports everything, which takes a minute.

The app opens on a title screen over a reel of live scenes rendered by the game
itself: an explorer on a coastal spaceport's terrace at dawn, the Hail Mary passing a lensed black hole, a Saturn V clearing its tower,
and Jupiter seen past Io at true scale, both drawn from Cassini and Galileo
maps ([sim/titlereel.gd](sim/titlereel.gd), [map sources](assets/planet-maps/README.md)).
**Sandbox**, **Explore**, **Expedition**, **Observatory** and **Learn** stand on a ring, and the one in the middle is
selected. Turn it with the arrow keys, the wheel or a drag, and press **Enter** or click to choose. The cog is **Settings**.
**Sandbox** offers **New game** or **Load game**. **Explore** holds the two ways to
explore, **Spaceflight** and **Planetary exploration**, each with its own **New game**
and **Load game**, and **Cosmic events**. Esc goes back a menu.

**Expedition** puts you on foot at the spaceport. Walk with **W A S D**, run with
**Shift**, crouch with **C**, jump with **Space**, drag to look round, and press **E** at whatever the
prompt names. The locker in the planning room holds a flight suit, a base uniform and
a pressure suit with its helmet, and colours for hair, eyes and trim. The planning
table shows where the planets are. A Survey Shuttle stands on the apron: board it, and
**V** changes between her eyes and the cabin. It does not fly from here yet. **Resume**
on the title goes back to the latest save.

Behind the planning room a maglev runs round the island: Academic, Launch, Manufacturing, Trade & Recreation
and Research, whose cable car climbs to the observatory. In a waiting train **V** picks the stop, **E** leaves and **T**
goes straight there. **E** at a car's door, or a minibus's, gets in: **W A S D** drive, **C** or **Space** is the handbrake, **V**
changes the view and **T** puts it back on the road, though it goes over grass as well. A map in the corner follows
her, and **M** opens it to the whole island. **N** chooses the hour and the weather, from a clear dawn to
snow; left alone, both change by the clock.

At the planning table, **V** begins at a Lunar Module already down on the Moon. **E** steps out in the
pressure suit. Take a light sensor from the pallet by the ladder, carry it 6 m clear, set it down,
and it writes down the sunlight every half hour. Aboard, **T** lets time pass. **O** looks at
another world and comes back to the same lander, as does any other mode until you quit to the
title. [What it is becoming](docs/expedition.md).

**Cosmic events** is six things that happened, to be observed when they happened:
the eclipse of 1919 that weighed light, Supernova 1987A, Shoemaker–Levy 9 falling on Jupiter, the black-hole merger GW150914,
the Event Horizon Telescope's week on M87, and the neutron-star merger GW170817. Each
runs on its own UTC clock from the published record, and it happens whether or not you
are looking. **Station** is where the instrument stands, **Source** is the event close
up, and **Instrument** is the console you take the data with. What you measure from your
own data is then set beside the published value. **Follow** slows the clock where the
event is quick and hurries it where nothing happens; the timeline jumps ahead, never
back. The instruments also work in the Observatory, on any date and target.
[How it works](docs/events.md).

**Planetary exploration** opens on a map of the Solar System seen from above the
ecliptic, with the worlds that have ground listed down the left. The map keeps its
own slow clock: the quickest of those orbits (the Moon's) takes about a minute.
Scroll to zoom, drag to pan and click to centre a body. Right-click a world and
choose **Explore**. The world fills the frame and a pin drops on it. **Stand here**
goes down to the pin; **Back to the map** returns to the map.

On the ground, **Vehicles** lists the LRV, Perseverance, Ingenuity, Dragonfly and a
camera quadcopter, each with what it can do here, or why it cannot: springs sized
for a lighter world, no ground under a pin at sea, no air, or rotors that cannot
lift it, could not let it down, or have motors that cannot hover it in this air.
On Earth's land the quadcopter flies. Choose one, or press **U** for a rover or
**I** for a rotorcraft, and it is put down at the pin with its controls labelled
along the bottom. A rover drives with **W**/**S** and steers with **A**/**D**; drag
to look round it and scroll to zoom. A rotorcraft flies where the mouse points it:
**W** flies along the aim, climbing or descending as it points, **A**/**D** slide
sideways, **E**/**Q** climb and descend, and **Tab** gives the cursor back for the
panel. **C** cycles the cameras (chase, orbit, the driver's seat or Mastcam; point
and fly, chase by the keys alone, orbit), **,** and **.** set time ×1, ×2 or ×4,
and **U** or **I** leaves the controls with the vehicle parked where it stands.
**Settings › Controls › Mouse** inverts the mouse's Y axis for flying.
[How it works](docs/traverse.md).

**Saved games.** Sandbox, Expedition, Spaceflight and Planetary exploration each have
ten save slots of their own. **Settings › Saves › Save game…** saves the scene into a slot.
It keeps every body where it is and how it moves, the clock, the camera, and the
vehicle in flight, the world being explored with its pin, or the explorer's place and look. **Load game** on the
title, or the per-kind buttons in Settings › Saves, list the saves by date or by
name with a one-line description. You can rename or delete any of them. Overwriting,
renaming, deleting and loading over a scene in play each ask first. A damaged or
incompatible file is listed with the reason and can only be deleted. Quitting to the
title, or quitting the app, while a game is in play asks whether to save it first.
[The save format](docs/save-format.md) covers what is and is not kept.

**Observatory** opens on a film of each facility from the air: the Lovell Telescope
at Jodrell Bank, Keck on Mauna Kea and the VLT on Cerro Paranal, modelled from their
published dimensions on real terrain. The arrows or ←/→ change facility. **Observe the
sky** stands you there, or at any latitude, longitude and height, on a UTC date (UT
before 1972) with a time-of-day scrubber, a day-of-year (season) scrubber and **Now**. The Solar
System is put where JPL's mean elements place it on that date, Earth turns with
IAU 2006 precession, IAU 2000B nutation and measured ΔT, and the catalogue stars
move with their proper motions. Constellation figures, names and IAU boundaries
are an overlay. The years 1926–2126 are supported; a badge says when ΔT is a
forecast and, outside that range, that the sky is a heavy approximation and why
([observatory.md](docs/physics/observatory.md)), and simulated telescopes that take frames
of the sky at a real instrument's plate scale ([instruments.md](docs/physics/instruments.md)).

**Explore › Spaceflight › New game** opens on the hangar. The craft stands on the studio turntable,
the line-up runs down the left, and a card gives the craft's numbers and the
missions it can fly: free flight, Earth orbit, lunar orbit, a lunar landing,
Mars or Venus orbit. Each is priced in Δv against what the craft carries, and a
mission it cannot fly says why. **Start mission** puts the craft on the pad. The
autopilot then flies every leg (launch, transfer, course corrections, capture,
landing) and chooses the time warp, so the whole mission can be watched. Change
the warp yourself and auto warp stops until you turn it back on.

Choose **Voyager 1** or **Voyager 2** and **Start mission** for the historical replay.
Scrub from launch through 19 November 2026 or choose a landmark to follow a
planetary assist or moon flyby. Switch probes to compare them at the same UTC
instant. **Spacecraft** opens the deployed model beside NASA’s reference images.
Both missions work offline. [Trajectory and model sources](docs/voyager.md)

The EVA Pod, Survey Shuttle and Cargo Lander also offer docking missions in
the hangar. **Start mission** places the visitor on station. Click **Clear
approach** or press **K** to close. The same control brakes to a hold or
resumes the approach. **Back away** (**X** by default) returns to the starting
range and holds there. **Space** pauses both craft. Drag or scroll to inspect
the berth, or press **C** to change cameras. The port scope shows lateral
offset, with the outer ring at 50 cm. Capture readings stay on the console.

Flying shows a console along the bottom: the attitude ball between its
throttle and climb tapes, altitude, speed, the orbit, Δv, the live stage's
propellant, time warp, and the mission's legs as a route. **Systems** opens the
full telemetry, stages, autopilot programs and flight log. **M** opens the
space map, a flat view of the system from above the ecliptic. The 3D frame
stops rendering behind it. Scroll to zoom and drag to pan. Click a world to
follow it; right-click it to orbit or land there. The route card gives the
transfer's type, Δv, propellant, the wait for the window and the time en route.
**Fly mission** hands it to the autopilot. **Skip to arrival** charges the
propellant and the time and puts the craft in the parking orbit, without flying
the trajectory. See [missions](docs/physics/missions.md).

Press **Esc** during play for Settings;
its **Controls** tab lists the bindings and has **Quit to start** and **Quit app**.
Select a key in that tab to remap it. Keyboard bindings are saved between runs;
**Reset all bindings** restores the defaults.
The **Render** tab switches the spacetime mesh between a connected grid and
deforming dots. The **Mesh** button in Controls still shows or hides it.
It also offers Low, Medium, High and Ultra rendering presets. Tick **Advanced rendering
controls** to adjust resolution, black-hole lens detail, exposure and post-processing
individually. **Lighting detail** affects the local flight scene and craft studio:
Medium adds shadows and ambient occlusion; High also adds screen-space
indirect light and reflections in the craft studio. The flight view uses a
transparent render pass, where Godot does not support screen-space reflections.
These effects are not hardware ray tracing.

**Developer mode** (Settings › Controls, off by default and remembered between
runs) adds a **Dev** page for testing the flight without replaying a mission. Pick a
vehicle and a sequence (the pad in the count, max-Q, staging, MECO, orbit, the
Shuttle's deorbit, entry, peak heating, roll reversal, TAEM, approach, flare and
rollout, Starship's hot staging, belly-flop, flip and landing burn, Super Heavy's
return and tower catch, a Falcon 9 booster landing, the LM's descent, the sky
crane) and it jumps there: the state is built directly where it can be and flown on
by the real physics, undrawn, to that moment, usually within a few seconds. The page
also has pause, single-frame step, time warp past the normal interlocks, teleport to
an altitude and speed, the autopilot programs, forced staging, restart, the quality
tiers, and the labs (effects lab, model viewer, title shots). See
[flight scenarios](docs/flight-scenarios.md).
High rendering quality adds seven photo-style material textures to spacecraft
and launchpads, with subtle roughness and normal detail, a semi-gloss clearcoat
on painted skins and faint run-off weathering, and draws launch smoke as
raymarched volumes lit by the sun, sky and fire ([plumes](docs/physics/plumes.md)).
Ultra adds the display's full pixel density, finer cloud, plume and smoke
marches, soft (PCSS) sun shadows and full-quality ambient occlusion. It is a
heavy tier: about 20 fps for the launch scene on an M5 at 2× pixel density. The same set works on
authored Blender models and procedural vehicle fallbacks; see
[the material guide](assets/materials/README.md). Lower presets keep the lighter
flat-colour materials.
In Earth's flight view, High also uses sky radiance for material reflections,
a raymarched volumetric cumulus layer (1.5–4.6 km, visible from below,
inside and above, casting shadows on the ground and dimming the vehicle's
sunlight when it is under or in a cloud) and subtle near-field atmospheric
scattering. Medium marches the same clouds more coarsely; Low skips them.
The sun is drawn at its true angular size at every altitude, reddened by the
air mass along its line and occluded by the vehicle, the ground, the planet
and clouds, with the camera's glare: a 14-ray starburst from a 7-blade iris,
fine scatter rays, and coloured aperture ghosts strung across the frame
(`shaders/flight/lens_flare.gdshader`). The sky is integrated through a
spherical atmosphere, so climbing out of it the horizon becomes a thin blue
limb, and the ground is hazed along the true slant path; from altitude the
10 km/px Earth map gets noise-warped coastlines, kilometre-scale land
texture and a sun glint on the sea. The star field is dimmed by the camera's
daylight exposure (stars vanish beside a sunlit vehicle and return in the
planet's shadow or far from the Sun). Daylight exposure is calibrated in the
flight view, and the Advanced exposure slider gives manual control.
In air a kerosene flame burns out within about a vehicle length and leaves a
grey smoke trail standing in the sky; the pad cloud is thrown out of both ends
of the flame trench. Above the dense air a plume swells to the radius where its
pressure meets the ambient plus the freestream's dynamic pressure, so a Saturn
V's first stage trails a billowing fire tens of metres across by staging. On the
pad, cryogenic tanks carry rime and vent cold vapour until liftoff, and the
ground round a coastal pad is lawn, scrub, sand and marsh
([plumes and smoke](docs/physics/plumes.md)).
Engine exhaust is a raymarched volume per engine: shock diamonds and Mach
disks from the real exit-to-ambient pressure ratio, afterburning, soot, and a
look per propellant and engine (see `sim/flight/plume.gd`); large clusters
draw one merged far field.
The four Blender pad builds add railings, catwalks, structural framing and
service hardware to Saturn V, Shuttle, Falcon 9 and Starship launch sites. The
surrounding hardstand now has joints, marked access roads, utility cabinets,
storage tanks, pump buildings, lighting and instanced coastal vegetation.

Or from a terminal, without the editor UI:
```sh
/Applications/Godot.app/Contents/MacOS/Godot --path .
```
Command-line options go after `--` and stand in for the web build's URL hash
and its `SIM` console handle:

| option | effect |
|---|---|
| `preset=vega` | start in a scenario (the web build's `#vega`) |
| `mode=sandbox\|learn\|flight\|observatory\|events\|explore\|expedition` | skip the start screen and load that mode (`explore` is Planetary exploration's world map) |
| `mode=showcase`, `body=Earth`, `pin=3`, `stand=1` | a world in full focus, starting at that pin of its sequence (`seed=` moves the sequence), and optionally standing there |
| `vehicle=lrv\|perseverance\|ingenuity\|dragonfly\|quadcopter` | with `stand=1`: take that vehicle at the pin once the ground is ready (an error is printed if this pin does not offer it) |
| `site=jodrell\|maunakea\|paranal\|hubble`…, `date=2026-12-21T00:00`, `look=180,30`, `rate=pause\|1x\|60x\|3600x`, `view=lines,names,bounds\|none`, `point=Jupiter`, `picker=1 orbit=0.3` | with `mode=observatory`: the site, the UTC date and time, the compass azimuth and altitude to face (degrees), the clock rate, the overlays shown, the body to follow at its true size, and opening on the picker at a point in its film |
| `eclipse=principe\|dallas\|luxor`…, `latlon=36.87,-87.49,170`, `solarfilter=1` | with `mode=observatory`: a solar eclipse from the finder's list, 100 s before totality (`EclipseGuide.PLACES`); any place on Earth by latitude, longitude and height (m) in place of `site=`; and the solar filter |
| `inst=fors2\|deimos\|omegacam\|lovell_l\|alma\|iram30\|eht\|wfpc2_pc`…, `filter=F336W`, `target=Saturn`, `exposure=30`, `seeing=0.7`, `field=pixels\|wide\|full`, `nd=0\|5\|10`, `expose=1` | with `mode=observatory`: the instrument desk. `target` is a body, a bright star, a radio source or coordinates; `expose=1` takes a frame |
| `event=sn1987a\|sl9\|gw150914\|m87\|gw170817\|eclipse1919`, `view=site\|source\|data`, `station=<key>`, `t=-3`, `rate=0`, `seed=7`, `do=<action>:<arg>;…` | with `mode=events`: the event, what fills the frame, the station, the clock in seconds from the event's zero, its rate, the seed of the run's noise and weather, and the run's own actions (`EventRun.act`) |
| `title=terrace\|hole\|launch\|jupiter` | hold the title on one reel shot (for screenshots); `title=0` shows it over the bare sky |
| `craft=saturnv\|falcon9\|shuttle\|starship` | select a launcher when starting flight mode |
| `scenario=shuttle:peak_heating` | jump straight into a flight scenario (`vehicle:id`, listed in [sim/flight/scenarios.gd](sim/flight/scenarios.gd)); with `frames=… out=…` the frames count from the hand-over, and an unknown or failed scenario exits 1 |
| `padaz=180 padel=-0.2` | rotate and lower the flight pad camera for a screenshot |
| `padmodels=0` | check the procedural launchpad fallback |
| `winds=1` | turn on Earth's climatological winds (Settings › Sim) for a run or a check |
| `sunview=1` | aim the final flight screenshot directly at the sun |
| `seed=7` | make the scenario's random choices reproducible |
| `quality=low\|medium\|high`, `lighting=low\|medium\|high` | rendering and local lighting presets |
| `metalfx=off\|quality\|balanced\|performance` | override the saved MetalFX setting for one run on supported Metal devices |
| `flightclouds=full\|fast` | override Settings › Rendering › Local clouds for one run on Forward+. Performance halves cloud sampling on each axis in flight and on foot. |
| `settings=default` | ignore the Settings and key bindings saved in `user://` and save none there (checks use it); `metalfx=` and `flightclouds=` still apply |
| `band=5` | imaging band 0–6 |
| `mode=sandbox preset=gal_m51 galframe=whole` | the Whirlpool with [volumetric gas, dust and fitted 3D stellar associations](docs/physics/galaxies.md#visible-light-photography). Toggle **Photo** in the Galaxy panel or start with `galhide=photo` to compare with the population model. |
| `mode=sandbox preset=gal_milkyway gallandmark=m31` | fly to Andromeda. Other galaxy destinations include `m33`, `lmc` and `smc`. |
| `focus=Earth`, `truescale=1`, `cammode=surface`, `localtime=noon` | camera and view |
| `frames=60 dt=0.0166 out=/abs/shot.png [hud=0] [shot3d=1]` | run N fixed steps, save a screenshot, quit |
| `program=ascent` | with `mode=flight`, start an autopilot program on the vehicle before the shot |
| `ff=alt:12000\|t:124\|event:staging` | before the `frames` steps, step undrawn until the vehicle crosses an altitude (m), until seconds after liftoff (stage seconds outside flight) or until a vehicle event containing the text (`staging` matches separations); `frames` then counts only the drawn frames that settle the picture |
| `eval=_preset_check` | run a development check (below); tools are excluded from exports |

### Scenario files

Most scenarios are files in [scenarios/](scenarios/): bodies, orbits, the sky, rings
and the clock, written by hand in JSON with comments. A new file there is a new
built-in scenario. **Upload scenario file…**, below the scenario list, loads your
own and keeps a copy under Custom scenarios. A file with an error is refused with
the line and the reason. One that may run slowly (over 256 bodies, or a predicted
frame under 10 FPS) asks first. The format, its units and its limits are in
[docs/scenario-format.md](docs/scenario-format.md).

## Building the macOS app

The macOS export preset in `export_presets.cfg` is universal arm64 + x86_64,
ad-hoc signed, with a minimum macOS version of 11. Linux and Windows presets
target x86_64; build their native kernel on the target OS with `sh native/build.sh`. Install the export templates once — *Editor → Manage Export
Templates → Download and Install* — then:

```sh
/Applications/Godot.app/Contents/MacOS/Godot --headless --export-release "macOS" build/Astrarium.app
open build/Astrarium.app
```

The app is signed ad hoc, which runs on the Mac that built it. On another Mac,
Gatekeeper will refuse it the first time: right-click → *Open*, or sign it with
a Developer ID (set `codesign/identity` and `notarization/*` in the preset, or
use *Project → Export…* in the editor). Build the authored meshes **before**
exporting, or the app uses procedural fallbacks.

## The native physics kernel

`native/` holds one small GDExtension, written in plain C against Godot's own
`gdextension_interface.h`. It runs the N-body sub-step loop, galaxy tracers and
encounters, the equilibrium sampler's distribution and speed tables, and the
flight autopilot's zonal coast predictions.
Each path has a GDScript fallback. GDScript runs the N-body loop
~50–125× slower than the browser's JIT does, and the `solar` scenario needed
38 ms of physics per frame; the kernel did it in 0.1 ms in that local benchmark.
`tools/nbodycheck.gd` checks both implementations with strict numerical
tolerances; timings depend on the scenario and hardware. The universal `.dylib` is **committed
prebuilt**, so nothing needs compiling to run or export. If it is missing, the
same GDScript loop runs instead — identical results, just slower.
`native/astrarium_native.c` registers the extension. The numerical kernels live
in separate C files by subsystem. Rebuild after editing a native source:
```sh
native/build.sh                    # needs only Xcode's command line tools
```

## Verifying

Run the checks relevant to the change; defects and incomplete runs must return a
nonzero exit. Independent physics invariants supplement comparisons with the
frozen numeric reference. The [codebase review and remediation log](docs/codebase-review-2026-10-02.md)
records known issues, ownership and acceptance evidence.

`python3 tools/check.py` runs the fast headless suite. Checks that judge state
or numbers run `--headless`; only those that judge a rendered frame, read a GPU
result or must see a `SHADER ERROR` (printed on first render) open a window,
because headless Godot has no RenderingDevice. Under `--headless` the compute
passes (`render/rd_util.gd`) allocate and dispatch nothing; a check that needs
their output tests `RDU.available()` and fails. Godot activates itself
as each window opens. On macOS, `--background` returns focus to the app you
last used within about 50 ms of each activation. macOS stops drawing a fully
covered window and a check awaiting a frame then stalls, so `rendered` and
`lifecycle` windows float above other apps: keep typing, but expect them on
screen, and don't minimize them or leave their Space. The fullscreen M5 gates
reject `--background`. Select additional suites,
for example `python3 tools/check.py fast native assets rendered lifecycle export`.
The runner retains child logs and a JSON report, rejects errors, timeouts and
missing completion markers, and starts nothing new after the first failure
(`--keep-going` runs the rest and still exits 1).
Use `--godot` to select an engine and `--log-dir` to retain results at a chosen location.
Every check reports its wall and CPU seconds; the run ends with a table, slowest
first, and `--compare /abs/old/report.json` flags any check over 1.25× and 5 s
slower than in that report. `--list` prints the plan without running it.
`--jobs N` runs up to N independent checks at once (default: the performance-core
count; `--jobs 1` runs them one after another). Each keeps its own log and timeout.
Checks that usually take under ten seconds start first, so a broken precondition
(a worktree without its authored models) fails in the first moments; then the
longest. Results print and enter the report in suite order, the import first.
The windowed checks in `rendered` take turns, one window at a time (they make
each other's Metal fences time out), while headless checks run beside them; the
window is one process more than `--jobs`, since it mostly waits on the GPU.
`encounterlivecheck` would take every core; beside other checks it is told to use
the ones `--jobs` leaves (`threads=`), which does not change its forces.
Nothing runs beside the `fast` import or any check in `perf`, `m5-*`, `stability*`,
`export` and `clean`; the `lifecycle` checks (one process per soak feature, plus
the leak and shutdown checks) run beside each other only. Other checks' logged
timings are taken under concurrent load. Separate `check.py` runs do not
coordinate, so run windowed suites from one at a time.

While checks run, a terminal shows a live block: checks done of total, what is
running against its usual time and timeout, and an estimate of the time left
(learned from earlier passing runs). Piped output, such as an agent's, gets a
`PROGRESS` block every 30 s instead. A `WARN` line names a check nearing its
timeout, running well past its usual time, or silent for two minutes past it.
`python3 tools/check.py --watch` shows every run in progress in any worktree of
this clone, including one an agent started, with each running check's last log
line; `--status` prints it once (`--json` for a script). `--monitor`, or
double-clicking `tools/monitor.command`, opens that view in a Terminal window of its
own; it reads a few small status files once a second.

The runner stops a check that can no longer pass instead of waiting out its timeout:
one still running 10 s after its output stops following an engine error (a GDScript
error ends the function holding `quit()`, and Godot then idles), or one with no
output, no new processes and under 3% of a core for 90 s (`--stall`). Each check's time
limit is set for a desktop; `--slack 3`, which `clean` uses for CI's slower machines,
multiplies them all. A timeout or
a stop ends the child's whole process tree (SIGTERM, then SIGKILL after 5 s, so a
child that tidies up on a signal can), and SIGTERM or SIGHUP to the runner (an
agent's tool timeout, a closed terminal) stops its children and still writes the
report; after a SIGKILL the next `check.py` invocation stops what was left. A failure
prints its error lines and the end of its log. `--only NAME,GLOB` runs named checks
from any suite; `--run GODOT_ARGS...` (last on the line) runs any one Godot command
the same way and prints its output, failing on an engine error even when Godot exits
0; `--budget SECONDS` bounds the whole run and exits 3 when it ran out before a
failure. `--list` prints each check's timeout and usual time. See `--help` for the
exit statuses.
### The fast path

For the inner loop, run what the change touches, headless, and replay whole
missions only when the change can alter flight:

- `python3 tools/check.py dev` (under a minute): the import, the fast numeric
  checks, the `skip_moon` mission and a short undrawn/drawn parity flight.
- `python3 tools/check.py --changed` runs only the checks covering files changed
  since `HEAD` (`--changed main` since the branch left `main`), from the mapping
  `CHANGED_RULES` in `tools/check.py`. Documentation selects nothing; a path no
  rule covers selects `dev`. Add suites to narrow it (`--changed flight`). A run
  that selects nothing exits 1, since nothing was verified.
- On POSIX systems, `--changed` can reuse a check that already passed on the same
  inputs. The runner records passes when the worktree (including uncommitted files),
  engine and generated assets stay stable during the run. Passes also depend on the
  check's command and whether the macOS system-CA diagnostic is allowed. A selected
  check is skipped, with a `CACHED` line naming that tree, when nothing
  `CHANGED_RULES` maps to it differs from a tree it passed on: after a fix only
  the checks the fix touches run again, and a merge whose result is the tree
  already checked reruns nothing. The records are shared by every worktree of the
  clone. `--fresh` runs every selected check; naming suites without `--changed`
  always runs them.
- Missions are judged on their flown state, so they run headless and undrawn:
  `main.set_drawn(false, false)` steps physics, structural events and what physics
  reads, and skips body visuals, markers, trails, the HUD, plumes, smoke and the
  cameras. `missioncheck-parity-shuttle_fates` flies the same frames both ways and
  fails unless the final states are bit-identical (`inject_coupling=1` must fail).
- For a visual before/after, fast-forward instead of flying in real time:
  `Godot --path . -- mode=flight craft=falcon9 program=ascent ff=alt:12000 frames=20 hud=0 out=/abs/f9_12km.png`,
  or one process for a whole matrix with
  `res://tools/fxlab.tscn -- crafts=falcon9,shuttle alts=12000,30000 qualities=low,high views=20:0,90:10 out=/abs/dir`.
  The fast-forward keeps the smoke trail, plumes and pad simulating undrawn, so
  the settle frames only present them.

`assets` requires all thirteen generated craft models; `rendered`, `lifecycle` and
`perf` need a working graphical renderer. `flight` runs the four full launches (one process each), the descent gates (LM, sky crane, Falcon 9 boosters at three propellant loads, a Super Heavy tower catch at 1× and 2×, and a deorbit), the missions, one process per descent and per mission, and every developer
scenario (`scenariocheck`); `scenario-replay` compares each scenario with the same
flight played at 60 fps (about half an hour). `native` includes the numerical boundary checks.
`encounters` runs the Milky Way–M31 encounter live for 10 Gyr (`encounterlivecheck`, ~6 min
on an M5): `--changed` selects it for galaxy changes, but it stays out of `fast` and so out of CI.
`stability` runs the strict 60,000-year Trisolaris check. `stability-study` adds
three timestep refinements and five orientation probes. Both remain explicit
suites because of their runtime; the redesigned scenario passes the tested bounds
(see [scenario limits and results](docs/scenarios.md#trisolaris-hierarchical-initial-conditions)).
`compatibility` keeps the known strict frozen-reference differences failing.
`mutation` plants plausible mistakes one at a time (`tools/mutationcheck.py`): a
constant off, a sign or a power wrong, or the same mistake in both kernels, where
parity cannot see it. It fails unless the checks named for each one reject it.
`core` covers the orrery's physics in minutes; `galaxy` takes about an hour and a
half. It rewrites files in place, so it runs alone, the worktree must be left alone
meanwhile, and a run that includes it records no passes for `--changed`. Stopped by
the runner (a timeout, a stall, `--budget`), it puts the files back on the SIGTERM
that comes first.
Body motion uses conservative Newtonian pair gravity; relativistic visuals and
the illustrative tight-pair drag have separate limits described in
[the compact-dynamics model](docs/physics/compact-dynamics.md).

`python3 tools/check.py perf --repeat 3` records rendered scenario/editor/LOD
measurements (including authored launchpad/ascent), fixed-step CPU flight timings
and HUD shown/hidden timings. It also runs a frozen studio LOD comparison with
two ABBA cycles at each distance and distinct model-viewport timestamp batches.
See [the measurement contract and local results](docs/performance.md). Missing
GPU timestamps are reported as unavailable; these measurements are not portable
performance budgets.

`python3 tools/check.py m5-medium` applies the same frame budget to the full
native Medium preset (MSAA, lens detail 0.5). Both M5 gates need the fullscreen
Space visible on the built-in display; while it is hidden, macOS withholds
drawables and the watchdog fails the run.
`python3 tools/check.py m5-budget` runs the selected M5 Metal gate: native
3024×1964 scene targets, Low-based settings, MSAA disabled, lens detail 0.35,
native pixel scaling,
elapsed simulation steps, at least 30 mean FPS and p95 frame intervals within
33.33 ms. The HUD client/frame dimensions are recorded separately. See the performance
notes for the custom configuration and measured results.

Authored builds run a Blender primitive-winding check before publishing models,
then refresh Godot imports when the engine is available. This prevents checks
from measuring an older imported mesh after the source GLB changes.

`python3 tools/check.py clean` requires a committed clean working tree, clones it
without local import caches/generated models, builds the native kernel, checks
procedural assets and validates an export pack plus isolated resource/native
startup. To also render the exported application, run
`python3 tools/cleancheck.py --godot /absolute/Godot --log-dir /absolute/evidence --rendered-boot`.
The pack distribution contains **both `game.zip` and its `native/bin/` sidecar**;
`--export-pack` alone does not ship the OS library. Normal full application
exports include it through the extension descriptor.

[Portable CI](.github/workflows/verify.yml) pins Godot 4.7.2 and runs the clean
procedural gate on macOS, Linux and Windows. It does not establish authored
Blender fidelity, graphical performance or device budgets. A Linux x86_64
Ubuntu clean-clone/native/export run passed locally under Docker emulation on
macOS; this establishes the functional platform contract, not Linux GPU costs.
An [actual three-platform CI run](https://github.com/XeIris/Astrarium/actions/runs/37246714048)
passed all 16 clean children per platform at `7773b7f`, including 190 numerical
checks, native invariants/parity, 64 save checks and isolated exported startup. Engine downloads now require
the pinned official SHA256 before extraction. Later revisions require their own
remote run; headless CI supplies no rendered frame budget.
[Evidence retention](docs/evidence.md) keeps new generated captures out of the
frozen migration reference archive.

The `eval=` development methods live in `tools/runtime_checks.gd` and load only
when requested. Unknown methods and development checks requested from an export
fail explicitly. Multiple requested methods run in order.

| check | what it does |
|---|---|
| `tools/rulecheck.py` | the AGENTS.md physics rules a pattern can state, in about a second: one G, one GM☉, structural thresholds only in `structure.gd`, `rs` from mass, no render scale in the physics, double state, SI flight, read-only visuals and surface, data-only lessons, and the constants both N-body kernels define (`--list`); each rule's samples are tested first |
| `tools/worktrees.py` | lists this clone's worktrees (branch, last commit, changes, authored models, last check run) and readies one to play or edit without the editor's project list: clones the main checkout's gitignored models in (copy-on-write on APFS) and imports headless, about 6 s for a fresh worktree; `play NAME [game args]`, `edit NAME`, or double-click `tools/worktrees.command` |
| `tools/presetcheck.sh` | loads all 35 scenarios, runs a second of each, reports script/shader errors and lost bodies |
| `tools/coursecheck.tscn` | renders all 36 lessons / 111 steps; rejects engine errors, missing subjects and unknown directives; `selftest=1` must exit 1 with three errors and one warning |
| `tools/physcheck.sh` | compatibility report against frozen JavaScript; numeric differences are printed, not rejected; child/engine failures and missing output fail |
| `tools/flightcheck.gd` + `flightref.mjs` | the eleven flight scenarios vs the JavaScript; rejects a descent that does not land inside its gear rating, a Super Heavy return that is not caught by the tower, and a deorbit that does not burn once and hand back. These three intentionally diverge from the frozen build, which fails them. So does `starship`: V3 Raptor 3s and propellant, where the frozen build flies V1; and `shuttle`, whose solids light at T−0 and whose first stage lofts to JSC-10559's staging state |
| `tools/flighttimecheck.gd` | forced vessel/frame guard exhaustion, elapsed clocks, site rotation, visual time, warnings and normal/rails branches |
| `tools/flightphysicscheck.gd` | launch-azimuth windows (Cape, Vandenberg, Baikonur), Lagrange points and halo periods, J2–J4 and the tesseral field (Earth's C22, GRAIL to degree 16) against −∇Φ, normalized Legendre values, the field turning with the body, ISS nodal regression under RK4 and rails, the F10.7 thermosphere against US76 and orbital decay against density, radio blackout from the equilibrium shock layer, the physical skies' colours (Earth, Mars's blue sunset, Titan) and the storm index, a coast's flown extremes under J2, RK4 stages against a moving Moon, radiative heating, winds (air against ground velocity), Cd tables, the sky's multiple-scattering table, porkchop against Hohmann |
| `tools/build_sky_ms.py` | regenerates `sim/flight/sky_ms.gd`: Earth's, Mars's and Titan's scattering coefficients and multiple-scattering tables and the sky gain (Hillaire 2020), and reports their colours |
| `tools/skyshots.tscn` | the flight sky from a pad on any body with the sun at a chosen elevation (`shots=body:lat:sunel:look`, `kp=` for a storm), through the real renderer |
| `tools/build_lunar_gravity.py` | writes `sim/flight/lunar_gravity.gd`, the Moon's field to degree 16 from GRAIL's GL0420A (`jggrx_0420a_sha.tab`, PDS Geosciences; the first 64 KB suffice) |
| `tools/build_starcat.py` | builds `assets/sky/bsc5.bin` (the Yale Bright Star Catalogue, V < 6.5) for the `solar` sky from HEASARC's BSC5P table, or from a local copy given as its argument; rejects a parse of fewer than 9000 stars |
| `tools/imagingcheck.gd` | the simulated instruments (headless): the first dark ring at 1.22 λ/D in a frame's pixels, seeing against 0.98 λ/r0, the annular OTF against the pupil's autocorrelation, SNR against the CCD equation by Monte Carlo, noise statistics, saturation and bleed, the sky models, the Moon's orientation, radio fluxes and the radiometer equation ([instruments.md](docs/physics/instruments.md#checks)) |
| `tools/instruments_demo.tscn` | a scripted tour of the instruments for video: `--write-movie /abs/demo.avi --fixed-fps 30` records it |
| `tools/observatorycheck.gd` | the Observatory's sky on a date (headless): the IAU SOFA test vectors for the obliquity, precession angles, IAU 2000B nutation, Earth rotation angle and GMST; ΔT's seams, badges and uncertainty; civil time through TT and back; Polaris's mean altitude equal to each site's latitude in 1926, 2026 and 2126; the solstice noon Sun at every site on the ground; a bright star's rise and transit and the orrery's bodies against published values ([observatory.md](docs/physics/observatory.md#checks)) |
| `tools/observatorystagecheck.gd` | the Observatory on the real stage (headless): the scenario list and view keys, what leaving restores, star epochs on re-entry, and the Moon staying on its theory over 30 days at the clock ([observatory.md](docs/physics/observatory.md#checks)) |
| `tools/vlbicheck.gd` | the Event Horizon Telescope event (headless): the ray tracer against the critical curve and an integrated geodesic, the 2017 array's baselines and noise, closures under different air, the imaging's bias and scatter over eight nights, whole campaigns, careful and careless, and the desk's millimetre dishes, ALMA and the whole array on other targets; `part=physics\|pipeline\|campaign\|desk` runs one of the four ([vlbi.md](docs/physics/vlbi.md)) |
| `tools/gwcheck.gd` | gravitational waves and the GW150914 event (headless): the waveform, detector noise and geometry against published numbers, the matched filter, masses and sky position over simulated events, time slides, GW170817 through its glitch, a whole campaign, careless ones, repeated seeds, and the desk's detectors; `only=<part>` runs one, `only=campaigns seeds=16` prints the recovered values and their scatter in some four minutes ([gravitational-waves.md](docs/physics/gravitational-waves.md)) |
| `tools/sn1987acheck.gd` | the Supernova 1987A event (headless): the neutrino events expected against published counts, the light on the tubes, the burst search over 25 tapes, the temperature and energy fits over 120 simulated bursts, the plate's magnitudes, the half-life, nickel, ring and distance over several seeds, whole campaigns, and the desk's astrograph ([sn1987a.md](docs/physics/sn1987a.md)) |
| `tools/sl9check.gd` | the Shoemaker–Levy 9 event and the space observatories (headless; `-- part=model\|plumes\|rings\|play`): the published impact table against the planet's own geometry, plume and scar sizes, WFPC2's zero points and exposures, Hubble's, Fermi's and Galileo's places on their dates, the bias and scatter of plume heights and ring speeds over seeds, and a week played well, badly and twice ([sl9.md](docs/physics/sl9.md)) |
| `tools/kilonovacheck.gd` | the GW170817 event (headless; `-- only=light,gamma,wave,hunt,campaign`): the published light curves, blackbodies and ejecta model, the burst monitor's geometry, trigger and pulse fits, the chirp mass and the sky maps with and without Virgo, what cutting the glitch costs, the Swope's night and its photometry, then whole campaigns, careless ones and repeated seeds; `seeds=12` judges the bias ([kilonova.md](docs/physics/kilonova.md)) |
| `tools/eclipsecheck.gd` | solar eclipses (headless; `-- verbose=1` for each): 28 against NASA's catalogue in kind, time, duration, gamma, magnitude and place, the contacts of 1919, every place the finder offers, the light left against the overlap of two circles, the zenith in totality against a Monte Carlo, and the Moon's edge ([eclipses.md](docs/physics/eclipses.md)) |
| `tools/eclipse1919check.gd` | the 1919 event (headless; `-- part=model\|weigh\|half\|play`): the paper's table of shifts, stars and Sun, the bending law, what each camera catches, the desk's three cameras, campaigns reduced in a world with Einstein's bending and in one with half of it (whole campaigns, unattended; `n=300` judges the bias), and the event stepped, jumped over, played whole and spoiled ([eclipse1919.md](docs/physics/eclipse1919.md)) |
| `tools/eventscheck.gd` | Cosmic events on the real stage (headless): the clock, the timeline and the plots' axes, then every event started, shown in each view and station, run to its end in jumps and left with nothing behind ([events.md](docs/events.md)) |
| `tools/events_tour.tscn` | walkthroughs of the events for video, played by a drawn cursor with real mouse events: `--write-movie /abs/tour.avi --fixed-fps 30 … -- settings=default tour=<id>`; a control it cannot find fails the run |
| `tools/event_stills.py` | renders the archive's pictures (`assets/events/*.webp`) from the events' own source views |
| `tools/observatory_demo.tscn` | a scripted tour of the Observatory for video: `--write-movie /abs/demo.avi --fixed-fps 30` records it |
| `tools/build_site_terrain.py` | packs `assets/sites/<site>.terrain` from Copernicus GLO-30 tiles |
| `tools/build_planet_relief.py` | packs `assets/planet-relief/<world>.elev`, Earth's, Mars's and the Moon's measured height, from ETOPO 2022, MOLA and LOLA |
| `tools/build_local_dust.py` | packs `assets/galaxy/local_dust.bin`, the dust within 1.25 kpc of the Sun, from Edenhofer et al.'s (2024) 3D map (`mean_and_std_healpix.fits`, Zenodo 10658339); pure Python, checks the source's md5, reproducible to the byte (content always, the file with the same zlib), and prints how far its averaging moves the sky's mean extinction |
| `tools/build_local_dust_grid.py` | packs `assets/galaxy/local_dust_grid.bin`, the same map on a 3D grid (12.5 pc, and 2.5 pc within 200 pc of the Sun) for views away from the Sun; pure Python, checks the source's md5, reproducible as `build_local_dust.py` is, and prints the share of the map's dust each level holds |
| `tools/build_constellations.py` | builds `assets/sky/constellations.json` from this project's stick figures (chains of Bayer, Flamsteed or HR designations resolved in BSC5) and the IAU boundaries of CDS VI/49 |
| `tools/spinframecheck.gd` | the flight frame's orientation: Earth's is J2000 equatorial (RA/Dec equal a site's longitude/latitude), the subsolar latitude follows the declination through the year, the Moon stays 18–29° from Earth's equator over a nodal cycle, and a rebase between poles keeps position and pointing |
| `tools/plasmacheck.gd` | the re-entry shock layer's spectrum: colorimetry, the band systems that dominate slow, Shuttle and lunar-return entries and Mars/Titan, the CO₂ and N₂–CH₄ jump's conservation, and the shader's Boltzmann shift (headless) |
| `tools/cloudcheck.gd` | the flight cloud field's opaque sky fraction against the world's `cloudCover`, and the climatology's clear subtropics, cloudy ITCZ and storm tracks (headless, on the CPU twin) |
| `tools/sharedtimecheck.tscn` | rendered production frame driver: shared world/flight coordinate clocks, guards, moving parents, rails fallback and cruise arrival; `assets=0` skips optional models; `bench=1` measures frame CPU time |
| `tools/sharedflightcheck.gd` | four powered launches through `Spaceflight.update()` with moving world bodies (`only=saturnv,shuttle` picks some); rejects clock divergence, missed orbit targets, an orbit more than 0.5° from the pad's latitude to Earth's IAU equator, a Saturn V whose S-II aft interstage does not drop within two frames of 29.8 s after the S-IC, and a Shuttle that does not stage within 1 km of 47.3 km and 2 s of T+124 s with max-q 30–35 kPa |
| `tools/missioncheck.tscn` | whole missions flown by the autopilot with no input: launch to Earth orbit, Earth orbit → lunar orbit, an LM landing, a skip to the Moon, a lone Starship from orbit through its own return (deorbit, belly-first entry, flip, landing burn inside 1 m/s), and a lone Shuttle orbiter from orbit to its main gear (deorbit, 40° entry with roll reversals, glide slopes, flare inside the gear's 2.9 m/s at 195–215 kt), and the Shuttle from Pad 39A to orbit and home (it waits for the deorbit opportunity that brings Kennedy within crossrange and lands within 10 km of the pad), and the Shuttle's dropped stages (`shuttle_fates`: each booster's recovery at the flown altitudes and speeds to splashdown, the tank to its breakup) (`long=1` adds Earth orbit → Mars orbit); rejects a mission that fails, stalls or ends in the wrong orbit. Runs `--headless` and undrawn; `drawn=1` presents every step; `parity=1 [frames=N]` flies each case undrawn and drawn and rejects any difference in the final state |
| `tools/sciencecheck.gd` | independent physical GW separation/SI values and live transit/RV/convergence checks, plus frozen photometry/pair selection; `-- compatibility=web` enforces obsolete contact-scaled GW readings and live trajectories, currently failing four intentional differences |
| `tools/skycachecheck.tscn` | rendered sky: the point-source cull must match an exhaustive walk pixel for pixel; the diffuse cache must stay within its stated error of live evaluation across bands, aberration and lensing. `timing=1` prints native-size frame medians, `reference=/abs/sky.gdshaderinc` requires the live sky to match another revision (e.g. from `git show`), `dump=/abs/dir` saves live/cached images and the cache atlas |
| `tools/glowcheck.tscn` | how large a point source is drawn, measured in the final frame: markers, catalogue stars and procedural stars across zooms and magnitudes (the Sun out to 10000 AU) must stay inside a stated fraction of frame height, stay linear under the knee and stay ordered by brightness above it. `dump=/abs/dir` saves each frame |
| `tools/galaxycheck.gd` | the galactic scene's physics (headless): its G against IAU constants, MWPotential2014 against the values Bovy (2015) tabulates, force and density against the potential, 6000 tracers over a Gyr (energy, Lz, determinism), the cold gas's measured curve against the model, the thin disc's steady state and its Jeans-corrected curve, and the model's known offset from Eilers et al. (2019) ([galaxies.md](docs/physics/galaxies.md)) |
| `tools/build_galaxy_clusters.py` | Fit six 3D stellar catalogues and five dust volumes for Photo mode. See the [source images and credits](THIRD_PARTY.md#galaxy-reference-images) and [rebuild procedure](docs/physics/galaxies.md#rebuilding-the-survey-models). |
| `tools/build_galaxy_surveys.py` | Rebuild the [Milky Way, Sombrero and M87 volumes](docs/physics/galaxies.md#three-additional-survey-models), including the optical jet and two globular cluster haloes. |
| `tools/galaxyorbit.gd` | Capture a paused model from pole to pole with fixed exposure. Run `python3 tools/check.py --timeout 600 --run --path . --resolution 960x600 --script res://tools/galaxyorbit.gd -- /absolute/output 73 m51 m104`. Omit the keys to include all twelve subjects, including three encounters advanced to fixed epochs. |
| `tools/galaxylookcheck.tscn` | the galactic scene in the frame: every framing drawn, the glow against the CPU's integral along the same rays (face-on, and through the dust lane edge-on and from the Sun), and the flux of the drawn stars against the glow they replace. `dump=/abs/dir` saves each frame |
| `tools/encountercheck.gd` | galaxy encounters (headless): van der Marel et al.'s (2012b) semi-analytic orbits against their numbers and Kepler, the restricted stars, M33's spin from its sky geometry, warm discs' Q, the Eddington sampler against Hernquist's closed forms, the live tree against its GDScript twin, one thread and direct summation, a live Milky Way left alone, and going live ([galaxies.md](docs/physics/galaxies.md#encounters-phase-4)) |
| `tools/encounterlivecheck.gd` | the Milky Way–M31 encounter as the scene runs it, 10 Gyr live, against van der Marel et al.'s N-body pericentre, merger time and remnant profile (~6 min) |
| `tools/sitereliefcheck.gd` | the observing sites with no surveyed tile (headless): published summits and datums met by the reconstructed ground, the same ground on every build, no spikes or open seams, landmarks at their place on the skyline, LIGO's and Virgo's arm azimuths and seating, ALMA's spacing, and every mount pointing where it is told ([observatory.md](docs/physics/observatory.md#reconstructed-ground)) |
| `tools/observatorylookcheck.tscn` | the Observatory's sky measured in the final frame: a crescent Moon by day and at a 70° field, a bright starless sky at sunrise, Saturn's disc at 1°, the constellation figures behind the buildings, and the buildings darkening with the sky at Medium and High. `dump=/abs/dir` saves each frame |
| `tools/flightlightcheck.tscn` | a vehicle's light measured in the final frame at Medium and High: lit by day and past the local horizontal while the Sun is over the limb, reddening at sunset, going out steadily through twilight, and a dim shape at night and in eclipse. As numbers: no air's colour above the atmosphere, the Sun lit around a star parent and with no star, and a second star's share of the fill. `dump=/abs/dir` saves each frame |
| `tools/skycost.tscn` | frame cost of each sky component (point tiers, dust, clusters, galaxies, nebulae, cache, constant sky) by editing the shader source; a renamed component fails. Options `preset=`, `band=`, `view=WxH`, `scale=`, `samples=` |
| `tools/lenscheck.tscn` | graphical GPU check of independent single-hole shadow size, horizon-scale invariance, finite fields and weak-field deflection |
| `tools/numericalcheck.gd` | requires native kernel; checks tiny forces, potentials, step caps, positive durations, orbital convergence and unsafe-update rollback in both implementations |
| `tools/nbodycheck.gd` | requires native kernel; checks bodies, mass, positions, velocities, spins, overflow, merger order, steps and integrated time against GDScript, with a `secular` case that exercises tides, winds and Roche-lobe overflow |
| `tools/secularcheck.gd` | the secular terms against their sources: Hut's tidal de/dt and da/dt, angular momentum with the spin, despin time, adiabatic widening under a wind, Eggleton's lobe and Hurley's overflow rate with mass and momentum kept, wind rates, nova ignition and accretion regimes, the ageing clock ([secular.md](docs/physics/secular.md)) |
| `tools/neighbourcheck.gd` | the per-frame neighbour index (`sim/neighbours.gd`) against the full scans it replaced: the tidal test's primary, the eclipse occluders and the planetshine source must be the same body for every receiver of random, flat, collinear, tied, coincident, non-finite and solar scenes |
| `tools/invariantcheck.gd` | collision mass/momentum, symmetric ordinary and black-hole pair forces, matching energy, and presentation-independent contact distances |
| `tools/stabilitycheck.gd` | requires native kernel; strict 60,000-year Trisolaris bounds and compensated accepted time; `years=<n>` selects a shorter probe; `max_step=<years>`, `step_divisor=2`, `world_rotation=<radians>` and `world_eccentricity=<e>` select separately marked diagnostics; `report=/abs/result.json` retains runtime/force metadata, exact double states and approximate orbital elements |
| `tools/transitioncheck.tscn` | rendered spin/remnant transitions and canonical black-hole horizons through mass sliders, edits and contact mergers; rejects stale progenitor measurements |
| `tools/structureinputcheck.tscn` | production spawn/edit/preset rejection before mutation, supported threshold events, and rejected-control resynchronization |
| `tools/scenariofilecheck.tscn` | headless: every built-in scenario file against the builds it replaced, bit for bit; each refusal and warning; derived defaults; upload, replace, Load anyway, the load deadline, the slow-frame pause, remove and standing on an uploaded world through the stage; `snapshot=1` rewrites the fixture |
| `tools/scenariolimits.tscn` | windowed measurements behind the scenario files' cost warning (`mode=sweep\|tight\|phys`); prints numbers, checks nothing |
| `tools/accretioncheck.tscn` | rendered physical/visual boundary: separated bodies retain mass and momentum under visual updates, paused streams freeze, and physical contact mergers still conserve mass and momentum; `native=0` forces GDScript and `inject_mutation=1` must fail |
| `tools/crafttest.tscn` | vehicles: `audit()` heights/triangles, `clearance()`; `-- parity` requires all thirteen authored craft and asserts whole-vehicle height/base agreement within 2 cm in both poses; `inject_parity=1` must fail |
| `tools/discoverycheck.gd` | Discovery cover sweep, berth furniture and rotor clearance, proper-time phase, gravity/Coriolis telemetry and Galilean-moon initial conditions in both build paths |
| `tools/discoveryflightcheck.tscn` | production Earth–Jupiter flight, paid burns and fully propulsive capture; rejects exhausted attitude control and incomplete missions |
| `tools/endurancecheck.gd` | ring phase, mounted shuttle clearances, outlet attachment and artificial gravity in both build paths |
| `tools/voyagercheck.tscn` | both historical missions through the hangar, time jumps, Horizons vectors, encounter frames and the one-light-day range. Pass `-- title=0 shots=/absolute/directory` with a GPU for reference comparisons |
| `tools/dockingmissioncheck.tscn` | three hangar missions, mapped input, station keeping, capture, sampled mesh interference and rigid attachment. Use `-- only=lander movie=/absolute/directory` with a GPU to record 24 fps frames |
| `tools/dockingflightshots.tscn` | rendered EVA Pod, Ranger and Lander approaches through production flight, including axial capture with three ferries still aboard |
| `tools/orbitcheck.gd` | conic propagation against independent RK4, reversibility and energy across elliptic, near-parabolic and hyperbolic cases |
| `tools/finiteburncheck.gd` | finite escape prediction convergence, mass/fuel response, long-coast attitude fuel and live guidance cutoff/asymptote |
| `tools/kerrcircularcheck.gd` | analytic circular Kerr angular velocity and clock ratio against independent metric normalization and radial balance; stable-orbit and spin domain |
| `tools/kerrflightcheck.tscn` | production accepted-time clocks and period closure; `render=1` checks the lensed backdrop and the flight HUD |
| `tools/rangercheck.gd` | Ranger gear sweep, wheel contact, cockpit sightline, mapped materials and lazy cabin entry in both build paths |
| `tools/rangerflightcheck.tscn` | headless production deorbit through entry, glide, touchdown and wheel stop; rejects incomplete or unsafe returns |
| `tools/rangerflightshots.tscn` | production GPU cockpit/gear/camera check; `dump=/abs/dir` saves views |
| `tools/moviecraftshots.tscn` | multi-angle studio inspection, cockpit and cutaway; `v=ranger dump=/abs/dir`; [reconstruction scope and references](docs/movie-spacecraft.md) |
| `tools/evapodflightshots.tscn` | rendered production EVA pod: thrust/fuel accounting, manipulator command, interior near plane and camera exit; `dump=/abs/dir` saves screenshots |
| `tools/evapodmaterials.tscn` | six EVA finish samples in one lighting rig; `out=/abs/materials.png` |
| `tools/evapodcheck.gd` | EVA pod arm sweep, hull clearance, lazy interior loading, window sightline and camera datums; run with and without `assets=0`; [design and references](docs/eva-pod.md) |
| `tools/assetcheck.gd` | authored rig contracts and articulation, or procedural parts with `assets=0`; every dropped stage must leave by its separation physics (`stage_separations`, `booster_pieces`), and a residual thrust must carry its stage its closed-form travel (`residual_push`); `inject_invalid=1` must fail on a missing driven part |
| `tools/savecheck.gd` | isolated JSON write/recovery failures, malformed controls/course/icon settings, binding conflicts and Reset rollback |
| `tools/gamesavecheck.tscn` | saved games through the stage: the codec keeps ints, non-finite floats and every double's bits; ten slots per kind, sorting, rename, overwrite and delete; 23 damaged or incompatible files listed and refused; 30 invalid states refused with the stage untouched; a sandbox, a Falcon 9 mid-burn, a Saturn V on the pad and a Mars exploration (in orbit and on the surface) loaded back bit for bit, a sandbox played on identically and a flight within 0.5 m; the title menus, the save card's confirmations and the exit prompt |
| `tools/expeditioncheck.tscn` | headless: the Expedition played by its keys: the title, the walk to the planning room, the locker and every outfit, the table, the shuttle's seat in both views, saved seated and standing and loaded back; damaged saves refused; sixty runs into walls; nothing left behind after closing (`-- settings=default title=0`; with a window and `shots=/abs/dir` it writes a frame of each stop) |
| `tools/campuscheck.tscn` | headless: the campus beyond the terrace by its keys: the map and the maglev line, the walk to the station, a whole ride without a leap, one back and skipped, saves loaded back seated, standing, at Launch and at a pad; the suit, the pads' cameras and the van to each; 17 damaged saves refused; 140 runs into walls; every finish and model there, and each model as solid as it looks; nothing left behind; round the other areas by train and up the cable, whose cabins clear the ground, the towers and the stations on both ways; her hands on both wheels; every hour and weather; a car driven out onto the island road, left there, saved at the wheel and beside it, and the minibus; each kind of car that is parked in a town, walked up to, driven off, saved, and given back if left alone; off the paths, her footing and the wheels' against the triangles that are drawn, every tree solid, planted and off the roads, slopes she climbs and those she stands before, out of an area on foot and back, how fast she runs, every kind of car off the road and up on to it again, and the map; the towns' streets, plots, solids and heights against each other, whatever stands about in them solid, and their near models against what stops her and their budgets; what keeps the rain off there; every tram line by its clock, its platforms and its rails, and a ride, seated and seen from outside (`-- settings=default title=0`, with `part=ride`, `round`, `places`, `sky`, `drive`, `ground`, `town`, `near` or `tram` for one of them) |
| `tools/peoplecheck.tscn` | headless: the people at Trade: that a foot that is down stays there, that a dry and a wet day are planned the same twice and any second can be asked for on its own, that nobody is in a wall, in the water or where somebody else is; she cannot walk through them and they go round her; seats, doors, her car and the rain; nobody anywhere else (`-- settings=default title=0 part=day`, `meet` or `wheel`) |
| `tools/seethrough.gd` | headless: rays at every model of the campus and its towns, from outside and from the ground looking up, for a surface seen from the back, which is not drawn (`-- only=air_` for some of them) |
| `tools/motorcheck.gd` | headless: how each kind of car and the minibus drive, on ground made for it, and that no two drive alike: pulling away, top speed, stopping dry and wet, bends, full lock at speed, the handbrake, a one-in-eight hill, a kerb, a drop, a wall straight on and along it, and eighty seconds of random keys on rough ground |
| `tools/campusshots.tscn` | not a check: the campus from fixed cameras, to compare how it looks; `perf=1` times each one, `lod=1` the towns drawn in other ways, `load=1` how long the island takes to bring in (`-- settings=default title=0 shots=/abs/dir [area=train] [view=car_seat] [quality=high]`, in a window) |
| `tools/mooncheck.tscn` | headless: the Expedition on the Moon by its keys: out of a landed LM, forty-eight runs into it, a sensor carried, set down and read against the Sun and the surveyed skyline, a save loaded back to the bit, a look at Mars and a sandbox while the lander waits, a day of readings to sunset, and back aboard the same craft; 16 damaged saves refused; nothing left behind (`-- settings=default title=0`; with a window and `shots=/abs/dir` it writes frames) |
| `tools/seatcheck.gd` | headless: the explorer in the Survey Shuttle's seat in every outfit, against the cabin's own triangles: eye point, hands on the controls, knees, and how deep anything goes into anything hard (`-- assets=0` for the procedural cabin, `verbose` lists every contact) |
| `tools/mapcheck.tscn` | headless: the two flat maps through real clicks: Planetary exploration's picker turns its quickest orbit in a minute, and holds a world chosen from its list or clicked within a pixel of the middle; the flight map holds a clicked body there at 1000× warp |
| `tools/sunlab.tscn` | the solar lab: the Sun (or `star=` any catalogue star) alone with hand-placed active regions and one flare at a chosen phase, for the photosphere, chromosphere, loops and eruptions (`x=0.45` the flare's progress, `at=limb\|top\|disc` where it sits, `top` showing its loops side-on, `close=1` the camera on the region, `band=5` X-ray, `teff=` another temperature, `qlon= qlat= qtilt=` a quiescent prominence, `puff=r,lat,lon` an ejected puff of an evolved star's envelope); `out=/abs/x.png frames=12` writes a picture, and `xto=0.8 puffto=4 orbit=0.6 spin=0.05 seq=/abs/f every=2` a clip's frames |
| `tools/fxlab.tscn` | the effects lab: one vehicle held at an altitude and airspeed with the air streaming past, through the real flight renderer, for the plume, trail, condensation collars and re-entry plasma (`alpha=` holds the nose above the airflow, belly into it: `craft=shuttle stage=2 alt=70000 speed=7000 pitch=91 alpha=40 throttle=0`). Interactive with no arguments (sliders, `[ ]` vehicle, `1`–`4` stage); `crafts=a,b alts=10000,30000 out=/abs/dir` writes one picture per vehicle and altitude; `mode=fly` photographs a real ascent as it passes each altitude; `qualities=low,high` and `views=az:el[:dist],…` add a quality × camera matrix, each cell drawn at the same instant after an undrawn approach; `humidity=`, `speed=`, `pitch=`, `az=`/`el=`/`dist=`/`aim=` set the air and camera. Prints the shoulders it found for vapour |
| `tools/scenariocheck.tscn` | headless: jumps to every flight scenario and requires its declared altitude, speed, program, state and stages at the hand-over and a second of flight after it (`only=shuttle:taem,lm`); `replay=1` also flies each one as played at 60 fps from its base and requires agreement within the documented tolerance ([flight scenarios](docs/flight-scenarios.md)); `inject_bad=1` must fail |
| `tools/hudcheck.tscn` | the HUD: `hstate=<state> hout=/abs/x.png` screenshots a named state through fixed steps (`hcraft=<id>` picks the hangar's vehicle; `settings_dev`, `settings_dev_shuttle` and `scenario hscenario=<vehicle>:<id>` show the Developer page and a jump); `htest=1` clicks, drags, types and scrolls through the controls with real input events and checks the orchestrator's state follows; `hperf=1` times frames with the HUD shown and hidden |
| `tools/realismcheck.tscn` | the review's additions against independent numbers: the Page–Thorne disc (peak radius, efficiencies, far-field flux), tidal disruption radii and events (a star round a 10⁴ M☉ hole in fine and single steps, a moon becoming a ring, a neutron star fed past TOV), natal-kick statistics and Blaauw unbinding, the Budyko–Sellers ice line, snowball and hysteresis, overflow feeding a white dwarf, a nova, an accretion-driven Type Ia and a star's end by age, the runaway greenhouse's latent-heat ocean and Kopparapu's habitable zone, a world's air against Myhre's forcing, Kopparapu's line-by-line fluxes and NSSDC's columns, its Rayleigh depth and look, its water inventory, salinity and states, and that no preset loads with a body inside a disruption radius (headless) |
| `tools/surfacecheck.tscn` | terrain, sea and weather against outside numbers (Hack's law, slope–area, Beaufort, Apel's tides, Hadley widths, storm wavenumbers), real visits at the model's extremes, and the proof that outside a visit it allocates and computes nothing; with `pixels=1`, the frames |
| `tools/groundcheck.tscn` | headless: a landing on the Moon (LM) and Mars (Sky Crane) stands on the site that is drawn, the LRV and Perseverance drive off and Ingenuity flies off the rover: the flight and mesh frames, the contact sampler against the built mesh's triangles, the gear on the placed nodes, adoption on the flight clock, drawn against undrawn, Earth unchanged and nothing kept after the flight |
| `tools/traverseshots.tscn` | windowed evidence, judges nothing: the vehicles a pin on Earth offers, the LRV driven on the Moon (chase, orbit, the driver's seat), Perseverance on Mars at ×4 (its tracks, Mastcam), Ingenuity pointed by the mouse with its reticle, and the quadcopter flown at an Earth pin; `out=/abs/dir [only=earth\|lrv\|perseverance\|ingenuity\|quadcopter]` |
| `tools/groundshots.tscn` | windowed evidence, judges nothing: the LM on the Moon and the Sky Crane on Mars, each descent turned about the pole to land in a low morning sun (`hour=-60`), the last of the descent as a JPEG sequence (`video=0` skips it) and four stills after touchdown; the Apollo command module down at sea at the first hour that puts it there, afloat and righted by its bags; `out=/abs/dir [only=lm\|skycrane\|apollocm]` |
| `tools/traversecheck.tscn` | headless: getting about at a pin through the app's path: which vehicles the Moon, Earth (on land and at sea) and Titan offer and why the rest are refused, Ingenuity's lift against the air, the LRV driven by its keys (speed, heading, steering, braking, parking, the chase camera, time ×2 on the stage's clock), Ingenuity pointed by the mouse (lift-off, turning onto the aim, flying along it, holding its height, climbing, invert Y), the water's edge, the clock and console handed back, and node counts flat after three visits ([traverse.md](docs/traverse.md)) |
| `tools/rovercheck.gd` | headless: the Apollo LRV's physics on planes in lunar gravity against the record (sinkage, top speed and slip, acceleration, climbing and cross-slope sinkage, turning radius, rear breakout, parking, a grain's parabola and the roostertail), and that the same drive twice is the same; Perseverance in Martian sand (sinkage, speed less its slip, climbing, turning, its rated tilt) and its arm's solve; [the rovers](docs/physics/rover.md) |
| `tools/rotorcheck.gd` | headless: rotors against momentum theory and the flown record (Ingenuity's hover power and tip Mach, Dragonfly's figure of merit on Titan, the quadcopter's hover against DJI's flight time), and all three craft flown over planes: rest, climb, hold, cruise, turn, land; the quadcopter's yaw by thrust and its climb up a rise; [rotorcraft](docs/physics/rotorcraft.md) |
| `tools/titancheck.tscn` | headless: the Titan expedition; Dragonfly from the top of Titan's air, its chute at Mach 1.5, out of its backshell and down on flatter drawn ground, then flown over the hills; drawn and undrawn alike; the Titan Mare Explorer down on Ligeia Mare at 4.5 m/s and afloat on methane, drawn and undrawn alike; the Survey Shuttle in from Titan orbit; every ground and sea let go |
| `tools/oceancheck.gd` | headless: the FFT sea's lattices against its spectrum and each cascade's FFT against the direct sum, one Lagrangian wave's crest width, Archimedes and the righting moment on a box, the command module's two flotation attitudes and the bags, a splash, the bags righting it in a sea, riding waves, and floating on Titan; Titan's maria where Cassini mapped them, methane flat under its wind's onset and its waves against Lorenz & Mann, and TiME's flotation and heave; [the sea](docs/physics/ocean.md) |
| `tools/oceanlookcheck.tscn` | windowed: the GPU's long FFT cascades read back against the CPU's at the same time, on Earth and Titan, and the water shader drawn once |
| `tools/seacheck.tscn` | headless: the Apollo command module from its mains to the Pacific, the sea stood on before it arrives, the probes on the drawn sea, the bags righting it, drawn and undrawn alike, no sea for other Earth flights, and every sea let go |
| `tools/groundlookcheck.tscn` | windowed: the LM on the Moon under a 10° Sun, each sampled pixel's ground point found by marching its view ray over the site's triangles; where `SurfaceShadow` hides the Sun the frame must be darker than the lit ground beside it, and the LM's shadow must fall dark where its Sun ray meets lit ground (`out=/abs/frame.png`, `hour=-80`) |
| `tools/pincheck.tscn` | the seeded pin, what it reads, and the showcase's manners (leaving restores everything); with `gpu=1`, the CPU's crust against the shader's height and the pin in the frame |
| `tools/lookcheck.tscn` | a world's look from its climate against outside numbers (rain, productivity, frost points), the ease, no rebuild and no physics touched; with `pixels=1 [quality=low\|high]`, contrasting worlds judged in the frame |
| `tools/compositioncheck.tscn` | the composition editor through its controls: mix, preview, spawn, edit, leave, return, remove; the preview against the stage at the domain's extremes; the pie's rows; rejected requests change nothing |
| `tools/editorcheck.tscn` | canonical inspector and graph invalidation, measured/tiny bodies, structural threshold crossings, and delayed edits across selection/removal/reused IDs |
| `tools/padcheck.gd` | rejects pad structure inside its vehicle at rest, an arm that touches it through the terminal count and liftoff (an arm carried by another, as the GOX vent hood is, moves with both), and anything (wires included) left in its ascent column; `padmodels=0` / `assets=0` select fallback pads / craft; `inject_intrusion=1`, `inject_fixed_arm=1` and `inject_late_arm=1` must fail |
| `python3 tools/exportcheck.py /abs/game.zip` | checks a `Godot --headless --path . --export-pack macOS /abs/game.zip` resource archive for development files, missing boot files or site terrain, missing or malformed galaxy Photo models and broken import/remap targets. Native libraries and rendering still need an exported-app smoke run |
| `tools/reference_shots.py` | shared runner for `startest_all.sh`, `coursetest.sh` and `flightshots.sh`; rejects child/engine failures, timeouts, missing completion markers and missing/invalid captures; retains `reference-report.json`. `TIMEOUT=<seconds>` overrides each child deadline |
| `python3 tools/reference_shots_test.py` | failure-contract self-checks for the reference runners, without a renderer |
| `tools/webref.mjs` | screenshots of the web build (headless Chrome) for side-by-side checks; use `flightshots.sh` for validated flight captures |
| `tools/shots.sh` | screenshots of this build via the command-line options above |
| `eval=_leak_check` | loads all 35 scenarios and two launches five times; object/resource/node/orphan growth after warmup fails; VRAM is reported as telemetry; windowed, a pass that drew under half the frames it processed fails (a covered macOS window) |
| `eval=_soak_check` | repeats features with seeded initial conditions and asserts flat object/resource/node/orphan counts after warmup; windowed, a round that drew under half the frames it processed fails (a covered macOS window); the staged launch asserts ascent and three separations; `rounds=5` changes the default four rounds, `soak=model_viewer soakassets=0` checks all thirteen procedural craft; `soak=editor` exercises focused graphs and pending-edit removal |
| `--verbose ... eval=_shutdown_check` | drags render scale, opens a cutaway lesson, the model viewer and a launch, then quits; a clean run reports nothing leaked at exit |

The historical side-by-side migration evidence was archived out of the working
tree; `tools/ref/` now keeps the manifest and retention note.

## License

Astrarium is under the [MIT License](LICENSE): use, change and share it freely.
Some bundled data keeps its own terms. The two star files derived from ESA's Gaia and
Hipparcos catalogues are [CC BY-NC 3.0 IGO](https://creativecommons.org/licenses/by-nc/3.0/igo/):
they stay non-commercial whatever the MIT licence says, and commercial use needs ESA's permission.
The NASA maps and catalogues are public domain with credits, and exported builds
contain Godot, whose notice must ship with them. [THIRD_PARTY.md](THIRD_PARTY.md)
lists each source.
