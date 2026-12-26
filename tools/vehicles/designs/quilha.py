"""Quilha, sports cars: a keel line runs along the bonnet, slim blade lamps,
no upper grille, one low mouth."""

from kit import parts
from kit.coach import Coach


def rasante():
    """Front-engined coupe with a long bonnet and wide haunches."""
    c = Coach("quilha_rasante", "quilha", dict(
        length=4.46, width=1.90, height=1.29, wheelbase=2.66, overhang=0.89, wheel_r=0.345, tyre_w=0.255,
        plan=[(0, 0.86), (0.07, 0.93), (0.19, 0.985), (0.36, 0.965), (0.55, 0.965), (0.79, 1.0), (0.93, 0.97), (1, 0.90)],
        top=[(0, 0.53), (0.05, 0.64), (0.14, 0.765), (0.22, 0.815), (0.33, 0.86), (0.6, 0.90), (0.8, 0.94), (0.95, 0.955), (1, 0.945)],
        crown=[(0, 0.05), (0.18, 0.015), (0.35, 0.045), (0.6, 0.05), (0.8, 0.025), (1, 0.05)],
        section=[(-0.2, 0.14), (0, 0.075), (0.08, 0.03), (0.22, 0.02), (0.40, 0.046), (0.60, 0.026), (0.76, 0.0),
                 (0.88, 0.012), (1.0, 0.05), (1.2, 0.13)],
        sill=[(0, 0.16), (0.12, 0.13), (0.85, 0.13), (1, 0.24)], floor=[(0, 0.14), (0.1, 0.12), (0.85, 0.12), (1, 0.25)],
        nose=[(0.1, 0.08), (0.17, 0.0), (0.32, 0.0), (0.46, 0.05), (0.58, 0.17), (0.7, 0.4)],
        tail=[(0.1, 0.26), (0.26, 0.12), (0.42, 0.06), (0.62, 0.05), (0.8, 0.02), (0.93, 0.0), (1.05, 0.04)],
        nose_sweep=(0.36, 2.6), tail_sweep=(0.20, 3.0), wing=[(0, 0.0), (0.1, 0.03), (0.2, 0.07), (0.32, 0.03), (0.45, 0.0), (1, 0.0)],
        flare=(0.03, 0.045), flare_reach=1.6, arch_gap=0.036, arch_lift=0.004, edge_corner=0.2,
        roof=[(0.335, 0.80), (0.48, 1.18), (0.555, 1.275), (0.63, 1.285), (0.76, 1.19), (0.90, 1.02), (0.97, 0.92)],
        roof_crown=0.055, cabin=[(0.3, 0.86), (0.55, 0.875), (0.8, 0.78), (0.97, 0.62)], lean=0.42, bow=0.18,
        screen_curve=0.20, edge_rail=[(0, 0.09), (1, 0.10)], seam=[(0, 0.02), (0.6, 0.03), (1, 0.05)],
        ridges=[(0.0, 0.0, 0.016, 0.05)],
        creases=[([(0, 0.84), (1, 0.80)], 0.016, 0.05, 0.16, 0.3, 0.98)],
        rail=[(0, 0.09), (0.6, 0.085), (0.75, 0.10), (0.9, 0.2)]))
    c.sides([0.375, 0.655], 0.24, quarter=0.655, mirror=(0.42, 0.93), pillar=0.055, handle_style="flush",
            handles=[(-0.52, 0.80)], mirror_size=(0.095, 0.05, 0.05), mirror_look="gloss_black", glass_end=None)
    parts.headlamp(c, [(0.62, 0.545), (0.58, 0.60), (0.95, 0.70), (1.30, 0.755), (1.27, 0.71), (0.98, 0.625)],
                   [(0.80, 0.612, 0.026), (0.92, 0.638, 0.026), (1.03, 0.662, 0.024)],
                   day=[[(0.63, 0.562), (0.98, 0.638), (1.22, 0.71)]], turn=[[(1.08, 0.70), (1.22, 0.735)]], day_width=0.014,
                   radius=0.012, depth=0.06)
    parts.taillamp(c, [(-0.3, 0.79), (-0.3, 0.845), (0.62, 0.85), (0.98, 0.83), (1.06, 0.78), (0.92, 0.755), (0.6, 0.775)],
                   [("lamp_tail", [(0.0, 0.818), (0.62, 0.822), (1.0, 0.80)], 0.014),
                    ("lamp_brake", [(0.42, 0.80), (0.66, 0.798), (0.86, 0.785)], 0.018),
                    ("lamp_turn", [(0.66, 0.838), (0.92, 0.826)], 0.012)], radius=0.012, depth=0.04)
    c.bonnet([(0.52, 0.055), (0.60, 0.16), (0.66, 0.33)], 0.10)
    c.boot([(0.60, 0.915), (0.66, 0.955)], 0.86, low_x=0.66, radius=0.03)
    c.screens((0.352, 0.525), (0.70, 0.905), margin=0.06, rear_margin=0.075)
    c.bumpers([(0, 0.565), (0.55, 0.555), (0, 0.54)], [(0, 0.71), (0.6, 0.71), (0, 0.60)], lip=0.17, rear_lip=0.34,
              reach=0.06)
    parts.grille(c, "mouth", [(-0.2, 0.20), (-0.2, 0.40), (0.42, 0.385), (0.62, 0.30), (0.58, 0.20)], mesh="mesh", bars=1,
                 bar_look="satin", depth=0.06)
    parts.grille(c, "duct", [(0.78, 0.22), (0.74, 0.32), (1.02, 0.44), (1.08, 0.30)], look="grille", depth=0.05)
    c.later.append(lambda: c.strip("belt", [(0.80, 0.27), (1.06, 0.36)], 0.012, 0.05, "gloss_black", "bumper_f", -0.02))
    parts.grille(c, "vent", [(0.62, 0.50), (0.60, 0.62), (0.80, 0.63), (0.86, 0.52)], rear=True, part="bumper_r", depth=0.04)
    c.crest("belt", (0, 0.49), 0.04, "bumper_f")
    c.word("belt", (c.ch.u_max, 0.735), "QUILHA", 0.055, "body", "satin")
    c.plate(0.30, 0.52, "bumper_r")
    c.reflectors(0.74, 0.44)
    c.pipes(0.52, 0.29, 0.045)
    c.later.append(lambda: diffuser(c, 0.36, 0.245))
    c.side_lip(height=0.07)
    c.cockpit((-0.44, 0.34), None, style="sport", sport=True, wheel="sport", x=0.36, reach=0.74, floor_z=0.17,
              trim="paint", lining="lining_dark", back=0.58, seat_tilt=25, wheel_radius=0.175, rear_wall=(-1.02, 0.2, 0.86))
    c.shelf(0.74, 0.93, 0.84)
    return c.done()


def diffuser(c, half, z, count=5, look="plastic", size=(0.012, 0.16, 0.07)):
    """Fins under the rear bumper."""
    from kit.geo import box, merge

    y = c._face(z + 0.08, -1)
    fins = [box(size, (half * (2 * i / (count - 1) - 1), y + size[1] * 0.5 + 0.02, z), look) for i in range(count)]
    c.add(merge(fins), "bumper_r", False)


FLEET = {"quilha_rasante": rasante}
