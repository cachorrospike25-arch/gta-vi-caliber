"""Composes and renders the original soundtrack into game/audio/music.

    python tools/environment/audio/make_music.py [name ...]

Each piece is a loop: note tails that pass the end are folded onto the start.
All melodies, chords and patterns below were written for this game.
"""

import pathlib
import sys
import zlib
from concurrent.futures import ProcessPoolExecutor

import numpy as np

import dsp
import instruments as ins
from dsp import SR, convolve, echo, highpass, lowpass, pan, room_ir

OUT = pathlib.Path(__file__).resolve().parents[3] / "game/audio/music"

CHORDS = {
    "m9": (0, 3, 7, 10, 14), "maj9": (0, 4, 7, 11, 14), "7": (0, 4, 7, 10), "m7": (0, 3, 7, 10),
    "m": (0, 3, 7, 12), "maj": (0, 4, 7, 12), "sus": (0, 5, 7, 12), "13": (0, 4, 10, 14, 21), "m6": (0, 3, 7, 9),
}


class Song:
    """A mixing desk: tracks in beats, one shared reverb, a seamless loop."""

    def __init__(self, name, bpm, bars, beats=4):
        self.rng = np.random.default_rng(zlib.crc32(name.encode()))
        self.beat = 60.0 / bpm
        self.beats = beats
        self.size = int(round(bars * beats * self.beat * SR))
        self.dry = np.zeros((self.size, 2))
        self.wet = np.zeros((self.size, 2))

    def add(self, x, beat, gain=1.0, place=0.0, send=0.2):
        x = pan(x, place) if x.ndim == 1 else x
        at = int(round(beat * self.beat * SR))
        index = (at + np.arange(len(x))) % self.size
        np.add.at(self.dry, index, x * gain)
        np.add.at(self.wet, index, x * gain * send)

    def human(self, spread=0.012):
        return self.rng.normal(0, spread)

    def finish(self, size=1.8, level=-17.0):
        x = self.dry + highpass(convolve(self.wet, room_ir(self.rng, size), wrap=True), 180)
        turns = np.concatenate([x, x])
        turns = dsp.compress(turns, -16, 2.0)
        return dsp.to_loudness(turns, level)[self.size:]


def chord(root, kind):
    return [root + step for step in CHORDS[kind]]


def menu():
    s = Song("menu", 74, 16)
    r = s.rng
    line = [(45, "m9"), (41, "maj9"), (43, "13"), (40, "m7"), (45, "m9"), (38, "m9"), (41, "maj9"), (40, "7")] * 2
    for bar, (root, kind) in enumerate(line):
        b = bar * 4
        notes = chord(root + 12, kind)
        s.add(ins.pad([n + 12 for n in notes[:4]], 4 * s.beat, 0.5, r, cutoff=1100), b, 0.38, 0, 0.4)
        s.add(ins.bass(root - 12 if root > 40 else root, 2.6 * s.beat, 0.6, r), b, 0.5)
        for i, step in enumerate((0, 2, 1, 3, 4, 2, 3, 1)):
            s.add(ins.nylon(notes[step % len(notes)] + (12 if i in (4, 6) else 0), 1.2 * s.beat, 0.5 + 0.1 * r.random(), r), b + i * 0.5 + s.human(), 0.42, -0.35, 0.35)
        if bar >= 4 and bar % 2 == 0:
            s.add(ins.surdo(r, 0.5), b, 0.4)
        if bar >= 4:
            for i in range(8):
                s.add(ins.shaker(r, 0.35 + 0.25 * (i % 2)), b + i * 0.5 + s.human(), 0.10, 0.5)
    tune = [(16, 1.5, 76), (17.5, .5, 74), (18, 2, 72), (20, 1.5, 71), (21.5, .5, 72), (22, 1, 74), (23, 1, 71), (24, 3, 69), (28, 1.5, 72), (29.5, .5, 71), (30, 2, 68),
            (32, 1.5, 76), (33.5, .5, 79), (34, 2, 81), (36, 1, 79), (37, 1, 77), (38, 1, 76), (39, 1, 72), (40, 1.5, 74), (41.5, .5, 76), (42, 2, 71), (44, 4, 71),
            (48, 1.5, 72), (49.5, .5, 71), (50, 2, 69), (52, 1, 65), (53, 1, 69), (54, 2, 77), (56, 2, 76), (58, 2, 72), (60, 4, 71)]
    s.add(ins.flute([(a * s.beat, d * s.beat * 0.95, n) for a, d, n in tune], 0.6, r), 0, 0.42, 0.2, 0.5)
    return s.finish(2.6, -18)


