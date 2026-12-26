"""Builds one garment: cut from the body shell, tailored, unwrapped, painted.

Every garment is a smooth shell over the MakeHuman "tights" surface. Fixed
layer clearances (metres from the skin) keep clothes apart: TUCKED tops, then
BOTTOMS, then loose TOPS, then OUTER garments.
"""

import functools
import sys

import numpy as np

import cloth
import mhdata
import meshes
import raster
import skeleton
import unwrap
from regions import regions, smoothstep
from surface import Surface

sys.path.insert(0, str(mhdata.CACHE.parent / "pylib"))
from scipy import ndimage  # noqa: E402

TUCKED = 0.004
BOTTOMS = 0.009
TOPS = 0.017
OUTER = 0.030
SIDES = {".L": -1.0, ".R": 1.0}


@functools.lru_cache(maxsize=2)
def shell(gender: str) -> Surface:
    quads = mhdata.base().quads("helper-tights")
    return Surface.from_quads(quads, mhdata.VERTEX_COUNT).subdivide()


@functools.lru_cache(maxsize=4)
def anchors(gender: str):
    """Dense body-shell points used to bind loose parts (collars, buttons)."""
    from scipy.spatial import cKDTree

    surface = shell(gender).subdivide()
    return surface, cKDTree(surface.apply(regions(gender).body.points))


class Panel:
    """One flat piece of the pattern."""

    def __init__(self, name, up, out):
        self.name = name
        self.up = np.asarray(up, dtype=float)
        self.right = np.cross(self.up, np.asarray(out, dtype=float))


class Part:
    """Finished triangles: points, per-vertex source matrix, metric UVs."""

    def __init__(self, points, matrix, triangles, uv, panel, normals=None):
        self.points = points
        self.matrix = matrix
        self.triangles = triangles
        self.uv = uv
        self.panel = panel
        self.normals = normals


