"""Preview renders of a finished Model (Cycles, CPU)."""

import os

import numpy as np

from . import preview, wheels
from .geo import merge

VIEWS = {
    # name: eye, target, lens (metres scaled by car length / 4.6)
    "front": ((3.1, 4.7, 1.35), (0.0, 0.25, 0.55), 52),
    "rear": ((3.3, -4.7, 1.6), (0.0, -0.2, 0.6), 52),
    "side": ((8.6, 0.0, 1.0), (0.0, 0.0, 0.66), 62),
    "nose": ((1.15, 3.9, 0.95), (0.2, 1.6, 0.6), 50),
    "stern": ((1.3, -4.0, 1.05), (0.2, -1.6, 0.65), 50),
    "inside": ((0.15, -0.75, 1.22), (-0.2, 1.0, 0.85), 20),
    "top": ((2.6, 3.4, 4.6), (0.0, 0.0, 0.5), 50),
}


def dressed(model, rim="rim_ten", tyre="tyre_comfort", width=0.215):
    pieces = [g for part, g in model.parts.items()]
    ratio = wheels.TYRES[tyre][0]
    for x, y, r in model.marks.get("wheels", []):
        if abs(x) < 0.01:
            g = merge([wheels.RIMS[rim]().scale(r * ratio, r * ratio, width),
                       wheels.tyre(*wheels.TYRES[tyre][:3], 28, True).scale(r, r, width)]).rotate("y", 90)
            pieces.append(g.move(x, y, r))
            continue
        g = merge([
            wheels.RIMS[rim]().scale(r * ratio, r * ratio, width),
            wheels.tyre(*wheels.TYRES[tyre][:3], 28, wheels.TYRES[tyre][3]).scale(r, r, width),
            wheels.brake().scale(r * ratio, r * ratio, width),
        ]).rotate("y", 90 if x >= 0 else -90)
        pieces.append(g.move(x, y, r))
    return merge(pieces)


def show(model, folder, views, colors=None, size=(800, 450), samples=14, rim=None, tyre=None):
    os.makedirs(folder, exist_ok=True)
    preview.reset()
    look = getattr(model, "look", {})
    g = dressed(model, rim or look.get("rim", "rim_ten"), tyre or look.get("tyre", "tyre_comfort"),
                look.get("tyre_w", 0.215))
    preview.add(g, colors or look.get("colors", {"paint": (0.55, 0.08, 0.06)}))
    span = max(float(np.ptp(g.v[:, 1])), float(np.ptp(g.v[:, 2])) * 1.35) / 4.6
    files = []
    for name in views:
        eye, target, lens = VIEWS[name]
        k = 1.0 if name == "inside" else span
        path = os.path.join(folder, "%s_%s.png" % (model.name, name))
        preview.shoot(path, tuple(k * e for e in eye[:2]) + (eye[2] * (0.5 + 0.5 * k),),
                      tuple(k * t for t in target[:2]) + (target[2] * (0.5 + 0.5 * k),), lens, size, samples)
        files.append(path)
    preview.sheet(files, os.path.join(folder, model.name + ".png"), 2)
    for path in files:
        os.remove(path)
