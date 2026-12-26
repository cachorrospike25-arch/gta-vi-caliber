#!/usr/bin/env python3
"""Paints the foliage atlas: leaf clusters, fronds, grasses, crops and small
pictures of whole trees for the distance. Everything is drawn from code.

Usage: python3 tools/world/make_foliage.py   (needs Pillow and numpy)
Writes game/world/assets/textures/foliage.png (2048 x 2048, RGBA).
"""

import math
import pathlib
import random

from PIL import Image, ImageDraw, ImageEnhance

OUT = pathlib.Path(__file__).resolve().parents[2] / "game/world/assets/textures/foliage.png"
SS = 2  # supersampling
rng = random.Random(4107)


def shade(color, factor):
    return tuple(max(0, min(255, int(c * factor))) for c in color) + (255,)


def leaf(draw, x, y, angle, length, width, color, rib=1.25, tip=0.62):
    """Pointed oval leaf starting at x, y."""
    ca, sa = math.cos(angle), math.sin(angle)
    outline = [(0, 0), (0.18, 0.36), (0.42, 0.5), (tip, 0.42), (0.86, 0.16), (1, 0)]
    points = [(u * length, v * width) for u, v in outline]
    points += [(u * length, -v * width) for u, v in reversed(outline[1:-1])]
    turned = [(x + px * ca - py * sa, y + px * sa + py * ca) for px, py in points]
    draw.polygon(turned, fill=shade(color, 1.0))
    half = [(x + px * ca - py * sa, y + px * sa + py * ca) for px, py in points[:6]]
    draw.polygon(half, fill=shade(color, 0.86))
    draw.line(
        [(x, y), (x + length * 0.94 * ca, y + length * 0.94 * sa)],
        fill=shade(color, rib),
        width=max(1, int(width * 0.07)),
    )


