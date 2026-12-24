"""Create a standalone, importable Godot project from the current studio assets."""
import argparse
from pathlib import Path
from shutil import copy2
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parents[2]
FILES = ("LICENSE", "icon.svg", "icon.svg.import", "ui/theme.gd*", "ui/widgets/blur.gd*",
         "tools/portrait_lab.tscn", "tools/wardrobe_lab.tscn", "tools/portraitcheck.gd*",
         "tools/field_lab.tscn", "tools/field/*", "tools/fieldcheck.gd*",
         "tools/wardrobecheck.gd*", "tools/portrait/*", "tools/wardrobe/*",
         "assets/character/*", "shaders/character/*", "sim/character/*",
         "tools/portrait/source/*.py", "tools/wardrobe/source/*.py")

PROJECT = """config_version=5

[application]
config/name="Terrace Studio"
run/main_scene="res://tools/wardrobe_lab.tscn"
config/features=PackedStringArray("4.7", "Forward Plus")
config/icon="res://icon.svg"

[display]
window/size/viewport_width=1120
window/size/viewport_height=820

[rendering]
textures/vram_compression/import_etc2_astc=true
"""


def package(folder):
    if folder.is_relative_to(ROOT):
        raise ValueError("Place the standalone project outside the Astrarium project")
    folder.mkdir(parents=True, exist_ok=False)
    (folder/'project.godot').write_text(PROJECT)
    copy2(ROOT/"tools/wardrobe/START.md",folder/"START HERE.md")
    for pattern in FILES:
        for source in ROOT.glob(pattern):
            if not source.is_file() or source.name.startswith('.') or source.suffix=='.md' or source == Path(__file__).resolve():
                continue
            target = folder/source.relative_to(ROOT)
            target.parent.mkdir(parents=True, exist_ok=True)
            copy2(source, target)
    with ZipFile(folder.with_suffix('.zip'), 'x', ZIP_DEFLATED) as archive:
        for source in sorted(folder.rglob('*')):
            if source.is_file():
                archive.write(source,source.relative_to(folder))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder",type=Path,help="new directory outside the repository")
    package(parser.parse_args().folder.resolve())
