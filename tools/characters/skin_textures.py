"""Paints the shared skin maps (tone comes from the shader).

head_masks  R lips, G brows, B beard, A scalp hair
head_tone   R redness, G darker or lighter pigment, B freckles, A occlusion
head_normal RG skin relief, BA wrinkles that fade in with age
body_tone   R redness, G pigment, B nails, A occlusion
skin_detail tiling pores: RG normal, B cavity
"""

import sys

import numpy as np
from PIL import Image, ImageDraw

import atlas
import bodies
import cloth
import mhdata
import raster
import skin_parts
from export_bodies import ASSETS
from regions import smoothstep

sys.path.insert(0, str(mhdata.CACHE.parent / "pylib"))
from scipy import ndimage  # noqa: E402
from scipy.spatial import cKDTree  # noqa: E402

SIZE = 1024
OUT = ASSETS / "skin"


def noise3(points, scale, seed=0):
    """Seamless noise in space, about -1..1."""
    grid = np.random.RandomState(seed).uniform(-1, 1, (32, 32, 32))
    where = (points / scale) % 32
    flat = where.reshape(-1, 3).T
    return ndimage.map_coordinates(grid, flat, order=2, mode="grid-wrap").reshape(points.shape[:-1])


def blob(points, centre, size):
    """Soft ellipsoid, 1 in the middle."""
    d = (points - np.asarray(centre)) / np.asarray(size)
    return np.exp(-(d**2).sum(axis=-1))


def occlusion(points, normals, triangles):
    """Rough ambient occlusion of every vertex from a distance grid."""
    field = cloth.Field(points, triangles, cell=0.003, band=0.03)
    total, weight = np.zeros(len(points)), 0.0
    for reach in (0.004, 0.009, 0.018, 0.028):
        distance, _ = field.query(points + normals * reach)
        total += np.clip(distance / reach, 0, 1) / reach**0.5
        weight += 1.0 / reach**0.5
    return np.clip(total / weight, 0, 1)


class Sheet:
    """Texel positions of a mesh laid out in UV space."""

    def __init__(self, mesh, points, normals, size, extra):
        self.size = size
        attributes = np.concatenate([points, normals, extra], axis=1)[mesh.source]
        image, _, ids = raster.bake_uv(size, mesh.triangles, mesh.triangles, mesh.uvs, attributes)
        self.inside = ids >= 0
        self.p, self.n, self.extra = image[..., :3], image[..., 3:6], image[..., 6:]
        self.height = np.zeros((size, size))
        rows, columns = np.nonzero(self.inside)
        self.texels = np.stack([columns, rows], axis=1)
        self.tree = cKDTree(self.p[rows, columns])

    def find(self, points):
        """Texture pixel (x, y) and distance of the closest texel."""
        gap, index = self.tree.query(points)
        return self.texels[index], gap

    def stroke_mask(self, paths, width=1, soft=0.5):
        """Anti-aliased polylines given in 3D; paths: list of (k, 3)."""
        scale = 3
        image = Image.new("L", (self.size * scale, self.size * scale), 0)
        draw = ImageDraw.Draw(image)
        for path in paths:
            pixels, gap = self.find(path)
            if gap.max() > 0.006 or np.abs(np.diff(pixels, axis=0)).max() > self.size * 0.05:
                continue
            draw.line([tuple(int(v) for v in p) for p in (pixels + 0.5) * scale], fill=255, width=width)
        image = image.resize((self.size, self.size), Image.BOX)
        return ndimage.gaussian_filter(np.asarray(image, dtype=float) / 255.0, soft)

    def normal(self, height, strength=1.0):
        """Tangent space XY of a height field in metres."""
        height = np.where(self.inside, height, 0)
        down, right = np.gradient(height)
        step_down = np.linalg.norm(np.gradient(self.p, axis=0), axis=2)
        step_right = np.linalg.norm(np.gradient(self.p, axis=1), axis=2)
        good = ndimage.binary_erosion(self.inside, iterations=2)
        x = np.where(good, -right / np.maximum(step_right, 5e-5), 0) * strength
        y = np.where(good, down / np.maximum(step_down, 5e-5), 0) * strength
        length = np.sqrt(x * x + y * y + 1)
        return np.stack([x / length, y / length], axis=-1)

    def spread(self, image):
        """Extends colours past the island borders for mipmaps."""
        good = ndimage.binary_erosion(self.inside, iterations=1)
        _, nearest = ndimage.distance_transform_edt(~good, return_indices=True)
        return image[nearest[0], nearest[1]]


