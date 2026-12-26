"""Shapes of the equipment of Ilhavera, all own designs.

Purpose: port tools and home-made launchers built from ship lamps, air
         tanks, foghorns and rivet drums. Nothing here models a real device.
Usage:   imported by build_items.py; every function draws one item.
Notes:   +Y is the front, +Z up, the origin is where the hand closes.
Authored: Claude Opus 5.6
"""

import math

MODELS = {}


def item(name):
    def register(draw):
        MODELS[name] = draw
        return draw

    return register


def handle(k, mat="wood_dark", lean=-16, length=0.105, width=0.03):
    """Pistol-like handle through the origin, with a guard for the finger."""
    k.box((width, 0.044, length), (0, -0.004, -0.004), mat, 0.012, (lean, 0, 0), taper=0.86)
    k.box((width * 1.12, 0.05, 0.012), (0, -0.021, -0.057), "brass", 0.004, (lean, 0, 0))
    k.ring(0.021, 0.0032, (0, 0.036, 0.021), "x", "dark_metal", 16)
    k.box((0.007, 0.007, 0.026), (0, 0.034, 0.026), "brass", 0.002, (14, 0, 0))


def wraps(k, count, r, z, mat="rope", step=0.0105, thick=0.0058):
    for index in range(count):
        k.ring(r, thick, (0, 0, z + step * index), "z", mat, 14, sides=6)


@item("wrench")
def wrench(k):
    k.box((0.013, 0.03, 0.4), (0, 0, 0.09), "steel", 0.005, taper=1.25)
    k.box((0.0155, 0.02, 0.16), (0, 0, 0.13), "teal_paint", 0.004)
    wraps(k, 11, 0.0125, -0.062)
    k.ring(0.027, 0.0105, (0, 0, -0.128), "x", "steel", 22)
    slot, radius, lean = 0.021, 0.056, math.radians(18)
    outline = []
    lip = math.asin(slot / radius)
    for step in range(25):
        angle = math.pi / 2 - lip - (math.tau - 2 * lip) * step / 24
        outline.append((radius * math.cos(angle), radius * math.sin(angle)))
    outline += [(-slot, -0.012), (0, -0.02), (slot, -0.012)]
    turned = [(y * math.cos(lean) + z * math.sin(lean), z * math.cos(lean) - y * math.sin(lean)) for y, z in outline]
    k.prism(turned, 0.02, (0, 0.004, 0.33), "steel", 0.004)
    k.cyl(0.006, 0.024, (0, 0.0, 0.283), "x", "brass", 0.002, 10)


@item("cargo_hook")
def cargo_hook(k):
    k.cyl(0.0175, 0.128, (0, 0, 0), "x", "wood", 0.006, 16)
    for side in (-1, 1):
        k.cyl(0.0185, 0.012, (side * 0.058, 0, 0), "x", "brass", 0.003, 16)
    k.cyl(0.0125, 0.03, (0, 0, 0.026), "z", "brass", 0.003, 14)
    path = [(0, 0, 0.02), (0, -0.004, 0.075), (0, -0.006, 0.12), (0, 0.022, 0.172), (0, 0.075, 0.186)]
    path += [(0, 0.118, 0.158), (0, 0.127, 0.108), (0, 0.11, 0.066)]
    k.tube(path, 0.0082, "steel", 10, 5, taper=0.3)
    wraps(k, 4, 0.0095, 0.046, "rope", 0.008, 0.0036)


@item("oar")
def oar(k):
    k.cyl(0.0165, 1.06, (0, 0, 0.2), "z", "wood", 0.004, 14, r2=0.0185)
    k.cyl(0.0155, 0.1, (0, 0, -0.335), "x", "wood_dark", 0.006, 12)
    wraps(k, 9, 0.0165, -0.045)
    wraps(k, 6, 0.0175, 0.3)
    outline = [(-0.02, 0.6), (-0.042, 0.72), (-0.066, 0.86), (-0.07, 1.02), (-0.062, 1.1)]
    outline += [(0.062, 1.1), (0.07, 1.02), (0.066, 0.86), (0.042, 0.72), (0.02, 0.6)]
    k.prism(outline, 0.017, (0, 0, 0), "teal_paint", 0.006)
    k.box((0.021, 0.018, 0.4), (0, 0, 0.86), "wood", 0.007, taper=0.5)
    k.box((0.0215, 0.137, 0.075), (0, 0, 1.075), "steel", 0.006)
    for y in (-0.045, 0.0, 0.045):
        k.cyl(0.0055, 0.027, (0, y, 1.058), "x", "brass", 0.002, 8)
    k.box((0.0195, 0.134, 0.028), (0, 0, 0.96), "ivory_paint", 0.004)


