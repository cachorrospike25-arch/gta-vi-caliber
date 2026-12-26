"""Python side of raster.c: previews of meshes and baking into UV space."""

import ctypes
import pathlib
import subprocess

import numpy as np
from PIL import Image

import mhdata

_LIB = None


def _library() -> ctypes.CDLL:
    global _LIB
    if _LIB is None:
        source = pathlib.Path(__file__).with_name("raster.c")
        built = mhdata.CACHE / "raster.so"
        if not built.exists() or built.stat().st_mtime < source.stat().st_mtime:
            command = ["gcc", "-O3", "-march=native", "-ffast-math", "-shared", "-fPIC"]
            subprocess.run([*command, "-o", str(built), str(source), "-lm"], check=True)
        _LIB = ctypes.CDLL(str(built))
    return _LIB


def raster(width, height, triangles, screen, attributes, inverse_w=None):
    """Returns (attribute image, depth image, triangle ids)."""
    triangles = np.ascontiguousarray(triangles, dtype=np.int32)
    screen = np.ascontiguousarray(screen, dtype=np.float32)
    attributes = np.ascontiguousarray(attributes, dtype=np.float32)
    channels = attributes.shape[1]
    depth = np.full((height, width), 1e30, dtype=np.float32)
    out = np.zeros((height, width, channels), dtype=np.float32)
    ids = np.full((height, width), -1, dtype=np.int32)

    def pointer(array, kind):
        return array.ctypes.data_as(ctypes.POINTER(kind))

    w_pointer = None
    if inverse_w is not None:
        inverse_w = np.ascontiguousarray(inverse_w, dtype=np.float32)
        w_pointer = pointer(inverse_w, ctypes.c_float)
    _library().raster(
        width,
        height,
        len(triangles),
        pointer(triangles, ctypes.c_int),
        pointer(screen, ctypes.c_float),
        w_pointer,
        channels,
        pointer(attributes, ctypes.c_float),
        pointer(depth, ctypes.c_float),
        pointer(out, ctypes.c_float),
        pointer(ids, ctypes.c_int),
    )
    return out, depth, ids


def triangulate(quads: np.ndarray) -> np.ndarray:
    """Quads (n, 4) to triangles (2n, 3), same winding."""
    return np.concatenate([quads[:, [0, 1, 2]], quads[:, [0, 2, 3]]])


def vertex_normals(points: np.ndarray, triangles: np.ndarray) -> np.ndarray:
    corners = points[triangles]
    face = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
    normals = np.zeros_like(points)
    for i in range(3):
        np.add.at(normals, triangles[:, i], face)
    return normals / np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-12)


def bake_uv(size, triangles, uv_triangles, uvs, attributes):
    """Per-corner attributes rasterised over UV space (v up)."""
    corners = uvs[uv_triangles].reshape(-1, 2)
    screen = np.zeros((len(corners), 3))
    screen[:, 0] = corners[:, 0] * size
    screen[:, 1] = (1.0 - corners[:, 1]) * size
    index = np.arange(len(corners)).reshape(-1, 3)
    return raster(size, size, index, screen, attributes[triangles].reshape(len(corners), -1))


def view_matrix(eye, look):
    forward = np.asarray(look, float) - np.asarray(eye, float)
    forward /= np.linalg.norm(forward)
    right = np.cross(forward, [0.0, 1.0, 0.0])
    right /= np.linalg.norm(right)
    up = np.cross(right, forward)
    return np.stack([right, up, forward])


def render(parts, eye, look, size=(640, 800), fov=30.0, samples=2, background=(0.86, 0.87, 0.89)):
    """parts: list of (points, triangles, colour or per-vertex colours[, two_sided])."""
    width, height = size[0] * samples, size[1] * samples
    basis = view_matrix(eye, look)
    focal = 0.5 * height / np.tan(np.radians(fov) * 0.5)
    points, triangles, attributes = [], [], []
    offset = 0
    for part in parts:
        mesh, tris, colour = part[0], np.asarray(part[1]), np.asarray(part[2], dtype=float)
        if colour.ndim == 1:
            colour = np.repeat(colour[None, :3], len(mesh), axis=0)
        points.append(mesh)
        triangles.append(tris + offset)
        attributes.append(np.concatenate([colour, vertex_normals(mesh, tris), mesh], axis=1))
        offset += len(mesh)
    points = np.concatenate(points)
    camera = (points - np.asarray(eye, float)) @ basis.T
    depth = np.maximum(camera[:, 2], 1e-3)
    screen = np.stack(
        [width * 0.5 + camera[:, 0] / depth * focal, height * 0.5 - camera[:, 1] / depth * focal, depth],
        axis=1,
    )
    image, _, ids = raster(
        width, height, np.concatenate(triangles), screen, np.concatenate(attributes), 1.0 / depth
    )
    normal = image[..., 3:6]
    normal = normal / np.maximum(np.linalg.norm(normal, axis=2, keepdims=True), 1e-9)
    to_eye = np.asarray(eye, float) - image[..., 6:9]
    to_eye /= np.maximum(np.linalg.norm(to_eye, axis=2, keepdims=True), 1e-9)
    facing = (normal * to_eye).sum(axis=2, keepdims=True)
    normal = np.where(facing < 0, -normal, normal)
    lit = np.zeros(image.shape[:2] + (1,))
    for direction, power in ((basis[0] * -0.6 + basis[1] * 0.7 - basis[2] * 0.7, 0.85), (basis[0] * 0.9 + basis[1] * 0.1 - basis[2] * 0.4, 0.3)):
        direction = direction / np.linalg.norm(direction)
        half = direction + to_eye
        half /= np.linalg.norm(half, axis=2, keepdims=True)
        lit += np.maximum((normal * direction).sum(axis=2, keepdims=True), 0) * power
        lit += np.maximum((normal * half).sum(axis=2, keepdims=True), 0) ** 30 * 0.12 * power
    ambient = 0.28 + 0.12 * normal[..., 1:2]
    colour = image[..., :3] * (lit + ambient)
    colour = np.where(ids[..., None] >= 0, colour, np.asarray(background))
    colour = colour.reshape(size[1], samples, size[0], samples, 3).mean(axis=(1, 3))
    return Image.fromarray((np.clip(colour, 0, 1) ** (1 / 1.6) * 255).astype(np.uint8))


def sheet(images, columns):
    """Contact sheet."""
    width, height = images[0].size
    rows = (len(images) + columns - 1) // columns
    result = Image.new("RGB", (width * columns, height * rows))
    for i, image in enumerate(images):
        result.paste(image, (i % columns * width, i // columns * height))
    return result
