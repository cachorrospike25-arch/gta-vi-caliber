"""Wall, roof and interior material layers (order = Mat.W_* in mat.gd).

Layers meant for tinting are near white and neutral, so the vertex colour
decides the paint. relief is the height range in pixels.
"""

import numpy as np
from PIL import Image, ImageDraw

from texlib import (
    SIZE,
    blur,
    bricks,
    fbm,
    gray,
    grid,
    mix,
    perlin,
    rgb,
    smooth,
    solid,
    white,
    worley,
)

CC0 = "/home/user/open-theft-auto/assets/textures/architecture/"


def _scan(name, kind, stack=False):
    image = Image.open(f"{CC0}{name}_1K-JPG_{kind}.jpg")
    image = image.convert("L" if kind == "Roughness" else "RGB")
    data = np.asarray(image, float) / 255
    return np.concatenate([data, data], 0) if stack else data


def _streaks(seed, strength=1.0):
    """Vertical water stains, 0..1."""
    runs = fbm(26, 3, seed, aspect=13.0)
    body = fbm(5, 3, seed + 7)
    return smooth(runs, 0.52, 0.8) * smooth(body, 0.42, 0.7) * strength


def stucco():
    broad = fbm(4, 4, 11)
    grain = blur(white(12), 1.1)
    grain = (grain - grain.min()) / np.ptp(grain)
    trowel = fbm(9, 4, 13, aspect=0.45)
    height = grain * 0.35 + trowel * 0.9
    tone = 0.9 + (broad - 0.5) * 0.09 + (grain - 0.5) * 0.05
    return {"albedo": gray(tone), "height": height, "rough": 0.86 + (broad - 0.5) * 0.1, "relief": 5}


def stucco_worn():
    base = stucco()
    stain = _streaks(21)
    f1, f2, _ = worley(7, 22)
    crack = (1 - smooth(f2 - f1, 0.0, 0.022)) * smooth(fbm(5, 3, 23), 0.5, 0.62)
    fallen = smooth(fbm(4, 5, 24, gain=0.6), 0.66, 0.69)
    tone = base["albedo"] * (0.97 - 0.25 * stain)[..., None]
    tone = mix(tone, rgb("#9a8f80") * (0.8 + 0.3 * fbm(30, 3, 25))[..., None], fallen * 0.85)
    tone = tone * (1 - 0.5 * crack)[..., None]
    height = base["height"] - crack * 1.4 - fallen * 2.2
    return {"albedo": tone, "height": height, "rough": 0.9, "relief": 6}


def brick():
    albedo = _scan("Bricks051", "Color")
    tone = albedo.mean(-1, keepdims=True)
    # Slightly calmer than the scan so vertex colours can shift it.
    albedo = mix(albedo, tone * np.array([1.18, 0.98, 0.88]), 0.35)
    normal = _scan("Bricks051", "NormalGL")[..., :2] * 2 - 1
    return {"albedo": albedo, "normal": normal, "rough": _scan("Bricks051", "Roughness")}


def brick_hollow():
    inside, ident, fu, fv = bricks(5, 10, 0.16, 31)
    ragged = fbm(40, 3, 32)
    inside = smooth(inside + (ragged - 0.5) * 0.7, 0.35, 0.65)
    groove = smooth(np.abs((fv * 5) % 1 - 0.5), 0.3, 0.42) * smooth(fv, 0.05, 0.12)
    clay = mix(rgb("#b8623a"), rgb("#cf8152"), ident)
    clay = clay * (0.86 + 0.28 * fbm(18, 4, 33))[..., None] * (1 - 0.22 * groove)[..., None]
    joint = rgb("#a39c90") * (0.8 + 0.4 * fbm(30, 4, 34))[..., None]
    smear = smooth(fbm(8, 4, 35), 0.62, 0.8) * 0.5
    albedo = mix(mix(joint, clay, inside), joint, smear * inside)
    height = inside * (1.0 - 0.35 * groove) + ragged * 0.35
    return {"albedo": albedo, "height": height, "rough": 0.92, "relief": 9}


def concrete():
    albedo = _scan("Concrete034", "Color", True)
    normal = _scan("Concrete034", "NormalGL", True)[..., :2] * 2 - 1
    tone = albedo * (0.94 + 0.16 * fbm(3, 4, 41))[..., None] * 1.12
    return {
        "albedo": tone * (1 - 0.14 * _streaks(42))[..., None],
        "normal": normal,
        "rough": _scan("Concrete034", "Roughness", True) * 0.4 + 0.5,
    }


