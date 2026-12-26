"""Index personal files and build provisional charts while separation runs."""
import hashlib
import json
from pathlib import Path
import re
import unicodedata

import numpy as np
import soundfile as sf
from scipy import signal
from analyze import compose, norm, RATE, FPS

SAVE = Path.home() / "Library/Application Support/LOVE/musigame"
MUSIC = Path.home() / "Music/Musigame"
ROOT = Path(__file__).resolve().parents[1]


def write(path, data):
    tmp = path.with_suffix(".partial")
    tmp.write_text(json.dumps(data, ensure_ascii=False, allow_nan=False))
    tmp.replace(path)


def key(text):
    text = unicodedata.normalize("NFKD", text.lower().replace("ı", "i"))
    return re.sub("[^a-z0-9]", "", text)


def index():
    SAVE.mkdir(parents=True, exist_ok=True)
    titles = re.findall(r'\{"([^"]+)","([^"]+)","([^"]+)"\}', (ROOT / "src/game/library.lua").read_text())
    rows = {}
    for path in sorted(MUSIC.iterdir()):
        if path.suffix.lower() not in {".mp3", ".wav", ".ogg"} or not path.is_file():
            continue
        if not 0 < path.stat().st_size <= 64 * 1024**2:
            continue
        digest = hashlib.sha256(path.read_bytes()).hexdigest()
        matches = [t for t in titles if key(t[0]) in key(path.stem)]
        title, artist, genre = max(matches, key=lambda t: len(t[0]), default=(path.stem, "Local", "Auto"))
        rows[digest] = dict(name=title, artist=artist, genre=genre, path=str(path), audioId=digest)
    write(SAVE / "collection.json", list(rows.values()))
    return rows


def spectral(path):
    samples, sr = sf.read(path, dtype="float32", always_2d=True)
    mono = signal.resample_poly(samples.mean(axis=1), RATE, sr)
    hop = RATE // FPS
    _, _, z = signal.stft(mono, RATE, nperseg=960, noverlap=960-hop, nfft=1024)
    mag = abs(z)
    flux = np.maximum(0, np.diff(mag, prepend=mag[:, :1], axis=1))
    layers = {"energy": norm(np.linalg.norm(mag, axis=0))}
    for name, band in (("kick", flux[:14]), ("snare", flux[14:170]), ("hat", flux[170:]),
                       ("onset", flux), ("drums", flux), ("bass", mag[:14]), ("other", mag[14:]),
                       ("harmony", mag[14:130]), ("timbre", mag[130:])):
        layers[name] = norm(band.sum(axis=0))
    layers["vocals"] = np.zeros_like(layers["energy"])
    layers["pitch"] = norm(np.convolve(mag[8:80].argmax(axis=0), np.ones(7)/7, mode="same"))
    bins = np.round(12*np.log2(np.arange(8, 170)*RATE/1024/440)).astype(int) % 12
    chroma = np.array([norm(mag[8:170][bins == i].sum(axis=0)) for i in range(12)])
    chart = compose(layers, chroma, len(mono)/RATE)
    chart.update(version="spectral-1", basic=True)
    return chart


def chart_path(digest):
    stem = SAVE / f"mr-{digest}-htdemucs-1.json"
    return stem if stem.exists() else SAVE / f"spectral-{digest}.json"


if __name__ == "__main__":
    for digest, row in index().items():
        target = chart_path(digest)
        try:
            if not target.exists():
                chart = spectral(row["path"])
                chart["audioId"] = digest
                write(target, chart)
            print(row["name"], target.name[:10], flush=True)
        except (ValueError, RuntimeError, OSError) as exc:
            print("ERROR", row["name"], exc, flush=True)
