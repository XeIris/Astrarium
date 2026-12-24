#!/usr/bin/env python3
"""The archive's pictures: frames of each event's own source view, with no HUD.

    python3 tools/event_stills.py [event ...]

Writes assets/events/<id>.webp (1920x1080). Needs a window, so run it on a machine with a
display. Rerun an event's after changing its source view."""
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
# What each picture shows: the clock and the run's own actions (EventRun.act).
STILLS = {
    "sn1987a": ["t=40000000"],
    "sl9": ["t=127773", "do=site:G;look:site"],
    "gw150914": ["t=-0.06"],
    "m87": [],
    "gw170817": ["t=43000"],
}


def main() -> int:
    wanted = sys.argv[1:] or list(STILLS)
    unknown = [k for k in wanted if k not in STILLS]
    if unknown:
        print("unknown event:", ", ".join(unknown), file=sys.stderr)
        return 2
    out = ROOT / "assets" / "events"
    out.mkdir(parents=True, exist_ok=True)
    failed = 0
    for key in wanted:
        path = out / f"{key}.webp"
        cmd = [sys.executable, "tools/check.py", "--timeout", "90", "--run", "--resolution", "1920x1080",
               "--", "settings=default", "mode=events", f"event={key}", "view=source", "seed=1", "rate=0",
               "hud=0", "frames=150", f"out={path}", *STILLS[key]]
        ok = subprocess.run(cmd, cwd=ROOT, stdout=subprocess.DEVNULL).returncode == 0 and path.exists()
        print("saved" if ok else "FAILED", path.relative_to(ROOT))
        failed += not ok
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
