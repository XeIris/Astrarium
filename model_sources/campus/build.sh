#!/usr/bin/env bash
# Build what the campus is made of, into assets/campus/ (kept in git).
#
#   model_sources/campus/build.sh surfaces [name ...]     tileable maps, from surfaces.py
#   model_sources/campus/build.sh maps train [name ...]   an area's own maps, from train.py
#   model_sources/campus/build.sh props train [name ...]  an area's models, from train_props.py
#   model_sources/campus/build.sh town homes [name ...]   a town's buildings, from town_homes.py
#   model_sources/campus/build.sh town tiles|rooms|signs  what all of them are made of, from town.py, town_rooms.py, town_signs.py
#   model_sources/campus/build.sh island                  the country's heights and woods, from island.py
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
if [ "$kind" = island ]; then
  tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
  python3 tools/check.py --timeout 60 --stall 30 --run --headless --path . -s res://model_sources/campus/island_plan.gd -- out="$tmp/plan.json" >/dev/null
  "$BLENDER" -b --factory-startup --python-exit-code 1 --python model_sources/campus/island.py -- "$tmp/plan.json" assets/campus/island.elev "$@" | grep -E "^SURFACE|Error|error|line [0-9]"
  exit
fi
if [ "$kind" = town ]; then
  what="$1"; shift
  # The sheets hold sixteen each, so what they are cut from is kept between runs.
  src="${TOWN_PNG:-${TMPDIR:-/tmp}/astrarium-town}"; mkdir -p "$src"
  case "$what" in
    tiles) script=town.py ;;
    rooms) script=town_rooms.py ;;
    signs) python3 model_sources/campus/town_signs.py "$src/town_signs.png"; python3 model_sources/campus/town_pack.py "$src" assets/campus/surface; exit ;;
    *) "$BLENDER" -b --factory-startup --python-exit-code 1 --python "model_sources/campus/town_$what.py" -- assets/campus/town "$@" | grep -E "^PROP|Error|error|line [0-9]" || true; exit ;;
  esac
  "$BLENDER" -b --factory-startup --python-exit-code 1 --python "model_sources/campus/$script" -- "$src" "$@" | grep -E "^SURFACE|Error|error|line [0-9]" || true
  python3 model_sources/campus/town_pack.py "$src" assets/campus/surface
  exit
fi
case "$kind" in
  surfaces) script=model_sources/campus/surfaces.py ;;
  maps) script="model_sources/campus/$1.py"; shift ;;
  props) script="model_sources/campus/$1_props.py"; shift ;;
  *) echo "surfaces, maps, props or island" >&2; exit 1 ;;
esac
if [ "$kind" = props ]; then
  "$BLENDER" -b --factory-startup --python-exit-code 1 --python "$script" -- assets/campus/props "$@" | grep -E "^PROP|Error|error|line [0-9]" || true
else
  tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
  "$BLENDER" -b --factory-startup --python-exit-code 1 --python "$script" -- "$tmp" "$@" | grep -E "^SURFACE|Error|error|line [0-9]" || true
  python3 model_sources/campus/pack.py "$tmp" assets/campus/surface
fi
