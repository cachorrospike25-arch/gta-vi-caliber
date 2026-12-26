"""Synthesis toolkit shared by every sound of Maré de Ferro.

All signals are float64 numpy arrays at SR; stereo is (n, 2). "Periodic"
helpers wrap around their own end, so loops built from them have no seam.
Needs numpy, scipy and numba (all BSD) and ffmpeg for OGG files.
"""

import pathlib
import struct
import subprocess

import numba
import numpy as np
from scipy import signal

SR = 44100


# --- basics -----------------------------------------------------------------


def seconds(duration):
    return int(round(duration * SR))


def silence(duration):
    return np.zeros(seconds(duration))


def times(count):
    return np.arange(count) / SR


def db(value):
    return 10.0 ** (value / 20.0)


def midi(note):
    """MIDI note number to Hz."""
    return 440.0 * 2.0 ** ((note - 69.0) / 12.0)


def adsr(count, attack, decay, sustain, release, hold=None):
    """Envelope over `count` samples; release starts at `hold` seconds."""
    t = times(count)
    end = count / SR - release if hold is None else hold
    rise = np.clip(t / max(attack, 1e-5), 0, 1)
    fall = sustain + (1 - sustain) * np.exp(-np.maximum(t - attack, 0) / max(decay, 1e-5))
    body = rise * fall
    if release > 0:
        body *= np.where(t < end, 1.0, np.exp(-(t - end) / (release * 0.28)))
    return body


def decay_env(count, attack, tau):
    t = times(count)
    return np.minimum(t / max(attack, 1e-5), 1.0) * np.exp(-np.maximum(t - attack, 0) / tau)


def fade(x, start=0.002, end=0.01):
    """Removes clicks at both ends."""
    x = np.array(x, dtype=np.float64)
    a, b = min(seconds(start), len(x)), min(seconds(end), len(x))
    shape = (slice(None),) + (None,) * (x.ndim - 1)
    if a:
        x[:a] *= (0.5 - 0.5 * np.cos(np.pi * np.arange(a) / a))[shape]
    if b:
        x[-b:] *= (0.5 + 0.5 * np.cos(np.pi * np.arange(b) / b))[shape]
    return x


def mix(*parts, length=None):
    """Sums (signal, offset seconds, gain) tuples or plain signals."""
    norm = [(p if isinstance(p, tuple) else (p, 0.0, 1.0)) for p in parts]
    norm = [p if len(p) == 3 else (p[0], p[1], 1.0) for p in norm]
    size = max(len(s) + seconds(o) for s, o, _ in norm)
    if length is not None:
        size = seconds(length)
    stereo = any(s.ndim == 2 for s, _, _ in norm)
    out = np.zeros((size, 2) if stereo else size)
    for s, offset, gain in norm:
        at = seconds(offset)
        if stereo and s.ndim == 1:
            s = np.repeat(s[:, None], 2, axis=1)
        count = min(len(s), size - at)
        if count > 0:
            out[at:at + count] += s[:count] * gain
    return out


def peak(x, level=-1.0):
    top = np.max(np.abs(x)) if len(x) else 0.0
    return x if top < 1e-9 else x * (db(level) / top)


def saturate(x, drive=1.0):
    return np.tanh(x * drive) / np.tanh(drive)


# --- noise ------------------------------------------------------------------


def white(rng, count):
    return rng.standard_normal(count) * 0.35


def colored(rng, count, exponent, low=20.0, high=20000.0):
    """Periodic noise with a power spectrum of 1/f^exponent, unit RMS."""
    freq = np.fft.rfftfreq(count, 1 / SR)
    shape = np.zeros_like(freq)
    band = (freq >= low) & (freq <= high)
    shape[band] = freq[band] ** (-exponent / 2)
    spectrum = shape * np.exp(2j * np.pi * rng.random(len(freq)))
    spectrum[0] = 0
    out = np.fft.irfft(spectrum, count)
    return out / np.sqrt(np.mean(out ** 2) + 1e-20)


