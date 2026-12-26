"""Turns a CarBody into panels, glass, lamps and trim. Works on the right
half (x >= 0); build.py mirrors it. Chart coordinates: see skin.Charts."""

from collections import defaultdict

import numpy as np

from . import palette
from .body import CarBody
from .curves import as_curve, clip, inset, rounded
from .geo import Geo, merge, rect, sweep
from .panels import Cut, Skin, area_of, decimate, fold, offset, skin_geo
from .skin import Charts, normals

SOLID = {name for name in palette.INDEX if name not in palette.GLASS}
# Looks that are only regions: something else is built in their place.
REGIONS = {"hole", "bed", "grille", "head", "tail", "fog", "window", "open"}

# neighbour look -> gap, bevel, depth (m) and wall look ("" = own colour)
RIMS = {
    "hole": (0.0, 0.005, 0.035, "plastic"),
    "window": (0.0, 0.0015, 0.008, "plastic"),
    "grille": (0.0, 0.004, 0.035, "plastic"),
    "head": (0.0012, 0.002, 0.012, "lamp_dark"),
    "tail": (0.0012, 0.002, 0.012, "lamp_dark"),
    "fog": (0.0, 0.004, 0.03, "plastic"),
    "bed": (0.0, 0.006, 0.05, ""),
    "open": (0.0, 0.006, 0.05, ""),
}
SHUT_LINE = (0.0022, 0.0028, 0.022, "")
GROOVE = (0.0004, 0.0018, 0.004, "")


