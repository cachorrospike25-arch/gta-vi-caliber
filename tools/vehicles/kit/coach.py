"""Coachwork: turns a short layout into doors, glass, nose, stern and cockpit
of an ordinary car. Designs call these blocks and add their own details."""

import numpy as np

from . import cabin, parts
from .assemble import finish
from .car import Car
from .geo import box, merge
from .skin import normals

PLATE = (0.40, 0.13)


class Coach(Car):
    def __init__(self, name, maker, params, step=0.018, belt_z=0.5):
        super().__init__(params, step, belt_z)
        self.name, self.maker = name, maker
        self.rail = params.get("rail", [(0, 0.10), (0.6, 0.10), (0.78, 0.16), (1, 0.3)])
        self.far_extra = []

    # --- sides ---------------------------------------------------------------------

    def sides(self, stations, sill=0.30, quarter=None, pillar=0.05, handles=None, mirror=None, trim="gloss_black",
              handle_look="paint", handle_style="bar", band=None, gap=0.014, glass_end=None, slants=None,
              belt_look=None, mirror_look="paint", mirror_size=(0.1, 0.06, 0.062), frame=0.036, line=0.011,
              arch_margin=0.055, cards=True):
        """stations: shut lines from the front hinge back, two per door row."""
        self.arches()
        self.wells()
        ys = [self.y(s) for s in stations]
        names = ["door_f", "door_r"][: len(ys) - 1]
        for name, a, b in zip(names, ys, ys[1:]):
            self.door(name, a, b, sill, self.rail, frame, arch_margin)
        if not self.b.open_top:
            band = self.glass_band(self.rail, gap) if band is None else band
            slants = slants or [0.0] * len(ys)
            panes = []
            for i, name in enumerate(names):
                front = None if i == 0 else ys[i] - pillar * 0.5
                last = i == len(names) - 1
                rear = ys[i + 1] + pillar * 0.5
                if last and quarter is None and glass_end is None:
                    rear = None
                elif last and quarter is not None:
                    rear = self.y(quarter) + pillar * 0.4
                panes.append((name, front, rear, slants[i], slants[i + 1]))
            if quarter is not None:
                panes.append(("body", self.y(quarter) - pillar * 0.4, None if glass_end is None
                              else self.y(glass_end), slants[-1], 0.0))
            self.side_glass(band, panes, trim, line)
            self.band = band
        for i, name in enumerate(names):
            y = ys[i + 1] + 0.16
            s = float(self.b.s(y))
            z = float(self.b.belt(s)) - 0.075
            if handles is not None:
                y, z = handles[i]
            self.later.append(lambda n=name, yy=y, zz=z: parts.handle(self, n, yy, zz, handle_style, handle_look))
        if mirror is not None:
            y, z = mirror
            self.later.append(lambda: parts.mirror(self, y, z, look=mirror_look, size=mirror_size,
                                                   chrome=mirror_look == "chrome"))
        if belt_look:
            line_y = np.linspace(ys[0] - 0.06, float(self.band[:, 0].min()) + 0.05, 14)
            pts = [(y, float(self.b.belt(self.b.s(y))) + 0.006) for y in line_y]
            self.later.append(lambda: self.belt_strip(pts, ys, belt_look))
        if cards:
            self.later.append(lambda: [cabin.door_card(self, n) for n in names])
        self.door_ys = ys

    def belt_strip(self, pts, ys, look):
        """Bright strip under the glass, split at the shut lines."""
        pts = np.array(pts)
        names = ["door_f", "door_r"]
        for i in range(len(ys)):
            hi = ys[i] - 0.004
            lo = ys[i + 1] + 0.004 if i + 1 < len(ys) else pts[-1, 0]
            y = np.linspace(hi if i else min(hi, pts[0, 0]), lo, 6)
            z = np.interp(y, pts[::-1, 0], pts[::-1, 1])
            if abs(hi - lo) < 0.05:
                continue
            part = names[i] if i + 1 < len(ys) else "body"
            self.strip("side", np.stack([y, z], axis=1), 0.016, 0.008, look, part, 0.002)

    def cladding(self, z=0.30, look="plastic", arch=0.05, sill=True):
        """Dark lower band and wheel arch trims of SUVs."""
        if sill:
            y0, y1 = self.b.axles[0], self.b.axles[1]
            self.cut("side", [(y0, -0.1), (y0, z), (y1, z), (y1, -0.1)], None, look)
        self.arches(look, arch)
        self.arches()

    def side_lip(self, z=None, look="plastic", height=0.05, lift=0.004):
        """Sill board between the wheels."""
        b = self.b
        z = float(b.sill(0.5)) + 0.03 if z is None else z
        a, c = b.axles[0] - b.arch_r - 0.04, b.axles[1] + b.arch_r + 0.04
        self.later.append(lambda: self.strip("side", [(a, z), (c, z)], height, 0.02, look, "body", lift))

    # --- ends -------------------------------------------------------------------------

    def screens(self, front, rear=None, rear_part="body", margin=0.055, wipers=True, rear_look="window",
                rear_margin=None, rear_limit=None):
        self.windscreen = self.screen(front[0], front[1], margin)
        if rear is not None:
            self.screen(rear[0], rear[1], rear_margin or margin, front=False, part=rear_part, look=rear_look,
                        limit=rear_limit)
        if wipers:
            w = self.windscreen[0] - 0.012
            self.later.append(lambda: parts.wipers(self, [(-0.12, w, 0.48), (0.42, w, 0.46)], 0.5))

    def bonnet(self, rows, radius=0.03, look="paint"):
        """rows: (half width, station)."""
        self.panel_on_top("bonnet", [(x, self.w(s)) for x, s in rows], radius, look)
        y = self.y(rows[-1][1])
        z = float(self.b.top(self.b.s(y)))
        self.hinges["bonnet"] = (0.0, y - 0.02, z - 0.03)

    def boot(self, rows, low=0.62, radius=0.03, look="paint", low_x=None, hinge=None):
        """rows: (half width, station); low: height where the lid ends."""
        pts = [(x, self.w(s)) for x, s in rows] + [(low_x or rows[-1][0], self.ch.w_at_z(low, False))]
        self.panel_on_top("boot", pts, radius, look)
        w = pts[0][1]
        y, z = (float(np.interp(w, self.ch.line_arc, self.ch.line[:, i])) for i in (0, 1))
        self.hinges["boot"] = (0.0, y + 0.01, z - 0.03) if hinge is None else hinge

    def height_at(self, s):
        """Highest surface on the centre line at a station."""
        w = self.w(s)
        return float(np.interp(w, self.ch.line_arc, self.ch.line[:, 1]))

    def bumpers(self, front, rear, lip=0.26, lip_look="plastic", rear_lip=0.33, reach=0.1, lip_strip=True,
                looks=(None, None)):
        """front/rear: [(u, z)] of the upper edge; the last point is moved to
        the wheel arch."""
        b = self.b
        ua = self.u(b.axles[0] + b.arch_r * 0.9)
        ur = self.ch.u_max - self.u(b.axles[1] - b.arch_r * 0.9)
        self.u_front, self.u_rear = ua, ur
        self.bumper("bumper_f", True, list(front[:-1]) + [(ua + reach, front[-1][1])], look=looks[0])
        self.bumper("bumper_r", False, list(rear[:-1]) + [(ur + reach, rear[-1][1])], look=looks[1])
        if lip:
            self.cut("belt", [(-0.3, -0.1), (-0.3, lip), (ua * 0.72, lip), (ua + 0.1, lip + 0.05), (ua + 0.1, -0.1)],
                     None, lip_look)
        if rear_lip:
            end = self.ch.u_max
            self.cut("belt", [(end + 0.3, -0.1), (end - ur - 0.1, -0.1), (end - ur - 0.1, rear_lip + 0.03),
                              (end - ur * 0.72, rear_lip), (end + 0.3, rear_lip)], None, lip_look)
        self.hinges["bumper_f"] = (0.0, b.length * 0.5 - 0.45, 0.45)
        self.hinges["bumper_r"] = (0.0, -b.length * 0.5 + 0.45, 0.45)
        if lip and lip_strip:
            z = float(b.floor(0.02)) + 0.028
            self.later.append(lambda: self.strip("belt", [(0.0, z), (ua * 0.8, z)], 0.05, 0.016, lip_look, "bumper_f",
                                                 0.012))

    def fog(self, u, z, size=0.042, style="round", bezel="gloss_black"):
        if style == "round":
            self.later.append(lambda: parts.round_lamp(self, "belt", (u, z), size, "lamp_day", "bumper_f", bezel,
                                                       -0.012, (0.12, 1, 0), 0.2))
        else:
            self.later.append(lambda: self.strip("belt", [(u - size, z), (u + size, z)], 0.02, 0.014, "lamp_day",
                                                 "bumper_f", -0.01))

    def reflectors(self, u, z, length=0.09, look="lamp_tail"):
        self.later.append(lambda: self.strip("belt", self.rear([(u, z), (u + length, z)]), 0.026, 0.008, look,
                                             "bumper_r", 0.0))

    def plate(self, front_z, rear_z, rear_part="bumper_r", front_part="bumper_f", lift=0.012, rear_lift=0.008,
              recess=True):
        """Number plates; text is drawn by the trim shader."""
        def build():
            b = self.b
            for z, part, sign, gap in ((front_z, front_part, 1, lift), (rear_z, rear_part, -1, rear_lift)):
                if z is None:
                    continue
                w, h = PLATE
                top = self._face(z + h * 0.5, sign)
                low = self._face(z - h * 0.5, sign)
                slope = np.degrees(np.arctan2((top - low) * sign, h))
                y = (top + low) * 0.5 + sign * gap
                if sign > 0:
                    y = max(top, low) + gap
                    slope *= 0.4
                g = plate_mesh(w, h)
                g.rotate("x", 90 + 0.0)
                # Now upright in xz, facing -y.
                if sign > 0:
                    g.rotate("z", 180)
                g.rotate("x", slope if sign < 0 else -slope)
                g.move(0, y, z)
                self.add(g, part, False)
                self.marks["plate_f" if sign > 0 else "plate_r"] = (0.0, y, z)
                if recess and sign < 0:
                    for x in (-0.12, 0.12):
                        self.add(box((0.05, 0.02, 0.012), (x, y + 0.004, z + h * 0.5 + 0.022), "lamp_reverse"), part,
                                 False)

        self.later.append(build)

    def _face(self, z, sign):
        """y of the nose or tail on the centre line at a height."""
        p = self.ch.point("belt", [(0.0 if sign > 0 else self.ch.u_max, z)])[0]
        return float(p[1])

    def crest(self, chart, q, size=0.045, part="body", look="chrome", lift=0.003):
        self.later.append(lambda: parts.badge(self, chart, q, self.maker, size, part, look, lift))

    def word(self, chart, q, text, size, part="body", look="chrome", both=False, lift=0.001):
        self.later.append(lambda: parts.write(self, chart, q, text, size, part, look, lift, both))

    def pipes(self, x, z, radius=0.032, style="round", count=1, mirror=True, look="chrome", out=0.0, part="bumper_r"):
        def build():
            y = self._face(z + 0.02, -1)
            corner = float(self.b.p["tail_sweep"][0]) * (abs(x) / self.b.half) ** float(self.b.p["tail_sweep"][1])
            parts.exhaust(self, x, z, radius, style, part, y + corner - 0.018 - out, look, 0.2, mirror, count)

        self.later.append(build)

    def cargo_bed(self, s0, s1, half, z_floor, part="body", look="plastic", gate=0.70, wall=0.05):
        """Open load bed: hole in the top, liner, wheel boxes and a tailgate."""
        b = self.b
        w0, w1 = self.w(s0), self.w(s1)
        self.panel_on_top(part, [(half, w0), (half, w1)], 0.03, "bed")
        y0, y1 = self.y(s0) - 0.004, self.y(s1) + 0.03
        end = self.ch.u_max
        corner = b.half - 0.17
        u = end - self.ch.u_at(x=corner, front=False)
        self.cut("belt", [(end + 0.3, gate), (end - u, gate), (end - u, 3.0), (end + 0.3, 3.0)], "boot", None)
        self.hinges["boot"] = (0.0, -b.length * 0.5 + 0.06, gate + 0.02)

        def build():
            top = self.height_at((s0 + s1) * 0.5) - 0.012
            deep = top - z_floor
            add = lambda g: self.add(g, part, False)
            middle, long = (y0 + y1) * 0.5, y0 - y1
            add(box((half * 2 + 0.02, long + 0.02, 0.03), (0, middle, z_floor - 0.015), look))
            for i in range(9):
                add(box((0.07, long - 0.04, 0.012), ((i - 4) * half * 0.22, middle, z_floor + 0.005), look, 0.003))
            for side in (-1, 1):
                add(box((0.03, long, deep), (side * (half + 0.012), middle, z_floor + deep * 0.5), look))
                add(box((0.2, 1.0, 0.2), (side * (half - 0.09), b.axles[1], z_floor + 0.09), look, 0.03))
            add(box((half * 2, 0.03, deep), (0, y0 + 0.012, z_floor + deep * 0.5), look))
            self.add(box((half * 2 + 0.04, 0.035, deep - 0.02), (0, y1 - 0.012, z_floor + deep * 0.5), look), "boot", False)

        self.later.append(build)

    def spare_wheel(self, z, radius, width=0.2, part="boot", x=0.0, cover=None):
        from .wheels import TYRES, six, tyre

        def build():
            y = self._face(z, -1) - width * 0.5 - 0.05
            ratio, grooves, blocky, shape = TYRES["tyre_offroad"]
            g = [tyre(ratio, grooves, 0.0 if cover else blocky, 28, shape).scale(radius, radius, width)]
            if cover:
                from .geo import lathe

                g.append(lathe([(radius * 1.01, -width * 0.3), (radius * 1.01, width * 0.44), (radius * 0.9, width * 0.56),
                                (0, width * 0.58)], 30, cover, 40, cap=False))
            else:
                g.append(six().scale(radius * ratio, radius * ratio, width))
            wheel = merge(g).rotate("x", 90)
            self.add(wheel.move(x, y, z), part, False)
            self.add(box((0.16, 0.1, 0.16), (x, y + width * 0.5 + 0.02, z), "plastic", 0.01), part, False)

        self.later.append(build)

    def side_step(self, z, length=None, look="dark_metal", radius=0.035, out=0.04):
        """Tube step under the doors."""
        from .geo import rod, tube

        def build():
            b = self.b
            a, c = b.axles[0] - b.arch_r - 0.08, b.axles[1] + b.arch_r + 0.08
            x = float(b.side(np.array(0.0), np.array(z + 0.12))) + out
            pts = [(x - 0.12, a, z + 0.02), (x, a - 0.1, z), (x, c + 0.1, z), (x - 0.12, c, z + 0.02)]
            self.add(tube(pts, radius, 8, look))
            for y in (a - 0.3, c + 0.3):
                self.add(rod((x, y, z), (x - 0.22, y, z + 0.04), 0.02, seg=6, pal=look))

        self.later.append(build)

    # --- inside ------------------------------------------------------------------------

    def cockpit(self, hip, rear=None, half=None, style="modern", lever="auto", wheel="modern", x=0.37, dash_top=None,
                seat_width=0.5, sport=False, trim="accent", lining="lining", wheel_radius=0.185, reach=0.72,
                floor_z=None, front_seats=2, wheel_tilt=24.0, back=0.62, rear_seats=3, console=True, third=None,
                seat_tilt=20.0, rear_wall=None, hood=True, mirror=True):
        """hip: (y, z) of the front seats, rear: (y, z) of the rear bench."""
        b = self.b
        y, z = hip
        half = half or float(b.side(np.array(y), np.array(z + 0.1))) - 0.09
        floor_z = z - 0.27 if floor_z is None else floor_z
        self.inner = lining
        add = lambda g: self.add(g, "interior", False)
        seats = [(-x, y, z), (x, y, z)]
        for sx in (-x, x) if front_seats == 2 else (-x,):
            add(cabin.seat(seat_width, back, "seat", seat_tilt, sport).move(sx, y, z))
        if front_seats == 1:
            seats = [seats[0]]
        rows = [r for r in (rear, third) if r]
        for ry, rz in rows:
            wide = min(half, float(b.side(np.array(ry), np.array(rz + 0.1))) - 0.1) * 2 - 0.06
            add(cabin.bench(wide, back - 0.04).move(0, ry, rz))
            spread = wide * 0.5 - 0.27
            seats += [(-spread, ry, rz), (spread, ry, rz)]
            if rear_seats == 3:
                seats.append((0.0, ry, rz))
        y_face = y + reach
        y_wind = self.y(self._screen_station()) - 0.05
        top = dash_top or float(b.top(b.s(y_wind))) - 0.02
        dash_half = min(half + 0.05, float(b.side(np.array(y_face), np.array(top - 0.1))) - 0.05)
        body, marks = cabin.dashboard(dash_half, y_face, max(y_wind, y_face + 0.16), top, floor_z + 0.32, -x, style,
                                      trim, hood=hood)
        add(body)
        at, w, h = marks["gauge"]
        add(gauge_mesh(w, h).rotate("x", 90).rotate("x", 12).move(*at).move(0, -0.006, 0))
        self.marks["gauge"] = at
        # Steering wheel: origin at the hub, own tilt.
        a = np.radians(wheel_tilt)
        hub = (-x, y_face - 0.21, min(z + 0.37, top + 0.03))
        self.add(cabin.steering_wheel(wheel_radius, wheel, self.maker).rotate("x", -wheel_tilt).move(*hub), "steering",
                 False)
        self.hinges["steering"] = hub
        self.steer_tilt = a
        column = [(hub[0], hub[1] + 0.02, hub[2] - 0.01), (hub[0], y_face + 0.05, hub[2] - 0.11)]
        from .geo import rod

        add(rod(column[0], column[1], 0.035, 0.045, 10, "dash"))
        for side in (-1, 1):
            add(rod((hub[0] + side * 0.04, hub[1] + 0.05, hub[2]), (hub[0] + side * 0.17, hub[1] + 0.045, hub[2] + 0.02),
                    0.007, seg=5, pal="dash"))
        add(cabin.pedals(-x, y_face + 0.12, floor_z, lever == "manual"))
        if console:
            add(cabin.console(y_face - 0.02, y - 0.22, floor_z, z + 0.06, 0.2, lever))
        back_y = (rows[-1][0] - 0.45) if rows else y - 0.5
        add(cabin.floor(half, y_face + 0.32, back_y, floor_z))
        if rear_wall is not None:
            ry, rz0, rz1 = rear_wall
            add(box((half * 2, 0.03, rz1 - rz0), (0, ry, (rz0 + rz1) * 0.5), "lining_dark"))
        if mirror and not b.open_top:
            s = self._screen_station(True)
            roof = float(b.roof(s))
            add(cabin.rear_mirror(self.y(s) - 0.12, roof - 0.13))
        for i, seat in enumerate(seats):
            self.marks.setdefault("seat", []).append(seat)
        eye = (-x, y - 0.02, z + 0.66)
        self.marks["eye"] = eye
        self.interior = True

    def _screen_station(self, top=False):
        w = self.windscreen[1 if top else 0]
        y = float(np.interp(w, self.ch.line_arc, self.ch.line[:, 0]))
        return float(self.b.s(y))

    def shelf(self, s0, s1, z, half=None, look="lining_dark"):
        """Parcel shelf or load floor."""
        half = half or self.b.half * 0.72
        y0, y1 = self.y(s0), self.y(s1)
        self.add(box((half * 2, y0 - y1, 0.02), (0, (y0 + y1) * 0.5, z), look), "interior", False)

    # --- the end -------------------------------------------------------------------------

    def done(self, wheel_x=None, detail=1.0, lining=True):
        b = self.b
        self.spot("head", "head", 1)
        self.spot("tail", "tail", -1)
        model = finish(self, self.name, getattr(self, "inner", None) if lining else None, wheel_x, self.far_extra,
                       detail)
        if "steering" in model.parts:
            c, s = np.cos(self.steer_tilt), np.sin(self.steer_tilt)
            model.tilts["steering"] = np.array([[1, 0, 0], [0, c, s], [0, -s, c]], dtype=float)
        bonnet = (0.0, b.axles[0], float(b.top(b.s(b.axles[0]))) - 0.08)
        model.marks.setdefault("engine", bonnet)
        model.marks.setdefault("hood_eye", (0.0, self.y(self._screen_station()) + 0.12,
                                            float(b.top(self._screen_station())) + 0.2))
        return model

    def spot(self, mark, look, sign):
        """Centre of a lamp region, for light cones and glows."""
        def build():
            raw = self.patch(look)
            if raw is None:
                return
            p = raw[0].mean(axis=0)
            self.marks[mark] = [(-p[0], p[1] + 0.03 * sign, p[2]), (p[0], p[1] + 0.03 * sign, p[2])]

        self.later.append(build)


def plate_mesh(w, h):
    """Plate in xy facing +z; UV in metres from its centre."""
    from .geo import Geo

    v = np.array([(-w / 2, -h / 2, 0), (w / 2, -h / 2, 0), (w / 2, h / 2, 0), (-w / 2, h / 2, 0)], dtype=float)
    face = Geo(v, np.tile([0.0, 0.0, 1.0], (4, 1)), v[:, :2].copy(), "plate", np.array([[0, 1, 2], [0, 2, 3]]))
    frame = box((w + 0.022, h + 0.022, 0.012), (0, 0, -0.0075), "plastic", 0.003)
    return merge([frame, face])


def gauge_mesh(w, h):
    from .geo import Geo

    v = np.array([(-w / 2, -h / 2, 0), (w / 2, -h / 2, 0), (w / 2, h / 2, 0), (-w / 2, h / 2, 0)], dtype=float)
    uv = v[:, :2] / w  # The shader draws in units of the panel width.
    return Geo(v, np.tile([0.0, 0.0, 1.0], (4, 1)), uv, "gauge", np.array([[0, 1, 2], [0, 2, 3]]))


__all__ = ["Coach", "gauge_mesh", "normals", "parts", "plate_mesh"]
