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


def used_up(seconds):
    """As much noise as a sound took that has changed since. Without it, every sound
    made after that one would come out a little different."""
    rng.standard_normal(int(seconds * RATE))


def save_changed(make, seed):
    """Sounds with noise of their own can change and leave all others as they are."""
    global rng
    others, rng = rng, np.random.default_rng(seed)
    save(make.__name__, make(), 0.95)
    rng = others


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


def boom(seconds, pitch, decay, drive=3.0):
    """The low thump under every shot and blast."""
    return np.tanh(tone(seconds, pitch * 3.5, pitch, 0.03) * envelope(seconds, 0.001, decay) * drive)


def crack(seconds, low, high, decay):
    """The sharp part of a shot."""
    return band_noise(seconds, low, high) * envelope(seconds, 0.0005, decay) * 3.0


def rifle():
    return mix(
        crack(0.16, 900, 7000, 0.016),
        crack(0.22, 250, 1600, 0.035) * 0.8,
        boom(0.16, 75, 0.035) * 0.7,
    )


def punch(seconds, start, end, decay, drive=3.5):
    """What you feel in your chest: a hard knock that drops fast, and is driven so far
    that small speakers have something to play too."""
    return np.tanh(tone(seconds, start, end, 0.026) * envelope(seconds, 0.0008, decay) * drive)


def pressed(sound, drive):
    """Holds the peaks down, so all the rest can be louder."""
    return np.tanh(sound / np.max(np.abs(sound)) * drive)


def echoes(seconds, decay):
    """What comes back from the walls. It gets duller while it dies away."""
    return mix(
        band_noise(seconds, 300, 3400) * envelope(seconds, 0.008, decay * 0.45) * 1.6,
        band_noise(seconds, 90, 800) * envelope(seconds, 0.016, decay) * 2.0,
    )


def shotgun():
    """A snap, and right behind it a blow with everything in it: the bark of the barrel, a
    punch in the chest and air that is shoved out of the way. Then a wall far away answers."""
    blow = mix(
        np.tanh(crack(0.6, 170, 3000, 0.056) * 4.2) * 1.2,
        crack(0.12, 900, 9000, 0.011) * 1.3,
        punch(0.6, 340, 62, 0.1, 5.0) * 1.2,
        np.tanh(band_noise(0.6, 45, 230) * envelope(0.6, 0.004, 0.11) * 7.0) * 0.6,
        tone(0.8, 82, 36, 0.09) * envelope(0.8, 0.004, 0.19) * 0.7,
    )
    far = pressed(mix(
        band_noise(0.5, 130, 1300) * envelope(0.5, 0.006, 0.085) * 2.4,
        tone(0.5, 96, 52, 0.05) * envelope(0.5, 0.006, 0.1),
    ), 1.6)
    return pressed(mix(
        crack(0.05, 1800, 13000, 0.0035) * 2.6,
        later(0.005, blow),
        later(0.04, echoes(1.5, 0.34) * 0.7),
        later(0.17, far * 0.32), later(0.36, far * 0.14),
    ), 2.3)


def shotgun_hit():
    """A wall that takes the whole blast: a thud, and crumbs that rain down."""
    crumbs = np.zeros(int(0.7 * RATE))
    for start in np.sort(rng.uniform(0.0, 1.0, 34)) ** 1.6 * 0.6:
        crumb = crack(0.03, rng.uniform(700, 1600), rng.uniform(2600, 6000), 0.004) * rng.uniform(0.15, 0.6)
        at = int(start * RATE)
        crumbs[at: at + len(crumb)] += crumb * np.exp(-start / 0.3)
    return pressed(mix(
        punch(0.3, 260, 74, 0.05) * 0.9,
        np.tanh(crack(0.3, 260, 3600, 0.03) * 3.0),
        later(0.03, crumbs),
    ), 1.8)


def rocket():
    return mix(
        boom(0.35, 62, 0.08) * 0.9,
        whoosh(0.7, 500, 2600, 900) * envelope(0.7, 0.03, 0.2) * 1.4,
        crack(0.2, 200, 1800, 0.045) * 0.7,
    )


def sparking(seconds, per_second, decay):
    """Sparks that jump more and more rarely."""
    total = np.zeros(int(seconds * RATE))
    spark = band_noise(0.012, 2200, 9500) * envelope(0.012, 0.0003, 0.0018) * 4.0
    for start in np.sort(rng.uniform(0.0, 1.0, int(seconds * per_second))) ** 2.2 * (seconds - 0.02):
        at = int(start * RATE)
        total[at: at + len(spark)] += spark * rng.uniform(0.3, 1.0) * np.exp(-start / decay)
    return total


def rail():
    """A whip, a blow that shakes the floor, and coils that ring down."""
    zap = tone(0.4, 6400, 150, 0.04) + tone(0.4, 9600, 226, 0.036) * 0.5
    coils = np.tanh(3.0 * tone(1.2, 132, 74, 0.35)) + 0.6 * np.tanh(3.0 * tone(1.2, 199, 111, 0.35))
    coils *= 1.0 + 0.7 * np.sin(2.0 * np.pi * np.cumsum(np.linspace(61.0, 23.0, len(coils))) / RATE)
    return pressed(mix(
        crack(0.05, 2500, 14000, 0.0035) * 1.5,
        later(0.013, crack(0.1, 1300, 9000, 0.013) * 1.1),
        np.tanh(zap * envelope(0.4, 0.0004, 0.07) * 3.0) * 0.8,
        np.tanh(crack(0.5, 150, 2300, 0.075) * 3.6) * 1.1,
        punch(0.6, 310, 58, 0.14, 4.5) * 1.1,
        tone(0.9, 84, 41, 0.09) * envelope(0.9, 0.003, 0.19) * 0.5,
        coils * envelope(1.2, 0.02, 0.28) * 0.3,
        later(0.05, sparking(1.0, 70, 0.4) * 0.8),
        later(0.035, echoes(1.1, 0.25) * 0.7),
    ), 2.4)


def rail_hit():
    """Where it goes in: something bursts, and hot metal hisses."""
    return pressed(mix(
        crack(0.05, 1500, 12000, 0.003) * 1.3,
        np.tanh(crack(0.35, 250, 3800, 0.04) * 3.0),
        punch(0.3, 300, 70, 0.06),
        ring(0.5, 1500.0, 0.12) * 0.5,
        later(0.03, band_noise(0.6, 2800, 9000) * envelope(0.6, 0.03, 0.14)),
        later(0.02, sparking(0.6, 60, 0.3) * 0.6),
    ), 2.0)


def desert_eagle():
    """One dry bang that comes back from the far wall."""
    bang = np.tanh(crack(0.22, 420, 6000, 0.03) * 3.8)
    far = band_noise(0.2, 250, 1700) * envelope(0.2, 0.002, 0.035) * 2.2
    return pressed(mix(
        crack(0.04, 2000, 13000, 0.003) * 1.4,
        bang * 1.1,
        punch(0.25, 520, 112, 0.055),
        later(0.062, ring(0.18, 1900.0, 0.035) * 0.35),
        later(0.082, far * 0.5), later(0.15, far * 0.27), later(0.235, far * 0.13),
    ), 2.6)


def grenade():
    return mix(
        np.tanh(tone(0.25, 420, 115, 0.04) * envelope(0.25, 0.001, 0.05) * 2.5) * 0.9,
        crack(0.12, 300, 2200, 0.025) * 0.6,
    )


def plasma():
    bolt = tone(0.18, 1500, 330, 0.035) + tone(0.18, 2260, 500, 0.03) * 0.4
    return mix(
        np.tanh(bolt * envelope(0.18, 0.001, 0.04) * 2.0) * 0.7,
        crack(0.06, 2000, 8000, 0.01) * 0.35,
    )


def explosion():
    rumble = band_noise(1.1, 45, 420) * envelope(1.1, 0.004, 0.26) * 5.0
    return mix(
        np.tanh(rumble) * 0.9,
        boom(0.8, 34, 0.2, 4.0),
        np.tanh(crack(0.5, 500, 5000, 0.06)) * 0.6,
    )


def bounce():
    return mix(
        tone(0.1, 1250, 1180, 0.02) * envelope(0.1, 0.0005, 0.016),
        crack(0.05, 700, 3000, 0.008) * 0.5,
    )


def hit():
    """Tells you that you hit somebody."""
    return mix(
        tone(0.09, 1700, 1500, 0.02) * envelope(0.09, 0.0005, 0.018),
        crack(0.03, 2500, 8000, 0.004) * 0.4,
    )


def hit_hard():
    """The same for a hit that takes half of what they have, or more. It comes a moment
    after the shot, or that would swallow it."""
    return later(0.035, pressed(mix(
        punch(0.26, 420, 88, 0.05, 4.5) * 1.1,
        np.tanh(crack(0.12, 600, 4200, 0.014) * 3.0) * 0.9,
        later(0.012, crack(0.09, 1500, 9000, 0.008) * 0.8),
        tone(0.14, 1480, 1180, 0.03) * envelope(0.14, 0.0005, 0.03) * 0.8,
    ), 1.8))


def hit_head():
    return mix(
        tone(0.2, 2350, 2300, 0.02) * envelope(0.2, 0.0005, 0.04),
        tone(0.2, 3525, 3450, 0.02) * envelope(0.2, 0.0005, 0.03) * 0.5,
        crack(0.03, 2500, 9000, 0.004) * 0.5,
    )


def chime(pitch, decay):
    """A small bright bell."""
    parts = [(1.0, 1.0), (2.0, 0.55), (3.01, 0.3), (4.17, 0.16)]
    return sum(tone(0.7, pitch * ratio, pitch * ratio) * envelope(0.7, 0.0015, decay / ratio ** 0.5) * loud
               for ratio, loud in parts)


def kill():
    """A blow, something that breaks, and three bright notes going up. The notes wait
    until the shot itself has rung out."""
    return pressed(mix(
        punch(0.35, 240, 58, 0.065) * 1.1,
        crack(0.09, 900, 7000, 0.011),
        later(0.05, chime(1046.5, 0.1) * 0.6),
        later(0.105, chime(1568.0, 0.13) * 0.75),
        later(0.165, chime(2093.0, 0.21) * 0.9),
    ), 1.7)


def kill_special():
    """The same for the head and for a stab in the back, with an edge of steel."""
    return pressed(mix(
        punch(0.35, 270, 58, 0.065) * 1.1,
        crack(0.05, 1800, 11000, 0.006) * 1.2, later(0.024, crack(0.08, 1500, 9000, 0.011)),
        ring(0.7, 2790.0, 0.22) * 0.9,
        later(0.05, chime(1318.5, 0.1) * 0.6),
        later(0.1, chime(1975.5, 0.13) * 0.75),
        later(0.15, chime(2637.0, 0.24) * 0.9),
    ), 1.7)


def hurt():
    return mix(
        np.tanh(tone(0.2, 210, 88, 0.04) * envelope(0.2, 0.001, 0.05) * 2.0),
        crack(0.08, 300, 1500, 0.018) * 0.5,
    )


def fall_apart():
    """A handful of tubes hitting the floor."""
    pieces = []
    for i in range(9):
        pitch = rng.uniform(240, 640)
        clonk = tone(0.14, pitch * 1.1, pitch, 0.01) * envelope(0.14, 0.0005, rng.uniform(0.018, 0.04))
        pieces.append(later(0.02 + 0.075 * i * rng.uniform(0.7, 1.3), clonk * rng.uniform(0.35, 1.0)))
    return mix(boom(0.3, 62, 0.07) * 0.9, crack(0.15, 300, 2500, 0.03) * 0.6, *pieces)


def swap():
    return mix(
        crack(0.05, 1200, 4500, 0.008) * 0.6,
        later(0.09, crack(0.06, 900, 5000, 0.01)),
        later(0.09, tone(0.08, 420, 300, 0.02) * envelope(0.08, 0.001, 0.016) * 0.5),
    )


def click():
    return crack(0.04, 1800, 6000, 0.005)


def heal():
    """Two soft notes going up."""
    note = lambda pitch: tone(0.45, pitch * 0.98, pitch, 0.02) * envelope(0.45, 0.006, 0.11)
    return mix(
        note(587.3) + note(1174.7) * 0.25,
        later(0.09, note(880.0) + note(1760.0) * 0.25),
        whoosh(0.3, 900, 3200) * envelope(0.3, 0.08, 0.07) * 0.5,
    )


def heal_back():
    """A bell that swells first, so it does not startle anybody."""
    t = times(1.1)
    swell = np.minimum(t / 0.16, 1.0) * np.exp(-np.maximum(t - 0.16, 0.0) / 0.22)
    swell[-441:] *= np.linspace(1.0, 0.0, 441)
    return sum(tone(1.1, pitch, pitch) * swell * loud for pitch, loud in [(440.0, 1.0), (660.0, 0.6), (1320.0, 0.2)])


def dash():
    """A short, hard rush of air."""
    burst = whoosh(0.4, 700, 3600, 1300, width=0.7) * envelope(0.4, 0.012, 0.09)
    return mix(
        burst * 1.2,
        np.tanh(tone(0.22, 260, 70, 0.05) * envelope(0.22, 0.002, 0.05) * 2.0) * 0.55,
        band_noise(0.05, 900, 5200) * envelope(0.05, 0.0005, 0.01) * 0.6,
    )


def dive():
    """The same rush, torn downwards."""
    rush = whoosh(0.45, 3400, 1500, 380, width=0.8) * envelope(0.45, 0.008, 0.12)
    return mix(
        rush * 1.2,
        np.tanh(tone(0.34, 300, 42, 0.09) * envelope(0.34, 0.002, 0.09) * 2.4) * 0.6,
        band_noise(0.05, 900, 5200) * envelope(0.05, 0.0005, 0.01) * 0.5,
    )


def slam():
    """Two feet that hit the floor from high up, and the dust that comes off it."""
    return mix(
        boom(0.5, 52, 0.11, 2.2) * 0.75,
        np.tanh(tone(0.24, 520, 120, 0.03) * envelope(0.24, 0.0005, 0.05) * 2.4) * 0.6,
        band_noise(0.3, 180, 1600) * envelope(0.3, 0.001, 0.05) * 3.2,
        band_noise(0.06, 1500, 5000) * envelope(0.06, 0.0005, 0.012) * 0.9,
        later(0.04, whoosh(0.5, 1500, 800, 400, width=0.9) * envelope(0.5, 0.03, 0.12) * 0.6),
    )


def ring(seconds, pitch, decay):
    """Thin steel that was struck."""
    total = np.zeros(int(seconds * RATE))
    for ratio, loud in [(1.0, 1.0), (1.61, 0.7), (2.37, 0.45), (3.14, 0.25)]:
        total += tone(seconds, pitch * ratio, pitch * ratio) * envelope(seconds, 0.001, decay / ratio) * loud
    return total * 0.4


def slash():
    """A light blade through the air."""
    return mix(
        whoosh(0.26, 1500, 6200, 2600, width=0.6) * envelope(0.26, 0.035, 0.045),
        ring(0.2, 3300.0, 0.05) * 0.1,
    )


