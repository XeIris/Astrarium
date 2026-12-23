# Cosmic events

Six observed events, from 1919 to 2017, each run as an observing campaign on its own
UTC clock. Title › Cosmic events opens the archive; `mode=events event=<id>` starts one.

| Event | Clock counts from | Instruments | Physics |
|---|---|---|---|
| `eclipse1919` | totality at Sobral | a 4-inch lens and two 13-inch astrographics, on glass | [eclipse1919.md](physics/eclipse1919.md) |
| `sn1987a` | IMB's first neutrino | Kamiokande-II, IMB, Las Campanas astrograph | [sn1987a.md](physics/sn1987a.md) |
| `sl9` | fragment A's impact | Hubble WFPC2, Galileo SSI | [sl9.md](physics/sl9.md) |
| `gw150914` | the merger at Earth's centre | LIGO Hanford and Livingston | [gravitational-waves.md](physics/gravitational-waves.md) |
| `m87` | 5 April 2017 0h | eight Event Horizon Telescope stations | [vlbi.md](physics/vlbi.md) |
| `gw170817` | the merger at Earth's centre | LIGO, Virgo, Fermi GBM, Swope | [kilonova.md](physics/kilonova.md) |

## Why it is not a film

The event is physics on the clock. It happens at its published time whether or not an
instrument is pointed at it, and nothing waits for the player. What the player controls is
the observation: which station, when, for how long, through which filter, at what
threshold, over which stretch of data. Each run draws its own noise, weather and pointing
errors from a seed, so two runs of one event give different data about the same thing, and a
careless run misses it.

The player then reduces the data. A result is a value and an error computed from the frames
or traces they took, never a stored answer, and only then is the published value shown beside
it with the distance between them in standard errors. A measurement that comes out wrong
stays wrong.

What an event shows is one of three things, and the screen says which:

- **published**: a number, time, position or curve from the literature, with its source;
- **modelled**: computed here from published parameters (a waveform, a ring's expansion, a
  ray-traced image);
- **illustrative**: a shape or colour with no measurement behind it. The source view's
  caption names these.

## The parts

- `sim/events/event_catalog.gd`: the archive's rows and each run's script.
- `sim/events/cosmic_events.gd`: the mode. Owns the clock, the views and the deck.
- `sim/events/event_run.gd`: what an event implements. Read its comments first.
- `sim/events/event_view.gd`: a scene in the orrery pass in units of its own, for the source
  close up, a detector underground or a chamber. An orbit camera; `root` moves, the camera
  stays at the origin.
- `ui/events/`: the deck, the archive, the timeline, `EventConsole` (an instrument's controls)
  and `EventPlot` (its axes, curves and selections).
- `sim/observatory/site_models.gd`: the authored structures by stage name.

A run has three views. *Station* is the Observatory standing at the station's site on the
event's clock, or an `EventView` where there is no sky. *Source* is the event itself.
*Instrument* gives the console the whole frame. The console is beside the first two.

Rules for a run:

- `advance(t0, t1)` may cover any stretch, from a frame to the whole campaign: a click on the
  timeline jumps forward. Compute what happened in between; never count on frames.
  A campaign played at a watching pace and the same one jumped over must leave the same log
  (`eventscheck` compares them).
- Heavy work goes to `WorkerThreadPool` with the result adopted in `tick()`, and `finish()`
  waits for it. The main thread keeps its frame rate: a run spends under 3 ms a frame.
- Anything random comes from `rng` or a generator seeded from `seed`. The same seed gives the
  same data.
- Numbers have a source in the event's physics page. Estimates say so there and, where they
  can mislead, on screen.
- `act(action, arg)` answers the command line's `do=`, so a check or a screenshot can reach any
  state without a mouse.

## Outside the events

The instruments stay when the event is over. Each is a row in the Observatory's desk
(`Telescopes.TABLES`) and points at anything in the sky on any date. A row whose `kind` is not
"optical" or "radio" names a `backend` script that makes its frames; the contract is on
`ObservatoryInstruments.backend()`. The events' own light is registered in `Transients`, so a
telescope turned to the right place on the right date finds it without this mode.
