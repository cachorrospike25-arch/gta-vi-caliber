"""Flat patterns: conformal unwrapping of panels and packing into a sheet."""

import sys

import numpy as np

import mhdata

sys.path.insert(0, str(mhdata.CACHE.parent / "pylib"))
import scipy.sparse as sparse  # noqa: E402
import scipy.sparse.linalg as solvers  # noqa: E402


def conformal(points, triangles):
    """Least squares conformal map in metres (area of the sheet = 3D area)."""
    count = len(points)
    a, b, c = (points[triangles[:, i]] for i in range(3))
    area = np.linalg.norm(np.cross(b - a, c - a), axis=1)
    fine = (area > 1e-9) & (np.linalg.norm(b - a, axis=1) > 1e-6)
    triangles, a, b, c = triangles[fine], a[fine], b[fine], c[fine]
    x_axis = b - a
    base = np.linalg.norm(x_axis, axis=1)
    x_axis = x_axis / base[:, None]
    normal = np.cross(x_axis, c - a)
    double_area = np.maximum(np.linalg.norm(normal, axis=1) * base, 1e-14)
    y_axis = np.cross(normal / np.maximum(np.linalg.norm(normal, axis=1), 1e-14)[:, None], x_axis)
    cx, cy = ((c - a) * x_axis).sum(axis=1), ((c - a) * y_axis).sum(axis=1)
    zero = np.zeros(len(triangles))
    px = np.stack([zero, base, cx], axis=1)
    py = np.stack([zero, zero, cy], axis=1)
    scale = 1.0 / np.sqrt(double_area)
    rows, columns, real, imaginary = [], [], [], []
    for i in range(3):
        j, k = (i + 1) % 3, (i + 2) % 3
        rows.append(np.arange(len(triangles)))
        columns.append(triangles[:, i])
        real.append((px[:, k] - px[:, j]) * scale)
        imaginary.append((py[:, k] - py[:, j]) * scale)
    rows, columns = np.concatenate(rows), np.concatenate(columns)
    shape = (len(triangles), count)
    re = sparse.csr_matrix((np.concatenate(real), (rows, columns)), shape)
    im = sparse.csr_matrix((np.concatenate(imaginary), (rows, columns)), shape)
    system = sparse.bmat([[re, -im], [im, re]]).tocsc()
    # Pin the two points that are furthest apart along the main axis.
    centred = points - points.mean(axis=0)
    axis = np.linalg.svd(centred, full_matrices=False)[2][0]
    along = centred @ axis
    first, second = int(along.argmin()), int(along.argmax())
    pins = np.array([first, second, first + count, second + count])
    span = np.linalg.norm(points[second] - points[first])
    values = np.array([0.0, 0.0, 0.0, span])
    free = np.setdiff1d(np.arange(count * 2), pins)
    right = -system[:, pins] @ values
    matrix = system[:, free]
    # A trace of damping keeps vertices without any proper triangle finite.
    normal_matrix = (matrix.T @ matrix + sparse.identity(len(free)) * 1e-7).tocsc()
    solution = solvers.spsolve(normal_matrix, matrix.T @ right)
    flat = np.zeros(count * 2)
    flat[free] = solution
    flat[pins] = values
    uv = np.stack([flat[:count], flat[count:]], axis=1)
    return uv * np.sqrt(double_area.sum() / max(abs(signed_area(uv, triangles)) * 2, 1e-12))


def signed_area(uv, triangles):
    a, b, c = (uv[triangles[:, i]] for i in range(3))
    return 0.5 * ((b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (c[:, 0] - a[:, 0])).sum()


def align(uv, reference):
    """Rotates and shifts a sheet to fit reference coordinates (no mirror)."""
    centre, aim = uv.mean(axis=0), reference.mean(axis=0)
    a, b = uv - centre, reference - aim
    angle = np.arctan2((a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]).sum(), (a * b).sum())
    c, s = np.cos(angle), np.sin(angle)
    return a @ np.array([[c, s], [-s, c]]) + aim


def pack(sizes, gap):
    """Places rectangles (w, h) in the smallest square found.

    Returns (positions of the lower left corners, side of the square)."""
    order = sorted(range(len(sizes)), key=lambda i: -sizes[i][1])
    area = sum((w + gap) * (h + gap) for w, h in sizes)
    side = max(np.sqrt(area), max(max(s) for s in sizes) + 2 * gap)
    while True:
        placed = _skyline([sizes[i] for i in order], side, gap)
        if placed is not None:
            positions = [None] * len(sizes)
            for i, position in zip(order, placed):
                positions[i] = position
            return positions, side
        side *= 1.02


def _skyline(sizes, side, gap):
    profile = [(0.0, side, 0.0)]  # (x, width, height)
    result = []
    for w, h in sizes:
        w, h = w + gap, h + gap
        best = None
        for i, (x, _, _) in enumerate(profile):
            if x + w > side + 1e-9:
                continue
            top, covered, k = 0.0, 0.0, i
            while covered < w - 1e-9:
                top = max(top, profile[k][2])
                covered += profile[k][1]
                k += 1
            if top + h <= side + 1e-9 and (best is None or top < best[0]):
                best = (top, x)
        if best is None:
            return None
        top, x = best
        result.append((x + gap * 0.5, top + gap * 0.5))
        updated = []
        for px, pw, ph in profile:
            left, right = px, px + pw
            if right <= x + 1e-9 or left >= x + w - 1e-9:
                updated.append((px, pw, ph))
                continue
            if left < x:
                updated.append((left, x - left, ph))
            if right > x + w:
                updated.append((x + w, right - x - w, ph))
        updated.append((x, w, top + h))
        profile = sorted(updated)
    return result