def slash_heavy():
    """The same with the whole arm behind it."""
    return mix(
        whoosh(0.42, 600, 4200, 1000, width=0.75) * envelope(0.42, 0.04, 0.085) * 1.2,
        np.tanh(tone(0.25, 190, 60, 0.05) * envelope(0.25, 0.01, 0.05) * 2.0) * 0.4,
        ring(0.3, 2500.0, 0.08) * 0.12,
    )


def round_the_finger(seconds):
    """One turn of the blade around the finger."""
    return whoosh(seconds, 900, 3400, 1100, width=0.5) * np.sin(np.pi * times(seconds) / seconds) ** 2 * 0.6


def draw_blade():
    """Twice around the finger, then caught."""
    return mix(
        round_the_finger(0.2),
        later(0.17, round_the_finger(0.24)),
        later(0.42, crack(0.05, 1500, 5200, 0.007) * 0.8),
        later(0.42, ring(0.5, 2300.0, 0.16) * 0.7),
    )


def twirl():
    """Three times around it."""
    return mix(
        later(0.1, round_the_finger(0.42)),
        later(0.52, round_the_finger(0.4)),
        later(0.9, round_the_finger(0.36)),
        later(1.28, crack(0.05, 1500, 5200, 0.007) * 0.7),
        later(1.28, ring(0.35, 2300.0, 0.1) * 0.4),
    )


def cut():
    """A blade that found somebody."""
    return mix(
        band_noise(0.18, 1800, 8000) * envelope(0.18, 0.002, 0.028) * 1.3,
        np.tanh(tone(0.16, 240, 90, 0.03) * envelope(0.16, 0.001, 0.035) * 2.0) * 0.6,
        later(0.03, whoosh(0.16, 3600, 1500, width=0.6) * envelope(0.16, 0.01, 0.035) * 0.7),
    )


def scrape():
    """A blade that found a wall."""
    return mix(
        crack(0.06, 2200, 9000, 0.008),
        ring(0.4, 2700.0, 0.09),
        later(0.02, band_noise(0.14, 3000, 9500) * envelope(0.14, 0.01, 0.03) * 0.6),
    )


def warn():
    """A soft knock on wood."""
    return mix(
        tone(0.12, 640, 520, 0.02) * envelope(0.12, 0.002, 0.022),
        tone(0.12, 1290, 1180, 0.02) * envelope(0.12, 0.001, 0.009) * 0.3,
    )


def reveal():
    """A soft ping that comes back once, like from a ship looking for a submarine."""
    ping = mix(
        tone(0.7, 1240, 1175, 0.03) * envelope(0.7, 0.006, 0.13),
        tone(0.7, 1770, 1762, 0.03) * envelope(0.7, 0.004, 0.07) * 0.35,
    )
    return mix(ping, later(0.17, ping * 0.4))


def wind_loop():
    low = band_noise(4.0, 110, 420) * flutter(4.0, 1.5, 0.5)
    high = band_noise(4.0, 420, 1300) * flutter(4.0, 2.5, 0.7)
    return low + high * 0.6


# Loading a gun, and working it between two shots. All of this is quiet in the game.


def load_out():
    return mix(
        crack(0.03, 1800, 6500, 0.005) * 0.9,
        later(0.03, whoosh(0.13, 1700, 700) * envelope(0.13, 0.01, 0.04) * 1.2),
        later(0.11, crack(0.05, 500, 2400, 0.01) * 0.6),
    )


def load_in():
    return mix(
        crack(0.06, 500, 2800, 0.011),
        tone(0.12, 250, 150, 0.02) * envelope(0.12, 0.001, 0.028) * 0.8,
        later(0.05, crack(0.03, 1800, 6500, 0.005) * 0.7),
    )


def load_snap():
    return mix(
        crack(0.04, 1400, 6000, 0.006) * 0.8,
        later(0.035, crack(0.06, 700, 4200, 0.012)),
        later(0.035, tone(0.1, 940, 620, 0.012) * envelope(0.1, 0.001, 0.016) * 0.4),
    )


def pump():
    back = mix(crack(0.07, 450, 3000, 0.013), tone(0.08, 210, 150, 0.02) * envelope(0.08, 0.001, 0.02) * 0.6)
    ahead = mix(crack(0.07, 800, 4600, 0.012), tone(0.08, 340, 230, 0.02) * envelope(0.08, 0.001, 0.02) * 0.6)
    slide_back = whoosh(0.1, 900, 1500) * envelope(0.1, 0.03, 0.04) * 0.5
    return pressed(mix(back, later(0.03, slide_back), later(0.15, ahead * 1.15)), 3.2)


def shot_in():
    return mix(
        whoosh(0.1, 700, 1400) * envelope(0.1, 0.03, 0.03) * 0.7,
        later(0.08, crack(0.05, 900, 4600, 0.008)),
        later(0.08, tone(0.08, 390, 260, 0.02) * envelope(0.08, 0.001, 0.02) * 0.6),
    )


def charge():
    """Light fills the rail gun again: a hum that climbs, and a click at the end."""
    t = times(1.55)
    pitch = 150.0 * 2.0 ** (2.3 * t / t[-1])
    turn = 2.0 * np.pi * np.cumsum(pitch) / RATE
    hum = (np.sin(turn) + 0.4 * np.sin(2.0 * turn) + 0.2 * np.sin(3.0 * turn)) * (0.15 + 0.35 * (t / t[-1]) ** 2)
    hum[-int(0.03 * RATE):] *= np.linspace(1.0, 0.0, int(0.03 * RATE))
    return mix(hum, later(1.54, tone(0.12, 1480, 1400, 0.02) * envelope(0.12, 0.001, 0.025)), later(1.54, crack(0.04, 1500, 6000, 0.006)))


def gate():
    """Through a gate: a breath in, a soft clang and the air on the other side."""
    bell = sum(
        tone(0.9, pitch * 1.02, pitch, 0.02) * envelope(0.9, 0.003, decay) * loud
        for pitch, decay, loud in [(392.0, 0.16, 1.0), (588.0, 0.13, 0.7), (1046.0, 0.09, 0.4), (1568.0, 0.06, 0.25)]
    )
    return mix(
        whoosh(0.16, 500, 4200, width=0.7) * envelope(0.16, 0.12, 0.03) * 0.9,
        later(0.08, bell * 0.55),
        later(0.08, whoosh(0.6, 5200, 1400, 500) * envelope(0.6, 0.01, 0.15) * 1.1),
        later(0.08, tone(0.3, 190, 62, 0.05) * envelope(0.3, 0.002, 0.08) * 0.9),
    )


def launch():
    """One blow on the biggest drum there is, and whoever stood on it is gone."""
    skin = np.tanh((tone(1.0, 150, 58, 0.05) + tone(1.0, 236, 97, 0.04) * 0.5) * envelope(1.0, 0.002, 0.2) * 2.6)
    return mix(
        skin,
        band_noise(0.08, 300, 2600) * envelope(0.08, 0.0005, 0.016) * 2.4,
        later(0.02, whoosh(0.8, 700, 3800, 900) * envelope(0.8, 0.05, 0.2) * 0.9),
    )


def lava_loop():
    """Thick and slow: a deep rumble, and bubbles that burst now and then."""
    seconds = 6.0
    out = band_noise(seconds, 40, 180) * flutter(seconds, 1.2, 0.5) * 1.3
    out = out + band_noise(seconds, 180, 700) * flutter(seconds, 5.0, 0.8) * 0.25
    for number in range(16):
        pitch = 90 + 110 * rng.random()
        bubble = tone(0.16, pitch, pitch * 2.1, 0.05) * envelope(0.16, 0.02, 0.05) * (0.5 + 0.7 * rng.random())
        start = int((number + 0.8 * rng.random()) / 16 * (len(out) - len(bubble)))
        out[start:start + len(bubble)] += bubble
    return out


def abyss_loop():
    """Wind that comes up along a cliff."""
    low = band_noise(8.0, 60, 260) * flutter(8.0, 0.8, 0.5)
    howl = band_noise(8.0, 380, 620) * flutter(8.0, 0.6, 0.9)
    return low + howl * 0.5


def lost():
    """Somebody falls into the clouds: air that rushes away and is gone."""
    away = whoosh(1.3, 2600, 260, 900) * envelope(1.3, 0.03, 0.4)
    return mix(away, tone(1.1, 520, 120, 0.8) * envelope(1.1, 0.05, 0.3) * 0.22)


def burn_up():
    """Somebody falls into lava: a heavy gulp, and then it hisses."""
    gulp = tone(0.4, 170, 46, 0.09) * envelope(0.4, 0.003, 0.1) * 1.5
    hiss = band_noise(1.1, 2600, 9000) * envelope(1.1, 0.03, 0.26) * 0.8
    spit = band_noise(0.9, 700, 3000) * flutter(0.9, 26.0, 0.9) * envelope(0.9, 0.02, 0.22) * 0.8
    return mix(gulp, later(0.05, hiss), later(0.08, spit))


def water_loop():
    """A pool that laps against its walls."""
    seconds = 7.0
    out = band_noise(seconds, 160, 800) * flutter(seconds, 1.6, 0.85) + band_noise(seconds, 900, 3200) * flutter(seconds, 3.0, 0.95) * 0.3
    for number in range(9):
        pitch = 260 + 320 * rng.random()
        plop = tone(0.12, pitch, pitch * 1.9, 0.04) * envelope(0.12, 0.012, 0.035) * (0.25 + 0.3 * rng.random())
        start = int((number + 0.8 * rng.random()) / 9 * (len(out) - len(plop)))
        out[start:start + len(plop)] += plop
    return out


def eaten():
    """Water bursts, two rows of teeth meet, and something heavy goes under."""
    burst = whoosh(0.5, 500, 3800, 900) * envelope(0.5, 0.05, 0.14) * 1.2
    snap = mix(
        band_noise(0.12, 1200, 6500) * envelope(0.12, 0.001, 0.022) * 1.6,
        tone(0.3, 210, 58, 0.05) * envelope(0.3, 0.001, 0.09) * 1.5,
    )
    rain = band_noise(1.2, 1400, 7000) * flutter(1.2, 30.0, 0.9) * envelope(1.2, 0.08, 0.32) * 0.45
    gulp = tone(0.5, 150, 44, 0.12) * envelope(0.5, 0.03, 0.14) * 1.2
    return pressed(mix(burst, later(0.2, snap), later(0.25, rain), later(0.42, gulp)), 1.6)


# The katana.


def out_of_the_sheath(seconds):
    """Steel along the inside of a sheath, which rings when it is free."""
    along = band_noise(seconds, 2600, 9500) * envelope(seconds, seconds * 0.7, 0.02) * flutter(seconds, 90, 0.6)
    return mix(along * 1.1, later(seconds * 0.75, ring(0.6, 2150.0, 0.2)))


def katana_draw():
    """Out, around the hand and across."""
    return mix(
        out_of_the_sheath(0.12),
        later(0.1, whoosh(0.3, 700, 3600, 1100, width=0.65) * envelope(0.3, 0.1, 0.07) * 1.3),
    )


def katana_cut():
    """Long and wide, with a hiss that stays in the air as long as its light does."""
    return pressed(mix(
        whoosh(0.4, 700, 5200, 1500, width=0.75) * envelope(0.4, 0.045, 0.07) * 1.2,
        tone(0.2, 260, 90, 0.05) * envelope(0.2, 0.015, 0.045) * 0.35,
        ring(0.4, 1900.0, 0.12) * 0.14,
        later(0.05, band_noise(0.3, 4500, 11000) * envelope(0.3, 0.02, 0.09) * 0.35),
    ), 2.2)


def katana_heavy():
    """Down with everything, and the floor hums along."""
    return pressed(mix(
        whoosh(0.6, 380, 4400, 700, width=0.85) * envelope(0.6, 0.05, 0.12) * 1.3,
        tone(0.45, 170, 46, 0.06) * envelope(0.45, 0.02, 0.11) * 0.8,
        ring(0.6, 1450.0, 0.2) * 0.2,
        later(0.06, band_noise(0.4, 4000, 10000) * envelope(0.4, 0.02, 0.12) * 0.35),
    ), 1.7)


def katana_in():
    """A short slide and a solid click."""
    return pressed(mix(
        band_noise(0.1, 2400, 8000) * envelope(0.1, 0.085, 0.01) * 0.5,
        later(0.1, crack(0.06, 700, 5200, 0.011) * 1.2),
        later(0.1, tone(0.12, 520, 330, 0.012) * envelope(0.12, 0.001, 0.03) * 0.9),
        later(0.1, ring(0.35, 2150.0, 0.09) * 0.35),
    ), 3.0)


def katana_through():
    """Right through somebody. The steel sings while the two halves fall."""
    return pressed(mix(
        crack(0.07, 1800, 9000, 0.01) * 1.1,
        tone(0.3, 190, 48, 0.04) * envelope(0.3, 0.001, 0.07) * 0.9,
        whoosh(0.3, 5200, 2200, 900, width=0.7) * envelope(0.3, 0.004, 0.06) * 1.1,
        ring(0.9, 1780.0, 0.3) * 0.5,
        later(0.02, ring(0.8, 2660.0, 0.22) * 0.3),
    ), 2.4)


def glint(seconds):
    """Light that runs along steel."""
    t = times(seconds)
    swell = np.sin(np.pi * t / seconds) ** 2
    return sum(tone(seconds, pitch, pitch * 1.25, seconds) * swell for pitch in [2480.0, 3720.0, 4960.0]) * 0.12


def katana_ready():
    """Light that runs up to the tip while the sword is over the head."""
    return mix(glint(0.3), later(0.2, ring(0.4, 2480.0, 0.12) * 0.5))


def katana_show():
    """Out, once around the hand, and light along both sides."""
    return mix(
        out_of_the_sheath(0.16) * 0.8,
        later(0.42, round_the_finger(0.42) * 1.6),
        later(1.0, glint(0.45)),
        later(2.35, glint(0.35)),
        later(2.8, glint(0.35)),
    )


# The butterfly knife.


def clack(loud=1.0, pitch=3150.0):
    """One of its handles stops at the other or at the blade."""
    return mix(
        crack(0.04, 1700, 7500, 0.0055),
        tone(0.05, 1250, 900, 0.008) * envelope(0.05, 0.0006, 0.009) * 0.6,
        ring(0.16, pitch, 0.035) * 0.45,
    ) * loud


def knife_draw():
    """The handle flies out, the blade follows, and both handles meet. Then the blade stops."""
    return pressed(mix(
        later(0.11, clack(0.35, 3900.0)),
        later(0.13, round_the_finger(0.2) * 0.5),
        later(0.29, clack(0.4)),
        later(0.32, round_the_finger(0.26) * 0.5),
        later(0.48, clack(0.8, 2700.0)),
        later(0.6, clack(1.0)),
    ), 3.0)


