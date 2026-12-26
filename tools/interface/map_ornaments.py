"""Sea lettering and ornaments of the chart: soundings, compass rose,
cartouche and scale bar, plus the stipple of the beach."""

import math
import pathlib
import random

import cairo

IVORY = "f3ede0"
FONTS = pathlib.Path(__file__).resolve().parents[2] / "game/interface/fonts"


def _face(name):
    """Cairo face from a bundled TTF file, through FreeType and ctypes."""
    import ctypes as ct
    import ctypes.util

    freetype = ct.CDLL(ctypes.util.find_library("freetype") or "libfreetype.so.6")
    library = ct.CDLL(ctypes.util.find_library("cairo") or "libcairo.so.2")
    handle, face = ct.c_void_p(), ct.c_void_p()
    if freetype.FT_Init_FreeType(ct.byref(handle)):
        raise RuntimeError("FreeType did not start")
    if freetype.FT_New_Face(handle, str(FONTS / name).encode(), 0, ct.byref(face)):
        raise RuntimeError(f"cannot open font {name}")
    library.cairo_ft_font_face_create_for_ft_face.restype = ct.c_void_p
    library.cairo_ft_font_face_create_for_ft_face.argtypes = [ct.c_void_p, ct.c_int]
    pointer = library.cairo_ft_font_face_create_for_ft_face(face, 0)

    class PycairoContext(ct.Structure):
        _fields_ = [("base", ct.c_byte * object.__basicsize__), ("ctx", ct.c_void_p), ("other", ct.c_void_p)]

    surface = cairo.ImageSurface(cairo.FORMAT_A8, 1, 1)
    context = cairo.Context(surface)
    raw = PycairoContext.from_address(id(context)).ctx
    library.cairo_set_font_face.argtypes = [ct.c_void_p, ct.c_void_p]
    library.cairo_set_font_face(raw, pointer)
    return context.get_font_face()


def _text(painter, text, x, z, size, face, alpha, align=0.5, tracking=0.0, tint=IVORY):
    ink = painter.ink
    ink.set_font_face(face)
    ink.set_font_size(size)
    widths = [ink.text_extents(letter).x_advance + tracking for letter in text]
    cursor = x - (sum(widths) - tracking) * align
    painter.color(tint, alpha)
    for letter, width in zip(text, widths):
        ink.move_to(cursor, z)
        ink.show_text(letter)
        cursor += width
    ink.new_path()


def draw_beach(painter, field):
    rng = random.Random(3)
    ink = painter.ink
    painter.color("8c7a55", 0.4)
    for _ in range(26000):
        x, z = rng.uniform(-2370, 2370), rng.uniform(2052, 2300)
        if field.coast_at(x, z) > 5 and not (1140 < x < 2190):
            ink.rectangle(x, z, 1.7, 1.7)
    ink.fill()


def draw_sea(painter, field):
    italic = _face("libre_caslon_italic.ttf")
    heading = _face("barlow_condensed_medium.ttf")
    display = _face("big_shoulders_extrabold.ttf")
    draw_soundings(painter, field, italic)
    draw_rose(painter, 2960.0, 3230.0, 470.0, display, heading)
    draw_cartouche(painter, -2700.0, 3300.0, italic, heading, display)


def draw_soundings(painter, field, face):
    """Depths in metres, read from the real sea floor."""
    rng = random.Random(8)
    z = -4000.0
    while z < 4040:
        x = -4010.0
        while x < 4040:
            px, pz = x + rng.uniform(-60, 60), z + rng.uniform(-60, 60)
            offshore = field.coast_at(px, pz)
            blocked = pz > 2660 and (px > 2380 or px < -1560)
            blocked = blocked or (1090 < px < 2230 and pz < 2420)
            if offshore < -34 and not blocked and rng.random() < (0.9 if offshore > -500 else 0.5):
                depth = -field.height_at(px, pz)
                _text(painter, str(round(depth)), px, pz, 34, face, 0.34 if offshore > -500 else 0.2)
            x += 205
        z += 185


