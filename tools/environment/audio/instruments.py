"""Synthesised instruments for the soundtrack and the interface stingers.

Pitched instruments take (note, duration, velocity 0..1) with `note` as a
MIDI number and return a mono array that rings past `duration` when the real
instrument would. Every call can differ slightly (`rng`), as a player does.
"""

import numpy as np

import dsp
from dsp import SR, bandpass, decay_env, highpass, lowpass, midi, modal, sine, times


def _drift(rng, cents=2.0):
    return 2.0 ** (rng.normal() * cents / 1200.0)


# --- keys and mallets -------------------------------------------------------


def piano(note, duration, velocity, rng):
    """Soft felt piano: stretched partials, three strings, two-stage decay."""
    freq = midi(note)
    count = dsp.seconds(min(duration + 1.4, 7.0))
    t = times(count)
    stretch = 0.00022 * 2 ** ((note - 60) / 14.0)
    ring = 4.2 * 2 ** (-(note - 48) / 17.0)
    dark = 2.15 - 0.85 * velocity
    out = np.zeros(count)
    for n in range(1, int(min(26, 7500 / freq)) + 1):
        partial = n * freq * np.sqrt(1 + stretch * n * n)
        gain = n ** -dark * (0.35 + abs(np.sin(np.pi * n * 0.121)))
        tau = ring / (1 + 0.22 * n)
        env = 0.72 * np.exp(-t / (tau * 0.32)) + 0.28 * np.exp(-t / tau)
        for cents in (-0.7, 0.0, 0.9):
            out += gain * env * np.sin(2 * np.pi * partial * 2 ** (cents / 1200) * t + rng.random())
    knock = lowpass(rng.standard_normal(count), 420, 2) * np.exp(-t / 0.018) * 0.55
    out = (out * 0.33 + knock * velocity) * np.minimum(t / 0.0035, 1)
    return _damped(out, duration, 0.16) * (0.35 + 0.65 * velocity)


def epiano(note, duration, velocity, rng):
    """Tine electric piano (two-operator FM pairs)."""
    freq = midi(note) * _drift(rng, 1.0)
    count = dsp.seconds(min(duration + 0.9, 6.0))
    t = times(count)
    ring = 2.6 * 2 ** (-(note - 55) / 22.0)
    index = (0.35 + 1.5 * velocity) * np.exp(-t / (ring * 0.35))
    body = np.sin(2 * np.pi * freq * t + index * np.sin(2 * np.pi * freq * t))
    tine = np.sin(2 * np.pi * freq * t + 0.55 * velocity * np.exp(-t / 0.09)
                  * np.sin(2 * np.pi * freq * 14.0 * t))
    out = (body * 0.62 + tine * 0.38) * np.exp(-t / ring) * np.minimum(t / 0.002, 1)
    return _damped(out, duration, 0.12) * (0.3 + 0.7 * velocity)


def marimba(note, duration, velocity, rng):
    freq = midi(note)
    count = dsp.seconds(1.5)
    ring = 0.62 * 2 ** (-(note - 60) / 15.0)
    out = modal(count, [freq, freq * 3.93, freq * 9.6], [ring, ring * 0.24, ring * 0.09],
                [1.0, 0.22 * velocity + 0.05, 0.09 * velocity], rng, 0.0012)
    knock = bandpass(rng.standard_normal(count), 300, 2200) * decay_env(count, 0.0004, 0.006)
    return (out + knock * 0.35 * velocity) * (0.35 + 0.65 * velocity)


def vibes(note, duration, velocity, rng):
    freq = midi(note)
    count = dsp.seconds(min(duration + 1.8, 6.0))
    t = times(count)
    ring = 2.7 * 2 ** (-(note - 65) / 24.0)
    out = modal(count, [freq, freq * 3.98, freq * 10.2], [ring, ring * 0.3, 0.09],
                [1.0, 0.16 * velocity + 0.03, 0.05 * velocity], rng, 0.0015)
    out *= 1.0 + 0.28 * np.sin(2 * np.pi * 5.1 * t + rng.random() * 6)
    return _damped(out, duration + 0.5, 0.3) * (0.35 + 0.65 * velocity)


