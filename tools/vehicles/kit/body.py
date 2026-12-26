"""Implicit car body: a lower hull and a greenhouse, each the smooth
intersection of a side, top, front and rear design surface."""

import numpy as np

from .curves import Curve, as_curve, smax, smin, smoothstep

DEFAULTS = {
    # Fractions of half width by s (0 = front bumper, 1 = rear bumper).
    "plan": [(0, 0.90), (0.06, 0.955), (0.16, 0.995), (0.5, 1.0), (0.84, 0.99), (0.95, 0.95), (1, 0.90)],
    # Centre height of the lower hull by s (bonnet, belt, boot).
    "top": [(0, 0.66), (0.04, 0.74), (0.15, 0.85), (0.3, 0.94), (0.7, 1.0), (1, 1.02)],
    # How much lower the hull top is at its side edge than at the centre.
    "crown": [(0, 0.10), (0.3, 0.05), (0.7, 0.05), (1, 0.08)],
    # Inset (m) of the side by relative height: 0 sill, 1 belt.
    "section": [(-0.2, 0.12), (0, 0.055), (0.07, 0.018), (0.22, 0.012), (0.4, 0.026), (0.62, 0.012),
                (0.76, 0.0), (0.88, 0.012), (1.0, 0.045), (1.2, 0.12)],
    "section_amp": 1.0,
    "sill": [(0, 0.2), (0.12, 0.17), (0.85, 0.17), (1, 0.26)],
    "floor": [(0, 0.2), (0.1, 0.16), (0.85, 0.16), (1, 0.27)],
    # Setback (m) of bumper faces by height.
    "nose": [(0.1, 0.12), (0.2, 0.04), (0.33, 0.0), (0.52, 0.0), (0.64, 0.03), (0.74, 0.1), (0.9, 0.4)],
    "tail": [(0.1, 0.2), (0.26, 0.06), (0.4, 0.0), (0.6, 0.0), (0.72, 0.04), (0.95, 0.07), (1.1, 0.1)],
    # Extra setback at the outer corners: amount (m) and exponent.
    "nose_sweep": (0.26, 3.0),
    "tail_sweep": (0.16, 3.4),
    "edge_top": [(0, 0.10), (0.3, 0.06), (1, 0.06)],
    "edge_front": 0.07,
    "edge_rear": 0.06,
    "edge_corner": 0.16,
    "edge_floor": 0.05,
    # Raised wing tops: amount by s, centred at a fraction of half width.
    "wing": 0.0,
    "wing_at": 0.8,
    "wing_width": 0.17,
    # Ridges on the bonnet: (x front, x cowl, amount, width).
    "ridges": [],
    # Sharp lines on the side: (relative heights by s, amount, width up, width down, s0, s1).
    "creases": [],
    "flare": (0.02, 0.02),
    "flare_reach": 1.5,
    "arch_gap": 0.055,
    "arch_lift": 0.01,
    # Greenhouse. None for open cars and one-box shapes that use `top` only.
    "roof": [(0.28, 0.9), (0.45, 1.38), (0.56, 1.45), (0.72, 1.36), (0.88, 1.0)],
    "roof_blur": 0.02,
    "roof_crown": 0.045,
    "cabin": [(0.25, 0.94), (0.5, 0.95), (0.9, 0.86)],
    "lean": 0.30,
    "bow": 0.10,
    "screen_curve": 0.16,
    "rear_curve": 0.12,
    "screen_split": 0.55,
    "edge_rail": [(0, 0.07), (1, 0.07)],
    "seam": [(0, 0.012), (1, 0.012)],
    # Optional upright ends for vans, SUVs and buses: setback by height.
    "cabin_front": None,
    "cabin_rear": None,
    "cabin_rear_sweep": (0.10, 3.0),
    "cabin_front_sweep": (0.10, 3.0),
    "edge_cabin_rear": 0.06,
}


