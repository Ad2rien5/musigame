# Rhythm Hunters

## Play a run

Press **Enter** or **N** for the selected track. **B** opens demos and **H** opens your music. Use **O** or drop a recording onto the menu to import it. A three-second countdown leads into the recommended passage of up to 60 seconds. Five hits end the attempt. Press **T** for a 16-second rehearsal.

Use **WASD** or **arrows** to move. **Esc** pauses, **Enter** resumes and a second **Esc** returns to the menu. **R** retries the same passage. **Ctrl+Enter** toggles fullscreen. **1**, **2** and **3** show the director, pulse and audio layers.

Cached maps take priority. If the local separator is still working after 1.5 seconds, the game starts with frequency estimates. A worker already processing another recording may be busy. Reopen the track later to check for a completed map or start its analysis.

## Pursuit and musical memory

Violet scouts track you harmlessly until the amber warning locks the trajectory. Change direction after the lock. Hunter lunges on a kick, Echo traces recent movement, Intercept cuts ahead, Swarm clusters shots, Orbit spirals and Sentinel fires a fan. Pink marks danger. The route planner checks the same trajectories used in play.

Launches favor accented beats within 440 ms in the same phrase. Low-confidence timing falls back to nearby transients. Local beat intervals and pulse shape projectile motion while movement speed stays constant.

The first complete phrase onset in the chosen passage establishes a pattern. REPRISE marks a returning phrase with the same number and color. Phrase IDs describe estimated similarity, so a return can be a short riff or a longer vocal passage. Basic analysis alternates families without phrase memory.

The runtime pairs the original sequence with the current phrase's available accents in order. Shorter lists limit the number of matched events. The first accepted geometry for each slot supplies direction, opening and movement contour on later visits. Drum and bass motion still follows the current recording. From visit three onward the vertical offset alternates by ±8%. The safety check can still adapt or skip a hazard. Pattern memory belongs to the run and uses existing version 1 charts.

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

Each map stores 25 Hz normalized features, estimated beat and four-beat markers, phrase labels, candidate attacks, duration and a recommended start. Phrase signatures combine chroma, layer levels and rhythmic accents. Similar phrases favor related mechanics. Recent choices are penalized. The 60-second selection weighs sustained layer changes near the middle (25%), pulse activity (20%), layer diversity (20%), energy variation (15%), mechanical variety (10%) and audible coverage (10%). These are proxies for interesting transitions.

The runtime never picks an attack by title, genre or digest. It adapts direction, openings and targeted cells to player position. A warning locks the plan about 950 ms before launch. The planner tests at most two concurrent attacks on a 32 × 18 grid, taking walking steps at 125 ms and checking intermediate positions every 31.25 ms. A memoized search stops at the first viable three-second route. Excess work, insufficient warning or failure after three attempts suppresses the event. This bounded forecast does not prove that every later choice remains safe.

Quiet gaps of at least 250 ms freeze active hazards and clear them on release. The source clock drives simulation at substeps of at most 1/120 s. Setup, separation, chart parsing and route planning are distinct stages. Model time has no effect on playback speed.

## Adaptive play

Levels advance near 20%, 40%, 60% and 80% of the selected interval. The trained director ranks nearby phrase starts by changes in drums, vocals, bass and energy, penalizing distance from the target. Without a model it picks the nearest phrase. Both fall back to elapsed time.

| Level | Projectile speed scale | Projectile ceiling |
| --- | --- | --- |
| Awakening | 0.85 | 12 |
| Pursuit | 1.00 | 20 |
| Pressure | 1.10 | 30 |
| Chaos | 1.20 | 42 |
| Finale | 1.30 | 56 |

A ceiling is a safety limit. Typical bursts use fewer shots. The director normally alternates obstacles and volleys. Reprises can repeat a family. From Pressure onward, energy above 0.70 allows a paired attack. A failed route test halves the volley before retrying. Amber rays show locked trajectories. Each projectile blends linear travel with the integrated drum and bass clock.

The director samples up to 15 seconds of positions at about 10 Hz. It scores Fan Burst by snare and drum activity, Pulse Wave by kick and bass, Crossfire by hats and edge use, and Predictive Shot by onsets, timbre and repeated motion. The last choice receives a penalty. Interception extrapolates recent velocity by 320 ms when the warning appears. Two hits in about four seconds trigger recovery with wider openings, fewer new shots and no pairs. Settings can disable behavior sampling or recovery assistance. No player history is uploaded or trained into the separation model.

