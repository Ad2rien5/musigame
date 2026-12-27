"""Write full maps for the bundled songs that lack one, one song at a time.

Players without Python get the same scenes as everybody else, because the map
travels with the game. Run it with any Python after scripts/setup_analyzer.py.
"""
import hashlib
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ANALYSIS, ASSETS = ROOT / "analysis", ROOT / "src/game/assets"
sys.path.insert(0, str(ANALYSIS))
from places import python  # noqa: E402

BEATS = """
import json, sys
from pathlib import Path
import timeline, torch
from beat_this.inference import File2Beats
song, folder, digest = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]
torch.set_num_threads(4)
timeline.SAVE = folder
data = timeline.track(song, File2Beats(device="cpu"))
timeline.compare(song, digest, data)
data.update(audioId=digest, timelineVersion=3)
(folder / "beats.json").write_text(json.dumps(data, allow_nan=False))
"""


def vorbis(raw):
    """Keep only the sound of an Ogg file. Some carry their cover as a video."""
    pages, sound, at = [], None, 0
    while raw[at : at + 4] == b"OggS":
        table = raw[at + 27 : at + 27 + raw[at + 26]]
        body = at + 27 + len(table)
        end = body + sum(table)
        stream = raw[at + 14 : at + 18]
        if raw[body : body + 7] == b"\x01vorbis":
            sound = stream
        pages.append((stream, raw[at:end]))
        at = end
    return b"".join(page for stream, page in pages if stream == sound)


def main():
    for song in json.loads((ASSETS / "catalog.json").read_text()):
        path = ASSETS / f"{song['id']}.ogg"
        digest = hashlib.sha256(path.read_bytes()).hexdigest()
        target = ASSETS / f"mr-{digest}-htdemucs-1.json"
        if target.exists():
            continue
        if shutil.disk_usage(ASSETS).free < 2 * 1024**3:
            raise SystemExit("Keep 2 GiB free")
        with tempfile.TemporaryDirectory() as tmp:
            chart, sound = Path(tmp) / target.name, Path(tmp) / path.name
            sound.write_bytes(vorbis(path.read_bytes()))
            subprocess.run([python(), ANALYSIS / "analyze.py", sound, chart], check=True, stdout=subprocess.DEVNULL)
            data = json.loads(chart.read_text())
            data["audioId"] = digest
            chart.write_text(json.dumps(data))
            if python("beat17").exists():
                subprocess.run([python("beat17"), "-c", BEATS, sound, tmp, digest], check=True, cwd=ANALYSIS)
                data["beatMap"] = json.loads((Path(tmp) / "beats.json").read_text())
            for item in (data, data.get("beatMap", {})):
                item.pop("device", None)
            target.write_text(json.dumps(data, allow_nan=False, separators=(",", ":")))
        print(song["id"], round(data["duration"]), "s", round(target.stat().st_size / 1024), "KB", flush=True)


if __name__ == "__main__":
    main()
