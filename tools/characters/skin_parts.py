"""Skin meshes: head with face morphs, arms/torso and leg pieces, eyes.

Clothes hide the body, so skin is cut into pieces and a character only wears
the pieces that show. The chest of the female torso and the crotch of both
are left out on purpose: a garment always covers them.
"""

import functools

import numpy as np

import atlas
import bodies
import faces
import mhdata
import meshes
import raster
from regions import regions, smoothstep

BODY_SHAPES = {
    "male": ("thin", "heavy", "muscular", "belly", "slim_hips"),
    "female": ("thin", "heavy", "muscular", "belly", "hips", "bust"),
}
HEAD_ONLY = tuple(faces.RACES) + tuple(faces.FEATURES) + ("old",)
HEAD_SHAPES = HEAD_ONLY + ("thin", "heavy", "muscular") + tuple(bodies.EXPRESSIONS)
FAR_HEAD_SHAPES = HEAD_ONLY + ("thin", "heavy", "muscular", "blink", "open", "smile", "angry", "fear")
NECKLINE = -0.105


class Skin:
    """Base mesh of one gender plus every morph with matching normals."""

    def __init__(self, gender: str) -> None:
        self.gender = gender
        self.body = bodies.body(gender)
        self.region = regions(gender)
        base = mhdata.base()
        self.quads = base.quads("body")
        self.uv_quads = base.quad_uvs("body")
        self.triangles = raster.triangulate(self.quads)
        extra = ["helper-l-eye", "helper-r-eye", "helper-upper-teeth", "helper-lower-teeth", "helper-tongue"]
        extra += ["helper-%s-eyelashes-%d" % (s, i) for s in "lr" for i in (1, 2)]
        self.inner = np.concatenate([base.quads(g) for g in extra])
        self.points = self.body.points.copy()
        self.fabric = np.zeros(len(self.points))
        self.wear_underwear()
        self.normals = self.normals_of(self.points)

    def wear_underwear(self) -> None:
        """Turns hips (and a woman's chest) into fitted sportswear: the
        surface is smoothed and lifted, and marked as fabric."""
        r, pivots = self.region, self.body.pivots
        hips, chest = pivots["thigh.L"][1], pivots["chest"][1]
        leg = np.where(r.leg_share > 0.35, r.leg, -1.0)
        reach = 0.30 if self.gender == "male" else 0.13
        # Metres inside the edge, so that the hem interpolates to a clean line.
        inside = np.minimum(hips + 0.085 - r.height, (reach - leg) * 0.42)
        inside = np.where((r.arm_share > 0.01) | (r.height < pivots["shin.L"][1]), -1.0, inside)
        if self.gender == "female":
            top = np.minimum(r.height - chest + 0.095, chest + 0.088 - r.height + 0.25 * np.maximum(-self.points[:, 2], 0))
            top = np.minimum(top, (0.40 - r.arm_share) * 0.08)
            inside = np.maximum(inside, top)
        wear = inside > -0.012
        wear[mhdata.BODY_COUNT :] = False
        count = len(self.points)
        links = np.concatenate([self.quads[:, [0, 1]], self.quads[:, [1, 2]], self.quads[:, [2, 3]], self.quads[:, [3, 0]]])
        links = np.concatenate([links, links[:, ::-1]])
        degree = np.maximum(np.bincount(links[:, 0], minlength=count), 1)[:, None]
        points = self.points.copy()
        depth = np.zeros(count)
        inner = wear.astype(float)
        for _ in range(6):
            depth += inner
            least = np.ones(count)
            np.minimum.at(least, links[:, 0], inner[links[:, 1]])
            inner = np.minimum(inner, least)
        blend = np.clip((depth - 1) / 4, 0, 1)[:, None]
        for _ in range(60):
            mean = np.zeros_like(points)
            np.add.at(mean, links[:, 0], points[links[:, 1]])
            points = points + (mean / degree - points) * 0.6 * blend
        normals = raster.vertex_normals(points, self.triangles)
        lift = 0.0012 + 0.0025 * blend[:, 0]
        gap = np.einsum("ij,ij->i", points - self.points, normals)
        # Spread every push over the neighbourhood: fabric spans small shapes.
        push = np.maximum(lift - gap, 0)
        for k in range(34):
            around = np.zeros(count)
            if k < 6:
                np.maximum.at(around, links[:, 0], push[links[:, 1]])
                push = np.maximum(push, around * 0.96)
            else:
                np.add.at(around, links[:, 0], push[links[:, 1]])
                push = push + (around / degree[:, 0] - push) * 0.6
        points = points + normals * (push * np.minimum(blend[:, 0] * 2 + 0.3, 1))[:, None]
        self.points = np.where(wear[:, None], points, self.points)
        self.fabric = np.clip(0.5 + inside / 0.03, 0, 1) * wear

    def normals_of(self, points: np.ndarray) -> np.ndarray:
        skin = raster.vertex_normals(points, self.triangles)
        inner = raster.vertex_normals(points, raster.triangulate(self.inner))
        lengths = np.linalg.norm(skin, axis=1, keepdims=True)
        return np.where(lengths > 0.5, skin, inner)

    @functools.lru_cache(maxsize=None)
    def delta(self, shape: str) -> np.ndarray:
        body = self.body
        if shape in body.expressions:
            return body.expressions[shape]
        if shape in faces.FEATURES:
            raw = faces.delta(self.gender, shape)
            return raw * mhdata.FLIP * body.face_mask[:, None]
        if shape in faces.RACES:
            return body.identity({"race": {shape: 1.0}})
        if shape == "old":
            return body.shapes["old"] * body.face_mask[:, None]
        return body.shapes[shape]

    @functools.lru_cache(maxsize=None)
    def morph(self, shape: str) -> tuple:
        points = self.points + self.delta(shape)
        return points, self.normals_of(points)

    def surface(self, mesh, material, shapes, colors=None) -> dict:
        source = mesh.source
        return {
            "points": self.points[source],
            "normals": self.normals[source],
            "uvs": mesh.uvs,
            "triangles": mesh.triangles,
            "material": material,
            "weights": self.body.weights[source],
            "colors": colors,
            "morphs": {s: (self.morph(s)[0][source], self.morph(s)[1][source]) for s in shapes},
        }

    # --- pieces --------------------------------------------------------------

    @functools.cached_property
    def head_faces(self) -> np.ndarray:
        """Mask over body quads: everything above the neckline."""
        near = self.region.arm_share[self.quads].max(axis=1) < 0.35
        return (self.region.neck[self.quads].min(axis=1) > NECKLINE) & near

    def head_mesh(self) -> meshes.Mesh:
        return atlas.head_mesh(self, self.head_faces)

    def neck_colors(self, mesh: meshes.Mesh) -> np.ndarray:
        """Vertex colours of the head: green marks the base of the neck."""
        colors = np.zeros((len(mesh.source), 4))
        colors[:, 1] = smoothstep(-0.012, -0.040, self.region.neck[mesh.source])
        colors[:, 3] = 1.0
        return colors

    def eye_mesh(self) -> tuple:
        """Eyes, teeth and tongue. UV is the direction seen from the eye centre."""
        base = mhdata.base()
        parts = [("helper-l-eye", 0), ("helper-r-eye", 0), ("helper-upper-teeth", 1), ("helper-lower-teeth", 1), ("helper-tongue", 2)]
        source, uvs, triangles, colours = [], [], [], []
        offset = 0
        for group, kind in parts:
            quads = base.quads(group)
            used, inverse = np.unique(quads, return_inverse=True)
            quads = inverse.reshape(-1, 4)
            points = self.points[used]
            if kind == 0:
                centre = (points.min(axis=0) + points.max(axis=0)) * 0.5
                direction = points - centre
                direction /= np.linalg.norm(direction, axis=1, keepdims=True)
                uv = direction[:, :2] * 0.5 + 0.5
                # The hidden back half is dropped.
                quads = quads[direction[quads][:, :, 2].min(axis=1) < 0.25]
            else:
                uv = np.zeros((len(used), 2))
            colour = np.zeros((len(used), 4))
            colour[:, kind] = 1.0
            colour[:, 3] = 1.0
            source.append(used)
            uvs.append(uv)
            triangles.append(raster.triangulate(quads) + offset)
            colours.append(colour)
            offset += len(used)
        mesh = meshes.Mesh(np.concatenate(source), np.concatenate(uvs), np.concatenate(triangles))
        mesh, used = mesh.subset(mesh.triangles)
        return mesh, np.concatenate(colours)[used]

    def lash_mesh(self) -> meshes.Mesh:
        base = mhdata.base()
        result = []
        for side in "lr":
            for row in (1, 2):
                group = f"helper-{side}-eyelashes-{row}"
                quads, uv_quads = base.quads(group), base.quad_uvs(group)
                part = meshes.split_corners(quads, uv_quads, base.uvs)
                uv = part.uvs.copy()
                uv = (uv - uv.min(axis=0)) / (uv.max(axis=0) - uv.min(axis=0))
                forward = -self.points[part.source][:, 2]
                if np.corrcoef(forward, uv[:, 1])[0, 1] < 0:
                    uv[:, 1] = 1.0 - uv[:, 1]
                uv[:, 0] = uv[:, 0] * 0.98 + 0.01 + (row - 1)
                result.append((part.source, uv, part.triangles))
        offset, source, uvs, triangles = 0, [], [], []
        for s, u, t in result:
            source.append(s)
            uvs.append(u)
            triangles.append(t + offset)
            offset += len(s)
        return meshes.Mesh(np.concatenate(source), np.concatenate(uvs), np.concatenate(triangles))

    def piece_mask(self, piece: str) -> np.ndarray:
        r, q = self.region, self.quads
        arm = r.arm[q].min(axis=1)
        arm_side = r.arm_share[q].min(axis=1)
        leg, leg_side = r.leg[q], r.leg_share[q]
        hips = self.body.pivots["thigh.L"][1]
        height = r.height[q].mean(axis=1)
        if piece == "hands":
            return arm > 1.80
        if piece == "forearms":
            return arm > 0.80
        if piece == "arms":
            return (arm_side > 0.22) & (arm > -0.9)
        if piece == "shins":
            return (leg.min(axis=1) > 0.72) & (leg.max(axis=1) < 2.02) & (leg_side.min(axis=1) > 0.5)
        if piece == "legs":
            return (leg.min(axis=1) > 0.06) & (leg.max(axis=1) < 2.02) & (leg_side.min(axis=1) > 0.4)
        if piece == "feet":
            return leg.min(axis=1) > 1.86
        assert piece == "torso"
        return ~self.head_faces & ~self.piece_mask("legs") & (leg.min(axis=1) < 0.3) & (height > hips - 0.15)

    def fabric_colors(self, mesh: meshes.Mesh) -> np.ndarray:
        """Vertex colours of a body piece: red marks underwear."""
        colors = np.zeros((len(mesh.source), 4))
        colors[:, 0] = self.fabric[mesh.source]
        colors[:, 3] = 1.0
        return colors

    def piece(self, piece: str) -> meshes.Mesh:
        mask = self.piece_mask(piece)
        return meshes.split_corners(self.quads[mask], self.uv_quads[mask], mhdata.base().uvs)


@functools.lru_cache(maxsize=2)
def skin(gender: str) -> Skin:
    return Skin(gender)
