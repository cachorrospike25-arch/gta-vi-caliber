"""Writes male_body.glb and female_body.glb (skeleton, skin, faces)."""

import argparse
import pathlib

import numpy as np

import glb
import meshes
import pose
import skeleton
import skin_parts

ASSETS = pathlib.Path(__file__).resolve().parents[2] / "game" / "characters" / "assets"
HEAD_TRIANGLES = 1500
# Triangles of the near and the reduced version.
PIECES = {
    "hands": (2600, 520),
    "forearms": (3300, 700),
    "arms": (4200, 900),
    "torso": (6400, 1700),
    "shins": (1400, 260),
    "legs": (2400, 460),
    "feet": (1700, 300),
}


def rest_pose(body):
    """Relaxed standing pose, used as the skeleton's rest."""
    return pose.Rig(body.pivots, body.bind).solve(pose.Pose())


def decimated(skin, mesh, target, uv_weight=0.3):
    points = skin.points[mesh.source]
    triangles = meshes.simplify(
        points, skin.normals[mesh.source], mesh.uvs, mesh.triangles, target, uv_weight=uv_weight
    )
    return mesh.subset(triangles)


def export(gender: str) -> None:
    skin = skin_parts.skin(gender)
    out = glb.Glb()
    index = out.skeleton(skeleton.NAMES, skeleton.BONES, rest_pose(skin.body), skin.body.bind)
    head = skin.head_mesh()
    eyes, colours = skin.eye_mesh()
    lashes = skin.lash_mesh()
    shapes = skin_parts.HEAD_SHAPES
    surfaces = [
        skin.surface(head, "skin", shapes, skin.neck_colors(head)),
        skin.surface(eyes, "eyes", shapes, colours),
        skin.surface(lashes, "lashes", shapes),
    ]
    out.mesh("head_0", surfaces, index, shapes)
    small, _ = decimated(skin, head, HEAD_TRIANGLES, 0.6)
    shapes = skin_parts.FAR_HEAD_SHAPES
    surfaces = [skin.surface(small, "skin", shapes, skin.neck_colors(small)), skin.surface(eyes, "eyes", shapes, colours)]
    out.mesh("head_1", surfaces, index, shapes)
    report = ["head %d/%d" % (len(head.source), len(small.source))]
    shapes = skin_parts.BODY_SHAPES[gender]
    for name, (near, target) in PIECES.items():
        mesh = skin.piece(name)
        if len(mesh.triangles) > near:
            mesh, _ = decimated(skin, mesh, near)
        out.mesh(name + "_0", [skin.surface(mesh, "skin", shapes, skin.fabric_colors(mesh))], index, shapes)
        small, _ = decimated(skin, mesh, target)
        out.mesh(name + "_1", [skin.surface(small, "skin", shapes, skin.fabric_colors(small))], index, shapes)
        report.append("%s %d/%d" % (name, len(mesh.source), len(small.source)))
    ASSETS.mkdir(parents=True, exist_ok=True)
    size = out.save(ASSETS / f"{gender}_body.glb")
    print(gender, "%.1f MB" % (size / 1e6), "vertices:", ", ".join(report))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("genders", nargs="*", default=["male", "female"])
    for item in parser.parse_args().genders:
        export(item)
    np.seterr(all="raise")
