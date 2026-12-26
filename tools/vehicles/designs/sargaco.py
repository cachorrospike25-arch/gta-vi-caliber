"""Sargaco, off-road and work vehicles: upright faces, hexagonal grille
openings, dark cladding, big arches."""

import numpy as np

from kit import parts
from kit.coach import Coach
from kit.geo import box, merge, rod, tube


def restinga():
    """Boxy two-row 4x4 with the spare wheel on the tailgate."""
    c = Coach("sargaco_restinga", "sargaco", dict(
        length=4.34, width=1.86, height=1.88, wheelbase=2.62, overhang=0.80, wheel_r=0.395, tyre_w=0.255,
        plan=[(0, 0.90), (0.05, 0.945), (0.14, 0.97), (0.5, 0.975), (0.88, 0.97), (0.97, 0.955), (1, 0.93)],
        top=[(0, 1.02), (0.035, 1.105), (0.1, 1.14), (0.27, 1.175), (0.7, 1.19), (1, 1.19)],
        crown=[(0, 0.05), (0.3, 0.035), (0.7, 0.03), (1, 0.03)],
        section=[(-0.2, 0.10), (0, 0.05), (0.08, 0.02), (0.3, 0.008), (0.6, 0.004), (0.84, 0.0), (0.93, 0.008),
                 (1.0, 0.03), (1.2, 0.10)],
        sill=[(0, 0.42), (0.12, 0.34), (0.85, 0.34), (1, 0.44)], floor=[(0, 0.42), (0.1, 0.33), (0.85, 0.33), (1, 0.46)],
        nose=[(0.35, 0.10), (0.48, 0.0), (0.68, 0.0), (0.72, 0.045), (0.95, 0.055), (1.06, 0.09), (1.2, 0.3)],
        tail=[(0.35, 0.12), (0.5, 0.0), (0.68, 0.0), (0.73, 0.06), (1.2, 0.07)],
        nose_sweep=(0.13, 4.0), tail_sweep=(0.05, 4.0), edge_corner=0.10, edge_top=[(0, 0.05), (1, 0.05)],
        edge_front=0.05, flare=(0.055, 0.055), flare_reach=1.32, arch_gap=0.075,
        roof=[(0.262, 1.12), (0.345, 1.70), (0.40, 1.835), (0.55, 1.875), (0.9, 1.865), (1.0, 1.85)],
        roof_blur=0.012, roof_crown=0.03, cabin=[(0.2, 0.97), (1.0, 0.97)], lean=0.13, bow=0.05, screen_curve=0.08,
        edge_rail=[(0, 0.06), (1, 0.06)], cabin_rear=[(1.1, 0.05), (1.5, 0.075), (1.8, 0.12), (1.95, 0.17)],
        cabin_rear_sweep=(0.04, 4.0), edge_cabin_rear=0.05,
        ridges=[(0.42, 0.52, 0.03, 0.05)], rail=[(0, 0.13), (0.5, 0.115), (1, 0.115)]))
    c.sides([0.30, 0.525, 0.715], 0.42, quarter=0.728, glass_end=0.955, mirror=(0.70, 1.20), pillar=0.075,
            mirror_size=(0.1, 0.06, 0.085), mirror_look="plastic", handle_look="plastic", gap=0.02)
    c.cladding(0.52, arch=0.065)
    parts.grille(c, "face", [(-0.2, 0.80), (-0.2, 1.015), (0.76, 1.01), (0.80, 0.94), (0.76, 0.80)], look="grille",
                 part="body", mesh="slats", bars=0, depth=0.03, frame="gloss_black", frame_width=0.02)
    for x, r in ((0.60, 0.092),):
        c.later.append(lambda x=x, r=r: parts.round_lamp(c, "belt", (x, 0.905), r, "lamp_low", "body", "gloss_black",
                                                         0.022, (0, 1, 0), 0.25))
        c.later.append(lambda x=x, r=r: day_ring(c, x, 0.905, r))
    c.marks["head"] = [(-0.60, 2.13, 0.905), (0.60, 2.13, 0.905)]
    c.word("belt", (0.0, 0.965), "SARGAÇO", 0.085, "body", "satin")
    parts.taillamp(c, [(0.60, 0.80), (0.60, 1.08), (0.90, 1.08), (0.90, 0.80)],
                   [("lamp_tail", [(0.65, 1.04), (0.82, 1.04)], 0.04), ("lamp_brake", [(0.65, 0.97), (0.82, 0.97)], 0.06),
                    ("lamp_turn", [(0.65, 0.90), (0.82, 0.90)], 0.04), ("lamp_reverse", [(0.65, 0.845), (0.82, 0.845)], 0.035)],
                   radius=0.02)
    c.bonnet([(0.70, 0.022), (0.74, 0.12), (0.76, 0.262)], 0.03)
    c.boot([(0.66, ("rear", 1.73)), (0.72, ("rear", 1.3))], 0.76, low_x=0.70, radius=0.04,
           hinge=(0.74, -2.10, 1.2))
    c.screens((0.268, 0.385), (("rear", 1.68), ("rear", 1.26)), "boot", rear_margin=0.17, rear_limit=0.60)
    c.bumpers([(0, 0.725), (0.6, 0.725), (0, 0.70)], [(0, 0.725), (0.6, 0.725), (0, 0.70)], lip=None, rear_lip=None,
              looks=("plastic", "plastic"))
    parts.grille(c, "winch", [(-0.2, 0.50), (-0.2, 0.60), (0.40, 0.60), (0.34, 0.50)], look="grille", depth=0.05)
    c.later.append(lambda: parts.round_lamp(c, "belt", (0.68, 0.61), 0.05, "lamp_day", "bumper_f", "gloss_black", 0.012,
                                            (0, 1, 0), 0.2))
    c.plate(0.655, 0.62, "bumper_r")
    c.reflectors(0.62, 0.60, 0.12)
    c.crest("belt", (c.ch.u_max - 0.55, 1.03), 0.045, "boot", "satin")
    c.word("belt", (c.ch.u_max - 0.535, 0.80), "RESTINGA", 0.043, "boot", "satin")
    c.spare_wheel(1.06, 0.385, 0.24, x=-0.06)
    c.side_step(0.36)
    c.later.append(lambda: rack(c, 0.42, 0.97, 0.60, 1.90))
    c.later.append(lambda: snorkel(c))
    c.pipes(0.62, 0.42, 0.035, mirror=False, look="dark_metal")
    c.cockpit((-0.06, 0.86), (-0.92, 0.88), floor_z=0.54, reach=0.70, wheel="modern", trim="dark_metal", x=0.38)
    c.marks["exhaust"] = [(0.62, -2.14, 0.42)]
    return c.done()


