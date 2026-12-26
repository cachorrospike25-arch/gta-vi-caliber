"""Hand-keyed clips: idles, one-shots, reactions, everyday activities.

edit() changes a pose with short names, so a key fits on a few lines:
  hips, spine, neck, head = (lean forward, side bend right, turn left)
  r_/l_ + arm (flex, abduct, twist), elbow, pron, wrist, fist, thumb, clav,
  leg (flex, abduct, twist), knee, ankle, foot (out, height, forward, pitch,
  yaw, toe), pin 0..1, hand (x out, y up, z forward, elbow direction, fingers
  direction, palm direction) with reach 0..1.
"""

import numpy as np

from motion import SIDES, Curve, Key, Keyed, L, R, rig

TAU = 2 * np.pi


def fist(amount):
    """0 open hand, 1 closed around something, 1.25 fist."""
    a = np.clip(amount, 0, 1.4)
    fingers = np.array([12.0, 15.0, 18.0, 22.0]) * (1 - min(a, 1)) + np.array([66.0, 68.0, 70.0, 70.0]) * a
    thumb = np.array([10.0, 8.0, 12.0]) * (1 - min(a, 1)) + np.array([26.0, 34.0, 40.0]) * a
    return fingers, thumb


# How far the skin is from a joint: keeps bodies on the ground, not in it.
FLESH = {
    "hips": 0.10, "spine2": 0.12, "chest": 0.13, "head": 0.09, "upperarm.L": 0.055, "upperarm.R": 0.055,
    "forearm.L": 0.045, "forearm.R": 0.045, "hand.L": 0.035, "hand.R": 0.035, "shin.L": 0.055, "shin.R": 0.055,
    "foot.L": 0.055, "foot.R": 0.055, "toe.L": 0.025, "toe.R": 0.025,
}


def grounded(k, _time=0.0, _share=0.0):
    """While the feet are not pinned, the lowest part of the body touches
    the floor (rolling, falling, getting up)."""
    free = 1.0 - max(k.pin[L], k.pin[R])
    if free <= 0.0:
        return
    frame = k.solve(rig("male"))
    lowest = min(frame[name][1, 3] - radius for name, radius in FLESH.items())
    top = (frame["head"] @ np.array([0.0, 0.12, 0.0, 1.0]))[1] - 0.09
    k.shift = k.shift - np.array([0.0, min(lowest, top) * free, 0.0])


def edit(base, **changes):
    k = base.copy()
    for name, value in changes.items():
        side = {"r": R, "l": L}.get(name[0]) if name[1:2] == "_" else None
        field = name[2:] if side else name
        if side is None:
            if field == "spine":
                lean, bend, turn = value
                for part, share in (("spine1", 0.28), ("spine2", 0.36), ("chest", 0.36)):
                    k.trunk[part] = np.array([lean, bend, turn], float) * share
            elif field in ("hips", "neck", "head"):
                k.trunk[field] = np.array(value, float)
            elif field == "look":
                # Shared by neck and head: (down, tilt right, turn left).
                k.trunk["neck"] = np.array(value, float) * 0.4
                k.trunk["head"] = np.array(value, float) * 0.6
            elif field in ("root", "root_turn", "shift"):
                setattr(k, field, np.array(value, float))
            elif field == "arms":
                for s in SIDES:
                    k.arm[s] = np.array(value, float)
            elif field == "elbows":
                for s in SIDES:
                    k.elbow[s] = float(value)
            elif field == "pins":
                for s in SIDES:
                    k.pin[s] = float(value)
            else:
                raise KeyError(name)
            continue
        if field == "fist":
            k.fingers[side], k.thumb[side] = fist(value)
        elif field == "clav":
            k.clavicle[side] = np.array(value, float)
        elif field == "pron":
            k.pronation[side] = float(value)
        elif field == "ankle":
            k.foot[side] = np.array(value, float)
        elif field == "foot":
            k.feet[side] = np.array(value, float)
        elif field == "hand":
            k.hands[side] = np.array(value, float)
            k.reach[side] = 1.0
        elif field in ("elbow", "knee", "pin", "reach", "spread"):
            getattr(k, field)[side] = float(value)
        elif field in ("arm", "wrist", "leg", "fingers", "thumb"):
            getattr(k, field)[side] = np.array(value, float)
        else:
            raise KeyError(name)
    return k


def stand():
    """Relaxed, weight a little more on the right leg."""
    return edit(
        Key(),
        root=(0.022, -0.012, 0.0),
        hips=(2.0, -2.2, 4.0),
        spine=(1.0, 3.0, -4.0),
        look=(0.0, -0.8, 0.0),
        r_foot=(0.095, 0, 0.085, 0, 9, 0),
        l_foot=(0.115, 0, 0.145, 0, 14, 0),
        r_arm=(1.0, 8.0, 12.0),
        l_arm=(3.0, 9.0, 12.0),
        r_elbow=16.0,
        l_elbow=20.0,
        r_pron=16.0,
        l_pron=16.0,
    )


STAND = stand()


def breathing(k, time, _share, rate=0.24, depth=1.0):
    """Layered over keyed idles so nobody is ever frozen."""
    wave = np.sin(TAU * rate * time)
    k.trunk["chest"] = k.trunk["chest"] + (-0.9 * depth * wave, 0, 0)
    k.trunk["neck"] = k.trunk["neck"] + (0.6 * depth * wave, 0, 0)
    for side in SIDES:
        k.clavicle[side] = k.clavicle[side] + (0.9 * depth * wave, 0)
        k.arm[side] = k.arm[side] + (0.0, 0.5 * wave, 0.0)


def looped(name, keys, rate=None):
    """Closes the cycle and breathes in a whole number of breaths."""
    length = keys[-1][0]
    cycles = max(round(length * (rate or 0.25)), 1)
    return Keyed(name, keys, True, lambda k, t, s: breathing(k, t, s, cycles / length))


def idle():
    b = STAND
    return looped("idle", [
        (0.0, b),
        (2.0, edit(b, root=(0.016, -0.013, 0.004), look=(1.0, 0.5, 5.0))),
        (4.0, edit(b, root=(0.026, -0.012, -0.004), look=(0.0, -1.0, -4.0))),
        (6.0, b),
    ])


def idle_shift():
    b = STAND
    other = edit(
        b, root=(-0.030, -0.014, 0.004), hips=(2.0, 3.2, -4.0), spine=(1.5, -4.0, 5.0), look=(2.0, 2.0, 12.0),
        r_arm=(4.0, 9.0, 12.0), l_arm=(0.0, 8.0, 12.0),
    )
    return looped("idle_shift", [
        (0.0, b), (2.2, edit(b, look=(-1.0, 0.0, -22.0))), (3.2, edit(b, look=(0.0, 0.0, -18.0))), (4.4, other),
        (6.6, edit(other, look=(3.0, 1.0, 26.0))), (7.6, other), (9.0, b),
    ])


def arms_crossed():
    b = edit(
        STAND, spine=(-1.0, 3.0, -3.0),
        r_hand=(-0.085, 1.165, 0.200, 0.9, -0.55, -0.05, -0.93, 0.18, 0.05, 0.05, -0.15, -1.0), r_fist=0.35,
        l_hand=(-0.110, 1.215, 0.235, 0.9, -0.55, -0.05, -0.90, -0.10, -0.25, -0.20, -0.1, -1.0), l_fist=0.25,
    )
    return looped("arms_crossed", [
        (0.0, b), (2.5, edit(b, look=(0.0, 1.0, 16.0), root=(0.012, -0.012, 0.0))),
        (5.0, edit(b, look=(2.0, -1.0, -14.0))), (7.0, b),
    ])


