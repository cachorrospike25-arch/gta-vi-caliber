"""Marujo, the people's maker of Ilhavera: friendly faces, thin grille
smiling under a sail-and-wave badge, round fog lamps."""

from kit import parts
from kit.coach import Coach


def travessia():
    """Four-door sedan."""
    c = Coach("marujo_travessia", "marujo", dict(length=4.72, width=1.84, height=1.45, wheelbase=2.78, overhang=0.90,
                                                 wheel_r=0.345))
    c.sides([0.315, 0.545, 0.76], 0.30, quarter=0.735, mirror=(0.70, 0.985))
    parts.headlamp(c, [(0.46, 0.625), (0.44, 0.685), (0.95, 0.765), (1.15, 0.75), (1.05, 0.66)],
                   [(0.62, 0.672, 0.034), (0.76, 0.69, 0.034)],
                   day=[[(0.49, 0.640), (0.72, 0.650), (0.98, 0.675), (1.05, 0.725)]],
                   turn=[[(0.88, 0.715), (0.99, 0.735)]])
    parts.taillamp(c, [(0.40, 0.70), (0.40, 0.86), (0.95, 0.86), (1.2, 0.80), (1.0, 0.70)],
                   [("lamp_tail", [(0.44, 0.83), (1.05, 0.825)], 0.022), ("lamp_brake", [(0.44, 0.785), (0.98, 0.785)], 0.03),
                    ("lamp_turn", [(0.72, 0.74), (0.97, 0.74)], 0.024), ("lamp_reverse", [(0.44, 0.74), (0.66, 0.74)], 0.024)])
    c.bonnet([(0.47, 0.024), (0.60, 0.12), (0.70, 0.27)], 0.06)
    c.boot([(0.60, 0.885), (0.66, 0.95)], 0.62, low_x=0.62)
    c.screens((0.292, 0.447), (0.735, 0.872))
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


def pipa():
    """Five-door popular hatchback, the most common car on the island."""
    c = Coach("marujo_pipa", "marujo", dict(
        length=3.88, width=1.72, height=1.47, wheelbase=2.50, overhang=0.77, wheel_r=0.318,
        top=[(0, 0.70), (0.045, 0.80), (0.14, 0.905), (0.27, 0.975), (0.6, 1.02), (0.85, 1.07), (1, 1.08)],
        crown=[(0, 0.09), (0.3, 0.05), (0.7, 0.04), (1, 0.05)],
        roof=[(0.23, 0.93), (0.40, 1.375), (0.50, 1.46), (0.63, 1.455), (0.82, 1.355), (1.0, 1.20)],
        roof_blur=0.025, cabin=[(0.2, 0.92), (0.5, 0.94), (0.8, 0.92), (1.0, 0.86)], lean=0.27, bow=0.12,
        cabin_rear=[(0.9, 0.02), (1.05, 0.08), (1.2, 0.24), (1.33, 0.46), (1.42, 0.66)], cabin_rear_sweep=(0.16, 2.8),
        plan=[(0, 0.86), (0.07, 0.945), (0.18, 0.995), (0.5, 1.0), (0.84, 0.99), (0.95, 0.94), (1, 0.88)],
        nose=[(0.1, 0.10), (0.2, 0.03), (0.34, 0.0), (0.54, 0.0), (0.68, 0.035), (0.78, 0.10), (0.95, 0.4)],
        tail=[(0.1, 0.18), (0.24, 0.07), (0.4, 0.0), (0.58, 0.0), (0.68, 0.03), (0.95, 0.045), (1.1, 0.07)],
        nose_sweep=(0.30, 2.8), tail_sweep=(0.20, 3.0), flare=(0.025, 0.03),
        creases=[([(0, 0.74), (1, 0.84)], 0.014, 0.05, 0.14, 0.2, 0.97)],
        rail=[(0, 0.10), (0.6, 0.10), (0.85, 0.125), (1, 0.17)]))
    c.sides([0.272, 0.525, 0.735], 0.29, quarter=0.735, mirror=(0.60, 1.005), slants=[0, 0, 0.12],
            handles=[(-0.02 + 0.09, 0.90), (-0.84 + 0.09, 0.94)])
    parts.headlamp(c, [(0.47, 0.635), (0.43, 0.70), (0.72, 0.80), (1.0, 0.845), (1.07, 0.80), (0.92, 0.68)],
                   [(0.62, 0.705, 0.047)], day=[[(0.48, 0.655), (0.72, 0.672), (0.90, 0.70), (1.0, 0.78)]],
                   turn=[[(0.76, 0.755), (0.90, 0.80)]], bowl="lamp_bowl")
    parts.taillamp(c, [(0.45, 0.70), (0.47, 0.95), (0.60, 1.04), (0.80, 1.02), (0.86, 0.90), (0.76, 0.72)],
                   [("lamp_tail", [(0.60, 0.73), (0.60, 0.97), (0.74, 0.985)], 0.024),
                    ("lamp_brake", [(0.66, 0.90), (0.78, 0.90)], 0.055), ("lamp_turn", [(0.66, 0.825), (0.77, 0.825)], 0.04),
                    ("lamp_reverse", [(0.66, 0.76), (0.74, 0.76)], 0.03)])
    c.bonnet([(0.45, 0.03), (0.58, 0.12), (0.66, 0.245)], 0.05)
    c.boot([(0.48, ("rear", 1.375)), (0.62, ("rear", 1.2)), (0.58, ("rear", 0.95))], 0.66, low_x=0.54, radius=0.05)
    c.screens((0.246, 0.415), (("rear", 1.345), ("rear", 1.06)), "boot", rear_margin=0.10)
    c.bumpers([(0, 0.665), (0.4, 0.655), (0, 0.55)], [(0, 0.635), (0.5, 0.635), (0, 0.60)], lip=0.25, rear_lip=0.36)
    parts.grille(c, "grille", [(-0.2, 0.585), (-0.2, 0.635), (0.40, 0.628), (0.36, 0.585)], bars=0, look="grille")
    parts.grille(c, "intake", [(-0.2, 0.26), (-0.2, 0.50), (0.46, 0.485), (0.55, 0.28)], bars=4, mesh="slats")
    parts.grille(c, "fogbay", [(0.68, 0.30), (0.66, 0.43), (0.86, 0.47), (0.88, 0.32)], depth=0.03)
    c.fog(0.77, 0.385, 0.045)
    c.crest("belt", (0, 0.715), 0.045, "bonnet")
    c.crest("belt", (c.ch.u_max, 0.985), 0.042, "boot")
    c.word("belt", (c.ch.u_max - 0.33, 0.70), "PIPA", 0.055, "boot")
    c.plate(0.39, 0.82, "boot")
    c.reflectors(0.62, 0.44)
    c.pipes(0.50, 0.25, 0.026, mirror=False)
    c.side_lip()
    c.cockpit((-0.02, 0.55), (-0.78, 0.57), lever="manual", trim="paint", x=0.34, seat_width=0.47, reach=0.70)
    c.shelf(0.80, 0.965, 0.98)
    c.later.append(lambda: parts.spoiler(c, 0.872, 1.06, 1.352, 0.21, 0.034, -1, tilt=3, sweep_back=0.05, part="boot"))
    return c.done()


FLEET = {"marujo_travessia": travessia, "marujo_pipa": pipa}