def explore(night=False):
    s = Song("explore_night" if night else "explore", 78 if night else 94, 16)
    r = s.rng
    line = ([(38, "m9"), (43, "13"), (36, "maj9"), (45, "7")] if not night else [(40, "m9"), (45, "13"), (43, "maj9"), (47, "m7")]) * 4
    for bar, (root, kind) in enumerate(line):
        b = bar * 4
        notes = [n + 24 for n in chord(root, kind)]
        for at, long in ((0, 1.4), (1.5, 0.4), (2.5, 1.2)) if not night else ((0, 3.4),):
            for n in notes[1:5]:
                s.add(ins.epiano(n, long * s.beat, 0.42, r), b + at + s.human(), 0.2, -0.2, 0.35)
        for at, n in ((0, root), (1.5, root + 7), (2, root), (3.5, root + 7)) if not night else ((0, root), (2.5, root + 7)):
            s.add(ins.bass(n if n > 37 else n + 12, 0.9 * s.beat, 0.65, r), b + at, 0.52)
        if bar >= 2:
            for i in range(8):
                s.add(ins.shaker(r, 0.3 + 0.3 * (i % 2)), b + i * 0.5 + (0.06 if i % 2 else 0) + s.human(), 0.12, 0.45)
            for at in (0, 1.5, 3) if bar % 2 == 0 else (1, 2.5):
                s.add(ins.rim(r, 0.5), b + at + s.human(), 0.13, 0.15)
            for at in (0, 1.5, 2, 3.5) if not night else (0, 2):
                s.add(ins.kick(r, 0.55), b + at, 0.42, 0, 0.05)
        if bar >= 8 and not night:
            for at, slap in ((0.75, 0), (1.75, .6), (2.75, 0), (3.25, 0), (3.75, .6)):
                s.add(ins.conga(r, 0.5, 240, slap), b + at + s.human(), 0.16, -0.5)
    ideas = [[(0, 74), (.75, 77), (1.5, 76), (2.5, 72)], [(0.5, 71), (1.5, 74), (3, 69)], [(0, 76), (1, 79), (1.5, 76), (2.5, 74), (3, 72)], [(1, 73), (2, 76)]]
    if night:
        ideas = [[(0, 79), (2, 78), (3, 74)], [(1, 73), (2.5, 76)], [(0, 78), (1.5, 74), (3, 71)], [(1, 74)]]
    for bar in range(4, 16):
        if bar in (6, 7):
            continue
        for at, n in ideas[bar % 4]:
            voice = ins.vibes(n, 1.6 * s.beat, 0.5, r) if night or bar >= 8 else ins.nylon(n, 1.2 * s.beat, 0.6, r)
            s.add(echo(voice, s.beat * 0.75, 0.3, 3), bar * 4 + at + s.human(), 0.3, 0.3, 0.4)
    return s.finish(1.6, -19)