def bell(note, duration, velocity, rng):
    """Ship's bell: hum, prime, minor third, fifth and nominal."""
    freq = midi(note)
    count = dsp.seconds(duration)
    ratios = [0.5, 1.0, 1.19, 1.5, 2.0, 2.52, 2.98, 4.17, 5.42]
    taus = [1.5, 1.1, 0.8, 0.55, 0.9, 0.42, 0.33, 0.22, 0.14]
    gains = [0.32, 0.6, 0.34, 0.2, 1.0, 0.28, 0.3, 0.22, 0.14]
    out = modal(count, [freq * r for r in ratios], [x * duration * 0.42 for x in taus], gains, rng, 0.0006)
    return out * (0.3 + 0.7 * velocity) * 0.5


def organ(note, duration, velocity, rng):
    """Drawbar organ with a slow rotary shimmer."""
    count = dsp.seconds(duration + 0.06)
    t = times(count)
    freq = midi(note)
    wobble = 1 + 0.0028 * np.sin(2 * np.pi * 6.3 * t + rng.random())
    out = np.zeros(count)
    for ratio, gain in ((0.5, 0.55), (1, 1.0), (1.5, 0.5), (2, 0.62), (3, 0.24), (4, 0.3), (6, 0.1), (8, 0.13)):
        if freq * ratio < 12000:
            out += gain * sine(freq * ratio * wobble, count, rng.random() * 6)
    click = highpass(rng.standard_normal(count), 1800) * np.exp(-t / 0.004) * 0.35
    env = np.minimum(t / 0.006, 1) * np.where(t < duration, 1, np.exp(-(t - duration) / 0.02))
    return dsp.saturate((out * 0.27 + click) * env, 1.3) * (0.5 + 0.5 * velocity)


# --- strings ----------------------------------------------------------------

_NYLON_BODY = ((98, 5.0, 3.2), (204, 4.2, 4.0), (410, 2.2, 3.0), (2400, -5.0, 0.7))


def nylon(note, duration, velocity, rng):
    freq = midi(note) * _drift(rng, 1.5)
    out = dsp.string(freq, min(duration + 0.5, 5.0), rng, brightness=0.34 + 0.34 * velocity,
                     tau=2.3 * 2 ** (-(note - 52) / 20.0), pick=0.2 + rng.random() * 0.06)
    for center, gain, q in _NYLON_BODY:
        out = dsp.peaking(out, center, gain, q)
    thumb = bandpass(rng.standard_normal(len(out)), 500, 3000) * decay_env(len(out), 0.0005, 0.004)
    return _damped(out + thumb * 0.08 * velocity, duration, 0.10) * (0.25 + 0.75 * velocity) * 1.5


def steel(note, duration, velocity, rng, bend=0.0):
    """Bright electric guitar string, close to the bridge pickup."""
    freq = midi(note) * _drift(rng, 1.5)
    out = dsp.string(freq, min(duration + 0.35, 6.0), rng, brightness=0.72 + 0.22 * velocity,
                     tau=3.1 * 2 ** (-(note - 52) / 22.0), pick=0.09)
    if bend:
        count = len(out)
        t = times(count)
        shift = np.cumsum(2 ** (bend * np.sin(2 * np.pi * 5.6 * t) * np.clip(t / 0.35, 0, 1) / 12)) - 1
        out = np.interp(shift, np.arange(count), out)
    out = dsp.peaking(highpass(out, 90, 1), 2600, 5.0, 0.9)
    return _damped(out, duration, 0.07) * (0.3 + 0.7 * velocity)


def bass(note, duration, velocity, rng):
    """Finger bass: string plus a firm fundamental."""
    freq = midi(note)
    out = dsp.string(freq, duration + 0.25, rng, brightness=0.16 + 0.22 * velocity,
                     tau=1.5 * 2 ** (-(note - 33) / 24.0), pick=0.24)
    count = len(out)
    out = out / (np.max(np.abs(out)) + 1e-9)
    out = out * 0.75 + sine(freq, count) * decay_env(count, 0.006, 0.9) * 0.55
    return _damped(dsp.saturate(lowpass(out, 2600, 1), 1.3), duration, 0.06) * (0.45 + 0.55 * velocity)


