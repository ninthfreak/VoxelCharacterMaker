#!/usr/bin/env python3
"""The sweep board's placeholder sounds (SPEC.md 7.11), made from sine waves and noise, written to assets/sweep/.

    python3 tools/sweep_sounds.py            write the seven .wav files
    python3 tools/sweep_sounds.py --mix log.json out.wav
                                             mix a sign's sound log (SweepSound.log, written by a scratch script)
                                             into one file, to hear a whole update with its timing

Placeholders: the timing is what matters now; better sounds can replace these files under the same names. Mono,
16 bits, 22050 a second. Regenerate rather than hand-edit.
"""

import json
import os
import sys
import wave

import numpy as np

RATE = 22050
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "sweep")
RNG = np.random.default_rng(7)


def t_of(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def decay(t, tau):
    return np.exp(-t / tau)


def ring(t, partials):
    """Damped sine partials: [(hertz, level, decay seconds), ...]."""
    out = np.zeros_like(t)
    for hz, level, tau in partials:
        out += level * np.sin(2 * np.pi * hz * t + RNG.uniform(0, 6.28)) * decay(t, tau)
    return out


def noise_burst(t, tau, low=0.0):
    n = RNG.standard_normal(len(t))
    if low:                                   # a one-pole low-pass, for a duller burst
        k = np.exp(-2 * np.pi * low / RATE)
        for i in range(1, len(n)):
            n[i] = (1 - k) * n[i] + k * n[i - 1]
        n /= max(1e-9, np.abs(n).max())
    return n * decay(t, tau)


def fade_in(sig, seconds=0.0015):
    n = int(seconds * RATE)
    sig[:n] *= np.linspace(0, 1, n)
    return sig


def fade_out(sig, seconds=0.01):
    n = int(seconds * RATE)
    sig[-n:] *= np.linspace(1, 0, n)
    return sig


def normal(sig, peak):
    return sig * (peak / max(1e-9, np.abs(sig).max()))


def clack_one(t):
    """One dot landing: a hard plastic tick, a little ring and a soft knock."""
    return (ring(t, [(2350, 1.0, 0.006), (4100, 0.6, 0.004), (1150, 0.5, 0.012), (320, 0.6, 0.02)])
            + 0.5 * noise_burst(t, 0.0015))


def clack(count, length=0.09):
    """A column's dots landing together: `count` ticks spread over a few milliseconds."""
    t = t_of(length)
    out = np.zeros_like(t)
    for _ in range(count):
        at = int(RNG.uniform(0, 0.007) * RATE)
        out[at:] += RNG.uniform(0.6, 1.0) * clack_one(t[: len(t) - at])
    return fade_out(fade_in(out))


def tick():
    """The solenoids firing: a short electric snap and a 120-cycle buzz."""
    t = t_of(0.05)
    buzz = 0.35 * np.sign(np.sin(2 * np.pi * 120 * t)) * decay(t, 0.008)
    snap = ring(t, [(3200, 0.7, 0.002), (1700, 0.6, 0.004)]) + 0.6 * noise_burst(t, 0.001)
    return fade_out(fade_in(snap + buzz))


def clunk(low_hz, clank, length, weight):
    """A heavy part stopping or starting: a low thud, a metal clank and a dull burst."""
    t = t_of(length)
    thud = weight * np.sin(2 * np.pi * low_hz * t * (1 - 0.25 * t / length)) * decay(t, length / 4)
    metal = ring(t, [(hz, lvl, length / 5) for hz, lvl in clank])
    burst = 0.5 * noise_burst(t, 0.012, low=1500)
    return fade_out(fade_in(thud + metal + burst))


def drive_loop():
    """The motor and the screw running: a hum with its harmonics, a gear whine that wavers, and a low rumble. One
    second, every frequency a whole number of cycles in it, and the rumble cross-faded, so it loops cleanly."""
    t = t_of(1.0)
    hum = sum(level * np.sin(2 * np.pi * hz * t) for hz, level in [(90, 1.0), (180, 0.6), (270, 0.35), (450, 0.2)])
    whine = 0.25 * np.sin(2 * np.pi * 760 * t) * (0.7 + 0.3 * np.sin(2 * np.pi * 6 * t))
    chatter = 0.12 * np.sin(2 * np.pi * 1520 * t) * (0.5 + 0.5 * np.sin(2 * np.pi * 24 * t))
    over = int(0.2 * RATE)
    tt = t_of(1.2)
    rumble = noise_burst(tt, 1e9, low=300)
    fade = np.linspace(0, 1, over)
    body = rumble[: len(t)].copy()
    body[:over] = rumble[len(t): len(t) + over] * (1 - fade) + rumble[:over] * fade
    return hum + whine + chatter + 0.5 * body


def write(name, sig, peak=0.8):
    sig = normal(sig, peak)
    data = (np.clip(sig, -1, 1) * 32767).astype("<i2").tobytes()
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data)


def read(name):
    with wave.open(os.path.join(OUT, name + ".wav"), "rb") as w:
        return np.frombuffer(w.readframes(w.getnframes()), dtype="<i2").astype(float) / 32767


def make():
    write("clack_few", clack(2))
    write("clack_many", clack(8))
    write("tick", tick(), 0.6)
    write("start", clunk(95, [(610, 0.5), (1430, 0.35), (2270, 0.2)], 0.35, 1.0))
    write("stop", clunk(80, [(540, 0.5), (1290, 0.3), (2010, 0.2)], 0.3, 1.0))
    write("turn", clunk(60, [(420, 0.6), (980, 0.4), (1830, 0.25), (3100, 0.1)], 0.45, 1.3), 0.9)
    write("drive_loop", drive_loop(), 0.5)


def mix(log_path, out_path):
    """Lay each logged sound at its time, at its loudness and pitch (a pitch is played as a speed, as Godot does);
    the drive is laid a frame at a time."""
    with open(log_path) as f:
        log = json.load(f)
    end = max(e[0] for e in log) + 1.0
    out = np.zeros(int(end * RATE) + RATE)
    sounds = {}
    drive = read("drive_loop")
    place = 0.0
    for i, (at, name, volume_db, pitch) in enumerate(log):
        gain = 10 ** (volume_db / 20)
        start = int(at * RATE)
        if name == "drive":
            nxt = log[i + 1][0] if i + 1 < len(log) else at + 1.0 / 30
            span = max(1, int((min(nxt, at + 0.1) - at) * RATE))
            idx = (place + np.arange(span) * pitch) % len(drive)
            place = (place + span * pitch) % len(drive)
            out[start:start + span] += gain * np.interp(idx, np.arange(len(drive)), drive)
            continue
        if name not in sounds:
            sounds[name] = read(name)
        s = sounds[name]
        idx = np.arange(0, len(s) - 1, pitch)
        piece = np.interp(idx, np.arange(len(s)), s) * gain
        out[start:start + len(piece)] += piece[: len(out) - start]
    out = normal(out, 0.9) if np.abs(out).max() > 0.9 else out
    with wave.open(out_path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((np.clip(out, -1, 1) * 32767).astype("<i2").tobytes())


if __name__ == "__main__":
    if len(sys.argv) >= 4 and sys.argv[1] == "--mix":
        mix(sys.argv[2], sys.argv[3])
    else:
        make()
        print("wrote", sorted(os.listdir(OUT)))
