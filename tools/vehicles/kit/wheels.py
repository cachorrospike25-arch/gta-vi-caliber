"""Shared wheel library: rims, tyres and brakes. Modelled flat (axis = z,
outside = +z) with rim radius 1; width is modelled as WIDTH and scaled in the
game, so one mesh fits every car."""

import numpy as np

from .curves import rounded
from .geo import Geo, ball, box, circle, lathe, merge, prism, rect, rod, sweep

WIDTH = 0.9
HALF = WIDTH * 0.5
SEG = 36


def _around(piece, count, start=0.0):
    return merge([piece.copy().rotate("z", start + 360.0 * i / count) for i in range(count)])


def barrel(lip=0.07, look="rim", depth=None):
    """Flange, lip and the inside of the rim well."""
    inner = HALF - lip if depth is None else depth
    profile = [
        (0.86, -HALF),
        (0.86, inner - 0.02),
        (0.9, inner),
        (0.93, HALF - 0.05),
        (0.985, HALF - 0.012),
        (1.0, HALF - 0.03),
        (1.0, HALF - 0.09),
    ]
    face = lathe(profile[::-1], SEG, look, 40, cap=False)
    # The lathe is outward-facing; the visible side of a rim faces the axis.
    face = face.flipped() if _faces_out(face) else face
    return face


def _faces_out(g):
    mid = g.v[g.t].mean(axis=1)
    nn = g.n[g.t[:, 0]]
    return float((mid[:, 0] * nn[:, 0] + mid[:, 1] * nn[:, 1]).sum()) > 0


def back_plate():
    return lathe([(0.0, -0.06), (0.86, -0.06)], 24, "under", 30, cap=False)


def hub(radius=0.17, z=0.3, look="rim", nuts=5, cap="rim_dark"):
    body = lathe([(radius * 1.15, z - 0.2), (radius * 1.05, z - 0.02), (radius * 0.9, z), (0, z)], 18, look, 40,
                 cap=False)
    center = lathe([(0.085, z), (0.08, z + 0.022), (0.0, z + 0.03)], 14, cap, 40, cap=False)
    pieces = [body, center]
    for i in range(nuts):
        a = 2 * np.pi * i / nuts
        r = radius * 0.78
        pieces.append(rod((r * np.cos(a), r * np.sin(a), z - 0.01), (r * np.cos(a), r * np.sin(a), z + 0.018),
                          0.02, 0.018, 6, "dark_metal"))
    return merge(pieces)


def spoke(points, width0, width1, thick, look="rim", bevel=0.25, twist=0.0):
    """points: (radius, angle in degrees, z) from hub to rim."""
    path = np.array(
        [(r * np.cos(np.radians(a)), r * np.sin(np.radians(a)), z) for r, a, z in points]
    )
    n = len(path)
    fine = np.linspace(0, 1, n)
    out = []
    profile = rect(1.0, 1.0, bevel)
    ups = np.zeros((n, 3))
    ups[:, 2] = 1.0
    if twist:
        for i in range(n):
            a = np.radians(twist) * fine[i]
            tangent = path[min(i + 1, n - 1)] - path[max(i - 1, 0)]
            side = np.cross(tangent, [0, 0, 1.0])
            side /= np.linalg.norm(side)
            ups[i] = np.array([0, 0, 1.0]) * np.cos(a) + side * np.sin(a)
    from .geo import shaded

    v, f = [], []
    m = len(profile)
    tangent = np.gradient(path, axis=0)
    for i in range(n):
        t = tangent[i] / np.linalg.norm(tangent[i])
        side = np.cross(t, ups[i])
        side /= np.linalg.norm(side)
        up = np.cross(side, t)
        w = width0 + (width1 - width0) * fine[i]
        for a, b in profile:
            v.append(path[i] + side * a * w + up * b * thick)
    for i in range(n - 1):
        for k in range(m):
            q = (k + 1) % m
            f.append((i * m + k, i * m + q, (i + 1) * m + q, (i + 1) * m + k))
    g = shaded(v, f, look, 40)
    mid = g.v[g.t].mean(axis=1)
    center = path.mean(axis=0)
    if ((mid - center) * g.n[g.t[:, 0]]).sum() < 0:
        g = g.flipped()
    out.append(g)
    return merge(out)


# --- designs -----------------------------------------------------------------------