def draw_rose(painter, cx, cz, radius, display, heading):
    ink = painter.ink

    def ring(r, width, alpha):
        ink.new_path()
        ink.set_line_width(width)
        painter.color(IVORY, alpha)
        ink.arc(cx, cz, r, 0, math.tau)
        ink.stroke()

    for r, width, alpha in ((1.0, 5, 0.5), (0.955, 2.4, 0.4), (0.865, 2.4, 0.4), (0.62, 2.4, 0.3), (0.2, 3, 0.4)):
        ring(radius * r, width, alpha)
    for degree in range(0, 360, 2):
        a = math.radians(degree)
        inner = 0.9 if degree % 10 == 0 else 0.93
        points = [
            (cx + math.sin(a) * radius * inner, cz - math.cos(a) * radius * inner),
            (cx + math.sin(a) * radius * 0.955, cz - math.cos(a) * radius * 0.955),
        ]
        painter.line(points, 3.2 if degree % 10 == 0 else 1.8, IVORY, 0.45)
    for index in range(32):
        if index % 2:
            _petal(painter, cx, cz, radius, index, 0.6, 0.022, 0.24)
    for index in range(2, 32, 4):
        _petal(painter, cx, cz, radius, index, 0.62, 0.05, 0.4)
    for index in range(4, 32, 8):
        _petal(painter, cx, cz, radius, index, 0.74, 0.08, 0.5)
    for index in range(0, 32, 8):
        _petal(painter, cx, cz, radius, index, 0.86, 0.105, 0.68)
    for text, x, z in (("N", 0, -1.06), ("S", 0, 1.19), ("L", 1.12, 0.045), ("O", -1.12, 0.045)):
        _text(painter, text, cx + x * radius, cz + z * radius, 96, display, 0.7)
    for degree in range(30, 360, 30):
        if degree % 90:
            a = math.radians(degree)
            _text(painter, f"{degree:03d}", cx + math.sin(a) * radius * 0.79, cz - math.cos(a) * radius * 0.79 + 10, 30, heading, 0.42)


def _petal(painter, cx, cz, radius, index, reach, half, alpha):
    a = math.radians(index * 11.25)
    along = (math.sin(a), -math.cos(a))
    side = (math.cos(a), math.sin(a))
    base = 0.2 if half < 0.1 else 0.0
    tip = (cx + along[0] * radius * reach, cz + along[1] * radius * reach)
    root = (cx + along[0] * radius * base, cz + along[1] * radius * base)
    waist_at = base + (0.12 if half < 0.1 else 0.13)
    for sign, tint in ((1, "e0733f" if index == 0 else IVORY), (-1, "1b3646")):
        waist = (
            cx + (along[0] * waist_at + side[0] * half * sign) * radius,
            cz + (along[1] * waist_at + side[1] * half * sign) * radius,
        )
        painter.polygon([root, waist, tip])
        painter.color(tint, alpha if sign == 1 else alpha * 0.7)
        painter.ink.fill()
        painter.line([root, waist, tip, root], 2.2, IVORY, alpha)


def draw_cartouche(painter, cx, cz, italic, heading, display):
    ink = painter.ink
    half_w, half_d = 860.0, 420.0
    for inset, width, alpha in ((0, 6, 0.55), (18, 2.4, 0.4)):
        ink.rectangle(cx - half_w + inset, cz - half_d + inset, (half_w - inset) * 2, (half_d - inset) * 2)
        ink.set_line_width(width)
        painter.color(IVORY, alpha)
        ink.stroke()
    _text(painter, "ESTADO INSULAR DE", cx, cz - 262, 62, heading, 0.6, tracking=20)
    _text(painter, "ILHAVERA", cx, cz - 40, 262, display, 0.8, tracking=24)
    _text(painter, "Carta náutica e rodoviária", cx, cz + 62, 84, italic, 0.66)
    _text(painter, "SONDAGENS EM METROS · DATUM MARÉ BAIXA", cx, cz + 146, 44, heading, 0.5, tracking=9)
    # Scale bar: alternating boxes, 0 to 1000 m.
    left, top, unit = cx - 500, cz + 226, 200.0
    for i in range(5):
        ink.rectangle(left + i * unit, top, unit, 26)
        painter.color(IVORY, 0.62 if i % 2 == 0 else 0.1)
        ink.fill_preserve()
        painter.color(IVORY, 0.6)
        ink.set_line_width(3)
        ink.stroke()
    for i, text in ((0, "0"), (2.5, "500"), (5, "1000 m")):
        _text(painter, text, left + i * unit, top + 84, 46, heading, 0.55)
