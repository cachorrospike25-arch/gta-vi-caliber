"""Quick Cycles renders used while designing (never shipped)."""

import math

import bpy
import numpy as np

from . import palette


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 12
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 5
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 3
    scene.view_settings.view_transform = "AgX"
    world = bpy.data.worlds.new("w")
    scene.world = world
    world.use_nodes = True
    tree = world.node_tree
    sky = tree.nodes.new("ShaderNodeTexGradient")
    coord = tree.nodes.new("ShaderNodeTexCoord")
    mapping = tree.nodes.new("ShaderNodeMapping")
    mapping.inputs["Rotation"].default_value = (0, math.radians(90), 0)
    ramp = tree.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.46
    ramp.color_ramp.elements[0].color = (0.16, 0.17, 0.18, 1)
    ramp.color_ramp.elements[1].position = 0.54
    ramp.color_ramp.elements[1].color = (0.9, 0.95, 1.0, 1)
    top = ramp.color_ramp.elements.new(0.95)
    top.color = (0.25, 0.42, 0.75, 1)
    tree.links.new(coord.outputs["Generated"], mapping.inputs["Vector"])
    tree.links.new(mapping.outputs["Vector"], sky.inputs["Vector"])
    tree.links.new(sky.outputs["Color"], ramp.inputs["Fac"])
    background = tree.nodes["Background"]
    tree.links.new(ramp.outputs["Color"], background.inputs["Color"])
    background.inputs["Strength"].default_value = 1.5
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 3.2
    sun.angle = 0.05
    node = bpy.data.objects.new("sun", sun)
    node.rotation_euler = (math.radians(48), 0, math.radians(35))
    scene.collection.objects.link(node)
    floor = bpy.data.meshes.new("floor")
    floor.from_pydata([(-60, -60, 0), (60, -60, 0), (60, 60, 0), (-60, 60, 0)], [], [(0, 1, 2, 3)])
    floor.materials.append(material("floor", (0.42, 0.42, 0.42), 0.8, 0.0))
    scene.collection.objects.link(bpy.data.objects.new("floor", floor))


_cache = {}


def material(name, color, roughness, metallic, alpha=1.0, emission=0.0, coat=0.0):
    key = (name, color, roughness, metallic, alpha)
    if key in _cache and _cache[key].name in bpy.data.materials:
        return _cache[key]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes["Principled BSDF"]
    linear = tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in color)
    shader.inputs["Base Color"].default_value = (*linear, 1)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Alpha"].default_value = alpha
    shader.inputs["Coat Weight"].default_value = coat
    if emission > 0:
        shader.inputs["Emission Color"].default_value = (*linear, 1)
        shader.inputs["Emission Strength"].default_value = emission
    _cache[key] = mat
    return mat


def add(geo, colors=None, name="geo"):
    """Adds a Geo to the scene with its palette as materials."""
    colors = colors or {}
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(geo.v.tolist(), [], geo.t.tolist())
    used = sorted(set(geo.pal[geo.t[:, 0]].tolist()))
    for index in used:
        entry = palette.ENTRIES[index]
        color = colors.get(entry[0], palette.rgb(index))
        glass = entry[0] in palette.GLASS
        alpha = {"window": 0.55, "lens": 0.18}.get(entry[0], 0.75) if glass else 1.0
        coat = 1.0 if entry[0] in palette.PAINT else 0.0
        glow = 1.2 if entry[0] in ("lamp_low", "lamp_day") else 0.0
        mesh.materials.append(material(entry[0], tuple(color), entry[1 + 1], entry[3], alpha, glow, coat))
    slot = {index: i for i, index in enumerate(used)}
    faces = geo.pal[geo.t[:, 0]]
    mesh.polygons.foreach_set("material_index", np.array([slot[i] for i in faces], dtype=np.int32))
    mesh.polygons.foreach_set("use_smooth", np.ones(len(geo.t), dtype=bool))
    mesh.normals_split_custom_set_from_vertices(geo.n.tolist())
    node = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(node)
    return node


def shoot(path, eye, target, lens=50.0, size=(640, 360), samples=12):
    scene = bpy.context.scene
    camera = scene.camera
    if camera is None:
        data = bpy.data.cameras.new("cam")
        camera = bpy.data.objects.new("cam", data)
        scene.collection.objects.link(camera)
        scene.camera = camera
    camera.data.lens = lens
    camera.data.clip_start = 0.02
    camera.data.dof.use_dof = False
    camera.location = eye
    from mathutils import Vector

    direction = Vector(target) - Vector(eye)
    camera.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.cycles.samples = samples
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def sheet(images, path, columns=2):
    """Joins PNG files into one contact sheet."""
    from PIL import Image

    tiles = [Image.open(p).convert("RGB") for p in images]
    w, h = tiles[0].size
    rows = -(-len(tiles) // columns)
    page = Image.new("RGB", (w * columns, h * rows))
    for i, tile in enumerate(tiles):
        page.paste(tile, ((i % columns) * w, (i // columns) * h))
    page.save(path)