def hands_behind():
    """Guard, waiter, policeman on watch."""
    b = edit(
        STAND, root=(0, -0.010, 0), hips=(0, 0, 0), spine=(-3.0, 0, 0), look=(0, 0, 0),
        r_foot=(0.14, 0, 0.10, 0, 12, 0), l_foot=(0.14, 0, 0.10, 0, 12, 0),
        r_hand=(0.030, 0.93, -0.215, 0.9, 0.1, -0.7, -0.75, -0.62, -0.1, 0.0, 0.1, -1.0), r_fist=0.4,
        l_hand=(0.030, 0.96, -0.190, 0.9, 0.1, -0.7, -0.75, -0.62, -0.1, 0.0, 0.1, -1.0), l_fist=0.5,
    )
    return looped("hands_behind", [
        (0.0, b), (2.0, edit(b, look=(0, 0, 24.0))), (3.2, edit(b, look=(0, 0, 22.0))),
        (5.0, edit(b, look=(0, 0, -24.0))), (6.4, edit(b, look=(0, 0, -20.0))), (8.0, b),
    ])


def talk(name, seed):
    """Open-hand gestures that rise on stress and rest in between."""
    random = np.random.RandomState(seed)
    b = edit(
        STAND, r_arm=(24.0, 12.0, 26.0), r_elbow=72.0, r_pron=48.0, r_fist=0.12,
        l_arm=(16.0, 10.0, 24.0), l_elbow=62.0, l_pron=40.0, l_fist=0.18,
    )
    keys, t = [(0.0, b)], 0.0
    while t < 4.6:
        t += random.uniform(0.38, 0.75)
        lead = random.uniform(-1, 1)
        up = random.uniform(0.2, 1.0)
        r_up, l_up = up * np.clip(0.7 + lead, 0.1, 1), up * np.clip(0.7 - lead, 0.1, 1)
        keys.append((t, edit(
            b,
            r_arm=(24 + 20 * r_up, 12 + 12 * r_up, 26 - 22 * r_up), r_elbow=72 + 16 * r_up, r_pron=48 + 38 * r_up,
            r_wrist=(-14.0 * r_up, 4.0), r_fist=0.05 + 0.15 * random.uniform(),
            l_arm=(16 + 20 * l_up, 10 + 13 * l_up, 24 - 20 * l_up), l_elbow=62 + 20 * l_up, l_pron=40 + 42 * l_up,
            l_wrist=(-14.0 * l_up, 4.0), l_fist=0.05 + 0.15 * random.uniform(),
            spine=(1 + 3 * up, 3 - 2 * lead, -4 + 5 * lead), look=(4 * up - 2, 2.5 * lead, 5 * lead),
            root=(0.022 - 0.010 * lead, -0.012, 0.004 * up),
        )))
    keys.append((t + 0.6, b))
    return looped(name, keys, 0.3)


def listen():
    b = edit(STAND, look=(2.0, 3.0, 4.0))
    nod = edit(b, look=(9.0, 3.0, 4.0))
    return looped("listen", [
        (0.0, b), (1.2, b), (1.45, nod), (1.7, b), (1.95, edit(nod, look=(7.0, 3.0, 4.0))), (2.2, b),
        (4.0, edit(b, look=(0.0, -3.0, -3.0), root=(0.012, -0.012, 0.0))), (5.6, b),
    ])


PHONE_HAND = (0.035, 1.245, 0.285, 0.75, -0.9, -0.1, -0.42, 0.62, 0.66, -0.55, 0.30, -0.78)


def phone_text():
    """Reading and typing with the thumb."""
    b = edit(
        STAND, spine=(5.0, 2.0, -3.0), look=(27.0, 0.0, -3.0), r_hand=PHONE_HAND, r_fist=0.55,
        r_thumb=(16.0, 14.0, 26.0),
    )
    tap = edit(b, r_thumb=(24.0, 26.0, 18.0))
    keys = [(0.0, b)]
    for t in (0.5, 0.95, 1.3, 2.1, 2.5, 3.6, 4.0):
        keys += [(t - 0.14, b), (t, tap), (t + 0.14, b)]
    keys += [(5.2, edit(b, look=(4.0, 0.0, 10.0))), (6.0, edit(b, look=(4.0, 0.0, 12.0))), (7.0, b)]
    return looped("phone_text", keys)


EAR_HAND = (0.115, 1.575, 0.045, 0.95, -0.75, 0.55, -0.12, 0.93, -0.34, -0.95, -0.10, 0.10)


def phone_call():
    b = edit(STAND, r_hand=EAR_HAND, r_fist=0.55, look=(1.0, 6.0, -3.0), l_arm=(6.0, 9.0, 16.0))
    return looped("phone_call", [
        (0.0, b), (1.4, edit(b, look=(3.0, 7.0, 10.0), l_arm=(26.0, 14.0, 10.0), l_elbow=76.0, l_pron=70.0, l_fist=0.05)),
        (2.0, edit(b, look=(0.0, 5.0, 8.0), l_arm=(20.0, 12.0, 14.0), l_elbow=66.0, l_pron=60.0)),
        (3.4, edit(b, root=(0.010, -0.012, 0.0))), (4.8, edit(b, look=(4.0, 8.0, -14.0))), (6.0, b),
    ])


# --- seats: the origin is the point where the hips touch the cushion --------------

SEAT = 0.115  # hip joints above the cushion


def seated(**changes):
    """Feet hang 0.45 m below the seat; the root is lowered onto the origin."""
    b = Key()
    drop = -0.932 + SEAT
    # Everything is keyed standing on the floor and then shifted down.
    b.pin = {s: 0.0 for s in SIDES}
    b.root = np.array([0.0, drop, 0.02])
    b.trunk["hips"] = np.array([-6.0, 0.0, 0.0])
    for side in SIDES:
        b.leg[side] = np.array([84.0, 7.0, 4.0])
        b.knee[side] = 84.0
        b.foot[side] = np.array([2.0, 0.0])
        b.arm[side] = np.array([26.0, 10.0, 28.0])
        b.elbow[side] = 62.0
        b.pronation[side] = 72.0
        b.fingers[side] = fist(0.25)[0]
    b = edit(b, spine=(7.0, 0.0, 0.0), look=(-2.0, 0.0, 0.0))
    return edit(b, **changes)


def sit():
    b = seated()
    lean = seated(spine=(2.0, 2.0, -5.0), look=(0.0, 1.0, 20.0), r_knee=76.0, r_leg=(82.0, 11.0, 6.0))
    return looped("sit", [
        (0.0, b), (2.6, seated(look=(3.0, 1.0, -18.0))), (4.6, lean), (6.0, lean), (8.0, b),
    ])


def sit_talk():
    b = seated(spine=(10.0, 0.0, 0.0))
    return looped("sit_talk", [
        (0.0, b),
        (0.7, edit(b, r_arm=(42.0, 14.0, 12.0), r_elbow=74.0, r_pron=88.0, look=(2.0, 3.0, 6.0))),
        (1.3, edit(b, r_arm=(34.0, 12.0, 18.0), r_elbow=66.0, r_pron=80.0)),
        (2.1, edit(b, l_arm=(44.0, 15.0, 10.0), l_elbow=76.0, l_pron=90.0, r_arm=(36.0, 12.0, 16.0), look=(0.0, -3.0, -5.0))),
        (2.9, edit(b, spine=(5.0, 0.0, 4.0))), (4.4, b),
    ])