def synth_bass(note, duration, velocity, rng, cutoff=900.0, reso=0.3, sub=0.5, shape="saw"):
    count = dsp.seconds(duration + 0.08)
    freq = midi(note)
    wave = dsp.saw(freq, count) * 0.6 + dsp.saw(freq * 1.004, count, 0.3) * 0.4
    if shape == "pulse":
        wave = dsp.pulse(freq, count, 0.42)
    t = times(count)
    sweep = 130 + cutoff * (0.35 + 0.65 * velocity) * (0.25 + 0.75 * np.exp(-t / 0.14))
    out = dsp.ladder(wave * 0.8, sweep, reso) + sine(freq, count) * sub
    env = np.minimum(t / 0.004, 1) * (0.72 + 0.28 * np.exp(-t / 0.2))
    return _damped(out * env, duration, 0.05) * (0.5 + 0.5 * velocity)


def bowed(note, duration, velocity, rng, attack=0.35, bright=1800.0, voices=5):
    """String section: detuned saws with slow vibrato. Returns stereo."""
    count = dsp.seconds(duration + 0.7)
    t = times(count)
    freq = midi(note)
    left, right = np.zeros(count), np.zeros(count)
    for i in range(voices):
        cents = rng.normal() * 7 + 5.5 * np.sin(2 * np.pi * rng.uniform(4.6, 5.8) * t + rng.random() * 6) * np.clip(t / 0.6, 0, 1)
        tone = dsp.saw(freq * 2 ** (cents / 1200), count, rng.random())
        side = i / max(voices - 1, 1)
        left += tone * np.cos(side * np.pi / 2)
        right += tone * np.sin(side * np.pi / 2)
    out = np.stack([left, right], axis=1) / voices
    out = lowpass(out, bright * (0.6 + 0.6 * velocity), 2)
    out = dsp.peaking(highpass(out, 110, 1), 420, 2.5, 1.0)
    env = np.minimum(t / attack, 1) ** 1.4 * np.where(t < duration, 1, np.exp(-(t - duration) / 0.2))
    return out * env[:, None] * (0.4 + 0.6 * velocity)


def spiccato(note, duration, velocity, rng):
    """Short off-the-string bow stroke for ostinatos."""
    count = dsp.seconds(0.42)
    freq = midi(note)
    t = times(count)
    out = sum(dsp.saw(freq * _drift(rng, 6), count, rng.random()) for _ in range(4)) / 4
    out = dsp.moving_filter(out, 500 + 3600 * velocity * np.exp(-t / 0.055), 0.9)
    scratch = bandpass(rng.standard_normal(count), 1500, 6000) * decay_env(count, 0.002, 0.02) * 0.16
    env = decay_env(count, 0.007, 0.095)
    return (highpass(out, 90, 1) * env + scratch) * (0.35 + 0.65 * velocity)


# --- pads, leads, wind ------------------------------------------------------


def pad(notes, duration, velocity, rng, cutoff=1400.0, attack=0.8, release=1.2, sweep=0.0):
    """Warm chord pad. Returns stereo."""
    count = dsp.seconds(duration + release)
    t = times(count)
    left, right = np.zeros(count), np.zeros(count)
    for note in notes:
        freq = midi(note)
        for cents, side in ((-9, 0.15), (-3, 0.8), (4, 0.25), (10, 0.9)):
            tone = dsp.saw(freq * 2 ** (cents / 1200), count, rng.random())
            left += tone * np.cos(side * np.pi / 2)
            right += tone * np.sin(side * np.pi / 2)
    curve = cutoff * (1 + sweep * np.sin(np.pi * np.clip(t / duration, 0, 1)))
    out = np.stack([dsp.moving_filter(left, curve, 0.75), dsp.moving_filter(right, curve * 1.04, 0.75)], axis=1)
    env = np.minimum(t / attack, 1) ** 1.3 * np.where(t < duration, 1, np.exp(-(t - duration) / (release * 0.3)))
    return highpass(out, 120, 1) * env[:, None] * velocity * 0.16


def pluck(note, duration, velocity, rng, bright=3800.0, tau=0.16):
    """Short filtered saw for synth arpeggios."""
    count = dsp.seconds(min(duration + 0.5, 1.6))
    freq = midi(note)
    t = times(count)
    wave = dsp.saw(freq * 0.998, count, rng.random()) + dsp.saw(freq * 1.0025, count, rng.random())
    out = dsp.moving_filter(wave * 0.5, 220 + bright * velocity * np.exp(-t / (tau * 0.55)), 1.6)
    return out * decay_env(count, 0.0025, tau * 1.7) * (0.4 + 0.6 * velocity)


