"""Cuts a skin into panels along exact outlines, simplifies every panel and
folds its edges inward so shut lines have real depth."""

import bmesh
import bpy
import numpy as np

from . import palette
from .curves import inside
from .geo import Geo
from .skin import normals, project, surface_net


class Cut:
    """One outline in a chart. Later cuts win over earlier ones.

    part: moving part the area belongs to (None keeps the current one).
    look: palette name, or "hole" (removed), or "bed"/"grille"/... which the
    caller handles. None keeps the current one."""

    def __init__(self, chart, poly, part=None, look=None, where=None):
        self.chart = chart
        self.poly = np.asarray(poly, dtype=float)
        self.part = part
        self.look = look
        self.where = where


class Skin:
    """Half body mesh plus everything needed to cut and read it."""

    def __init__(self, f, charts, bounds, step):
        self.f = f
        self.charts = charts
        v, quads = surface_net(f, bounds[0], bounds[1], step)
        v = project(f, v)
        self.step = step
        self.bm = bmesh.new()
        verts = [self.bm.verts.new(p) for p in v]
        for q in quads:
            try:
                self.bm.faces.new([verts[i] for i in q])
            except ValueError:
                pass
        everything = self.bm.verts[:] + self.bm.edges[:] + self.bm.faces[:]
        bmesh.ops.bisect_plane(
            self.bm, geom=everything, dist=step * 0.12, plane_co=(0, 0, 0), plane_no=(-1, 0, 0),
            clear_outer=True, use_snap_center=True,
        )
        for vert in self.bm.verts:
            if vert.co.x < 1e-5:
                vert.co.x = 0.0
        self.cuts = []

    # --- cutting ----------------------------------------------------------------

    def cut(self, cuts):
        self.cuts += cuts
        for chart in ("side", "belt", "spine"):
            group = [c for c in cuts if c.chart == chart]
            if group:
                self._cut_chart(chart, group)

    def _cut_chart(self, chart, group):
        bm = self.bm
        bm.verts.ensure_lookup_table()
        layer = bm.verts.layers.float_vector.get("p") or bm.verts.layers.float_vector.new("p")
        bm.verts.index_update()
        p = np.array([v.co[:] for v in bm.verts])
        q = self.charts.to_chart(chart, p)
        ok = self.charts.valid(chart, p, normals(self.f, p))
        for vert, flat in zip(bm.verts, q):
            vert[layer] = vert.co
            vert.co = (flat[0], flat[1], 0.0)
        grid = {}
        for face in bm.faces:
            if all(ok[v.index] for v in face.verts):
                _store(grid, face)
        for item in group:
            poly = item.poly
            for i in range(len(poly)):
                a, b = poly[i], poly[(i + 1) % len(poly)]
                d = b - a
                size = float(np.hypot(*d))
                if size < 1e-6:
                    continue
                d = d / size
                ax, ay, dx, dy = float(a[0]), float(a[1]), float(d[0]), float(d[1])
                for face in _lookup(grid, a, b):
                    if _crosses(face, ax, ay, dx, dy, size):
                        made = _split(face, ax, ay, dx, dy)
                        if made is not None:
                            _store(grid, made)
        for vert in bm.verts:
            vert.co = vert[layer]

    # --- reading ----------------------------------------------------------------

    def label(self, p, n):
        """Part and look names for surface points."""
        part = np.array(["body"] * len(p), dtype=object)
        look = np.array(["paint"] * len(p), dtype=object)
        flat = {}
        for item in self.cuts:
            if item.chart not in flat:
                flat[item.chart] = (
                    self.charts.to_chart(item.chart, p),
                    self.charts.valid(item.chart, p, n),
                )
            q, ok = flat[item.chart]
            hit = inside(item.poly, q) & ok
            if item.where is not None:
                hit &= item.where(p, n)
            if item.part is not None:
                part[hit] = item.part
            if item.look is not None:
                look[hit] = item.look
        return part, look

    def patches(self):
        """{(part, look): (vertices, triangles)} of the cut skin."""
        bm = self.bm
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        bm.verts.index_update()
        v = np.array([x.co[:] for x in bm.verts])
        t = np.array([[x.index for x in f.verts] for f in bm.faces])
        center = v[t].mean(axis=1)
        n = normals(self.f, center)
        part, look = self.label(center, n)
        out = {}
        for key in sorted(set(zip(part.tolist(), look.tolist()))):
            mask = (part == key[0]) & (look == key[1])
            used, index = np.unique(t[mask], return_inverse=True)
            out[key] = (v[used], index.reshape(-1, 3))
        return out


CELL = 0.03