def sit_phone():
    b = seated(
        spine=(15.0, 0.0, 0.0), look=(26.0, 0.0, 0.0), r_arm=(40.0, 6.0, 44.0), r_elbow=92.0, r_pron=30.0, r_fist=0.5,
        l_arm=(30.0, 8.0, 34.0), l_elbow=58.0,
    )
    tap = edit(b, r_thumb=(26.0, 26.0, 16.0))
    return looped("sit_phone", [(0.0, b), (0.9, b), (1.05, tap), (1.2, b), (2.0, b), (2.15, tap), (2.3, b), (5.0, b)])


def driving(steer, name):
    """Hands on a wheel 0.36 m wide, seen from the seat."""
    b = seated(
        hips=(-14.0, 0.0, 0.0), spine=(2.0, -2.0 * steer, 3.0 * steer), look=(6.0, 0.0, 9.0 * steer),
        r_leg=(76.0, 5.0, 6.0), r_knee=56.0, l_leg=(74.0, 9.0, 8.0), l_knee=62.0, r_ankle=(12.0, 0), l_ankle=(10.0, 0),
    )
    angle = np.radians(62.0 * steer)
    for side, sign in ((R, 1.0), (L, -1.0)):
        # Wheel centre 0.42 m ahead of the hips and 0.36 m above the seat.
        a = np.arctan2(0.05, 1.0 * sign) + angle
        x, y = 0.185 * np.cos(a), 0.185 * np.sin(a)
        out = x * sign
        place = (out, 0.415 + y * 0.93, 0.415 + y * 0.30)
        b.hands[side] = np.array(place + (0.55, -1.0, -0.15, -0.30, 0.72, 0.55, -0.62, -0.42, 0.50))
        b.reach[side] = 1.0
        b.fingers[side], b.thumb[side] = fist(0.92)
    return looped(name, [(0.0, b), (2.0, edit(b, look=(6.0, 0.0, 9.0 * steer + 3.0))), (4.0, b)])


def riding(steer, name):
    """Motorbike or scooter: feet on pegs, hands on wide grips."""
    b = seated(
        hips=(14.0, 0.0, 0.0), spine=(18.0, 0.0, 2.0 * steer), look=(-24.0, 0.0, 10.0 * steer),
        r_leg=(66.0, 17.0, 8.0), l_leg=(66.0, 17.0, 8.0), r_knee=92.0, l_knee=92.0, r_ankle=(8.0, 0), l_ankle=(8.0, 0),
    )
    for side, sign in ((R, 1.0), (L, -1.0)):
        ahead = 0.52 - 0.07 * steer * sign
        b.hands[side] = np.array(
            (0.325, 0.335, ahead, 0.75, -0.35, -0.7, -0.12, 0.10, 1.0, 0.0, -1.0, 0.12)
        )
        b.reach[side] = 1.0
        b.fingers[side], b.thumb[side] = fist(0.95)
    return looped(name, [(0.0, b), (2.0, edit(b, look=(-24.0, 0.0, 10.0 * steer - 3.0))), (4.0, b)])


# --- moving one-shots ----------------------------------------------------------------


def jump():
    dip = edit(
        STAND, root=(0, -0.17, 0.0), hips=(18.0, 0, 0), spine=(16.0, 0, 0), look=(-14.0, 0, 0),
        r_arm=(-38.0, 14.0, 0), l_arm=(-38.0, 14.0, 0), elbows=28.0,
        r_foot=(0.10, 0, 0.09, 0, 8, 0), l_foot=(0.10, 0, 0.12, 0, 8, 0),
    )
    push = edit(
        dip, root=(0, 0.075, 0.0), hips=(4.0, 0, 0), spine=(-2.0, 0, 0), look=(-4.0, 0, 0),
        r_arm=(96.0, 20.0, 10.0), l_arm=(96.0, 20.0, 10.0), elbows=52.0,
        r_foot=(0.10, 0.0, 0.05, 62, 6, 0), l_foot=(0.10, 0.0, 0.07, 62, 6, 0),
    )
    return Keyed("jump", [(0.0, STAND), (0.10, dip), (0.22, push), (0.42, airborne())])


def airborne():
    return edit(
        STAND, pins=0.0, root=(0, 0.0, 0), hips=(8.0, 0, 0), spine=(8.0, 0, 0), look=(-8.0, 0, 0),
        r_arm=(38.0, 38.0, 10.0), l_arm=(26.0, 44.0, 10.0), r_elbow=48.0, l_elbow=52.0,
        r_leg=(44.0, 5.0, 4.0), r_knee=62.0, l_leg=(8.0, 6.0, 4.0), l_knee=40.0, r_ankle=(-14, 0), l_ankle=(-24, 0),
    )


def air():
    b = airborne()
    other = edit(b, r_arm=(30.0, 46.0, 10.0), l_arm=(34.0, 36.0, 10.0), r_leg=(36.0, 6.0, 4.0), l_leg=(15.0, 5.0, 4.0))
    return Keyed("air", [(0.0, b), (0.5, other), (1.0, b)], True)


def land():
    hit = edit(
        STAND, root=(0, -0.24, 0.0), hips=(24.0, 0, 0), spine=(22.0, 0, 0), look=(-20.0, 0, 0),
        r_arm=(20.0, 30.0, 8.0), l_arm=(16.0, 32.0, 8.0), elbows=44.0,
        r_foot=(0.12, 0, 0.14, 0, 10, 0), l_foot=(0.12, 0, 0.06, 0, 12, 0),
    )
    first = edit(hit, root=(0, -0.05, 0.0), hips=(8.0, 0, 0), spine=(10.0, 0, 0), look=(-6.0, 0, 0))
    return Keyed("land", [(0.0, first), (0.10, hit), (0.24, edit(hit, root=(0, -0.20, 0))), (0.50, STAND)])


def roll():
    """Shoulder roll forward; the body stays over the moving origin."""
    tuck = edit(
        STAND, pins=0.0, root=(0, 0.0, 0), hips=(20.0, 0, 0), spine=(62.0, 0, 0), look=(48.0, 0, 0),
        r_leg=(116.0, 9.0, 4.0), l_leg=(112.0, 9.0, 4.0), r_knee=124.0, l_knee=122.0,
        r_arm=(72.0, 14.0, 20.0), l_arm=(70.0, 14.0, 20.0), elbows=84.0,
    )
    dive = edit(
        STAND, pins=0.0, root=(0, -0.42, 0), hips=(52.0, 0, 0), spine=(40.0, 0, 0), look=(20.0, 0, 0),
        r_leg=(70.0, 8.0, 4.0), l_leg=(38.0, 8.0, 4.0), r_knee=92.0, l_knee=78.0,
        r_arm=(112.0, 16.0, 16.0), l_arm=(104.0, 16.0, 16.0), elbows=42.0,
    )

    def turned(pose, angle, height):
        k = pose.copy()
        k.root_turn = np.array([angle, 0.0, 0.0])
        # Keep the middle of the body above the origin at `height`.
        a = np.radians(angle)
        middle = np.array([0.0, 0.95 + k.root[1], -0.14])
        moved = np.array([0.0, middle[1] * np.cos(a) + middle[2] * np.sin(a), -middle[1] * np.sin(a) + middle[2] * np.cos(a)])
        k.shift = np.array([0.0, height - moved[1], -moved[2]])
        return k

    rise = edit(
        STAND, root=(0, -0.30, 0.04), hips=(28.0, 0, 0), spine=(22.0, 0, 0), look=(-18.0, 0, 0),
        r_foot=(0.12, 0, 0.30, 0, 8, 0), l_foot=(0.12, 0, -0.10, 34, 8, 0), arms=(20.0, 20.0, 10.0), elbows=50.0,
    )
    rise.root_turn = np.array([360.0, 0.0, 0.0])
    end = STAND.copy()
    end.root_turn = np.array([360.0, 0.0, 0.0])
    return Keyed("roll", [
        (0.0, STAND), (0.12, turned(dive, 18.0, 0.50)), (0.26, turned(tuck, 110.0, 0.36)),
        (0.40, turned(tuck, 215.0, 0.33)), (0.52, turned(tuck, 305.0, 0.40)), (0.64, rise), (0.85, end),
    ], over=grounded)


