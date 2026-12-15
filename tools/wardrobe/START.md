# Terrace Studio

In the Godot 4.7 Project Manager choose **Import**, select the included
**project.godot**, and choose **Import & Edit**. Wait for the model imports
to finish. Click the top-right **Run Project** triangle or press F5.
On a Mac with media keys use Fn + F5.

The model is built at runtime. An empty 3D editor viewport is expected.
The default scene is the wardrobe lab.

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
It is a standing design reference. The empty space in loose clothes,
clipping during animation and seating clearance still need separate checks.
The portrait and wardrobe share one face. To view just the portrait, open
`tools/portrait_lab.tscn` and choose **Run Current Scene** (F6).

The temporary English voice in `tools/portrait/home.wav` is an original
line synthesized locally with [Kokoro ONNX](https://github.com/thewh1teagle/kokoro-onnx/releases/tag/model-files-v1.0).
The studio needs no voice tools or Blender installation to play.