def cluster(size, count, color, spread, leaf_length, leaf_width, twigs=9, tones=0.34):
    image = Image.new("RGBA", (size * SS, size * SS), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    s = size * SS
    ends = []
    for _ in range(twigs):
        angle = rng.uniform(0, math.tau)
        reach = rng.uniform(0.2, 0.4) * s
        end = (s / 2 + math.cos(angle) * reach, s / 2 + math.sin(angle) * reach)
        ends.append((end, angle))
        draw.line([(s / 2, s / 2), end], fill=(74, 58, 40, 255), width=int(s * 0.008))
    for i in range(count):
        depth = i / count
        angle = rng.uniform(0, math.tau)
        reach = math.sqrt(rng.random()) * spread * s
        x = s / 2 + math.cos(angle) * reach
        y = s / 2 + math.sin(angle) * reach
        turn = angle + rng.gauss(0, 0.8)
        tone = 0.5 + 0.5 * depth + rng.uniform(-tones, tones) * 0.5
        warm = rng.uniform(-0.08, 0.1)
        tinted = (color[0] * (1 + warm * 2), color[1] * (1 + warm), color[2] * (1 - warm))
        leaf(
            draw, x, y, turn,
            leaf_length * s * rng.uniform(0.7, 1.15),
            leaf_width * s * rng.uniform(0.8, 1.15),
            tuple(c * tone for c in tinted),
        )
    return image.resize((size, size), Image.LANCZOS)


def blossoms(size, color, green):
    image = Image.new("RGBA", (size * SS, size * SS), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    s = size * SS
    for i in range(340):
        depth = i / 340
        angle = rng.uniform(0, math.tau)
        reach = math.sqrt(rng.random()) * 0.42 * s
        x, y = s / 2 + math.cos(angle) * reach, s / 2 + math.sin(angle) * reach
        if rng.random() < 0.12:
            leaf(draw, x, y, angle, 0.09 * s, 0.045 * s, tuple(c * (0.6 + 0.4 * depth) for c in green))
            continue
        tone = 0.55 + 0.45 * depth + rng.uniform(-0.1, 0.1)
        for petal in range(5):
            turn = angle + petal * math.tau / 5
            leaf(draw, x, y, turn, 0.036 * s, 0.03 * s, tuple(c * tone for c in color), rib=0.85)
    return image.resize((size, size), Image.LANCZOS)


def pine(size):
    image = Image.new("RGBA", (size * SS, size * SS), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    s = size * SS
    for branch in range(17):
        angle = branch * math.tau / 17 + rng.uniform(-0.15, 0.15)
        reach = rng.uniform(0.34, 0.48) * s
        for k in range(46):
            t = 0.12 + 0.88 * k / 46
            x = s / 2 + math.cos(angle) * reach * t
            y = s / 2 + math.sin(angle) * reach * t
            for side in (-1, 1):
                turn = angle + side * rng.uniform(0.5, 1.0)
                length = s * 0.075 * (1.15 - t * 0.6) * rng.uniform(0.7, 1.1)
                tone = rng.uniform(0.55, 1.15)
                draw.line(
                    [(x, y), (x + math.cos(turn) * length, y + math.sin(turn) * length)],
                    fill=shade((62, 98, 60), tone), width=int(s * 0.0055),
                )
        draw.line(
            [(s / 2, s / 2), (s / 2 + math.cos(angle) * reach, s / 2 + math.sin(angle) * reach)],
            fill=(84, 66, 44, 255), width=int(s * 0.007),
        )
    return image.resize((size, size), Image.LANCZOS)


def frond(width, height, color, blades, droop, split=0.0):
    """Feather leaf along x; the stem starts at the left edge."""
    image = Image.new("RGBA", (width * SS, height * SS), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    w, h = width * SS, height * SS
    for i in range(blades):
        t = 0.1 + 0.88 * i / blades
        profile = max(max(math.sin(min(0.999, t) ** 0.7 * math.pi), 0.0) ** 0.6, 0.12)
        for side in (-1, 1):
            length = h * 0.5 * profile * rng.uniform(0.86, 1.02)
            lean = droop + rng.uniform(-0.05, 0.08)
            x, y = t * w, h / 2
            tip = (x + length * lean, y + side * length * 0.97)
            tone = rng.uniform(0.72, 1.12)
            if rng.random() < split:
                tone *= 0.7
            thick = w * 0.0052
            draw.polygon(
                [(x - thick, y), (x + thick, y), ((x + tip[0]) / 2 + thick * 1.3, (y + tip[1]) / 2),
                 tip, ((x + tip[0]) / 2 - thick * 1.3, (y + tip[1]) / 2)],
                fill=shade(color, tone),
            )
    draw.polygon(
        [(0, h / 2 - h * 0.022), (w * 0.97, h / 2 - 1), (w * 0.97, h / 2 + 1), (0, h / 2 + h * 0.022)],
        fill=shade((color[0] * 1.35, color[1] * 1.2, color[2]), 1.0),
    )
    return image.resize((width, height), Image.LANCZOS)


def banana(width, height):
    image = Image.new("RGBA", (width * SS, height * SS), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    w, h = width * SS, height * SS
    steps = 60
    for i in range(steps):
        a, b = i / steps, (i + 1.02) / steps
        for side in (-1, 1):
            if rng.random() < 0.05:
                continue
            pa = math.sin((0.06 + a * 0.93) * math.pi) ** 0.55 * h * 0.42
            pb = math.sin(min(0.999, 0.06 + b * 0.93) * math.pi) ** 0.55 * h * 0.42
            tone = 0.86 + 0.14 * math.sin(i * 1.9) + rng.uniform(-0.05, 0.05)
            lean = 0.03 * w
            draw.polygon(
                [(a * w, h / 2), (b * w, h / 2), (b * w + lean, h / 2 + side * pb),
                 (a * w + lean, h / 2 + side * pa)],
                fill=shade((96, 142, 58) if side > 0 else (84, 128, 52), tone),
            )
    draw.line([(0, h / 2), (w, h / 2)], fill=(176, 196, 116, 255), width=int(h * 0.03))
    return image.resize((width, height), Image.LANCZOS)


def blades(width, height, color, count, reach, thick, heads=None, lean=0.35):
    """Tuft of blades growing from the bottom middle."""
    image = Image.new("RGBA", (width * SS, height * SS), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    w, h = width * SS, height * SS
    for i in range(count):
        depth = i / count
        x = w * (0.5 + rng.uniform(-0.3, 0.3))
        length = h * reach * rng.uniform(0.55, 1.0)
        bend = rng.uniform(-lean, lean) * length + (x - w / 2) * 0.35
        points = []
        for k in range(7):
            t = k / 6
            points.append((x + bend * t * t, h - length * t * (1 - 0.1 * abs(bend / length) * t)))
        tone = 0.55 + 0.5 * depth + rng.uniform(-0.12, 0.12)
        half = w * thick
        left = [(px - half * (1 - k / 6.2), py) for k, (px, py) in enumerate(points)]
        right = [(px + half * (1 - k / 6.2), py) for k, (px, py) in enumerate(points)]
        draw.polygon(left + right[::-1], fill=shade(color, tone))
        if heads and rng.random() < heads[1]:
            tx, ty = points[-1]
            r = w * heads[2]
            for petal in range(6):
                turn = petal * math.tau / 6
                draw.ellipse(
                    [tx + math.cos(turn) * r - r * 0.7, ty + math.sin(turn) * r - r * 0.7,
                     tx + math.cos(turn) * r + r * 0.7, ty + math.sin(turn) * r + r * 0.7],
                    fill=shade(rng.choice(heads[0]), rng.uniform(0.85, 1.1)),
                )
            draw.ellipse([tx - r * 0.5, ty - r * 0.5, tx + r * 0.5, ty + r * 0.5], fill=(226, 178, 60, 255))
    return image.resize((width, height), Image.LANCZOS)


def stalk(width, height, color, tassel, cob=False):
    """One crop plant: a stem with long arching leaves."""
    image = Image.new("RGBA", (width * SS, height * SS), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    w, h = width * SS, height * SS
    for stem in range(3):
        x = w * (0.3 + 0.2 * stem) + rng.uniform(-6, 6)
        top = h * rng.uniform(0.1, 0.2)
        draw.line([(x, h), (x, top)], fill=shade(color, 0.8), width=int(w * 0.03))
        for i in range(9):
            y = h - (h - top) * (0.12 + 0.1 * i)
            side = 1 if i % 2 else -1
            length = w * rng.uniform(0.3, 0.46)
            previous = (x, y)
            for k in range(1, 6):
                t = k / 5
                point = (x + side * length * t, y - h * 0.09 * math.sin(t * 2.4) + h * 0.035 * t)
                draw.line([previous, point], fill=shade(color, 0.72 + 0.36 * t), width=int(w * 0.05 * (1.15 - t)))
                previous = point
        if cob:
            draw.ellipse([x - w * 0.045, h * 0.5, x + w * 0.045, h * 0.62], fill=(204, 178, 84, 255))
        for k in range(9):
            lean = rng.uniform(-0.09, 0.09) * w
            draw.line([(x, top), (x + lean, top - h * rng.uniform(0.04, 0.09))], fill=shade(tassel, 1), width=3)
    return image.resize((width, height), Image.LANCZOS)


def paste(target, stamp, x, y, scale, turn, light):
    size = max(4, int(stamp.width * scale))
    piece = stamp.resize((size, max(4, int(stamp.height * scale))), Image.BILINEAR).rotate(turn, expand=True)
    alpha = piece.getchannel("A")
    piece = ImageEnhance.Brightness(piece.convert("RGB")).enhance(light)
    target.paste(piece, (int(x - piece.width / 2), int(y - piece.height / 2)), alpha)


def tree_picture(stamp, blobs, trunk, bark=(104, 84, 62)):
    """Whole tree: blobs are (x, y, radius) in cell shares, y from the top."""
    w, h = 256 * SS, 512 * SS
    image = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    top, wide = trunk
    draw.polygon(
        [(w * (0.5 - wide), h), (w * (0.5 + wide), h), (w * (0.5 + wide * 0.45), h * top),
         (w * (0.5 - wide * 0.45), h * top)], fill=shade(bark, 0.9))
    draw.polygon(
        [(w * 0.5, h), (w * (0.5 + wide), h), (w * (0.5 + wide * 0.45), h * top), (w * 0.5, h * top)],
        fill=shade(bark, 0.62))
    for x, y, _ in blobs:
        draw.line([(w * 0.5, h * (top + 0.06)), (w * x, h * y)], fill=shade(bark, 0.7), width=int(w * 0.022))
    low = max(b[1] + b[2] * 0.5 for b in blobs)
    high = min(b[1] - b[2] * 0.5 for b in blobs)
    marks = []
    for x, y, radius in blobs:
        for _ in range(int(26 * (radius / 0.3) ** 2) + 5):
            angle, reach = rng.uniform(0, math.tau), math.sqrt(rng.random()) * radius
            marks.append((x + math.cos(angle) * reach, y + math.sin(angle) * reach * 0.5, rng.random()))
    marks.sort(key=lambda m: m[2])
    for x, y, depth in marks:
        lift = 1 - (y - high) / max(low - high, 0.01)
        light = 0.5 + 0.38 * lift + 0.24 * depth
        paste(image, stamp, x * w, y * h, 0.32, rng.uniform(0, 360), light)
    return image.resize((256, 512), Image.LANCZOS)


def palm_picture(feather, height, spread, bark, crown=11, droop=0.6):
    w, h = 256 * SS, 512 * SS
    image = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    draw.polygon(
        [(w * 0.485, h), (w * 0.525, h), (w * 0.515, h * height), (w * 0.49, h * height)], fill=shade(bark, 0.95))
    draw.polygon([(w * 0.505, h), (w * 0.525, h), (w * 0.515, h * height), (w * 0.503, h * height)],
                 fill=shade(bark, 0.66))
    order = [(i / (crown - 1)) for i in range(crown)]
    rng.shuffle(order)
    for n, t in enumerate(order):
        angle = math.pi * (1.0 - t)  # left to right over the top
        steps = 9
        length = spread * w * rng.uniform(0.88, 1.05)
        x, y = w * 0.5, h * height
        turn = angle + (0.12 if t > 0.5 else -0.12)
        for k in range(steps):
            piece = feather.crop((k * feather.width // steps, 0, (k + 1) * feather.width // steps + 2, feather.height))
            step = length / steps
            piece = piece.resize((max(2, int(step * 1.12)), int(w * 0.17)), Image.BILINEAR)
            piece = piece.rotate(math.degrees(turn), expand=True)
            light = 0.62 + 0.4 * math.sin(max(0.0, min(math.pi, angle))) + 0.12 * n / crown
            alpha = piece.getchannel("A")
            flat = ImageEnhance.Brightness(piece.convert("RGB")).enhance(light)
            cx, cy = x + math.cos(turn) * step / 2, y - math.sin(turn) * step / 2
            image.paste(flat, (int(cx - piece.width / 2), int(cy - piece.height / 2)), alpha)
            x, y = x + math.cos(turn) * step, y - math.sin(turn) * step
            turn += (droop if math.cos(turn) < 0 else -droop) / steps * (1.3 if abs(math.cos(angle)) > 0.2 else 2.0)
    return image.resize((256, 512), Image.LANCZOS)


def main():
    atlas = Image.new("RGBA", (2048, 2048), (0, 0, 0, 0))
    broad = cluster(512, 190, (78, 118, 52), 0.36, 0.15, 0.075)
    fine = cluster(512, 420, (98, 132, 60), 0.39, 0.085, 0.04, twigs=14)
    ipe = blossoms(512, (238, 190, 48), (92, 122, 56))
    needles = pine(512)
    for i, image in enumerate([broad, fine, ipe, needles]):
        atlas.paste(image, (i * 512, 0))
    royal = frond(1024, 256, (74, 116, 56), 150, 0.35)
    coco = frond(1024, 256, (116, 142, 62), 120, 0.55, split=0.2)
    fern = frond(1024, 256, (84, 132, 58), 70, 0.2)
    atlas.paste(royal, (0, 512))
    atlas.paste(coco, (1024, 512))
    atlas.paste(banana(1024, 256), (0, 768))
    atlas.paste(fern, (1024, 768))
    red, white, violet = (214, 84, 74), (240, 236, 224), (150, 104, 176)
    tall = [
        blades(256, 512, (96, 132, 58), 90, 0.62, 0.016),
        blades(256, 512, (186, 164, 98), 90, 0.8, 0.012, lean=0.25),
        blades(256, 512, (112, 132, 72), 60, 0.96, 0.017, heads=([(142, 104, 66)], 0.0, 0.02), lean=0.16),
        blades(256, 512, (92, 128, 60), 60, 0.62, 0.013, heads=([red, white, violet], 0.42, 0.024)),
        stalk(256, 512, (104, 138, 56), (206, 180, 104), cob=True),
        stalk(256, 512, (132, 152, 74), (190, 176, 132)),
        blades(256, 512, (104, 138, 92), 34, 0.72, 0.05, lean=0.6),
        blades(256, 512, (150, 126, 84), 40, 0.55, 0.02, lean=0.5),
    ]
    for i, image in enumerate(tall):
        atlas.paste(image, (i * 256, 1024))
    round_blobs = [(0.5, 0.5, 0.28), (0.34, 0.6, 0.17), (0.66, 0.6, 0.17), (0.42, 0.42, 0.2), (0.62, 0.43, 0.2)]
    wide_blobs = [(0.5, 0.5, 0.24), (0.31, 0.56, 0.15), (0.69, 0.56, 0.15), (0.38, 0.47, 0.18), (0.62, 0.47, 0.18)]
    pictures = [
        tree_picture(broad, round_blobs, (0.55, 0.035)),
        tree_picture(fine, wide_blobs, (0.6, 0.045)),
        tree_picture(ipe, [(0.5, 0.5, 0.27), (0.3, 0.58, 0.18), (0.7, 0.57, 0.18), (0.5, 0.4, 0.2)], (0.55, 0.03)),
        tree_picture(needles, [(0.5, 0.2, 0.07), (0.5, 0.3, 0.13), (0.5, 0.42, 0.2), (0.5, 0.55, 0.26),
                               (0.5, 0.68, 0.31)], (0.3, 0.026)),
        palm_picture(royal, 0.24, 0.46, (176, 170, 158), droop=1.5),
        palm_picture(coco, 0.27, 0.48, (142, 122, 98), droop=1.9),
        tree_picture(fine, [(0.5, 0.66, 0.24), (0.36, 0.73, 0.16), (0.66, 0.72, 0.16)], (0.72, 0.026)),
        tree_picture(broad, [(0.36, 0.55, 0.15), (0.66, 0.5, 0.16), (0.5, 0.44, 0.13)], (0.46, 0.03), (88, 70, 54)),
    ]
    for i, image in enumerate(pictures):
        atlas.paste(image, (i * 256, 1536))
    atlas.save(OUT, optimize=True)
    print(OUT, OUT.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    main()
