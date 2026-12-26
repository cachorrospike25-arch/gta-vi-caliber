"""Texture atlas shared by every item model of the gameplay module.

Purpose: paint 64 small material swatches (metal, paint, wood, cloth, food...)
         into one albedo, one ORM and one emission image, so any item is a
         single material and a single draw call.
Usage:   python3.13 tools/gameplay/build_items.py --atlas   (calls write())
Notes:   everything is computed here with numpy; no source images.
Authored: Claude Opus 5.6
"""

from pathlib import Path

import numpy as np
from PIL import Image

CELLS = 8
SIZE = 128
FULL = CELLS * SIZE

# name: (sRGB colour 0..1, roughness, metallic, emission strength, pattern)
SWATCHES = {
    "steel": ((0.60, 0.63, 0.65), 0.36, 1.0, 0, "brushed"),
    "dark_metal": ((0.25, 0.27, 0.29), 0.42, 0.9, 0, "scratched"),
    "brass": ((0.86, 0.66, 0.33), 0.3, 1.0, 0, "brushed"),
    "copper": ((0.80, 0.47, 0.32), 0.36, 1.0, 0, "brushed"),
    "rust_paint": ((0.71, 0.325, 0.165), 0.5, 0.0, 0, "paint"),
    "teal_paint": ((0.22, 0.60, 0.575), 0.46, 0.0, 0, "paint"),
    "ivory_paint": ((0.93, 0.905, 0.85), 0.48, 0.0, 0, "paint"),
    "blue_paint": ((0.17, 0.25, 0.32), 0.46, 0.0, 0, "paint"),
    "rubber": ((0.11, 0.115, 0.12), 0.82, 0.0, 0, "fine"),
    "wood": ((0.60, 0.40, 0.23), 0.55, 0.0, 0, "wood"),
    "wood_dark": ((0.36, 0.215, 0.13), 0.5, 0.0, 0, "wood"),
    "canvas_sand": ((0.83, 0.735, 0.56), 0.95, 0.0, 0, "weave"),
    "canvas_olive": ((0.37, 0.39, 0.27), 0.95, 0.0, 0, "weave"),
    "canvas_blue": ((0.20, 0.30, 0.38), 0.95, 0.0, 0, "weave"),
    "cork": ((0.76, 0.56, 0.36), 0.9, 0.0, 0, "speckle"),
    "lens": ((0.05, 0.13, 0.17), 0.06, 0.2, 0, "glassy"),
    "glow_teal": ((0.45, 1.0, 0.92), 0.4, 0.0, 1.0, "plain"),
    "glow_amber": ((1.0, 0.72, 0.30), 0.4, 0.0, 1.0, "plain"),
    "glow_red": ((1.0, 0.30, 0.18), 0.4, 0.0, 1.0, "plain"),
    "paper": ((0.93, 0.89, 0.78), 0.92, 0.0, 0, "writing"),
    "leather": ((0.40, 0.25, 0.16), 0.58, 0.0, 0, "leather"),
    "gold": ((0.93, 0.74, 0.40), 0.24, 1.0, 0, "brushed"),
    "old_silver": ((0.50, 0.52, 0.53), 0.45, 1.0, 0, "patina"),
    "pearl": ((0.94, 0.91, 0.90), 0.16, 0.0, 0, "pearl"),
    "plastic_black": ((0.09, 0.095, 0.10), 0.38, 0.0, 0, "fine"),
    "red_paint": ((0.72, 0.17, 0.13), 0.42, 0.0, 0, "paint"),
    "white_cloth": ((0.93, 0.92, 0.89), 0.95, 0.0, 0, "weave"),
    "crust": ((0.79, 0.53, 0.26), 0.75, 0.0, 0, "crust"),
    "crumb": ((0.96, 0.88, 0.67), 0.9, 0.0, 0, "speckle"),
    "coconut": ((0.44, 0.58, 0.22), 0.45, 0.0, 0, "streaks"),
    "coffee": ((0.19, 0.095, 0.05), 0.12, 0.0, 0, "plain"),
    "juice": ((0.93, 0.50, 0.14), 0.15, 0.0, 0, "plain"),
    "pastry": ((0.90, 0.69, 0.36), 0.55, 0.0, 0, "crust"),
    "rapadura": ((0.57, 0.33, 0.15), 0.6, 0.0, 0, "speckle"),
    "stew": ((0.89, 0.46, 0.13), 0.22, 0.0, 0, "stew"),
    "foam": ((0.93, 0.94, 0.93), 0.85, 0.0, 0, "beads"),
    "rope": ((0.74, 0.63, 0.45), 0.95, 0.0, 0, "rope"),
    "tile": ((0.92, 0.93, 0.92), 0.12, 0.0, 0, "tile"),
    "shell_pink": ((0.95, 0.75, 0.68), 0.25, 0.0, 0, "bands"),
    "shell_cream": ((0.94, 0.87, 0.74), 0.35, 0.0, 0, "bands"),
    "label_red": ((0.76, 0.20, 0.14), 0.4, 0.0, 0, "label"),
    "label_teal": ((0.16, 0.56, 0.54), 0.4, 0.0, 0, "label"),
    "label_yellow": ((0.95, 0.74, 0.22), 0.4, 0.0, 0, "label"),
    "portrait": ((0.80, 0.86, 0.88), 0.35, 0.0, 0, "portrait"),
    "glove": ((0.33, 0.27, 0.21), 0.75, 0.0, 0, "leather"),
    "net": ((0.82, 0.77, 0.62), 0.95, 0.0, 0, "weave"),
    "yellow_paint": ((0.93, 0.70, 0.18), 0.42, 0.0, 0, "paint"),
    "green_paint": ((0.24, 0.45, 0.30), 0.46, 0.0, 0, "paint"),
    "orange": ((0.93, 0.42, 0.14), 0.42, 0.0, 0, "paint"),
    "sleeve": ((0.20, 0.29, 0.36), 0.95, 0.0, 0, "weave"),
    "leaf": ((0.30, 0.48, 0.20), 0.6, 0.0, 0, "streaks"),
    "flesh": ((0.97, 0.96, 0.92), 0.5, 0.0, 0, "fine"),
    "grille": ((0.14, 0.15, 0.16), 0.5, 0.6, 0, "holes"),
    "ledger": ((0.90, 0.84, 0.70), 0.92, 0.0, 0, "writing"),
}
NAMES = list(SWATCHES)


