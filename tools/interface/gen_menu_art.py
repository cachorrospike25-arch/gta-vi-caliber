"""Draws the layers of the main menu scene: Ilhavera's harbour at dusk.

Usage: python3 tools/interface/gen_menu_art.py [--preview out.png]
Output (game/interface/art/): menu_city.webp (land, city, ship), menu_lights.webp
(what glows, black elsewhere), menu_pier.webp and menu_boat.webp (foreground).
Everything is drawn here from nothing but numbers. Needs pycairo, numpy, Pillow.

Design space: 3200 x 1440, horizon at y = 880. shaders/menu_scene.gdshader
paints sky and water and animates the rest; keep HORIZON and LANTERN in step.
"""

import math
import pathlib
import random
import sys

import cairo
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parents[2] / "game/interface"
OUT = ROOT / "art"
FONT = ROOT / "fonts/barlow_condensed_semibold.ttf"
W, H, HORIZON = 3200, 1440, 880
LANTERN = (2452, 330)
SHIP_X = 1400


def rgb(text, alpha=1.0):
    return (*(int(text[i : i + 2], 16) / 255.0 for i in (0, 2, 4)), alpha)


def lerp(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


class Layer:
    def __init__(self, width=W, height=H):
        self.data = np.zeros((height, width, 4), dtype=np.uint8)
        self.surface = cairo.ImageSurface.create_for_data(
            self.data, cairo.FORMAT_ARGB32, width, height
        )
        self.c = cairo.Context(self.surface)

    def poly(self, points, color):
        self.c.move_to(*points[0])
        for point in points[1:]:
            self.c.line_to(*point)
        self.c.close_path()
        self.c.set_source_rgba(*color)
        self.c.fill()

    def box(self, x, y, w, h, color):
        self.c.rectangle(x, y, w, h)
        self.c.set_source_rgba(*color)
        self.c.fill()

    def line(self, points, width, color):
        self.c.set_line_width(width)
        self.c.set_line_cap(cairo.LINE_CAP_ROUND)
        self.c.set_line_join(cairo.LINE_JOIN_ROUND)
        self.c.move_to(*points[0])
        for point in points[1:]:
            self.c.line_to(*point)
        self.c.set_source_rgba(*color)
        self.c.stroke()

    def fade(self, x, y, w, h, top, bottom):
        gradient = cairo.LinearGradient(0, y, 0, y + h)
        gradient.add_color_stop_rgba(0, *top)
        gradient.add_color_stop_rgba(1, *bottom)
        self.c.rectangle(x, y, w, h)
        self.c.set_source(gradient)
        self.c.fill()

    def glow(self, x, y, radius, color):
        gradient = cairo.RadialGradient(x, y, 0, x, y, radius)
        gradient.add_color_stop_rgba(0, *color)
        gradient.add_color_stop_rgba(0.25, *color[:3], color[3] * 0.35)
        gradient.add_color_stop_rgba(1, *color[:3], 0)
        self.c.arc(x, y, radius, 0, math.tau)
        self.c.set_source(gradient)
        self.c.fill()

    def text(self, words, x, y, size, color):
        """Centred lettering in the game's own display face."""
        font = ImageFont.truetype(str(FONT), size)
        self.surface.flush()
        height, width = self.data.shape[:2]
        mask = Image.new("L", (width, height))
        ImageDraw.Draw(mask).text((x, y), words, font=font, fill=255, anchor="mm")
        cover = np.asarray(mask, dtype=np.float32)[..., None] / 255.0 * color[3]
        ink = np.array([color[2], color[1], color[0], 1.0], dtype=np.float32) * 255.0
        self.data[:] = (self.data * (1.0 - cover) + ink * cover).astype(np.uint8)
        self.surface.mark_dirty()

    def image(self):
        self.surface.flush()
        raw = self.data.astype(np.float32)
        alpha = raw[..., 3:4]
        color = np.where(alpha > 0, raw[..., 2::-1] * 255.0 / np.maximum(alpha, 1), 0)
        return Image.fromarray(np.concatenate([color, alpha], 2).clip(0, 255).astype(np.uint8))


def ridge(rng, x0, x1, base, height, rough, steps=8):
    """Mountain skyline by midpoint displacement."""
    points = [(x0, base), (x1, base)]
    spread = height
    for _ in range(steps):
        grown = [points[0]]
        for a, b in zip(points, points[1:]):
            middle = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2 - rng.uniform(-0.35, 1.0) * spread)
            grown += [middle, b]
        points = grown
        spread *= rough
    return [(x, min(y, base)) for x, y in points]


