"""Closed shoes and sandals, lofted around the feet."""

import sys

import numpy as np

import garment
import mhdata
import raster
import wardrobe_base as base
from garment import Garment, Panel
from paint import Canvas
from regions import smoothstep

sys.path.insert(0, str(mhdata.CACHE.parent / "pylib"))
from scipy.spatial import ConvexHull  # noqa: E402

SIDES = ((".L", -1.0), (".R", 1.0))


class FootFrame:
    """Heel to toe axis of one foot in the bind pose."""

    def __init__(self, g: Garment, side: str):
        p = g.pivots
        sign = -1.0 if side == ".L" else 1.0
        base_points = g.body.points[: mhdata.BODY_COUNT]
        leg = g.region.leg[: mhdata.BODY_COUNT]
        self.points = base_points[(leg > 1.80) & (base_points[:, 0] * sign > 0) & (base_points[:, 1] < 0.11)]
        axis = p["toe" + side] - p["foot" + side]
        axis[1] = 0
        self.forward = axis / np.linalg.norm(axis)
        self.right = np.cross(self.forward, [0.0, 1.0, 0.0])
        along = self.points @ self.forward
        self.heel, self.toe = along.min(), along.max()
        self.length = self.toe - self.heel

    def outline(self, grow, count=44, square=0.0):
        """Smooth closed curve around the foot seen from above, (n, 2) of
        (along, across), counter-clockwise."""
        low = self.points[self.points[:, 1] < 0.055]
        flat = np.stack([low @ self.forward, low @ self.right], axis=1)
        hull = flat[ConvexHull(flat).vertices]
        closed = np.concatenate([hull, hull[:1]])
        gap = np.linalg.norm(np.diff(closed, axis=0), axis=1)
        place = np.concatenate([[0], np.cumsum(gap)])
        t = np.linspace(0, place[-1], count, endpoint=False)
        curve = np.stack([np.interp(t, place, closed[:, i]) for i in range(2)], axis=1)
        for _ in range(10):
            curve = curve * 0.5 + (np.roll(curve, 1, axis=0) + np.roll(curve, -1, axis=0)) * 0.25
        tangent = np.roll(curve, -1, axis=0) - np.roll(curve, 1, axis=0)
        normal = np.stack([tangent[:, 1], -tangent[:, 0]], axis=1)
        normal /= np.linalg.norm(normal, axis=1, keepdims=True)
        curve = curve + normal * (grow + 0.0035)
        # Toe room: shoes are longer and rounder in front than the bare foot.
        s = (curve[:, 0] - self.heel) / self.length
        front = smoothstep(0.62, 0.98, s)
        middle = 0.5 * (curve[:, 1].min() + curve[:, 1].max())
        curve[:, 1] += (curve[:, 1] - middle) * 0.16 * front * (1 - square)
        curve[:, 0] += self.length * 0.028 * front
        for _ in range(3):
            curve = curve * 0.5 + (np.roll(curve, 1, axis=0) + np.roll(curve, -1, axis=0)) * 0.25
        return curve, normal

    def widths(self, grow, square=0.0):
        """(low, high) limits across the foot as functions of along."""
        curve, _ = self.outline(grow, 160, square)
        order = np.argsort(curve[:, 0])
        low, high = [], []
        grid = np.linspace(curve[:, 0].min(), curve[:, 0].max(), 60)
        middle = np.interp(grid, [grid[0], grid[-1]], [curve[order[0], 1], curve[order[-1], 1]])
        for a, m in zip(grid, middle):
            near = curve[np.abs(curve[:, 0] - a) < 0.006]
            low.append(min(near[:, 1].min(), m))
            high.append(max(near[:, 1].max(), m))
        return grid, np.array(low), np.array(high)

    def place(self, flat, height):
        """(along, across) plus height to 3D."""
        return (
            flat[:, :1] * self.forward
            + flat[:, 1:] * self.right
            + np.asarray(height).reshape(-1, 1) * np.array([0.0, 1.0, 0.0])
        )