def cell_of(name):
    index = NAMES.index(name)
    return index % CELLS, index // CELLS


def _noise(random, cells, octaves=3, stretch=(1, 1)):
    """Smooth value noise, mean 0, about -1..1."""
    total = np.zeros((SIZE, SIZE))
    weight = 0.0
    for octave in range(octaves):
        columns = max(2, int(cells * 2**octave / stretch[0]))
        rows = max(2, int(cells * 2**octave / stretch[1]))
        grid = random.uniform(-1, 1, (rows, columns)).astype(np.float32)
        layer = Image.fromarray(grid).resize((SIZE, SIZE), Image.Resampling.BICUBIC)
        total += np.asarray(layer) / 2**octave
        weight += 1 / 2**octave
    return total / weight


def _pattern(kind, colour, rough, metal, random):
    """Returns albedo (SIZE, SIZE, 3), roughness and metallic arrays."""
    y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    base = np.ones((SIZE, SIZE, 3)) * np.array(colour)
    roughness = np.full((SIZE, SIZE), rough, dtype=float)
    metallic = np.full((SIZE, SIZE), metal, dtype=float)
    shade = 1.0 + _noise(random, 3) * 0.05
    if kind == "brushed":
        lines = _noise(random, 40, 2, (24, 1))
        shade += lines * 0.07
        roughness += lines * 0.1 + _noise(random, 4) * 0.08
    elif kind in ("scratched", "patina"):
        spots = _noise(random, 7, 4)
        worn = np.clip((_noise(random, 30, 2, (10, 1)) - 0.45) * 3, 0, 1)
        depth = 0.3 if kind == "patina" else 0.12
        shade += spots * depth
        base = base * (1 - worn[..., None] * 0.5) + 0.62 * worn[..., None] * 0.5
        roughness += spots * 0.14
    elif kind == "paint":
        dirt = np.clip(_noise(random, 5, 4) - 0.1, 0, 1)
        shade -= dirt * 0.22
        chips = _noise(random, 16, 3) > 0.62
        base[chips] = (0.42, 0.43, 0.44)
        metallic[chips] = 0.9
        roughness += dirt * 0.25
    elif kind == "wood":
        grain = np.sin((y * 13 + _noise(random, 3, 3, (6, 1)) * 1.6) * np.pi * 2)
        shade += grain * 0.09 + _noise(random, 60, 2, (20, 1)) * 0.1
        roughness += grain * 0.05
    elif kind == "weave":
        threads = np.sin(x * np.pi * 64) * np.sin(y * np.pi * 64)
        shade += threads * 0.08 + _noise(random, 5, 3) * 0.07
    elif kind == "speckle":
        shade += (_noise(random, 26, 2) > 0.25) * -0.16 + _noise(random, 10, 3) * 0.1
    elif kind == "fine":
        shade += _noise(random, 40, 2) * 0.09
        roughness += _noise(random, 8, 3) * 0.08
    elif kind == "leather":
        shade += _noise(random, 28, 3) * 0.16
        roughness += _noise(random, 20, 2) * 0.12
    elif kind == "crust":
        toast = _noise(random, 6, 4)
        base *= 1 - np.clip(toast, 0, 1)[..., None] * np.array([0.25, 0.4, 0.55])
        shade += _noise(random, 22, 2) * 0.1
    elif kind == "streaks":
        shade += _noise(random, 24, 3, (1, 8)) * 0.18
    elif kind == "stew":
        for tint, level in (((0.35, 0.55, 0.2), 0.5), ((0.8, 0.16, 0.08), 0.45), ((0.98, 0.93, 0.82), 0.5)):
            base[_noise(random, 9, 2) > level] = tint
    elif kind == "beads":
        shade += _noise(random, 34, 1) * 0.06
    elif kind == "rope":
        shade += np.sin((x + y * 0.5) * np.pi * 2 * 14) * 0.17
    elif kind == "bands":
        shade += np.sin((x * 6 + _noise(random, 3) * 0.6) * np.pi * 2) * 0.12
    elif kind == "pearl":
        sheen = _noise(random, 3)
        base += np.stack([sheen * 0.05, -sheen * 0.03, sheen * 0.06], -1)
    elif kind == "glassy":
        base += (np.clip(1 - np.hypot(x - 0.35, y - 0.3) * 2.2, 0, 1) ** 2)[..., None] * 0.35
    elif kind == "holes":
        gap = np.hypot((x * 14) % 1 - 0.5, (y * 14) % 1 - 0.5) < 0.3
        shade[gap] = 0.25
    elif kind == "writing":
        _write_lines(base, random)
    elif kind == "label":
        _label(base, x, y, colour)
    elif kind == "tile":
        _tile(base, x, y)
    elif kind == "portrait":
        _portrait(base, x, y)
    return np.clip(base * shade[..., None], 0, 1), np.clip(roughness, 0.03, 1), metallic


