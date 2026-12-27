"""Optional local timing layers. Never overwrite the original Demucs chart."""
import argparse
import hashlib
import json
import re
import shutil
import statistics
import tempfile
import time
from pathlib import Path

from places import SAVE

PILOT = {"Someone Like You", "Billie Jean", "Sandstorm", "Thunderstruck",
         "Chop Suey!", "Time", "Dönence", "Şımarık"}


def check_space(extra=0):
    if shutil.disk_usage(SAVE).free < 2 * 1024**3 + extra:
        raise OSError("Keep 2 GiB free for macOS")


def save(path, data):
    payload = json.dumps(data, allow_nan=False)
    with tempfile.NamedTemporaryFile(dir=path.parent, mode="w", delete=False) as tmp:
        tmp.write(payload)
    Path(tmp.name).replace(path)


def track(path, engine):
    beats, down = engine(str(path))
    beats = [float(t) for t in beats if t >= 0]
    down = [float(t) for t in down if t >= 0]
    intervals = [b-a for a, b in zip(beats, beats[1:])]
    if len(beats) < 4 or min(intervals) <= 0:
        raise ValueError("No beat grid")
    median = statistics.median(intervals)
    regular = sum(.75*median <= dt <= 1.25*median for dt in intervals)/len(intervals)
    return dict(beats=beats, downbeats=down, bpm=60/median, regularity=regular,
                beatModel="Beat This! 1.1.0", longestGap=max(intervals))


def compare(path, digest, data):
    """Compare grid alignment with sharp independent broadband attacks, not labels."""
    import numpy as np
    import soundfile as sf
    chart = SAVE/f"mr-{digest}-htdemucs-1.json"
    if not chart.exists():
        return
    old = json.loads(chart.read_text()).get("beats")
    if not old:
        return
    samples, sr = sf.read(path, dtype="float32", always_2d=True)
    y = samples.mean(1)
    hop = sr//100
    frames = y[:len(y)//hop*hop].reshape(-1, hop)
    diff = np.diff(frames, axis=1)
    onset = np.diff(np.log(.002 + np.sqrt((diff*diff).mean(1))))
    peaks = np.where((onset[1:-1] > onset[2:]) & (onset[1:-1] > onset[:-2])
                     & (onset[1:-1] > np.percentile(onset, 96)))[0] + 2
    if len(peaks) < 20:
        return
    times = peaks*hop/sr
    def alignment(beats):
        b = np.asarray(beats)
        return float(np.mean(np.searchsorted(times, b+.05) > np.searchsorted(times, b-.05)))
    data["stemAlignment"] = alignment(old)
    data["beatAlignment"] = alignment(data["beats"])
    data["preferStem"] = (len(old) >= len(data["beats"])*.75
                          and data["stemAlignment"] > data["beatAlignment"]+.08)


def structure(path):
    import torch
    import allin1_infer
    import soundfile as sf
    torch.set_num_threads(4)
    # Full attention and separation can exhaust swap on low-storage Macs.
    seconds = sf.info(path).duration
    check_space(int(seconds * 22_000_000) + 300*1024**2)
    with tempfile.TemporaryDirectory() as tmp:
        result = allin1_infer.analyze(
            path, model="harmonix-fold0", device="cpu", multiprocess=False,
            demix_dir=Path(tmp)/"demix", spec_dir=Path(tmp)/"spec")
        segments = [dict(start=float(s.start), end=float(s.end), label=s.label)
                    for s in result.segments]
        if len(segments) < 2:
            raise ValueError("No sections")
        return dict(structureModel="All-In-One harmonix-fold0", segments=segments)


def pilot_clip(path):
    """Probe the separator on bounded excerpts without installing partial maps."""
    import soundfile as sf
    with tempfile.TemporaryDirectory() as tmp:
        clip = Path(tmp)/"sample.wav"
        with sf.SoundFile(path) as src:
            src.seek(len(src)//3)
            sf.write(clip, src.read(30*src.samplerate, dtype="float32"), src.samplerate)
        return structure(clip)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("layer", choices=["beat", "structure"])
    parser.add_argument("--all", action="store_true")
    parser.add_argument("--file", type=Path)
    parser.add_argument("--clips", action="store_true")
    args = parser.parse_args()
    if args.file:
        # The game works in its own save folder, wherever that is.
        global SAVE
        SAVE = args.file.resolve().parent
    if args.clips and (args.layer != "structure" or args.all or args.file):
        parser.error("--clips only applies to the structure pilot")
    SAVE.mkdir(parents=True, exist_ok=True)
    check_space(200*1024**2)
    if args.layer == "beat":
        import torch
        from beat_this.inference import File2Beats
        torch.set_num_threads(4)
        engine = File2Beats(device="cpu")
    else:
        engine = None
    if args.file:
        rows = [dict(path=args.file, name="import",
                     audioId=hashlib.sha256(args.file.read_bytes()).hexdigest())]
    else:
        rows = json.loads((SAVE/"collection.json").read_text())
    failures = 0
    for row in rows:
        if not (args.file or args.all or row["name"] in PILOT):
            continue
        path = Path(row["path"])
        digest = row["audioId"]
        target = SAVE/f"v3-{args.layer}-{digest}.json"
        try:
            if not re.fullmatch(r"[a-f0-9]{64}", digest):
                raise ValueError("Invalid collection key")
            if args.clips:
                check_space(1000*1024**2)
                print(row["name"], pilot_clip(path)["segments"], flush=True)
                continue
            if target.exists():
                try:
                    data = json.loads(target.read_text())
                except (ValueError, UnicodeError):
                    data = None
                field = "beats" if args.layer == "beat" else "segments"
                if (isinstance(data, dict) and data.get("timelineVersion") == 3
                        and data.get("audioId") == digest and data.get(field)):
                    if args.layer == "beat" and "beatAlignment" not in data:
                        if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
                            raise ValueError("Changed file")
                        compare(path, digest, data)
                        if "beatAlignment" in data:
                            save(target, data)
                    continue
            check_space(200*1024**2)
            start = time.monotonic()
            if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
                raise ValueError("Changed file")
            data = track(path, engine) if args.layer == "beat" else structure(path)
            if args.layer == "beat":
                compare(path, digest, data)
            data.update(audioId=digest, timelineVersion=3)
            save(target, data)
            print(row["name"], round(time.monotonic()-start, 1),
                  round(data.get("bpm", 0)), len(data.get("segments", [])), flush=True)
        except Exception as exc:
            failures += 1
            print("FAILED", row["name"], str(exc)[:300], flush=True)

    if failures:
        raise SystemExit(f"{failures} timing analyses failed")


if __name__ == "__main__":
    main()
