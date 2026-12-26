"""Periodic noise and helpers shared by the texture generators (numpy only)."""

import numpy as np

SIZE = 1024


def grid(size=SIZE):
    axis = (np.arange(size) + 0.5) / size
    return np.meshgrid(axis, axis)  # x to the right, y down, both 0..1


def _fade(t):
    return t * t * t * (t * (t * 6 - 15) + 10)


def perlin(freq_x, freq_y, seed, size=SIZE):
    """Tileable gradient noise in about -1..1 with freq cells per side."""
    rng = np.random.default_rng(seed)
    angle = rng.random((freq_y, freq_x)) * np.pi * 2
    gx, gy = np.cos(angle), np.sin(angle)
    x, y = grid(size)
    x, y = x * freq_x, y * freq_y
    xi, yi = np.floor(x).astype(int), np.floor(y).astype(int)
    xf, yf = x - xi, y - yi
    u, v = _fade(xf), _fade(yf)

    def corner(dx, dy):
        ix, iy = (xi + dx) % freq_x, (yi + dy) % freq_y
        return gx[iy, ix] * (xf - dx) + gy[iy, ix] * (yf - dy)

    top = corner(0, 0) * (1 - u) + corner(1, 0) * u
    low = corner(0, 1) * (1 - u) + corner(1, 1) * u
    return (top * (1 - v) + low * v) * 1.5


def fbm(freq, octaves, seed, gain=0.5, aspect=1.0, size=SIZE):
    """Tileable fractal noise scaled to roughly 0..1. aspect > 1 stretches in y."""
    total = np.zeros((size, size))
    amplitude, norm = 1.0, 0.0
    for octave in range(octaves):
        fx = max(1, int(round(freq * 2**octave)))
        fy = max(1, int(round(freq * 2**octave / aspect)))
        if fx > size // 2:
            break
        total += perlin(fx, fy, seed + octave * 101, size) * amplitude
        norm += amplitude
        amplitude *= gain
    return np.clip(total / norm * 0.75 + 0.5, 0, 1)


def white(seed, size=SIZE):
    return np.random.default_rng(seed).random((size, size))


def blur(image, radius):
    """Gaussian blur with wrap-around, radius in pixels."""
    if radius <= 0:
        return image
    size_y, size_x = image.shape[:2]
    fy = np.fft.fftfreq(size_y)[:, None]
    fx = np.fft.rfftfreq(size_x)[None, :]
    kernel = np.exp(-2 * (np.pi * radius) ** 2 * (fx * fx + fy * fy))
    if image.ndim == 2:
        return np.fft.irfft2(np.fft.rfft2(image) * kernel, s=image.shape)
    return np.stack([blur(image[..., c], radius) for c in range(image.shape[2])], -1)


def worley(cells, seed, size=SIZE, jitter=0.9, cells_y=None):
    """Tileable cell noise: F1, F2 (in cell units) and a random id per cell."""
    cells_y = cells_y or cells
    rng = np.random.default_rng(seed)
    px = rng.random((cells_y, cells)) * jitter + (1 - jitter) / 2
    py = rng.random((cells_y, cells)) * jitter + (1 - jitter) / 2
    ident = rng.random((cells_y, cells))
    x, y = grid(size)
    x, y = x * cells, y * cells_y
    xi, yi = np.floor(x).astype(int), np.floor(y).astype(int)
    f1 = np.full((size, size), 9.0)
    f2 = np.full((size, size), 9.0)
    who = np.zeros((size, size))
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            cx, cy = (xi + dx) % cells, (yi + dy) % cells_y
            distance = np.hypot(xi + dx + px[cy, cx] - x, yi + dy + py[cy, cx] - y)
            nearer = distance < f1
            f2 = np.where(nearer, f1, np.minimum(f2, distance))
            who = np.where(nearer, ident[cy, cx], who)
            f1 = np.where(nearer, distance, f1)
    return f1, f2, who


def bricks(columns, rows, mortar, seed, offset=0.5, size=SIZE, soft=0.05):
    """Running bond. Returns inside mask (soft), random id, local u, local v.

    mortar is the joint width as a fraction of the tile height of one row.
    """
    x, y = grid(size)
    row = np.floor(y * rows).astype(int)
    shift = (row % 2) * offset
    u = x * columns + shift
    column = np.floor(u).astype(int) % columns
    fu, fv = u - np.floor(u), y * rows - row
    rng = np.random.default_rng(seed)
    ident = rng.random((rows, columns))[row, column]
    aspect = rows / columns  # brick width in units of its height
    edge = np.minimum(np.minimum(fu, 1 - fu) * aspect, np.minimum(fv, 1 - fv))
    inside = smooth(edge, mortar * 0.5, mortar * 0.5 + soft)
    return inside, ident, fu, fv


def smooth(value, low, high):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    a, b = np.asarray(a, float), np.asarray(b, float)
    if np.ndim(t) == 2 and (a.ndim in (1, 3) or b.ndim in (1, 3)):
        t = t[..., None]
    return a * (1 - t) + b * t


def rgb(text):
    text = text.lstrip("#")
    return np.array([int(text[i : i + 2], 16) / 255 for i in (0, 2, 4)])


def solid(color, size=SIZE):
    return np.ones((size, size, 1)) * np.asarray(color, float)


def gray(value):
    return np.repeat(value[..., None], 3, axis=2)


def normal_from_height(height, strength):
    """OpenGL-style normal (x right, y up). strength ~ relief in pixels."""
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 0.5 * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 0.5 * strength
    length = np.sqrt(dx * dx + dy * dy + 1)
    return np.stack([-dx / length, dy / length], -1)


def shrink(image, factor=2):
    size_y, size_x = image.shape[0] // factor, image.shape[1] // factor
    shape = (size_y, factor, size_x, factor) + image.shape[2:]
    return image.reshape(shape).mean(axis=(1, 3))


def to_bytes(image):
    return (np.clip(image, 0, 1) * 255 + 0.5).astype(np.uint8)
