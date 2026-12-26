"""Implicit surfaces: meshing, exact normals and 2D charts wrapped on them.

A skin is any function f(x, y, z) -> value, negative inside. Bodies are
symmetric, so only the x >= 0 half is meshed, cut and later mirrored.
"""

import numpy as np

from .curves import smoothstep


def surface_net(f, lo, hi, step):
    """Quad mesh of f = 0 inside a box. Returns vertices and quads."""
    lo, hi = np.asarray(lo, dtype=float), np.asarray(hi, dtype=float)
    counts = np.ceil((hi - lo) / step).astype(int) + 1
    axes = [lo[i] + step * np.arange(counts[i]) for i in range(3)]
    x, y, z = np.meshgrid(*axes, indexing="ij")
    value = f(x, y, z).astype(np.float32)
    del x, y, z
    inside = value < 0
    total = sum(
        inside[a : counts[0] - 1 + a, b : counts[1] - 1 + b, c : counts[2] - 1 + c].astype(np.int8)
        for a in (0, 1)
        for b in (0, 1)
        for c in (0, 1)
    )
    mask = (total > 0) & (total < 8)
    ids = -np.ones(mask.shape, dtype=np.int64)
    cells = np.argwhere(mask)
    ids[mask] = np.arange(len(cells))
    position = np.zeros((len(cells), 3))
    weight = np.zeros(len(cells))
    corners = [(a, b, c) for a in (0, 1) for b in (0, 1) for c in (0, 1)]
    for a in corners:
        for axis in range(3):
            if a[axis] == 1:
                continue
            b = list(a)
            b[axis] = 1
            va = value[cells[:, 0] + a[0], cells[:, 1] + a[1], cells[:, 2] + a[2]]
            vb = value[cells[:, 0] + b[0], cells[:, 1] + b[1], cells[:, 2] + b[2]]
            hit = (va < 0) != (vb < 0)
            t = np.where(hit, va / np.where(hit, va - vb, 1.0), 0.0)
            point = np.array(a, dtype=float)[None, :].repeat(len(cells), axis=0)
            point[:, axis] = t
            position[hit] += point[hit]
            weight[hit] += 1.0
    position = lo + (cells + position / weight[:, None]) * step
    quads = []
    for axis in range(3):
        u, w = (axis + 1) % 3, (axis + 2) % 3
        a = np.take(inside, range(0, counts[axis] - 1), axis=axis)
        b = np.take(inside, range(1, counts[axis]), axis=axis)
        edges = np.argwhere(a != b)
        ok = np.ones(len(edges), dtype=bool)
        for other in (u, w):
            ok &= (edges[:, other] > 0) & (edges[:, other] < counts[other] - 1)
        edges = edges[ok]
        ring = []
        for du, dw in ((-1, -1), (0, -1), (0, 0), (-1, 0)):
            cell = edges.copy()
            cell[:, u] += du
            cell[:, w] += dw
            ring.append(ids[cell[:, 0], cell[:, 1], cell[:, 2]])
        quad = np.stack(ring, axis=1)
        outward = inside[edges[:, 0], edges[:, 1], edges[:, 2]]
        quad[~outward] = quad[~outward][:, ::-1]
        quads.append(quad)
    quads = np.concatenate(quads)
    return position, quads[(quads >= 0).all(axis=1)]


def gradient(f, p, h=0.0035):
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    return np.stack(
        [
            f(x + h, y, z) - f(x - h, y, z),
            f(x, y + h, z) - f(x, y - h, z),
            f(x, y, z + h) - f(x, y, z - h),
        ],
        axis=1,
    ) / (2 * h)


def normals(f, p, h=0.0035):
    g = gradient(f, p, h)
    return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)


def project(f, p, rounds=3):
    """Newton steps onto f = 0, limited so points never jump far."""
    p = p.copy()
    for _ in range(rounds):
        g = gradient(f, p)
        d = f(p[:, 0], p[:, 1], p[:, 2])
        move = g * (d / np.maximum((g * g).sum(axis=1), 1e-6))[:, None]
        size = np.linalg.norm(move, axis=1, keepdims=True)
        p -= move * np.minimum(1.0, 0.02 / np.maximum(size, 1e-9))
    return p


def cast(f, origin, direction, near, far, samples=90):
    """First surface point seen when walking from `near` to `far`."""
    origin = np.atleast_2d(np.asarray(origin, dtype=float))
    direction = np.broadcast_to(np.asarray(direction, dtype=float), origin.shape)
    t = np.linspace(near, far, samples)
    p = origin[:, None, :] + direction[:, None, :] * t[None, :, None]
    d = f(p[..., 0], p[..., 1], p[..., 2])
    hit = (d[:, :-1] > 0) & (d[:, 1:] <= 0)
    first = np.argmax(hit, axis=1)
    found = hit.any(axis=1)
    a, b = t[first].copy(), t[first + 1].copy()
    for _ in range(18):
        m = (a + b) * 0.5
        q = origin + direction * m[:, None]
        out = f(q[:, 0], q[:, 1], q[:, 2]) > 0
        a, b = np.where(out, m, a), np.where(out, b, m)
    result = origin + direction * b[:, None]
    result[~found] = np.nan
    return result


