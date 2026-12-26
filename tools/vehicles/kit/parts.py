"""Exterior details shared by all cars: lamps, grilles, mirrors, handles,
wipers, exhausts, badges. Every function adds pieces to a Car."""

import numpy as np

from . import panels
from .curves import densify, inset, rounded
from .geo import Geo, ball, box, circle, lathe, merge, prism, rect, rod, smooth_path, sweep, tube
from .skin import ellipsoid, normals, project, round_box


# --- helpers ---------------------------------------------------------------------


def spans(poly, axis, value):
    """Intervals where the line coordinate[axis] == value is inside a polygon."""
    hits = []
    n = len(poly)
    other = 1 - axis
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        if (a[axis] > value) != (b[axis] > value):
            t = (value - a[axis]) / (b[axis] - a[axis])
            hits.append(a[other] + (b[other] - a[other]) * t)
    hits.sort()
    return list(zip(hits[::2], hits[1::2]))


def outline_strip(car, chart, poly, width, height, look, part="body", lift=0.0, mirror=True):
    """Frame that follows a closed outline on the surface."""
    q = densify(np.asarray(poly, dtype=float), 0.035, closed=True)
    keep = q[:, 0] > -0.012
    q = q[keep] if chart in ("belt", "spine") else q
    if chart == "belt" and (~keep).any() or chart == "spine" and (~keep).any():
        # Open at the centre line: start right after the removed stretch.
        cut = int(np.argmax(np.linalg.norm(np.roll(q, -1, axis=0) - q, axis=1)))
        q = np.roll(q, -(cut + 1), axis=0)
        q[0, 0] = q[-1, 0] = 0.0
        closed = False
    else:
        closed = True
    p = car.ch.point(chart, q)
    ok = ~np.isnan(p[:, 0])
    p = p[ok]
    n = normals(car.b.f, p)
    g = sweep(
        p + n * lift, rect(width, height, min(width, height) * 0.3), look, n, closed, not closed, 50
    )
    return car.add(g, part, mirror)


def recess(car, look, depth, shrink, floor_look, wall_look, detail=70, part="body", push=None):
    """Bucket behind a region: moved-in floor plus the wall around it."""
    raw = car.patch(look)
    if raw is None:
        return None
    v, t = panels.decimate(*raw, detail)
    n = normals(car.b.f, v)
    way = n.mean(axis=0) if push is None else np.asarray(push, dtype=float)
    way = way / np.linalg.norm(way)
    center = v.mean(axis=0)
    inner = v - way * depth + (center - v) * shrink
    inner[v[:, 0] < 1e-4, 0] = 0.0
    from .geo import shaded

    floor = shaded(inner, t, floor_look, 50)
    edges = panels.border(t)
    edges = edges[~((v[edges[:, 0], 0] < 1e-4) & (v[edges[:, 1], 0] < 1e-4))]
    count = len(v)
    both = np.concatenate([v, inner])
    quads = [(a, a + count, b + count, b) for a, b in edges]
    wall = shaded(both, [q[::-1] for q in quads], wall_look, 50)
    # The wall must face the inside of the bucket.
    if len(wall.t):
        mid = wall.v[wall.t].mean(axis=1)
        if ((center - way * depth * 0.5 - mid) * wall.n[wall.t[:, 0]]).sum() < 0:
            wall = wall.flipped()
    car.add(floor, part)
    car.add(wall, part)
    return way


def lens(car, look, name="lens", part="body", detail=110, lift=-0.001):
    raw = car.patch(look)
    if raw is None:
        return None
    v, t = panels.decimate(*raw, detail)
    return car.add(panels.offset(car.b.f, v, t, lift, name), part)


def projector(car, chart, q, radius, depth=0.03, look="lamp_low", ring="chrome", part="body",
              heading=(0.0, 1.0, 0.0)):
    """Round lamp module sitting behind the lens."""
    p, _ = car.frame(chart, q)
    way = np.asarray(heading, dtype=float)
    way = way / np.linalg.norm(way)
    from .geo import frame_from

    r = radius
    shell = lathe(
        [(r * 0.86, -0.03), (r * 1.08, -0.004), (r * 1.1, 0.004), (r * 0.98, 0.006), (r * 0.9, -0.004)],
        16, ring, 50, cap=False,
    )
    dome = lathe([(r * 0.9, -0.004), (r * 0.7, r * 0.2), (r * 0.36, r * 0.34), (0, r * 0.38)], 16, look,
                 80, cap=False)
    g = merge([shell, dome]).basis(frame_from(way), p - way * depth)
    return car.add(g, part)


