"""Keyframed motion on top of pose.py: feet and hands can be pinned with
inverse kinematics, keys are joined by smooth curves, clips are sampled at a
fixed rate and exported as bone rotations.

Space: +X right, +Y up, -Z forward, origin on the ground under the hips.
"""

import functools

import numpy as np

import bodies
import skeleton
from pose import HANG, TRUNK, Pose, Rig, about, blend, rx, ry, rz

L, R = ".L", ".R"
SIDES = (L, R)
FORWARD = np.array([0.0, 0.0, -1.0])
UP = np.array([0.0, 1.0, 0.0])
RIGHT = np.array([1.0, 0.0, 0.0])
RATE = 30.0


@functools.lru_cache(maxsize=2)
def rig(gender="male"):
    body = bodies.body(gender)
    return Rig(body.pivots, body.bind)


def sign_of(side):
    return 1.0 if side == R else -1.0


class Key(Pose):
    """Pose plus pins.

    feet[side]: (out, height, forward, pitch, yaw, toe). The place of the ball
    of the foot: `out` metres from the middle, `forward` metres ahead of the
    hips' rest position. pitch > 0 lifts the heel, < 0 lifts the toes; yaw > 0
    turns the toes outward.
    hands[side]: target of the wrist (x out, y up, z forward), elbow direction,
    direction of the fingers and of the palm, all in the same outward-mirrored
    frame, relative to `hand_space` ("root" or "chest").
    """

    def __init__(self):
        super().__init__()
        self.feet = {s: np.array([0.105, 0.0, 0.10, 0.0, 9.0, 0.0]) for s in SIDES}
        self.pin = {s: 1.0 for s in SIDES}
        self.hands = {s: np.array([0.3, 1.0, 0.2, 0.6, -0.8, -0.3, 0.0, 0.0, 1.0, 0.0, -1.0, 0.0]) for s in SIDES}
        self.reach = {s: 0.0 for s in SIDES}
        self.root_turn = np.zeros(3)  # whole body: (pitch forward, roll right, yaw left)
        self.shift = np.zeros(3)  # moves the whole body after root_turn

    # --- flat vector -----------------------------------------------------------

    def fields(self):
        yield "root", None
        yield "root_turn", None
        yield "shift", None
        for name in TRUNK:
            yield "trunk", name
        for side in SIDES:
            for field in ("clavicle", "arm", "elbow", "pronation", "wrist", "fingers", "spread", "thumb"):
                yield field, side
            for field in ("leg", "knee", "foot", "toe", "feet", "pin", "hands", "reach"):
                yield field, side

    def vector(self):
        parts = []
        for field, key in self.fields():
            value = getattr(self, field)
            parts.append(np.atleast_1d(np.asarray(value if key is None else value[key], float)))
        return np.concatenate(parts)

    @classmethod
    def from_vector(cls, vector):
        result, at = cls(), 0
        for field, key in list(result.fields()):
            holder = getattr(result, field)
            old = np.asarray(holder if key is None else holder[key], float)
            size = max(old.size, 1)
            value = vector[at : at + size]
            at += size
            value = float(value[0]) if old.ndim == 0 else np.array(value)
            if key is None:
                setattr(result, field, value)
            else:
                holder[key] = value
        return result

    # --- solving -----------------------------------------------------------------

    def solve(self, body: Rig):
        self.fixed = {}
        self.leg_pins(body)
        first = body.solve(self)
        if any(self.reach[s] > 0.001 for s in SIDES):
            self.arm_pins(body, first)
            first = body.solve(self)
        turn = ry(self.root_turn[2]) @ rz(-self.root_turn[1]) @ rx(-self.root_turn[0])
        if np.abs(self.root_turn).max() > 1e-6 or np.abs(self.shift).max() > 1e-6:
            for matrix in first.values():
                matrix[:3, 3] = turn @ matrix[:3, 3] + self.shift
                matrix[:3, :3] = turn @ matrix[:3, :3]
        return first

    def foot_frame(self, body, side):
        """Global rotation of a pinned foot and the wanted ankle place."""
        out, height, ahead, pitch, yaw, toe = self.feet[side]
        sign = sign_of(side)
        turn = ry(-yaw * sign)
        # Bone Y points from ankle to ball, X stays the character's right.
        slope = np.radians(body.foot_pitch)
        y_axis = np.array([0.0, -np.sin(slope), -np.cos(slope)])
        z_axis = np.cross(RIGHT, y_axis)
        flat = np.stack([RIGHT, y_axis, z_axis], axis=1)
        length = np.linalg.norm(body.pivots["toe" + side] - body.pivots["foot" + side])
        drop = length * np.sin(slope)
        run = length * np.cos(slope)
        ball = np.array([out * sign, body.pivots["toe" + side][1] + height, -ahead])
        tilt = rx(-pitch)
        if pitch >= 0:
            ankle = ball + turn @ tilt @ np.array([0.0, drop, run])
        else:
            heel = np.array([0.0, -body.pivots["foot" + side][1], run + 0.035])
            rise = np.array([0.0, drop, run]) - heel
            ankle = ball + turn @ (heel + tilt @ rise)
        foot = turn @ tilt @ flat
        # The toes stay on the ground while the heel lifts.
        if pitch < 0:
            toes = foot @ rx(body.foot_pitch + toe)
        else:
            toes = turn @ rx(toe) @ flat @ rx(body.foot_pitch)
        return foot, toes, ankle

    def leg_pins(self, body):
        hips = self.hips_rotation()
        root = body.pivots["hips"] + self.root
        for side in SIDES:
            weight = self.pin[side]
            if weight < 0.001:
                continue
            sign = sign_of(side)
            foot, toes, ankle = self.foot_frame(body, side)
            hip = root + hips @ body.local["thigh" + side]
            upper, lower = body.thigh_length, body.shin_length
            twist = self.leg[side][2] * sign
            goal = ankle.copy()
            for _ in range(6):
                v = hips.T @ (goal - hip)
                distance = np.clip(np.linalg.norm(v), abs(upper - lower) + 0.02, (upper + lower) * 0.9985)
                bend = np.pi - np.arccos(
                    np.clip((upper**2 + lower**2 - distance**2) / (2 * upper * lower), -1, 1)
                )
                inner = np.arctan2(lower * np.sin(bend), upper + lower * np.cos(bend))
                v = v / np.linalg.norm(v)
                lifted = np.arcsin(np.clip(-v[2], -1, 1))
                abduct = np.arctan2(v[0], -v[1])
                thigh = hips @ rz(np.degrees(abduct)) @ rx(np.degrees(lifted + inner)) @ HANG @ ry(twist)
                shin = thigh @ rx(-np.degrees(bend))
                got = hip + thigh[:, 1] * upper + shin[:, 1] * lower
                goal = goal + (ankle - got)
            if weight > 0.999:
                self.fixed.update({"thigh" + side: thigh, "shin" + side: shin})
                self.fixed.update({"foot" + side: foot, "toe" + side: toes})
            else:
                free = {"hips": hips}
                body._leg(self, side, free)
                for name, wanted in (("thigh", thigh), ("shin", shin), ("foot", foot), ("toe", toes)):
                    self.fixed[name + side] = blend(free[name + side], wanted, weight)

    def hips_rotation(self):
        lean, side, turn = self.trunk["hips"]
        return ry(turn) @ rz(-side) @ rx(-lean)

    def arm_pins(self, body, solved):
        for side in SIDES:
            weight = self.reach[side]
            if weight < 0.001:
                continue
            sign = sign_of(side)
            mirror = np.array([sign, 1.0, -1.0])
            data = self.hands[side].reshape(4, 3) * mirror
            shoulder = solved["upperarm" + side][:3, 3]
            target = data[0]
            upper, lower = body.arm_length, body.fore_length
            v = target - shoulder
            distance = np.clip(np.linalg.norm(v), 0.08, (upper + lower) * 0.998)
            v = v / np.linalg.norm(v)
            pole = data[1] - v * (data[1] @ v)
            pole = pole / max(np.linalg.norm(pole), 1e-6)
            cosine = np.clip((upper**2 + distance**2 - lower**2) / (2 * upper * distance), -1, 1)
            sine = np.sqrt(1 - cosine**2)
            elbow = shoulder + (v * cosine + pole * sine) * upper
            wrist = shoulder + v * distance
            y1 = (elbow - shoulder) / upper
            y2 = (wrist - elbow) / np.linalg.norm(wrist - elbow)
            # Hinge: a positive turn about X flexes the forearm.
            hinge = np.cross(y1, y2)
            if np.linalg.norm(hinge) < 1e-4:
                hinge = np.cross(y1, -pole)
            hinge /= np.linalg.norm(hinge)
            arm = _frame(hinge, y1)
            fore = _frame(hinge, y2)
            fingers = data[2] / np.linalg.norm(data[2])
            palm = data[3] - fingers * (data[3] @ fingers)
            palm /= np.linalg.norm(palm)
            hand = np.stack([np.cross(fingers, palm), fingers, palm], axis=1)
            names = {"upperarm": arm, "forearm": fore, "hand": hand}
            # The twist bone takes half of the roll between forearm and hand.
            flat = hand[:, 0] - y2 * (hand[:, 0] @ y2)
            rest = fore @ ry(-90.0 * sign)
            roll = np.degrees(np.arctan2(np.cross(rest[:, 0], flat) @ y2, rest[:, 0] @ flat))
            names["twist"] = about(y2, roll * 0.5) @ fore
            chest = solved["chest"][:3, :3]
            rested = chest @ body.bind["chest"][:3, :3].T @ body.bind["upperarm" + side][:3, :3]
            names["shoulder"] = blend(rested, arm, 0.55)
            for name, wanted in names.items():
                old = solved[name + side][:3, :3]
                self.fixed[name + side] = wanted if weight > 0.999 else blend(old, wanted, weight)
            self._fingers(body, side, self.fixed["hand" + side])

    def _fingers(self, body, side, hand):
        sign = sign_of(side)
        for i, finger in enumerate(skeleton.FINGERS[1:]):
            curl = self.fingers[side][i]
            first = hand @ rz(self.spread[side] * (1.5 - i) * sign) @ rx(curl)
            self.fixed[finger + "1" + side] = first
            self.fixed[finger + "2" + side] = first @ rx(curl * 1.15)
        curl1, curl2, across = self.thumb[side]
        base = hand @ body.finger_base["thumb1" + side]
        first = hand @ ry(across * sign) @ hand.T @ base @ rx(curl1)
        self.fixed["thumb1" + side] = first
        self.fixed["thumb2" + side] = first @ body.finger_base["thumb2" + side] @ rx(curl2)


