"""Ground material layers (order = Mat.G_* in mat.gd)."""

import numpy as np

from texlib import blur, bricks, fbm, gray, grid, mix, rgb, smooth, solid, white, worley


def asphalt():
    f1, f2, ident = worley(120, 401)
    stone = np.clip(1 - f1 * 1.3, 0, 1)
    broad = fbm(4, 5, 402)
    tone = 0.27 + (broad - 0.5) * 0.07 + stone * ident * 0.17 + (white(403) - 0.5) * 0.04
    return {
        "albedo": gray(tone) * [1.0, 1.0, 1.03],
        "height": stone * (0.4 + ident),
        "rough": 0.86 - 0.1 * stone,
        "relief": 4,
    }


def _veins(freq, seed, width):
    """Thin wandering lines: where fractal noise crosses its middle value."""
    noise = fbm(freq, 6, seed, gain=0.55)
    slope = np.hypot(np.roll(noise, -1, 0) - noise, np.roll(noise, -1, 1) - noise)
    return 1 - smooth(np.abs(noise - 0.5) / np.maximum(slope, 1e-4), width * 0.4, width)


def asphalt_old():
    base = asphalt()
    where = smooth(fbm(3, 4, 414), 0.48, 0.62)
    crack = _veins(2, 411, 2.6) * (0.35 + 0.65 * where)
    crack = np.maximum(crack, _veins(7, 412, 2.0) * where * 0.8)
    x, y = grid()
    # Rectangular repair patches with sealed edges.
    patch = np.zeros_like(x)
    seal = np.zeros_like(x)
    for cx, cy, w, h in ((0.28, 0.3, 0.13, 0.07), (0.72, 0.66, 0.08, 0.16), (0.8, 0.16, 0.1, 0.05)):
        edge = np.maximum(np.abs(x - cx) / w, np.abs(y - cy) / h)
        near = np.minimum((1 - np.abs(x - cx) / w) * w, (1 - np.abs(y - cy) / h) * h)
        patch = np.maximum(patch, (edge < 1) * 1.0)
        seal = np.maximum(seal, (np.abs(near) < 0.006) * 1.0)
    seal = blur(seal, 1.5)
    tone = base["albedo"] * (1.2 - 0.34 * patch + 0.22 * (fbm(5, 5, 416) - 0.5))[..., None]
    tone = mix(tone, rgb("#1a1a1b"), np.clip(crack * 0.75 + seal * 0.7, 0, 1))
    return {
        "albedo": tone,
        "height": base["height"] - crack * 2.2 + patch * 0.8,
        "rough": 0.9 - 0.12 * patch - 0.2 * seal,
        "relief": 5,
    }


def slabs():
    inside, ident, fu, fv = bricks(2, 2, 0.01, 421, offset=0.0, soft=0.012)
    clouds = fbm(6, 6, 422, gain=0.6)
    grit = blur(white(423), 0.8)
    stain = smooth(fbm(8, 5, 424), 0.62, 0.8)
    tone = 0.62 + (ident - 0.5) * 0.07 + (clouds - 0.5) * 0.16 + (grit - 0.5) * 0.2
    tone = tone * (1 - 0.22 * stain) * (0.5 + 0.5 * inside)
    return {
        "albedo": gray(tone) * [1.0, 0.985, 0.95],
        "height": inside * 1.5 + grit * 1.2,
        "rough": 0.88,
        "relief": 4,
    }


def pavers():
    """Interlocking concrete pavers, herringbone feel."""
    inside, ident, fu, fv = bricks(5, 10, 0.07, 431)
    grit = blur(white(432), 0.9)
    warm = mix(rgb("#a4705a"), rgb("#8f8a84"), (ident > 0.55) * 1.0)
    color = warm * (0.78 + 0.28 * ident + 0.3 * (grit - 0.5))[..., None]
    color = color * (0.85 + 0.25 * fbm(4, 4, 433))[..., None]
    return {
        "albedo": mix(rgb("#4d4843"), color, inside),
        "height": inside * 1.6 + grit * 0.7,
        "rough": 0.9,
        "relief": 7,
    }


def _mosaic(dark, seed):
    """Small limestone cubes; dark is a 0..1 mask of basalt cubes."""
    f1, f2, ident = worley(46, seed, jitter=0.55)
    inside = smooth(f2 - f1, 0.05, 0.16)
    # One colour per cube: sample the mask at a blurred threshold.
    pick = smooth(blur(dark, 5), 0.47, 0.53)
    light = mix(rgb("#cfc6b2"), rgb("#ece6d8"), ident)
    stone = mix(rgb("#3a3b3e"), rgb("#55565a"), ident)
    color = mix(light, stone, pick) * (0.86 + 0.2 * fbm(5, 4, seed + 1))[..., None]
    return {
        "albedo": mix(rgb("#7a7264"), color, inside),
        "height": inside * 1.3 + ident * 0.5,
        "rough": 0.74 - 0.16 * inside,
        "relief": 6,
    }


