"""The game skeleton: 46 bones derived from the MakeHuman default rig.

Bone frames (global rest rotation in the bind pose):
* trunk and head: world aligned (X = character's right, Y up, Z backward).
* limbs: Y runs along the bone. X is the hinge, and a positive turn about X
  flexes (thigh and arm forward, wrist and fingers toward the palm); knees
  bend with a negative turn.
Male and female share bone names and frames, only offsets differ, so one
animation library drives everyone.
"""

import numpy as np

import mhdata

SIDES = (".L", ".R")
FINGERS = ("thumb", "index", "middle", "ring", "pinky")

# name -> parent, in export order (parents first).
BONES: dict[str, str | None] = {
    "hips": None,
    "spine1": "hips",
    "spine2": "spine1",
    "chest": "spine2",
    "neck": "chest",
    "head": "neck",
}
for _side in SIDES:
    BONES["clavicle" + _side] = "chest"
    BONES["upperarm" + _side] = "clavicle" + _side
    BONES["shoulder" + _side] = "clavicle" + _side
    BONES["forearm" + _side] = "upperarm" + _side
    BONES["twist" + _side] = "forearm" + _side
    BONES["hand" + _side] = "forearm" + _side
    for _finger in FINGERS:
        BONES[_finger + "1" + _side] = "hand" + _side
        BONES[_finger + "2" + _side] = _finger + "1" + _side
    BONES["thigh" + _side] = "hips"
    BONES["shin" + _side] = "thigh" + _side
    BONES["foot" + _side] = "shin" + _side
    BONES["toe" + _side] = "foot" + _side
NAMES = list(BONES)
INDEX = {name: i for i, name in enumerate(NAMES)}
PARENT = [-1 if parent is None else INDEX[parent] for parent in BONES.values()]

# MakeHuman bone -> {game bone: share}. Face bones follow the head.
_CENTRE = {
    "root": {"hips": 1.0},
    "spine05": {"hips": 0.45, "spine1": 0.55},
    "spine04": {"spine1": 1.0},
    "spine03": {"spine1": 0.35, "spine2": 0.65},
    "spine02": {"spine2": 0.6, "chest": 0.4},
    "spine01": {"chest": 1.0},
    "neck01": {"chest": 0.35, "neck": 0.65},
    "neck02": {"neck": 1.0},
    "neck03": {"neck": 0.5, "head": 0.5},
}
_SIDED = {
    "breast": {"chest": 0.85, "spine2": 0.15},
    "clavicle": {"clavicle": 1.0},
    "shoulder01": {"clavicle": 0.35, "shoulder": 0.65},
    "upperarm01": {"shoulder": 0.35, "upperarm": 0.65},
    "upperarm02": {"upperarm": 1.0},
    "lowerarm01": {"forearm": 1.0},
    "lowerarm02": {"twist": 1.0},
    "wrist": {"hand": 1.0},
    "pelvis": {"hips": 1.0},
    "upperleg01": {"hips": 0.3, "thigh": 0.7},
    "upperleg02": {"thigh": 1.0},
    "lowerleg01": {"shin": 1.0},
    "lowerleg02": {"shin": 1.0},
    "foot": {"foot": 1.0},
}
for _i, _finger in enumerate(FINGERS, start=1):
    _SIDED["finger%d-1" % _i] = {_finger + "1": 1.0}
    _SIDED["finger%d-2" % _i] = {_finger + "2": 1.0}
    _SIDED["finger%d-3" % _i] = {_finger + "2": 1.0}
    if _i > 1:
        _SIDED["metacarpal%d" % (_i - 1)] = {"hand": 1.0}


def _shares(bone: str) -> dict:
    if bone in _CENTRE:
        return _CENTRE[bone]
    stem, _, side = bone.partition(".")
    if stem in _SIDED:
        return {name if name in _CENTRE_NAMES else name + "." + side: s for name, s in _SIDED[stem].items()}
    if stem.startswith("toe"):
        return {"toe." + side: 1.0}
    return {"head": 1.0}


_CENTRE_NAMES = ("hips", "spine1", "spine2", "chest", "neck", "head")


def weights() -> np.ndarray:
    """(vertices, bones) weight matrix for the whole base mesh, normalised."""
    matrix = np.zeros((mhdata.VERTEX_COUNT, len(NAMES)))
    for bone, (indices, values) in mhdata.weights().items():
        for name, share in _shares(bone).items():
            np.add.at(matrix[:, INDEX[name]], indices, values * share)
    return limit(matrix)


def limit(matrix: np.ndarray, influences: int = 4) -> np.ndarray:
    """Keeps the strongest influences of each vertex and normalises."""
    order = np.argsort(matrix, axis=1)[:, :-influences]
    result = matrix.copy()
    np.put_along_axis(result, order, 0.0, axis=1)
    result[result < 1e-3] = 0.0
    return result / result.sum(axis=1, keepdims=True)


