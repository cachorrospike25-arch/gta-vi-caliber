"""Cyclic movement: walking to sprinting, in four directions, crouched,
turning on the spot, swimming, climbing. Every clip is one full cycle (two
steps), starts with the right heel striking, and lasts one second; the game
sets the real cadence from the stride length."""

import numpy as np

from motion import SIDES, Curve, Key, L, R, rig, sign_of

TAU = 2 * np.pi


def curve(phase, points):
    """Periodic smooth curve through (phase, value) points."""
    points = sorted((p % 1.0, v) for p, v in points)
    x = np.array([p for p, _ in points])
    y = np.array([v for _, v in points], float)
    x = np.concatenate([x[-2:] - 1, x, x[:2] + 1])
    y = np.concatenate([y[-2:], y, y[:2]])
    i = int(np.clip(np.searchsorted(x, phase % 1.0, "right") - 1, 1, len(x) - 3))
    gap = x[i + 1] - x[i]
    u = (phase % 1.0 - x[i]) / gap
    slopes = []
    for k in (i, i + 1):
        a = (y[k] - y[k - 1]) / (x[k] - x[k - 1])
        b = (y[k + 1] - y[k]) / (x[k + 1] - x[k])
        slopes.append(0.0 if a * b <= 0 else 2 * a * b / (a + b))
    h = (2 * u**3 - 3 * u**2 + 1, u**3 - 2 * u**2 + u, -2 * u**3 + 3 * u**2, u**3 - u**2)
    return h[0] * y[i] + h[1] * gap * slopes[0] + h[2] * y[i + 1] + h[3] * gap * slopes[1]


