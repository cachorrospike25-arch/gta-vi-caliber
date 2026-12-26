#!/usr/bin/env python3
"""Draws the sky textures of Ilhavera (original, procedural).

  game/environment/sky/cloud_noise.png   128x128x64 tiling volume, 8x8 slices
                                         R Perlin-Worley shape, G/B Worley detail
  game/environment/sky/cloud_map.png     512 tiling map: R coverage, G cloud
                                         type, B cirrus streaks
  game/environment/sky/moon.png          moon albedo (RGB) and disc (A)
  game/environment/sky/milky_way.png     galactic band, R glow, G dust

Needs numpy, numba and Pillow. Run from the repository root:
  python3 tools/environment/sky_textures.py
"""

import pathlib

import numba
import numpy as np
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "game/environment/sky"


@numba.njit(parallel=True, cache=False)
def worley3(width, height, depth, cells_x, cells_y, cells_z, points):
    """Tiling cellular noise: 1 at a feature point, 0 half a cell away."""
    out = np.empty((depth, height, width), np.float32)
    for z in numba.prange(depth):
        for y in range(height):
            for x in range(width):
                px = x / width * cells_x
                py = y / height * cells_y
                pz = z / depth * cells_z
                ix, iy, iz = int(px), int(py), int(pz)
                best = 9.0
                for dz in range(-1, 2):
                    for dy in range(-1, 2):
                        for dx in range(-1, 2):
                            cx, cy, cz = ix + dx, iy + dy, iz + dz
                            p = points[cz % cells_z, cy % cells_y, cx % cells_x]
                            ex = cx + p[0] - px
                            ey = cy + p[1] - py
                            ez = cz + p[2] - pz
                            d = ex * ex + ey * ey + ez * ez
                            if d < best:
                                best = d
                out[z, y, x] = max(1.0 - np.sqrt(best), 0.0)
    return out


@numba.njit(parallel=True, cache=False)
def perlin3(width, height, depth, cx, cy, cz, grads):
    out = np.empty((depth, height, width), np.float32)
    for z in numba.prange(depth):
        pz = z / depth * cz
        iz = int(pz)
        fz = pz - iz
        wz = fz * fz * fz * (fz * (fz * 6 - 15) + 10)
        for y in range(height):
            py = y / height * cy
            iy = int(py)
            fy = py - iy
            wy = fy * fy * fy * (fy * (fy * 6 - 15) + 10)
            for x in range(width):
                px = x / width * cx
                ix = int(px)
                fx = px - ix
                wx = fx * fx * fx * (fx * (fx * 6 - 15) + 10)
                total = 0.0
                for dz in range(2):
                    for dy in range(2):
                        for dx in range(2):
                            g = grads[(iz + dz) % cz, (iy + dy) % cy, (ix + dx) % cx]
                            value = g[0] * (fx - dx) + g[1] * (fy - dy) + g[2] * (fz - dz)
                            weight = (wx if dx else 1 - wx) * (wy if dy else 1 - wy)
                            weight *= wz if dz else 1 - wz
                            total += value * weight
                out[z, y, x] = total
    return out