def knife_stab():
    """A quick cut, and the loose handle that comes back to the other one."""
    return mix(
        whoosh(0.2, 1700, 7400, 2700, width=0.55) * envelope(0.2, 0.03, 0.036),
        tone(0.11, 330, 120, 0.03) * envelope(0.11, 0.012, 0.024) * 0.35,
        ring(0.14, 4300.0, 0.035) * 0.09,
        later(0.47, clack(0.16)),
    )


def knife_heavy():
    """The whole arm, and then the whole knife flies around once."""
    return mix(
        pressed(mix(
            whoosh(0.26, 1100, 6800, 2000, width=0.6) * envelope(0.26, 0.02, 0.05) * 1.2,
            tone(0.16, 240, 80, 0.03) * envelope(0.16, 0.006, 0.035) * 0.6,
        ), 2.0),
        later(0.2, round_the_finger(0.3) * 0.25),
        later(0.52, clack(0.3, 2700.0)),
        later(0.65, clack(0.45)),
    )


def knife_flips():
    """Every time something stops while it is being shown off."""
    stops = [(0.18, 0.9), (0.23, 0.45), (0.51, 0.5), (0.53, 1.0), (0.85, 0.5), (3.05, 0.45), (3.12, 0.8), (3.3, 0.6),
            (3.325, 1.0)]
    return pressed(mix(
        *[later(when, clack(loud, 3150.0 - 450.0 * (i % 3))) for i, (when, loud) in enumerate(stops)],
        later(0.05, round_the_finger(0.16) * 0.4),
        later(0.34, round_the_finger(0.22) * 0.6),
        later(0.56, round_the_finger(0.26) * 0.5),
        later(0.9, glint(0.25)),
        later(1.14, round_the_finger(0.2) * 0.3),
        later(1.28, glint(0.32)),
        later(2.4, glint(0.32)),
        later(2.88, round_the_finger(0.24) * 0.5),
        later(3.16, round_the_finger(0.16) * 0.5),
    ), 3.0)


def revolver():
    """One bullet: a dry, hard snap, higher and shorter than that of the Desert Eagle."""
    bang = np.tanh(crack(0.16, 650, 8000, 0.019) * 3.8)
    far = band_noise(0.16, 350, 2200) * envelope(0.16, 0.002, 0.028) * 2.0
    return pressed(mix(
        crack(0.04, 2600, 14000, 0.0028) * 1.6,
        bang * 1.1,
        punch(0.17, 760, 165, 0.034) * 0.9,
        later(0.045, ring(0.16, 2650.0, 0.03) * 0.35),
        later(0.07, far * 0.42), later(0.13, far * 0.2),
    ), 2.4)


def revolver_burst():
    """What more bullets add to that: snaps right behind each other, steel that rings, and a
    blow that is as deep as the first one is dry."""
    blow = mix(
        np.tanh(crack(0.5, 190, 3400, 0.05) * 4.2) * 1.2,
        punch(0.55, 390, 64, 0.1, 5.0) * 1.2,
        np.tanh(band_noise(0.5, 48, 240) * envelope(0.5, 0.004, 0.105) * 7.0) * 0.6,
        tone(0.75, 88, 39, 0.09) * envelope(0.75, 0.004, 0.18) * 0.7,
    )
    far = pressed(mix(
        band_noise(0.45, 150, 1500) * envelope(0.45, 0.005, 0.075) * 2.4,
        tone(0.45, 104, 58, 0.05) * envelope(0.45, 0.005, 0.09),
    ), 1.6)
    return pressed(mix(
        *[later(0.0055 * i, crack(0.06, 1500 - 140 * i, 11000 - 900 * i, 0.005) * 1.3) for i in range(5)],
        later(0.004, blow),
        later(0.03, ring(0.5, 1240.0, 0.1) * 0.3),
        later(0.035, echoes(1.3, 0.3) * 0.65),
        later(0.14, far * 0.32), later(0.31, far * 0.14),
    ), 2.3)


def revolver_charge():
    """The cylinder turns on by one chamber and stops there."""
    return mix(
        crack(0.02, 2400, 8000, 0.003) * 0.5,
        later(0.026, crack(0.04, 1500, 7000, 0.005) * 0.9),
        later(0.026, tone(0.05, 900, 660, 0.01) * envelope(0.05, 0.0006, 0.011) * 0.7),
        later(0.026, ring(0.2, 1180.0, 0.05) * 0.8),
    )


def revolver_full():
    """All of them are ready: the hammer locks, and the steel hums with it."""
    return mix(
        crack(0.05, 900, 5200, 0.008),
        tone(0.1, 420, 300, 0.015) * envelope(0.1, 0.001, 0.025) * 0.8,
        later(0.01, ring(0.6, 1760.0, 0.16) * 0.5),
        later(0.02, glint(0.45) * 1.5),
    )


def revolver_open():
    """The latch, and the cylinder that swings out until it stops."""
    return pressed(mix(
        crack(0.03, 1900, 7000, 0.0045) * 0.8,
        later(0.03, whoosh(0.2, 800, 1700) * envelope(0.2, 0.06, 0.05) * 0.6),
        later(0.19, crack(0.06, 600, 3600, 0.01)),
        later(0.19, tone(0.1, 330, 230, 0.02) * envelope(0.1, 0.001, 0.024) * 0.7),
        later(0.19, ring(0.25, 2100.0, 0.05) * 0.3),
    ), 1.8)


def revolver_cases():
    """The empty cases are pushed out, and a moment later they jump on the floor."""
    falls = []
    for start in 0.36 + np.sort(rng.uniform(0.0, 0.2, 6)):
        pitch = rng.uniform(2500, 4200)
        for gap, loud in [(0.0, 1.0), (0.11, 0.45), (0.18, 0.2)]:
            touch = mix(crack(0.012, 3000, 9000, 0.0015) * 0.5, ring(0.2, pitch, 0.045) * 0.6)
            falls.append(later(start + gap + rng.uniform(-0.012, 0.012), touch * loud))
    return mix(
        crack(0.04, 1000, 5000, 0.007) * 0.9,
        later(0.01, whoosh(0.13, 1500, 2600) * envelope(0.13, 0.02, 0.035) * 0.7),
        *falls,
    )


def revolver_in():
    """Six rounds slide in together, and the ring lets go of them."""
    return pressed(mix(
        *[later(0.02 + 0.017 * i, crack(0.03, 1200, 5200, 0.004) * 0.35) for i in range(5)],
        whoosh(0.16, 900, 1900) * envelope(0.16, 0.05, 0.05) * 0.7,
        later(0.15, crack(0.06, 500, 3000, 0.011)),
        later(0.15, tone(0.12, 270, 170, 0.02) * envelope(0.12, 0.001, 0.028) * 0.8),
        later(0.31, crack(0.03, 2000, 7000, 0.0045) * 0.6),
    ), 1.8)


def revolver_shut():
    """It snaps in and goes around one more time, slower and slower."""
    ticks = [(0.04, 0.5), (0.071, 0.46), (0.102, 0.42), (0.134, 0.36), (0.175, 0.3), (0.25, 0.26)]
    return pressed(mix(
        crack(0.05, 1300, 6500, 0.007) * 1.1,
        tone(0.1, 520, 300, 0.015) * envelope(0.1, 0.001, 0.02) * 0.9,
        ring(0.2, 2400.0, 0.04) * 0.35,
        *[later(at, mix(crack(0.02, 2200, 8000, 0.003), ring(0.08, 2900.0, 0.014) * 0.5) * loud) for at, loud in ticks],
    ), 1.8)


# Showing off a gun. Each of these takes as long as what the hands do with it.


def gun_catch():
    """A hand closes around the grip again."""
    return mix(
        crack(0.06, 300, 1900, 0.012),
        tone(0.1, 190, 110, 0.02) * envelope(0.1, 0.001, 0.025) * 0.9,
        later(0.012, crack(0.04, 1500, 5500, 0.006) * 0.5),
    )


def swing(seconds, *pitches):
    """One end of something passes you."""
    return whoosh(seconds, *pitches, width=0.55) * np.sin(np.pi * times(seconds) / seconds) ** 2


def rail_turn():
    """A long, heavy gun goes all the way around, and its light hums with it."""
    seconds = 0.58
    arc = np.sin(np.pi * times(seconds) / seconds)
    return mix(
        swing(0.36, 200, 760, 300),
        later(0.2, swing(0.38, 240, 1050, 360) * 1.2),
        tone(seconds, 330, 250, 0.2) * arc ** 2 * 0.22,
    )


def tumble():
    """Something small turns over in the air."""
    return mix(swing(0.3, 700, 2100, 900) * 0.8, later(0.25, swing(0.3, 800, 2500, 1000)))


def ball_run():
    """The ball of plasma runs around the barrel four times, to the muzzle and back."""
    t = times(1.5) / 1.5
    around = 8.0 * np.pi * (3.0 * t ** 2 - 2.0 * t ** 3)
    turn = 2.0 * np.pi * np.cumsum(250.0 * 2.0 ** (0.9 * np.sin(np.pi * t))) / RATE
    hum = np.sin(turn) + 0.45 * np.sin(2.0 * turn) + 0.25 * np.sin(3.01 * turn)
    near = 0.55 + 0.45 * np.cos(around)
    return (hum * 0.3 + whoosh(1.5, 900, 2600, 900) * 0.7) * near * np.sqrt(np.sin(np.pi * t))


def runs_out(seconds, clicks, click):
    """Something round gets a push and runs until it stops by itself."""
    moments = 1.0 - np.sqrt(1.0 - np.arange(1, clicks + 1) / clicks)
    return mix(*[later(seconds * at, click * (1.0 - 0.6 * at)) for at in moments])


def drum_run():
    """Three times around, with four chambers."""
    return runs_out(1.25, 12, mix(crack(0.04, 800, 4200, 0.007), tone(0.06, 420, 290, 0.012) * envelope(0.06, 0.001, 0.014) * 0.7))


def revolver_run():
    """Four times around, with six."""
    return runs_out(0.7, 24, mix(crack(0.02, 2200, 8000, 0.003), ring(0.06, 2900.0, 0.012) * 0.5))


def revolver_twirl():
    """Twice around the finger."""
    return mix(
        swing(0.32, 800, 2700, 1000),
        later(0.28, swing(0.34, 850, 3000, 1000)),
        *[later(at, crack(0.02, 2000, 7000, 0.003) * 0.3) for at in [0.05, 0.19, 0.34, 0.48]],
        later(0.62, gun_catch() * 0.6),
    )


# The abilities.


def grapple():
    """A line shoots out, its hook bites into the wall, and the line tightens."""
    return mix(
        whoosh(0.2, 1400, 5400, 2600, width=0.5) * envelope(0.2, 0.008, 0.055) * 1.2,
        tone(0.16, 380, 1250, 0.07) * envelope(0.16, 0.004, 0.05) * 0.3,
        later(0.11, crack(0.05, 1200, 6500, 0.007) * 1.1),
        later(0.11, ring(0.3, 1650.0, 0.07) * 0.6),
        later(0.11, tone(0.12, 320, 120, 0.02) * envelope(0.12, 0.001, 0.03) * 0.8),
        later(0.17, whoosh(0.5, 700, 2100, 1100, width=0.5) * envelope(0.5, 0.09, 0.12) * 0.5),
    )


def grapple_off():
    """The hook lets go, and the line whips back."""
    return mix(
        crack(0.03, 1500, 6000, 0.005) * 0.7,
        whoosh(0.22, 3800, 1200, width=0.5) * envelope(0.22, 0.01, 0.05) * 0.8,
    )


def shockwave():
    """One blow of air to all sides."""
    return pressed(mix(
        punch(0.6, 320, 46, 0.12, 5.0) * 1.2,
        np.tanh(band_noise(0.5, 60, 320) * envelope(0.5, 0.003, 0.1) * 6.0) * 0.7,
        whoosh(0.7, 800, 4200, 600, width=0.9) * envelope(0.7, 0.015, 0.16) * 1.7,
        tone(0.8, 260, 56, 0.16) * envelope(0.8, 0.01, 0.2) * 0.6,
        later(0.05, echoes(0.9, 0.2) * 0.5),
    ), 2.0)


def blink():
    """The air closes behind somebody who is not there any more."""
    return mix(
        whoosh(0.05, 1200, 6000, width=0.6) * envelope(0.05, 0.03, 0.01) * 0.8,
        later(0.02, tone(0.26, 2300, 340, 0.05) * envelope(0.26, 0.001, 0.055) * 0.6),
        later(0.02, crack(0.05, 1600, 7500, 0.006) * 0.8),
        later(0.02, whoosh(0.4, 4600, 800, width=0.7) * envelope(0.4, 0.004, 0.09) * 1.1),
        later(0.02, tone(0.2, 200, 70, 0.04) * envelope(0.2, 0.002, 0.05) * 0.5),
    )


def rewind():
    """The last seconds run backwards: everything swells up, faster and faster, and stops."""
    forwards = mix(
        whoosh(0.36, 4200, 600, width=0.7) * envelope(0.36, 0.004, 0.13) * 1.2,
        *[later(0.03 + 0.055 * i, tone(0.1, 1180 - 150 * i, 990 - 150 * i, 0.03) * envelope(0.1, 0.002, 0.028) * 0.5)
          for i in range(6)],
    )
    return mix(
        forwards[: int(0.36 * RATE)][::-1],
        later(0.35, crack(0.04, 1400, 6000, 0.006) * 0.7),
        later(0.35, sum(tone(0.7, pitch, pitch) * envelope(0.7, 0.002, decay) * loud
                        for pitch, decay, loud in [(523.0, 0.16, 0.35), (784.0, 0.12, 0.25), (1046.0, 0.09, 0.15)])),
    )


def wall_up():
    """Stone shoots out of the floor and stops."""
    grind = np.tanh(band_noise(0.2, 110, 1100) * flutter(0.2, 45.0, 0.7) * envelope(0.2, 0.03, 0.07) * 6.0)
    return pressed(mix(
        grind * 0.8,
        whoosh(0.18, 350, 1500) * envelope(0.18, 0.1, 0.03) * 0.8,
        later(0.13, punch(0.45, 230, 56, 0.09) * 1.1),
        later(0.13, np.tanh(crack(0.2, 280, 2600, 0.025) * 3.0)),
        later(0.17, echoes(0.6, 0.13) * 0.4),
    ), 1.8)


def wall_down():
    """It sinks back into the floor."""
    grind = np.tanh(band_noise(0.4, 90, 900) * flutter(0.4, 40.0, 0.7) * envelope(0.4, 0.03, 0.14) * 5.0)
    return mix(grind, whoosh(0.4, 1300, 320) * envelope(0.4, 0.03, 0.12) * 0.7)


def wall_breaks():
    """All of it bursts, and the pieces rain down."""
    crumbs = np.zeros(int(1.1 * RATE))
    for start in np.sort(rng.uniform(0.0, 1.0, 60)) ** 1.5 * 1.0:
        crumb = crack(0.05, rng.uniform(300, 1200), rng.uniform(1800, 5200), 0.007) * rng.uniform(0.2, 0.8)
        at = int(start * RATE)
        crumbs[at: at + len(crumb)] += crumb * np.exp(-start / 0.4)
    return pressed(mix(
        punch(0.5, 250, 52, 0.11, 4.5) * 1.1,
        np.tanh(crack(0.5, 180, 3200, 0.07) * 3.6),
        later(0.03, crumbs),
    ), 2.0)


