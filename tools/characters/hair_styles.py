"""The catalogue of hairstyles, eyebrows excluded, beards included.

Every style is a function that returns a Tress. Lengths are metres.
"""

import numpy as np

from hair import CURLY, DENSE, OPEN, Tress, unit
from regions import smoothstep

SIDE = np.array([1.0, 0.0, 0.0])
UP = np.array([0.0, 1.0, 0.0])
BACK = np.array([0.0, 0.0, 1.0])


def combed(head, part=None, forward=0.0, down=1.0):
    """Hair falling from the crown (or from a part line at x = part)."""

    def flow(p):
        away = p - head.crown
        away = away - UP * away[..., 1:2]
        radial = unit(away + 1e-4)
        if part is not None:
            across = np.sign(p[..., 0:1] - part) * SIDE
            top = smoothstep(0.03, 0.09, p[..., 1:2] - head.eye[1])
            radial = unit(radial * (1 - 0.85 * top) + across * 0.85 * top)
        # Below the widest part of the head everything hangs.
        high = smoothstep(-0.02, 0.085, p[..., 1:2] - head.eye[1])
        return radial * (0.06 + 0.94 * high) - UP * (down + 0.5 * (1 - high)) - BACK * forward * high

    return flow


def swept(head, up=0.15, side=0.0):
    """Brushed straight back, away from the face."""

    def flow(p):
        low = smoothstep(0.10, -0.02, p[..., 1:2] - head.eye[1])
        behind = smoothstep(0.075, 0.145, p[..., 2:3] - head.eye[2])
        return BACK * (1 - 0.92 * behind) + UP * (up - low * 1.2 - behind * 0.9) + SIDE * side

    return flow


def toward(point, pull=1.0):
    """Hair gathered at a tie."""

    def flow(p):
        return unit(point - p) * pull

    return flow


def above(head, height, soft=0.012):
    return lambda p: smoothstep(height - soft, height + soft, p[..., 1] - head.eye[1])


def fringe(head):
    """Front of the hairline."""
    return lambda p: smoothstep(0.045, 0.020, p[..., 2] - head.eye[2])


def fade_mask(head, start=0.045, soft=0.03):
    return lambda p: smoothstep(start - soft, start + soft, p[..., 1] - head.eye[1])


def under(t, count, length, flow, width, **options):
    """Dense base layer so that no scalp shows through."""
    points, normals = t.roots(count, options.pop("where", None))
    spine = t.grow(points, normals, length, flow, lift=0.1, offset=0.0035, steps=options.pop("steps", 4), **options)
    t.cards(spine, width, DENSE, shade=0.62)


def buzz(gender):
    t = Tress(gender, 2)
    t.shells((0.0012, 0.0024, 0.0036, 0.0048), t.head.scalp, scale=300.0)
    return t


def short(gender):
    """Everyday short cut, a little texture on top."""
    t = Tress(gender, 3)
    h = t.head
    flow = combed(h, forward=0.35, down=0.55)
    under(t, 300, 0.032, flow, 0.021)
    points, normals = t.roots(520, above(h, 0.030, 0.03))
    size = 0.030 + 0.022 * smoothstep(0.04, 0.10, points[:, 1] - h.eye[1])
    spine = t.grow(points, normals, size, flow, lift=0.42, gravity=0.10, offset=0.009, rise=0.004, steps=4, jitter=0.20)
    t.cards(spine, 0.013, OPEN, curl=0.0012)
    points, normals = t.roots(260, lambda p: 1 - above(h, 0.035, 0.02)(p))
    spine = t.grow(points, normals, 0.017, combed(h, down=1.2), lift=0.12, gravity=0.3, offset=0.0045, steps=3)
    t.cards(spine, 0.014, DENSE)
    return t


def fade(gender):
    """High fade with volume on top."""
    t = Tress(gender, 4)
    h = t.head
    t.shells((0.0010, 0.0020), h.scalp, scale=300.0)
    flow = swept(h, 0.55, 0.25)
    under(t, 300, 0.038, flow, 0.016, where=above(h, 0.058, 0.012))
    points, normals = t.roots(420, above(h, 0.060, 0.012))
    spine = t.grow(points, normals, 0.052, flow, lift=0.55, gravity=0.02, offset=0.013, rise=0.012, steps=5, jitter=0.12)
    t.cards(spine, 0.013, OPEN, curl=0.001)
    return t