def popular():
    """Plastic cover with ten windows."""
    cover = lathe([(0.94, 0.30), (0.9, 0.36), (0.74, 0.40), (0.34, 0.42), (0.2, 0.44), (0, 0.45)], SEG, "rim", 40,
                  cap=False)
    windows = _around(
        prism(rounded([(0.54, -0.07), (0.8, -0.1), (0.8, 0.1), (0.54, 0.07)], 0.03, 0.2), 0.012, "rim_dark"), 10)
    windows.v[:, 2] += 0.412 - 0.06 * np.clip((np.hypot(windows.v[:, 0], windows.v[:, 1]) - 0.5) / 0.4, 0, 1)
    ring = lathe([(0.3, 0.425), (0.28, 0.445), (0.24, 0.445)], 20, "rim_dark", 40, cap=False)
    return merge([barrel(0.16), cover, windows, ring])


def five():
    arm = spoke([(0.12, 0, 0.3), (0.4, 0, 0.36), (0.7, 0, 0.36), (0.9, 0, 0.3)], 0.2, 0.27, 0.12)
    return merge([barrel(), back_plate(), hub(0.2, 0.36), _around(arm, 5)])


def ten():
    arm = spoke([(0.12, 0, 0.28), (0.4, 0, 0.36), (0.7, 0, 0.37), (0.9, 0, 0.32)], 0.07, 0.1, 0.1)
    return merge([barrel(), back_plate(), hub(0.19, 0.35), _around(arm, 10)])


def twin_five():
    a = spoke([(0.14, -9, 0.28), (0.42, -7.5, 0.36), (0.7, -8, 0.36), (0.9, -9, 0.3)], 0.07, 0.095, 0.1)
    b = spoke([(0.14, 9, 0.28), (0.42, 7.5, 0.36), (0.7, 8, 0.36), (0.9, 9, 0.3)], 0.07, 0.095, 0.1)
    return merge([barrel(), back_plate(), hub(0.2, 0.35), _around(merge([a, b]), 5)])


def turbine():
    arm = spoke([(0.2, 0, 0.32), (0.45, 9, 0.37), (0.7, 21, 0.36), (0.9, 34, 0.3)], 0.07, 0.12, 0.07, twist=35)
    return merge([barrel(), back_plate(), hub(0.24, 0.36, nuts=0), _around(arm, 14)])


def lattice():
    a = spoke([(0.2, 0, 0.3), (0.5, 10, 0.36), (0.78, 22, 0.34)], 0.05, 0.045, 0.07)
    b = spoke([(0.2, 0, 0.3), (0.5, -10, 0.36), (0.78, -22, 0.34)], 0.05, 0.045, 0.07)
    lip = lathe([(0.76, 0.33), (0.79, 0.37), (0.84, 0.35), (0.86, 0.3)], SEG, "rim", 40, cap=False)
    return merge([barrel(0.12), back_plate(), hub(0.22, 0.35, nuts=0), _around(merge([a, b]), 10), lip])


def aero():
    disc = lathe([(0.93, 0.33), (0.88, 0.385), (0.6, 0.41), (0.2, 0.42), (0, 0.42)], SEG, "rim", 40, cap=False)
    slot = prism(rounded([(0.42, -0.035), (0.86, -0.075), (0.86, 0.02), (0.42, 0.02)], 0.018, 0.2), 0.01, "rim_dark")
    slots = _around(slot, 7)
    slots.v[:, 2] += 0.418 - 0.03 * np.clip((np.hypot(slots.v[:, 0], slots.v[:, 1]) - 0.5) / 0.4, 0, 1)
    groove = lathe([(0.245, 0.4175), (0.24, 0.428), (0.2, 0.43), (0, 0.43)], 18, "gloss_black", 40, cap=False)
    return merge([barrel(0.1), disc, slots, groove])


def wire():
    pieces = [barrel(0.05, "chrome")]
    bar = []
    for i in range(18):
        a = 360.0 * i / 18
        for sign, z0, z1 in ((1, 0.32, 0.12), (-1, 0.12, 0.3)):
            p = np.radians(a)
            q = np.radians(a + sign * 26)
            bar.append(rod((0.14 * np.cos(p), 0.14 * np.sin(p), z0), (0.87 * np.cos(q), 0.87 * np.sin(q), z1),
                           0.011, 0.011, 4, "chrome"))
    knock = lathe([(0.15, 0.08), (0.15, 0.3), (0.11, 0.36), (0.07, 0.42), (0, 0.43)], 14, "chrome", 40, cap=False)
    return merge(pieces + bar + [knock, back_plate()])


def six():
    arm = spoke([(0.14, 0, 0.18), (0.45, 0, 0.27), (0.7, 0, 0.28), (0.9, 0, 0.22)], 0.24, 0.3, 0.14)
    dark = spoke([(0.42, 0, 0.352), (0.8, 0, 0.352)], 0.05, 0.1, 0.02, "rim_dark")
    return merge([barrel(0.14), back_plate(), hub(0.24, 0.3, nuts=6), _around(merge([arm, dark]), 6)])