def swap_done():
    """One tone goes up while the other one goes down, and they meet in a snap."""
    return mix(
        tone(0.5, 330, 990, 0.09) * envelope(0.5, 0.004, 0.12) * 0.5,
        tone(0.5, 1320, 440, 0.09) * envelope(0.5, 0.004, 0.12) * 0.5,
        crack(0.05, 1300, 6500, 0.008) * 0.9,
        whoosh(0.4, 3000, 900, 2600, width=0.7) * envelope(0.4, 0.006, 0.1) * 0.9,
        tone(0.25, 210, 70, 0.04) * envelope(0.25, 0.002, 0.06) * 0.6,
    )


def shimmer(seconds, pitches):
    """Thin glass, further and further away."""
    return sum(
        later(0.045 * i, tone(seconds - 0.045 * i, pitch, pitch) * envelope(seconds - 0.045 * i, 0.02, 0.13) * 0.8 ** i)
        [: int(seconds * RATE) - 1000]
        for i, pitch in enumerate(pitches)
    )


def cloak():
    """Somebody fades away."""
    return mix(
        whoosh(0.5, 5200, 900, width=0.6) * envelope(0.5, 0.03, 0.14),
        shimmer(0.6, [2093.0, 1568.0, 1318.5, 1046.5]) * 0.25,
    )


def cloak_off():
    """And is back."""
    return mix(
        whoosh(0.3, 1000, 5200, width=0.6) * envelope(0.3, 0.05, 0.06),
        shimmer(0.4, [1046.5, 1568.0, 2093.0]) * 0.22,
    )


def motor(seconds, start, end):
    """A deep buzz that changes its pitch."""
    t = times(seconds) / seconds
    turn = 2.0 * np.pi * np.cumsum(start * (end / start) ** t) / RATE
    return np.tanh((np.sin(turn) + 0.5 * np.sin(2.0 * turn) + 0.35 * np.sin(3.0 * turn)) * 2.0)


def overdrive():
    """Something is turned up all the way."""
    return pressed(mix(
        motor(0.5, 70.0, 280.0) * envelope(0.5, 0.05, 0.2) * 0.6,
        whoosh(0.5, 500, 4600, width=0.7) * envelope(0.5, 0.12, 0.13) * 1.2,
        punch(0.3, 260, 70, 0.06) * 0.8,
        later(0.16, tone(0.5, 880, 880) * envelope(0.5, 0.004, 0.12) * 0.25),
        later(0.22, tone(0.5, 1318.5, 1318.5) * envelope(0.5, 0.004, 0.14) * 0.25),
    ), 1.5)


def overdrive_off():
    """And down again."""
    return mix(
        motor(0.4, 220.0, 60.0) * envelope(0.4, 0.02, 0.13) * 0.5,
        whoosh(0.4, 2600, 500, width=0.7) * envelope(0.4, 0.02, 0.12),
    )


def ready():
    """An ability can be used again."""
    return mix(tone(0.12, 1568.0, 1568.0) * envelope(0.12, 0.002, 0.03), later(0.06, tone(0.2, 2093.0, 2093.0) * envelope(0.2, 0.002, 0.05)))


def rail_on():
    """Two feet slam onto a pipe of steel, and it rings."""
    bell = sum(
        tone(0.7, pitch * 1.01, pitch, 0.02) * envelope(0.7, 0.001, decay) * loud
        for pitch, decay, loud in [(311.0, 0.14, 1.0), (743.0, 0.12, 0.8), (1289.0, 0.09, 0.5), (2417.0, 0.05, 0.35)]
    )
    return mix(
        clack(1.2, 2600.0),
        bell * 0.5,
        punch(0.2, 210, 70, 0.05) * 0.9,
        later(0.03, band_noise(0.3, 2400, 7000) * envelope(0.3, 0.02, 0.08) * 0.7),
    )


def rail_loop():
    """Soles that scrape along the pipe, and the pipe that hums with it."""
    seconds = 2.0
    scrape = band_noise(seconds, 1600, 5200) * flutter(seconds, 19.0, 0.4)
    # Whole waves only, or the loop would click.
    hum = sum(np.sin(2.0 * np.pi * pitch * times(seconds)) * loud for pitch, loud in [(311.0, 1.0), (622.5, 0.6), (1289.0, 0.35)])
    return scrape + band_noise(seconds, 250, 700) * 0.6 + hum * flutter(seconds, 7.0, 0.5) * 0.16


# --- The baseball bat -----------------------------------------------------


def ping(seconds, pitch, decay):
    """A hollow bat rings at almost one pitch, and a bit at another one above it."""
    return mix(
        tone(seconds, pitch, pitch) * envelope(seconds, 0.0006, decay),
        tone(seconds, pitch * 1.27, pitch * 1.27) * envelope(seconds, 0.0006, decay * 0.55) * 0.35,
    )


def pat(loud):
    """Its handle lands in the hand."""
    return mix(
        tone(0.12, 260, 130, 0.02) * envelope(0.12, 0.001, 0.028),
        band_noise(0.08, 400, 2600) * envelope(0.08, 0.001, 0.013) * 1.4,
    ) * loud


def bat_swing():
    """It is thick, so it pushes more air than a blade, and nothing sings."""
    return mix(
        whoosh(0.34, 260, 1700, 430, width=0.9) * envelope(0.34, 0.05, 0.07) * 1.3,
        tone(0.22, 170, 70, 0.05) * envelope(0.22, 0.02, 0.05) * 0.4,
    )


def bat_heavy():
    """The whole body turns with it."""
    return pressed(mix(
        whoosh(0.6, 170, 1500, 2300, 300, width=1.0) * envelope(0.6, 0.06, 0.13) * 1.4,
        tone(0.45, 130, 42, 0.06) * envelope(0.45, 0.03, 0.1) * 0.8,
    ), 1.5)


def bat_hit():
    """Somebody is in the way."""
    return pressed(mix(
        crack(0.06, 900, 6500, 0.008) * 0.9,
        punch(0.24, 230, 70, 0.045) * 0.8,
        ping(0.5, 2200.0, 0.1) * 0.5,
    ), 2.0)


def bat_home_run():
    """Right on the sweet spot. It rings for long, and something flies away."""
    return pressed(mix(
        crack(0.09, 700, 8000, 0.012) * 1.1,
        punch(0.45, 210, 44, 0.1) * 1.0,
        ping(1.4, 2093.0, 0.3) * 0.75,
        later(0.05, whoosh(0.7, 2600, 1100, 400, width=0.7) * envelope(0.7, 0.04, 0.16) * 0.7),
    ), 2.4)


def bat_shot():
    """A rocket is hard and hollow as well, so the two of them clang. And off it goes."""
    return pressed(mix(
        crack(0.05, 1300, 9000, 0.007) * 1.0,
        punch(0.22, 270, 85, 0.045) * 0.8,
        ping(0.8, 1318.5, 0.15) * 0.6,
        ping(0.45, 3136.0, 0.07) * 0.4,
        later(0.025, whoosh(0.42, 1300, 3400, 800, width=0.7) * envelope(0.42, 0.03, 0.1) * 0.8),
    ), 2.2)


def bat_bonk():
    """Only a wall."""
    return pressed(mix(
        crack(0.05, 500, 3500, 0.008) * 0.8,
        punch(0.16, 170, 62, 0.032) * 0.6,
        ping(0.35, 1980.0, 0.06) * 0.45,
    ), 1.6)


def bat_draw():
    """Up from below and into the hand."""
    return mix(
        whoosh(0.26, 300, 1500, 500, width=0.8) * envelope(0.26, 0.07, 0.06),
        later(0.22, pat(0.8)),
    )


def bat_show():
    """Twice around the hand, up in the air, caught again, and pointed far away."""
    return mix(
        later(0.34, swing(0.32, 330, 1500, 420)),
        later(0.66, swing(0.32, 350, 1600, 420)),
        later(1.3, whoosh(0.22, 400, 1400, 700, width=0.8) * envelope(0.22, 0.06, 0.05) * 0.7),
        later(1.48, swing(0.5, 500, 1100, 500) * 0.45),
        later(1.99, pat(1.0)),
        later(3.12, whoosh(0.24, 500, 1900, 800, width=0.7) * envelope(0.24, 0.08, 0.05) * 0.7),
    )


def far_away():
    """Somebody flies off, further and further."""
    seconds = 1.5
    t = times(seconds)
    fading = np.minimum(t / 0.05, 1.0) * np.exp(-t / 0.5)
    whistle = np.sin(2.0 * np.pi * np.cumsum(500.0 + 1500.0 * np.exp(-t / 0.8) + 18.0 * np.sin(2.0 * np.pi * 9.0 * t)) / RATE)
    return mix(whistle * fading * 0.5, whoosh(seconds, 1900, 1100, 500, width=0.8) * fading * 1.1)


def far_star():
    """And then there is only a star."""
    return mix(
        chime(2637.0, 0.16) * 0.8,
        later(0.05, chime(3951.0, 0.22)),
        later(0.12, chime(5274.0, 0.12) * 0.4),
    )


# --- The rocket of a dodgeball match --------------------------------------


def dodge_loop():
    """A small fire that roars and hums. The hum tells how fast it is, once it is played higher."""
    seconds = 1.5
    roar = band_noise(seconds, 90, 520) * flutter(seconds, 26.0, 0.35) * 1.5
    hiss = band_noise(seconds, 1400, 5200) * flutter(seconds, 34.0, 0.5) * 0.5
    # Whole waves only, or the loop would click.
    hum = sum(np.sin(2.0 * np.pi * pitch * times(seconds)) * loud for pitch, loud in [(130.0, 1.0), (196.0, 0.5), (392.0, 0.3)])
    return roar + hiss + hum * flutter(seconds, 9.0, 0.3) * 0.3


def dodge_serve():
    """The next one catches fire and gets ready."""
    return mix(
        tone(0.12, 900, 420, 0.02) * envelope(0.12, 0.001, 0.02) * 0.4,
        later(0.06, band_noise(0.3, 300, 3000) * envelope(0.3, 0.004, 0.06) * 1.6),
        later(0.1, whoosh(1.1, 220, 700, 1700, width=0.9) * np.minimum(times(1.1) / 0.8, 1.0) * envelope(1.1, 0.9, 0.08) * 1.5),
        later(0.1, tone(1.1, 90, 210, 0.7) * envelope(1.1, 0.7, 0.12) * 0.35),
    )


def dodge_on_you():
    """It has turned to you: two short notes, the second one higher."""
    note = lambda pitch: mix(
        tone(0.13, pitch, pitch) * envelope(0.13, 0.002, 0.035),
        tone(0.13, pitch * 2.0, pitch * 2.0) * envelope(0.13, 0.001, 0.014) * 0.35,
    )
    return mix(note(784.0), later(0.075, note(1175.0)))


def card():
    """It is snatched out of a hand, and yours from now on: a flick of paper and a soft fifth."""
    return mix(
        whoosh(0.09, 1800, 5200, width=0.7) * envelope(0.09, 0.03, 0.02) * 1.2,
        later(0.07, band_noise(0.03, 1200, 6000) * envelope(0.03, 0.001, 0.006) * 1.6),
        later(0.075, tone(0.28, 523.0, 523.0) * envelope(0.28, 0.004, 0.07) * 0.5),
        later(0.13, tone(0.34, 784.0, 784.0) * envelope(0.34, 0.004, 0.09) * 0.5),
    )


def rim_breaks():
    """The edge of a sumo ring shakes, harder and harder. Then it breaks off and is gone."""
    shakes, falls = 2.5, 1.8
    growing = (times(shakes) / shakes) ** 1.6
    rumble = band_noise(shakes, 45, 170) * flutter(shakes, 20.0, 0.6) * 3.2
    gravel = band_noise(shakes, 900, 3600) * flutter(shakes, 34.0, 0.95) * 0.55
    crack = lambda deep: mix(
        band_noise(0.16, 400, 4800) * envelope(0.16, 0.0005, 0.022) * 2.6,
        tone(0.4, deep * 2.6, deep, 0.05) * envelope(0.4, 0.001, 0.11) * 1.1,
    )
    away = whoosh(falls, 420, 190, 90, width=1.0) * envelope(falls, 0.05, 0.5) * 2.2
    return mix(
        (rumble + gravel) * growing,
        *[later(shakes + after, crack(deep) * loud) for after, deep, loud in
            [(0.0, 52.0, 1.0), (0.14, 61.0, 0.6), (0.29, 47.0, 0.8), (0.43, 66.0, 0.5), (0.58, 55.0, 0.6)]],
        later(shakes, away),
    )


def slipstream():
    """On top of the rush of a dash: the air is cut open, and sings for a moment."""
    return pressed(mix(
        whoosh(0.5, 900, 6200, 1800, width=0.7) * envelope(0.5, 0.05, 0.1) * 1.2,
        ring(0.6, 2093.0, 0.16) * 0.22,
        later(0.04, ring(0.5, 3136.0, 0.1) * 0.12),
        tone(0.25, 190, 60, 0.05) * envelope(0.25, 0.004, 0.06) * 0.6,
    ), 1.8)


def slip_back():
    """A rocket flies into that, and rings off it higher than off a bat."""
    return pressed(mix(
        crack(0.05, 1800, 11000, 0.006) * 0.9,
        punch(0.2, 320, 100, 0.04) * 0.7,
        ping(0.9, 1975.5, 0.17) * 0.5,
        ping(0.6, 3951.0, 0.09) * 0.35,
        later(0.02, whoosh(0.45, 1600, 5200, 1000, width=0.7) * envelope(0.45, 0.02, 0.11) * 0.9),
    ), 2.0)


# --- The floors below ------------------------------------------------------


def growl(seconds, pitches, rough, drive=2.5):
    """A throat: a buzz whose pitch goes through these, that stutters so many times a second."""
    t = times(seconds) / seconds
    pitch = np.interp(t, np.linspace(0.0, 1.0, len(pitches)), pitches)
    pitch = pitch * (1.0 + 0.05 * np.sin(2.0 * np.pi * 7.3 * times(seconds)) + band_noise(seconds, 3, 14) * 0.25)
    turn = np.cumsum(pitch) / RATE
    buzz = 2.0 * (turn % 1.0) - 1.0 + 0.6 * (2.0 * ((turn * 1.505) % 1.0) - 1.0)
    return np.tanh(buzz * (0.55 + 0.45 * np.sin(2.0 * np.pi * rough * times(seconds))) * drive)


def muffled(sound, high):
    """Takes away what is above that frequency, as a wall does."""
    spectrum = np.fft.rfft(sound)
    pitches = np.fft.rfftfreq(len(sound), 1.0 / RATE)
    return np.fft.irfft(spectrum / (1.0 + (pitches / high) ** 4), len(sound))


