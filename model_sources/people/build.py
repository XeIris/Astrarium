"""Builds assets/people/people.glb: every part a passer-by is put together from.

    Blender --background --factory-startup --python model_sources/people/build.py
"""
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).parent))
import clothes  # noqa: E402
import heads  # noqa: E402
import kit  # noqa: E402

made = [part for build in ("slight", "broad") for part in clothes.parts(build)+heads.parts(build)]
kit.save(made, kit.ROOT/"assets/people/people.glb")
total = {}
for part in made:
    count = sum(len(t) for t in part.tris)
    total[(part.build, part.name)] = count
print("PEOPLE", len(made), "parts", sum(total.values()), "triangles")
print(" ".join(f"{n}:{c}" for (b, n), c in total.items() if b == "slight"))
