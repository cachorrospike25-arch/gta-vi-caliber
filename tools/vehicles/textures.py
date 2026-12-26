"""Draws the two shared textures of the vehicle shaders.

  python3 tools/vehicles/textures.py

noise.png   256 px, tiles. R: soft dirt noise, G: flakes, B: scratches, A: cracks
glyphs.png  8x8 cells with A-Z, 0-9 and signs for number plates and dials,
            rasterised from DejaVu Sans Condensed Bold (free licence)."""

import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "vehicles", "materials")
SIZE = 256
FONTS = [
    "/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
]
GLYPHS = " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-.%/"


def value_noise(random, cells):
    grid = random.random((cells, cells))
    t = np.arange(SIZE) / SIZE * cells
    i = t.astype(int)
    f = t - i
    f = f * f * (3 - 2 * f)
    a = grid[np.ix_(i, i)]
    b = grid[np.ix_(i, (i + 1) % cells)]
    c = grid[np.ix_((i + 1) % cells, i)]
    d = grid[np.ix_((i + 1) % cells, (i + 1) % cells)]
    fx, fy = f[None, :], f[:, None]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def soft(random):
    total = sum(value_noise(random, 4 * 2**k) * 0.55**k for k in range(6))
    total = (total - total.min()) / np.ptp(total)
    return np.clip((total - 0.5) * 1.25 + 0.5, 0, 1)


def wrapped(draw, points, width, fill):
    for dx in (-SIZE, 0, SIZE):
        for dy in (-SIZE, 0, SIZE):
            draw.line([(x + dx, y + dy) for x, y in points], fill=fill, width=width)


def scratches(random):
    page = Image.new("L", (SIZE, SIZE), 0)
    draw = ImageDraw.Draw(page)
    for _ in range(150):
        x, y = random.random(2) * SIZE
        a = random.normal(0.1, 0.35)
        size = random.uniform(12, 95)
        points = [(x, y), (x + np.cos(a) * size, y + np.sin(a) * size + random.normal(0, 3))]
        wrapped(draw, points, 1, int(random.uniform(60, 255)))
    return np.asarray(page) / 255.0


def cracks(random):
    spots = random.random((46, 2)) * SIZE
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    near = np.full((SIZE, SIZE, 2), 1e9)
    for sx, sy in spots:
        dx = np.abs(xx - sx)
        dy = np.abs(yy - sy)
        d = np.hypot(np.minimum(dx, SIZE - dx), np.minimum(dy, SIZE - dy))
        closer = d < near[..., 0]
        near[..., 1] = np.where(closer, near[..., 0], np.minimum(near[..., 1], d))
        near[..., 0] = np.where(closer, d, near[..., 0])
    return np.clip(1.0 - (near[..., 1] - near[..., 0]) / 2.2, 0, 1)


def noise():
    random = np.random.default_rng(7)
    layers = [soft(random), random.random((SIZE, SIZE)), scratches(random), cracks(random)]
    page = np.stack(layers, axis=-1)
    Image.fromarray((page * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "noise.png"), optimize=True)


def glyphs():
    cell = 64
    page = Image.new("L", (cell * 8, cell * 8), 0)
    path = next(p for p in FONTS if os.path.exists(p))
    font = ImageFont.truetype(path, 66)
    for i, letter in enumerate(GLYPHS):
        tile = Image.new("L", (cell * 2, cell * 2), 0)
        ImageDraw.Draw(tile).text((cell, cell * 1.44), letter, 255, font=font, anchor="ms")
        # Plates use narrow letters: squeeze to the middle of the cell.
        box = tile.crop((cell // 2, cell // 2, cell * 3 // 2, cell * 3 // 2))
        page.paste(box, ((i % 8) * cell, (i // 8) * cell))
    page.filter(ImageFilter.GaussianBlur(0.6)).save(os.path.join(OUT, "glyphs.png"), optimize=True)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    noise()
    glyphs()
