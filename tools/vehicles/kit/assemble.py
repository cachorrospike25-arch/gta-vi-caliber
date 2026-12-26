"""Finishes a Car: panels, glass, lamps, wells, distant models, ambient
occlusion, and writes everything as one GLB."""

import json
import struct
from collections import defaultdict

import numpy as np

from . import palette, panels
from .cabin import lining
from .car import mirror_parts
from .geo import Geo, merge
from .wheels import cheap_wheel

# How region and detail looks read from far away.
FAR_LOOK = {
    "window": "glass_far",
    "head": "far_front",
    "tail": "far_rear",
    "fog": "far_front",
    "grille": "plastic",
    "lamp_day": "far_front",
    "lamp_low": "far_front",
    "lamp_tail": "far_rear",
    "lamp_brake": "far_rear",
}


class Model:
    """Finished vehicle in modelling space (x right, y forward, z up)."""

    def __init__(self, name):
        self.name = name
        self.parts = {}
        self.pivots = defaultdict(lambda: (0.0, 0.0, 0.0))
        self.tilts = {}
        self.marks = {}
        self.far = []

    def tris(self):
        return sum(g.tris for g in self.parts.values())


def wells(car, depth=0.34, look="under"):
    """Inner wheel housings."""
    b = car.b
    t = np.radians(np.linspace(-24, 204, 17))
    for axle in b.axles:
        r = b.arch_r + 0.012
        y, z = axle + r * np.cos(t), b.arch_z + r * np.sin(t)
        # Stop at the underside, so the housing does not hang below it.
        z = np.maximum(z, b.floor(b.s(y)) + 0.012)
        # The real outer surface, so the housing never pokes through a wing.
        out = car.ch.point("side", np.stack([y, z], axis=1))[:, 0]
        good = ~np.isnan(out)
        out = np.interp(np.arange(len(out)), np.where(good)[0], out[good]) - 0.02
        inner = np.full_like(out, b.side(np.array(axle), np.array(b.arch_z)) - depth)
        v = [(o, yy, zz) for o, yy, zz in zip(out, y, z)]
        v += [(i, yy, zz) for i, yy, zz in zip(inner, y, z)]
        n = len(t)
        f = [(i, i + 1, n + i + 1, n + i) for i in range(n - 1)]
        f.append(tuple(range(n, 2 * n)))
        from .geo import shaded

        g = shaded(v, f, look, 50)
        center = np.array([inner[0] + depth * 0.5, axle, b.arch_z])
        mid = g.v[g.t].mean(axis=1)
        wrong = ((center - mid) * g.n[g.t[:, 0]]).sum(axis=1) < 0
        if wrong.mean() > 0.5:
            g = g.flipped()
        car.add(g)


def finish(car, name, inner_look="lining", wheel_x=None, far_extra=(), detail=1.0):
    """Runs the queued builders and returns a Model."""
    car.cut_skin()
    for part, pieces in car.panels(detail).items():
        car.half_parts[part] += pieces
    for part, pieces in car.glass().items():
        for g in pieces:
            car.add(g, part)
    for build in car.later:
        build()
    wells(car)
    if inner_look:
        lining(car, inner_look)
    model = Model(name)
    model.parts = _join(mirror_parts(car.half_parts, car.whole_parts))
    for part, at in car.hinges.items():
        if part.startswith("door_"):
            model.pivots[part + "r"] = at
            model.pivots[part + "l"] = (-at[0], at[1], at[2])
        else:
            model.pivots[part] = at
    b = car.b
    wheel_x = wheel_x or [b.half - 0.125, b.half - 0.125]
    model.marks = dict(car.marks)
    model.marks["wheels"] = [
        (side * x, y, b.wheel_r) for x, y in zip(wheel_x, b.axles) for side in (-1, 1)
    ]
    model.far = [far_model(car, 1, wheel_x, far_extra), far_model(car, 2, wheel_x, far_extra)]
    return model


def _join(parts):
    """Parts whose name starts with "_" are only separate outlines."""
    out = defaultdict(list)
    for part, g in parts.items():
        out["body" if part.startswith("_") else part].append(g)
    return {part: merge(pieces) for part, pieces in out.items() if sum(p.tris for p in pieces)}


