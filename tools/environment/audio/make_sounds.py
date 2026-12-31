"""Synthesises every sound effect of the game into game/audio/sfx.

    python tools/environment/audio/make_sounds.py [id prefix ...]

One-shots become <id>_<n>.wav (mono), loops <id>.wav with a loop chunk.
Everything is computed here: no recordings, no third-party samples.
"""

import pathlib
import sys
import zlib
from concurrent.futures import ProcessPoolExecutor

import numpy as np

import dsp
import instruments as ins
from dsp import SR, band_noise, bandpass, colored, convolve, decay_env, fade, grains, highpass, lowpass
from dsp import mix, modal, moving_filter, peak, periodic, room_ir, saturate, saw, seconds, sine, slow_noise, times, white

OUT = pathlib.Path(__file__).resolve().parents[3] / "game/audio/sfx"


def noise_hit(rng, length, tau, low, high, attack=0.001):
    n = seconds(length)
    return bandpass(white(rng, n) * 2.5, low, high) * decay_env(n, attack, tau)


def thump(length, start, end, tau, drop=0.03):
    n = seconds(length)
    return sine(end + (start - end) * np.exp(-times(n) / drop), n) * decay_env(n, 0.001, tau)


def room(rng, x, size=0.5, amount=0.25):
    wet = convolve(x, room_ir(rng, size)).mean(axis=1)
    out = wet * amount
    out[:len(x)] += x
    return out


def tone(notes, step=0.07, tau=0.18, shape=(1.0, 0.25, 0.08), at=None):
    parts = []
    for i, note in enumerate(notes):
        f = dsp.midi(note)
        n = seconds(tau * 6)
        parts.append((modal(n, [f, f * 2, f * 3.01], [tau, tau * 0.6, tau * 0.35], shape, attack=0.003),
                      step * i if at is None else at[i]))
    return mix(*parts)


# --- interface ----------------------------------------------------------------


def ui(rng):
    return {
        "ui_move": [tone([84], tau=0.018, shape=(0.6, 0.2, 0.0)) * 0.35],
        "ui_accept": [tone([76, 83], 0.05, 0.09) * 0.55],
        "ui_back": [tone([79, 72], 0.05, 0.08) * 0.5],
        "ui_error": [lowpass(tone([58, 57], 0.09, 0.1, (1, 0.6, 0.4)), 1800) * 0.7],
        "ui_open": [mix(noise_hit(rng, 0.2, 0.05, 900, 6000, 0.04) * 0.12, (tone([72, 79], 0.04, 0.07), 0.02, 0.4))],
        "ui_close": [mix(noise_hit(rng, 0.2, 0.05, 700, 4000, 0.02) * 0.12, (tone([79, 72], 0.04, 0.06), 0.0, 0.35))],
        "ui_notify": [room(rng, tone([81, 88], 0.09, 0.22), 0.6, 0.15) * 0.6],
        "phone_message": [room(rng, tone([88, 91, 95], 0.075, 0.16), 0.5, 0.12) * 0.6],
        "phone_ring": [mix(*[(tone([83, 88, 83, 90], 0.09, 0.12), t) for t in (0, 0.45)]) * 0.6],
        "phone_key": [tone([89], tau=0.03) * 0.4],
        "camera_shutter": [mix(noise_hit(rng, 0.05, 0.006, 2000, 9000), (noise_hit(rng, 0.06, 0.01, 1400, 7000), 0.07))],
        "cash": [mix(*[(modal(seconds(0.35), rng.uniform(3200, 7400, 4), [0.08] * 4, [0.4] * 4, rng), i * 0.045 + rng.random() * 0.02) for i in range(5)])
                 for _ in range(2)],
        "ui_purchase": [mix(noise_hit(rng, 0.08, 0.02, 800, 5000), (ins.bell(91, 0.5, 0.6, rng), 0.05, 0.5), (ins.bell(96, 0.6, 0.6, rng), 0.12, 0.5))],
        "mission_start": [room(rng, mix(ins.horn(48, 1.0, 0.6, rng), (ins.vibes(72, 1.0, 0.6, rng), 0.05, 0.4), (ins.vibes(79, 1.2, 0.6, rng), 0.3, 0.4)), 1.4, 0.4)],
        "mission_done": [room(rng, mix(*[(ins.vibes(n, 1.4, 0.7, rng), i * 0.13, 0.5) for i, n in enumerate((67, 71, 74, 79))], (ins.horn(55, 1.4, 0.6, rng), 0.39, 0.7), (ins.timpani(43, 0.6, rng), 0.39, 0.6)), 1.4, 0.4)],
        "mission_fail": [room(rng, mix(*[(ins.piano(n, 1.6, 0.6, rng), i * 0.25, 0.6) for i, n in enumerate((60, 58, 53))], (ins.horn(41, 1.5, 0.5, rng), 0.5, 0.6)), 1.4, 0.4)],
        "objective": [room(rng, tone([74, 81], 0.1, 0.25), 0.8, 0.2) * 0.6],
        "checkpoint": [room(rng, tone([79, 86], 0.06, 0.2), 0.6, 0.15) * 0.6],
        "wanted_up": [room(rng, mix(ins.boom(rng, 0.6, 55, 0.35) * 0.7, (lowpass(saw(np.full(seconds(0.5), 233.0), seconds(0.5)), 1400) * decay_env(seconds(0.5), 0.01, 0.15), 0, 0.4)), 0.8, 0.3)],
        "wanted_clear": [room(rng, tone([67, 74, 79], 0.12, 0.4), 1.2, 0.3) * 0.6],
        "save_done": [tone([84, 91], 0.06, 0.1) * 0.35],
        "radio_tune": [bandpass(white(rng, seconds(0.5)) + 0.4 * sine(np.linspace(600, 2400, seconds(0.5)), seconds(0.5)), 400, 4000) * decay_env(seconds(0.5), 0.02, 0.2)],
    }


