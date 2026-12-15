# Terrace Studio

In the Godot 4.7 Project Manager choose **Import**, select the included
**project.godot**, and choose **Import & Edit**. Wait for the model imports
to finish. Click the top-right **Run Project** triangle or press F5.
On a Mac with media keys use Fn + F5.

The model is built at runtime. An empty 3D editor viewport is expected.
The default scene is the wardrobe lab.

## Movement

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
