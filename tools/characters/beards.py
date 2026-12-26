"""Beards: cards rooted on the jaw. Every vertex remembers its root, so the
morphs of the head (jaw, chin, mouth shapes) carry the hair with them."""

import numpy as np

from hair import DENSE, OPEN, Tress, head, unit
from regions import smoothstep
from skin_textures import beard_area, lip_distance

UP = np.array([0.0, 1.0, 0.0])


class Beard(Tress):
    def __init__(self, seed):
        super().__init__("male", seed)
        h = head("male")
        centre = h.points[h.quads].mean(axis=1)
        x, y = np.abs(centre[:, 0]), centre[:, 1] - h.eye[1]
        lips = lip_distance(x, y) > -0.001
        inner = centre[:, 2] - h.eye[2] > -0.008
        self.area = beard_area(centre, h.eye) * ~(lips & (x < 0.026)) * ~(inner & (x < 0.02) & (y > -0.09))
        self.x, self.y = x, y
        self.starts = []

    def strands(self, count, where, length, out, width, columns, steps=4, offset=0.004, jitter=0.12, side=0.35):
        points, normals = self.head.scatter(count, self.area * where, self.random.randint(1 << 30))

        def flow(p):
            away = np.sign(p[:, 0:1]) * np.minimum(np.abs(p[:, 0:1]) / 0.02, 1)
            middle = smoothstep(0.03, 0.0, np.abs(p[:, 0:1]))
            above = smoothstep(-0.070, -0.062, p[:, 1:2] - self.head.eye[1])
            return -UP * 1.0 + np.array([1.0, 0, 0]) * away * side * (0.3 + 1.6 * middle * above)

        size = length(points) if callable(length) else length
        spine = self.grow(points, normals, size, flow, lift=out, gravity=0.25, offset=offset, steps=steps, jitter=jitter, cling=0.0)
        self.cards(spine, width, columns, puff=0.8)
        self.starts.append(np.repeat(points, spine.shape[1] * 2, axis=0))

    def roots_of(self, used):
        return np.concatenate(self.starts)[used]


def upper_lip(b):
    return ((b.y > -0.067) & (b.x < 0.034) & (b.y < -0.040)).astype(float)


def chin(b):
    return smoothstep(0.036, 0.024, b.x) * (b.y < -0.066)


def mustache():
    b = Beard(1)
    b.strands(200, upper_lip(b), 0.013, 0.30, 0.0075, DENSE, steps=3, offset=0.0035, side=1.0)
    return b


def goatee():
    b = Beard(2)
    b.strands(150, upper_lip(b), 0.011, 0.28, 0.007, DENSE, steps=3, offset=0.0030, side=1.0)
    around = np.maximum(chin(b), ((b.x > 0.026) & (b.x < 0.036) & (b.y < -0.055) & (b.y > -0.095)) * 0.8)
    b.strands(230, around, 0.015, 0.35, 0.010, OPEN, steps=3, offset=0.0045)
    return b


def full():
    b = Beard(3)
    b.strands(150, upper_lip(b), 0.012, 0.30, 0.0075, DENSE, steps=3, offset=0.0035, side=1.0)
    b.strands(330, np.ones(len(b.x)), 0.016, 0.35, 0.014, DENSE, steps=2, offset=0.0050)
    b.strands(130, chin(b), 0.019, 0.45, 0.012, OPEN, steps=3, offset=0.0070)
    return b


def long_beard():
    b = Beard(4)
    b.strands(150, upper_lip(b), 0.017, 0.32, 0.008, DENSE, steps=3, offset=0.0045, side=0.8)
    b.strands(260, np.ones(len(b.x)), 0.020, 0.35, 0.015, DENSE, steps=2, offset=0.0065)

    def size(points):
        low = smoothstep(-0.055, -0.100, points[:, 1] - b.head.eye[1])
        return 0.020 + 0.060 * low * smoothstep(0.065, 0.02, np.abs(points[:, 0]))

    b.strands(220, smoothstep(0.07, 0.04, b.x), size, 0.40, 0.017, OPEN, steps=5, offset=0.012)
    return b


STYLES = {"mustache": mustache, "goatee": goatee, "full": full, "long": long_beard}

__all__ = ["STYLES", "Beard", "unit"]
