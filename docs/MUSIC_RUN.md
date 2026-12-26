# Musigame 16

## Play a run

Press **Enter** or **N** for the selected track. **B** opens Campaign and **H** opens your music. Use **O** or drop a recording onto the menu to import it. A three-second countdown leads into an automatically selected level of up to 300 seconds. After five hits on a level over 60 seconds, press Enter to resume at a checkpoint. R starts over. Press **T** for a 25-second rehearsal.

Use **WASD** or **arrows** to move. **Esc** pauses, **Enter** resumes and a second **Esc** returns to the menu. **R** retries the same passage. **Ctrl+Enter** toggles fullscreen. **1**, **2** and **3** show the director, pulse and audio layers.

Cached maps take priority. If the local separator is still working after 1.5 seconds, the game starts with frequency estimates. A worker already processing another recording may be busy. Reopen the track later to check for a completed map or start its analysis.

## Reading the arena

Steer the four-unit white core. The violet boss and its two flanking cannons are harmless. Amber marks a future shot. A pink center or solid laser deals damage. A star is dangerous at its center while charging and bursts after 750 ms. After a hit you have 1.5 seconds of immunity.

## macOS local analysis

Install Python 3.11 and run `./scripts/setup-music-run.sh` from the repository. The installer creates an isolated environment below `~/Library/Application Support/MusigameAnalyzer`, downloads the htdemucs weights to the Torch cache and installs the helper. Rerun after changing the helper. The first setup needs a network connection. Audio is processed locally. The .love archive does not contain model weights or Python.

The LÖVE worker validates the recording digest, creates a temporary input in the save directory and invokes the helper with generated hexadecimal filenames. It deletes the temporary input when the helper returns. A forced quit may leave a temporary .audio file. JSON results are stored in `~/Library/Application Support/LOVE/musigame` under `mr-<sha256>-htdemucs-1.json`. Remove the matching local JSON to force a fresh analysis. Other platforms can use bundled maps or basic mode.

The model runs one chunk at a time with a six-second stride and context on both sides. Unsupported Metal operations switch inference to CPU. The model separates drums, bass, vocals and accompaniment. The drum subtypes use frequency-weighted transient estimates. Vocal pitch is a smoothed spectral peak estimate. Quiet vocals fall back to accompaniment brightness. None of these estimates identifies lyrics or guarantees an exact instrument transcription.

## From sound to play

The compiler reads 25 Hz features, beat confidence and phrase IDs. It estimates complexity from tempo, drum activity, onset density, high percussion and energy. Relative energy combines drum, bass, transient and overall levels. Labels such as Chorus and Drop describe estimated energy and recurrence. They are heuristic and can disagree with the actual song structure.

Recordings up to 60 seconds play in full. Longer tracks use one continuous window. The five difficulty bands target 60–90, 90–135, 120–150, 150–210 and 210–300 seconds, bounded by the recording. The compiler considers section boundaries and eight-second fallback blocks. Quiet or speech-like blocks reduce the score. No lyrics or artist names enter the model.

Three deterministic arrangements simulate overlaps, reward different mechanics and musical accents, and penalize repetition. A phrase and its beat offset suggest the same motif on a return. A versioned profile selects one of Conductor, Hunter, Architect, Phantom or Storm. These profiles favor different pattern families. The boss appears during stronger sections. Campaign organizes 14 bundled tracks into four chapters. Each chapter ends in an intensified stage. All stages are selectable. Local cards come from levels16.json or first play. A newly separated track can replace a provisional plan on reopening.

## Timing and safety

Intro, Verse, Build, Chorus, Drop, Break, Finale and Outro have base speeds of 0.65, 0.85, 1.05, 1.25, 1.50, 0.55, 1.40 and 0.65 respectively. Tempo and relative power adjust speed within 0.55–1.5. Quiet sections favor one cue every four beats. Peaks can propose a cue every beat. Minimum gaps, available reaction time, the two-group limit and route checks can remove proposals. A low-confidence grid uses transient peaks with fallback pulses.

