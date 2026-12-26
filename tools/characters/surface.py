"""Garment surfaces as linear operators over the MakeHuman helper mesh.

A Surface is a polygon mesh whose vertices are weighted sums of source
vertices (`matrix`, sparse). Subdividing and cutting only change the matrix,
so positions, morphs, skin weights and region values all follow for free.
"""

import sys

import numpy as np

import mhdata

sys.path.insert(0, str(mhdata.CACHE.parent / "pylib"))
import scipy.sparse as sparse  # noqa: E402  (BSD, pip install scipy)


class Surface:
    def __init__(self, matrix, faces):
        self.matrix = matrix.tocsr()
        self.faces = faces  # list of vertex index lists
        self.parents = list(range(len(faces)))  # face before the last cut

    @classmethod
    def from_quads(cls, quads, count):
        used, inverse = np.unique(quads, return_inverse=True)
        matrix = sparse.csr_matrix((np.ones(len(used)), (np.arange(len(used)), used)), (len(used), count))
        return cls(matrix, [list(f) for f in inverse.reshape(-1, 4)])

    def __len__(self):
        return self.matrix.shape[0]

    def apply(self, values):
        return self.matrix @ values

    def keep(self, face_mask):
        """Only the faces where the mask is true."""
        faces = [f for f, keep in zip(self.faces, face_mask) if keep]
        return Surface(self.matrix, faces).compact()

    def compact(self):
        used = np.unique([v for f in self.faces for v in f])
        remap = np.full(len(self), -1)
        remap[used] = np.arange(len(used))
        return Surface(self.matrix[used], [[int(remap[v]) for v in f] for f in self.faces])

    def edges(self):
        """edge -> list of (face, position in face)."""
        table = {}
        for i, face in enumerate(self.faces):
            for k, a in enumerate(face):
                b = face[(k + 1) % len(face)]
                table.setdefault((min(a, b), max(a, b)), []).append((i, k))
        return table

    def subdivide(self):
        """One Catmull-Clark step; borders become smooth curves."""
        count = len(self)
        edges = self.edges()
        rows, columns, values = [], [], []

        def put(row, items):
            for column, value in items:
                rows.append(row)
                columns.append(column)
                values.append(value)

        face_start = count
        edge_start = count + len(self.faces)
        edge_id = {}
        neighbours = [[] for _ in range(count)]
        border = [[] for _ in range(count)]
        faces_of = [[] for _ in range(count)]
        for i, face in enumerate(self.faces):
            put(face_start + i, [(v, 1.0 / len(face)) for v in face])
            for v in face:
                faces_of[v].append(i)
        for n, (edge, users) in enumerate(edges.items()):
            a, b = edge
            edge_id[edge] = edge_start + n
            neighbours[a].append(b)
            neighbours[b].append(a)
            if len(users) == 1:
                border[a].append(b)
                border[b].append(a)
                put(edge_start + n, [(a, 0.5), (b, 0.5)])
            else:
                put(edge_start + n, [(a, 0.25), (b, 0.25)])
                for face_index, _ in users:
                    face = self.faces[face_index]
                    put(edge_start + n, [(v, 0.25 / len(face)) for v in face])
        for v in range(count):
            if len(border[v]) == 2:
                put(v, [(v, 0.75), (border[v][0], 0.125), (border[v][1], 0.125)])
            elif border[v] or not faces_of[v]:
                put(v, [(v, 1.0)])
            else:
                n = len(neighbours[v])
                put(v, [(v, (n - 2.0) / n)])
                put(v, [(u, 1.0 / (n * n)) for u in neighbours[v]])
                for face_index in faces_of[v]:
                    face = self.faces[face_index]
                    put(v, [(u, 1.0 / (n * n * len(face))) for u in face])
        size = edge_start + len(edges)
        step = sparse.csr_matrix((values, (rows, columns)), (size, count))
        faces = []
        for i, face in enumerate(self.faces):
            for k, v in enumerate(face):
                before, after = face[k - 1], face[(k + 1) % len(face)]
                first = edge_id[(min(v, after), max(v, after))]
                last = edge_id[(min(v, before), max(v, before))]
                faces.append([v, first, face_start + i, last])
        return Surface(step @ self.matrix, faces)

    def slice(self, values, snap=0.18):
        """Splits faces along the zero line of a vertex field.

        Vertices close to the line are moved onto it instead of leaving
        slivers. Returns (surface, values on the new vertices, face sides)
        with sides True where the field is positive."""
        values = np.asarray(values, dtype=float).copy()
        inside = values > 0
        rows, columns, data = [], [], []
        move = {}
        for a, b in self.edges():
            if inside[a] == inside[b]:
                continue
            t = values[a] / (values[a] - values[b])
            for near, far, share in ((a, b, t), (b, a, 1.0 - t)):
                if share < snap and (near not in move or move[near][1] > share):
                    move[near] = (far, share)
        for v in range(len(self)):
            if v in move:
                far, share = move[v]
                rows += [v, v]
                columns += [v, far]
                data += [1.0 - share, share]
                values[v] = 0.0
            else:
                rows.append(v)
                columns.append(v)
                data.append(1.0)
        extra = {}
        size = len(self)
        faces, sides, parents = [], [], []
        for index, face in enumerate(self.faces):
            signs = [np.sign(values[v]) for v in face]
            if min(signs) >= 0 or max(signs) <= 0:
                faces.append(list(face))
                sides.append(max(signs) > 0)
                parents.append(index)
                continue
            above, below = [], []
            for k, a in enumerate(face):
                b = face[(k + 1) % len(face)]
                if values[a] >= 0:
                    above.append(a)
                if values[a] <= 0:
                    below.append(a)
                if values[a] * values[b] < 0:
                    key = (min(a, b), max(a, b))
                    if key not in extra:
                        t = values[key[0]] / (values[key[0]] - values[key[1]])
                        rows += [size, size]
                        columns += list(key)
                        data += [1.0 - t, t]
                        extra[key] = size
                        size += 1
                    above.append(extra[key])
                    below.append(extra[key])
            for polygon, side in ((above, True), (below, False)):
                if len(polygon) >= 3:
                    faces.append(polygon)
                    sides.append(side)
                    parents.append(index)
        step = sparse.csr_matrix((data, (rows, columns)), (size, len(self)))
        values = np.concatenate([values, np.zeros(size - len(self))])
        result = Surface(step @ self.matrix, faces)
        result.parents = parents
        return result, values, np.array(sides)

    def cut(self, values, snap=0.18):
        """Keeps the part where values > 0, with a clean edge at zero."""
        result, values, sides = self.slice(values, snap)
        faces = [f for f, keep in zip(result.faces, sides) if keep]
        parents = [p for p, keep in zip(result.parents, sides) if keep]
        used = np.unique([v for f in faces for v in f])
        kept = Surface(result.matrix, faces).compact()
        kept.parents = parents
        return kept, values[used]

    def triangles(self):
        result = []
        for face in self.faces:
            for k in range(1, len(face) - 1):
                result.append([face[0], face[k], face[k + 1]])
        return np.array(result)

    def border_loops(self):
        """Closed vertex loops along open edges, following face winding."""
        following = {}
        for (a, b), users in self.edges().items():
            if len(users) == 1:
                face, k = users[0]
                start = self.faces[face][k]
                following.setdefault(start, []).append(b if start == a else a)
        loops = []
        while following:
            start = next(iter(following))
            loop = [start]
            current = following[start].pop()
            if not following[start]:
                del following[start]
            while current != start and current in following:
                loop.append(current)
                after = following[current].pop()
                if not following[current]:
                    del following[current]
                current = after
            loops.append(loop)
        return loops

    def corner_table(self):
        """Triangles as indices into the flat list of face corners."""
        result, start = [], 0
        for face in self.faces:
            for k in range(1, len(face) - 1):
                result.append([start, start + k, start + k + 1])
            start += len(face)
        return np.array(result)

    def subdivide_corners(self, values):
        """Per-corner values (list of arrays per face) for subdivide()."""
        result = []
        for face in values:
            face = np.asarray(face, dtype=float)
            centre = face.mean(axis=0)
            for k in range(len(face)):
                after = (face[k] + face[(k + 1) % len(face)]) * 0.5
                before = (face[k] + face[k - 1]) * 0.5
                result.append(np.stack([face[k], after, centre, before]))
        return result

    def laplacian(self):
        """Row-normalised neighbour average, borders only along the border."""
        count = len(self)
        neighbours = [set() for _ in range(count)]
        border = [set() for _ in range(count)]
        for (a, b), users in self.edges().items():
            neighbours[a].add(b)
            neighbours[b].add(a)
            if len(users) == 1:
                border[a].add(b)
                border[b].add(a)
        rows, columns, values = [], [], []
        for v in range(count):
            use = border[v] or neighbours[v] or {v}
            for u in use:
                rows.append(v)
                columns.append(u)
                values.append(1.0 / len(use))
        return sparse.csr_matrix((values, (rows, columns)), (count, count))