def vault():
    """One hand on the obstacle, legs swing over it."""
    reach = edit(
        STAND, root=(0, -0.06, 0), hips=(22.0, 0, 0), spine=(18.0, 0, 0), look=(-12.0, 0, 0),
        r_arm=(62.0, 14.0, 0), l_arm=(58.0, 14.0, 0), elbows=24.0, r_wrist=(-50.0, 0), l_wrist=(-50.0, 0),
        r_foot=(0.08, 0.0, 0.0, 40, 6, 0), l_foot=(0.08, 0.0, 0.26, 0, 6, 0),
    )
    over = edit(
        STAND, pins=0.0, root=(0, 0.10, 0), hips=(36.0, -14.0, 10.0), spine=(16.0, 10.0, 0), look=(-24.0, 0, 0),
        l_arm=(28.0, 14.0, 0), l_elbow=8.0, l_wrist=(-72.0, 0), r_arm=(46.0, 52.0, 0), r_elbow=40.0,
        r_leg=(86.0, 24.0, 0), r_knee=52.0, l_leg=(64.0, -4.0, 0), l_knee=92.0,
    )
    down = edit(
        STAND, pins=0.0, root=(0, 0.02, 0), hips=(16.0, 0, 0), spine=(14.0, 0, 0), look=(-10.0, 0, 0),
        r_leg=(52.0, 6.0, 0), r_knee=36.0, l_leg=(14.0, 6.0, 0), l_knee=54.0, arms=(24.0, 34.0, 0), elbows=40.0,
    )
    return Keyed("vault", [(0.0, STAND), (0.12, reach), (0.34, over), (0.52, down), (0.75, STAND)])


def climb_up():
    """Pulls up onto a ledge: hands high, chest over, one knee, stand."""
    hang = edit(
        STAND, pins=0.0, root=(0, -0.02, 0.02), hips=(2.0, 0, 0), spine=(-4.0, 0, 0), look=(-26.0, 0, 0),
        r_arm=(158.0, 10.0, 0), l_arm=(158.0, 10.0, 0), elbows=38.0, r_wrist=(-20.0, 0), l_wrist=(-20.0, 0),
        r_leg=(34.0, 6.0, 0), r_knee=62.0, l_leg=(12.0, 6.0, 0), l_knee=30.0,
    )
    press = edit(
        STAND, pins=0.0, root=(0, 0.02, 0), hips=(40.0, 0, 0), spine=(24.0, 0, 0), look=(-34.0, 0, 0),
        r_arm=(24.0, 20.0, 10.0), l_arm=(24.0, 20.0, 10.0), elbows=36.0, r_wrist=(-74.0, 0), l_wrist=(-74.0, 0),
        r_leg=(104.0, 14.0, 0), r_knee=110.0, l_leg=(10.0, 6.0, 0), l_knee=24.0,
    )
    knee = edit(
        STAND, root=(0, -0.38, 0.02), hips=(34.0, 0, 0), spine=(24.0, 0, 0), look=(-26.0, 0, 0),
        r_foot=(0.12, 0, 0.32, 0, 8, 0), l_foot=(0.10, 0.02, -0.22, 48, 4, 0), arms=(28.0, 16.0, 0), elbows=30.0,
    )
    return Keyed("climb_up", [(0.0, hang), (0.34, press), (0.62, knee), (1.0, STAND)])


# --- blows, hits, falls ----------------------------------------------------------------

GUARD = edit(
    STAND, root=(0, -0.055, 0.0), hips=(6.0, 0, -24.0), spine=(9.0, 0, -8.0), look=(-2.0, 0, 28.0),
    r_foot=(0.15, 0, -0.10, 10, 26, 0), l_foot=(0.12, 0, 0.27, 0, 6, 0),
    r_arm=(52.0, 12.0, 26.0), r_elbow=128.0, r_pron=42.0, r_fist=1.2, r_wrist=(0, 0),
    l_arm=(66.0, 10.0, 20.0), l_elbow=106.0, l_pron=46.0, l_fist=1.2, l_wrist=(0, 0),
)


def punch():
    wind = edit(GUARD, hips=(5.0, 0, -36.0), spine=(8.0, 0, -18.0), r_arm=(30.0, 16.0, 20.0), r_elbow=134.0)
    strike = edit(
        GUARD, root=(-0.02, -0.075, -0.09), hips=(9.0, 0, 16.0), spine=(12.0, 0, 26.0), look=(-6.0, 0, -36.0),
        r_foot=(0.13, 0, -0.10, 34, 2, 0), r_clav=(4.0, 16.0),
        r_arm=(88.0, 6.0, 64.0), r_elbow=8.0, r_pron=84.0, l_arm=(56.0, 14.0, 24.0), l_elbow=126.0,
    )
    return Keyed("punch", [(0.0, GUARD), (0.09, wind), (0.19, strike), (0.26, strike), (0.48, GUARD)])


def punch_left():
    strike = edit(
        GUARD, root=(0.01, -0.070, -0.07), hips=(7.0, 0, -34.0), spine=(9.0, 0, -20.0), look=(-4.0, 0, 48.0),
        l_clav=(4.0, 16.0), l_arm=(90.0, 4.0, 60.0), l_elbow=6.0, l_pron=84.0,
    )
    return Keyed("punch_left", [(0.0, GUARD), (0.06, edit(GUARD, l_elbow=120.0)), (0.14, strike), (0.20, strike), (0.40, GUARD)])


def kick():
    chamber = edit(
        GUARD, root=(-0.05, -0.04, -0.02), r_pin=0.0, r_leg=(94.0, 8.0, 0), r_knee=112.0, r_ankle=(4.0, 0),
        hips=(-6.0, 0, -4.0), spine=(12.0, 0, 0), look=(-4.0, 0, 6.0), l_foot=(0.06, 0, 0.12, 0, 22, 0),
    )
    out = edit(
        chamber, hips=(-24.0, 0, 6.0), spine=(18.0, 0, 6.0), r_leg=(100.0, 4.0, 0), r_knee=10.0, r_ankle=(12.0, 0),
        r_arm=(20.0, 26.0, 10.0), l_arm=(64.0, 26.0, 20.0), root=(-0.05, -0.02, -0.05),
    )
    return Keyed("kick", [(0.0, GUARD), (0.17, chamber), (0.28, out), (0.36, out), (0.48, chamber), (0.72, GUARD)])


