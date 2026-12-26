"""Interiors: seats, dashboard, steering wheel, console, pedals, lining."""

import numpy as np

from . import panels
from .curves import inset, rounded
from .geo import ball, box, lathe, merge, prism, rect, rod, sweep, torus
from .skin import normals, round_box
from .curves import smin


def seat(width=0.5, back=0.62, pal="seat", tilt=20.0, sport=False, head=True, tris=460, length=0.5, thick=0.13):
    """Bucket seat. Origin: hip point on the cushion top, facing +y."""
    w = width * 0.5
    side = 0.05 if sport else 0.03
    cushion = round_box((0, 0.12, -0.055), (w, length * 0.5, thick * 0.5), 0.05)
    wing_a = round_box((w - 0.04, 0.12, -0.02 + side * 0.4), (0.05, length * 0.47, 0.05 + side * 0.5), 0.04)
    a = np.radians(tilt)
    c, s = np.cos(a), np.sin(a)

    def turned(shape):
        def f(x, y, z):
            yy, zz = y + 0.13, z + 0.02
            return shape(x, yy * c + zz * s, -yy * s + zz * c)

        return f

    rest = turned(round_box((0, -0.03, back * 0.5), (w * 0.94, 0.055, back * 0.5), 0.05))
    wing_b = turned(round_box((w - 0.05, 0.02 + side * 0.5, back * 0.44), (0.05, 0.06 + side * 0.6, back * 0.36), 0.04))
    rest_head = turned(round_box((0, -0.02, back + 0.12), (0.125, 0.05, 0.075), 0.045))

    def f(x, y, z):
        ax = np.abs(x)
        d = smin(cushion(x, y, z), wing_a(ax, y, z), 0.03)
        d2 = smin(rest(x, y, z), wing_b(ax, y, z), 0.03)
        d = smin(d, d2, 0.02)
        return d

    lo, hi = (-w - 0.06, -0.62, -0.2), (w + 0.06, 0.5, back + 0.3)
    pieces = [panels.blob(f, lo, hi, 0.02, tris, pal)]
    if head:
        pieces.append(panels.blob(rest_head, (-0.2, -0.75, back * 0.7), (0.2, 0.2, back + 0.35), 0.016, 90, pal))
        top = np.array([0, -0.13 - (back) * s, back * c])
        for x in (-0.05, 0.05):
            pieces.append(rod(top + (x, 0.0, -0.06), top + (x, -0.02, 0.07), 0.006, seg=5, pal="chrome"))
    pieces.append(box((width * 0.7, length * 0.8, 0.1), (0, 0.1, -0.16), "dash", 0.0))
    return merge(pieces)


def bench(width, back=0.56, pal="seat", tilt=22.0, tris=420, length=0.5):
    """Full-width rear seat. Origin like seat()."""
    w = width * 0.5
    a = np.radians(tilt)
    c, s = np.cos(a), np.sin(a)
    cushion = round_box((0, 0.12, -0.07), (w, length * 0.5, 0.08), 0.05)
    rest = round_box((0, -0.03, back * 0.5), (w, 0.06, back * 0.5), 0.05)

    def f(x, y, z):
        yy, zz = y + 0.13, z + 0.02
        return smin(cushion(x, y, z), rest(x, yy * c + zz * s, -yy * s + zz * c), 0.02)

    lo, hi = (-w - 0.06, -0.55, -0.22), (w + 0.06, 0.5, back + 0.12)
    pieces = [panels.blob(f, lo, hi, 0.028, tris, pal)]
    for x in (-width * 0.3, width * 0.3):
        top = np.array([x, -0.13 - back * 0.98 * s, back * 0.98 * c + 0.02])
        pieces.append(box((0.23, 0.08, 0.13), tuple(top), pal, 0.03))
    return merge(pieces)