def concrete_panel():
    x, y = grid()
    columns, rows = 2, 4
    edge_x = np.abs((x * columns + 0.5) % 1 - 0.5) / columns
    edge_y = np.abs((y * rows + 0.5) % 1 - 0.5) / rows
    joint = 1 - smooth(np.minimum(edge_x, edge_y), 0.0022, 0.0045)
    hx = np.abs((x * columns * 2) % 1 - 0.5) / columns / 2
    hy = np.abs((y * rows) % 1 - 0.5) / rows
    hole = 1 - smooth(np.hypot(hx, hy), 0.0045, 0.0065)
    ident = np.random.default_rng(5).random((rows, columns))
    panel = ident[(y * rows).astype(int) % rows, (x * columns).astype(int) % columns]
    clouds = fbm(5, 6, 51, gain=0.6)
    tone = 0.72 + (clouds - 0.5) * 0.22 + (panel - 0.5) * 0.07
    tone = tone * (1 - 0.55 * joint) * (1 - 0.6 * hole) * (1 - 0.2 * _streaks(52))
    height = clouds * 0.5 - joint * 1.6 - hole * 2.0 + blur(white(53), 1.0) * 0.25
    return {"albedo": gray(tone) * [1.0, 0.99, 0.965], "height": height, "rough": 0.78, "relief": 6}


def pastilha():
    inside, ident, fu, fv = bricks(32, 32, 0.16, 61, offset=0.0)
    tone = 0.84 + 0.16 * ident
    albedo = mix(rgb("#8d8a84"), gray(tone), inside)
    dirt = fbm(5, 4, 62)
    albedo = albedo * (0.9 + 0.14 * dirt)[..., None]
    tilt = (ident - 0.5) * 0.5 * (fu - 0.5)
    return {
        "albedo": albedo,
        "height": inside * 0.8 + tilt,
        "rough": 0.75 - 0.5 * inside,
        "relief": 5,
    }


def azulejo():
    """Original motif: gull wings turning around a sun, four tiles per repeat."""
    x, y = grid()
    n = 4
    u, v = (x * n) % 1, (y * n) % 1
    ix, iy = (x * n).astype(int), (y * n).astype(int)
    # Quarter-turn alternate tiles so motifs meet in circles.
    turned = (ix + iy) % 2 == 1
    a = np.where(turned, 1 - v, u)
    b = np.where(turned, u, v)
    ring = np.hypot(a, b)
    wing = smooth(0.055 - np.abs(ring - 0.62), 0.0, 0.012)
    wing2 = smooth(0.028 - np.abs(ring - 0.78), 0.0, 0.012)
    sun = smooth(0.24 - ring, 0.0, 0.012)
    back = np.hypot(1 - a, 1 - b)
    leaf = smooth(0.30 - back, 0, 0.012) * (1 - smooth(0.2 - back, 0, 0.012))
    diamond = smooth(0.075 - (np.abs(a - 0.5) + np.abs(b - 0.5)) * 0.7, 0, 0.01)
    color = solid(rgb("#f1ede2"))
    color = mix(color, rgb("#2b5c8a"), np.clip(wing + leaf, 0, 1))
    color = mix(color, rgb("#3fa7a0"), wing2)
    color = mix(color, rgb("#d9a441"), sun)
    color = mix(color, rgb("#2b5c8a"), diamond)
    edge = np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v))
    inside = smooth(edge, 0.006, 0.014)
    ident = np.random.default_rng(71).random((n, n))[iy % n, ix % n]
    color = color * (0.93 + 0.1 * ident)[..., None] * (0.95 + 0.08 * fbm(8, 4, 72))[..., None]
    color = mix(rgb("#8f897d"), color, inside)
    craze = fbm(24, 3, 73) * 0.1
    height = inside + craze + (ident - 0.5) * (u - 0.5) * 0.4
    return {"albedo": color, "height": height, "rough": 0.8 - 0.62 * inside, "relief": 4}


