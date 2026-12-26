"""Generates the vehicle models of Mare de Ferro.

  python3 tools/vehicles/build.py                 every vehicle and the wheels
  python3 tools/vehicles/build.py marujo_pipa     only these
  python3 tools/vehicles/build.py --preview DIR   also renders four views each
  python3 tools/vehicles/build.py --no-bake       skip ambient occlusion (fast)
  python3 tools/vehicles/build.py --imports       set Godot's import options

Needs Blender's Python module (bpy) and numpy. Output: game/vehicles/models.
All shapes come from this folder; no outside asset is used."""

import argparse
import importlib
import os
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "game", "vehicles", "models")
SHADERS = os.path.join(ROOT, "game", "vehicles", "materials")
MODULES = ["marujo", "sargaco", "quilha", "solene", "bigorna", "service", "motos", "boats"]
sys.path.insert(0, HERE)


def fleet():
    found = {}
    for name in MODULES:
        if os.path.exists(os.path.join(HERE, "designs", name + ".py")):
            found.update(importlib.import_module("designs." + name).FLEET)
    return found


def build_wheels():
    from kit import wheels
    from kit.assemble import Glb

    glb = Glb()
    for name, make in wheels.RIMS.items():
        glb.node(name, glb.mesh(name, turned(make())))
    for name, (ratio, grooves, blocky, round_shape) in wheels.TYRES.items():
        g = wheels.tyre(ratio, grooves, blocky, 32, round_shape)
        glb.node(name, glb.mesh(name, turned(g)))
    glb.node("brake", glb.mesh("brake", turned(wheels.brake())))
    glb.write(os.path.join(OUT, "wheels.glb"))


IMPORT_OPTIONS = {
    "meshes/ensure_tangents": "false",
    "meshes/generate_lods": "false",
    "meshes/create_shadow_meshes": "true",
    "meshes/light_baking": "0",
    "animation/import": "false",
    "import_script/path": '"res://vehicles/model/vehicle_import.gd"',
}


def patch_imports():
    """Sets the import options of models Godot has already seen once. New
    models need: godot --import, this step, godot --import again."""
    changed = 0
    for name in sorted(os.listdir(OUT)):
        if not name.endswith(".glb.import"):
            continue
        path = os.path.join(OUT, name)
        lines = open(path).read().split("\n")
        fresh = []
        for line in lines:
            key = line.split("=")[0]
            fresh.append("%s=%s" % (key, IMPORT_OPTIONS[key]) if key in IMPORT_OPTIONS else line)
        if fresh != lines:
            open(path, "w").write("\n".join(fresh))
            changed += 1
    print("import options set in %d files" % changed)


def turned(g):
    """Wheel axis from +z to +x (outside of a right-hand wheel)."""
    return g.rotate("y", 90)


def build(name, args):
    import bpy  # noqa: F401  (must load before bmesh/mathutils)
    from kit import assemble

    start = time.time()
    if name == "wheels":
        build_wheels()
        print("wheels %.0fs" % (time.time() - start), flush=True)
        return
    model = fleet()[name]()
    if not args.no_bake:
        assemble.bake_occlusion(model)
    size = assemble.export(model, os.path.join(OUT, name + ".glb"))
    counts = "%d + %s" % (model.tris(), " ".join(str(g.tris) for g in model.far))
    print("%-20s %s tris, %d KB, %.0fs" % (name, counts, size // 1024, time.time() - start), flush=True)
    if args.preview:
        from kit import showroom

        showroom.show(model, args.preview, args.views.split(","))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("names", nargs="*")
    parser.add_argument("--no-bake", action="store_true")
    parser.add_argument("--preview", default="")
    parser.add_argument("--views", default="front,rear,side,nose")
    parser.add_argument("--jobs", type=int, default=2)
    parser.add_argument("--imports", action="store_true", help="only set Godot's import options")
    args = parser.parse_args()
    if args.imports:
        patch_imports()
        return
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(SHADERS, exist_ok=True)
    from kit import palette

    palette.write_include(os.path.join(SHADERS, "palette.gdshaderinc"))
    if len(args.names) == 1:
        build(args.names[0], args)
        return
    names = args.names or ["wheels"] + list(fleet())
    # One process each keeps memory small and lets a few run side by side.
    options = [a for a in sys.argv[1:] if a not in args.names]
    running, failed = [], []
    while names or running:
        while names and len(running) < args.jobs:
            name = names.pop(0)
            running.append((name, subprocess.Popen([sys.executable, __file__, name] + options)))
        time.sleep(0.2)
        for entry in list(running):
            code = entry[1].poll()
            if code is not None:
                running.remove(entry)
                if code:
                    failed.append(entry[0])
    if failed:
        sys.exit("failed: " + ", ".join(failed))


if __name__ == "__main__":
    main()
