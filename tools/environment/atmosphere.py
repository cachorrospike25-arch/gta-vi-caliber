#!/usr/bin/env python3
"""Precomputes the clear sky of Ilhavera (original generator, output is ours).

Simulates sunlight through a spherical atmosphere (Rayleigh + sea haze +
ozone, 24 wavelengths, single scattering plus an isotropic estimate of all
higher orders) and writes:

  game/environment/sky/atmosphere.exr      half-float atlas read by the sky shader
  game/environment/sky/atmosphere_table.gd the same physics as small CPU tables

Needs numpy only. Run from the repository root:
  python3 tools/environment/atmosphere.py

Atlas layout: one tile per sun elevation, 8 columns; each tile is 32 x 64
texels: x = azimuth from the sun (0..180 deg), y = view elevation with
v = sqrt(elevation / 90 deg). The top half of the image holds Rayleigh plus
multiple scattering, the bottom half single Mie scattering without its phase
function (the shader multiplies it, so the glow around the sun stays sharp).
Every tile is divided by the mean radiance of its own sky (table SKY), so
deep twilight keeps full half-float precision and the game sets the level.
"""

import pathlib
import struct

import numpy as np

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "game/environment/sky"

SUN_ELEVATIONS = np.array(
    [-18, -15, -12, -10, -8, -7, -6, -5, -4, -3, -2.25, -1.5, -1, -0.5, 0, 0.5,
     1, 1.5, 2.25, 3, 4, 5, 6.5, 8, 10, 12.5, 15, 18, 22, 27, 33, 40, 48, 57,
     67, 78, 90, 90, 90, 90], dtype=np.float64)
COLUMNS = 8
TILE_W, TILE_H = 32, 64

LUMA = np.array([0.2126, 0.7152, 0.0722])

GROUND = 6360e3
TOP = 6460e3
CAMERA_HEIGHT = 60.0
RAYLEIGH_HEIGHT = 8000.0
# Tropical maritime haze: optical depth 0.09 at 550 nm, most of it low.
MIE_HEIGHT = 1300.0
MIE_DEPTH = 0.09
MIE_ANGSTROM = 0.7
MIE_ALBEDO = 0.94
MIE_G = 0.76
GROUND_ALBEDO = 0.12
OZONE_DOBSON = 310.0

# Measured physical data, 360..830 nm every 10 nm.
SOLAR = np.array([
    1.11776, 1.14259, 1.01249, 1.14716, 1.72765, 1.73054, 1.6887, 1.61253,
    1.91198, 2.03474, 2.02042, 2.02212, 1.93377, 1.95809, 1.91686, 1.8298,
    1.8685, 1.8931, 1.85149, 1.8504, 1.8341, 1.8345, 1.8147, 1.78158, 1.7533,
    1.6965, 1.68194, 1.64654, 1.6048, 1.52143, 1.55622, 1.5113, 1.474, 1.4482,
    1.41018, 1.36775, 1.34188, 1.31429, 1.28303, 1.26758, 1.2367, 1.2082,
    1.18737, 1.14683, 1.12362, 1.1058, 1.07124, 1.04992])
OZONE = np.array([
    1.18e-27, 2.182e-28, 2.818e-28, 6.636e-28, 1.527e-27, 2.763e-27, 5.52e-27,
    8.451e-27, 1.582e-26, 2.316e-26, 3.669e-26, 4.924e-26, 7.752e-26,
    9.016e-26, 1.48e-25, 1.602e-25, 2.139e-25, 2.755e-25, 3.091e-25, 3.5e-25,
    4.266e-25, 4.672e-25, 4.398e-25, 4.701e-25, 5.019e-25, 4.305e-25,
    3.74e-25, 3.215e-25, 2.662e-25, 2.238e-25, 1.852e-25, 1.473e-25,
    1.209e-25, 9.423e-26, 7.455e-26, 6.566e-26, 5.105e-26, 4.15e-26,
    4.228e-26, 3.237e-26, 2.451e-26, 2.801e-26, 2.534e-26, 1.624e-26,
    1.465e-26, 2.078e-26, 1.383e-26, 7.105e-27])

