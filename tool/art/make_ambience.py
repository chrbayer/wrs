#!/usr/bin/env python3
"""Computes the quiet background of a game: space, unknown regions, and what
the star in the middle of the map works on.

Everything is made from sine waves and noise, as in make_sounds.py. All parts
repeat after exactly the length of the file, so it can go round without a
seam. The tools come from Fogfront. Needs numpy and ffmpeg.
Usage: tool/art/make_ambience.py
"""
import subprocess
from pathlib import Path

import numpy as np

RATE = 22050
SECONDS = 24
OUT = Path(__file__).resolve().parents[2] / "app/assets/music"
N = RATE * SECONDS
t = np.arange(N) / RATE
rng = np.random.default_rng(11)


def noise(low, high, steep=4):
    """Endless noise between two frequencies: made of whole waves only."""
    f = np.fft.rfftfreq(N, 1 / RATE)
    spectrum = np.exp(2j * np.pi * rng.random(len(f)))
    spectrum = spectrum / (1 + (f / high) ** steep) * (1 - 1 / (1 + (f / low) ** steep))
    x = np.fft.irfft(spectrum, N)
    return x / x.std()


def swell(times, sharp=1.0, shift=0.0):
    """Rises and falls [times] times per round, between 0 and 1."""
    return (0.5 - 0.5 * np.cos(2 * np.pi * (times * t / SECONDS + shift))) ** sharp


def wander(fastest):
    """Goes up and down irregularly between 0 and 1, never faster than
    [fastest] times per round."""
    x = sum(
        rng.random() ** 0.5 / k**0.6 * np.cos(2 * np.pi * (k * t / SECONDS + rng.random()))
        for k in range(1, fastest + 1)
    )
    return (x - x.min()) / (x.max() - x.min())


def howl(pitch, range_, width, where):
    """Noise in a narrow band around a pitch that follows [where]."""
    f = np.fft.fftfreq(N, 1 / RATE)
    spectrum = np.exp(2j * np.pi * rng.random(N)) * np.exp(-0.5 * (f / width) ** 2)
    slow = np.fft.ifft(spectrum)
    phase = np.cumsum(pitch + range_ * (2 * where - 1)) / RATE
    # Whole turns only, so that the end meets the beginning.
    phase *= round(phase[-1]) / phase[-1]
    x = (slow * np.exp(2j * np.pi * phase)).real
    return x / x.std()


def from_quietest(x):
    """Begins where it is quietest: encoders are a little off at both ends."""
    n = RATE // 10
    power = np.convolve(np.r_[x[-n:], x, x[:n]] ** 2, np.ones(2 * n), "same")[n:-n]
    middle = int(power.argmin())
    # At a moment when the wave passes zero anyway.
    near = np.arange(middle - n // 2, middle + n // 2) % N
    at = near[np.argmin(np.abs(x[near]) + np.abs(x[near - 1]))]
    return np.roll(x, -at)


def save(name, x, loudness):
    x = x / np.sqrt(np.mean(x**2)) * 10 ** (loudness / 20)
    assert np.abs(x).max() < 1
    raw = (x * 32767).astype("<i2").tobytes()
    for kind, codec in (("ogg", ["libvorbis", "-q:a", "3"]), ("mp3", ["libmp3lame", "-q:a", "5"])):
        subprocess.run(
            ["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-",
             "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
             "-c:a", codec[0], *codec[1:], str(OUT / kind / f"{name}.{kind}")],
            input=raw, check=True,
        )


def hum(freq, *harmonics, drift=0.0, times=1):
    """A tone that goes round without a seam; [drift] moves it a little."""
    whole = round(freq * SECONDS)
    phase = 2 * np.pi * whole * t / SECONDS + drift * np.sin(2 * np.pi * times * t / SECONDS)
    return sum(v * np.sin(phase * (k + 1)) for k, v in enumerate(harmonics))


def put(out, start, x, volume=1.0):
    """Adds a single sound, which may go on over the end."""
    at = (int(RATE * start) + np.arange(len(x))) % N
    np.add.at(out, at, volume * x)


def burst(seconds, low, high, decay):
    n = int(RATE * seconds)
    f = np.fft.rfftfreq(n, 1 / RATE)
    x = np.fft.irfft(np.fft.rfft(rng.standard_normal(n)) / (1 + (f / high) ** 4) * (1 - 1 / (1 + (f / low) ** 4)), n)
    return x / np.abs(x).max() * np.exp(-decay * np.arange(n) / RATE) * np.minimum(1, np.arange(n) / 40)


def ring(seconds, freq, decay, parts=((1, 1), (2.76, 0.5), (5.4, 0.25))):
    s = np.arange(int(RATE * seconds)) / RATE
    x = sum(v * np.sin(2 * np.pi * freq * r * s) * np.exp(-decay * r**0.5 * s) for r, v in parts)
    return x * np.minimum(1, s / 0.002)


def servo(seconds, low, high):
    """A small motor that moves an arm and stops."""
    s = np.arange(int(RATE * seconds)) / RATE / seconds
    pitch = low + (high - low) * np.sin(np.pi * s) ** 0.5
    phase = 2 * np.pi * np.cumsum(pitch) / RATE
    return (np.sin(phase) + 0.4 * np.sin(2 * phase) + 0.25 * np.sin(3 * phase)) * np.sin(np.pi * s) ** 0.4


def far(x, amount=0.35):
    """A large hall around it."""
    s = np.arange(int(RATE * 1.6)) / RATE
    room = np.zeros(N)
    room[: len(s)] = rng.standard_normal(len(s)) * np.exp(-3.5 * s)
    wet = np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(room), N)
    return x / x.std() + amount * wet / wet.std()