def ashlar():
    inside, ident, fu, fv = bricks(3, 6, 0.05, 81)
    bevel = smooth(np.minimum(np.minimum(fu, 1 - fu) * 2, np.minimum(fv, 1 - fv)), 0.0, 0.1)
    grain = fbm(14, 6, 82, gain=0.62)
    tone = 0.74 + (ident - 0.5) * 0.14 + (grain - 0.5) * 0.24
    tone = tone * (0.55 + 0.45 * inside) * (1 - 0.18 * _streaks(83))
    return {
        "albedo": gray(tone) * [1.0, 0.975, 0.92],
        "height": bevel * 1.4 + grain * 0.7,
        "rough": 0.85,
        "relief": 9,
    }


def rubble():
    f1, f2, ident = worley(7, 91, jitter=0.75, cells_y=9)
    gap = f2 - f1
    inside = smooth(gap + (fbm(24, 4, 92) - 0.5) * 0.12, 0.06, 0.14)
    grain = fbm(20, 5, 93, gain=0.6)
    warm = mix(rgb("#8c8274"), rgb("#b3a58d"), ident)
    cool = mix(rgb("#75777a"), rgb("#9a968c"), ident)
    pick = ((ident * 7.13) % 1) > 0.5
    stone = np.where(pick[..., None], warm, cool) * (0.72 + 0.5 * grain)[..., None]
    joint = rgb("#6f685d") * (0.7 + 0.4 * grain)[..., None]
    dome = np.sqrt(np.clip(gap, 0, 1)) * 1.4
    return {
        "albedo": mix(joint, stone, inside),
        "height": inside * 0.8 + dome + grain * 0.6,
        "rough": 0.9,
        "relief": 12,
    }


def corrugated():
    x, y = grid()
    wave = np.cos(x * 16 * 2 * np.pi) * 0.5 + 0.5
    seam = 1 - smooth(np.abs((y * 2 + 0.5) % 1 - 0.5), 0.002, 0.006)
    rust = smooth(fbm(6, 6, 101, gain=0.6), 0.6, 0.78) * smooth(_streaks(102) + 0.3, 0.2, 0.7)
    tone = 0.86 + (fbm(5, 4, 103) - 0.5) * 0.12
    albedo = gray(tone * (1 - 0.35 * seam) * (0.86 + 0.14 * wave))
    albedo = mix(albedo, rgb("#7c4527"), rust * 0.8)
    return {
        "albedo": albedo,
        "height": wave * 4 + seam * 0.6,
        "rough": 0.45 + 0.45 * rust + 0.1 * fbm(9, 3, 104),
        "relief": 5,
    }


def metal_panel():
    x, y = grid()
    edge = np.minimum(
        np.abs((x * 2 + 0.5) % 1 - 0.5) / 2, np.abs((y * 4 + 0.5) % 1 - 0.5) / 4
    )
    seam = 1 - smooth(edge, 0.0018, 0.0042)
    dent = fbm(4, 3, 111)
    ident = np.random.default_rng(9).random((4, 2))
    panel = ident[(y * 4).astype(int) % 4, (x * 2).astype(int) % 2]
    tone = (0.88 + (panel - 0.5) * 0.05 + (dent - 0.5) * 0.05) * (1 - 0.6 * seam)
    return {
        "albedo": gray(tone * (1 - 0.1 * _streaks(112))),
        "height": dent * 1.2 - seam * 1.5,
        "rough": 0.34 + 0.12 * fbm(7, 4, 113),
        "relief": 4,
    }


def planks():
    x, y = grid()
    n = 8
    index = (x * n).astype(int)
    u = (x * n) % 1
    rng = np.random.default_rng(121)
    ident = rng.random(n)[index]
    shift = rng.random(n)[index]
    grain = fbm(70, 3, 122, aspect=22)
    knots, _, _ = worley(6, 123, cells_y=3)
    knot = 1 - smooth(knots, 0.05, 0.14)
    seam_y = 1 - smooth(np.abs((y + shift + 0.5) % 1 - 0.5), 0.0015, 0.004)
    gap = 1 - smooth(np.minimum(u, 1 - u), 0.02, 0.05)
    tone = 0.8 + (ident - 0.5) * 0.14 + (grain - 0.5) * 0.3 - knot * 0.25
    tone = tone * (1 - 0.7 * np.maximum(gap, seam_y))
    return {
        "albedo": gray(tone) * [1.0, 0.975, 0.94],
        "height": grain * 1.1 - gap * 3 - seam_y * 2,
        "rough": 0.78,
        "relief": 6,
    }


