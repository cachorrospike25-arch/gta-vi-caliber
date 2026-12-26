"""Shared cutting and painting recipes for tops, bottoms and shoes."""

import numpy as np

import garment
import paint
from garment import Garment, Panel
from regions import smoothstep


def middle(g: Garment):
    """Depth (z) of the side seam at every vertex, following the limbs."""
    p = g.pivots
    y = g.height
    torso = np.interp(y, [p["thigh.L"][1], p["neck"][1]], [p["thigh.L"][2] + 0.008, p["upperarm.L"][2]])
    chain = [p[n + ".L"][2] for n in ("upperarm", "forearm", "hand")]
    arm = np.interp(g.arm, [0, 1, 2], chain)
    chain = [p[n + ".L"] for n in ("foot", "shin", "thigh")]
    leg = np.interp(y, [c[1] for c in chain], [c[2] + 0.004 for c in chain])
    share = np.clip(g.arm_share * 1.6, 0, 1)
    below = smoothstep(p["thigh.L"][1] + 0.03, p["thigh.L"][1] - 0.05, y)
    trunk = torso * (1 - below) + leg * below
    return trunk * (1 - share) + arm * share


def top_panels(g: Garment, sleeves=True, open_front=False):
    """front, back and two halves per sleeve."""
    if sleeves:
        g.split(g.shoulder_field())
    else:
        g.split(np.full(len(g.points), -1.0))
    g.split(g.points[:, 2] - middle(g))
    if open_front:
        front = g.points[:, 2] < middle(g)
        g.split(np.where(front, g.points[:, 0], 1.0))

    def choose(centre, key):
        if open_front:
            key //= 2
        behind = key % 2 == 1
        side = ".L" if centre[0] < 0 else ".R"
        out = (0, 0, 1.0 if behind else -1.0)
        if key >= 2:
            direction = g.pivots["upperarm" + side] - g.pivots["forearm" + side]
            up = direction / np.linalg.norm(direction)
            return Panel(("sleeve_back" if behind else "sleeve_front") + side, up, out)
        name = "back" if behind else "front"
        if open_front and not behind:
            name += side
        return Panel(name, (0, 1, 0), out)

    g.name_panels(choose)


def leg_panels(g: Garment):
    """front.L, front.R, back.L, back.R with centre and side seams."""
    g.split(g.points[:, 2] - middle(g))
    g.split(g.points[:, 0])

    def choose(centre, key):
        behind = key // 2 == 1
        side = ".L" if centre[0] < 0 else ".R"
        return Panel(("back" if behind else "front") + side, (0, 1, 0), (0, 0, 1.0 if behind else -1.0))

    g.name_panels(choose)


def is_neck(g):
    low = g.pivots["neck"][1] - 0.16
    return lambda p: p[1] > low and abs(p[0]) < 0.14


def is_cuff(g):
    reach = abs(g.pivots["upperarm.L"][0]) + 0.02
    low = g.pivots["thigh.L"][1] + 0.05
    return lambda p: abs(p[0]) > reach and p[1] > low


def is_hem(g):
    neck, cuff = is_neck(g), is_cuff(g)
    return lambda p: not neck(p) and not cuff(p)


SLEEVES = ("sleeve_front.L", "sleeve_front.R", "sleeve_back.L", "sleeve_back.R")


def torso_folds(c: paint.Canvas, g: Garment, amount=1.0, seed=0):
    """Pull lines from the armpits and soft drape down to the hem."""
    p = g.pivots
    pit = p["upperarm.L"][1] - 0.085
    reach = abs(p["upperarm.L"][0]) - 0.012
    random = np.random.RandomState(seed + 11)
    for names, share in ((("front", "front.L", "front.R"), 1.0), (("back",), 0.8)):
        for side in (-1, 1):
            for k in range(4):
                start = (side * (reach - 0.004 * k), pit - 0.018 * k + random.uniform(-0.006, 0.006))
                angle = np.radians(18 + 21 * k + random.uniform(-6, 6))
                length = random.uniform(0.07, 0.13)
                end = (start[0] - side * np.cos(angle) * length, start[1] - np.sin(angle) * length)
                c.fold(names, start, end, 0.013, 0.0030 * amount * share, seed + k)
    waist = p["thigh.L"][1] + 0.14
    low = smoothstep(waist + 0.17, waist - 0.02, c.v)
    body = c.on("front", "back", "front.L", "front.R") * low
    c.drape(body, 90 + 10, 0.06, 0.0026 * amount, 5.0, seed)
    band = np.exp(-(((c.v - waist) / 0.05) ** 2)) * c.on("front", "back", "front.L", "front.R")
    c.drape(band, 12, 0.032, 0.0016 * amount, 5.0, seed + 3)


def sleeve_folds(c: paint.Canvas, g: Garment, amount=1.0, elbow=True, seed=0):
    p = g.pivots
    mask = c.on(*SLEEVES)
    c.drape(mask, 35, 0.045, 0.0018 * amount, 4.0, seed)
    if not elbow:
        return
    for side in (".L", ".R"):
        a, b = p["upperarm" + side], p["forearm" + side]
        up = (a - b) / np.linalg.norm(a - b)
        level = b @ up
        for name, out in (("sleeve_front", -1.0), ("sleeve_back", 1.0)):
            right = np.cross(up, (0, 0, out))
            centre = b @ right
            for k in range(-3, 4):
                v = level + 0.017 * k
                tilt = 0.006 * k + (0.008 if k % 2 else -0.006)
                c.fold(
                    (name + side,), (centre - 0.05, v - tilt), (centre + 0.05, v + tilt), 0.009, 0.0022 * amount, k + 9
                )


__all__ = ["garment", "Garment"]