def joints(points: np.ndarray) -> dict:
    """Pivot of every bone plus the tips, from raw MakeHuman vertices."""

    def at(name: str) -> np.ndarray:
        return mhdata.joint(points, name)

    result = {
        "hips": at("spine05____head"),
        "spine1": (at("spine05____head") + at("spine05____tail")) * 0.5,
        "spine2": at("spine03____head"),
        "chest": at("spine02____head") * 0.55 + at("spine02____tail") * 0.45,
        "neck": at("neck01____head"),
        "head": at("head____head"),
        "head_tip": at("head____tail"),
    }
    for side in SIDES:
        result["clavicle" + side] = at("clavicle%s____head" % side)
        result["upperarm" + side] = at("upperarm01%s____head" % side)
        result["shoulder" + side] = result["upperarm" + side]
        result["forearm" + side] = at("lowerarm01%s____head" % side)
        result["twist" + side] = at("lowerarm02%s____head" % side)
        result["hand" + side] = at("wrist%s____head" % side)
        for i, finger in enumerate(FINGERS, start=1):
            result[finger + "1" + side] = at("finger%d-1%s____head" % (i, side))
            result[finger + "2" + side] = at("finger%d-2%s____head" % (i, side))
            result[finger + "_tip" + side] = at("finger%d-3%s____tail" % (i, side))
        result["thigh" + side] = at("upperleg01%s____head" % side)
        result["shin" + side] = at("lowerleg01%s____head" % side)
        result["foot" + side] = at("foot%s____head" % side)
        toes = [at("toe%d-1%s____head" % (i, side)) for i in range(1, 6)]
        result["toe" + side] = np.mean(toes, axis=0)
        tips = [at("toe%d-3%s____tail" % (i, side)) for i in range(2, 5)]
        result["toe_tip" + side] = np.mean(tips, axis=0)
    return result


def _unit(vector: np.ndarray) -> np.ndarray:
    return vector / np.linalg.norm(vector)


def frame(y: np.ndarray, z_hint: np.ndarray) -> np.ndarray:
    """Rotation with columns X, Y, Z: Y as given, Z as close to the hint."""
    y = _unit(y)
    z = _unit(z_hint - y * np.dot(z_hint, y))
    return np.stack([np.cross(y, z), y, z], axis=1)


def bind_frames(pivots: dict) -> dict:
    """Global bind matrices (4x4) for joints already in the game frame."""
    rotations = {name: np.eye(3) for name in NAMES[:6]}
    forward = np.array([0.0, 0.0, -1.0])
    for side in SIDES:
        shoulder, elbow = pivots["upperarm" + side], pivots["forearm" + side]
        wrist = pivots["hand" + side]
        rotations["clavicle" + side] = frame(shoulder - pivots["clavicle" + side], forward)
        upper = frame(elbow - shoulder, wrist - elbow)
        rotations["upperarm" + side] = upper
        rotations["shoulder" + side] = upper
        knuckle = pivots["middle1" + side]
        index, pinky = pivots["index1" + side], pivots["pinky1" + side]
        # Palm normal: across the knuckles, turned toward the palm side.
        palm = np.cross(index - pinky, knuckle - wrist)
        if side == ".L":
            palm = -palm
        hand = frame(knuckle - wrist, palm)
        rotations["hand" + side] = hand
        # The forearm's Z keeps the elbow plane; twist lies halfway to the hand.
        fore = frame(wrist - elbow, shoulder - elbow)
        rotations["forearm" + side] = fore
        rotations["twist" + side] = fore
        for finger in FINGERS:
            first, second = pivots[finger + "1" + side], pivots[finger + "2" + side]
            tip = pivots[finger + "_tip" + side]
            hint = palm if finger != "thumb" else _thumb_hint(pivots, side)
            rotations[finger + "1" + side] = frame(second - first, hint)
            rotations[finger + "2" + side] = frame(tip - second, hint)
        hip, knee = pivots["thigh" + side], pivots["shin" + side]
        ankle, ball = pivots["foot" + side], pivots["toe" + side]
        rotations["thigh" + side] = frame(knee - hip, forward)
        rotations["shin" + side] = frame(ankle - knee, forward)
        flat = np.array([ball[0] - ankle[0], 0.0, ball[2] - ankle[2]])
        up = np.array([0.0, 1.0, 0.0])
        rotations["foot" + side] = frame(ball - ankle, up)
        rotations["toe" + side] = frame(flat, up)
    result = {}
    for name in NAMES:
        matrix = np.eye(4)
        matrix[:3, :3] = rotations[name]
        matrix[:3, 3] = pivots[name]
        result[name] = matrix
    return result


def _thumb_hint(pivots: dict, side: str) -> np.ndarray:
    """The thumb curls toward the base of the ring finger."""
    return pivots["ring1" + side] - pivots["thumb2" + side]


def skin(points, weight_matrix, bind, posed):
    """Linear blend skinning. bind and posed: name -> 4x4 global matrices."""
    matrices = np.stack([posed[n] @ np.linalg.inv(bind[n]) for n in NAMES])
    blended = np.einsum("vb,bij->vij", weight_matrix, matrices)
    homogeneous = np.concatenate([points, np.ones((len(points), 1))], axis=1)
    return np.einsum("vij,vj->vi", blended, homogeneous)[:, :3]