# --- lamps ------------------------------------------------------------------------


def headlamp(car, poly, modules, day=None, turn=None, bowl="lamp_dark", depth=0.07, shrink=0.10,
             part="body", chart="belt", day_width=0.012, lens_look="lens", ring="chrome", radius=0.018):
    """poly: outline. modules: [(u, z, radius)]. day/turn: polylines."""
    region = car.region("head", chart, poly, "head", part, radius)

    def build():
        recess(car, "head", depth, shrink, bowl, "lamp_dark", 80, part, push=(0.25, 1.0, 0.1))
        lens(car, "head", lens_look, part)
        for u, z, r in modules:
            projector(car, chart, (u, z), r, 0.036, "lamp_low", ring, part)
        for line in day or []:
            car.strip(chart, line, day_width, 0.012, "lamp_day", part, -0.02)
        for line in turn or []:
            car.strip(chart, line, 0.014, 0.01, "lamp_turn", part, -0.02)

    car.later.append(build)
    return region


def taillamp(car, poly, strips, part="body", bowl="lamp_dark", depth=0.05, lens_look="lens_red",
             radius=0.018, name="tail"):
    """strips: [(look, polyline in u-from-rear, width)] behind a red lens."""
    region = car.region(name, "belt", car.rear(poly), "tail", part, radius)

    def build():
        recess(car, "tail", depth, 0.06, bowl, "lamp_dark", 70, part, push=(0.25, -1.0, 0.05))
        lens(car, "tail", lens_look, part)
        for look, line, width in strips:
            car.strip("belt", car.rear(line), width, 0.012, look, part, -0.016)

    car.later.append(build)
    return region


def lamp_blocks(car, blocks, part="body", front=False, radius=0.012, chart="belt"):
    """Flush segmented lamps (older cars): [(look, outline)]."""
    for look, poly in blocks:
        pts = poly if front or chart != "belt" else car.rear(poly)
        car.cut(chart, rounded(pts, radius, 0.03), part, look)


def round_lamp(car, chart, q, radius, look="lamp_low", part="body", bezel="chrome", lift=0.0,
               heading=None, dome=0.35):
    """Classic round lamp with a chrome bezel, standing on the surface."""
    from .geo import frame_from

    p, axes = car.frame(chart, q, lift)
    way = axes[:, 2] if heading is None else np.asarray(heading, dtype=float)
    way = way / np.linalg.norm(way)
    r = radius
    ring = lathe(
        [(r * 1.16, -0.05), (r * 1.18, 0.004), (r * 1.1, 0.016), (r * 1.0, 0.012), (r * 0.98, -0.006)],
        24, bezel, 60, cap=False,
    )
    glass = lathe(
        [(r, -0.004), (r * 0.8, r * dome * 0.42), (r * 0.42, r * dome * 0.8), (0, r * dome * 0.92)],
        24, look, 80, cap=False,
    )
    return car.add(merge([ring, glass]).basis(frame_from(way), p), part)


# --- grilles ------------------------------------------------------------------------


def grille(car, name, poly, bars=0, mesh="mesh", part="bumper_f", depth=0.035, bar_look="gloss_black",
           bar=(0.012, 0.018), frame=None, frame_width=0.014, vertical=False, lift=-0.008, radius=0.02,
           chart="belt", rear=False, look="grille", bars_u=None):
    """Opening with a dark patterned back, optional bars and frame."""
    pts = car.rear(poly) if rear else poly
    region = car.region(name, chart, pts, look, part, radius)

    def build():
        raw = _inside_patch(car, look, chart, region)
        if raw is None:
            return
        v, t = panels.decimate(*raw, 90)
        g = panels.offset(car.b.f, v, t, -depth, mesh)
        g.uv = car.ch.to_chart(chart, g.v)
        car.add(g, part)
        lows, highs = region.min(axis=0), region.max(axis=0)
        axis = 0 if vertical else 1
        for i in range(bars):
            at = lows[axis] + (highs[axis] - lows[axis]) * (i + 1) / (bars + 1)
            for a, b in spans(region, axis, at):
                a = max(a, 0.0) if not vertical else a
                if b - a < 0.02:
                    continue
                line = [(at, a), (at, b)] if vertical else [(a, at), (b, at)]
                car.strip(chart, line, bar[0], bar[1], bar_look, part, lift)
        for at in bars_u or []:
            for a, b in spans(region, 0, at):
                car.strip(chart, [(at, a), (at, b)], bar[0], bar[1], bar_look, part, lift)
        if frame:
            outline_strip(car, chart, inset(region, frame_width * 0.3), frame_width, 0.016, frame, part, 0.001)

    car.later.append(build)
    return region