Each completed group is worth 100 points. Passing within 18 units of a projectile's hit boundary then leaving safely earns 25 once. Each five clean groups add 0.5 to the multiplier up to 5×. Damage resets the streak and multiplier. Completed runs save a local best by recording digest, analysis mode, duration mode and passage start.

## Local training

H shows readable indexed files and existing links. O adds another recording. FOUR STEMS means the local Demucs chart exists. SPECTRAL uses a separate provisional chart derived from frequency bands and harmonic changes, with no isolated vocal estimate. Reopen Play after separation to load the new map. A running attempt retains its chart and model through retries.

From the repo root on macOS, install the analyzer as above and Lua 5.4 or newer. Put recordings in ~/Music/Musigame. Run `scripts/refresh-training.sh` to index the collection, fit the initial tree, separate uncached recordings sequentially and refit. Rerunning reuses existing maps. The analyzer can take hours on CPU. Keep the machine awake and avoid concurrent refreshes. To train against already indexed maps, run `"$HOME/Library/Application Support/MusigameAnalyzer/venv/bin/python" analysis/train.py`. The optional --follow flag waits for a separate active batch.

The trainer orders unique recordings by SHA-256, reserving 18.75% each for validation and testing (rounded, minimum one). With 32 recordings the split is 20/6/6. Six policies run at three starts per recording. Reactive bots use delayed observations and limited lookahead. The model includes pursuit type, nearby projectile motion and available escape directions. Stationary, corner and circular policies probe easy exploits. Aggressive, cautious and guided policies use projected geometry and are more informed than a human player. Examples use features available at warning time and a label indicating whether the hazard caused damage. Incomplete and cancelled harmless events are excluded.

The tree depth is selected from 3–6 by validation Brier score, the mean squared error of hit probabilities. A constant training-set hit rate is the reference. The report compares the original rules and the trained director on the same passages before refitting on all recordings. Only the test subset estimates generalization. A lower Brier score does not establish improved playability.

The local save folder contains collection.json, training14-report.json, risk14.json and training14/ with cached simulations. Remove cached simulations before retraining if the baseline rules or bots change. The local tree overrides the bundled fallback. Neither tree uses file names, digests or artist metadata as inputs. Director panel 1 shows a bot-derived estimate for the last accepted attack. The same route checks apply to every proposal. Sparse vocal passages can favor a single moving corridor. Combined attacks require a musical peak and a risk check, with extra pressure for camping. Scores use separate keys by chart version.

## Batch lab

Install Lua 5.4 or newer and the macOS analyzer above. Run these commands from the repository root.

```sh
python3 scripts/music_lab.py
python3 scripts/music_lab.py --linked
python3 scripts/music_lab.py src/game/assets/orbit.ogg src/game/assets/demo.ogg
```

The first command scans ~/Music/Musigame. The second reads previously linked recordings from saved preferences. Explicit paths can be files or folders. Each run replaces ~/Library/Application Support/LOVE/musigame/music-lab.json. Audio stays local. The script reuses cached and bundled maps, separates new tracks sequentially and reports failures per file.

Full-song attack counts and rejected route attempts use a stationary invulnerable traversal. Quick Run compares stationary, corner, rightward and guided bots with normal health. The guided bot evaluates candidate directions every 100 ms using 25 ms forecast samples. These measurements help compare revisions and do not measure human enjoyment.

## Verification

Run the following from the repository root after installing the analyzer.

```sh
root="$HOME/Library/Application Support/MusigameAnalyzer"
"$root/venv/bin/python" -m unittest discover -s tests -p 'test_*.py'
lua tests/music_run.lua
lua tests/adaptive_run.lua
```

Pass additional chart JSON paths to the Lua test to compare a stationary player, a reactive bot and one that follows opening cues. Output lists the map, start time and hit counts in that order. Bots can inspect the projected geometry and are optimistic compared with human players. CI runs synthesis and feature tests without model weights. A full integration check should also open an uncached recording, verify worker completion, listen to the preview, switch analysis modes and retry the passage.

For human playtests use three unfamiliar recordings, counterbalance sound-off and sound-on order, then ask which accents predicted danger, which hits felt unfair and whether replay was appealing. Record these observations separately from simulation data.
