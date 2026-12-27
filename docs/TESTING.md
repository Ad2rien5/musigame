# Testing

[GitHub runs all of this](../.github/workflows/checks.yml) for every push, on Windows, macOS and Linux.

| Check | Command | Shows |
| --- | --- | --- |
| Rules | `for test in tests/*.lua; do lua "$test" \|\| break; done` | Patterns, contact, fairness, modes, the choices of the AI, drops, checkpoints, bundled songs |
| Analysis | `python -m unittest discover -s tests -p 'test_*.py'` in the analyzer's environment | Features and training on made-up sound |
| Real game | `love src/game --smoke` | Opens every bundled song and an unknown file, looks at all scenes, plays one to the result, exits with 0 or 1. Uses its own save folder |
| Timing | `lua scripts/check_sync.lua src/game/assets/mr-*.json` | Every strike is announced and lands on a sound |
| Style | `luacheck src/game` and `stylua --check` with the list in the workflow | |

Lua 5.4 or newer is needed for the first and the fourth line. `lua scripts/coach_runs.lua <map> <model>` prints what every simulated player reaches on one song, without and with the AI.

## Version 18 on 32 local songs

One delayed, human-like bot per song and mode, with the usual six lives:

| Mode | Songs finished |
| --- | ---: |
| Relaxed | 32 of 32 |
| Normal | 22 of 32 |
| Hell | 11 of 32 |

The table above is without the Director. Four human-like players with reaction times from 0.17 to 0.42 seconds, each on all 32 songs, compared without and with it:

| Mode | Runs finished without | With | What the Director chose besides plain |
| --- | ---: | ---: | --- |
| Relaxed | 125 of 128 | 127 | 241 hunt, 191 calm, 28 grow |
| Normal | 90 of 128 | 93 | 296 calm, 162 hunt, 24 grow |
| Hell | 54 of 128 | 50 | 80 hunt, 66 grow |

The slowest player is hit half as often on Relaxed, 0.33 instead of 0.67 lives per minute. The other differences are small, some may be chance. Most of these songs also trained the tree. With the Director switched off, every shot of all 32 songs is the same as before it was added.

- Players that stand still or hide in a corner never finish.
- No level has a moment without a way out.
- 78 to 79 percent of waves pass the player on a beat. The aim was 80.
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