def steering_wheel(radius=0.185, style="modern", maker=None):
    """Lies in the xz plane facing the driver (-y). Origin at the hub."""
    rim = torus(radius, 0.0145, 30, 7, "dash")
    pieces = [rim]
    if style == "classic":
        for a in (0, 120, 240):
            pieces.append(rod((0.03, 0, 0), (radius, 0, 0), 0.006, seg=5, pal="chrome").rotate("z", a + 90))
        pieces.append(lathe([(0.05, -0.02), (0.045, 0.012), (0.02, 0.02), (0, 0.02)], 14, "chrome", 40))
        pieces[0].paint("accent")
    elif style == "truck":
        for a in (45, 135, 225, 315):
            pieces.append(rod((0.05, 0, -0.01), (radius, 0, 0), 0.012, seg=5, pal="dash").rotate("z", a))
        pieces.append(lathe([(0.085, -0.03), (0.08, 0.0), (0, 0.006)], 16, "dash", 40))
    else:
        pad = prism(rounded([(-0.075, -0.05), (0.075, -0.05), (0.085, 0.045), (-0.085, 0.045)], 0.03, 0.05),
                    0.03, "dash", 0.008)
        pieces.append(pad.move(0, 0, -0.012))
        for x0, x1, z1, w in ((0.07, radius, 0.012, 0.045), (-0.07, -radius, 0.012, 0.045)):
            pieces.append(sweep([(x0, 0.0, 0.004), (x1, z1, 0)], rect(w, 0.016, 0.004), "dash", np.array([0, 0, 1.0])))
        low = "satin" if style == "sport" else "dash"
        pieces.append(sweep([(0, -0.04, 0.002), (0, -radius, 0)], rect(0.05, 0.014, 0.004), low,
                            np.array([0, 0, 1.0])))
    if maker:
        from .parts import emblem

        pieces.append(emblem(maker, 0.022).move(0, 0, 0.022))
    g = merge(pieces)
    # xy plane facing +z  ->  xz plane facing -y
    return g.rotate("x", 90)


def dashboard(half, y_face, y_wind, z_top, z_low, driver_x, style="modern", trim="accent", bow=0.10, hood=True):
    """Dash as a swept section, with binnacle, vents and centre stack.
    y_face: where the face meets the occupants, y_wind: at the windscreen."""
    n = 11
    x = np.linspace(-half, half, n)
    r = np.abs(x) / half
    depth = y_wind - y_face
    section = np.array([
        (0.0, z_low), (-0.0, z_low + (z_top - z_low) * 0.45), (0.01, z_top - 0.07), (0.035, z_top - 0.012),
        (0.08, z_top), (depth * 0.7, z_top + 0.01), (depth, z_top - 0.02), (depth, z_low), (0.12, z_low - 0.02),
    ])
    v, f = [], []
    m = len(section)
    for i in range(n):
        for dy, z in section:
            v.append((x[i], y_face + dy - bow * r[i] ** 2.2 * (1 if dy < depth * 0.6 else 0.3), z))
    for i in range(n - 1):
        for k in range(m):
            q = (k + 1) % m
            f.append((i * m + k, (i + 1) * m + k, (i + 1) * m + q, i * m + q))
    from .geo import shaded

    body = shaded(v, f, "dash", 45)
    mid = body.v[body.t].mean(axis=1)
    core = np.array([0, y_face + depth * 0.5, (z_top + z_low) * 0.5])
    if ((mid - core) * body.n[body.t[:, 0]])[:, 1:].sum() < 0:
        body = body.flipped()
    pieces = [body]

    def strip(z, h, look, inset_x=0.06, lift=0.004):
        xs = np.linspace(-half + inset_x, half - inset_x, n)
        rr = np.abs(xs) / half
        base = np.stack([xs, y_face - bow * rr**2.2 - lift, np.full(n, z)], axis=1)
        return sweep(base, rect(h, 0.01, 0.002), look, np.array([0, -1.0, 0]), angle=30)

    pieces.append(strip(z_top - 0.155, 0.03 if style != "classic" else 0.16, trim))
    # Vents
    for vx in (-half + 0.13, -0.10, 0.10, half - 0.13):
        yy = y_face - bow * (abs(vx) / half) ** 2.2
        if style == "classic" and abs(vx) < 0.2:
            continue
        pieces.append(box((0.13, 0.02, 0.055), (vx, yy - 0.002, z_top - 0.09), "gloss_black", 0.006))
        for k in range(3):
            pieces.append(box((0.115, 0.01, 0.004), (vx, yy - 0.014, z_top - 0.105 + k * 0.016), "satin"))
    marks = {}
    yy = y_face - bow * (abs(driver_x) / half) ** 2.2
    if hood:
        arc = [(0.17 * np.cos(t), 0.075 * np.sin(t)) for t in np.linspace(0.0, np.pi, 9)]
        rows = []
        for dy, k in ((-0.045, 1.0), (0.14, 0.9)):
            rows.append([(driver_x + a * k, yy + dy, z_top - 0.012 + b * k) for a, b in arc])
        vv = rows[0] + rows[1]
        c = len(arc)
        ff = [(i, i + 1, c + i + 1, c + i) for i in range(c - 1)]
        shell = shaded(vv, ff, "dash", 60)
        if shell.n[:, 2].mean() < 0:
            shell = shell.flipped()
        pieces += [shell, shell.flipped()]
        marks["gauge"] = ((driver_x, yy + 0.012, z_top + 0.014), 0.27, 0.10)
        pieces.append(box((0.31, 0.012, 0.13), (driver_x, yy + 0.022, z_top + 0.0), "gloss_black"))
    else:
        marks["gauge"] = ((driver_x, yy - 0.012, z_top - 0.085), 0.3, 0.11)
    if style == "classic":
        pieces.append(box((0.17, 0.016, 0.06), (0, y_face - 0.012, z_top - 0.10), "chrome", 0.004))
        pieces.append(box((0.10, 0.01, 0.028), (0, y_face - 0.022, z_top - 0.095), "screen"))
    else:
        big = 0.26 if style in ("luxury", "sport") else 0.2
        pieces.append(box((big + 0.02, 0.02, big * 0.62), (0, y_face - 0.018, z_top - 0.0), "gloss_black", 0.006))
        pieces.append(box((big, 0.004, big * 0.54), (0, y_face - 0.03, z_top - 0.0), "screen"))
        for k in range(3):
            pieces.append(lathe([(0.019, 0), (0.018, 0.018), (0, 0.02)], 12, "satin", 40).rotate("x", 90)
                          .move((k - 1) * 0.065, y_face - 0.002, z_top - 0.2))
    return merge(pieces), marks