def mountains(layer, rng):
    for color, height, base, start, end in (
        ("55515c", 210, HORIZON, 1540, 3200),
        ("414653", 130, HORIZON, 1500, 3200),
    ):
        line = ridge(rng, start, end, base, height, 0.52)
        layer.poly(line + [(end, HORIZON), (start, HORIZON)], rgb(color))
    # Haze gathers at their feet.
    layer.c.push_group()
    layer.fade(500, HORIZON - 170, 2700, 170, rgb("9a6a58", 0), rgb("a8705a", 0.55))
    layer.c.pop_group_to_source()
    layer.c.set_operator(cairo.OPERATOR_ATOP)
    layer.c.paint()
    layer.c.set_operator(cairo.OPERATOR_OVER)


WINDOW = ("ffd38a", "ffc26b", "ffe3b0", "f6b25a", "cfe6f2")


def windows(lights, rng, x, y, w, h, step, share, size):
    columns, rows = int(w / step[0]), int(h / step[1])
    left = x + (w - columns * step[0]) / 2
    for row in range(rows):
        lit_row = rng.random() < 0.08
        for column in range(columns):
            if rng.random() < share or lit_row and rng.random() < 0.7:
                tone = rgb(rng.choice(WINDOW), rng.uniform(0.45, 1.0))
                lights.box(
                    left + column * step[0] + (step[0] - size[0]) / 2, y + row * step[1] + 4,
                    size[0], size[1], tone,
                )


def tower(layer, lights, rng, x, width, height, tone, share=0.2, crown="flat"):
    top = HORIZON - height
    base = rgb(tone)
    layer.fade(x, top, width, height, base, lerp(base, rgb("7a5a56"), 0.42))
    # Left side catches the last light of the sunset.
    layer.box(x, top, max(width * 0.07, 3), height, rgb("e09a66", 0.28))
    layer.box(x + width * 0.72, top, width * 0.28, height, rgb("10181f", 0.24))
    if crown == "step":
        layer.box(x + width * 0.2, top - height * 0.09, width * 0.6, height * 0.09 + 1, base)
        layer.line([(x + width / 2, top - height * 0.09), (x + width / 2, top - height * 0.2)],
                   3, base)
    elif crown == "slant":
        layer.poly([(x, top + 1), (x + width, top + 1), (x + width, top - width * 0.55)], base)
    elif crown == "tank":
        layer.box(x + width * 0.55, top - 16, width * 0.25, 17, base)
        layer.box(x + width * 0.15, top - 9, width * 0.22, 10, base)
    windows(lights, rng, x + width * 0.1, top + 8, width * 0.8, height - 40, (11, 14), share, (5, 7))


def city(layer, lights, rng):
    x = 1730
    while x < 2290:
        width = rng.uniform(34, 74)
        rise = math.exp(-(((x - 1960) / 200) ** 2))
        height = 60 + rise * 250 * rng.uniform(0.55, 1.1) + rng.uniform(0, 46)
        tone = rng.choice(["2f3946", "35404d", "3a4452", "2a3440"])
        tower(layer, lights, rng, x, width, height, tone, 0.17,
              rng.choice(["flat", "step", "slant", "tank", "tank"]))
        x += width * rng.uniform(0.72, 1.12)
    # Brandt tower: a hull standing on its stern, the tallest thing in town.
    bow = [(1928, HORIZON), (1928, 560), (1940, 486), (1966, 428), (2004, 520), (2012, 600),
           (2012, HORIZON)]
    layer.poly(bow, rgb("222d38"))
    layer.poly([(1928, HORIZON), (1928, 560), (1940, 486), (1966, 428), (1952, 520), (1948, HORIZON)],
               rgb("d98f5e", 0.32))
    windows(lights, rng, 1950, 560, 58, 290, (10, 15), 0.34, (6, 5))
    layer.line([(1966, 430), (1966, 380)], 3, rgb("222d38"))
    lights.glow(1966, 380, 26, rgb("ff5a3c", 0.95))
    lights.box(1963, 377, 6, 6, rgb("ff8a6a"))


