"""Design curves and 2D outlines. Everything is plain numpy."""

import numpy as np


def pchip(points):
    """Monotone cubic through (x, y) points, clamped outside the range."""
    pts = sorted(points)
    x = np.array([p[0] for p in pts], dtype=float)
    y = np.array([p[1] for p in pts], dtype=float)
    if len(x) == 1:
        return lambda q: np.full(np.shape(q), y[0])
    h = np.diff(x)
    d = np.diff(y) / h
    m = np.zeros_like(y)
    m[0], m[-1] = d[0], d[-1]
    for i in range(1, len(x) - 1):
        if d[i - 1] * d[i] > 0:
            w1, w2 = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
            m[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i])

    def evaluate(q):
        q = np.clip(np.asarray(q, dtype=float), x[0], x[-1])
        i = np.clip(np.searchsorted(x, q, side="right") - 1, 0, len(h) - 1)
        t = (q - x[i]) / h[i]
        t2, t3 = t * t, t * t * t
        return (
            (2 * t3 - 3 * t2 + 1) * y[i]
            + (t3 - 2 * t2 + t) * h[i] * m[i]
            + (-2 * t3 + 3 * t2) * y[i + 1]
            + (t3 - t2) * h[i] * m[i + 1]
        )

    return evaluate


class Curve:
    """A pchip through control points, blurred so reflections stay smooth.

    blur is in the same unit as x. Slopes continue past both ends, so the
    blur does not flatten them. `d` gives the derivative.
    """

    def __init__(self, points, blur=0.0, samples=1600):
        base = pchip(points)
        lo = min(p[0] for p in points)
        hi = max(p[0] for p in points)
        pad = max(blur * 4.0, (hi - lo) * 0.02, 1e-6)
        self.x = np.linspace(lo - pad, hi + pad, samples)
        step = self.x[1] - self.x[0]
        eps = (hi - lo) * 1e-3 + 1e-9
        slope_lo = (base(lo + eps) - base(lo)) / eps
        slope_hi = (base(hi) - base(hi - eps)) / eps
        y = base(self.x)
        y = np.where(self.x < lo, base(lo) + (self.x - lo) * slope_lo, y)
        y = np.where(self.x > hi, base(hi) + (self.x - hi) * slope_hi, y)
        if blur > 0.0:
            n = max(int(np.ceil(blur * 3.0 / step)), 1)
            kernel = np.exp(-0.5 * (np.arange(-n, n + 1) * step / blur) ** 2)
            kernel /= kernel.sum()
            padded = np.concatenate(
                [
                    y[0] + (np.arange(-n, 0)) * (y[1] - y[0]),
                    y,
                    y[-1] + (np.arange(1, n + 1)) * (y[-1] - y[-2]),
                ]
            )
            y = np.convolve(padded, kernel, mode="valid")
        self.y = y
        self.dy = np.gradient(self.y, self.x)

    def __call__(self, q):
        return np.interp(q, self.x, self.y)

    def d(self, q):
        return np.interp(q, self.x, self.dy)


def as_curve(value, blur=0.0):
    """Accepts a number, a list of control points or a ready Curve."""
    if isinstance(value, Curve):
        return value
    if np.isscalar(value):
        return Curve([(0.0, float(value)), (1.0, float(value))])
    return Curve(value, blur)


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def smax(a, b, k):
    """Smooth maximum: rounds the edge between two half-spaces (radius ~ k)."""
    k = np.maximum(k, 1e-6)
    h = np.maximum(k - np.abs(a - b), 0.0) / k
    return np.maximum(a, b) + h * h * k * 0.25


def smin(a, b, k):
    return -smax(-a, -b, k)


# --- outlines ------------------------------------------------------------------


def rounded(points, radius=0.02, step=0.03):
    """Closed polygon with rounded corners. Points are (a, b) or (a, b, r)."""
    pts = [(p[0], p[1], p[2] if len(p) > 2 else radius) for p in points]
    out = []
    n = len(pts)
    for i in range(n):
        p = np.array(pts[i][:2], dtype=float)
        a = np.array(pts[i - 1][:2], dtype=float)
        b = np.array(pts[(i + 1) % n][:2], dtype=float)
        r = pts[i][2]
        va, vb = a - p, b - p
        la, lb = np.linalg.norm(va), np.linalg.norm(vb)
        if r <= 1e-4 or la < 1e-6 or lb < 1e-6:
            out.append(p)
            continue
        va, vb = va / la, vb / lb
        cosine = np.clip(np.dot(va, vb), -1.0, 1.0)
        half = np.arccos(cosine) * 0.5
        if half > np.pi * 0.5 - 0.03 or half < 0.02:
            out.append(p)
            continue
        cut = min(r / np.tan(half), la * 0.49, lb * 0.49)
        start, end = p + va * cut, p + vb * cut
        turn = np.pi - 2.0 * half
        count = max(int(np.ceil(turn / 0.35)), 1)
        for k in range(count + 1):
            t = k / count
            # Quadratic through the corner is close enough to an arc here.
            out.append((1 - t) ** 2 * start + 2 * t * (1 - t) * p + t * t * end)
    return densify(np.array(out), step, closed=True)