def slats():
    x, y = grid()
    n = 12
    index = (y * n).astype(int)
    v = (y * n) % 1
    ident = np.random.default_rng(131).random(n)[index]
    grain = fbm(5, 4, 132, aspect=0.05)
    body = smooth(np.minimum(v - 0.12, 0.88 - v), 0.0, 0.05)
    wood = mix(rgb("#8a5a34"), rgb("#a9764a"), ident) * (0.7 + 0.6 * grain)[..., None]
    return {
        "albedo": mix(rgb("#1c1410"), wood, body),
        "height": body * 3 + grain * 0.6,
        "rough": 0.6 + 0.35 * (1 - body),
        "relief": 8,
    }


def roof_tile():
    albedo = _scan("RoofingTiles010", "Color")
    normal = _scan("RoofingTiles010", "NormalGL")[..., :2] * 2 - 1
    tone = albedo.max(-1)
    moss = np.clip((albedo[..., 1] - albedo[..., 2]) * 3.0, 0, 1)
    tone = np.clip(tone * 1.45 + 0.12, 0, 1)
    tint = mix(gray(tone), rgb("#6f6a4a") * (0.7 + 0.5 * tone)[..., None], moss * 0.55)
    weather = fbm(7, 5, 141)
    return {
        "albedo": tint * (0.84 + 0.28 * weather)[..., None],
        "normal": normal * 0.9,
        "rough": 0.82,
    }


def gravel_roof():
    f1, f2, ident = worley(70, 151)
    stone = smooth(f2 - f1, 0.05, 0.3)
    cover = smooth(fbm(3, 5, 152), 0.35, 0.6)
    x, y = grid()
    seam = 1 - smooth(np.abs((x * 3 + 0.5) % 1 - 0.5), 0.004, 0.01)
    felt = 0.36 + (fbm(6, 5, 153) - 0.5) * 0.16 - seam * 0.1
    pebbles = 0.42 + ident * 0.34 * stone
    tone = felt * (1 - cover) + pebbles * cover
    return {
        "albedo": gray(tone) * [1.0, 0.985, 0.95],
        "height": stone * cover * 1.6 + seam * 0.6 * (1 - cover),
        "rough": 0.93,
        "relief": 5,
    }


def cobogo():
    """Pierced block screen: four petals per block."""
    x, y = grid()
    n = 6
    u, v = (x * n) % 1 - 0.5, (y * n) % 1 - 0.5
    petals = np.minimum(
        np.hypot(np.abs(u) - 0.21, np.abs(v) - 0.21) - 0.165, np.hypot(u, v) - 0.1
    )
    hole = 1 - smooth(petals, -0.02, 0.02)
    edge = 1 - smooth(0.5 - np.maximum(np.abs(u), np.abs(v)), 0.01, 0.03)
    tone = (0.9 + (fbm(9, 4, 161) - 0.5) * 0.12) * (1 - 0.25 * edge)
    inner = smooth(petals, -0.16, 0.0)
    albedo = gray(tone * (1 - hole) + hole * (0.05 + 0.2 * inner))
    return {"albedo": albedo, "height": -hole * 2.2 - edge * 0.5, "rough": 0.8, "relief": 9}


def rust():
    broad = fbm(4, 7, 171, gain=0.62)
    fine = fbm(24, 5, 172)
    color = mix(rgb("#4e2a1b"), rgb("#a4582c"), smooth(broad, 0.3, 0.7))
    color = mix(color, rgb("#c98546"), smooth(fine, 0.6, 0.85) * 0.6)
    paint = smooth(fbm(5, 5, 173), 0.58, 0.63)
    color = mix(color, rgb("#6d7578") * (0.9 + 0.2 * fine)[..., None], paint * 0.75)
    color = color * (1 - 0.3 * _streaks(174))[..., None]
    return {
        "albedo": color,
        "height": fine * 0.8 + paint * 0.6 + broad * 0.6,
        "rough": 0.88 - 0.3 * paint,
        "relief": 6,
    }


def terrazzo():
    f1, f2, ident = worley(46, 181)
    chip = smooth(f2 - f1, 0.1, 0.16) * (ident > 0.35)
    base = rgb("#cfc9bd") * (0.95 + 0.08 * fbm(6, 4, 182))[..., None]
    tones = np.array([rgb(c) for c in ("#8d8578", "#f1ece2", "#6b7378", "#b0764f", "#a7a295")])
    chips = tones[(ident * 4.99).astype(int)]
    return {
        "albedo": mix(base, chips, chip),
        "height": chip * 0.1,
        "rough": 0.22 + 0.1 * fbm(5, 3, 183),
        "relief": 1,
    }