class Garment:
    def __init__(self, name: str, gender: str, layer: float = TOPS):
        self.name, self.gender, self.layer = name, gender, layer
        self.region = regions(gender)
        self.body = self.region.body
        self.pivots = self.body.pivots
        self.surface = shell(gender)
        self.panels = []
        self.face_panel = None
        self.extras = []
        self.refresh()

    # --- measures ------------------------------------------------------------

    def refresh(self):
        s, r = self.surface, self.region
        self.points = s.apply(self.body.points)
        self.arm = s.apply(r.arm)
        self.arm_share = s.apply(r.arm_share)
        self.leg = s.apply(r.leg)
        self.leg_share = s.apply(r.leg_share)

    @property
    def height(self):
        return self.points[:, 1]

    def keep(self, field):
        self.surface, _ = self.surface.cut(field)
        self.refresh()

    def neckline(self, front, side, back, shape=2.0, width=1.0):
        """Cut around the neck. Heights relative to the base of the neck.

        shape: exponent of the front curve; 0 makes a straight V."""
        centre = self.pivots["neck"]
        d = self.points - centre
        angle = np.abs(np.degrees(np.arctan2(d[:, 0], -d[:, 2] + 0.02)))
        if shape > 0:
            weight = np.clip(np.cos(np.radians(np.clip(angle / width, 0, 90))), 0, 1) ** shape
        else:
            weight = np.clip(1.0 - angle / (62.0 * width), 0, 1)
        front_curve = side + (front - side) * weight
        behind = smoothstep(90.0, 180.0, angle)
        level = np.where(angle < 90, front_curve, side + (back - side) * behind)
        self.keep(level - d[:, 1])

    def sleeves(self, length):
        """length in arm units: 1 = elbow, 2 = wrist."""
        self.keep(np.where(self.arm_share > 0.2, length - self.arm, 1.0))

    def armholes(self, inset=0.0):
        """Sleeveless: removes the arm past the shoulder seam."""
        self.keep(-self.shoulder_field(inset))

    def shoulder_field(self, inset=0.0):
        """Positive on the arm side of the armhole seam."""
        reach = abs(self.pivots["upperarm.L"][0]) + 0.006 - inset
        plane = np.abs(self.points[:, 0]) - reach
        return np.where(self.arm_share > 0.04, plane, -0.05 - np.abs(plane))

    def hem(self, height):
        self.keep(self.height - height)

    def top_edge(self, height):
        self.keep(height - self.height)

    def cuffs(self, length):
        """Trouser length in leg units: 1 = knee, 2 = ankle."""
        self.keep(np.where(self.leg_share > 0.3, length - self.leg, 1.0))

    # --- tailoring -------------------------------------------------------------

    def tailor(self, clearance, rounds=45, hang=0.0, smooth=0.6, pull=None):
        """Offsets the shell and irons it. clearance: metres per vertex.

        hang > 0 lets gravity pull loose cloth straight before ironing."""
        clearance = np.broadcast_to(np.asarray(clearance, dtype=float), (len(self.points),))
        triangles = self.surface.triangles()
        normals = raster.vertex_normals(self.points, triangles)
        field = cloth.body_field(self.gender)
        average = self.surface.laplacian()
        points = self.points + normals * clearance[:, None]
        least = clearance * 0.8
        for i in range(rounds):
            points = points + (average @ points - points) * smooth
            if i % 3 == 2 or i == rounds - 1:
                points = field.push_out(points, least, 1)
        if hang > 0:
            held = np.zeros(len(points)) if pull is None else pull
            points = cloth.settle(
                points, triangles, points, field, margin=least, pull=held, gravity=hang, steps=420,
                reach=0.06, bend=4e-7,
            )
            points = cloth.polish(points, average, 24)
            points = field.push_out(points, least, 2)
            points = points + (average @ points - points) * 0.5
        self.shaped = points
        return points

    def fall(self, where, centre, slope=0.15, amount=1.0, reach=0.02):
        """Lets cloth drop straight from its widest place instead of hugging
        the waist or the calf. where: vertex mask; centre(points) -> axis
        positions; slope: how fast (metres per metre) it may narrow again."""
        points = self.shaped
        index = np.flatnonzero(where)
        p = points[index]
        flat = (p - centre(p)) * (1.0, 0.0, 1.0)
        radius = np.linalg.norm(flat, axis=1)
        angle = np.arctan2(flat[:, 0], flat[:, 2])
        step, bins = 0.012, 40
        low = p[:, 1].min()
        row = ((p[:, 1] - low) / step).astype(int)
        column = ((angle / (2 * np.pi) + 0.5) * bins).astype(int) % bins
        table = np.zeros((row.max() + 1, bins))
        np.maximum.at(table, (row, column), radius)
        hole = table == 0
        _, nearest = ndimage.distance_transform_edt(np.tile(hole, (1, 3)), return_indices=True)
        table = np.tile(table, (1, 3))[nearest[0], nearest[1]][:, bins : 2 * bins]
        falling = table.copy()
        for k in range(len(table) - 2, -1, -1):
            falling[k] = np.maximum(table[k], falling[k + 1] - slope * step)
        falling = ndimage.gaussian_filter(falling, (2.0, 1.2), mode=("nearest", "wrap"))
        at = np.stack([(p[:, 1] - low) / step - 0.5, (angle / (2 * np.pi) + 0.5) * bins - 0.5])
        wanted = ndimage.map_coordinates(falling, at, order=1, mode="nearest")
        fade = smoothstep(0.0, reach, p[:, 1].max() - p[:, 1])
        grown = np.maximum(wanted - radius, 0) * amount * fade
        points = points.copy()
        points[index] += flat / np.maximum(radius, 1e-6)[:, None] * grown[:, None]
        average = self.surface.laplacian()
        for _ in range(6):
            points = points + (average @ points - points) * 0.5
        self.shaped = np.where(where[:, None], points, self.shaped)

    def bulge(self, amount):
        """Moves the shaped cloth along its normals (metres per vertex)."""
        normals = raster.vertex_normals(self.shaped, self.surface.triangles())
        self.shaped = self.shaped + normals * np.asarray(amount)[:, None]

    # --- pattern ----------------------------------------------------------------

    def split(self, field):
        """Adds a seam along the zero line of a field (values per vertex)."""
        labels = [0] * len(self.surface.faces) if self.face_panel is None else self.face_panel
        self.surface, _, sides = self.surface.slice(field)
        self.face_panel = [labels[p] * 2 + int(s) for p, s in zip(self.surface.parents, sides)]
        self.refresh()

    def name_panels(self, chooser):
        """chooser(centre, key) -> Panel, called once per connected piece."""
        labels = np.array(self.face_panel if self.face_panel else [0] * len(self.surface.faces))
        self.panels, result = [], np.zeros(len(labels), dtype=int)
        for key in np.unique(labels):
            for group in components(self.surface.faces, np.flatnonzero(labels == key)):
                used = np.unique([v for f in group for v in self.surface.faces[f]])
                self.panels.append(chooser(self.points[used].mean(axis=0), key))
                result[group] = len(self.panels) - 1
        self.face_panel = result

    def unfold(self):
        """Flat metric coordinates per face corner."""
        self.corners = [None] * len(self.surface.faces)
        for index, panel in enumerate(self.panels):
            group = np.flatnonzero(self.face_panel == index)
            faces = [self.surface.faces[f] for f in group]
            used, inverse = np.unique(np.concatenate(faces), return_inverse=True)
            local, start = [], 0
            for face in faces:
                local.append(inverse[start : start + len(face)])
                start += len(face)
            triangles = np.array([[f[0], f[k], f[k + 1]] for f in local for k in range(1, len(f) - 1)])
            points = self.shaped[used]
            flat = unwrap.conformal(points, triangles)
            reference = np.stack([points @ panel.right, points @ panel.up], axis=1)
            flat = unwrap.align(flat, reference)
            for f, corner in zip(group, local):
                self.corners[f] = flat[corner]

    # --- output -------------------------------------------------------------------

    def cloth_part(self) -> Part:
        """Splits vertices at panel borders."""
        table, vertex, uv, panel = {}, [], [], []
        triangles = []
        for f, face in enumerate(self.surface.faces):
            ids = []
            for v, corner in zip(face, self.corners[f]):
                key = (v, self.face_panel[f])
                if key not in table:
                    table[key] = len(vertex)
                    vertex.append(v)
                    uv.append(corner)
                    panel.append(self.face_panel[f])
                ids.append(table[key])
            triangles += [[ids[0], ids[k], ids[k + 1]] for k in range(1, len(ids) - 1)]
        normals = raster.vertex_normals(self.shaped, self.surface.triangles())
        vertex = np.array(vertex)
        return Part(
            self.shaped[vertex],
            self.surface.matrix[vertex],
            np.array(triangles),
            np.array(uv),
            np.array(panel),
            normals[vertex],
        )

    def lips(self, depth=0.014, thickness=0.0022) -> Part | None:
        """Folded-in edge along every opening, so cloth shows a thickness."""
        triangles = self.surface.triangles()
        normals = raster.vertex_normals(self.shaped, triangles)
        average = self.surface.laplacian()
        neighbours = [set() for _ in range(len(self.surface))]
        for a, b in self.surface.edges():
            neighbours[a].add(b)
            neighbours[b].add(a)
        corner_uv = {}
        for f, face in enumerate(self.surface.faces):
            for v, uv in zip(face, self.corners[f]):
                corner_uv.setdefault(v, (uv, self.face_panel[f]))
        points, matrix, uvs, panels, normal, result = [], [], [], [], [], []
        for loop in self.surface.border_loops():
            on_loop = set(loop)
            start = sum(len(p) for p in points)
            inward = []
            for v in loop:
                inner = [u for u in neighbours[v] if u not in on_loop] or [v]
                inward.append(self.shaped[inner].mean(axis=0) - self.shaped[v])
            inward = np.array(inward)
            inward /= np.maximum(np.linalg.norm(inward, axis=1, keepdims=True), 1e-9)
            n = len(loop)
            inward = (np.roll(inward, 1, axis=0) + inward * 2 + np.roll(inward, -1, axis=0)) / 4
            edge, out = self.shaped[loop], normals[loop]
            rows = [edge, edge - out * thickness, edge - out * thickness * 1.2 + inward * depth]
            facing = [out * 0.3 - inward, -inward, -out]
            for row, face_normal in zip(rows, facing):
                points.append(row)
                matrix.append(self.surface.matrix[loop])
                uvs.append(np.array([corner_uv[v][0] for v in loop]))
                panels.append(np.array([corner_uv[v][1] for v in loop]))
                length = np.maximum(np.linalg.norm(face_normal, axis=1, keepdims=True), 1e-9)
                normal.append(face_normal / length)
            for ring in range(2):
                for i in range(n):
                    j = (i + 1) % n
                    a, b = start + ring * n + i, start + ring * n + j
                    c, d = a + n, b + n
                    result += [[b, a, c], [b, c, d]]
        del average
        if not result:
            return None
        return Part(
            np.concatenate(points),
            cloth_stack(matrix),
            np.array(result),
            np.concatenate(uvs),
            np.concatenate(panels),
            np.concatenate(normal),
        )

    def bind(self, points):
        """Source matrix for loose points: blend of the closest shell points."""
        surface, tree = anchors(self.gender)
        gap, index = tree.query(points, k=4)
        weight = 1.0 / (gap + 0.004)
        weight /= weight.sum(axis=1, keepdims=True)
        sparse = mhdata_sparse()
        rows = np.repeat(np.arange(len(points)), 4)
        step = sparse.csr_matrix((weight.ravel(), (rows, index.ravel())), (len(points), len(surface)))
        return step @ surface.matrix

    def attach(self, points, triangles, uv, panel_name, bone=None):
        """Adds a loose part. uv in metres; it becomes its own panel."""
        points = np.asarray(points, dtype=float)
        self.panels.append(Panel(panel_name, (0, 1, 0), (0, 0, -1)))
        index = np.full(len(points), len(self.panels) - 1)
        part = Part(points, self.bind(points), np.asarray(triangles), np.asarray(uv, float), index)
        part.normals = raster.vertex_normals(points, part.triangles)
        self.extras.append(part)
        return part

    def finish(self) -> Part:
        """Everything merged; self.sheet maps metres to the texture."""
        parts = [self.cloth_part(), self.lips()] + self.extras
        parts = [p for p in parts if p is not None]
        offset, triangles = 0, []
        for part in parts:
            triangles.append(part.triangles + offset)
            offset += len(part.points)
        whole = Part(
            np.concatenate([p.points for p in parts]),
            cloth_stack([p.matrix for p in parts]),
            np.concatenate(triangles),
            np.concatenate([p.uv for p in parts]),
            np.concatenate([p.panel for p in parts]),
            np.concatenate([p.normals for p in parts]),
        )
        whole.solid = len(parts[0].triangles)
        sizes, lows = [], []
        for i in range(len(self.panels)):
            uv = whole.uv[whole.panel == i]
            lows.append(uv.min(axis=0))
            sizes.append(tuple(uv.max(axis=0) - uv.min(axis=0)))
        spots, side = unwrap.pack(sizes, 0.012)
        self.shift = np.array(spots) - np.array(lows)
        self.side = side
        whole.sheet = (whole.uv + self.shift[whole.panel]) / side
        self.whole = whole
        return whole


def cloth_stack(items):
    return mhdata_sparse().vstack(items).tocsr()


def mhdata_sparse():
    import scipy.sparse

    return scipy.sparse


def components(faces, members):
    """Groups of faces connected through shared vertices."""
    parent = {int(f): int(f) for f in members}

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    owner = {}
    for f in members:
        for k, v in enumerate(faces[f]):
            u = faces[f][(k + 1) % len(faces[f])]
            edge = (min(u, v), max(u, v))
            if edge in owner:
                parent[find(int(f))] = find(owner[edge])
            else:
                owner[edge] = int(f)
    groups = {}
    for f in members:
        groups.setdefault(find(int(f)), []).append(int(f))
    return list(groups.values())


__all__ = ["Garment", "Panel", "Part", "meshes", "skeleton"]