@item("vagalume")
def vagalume(k):
    handle(k, "wood")
    axis = 0.068
    k.cyl(0.03, 0.03, (0, -0.012, axis), "y", "teal_paint", 0.007, 22)
    k.cyl(0.027, 0.075, (0, 0.036, axis), "y", "glow_amber", 0.003, 22)
    for step in range(6):
        angle = math.tau * step / 6
        at = (0.0285 * math.cos(angle), 0.036, axis + 0.0285 * math.sin(angle))
        k.cyl(0.0032, 0.078, at, "y", "brass", 0.001, 8)
    for y in (-0.001, 0.074):
        k.ring(0.0285, 0.0042, (0, y, axis), "y", "brass", 24)
    k.cyl(0.03, 0.026, (0, 0.09, axis), "y", "teal_paint", 0.006, 22, r2=0.0235)
    flare = [(0.02, 0.098), (0.0195, 0.13), (0.0215, 0.158), (0.028, 0.186), (0.031, 0.19), (0.0285, 0.1865)]
    k.lathe(flare + [(0.02, 0.16), (0.016, 0.12), (0.0, 0.118)], (0, 0, axis), "y", "brass", 24)
    k.ring(0.022, 0.0034, (0, 0.03, axis + 0.045), "x", "brass", 18)
    k.box((0.012, 0.02, 0.014), (0, 0.03, axis + 0.029), "brass", 0.003)
    k.box((0.008, 0.012, 0.022), (0, -0.034, axis + 0.013), "dark_metal", 0.003, (-24, 0, 0))
    k.marker("Muzzle", (0, 0.2, axis))


@item("maresia")
def maresia(k):
    handle(k, "rubber")
    axis = 0.07
    k.box((0.04, 0.15, 0.044), (0, 0.032, axis - 0.004), "teal_paint", 0.009)
    k.box((0.031, 0.08, 0.012), (0, 0.022, axis + 0.021), "ivory_paint", 0.004)
    k.cyl(0.0125, 0.15, (0, 0.17, axis + 0.004), "y", "steel", 0.003, 16)
    for step in range(6):
        k.cyl(0.0185, 0.0055, (0, 0.122 + step * 0.013, axis + 0.004), "y", "dark_metal", 0.0015, 16)
    nose = [(0.0165, 0.226), (0.0175, 0.23), (0.0175, 0.25), (0.015, 0.254), (0.0085, 0.254), (0.0075, 0.235), (0, 0.234)]
    k.lathe(nose, (0, 0, axis + 0.004), "y", "brass", 18)
    k.lathe([(0, 0.058), (0.012, 0.06), (0.0185, 0.068), (0.0185, 0.172), (0.012, 0.18), (0, 0.182)], (0, 0, axis - 0.034), "y", "ivory_paint", 18)
    for y in (0.082, 0.156):
        k.ring(0.0185, 0.0026, (0, y, axis - 0.034), "y", "brass", 18)
    k.tube([(0.014, 0.06, axis - 0.034), (0.026, 0.045, axis - 0.03), (0.027, 0.022, axis - 0.012), (0.02, 0.012, axis)], 0.0036, "rubber", 8)
    k.cyl(0.0155, 0.013, (-0.024, 0.062, axis + 0.006), "x", "brass", 0.003, 18)
    k.cyl(0.0125, 0.0145, (-0.0242, 0.062, axis + 0.006), "x", "ivory_paint", 0.001, 18)
    k.box((0.016, 0.0022, 0.0105), (-0.0245, 0.0645, axis + 0.0095), "red_paint", 0.0005, (35, 0, 0))
    k.box((0.006, 0.01, 0.011), (0, 0.222, axis + 0.021), "brass", 0.002)
    k.box((0.018, 0.012, 0.01), (0, -0.028, axis + 0.022), "dark_metal", 0.002)
    k.marker("Muzzle", (0, 0.262, axis + 0.004))


