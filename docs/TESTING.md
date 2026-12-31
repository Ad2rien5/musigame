# Testing

[GitHub runs all of this](../.github/workflows/checks.yml) for every push, on Windows, macOS and Linux.

| Check | Command | Shows |
| --- | --- | --- |
| Rules | `for test in tests/*.lua; do lua "$test" \|\| break; done` | Patterns, contact, fairness, modes, the choices of the AI, drops, checkpoints, bundled songs |
| Analysis | `python -m unittest discover -s tests -p 'test_*.py'` in the analyzer's environment | Features and training on made-up sound |
| Real game | `love src/game --smoke` | Opens every bundled song and an unknown file, looks at all scenes, plays one to the result, exits with 0 or 1. Uses its own save folder |
| Smoothness | `love src/game --bench 10 orbit nova fullscreen` | Time per picture, how evenly the world moves and what the slowest pictures did. `free` switches off waiting for the screen, `plain` the effects. Uses its own save folder |
| Timing | `lua scripts/check_sync.lua src/game/assets/mr-*.json` | Every strike is announced and lands on a sound |
| Style | `luacheck src/game` and `stylua --check` with the list in the workflow | |

`tests/chamber.lua` covers the rooms: walls are slow, announced and harmless, and the ship stays inside.

`tests/tour.lua` covers the tour, the nine stars, practice, the gamepad and the map. The self test also walks through every menu with the arrows only.

Lua 5.4 or newer is needed for the first and the fourth line. `lua scripts/coach_runs.lua <map> <model>` prints what every simulated player reaches on one song, without and with the AI.

## Version 18, smooth motion

MacBook with an M1, full screen at 60 Hz, three bundled songs on Normal, the same places before and after:

| | Before | After |
| --- | ---: | ---: |
| Steps of the world, 95% within | 10.7 ms of the usual one | 0.7 ms |
| Search for a way out, mean of 745 | 6.6 ms | 2.7 ms |
| First picture of a run in plain Lua | 17 to 21 ms | below 1 ms |

- The sound card tells the time in steps of about 10.7 ms. The world followed them, so it moved by 10.7 or by 21.3 ms and never by the 16.7 ms of a picture. That was the shaking. `clock.lua` runs on evenly and leans toward the sound.
- The search gave the same answer 745 times out of 745.
- A picture costs about 3 ms, 15 draw calls. Drawing was not the problem, so it stayed as it is.

## Version 18, the voice and harder modes

Real lives, with the Director, without going back to a checkpoint. The newcomer plays 23 songs per mode, the three practised players 16 songs each, all with the personal factor at one:

| Mode | Player | Runs finished | Machine broken | Hits per minute |
| --- | --- | ---: | ---: | ---: |
| Relaxed | Newcomer | 78% | 74% | 2.6 |
| Relaxed | Practised | 100% | 94% | 1.3 |
| Normal | Newcomer | 30% | 13% | 4.2 |
| Normal | Practised | 92% | 67% | 1.9 |
| Hell | Practised | 19% | 27% | 3.0 |

- Syllables in sung verses of 31 songs that send a shot: 77 percent, where 8 percent had one by chance. The big waves went from 32 to 19 per minute there.
- 288 levels searched for a way out, plain, fuller and with the largest personal factor: none closed.
- A bot that waits in the corner finishes 5 of 46 songs on Relaxed and 2 on Normal, one that stands still 1 and none. This was measured before Normal became harder.

## Version 18, phrases and newcomers

Simulated players with real lives and with the Director, without going back to a checkpoint. The newcomer plays 23 songs per mode, the three practised players 16 songs each:

| Mode | Player | Runs finished | Machine broken | Hits per minute |
| --- | --- | ---: | ---: | ---: |
| Relaxed | Newcomer | 86% | 78% | 2.1 |
| Relaxed | Practised | 100% | 100% | 1.1 |
| Normal | Newcomer | 43% | 13% | 3.7 |
| Normal | Practised | 100% | 68% | 1.5 |
| Hell | Practised | 23% | 27% | 3.0 |

- With the old balance the newcomer finished half of the songs on Relaxed and none on Normal.
- Somebody who only dodges fills the ring in 20 to 25 seconds, it was about two minutes.
- Waves on a loud drum, eight songs on Normal before the last fit: 72 to 89 percent on five songs with a steady kit, where it was 45 to 58. On two others it rose from about 21 to 42 and 56 percent. The eighth has no drums.
- Pauses of more than five seconds in a pattern, outside the great moment, are left in 16 places of 138 levels.

## Version 18, the strike, before the phrases

Three simulated players with real lives, each on 16 songs, without going back to a checkpoint. They strike near the beat, up to 0.17 seconds off:

| Mode | Runs finished | Machine broken | Hits per minute | Strikes per minute |
| --- | ---: | ---: | ---: | ---: |
| Relaxed | 96% | 73% | 1.4 | 1.5 |
| Normal | 71% | 54% | 1.9 | 1.9 |
| Hell | 15% | 19% | 3.1 | 1.9 |