HOUSE = ("7a5648", "5f6f72", "8a7a60", "6b4a40", "4d6468", "8f6a4c", "5a5f68", "776a5a")


def hill_height(x):
    a = math.exp(-(((x - 2440) / 250) ** 2)) * 430
    b = math.exp(-(((x - 2700) / 170) ** 2)) * 150
    c = math.exp(-(((x - 2240) / 120) ** 2)) * 70
    return max(a, b, c) + 14


def hill(layer, lights, rng):
    line = [(x, HORIZON - hill_height(x) - rng.uniform(0, 5)) for x in range(1980, 3040, 7)]
    layer.poly(line + [(3040, HORIZON), (1980, HORIZON)], rgb("232d35"))
    houses = []
    for _ in range(620):
        x = rng.gauss(2470, 175)
        limit = hill_height(x) - 34
        if limit < 24 or not 2090 < x < 2930:
            continue
        houses.append((HORIZON - rng.random() ** 0.85 * limit - 8, x))
    for y, x in sorted(houses):
        width, height = rng.uniform(19, 38), rng.uniform(15, 27)
        depth = (HORIZON - y) / 430
        tone = lerp(rgb(rng.choice(HOUSE)), rgb("2a333c"), 0.42 - 0.18 * depth)
        layer.box(x, y - height, width, height, tone)
        layer.box(x, y - height, width * 0.2, height, rgb("efa36c", 0.22))
        layer.box(x + width * 0.74, y - height, width * 0.26, height, rgb("0f161c", 0.3))
        layer.box(x - 1.5, y - height - 2.5, width + 3, 3.5, lerp(tone, rgb("151d24"), 0.55))
        if rng.random() < 0.24:
            layer.box(x + width * 0.3, y - height - 9, 8, 7, lerp(tone, rgb("3d6f86"), 0.5))
        if rng.random() < 0.5:
            tint = rgb(rng.choice(WINDOW), rng.uniform(0.5, 1.0))
            lights.box(x + width * rng.uniform(0.18, 0.5), y - height * 0.66, 5.5, 6.5, tint)
            if rng.random() < 0.12:
                lights.glow(x + width * 0.4, y - height * 0.5, 24, rgb("ffb765", 0.4))
    # Stairs and street lamps climb between the houses.
    for start, end in (((2300, 850), (2430, 520)), ((2660, 850), (2500, 560)), ((2500, 860), (2470, 700))):
        for i in range(9):
            t = i / 8
            x = start[0] + (end[0] - start[0]) * t + math.sin(t * 9) * 22
            y = start[1] + (end[1] - start[1]) * t
            lights.glow(x, y, 17, rgb("ffcf8d", 0.75))
            lights.box(x - 1.5, y - 1.5, 3, 3, rgb("fff0cf"))


def lighthouse(layer, lights):
    x, y = LANTERN
    base = HORIZON - 425
    layer.poly([(x - 26, base), (x + 26, base), (x + 15, y + 34), (x - 15, y + 34)], rgb("d8cfbf"))
    for i in range(3):
        top = y + 48 + i * 32
        half = 15 + (top - y - 34) / (base - y - 34) * 11
        layer.poly([(x - half, top), (x + half, top), (x + half + 1.8, top + 15),
                    (x - half - 1.8, top + 15)], rgb("a34c28"))
    layer.poly([(x + 6, y + 34), (x + 15, y + 34), (x + 26, base), (x + 10, base)], rgb("11181e", 0.42))
    layer.box(x - 23, y + 28, 46, 6, rgb("2a333b"))
    layer.box(x - 12, y - 14, 24, 43, rgb("39444d"))
    layer.poly([(x - 16, y - 14), (x + 16, y - 14), (x, y - 36)], rgb("7e3b20"))
    layer.line([(x, y - 34), (x, y - 50)], 2.5, rgb("7e3b20"))
    lights.box(x - 10, y - 11, 20, 24, rgb("fff3cf"))
    lights.glow(x, y, 96, rgb("ffe7ae", 0.95))