def _inside_patch(car, look, chart, region):
    """The part of a raw region that lies inside one outline."""
    from .curves import inside

    raw = car.patch(look)
    if raw is None:
        return None
    v, t = raw
    hit = inside(region, car.ch.to_chart(chart, v[t].mean(axis=1)))
    if not hit.any():
        return None
    used, index = np.unique(t[hit], return_inverse=True)
    return v[used], index.reshape(-1, 3)


# --- bolt-on pieces --------------------------------------------------------------------


def mirror(car, y, z, part="door_f", size=(0.1, 0.06, 0.062), arm=0.045, look="paint", foot="gloss_black",
           squared=0.45, chrome=False):
    """Door mirror: a shaped shell, the glass and a short arm."""
    from .panels import blob

    p = car.ch.point("side", [(y, z)])[0]
    hx, hy, hz = size
    c = p + np.array([arm + hx, -0.02, hz * 0.7])
    outer = round_box(c, (hx, hy, hz), min(size) * (1.0 - squared))
    # Teardrop: the shell tapers forward and towards the tip.
    egg = ellipsoid(c + np.array([-hx * 0.15, -hy * 0.5, 0]), (hx * 1.22, hy * 1.75, hz * 1.12))

    def f(x, yy, zz):
        lean = zz + (x - c[0]) * 0.10
        d = np.maximum(outer(x, yy, lean), egg(x, yy, lean))
        return np.maximum(d, (c[1] - hy * 0.82) - yy)

    pad = 0.02
    lo, hi = c - np.array(size) - pad, c + np.array(size) + pad
    shell = blob(f, lo, hi, 0.0105, 190, "chrome" if chrome else look)
    glass = prism(rounded(
        [(-hx * 0.84, -hz * 0.74), (hx * 0.78, -hz * 0.7), (hx * 0.8, hz * 0.62), (-hx * 0.84, hz * 0.76)],
        hz * 0.35, 0.05), 0.004, "mirror")
    glass.basis(np.array([[-1, 0, 0], [0, 0, -1], [0, 1, 0]]).T, c + np.array([0, -hy * 0.83, 0]))
    stem = sweep(
        [p + (-0.02, 0.0, -0.004), p + (arm * 0.7, -0.004, 0.004), c + (-hx * 0.45, -0.006, -hz * 0.5)],
        rect(0.055, 0.024, 0.007), foot, np.array([0, 0, 1.0]),
    )
    car.add(merge([shell, glass, stem]), part)
    car.marks.setdefault("mirror", tuple(c))


def handle(car, part, y, z, style="bar", look="paint", length=0.17):
    """Door handle with a shallow dark cup behind it."""
    if style == "flush":
        poly = rounded([(y + length / 2, z - 0.014), (y + length / 2, z + 0.014),
                        (y - length / 2, z + 0.014), (y - length / 2, z - 0.014)], 0.012, 0.04)
        outline_strip(car, "side", poly, 0.004, 0.003, "plastic", part, 0.0)
        return
    p, n = car.path("side", [(y + length / 2, z), (y - length / 2, z)], 0.0, 0.03)
    lift = np.full(len(p), 0.03)
    lift[0] = lift[-1] = 0.004
    lift[1] = lift[-2] = 0.024
    up = n
    bar = sweep(p + n * lift[:, None], rect(0.024, 0.014, 0.004), look, up, angle=60)
    cup = np.array([(0.045, 0.021), (0.03, 0.027), (-0.03, 0.027), (-0.045, 0.021),
                    (-0.045, -0.021), (-0.03, -0.027), (0.03, -0.027), (0.045, -0.021)])
    cup[:, 0] *= length / 0.13
    q = np.stack([y + cup[:, 0], z + cup[:, 1]], axis=1)
    ring = car.ch.point("side", q)
    middle = ring.mean(axis=0)
    from .geo import shaded

    nn = normals(car.b.f, ring)
    pts = np.concatenate([ring + nn * 0.0012, [middle + nn.mean(axis=0) * 0.0012]])
    disc = shaded(pts, [(i, (i + 1) % 8, 8) for i in range(8)], "plastic", 80)
    if disc.n[:, 0].mean() < 0:
        disc = disc.flipped()
    car.add(merge([bar, disc]), part)