# --- body ------------------------------------------------------------------


def steps(rng):
    kinds = {
        #            heel low/high   tau   scuff low/high tau  gain
        "asphalt": ((90, 900), 0.018, (1500, 7000), 0.030, 0.30),
        "concrete": ((110, 1300), 0.014, (2000, 8000), 0.022, 0.28),
        "tile": ((250, 2600), 0.012, (3000, 9000), 0.012, 0.25),
        "wood": ((80, 700), 0.035, (900, 3500), 0.015, 0.20),
        "metal": ((200, 1500), 0.03, (2500, 9000), 0.02, 0.2),
        "dirt": ((60, 500), 0.025, (700, 4200), 0.045, 0.55),
        "grass": ((60, 350), 0.02, (1800, 9000), 0.06, 0.55),
        "sand": ((60, 300), 0.03, (900, 6000), 0.075, 0.75),
        "water": ((90, 700), 0.05, (700, 5000), 0.11, 0.8),
    }
    out = {}
    for kind, (heel, tau, scuff, long, gain) in kinds.items():
        takes = []
        for _ in range(4):
            x = mix(noise_hit(rng, 0.3, tau, *heel) * 1.6, (noise_hit(rng, 0.35, long, *scuff, 0.012), rng.uniform(0.0, 0.02), gain),
                    (noise_hit(rng, 0.2, tau * 0.8, *heel), rng.uniform(0.05, 0.08), 0.55))
            if kind in ("dirt", "sand", "grass"):
                x = mix(x, (grains(rng, seconds(0.16), 500, 0.002, 1500, 8000) * decay_env(seconds(0.16), 0.02, 0.05), 0.0, 0.25))
            if kind == "metal":
                x = mix(x, modal(seconds(0.4), [310, 742, 1230, 2110], [0.09, 0.07, 0.05, 0.03], [0.4, 0.3, 0.2, 0.1], rng) * 0.6)
            if kind == "wood":
                x = mix(x, modal(seconds(0.25), [150, 265, 430], [0.04, 0.03, 0.02], [0.6, 0.4, 0.2], rng))
            if kind == "water":
                x = mix(x, (drops(rng, 0.3, 6), 0.03, 0.4))
            takes.append(peak(x * rng.uniform(0.85, 1.0), -7))
        out["step_" + kind] = takes
    return out


def drops(rng, length, count):
    parts = []
    for _ in range(count):
        f = rng.uniform(500, 1900)
        n = seconds(0.06)
        parts.append((sine(f * (1 + 6 * times(n)), n) * decay_env(n, 0.002, 0.012), rng.random() * length, rng.uniform(0.2, 0.8)))
    return mix(*parts, length=length + 0.08) if parts else np.zeros(10)


def splash(rng, length, weight):
    n = seconds(length)
    body = moving_filter(white(rng, n), 5200 * np.exp(-times(n) / (length * 0.35)) + 500, 0.7) * decay_env(n, 0.012, length * 0.28)
    return mix(body * 2, thump(0.3, 180, 60, 0.07) * weight, (drops(rng, length * 0.8, int(24 * length)), 0.08, 0.3))


