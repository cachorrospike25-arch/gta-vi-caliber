"""Writes game/world/assets/textures/noise.png: four tiling noises in RGBA.

R broad clouds, G fine clouds, B vertical streaks, A blue-ish white noise.
"""

import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from texlib import blur, fbm, smooth, to_bytes, white

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SIZE = 256


def spread(value):
    """Stretches a noise so that it uses the whole 0..1 range."""
    order = np.argsort(np.argsort(value, axis=None)).reshape(value.shape)
    return order / (value.size - 1)


broad = spread(fbm(4, 5, 901, size=SIZE))
fine = spread(fbm(12, 4, 902, size=SIZE))
streak = smooth(fbm(24, 3, 903, aspect=10, size=SIZE), 0.45, 0.85)
grain = white(904, SIZE)
grain = spread(grain - blur(grain, 1.2))
image = to_bytes(np.stack([broad, fine, streak, grain], -1))
Image.fromarray(image, "RGBA").save(
    os.path.join(ROOT, "game", "world", "assets", "textures", "noise.png")
)
