# Musigame

Survive the song. Dodge green enemies with the arrow keys until the track
ends. The pink player turns blue for three seconds after a hit. In music
mode five hits end the run.

## Run

Install LÖVE 11.5. From the repository root on macOS run
`/Applications/love.app/Contents/MacOS/love src/game`.
On Windows run `Musigame.bat` from the repository root with LÖVE installed
in Program Files. With LÖVE on PATH use `love src/game`.
Windows and Linux have not been tested.

| Input | Action |
| --- | --- |
| Enter / Play track | Play the selected song or replay after winning or losing |
| O / Choose song | Select local MP3, WAV or OGG audio |
| Drop audio in the menu | Load and analyze a song |
| Drop JSON after loading audio | Replace the generated chart for this song |
| D | Restore the bundled demo |
| P / Practice | Play the original endless prototype |
| 1–4 in practice | Straight, seek, flee, arrive |
| Esc | Stop and return to menu |
| Q in menu | Quit |

The native chooser uses macOS's file dialog, Windows PowerShell or Linux
Zenity. If unavailable, drag the file into the menu. Analysis is synchronous
and may pause the menu. Files are read locally. Limits are 64 MiB, 10 minutes
and 60 million decoded channel samples. Use standard mono or stereo tracks.

## Music and AI

The bundled 32-second original track **Neon Transit** has a hand-authored
chart with 16 two-second waves. To compare it with automatic analysis,
drop `src/game/assets/demo.ogg` into the menu. Press D to restore the
hand-authored version. Each wave replaces the previous enemies. The playback
position drives events and the progress bar. Movement uses elapsed frame time.

Custom audio uses a Lua analyzer. It measures RMS energy and sample changes
in 50 ms windows. Peaks above the recent average trigger waves at least
1.5 seconds apart, with a fallback after four seconds of sustained sound.
Intensity scales speed, count and the background flash. This is a simple
onset heuristic, not a BPM or frequency-band detector.

| Signal or demo cue | Behaviour |
| --- | --- |
| Very high energy | Explode in a ring |
| Bright transients | Wander along changing headings |
| Elevated energy | Seek the player's current position |
| Softer attack | Pursuit predicts the player's position |
| Sustained quieter passage | Arrive slows within 160 pixels |
| Demo / external chart | Straight moves down-right, flee moves away from the player |
| Demo / external chart | Evade avoids a nearby enemy's predicted position |
| Demo / external chart | Separation spreads neighbours, cohesion gathers them, alignment matches headings |
| Demo / external chart | Obstacle avoidance steers around two marked circles affecting enemies only |

### External analyzer contract

An external analyzer, including a future Python tool, can export a nonempty
JSON array in ascending time order. See [the demo chart](src/game/assets/demo.json).

```json
[
  {"time": 0, "type": "seek", "intensity": 0.6, "parameters": {"bullet_count": 8, "speed": 150}},
  {"time": 4, "type": "explode", "intensity": 0.9, "parameters": {"bullet_count": 24, "speed": 220}}
]
```

Time is seconds from the start through the song duration. Intensity is 0–1,
count is an integer from 1–64 and speed is 1–600 pixels per second.
Use lowercase names from the table, replacing spaces with underscores.
`bass_explosion` is accepted as an alias for `explode`.
Events at the same time run in file order. The last wave remains active.

### Code map

- `src/game/main.lua` controls menu, music, practice and result states.
- `audio/` loads tracks, generates charts and dispatches timed waves.
- `ai/move_table.lua` registers behaviours. Each `move(enemy, context)`
  returns velocity in pixels per second. Read-only context includes elapsed
  time, dt, screen dimensions, player position and velocity, enemies and obstacles.
- `entities/` computes all velocities before applying movement, speed limits,
  screen wrapping and collision checks. Steering uses direct screen distances.
- `front/` draws menus, health and practice game over.
- `vendor/json.lua` is [rxi/json.lua v0.1.2](https://github.com/rxi/json.lua/tree/v0.1.2)
  with its MIT notice included.

## Checks

From the repository root run each file in its own Lua process.

```sh
lua tests/regression.lua
lua tests/enemy_movement.lua
lua tests/steering.lua
lua tests/music.lua
lua tests/playback.lua
```

These tests use simulated input and playback. In LÖVE, check the demo,
a dropped song, replay after both outcomes and the practice controls.
