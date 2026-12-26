# Rhythm Barrage

## Play a run

Press **Enter** or **N** for the selected track. **B** opens demos and **H** opens your music. Use **O** or drop a recording onto the menu to import it. A three-second countdown leads into the recommended passage of up to 60 seconds. Five hits end the attempt. Press **T** for a 25-second rehearsal.

Use **WASD** or **arrows** to move. **Esc** pauses, **Enter** resumes and a second **Esc** returns to the menu. **R** retries the same passage. **Ctrl+Enter** toggles fullscreen. **1**, **2** and **3** show the director, pulse and audio layers.

Cached maps take priority. If the local separator is still working after 1.5 seconds, the game starts with frequency estimates. A worker already processing another recording may be busy. Reopen the track later to check for a completed map or start its analysis.

## Reading the arena

Steer the four-unit white core. The violet boss and its two flanking cannons are harmless. Amber marks a future shot. A pink center or solid laser deals damage. A star is dangerous at its center while charging and bursts after 750 ms. After a hit you have 1.5 seconds of immunity.

## macOS local analysis

Install Python 3.11 and run `./scripts/setup-music-run.sh` from the repository. The installer creates an isolated environment below `~/Library/Application Support/MusigameAnalyzer`, downloads the htdemucs weights to the Torch cache and installs the helper. Rerun after changing the helper. The first setup needs a network connection. Audio is processed locally. The .love archive does not contain model weights or Python.

The LÖVE worker validates the recording digest, creates a temporary input in the save directory and invokes the helper with generated hexadecimal filenames. It deletes the temporary input when the helper returns. A forced quit may leave a temporary .audio file. JSON results are stored in `~/Library/Application Support/LOVE/musigame` under `mr-<sha256>-htdemucs-1.json`. Remove the matching local JSON to force a fresh analysis. Other platforms can use bundled maps or basic mode.

The model runs one chunk at a time with a six-second stride and context on both sides. Unsupported Metal operations switch inference to CPU. The model separates drums, bass, vocals and accompaniment. The drum subtypes use frequency-weighted transient estimates. Vocal pitch is a smoothed spectral peak estimate. Quiet vocals fall back to accompaniment brightness. None of these estimates identifies lyrics or guarantees an exact instrument transcription.

## From sound to play

The analyzer recommends up to 60 seconds based on layer changes, pulse, diversity, energy variation, attack variety and audible coverage. The controller sets the in-memory barrage flag for new and cached charts. No separation rerun is necessary.

The timeline starts a local beat count at each phrase. Even beats and strong kick or snare accents can launch a volley, with at least 320 ms between cues. Unreliable grids fall back to transient peaks with a sparse energy-based pulse. The director locks the target about 950 ms before launch. The boss follows pitch, bass and local tempo modulate travel, and the current phrase ID selects a recurring opening. Repeated high-energy openings and abrupt rises can trigger a nova. Phrase matches are estimates.

| Pattern | Cue | Response |
| --- | --- | --- |
| Spiral Bloom | Phrase opening or drum pulse | Follow the curved gaps |
| Bass Rings | Bass or recovery | Cross the central break |
| Crystal Rain | High drum accents | Move between falling diamonds |
| Twin Helix | Alternating beats | Weave between curling strands |
| Hunter Needle | Snare, exposed edge or camping | Sidestep the locked aim |
| Laser Sweep | Late phrase, level 3+ | Move ahead of the line |
| Butterfly | Vocal activity | Follow the separating wings |
| Echo Mines | Late phrase, level 3+ | Leave the star before it bursts |
| Side Cannons | Four-beat accents from level 3 | Watch both flanks |
| Supernova | Energy jump or returning peak | Find a gap in both layers |

A quiet passage with only basic analysis may also use a gate. Silence of at least 250 ms freezes hazards and clears them on release.

## Adaptive play

Awakening, Flow, Pulse, Overdrive and Finale cap simultaneous projectiles at 35, 65, 100, 150 and 200. Levels advance around fifths of the passage, favoring nearby musical transitions. Movement stays at 430 units/s. The director samples 15 seconds of movement and reacts to camping, edges and drifting. Two hits within about four seconds trigger lighter patterns. Risk estimates adjust volley density.

The planner samples the same geometry used for collisions at 32 Hz on a 32 × 18 walking grid. Repeated queries use 64-unit spatial cells. Rejected volleys lose alternate shots and are skipped after three unsuccessful attempts. A viable forecast cannot guarantee safety after a player changes course.

