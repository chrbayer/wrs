#!/usr/bin/env python3
"""Computes all sound effects of the app. Needs numpy only.

Everything is made from sine waves and noise, so no foreign recordings are
involved. The end of a game sounds as in Fogfront, and the tools come from
there as well. Usage: tool/art/make_sounds.py
"""
import wave
from pathlib import Path

import numpy as np

RATE = 22050
OUT = Path(__file__).resolve().parents[2] / "app/assets/sounds"


def time(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def fade(x, attack=0.005, release=0.03):
    a, r = int(RATE * attack), int(RATE * release)
    x = x.copy()
    x[:a] *= np.linspace(0, 1, a)
    x[-r:] *= np.linspace(1, 0, r)
    return x


def mix(seconds, *parts):
    """Adds (start, volume, samples)."""
    out = np.zeros(len(time(seconds)))
    for start, volume, x in parts:
        i = int(RATE * start)
        x = x[: len(out) - i]
        out[i : i + len(x)] += volume * x
    return out


def sweep(start, end, seconds, decay):
    t = time(seconds)
    f = end + (start - end) * np.exp(-t * 18)
    return np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-decay * t)


def noise(seconds, low, high, seed, steep=4):
    """Noise between two frequencies. Every sound has dice of its own, so that
    changing one leaves the others as they are."""
    n = len(time(seconds))
    f = np.fft.rfftfreq(n, 1 / RATE)
    x = np.fft.rfft(np.random.default_rng(seed).standard_normal(n))
    x = np.fft.irfft(x / (1 + (f / high) ** steep) * (1 - 1 / (1 + (f / low) ** steep)), n)
    return x / np.abs(x).max()


def moving(seconds, pitch, width, seed):
    """Noise in a narrow band whose [pitch] changes, such as a jet."""
    n = len(time(seconds))
    f = np.fft.fftfreq(n, 1 / RATE)
    dice = np.random.default_rng(seed)
    x = np.fft.ifft(np.fft.fft(dice.standard_normal(n) + 1j * dice.standard_normal(n)) * np.exp(-0.5 * (f / width) ** 2))
    x = (x * np.exp(2j * np.pi * np.cumsum(pitch) / RATE)).real
    return x / np.abs(x).max()


def glide(pitch, harmonics=(1,)):
    """A tone whose [pitch] changes."""
    phase = 2 * np.pi * np.cumsum(pitch) / RATE
    return sum(v * np.sin(phase * (k + 1)) for k, v in enumerate(harmonics)) / sum(harmonics)


def bell(freq, seconds, decay=5):
    t = time(seconds)
    x = sum(v * np.sin(2 * np.pi * freq * r * t) * np.exp(-decay * r**0.5 * t) for r, v in ((1, 1), (2.01, 0.35), (3.02, 0.12)))
    return fade(x, 0.004, 0.05)


def pad(freqs, seconds, attack=0.08, release=0.5):
    """A soft chord of several slightly different voices."""
    t = time(seconds)
    x = sum(np.sin(2 * np.pi * f * d * k * t + k + d * 900) / k**2 for f in freqs for d in (0.997, 1, 1.004) for k in (1, 2, 3))
    return fade(x / np.abs(x).max(), attack, release)


def boom(seconds, depth, decay, seed):
    t = time(seconds)
    x = (1.0 * noise(seconds, 25, 380, seed) * np.exp(-decay * t) + 0.5 * noise(seconds, 500, 4500, seed + 1) * np.exp(-34 * t)
         + 0.9 * sweep(depth * 3, depth, seconds, decay))
    return fade(x, 0.002, 0.12)


def select():
    return bell(1250, 0.16, 26)


def order():
    return mix(0.24, (0, 0.8, bell(620, 0.1, 30)), (0.07, 1, bell(930, 0.16, 22)))


def undo():
    return mix(0.24, (0, 0.8, bell(930, 0.1, 30)), (0.07, 1, bell(620, 0.16, 22)))


