#!/bin/sh
# Starts Musigame with LOVE 11.5 on macOS and Linux, wherever it is installed.
cd "$(dirname "$0")" || exit 1
for app in "$(command -v love)" \
    /Applications/love.app/Contents/MacOS/love \
    "$HOME/Applications/love.app/Contents/MacOS/love"; do
    if [ -n "$app" ] && [ -x "$app" ]; then
        exec "$app" src/game "$@"
    fi
done
echo "Musigame needs LOVE 11.5. Install it from https://love2d.org and run this file again."
echo "Linux: use your package manager, or the AppImage renamed to 'love' on your PATH."
exit 1
