"""Trovoada (sport) and Cigarra (city) motorcycles."""

import numpy as np

from kit.bike import Bike, box, capsule, ellipsoid, merge, rod, round_box, smin, sweep, rect, tube
from kit import parts


def estafeta():
    """Cigarra Estafeta: light standard bike of couriers, with a cargo box."""
    b = Bike("cigarra_estafeta", "cigarra", 1.31, 0.305, 0.30, 26.0, 0.90)
    b.fork(0.085, 0.017, "chrome", "satin", "paint", (30, 165), 0.028, 0.09)
    b.bars(0.72, 0.10, 0.13, "chrome")
    b.clocks(0.13, 0.13, 40, 0.05)
    b.headlamp((0, b.head[1] + 0.16, 0.90), 0.082)
    b.indicators((0.14, b.head[1] + 0.09, 0.85))
    # Frame
    head = b.head - b.axis * 0.05
    b.add(tube([head, (0, 0.12, 0.72), (0, -0.20, 0.70), (0, -0.62, 0.74)], 0.022, 8, "gloss_black"))
    b.add(tube([head - b.axis * 0.06, (0, 0.30, 0.48), (0, 0.22, 0.24), (0, -0.16, 0.24), (0, -0.22, 0.66)], 0.019, 8, "gloss_black"))
    for side in (-1, 1):
        b.add(tube([(side * 0.02, -0.15, 0.70), (side * 0.10, -0.40, 0.72), (side * 0.10, -0.86, 0.80)], 0.013, 7, "gloss_black"))
    # Tank: teardrop with knee dents.
    tank = lambda x, y, z: np.maximum(
        smin(ellipsoid((0, 0.17, 0.79), (0.135, 0.255, 0.125))(x, y, z), round_box((0, -0.02, 0.76), (0.085, 0.12, 0.05), 0.04)(x, y, z), 0.05),
        0.69 - z)
    b.shell(tank, (-0.18, -0.2, 0.64), (0.18, 0.48, 0.96), "paint", 620)
    b.add(rod((0, 0.20, 0.90), (0, 0.20, 0.925), 0.03, 0.026, 12, "chrome"))
    seat = lambda x, y, z: smin(round_box((0, -0.30, 0.775), (0.115, 0.20, 0.035), 0.035)(x, y, z + 0.0),
                                round_box((0, -0.63, 0.815), (0.105, 0.17, 0.035), 0.035)(x, y, z), 0.05)
    b.shell(seat, (-0.16, -0.86, 0.70), (0.16, 0.0, 0.92), "seat", 420)
    side_panel = lambda x, y, z: round_box((0.075, -0.26, 0.60), (0.035, 0.13, 0.085), 0.035)(x, y, z)
    b.shell(side_panel, (-0.14, -0.45, 0.48), (0.14, -0.08, 0.74), "paint", 260)
    b.engine((0, 0.05, 0.36), (0.12, 0.17, 0.11), 6, 14)
    b.exhaust([(0.05, 0.16, 0.50), (0.09, 0.26, 0.44), (0.10, 0.22, 0.26), (0.13, 0.0, 0.24), (0.14, -0.28, 0.26)], 0.018,
              ((0.145, -0.28, 0.26), (0.155, -0.80, 0.36)), 0.042, "chrome", "chrome")
    b.swingarm((0, -0.17, 0.34), "gloss_black", 0.095, 0.035)
    for side in (-1, 1):
        b.shock((side * 0.105, -0.60, 0.36), (side * 0.105, -0.50, 0.68), 0.026, "chrome")
    b.fender(b.y_rear, 0.30, "plastic", (35, 170), 0.045, 0.11)
    b.pegs(0.0, 0.27, 0.17, (-0.40, 0.36, 0.17))
    b.stand()
    # Rack and courier box.
    for side in (-1, 1):
        b.add(tube([(side * 0.09, -0.55, 0.80), (side * 0.13, -0.70, 0.88), (side * 0.13, -1.02, 0.88)], 0.009, 6, "dark_metal"))
    crate = box((0.44, 0.40, 0.38), (0, -0.90, 1.085), "orange", 0.03)
    lid = box((0.455, 0.415, 0.05), (0, -0.90, 1.285), "plastic", 0.015)
    b.add(merge([crate, lid]))
    b.add(box((0.30, 0.004, 0.16), (0, -1.102, 1.10), "white", 0.0))
    b.add(parts.lettering("ZÁS", 0.13, "orange").rotate("x", 90).move(0, -1.105, 1.10))
    b.tail(-0.93, 0.80, drop=0.14)
    b.marks["box"] = (0, -0.90, 1.1)
    return b.done((0, -0.24, 0.81), (0, -0.60, 0.85), wheel_w=(0.085, 0.10),
                  look={"rim": "rim_moto_five", "tyre": "tyre_moto", "tyre_w": 0.1})