def lead(points, velocity, rng, cutoff=2600.0, glide=0.045, vibrato=11.0):
    """Monophonic synth line. points: [(start, duration, note)], one array."""
    end = max(s + d for s, d, _ in points) + 0.4
    count = dsp.seconds(end)
    t = times(count)
    target = np.zeros(count)
    gate = np.zeros(count)
    for start, duration, note in points:
        a, b = dsp.seconds(start), dsp.seconds(start + duration)
        target[a:] = note
        gate[a:b] = 1.0
        gate[a:min(a + dsp.seconds(0.006), count)] = 0.25
    target[target == 0] = points[0][2]
    pitch = dsp._follow(target, 1 - np.exp(-1 / (glide * SR)), 1 - np.exp(-1 / (glide * SR)))
    amp = dsp._follow(gate, 1 - np.exp(-1 / (0.008 * SR)), 1 - np.exp(-1 / (0.07 * SR)))
    held = dsp._follow(gate, 1 - np.exp(-1 / (0.4 * SR)), 1 - np.exp(-1 / (0.02 * SR)))
    freq = midi(pitch + vibrato / 100 * held * np.sin(2 * np.pi * 5.5 * t))
    wave = dsp.saw(freq * 0.9975, count) + dsp.saw(freq * 1.0025, count, 0.4)
    wave += 0.5 * dsp.pulse(freq * 0.5, count, 0.5)
    return dsp.ladder(wave * 0.45, 300 + cutoff * (0.35 + 0.65 * amp), 0.28) * amp * velocity * 1.6


def flute(points, velocity, rng, breath=0.16, vibrato=16.0):
    """Wooden pífano. points as in lead()."""
    end = max(s + d for s, d, _ in points) + 0.3
    count = dsp.seconds(end)
    t = times(count)
    target = np.zeros(count)
    gate = np.zeros(count)
    chiff = np.zeros(count)
    for start, duration, note in points:
        a, b = dsp.seconds(start), dsp.seconds(start + duration * 0.96)
        target[a:] = note
        gate[a:b] = 1.0
        c = min(a + dsp.seconds(0.05), count)
        chiff[a:c] = np.exp(-times(c - a) / 0.014)
    target[target == 0] = points[0][2]
    pitch = dsp._follow(target, 1 - np.exp(-1 / (0.012 * SR)), 1 - np.exp(-1 / (0.012 * SR)))
    amp = dsp._follow(gate, 1 - np.exp(-1 / (0.018 * SR)), 1 - np.exp(-1 / (0.035 * SR)))
    held = dsp._follow(gate, 1 - np.exp(-1 / (0.3 * SR)), 1 - np.exp(-1 / (0.03 * SR)))
    freq = midi(pitch + vibrato / 100 * held * np.sin(2 * np.pi * 5.2 * t) - 0.25 * chiff)
    tone = sine(freq, count) + 0.34 * sine(freq * 2, count, 0.5) + 0.17 * sine(freq * 3, count, 1.0)
    tone += 0.05 * sine(freq * 4, count, 0.2)
    air = dsp.moving_filter(rng.standard_normal(count), np.minimum(freq * 2.0, 9000), 2.2, "band")
    return (tone * 0.5 * amp + air * (amp * breath + chiff * 0.5) * 0.5) * velocity


def accordion(notes, duration, velocity, rng, musette=7.0):
    """Sanfona: three reeds per key, bellows swell, key noise."""
    count = dsp.seconds(duration + 0.05)
    t = times(count)
    out = np.zeros(count)
    for note in notes:
        freq = midi(note)
        for cents, gain in ((0.0, 1.0), (musette, 0.8), (-musette * 0.85, 0.7)):
            tone = dsp.pulse(freq * 2 ** (cents / 1200), count, 0.31, rng.random())
            out += gain * tone
    out /= max(len(notes), 1) ** 0.6
    out = dsp.peaking(lowpass(out, 5200, 2), 1150, 5.0, 0.9)
    out = dsp.peaking(highpass(out, 160, 1), 2700, 3.0, 1.2)
    env = np.minimum(t / 0.018, 1) * np.where(t < duration, 1, np.exp(-(t - duration) / 0.012))
    env = env * (0.82 + 0.18 * np.sin(np.pi * np.clip(t / max(duration, 0.05), 0, 1)))
    key = bandpass(rng.standard_normal(count), 700, 3000) * np.exp(-t / 0.005) * 0.12
    return (out * env * 0.24 + key) * (0.4 + 0.6 * velocity)