def save(name, channels):
    image = np.stack(channels, axis=-1)
    data = (np.clip(image, 0, 1) * 255 + 0.5).astype(np.uint8)
    path = OUT / name
    Image.fromarray(data, "RGBA" if data.shape[-1] == 4 else "RGB").save(path, optimize=True)
    print("%s %d kB" % (name, path.stat().st_size // 1024))


class Face:
    """Landmarks of the average head."""

    def __init__(self):
        male, female = skin_parts.skin("male"), skin_parts.skin("female")
        shift = male.body.pivots["head"] - female.body.pivots["head"]
        self.points = (male.points + female.points + shift) * 0.5
        self.skin = male
        self.normals = male.normals_of(self.points)
        base = mhdata.base()
        left = self.points[np.unique(base.quads("helper-l-eye"))]
        self.eye = (left.min(axis=0) + left.max(axis=0)) * 0.5  # left eye, x < 0
        self.head = male.body.pivots["head"]


def curve(points, count):
    """Smooth resampling of a short list of 3D points."""
    points = np.asarray(points, dtype=float)
    t = np.linspace(0, len(points) - 1, count)
    index = np.clip(t.astype(int), 0, len(points) - 2)
    f = (t - index)[:, None]
    p0 = points[np.maximum(index - 1, 0)]
    p1, p2 = points[index], points[index + 1]
    p3 = points[np.minimum(index + 2, len(points) - 1)]
    return 0.5 * (
        2 * p1 + (p2 - p0) * f + (2 * p0 - 5 * p1 + 4 * p2 - p3) * f**2 + (3 * p1 - p0 - 3 * p2 + p3) * f**3
    )


def brow_strokes(face, random):
    ex, ey, ez = face.eye
    result = []
    for sign in (1, -1):
        for _ in range(420):
            t = random.beta(1.05, 1.25)
            spine = curve([(0.013, 0.0185, -0.024), (0.027, 0.0245, -0.022), (0.042, 0.0270, -0.012), (0.0565, 0.0205, 0.004)], 60)
            here = spine[int(t * 59)]
            half = 0.0052 * (1 - 0.72 * t**1.6) * (0.75 + 0.5 * min(t * 6, 1)) / 1.2
            offset = random.uniform(-1, 1)
            root = here + np.array([0, offset * half, 0])
            lean = np.radians(np.interp(t, [0, 0.2, 0.6, 1.0], [74, 42, 14, -22]) + random.normal(0, 7))
            lean -= offset * 0.30
            length = random.uniform(0.0055, 0.0095) * (1 - 0.35 * t)
            steps = np.linspace(0, 1, 5)[:, None]
            bend = np.stack([np.cos(lean - steps[:, 0] * 0.35), np.sin(lean - steps[:, 0] * 0.35), steps[:, 0] * 0], 1)
            path = root + bend * steps * length
            path = path * (1, 1, 1) + (0.0, ey, ez)
            path[:, 0] *= sign
            result.append(path)
    del ex
    return result


def wrinkles(face, sheet):
    """Height field (metres) of the lines that come with age."""
    p = sheet.p
    x, y = np.abs(p[..., 0]), p[..., 1] - face.eye[1]
    front = smoothstep(0.02, -0.03, p[..., 2] - face.head[2])
    ex = abs(face.eye[0])
    height = np.zeros_like(x)

    def crease(points, width, depth):
        nonlocal height
        path = curve([(a, b, 0) for a, b in points], 40)[:, :2]
        d = np.full(x.shape, 9.0)
        taper = np.zeros(x.shape)
        for i in range(len(path) - 1):
            a, b = path[i], path[i + 1]
            along = b - a
            t = np.clip(((x - a[0]) * along[0] + (y - a[1]) * along[1]) / (along @ along), 0, 1)
            gap = np.hypot(x - a[0] - along[0] * t, y - a[1] - along[1] * t)
            closer = gap < d
            d = np.where(closer, gap, d)
            taper = np.where(closer, np.sin(np.pi * np.clip((i + t) / (len(path) - 1), 0.03, 0.97)) ** 0.5, taper)
        groove = np.exp(-((d / width) ** 2)) - 0.45 * np.exp(-(((d - width * 2.0) / (width * 1.3)) ** 2))
        height -= depth * groove * taper * front

    for i, level in enumerate((0.040, 0.049, 0.058, 0.067)):
        wave = 0.0018 * (-1) ** i
        crease([(-0.01, level + wave), (0.02, level), (0.036, level + 0.003), (0.052, level - 0.002)], 0.0012, 0.0007)
    crease([(0.0075, 0.012), (0.0062, 0.022), (0.0085, 0.031)], 0.0012, 0.0008)
    for a, b, c in ((0.010, 0.030, 0.010), (0.002, 0.034, -0.001), (-0.006, 0.030, -0.014)):
        crease([(ex + 0.019, a * 0.5), (ex + 0.028, (a + c) * 0.4), (ex + b + 0.004, c)], 0.0010, 0.0007)
    crease([(0.0165, -0.016), (0.026, -0.0205), (0.038, -0.019), (0.047, -0.012)], 0.0013, 0.0008)
    crease([(0.018, -0.0215), (0.028, -0.028), (0.040, -0.027)], 0.0016, 0.0006)
    crease([(0.0185, -0.040), (0.0245, -0.052), (0.0300, -0.066), (0.0315, -0.074)], 0.0019, 0.0014)
    crease([(0.0290, -0.080), (0.0315, -0.092), (0.0300, -0.103)], 0.0017, 0.0010)
    crease([(-0.01, -0.0935), (0.004, -0.0935), (0.014, -0.0905)], 0.0016, 0.0007)
    lips = np.exp(-(((y + 0.0655) / 0.007) ** 2)) * smoothstep(0.028, 0.018, x)
    height -= 0.00035 * lips * np.clip(np.cos(p[..., 0] * 2 * np.pi / 0.0034), 0, 1) ** 3 * front
    neck = smoothstep(-0.115, -0.13, y) * smoothstep(-0.21, -0.19, y)
    height -= 0.0008 * neck * np.clip(np.cos((y + 0.004 * np.sin(p[..., 0] * 60)) * 2 * np.pi / 0.021), 0, 1) ** 8
    height += 0.00025 * noise3(p, 0.0035, 5) * front
    return height


def scalp_area(p, eye, fuzz=0.0):
    """1 behind the hairline, 0 on face, ears and neck."""
    x, y, back = np.abs(p[..., 0]), p[..., 1] - eye[1], p[..., 2] - eye[2]
    line = 0.073 - 0.40 * np.maximum(x - 0.030, 0) - 1.1 * np.maximum(x - 0.054, 0)
    line = np.where(back < 0.052, line, -0.012 - 0.9 * np.maximum(back - 0.085, 0))
    scalp = smoothstep(-0.004, 0.006, y - line + fuzz)
    behind_ear = smoothstep(0.080, 0.092, back) * smoothstep(-0.075, -0.060, y)
    return np.maximum(scalp * (y > -0.02), behind_ear)


def beard_area(p, eye):
    """1 on jaw, chin and upper lip; thins out toward the cheeks."""
    x, y, z = np.abs(p[..., 0]), p[..., 1] - eye[1], p[..., 2] - eye[2]
    jaw = smoothstep(-0.040, -0.062, y - 0.32 * np.maximum(x - 0.045, 0))
    jaw *= smoothstep(-0.150, -0.118, y + 0.25 * np.maximum(z - 0.03, 0))
    side = smoothstep(0.012, 0.004, np.abs(z - 0.068)) * smoothstep(0.02, 0.0, y) * smoothstep(-0.09, -0.05, y)
    area = np.maximum(jaw * smoothstep(0.092, 0.066, z), 0.85 * side * (x > 0.055))
    area *= smoothstep(0.012, 0.0165, np.hypot(x / 1.25, y + 0.0665))
    return area * (1.0 - 0.7 * blob(np.stack([x, y], -1), (0.024, -0.088), (0.007, 0.010)))


def lip_distance(x, y):
    """Metres inside the edge of the lips (measured on the average head)."""
    t = np.clip(x / 0.0246, 0, 1)
    middle = -0.0667 - 0.0018 * t**2
    bow = 0.0009 * np.exp(-(((x - 0.0062) / 0.004) ** 2)) - 0.0006 * np.exp(-((x / 0.003) ** 2))
    top = middle + 0.0082 * (1 - t**2.2) ** 0.9 + bow
    bottom = middle - 0.0106 * (1 - t**2.4) ** 0.8
    return np.minimum(np.minimum(top - y, y - bottom), 0.0246 - x)


def head_maps():
    face = Face()
    skin = face.skin
    mesh = skin.head_mesh()
    triangles = skin.triangles
    shade = occlusion(face.points, face.normals, triangles)
    sheet = Sheet(mesh, face.points, face.normals, SIZE, shade[:, None])
    p, n = sheet.p, sheet.n
    shade = sheet.extra[..., 0]
    random = np.random.RandomState(4)
    ex, ey, ez = abs(face.eye[0]), face.eye[1], face.eye[2]
    x, y, z = np.abs(p[..., 0]), p[..., 1] - ey, p[..., 2]
    # The two blank corners hold mouth cavity (dark red) and eye sockets.
    rows, columns = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    cavity = (columns < 0.075) & (rows > 0.82) & (rows < 0.87)
    lip_edge = lip_distance(x, y) + 0.0005 * noise3(p, 0.0022, 3)
    lips = smoothstep(-0.0007, 0.0009, lip_edge) * (z < ez - 0.006)
    lips = np.where(cavity, 1.0, lips)
    brows = sheet.stroke_mask(brow_strokes(face, random), 2, 0.45)
    brows = np.clip(brows * 1.5, 0, 1)
    area = np.where(cavity, 0, beard_area(p, face.eye) * (1 - lips))
    speck = noise3(p, 0.0011, 8) + 0.6 * noise3(p, 0.0007, 9)
    beard = area * np.clip(0.52 + 0.55 * speck, 0, 1)
    scalp = scalp_area(p, face.eye, 0.004 * noise3(p, 0.006, 12) + 0.002 * noise3(p, 0.002, 13))
    scalp *= smoothstep(0.35, 0.6, shade)
    strand = np.clip(0.72 + 0.5 * noise3(p * (1.0, 0.35, 1.0), 0.0012, 14), 0, 1)
    scalp = np.where(cavity, 0, scalp * strand)
    save("head_masks.png", [sheet.spread(c) for c in (lips, brows, beard, scalp)])
    spot = np.stack([x, y], axis=-1)
    red = 0.55 * blob(spot, (0.040, -0.036), (0.024, 0.020))
    red += 0.50 * blob(spot, (0.0, -0.036), (0.014, 0.013))
    red += 0.35 * blob(spot, (0.0, -0.098), (0.016, 0.012))
    red += 0.30 * np.exp(-(((np.hypot(x - ex, y * 1.5)) - 0.017) / 0.005) ** 2) * (z < ez + 0.01)
    red += 0.45 * smoothstep(0.070, 0.082, x) * (y < 0.03) * (y > -0.06)
    red += 0.12 * noise3(p, 0.014, 20) + 0.08 * noise3(p, 0.005, 21)
    red = np.where(cavity, 0.9, 0.35 + 0.55 * red)
    pigment = 0.5 + 0.10 * noise3(p, 0.020, 22) + 0.06 * noise3(p, 0.006, 23) + 0.05 * noise3(p, 0.0018, 24)
    pigment += 0.18 * blob(spot, (ex - 0.004, -0.0185), (0.014, 0.006))
    pigment += 0.10 * np.exp(-(((np.hypot((x - ex) * 0.8, y)) - 0.012) / 0.006) ** 2)
    pigment += 0.10 * blob(spot, (0.0, 0.055), (0.05, 0.02)) - 0.05 * blob(spot, (0.036, -0.03), (0.02, 0.015))
    pigment = np.where(cavity, 1.0, pigment)
    # Freckles cluster on nose and cheeks; a few moles anywhere.
    dots = np.zeros((SIZE, SIZE))
    where = np.concatenate([random.normal((0.0, -0.022), (0.036, 0.013), (700, 2)), random.uniform((-0.07, -0.1), (0.07, 0.07), (160, 2))])
    front = z < ez + 0.045
    tree = cKDTree(np.stack([p[..., 0], y], -1)[front])
    flat_rows, flat_columns = np.nonzero(front)
    _, index = tree.query(where)
    dots[flat_rows[index], flat_columns[index]] = random.uniform(0.3, 1.0, len(index))
    grown = ndimage.gaussian_filter(dots, 1.1)
    dots = np.clip(grown / 0.09, 0, 1) * sheet.inside
    dark = np.where(cavity, 0.25, shade)
    save("head_tone.png", [sheet.spread(c) for c in (red, pigment, dots, dark)])
    relief = 0.00010 * noise3(p, 0.0016, 30) + 0.00008 * noise3(p, 0.0009, 31)
    groove = np.cos((p[..., 0] + 0.0006 * noise3(p, 0.004, 32)) * 2 * np.pi / 0.0021)
    relief = relief * (1 - lips) + lips * (0.00012 * groove + 0.00006 * noise3(p, 0.001, 33))
    relief += 0.00022 * brows
    relief += 0.00030 * smoothstep(-0.001, 0.001, lip_edge) * (z < ez - 0.006)
    fine = sheet.normal(relief, 0.9)
    old = sheet.normal(ndimage.gaussian_filter(wrinkles(face, sheet), 0.7), 1.0)
    save("head_normal.png", [sheet.spread(c) * 0.5 + 0.5 for c in (fine[..., 0], fine[..., 1], old[..., 0], old[..., 1])])
    return n


def body_maps():
    skin = skin_parts.skin("male")
    base = mhdata.base()
    import meshes

    mesh = meshes.split_corners(skin.quads, skin.uv_quads, base.uvs)
    shade = occlusion(skin.points, skin.normals, skin.triangles)
    r = skin.region
    sheet = Sheet(mesh, skin.points, skin.normals, SIZE, np.stack([shade, r.arm, r.leg], axis=1))
    p, n = sheet.p, sheet.n
    shade, arm, leg = (sheet.extra[..., i] for i in range(3))
    side = np.abs(p[..., 0])
    mirrored = np.stack([-side, p[..., 1], p[..., 2]], axis=-1)
    pivots = skin.body.pivots
    red = 0.35 + 0.07 * noise3(p, 0.05, 40) + 0.05 * noise3(p, 0.012, 41)
    pigment = 0.5 + 0.08 * noise3(p, 0.06, 42) + 0.05 * noise3(p, 0.015, 43) + 0.04 * noise3(p, 0.004, 44)
    for joint, amount, size in (("forearm.L", 0.35, 0.030), ("shin.L", 0.30, 0.05)):
        spot = blob(mirrored, pivots[joint], (size,) * 3)
        red += amount * spot
        pigment += 0.5 * amount * spot
    for finger in ("index", "middle", "ring", "pinky", "thumb"):
        for joint in ("1.L", "2.L"):
            spot = blob(mirrored, pivots[finger + joint], (0.010,) * 3)
            red += 0.30 * spot
            pigment += 0.16 * spot
    # Palms and soles: pinker and lighter.
    hand = skin.body.bind["hand.L"][:3, 2]
    facing = np.where(p[..., 0:1] > 0, n * (-1, 1, 1), n) @ hand
    palm = smoothstep(0.1, 0.6, facing) * smoothstep(1.93, 2.05, arm)
    sole = smoothstep(-0.2, -0.7, n[..., 1]) * (leg > 1.7) * (p[..., 1] < 0.05)
    light = np.maximum(palm, sole)
    red += 0.22 * light
    pigment -= 0.42 * light
    nails = np.zeros((SIZE, SIZE))
    for finger in ("thumb", "index", "middle", "ring", "pinky"):
        tip, second = pivots[finger + "_tip.L"], pivots[finger + "2.L"]
        axis = (tip - second) / np.linalg.norm(tip - second)
        back = -skin.body.bind[finger + "2.L"][:3, 2]
        centre = tip - axis * 0.0045
        d = mirrored - centre
        along, off = d @ axis, d @ back
        across = np.linalg.norm(d - along[..., None] * axis - off[..., None] * back, axis=-1)
        width = 0.0062 if finger == "thumb" else 0.0048
        shape = smoothstep(width, width * 0.82, across) * smoothstep(0.0075, 0.0060, np.abs(along)) * (off > 0.0005)
        nails = np.maximum(nails, shape)
    save("body_tone.png", [sheet.spread(c) for c in (red, pigment, nails, shade)])


def detail_tile(size=512):
    """Tiling pores and fine lines."""
    random = np.random.RandomState(9)
    rows, columns = np.mgrid[0:size, 0:size]
    height = np.zeros((size, size))
    # Cellular creases: distance to the closest of many jittered points.
    count = 1500
    seeds = random.uniform(0, size, (count, 2))
    tiled = np.concatenate([seeds + (i * size, j * size) for i in (-1, 0, 1) for j in (-1, 0, 1)])
    gap, _ = cKDTree(tiled).query(np.stack([rows, columns], -1).reshape(-1, 2).astype(float), k=2)
    ridge = (gap[:, 1] - gap[:, 0]).reshape(size, size)
    height += 0.6 * np.clip(ridge / 4.0, 0, 1)
    pores = seeds[random.permutation(count)[:520]]
    tiled = np.concatenate([pores + (i * size, j * size) for i in (-1, 0, 1) for j in (-1, 0, 1)])
    gap, _ = cKDTree(tiled).query(np.stack([rows, columns], -1).reshape(-1, 2).astype(float))
    hole = np.exp(-((gap.reshape(size, size) / 2.4) ** 2))
    height -= 1.1 * hole
    height = ndimage.gaussian_filter(height, 0.8, mode="wrap")
    right = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 0.5
    down = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 0.5
    normal = np.stack([-right, down, np.full_like(right, 0.9)], axis=-1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    cavity = np.clip(0.5 + 0.35 * height, 0, 1)
    save("skin_detail.png", [normal[..., 0] * 0.5 + 0.5, normal[..., 1] * 0.5 + 0.5, cavity])


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    head_maps()
    body_maps()
    detail_tile()


__all__ = ["atlas", "bodies"]
