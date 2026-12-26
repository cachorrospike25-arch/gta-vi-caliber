"""Minimal binary glTF 2.0 writer: skinned meshes, morph targets, clips."""

import json
import struct

import numpy as np

FLOAT, USHORT, UINT, UBYTE = 5126, 5123, 5125, 5121


class Glb:
    def __init__(self) -> None:
        self.json = {
            "asset": {"version": "2.0", "generator": "Mare de Ferro character tools"},
            "scene": 0,
            "scenes": [{"nodes": []}],
            "nodes": [],
            "meshes": [],
            "accessors": [],
            "bufferViews": [],
            "materials": [],
        }
        self.blob = bytearray()
        self.material_index = {}
        self.skeleton_nodes = {}

    # --- low level ---------------------------------------------------------

    def accessor(self, array, kind, component=FLOAT, target=None, bounds=False, normalized=False):
        types = {FLOAT: np.float32, USHORT: np.uint16, UINT: np.uint32, UBYTE: np.uint8}
        data = np.ascontiguousarray(array, dtype=types[component])
        while len(self.blob) % 4:
            self.blob.append(0)
        view = {"buffer": 0, "byteOffset": len(self.blob), "byteLength": data.nbytes}
        if target:
            view["target"] = target
        self.blob += data.tobytes()
        self.json["bufferViews"].append(view)
        entry = {
            "bufferView": len(self.json["bufferViews"]) - 1,
            "componentType": component,
            "count": len(data),
            "type": kind,
        }
        if normalized:
            entry["normalized"] = True
        if bounds:
            flat = data.reshape(len(data), -1)
            entry["min"] = [float(x) for x in flat.min(axis=0)]
            entry["max"] = [float(x) for x in flat.max(axis=0)]
        self.json["accessors"].append(entry)
        return len(self.json["accessors"]) - 1

    def directions(self, array, coarse):
        """Unit vectors in 4 (coarse) or 8 bytes."""
        kind, top, code, stride = (np.int8, 127, 5120, 4) if coarse else (np.int16, 32767, 5122, 8)
        data = np.zeros((len(array), 4), dtype=kind)
        data[:, :3] = np.round(np.clip(array, -1, 1) * top)
        while len(self.blob) % 4:
            self.blob.append(0)
        view = {"buffer": 0, "byteOffset": len(self.blob), "byteLength": data.nbytes}
        view.update(byteStride=stride, target=34962)
        self.blob += data.tobytes()
        self.json["bufferViews"].append(view)
        entry = {"bufferView": len(self.json["bufferViews"]) - 1, "componentType": code}
        entry.update(count=len(data), type="VEC3", normalized=True)
        self.json["accessors"].append(entry)
        return len(self.json["accessors"]) - 1

    def sparse(self, array, least=2e-6):
        """VEC3 floats that are mostly zero: stores only the changed rows."""
        data = np.asarray(array, dtype=np.float32)
        moved = np.flatnonzero(np.abs(data).max(axis=1) > least)
        if len(moved) > 0.8 * len(data):
            return self.accessor(data, "VEC3", bounds=True)
        entry = {"componentType": FLOAT, "count": len(data), "type": "VEC3"}
        entry["min"] = [float(x) for x in np.minimum(data.min(axis=0), 0.0)]
        entry["max"] = [float(x) for x in np.maximum(data.max(axis=0), 0.0)]
        if len(moved):
            index = self.accessor(moved, "SCALAR", USHORT)
            values = self.accessor(data[moved], "VEC3")
            views = [self.json["accessors"].pop()["bufferView"] for _ in (values, index)]
            entry["sparse"] = {
                "count": len(moved),
                "indices": {"bufferView": views[1], "componentType": USHORT},
                "values": {"bufferView": views[0]},
            }
        self.json["accessors"].append(entry)
        return len(self.json["accessors"]) - 1

    def material(self, name):
        if name not in self.material_index:
            self.material_index[name] = len(self.json["materials"])
            self.json["materials"].append(
                {"name": name, "pbrMetallicRoughness": {"metallicFactor": 0.0, "roughnessFactor": 0.8}}
            )
        return self.material_index[name]

    def node(self, data, parent=None):
        self.json["nodes"].append(data)
        index = len(self.json["nodes"]) - 1
        if parent is None:
            self.json["scenes"][0]["nodes"].append(index)
        else:
            self.json["nodes"][parent].setdefault("children", []).append(index)
        return index

    # --- skeleton ----------------------------------------------------------

    def skeleton(self, bones, parents, rest, bind):
        """rest, bind: name -> global 4x4. Returns the skin index."""
        root = self.node({"name": "Armature"})
        for name in bones:
            parent = parents[name]
            local = rest[name] if parent is None else np.linalg.inv(rest[parent]) @ rest[name]
            data = {
                "name": name,
                "translation": [float(x) for x in local[:3, 3]],
                "rotation": quaternion(local[:3, :3]),
            }
            up = root if parent is None else self.skeleton_nodes[parent]
            self.skeleton_nodes[name] = self.node(data, up)
        inverse = np.stack([np.linalg.inv(bind[name]).T for name in bones])
        skin = {
            "name": "skin",
            "joints": [self.skeleton_nodes[name] for name in bones],
            "inverseBindMatrices": self.accessor(inverse.reshape(-1, 16), "MAT4"),
            "skeleton": self.skeleton_nodes[bones[0]],
        }
        self.json.setdefault("skins", []).append(skin)
        return len(self.json["skins"]) - 1

    # --- meshes ------------------------------------------------------------

    def mesh(self, name, surfaces, skin=None, shapes=()):
        """surfaces: list of dicts with points, normals, uvs, triangles,
        material and optional colors, uv2, weights (n, bones) and
        morphs: {shape: (points, normals)} holding absolute positions."""
        primitives = []
        for surface in surfaces:
            count = len(surface["points"])
            attributes = {
                "POSITION": self.accessor(surface["points"], "VEC3", target=34962, bounds=True),
                "NORMAL": self.directions(surface["normals"], surface.get("coarse", False)),
                "TEXCOORD_0": self.accessor(flipped(surface["uvs"]), "VEC2", target=34962),
            }
            if surface.get("tangents") is not None:
                attributes["TANGENT"] = self.accessor(surface["tangents"], "VEC4", target=34962)
            if surface.get("uv2") is not None:
                attributes["TEXCOORD_1"] = self.accessor(surface["uv2"], "VEC2", target=34962)
            if surface.get("colors") is not None:
                colours = np.clip(np.round(np.asarray(surface["colors"]) * 255), 0, 255)
                attributes["COLOR_0"] = self.accessor(
                    colours, "VEC4", UBYTE, target=34962, normalized=True
                )
            if surface.get("weights") is not None:
                joints, values = top_influences(surface["weights"])
                attributes["JOINTS_0"] = self.accessor(joints, "VEC4", UBYTE, target=34962)
                attributes["WEIGHTS_0"] = self.accessor(
                    np.round(values * 65535), "VEC4", USHORT, target=34962, normalized=True
                )
            triangles = np.asarray(surface["triangles"]).reshape(-1)
            component = USHORT if count < 65535 else UINT
            primitive = {
                "attributes": attributes,
                "indices": self.accessor(triangles, "SCALAR", component, target=34963),
                "material": self.material(surface["material"]),
            }
            targets = []
            for shape in shapes:
                points, normals = surface["morphs"].get(shape, (surface["points"], surface["normals"]))
                entry = {"POSITION": self.sparse(points - surface["points"], surface.get("least", 2e-6))}
                if not surface.get("coarse"):
                    entry["NORMAL"] = self.sparse(normals - surface["normals"])
                targets.append(entry)
            if targets:
                primitive["targets"] = targets
            primitives.append(primitive)
        mesh = {"name": name, "primitives": primitives}
        if shapes:
            mesh["extras"] = {"targetNames": list(shapes)}
            mesh["weights"] = [0.0] * len(shapes)
        self.json["meshes"].append(mesh)
        data = {"name": name, "mesh": len(self.json["meshes"]) - 1}
        if skin is not None:
            data["skin"] = skin
        return self.node(data)

    # --- animation ---------------------------------------------------------

    def animation(self, name, times, rotations, translations):
        """rotations: bone -> (n, 4) xyzw; translations: bone -> (n, 3)."""
        clock = self.accessor(np.asarray(times), "SCALAR", bounds=True)
        channels, samplers = [], []
        tracks = [("rotation", "VEC4", rotations), ("translation", "VEC3", translations)]
        for path, kind, items in tracks:
            for bone, values in items.items():
                samplers.append(
                    {"input": clock, "output": self.accessor(values, kind), "interpolation": "LINEAR"}
                )
                target = {"node": self.skeleton_nodes[bone], "path": path}
                channels.append({"sampler": len(samplers) - 1, "target": target})
        entry = {"name": name, "channels": channels, "samplers": samplers}
        self.json.setdefault("animations", []).append(entry)

    # --- output ------------------------------------------------------------

    def save(self, path):
        while len(self.blob) % 4:
            self.blob.append(0)
        self.json["buffers"] = [{"byteLength": len(self.blob)}]
        text = json.dumps(self.json, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        total = 12 + 8 + len(text) + 8 + len(self.blob)
        with open(path, "wb") as handle:
            handle.write(struct.pack("<III", 0x46546C67, 2, total))
            handle.write(struct.pack("<II", len(text), 0x4E4F534A) + text)
            handle.write(struct.pack("<II", len(self.blob), 0x004E4942) + bytes(self.blob))
        return total


def flipped(uvs):
    """Texture rows start at the top in glTF; the tools use v up."""
    result = np.array(uvs, dtype=float)
    result[:, 1] = 1.0 - result[:, 1]
    return result


def top_influences(weights, count=4):
    order = np.argsort(-weights, axis=1)[:, :count]
    values = np.take_along_axis(weights, order, axis=1)
    values = values / values.sum(axis=1, keepdims=True)
    order = np.where(values > 0, order, 0)
    return order, values


def quaternion(matrix):
    """3x3 rotation to [x, y, z, w]."""
    m = matrix
    trace = m[0, 0] + m[1, 1] + m[2, 2]
    if trace > 0:
        s = np.sqrt(trace + 1.0) * 2
        q = [(m[2, 1] - m[1, 2]) / s, (m[0, 2] - m[2, 0]) / s, (m[1, 0] - m[0, 1]) / s, 0.25 * s]
    elif m[0, 0] > m[1, 1] and m[0, 0] > m[2, 2]:
        s = np.sqrt(1.0 + m[0, 0] - m[1, 1] - m[2, 2]) * 2
        q = [0.25 * s, (m[0, 1] + m[1, 0]) / s, (m[0, 2] + m[2, 0]) / s, (m[2, 1] - m[1, 2]) / s]
    elif m[1, 1] > m[2, 2]:
        s = np.sqrt(1.0 + m[1, 1] - m[0, 0] - m[2, 2]) * 2
        q = [(m[0, 1] + m[1, 0]) / s, 0.25 * s, (m[1, 2] + m[2, 1]) / s, (m[0, 2] - m[2, 0]) / s]
    else:
        s = np.sqrt(1.0 + m[2, 2] - m[0, 0] - m[1, 1]) * 2
        q = [(m[0, 2] + m[2, 0]) / s, (m[1, 2] + m[2, 1]) / s, 0.25 * s, (m[1, 0] - m[0, 1]) / s]
    q = np.array(q)
    return [float(x) for x in q / np.linalg.norm(q)]