class Gait:
    """Parameters of one way of moving forward."""

    def __init__(self, **values):
        self.speed = 1.4
        self.stride = 1.40  # metres per cycle at the male leg length
        self.duty = 0.61  # share of the cycle a foot is on the ground
        self.front = 0.475  # ball ahead of the hips at contact, metres
        self.width = 0.075
        self.yaw = 8.0
        self.strike = -20.0  # toes up at contact
        self.lift = 58.0  # heel up at toe-off
        self.kick = 56.0  # heel up in early swing
        self.clear = 0.045  # height of the ball in mid swing
        self.tuck = 0.055  # extra height of the ankle in early swing
        self.lean = 3.0
        self.drop = 0.022  # hips below standing height
        self.bounce = 0.0  # extra vertical motion, + highest in the air
        self.sway = 0.018
        self.hip_turn = 5.0
        self.hip_tilt = 4.0
        self.chest_turn = 7.0
        self.arm = 17.0
        self.arm_mean = 0.0
        self.elbow = 18.0
        self.elbow_swing = 12.0
        self.abduct = 9.0
        self.fist = 20.0
        self.head = 0.0
        self.crouch = 0.0
        self.heading = 0.0  # direction of travel, degrees to the right
        self.pelvis = 0.0  # hips turned toward it; the chest stays in front
        self.__dict__.update(values)

    def variant(self, **values):
        return Gait(**{**self.__dict__, **values})

    def foot(self, phase, scale):
        """(height, forward, pitch, toe) of one foot, phase 0 at contact."""
        phase %= 1.0
        travel = self.stride * self.duty * scale
        front = self.front * scale
        if phase < self.duty:
            t = phase / self.duty
            forward = front - travel * t
            pitch = np.interp(t, [0, 0.16, 0.22], [self.strike, self.strike * 0.12, 0.0])
            start = 0.60 if self.duty > 0.5 else 0.42
            rise = np.clip((t - start) / (1 - start), 0, 1)
            pitch = pitch + self.lift * rise**1.7
            return 0.0, forward, pitch, 0.0
        t = (phase - self.duty) / (1 - self.duty)
        back = front - travel
        # Leaves with the speed of the ground, lands moving slightly back.
        ease = t * t * (3 - 2 * t)
        slope = travel / self.duty * (1 - self.duty)
        h1, h2 = t**3 - 2 * t**2 + t, t**3 - t**2
        forward = back + (front - back) * ease - slope * (h1 * 0.55 + h2 * 0.75)
        lifted = np.interp(t, [0, 0.12, 0.30, 0.55, 0.8, 1.0], [0, 0.55, 1.0, 0.75, 0.42, 0.0])
        height = self.clear * np.sin(np.pi * t) ** 0.8 + self.tuck * lifted
        pitch = np.interp(
            t,
            [0, 0.22, 0.5, 0.78, 1.0],
            [self.lift, self.kick, self.kick * 0.42, self.strike * 0.55, self.strike],
        )
        return height, forward, pitch, 0.0

    def key(self, phase, gender="male"):
        body = rig(gender)
        leg = (body.thigh_length + body.shin_length) / 0.8554
        k = Key()
        female = gender == "female"
        for side in SIDES:
            shift = 0.0 if side == R else 0.5
            height, forward, pitch, toe = self.foot(phase + shift, leg)
            width = self.width * (0.6 if female and self.speed < 3 else 1.0)
            sign = sign_of(side)
            go, facing = np.radians(self.heading), np.radians(self.pelvis)
            right = width * np.cos(facing) * sign + forward * np.sin(go)
            ahead = -width * np.sin(facing) * sign + forward * np.cos(go)
            rolling = np.cos(go - facing)
            pitch *= max(rolling, 0.25) if pitch < 0 else 0.6 + 0.4 * max(rolling, 0.0)
            yaw = self.yaw + self.pelvis * sign
            k.feet[side] = np.array([right * sign, height * leg, ahead, pitch, yaw, toe])
        swing = np.cos(TAU * phase)  # +1 when the right foot is in front
        turn = self.hip_turn * (1.25 if female else 1.0) * np.cos(TAU * (phase - 0.02)) - self.pelvis
        tilt = self.hip_tilt * (1.35 if female else 1.0) * np.sin(TAU * (phase - 0.02))
        # Right foot in front: the pelvis turns left, the chest right.
        k.trunk["hips"] = np.array([self.lean * 0.45 + 2.0 * self.crouch / 20, -tilt * 0.85, turn])
        chest = -(self.chest_turn + abs(turn + self.pelvis)) * swing
        k.trunk["spine1"] = np.array([self.lean * 0.20 + self.crouch * 0.3, tilt * 0.40, chest * 0.25 - turn * 0.3])
        k.trunk["spine2"] = np.array([self.lean * 0.20 + self.crouch * 0.3, tilt * 0.35, chest * 0.35 - turn * 0.3])
        k.trunk["chest"] = np.array([self.lean * 0.15 + self.crouch * 0.2, tilt * 0.25, chest * 0.40 - turn * 0.4])
        total = self.lean + self.crouch * 0.9
        bob = 1.4 * np.cos(2 * TAU * (phase - 0.10))
        k.trunk["neck"] = np.array([-total * 0.45 + self.head * 0.5, 0.0, -chest * 0.45])
        k.trunk["head"] = np.array([-total * 0.45 + self.head * 0.5 + bob * 0.5, 0.0, -chest * 0.55])
        for side in SIDES:
            sign = sign_of(side)
            # Arms swing against the leg of the same side, slightly late.
            wave = -np.cos(TAU * (phase - 0.03)) * sign
            forward = np.maximum(wave, 0)
            k.arm[side] = np.array([self.arm_mean + self.arm * wave, self.abduct - 2.0 * forward, 8.0 + 10.0 * forward])
            k.elbow[side] = self.elbow + self.elbow_swing * (0.5 + 0.5 * wave)
            k.pronation[side] = 12.0
            k.clavicle[side] = np.array([0.0, 3.0 * wave * self.arm / 25])
            k.wrist[side] = np.array([4.0 - 5.0 * wave, 0.0])
            curl = self.fist
            k.fingers[side] = np.array([curl, curl * 1.15, curl * 1.3, curl * 1.4]) + 4.0 * wave
            k.thumb[side] = np.array([10.0 + curl * 0.25, 8.0 + curl * 0.4, 12.0 + curl * 0.2])
        sway = self.sway * np.sin(TAU * phase)
        k.root = np.array([sway, 0.0, 0.0])
        k.root[1] = self.hip_height(phase, k, body, leg)
        return k

    def hip_height(self, phase, k, body, leg):
        """As high as the legs allow, minus a margin, smoothed over time."""
        table = _heights(self, leg)
        at = phase % 1.0 * len(table)
        i = int(at) % len(table)
        level = table[i] + (table[(i + 1) % len(table)] - table[i]) * (at - int(at))
        return level + self.bounce * leg * np.cos(2 * TAU * (phase - self.duty * 0.5 - 0.25))