def far_model(car, level, wheel_x, extra=()):
    """Single merged mesh: level 1 mid distance, level 2 far."""
    density = 95.0 if level == 1 else 17.0
    least = 14 if level == 1 else 5
    pieces = []
    groups = defaultdict(list)
    for (_part, look), patch in car.raw.items():
        if look in ("hole", "bed", "open"):
            continue
        groups[FAR_LOOK.get(look, look)].append(patch)
    for look, patches in groups.items():
        # One welded surface per look keeps far models free of cracks.
        base, vs, ts = 0, [], []
        for v, t in patches:
            vs.append(v)
            ts.append(t + base)
            base += len(v)
        v, t = weld(np.concatenate(vs), np.concatenate(ts))
        if look == "paint":
            keep = car.b.f is not None
            down = v[t].mean(axis=1)[:, 2] < car.b.floor(0.5) + 0.012
            t = t[~down] if keep else t
        area = panels.area_of(v, t)
        if area < 0.004 * level:
            continue
        dv, dt = panels.decimate(v, t, int(max(area * density, least)))
        pieces.append(panels.skin_geo(car.b.f, dv, dt, look))
    half = merge(pieces)
    out = [half, half.mirrored()]
    b = car.b
    for x, y in zip(wheel_x, b.axles):
        w = far_wheel(level, b.wheel_r, car.b.p.get("tyre_w", 0.215))
        right = w.move(x, y, b.wheel_r)
        out += [right, right.mirrored()]
    for g in extra:
        out.append(g if level == 1 else simplified(g, 0.3))
    # Dark floor so nothing shows through the arches.
    from .geo import box

    out.append(box((b.width * 0.62, b.length * 0.86, 0.02), (0, 0, float(b.floor(0.5)) + 0.02), "under"))
    out.append(box((b.width * 0.9, 0.62 * (b.axles[0] - b.axles[1]), 0.02),
                   (0, (b.axles[0] + b.axles[1]) * 0.5, float(b.floor(0.5)) + 0.03), "under"))
    return merge(out)


def far_wheel(level, radius, width):
    if level == 1:
        g = cheap_wheel(14)
    else:
        from .geo import lathe

        g = lathe([(1.0, -0.45), (1.0, 0.45), (0.62, 0.42), (0.0, 0.34)], 8, "tyre", 60, cap=False)
        outer = np.hypot(g.v[g.t][..., 0], g.v[g.t][..., 1]).max(axis=1) < 0.7
        rim = Geo(g.v.copy(), g.n.copy(), None, "rim", g.t[outer])
        g.t = g.t[~outer]
        g = merge([g, rim])
    return g.scale(radius, radius, width).rotate("y", 90)


def simplified(g, ratio):
    """Decimates loose geometry, keeping one look per piece."""
    out = []
    for index in sorted(set(g.pal[g.t[:, 0]].tolist())):
        t = g.t[g.pal[g.t[:, 0]] == index]
        used, inverse = np.unique(t, return_inverse=True)
        v, t = weld(g.v[used], inverse.reshape(-1, 3))
        v, t = panels.decimate(v, t, max(int(len(t) * ratio), 12))
        from .geo import shaded

        out.append(shaded(v, t, int(index), 45))
    return merge(out)


def weld(v, t, step=1e-4):
    key = np.round(v / step).astype(np.int64)
    _, first, index = np.unique(key, axis=0, return_index=True, return_inverse=True)
    t = index.ravel()[t]
    ok = (t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])
    return v[first], t[ok]


# --- ambient occlusion --------------------------------------------------------------


