"""Marujo, the people's maker of Ilhavera: friendly faces, thin grille
smiling under a sail-and-wave badge, round fog lamps."""

from kit import parts
from kit.coach import Coach


def travessia():
    """Four-door sedan."""
    c = Coach("marujo_travessia", "marujo", dict(length=4.72, width=1.84, height=1.45, wheelbase=2.78, overhang=0.90,
                                                 wheel_r=0.345))
    c.sides([0.315, 0.545, 0.76], 0.30, quarter=0.735, mirror=(0.70, 0.985))
    c.screens((0.292, 0.447), (0.735, 0.872))
    parts.headlamp(c, [(0.46, 0.625), (0.44, 0.685), (0.95, 0.765), (1.15, 0.75), (1.05, 0.66)],
                   [(0.62, 0.672, 0.034), (0.76, 0.69, 0.034)],
                   day=[[(0.49, 0.640), (0.72, 0.650), (0.98, 0.675), (1.05, 0.725)]],
                   turn=[[(0.88, 0.715), (0.99, 0.735)]])
    parts.taillamp(c, [(0.40, 0.70), (0.40, 0.86), (0.95, 0.86), (1.2, 0.80), (1.0, 0.70)],
                   [("lamp_tail", [(0.44, 0.83), (1.05, 0.825)], 0.022), ("lamp_brake", [(0.44, 0.785), (0.98, 0.785)], 0.03),
                    ("lamp_turn", [(0.72, 0.74), (0.97, 0.74)], 0.024), ("lamp_reverse", [(0.44, 0.74), (0.66, 0.74)], 0.024)])
    c.bonnet([(0.47, 0.024), (0.60, 0.12), (0.70, 0.27)], 0.06)
    c.boot([(0.60, 0.885), (0.66, 0.95)], 0.62, low_x=0.62)
    c.bumpers([(0, 0.62), (0.5, 0.61), (0, 0.56)], [(0, 0.60), (0.5, 0.60), (0, 0.58)])
    parts.grille(c, "grille", [(-0.2, 0.50), (-0.2, 0.60), (0.42, 0.595), (0.36, 0.50)], bars=2, frame="chrome")
    parts.grille(c, "intake", [(-0.2, 0.27), (-0.2, 0.36), (0.44, 0.36), (0.50, 0.27)], bars=1, look="grille")
    parts.grille(c, "fogbay", [(0.60, 0.28), (0.60, 0.38), (0.80, 0.42), (0.80, 0.30)], look="grille", depth=0.03)
    c.fog(0.70, 0.35, 0.04)
    c.crest("belt", (0, 0.668), 0.045, "bonnet")
    c.crest("belt", (c.ch.u_max, 0.90), 0.042, "boot")
    c.word("belt", (c.ch.u_max - 0.42, 0.665), "TRAVESSIA", 0.05, "boot")
    c.plate(0.445, 0.74, "boot")
    c.reflectors(0.72, 0.42)
    c.pipes(0.60, 0.27, 0.03, mirror=False)
    c.side_lip()
    c.cockpit((-0.10, 0.52), (-0.98, 0.54))
    c.shelf(0.76, 0.90, 0.93)
    return c.done()


FLEET = {"marujo_travessia": travessia}
