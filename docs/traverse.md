# Getting about at a pin: `sim/surface/traverse.gd`

Standing at a pin in Planetary exploration (or a showcase), the Showcase panel's **Vehicles** lists five vehicles.
Choosing one puts it down at the foot of the pin and gives you its controls. `SurfaceTraverse` runs that vehicle's
own physics, [`Rover`](physics/rover.md) or [`Rotorcraft`](physics/rotorcraft.md), on the site's drawn ground and in
its air, and writes nothing back. It is created when a vehicle is first chosen and freed with the visit, so a visit
nobody drives at allocates none of it (`surfacecheck`, `traversecheck`).

## What a pin offers

Every vehicle is listed, and a refused one says why. Each rule is the model's own.

| vehicle | refused where |
| --- | --- |
| LRV, Perseverance | the pin is at sea; or the springs, sized for the vehicle's own world (`design_g`), would stand past their travel here: the LRV's 5 cm at 1.62 m/s² is 30 cm on Earth, past 18 cm |
| Ingenuity, Dragonfly, the quadcopter | there is no air; or its rotors at full collective or speed cannot lift 1.1 × its weight; or its fixed-pitch rotors at idle would still lift its weight, so it could not come down; or hovering here takes more than twice the power it hovers on at home |

"Home" is where each rotorcraft was built to fly: Jezero's 0.0165 kg/m³, as NASA measured it during Ingenuity's
flights, Titan's surface, and for the quadcopter the standard atmosphere at sea level (1.225 kg/m³). A fixed-speed
rotor in thick air pays profile drag that grows with the density, so Ingenuity at Mars's 2537 rpm would need 8.6 kW in
Earth's air against its 289 W at Jezero. The factor of two (`POWER_HEADROOM`) is an estimate of a motor's headroom
over hover. Lift is found by asking the rotors for far more thrust than they can make and reading what they make at
their limits; the idle by asking for none. A fixed-pitch rotor idles at a tenth of its top speed, and in Venus's air,
about 65 kg/m³, the quadcopter's would lift 1.5 times its weight.

The air is the site's own, from the panel's readings: the pressure and temperature at the ground and the
atmosphere's molar mass and γ. A rover drives on its world's measured soil. A world with none measured drives on the
one the vehicle was built for (`Rover.soil_for`, shared with flight), and the panel says "none measured here". Earth's
is Bekker's dry sand as Wong gives it.

So on the Moon both rovers are offered and no rotorcraft; on Mars both rovers and Ingenuity; on Earth
Perseverance and the quadcopter (on land); on Titan both rovers, Dragonfly and the quadcopter. Titan's air lifts
anything with rotors, and nothing models the quadcopter's battery in its cold. The rotorcraft key (I) takes the
first rotorcraft on offer, and the quadcopter is listed last, so on Titan it takes Dragonfly.

## The controls

The keys are the Surface vehicles bindings (Settings › Controls). The console along the bottom labels them from the
live bindings, with the vehicle's state.

| | rover | rotorcraft, point and fly | rotorcraft, chase |
| --- | --- | --- | --- |
| W / S | drive, brake then reverse | fly along the aim, back | forward, back |
| A / D | steer | slide sideways | yaw |
| E / Q | | climb, descend | climb, descend |
| mouse | drag to look, scroll to zoom | the aim (captured); Tab frees the cursor | drag to look |
| C | chase, orbit, driver's seat or Mastcam | cycles the cameras | |
| , / . | time ×1, ×2, ×4 | | |
| U / I | leave the controls, or take a rover / rotorcraft | | |

**Point and fly.** The mouse turns an aim, and the camera looks along it from behind the craft. The craft yaws onto
the aim, and W flies along it: the aim's heading resolved into the craft's forward and sideways commands, and its
pitch into a climb. Inside ±4° the aim counts as level and the craft holds its height over the ground, as the real
craft do with their altimeters. W on the ground lifts the craft clear, to 1.5 m, before it goes anywhere. Its
commands are the same velocity, climb and yaw that its flight software holds in spaceflight. It turns toward the aim
at 2.5 × its top yaw rate for each radian off it, but at no more than 1.5 /s (`HEADING`): the quadcopter, quick to yaw
at 150°/s, would otherwise be asked to stop a turn faster than its propellers can, and swing past the aim. A reticle
marks the aim, and a flight-path marker shows where the craft is going. **Settings › Controls › Mouse** inverts Y, so
the nose comes up as the mouse comes toward you, as a flight stick does (`MousePrefs`, saved in `user://app.json`).

**The chase camera** tracks its vehicle exactly and swings round after a turn as a decaying angle. A drag looks round,
and after 1.5 s the camera comes back behind. It stays 0.6 m over the drawn ground, and a camera that had to rise
looks back down at the vehicle.

**Leaving.** A rover is left on its parking brake. A rotorcraft must be set down first. Either stays drawn where it
was left and can be taken again; choosing it from the list puts a fresh one down at the pin.

## The clock

At the controls, the stage's clock runs at the vehicle's rate: 1 s a second, or ×2, ×4. The vehicle advances by
exactly the time the stage accepted that frame, so pausing pauses it and the sky moves with it. Leaving the controls
gives the showcase its own clock back (a day on screen in four minutes). Perseverance's physics costs about 60 ms of
CPU per vehicle second, so ×4 is the most, as in flight; a frame steps a vehicle by at most 1 s. A parked rover is
stepped only while it settles, and a rotorcraft standing on its legs not at all.

A rover stops at the water's edge: it brakes when its front or back wheels, plus 1.5 s of travel, would reach a liquid
surface. A rotorcraft that touches down on a liquid is lost.

## Not kept

A vehicle at a pin is not saved. A save made at its controls stands at the pin ([saved games](save-format.md)).

## Checks

`tools/traversecheck.tscn` (headless) runs all of the above through the app's own path: point and fly with Ingenuity
on Mars and the quadcopter on Earth, each turning onto the aim and holding it without swinging more than 10° past.
`tools/traverseshots.tscn` draws it, windowed, for evidence, among it the quadcopter flying at an Earth pin.
`rotorcheck` holds the yaw the point-and-fly layer leans on: a rotorcraft turns at its top rate and stops when the
stick is centred ([the flight software](physics/rotorcraft.md#the-flight-software)).