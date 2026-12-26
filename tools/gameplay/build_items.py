"""Builds the item models, their icons and the shared atlas.

Purpose: one command regenerates every binary of game/inventory/models,
         game/inventory/icons and game/weapons/models from code.
Usage:   python3.13 tools/gameplay/build_items.py [--atlas] [--models]
         [--icons] [--only wrench,oar] [--sheet out.png]
         (no switch: everything), then `godot --headless --path game --import`,
         then once more with --import-options and import again.
Notes:   needs bpy 5.x, numpy, Pillow. Icons are Cycles renders of the same
         models: 128 px, transparent, warm key light, teal rim, dark edge.
Authored: Claude Opus 5.6
"""

import argparse
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

sys.path.insert(0, str(Path(__file__).parent))

import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import atlas  # noqa: E402
import models_items  # noqa: E402,F401
from kit import Kit  # noqa: E402
from models_equipment import MODELS  # noqa: E402

GAME = Path(__file__).resolve().parents[2] / "game"
MODEL_DIR = GAME / "inventory/models"
ICON_DIR = GAME / "inventory/icons"
HAND_DIR = GAME / "weapons/models"
RENDER = 256
ICON = 128
EDGE = (22, 32, 41)

# Camera direction (yaw, pitch) and roll for shapes that need another angle.
VIEWS = {
    "side": (90, 12, -28),
    "front": (28, 24, 0),
    "top": (18, 62, 0),
    "upright": (62, 8, -32),
}
ICON_VIEW = {
    "wrench": "upright", "cargo_hook": "upright", "oar": "upright",
    "vagalume": "side", "maresia": "side", "tufao": "side", "correnteza": "side",
    "farol": "side", "tarrafa": "side", "enguia": "side", "flashlight": "side",
    "wreck_coin": "top", "old_tile": "top", "pocket_watch": "top", "name_list": "top",
    "ship_logbook": "top", "brandt_badge": "top", "insurance_policy": "top",
    "radio_records": "top", "radio_tape": "top", "lockpick": "top", "moqueca": "top",
    "copper_scrap": "top", "raw_pearl": "top", "crab_pastel": "top", "bottle_letter": "top",
    "photo_camera": "photo", "binoculars": "photo",
}
VIEWS["photo"] = (152, 24, 0)
VIEWS["shell"] = (74, 26, -24)
ICON_VIEW["queen_shell"] = "shell"


def paint_material(folder):
    """Blender version of the material Godot uses, for the icons."""
    material = bpy.data.materials["item"]
    tree = material.node_tree
    nodes, links = tree.nodes, tree.links
    shader = nodes["Principled BSDF"]

    def image(name, data):
        node = nodes.new("ShaderNodeTexImage")
        node.image = bpy.data.images.load(str(folder / f"item_{name}.png"))
        if data:
            node.image.colorspace_settings.name = "Non-Color"
        return node

    colour = nodes.new("ShaderNodeVertexColor")
    colour.layer_name = "Color"
    mix = nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs["Factor"].default_value = 1.0
    links.new(image("albedo", False).outputs["Color"], mix.inputs["A"])
    links.new(colour.outputs["Color"], mix.inputs["B"])
    links.new(mix.outputs["Result"], shader.inputs["Base Color"])
    split = nodes.new("ShaderNodeSeparateColor")
    links.new(image("orm", True).outputs["Color"], split.inputs["Color"])
    links.new(split.outputs["Green"], shader.inputs["Roughness"])
    links.new(split.outputs["Blue"], shader.inputs["Metallic"])
    links.new(image("glow", False).outputs["Color"], shader.inputs["Emission Color"])
    shader.inputs["Emission Strength"].default_value = 1.6


