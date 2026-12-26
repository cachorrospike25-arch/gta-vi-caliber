"""Reader for the MakeHuman CC0 base mesh, morph targets, rig and weights.

Only the data files (CC0) are read; none of MakeHuman's own code is used.
Coordinates are converted to metres and to the game's frame: feet at y = 0,
the character looks toward -Z, its left hand is at -X.
"""

import functools
import json
import os
import pathlib

import numpy as np

DATA = pathlib.Path(
    os.environ.get("MH_DATA", "/home/user/makehumancommunity/makehuman/makehuman/data")
)
CACHE = pathlib.Path(
    os.environ.get("CHARACTER_CACHE", "/tmp/claude-0/s/166069516330/scratchpad/characters/cache")
)
CACHE.mkdir(parents=True, exist_ok=True)

VERTEX_COUNT = 19158
BODY_COUNT = 13380
# Decimetres to metres, and a half turn about Y (MakeHuman looks toward +Z).
FLIP = np.array([-0.1, 0.1, -0.1])


class BaseMesh:
    """Vertices, UVs and quads of base.obj, grouped by face group."""

    def __init__(self) -> None:
        vertices, uvs = [], []
        self.groups = {}
        group = ""
        with open(DATA / "3dobjs" / "base.obj", encoding="utf-8") as handle:
            for line in handle:
                parts = line.split()
                if not parts:
                    continue
                if parts[0] == "v":
                    vertices.append([float(x) for x in parts[1:4]])
                elif parts[0] == "vt":
                    uvs.append([float(x) for x in parts[1:3]])
                elif parts[0] == "g":
                    group = parts[1]
                elif parts[0] == "f":
                    corners = [corner.split("/") for corner in parts[1:]]
                    face = [(int(c[0]) - 1, int(c[1]) - 1 if len(c) > 1 and c[1] else -1) for c in corners]
                    self.groups.setdefault(group, []).append(face)
        self.vertices = np.array(vertices)
        self.uvs = np.array(uvs)

    def quads(self, group: str) -> np.ndarray:
        """(n, 4) vertex indices of a face group."""
        return np.array([[c[0] for c in face] for face in self.groups[group]])

    def quad_uvs(self, group: str) -> np.ndarray:
        """(n, 4) UV indices of a face group."""
        return np.array([[c[1] for c in face] for face in self.groups[group]])


@functools.lru_cache(maxsize=1)
def base() -> BaseMesh:
    return BaseMesh()


@functools.lru_cache(maxsize=4096)
def target(name: str) -> tuple:
    """Sparse morph (indices, deltas in decimetres). name has no extension."""
    cached = CACHE / "targets" / (name.replace("/", "__") + ".npz")
    if cached.exists():
        data = np.load(cached)
        return data["i"], data["d"]
    indices, deltas = [], []
    with open(DATA / "targets" / (name + ".target"), encoding="utf-8") as handle:
        for line in handle:
            if line.startswith("#"):
                continue
            parts = line.split()
            if len(parts) == 4:
                indices.append(int(parts[0]))
                deltas.append([float(x) for x in parts[1:]])
    result = (np.array(indices, dtype=np.int64), np.array(deltas).reshape(-1, 3))
    cached.parent.mkdir(parents=True, exist_ok=True)
    np.savez(cached, i=result[0], d=result[1])
    return result


def exists(name: str) -> bool:
    return (DATA / "targets" / (name + ".target")).exists()


def add(points: np.ndarray, name: str, weight: float) -> None:
    """points += weight * morph, in place."""
    if abs(weight) < 1e-6:
        return
    indices, deltas = target(name)
    if indices.size:
        points[indices] += deltas * weight


def modifier(points: np.ndarray, stem: str, value: float, pair: tuple = ("decr", "incr")) -> None:
    """Two-sided slider: value < 0 uses the first suffix, > 0 the second."""
    add(points, "%s-%s" % (stem, pair[0] if value < 0 else pair[1]), abs(value))


def both(points: np.ndarray, stem: str, value: float, pair: tuple = ("decr", "incr")) -> None:
    """Slider with left and right files; stem has a {} for l/r."""
    modifier(points, stem.format("l"), value, pair)
    modifier(points, stem.format("r"), value, pair)


def macro(
    gender: str,
    age: float = 0.0,
    muscle: float = 0.5,
    weight: float = 0.5,
    race: dict | None = None,
    height: float = 0.5,
    proportions: float = 0.5,
) -> np.ndarray:
    """Whole body from the macro targets. age 0 = 25 years, 1 = 90 years."""
    points = base().vertices.copy()
    race = race or {"caucasian": 1.0}
    ages = {"young": 1.0 - age, "old": age}
    muscles = _three(muscle, "muscle")
    weights = _three(weight, "weight")
    for race_name, share in race.items():
        for age_name, amount in ages.items():
            add(points, f"macrodetails/{race_name}-{gender}-{age_name}", share * amount)
    for age_name, a in ages.items():
        for muscle_name, m in muscles.items():
            for weight_name, w in weights.items():
                stem = f"{gender}-{age_name}-{muscle_name}-{weight_name}"
                share = a * m * w
                add(points, f"macrodetails/universal-{stem}", share)
                if abs(height - 0.5) > 1e-6:
                    side = "maxheight" if height > 0.5 else "minheight"
                    add(points, f"macrodetails/height/{stem}-{side}", share * abs(height - 0.5) * 2)
                if abs(proportions - 0.5) > 1e-6:
                    side = "ideal" if proportions > 0.5 else "uncommon"
                    add(
                        points,
                        f"macrodetails/proportions/{stem}-{side}proportions",
                        share * abs(proportions - 0.5) * 2,
                    )
    return points


def _three(value: float, noun: str) -> dict:
    if value < 0.5:
        return {f"min{noun}": 1.0 - value * 2, f"average{noun}": value * 2}
    return {f"average{noun}": 2.0 - value * 2, f"max{noun}": value * 2 - 1.0}


@functools.lru_cache(maxsize=1)
def rig() -> dict:
    with open(DATA / "rigs" / "default.mhskel", encoding="utf-8") as handle:
        return json.load(handle)


def joint(points: np.ndarray, name: str) -> np.ndarray:
    """Position of a rig joint (mean of its helper vertices)."""
    return points[rig()["joints"][name]].mean(axis=0)


@functools.lru_cache(maxsize=1)
def weights() -> dict:
    """Bone name -> (indices, weights) for the default rig."""
    with open(DATA / "rigs" / "default_weights.mhw", encoding="utf-8") as handle:
        raw = json.load(handle)["weights"]
    result = {}
    for bone, pairs in raw.items():
        array = np.array(pairs, dtype=float).reshape(-1, 2)
        result[bone] = (array[:, 0].astype(np.int64), array[:, 1])
    return result


def to_game(points: np.ndarray, ground: float | None = None) -> np.ndarray:
    """Decimetres, +Z front -> metres, -Z front, soles at y = 0."""
    if ground is None:
        ground = points[:BODY_COUNT, 1].min()
    shifted = points - np.array([0.0, ground, 0.0])
    return shifted * FLIP