def port(layer, lights, rng):
    # Wharf, containers and the cranes of Porto de Ferro.
    layer.box(2640, HORIZON - 22, 560, 22, rgb("1d262e"))
    colors = ("7b3b24", "3b5a63", "8a6a3c", "4a5560", "6a2f22", "50707a")
    for column in range(24):
        for level in range(rng.randint(1, 4)):
            tone = lerp(rgb(rng.choice(colors)), rgb("1a232b"), 0.38)
            layer.box(2700 + column * 21, HORIZON - 34 - level * 12, 20, 11, tone)
    for x, size in ((2760, 1.0), (2925, 1.12), (3095, 0.96)):
        ink = rgb("1a232b")
        foot, deck = HORIZON - 20, HORIZON - 20 - 178 * size
        for leg in (0, 62 * size):
            layer.line([(x + leg, foot), (x + leg, deck)], 7, ink)
        layer.line([(x, deck + 70 * size), (x + 62 * size, deck + 70 * size)], 5, ink)
        layer.line([(x, deck + 70 * size), (x + 62 * size, deck)], 3, ink)
        layer.line([(x - 148 * size, deck), (x + 118 * size, deck)], 8, ink)
        apex = (x + 34 * size, deck - 86 * size)
        for end in (-140, -70, 0, 62, 112):
            layer.line([apex, (x + end * size, deck)], 2.6, ink)
        layer.box(x + 66 * size, deck - 15, 34, 15, ink)
        layer.line([(x - 90 * size, deck), (x - 90 * size, deck + 70 * size)], 2, ink)
        layer.box(x - 100 * size, deck + 70 * size, 21, 10, rgb("6a2f22"))
        lights.glow(apex[0], apex[1], 20, rgb("ff5236", 0.9))
        lights.glow(x + 30, deck + 10, 40, rgb("dff0ff", 0.55))
        lights.box(x + 28, deck + 7, 5, 4, rgb("f4fbff"))
    # Breakwater with its lamps, tying hill, city and port together.
    layer.box(1690, HORIZON - 9, 1510, 9, rgb("161f27"))
    for x in range(1712, 3200, 58):
        lights.glow(x, HORIZON - 15, 13, rgb("ffd79a", 0.6))
        lights.box(x - 1.5, HORIZON - 17, 3, 3, rgb("fff0cf"))


def freighter(layer, lights):
    """The Estrela de Ferro, leaving."""
    x, y = SHIP_X, HORIZON + 3
    hull = rgb("141c23")
    layer.poly([(x, y), (x + 14, y - 34), (x + 252, y - 30), (x + 262, y - 40), (x + 296, y - 40),
                (x + 284, y)], hull)
    layer.poly([(x + 1, y), (x + 4, y - 7), (x + 286, y - 7), (x + 284, y)], rgb("6d3018"))
    layer.box(x + 24, y - 86, 46, 54, rgb("2c3740"))
    layer.box(x + 18, y - 92, 58, 8, rgb("35414b"))
    layer.box(x + 32, y - 118, 13, 27, rgb("7a3a22"))
    layer.line([(x + 60, y - 92), (x + 60, y - 132)], 2.6, hull)
    for i, tone in enumerate(("50342a", "33454c", "554a36", "3a444c", "50342a", "33454c", "4a3f38")):
        layer.box(x + 84 + i * 23, y - 47 - (i % 3) * 9, 21, 16 + (i % 3) * 9, rgb(tone))
    layer.line([(x + 274, y - 40), (x + 274, y - 78)], 2.6, hull)
    for i in range(4):
        lights.box(x + 29 + i * 10, y - 78, 5, 4, rgb("ffd79a", 0.95))
        lights.box(x + 29 + i * 10, y - 64, 5, 4, rgb("ffd79a", 0.5 if i % 2 else 0.9))
    lights.glow(x + 60, y - 132, 20, rgb("ffe9c4", 0.9))
    lights.glow(x + 274, y - 78, 16, rgb("ffe9c4", 0.8))