class Car:
    def __init__(self, params, step=0.018, belt_z=0.5):
        self.b = CarBody(params)
        b = self.b
        self.step = step
        self.ch = Charts(b.f, b.length, b.width, b.height, belt_z, float(b.floor(0.5)))
        self.cuts = []
        self.half_parts = defaultdict(list)
        self.whole_parts = defaultdict(list)
        self.regions = {}
        self.marks = {}
        # Work that needs the finished skin (lamps, grilles).
        self.later = []
        self.hinges = {}
        self.density = params.get("density", 430.0)

    # --- coordinates --------------------------------------------------------------

    def y(self, s):
        return self.b.y(s)

    def u(self, y):
        return self.ch.u_at(y=y)

    def w(self, s):
        """Spine coordinate of a station, or of ("z", height) on the rear."""
        if isinstance(s, tuple):
            return self.ch.w_at_z(s[1], s[0] == "front")
        return self.ch.w_at(self.y(s))

    def add(self, geo, part="body", mirror=True):
        (self.half_parts if mirror else self.whole_parts)[part].append(geo)
        return geo

    def cut(self, chart, poly, part=None, look=None, where=None):
        self.cuts.append(Cut(chart, poly, part, look, where))

    # --- outlines ------------------------------------------------------------------

    def arches(self, look="hole", margin=0.0, below=-0.1, spread=(1.0, 1.0)):
        """Wheel openings: an arc that drops straight below the axle."""
        b = self.b
        for axle, wide in zip(b.axles, spread):
            r = (b.arch_r + margin) * wide
            t = np.radians(np.linspace(-18, 198, 46))
            pts = [(axle + r * np.cos(a), b.arch_z + (b.arch_r + margin) * np.sin(a)) for a in t]
            pts = [(pts[0][0], below)] + pts + [(pts[-1][0], below)]
            self.cut("side", rounded(pts, 0.0, 0.04), None, look)

    def wells(self):
        """Removes the floor under the wheels (hidden, so no exact outline)."""
        b = self.b

        def under(p, n):
            hit = np.zeros(len(p), dtype=bool)
            for axle in b.axles:
                hit |= (np.abs(p[:, 1] - axle) < b.arch_r) & (p[:, 0] > b.half - 0.36)
            return hit & (n[:, 2] < -0.3)

        big = np.array([(-9, -9), (9, -9), (9, 9), (-9, 9)], dtype=float)
        self.cuts.append(Cut("any", big, None, "hole", under))

    def glass_band(self, rail, gap=0.014, s0=0.0, s1=1.0):
        """Side window outline that follows roof and belt."""
        y, low, high = self.b.window_band(rail, gap, 400)
        s = self.b.s(y)
        ok = (high > low + 0.012) & (s >= s0) & (s <= s1)
        # Longest continuous run.
        runs, start = [], None
        for i, good in enumerate(ok):
            if good and start is None:
                start = i
            if start is not None and (not good or i == len(ok) - 1):
                runs.append((start, i))
                start = None
        i, j = max(runs, key=lambda r: r[1] - r[0])
        top = np.stack([y[i:j], high[i:j]], axis=1)
        bottom = np.stack([y[i:j], low[i:j]], axis=1)[::-1]
        return np.concatenate([top, bottom])

    def side_glass(self, band, panes, trim="gloss_black", line=0.011, radius=0.022):
        """band: outline from glass_band. panes: list of (part, y front, y rear,
        slant front, slant rear); slant moves the edge with height."""
        self.cut("side", rounded(band[::-1][:, :2], 0.0, 0.05), None, trim)
        z0 = band[:, 1].min()
        for part, y0, y1, slant0, slant1 in panes:
            shape = band
            if y0 is not None:
                shape = clip(shape, (y0, z0), (y0 + slant0, z0 + 1.0))
            if y1 is not None:
                shape = clip(shape, (y1 + slant1, z0 + 1.0), (y1, z0))
            shape = _simplify(inset(shape, line))
            self.cut("side", rounded(shape, radius, 0.05), part, "window")

    def door(self, part, y0, y1, z0, rail, frame=0.045, arch_margin=0.055, radius=0.035):
        """Door outline: straight shut lines, frame around the glass, and a
        curved cut-out where a wheel arch gets in the way."""
        b = self.b
        ys = np.linspace(y0, y1, 90)
        s = b.s(ys)
        roof = np.zeros_like(ys) if b.open_top else b.roof(s) - as_curve(rail, 0.01)(s) + frame
        high = np.maximum(b.belt(s) + 0.004, roof)
        low = np.full_like(ys, z0)
        for axle in b.axles:
            r = b.arch_r + arch_margin
            inside = np.abs(ys - axle) < r
            low[inside] = np.maximum(
                low[inside], b.arch_z + np.sqrt(r * r - (ys[inside] - axle) ** 2)
            )
        top = np.stack([ys, high], axis=1)
        bottom = np.stack([ys, low], axis=1)[::-1]
        poly = _simplify(np.concatenate([top, bottom]), 0.0025)
        self.cut("side", rounded(poly, radius, 0.05), part)
        hinge_z = (z0 + float(b.belt(b.s(y0)))) * 0.5
        x = float(b.side(np.array(y0 - 0.04), np.array(hinge_z)))
        self.hinges[part] = (x - 0.05, y0 - 0.03, hinge_z)

    def screen(self, s0, s1, margin=0.055, frit=(0.03, 0.05), front=True, part="body", look="window", limit=None,
               radius=0.05):
        """Windscreen or rear window between two stations of the roof line."""
        b = self.b
        w0, w1 = sorted((self.w(s0), self.w(s1)))
        rows = np.linspace(w0, w1, 14)
        base = np.stack([np.interp(rows, self.ch.line_arc, self.ch.line[:, i]) for i in (0, 1)], 1)
        curve = b.p["screen_curve"] if front else -b.p["rear_curve"]
        edge = np.full(len(rows), 0.5)
        for _ in range(4):
            y_edge = base[:, 0] - curve * edge**2
            edge = b.cabin_half(y_edge, base[:, 1] - b.p["roof_crown"] * (edge / 0.6) ** 2) - margin
            if limit:
                edge = np.minimum(edge, limit)
        right = np.stack([edge, rows], axis=1)
        poly = np.concatenate([[(-0.3, w0)], right, [(-0.3, w1)]])
        self.cut("spine", rounded(poly, radius * 0.9, 0.05), part, "gloss_black")
        inner = right.copy()
        inner[:, 0] -= frit[0]
        low, high = (frit[0], frit[1]) if front else (frit[1], frit[0])
        keep = (rows > w0 + low) & (rows < w1 - high)
        inner = inner[keep]
        poly = np.concatenate([[(-0.3, inner[0, 1])], inner, [(-0.3, inner[-1, 1])]])
        self.cut("spine", rounded(poly, radius, 0.05), part, look)
        return w0, w1

    def panel_on_top(self, part, rows, radius=0.03, look=None):
        """Bonnet or boot lid: rows of (half width, w) along the spine."""
        rows = sorted(rows, key=lambda r: r[1])
        poly = [(-0.3, rows[0][1])] + [tuple(r) for r in rows] + [(-0.3, rows[-1][1])]
        self.cut("spine", rounded(poly, radius, 0.05), part, look)

    def bumper(self, part, front, split, bottom=-0.1, radius=0.0, look=None):
        """split: (u, z) points of the upper edge from the centre outward; the
        last one should reach the wheel arch."""
        if front:
            pts = [(-0.3, bottom), (split[-1][0], bottom)] + list(split[::-1]) + [(-0.3, split[0][1])]
        else:
            end = self.ch.u_max
            split = [(end - u, z) for u, z in split]
            pts = [(end + 0.3, bottom), (split[-1][0], bottom)]
            pts += list(split[::-1]) + [(end + 0.3, split[0][1])]
        self.cut("belt", rounded(pts, radius, 0.05), part, look)

    def region(self, name, chart, poly, look, part=None, radius=0.015):
        """An area whose content is built by a lamp/grille function later."""
        poly = rounded(poly, radius, 0.03)
        self.cut(chart, poly, part, look)
        self.regions[name] = (chart, poly, look, part)
        return poly

    def rear(self, points):
        """Mirrors belt outlines so designs can count u from the rear centre."""
        end = self.ch.u_max
        return [(end - p[0],) + tuple(p[1:]) for p in points]

    # --- things that follow the surface ------------------------------------------

    def path(self, chart, points, lift=0.0, step=0.04):
        """3D points and normals along a chart polyline."""
        from .curves import densify

        q = densify(points, step)
        p = self.ch.point(chart, q)
        ok = ~np.isnan(p[:, 0])
        p = p[ok]
        n = normals(self.b.f, p)
        return p + n * lift, n

    def strip(self, chart, points, width, height, look, part="body", lift=0.0, bevel=0.002, step=0.04,
              mirror=True):
        p, n = self.path(chart, points, lift, step)
        g = sweep(p, rect(width, height, min(bevel, height * 0.45, width * 0.45)), look, n, angle=50)
        return self.add(g, part, mirror)

    def frame(self, chart, q, lift=0.0):
        """Origin and axes (right, up, out) of a spot on the surface."""
        p = self.ch.point(chart, [q])[0]
        n = normals(self.b.f, p[None])[0]
        up = np.array([0.0, 0.0, 1.0])
        if abs(n[2]) > 0.8:
            up = np.array([0.0, 1.0, 0.0])
        right = np.cross(up, n)
        right /= np.linalg.norm(right)
        up = np.cross(n, right)
        return p + n * lift, np.stack([right, up, n], axis=1)

    # --- assembly --------------------------------------------------------------------

    def rim_rule(self, part, look):
        def rule(outside):
            n = normals(self.b.f, outside)
            other_part, other_look = self.skin.label(outside, n)
            gap, bevel, depth, walls = [], [], [], []
            for name, kind in zip(other_part, other_look):
                if kind in RIMS and not (kind == "window" and look == "gloss_black"):
                    row = RIMS[kind]
                elif kind == "window":
                    row = (0.0, 0.001, 0.005, "plastic")
                elif name != part:
                    row = SHUT_LINE
                else:
                    row = GROOVE
                gap.append(row[0])
                bevel.append(row[1])
                depth.append(row[2])
                walls.append(row[3])
            return np.array(gap), np.array(bevel), np.array(depth), walls

        return rule

    def cut_skin(self):
        self.skin = Skin(self.b.f, self.ch, self.b.bounds(), self.step)
        self.skin.cut(self.cuts)
        self.raw = self.skin.patches()
        return self.raw

    def panels(self, detail=1.0):
        """Folded, shaded panels of the outer skin (level of detail 0)."""
        out = defaultdict(list)
        for (part, look), (v, t) in self.raw.items():
            if look in REGIONS:
                continue
            under = normals(self.b.f, v[t].mean(axis=1))[:, 2] < -0.75
            if under.any() and look == "paint" and part in ("body", "bumper_f", "bumper_r"):
                g = self._flat(v, t[under], "under", 60)
                out[part].append(g)
                t = t[~under]
                if len(t) == 0:
                    continue
            count = int(max(area_of(v, t) * self.density * detail, 26))
            dv, dt = decimate(v, t, count)
            dv, rim = fold(self.b.f, dv, dt, look, self.rim_rule(part, look))
            out[part].append(skin_geo(self.b.f, dv, dt, look))
            out[part] += rim
        return out

    def _flat(self, v, t, look, count):
        used, index = np.unique(t, return_inverse=True)
        dv, dt = decimate(v[used], index.reshape(-1, 3), count)
        return skin_geo(self.b.f, dv, dt, look)

    def glass(self, look="window", recess=0.006, detail=200.0):
        """Panes: {part: Geo}, slightly behind the surrounding panels."""
        out = defaultdict(list)
        for (part, kind), (v, t) in self.raw.items():
            if kind != "window":
                continue
            for piece in _islands(v, t):
                count = int(max(area_of(*piece) * detail, 20))
                dv, dt = decimate(*piece, count)
                out[part].append(offset(self.b.f, dv, dt, -recess, look))
        return out

    def patch(self, look, part=None):
        """Raw skin area of a region, all parts or one."""
        found = [
            (v, t) for (p, l), (v, t) in self.raw.items() if l == look and (part is None or p == part)
        ]
        if not found:
            return None
        vs, ts, base = [], [], 0
        for v, t in found:
            vs.append(v)
            ts.append(t + base)
            base += len(v)
        return np.concatenate(vs), np.concatenate(ts)


