"""Triangle container plus primitives. Hard edges come from a smoothing angle."""

import numpy as np

from . import palette


class Geo:
    """v, n: (N, 3); uv: (N, 2); pal: (N,) palette index; w: (N,) free value
    (UV2.y); ao: (N,) 0..1; t: (M, 3) indices, counter-clockwise outside."""

    def __init__(self, v=None, n=None, uv=None, pal=0, t=None, w=0.0):
        self.v = np.zeros((0, 3)) if v is None else np.asarray(v, dtype=float)
        count = len(self.v)
        self.n = np.zeros((count, 3)) if n is None else np.asarray(n, dtype=float)
        self.uv = np.zeros((count, 2)) if uv is None else np.asarray(uv, dtype=float)
        self.pal = np.zeros(count, dtype=int)
        self.pal[:] = palette.INDEX[pal] if isinstance(pal, str) else pal
        self.w = np.zeros(count)
        self.w[:] = w
        self.ao = np.ones(count)
        self.t = np.zeros((0, 3), dtype=int) if t is None else np.asarray(t, dtype=int)

    def copy(self):
        g = Geo(self.v.copy(), self.n.copy(), self.uv.copy(), self.pal.copy(), self.t.copy())
        g.w, g.ao = self.w.copy(), self.ao.copy()
        return g

    def paint(self, name):
        self.pal[:] = palette.INDEX[name]
        return self

    def move(self, x=0.0, y=0.0, z=0.0):
        self.v = self.v + np.array([x, y, z])
        return self

    def scale(self, x, y=None, z=None):
        s = np.array([x, x if y is None else y, x if z is None else z], dtype=float)
        self.v = self.v * s
        self.n = self.n / s
        self.n /= np.maximum(np.linalg.norm(self.n, axis=1, keepdims=True), 1e-9)
        if np.prod(s) < 0:
            self.t = self.t[:, ::-1]
        return self

    def rotate(self, axis, degrees, pivot=(0, 0, 0)):
        m = rotation(axis, degrees)
        p = np.asarray(pivot, dtype=float)
        self.v = (self.v - p) @ m.T + p
        self.n = self.n @ m.T
        return self

    def basis(self, m, origin=(0, 0, 0)):
        """Applies a 3x3 matrix whose columns are the new axes, then moves."""
        m = np.asarray(m, dtype=float)
        self.v = self.v @ m.T + np.asarray(origin, dtype=float)
        self.n = self.n @ m.T
        if np.linalg.det(m) < 0:
            self.t = self.t[:, ::-1]
        return self

    def mirrored(self):
        g = self.copy()
        g.v[:, 0] *= -1
        g.n[:, 0] *= -1
        g.t = g.t[:, ::-1]
        return g

    def flipped(self):
        g = self.copy()
        g.n *= -1
        g.t = g.t[:, ::-1]
        return g

    @property
    def tris(self):
        return len(self.t)


def merge(parts):
    parts = [p for p in parts if p is not None and len(p.t)]
    out = Geo()
    if not parts:
        return out
    offset, tris = 0, []
    for p in parts:
        tris.append(p.t + offset)
        offset += len(p.v)
    for name in ("v", "n", "uv", "pal", "w", "ao"):
        setattr(out, name, np.concatenate([getattr(p, name) for p in parts]))
    out.t = np.concatenate(tris)
    return out


def both(geo):
    """A piece and its mirror image."""
    return merge([geo, geo.mirrored()])


def rotation(axis, degrees):
    a = np.radians(degrees)
    c, s = np.cos(a), np.sin(a)
    if axis == "x":
        return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
    if axis == "y":
        return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def shaded(v, faces, pal="plastic", angle=38.0, uv=None):
    """Builds a Geo from vertices and polygons; edges sharper than `angle`
    degrees stay hard."""
    v = np.asarray(v, dtype=float)
    tris = []
    for face in faces:
        for k in range(1, len(face) - 1):
            tris.append((face[0], face[k], face[k + 1]))
    tris = np.array(tris, dtype=int).reshape(-1, 3)
    a, b, c = v[tris[:, 0]], v[tris[:, 1]], v[tris[:, 2]]
    raw = np.cross(b - a, c - a)
    area = np.linalg.norm(raw, axis=1)
    keep = area > 1e-10
    tris, raw, area = tris[keep], raw[keep], area[keep]
    unit = raw / area[:, None]
    around = [[] for _ in range(len(v))]
    for i, tri in enumerate(tris):
        for corner in tri:
            around[corner].append(i)
    limit = np.cos(np.radians(angle))
    lookup, out_v, out_n, out_uv, out_t = {}, [], [], [], []
    for i, tri in enumerate(tris):
        row = []
        for corner in tri:
            near = around[corner]
            dots = unit[near] @ unit[i]
            normal = (raw[near] * (dots > limit)[:, None]).sum(axis=0)
            normal /= max(np.linalg.norm(normal), 1e-12)
            key = (corner, round(normal[0], 2), round(normal[1], 2), round(normal[2], 2))
            if key not in lookup:
                lookup[key] = len(out_v)
                out_v.append(v[corner])
                out_n.append(normal)
                out_uv.append(uv[corner] if uv is not None else (0.0, 0.0))
            row.append(lookup[key])
        out_t.append(row)
    return Geo(out_v, out_n, out_uv, pal, out_t)