def around(seconds, sound, at):
    """Puts a sound into a loop, and what does not fit in before the end goes on at its start."""
    out = np.zeros(int(seconds * RATE))
    index = (np.arange(len(sound)) + int(at * RATE)) % len(out)
    np.add.at(out, index, sound)
    return out


def elevator_loop():
    """An old motor far above, and a cabin that rattles along its rails."""
    seconds = 4.0
    t = times(seconds)
    motor = sum(np.sin(2.0 * np.pi * 50.0 * part * t + part) / part ** 0.8 for part in [1, 2, 3, 5, 7])
    out = motor * 0.16 * flutter(seconds, 3.0, 0.25) + band_noise(seconds, 60, 420) * flutter(seconds, 2.0, 0.4) * 1.1
    for number in range(10):
        clack = ping(0.3, rng.uniform(300, 900), 0.03) * rng.uniform(0.06, 0.2)
        out += around(seconds, clack, (number + 0.6 * rng.random()) * 0.4)
    return out


def elevator_gate():
    """Two halves of bars that roll apart, or together, and lock."""
    rattle = band_noise(0.75, 700, 5200) * flutter(0.75, 46.0, 0.95) * envelope(0.75, 0.06, 0.6) * 1.5
    lock = mix(ring(0.5, 410.0, 0.09), punch(0.2, 170, 70, 0.04) * 0.8, crack(0.05, 900, 6000, 0.008))
    return mix(rattle, band_noise(0.75, 120, 500) * envelope(0.75, 0.05, 0.5) * 1.2, later(0.68, lock * 1.1))


def elevator_bell():
    parts = [(1.0, 1.0), (2.76, 0.35), (5.4, 0.12)]
    ding = sum(tone(2.2, 830.6 * ratio, 830.6 * ratio) * envelope(2.2, 0.002, 0.55 / ratio) * loud for ratio, loud in parts)
    return mix(ding, later(0.32, ding * 0.6 * 1.0))


def depths_loop():
    """Deep below there is always something: a drone that beats against itself, air in the
    pipes, and now and then a knock from far away."""
    seconds = 16.0
    t = times(seconds)
    drone = sum(np.sin(2.0 * np.pi * pitch * t + pitch) * loud for pitch, loud in
        [(41.0, 1.0), (43.5, 0.8), (61.5, 0.45), (82.25, 0.3), (123.0, 0.12)])
    out = drone * 0.22 * flutter(seconds, 0.5, 0.5) + band_noise(seconds, 40, 160) * flutter(seconds, 0.6, 0.6) * 1.2
    out += band_noise(seconds, 300, 540) * flutter(seconds, 0.7, 0.98) ** 2 * 0.28
    for at, pitch, loud in [(2.3, 190.0, 0.5), (2.62, 170.0, 0.3), (9.1, 240.0, 0.4), (13.4, 150.0, 0.5)]:
        knock = mix(ping(1.8, pitch, 0.16), band_noise(1.8, 90, 500) * envelope(1.8, 0.01, 0.5) * 0.9)
        out += around(seconds, muffled(knock, 480.0) * loud, at)
    return out


def far_groan():
    """The whole building gives a little."""
    seconds = 3.4
    t = times(seconds)
    shape = np.sin(np.pi * np.minimum(t / seconds, 1.0)) ** 1.4
    bend = np.interp(t / seconds, [0.0, 0.3, 0.6, 1.0], [118.0, 92.0, 104.0, 71.0]) * (1.0 + 0.02 * np.sin(2.0 * np.pi * 5.1 * t))
    turn = np.cumsum(bend) / RATE
    steel = sum(np.sin(2.0 * np.pi * turn * part) * loud for part, loud in [(1.0, 1.0), (2.41, 0.7), (3.93, 0.45), (5.17, 0.3)])
    return muffled(steel * shape * (0.6 + 0.4 * flutter(seconds, 17.0, 0.8)), 700.0) + band_noise(seconds, 70, 300) * shape * 0.6


def far_bang():
    """Something falls over, some rooms away."""
    return muffled(mix(punch(0.9, 140, 48, 0.12), ping(1.6, 210.0, 0.2) * 0.4, echoes(1.8, 0.5) * 0.7,
        later(0.24, punch(0.5, 110, 45, 0.08) * 0.5)), 620.0)


def lights_out():
    """The power goes: a hum that sinks, and a switch that falls."""
    t = times(1.3)
    pitch = 100.0 * np.exp(-t / 0.5) + 18.0
    turn = np.cumsum(pitch) / RATE
    hum = np.tanh((np.sin(2.0 * np.pi * turn) + 0.6 * np.sin(4.0 * np.pi * turn) + 0.4 * np.sin(6.0 * np.pi * turn)) * 2.0)
    return mix(hum * envelope(1.3, 0.004, 0.4) * 0.8, crack(0.06, 600, 5000, 0.009) * 1.2, punch(0.25, 180, 60, 0.05))


def crawler_loop():
    """Many hard fingertips on the floor."""
    seconds = 0.9
    out = np.zeros(int(seconds * RATE))
    for number in range(13):
        tick = mix(crack(0.03, rng.uniform(900, 1700), 5200, 0.0035), tone(0.04, 520, 240, 0.01) * envelope(0.04, 0.0006, 0.008) * 0.6)
        out += around(seconds, tick * rng.uniform(0.35, 1.0), (number + 0.65 * rng.random()) * seconds / 13.0)
    return out


def crawler_screech():
    """It has seen you, and in a moment it jumps."""
    seconds = 0.55
    t = times(seconds)
    pitch = np.interp(t / seconds, [0.0, 0.18, 0.5, 1.0], [620.0, 1750.0, 1500.0, 700.0])
    pitch = pitch * (1.0 + 0.16 * np.sin(2.0 * np.pi * 63.0 * t) + band_noise(seconds, 20, 90) * 0.3)
    voice = np.tanh(np.sin(2.0 * np.pi * np.cumsum(pitch) / RATE) * 2.4)
    return mix(voice * envelope(seconds, 0.03, 0.2) * 0.8, band_noise(seconds, 1800, 7000) * envelope(seconds, 0.03, 0.16) * 1.4)


def monster_dies():
    """What was one thing is a few now, and they rattle over the floor."""
    pieces = []
    for i in range(8):
        pitch = rng.uniform(130, 360)
        pieces.append(later(0.05 + 0.06 * i * rng.uniform(0.7, 1.4),
            tone(0.16, pitch * 1.2, pitch, 0.012) * envelope(0.16, 0.0006, rng.uniform(0.02, 0.05)) * rng.uniform(0.3, 0.8)))
    sigh = growl(0.5, [210, 130, 60], 31.0) * envelope(0.5, 0.01, 0.13) * 0.45
    return mix(punch(0.3, 200, 52, 0.05), crack(0.14, 250, 3000, 0.03) * 0.9, sigh, *pieces)


def statue_loop():
    """Stone that is dragged over stone."""
    seconds = 1.4
    grain = band_noise(seconds, 170, 1500) * flutter(seconds, 60.0, 0.9) * flutter(seconds, 7.0, 0.5) * 1.6
    return grain + band_noise(seconds, 45, 170) * flutter(seconds, 9.0, 0.5) * 1.5


def statue_strike():
    return pressed(mix(punch(0.4, 210, 50, 0.07) * 1.2, crack(0.2, 500, 5200, 0.022) * 1.1, crack(0.4, 150, 900, 0.08) * 0.8), 2.0)


def thrower_loop():
    """Its head hums to itself."""
    seconds = 2.0
    t = times(seconds)
    wobble = 1.5 * np.sin(2.0 * np.pi * 3.0 * t) / 3.0
    hum = np.sin(2.0 * np.pi * 220.0 * t + wobble) + 0.8 * np.sin(2.0 * np.pi * 233.0 * t - wobble) + 0.35 * np.sin(2.0 * np.pi * 331.5 * t)
    return hum * (0.7 + 0.3 * np.sin(2.0 * np.pi * 6.5 * t)) * 0.4 + band_noise(seconds, 900, 2600) * flutter(seconds, 6.0, 0.8) * 0.15


def thrower_rips():
    """It takes its head off."""
    return mix(
        band_noise(0.3, 250, 2600) * envelope(0.3, 0.05, 0.07) * flutter(0.3, 70.0, 0.9) * 2.0,
        later(0.12, tone(0.18, 150, 620, 0.05) * envelope(0.18, 0.002, 0.035) * 0.9),
        growl(0.45, [150, 240, 120], 44.0) * envelope(0.45, 0.04, 0.13) * 0.4,
    )


def head_flies():
    return whoosh(0.5, 500, 1500, 420, width=0.8) * envelope(0.5, 0.05, 0.16) * 1.6


def head_bursts():
    return mix(punch(0.35, 260, 60, 0.06), crack(0.25, 500, 6000, 0.035), whoosh(0.6, 2400, 700, 260) * envelope(0.6, 0.004, 0.14) * 1.2)


def brute_roars():
    """Out of its way."""
    seconds = 1.1
    shape = np.minimum(times(seconds) / 0.09, 1.0) * np.minimum((seconds - times(seconds)) / 0.3, 1.0)
    return (growl(seconds, [62, 96, 88, 58], 27.0, 3.5) * 0.7 + band_noise(seconds, 180, 1500) * flutter(seconds, 40.0, 0.8) * 1.1) * shape


def brute_step():
    return mix(punch(0.3, 130, 42, 0.05), crack(0.1, 120, 900, 0.02) * 0.7)


def brute_crash():
    """Into a wall, with all of it."""
    rubble = [later(0.1 + 0.07 * i * rng.uniform(0.6, 1.4), crack(0.08, rng.uniform(300, 900), 4200, 0.012) * rng.uniform(0.2, 0.6)) for i in range(9)]
    return pressed(mix(punch(0.7, 170, 38, 0.13) * 1.4, crack(0.4, 140, 2400, 0.06) * 1.3, echoes(1.1, 0.26) * 0.5, *rubble), 2.2)


def giant_stomp():
    """The whole hall shakes."""
    return pressed(mix(punch(1.4, 150, 27, 0.3) * 1.5, crack(0.5, 70, 900, 0.1) * 1.2, echoes(1.8, 0.5) * 0.7), 2.4)


def giant_groan():
    seconds = 2.6
    t = times(seconds)
    shape = np.minimum(t / 0.5, 1.0) * np.minimum((seconds - t) / 1.1, 1.0)
    return (growl(seconds, [38, 57, 52, 33], 11.0, 3.0) * 0.6 + growl(seconds, [77, 115, 103, 66], 17.0) * 0.25
        + band_noise(seconds, 60, 420) * flutter(seconds, 12.0, 0.6) * 1.1) * shape


def giant_beam_loop():
    """A lamp that is far too bright."""
    seconds = 1.0
    t = times(seconds)
    buzz = sum(np.sin(2.0 * np.pi * 100.0 * part * t + part * part) / part ** 0.7 for part in [1, 2, 3, 4, 6, 8, 11, 15])
    return buzz * 0.2 * (0.8 + 0.2 * np.sin(2.0 * np.pi * 25.0 * t)) + band_noise(seconds, 3000, 9000) * flutter(seconds, 50.0, 0.7) * 0.3


def giant_dies():
    """It comes down piece by piece, and its lamp goes last."""
    falls = [later(at, giant_stomp() * loud) for at, loud in [(0.9, 0.6), (1.5, 0.8), (2.3, 1.0)]]
    return mix(giant_groan() * 1.1, later(2.9, lights_out() * 0.7), *falls)


def got_up():
    """Somebody is back on their feet."""
    return mix(chime(523.25, 0.2) * 0.8, later(0.08, chime(659.26, 0.2) * 0.8), later(0.16, chime(987.8, 0.3)),
        punch(0.2, 160, 80, 0.04) * 0.4)


def went_down():
    """One of you lies on the floor."""
    return mix(tone(1.1, 392.0, 370.0, 0.3) * envelope(1.1, 0.01, 0.3), later(0.18, tone(1.1, 277.2, 262.0, 0.3) * envelope(1.1, 0.01, 0.35)),
        punch(0.4, 180, 50, 0.08) * 0.8)


def ammo_box():
    """A hand full of cartridges."""
    grains = [later(0.028 * i * rng.uniform(0.6, 1.4), ping(0.12, rng.uniform(1900, 4200), 0.012) * rng.uniform(0.3, 1.0)) for i in range(9)]
    return mix(*grains, later(0.2, clack(0.9)))


def buzzing(seconds, drive=1.4):
    """Current where it should not be."""
    t = times(seconds)
    return np.tanh(sum(np.sin(2.0 * np.pi * 100.0 * part * t + part * part) / part ** 0.6 for part in [1, 2, 3, 5, 7, 9]) * drive)


def swell(seconds, bend=1.0):
    """Comes up and goes away again."""
    return np.sin(np.pi * np.arange(int(seconds * RATE)) / (seconds * RATE)).clip(0.0) ** bend


def far_echo(sound, after, high, loud):
    """The same once more from the other end of a hallway."""
    return mix(sound, later(after, muffled(sound, high) * loud))


def fuse_beep():
    """A soft, low note that hangs in the air and hums a little. It comes again and again, so nobody
    should mind it."""
    seconds = 1.5
    t = times(seconds)
    note = sum(np.sin(2.0 * np.pi * pitch * t) * loud for pitch, loud in [(493.9, 1.0), (496.9, 0.75), (740.8, 0.16)])
    return note * envelope(seconds, 0.07, 0.27)


def fuse_up():
    """Glass and steel that somebody lifts, and it begins to hum."""
    return mix(clack(0.7, 1900.0), later(0.04, ring(0.4, 940.0, 0.07) * 0.6), buzzing(0.6) * envelope(0.6, 0.12, 0.14) * 0.16,
        band_noise(0.2, 300, 1800) * envelope(0.2, 0.01, 0.04))


def fuse_down():
    return mix(punch(0.2, 190, 90, 0.035) * 0.7, ring(0.4, 720.0, 0.05) * 0.7, later(0.07, clack(0.4, 1500.0)), later(0.13, clack(0.2, 1700.0)))


def rising_hum(seconds, attack, decay):
    """The power comes back."""
    t = times(seconds)
    turn = np.cumsum(38.0 + 62.0 * (1.0 - np.exp(-t / 0.22))) / RATE
    hum = np.tanh((np.sin(2.0 * np.pi * turn) + 0.6 * np.sin(4.0 * np.pi * turn) + 0.4 * np.sin(6.0 * np.pi * turn)) * 2.0)
    return hum * envelope(seconds, attack, decay)


def fuse_in():
    """It snaps into its socket, and something big wakes up behind the wall."""
    return mix(crack(0.05, 1200, 8000, 0.006) * 1.2, punch(0.35, 220, 60, 0.07) * 1.1, ring(0.5, 520.0, 0.09) * 0.6,
        later(0.08, rising_hum(1.7, 0.25, 0.4) * 0.6), later(0.06, sparking(0.6, 60, 0.25) * 0.5))