def console(y0, y1, z_floor, z_top, width=0.2, lever="auto", look="dash"):
    """Centre tunnel with gear lever, tray and armrest."""
    length = y0 - y1
    pieces = [box((width, length, z_top - z_floor), (0, (y0 + y1) * 0.5, (z_top + z_floor) * 0.5), look, 0.02)]
    pieces.append(box((width * 0.72, length * 0.42, 0.006), (0, y0 - length * 0.3, z_top + 0.001), "gloss_black"))
    gy = y0 - length * 0.3
    if lever == "manual":
        pieces.append(lathe([(0.045, 0), (0.02, 0.05), (0.008, 0.06)], 10, "rubber", 50, cap=False).move(0, gy, z_top))
        pieces.append(rod((0, gy, z_top + 0.03), (0, gy - 0.02, z_top + 0.15), 0.006, seg=6, pal="chrome"))
        pieces.append(ball((0, gy - 0.021, z_top + 0.165), 0.024, "dash", 10, 6))
    else:
        pieces.append(box((0.045, 0.07, 0.05), (0, gy, z_top + 0.03), "dash", 0.012))
        pieces.append(box((0.046, 0.03, 0.01), (0, gy, z_top + 0.052), "satin", 0.003))
    for k in range(2):
        pieces.append(lathe([(0.04, 0.0), (0.04, 0.008), (0.034, 0.008), (0.033, 0.002)], 14, "satin", 40, cap=False)
                      .move(0, gy - 0.13 - k * 0.095, z_top))
    pieces.append(box((width * 0.92, length * 0.34, 0.07), (0, y1 + length * 0.17, z_top + 0.035), "seat", 0.02))
    return merge(pieces)


def pedals(x, y, z, manual=False):
    pieces = []
    spots = ((-0.1, 0.05), (0.02, 0.06), (0.13, 0.05)) if manual else ((-0.03, 0.1), (0.12, 0.05))
    for dx, w in spots:
        pad = box((w, 0.012, 0.07), (0, 0, 0), "rubber", 0.004).rotate("x", -35).move(x + dx, y, z + 0.12)
        pieces += [pad, rod((x + dx, y + 0.02, z + 0.13), (x + dx, y + 0.12, z + 0.3), 0.007, seg=5, pal="dark_metal")]
    return merge(pieces)