def calcada_tide():
    """Original motif for the seafront: tide lines with passing gulls."""
    x, y = grid()
    crest = np.sin(x * 2 * np.pi) * 0.09 + np.sin(x * 4 * np.pi) * 0.03
    line = np.abs(((y * 2 + crest) % 1) - 0.5)
    band = line < 0.12
    thin = np.abs(line - 0.24) < 0.028
    gx, gy = (x * 2 + 0.25) % 1 - 0.5, ((y * 2 + crest) % 1)
    wing = np.abs(gy - 0.06 + np.abs(gx) * 0.32 - gx * gx * 1.2) < 0.022
    gull = wing & (np.abs(gx) < 0.19)
    return _mosaic((band | thin | gull) * 1.0, 441)


def calcada_grid():
    """Original motif for squares: rope knots on a diagonal net."""
    x, y = grid()
    u, v = (x * 2) % 1 - 0.5, (y * 2) % 1 - 0.5
    ring = np.abs(np.hypot(u, v) - 0.27) < 0.05
    net = np.minimum(np.abs(u - v), np.abs(u + v)) < 0.035
    core = np.hypot(u, v) < 0.09
    outside = np.hypot(u, v) > 0.32
    return _mosaic((ring | (net & outside) | core) * 1.0, 451)


def cobbles():
    inside, ident, fu, fv = bricks(8, 14, 0.16, 461)
    ragged = fbm(40, 3, 462)
    inside = smooth(inside + (ragged - 0.5) * 0.6, 0.3, 0.75)
    dome = np.sqrt(np.clip(np.minimum(np.minimum(fu, 1 - fu), np.minimum(fv, 1 - fv)) * 2, 0, 1))
    tone = 0.36 + ident * 0.18 + (ragged - 0.5) * 0.16
    color = gray(tone) * [1.0, 0.985, 0.96]
    return {
        "albedo": mix(rgb("#4b4436"), color, inside),
        "height": inside * 0.8 + dome * 1.6,
        "rough": 0.84,
        "relief": 10,
    }


def dirt():
    broad = fbm(4, 7, 471, gain=0.62)
    fine = fbm(32, 4, 474, gain=0.6)
    f1, f2, ident = worley(44, 472, jitter=1.0)
    pebble = smooth(0.2 + ident * 0.22 - f1, 0.0, 0.12) * (ident > 0.6) * smooth(fine, 0.4, 0.6)
    color = mix(rgb("#86593a"), rgb("#b88a5e"), broad * 0.7 + fine * 0.3)
    color = mix(color, mix(rgb("#7d7061"), rgb("#b5a78f"), ident), pebble * 0.55)
    return {
        "albedo": color * (0.9 + 0.2 * white(473))[..., None],
        "height": broad * 2 + fine * 1.4 + pebble,
        "rough": 0.96,
        "relief": 8,
    }


def gravel():
    f1, f2, ident = worley(42, 481)
    g1, g2, other = worley(80, 482)
    stone = smooth(f2 - f1, 0.02, 0.32)
    tone = 0.36 + ident * 0.34 + (other - 0.5) * 0.1
    color = gray(tone * (0.45 + 0.55 * stone)) * [1.0, 0.97, 0.91]
    return {
        "albedo": color,
        "height": stone * (0.6 + ident) * 2,
        "rough": 0.92,
        "relief": 8,
    }


def _blades(seed, dark, light, dry, amount):
    a = fbm(80, 3, seed, aspect=2.2)
    b = fbm(110, 2, seed + 1, aspect=0.6)
    c = fbm(60, 3, seed + 2)
    blade = np.maximum(a, b) * 0.7 + c * 0.3
    broad = fbm(5, 5, seed + 3)
    color = mix(rgb(dark), rgb(light), smooth(blade, 0.35, 0.8))
    color = mix(color, rgb(dry), smooth(broad + (c - 0.5) * 0.4, 0.5, 0.8) * amount)
    return {
        "albedo": color * (0.72 + 0.5 * blade)[..., None],
        "height": blade * 2.4,
        "rough": 0.92,
        "relief": 8,
    }


def grass():
    return _blades(491, "#33481f", "#6d8a3a", "#8f8f4c", 0.35)


def dry_grass():
    return _blades(501, "#6b5c30", "#b3a25c", "#cdb878", 0.6)


