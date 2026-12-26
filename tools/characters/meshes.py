"""Mesh plumbing: corner splitting, normals, levels of detail."""

import ctypes
import glob
import sys

import numpy as np

import mhdata
import raster

sys.path.insert(0, str(mhdata.CACHE.parent / "pylib"))
import meshoptimizer  # noqa: E402  (MIT, pip install meshoptimizer)


class Mesh:
    """Render vertices that remember which source vertex they came from.

    source: index into the full position arrays. uvs: per render vertex.
    """

    def __init__(self, source, uvs, triangles):
        self.source = np.asarray(source)
        self.uvs = np.asarray(uvs, dtype=float)
        self.triangles = np.asarray(triangles)

    def subset(self, triangles):
        used, inverse = np.unique(triangles, return_inverse=True)
        return Mesh(self.source[used], self.uvs[used], inverse.reshape(-1, 3)), used


def split_corners(quads, uv_quads, uvs) -> Mesh:
    """One render vertex for every distinct (position, uv) pair."""
    corners = np.stack([quads.reshape(-1), uv_quads.reshape(-1)], axis=1)
    pairs, inverse = np.unique(corners, axis=0, return_inverse=True)
    index = inverse.reshape(-1, 4)
    return Mesh(pairs[:, 0], uvs[pairs[:, 1]], raster.triangulate(index))


def _simplifier():
    """The C entry point; the package's own wrapper misses its signature."""
    folder = meshoptimizer.__path__[0]
    library = ctypes.CDLL(glob.glob(folder + "/_meshoptimizer*")[0])
    call = library.meshopt_simplifyWithAttributes
    size, pointer = ctypes.c_size_t, ctypes.c_void_p
    call.restype = size
    call.argtypes = [pointer, pointer, size, pointer, size, size, pointer, size, pointer, size]
    call.argtypes += [pointer, size, ctypes.c_float, ctypes.c_uint, pointer]
    return call


def simplify(points, normals, uvs, triangles, target, lock=None, uv_weight=0.3, error=0.2):
    """Index buffer with about `target` triangles, reusing existing vertices."""
    points = np.ascontiguousarray(points, dtype=np.float32)
    attributes = np.concatenate([normals * 0.6, uvs * uv_weight], axis=1)
    attributes = np.ascontiguousarray(attributes, dtype=np.float32)
    source = np.ascontiguousarray(triangles.reshape(-1), dtype=np.uint32)
    out = np.zeros(len(source), dtype=np.uint32)
    weights = np.ones(attributes.shape[1], dtype=np.float32)
    locks = None if lock is None else np.ascontiguousarray(lock, dtype=np.uint8).ctypes.data
    count = _simplifier()(
        out.ctypes.data,
        source.ctypes.data,
        len(source),
        points.ctypes.data,
        len(points),
        12,
        attributes.ctypes.data,
        attributes.shape[1] * 4,
        weights.ctypes.data,
        len(weights),
        locks,
        int(target) * 3,
        error,
        0,
        None,
    )
    return out[:count].reshape(-1, 3).astype(np.int64)


def full_normals(points: np.ndarray, triangles: np.ndarray) -> np.ndarray:
    return raster.vertex_normals(points, triangles)
