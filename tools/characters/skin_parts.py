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
from regions import regions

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
        self.points = self.body.points
        self.normals = self.normals_of(self.points)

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
        torso = ~self.head_faces & (height > hips + 0.015)
        if self.gender == "female":
            torso &= ~self.chest_faces()
        return torso

    def chest_faces(self) -> np.ndarray:
        """Covered by every female top, so it is not even in the asset."""
        centre = self.points[self.quads].mean(axis=1)
        bust = self.body.pivots["chest"][1] + 0.005
        inside = (np.abs(centre[:, 0]) < 0.135) & (np.abs(centre[:, 1] - bust) < 0.062)
        return inside & (centre[:, 2] < self.body.pivots["chest"][2] - 0.03)

    def piece(self, piece: str) -> meshes.Mesh:
        mask = self.piece_mask(piece)
        return meshes.split_corners(self.quads[mask], self.uv_quads[mask], mhdata.base().uvs)


@functools.lru_cache(maxsize=2)
def skin(gender: str) -> Skin:
    return Skin(gender)
