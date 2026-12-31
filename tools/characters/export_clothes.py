"""Writes {gender}_clothes.glb and the detail map of every garment."""

import argparse
import pathlib
import time

import numpy as np

import bottoms
import cloth
import footwear
import glb
import meshes
import raster
import skeleton
import skin_parts
import tops
from export_bodies import ASSETS, rest_pose

BOTH = ("male", "female")
# name -> (builder, genders, near triangles, far triangles)
GARMENTS = {
    "tshirt": (tops.tshirt, BOTH, 5200, 900),
    "jeans": (bottoms.jeans, BOTH, 5200, 900),
    "longsleeve": (tops.longsleeve, BOTH, 5600, 950),
    "tank": (tops.tank, BOTH, 4200, 800),
    "shorts": (bottoms.shorts, BOTH, 4200, 800),
    "chinos": (bottoms.chinos, BOTH, 5000, 900),
    "sneakers": (footwear.sneakers, BOTH, 3800, 600),
}


def surface_of(g, body, whole, used, triangles):
    """glTF surface with body morphs carried over from the shell."""
    points = whole.points[used]
    matrix = whole.matrix[used]
    normals = whole.normals[used]
    gap, _ = cloth.body_field(g.gender).query(points)
    names = np.array([p.name for p in g.panels])[whole.panel[used]]
    colours = np.zeros((len(used), 4))
    colours[:, 0] = [1.0 if n.startswith(("sole", "third")) else 0.0 for n in names]
    colours[:, 1] = [1.0 if n.startswith("sleeve") else 0.0 for n in names]
    colours[:, 2] = [1.0 if n.startswith("front") else 0.5 if n == "back" else 0.0 for n in names]
    colours[:, 3] = np.clip(gap / 0.05, 0, 1)
    weights = skeleton.limit(np.asarray(matrix @ body.weights))
    morphs = {}
    everything = whole.triangles
    base_normals = raster.vertex_normals(whole.points, everything)
    for shape in skin_parts.BODY_SHAPES[g.gender]:
        moved = whole.points + whole.matrix @ body.shapes[shape]
        turned = raster.vertex_normals(moved, everything) - base_normals
        normal = whole.normals + turned
        normal /= np.linalg.norm(normal, axis=1, keepdims=True)
        morphs[shape] = (moved[used], normal[used])
    return {
        "points": points,
        "normals": normals,
        "uvs": whole.sheet[used],
        "uv2": whole.uv[used],
        "triangles": triangles,
        "material": "cloth",
        "coarse": True,
        "weights": weights,
        "colors": colours,
        "morphs": morphs,
    }


def level(whole, target):
    """Vertices and triangles of a reduced copy."""
    triangles = whole.triangles
    if len(triangles) > target:
        triangles = meshes.simplify(
            whole.points, whole.normals, whole.sheet, triangles, target, uv_weight=0.5, error=0.5
        )
    used, inverse = np.unique(triangles, return_inverse=True)
    return used, inverse.reshape(-1, 3)


def export(gender: str, only=None) -> None:
    skin = skin_parts.skin(gender)
    out = glb.Glb()
    index = out.skeleton(skeleton.NAMES, skeleton.BONES, rest_pose(skin.body), skin.body.bind)
    shapes = skin_parts.BODY_SHAPES[gender]
    folder = ASSETS / "clothes"
    folder.mkdir(parents=True, exist_ok=True)
    total = 0
    for name, (build, genders, near, far) in GARMENTS.items():
        if gender not in genders or (only and name not in only):
            continue
        start = time.time()
        g, canvas = build(gender)
        counts = []
        for i, target in enumerate((near, far)):
            used, triangles = level(g.whole, target)
            counts.append(len(used))
            surface = surface_of(g, skin.body, g.whole, used, triangles)
            out.mesh(f"{name}_{i}", [surface], index, shapes)
        path = folder / f"{gender}_{name}.png"
        canvas.image().save(path, optimize=True)
        total += path.stat().st_size
        print("  %s %s verts, map %d kB, %.1f s" % (name, counts, path.stat().st_size // 1024, time.time() - start))
    size = out.save(ASSETS / f"{gender}_clothes.glb")
    print(gender, "clothes %.1f MB, maps %.1f MB" % (size / 1e6, total / 1e6))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("genders", nargs="*", default=list(BOTH))
    for item in parser.parse_args().genders:
        export(item)


__all__ = ["pathlib"]