def route():
    return mix(0.6, *((0.11 * i, 0.6 + 0.2 * i, bell(f, 0.32, 11)) for i, f in enumerate((660, 880, 1320))))


def flyby(seconds, top, seed, power=1.0):
    """One small ship that starts close by and is gone at once."""
    t = time(seconds)
    s = t / seconds
    # It climbs, and falls off in pitch once it is past.
    pitch = top * (0.45 + 0.75 * s**0.7 - 0.55 * np.maximum(0, s - 0.5))
    shape = np.minimum(1, t / 0.05) * (1 - s) ** 1.3
    jet = moving(seconds, 2.6 * pitch, 420, seed) + 0.5 * moving(seconds, 1.1 * pitch, 160, seed + 1)
    return fade((0.8 * jet + 0.3 * glide(pitch, (1, 0.5, 0.35, 0.2))) * shape * power, 0.004, 0.1)


def fighters():
    # A swarm: one after another, none like the one before.
    return hall(mix(1.9, (0, 1, flyby(1.15, 520, 71)), (0.13, 0.75, flyby(1.05, 610, 73)), (0.24, 0.8, flyby(1.2, 470, 75)),
                    (0.38, 0.55, flyby(1.1, 680, 77)), (0.52, 0.45, flyby(1.2, 560, 79))), 0.18)


def bombers():
    # Heavy engines that first have to get going.
    n = 2.7
    t = time(n)
    s = t / n
    pitch = 34 + 34 * np.minimum(1, s * 1.7) ** 1.5
    beat = 0.75 + 0.25 * np.sin(2 * np.pi * np.cumsum(pitch / 4) / RATE)
    engine = glide(pitch, (1, 0.9, 0.7, 0.5, 0.35, 0.25, 0.2)) + 0.8 * glide(pitch * 1.012, (1, 0.8, 0.6, 0.4, 0.3))
    # Phones can only play what is above 250 Hz or so.
    roar = noise(n, 50, 420, 81) + 0.9 * moving(n, 380 + 420 * s, 200, 83) + 0.35 * noise(n, 500, 2200, 87)
    shape = np.minimum(1, t / 0.35) * (1 - s) ** 0.9
    ignition = 0.9 * boom(0.8, 38, 6, 85)
    return hall(mix(n, (0, 1, (0.55 * engine * beat + 0.8 * roar) * shape), (0, 0.7, ignition)), 0.2)


def round_():
    # Something very large is set in motion.
    n = 1.3
    t = time(n)
    s = t / n
    rush = moving(n, 180 + 620 * np.sin(np.pi * s) ** 2, 130, 91) * np.sin(np.pi * s) ** 1.5
    return fade(0.7 * rush + 0.8 * pad((65.4, 98.0), n, 0.1, 0.6) * (1 - s), 0.02, 0.3)


def zap(seed, top, seconds=0.2):
    t = time(seconds)
    pitch = 160 + top * np.exp(-t * 20)
    return fade((glide(pitch, (1, 0.5, 0.3, 0.2)) + 0.25 * noise(seconds, 900, 6000, seed) * np.exp(-60 * t)) * np.exp(-15 * t), 0.001, 0.03)


def battle():
    dice = np.random.default_rng(101)
    at = np.cumsum(dice.uniform(0.05, 0.13, 13))
    shots = [(a, dice.uniform(0.45, 0.9), zap(103 + i, (1900, 1250)[i % 2] * dice.uniform(0.85, 1.15))) for i, a in enumerate(at)]
    return hall(mix(2.1, *shots, (0.42, 0.6, boom(0.8, 60, 7, 131)), (1.0, 0.8, boom(1.0, 48, 5, 133))), 0.22)