def wipers(car, pivots, reach, part="body", park=0.06):
    """pivots: spine (x, w) on the cowl. The blades rest along the glass."""
    pieces = []
    for x, w, sweep_x in pivots:
        a = _spine_point(car, x, w, 0.012)
        b = _spine_point(car, x + sweep_x * 0.55, w + park * 0.9, 0.022)
        end0 = _spine_point(car, x + sweep_x * 0.1, w + park * 0.75, 0.012)
        end1 = _spine_point(car, x + sweep_x * 1.05, w + park * 1.05, 0.012)
        pieces.append(tube([a, (a + b) * 0.5 + (0, 0, 0.012), b], 0.0065, 6, "plastic"))
        pieces.append(sweep([end0, (end0 + end1) * 0.5, end1], rect(0.012, 0.016, 0.003), "rubber"))
        pieces.append(ball(a, 0.014, "plastic", 8, 4))
    del reach
    return car.add(merge(pieces), part, False)


def _spine_point(car, x, w, lift):
    p = car.ch.point("spine", [(abs(x), w)])[0]
    n = normals(car.b.f, p[None])[0]
    p = p + n * lift
    if x < 0:
        p = p * np.array([-1.0, 1.0, 1.0])
    return p


def exhaust(car, x, z, radius=0.035, style="round", part="bumper_r", y=None, look="chrome", length=0.16,
            mirror=True, count=1, spacing=0.09):
    """Tail pipe(s) leaving the rear bumper."""
    if y is None:
        y = -car.b.length * 0.5 + float(car.b.tail(np.array(z))) - 0.012
    pieces = []
    for i in range(count):
        cx = x + i * spacing
        if style == "round":
            pipe = lathe([(radius * 0.8, 0.02), (radius * 0.88, 0.0), (radius, 0.004), (radius, length)],
                         16, look, 50, cap=False)
            plug = lathe([(0, 0.035), (radius * 0.82, 0.03)], 16, "under", 50, cap=False)
            g = merge([pipe.flipped() if False else pipe, plug])
        else:
            outer = rounded([(-radius * 1.5, -radius * 0.8), (radius * 1.5, -radius * 0.8),
                             (radius * 1.3, radius * 0.8), (-radius * 1.3, radius * 0.8)], 0.016, 0.05)
            g = _pipe_shell(outer, 0.006, length, look)
        # local +z runs forward into the car
        g = g.basis(np.array([[1, 0, 0], [0, 0, 1], [0, 1, 0]], dtype=float), (cx, y, z))
        pieces.append(g)
    car.marks.setdefault("exhaust", []).append((x, y, z))
    return car.add(merge(pieces), part, mirror)


def _pipe_shell(outline, wall, length, look):
    from .geo import shaded

    inner = inset(outline, wall)
    n = len(outline)
    v = [(p[0], p[1], 0.0) for p in outline] + [(p[0], p[1], length) for p in outline]
    v += [(p[0], p[1], 0.0) for p in inner] + [(p[0], p[1], 0.05) for p in inner]
    f, g = [], []
    for i in range(n):
        j = (i + 1) % n
        f.append((i, j, n + j, n + i))
        f.append((j, i, 2 * n + i, 2 * n + j))
        f.append((2 * n + j, 2 * n + i, 3 * n + i, 3 * n + j))
    shell = shaded(v, f, look, 40)
    from .geo import triangulate

    poly = inner if panels_area(inner) > 0 else inner[::-1]
    for tri in triangulate(poly):
        g.append(tri[::-1])
    back = shaded([(p[0], p[1], 0.05) for p in poly], g, "under", 40)
    return merge([shell, back])


def panels_area(poly):
    from .curves import signed_area

    return signed_area(np.asarray(poly))


