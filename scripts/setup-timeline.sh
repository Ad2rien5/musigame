#!/bin/bash
# Add one timing model to the macOS analyzer without replacing its Torch build.
set -euo pipefail
cd "$(dirname "$0")/.."
root="$HOME/Library/Application Support/MusigameAnalyzer"
python="$root/venv/bin/python"
case "${1:-beat}" in
    beat) env=beat17; package=beat-this==1.1.0 ;;
    structure) env=structure17; package=all-in-one-infer==3.1.0 ;;
    *) echo "Usage: $0 [beat|structure]" >&2; exit 2 ;;
esac
"$python" -c 'import shutil,sys; sys.exit(0 if shutil.disk_usage(sys.prefix).free >= 3*1024**3 else "Free at least 3 GiB before setup")'
"$python" -m venv "$root/$env"
site=$("$root/$env/bin/python" -c 'import site; print(site.getsitepackages()[0])')
"$python" -c 'import site; print(site.getsitepackages()[0])' > "$site/base.pth"
"$root/$env/bin/python" -m pip install --no-cache-dir "$package"
install -m 644 analysis/timeline.py "$root/timeline.py"