def mission():
    s = Song("mission", 106, 16)
    r = s.rng
    roots = [38, 38, 34, 36] * 4
    for bar, root in enumerate(roots):
        b = bar * 4
        for i in range(8):
            s.add(ins.synth_bass(root + (12 if i in (3, 6) else 0), 0.4 * s.beat, 0.7, r, cutoff=500 + 60 * bar), b + i * 0.5, 0.42, 0, 0.05)
        if bar >= 4:
            for i in range(16):
                n = [62, 65, 69, 65, 74, 69, 65, 69][i % 8] + (root - 38 if root < 38 else 0)
                s.add(ins.spiccato(n, 0.2, 0.5 + 0.25 * (i % 4 == 0), r), b + i * 0.25, 0.34, 0.35, 0.3)
        s.add(ins.bowed(root + 24, 4 * s.beat, 0.5, r), b, 0.22, 0, 0.5)
        for at in (0, 2.5):
            s.add(ins.kick(r, 0.9), b + at, 0.55, 0, 0.08)
        s.add(ins.rim(r, 0.8), b + 1, 0.25, 0, 0.4)
        s.add(ins.snare(r, 0.6), b + 3, 0.28, 0, 0.3)
        for i in range(16):
            s.add(ins.hat(r, 0.3 + 0.3 * (i % 4 == 2)), b + i * 0.25 + s.human(0.006), 0.12, 0.4)
        if bar >= 8:
            for at in (0.75, 1.5, 2.25, 3.5):
                s.add(ins.tom(r, 0.6, 95 + 25 * (at > 2)), b + at, 0.3, -0.4, 0.3)
        if bar % 4 == 0:
            s.add(ins.boom(r, 0.8), b, 0.45)
    s.add(ins.riser(r, 4 * s.beat), 60, 0.14)
    return s.finish(1.6, -17)


def chase():
    s = Song("chase", 148, 24)
    r = s.rng
    roots = [40, 40, 43, 38, 40, 40, 36, 35] * 3
    for bar, root in enumerate(roots):
        b = bar * 4
        for i in range(8):
            s.add(ins.synth_bass(root + (12 if i % 4 == 3 else 0), 0.35 * s.beat, 0.9, r, cutoff=1400, reso=0.5), b + i * 0.5, 0.42, 0, 0.03)
        # Alfaias, agogô and snare rolls: the port's own drums, at speed.
        for at in (0, 0.75, 1.5, 2.5, 3, 3.5):
            s.add(ins.surdo(r, 0.9, 62 if at in (0, 2.5) else 78), b + at, 0.42, -0.15, 0.12)
        for i in range(16):
            s.add(ins.snare(r, 0.75 if i in (3, 6, 10, 12) else 0.25, 210, 0.07), b + i * 0.25 + s.human(0.005), 0.2, 0.2, 0.15)
        for at, high in ((0, 1), (0.5, 0), (1, 1), (1.75, 0), (2.25, 1), (3, 0), (3.5, 0)):
            s.add(ins.agogo(r, 0.5, bool(high)), b + at, 0.11, 0.55, 0.2)
        for i in range(4):
            s.add(ins.kick(r, 1.0), b + i, 0.45, 0, 0.03)
        if bar >= 8:
            for at in (0, 0.75, 1.5, 3):
                for n in (root + 12, root + 19):
                    s.add(dsp.saturate(ins.steel(n, 0.4 * s.beat, 0.9, r), 3), b + at, 0.15, -0.5, 0.15)
        if bar % 4 == 0:
            s.add(ins.crash(r, 0.8), b, 0.18, 0.3)
        if bar >= 16:
            s.add(ins.horn(root + 24, 1.4 * s.beat, 0.8, r), b, 0.3, 0.1, 0.4)
            s.add(ins.horn(root + 27, 1.4 * s.beat, 0.8, r), b + 2, 0.3, 0.1, 0.4)
    return s.finish(1.1, -15)


