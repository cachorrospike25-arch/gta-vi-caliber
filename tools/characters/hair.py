"""Hairstyles and beards made of strand cards, braids and fuzz shells.

Roots are scattered over the scalp; every card is grown step by step along a
combing direction with gravity, and slides over the head instead of entering
it. Meshes are rigid, in the space of the head bone.
"""

import functools
import sys

import numpy as np

import cloth
import mhdata
import raster
import skin_parts
from regions import smoothstep
from skin_textures import lip_distance, scalp_area

sys.path.insert(0, str(mhdata.CACHE.parent / "pylib"))

DOWN = np.array([0.0, -1.0, 0.0])
# Columns of the strand sheet: (first, count) of dense, open and curly cards.
DENSE, OPEN, CURLY, BRAID = (0, 3), (3, 2), (5, 2), (7, 1)
COLUMNS = 8


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


class Head:
    """Base head of one gender, relative to the head bone."""

    def __init__(self, gender):
        skin = skin_parts.skin(gender)
        self.gender = gender
        self.pivot = skin.body.pivots["head"]
        self.points = skin.points - self.pivot
        self.normals = skin.normals
        near = skin.points[skin.triangles][:, :, 1].max(axis=1) > skin.body.pivots["chest"][1]
        self.triangles = skin.triangles[near]
        self.field = cloth.Field(self.points, self.triangles, cell=0.004, band=0.14)
        base = mhdata.base()
        eye = self.points[np.unique(base.quads("helper-l-eye"))]
        self.eye = (eye.min(axis=0) + eye.max(axis=0)) * 0.5
        self.eye[0] = -abs(self.eye[0])
        self.crown = np.array([0.0, self.points[: mhdata.BODY_COUNT, 1].max(), self.eye[2] + 0.10])
        centre = self.points[skin.quads].mean(axis=1)
        self.scalp = scalp_area(centre, self.eye)
        self.quads = skin.quads
        self.centre = np.array([0.0, self.eye[1] + 0.02, self.eye[2] + 0.085])

    def scatter(self, count, weight, seed=1):
        """Random points and normals on faces, density by weight per quad."""
        random = np.random.RandomState(seed)
        quads = self.quads
        corners = self.points[quads]
        area = np.linalg.norm(np.cross(corners[:, 2] - corners[:, 0], corners[:, 3] - corners[:, 1]), axis=1)
        chance = area * np.clip(weight, 0, 1)
        # Stratified picks keep the cover even.
        steps = (np.arange(count) + random.uniform(0, 1, count)) / count
        index = np.searchsorted(np.cumsum(chance) / chance.sum(), steps)
        index = np.clip(index, 0, len(quads) - 1)[random.permutation(count)]
        s, t = random.uniform(0, 1, (2, count, 1))
        mix = [(1 - s) * (1 - t), s * (1 - t), s * t, (1 - s) * t]
        points = sum(m * self.points[quads[index, i]] for i, m in enumerate(mix))
        normals = unit(sum(m * self.normals[quads[index, i]] for i, m in enumerate(mix)))
        return points, normals


@functools.lru_cache(maxsize=2)
def head(gender):
    return Head(gender)