# Deep voices that drift against each other, and a shimmer far above. The
# loudspeakers of phones begin at about 250 Hz, so something has to be there.
space = (
    hum(55, 1, 0.5, 0.25, drift=0.8) * (0.7 + 0.3 * swell(2))
    + 0.8 * hum(82.5, 1, 0.4, 0.2, drift=1.1, times=2) * (0.5 + 0.5 * swell(3, 1, 0.3))
    + 0.45 * hum(165.2, 1, 0.3, drift=0.7, times=3) * swell(2, 2, 0.6)
    + 0.35 * hum(247.4, 1, 0.3, drift=0.9) * swell(3, 2.5, 0.1)
    + 0.5 * hum(330.5, 1, 0.3, 0.1, drift=0.6, times=2) * (0.3 + 0.7 * swell(2, 1, 0.45))
    + 0.3 * hum(495.3, 1, 0.2, drift=1.0) * swell(3, 1.5, 0.75)
    + 0.12 * hum(990.3, 1, drift=2, times=2) * swell(5, 5, 0.4)
    + 0.1 * hum(1320.4, 1, drift=2, times=3) * swell(4, 6, 0.8)
    + 0.3 * noise(40, 180)
)
save("space", space, -31)

# Nobody knows what is out there: hollow, and sometimes a tone that gets lost.
void = far(
    noise(40, 150) * (0.5 + 0.5 * swell(2))
    + 0.6 * howl(310, 90, 22, wander(4)) * (0.3 + 0.7 * swell(3, 2, 0.2))
    + 0.7 * howl(560, 140, 14, wander(5)) * swell(2, 4, 0.65)
)
save("void", void, -32)

# A star without an owner: its wind, and crackling as from a counter.
wind = 0.8 * howl(300, 110, 90, wander(6)) * (0.4 + 0.6 * wander(7)) + 0.4 * noise(70, 260) + 0.1 * noise(2200, 6000)
for start in np.cumsum(rng.exponential(0.16, 150)):
    if start < SECONDS:
        put(wind, start, burst(0.02, 1800, 7000, 260), rng.uniform(0.6, 2.2))
save("wind", wind, -33)

# Fighters: a quick line of robots. Arms move, rivets go in, seams are welded.
yard = 0.35 * hum(98, 1, 0.5, 0.3) + 0.25 * noise(90, 400)
for beat in range(SECONDS * 2):
    at = beat / 2
    if beat % 4 != 3:
        for k in range(3 if beat % 8 == 2 else 1):
            put(yard, at + 0.09 * k, ring(0.25, 640 + 70 * (beat % 3), 24) + 0.5 * burst(0.25, 1500, 7000, 60), 1.6)
    if beat % 4 == 3:
        put(yard, at, servo(0.42, 260, 410 + 60 * (beat % 5)), 0.55)