WAVE = np.linspace(385.0, 740.0, 24)
_TABLE_WAVE = np.arange(360.0, 840.0, 10.0)
SUN = np.interp(WAVE, _TABLE_WAVE, SOLAR)
BETA_R = 1.24062e-6 * (WAVE / 1000.0) ** -4.0
BETA_M_EXT = MIE_DEPTH / MIE_HEIGHT * (WAVE / 550.0) ** -MIE_ANGSTROM
BETA_M = BETA_M_EXT * MIE_ALBEDO
BETA_O = np.interp(WAVE, _TABLE_WAVE, OZONE) * OZONE_DOBSON * 2.687e20 / 15000.0


def cie_xyz(wave):
    """Multi-lobe fit of the CIE 1931 observer (Wyman, Sloan, Shirley 2013)."""

    def lobe(center, left, right):
        width = np.where(wave < center, left, right)
        return np.exp(-0.5 * ((wave - center) * width) ** 2)

    x = 1.056 * lobe(599.8, 0.0264, 0.0323) + 0.362 * lobe(442.0, 0.0624, 0.0374)
    x -= 0.065 * lobe(501.1, 0.0490, 0.0382)
    y = 0.821 * lobe(568.8, 0.0213, 0.0247) + 0.286 * lobe(530.9, 0.0613, 0.0322)
    z = 1.217 * lobe(437.0, 0.0845, 0.0278) + 0.681 * lobe(459.0, 0.0385, 0.0725)
    return np.stack([x, y, z])


XYZ_TO_RGB = np.array([
    [3.2406, -1.5372, -0.4986], [-0.9689, 1.8758, 0.0415], [0.0557, -0.2040, 1.0570]])
_TO_RGB = XYZ_TO_RGB @ (cie_xyz(WAVE) * SUN)
# White is the sun above the air, so every colour below is caused by the air.
_TO_RGB /= _TO_RGB.sum(axis=1, keepdims=True)


def to_rgb(spectrum):
    """Spectral values (relative to the sun) in the last axis to linear RGB."""
    return spectrum @ _TO_RGB.T


def densities(height):
    height = np.maximum(height, 0.0)
    rayleigh = np.exp(-height / RAYLEIGH_HEIGHT)
    mie = np.exp(-height / MIE_HEIGHT)
    ozone = np.maximum(1.0 - np.abs(height - 25000.0) / 15000.0, 0.0)
    return rayleigh, mie, ozone


def extinction(height):
    rayleigh, mie, ozone = densities(height)
    return (rayleigh[..., None] * BETA_R + mie[..., None] * BETA_M_EXT
            + ozone[..., None] * BETA_O)


def distance_to(radius, r, mu):
    """Distance along a ray (zenith cosine mu, start radius r) to a sphere."""
    disc = np.maximum(r * r * (mu * mu - 1.0) + radius * radius, 0.0)
    return np.maximum(-r * mu + np.sqrt(disc), 0.0)


def hits_ground(r, mu):
    return (mu < 0.0) & (r * r * (mu * mu - 1.0) + GROUND * GROUND >= 0.0)


# --- transmittance to the top of the atmosphere, tabulated on (height, mu) ---
T_HEIGHTS = np.concatenate([np.linspace(0.0, 3.0, 24) ** 2 * 1000.0,
                            np.linspace(10e3, TOP - GROUND, 40)])
T_MUS = np.sin(np.radians(np.concatenate([
    np.linspace(-12.0, 12.0, 145), np.linspace(12.5, 90.0, 80)])))


def build_transmittance():
    r = (GROUND + T_HEIGHTS)[:, None]
    mu = T_MUS[None, :]
    length = distance_to(TOP, r, mu)
    steps = 160
    t = (np.arange(steps) + 0.5) / steps
    warp = t * t * (3.0 - 2.0 * t) * 0.35 + t * 0.65
    edges = np.arange(steps + 1) / steps
    edges = edges * edges * (3.0 - 2.0 * edges) * 0.35 + edges * 0.65
    depth = np.zeros((len(T_HEIGHTS), len(T_MUS), len(WAVE)))
    for i in range(steps):
        s = warp[i] * length
        radius = np.sqrt(r * r + s * s + 2.0 * r * s * mu)
        depth += extinction(radius - GROUND) * ((edges[i + 1] - edges[i]) * length)[..., None]
    result = np.exp(-depth)
    result[np.broadcast_to(hits_ground(r, mu), result.shape[:2])] = 0.0
    return result


T_TABLE = build_transmittance()