def body(rng):
    def cloth():
        n = seconds(0.22)
        return bandpass(white(rng, n), 700, 5500) * slow_noise(rng, n, 22) * decay_env(n, 0.03, 0.07) * 2

    return {
        "jump": [mix(cloth() * 0.6, noise_hit(rng, 0.15, 0.02, 100, 900)) for _ in range(2)],
        "land": [mix(thump(0.25, 140, 60, 0.05), noise_hit(rng, 0.2, 0.03, 300, 3000) * 0.5, cloth() * 0.4) for _ in range(2)],
        "land_hard": [mix(thump(0.4, 150, 45, 0.09) * 1.4, noise_hit(rng, 0.3, 0.05, 200, 3500) * 0.8, cloth())],
        "body_fall": [mix(thump(0.4, 120, 50, 0.08), (thump(0.3, 110, 55, 0.05), 0.13, 0.7), cloth(), (cloth(), 0.12)) for _ in range(2)],
        "cloth": [cloth() for _ in range(3)],
        "climb": [mix(cloth(), (noise_hit(rng, 0.2, 0.04, 300, 2500), 0.05, 0.5)) for _ in range(2)],
        "swim": [splash(rng, 0.8, 0.15) for _ in range(3)],
        "dive": [splash(rng, 1.3, 1.0)],
        "splash": [splash(rng, 0.6, 0.4) for _ in range(2)],
        "splash_small": [splash(rng, 0.7, 0.4) for _ in range(2)],
        "splash_big": [splash(rng, 1.8, 1.4) for _ in range(2)],
        "punch": [mix(thump(0.2, 190, 70, 0.035), noise_hit(rng, 0.12, 0.012, 500, 4500) * 0.9) for _ in range(3)],
        "impact_body": [mix(thump(0.2, 160, 60, 0.045), noise_hit(rng, 0.15, 0.02, 300, 2200) * 0.6) for _ in range(3)],
        "swing": [whoosh(rng, 0.28, 500, 2400) for _ in range(3)],
        "throw": [whoosh(rng, 0.35, 350, 1700) for _ in range(2)],
        "heal": [mix(cloth(), (tone([76, 81], 0.12, 0.2), 0.12, 0.35))],
        "armor": [mix(cloth(), (noise_hit(rng, 0.2, 0.03, 900, 5000), 0.12, 0.7), (noise_hit(rng, 0.1, 0.01, 1500, 6000), 0.3, 0.6))],
        "pickup": [mix(cloth() * 0.6, (tone([79, 86], 0.05, 0.08), 0.03, 0.35))],
    }


def whoosh(rng, length, low, high):
    n = seconds(length)
    curve = np.sin(np.pi * times(n) / length) ** 2
    return moving_filter(white(rng, n), low + (high - low) * curve, 1.6, "band") * curve * 3


# --- equipment ----------------------------------------------------------------


def shot(rng, low, tail, crack, size=1.1):
    n = seconds(0.5)
    snap = highpass(white(rng, n), 1500) * decay_env(n, 0.0002, 0.012) * crack
    blast = lowpass(white(rng, n) * 3, 2600) * decay_env(n, 0.0004, tail)
    x = saturate(mix(snap * 3, blast, thump(0.5, low * 3.2, low, tail * 1.6, 0.015) * 1.7), 2.2)
    return room(rng, x, size, 0.45)


def gear(rng):
    click = lambda f=2600, t=0.012: mix(noise_hit(rng, 0.06, t, f * 0.6, min(f * 3, 12000)), modal(seconds(0.08), [f, f * 1.7], [0.012, 0.008], [0.4, 0.2]))
    n = seconds(0.7)
    pulse = sine(2400 * np.exp(-times(n) / 0.09) + 90, n) * decay_env(n, 0.002, 0.14)
    boom_n = seconds(3.0)
    rumble = lowpass(colored(rng, boom_n, 1.6), 900) * decay_env(boom_n, 0.004, 0.7)
    burst = saturate(mix(rumble * 0.8, thump(1.2, 130, 32, 0.35, 0.08) * 2, noise_hit(rng, 0.8, 0.1, 200, 6000) * 1.4), 2.0)
    return {
        "fire_light": [shot(rng, 95, 0.035, 0.9) for _ in range(3)],
        "fire_heavy": [shot(rng, 70, 0.06, 0.8, 1.4) for _ in range(3)],
        "fire_scatter": [shot(rng, 60, 0.09, 0.7, 1.5) for _ in range(2)],
        "fire_long": [shot(rng, 75, 0.07, 1.3, 2.2) for _ in range(2)],
        "fire_pulse": [room(rng, mix(pulse, noise_hit(rng, 0.3, 0.03, 800, 6000) * 0.5), 0.8, 0.3)],
        "reload": [mix(click(1900), (whoosh(rng, 0.2, 500, 1500), 0.12, 0.3), (click(1500, 0.02), 0.42), (click(2600), 0.72))],
        "empty": [click(3200, 0.006) * 0.5],
        "equip": [mix(whoosh(rng, 0.2, 500, 2000) * 0.3, (click(1800), 0.1, 0.7))],
        "explosion": [room(rng, burst, 2.4, 0.4) for _ in range(1)],
        "smoke_pop": [mix(thump(0.2, 260, 90, 0.04), (bandpass(white(rng, seconds(1.4)), 900, 7000) * decay_env(seconds(1.4), 0.05, 0.5), 0.02, 0.8))],
        "flash_pop": [room(rng, shot(rng, 120, 0.03, 1.6), 1.2, 0.4)],
        "ricochet": [sine(np.linspace(rng.uniform(3200, 4200), 1100, seconds(0.4)), seconds(0.4)) * decay_env(seconds(0.4), 0.002, 0.1) * 0.5 for _ in range(2)],
    }