A warning locks aim one second before launch. The two amber dots below the arena meet on the next scheduled impact. For a Hunter this is the locked position. For a wall or ring it is the midpoint. A mine opens after 750 ms. Helix divides, side shots reverse, Curve crosses its reference line and Pulse and Drift reach a reference travel distance. A real hit still depends on where the player moves. Moving at 430 units/s is independent of music speed.

The director samples 15 seconds of positions, responds to camping and edge play, and estimates hit risk. Two hits in about four seconds activate recovery. It limits shot counts by both phase and difficulty, with ceilings of 35, 65, 100, 150 and 200. Strong phases reserve extra room. The planner checks a walking grid and intermediate positions at 32 Hz. Forecast rays share the same travel clock as rendered shots. Unsafe volleys are thinned before rejection. A bounded forecast does not guarantee every possible move is safe. Silence freezes active hazards until release.

## Scoring and retries

Passing close and leaving safely earns 25 points, or 60 within 100 ms of a beat. Every five clean groups add 0.5 to the multiplier up to 5×. A perfect section earns 250. Fill the Flow bar to double group and graze points for five seconds. Damage resets the streak and Flow. Final grades use clean sections, hits, rhythmic passes and retries. S and A award three stars, B two and C one.

On long levels the next phase boundary at least 18 seconds from the previous checkpoint and eight seconds from the end becomes a checkpoint. Enter after defeat restores its score snapshot, clears active hazards and preserves the plan. Hits and retries count across attempts. Leaderboards use run16 keys. R resets everything for a fresh attempt.

## Local training

H shows readable indexed files and existing links. O adds another recording. FOUR STEMS means the local Demucs chart exists. SPECTRAL uses a separate provisional chart derived from frequency bands and harmonic changes, with no isolated vocal estimate. Reopen Play after separation to load the new map. A running attempt retains its chart and model through retries.

From the repo root on macOS, install the analyzer as above and Lua 5.4 or newer. Put recordings in ~/Music/Musigame. Run `scripts/refresh-training.sh` to index the collection, fit the initial tree, separate uncached recordings sequentially and refit. Rerunning reuses existing maps. The analyzer can take hours on CPU. Keep the machine awake and avoid concurrent refreshes. To train against already indexed maps, run `"$HOME/Library/Application Support/MusigameAnalyzer/venv/bin/python" analysis/train.py`. The optional --follow flag waits for a separate active batch.

The trainer orders unique recordings by SHA-256, reserving 18.75% each for validation and testing (rounded, minimum one). With 32 recordings the split is 20/6/6. Eight policies run at three starts per recording. Human adds delayed reactions and Grazer rewards close passes. Reactive bots use delayed observations and limited lookahead. The model includes pursuit type, nearby projectile motion and available escape directions. Stationary, corner and circular policies probe easy exploits. Aggressive, cautious and guided policies use projected geometry and are more informed than a human player. Examples use features available at warning time and a label indicating whether the hazard caused damage. Incomplete and cancelled harmless events are excluded.

The tree depth is selected from 3–6 by validation Brier score, the mean squared error of hit probabilities. A constant training-set hit rate is the reference. The report compares the original rules and the trained director on the same passages before refitting on all recordings. Only the test subset estimates generalization. A lower Brier score does not establish improved playability.

The local save folder contains collection.json, training16-report.json, risk16.json and training16/ with cached simulations. Remove cached simulations before retraining if the baseline rules or bots change. The local tree overrides the bundled fallback. Neither tree uses file names, digests or artist metadata as inputs. Director panel 1 shows a bot-derived estimate for the last accepted attack. The same route checks apply to every proposal. The version 4 tree uses 50 inputs, including local density, estimated closing time, phase power and slope, speed, time to impact, repetition, recent damage, graze rate and local tempo.

