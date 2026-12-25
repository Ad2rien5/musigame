"""Analyze local recordings sequentially and benchmark the shipped Lua runtime."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SUPPORT = Path.home() / "Library/Application Support"
SAVE = SUPPORT / "LOVE/musigame"
PYTHON = SUPPORT / "MusigameAnalyzer/venv/bin/python"
EXT = {".mp3", ".ogg", ".wav"}


def analyze(path, lua):
    if path.suffix.lower() not in EXT or not 0 < path.stat().st_size <= 64 * 1024**2:
        raise ValueError("Expected audio up to 64 MiB")
    digest = hashlib.sha256(path.read_bytes()).hexdigest()
    name = f"mr-{digest}-htdemucs-1.json"
    chart = SAVE / name
    bundled = ROOT / "src/game/assets" / name
    if bundled.exists():
        chart = bundled
    if not chart.exists():
        if not PYTHON.exists():
            raise ValueError("Run scripts/setup-music-run.sh first")
        with tempfile.TemporaryDirectory(dir=SAVE) as work:
            temp = Path(work) / name
            subprocess.run([PYTHON, ROOT / "analysis/analyze.py", path, temp], check=True)
            if json.loads(temp.read_text())["audioId"] != digest:
                raise ValueError("Audio changed during analysis")
            temp.replace(chart)
    raw = subprocess.check_output([lua, "scripts/report.lua", chart], cwd=ROOT, text=True)
    data = json.loads(raw)
    if data["audioId"] != digest:
        raise ValueError("Wrong audio cache")
    return data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("paths", nargs="*", type=Path, help="Recordings or folders, default ~/Music/Musigame")
    parser.add_argument("--linked", action="store_true", help="Include files linked in Popular tracks")
    args = parser.parse_args()
    lua = shutil.which("lua") or shutil.which("lua5.4")
    if not lua:
        parser.error("Lua 5.4 or newer is required")
    files = []
    for path in args.paths or ([] if args.linked else [Path.home() / "Music/Musigame"]):
        if path.is_dir():
            files.extend(sorted(p for p in path.iterdir() if p.suffix.lower() in EXT))
        else:
            files.append(path)
    prefs = SAVE / "preferences.json"
    if args.linked and prefs.exists():
        links = json.loads(prefs.read_text()).get("links") or {}
        files.extend(Path(v) for v in links.values())
    if not files:
        parser.error("No audio files found")
    SAVE.mkdir(parents=True, exist_ok=True)
    report = SAVE / "music-lab.json"
    rows = []
    for path in dict.fromkeys(p.resolve() for p in files):
        print(path.name, flush=True)
        try:
            result = analyze(path, lua)
            print("  Hits", {k: v["hits"] for k, v in result["bots"].items()})
        except (OSError, ValueError, KeyError, subprocess.SubprocessError) as error:
            result = {"error": str(error)}
            print(error, file=sys.stderr)
        rows.append({"file": path.name, **result})
    report.write_text(json.dumps(rows, indent=2, ensure_ascii=False))
    print(report)
    return int(any("error" in row for row in rows))


if __name__ == "__main__":
    sys.exit(main())
