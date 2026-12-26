"""Step 2 of the chart: draws Ilhavera as a printed-looking navigation chart.

Usage: python3 tools/interface/gen_map.py <field dir> [--preview out.png]
Input: files written by dump_map_fields.gd. Output:
  game/interface/map/ilhavera_chart.webp  4096 px, 2 m per pixel, whole world
  <field dir>/city_plan.json              quads for build_map_plan.gd
Needs numpy, Pillow and pycairo.
"""

import json
import math
import pathlib
import random
import sys

import cairo
import numpy as np
from PIL import Image

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import map_city as city  # noqa: E402
import map_ornaments as ornaments  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "game/interface/map"
N = 4096


def rgb(text):
    return np.array([int(text[i : i + 2], 16) for i in (0, 2, 4)], dtype=np.float32) / 255.0


SEA = [(0.0, "6f9ea0"), (2.0, "5b8c94"), (5.0, "477785"), (10.0, "376476"), (20.0, "2b5265"),
       (31.0, "234557"), (60.0, "1b3646")]
NATURE = {"wilderness": "7f8a6b", "farmland": "9c9568", "forest": "4f6e58", "mountains": "87826f"}
BEACH = "d9c69c"
GROUND = {
    "port": "7c858b", "financial": "8b949c", "park": "6f8f68", "luxury": "93947f",
    "beachfront": "a0967f", "commercial": "97897f", "residential": "8a9280", "industrial": "85827d",
    "workers": "938a7f", "midtown": "8d8d92", "airport": "7f8a78", "hill": "9b8977",
    "fishing_town": "889092", "rural_town": "969073", "mountain_town": "8d8d88",
}
FLAT = (city.POOL, city.RUNWAY, city.MARK)
BLOCK = {city.GREEN: "7f946c", city.PAVED: "a3a199"}
BUILDING = {
    city.HOUSE: "c9beab", city.TOWER: "c3ccd2", city.SHED: "b1b6b6", city.VILLA: "ddd3bd",
    city.POOL: "58a3ab", city.BOX: "b06a45", city.PLACE: "f0dfb8", city.RUNWAY: "5a636a",
    city.MARK: "e9e4d6",
}
BOXES = ("b06a45", "4f7f8a", "8f4a35", "c49a56", "5f7585", "a8a69c")
ROADS = {  # type: (casing, fill, extra casing metres)
    "dirt": ("57503f", "cfbd92", 1.0), "road": ("4a4d48", "e4d9bd", 2.4),
    "street": ("59616a", "e8e2d4", 1.6), "avenue": ("4b545d", "f7f0e0", 2.4),
    "highway": ("5d4732", "eab66c", 3.0),
}


class Field:
    """Terrain arrays at chart resolution plus point lookups."""

    def __init__(self, folder: pathlib.Path):
        self.layout = json.loads((folder / "layout.json").read_text())
        size = self.layout["size"]
        self.half = self.layout["half"]
        self.metres = 2 * self.half / N
        raw = [np.fromfile(folder / f"{name}.f32", "<f4").reshape(size, size) for name in ("height", "coast")]
        self.height, self.coast = (
            np.asarray(Image.fromarray(a).resize((N, N), Image.BICUBIC), dtype=np.float32) for a in raw
        )
        axis = (np.arange(N, dtype=np.float32) + 0.5) * self.metres - self.half
        self.x, self.z = np.meshgrid(axis, axis)

    def height_at(self, x, z):
        column = min(max(int((x + self.half) / self.metres), 0), N - 1)
        row = min(max(int((z + self.half) / self.metres), 0), N - 1)
        return float(self.height[row, column])

    def gap(self, rect):
        x0, z0, w, d = rect
        dx = np.maximum(np.maximum(x0 - self.x, self.x - x0 - w), 0)
        dz = np.maximum(np.maximum(z0 - self.z, self.z - z0 - d), 0)
        return np.hypot(dx, dz)