# --- things hitting things -----------------------------------------------------


def panel(rng, base, tau, count=14):
    f = base * (1 + np.cumsum(rng.uniform(0.15, 0.7, count)))
    return modal(seconds(min(tau * 6, 2.0)), f, tau * rng.uniform(0.4, 1.0, count) * (base / f) ** 0.3, rng.uniform(0.2, 1.0, count) / np.arange(1, count + 1) ** 0.4, rng)


def shards(rng, length, density):
    parts = []
    for _ in range(int(length * density)):
        at = length * rng.random() ** 2
        parts.append((modal(seconds(0.18), rng.uniform(2600, 9500, 3), rng.uniform(0.01, 0.05, 3), [0.5, 0.4, 0.3], rng), at, rng.uniform(0.2, 1) * np.exp(-at / length)))
    return mix(*parts)


def impacts(rng):
    crash = lambda size, big: room(rng, saturate(mix(
        thump(0.5, 120, 42, 0.12 * big) * 1.6, noise_hit(rng, 0.7, 0.09 * big, 150, 5000) * 1.3, panel(rng, 140, 0.16 * big), (panel(rng, 260, 0.12), 0.05, 0.7),
        (grains(rng, seconds(size), 90, 0.004, 900, 8000) * decay_env(seconds(size), 0.03, size * 0.3), 0.05, 0.6)), 1.8), 0.7, 0.25)
    return {
        "impact_metal": [mix(panel(rng, 520, 0.09, 9), noise_hit(rng, 0.1, 0.008, 1500, 9000)) for _ in range(3)],
        "impact_stone": [mix(noise_hit(rng, 0.2, 0.02, 600, 7000), thump(0.1, 260, 140, 0.02), (grains(rng, seconds(0.3), 160, 0.002, 2000, 8000) * decay_env(seconds(0.3), 0.01, 0.08), 0.02, 0.5)) for _ in range(3)],
        "impact_wood": [mix(modal(seconds(0.3), [190, 410, 730, 1150], [0.05, 0.035, 0.02, 0.012], [1, 0.7, 0.4, 0.3], rng), noise_hit(rng, 0.1, 0.01, 500, 5000)) for _ in range(3)],
        "impact_glass": [mix(shards(rng, 0.3, 60), noise_hit(rng, 0.05, 0.006, 3000, 12000)) for _ in range(2)],
        "impact_dirt": [mix(thump(0.15, 150, 70, 0.03), noise_hit(rng, 0.25, 0.04, 400, 3500)) for _ in range(2)],
        "impact_water": [splash(rng, 0.45, 0.3) for _ in range(2)],
        "glass_break": [mix(noise_hit(rng, 0.12, 0.015, 1500, 11000) * 1.4, shards(rng, 1.0, 70)) for _ in range(2)],
        "crash_small": [crash(0.5, 0.7) for _ in range(3)],
        "crash_big": [mix(crash(1.2, 1.4), (shards(rng, 1.0, 40), 0.06, 0.5)) for _ in range(2)],
        "metal_scrape": [bandpass(white(rng, seconds(0.5)) * slow_noise(rng, seconds(0.5), 40), 1100, 6500) * decay_env(seconds(0.5), 0.03, 0.2) * 3],
        "clank": [mix(panel(rng, 330, 0.16, 8), noise_hit(rng, 0.05, 0.005, 1000, 8000)) for _ in range(3)],
        "wrench": [mix(*[(panel(rng, 760, 0.03, 6), i * 0.075, 0.7) for i in range(4)]) for _ in range(2)],
        "spray": [bandpass(white(rng, seconds(0.7)), 2500, 11000) * decay_env(seconds(0.7), 0.04, 0.3) * 2],
        "tow_hook": [mix(*[(panel(rng, 420, 0.06, 6), i * 0.06 + rng.random() * 0.02, 0.6) for i in range(7)])],
        "thunder": [thunder(rng, 5.0, 1.0)],
        "thunder_far": [lowpass(thunder(rng, 6.0, 0.0), 260)],
    }


