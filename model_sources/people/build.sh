#!/bin/sh
# The people's parts (assets/people/people.glb), then what they do (assets/people/moves.res). Needs Blender 4.1+ in $BLENDER
# and Godot in $GODOT, or on the path. Run from the repo's root.
set -e
"${BLENDER:-blender}" --background --factory-startup --python-exit-code 1 --python model_sources/people/build.py
"${GODOT:-godot}" --headless --path . --import
"${GODOT:-godot}" --headless --path . --script res://tools/people/bake.gd
