"""Writes male_motion.tres and female_motion.tres: every clip, sampled into
bone rotations (int16 quaternions) that rig/clip_library.gd unpacks."""

import argparse
import base64

import numpy as np

import library
import locomotion
import motion
import skeleton
from export_bodies import ASSETS

# Samples per second. Slow idles need few, gestures and typing some more.
SLOW, MEDIUM, FAST = 8.0, 15.0, 30.0
MEDIUM_LOOPS = {"talk", "talk_b", "sit_talk", "listen", "phone_text", "sit_phone", "typing", "cower", "dance", "cheer"}
STILL = 2e-4  # a bone that turns less than this is stored once


def rate_of(clip):
    if not clip.loop or clip.length <= 1.7:
        return FAST
    return MEDIUM if clip.name in MEDIUM_LOOPS else SLOW


def quaternions(matrices):
    """(n, 3, 3) rotations to (n, 4) xyzw."""
    m = matrices
    trace = m[:, 0, 0] + m[:, 1, 1] + m[:, 2, 2]
    options = np.stack([m[:, 0, 0], m[:, 1, 1], m[:, 2, 2], trace], axis=1)
    pick = options.argmax(axis=1)
    q = np.zeros((len(m), 4))
    for i in range(3):
        rows = np.flatnonzero(pick == i)
        j, k = (i + 1) % 3, (i + 2) % 3
        q[rows, i] = 1 - trace[rows] + 2 * m[rows, i, i]
        q[rows, j] = m[rows, j, i] + m[rows, i, j]
        q[rows, k] = m[rows, k, i] + m[rows, i, k]
        q[rows, 3] = m[rows, k, j] - m[rows, j, k]
    rows = np.flatnonzero(pick == 3)
    q[rows, 0] = m[rows, 2, 1] - m[rows, 1, 2]
    q[rows, 1] = m[rows, 0, 2] - m[rows, 2, 0]
    q[rows, 2] = m[rows, 1, 0] - m[rows, 0, 1]
    q[rows, 3] = 1 + trace[rows]
    return q / np.linalg.norm(q, axis=1, keepdims=True)


def local_tracks(clip, body, reference=None):
    """(frames, bones, 4) local rotations and (frames, 3) hip positions. All
    clips start on the same side of the sphere as the reference pose, so
    poses of different clips blend by plain weighted sums."""
    _, frames = motion.sample(clip, body, rate_of(clip))
    whole = np.stack([[frame[name] for name in skeleton.NAMES] for frame in frames])
    turns = whole[:, :, :3, :3]
    tracks = []
    for i, parent in enumerate(skeleton.PARENT):
        local = turns[:, i] if parent < 0 else np.einsum("nji,njk->nik", turns[:, parent], turns[:, i])
        q = quaternions(local)
        if reference is not None and q[0] @ reference[i] < 0:
            q = -q
        # Neighbouring samples stay on the same side, so they blend directly.
        for n in range(1, len(q)):
            if q[n] @ q[n - 1] < 0:
                q[n] = -q[n]
        tracks.append(q)
    root = whole[:, 0, :3, 3] - body.pivots["hips"]
    return np.stack(tracks, axis=1), root


def export(gender):
    body = motion.rig(gender)
    blob, table = bytearray(), {}
    clips = library.clips(gender)
    reference = local_tracks(clips["idle"], body)[0][0]
    for name, clip in clips.items():
        tracks, root = local_tracks(clip, body, reference)
        moving = np.flatnonzero(np.abs(tracks - tracks[:1]).max(axis=(0, 2)) > STILL)
        packed = np.round(tracks * 32767).astype("<i2")
        table[name] = [len(blob), len(tracks), clip.length, clip.loop, moving]
        blob += packed[0].tobytes() + packed[:, moving].tobytes() + root.astype("<f4").tobytes()
    leg = (body.thigh_length + body.shin_length) / 0.8554
    turning = ("turn_left", "turn_right")
    strides = {n: s if n in turning else s * leg for n, s in locomotion.STRIDES.items()}
    entries = []
    for name, (at, count, length, loop, moving) in table.items():
        bones = ", ".join(map(str, moving))
        entries.append('"%s": [%d, %d, %.4f, %s, PackedByteArray(%s)]' % (name, at, count, length, str(bool(loop)).lower(), bones))
    lines = [
        '[gd_resource type="Resource" script_class="ClipLibrary" load_steps=2 format=4]',
        "",
        '[ext_resource type="Script" path="res://characters/rig/clip_library.gd" id="1"]',
        "",
        "[resource]",
        'script = ExtResource("1")',
        "bones = PackedStringArray(%s)" % ", ".join('"%s"' % n for n in skeleton.NAMES),
        "table = {\n%s\n}" % ",\n".join(entries),
        "strides = {%s}" % ", ".join('"%s": %.4f' % i for i in strides.items()),
        'data = PackedByteArray("%s")' % base64.b64encode(bytes(blob)).decode(),
        "",
    ]
    path = ASSETS / f"{gender}_motion.tres"
    path.write_text("\n".join(lines))
    print(gender, len(table), "clips,", sum(t[1] for t in table.values()), "frames, %.2f MB" % (path.stat().st_size / 1e6))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("genders", nargs="*", default=["male", "female"])
    for item in parser.parse_args().genders:
        export(item)
