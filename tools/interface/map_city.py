"""Block and building footprints for the chart, seeded per tile.

Pure planning, no drawing: every function returns quads in world metres. The
raster chart and the vector layer of the game are both drawn from this plan,
so they always agree. Named places use their real footprint and position.
"""

import math
import random

# Kinds of quad; the painters give each one a colour.
HOUSE, TOWER, SHED, VILLA, POOL, BOX, PLACE, GREEN, WATER, PAVED, RUNWAY, MARK = range(12)


class Plan:
    """Lists of quads: blocks (ground of a lot) and buildings (with height)."""

    def __init__(self):
        self.blocks = []  # (kind, [4 points])
        self.buildings = []  # (kind, height, [4 points])
        self.trees = []  # (x, z, radius)
        self.paths = []  # (width, [points])
        self.keep_out = []  # rects (x0, z0, x1, z1) reserved for named places

    def block(self, kind, x0, z0, x1, z1):
        if x1 > x0 and z1 > z0:
            self.blocks.append((kind, rect_quad(x0, z0, x1, z1)))

    def building(self, kind, height, x0, z0, x1, z1):
        if x1 - x0 < 2 or z1 - z0 < 2:
            return
        for a, b, c, d in self.keep_out:
            if x0 < c and x1 > a and z0 < d and z1 > b:
                return
        self.buildings.append((kind, height, rect_quad(x0, z0, x1, z1)))


def rect_quad(x0, z0, x1, z1):
    return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]


def turned_quad(cx, cz, width, depth, angle):
    c, s = math.cos(angle), math.sin(angle)
    corners = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    return [
        (cx + (u * width * c - v * depth * s) / 2, cz + (u * width * s + v * depth * c) / 2)
        for u, v in corners
    ]


# --- rows of buildings along the street sides of a lot -----------------------

ROWS = {
    # style: (width range, depth range, height range, gap, setback, kind, inner chance)
    "commercial": ((11, 19), (17, 25), (9, 20), 0.6, 0.0, HOUSE, 0.5),
    "midtown": ((17, 30), (19, 27), (14, 40), 1.5, 1.0, HOUSE, 0.35),
    "workers": ((8, 11), (12, 16), (5, 8), 0.5, 1.5, HOUSE, 0.6),
    "residential": ((13, 18), (11, 15), (5, 8), 6.0, 5.0, HOUSE, 0.0),
    "beachfront": ((26, 42), (17, 23), (25, 60), 7.0, 3.0, TOWER, 0.3),
    "fishing_town": ((8, 12), (9, 13), (4, 6), 3.0, 2.0, HOUSE, 0.3),
    "rural_town": ((9, 13), (10, 14), (4, 6), 5.0, 3.0, HOUSE, 0.2),
    "mountain_town": ((9, 13), (10, 14), (5, 7), 4.0, 2.5, HOUSE, 0.2),
}


def plan_rows(plan, rng, style, lot):
    widths, depths, heights, gap, setback, kind, inner = ROWS[style]
    x0, z0, x1, z1 = lot
    depth_ns = rng.uniform(*depths)
    # North and south rows run the full width; east and west fill between them.
    for north in (True, False):
        x = x0 + setback
        while x < x1 - widths[0]:
            width = min(rng.uniform(*widths), x1 - setback - x)
            depth = min(depth_ns * rng.uniform(0.85, 1.1), (z1 - z0) * 0.42)
            top = z0 + setback if north else z1 - setback - depth
            plan.building(kind, rng.uniform(*heights), x, top, x + width, top + depth)
            x += width + gap * rng.uniform(0.6, 1.4)
    reach = depth_ns * 1.1 + setback + gap + 2
    for west in (True, False):
        z = z0 + reach
        while z < z1 - reach - widths[0]:
            width = min(rng.uniform(*widths), z1 - reach - z)
            depth = min(rng.uniform(*depths), (x1 - x0) * 0.42)
            left = x0 + setback if west else x1 - setback - depth
            plan.building(kind, rng.uniform(*heights), left, z, left + depth, z + width)
            z += width + gap * rng.uniform(0.6, 1.4)
    if rng.random() < inner:
        cx, cz = (x0 + x1) / 2 + rng.uniform(-6, 6), (z0 + z1) / 2 + rng.uniform(-6, 6)
        half = rng.uniform(5, 11)
        plan.building(kind, 6, cx - half, cz - half * 0.8, cx + half, cz + half * 0.8)


