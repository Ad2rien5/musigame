#!/bin/bash
# Fetch LÖVE 11.5 for the checks on GitHub and tell later steps how to start it.
set -eu
mkdir "$RUNNER_TEMP/love" && cd "$RUNNER_TEMP/love"
if [ "$RUNNER_OS" = Windows ]; then
  curl -fsSL -o love.zip "$LOVE/love-11.5-win64.zip" && 7z x -y love.zip > /dev/null
  # The runner has no graphics card, so Mesa draws in software.
  curl -fsSL -o mesa.7z https://github.com/pal1000/mesa-dist-win/releases/download/24.2.7/mesa3d-24.2.7-release-msvc.7z
  7z x -y mesa.7z x64/opengl32.dll x64/libgallium_wgl.dll x64/libglapi.dll > /dev/null
  cp x64/*.dll love-11.5-win64/
  echo "GAME=$PWD/love-11.5-win64/lovec.exe" >> "$GITHUB_ENV"
elif [ "$RUNNER_OS" = macOS ]; then
  curl -fsSL -o love.zip "$LOVE/love-11.5-macos.zip" && unzip -q love.zip
  echo "GAME=$PWD/love.app/Contents/MacOS/love" >> "$GITHUB_ENV"
else
  sudo apt-get update && sudo apt-get install -y xvfb libgl1-mesa-dri libglx-mesa0
  curl -fsSL -o love.AppImage "$LOVE/love-11.5-x86_64.AppImage"
  chmod +x love.AppImage && ./love.AppImage --appimage-extract > /dev/null
  echo "GAME=xvfb-run -a -s '-screen 0 1280x720x24' $PWD/squashfs-root/AppRun" >> "$GITHUB_ENV"
fi