def side_part(gender):
    t = Tress(gender, 5)
    h = t.head
    part = -0.034

    def flow(p):
        top = smoothstep(0.045, 0.085, p[..., 1:2] - h.eye[1])
        right = p[..., 0:1] > part
        comb = np.where(right, SIDE * 1.0 + BACK * 0.45 + UP * 0.10, -SIDE * 0.7 + BACK * 0.25 - UP * 0.5)
        return comb * top + (-UP * 0.9 + BACK * 0.40) * (1 - top)

    under(t, 300, 0.034, flow, 0.021)
    points, normals = t.roots(460, above(h, 0.050, 0.02))
    long = 0.060 + 0.018 * smoothstep(0.03, -0.02, points[:, 2] - h.eye[2] - 0.03)
    spine = t.grow(points, normals, long, flow, lift=0.40, gravity=0.10, offset=0.010, rise=0.005, steps=6, jitter=0.07)
    t.cards(spine, 0.015, DENSE)
    points, normals = t.roots(260, lambda p: 1 - above(h, 0.05, 0.02)(p))
    spine = t.grow(points, normals, 0.022, flow, lift=0.12, gravity=0.3, offset=0.005, steps=3)
    t.cards(spine, 0.015, DENSE)
    return t


def slick_back(gender):
    t = Tress(gender, 6)
    h = t.head
    flow = swept(h, 0.12)
    under(t, 300, 0.045, flow, 0.021)
    points, normals = t.roots(520, above(h, 0.02, 0.03))
    spine = t.grow(points, normals, 0.085, flow, lift=0.26, gravity=0.12, offset=0.008, rise=0.004, steps=7, jitter=0.05)
    t.cards(spine, 0.015, DENSE)
    return t


def receding(gender):
    """Older pattern: bare top, hair on the sides."""
    t = Tress(gender, 7)
    h = t.head

    def ring(p):
        top = p[..., 1] - h.eye[1]
        return smoothstep(0.072, 0.056, top - 0.10 * np.maximum(p[..., 2] - h.eye[2] - 0.10, 0) * 0)

    under(t, 340, 0.026, swept(h, -0.4), 0.016, where=ring)
    points, normals = t.roots(320, ring)
    spine = t.grow(points, normals, 0.030, swept(h, -0.35), lift=0.25, gravity=0.25, offset=0.007, steps=4, jitter=0.12)
    t.cards(spine, 0.013, OPEN)
    return t


def curls(t, count, length, offset, where=None, width=0.017, seed_lift=0.75, curl=0.006):
    points, normals = t.roots(count, where)
    spine = t.grow(points, normals, length, combed(t.head, down=0.5), lift=seed_lift, gravity=0.18, offset=offset, steps=6, jitter=0.35)
    t.cards(spine, width, CURLY, curl=curl, taper=0.1, turn=0.9)


def curly(gender):
    t = Tress(gender, 8)
    h = t.head
    under(t, 300, 0.026, combed(h, down=0.4), 0.018)
    long = 0.045 if gender == "male" else 0.055
    curls(t, 460, long, 0.018, above(h, 0.02, 0.04), 0.022)
    curls(t, 200, long * 0.6, 0.010, lambda p: 1 - above(h, 0.03, 0.02)(p), 0.016)
    return t


def curly_long(gender):
    """Voluminous shoulder-length curls."""
    t = Tress(gender, 9)
    h = t.head
    under(t, 300, 0.06, combed(h, down=0.6), 0.020)
    flow = combed(h, part=0.0, down=0.55)
    for count, long, off, rise in ((300, 0.19, 0.020, 0.030), (300, 0.24, 0.032, 0.040), (200, 0.15, 0.040, 0.022)):
        points, normals = t.roots(count)
        size = long * (0.72 + 0.28 * smoothstep(0.02, 0.09, points[:, 1] - h.eye[1]))
        spine = t.grow(points, normals, size, flow, lift=0.60, gravity=0.55, offset=off, rise=rise, steps=9, jitter=0.22, frame=0.068)
        t.cards(spine, 0.029, CURLY, curl=0.009, taper=0.15, turn=0.7)
    return t