def horn(note, duration, velocity, rng, bright=1100.0):
    """Low brass, somewhere between a French horn and a ship."""
    count = dsp.seconds(duration + 0.35)
    t = times(count)
    freq = midi(note) * (1 - 0.012 * np.exp(-t / 0.05))
    wave = sum(dsp.saw(freq * _drift(rng, 4), count, rng.random()) for _ in range(3)) / 3
    env = np.minimum(t / 0.07, 1) * np.where(t < duration, 1, np.exp(-(t - duration) / 0.09))
    out = dsp.moving_filter(wave, 160 + bright * velocity * dsp._follow(env, 0.0006, 0.0006), 0.9)
    return out * env * (0.4 + 0.6 * velocity) * 1.3


def _damped(x, duration, tau):
    """The player releases the note at `duration`."""
    t = times(len(x))
    out = x * np.where(t < duration, 1.0, np.exp(-(t - duration) / tau))
    return dsp.fade(out, 0.0, 0.02)


# --- drums ------------------------------------------------------------------


def kick(rng, velocity=1.0, low=50.0, snap=130.0, tau=0.17, click=0.5, drive=1.6):
    count = dsp.seconds(tau * 4 + 0.1)
    out = sine(dsp.sweep(low + snap, low, count, 0.022), count) * decay_env(count, 0.0015, tau)
    beat = lowpass(rng.standard_normal(count), 3800, 1) * decay_env(count, 0.0003, 0.005) * click
    return dsp.saturate(out + beat, drive) * velocity


def snare(rng, velocity=1.0, tone=190.0, wires=0.11, body=0.07, bright=1.0):
    count = dsp.seconds(wires * 5 + 0.05)
    shell = modal(count, [tone, tone * 1.62, tone * 2.3], [body, body * 0.7, body * 0.4], [1, 0.6, 0.25], rng)
    noise = rng.standard_normal(count)
    buzz = highpass(noise, 1500, 1) * decay_env(count, 0.0008, wires) * 0.42 * bright
    crack = bandpass(noise, 2500, 8000) * decay_env(count, 0.0004, 0.010) * 0.8 * bright
    return dsp.saturate(shell * 0.8 + buzz + crack, 1.5) * velocity


def rim(rng, velocity=1.0, pitch=1.0):
    """Cross-stick, the bossa backbeat."""
    count = dsp.seconds(0.16)
    freqs = np.array([415, 885, 1620, 2480, 3900]) * pitch
    out = modal(count, freqs, [0.032, 0.026, 0.020, 0.010, 0.006], [0.5, 0.8, 1.0, 0.5, 0.35], rng, 0.0002)
    return (out + highpass(rng.standard_normal(count), 3000) * decay_env(count, 0.0002, 0.002) * 0.4) * velocity * 0.6


_HAT = (317.0, 465.0, 540.0, 743.0, 821.0, 1153.0)


def hat(rng, velocity=1.0, tau=0.035, pitch=1.0, noise=0.6):
    count = dsp.seconds(tau * 6 + 0.02)
    metal = sum(dsp.pulse(f * pitch * 1.55, count, 0.5, rng.random()) for f in _HAT) / 6
    source = metal * (1 - noise * 0.5) + rng.standard_normal(count) * noise * 0.35
    out = highpass(source, 7000, 4)
    return dsp.peaking(out, 9500, 4, 1.0) * decay_env(count, 0.0006, tau) * velocity * 1.2


