"""Contact sheets of clips without the engine: python3 preview.py walk,run out.png"""

import argparse
import functools

import numpy as np
from PIL import Image, ImageDraw

import motion
import raster
import skeleton
import skin_parts


@functools.lru_cache(maxsize=2)
def mannequin(gender):
    skin = skin_parts.skin(gender)
    count = 13380
    triangles = skin.triangles
    inverse = np.linalg.inv(np.stack([skin.body.bind[n] for n in skeleton.NAMES]))
    colours = np.where(skin.fabric[:count, None] > 0.5, [[0.25, 0.3, 0.38]], [[0.8, 0.6, 0.48]])
    return skin.points[:count], skin.body.weights[:count], triangles, inverse, colours


def posed(frame, gender="male"):
    points, weights, triangles, inverse, colours = mannequin(gender)
    matrices = np.stack([frame[n] for n in skeleton.NAMES]) @ inverse
    blended = np.einsum("vb,bij->vij", weights, matrices)
    return np.einsum("vij,vj->vi", blended[:, :3, :3], points) + blended[:, :3, 3], triangles, colours


FLOOR = (
    np.array([[-1.2, 0, -1.6], [1.2, 0, -1.6], [1.2, 0, 1.6], [-1.2, 0, 1.6]], float),
    np.array([[0, 2, 1], [0, 3, 2]]),
    np.array([0.62, 0.64, 0.66]),
)


def strip(clip, count, angle, size=(230, 300), gender="male", height=0.95, reach=3.6, floor=True):
    body = motion.rig(gender)
    images = []
    spots = np.linspace(0, clip.length, count, endpoint=not clip.loop)
    for time in spots:
        frame = clip.key_at(min(time, clip.length - 1e-6)).solve(body)
        a = np.radians(angle)
        look = np.array([0.0, height, 0.0])
        eye = look + np.array([np.sin(a) * reach, 0.35, -np.cos(a) * reach])
        parts = [posed(frame, gender)]
        if floor:
            parts.append(FLOOR)
        image = raster.render(parts, eye, look, size, 34.0, 1)
        image = image if isinstance(image, Image.Image) else Image.fromarray(np.asarray(image).astype(np.uint8))
        ImageDraw.Draw(image).text((4, 4), "%s %.2f" % (clip.name, time), fill=(20, 20, 20))
        images.append(image)
    return images


def main():
    import library

    parser = argparse.ArgumentParser()
    parser.add_argument("names")
    parser.add_argument("out")
    parser.add_argument("--count", type=int, default=8)
    parser.add_argument("--angles", default="90")
    parser.add_argument("--gender", default="male")
    parser.add_argument("--columns", type=int, default=0, help="images per line, default --count")
    parser.add_argument("--size", default="230x300")
    options = parser.parse_args()
    clips = library.clips(options.gender)
    size = tuple(int(n) for n in options.size.split("x"))
    images = []
    for name in options.names.split(","):
        for angle in options.angles.split(","):
            images += strip(clips[name], options.count, float(angle), size, gender=options.gender)
    raster.sheet(images, options.columns or options.count).save(options.out)


if __name__ == "__main__":
    main()
