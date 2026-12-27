"""Where the game and the analyzer keep their files on each system."""
import os
import sys
from pathlib import Path

HOME = Path.home()
if sys.platform == "win32":
    SAVE = Path(os.environ.get("APPDATA", HOME / "AppData/Roaming")) / "LOVE/musigame"
    TOOLS = Path(os.environ.get("LOCALAPPDATA", HOME / "AppData/Local")) / "MusigameAnalyzer"
elif sys.platform == "darwin":
    SAVE = HOME / "Library/Application Support/LOVE/musigame"
    TOOLS = HOME / "Library/Application Support/MusigameAnalyzer"
else:
    DATA = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share")
    SAVE, TOOLS = DATA / "love/musigame", DATA / "MusigameAnalyzer"
MUSIC = HOME / "Music/Musigame"


def python(name="venv"):
    """The interpreter of one of the analyzer's environments."""
    folder = "Scripts/python.exe" if sys.platform == "win32" else "bin/python"
    return TOOLS / name / folder
