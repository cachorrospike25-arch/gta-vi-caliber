"""Modelling kit for small props: bevelled boxes, lathes, tubes, prisms.

Purpose: build an item from simple parts, map every part into its swatch of
         the shared atlas, darken creases per vertex and export one mesh.
Usage:   from kit import Kit; k = Kit("wrench"); k.box(...); k.export(path)
Notes:   metres. +Y is the front (the barrel), +Z is up, the origin is the
         grip. glTF turns that into Godot's -Z front, +Y up.
Authored: Claude Opus 5.6
"""

import math

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector
from mathutils.bvhtree import BVHTree

import atlas

AXES = {
    "x": Matrix.Rotation(math.radians(90), 4, "Y"),
    "y": Matrix.Rotation(math.radians(-90), 4, "X"),
    "z": Matrix.Identity(4),
}
GRAINED = ("wood", "wood_dark", "steel", "brass", "copper", "gold", "rope")


def _turn(rot):
    return Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()


class Kit:
    def __init__(self, name):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.name = name
        self.parts = []  # (bmesh, swatch, group, stretch)
        self.group = "Model"
        self.pivots = {}
        self.markers = {}
        self.base = Matrix.Identity(4)

    # --- placing ---------------------------------------------------------

    def _add(self, bm, matrix, swatch, whole=False):
        bmesh.ops.transform(bm, matrix=self.base @ matrix, verts=bm.verts)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        self.parts.append((bm, swatch, self.group, whole))
        return bm

    def under(self, group, pivot):
        """Following parts belong to a child node turning around `pivot`."""
        self.group = group
        self.pivots[group] = Vector(pivot)

    def marker(self, name, at):
        self.markers[name] = Vector(at)

    # --- solids ----------------------------------------------------------

    def box(self, size, at=(0, 0, 0), mat="steel", bevel=0.004, rot=(0, 0, 0), taper=1.0, whole=False):
        """Bevelled block. taper scales the top face; whole maps the full
        swatch onto every side (labels, tiles)."""
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        for vert in bm.verts:
            if vert.co.z > 0 and taper != 1.0:
                vert.co.x *= taper
                vert.co.y *= taper
            vert.co.x *= size[0]
            vert.co.y *= size[1]
            vert.co.z *= size[2]
        if bevel > 0:
            width = min(bevel, min(size) * 0.45)
            bmesh.ops.bevel(
                bm, geom=bm.edges[:], offset=width, segments=2, profile=0.6, affect="EDGES", clamp_overlap=True
            )
        return self._add(bm, Matrix.Translation(at) @ _turn(rot), mat, whole)

    def lathe(self, profile, at=(0, 0, 0), axis="y", mat="steel", seg=20, rot=(0, 0, 0), whole=False, smooth=1):
        """Revolves [(radius, along)...] around an axis; closes the ends.
        smooth > 1 rounds the profile into a curve."""
        bm = bmesh.new()
        if smooth > 1:
            curve = _curve([Vector((r, a, 0)) for r, a in profile], smooth, False)
            profile = [(max(p.x, 0.0), p.y) for p in curve]
        rings = []
        for radius, along in profile:
            if radius <= 1e-5:
                rings.append([bm.verts.new((0, 0, along))])
                continue
            ring = []
            for step in range(seg):
                angle = math.tau * step / seg
                ring.append(bm.verts.new((radius * math.cos(angle), radius * math.sin(angle), along)))
            rings.append(ring)
        for lower, upper in zip(rings, rings[1:]):
            for step in range(seg):
                after = (step + 1) % seg
                quad = [lower[step % len(lower)], lower[after % len(lower)]]
                quad += [upper[after % len(upper)], upper[step % len(upper)]]
                unique = list(dict.fromkeys(quad))
                if len(unique) >= 3:
                    bm.faces.new(unique)
        for ring in (rings[0], rings[-1]):
            if len(ring) > 2:
                bm.faces.new(ring)
        return self._add(bm, Matrix.Translation(at) @ _turn(rot) @ AXES[axis], mat, whole)

    def cyl(self, r, length, at=(0, 0, 0), axis="y", mat="steel", bevel=0.003, seg=20, rot=(0, 0, 0), r2=None, whole=False):
        """Cylinder or cone centred on `at`, with rounded rims."""
        far = r if r2 is None else r2
        b = min(bevel, r * 0.45, far * 0.45, length * 0.3)
        half = length * 0.5
        profile = [(r - b, -half), (r - b * 0.3, -half + b * 0.3), (r, -half + b)]
        profile += [(far, half - b), (far - b * 0.3, half - b * 0.3), (far - b, half)]
        if b <= 0:
            profile = [(r, -half), (far, half)]
        return self.lathe(profile, at, axis, mat, seg, rot, whole)

    def ring(self, r, thick, at=(0, 0, 0), axis="y", mat="brass", seg=20, rot=(0, 0, 0), arc=360, sides=8):
        """Torus, or part of one."""
        turns = max(3, int(seg * arc / 360))
        points = []
        for step in range(turns + (0 if arc >= 360 else 1)):
            angle = math.radians(arc) * step / turns
            points.append(Vector((r * math.cos(angle), r * math.sin(angle), 0)))
        matrix = Matrix.Translation(at) @ _turn(rot) @ AXES[axis]
        return self._sweep([matrix @ p for p in points], thick, mat, sides, arc >= 360)

    def tube(self, points, r, mat="rubber", sides=8, smooth=4, closed=False, taper=None):
        """Round bar through points, smoothed by a Catmull-Rom curve."""
        path = [Vector(p) for p in points]
        if smooth > 1 and len(path) > 2:
            path = _curve(path, smooth, closed)
        return self._sweep(path, r, mat, sides, closed, taper)

    def _sweep(self, path, r, mat, sides, closed, taper=None):
        bm = bmesh.new()
        rings = []
        count = len(path)
        side = None
        for index, point in enumerate(path):
            before = path[index - 1] if index > 0 or closed else point
            after = path[(index + 1) % count] if index < count - 1 or closed else point
            ahead = (after - before).normalized()
            if side is None:
                helper = Vector((0, 0, 1)) if abs(ahead.z) < 0.9 else Vector((1, 0, 0))
                side = ahead.cross(helper).normalized()
            side = (side - ahead * side.dot(ahead)).normalized()
            up = side.cross(ahead)
            share = index / max(count - 1, 1)
            width = r * (1 + (taper - 1) * share) if taper is not None else r
            ring = []
            for step in range(sides):
                angle = math.tau * step / sides
                ring.append(bm.verts.new(point + (side * math.cos(angle) + up * math.sin(angle)) * width))
            rings.append(ring)
        pairs = list(zip(rings, rings[1:] + ([rings[0]] if closed else [])))
        for lower, upper in pairs:
            offset = _best_offset(lower, upper) if closed and upper is rings[0] else 0
            for step in range(sides):
                after = (step + 1) % sides
                bm.faces.new(
                    [lower[step], lower[after], upper[(after + offset) % sides], upper[(step + offset) % sides]]
                )
        if not closed:
            bm.faces.new(rings[0])
            bm.faces.new(rings[-1])
        return self._add(bm, Matrix.Identity(4), mat)

    def ball(self, r, at=(0, 0, 0), mat="steel", scale=(1, 1, 1), rot=(0, 0, 0), detail=3, whole=False):
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=r)
        return self._add(bm, Matrix.Translation(at) @ _turn(rot) @ Matrix.Diagonal((*scale, 1)), mat, whole)

    def prism(self, outline, depth, at=(0, 0, 0), mat="steel", bevel=0.003, rot=(0, 0, 0), whole=False):
        """Extrudes a flat outline given as (y, z) along x."""
        bm = bmesh.new()
        near = [bm.verts.new((-depth * 0.5, y, z)) for y, z in outline]
        far = [bm.verts.new((depth * 0.5, y, z)) for y, z in outline]
        bm.faces.new(near)
        bm.faces.new(far[::-1])
        for index in range(len(outline)):
            after = (index + 1) % len(outline)
            bm.faces.new([near[index], far[index], far[after], near[after]])
        if bevel > 0:
            rims = [e for e in bm.edges if abs(e.verts[0].co.x - e.verts[1].co.x) < 1e-6]
            bmesh.ops.bevel(bm, geom=rims, offset=min(bevel, depth * 0.4), segments=2, profile=0.6, affect="EDGES")
        return self._add(bm, Matrix.Translation(at) @ _turn(rot), mat, whole)

    # --- finishing -------------------------------------------------------

    def _map(self, bm, swatch, whole):
        """Box projection of the part into its swatch."""
        layer = bm.loops.layers.uv.new("UVMap")
        column, row = atlas.cell_of(swatch)
        low = Vector([min(v.co[i] for v in bm.verts) for i in range(3)])
        span = Vector([max(v.co[i] for v in bm.verts) for i in range(3)]) - low
        reach = max(max(span), 0.1)
        long_axis = max(range(3), key=lambda i: span[i])
        for face in bm.faces:
            normal = face.normal
            flat = max(range(3), key=lambda i: abs(normal[i]))
            u_axis, v_axis = [i for i in range(3) if i != flat]
            if swatch in GRAINED and v_axis == long_axis:
                u_axis, v_axis = v_axis, u_axis
            for loop in face.loops:
                offset = loop.vert.co - low
                if whole:
                    u = offset[u_axis] / max(span[u_axis], 1e-5)
                    v = offset[v_axis] / max(span[v_axis], 1e-5)
                    if normal[flat] * (1 if flat != 1 else -1) < 0:
                        u = 1 - u
                else:
                    u, v = offset[u_axis] / reach, offset[v_axis] / reach
                # A margin keeps mipmaps from bleeding into the neighbour.
                u, v = 0.06 + 0.88 * u, 0.06 + 0.88 * v
                loop[layer].uv = ((column + u) / atlas.CELLS, 1 - (row + 1 - v) / atlas.CELLS)

    def build(self):
        """Turns the parts into objects, one per group, with crease shading."""
        for bm, _swatch, _group, _whole in self.parts:
            bm.normal_update()
        groups = {}
        for bm, swatch, group, whole in self.parts:
            self._map(bm, swatch, whole)
            groups.setdefault(group, []).append(bm)
        meshes = {}
        for group, parts in groups.items():
            joined = bmesh.new()
            for bm in parts:
                temporary = bpy.data.meshes.new("part")
                bm.to_mesh(temporary)
                joined.from_mesh(temporary)
                bpy.data.meshes.remove(temporary)
                bm.free()
            pivot = self.pivots.get(group, Vector())
            bmesh.ops.translate(joined, vec=-pivot, verts=joined.verts)
            meshes[group] = joined
        self._shade(meshes)
        objects = []
        root = bpy.data.objects.new(self.name, None)
        bpy.context.scene.collection.objects.link(root)
        for group, joined in meshes.items():
            mesh = bpy.data.meshes.new(group)
            joined.to_mesh(mesh)
            joined.free()
            mesh.materials.append(_material())
            mesh.shade_smooth()
            mesh.set_sharp_from_angle(angle=math.radians(38))
            thing = bpy.data.objects.new(group, mesh)
            thing.location = self.pivots.get(group, Vector())
            thing.parent = root
            bpy.context.scene.collection.objects.link(thing)
            objects.append(thing)
        for name, at in self.markers.items():
            empty = bpy.data.objects.new(name, None)
            empty.location = at
            empty.parent = root
            bpy.context.scene.collection.objects.link(empty)
        self.objects = objects
        return objects

    def _shade(self, meshes):
        """Ambient occlusion per vertex from a few dozen short rays."""
        trees = []
        size = 0.0
        for group, bm in meshes.items():
            pivot = self.pivots.get(group, Vector())
            copy = bm.copy()
            bmesh.ops.translate(copy, vec=pivot, verts=copy.verts)
            trees.append(BVHTree.FromBMesh(copy))
            size = max(size, max((v.co.length for v in copy.verts), default=0.0))
            copy.free()
        reach = min(max(size * 0.35, 0.02), 0.16)
        rays = _dome(28)
        for group, bm in meshes.items():
            pivot = self.pivots.get(group, Vector())
            layer = bm.verts.layers.float_color.new("Color")
            for vert in bm.verts:
                normal = vert.normal
                helper = Vector((0, 0, 1)) if abs(normal.z) < 0.9 else Vector((1, 0, 0))
                side = normal.cross(helper).normalized()
                up = side.cross(normal)
                start = vert.co + pivot + normal * 0.0006
                closed = 0.0
                for ray in rays:
                    ahead = side * ray.x + up * ray.y + normal * ray.z
                    for tree in trees:
                        distance = tree.ray_cast(start, ahead, reach)[3]
                        if distance is not None:
                            closed += 1.0 - distance / reach * 0.6
                            break
                open_share = 1.0 - closed / len(rays)
                level = 0.42 + 0.58 * min(max(open_share, 0.0) ** 0.8 * 1.12, 1.0)
                vert[layer] = (level, level, level, 1.0)

    def triangles(self):
        return sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in self.objects)

    def export(self, path):
        bpy.ops.export_scene.gltf(
            filepath=str(path),
            export_format="GLB",
            export_yup=True,
            export_apply=False,
            export_materials="EXPORT",
            export_image_format="NONE",
            export_vertex_color="ACTIVE",
            export_all_vertex_colors=False,
            export_animations=False,
            export_tangents=False,
            use_visible=False,
        )


