"""Detail map of a garment, drawn in metres on its flat pattern.

RG = tangent space normal (green up), B = cavity shade, A = trim mask (parts
that take the second colour). Fabric weave is added later by the shader.
"""

import sys

import numpy as np
from PIL import Image, ImageDraw

import mhdata
import raster

sys.path.insert(0, str(mhdata.CACHE.parent / "pylib"))
from scipy import ndimage  # noqa: E402


def noise(u, v, scale, seed=0):
    """Smooth random field, about -1..1, with features of size `scale`."""
    grid = np.random.RandomState(seed).uniform(-1, 1, (64, 64))
    where = np.stack([(v / scale) % 64, (u / scale) % 64])
    return ndimage.map_coordinates(grid, where.reshape(2, -1), order=2, mode="grid-wrap").reshape(u.shape)


def bump(distance, width):
    """1 on the line, 0 beyond `width` (smooth)."""
    t = np.clip(1.0 - np.abs(distance) / width, 0, 1)
    return t * t * (3 - 2 * t)


class Canvas:
    def __init__(self, garment, size=512):
        whole = garment.whole
        self.garment, self.size = garment, size
        attributes = np.concatenate([whole.uv, whole.panel[:, None], whole.points], axis=1)
        image, _, ids = raster.bake_uv(size, whole.triangles, whole.triangles, whole.sheet, attributes)
        self.inside = ids >= 0
        self.u, self.v = image[..., 0], image[..., 1]
        self.panel = np.where(self.inside, np.round(image[..., 2]).astype(int), -1)
        self.x, self.y, self.z = image[..., 3], image[..., 4], image[..., 5]
        self.pixel = garment.side / size
        self.height = np.zeros((size, size))
        self.trim = np.zeros((size, size))
        self.shade = np.ones((size, size))
        self.borders()

    def borders(self):
        """Distance in metres to seams and to open edges (by 3D position)."""
        g = self.garment
        users = {}
        for f, face in enumerate(g.surface.faces):
            for k, a in enumerate(face):
                j = (k + 1) % len(face)
                b = face[j]
                users.setdefault((min(a, b), max(a, b)), []).append((f, k, j))
        self.seam_lines, self.open_lines = [], []
        for edge, items in users.items():
            if len(items) == 2 and g.face_panel[items[0][0]] == g.face_panel[items[1][0]]:
                continue
            middle = (g.points[edge[0]] + g.points[edge[1]]) * 0.5
            for f, k, j in items:
                shift = g.shift[g.face_panel[f]]
                line = (np.stack([g.corners[f][k], g.corners[f][j]]) + shift) / g.side
                (self.open_lines if len(items) == 1 else self.seam_lines).append((line, middle))

    def distance(self, lines):
        """Metres from every texel to a set of lines, within its panel sheet."""
        image = Image.new("L", (self.size, self.size), 0)
        draw = ImageDraw.Draw(image)
        for line, _ in lines:
            points = [(p[0] * self.size, (1.0 - p[1]) * self.size) for p in line]
            draw.line(points, fill=255)
        mask = np.array(image) > 0
        if not mask.any():
            return np.full((self.size, self.size), 9.0)
        return ndimage.distance_transform_edt(~mask) * self.pixel

    def seams(self, keep=lambda p: True, depth=0.0011, stitch=0.0):
        d = self.distance([i for i in self.seam_lines if keep(i[1])])
        self.height -= depth * bump(d, 0.0045)
        if stitch:
            self.height -= stitch * bump(d - 0.006, 0.0022)
        self.shade -= 0.25 * bump(d, 0.004)

    def hem(self, where, width=0.02, trim=False, rib=0.0, depth=0.0009):
        """Stitched fold along the open edges chosen by `where(point)`."""
        d = self.distance([i for i in self.open_lines if where(i[1])])
        band = d < width
        self.height += np.where(band, 0.0006, 0.0)
        self.height -= depth * bump(d - width, 0.003)
        self.shade -= 0.18 * bump(d - width, 0.004)
        if trim:
            self.trim = np.maximum(self.trim, np.clip((width - d) / self.pixel, 0, 1))
        if rib:
            self.ribs(band, rib)

    def ribs(self, mask, pitch=0.004, depth=0.0009, down=False):
        wave = np.cos((self.v if down else self.u) * 2 * np.pi / pitch)
        self.height += np.where(mask, wave * depth, 0.0)

    def on(self, *names):
        """Texels of the named panels."""
        ids = [i for i, p in enumerate(self.garment.panels) if p.name in names]
        return np.isin(self.panel, ids)

    # --- shapes, in pattern metres --------------------------------------------

    def rectangle(self, names, centre, size, raise_by=0.0012, trim=0.0, corner=0.006, stitch=True):
        """Patch such as a pocket: raised, outlined and stitched."""
        mask = self.on(*names)
        dx = np.abs(self.u - centre[0]) - size[0] * 0.5 + corner
        dy = np.abs(self.v - centre[1]) - size[1] * 0.5 + corner
        outside = np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) + np.minimum(np.maximum(dx, dy), 0) - corner
        inner = np.clip(0.5 - outside / self.pixel, 0, 1) * mask
        self.height += raise_by * inner
        self.shade -= 0.3 * bump(outside, 0.004) * mask
        if stitch:
            self.height -= 0.0008 * bump(outside + 0.005, 0.0022) * mask
        if trim:
            self.trim = np.maximum(self.trim, inner * trim)

    def line(self, names, start, end, width=0.004, height=-0.0012, shade=0.25, trim=0.0):
        """Straight groove or ridge between two points."""
        mask = self.on(*names)
        a, b = np.asarray(start, float), np.asarray(end, float)
        d = self.segment(a, b)[0]
        self.height += height * bump(d, width) * mask
        self.shade -= shade * bump(d, width) * mask
        if trim:
            self.trim = np.maximum(self.trim, (d < width) * mask * trim)

    def segment(self, a, b, warp=0.0, seed=0):
        """(distance, position 0..1) of texels relative to a segment."""
        u, v = self.u, self.v
        if warp:
            u = u + noise(u, v, 0.05, seed) * warp
            v = v + noise(u, v, 0.05, seed + 1) * warp
        along = b - a
        t = ((u - a[0]) * along[0] + (v - a[1]) * along[1]) / max(along @ along, 1e-9)
        clamped = np.clip(t, 0, 1)
        return np.hypot(u - a[0] - along[0] * clamped, v - a[1] - along[1] * clamped), clamped

    def fold(self, names, start, end, width=0.016, height=0.0035, seed=0):
        """Soft cloth fold: a tapering, slightly wandering ridge."""
        a, b = np.asarray(start, float), np.asarray(end, float)
        d, t = self.segment(a, b, 0.008, seed)
        taper = np.sin(np.clip(t * 0.94 + 0.03, 0, 1) * np.pi) ** 0.7
        self.height += height * bump(d, width) * taper * self.on(*names)

    def drape(self, mask, direction, scale=0.05, height=0.0018, stretch=4.0, seed=0):
        """Field of long soft folds running along `direction` (degrees)."""
        a = np.radians(direction)
        along = self.u * np.cos(a) + self.v * np.sin(a)
        across = -self.u * np.sin(a) + self.v * np.cos(a)
        wave = noise(across, along / stretch, scale, seed) + 0.5 * noise(
            across, along / stretch, scale * 0.45, seed + 7
        )
        self.height += height * wave * mask

    def buttons(self, name, spots, radius=0.0055):
        for u, v in spots:
            d = np.hypot(self.u - u, self.v - v)
            mask = self.on(name)
            self.height += 0.0018 * np.clip((radius - d) / self.pixel + 0.5, 0, 1) * mask
            self.shade -= 0.35 * bump(d - radius, 0.0025) * mask
            self.trim = np.maximum(self.trim, np.clip((radius - d) / self.pixel + 0.5, 0, 1) * mask * 0.5)

    # --- output -----------------------------------------------------------------

    def image(self) -> Image.Image:
        height = ndimage.gaussian_filter(self.height, 0.6)
        down, right = np.gradient(height, self.pixel)
        # Never blend across the empty space between panels.
        edge = ndimage.binary_erosion(self.inside, iterations=1)
        right, down = right * edge, down * edge
        normal = np.stack([-right, down, np.ones_like(right)], axis=-1)
        normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
        cavity = ndimage.gaussian_filter(self.height, 0.012 / self.pixel) - self.height
        # 0.8 is neutral cloth, above it the fabric is worn lighter.
        shade = np.clip(self.shade - np.clip(cavity * 110.0, -0.05, 0.3), 0.3, 1.25) * 0.8
        result = np.concatenate(
            [normal[..., :2] * 0.5 + 0.5, shade[..., None], np.clip(self.trim, 0, 1)[..., None]], axis=-1
        )
        _, nearest = ndimage.distance_transform_edt(~edge, return_indices=True)
        result = result[nearest[0], nearest[1]]
        return Image.fromarray((np.clip(result, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")
