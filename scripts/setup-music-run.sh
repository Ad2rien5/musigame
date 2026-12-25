#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
dest="$HOME/Library/Application Support/MusigameAnalyzer"
python3.11 -m venv "$dest/venv"
py="$dest/venv/bin/python"
"$py" -m pip install --no-cache-dir -r analysis/requirements.lock
"$py" -c 'from demucs.pretrained import get_model; import torch; print(get_model("htdemucs").sources, "MPS",torch.backends.mps.is_available())'
install -m 644 analysis/analyze.py "$dest/analyze.py"