def thunder(rng, length, near):
    n = seconds(length)
    roll = lowpass(colored(rng, n, 1.5), 700) * slow_noise(rng, n, 3.0, 0.25, 1.0) * decay_env(n, 0.08, length * 0.28)
    return mix(roll, noise_hit(rng, 0.8, 0.12, 400, 7000) * 2.0 * near)


# --- vehicles ---------------------------------------------------------------------


def engine(rng, cylinders, low, high, rough, growl, whine=0.0):
    """One second at 3000 rpm: every rotation differs a little, nothing drifts."""
    n = SR
    beat = 25.0 * cylinders  # firings per second of a four-stroke
    count = int(beat)
    uneven = rng.normal(0, 0.09 * rough, cylinders)
    strength = rng.normal(1, 0.22 * rough, cylinders)
    x = np.zeros(n)
    t = times(n)
    for i in range(count):
        at = (i + uneven[i % cylinders]) / beat
        local = (t - at) % 1.0
        x += strength[i % cylinders] * rng.normal(1, 0.05) * np.exp(-local * beat * 2.2) * np.minimum(local * beat * 12, 1)
    x -= x.mean()
    hiss = periodic(bandpass, white(rng, n), 300, high) * (x - x.min()) * 0.9
    pipes = sum(periodic(bandpass, x, f * 0.8, f * 1.25, 1) * g for f, g in growl)
    x = periodic(lowpass, x * 1.2 + pipes * 2.0 + hiss * rough, low, 1)
    if whine:
        for k, g in ((beat * 7, 1), (beat * 11, 0.5)):
            x += whine * g * np.sin(2 * np.pi * round(k) * t)
    x = saturate(x / np.std(x) * 0.5, 1.5)
    return peak(x, -5)


def electric(rng):
    t = times(SR)
    x = sum(g * np.sin(2 * np.pi * f * t + rng.random() * 6) for f, g in ((200, 0.5), (400, 0.3), (1200, 0.35), (1207, 0.2), (2400, 0.18), (3600, 0.06)))
    return peak(x + periodic(bandpass, white(rng, SR), 400, 3000) * 0.12, -9)


def vehicle_loops(rng):
    out = {}
    families = {
        "compact": (4, 1500, 5000, 1.0, [(180, 1.0), (420, 0.5)], 0.03),
        "sedan": (4, 1200, 4500, 0.7, [(130, 1.2), (330, 0.5)], 0.02),
        "sport": (6, 2300, 7000, 0.8, [(160, 1.0), (520, 0.9), (1100, 0.4)], 0.03),
        "super": (8, 3000, 8000, 0.7, [(200, 1.0), (640, 1.0), (1500, 0.5)], 0.05),
        "diesel": (4, 1100, 3800, 1.8, [(90, 1.4), (260, 0.8), (1700, 0.4)], 0.0),
        "motorcycle": (2, 2300, 7500, 1.3, [(210, 1.0), (600, 0.8)], 0.02),
        "boat": (6, 900, 3000, 1.2, [(80, 1.4), (210, 0.7)], 0.0),
        "rotor": (2, 800, 2500, 1.0, [(60, 1.5), (160, 0.8)], 0.08),
    }
    for name, (cyl, low, high, rough, growl, whine) in families.items():
        seed = np.random.default_rng(zlib.crc32(name.encode()))
        out["engine_" + name] = engine(seed, cyl, low, high, rough, growl, whine)
        out["engine_%s_load" % name] = engine(np.random.default_rng(zlib.crc32(name.encode())), cyl, low * 2.6, high * 1.4, rough * 1.5, [(f * 1.15, g * 1.6) for f, g in growl], whine * 1.4)
    out["engine_electric"] = electric(rng)
    out["engine_electric_load"] = electric(rng)
    n = SR * 2
    skid = sum(band_noise(rng, n, f, 30) * g for f, g in ((820, 1.0), (1240, 0.7), (1710, 0.4)))
    out["skid"] = peak(skid * slow_noise(rng, n, 9, 0.6, 1.0) + periodic(bandpass, white(rng, n), 900, 5000) * 1.5, -5)
    out["skid_dirt"] = peak(periodic(bandpass, white(rng, n), 250, 3500) * slow_noise(rng, n, 14, 0.4, 1.0), -5)
    out["wind_loop"] = peak(periodic(bandpass, colored(rng, n * 2, 1.0), 120, 2200) * slow_noise(rng, n * 2, 1.2, 0.6, 1.0), -5)
    out["road_loop"] = peak(periodic(bandpass, colored(rng, n, 1.2), 60, 900), -6)
    out["scrape_loop"] = peak(periodic(bandpass, white(rng, n), 900, 6500) * slow_noise(rng, n, 30, 0.2, 1.0), -5)
    for name, notes in {"compact": (415, 523), "sedan": (370, 466), "truck": (185, 233, 277), "moto": (466,)}.items():
        out["horn_" + name] = honk(rng, notes, SR)
    out["siren"] = siren(rng, 4.0, 620, 1330)
    out["siren_ambulance"] = siren(rng, 2.0, 700, 1500)
    out["siren_fire"] = siren(rng, 6.0, 420, 1000)
    t = times(SR)
    out["car_alarm"] = peak(np.where((t * 4) % 1 < 0.5, honk(rng, (520, 640), SR), 0) * 1.0, -6)
    out["alarm"] = peak(np.where((t * 2) % 1 < 0.6, np.sin(2 * np.pi * 980 * t) + 0.4 * np.sin(2 * np.pi * 1960 * t), 0), -8)
    out["reverse_beep"] = peak(np.where(t < 0.5, np.sin(2 * np.pi * 1250 * t), 0), -10)
    return {k: [v] for k, v in out.items()}