def light(kind, at, energy, colour, size):
    lamp = bpy.data.lights.new(kind, "AREA")
    lamp.energy = energy
    lamp.color = colour
    lamp.size = size
    thing = bpy.data.objects.new(kind, lamp)
    thing.location = at
    thing.rotation_euler = (-Vector(at)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(thing)
    return thing


def render_icon(kit, view, target):
    """Orthographic render framed on the model, then the dark edge."""
    scene = bpy.context.scene
    yaw, pitch, roll = VIEWS[view]
    turn = Matrix.Rotation(math.radians(yaw), 3, "Z") @ Matrix.Rotation(math.radians(90 - pitch), 3, "X")
    turn = turn @ Matrix.Rotation(math.radians(roll), 3, "Z")
    points = [thing.matrix_world @ v.co for thing in kit.objects for v in thing.data.vertices]
    local = [turn.inverted() @ p for p in points]
    low = Vector([min(p[i] for p in local) for i in range(3)])
    high = Vector([max(p[i] for p in local) for i in range(3)])
    size = max(high.x - low.x, high.y - low.y)
    # Same picture for a coin and an oar: everything scaled to one metre.
    centre = turn @ ((low + high) * 0.5)
    for thing in scene.collection.objects:
        if thing.parent is None and thing.name == kit.name:
            thing.matrix_world = Matrix.Scale(1.0 / size, 4) @ Matrix.Translation(-centre)
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = 1.14
    camera.matrix_world = Matrix.Translation(turn @ Vector((0, 0, 4))) @ turn.to_4x4()
    scene.collection.objects.link(camera)
    scene.camera = camera
    for kind, at, energy, colour, extent in (
        ("Key", (-1.6, 1.9, 2.2), 95, (1.0, 0.93, 0.82), 1.4),
        ("Fill", (2.2, -0.4, 2.0), 26, (0.82, 0.92, 1.0), 2.4),
        ("Rim", (1.4, 1.2, -2.0), 85, (0.45, 0.95, 0.9), 1.4),
    ):
        light(kind, turn @ Vector(at), energy, colour, extent)
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.42, 0.47, 0.5, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 1.15
    scene.world = world
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 40
    scene.cycles.use_denoising = False
    scene.cycles.max_bounces = 4
    scene.render.resolution_x = scene.render.resolution_y = RENDER
    scene.render.film_transparent = True
    scene.view_settings.view_transform = "Standard"
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.filepath = str(target)
    bpy.ops.render.render(write_still=True)
    finish(target)


def finish(path):
    """Shrinks and puts a dark edge and a soft shadow behind the object."""
    picture = Image.open(path).convert("RGBA")
    alpha = picture.getchannel("A")
    edge = alpha.filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.GaussianBlur(0.9))
    shadow = alpha.filter(ImageFilter.GaussianBlur(5))
    shadow = Image.fromarray((np.roll(np.asarray(shadow), 5, 0) * 0.45).astype(np.uint8))
    canvas = Image.new("RGBA", picture.size, (0, 0, 0, 0))
    canvas = Image.alpha_composite(canvas, _tinted(shadow, (8, 14, 18)))
    canvas = Image.alpha_composite(canvas, _tinted(edge, EDGE))
    canvas = Image.alpha_composite(canvas, picture)
    canvas.resize((ICON, ICON), Image.Resampling.LANCZOS).save(path, optimize=True)


def _tinted(alpha, colour):
    layer = Image.new("RGBA", alpha.size, (*colour, 0))
    layer.putalpha(alpha)
    return layer


def sheet(names, target):
    """Contact sheet: icons on a dark and a light ground."""
    columns = 10
    rows = math.ceil(len(names) / columns)
    page = Image.new("RGB", (columns * ICON, rows * ICON), (43, 58, 70))
    for index, name in enumerate(names):
        picture = Image.open(ICON_DIR / f"{name}.png")
        x, y = index % columns * ICON, index // columns * ICON
        if index % 2:
            page.paste((243, 237, 224), (x, y, x + ICON, y + ICON))
        page.paste(picture, (x, y), picture)
    page.save(target)


def set_import_options():
    """Mipmaps for everything drawn small; the atlas is GPU compressed."""
    wanted = {"mipmaps/generate": "true", "detect_3d/compress_to": "0"}
    packed = {**wanted, "compress/mode": "2", "compress/high_quality": "true"}
    for path in [*MODEL_DIR.glob("*.png.import"), *ICON_DIR.glob("*.png.import")]:
        options = packed if path.parent == MODEL_DIR else wanted
        lines = []
        for line in path.read_text(encoding="utf-8").splitlines():
            key = line.split("=")[0]
            lines.append(f"{key}={options[key]}" if key in options else line)
        path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    for switch in ("atlas", "models", "icons"):
        parser.add_argument(f"--{switch}", action="store_true")
    parser.add_argument("--import-options", action="store_true")
    parser.add_argument("--only", default="")
    parser.add_argument("--sheet", default="")
    options = parser.parse_args()
    if options.import_options:
        set_import_options()
        return
    everything = not (options.atlas or options.models or options.icons or options.sheet)
    names = options.only.split(",") if options.only else list(MODELS)
    for folder in (MODEL_DIR, ICON_DIR, HAND_DIR):
        folder.mkdir(parents=True, exist_ok=True)
    if options.atlas or everything:
        atlas.write(MODEL_DIR)
    total = 0
    if options.models or options.icons or everything:
        for name in names:
            kit = Kit(name)
            MODELS[name](kit)
            kit.build()
            total += kit.triangles()
            if options.models or everything:
                kit.export((HAND_DIR if name == "hand" else MODEL_DIR) / f"{name}.glb")
            if (options.icons or everything) and name != "hand" and not name.startswith("box_"):
                paint_material(MODEL_DIR)
                render_icon(kit, ICON_VIEW.get(name, "front"), ICON_DIR / f"{name}.png")
            print(f"{name}: {kit.triangles()} triangles", flush=True)
        print(f"{len(names)} models, {total} triangles")
    if options.sheet:
        sheet([n for n in names if n != "hand" and not n.startswith("box_")], options.sheet)


if __name__ == "__main__":
    main()
