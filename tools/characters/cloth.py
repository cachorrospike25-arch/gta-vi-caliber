"""Python side of cloth.c: distance grids around a body and cloth settling."""

import ctypes
import functools
import hashlib
import pathlib
import subprocess
import sys

import numpy as np

import mhdata
import raster

CELL = 0.006
BAND = 0.075
_LIB = None


class Settings(ctypes.Structure):
    _fields_ = [("steps", ctypes.c_int)] + [
        (name, ctypes.c_float)
        for name in (
            "dt",
            "gravity",
            "damping",
            "friction",
            "stretch",
            "compress",
            "bend",
            "bend_open",
            "speed_limit",
        )
    ]


def _library() -> ctypes.CDLL:
    global _LIB
    if _LIB is None:
        source = pathlib.Path(__file__).with_name("cloth.c")
        built = mhdata.CACHE / "cloth.so"
        if not built.exists() or built.stat().st_mtime < source.stat().st_mtime:
            command = ["gcc", "-O3", "-march=native", "-ffast-math", "-shared", "-fPIC"]
            subprocess.run([*command, "-o", str(built), str(source), "-lm"], check=True)
        _LIB = ctypes.CDLL(str(built))
    return _LIB


def _f(array):
    return np.ascontiguousarray(array, dtype=np.float32)


def _p(array):
    return array.ctypes.data_as(ctypes.c_void_p)


class Field:
    """Signed distance to a closed-ish surface on a regular grid."""

    def __init__(self, points, triangles, cell=CELL, band=BAND):
        points = _f(points)
        triangles = np.ascontiguousarray(triangles, dtype=np.int32)
        self.cell = cell
        self.origin = _f(points[triangles].reshape(-1, 3).min(axis=0) - band)
        top = points[triangles].reshape(-1, 3).max(axis=0) + band
        self.dims = np.ceil((top - self.origin) / cell).astype(np.int32) + 1
        key = hashlib.sha1(points.tobytes() + triangles.tobytes() + repr((cell, band)).encode())
        path = mhdata.CACHE / ("sdf_%s.npy" % key.hexdigest()[:16])
        if path.exists():
            self.grid = np.load(path)
            return
        normals = _f(raster.vertex_normals(points.astype(float), triangles))
        shape = tuple(int(n) for n in self.dims[::-1])
        self.grid = np.full(shape, band, dtype=np.float32)
        _library().sdf(
            _p(points),
            _p(normals),
            _p(triangles),
            len(triangles),
            _p(self.origin),
            ctypes.c_float(cell),
            _p(self.dims),
            ctypes.c_float(band),
            _p(self.grid),
        )
        np.save(path, self.grid)

    def query(self, points):
        """(distance, outward normal) at points."""
        points = _f(points)
        distance = np.zeros(len(points), dtype=np.float32)
        normal = np.zeros((len(points), 3), dtype=np.float32)
        _library().sample_many(
            _p(self.grid),
            _p(self.origin),
            ctypes.c_float(self.cell),
            _p(self.dims),
            _p(points),
            len(points),
            _p(distance),
            _p(normal),
        )
        return distance.astype(float), normal.astype(float)

    def push_out(self, points, margin, rounds=3):
        """Moves points until they are at least `margin` from the surface."""
        points = np.array(points, dtype=float)
        for _ in range(rounds):
            distance, normal = self.query(points)
            points += normal * np.maximum(margin - distance, 0.0)[:, None]
        return points


@functools.lru_cache(maxsize=4)
def body_field(gender: str) -> Field:
    """Bare body; the surface every garment is draped on."""
    import skin_parts

    skin = skin_parts.skin(gender)
    return Field(skin.points, skin.triangles)


def links_of(triangles, count):
    """Cloth edges and the bending links across them (vertex pairs)."""
    edges = np.concatenate([triangles[:, [0, 1]], triangles[:, [1, 2]], triangles[:, [2, 0]]])
    opposite = np.concatenate([triangles[:, 2], triangles[:, 0], triangles[:, 1]])
    ordered = np.sort(edges, axis=1)
    key = ordered[:, 0].astype(np.int64) * count + ordered[:, 1]
    order = np.argsort(key, kind="stable")
    key, ordered, opposite = key[order], ordered[order], opposite[order]
    first = np.concatenate([[True], key[1:] != key[:-1]])
    springs = ordered[first]
    twin = np.flatnonzero(~first)
    bends = np.stack([opposite[twin - 1], opposite[twin]], axis=1)
    return springs, bends