def honk(rng, freqs, n):
    t = times(n)
    x = sum(np.sign(np.sin(2 * np.pi * round(f) * t)) * 0.4 + np.sin(2 * np.pi * round(f) * 2 * t) * 0.3 for f in freqs)
    return peak(periodic(bandpass, x, 300, 4200), -5)


def siren(rng, period, low, high):
    """Our own two-note glide: slow rise, quick fall."""
    n = seconds(period)
    u = times(n) / period
    curve = np.where(u < 0.65, np.sin(np.pi * 0.5 * u / 0.65), np.cos(np.pi * 0.5 * (u - 0.65) / 0.35))
    freq = low + (high - low) * curve
    total = np.sum(freq) / SR
    phase = np.cumsum(freq * round(total) / total) / SR
    x = np.sin(2 * np.pi * phase) + 0.35 * np.sin(4 * np.pi * phase) + 0.2 * np.sin(6 * np.pi * phase)
    return peak(saturate(x, 1.4), -5)


def vehicles(rng):
    n = seconds(1.5)
    crank = lowpass(white(rng, n), 1600) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 11 * times(n)))) * 1.4
    start = mix(crank[:seconds(0.75)], (peak(engine(rng, 4, 1500, 5000, 1.0, [(120, 1.2)]), 0)[:seconds(0.9)] * decay_env(seconds(0.9), 0.05, 0.35), 0.7))
    door = lambda open_: mix(noise_hit(rng, 0.1, 0.012, 800, 5000), (thump(0.3, 150, 62, 0.06), 0.03 if not open_ else 0.0, 1.3 if not open_ else 0.4), (panel(rng, 210, 0.04, 6), 0.03, 0.3))
    out = {
        "engine_start": [start],
        "engine_fail": [crank * decay_env(n, 0.02, 0.8)],
        "door_open": [door(True) for _ in range(2)],
        "door_close": [door(False) for _ in range(2)],
        "trunk": [mix(door(False), (panel(rng, 160, 0.07, 7), 0.03, 0.5))],
        "gear_shift": [mix(noise_hit(rng, 0.08, 0.01, 500, 3500), (noise_hit(rng, 0.08, 0.012, 300, 2500), 0.07)) for _ in range(2)],
        "handbrake": [mix(*[(noise_hit(rng, 0.03, 0.004, 1500, 7000), i * 0.03) for i in range(7)])],
        "backfire": [shot(rng, 85, 0.04, 0.5, 0.6)],
        "tyre_pop": [mix(shot(rng, 110, 0.05, 0.9, 0.7), (noise_hit(rng, 0.8, 0.25, 1500, 8000), 0.03, 0.4))],
        "lock_beep": [mix(tone([93], tau=0.05), (tone([93], tau=0.05), 0.13)) * 0.6],
    }
    for name, notes in {"compact": (415, 523), "sedan": (370, 466), "truck": (185, 233, 277), "moto": (466,)}.items():
        m = seconds(0.45)
        out["honk_" + name] = [fade(honk(rng, notes, SR)[:m], 0.01, 0.06)]
    return out


# --- the town ----------------------------------------------------------------------