def badge(car, chart, q, maker, size=0.05, part="body", look="chrome", lift=0.002):
    """Maker emblem as a small raised shape."""
    p, axes = car.frame(chart, q, lift)
    if q[0] == 0 and chart != "side":
        axes[0, 1:] = 0.0
        axes[1:, 0] = 0.0
        axes /= np.linalg.norm(axes, axis=0)
        p[0] = 0.0
    g = emblem(maker, size, look).basis(axes, p)
    return car.add(g, part, False)


def emblem(maker, size, look="chrome"):
    """Flat emblem in the xy plane, facing +z. Original marks per maker."""
    s = size
    if maker == "marujo":  # a sail over a wave
        sail = [(-0.55, -0.35), (0.62, -0.35), (0.05, 0.9)]
        wave = [(-0.95, -0.62), (-0.4, -0.48), (0.1, -0.66), (0.6, -0.48), (0.98, -0.62),
                (0.98, -0.86), (0.6, -0.72), (0.1, -0.9), (-0.4, -0.72), (-0.95, -0.86)]
        shapes = [sail, wave]
    elif maker == "sargaco":  # leaf inside a hexagon outline
        turn = np.radians(np.arange(6) * 60 + 30)
        ring = [(0.95 * np.cos(t), 0.95 * np.sin(t)) for t in turn]
        inner = [(0.74 * np.cos(t), 0.74 * np.sin(t)) for t in turn]
        shapes = [[ring[i], ring[(i + 1) % 6], inner[(i + 1) % 6], inner[i]] for i in range(6)]
        shapes.append([(0.0, -0.58), (0.3, -0.12), (0.2, 0.3), (0.0, 0.58), (-0.2, 0.3), (-0.3, -0.12)])
    elif maker == "quilha":  # a keel blade between two fins
        shapes = [[(-0.12, 0.95), (0.12, 0.95), (0.2, -0.2), (0.0, -1.0), (-0.2, -0.2)],
                  [(0.32, 0.55), (0.95, 0.85), (0.42, -0.35)], [(-0.32, 0.55), (-0.42, -0.35), (-0.95, 0.85)]]
    elif maker == "solene":  # rising sun: half disc over three lines
        disc = [(0.75 * np.cos(t), 0.05 + 0.75 * np.sin(t)) for t in np.linspace(0, np.pi, 14)]
        shapes = [disc]
        for i, w in enumerate((0.95, 0.7, 0.45)):
            y = -0.18 - i * 0.28
            shapes.append([(-w, y), (w, y), (w, y - 0.13), (-w, y - 0.13)])
    elif maker == "bigorna":  # an anvil
        shapes = [[(-1.0, 0.55), (0.75, 0.55), (0.75, 0.2), (0.3, 0.05), (0.25, -0.3), (0.65, -0.6),
                   (-0.65, -0.6), (-0.25, -0.3), (-0.3, 0.1), (-0.8, 0.3)]]
    elif maker == "trovoada":  # double chevron
        shapes = [[(-0.9, 0.7), (0.1, 0.7), (-0.2, 0.15), (0.35, 0.15), (-0.5, -0.9), (-0.2, -0.1), (-0.7, -0.1)],
                  [(0.35, 0.7), (0.9, 0.7), (0.65, 0.25), (0.95, 0.25), (0.35, -0.55), (0.55, 0.0), (0.2, 0.0)]]
    elif maker == "cigarra":  # two wings
        wing = [(0.05, -0.7), (0.3, 0.2), (0.95, 0.8), (0.75, 0.05)]
        shapes = [wing, [(-x, y) for x, y in wing][::-1], [(-0.07, -0.9), (0.07, -0.9), (0.07, 0.4), (-0.07, 0.4)]]
    else:  # boto: a dolphin back
        shapes = [[(-0.95, -0.4), (-0.4, 0.35), (0.1, 0.55), (0.2, 0.95), (0.45, 0.45), (0.95, -0.2),
                   (0.4, 0.1), (-0.2, 0.05)]]
    return merge([prism(np.array(shape) * s, 0.006, look, 0.0012, 30) for shape in shapes])