def swing():
    """Bat, bar or tool from over the right shoulder to the left."""
    ready = edit(
        GUARD, hips=(4.0, 0, -36.0), spine=(4.0, 4.0, -34.0), look=(-2.0, 0, 52.0), r_arm=(64.0, 66.0, -44.0),
        r_elbow=104.0, r_pron=20.0, r_fist=1.0, l_arm=(70.0, -6.0, 40.0), l_elbow=88.0, r_wrist=(0, 18.0),
    )
    hit = edit(
        GUARD, root=(-0.02, -0.09, -0.08), hips=(10.0, 0, 14.0), spine=(16.0, -3.0, 22.0), look=(-8.0, 0, -28.0),
        r_foot=(0.13, 0, -0.10, 32, 4, 0), r_arm=(80.0, 14.0, 30.0), r_elbow=22.0, r_pron=70.0, r_fist=1.0,
        l_arm=(34.0, 22.0, 20.0), l_elbow=92.0, r_wrist=(0, -20.0),
    )
    through = edit(
        hit, hips=(12.0, 0, 26.0), spine=(20.0, -6.0, 36.0), r_arm=(58.0, -30.0, 40.0), r_elbow=36.0, look=(-8.0, 0, -44.0),
    )
    return Keyed("swing", [(0.0, GUARD), (0.17, ready), (0.30, hit), (0.40, through), (0.66, GUARD)])


def block():
    up = edit(
        GUARD, root=(0, -0.09, 0.03), spine=(16.0, 0, -8.0), look=(8.0, 0, 26.0), r_arm=(92.0, 4.0, 30.0), r_elbow=122.0,
        l_arm=(98.0, 4.0, 30.0), l_elbow=118.0,
    )
    return Keyed("block", [(0.0, GUARD), (0.08, up), (0.32, up), (0.50, GUARD)])


def hit():
    back = edit(
        STAND, root=(0.01, -0.045, 0.045), hips=(-4.0, 3.0, 14.0), spine=(-14.0, 8.0, 26.0), look=(16.0, -8.0, -18.0),
        r_arm=(-6.0, 30.0, 0), l_arm=(8.0, 26.0, 20.0), r_elbow=34.0, l_elbow=58.0, r_clav=(8, -8),
    )
    return Keyed("hit", [(0.0, STAND), (0.08, back), (0.20, edit(back, spine=(-4.0, 6.0, 16.0))), (0.48, STAND)])


def stumble():
    """Pushed back: two quick steps to catch the balance."""
    a = edit(
        STAND, root=(0.02, -0.07, 0.10), hips=(-10.0, 4.0, 10.0), spine=(16.0, 5.0, 8.0), look=(4.0, 0, -8.0),
        r_foot=(0.14, 0.04, -0.12, 10, 18, 0), l_foot=(0.12, 0, 0.22, -8, 12, 0),
        r_arm=(28.0, 58.0, 0), l_arm=(40.0, 48.0, 0), r_elbow=42.0, l_elbow=52.0,
    )
    b = edit(
        STAND, root=(-0.02, -0.12, 0.10), hips=(4.0, -5.0, -12.0), spine=(20.0, -7.0, -8.0), look=(-10.0, 0, 8.0),
        r_foot=(0.15, 0, -0.10, 6, 20, 0), l_foot=(0.16, 0.03, 0.02, 12, 20, 0),
        r_arm=(18.0, 46.0, 0), l_arm=(10.0, 62.0, 0), r_elbow=50.0, l_elbow=34.0,
    )
    c = edit(
        STAND, root=(0.0, -0.08, 0.05), hips=(10.0, 0, 0), spine=(14.0, 0, 0), look=(-12.0, 0, 0),
        r_foot=(0.14, 0, -0.02, 0, 16, 0), l_foot=(0.16, 0, 0.14, 0, 18, 0), arms=(14.0, 26.0, 0), elbows=40.0,
    )
    return Keyed("stumble", [(0.0, STAND), (0.14, a), (0.36, b), (0.58, c), (0.90, STAND)])


def lying(**changes):
    """On the back, one knee up. The hips are 0.10 m above the ground."""
    b = edit(
        Key(), pins=0.0, hips=(-2.0, 0, 4.0), spine=(4.0, 0, -6.0), look=(-4.0, 0, 26.0),
        r_leg=(10.0, 12.0, 24.0), r_knee=16.0, l_leg=(38.0, 14.0, 30.0), l_knee=70.0, r_ankle=(-24.0, 0), l_ankle=(-20.0, 0),
        r_arm=(18.0, 52.0, -20.0), r_elbow=38.0, r_pron=60.0, l_arm=(-2.0, 34.0, 20.0), l_elbow=62.0, l_pron=30.0,
    )
    b.root_turn = np.array([-90.0, 0.0, 0.0])
    b.shift = np.array([0.0, 0.105, -0.55])
    return edit(b, **changes)


def fall():
    """Knees give way, sits back and rolls onto the back."""
    give = edit(
        STAND, root=(0.02, -0.26, 0.10), hips=(6.0, 6.0, 12.0), spine=(24.0, 8.0, 10.0), look=(18.0, 6.0, 0),
        r_foot=(0.12, 0, 0.10, 12, 12, 0), l_foot=(0.16, 0, 0.20, 0, 24, 0),
        r_arm=(-14.0, 40.0, 0), l_arm=(20.0, 44.0, 0), elbows=40.0,
    )
    sitting = edit(
        STAND, pins=0.0, root=(0, 0, 0), hips=(0, 0, 0), spine=(26.0, 0, 6.0), look=(14.0, 0, 6.0),
        r_leg=(66.0, 12.0, 14.0), r_knee=74.0, l_leg=(74.0, 16.0, 20.0), l_knee=98.0,
        r_arm=(-34.0, 44.0, 0), l_arm=(-26.0, 48.0, 0), elbows=22.0, r_wrist=(-40.0, 0), l_wrist=(-40.0, 0),
    )
    sitting.root_turn = np.array([-24.0, 0, 0])
    sitting.shift = np.array([0.0, -0.76, -0.10])
    flat = lying()
    bounce = edit(flat, look=(16.0, 0, 20.0), l_arm=(10.0, 50.0, 0), r_arm=(30.0, 62.0, -20.0))
    return Keyed("fall", [(0.0, STAND), (0.22, give), (0.50, sitting), (0.78, bounce), (1.10, flat)], over=grounded)


def lie():
    b = lying()
    return looped("lie", [(0.0, b), (2.2, edit(b, look=(-2.0, 0, 18.0))), (4.4, b)], 0.45)


def get_up():
    side = lying(
        hips=(16.0, 0, 18.0), spine=(34.0, 0, 22.0), look=(20.0, 0, 10.0), r_leg=(62.0, 6.0, 0), r_knee=96.0,
        l_leg=(84.0, 8.0, 0), l_knee=112.0, r_arm=(-20.0, 40.0, 0), r_elbow=60.0, l_arm=(60.0, 6.0, 20.0), l_elbow=50.0,
    )
    side.root_turn = np.array([-46.0, -18.0, 0.0])
    side.shift = np.array([0.0, -0.60, -0.42])
    crouched = edit(
        STAND, root=(0.0, -0.52, 0.02), hips=(46.0, 0, 6.0), spine=(34.0, 0, -4.0), look=(-10.0, 0, 0),
        r_foot=(0.14, 0, -0.10, 40, 10, 0), l_foot=(0.15, 0, 0.28, 0, 12, 0),
        r_arm=(58.0, 14.0, 0), r_elbow=12.0, r_wrist=(-46.0, 0), l_arm=(34.0, 18.0, 20.0), l_elbow=52.0,
    )
    half = edit(
        crouched, root=(0.0, -0.20, 0.0), hips=(30.0, 0, 4.0), spine=(26.0, 0, 0), look=(-14.0, 0, 0),
        r_arm=(28.0, 14.0, 10.0), r_elbow=40.0, r_wrist=(0, 0), l_arm=(26.0, 14.0, 20.0), l_elbow=56.0,
    )
    return Keyed("get_up", [(0.0, lying()), (0.45, side), (0.95, crouched), (1.30, half), (1.75, STAND)], over=grounded)


