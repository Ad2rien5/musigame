"""Measure timing on an independent synthetic grid without private audio."""
import tempfile
from pathlib import Path
import numpy as np
import soundfile as sf


def reference(sr=22050):
    rng = np.random.default_rng(17)
    grid = np.arange(.5, 24, .5)
    y = np.zeros(24 * sr)
    t = np.arange(int(.16 * sr))/sr
    for i, beat in enumerate(grid):
        start = round(beat*sr)
        tone = np.sin(2*np.pi*70*t) if i % 2 == 0 else rng.standard_normal(len(t))*.35
        y[start:start+len(t)] = (.8 if i % 4 == 0 else .5)*tone*np.exp(-30*t)
    return y, grid


def metrics(reference, detected, tolerance=.05):
    # Match at most one detection to each annotated beat.
    errors = []
    i = 0
    for beat in reference:
        while i < len(detected) and detected[i] < beat - tolerance:
            i += 1
        if i < len(detected) and detected[i] <= beat + tolerance:
            errors.append(abs(detected[i] - beat))
            i += 1
    return (2*len(errors)/max(1, len(reference)+len(detected)),
            float(np.median(errors)*1000) if errors else None)


if __name__ == "__main__":
    import torch
    from beat_this.inference import File2Beats
    torch.set_num_threads(2)
    audio, grid = reference()
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp)/"clicks.wav"
        sf.write(path, audio, 22050)
        beats, bars = File2Beats(device="cpu")(str(path))
        print("F1 at 50 ms, median matched error in ms")
        print("Beats", metrics(grid, beats))
        print("Downbeats", metrics(grid[::4], bars))
