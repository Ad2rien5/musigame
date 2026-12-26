#!/bin/bash
# Keep the expensive audio cache independent from the replaceable gameplay model.
set -eu
cd "$(dirname "$0")/.."
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
py="$HOME/Library/Application Support/MusigameAnalyzer/venv/bin/python"
"$py" -u analysis/collection.py
"$py" -u analysis/train.py
"$py" -u scripts/music_lab.py || echo "Check failed tracks in music-lab.json"
"$py" -u analysis/train.py
