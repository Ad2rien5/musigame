# Music Run

## Play a passage

Press **Enter** or **N** at the menu. **Orbit Shift** is selected on launch. Use **V** for Survival. Its 64-second recording has a precomputed map. **Neon Transit** provides a shorter 32-second example. Both maps come from the same model and generator as imports. Neither requires Python to play.

Open an MP3, WAV or OGG with **O**, drop audio on the menu or select a linked file with **H**. After the regular library import finishes, press **N** for stem analysis. On first use, separation can take several minutes. Escape returns to the menu while the background job finishes. B switches to the basic frequency estimate. Return with B when the stem map is ready.

| Control | Action |
| --- | --- |
| Click waveform | Center a passage on that point |
| Left / right | Shift the start by one second, or five while holding Shift |
| Tab | Toggle Quick Run and Full Song before starting |
| 0 or Home | Restore automatic selection |
| M | Preview or stop the passage |
| Enter | Begin, resume or retry from a Full Song checkpoint |
| WASD or arrows | Move at 430 screen units/s |
| Escape | Pause, return to selection, then exit |
| R | Restart the same passage |
| Ctrl+Enter or F11 | Toggle fullscreen |
| 1 / 2 / 3 (also F1 / F2 / F3) | Show route decision, estimated pulse and confidence, or layer activity |

Quick Run lasts up to 60 seconds and ends after five hits. Timeline and arrow adjustments apply here. Full Song always starts at zero. Tab restores your Quick Run selection. Both modes use a seven-unit player radius and 1.5 seconds of immunity after a hit. Survival records and difficulty remain separate.

## Musical memory and checkpoints

The first complete phrase onset in the chosen passage establishes a pattern. REPRISE marks a returning phrase with the same number and color. Phrase IDs describe estimated similarity, so a return can be a short riff or a longer vocal passage. Basic analysis keeps its original attacks.

The runtime pairs the original sequence with the current phrase's available accents in order. Shorter lists limit the number of matched events. The first accepted geometry for each slot supplies direction, opening and movement contour on later visits. Drum and bass motion still follows the current recording. From visit three onward the vertical offset alternates by ±8%. The safety check can still adapt or skip a hazard. Pattern memory belongs to the run and uses existing version 1 charts.

Dots mark Full Song checkpoints at phrase boundaries spaced at least 15 seconds apart, or every 20 seconds without section data. After five hits, Enter resets hazards and restores five lives at the latest checkpoint with a two-second countdown. R starts over from the beginning. Hits and retries accumulate. Each section earns clean credit once on its first completion if no hit occurred there, including failed attempts. Restarting clears the session.

## macOS local analysis

Install Python 3.11 and run `./scripts/setup-music-run.sh` from the repository. The installer creates an isolated environment below `~/Library/Application Support/MusigameAnalyzer`, downloads the htdemucs weights to the Torch cache and installs the helper. Rerun after changing the helper. The first setup needs a network connection. Audio is processed locally. The .love archive does not contain model weights or Python.

The LÖVE worker validates the recording digest, creates a temporary input in the save directory and invokes the helper with generated hexadecimal filenames. It deletes the temporary input when the helper returns. A forced quit may leave a temporary .audio file. JSON results are stored in `~/Library/Application Support/LOVE/musigame` under `mr-<sha256>-htdemucs-1.json`. Remove the matching local JSON to force a fresh analysis. Other platforms can use bundled maps or basic mode.

The model runs one chunk at a time with a six-second stride and context on both sides. Unsupported Metal operations switch inference to CPU. The model separates drums, bass, vocals and accompaniment. The drum subtypes use frequency-weighted transient estimates. Vocal pitch is a smoothed spectral peak estimate. Quiet vocals fall back to accompaniment brightness. None of these estimates identifies lyrics or guarantees an exact instrument transcription.

## From sound to play

| Family | Audio driver | Player decision |
| --- | --- | --- |
| Gate | Snare accents and a melody-derived gap | Align before the wall arrives |
| Ring | Bass and kick-driven radial motion | Cross the rotating mint opening |
| Flow | Vocal pitch or accompaniment contour | Follow the moving lane |
| Beam | Accompaniment brightness and contrast | Move away from the sweep |
| Tiles | High drum transients | Leave the amber cells before impact |

Each map stores 25 Hz normalized features, estimated beat and four-beat markers, phrase labels, candidate attacks, duration and a recommended start. Phrase signatures combine chroma, layer levels and rhythmic accents. Similar phrases favor related mechanics. Recent choices are penalized. The 60-second selection weighs sustained layer changes near the middle (25%), pulse activity (20%), layer diversity (20%), energy variation (15%), mechanical variety (10%) and audible coverage (10%). These are proxies for interesting transitions. The player can always choose a different passage.

The runtime never picks an attack by title, genre or digest. It adapts direction, openings and targeted cells to player position. A warning locks the plan about 950 ms before launch. The planner tests at most two concurrent attacks on a 32 × 18 grid, taking walking steps at 125 ms and checking intermediate positions every 31.25 ms. A memoized search stops at the first viable three-second route. Excess work, insufficient warning or failure after three attempts suppresses the event. This bounded forecast does not prove that every later choice remains safe.

Quiet gaps of at least 250 ms freeze active hazards and clear them on release. The source clock drives simulation at substeps of at most 1/120 s. Setup, separation, chart parsing and route planning are distinct stages. Model time has no effect on playback speed.

## Verification

Run the following from the repository root after installing the analyzer.

```sh
root="$HOME/Library/Application Support/MusigameAnalyzer"
"$root/venv/bin/python" -m unittest discover -s tests -p 'test_*.py'
lua tests/music_run.lua
```

Pass additional chart JSON paths to the Lua test to compare a stationary player, a reactive bot and one that follows opening cues. Output lists the map, start time and hit counts in that order. Bots can inspect the projected geometry and are optimistic compared with human players. CI runs synthesis and feature tests without model weights. A full integration check should also open an uncached recording, verify worker completion, listen to the preview, switch analysis modes and retry the passage.

For human playtests use three unfamiliar recordings, counterbalance sound-off and sound-on order, then ask which accents predicted danger, which hits felt unfair and whether replay was appealing. Record these observations separately from simulation data.