def densify(points, step, closed=False):
    pts = np.asarray(points, dtype=float)
    out = []
    n = len(pts)
    last = n if closed else n - 1
    for i in range(last):
        a, b = pts[i], pts[(i + 1) % n]
        gap = np.linalg.norm(b - a)
        if gap < 1e-7:
            continue
        for k in range(max(int(np.ceil(gap / step)), 1)):
            out.append(a + (b - a) * k / max(int(np.ceil(gap / step)), 1))
    if not closed:
        out.append(pts[-1])
    return np.array(out)


def resample(points, count):
    """Evenly spaced points along an open polyline."""
    pts = np.asarray(points, dtype=float)
    arc = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
    q = np.linspace(0.0, arc[-1], count)
    return np.stack([np.interp(q, arc, pts[:, i]) for i in range(pts.shape[1])], axis=1)


def signed_area(poly):
    x, y = poly[:, 0], poly[:, 1]
    return 0.5 * np.sum(x * np.roll(y, -1) - np.roll(x, -1) * y)


def inset(poly, amount):
    """Moves a closed polygon inward (negative: outward) by `amount`."""
    pts = np.asarray(poly, dtype=float)
    if signed_area(pts) < 0:
        return inset(pts[::-1], amount)[::-1]
    before = pts - np.roll(pts, 1, axis=0)
    after = np.roll(pts, -1, axis=0) - pts
    before /= np.maximum(np.linalg.norm(before, axis=1, keepdims=True), 1e-9)
    after /= np.maximum(np.linalg.norm(after, axis=1, keepdims=True), 1e-9)
    n1 = np.stack([-before[:, 1], before[:, 0]], axis=1)
    n2 = np.stack([-after[:, 1], after[:, 0]], axis=1)
    mid = n1 + n2
    mid /= np.maximum(np.linalg.norm(mid, axis=1, keepdims=True), 1e-9)
    scale = 1.0 / np.maximum(np.sum(mid * n1, axis=1), 0.35)
    return pts + mid * (amount * scale)[:, None]


def clip(poly, a, b):
    """Keeps the part of a polygon on the left of the line a -> b."""
    a, b = np.asarray(a, dtype=float), np.asarray(b, dtype=float)
    d = b - a
    normal = np.array([-d[1], d[0]])
    side = (poly - a) @ normal
    out = []
    n = len(poly)
    for i in range(n):
        j = (i + 1) % n
        if side[i] >= 0:
            out.append(poly[i])
        if (side[i] >= 0) != (side[j] >= 0):
            t = side[i] / (side[i] - side[j])
            out.append(poly[i] + (poly[j] - poly[i]) * t)
    return np.array(out)


def inside(poly, q):
    """Vectorised point-in-polygon. q: (n, 2)."""
    poly = np.asarray(poly)
    x, y = q[:, 0], q[:, 1]
    result = np.zeros(len(q), dtype=bool)
    low, high = poly.min(axis=0) - 1e-6, poly.max(axis=0) + 1e-6
    box = (x >= low[0]) & (x <= high[0]) & (y >= low[1]) & (y <= high[1])
    if not box.any():
        return result
    xs, ys = x[box], y[box]
    hit = np.zeros(len(xs), dtype=bool)
    n = len(poly)
    for i in range(n):
        ax, ay = poly[i]
        bx, by = poly[(i + 1) % n]
        if ay == by:
            continue
        cross = (ay > ys) != (by > ys)
        hit ^= cross & (xs < (bx - ax) * (ys - ay) / (by - ay) + ax)
    result[box] = hit
    return result


def arc(center, radius, start, end, count=16):
    angles = np.linspace(np.radians(start), np.radians(end), count)
    return [(center[0] + radius * np.cos(t), center[1] + radius * np.sin(t)) for t in angles]


def ellipse(center, rx, rz, count=28, tilt=0.0):
    t = np.linspace(0, 2 * np.pi, count, endpoint=False)
    c, s = np.cos(np.radians(tilt)), np.sin(np.radians(tilt))
    x, y = rx * np.cos(t), rz * np.sin(t)
    return np.stack([center[0] + x * c - y * s, center[1] + x * s + y * c], axis=1)