def make_worley(rng, size, cells):
    w, h, d = size
    counts = (cells, cells, max(cells * d // w, 1))
    points = rng.random((counts[2], counts[1], counts[0], 3))
    return worley3(w, h, d, counts[0], counts[1], counts[2], points)


def make_perlin(rng, size, cells):
    w, h, d = size
    counts = (cells, cells, max(cells * d // w, 1))
    grads = rng.normal(size=(counts[2], counts[1], counts[0], 3))
    grads /= np.linalg.norm(grads, axis=-1, keepdims=True)
    return perlin3(w, h, d, counts[0], counts[1], counts[2], grads)


def remap(value, low, high, new_low, new_high):
    return new_low + (value - low) / (high - low) * (new_high - new_low)


def normalize(value, low=0.5, high=99.5):
    a, b = np.percentile(value, [low, high])
    return np.clip((value - a) / (b - a), 0.0, 1.0)


def cloud_volume(rng):
    size = (128, 128, 64)
    perlin = sum(make_perlin(rng, size, 4 * 2 ** i) * 0.55 ** i for i in range(4))
    perlin = normalize(perlin)
    low = (make_worley(rng, size, 6) * 0.625 + make_worley(rng, size, 12) * 0.25
           + make_worley(rng, size, 24) * 0.125)
    low = normalize(low)
    billowy = np.abs(perlin * 2.0 - 1.0)
    base = perlin * 0.75 + (1.0 - billowy) * 0.25
    shape = np.clip(remap(base, 0.0, 1.0, low * 0.85, 1.0), 0.0, 1.0)
    shape = normalize(shape, 0.2, 99.8)
    mid = normalize(make_worley(rng, size, 10) * 0.6 + make_worley(rng, size, 20) * 0.28
                    + make_worley(rng, size, 40) * 0.12)
    high = normalize(make_worley(rng, size, 20) * 0.6 + make_worley(rng, size, 40) * 0.4)
    volume = np.stack([shape, mid, high], axis=-1)
    rows = [np.concatenate(list(volume[row * 8:row * 8 + 8]), axis=1) for row in range(8)]
    save("cloud_noise.png", np.concatenate(rows, axis=0))


def flat_noise(rng, size, cells, octaves, gain=0.5):
    total = np.zeros((size, size), np.float32)
    for i in range(octaves):
        total += make_perlin(rng, (size, size, 1), cells * 2 ** i)[0] * gain ** i
    return total


def flat_worley(rng, size, cells):
    points = rng.random((1, cells, cells, 3))
    points[..., 2] = 0.0
    return worley3(size, size, 1, cells, cells, 1, points)[0]


def warp(image, dx, dy):
    size = image.shape[0]
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    x, y = (xx + dx) % size, (yy + dy) % size
    x0, y0 = x.astype(int), y.astype(int)
    fx, fy = x - x0, y - y0
    x0, y0 = x0 % size, y0 % size
    x1, y1 = (x0 + 1) % size, (y0 + 1) % size
    return ((image[y0, x0] * (1 - fx) + image[y0, x1] * fx) * (1 - fy)
            + (image[y1, x0] * (1 - fx) + image[y1, x1] * fx) * fy)


def cloud_map(rng):
    size = 512
    cells = normalize(flat_worley(rng, size, 9) * 0.7 + flat_worley(rng, size, 19) * 0.3)
    large = normalize(flat_noise(rng, size, 4, 4))
    coverage = normalize(cells * 0.45 + large * 0.55)
    # Uniform histogram: "coverage 0.4" really covers about 40% of the sky.
    order = np.argsort(np.argsort(coverage, axis=None)).reshape(size, size)
    coverage = order / (size * size - 1.0)
    kind = normalize(flat_noise(rng, size, 3, 3))
    # Cirrus: fibres stretched by high wind, broken into patches.
    streak = np.zeros((size, size), np.float32)
    for i in range(5):
        grads = rng.normal(size=(1, 24 * 2 ** i, 3 * 2 ** i, 3))
        grads /= np.linalg.norm(grads, axis=-1, keepdims=True)
        streak += perlin3(size, size, 1, 3 * 2 ** i, 24 * 2 ** i, 1, grads)[0] * 0.62 ** i
    bend_x = flat_noise(rng, size, 3, 3) * 60.0
    bend_y = flat_noise(rng, size, 3, 3) * 46.0
    streak = normalize(warp(streak, bend_x, bend_y))
    patch = normalize(flat_noise(rng, size, 3, 4))
    cirrus = np.clip(streak * 1.25 - 0.35, 0, 1) * np.clip(patch * 1.9 - 0.65, 0, 1)
    save("cloud_map.png", np.stack([coverage, kind, normalize(cirrus, 0, 99.8)], axis=-1))


def moon(rng):
    size = 512
    yy, xx = (np.mgrid[0:size, 0:size] + 0.5) / size * 2 - 1
    radius = np.sqrt(xx * xx + yy * yy)
    inside = radius < 1.0
    zz = np.sqrt(np.maximum(1 - radius ** 2, 0.0))
    height = np.zeros((size, size))
    for i in range(5):
        height += make_perlin(rng, (size, size, 1), 3 * 2 ** i)[0] * 0.55 ** i
    seas = normalize(height)
    maria = np.clip((seas - 0.52) * 4.2, 0, 1)
    albedo = 0.82 - 0.36 * maria
    albedo += normalize(flat_noise(rng, size, 24, 4)) * 0.12 - 0.06
    relief = np.zeros((size, size))
    for _ in range(620):
        direction = rng.normal(size=3)
        direction[2] = abs(direction[2])
        direction /= np.linalg.norm(direction)
        extent = 0.011 * rng.pareto(1.7) + 0.009
        extent = min(extent, 0.13)
        gap = np.arccos(np.clip(xx * direction[0] + yy * direction[1] + zz * direction[2], -1, 1))
        t = gap / extent
        bowl = np.where(t < 1.0, t * t - 1.0, 0.0) * 0.55
        rim = np.exp(-((t - 1.0) * 5.0) ** 2) * 0.5
        relief += (bowl + rim) * extent
        if extent > 0.05 and rng.random() < 0.5:
            angle = np.arctan2(yy - direction[1], xx - direction[0])
            rays = np.clip(np.sin(angle * rng.integers(9, 17) + rng.random() * 6) - 0.4, 0, 1)
            albedo += rays * np.exp(-t * 0.42) * 0.22 * (t > 0.9)
    slope = np.gradient(relief * 60.0)
    albedo *= 1.0 + np.clip(slope[1] * 0.8 - slope[0] * 0.5, -0.35, 0.35)
    albedo = np.clip(albedo, 0.0, 1.0)
    edge = np.clip((1.0 - radius) * size * 0.35, 0, 1)
    tint = np.array([1.0, 0.985, 0.95])
    rgb = np.where(inside[..., None], albedo[..., None] * tint, 0.6)
    save("moon.png", np.concatenate([rgb, edge[..., None]], axis=-1), size=256)


def milky_way(rng):
    """Equirectangular around the galactic pole: v = 0.5 is the band."""
    w, h = 1024, 256
    grid = np.zeros((h, w), np.float32)
    dust = np.zeros((h, w), np.float32)
    for i in range(6):
        for target, cells in ((grid, 5), (dust, 7)):
            cx, cy = cells * 2 ** i, max(cells * 2 ** i // 3, 1)
            grads = rng.normal(size=(1, cy, cx, 3))
            grads /= np.linalg.norm(grads, axis=-1, keepdims=True)
            target += perlin3(w, h, 1, cx, cy, 1, grads)[0] * 0.58 ** i
    grid, dust = normalize(grid), normalize(dust)
    lat = (np.arange(h) + 0.5) / h * 2 - 1
    lon = np.arange(w) / w * 2 * np.pi
    core = 0.55 + 0.45 * np.cos(lon)
    width = 0.17 + 0.09 * core
    shift = 0.03 * np.sin(lon * 2 + 0.7)
    band = np.exp(-((lat[:, None] - shift) / width) ** 2)
    glow = band * (0.35 + 0.65 * core) * (0.35 + 0.9 * grid)
    lane = np.exp(-((lat[:, None] - shift * 0.6) / (width * 0.33)) ** 2)
    shade = np.clip(lane * (dust * 1.7 - 0.35), 0, 1)
    glow *= 1.0 - 0.8 * shade
    save("milky_way.png", np.stack([np.clip(glow, 0, 1), shade, glow * 0], axis=-1))


def save(name, data, size=None):
    image = Image.fromarray((np.clip(data, 0, 1) * 255 + 0.5).astype(np.uint8))
    if size:
        image = image.resize((size, size), Image.LANCZOS)
    path = OUT / name
    image.save(path, optimize=True)
    print("%-18s %s %.0f KB" % (name, image.size, path.stat().st_size / 1024))


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    cloud_volume(np.random.default_rng(1187))
    cloud_map(np.random.default_rng(77))
    moon(np.random.default_rng(4021))
    milky_way(np.random.default_rng(90210))
