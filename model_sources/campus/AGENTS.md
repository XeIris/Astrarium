# The campus's materials and models

What the Expedition's island is made of. Everything here is generated: no photographs, scans or
downloaded assets, and nothing taken from another game.

    model_sources/campus/build.sh surfaces [name ...]     shared tiles, from surfaces.py
    model_sources/campus/build.sh maps AREA [name ...]    an area's own tiles, from AREA.py
    model_sources/campus/build.sh props AREA [name ...]   an area's models, from AREA_props.py
    python3 model_sources/campus/station_signs.py         the station's lettering and its map of the island
    python3 tools/check.py --timeout 100 --stall 50 --run --headless --path . --import   then import them

Areas and their builders: `academy`, `launch` (with `launch_pads` and `launch_yard`), `works` (Manufacturing),
`harbour` (Trade & Recreation), `research` (with the observatory), `room`, `station`, `train`, `scenery`, `motor`
(the car and the minibus). Run `build.sh island` after moving an area, a road or the line in `Crescent`: it shapes
the country's heights and woods to them.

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
- A prop may return `(parts, options)` for `export()`. `around` are parts that shade it and are not written, such
  as the seats against a car's wall. `Part.shift` pins a part to a place on its tile, such as a picture on a sheet.
- List its id in the area's `PROPS`, which is also what loads it. A worker thread builds Launch and the pads and may
  load nothing, so every file must come through `Finishes.files()`.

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
