# Musigame 17.0 · Music-driven bullet hell

Press **Enter** to play Orbit Shift or **H** to choose a local track. Press **B** for the 14-stage Campaign. Each track gets a continuous level of up to five minutes. Steer the white core through the gaps between pink shots. An amber line warns you where the boss will fire. See [controls and macOS setup](docs/MUSIC_RUN.md).

You have six lives. Amber mines stay harmless until they open on the beat. Five difficulty ratings describe the overall challenge. Pressure rises and falls with musical phases. Read the amber warnings, move out of marked targets and skim pink shots to build a combo. The Director learns where you stay and how you escape.

## Play

Run with LÖVE 11.5 from the repository root using `love src/game`. On macOS use `/Applications/love.app/Contents/MacOS/love src/game`. On Windows use `Musigame.bat` with LÖVE installed under Program Files. A packaged .love file opens directly in LÖVE.

| Input | Action |
| --- | --- |
| Enter or N | Play the selected track |
| 1 / 2 / 3 / 4 | Director / rhythm / layers / live timing and pressure |
| T | Rehearse openings and shots in a 25-second movement tutorial |
| WASD or arrows | Move |
| Shift (hold) | Move slowly |
| B / H / O | Campaign / My music / open local MP3, WAV or OGG |
| G / F / M | Filter library / favorite / preview |
| D / S | Cycle demos / settings |
| R | Restart the current run |
| Enter after losing a long run | Resume at the latest checkpoint |
| Esc / Ctrl+Enter | Pause or back / toggle fullscreen |
| P / C / Q in menu | AI Lab / credits / quit |

H lists playable local files. Use O to add audio. Press 1 during play to inspect attack decisions and the estimated bot hit probability. See [training and local imports](docs/MUSIC_RUN.md#local-training). Drag audio onto the menu to analyze it. Use [the batch lab](docs/MUSIC_RUN.md#batch-lab) to benchmark a local collection. Local paths, scores and caches live in the LÖVE save directory. Imports are limited to 64 MiB, 10 minutes and 60 million decoded channel samples. The 14 bundled recordings use the same analyzer as imports. [Recording credits](src/game/CREDITS.md).

## Development

[Architecture](docs/ARCHITECTURE.md) · [Game design](docs/GAME_DESIGN.md) · [AI](docs/AI_SYSTEM.md) · [Analysis](docs/AUDIO_ANALYSIS.md) · [Testing](docs/TESTING.md) · [Contributing](CONTRIBUTING.md) · [Changes](CHANGELOG.md)

### AI Lab

Use Q/E to cycle all behaviours, 1–9 for shortcuts, brackets for count
(1–150), minus/equals for speed, V for vectors, B for relevant ranges,
P to freeze, T for quarter speed, R to reset and Esc for menu.
Press I to inspect the Director's response to movement and watch a
35-second boss state preview. Agents wrap in the lab. In music mode they leave the arena permanently.

| Steering | Rule |
| --- | --- |
| straight | Constant diagonal velocity |
| seek / flee | Move toward / away from the player |
| arrive | Slow down within 160 pixels |
| wander | Vary heading smoothly over time |
| pursuit | Intercept the predicted player position |
| evade | Avoid a nearby enemy's predicted path |
| obstacle_avoidance | Steer around marked circles toward the player |
| separation / alignment / cohesion | Repel neighbours / match headings / approach their centre |
| explode | Travel radially from a shared origin |

Each behaviour returns velocity in pixels per second. The manager computes
all velocities from the same world state before moving a group.

### Legacy Survival analyzer contract

The simulation below remains available for regression tests using `love src/game --legacy` and V. The Play button uses the [current chart and runtime](docs/MUSIC_RUN.md).

Export a nonempty JSON array sorted by time, as in [Orbit Shift](src/game/assets/orbit.json).
The minimal format remains supported.

```json
[
  {"time": 0, "type": "seek", "intensity": 0.6, "parameters": {"bullet_count": 8, "speed": 150}},
  {"time": 3, "type": "explode", "pattern": "burst", "duration": 4, "warning": 0.6, "direction": 1.57, "intensity": 0.9, "parameters": {"bullet_count": 24, "speed": 220}}
]
```

Time is seconds from track start through duration. Use a steering name
from the table, or `bass_explosion` as an alias for `explode`. Intensity
is 0–1, count is 1–64 and speed is 1–600 px/s before difficulty scaling.

Alternatively wrap the array in an object with an `events` field.
Optional metadata includes `bpm`, sorted `beats` in seconds, `director`
and `boss` booleans. Explicit beats enable timed dashes. Imported charts disable Director overrides. BPM alone sets cruising speed. Optional sorted arrays `tempos` and `sections` describe local changes. Each entry has a `time` in seconds and either a `bpm` (0 for energy only) or a `kind` (intro, build, drop, breakdown or finale). Boss mode requires at least 35 seconds and replaces events
starting in the final 35 seconds. See [Nova Protocol](src/game/assets/nova.json).

Built-in and automatically analyzed tracks use section-dependent spacing.
External charts retain their authored times unless they opt in with `sync: true`
and at least four beats. Optional `accents` contains one object per beat with
`strength` from 0 to 1 and `band` set to bass, mid or high.

Optional event fields

- `pattern` selects ai, burst, spiral, laser, rain, wall, gate, tunnel, crossfire or ring.
  Explicit patterns override steering. Default is ai except explode uses burst.
- `duration` is 0.1–30 s (default 4). Laser exposure is capped at 0.4 s.
- `warning` is 0–5 s (default 0.6), clipped to track start.
- `direction` sets the initial radial angle in radians.

Waves coexist until expiration. The song clock drives simulation with
substeps no longer than 1/240 s. [rxi/json.lua v0.1.2](https://github.com/rxi/json.lua/tree/v0.1.2)
is vendored with its MIT notice.
