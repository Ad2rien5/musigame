"""Add the notes of the melody instruments to song maps that were made without them.

    <analyzer python> scripts/map_notes.py            songs of this computer
    <analyzer python> scripts/map_notes.py --bundled  songs of the game

Local maps stay as they are, their notes go into a file next to them. The maps of the
bundled songs carry the notes themselves. One song after the other, to spare the memory.
"""
import hashlib
import io
import json
import shutil
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "analysis"))
sys.path.insert(0, str(ROOT / "scripts"))
import analyze  # noqa: E402
import notes  # noqa: E402
from map_songs import vorbis  # noqa: E402
from places import MUSIC, SAVE  # noqa: E402

ASSETS = ROOT / "src/game/assets"


def songs(bundled):
    folder = ASSETS if bundled else MUSIC
    for path in sorted(folder.iterdir()):
        if path.suffix.lower() not in {".mp3", ".wav", ".ogg"} or path.name.startswith("fx-"):
            continue
        digest = hashlib.sha256(path.read_bytes()).hexdigest()
        chart = (ASSETS if bundled else SAVE) / f"mr-{digest}-htdemucs-1.json"
        if chart.exists():
            yield path, digest, chart


def main():
    if not notes.model():
        raise SystemExit("Run scripts/setup_analyzer.py first")
    bundled = "--bundled" in sys.argv
    analyze.progress = lambda value: None
    for path, digest, chart in songs(bundled):
        target = chart if bundled else SAVE / f"v3-notes-{digest}.json"
        if bundled and "notes" in json.loads(chart.read_text()) or not bundled and target.exists():
            continue
        if shutil.disk_usage(SAVE).free < 2 * 1024**3:
            raise SystemExit("Keep 2 GiB free")
        begin = time.time()
        source = io.BytesIO(vorbis(path.read_bytes())) if path.suffix == ".ogg" else path
        stems, _ = analyze.separate(source)
        found = notes.read(stems["other"], analyze.RATE)
        if bundled:
            data = {**json.loads(chart.read_text()), "notes": found}
        else:
            data = {**found, "audioId": digest, "timelineVersion": 3}
        partial = target.with_suffix(".partial")
        partial.write_text(json.dumps(data, allow_nan=False, separators=(",", ":")))
        partial.replace(target)
        print(digest[:8], len(found["times"]), "notes", round(time.time() - begin), "s", flush=True)


if __name__ == "__main__":
    main()