@item("tufao")
def tufao(k):
    handle(k, "wood")
    axis = 0.066
    stock = [(-0.05, 0.03), (-0.05, -0.012), (-0.2, -0.045), (-0.3, -0.075), (-0.318, -0.06), (-0.312, 0.035), (-0.29, 0.045), (-0.18, 0.028)]
    k.prism(stock, 0.034, (0, 0, axis - 0.008), "wood", 0.01)
    k.box((0.037, 0.016, 0.115), (0, -0.31, axis - 0.02), "rubber", 0.006, (4, 0, 0))
    k.cyl(0.033, 0.16, (0, 0.02, axis), "y", "dark_metal", 0.007, 20)
    for y in (-0.05, 0.094):
        k.ring(0.034, 0.0045, (0, y, axis), "y", "brass", 22)
    horn = [(0.024, 0.09), (0.025, 0.2), (0.029, 0.3), (0.039, 0.39), (0.056, 0.46), (0.076, 0.505), (0.0815, 0.508), (0.08, 0.502)]
    horn += [(0.052, 0.452), (0.034, 0.385), (0.022, 0.3), (0.0, 0.28)]
    k.lathe(horn, (0, 0, axis), "y", "rust_paint", 26)
    k.ring(0.0785, 0.0052, (0, 0.505, axis), "y", "brass", 30)
    for y in (0.2, 0.36):
        k.ring(0.0265 if y < 0.3 else 0.0355, 0.0035, (0, y, axis), "y", "brass", 22)
    for side in (-1, 1):
        tank = [(0, -0.03), (0.011, -0.026), (0.0165, -0.016), (0.0165, 0.13), (0.011, 0.14), (0, 0.143)]
        k.lathe(tank, (side * 0.047, 0.02, axis - 0.004), "y", "ivory_paint", 16)
        k.ring(0.017, 0.0026, (side * 0.047, 0.03, axis - 0.004), "y", "steel", 16)
        k.ring(0.017, 0.0026, (side * 0.047, 0.12, axis - 0.004), "y", "steel", 16)
        k.tube([(side * 0.047, 0.165, axis - 0.004), (side * 0.045, 0.19, axis), (side * 0.024, 0.205, axis)], 0.0045, "copper", 8)
    k.cyl(0.0235, 0.12, (0, 0.235, axis - 0.042), "y", "wood_dark", 0.007, 16)
    for step in range(5):
        k.ring(0.0238, 0.0022, (0, 0.196 + step * 0.0195, axis - 0.042), "y", "wood", 16, sides=6)
    k.box((0.01, 0.018, 0.015), (0, 0.075, axis + 0.036), "brass", 0.003)
    k.marker("Muzzle", (0, 0.52, axis))


@item("correnteza")
def correnteza(k):
    handle(k, "rubber")
    axis = 0.072
    k.box((0.062, 0.25, 0.078), (0, 0.045, axis), "rust_paint", 0.011)
    k.box((0.064, 0.05, 0.05), (0, 0.128, axis), "yellow_paint", 0.004)
    for step in range(3):
        k.box((0.0655, 0.0075, 0.062), (0, 0.112 + step * 0.0165, axis), "plastic_black", 0.0005, (38, 0, 0))
    k.cyl(0.029, 0.11, (0, 0.215, axis), "y", "dark_metal", 0.006, 20)
    for step in range(5):
        k.cyl(0.0345, 0.0085, (0, 0.182 + step * 0.0165, axis), "y", "steel", 0.002, 20)
    k.cyl(0.0165, 0.13, (0, 0.32, axis), "y", "steel", 0.003, 16)
    nose = [(0.022, 0.368), (0.0235, 0.373), (0.0235, 0.402), (0.02, 0.408), (0.0115, 0.408), (0.01, 0.39), (0, 0.388)]
    k.lathe(nose, (0, 0, axis), "y", "brass", 18)
    k.tube([(0, -0.055, axis + 0.035), (0, -0.05, axis + 0.072), (0, 0.01, axis + 0.085), (0, 0.075, axis + 0.08), (0, 0.095, axis + 0.038)], 0.0088, "rubber", 10, 5)
    k.cyl(0.058, 0.05, (0, 0.138, axis - 0.083), "x", "teal_paint", 0.008, 26)
    k.cyl(0.02, 0.056, (0, 0.138, axis - 0.083), "x", "brass", 0.004, 16)
    for step in range(5):
        angle = math.tau * step / 5
        k.cyl(0.0085, 0.053, (0, 0.138 + 0.038 * math.cos(angle), axis - 0.083 + 0.038 * math.sin(angle)), "x", "dark_metal", 0.002, 10)
    for step in range(5):
        k.cyl(0.0048, 0.05, (0.0, 0.082 - step * 0.004, axis - 0.07 + step * 0.011), "x", "brass", 0.001, 8)
    k.ring(0.04, 0.0085, (0, -0.118, axis), "x", "dark_metal", 18, arc=360)
    k.tube([(0.02, -0.07, axis + 0.02), (0.045, -0.1, axis + 0.01), (0.05, -0.06, axis - 0.02), (0.036, 0.0, axis - 0.02)], 0.006, "rubber", 8)
    k.marker("Muzzle", (0, 0.418, axis))