def _frame(x_axis, y_axis):
    x_axis = x_axis - y_axis * (x_axis @ y_axis)
    x_axis = x_axis / np.linalg.norm(x_axis)
    return np.stack([x_axis, y_axis, np.cross(x_axis, y_axis)], axis=1)


class Clip:
    """Something that can be sampled: pose_at(time) -> Key."""

    def __init__(self, name, length, loop=False):
        self.name, self.length, self.loop = name, length, loop

    def key_at(self, time):
        raise NotImplementedError


class Keyed(Clip):
    """Keys joined by monotone-ish cubic curves (Catmull-Rom with limited
    tangents, so poses never overshoot between equal keys)."""

    def __init__(self, name, keys, loop=False, over=None):
        times = np.array([t for t, _ in keys], float)
        super().__init__(name, times[-1], loop)
        self.times = times
        self.values = np.stack([k.vector() for _, k in keys])
        self.over = over
        self.tangents = self._slopes()

    def _slopes(self):
        t, v = self.times, self.values
        gaps = np.diff(t)
        secants = np.diff(v, axis=0) / gaps[:, None]
        slopes = np.zeros_like(v)
        for i in range(len(t)):
            if 0 < i < len(t) - 1:
                a, b, ga, gb = secants[i - 1], secants[i], gaps[i - 1], gaps[i]
            elif self.loop:
                a, b, ga, gb = secants[-1], secants[0], gaps[-1], gaps[0]
            else:
                continue
            mean = (a * gb + b * ga) / (ga + gb)
            limit = 3.0 * np.minimum(np.abs(a), np.abs(b))
            slopes[i] = np.where(a * b <= 0, 0.0, np.clip(mean, -limit, limit))
        return slopes

    def key_at(self, time):
        t = self.times
        time = time % self.length if self.loop else np.clip(time, 0, self.length)
        i = int(np.clip(np.searchsorted(t, time, "right") - 1, 0, len(t) - 2))
        gap = t[i + 1] - t[i]
        u = (time - t[i]) / gap
        h00, h10 = 2 * u**3 - 3 * u**2 + 1, u**3 - 2 * u**2 + u
        h01, h11 = -2 * u**3 + 3 * u**2, u**3 - u**2
        v = h00 * self.values[i] + h10 * gap * self.tangents[i]
        v = v + h01 * self.values[i + 1] + h11 * gap * self.tangents[i + 1]
        key = Key.from_vector(v)
        if self.over is not None:
            self.over(key, time, time / self.length)
        return key


class Curve(Clip):
    """Clip from a function phase -> Key."""

    def __init__(self, name, length, function, loop=True):
        super().__init__(name, length, loop)
        self.function = function

    def key_at(self, time):
        return self.function((time / self.length) % 1.0 if self.loop else time / self.length)


def sample(clip, body, rate=RATE):
    """(times, list of global bone matrices)."""
    count = max(int(round(clip.length * rate)), 1)
    times = np.arange(count + 1) * clip.length / count
    frames = [clip.key_at(t).solve(body) for t in times[:-1]]
    frames.append(frames[0] if clip.loop else clip.key_at(clip.length - 1e-6).solve(body))
    return times, frames


__all__ = ["about", "rx", "ry", "rz"]