def lettering(text, size, look="chrome", depth=0.003):
    """Raised letters built from Blender's bundled font."""
    import bpy

    curve = bpy.data.curves.new("t", "FONT")
    curve.body = text
    curve.size = size
    curve.align_x = "CENTER"
    curve.resolution_u = 2
    curve.extrude = depth * 0.5
    node = bpy.data.objects.new("t", curve)
    bpy.context.scene.collection.objects.link(node)
    view = bpy.context.evaluated_depsgraph_get()
    mesh = node.evaluated_get(view).to_mesh()
    mesh.calc_loop_triangles()
    v = np.array([p.co[:] for p in mesh.vertices]).reshape(-1, 3)
    t = [tuple(tri.vertices) for tri in mesh.loop_triangles]
    bpy.data.objects.remove(node)
    bpy.data.curves.remove(curve)
    from .geo import shaded

    if len(v) == 0:
        return Geo()
    # Front faces only: the back is never seen.
    v[:, 1] -= size * 0.35
    g = shaded(v, t, look, 30)
    keep = g.n[g.t[:, 0], 2] > -0.5
    g.t = g.t[keep]
    return panels.compact(g)


def write(car, chart, q, text, size, part="body", look="chrome", lift=0.001, mirror_text=False):
    """Lettering on the surface; q is the centre of the word."""
    p, axes = car.frame(chart, q, lift)
    g = lettering(text, size, look).basis(axes, p)
    if mirror_text:
        car.add(g, part, False)
        # Same word on the left side, readable from there.
        m = np.diag([-1.0, 1.0, 1.0])
        axes2 = m @ axes
        axes2[:, 0] *= -1
        car.add(lettering(text, size, look).basis(axes2, m @ p), part, False)
        return g
    return car.add(g, part, False)


def rails(car, s0, s1, x, look="satin", radius=0.014, lift=0.045):
    """Roof rails for SUVs and wagons."""
    w0, w1 = car.w(s0), car.w(s1)
    q = np.stack([np.full(9, x), np.linspace(w0, w1, 9)], axis=1)
    p = car.ch.point("spine", q)
    n = normals(car.b.f, p)
    rise = np.full(9, lift)
    rise[0] = rise[-1] = -0.004
    rise[1] = rise[-2] = lift * 0.8
    car.add(sweep(p + n * rise[:, None], circle(radius, 8, 1.25), look, n, angle=60))


def spoiler(car, s, width, z, chord=0.16, thick=0.018, posts=2, look="paint", part="boot", sweep_back=0.05,
            post_look="gloss_black", tilt=8.0, tips=0.0):
    """Wing on stands. s: station of its middle; posts: 2, 0 (one in the
    middle) or -1 (none, lies on the roof edge)."""
    y = car.y(s)
    n = 13
    x = np.linspace(-width * 0.5, width * 0.5, n)
    r = np.abs(x) / (width * 0.5)
    path = np.stack([x, y - sweep_back * (r**2) * 0.0 + sweep_back * (1 - r**2), z - 0.03 * r**2], axis=1)
    a = np.radians(tilt)
    foil = np.array([(-0.5, 0.0), (-0.42, 0.45), (-0.1, 0.62), (0.3, 0.35), (0.5, 0.0), (0.2, -0.35), (-0.3, -0.4)])
    foil = foil * np.array([chord, thick])
    turn = np.array([[np.cos(a), -np.sin(a)], [np.sin(a), np.cos(a)]])
    foil = foil @ turn.T
    pieces = [sweep(path, foil[:, ::1] * np.array([-1, 1]), look, np.array([0, 0, 1.0]), angle=50)]
    for side in {2: (-1, 1), 0: (0,)}.get(posts, ()):
        px = side * width * 0.32
        base = car.ch.point("spine", [(abs(px), car.ch.w_at(y))])[0]
        pieces.append(sweep([(px, y, base[2] - 0.02), (px, y + sweep_back * 0.6, z)],
                            rect(0.016, chord * 0.45, 0.005), post_look, np.array([0, 1.0, 0])))
    if tips > 0:
        for side in (-1, 1):
            pieces.append(box((0.012, chord * 1.25, tips), (side * width * 0.5, y, z), look, 0.004))
    car.add(merge(pieces), part, False)


def snap(car, p):
    """Puts loose points on the body surface."""
    return project(car.b.f, np.atleast_2d(np.asarray(p, dtype=float)), 6)


__all__ = [name for name in dir() if not name.startswith("_")]
_ = (rod, smooth_path)
