# Musigame: notes for Claude

State: version 18, 31 December 2026. **Talk to Emre in Turkish.** Write code, comments, documents and commit messages in English.

## Before any work

```sh
git status -sb
git branch --show-current
git log -5 --oneline
```

- **Never push to `main` and never develop on it.** Emre's branch is `emre`. On any other branch keep the changes that are there and find the right place first.
- No push, pull request or merge unless Emre asks for it. Push with an explicit target, `git push origin emre:emre`, and never with force.
- Two people work here. Check the issues and the other person's recent work before touching shared files. Never delete or overwrite somebody else's changes. Say so when something could not be checked.
- The repository is public. Never commit private or commercial recordings or their maps, personal paths, save files, model weights, credentials or built packages.
- Make small commits, for example `fix(game): keep the way out during a strike`.
- Work in a folder that no cloud service syncs. iCloud once took the content of 1,300 files away, and the game no longer opened.

## What we build

A game for the course AI in Games, in Lua with LÖVE 11.5. It turns any recording into a bullet hell level. It has to be fun, and every decision of the AI has to be explainable.

**It works when** a player who hears a beat knows what is coming before looking. A new rock, pop, rap or instrumental recording must give a different fight through the same system. With the sound off the warnings must be enough.

Read [Game design](docs/GAME_DESIGN.md), [Architecture](docs/ARCHITECTURE.md) and [AI](docs/AI_SYSTEM.md). [History](docs/HISTORY.md) tells what was tried and why it was dropped. Do not bring those things back without a reason.

### Decisions to keep

- **It stays a bullet hell.** Change one thing per playtest. Earlier rounds failed because each one turned the whole game around.
- One main mode. Movement with WASD or arrows, Shift for slow flight. No dash, no parry, no old Survival mode.
- The world runs on `clock.lua`, never directly on `source:tell`, which moves in steps of 10 ms. After changes to motion or drawing run `love src/game --bench 10 orbit nova fullscreen`.
- Bullets move on the beat, the melody steers the patterns, scenes stay for about 25 seconds. The loud drums send the waves, and a phrase repeats exactly before one thing changes. At most two things speak at once: the drums and one lead. Where a scene is sung, that is the voice.
- Power comes from the music. Nobody has to take risks for it.
- The way out is never shown. Nothing chases the player all song long.
- What is drawn is what hits. White core, pink danger, amber warning, mint help. The screen stays quiet.
- The stars belong to the song, the three modes to the player. The first start is Relaxed, and most songs can be finished there.
- No special attack for a title, an artist, a path or a hash. The same song and mode always give the same level for the same personal factor (0.9 to 1.35, one each for Relaxed and Normal).
- Avoid over-engineering. New models are welcome if they make the play better.

## Run

`./musigame.sh`, `Musigame.bat` or `love src/game`. Run the source folder while developing, because old packages do not update themselves.

The self test is `love src/game --smoke`. It plays every bundled song with its own save folder and leaves pictures there.

## Where to start in the code

`level.lua` (which part, how hard), `tempo.lua` (curves of the song), `orchestra.lua` (scenes), `chamber.lua` (the room and its walls), `sheet.lua` and `voice.lua` (character and singing), `show.lua` and `phrase.lua` (patterns), `attacks.lua` (rests), `coach.lua` (what the AI changes and why), `runtime.lua` (simulation), `power.lua` (drops and damage), `machine_view.lua` and `machine_body.lua` (drawing), `balance.lua` (all numbers), `tour.lua` and `practice.lua` (what is around a run). The screens of the menu are in `src/game/front`. The modules named here without a folder are in `src/game/music_run`. `system.lua` is the only place for differences between Windows, macOS and Linux.

## Local data

The save folder holds Emre's records, maps and settings. The analyzer has a folder of its own. [Architecture](docs/ARCHITECTURE.md) lists both for each system. Never delete recordings, maps or caches.

Before heavy work run `df -h .` and keep 2 GiB free. Never run two heavy models at once.

## Checks before a commit

```sh
ls tests/*.lua | xargs -n 1 -P 5 lua
lua scripts/check_sync.lua src/game/assets/mr-*.json
git diff --check
love src/game --smoke
```

The Python tests run in the analyzer's environment, see [Testing](docs/TESTING.md). GitHub repeats everything on Windows, macOS and Linux and also checks the style with `luacheck` and `stylua`.

When a change must not touch the gameplay, compare all events, shots and bot runs before and after, not only the tests.

## Known gaps

- The Director was only tested with simulated players.
- The gamepad and the colors for color-blind eyes were tested by rules and simulation, never by a person.
- Sound and full analysis on Windows and Linux were never tried by hand.
- Nobody has played version 18 without knowing the project. Bots cannot tell whether it is fun.

[To do](docs/TODO.md) has the plan. These are proposals, and Emre's current request comes first.
