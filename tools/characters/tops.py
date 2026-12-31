"""T-shirts, shirts, polos and the like."""

import numpy as np

import wardrobe_base as base
from garment import TOPS, TUCKED, Garment
from paint import Canvas
from regions import smoothstep


def loose_clearance(g, chest=0.009, waist=0.019, sleeve=0.010, layer=TOPS):
    """Ease of an untucked top: closer at the shoulders, above any trousers
    from the waist down."""
    hip, neck = g.pivots["thigh.L"][1], g.pivots["neck"][1]
    low = smoothstep(neck - 0.12, hip + 0.04, g.height)
    clearance = chest + (waist - chest) * low
    clearance = clearance + np.where(g.arm_share > 0.3, sleeve * smoothstep(0.1, 0.6, g.arm), 0)
    return np.maximum(clearance, layer * smoothstep(hip + 0.14, hip + 0.09, g.height))


def drop(g, slope=None, amount=1.0):
    """Untucked tops fall straight from chest, bust and shoulder blades."""
    if slope is None:
        slope = 0.10 if g.gender == "male" else 0.30
    chest = g.pivots["chest"]

    def axis(p):
        return np.stack([np.zeros(len(p)), p[:, 1], np.full(len(p), chest[2] - 0.005)], axis=1)

    where = (g.arm_share < 0.15) & (g.shaped[:, 1] < g.pivots["upperarm.L"][1] - 0.10)
    g.fall(where, axis, slope, amount, reach=0.08)


def held_shoulders(g):
    return np.where(g.height > g.pivots["neck"][1] - 0.05, 0.2, 0.0)


def tshirt(gender, name="tshirt"):
    g = Garment(name, gender)
    hip = g.pivots["thigh.L"][1]
    if gender == "male":
        g.neckline(-0.060, -0.002, 0.019, 2.0)
        g.sleeves(0.66)
        g.hem(hip - 0.035)
    else:
        g.neckline(-0.078, -0.010, 0.010, 1.8, 1.1)
        g.sleeves(0.48)
        g.hem(hip + 0.005)
    base.top_panels(g)
    g.tailor(loose_clearance(g), hang=3.0, pull=held_shoulders(g))
    drop(g)
    g.unfold()
    g.finish()
    c = Canvas(g)
    c.seams()
    c.hem(base.is_neck(g), 0.019, trim=True, rib=0.0035)
    c.hem(base.is_hem(g), 0.022)
    c.hem(base.is_cuff(g), 0.02)
    base.torso_folds(c, g)
    base.sleeve_folds(c, g, elbow=False)
    return g, c


def longsleeve(gender, name="longsleeve"):
    g = Garment(name, gender)
    hip = g.pivots["thigh.L"][1]
    g.neckline(-0.052, 0.002, 0.021, 2.0)
    g.sleeves(1.93)
    g.hem(hip - (0.035 if gender == "male" else 0.010))
    base.top_panels(g)
    g.tailor(loose_clearance(g, sleeve=0.008), hang=3.0, pull=held_shoulders(g))
    drop(g)
    g.unfold()
    g.finish()
    c = Canvas(g)
    c.seams()
    c.hem(base.is_neck(g), 0.022, trim=True, rib=0.0035)
    c.hem(base.is_hem(g), 0.030, trim=True, rib=0.004)
    c.hem(base.is_cuff(g), 0.045, trim=True, rib=0.004)
    base.torso_folds(c, g)
    base.sleeve_folds(c, g, elbow=True)
    return g, c


def tank(gender, name="tank"):
    g = Garment(name, gender)
    hip = g.pivots["thigh.L"][1]
    g.neckline(-0.115, -0.012, -0.004, 1.6, 1.15)
    g.armholes(0.012)
    g.hem(hip - (0.030 if gender == "male" else -0.005))
    base.top_panels(g, sleeves=False)
    g.tailor(loose_clearance(g), hang=3.0, pull=held_shoulders(g))
    drop(g)
    g.unfold()
    g.finish()
    c = Canvas(g)
    c.seams()
    c.hem(base.is_neck(g), 0.014, trim=True)
    c.hem(base.is_hem(g), 0.022)
    base.torso_folds(c, g)
    return g, c


TUCKED_TOP = TUCKED