@item("farol")
def farol(k):
    handle(k, "wood")
    axis = 0.062
    k.cyl(0.024, 0.2, (0, 0.03, axis), "y", "blue_paint", 0.006, 20)
    k.cyl(0.0165, 0.56, (0, 0.38, axis), "y", "ivory_paint", 0.003, 18)
    for y in (0.24, 0.36, 0.48):
        k.cyl(0.0172, 0.05, (0, y, axis), "y", "red_paint", 0.001, 18)
    k.cyl(0.026, 0.01, (0, 0.655, axis), "y", "dark_metal", 0.003, 20)
    for step in range(8):
        angle = math.tau * step / 8
        k.cyl(0.0018, 0.03, (0.0225 * math.cos(angle), 0.675, axis + 0.0225 * math.sin(angle)), "y", "brass", 0.0005, 6)
    k.cyl(0.0155, 0.032, (0, 0.675, axis), "y", "lens", 0.002, 18)
    k.lathe([(0.0255, 0.69), (0.026, 0.695), (0.02, 0.708), (0.011, 0.716), (0.0075, 0.716), (0.0065, 0.7), (0, 0.699)], (0, 0, axis), "y", "red_paint", 20)
    # The sight: a stepped lighthouse lens in a brass drum.
    sight = axis + 0.062
    k.cyl(0.0235, 0.13, (0, 0.05, sight), "y", "brass", 0.004, 22)
    k.cyl(0.0295, 0.03, (0, 0.122, sight), "y", "dark_metal", 0.005, 22)
    for index, radius in enumerate((0.0255, 0.0195, 0.013, 0.0065)):
        k.cyl(radius, 0.006, (0, 0.1355 + index * 0.0022, sight), "y", "lens", 0.0014, 22)
    k.cyl(0.0185, 0.022, (0, -0.022, sight), "y", "rubber", 0.004, 18)
    k.cyl(0.0145, 0.003, (0, -0.0325, sight), "y", "lens", 0.0005, 18)
    for y in (0.005, 0.09):
        k.box((0.014, 0.014, 0.03), (0, y, axis + 0.031), "dark_metal", 0.003)
    k.tube([(0, -0.07, axis + 0.004), (0, -0.2, axis + 0.004), (0, -0.3, axis - 0.004)], 0.009, "steel", 10, 3)
    k.tube([(0, -0.055, axis - 0.02), (0, -0.16, axis - 0.052), (0, -0.295, axis - 0.078)], 0.0075, "steel", 10, 3)
    k.box((0.034, 0.024, 0.125), (0, -0.305, axis - 0.036), "leather", 0.01)
    k.box((0.03, 0.09, 0.022), (0, -0.17, axis + 0.017), "leather", 0.009)
    k.tube([(0.02, 0.02, axis), (0.043, 0.012, axis - 0.006)], 0.0045, "steel", 8, 1)
    k.ball(0.0095, (0.049, 0.01, axis - 0.008), "brass", detail=2)
    k.tube([(0, 0.13, axis - 0.022), (0, 0.42, axis - 0.03)], 0.0065, "dark_metal", 8, 1)
    k.ball(0.0105, (0, 0.425, axis - 0.03), "rubber", detail=2)
    k.marker("Muzzle", (0, 0.725, axis))