def bombard():
    # Bombs that fall, and what they do.
    t = time(0.75)
    fall = glide(1500 - 1250 * (t / 0.75) ** 0.8, (1, 0.2)) * np.sin(np.pi * t / 0.75) ** 0.7
    return hall(mix(2.6, (0, 0.28, fade(fall)), (0.12, 0.2, fade(fall)), (0.62, 0.5, fade(noise(1.6, 350, 1800, 147) * np.exp(-3.2 * time(1.6)), 0.002, 0.2)), (0.62, 1, boom(1.3, 36, 4, 141)), (0.86, 0.8, boom(1.2, 42, 4.5, 143)),
                    (1.13, 1, boom(1.4, 30, 3.4, 145))), 0.22)


def batteries():
    # Heavy guns on the ground: each one charges and fires.
    def gun(seed):
        t = time(0.55)
        load = glide(200 + 1500 * (t[: int(RATE * 0.12)] / 0.12) ** 2)
        return mix(0.55, (0, 0.25, fade(load, 0.01, 0.01)), (0.11, 1, zap(seed, 900, 0.4)), (0.11, 0.8, boom(0.42, 70, 11, seed + 1)))
    return hall(mix(1.9, *((0.3 * i, 1 - 0.12 * i, gun(151 + 2 * i)) for i in range(4))), 0.2)


def built():
    def hit(f, seed):
        t = time(0.4)
        return fade(sum(v * np.sin(2 * np.pi * f * r * t) for r, v in ((1, 1), (2.76, 0.6), (5.4, 0.3))) * np.exp(-13 * t)
                    + 0.4 * noise(0.4, 1500, 8000, seed) * np.exp(-90 * t), 0.001, 0.05)
    return hall(mix(1.0, (0, 0.8, hit(520, 161)), (0.17, 0.7, hit(560, 163)), (0.34, 1, hit(700, 165)), (0.34, 0.5, bell(1400, 0.6, 7))), 0.15)


def capture():
    return hall(mix(1.9, (0, 0.6, pad((261.6, 392.0), 0.5)), (0.22, 0.8, pad((329.6, 523.3), 0.5)), (0.44, 1, pad((261.6, 392.0, 659.3, 784.0), 1.3)),
                    (0.44, 0.35, bell(1568, 1.0, 4))), 0.3)


def alarm():
    def cry(seconds):
        t = time(seconds)
        return fade(glide(740 - 260 * t / seconds, (1, 0.6, 0.45, 0.3, 0.2)), 0.02, 0.06)
    return hall(mix(1.6, *((0.42 * i, 1 - 0.1 * i, cry(0.34)) for i in range(3))), 0.2)


def uprising():
    # Many voices far away, and somebody beating on metal.
    n = 2.2
    t = time(n)
    shape = np.sin(np.pi * np.minimum(1, t / n * 1.1)) ** 0.6
    crowd = sum(moving(n, f + 60 * np.sin(2 * np.pi * r * t + k), 90, 171 + k) * (0.6 + 0.4 * np.sin(2 * np.pi * (r + 1.3) * t + 2 * k))
                for k, (f, r) in enumerate(((430, 1.1), (620, 1.7), (900, 1.4), (1250, 2.1))))
    def beat(seed):
        s = time(0.3)
        return fade(sum(np.sin(2 * np.pi * f * s) for f in (310, 467, 811)) / 3 * np.exp(-17 * s) + 0.3 * noise(0.3, 700, 5000, seed) * np.exp(-70 * s), 0.001, 0.04)
    return hall(mix(n, (0, 0.42, fade(crowd * shape, 0.1, 0.3)), *((0.25 + 0.33 * i, 0.7, beat(181 + i)) for i in range(5))), 0.25)


def pact():
    return hall(mix(1.9, (0, 0.8, pad((293.7, 440.0, 587.3), 0.7)), (0.5, 1, pad((392.0, 493.9, 587.3, 784.0), 1.3))), 0.35)


def parting():
    return hall(mix(1.8, (0, 0.9, pad((392.0, 493.9, 587.3), 0.7)), (0.5, 1, pad((293.7, 349.2, 440.0), 1.2))), 0.35)