def band_noise(rng, count, center, q, slope=2.0):
    """Periodic narrow-band noise (rough tone), unit RMS."""
    freq = np.fft.rfftfreq(count, 1 / SR)
    ratio = np.maximum(freq, 1e-3) / center
    gain = 1.0 / (1.0 + (q * (ratio - 1.0 / ratio)) ** 2) ** (slope / 2)
    spectrum = gain * np.exp(2j * np.pi * rng.random(len(freq)))
    spectrum[0] = 0
    out = np.fft.irfft(spectrum, count)
    return out / np.sqrt(np.mean(out ** 2) + 1e-20)


def slow_noise(rng, count, rate, low=0.0, high=1.0):
    """Periodic smooth random curve with features near `rate` Hz."""
    freq = np.fft.rfftfreq(count, 1 / SR)
    spectrum = np.exp(-((freq / rate) ** 2)) * np.exp(2j * np.pi * rng.random(len(freq)))
    spectrum[0] = 0
    out = np.fft.irfft(spectrum, count)
    out = out / (np.std(out) + 1e-12)
    return low + (high - low) * np.clip(0.5 + out * 0.22, 0, 1)


def grains(rng, count, density, tau, low, high, envelope=None):
    """Sparse random crackle: `density` grains per second, band limited."""
    out = np.zeros(count)
    total = rng.poisson(density * count / SR)
    for _ in range(total):
        at = rng.integers(0, count)
        if envelope is not None and rng.random() > envelope[at]:
            continue
        size = min(seconds(tau * 6), count)
        freq = np.exp(rng.uniform(np.log(low), np.log(high)))
        t = times(size)
        grain = np.sin(2 * np.pi * freq * t + rng.random() * 6.28) * np.exp(-t / (tau * rng.uniform(0.5, 1.5)))
        grain *= rng.pareto(2.5) * 0.3 + 0.15
        index = (at + np.arange(size)) % count
        np.add.at(out, index, grain)
    return out


# --- oscillators ------------------------------------------------------------


@numba.njit(cache=True)
def _blep(t, dt):
    if t < dt:
        t /= dt
        return t + t - t * t - 1.0
    if t > 1.0 - dt:
        t = (t - 1.0) / dt
        return t * t + t + t + 1.0
    return 0.0


@numba.njit(cache=True)
def _saw(freq, phase, sr):
    out = np.empty(len(freq))
    p = phase
    for i in range(len(freq)):
        dt = freq[i] / sr
        out[i] = 2.0 * p - 1.0 - _blep(p, dt)
        p += dt
        if p >= 1.0:
            p -= 1.0
    return out


@numba.njit(cache=True)
def _pulse(freq, width, phase, sr):
    out = np.empty(len(freq))
    p = phase
    for i in range(len(freq)):
        dt = freq[i] / sr
        value = 1.0 if p < width[i] else -1.0
        value += _blep(p, dt)
        q = p - width[i]
        if q < 0.0:
            q += 1.0
        value -= _blep(q, dt)
        out[i] = value
        p += dt
        if p >= 1.0:
            p -= 1.0
    return out


def _curve(value, count):
    return np.full(count, float(value)) if np.isscalar(value) else np.asarray(value, dtype=np.float64)


def saw(freq, count, phase=0.0):
    return _saw(_curve(freq, count), phase % 1.0, SR)


def pulse(freq, count, width=0.5, phase=0.0):
    return _pulse(_curve(freq, count), _curve(width, count), phase % 1.0, SR)


def sine(freq, count, phase=0.0):
    return np.sin(2 * np.pi * (np.cumsum(_curve(freq, count)) / SR) + phase)


def sweep(start, end, count, tau):
    """Exponential glide of a frequency curve."""
    return end + (start - end) * np.exp(-times(count) / tau)


# --- filters ----------------------------------------------------------------


def _edge(freq):
    return float(np.clip(freq, 5.0, SR * 0.49))


def lowpass(x, freq, order=2):
    return signal.sosfilt(signal.butter(order, _edge(freq), "low", fs=SR, output="sos"), x, axis=0)


def highpass(x, freq, order=2):
    return signal.sosfilt(signal.butter(order, _edge(freq), "high", fs=SR, output="sos"), x, axis=0)


