"""Trousers, jeans, shorts and skirts."""

import numpy as np

import wardrobe_base as base
from garment import BOTTOMS, Garment
from paint import Canvas, bump
from regions import smoothstep

FRONTS, BACKS = ("front.L", "front.R"), ("back.L", "back.R")


def trouser_shell(g, waist=0.096, length=1.96, knee=0.012, ankle=0.018, hang=2.0, straight=0.12):
    hip = g.pivots["thigh.L"][1]
    g.top_edge(hip + waist)
    g.cuffs(length)
    base.leg_panels(g)
    leg = np.where(g.leg_share > 0.3, np.clip(g.leg, 0, 2), 0)
    clearance = BOTTOMS + (knee - 0.0) * smoothstep(0.25, 1.0, leg)
    clearance = clearance + (ankle - knee) * smoothstep(1.0, 1.95, leg)
    pull = np.where(g.height > hip + waist - 0.035, 0.5, 0.0)
    g.tailor(clearance, hang=hang, pull=pull)
    if straight is not None:
        for sign, side in ((-1, ".L"), (1, ".R")):
            knee_at, foot_at = g.pivots["shin" + side], g.pivots["foot" + side]
            top_at = g.pivots["thigh" + side]

            def axis(p, a=top_at, b=knee_at, c=foot_at):
                """Centre line of the leg at the height of each point."""
                high = [c[1], b[1], a[1]]
                return np.stack([np.interp(p[:, 1], high, [q[i] for q in (c, b, a)]) for i in range(3)], axis=1)

            where = (g.shaped[:, 0] * sign > 0) & (g.shaped[:, 1] < top_at[1] - 0.09)
            g.fall(where, axis, straight, reach=0.10)


def waistband(c, g, waist, width=0.038, loops=True, fly=True):
    hip = g.pivots["thigh.L"][1]
    c.hem(lambda p: p[1] > hip + waist - 0.03, width)
    top = hip + waist
    names = FRONTS + BACKS
    if loops:
        for u in (-0.115, -0.05, 0.05, 0.115):
            c.rectangle(names, (u, top - width * 0.5), (0.011, width + 0.006), 0.0016, corner=0.002)
    if fly:
        c.buttons("front.R", [(-0.004, top - width * 0.5)], 0.0075)
        c.buttons("front.L", [(0.004, top - width * 0.5)], 0.0075)
        c.line(FRONTS, (0.028, top - width), (0.028, top - 0.13), 0.0025)
        c.line(FRONTS, (0.028, top - 0.13), (0.0, top - 0.155), 0.0025)


def front_pockets(c, g, waist, curved=True):
    hip = g.pivots["thigh.L"][1]
    top = hip + waist - 0.038
    for s in (-1, 1):
        points = [(0.085, 0.0), (0.095, -0.035), (0.118, -0.058), (0.15, -0.066)]
        if not curved:
            points = [(0.10, 0.0), (0.145, -0.15)]
        for a, b in zip(points[:-1], points[1:]):
            start, end = (s * a[0], top + a[1]), (s * b[0], top + b[1])
            c.line(FRONTS, start, end, 0.0035, -0.002, 0.4)


def back_pockets(c, g, waist, flap=False):
    hip = g.pivots["thigh.L"][1]
    for s in (-1, 1):
        spot = (s * 0.082, hip + waist - 0.135)
        c.rectangle(BACKS, spot, (0.118, 0.13), 0.0015, corner=0.012)
        c.line(BACKS, (spot[0] - 0.056, spot[1] + 0.045), (spot[0] + 0.056, spot[1] + 0.045), 0.0025)
        if flap:
            c.rectangle(BACKS, (spot[0], spot[1] + 0.05), (0.124, 0.05), 0.0018, corner=0.004)