def world(rng):
    def gull():
        parts = []
        at = 0.0
        for i in range(rng.integers(2, 5)):
            n = seconds(rng.uniform(0.18, 0.4))
            u = times(n) / (n / SR)
            f = rng.uniform(1100, 1500) * (1 + 0.35 * np.sin(np.pi * u ** 0.6))
            x = lowpass(saw(f, n), 5200) * np.sin(np.pi * u) ** 0.6 * (1 + 0.3 * np.sin(2 * np.pi * 55 * times(n)))
            parts.append((x, at))
            at += n / SR + 0.05
        return room(rng, mix(*parts), 1.4, 0.4)

    def bark():
        parts = []
        for i in range(2):
            n = seconds(0.17)
            u = times(n) / 0.17
            f = 420 * (1 + 0.5 * np.sin(np.pi * u))
            x = bandpass(saw(f, n) + white(rng, n) * 0.6, 450, 2600) * np.sin(np.pi * u) ** 0.5
            parts.append((x, i * 0.3))
        return room(rng, mix(*parts), 0.8, 0.25)

    n = seconds(4.0)
    ship = sum(np.sin(2 * np.pi * f * times(n) + 0.3 * np.sin(2 * np.pi * f * times(n))) for f in (87, 110, 131)) * np.minimum(times(n) / 0.4, 1) * np.clip((4 - times(n)) / 1.0, 0, 1)
    shop = mix(ins.bell(88, 0.5, 0.5, rng) * 0.4, (thump(0.2, 120, 70, 0.04), 0.1, 0.5))
    return {
        "gull": [gull() for _ in range(4)],
        "dog_bark": [bark() for _ in range(2)],
        "ship_horn": [room(rng, lowpass(ship, 900), 3.0, 0.6)],
        "door_shop": [shop],
        "door_wood": [mix(noise_hit(rng, 0.1, 0.01, 600, 3000), (thump(0.3, 130, 70, 0.06), 0.06))],
        "door_slide": [bandpass(white(rng, seconds(0.7)), 300, 2500) * np.sin(np.pi * np.linspace(0, 1, seconds(0.7))) * 1.5],
        "gate": [mix(panel(rng, 190, 0.2, 9), (bandpass(white(rng, seconds(1.0)), 300, 2800) * 0.5, 0.05))],
    }


def voices(rng):
    """Wordless calls built from a glottal buzz and moving vowel formants."""
    moods = {
        #         pitch curve (start, top, end), seconds, vowel (f1, f2) from -> to
        "scared": ((1.5, 2.1, 1.6), 0.55, ((850, 1400), (700, 1300)), 0.14),
        "angry": ((1.15, 1.35, 0.95), 0.32, ((650, 1100), (450, 900)), 0.12),
        "hello": ((1.0, 1.25, 0.95), 0.36, ((420, 900), (700, 1300)), 0.05),
        "pain": ((1.3, 1.45, 0.9), 0.28, ((700, 1200), (500, 1000)), 0.16),
    }
    out = {}
    for mood, (curve, length, vowel, breath) in moods.items():
        for tag, base, size in (("m", 118.0, 1.0), ("f", 205.0, 1.17)):
            takes = []
            for _ in range(3):
                span = length * rng.uniform(0.85, 1.2)
                n = seconds(span)
                u = np.linspace(0, 1, n)
                f = base * rng.uniform(0.92, 1.1) * np.interp(u, [0, 0.35, 1], curve) * (1 + 0.012 * np.sin(2 * np.pi * 6 * times(n)))
                buzz = lowpass(saw(f, n), 2400, 1) + white(rng, n) * breath * 2
                x = np.zeros(n)
                for (a, b), q, g in ((( vowel[0][0], vowel[1][0]), 6, 1.0), ((vowel[0][1], vowel[1][1]), 8, 0.6), ((2700, 2700), 9, 0.25)):
                    x += moving_filter(buzz, np.linspace(a, b, n) * size, q, "band") * g
                takes.append(room(rng, x * np.sin(np.pi * u ** 0.6) ** 0.7, 0.5, 0.15))
            out["voice_%s_%s" % (mood, tag)] = takes
    return out


