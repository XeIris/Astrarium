#!/bin/sh
# Disable contraction and fast math to preserve the GDScript operation order, and the sin
# and cos builtins: clang fuses an adjacent pair into sincos, an ulp off GDScript's calls.
# Other builtins stay: sqrt and fabs are exact, and inline instructions in the hot loops.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$HERE/bin"
case "$(uname -s)" in
  Darwin)
    OUTPUT="$HERE/bin/libastrarium_native.dylib"
    set -- -dynamiclib -arch arm64 -arch x86_64 -Xarch_arm64 -mcpu=apple-m1 -mmacosx-version-min=11.0
    ;;
  Linux)
    case "$(uname -m)" in
      x86_64) ARCH=x86_64 ;;
      aarch64|arm64) ARCH=arm64 ;;
      *) echo "Unsupported Linux architecture" >&2; exit 1 ;;
    esac
    OUTPUT="$HERE/bin/libastrarium_native.linux.$ARCH.so"
    set -- -shared -fPIC -pthread
    ;;
  MINGW*|MSYS*)
    case "$(uname -m)" in
      x86_64) ;;
      *) echo "Windows native build requires x86_64 MinGW-w64" >&2; exit 1 ;;
    esac
    OUTPUT="$HERE/bin/astrarium_native.windows.x86_64.dll"
    set -- -shared -static-libgcc
    ;;
  *) echo "Unsupported build platform: $(uname -s)" >&2; exit 1 ;;
esac
"${CC:-cc}" -O3 -ffp-contract=off -fno-fast-math -fno-builtin-sin -fno-builtin-cos -std=c11 -Wall -Wextra -Wno-unused-parameter \
   -fvisibility=hidden "$@" -I"$HERE" "$HERE/astrarium_native.c" \
   "$HERE/nbody.c" "$HERE/galaxy_tracers.c" "$HERE/galaxy_encounter.c" \
   "$HERE/galaxy_live.c" "$HERE/galaxy_eddington.c" "$HERE/flight_zonal.c" \
   "$HERE/ocean_fft.c" "$HERE/gal_ism_fft.c" "$HERE/floater_hydro.c" "$HERE/gal_bake.c" -lm -o "$OUTPUT"
if [ "$(uname -s)" = Darwin ]; then codesign --force -s - "$OUTPUT"; fi
echo "built $OUTPUT"
