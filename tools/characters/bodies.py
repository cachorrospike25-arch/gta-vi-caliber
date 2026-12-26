"""Adult bodies: base shape, body morphs, faces and expressions.

Every morph is "un-posed" back onto the gender's base skeleton, so one
skeleton per gender drives any build, and clothes can follow the same morphs.
"""

import functools

import numpy as np

import mhdata
import skeleton

GENDERS = ("male", "female")
BASE = {
    "male": {"age": 0.08, "muscle": 0.62, "weight": 0.5},
    "female": {"age": 0.05, "muscle": 0.52, "weight": 0.48},
}
RACE = {"caucasian": 0.4, "african": 0.35, "asian": 0.25}
# Body morphs: changes against the base spec plus extra sliders.
SHAPES = {
    "male": {
        "thin": {"weight": 0.08, "muscle": 0.45},
        "heavy": {"weight": 0.98, "muscle": 0.5},
        "muscular": {"muscle": 1.0, "weight": 0.6},
        "old": {"age": 0.92, "muscle": 0.45},
        "belly": {"mods": {"bodyshapes/bodyshapes-elvs-man-apple": 0.9}},
        "slim_hips": {"mods": {"bodyshapes/bodyshapes-elvs-man-invert-triangle": 0.8}},
    },
    "female": {
        "thin": {"weight": 0.08, "muscle": 0.45},
        "heavy": {"weight": 0.98, "muscle": 0.45},
        "muscular": {"muscle": 1.0, "weight": 0.5},
        "old": {"age": 0.92, "muscle": 0.4},
        "belly": {"mods": {"bodyshapes/bodyshapes-elvs-fem-apple": 0.9}},
        "hips": {"mods": {"bodyshapes/bodyshapes-elvs-fem-triangle": 0.9}},
        "bust": {"mods": {"breast/female-young-averagemuscle-averageweight-maxcup-averagefirmness": 0.75}},
    },
}
# Expression units (share per morph file), applied for every ancestry equally.
EXPRESSIONS = {
    "blink": {"eye-left-closure": 1.0, "eye-right-closure": 1.0},
    "squint": {"eye-left-slit": 0.8, "eye-right-slit": 0.8},
    "brow_up": {"eyebrows-left-up": 0.8, "eyebrows-right-up": 0.8},
    "smile": {
        "mouth-corner-puller": 0.75,
        "eye-left-slit": 0.3,
        "eye-right-slit": 0.3,
        "mouth-elevation": 0.12,
    },
    "angry": {
        "eyebrows-left-down": 1.0,
        "eyebrows-right-down": 1.0,
        "eye-left-slit": 0.45,
        "eye-right-slit": 0.45,
        "nose-compression": 0.35,
        "mouth-compression": 0.45,
        "mouth-depression": 0.25,
    },
    "sad": {
        "eyebrows-left-inner-up": 1.0,
        "eyebrows-right-inner-up": 1.0,
        "mouth-depression": 0.75,
        "eye-left-slit": 0.25,
        "eye-right-slit": 0.25,
    },
    "fear": {
        "eyebrows-left-up": 0.6,
        "eyebrows-right-up": 0.6,
        "eyebrows-left-inner-up": 0.7,
        "eyebrows-right-inner-up": 0.7,
        "eye-left-opened-up": 0.8,
        "eye-right-opened-up": 0.8,
        "mouth-open": 0.22,
        "mouth-depression-retraction": 0.5,
    },
    "surprise": {
        "eyebrows-left-up": 1.0,
        "eyebrows-right-up": 1.0,
        "eye-left-opened-up": 0.7,
        "eye-right-opened-up": 0.7,
        "mouth-open": 0.38,
    },
    "pain": {
        "eyebrows-left-down": 0.8,
        "eyebrows-right-down": 0.8,
        "eye-left-closure": 0.55,
        "eye-right-closure": 0.55,
        "nose-compression": 0.6,
        "mouth-upward-retraction": 0.55,
        "mouth-open": 0.15,
    },
    "open": {"mouth-open": 0.55},
    "ee": {"mouth-retraction": 0.55, "mouth-parling": 0.35, "mouth-open": 0.12},
    "oo": {"mouth-protusion": 0.6, "mouth-pursing": 0.35, "mouth-open": 0.16},
    "mbp": {"mouth-compression": 0.7},
}
LIMB_STRETCH = ("thigh", "shin", "upperarm", "shoulder", "forearm", "twist")
TIP = {
    "thigh": "shin",
    "shin": "foot",
    "upperarm": "forearm",
    "shoulder": "forearm",
    "forearm": "hand",
    "twist": "hand",
}


