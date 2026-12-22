# Terrace Studio

In the Godot 4.7 Project Manager choose **Import**, select the included
**project.godot**, and choose **Import & Edit**. Wait for the model imports
to finish. Click the top-right **Run Project** triangle or press F5.
On a Mac with media keys use Fn + F5.

The model is built at runtime. An empty 3D editor viewport is expected.
The default scene is the wardrobe lab.

## Field course

Click **Field course** at the bottom of the left column to start the
guided demonstration. In the Godot editor you can also
open `tools/field_lab.tscn` and use **Run Current Scene** (F6).

- **Sprint drill** or **7** plays a hard stop, a second sprint into a
  180° pivot and a running jump. **Ladder** or **8** plays the vertical
  climb, a pause on the upper deck and the descent.
- To inspect the handoff, press **8**, then **U** for the training body.
  Watch the right hand on the deck post as the trailing foot lands.
  Use **P** to pause and **X** to check the elbow against the sleeve.
- **Body** or **U** toggles the training reference in its fitted top
  and shorts. **Compare** or **X** splits the view between the reference
  and the current outfit. Hold **Shift** and drag to slide the divider.
  The reference keeps the boot pose, including 3.4 cm of sole clearance.
- **V** cycles through shoulders, left hand, right hand and full body.
  Try **8**, pause with **P** during a reach, then use **V**, **X** and
  **Period** to compare a sleeve or glove one frame at a time.
- **WASD** takes over and moves relative to the camera. Drag to orbit
  and scroll to zoom. **Q** toggles walk and brisk walk. Hold **Shift**
  to run, or hold it in brisk mode to sprint. From the start, press **Q**,
  hold **Shift + W**, then release **W** to brake. Switch from **W** to
  **S** at speed to pivot, or to **A** or **D** to cut across the lane.
- **Space** jumps from standing or moving. **C** toggles crouch.
  The marked strip is a flat takeoff and landing reference.
- **1–4** go to the start, jump approach, stairs and uneven lane.
  **5** and **6** start at the foot or top of the inclined ladder.
  **9** and **0** do the same for the vertical ladder. Press **E** near
  either end to line up and climb. The crossing finishes automatically.
- **F** changes outfits in place. **P** pauses or resumes. **Period**
  advances a paused pose by 1/30 s. **Z** toggles 0.4× speed.
  **Tab** hides or restores the controls.
- **R** restarts the tour. **Escape** returns to the wardrobe.
  In the wardrobe, Escape quits the project.

## Movement in the wardrobe

- Click **Raise arms** or press Y. Pause around 1.8 s for the single-arm
  lift or 3.8 s for the overhead pose. Press Z to inspect the shoulders.
- Click **Walk** or press W. Hold A or D to steer on the tracking floor.
- Space pauses or resumes. Drag the timeline to hold a pose. Comma and
  period step by one frame. Click the speed button for half speed.
- Drag to orbit while paused. Press R to return to rest.
- Choose **Base uniform** or **Flight suit** before or during playback.
  F swaps outfits. U toggles the training body. X compares the body to
  the selected outfit. Shift + drag moves the split while the pose holds.

All three looks use one skeleton. Switching keeps the clip, time, view
and playback speed. Heights and the voiced line return to a standing pose.

## Standing fit

- Click **Body**, **Base uniform** or **Flight suit** to see a single look.
- **Compare** or X splits the current outfit against the body. Shift + drag
  moves the divider. Click another outfit or use F to switch while comparing.
  Click Compare again to exit.
- **Heights** or M shows the levels of the fitting landmarks above the floor.
  The values in split view use the barefoot reference. The soles add 3.4 cm.
- Drag to turn, scroll to zoom and middle-drag to pan vertically. Z cycles
  framing. R returns to the front. Space rotates, Tab hides controls.
- L changes light and C changes shading. T plays the voiced line. P switches
  faces, G follows the camera, 1–5 change expression and B closes the eyes.

The body has a single continuous fitting surface with opaque underwear.
Each full outfit replaces the covered areas. The cloth, harness and
hardware use bone weights. They have no dynamic cloth or collision solver.
The portrait and wardrobe share one face. To view just the portrait, open
`tools/portrait_lab.tscn` and choose **Run Current Scene** (F6).

The temporary English voice in `tools/portrait/home.wav` is an original
line synthesized locally with [Kokoro ONNX](https://github.com/thewh1teagle/kokoro-onnx/releases/tag/model-files-v1.0).
The studio needs no voice tools or Blender installation to play.