def sole(g, side, thickness, heel=0.0, grow=0.006, flare=0.003, spring=0.010, top=0.016, wall="sole"):
    """Rubber sole: side wall rows plus a flat bottom."""
    frame = FootFrame(g, side)
    curve, normal = frame.outline(grow)
    s = (curve[:, 0] - frame.heel) / frame.length
    lift = spring * smoothstep(0.72, 1.05, s) ** 1.5
    back = smoothstep(0.42, 0.30, s)
    bottom = -thickness - heel * 0 + lift
    top_line = top + 0.004 * smoothstep(0.75, 1.0, s) + 0.003 * back
    rows = [
        (curve - normal * 0.006, top_line + 0.001),
        (curve, top_line),
        (curve + normal * flare, top_line * 0.35 + bottom * 0.65),
        (curve + normal * flare * 0.6, bottom + 0.002),
        (curve - normal * 0.004, bottom),
    ]
    n = len(curve)
    points = np.concatenate([frame.place(flat, height) for flat, height in rows])
    walk = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(curve, axis=0), axis=1))])
    drop = [0.0, 0.006, 0.006 + thickness * 0.6, 0.010 + thickness, 0.016 + thickness]
    triangles, uv = [], []
    # One extra column closes the strip without wrapping the texture.
    columns = np.concatenate([np.arange(n), [0]])
    points = points.reshape(len(rows), n, 3)[:, columns].reshape(-1, 3)
    length = np.concatenate([walk, [walk[-1] + np.linalg.norm(curve[0] - curve[-1])]])
    for r in range(len(rows)):
        uv.append(np.stack([length, np.full(n + 1, -drop[r])], axis=1))
    for r in range(len(rows) - 1):
        for i in range(n):
            a, b = r * (n + 1) + i, r * (n + 1) + i + 1
            c, d = a + n + 1, b + n + 1
            triangles += [[a, c, b], [b, c, d]]
    centre = len(points)
    points = np.concatenate([points, points[(len(rows) - 1) * (n + 1) :].mean(axis=0, keepdims=True)])
    uv.append(np.array([[length.mean(), -drop[-1] - 0.02]]))
    for i in range(n):
        a = (len(rows) - 1) * (n + 1) + i
        triangles.append([a, centre, a + 1])
    part = g.attach(points, triangles, np.concatenate(uv), wall + side)
    outward = (points - points.mean(axis=0)) * (1, 0, 1)
    if (part.normals * outward).sum() < 0:
        part.triangles = part.triangles[:, ::-1]
        part.normals = -part.normals
    return frame


def foot_measures(g, points):
    """(0 heel .. 1 toes, metres across the foot axis, + outside) per point."""
    along, across = np.zeros(len(points)), np.zeros(len(points))
    for side, sign in SIDES:
        frame = FootFrame(g, side)
        mine = points[:, 0] * sign > 0
        along[mine] = ((points[mine] @ frame.forward) - frame.heel) / frame.length
        centre = (g.pivots["toe" + side] + g.pivots["foot" + side]) * 0.5
        across[mine] = ((points[mine] - centre) @ frame.right) * sign
    return along, across


def upper(g, height, clearance=0.006, toe_room=0.005, front=0.0, rounds=26):
    """Leather or canvas over the foot, cut at `height` metres above the sole
    (plus `front` over the instep)."""
    along, _ = foot_measures(g, g.points)
    g.keep(height + front * smoothstep(0.25, 0.5, along) - g.height)
    g.split(g.points[:, 0])
    _, across = foot_measures(g, g.points)
    g.split(across)

    def choose(centre, key):
        side = ".L" if centre[0] < 0 else ".R"
        sign = -1.0 if side == ".L" else 1.0
        outside = foot_measures(g, centre[None])[1][0] > 0
        out = FootFrame(g, side).right * sign * (1.0 if outside else -1.0)
        return Panel(("outer" if outside else "inner") + side, (0, 1, 0), out)

    g.name_panels(choose)
    along, _ = foot_measures(g, g.points)
    g.tailor(clearance + toe_room * smoothstep(0.70, 1.0, along), rounds=rounds)
    g.shaped[:, 1] = np.maximum(g.shaped[:, 1], 0.003)


def toe_box(g, height=0.047, tip=0.040, grow=-0.0015, start=0.50, square=2.8):
    """Rounds the front of the shell into the box of a real shoe."""
    points = g.shaped.copy()
    normals = raster.vertex_normals(points, g.surface.triangles())
    for side, sign in SIDES:
        frame = FootFrame(g, side)
        grid, low, high = frame.widths(grow)
        mine = np.flatnonzero(points[:, 0] * sign > 0)
        p = points[mine]
        along, across = p @ frame.forward, p @ frame.right
        stretch = smoothstep(0.55, 1.0, (along - frame.heel) / frame.length)
        end = along.max()
        along = along + stretch * (grid[-1] - 0.004 - end)
        s = (along - frame.heel) / frame.length
        lo, hi = np.interp(along, grid, low), np.interp(along, grid, high)
        middle, half = 0.5 * (lo + hi), np.maximum(0.5 * (hi - lo), 1e-4)
        r = (across - middle) / half
        # How far the bare shell reaches at this place, to fill the width.
        reach = np.ones(len(p)) * 1e-3
        order = np.argsort(along)
        for i in order:
            reach[i] = np.abs(r[np.abs(along - along[i]) < 0.006]).max()
        r = np.clip(r / reach, -1, 1) * 0.985
        blend = smoothstep(start, start + 0.18, s)
        top = np.interp(s, [start, 0.74, 0.92], [0.0, height, tip])
        front = np.clip((s - 0.84) / (grid[-1] / frame.length - frame.heel / frame.length - 0.84), 0, 1)
        dome = (1 - np.abs(r) ** square) ** (1 / square) * (1 - front**2.6) ** (1 / 2.6)
        above = normals[mine, 1] > -0.25
        high_y = np.where(above, np.maximum(top * dome, p[:, 1] * (1 - blend)), np.minimum(p[:, 1], 0.004))
        y = p[:, 1] + (high_y - p[:, 1]) * blend
        across = across + (middle + r * half - across) * blend
        points[mine] = frame.forward * along[:, None] + frame.right * across[:, None]
        points[mine, 1] = np.maximum(y, 0.003)
    average = g.surface.laplacian()
    for _ in range(4):
        points = points + (average @ points - points) * 0.45
    g.shaped = points


