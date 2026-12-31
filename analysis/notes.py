"""When the melody instruments play their notes. Optional, with Spotify's Basic Pitch.

Loudness alone misses a note that starts while others still sound. The model hears it. Its
pitches are not used, because several instruments share the stem.
"""
import importlib.util
from pathlib import Path

import numpy as np
from scipy import ndimage, signal

RATE, HOP, WINDOW, OVERLAP = 22050, 256, 43844, 30
# Notes closer than this sound like one.
SPACE = 0.045


def model():
    """The weights of the installed package. The package itself is never imported."""
    spec = importlib.util.find_spec("basic_pitch")
    if not spec or not spec.origin:
        return None
    path = Path(spec.origin).parent / "saved_models/icassp_2022/nmp.onnx"
    return path if path.exists() else None


def curves(sound, rate, path):
    """How likely a note of each of the 88 keys starts, about 86 times a second."""
    import onnxruntime

    options = onnxruntime.SessionOptions()
    options.intra_op_num_threads = 2
    options.log_severity_level = 3
    session = onnxruntime.InferenceSession(str(path), options, providers=["CPUExecutionProvider"])
    entry = session.get_inputs()[0].name
    names = [o.name for o in session.get_outputs()]
    x = signal.resample_poly(np.asarray(sound, dtype="float64"), RATE, rate).astype("float32")
    # Windows overlap, and the uncertain rim of each is thrown away.
    step, half = WINDOW - OVERLAP * HOP, OVERLAP // 2
    padded = np.concatenate([np.zeros(OVERLAP * HOP // 2, "float32"), x])
    rows = []
    for start in range(0, len(padded), step):
        part = padded[start:start + WINDOW]
        part = np.pad(part, (0, WINDOW - len(part)))[None, :, None]
        out = dict(zip(names, session.run(None, {entry: part})))
        rows.append(next(v for k, v in out.items() if k.endswith(":2"))[0][half:-half])
    return np.concatenate(rows)[: int(len(x) / HOP)]


def frames(count):
    """The time of every row. Each window holds a little less than its rows claim."""
    per = WINDOW // HOP + 1 - OVERLAP
    index = np.arange(count)
    return (index * HOP - (index // per) * (per * HOP - (WINDOW - OVERLAP * HOP))) / RATE


def starts(sound, rate, path, least=0.5):
    """Times of all notes and how sure the model is of each."""
    x = curves(sound, rate, path)
    peak = (x >= least) & (x == ndimage.maximum_filter1d(x, 5, axis=0))
    times, found = frames(len(x)), []
    for row in np.flatnonzero(peak.any(1)):
        sure = float(x[row][peak[row]].max())
        if found and times[row] - found[-1][0] < SPACE:
            found[-1][1] = max(found[-1][1], sure)
        else:
            found.append([float(times[row]), sure])
    return found


def read(sound, rate):
    """What a song map stores, or nothing without the model."""
    path = model()
    if not path:
        return None
    found = starts(sound, rate, path)
    return {
        "model": "Basic Pitch 0.4.0",
        "times": [round(t, 3) for t, _ in found],
        "sure": [round(s, 2) for _, s in found],
    }