def bake_occlusion(model, rays=22, reach=1.1, ground=0.0):
    """Stores hemisphere visibility per vertex (glass does not block)."""
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree

    solid = []
    for g in model.parts.values():
        names = np.array([palette.surface_of(i) == "glass" for i in range(len(palette.ENTRIES))])
        solid.append((g.v, g.t[~names[g.pal[g.t[:, 0]]]]))
    base, vs, ts = 0, [], []
    for v, t in solid:
        vs.append(v)
        ts.append(t + base)
        base += len(v)
    v, t = np.concatenate(vs), np.concatenate(ts)
    if ground is not None:
        low, high = v.min(axis=0) - 2.0, v.max(axis=0) + 2.0
        plate = np.array([(low[0], low[1], ground), (high[0], low[1], ground), (high[0], high[1], ground),
                          (low[0], high[1], ground)])
        t = np.concatenate([t, np.array([[0, 1, 2], [0, 2, 3]]) + len(v)])
        v = np.concatenate([v, plate])
    tree = BVHTree.FromPolygons([tuple(p) for p in v], [tuple(int(i) for i in f) for f in t])
    golden = np.pi * (3 - np.sqrt(5))
    k = np.arange(rays) + 0.5
    up = np.sqrt(1 - k / rays)
    out = np.sqrt(k / rays)
    local = np.stack([out * np.cos(golden * k), out * np.sin(golden * k), up], axis=1)
    cast = tree.ray_cast
    for g in list(model.parts.values()) + model.far:
        n = g.n
        ref = np.where(np.abs(n[:, 2:3]) < 0.9, [[0.0, 0.0, 1.0]], [[1.0, 0.0, 0.0]])
        a = np.cross(ref, n)
        a /= np.maximum(np.linalg.norm(a, axis=1, keepdims=True), 1e-9)
        b = np.cross(n, a)
        start = g.v + n * 0.006
        # Many vertices share place and normal with a neighbour: cast once.
        key = np.round(np.concatenate([g.v * 400, n * 12], axis=1)).astype(np.int64)
        _, first, index = np.unique(key, axis=0, return_index=True, return_inverse=True)
        value = np.zeros(len(first))
        for row, i in enumerate(first):
            origin = Vector(start[i])
            frame = local @ np.stack([a[i], b[i], n[i]])
            seen = 0.0
            for d in frame.tolist():
                hit = cast(origin, d, reach)[3]
                seen += 1.0 if hit is None else min(hit / reach, 1.0) ** 0.7
            value[row] = seen / rays
        g.ao = value[index.ravel()]


# --- GLB --------------------------------------------------------------------------------


class Glb:
    """Minimal glTF 2.0 writer with compact vertex attributes."""

    def __init__(self):
        self.blob = bytearray()
        self.views, self.accessors, self.meshes, self.nodes = [], [], [], []
        self.materials = ["paint", "glass", "trim"]

    def _accessor(self, array, component, kind, target, normalized=False, bounds=False):
        while len(self.blob) % 4:
            self.blob.append(0)
        raw = array.tobytes()
        view = {"buffer": 0, "byteOffset": len(self.blob), "byteLength": len(raw), "target": target}
        if target == 34962:
            view["byteStride"] = len(raw) // len(array)
        self.views.append(view)
        self.blob += raw
        entry = {"bufferView": len(self.views) - 1, "componentType": component, "count": len(array), "type": kind}
        if kind == "SCALAR":
            entry["count"] = array.size
        if normalized:
            entry["normalized"] = True
        if bounds:
            entry["min"] = [float(x) for x in array.min(axis=0)]
            entry["max"] = [float(x) for x in array.max(axis=0)]
        self.accessors.append(entry)
        return len(self.accessors) - 1

    def mesh(self, name, geo, origin=(0, 0, 0), basis=None):
        """geo in modelling space; origin/basis: the node's own frame."""
        v = geo.v - np.asarray(origin)
        n = geo.n
        if basis is not None:
            v, n = v @ basis, n @ basis
        surface = np.array([self.materials.index(palette.surface_of(i)) for i in range(len(palette.ENTRIES))])
        kind = surface[geo.pal[geo.t[:, 0]]]
        primitives = []
        for index, material in enumerate(self.materials):
            t = geo.t[kind == index]
            if len(t) == 0:
                continue
            used, inverse = np.unique(t, return_inverse=True)
            inverse = inverse.reshape(-1, 3)
            p = to_godot(v[used]).astype(np.float32)
            q = to_godot(n[used])
            q = q / np.maximum(np.linalg.norm(q, axis=1, keepdims=True), 1e-9)
            packed = np.zeros((len(used), 4), dtype=np.int8)
            packed[:, :3] = np.round(q * 127)
            uv = np.clip(geo.uv[used] / 8.0 + 0.5, 0, 1)
            uv2 = np.stack([(geo.pal[used] + 0.5) / 64.0, np.clip(geo.w[used], 0, 1)], axis=1)
            color = np.zeros((len(used), 4), dtype=np.uint8)
            color[:, 0] = color[:, 1] = color[:, 2] = np.round(np.clip(geo.ao[used], 0, 1) * 255)
            color[:, 3] = 255
            big = len(used) > 65535
            primitives.append(
                {
                    "attributes": {
                        "POSITION": self._accessor(p, 5126, "VEC3", 34962, bounds=True),
                        "NORMAL": self._accessor(packed, 5120, "VEC3", 34962, True),
                        "TEXCOORD_0": self._accessor(np.round(uv * 65535).astype(np.uint16), 5123, "VEC2", 34962, True),
                        "TEXCOORD_1": self._accessor(np.round(uv2 * 65535).astype(np.uint16), 5123, "VEC2", 34962, True),
                        "COLOR_0": self._accessor(color, 5121, "VEC4", 34962, True),
                    },
                    "indices": self._accessor(
                        inverse.astype(np.uint32 if big else np.uint16), 5125 if big else 5123, "SCALAR", 34963
                    ),
                    "material": index,
                }
            )
        self.meshes.append({"name": name, "primitives": primitives})
        return len(self.meshes) - 1

    def node(self, name, mesh=None, origin=(0, 0, 0), basis=None, scale=None, extras=None):
        entry = {"name": name}
        if mesh is not None:
            entry["mesh"] = mesh
        o = to_godot(np.array([origin], dtype=float))[0]
        entry["translation"] = [float(x) for x in o]
        if basis is not None:
            entry["rotation"] = [float(x) for x in quaternion(basis)]
        if scale is not None:
            entry["scale"] = [float(x) for x in scale]
        if extras:
            entry["extras"] = extras
        self.nodes.append(entry)

    def write(self, path):
        while len(self.blob) % 4:
            self.blob.append(0)
        document = {
            "asset": {"version": "2.0", "generator": "mare-de-ferro tools/vehicles"},
            "extensionsUsed": ["KHR_mesh_quantization"],
            "scene": 0,
            "scenes": [{"nodes": list(range(len(self.nodes)))}],
            "nodes": self.nodes,
            "meshes": self.meshes,
            "materials": [{"name": m, "pbrMetallicRoughness": {}} for m in self.materials],
            "accessors": self.accessors,
            "bufferViews": self.views,
            "buffers": [{"byteLength": len(self.blob)}],
        }
        text = json.dumps(document, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        with open(path, "wb") as handle:
            handle.write(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(self.blob)))
            handle.write(struct.pack("<I4s", len(text), b"JSON") + text)
            handle.write(struct.pack("<I4s", len(self.blob), b"BIN\0") + bytes(self.blob))