# --- hands: upper body layer --------------------------------------------------------------


def wave():
    up = edit(
        STAND, r_arm=(64.0, 74.0, -52.0), r_elbow=84.0, r_pron=70.0, r_fist=0.0, r_wrist=(-8.0, 0), spine=(0, 4.0, -4.0),
        look=(-2.0, 2.0, 0),
    )
    out = edit(up, r_arm=(64.0, 82.0, -40.0), r_elbow=62.0)
    keys = [(0.0, STAND), (0.32, up)]
    for i in range(3):
        keys += [(0.50 + i * 0.36, out), (0.68 + i * 0.36, up)]
    return Keyed("wave", keys + [(1.85, STAND)])


def interact():
    """Reaches forward at waist height: buttons, doors, handing over."""
    out = edit(
        STAND, spine=(7.0, 0, 9.0), look=(12.0, 0, -4.0), r_hand=(0.13, 1.10, 0.52, 0.6, -0.8, -0.3, -0.10, 0.12, 1.0, -0.75, -0.6, 0.1),
        r_fist=0.35, root=(0.012, -0.014, -0.02),
    )
    start = edit(out, spine=(1.0, 3.0, -4.0), look=(2.0, 0, 0), root=(0.022, -0.012, 0), r_reach=0.0)
    return Keyed("interact", [(0.0, edit(start)), (0.26, out), (0.42, edit(out, r_fist=0.75)), (0.75, start)])


def pickup():
    low = edit(
        STAND, root=(0.02, -0.40, 0.03), hips=(38.0, 0, 6.0), spine=(34.0, 0, 8.0), look=(2.0, 0, -6.0),
        r_foot=(0.13, 0, -0.06, 30, 10, 0), l_foot=(0.13, 0, 0.26, 0, 12, 0),
        r_arm=(62.0, 6.0, 0), r_elbow=8.0, r_fist=0.1, l_arm=(40.0, 14.0, 20.0), l_elbow=64.0,
    )
    grab = edit(low, r_fist=0.9)
    return Keyed("pickup", [(0.0, STAND), (0.36, low), (0.50, grab), (0.98, edit(STAND, r_fist=0.7)), (1.1, STAND)])


def drink():
    cup = edit(STAND, r_arm=(26.0, 14.0, 34.0), r_elbow=96.0, r_pron=30.0, r_fist=0.85)
    sip = edit(
        cup, r_hand=(0.045, 1.475, 0.165, 0.95, -0.65, 0.1, -0.55, 0.72, -0.10, -0.55, -0.25, -0.75), r_fist=0.85,
        look=(-13.0, 0, 0),
    )
    rest = edit(sip, r_reach=0.0, look=(0, 0, 0))
    return Keyed("drink", [(0.0, STAND), (0.45, rest), (0.85, sip), (1.55, edit(sip, look=(-18.0, 0, 0))), (2.0, rest), (2.6, STAND)])


def equip():
    pocket = edit(STAND, r_arm=(-22.0, 16.0, 20.0), r_elbow=78.0, r_fist=0.6, spine=(2.0, 4.0, -8.0), look=(10.0, 0, -8.0))
    front = edit(STAND, r_arm=(34.0, 12.0, 24.0), r_elbow=84.0, r_fist=0.9, look=(8.0, 0, 0))
    return Keyed("equip", [(0.0, STAND), (0.18, pocket), (0.36, front), (0.55, edit(front, look=(0, 0, 0)))])


def throw():
    ready = edit(
        STAND, root=(0.02, -0.04, 0.05), hips=(-4.0, 0, -30.0), spine=(-8.0, 5.0, -26.0), look=(0, 0, 44.0),
        r_foot=(0.13, 0, -0.08, 0, 30, 0), l_foot=(0.12, 0.0, 0.26, -6, 8, 0),
        r_arm=(76.0, 86.0, -74.0), r_elbow=98.0, r_fist=0.8, l_arm=(74.0, 14.0, 0), l_elbow=30.0,
    )
    release = edit(
        STAND, root=(-0.01, -0.05, -0.08), hips=(10.0, 0, 14.0), spine=(18.0, -4.0, 22.0), look=(-10.0, 0, -26.0),
        r_foot=(0.12, 0, -0.08, 44, 10, 0), l_foot=(0.12, 0, 0.26, 0, 8, 0),
        r_arm=(132.0, 22.0, 0), r_elbow=20.0, r_fist=0.1, l_arm=(6.0, 26.0, 10.0), l_elbow=58.0,
    )
    follow = edit(release, spine=(26.0, -6.0, 32.0), r_arm=(52.0, -8.0, 20.0), r_elbow=30.0)
    return Keyed("throw", [(0.0, STAND), (0.24, ready), (0.38, release), (0.50, follow), (0.85, STAND)])


def cower():
    b = edit(
        STAND, root=(0, -0.42, 0.05), hips=(30.0, 0, 0), spine=(44.0, 0, 0), look=(34.0, 0, 0),
        r_foot=(0.12, 0, 0.02, 24, 6, 0), l_foot=(0.12, 0, 0.20, 0, 6, 0),
        r_arm=(112.0, 20.0, 20.0), l_arm=(108.0, 20.0, 20.0), r_elbow=128.0, l_elbow=130.0, r_pron=60.0, l_pron=60.0,
        r_clav=(12.0, 8.0), l_clav=(12.0, 8.0),
    )
    keys, random = [(0.0, b)], np.random.RandomState(3)
    for i in range(1, 12):
        d = random.normal(0, 1.0, 5)
        keys.append((i * 0.16, edit(b, spine=(44.0 + d[0], d[1], d[2]), look=(34.0 + d[3], d[4], 2 * d[1]))))
    return Keyed("cower", keys + [(12 * 0.16, b)], True)


def hands_up():
    b = edit(
        STAND, root=(0, -0.012, 0), hips=(1.0, 0, 0), spine=(-2.0, 0, 0), look=(2.0, 0, 0),
        r_arm=(70.0, 66.0, -62.0), l_arm=(70.0, 66.0, -62.0), r_elbow=94.0, l_elbow=94.0, r_pron=78.0, l_pron=78.0,
        r_fist=0.0, l_fist=0.0,
    )
    return looped("hands_up", [(0.0, b), (1.5, edit(b, look=(4.0, 0, 8.0), r_elbow=90.0)), (3.0, b)], 0.6)


# --- aiming and carrying (upper body) ---------------------------------------------------------


def aim_one():
    b = edit(
        STAND, hips=(2.0, 0, -8.0), spine=(3.0, 0, -4.0), look=(0, 0, 10.0),
        r_hand=(0.050, 1.405, 0.560, 0.75, -0.75, 0.0, 0.02, 0.02, 1.0, -1.0, -0.05, 0.0), r_fist=0.95,
        l_hand=(0.020, 1.375, 0.520, 0.80, -0.75, 0.0, -0.40, 0.35, 0.85, -0.65, 0.35, -0.40), l_fist=0.85,
        r_foot=(0.14, 0, -0.02, 0, 22, 0), l_foot=(0.13, 0, 0.22, 0, 6, 0),
    )
    return looped("aim_one", [(0.0, b), (2.0, edit(b, look=(0.5, 0, 10.0))), (4.0, b)])