def smoke(layer):
    for i in range(26):
        t = i / 25
        layer.c.arc(SHIP_X + 38 - t * 210, HORIZON - 122 - t * 54 - math.sin(t * 7) * 9, 7 + t * 25, 0, math.tau)
        layer.c.set_source_rgba(*rgb("3a4049", 0.13 * (1 - t)))
        layer.c.fill()


def ravi(layer, x, foot):
    """The diver, seen from behind and a little aside, bag on the shoulder."""
    ink, edge = rgb("0d1318"), rgb("e59a62", 0.85)
    head = foot - 214
    layer.poly([(x - 22, foot), (x - 26, foot - 60), (x - 24, foot - 108), (x + 21, foot - 108),
                (x + 27, foot - 56), (x + 25, foot), (x + 7, foot), (x + 4, foot - 62), (x - 1, foot - 84),
                (x - 5, foot - 60), (x - 6, foot)], ink)
    layer.box(x - 31, foot - 7, 26, 8, ink)
    layer.box(x + 5, foot - 7, 28, 8, ink)
    c = layer.c
    c.move_to(x - 25, foot - 98)
    c.curve_to(x - 32, foot - 130, x - 34, foot - 158, x - 31, foot - 176)
    c.curve_to(x - 26, foot - 192, x - 12, foot - 194, x - 8, foot - 200)
    c.line_to(x + 9, foot - 200)
    c.curve_to(x + 14, foot - 193, x + 30, foot - 191, x + 34, foot - 174)
    c.curve_to(x + 37, foot - 150, x + 32, foot - 124, x + 25, foot - 98)
    c.close_path()
    c.set_source_rgba(*ink)
    c.fill()
    # Arms: one in the pocket, one holding the strap.
    layer.line([(x - 29, foot - 172), (x - 38, foot - 136), (x - 27, foot - 104)], 14, ink)
    layer.line([(x + 30, foot - 172), (x + 41, foot - 140), (x + 24, foot - 158)], 13, ink)
    c.save()
    c.translate(x, head)
    c.scale(1.0, 1.18)
    c.arc(0, 0, 14.5, 0, math.tau)
    c.restore()
    c.set_source_rgba(*ink)
    c.fill()
    layer.poly([(x - 16, head - 4), (x - 13, head - 18), (x + 2, head - 23), (x + 14, head - 17),
                (x + 17, head - 2), (x + 10, head + 8), (x - 12, head + 8)], ink)
    # Duffel bag hanging at the hip.
    c.save()
    c.translate(x + 36, foot - 92)
    c.rotate(0.2)
    c.scale(1.0, 0.52)
    c.arc(0, 0, 35, 0, math.tau)
    c.restore()
    c.set_source_rgba(*rgb("131b22"))
    c.fill()
    layer.line([(x - 26, foot - 180), (x + 12, foot - 140), (x + 32, foot - 106)], 4, rgb("1d2830"))
    # Rim of light from the sunset on the seaward side.
    layer.line([(x - 33, foot - 172), (x - 43, foot - 138), (x - 33, foot - 106)], 2.2, edge)
    layer.line([(x - 27, foot - 98), (x - 28, foot - 56), (x - 24, foot - 10)], 2.0, edge)
    layer.line([(x - 15, head - 10), (x - 15.5, head + 6)], 2.0, edge)