def _simplify(poly, tolerance=0.0015):
    """Douglas-Peucker on a closed polygon."""
    pts = np.asarray(poly, dtype=float)
    far = int(np.argmax(np.linalg.norm(pts - pts[0], axis=1)))

    def walk(a, b):
        if b <= a + 1:
            return []
        d = pts[b] - pts[a]
        size = np.linalg.norm(d)
        rel = pts[a + 1 : b] - pts[a]
        gap = (
            np.abs(d[0] * rel[:, 1] - d[1] * rel[:, 0]) / size
            if size > 1e-9
            else np.linalg.norm(rel, axis=1)
        )
        i = int(np.argmax(gap))
        if gap[i] < tolerance:
            return []
        k = a + 1 + i
        return walk(a, k) + [k] + walk(k, b)

    first = [0] + walk(0, far) + [far]
    closed = np.concatenate([pts, pts[:1]])
    pts = closed
    second = walk(far, len(closed) - 1)
    return closed[first + second]


def _islands(v, t):
    """Splits a triangle soup into connected pieces."""
    parent = np.arange(len(v))

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    for tri in t:
        a, b, c = find(tri[0]), find(tri[1]), find(tri[2])
        parent[b] = a
        parent[find(c)] = a
    roots = np.array([find(i) for i in t[:, 0]])
    out = []
    for root in np.unique(roots):
        used, index = np.unique(t[roots == root], return_inverse=True)
        out.append((v[used], index.reshape(-1, 3)))
    return out


def mirror_parts(half, whole):
    """Right half + whole pieces -> named parts of the complete car."""
    out = defaultdict(list)
    for part, pieces in half.items():
        g = merge(pieces)
        if part.startswith("door_"):
            out[part + "r"].append(g)
            out[part + "l"].append(g.mirrored())
        else:
            out[part] += [g, g.mirrored()]
    for part, pieces in whole.items():
        out[part] += pieces
    return {part: merge(pieces) for part, pieces in out.items()}


__all__ = ["Car", "Cut", "Geo", "mirror_parts"]