def low_one():
    """Object held ready in front of the belly."""
    b = edit(
        STAND, r_hand=(0.095, 1.02, 0.300, 0.80, -0.65, -0.35, -0.42, -0.42, 0.80, -0.72, 0.55, 0.0), r_fist=0.95,
        l_hand=(0.030, 1.02, 0.300, 0.80, -0.65, -0.35, -0.62, -0.30, 0.55, -0.45, 0.35, -0.70), l_fist=0.6,
    )
    return looped("low_one", [(0.0, b), (4.0, b)])


def aim_two():
    b = edit(
        STAND, hips=(3.0, 0, -26.0), spine=(5.0, 2.0, -12.0), look=(4.0, 9.0, 32.0),
        r_hand=(0.120, 1.345, 0.270, 0.85, -0.55, -0.15, -0.05, 0.25, 0.97, -1.0, 0.0, -0.05), r_fist=0.95,
        l_hand=(-0.075, 1.330, 0.555, 0.35, -1.0, 0.0, -0.35, 0.30, 0.80, 0.20, 0.95, -0.15), l_fist=0.75,
        r_foot=(0.15, 0, -0.06, 0, 32, 0), l_foot=(0.13, 0, 0.25, 0, 4, 0),
    )
    return looped("aim_two", [(0.0, b), (2.0, edit(b, look=(4.5, 9.0, 32.0))), (4.0, b)])


def low_two():
    b = edit(
        STAND, spine=(3.0, 2.0, -8.0),
        r_hand=(0.175, 1.115, 0.150, 0.80, -0.55, -0.55, -0.62, -0.30, 0.72, -0.75, 0.55, -0.1), r_fist=0.95,
        l_hand=(0.120, 0.985, 0.345, 0.75, -0.75, -0.2, -0.50, -0.05, 0.70, 0.45, 0.80, -0.2), l_fist=0.75,
    )
    return looped("low_two", [(0.0, b), (4.0, b)])


def melee_ready():
    b = edit(
        GUARD, r_arm=(44.0, 22.0, 4.0), r_elbow=104.0, r_pron=10.0, r_fist=1.0, l_arm=(50.0, 12.0, 26.0), l_elbow=92.0,
    )
    return looped("melee_ready", [(0.0, b), (1.2, edit(b, root=(0.0, -0.068, 0.0))), (2.4, b)], 0.5)


def fire():
    """Added on top of the aiming pose: a short kick upward."""
    kick_back = edit(STAND, spine=(-1.8, 0, 0), r_clav=(1.5, -4.0), l_clav=(1.0, -3.0), look=(1.0, 0, 0))
    return Keyed("fire", [(0.0, STAND), (0.035, kick_back), (0.20, STAND)])


def reload(name, two):
    """Left hand fetches something at the belt and pushes it into the grip."""
    b = (low_two() if two else low_one()).key_at(0.0)
    raised = edit(
        b, look=(20.0, 0, 4.0),
        r_hand=(0.10, 1.17, 0.33, 0.80, -0.65, -0.25, -0.28, 0.30, 0.85, -0.90, 0.15, 0.1), r_fist=0.95,
    )
    belt = edit(raised, l_hand=(0.19, 0.93, 0.06, 0.8, 0.2, -0.7, -0.1, -0.9, 0.3, -0.95, 0.0, 0.1), l_fist=0.8)
    push = edit(raised, l_hand=(-0.055, 1.045, 0.315, 0.6, -0.9, -0.1, -0.35, 0.85, 0.30, -0.4, 0.2, -0.8), l_fist=0.8)
    home = edit(push, l_hand=(-0.060, 1.085, 0.320, 0.6, -0.9, -0.1, -0.35, 0.85, 0.30, -0.4, 0.2, -0.8), look=(18.0, 0, 4.0))
    return Keyed(name, [(0.0, b), (0.30, raised), (0.72, belt), (1.18, push), (1.30, home), (1.55, raised), (1.9, b)])


# --- vehicles --------------------------------------------------------------------------------


def enter_vehicle():
    """Hand on the door, turn, duck and lower into the seat."""
    handle = edit(
        STAND, spine=(8.0, 0, 6.0), look=(14.0, 0, -4.0), l_arm=(52.0, 16.0, 0), l_elbow=30.0, l_fist=0.7,
        root=(0.01, -0.02, -0.02),
    )
    pull = edit(handle, spine=(2.0, -4.0, -12.0), l_arm=(24.0, 30.0, 0), l_elbow=62.0, root=(0.03, -0.03, 0.05))
    duck = edit(
        STAND, root=(0, -0.24, 0.02), hips=(30.0, 0, -20.0), spine=(34.0, 8.0, -18.0), look=(6.0, 0, -10.0),
        r_pin=0.0, r_leg=(72.0, 14.0, 0), r_knee=66.0, r_arm=(46.0, 26.0, 10.0), r_elbow=52.0,
        l_arm=(56.0, 28.0, 0), l_elbow=48.0, l_foot=(0.12, 0, 0.06, 0, 10, 0),
    )
    lower = edit(duck, root=(0.04, -0.42, 0.10), hips=(16.0, 0, -8.0), spine=(28.0, 4.0, -6.0), r_leg=(88.0, 12.0, 0), r_knee=78.0)
    return Keyed("enter_vehicle", [(0.0, STAND), (0.22, handle), (0.46, pull), (0.78, duck), (1.10, lower)])


def exit_vehicle():
    clip = enter_vehicle()
    keys = [(1.10 - t, clip.key_at(t)) for t in (1.10, 0.78, 0.46, 0.0)]
    return Keyed("exit_vehicle", [(t * 0.9, k) for t, k in keys])


# --- everyday activities --------------------------------------------------------------------------


def lean():
    """Back against a wall, one foot on it."""
    b = edit(
        STAND, root=(0, -0.045, 0.02), hips=(-9.0, 0, 0), spine=(5.0, 0, 0), look=(2.0, 0, 0),
        r_foot=(0.10, 0, 0.26, 0, 8, 0), l_pin=0.0, l_leg=(46.0, 6.0, 6.0), l_knee=92.0, l_ankle=(4.0, 0),
        r_hand=(-0.085, 1.150, 0.190, 0.9, -0.55, -0.05, -0.93, 0.18, 0.05, 0.05, -0.15, -1.0), r_fist=0.35,
        l_hand=(-0.110, 1.200, 0.225, 0.9, -0.55, -0.05, -0.90, -0.10, -0.25, -0.20, -0.1, -1.0), l_fist=0.25,
    )
    return looped("lean", [
        (0.0, b), (2.4, edit(b, look=(3.0, 2.0, 26.0))), (4.6, edit(b, look=(0, 0, -20.0))), (7.0, b),
    ])


