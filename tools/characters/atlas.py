"""UV layout of the head: an upright face with most of the texels.

MakeHuman packs the head sideways into a corner of the body sheet. Here it is
turned upright, stretched so eyes, nose and mouth get about 60% of the width,
and joined by a strip for the neck and neckline.
"""

import sys

import numpy as np

import mhdata
import meshes
import raster

sys.path.insert(0, str(mhdata.CACHE.parent / "pylib"))
from scipy.interpolate import PchipInterpolator  # noqa: E402

STRIP = 0.13
_ACROSS = PchipInterpolator([0.148, 0.385, 0.595, 0.82], [0.004, 0.2, 0.8, 0.996])
_DOWN = PchipInterpolator([0.64, 0.79, 0.955, 0.996], [0.996, 0.80, 0.22, 0.150])


def _in(uv, low, high):
    centre = uv.mean(axis=1)
    return np.all((centre > low) & (centre < high), axis=1)


def head_mesh(skin, face_mask) -> meshes.Mesh:
    quads, uv_quads = skin.quads[face_mask], skin.uv_quads[face_mask]
    corners = mhdata.base().uvs[uv_quads]
    result = np.zeros_like(corners)
    is_mouth = _in(corners, (0.755, 0.0), (0.926, 0.138))
    is_socket = _in(corners, (0.0, 0.54), (0.155, 0.64))
    is_head = _in(corners, (0.638, 0.146), (1.0, 0.82)) & ~is_mouth
    is_neck = ~(is_mouth | is_socket | is_head)
    # Face and skull.
    head = corners[is_head]
    result[is_head, :, 0] = 1.0 - _ACROSS(np.clip(head[..., 1], 0.148, 0.82))
    result[is_head, :, 1] = _DOWN(np.clip(head[..., 0], 0.64, 0.996))
    # Mouth cavity and eye sockets sit in blank corners.
    result[is_mouth] = (corners[is_mouth] - (0.755, 0.0)) * (0.35, 0.22) + (0.005, 0.140)
    result[is_socket] = (corners[is_socket] - (0.0, 0.54)) * (0.35, 0.3) + (0.94, 0.140)
    # Neck: unrolled around the spine, seam at the back.
    points = skin.points[quads[is_neck]]
    centre = skin.body.pivots["neck"]
    angle = np.arctan2(points[..., 0] - centre[0], -(points[..., 2] - centre[2] - 0.004))
    wrapped = np.ptp(angle, axis=1) > np.pi
    angle[wrapped] = np.where(angle[wrapped] < 0, angle[wrapped] + 2 * np.pi, angle[wrapped])
    height = skin.region.neck[quads[is_neck]]
    low, high = height.min(), height.max()
    result[is_neck, :, 0] = 0.5 + angle / (2 * np.pi) * 0.92
    result[is_neck, :, 1] = 0.004 + (height - low) / (high - low) * (STRIP - 0.008)
    flat = result.reshape(-1, 2)
    corner = quads.reshape(-1)
    key = np.concatenate([corner[:, None], np.round(flat * 65536).astype(np.int64)], axis=1)
    pairs, first, inverse = np.unique(key, axis=0, return_index=True, return_inverse=True)
    index = inverse.reshape(-1, 4)
    return meshes.Mesh(pairs[:, 0], flat[first], raster.triangulate(index))
