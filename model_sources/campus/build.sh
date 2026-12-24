#!/usr/bin/env bash
# Build what the campus is made of, into assets/campus/ (kept in git).
#
#   model_sources/campus/build.sh surfaces [name ...]     tileable maps, from surfaces.py
#   model_sources/campus/build.sh maps train [name ...]   an area's own maps, from train.py
#   model_sources/campus/build.sh props train [name ...]  an area's models, from train_props.py
#
# Blender supplies numpy and the modelling; python3 needs Pillow for the WebP.
set -euo pipefail
cd "$(dirname "$0")/../.."
BLENDER="${BLENDER:-}"
if [ -z "$BLENDER" ]; then
  for c in "$(command -v blender || true)" "/Applications/Blender.app/Contents/MacOS/Blender" \
    "$HOME/Library/Application Support/Steam/steamapps/common/Blender/Blender.app/Contents/MacOS/Blender"; do
    [ -n "$c" ] && [ -x "$c" ] && { BLENDER="$c"; break; }
  done
fi
[ -n "$BLENDER" ] || { echo "Blender not found; set BLENDER=" >&2; exit 1; }
kind="$1"; shift
case "$kind" in
  surfaces) script=model_sources/campus/surfaces.py ;;
  maps) script="model_sources/campus/$1.py"; shift ;;
  props) script="model_sources/campus/$1_props.py"; shift ;;
  *) echo "surfaces, maps or props" >&2; exit 1 ;;
esac
if [ "$kind" = props ]; then
  "$BLENDER" -b --factory-startup --python-exit-code 1 --python "$script" -- assets/campus/props "$@" | grep -E "^PROP|Error|error|line [0-9]" || true
else
  tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
  "$BLENDER" -b --factory-startup --python-exit-code 1 --python "$script" -- "$tmp" "$@" | grep -E "^SURFACE|Error|error|line [0-9]" || true
  python3 model_sources/campus/pack.py "$tmp" assets/campus/surface
fi