def bandpass(x, low, high, order=2):
    sos = signal.butter(order, [_edge(low), _edge(high)], "band", fs=SR, output="sos")
    return signal.sosfilt(sos, x, axis=0)


def periodic(filter_function, x, *args, **kwargs):
    """Filters a loop without a transient: runs two turns, keeps the second."""
    twice = np.concatenate([x, x], axis=0)
    return filter_function(twice, *args, **kwargs)[len(x):]


def _biquad(b, a):
    return np.array([[b[0] / a[0], b[1] / a[0], b[2] / a[0], 1.0, a[1] / a[0], a[2] / a[0]]])


def peaking(x, freq, gain_db, q=1.0):
    amp = 10 ** (gain_db / 40)
    w = 2 * np.pi * _edge(freq) / SR
    alpha = np.sin(w) / (2 * q)
    b = [1 + alpha * amp, -2 * np.cos(w), 1 - alpha * amp]
    a = [1 + alpha / amp, -2 * np.cos(w), 1 - alpha / amp]
    return signal.sosfilt(_biquad(b, a), x, axis=0)


def shelf(x, freq, gain_db, high=True):
    amp = 10 ** (gain_db / 40)
    w = 2 * np.pi * _edge(freq) / SR
    alpha = np.sin(w) / 2 * np.sqrt(2)
    c, root = np.cos(w), 2 * np.sqrt(amp) * alpha
    s = 1.0 if high else -1.0
    b = [amp * ((amp + 1) + s * (amp - 1) * c + root), -2 * s * amp * ((amp - 1) + s * (amp + 1) * c),
         amp * ((amp + 1) + s * (amp - 1) * c - root)]
    a = [(amp + 1) - s * (amp - 1) * c + root, 2 * s * ((amp - 1) - s * (amp + 1) * c),
         (amp + 1) - s * (amp - 1) * c - root]
    return signal.sosfilt(_biquad(b, a), x, axis=0)


@numba.njit(cache=True)
def _svf(x, cutoff, q, mode, sr):
    """Topology-preserving state variable filter, coefficients per sample."""
    out = np.empty(len(x))
    ic1 = 0.0
    ic2 = 0.0
    for i in range(len(x)):
        g = np.tan(np.pi * min(cutoff[i], sr * 0.45) / sr)
        k = 1.0 / q[i]
        a1 = 1.0 / (1.0 + g * (g + k))
        a2 = g * a1
        a3 = g * a2
        v3 = x[i] - ic2
        v1 = a1 * ic1 + a2 * v3
        v2 = ic2 + a2 * ic1 + a3 * v3
        ic1 = 2.0 * v1 - ic1
        ic2 = 2.0 * v2 - ic2
        if mode == 0:
            out[i] = v2
        elif mode == 1:
            out[i] = v1 * k
        else:
            out[i] = x[i] - k * v1 - v2
    return out


def moving_filter(x, cutoff, q=0.8, mode="low"):
    """Low, band or high pass whose cutoff may change every sample."""
    kind = {"low": 0, "band": 1, "high": 2}[mode]
    return _svf(np.asarray(x, dtype=np.float64), _curve(cutoff, len(x)), _curve(q, len(x)), kind, SR)


@numba.njit(cache=True)
def _ladder(x, cutoff, resonance, sr):
    """Four-pole ladder with soft clipping: warm synth bass and leads."""
    out = np.empty(len(x))
    s1 = s2 = s3 = s4 = 0.0
    for i in range(len(x)):
        g = 1.0 - np.exp(-2.0 * np.pi * min(cutoff[i], sr * 0.3) / sr)
        u = np.tanh(x[i] - 4.0 * resonance[i] * s4)
        s1 += g * (u - s1)
        s2 += g * (s1 - s2)
        s3 += g * (s2 - s3)
        s4 += g * (s3 - s4)
        out[i] = s4
    return out


def ladder(x, cutoff, resonance=0.2):
    count = len(x)
    return _ladder(np.asarray(x, dtype=np.float64), _curve(cutoff, count), _curve(resonance, count), SR)