@item("tarrafa")
def tarrafa(k):
    handle(k, "wood")
    axis = 0.066
    k.cyl(0.031, 0.16, (0, 0.03, axis), "y", "wood", 0.007, 18)
    for step in range(5):
        k.ring(0.0315, 0.0045, (0, -0.018 + step * 0.0085, axis), "y", "rope", 18, sides=6)
    k.lathe([(0, -0.085), (0.012, -0.082), (0.02, -0.07), (0.02, -0.05)], (0, 0, axis), "y", "brass", 16)
    funnel = [(0.033, 0.1), (0.036, 0.15), (0.052, 0.22), (0.078, 0.285), (0.082, 0.288), (0.079, 0.28)]
    k.lathe(funnel + [(0.05, 0.218), (0.03, 0.16), (0, 0.155)], (0, 0, axis), "y", "teal_paint", 24)
    k.ring(0.08, 0.0055, (0, 0.286, axis), "y", "steel", 26)
    k.ball(0.043, (0, 0.235, axis), "net", (1, 0.75, 1), detail=3)
    for step in range(7):
        angle = math.pi * step / 7
        k.ring(0.0435, 0.0024, (0, 0.235, axis), "y", "rope", 18, (0, 0, 90) if step == 0 else (0, math.degrees(angle), 90), sides=5)
    for step in range(4):
        angle = math.tau * (step + 0.5) / 4
        spot = (0.09 * math.cos(angle), 0.279, axis + 0.09 * math.sin(angle))
        k.lathe([(0, -0.024), (0.011, -0.018), (0.014, 0.0), (0.01, 0.018), (0, 0.022)], spot, "y", "brass", 12)
    k.cyl(0.021, 0.12, (0, 0.085, axis - 0.052), "y", "yellow_paint", 0.009, 18)
    k.cyl(0.008, 0.02, (0, 0.152, axis - 0.052), "y", "brass", 0.002, 12)
    k.tube([(0, 0.16, axis - 0.052), (0, 0.176, axis - 0.046), (0, 0.17, axis - 0.03)], 0.0045, "copper", 8)
    k.tube([(0, -0.045, axis), (0, -0.16, axis - 0.012), (0, -0.25, axis - 0.03)], 0.011, "wood_dark", 10, 3)
    k.box((0.032, 0.022, 0.1), (0, -0.255, axis - 0.036), "leather", 0.009, (6, 0, 0))
    k.marker("Muzzle", (0, 0.3, axis))


@item("enguia")
def enguia(k):
    handle(k, "rubber")
    axis = 0.07
    k.box((0.056, 0.17, 0.066), (0, -0.03, axis), "blue_paint", 0.012)
    k.box((0.064, 0.085, 0.07), (0, -0.155, axis - 0.004), "dark_metal", 0.01)
    for y in (-0.175, -0.135):
        k.box((0.0675, 0.013, 0.0735), (0, y, axis - 0.004), "leather", 0.004)
    k.cyl(0.0155, 0.2, (0, 0.15, axis), "y", "glow_teal", 0.004, 16)
    for step in range(7):
        k.ring(0.0265 - step * 0.0008, 0.0058, (0, 0.068 + step * 0.0225, axis), "y", "copper", 20, sides=7)
    for step in range(3):
        angle = math.tau * step / 3 + math.pi / 2
        x, z = 0.0305 * math.cos(angle), 0.0305 * math.sin(angle)
        k.cyl(0.0035, 0.18, (x, 0.137, axis + z), "y", "ivory_paint", 0.001, 8)
    k.cyl(0.033, 0.016, (0, 0.232, axis), "y", "dark_metal", 0.004, 20)
    for side in (-1, 1):
        path = [(side * 0.02, 0.235, axis), (side * 0.043, 0.265, axis), (side * 0.047, 0.32, axis), (side * 0.03, 0.375, axis)]
        k.tube(path, 0.0078, "steel", 10, 5, taper=0.55)
        k.ball(0.0098, (side * 0.029, 0.378, axis), "glow_teal", detail=2)
    k.cyl(0.0125, 0.012, (-0.0275, 0.0, axis + 0.008), "x", "brass", 0.002, 16)
    k.cyl(0.0095, 0.013, (-0.0281, 0.0, axis + 0.008), "x", "glow_teal", 0.001, 16)
    for y in (0.018, 0.03):
        k.cyl(0.004, 0.01, (-0.0275, y, axis + 0.004), "x", "glow_red" if y < 0.02 else "ivory_paint", 0.001, 10)
    k.tube([(0.02, -0.12, axis + 0.032), (0.03, -0.08, axis + 0.055), (0.024, 0.0, axis + 0.052), (0.014, 0.05, axis + 0.026)], 0.0052, "rubber", 8)
    k.cyl(0.0205, 0.075, (0, 0.105, axis - 0.052), "y", "rubber", 0.007, 16)
    k.box((0.012, 0.018, 0.03), (0, 0.105, axis - 0.032), "dark_metal", 0.003)
    k.tube([(0, -0.19, axis), (0, -0.25, axis - 0.004), (0, -0.29, axis - 0.02)], 0.0105, "steel", 10, 3)
    k.box((0.034, 0.02, 0.105), (0, -0.294, axis - 0.026), "rubber", 0.008)
    k.marker("Muzzle", (0, 0.385, axis))


