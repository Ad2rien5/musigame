# Musigame

Dodge neon waves until the music ends. The bright centre of the mint player
is its hitbox (6 px). Pink objects and lit laser beams hurt. Amber previews
show incoming attacks. Mint brackets indicate openings.

## Play

Use LÖVE 11.5. From the repository root, run `love src/game` or, on macOS,
`/Applications/love.app/Contents/MacOS/love src/game`. On Windows use
`Musigame.bat` with LÖVE installed under Program Files. Only macOS has been tested.

| Input | Action |
| --- | --- |
| Enter / Play track | Play the selected track |
| D | Switch between the 64 s Orbit Shift and 32 s Neon Transit demos |
| O / Choose song | Select local MP3, WAV or OGG audio |
| Drop audio in the menu | Load and analyze a song |
| Drop JSON after loading audio | Replace that song's chart |
| L / Difficulty | Cycle Normal, Hard, Easy |
| S / Settings | Toggle adaptation (A), effects (E), shake (S) or cycle volume (V) |
| WASD or arrows | Move at 500 px/s |
| Shift | Focus at 45% speed |
| Space | Dash 150 px in 0.15 s, using the last heading when idle. Cooldown 1.5 s |
| F1 | Toggle behaviour, FPS and density during play |
| Esc | Pause or resume. Focus loss also pauses music |
| R / M while paused | Restart / return to menu |
| R or Enter / Esc on results | Retry / return to menu |
| P / AI Lab | Explore steering without damage |
| Q in menu | Quit |

### Scoring

Five hits end a run. A hit grants 1.5 s of protection and resets combo.
Each second earns 100 points. Passing within 17 px of collision earns
50 times the multiplier, once per projectile or beam. The multiplier grows
by 0.2 per graze up to 5x. Dash and damage immunity suppress grazes.
Finish for 200 points per remaining life. S means no hits, A one or two,
B three or four. Losses earn C at halfway or later and D before halfway.

Best scores are saved in the LÖVE save directory under `musigame/scores.json`,
keyed by track name, duration and difficulty. Custom charts for the same
track share the record. Settings last for the current session.

Easy scales count and speed by 0.75 and 0.82. Hard uses 1.2 and 1.15.
After 15 seconds adaptive mode gradually changes the next wave's count
by up to 20%. Zero hits in the previous 15 seconds raises density, one
returns it to baseline and two or more reduce it. Settings can disable it.

### AI Lab

Use Q/E to cycle all behaviours, 1–9 for shortcuts, brackets for count
(1–150), minus/equals for speed, V for vectors, B for relevant ranges,
P to freeze, T for quarter speed, R to reset and Esc for menu.
Agents wrap in the lab. In music mode they leave the arena permanently.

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

## Music and charts

Orbit Shift teaches movement, then adds rain, pursuit, spirals, group
steering and overlapping attacks. Both original demos use hand-authored
charts. Use D to select the shorter demo or return from a custom song.

The native chooser uses macOS's file dialog, Windows PowerShell or Linux
Zenity. If unavailable, drag a file into the menu. Local synchronous analysis
may pause the menu. Limits are 64 MiB, 10 minutes and 60 million decoded
channel samples. Use standard mono or stereo tracks.

Custom songs use 50 ms RMS windows, sample changes and peaks above the
recent average. Strong peaks trigger bursts, bright attacks trigger wander,
medium energy triggers seek, softer attacks trigger pursuit and quieter
passages trigger arrive. The 1.5 s minimum spacing and four-second fallback
during sustained audio control density. This heuristic does not estimate BPM.

### External analyzer contract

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

Optional fields:

- `pattern` selects ai, burst, spiral, laser, rain, wall, crossfire or ring.
  Explicit patterns override steering. Default is ai except explode uses burst.
- `duration` is 0.1–30 s (default 4). Laser exposure is capped at 0.4 s.
- `warning` is 0–5 s (default 0.6), clipped to track start.
- `direction` sets the initial radial angle in radians.

Waves coexist until expiration. The song clock drives simulation with
substeps no longer than 1/120 s. [rxi/json.lua v0.1.2](https://github.com/rxi/json.lua/tree/v0.1.2)
is vendored with its MIT notice.

## Checks

From the repository root run each file in its own Lua process.

```sh
lua tests/regression.lua
lua tests/enemy_movement.lua
lua tests/steering.lua
lua tests/music.lua
lua tests/arena.lua
lua tests/playback.lua
```

For a manual check, try both demos, dodge using Shift and Space, pause,
resume, retry, switch difficulty and inspect different agents in AI Lab.