def generator_starts():
    """Somebody turns an engine over, and it does not want to."""
    seconds = 1.2
    out = band_noise(seconds, 90, 500) * flutter(seconds, 15.0, 0.5) * 0.5
    for number in range(9):
        stroke = mix(punch(0.14, 150, 70, 0.03) * 0.8, crack(0.1, 200, 1800, 0.022) * 0.8, ring(0.12, 480.0, 0.02) * 0.25)
        out += around(seconds, stroke * rng.uniform(0.7, 1.0), number * seconds / 9.0)
    return out


def beats(turn):
    """One push of an engine each time around."""
    share = turn % 1.0
    return np.minimum(share / 0.07, 1.0) * (1.0 - share) ** 3 * 1.3


def generator_on():
    """It coughs, catches and runs up."""
    seconds = 1.7
    t = times(seconds)
    turn = np.cumsum(np.interp(t, [0.0, 0.5, seconds], [13.0, 31.0, 27.0])) / RATE
    beat = beats(turn)
    roar = beat * band_noise(seconds, 70, 1100) * 2.6 + sum(np.sin(2.0 * np.pi * turn * part) / part ** 0.6 for part in [1, 2, 3, 4, 6]) * 0.2
    coughs = [later(at, mix(punch(0.25, 160, 60, 0.05), crack(0.2, 150, 1800, 0.04)) * loud) for at, loud in [(0.0, 0.7), (0.26, 0.85), (0.44, 1.0)]]
    return mix(later(0.55, roar * envelope(seconds, 0.18, 0.75)), *coughs)


def generator_runs():
    """Low and even, and it shakes the floor a little."""
    seconds = 2.0
    t = times(seconds)
    turn = 27.0 * t
    beat = beats(turn)
    tones = sum(np.sin(2.0 * np.pi * turn * part + part) / part ** 0.6 for part in [1, 2, 3, 4, 5, 6, 8])
    return tones * 0.16 + beat * (band_noise(seconds, 60, 900) * 2.0 + band_noise(seconds, 900, 3500) * 0.25)


def breaker_on():
    """A lever as long as an arm goes down, and the current jumps across."""
    return mix(crack(0.06, 700, 6000, 0.009) * 1.2, punch(0.35, 240, 64, 0.07) * 1.2, ring(0.6, 330.0, 0.11) * 0.7,
        later(0.03, buzzing(0.35) * envelope(0.35, 0.004, 0.07) * 0.5), later(0.04, sparking(0.5, 80, 0.2) * 0.7))


def breaker_off():
    """It lets go, and all of the building can hear that."""
    return mix(buzzing(1.0, 3.0) * envelope(1.0, 0.004, 0.3) * 0.8, later(0.12, punch(0.35, 200, 58, 0.07) * 1.1),
        later(0.12, crack(0.06, 500, 5000, 0.01)), later(0.5, rising_hum(0.8, 0.004, 0.2)[::-1] * 0.25))


def breaker_tick():
    """Time that runs out."""
    tick = mix(ping(0.2, 784.0, 0.022), punch(0.05, 420, 260, 0.008, 1.2) * 0.4)
    return far_echo(tick, 0.07, 900.0, 0.4)


def siren_loop():
    """A horn somewhere in the building that rises and falls."""
    seconds = 4.0
    t = times(seconds)
    turn = np.cumsum(311.0 - 74.0 * np.cos(2.0 * np.pi * t / seconds)) / RATE
    horn = np.tanh((np.sin(2.0 * np.pi * turn) + 0.5 * np.sin(4.0 * np.pi * turn) + 0.35 * np.sin(6.0 * np.pi * turn)) * 1.8)
    horn *= 0.25 + 0.75 * (0.5 - 0.5 * np.cos(2.0 * np.pi * t / seconds))
    return muffled(horn, 1500.0) + around(seconds, muffled(horn, 800.0) * 0.4, 0.31)


def unseen_steps():
    """Somebody else walks around down here, and stops."""
    steps, at = [], 0.0
    for number in range(6):
        steps.append(later(at, mix(punch(0.2, 150, 66, 0.035) * rng.uniform(0.5, 0.75), crack(0.09, 260, 1900, 0.018) * 1.3,
            later(0.05, band_noise(0.12, 600, 2600) * envelope(0.12, 0.03, 0.03) * 1.3))))
        at += 0.53 - 0.03 * number + rng.uniform(-0.04, 0.05)
    return muffled(far_echo(mix(*steps), 0.09, 700.0, 0.4), 1500.0)


def unseen_scratches():
    """Nails, on the other side of a wall."""
    strokes = []
    for at, seconds, loud in [(0.0, 0.5, 0.8), (0.62, 0.42, 0.6), (1.2, 0.95, 1.0)]:
        grain = band_noise(seconds, 1100, 5200) * flutter(seconds, 95.0, 0.95) ** 2 * 2.0
        squeal = tone(seconds, 1900, 2500, seconds) * flutter(seconds, 40.0, 0.9) * 0.14
        strokes.append(later(at, (grain + squeal) * swell(seconds, 0.6) * loud))
    return muffled(mix(*strokes), 3200.0)


def unseen_drag():
    """Something heavy that does not want to come along."""
    pulls = []
    for at, seconds in [(0.0, 0.8), (1.0, 0.7), (1.95, 1.1)]:
        grain = band_noise(seconds, 60, 420) * 1.6 + band_noise(seconds, 400, 1800) * flutter(seconds, 50.0, 0.9) * 0.8
        pulls.append(later(at, grain * swell(seconds, 0.7)))
    return muffled(mix(*pulls), 1300.0)


def unseen_knocks():
    """Three times, and then once more."""
    knock = mix(punch(0.2, 230, 110, 0.035), crack(0.06, 250, 1700, 0.012) * 0.8, ping(0.2, 310.0, 0.03) * 0.4)
    dry = mix(knock * 0.8, later(0.34, knock * 0.9), later(0.68, knock), later(1.8, knock * 1.15))
    return muffled(far_echo(dry, 0.08, 600.0, 0.5), 1700.0)


def unseen_door():
    """A door opens slowly, and falls shut."""
    seconds = 1.6
    share = times(seconds) / seconds
    turn = np.cumsum(np.interp(share, [0.0, 0.35, 0.6, 1.0], [205.0, 300.0, 255.0, 390.0])) / RATE
    sticks = (1.0 - (np.cumsum(np.interp(share, [0.0, 0.5, 1.0], [26.0, 17.0, 44.0])) / RATE) % 1.0) ** 1.5
    creak = np.tanh((np.sin(2.0 * np.pi * turn) + 0.6 * np.sin(2.0 * np.pi * turn * 2.63)) * 1.2) * sticks * swell(seconds, 0.7)
    slam = mix(punch(0.7, 120, 46, 0.1, 2.0) * 1.1, echoes(1.4, 0.4) * 0.5)
    return muffled(mix(creak * 0.32, later(1.75, slam)), 1000.0)


def unseen_breath():
    """Right behind you."""
    draws = whoosh(0.9, 900, 1700, 1400, width=0.5) * swell(0.9, 0.8) * flutter(0.9, 24.0, 0.4)
    lets_go = whoosh(1.4, 1300, 700, 380, width=0.6) * envelope(1.4, 0.16, 0.45) * flutter(1.4, 30.0, 0.5)
    return mix(draws * 0.6, later(1.05, lets_go))


def far_phone():
    """In one of the offices a phone rings, twice. Nobody works there any more."""
    seconds = 1.4
    t = times(seconds)
    hammer = 0.5 + 0.5 * np.sign(np.sin(2.0 * np.pi * 22.0 * t))
    bell = sum(np.sin(2.0 * np.pi * pitch * t) * loud for pitch, loud in [(1046.0, 1.0), (1318.0, 0.8), (2637.0, 0.3)])
    one = bell * (0.35 + 0.65 * hammer) * np.minimum(1.0, (seconds - t) / 0.35) * np.minimum(t / 0.01, 1.0)
    return muffled(far_echo(mix(one, later(2.5, one * 0.9)), 0.12, 700.0, 0.5), 1200.0)


def far_chains():
    """Something swings between the shelves."""
    links = []
    for swing in range(4):
        for number in range(7):
            at = swing * 0.72 + number * 0.035 * rng.uniform(0.6, 1.5)
            links.append(later(at, ring(0.3, rng.uniform(1500, 3100), 0.045) * rng.uniform(0.2, 0.8) * (1.0 - swing * 0.18)))
    return muffled(far_echo(mix(*links), 0.11, 900.0, 0.45), 2600.0)


def far_splash():
    """Something gets into the water, or out of it."""
    drops = [later(0.35 + rng.uniform(0.0, 1.0), tone(0.12, rng.uniform(500, 900), rng.uniform(900, 1700), 0.03) * envelope(0.12, 0.002, 0.02) * rng.uniform(0.1, 0.4))
             for _ in range(12)]
    body = mix(punch(0.4, 130, 60, 0.07) * 0.6, whoosh(1.1, 500, 1500, 700) * envelope(1.1, 0.03, 0.22) * 1.8)
    return muffled(far_echo(mix(body, *drops), 0.14, 900.0, 0.5), 2200.0)


def far_steam():
    """One of the pipes has had enough."""
    hiss = band_noise(2.0, 1800, 8000) * np.interp(times(2.0), [0.0, 0.05, 1.1, 2.0], [0.0, 1.0, 0.75, 0.0]) * flutter(2.0, 30.0, 0.3)
    return muffled(mix(crack(0.08, 300, 3000, 0.012) * 0.8, ring(0.5, 260.0, 0.08) * 0.5, hiss * 1.5), 3400.0)


def far_voices():
    """Too far away to understand, and it may not even be somebody."""
    words, at = [], 0.0
    for number in range(11):
        seconds = rng.uniform(0.12, 0.28)
        pitch = rng.uniform(500, 1500)
        words.append(later(at, band_noise(seconds, pitch, pitch * 1.7) * swell(seconds, 0.7) * rng.uniform(0.5, 1.0)))
        at += seconds * rng.uniform(0.75, 1.15) + (0.4 if number in [3, 7] else 0.0)
    return muffled(far_echo(mix(*words), 0.16, 900.0, 0.6), 2600.0)


def dread_loop():
    """More of a feeling than a sound: low notes that do not fit together, and high strings far above."""
    seconds = 8.0
    t = times(seconds)
    low = sum(np.sin(2.0 * np.pi * pitch * t + pitch) * loud for pitch, loud in
        [(55.0, 1.0), (58.25, 0.8), (87.25, 0.5), (92.5, 0.4), (116.5, 0.3), (174.5, 0.2)])
    high = sum(np.tanh(np.sin(2.0 * np.pi * pitch * t + 0.6 * np.sin(2.0 * np.pi * 5.25 * t)) * 1.5) * loud for pitch, loud in
        [(622.25, 1.0), (659.25, 1.0), (932.25, 0.5)])
    return low * 0.25 * flutter(seconds, 0.5, 0.3) + high * flutter(seconds, 1.0, 0.7) * 0.11 + band_noise(seconds, 200, 700) * flutter(seconds, 0.75, 0.8) * 0.25


def heartbeat():
    """Your own."""
    return mix(punch(0.35, 165, 54, 0.055, 5.0), crack(0.1, 90, 420, 0.02) * 0.6, later(0.23, punch(0.35, 140, 48, 0.045, 5.0) * 0.65))


def sting():
    """It has been there all along."""
    seconds = 1.7
    t = times(seconds)
    strings = sum(np.tanh(np.sin(2.0 * np.pi * np.cumsum(pitch * (1.0 + 0.012 * np.sin(2.0 * np.pi * 6.3 * t + pitch))) / RATE) * 2.0)
        for pitch in [740.0, 784.0, 1108.7, 1174.7, 1568.0]) * 0.2
    return mix(strings * envelope(seconds, 0.012, 0.36), punch(0.9, 130, 36, 0.16) * 1.1, band_noise(0.5, 900, 6000) * envelope(0.5, 0.005, 0.09) * 0.7)


def cabin_jolts():
    """Something holds the cabin."""
    seconds = 0.8
    turn = np.cumsum(np.interp(times(seconds) / seconds, [0.0, 0.3, 1.0], [1250.0, 1750.0, 820.0])) / RATE
    screech = np.tanh((np.sin(2.0 * np.pi * turn) + 0.7 * np.sin(2.0 * np.pi * turn * 1.51)) * 2.0) * flutter(seconds, 60.0, 0.8) * envelope(seconds, 0.03, 0.28)
    return pressed(mix(punch(0.7, 150, 40, 0.12) * 1.4, ring(1.2, 210.0, 0.25), crack(0.3, 200, 3000, 0.05), later(0.1, screech * 0.4)), 2.0)


def roof_steps():
    """Something runs over the roof of the cabin, and is gone."""
    steps = [later(number * 0.13 * rng.uniform(0.85, 1.1), mix(punch(0.16, 170, 80, 0.03) * 0.7, ping(0.3, rng.uniform(300, 420), 0.05) * 0.9,
        crack(0.05, 400, 2600, 0.008) * 1.2) * rng.uniform(0.6, 1.0)) for number in range(8)]
    return muffled(mix(*steps, later(1.25, punch(0.5, 120, 44, 0.09) * 0.9), later(1.25, ring(0.7, 190.0, 0.12) * 0.4)), 1900.0)


def lamp_bursts():
    """A tube that has had enough."""
    shards = [later(0.03 + rng.uniform(0.0, 0.5), ring(0.12, rng.uniform(2800, 5200), 0.02) * rng.uniform(0.1, 0.4)) for _ in range(10)]
    return mix(crack(0.05, 1500, 12000, 0.005) * 1.6, punch(0.12, 500, 200, 0.02) * 0.6, sparking(0.6, 70, 0.25) * 0.7, *shards)


def lamp_loop():
    """A tube that is not quite right."""
    seconds = 1.0
    gate = 0.6 + 0.4 * (flutter(seconds, 18.0, 1.0) > 0.35)
    return (buzzing(seconds, 0.9) * 0.4 + band_noise(seconds, 2500, 8000) * 0.12) * gate


def air_offices():
    """A fan that still runs somewhere, and tubes that hum."""
    seconds = 6.0
    t = times(seconds)
    hum = sum(np.sin(2.0 * np.pi * pitch * t + pitch) * loud for pitch, loud in [(100.0, 1.0), (200.0, 0.5), (300.0, 0.2), (117.5, 0.5)])
    return hum * 0.1 + band_noise(seconds, 110, 800) * flutter(seconds, 1.5, 0.35) + band_noise(seconds, 2200, 5200) * flutter(seconds, 9.0, 0.6) * 0.06


def air_storage():
    """Wind that gets in somewhere, and steel that gives a little."""
    seconds = 7.0
    out = band_noise(seconds, 160, 620) * flutter(seconds, 0.6, 0.85) * 1.3 + band_noise(seconds, 50, 170) * flutter(seconds, 0.7, 0.4)
    for at, pitch in [(1.4, 220.0), (4.9, 174.0)]:
        out += around(seconds, muffled(ring(1.6, pitch, 0.3) * envelope(1.6, 0.25, 0.4), 900.0) * 0.5, at)
    return out


