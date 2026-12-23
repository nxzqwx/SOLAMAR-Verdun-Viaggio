"""Render the original Solamar opening score to a seamless stereo WAV.

Usage: python scripts/compose_alpine_opening.py opening.wav
"""
import argparse
from pathlib import Path
import wave

import numpy as np


RATE = 24000
BEAT = 60 / 63
BAR = 8 * BEAT
LENGTH = round(RATE * BAR * 8)
mix = np.zeros((LENGTH, 2), dtype=np.float64)


def note(start, pitch, seconds, gain, pan, instrument):
    time = np.arange(round(seconds * RATE)) / RATE
    hz = 440 * 2 ** ((pitch - 69) / 12)
    phase = 2 * np.pi * hz * time
    wobble = 0.19 * np.sin(2 * np.pi * 0.37 * time)
    if instrument == "pad":
        signal = (np.sin(phase + wobble) + 0.34 * np.sin(phase * 1.003)
                  + 0.20 * np.sin(2 * phase + 0.5) + 0.09 * np.sin(3 * phase))
        envelope = np.sin(np.pi * time / seconds) ** 1.6
    else:
        signal = (np.sin(phase + 0.25 * np.exp(-2 * time) * np.sin(2.007 * phase))
                  + 0.26 * np.sin(2.007 * phase) * np.exp(-1.3 * time)
                  + 0.11 * np.sin(3.987 * phase) * np.exp(-3.2 * time))
        envelope = (1 - np.exp(-26 * time)) * np.exp(-0.88 * time)
        envelope *= np.minimum(1, (seconds - time) / 0.5)
    left_right = np.sqrt([0.5 - pan / 2, 0.5 + pan / 2])
    sample = (gain * signal * envelope)[:, None] * left_right
    indices = (round(start * RATE) + np.arange(time.size)) % LENGTH
    mix[indices] += sample


chords = [
    (38, 53, 57, 64), (34, 53, 57, 60), (41, 52, 55, 60), (36, 52, 55, 62),
    (38, 53, 57, 67), (43, 53, 57, 65), (34, 53, 60, 64), (36, 52, 55, 62),
]
melody = [
    [(1, 69), (3.4, 76), (6.1, 74)], [(2.1, 72), (5.8, 69)],
    [(1.2, 67), (4.4, 72)], [(1.9, 64), (5.5, 67)],
    [(0.8, 69), (3.6, 74), (6.0, 79)], [(1.5, 77), (4.8, 72)],
    [(1.8, 69), (5.0, 65)], [(1.0, 67), (4.6, 64)],
]
for bar, chord in enumerate(chords):
    start = bar * BAR
    for voice, pitch in enumerate(chord):
        note(start - 1.2 + voice * 0.17, pitch, BAR + 2.2, [0.09, 0.045, 0.045, 0.034][voice],
             [0.0, -0.62, 0.58, -0.21][voice], "pad")
    for beat, pitch in melody[bar]:
        note(start + beat * BEAT, pitch, 4.2, 0.074, -0.15 if pitch < 72 else 0.27, "keys")
    note(start + BEAT * 4.7, chord[0] + 24, 3.8, 0.035, -0.36, "keys")

dry = mix.copy()
for delay, gain in [(0.17, 0.13), (0.32, 0.15), (0.51, 0.12), (0.76, 0.11), (1.11, 0.076), (1.61, 0.045)]:
    mix += np.roll(dry[:, ::-1], round(RATE * delay), axis=0) * gain
mix = np.tanh(mix * 2.3) * 0.83
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("output", type=Path)
destination = parser.parse_args().output
with wave.open(str(destination), "wb") as track:
    track.setparams((2, 2, RATE, 0, "NONE", "not compressed"))
    track.writeframes((mix * 32767).astype("<i2").tobytes())