def floor_tile():
    inside, ident, fu, fv = bricks(4, 4, 0.014, 191, offset=0.0, soft=0.012)
    vein = fbm(5, 6, 192, gain=0.62)
    tone = 0.86 + (ident - 0.5) * 0.05 + (vein - 0.5) * 0.12
    albedo = mix(rgb("#87827a"), gray(tone), inside)
    return {"albedo": albedo, "height": inside, "rough": 0.7 - 0.5 * inside, "relief": 3}


def wood_floor():
    inside, ident, fu, fv = bricks(2, 14, 0.03, 201, offset=0.37)
    grain = fbm(5, 5, 202, aspect=0.035)
    wood = mix(rgb("#7a4c2b"), rgb("#a8743f"), ident) * (0.74 + 0.52 * grain)[..., None]
    return {
        "albedo": wood * (0.4 + 0.6 * inside)[..., None],
        "height": inside + grain * 0.3,
        "rough": 0.42 + 0.2 * grain,
        "relief": 3,
    }


def fabric():
    x, y = grid()
    n = 64
    warp = np.abs(np.sin(x * n * np.pi))
    weft = np.abs(np.sin(y * n * np.pi))
    over = ((x * n).astype(int) + (y * n).astype(int)) % 2
    thread = np.where(over == 1, warp, weft)
    tone = 0.74 + thread * 0.2 + (fbm(6, 4, 211) - 0.5) * 0.1
    return {"albedo": gray(tone), "height": thread, "rough": 0.95, "relief": 3}