def leg_folds(c, g, amount=1.0, seed=0):
    p = g.pivots
    hip, knee, ankle = p["thigh.L"][1], p["shin.L"][1], p["foot.L"][1]
    for side, name in ((1, "front.L"), (-1, "front.R")):
        # Whiskers from the crotch and sitting creases.
        for k in range(5):
            start = (side * 0.012, hip - 0.03 - 0.014 * k)
            end = (side * (0.12 - 0.008 * k), hip + 0.03 - 0.03 * k)
            c.fold((name,), start, end, 0.009, 0.0022 * amount, seed + k)
    names = FRONTS + BACKS
    near_knee = np.exp(-(((c.v - knee) / 0.075) ** 2))
    c.drape(near_knee * c.on(*BACKS), 8, 0.03, 0.0034 * amount, 5.0, seed + 1)
    c.drape(near_knee * c.on(*FRONTS), 8, 0.036, 0.0016 * amount, 5.0, seed + 2)
    stack = smoothstep(ankle + 0.17, ankle + 0.03, c.v)
    c.drape(stack * c.on(*names), 6, 0.03, 0.0036 * amount, 5.0, seed + 4)
    c.drape(c.on(*names) * 1.0, 84, 0.07, 0.0012 * amount, 5.0, seed + 5)
    seat = smoothstep(hip - 0.10, hip - 0.04, c.v) * smoothstep(hip + 0.03, hip - 0.02, c.v)
    c.drape(seat * c.on(*BACKS), -20, 0.03, 0.0024 * amount, 4.0, seed + 6)


def jeans(gender, name="jeans"):
    g = Garment(name, gender)
    slim = gender == "female"
    trouser_shell(g, 0.096, 1.96, 0.006 if slim else 0.013, 0.008 if slim else 0.020, 1.0 if slim else 2.0, None if slim else 0.10)
    g.unfold()
    g.finish()
    hip = g.pivots["thigh.L"][1]
    c = Canvas(g)
    c.seams(depth=0.0014, stitch=0.0007)
    waistband(c, g, 0.096)
    front_pockets(c, g, 0.096)
    back_pockets(c, g, 0.096)
    top = hip + 0.058
    c.line(BACKS, (-0.17, top - 0.012), (0.0, top - 0.045), 0.003)
    c.line(BACKS, (0.0, top - 0.045), (0.17, top - 0.012), 0.003)
    c.hem(lambda p: p[1] < 0.3, 0.018)
    leg_folds(c, g, 0.8 if slim else 1.0)
    # Worn thighs, knees and seat are lighter.
    thigh = np.exp(-(((c.v - hip + 0.17) / 0.12) ** 2)) * np.exp(-(((np.abs(c.u) - 0.10) / 0.045) ** 2))
    knee = np.exp(-(((c.v - g.pivots["shin.L"][1]) / 0.07) ** 2)) * np.exp(-(((np.abs(c.u) - 0.15) / 0.05) ** 2))
    c.shade = c.shade + 0.20 * (thigh + 0.7 * knee) * c.on(*FRONTS)
    c.shade = c.shade + 0.13 * thigh * c.on(*BACKS)
    return g, c


def shorts(gender, name="shorts"):
    g = Garment(name, gender)
    slim = gender == "female"
    trouser_shell(g, 0.090, 0.62 if slim else 0.88, 0.024, 0.026, 1.5, None)
    g.unfold()
    g.finish()
    c = Canvas(g)
    c.seams()
    waistband(c, g, 0.090, loops=False)
    front_pockets(c, g, 0.090)
    c.hem(lambda p: p[1] < g.pivots["shin.L"][1] + 0.35, 0.026)
    return g, c


def chinos(gender, name="chinos"):
    g = Garment(name, gender)
    slim = gender == "female"
    trouser_shell(g, 0.100, 1.97, 0.010 if slim else 0.016, 0.012 if slim else 0.022, 1.5, None if slim else 0.10)
    g.unfold()
    g.finish()
    c = Canvas(g)
    c.seams(depth=0.0010)
    waistband(c, g, 0.100)
    front_pockets(c, g, 0.100, curved=False)
    c.hem(lambda p: p[1] < 0.3, 0.030)
    leg_folds(c, g, 0.7)
    return g, c


__all__ = ["bump", "chinos", "jeans", "shorts"]