def afro_shape(head, radius, low=0.02):
    """Pushes the scalp out to a rounded volume."""
    centre = head.centre + np.array([0.0, 0.012, 0.004])

    def shape(points, normals, offset):
        out = unit(points - centre)
        near = smoothstep(-0.05, low + 0.06, points[:, 1] - head.eye[1])
        front = smoothstep(-0.005, 0.045, points[:, 2] - head.eye[2])
        reach = np.linalg.norm(points - centre, axis=1)
        grow = offset * (0.35 + 0.65 * near) * (0.45 + 0.55 * front)
        target = radius * (0.95 + 0.05 * near) + offset * 0.25
        length = np.maximum(reach + 0.002, np.minimum(reach + grow, np.maximum(target, reach + grow * 0.55)))
        return centre + out * length[:, None], unit(out + normals * 0.3)

    return shape


def afro(gender):
    t = Tress(gender, 10)
    h = t.head
    big = 0.052 if gender == "male" else 0.066
    shape = afro_shape(h, 0.142 if gender == "male" else 0.152)
    layers = [big * k for k in (0.12, 0.35, 0.6, 0.8, 0.93, 1.0)]
    t.shells(layers, h.scalp, shape=shape, scale=70.0)
    points, normals = t.roots(420)
    outer, out = shape(points, normals, big * 0.92)
    tips = outer + unit(out + t.random.normal(0, 0.35, out.shape)) * 0.012
    steps = np.linspace(0, 1, 4)[None, :, None]
    spine = outer[:, None] * (1 - steps) + tips[:, None] * steps
    t.cards(spine, 0.020, CURLY, taper=0.2, turn=1.5, puff=1.0)
    return t


def short_afro(gender):
    t = Tress(gender, 11)
    h = t.head
    layers = (0.003, 0.007, 0.011, 0.015, 0.018)
    t.shells(layers, h.scalp, scale=110.0, shape=afro_shape(h, 0.118))
    return t


def flat_cards(t, count, long, flow, width=0.020, where=None, columns=DENSE, curl=0.0, **options):
    points, normals = t.roots(count, where)
    size = long if np.isscalar(long) else long(points)
    settings = {"lift": 0.30, "gravity": 0.45, "steps": 10, "jitter": 0.05, "frame": 0.064, **options}
    t.cards(t.grow(points, normals, size, flow, **settings), width, columns, curl=curl)


def ends_at(head, level, least=0.05):
    """Length that brings each strand to the same height below the eyes."""

    def size(points):
        return np.maximum(points[:, 1] - head.eye[1] - level + 0.03, least)

    return size


def long_straight(gender):
    t = Tress(gender, 12)
    h = t.head
    flow = combed(h, part=0.012, down=0.75)
    under(t, 300, 0.07, flow, 0.024)
    end = -0.30 if gender == "female" else -0.17
    flat_cards(t, 300, ends_at(h, end), flow, 0.028, offset=0.007, rise=0.006, steps=9, gravity=0.75)
    flat_cards(t, 280, ends_at(h, end + 0.015), flow, 0.025, above(h, 0.04, 0.03), offset=0.013, rise=0.010, steps=9, gravity=0.75, columns=OPEN)
    return t


def wavy_long(gender):
    t = Tress(gender, 13)
    h = t.head
    flow = combed(h, part=-0.022, down=0.6)
    under(t, 300, 0.07, flow, 0.024)
    end = -0.23 if gender == "female" else -0.13
    flat_cards(t, 300, ends_at(h, end), flow, 0.031, offset=0.010, rise=0.018, steps=10, gravity=0.65, curl=0.007, jitter=0.10)
    flat_cards(t, 280, ends_at(h, end + 0.03), flow, 0.029, above(h, 0.03, 0.03), offset=0.019, rise=0.022, steps=10, gravity=0.65, curl=0.009, jitter=0.12, columns=OPEN)
    return t