# (steps, dt, gravity, damping, friction, stretch, compress, bend, bend_open)
JERSEY = dict(stretch=0.0, compress=1.5e-6, bend=1.2e-6)
DENIM = dict(stretch=0.0, compress=6e-7, bend=3e-7)
SILK = dict(stretch=0.0, compress=3e-6, bend=5e-6)


def stiffeners(rest_points, reach=0.045, each=3, seed=5):
    """Random pairs about `reach` apart; they stop wrinkles smaller than that."""
    sys.path.insert(0, str(mhdata.CACHE.parent / "pylib"))
    from scipy.spatial import cKDTree

    random = np.random.RandomState(seed)
    count = len(rest_points)
    tree = cKDTree(rest_points)
    pairs = []
    for _ in range(each):
        direction = random.normal(size=(count, 3))
        direction /= np.linalg.norm(direction, axis=1, keepdims=True)
        aim = rest_points + direction * reach
        gap, other = tree.query(aim)
        good = gap < reach * 0.6
        pairs.append(np.stack([np.arange(count)[good], other[good]], axis=1))
    pairs = np.concatenate(pairs)
    return pairs[pairs[:, 0] != pairs[:, 1]]


def settle(
    points,
    triangles,
    rest_points,
    field,
    margin=0.004,
    ease=(1.0, 1.0),
    reach=0.045,
    pull=None,
    pinned=None,
    coarse=None,
    steps=600,
    dt=1 / 500,
    gravity=3.0,
    damping=3.0,
    friction=0.3,
    stretch=0.0,
    compress=1.5e-6,
    bend=1.2e-6,
    bend_open=-1.0,
    seed=3,
):
    """Drapes a cloth over a field. rest_points define the cut of the cloth.

    ease: extra fabric (around the body, along the height).
    coarse: triangles of the parent level (same first vertices); their edges
    become long links that stop the fine mesh from sagging.
    """
    count = len(points)
    springs, bends = links_of(np.asarray(triangles), count)
    if coarse is not None:
        wide, wide_bends = links_of(np.asarray(coarse), count)
        springs = np.concatenate([springs, wide])
        bends = np.concatenate([bends, wide_bends])
    random = np.random.RandomState(seed)
    springs = springs[random.permutation(len(springs))]
    bends = bends[random.permutation(len(bends))]
    if reach:
        bends = np.concatenate([bends, stiffeners(rest_points, reach)])
    links = np.ascontiguousarray(np.concatenate([springs, bends]), dtype=np.int32)
    around = np.broadcast_to(np.asarray(ease[0], dtype=float), (count,))
    down = np.broadcast_to(np.asarray(ease[1], dtype=float), (count,))
    gap = rest_points[links[:, 0]] - rest_points[links[:, 1]]
    flat = np.linalg.norm(gap[:, [0, 2]], axis=1) * around[links].mean(axis=1)
    rest = _f(np.hypot(flat, gap[:, 1] * down[links].mean(axis=1)))
    position = _f(np.array(points))
    mass = np.ones(count) if pinned is None else np.where(pinned, 0.0, 1.0)
    mass, target = _f(mass), _f(np.array(points))
    pull = _f(np.zeros(count) if pull is None else np.broadcast_to(pull, (count,)))
    margins = _f(np.broadcast_to(np.asarray(margin, dtype=float), (count,)))
    settings = Settings(
        steps, dt, gravity, damping, friction, stretch, compress, bend, bend_open, 1.5
    )
    _library().simulate(
        _p(position),
        _p(mass),
        count,
        _p(links),
        _p(rest),
        len(springs),
        len(links),
        _p(target),
        _p(pull),
        _p(margins),
        _p(field.grid),
        _p(field.origin),
        ctypes.c_float(field.cell),
        _p(field.dims),
        ctypes.byref(settings),
    )
    return position.astype(float)


def polish(points, laplacian, rounds=6, border=None):
    """Low-pass filter that keeps volume (Taubin)."""
    for _ in range(rounds):
        for strength in (0.5, -0.53):
            step = (laplacian @ points - points) * strength
            if border is not None:
                step[border] = 0.0
            points = points + step
    return points