# --- primitives ------------------------------------------------------------------


def box(size, center=(0, 0, 0), pal="plastic", bevel=0.0, angle=38.0):
    """Axis-aligned box; bevel > 0 chamfers every edge with smooth shading."""
    hx, hy, hz = (s * 0.5 for s in size)
    if bevel <= 0.0:
        v = [(x, y, z) for x in (-hx, hx) for y in (-hy, hy) for z in (-hz, hz)]
        f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
        return shaded(v, f, pal, 1.0).move(*center)
    b = min(bevel, hx * 0.98, hy * 0.98, hz * 0.98)
    v, index = [], {}
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                for axis in range(3):
                    p = [sx * (hx - b), sy * (hy - b), sz * (hz - b)]
                    p[axis] = (sx * hx, sy * hy, sz * hz)[axis]
                    index[(sx, sy, sz, axis)] = len(v)
                    v.append(p)
    f = []
    for axis in range(3):
        u, w = (axis + 1) % 3, (axis + 2) % 3
        for s in (-1, 1):
            ring = []
            for a, c in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                key = [0, 0, 0]
                key[axis], key[u], key[w] = s, a, c
                ring.append(index[(key[0], key[1], key[2], axis)])
            f.append(tuple(ring if s > 0 else ring[::-1]))
        for a in (-1, 1):
            for c in (-1, 1):
                k1, k2 = [0, 0, 0], [0, 0, 0]
                k1[axis], k1[u], k1[w] = -1, a, c
                k2[axis], k2[u], k2[w] = 1, a, c
                quad = [
                    index[(*k1, u)],
                    index[(*k2, u)],
                    index[(*k2, w)],
                    index[(*k1, w)],
                ]
                f.append(tuple(quad if a * c > 0 else quad[::-1]))
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                tri = [index[(sx, sy, sz, axis)] for axis in range(3)]
                f.append(tuple(tri if sx * sy * sz > 0 else tri[::-1]))
    return shaded(v, f, pal, max(angle, 50.0)).move(*center)


def lathe(profile, seg=24, pal="satin", angle=35.0, cap=True):
    """Revolves (radius, height) points around +Z. Order: bottom to top gives
    outward faces."""
    v, f = [], []
    rings = []
    for r, z in profile:
        if r < 1e-6:
            rings.append([len(v)])
            v.append((0, 0, z))
        else:
            ring = []
            for i in range(seg):
                a = 2 * np.pi * i / seg
                ring.append(len(v))
                v.append((r * np.cos(a), r * np.sin(a), z))
            rings.append(ring)
    for lo, hi in zip(rings, rings[1:]):
        for i in range(seg):
            j = (i + 1) % seg
            if len(lo) == 1 and len(hi) == 1:
                continue
            if len(lo) == 1:
                f.append((lo[0], hi[j], hi[i]))
            elif len(hi) == 1:
                f.append((lo[i], lo[j], hi[0]))
            else:
                f.append((lo[i], lo[j], hi[j], hi[i]))
    if cap:
        if len(rings[0]) > 1:
            f.append(tuple(rings[0][::-1]))
        if len(rings[-1]) > 1:
            f.append(tuple(rings[-1]))
    return shaded(v, f, pal, angle)


def frame_from(direction):
    d = np.asarray(direction, dtype=float)
    d = d / max(np.linalg.norm(d), 1e-9)
    ref = np.array([0.0, 0.0, 1.0]) if abs(d[2]) < 0.9 else np.array([1.0, 0.0, 0.0])
    side = np.cross(ref, d)
    side /= np.linalg.norm(side)
    return np.stack([side, np.cross(d, side), d], axis=1)


