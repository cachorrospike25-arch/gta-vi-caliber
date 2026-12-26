"""Sets the Godot import options of the character assets (.import files).

Run after a first `godot --import`, then import again: mipmaps for every
texture, block compression for the many garment maps, no automatic LODs and
no light baking for the models.
"""

import re

from export_bodies import ASSETS

COMMON = {"mipmaps/generate": "true", "process/fix_alpha_border": "false", "detect_3d/compress_to": "0"}
CLOTHES = {**COMMON, "compress/mode": "2", "compress/high_quality": "true"}
MODELS = {"meshes/generate_lods": "false", "meshes/light_baking": "0"}


def change(path, options):
    text = old = path.read_text()
    for key, value in options.items():
        text = re.sub("(?m)^%s=.*$" % re.escape(key), "%s=%s" % (key, value), text)
    if text != old:
        path.write_text(text)
    return text != old


def main():
    changed = 0
    for path in sorted(ASSETS.rglob("*.import")):
        if path.name.endswith(".glb.import"):
            changed += change(path, MODELS)
        elif path.name.endswith(".png.import"):
            changed += change(path, CLOTHES if path.parent.name == "clothes" else COMMON)
    print(changed, "import files changed")


if __name__ == "__main__":
    main()
