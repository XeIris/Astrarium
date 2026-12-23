# 29 May 1919: weighing light

What `sim/events/eclipse1919/` computes. The source is Dyson, Eddington & Davidson 1920, *A
Determination of the Deflection of Light by the Sun's Gravitational Field*, Phil. Trans. R. Soc. A
220, 291, with its errata, read as the Internet Archive's scanned text. Harvey 1979 is *(digest)*:
read in later reviews. *(estimate)* is ours. The clock's zero is the start of totality at Sobral,
11:58:17 UT. Check: `tools/eclipse1919check.gd`. The eclipse itself is in [eclipses.md](eclipses.md).

## The question

A star beside the Sun is seen a little farther from it than it is. Newton's gravity acting on light as on
a stone gives 0.87″ at the limb; general relativity gives 1.75″. Both fall as 1/r. The
stars can be seen beside the Sun only in a total eclipse, and on 29 May the Sun stands in front of
the Hyades, the best field of bright stars it ever crosses.

## The camps

| | Sobral, Brazil | Roça Sundy, Príncipe |
|---|---|---|
| Observers | Crommelin, Davidson | Eddington, Cottingham |
| Totality, paper | 11:58:18, 5 min 13 s | 14:13:05 to 14:18:07 |
| Totality, here | 11:58:17, 5 min 13 s | 14:13:16, 5 min 4 s |
| Cameras | 13-inch astrographic (Greenwich) stopped to 8, f 3.43 m; 4-inch, f 19 ft | 13-inch astrographic (Oxford) stopped to 8 |
| Mirror | coelostats of 16 and 8 inches | coelostat of 16 inches |
| Plates | 19 and 8 | 16 |
| Weather | cleared a minute before, thin cloud for about a minute halfway | storm that morning, cloud thinning in the last third |

The models are ours, sized from the paper where it gives a size. The huts, the grandstand, the
plantation house, the ground and the trees are *(estimate)*, and both cards say the ground is
reconstructed. A coelostat sends light level only towards one azimuth for a given declination, cos A =
−sin δ / cos φ; the tubes point there, 111.6° at Sobral and 248.4° on Príncipe, for the morning and
the afternoon Sun.

The cloud is drawn afresh each run round what the paper tells: when it parts, how thick it is, when it
thins. Exposures follow the paper's list, by the second where it has them. Where it gives only a
count (the astrographic at Sobral) they are spread evenly.

## The plates

