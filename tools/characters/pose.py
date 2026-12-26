"""Authoring rig: anatomical angles in, bone transforms out.

A Pose holds joint angles in degrees. solve() turns them into global
matrices for a set of bone offsets. Conventions, for both sides:
* arm = (flex, abduct, twist): flex + raises forward, abduct + away from the
  body, twist + turns the elbow crease inward (medial rotation).
* elbow, forearm = (elbow flexion, pronation), wrist = (flex toward palm,
  deviation toward the thumb).
* leg = (flex, abduct, twist): twist + turns the toes outward.
* knee flexion, foot = (dorsiflexion, inversion), toe extension are plain
  angles. Trunk joints are (lean forward, side bend right, turn left).
"""

import copy

import numpy as np

import skeleton

HANG = np.array([[1.0, 0.0, 0.0], [0.0, -1.0, 0.0], [0.0, 0.0, -1.0]])


def rx(degrees):
    a = np.radians(degrees)
    c, s = np.cos(a), np.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])


def ry(degrees):
    a = np.radians(degrees)
    c, s = np.cos(a), np.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def rz(degrees):
    a = np.radians(degrees)
    c, s = np.cos(a), np.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def about(axis, degrees):
    """Rotation about any axis."""
    axis = np.asarray(axis, float) / np.linalg.norm(axis)
    a = np.radians(degrees)
    k = np.array([[0, -axis[2], axis[1]], [axis[2], 0, -axis[0]], [-axis[1], axis[0], 0]])
    return np.eye(3) + np.sin(a) * k + (1 - np.cos(a)) * k @ k


def trunk(angles):
    """(lean forward, side bend right, turn left) -> rotation."""
    return ry(angles[2]) @ rz(-angles[1]) @ rx(-angles[0])


TRUNK = ("hips", "spine1", "spine2", "chest", "neck", "head")


class Pose:
    """Angles for the whole body; every field is a plain numpy array."""

    def __init__(self):
        self.root = np.zeros(3)  # offset of the hips from standing height
        self.trunk = {name: np.zeros(3) for name in TRUNK}
        self.clavicle = {s: np.zeros(2) for s in skeleton.SIDES}  # (raise, forward)
        self.arm = {s: np.array([2.0, 8.0, 0.0]) for s in skeleton.SIDES}
        self.elbow = {s: 14.0 for s in skeleton.SIDES}
        self.pronation = {s: 10.0 for s in skeleton.SIDES}
        self.wrist = {s: np.array([4.0, 0.0]) for s in skeleton.SIDES}
        self.fingers = {s: np.array([18.0, 22.0, 26.0, 30.0]) for s in skeleton.SIDES}
        self.spread = {s: 3.0 for s in skeleton.SIDES}
        self.thumb = {s: np.array([10.0, 8.0, 12.0]) for s in skeleton.SIDES}  # curl1, curl2, across
        self.leg = {s: np.array([0.0, 3.0, 6.0]) for s in skeleton.SIDES}
        self.knee = {s: 3.0 for s in skeleton.SIDES}
        self.foot = {s: np.array([0.0, 0.0]) for s in skeleton.SIDES}
        self.toe = {s: 0.0 for s in skeleton.SIDES}
        # Global overrides from IK: bone name -> 3x3.
        self.fixed = {}

    def copy(self):
        return copy.deepcopy(self)