def radar():
    return hall(mix(1.5, (0, 1, bell(1040, 0.9, 6)), (0.3, 0.3, bell(1040, 0.9, 6)), (0.6, 0.12, bell(1040, 0.8, 6))), 0.2)


def out():
    # A great gong, for somebody who is gone.
    t = time(2.6)
    gong = sum(v * np.sin(2 * np.pi * 73 * r * t + r) * np.exp(-d * t) for r, v, d in ((1, 1, 1.1), (1.49, 0.7, 1.5), (2.13, 0.5, 2), (2.9, 0.35, 2.8), (4.2, 0.2, 4)))
    gong = gong + 0.5 * bell(392, 2.6, 2.2) + 0.3 * bell(587, 2.6, 3)
    return hall(fade(gong + 0.3 * noise(2.6, 100, 900, 191) * np.exp(-9 * t), 0.004, 0.5), 0.25)


# --- The end, as in Fogfront.


def horns(freq, seconds, bright=1.0, attack=0.03, release=0.12):
    """Several horns that are never quite in tune with each other."""
    t = time(seconds)
    swell = 1 - np.exp(-t / 0.05)
    x = 0
    for cents, phase in ((-5, 0.3), (0, 1.9), (6, 4.1)):
        f = freq * 2 ** (cents / 1200)
        # The vibrato comes late, as with a player who holds a note.
        slow = 0.12 * np.minimum(1, t / 0.5) * np.sin(2 * np.pi * 5.2 * t + phase)
        for k in range(1, 11):
            if f * k < RATE * 0.42:
                x = x + np.sin(2 * np.pi * f * k * t + phase * k + slow * k) / k ** (1.9 - 0.7 * bright * swell)
    return fade(x / np.abs(x).max(), attack, release)


def timpani(freq, seconds=1.2):
    t = time(seconds)
    own = np.random.default_rng(53)
    x = sum(v * np.sin(2 * np.pi * freq * r * t) * np.exp(-d * t) for r, v, d in ((1, 1, 3), (1.5, 0.5, 4.5), (1.98, 0.35, 6), (2.44, 0.2, 8)))
    return fade(x + 0.15 * own.standard_normal(len(t)) * np.exp(-60 * t), 0.002, 0.2)


def cymbal(seconds):
    t = time(seconds)
    own = np.random.default_rng(59)
    f = np.fft.rfftfreq(len(t), 1 / RATE)
    x = np.fft.irfft(np.fft.rfft(own.standard_normal(len(t))) * (1 - 1 / (1 + (f / 4200) ** 6)), len(t))
    return fade(x / np.abs(x).max() * np.exp(-2.2 * t), 0.002, 0.3)


def hall(x, amount):
    """A room around it: many quiet repeats that get lost."""
    own = np.random.default_rng(61)
    t = time(1.3)
    room = own.standard_normal(len(t)) * np.exp(-4.5 * t)
    n = len(x) + len(room)
    wet = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(room, n), n)[: len(x)]
    return x / np.abs(x).max() + amount * wet / np.abs(wet).max()


C4, E4, G4, A4, C5, D5, E5, G5 = 261.6, 329.6, 392.0, 440.0, 523.3, 587.3, 659.3, 784.0
C3, F3, G3, A3, B3, D4, F4, B4 = 130.8, 174.6, 196.0, 220.0, 246.9, 293.7, 349.2, 493.9