def goods():
    """Six shelves of invented packages, seen from the front."""
    image = Image.new("RGB", (SIZE, SIZE), (46, 42, 40))
    height = Image.new("L", (SIZE, SIZE), 0)
    draw, bump = ImageDraw.Draw(image), ImageDraw.Draw(height)
    rng = np.random.default_rng(221)
    palette = ["#c8452f", "#e3b23c", "#2f7f8c", "#f1ead9", "#5a8f4d", "#d87f3a", "#34506e",
               "#a83e5b", "#8fb9c4", "#efe0a8", "#6b4a86", "#e8e4da"]
    rows = 6
    step = SIZE // rows
    for row in range(rows):
        base = (row + 1) * step - 16
        cursor = 4
        while cursor < SIZE - 8:
            kind = rng.integers(0, 4)
            width = int(rng.integers(24, 62))
            tall = int(rng.integers(int(step * 0.45), int(step * 0.8)))
            first = tuple(int(c * 255) for c in rgb(palette[rng.integers(len(palette))]))
            second = tuple(int(c * 255) for c in rgb(palette[rng.integers(len(palette))]))
            for _ in range(int(rng.integers(2, 6))):
                if cursor + width > SIZE - 4:
                    break
                box = [cursor, base - tall, cursor + width - 3, base]
                if kind == 0:  # bottle
                    neck = width // 3
                    draw.rectangle([box[0] + neck, box[1], box[2] - neck, box[3]], fill=second)
                    draw.rounded_rectangle(
                        [box[0], base - int(tall * 0.68), box[2], base], width // 4, fill=first
                    )
                    bump.rounded_rectangle(
                        [box[0], base - int(tall * 0.68), box[2], base], width // 4, fill=220
                    )
                else:
                    draw.rounded_rectangle(box, 3 if kind != 1 else width // 5, fill=first)
                    bump.rounded_rectangle(box, 3 if kind != 1 else width // 5, fill=235)
                label = base - int(tall * 0.55)
                draw.rectangle([box[0] + 3, label, box[2] - 3, label + tall // 4], fill=second)
                draw.line([box[0] + 7, label + 6, box[2] - 7, label + 6], fill=first, width=3)
                draw.line([box[2] - 1, box[1] + 3, box[2] - 1, base], fill=(30, 26, 25), width=2)
                cursor += width
            cursor += int(rng.integers(2, 12))
        draw.rectangle([0, base, SIZE, base + 15], fill=(214, 209, 198))
        bump.rectangle([0, base, SIZE, base + 15], fill=255)
        for tag in range(int(rng.integers(10, 30)), SIZE, 74):
            draw.rectangle([tag, base + 3, tag + 26, base + 12], fill=(238, 205, 90))
    albedo = np.asarray(image, float) / 255
    shade = np.asarray(height, float) / 255
    depth = blur(shade, 7)
    albedo = albedo * (0.55 + 0.45 * depth)[..., None]
    return {"albedo": albedo, "height": blur(shade, 1.2), "rough": 0.55, "relief": 8}


def smooth_paint():
    tone = 0.93 + (fbm(5, 4, 231) - 0.5) * 0.05
    scratch = smooth(fbm(60, 2, 232, aspect=0.1), 0.78, 0.9) * 0.05
    return {
        "albedo": gray(tone - scratch),
        "height": fbm(6, 3, 233),
        "rough": 0.42 + (fbm(9, 4, 234) - 0.5) * 0.16,
        "relief": 1.2,
    }


def books():
    image = Image.new("RGB", (SIZE, SIZE), (40, 28, 20))
    height = Image.new("L", (SIZE, SIZE), 0)
    draw, bump = ImageDraw.Draw(image), ImageDraw.Draw(height)
    rng = np.random.default_rng(241)
    palette = ["#6e2f26", "#25465e", "#3f5a3c", "#8a6b3c", "#d9cfb8", "#4b3a5c", "#a65b36", "#222f38"]
    rows = 5
    step = SIZE // rows
    for row in range(rows):
        base = (row + 1) * step - 22
        cursor = 2
        while cursor < SIZE - 10:
            width = int(rng.integers(12, 34))
            tall = int(rng.integers(int(step * 0.55), int(step * 0.84)))
            color = tuple(int(c * 255) for c in rgb(palette[rng.integers(len(palette))]))
            draw.rectangle([cursor, base - tall, cursor + width - 2, base], fill=color)
            bump.rectangle([cursor + 1, base - tall, cursor + width - 3, base], fill=230)
            band = base - int(tall * rng.uniform(0.6, 0.85))
            draw.rectangle([cursor + 2, band, cursor + width - 4, band + 8], fill=(205, 178, 110))
            cursor += width
        draw.rectangle([0, base, SIZE, base + 21], fill=(112, 74, 44))
        bump.rectangle([0, base, SIZE, base + 21], fill=255)
    albedo = np.asarray(image, float) / 255
    shade = np.asarray(height, float) / 255
    return {
        "albedo": albedo * (0.5 + 0.5 * blur(shade, 8))[..., None],
        "height": blur(shade, 1.0),
        "rough": 0.7,
        "relief": 7,
    }


def thatch():
    x, y = grid()
    straw = fbm(90, 3, 251, aspect=14)
    layer = (y * 5 + (fbm(12, 3, 252) - 0.5) * 0.3) % 1
    color = mix(rgb("#7c6238"), rgb("#c7a765"), straw) * (0.55 + 0.55 * layer)[..., None]
    return {"albedo": color, "height": straw * 2 + layer * 3, "rough": 0.95, "relief": 7}


def container():
    x, y = grid()
    phase = (x * 8) % 1
    rib = smooth(phase, 0.08, 0.2) * (1 - smooth(phase, 0.55, 0.67))
    grime = _streaks(261)
    chips = smooth(fbm(16, 5, 262, gain=0.65), 0.72, 0.76)
    tone = 0.84 + (fbm(5, 4, 263) - 0.5) * 0.12 - 0.12 * (1 - rib)
    albedo = mix(gray(tone * (1 - 0.3 * grime)), rgb("#73402a"), chips * 0.9)
    return {"albedo": albedo, "height": rib * 4, "rough": 0.5 + 0.35 * chips, "relief": 6}


def hedge():
    f1, f2, ident = worley(34, 271, jitter=1.0)
    g1, g2, other = worley(55, 272, jitter=1.0)
    leaf = np.clip(1 - f1 * 1.15, 0, 1)
    leaf2 = np.clip(1 - g1 * 1.2, 0, 1)
    top = leaf + ident * 0.5 > leaf2 + other * 0.5
    depth = np.where(top, leaf + ident * 0.4, leaf2 * 0.8 + other * 0.3)
    who = np.where(top, ident, other)
    color = mix(rgb("#2f4a22"), rgb("#6f8f3f"), who) * (0.35 + 0.85 * np.clip(depth, 0, 1))[..., None]
    return {
        "albedo": color * (0.8 + 0.4 * fbm(5, 4, 273))[..., None],
        "height": depth * 2,
        "rough": 0.7,
        "relief": 10,
    }


def rug():
    x, y = grid()
    u, v = np.abs((x * 4) % 1 - 0.5), np.abs((y * 4) % 1 - 0.5)
    diamond = u + v
    bands = (diamond * 6).astype(int) % 3
    tones = np.array([rgb("#7d2f2a"), rgb("#d9c39a"), rgb("#28485a")])
    weave = 0.85 + 0.3 * blur(white(281), 1)
    return {
        "albedo": tones[bands] * weave[..., None],
        "height": weave,
        "rough": 0.97,
        "relief": 3,
    }


def solar():
    x, y = grid()
    cell = np.minimum(np.abs((x * 12 + 0.5) % 1 - 0.5), np.abs((y * 12 + 0.5) % 1 - 0.5))
    frame = np.minimum(np.abs((x * 2 + 0.5) % 1 - 0.5) / 2, np.abs(y - 0.5) * -1 + 0.5)
    grid_line = 1 - smooth(cell, 0.02, 0.05)
    rim = 1 - smooth(frame, 0.008, 0.012)
    color = mix(rgb("#13233d"), rgb("#6d7f93"), grid_line * 0.5)
    color = mix(color, rgb("#c9ccce"), rim)
    return {"albedo": color, "height": rim, "rough": 0.18 + 0.3 * rim, "relief": 3}


def bark():
    ridges = fbm(18, 5, 301, aspect=4.0, gain=0.6)
    crack = 1 - smooth(np.abs(ridges - 0.5), 0.0, 0.09)
    color = mix(rgb("#5b4a3a"), rgb("#94816a"), ridges) * (1 - 0.55 * crack)[..., None]
    lichen = smooth(fbm(6, 5, 302), 0.63, 0.75) * 0.4
    return {
        "albedo": mix(color, rgb("#8d9778"), lichen),
        "height": ridges * 2 - crack * 1.4,
        "rough": 0.94,
        "relief": 9,
    }


def screens():
    """Control desk faces: dark panels with instruments (emissive use)."""
    image = Image.new("RGB", (SIZE, SIZE), (24, 28, 32))
    draw = ImageDraw.Draw(image)
    rng = np.random.default_rng(311)
    cell = SIZE // 4
    for row in range(4):
        for column in range(4):
            ox, oy = column * cell + 10, row * cell + 10
            tone = [(28, 74, 92), (22, 58, 48), (70, 46, 24), (30, 38, 70)][rng.integers(4)]
            draw.rounded_rectangle([ox, oy, ox + cell - 20, oy + cell - 20], 8, fill=tone)
            bright = tuple(min(255, int(c * 2.9)) for c in tone)
            kind = rng.integers(0, 3)
            if kind == 0:
                last = oy + cell // 2
                for px in range(ox + 12, ox + cell - 40, 14):
                    now = int(np.clip(last + rng.integers(-34, 34), oy + 30, oy + cell - 50))
                    draw.line([px, last, px + 14, now], fill=bright, width=5)
                    last = now
            elif kind == 1:
                for line in range(oy + 22, oy + cell - 44, 24):
                    draw.line([ox + 16, line, ox + int(rng.integers(60, 200)), line], fill=bright, width=7)
            else:
                for bar in range(ox + 18, ox + cell - 44, 26):
                    top = int(rng.integers(oy + 40, oy + cell - 60))
                    draw.rectangle([bar, top, bar + 14, oy + cell - 40], fill=bright)
    albedo = np.asarray(image, float) / 255
    return {"albedo": albedo, "height": np.zeros((SIZE, SIZE)), "rough": 0.2, "relief": 1}


LAYERS = [
    stucco,
    stucco_worn,
    brick,
    brick_hollow,
    concrete,
    concrete_panel,
    pastilha,
    azulejo,
    ashlar,
    rubble,
    corrugated,
    metal_panel,
    planks,
    slats,
    roof_tile,
    gravel_roof,
    cobogo,
    rust,
    terrazzo,
    floor_tile,
    wood_floor,
    fabric,
    goods,
    smooth_paint,
    books,
    thatch,
    container,
    hedge,
    rug,
    solar,
    bark,
    screens,
]

assert perlin is not None
