"""Applies this module's import options to the generated .import files.

Usage: python3 -I tools/interface/import_options.py && godot --headless --path game --import
Same effect as selecting the files and changing the Import dock: icons are
rasterised at 2x with mipmaps (they are drawn from 16 to 96 px), pictures get
mipmaps, and nothing is switched to VRAM compression behind our back.
"""

import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[2] / "game"
RULES = {
    "interface/icons/*.svg.import": {
        "svg/scale": "2.0",
        "mipmaps/generate": "true",
        "detect_3d/compress_to": "0",
    },
    "interface/art/*.import": {"mipmaps/generate": "true", "detect_3d/compress_to": "0"},
    "interface/map/*.webp.import": {
        "compress/mode": "2",
        "compress/high_quality": "true",
        "mipmaps/generate": "true",
        "detect_3d/compress_to": "0",
    },
}


def main() -> None:
    changed = 0
    for pattern, options in RULES.items():
        for path in sorted(ROOT.glob(pattern)):
            text = path.read_text(encoding="utf-8")
            updated = text
            for key, value in options.items():
                line = re.compile(rf"^{re.escape(key)}=.*$", re.M)
                if line.search(updated):
                    updated = line.sub(f"{key}={value}", updated)
            if updated != text:
                path.write_text(updated, encoding="utf-8")
                changed += 1
    print(f"{changed} import files updated")


if __name__ == "__main__":
    main()