class Rig:
    """Bone lengths of one body, in the canonical hanging frames."""

    def __init__(self, pivots, bind):
        self.pivots = pivots
        self.bind = bind
        self.local = {}
        for name, parent in skeleton.BONES.items():
            if parent is None:
                self.local[name] = pivots[name]
            else:
                rotation = bind[parent][:3, :3]
                self.local[name] = rotation.T @ (pivots[name] - pivots[parent])
        self.finger_base = {}
        for side in skeleton.SIDES:
            hand = bind["hand" + side][:3, :3]
            for finger in skeleton.FINGERS:
                first = bind[finger + "1" + side][:3, :3]
                second = bind[finger + "2" + side][:3, :3]
                self.finger_base[finger + "1" + side] = hand.T @ first
                self.finger_base[finger + "2" + side] = first.T @ second
        clavicle = {s: bind["clavicle" + s][:3, :3] for s in skeleton.SIDES}
        self.clavicle_rest = clavicle
        foot_drop = pivots["foot.L"][1] - pivots["toe.L"][1]
        length = np.linalg.norm(pivots["toe.L"] - pivots["foot.L"])
        self.foot_pitch = np.degrees(np.arcsin(foot_drop / length))
        self.thigh_length = np.linalg.norm(pivots["shin.L"] - pivots["thigh.L"])
        self.shin_length = np.linalg.norm(pivots["foot.L"] - pivots["shin.L"])
        self.arm_length = np.linalg.norm(pivots["forearm.L"] - pivots["upperarm.L"])
        self.fore_length = np.linalg.norm(pivots["hand.L"] - pivots["forearm.L"])

    def solve(self, pose):
        """Global 4x4 matrix of every bone."""
        rotations = {}
        parent = np.eye(3)
        for name in TRUNK:
            parent = parent @ trunk(pose.trunk[name])
            rotations[name] = parent
        for side in skeleton.SIDES:
            self._arm(pose, side, rotations)
            self._leg(pose, side, rotations)
        rotations.update(pose.fixed)
        result = {}
        for name, parent_name in skeleton.BONES.items():
            matrix = np.eye(4)
            matrix[:3, :3] = rotations[name]
            if parent_name is None:
                matrix[:3, 3] = self.local[name] + pose.root
            else:
                up = result[parent_name]
                matrix[:3, 3] = up[:3, 3] + up[:3, :3] @ self.local[name]
            result[name] = matrix
        return result

    def _arm(self, pose, side, rotations):
        sign = 1.0 if side == ".R" else -1.0
        chest = rotations["chest"]
        raised, forward = pose.clavicle[side]
        clavicle = chest @ ry(forward * sign) @ rz(raised * sign) @ self.clavicle_rest[side]
        rotations["clavicle" + side] = clavicle
        flex, abduct, twist = pose.arm[side]
        swing = rz(abduct * sign) @ rx(flex)
        upper = chest @ swing @ HANG @ ry(-twist * sign)
        rotations["upperarm" + side] = upper
        # Half-way helper keeps the deltoid full when the arm moves.
        rest = chest @ self.bind["chest"][:3, :3].T @ self.bind["upperarm" + side][:3, :3]
        rotations["shoulder" + side] = blend(rest, upper, 0.55)
        fore = upper @ rx(pose.elbow[side])
        rotations["forearm" + side] = fore
        pronation = pose.pronation[side]
        rotations["twist" + side] = fore @ ry(-pronation * 0.5 * sign)
        turned = fore @ ry(-pronation * sign)
        flexed, deviation = pose.wrist[side]
        # Hand frame: Z out of the palm. Neutral forearm: thumb forward.
        neutral = turned @ ry(-90.0 * sign)
        hand = neutral @ rx(flexed) @ rz(deviation * -sign)
        rotations["hand" + side] = hand
        for i, finger in enumerate(skeleton.FINGERS[1:]):
            curl = pose.fingers[side][i]
            spread = pose.spread[side] * (1.5 - i) * sign
            first = hand @ rz(spread) @ rx(curl)
            rotations[finger + "1" + side] = first
            rotations[finger + "2" + side] = first @ rx(curl * 1.15)
        curl1, curl2, across = pose.thumb[side]
        base = hand @ self.finger_base["thumb1" + side]
        first = hand @ ry(across * sign) @ hand.T @ base @ rx(curl1)
        rotations["thumb1" + side] = first
        rotations["thumb2" + side] = first @ self.finger_base["thumb2" + side] @ rx(curl2)

    def _leg(self, pose, side, rotations):
        sign = 1.0 if side == ".R" else -1.0
        flex, abduct, twist = pose.leg[side]
        thigh = rotations["hips"] @ rz(abduct * sign) @ rx(flex) @ HANG @ ry(twist * sign)
        rotations["thigh" + side] = thigh
        shin = thigh @ rx(-pose.knee[side])
        rotations["shin" + side] = shin
        dorsal, inversion = pose.foot[side]
        foot = shin @ rx(90.0 - self.foot_pitch + dorsal) @ ry(inversion * sign)
        rotations["foot" + side] = foot
        rotations["toe" + side] = foot @ rx(self.foot_pitch + pose.toe[side])


def blend(a, b, t):
    """Shortest-arc interpolation of two rotations."""
    delta = a.T @ b
    angle = np.arccos(np.clip((np.trace(delta) - 1) * 0.5, -1, 1))
    if angle < 1e-6:
        return a.copy()
    axis = np.array([delta[2, 1] - delta[1, 2], delta[0, 2] - delta[2, 0], delta[1, 0] - delta[0, 1]])
    norm = np.linalg.norm(axis)
    if norm < 1e-9:
        return b.copy()
    return a @ about(axis / norm, np.degrees(angle) * t)