def transmittance(height, mu):
    """Bilinear lookup with a soft edge for the half-degree solar disc."""
    h = np.interp(height, T_HEIGHTS, np.arange(len(T_HEIGHTS)))
    m = np.interp(mu, T_MUS, np.arange(len(T_MUS)))
    h0 = np.minimum(h.astype(int), len(T_HEIGHTS) - 2)
    m0 = np.minimum(m.astype(int), len(T_MUS) - 2)
    fh, fm = (h - h0)[..., None], (m - m0)[..., None]
    low = T_TABLE[h0, m0] * (1 - fm) + T_TABLE[h0, m0 + 1] * fm
    high = T_TABLE[h0 + 1, m0] * (1 - fm) + T_TABLE[h0 + 1, m0 + 1] * fm
    return low * (1 - fh) + high * fh


# --- multiple scattering (isotropic, geometric series over all orders) --------
MS_HEIGHTS = np.linspace(0.0, 1.0, 20) ** 2 * (TOP - GROUND - 1000.0)
MS_MUS = np.sin(np.radians(np.concatenate([
    np.linspace(-20, 10, 41), np.linspace(12, 90, 20)])))


def build_multiple():
    golden = np.pi * (3.0 - np.sqrt(5.0))
    count = 96
    index = np.arange(count) + 0.5
    z = 1.0 - 2.0 * index / count
    phi = golden * index
    ring = np.sqrt(1.0 - z * z)
    directions = np.stack([ring * np.cos(phi), z, ring * np.sin(phi)], axis=-1)
    psi = np.zeros((len(MS_HEIGHTS), len(MS_MUS), len(WAVE)))
    steps = 28
    for ih, height in enumerate(MS_HEIGHTS):
        r = GROUND + height
        view_mu = directions[:, 1]
        ground = hits_ground(r, view_mu)
        to_ground = -r * view_mu - np.sqrt(
            np.maximum(r * r * (view_mu ** 2 - 1.0) + GROUND ** 2, 0.0))
        length = np.where(ground, to_ground, distance_to(TOP, r, view_mu))
        for im, mu_s in enumerate(MS_MUS):
            sun = np.array([np.sqrt(1.0 - mu_s * mu_s), mu_s, 0.0])
            second = np.zeros((count, len(WAVE)))
            transfer = np.zeros((count, len(WAVE)))
            through = np.ones((count, len(WAVE)))
            for i in range(steps):
                a, b = (i / steps) ** 1.6, ((i + 1) / steps) ** 1.6
                s = 0.5 * (a + b) * length
                ds = (b - a) * length
                radius = np.sqrt(r * r + s * s + 2.0 * r * s * view_mu)
                up = (np.array([0.0, r, 0.0]) + directions * s[:, None]) / radius[:, None]
                h = radius - GROUND
                rayleigh, mie, _ = densities(h)
                scatter = rayleigh[:, None] * BETA_R + mie[:, None] * BETA_M
                extinct = extinction(h)
                step_t = np.exp(-extinct * ds[:, None])
                weight = through * (1.0 - step_t) / np.maximum(extinct, 1e-12)
                lit = transmittance(h, up @ sun)
                second += weight * scatter * lit / (4.0 * np.pi)
                transfer += weight * scatter
                through *= step_t
            floor = through * ground[:, None]
            up = np.array([0.0, r, 0.0]) + directions * length[:, None]
            up /= np.linalg.norm(up, axis=1, keepdims=True)
            cosine = np.maximum(up @ sun, 0.0)
            second += (floor * GROUND_ALBEDO / np.pi * cosine[:, None]
                       * transmittance(np.zeros(count), up @ sun))
            factor = transfer.mean(axis=0)
            psi[ih, im] = second.mean(axis=0) / (1.0 - factor)
    return psi


MS_TABLE = build_multiple()


def multiple(height, mu):
    h = np.interp(height, MS_HEIGHTS, np.arange(len(MS_HEIGHTS)))
    m = np.interp(mu, MS_MUS, np.arange(len(MS_MUS)))
    h0 = np.minimum(h.astype(int), len(MS_HEIGHTS) - 2)
    m0 = np.minimum(m.astype(int), len(MS_MUS) - 2)
    fh, fm = (h - h0)[..., None], (m - m0)[..., None]
    low = MS_TABLE[h0, m0] * (1 - fm) + MS_TABLE[h0, m0 + 1] * fm
    high = MS_TABLE[h0 + 1, m0] * (1 - fm) + MS_TABLE[h0 + 1, m0 + 1] * fm
    return low * (1 - fh) + high * fh