def raw_shape(gender: str, spec: dict | None = None) -> np.ndarray:
    """Raw MakeHuman vertices for the base spec with changes applied."""
    spec = spec or {}
    settings = dict(BASE[gender])
    settings.update({k: v for k, v in spec.items() if k in ("age", "muscle", "weight", "height", "proportions")})
    points = mhdata.macro(gender, race=spec.get("race", RACE), **settings)
    for name, value in spec.get("mods", {}).items():
        mhdata.add(points, name, value)
    for stem, value in spec.get("face", {}).items():
        slide(points, stem, value)
    return points


# Slider stem -> (negative suffix, positive suffix); {} takes l and r.
def slide(points: np.ndarray, stem: str, value: float) -> None:
    """Applies a two-sided slider by its file stem, e.g. nose/nose-hump."""
    pairs = (("decr", "incr"), ("down", "up"), ("in", "out"), ("backward", "forward"), ("concave", "convex"), ("compress", "uncompress"))
    stems = [stem.format(s) for s in "lr"] if "{}" in stem else [stem]
    for name in stems:
        for negative, positive in pairs:
            if mhdata.exists(f"{name}-{negative}") or mhdata.exists(f"{name}-{positive}"):
                mhdata.modifier(points, name, value, (negative, positive))
                break
        else:
            mhdata.add(points, name, value)


class Body:
    """Base body of one gender with everything needed to build parts."""

    def __init__(self, gender: str) -> None:
        self.gender = gender
        raw = raw_shape(gender)
        self.ground = raw[: mhdata.BODY_COUNT, 1].min()
        self.points = mhdata.to_game(raw, self.ground)
        self.pivots = self._pivots(raw)
        self.bind = skeleton.bind_frames(self.pivots)
        self.weights = full_weights()
        self.shapes = {}
        for name, spec in SHAPES[gender].items():
            self.shapes[name] = self.unpose(raw_shape(gender, spec)) - self.points
        self.expressions = {}
        for name, units in EXPRESSIONS.items():
            morphed = raw.copy()
            for unit, value in units.items():
                for race, share in RACE.items():
                    mhdata.add(morphed, f"expression/units/{race}/{unit}", value * share)
            self.expressions[name] = mhdata.to_game(morphed, self.ground) - self.points

    def _pivots(self, raw: np.ndarray) -> dict:
        return {
            name: (point - np.array([0.0, self.ground, 0.0])) * mhdata.FLIP
            for name, point in skeleton.joints(raw).items()
        }

    def unpose(self, raw: np.ndarray) -> np.ndarray:
        """Moves a morphed body onto the base skeleton."""
        points = mhdata.to_game(raw, self.ground)
        pivots = self._pivots(raw)
        bind = skeleton.bind_frames(pivots)
        posed = {}
        for name in skeleton.NAMES:
            matrix = self.bind[name].copy()
            stem, _, side = name.partition(".")
            if stem in LIMB_STRETCH:
                tip = TIP[stem] + "." + side
                own = np.linalg.norm(pivots[tip] - pivots[name])
                base = np.linalg.norm(self.pivots[tip] - self.pivots[name])
                matrix[:3, 1] *= base / own
            posed[name] = matrix
        return skeleton.skin(points, self.weights, bind, posed)

    def identity(self, spec: dict) -> np.ndarray:
        """Face shape as deltas, faded out down the neck."""
        delta = self.unpose(raw_shape(self.gender, spec)) - self.points
        return delta * self.face_mask[:, None]

    @functools.cached_property
    def neck_height(self) -> np.ndarray:
        """Distance above the tilted plane through the base of the neck."""
        notch = self.pivots["neck"] + np.array([0.0, -0.066, -0.058])
        normal = np.array([0.0, 0.866, -0.5])
        return (self.points - notch) @ normal

    @functools.cached_property
    def face_mask(self) -> np.ndarray:
        t = np.clip(self.neck_height / 0.075, 0.0, 1.0)
        return t * t * (3.0 - 2.0 * t)


@functools.lru_cache(maxsize=1)
def full_weights() -> np.ndarray:
    return skeleton.weights()


@functools.lru_cache(maxsize=2)
def body(gender: str) -> Body:
    return Body(gender)