def day_ring(c, u, z, r):
    """Daytime light ring around a round lamp."""
    from kit.geo import frame_from, torus

    p, _ = c.frame("belt", (u, z), 0.034)
    c.add(torus(r * 1.13, 0.008, 28, 6, "lamp_day").basis(frame_from(np.array([0, 1.0, 0])), p))


def rack(c, s0, s1, half, z, look="dark_metal"):
    """Tubular roof rack with cross bars."""
    y0, y1 = c.y(s0), c.y(s1)
    pieces = [tube([(half, y0, z), (half, y1, z), (-half, y1, z), (-half, y0, z)], 0.018, 6, look, True)]
    n = max(int((y0 - y1) / 0.3), 3)
    for i in range(n + 1):
        y = y0 + (y1 - y0) * i / n
        pieces.append(rod((-half, y, z), (half, y, z), 0.011, seg=5, pal=look))
    for side in (-1, 1):
        for y in (y0 - 0.12, (y0 + y1) * 0.5, y1 + 0.12):
            pieces.append(rod((side * half, y, z), (side * (half + 0.03), y, z - 0.10), 0.014, seg=5, pal=look))
    g = merge(pieces)
    c.add(g, "body", False)
    c.far_extra.append(box((half * 2, y0 - y1, 0.03), (0, (y0 + y1) * 0.5, z), look))