for start in (2.6, 8.7, 14.6, 20.7):
    spark = burst(1.1, 1500, 8000, 0.8) * (rng.random(int(RATE * 1.1)).cumsum() % 1 < 0.9)
    put(yard, start, spark * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 47 * np.arange(len(spark)) / RATE))), 0.9)
save("yard", far(yard, 0.3), -33)

# Bombers: a press that comes down slowly and heavily, and chains.
heavy = 0.8 * hum(41.7, 1, 0.8, 0.6, 0.5, 0.4, 0.4, 0.35, 0.3, 0.25, 0.2) + 0.35 * noise(50, 600)
for i in range(8):
    at = 3 * i
    put(heavy, at, ring(1.2, 58, 5, ((1, 1), (1.6, 0.6), (2.9, 0.3))) + 0.6 * burst(1.2, 60, 900, 9), 5)
    put(heavy, at, ring(1.2, 290, 7), 2)
    put(heavy, at + 0.45, burst(0.9, 1800, 7000, 3.5), 1.4)
    for k in range(7):
        put(heavy, at + 1.5 + 0.13 * k, ring(0.16, 890 + 50 * (k % 3), 30) + 0.4 * burst(0.16, 1000, 5000, 60), 1.0)
save("heavy", far(heavy, 0.35), -32)

# A star is being extended: drills, hammers, and a crane that gives warning.
growth = 0.4 * noise(60, 300) + 0.25 * hum(73.5, 1, 0.5, 0.4)
for start, length in ((1.0, 2.4), (9.3, 1.8), (16.9, 2.6)):
    n = int(RATE * length)
    s = np.arange(n) / RATE
    drill = np.sign(np.sin(2 * np.pi * 31 * s)) * 0.5 + burst(length, 300, 2600, 0.2)
    put(growth, start, drill * np.sin(np.pi * s / length) ** 0.5, 0.9)
for start in (4.2, 12.4, 20.4):
    for k in range(6):
        put(growth, start + 0.42 * k, ring(0.3, 410, 15) + 0.7 * burst(0.3, 400, 3500, 40), 1.7)
for start in (7.4, 15.2, 23.0):
    for k in range(3):
        put(growth, start + 0.36 * k, ring(0.16, 1180, 7, ((1, 1),)), 0.5)
save("growth", far(growth, 0.3), -33)

# A battery: coils that load up, and a heavy bolt at the end.
weapons = 0.7 * hum(100, 1, 0.5, 0.6, 0.2, 0.3) * (0.7 + 0.3 * swell(4))
for i in range(4):
    n = int(RATE * 4.2)
    s = np.arange(n) / n
    phase = 2 * np.pi * np.cumsum(140 + 560 * s**1.6) / RATE
    put(weapons, 6 * i + 0.4, (np.sin(phase) + 0.4 * np.sin(2 * phase)) * s**1.3 * np.minimum(1, (1 - s) * 30), 0.8)
    put(weapons, 6 * i + 4.65, ring(1.0, 84, 6, ((1, 1), (1.7, 0.7), (3.3, 0.4))) + 0.6 * burst(1.0, 200, 3000, 16), 3.2)
save("weapons", far(weapons, 0.3), -33)

# Somebody else lives here: a dark beat, and voices nobody understands.
foreign = 0.9 * hum(46.2, 1, 0.6, 0.4) * (0.35 + 0.65 * swell(24, 2)) + 0.6 * hum(69.4, 1, 0.5, 0.3) * (0.4 + 0.6 * swell(3))
foreign += 0.55 * hum(277.2, 1, 0.4, 0.2, drift=0.9) * (0.25 + 0.75 * swell(24, 2)) + 0.4 * hum(329.6, 1, 0.3, drift=1.2) * swell(4, 2, 0.3)
for start in (3.1, 9.6, 13.4, 19.9):
    for k in range(int(rng.integers(5, 10))):
        n = int(RATE * rng.uniform(0.05, 0.13))
        s = np.arange(n) / RATE
        word = np.sin(2 * np.pi * rng.uniform(380, 1300) * s + 2 * np.sin(2 * np.pi * rng.uniform(40, 130) * s))
        put(foreign, start + 0.14 * k, word * np.sin(np.pi * np.arange(n) / n), 0.8)
save("foreign", far(foreign, 0.45), -32)