_CACHE = {}


def _heights(gait, leg):
    """Hip offset per phase so that no leg has to stretch."""
    key = (gait, round(leg, 4))
    if key in _CACHE:
        return _CACHE[key]
    body = rig("male")
    reach = (body.thigh_length + body.shin_length) * leg * 0.992
    standing = body.pivots["thigh.L"][1] * leg
    ankle_drop = body.pivots["foot.L"][1] - body.pivots["toe.L"][1]
    run = np.sqrt(np.linalg.norm(body.pivots["toe.L"] - body.pivots["foot.L"]) ** 2 - ankle_drop**2)
    count = 60
    level = np.full(count, -gait.drop * leg)
    for i in range(count):
        for shift in (0.0, 0.5):
            p = (i / count + shift) % 1.0
            if gait.duty < p < 0.93:
                continue
            height, forward, pitch, _ = gait.foot(p, leg)
            a = np.radians(max(pitch, 0.0))
            y = body.pivots["toe.L"][1] + height + ankle_drop * np.cos(a) + run * np.sin(a)
            z = forward - run * np.cos(a) + ankle_drop * np.sin(a)
            if pitch < 0:
                y += 0.10 * np.sin(np.radians(-pitch)) * 0.4
            if abs(z) < reach:
                top = y + np.sqrt(reach**2 - z**2) - standing
                level[i] = min(level[i], top)
    # Two passes of a circular blur keep the lowest points almost untouched.
    kernel = np.exp(-(np.arange(-7, 8) / 3.5) ** 2)
    kernel /= kernel.sum()
    for _ in range(3):
        smooth = sum(np.roll(level, k) * w for k, w in zip(range(-7, 8), kernel))
        level = np.minimum(level, smooth) * 0.5 + smooth * 0.5
    _CACHE[key] = level
    return level


GAITS = {
    "walk_slow": Gait(
        speed=0.85, stride=1.05, duty=0.65, front=0.39, strike=-14.0, lift=48.0, kick=50.0, clear=0.03, tuck=0.035,
        lean=1.5, hip_turn=3.5, chest_turn=4.0, arm=10.0, elbow=15.0, elbow_swing=7.0, sway=0.022,
    ),
    "walk": Gait(),
    "walk_brisk": Gait(
        speed=2.0, stride=1.70, duty=0.57, front=0.525, strike=-24.0, lift=62.0, kick=62.0, clear=0.05, tuck=0.085,
        lean=5.0, hip_turn=7.0, chest_turn=9.0, arm=25.0, elbow=30.0, elbow_swing=22.0, sway=0.014, drop=0.03,
    ),
    "jog": Gait(
        speed=3.2, stride=2.25, duty=0.36, front=0.29, width=0.060, strike=-8.0, lift=50.0, kick=88.0, clear=0.07,
        tuck=0.27, lean=8.0, drop=0.055, bounce=0.030, sway=0.010, hip_turn=6.0, hip_tilt=3.0, chest_turn=11.0,
        arm=27.0, arm_mean=-6.0, elbow=80.0, elbow_swing=16.0, abduct=12.0, fist=48.0,
    ),
    "run": Gait(
        speed=5.2, stride=3.25, duty=0.29, front=0.34, width=0.050, strike=-6.0, lift=56.0, kick=100.0, clear=0.10,
        tuck=0.37, lean=11.0, drop=0.060, bounce=0.034, sway=0.008, hip_turn=8.0, hip_tilt=3.5, chest_turn=15.0,
        arm=40.0, arm_mean=-5.0, elbow=84.0, elbow_swing=22.0, abduct=12.0, fist=52.0,
    ),
    "sprint": Gait(
        speed=7.6, stride=4.15, duty=0.235, front=0.33, width=0.045, strike=4.0, lift=60.0, kick=108.0, clear=0.14,
        tuck=0.42, lean=15.0, drop=0.055, bounce=0.030, sway=0.006, hip_turn=10.0, hip_tilt=4.0, chest_turn=18.0,
        arm=58.0, arm_mean=2.0, elbow=84.0, elbow_swing=30.0, abduct=11.0, fist=40.0, yaw=4.0,
    ),
}