def bob(gender):
    t = Tress(gender, 14)
    h = t.head
    flow = combed(h, part=-0.028, down=0.8)
    under(t, 300, 0.06, flow, 0.024)
    flat_cards(t, 320, ends_at(h, -0.095), flow, 0.026, offset=0.010, rise=0.010, steps=7, gravity=0.65)
    flat_cards(t, 280, ends_at(h, -0.085), flow, 0.024, above(h, 0.04, 0.03), offset=0.017, rise=0.010, steps=7, gravity=0.65, columns=OPEN)
    return t


def tie(t, point, count=420, width=0.020):
    """Hair pulled tight to one point."""
    points, normals = t.roots(count)
    reach = np.linalg.norm(point - points, axis=1) * 1.12
    spine = t.grow(points, normals, reach, toward(point), lift=0.12, gravity=0.0, offset=0.0055, rise=0.004, steps=8, jitter=0.03)
    t.cards(spine, width, DENSE)
    under(t, 260, 0.04, toward(point), 0.018)


def bundle(t, start, path, count, length, width, spread, gravity=0.9, steps=10, columns=DENSE, curl=0.0):
    """A free lock of hair leaving a tie."""
    random = t.random
    angle = random.uniform(0, 2 * np.pi, count)
    radius = np.sqrt(random.uniform(0, 1, count)) * spread
    side = np.array([1.0, 0.0, 0.0])
    up = unit(np.cross(path, side))
    points = start + (np.cos(angle) * radius)[:, None] * side * 0.6 + (np.sin(angle) * radius)[:, None] * up * 0.6
    normals = unit(np.cos(angle)[:, None] * side + np.sin(angle)[:, None] * up + unit(path) * 1.2)
    size = length * random.uniform(0.82, 1.0, count)
    spine = t.grow(points, normals, size, lambda p: np.broadcast_to(unit(path), p.shape), lift=0.55, gravity=gravity, offset=0.012, rise=0.0, steps=steps, jitter=0.10)
    t.cards(spine, width, columns, curl=curl, puff=0.6)


def ponytail(gender):
    t = Tress(gender, 15)
    h = t.head
    knot = h.eye * (0, 1, 1) + np.array([0.0, 0.048, 0.198])
    tie(t, knot)
    long = 0.27 if gender == "female" else 0.15
    bundle(t, knot, np.array([0, -0.15, 1.0]), 170, long, 0.021, 0.018, 1.0, 11)
    band(t, knot, np.array([0, -0.1, 1.0]), 0.014)
    return t


def band(t, centre, axis, radius):
    """Hair tie: a small ring."""
    axis = unit(axis)
    side = unit(np.cross(axis, UP))
    up = np.cross(side, axis)
    angle = np.linspace(0, 2 * np.pi, 15)
    ring = centre + (np.cos(angle)[:, None] * side + np.sin(angle)[:, None] * up) * radius
    t.tubes(ring[None], 0.0045, 6, 40.0, 0.5, tip=1.0)


def bun(gender):
    """Knot on the crown for women, low top knot for men."""
    t = Tress(gender, 16)
    h = t.head
    high = np.array([0.0, 0.112, 0.150]) if gender == "female" else np.array([0.0, 0.095, 0.165])
    away = unit(h.eye * (0, 1, 1) + high - h.centre)
    knot = h.centre + away * 0.13
    for _ in range(8):
        gap, _ = h.field.query(knot[None])
        knot = knot - away * (gap[0] - 0.008)
    tie(t, knot)
    side = unit(np.cross(away, SIDE))
    other = np.cross(away, side)
    size = 0.030 if gender == "female" else 0.022
    spines = []
    for _ in range(110):
        a = t.random.uniform(0, 2 * np.pi)
        b = np.linspace(0, np.pi * 1.25, 8) + t.random.uniform(-0.4, 0.4)
        tilt = t.random.uniform(-0.6, 0.6)
        ring = np.cos(b)[:, None] * (np.cos(a) * side + np.sin(a) * other)
        ring = ring + np.sin(b)[:, None] * unit(np.cross(away, np.cos(a) * side + np.sin(a) * other) + away * tilt)
        spines.append(knot + away * size * 0.55 + ring * size * t.random.uniform(0.82, 1.05))
    t.cards(np.stack(spines), 0.019, DENSE, taper=0.1, puff=0.9)
    return t