def radio_forro():
    s = Song("radio_forro", 112, 24)
    r = s.rng
    line = [(43, "maj"), (43, "maj"), (48, "maj"), (50, "7")] * 6
    tune = [(0, .5, 79), (.5, .5, 81), (1, .5, 83), (1.5, .5, 79), (2, 1, 86), (3, .5, 83), (3.5, .5, 81), (4, .5, 79), (4.5, .5, 77), (5, .5, 76), (5.5, .5, 77), (6, 1.5, 79),
            (8, .5, 76), (8.5, .5, 79), (9, .5, 84), (9.5, .5, 83), (10, .5, 81), (10.5, .5, 79), (11, 1, 76), (12, .5, 78), (12.5, .5, 81), (13, .5, 84), (13.5, .5, 81), (14, .5, 78), (14.5, .5, 76), (15, 1, 74)]
    for bar, (root, kind) in enumerate(line):
        b = bar * 4
        for at in (0, 1.5, 2, 3.5):
            s.add(ins.zabumba(r, 0.8), b + at, 0.45, 0, 0.08)
        for at in (1, 2.75, 3):
            s.add(ins.zabumba(r, 0.6, True), b + at, 0.2, 0.1, 0.08)
        for i in range(16):
            s.add(ins.triangle(r, 0.5, i % 4 == 2), b + i * 0.25, 0.10 if i % 4 != 2 else 0.18, 0.5, 0.15)
        for at, n in ((0, root), (1.5, root + 7), (2, root), (3, root + 4)):
            s.add(ins.bass(n - 12 if n > 47 else n, 0.8 * s.beat, 0.7, r), b + at, 0.5)
        for at in (0.5, 1.5, 2.5, 3.5):
            s.add(ins.accordion([n + 12 for n in chord(root, kind)[1:4]], 0.3 * s.beat, 0.5, r), b + at, 0.15, -0.3, 0.15)
    for turn in range(1, 6):
        for at, d, n in tune:
            voice = ins.accordion([n], d * s.beat * 0.9, 0.7, r) if turn % 2 else ins.flute([(0, d * s.beat * 0.9, n)], 0.7, r)
            s.add(voice, turn * 16 + at, 0.3, 0.15, 0.25)
    return s.finish(0.9, -16)


def radio_baile():
    s = Song("radio_baile", 124, 24)
    r = s.rng
    line = [(45, "m7"), (41, "maj9"), (48, "maj9"), (43, "13")] * 6
    for bar, (root, kind) in enumerate(line):
        b = bar * 4
        notes = [n + 12 for n in chord(root, kind)]
        if bar % 8 != 7:
            for i in range(4):
                s.add(ins.kick(r, 1.0), b + i, 0.6, 0, 0.03)
        for at in (0.75, 1.5, 2.75, 3.5):
            s.add(ins.conga(r, 0.6, 210, 0.3), b + at, 0.2, -0.4)
        for i in range(4):
            s.add(ins.hat(r, 0.6, 0.06), b + i + 0.5, 0.2, 0.3)
        s.add(ins.clap(r, 0.6), b + 1, 0.16, 0, 0.3)
        s.add(ins.clap(r, 0.6), b + 3, 0.16, 0, 0.3)
        for at in (0.5, 1.25, 2.5, 3.25):
            s.add(ins.synth_bass(root if root < 46 else root - 12, 0.5 * s.beat, 0.8, r, cutoff=800), b + at, 0.5)
        if bar >= 4:
            for i in range(16):
                if (i * 5) % 16 < 9:
                    s.add(echo(ins.pluck(notes[(i * 3) % len(notes)] + 12, 0.2, 0.6, r), s.beat * 0.75, 0.3, 2), b + i * 0.25, 0.17, 0.5 * np.sin(i), 0.3)
        s.add(ins.pad(notes[:4], 4 * s.beat, 0.4, r, cutoff=900 + 70 * (bar % 8)), b, 0.3, 0, 0.3)
    hook = [(0, .75, 76), (.75, .75, 79), (1.5, 1, 81), (3, .5, 79), (3.5, .5, 76), (4, 1.5, 77), (6, .5, 76), (6.5, 1, 72), (8, .75, 74), (8.75, .75, 76), (9.5, 2, 79), (12, 1.5, 74), (14, 1.5, 71)]
    for turn in (2, 3, 5):
        s.add(ins.lead([(a * s.beat, d * s.beat * 0.9, n) for a, d, n in hook], 0.6, r), turn * 16, 0.26, 0.1, 0.35)
    return s.finish(1.2, -15)


SONGS = {"menu": menu, "explore": explore, "explore_night": lambda: explore(True), "mission": mission, "chase": chase,
         "radio_forro": radio_forro, "radio_baile": radio_baile}


def render(name):
    x = SONGS[name]()
    if not np.all(np.isfinite(x)):
        raise ValueError(name)
    dsp.write_ogg(OUT / f"{name}.ogg", x, 4.0)
    return f"{name}: {len(x) / SR:.1f} s, peak {np.max(np.abs(x)):.2f}, {dsp.loudness(x):.1f} LUFS"


if __name__ == "__main__":
    names = sys.argv[1:] or list(SONGS)
    with ProcessPoolExecutor(3) as pool:
        for line in pool.map(render, names):
            print(line)