CROUCH = Gait(
    speed=1.2, stride=1.10, duty=0.64, front=0.38, width=0.11, strike=-6.0, lift=42.0, kick=45.0, clear=0.04,
    tuck=0.05, lean=10.0, crouch=30.0, drop=0.30, hip_turn=5.0, hip_tilt=3.0, chest_turn=5.0, arm=12.0,
    arm_mean=22.0, elbow=62.0, elbow_swing=10.0, abduct=14.0, fist=35.0, sway=0.02, yaw=14.0,
)


BACKWARD = Gait(
    speed=1.6, stride=1.20, duty=0.64, front=0.40, strike=2.0, lift=34.0, kick=36.0, clear=0.035, tuck=0.05,
    lean=-1.0, hip_turn=3.0, chest_turn=3.0, arm=10.0, elbow=30.0, elbow_swing=8.0, width=0.09,
)


def backward(gait, phase, gender):
    """Walking backward: the toes touch first, short steps, upright."""
    return gait.key(-phase, gender)


# Crossing steps: hips half turned toward the travel, chest to the front.
STRAFE = Gait(
    speed=2.0, stride=1.45, duty=0.60, front=0.42, width=0.095, strike=-12.0, lift=44.0, kick=46.0, clear=0.045,
    tuck=0.05, lean=3.0, hip_turn=3.0, hip_tilt=2.0, chest_turn=2.0, arm=6.0, elbow=38.0, elbow_swing=6.0,
    abduct=12.0, drop=0.035, sway=0.0,
)
TURN = 70.0  # degrees per cycle when stepping round on the spot


def pivot(direction):
    """Turning on the spot: the planted foot stays where it is while the body
    comes round, then steps ahead of the turn."""

    def pose(phase):
        k = Key()
        for side in SIDES:
            sign = sign_of(side)
            p = (phase + (0.0 if side == R else 0.5)) % 1.0
            duty = 0.60
            if p < duty:
                angle, height, pitch = 0.5 - p / duty, 0.0, 16.0 * max(p / duty - 0.75, 0) / 0.25
            else:
                t = (p - duty) / (1 - duty)
                angle, height, pitch = -0.5 + t * t * (3 - 2 * t), 0.05 * np.sin(np.pi * t), 16.0 * (1 - t) ** 2
            angle *= TURN * duty * direction
            a = np.radians(angle)
            x, z = 0.115 * sign, 0.095
            place = (x * np.cos(a) + z * np.sin(a), -x * np.sin(a) + z * np.cos(a))
            k.feet[side] = np.array([place[0] * sign, height, place[1], pitch, 9.0 + angle * sign, 0.0])
            k.arm[side] = np.array([4.0, 11.0, 10.0])
            k.elbow[side] = 24.0
        wave = np.sin(TAU * phase)
        k.root = np.array([0.018 * wave, -0.024 - 0.006 * np.cos(2 * TAU * phase), 0.0])
        k.trunk["hips"] = np.array([3.0, -2.0 * wave, -5.0 * direction])
        k.trunk["chest"] = np.array([2.0, 2.0 * wave, -5.0 * direction])
        k.trunk["head"] = np.array([-3.0, 0.0, -14.0 * direction])
        return k

    return pose


