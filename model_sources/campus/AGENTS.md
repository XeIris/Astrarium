# The campus's materials and models

What the Expedition's island is made of. Everything here is generated: no photographs, scans or
downloaded assets, and nothing taken from another game.

    model_sources/campus/build.sh surfaces [name ...]     shared tiles, from surfaces.py
    model_sources/campus/build.sh maps AREA [name ...]    an area's own tiles, from AREA.py
    model_sources/campus/build.sh props AREA [name ...]   an area's models, from AREA_props.py
    model_sources/campus/build.sh town tiles|rooms|signs  what the towns are made of: town.py, town_rooms.py, town_signs.py
    python3 model_sources/campus/station_signs.py         the station's lettering and its map of the island
    python3 tools/check.py --timeout 100 --stall 50 --run --headless --path . --import   then import them

Areas and their builders: `academy`, `launch` (with `launch_pads` and `launch_yard`), `works` (Manufacturing),
`harbour` (Trade & Recreation), `research` (with the observatory), `room`, `station`, `train`, `scenery`, `motor`
(the car and the minibus), `street` (the towns' cars). Run `build.sh island` after moving an area, a road or the line in `Crescent`: it shapes
the country's heights and woods to them, and works out which shores the swell reaches. A quarter of a town
(`Towns.QUARTERS`) is levelled by its `ease`, so moving one asks for the same.

## A finish

A finish is a row of data with a name: `Finishes.SHARED` in `sim/expedition/finishes.gd`, or an area's own
`const FINISHES`. The name is what a block, a `Masonry` call and a prop's surface all say. Rows from
an area join one table, so prefix an area's own names (`car_`, `hall_`, `room_`, `suit_`) and never
redefine a shared one.

- `tint` is the colour the surface measures from a distance, in sRGB: every tile's colour averages 1.
  Real things are duller than they are remembered. White paint is about `d8d5cf`, concrete `a8a5a0`,
  oak `a27d5a`, steel `9aa0a6`; nothing painted is darker than `262a30`.
- What makes a surface read as itself is its roughness and how that varies (`gloss`, `swing`), then
  relief, then colour. A flat colour at one roughness is plastic, whatever its hue.
- `metal` is 1 or 0. Painted metal is 0 with `bare` edges.
- `bare` shows at rounded edges, which the shader finds by the normal turning there: a box needs a
  bevel, a prop needs `bevel=`.
- `map` tiles are laid in metres by the mesh's UVs, u along the piece's longest side. Wood grain and brushing
  run that way; pass `along` to `Masonry.box`, or `grain=` in the kit, where it should not.
- A finish with a shader of its own names it (`shader`). Clear glass is always `glazing`: its panes are drawn
  once, take no lamp and throw no shadow, and `Masonry` knows them by it.
- A finish laid as slabs or boards (`slab`) takes its position from the place, so blocks' joints meet.

## A prop

Anything that is not a plain wall, floor or bar is a model. `kit.py` makes them from parts in the game's own axes
and metres; `shared_props.py` is an example. Look at the real thing's construction first: what is it
made from, how is it joined, what did a hand or a boot wear? Then model that, at the thickness it would have.

- Put it down with `Precinct.put()` or `Plot.put()`, giving the boxes that stop her. Those boxes are the only
  solid thing there, so they must cover the model: `campuscheck` compares the two.
- Keep a repeated prop under about 3000 triangles, a unique one under 12000 and a cabin she sits in under 40000. Import makes coarser
  levels. A round part needs 12 sides at 3 cm, 24 at 20 cm. Put triangles where the outline is.
- Bake: `export()` shades each corner by what is near it (COLOR.r). A long part has corners only at its ends, so
  `refine()` those that another part stands on.
- A surface is drawn from its front only. `lined.py` runs on every export: it gives a back that can be seen from outside a front of its
  own, darker, and turns round a piece made inside out. `tools/seethrough.gd` holds the built models to it. A duct or a cup is made
  with its inside facing in, not left to that.
- A prop may return `(parts, options)` for `export()`. `around` are parts that shade it and are not written, such
  as the seats against a car's wall. `Part.shift` pins a part to a place on its tile, such as a picture on a sheet.
- List its id in the area's `PROPS`, which is also what loads it. A worker thread builds Launch and the pads and may
  load nothing, so every file must come through `Finishes.files()`.

## The cars

`motor_props.py` has the runabout and the minibus. `street_props.py` makes the towns' three cars out of the runabout: `having()`
changes its numbers and leaves panels out, and a `Bend` moves its lines. Neither touches the space round the driver, from the
dash to the post behind the front door, because the door, the hinge, the seat and the screens are shared. The van's box is a
body of its own.

A parked car is the same model again: `parked()` in `town_street.py` reads the built files, thins them and puts them in the
town's materials. After a change to a car, build in this order, or a parked one jumps as she walks up to it:

    model_sources/campus/build.sh props street
    model_sources/campus/build.sh town street car_a car_b car_c

Where its wheels and its box stand is said three times: `Motorcar.KINDS` (`axle`, `mid`, `aft`, `box`), `parked()` and
`TownStreet.MODELS`. `campuscheck part=drive` walks up to one of each and finds it where it stood.

## A town's building

What stands in a town is there three times. From far off it is boxes (`Shape.masses`), from some 95 m to 420 m a plain solid whose
windows the shader draws (`sim/expedition/town_*.gd`), and round the eye a model from `town_*.py` here with every window, door and
gutter in it. `town_kit.py` is what those models are made with, and its head says how finishes are written.

    model_sources/campus/build.sh town homes [name ...]     the models of town_homes.py, into assets/campus/town/

- A district is a pair of files: `sim/expedition/town_homes.gd` has the rows (`MODELS`), the plain solids and what stops her, and
  `town_homes.py` the near models of the same names. Change a shape in both, or a street jumps as she walks down it.
- `Wall(style, wide)` lays windows out by the shader's own numbers. A pane made with it has the same blind down and the same lamp on
  as the plain model's window. Keep to it wherever the plain model has painted windows.
- A pane looks into a room (`KINDS`), so a wall behind glass is never needed. One shop front is one room.
- `fine()` is what only the full model has, within 26 m: glazing bars, louvres, ironwork, knobs. What is left is drawn to 95 m, a
  hundred times over in a street, and is most of the cost. Look at the `mid` count that the builder prints.
- Budgets, full and light: a house or an office 16000 and 3300, a street thing 8000 and 1300, a building there is one of 90000 and
  26000. `campuscheck part=near` holds them, and that the model fills the plain one's box and is solid where she is stopped.
- A model throws the shadow of the next plainer one, so nothing in the light model may be missing that throws a shadow worth seeing.
- The house's own colours come from its number: `:wall`, `:accent` for doors and shutters, `:trim` for what is painted pale. A street
  of one model needs them, or it is one house forty times.
- What is seen only near by, such as a bench, has no plain solids, only `solids`, and stands where `TownStreet.about` says.
- After dark the street's glow stops a few metres up. `indoors()` marks what a great hall's own lamps reach at any height.
- `slender()` marks bars thinner than a dot of the shadow map, such as a lattice: the shader thickens their shadow with distance.
- The museum's rockets are painted after photographs on Wikimedia Commons, by eye and measured against the hull's width. Look at one
  before changing a band. Saturn V: "Apollo 13 Saturn V on pad 39A after rollout" and "The Apollo 15 Saturn V on Pad 39A". V-2: "A-4 (V-2)
  rocket replica at the Peenemünde Historical Technical Museum". Redstone: "Mercury-Redstone 4 Launch cropped", "Mercury-Redstone 3
  Launch S61-01928". Gemini-Titan: "Gemini-Titan-II launch vehicle -1 liftoff (S64-21560)". Soyuz: "Soyuz TMA-04M rocket on the launch
  pad". Ariane 5: "Ariane 5 with James Webb Space Telescope Prelaunch". Shuttle: "STS-79 rollout", "STS-134 Endeavour Rollout 4". Vostok is the
  bare grey of the 1961 launch film (russianspaceweb.com/vostok_lv.html); the white one at VDNKh was painted for show. The frost that
  whitens a fuelled rocket's tanks is left off, and so are makers' marks.

## Light

- A room is an entry in `Precinct.rooms`: it gets a reflection probe, taken once, and the light that bounces
  inside (`Campus.FILL`). Glossy things show the room and the view.
- A ceiling strip is a lamp with `long` (metres; `turned` when it runs along z), an area light. One costs about
  0.25 ms over a full screen, so one light stands for a row of strips. Glass takes none.
- Indoor strips and the panes' reflections do the work. Do not add lights to fix a finish that is too dark. A
  whole room that is too dark wants more `Precinct.bounce`, which is free.

## Cost

`tools/campusshots.tscn` photographs fixed views and times them (`perf=1`), steady to 0.03 ms. A detail
nobody sees from standing height is not worth its triangles. The most expensive things here are what the sun's
shadow draws again: turn `cast_shadow` off for anything that does not visibly cast one.