Groups earn 100 points and a successful near pass adds 25 before multipliers. Each five clean groups add 0.5 to the multiplier up to 5×. Damage resets the streak. New records use run15, leaving prior results intact.

## Local training

H shows readable indexed files and existing links. O adds another recording. FOUR STEMS means the local Demucs chart exists. SPECTRAL uses a separate provisional chart derived from frequency bands and harmonic changes, with no isolated vocal estimate. Reopen Play after separation to load the new map. A running attempt retains its chart and model through retries.

From the repo root on macOS, install the analyzer as above and Lua 5.4 or newer. Put recordings in ~/Music/Musigame. Run `scripts/refresh-training.sh` to index the collection, fit the initial tree, separate uncached recordings sequentially and refit. Rerunning reuses existing maps. The analyzer can take hours on CPU. Keep the machine awake and avoid concurrent refreshes. To train against already indexed maps, run `"$HOME/Library/Application Support/MusigameAnalyzer/venv/bin/python" analysis/train.py`. The optional --follow flag waits for a separate active batch.

The trainer orders unique recordings by SHA-256, reserving 18.75% each for validation and testing (rounded, minimum one). With 32 recordings the split is 20/6/6. Eight policies run at three starts per recording. Human adds delayed reactions and Grazer rewards close passes. Reactive bots use delayed observations and limited lookahead. The model includes pursuit type, nearby projectile motion and available escape directions. Stationary, corner and circular policies probe easy exploits. Aggressive, cautious and guided policies use projected geometry and are more informed than a human player. Examples use features available at warning time and a label indicating whether the hazard caused damage. Incomplete and cancelled harmless events are excluded.

The tree depth is selected from 3–6 by validation Brier score, the mean squared error of hit probabilities. A constant training-set hit rate is the reference. The report compares the original rules and the trained director on the same passages before refitting on all recordings. Only the test subset estimates generalization. A lower Brier score does not establish improved playability.

The local save folder contains collection.json, training15-report.json, risk15.json and training15/ with cached simulations. Remove cached simulations before retraining if the baseline rules or bots change. The local tree overrides the bundled fallback. Neither tree uses file names, digests or artist metadata as inputs. Director panel 1 shows a bot-derived estimate for the last accepted attack. The same route checks apply to every proposal. The version 3 tree uses 42 inputs, including local density, estimated closing time and nine projectile families plus the existing laser feature.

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
lua tests/barrage.lua
lua scripts/check_sync.lua src/game/assets/risk15.json src/game/assets/mr-*.json
```

Pass additional chart JSON paths to tests/music_run.lua to compare a stationary player, a reactive bot and one that follows opening cues. Output lists the map, start time and hit counts in that order. Bots can inspect the projected geometry and are optimistic compared with human players. CI runs synthesis and feature tests without model weights. A full integration check should also open an uncached recording, verify worker completion, listen to the preview, switch analysis modes and retry the passage.

For human playtests use three unfamiliar recordings, counterbalance sound-off and sound-on order, then ask which accents predicted danger, which hits felt unfair and whether replay was appealing. Record these observations separately from simulation data.


### Version 15 local benchmark

All 32 recordings used four stems. The 20/6/6 split yielded 26,445 total examples. Depth 6 achieved a held-out Brier score of 0.0755 against a constant 0.0903. These probabilities refer to simulated hits. The release tree was refitted on all recordings.

Completed attempts out of 96 per policy with each version's evaluation tree and three initial positions per song are shown below. This compares the entire rulesets, so it cannot isolate the effect of training.

| Policy | v14 | v15 |
| --- | ---: | ---: |
| Stationary | 0 | 0 |
| Corner | 0 | 0 |
| Circle | 0 | 1 |
| Aggressive | 66 | 52 |
| Guided | 96 | 58 |
| Cautious | 96 | 52 |
| Delayed | — | 83 |
| Grazer | — | 65 |

The release tree produced 1,620 launches across 31 reliable beat grids in the 60 Hz check. All appeared within 50 ms of a grid beat. This tests scheduling only. It cannot verify perceptual beat alignment or device latency. The other recording used transient timing. A separate 200-shot LÖVE render loop averaged 60 FPS over 300 frames on the development Mac. This stress loop used prebuilt volleys and excludes route planning spikes.