def victory():
    # A call that climbs, an answer, and a long chord with drums and cymbal.
    call = [(0, G4, 0.13), (0.15, G4, 0.13), (0.3, G4, 0.13), (0.45, C5, 0.42), (0.9, G4, 0.2), (1.12, C5, 0.2), (1.34, E5, 0.2),
            (1.56, G5, 0.62), (2.24, E5, 0.2), (2.46, G5, 1.0)]
    chords = [(0.45, (C4, E4), 0.42), (1.56, (C4, E4, C5), 0.62), (2.46, (F3, C4, A4, C5), 0.48), (2.96, (G3, D4, B4, D5), 0.48),
              (3.5, (C3, G3, C4, E4, G4, C5, E5, G5), 1.9), (3.5, (1046.5,), 1.9)]
    parts = [(at, 1.0, horns(f, d)) for at, f, d in call if at < 2.4]
    parts += [(at, 0.5, horns(f, d, 0.8)) for at, notes, d in chords for f in notes]
    parts += [(2.46, 0.8, horns(A4 * 2, 0.46)), (2.96, 0.8, horns(B4 * 2, 0.46))]
    parts += [(at, v, timpani(f)) for at, v, f in ((0.45, 0.9, C3 / 2), (1.56, 0.9, C3 / 2), (2.46, 0.9, F3 / 2), (2.96, 1, G3 / 2), (3.5, 1.3, C3 / 2))]
    parts += [(3.0 + 0.0625 * i, 0.3 + 0.09 * i, timpani(G3 / 2, 0.4)) for i in range(8)]
    parts += [(1.56, 0.25, cymbal(1.2)), (3.5, 0.55, cymbal(2.4))]
    return fade(hall(mix(6.4, *parts), 0.35), 0.002, 0.7)


def defeat():
    # A lonely horn goes down step by step over dark chords and a slow drum.
    line = [(0, E4, 0.85), (0.95, D4, 0.3), (1.3, C4, 0.95), (2.4, D4, 0.55), (3.0, C4, 0.3), (3.35, B3, 1.0), (4.5, A3, 2.0)]
    chords = [(0, (A3 / 2, E4 / 2, C4), 1.25), (1.3, (F3 / 2, C3, A3), 1.05), (2.4, (D4 / 4, A3 / 2, F3), 0.9),
              (3.35, (E4 / 4, B3 / 2, 207.7), 1.05), (4.5, (A3 / 4, A3 / 2, E4 / 2, C4), 2.0)]
    parts = [(at, 1.0, horns(f, d, 0.35, 0.08, 0.3)) for at, f, d in line]
    parts += [(at, 0.4, horns(f, d + 0.1, 0.1, 0.15, 0.35)) for at, notes, d in chords for f in notes]
    parts += [(at + late, v, timpani(A3 / 4 * 1.2)) for at in (0, 1.3, 2.4, 3.35, 4.5) for late, v in ((0, 0.55), (0.2, 0.3))]
    return fade(hall(mix(7.2, *parts), 0.5), 0.02, 1.0)


# With how loud each of them is at most.
SOUNDS = {
    "select": (0.16, select),
    "order": (0.24, order),
    "undo": (0.2, undo),
    "route": (0.3, route),
    "fighters": (0.5, fighters),
    "bombers": (0.75, bombers),
    "round": (0.4, round_),
    "battle": (0.6, battle),
    "bombard": (0.8, bombard),
    "batteries": (0.65, batteries),
    "built": (0.4, built),
    "capture": (0.45, capture),
    "alarm": (0.35, alarm),
    "uprising": (0.55, uprising),
    "pact": (0.42, pact),
    "parting": (0.4, parting),
    "radar": (0.35, radar),
    "out": (0.6, out),
    "victory": (0.7, victory),
    "defeat": (0.65, defeat),
}

OUT.mkdir(parents=True, exist_ok=True)
for name, (volume, make) in SOUNDS.items():
    x = make()
    x = np.tanh(1.3 * x / np.abs(x).max()) / np.tanh(1.3) * volume
    # Always ends in silence, so nothing clicks.
    x[-60:] *= np.linspace(1, 0, 60)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((x * 32000).astype("<i2").tobytes())
    print(f"{name:10} {len(x) / RATE:.2f} s, peak {np.abs(x).max():.2f}, mean {np.sqrt((x**2).mean()):.3f}")