class Charts:
    """2D coordinate systems on a half body.

    side:  (y, z), seen from the right.
    belt:  (u, z), u = metres around the plan outline from the front centre.
    spine: (x, w), w = metres along the centre line from the front bottom,
           over bonnet and roof, down to the rear bottom.
    """

    def __init__(self, f, length, width, height, belt_z, floor_z):
        self.f = f
        self.belt_z = belt_z
        half = length * 0.5
        turn = width * 0.5
        y0 = half - turn
        angles = np.linspace(0.0, np.pi * 0.5, 140)
        front = [(np.sin(a), np.cos(a), y0) for a in angles]
        middle = [(1.0, 0.0, y) for y in np.linspace(y0, -y0, 260)[1:-1]]
        rear = [(np.sin(a), -np.cos(a), -y0) for a in angles[::-1]]
        rays = np.array(front + middle + rear)
        origin = np.stack([np.zeros(len(rays)), rays[:, 2], np.full(len(rays), belt_z)], axis=1)
        heading = np.stack([rays[:, 0], rays[:, 1], np.zeros(len(rays))], axis=1)
        reach = width * 0.5 + 0.6
        self.plan = cast(f, origin, heading, reach, 0.05, 160)[:, :2]
        self.plan = self.plan[~np.isnan(self.plan[:, 0])]
        self.plan_arc = _arc(self.plan)
        self.plan_tree = _tree(self.plan)
        z0 = floor_z + 0.12
        up = [(0.0, np.cos(a), np.sin(a)) for a in np.linspace(0.0, np.pi, 420)]
        # Rays from a low core line that spans the car length.
        core = np.array([(0.0, np.cos(a) * (half - 0.7), z0) for a in np.linspace(0, np.pi, 420)])
        top = cast(f, core, np.array(up), length, 0.02, 700)
        good = ~np.isnan(top[:, 1])
        self.line = top[good][:, 1:]
        self.line_arc = _arc(self.line)
        self.line_tree = _tree(self.line)

    # --- 3D -> 2D -------------------------------------------------------------

    def to_chart(self, chart, p):
        if chart == "any":
            return np.zeros((len(p), 2))
        if chart == "side":
            return p[:, 1:3].copy()
        if chart == "belt":
            u, _ = _nearest(self.plan, self.plan_arc, p[:, :2], self.plan_tree)
            return np.stack([u, p[:, 2]], axis=1)
        w, _ = _nearest(self.line, self.line_arc, p[:, 1:3], self.line_tree)
        return np.stack([p[:, 0], w], axis=1)

    def valid(self, chart, p, n):
        """Faces a chart may cut (avoids cutting the far side of the car)."""
        if chart == "any":
            return np.ones(len(p), dtype=bool)
        if chart == "side":
            return n[:, 0] > 0.25
        if chart == "belt":
            # Lamps may wrap a little onto the wings, but not onto the bonnet.
            u, gap = _nearest(self.plan, self.plan_arc, p[:, :2], self.plan_tree)
            out = self._plan_normal(u)
            facing = n[:, 0] * out[:, 0] + n[:, 1] * out[:, 1]
            return (facing > 0.12) | ((facing > 0.02) & (gap < 0.24))
        w = self.to_chart("spine", p)[:, 1]
        out = self._line_normal(w)
        return (n[:, 1] * out[:, 0] + n[:, 2] * out[:, 1]) > 0.25

    # --- 2D -> 3D -------------------------------------------------------------

    def point(self, chart, q):
        """Surface points for chart coordinates."""
        q = np.atleast_2d(np.asarray(q, dtype=float))
        if chart == "side":
            origin = np.stack([np.zeros(len(q)), q[:, 0], q[:, 1]], axis=1)
            return cast(self.f, origin, (1.0, 0.0, 0.0), 2.2, 0.0, 160)
        if chart == "belt":
            out = self._plan_normal(q[:, 0])
            base = _at(self.plan, self.plan_arc, q[:, 0])
            origin = np.stack([base[:, 0], base[:, 1], q[:, 1]], axis=1)
            direction = np.stack([out[:, 0], out[:, 1], np.zeros(len(q))], axis=1)
            return cast(self.f, origin, direction, 0.35, -0.75, 160)
        out = self._line_normal(q[:, 1])
        base = _at(self.line, self.line_arc, q[:, 1])
        origin = np.stack([q[:, 0], base[:, 0], base[:, 1]], axis=1)
        direction = np.stack([np.zeros(len(q)), out[:, 0], out[:, 1]], axis=1)
        return cast(self.f, origin, direction, 0.3, -0.5, 160)

    def normal(self, p):
        return normals(self.f, np.atleast_2d(p))

    # --- lookups ----------------------------------------------------------------

    def u_at(self, y=None, x=None, front=True):
        """Belt coordinate of the outline point with a given y (or x)."""
        if y is not None:
            i = int(np.argmin(np.abs(self.plan[:, 1] - y) - self.plan[:, 0] * 1e-3))
            return float(self.plan_arc[i])
        half = len(self.plan) // 2
        part = self.plan[:half, 0] if front else self.plan[half:, 0]
        i = int(np.argmin(np.abs(part - x)))
        return float(self.plan_arc[i if front else i + half])

    @property
    def u_max(self):
        return float(self.plan_arc[-1])

    @property
    def w_max(self):
        return float(self.line_arc[-1])

    def w_at(self, y, top=True):
        """Spine coordinate of the highest (or first/last low) point at y."""
        gap = np.abs(self.line[:, 0] - y)
        near = gap < 0.02
        if not near.any():
            near = gap <= gap.min() + 1e-6
        pick = np.where(near)[0]
        i = pick[np.argmax(self.line[pick, 1])] if top else pick[np.argmin(self.line[pick, 1])]
        return float(self.line_arc[i])

    def w_at_z(self, z, front=True):
        half = int(np.argmax(self.line[:, 1]))
        part = self.line[:half, 1] if front else self.line[half:, 1]
        i = int(np.argmin(np.abs(part - z)))
        return float(self.line_arc[i if front else i + half])

    def _plan_normal(self, u):
        d = _at(self.plan, self.plan_arc, u + 0.03) - _at(self.plan, self.plan_arc, u - 0.03)
        out = np.stack([-d[:, 1], d[:, 0]], axis=1)
        return out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-9)

    def _line_normal(self, w):
        d = _at(self.line, self.line_arc, w + 0.04) - _at(self.line, self.line_arc, w - 0.04)
        out = np.stack([d[:, 1], -d[:, 0]], axis=1)
        return out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-9)