def ambience(rng):
    n = SR * 8
    t = times(n)
    surf = np.zeros(n)
    for period, lag in ((4.0, 0.0), (8.0, 0.35)):
        u = (t / period + lag) % 1.0
        surf += periodic(bandpass, colored(rng, n, 0.8), 200, 4200) * np.where(u < 0.3, (u / 0.3) ** 2, np.exp(-(u - 0.3) * 4.5)) * (1.0 if lag else 0.7)
    surf += periodic(lowpass, colored(rng, n, 1.4), 300) * 0.5
    crickets = np.zeros(n)
    for f, rate in ((4300, 3), (4650, 2), (5100, 5)):
        gate = (np.sin(2 * np.pi * rate * t + rng.random() * 6) > 0.1) * (0.5 + 0.5 * np.sin(2 * np.pi * 38 * t))
        crickets += np.sin(2 * np.pi * f * t) * lowpass(gate.astype(float), 300) * slow_noise(rng, n, 0.5, 0.2, 1.0)
    birds = np.zeros(n)
    for _ in range(16):
        m = seconds(rng.uniform(0.07, 0.16))
        f = rng.uniform(2400, 4600)
        chirp = np.sin(2 * np.pi * np.cumsum(f * (1 + rng.uniform(-0.3, 0.3) * np.linspace(0, 1, m))) / SR) * np.hanning(m) * rng.uniform(0.2, 1)
        at = rng.integers(0, n - m * 4)
        for k in range(rng.integers(1, 4)):
            birds[at + k * m:at + (k + 1) * m] += chirp
    people = np.zeros(n)
    for _ in range(90):
        m = seconds(rng.uniform(0.12, 0.3))
        f = rng.choice([110, 125, 190, 215]) * rng.uniform(0.9, 1.15)
        x = bandpass(saw(np.full(m, f), m), rng.uniform(350, 600), rng.uniform(1000, 2000), 1) * np.hanning(m)
        at = rng.integers(0, n - m)
        people[at:at + m] += x * rng.uniform(0.2, 1)
    people = convolve(people, room_ir(rng, 1.6), wrap=True).mean(axis=1)
    rain = periodic(highpass, white(rng, n), 900) * 0.6 + grains(rng, n, 900, 0.0015, 2500, 9000) * 0.6
    # Crackle has tall thin peaks; squeezing them keeps the bed audible.
    dense = lambda x: saturate(x / np.std(x) * 0.35, 1.6)
    return {k: [peak(v, p)] for k, v, p in (
        ("amb_surf", surf, -5),
        ("amb_city", periodic(lowpass, colored(rng, n, 1.5), 700) * slow_noise(rng, n, 0.4, 0.6, 1.0), -6),
        ("amb_people", people, -7),
        ("amb_crickets", crickets, -12),
        ("amb_birds", convolve(birds, room_ir(rng, 1.2), wrap=True).mean(axis=1) + birds, -9),
        ("amb_rain", dense(rain), -6),
        ("amb_wind", periodic(bandpass, colored(rng, n, 1.2), 100, 900) * slow_noise(rng, n, 0.6, 0.35, 1.0), -6),
        ("amb_port", periodic(lowpass, colored(rng, n, 1.6), 260) + 0.25 * np.sin(2 * np.pi * 60 * t) + 0.12 * np.sin(2 * np.pi * 120 * t), -8),
        ("fire_loop", dense(periodic(bandpass, colored(rng, n, 1.0), 80, 1800) * slow_noise(rng, n, 6, 0.5, 1.0) + grains(rng, n, 24, 0.003, 800, 6000)), -6),
        ("fuel_pump", 0.4 * np.sin(2 * np.pi * 100 * t) + 0.3 * np.sin(2 * np.pi * 200 * t) + periodic(bandpass, white(rng, n), 300, 2000) * 0.3, -10),
        ("fountain_loop", dense(periodic(bandpass, white(rng, n) * 3, 500, 7000) + grains(rng, n, 300, 0.004, 700, 3000)), -9),
    )}


GROUPS = {"ui": (ui, False), "steps": (steps, False), "body": (body, False), "gear": (gear, False), "impacts": (impacts, False),
          "vehicles": (vehicles, False), "world": (world, False), "voices": (voices, False),
          "loops": (vehicle_loops, True), "ambience": (ambience, True)}


def make(name):
    build, loops = GROUPS[name]
    wanted = tuple(sys.argv[1:])
    made = 0
    for key, takes in build(np.random.default_rng(zlib.crc32(name.encode()))).items():
        if wanted and not key.startswith(wanted):
            continue
        for i, x in enumerate(takes):
            if not np.all(np.isfinite(x)):
                raise ValueError(key)
            if loops:
                dsp.write_wav(OUT / f"{key}.wav", x, loop=True)
            else:
                top = np.max(np.abs(x))
                # Quiet ones stay quiet; loud ones are kept below clipping.
                x = fade(x if top < 0.8 else peak(x, -1.5), 0.001, 0.02)
                keep = np.nonzero(np.abs(x) > 0.0008)[0]
                dsp.write_wav(OUT / f"{key}_{i + 1}.wav", x[: keep[-1] + 1 if len(keep) else 1])
            made += 1
    return name, made


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    with ProcessPoolExecutor(4) as pool:
        for name, made in pool.map(make, GROUPS):
            print(f"{name}: {made}")