def smooth(low, high, value):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def noise(seed, cell, octaves=3):
    """Soft value noise, -1..1."""
    generator = np.random.default_rng(seed)
    total = np.zeros((N, N), np.float32)
    weight, norm = 1.0, 0.0
    for _ in range(octaves):
        side = max(N // cell, 2) + 3
        grid = Image.fromarray(generator.uniform(-1, 1, (side, side)).astype(np.float32))
        total += weight * np.asarray(grid.resize((N, N), Image.BICUBIC), np.float32)
        norm += weight
        weight *= 0.5
        cell = max(cell // 2, 2)
    return total / norm


def blur(array, sigma):
    """Gaussian blur of a float field; wide ones run on a reduced copy."""
    scale = max(int(sigma // 3), 1)
    work = array
    if scale > 1:
        small = (array.shape[1] // scale, array.shape[0] // scale)
        work = np.asarray(Image.fromarray(array).resize(small, Image.BOX), np.float32)
    width = sigma / scale
    reach = int(width * 3) + 1
    weights = np.exp(-0.5 * (np.arange(-reach, reach + 1) / width) ** 2)
    weights /= weights.sum()
    for axis in (0, 1):
        padded = np.pad(work, [(reach, reach) if a == axis else (0, 0) for a in (0, 1)], "edge")
        total = np.zeros_like(work)
        for i, weight in enumerate(weights):
            window = slice(i, i + work.shape[axis])
            total += np.float32(weight) * (padded[window, :] if axis == 0 else padded[:, window])
        work = total
    if scale > 1:
        work = np.asarray(Image.fromarray(work).resize(array.shape[::-1], Image.BICUBIC), np.float32)
    return work


def mix(base, color, alpha):
    return base + (color - base) * alpha[..., None]


def hillshade(height, metres, strength):
    dz, dx = np.gradient(height * strength, metres)
    inverse = 1.0 / np.sqrt(dx * dx + dz * dz + 1.0)
    total = np.zeros_like(height)
    for azimuth, altitude, weight in ((315, 42, 0.62), (270, 35, 0.2), (15, 38, 0.18)):
        a, e = math.radians(azimuth), math.radians(altitude)
        lx, lz, ly = math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)
        total += weight * np.clip((-dx * lx - dz * lz + ly) * inverse, 0, 1)
    return total


def contour(field, step, width, metres):
    """Antialiased iso-lines of `field` every `step`, as alpha 0..1."""
    gz, gx = np.gradient(field, metres)
    slope = np.hypot(gx, gz)
    away = np.abs(field / step - np.round(field / step)) * step
    pixels = away / np.maximum(slope * metres, 1e-4)
    return np.clip(width / 2 + 0.5 - pixels, 0, 1) * smooth(0.004, 0.02, slope)


def paint_sea(field):
    depth = np.maximum(-field.height, 0.0)
    offshore = smooth(-330, -1500, field.coast)
    shown = np.where(depth > 30, 31 + 29 * offshore, depth)
    stops = np.array([stop for stop, _ in SEA], np.float32)
    colors = np.stack([rgb(color) for _, color in SEA])
    image = np.stack([np.interp(shown, stops, colors[:, i]) for i in range(3)], -1).astype(np.float32)
    # Flat tint steps between the isobaths, as on printed charts.
    for level in (2.0, 5.0, 10.0, 20.0, 30.0):
        edge = smooth(-0.5, 0.5, shown - level) * 0.035
        image = image * (1.0 - edge[..., None])
    ivory = rgb("f3ede0")
    for level, alpha in ((2.0, 0.34), (5.0, 0.3), (10.0, 0.26), (20.0, 0.22), (30.0, 0.18)):
        gz, gx = np.gradient(depth, field.metres)
        slope = np.maximum(np.hypot(gx, gz) * field.metres, 1e-3)
        line = np.clip(1.1 - np.abs(depth - level) / slope, 0, 1)
        image = mix(image, ivory, line * alpha)
    image *= (1.0 + 0.018 * noise(5, 96, 4))[..., None]
    return image


def paint_land(field):
    # Biomes meet along wandering, feathered borders, never along the rects.
    regions = {region["id"]: region["rects"][0] for region in field.layout["regions"]}
    warped = Field.__new__(Field)
    image = np.broadcast_to(rgb(NATURE["wilderness"]), (N, N, 3)).copy()
    for seed, name in ((21, "mountains"), (24, "forest"), (27, "farmland")):
        warped.x = field.x + noise(seed, 420) * 520 + noise(seed + 1, 90) * 90
        warped.z = field.z + noise(seed + 2, 420) * 520 + noise(seed + 1, 90) * 90
        x0, z0, w, d = regions[name]
        core = warped.gap([x0 + 90, z0 + 90, w - 180, d - 180])
        image = mix(image, rgb(NATURE[name]), 1.0 - smooth(0, 340, core))
    high = smooth(120, 420, field.height)
    image = mix(image, rgb("a7a294"), high * 0.75)
    low = smooth(40, 4, field.height) * smooth(700, 100, field.coast)
    image = mix(image, rgb("98956f"), low * 0.35)
    image *= (1.0 + 0.055 * noise(31, 40, 4) + 0.03 * noise(32, 8, 2))[..., None]
    image = mix(image, rgb(BEACH), smooth(78, 34, field.coast + 9 * noise(41, 60)))
    south = smooth(2030, 2050, field.z) * smooth(2520, 2330, np.abs(field.x))
    image = mix(image, rgb(BEACH), south * smooth(230, 170, field.coast))
    return image


def paint_relief(field, image):
    soft = blur(field.height, 1.2)
    shade = hillshade(soft, field.metres, 1.9)
    flat = math.sin(math.radians(42)) * 0.62 + math.sin(math.radians(35)) * 0.2 + math.sin(math.radians(38)) * 0.18
    ratio = shade / flat
    image *= np.clip(0.5 + 0.5 * ratio, 0.56, 1.28)[..., None]
    broad = blur(field.height, 26)
    image *= np.clip(1.0 + (field.height - broad) * 0.006, 0.84, 1.12)[..., None]
    quiet = smooth(60, 200, field.coast)
    for rect in [field.layout["city"], *field.layout["towns"], [2560, -768, 896, 1920]]:
        quiet = quiet * smooth(20, 170, field.gap(rect))
    brown = rgb("4e4634")
    image = mix(image, brown, contour(soft, 20.0, 0.9, field.metres) * quiet * 0.3)
    return mix(image, brown, contour(soft, 100.0, 1.6, field.metres) * quiet * 0.42)


def paint_urban(field, image):
    for region in reversed(field.layout["regions"]):
        if region["style"] not in GROUND:
            continue
        for rect in region["rects"]:
            alpha = 1.0 - smooth(0, 3, field.gap(rect))
            tint = np.broadcast_to(rgb(GROUND[region["style"]]), image.shape)
            shade = np.ones((N, N, 1), np.float32)
            if region["style"] == "hill":
                shade = (hillshade(field.height, field.metres, 1.0) / 0.64)[..., None]
            image = image + (tint * np.clip(shade, 0.7, 1.2) - image) * alpha[..., None]
    quay = 1.0 - smooth(0, 2, field.gap(field.layout["quay"]))
    return mix(image, rgb("8a9196"), quay)


def compose_base(field):
    land = np.clip(field.coast / field.metres + 0.5, 0, 1)
    land = np.maximum(land, 1.0 - np.clip(field.gap(field.layout["quay"]) / field.metres + 0.5, 0, 1))
    ground = paint_urban(field, paint_relief(field, paint_land(field)))
    image = mix(paint_sea(field), np.zeros(3, np.float32), np.zeros((N, N), np.float32))
    # Soft shadow of the coast on the water, then the shore line itself.
    shade = smooth(-46, 0, field.coast) * (1 - land) * 0.16
    image = mix(image, rgb("0f2029"), shade)
    image = image * (1 - land[..., None]) + ground * land[..., None]
    cx, cz, radius, level = field.layout["lake"]
    near = np.hypot(field.x - cx, field.z - cz) < radius * 1.25
    depth = np.where(near, level - field.height, -1)
    lake = np.clip(depth / 0.35, 0, 1)
    tint = rgb("5b8c94") + (rgb("2b5265") - rgb("5b8c94")) * np.clip(depth / 13, 0, 1)[..., None]
    image = image * (1 - lake[..., None]) + tint * lake[..., None]
    rim = np.clip(1 - np.abs(depth) / 0.5, 0, 1) * near
    image = mix(image, rgb("33383a"), rim * 0.6)
    line = np.clip(1.25 - np.abs(field.coast) / field.metres, 0, 1)
    line *= 1 - (field.gap(field.layout["quay"]) < 4)
    return mix(image, rgb("2c3336"), line * 0.75).astype(np.float32)


class Painter:
    """Cairo canvas in world metres over the numpy image."""

    def __init__(self, image, half):
        self.data = np.zeros((N, N, 4), np.uint8)
        self.data[..., :3] = np.clip(image[..., ::-1] * 255 + 0.5, 0, 255).astype(np.uint8)
        self.data[..., 3] = 255
        self.surface = cairo.ImageSurface.create_for_data(self.data, cairo.FORMAT_RGB24, N, N, N * 4)
        self.ink = cairo.Context(self.surface)
        self.ink.scale(N / (2 * half), N / (2 * half))
        self.ink.translate(half, half)
        self.ink.set_line_join(cairo.LINE_JOIN_ROUND)

    def color(self, text, alpha=1.0):
        r, g, b = rgb(text)
        self.ink.set_source_rgba(float(r), float(g), float(b), alpha)

    def polygon(self, points):
        self.ink.move_to(*points[0])
        for point in points[1:]:
            self.ink.line_to(*point)
        self.ink.close_path()

    def line(self, points, width, text, alpha=1.0, cap=cairo.LINE_CAP_BUTT, dash=()):
        self.ink.set_line_cap(cap)
        self.ink.set_line_width(width)
        self.ink.set_dash(dash)
        self.color(text, alpha)
        self.ink.move_to(*points[0])
        for point in points[1:]:
            self.ink.line_to(*point)
        self.ink.stroke()
        self.ink.set_dash(())


def draw_fields(painter, field):
    """Crop parcels of Campo Bonança."""
    rng = random.Random(4)
    ink = painter.ink
    tints = ("b3a45f", "8f9a5a", "a99868", "7f8f55", "bcae74", "968a58")
    for i in range(-3400, -1450, 132):
        for j in range(-2560, -700, 104):
            x, z = i + rng.uniform(-14, 14), j + rng.uniform(-12, 12)
            w, d = rng.uniform(88, 122), rng.uniform(62, 92)
            corners = [(x, z), (x + w, z), (x + w, z + d), (x, z + d)]
            near_road = any(field.near_road(px, pz, 26) for px, pz in corners + [(x + w / 2, z + d / 2)])
            steep = max(field.height_at(*c) for c in corners) - min(field.height_at(*c) for c in corners) > 17
            coast = min(field.coast_at(*c) for c in corners) < 170
            if near_road or steep or coast or rng.random() < 0.2:
                continue
            painter.polygon(corners)
            painter.color(rng.choice(tints), 0.72)
            ink.fill_preserve()
            painter.color("4e4634", 0.35)
            ink.set_line_width(1.4)
            ink.stroke()
            horizontal = rng.random() < 0.5
            for k in range(1, 12):
                t = k / 12
                a = (x, z + d * t) if horizontal else (x + w * t, z)
                b = (x + w, z + d * t) if horizontal else (x + w * t, z + d)
                painter.line([a, b], 0.9, "4e4634", 0.16)


def draw_trees(painter, field, plan):
    rng = random.Random(11)
    regions = {region["id"]: region["rects"][0] for region in field.layout["regions"]}

    def inside(rect, x, z):
        return rect[0] < x < rect[0] + rect[2] and rect[1] < z < rect[1] + rect[3]

    urban = [field.layout["city"], *field.layout["towns"], [2560, -768, 896, 1920]]
    spots = []
    z = -3700.0
    while z < 2700:
        x = -3800.0
        while x < 3800:
            px, pz = x + rng.uniform(-9, 9), z + rng.uniform(-9, 9)
            chance = 0.13
            if inside(regions["forest"], px, pz):
                chance = 0.82
            elif inside(regions["farmland"], px, pz):
                chance = 0.035
            elif inside(regions["mountains"], px, pz):
                chance = 0.3 * max(0.0, 1 - field.height_at(px, pz) / 240)
            if rng.random() < chance * field.clump_at(px, pz) and field.coast_at(px, pz) > 85:
                on_beach = pz > 2040 and abs(px) < 2400
                if not on_beach and not any(inside(rect, px, pz) for rect in urban):
                    level = field.height_at(px, pz)
                    if not field.near_road(px, pz, 15) and level > 2.5:
                        lake = math.hypot(px - field.layout["lake"][0], pz - field.layout["lake"][1])
                        if lake > field.layout["lake"][2] * 1.02:
                            spots.append((px, pz, rng.uniform(3.4, 6.2)))
            x += 13
        z += 13
    ink = painter.ink
    for group, dark, light in ((spots, "33493c", "6d8a66"), (plan.trees, "4c6b49", "86a274")):
        painter.color("1b2a2a", 0.3)
        for x, z, r in group:
            ink.arc(x + r * 0.45, z + r * 0.45, r, 0, math.tau)
            ink.close_path()
        ink.fill()
        painter.color(dark, 0.95)
        for x, z, r in group:
            ink.arc(x, z, r, 0, math.tau)
            ink.close_path()
        ink.fill()
        painter.color(light, 0.8)
        for x, z, r in group:
            ink.arc(x - r * 0.25, z - r * 0.28, r * 0.52, 0, math.tau)
            ink.close_path()
        ink.fill()
    return len(spots)


def building_color(kind, quad):
    """Roof colour with a small stable variation per building."""
    if kind == city.BOX:
        return BOXES[int(quad[0][0] * 7 + quad[0][1] * 13) % len(BOXES)]
    base = rgb(BUILDING[kind])
    if kind in (city.HOUSE, city.TOWER, city.SHED, city.VILLA):
        base = base * (0.93 + 0.13 * (int(quad[0][0] * 31 + quad[0][1] * 17) % 7) / 6)
    return "".join(f"{round(min(float(v), 1.0) * 255):02x}" for v in base)


def draw_plan(painter, plan):
    ink = painter.ink
    for kind, quad in plan.blocks:
        painter.polygon(quad)
        painter.color(BLOCK[kind], 0.92)
        ink.fill()
    for width, points in plan.paths:
        painter.line(points, width, "d8cda9" if width < 10 else "9ab377", 0.9, cairo.LINE_CAP_ROUND)
    painter.color("10181d", 0.34)
    for kind, height, quad in plan.buildings:
        if kind in FLAT:
            continue
        reach = min(1.5 + height * 0.16, 15)
        for i in range(4):
            a, b = quad[i], quad[(i + 1) % 4]
            painter.polygon([a, b, (b[0] + reach, b[1] + reach), (a[0] + reach, a[1] + reach)])
            ink.fill()
    for kind, height, quad in plan.buildings:
        painter.polygon(quad)
        painter.color(building_color(kind, quad))
        ink.fill_preserve()
        if kind not in (city.MARK, city.RUNWAY):
            painter.color("4a4840", 0.55 if kind != city.PLACE else 0.9)
            ink.set_line_width(1.0 if kind != city.PLACE else 1.8)
            ink.stroke()
        else:
            ink.new_path()


def draw_roads(painter, roads):
    for kind in ("dirt", "road", "street", "avenue", "highway"):
        casing, fill, extra = ROADS[kind]
        group = [road for road in roads if road["type"] == kind]
        for road in group:
            painter.line(road["points"], road["width"] + extra * 2, casing, 0.75, cairo.LINE_CAP_ROUND)
        for road in group:
            dash = (9, 6) if kind == "dirt" else ()
            cap = cairo.LINE_CAP_BUTT if dash else cairo.LINE_CAP_ROUND
            painter.line(road["points"], road["width"], fill, 1.0, cap, dash)


def add_lookups(field):
    """Point queries used while scattering trees and fields."""
    grid = {}
    for road in field.layout["roads"]:
        for (ax, az), (bx, bz) in zip(road["points"], road["points"][1:]):
            steps = max(int(math.hypot(bx - ax, bz - az) / 8), 1)
            for i in range(steps + 1):
                t = i / steps
                x, z = ax + (bx - ax) * t, az + (bz - az) * t
                grid.setdefault((int(x // 32), int(z // 32)), []).append((x, z, road["width"] / 2))

    def near_road(x, z, margin):
        cx, cz = int(x // 32), int(z // 32)
        for i in (-1, 0, 1):
            for j in (-1, 0, 1):
                for rx, rz, half in grid.get((cx + i, cz + j), ()):
                    if (rx - x) ** 2 + (rz - z) ** 2 < (half + margin) ** 2:
                        return True
        return False

    clump = np.clip(noise(51, 70, 3) * 1.5 + 0.72, 0, 1)

    def sample(array):
        def at(x, z):
            column = min(max(int((x + field.half) / field.metres), 0), N - 1)
            row = min(max(int((z + field.half) / field.metres), 0), N - 1)
            return float(array[row, column])

        return at

    field.near_road = near_road
    field.coast_at = sample(field.coast)
    field.clump_at = sample(clump)


def save_plan(plan, path):
    """Vector layer, one entry per quad: [rgb, height, x0, z0, ... x3, z3]."""
    def flat(quad):
        return [round(value, 1) for point in quad for value in point]

    data = {
        "blocks": [[BLOCK[kind], 0, *flat(quad)] for kind, quad in plan.blocks],
        "buildings": [
            [building_color(kind, quad), 0 if kind in FLAT else round(height, 1), *flat(quad)]
            for kind, height, quad in plan.buildings
        ],
    }
    path.write_text(json.dumps(data, separators=(",", ":")))
    print(len(plan.blocks), "blocks,", len(plan.buildings), "buildings")


def main():
    folder = pathlib.Path(sys.argv[1])
    OUT.mkdir(parents=True, exist_ok=True)
    field = Field(folder)
    add_lookups(field)
    plan = city.build(field.layout, field.height_at)
    painter = Painter(compose_base(field), field.half)
    ornaments.draw_beach(painter, field)
    draw_fields(painter, field)
    draw_plan(painter, plan)
    print(draw_trees(painter, field, plan), "wild trees")
    draw_roads(painter, field.layout["roads"])
    ornaments.draw_sea(painter, field)
    painter.surface.flush()
    image = Image.fromarray(painter.data[..., 2::-1].copy())
    image.save(OUT / "ilhavera_chart.webp", quality=94, method=5)
    save_plan(plan, folder / "city_plan.json")
    if "--preview" in sys.argv:
        image.resize((1400, 1400), Image.LANCZOS).save(sys.argv[sys.argv.index("--preview") + 1])
        image.save(folder / "chart_full.png", compress_level=1)


if __name__ == "__main__":
    main()
