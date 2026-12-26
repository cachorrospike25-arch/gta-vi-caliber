"""Turns the OFL web fonts from the @fontsource npm packages into TTF files.

Usage: python3 -I tools/interface/gen_fonts.py <dir with extracted packages>
Each package is expected at <dir>/<name>/package (npm pack + tar -x).
Needs: fonttools, brotli. Only the container format changes (WOFF2 -> TTF).
"""

import pathlib
import sys

from fontTools.ttLib import TTFont

OUT = pathlib.Path(__file__).resolve().parents[2] / "game/interface/fonts"
FACES = [
    ("big-shoulders", 800, "normal", "big_shoulders_extrabold"),
    ("big-shoulders", 600, "normal", "big_shoulders_semibold"),
    ("barlow-condensed", 500, "normal", "barlow_condensed_medium"),
    ("barlow-condensed", 600, "normal", "barlow_condensed_semibold"),
    ("barlow-semi-condensed", 400, "normal", "barlow_semi_condensed_regular"),
    ("barlow-semi-condensed", 500, "normal", "barlow_semi_condensed_medium"),
    ("barlow-semi-condensed", 600, "normal", "barlow_semi_condensed_semibold"),
    ("libre-caslon-text", 400, "italic", "libre_caslon_italic"),
]
LICENSES = {
    "big-shoulders": "OFL-BigShoulders.txt",
    "barlow-condensed": "OFL-Barlow.txt",
    "libre-caslon-text": "OFL-LibreCaslonText.txt",
}


def main() -> None:
    source = pathlib.Path(sys.argv[1])
    OUT.mkdir(parents=True, exist_ok=True)
    for package, weight, style, name in FACES:
        path = source / package / "package/files" / f"{package}-latin-{weight}-{style}.woff2"
        font = TTFont(path)
        font.flavor = None
        font.save(OUT / f"{name}.ttf")
        print(name, len(font.getBestCmap()), "glyphs")
    for package, target in LICENSES.items():
        text = (source / package / "package/LICENSE").read_text(encoding="utf-8")
        (OUT / target).write_text(text, encoding="utf-8")


if __name__ == "__main__":
    main()
