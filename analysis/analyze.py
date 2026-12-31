"""Local Music Run analysis. All timestamps are source seconds."""

import hashlib
import json
import os
import sys
from pathlib import Path

import numpy as np
from scipy import ndimage, signal

RATE, FPS = 12000, 25
VERSION = "htdemucs-1"


def progress(value):
    print(int(value), flush=True)


def separate(path):
    """Bound accelerator memory by processing overlapped chunks sequentially."""
    import soundfile as sf
    import torch
    from demucs.apply import apply_model
    from demucs.pretrained import get_model

    torch.set_num_threads(3)
    model = get_model("htdemucs").eval()
    device = "mps" if torch.backends.mps.is_available() else "cpu"
    stems = {k: [] for k in model.sources}
    with sf.SoundFile(path) as src:
        rate = src.samplerate
        if not 0 < len(src) <= 600 * rate or src.channels > 2:
            raise ValueError("Unsupported recording")
        for start in range(0, len(src), 6 * rate):
            left = max(0, start - rate // 2)
            src.seek(left)
            data = src.read(7 * rate, dtype="float32", always_2d=True)
            data = signal.resample_poly(data, model.samplerate, rate, axis=0)
            mix = torch.from_numpy(data.T.copy()).expand(2, -1)
            mean, std = mix.mean(), mix.std(unbiased=False).clamp_min(1e-6)

            def infer(target, mix=mix, mean=mean, std=std):
                with torch.inference_mode():
                    return (
                        apply_model(
                            model,
                            ((mix - mean) / std)[None],
                            device=target,
                            shifts=0,
                            split=False,
                            num_workers=0,
                        )[0].cpu()
                        * std
                        + mean
                    )

            try:
                out = infer(device)
            except (RuntimeError, NotImplementedError):
                if device == "cpu":
                    raise
                device = "cpu"
                model.cpu()
                out = infer(device)
            mono = signal.resample_poly(
                out.mean(1).numpy(), RATE, model.samplerate, axis=1
            )
            offset = round((start - left) * RATE / rate)
            for k, row in zip(model.sources, mono):
                stems[k].append(row[offset : offset + 6 * RATE].copy())
            progress(5 + 65 * (start + len(data) * rate / model.samplerate) / len(src))
    return {k: np.concatenate(v) for k, v in stems.items()}, device


def norm(v):
    return np.clip(v / max(1e-7, np.percentile(v, 97)), 0, 1)


def features(stems):
    import librosa

    hop = RATE // FPS
    ref = max(1e-7, max(np.std(v) for v in stems.values()))
    layers = {}
    raw = {}
    for key, x in stems.items():
        raw[key] = librosa.feature.rms(y=x, frame_length=960, hop_length=hop)[0]
        layers[key] = norm(raw[key]) * min(1, np.std(x) / (0.07 * ref))
    drums = np.abs(librosa.stft(stems["drums"], n_fft=1024, hop_length=hop))
    flux = np.maximum(0, np.diff(drums, prepend=drums[:, :1], axis=1))
    for k, band in (("kick", flux[:14]), ("snare", flux[14:170]), ("hat", flux[170:])):
        layers[k] = norm(band.sum(0)) * layers["drums"]
    progress(78)
    backing = np.abs(librosa.stft(stems["other"], n_fft=1024, hop_length=hop))
    chroma = librosa.feature.chroma_stft(S=backing**2, sr=RATE, tuning=0)
    bright = librosa.feature.spectral_centroid(S=backing, sr=RATE)[0]
    contrast = librosa.feature.spectral_contrast(S=backing, sr=RATE, n_bands=5).mean(0)
    layers["timbre"] = norm(bright * contrast) * layers["other"]
    layers["harmony"] = (
        norm(np.linalg.norm(ndimage.median_filter(backing, (1, 9)), axis=0))
        * layers["other"]
    )
    pitch, voiced = librosa.piptrack(
        y=stems["vocals"], sr=RATE, n_fft=2048, hop_length=hop, fmin=75, fmax=850
    )
    f = pitch[voiced.argmax(0), np.arange(pitch.shape[1])]
    valid = (f > 0) & (layers["vocals"] > 0.2)
    melody = norm(bright) * 0.8 + 0.1
    if valid.sum() > 5:
        lo, hi = np.percentile(np.log2(f[valid]), [10, 90])
        melody[valid] = np.clip((np.log2(f[valid]) - lo) / max(0.3, hi - lo), 0, 1)
    layers["pitch"] = ndimage.gaussian_filter1d(melody, 5)
    layers["energy"] = norm(sum(raw.values()))
    layers["onset"] = norm(np.maximum(0, np.diff(layers["energy"], prepend=0)))
    return layers, chroma


def compose(layers, chroma, duration):
    """Cluster short phrases by harmonic and rhythmic similarity."""
    n = len(layers["energy"])
    rhythm = 0.55 * layers["kick"] + 0.3 * layers["snare"] + 0.15 * layers["hat"]
    drive = np.maximum(rhythm, layers["onset"] * 0.35)
    peaks = signal.find_peaks(drive, height=0.1, distance=5)[0]
    ac = signal.correlate(drive - drive.mean(), drive - drive.mean())[n - 1 :]
    lag = 8 + int(np.argmax(ac[8:26])) if n > 25 else 12
    confidence = float(np.clip(ac[lag] / max(1e-7, ac[0]), 0, 1)) if n > lag else 0
    beats = []
    for i in peaks:
        if not beats or i - beats[-1] >= (lag * 0.7 if confidence > 0.18 else 7):
            beats.append(int(i))
    phase = max(range(4), key=lambda k: sum(drive[beats[k::4]]))
    down = beats[phase::4] if confidence > 0.18 else []
    sections, signatures = [], []
    start = 0
    while start < n:
        end = min(
            n,
            next(
                (i for i in down if i >= start + 5 * FPS and i < start + 9 * FPS),
                start + 6 * FPS,
            ),
        )
        s = slice(start, end)
        a = {k: float(v[s].mean()) for k, v in layers.items()}
        sig = np.r_[
            chroma[:, s].mean(1),
            [a[k] for k in ("vocals", "bass", "drums", "harmony")],
            [drive[s][i::4].mean() if len(drive[s][i::4]) else 0 for i in range(4)],
        ]
        distances = [np.linalg.norm(sig - v) for v in signatures]
        phrase = (
            int(np.argmin(distances))
            if distances and min(distances) < 0.42
            else len(signatures)
        )
        if phrase == len(signatures):
            signatures.append(sig)
        sections.append({"time": start / FPS, "phrase": phrase, "energy": a["energy"]})
        start = end
    return arrange(
        {
            "schemaVersion": 1,
            "version": VERSION,
            "duration": duration,
            "selectedStart": 0,
            "selectedDuration": min(60, duration),
            "fps": FPS,
            "bpm": round(60 * FPS / lag) if confidence > 0.18 else 0,
            "confidence": confidence,
            "beats": [i / FPS for i in beats],
            "downbeats": [i / FPS for i in down],
            "features": {
                k: v.astype(float).round(3).tolist() for k, v in layers.items()
            },
            "sections": sections,
        }
    )


def arrange(chart):
    """Balance repeated phrases while keeping attacks tied to stem transients."""
    f = {k: np.asarray(v) for k, v in chart["features"].items()}
    sections = chart["sections"]
    duration = chart["duration"]
    n = len(f["energy"])
    rhythm = 0.55 * f["kick"] + 0.3 * f["snare"] + 0.15 * f["hat"]
    events, history, motifs = [], [], {}
    starts = [round(s["time"] * FPS) for s in sections] + [n]
    # Prefer the dance pulse of a strong half-time rhythm for the HUD.
    if 0 < chart["bpm"] < 80:
        lag = round(60 * FPS / chart["bpm"])
        if lag < n:
            chart["bpm"] = round(120 * FPS / lag)
    for section, start, end in zip(sections, starts, starts[1:]):
        s = slice(start, end)
        a = {k: float(v[s].mean()) for k, v in f.items()}
        scores = {
            "gate": 2 * a["snare"] + 0.6 * a["drums"],
            "tiles": 2 * a["hat"] + 0.6 * a["drums"],
            "flow": a["vocals"] + 0.22 * a["harmony"],
            "ring": 0.78 * a["bass"] + a["kick"],
            "beam": 0.7 * a["timbre"] + 0.28 * a["other"],
        }
        phrase = section["phrase"]
        if phrase in motifs:
            scores[motifs[phrase]] *= 1.15
        for previous in history[-2:]:
            scores[previous] *= 0.23
        kind = max(scores, key=scores.get)
        motifs.setdefault(phrase, kind)
        history.append(kind)
        section["kind"] = kind
        key = {
            "ring": "kick",
            "tiles": "hat",
            "gate": "snare",
            "flow": "vocals",
            "beam": "timbre",
        }[kind]
        accents = rhythm + f[key] * 0.7 + f["onset"] * 0.2
        ready = max(start, FPS)
        while ready < end:
            idx = ready + int(np.argmax(accents[ready : min(end, ready + FPS)]))
            if f["energy"][idx] > 0.025 and idx / FPS < duration - 0.12:
                events.append(
                    {
                        "time": idx / FPS,
                        "kind": kind,
                        "phrase": phrase,
                        "power": float(rhythm[idx]),
                    }
                )
            ready = idx + (
                int(3.7 * FPS)
                if kind == "flow"
                else int((2.4 - 0.7 * a["energy"]) * FPS)
            )
    chart["gameplayEvents"] = events
    # Center the strongest sustained layer transition, not a single loud sample.
    boundaries = np.arange(3 * FPS, n - 3 * FPS, FPS)
    contrast = np.zeros(len(boundaries))
    for k in ("bass", "drums", "vocals", "other", "energy"):
        means = ndimage.uniform_filter1d(f[k], 4 * FPS)
        contrast += abs(means[boundaries + 2 * FPS] - means[boundaries - 2 * FPS])
    best, start = -1, 0
    for t in range(max(1, int(duration) - 59)):
        s = slice(t * FPS, (t + 60) * FPS)
        center = np.maximum(0, 1 - abs(boundaries / FPS - t - 30) / 30)
        transition = np.max(center * contrast, initial=0) / max(
            0.01, np.max(contrast, initial=0)
        )
        diversity = (
            sum(f[k][s].mean() > 0.12 for k in ("bass", "drums", "vocals", "other")) / 4
        )
        variety = len({v["kind"] for v in events if t <= v["time"] < t + 60}) / 5
        activity = min(1, rhythm[s].mean() * 7 + chart["confidence"])
        score = (
            0.25 * transition
            + 0.2 * activity
            + 0.2 * diversity
            + 0.15 * min(1, f["energy"][s].std() * 4)
            + 0.1 * variety
            + 0.1 * np.mean(f["energy"][s] > 0.04)
        )
        if score > best:
            best, start = score, t
    chart["selectedStart"] = start
    return chart


def melody(stems):
    """The notes of the melody instruments, if their model is installed. Never needed."""
    try:
        import notes

        return notes.read(stems["other"], RATE)
    except Exception as error:
        print("No notes:", error, file=sys.stderr)
        return None


def main(source, target):
    progress(1)
    digest = hashlib.sha256(source.read_bytes()).hexdigest()
    stems, device = separate(source)
    layers, chroma = features(stems)
    progress(93)
    result = compose(layers, chroma, len(stems["bass"]) / RATE)
    result.update(audioId=digest, device=device)
    notes = melody(stems)
    if notes:
        result["notes"] = notes
    tmp = target.with_suffix(".tmp")
    tmp.write_text(json.dumps(result, allow_nan=False, separators=(",", ":")))
    os.replace(tmp, target)
    progress(100)


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