def sky(sun_elevation, view_elevation, azimuth, steps=64):
    """Returns (rayleigh + multiple, mie without phase) in RGB."""
    sun_el = np.radians(sun_elevation)
    sun = np.array([np.cos(sun_el), np.sin(sun_el), 0.0])
    ce, se = np.cos(view_elevation), np.sin(view_elevation)
    view = np.stack([ce * np.cos(azimuth), se, ce * np.sin(azimuth)], axis=-1)
    r = GROUND + CAMERA_HEIGHT
    length = distance_to(TOP, r, se)
    cos_theta = view @ sun
    phase_r = 3.0 / (16.0 * np.pi) * (1.0 + cos_theta ** 2)
    shape = view.shape[:-1]
    first = np.zeros(shape + (len(WAVE),))
    second = np.zeros_like(first)
    haze = np.zeros_like(first)
    through = np.ones_like(first)
    for i in range(steps):
        a, b = (i / steps) ** 2.2, ((i + 1) / steps) ** 2.2
        s = 0.5 * (a + b) * length
        ds = (b - a) * length
        radius = np.sqrt(r * r + s * s + 2.0 * r * s * se)
        h = radius - GROUND
        mu_s = (np.array([0.0, r, 0.0]) @ sun + s * cos_theta) / radius
        rayleigh, mie, _ = densities(h)
        extinct = extinction(h)
        step_t = np.exp(-extinct * ds[..., None])
        weight = through * (1.0 - step_t) / np.maximum(extinct, 1e-12)
        lit = transmittance(h, mu_s)
        first += weight * rayleigh[..., None] * BETA_R * lit
        haze += weight * mie[..., None] * BETA_M * lit
        second += weight * (rayleigh[..., None] * BETA_R + mie[..., None] * BETA_M) * multiple(h, mu_s)
        through *= step_t
    smooth = first * phase_r[..., None] + second
    return to_rgb(smooth), to_rgb(haze)


def write_exr(path, image):
    """Minimal uncompressed half-float RGB scanline EXR."""
    height, width, _ = image.shape
    half = np.clip(image, 0.0, 65000.0).astype("<f2")

    def attribute(name, kind, data):
        return name.encode() + b"\0" + kind.encode() + b"\0" + struct.pack("<i", len(data)) + data

    channels = b"".join(
        name + b"\0" + struct.pack("<iBBBBii", 1, 0, 0, 0, 0, 1, 1) for name in (b"B", b"G", b"R"))
    box = struct.pack("<iiii", 0, 0, width - 1, height - 1)
    header = struct.pack("<ii", 20000630, 2)
    header += attribute("channels", "chlist", channels + b"\0")
    header += attribute("compression", "compression", b"\0")
    header += attribute("dataWindow", "box2i", box)
    header += attribute("displayWindow", "box2i", box)
    header += attribute("lineOrder", "lineOrder", b"\0")
    header += attribute("pixelAspectRatio", "float", struct.pack("<f", 1.0))
    header += attribute("screenWindowCenter", "v2f", struct.pack("<ff", 0.0, 0.0))
    header += attribute("screenWindowWidth", "float", struct.pack("<f", 1.0))
    header += b"\0"
    line = width * 2 * 3
    start = len(header) + 8 * height
    offsets = b"".join(struct.pack("<Q", start + y * (line + 8)) for y in range(height))
    rows = b"".join(
        struct.pack("<ii", y, line) + half[y, :, 2].tobytes() + half[y, :, 1].tobytes()
        + half[y, :, 0].tobytes() for y in range(height))
    path.write_bytes(header + offsets + rows)