`EclPlate` puts each catalogue star where the Sun's gravity, the Earth's motion and the air send it
at the middle of the exposure ([how](eclipses.md#the-stars-beside-the-sun)), then lets the camera turn, stretch
and shift everything a little, as every camera does.

Density follows a curve with a toe: below the foot it grows as light to the power 1.8. No curve
for these plates is in the paper. The foot (330 photons/µm²) and the toe were set so that the 4-inch
catches just the seven stars it caught: 2, 3, 4, 5, 6, 10 and 11. The astrographic then gets 7 to 12
of the thirteen, as in 1919. *(estimate)* for the rest:

| | |
|---|---|
| Shimmer | 1.3 θ^¼ T^−½ ″ between stars (Lindegren 1980, *from memory*), 0.09″ in 28 s |
| Emulsion's shift, wire's setting | 1.5 and 2 µm on each axis |
| Star images | 3.6″ and 4.0″ wide; 9″ through the warped mirror |
| Camera's scale from May to July | 1.0 to 2.0 × 10⁻⁴ (1σ) |

At Sobral the Sun warmed the 16-inch mirror out of shape, and its stars came out blurred and its scale
changed. The paper says so; how much, and that a shade would have saved it, is ours. Keeping
it in the shade is the one thing a player can do that they did not.

The comparison plates show the same stars without the Sun: at Sobral from 10 to 18 July before
dawn, for Príncipe at Oxford in January. For Príncipe the paper took the scale from plates of another field, taken at both
places; here that is a number with an error of 2 × 10⁻⁵, and one plate strays from its camera's scale by as much
*(both estimates, set so that two plates give about the paper's own error)*.

## The reduction

`EclFit` solves the paper's own equations. For every star, with x and y in units of 50′,

    Dx = a x + b y + c + α Eₓ      Dy = d x + e y + f + α E_y

where E falls as 1/r from the Sun's centre. Six numbers are the camera's, α is gravity's, and four stars
are the least that will do. Refraction and aberration are computed and taken off first, as the paper
does. With the scale held only a shift, a turn and α are left, which is how two plates of five stars can say
anything.

The stretch is the danger. It moves stars out in proportion to r, gravity in proportion to 1/r, and a
few stars at like distances cannot tell them apart. That is why the astrographic plates gave 0.93″ with the scale free
and 1.52″ with it held.

Two things show the result is not put in by hand:

- The check plays the whole event, unattended, in this world and in one where light bends by half. In that one the
  answer is half:

| camera | bending in that world | campaigns | mean | scatter of one campaign | of the error it quotes |
|---|---|---|---|---|---|
| 4-inch, Sobral | 1.751″ | 300 | 1.730″ ± 0.012″ | 0.21″ | 0.99 |
| 4-inch, Sobral | 0.876″ | 300 | 0.859″ ± 0.012″ | 0.21″ | 1.00 |
| Astrographic, Príncipe | 1.751″ | 299 | 1.661″ ± 0.036″ | 0.63″ | 1.00 |
| Astrographic, Príncipe | 0.876″ | 299 | 0.807″ ± 0.038″ | 0.66″ | 1.04 |
| Astrographic, Sobral, mirror shaded | 1.751″ | 300 | 1.748″ ± 0.014″ | 0.24″ | 1.31 |
| Astrographic, Sobral, mirror warmed | 1.751″ | 472 | 1.799″ ± 0.054″ | 1.18″ | 2.46 |

  The two worlds share their seeds, so their small offsets are one and not two. 472 campaigns on other seeds gave 1.746″ ± 0.011″
  and 1.783″ ± 0.032″ for the first and third rows.

- The errors quoted are the errors made, to within a third, for all but the warmed mirror. One reading's scatter is judged from
  all of a camera's plates, and a held scale adds its own uncertainty: 10⁻⁵ of scale moves a Príncipe answer by 0.1″.

The warmed mirror is the exception, and has to be. It bends every plate alike, so the plates agree with each other on a wrong answer,
and nothing in their scatter can say so. The event tells the player, and leaves that camera out when it
puts the plates together.

| | paper | quoted error, 1σ | measured again, 1979 *(digest)* |
|---|---|---|---|
| Sobral 4-inch | 1.98″ | 0.18″ | 1.90″ ± 0.11″ |
| Sobral astrographic | 0.93″, or 1.52″ with the scale held | | 1.55″ ± 0.34″ |
| Príncipe | 1.61″ | 0.44″ | |

The paper gives probable errors; σ is 1.4826 times one. So one run of this event, like the
real one, need not land on 1.75″. Ours scatters somewhat more than theirs at both places.

## Against the paper's numbers

- Its table of the shift expected for each star is 0.55 of its unit over r. From its star places
  and Sun, 49 of the 52 printed numbers come out to the last digit. Three do not, by up to 0.06″;
  the scanned text may be at fault.
- All thirteen stars, carried back from today's catalogues, lie within 12″ of its places. The centre it states
  for the field, 4ʰ19ᵐ30ˢ, is about 8.5 seconds of time east of the one its own star places imply.
- Its Sun at Sobral is 20″ west of ours among the stars. That is the size of aberration, and vanishes if one
  sets the Sun's apparent place among the stars' mean ones, so that may be what was done; this is
  our guess. It changes the shifts by a hundredth. At Príncipe the paper's Sun is a further 35″ to one side in x, which
  we cannot explain.

## The bent light

The *Source* view draws thirteen rays past the Sun. How far each passes from it, and the Sun's size,
are to scale. The bending is the weak field's, y″ = −(1+γ) GM b/(c² r³), multiplied by the factor
in the panel, since the real angle is about a millionth of a turn. The crests move 20 times faster than light
would at that scale. From the Earth, with the Moon in front, blue is where a star is seen and amber where it is.
