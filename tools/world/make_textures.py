"""Generates the tiling PBR texture arrays of the World module.

Usage: python3 tools/world/make_textures.py [--preview DIR] [layer ...]

Writes game/world/assets/textures/{walls,ground}_{albedo,nrm}.jpg, grids of
512 px layers that Godot imports as Texture2DArray. nrm = normal x, normal y,
roughness. Layer order must match game/world/materials/mat.gd.

Everything is computed from noise in this file, except three CC0 scans from
ambientCG (Bricks051, Concrete034, RoofingTiles010).
"""

import argparse
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ground_layers
import wall_layers
from texlib import normal_from_height, shrink, to_bytes

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "game", "world", "assets", "textures")
CELL = 512


def render(layer):
    """Runs one layer function and returns (albedo, nrm) as 512 px bytes."""
    result = layer()
    albedo, rough = result["albedo"], result["rough"]
    if "normal" in result:
        normal = result["normal"]
    else:
        normal = normal_from_height(result["height"], result.get("relief", 6.0))
    rough = np.broadcast_to(rough, albedo.shape[:2])
    nrm = np.concatenate([normal * 0.5 + 0.5, rough[..., None]], -1)
    return to_bytes(shrink(albedo)), to_bytes(shrink(nrm))


def build(name, layers, columns, only, preview):
    rows = -(-len(layers) // columns)
    paths = [os.path.join(OUT, f"{name}_{kind}.jpg") for kind in ("albedo", "nrm")]
    sheets = []
    for path in paths:
        if only and os.path.exists(path):
            sheets.append(np.array(Image.open(path).convert("RGB")))
        else:
            sheets.append(np.full((rows * CELL, columns * CELL, 3), 128, np.uint8))
    for index, layer in enumerate(layers):
        if only and layer.__name__ not in only:
            continue
        images = render(layer)
        row, column = divmod(index, columns)
        window = np.s_[row * CELL : (row + 1) * CELL, column * CELL : (column + 1) * CELL]
        for sheet, image in zip(sheets, images):
            sheet[window] = image
        print(f"{name} {index:2d} {layer.__name__} mean {images[0].mean(axis=(0, 1)).round()}")
    for path, sheet in zip(paths, sheets):
        Image.fromarray(sheet).save(path, quality=92, subsampling=0)
        print(path, os.path.getsize(path) // 1024, "KiB")
        if preview:
            small = Image.fromarray(sheet).resize((columns * 256, rows * 256), Image.LANCZOS)
            small.save(os.path.join(preview, os.path.basename(path)[:-4] + "_preview.jpg"))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("only", nargs="*")
    parser.add_argument("--preview")
    options = parser.parse_args()
    os.makedirs(OUT, exist_ok=True)
    build("walls", wall_layers.LAYERS, 8, options.only, options.preview)
    build("ground", ground_layers.LAYERS, 4, options.only, options.preview)


if __name__ == "__main__":
    main()