def rows_over(t, count, back_height, spacing_power=1.0):
    """Scalp rows from the forehead to the nape, for cornrows and braids."""
    h = t.head
    spines = []
    for i in range(count):
        s = (i + 0.5) / count * 2 - 1
        s = np.sign(s) * abs(s) ** spacing_power
        angle = s * 1.32
        steps = np.linspace(0, 1, 18)
        # Great-circle like paths around the skull centre.
        a = np.radians(np.interp(steps, [0, 1], [30 + 8 * abs(s), back_height]))
        out = np.stack([np.sin(angle) * np.clip(np.sin(a) * 1.25 + 0.30, 0.35, 1), np.sin(a) * np.cos(angle), -np.cos(a)], axis=1)
        line = h.centre + unit(out) * 0.13
        for _ in range(7):
            gap, normal = h.field.query(line)
            line = line - normal * (gap - 0.0025)[:, None]
        spines.append(line)
    return np.stack(spines)


def cornrows(gender):
    t = Tress(gender, 17)
    rows = rows_over(t, 13, 203)
    t.tubes(rows, 0.0058, 6, 34.0, 1.0, tip=0.8)
    ends = rows[:, -1]
    count = len(ends)
    tail = t.grow(ends, np.tile([0, -0.2, 1.0], (count, 1)), 0.10 if gender == "male" else 0.20, lambda p: np.broadcast_to(DOWNWARD, p.shape), lift=0.3, gravity=0.9, offset=0.009, steps=9, jitter=0.04)
    t.tubes(tail, 0.0055, 6, 34.0, 1.0)
    return t


DOWNWARD = np.array([0.0, -1.0, 0.15])


def braids(gender):
    """Box braids to the shoulders."""
    t = Tress(gender, 18)
    h = t.head
    under(t, 300, 0.045, combed(h, part=0.0, down=0.7), 0.020)
    points, normals = t.roots(135)
    long = ends_at(h, -0.20 if gender == "female" else -0.10, 0.09)(points)
    spine = t.grow(points, normals, long, combed(h, part=0.0, down=0.7), lift=0.45, gravity=0.85, offset=0.010, rise=0.010, steps=14, jitter=0.05, frame=0.066)
    t.tubes(spine, 0.0050, 5, 34.0, 1.0)
    return t


def locs(gender):
    t = Tress(gender, 19)
    h = t.head
    under(t, 300, 0.040, combed(h, down=0.55), 0.020)
    points, normals = t.roots(110)
    long = ends_at(h, -0.17, 0.08)(points) * t.random.uniform(0.75, 1.08, len(points))
    spine = t.grow(points, normals, long, combed(h, down=0.55), lift=0.60, gravity=0.75, offset=0.013, rise=0.014, steps=13, jitter=0.12, frame=0.066)
    t.tubes(spine, 0.0062, 5, 16.0, 1.0, rough=0.10, tip=0.6)
    return t


# Name -> (builder, head it is built on). The rig fits it to any other head.
STYLES = {
    "buzz": (buzz, "male"),
    "short": (short, "male"),
    "fade": (fade, "male"),
    "side_part": (side_part, "male"),
    "slick_back": (slick_back, "male"),
    "receding": (receding, "male"),
    "curly": (curly, "male"),
    "curly_long": (curly_long, "female"),
    "afro": (afro, "female"),
    "short_afro": (short_afro, "male"),
    "long": (long_straight, "female"),
    "wavy": (wavy_long, "female"),
    "bob": (bob, "female"),
    "ponytail": (ponytail, "female"),
    "man_bun": (bun, "male"),
    "bun": (bun, "female"),
    "cornrows": (cornrows, "male"),
    "braids": (braids, "female"),
    "locs": (locs, "male"),
}