def door_card(car, part, look="dash", depth=0.075, tris=70):
    """Inner trim that follows the door skin, with armrest and pull."""
    pieces = [(v, t) for (p, l), (v, t) in car.raw.items() if p == part and l not in ("window",)]
    if not pieces:
        return
    v = np.concatenate([p[0] for p in pieces])
    base, ts = 0, []
    for p in pieces:
        ts.append(p[1] + base)
        base += len(p[0])
    t = np.concatenate(ts)
    b = car.b
    z = v[t].mean(axis=1)[:, 2]
    low = z < b.belt(b.s(v[t].mean(axis=1)[:, 1])) + 0.0
    if low.any():
        lv, lt = _take(v, t[low])
        dv, dt = panels.decimate(lv, lt, tris)
        card = panels.offset(b.f, dv, dt, -depth, look, True)
        car.add(card, part)
        rim = _close(car, dv, dt, depth, look)
        if rim is not None:
            car.add(rim, part)
        lo, hi = lv.min(axis=0), lv.max(axis=0)
        yc, length = (lo[1] + hi[1]) * 0.5, (hi[1] - lo[1])
        z_arm = lo[2] + (hi[2] - lo[2]) * 0.62
        x_arm = float(b.side(np.array(yc), np.array(z_arm))) - depth - 0.03
        car.add(box((0.07, length * 0.5, 0.05), (x_arm, yc - length * 0.02, z_arm), "seat", 0.016), part)
        car.add(box((0.012, 0.1, 0.02), (x_arm + 0.028, yc + length * 0.28, z_arm + 0.09), "chrome", 0.005), part)
    if (~low).any():
        hv, ht = _take(v, t[~low])
        dv, dt = panels.decimate(hv, ht, 60)
        car.add(panels.offset(b.f, dv, dt, -0.03, "dash", True), part)


def _take(v, t):
    used, index = np.unique(t, return_inverse=True)
    return v[used], index.reshape(-1, 3)


def _close(car, v, t, depth, look):
    """Wall between a panel's border and its inner copy (door edges)."""
    from .geo import shaded

    edges, n, _ = panels.border_frame(car.b.f, v, t)
    if n is None:
        return None
    inner = v - n * depth
    count = len(v)
    both = np.concatenate([v - n * 0.02, inner])
    quads = [(a, a + count, b + count, b) for a, b in edges]
    return shaded(both, quads, look, 40)


def lining(car, look="lining", thick=0.035, tris=260):
    """Inside of roof and pillars, from the same panels seen from within."""
    b = car.b
    for (part, kind), (v, t) in car.raw.items():
        if part.startswith("door") or kind in ("window", "hole", "bed", "open"):
            continue
        c = v[t].mean(axis=1)
        high = c[:, 2] > b.belt(b.s(c[:, 1])) + 0.02
        if not b.open_top:
            high &= b.greenhouse(c[:, 0], c[:, 1], c[:, 2]) < 0.004
        if high.sum() < 8:
            continue
        hv, ht = _take(v, t[high])
        dv, dt = panels.decimate(hv, ht, max(int(tris * panels.area_of(hv, ht) / 1.6), 16))
        car.add(panels.offset(b.f, dv, dt, -thick, look, True), part)


def floor(half, y0, y1, z, look="carpet"):
    """Floor pan with raised toe board and sills."""
    pieces = [
        box((half * 2, y0 - y1, 0.02), (0, (y0 + y1) * 0.5, z - 0.01), look),
        box((half * 2, 0.02, 0.36), (0, 0, 0.17), look).rotate("x", -28).move(0, y0 + 0.02, z),
    ]
    for s in (-1, 1):
        pieces.append(box((0.07, y0 - y1, 0.1), (s * (half + 0.005), (y0 + y1) * 0.5, z + 0.03), "plastic", 0.015))
    return merge(pieces)


def rear_mirror(y, z, x=0.0):
    glass = box((0.2, 0.012, 0.055), (0, 0, 0), "dash", 0.006)
    face = box((0.186, 0.002, 0.043), (0, -0.008, 0), "mirror")
    stem = rod((0, 0.01, 0.01), (0, 0.05, 0.07), 0.007, seg=5, pal="dash")
    return merge([glass, face, stem]).rotate("z", 12).move(x, y, z)


__all__ = [name for name in dir() if not name.startswith("_")]
_ = (inset, normals)