def pier(layer, glow_layer, rng):
    deck = 1196
    wood, dark = "26282a", "15191d"
    # Pilings first, wet at the foot.
    for x in range(2076, 3200, 148):
        layer.fade(x, deck + 20, 30, 260, rgb("1b1f22"), rgb("0b0f13"))
        layer.box(x, deck + 20, 5, 260, rgb("d98f5e", 0.2))
        for y in (deck + 86, deck + 92):
            layer.box(x - 3, y, 36, 5, rgb("0d1216"))
    layer.line([(2084, deck + 170), (2232, deck + 40)], 12, rgb("14181b"))
    layer.box(2036, deck, 1164, 27, rgb(wood))
    layer.box(2036, deck + 27, 1164, 13, rgb(dark))
    for x in range(2036, 3200, 23):
        layer.box(x, deck, 2, 27, rgb("121619"))
        if rng.random() < 0.5:
            layer.box(x + 3, deck + 1.5, 18, 2.6, rgb("e09a66", rng.uniform(0.1, 0.42)))
    layer.box(2036, deck - 1.5, 1164, 2.6, rgb("e8a874", 0.5))
    # Tyres hang along the side.
    for x in (2060, 2330, 2628, 2922):
        layer.c.set_line_width(13)
        layer.c.arc(x, deck + 52, 25, 0, math.tau)
        layer.c.set_source_rgba(*rgb("0a0e11"))
        layer.c.stroke()
        layer.line([(x, deck + 28), (x, deck + 10)], 3, rgb("4a3c2c"))
    # Bollard and its rope.
    layer.poly([(2086, deck), (2088, deck - 30), (2080, deck - 40), (2122, deck - 40), (2114, deck - 30),
                (2116, deck)], rgb("0f151a"))
    layer.box(2080, deck - 42, 42, 3, rgb("e59a62", 0.7))
    # Lamp post.
    layer.line([(2402, deck), (2402, deck - 300)], 9, rgb("10161b"))
    layer.line([(2402, deck - 300), (2396, deck - 326), (2352, deck - 334)], 7, rgb("10161b"))
    layer.poly([(2326, deck - 322), (2378, deck - 322), (2366, deck - 342), (2338, deck - 342)],
               rgb("10161b"))
    cone = cairo.LinearGradient(0, deck - 322, 0, deck)
    cone.add_color_stop_rgba(0, *rgb("ffd08a", 0.42))
    cone.add_color_stop_rgba(1, *rgb("ffd08a", 0.03))
    c = glow_layer.c
    c.move_to(2334, deck - 322)
    c.line_to(2370, deck - 322)
    c.line_to(2512, deck)
    c.line_to(2192, deck)
    c.close_path()
    c.set_source(cone)
    c.fill()
    glow_layer.glow(2352, deck - 318, 118, rgb("ffd596", 1.0))
    glow_layer.box(2334, deck - 323, 36, 5, rgb("fff4da"))
    layer.fade(2196, deck - 2, 316, 4, rgb("ffd08a", 0.75), rgb("ffd08a", 0.2))
    # Crates, a drum and coiled rope by the workshop.
    for x, y, w, h in ((2560, 74, 96, 74), (2664, 58, 74, 58), (2588, 138, 72, 64)):
        layer.box(x, deck - y, w, h, rgb("20262a"))
        layer.c.set_line_width(4)
        layer.c.rectangle(x + 5, deck - y + 5, w - 10, h - 10)
        layer.c.set_source_rgba(*rgb("12171b"))
        layer.c.stroke()
        layer.line([(x + 7, deck - y + h - 7), (x + w - 7, deck - y + 7)], 4, rgb("12171b"))
        layer.box(x, deck - y, w, 2.6, rgb("e8a874", 0.5))
        layer.box(x, deck - y, 2.4, h, rgb("e8a874", 0.32))
    layer.box(2744, deck - 88, 58, 88, rgb("3a2219"))
    for y in (88, 60, 30):
        layer.box(2741, deck - y, 64, 5, rgb("1a1412"))
    for i in range(4):
        layer.c.set_line_width(7)
        layer.c.save()
        layer.c.translate(2496, deck - 5 - i * 7)
        layer.c.scale(1.0, 0.24)
        layer.c.arc(0, 0, 38 - i * 2, 0, math.tau)
        layer.c.restore()
        layer.c.set_source_rgba(*rgb("5a4a36" if i % 2 else "463a2c"))
        layer.c.stroke()
    # Corner of the workshop with its painted sign.
    layer.box(2822, deck - 520, 378, 520, rgb("171e24"))
    for x in range(2822, 3200, 19):
        layer.box(x, deck - 520, 2.4, 520, rgb("0f151a"))
    layer.box(2822, deck - 520, 4, 520, rgb("e59a62", 0.42))
    layer.poly([(2782, deck - 512), (3200, deck - 604), (3200, deck - 580), (2782, deck - 490)],
               rgb("0e1418"))
    layer.box(2850, deck - 424, 282, 78, rgb("27323a"))
    layer.box(2850, deck - 424, 282, 3, rgb("e6cfa3", 0.6))
    layer.box(2850, deck - 349, 282, 3, rgb("e6cfa3", 0.6))
    layer.text("OFICINA MONTEIRO", 2991, deck - 385, 44, rgb("e6cfa3", 0.92))
    layer.box(2872, deck - 250, 120, 96, rgb("0f151a"))
    glow_layer.box(2878, deck - 244, 51, 84, rgb("ffbf6e", 0.75))
    glow_layer.box(2935, deck - 244, 51, 84, rgb("ffbf6e", 0.6))
    glow_layer.glow(2932, deck - 200, 190, rgb("ffae5a", 0.3))
    ravi(layer, 2224, deck)