def rod(a, b, r0, r1=None, seg=10, pal="satin", bevel=0.0):
    """Cylinder or cone between two points."""
    a, b = np.asarray(a, dtype=float), np.asarray(b, dtype=float)
    length = np.linalg.norm(b - a)
    r1 = r0 if r1 is None else r1
    if bevel > 0.0:
        profile = [(r0 - bevel, 0), (r0, bevel), (r1, length - bevel), (r1 - bevel, length)]
    else:
        profile = [(r0, 0), (r1, length)]
    return lathe(profile, seg, pal).basis(frame_from(b - a), a)


def ball(center, radius, pal="satin", seg=14, rings=8, squash=(1, 1, 1)):
    profile = [
        (radius * np.sin(np.pi * i / rings), -radius * np.cos(np.pi * i / rings))
        for i in range(rings + 1)
    ]
    return lathe(profile, seg, pal, 80.0, cap=False).scale(*squash).move(*center)


def torus(radius, tube, seg=32, sides=10, pal="rubber", squash=1.0):
    v, f = [], []
    for i in range(seg):
        a = 2 * np.pi * i / seg
        for k in range(sides):
            b = 2 * np.pi * k / sides
            r = radius + tube * np.cos(b)
            v.append((r * np.cos(a), r * np.sin(a), tube * squash * np.sin(b)))
    for i in range(seg):
        for k in range(sides):
            j, m = (i + 1) % seg, (k + 1) % sides
            f.append((i * sides + k, j * sides + k, j * sides + m, i * sides + m))
    return shaded(v, f, pal, 70.0)


def sweep(path, profile, pal="plastic", ups=None, closed=False, caps=True, angle=40.0, sizes=None):
    """Sweeps a closed 2D profile (side, up) along 3D points. ups: up vector
    per point (or one), default world Z. sizes: scale per point."""
    path = np.asarray(path, dtype=float)
    profile = np.asarray(profile, dtype=float)
    n, m = len(path), len(profile)
    if closed:
        tangent = np.roll(path, -1, axis=0) - np.roll(path, 1, axis=0)
    else:
        tangent = np.gradient(path, axis=0)
    tangent /= np.maximum(np.linalg.norm(tangent, axis=1, keepdims=True), 1e-9)
    up = np.array([0.0, 0.0, 1.0]) if ups is None else np.asarray(ups, dtype=float)
    up = np.broadcast_to(up, path.shape).copy()
    side = np.cross(tangent, up)
    weak = np.linalg.norm(side, axis=1) < 1e-4
    side[weak] = np.cross(tangent[weak], np.array([1.0, 0.0, 0.0]))
    side /= np.maximum(np.linalg.norm(side, axis=1, keepdims=True), 1e-9)
    up = np.cross(side, tangent)
    sizes = np.ones(n) if sizes is None else np.asarray(sizes, dtype=float)
    v = (
        path[:, None, :]
        + side[:, None, :] * (profile[None, :, 0:1] * sizes[:, None, None])
        + up[:, None, :] * (profile[None, :, 1:2] * sizes[:, None, None])
    ).reshape(-1, 3)
    f = []
    rows = n if closed else n - 1
    area = 0.5 * np.sum(
        profile[:, 0] * np.roll(profile[:, 1], -1) - np.roll(profile[:, 0], -1) * profile[:, 1]
    )
    for i in range(rows):
        j = (i + 1) % n
        for k in range(m):
            q = (k + 1) % m
            quad = (i * m + k, j * m + k, j * m + q, i * m + q)
            f.append(quad if area < 0 else quad[::-1])
    if caps and not closed:
        first = tuple(range(m))
        last = tuple(range((n - 1) * m, n * m))
        f.append(first if area < 0 else first[::-1])
        f.append(last[::-1] if area < 0 else last)
    return shaded(v, f, pal, angle)


def circle(radius, count=8, squash=1.0):
    t = np.linspace(0, 2 * np.pi, count, endpoint=False)
    return np.stack([radius * np.cos(t), radius * squash * np.sin(t)], axis=1)


def rect(width, height, bevel=0.0):
    w, h, b = width * 0.5, height * 0.5, bevel
    if b <= 0:
        return np.array([(-w, -h), (w, -h), (w, h), (-w, h)])
    return np.array(
        [
            (-w + b, -h),
            (w - b, -h),
            (w, -h + b),
            (w, h - b),
            (w - b, h),
            (-w + b, h),
            (-w, h - b),
            (-w, -h + b),
        ]
    )


