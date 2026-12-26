"""Strand sheet for the hair cards: R tone, G coverage, B depth, A sideways slope."""

import numpy as np
from PIL import Image

from export_bodies import ASSETS
from hair import COLUMNS

WIDTH, HEIGHT = 128, 512


def strands(random, count, spread, thick, tip, wave=0.0, waves=1.0, clump=0.0):
    """Draws hairs from top (root) to bottom; later ones lie on top."""
    v = np.linspace(0, 1, HEIGHT)
    x = np.arange(WIDTH)
    tone, cover = np.full((HEIGHT, WIDTH), 0.35), np.zeros((HEIGHT, WIDTH))
    depth, slope = np.zeros((HEIGHT, WIDTH)), np.full((HEIGHT, WIDTH), 0.5)
    phase0 = random.uniform(0, 6.28)
    centres = random.uniform(0.5 - spread, 0.5 + spread, count)
    ends = 1 - tip * random.uniform(0, 1, count) ** 1.4
    for i in range(count):
        phase = phase0 + random.normal(0, 0.5)
        drift = random.normal(0, 0.05)
        path = centres[i] + drift * v**2 + wave * np.sin(v * waves * 6.28 + phase) * np.minimum(v * 4, 1)
        path += clump * (0.5 - centres[i]) * v**1.5
        width = thick * random.uniform(0.6, 1.4) * np.clip((ends[i] - v) / 0.18, 0, 1) ** 0.6
        d = (x[None, :] - path[:, None] * WIDTH) / np.maximum(width[:, None] * WIDTH, 0.35)
        inside = np.clip((1.0 - np.abs(d)) * 2.2, 0, 1) * (v[:, None] < ends[i]) * (width[:, None] > 1e-4)
        level = 0.35 + 0.65 * (i + 1) / count
        light = np.clip(random.normal(0.55, 0.16), 0.15, 1.0)
        tone = tone * (1 - inside) + light * inside
        depth = depth * (1 - inside) + level * (1 - 0.35 * d**2) * inside
        slope = slope * (1 - inside) + np.clip(0.5 + d * 0.45, 0, 1) * inside
        cover = np.maximum(cover, inside)
    edge = np.clip(np.minimum(x, WIDTH - 1 - x) / 3.0, 0, 1)
    return np.stack([tone, cover * edge, np.clip(depth, 0, 1), slope], axis=-1)


def braid():
    """Three-strand pattern that repeats along V."""
    v, u = np.mgrid[0:HEIGHT, 0:WIDTH]
    v = v / HEIGHT * 8
    # The tube shows the pattern twice around.
    side = (u / WIDTH * 2) % 1.0
    lean = np.abs(side - 0.5) * 2
    row = (v + lean * 0.75) % 1.0
    bump = np.sin(np.pi * row) ** 0.7
    fibre = 0.5 + 0.5 * np.sin((side * 34 + row * 9 * np.sign(side - 0.5)) * 2.0)
    tone = 0.38 + 0.22 * fibre
    depth = np.clip(0.18 + 0.82 * bump * (0.75 + 0.25 * lean), 0, 1)
    slope = np.clip(0.5 + 0.35 * np.cos(np.pi * row), 0, 1)
    return np.stack([tone, np.ones_like(tone), depth, slope], axis=-1)


def main():
    random = np.random.RandomState(6)
    columns = []
    for _ in range(3):
        columns.append(strands(random, 190, 0.47, 0.012, 0.45))
    for _ in range(2):
        columns.append(strands(random, 70, 0.44, 0.011, 0.75, clump=0.55))
    for _ in range(2):
        columns.append(strands(random, 95, 0.33, 0.012, 0.30, wave=0.085, waves=2.6))
    columns.append(braid())
    image = np.concatenate(columns, axis=1)
    data = (np.clip(image, 0, 1) * 255 + 0.5).astype(np.uint8)
    path = ASSETS / "hair" / "strands.png"
    path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(data, "RGBA").save(path, optimize=True)
    print("strands.png", path.stat().st_size // 1024, "kB")
    assert len(columns) == COLUMNS


if __name__ == "__main__":
    main()