## Batch lab

Install Lua 5.4 or newer and the macOS analyzer above. Run these commands from the repository root.

```sh
python3 scripts/music_lab.py
python3 scripts/music_lab.py --linked
python3 scripts/music_lab.py src/game/assets/orbit.ogg src/game/assets/demo.ogg
```

The first command scans ~/Music/Musigame. The second reads previously linked recordings from saved preferences. Explicit paths can be files or folders. Each run replaces ~/Library/Application Support/LOVE/musigame/music-lab.json. Audio stays local. The script reuses cached and bundled maps, separates new tracks sequentially and reports failures per file.

Level attack counts and rejected route attempts use a stationary invulnerable traversal. The lab compares stationary, corner, rightward and guided bots with normal health. The guided bot evaluates candidate directions every 100 ms using 25 ms forecast samples. These measurements help compare revisions and do not measure human enjoyment.

## Verification

Run the following from the repository root after installing the analyzer.

```sh
root="$HOME/Library/Application Support/MusigameAnalyzer"
"$root/venv/bin/python" -m unittest discover -s tests -p 'test_*.py'
lua tests/music_run.lua
lua tests/adaptive_run.lua
lua tests/barrage.lua
lua tests/level.lua
lua scripts/check_sync.lua src/game/assets/risk16.json src/game/assets/mr-*.json
```

Pass additional chart JSON paths to tests/music_run.lua to compare a stationary player, a reactive bot and one that follows opening cues. Output lists the map, start time and hit counts in that order. Bots can inspect the projected geometry and are optimistic compared with human players. CI runs synthesis and feature tests without model weights. A full integration check should also open an uncached recording, verify worker completion, listen to the preview, switch analysis modes and retry the passage.

For human playtests use three unfamiliar recordings, counterbalance sound-off and sound-on order, then ask which accents predicted danger, which hits felt unfair and whether replay was appealing. Record these observations separately from simulation data.


### Version 16 local benchmark

All 32 recordings used four stems. The 20/6/6 split yielded 28,232 examples in total. Depth 6 achieved a held-out Brier score of 0.0681 against a constant 0.0846. The release tree was refitted on all 32 songs. The selected levels ranged from 66 to 245.52 seconds.

Completed attempts out of 96 per policy with each version's evaluation tree and three initial positions per song are shown below. Window lengths changed between releases. The comparison cannot isolate training effects.

| Policy | v15 | v16 |
| --- | ---: | ---: |
| Stationary | 0 | 0 |
| Corner | 0 | 0 |
| Circle | 1 | 0 |
| Aggressive | 52 | 26 |
| Guided | 58 | 51 |
| Cautious | 52 | 43 |
| Delayed | 83 | 66 |
| Grazer | 65 | 36 |

The delayed policy finished 22 of 30 difficulty-three runs. It encountered at least seven families in each attempt. In eight of 96 runs a family exceeded 30% of accepted attacks. This diversity target remains open. The two most frequent families accounted for about 33% of groups combined, down from about 64%.

The release tree produced 2,224 scheduled impacts on 31 reliable beat grids at 60 Hz. All appeared within 50 ms of a grid beat. The harness also checked 216 locked target crossings across all tracks. The remaining song used transient timing. This measures simulation accuracy, not device latency or player perception.

A macOS LÖVE stress loop drew 200 projectiles and ran a route forecast every 15 frames. Over 300 measured frames it averaged 59.99 FPS with a maximum sampled forecast time of 9.92 ms. This synthetic load exceeds the normal two-group cap. The window had previously been throttled to 30 Hz. After 20 consecutive slow presentation intervals during play, macOS pacing temporarily switches to a 60 Hz software limit. The previous window setting returns on leaving play.

Eight local tracks passed short muted and audible playback checks. A human listening comparison remains necessary to assess fairness, rhythm prediction and replay appeal.
