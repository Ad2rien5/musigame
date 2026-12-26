# Verification

The current release uses 32 recordings, eight policies and three starts per policy. Use the timing harness to check scheduled impacts and locked targets. Earlier tests below also cover historical mechanics. See [current design and benchmark](MUSIC_RUN.md).

## Earlier implementation and reference material


Run from the root with Lua 5.4 or newer, Luacheck and StyLua.

```sh
set -e
for test in tests/*.lua; do lua "$test"; done
luacheck src/game
stylua --check src/game/ai/behavior_tracker.lua src/game/ai/path_safety.lua src/game/ai/utility.lua src/game/config src/game/gameplay src/game/audio/spectrum.lua src/game/tutorial.lua tests/bots.lua tests/survival.lua tests/tutorial.lua
python3 tests/benchmark.py --love /Applications/love.app/Contents/MacOS/love "Rock=/absolute/path/song.mp3"
```

The Python harness copies the game into a temporary directory, substitutes keyboard input and uses the separate musigame-benchmark save identity. Optional local files receive an additional full-duration invulnerable simulation. It prints the track name, beat count, four corner hit counts, dodge and random survival seconds, then latest first corner hit. The random policy uses deterministic oscillating inputs for repeatability. The dodge bot projects visible shots 200 ms forward and evaluates eight directions at 10 Hz. It never dashes.

## Normal difficulty, macOS, LÖVE 11.5

The 8.0 baseline at commit 177802d used the three original timing maps without decoded frequency envelopes. Seven of twelve stationary corners survived 60 seconds untouched. In 9.0 the three real mixes ran through automatic analysis with their linked genre. All twelve stationary runs took five hits. The change includes both scheduling and targeting. This comparison does not isolate a single algorithm.

| Track | Dodge seconds | Random seconds | Latest first corner hit |
| --- | ---: | ---: | ---: |
| Thunderstruck | 60 | 33.29 | 5.68 |
| Believer | 60 | 18.78 | 5.66 |
| Şımarık | 60 | 20.68 | 5.01 |
| Mountain King | 60 | 60 | 5.33 |
| Turkish March | 60 | 27.10 | 5.61 |
| Can Can | 60 | 31.24 | 4.81 |
| Cipher | 60 | 41.48 | 5.63 |
| The Complex | 60 | 17.53 | 5.22 |
| Nova Protocol | 60 | 23.33 | 5.00 |
| Orbit Shift | 60 | 23.33 | 5.00 |
| Neon Transit | 32 | 27.73 | 5.00 |
| Pompeii | 60 | 54.70 | 5.53 |
| 2012 | 60 | 22.06 | 5.03 |
| Monkeys Spinning Monkeys | 60 | 26.45 | 5.04 |
| Cloud Dancer | 60 | 19.05 | 4.94 |
| La Cucaracha | 60 | 22.99 | 7.57 |
| The Entertainer | 60 | 22.73 | 5.39 |

Each observation ends at 60 seconds or the end of the song. Neon Transit lasts 32 seconds. All 68 stationary runs lost five lives. Dodge completed 17 of 17 windows and averaged 58.35 seconds versus 28.97 seconds for random movement. La Cucaracha exceeded six seconds on the source clock. Inspect rests before interpreting elapsed time as active time. A one-minute bot run cannot measure enjoyment, whole-song difficulty or rendering FPS.

## Pending human checks

Run three sessions with new recordings outside the benchmark set. Record track, difficulty, device, observed frame rate (F1), first hit, perceived cause, beat alignment and desire to retry. Compare the same launch geometry with J, then repeat with effects disabled. Verify that color, warning direction and timing remain readable. Record any impossible route with the source timestamp and input direction. Keep recordings private.