class CarBody:
    def __init__(self, params):
        p = dict(DEFAULTS)
        p.update(params)
        self.p = p
        self.length, self.width, self.height = p["length"], p["width"], p["height"]
        self.half = self.width * 0.5
        y_front = self.length * 0.5 - p["overhang"]
        self.axles = [y_front, y_front - p["wheelbase"]]
        self.wheel_r = p["wheel_r"]
        self.arch_r = self.wheel_r + p["arch_gap"]
        self.arch_z = self.wheel_r + p["arch_lift"]
        blur = p.get("blur", 0.012)
        self.plan = Curve(p["plan"], blur)
        self.top = Curve(p["top"], blur)
        self.crown = as_curve(p["crown"], 0.02)
        self.section = Curve(p["section"], p.get("section_blur", 0.02))
        self.section_amp = as_curve(p["section_amp"], 0.02)
        self.sill = as_curve(p["sill"], 0.02)
        self.floor = as_curve(p["floor"], 0.02)
        self.nose = Curve(p["nose"], p.get("nose_blur", 0.018))
        self.tail = Curve(p["tail"], p.get("tail_blur", 0.018))
        self.edge_top = as_curve(p["edge_top"], 0.02)
        self.wing = as_curve(p["wing"], 0.02)
        self.creases = [(as_curve(c[0], 0.02),) + tuple(c[1:]) for c in p["creases"]]
        self.open_top = p["roof"] is None
        if not self.open_top:
            self.roof = Curve(p["roof"], p["roof_blur"])
            self.cabin = as_curve(p["cabin"], 0.02)
            self.lean = as_curve(p["lean"], 0.02)
            self.edge_rail = as_curve(p["edge_rail"], 0.02)
            self.seam = as_curve(p["seam"], 0.02)
            self.cabin_front = p["cabin_front"] and Curve(p["cabin_front"], 0.02)
            self.cabin_rear = p["cabin_rear"] and Curve(p["cabin_rear"], 0.02)
        self.extras = p.get("extras", [])

    def s(self, y):
        return 0.5 - y / self.length

    def y(self, s):
        return (0.5 - s) * self.length

    # --- design surfaces --------------------------------------------------------

    def belt(self, s):
        """Height of the shoulder where the side windows start."""
        return self.top(s) - self.crown(s)

    def hull_top(self, x, y):
        p, s = self.p, self.s(y)
        half = self.plan(s) * self.half
        r = np.abs(x) / half
        height = self.top(s) - self.crown(s) * np.minimum(r, 1.3) ** 2.2
        height = height + self.wing(s) * np.exp(-(((r - p["wing_at"]) / p["wing_width"]) ** 2))
        for x0, x1, amount, width in p["ridges"]:
            s1 = p.get("ridge_end", 0.3)
            at = x0 + (x1 - x0) * np.clip(s / s1, 0, 1)
            shape = np.exp(-np.abs(np.abs(x) - at) / width)
            height = height + amount * shape * smoothstep(0.0, 0.06, s)
        return height

    def side(self, y, z):
        """Half width of the lower hull at a point of the side view."""
        s = self.s(y)
        base = self.sill(s)
        v = (z - base) / np.maximum(self.belt(s) - base, 0.05)
        v = np.clip(v, -0.2, 1.2)
        half = self.plan(s) * self.half - self.section(v) * self.section_amp(s)
        for line, amount, up, down, s0, s1 in self.creases:
            t = v - line(s)
            ridge = np.where(t > 0, np.exp(-t / up), np.exp(t / down))
            gate = smoothstep(s0 - 0.04, s0 + 0.04, s) * (1 - smoothstep(s1 - 0.04, s1 + 0.04, s))
            half = half + amount * ridge * gate
        for axle, amount in zip(self.axles, self.p["flare"]):
            if amount == 0.0:
                continue
            r = np.hypot(y - axle, z - self.arch_z) / self.arch_r
            half = half + amount * (1 - smoothstep(1.04, self.p["flare_reach"], r))
        return half

    def hull(self, x, y, z):
        p, s, ax = self.p, self.s(y), np.abs(x)
        slope = self.top.d(s) / self.length
        d_top = (z - self.hull_top(x, y)) / np.sqrt(1 + slope * slope)
        d_side = ax - self.side(y, z)
        f = smax(d_side, d_top, self.edge_top(s))
        r = ax / self.half
        amount, power = p["nose_sweep"]
        bend = amount * power * r ** (power - 1) / self.half
        face = self.length * 0.5 - self.nose(z) - amount * r**power
        d_front = (y - face) / np.sqrt(1 + self.nose.d(z) ** 2 + bend * bend)
        corner = p["edge_corner"]
        flat = smax(d_front, d_side, corner)
        f = smax(f, smax(flat, d_top, p["edge_front"]), 1e-4)
        amount, power = p["tail_sweep"]
        bend = amount * power * r ** (power - 1) / self.half
        face = -self.length * 0.5 + self.tail(z) + amount * r**power
        d_rear = (face - y) / np.sqrt(1 + self.tail.d(z) ** 2 + bend * bend)
        flat = smax(d_rear, d_side, corner)
        f = smax(f, smax(flat, d_top, p["edge_rear"]), 1e-4)
        return smax(f, self.floor(s) - z, p["edge_floor"])

    def cabin_half(self, y, z):
        s = self.s(y)
        up = np.maximum(z - self.belt(s), -0.1)
        return self.plan(s) * self.half * self.cabin(s) - self.lean(s) * up - self.p["bow"] * up * up

    def roof_height(self, x, y):
        p = self.p
        split = p["screen_split"]
        front = 1 - smoothstep(split - 0.1, split + 0.1, self.s(y))
        shift = x * x * (p["screen_curve"] * front - p["rear_curve"] * (1 - front))
        s = self.s(y + shift)
        return self.roof(s) - p["roof_crown"] * (x / 0.6) ** 2, self.roof.d(s) / self.length

    def greenhouse(self, x, y, z):
        p, s, ax = self.p, self.s(y), np.abs(x)
        height, slope = self.roof_height(x, y)
        d_top = (z - height) / np.sqrt(1 + slope * slope)
        lean = self.lean(s)
        d_side = (ax - self.cabin_half(y, z)) / np.sqrt(1 + lean * lean)
        f = smax(d_top, d_side, self.edge_rail(s))
        # Only exists above the shoulder and between the ends of the roof line.
        f = np.maximum(f, self.belt(s) - 0.12 - z)
        first, last = p["roof"][0][0], p["roof"][-1][0]
        f = np.maximum(f, np.maximum(first - s, s - last) * self.length)
        r = ax / self.half
        if self.cabin_front:
            amount, power = p["cabin_front_sweep"]
            face = self.length * 0.5 - self.cabin_front(z) - amount * r**power
            d = (y - face) / np.sqrt(1 + self.cabin_front.d(z) ** 2)
            f = smax(f, d, p.get("edge_cabin_front", 0.08))
        if self.cabin_rear:
            amount, power = p["cabin_rear_sweep"]
            face = -self.length * 0.5 + self.cabin_rear(z) + amount * r**power
            d = (face - y) / np.sqrt(1 + self.cabin_rear.d(z) ** 2)
            f = smax(f, d, p["edge_cabin_rear"])
        return f

    def f(self, x, y, z):
        value = self.hull(x, y, z)
        if not self.open_top:
            value = smin(value, self.greenhouse(x, y, z), self.seam(self.s(y)))
        for kind, shape, k in self.extras:
            d = shape(np.abs(x), y, z)
            value = smin(value, d, k) if kind == "add" else smax(value, -d, k)
        return value

    # --- side view helpers --------------------------------------------------------

    def bounds(self):
        pad = 0.12
        return (
            (-0.05, -self.length * 0.5 - pad, 0.02),
            (self.half + pad, self.length * 0.5 + pad, self.height + 0.1),
        )

    def window_band(self, rail, belt_gap=0.012, count=240):
        """Side glass area: above the belt and `rail(s)` below the roof line,
        as (y, low, high) samples from front to rear."""
        s = np.linspace(0.0, 1.0, count)
        low = self.belt(s) + belt_gap
        high = self.roof(s) - as_curve(rail, 0.01)(s)
        if self.cabin_rear:
            z = np.linspace(0.6, self.height, 200)
            edge = -self.length * 0.5 + self.cabin_rear(z)
            limit = np.interp(self.y(s), edge[::-1], z[::-1], left=0.0, right=9.0)
            high = np.minimum(high, limit)
        return self.y(s), low, high
