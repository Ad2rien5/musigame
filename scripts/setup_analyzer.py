"""Install the optional full song analysis on Windows, macOS or Linux.

    python scripts/setup_analyzer.py               drums, bass, voice, beats and notes
    python scripts/setup_analyzer.py --no-beats    without the beat model
    python scripts/setup_analyzer.py --no-notes    without the note model
    python scripts/setup_analyzer.py --structure   experimental song sections

The game never needs it. Without it, an unknown song starts from a quick estimate.
Everything goes into one folder of its own, which can be deleted at any time.
"""
import argparse
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "analysis"))
from places import TOOLS, python  # noqa: E402

GIB = 1024**3


def run(*command):
    print(">", *map(str, command[1:]), flush=True)
    subprocess.run([str(x) for x in command], check=True)


def room(need):
    folder = TOOLS
    while not folder.exists():
        folder = folder.parent
    free = shutil.disk_usage(folder).free
    if free < need * GIB:
        raise SystemExit(f"Free at least {need} GiB first. {free / GIB:.1f} GiB are left.")


def site(interpreter):
    code = "import sysconfig; print(sysconfig.get_paths()['purelib'])"
    return Path(subprocess.check_output([interpreter, "-c", code], text=True).strip())


def extra(name, package):
    """A second environment that borrows Torch from the first one."""
    room(3)
    if not python(name).exists():
        run(python(), "-m", "venv", TOOLS / name)
    (site(python(name)) / "base.pth").write_text(f"{site(python())}\n", encoding="utf-8")
    run(python(name), "-m", "pip", "install", "--no-cache-dir", package)


def melody():
    """The small model for notes. Only its weights are used, so its many packages stay away."""
    try:
        run(python(), "-m", "pip", "install", "--no-cache-dir", "onnxruntime==1.20.1")
        run(python(), "-m", "pip", "install", "--no-cache-dir", "--no-deps", "basic-pitch==0.4.0")
    except subprocess.CalledProcessError:
        print("The note model could not be installed. Everything else works without it.")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--no-beats", action="store_true")
    parser.add_argument("--no-notes", action="store_true")
    parser.add_argument("--structure", action="store_true")
    args = parser.parse_args()
    if sys.version_info[:2] not in {(3, 11), (3, 12)}:
        raise SystemExit("Run this script with Python 3.11 or 3.12.")
    room(3 if python().exists() else 6)
    TOOLS.mkdir(parents=True, exist_ok=True)
    if not python().exists():
        run(sys.executable, "-m", "venv", TOOLS / "venv")
    install = [python(), "-m", "pip", "install", "--no-cache-dir", "-r", ROOT / "analysis/requirements.lock"]
    if sys.platform.startswith("linux"):
        # The default Linux build of Torch brings several gigabytes of GPU files.
        install += ["--extra-index-url", "https://download.pytorch.org/whl/cpu"]
    run(*install)
    run(python(), "-c", "from demucs.pretrained import get_model; print(get_model('htdemucs').sources)")
    if not args.no_notes:
        melody()
    for name in ("places.py", "analyze.py", "notes.py", "timeline.py"):
        shutil.copyfile(ROOT / "analysis" / name, TOOLS / name)
    if not args.no_beats:
        extra("beat17", "beat-this==1.1.0")
    if args.structure:
        extra("structure17", "all-in-one-infer==3.1.0")
    print("Ready. Open a song in the game with O, or drop it on the window.")


if __name__ == "__main__":
    main()
