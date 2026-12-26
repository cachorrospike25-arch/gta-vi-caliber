"""Tiling fabrics, motif masks and the print sheet (all drawn here)."""

import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

import mhdata
from export_bodies import ASSETS

sys.path.insert(0, str(mhdata.CACHE.parent / "pylib"))
from scipy import ndimage  # noqa: E402

OUT = ASSETS / "fabric"
FONT = ASSETS.parents[1] / "interface" / "fonts" / "big_shoulders_extrabold.ttf"


def write(name, height, strength, low=0.55, extra=None):
    """RG normal, B cavity from a tiling height image (0..1)."""
    right = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 0.5 * strength
    down = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 0.5 * strength
    length = np.sqrt(right**2 + down**2 + 1)
    cavity = low + (1 - low) * height
    channels = [-right / length * 0.5 + 0.5, down / length * 0.5 + 0.5, cavity if extra is None else extra]
    data = (np.clip(np.stack(channels, -1), 0, 1) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(data).save(OUT / name, optimize=True)
    print(name, (OUT / name).stat().st_size // 1024, "kB")


def grid(size):
    rows, columns = np.mgrid[0:size, 0:size] / size
    return columns, rows


def tiling_noise(size, cells, seed):
    """Smooth periodic noise, 0..1."""
    table = np.random.RandomState(seed).uniform(0, 1, (cells, cells))
    u, v = grid(size)
    where = np.stack([v * cells, u * cells]).reshape(2, -1)
    return ndimage.map_coordinates(table, where, order=3, mode="grid-wrap").reshape(size, size)


def jersey(size=256, stitches=16):
    """Knit columns of small V shapes."""
    u, v = grid(size)
    x = u * stitches
    column = np.abs((x % 1.0) - 0.5) * 2
    y = v * stitches * 1.25 + column * 0.75
    loop = 0.5 + 0.5 * np.cos(y * 2 * np.pi)
    valley = np.clip(1.15 - column**4 * 1.2, 0, 1) * np.clip(0.35 + column * 3, 0, 1)
    height = (0.35 + 0.65 * loop) * valley
    write("weave_jersey.png", ndimage.gaussian_filter(height, 0.8, mode="wrap"), 2.2)


def plain(size=256, threads=24):
    u, v = grid(size)
    a, b = u * threads, v * threads
    over = (np.floor(a) + np.floor(b)) % 2
    warp = np.sin(np.pi * (a % 1.0)) * (0.55 + 0.45 * np.cos((b % 1.0 - 0.5) * np.pi))
    weft = np.sin(np.pi * (b % 1.0)) * (0.55 + 0.45 * np.cos((a % 1.0 - 0.5) * np.pi))
    height = np.where(over > 0.5, warp, weft)
    slub = 0.8 + 0.4 * tiling_noise(size, 12, 3)
    write("weave_plain.png", ndimage.gaussian_filter(np.clip(height * slub, 0, 1), 0.7, mode="wrap"), 1.8)


def denim(size=256, ribs=20):
    u, v = grid(size)
    twill = 0.5 + 0.5 * np.cos((u * ribs + v * ribs * 2) * 2 * np.pi)
    thread = 0.5 + 0.5 * np.cos(v * ribs * 4 * 2 * np.pi)
    fade = 0.65 + 0.6 * (tiling_noise(size, 40, 5) - 0.5) + 0.5 * (tiling_noise(size, 9, 6) - 0.5)
    height = twill * (0.7 + 0.3 * thread)
    write("weave_denim.png", height, 1.7, extra=np.clip(0.42 + 0.35 * height + 0.32 * fade, 0, 1))


def leather(size=256):
    from scipy.spatial import cKDTree

    random = np.random.RandomState(8)
    seeds = random.uniform(0, size, (900, 2))
    tiled = np.concatenate([seeds + (i * size, j * size) for i in (-1, 0, 1) for j in (-1, 0, 1)])
    rows, columns = np.mgrid[0:size, 0:size]
    gap, _ = cKDTree(tiled).query(np.stack([rows, columns], -1).reshape(-1, 2).astype(float), k=2)
    ridge = np.clip((gap[:, 1] - gap[:, 0]).reshape(size, size) / 3.2, 0, 1)
    write("weave_leather.png", ndimage.gaussian_filter(ridge, 0.7, mode="wrap"), 1.3, 0.8)


def canvas(size=256):
    """Coarse nylon or canvas with a ripstop square."""
    u, v = grid(size)
    a, b = u * 32, v * 32
    height = 0.5 + 0.25 * np.sin(2 * np.pi * a) + 0.25 * np.sin(2 * np.pi * b)
    rip = np.maximum(np.cos(u * 8 * np.pi) ** 60, np.cos(v * 8 * np.pi) ** 60)
    write("weave_canvas.png", np.clip(height * 0.7 + rip * 0.45, 0, 1), 1.5, 0.7)


def leaf(draw, x, y, length, angle, size, fill):
    """Pointed leaf, drawn nine times so that the sheet tiles."""
    t = np.linspace(0, 1, 14)
    half = np.sin(np.pi * t**0.8) * length * 0.17
    c, s = np.cos(angle), np.sin(angle)
    side = np.concatenate([half, -half[::-1]])
    along = np.concatenate([t, t[::-1]]) * length
    px, py = x + along * c - side * s, y + along * s + side * c
    for i in (-1, 0, 1):
        for j in (-1, 0, 1):
            draw.polygon(list(zip(px + i * size, py + j * size)), fill=fill)


def motifs(size=512):
    scale = 2
    big = size * scale
    random = np.random.RandomState(12)
    layers = []
    # Palm fronds.
    image = Image.new("L", (big, big), 0)
    draw = ImageDraw.Draw(image)
    for k in range(11):
        x, y = random.uniform(0, big, 2)
        angle = random.uniform(0, 2 * np.pi)
        for i in range(9):
            t = i / 8
            bend = angle + (t - 0.5) * 0.5
            cx, cy = x + np.cos(bend) * t * big * 0.20, y + np.sin(bend) * t * big * 0.20
            for sign in (-1, 1):
                leaf(draw, cx, cy, big * 0.095 * (1.15 - 0.6 * t), bend + sign * (1.0 - 0.45 * t), big, 255)
    layers.append(image)
    # Five-petal flowers with a few leaves.
    image = Image.new("L", (big, big), 0)
    draw = ImageDraw.Draw(image)
    for k in range(12):
        x, y = (k % 4 + 0.25 + 0.5 * (k // 4 % 2)) * big / 4, (k // 4 + 0.5) * big / 3
        x, y = x + random.uniform(-20, 20), y + random.uniform(-20, 20)
        r = big * random.uniform(0.055, 0.085)
        turn = random.uniform(0, 6.28)
        for i in range(3):
            leaf(draw, x, y, r * 1.9, turn + i * 2.1, big, 120)
        for i in range(5):
            a = turn + i * 2 * np.pi / 5
            cx, cy = x + np.cos(a) * r * 0.55, y + np.sin(a) * r * 0.55
            for ox in (-big, 0, big):
                for oy in (-big, 0, big):
                    draw.ellipse([cx - r * 0.5 + ox, cy - r * 0.5 + oy, cx + r * 0.5 + ox, cy + r * 0.5 + oy], fill=255)
        draw.ellipse([x - r * 0.2, y - r * 0.2, x + r * 0.2, y + r * 0.2], fill=60)
    layers.append(image)
    # Woven zigzag inspired by basket work.
    u, v = grid(big)
    zig = np.abs((u * 8 % 1.0) - 0.5) * 2
    lines = ((v * 10 + zig * 0.8) % 1.0 < 0.34) | ((v * 5 + 0.25) % 1.0 < 0.03)
    layers.append(Image.fromarray((lines * 255).astype(np.uint8)))
    # Blotches.
    field = tiling_noise(big, 7, 31) + 0.5 * tiling_noise(big, 15, 32)
    layers.append(Image.fromarray(((field > np.quantile(field, 0.58)) * 255).astype(np.uint8)))
    layers = [layer.resize((size, size), Image.BOX) for layer in layers]
    Image.merge("RGBA", layers).save(OUT / "motifs.png", optimize=True)
    print("motifs.png", (OUT / "motifs.png").stat().st_size // 1024, "kB")


IVORY, STEEL, RUST, SAND, TEAL = "#F3EDE0", "#2B3A46", "#B5532A", "#E6CFA3", "#3FA7A0"


def text(draw, box, words, fill, gap=6):
    """Stacked lines, each as large as the box allows."""
    x0, y0, x1, y1 = box
    height = (y1 - y0 - gap * (len(words) - 1)) / len(words)
    for i, word in enumerate(words):
        size = 8
        while True:
            font = ImageFont.truetype(str(FONT), size + 2)
            l, t, r, b = draw.textbbox((0, 0), word, font=font)
            if r - l > x1 - x0 or b - t > height:
                break
            size += 2
        font = ImageFont.truetype(str(FONT), size)
        l, t, r, b = draw.textbbox((0, 0), word, font=font)
        y = y0 + i * (height + gap) + (height - (b - t)) / 2
        draw.text(((x0 + x1 - (r - l)) / 2 - l, y - t), word, font=font, fill=fill)


def waves(draw, cx, y, width, count, fill, thick):
    for k in range(count):
        points = [(cx - width / 2 + i * width / 40, y + k * thick * 2.4 + np.sin(i / 40 * 6 * np.pi) * thick * 1.2) for i in range(41)]
        draw.line(points, fill=fill, width=int(thick), joint="curve")


def print_sheet(cell=256):
    """4x4 prints; index 1 is the top left. The code picks them by number."""
    scale = 2
    size = cell * scale
    sheet = Image.new("RGBA", (size * 4, size * 4), (0, 0, 0, 0))

    def tile(index):
        image = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        return image, ImageDraw.Draw(image), index - 1

    def place(item):
        image, _, index = item
        sheet.paste(image, (index % 4 * size, index // 4 * size))

    s = size / 512
    # 1 sunset over waves
    item = tile(1)
    d = item[1]
    d.pieslice([116 * s, 90 * s, 396 * s, 370 * s], 180, 360, fill=RUST)
    for k in range(4):
        d.rectangle([100 * s, (140 + k * 24 + k * k) * s, 412 * s, (146 + k * 24 + k * k) * s], fill=(0, 0, 0, 0))
    waves(d, 256 * s, 262 * s, 330 * s, 3, TEAL, 13 * s)
    text(d, (90 * s, 365 * s, 422 * s, 425 * s), ["ILHAVERA"], IVORY)
    place(item)
    # 2 anchor
    item = tile(2)
    d = item[1]
    w = int(26 * s)
    d.ellipse([220 * s, 60 * s, 292 * s, 132 * s], outline=IVORY, width=int(18 * s))
    d.line([256 * s, 130 * s, 256 * s, 420 * s], fill=IVORY, width=w)
    d.line([176 * s, 180 * s, 336 * s, 180 * s], fill=IVORY, width=int(20 * s))
    d.arc([116 * s, 180 * s, 396 * s, 430 * s], 20, 160, fill=IVORY, width=w)
    d.polygon([(100 * s, 340 * s), (170 * s, 330 * s), (118 * s, 270 * s)], fill=IVORY)
    d.polygon([(412 * s, 340 * s), (342 * s, 330 * s), (394 * s, 270 * s)], fill=IVORY)
    place(item)
    # 3 palm on an island
    item = tile(3)
    d = item[1]
    trunk = [(250 * s + 34 * s * np.sin(t * 1.6), (400 - 230 * t) * s) for t in np.linspace(0, 1, 20)]
    d.line(trunk, fill=SAND, width=int(20 * s), joint="curve")
    top = trunk[-1]
    for a in (-2.9, -2.4, -1.9, -1.2, -0.7, -0.2, 0.35, 2.8):
        leaf(d, top[0], top[1], 150 * s, a, 10**6, TEAL)
    d.chord([110 * s, 370 * s, 402 * s, 470 * s], 180, 360, fill=SAND)
    place(item)
    # 4 compass rose
    item = tile(4)
    d = item[1]
    for k in range(8):
        a = k * np.pi / 4
        r = (190 if k % 2 == 0 else 105) * s
        for sign, colour in ((1, IVORY), (-1, RUST)):
            b = a + sign * np.pi / 8
            d.polygon([(256 * s, 256 * s), (256 * s + np.cos(a) * r, 256 * s + np.sin(a) * r), (256 * s + np.cos(b) * 52 * s, 256 * s + np.sin(b) * 52 * s)], fill=colour)
    d.ellipse([46 * s, 46 * s, 466 * s, 466 * s], outline=IVORY, width=int(8 * s))
    place(item)
    # 5..8 words
    for index, words, colour in (
        (5, ["MARÉ", "ALTA"], TEAL),
        (6, ["VILA", "CARDUME", "PESCA"], SAND),
        (7, ["21"], IVORY),
        (8, ["10"], IVORY),
    ):
        item = tile(index)
        text(item[1], (40 * s, 90 * s, 472 * s, 420 * s), words, colour, 14)
        place(item)
    # 9..16 uniforms and jobs
    for index, words, colour in (
        (9, ["GUARDA", "CIVIL"], IVORY),
        (10, ["RESGATE"], IVORY),
        (11, ["PORTO DE", "ILHAVERA"], STEEL),
        (12, ["SEGURANÇA"], IVORY),
        (13, ["OFICINA", "TAINÁ"], SAND),
        (14, ["IMPRENSA"], IVORY),
        (15, ["GRUPO DE", "OPERAÇÕES"], IVORY),
    ):
        item = tile(index)
        high = 150 if len(words) > 1 else 190
        text(item[1], (16 * s, high * s, 496 * s, (512 - high) * s), words, colour, 10)
        place(item)
    # 16 fish bones
    item = tile(16)
    d = item[1]
    d.line([120 * s, 256 * s, 390 * s, 256 * s], fill=IVORY, width=int(14 * s))
    for k in range(6):
        x = (170 + k * 36) * s
        h = (70 - k * 7) * s
        d.line([x, 256 * s - h, x + 22 * s, 256 * s, x, 256 * s + h], fill=IVORY, width=int(12 * s), joint="curve")
    d.pieslice([50 * s, 196 * s, 170 * s, 316 * s], 40, 320, fill=IVORY)
    d.polygon([(385 * s, 256 * s), (450 * s, 200 * s), (450 * s, 312 * s)], fill=IVORY)
    place(item)
    sheet = sheet.resize((cell * 4, cell * 4), Image.LANCZOS)
    sheet.save(OUT / "prints.png", optimize=True)
    print("prints.png", (OUT / "prints.png").stat().st_size // 1024, "kB")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    jersey()
    plain()
    denim()
    leather()
    canvas()
    motifs()
    print_sheet()