def boat(layer):
    """Rescue launch, drawn alone so that the scene can rock it."""
    c = layer.c
    hull = [(20, 176), (52, 262), (404, 268), (468, 236), (520, 160), (410, 176)]
    layer.poly(hull, rgb("1a242c"))
    layer.poly([(32, 206), (38, 222), (482, 222), (497, 198)], rgb("a34c28"))
    layer.poly([(48, 252), (52, 266), (406, 272), (424, 260)], rgb("0c1115"))
    layer.poly([(20, 176), (410, 176), (520, 160), (520, 166), (410, 183), (20, 183)], rgb("d8cfbf"))
    layer.poly([(150, 176), (160, 84), (316, 84), (356, 176)], rgb("2f3b45"))
    layer.poly([(146, 86), (152, 72), (326, 72), (334, 86)], rgb("d8cfbf"))
    for quad in ([(172, 98), (222, 98), (222, 136), (168, 136)], [(234, 98), (304, 98), (320, 136), (234, 136)]):
        layer.poly(quad, rgb("e8a45e", 0.85))
    layer.line([(240, 72), (240, 8)], 5, rgb("222c34"))
    layer.line([(214, 34), (266, 34)], 4, rgb("222c34"))
    layer.line([(240, 12), (500, 160)], 1.8, rgb("222c34"))
    layer.line([(240, 12), (30, 176)], 1.8, rgb("222c34"))
    layer.line([(420, 174), (424, 146), (508, 134), (512, 160)], 3.4, rgb("8b97a0"))
    layer.line([(40, 176), (44, 146), (132, 146), (136, 176)], 3.4, rgb("8b97a0"))
    for x in (88, 372):
        c.set_line_width(9)
        c.arc(x, 200, 15, 0, math.tau)
        c.set_source_rgba(*rgb("c9552c"))
        c.stroke()
    layer.text("BOA HORA", 236, 199, 23, rgb("e6cfa3"))


def save(image, name, quality=88):
    path = OUT / name
    image.save(path, quality=quality, method=6)
    print(name, image.size, path.stat().st_size // 1024, "KB")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    rng = random.Random(1887)
    land, lights = Layer(), Layer()
    mountains(land, rng)
    smoke(land)
    freighter(land, lights)
    city(land, lights, rng)
    port(land, lights, rng)
    hill(land, lights, rng)
    lighthouse(land, lights)
    front, front_glow = Layer(), Layer()
    pier(front, front_glow, rng)
    launch = Layer(540, 290)
    boat(launch)

    save(land.image(), "menu_city.webp")
    glow = Image.new("RGB", (W, H))
    for part in (lights.image(), ):
        glow.paste(part.convert("RGB"), mask=part.getchannel("A"))
    save(glow, "menu_lights.webp")
    # The foreground keeps its lamp light in the same picture.
    near = Image.alpha_composite(front.image(), front_glow.image())
    save(near.crop((1900, 560, W, H)), "menu_pier.webp", 90)
    save(launch.image(), "menu_boat.webp", 90)
    if "--preview" in sys.argv:
        sky = Image.new("RGBA", (W, H), (60, 66, 78, 255))
        for part in (land.image(), lights.image(), front.image(), front_glow.image()):
            sky = Image.alpha_composite(sky, part)
        sky.alpha_composite(launch.image(), (1560, 1010))
        sky.convert("RGB").resize((1600, 720), Image.LANCZOS).save(sys.argv[-1])


if __name__ == "__main__":
    main()