def laces(g, start=0.42, end=0.66, count=5, width=0.055, lift=0.004):
    """Flat laces across the instep, following the shell."""
    for side, _ in SIDES:
        frame = FootFrame(g, side)
        centre = (g.pivots["toe" + side] + g.pivots["foot" + side]) * 0.5
        mine = (g.shaped[:, 0] < 0) == (side == ".L")
        shell = g.shaped[mine]
        s = (shell @ frame.forward - frame.heel) / frame.length
        across = (shell - centre) @ frame.right
        for k in range(count):
            at = start + (end - start) * k / max(count - 1, 1)
            rows = []
            half = width * (0.42 + 0.10 * k / count)
            for j, a in enumerate(np.linspace(-half, half, 7)):
                near = np.exp(-(((s - at) / 0.03) ** 2) - ((across - a) / 0.007) ** 2)
                top = shell[:, 1] > 0.03
                near = near * top + 1e-12
                height = (shell[:, 1] * near).sum() / near.sum()
                spot = frame.forward * (frame.heel + at * frame.length) + frame.right * (centre @ frame.right + a)
                skew = 0.004 * (a / half) * (1 if k % 2 else -1)
                spot = spot + frame.forward * skew
                spot[1] = height + lift * (1.0 - 0.75 * (a / half) ** 2)
                rows.append(spot)
            rows = np.array(rows)
            wide = frame.forward * 0.0038
            points = np.concatenate([rows - wide, rows + wide])
            uv = np.concatenate([np.stack([np.linspace(0, width, 7), np.full(7, w)], axis=1) for w in (0, 0.0076)])
            triangles = []
            for i in range(6):
                triangles += [[i, i + 1, i + 7], [i + 1, i + 8, i + 7]]
            part = g.attach(points, triangles, uv, "lace")
            if part.normals[:, 1].mean() < 0:
                part.triangles = part.triangles[:, ::-1]
                part.normals = -part.normals


def shoe_maps(c, g):
    """(along, across, height) images for painting."""
    flat = np.stack([c.x, c.y, c.z], axis=-1).reshape(-1, 3)
    along, across = foot_measures(g, flat)
    return along.reshape(c.x.shape), across.reshape(c.x.shape), c.y


UPPER = ("outer.L", "outer.R", "inner.L", "inner.R")


def ink(c, mask, depth=0.0012, edge=0.0015, trim=None):
    """Raised overlay with a stitched border; mask is a signed distance-like
    field in metres, positive inside."""
    inside = np.clip(mask / c.pixel + 0.5, 0, 1) * c.on(*UPPER)
    c.height += inside * depth
    c.height -= 0.0006 * np.exp(-(((mask - 0.0035) / edge) ** 2)) * c.on(*UPPER)
    c.shade -= 0.25 * np.exp(-((mask / 0.0016) ** 2)) * c.on(*UPPER)
    if trim is not None:
        c.trim = np.where(inside > 0.5, trim, c.trim)


def sneakers(gender, name="sneakers"):
    g = Garment(name, gender)
    upper(g, 0.092, 0.0055, 0.006, front=0.006)
    toe_box(g)
    g.unfold()
    for side, _ in SIDES:
        sole(g, side, 0.022, grow=0.0075, flare=0.003, spring=0.010, top=0.016)
    laces(g)
    g.finish()
    c = Canvas(g, 512)
    along, across, y = shoe_maps(c, g)
    length = 0.26
    # Toe cap, heel counter, eyelet stay and a plain wave on the side.
    ink(c, (along - 0.80) * length + 0.010 * np.cos(across * 60) - 0.01, 0.0010)
    ink(c, (0.17 - along) * length - (y - 0.05) * 0.35, 0.0012, trim=1.0)
    stay = 0.031 - np.abs(np.abs(across) - 0.002) * 1.0
    window = np.minimum((along - 0.36) * length, (0.74 - along) * length)
    ink(c, np.minimum(np.minimum(stay, window), (y - 0.045)), 0.0011)
    wave = 0.030 + 0.016 * np.sin((along - 0.18) * 9.0) + 0.012
    outer = c.on("outer.L", "outer.R")
    ink(c, np.where(outer, np.minimum(0.0065 - np.abs(y - wave), np.minimum(along - 0.16, 0.60 - along) * length), -1), 0.0009, trim=1.0)
    c.seams(lambda p: p[1] > 0.03, 0.0009)
    c.hem(lambda p: p[1] > 0.05, 0.010, trim=True)
    wall = c.on("sole.L", "sole.R")
    c.height += np.where(wall & (c.v < -0.004), 0.0009 * np.sign(np.sin(c.u * 2 * np.pi / 0.006)), 0.0)
    c.height += np.where(wall & (np.abs(c.v + 0.004) < 0.0015), 0.0012, 0.0)
    return g, c


__all__ = ["base", "garment"]