def _dome(count):
    """Even directions over a hemisphere, cosine weighted."""
    points = []
    for index in range(count):
        share = (index + 0.5) / count
        radius = math.sqrt(share)
        angle = index * math.pi * (3 - math.sqrt(5))
        points.append(Vector((radius * math.cos(angle), radius * math.sin(angle), math.sqrt(1 - share))))
    return points


def _best_offset(lower, upper):
    best, chosen = 1e9, 0
    for offset in range(len(upper)):
        gap = (lower[0].co - upper[offset].co).length
        if gap < best:
            best, chosen = gap, offset
    return chosen


def _curve(path, smooth, closed):
    result = []
    count = len(path)
    spans = count if closed else count - 1
    for index in range(spans):
        p1, p2 = path[index], path[(index + 1) % count]
        p0 = path[index - 1] if index > 0 or closed else p1 * 2 - p2
        p3 = path[(index + 2) % count] if index + 2 < count or closed else p2 * 2 - p1
        for step in range(smooth):
            t = step / smooth
            result.append(
                0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t**2 + (3 * p1 - p0 - 3 * p2 + p3) * t**3)
            )
    if not closed:
        result.append(path[-1])
    return result


def _material():
    material = bpy.data.materials.get("item")
    if material is None:
        material = bpy.data.materials.new("item")
        material.use_nodes = True
    return material