def _store(grid, face):
    xs = [v.co.x for v in face.verts]
    ys = [v.co.y for v in face.verts]
    for i in range(int(min(xs) // CELL), int(max(xs) // CELL) + 1):
        for k in range(int(min(ys) // CELL), int(max(ys) // CELL) + 1):
            grid.setdefault((i, k), set()).add(face)


def _lookup(grid, a, b):
    out = set()
    for i in range(int(min(a[0], b[0]) // CELL), int(max(a[0], b[0]) // CELL) + 1):
        for k in range(int(min(a[1], b[1]) // CELL), int(max(a[1], b[1]) // CELL) + 1):
            out |= grid.get((i, k), set())
    return out


def _split(face, ax, ay, dx, dy):
    """Splits one flattened face along a line; returns the new half."""

    def side(v):
        return dx * (v.co.y - ay) - dy * (v.co.x - ax)

    for edge in list(face.edges):
        a, b = edge.verts
        da, db = side(a), side(b)
        if da * db < 0.0 and abs(da) > 2e-4 and abs(db) > 2e-4:
            bmesh.utils.edge_split(edge, a, da / (da - db))
    on = [v for v in face.verts if abs(side(v)) <= 2.0e-4]
    if len(on) < 2:
        return None
    a, b = on[0], on[-1]
    if len(on) > 2:
        # Several vertices on the line: use the two farthest apart.
        a, b = max(
            ((p, q) for p in on for q in on if p is not q),
            key=lambda pair: (pair[0].co - pair[1].co).length_squared,
        )
    if any(b in e.verts for e in a.link_edges):
        return None
    try:
        return bmesh.utils.face_split(face, a, b)[0]
    except ValueError:
        return None


def _crosses(face, ax, ay, dx, dy, size):
    """Does the segment starting at (ax, ay) pass through a flattened face?"""
    if not face.is_valid:
        return False
    lo_side, hi_side, lo_along, hi_along = 1e9, -1e9, 1e9, -1e9
    for v in face.verts:
        x, y = v.co.x - ax, v.co.y - ay
        side = dx * y - dy * x
        along = dx * x + dy * y
        lo_side, hi_side = min(lo_side, side), max(hi_side, side)
        lo_along, hi_along = min(lo_along, along), max(hi_along, along)
    return lo_side < -1e-4 and hi_side > 1e-4 and hi_along > -1e-4 and lo_along < size + 1e-4


# --- simplification ---------------------------------------------------------------


def decimate(v, t, count):
    """Quadric collapse to about `count` triangles; borders keep their line."""
    if len(t) <= count or len(t) < 8:
        return v, t
    mesh = bpy.data.meshes.new("tmp")
    mesh.from_pydata(v.tolist(), [], t.tolist())
    node = bpy.data.objects.new("tmp", mesh)
    bpy.context.scene.collection.objects.link(node)
    modifier = node.modifiers.new("d", "DECIMATE")
    modifier.ratio = count / len(t)
    modifier.use_collapse_triangulate = True
    view = bpy.context.evaluated_depsgraph_get()
    result = node.evaluated_get(view).to_mesh()
    out_v = np.zeros(len(result.vertices) * 3)
    result.vertices.foreach_get("co", out_v)
    result.calc_loop_triangles()
    out_t = np.zeros(len(result.loop_triangles) * 3, dtype=np.int32)
    result.loop_triangles.foreach_get("vertices", out_t)
    bpy.data.objects.remove(node)
    bpy.data.meshes.remove(mesh)
    out_v, out_t = out_v.reshape(-1, 3), out_t.reshape(-1, 3)
    used, index = np.unique(out_t, return_inverse=True)
    return out_v[used], index.reshape(-1, 3)


def area_of(v, t):
    a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
    return float(0.5 * np.linalg.norm(np.cross(b - a, c - a), axis=1).sum())


def skin_geo(f, v, t, look, crease=30.0):
    """Shades a panel with the exact normals of the design surface. Corners
    next to a tight fold read the normal a little inside their own face."""
    nv = normals(f, v)
    a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
    raw = np.cross(b - a, c - a)
    nf = raw / np.maximum(np.linalg.norm(raw, axis=1, keepdims=True), 1e-12)
    limit = np.cos(np.radians(crease))
    out_v, out_n, out_t = [v], [nv], t.copy()
    middle = (a + b + c) / 3.0
    offset = len(v)
    for k in range(3):
        bad = np.where((nv[t[:, k]] * nf).sum(axis=1) < limit)[0]
        if len(bad) == 0:
            continue
        p = v[t[bad, k]]
        q = project(f, p * 0.7 + middle[bad] * 0.3, 2)
        n = normals(f, q)
        poor = (n * nf[bad]).sum(axis=1) < limit
        n[poor] = nf[bad][poor]
        out_v.append(p)
        out_n.append(n)
        out_t[bad, k] = offset + np.arange(len(bad))
        offset += len(bad)
    return Geo(np.concatenate(out_v), np.concatenate(out_n), None, look, out_t)


def border(t):
    """Directed boundary edges (keeps the winding of their triangle)."""
    edges = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
    key = np.sort(edges, axis=1)
    _, index, count = np.unique(key, axis=0, return_inverse=True, return_counts=True)
    return edges[count[index.ravel()] == 1]


def border_frame(f, v, t):
    """For each border vertex: index, surface normal, in-plane inward axis."""
    edges = border(t)
    edges = edges[~((v[edges[:, 0], 0] < 1e-4) & (v[edges[:, 1], 0] < 1e-4))]
    if len(edges) == 0:
        return edges, None, None
    n = normals(f, v)
    inward = np.zeros_like(v)
    d = v[edges[:, 1]] - v[edges[:, 0]]
    size = np.linalg.norm(d, axis=1, keepdims=True)
    side = np.cross(n[edges[:, 0]] + n[edges[:, 1]], d / np.maximum(size, 1e-9))
    side /= np.maximum(np.linalg.norm(side, axis=1, keepdims=True), 1e-9)
    np.add.at(inward, edges[:, 0], side)
    np.add.at(inward, edges[:, 1], side)
    inward -= n * (inward * n).sum(axis=1, keepdims=True)
    inward[v[:, 0] < 1e-4, 0] = 0.0
    inward /= np.maximum(np.linalg.norm(inward, axis=1, keepdims=True), 1e-9)
    return edges, n, inward


def fold(f, v, t, look, rule):
    """Shrinks a panel and folds its border inward: a small rounded edge
    followed by a wall. rule(outside points) -> arrays gap, bevel, depth and a
    list of wall looks (one per border vertex). Returns (vertices, [Geo])."""
    edges, n, inward = border_frame(f, v, t)
    if n is None:
        return v, []
    used, index = np.unique(edges, return_inverse=True)
    index = index.reshape(-1, 2)
    p, up, side = v[used], n[used], inward[used]
    gap, bevel, depth, walls = rule(p - side * 0.009)
    gap, bevel, depth = gap[:, None], bevel[:, None], depth[:, None]
    moved = v.copy()
    moved[used] = p + side * (gap + bevel)
    count = len(used)
    rows = [
        (moved[used], up),
        (p + side * gap - up * bevel, up * 0.35 - side * 0.94),
        (p + side * (gap + depth * 0.05) - up * (depth + bevel), -side),
    ]
    a, b = index[:, 0], index[:, 1]
    tri = np.concatenate(
        [np.stack([a, a + count, b], axis=1), np.stack([b, a + count, b + count], axis=1)]
    )
    rim = []
    for r in range(2):
        rv = np.concatenate([rows[r][0], rows[r + 1][0]])
        rn = np.concatenate([rows[r][1], rows[r + 1][1]])
        rn /= np.maximum(np.linalg.norm(rn, axis=1, keepdims=True), 1e-9)
        if r == 0:
            rim.append(Geo(rv, rn, None, look, tri))
            continue
        names = np.array(walls, dtype=object)[np.concatenate([a, b])]
        for name in sorted(set(names)):
            mask = names == name
            rim.append(Geo(rv, rn, None, look if name == "" else name, tri[mask]))
    return moved, [compact(g) for g in rim]


def compact(g):
    """Drops vertices no triangle uses."""
    used, index = np.unique(g.t, return_inverse=True)
    out = Geo(g.v[used], g.n[used], g.uv[used], g.pal[used], index.reshape(-1, 3))
    out.w, out.ao = g.w[used], g.ao[used]
    return out


def offset(f, v, t, distance, look, flip=False):
    """Copy of a panel moved along its normals (negative goes inside)."""
    g = skin_geo(f, v, t, look)
    g.v = g.v + g.n * distance
    return g.flipped() if flip else g


def blob(f, lo, hi, step, count, pal):
    """Meshes a small closed implicit shape."""
    v, quads = surface_net(f, lo, hi, step)
    v = project(f, v, 2)
    t = np.concatenate([quads[:, [0, 1, 2]], quads[:, [0, 2, 3]]])
    v, t = decimate(v, t, count)
    n = normals(f, v)
    a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
    raw = np.cross(b - a, c - a)
    if (raw * n[t[:, 0]]).sum() < 0:
        t = t[:, ::-1]
    return Geo(v, n, None, palette.INDEX[pal] if isinstance(pal, str) else pal, t)
