# Character art review for Expedition

13 December 2026 · Research and design recommendations for the first
[character lab](expedition.md#try-the-first-rig). The measurements below
describe that original rig. The [portrait study](#run-the-portrait-study)
is a separate Blender model and Godot scene.

**Build one head that holds up in profile, in motion and under a moving light
before adding another preset.** The lab proved that a shared skeleton can
carry two outfits. Its assembly of rings, ovals and tapered tubes is a poor
starting surface for a face or for clothing. Keep the rig as a scale reference,
the comparison cameras, the outfit switch and the foot tests. Author the
production surfaces and expression shapes in Blender. Review them in Godot.

The visual target is the adult explorer in the original terrace illustration.
Her dark bob lifts away from the nape on one side. The upper lid cuts across an
amber iris. The warm lining is visible inside an open collar. The small orbit
pin, chest patch and light caught on the visor connect her to the astronomy
of this game. Preserve those relationships when the background disappears.

## Picture desk

These are direct links to the pictures reviewed, with their source pages.
Use the images to study the choices visible in a frame. Lighting implementations
need other evidence. A character sheet assembled by a fan can show the overlap
of a coat and a glove without telling us how the developer rigged it.

| Game | Pictures and provenance | What to inspect |
| --- | --- | --- |
| Genshin Impact | [Yelan in dialogue](https://upload-os-bbs.hoyolab.com/upload/2025/08/24/182083603/639e96df0028e0d0ac31dd1245667334_8492715942219981860.webp?x-oss-process=image%2Fresize%2Cs_1000%2Fauto-orient%2C0%2Finterlace%2C1%2Fformat%2Cwebp%2Fquality%2Cq_70) ([HoYoLAB](https://www.hoyolab.com/article/40700872)) and [Jean in four views](https://cdn.donatov.blog/v6/assets/main/images/full_684d84d98825d3.51000100.webp) ([costume gallery](https://donatov.blog/post/vse-skiny-personazhey-v-genshin-impact-razlichiya-kostyumov-dostupnost-stoimost)) | Yelan's front hair hides one eye. The visible eye has a long dark upper edge and very little white above the iris. Her nose barely catches the light. Jean's cape, fitted forearm and small glove make three distinct widths. Her back has a split dark shape against bright legs. |
| Wuthering Waves | [Rover from several angles](https://pbs.twimg.com/media/GHtcRuZXEAAu3um.jpg) ([Gray Raven Radio](https://x.com/GrayRavenRadio/status/1764105480748593655)), [amber eye detail](https://multiplayer.net-cdn.it/thumbs/images/2024/12/21/wuthering-waves_jpg_1600x900_crop_q85.jpg) ([promotional coverage](https://multiplayer.it/notizie/versione-20-di-wuthering-waves-si-mostra-con-trailer-della-storia-e-gameplay.html)) and [Kuro's expression sheet](https://cdn2.unrealengine.com/wuthering-waves-img-6-1920x1080-4e425cf420f9.png?resize=1&w=1920) ([interview](https://www.unrealengine.com/developer-interviews/exploring-the-post-apocalyptic-charm-of-asg-open-worlds-in-wuthering-waves)) | Compare the quiet frontal nose to the bridge and projecting tip at the side. A bright lower iris sits underneath a large, connected dark shape. In the expression sheet, cover the mouth and follow the upper lids through the second row. The change in expression survives. |
| Honkai: Star Rail | [Stelle close-up](https://assets.st-note.com/production/uploads/images/118820599/rectangle_large_type_2_921ff8eadaa79a04edef8bea7bec0074.png?width=1280) ([published still](https://note.com/verita0312/n/n8f00a8b2cbd4)) and [layered costume sheet](https://pbs.twimg.com/media/GMHebMxX0AAW3hh.jpg) ([Dragalia Archive](https://x.com/DragaliaArchive/status/1783951496926630147)) | One broken band of reflected light relates separate clumps. A few fine marks interrupt the contour. At the hip the lining peels away from the underlayer. The eye, fastenings and boot trim repeat a small family of warm accents. |
| Arknights: Endfield | [Unmasked bob and collar](https://media.tenor.com/z5mSovaUn3wAAAAe/arknights-endfield-endministrator-penguin.png) ([frame source](https://tenor.com/view/arknights-endfield-endministrator-penguin-endministrator-endministrator-arknights-endfield-gif-14959148865907105660)), [operator screen](https://static.actugaming.net/media/2026/01/Arknights-Endfield-operateur-physique-2048x1152.jpg) ([ActuGaming](https://www.actugaming.net/operateurs-arknights-endfield-776164/)) and [full outfit art](https://images.rpgsite.net/image/da49c9a1/131418/original/Endministrators.png) ([RPG Site](https://www.rpgsite.net/news/15100-hypergryph-shares-talos-ii-awakening-trailer-character-introductions-for-arknights-endfield)) | Look at the fine fringe against the large cheek-side mass, then the ribbed knit, folded coat, stiff shoulder panel, nested cuff and polished closure under the same light. This is our closest material reference. Use the full figure for silhouette only. |

The early Rover sheet, concept art and promotional close-ups may differ from
current gameplay. The hands, jacket and hair above are observations of these
particular images. The recommendations below are for an original Astrarium
character.

## Proportion audit

The numbers are measurements of our own unposed meshes, or rough reads of the
linked pictures where marked. A *head* here measures from the top of the main
hair mass to the chin. A loose strand, an angled head, a boot heel or a tilted
camera can change the estimate. Compare straight-on views at equal height.

| Check | Current lab | First trial |
| --- | --- | --- |
| Head to body | Crown 1,731 mm, chin 1,464 mm, standing height 1,731 mm. That gives 6.48 visible heads. Excluding hair gives a much smaller 238 mm skull-to-chin measure. | Hold the overall body height. Compare with a 247 mm visible head, roughly 7 heads tall. Retest seated eye height and helmet fit. |
| Eye opening | 54 mm wide and about 25 mm high in the center, before the lash. Across both eyes, the white starts 15 mm either side of center. | Keep the halfway point at 42 mm. Try 45 mm wide first, then 17-19 mm high. Test the two changes separately. |
| Inner gap | 30 / 54 = 0.56 opening widths. The shader places the irises 40 mm off center. | Moving each end of the opening inward by 4.5 mm gives a 39 mm gap and 39 / 45 = 0.87. A second test at 21-66 mm from the face center gives 42 / 45 = 0.93 with each midpoint at 43.5 mm. Compare the gaze at rest before locking the irises. |
| Eye line | Iris center to chin is 102 mm, 38% of the visible head height. | Keep the line for the first width test. Check how the brow, cheek and chin divide the face before moving it. |
| Leg and boot | Hip pivot 900 mm, knee 470 mm and ankle 90 mm above the ground. The broadest sole band is a 130 by 264 mm ellipse. | Keep contact points while changing contour. Fit a left and right shoe around a foot form. Test standing, stairs and seated reach. |

For a rough visual cross-check, the front Rover figure on the 1200 by 900
sheet runs from about y = 12 to 620, with chin near 96. That is roughly 7.2
heads. On the 1000 by 450 Jean sheet, crown near 37, chin near 100 and sole
near 424 give about 6.1. Jean still looks resolved at that ratio. These
estimates explain why making the head smaller on its own is a weak fix.
In the Rover face inset the eye line sits roughly a third of the visible
head height above the chin. The big differences to test are lid coverage,
space between openings and the contour of the lower face.

## Why the face goes uncanny

### Nose, cheek, mouth and ear

[`portrait.gd`](../tools/character/portrait.gd) builds a continuous face grid.
`_front` adds a localized 11 mm bump and `portrait` adds a small dark curved
stroke. The smile is another stroke. At the side the stroke loses its purpose
and there is little structure between the tip, mouth and chin.

- Draw the unoccluded profile first. Give the brow a root, the bridge a
  slope, the tip a short underside and the upper lip a step back. Round the
  point of the chin and carry the underside of the jaw back toward the ear.
  Check from below as well as eye level. A tiny front indication can coexist
  with a decisive profile.
- Connect the tip and bridge to loops at the eye opening and brow. Form the
  cheek transition below the outer corner. Turn the head until the far cheek
  nearly disappears. A triangular jaw that only reads head-on fails this test.
- Give the mouth corners and opening their own loops. Test quiet breathing,
  concentration and an asymmetric smile with cheek involvement. Set the ear
  into the side plane, with a rim and inner step visible where hair tucks back.
  Keep the ear quiet in value so it supports the face.

[Facepalme Dev's face lesson](https://www.youtube.com/watch?v=sc4BBQJ0QEQ) builds the nose first,
connects the eye around 04:40, establishes the jaw near 08:19 and works through
the lips near 09:55. The topology simplification at 29:01 matters. A dense
grid is hard to edit when a few contour changes would do more.

### Eyes, gaze and blink

The white in `_eye` has a slight bow, but the iris and highlights in
[`studio.gdshader`](../tools/character/studio.gdshader) use fixed rest
coordinates. The blink moves the entire patch toward a line. The iris has
no independent target, so even detailed highlights move like print.

1. Form a shallow socket with a raised eyelid edge. Compare a curved white
   and a separate shallow, beveled iris against a simpler UV-driven iris.
   Both must disappear behind the lid. Avoid a glassy spherical bulge.
2. Shape the upper lash as a dark wedge that thins toward the inner corner.
   Break up the lower line. Carry the lid shadow across white and iris. Paint
   a chestnut upper half, honey lower pool and small off-center catchlight.
   Keep the catchlight inside the visible opening through the whole blink.
3. Aim each eye at a shared near or far target and let the lids follow a
   downward glance. Give the rig left and right blinks, lower-lid lift, brow
   compression and a subtle cheek raise. Check neutral, half and shut poses
   at 0, 30, 60 and 90 degrees. Check the narrowing of the far eye.
4. Animate the astronaut glancing from a checklist to the launch tower. Start
   the eyes before the head. The gaze should identify both targets with the
   scene sound off.

[Facepalme Dev's eye lesson](https://www.youtube.com/watch?v=DPennbffXwk) separates socket (00:41),
iris (01:25), the light spot (03:16), lid shadow (04:01) and lash (04:54).
The iris gets a larger texture allocation than the flat fills at 08:45.
[MAO's profile study](https://80.lv/articles/here-s-how-you-make-3d-characters-eyes-look-prettier-from-the-sides) offers a second approach using
additional convex surfaces with reversed normals. Try that only if the side
view still fails, and check the chosen culling mode in Godot.

## Hair that reads as a haircut

I counted the surface indices on visible meshes in the default Godot flight
look, divided by three. The hair uses **47,708 of 104,980 triangles**. This
counts submitted mesh triangles including hidden overlaps, not pixels visible
from one camera. Reproduce it from `Explorer.build()` by summing
`node.mesh.surface_get_array_index_len(0) / 3` for visible mesh children.

The `_bob` loop builds 17 major rear sweeps per side with similar sections,
randomizes lengths and tapers each one to a point. A second curtain sits
behind them. The shader puts the main reflection near one rest height.
The silhouette repeats a triangle rhythm while the top reads as a helmet.

1. Draw one shape in black from front, side and back. Set the off-center
   part, crown, temple, inward turn at the jaw and kick at the nape. Decide
   which ear and how much eyebrow must stay exposed.
2. Lay out a few broad curved panels from the part. Split them unevenly.
   Let some join a blunt edge, one wrap behind the ear and one cross the
   cheek. Vary their width, twist and overlap before adding flyaways.
3. Share shading normals across the large mass where uninterrupted light
   should travel. Paint root and overlap shadows. Give each lock a UV direction
   from root to end. Break the broad highlight at selected overlaps. Keep a
   separate narrow grazing response where the head turns into the light.
4. Watch the outer contour at player distance. Delete lines that flicker
   without changing the silhouette. Move loose ends in small groups with
   different delays. Pin the roots. Test the collar and helmet together.

[Nicolas Poppek's process](https://80.lv/articles/creating-a-2d-looking-fantasy-anime-style-character-using-an-n-gon-first-modeling-approach) starts from large flat shapes
and cuts in smaller locks. The [CGWORLD hair interview](https://cgworld.jp/flashnews/202406-kensyouen.html)
shows the distinction between constructing the fringe silhouette and
assembling the back in groups. Adapt the blockout. A game still needs
deformation loops and a clean export.

## From shoulders to boots

[`uniform.gd`](../tools/character/uniform.gd) gives both outfits largely the
same elliptical sections. The shoulder cap overlaps the sleeve, the elbow
gets repeated rings and the knee insert is an oval. The effect of inflation
is already present in the silhouette, before the shader adds its rim.

| Area | Shape and construction to try | Prove it in motion |
| --- | --- | --- |
| Neck and shoulder | Set the neck into a sloping shoulder and clavicle. Cut an open collar with a return edge and orange lining. Let the jacket pass over the shoulder into an armhole. | Turn toward the shoulder. No neck cylinder or chin intersection. |
| Sleeve and cuff | Leave a long uninterrupted upper plane. Tension lines pull toward the armpit. Compress fabric inside the elbow and gather it against the cuff. Offset the underlayer inside the opening. | Reach overhead, bend the elbow and straighten. Folds soften on the stretched side. |
| Harness, torso and back | Route flat webbing from a rear attachment, over the yoke and through a buckle with a real opening. Show contact shadows. Flatten the cloth under tension. Use one offset pocket or device. | Sit against a seat. Check where straps go behind the shoulders. Look for floating strips at a grazing angle. |
| Wrist, palm and fingers | Replace the forearm-bound oval hand with a palm wedge, arched knuckles, staggered fingertips and an opposing thumb. Add wrist and finger controls. Give gloves a back panel and thinner palm. | Hold a helmet rim and reach for one switch. Preserve gaps between fingers in silhouette. |
| Hip and leg | Keep a real waist seam and a belt with thickness. Let the fabric hang from the hip. Shift pockets to the outer thigh. Show knee direction with a shaped panel, calf taper and a small break over the boot. | Sit, take a high step and kneel. Check hip creases, front knee stretch and compression behind it. |
| Foot | Model the sole from above first. Give the big toe more room, narrow the heel and pull in the arch. Add a low toe box, rising instep, tongue, heel counter and a separately beveled rubber sole. | Compare top, side and rear. Check heel contact, weight transfer and toe-off on a stair. |

**Different jobs should yield different cuts.** The navy base jacket can end
at the high hip with a visible underlayer and a light cuff. Give the ivory
flight suit articulated sleeves, load-bearing webbing and closures that a
gloved hand could operate. Leave broad quiet areas on ribs and thigh. Reserve
fine marks for adjustment points. Distinguish both costumes at thumbnail
size with the colors removed.

Practical references include [Senzu's compression and tension folds](https://80.lv/articles/tips-on-how-to-sculpt-clothes-folds-in-zbrush),
[Manuel Sitompul on preserving large folds in topology](https://80.lv/articles/001agt-eureka-sculpting-stylized-cloth-pbr-texturing),
[SRJ's hand modeling walkthrough](https://www.youtube.com/watch?v=82RGY-aOuic) around 11:00 and 17:00,
[Bence Jancsik's separated shoe components](https://80.lv/articles/how-to-model-texture-a-pair-of-dr-martens-boots-using-blender) and
[Vladislav Vadimov's boot material masks](https://80.lv/articles/creating-realistic-tactical-boots-with-zbrush-substance-3d). Use footwear
construction and material separation from these more realistic examples.
Simplify the tread and surface noise to match the rest of the character.

## What to paint, what to light

The lab's unshaded shader uses fixed view-space light vectors. Fabric,
webbing, glove and rubber share a light response. Both metal and cloth
receive the same strong edge term. The weave is a pattern in model
coordinates. Reducing specular alone would miss the shape and lighting issues.

| Surface | Keep in the art | Let light change |
| --- | --- | --- |
| Face | Quiet base, cheek warmth, lid and lip accents | Designed cheek shadow, small nose plane, grounded under-chin shadow |
| Hair | Root depth, selected locks, dark overlap seams | Broad broken sheen following flow, fine edge only on lit strands |
| Cloth and webbing | Major folds, sewn edges, contact under straps, directional weave near camera | Broad subdued light on cloth, a narrower stripe along tight webbing |
| Metal | Dark returns and bevels that hold at a distance | Concentrated glints on the edges facing the light |
| Rubber and visor | Sole profile, tint and visor thickness | Dull rubber and a coherent environment reflection on the visor |

### Evidence behind the shading choices

- [Cai's Genshin GDC session as reported by 4Gamer](https://www.4gamer.net/games/486/G048621/20210724002/)
  describes artist-set facial masks for lighting directions. [Motomura's
  GDC presentation, pages 17-23](https://media.gdcvault.com/gdc2015/presentations/Motomura_Junya_GuiltyGearXrd.pdf#page=17) explains why small
  normal errors become large dark patches under a threshold and how to
  control the normals, shadow threshold and shade colors independently.
- [Kuro's own interview](https://www.unrealengine.com/developer-interviews/exploring-the-post-apocalyptic-charm-of-asg-open-worlds-in-wuthering-waves) discusses gradients in base color
  and masks, character-lighting control, time of day, expression blend shapes
  and corrective work at joints. [Kuro's expression sheet](https://cdn2.unrealengine.com/wuthering-waves-img-6-1920x1080-4e425cf420f9.png?resize=1&w=1920)
  is a useful example of isolating changes in a face.
- [Vertex Arcade's sponsored breakdown](https://www.youtube.com/watch?v=ikn2o6ThIxk) examines an Hsin
  model and partial textures supplied by Kuro. Watch 01:05 for normals,
  04:18 for outline weighting, 06:16 for painted detail, 08:49 for layered
  geometry and 11:45 onward for expressions and pose-specific controls.
  The presenter explicitly reconstructs some effects. The distance-field
  implementation is a hypothesis about the game. [MooaToon's written
  guide](https://mooatoon.com/en/docs/Tutorial/ControlTheShapeOfShadows) documents one way to author that effect.
- In [HoYoverse's Star Rail interview](https://www.4gamer.net/games/599/G059954/20231226029/), even the phone
  cases express individual interests. Put that level of thought into a
  worn cuff tab or instrument clip. [AUTOMATON's Endfield developer
  briefing](https://automaton-media.com/articles/reportjp/endfield-20251111-365573/) describes hand-painted material work and
  specifically the effort to convey wool. An explorer's knit, webbing and
  shell deserve similarly deliberate differences.

### Godot experiments in order

1. Author a smooth proxy over the cheeks, lips and nose in Blender. Use
   Data Transfer on face-corner normals. Compare the real and proxy normals
   under a rotating key light. Export a small GLB and confirm the chosen
   normals survive import and blinking.
2. Paint a few intentional light and shadow shapes. Start with front,
   diagonal and side in both directions. Compare interpolating masks with
   a distance-field texture encoding where the shadow boundary travels.
   Drive the lookup from the light in the head's local frame. Handle high
   sun and backlight explicitly. Keep external occlusion, such as a tower
   shadow, separate from the character's internal shading.
3. Give face, fringe, hair silhouette and clothing independent line weights.
   Test thin colored lines before a full outline pass. Prefer a painted seam
   for a flush join and actual geometry for an edge seen in profile. Check
   the result at distance for aliasing.
4. Test the same pose under neutral light, coastal sunrise, indoor overhead
   light and a hard airless-world Sun with weak fill. Lock exposure within
   each comparison. Orbit the camera, then rotate only the light. Keep the
   direction of the stage's Sun consistent. Preserve the game's existing
   [color pipeline](godot.md) when integrating the study.
5. Keep one skeleton and switch fitted outfit meshes. Hide only the body
   regions that remain covered in every supported pose. Start with a small
   set of facial shapes and corrective shoulder, elbow and knee poses. Try
   a short authored walk beside the current foot solver. Test idle, walking,
   stepping and sitting before adding cloth dynamics or ragdolls.

**First review.** Bring a neutral head without hair in front, both
three-quarter views, both profiles and a slightly low angle. Follow with
one brow change, one blink and one near-to-far glance. Show identical
frames with the bob restored. Use the original terrace portrait for likeness,
the lab for regression comparisons and the cockpit for physical scale. A
passing mesh or gait check alone says nothing about the face.

## Run the portrait study

Run [the portrait lab](../tools/portrait_lab.tscn) as the current scene in
Godot 4.7, or use the project runner from the repository root.

```sh
python3 tools/check.py --timeout 1800 --run --resolution 1120x900 res://tools/portrait_lab.tscn
```

| Control | Action |
| --- | --- |
| Left drag / wheel | Turn and tilt the bust / adjust framing |
| Right drag | Aim the eyes while holding the head still |
| V | Step through both 45° turns, their low views, low front and neutral |
| B | Hold a blink |
| P | Pause and switch between Terrace XI and the original Terrace X face |
| T | Play or stop the spoken line in close-up |
| G | Track the camera with the eyes. Right drag returns to manual gaze |
| 1 / 2 / 3 | Neutral, smile or concentration |
| 4 / 5 | One-sided smile or parted lips on Terrace XI |
| H / L | Toggle the bob and pin / cycle window light, dawn, overhead and rim |
| C | Switch between soft and cel shading without changing the pose or light |
| Space / R | Pause or resume automatic movement / restore the neutral view |
| Tab / Esc | Hide the controls / exit |

The portrait scene uses a GLB fixture beside the lab scripts under `tools/`,
outside the game export. Its editable Blender source is
[terrace.py](../tools/portrait/source/terrace.py) and
[bob.py](../tools/portrait/source/bob.py). To regenerate the GLB and save a
working Blender file, run the following with Blender on the path. Use a new
output filename to keep any manual edits made to an earlier Blender file.

```sh
blender --background --factory-startup --python-exit-code 1 --python tools/portrait/source/terrace.py -- /absolute/path/Terrace.blend
blender --background --factory-startup --python-exit-code 1 --python tools/portrait/source/finish.py
python3 tools/check.py --only portraitcheck --only wardrobecheck
```

The build was tested with Blender 5.3. Preserve the GLB import settings for
the fine facial contours. The Blender materials are modeling colors. The
[portrait shader](../shaders/character/portrait.gdshader) supplies the original
finish and hair lighting. The [face shader](../shaders/character/face.gdshader)
supplies the default iris painting, skin gradients and expression shading. The shader expects
the original part names, axes, local origin and UVs. Shape keys drive the
two lids, four gaze directions, smile and brow focus. The hair and pin are
static. This is a rigid turntable bust with a collar, independent of the
body rig. It has no speech animation or cockpit integration.

### Profile and lighting experiment

Compare the 30, 45, 60 and 90 degree views from both sides. Use H to separate
the cheek and nose contours from the framing effect of the hair.

- The profile stations set the forehead, brow socket, cheek, bridge, lips
  and chin in depth. The ear and neck move back relative to the facial plane.
  A blend of smooth envelope and local surface normals retains cheek relief.
- The eyelids wrap over a bowed white. The iris sits in front of it with a
  shallow convex surface. The shader simulates a corneal reflection and pupil
  parallax from view direction, light and gaze. Try right drag, then turn the
  head. The glint should move relative to the pupil. There is no transparent
  refracting cornea.
- The broad sweep behind the brass pin is one surface. The clasp samples the
  same guides as the hair and is lifted along the surface normal. The short
  locks and loose strands still overlap by design. Check for exposed roots,
  hard steps or scalp showing through as the head turns.
- Soft shading follows the cheek normals. Cel shading uses a directional
  threshold, a small angular nose shadow and a broken hair highlight. Both
  use the same underlying mesh, light presets, iris and expression controls.
  These are studio lights. They do not yet read the live astronomical sky.

For the comparison views, append `-- dump=/absolute/empty/directory` to the
scene command. It writes 32 numbered PNGs. The first 16 show the face alone.
The second 16 repeat the same angles, expressions and lights with hair.
Add `reel` to capture 360 frames for playback at 30 fps instead. Existing
numbered frames will be overwritten. Repeat in another directory with
`cel` after the user-argument separator to compare matching frames.
The headless test covers imported
scale, expression bindings and controls. Review the rendered frames separately
for silhouette, occlusion and shading.

## Terrace IV and the supplied FBX studies

**Watch the far eye when the head turns.** In the portrait lab, press R and
then V. The far iris should still be legible and the near eye should narrow.
Press V again to see the chin raised 22°. Toggle H and C without moving the
head. Check the same pose with the fringe removed, the light reversed and
the eyes moving. At full upward gaze, B should close the lids completely.

### What was measured

The three local Wuthering Waves reference archives each contained an FBX.
Blender 5.3 opened all three. These are third-party exports with different
scale conventions and different amounts of rig data. The findings describe
the supplied files. They cannot establish the shipping game's camera,
shaders or animation logic. The Astrarium generator has no dependency on
the archives or their geometry, maps or rigs.

| Supplied export | Inner archive | What survived import |
| --- | --- | --- |
| Changli | RAR, text FBX 7.7 | Separate face, whites, irises, lashes, brows and mouth parts. No armature or shape keys. |
| Chisa | ZIP, binary FBX 7.5 | One mesh, 375 bones, 105 shape keys beyond Basis. The ZIP also contains material parameter JSON. |
| Lynae | ZIP, binary FBX 7.4 | Separate material meshes, 405 bones, four UV layers on the face and eyes. No shape keys in the FBX. The ZIP also has a PSKX. |

To compare proportions, set the distance between the two iris bounding-box
centers to 96 units and place the origin halfway between them. Measure depth
from the iris surface at its center, positive toward the viewer. The chin is
the lowest face vertex. The nose is the most forward. Measure iris slope by
sampling 7.2 units on either side of its center along a horizontal line.
The slope column gives the depth lost per 100 units of horizontal travel.

| Neutral head | Iris slope | Eye line to chin | Chin depth | Nose depth |
| --- | ---: | ---: | ---: | ---: |
| Changli | 21.3 | 108.4 | −10.5 | 35.0 |
| Chisa | 26.2 | 105.7 | −10.1 | 32.6 |
| Lynae | 25.7 | 112.0 | −8.9 | 40.1 |
| Terrace III | 65.2 | 127.9 | +8.5 | 47.9 |
| Terrace IV | 25.5 | 112.0 | −10.8 | 32.8 |

For the second test, project the main connected face surface, whites and
irises into a 2000 × 2000 orthographic depth buffer. Hide hair and separate
decoration. Keep any lash or lid shapes joined to the main face. Approximate
Terrace's circular shader cutoff using triangle centers in UV space. Measure
the horizontal extent of visible white and iris together, relative to each
eye's own front width. These are approximate silhouette measurements. A
different cutoff, pose or treatment of the lid edges can change the last digit.

| Head | 45° near | 45° far | 60° far | 45° far with chin up 22° |
| --- | ---: | ---: | ---: | ---: |
| Changli | 95% | 52% | 29% | 48% |
| Chisa | 90% | 50% | 26% | 47% |
| Lynae | 88% | 52% | 26% | 47% |
| Terrace III | 123% | 21% | 2% | 22% |
| Terrace IV | 87% | 53% | 26% | 50% |

### What to carry into another preset

1. **Shape the eye independently.** A deeply receding outer corner adds its
   depth to the projected width on the near side and subtracts it on the far
   side. The separate ocular surface in [terrace.py](../tools/portrait/source/terrace.py)
   has gentle curvature across the pupil, a steeper turn near the outer
   corner and a slight downward tilt. The lid margin follows that surface.
   The cheek turns toward the ear farther out. The same geometry serves
   both views, with no camera-driven eye scaling.
2. **Check the whole lower face from below.** Shorten the eye-to-chin
   distance, bring the chin behind the iris plane and support the mouth
   corners with cheek volume. When the head tilts back, a lip center too far
   in front of its corners projects upward and reads as a frown. Match the
   painted nose and mouth accents to their new locations. Keep the outward
   face normals at the silhouette to avoid a second strip of light.
3. **Separate gaze, closure and lighting.** Chisa's pupil keys also move
   portions of the whites in depth. Its eye material lists parallax and
   secondary highlight controls. Its face material references a signed
   distance field and skin ramp. The facial keys include small localized
   adjustments to the chin, nose and mouth. The files do not identify the
   conditions that activate each key. Terrace retains procedural reflections,
   eyelid tracking and two studio shading styles. Both lids stop following
   vertical gaze as a blink closes. The iris keeps its aim.
4. **Compare the roots before counting strands.** Group the triangles of
   each fringe by connectivity after merging positions rounded to 0.001
   imported millimeter. Changli, Chisa and Lynae have 11, 6 and 5 connected
   pieces respectively. Their largest pieces contain 66%, 90% and 92% of
   their fringe triangles. A shared point counts as a connection, so this
   does not prove a watertight cap. Terrace IV had 50 pieces including
   fine tubes, with 15% of its fringe triangles in the largest piece.

[The headless check](../tools/portraitcheck.gd) measures the imported iris
and projects the eyelid rim at 45°. It also tests the review angles and
closing the lids while looking up. The table above uses visible surfaces
and includes occlusion. Review the full turn in Godot before accepting
changes to the fringe or cheek.


## Terrace V and the connected bob

**Keep the front drawing and the depth profile independently adjustable.**
Terrace III's eyelid curves and smaller irises give her a more relaxed
expression. The shallow ocular surface from IV keeps the far eye visible
during a turn. The two now share one mesh construction across all views.
Each opening spans 38 mm and is 12.58 mm high at its midpoint before
the lash. The iris is 18.70 mm wide. The mouth regains III's width, and
the lower face extends about 7 mm below IV's chin while retaining IV's
front-to-back relief.

| Visible eye width relative to front | 45° near | 45° far | 60° far | 45° far with chin up 22° |
| --- | ---: | ---: | ---: | ---: |
| Terrace V | 88% | 51% | 24% | 49% |

In [bob.py](../tools/portrait/source/bob.py), twelve guides define the
sweep from the part to the two temples. Adjacent locks share vertices at
the root, then taper separately. The brass pin follows the smooth surface
beneath the ridges. The UV coordinate across the sweep advances by one per
lock, keeping brush highlights aligned with the fall of the hair. A fitted
cap covers the wide upper temples. A second layer rolls the back into the
neck and shows through the gaps near the tips.

| Imported geometry | Terrace IV | Terrace V |
| --- | ---: | ---: |
| Connected pieces in the fringe | 50 | 11 |
| Fringe triangles in the largest piece | 15% | 72% |
| Fringe triangles | 38,316 | 16,698 |
| Back and inner hair triangles | 50,200 | 32,608 |

The portrait check now also measures the frontal lid heights, eye and iris
widths and the largest connected patch of fringe triangles. Inspect the
roots in both shading modes and follow the exposed ear into the rear view.
This remains a rigid styling study. Loose wisps and curls can overlap at
the temples and nape, particularly when seen from below.

## Terrace VI and the shorter jaw

Keep the frontal eyes from V. The target here is the distance from the eye
line to the chin and the rise of the jaw toward the ear. Use the same
96-unit iris spacing and the same neutral pose as the FBX study above.

| Measurement | Terrace V | Terrace VI | Three supplied heads |
| --- | ---: | ---: | ---: |
| Eye line to chin, normalized units | 121.0 | 108.9 | 105.7–112.0 |
| Half-width 80 units below the eyes | 67.3 | 52.3 | 45.6–48.2 |
| Far eye width at 45° vs. front | 51% | 51% | 50–52% |

The chin rises 9.4 mm on the actual model. The lower cheek remains a
little fuller than the references. Check the jaw with H from both sides
and below. The silhouette should turn up behind the chin and clear the
neck. The mouth, nose, ear studs and neck shadow follow the new landmarks.

Changli's side locks hold their width through a broad bend, turn back and
taper at different heights. Use that rhythm for the bob. The sides have
individual curved centerlines with a shallow oval cross section to keep
an edge in profile. Fourteen connected sections carry the back from the
crown into alternating waves at the nape. The ear on the pin side is
exposed. The opposite lock falls forward along the jaw.

Review the whole turn, including the view past the ear toward the back.
The 11-piece fringe retains the shared sweep. The fuller side curls bring
the combined fringe and back to 66,292 triangles. This is a static portrait
asset. The overlapping tips have no collision or motion rig.

## Terrace VII and the windswept crown

The terrace drawing has a high arch on the pin side and a shorter one above
the opposite temple. The two sides start at different depths along the
part. Follow the broad sweep over the pin, then look for the thinner locks
that change direction above it. Check the turn past each ear and the
silhouette against a pale background. The face and expression geometry
still match VI.

[The Blender generator](../tools/portrait/source/bob.py) keeps a continuous
base under the raised crown. The outer guides start beneath that surface.
Ray casts fit the rooted sections to the comb, then the paths blend into
free curves near the tips. The clasp follows a shallow arc and its wires
are fitted against the finished fringe. Its open center stays clear of the
surface fitting calculation.

For the upper hair, Blender estimates how much nearby hair covers each
vertex and writes the result into the first component of the second UV
set. The [studio shader](../shaders/character/portrait.gdshader) reads this
value as local shadow and varies the highlights along the locks. Keep both
UV sets through export. Rebuild the contact data after changing the guides.
The shapes suggest wind in a still pose. The locks have no motion rig, and
the contact values describe this pose only.

The fringe has 30,686 triangles, about 70% of them in the main connected
sweep. The back, lining and other locks have 62,154. The total is 92,840
hair triangles, up from 66,292 on VI. This is the close-up studio asset.
Recheck the silhouette, fine edges and contact shading if simplifying it
for the playable character.

## Terrace VIII and the nape

Keep VII's frontal portrait. In the original terrace illustration, the
longer waves meet below the crown, then separate into short curves of
different lengths at the collar. Follow the turn from behind the pin
to the opposite ear. The crossings should stay attached to the head
and the curls should reveal their depth.

In [bob.py](../tools/portrait/source/bob.py), the NAPE guides are drawn
from the rear. Their axes run right, down and toward the rear camera.
The fourth coordinate gives the lock's half-width. These guides share the
shallow oval cross section of the side curls. The contact bake extends
down the outer back surface, leaving the lining at the cheeks alone.

Compare the two frontal views under window light with VII. The neutral
and 19° downward-tilted 960 × 960 renders matched pixel for pixel. The
other 20 mesh parts retained their vertex positions and shape keys.
This version uses 106,300 hair triangles, including the 30,686 in the
fringe. It is still a rigid portrait model with overlapping layers.

## Terrace IX and the standing fit

Run [the wardrobe lab](../tools/wardrobe_lab.tscn) as the current scene.
This study reuses the Terrace VIII head, expressions and lighting. The
portrait's cropped neck and collar are hidden. The new neck, clothes and
footwear come from [wardrobe.glb](../assets/character/wardrobe.glb).

```sh
python3 tools/check.py --timeout 1800 --run --resolution 960x960 res://tools/wardrobe_lab.tscn
```

**F** switches between the flight suit and the base uniform in place.
**Z** cycles the full figure, upper body, chest, hips and hands, boots and
portrait. Drag to turn and tilt, use the wheel to zoom and middle-drag to
pan vertically. Space spins the figure. L cycles the lighting, C switches
shading and R restores the full-length front view. Tab hides the controls.
The portrait's gaze, expression, blink and hair controls also work here.
Append `-- dump=/absolute/empty/directory` to capture eight views per outfit.

The first fit measures 1.733 m from the sole to the top of the bob and
1.578 m to the eye line. That gives 7.26 visible heads. Compare the width
of the shoulders, the fingertips against the thigh pockets and the boot
spacing at equal camera size. These are standing design measurements.
Check seated eye height and reach after fitting a skeleton.

The flight suit gathers at the elbows and ankles. The webbing follows the
shoulder and passes over flatter fabric at the waist. The base jacket ends
below the waist with a ribbed hem, a dark knit insert and a lighter shoulder
panel. The two cuts share the limb stations, foot shape and hand pose.
Covered anatomy is omitted. This stage was a high-density, static clothing study
outside the game export. The panels overlap, the fingers are separate
surfaces and the folds and contact shadows are specific to the standing
pose. Review the thumb joins, straps, cuffs and soles in a reach, a seated
pose and a step before using this geometry for movement.

### Rebuild the standing fit

Use Blender 5.3 with a fresh output path. The optional argument after
`--` saves a Blender file containing both fits at the same origin. Hide
one group to inspect the other. The head stays in the portrait GLB.

```sh
blender --background --factory-startup --python-exit-code 1 --python tools/wardrobe/source/wardrobe.py -- /absolute/path/Wardrobe.blend
python3 tools/check.py --only wardrobecheck
```

[wardrobe.py](../tools/wardrobe/source/wardrobe.py) defines jacket, sleeve
and trouser stations in millimetres. [extremities.py](../tools/wardrobe/source/extremities.py)
builds the hands and boots. [cut.py](../tools/wardrobe/source/cut.py) applies
the standing fit and bakes each outfit separately. UV follows the cut.
UV2 stores contact shading and distance to the nearest stitched edge.
The [cloth shader](../shaders/character/cloth.gdshader) uses these channels for
the weave, seams, fabric shadows and hardware highlights. Keep import
compression and automatic levels of detail off for this close-up test.
The check measures both soles, checks material assignments, switches
outfits under a held expression and checks repeated opening and closing.
Inspect the rendered frames separately for clipping.

## Terrace X and the revised proportions

Review [the wardrobe lab](../tools/wardrobe_lab.tscn) at a fixed camera size.
The head, standing height, eye line and soles keep their positions. Compare
the space from the shoulders to the belt and the distance from the lowest
fingertip to the thigh pocket. The concept illustration guides the tailoring.
The standing fit has its own vertical measurements.

| Standing landmark | IX | X |
| --- | ---: | ---: |
| Belt center above floor | 1,132 mm | 1,042 mm |
| First trouser vertex within 1 mm of the centerline, flight suit | 875 mm | 779 mm |
| Lowest fingertip, base uniform | 764 mm | 693 mm |
| Front jacket surface at 60 mm from center, flight suit | 124 mm | 158 mm |

The last row measures maximum forward depth from the model origin in a
vertical section through the fabric. It includes the sewn front panel.
The zipper bridges the volume across the chest. The front straps follow
the jacket and span the hollow above the waist. Inspect them in profile
and in three-quarter view under L. C makes the shadow boundary easier to see.

[cut.py](../tools/wardrobe/source/cut.py) grades the body and sleeves
independently. Keep the boot tops and neck anchors in place when adjusting
the inseam. The navy jacket has a light yoke, a field pouch and a wrist
display. Its boots use cross lacing. The flight outfit keeps the zip and
ankle strap. Inspect the folds at the knee darts and the cuff from behind.

[hands.py](../tools/wardrobe/source/hands.py) uses Blender's bundled NumPy
to blend the digits and palm into a single surface per hand. The glove
includes extra clearance. A grid check rejects pinched edges or a handle
between fingers. Nails and knuckle pads follow the surface by ray casting.
This topology describes the resting silhouette. It still needs joint loops
and weights for articulation, which later sections add.

## Terrace XI and the facial treatment

Both the [portrait](../tools/portrait_lab.tscn) and [wardrobe](../tools/wardrobe_lab.tscn)
studios start with Terrace XI. Press **P** to compare the earlier face at
the same framing, light and gaze. For a matched capture of Terrace X,
append `original` after the user argument separator. The head, sockets,
ear geometry, hair and pin still come from the same portrait asset.

Try a three-quarter turn with **G** on. This is a limited eye movement
toward an orthographic camera. Right drag takes over from that position.
The neutral iris sits 1.75 drawing units higher, about 1.33 mm. Its depth
follows the curvature of the original eye plane. The lift tapers during
a downward glance so a blink can close over the iris without resetting
the direction of the gaze.

**4** lifts one corner of the mouth along with the nearby cheek, lid
and brow. **5** parts the lips a little. Both select XI because the old
mesh lacks those poses. Comparing with P still preserves the selected
pose for the return to XI. The lip opening uses a shaded inner strip.
Dialogue uses a separate set of interior surfaces described below.

[finish.py](../tools/portrait/source/finish.py) generates the replacement
lashes, crease, brow and lip meshes in `strokes.glb` and bakes the front
depth of the bob in `fringe_depth.png`. Run it after rebuilding the head
or changing the hair. The texture is linear data in drawing units,
with one byte per depth sample and zero for clear sky. Keep it lossless.
The shader uses a short projected shadow in head space, so it assumes
the bob stays fixed. The cheeks, eyelids and jaw have separate lighting
boundaries. [Neck shading](../shaders/character/neck.gdshaderinc) uses the
same eye-relative coordinates in the cropped portrait and the standing fit.

## Terrace XII and the spoken line

Run the [portrait lab](../tools/portrait_lab.tscn) or the
[wardrobe lab](../tools/wardrobe_lab.tscn) and press **T**. The camera
moves to a close-up. Press **T** again to stop. Try turning the head
with left drag, changing the light with **L**, or switching the outfit
with **F** in the wardrobe lab. Right drag and manual expressions give
control back to the user and end the performance.

> Hey… can you see that little blue dot? That's home. I know. I thought
> it would look bigger, too.

The temporary English voice in [home.wav](../tools/portrait/home.wav)
was synthesized locally with [Kokoro ONNX](https://github.com/thewh1teagle/kokoro-onnx/releases/tag/model-files-v1.0)
using a blend of af_heart, af_nicole and af_bella. Playback in Godot
uses the recorded WAV. No speech model or network connection is needed.

[dialogue.gd](../tools/portrait/dialogue.gd) holds the timed mouth
shapes for this recording. The jaw smooths over quick transitions.
The lips close on the B in “blue” before rounding, then close again on
the M in “home”. The eyes move toward the window before the head turns.
The cheek lift during “I know” also raises the lower lids. Scrubbing uses
the same absolute-time curves as playback. Another line needs its own
audio, cues and acting choices.

[oral.py](../tools/portrait/source/oral.py) adds a recessed lining, an
upper tooth arch, a tongue and the inside lip edges to the stroke asset.
Run finish.py to rebuild them. [The speech shader](../shaders/character/speech.gdshaderinc)
opens the face along the lip curves and deforms the cheeks, jaw and
inner lip edges. The studio's still poses keep the original resting
mouth. Inspect in profile as well as head-on. The mouth interior is
stylized and the turn at the neck is limited to this performance.

### Capture the performance

Append `-- talk` to start playback on launch. For a reproducible
30 fps render, use an existing empty output directory. The frame
capture is silent. Mux the same WAV at frame zero.

```sh
python3 tools/check.py --timeout 180 --budget 200 --expect '^DIALOGUE DONE 301$' --run --disable-render-loop --fixed-fps 30 --resolution 1080x1080 res://tools/wardrobe_lab.tscn -- talk dump=/absolute/directory
ffmpeg -framerate 30 -i /absolute/directory/%03d.png -i tools/portrait/home.wav -c:v libx264 -pix_fmt yuv420p -crf 15 -c:a aac -ar 48000 -movflags +faststart /absolute/directory/home.mp4
```

## Terrace XIII and the standing reference

The [wardrobe lab](../tools/wardrobe_lab.tscn) opens on the barefoot
body. For a separate Godot project, run the packaging tool from the
Astrarium root with a new external destination. It writes a directory
with its own project.godot and a ZIP beside it. The astronomy game keeps
its existing main scene.

```sh
python3 tools/wardrobe/package_studio.py "$HOME/Documents/Terrace Studio"
```

Import that project.godot in Godot 4.7 and run the project with F5.
[Studio controls](../tools/wardrobe/START.md) include U for the body, F
for outfits, X for a split comparison and M for height guides. Shift-drag
moves the split. The guides use the barefoot floor while comparing. The
eyes stay fixed as the sole changes. Chest, waist, hip and knee labels
mark the chosen pattern levels above the floor, not circumferences.

[foundation.py](../tools/wardrobe/source/foundation.py) samples the
body in the same millimetre frame as the two outfits. It shares the sleeve centre
line and the hand drawing. The final mesh shifts down by
34 mm to put the feet on the floor. The assembled figure stands 1.699 m
barefoot, with the eye line at 1.544 m. To align a new layer with the
booted outfit files, add the 34 mm back to its height. The head remains
a separate asset.

```sh
blender --background --factory-startup --python-exit-code 1 --python tools/wardrobe/source/foundation.py -- /absolute/path/Body.blend
python3 tools/check.py --only wardrobecheck
```

The fitting reference is one closed surface. Its athletic top and
shorts use shared edges and separate material regions. For a close layer,
duplicate the desired region and fit it to Figure with Shrinkwrap.
Try a 3 mm offset, check clearance, then add thickness away from the body.
The existing base and flight outfits still use their own geometry and
replace covered surfaces. The standing comparison cannot verify joint
clearance during a bend, step or seated pose.

## Terrace XIV and the standing silhouette

### What the reference models show

I measured the supplied Chisa, Lynae, Changli and Belle FBXs in their
rest poses. The samples below use the leg surfaces, including stockings,
with accessories excluded. The knee level comes from the lower leg
bone origin where available. The calf section is about a quarter of the
way down from there to the floor. Changli has a different import scale
and no matching joint labels, so I used comparable cuts in the stocking
at 485 and 365 units after scaling by 0.365. The ratios describe these
particular stylized models in their supplied poses.

| Model | Calf width / knee width | Knee width / knee depth |
| --- | ---: | ---: |
| Chisa | 1.03 | 0.90 |
| Lynae | 1.12 | 0.79 |
| Changli | 1.02 | 0.96 |
| Belle | 1.09 | 0.82 |
| Terrace XIII | 1.08 | 0.91 |
| Terrace XIV | 1.02 | 0.89 |

The width ratios alone miss the bend. Chisa and Lynae share a rig. The
horizontal positions of one hip, knee and ankle are 70, 80 and 90 mm
from centre in the imported files. The knee sits almost halfway between
the other two in the front view. The calf swells mostly to the rear.
Belle has a more pronounced outer calf and a small forward bend. The
standing fit keeps a wider stance for the boots. Its inner and outer leg
contours are independent of the trousers.

Across the chest, the supplied garments span the sternum to different
degrees. The close panel on Changli returns quickly to the ribs below
the fullest point. Chisa's outer layer hangs much straighter. Lynae
and Belle have additional pieces over the torso. These are clothed
silhouettes, so the study cannot recover the anatomy underneath. The
training top uses a shallow centre span, a longer upper slope and a
shorter lower turn. The XIV study used horizontal sections of the front
panel. The back is independent.

All four references wear footwear. For a barefoot cross-check I measured
the body group of the [MakeHuman base mesh](https://github.com/makehumancommunity/makehuman/blob/master/makehuman/data/3dobjs/base.obj).
In side view, take the midpoint of the front and rear edges at 100 mm
above the ground, then measure its horizontal distance from the heel
as a fraction of projected foot length. This gives 22.8% on that mesh.
The target for Terrace is near one quarter. The inside of the arch rises
more than the outside, with separate heel and forefoot contact patches.

### Measurements in the fitting lab

Each value is a surface measurement from an orthographic section. Heights
start at the barefoot floor. Forward is positive Z relative to the model
origin. A contour midpoint is only a proxy for a joint.

| Measurement | XIII | XIV |
| --- | ---: | ---: |
| Front panel peak distance from centre at 1,220 mm | 36 mm | 54 mm |
| Panel peak ahead of the centre at 1,220 mm | 7.9 mm | 19.2 mm |
| Knee front at 457 mm | 70.5 mm | 49.7 mm |
| Knee to calf change in lateral midpoint, 457 to 325 mm | 28.5 mm | 12.9 mm |
| Distance between ankle section centres at 125 mm | 333 mm | 244 mm |
| Heel to ankle fraction at 100 mm | 30.1% | 24.5% |

The body, both outfits and the contact shadows share the stance. Use
`wardrobecheck` to verify the imported sections, arch clearance, forefoot
and heel contact, and the return to the rib cage. To review a change,
compare the same height at 0°, 35°, 90° and 180° with a level camera.
The generators and studio package have no dependency on reference files.

## Terrace XV and the shape of the training top

The old size was close to the target. In profile the upper surface ran
almost straight to a small forward peak. From three quarters the central
dip produced two separate dark crescents. The useful change was to
redistribute volume out across the ribs while holding the band steady.

### Garment study

At a representative horizontal section, cast parallel rays toward the
front panel at 1 mm intervals. On one side, locate the most forward
point. Subtract the depth at the centre seam from that depth. Divide by
the horizontal distance from the centre to the peak to compare models
with different scales. These are the visible garment pieces in the
supplied files, including any modelling shortcuts. They cannot give a
wearer's measurements or establish a universal proportion.

| Surface | Sample height | Centre recess | Peak offset | Recess / offset |
| --- | ---: | ---: | ---: | ---: |
| Changli, fitted panel | 1175 | 6.2 | 45 | 0.14 |
| Lynae, main upper panel | 1170 | 3.4 | 39 | 0.09 |
| Belle, inner top | 1190 | 4.5 | 36 | 0.12 |
| Chisa, draped outer layer | 1165 | 12.5 | 60 | 0.21 |
| Terrace XIV | 1220 | 19.2 | 54 | 0.35 |
| Terrace XV | 1220 | 6.5 | 51 | 0.13 |

Lengths are in imported millimetres, using the same Changli scale as
the leg study. For Belle, select the connected inner shirt in the
0002 material group. For Lynae and Chisa, isolate the large connected
upper piece to keep trim and accessories out of the section. Chisa's
outer fabric continues forward below the sampled level, so its recess
has less bearing on the training top.

### Fit and curvature

For sizing, use two level sections as in [REI's fitting guide](https://www.rei.com/learn/expert-advice/sports-bras.html?related-style-id=C01029).
Pin the rib cage and adjust the upper panel independently, following
the [MetaHuman body measurement workflow](https://dev.epicgames.com/documentation/metahuman/metahuman-creator-body-params-tool-in-unreal-engine).
Here the measurements come from the outside of the finished training
top. A virtual tape follows the convex hull of each section so it
bridges small hollows. Do not infer a cup size from this garment.

| Measurement in the barefoot frame | XIV | XV |
| --- | ---: | ---: |
| Circumference at 122.0 cm | 84.3 cm | 84.5 cm |
| Band circumference at 113.2 cm | 70.2 cm | 70.1 cm |
| Frontmost Z at 122.0 cm | 145.3 mm | 140.6 mm |
| Vertical span within 10 mm of the foremost point | 56 mm | 72 mm |

The last row counts vertical samples 1 mm apart through the peak at the
122.0 cm section. It distinguishes a wide turn from a sharp one even
when two tops have similar circumferences.

[Bookyakuno's Blender modelling walkthrough](https://bookyakuno.com/breasts-modeling/)
and [Celsys's character tutorial](https://howto.clip-studio.com/library/page/view/metasequoia_002_013_005)
both treat the upper attachment and the rounded lower contour differently.
[CoderNunk's clothing workflow](https://codernunk.com/tutorials/complete-3d-character-guide/)
also smooths the centre and underside for fabric under tension.

In [foundation.py](../tools/wardrobe/source/foundation.py), `training_top`
blends a continuous rounded volume into the rib cage. Its upper and lower
extents are 94 and 64 mm. The inner half turns tangent to the centre
plane. The outer half keeps its radius toward the armhole. The release
near the neckline and elastic allows the panel to turn back to the body.
Keep the shader and camera fixed when comparing shapes.

Run `python3 tools/check.py --only wardrobecheck` to measure the imported
jersey and elastic sections. Check both sides at 0°, 36°, 60° and 90°
and look down over the shoulder. For the XV standing pose I also sampled
the front panels of BaseMarine and FlightCanvas at 2 mm intervals from 2 to 124 mm
on each side of the zipper, from 1132 to 1320 mm at 1 mm intervals. Where a front panel
was present, the smallest forward gaps were 0.8 and 0.7 mm respectively.
These are sampled Z distances. The open collar, back, seam interiors
and motion need separate clearance checks.

## Terrace XVI and the first body rig

Run the [wardrobe lab](../tools/wardrobe_lab.tscn). **Y** raises one arm
and then both. **W** walks, with **A** and **D** steering. Space pauses,
the slider holds a pose, and comma and period step by one frame.
[Studio controls](../tools/wardrobe/START.md) also cover the fitting views.

The fitting GLB contains the 40-bone skeleton listed in
[joints.py](../tools/wardrobe/source/joints.py) and no clips. Rebuild it with
the foundation.py command above. The standalone packager includes the
resulting GLB. No motion library is required.

- [rig.py](../tools/wardrobe/source/rig.py) hands each limb over from bone to
  bone within about one limb radius of the joint, and diffuses the arm's share
  across connected edges at the shoulder so nearby arm and rib vertices stay
  distinct. It permits up to eight influences. UV2 stores the original
  lateral position and height. Vertex red encodes forward depth so the seams
  and emblem remain attached to the knit.
- [clips.gd](../tools/wardrobe/clips.gd) poses the studio's walk and reach at
  run time with the field course's solver, so there is one gait to tune. The
  walk runs the field controller on a treadmill: one second and 1.15 m per
  cycle. Steering changes the heading, so a tight turn can still slide the
  planted foot. This is a studio preview without terrain or collision.
- The portrait follows the head bone. Hair follows the skull as a unit
  and the fingers keep their rest curl.

Run `python3 tools/check.py --only wardrobecheck` to verify that imported
weights lift the fabric with the shoulder, a planted foot follows the
floor, the stride loops, and the head and body return to rest. Inspect the
inside shoulder and the shorts through the full cycle before retopology.


## Terrace XVII and shared uniform motion

The [wardrobe lab](../tools/wardrobe_lab.tscn) can switch the **Base uniform**,
**Flight suit** and **Body** during either clip. F swaps the suits and X
shows a body comparison. Pause Y's reach near 1.8 s for one arm, or 3.8 s
for both. For W's walk, step around frames 7 and 22 of the 30 to check the
glove, cuff and thigh pocket as the arm passes the hip.

Both GLBs use the barefoot skeleton's bind transforms. The wardrobe
generator subtracts 34 mm at export and each outfit group restores the
offset in the boot coordinate frame. The studio attaches the garment
meshes to the figure's Skeleton3D and discards the duplicate skeleton.
One pose drives all three looks, including both halves of the split.

[Pattern](../tools/wardrobe/source/cut.py) records vertex ranges at the
end of each cut piece. [The binding pass](../tools/wardrobe/source/tailoring.py)
can therefore distinguish the trouser pocket from the end of a sleeve
even when both use the same material and occupy nearly the same space.
The sleeve twists through the shoulder and upper arm bones. The jacket
yoke transfers some of that motion into the shoulder while the centre
zip stays with the torso. Boot shafts blend into the shins and the soles
roll onto the toes. Vertex colour stores bind coordinates so the neck
shader never treats an overhead hand as skin under the chin.

Regenerate both assets, the body first, after changing rest joints or
proportions. A change confined to pattern weights needs only the second build. Use an external directory for optional Blender outputs.

```sh
blender --background --factory-startup --python-exit-code 1 --python tools/wardrobe/source/foundation.py -- /absolute/path/Body.blend
blender --background --factory-startup --python-exit-code 1 --python tools/wardrobe/source/wardrobe.py -- /absolute/path/Wardrobe.blend
python3 tools/check.py --changed
```

The motion check samples skinned vertices at the hand, upper sleeve,
zipper and boot tread, then checks that switching preserves the pose.
Turning, terrain and other poses need separate inspection. Folds are
described under [working cloth](#cloth). Rigid accessories share weights with their mountings,
so tight bends can still distort hardware.

## Terrace XVIII and the field course

Open **Field course** in the wardrobe or run [the scene](../tools/field_lab.tscn).
The [studio guide](../tools/wardrobe/START.md) has the controls. This isolated
Godot test range uses the same head, armature and two sets of clothing
as the wardrobe. It leaves the main game and its clocks alone.

The [demonstration](../tools/field/route.gd) and manual controls feed
the same [motion controller](../sim/character/motion.gd) at 120 Hz. The
flat-ground targets are 1.15, 1.70, 3.05 and 4.15 m/s. Acceleration, turns,
crouching and uneven terrain adjust the actual speed. One continuous step
phase coordinates arm swing, weight transfer, braking and foot timing.
The jump has an anticipation, a 0.68 s arc and a landing compression.
Both service ladders have eight rises of 27 cm. The same sequence runs
in reverse on descent.

- [Ground](../tools/field/ground.gd) supplies metre heights to the course
  mesh and foot planner. The root follows a continuous ramp over stairs.
  Each [step](../sim/character/step.gd) chooses a discrete landing, probes the
  boot width and length on slopes, and rolls around the heel or ball.
- The [pose solver](../sim/character/rig.gd) reads bind axes and limb lengths
  from the imported skeleton. The pelvis lowers to keep the planted
  ankles reachable. The knees and climbing elbows use two-link inverse
  kinematics. The face, shoulders, wrists and hair follow the motion.
  The finger poses follow each wrist on the shared rig.
- The course is a height field with two dedicated ladders. The marked jump
  is over level ground. General obstacle collisions, free climbing,
  arbitrary graspable objects and dynamic cloth are outside this scene.
  Jumps across step edges deserve separate inspection.

The structure of the course draws on Epic's
[Game Animation Sample](https://dev.epicgames.com/documentation/en-us/unreal-engine/game-animation-sample-project-in-unreal-engine).
Its [pose warping notes](https://dev.epicgames.com/documentation/en-us/unreal-engine/pose-warping-in-unreal-engine)
informed the separation of heading, stride and slope adjustments. All
poses here are generated locally on the Terrace rig. No movement library
or Unreal assets are required.

## Terrace XIX and changes of direction

**Sprint drill** (7) repeats a stop, a full reversal and a running landing
on level ground. The scripted inputs use the same controller as manual
movement. The checks vary the command over the whole stride to exercise
both feet and the time between footfalls.

- Above 2.65 m/s, releasing movement or requesting a near reversal
  starts a [braking step](../sim/character/brake.gd). The phase determines
  which boot catches the body and which braces. A pivot swivels around
  the ball of the bracing foot. The eyes and shoulders lead the hips
  and the trailing heel stays raised through push-off. Smaller turns
  steer continuously, with swing targets aimed through the bend.
- Landing strength depends on forward and downward speed. The pelvis
  yields first, then the chest folds as the shoulders follow. The back
  also responds to acceleration, stair pitch, cross-slope and reaching.
- **Ladder** (8) goes up and down the vertical ladder. The boots withdraw
  to clear the next bar and the last step reaches across the deck lip.
  The hands aim for the side rails. **5 / 6** and **9 / 0** let you try
  the inclined and vertical climbs manually from either end with **E**.

## Terrace XX and shoulder motion

The ribs and collarbones respond separately to stride, reaching and load.
During a climb the upper arm and forearm share a bend axis. The rig
distributes the remaining palm rotation along the forearm and wrist.
The [grip poses](../sim/character/grasp.gd) use the palm coordinates from
[the hand model](../tools/wardrobe/source/hands.py). Each hand has a
closed pose and a release pose. Both use the 19 mm rail radius shared
with the course. The rig aligns the hand to the rail before closing the
fingers. The thumb extends to the opposite side during release.

Use **U** to view the training body, **X** to compare it to the outfit
and **V** to cycle between shoulder, hand and full-body framing.
The field reference preserves the exact pose across the split, including
the 34 mm shoe allowance under the bare feet. The hand targets are
specific to these ladders. A fitted sleeve can still crease or clip.

## Terrace XXI and arm recovery

The [arm rig](../sim/character/rig.gd) blends elbow rotation relative to
the upper arm and wrist rotation relative to the forearm. The open
hand travels around the rail before the fingers close. The palm sits
at an angle to the rail while the finger pads stay on the cylinder.
Each arm releases from its final hold as the body moves onto the deck.
The arm swing fades through touchdown so a change of leading foot
doesn't reverse a moving arm.

The body and sleeve panels share a half-bend at the elbow. Rotation builds
along the forearm and finishes above the cuff.

## Terrace XXII and the last step

Use **8** for the vertical ladder or **5** and **6** with **E** for
the two ends of the incline. Pause with **P** and use **.** to advance.
Watch the training body with **U** first, then compare sleeves with **X**.
The shoulder cap follows the collar and upper arm with less inward twist.
The elbow spreads compression farther along the inside of the joint.
The sleeve weights gather fabric on either side of that fold as the arm bends.
These are fitted deformations on the field actor, without a cloth simulation.

The climb slows near the lip. The first hand takes the intermediate upright
or the end of the inclined rail. The second hand takes the deck post and
stays there until the trailing boot lands. Descent reverses that sequence.
The course and the contact checks use the same [rail segments](../tools/field/ground.gd).
The checks track a closed grip through every step, measure its drift and
test the distance from the forearm axis to the bars during the transfer.

Run `python3 tools/check.py --only fieldcheck` for the tour, both drills,
manual cuts, boot skinning and rung samples, hand targets, controls, both
ladder directions and release on close. It checks wrist and arm rotation,
elbow thickness in a deep bend, finger clearance past the ends of the rails
and each digit on the far side of a loaded rail.
The check compares sampled tread vertices
to the analytic course surface. It does not certify all mesh intersections
or every possible manual path. Use the side view and slow playback to
judge rhythm, heel clearance, knee motion and the hand passing the belt.

## Terrace XXIII and the rebuilt figure

The head, standing height, eye line and soles keep their positions. The body
below the neck, the skeleton, the skin weights and the pose solver are new.
Three commercial characters were measured in Blender for their methods. No
geometry, weights, textures or motion from them are used, and neither the
generators nor the checks read them.

What the three had in common, and what changed here:

| Lesson | XXII | XXIII |
| --- | ---: | ---: |
| Hip joint, share of barefoot height (theirs: about 57%) | 50.3% | 55.1% |
| Shoulder joint from the centre line (theirs: 6.4%) | 9.1% | 7.8% |
| Skin handover from bone to bone at a knee or elbow, in limb radii (theirs: 1) | 2–3 | 1.25 |
| Bones, counting twist and half joints | 29 | 40 |

- [grade.py](../tools/wardrobe/source/grade.py) holds the proportions. It moves
  the drafted body, both suits and the joints through one map, so a change of
  proportion cannot leave the clothes behind.
- [joints.py](../tools/wardrobe/source/joints.py) adds **half joints** at the
  shoulder, elbow, hip and knee. Each takes half of the bend and deepens front
  to back by what skin loses when it cuts the corner between two rigid bones.
  Three bones share the twist of the upper arm and three that of the forearm.
  The elbow itself only hinges.
- [gait.gd](../sim/character/gait.gd) sets the hip height from the knee of the
  loaded leg. The old solver chose the hip height first, which left the knees
  bent all the way through the step. Its knee curve approximates an ordinary
  walk. It has not been fitted to motion capture or to a published table. On stairs and slopes the hips follow the
  real height of the next foothold.
- The pelvis, ribs and head are aimed in body space and the spine shares the
  difference. The shoulders turn against the hips and arrive a little later.
  At rest the weight changes from leg to leg every few seconds.
- When a loaded hand is out of reach, the body moves toward it.
- Hair tips hang on a damped spring driven by the head's acceleration.
- [ink.gdshader](../shaders/character/ink.gdshader) draws the contour with an
  enlarged copy of the back faces. It needs every piece of cloth and hair to
  wind outward, which cut.py and terrace.py now check piece by piece. Skin and
  cloth shade in two clear steps.
- The profile has a shorter nose, two lips and a rounder chin.

`fieldcheck` measures the gait on flat ground. The first column is the same
measurement run on the XXII files.

| Gait | XXII | XXIII |
| --- | ---: | ---: |
| Least knee bend, walking | 21° | 4° |
| Half the space between the feet, walking | 7.4 cm | 4.7 cm |
| Half the space between the feet, sprinting | 7.4 cm | 3.0 cm |
| Palm roll taken at the elbow while climbing | 48.2° | 18.5° |

Limits that moved with the figure: the forearm may pass a post at 38 mm since
the arm is slimmer, a stop from a sprint may take 1.42 m since the step is
longer, and the sprint leans 0.30–0.45 rad.

## Terrace XXIV: lighter meshes and working cloth

The silhouette, proportions and motion are those of XXIII. The meshes, the
nose and the clothes are new.

### Triangles

| Part | XXIII | XXIV |
| --- | ---: | ---: |
| Body | 636,832 | 37,040 |
| Flight suit | 318,356 | 69,031 |
| Base suit | 280,040 | 55,246 |
| Head, hair and brush strokes | 185,292 | 40,340 |
| Drawn at once, Flight suit and head | 503,648 | 109,371 |

The three commercial characters measured for XXIII draw 31,000 to 103,000.
The body is hidden under a suit. The ink line draws every mesh a second time.

The generators still draft the dense surface. [retopo.py](../tools/wardrobe/source/retopo.py)
then keeps only the rows and columns that the shape needs:

- The garment is thinned first, then the panels sewn to it, then the piping.
  Each layer is carried along by the one below, so thinning cannot push a
  panel under its own ground.
- Rows close up at the knee, elbow, hip and shoulder, where the skin bends.
- What the thin mesh loses goes into a **fold map**: slopes along and across
  the cut, and contact shade. One pair of maps serves each suit.
- Under a long panel the ground dips by 2.8 mm and the panel's hem follows it,
  so a stretched joint cannot push the ground through.
- Faces that nothing can see are dropped. An arm or the other leg does not
  count as cover, because it moves away.

### Nose

The three characters have no nostrils in their meshes. One face texture and
that of a fourth character carry a single small tick under the tip, and none
has a pair. Terrace now has neither holes nor painted marks: a soft shadow
under the tip is all that is left. The ink line fades out below the nose,
where the fold would otherwise draw two dots.

### Cloth

- [folds.py](../tools/wardrobe/source/folds.py) draws folds as tapered strokes
  between a place that holds the cloth and one that pulls it: the fork, the
  armpit, behind the knee, the gathered cuff.
- A second map holds the folds of a **bent** joint. The
  [rig](../sim/character/rig.gd) reports how far each knee, hip, elbow and
  shoulder has closed, and the shader blends that map in and flattens the folds
  on the stretched side.
- [drape.gd](../sim/character/drape.gd) hangs the hem, collar, trouser legs and
  sleeves on springs. They lag, overshoot and sag by at most 14 mm, and are
  held at the boot and cuff. This is six springs and not a cloth simulation:
  the cloth does not collide with anything.
- Around the armhole, sleeve and jacket take their weights from the skin below.
  Before, an arm overhead opened the sleeve head like the mouth of a tube.
- [clearance.gd](../sim/character/clearance.gd) keeps a free arm outside the
  trunk and thighs. A hand on a rail is left alone.

Clipping was measured in Blender on 45 poses from the tour, sprint, jump,
stairs, ladder and reach. Both columns use the same test on every third face
(every twelfth for the dense XXIII suits).

| Mean area per pose, or worst area | XXIII | XXIV |
| --- | ---: | ---: |
| Flight: covered cloth showing through | 31.0 cm² | 6.5 cm² |
| Base: covered cloth showing through | 34.4 cm² | 8.7 cm² |
| Flight: forearm and hand inside the trunk | 160 cm² | 12 cm² |
| Flight: hand inside the thigh | 106 cm² | 8 cm² |

The boots and the backs of the knees were not measured separately here. XXV
does both. That measurement is not part of
the checks. `wardrobecheck` and `portraitcheck` hold the triangle budgets, and
`fieldcheck` holds the swing, its settling and the arm's distance from the trunk.

The suits borrow weights from `foundation.glb`, so build the body first after
changing it. The two suits build in parallel, in about 20 seconds.

## Terrace XXV: boots, creases and a walk without a pause

The meshes and outfits are those of XXIV. The walk, the boots and the way layers
part in a bend are new.

### The walk

Traced at 480 steps a second, the old trailing foot turned at 319° a second,
stopped dead before it left the floor, and began its swing from rest. That was
the pause after each landing: the front foot was down and the rear one waited.
[step.gd](../sim/character/step.gd) and [gait.gd](../sim/character/gait.gd) now work
like this:

- The heel lifts slowly at first and is still speeding up as the toe leaves.
  The swing starts from the pitch and rate the foot left with and arrives at the
  rate the heel strikes with, so nothing restarts from zero.
- A walking foot leaves the floor at 60% of a stride, and both feet are down
  for a tenth of it at each end. The
  [stance timing](https://ouhsc.edu/bserdac/dthompso/web/gait/KNMATICS/stance.htm)
  is that of a normal walk. No full table of joint angles was open to read, so
  the knee and hip curves are shaped by eye against the published peaks.
- The sole bends 27° at the ball and no more. The rest of the roll goes over
  the curved front of the toe. Before, the boot folded up to 42°.
- The hips ride one smooth wave, set by how far the front leg has to reach.
  They used to jump by 8 mm in one step of the clock at each footfall.

| Around toe-off and over a stride | XXIV | XXV |
| --- | ---: | ---: |
| Slowest the trailing leg turns, slow walk | 17°/s | 153°/s |
| Slowest the trailing leg turns, walk | 4°/s | 215°/s |
| Slowest the trailing leg turns, brisk walk | 4°/s | 274°/s |
| Slowest the trailing leg turns, run | 5°/s | 591°/s |
| Slowest the trailing leg turns, sprint | 52°/s | 600°/s |
| Sudden change of knee speed, walk | 1,525°/s | 37°/s |
| Fastest the hips move up or down, walk | 4.06 m/s | 0.22 m/s |

The turning rate adds foot pitch and knee bend, within 9% of a stride of toe-off.
A sprint still snaps the knee a little more than before, 266 against 153°/s.

### Clipping

Games rarely solve cloth against the body in full. They hide what is covered,
give layers that touch the same weights, correct the poses that fail, and keep
simulated cloth off simple shapes. This figure uses each of those:

| Method | Here |
| --- | --- |
| [Delete the body under clothes](https://ss3d.gitbook.io/art-guide/3d/rigging/rig-formatting/body-clipping) | Suits hide the body; `retopo.py` drops buried faces |
| [One weight field for boot layers, rigid trim on one bone](https://wanna.helpjuice.com/high-boots-skinning-guide) | `rig.py`: the instep creases well behind the hinge of the sole |
| Bake a push from test poses | [wear.py](../tools/wardrobe/source/wear.py) |
| [Corrective shapes driven by a pose](https://help.autodesk.com/cloudhelp/2016/ENU/Maya/files/GUID-45D389D6-B8E4-4225-B27B-9927BB61C28D.htm) | `press` in [swing.gdshaderinc](../shaders/character/swing.gdshaderinc) |
| [Capsules](https://docs.unity.com/en-us/engine/current/manual/physics-section/physics-overview/class-cloth) and a [backstop](https://dev.epicgames.com/documentation/en-us/unreal-engine/clothing-tool-in-unreal-engine) | `clearance.gd` for the arms. The springs have no backstop, only a 14 mm limit |

- `wear.py` bends the finished suit through seven poses while it is built. Where
  a trim and the cloth below it cross, the trim is raised and the cloth let down,
  by at most 2.4 mm. The game does no extra work.
- `press` fills the crease of a deep bend and lets the calf and thigh, or the
  forearm and upper arm, give way by up to 15 mm. Before, a crouching knee had a
  hole through it that showed daylight.

Measured in Blender on 45 poses that `wear.py` never sees, every second face:

| Mean per pose, or worst pose | XXIV | XXV |
| --- | ---: | ---: |
| Flight boots turned inside out, mean | 10.3 cm² | 0.3 cm² |
| Flight boots turned inside out, worst | 104.8 cm² | 9.3 cm² |
| Base boots turned inside out, mean | 9.6 cm² | 0.3 cm² |
| Base: covered cloth showing through | 4.8 cm² | 2.8 cm² |
| Flight: covered cloth showing through | 2.9 cm² | 2.9 cm² |
| Flight: calf inside the thigh | 4.6 cm² | 2.3 cm² |
| Flight: hand inside the thigh, worst | 11 cm² | 1 cm² |
| Flight: forearm and hand inside the trunk, worst | 13 cm² | 3 cm² |

What remains: the Flight suit's average did not improve, because what is left is
piping at the fork and webbing over webbing. It is under a thousandth of the
covered cloth. The upper arm still overlaps the side of the chest at the armpit,
where sleeve and jacket are one piece. The clipping figures are not part of the
checks. `fieldcheck` holds the turning rate, the knee, the hips and the toe-off,
and `wardrobecheck` bends both pairs of boots as far as the walk does. Both
reject XXIV.

## Terrace XXVI: the game's own character, and a pressure suit

The figure, outfits and motion moved out of the labs. `assets/character/`,
`shaders/character/` and `sim/character/` are what the game loads, and the labs
in `tools/` now use the same files.

### The pressure suit

[pressure.py](../tools/wardrobe/source/pressure.py) cuts it over the flight
suit's block, so it takes the same weights, fold strokes and boots. It is a suit
for inside a cabin, close enough to climb and sit in.

- The front is drawn most of the way to a straight line under the bust, as a
  restraint layer over a bladder would be. A jacket follows that hollow.
- The neck ring is a circle about the neck's axis, and so is the helmet's rim.
  The two stay together when she turns her head.
- [helmet.py](../tools/wardrobe/source/helmet.py) draws the shell on a chart of
  angle and height. One ring of its grid is the visor's edge. It rides on the
  head bone, and every part of it is taken off together.
- A helmet holds back 45% of the neck's bend. Without that her head tipped up
  34° against the chest in a sprint, and the rim sank into the yoke.
- The hair stops swinging inside. It clears the shell by 9.6 mm at the closest.

The suit is 77,489 triangles, about 14,000 of them the helmet. Over 42 poses
from the walk, sprint, jump, stairs and ladder, 4.4 cm² of covered cloth shows
through on average, against 3.1 on the flight suit and 2.8 on the base uniform.
The upper arm still overlaps the side of the chest at the armpit, as it does on
the other two.

### Trim in a crease

`press` in [swing.gdshaderinc](../shaders/character/swing.gdshaderinc) moves a
crease along its normals. A round cord's normals point every way, so the ring on
the wrist screen swelled into a ball when the elbow closed, on the base uniform
too. `settle` in [tailoring.py](../tools/wardrobe/source/tailoring.py) now gives
small trim near a joint the direction of the cloth it is sewn to. The centre of
every stud also had a normal of no length, which the exporter replaced with an
arbitrary one. `wardrobecheck` presses every trim fully: its edges grow by at
most 2.3 mm. They grew by 10.6 mm with the stray normals left in.

## Terrace XXVII: the helmet at her side, and a lunar walk

### On the title

[carry.gd](../sim/character/carry.gd) holds the helmet against her right hip with
her hand on the shell, as in the menu mockup, and she sets it down on its case when
a new expedition starts. Its place follows the pelvis and her arm is solved to it,
so the two stay together as she breathes. With nobody in it the gold sun shield is
down.

### Something in her hand

[burden.gd](../sim/character/burden.gd) keeps a carried object upright beside her
right leg. The arm is solved to its mast. The object's place follows her chest and
heading; three terms move it out of the way of her thigh when she runs, turns or
crouches. A planted leg does not turn with her body, so a quick turn swung the
load through it. With something in hand she turns at 1.5 rad/s at most and does
not sprint. `mooncheck` measures the object's housing and feet against capsules
round her thighs and shins, and holds 10 mm walking, loping, turning and crouched.

### A sixth of the weight

`Moonwalk.tempo` slows the motion's own clock, not its shape, so the feet still
land where the walk plants them. A body that swings and falls takes longer by the
root of gravity. The exponent is 0.44 in a lope and 0.30 in a walk, where muscle
sets more of the pace; those two are chosen by eye between 0 and 0.5. She breathes
at her own rate when she stands. The arms and the lean are still the Earth's: she
does not yet hop or lean forward as the Apollo crews did.