def swim(phase):
    """Front crawl: body flat in the water, arms alternate, flutter kick."""
    k = Key()
    roll = 26.0 * np.sin(TAU * phase)
    k.root_turn = np.array([80.0, roll, 0.0])
    # Hips just under the surface, which is 1.42 m above the origin.
    k.shift = np.array([0.0, 1.12, 1.15])
    k.pin = {s: 0.0 for s in SIDES}
    k.trunk["neck"] = np.array([-24.0, 0.0, 0.0])
    k.trunk["head"] = np.array([-26.0, 0.0, -roll * 0.55])
    k.trunk["hips"] = np.array([0.0, 0.0, 0.0])
    for side in SIDES:
        sign = sign_of(side)
        p = (phase + (0.0 if side == R else 0.5)) % 1.0
        # 0 entry in front, pull until 0.55, recovery over the water.
        flex = curve(p, [(0.0, 172.0), (0.16, 150.0), (0.34, 92.0), (0.52, 8.0), (0.60, -22.0), (0.78, 60.0), (0.92, 150.0)])
        elbow = curve(p, [(0.0, 12.0), (0.16, 34.0), (0.34, 78.0), (0.52, 24.0), (0.64, 62.0), (0.80, 88.0), (0.94, 34.0)])
        abduct = curve(p, [(0.0, 6.0), (0.3, 16.0), (0.55, 12.0), (0.74, 46.0), (0.9, 22.0)])
        k.arm[side] = np.array([flex, abduct, 20.0])
        k.elbow[side] = elbow
        k.pronation[side] = 60.0
        k.wrist[side] = np.array([6.0, 0.0])
        k.fingers[side] = np.array([8.0, 8.0, 9.0, 10.0])
        k.spread[side] = 1.0
        beat = np.sin(TAU * (3 * phase) + (0 if side == R else np.pi))
        k.leg[side] = np.array([4.0 + 15.0 * beat, 3.0, 2.0])
        k.knee[side] = 16.0 + 14.0 * np.sin(TAU * 3 * phase + (0 if side == R else np.pi) - 1.0)
        k.foot[side] = np.array([-38.0, 4.0])
        del sign
    return k


def tread(phase):
    """Upright in the water: sculling hands, eggbeater legs."""
    k = Key()
    k.pin = {s: 0.0 for s in SIDES}
    k.root = np.array([0.0, 0.018 * np.sin(2 * TAU * phase), 0.0])
    k.trunk["hips"] = np.array([8.0, 0.0, 0.0])
    k.trunk["neck"] = np.array([-6.0, 0.0, 0.0])
    k.trunk["head"] = np.array([-8.0, 0.0, 0.0])
    for side in SIDES:
        p = TAU * phase + (0 if side == R else np.pi)
        k.arm[side] = np.array([34.0 + 5 * np.cos(p), 42.0 + 13.0 * np.sin(p), 42.0])
        k.elbow[side] = 62.0 + 12.0 * np.cos(p)
        k.pronation[side] = 78.0 + 18.0 * np.cos(p)
        k.wrist[side] = np.array([-10.0, 0.0])
        k.fingers[side] = np.array([8.0, 8.0, 10.0, 12.0])
        k.leg[side] = np.array([38.0 + 20.0 * np.sin(p), 22.0 + 7.0 * np.cos(p), 12.0])
        k.knee[side] = 62.0 + 30.0 * np.cos(p + 0.5)
        k.foot[side] = np.array([-18.0 + 14.0 * np.cos(p), 0.0])
    return k


CLIMB_STRIDE = 0.72


def climb(phase):
    """Ladder: opposite hand and foot move together, two rungs per cycle.
    The ladder is 0.42 m in front of the origin."""
    k = Key()
    step = CLIMB_STRIDE
    ladder = 0.42
    k.trunk["hips"] = np.array([8.0, 3.0 * np.sin(TAU * phase), 3.0 * np.cos(TAU * phase)])
    k.trunk["chest"] = np.array([2.0, -4.0 * np.sin(TAU * phase), -5.0 * np.cos(TAU * phase)])
    k.trunk["neck"] = np.array([-14.0, 0.0, 0.0])
    k.trunk["head"] = np.array([-12.0, 0.0, 0.0])
    k.root = np.array([0.018 * np.sin(TAU * phase), -0.02, -0.03])
    for side in SIDES:
        for limb, offset in (("foot", 0.0 if side == R else 0.5), ("hand", 0.5 if side == R else 0.0)):
            p = (phase + offset) % 1.0
            duty = 0.60
            if p < duty:
                travel = 0.5 - p / duty
                away = 0.0
            else:
                t = (p - duty) / (1 - duty)
                travel = -0.5 + t * t * (3 - 2 * t)
                away = np.sin(np.pi * t)
            travel *= step * duty
            if limb == "foot":
                k.feet[side] = np.array([0.10, 0.36 + travel, ladder - 0.05 - 0.10 * away, 6.0 + 20.0 * away, 4.0, 0.0])
            else:
                k.reach[side] = 1.0
                place = [0.17, 1.52 + travel, ladder - 0.045 - 0.05 * away]
                k.hands[side] = np.array(place + [0.75, -0.7, -0.25, -0.05, 0.75, 0.66, -0.1, -0.5, 0.85])
                grip = 58.0 - 34.0 * away
                k.fingers[side] = np.array([grip, grip, grip, grip])
                k.thumb[side] = np.array([28.0, 22.0, 34.0])
    return k


