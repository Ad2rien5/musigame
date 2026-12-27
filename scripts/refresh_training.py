"""Analyze new local songs and train the Director again. For developers.

The expensive song maps stay in the save folder and are never made twice.
"""
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "analysis"))
from places import python  # noqa: E402


def step(env, *command, needed=True):
    result = subprocess.run([str(python(env)), "-u", *command], cwd=ROOT)
    if needed and result.returncode:
        raise SystemExit(result.returncode)
    return result.returncode == 0


if not python().exists():
    raise SystemExit("Run scripts/setup_analyzer.py first")
step("venv", "analysis/collection.py")
if not step("venv", "scripts/music_lab.py", needed=False):
    print("Check failed tracks in music-lab.json")
if python("beat17").exists() and not step("beat17", "analysis/timeline.py", "beat", "--all", needed=False):
    print("Using the beat maps that exist")
step("venv", "analysis/train.py")