def deep_dish():
    face = lathe([(0.78, 0.02), (0.74, 0.1), (0.3, 0.14), (0.0, 0.15)], SEG, "rim_dark", 40, cap=False)
    arm = spoke([(0.12, 0, 0.12), (0.45, 0, 0.17), (0.77, 0, 0.1)], 0.13, 0.16, 0.09)
    bolts = _around(ball((0.8, 0, 0.055), 0.014, "chrome", 6, 4), 24)
    lip = lathe([(0.76, 0.04), (0.84, 0.045), (0.87, 0.06)], SEG, "chrome", 40, cap=False)
    return merge([barrel(0.36, "chrome"), face, hub(0.2, 0.16), _around(arm, 7), bolts, lip])


def steel():
    disc = lathe([(0.88, 0.1), (0.8, 0.2), (0.62, 0.24), (0.42, 0.2), (0.3, 0.26), (0.16, 0.27), (0.14, 0.33),
                  (0, 0.34)], SEG, "rim", 40, cap=False)
    hole = lathe([(0.055, 0.0), (0.05, 0.008), (0, 0.008)], 10, "under", 40, cap=False)
    holes = _around(hole.move(0.66, 0, 0.228), 12)
    nuts = _around(rod((0.23, 0, 0.26), (0.23, 0, 0.295), 0.022, 0.02, 6, "dark_metal"), 5)
    return merge([barrel(0.1), disc, holes, nuts])


def blade():
    a = spoke([(0.16, 0, 0.3), (0.42, 3, 0.37), (0.68, 10, 0.36), (0.9, 18, 0.3)], 0.13, 0.05, 0.1)
    b = spoke([(0.3, 6, 0.34), (0.5, 18, 0.35), (0.72, 28, 0.34), (0.9, 34, 0.29)], 0.05, 0.05, 0.07, "rim_dark")
    return merge([barrel(), back_plate(), hub(0.2, 0.35), _around(merge([a, b]), 5)])


def truck():
    dish = lathe([(0.88, 0.02), (0.78, 0.1), (0.62, 0.02), (0.5, -0.02), (0.42, 0.0)], SEG, "rim", 40, cap=False)
    hole = lathe([(0.07, 0.0), (0.06, 0.012), (0, 0.012)], 10, "under", 40, cap=False)
    holes = _around(hole.move(0.7, 0, 0.05), 10)
    core = lathe([(0.42, 0.0), (0.4, 0.06), (0.24, 0.1), (0.2, 0.34), (0.16, 0.38), (0, 0.39)], 20, "rim_dark", 35,
                 cap=False)
    nuts = _around(rod((0.33, 0, 0.06), (0.33, 0, 0.13), 0.026, 0.024, 6, "satin"), 10)
    return merge([barrel(0.3), dish, holes, core, nuts])


def moto_five():
    arm = spoke([(0.1, 0, 0.0), (0.4, 0, 0.02), (0.62, 0, 0.0)], 0.1, 0.07, 0.3)
    a = spoke([(0.58, 0, 0.0), (0.88, 14, 0.0)], 0.05, 0.05, 0.24)
    b = spoke([(0.58, 0, 0.0), (0.88, -14, 0.0)], 0.05, 0.05, 0.24)
    axle = lathe([(0.15, -0.4), (0.15, 0.4)], 16, "rim_dark", 40)
    return merge([_moto_rim(), axle, _around(merge([arm, a, b]), 5)])


def moto_disc():
    face = lathe([(0.9, 0.0), (0.86, 0.16), (0.4, 0.2), (0.2, 0.32), (0, 0.33)], 28, "rim", 40, cap=False)
    other = face.copy().scale(1, 1, -1)
    hole = lathe([(0.1, 0.0), (0.09, 0.012), (0, 0.012)], 12, "under", 40, cap=False)
    holes = _around(hole.move(0.62, 0, 0.17), 6)
    return merge([_moto_rim(), face, other, holes, holes.copy().scale(1, 1, -1)])


def moto_wire():
    pieces = [_moto_rim("chrome"), lathe([(0.16, -0.4), (0.12, -0.2), (0.12, 0.2), (0.16, 0.4)], 14, "satin", 40)]
    for i in range(16):
        a = 360.0 * i / 16
        for sign in (1, -1):
            p, q = np.radians(a), np.radians(a + sign * 24)
            pieces.append(rod((0.13 * np.cos(p), 0.13 * np.sin(p), 0.32 * sign),
                              (0.9 * np.cos(q), 0.9 * np.sin(q), 0.0), 0.009, 0.009, 4, "chrome"))
    return merge(pieces)


