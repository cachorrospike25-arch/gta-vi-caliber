"""Motorcycles and scooters: frame, engine, fork, tank, seat, fairings.
Everything that steers goes to the part "fork"; its pivot is the steering
head and its tilt is the caster angle."""

import numpy as np

from . import panels, parts
from .assemble import Model, simplified
from .coach import gauge_mesh
from .curves import rounded, smin
from .geo import ball, box, lathe, merge, prism, rect, rod, smooth_path, sweep, tube
from .skin import capsule, ellipsoid, round_box


class Bike:
    def __init__(self, name, maker, wheelbase, r_front, r_rear, rake=24.0, head=None, trail=0.10):
        self.name, self.maker = name, maker
        self.y_front, self.y_rear = wheelbase * 0.5, -wheelbase * 0.5
        self.r_front, self.r_rear = r_front, r_rear
        self.rake = np.radians(rake)
        self.pieces = {"body": [], "fork": []}
        self.marks = {}
        # Steering head: on the steering axis, above the front axle.
        height = head or 0.88
        up = height - r_front
        self.head = np.array([0.0, self.y_front - np.tan(self.rake) * up + 0.045, height])
        self.axis = np.array([0.0, -np.sin(self.rake), np.cos(self.rake)])
        self.trail = trail
        self.extra = []

    def add(self, g, part="body", mirror=False):
        self.pieces.setdefault(part, []).append(g)
        if mirror:
            self.pieces[part].append(g.mirrored())
        return g

    def shell(self, f, lo, hi, look, count, part="body", step=0.014):
        """Closed implicit shape; f takes |x| so it is symmetric."""
        g = panels.blob(lambda x, y, z: f(np.abs(x), y, z), lo, hi, step, count, look)
        return self.add(g, part)

    # --- chassis -------------------------------------------------------------------

    def fork(self, spread=0.095, radius=0.021, look="satin", lower="dark_metal", fender="paint", fender_arc=(35, 150),
             fender_gap=0.03, tyre_w=0.12, brake=True, single_plate=0.0):
        axle = np.array([0.0, self.y_front, self.r_front])
        for side in (-1, 1):
            foot = axle + (side * spread, 0, 0)
            top = foot + self.axis * (np.linalg.norm(self.head - axle) + 0.03)
            knee = foot + self.axis * 0.30
            self.add(rod(foot - self.axis * 0.02, knee, radius * 1.35, seg=10, pal=lower), "fork")
            self.add(rod(knee, top, radius, seg=10, pal=look), "fork")
            self.add(rod(foot + (side * 0.02, 0, 0), foot - (side * 0.02, 0, 0), 0.028, seg=10, pal=lower), "fork")
        self.add(rod(axle - (spread, 0, 0), axle + (spread, 0, 0), 0.012, seg=8, pal="dark_metal"), "fork")
        for lift in (-0.12, 0.02):
            at = self.head + self.axis * lift
            offset = np.array([0, 0.035, 0.01])
            self.add(box((spread * 2 + 0.06, 0.07, 0.028), tuple(at + offset * 0.4), "dark_metal", 0.008), "fork")
        if brake:
            for side in (-1, 1):
                disc = lathe([(0.075, 0.0), (0.148, 0.0), (0.148, 0.005), (0.075, 0.005)], 26, "disc", 30)
                self.add(disc.rotate("y", 90).move(side * (spread - 0.028), self.y_front, self.r_front), "fork")
                self.add(box((0.03, 0.05, 0.09), (side * (spread - 0.02), self.y_front - 0.13, self.r_front + 0.045),
                             "caliper", 0.008), "fork")
        if fender:
            self.fender(self.y_front, self.r_front, fender, fender_arc, fender_gap, tyre_w, "fork")

    def fender(self, y, r, look, arc=(20, 150), gap=0.03, width=0.13, part="body", thick=0.004, lip=0.035):
        t = np.radians(np.linspace(arc[0], arc[1], 14))
        path = np.stack([np.zeros(14), y + (r + gap) * np.cos(t), r + (r + gap) * np.sin(t)], axis=1)
        ups = np.stack([np.zeros(14), np.cos(t), np.sin(t)], axis=1)
        w = width * 0.5 + 0.012
        profile = [(-w, -lip), (-w * 0.92, -lip * 0.25), (-w * 0.55, 0.0), (0, 0.006), (w * 0.55, 0.0), (w * 0.92, -lip * 0.25),
                   (w, -lip), (w - thick, -lip), (w * 0.88, -lip * 0.3), (0, -thick), (-w * 0.88, -lip * 0.3), (-w + thick, -lip)]
        g = sweep(path, profile, look, ups, angle=50)
        return self.add(g, part)

    def bars(self, width=0.66, rise=0.06, back=0.10, look="dark_metal", grip="rubber", clip=False, mirrors=True,
             mirror_look="gloss_black", mirror_z=0.17):
        """Handlebar with grips, levers and mirrors, from the steering head."""
        base = self.head + self.axis * 0.05
        w = width * 0.5
        if clip:
            for side in (-1, 1):
                a = base + (side * 0.10, 0.02, -0.06)
                b = base + (side * w, -back, -0.09 + rise)
                self.add(rod(a, b, 0.012, seg=8, pal=look), "fork")
        else:
            pts = [base + (-w, -back, rise), base + (-w * 0.55, -back * 0.55, rise * 1.02), base + (-0.10, 0.0, 0.03),
                   base + (0.10, 0.0, 0.03), base + (w * 0.55, -back * 0.55, rise * 1.02), base + (w, -back, rise)]
            self.add(tube(smooth_path(pts, 18), 0.0125, 8, look), "fork")
        for side in (-1, 1):
            end = base + (side * w, -back, (-0.09 + rise) if clip else rise)
            inner = base + (side * (w - 0.13), -back * (0.8 if clip else 0.78), (-0.085 + rise) if clip else rise)
            self.add(rod(inner, end + (side * 0.012, 0, 0), 0.0175, seg=10, pal=grip), "fork")
            lever = [inner + (side * 0.0, 0.03, 0.0), inner + (side * 0.02, 0.06, 0.002), end + (side * -0.01, 0.055, -0.004)]
            self.add(tube(lever, 0.005, 5, "satin"), "fork")
            self.add(box((0.05, 0.04, 0.035), tuple(inner + (-side * 0.03, 0.005, 0.0)), "dash", 0.006), "fork")
            if mirrors:
                foot = inner + (-side * 0.01, 0.01, 0.01)
                tip = foot + (side * 0.10, 0.02, mirror_z)
                self.add(tube([foot, foot + (side * 0.03, 0.01, mirror_z * 0.6), tip], 0.005, 5, look), "fork")
                shell = panels.blob(
                    ellipsoid(tip + (side * 0.02, 0.005, 0.0), (0.066, 0.024, 0.042)),
                    tip + (side * 0.02, 0.005, 0) - 0.08, tip + (side * 0.02, 0.005, 0) + 0.08, 0.009, 90, mirror_look)
                self.add(shell, "fork")
                face = prism(rounded([(-0.052, -0.03), (0.052, -0.03), (0.052, 0.03), (-0.052, 0.03)], 0.022, 0.03), 0.003,
                             "mirror")
                self.add(face.rotate("x", 90).move(*(tip + (side * 0.02, -0.017, 0.0))), "fork")
        self.marks["grip"] = [tuple(base + (-w + 0.07, -back, (-0.09 + rise) if clip else rise)),
                              tuple(base + (w - 0.07, -back, (-0.09 + rise) if clip else rise))]

    def clocks(self, size=0.15, up=0.10, tilt=35.0, ahead=0.04):
        at = self.head + self.axis * up + np.array([0, ahead, 0])
        housing = box((size + 0.03, size * 0.7, 0.04), (0, 0, -0.024), "dash", 0.012)
        panel = gauge_mesh(size, size * 0.42).move(0, 0, 0.0)
        g = merge([housing, panel]).rotate("x", 90 - tilt + 0.0)
        g.move(*at)
        self.add(g, "fork")
        self.marks["gauge"] = tuple(at)

    def headlamp(self, at, radius=0.085, look="lamp_low", shell="paint", part="fork"):
        x, y, z = at
        r = radius
        bucket = lathe([(0, -r * 1.05), (r * 0.7, -r * 0.8), (r * 1.02, -r * 0.2), (r * 1.06, 0.0)], 22, shell, 50, cap=False)
        ring = lathe([(r * 1.08, -0.012), (r * 1.09, 0.008), (r * 0.98, 0.012), (r * 0.95, 0.002)], 22, "chrome", 50, cap=False)
        glass = lathe([(r * 0.96, 0.004), (r * 0.7, 0.018), (r * 0.36, 0.027), (0, 0.03)], 22, look, 80, cap=False)
        g = merge([bucket, ring, glass]).basis(np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], dtype=float), (x, y, z))
        self.add(g, part)
        self.marks["head"] = [(x, y + 0.03, z)]

    def swingarm(self, pivot, look="satin", width=0.11, thick=0.05, chain=True):
        a = np.asarray(pivot, dtype=float)
        for side in (-1, 1):
            foot = np.array([side * width, self.y_rear, self.r_rear])
            root = a + (side * width * 0.9, 0, 0)
            self.add(sweep([root, (root + foot) * 0.5 + (0, 0, 0.012), foot], rect(0.028, thick, 0.008), look,
                           np.array([0, 0, 1.0])))
            self.add(rod(foot - (side * 0.02, 0, 0), foot + (side * 0.025, 0, 0), 0.03, seg=10, pal="dark_metal"))
        disc = lathe([(0.06, 0.0), (0.11, 0.0), (0.11, 0.005), (0.06, 0.005)], 22, "disc", 30)
        self.add(disc.rotate("y", 90).move(width - 0.03, self.y_rear, self.r_rear))
        if chain:
            cog = lathe([(0.02, 0.0), (0.10, 0.0), (0.10, 0.008), (0.02, 0.008)], 22, "dark_metal", 30)
            self.add(cog.rotate("y", 90).move(-width + 0.018, self.y_rear, self.r_rear))
            for z in (0.095, -0.095):
                self.add(sweep([(-width + 0.022, self.y_rear, self.r_rear + z), (-width + 0.022, a[1] + 0.06, a[2] + z * 0.45)],
                               rect(0.012, 0.014), "dark_metal", np.array([0, 0, 1.0])))

    def engine(self, center, size=(0.17, 0.21, 0.13), fins=5, tilt=18.0, look="dark_metal", twin=False):
        """Crankcase, finned cylinder(s) and covers."""
        c = np.asarray(center, dtype=float)
        w, l, h = size
        pieces = [box((w * 1.7, l * 1.5, h * 1.5), (0, -0.01, 0), look, 0.03)]
        for side in (-1, 1):
            cover = lathe([(l * 0.42, 0), (l * 0.40, 0.03), (l * 0.2, 0.04), (0, 0.042)], 18, "satin", 40)
            pieces.append(cover.rotate("y", 90 * side).move(side * w * 0.85, -l * 0.18, -0.01))
            small = lathe([(l * 0.27, 0), (l * 0.25, 0.025), (0, 0.03)], 14, "engine", 40)
            pieces.append(small.rotate("y", 90 * side).move(side * w * 0.85, l * 0.42, 0.0))
        barrel = []
        for i in range(fins):
            barrel.append(box((w * (1.35 if i % 2 == 0 else 1.0), l * (0.86 if i % 2 == 0 else 0.7), 0.012),
                              (0, 0, 0.018 * i * 1.5), "engine", 0.0))
        barrel.append(box((w * 0.95, l * 0.62, 0.018 * fins * 1.5), (0, 0, 0.018 * fins * 0.75), "dark_metal", 0.01))
        barrel.append(box((w * 1.25, l * 0.8, 0.07), (0, 0, 0.018 * fins * 1.5 + 0.035), "engine", 0.018))
        cylinder = merge(barrel)
        if twin:
            pieces.append(cylinder.copy().rotate("x", -30).move(0, l * 0.35, h * 0.7))
            pieces.append(cylinder.rotate("x", 42).move(0, -l * 0.35, h * 0.7))
        else:
            pieces.append(cylinder.rotate("x", -tilt).move(0, l * 0.22, h * 0.75))
        self.add(merge(pieces).move(*c))
        self.marks["engine"] = tuple(c + (0, 0, h))

    def exhaust(self, points, radius=0.022, can=((0.13, -0.45, 0.33), (0.16, -0.78, 0.45)), can_r=0.05, look="chrome",
                can_look="satin"):
        self.add(tube(smooth_path(points, 20), radius, 8, look))
        a, b = (np.asarray(p, dtype=float) for p in can)
        axis = (b - a) / np.linalg.norm(b - a)
        size = float(np.linalg.norm(b - a))
        from .geo import frame_from

        body = lathe([(radius, 0.0), (can_r, 0.05), (can_r, size - 0.03), (can_r * 0.8, size), (can_r * 0.55, size),
                      (can_r * 0.5, size - 0.05), (0, size - 0.05)], 16, can_look, 45, cap=False)
        self.add(body.basis(frame_from(axis), a))
        self.marks["exhaust"] = [tuple(b)]

    def shock(self, a, b, radius=0.03, look="caliper"):
        a, b = np.asarray(a, dtype=float), np.asarray(b, dtype=float)
        self.add(rod(a, b, radius * 0.4, seg=8, pal="satin"))
        n = 7
        for i in range(n):
            t0, t1 = (i + 0.2) / n, (i + 0.7) / n
            self.add(rod(a + (b - a) * t0, a + (b - a) * t1, radius, seg=9, pal=look))

    def pegs(self, y, z, width=0.17, rear=None):
        for spot in [(y, z, width)] + ([rear] if rear else []):
            for side in (-1, 1):
                self.add(rod((side * (spot[2] - 0.05), spot[0], spot[1]), (side * (spot[2] + 0.05), spot[0], spot[1]), 0.012,
                             seg=7, pal="rubber"))
        self.marks["peg"] = [(-width, y, z), (width, y, z)]

    def stand(self, y=-0.05, z=0.30):
        self.add(rod((-0.08, y, z), (-0.13, y - 0.20, z + 0.02), 0.011, seg=6, pal="dark_metal"))

    def tail(self, y, z, plate=True, lamp=(0.10, 0.035), drop=0.16, look="lamp_tail"):
        """Rear lamp, indicators and plate holder."""
        self.add(box((lamp[0], 0.02, lamp[1]), (0, y, z), look, 0.008))
        self.add(box((lamp[0] * 0.55, 0.006, lamp[1] * 0.6), (0, y - 0.011, z), "lamp_brake", 0.002))
        for side in (-1, 1):
            self.add(rod((side * 0.04, y + 0.03, z - 0.05), (side * 0.12, y + 0.02, z - 0.05), 0.006, seg=5, pal="plastic"))
            self.add(ball((side * 0.14, y + 0.02, z - 0.05), 0.024, "lamp_turn", 9, 6, (1.2, 0.8, 0.8)))
        if plate:
            from .geo import Geo

            w, h = 0.19, 0.13
            v = np.array([(-w / 2, -h / 2, 0), (w / 2, -h / 2, 0), (w / 2, h / 2, 0), (-w / 2, h / 2, 0)], dtype=float)
            uv = v[:, :2] * (0.40 / w)
            face = Geo(v, np.tile([0.0, 0.0, 1.0], (4, 1)), uv, "plate", np.array([[0, 1, 2], [0, 2, 3]]))
            g = merge([box((w + 0.014, h + 0.014, 0.006), (0, 0, -0.004), "plastic"), face])
            g.rotate("x", 90).rotate("x", -14).move(0, y - 0.01, z - drop)
            self.add(g)
            self.add(box((0.04, 0.012, drop), (0, y + 0.012, z - drop * 0.5), "plastic"))
            self.marks["plate_r"] = (0, y, z - drop)
        self.marks["tail"] = [(0, y - 0.03, z)]

    def indicators(self, at, part="fork"):
        x, y, z = at
        for side in (-1, 1):
            self.add(rod((side * 0.05, y, z), (side * x, y, z), 0.006, seg=5, pal="plastic"), part)
            self.add(ball((side * (x + 0.02), y, z), 0.024, "lamp_turn", 9, 6, (1.2, 0.8, 0.8)), part)

    # --- the end ---------------------------------------------------------------------

    def done(self, seat, seat2=None, eye=None, wheel_w=(0.12, 0.16), look=None):
        model = Model(self.name)
        model.parts = {part: merge(p) for part, p in self.pieces.items() if p}
        for part, g in model.parts.items():
            model.parts[part] = panels.compact(g)
        model.pivots["fork"] = tuple(self.head)
        c, s = np.cos(self.rake), np.sin(self.rake)
        model.tilts["fork"] = np.array([[1, 0, 0], [0, c, -s], [0, s, c]], dtype=float)
        model.marks = dict(self.marks)
        model.marks["wheels"] = [(0, self.y_front, self.r_front), (0, self.y_rear, self.r_rear)]
        model.marks["seat"] = [seat] + ([seat2] if seat2 else [])
        model.marks["eye"] = eye or (0, seat[1] + 0.12, seat[2] + 0.72)
        model.look = look or {}
        everything = merge(list(model.parts.values()))
        far = []
        for ratio, seg in ((0.16, 14), (0.045, 8)):
            g = simplified(everything, ratio)
            wheels = []
            for (_, y, r), w in zip(model.marks["wheels"], wheel_w):
                tyre = lathe([(0.7, -0.4), (0.97, -0.3), (1.0, 0.0), (0.97, 0.3), (0.7, 0.4)], seg, "tyre", 60, cap=False)
                rim = lathe([(0.7, 0.2), (0.2, 0.25), (0, 0.25)], seg, "rim", 60, cap=False)
                other = rim.copy().rotate("y", 180)
                wheels.append(merge([tyre, rim, other]).scale(r, r, w).rotate("y", 90).move(0, y, r))
            far.append(merge([g] + wheels))
        model.far = far
        return model


__all__ = ["Bike", "ball", "box", "capsule", "ellipsoid", "lathe", "merge", "parts", "prism", "rect", "rod", "round_box",
           "rounded", "smin", "smooth_path", "sweep", "tube"]