- On 18 other songs a good player finishes 5 on Hell. That was the aim, one in four.
- "At most two hits" is reached in 14 percent of the runs on Relaxed and 2 percent on Normal. It is the star to come back for.
- The ring fills about every 30 seconds. With the old gauge it took 80.
- With the fit from before the strike only 1 of 48 runs on Hell got through. So all 46 songs were fitted again.

## Version 18, longer songs and fitted modes, before the strike

Two simulated players with endless lives, each on 32 local and 14 bundled songs:

| Mode | Hits per minute, median song | Easiest song | Hardest song |
| --- | ---: | ---: | ---: |
| Relaxed | 1.3 | 0 | 2.5 |
| Normal | 2.5 | 1.5 | 3.8 |
| Hell | 5.6 | 3.2 | 8.4 |

Before, the songs lay between 0.9 and 8.1 on Hell, and some were easier there than on Normal. Now Hell hits at least 20 percent more often than Normal on 45 of 46, and 19 percent on the last. A hit that a shield takes counts too.

- A level lasts 186 seconds on the median song and 244 at most. The shortest is a recording of 32 seconds.
- An attack stays for 25 seconds on the median, where it was 12. A song changes its scene 2.2 times a minute instead of about 4.6.
- Four players with real lives finish 64, 45 and 4 of 64 runs on 16 songs, from Relaxed to Hell, without going back to a checkpoint. It was 64, 37 and 0 before the shield of a full gauge.
- Players that stand still finish none of these runs. During training, before the great moments, four of their 108 runs came through.
- 414 checks, on 46 songs in all modes with every answer of the Director and with guesses of the machine, found no moment without a way out.
- 6,647 of 6,742 strikes land on the beat or half beat, all are announced.
- Before the great moments, 68 to 88 percent of the waves leave on a note, depending on the songs and the mode.

## Before the longer songs, on 32 local songs

Four human-like players with reaction times from 0.17 to 0.42 seconds, each on all 32 songs, with the Director. The last change puts the waves on the notes of the instruments and fills the Drop:

| Mode | Runs finished before | After | Hits per minute before | After |
| --- | ---: | ---: | ---: | ---: |
| Relaxed | 127 of 128 | 127 | 1.77 | 1.85 |
| Normal | 92 of 128 | 90 | 2.10 | 2.16 |
| Hell | 52 of 128 | 61 | 3.33 | 3.02 |

Hell became a little easier. These songs also trained the tree.

What the waves follow, on Normal:

| | Before | After |
| --- | ---: | ---: |
| Waves that leave on a note of their instrument, bass | 35% | 56% |
| The same for the melody of the strings | 37% | 56% |
| Notes of the instrument with a wave, all machines | 37 to 46% | 48 to 51% |
| Waves in even steps like a metronome, all but drums | 71 to 78% | 50 to 51% |
| The same for drums | 75% | 68% |
| Longest moment with nothing in the air after the first third of a Drop, all modes | 2.4 s | 0.8 s |

There are about 15 percent fewer waves than before. A note is a clear rise in the layer of the instrument, which is a guess by the program and not a score written by a musician.

Before that change, the Director answered in 57 percent of the pattern scenes on Relaxed, 54 on Normal and 24 on Hell.

- Players that stood still or hid in a corner never finished.
- The first answer of the Director comes after 14 seconds on Relaxed and Normal, 27 on Hell (medians of 33 runs each).
- The machine guesses 3.8 to 5.4 times a minute. Simulated players without a habit walk into 10 to 16 percent of its claws and fool it, when it is sure of itself, in 44 to 47 percent of all guesses. It is stunned about once in two to three minutes. On 16 songs they finish 62, 45 and 26 of 64 runs from Relaxed to Hell.
- No level has a moment without a way out, in any mode and with any answer of the Director.
- Patterns move the way the melody goes 93 percent of the time, 82 on the worst song.
- A chorus is 18.6 percent faster than a verse.

These are private recordings, so the numbers can only be repeated with your own collection. Bots see exact shapes. None of this measures fun.

## With people

Use three songs the player does not know, once with sound and once without, in changing order. Ask:

1. Which sound told you that something was coming?
2. Which hit felt unfair?
3. Did two songs feel different?
4. Do you want another run?

Automatic runs play all songs and do one full analysis on all three systems. Nobody has listened to the game or installed the analysis by hand on Windows and Linux yet.

## Version 18, rooms and notes

- 414 levels searched for a way out, 46 songs in all modes with every answer of the Director: none closed. All 46 were fitted again for this.
- Bots on 15 songs, runs finished without the Director. A corner, standing still and flying only up and down are no plan:

| Mode | Corner | Still | Up and down | Newcomer | Usual | Good |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Relaxed | 1 | 1 | 0 | 7 | 14 | 15 |
| Normal | 1 | 0 | 0 | 1 | 8 | 11 |
| Hell | 1 | 0 | 0 | 0 | 1 | 4 |

- `--bench` on an M1: 2 ms of Lua per picture, 3 ms at the 99th percentile, 16 to 19 draw calls. One picture of about 55 ms came in some runs about 15 seconds after the start of the program. It follows the program and not the song, and its time is spent outside the code of the game.
- `--smoke full` passes, with a new file going through the analysis and its notes.
- `[stress]` in a commit message lets GitHub play the game 60 times on Linux and shows where it crashed, if it did.