def crouch_idle(phase):
    k = CROUCH_STILL.copy()
    breath = np.sin(TAU * phase)
    k.trunk["chest"] = k.trunk["chest"] + (0.8 * breath, 0.0, 0.0)
    k.root = k.root + (0.0, 0.003 * breath, 0.0)
    return k


CROUCH_BACK = CROUCH.variant(front=0.33, strike=0.0, lift=30.0, stride=0.95, lean=8.0)
CROUCH_SIDE = CROUCH.variant(front=0.34, strike=-4.0, lift=34.0, stride=1.05, arm=5.0, elbow_swing=4.0, sway=0.0)


def _crouch_still():
    k = Key()
    k.root = np.array([0.0, -0.34, 0.06])
    k.feet[R] = np.array([0.13, 0.0, -0.10, 32.0, 14.0, 0.0])
    k.feet[L] = np.array([0.12, 0.0, 0.30, 0.0, 10.0, 0.0])
    k.trunk["hips"] = np.array([16.0, 0.0, 10.0])
    k.trunk["spine1"] = np.array([9.0, 0.0, -3.0])
    k.trunk["spine2"] = np.array([8.0, 0.0, -3.0])
    k.trunk["chest"] = np.array([5.0, 0.0, -4.0])
    k.trunk["neck"] = np.array([-16.0, 0.0, 0.0])
    k.trunk["head"] = np.array([-16.0, 0.0, 0.0])
    for side in SIDES:
        k.arm[side] = np.array([30.0, 14.0, 14.0])
        k.elbow[side] = 66.0
        k.fingers[side] = np.array([32.0, 36.0, 40.0, 42.0])
    return k


CROUCH_STILL = _crouch_still()


def clips(gender="male"):
    result = {}
    for name, gait in GAITS.items():
        result[name] = Curve(name, 1.0, lambda p, g=gait: g.key(p, gender))
    result["walk_back"] = Curve("walk_back", 1.0, lambda p: backward(BACKWARD, p, gender))
    result["crouch_walk"] = Curve("crouch_walk", 1.0, lambda p: CROUCH.key(p, gender))
    result["crouch_back"] = Curve("crouch_back", 1.0, lambda p: backward(CROUCH_BACK, p, gender))
    for name, sign in (("right", 1), ("left", -1)):
        turned = {"heading": 90.0 * sign, "pelvis": 52.0 * sign}
        walk, low = STRAFE.variant(**turned), CROUCH_SIDE.variant(**turned)
        result["strafe_" + name] = Curve("strafe_" + name, 1.0, lambda p, g=walk: g.key(p, gender))
        result["crouch_" + name] = Curve("crouch_" + name, 1.0, lambda p, g=low: g.key(p, gender))
        result["turn_" + name] = Curve("turn_" + name, 1.0, pivot(sign))
    result["crouch_idle"] = Curve("crouch_idle", 3.0, crouch_idle)
    result["swim"] = Curve("swim", 1.0, swim)
    result["swim_idle"] = Curve("swim_idle", 1.6, tread)
    result["climb"] = Curve("climb", 1.0, climb)
    return result


# Metres travelled per cycle at the male size, for the cadence in the game
# (degrees for the turns on the spot).
STRIDES = {name: gait.stride for name, gait in GAITS.items()}
STRIDES.update(walk_back=BACKWARD.stride, strafe_right=STRAFE.stride, strafe_left=STRAFE.stride)
STRIDES.update(crouch_walk=CROUCH.stride, crouch_back=CROUCH_BACK.stride)
STRIDES.update(crouch_right=CROUCH_SIDE.stride, crouch_left=CROUCH_SIDE.stride)
STRIDES.update(turn_right=TURN, turn_left=TURN, swim=1.9, climb=CLIMB_STRIDE)
SPEEDS = {name: gait.speed for name, gait in GAITS.items()}