def air_baths():
    """Drops that fall into the dark, each with its own echo."""
    seconds = 7.0
    out = band_noise(seconds, 90, 460) * flutter(seconds, 0.8, 0.4) * 0.5
    for number in range(11):
        pitch = rng.uniform(620, 1500)
        drop = tone(0.16, pitch * 0.7, pitch * 1.25, 0.03) * envelope(0.16, 0.0015, 0.022) * rng.uniform(0.25, 0.9)
        wet = mix(drop, later(0.13, muffled(drop, 1400.0) * 0.45), later(0.31, muffled(drop, 1000.0) * 0.25), later(0.55, muffled(drop, 700.0) * 0.15))
        out += around(seconds, wet, (number + rng.random()) * seconds / 11.0)
    return out


def air_boilers():
    """Fire behind steel, and steam that looks for a way out."""
    seconds = 7.0
    out = band_noise(seconds, 35, 210) * flutter(seconds, 2.0, 0.4) * 1.7 + band_noise(seconds, 210, 900) * flutter(seconds, 7.0, 0.7) * 0.35
    for at, long, loud in [(0.8, 1.6, 0.9), (3.7, 0.9, 0.6), (5.4, 1.3, 0.8)]:
        out += around(seconds, band_noise(long, 1700, 6500) * swell(long, 1.3) * loud, at)
    return out


def air_foundations():
    """The deepest wind there is, and it almost sings."""
    seconds = 8.0
    t = times(seconds)
    out = band_noise(seconds, 40, 190) * flutter(seconds, 0.6, 0.5) * 1.2
    for pitch, turns, loud in [(196.0, 1, 0.5), (233.0, 2, 0.35), (311.0, 1, 0.25)]:
        bend = np.cumsum(pitch + pitch * 0.035 * np.sin(2.0 * np.pi * turns * t / seconds)) / RATE
        out += (np.sin(2.0 * np.pi * bend) * 0.4 + band_noise(seconds, pitch * 0.92, pitch * 1.08) * 0.8) * flutter(seconds, 0.9, 0.95) ** 2 * loud
    return out


def door_lifts():
    """A heavy door goes up. That happens all the time, so it is a low, soft scrape, and nothing in it
    rattles or rings."""
    seconds = 1.2
    moves = np.interp(times(seconds) / seconds, [0.0, 0.16, 0.8, 1.0], [0.0, 1.0, 0.75, 0.0])
    turn = np.cumsum(np.interp(times(seconds) / seconds, [0.0, 1.0], [82.0, 110.0])) / RATE
    hums = (np.sin(2.0 * np.pi * turn) + 0.4 * np.sin(4.0 * np.pi * turn)) * 0.13
    scrapes = band_noise(seconds, 120, 520) * flutter(seconds, 8.0, 0.5)
    stops = later(1.02, punch(0.18, 130, 75, 0.03, 1.4) * 0.22)
    return muffled(mix((scrapes + hums) * moves, punch(0.2, 120, 65, 0.035, 1.4) * 0.26, stops), 650.0)


def door_drops():
    """And settles again, with a thud that is more felt than heard."""
    falls = band_noise(0.36, 110, 480) * np.linspace(0.1, 0.55, int(0.36 * RATE))
    thud = mix(punch(0.5, 105, 46, 0.075, 1.6) * 0.9, band_noise(0.3, 90, 520) * envelope(0.3, 0.004, 0.05) * 1.6)
    return muffled(mix(falls, later(0.33, thud)), 560.0)


def door_slides():
    """There is power, so it only takes a breath."""
    return muffled(whoosh(0.42, 240, 760, 380, width=0.8) * envelope(0.42, 0.08, 0.13), 900.0)


def stalker_loop():
    """Many of them whisper at once, and nobody can make out a word."""
    seconds = 6.0
    out = band_noise(seconds, 260, 760) * flutter(seconds, 0.67, 0.9) * 0.55
    for voice in range(6):
        pitch = rng.uniform(1300, 3000)
        talks = np.clip(flutter(seconds, rng.uniform(6.0, 9.0), 1.0) * 1.7 - 0.6, 0.0, 1.0) * flutter(seconds, 0.83, 1.0) ** 2
        out += band_noise(seconds, pitch, pitch * 2.1) * talks * rng.uniform(0.6, 1.2)
    return out


def stalker_screams():
    """It has been looked at for long enough."""
    seconds = 1.7
    t = times(seconds)
    share = t / seconds
    pitch = np.interp(share, [0.0, 0.07, 0.3, 0.6, 1.0], [640.0, 1980.0, 1720.0, 1380.0, 470.0])
    pitch = pitch * (1.0 + 0.045 * np.sin(2.0 * np.pi * 11.0 * t) + band_noise(seconds, 25, 120) * 0.32)
    turn = 2.0 * np.pi * np.cumsum(pitch) / RATE
    voice = np.tanh(np.sin(turn) * 3.0) + 0.7 * np.tanh(np.sin(turn * 1.488) * 3.0) + 0.4 * np.tanh(np.sin(turn * 0.503) * 2.0)
    shape = np.minimum(t / 0.05, 1.0) * np.minimum((seconds - t) / 0.75, 1.0)
    air = band_noise(seconds, 2400, 9000) * flutter(seconds, 45.0, 0.6)
    return pressed((voice * 0.42 + air * 1.2 + growl(seconds, [110, 190, 160, 70], 29.0, 3.0) * 0.45) * shape, 1.8)


def stalker_step():
    """A long bare foot, and it is in a hurry."""
    return mix(punch(0.22, 135, 52, 0.032) * 0.8, crack(0.07, 700, 4200, 0.008) * 0.45, later(0.028, crack(0.06, 1700, 7000, 0.006) * 0.3))


def stalker_strikes():
    """An arm that is far too long."""
    return mix(whoosh(0.42, 420, 3800, 700) * envelope(0.42, 0.09, 0.08) * 1.3, later(0.1, crack(0.3, 500, 6500, 0.035) * 0.8), later(0.1, punch(0.4, 180, 46, 0.06)))


def stalker_flees():
    """That was enough for now."""
    seconds = 1.3
    t = times(seconds)
    pitch = np.interp(t / seconds, [0.0, 0.12, 0.5, 1.0], [820.0, 1240.0, 690.0, 240.0])
    pitch = pitch * (1.0 + 0.07 * np.sin(2.0 * np.pi * 8.5 * t) + band_noise(seconds, 20, 80) * 0.25)
    turn = 2.0 * np.pi * np.cumsum(pitch) / RATE
    voice = np.tanh(np.sin(turn) * 2.2) + 0.5 * np.tanh(np.sin(turn * 1.503) * 2.2)
    return (voice * 0.5 + band_noise(seconds, 1100, 5200) * 0.9) * np.minimum(t / 0.04, 1.0) * np.minimum((seconds - t) / 0.8, 1.0)


def stalker_leaves():
    """All air is drawn in, and with it goes whoever stood there."""
    seconds = 0.8
    draws = whoosh(seconds, 420, 900, 2900, width=0.6) * np.interp(times(seconds) / seconds, [0.0, 0.9, 1.0], [0.0, 1.0, 0.0]) ** 2
    return mix(draws, later(0.7, punch(0.6, 88, 34, 0.12)))


def switch_loop():
    """A lever as heavy as a man goes over, tooth by tooth. Repeats without a seam."""
    seconds, teeth = 1.6, 8
    turn = 2.0 * np.pi * times(seconds)
    groans = sum(np.sin(turn * pitch) * loud for pitch, loud in [(55.0, 1.0), (110.0, 0.5), (137.5, 0.35), (221.25, 0.2)])
    total = groans * (0.7 + 0.3 * np.sin(turn * teeth / seconds)) * 0.1 + band_noise(seconds, 90, 420) * flutter(seconds, 9.0, 0.6) * 0.35
    tooth = mix(punch(0.14, 190, 80, 0.022, 1.6) * 0.5, crack(0.05, 300, 1300, 0.007) * 0.35)
    for number in range(teeth):
        at = int((number + 0.15) * seconds / teeth * RATE)
        total[at: at + len(tooth)] += tooth * rng.uniform(0.75, 1.0)
    return muffled(total, 1100.0)


def switch_thrown():
    """It falls into place, and all the power of the floor comes back in one go."""
    seconds = 2.6
    t = times(seconds)
    turn = np.cumsum(np.interp(t / seconds, [0.0, 0.25, 1.0], [34.0, 98.0, 100.0])) / RATE
    hum = sum(np.sin(2.0 * np.pi * turn * part) / part for part in [1, 2, 3, 4]) * swell(seconds, 1.3) * 0.35
    return muffled(mix(
        punch(0.6, 210, 44, 0.12, 4.0) * 1.1,
        crack(0.3, 180, 1500, 0.04) * 0.9,
        ring(0.9, 310.0, 0.22) * 0.35,
        later(0.13, punch(0.5, 150, 40, 0.1, 3.0) * 0.6),
        hum,
    ), 2200.0)


def stone_breaks(deep):
    """One crack that goes through a whole floor."""
    return mix(
        np.tanh(crack(0.5, 140, 1900, 0.05) * 3.0) * 0.8,
        punch(0.6, deep * 3.4, deep, 0.13, 3.4),
        later(0.05, band_noise(0.6, 240, 1500) * envelope(0.6, 0.01, 0.12) * 0.9),
    )


def room_cracks():
    """The ground gives, once, twice, and then everywhere. Dull enough to be heard many times."""
    seconds = 1.7
    growing = (times(seconds) / seconds) ** 1.5
    rumble = band_noise(seconds, 38, 190) * flutter(seconds, 16.0, 0.6) * growing * 2.6
    gravel = band_noise(seconds, 500, 1900) * flutter(seconds, 30.0, 0.95) * growing * 0.4
    return muffled(mix(
        rumble + gravel,
        *[later(at, stone_breaks(deep) * loud) for at, deep, loud in [(0.0, 48.0, 1.0), (0.42, 61.0, 0.45), (0.74, 54.0, 0.6), (1.02, 66.0, 0.5)]],
    ), 1700.0)


def falling_away(seconds, deep):
    """Tons of it go down, and the further down they are, the duller they get."""
    share = times(seconds) / seconds
    near = band_noise(seconds, 60, 900) * np.exp(-share * 7.0)
    far = band_noise(seconds, 32, 200) * np.exp(-share * 3.2) * 1.8
    return mix(stone_breaks(deep), (near + far) * flutter(seconds, 11.0, 0.55) * 1.7)


def room_falls():
    """One room goes down into the deep. Nothing ever hits the ground."""
    seconds = 3.4
    chunks = np.zeros(int(seconds * RATE))
    for start in np.sort(rng.uniform(0.02, 0.8, 9)):
        chunk = punch(0.3, rng.uniform(150, 260), rng.uniform(45, 80), 0.05, 2.0) * rng.uniform(0.2, 0.5) * np.exp(-start * 1.6)
        at = int(start * RATE)
        chunks[at: at + len(chunk)] += chunk
    groan = tone(2.4, 96.0, 41.0, 0.9) * envelope(2.4, 0.2, 0.7) * 0.5
    return muffled(mix(falling_away(seconds, 42.0), chunks, later(0.2, groan)), 1300.0)


def all_falls():
    """Whatever is left of the floor goes down at once."""
    seconds = 6.0
    pieces = [later(at, falling_away(3.4, deep) * loud) for at, deep, loud in
        [(0.0, 40.0, 1.0), (0.3, 52.0, 0.7), (0.62, 45.0, 0.9), (0.95, 58.0, 0.6), (1.4, 38.0, 0.9), (2.0, 47.0, 0.5)]]
    wind = whoosh(seconds, 90, 240, 120, 70, width=1.0) * swell(seconds, 1.4) * 1.4
    return muffled(mix(*pieces, wind), 1200.0)


def it_stirs():
    """Something is down there, and it is not a machine. It is so big that its voice takes its time."""
    seconds = 7.0
    share = times(seconds) / seconds
    bend = np.interp(share, [0.0, 0.18, 0.45, 0.7, 1.0], [31.0, 43.0, 39.0, 46.0, 27.0]) * (1.0 + 0.012 * np.sin(2.0 * np.pi * 2.3 * times(seconds)))
    turn = 2.0 * np.pi * np.cumsum(bend) / RATE
    # It opens and shuts a throat as long as a hall, so other parts of its voice come through.
    throat = 150.0 + 190.0 * np.sin(np.pi * share) ** 2 + 40.0 * np.sin(2.0 * np.pi * 0.61 * times(seconds))
    voice = np.zeros(len(share))
    for part in range(1, 17):
        near = np.exp(-(((bend * part - throat) / 95.0) ** 2)) + 0.5 * np.exp(-(((bend * part - throat * 2.3) / 130.0) ** 2))
        voice += np.sin(turn * part + part * 1.7) * (near + 0.35 / part)
    breath = band_noise(seconds, 70, 340) * (0.5 + 0.5 * np.sin(turn)) * 1.1
    shape = np.interp(share, [0.0, 0.2, 0.5, 0.75, 1.0], [0.0, 0.85, 0.7, 1.0, 0.0])
    return far_echo(np.tanh((voice * 0.45 + breath) * shape * 1.5), 0.55, 260.0, 0.6)


def it_passes_loop():
    """It goes by below the ground, and it takes a while, because there is so much of it. More of a
    weight than a sound, that grinds along the stone and lets the pipes groan. Repeats without a seam."""
    seconds = 8.0
    t = times(seconds)
    weight = sum(np.sin(2.0 * np.pi * pitch * t + pitch) * loud for pitch, loud in
        [(36.75, 1.0), (55.0, 0.8), (73.5, 0.7), (77.75, 0.6), (110.25, 0.35)])
    grinds = band_noise(seconds, 70, 260) * (0.55 + 0.45 * np.sin(2.0 * np.pi * 0.25 * t)) * flutter(seconds, 7.0, 0.35)
    out = weight * 0.13 * flutter(seconds, 0.75, 0.5) + grinds * 1.5
    for at, pitches, loud in [(0.9, [92.0, 71.0, 84.0], 0.5), (3.7, [126.0, 98.0, 88.0], 0.35), (6.1, [81.0, 88.0, 62.0], 0.55)]:
        length = 2.2
        bend = np.interp(times(length) / length, np.linspace(0.0, 1.0, 3), pitches) * (1.0 + 0.015 * np.sin(2.0 * np.pi * 4.3 * times(length)))
        turn = np.cumsum(bend) / RATE
        steel = sum(np.sin(2.0 * np.pi * turn * part) * high for part, high in [(1.0, 1.0), (2.41, 0.6), (3.93, 0.3)])
        out += around(seconds, steel * swell(length, 1.4) * loud * 0.5, at)
    return muffled(out, 420.0)