def sweep():
    left = edit(
        STAND, root=(-0.02, -0.03, 0), hips=(8.0, 0, 8.0), spine=(18.0, 0, 16.0), look=(16.0, 0, -10.0),
        r_hand=(0.02, 1.20, 0.30, 0.9, -0.3, -0.2, -0.6, -0.55, 0.55, -0.1, -0.7, -0.7), r_fist=0.95,
        l_hand=(0.18, 0.88, 0.40, 0.9, 0.1, -0.4, -0.3, -0.85, 0.40, -0.9, 0.2, -0.2), l_fist=0.95,
        r_foot=(0.12, 0, 0.0, 0, 18, 0), l_foot=(0.13, 0, 0.24, 0, 12, 0),
    )
    right = edit(
        left, root=(0.03, -0.03, 0), hips=(8.0, 0, -8.0), spine=(17.0, 0, -16.0), look=(16.0, 0, 12.0),
        r_hand=(0.13, 1.24, 0.24, 0.9, -0.3, -0.2, -0.5, -0.55, 0.60, -0.1, -0.7, -0.7),
        l_hand=(-0.02, 0.88, 0.42, 0.9, 0.1, -0.4, -0.3, -0.85, 0.40, -0.9, 0.2, -0.2),
    )
    return Keyed("sweep", [(0.0, left), (0.62, right), (1.5, left)], True)


def counter():
    """Shopkeeper: hands on the counter, waiting."""
    b = edit(
        STAND, root=(0, -0.02, -0.02), hips=(7.0, 0, 0), spine=(6.0, 0, 0), look=(-6.0, 0, 0),
        r_hand=(0.23, 1.03, 0.36, 0.8, -0.2, -0.6, -0.25, -0.15, 1.0, 0.0, -1.0, -0.1),
        l_hand=(0.23, 1.03, 0.36, 0.8, -0.2, -0.6, -0.25, -0.15, 1.0, 0.0, -1.0, -0.1),
    )
    return looped("counter", [
        (0.0, b), (2.0, edit(b, look=(-4.0, 0, 22.0))), (4.0, edit(b, look=(-2.0, 0, -20.0), root=(0.02, -0.02, -0.02))), (6.0, b),
    ])


def typing():
    b = edit(
        STAND, spine=(8.0, 0, 0), look=(18.0, 0, 0), root=(0, -0.012, 0),
        r_hand=(0.10, 1.07, 0.36, 0.8, -0.5, -0.4, -0.10, -0.10, 1.0, 0.0, -1.0, -0.1),
        l_hand=(0.10, 1.07, 0.36, 0.8, -0.5, -0.4, -0.10, -0.10, 1.0, 0.0, -1.0, -0.1),
    )
    keys, random = [(0.0, b)], np.random.RandomState(5)
    for i in range(1, 16):
        k = b.copy()
        for side in SIDES:
            k.fingers[side] = 22.0 + random.uniform(-6, 26, 4)
            k.hands[side] = k.hands[side] + np.r_[random.normal(0, 0.012), random.uniform(0, 0.012), np.zeros(10)]
        keys.append((i * 0.17, k))
    keys.append((3.4, edit(b, look=(4.0, 0, 6.0))))
    return looped("typing", keys + [(4.4, b)])


def dance():
    """Loose two-step with hips and shoulders."""

    def pose(phase):
        beat = TAU * phase * 2
        w = np.sin(beat)
        up = np.cos(beat * 2)
        k = edit(
            STAND, root=(0.045 * w, -0.05 + 0.018 * up, 0.0), hips=(4.0, 8.0 * w, 9.0 * np.cos(beat)),
            spine=(4.0, -11.0 * w, -13.0 * np.cos(beat)), look=(2.0 + 3 * up, 4.0 * w, 5 * w),
            r_foot=(0.12, 0.035 * max(-w, 0), 0.10, 24 * max(-w, 0), 12, 0),
            l_foot=(0.12, 0.035 * max(w, 0), 0.10, 24 * max(w, 0), 12, 0),
            r_arm=(34.0 + 16 * w, 28.0 + 8 * up, 8.0), l_arm=(34.0 - 16 * w, 28.0 + 8 * up, 8.0),
            r_elbow=84.0 + 14 * up, l_elbow=84.0 - 14 * up, r_pron=30.0, l_pron=30.0, r_fist=0.4, l_fist=0.4,
        )
        return k

    return Curve("dance", 2.0, pose)


def cheer():
    b = edit(
        STAND, r_arm=(150.0, 22.0, 0), l_arm=(146.0, 24.0, 0), r_elbow=36.0, l_elbow=40.0, r_fist=1.2, l_fist=1.2,
        spine=(-6.0, 0, 0), look=(-12.0, 0, 0), root=(0, -0.01, 0),
    )
    low = edit(b, r_arm=(118.0, 26.0, 0), l_arm=(114.0, 28.0, 0), r_elbow=78.0, l_elbow=82.0, root=(0, -0.05, 0))
    return Keyed("cheer", [(0.0, low), (0.28, b), (0.56, low)], True)


def umbrella():
    b = edit(STAND, r_hand=(0.135, 1.235, 0.215, 0.75, -0.95, -0.2, -0.25, 0.30, 0.90, -0.95, 0.05, -0.2), r_fist=0.95)
    return looped("umbrella", [(0.0, b), (4.0, b)])


def carry():
    """Box or crate against the belly."""
    b = edit(
        STAND, spine=(-5.0, 0, 0), hips=(0, 0, 0),
        r_hand=(0.19, 1.06, 0.32, 0.9, -0.4, -0.4, -0.35, -0.10, 0.85, -0.80, 0.55, 0.1), r_fist=0.35,
        l_hand=(0.19, 1.06, 0.32, 0.9, -0.4, -0.4, -0.35, -0.10, 0.85, -0.80, 0.55, 0.1), l_fist=0.35,
    )
    return looped("carry", [(0.0, b), (4.0, b)])


def sunbathe():
    b = lying(
        look=(-6.0, 0, 0), hips=(0, 0, 0), spine=(0, 0, 0), r_leg=(4.0, 7.0, 16.0), r_knee=6.0, l_leg=(42.0, 5.0, 4.0), l_knee=84.0,
        l_ankle=(-4.0, 0), r_arm=(150.0, 34.0, 0), r_elbow=118.0, l_arm=(4.0, 18.0, 10.0), l_elbow=22.0,
    )
    return looped("sunbathe", [(0.0, b), (4.0, edit(b, look=(-6.0, 0, 8.0))), (8.0, b)])


def flee():
    """Upper body of somebody running scared: arms high, looks back."""
    b = edit(STAND, r_arm=(74.0, 26.0, 10.0), l_arm=(70.0, 28.0, 10.0), r_elbow=104.0, l_elbow=108.0, spine=(10.0, 0, 0), look=(4.0, 0, 0))
    back = edit(b, look=(0, 0, 58.0), spine=(8.0, 0, 16.0))
    return Keyed("flee", [(0.0, b), (0.7, b), (1.0, back), (1.5, back), (1.8, b), (2.6, b)], True)


def clips(_gender="male"):
    items = [
        idle(), idle_shift(), arms_crossed(), hands_behind(), talk("talk", 4), talk("talk_b", 9), listen(), phone_text(),
        phone_call(), sit(), sit_talk(), sit_phone(), driving(0, "drive"), driving(1, "drive_left"),
        driving(-1, "drive_right"), riding(0, "ride"), riding(1, "ride_left"), riding(-1, "ride_right"), jump(), air(),
        land(), roll(), vault(), climb_up(), punch(), punch_left(), kick(), swing(), block(), hit(), stumble(), fall(),
        lie(), get_up(), wave(), interact(), pickup(), drink(), equip(), throw(), cower(), hands_up(), aim_one(),
        low_one(), aim_two(), low_two(), melee_ready(), fire(), reload("reload", False), reload("reload_two", True),
        enter_vehicle(), exit_vehicle(), lean(), sweep(), counter(), typing(), dance(), cheer(), umbrella(), carry(),
        sunbathe(), flee(),
    ]
    return {clip.name: clip for clip in items}