def ride(rng, velocity=1.0, bell_share=0.35):
    count = dsp.seconds(1.7)
    freqs = [413, 591, 902, 1345, 2067, 3120, 4215, 5480, 6930, 8380]
    ping = modal(count, freqs, [0.5, 0.45, 0.5, 0.45, 0.4, 0.35, 0.35, 0.3, 0.25, 0.2],
                 [0.1, 0.12, 0.2, 0.3, 0.42, 0.5, 0.5, 0.42, 0.32, 0.25], rng, 0.0004)
    wash = highpass(rng.standard_normal(count), 5000, 2) * decay_env(count, 0.02, 0.45) * 0.14
    stick = highpass(rng.standard_normal(count), 4000) * decay_env(count, 0.0002, 0.003) * 0.6
    return (ping * bell_share + wash + stick) * velocity * 0.45


def crash(rng, velocity=1.0, tau=0.9):
    count = dsp.seconds(tau * 4)
    freqs = np.exp(rng.uniform(np.log(380), np.log(9500), 34))
    metal = modal(count, freqs, tau * rng.uniform(0.3, 1.1, 34), rng.uniform(0.2, 1, 34) / 9, rng, 0.002)
    wash = highpass(rng.standard_normal(count), 2600, 1) * decay_env(count, 0.004, tau * 0.55) * 0.5
    return dsp.fade(metal * 0.8 + wash, 0.0, 0.2) * velocity * 0.7


def shaker(rng, velocity=1.0, length=0.075, low=4800.0, high=11000.0):
    count = dsp.seconds(length * 1.8)
    t = times(count)
    env = np.sin(np.pi * np.clip(t / length, 0, 1)) ** 1.6
    noise = bandpass(rng.standard_normal(count), low, high, 1)
    beads = dsp.grains(rng, count, 900, 0.0008, low, high)
    return (noise * 0.55 + beads * 0.5) * env * velocity


def clap(rng, velocity=1.0):
    count = dsp.seconds(0.4)
    noise = dsp.peaking(bandpass(rng.standard_normal(count), 700, 7500, 1), 1300, 7, 1.2)
    env = np.zeros(count)
    for offset in (0.0, 0.011, 0.021, 0.032):
        at = dsp.seconds(offset)
        env[at:] = np.maximum(env[at:], decay_env(count - at, 0.0005, 0.007 if offset < 0.03 else 0.085))
    return noise * env * velocity * 0.8


def tom(rng, velocity=1.0, freq=110.0, tau=0.2):
    count = dsp.seconds(tau * 4.5)
    out = sine(dsp.sweep(freq * 1.5, freq, count, 0.05), count) * decay_env(count, 0.001, tau)
    out += modal(count, [freq * 1.59, freq * 2.14], [tau * 0.35, tau * 0.25], [0.3, 0.2], rng)
    return (out + lowpass(rng.standard_normal(count), 2400) * decay_env(count, 0.0004, 0.012) * 0.35) * velocity


def conga(rng, velocity=1.0, freq=220.0, slap=0.0):
    count = dsp.seconds(0.42)
    tau = 0.13 * (1 - 0.7 * slap)
    out = modal(count, [freq, freq * 1.48, freq * 2.05, freq * 2.9], [tau, tau * 0.6, tau * 0.45, tau * 0.3],
                [1, 0.35 + slap * 0.4, 0.25 + slap * 0.6, 0.1 + slap * 0.6], rng, 0.0007)
    skin = bandpass(rng.standard_normal(count), 900, 5200) * decay_env(count, 0.0003, 0.006 + slap * 0.008)
    return (out + skin * (0.25 + slap * 0.8)) * velocity * 0.8


def surdo(rng, velocity=1.0, freq=58.0, muted=False):
    tau = 0.09 if muted else 0.42
    count = dsp.seconds(tau * 4.5)
    out = sine(dsp.sweep(freq * 1.35, freq, count, 0.035), count) * decay_env(count, 0.003, tau)
    out += modal(count, [freq * 1.6, freq * 2.3], [tau * 0.35, tau * 0.2], [0.28, 0.14], rng)
    return dsp.saturate(out + lowpass(rng.standard_normal(count), 700) * decay_env(count, 0.001, 0.014) * 0.5, 1.2) * velocity


def tamborim(rng, velocity=1.0):
    count = dsp.seconds(0.14)
    out = modal(count, [742, 1190, 1630, 2480], [0.028, 0.02, 0.014, 0.008], [1, 0.6, 0.45, 0.3], rng, 0.0002)
    return (out + highpass(rng.standard_normal(count), 2500) * decay_env(count, 0.0002, 0.004) * 0.6) * velocity * 0.55