# --- physical models --------------------------------------------------------


def modal(count, freqs, taus, gains, rng=None, attack=0.0005):
    """Struck object: sum of decaying partials."""
    t = times(count)
    out = np.zeros(count)
    for f, tau, gain in zip(freqs, taus, gains):
        if f < SR * 0.47:
            phase = 0.0 if rng is None else rng.random() * 2 * np.pi
            out += gain * np.sin(2 * np.pi * f * t + phase) * np.exp(-t / tau)
    return out * np.minimum(t / attack, 1.0)


@numba.njit(cache=True)
def _string(excite, period, damp, decay, count):
    """Karplus-Strong loop with fractional delay and one-pole damping."""
    size = int(period) + 3
    line = np.zeros(size)
    out = np.empty(count)
    whole = int(period - 0.5)
    frac = period - 0.5 - whole
    ap = (1.0 - frac) / (1.0 + frac)
    last_in = 0.0
    last_out = 0.0
    low = 0.0
    write = 0
    for i in range(count):
        read = (write - whole) % size
        value = line[read]
        allpassed = ap * value + last_in - ap * last_out
        last_in = value
        last_out = allpassed
        low = (1.0 - damp) * allpassed + damp * low
        fresh = low * decay
        if i < len(excite):
            fresh += excite[i]
        line[write] = fresh
        out[i] = fresh
        write = (write + 1) % size
    return out


def string(freq, duration, rng, brightness=0.5, tau=1.6, pick=0.18, noise=1.0):
    """Plucked string. brightness 0..1, tau seconds of ring, pick position."""
    period = SR / freq
    size = max(int(period), 4)
    burst = rng.uniform(-1, 1, size) * noise + (1 - noise) * np.linspace(1, -1, size)
    burst = lowpass(burst, 900 + 9000 * brightness, 1)
    offset = max(int(period * pick), 1)
    comb = burst.copy()
    comb[offset:] -= burst[:-offset] * 0.9
    decay = np.exp(-period / SR / tau)
    # Damping lowers the pitch a little; compensate the loop length.
    damp = 0.52 - 0.47 * brightness
    lag = damp / (1.0 - damp)
    return _string(comb, max(period - lag, 3.0), damp, decay, seconds(duration))


# --- space ------------------------------------------------------------------


def room_ir(rng, size=1.2, bright=0.5, predelay=0.012, early=6, spread=0.03):
    """Stereo impulse response: early reflections plus a dense decaying tail."""
    count = seconds(size * 1.35 + predelay)
    out = np.zeros((count, 2))
    t = times(count)
    for channel in range(2):
        tail = np.zeros(count)
        for low, high, share in ((60, 300, 1.05), (300, 1500, 1.0), (1500, 5000, 0.62 + bright * 0.25),
                                 (5000, 14000, 0.28 + bright * 0.35)):
            noise = bandpass(rng.standard_normal(count), low, high, 1)
            tail += noise * np.exp(-t * 6.9 / (size * share))
        tail *= np.clip((t - predelay) / 0.02, 0, 1)
        out[:, channel] = tail
        for _ in range(early):
            at = seconds(predelay * 0.5 + rng.random() * spread)
            out[at, channel] += rng.uniform(0.5, 1.0) * rng.choice([-1, 1]) * 6
    return out / np.sqrt(np.sum(out ** 2, axis=0, keepdims=True))


def spring_ir(rng, size=2.2):
    """Dispersive springs: every echo is a small downward chirp."""
    count = seconds(size)
    out = np.zeros((count, 2))
    for channel in range(2):
        for spring in range(3):
            trip = rng.uniform(0.033, 0.046)
            for echo in range(1, 26):
                size_echo = seconds(0.006 + 0.0035 * echo)
                t = times(size_echo)
                rate = 4200 * np.exp(-t / (0.0045 + 0.0016 * echo)) + 240
                chirp = np.sin(2 * np.pi * np.cumsum(rate) / SR)
                chirp *= np.hanning(size_echo) * 0.80 ** echo * (-1) ** (echo + spring)
                at = seconds(trip * echo)
                if at + size_echo < count:
                    out[at:at + size_echo, channel] += chirp
    return out / np.sqrt(np.sum(out ** 2, axis=0, keepdims=True))