def plan_financial(plan, rng, lot):
    x0, z0, x1, z1 = lot
    plan.block(PAVED, x0, z0, x1, z1)
    split = rng.choice([(2, 2), (2, 1), (1, 2), (2, 2)])
    for i in range(split[0]):
        for j in range(split[1]):
            w, d = (x1 - x0) / split[0], (z1 - z0) / split[1]
            cx, cz = x0 + (i + 0.5) * w, z0 + (j + 0.5) * d
            half_w = min(w * rng.uniform(0.3, 0.4), 26)
            half_d = min(d * rng.uniform(0.3, 0.4), 26)
            height = rng.uniform(45, 130)
            plan.building(TOWER, 9, cx - half_w - 4, cz - half_d - 3, cx + half_w + 4, cz + half_d + 3)
            plan.building(TOWER, height, cx - half_w, cz - half_d, cx + half_w, cz + half_d)


def plan_luxury(plan, rng, lot):
    x0, z0, x1, z1 = lot
    columns = max(int((x1 - x0) // 40), 1)
    rows = max(int((z1 - z0) // 44), 1)
    for i in range(columns):
        for j in range(rows):
            w, d = (x1 - x0) / columns, (z1 - z0) / rows
            cx = x0 + (i + 0.5) * w + rng.uniform(-3, 3)
            cz = z0 + (j + 0.5) * d + rng.uniform(-3, 3)
            half_w, half_d = rng.uniform(8, 12), rng.uniform(6, 9)
            plan.building(VILLA, 8, cx - half_w, cz - half_d, cx + half_w, cz + half_d)
            if rng.random() < 0.6:
                wing = rng.uniform(5, 8)
                plan.building(VILLA, 5, cx - half_w, cz + half_d, cx - half_w + wing, cz + half_d + 7)
            pool_x = cx + rng.uniform(1, 5)
            plan.building(POOL, 0, pool_x, cz + half_d + 4, pool_x + 8, cz + half_d + 8.5)
            for _ in range(4):
                plan.trees.append(
                    (cx + rng.uniform(-w, w) * 0.45, cz + rng.uniform(-d, d) * 0.45, rng.uniform(2, 3.4))
                )


def plan_sheds(plan, rng, lot):
    x0, z0, x1, z1 = lot
    plan.block(PAVED, x0, z0, x1, z1)
    if rng.random() < 0.5:
        half = (x0 + x1) / 2
        lots = [(x0, z0, half, z1), (half, z0, x1, z1)]
    else:
        half = (z0 + z1) / 2
        lots = [(x0, z0, x1, half), (x0, half, x1, z1)]
    for a, b, c, d in lots:
        pad = rng.uniform(5, 9)
        plan.building(SHED, rng.uniform(8, 14), a + pad, b + pad, c - pad, d - pad * rng.uniform(1, 2.4))


def plan_containers(plan, rng, rect):
    x0, z0, x1, z1 = rect
    plan.block(PAVED, x0, z0, x1, z1)
    z = z0 + 14
    while z < z1 - 16:
        x = x0 + 14
        while x < x1 - 30:
            if rng.random() < 0.82:
                length = rng.choice([12.2, 24.6, 36.8])
                plan.building(BOX, rng.choice([2.6, 5.2, 7.8]), x, z, min(x + length, x1 - 12), z + 9.8)
            x += 42
        z += 20 if rng.random() < 0.8 else 34


def plan_hill(plan, rng, rect, height_at):
    """Stacked houses that follow the slope of Morro do Farol."""
    x0, z0, x1, z1 = rect
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    step = 11.5
    z = z0 + 10
    while z < z1 - 8:
        x = x0 + 10
        while x < x1 - 8:
            px, pz = x + rng.uniform(-3.4, 3.4), z + rng.uniform(-3.4, 3.4)
            level = height_at(px, pz)
            # Lanes climb the slope; density falls toward the lighthouse.
            bearing = math.atan2(pz - cz, px - cx)
            reach = math.hypot(px - cx, pz - cz)
            alley = abs(math.sin(bearing * 9 + reach * 0.011)) < 6.5 / max(reach, 40)
            terrace = (reach + math.sin(bearing * 5) * 14) % 64 < 6
            if level < 88 and not alley and not terrace and rng.random() < 0.9:
                gx = height_at(px + 6, pz) - height_at(px - 6, pz)
                gz = height_at(px, pz + 6) - height_at(px, pz - 6)
                angle = math.atan2(gz, gx) + rng.uniform(-0.12, 0.12) if abs(gx) + abs(gz) > 0.6 else 0
                quad = turned_quad(px, pz, rng.uniform(5.5, 8.5), rng.uniform(6, 9.5), angle)
                plan.buildings.append((HOUSE, rng.uniform(4, 9), quad))
            x += step
        z += step


def plan_park(plan, rng, rect, trees=360):
    x0, z0, x1, z1 = rect
    plan.block(GREEN, x0, z0, x1, z1)
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    w, d = x1 - x0, z1 - z0
    ring = [
        (cx + math.cos(a) * w * 0.38, cz + math.sin(a) * d * 0.38)
        for a in [i * math.tau / 40 for i in range(41)]
    ]
    plan.paths.append((3.4, ring))
    for ax, az in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        plan.paths.append((3.0, [(cx + ax * w * 0.49, cz + az * d * 0.49), (cx + ax * w * 0.16, cz + az * d * 0.14)]))
    for _ in range(trees):
        x, z = rng.uniform(x0 + 5, x1 - 5), rng.uniform(z0 + 5, z1 - 5)
        plan.trees.append((x, z, rng.uniform(2.4, 4.6)))


def plan_golf(plan, rng, rect):
    x0, z0, x1, z1 = rect
    plan.block(GREEN, x0, z0, x1, z1)
    for _ in range(9):
        x, z = rng.uniform(x0 + 50, x1 - 50), rng.uniform(z0 + 35, z1 - 35)
        angle = rng.uniform(0, math.pi)
        reach = rng.uniform(26, 48)
        dx, dz = math.cos(angle) * reach, math.sin(angle) * reach
        plan.paths.append((17.0, [(x - dx, z - dz), (x, z + 5), (x + dx, z + dz)]))
    for _ in range(170):
        plan.trees.append((rng.uniform(x0 + 6, x1 - 6), rng.uniform(z0 + 6, z1 - 6), rng.uniform(2.2, 4.0)))


def plan_airport(plan, rng):
    plan.block(GREEN, 2560, -768, 3456, 1152)
    plan.block(PAVED, 2720, 20, 3000, 500)
    plan.buildings.append((RUNWAY, 0, rect_quad(3188, -730, 3233, 1110)))
    plan.buildings.append((RUNWAY, 0, rect_quad(3058, -690, 3076, 1070)))
    for z in (-690, -240, 200, 640, 1052):
        plan.buildings.append((RUNWAY, 0, rect_quad(3058, z, 3200, z + 18)))
    plan.buildings.append((RUNWAY, 0, rect_quad(2990, 200, 3070, 224)))
    for i in range(30):
        plan.buildings.append((MARK, 0, rect_quad(3209.6, -700 + i * 60, 3211.4, -672 + i * 60)))
    for z in (-420, -330, 700, 800):
        plan.building(SHED, 14, 2800, z, 2860, z + 62)


def lots_of_tile(entry, tile, half, blocked):
    """Lot rectangle of an urban tile, inset where a road runs along it."""
    tx, ty, north, south, west, east, style = entry
    x0, z0 = tx * tile - half, ty * tile - half
    lot = (
        x0 + max(west, 0),
        z0 + max(north, 0),
        x0 + tile - max(east, 0),
        z0 + tile - max(south, 0),
    )
    center = (x0 + tile / 2, z0 + tile / 2)
    for bx, bz, bw, bd in blocked:
        if bx < center[0] < bx + bw and bz < center[1] < bz + bd:
            return None, style
    return lot, style


def build(layout, height_at) -> Plan:
    plan = Plan()
    for place in layout["places"]:
        (px, pz), (fx, fz), (w, d) = place["pos"], place["facing"], place["size"]
        cx, cz = px - fx * d / 2, pz - fz * d / 2
        reach = max(w, d) / 2 + 3 if abs(fx * fz) > 0.01 else 0
        half_w, half_d = (w / 2, d / 2) if abs(fz) > 0.5 else (d / 2, w / 2)
        plan.keep_out.append(
            (
                cx - max(half_w + 2, reach),
                cz - max(half_d + 2, reach),
                cx + max(half_w + 2, reach),
                cz + max(half_d + 2, reach),
            )
        )
    supers = {block["id"]: block["rect"] for block in layout["superblocks"]}
    blocked = [rect for name, rect in supers.items() if name != "hospital"]
    for entry in layout["sides"]:
        lot, style = lots_of_tile(entry, layout["tile"], layout["half"], blocked)
        if lot is None or style in ("airport", "park", "hill"):
            continue
        rng = random.Random(entry[0] * 1009 + entry[1] * 9176 + 5)
        green = style in ("residential", "luxury", "rural_town", "mountain_town")
        plan.block(GREEN if green else PAVED, *lot)
        if style in ROWS:
            plan_rows(plan, rng, style, lot)
            if green:
                for _ in range(16):
                    plan.trees.append((rng.uniform(lot[0] + 4, lot[2] - 4), rng.uniform(lot[1] + 4, lot[3] - 4), rng.uniform(1.8, 3.2)))
        elif style == "financial":
            plan_financial(plan, rng, lot)
        elif style == "luxury":
            plan_luxury(plan, rng, lot)
        else:
            plan_sheds(plan, rng, lot)
    plan_superblocks(plan, supers, height_at)
    plan_airport(plan, random.Random(9))
    for place in layout["places"]:
        (px, pz), (fx, fz), (w, d) = place["pos"], place["facing"], place["size"]
        if place["secret"]:
            continue
        angle = math.atan2(-fx, fz)
        quad = turned_quad(px - fx * d / 2, pz - fz * d / 2, w, d, angle)
        plan.buildings.append((PLACE, 12, quad))
    return plan


def plan_superblocks(plan, supers, height_at):
    rng = random.Random(77)

    def inner(name, inset=16):
        x, z, w, d = supers[name]
        return (x + inset, z + inset, x + w - inset, z + d - inset)

    plan_hill(plan, rng, inner("hill", 15), height_at)
    plan_park(plan, rng, inner("park", 15))
    plan_golf(plan, rng, inner("golf"))
    plan_containers(plan, rng, inner("container_yard"))
    for name in ("stadium", "mall", "campus", "steelworks"):
        x0, z0, x1, z1 = inner(name, 14)
        plan.block(GREEN if name == "campus" else PAVED, x0, z0, x1, z1)
    x0, z0, x1, z1 = inner("steelworks", 18)
    for i in range(4):
        left = x0 + 118 + i * 88
        plan.building(SHED, 18, left, z0 + 20, left + 74, z0 + 118 + (i % 2) * 46)
        plan.building(SHED, 12, left, z1 - 96, left + 70, z1 - 20)
    x0, z0, x1, z1 = inner("campus", 18)
    for i in range(3):
        plan.building(HOUSE, 12, x0 + 8 + i * 74, z0 + 8, x0 + 62 + i * 74, z0 + 30)
        plan.building(HOUSE, 12, x0 + 8 + i * 74, z0 + 60, x0 + 28 + i * 74, z0 + 118)
    for _ in range(90):
        plan.trees.append((rng.uniform(x0, x1), rng.uniform(z0, z1), rng.uniform(2.2, 4.0)))