@item("smoke_can")
def smoke_can(k):
    k.cyl(0.031, 0.098, (0, 0, -0.004), "z", "ivory_paint", 0.004, 24)
    k.cyl(0.0318, 0.05, (0, 0, -0.008), "z", "label_teal", 0.0005, 24, whole=True)
    for z in (-0.053, 0.044):
        k.ring(0.0305, 0.0028, (0, 0, z), "z", "steel", 24)
    k.cyl(0.013, 0.018, (0, 0, 0.055), "z", "brass", 0.003, 14)
    k.box((0.013, 0.012, 0.062), (0, 0.029, 0.043), "steel", 0.002, (14, 0, 0))
    k.box((0.013, 0.036, 0.005), (0, 0.013, 0.067), "steel", 0.0015)
    k.ring(0.0135, 0.0021, (0.021, -0.004, 0.06), "x", "red_paint", 18)
    for step in range(6):
        angle = math.tau * step / 6
        k.cyl(0.0032, 0.004, (0.021 * math.cos(angle), 0.021 * math.sin(angle), 0.0455), "z", "plastic_black", 0.0005, 8)


@item("sonic_buoy")
def sonic_buoy(k):
    k.ball(0.052, (0, 0, 0), "orange", detail=4)
    k.ring(0.0515, 0.0062, (0, 0, 0), "z", "ivory_paint", 28)
    for turn in (0, 90, 180, 270):
        angle = math.radians(turn)
        at = (0.0445 * math.cos(angle), 0.0445 * math.sin(angle), 0.0)
        k.cyl(0.0185, 0.016, at, "y", "grille", 0.003, 18, (0, 0, turn - 90))
        k.ring(0.0185, 0.0026, (at[0] * 1.17, at[1] * 1.17, 0), "y", "dark_metal", 18, (0, 0, turn - 90))
    k.cyl(0.022, 0.014, (0, 0, 0.051), "z", "dark_metal", 0.004, 18)
    k.cyl(0.0095, 0.02, (0, 0, 0.064), "z", "glow_red", 0.004, 14)
    k.ring(0.0165, 0.0026, (0, 0, 0.074), "x", "steel", 18)
    k.cyl(0.02, 0.018, (0, 0, -0.053), "z", "dark_metal", 0.005, 18)


@item("hand")
def hand(k):
    """Gloved right hand and sleeve for the first-person view."""
    k.box((0.052, 0.066, 0.092), (0.03, -0.01, -0.006), "glove", 0.02, (-12, 0, 0))
    # The fist is one block; the fingers only ripple its surface.
    k.box((0.03, 0.042, 0.09), (0.027, 0.028, -0.007), "glove", 0.013, (-4, 0, 0))
    k.box((0.052, 0.024, 0.086), (0.002, 0.042, -0.009), "glove", 0.0105, (-3, 0, 0))
    for step in range(4):
        z = 0.0265 - step * 0.0215
        path = [(0.037, 0.008, z), (0.034, 0.041, z), (0.004, 0.0485, z - 0.002), (-0.024, 0.036, z - 0.004), (-0.027, 0.01, z - 0.005)]
        k.tube(path, 0.0128 - step * 0.0005, "glove", 10, 5, taper=0.85)
    k.tube([(0.03, -0.03, 0.03), (0.008, -0.036, 0.044), (-0.017, -0.012, 0.044), (-0.024, 0.014, 0.038)], 0.0118, "glove", 8, 4, taper=0.85)
    wrist = [(0.034, -0.035, -0.012), (0.045, -0.085, -0.034), (0.07, -0.2, -0.085), (0.105, -0.36, -0.155)]
    k.tube(wrist, 0.031, "sleeve", 14, 4, taper=1.6)
    k.tube(wrist[:2], 0.0345, "leather", 14, 1)