def convolve(x, ir, wrap=False):
    """Stereo convolution. wrap=True keeps loops seamless."""
    if x.ndim == 1:
        x = np.repeat(x[:, None], 2, axis=1)
    if ir.ndim == 1:
        ir = np.repeat(ir[:, None], 2, axis=1)
    if not wrap:
        return np.stack([signal.fftconvolve(x[:, c], ir[:, c]) for c in range(2)], axis=1)
    count = len(x)
    folded = np.zeros((count, 2))
    for start in range(0, len(ir), count):
        part = ir[start:start + count]
        folded[:len(part)] += part
    return np.fft.irfft(np.fft.rfft(x, axis=0) * np.fft.rfft(folded, axis=0), count, axis=0)


def echo(x, delay, feedback=0.35, times_=5, dull=4500.0):
    """Tempo echo with darker repeats; output is longer than the input."""
    out = np.concatenate([x, np.zeros((seconds(delay) * times_,) + x.shape[1:])])
    repeat = x
    for i in range(1, times_ + 1):
        repeat = lowpass(repeat, dull, 1) * feedback
        at = seconds(delay) * i
        out[at:at + len(repeat)] += repeat
    return out


def pan(x, position):
    """Constant-power pan, -1 left .. 1 right."""
    angle = (np.clip(position, -1, 1) + 1) * np.pi / 4
    left, right = np.cos(angle), np.sin(angle)
    if x.ndim == 1:
        return np.stack([x * left, x * right], axis=1)
    return x * np.stack([np.broadcast_to(left, len(x)), np.broadcast_to(right, len(x))], axis=1) * 1.414


def widen(rng, x, amount=0.012, depth=0.0016, rate=0.6):
    """Chorus: mono in, wide stereo out."""
    count = len(x)
    t = times(count)
    grid = np.arange(count, dtype=np.float64)
    sides = []
    for channel in range(2):
        phase = rng.random() * 6.28 + channel * 1.9
        delay = (amount + depth * np.sin(2 * np.pi * rate * (1 + 0.13 * channel) * t + phase)) * SR
        sides.append(np.interp(grid - delay, grid, x, left=0.0))
    wet = np.stack(sides, axis=1)
    return (np.repeat(x[:, None], 2, axis=1) * 0.75 + wet * 0.75)


# --- dynamics and loudness --------------------------------------------------


@numba.njit(cache=True)
def _follow(level, attack, release):
    out = np.empty(len(level))
    state = 0.0
    for i in range(len(level)):
        k = attack if level[i] > state else release
        state += k * (level[i] - state)
        out[i] = state
    return out


def compress(x, threshold=-18.0, ratio=3.0, attack=0.008, release=0.12, key=None, makeup=0.0):
    """Feed-forward compressor; `key` lets another signal drive it."""
    source = x if key is None else key
    level = np.max(np.abs(source), axis=1) if source.ndim == 2 else np.abs(source)
    env = _follow(level, 1 - np.exp(-1 / (attack * SR)), 1 - np.exp(-1 / (release * SR)))
    over = np.maximum(20 * np.log10(np.maximum(env, 1e-6)) - threshold, 0)
    gain = db(-over * (1 - 1 / ratio) + makeup)
    return x * (gain[:, None] if x.ndim == 2 else gain)


@numba.njit(cache=True)
def _limit_gain(need, look, release):
    """Look-ahead minimum with an exponential recovery."""
    n = len(need)
    out = np.empty(n)
    state = 1.0
    for i in range(n):
        low = 1.0
        for j in range(i, min(i + look, n)):
            if need[j] < low:
                low = need[j]
        if low < state:
            state += (low - state) * 0.08
            if state < low:
                state = low
        else:
            state += (low - state) * release
        out[i] = min(state, 1.0)
    return out


