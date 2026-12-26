# Astrarium Expedition

Design direction agreed on 13 December 2026. [Stage 1](#stage-1-the-lead-and-the-walk)
is in the game: the explorer on the title, on foot at the spaceport and in the
shuttle's seat, with a wardrobe and saves. So is [stage 2](#stage-2-the-lander-kept):
out of a lander on the Moon and back into the same one, whatever you look at
in between. The first two areas of [the campus](#the-campus) and the train between
them are built too. The rest is a plan for future work.
Its implementation notes describe the starting point at `4eab159`. The reel
before the menu has been tried in a separate cinematic study.

## Decisions to carry forward

**Look anywhere. Travel to be there.** From Earth you can preview the shore of
a sea on Titan immediately. To step out of a vehicle there, collect a reading
or build a station, your astronaut has to make the journey.

- Play an independent explorer. The player chooses the question, destination
  and pace. No rank, campaign plot or quest giver is required.
- Play a distinctive, high-quality 3D anime lead. Customize the face, hair,
  colors and outfits. Use the same character in the menu and in the world.
- Start at a walkable Earth spaceport. A few people and working robots give it
  life. Dorms, meals and daily routines are atmosphere. Leave needs meters,
  mandatory sleep and relationship systems out of the initial scope.
- Make the existing fleet available from the start. Real vehicles and imagined
  ones from different eras can share the hangar. Leave money and technology
  unlocks out. A vehicle still needs the propulsion, payload capacity and
  landing equipment for its mission.
- Recover from accidents through checkpoints. Give the player a way back if
  the latest save leaves the ship stranded.
- Advance Earth time and keep home instruments recording during long flights.
  Count elapsed time for the explorer without visibly aging the character.
- Keep Sandbox independent. Exploring a copy creates a new history. Later
  editor changes affect only a new expedition the player explicitly starts.

## What makes a second mission worthwhile

The player comes home with observations that change the next plan. A lunar
instrument is a good first example.

1. From the terrace, select the Moon in the sky. Compare two landing sites in
   the atlas. One has flatter ground. The other might keep a solar array in
   sunlight longer. Scrub the proposed arrival date and inspect predicted shadows.
2. Pin a site, choose a light sensor and check the route in mission control.
   Walk to the hangar, inspect the vehicle and board via the tower. Fly by hand,
   use guidance or skip a supported leg with its time and resource costs shown.
3. Land, open the hatch and walk out. The lander remains where it touched down.
   Drive a rover, place the sensor and mark a candidate site for a power unit.
4. Back in the lab, overlay recorded illumination on the prediction. A nearby
   ridge might shorten the useful day. If the curves agree, show that too.
   Decide whether to bring storage, change the arrival date or move the array.
5. Return to the same coordinates with equipment. A station grows from a
   sensor to a powered shelter and eventually a base for another departure.

Build the campus around those actions. Give the observatory and lab the tools
to schedule and compare measurements, mission control the route planner, and
the hangar and launch complexes the real vehicle selected. The dorm holds a
wardrobe, photos and a mission journal. Consider shortcuts between visited
facilities so repeat launches stay convenient. [The campus](#the-campus) says
where each one stands.

Favor a small set of authored systems. Give each a scientific question, such
as seasonal conditions on Mars, flight weather on Titan or the consequences
of different assumed atmospheres on Proxima b. Use procedural detail to fill
in terrain and weather under those constraints. Label **observed**, **modeled**
and **fictional** properties individually. A real star can have a hypothetical
planetary environment. Fictional systems and spacecraft are welcome.

## One atlas, one expedition

Zoom from nearby stars to a system, a world and a surface site. Carry the
selection through every scale. The same actions work across the Solar System
and at another star.

| Action | What the player gets | What changes in the expedition |
| --- | --- | --- |
| Observe | Catalogue data, telescope views and received recordings | A scheduled instrument can add a dated observation |
| Preview | A globe, a simulated surface and forecasts for a chosen date | Only pins the player elects to keep. The astronaut, vessel and simulation clock stay under their existing controls |
| Plan | Legs, vehicles, launch windows, travel times, fuel and reasons a route might fail | A saved itinerary |
| Travel | Boarding, local flight, cruise when needed, arrival and disembarkation | Location, physical state, elapsed time and resources |

A preview cannot collect local samples, place hardware or discover the actual
future weather. A time scrub is a prediction. Keep the explorer's location
visible while looking elsewhere. A player in flight must be able to close the
atlas and return to the same vessel.

**Time away from home.** Earth's observatory follows its schedule as accepted
simulation time advances. The explorer's clock accumulates proper time across
vehicles and on foot. Show both elapsed times after a crossing. A proposed
extension records when a measurement was made and when its signal can reach
the traveler. The home archive can contain years of data the crew has yet to
receive. No real-world offline timer is implied.

**Arriving at a star.** Keep the active system in detail. Give other systems
a dated state, scheduled observations and a tested way to advance to the
arrival epoch. Define the incoming position, velocity and capture plan before
switching to local flight. Preserve fuel, both clocks and the selected target.
Only offer travel where the simulation can support it. An unstable custom
system may need full integration. Explain limits before departure.

## Sandbox and existing modes

Keep instant surface visits from Sandbox. Add **Explore a copy** to a paused
live system or saved snapshot. Show the epoch, eligible sites and starting
craft. A system without Earth can start with a supported surface foothold or a
ship in a valid orbit. If neither works, explain why and leave observation
available. Never substitute the Solar System silently.

Copy the validated live state, including body motion, climate inputs, seeds
and clock. Keep the source name for provenance. Editing or deleting the source
must leave the expedition playable. For example, changing the star in the
editor must leave an established station and its recorded temperatures intact.
An optional later action could copy an expedition back into a sandbox to try
that experiment with the station present. Revalidate sites after edits.

Keep direct access to **Sandbox**, **Observatory** and **Learn**. The middle
menu choice is **Expedition**. The study calls the remaining choice **Free
Flight**. Consider **Free Explore** if it groups standalone Spaceflight,
Planetary exploration and historical missions. Preserve access to existing
saves without requiring a character or an expedition.

## Recovery

Proposed policy for the first playable build:

- Protect a pre-departure checkpoint and keep a short history of recent
  checkpoints separate from manual saves. Offer earlier entries with time,
  location, mission phase and remaining fuel.
- Save before risky transitions where restoration is supported, such as
  departure and descent. Keep the previous checkpoint until the next has
  been written and validated. A loadable state can still be impossible to fly
  home from.
- After a loss, allow retry, an earlier checkpoint or a manual save. If all
  recent states strand the player, offer the protected departure point.
  If no valid recovery remains, explain that and preserve the saves. Never
  trap the player in an automatic reload loop.
- A retry restores one consistent timeline, including observations and base
  state. Replaying an interval must not duplicate equipment or measurements.

## Character and spacecraft interiors

The [character art review](character-art.md) compares the first rig with
four game references and explains the face, hair and clothing problems.
The [portrait lab](character-art.md#run-the-portrait-study) tests a new
Blender head in isolation. Keep the first rig for motion and fit comparisons.

### Try the first rig

Open [the standalone character lab](../tools/character_lab.tscn) in Godot
and run the current scene, or from the project root run

```sh
python3 tools/check.py --timeout 1800 --run --resolution 1280x800 res://tools/character_lab.tscn
```

| Control | Effect |
| --- | --- |
| 1 / 2 / 3 | Terrace (dark bob and amber eyes), Aurora, Ember |
| H / B / E | Cycle hair color, bob length and iris color independently |
| F | Swap the navy base uniform and ivory flight suit in the current pose |
| Space | Blend between idle and an in-place walk |
| C / drag / scroll | Switch between portrait and full length, orbit and zoom |
| Esc | Close the lab |

For eight comparison frames, append `-- dump=/absolute/existing/directory clean`.
Add `reel` for a 360-frame sequence at 30 fps instead. Use an empty directory
since capture writes numbered PNGs starting at `000.png`.

This study uses original geometry on one 13-bone rig. The outfits replace
covered parts and share joint weights. The face and proportions are fixed.
Styling lasts for the session. [The gait](../tools/character/explorer.gd)
solves the legs against moving foot targets on a flat treadmill. Run
`python3 tools/check.py --only charactercheck` to test mesh bindings,
outfit changes, stance and swing. Inspect the render separately for clipping.

Next, try a production mesh on the same movements and in the cockpit. Review
the eyes, hair, fabric folds, shoulders and gloves at both camera distances.
Test one authored walk against the procedural walk before acquiring a larger
motion library. Share clips across outfits, use foot targets for ground
contact and reserve partial ragdoll physics for impacts. World movement,
collisions, ragdolls, seats and the main game are outside this study.

### Production character goals

Start by fitting one adult skeleton to a real seat in the game's local metre
frame. Keep limb lengths and eye height within a tested range. Give the face a
small set of sculpted shapes, independently adjustable hair, eyes and colors,
and base clothes, a flight uniform and a pressure suit. Save stable part IDs,
palette values and shape weights with a version so the same look can be
reconstructed after a reload.

Aim for the finish of a premium anime RPG. Review the eyes, face shadows,
hair highlights and expressions in a menu close-up, then check the silhouette
in motion under the same low Sun that lights the launch pad. Test wind,
blinking, gaze and cloth movement. A character who looks good only in a
portrait light has yet to pass the test.

### Open-source candidates to test

These are research leads, reviewed from upstream documentation. No dependency
or model has been adopted.

| Candidate | What to try | What to verify |
| --- | --- | --- |
| [M3 CharacterStudio](https://github.com/M3-org/CharacterStudio) | Study its modular VRM avatar editor, separate asset packs, color selection and GLB/VRM export | Can two outfits and hairstyles share one rig and keep facial controls after export? Keep the game UI native to Godot |
| [Hamr](https://github.com/hrabanazviking/Hamr) | Evaluate its headless Blender workflow and parameter files for repeatable anime character variants | Build the same preset twice, inspect the mesh and compare expressions, skinning and proportions. Verify the toolchain on our development platform |
| [VRM Add-on for Blender](https://github.com/saturday06/VRM-Addon-for-Blender) and [Godot VRM](https://github.com/V-Sekai/godot-vrm) | Refine the lead in Blender and compare a VRM import using MToon, expressions and spring bones with a conventional GLB import | Check Godot 4.7 import and export, deformation, material quality, hair motion and frame cost |

The [CharacterStudio code](https://github.com/M3-org/CharacterStudio/blob/main/LICENSE),
[Hamr code](https://github.com/hrabanazviking/Hamr/blob/main/LICENSE) and
[Godot VRM code](https://github.com/V-Sekai/godot-vrm/blob/master/LICENSE)
carry MIT notices. Check the terms of each mesh, texture, animation, font and
sample avatar independently before including it in this public repository or
a build. Record the selected revisions, credits and redistribution terms in
[THIRD_PARTY.md](../THIRD_PARTY.md) when adopting anything.

### Prove the fit before modeling whole ships

Use the [Survey Shuttle cockpit](movie-spacecraft.md#ranger-reconstruction)
to check seated eye position, sightlines, hand reach, knees and helmet
clearance. Then test a hatch and a short cabin route with the pressure suit
on. Check the camera as well as the collision shape. Keep exterior dimensions
and flight physics intact. A tight capsule can support a seated view and a
boarding transition. Reserve free movement for spaces that fit a person.
Distinguish walking under gravity, moving in a rotating habitat and floating
in free fall when expanding interiors.

## Opening and menu

1. Center the existing Astrarium wordmark inside an ASCII black hole with
   **Press any key to enter** below. Trace the actual rendered disc at the
   reveal camera pose. Sample its light separately from the stars and ship.
   Keep the SVG as the app icon.
2. On input, use a brief warm flash and peel the glyphs away in place. Lock
   camera pose, field of view, aspect and disc scale through the dissolve.
   The bright side, dark center and outer rim should line up when paused
   halfway. Start the camera move after the reveal.
3. Show the spinning **Expedition Ring** (Endurance) approaching the hole,
   Jupiter past Io, then Saturn V clearing the tower. This is cinematic
   staging. The ring's existing engines do not support interstellar cruise.
4. Resolve into the playable lead at a coastal spaceport terrace at dawn,
   observatory to one side and a tower across the water. Center the choices
   along the bottom. Selecting a new expedition can swing the camera behind
   the character and hand over control. Resume restores the saved location.
   Let returning players skip the reel.

The revised offline study sampled an isolated disc render and loaded planet
maps synchronously. For a live title, request Jupiter's Cassini and Io's
Galileo textures early through [PlanetMaps](../sim/planetmaps.gd). Hold the
cut until both materials are bound and a frame has drawn. If a map fails,
choose a consistent fallback for the shot. Test cold starts, alternate aspect
ratios and skipping while assets load. A fixed warm-up frame count allowed a
visible texture change in the first study.

## Implementation order and acceptance tests

1. **Prove the lead and the walk.** Test the same rig in the menu, walking
   from terrace to planning room and seated in the cockpit. Change outfit,
   save and restore the appearance and location. Validate the suit fit before
   expanding the wardrobe or campus. [Built](#stage-1-the-lead-and-the-walk).
2. **Keep the lander.** Start with a landed lunar craft. Exit, walk, deploy
   a sensor, save, reload and reboard the same craft. Opening a remote
   preview must preserve the vessel. [The stage](../main.gd) ends an
   active flight on entering [Showcase](../sim/showcase.gd), so separate who
   owns the expedition state from who owns the camera and input.
   [Built](#stage-2-the-lander-kept).
3. **Complete the first trip.** Connect the campus to an existing launcher,
   guidance, landing and return. Use one selected target across the
   [exploration map](../ui/explore_map.gd) and [flight map](../ui/space_map.gd).
   Recover a failed descent from an earlier checkpoint. Bring measurements
   home and use them to choose a second site.
4. **Test independence.** Repeat the visit from a sandbox without Earth.
   Modify the source star and reload both histories independently.
5. **Cross to one other system.** [Spaceflight](../sim/flight/spaceflight.gd)
   currently stops at a star target. Demonstrate departure, mid-cruise
   reload, arrival into local flight and a return to a home observatory
   whose dated records agree with elapsed time.

Design the expedition save alongside the first test. Extend
[SaveGame](../sim/save_game.gd) with a separate save kind, stable system,
body and craft identities, surface anchors, parked vehicles, character state,
instrument schedules, records and crossing state. Validate the whole save
before changing the stage. Current saves exclude cruise and some deployed
vehicles. Test both uninterrupted and restored trips. Keep orrery physics in
AU and local movement in metres with explicit frame conversions.

Use existing spacecraft throughout these tests. Start later customization
with equipment and payloads. Full craft construction, an economy, visible
aging and a life simulation are outside the initial plan.

## The campus

Agreed on 24 December 2026: five separate areas, far apart, joined by a maglev,
on **the Crescent**, one island round a bay with a launch island across it. All five
are [in the game](#what-is-built), with the observatory above them. On 26 December the land between them was
agreed too: a city, a university town, an airport and more, [in low poly first](#the-towns).

Positions are kilometres east and north of Pad A.

| Area | Station | To the next | What is there |
| --- | --- | --- | --- |
| Academic | −1.2 E, 6.1 N | 7.9 km, 2:27 | The terrace and planning room, the green, library, lecture hall, planetarium, her own room |
| Launch | −2.2 E, −1.5 N | 4.3 km, 1:53 | Suit-up building, launch control, forecourt, rocket garden, three pads |
| Manufacturing | −6.2 E, −1.9 N | 6.3 km, 2:10 | Assembly hall, payload hall, machine shop, canteen, hangar, yard, runway |
| Airport | −11.7 E, −4.6 N | 5.1 km, 2:09 | Terminal, forecourt, apron and airliners, control tower, hangars, on the same runway |
| Trade & Recreation | −15.6 E, −4.8 N | 18.5 km, 3:52 | Square, market, exhibition hall, café, harbour, lighthouse, beach |
| Research | −7.7 E, 10.3 N | 9.9 km, 3:05 | Field lab, instrument shop, ground station, pine court, cable car |
| The observatory | −12.3 E, 10.4 N, 1,800 m up | | The dome and its telescope, a refuge with a stove, a lookout, by cable car from Research |

The loop runs in that order and back to Academic, at 1.5 m/s², up to 505 km/h and the
curve limits of a real maglev.

These are places for people: every room has somewhere to sit, a view, a way to find
one's way, and something that shows it was in use this morning.

Rules any change should keep:

- Launches leave eastward over open sea, clear of every area.
- Stations and track stay outside the ground cleared for a launch, 1.83 km from
  the big pads and 0.82 km from Falcon 9's.
- The terrace is 5.5 km or more from the nearest pad, and the near tower does
  not hide one.
- The observatory is 15 km or more from Trade, the brightest area.
- Everything is within some three minutes' walk of its station.
- Manufacturing lies on the bay side of the track, where the assembly hall's doors open
  on the rocket road.
- Rockets reach the pad on their own slow road. The maglev climbs 4% at most, so
  a cable car goes to the summit.

It is an invented island at Kennedy's latitude, 28.6° N 68° W. Spaceflight keeps
Kennedy and Starbase. The tower 430 m from the terrace is for training. A
Saturn V on Pad A, 6.1 km away, stands about 1° tall in her view.

### What is built

The planning room has a back door. Behind it a green with an armillary sphere runs
260 m to the Academic station, where a train always waits. From there it goes to any of
the other five. Once round is 52 km and about sixteen minutes.

| Where | Key | Effect |
| --- | --- | --- |
| In the docked car | V, then E or T | Pick another stop. Leave for it, or go straight there |
| Under way | E, V, T | Sit by the window, look from outside, skip the rest |
| Research: the cable car | E, V, T | Up to the observatory or down, as in the train |
| A bench, a chair, a picnic table | E | Sit down, and get up |
| A car, a van or a minibus, on the campus or parked in a town | E | [Get in and drive](#cars) |
| A tram at its stop | walk in, E, T | [Ride it](#the-trams), or go straight to the next stop |
| In a tram | E by a seat, V | Sit down and get up; look from outside, and from inside again |
| Anywhere on the island | M | Open or shut [the map](#the-map) |
| Anywhere outside | N | Choose [the hour and the weather](#the-hour-and-the-weather) |
| Launch: suit-up | E | Pressure suit and helmet on, or off |
| Launch: control | E, then V | The camera at each pad in turn |
| Launch: the van | V, E | Choose a pad, ride out to it. **E** beside the van there rides back |

| Part | Where |
| --- | --- |
| The map, the coast, the pads and the line | [crescent.gd](../sim/expedition/crescent.gd) |
| What any place she can walk in has: blocks, doors, floors, spots | [precinct.gd](../sim/expedition/precinct.gd) |
| The Launch area, and a pad's deck | [launch_park.gd](../sim/expedition/launch_park.gd), [pad_deck.gd](../sim/expedition/pad_deck.gd) |
| Any other area: its station, its street, its ground, and its long halls | [district.gd](../sim/expedition/district.gd), [shed.gd](../sim/expedition/shed.gd), [hall.gd](../sim/expedition/hall.gd) |
| Academic's halls | [academy.gd](../sim/expedition/academy.gd), `academy_dress`, `academy_shows` |
| Manufacturing | [works_park.gd](../sim/expedition/works_park.gd), `works_dress`, `works_boards` |
| Trade & Recreation | [harbour_park.gd](../sim/expedition/harbour_park.gd), `harbour_dress`, `harbour_boards` |
| Research and the observatory | [research_park.gd](../sim/expedition/research_park.gd), [summit_park.gd](../sim/expedition/summit_park.gd), `research_dress`, `research_sky` |
| The Airport | [air_park.gd](../sim/expedition/air_park.gd) |
| [The towns](#the-towns) and [the trams](#the-trams) | [towns.gd](../sim/expedition/towns.gd), `town_kit`, `town_view`; [trams.gd](../sim/expedition/trams.gd), `tram_view` |
| The train's car, the cable car, and one ride in either | [carriage.gd](../sim/expedition/carriage.gd), [gondola.gd](../sim/expedition/gondola.gd), [trip.gd](../sim/expedition/trip.gd) |
| Every clock, board and display | [screens.gd](../sim/expedition/screens.gd), [sheet.gd](../sim/expedition/sheet.gd) |
| Sea, coast, summit and guideway, seen from everywhere | [island.gd](../sim/expedition/island.gd) |
| The map in the corner, and of the whole island | [island_map.gd](../ui/island_map.gd), [its ground](../shaders/ui/island_map.gdshader) |

- Each place has its own metres, and `Crescent.frame` puts them on the map. Both
  stations put the docked car at the same metres, and so does the car under way.
  Changing place swaps the floor under her and moves the island, never her.
- A screen is a `Sheet`, drawn again only when what it tells has changed and only while she is
  near. What it says is worked out from what is true: the train that is due, the wind and the hour, the stage
  that is lifted that day, where the dish points. An area's own shows are its `tell` and `paint`.
- What she can sit on is a row in `Expedition.SITS`. She gets up where she can stand, or where she
  sat down from.
- A ride is where it goes and how long ago its doors began to shut. The line gives
  the rest, so a save on the train holds nothing else.
- The pads are the complexes and rockets flights use: a Saturn V, a Falcon 9 and a
  Starship. They and the Launch area are made on a worker thread while she rides, and
  nothing of them exists before the first one. Skipping waits only for the forecourt.
- `campuscheck` rides it whole and by its keys. It holds the line to its speeds, the
  car to being the same in every place, the doors to being shut before it moves, and
  the pads' distances to the ground they empty.

#### What it is made of

A finish is a name and a row of data: which tile, how it is tinted, how rough, how
worn at its edges. Blocks, `Masonry` shapes and models all say the same names, so an
oak desk and an oak floor are one material.

| Part | Where |
| --- | --- |
| The finishes, and every file they need | [finishes.gd](../sim/expedition/finishes.gd), and an area's own `FINISHES` |
| The shaders that lay them | [finish.gdshaderinc](../shaders/expedition/finish.gdshaderinc), [deck.gdshader](../shaders/expedition/deck.gdshader) for slabs and boards, [glazing.gdshader](../shaders/expedition/glazing.gdshader) for all clear glass |
| Trees, hedges, turf and what they are at a distance | [garden.gd](../sim/expedition/garden.gd) |
| The tiles and the models, made by script | [model_sources/campus](../model_sources/campus/AGENTS.md) |

- Geometry carries what the material needs. UVs are metres along each piece's grain,
  and a box's bevels share its faces' corners, so a worn edge is where the normal turns.
- A model is put down with the boxes that stop her, by `Precinct.put`, and
  `campuscheck` holds the two to each other: nothing between her shin and her brow is
  drawn without being solid, or solid without being drawn.
- A surface is drawn from its front only, so a thin one needs both. `seethrough` looks at every
  model from all round, and up at it from the ground, for a back that would show as a hole.
- Each room has a reflection probe, taken when she arrives. Only the place she is in
  keeps its probes on, because under way every other place moves each frame, and a
  probe that moves is taken again.
- Strip lamps are area lights, which throw no shadow here. `SoftShade` darkens the
  floor under her instead. What a room's walls send back is its probe's ambient light
  (`Precinct.bounce`), which costs nothing more.
- The train's two ceiling strips are no lights at all. They run the length of the car,
  so [cabin.gdshaderinc](../shaders/expedition/cabin.gdshaderinc) works out what they
  give each point from its place in the cross-section. A light there cost a sixth of
  the frame.
- A tree is a model near her, a coarser one farther off that also casts its shadow, and
  beyond that a picture taken of the model. After changing a plant, take the pictures
  again: `model_sources/campus/build.sh props scenery far`.
- What is too small to see from far off is not drawn there, and trim casts no shadow
  (`LaunchDress.THRIFT`, `Terrace.SHADY`). Shadows are what a detail costs most in.
- The station's signs and its map are drawn from the island's own coast by
  [station_signs.py](../model_sources/campus/station_signs.py).
- Ambient occlusion is on at every render quality but low, unless custom lighting
  turns it off.

`tools/campusshots.tscn` photographs fixed views of every area. With `perf=1` it also times them,
steady to some 0.03 ms, by drawing without presenting: macOS holds a presented window
to the display's rate whatever vsync says.

Not built yet: the van to the pads and the suit change are fades. The rockets on the pads cannot
be boarded, which is [the first trip](#implementation-order-and-acceptance-tests). Nobody else is
on the island. The swings, the boats and the shops' goods are to look at. Research's
wall for a light sensor's record waits for stage 3, which brings one home.

### The hour and the weather

**N** opens a panel of hours and weathers. Left alone it is dawn when an expedition begins, the day
goes on from there at its own rate, and a new spell comes every twenty minutes, which the clock alone
decides (`Skies.due`). Fair weather comes first.

| Part | Where |
| --- | --- |
| The hours, the weathers and all that follows from them | [skies.gd](../sim/expedition/skies.gd) |
| The sky's colours by day, dusk and night, and under cloud | [dawn.gdshaderinc](../shaders/expedition/dawn.gdshaderinc) |
| What rain, puddles and snow do to a surface | `soak()` in [rain.gdshaderinc](../shaders/expedition/rain.gdshaderinc) |
| How plants and cloth move | `lean()` in [wind.gdshaderinc](../shaders/expedition/wind.gdshaderinc) |

- Each splash of the rain falls at a spot of its own in the view, on whatever ground or floor is under that spot
  (`Campus.lands_at`), and stays there while a tram carries her on. From high up none is drawn.
- A finish needs nothing of its own to get wet: its shader calls `soak()`. Water gathers where the
  surface's slow pattern is low and the ground is level, joints first.
- What keeps the rain off is a map of roofs, half a metre to a texel, made from the blocks over head
  height, the rooms and `Precinct.shelters`. A roof that is only a model has to be put in `shelters`,
  or it rains through it.
- At dawn in fair weather nothing is added to any shader's result, so the place looks as it was painted.
- The nearest seven lamp posts (`Precinct.posts`) give light after dark. The rest only glow.
- After dark half the ambient light is a colour of its own, since the engine scales no light that it
  takes from the sky. The bloom takes at most `Expedition.GLINT` from a pixel: a lamp mirrored in wet
  stone is brighter than the picture's format can hold, and spread as a white disc or a black square.
- The sun is not an ephemeris. It turns about the pole of the island's latitude, from where it stood
  when the terrace was painted.

### The towns

Between the areas are some 13,900 buildings, and the grounds that go with them. They are outsides with rooms painted behind
their windows; she can go into the Airport's terminal, the museum's hall of rockets, the market and the colleges' courts.
From the terminal each gate opens on its air bridge, which climbs one in ten from the hall's floor to an airliner's door, with a stair
for the crew down to the apron. The airliners' own doors stay shut, and a bridge with no airliner at it ends in a shutter.
`AirPark.RISES` is how high a bridge's floor is, and `air_props.py` builds the model to the same numbers.

| Where | What |
| --- | --- |
| Round Trade | Old town (shophouses over arcades), Quayside, Downtown (glass and stone towers), Southbeach and Northbeach (terraces and houses by the sea), Eastside and the hospital |
| North of the terrace | The University (quads and a bell tower), its colleges, North Shore and East Shore |
| Research | A campus of low timber and glass |
| The island's middle | The museum of spaceflight by the lake, a Moon yard and a Mars yard, and the villages Baywick, Northwick, Westwick and Southwick, with farms |
| Power | A nuclear station on the west coast, a wind farm north of it, and a field of solar panels |

| Part | Where |
| --- | --- |
| Where each quarter is, its streets, and what stands on each plot | [towns.gd](../sim/expedition/towns.gd) |
| The buildings, as flat walls with their solids and their plain boxes | `sim/expedition/town_{homes,centre,college,sights,works,street}.gd`, on [town_kit.gd](../sim/expedition/town_kit.gd) |
| The same near by, as models | `model_sources/campus/town_*.py`, on [town_kit.py](../model_sources/campus/town_kit.py) |
| How a quarter is drawn, near and far | [town_view.gd](../sim/expedition/town_view.gd) |
| Windows, doors, brick, tiles and lit rooms, worked out per pixel | [town.gdshader](../shaders/expedition/town.gdshader) |
| Streets, pavements, squares and lawns, painted on the ground | [town.gdshaderinc](../shaders/expedition/town.gdshaderinc) |

- A quarter is a grid (`Towns.Quarter`), and a street, a plot, a tree or a lamp follows from it. What is drawn, what
  stops her, what the map shows and what cars steer round all ask `Towns`, so none can differ.
- A plot is left empty where a road, a tramway, the line, water or a slope would meet the building.
- A building is one mesh for all of its kind. The paint, the lit windows and the roof are the instance's own numbers.
- A tile of 230 m goes from its buildings to one plain box for each part of them as a whole, at 420 m or a little more, and a
  box keeps its building's paint and roof. What is 85 m wide or more, as at the University, stays whole to 2.6 km. A tile that comes
  to its distance goes over in 0.7 s, dot by dot (`TownView._turn_over`), so no roof changes at a stroke. The trees within 80 m of the eye are models, one set that is filled anew
  as she goes; the rest are cards.
- After dark homes light first and go out one by one, offices mostly go dark by ten, and the tall towers keep only their
  dim red beacons, for the observatory's sake. `Skies.at_home` and `Skies.at_work` give the shares by the hour.
- The power station stands by the sea that cools it, 3.8 km from the nearest farmhouse, 4.8 km from the nearest street and
  3.0 km from the maglev.
- Within some 95 m of the eye a building is a model of its own, made in Blender from `model_sources/campus/town_*.py`, with
  every window, door and gutter in it, and within 26 m that model in full. `TownView` puts the plain one away meanwhile. How
  far both reach follows the graphics detail. See [a town's building](../model_sources/campus/AGENTS.md#a-towns-building).
- A pane near by looks into a room: one of sixteen pictures of a shop, a home, an office or a hall, set back behind the glass
  so that it shifts as she passes. The rooms have no geometry, and the shop's sign says what its window shows.
- A building stands with its front level with the street, no end of it more than a step deep. The University, Research, the
  museum and the power station lie on ground that `island.py` makes level; the heights are 64 m apart, so no single plot can be.
- Rain asks what is over her head. In an area that is its roofs, and in a town `Campus.shelter` draws those within 48 m of
  her again as she goes: a shape's `hoods` over 1.9 m and the tram stops' shelters.
- The museum's rockets are to scale and painted after photographs, which
  [the models' notes](../model_sources/campus/AGENTS.md#a-towns-building) name. The Falcon 9's soot is the one pattern still drawn from
  general knowledge.
- What stands about a street (`TownStreet.about`), such as a bench or a parked car, is drawn only near by but stops her always.
  A parked car is also one [she can drive](#cars).
- `campuscheck` with `part=town` holds the streets, plots, solids and heights to each other, and `part=near` the near models
  alone to the plain ones, to what stops her and to their budgets.

### The trams

Five lines run by the clock with no driver: City (a loop from Trade), Airport link, North, Lake and Yards. A tram comes
at least every five and a half minutes, stands 20 s at each platform and opens its doors.

- Where a tram is follows from the expedition's clock alone (`Trams.Line.at`), so a save holds nothing of them. Made
  aboard one, it has her on the platform of the next stop.
- She walks in and out through the doors. Aboard she is in the car's own metres, as in the train. **E** by a seat sits her down
  by the window, and **V** looks at the tram from outside, where the mouse turns the view and the wheel brings it nearer.
- A tram is three sections, hinged over its two inner bogies' ends with bellows between them, so it goes round a bend as its
  rails do: `Trams.Line.parts` gives each section's place, and every wheel stays within 0.8 m of its track's middle. The two tracks
  stand further apart in a bend, where the ends of two trams would touch.
- Tracks climb 6.2% at most, on banks where the country is steeper, and cross roads on the level. **They do not give way
  to cars**: a tram is a wall that moves, so a car is stopped by it.
- `campuscheck` with `part=tram` rides them, sits down in one, and holds every platform to its doors and every section to its track.

### The shore

Swell breaks on the coasts that face open sea, runs up the sand and drains back. The bay and the lakes stay calm.

- How open each stretch of water is to the swell is baked with the country's heights (`island.py`), from the sea room
  between west and north-east. `sea.gdshader` moves the water by it within 120 m of the eye, and further off only paints the
  breakers. The wind makes them higher.
- The same number makes a shore sand, where it is flat. A sheltered one is shingle.

### Off the paths

She may leave the paving anywhere but at the summit, and an area altogether.

- What she stands on there is the highest of what is drawn: the country's 64 m facets, the finer ground of an
  area or of the terrace's shore, and the roads with their verges and banks. `Campus.ground_at` answers for the
  island's metres and `Precinct.land_at` for a place's; `campuscheck` with `part=ground` holds both to the triangles.
- The road is laid clear of the facets (`Roads`), which stand up to 0.6 m over the smooth height they were made from.
- `Precinct.roam` stops her at the water's edge, at trunks and at the line's cutting, and slides her along whichever
  it is. Her boots tilt to the slope up to 22°.
- She climbs no more than 62%, 32°, judged over the next 0.4 m, and goes down 96%, 44°. Uphill her steps shorten from
  20% on. Before what is too steep `Precinct.willing` turns her along it, or else she stands facing it: she never treads
  on the spot, there or before a wall or a tree (`Precinct.room`).
- Every tree is as solid as it looks, stands on the ground that is drawn, and keeps off the roads and the paving
  (`Roads.clear`). None grows where the ground is steeper than 55%. Whatever plants trees gives their trunks to the
  node's `trunks`, which stop her and the cars.
- 66 m inside an area's edge she goes over to the open country, and 72 m inside it back. `Motion.recast` puts the
  whole stance into the other metres, so nothing of a stride is lost.
- She runs at 5.6 m/s outdoors and 3.05 m/s in a building or a train.

### The cable car

It goes from Research to the observatory, 4.7 km and 1,755 m up, in seven minutes.
[Crescent.Lift](../sim/expedition/crescent.gd) is the line: its ropes sag between three towers, bend smoothly over
them, and run level through both stations.

- There are two cabins on one haul rope, as on a real aerial tramway. One comes down as the other goes up, 6.2 m
  beside it, and they pass halfway. `Campus.hoist` moves both.
- A cabin hangs upright from a pin. The carriage over the pin turns to the rope's slope where it is
  (`Lift.pitch`).
- The haul rope goes round a wheel in each station, which turns as fast as the cabin travels. With no ride on it
  creeps at 1.6 m/s, so that whoever waits sees it run.
- In a station the cabins hang in a bay 1.5 m deep, with rails round it but for the way in, and a cabin's floor is
  level with the boards. `Gondola.deck` leaves the bay out of the paving, and `District.pit` lowers the ground there.
- `campuscheck` with `part=ride` takes a cabin's whole outline along both ways, over the ground and past the towers and
  the stations.

### The map

A map 160 m across stays in the corner while she is about, turned the way the view looks. It widens with a car's
speed and on the train. **M** opens the whole island, north up: drag to move it, scroll to zoom, **M** or Esc to shut it.
It shows and does not move her. Its ground is shaded from the heights she walks on, its buildings are the
roofs that keep the rain off and the towns' own plots, and its trams are where they are now, so none is drawn a second time by hand. Only the names (`IslandMap.NAMES`) are.

### The people

Trade is the first place with people: some fifty about the promenade, the square, the market and the pier at midday, more
than half of them in twos and threes, a third as many in the rain and hardly anybody at night. They walk, sit, lean on the
rail, talk by turns, look at their phones and drink at the tables, and come and go by the station, the boat, the halls'
doors and the path north. They are adults of every age, and nobody has a name or a line to say yet.

| Part | Where |
| --- | --- |
| Heads, hair and clothes, made by script | [model_sources/people](../model_sources/people/build.py) into `assets/people/people.glb` |
| What they do, frame by frame, as one picture | [moves.gd](../sim/expedition/people/moves.gd), drawn by [bake.gd](../tools/people/bake.gd) with the explorer's own walk and joints |
| Who somebody is, and their one mesh | [folk.gd](../sim/expedition/people/folk.gd) |
| Where one can sit, lean and talk at a place, and the ways between | [haunts.gd](../sim/expedition/people/haunts.gd), and [harbour_folk.gd](../sim/expedition/people/harbour_folk.gd) for what is Trade's own |
| A day: who comes when, and what they do at any second of it | [rounds.gd](../sim/expedition/people/rounds.gd) |
| Their bodies, and what she and her car have to do with them | [crowd.gd](../sim/expedition/people/crowd.gd) |

- A day follows from its number, the weather and the place alone. `Rounds.at` says where somebody is at a second without
  the seconds before it, so nothing of them is saved and a jump of the clock costs nothing. Whatever is booked is booked
  once: no two ever want one seat.
- Only what she causes is decided as it happens: a look, a step aside, a wait of four seconds before they give up and go
  home, and the way back from a car. It fades again, and they are where their day has them. When it begins to rain
  those of the dry day go home and those of the wet one, who keep under roofs, come in.
- The seats, tables, rails and walls are read off the place's own `props`, `solids` and `shelters`. A bench that is moved
  takes its sitters with it. `HarbourFolk` adds only what cannot be read: where one may walk, stand talking and come from.
- They are in `Precinct.movers` for her and in `Motorpool.people` for the car she drives, which brakes for them by itself
  (`Motorcar.wary`). Doors open for them (`Precinct.callers`), and a seat somebody has is not offered to her.
- Nobody is seen to appear or vanish: who is due waits until she looks elsewhere, and so does who is gone.
- There is no skeleton for each. `folk.gdshaderinc` reads the joints from the picture, two rows of it for a change from
  one thing to another, so a person costs a mesh, some thirty numbers and 7 µs of script. Fifty of them take under a quarter of
  a millisecond to draw at medium detail on an M5.
- `peoplecheck` walks a dry day and a wet one through (`part=day`), stands in their way and sits beside them
  (`part=meet`), and drives at them and has it rain (`part=wheel`).
- For another place: a plan like `HarbourFolk.plan()` and a row in `Crowd.PLACES`.

### Cars

The car parks have a small electric car in most bays, and a minibus waits at each stop. The hatchbacks, vans and town cars
that stand along the towns' streets, some 7,500, can be driven too. **E** at the
driver's door gets in, and out again once it stands still. W, A, S and D drive, C or Space is the handbrake, V
changes the view, and T puts it back on the road.

| Part | Where |
| --- | --- |
| How they drive | [motorcar.gd](../sim/expedition/motorcar.gd) |
| Which stand where, what stops them, what they are saved as | [motorpool.gd](../sim/expedition/motorpool.gd) |
| Which are parked in the towns | `TownStreet.about`, and `Towns.parked` |
| The open country she can get out into | [wayside.gd](../sim/expedition/wayside.gd) |
| Her at the wheel, and how one is drawn | [driver.gd](../sim/expedition/driver.gd), [motor_rig.gd](../sim/expedition/motor_rig.gd) |

- The body stands on four springs, so braking loads the front tyres and a bend the outer ones. Each
  tyre has its load times its grip to spend on driving, braking and cornering together. Wet, grass and
  snow take grip away.
- Each kind (`Motorcar.KINDS`) drives as it is built:

  | | Mass | 0 to 50 km/h | Top speed | Turns in | Its character |
  | --- | --- | --- | --- | --- | --- |
  | Runabout | 1,180 kg | 3.8 s | 119 km/h | 7.6 m | The even one |
  | Hatchback | 1,040 kg | 3.1 s | 140 km/h | 8.0 m | Low and stiff, pulled by its front wheels, quick to answer |
  | Town car | 760 kg | 5.0 s | 83 km/h | 4.8 m | Two seats and a short wheelbase: it turns within a lane or two, and bobs |
  | Van | 1,620 kg | 5.8 s | 101 km/h | 7.6 m | Tall and soft: it leans, answers slowly and pushes wide |
  | Minibus | 6,400 kg | 7.6 s | 86 km/h | 9.9 m | Heavy, with a long way to stop |

- A town draws its parked cars itself while she is far from them. One she comes within 12 m of on foot is taken over from it as a
  `Motorcar` (`Motorpool.lend`), in the same place and colour, and given back when she is 18 m off and has left it alone. `Towns.missing`
  names those that are away, for what is drawn and for what stops her.
- The three are the runabout with other lines round the same seat, wheel and dash
  ([their models](../model_sources/campus/AGENTS.md#the-cars)), so one `Driver.SEATS` row fits her in all of them.
- A key asks for no more lock than the tyres can use at that speed. The handbrake locks the rear
  wheels, which is how to slide it.
- Her hands stay on the rim, with the wrist in line with the forearm: `Driver.SEATS` holds where each wheel stands,
  which has to be where Blender builds it (`motor_props.py`) and within her reach.
- It is stopped by what stops her (`Precinct.shove`), and by trunks, the line's piers, bridge
  parapets, other cars and the sea. Nothing may be driven onto the track.
- Off the road it keeps going, with less grip and more drag. All four wheels drive, and every kind pulls away up the
  road's own 36% bank on dry grass, so what has rolled off can come back. The guideway is a wall where it runs low,
  and so is the stone foot of a launch pad, where a rocket road ends.
- She is in an area while the car is on that area's ground, and in open country between them, whose
  metres are begun again every 600 m. The next area is made when the car is nearer to it than to the last.
- A save holds only the cars that have been moved, 64 at most: past that the one furthest off goes back to where it was found.

### How far off it keeps its detail

Settings › Render › Island view distance: Near, Standard or Far, or Auto, by the rendering quality (`main.set_island_view`,
`Campus.set_reach`). It moves where buildings become boxes, how far trees and lamps are drawn, and where an area becomes an
outline, and the reach of the towns' near models with it. Measured on 26 December 2026 on one Apple GPU at 1600 × 900, medium quality,
with `campusshots lod=1 perf=1`, over the roofs of the Old town, before the near models:

| Drawn how | Frame, ms | Triangles |
| --- | --- | --- |
| As it is (Standard) | 2.41 | 582 k |
| No towns at all | 2.16 | 423 k |
| Near, half as far | 2.29 | 530 k |
| Far, twice as far | 2.78 | 735 k |
| Every building whole, however far | 3.13 | 949 k |
| Every area whole, however far | 3.67 | 1,274 k |

- Plain boxes far off save the most: 0.6 to 1.0 ms of a frame. Areas as outlines save up to 1.3 ms.
- Leaving out what is behind the haze saves nothing that can be measured, nor does a calm sea, so neither is a setting.
- The near models cost most down in a street, and nothing from a roof. With them, and what of a frame they are:

  | Frame, ms | Low | Medium | High | Ultra |
  | --- | --- | --- | --- | --- |
  | Old town's street | 2.07 (0.87) | 4.46 (1.60) | 5.99 (2.01) | 11.31 (2.75) |
  | A terrace in Southbeach | 2.14 (0.67) | 4.57 (1.20) | 6.39 (1.72) | 13.66 (3.02) |
  | Among the market's stalls | 1.79 (0.73) | 3.82 (1.29) | 5.33 (1.71) | 10.28 (2.66) |
  | A college | 2.81 (0.44) | 5.07 (0.80) | 6.61 (0.98) | 11.93 (1.40) |

- All of it is built on a worker thread in some six seconds, after she can already walk about. No frame waits more than
  10 ms for it, and none for the towns more than 2. The towns and trams hold some 120 MB, and 30 of the graphics card's besides
  the 77 of their four sheets.

## Stage 1: the lead and the walk

The title's choices sit on a ring. The one in the middle is selected: arrows,
the wheel or a drag turn the ring, and Enter or a click takes the choice at the
front. While **Expedition** is there the reel stays on her, standing with her
helmet held against her right hip. **New expedition** brings the camera round
behind her and hands over. **Resume** opens the latest save.

| Default key | Effect |
| --- | --- |
| W A S D, Shift, C, Space | Walk, run (faster outdoors), crouch, jump. Drag to look round, scroll to come closer |
| E | Use what the prompt names: the locker, the planning table, the shuttle |
| V | In the seat, look through her eyes or see the cabin |

The keys are the "On foot" group in Settings › Controls. Space pauses everywhere else, but not here: Esc stops the
island for as long as Settings is open. On the Moon a jump is as high as at home and lasts 1.7 s; aboard the lander
Space still pauses.

| Part | Where |
| --- | --- |
| The mode: camera, errands, what a save holds | [expedition.gd](../sim/expedition/expedition.gd) |
| The place she can stand on, as one list of blocks | [terrace.gd](../sim/expedition/terrace.gd) |
| The same blocks drawn, with the sky, observatory and tower | [campus.gd](../sim/expedition/campus.gd) |
| Her: mesh, wardrobe, rig and motion | [explorer.gd](../sim/character/explorer.gd) |
| Her seated pose | [sitting.gd](../sim/character/sitting.gd) |
| Part ids, palettes and shape weights, with a version | [appearance.gd](../sim/character/appearance.gd) |

- Drawing and collision read the same block list, so a wall cannot be in one
  and missing from the other. Everything is in metres in the model view. The
  orrery holds still behind it and none of it exists in other modes.
- The planning table shows the Solar System as it stands on the stage, from the
  bodies' own positions. Picking a target there is stage 3.
- The seat, stick, pedals and armrests come from `interior.seat` of the shuttle
  in [vehicles.gd](../sim/flight/vehicles.gd). Blender, the procedural cabin and
  her seated pose all read it. The eye point moved down 69 mm, because a helmet
  did not fit under the canopy frame.
- `seatcheck` measures the fit against the cabin's own triangles in every
  outfit. Her eyes are within 12 mm of the eye point, both hands on their
  controls, the knees bent 84° and at most 1.7 mm of boot in anything hard.
- `expeditioncheck` plays it by its keys: title, walk, locker, table, seat,
  save, quit and load. It also runs her into walls from sixty places and refuses
  damaged saves.

Not built yet: she boards through a fade, not a hatch and a cabin walk. The
throttle quadrant is past her reach without leaning. The locker is a recess with
nothing hanging in it. Nobody else is at the spaceport. The title still opens
without the "press any key" page.

## Stage 2: the lander, kept

At the planning table press **V** to begin at a Lunar Module that is already down
on the Aristarchus plateau, late in the lunar afternoon. Flying there is stage 3.

| Default key | Effect |
| --- | --- |
| E, aboard | Step out at the foot of the ladder, in the pressure suit |
| E, outside | Take a light sensor from the pallet, set it down, or climb back in |
| T, aboard | Let time pass, an hour each second. Again to stop |
| O | Look at another world on the map. **Back to the expedition** returns |

Walk 6 m or more from the lander to set a sensor down. It writes down the
sunlight on a level plate every half hour, and stops reading when a ridge or the
lander hides the Sun. Stand by it to see its record. At this site the first one
goes dark after about a day, with the Sun still 5.5° up: the hills in the west
end its day before the horizon does.

### Who owns what

| Owner | Has |
| --- | --- |
| [Spaceflight](../sim/flight/spaceflight.gd) | The craft, its clock and the ground it stands on, as in any landing |
| [Moonwalk](../sim/expedition/moonwalk.gd) | Her body, the keys and the camera while she is there |
| [Expedition](../sim/expedition/expedition.gd) | What is saved, and `held`: the whole expedition while another mode has the stage |

Leaving the mode for the map, a sandbox, the Observatory or a lesson puts the
expedition in `held` through the same capture a save uses, and coming back loads it
through the same validation. So a preview cannot change it, its clock does not run,
and a save made meanwhile is hers. Quitting to the title lets it go; save first.

| Part | Where |
| --- | --- |
| The surveyed ground she walks on: the triangles the flight draws and lands on | [regolith.gd](../sim/expedition/regolith.gd) |
| The sensor and its record; the hills round a point | [light_sensor.gd](../sim/expedition/light_sensor.gd), [skyline.gd](../sim/expedition/skyline.gd) |
| Her footprints, relit as relief | [footprints.gd](../sim/expedition/footprints.gd), [bootprint.gdshader](../shaders/surface/bootprint.gdshader) |
| Something carried upright in her hand | [burden.gd](../sim/character/burden.gd) |

- Her stride slows with the root of gravity, wholly in a lope and by half in a walk
  ([Alexander 1984](https://doi.org/10.1177/027836498400300205) on equal Froude
  numbers). A walk is 0.99 m/s and a lope 1.40, against 1.70 and 3.05 at home.
- She may go 1.5 km from the lander.
- A landed craft on a tidally locked moon now turns with the ground under it. See
  [how a flight turns its bodies](physics/flight.md#the-parents-figure).
- A hill's shade falls on the ground in the ground's own shader, which nothing else
  sees. A wall that only casts a shadow carries it up the lander.
- The camera keeps 28 cm off the lander's hull, legs and braces, so a leg between it
  and her brings it in. `Regolith.clearance` has their outline, and `mooncheck` holds
  that outline to the lander as drawn.
- `mooncheck` plays it by its keys: the table, out, forty-eight runs into the
  craft, a sensor carried and set down, a save loaded back to the bit, a look at
  Mars and at a sandbox, a day of readings to sunset, and back aboard the same craft.

Not built yet: she steps out and climbs in through a fade, not down the ladder.
A sensor set down cannot be picked up again. The lander does not fly on from here.
Its records are read on the spot; taking them home to choose a second site is
stage 3.