def _moto_rim(look="rim"):
    ring = [(0.88, -0.3), (0.86, -0.12), (0.86, 0.12), (0.88, 0.3), (0.98, 0.42), (1.0, 0.42), (1.0, 0.34)]
    inner = lathe(ring, 30, look, 45, cap=False)
    inner = inner.flipped() if _faces_out(inner) else inner
    side = lathe([(1.0, -0.42), (0.98, -0.42), (0.88, -0.3)], 30, look, 45, cap=False)
    return merge([inner, side.flipped() if side.n[:, 2].mean() > 0 else side])


RIMS = {
    "rim_popular": popular,
    "rim_five": five,
    "rim_ten": ten,
    "rim_twin": twin_five,
    "rim_turbine": turbine,
    "rim_lattice": lattice,
    "rim_aero": aero,
    "rim_wire": wire,
    "rim_six": six,
    "rim_dish": deep_dish,
    "rim_steel": steel,
    "rim_blade": blade,
    "rim_truck": truck,
    "rim_moto_five": moto_five,
    "rim_moto_disc": moto_disc,
    "rim_moto_wire": moto_wire,
}


# --- tyres --------------------------------------------------------------------------


def tyre(ratio, grooves=4, blocky=0.0, seg=40, round_shape=False):
    """Outer radius 1, width 1 (scaled in the game); rim radius = ratio."""
    h = 0.5
    if round_shape:
        t = np.linspace(-1.15, 1.15, 15)
        profile = [(1.0 - (1.0 - np.cos(a)) * 0.42, h * np.sin(a) / np.sin(1.15)) for a in t]
        profile = [(ratio * 0.98, -h * 0.72)] + profile + [(ratio * 0.98, h * 0.72)]
    else:
        side = [(ratio * 0.985, h * 0.8), (ratio * 1.03, h * 0.93), ((1 + ratio) * 0.5, h), (0.95, h * 0.95),
                (0.985, h * 0.84)]
        tread = []
        if grooves:
            edges = np.linspace(-h * 0.8, h * 0.8, grooves * 2 + 1)
            for i in range(grooves):
                a, b = edges[i * 2 + 1] - 0.02, edges[i * 2 + 1] + 0.02
                tread += [(1.0, a), (0.972, a + 0.004), (0.972, b - 0.004), (1.0, b)]
        profile = [(r, -z) for r, z in side] + tread + side[::-1]
    g = lathe(profile, seg, "tyre", 40, cap=False)
    if blocky > 0.0:
        lug = box((blocky * 1.3, 0.2, 0.34), (1.0 - blocky * 0.35, 0, 0), "tyre", 0.012)
        rows = []
        for i in range(22):
            for k, z in enumerate((-0.3, 0.3)):
                rows.append(lug.copy().move(0, 0, z).rotate("z", (i + 0.5 * k) * 360 / 22))
        g = merge([g] + rows)
    radius = np.hypot(g.v[:, 0], g.v[:, 1])
    g.uv = np.stack([np.arctan2(g.v[:, 1], g.v[:, 0]) / (2 * np.pi), g.v[:, 2]], axis=1)
    g.w = (radius > 0.96).astype(float)
    return g


TYRES = {
    "tyre_comfort": (0.655, 4, 0.0, False),
    "tyre_sport": (0.76, 3, 0.0, False),
    "tyre_offroad": (0.60, 2, 0.035, False),
    "tyre_truck": (0.58, 4, 0.0, False),
    "tyre_classic": (0.62, 3, 0.0, False),
    "tyre_moto": (0.72, 0, 0.0, True),
    "tyre_scooter": (0.60, 0, 0.0, True),
}


def brake():
    """Disc and caliper; rim radius 1, sits behind the spokes."""
    disc = lathe([(0.3, 0.0), (0.72, 0.0), (0.72, 0.05), (0.32, 0.05), (0.28, 0.16), (0.0, 0.17)], 28, "disc", 40)
    path = [(0.64 * np.cos(np.radians(a)), 0.64 * np.sin(np.radians(a)), 0.03) for a in (150, 165, 180, 195, 210)]
    caliper = sweep(path, rect(0.16, 0.24, 0.05), "caliper", np.array([0, 0, 1.0]), angle=40)
    return merge([disc, caliper])


def cheap_wheel(seg=14, rim="rim", ratio=0.66):
    """Whole wheel for distant models: outer radius 1, width 1."""
    rubber = lathe([(ratio, -0.42), (0.96, -0.46), (1.0, -0.3), (1.0, 0.3), (0.96, 0.46), (ratio, 0.42)], seg, "tyre",
                   50, cap=False)
    disc = lathe([(ratio, 0.4), (ratio * 0.9, 0.25), (ratio * 0.3, 0.32), (0, 0.33)], seg, rim, 50, cap=False)
    return merge([rubber, disc])


__all__ = ["RIMS", "TYRES", "Geo", "brake", "cheap_wheel", "circle", "tyre"]
