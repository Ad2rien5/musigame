# Testing

[GitHub runs all of this](../.github/workflows/checks.yml) for every push, on Windows, macOS and Linux.

| Check | Command | Shows |
| --- | --- | --- |
| Rules | `for test in tests/*.lua; do lua "$test" \|\| break; done` | Patterns, contact, fairness, modes, drops, checkpoints, bundled songs |
| Analysis | `python -m unittest discover -s tests -p 'test_*.py'` in the analyzer's environment | Features and training on made-up sound |
| Real game | `love src/game --smoke` | Opens every bundled song and an unknown file, looks at all scenes, plays one to the result, exits with 0 or 1. Uses its own save folder |
| Timing | `lua scripts/check_sync.lua src/game/assets/risk17.json src/game/assets/mr-*.json` | Every strike is announced and lands on a sound |
| Style | `luacheck src/game` and `stylua --check` with the list in the workflow | |

Lua 5.4 or newer is needed for the first and the fourth line. `lua scripts/simulate.lua <map>` prints what every simulated player reaches on one song.

## Version 18 on 32 local songs

One delayed, human-like bot per song and mode, with the usual six lives:

| Mode | Songs finished |
| --- | ---: |
| Relaxed | 32 of 32 |
| Normal | 22 of 32 |
| Hell | 11 of 32 |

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
