#!/bin/bash
# Keep the expensive audio cache independent from the replaceable gameplay model.
set -eu
cd "$(dirname "$0")/.."
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
py="$HOME/Library/Application Support/MusigameAnalyzer/venv/bin/python"
"$py" -u analysis/collection.py
"$py" -u scripts/music_lab.py || echo "Check failed tracks in music-lab.json"
root="$HOME/Library/Application Support/MusigameAnalyzer"
if [[ -x "$root/beat17/bin/python" ]]; then
    "$root/beat17/bin/python" -u analysis/timeline.py beat --all || echo "Using available grids and fallback timing"
fi
"$py" -u analysis/train.py