def hemisphere_irradiance(sun_elevation):
    """Light from the whole clear sky on a horizontal surface (RGB)."""
    el = (np.arange(24) + 0.5) / 24 * np.pi / 2
    az = (np.arange(24) + 0.5) / 24 * np.pi
    ve, va = np.meshgrid(el, az, indexing="ij")
    smooth, haze = sky(sun_elevation, ve, va, 40)
    cos_theta = np.cos(ve) * np.cos(va) * np.cos(np.radians(sun_elevation))
    cos_theta += np.sin(ve) * np.sin(np.radians(sun_elevation))
    g = MIE_G
    phase = (1 - g * g) / (4 * np.pi * (1 + g * g - 2 * g * cos_theta) ** 1.5)
    total = smooth + haze * phase[..., None]
    weight = np.sin(ve) * np.cos(ve) * (np.pi / 2 / 24) * (2 * np.pi / 24)
    return (total * weight[..., None]).sum(axis=(0, 1))


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    rows = len(SUN_ELEVATIONS) // COLUMNS
    half_height = rows * TILE_H
    atlas = np.zeros((half_height * 2, COLUMNS * TILE_W, 3))
    v = np.arange(TILE_H) / (TILE_H - 1)
    view_el = v * v * np.pi / 2
    azimuth = np.arange(TILE_W) / (TILE_W - 1) * np.pi
    ve, va = np.meshgrid(view_el, azimuth, indexing="ij")
    sun_colors, cloud_sun, sky_light, horizon = [], [], [], []
    for index, elevation in enumerate(SUN_ELEVATIONS):
        smooth, haze = sky(elevation, ve, va)
        irradiance = hemisphere_irradiance(elevation)
        level = max(irradiance @ LUMA / np.pi, 1e-12)
        smooth, haze = smooth / level, haze / level
        x, y = index % COLUMNS * TILE_W, index // COLUMNS * TILE_H
        atlas[y:y + TILE_H, x:x + TILE_W] = smooth
        atlas[half_height + y:half_height + y + TILE_H, x:x + TILE_W] = haze
        disc = np.radians(elevation + np.linspace(-0.27, 0.27, 9))
        through = transmittance(np.full(9, CAMERA_HEIGHT), np.sin(disc)).mean(axis=0)
        sun_colors.append(to_rgb(through))
        high = [transmittance(np.full(9, h), np.sin(disc)).mean(axis=0) for h in (1500.0, 2500.0, 4000.0)]
        cloud_sun.append(to_rgb(np.mean(high, axis=0)))
        sky_light.append(irradiance / np.pi)
        g = MIE_G
        cos_theta = np.cos(ve) * np.cos(va) * np.cos(np.radians(elevation))
        cos_theta += np.sin(ve) * np.sin(np.radians(elevation))
        phase = (1 - g * g) / (4 * np.pi * (1 + g * g - 2 * g * cos_theta) ** 1.5)
        total = smooth + haze * phase[..., None]
        band = slice(6, 14)
        horizon.append(total[band].mean(axis=(0, 1)))
    write_exr(OUT / "atmosphere.exr", np.maximum(atlas, 0.0))
    write_table(sun_colors, cloud_sun, sky_light, horizon)
    for name, data in (("sun", sun_colors), ("cloud", cloud_sun), ("sky", sky_light),
                       ("horizon", horizon)):
        print(name)
        for elevation, rgb in list(zip(SUN_ELEVATIONS, data))[::4]:
            print("  %6.1f  %.5f %.5f %.5f" % (elevation, *rgb))


def write_table(sun_colors, cloud_sun, sky_light, horizon):
    def block(name, data, comment):
        lines = ["## " + comment, "const %s: Array[Vector3] = [" % name]
        for rgb in data:
            lines.append("\tVector3(%.6g, %.6g, %.6g)," % tuple(np.maximum(rgb, 0.0)))
        return lines + ["]"]

    lines = [
        "class_name AtmosphereTable",
        "extends RefCounted",
        "## GENERATED by tools/environment/atmosphere.py. Do not edit.",
        "## Clear-air light per unit of sunlight above the atmosphere (linear RGB),",
        "## one entry per sun elevation in ELEVATIONS.",
        "",
        "const COLUMNS: int = %d" % COLUMNS,
        "const TILE_SIZE := Vector2i(%d, %d)" % (TILE_W, TILE_H),
        "const MIE_G: float = %.2f" % MIE_G,
        "## Degrees above the horizon.",
        "const ELEVATIONS: Array[float] = ["]
    lines += ["\t%s," % repr(float(value)) for value in SUN_ELEVATIONS]
    lines += ["]"]
    lines += block("SUN", sun_colors, "Direct sunlight that reaches the ground.")
    lines += block("CLOUD_SUN", cloud_sun, "Direct sunlight at cloud height (1.5 to 4 km).")
    lines += block("SKY", sky_light, "Mean radiance of the sky as seen by flat ground.")
    lines += block("HORIZON", horizon, "Radiance near the horizon, relative to the sky mean.")
    (OUT / "atmosphere_table.gd").write_text("\n".join(lines) + "\n", newline="\n")


if __name__ == "__main__":
    main()