def snorkel(c):
    b = c.b
    y = c.y(0.285)
    x = float(b.side(np.array(y), np.array(1.1))) + 0.012
    top = float(b.cabin_half(np.array(c.y(0.36)), np.array(1.8))) + 0.05
    pts = [(x, y + 0.16, 1.06), (x + 0.012, y, 1.09), (x, y - 0.05, 1.24), (top, c.y(0.352), 1.80), (top, c.y(0.352), 1.90)]
    c.add(tube(pts, 0.032, 8, "plastic"), "body", False)
    c.add(box((0.085, 0.10, 0.12), (top, c.y(0.352), 1.93), "plastic", 0.02), "body", False)


def carcara():
    """Double-cab pickup."""
    c = Coach("sargaco_carcara", "sargaco", dict(
        length=5.32, width=1.95, height=1.84, wheelbase=3.20, overhang=0.92, wheel_r=0.395, tyre_w=0.265,
        plan=[(0, 0.90), (0.06, 0.95), (0.16, 0.975), (0.5, 0.975), (0.9, 0.97), (0.98, 0.955), (1, 0.93)],
        top=[(0, 0.96), (0.04, 1.06), (0.12, 1.13), (0.27, 1.17), (0.55, 1.20), (0.8, 1.22), (1, 1.23)],
        crown=[(0, 0.08), (0.3, 0.05), (0.6, 0.02), (1, 0.015)],
        section=[(-0.2, 0.10), (0, 0.05), (0.08, 0.018), (0.25, 0.012), (0.45, 0.024), (0.66, 0.01), (0.8, 0.0),
                 (0.9, 0.008), (1.0, 0.03), (1.2, 0.10)],
        sill=[(0, 0.40), (0.12, 0.36), (0.85, 0.38), (1, 0.50)], floor=[(0, 0.40), (0.1, 0.35), (0.85, 0.37), (1, 0.52)],
        nose=[(0.35, 0.12), (0.48, 0.02), (0.62, 0.0), (0.78, 0.015), (0.95, 0.03), (1.05, 0.09), (1.2, 0.35)],
        tail=[(0.4, 0.10), (0.55, 0.0), (0.70, 0.0), (0.745, 0.07), (1.25, 0.075)],
        nose_sweep=(0.20, 3.4), tail_sweep=(0.04, 5.0), edge_corner=0.12, edge_top=[(0, 0.06), (0.5, 0.045), (1, 0.035)],
        edge_rear=0.03, flare=(0.05, 0.05), flare_reach=1.35, arch_gap=0.075,
        roof=[(0.255, 1.12), (0.385, 1.70), (0.45, 1.82), (0.54, 1.84), (0.64, 1.80), (0.70, 1.78)],
        roof_blur=0.014, roof_crown=0.035, cabin=[(0.2, 0.955), (1.0, 0.955)], lean=0.20, bow=0.08, screen_curve=0.12,
        cabin_rear=[(1.1, 1.80), (1.4, 1.815), (1.75, 1.90), (1.9, 1.98)], cabin_rear_sweep=(0.04, 4.0),
        edge_cabin_rear=0.05, ridges=[(0.40, 0.56, 0.035, 0.07)],
        creases=[([(0, 0.84), (1, 0.84)], 0.010, 0.06, 0.1, 0.2, 0.97)],
        rail=[(0, 0.125), (0.5, 0.115), (1, 0.13)]))
    c.sides([0.292, 0.478, 0.645], 0.45, mirror=(0.98, 1.21), pillar=0.07, glass_end=0.628,
            mirror_size=(0.115, 0.065, 0.095), gap=0.02, slants=[0.0, 0.0, 0.05])
    c.cut("side", [(c.y(0.660), 0.3), (c.y(0.660), 1.6), (c.y(1.1), 1.6), (c.y(1.1), 0.3)], "_bed")
    c.cladding(0.50, arch=0.06)
    c.screens((0.268, 0.425), (("rear", 1.66), ("rear", 1.33)), "body", rear_margin=0.16)
    parts.headlamp(c, [(0.62, 0.84), (0.60, 1.0), (0.90, 1.025), (1.20, 1.03), (1.16, 0.93), (0.98, 0.85)],
                   [(0.74, 0.93, 0.045), (0.90, 0.945, 0.04)],
                   day=[[(0.66, 0.865), (0.98, 0.875), (1.10, 0.945)]], turn=[[(0.66, 0.985), (0.94, 1.0)]])
    parts.grille(c, "face", [(-0.2, 0.80), (-0.2, 1.035), (0.50, 1.03), (0.575, 0.93), (0.50, 0.80)], part="body",
                 mesh="mesh", frame="chrome", frame_width=0.028, bars=0, depth=0.045)
    c.later.append(lambda: c.strip("belt", [(0, 0.925), (0.55, 0.925)], 0.075, 0.02, "gloss_black", "body", 0.0))
    c.word("belt", (0.0, 0.925), "SARGAÇO", 0.075, "body", "satin", lift=0.011)
    parts.taillamp(c, [(0.76, 0.80), (0.76, 1.13), (0.99, 1.13), (0.99, 0.80)],
                   [("lamp_tail", [(0.80, 1.09), (0.93, 1.09)], 0.04), ("lamp_brake", [(0.80, 1.01), (0.93, 1.01)], 0.08),
                    ("lamp_turn", [(0.80, 0.925), (0.93, 0.925)], 0.05),
                    ("lamp_reverse", [(0.80, 0.855), (0.93, 0.855)], 0.04)], radius=0.02)
    c.bonnet([(0.62, 0.03), (0.74, 0.12), (0.79, 0.258)], 0.05)
    c.cargo_bed(0.668, 0.976, 0.78, 0.78, gate=0.79)
    c.bumpers([(0, 0.77), (0.6, 0.77), (0, 0.72)], [(0, 0.735), (0.7, 0.735), (0, 0.72)], lip=0.56, rear_lip=None,
              lip_strip=False, looks=(None, "plastic"))
    parts.grille(c, "intake", [(-0.2, 0.54), (-0.2, 0.69), (0.56, 0.69), (0.50, 0.54)], bars=2, depth=0.05)
    parts.grille(c, "fogbay", [(0.70, 0.56), (0.70, 0.68), (0.96, 0.69), (0.96, 0.58)], depth=0.035)
    c.fog(0.82, 0.625, 0.042)
    c.plate(0.615, 0.63, "bumper_r")
    c.word("belt", (c.ch.u_max, 0.98), "SARGAÇO", 0.12, "boot", "satin")
    c.word("side", (c.y(0.23), 1.02), "CARCARÁ", 0.055, "body", "chrome", True)
    c.later.append(lambda: c.add(box((0.24, 0.02, 0.05), (0, c._face(1.12, -1) - 0.008, 1.12), "plastic", 0.008), "boot", False))
    c.side_step(0.36)
    c.later.append(lambda: sport_bar(c, 0.70, 1.62))
    c.pipes(0.66, 0.44, 0.035, mirror=False, look="dark_metal")
    c.cockpit((0.36, 0.86), (-0.42, 0.88), floor_z=0.55, reach=0.70, trim="satin", x=0.40)
    return c.done()


def sport_bar(c, s, z, look="gloss_black"):
    """Roll bar behind the cab."""
    y, rail = c.y(s), c.height_at(0.8) - 0.02
    pts = [(0.80, y, rail), (0.76, y - 0.02, z - 0.06), (0.62, y - 0.03, z), (-0.62, y - 0.03, z), (-0.76, y - 0.02, z - 0.06),
           (-0.80, y, rail)]
    g = merge([tube(pts, 0.036, 8, look)] + [
        tube([(side * 0.72, y - 0.03, z - 0.03), (side * 0.80, y - 0.62, rail)], 0.03, 8, look) for side in (-1, 1)])
    c.add(g, "body", False)
    c.far_extra.append(g)


FLEET = {"sargaco_restinga": restinga, "sargaco_carcara": carcara}