def rock():
    """Weathered stone: tilted strata broken by ridged fractures."""
    x, y = grid()
    warp = (fbm(3, 5, 511) - 0.5) * 0.5
    bands = fbm(3, 7, 512, aspect=0.2, gain=0.62)
    ridged = 1 - np.abs(fbm(5, 7, 513, gain=0.6) * 2 - 1)
    ridged2 = 1 - np.abs(fbm(11, 5, 516, gain=0.6) * 2 - 1)
    step = (y * 9 + warp * 5) % 1
    ledge = smooth(step, 0.0, 0.12) * (1 - step) * 1.1
    height = ridged * 1.5 + bands * 1.2 + ledge * 0.7 + ridged2 * 0.5
    height = (height - height.min()) / np.ptp(height)
    crack = np.maximum(_veins(3, 514, 3.0), _veins(8, 517, 2.0) * 0.6)
    tone = np.clip(height * 1.15, 0, 1)
    color = mix(rgb("#4f4a45"), rgb("#aaa294"), tone)
    color = mix(color, rgb("#8d7452"), smooth(fbm(4, 5, 515), 0.55, 0.75) * 0.4)
    color = mix(color, rgb("#6c7350"), smooth(fbm(6, 5, 518), 0.62, 0.78) * 0.35)
    return {
        "albedo": color * (1 - 0.4 * crack)[..., None],
        "height": height * 3.4 - crack * 0.5,
        "rough": 0.9,
        "relief": 13,
    }


def sand():
    x, y = grid()
    bend = (fbm(3, 3, 521) - 0.5) * 1.6
    ripple = np.sin((y * 22 + bend * 3 + np.sin(x * 2 * np.pi) * 0.4) * 2 * np.pi) * 0.5 + 0.5
    ripple = ripple * smooth(fbm(3, 3, 522), 0.42, 0.65)
    grain = white(523)
    tone = mix(rgb("#cdb083"), rgb("#ead6a9"), fbm(4, 4, 524))
    return {
        "albedo": tone * (0.92 + 0.1 * grain + 0.05 * ripple)[..., None],
        "height": ripple * 1.2 + grain * 0.4 + fbm(9, 4, 525) * 1.4,
        "rough": 0.95,
        "relief": 5,
    }


def forest_floor():
    f1, f2, ident = worley(26, 531, jitter=1.0)
    g1, g2, other = worley(40, 532, jitter=1.0)
    leaf = np.clip(1 - f1 * 1.2, 0, 1) + ident * 0.4
    litter = mix(rgb("#4a3524"), rgb("#94683c"), ident) * np.clip(leaf, 0.3, 1)[..., None]
    soil = rgb("#3a2d20") * (0.7 + 0.6 * fbm(20, 4, 533))[..., None]
    cover = smooth(fbm(5, 5, 534), 0.35, 0.6)
    moss = smooth(fbm(4, 5, 535), 0.55, 0.72)
    color = mix(soil, litter, cover)
    color = mix(color, rgb("#4f6a2c") * (0.6 + 0.6 * other)[..., None], moss * 0.8)
    return {"albedo": color, "height": leaf * cover * 1.5 + moss, "rough": 0.94, "relief": 9}


def soil():
    """Ploughed rows running along v."""
    x, y = grid()
    row = np.cos(x * 4 * 2 * np.pi) * 0.5 + 0.5
    clod = fbm(26, 5, 541, gain=0.6)
    color = mix(rgb("#54361f"), rgb("#8b5d38"), clod) * (0.72 + 0.38 * row)[..., None]
    return {"albedo": color, "height": row * 3 + clod * 2, "rough": 0.97, "relief": 9}


def poured():
    """Industrial concrete ground with joints and oil marks."""
    inside, ident, fu, fv = bricks(1, 1, 0.004, 551, offset=0.0, soft=0.005)
    clouds = fbm(4, 7, 552, gain=0.6)
    oil = smooth(fbm(6, 4, 553), 0.68, 0.8)
    f1, f2, _ = worley(5, 554)
    crack = (1 - smooth(f2 - f1, 0.0, 0.012)) * smooth(fbm(3, 3, 555), 0.5, 0.6)
    tone = (0.56 + (clouds - 0.5) * 0.2) * (1 - 0.4 * oil) * (1 - 0.5 * crack)
    tone = tone * (0.55 + 0.45 * inside)
    return {
        "albedo": gray(tone) * [1.0, 0.99, 0.95],
        "height": clouds * 0.6 + inside - crack,
        "rough": 0.84 - 0.3 * oil,
        "relief": 4,
    }


LAYERS = [
    asphalt,
    asphalt_old,
    slabs,
    pavers,
    calcada_tide,
    cobbles,
    dirt,
    gravel,
    grass,
    dry_grass,
    rock,
    sand,
    forest_floor,
    soil,
    poured,
    calcada_grid,
]

assert solid is not None