def tube(path, radius, seg=8, pal="satin", closed=False, caps=True):
    path = np.asarray(path, dtype=float)
    # A path-independent up vector avoids twisting on vertical runs.
    spread = path.max(axis=0) - path.min(axis=0)
    up = np.zeros(3)
    up[int(np.argmin(spread))] = 1.0
    return sweep(path, circle(radius, seg), pal, up, closed, caps, 60.0)


def smooth_path(points, count=24):
    """Catmull-Rom through 3D points."""
    p = np.asarray(points, dtype=float)
    p = np.concatenate([[2 * p[0] - p[1]], p, [2 * p[-1] - p[-2]]])
    out = []
    spans = len(p) - 3
    each = max(count // spans, 1)
    for i in range(spans):
        a, b, c, d = p[i : i + 4]
        for k in range(each):
            t = k / each
            out.append(
                0.5
                * (
                    2 * b
                    + (c - a) * t
                    + (2 * a - 5 * b + 4 * c - d) * t * t
                    + (3 * b - a - 3 * c + d) * t**3
                )
            )
    out.append(p[-2])
    return np.array(out)


def prism(outline, thickness, pal="plastic", bevel=0.0, angle=38.0):
    """Extrudes a 2D outline (x, y) from z=0 to z=thickness."""
    from .curves import inset, signed_area

    poly = np.asarray(outline, dtype=float)
    if signed_area(poly) < 0:
        poly = poly[::-1]
    n = len(poly)
    if bevel > 0.0:
        inner = inset(poly, bevel)
        rings = [(poly, 0.0), (poly, thickness - bevel), (inner, thickness)]
    else:
        rings = [(poly, 0.0), (poly, thickness)]
    v, f = [], []
    for ring, z in rings:
        v += [(p[0], p[1], z) for p in ring]
    for r in range(len(rings) - 1):
        for i in range(n):
            j = (i + 1) % n
            f.append((r * n + i, r * n + j, (r + 1) * n + j, (r + 1) * n + i))
    top = (len(rings) - 1) * n
    for tri in triangulate(rings[-1][0]):
        f.append(tuple(top + k for k in tri))
    for tri in triangulate(poly):
        f.append(tuple(k for k in reversed(tri)))
    return shaded(v, f, pal, angle)


def triangulate(poly):
    """Ear clipping for a simple counter-clockwise polygon."""
    pts = [tuple(p) for p in poly]
    index = list(range(len(pts)))
    tris = []

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    guard = 0
    while len(index) > 3 and guard < 20000:
        guard += 1
        best = None
        n = len(index)
        for i in range(n):
            a, b, c = index[i - 1], index[i], index[(i + 1) % n]
            area = cross(pts[a], pts[b], pts[c])
            if area <= 1e-12:
                if abs(area) <= 1e-12:
                    best = (i, None)
                    break
                continue
            blocked = False
            for k in index:
                if k in (a, b, c):
                    continue
                p = pts[k]
                if (
                    cross(pts[a], pts[b], p) >= -1e-12
                    and cross(pts[b], pts[c], p) >= -1e-12
                    and cross(pts[c], pts[a], p) >= -1e-12
                ):
                    blocked = True
                    break
            if not blocked:
                gap = (pts[a][0] - pts[c][0]) ** 2 + (pts[a][1] - pts[c][1]) ** 2
                if best is None or gap < best[2]:
                    best = (i, (a, b, c), gap)
        if best is None:
            break
        if best[1] is not None:
            tris.append(best[1])
        index.pop(best[0])
    if len(index) == 3:
        tris.append(tuple(index))
    return tris


def patch(function, nu, nv, pal="plastic", double=False, angle=60.0):
    """Grid surface from function(u, v) -> 3D with u, v in 0..1 arrays."""
    u, w = np.meshgrid(np.linspace(0, 1, nu), np.linspace(0, 1, nv), indexing="ij")
    v = np.asarray(function(u.ravel(), w.ravel()), dtype=float)
    f = []
    for i in range(nu - 1):
        for k in range(nv - 1):
            a = i * nv + k
            f.append((a, a + nv, a + nv + 1, a + 1))
    uv = np.stack([u.ravel(), w.ravel()], axis=1)
    g = shaded(v, f, pal, angle, uv)
    return merge([g, g.flipped()]) if double else g