def limit(x, ceiling=-1.2):
    top = db(ceiling)
    level = np.max(np.abs(x), axis=1) if x.ndim == 2 else np.abs(x)
    need = np.minimum(1.0, top / np.maximum(level, 1e-9))
    gain = _limit_gain(need, 90, 1 - np.exp(-1 / (0.09 * SR)))
    out = x * (gain[:, None] if x.ndim == 2 else gain)
    return np.clip(out, -top, top)


def loudness(x):
    """Integrated loudness (ITU-R BS.1770-4) in LUFS."""
    if x.ndim == 1:
        x = x[:, None]
    x = _k_weight(x)
    block, step = seconds(0.4), seconds(0.1)
    if len(x) < block:
        x = np.concatenate([x, np.zeros((block - len(x), x.shape[1]))])
    power = np.concatenate([np.zeros((1, x.shape[1])), np.cumsum(x ** 2, axis=0)])
    starts = np.arange(0, len(x) - block + 1, step)
    energy = ((power[starts + block] - power[starts]) / block).sum(axis=1)
    level = -0.691 + 10 * np.log10(np.maximum(energy, 1e-12))
    loud = energy[level > -70]
    if len(loud) == 0:
        return -70.0
    gate = -0.691 + 10 * np.log10(loud.mean()) - 10
    kept = energy[(level > -70) & (level > gate)]
    return float(-0.691 + 10 * np.log10(kept.mean()))


def _k_weight(x):
    # Pre-filter and RLB coefficients re-derived for 44.1 kHz.
    f0, gain, q = 1681.974450955533, 3.999843853973347, 0.7071752369554196
    k = np.tan(np.pi * f0 / SR)
    vh, vb = 10 ** (gain / 20), 10 ** (gain / 20 * 0.4996667741545416)
    a0 = 1 + k / q + k * k
    shelf_ = [[(vh + vb * k / q + k * k) / a0, 2 * (k * k - vh) / a0, (vh - vb * k / q + k * k) / a0,
               1.0, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0]]
    f0, q = 38.13547087602444, 0.5003270373238773
    k = np.tan(np.pi * f0 / SR)
    a0 = 1 + k / q + k * k
    high = [[1.0, -2.0, 1.0, 1.0, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0]]
    return signal.sosfilt(np.array(shelf_ + high), x, axis=0)


def to_loudness(x, target, ceiling=-1.2):
    """Scales to a loudness, then limits what sticks out."""
    for _ in range(3):
        x = limit(x * db(target - loudness(x)), ceiling)
    return x


# --- files ------------------------------------------------------------------


def write_wav(path, x, loop=False, rate=SR):
    """16-bit PCM. loop=True adds a `smpl` chunk that Godot imports as a
    forward loop over the whole file. `rate` may differ from SR to say "this
    was recorded faster or slower"."""
    x = np.asarray(x)
    channels = 1 if x.ndim == 1 else x.shape[1]
    noise = np.random.default_rng(7).random(x.shape) - np.random.default_rng(8).random(x.shape)
    data = np.clip(np.round(x * 32767 + noise * 0.5), -32768, 32767).astype("<i2").tobytes()
    chunks = b"fmt " + struct.pack("<IHHIIHH", 16, 1, channels, rate, rate * channels * 2, channels * 2, 16)
    if loop:
        period = int(1e9 / rate)
        chunks += b"smpl" + struct.pack("<I9I6I", 60, 0, 0, period, 60, 0, 0, 0, 1, 0,
                                        0, 0, 0, len(x) - 1, 0, 0)
    chunks += b"data" + struct.pack("<I", len(data)) + data
    path = pathlib.Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(b"RIFF" + struct.pack("<I", 4 + len(chunks)) + b"WAVE" + chunks)


def write_ogg(path, x, quality=5.0):
    x = np.asarray(x)
    channels = 1 if x.ndim == 1 else x.shape[1]
    path = pathlib.Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    command = ["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", str(channels),
               "-i", "-", "-c:a", "libvorbis", "-q:a", str(quality), "-map_metadata", "-1",
               "-fflags", "+bitexact", "-flags:a", "+bitexact", "-serial_offset", "1", str(path)]
    subprocess.run(command, input=np.asarray(x, dtype="<f4").tobytes(), check=True)