def relampago():
    """Trovoada Relampago: fully faired sport bike."""
    b = Bike("trovoada_relampago", "trovoada", 1.42, 0.30, 0.315, 23.5, 0.86)
    b.fork(0.105, 0.024, "satin", "gloss_black", "paint", (25, 140), 0.022, 0.12)
    b.bars(0.62, 0.02, 0.14, "dark_metal", clip=True, mirrors=False)
    b.clocks(0.13, 0.07, 50, 0.08)
    # Nose fairing: a beak with twin slit lamps.
    y0 = b.head[1]
    nose = lambda x, y, z: np.maximum(np.maximum(
        smin(ellipsoid((0, y0 + 0.02, 0.88), (0.165, 0.36, 0.155))(x, y, z),
             ellipsoid((0.10, y0 - 0.10, 0.74), (0.09, 0.30, 0.16))(x, y, z), 0.07),
        -ellipsoid((0, y0 - 0.20, 1.00), (0.135, 0.36, 0.17))(x, y, z)), (y0 - 0.22) - y)
    b.shell(nose, (-0.24, y0 - 0.32, 0.55), (0.24, y0 + 0.42, 1.08), "paint", 900)
    screen = lambda x, y, z: np.maximum(np.maximum(
        ellipsoid((0, y0 + 0.0, 0.93), (0.125, 0.29, 0.20))(x, y, z), -ellipsoid((0, y0 - 0.02, 0.92), (0.119, 0.283, 0.194))(x, y, z)),
        np.maximum(0.985 - z, (y0 - 0.10) - y))
    b.shell(screen, (-0.2, y0 - 0.2, 0.95), (0.2, y0 + 0.36, 1.16), "window", 260, step=0.008)
    for side in (-1, 1):
        b.add(sweep([(side * 0.028, y0 + 0.372, 0.865), (side * 0.075, y0 + 0.335, 0.885), (side * 0.125, y0 + 0.235, 0.912)],
                    rect(0.026, 0.02, 0.004), "lamp_low", np.array([0, 1.0, 0.25])))
        b.add(sweep([(side * 0.028, y0 + 0.366, 0.832), (side * 0.085, y0 + 0.325, 0.845), (side * 0.135, y0 + 0.22, 0.865)],
                    rect(0.008, 0.02, 0.002), "lamp_day", np.array([0, 1.0, 0.25])))
        # Mirrors on stalks from the fairing.
        root = np.array([side * 0.13, y0 + 0.12, 0.97])
        tip = root + (side * 0.16, -0.05, 0.07)
        b.add(rod(root, tip, 0.008, seg=6, pal="gloss_black"))
        b.add(box((0.12, 0.03, 0.055), tuple(tip + (side * 0.03, 0, 0.012)), "gloss_black", 0.012))
        b.add(box((0.10, 0.003, 0.042), tuple(tip + (side * 0.03, -0.0165, 0.012)), "mirror"))
        b.add(box((0.05, 0.02, 0.014), (side * 0.19, y0 + 0.04, 0.80), "lamp_turn", 0.004))
    b.marks["head"] = [(0, y0 + 0.40, 0.87)]
    # Side fairing with a scoop; belly pan.
    side = lambda x, y, z: np.maximum(
        smin(smin(ellipsoid((0.125, 0.30, 0.60), (0.10, 0.34, 0.24))(x, y, z), round_box((0.115, 0.14, 0.38), (0.05, 0.26, 0.10), 0.05)(x, y, z), 0.10),
             round_box((0.0, 0.10, 0.235), (0.12, 0.30, 0.045), 0.045)(x, y, z), 0.06),
        -smin(ellipsoid((0.0, 0.22, 0.56), (0.125, 0.42, 0.26))(x, y, z), ellipsoid((0.23, 0.10, 0.58), (0.06, 0.15, 0.07))(x, y, z), 0.02))
    b.shell(side, (-0.28, -0.24, 0.15), (0.28, 0.70, 0.88), "paint", 1500)
    tank = lambda x, y, z: np.maximum(
        smin(ellipsoid((0, 0.16, 0.80), (0.165, 0.27, 0.145))(x, y, z), round_box((0, -0.06, 0.77), (0.07, 0.12, 0.05), 0.045)(x, y, z), 0.06),
        0.70 - z)
    b.shell(tank, (-0.22, -0.24, 0.66), (0.22, 0.48, 0.99), "paint", 760)
    b.add(rod((0, 0.22, 0.93), (0, 0.215, 0.952), 0.035, 0.03, 12, "dark_metal"))
    seat = round_box((0, -0.27, 0.80), (0.13, 0.17, 0.03), 0.03)
    b.shell(lambda x, y, z: seat(x, y, z + 0.05 * np.clip((y + 0.15) / 0.3, -1, 1) * 0.6), (-0.18, -0.5, 0.70), (0.18, -0.04, 0.90), "seat", 300)
    # Tail rises and narrows.
    def tail(x, y, z):
        t = np.clip((-0.36 - y) / 0.52, 0, 1.2)
        middle = 0.80 + 0.20 * t
        half = 0.125 - 0.075 * t
        deep = 0.075 - 0.035 * t
        q = np.sqrt((x / half) ** 2 + ((z - middle) / deep) ** 2)
        return np.maximum((q - 1.0) * deep * 0.8, np.maximum(y + 0.36, -0.90 - y))
    b.shell(tail, (-0.18, -0.96, 0.66), (0.18, -0.30, 1.10), "paint", 520)
    b.add(box((0.15, 0.24, 0.03), (0, -0.62, 0.965), "seat", 0.014).rotate("x", 0))
    b.engine((0, 0.10, 0.40), (0.14, 0.2, 0.14), 4, 20)
    for s in (-1, 1):
        b.add(sweep([(s * 0.05, y0 - 0.02, 0.80), (s * 0.13, 0.16, 0.66), (s * 0.12, -0.14, 0.44)], rect(0.03, 0.075, 0.01), "satin",
                    np.array([0, 0, 1.0])))
        b.add(tube([(s * 0.10, -0.12, 0.62), (s * 0.09, -0.40, 0.76), (s * 0.05, -0.80, 0.93)], 0.013, 7, "gloss_black"))
    b.exhaust([(0.06, 0.24, 0.40), (0.08, 0.30, 0.28), (0.07, 0.10, 0.20), (0.11, -0.16, 0.24), (0.14, -0.30, 0.30)], 0.024,
              ((0.14, -0.28, 0.29), (0.175, -0.66, 0.46)), 0.058, "satin", "satin")
    b.swingarm((0, -0.16, 0.42), "satin", 0.12, 0.055)
    b.shock((0, -0.26, 0.42), (0, -0.20, 0.70), 0.032, "caliper")
    b.fender(b.y_rear, 0.315, "plastic", (60, 125), 0.025, 0.17)
    b.pegs(-0.20, 0.39, 0.17, (-0.44, 0.56, 0.16))
    b.stand(0.0, 0.26)
    b.tail(-0.90, 0.99, drop=0.24, lamp=(0.09, 0.03))
    return b.done((0, -0.24, 0.835), (0, -0.60, 0.98), wheel_w=(0.12, 0.18),
                  look={"rim": "rim_moto_five", "tyre": "tyre_moto", "tyre_w": 0.15})


FLEET = {"cigarra_estafeta": estafeta, "trovoada_relampago": relampago}