def _write_lines(base, random):
    ink = np.array([0.22, 0.25, 0.36])
    for row in range(14, SIZE - 12, 9):
        column = 12
        end = SIZE - int(random.integers(14, 50))
        while column < end:
            length = int(random.integers(5, 16))
            base[row : row + 2, column : min(column + length, end)] = ink
            column += length + 4


def _label(base, x, y, colour):
    """A band with a sun over waves, the sign of the island's bottlers."""
    cream = np.array([0.95, 0.92, 0.82])
    deep = np.array(colour) * 0.55
    base[(y < 0.1) | (y > 0.9)] = cream
    base[np.hypot(x - 0.5, y - 0.42) < 0.2] = cream
    waves = y > 0.62 + 0.035 * np.sin(x * np.pi * 10)
    base[waves & (y < 0.9)] = deep


def _tile(base, x, y):
    """Azulejo: quarter circles and a diamond star, own design."""
    blue = np.array([0.13, 0.29, 0.58])
    pale = np.array([0.47, 0.62, 0.82])
    cx, cy = np.abs(x - 0.5) * 2, np.abs(y - 0.5) * 2
    corner = np.hypot(1 - cx, 1 - cy)
    base[(corner > 0.46) & (corner < 0.56)] = blue
    base[corner < 0.26] = pale
    star = cx + cy
    base[star < 0.5] = blue
    base[star < 0.3] = np.array([0.95, 0.96, 0.95])
    base[(np.maximum(cx, cy) > 0.93)] = blue


def _portrait(base, x, y):
    base[np.hypot(x - 0.5, (y - 0.38) * 0.85) < 0.17] = (0.62, 0.44, 0.33)
    base[(np.hypot((x - 0.5) * 0.8, y - 0.95) < 0.33) & (y > 0.6)] = (0.17, 0.23, 0.3)
    hair = (np.hypot(x - 0.5, (y - 0.33) * 0.9) < 0.18) & (y < 0.31)
    base[hair] = (0.13, 0.1, 0.09)


def write(folder: Path):
    albedo = np.zeros((FULL, FULL, 3))
    orm = np.zeros((FULL, FULL, 3))
    glow = np.zeros((FULL, FULL, 3))
    for name, (colour, rough, metal, emission, kind) in SWATCHES.items():
        random = np.random.default_rng(sum(map(ord, name)))
        paint, roughness, metallic = _pattern(kind, colour, rough, metal, random)
        column, row = cell_of(name)
        area = (slice(row * SIZE, (row + 1) * SIZE), slice(column * SIZE, (column + 1) * SIZE))
        albedo[area] = paint
        orm[area] = np.stack([np.ones_like(roughness), roughness, metallic], -1)
        if emission > 0:
            glow[area] = np.array(colour) * emission
    folder.mkdir(parents=True, exist_ok=True)
    for image, name in ((albedo, "albedo"), (orm, "orm"), (glow, "glow")):
        pixels = (np.clip(image, 0, 1) * 255 + 0.5).astype(np.uint8)
        Image.fromarray(pixels).save(folder / f"item_{name}.png", optimize=True)