class Tress:
    """Collects geometry of one style."""

    def __init__(self, gender, seed=1):
        self.head = head(gender)
        self.random = np.random.RandomState(seed)
        self.points, self.normals, self.uvs, self.colors, self.triangles = [], [], [], [], []
        self.ranks = []
        self.count = 0

    def roots(self, count, where=None):
        weight = self.head.scalp.copy()
        if where is not None:
            weight = weight * where(self.head.points[self.head.quads].mean(axis=1))
        return self.head.scatter(count, weight, self.random.randint(1 << 30))

    def grow(self, points, normals, length, flow, lift=0.35, gravity=0.2, steps=6, offset=0.004, jitter=0.12, hold=1.0, rise=0.0, cling=0.6, frame=0.0):
        """Card spines (n, steps + 1, 3).

        flow(p) combing direction; lift 0..1 how much the root stands up;
        offset: clearance from the head, growing by `rise` along the hair;
        cling: how strongly hair above it settles back onto that height;
        frame: half width of the face that hair must leave free."""
        count = len(points)
        length = np.broadcast_to(length, (count,))
        noise = self.random.normal(0, jitter, (count, 3))
        direction = unit(normals * lift + unit(flow(points)) * (1 - lift) + noise)
        spine = [points + normals * 0.0005]
        offset = np.broadcast_to(offset, (count,))
        for k in range(steps):
            t = (k + 1) / steps
            wish = unit(flow(spine[-1])) * hold + DOWN * gravity * (0.4 + t) + noise * 0.5
            direction = unit(direction * 1.2 + wish * 0.8)
            p = spine[-1] + direction * (length / steps)[:, None]
            distance, out = self.head.field.query(p)
            need = np.minimum(offset * min(1.0, t * 2.5) + rise * t, 0.12)
            gap = need - distance
            lying = cling * smoothstep(-0.2, 0.35, out[:, 1]) * (distance < 0.13)
            p = p + out * np.where(gap > 0, gap, np.maximum(gap, -0.02) * lying)[:, None]
            if frame:
                p = self.leave_face(p, frame * min(1.0, t * 3.0))
            gone = p - spine[-1]
            p = spine[-1] + unit(gone) * (length / steps)[:, None]
            direction = unit(p - spine[-1])
            spine.append(p)
        return np.stack(spine, axis=1)

    def leave_face(self, p, width):
        """Moves points in front of the face to its sides."""
        eye = self.head.eye
        front = smoothstep(eye[2] + 0.050, eye[2] + 0.020, p[:, 2])
        below = smoothstep(eye[1] + 0.066, eye[1] + 0.030, p[:, 1])
        x = np.abs(p[:, 0])
        wanted = np.maximum(x, width * (0.80 + 0.25 * smoothstep(0, width, x)))
        x = x + (wanted - x) * front * below
        moved = p.copy()
        moved[:, 0] = np.where(p[:, 0] < 0, -x, x)
        return moved

    def cards(self, spine, width, columns=DENSE, curl=0.0, taper=0.35, shade=1.0, puff=0.75, turn=0.0):
        """Turns spines into flat strips facing away from the head."""
        count, rows = spine.shape[:2]
        width = np.broadcast_to(width, (count,))
        tangent = unit(np.gradient(spine, axis=1))
        flat = spine.reshape(-1, 3)
        distance, out = self.head.field.query(flat)
        away = unit(flat - self.head.centre)
        out = unit(np.where((distance < 0.12)[:, None], out, 0) * 0.7 + away * 0.6).reshape(spine.shape)
        side = unit(np.cross(tangent, out))
        if turn:
            angle = self.random.uniform(-turn, turn, (count, 1, 1))
            side = side * np.cos(angle) + np.cross(tangent, side) * np.sin(angle)
        facing = unit(np.cross(side, tangent))
        normal = unit(facing * (1 - puff) + out * puff)
        t = np.linspace(0, 1, rows)[None, :, None]
        if curl:
            phase = self.random.uniform(0, 6.28, (count, 1, 1))
            wave = np.sin(t * 9.0 + phase) * curl * np.minimum(t * 3, 1)
            spine = spine + side * wave + out * np.cos(t * 7.0 + phase) * curl * 0.4 * np.minimum(t * 3, 1)
        profile = np.minimum(0.55 + t * 2.0, 1.0) * (1 - taper * t**3)
        half = side * width[:, None, None] * 0.5 * profile
        first, number = columns
        column = first + self.random.randint(0, number, count)
        flip = self.random.uniform(0, 1, count) < 0.5
        left = np.where(flip, column + 0.98, column + 0.02) / COLUMNS
        right = np.where(flip, column + 0.02, column + 0.98) / COLUMNS
        tint = self.random.uniform(0, 1, count)
        depth = np.clip((distance.reshape(count, rows)) / 0.022, 0.0, 1.0)
        points = np.stack([spine - half, spine + half], axis=2).reshape(-1, 3)
        uv = np.zeros((count, rows, 2, 2))
        uv[:, :, 0, 0], uv[:, :, 1, 0] = left[:, None], right[:, None]
        uv[..., 1] = 1.0 - np.linspace(0.0, 1.0, rows)[None, :, None]
        colour = np.zeros((count, rows, 2, 4))
        colour[..., 0] = tint[:, None, None]
        colour[..., 1] = np.clip(depth * 0.75 + 0.25, 0, 1)[..., None] * shade
        colour[..., 2] = np.linspace(0, 1, rows)[None, :, None]
        colour[..., 3] = 0.0
        base = np.arange(count)[:, None, None] * rows * 2 + np.arange(rows - 1)[None, :, None] * 2
        quads = (base + np.array([0, 1, 3, 2])).reshape(-1, 4)
        self.add(points, np.repeat(normal, 2, axis=1).reshape(-1, 3), uv.reshape(-1, 2), colour.reshape(-1, 4), raster.triangulate(quads))
        rank = np.repeat(self.random.permutation(count) / count, rows * 2)
        self.ranks[-1] = rank

    def tubes(self, spine, radius, sides=5, twist=26.0, shade=1.0, rough=0.0, tip=0.35):
        """Braids and locs: closed tubes with their own strand column."""
        count, rows = spine.shape[:2]
        radius = np.broadcast_to(radius, (count,))
        tangent = unit(np.gradient(spine, axis=1))
        flat = spine.reshape(-1, 3)
        distance, out = self.head.field.query(flat)
        out = unit(out + unit(flat - self.head.centre) * 0.6).reshape(spine.shape)
        side = unit(np.cross(tangent, out))
        up = unit(np.cross(side, tangent))
        t = np.linspace(0, 1, rows)
        profile = (1 - (1 - tip) * smoothstep(0.75, 1.0, t))[None, :] * radius[:, None]
        if rough:
            profile = profile * (1 + self.random.uniform(-rough, rough, (count, rows)))
        angle = np.linspace(0, 2 * np.pi, sides + 1)
        ring = side[:, :, None] * np.cos(angle)[None, None, :, None] + up[:, :, None] * np.sin(angle)[None, None, :, None]
        points = spine[:, :, None] + ring * profile[..., None, None]
        length = np.concatenate([np.zeros((count, 1)), np.cumsum(np.linalg.norm(np.diff(spine, axis=1), axis=2), axis=1)], axis=1)
        uv = np.zeros(points.shape[:3] + (2,))
        uv[..., 0] = (BRAID[0] + 0.02 + 0.96 * np.linspace(0, 1, sides + 1)[None, None]) / COLUMNS
        uv[..., 1] = -length[..., None] * twist
        colour = np.zeros(points.shape[:3] + (4,))
        colour[..., 0] = self.random.uniform(0, 1, count)[:, None, None]
        colour[..., 1] = np.clip(distance.reshape(count, rows) / 0.02 * 0.6 + 0.4, 0, 1)[..., None] * shade
        colour[..., 2] = t[None, :, None]
        colour[..., 3] = 1.0
        n = sides + 1
        base = (np.arange(count)[:, None, None] * rows + np.arange(rows - 1)[None, :, None]) * n + np.arange(sides)[None, None]
        quads = np.stack([base, base + n, base + n + 1, base + 1], axis=-1).reshape(-1, 4)
        self.add(points.reshape(-1, 3), ring.reshape(-1, 3), uv.reshape(-1, 2), colour.reshape(-1, 4), raster.triangulate(quads))
        self.ranks[-1] = np.repeat(self.random.permutation(count) / count, rows * n)

    def shells(self, offsets, grow_mask, shape=None, scale=34.0):
        """Copies of the scalp surface; the shader eats holes into them."""
        quads = self.head.quads[grow_mask > 0.35]
        used, inverse = np.unique(quads, return_inverse=True)
        triangles = raster.triangulate(inverse.reshape(-1, 4))
        base, normal = self.head.points[used], self.head.normals[used]
        for i, offset in enumerate(offsets):
            points, out = shape(base, normal, offset) if shape else (base + normal * offset, normal)
            uv = np.stack([np.arctan2(base[:, 0], base[:, 2] - self.head.centre[2]) * 0.1, base[:, 1]], 1) * scale
            colour = np.zeros((len(used), 4))
            colour[:, 0] = 0.5
            colour[:, 1] = 0.45 + 0.55 * (i + 1) / len(offsets)
            colour[:, 2] = (i + 1) / (len(offsets) + 1)
            colour[:, 3] = 0.5
            self.add(points, out, uv, colour, triangles)
            self.ranks[-1] = np.zeros(len(used))

    def add(self, points, normals, uvs, colors, triangles):
        self.points.append(points)
        self.normals.append(normals)
        self.uvs.append(uvs)
        self.colors.append(colors)
        self.triangles.append(triangles + self.count)
        self.ranks.append(np.zeros(len(points)))
        self.count += len(points)

    def surface(self, share=1.0, widen=1.0):
        """Merged arrays; share < 1 keeps only some cards, made wider."""
        points = np.concatenate(self.points)
        triangles = np.concatenate(self.triangles)
        rank = np.concatenate(self.ranks)
        colors = np.concatenate(self.colors)
        if widen != 1.0:
            card = colors[:, 3] < 0.25
            pairs = np.flatnonzero(card)
            pairs = pairs[: len(pairs) // 2 * 2].reshape(-1, 2)
            middle = points[pairs].mean(axis=1, keepdims=True)
            points = points.copy()
            points[pairs] = middle + (points[pairs] - middle) * widen
        keep = rank[triangles].max(axis=1) < share
        triangles = triangles[keep]
        used, inverse = np.unique(triangles, return_inverse=True)
        return {
            "points": points[used],
            "normals": np.concatenate(self.normals)[used],
            "uvs": np.concatenate(self.uvs)[used],
            "colors": colors[used],
            "triangles": inverse.reshape(-1, 3),
            "material": "hair",
            "used": used,
        }


__all__ = ["Tress", "head", "lip_distance", "DENSE", "OPEN", "CURLY"]