def it_wakes():
    """All of it, at last. It begins below everything that can be heard, and it does not stop where a
    voice would."""
    seconds = 7.5
    t = times(seconds)
    share = t / seconds
    grows = np.interp(share, [0.0, 0.12, 0.45, 0.78, 1.0], [0.0, 0.25, 0.6, 1.0, 0.0])
    slides = np.interp(share, [0.0, 0.3, 0.62, 1.0], [1.0, 0.94, 1.26, 1.19])
    choir = np.zeros(len(t))
    for pitch, loud in [(41.2, 1.0), (61.7, 0.8), (82.4, 0.8), (87.3, 0.6), (123.5, 0.55), (130.8, 0.4), (174.6, 0.3), (246.9, 0.16)]:
        wavers = 1.0 + 0.012 * np.sin(2.0 * np.pi * rng.uniform(2.2, 4.6) * t + rng.uniform(0.0, 6.0))
        turn = 2.0 * np.pi * np.cumsum(pitch * slides * wavers) / RATE
        choir += np.tanh(np.sin(turn) * (1.0 + 2.2 * grows)) * loud
    air = whoosh(seconds, 90, 300, 700, 420, width=1.1) * grows ** 2 * 1.1
    stone = band_noise(seconds, 34, 180) * flutter(seconds, 9.0, 0.5) * grows * 2.2
    return muffled(choir * 0.3 * grows + air + stone, 1500.0)


def turns_offices():
    """Chairs turn around on their own legs, all of them at once, and stand still."""
    chairs = []
    for at, seconds, low, loud in [(0.0, 0.46, 260, 0.8), (0.07, 0.38, 340, 0.6), (0.15, 0.52, 210, 1.0)]:
        grain = band_noise(seconds, low, low * 4.5) * flutter(seconds, 62.0, 0.9) * swell(seconds, 0.7)
        chairs.append(later(at, grain * loud))
        chairs.append(later(at + seconds, mix(punch(0.12, 210, 120, 0.02) * 0.34, crack(0.05, 300, 1700, 0.01) * 0.4) * loud))
    return muffled(far_echo(mix(*chairs), 0.05, 900.0, 0.25), 1900.0)


def turns_storage():
    """Boxes and boards move a little, one after the other."""
    parts = []
    for at, seconds, loud in [(0.0, 0.34, 0.7), (0.3, 0.42, 1.0), (0.68, 0.24, 0.5)]:
        parts.append(later(at, band_noise(seconds, 150, 900) * flutter(seconds, 34.0, 0.8) * swell(seconds, 0.6) * loud))
        parts.append(later(at + seconds, punch(0.16, 130, 78, 0.03) * 0.32 * loud))
    return muffled(far_echo(mix(*parts), 0.08, 700.0, 0.3), 1300.0)


def turns_baths():
    """Wet feet, without any shoes. They stop when you do."""
    steps, at = [], 0.0
    for number in range(4):
        slap = mix(crack(0.09, 500, 3200, 0.014) * 0.8, punch(0.1, 170, 100, 0.02) * 0.4,
            later(0.04, whoosh(0.16, 900, 1700, 800, width=0.6) * envelope(0.16, 0.02, 0.04) * 0.6))
        steps.append(later(at, slap * [0.6, 0.8, 1.0, 0.85][number]))
        at += [0.36, 0.33, 0.42, 0.0][number]
    return muffled(far_echo(mix(*steps), 0.13, 1000.0, 0.45), 2300.0)


def turns_boilers():
    """All needles jump at once, and then the iron settles."""
    ticks = [later(rng.uniform(0.0, 0.22), ring(0.12, rng.uniform(1700, 3300), 0.018) * rng.uniform(0.12, 0.4)) for _ in range(12)]
    groan = tone(0.9, 118, 92, 0.4) * flutter(0.9, 26.0, 0.8) * swell(0.9, 0.6) * 0.35
    return muffled(far_echo(mix(*ticks, later(0.24, groan), later(0.24, band_noise(0.7, 200, 900) * envelope(0.7, 0.08, 0.16) * 0.7)), 0.09, 800.0, 0.35), 2100.0)


def turns_foundations():
    """Cloth, and many knees on stone. Then somebody breathes in."""
    cloth = [later(at, band_noise(0.3, 700, 3000) * flutter(0.3, 40.0, 0.7) * swell(0.3, 0.6) * loud) for at, loud in [(0.0, 0.7), (0.09, 1.0), (0.2, 0.8)]]
    knees = [later(at, band_noise(0.24, 180, 700) * flutter(0.24, 50.0, 0.8) * swell(0.24, 0.6) * 0.9) for at in [0.06, 0.17, 0.3]]
    breath = whoosh(0.8, 700, 1500, 1900, width=0.45) * swell(0.8, 0.9) * 0.45
    return muffled(far_echo(mix(*cloth, *knees, later(0.62, breath)), 0.14, 800.0, 0.4), 2400.0)


def lid_opens():
    """Something wet and heavy comes apart."""
    seconds = 1.0
    sticks = whoosh(seconds, 380, 620, 1100, width=0.7) * flutter(seconds, 38.0, 0.95) ** 1.6 * swell(seconds, 1.2)
    drips = [later(rng.uniform(0.25, 0.85), tone(0.07, rng.uniform(300, 520), rng.uniform(620, 1100), 0.02) * envelope(0.07, 0.002, 0.014) * rng.uniform(0.1, 0.3))
             for _ in range(9)]
    return muffled(mix(sticks, *drips, punch(0.3, 90, 52, 0.06) * 0.25), 1800.0)


def they_sleep_loop():
    """Many people sleep in the same room, each of them at their own pace. Repeats without a seam."""
    seconds = 10.0
    out = np.zeros(int(seconds * RATE))
    for often, first, low, loud in [(2, 0.0, 420, 1.0), (3, 0.9, 560, 0.7), (2, 2.6, 330, 0.9), (3, 2.2, 640, 0.5)]:
        for number in range(often):
            at = first + number * seconds / often + rng.uniform(-0.15, 0.15)
            draws = band_noise(1.3, low * 1.6, low * 4.2) * swell(1.3, 1.3) * 0.5
            lets_go = band_noise(1.7, low, low * 3.0) * swell(1.7, 0.9)
            out += around(seconds, draws * loud, at) + around(seconds, lets_go * loud, at + 1.5)
    return muffled(out, 1500.0)


def cage_swings_loop():
    """Something heavy hangs from a chain and swings to and fro. Repeats without a seam."""
    seconds = 8.0
    out = np.zeros(int(seconds * RATE))
    for at, length, pitch, loud in [(0.2, 1.2, 410.0, 1.0), (2.3, 1.0, 335.0, 0.7), (4.2, 1.3, 425.0, 0.9), (6.2, 0.9, 340.0, 0.75)]:
        t = times(length)
        # Old iron sticks and slips, so many times a second.
        turn = np.cumsum(np.interp(t / length, [0.0, 0.5, 1.0], [24.0, 47.0, 28.0])) / RATE
        creak = np.exp(-(turn % 1.0) * 7.0) * (np.sin(2.0 * np.pi * pitch * t) + 0.6 * np.sin(2.0 * np.pi * pitch * 2.27 * t))
        out += around(seconds, creak * swell(length, 1.3) * loud, at)
        for _ in range(3):
            out += around(seconds, ring(0.25, rng.uniform(1300, 2300), 0.04) * rng.uniform(0.04, 0.12), at + length * rng.uniform(0.6, 1.2))
    return muffled(out, 1900.0)


def they_sing_loop():
    """People sing without words, very low and all together. The notes hardly move, and they never get
    to where a song would end. Repeats without a seam."""
    seconds = 12.0
    t = times(seconds)
    out = band_noise(seconds, 300, 900) * 0.04
    chords = [(110.0, 165.0, 261.5), (110.0, 174.5, 247.0), (104.0, 165.0, 247.0), (98.0, 155.5, 261.5)]
    part = seconds / len(chords)
    for number, notes in enumerate(chords):
        away = np.abs((t - number * part + seconds * 0.5) % seconds - seconds * 0.5)
        here = 0.5 + 0.5 * np.cos(np.pi * np.minimum(away / part, 1.0))
        for note in notes:
            for singer in range(3):
                # Whatever goes round a whole number of times ends where it has begun.
                pitch = np.round(note * rng.uniform(0.994, 1.006) * seconds) / seconds
                wavers = 0.9 * np.sin(2.0 * np.pi * rng.integers(50, 70) / seconds * t + rng.uniform(0.0, 6.0))
                turn = 2.0 * np.pi * pitch * t + wavers * note / 200.0
                for over in range(1, 9):
                    loud = np.exp(-(((note * over - 330.0) / 150.0) ** 2)) + 0.35 * np.exp(-(((note * over - 820.0) / 180.0) ** 2)) + 0.05 / over
                    out += np.sin(turn * over + singer * over) * loud * here * 0.16
    return muffled(out * flutter(seconds, 1.0, 0.25), 1300.0)


def they_pray_loop():
    """All of them say the same words at the same time, and nobody knows that language any more. Repeats
    without a seam."""
    seconds = 9.0
    out = np.zeros(int(seconds * RATE))
    vowels = [(310, 880), (520, 1050), (400, 1500), (620, 1250), (330, 1900)]
    words, at = [], 0.2
    while at < seconds - 0.9:
        length = rng.choice([0.2, 0.26, 0.34])
        words.append((at, length * 1.25, vowels[rng.integers(len(vowels))]))
        at += length + (0.45 if rng.random() < 0.22 else 0.03)
    for pitch, late, loud in [(87.0, 0.0, 1.0), (92.5, 0.035, 0.8), (104.0, 0.06, 0.6), (130.0, 0.02, 0.4)]:
        for begins, length, (low, high) in words:
            turn = 2.0 * np.pi * pitch * times(length)
            voice = sum(np.sin(turn * over + over) * (np.exp(-(((pitch * over - low) / 90.0) ** 2)) + 0.5 * np.exp(-(((pitch * over - high) / 140.0) ** 2)))
                        for over in range(1, 24))
            out += around(seconds, voice * swell(length, 0.6) * loud, begins + late)
    return muffled(out, 1300.0)


def nine_beats_loop():
    """Far too slow for a heart, and it is made of iron. Repeats without a seam."""
    seconds = 3.6
    beats = mix(punch(0.55, 190, 66, 0.09, 6.0), later(0.36, punch(0.5, 160, 58, 0.08, 6.0) * 0.7))
    iron = mix(ring(1.8, 131.0, 0.5), ring(1.8, 218.0, 0.35) * 0.5) * 0.1
    return muffled(around(seconds, beats, 0.1) + around(seconds, iron, 0.12) + around(seconds, iron * 0.7, 0.48), 700.0)


def glass_breaks():
    """A tube with nothing in it that could go off."""
    shards = [later(rng.uniform(0.0, 0.17), ring(0.14, rng.uniform(2600, 5600), 0.022) * rng.uniform(0.12, 0.45)) for _ in range(10)]
    return mix(crack(0.06, 1800, 12000, 0.008) * 1.5, punch(0.1, 620, 260, 0.018) * 0.5, *shards)


def glass_lands():
    """Some of it breaks once more down there, and the rest jumps about and lies still."""
    pieces = []
    for _ in range(24):
        at = rng.exponential(0.17)
        pitch = rng.uniform(2300, 6200)
        loud = rng.uniform(0.15, 0.6) * np.exp(-at / 0.5)
        pieces.append(later(at, mix(ring(0.1, pitch, 0.016), crack(0.03, 3000, 12000, 0.004) * 0.6) * loud))
        pieces.append(later(at + rng.uniform(0.07, 0.15), ring(0.08, pitch * 1.04, 0.011) * loud * 0.4))
    return mix(*pieces)


if __name__ == "__main__":
    for make in [jump, land, slide, slide_loop, latch, kick, edge, wind_loop]:
        save(make.__name__, make())
    save("edge_perfect", edge(1760.0))
    for number in range(1, 5):
        save(f"step_{number}", step())
    # New sounds go last, so the ones above stay exactly as they were.
    for make in [pad, tile, rifle]:
        save(make.__name__, make())
    used_up(0.56)
    save("rocket", rocket())
    used_up(0.3)
    for make in [
        grenade, plasma, explosion, bounce,
        hit, hit_head, hurt, fall_apart, swap, click, heal, heal_back, dash,
        slash, slash_heavy, draw_blade, twirl, cut, scrape, warn, reveal,
        dive, slam,
    ]:
        save(make.__name__, make())
    # None is the place of a sound that is gone, so those after it stay as they were, too.
    for seed, make in enumerate([
        shotgun, rail, desert_eagle, kill, kill_special, rail_hit,
        load_out, load_in, load_snap, pump, shot_in, charge, shotgun_hit, hit_hard,
        gate, launch, lava_loop, abyss_loop, lost, burn_up,
        katana_draw, katana_cut, katana_heavy, katana_in, katana_show,
        knife_draw, knife_stab, knife_heavy, knife_flips, katana_ready, katana_through,
        revolver, revolver_burst, revolver_charge, revolver_full,
        revolver_open, revolver_cases, revolver_in, revolver_shut,
        grapple, grapple_off, shockwave, blink, rewind, wall_up, wall_down, wall_breaks,
        None, swap_done, cloak, cloak_off, overdrive, overdrive_off, ready,
        rail_on, rail_loop, water_loop, eaten,
        gun_catch, rail_turn, tumble, ball_run, drum_run, revolver_run, revolver_twirl,
        bat_draw, bat_swing, bat_heavy, bat_hit, bat_home_run, bat_bonk, bat_show, far_away, far_star,
        bat_shot,
        dodge_loop, dodge_serve, dodge_on_you,
        card,
        rim_breaks,
        slipstream, slip_back,
        elevator_loop, elevator_gate, elevator_bell, depths_loop, far_groan, far_bang, lights_out,
        crawler_loop, crawler_screech, monster_dies, statue_loop, statue_strike,
        thrower_loop, thrower_rips, head_flies, head_bursts, brute_roars, brute_step, brute_crash,
        giant_stomp, giant_groan, giant_beam_loop, giant_dies, got_up, went_down, ammo_box,
        fuse_beep, fuse_up, fuse_down, fuse_in, generator_starts, generator_on, generator_runs,
        breaker_on, breaker_off, breaker_tick, siren_loop,
        unseen_steps, unseen_scratches, unseen_drag, unseen_knocks, unseen_door, unseen_breath,
        far_phone, far_chains, far_splash, far_steam, far_voices, dread_loop, heartbeat, sting,
        cabin_jolts, roof_steps, lamp_bursts, lamp_loop,
        air_offices, air_storage, air_baths, air_boilers, air_foundations,
        door_lifts, door_drops, door_slides,
        stalker_loop, stalker_screams, stalker_step, stalker_strikes, stalker_flees, stalker_leaves,
        switch_loop, switch_thrown, room_cracks, room_falls, all_falls, it_stirs,
        it_passes_loop, it_wakes,
        turns_offices, turns_storage, turns_baths, turns_boilers, turns_foundations,
        lid_opens, they_sleep_loop, cage_swings_loop, they_sing_loop, they_pray_loop, nine_beats_loop,
        glass_breaks, glass_lands,
    ]):
        if make:
            save_changed(make, seed)