def pandeiro(rng, velocity=1.0, stroke="thumb"):
    count = dsp.seconds(0.3)
    jingle = highpass(dsp.grains(rng, count, 700, 0.004, 5200, 11500), 4800, 2)
    if stroke == "thumb":
        skin = sine(dsp.sweep(150, 96, count, 0.03), count) * decay_env(count, 0.001, 0.09)
        return (skin + jingle * decay_env(count, 0.002, 0.03) * 0.7) * velocity * 0.9
    if stroke == "slap":
        skin = modal(count, [310, 610, 980], [0.02, 0.016, 0.012], [1, 0.8, 0.6], rng)
        burst = bandpass(rng.standard_normal(count), 800, 5000) * decay_env(count, 0.0003, 0.012)
        return (skin * 0.6 + burst + jingle * decay_env(count, 0.001, 0.05)) * velocity * 0.6
    return jingle * decay_env(count, 0.004, 0.028) * velocity * 1.1


def agogo(rng, velocity=1.0, high=False):
    count = dsp.seconds(0.4)
    freq = 1244.0 if high else 830.0
    out = modal(count, [freq, freq * 1.52, freq * 2.67, freq * 4.1], [0.09, 0.07, 0.05, 0.03],
                [1, 0.35, 0.5, 0.3], rng, 0.0003)
    return out * velocity * 0.5


def zabumba(rng, velocity=1.0, stick=False):
    count = dsp.seconds(0.6)
    if stick:
        out = modal(count, [286, 455, 720, 1130], [0.045, 0.03, 0.02, 0.012], [1, 0.7, 0.5, 0.3], rng, 0.0003)
        slap = bandpass(rng.standard_normal(count), 600, 4200) * decay_env(count, 0.0003, 0.009)
        return (out * 0.6 + slap * 0.7) * velocity * 0.6
    out = sine(dsp.sweep(98, 62, count, 0.04), count) * decay_env(count, 0.002, 0.17)
    skin = lowpass(rng.standard_normal(count), 900) * decay_env(count, 0.0008, 0.012)
    return dsp.saturate(out + skin * 0.45, 1.5) * velocity


def triangle(rng, velocity=1.0, ring=True):
    count = dsp.seconds(0.75 if ring else 0.09)
    freqs = [1530, 2970, 4310, 5870, 7420, 9160, 11300]
    tau = 0.26 if ring else 0.014
    out = modal(count, freqs, [tau, tau, tau * 0.9, tau * 0.8, tau * 0.7, tau * 0.5, tau * 0.4],
                [0.25, 0.5, 0.8, 1.0, 0.8, 0.6, 0.4], rng, 0.0003)
    return dsp.fade(out, 0, 0.02) * velocity * 0.28


def timpani(note, velocity, rng, tau=0.9):
    freq = midi(note)
    count = dsp.seconds(tau * 4)
    out = modal(count, [freq, freq * 1.5, freq * 1.98, freq * 2.44, freq * 2.9],
                [tau, tau * 0.75, tau * 0.6, tau * 0.45, tau * 0.35], [1, 0.62, 0.4, 0.2, 0.12], rng, 0.002)
    return (out + lowpass(rng.standard_normal(count), 500) * decay_env(count, 0.001, 0.03) * 0.5) * velocity * 0.7


def riser(rng, duration, low=300.0, high=9000.0):
    """Noise sweep that leads into a section."""
    count = dsp.seconds(duration)
    t = times(count) / duration
    noise = rng.standard_normal(count) * 0.4
    return dsp.moving_filter(noise, low * (high / low) ** (t ** 1.5), 1.8, "band") * t ** 2.2


def boom(rng, velocity=1.0, freq=42.0, tau=0.9):
    """Cinematic low hit."""
    count = dsp.seconds(tau * 4)
    out = sine(dsp.sweep(freq * 2.6, freq, count, 0.07), count) * decay_env(count, 0.003, tau)
    out += lowpass(rng.standard_normal(count), 260, 2) * decay_env(count, 0.004, tau * 0.4) * 0.8
    return dsp.saturate(out, 1.6) * velocity