def _arc(line):
    return np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])


def _at(line, arc, q):
    q = np.clip(q, 0.0, arc[-1])
    return np.stack([np.interp(q, arc, line[:, 0]), np.interp(q, arc, line[:, 1])], axis=1)


def _tree(line):
    from mathutils.kdtree import KDTree

    tree = KDTree(len(line))
    for i, p in enumerate(line):
        tree.insert((p[0], p[1], 0.0), i)
    tree.balance()
    return tree


def _nearest(line, arc, p, tree):
    """Arc position of the closest point on a dense polyline."""
    find = tree.find
    i = np.array([find((x, y, 0.0))[1] for x, y in p.tolist()], dtype=int)
    best = np.zeros(len(p))
    gap = np.full(len(p), np.inf)
    for shift in (-1, 0):
        k = np.clip(i + shift, 0, len(line) - 2)
        a, d = line[k], line[k + 1] - line[k]
        size = np.maximum((d * d).sum(axis=1), 1e-12)
        t = np.clip(((p - a) * d).sum(axis=1) / size, 0.0, 1.0)
        dist = np.linalg.norm(a + d * t[:, None] - p, axis=1)
        closer = dist < gap
        gap[closer] = dist[closer]
        best[closer] = (arc[k] + t * np.sqrt(size))[closer]
    return best, gap


# --- small implicit shapes (seats, mirrors, tanks) -----------------------------


def round_box(center, half, radius):
    cx, cy, cz = center
    hx, hy, hz = (h - radius for h in half)

    def f(x, y, z):
        qx, qy, qz = np.abs(x - cx) - hx, np.abs(y - cy) - hy, np.abs(z - cz) - hz
        outer = np.sqrt(np.maximum(qx, 0) ** 2 + np.maximum(qy, 0) ** 2 + np.maximum(qz, 0) ** 2)
        return outer + np.minimum(np.maximum(qx, np.maximum(qy, qz)), 0) - radius

    return f


def ellipsoid(center, radii):
    cx, cy, cz = center
    rx, ry, rz = radii

    def f(x, y, z):
        k0 = np.sqrt(((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 + ((z - cz) / rz) ** 2)
        k1 = np.sqrt(
            ((x - cx) / rx**2) ** 2 + ((y - cy) / ry**2) ** 2 + ((z - cz) / rz**2) ** 2
        )
        return k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)

    return f


def capsule(a, b, ra, rb=None):
    a, b = np.asarray(a, dtype=float), np.asarray(b, dtype=float)
    rb = ra if rb is None else rb
    d = b - a
    size = max(float(d @ d), 1e-9)

    def f(x, y, z):
        t = ((x - a[0]) * d[0] + (y - a[1]) * d[1] + (z - a[2]) * d[2]) / size
        t = np.clip(t, 0.0, 1.0)
        gx, gy, gz = x - a[0] - d[0] * t, y - a[1] - d[1] * t, z - a[2] - d[2] * t
        return np.sqrt(gx * gx + gy * gy + gz * gz) - (ra + (rb - ra) * t)

    return f


def fade(a, b, x):
    return smoothstep(a, b, x)
