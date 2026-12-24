#!/usr/bin/env python3
"""Synthesises every sound in audio/. Needs numpy.

    python3 tools/make_sounds.py

All sounds are built from noise and sine sweeps, so nothing here is licensed
from anyone. Change a number, run it again and Godot picks up the new files.
"""
import pathlib
import wave

import numpy as np

RATE = 44100
OUT = pathlib.Path(__file__).resolve().parent.parent / "audio"
rng = np.random.default_rng(11)


def times(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def envelope(seconds, attack, decay):
    """Straight rise, then an exponential fall. Decay is the time to drop to 37%."""
    t = times(seconds)
    shape = np.minimum(t / attack, 1.0) * np.exp(-np.maximum(t - attack, 0.0) / decay)
    tail = min(int(0.01 * RATE), len(t))
    shape[-tail:] *= np.linspace(1.0, 0.0, tail)
    return shape


def tone(seconds, start, end, glide=0.05):
    """A sine whose pitch glides from start to end, in Hz."""
    t = times(seconds)
    pitch = end + (start - end) * np.exp(-t / glide)
    return np.sin(2.0 * np.pi * np.cumsum(pitch) / RATE)


def band_noise(seconds, low, high):
    """Noise between two frequencies, with soft edges. Repeats without a seam."""
    count = int(seconds * RATE)
    spectrum = np.fft.rfft(rng.standard_normal(count))
    octaves = np.log2(np.maximum(np.fft.rfftfreq(count, 1.0 / RATE), 1.0))
    gain = 1.0 / (1.0 + np.exp(-(octaves - np.log2(low)) * 6.0))
    gain *= 1.0 / (1.0 + np.exp((octaves - np.log2(high)) * 6.0))
    noise = np.fft.irfft(spectrum * gain, count)
    return noise / np.std(noise) * 0.25


def whoosh(seconds, *pitches, width=0.8):
    """Noise whose colour moves through the given frequencies."""
    t = times(seconds) / seconds
    centre = np.interp(t, np.linspace(0.0, 1.0, len(pitches)), np.log2(pitches))
    total = np.zeros(len(t))
    for octave in np.arange(7.0, 13.4, 0.4):
        weight = np.exp(-(((octave - centre) / width) ** 2))
        total += weight * band_noise(seconds, 2.0 ** (octave - 0.2), 2.0 ** (octave + 0.2))
    return total


def mix(*layers):
    total = np.zeros(max(len(layer) for layer in layers))
    for layer in layers:
        total[: len(layer)] += layer
    return total


def later(seconds, sound):
    return np.concatenate([np.zeros(int(seconds * RATE)), sound])


def flutter(seconds, per_second, depth):
    """Slow random swelling that repeats without a seam."""
    count = int(seconds * RATE)
    points = rng.uniform(1.0 - depth, 1.0, max(int(seconds * per_second), 2))
    points = np.append(points, points[0])
    spot = np.linspace(0.0, len(points) - 1.0, count, endpoint=False)
    index = spot.astype(int)
    blend = (1.0 - np.cos((spot - index) * np.pi)) * 0.5
    return points[index] * (1.0 - blend) + points[index + 1] * blend


def save(name, sound, peak=0.8):
    sound = sound / np.max(np.abs(sound)) * peak
    with wave.open(str(OUT / f"{name}.wav"), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((sound * 32767.0).astype("<i2").tobytes())


def jump():
    return mix(
        whoosh(0.22, 500, 1700) * envelope(0.22, 0.012, 0.055),
        tone(0.16, 150, 290, 0.06) * envelope(0.16, 0.006, 0.04) * 0.35,
    )


def land():
    return mix(
        tone(0.3, 125, 44, 0.05) * envelope(0.3, 0.002, 0.075),
        band_noise(0.14, 200, 1400) * envelope(0.14, 0.001, 0.035) * 2.0,
        band_noise(0.05, 1500, 5000) * envelope(0.05, 0.001, 0.01) * 0.6,
    )


def slide():
    return whoosh(0.45, 2800, 1300, 750) * envelope(0.45, 0.02, 0.14)


def slide_loop():
    scrape = band_noise(2.0, 350, 1500) + band_noise(2.0, 1500, 3800) * 0.35
    return scrape * flutter(2.0, 14.0, 0.45)


def latch():
    clack = band_noise(0.04, 1700, 6000) * envelope(0.04, 0.0005, 0.007)
    thunk = tone(0.12, 260, 140, 0.03) * envelope(0.12, 0.001, 0.03)
    return mix(
        clack, thunk * 0.7, later(0.045, clack * 0.55),
        whoosh(0.18, 1900, 900) * envelope(0.18, 0.02, 0.05) * 0.4,
    )


def kick():
    thump = np.tanh(tone(0.3, 230, 52, 0.045) * envelope(0.3, 0.001, 0.085) * 2.2)
    return mix(
        thump * 0.8,
        band_noise(0.03, 1200, 5000) * envelope(0.03, 0.0005, 0.006) * 0.8,
        whoosh(0.34, 600, 2700, 900) * envelope(0.34, 0.03, 0.09) * 0.7,
    )


def edge(root=1318.5):
    ring = mix(
        tone(0.6, root, root) * envelope(0.6, 0.002, 0.13),
        later(0.035, tone(0.6, root * 1.5, root * 1.5) * envelope(0.6, 0.002, 0.16)) * 0.8,
        tone(0.4, root * 2.0, root * 2.0) * envelope(0.4, 0.002, 0.07) * 0.3,
    )
    return mix(ring * 0.6, whoosh(0.35, 900, 4200) * envelope(0.35, 0.03, 0.08) * 0.6)


def step():
    return mix(
        band_noise(0.09, 130, rng.uniform(1100, 1700)) * envelope(0.09, 0.001, 0.018),
        tone(0.09, rng.uniform(95, 120), 58, 0.03) * envelope(0.09, 0.001, 0.025) * 0.35,
    )


def pad():
    """A springy note that shoots upwards."""
    spring = tone(0.45, 170, 640, 0.13) * (1.0 + 0.25 * np.sin(2.0 * np.pi * 34.0 * times(0.45)))
    return mix(
        np.tanh(spring * envelope(0.45, 0.004, 0.13) * 1.6) * 0.7,
        tone(0.16, 210, 60, 0.03) * envelope(0.16, 0.001, 0.045) * 0.8,
        whoosh(0.5, 500, 3400) * envelope(0.5, 0.04, 0.14) * 0.8,
    )


def tile():
    """A rush of air over a rising hum."""
    hum = tone(0.55, 95, 330, 0.16) + tone(0.55, 143, 495, 0.16) * 0.5
    return mix(
        whoosh(0.6, 700, 5200, 1500) * envelope(0.6, 0.05, 0.17) * 1.1,
        np.tanh(hum * envelope(0.55, 0.01, 0.16) * 1.8) * 0.5,
        band_noise(0.04, 900, 4000) * envelope(0.04, 0.0005, 0.008) * 0.7,
    )


def wind_loop():
    low = band_noise(4.0, 110, 420) * flutter(4.0, 1.5, 0.5)
    high = band_noise(4.0, 420, 1300) * flutter(4.0, 2.5, 0.7)
    return low + high * 0.6


if __name__ == "__main__":
    for make in [jump, land, slide, slide_loop, latch, kick, edge, wind_loop]:
        save(make.__name__, make())
    save("edge_perfect", edge(1760.0))
    for number in range(1, 5):
        save(f"step_{number}", step())
    # New sounds go last, so the ones above stay exactly as they were.
    for make in [pad, tile]:
        save(make.__name__, make())