def to_godot(p):
    """(x right, y forward, z up) -> (x right, y up, z back)."""
    return np.stack([p[:, 0], p[:, 2], -p[:, 1]], axis=1)


def quaternion(basis):
    """Modelling-space rotation matrix -> glTF quaternion."""
    c = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], dtype=float)
    m = c @ np.asarray(basis, dtype=float) @ c.T
    w = np.sqrt(max(0.0, 1 + m[0, 0] + m[1, 1] + m[2, 2])) / 2
    x = np.copysign(np.sqrt(max(0.0, 1 + m[0, 0] - m[1, 1] - m[2, 2])) / 2, m[2, 1] - m[1, 2])
    y = np.copysign(np.sqrt(max(0.0, 1 - m[0, 0] + m[1, 1] - m[2, 2])) / 2, m[0, 2] - m[2, 0])
    z = np.copysign(np.sqrt(max(0.0, 1 - m[0, 0] - m[1, 1] + m[2, 2])) / 2, m[1, 0] - m[0, 1])
    q = np.array([x, y, z, w])
    return q / np.linalg.norm(q)


def export(model, path):
    """One node per moving part, `far_1`/`far_2`, and a marker node per spot
    (names are read by game/vehicles/model/vehicle_model.gd)."""
    glb = Glb()
    for part, g in model.parts.items():
        at = model.pivots[part]
        tilt = model.tilts.get(part)
        glb.node(part, glb.mesh(part, g, at, tilt), at, tilt)
    for i, g in enumerate(model.far):
        glb.node("far_%d" % (i + 1), glb.mesh("far_%d" % (i + 1), g))
    for key, value in model.marks.items():
        spots = value if isinstance(value, list) else [value]
        for i, spot in enumerate(spots):
            label = "m_%s_%d" % (key, i)
            if isinstance(spot, dict):
                glb.node(label, None, spot["at"], spot.get("basis"), spot.get("scale"))
            else:
                glb.node(label, None, spot)
    glb.write(path)
    return len(glb.blob)
