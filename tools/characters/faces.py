"""Face space: ancestry shapes, signed feature sliders, expressions."""

import mhdata

RACES = ("african", "asian", "caucasian")
UP_DOWN = ("down", "up")
IN_OUT = ("in", "out")
BACK_FRONT = ("backward", "forward")
HOLLOW = ("concave", "convex")
SIZE = ("decr", "incr")

# Feature -> [(file stem, suffix pair, share)]. {} stands for l and r.
# A stem with suffix pair None is one-sided and only used for positive values.
FEATURES = {
    "nose_width": [
        ("nose/nose-scale-horiz", SIZE, 0.45),
        ("nose/nose-nostrils-width", SIZE, 0.5),
        ("nose/nose-width2", SIZE, 0.45),
        ("nose/nose-point-width", SIZE, 0.4),
    ],
    "nose_length": [("nose/nose-scale-vert", SIZE, 0.75), ("nose/nose-point", UP_DOWN, -0.25)],
    "nose_hump": [("nose/nose-hump", SIZE, 0.9), ("nose/nose-curve", HOLLOW, 0.5)],
    "nose_tip": [("nose/nose-point", UP_DOWN, 0.8), ("nose/nose-base", UP_DOWN, 0.4)],
    "nose_size": [("nose/nose-scale-depth", SIZE, 0.6), ("nose/nose-volume", SIZE, 0.6)],
    "nose_bridge": [("nose/nose-width1", SIZE, 0.8), ("nose/nose-greek", SIZE, 0.4)],
    "lips_full": [
        ("mouth/mouth-upperlip-volume", SIZE, 0.75),
        ("mouth/mouth-lowerlip-volume", SIZE, 0.75),
        ("mouth/mouth-upperlip-height", SIZE, 0.55),
        ("mouth/mouth-lowerlip-height", SIZE, 0.45),
    ],
    "mouth_width": [("mouth/mouth-scale-horiz", SIZE, 0.7)],
    "mouth_corners": [("mouth/mouth-angles", UP_DOWN, 0.5)],
    "jaw_width": [
        ("chin/chin-bones", SIZE, 0.7),
        ("chin/chin-width", SIZE, 0.45),
        ("chin/chin-triangle", None, -0.5),
    ],
    "chin_length": [("chin/chin-height", SIZE, 0.65)],
    "chin_forward": [("chin/chin-prominent", SIZE, 0.7), ("chin/chin-prognathism", SIZE, 0.3)],
    "cheekbones": [("cheek/{}-cheek-bones", SIZE, 0.8)],
    "cheeks": [("cheek/{}-cheek-volume", SIZE, 0.75), ("head/head-fat", SIZE, 0.35)],
    "eye_size": [("eyes/{}-eye-scale", SIZE, 0.6), ("eyes/{}-eye-height2", SIZE, 0.35)],
    "eye_tilt": [("eyes/{}-eye-corner2", UP_DOWN, 0.6), ("eyebrows/eyebrows-angle", UP_DOWN, 0.4)],
    "eye_space": [("eyes/{}-eye-trans", IN_OUT, 0.5)],
    "eye_fold": [("eyes/{}-eye-epicanthus", IN_OUT, -0.6), ("eyes/{}-eye-eyefold", HOLLOW, 0.5)],
    "brow_height": [("eyebrows/eyebrows-trans", UP_DOWN, 0.55)],
    "brow_ridge": [("eyebrows/eyebrows-trans", BACK_FRONT, 0.7), ("forehead/forehead-trans", BACK_FRONT, 0.2)],
    "forehead": [("forehead/forehead-scale-vert", SIZE, 0.6)],
    "face_width": [("head/head-scale-horiz", SIZE, 0.5)],
    "face_long": [("head/head-scale-vert", SIZE, 0.45)],
    "face_square": [("head/head-square", None, 0.6), ("head/head-oval", None, -0.5)],
    "ears": [("ears/{}-ear-scale", SIZE, 0.6), ("ears/{}-ear-wing", SIZE, 0.45)],
    "neck_width": [("neck/neck-scale-horiz", SIZE, 0.7), ("neck/neck-scale-depth", SIZE, 0.5)],
}


def apply(points, feature: str, value: float = 1.0) -> None:
    """Adds a feature to raw MakeHuman points, in place."""
    for stem, pair, share in FEATURES[feature]:
        for name in [stem.format(s) for s in "lr"] if "{}" in stem else [stem]:
            amount = share * value
            if pair is None:
                # One-sided files are used linearly in both directions.
                mhdata.add(points, name, amount)
            else:
                side = pair[1] if amount > 0 else pair[0]
                mhdata.add(points, f"{name}-{side}", abs(amount))


def missing() -> list:
    """Files named above that do not exist (typo check)."""
    result = []
    for parts in FEATURES.values():
        for stem, pair, _ in parts:
            for name in [stem.format(s) for s in "lr"] if "{}" in stem else [stem]:
                names = [name] if pair is None else [f"{name}-{p}" for p in pair]
                result += [n for n in names if not mhdata.exists(n)]
    return result


def delta(gender: str, feature: str):
    """Signed raw displacement of a feature (mean of both directions)."""
    points = mhdata.base().vertices
    plus, minus = points.copy(), points.copy()
    apply(plus, feature, 1.0)
    apply(minus, feature, -1.0)
    return (plus - minus) * 0.5
