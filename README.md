# Musigame 8.0 · Rhythm Rework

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
| B | Browse 14 demos and linked local tracks. Move with arrows or click a card to preview 15 seconds. Enter or click the selected card to choose it |
| H / G / F | Popular tracks / cycle filter in library / toggle favorite |
| R in menu | Practice. Arrows seek, L changes loop length, I toggles safety, S toggles static speed. No records |
| F2 | Live rhythm inspector |
| J in menu | Loop a safe 30-second highlight. J during practice restarts it with fixed or synced bullet speed |
| Q during play | Rhythm shield in Classic mode |
| D | Cycle to the next track |
| M / C in menu | Preview the selected track / view credits |
| E during play | Activate Overdrive at full charge in Classic mode |
| M in AI Lab | Toggle Music Lab with live tempo, energy, frequency bands, speed and Director decisions |
| O / Choose song | Select local MP3, WAV or OGG audio |
| Drop audio in the menu | Load and analyze a song |
| Drop JSON after loading audio | Replace that song's chart |
| L / Difficulty | Cycle difficulty. A Normal or Hard win unlocks Expert |
| S / Settings | Toggle Space-only mode (K), adaptation (A), Director (D), effects (E), shake (S), music (V), rhythm cues (H) and other SFX (X) |
| WASD or arrows | Move at 625 world units/s in a 1600 × 900 arena |
| Shift | Focus at 45% speed |
| Space | Dash 187.5 units in 0.15 s, using the last heading when idle. Cooldown 1.2 s |
| F11 | Switch fullscreen. The arena scales to fit 16:9 |
| F1 | Toggle behaviour, FPS and density during play |
| Esc | Pause or resume. Focus loss also pauses music |
| R / M while paused | Restart / return to menu |
| R or Enter / Esc on results | Retry / return to menu |
| P / AI Lab | Explore steering without damage |
| Q in menu | Quit |

The default three-step training (T) teaches movement, clearing and reflection.
Space always dashes when ready. Within 180 ms of a beat it clears nearby shots,
and within 100 ms it reflects them. Fast tempos shorten both windows. A timed
dash recharges in 0.65 s. Overdrive starts automatically at full charge.

The local Believer, Thunderstruck and Şımarık mixes have custom timing maps.
Only exact SHA-256 matches use them. Other recordings use automatic analysis.
Load a track with H and Enter, then press J for the highlight (43, 20 or 39 s
respectively). Music files stay outside the package.

### Classic controls (S then K)

Press T to play eight lessons covering movement, rhythm, dash, shield,
reflection, pickups, Overdrive and a mini boss. Enter skips a step. Esc exits
to the selected run on first play or to the menu during replay.

Space is independent of the beat. Q within 130 ms clears active shots within
100 world units. Within 60 ms it reflects shots within 150 units at the boss
shield or at one other bullet per return. Lasers and delayed shots are immune.
Shield cooldown is 0.5 s on success and 1 s on a miss. A gold core appears
every 16 beats where space permits. Collect within four beats for 150 points,
15 energy and a combo boost.

H opens 17 local file slots. Choose with Enter or drop an audio file. O replaces
a link. Paths, favorites, recent choices and chart caches stay in the LÖVE save
directory. Commercial audio is not bundled. Imports of at least 60 seconds
include a boss. Genre presets weight transient bands. Beat and instrument
estimates can be imperfect, particularly with vocals and changing tempos.

The shrinking circle around the player predicts the next beat. Shots
follow local tempo and energy. Before energy scaling, 80, 100, 120, 150 and
180 BPM correspond to 0.65×, 0.85×, 1×, 1.3× and 1.6× speed. A change
settles to within 5% in 0.8 seconds. During the first fifth of each beat the speed multiplier is 2.2×
(2.8× on accents), easing to 0.8× halfway and 0.25× over the last 40%.
Combined speed is capped at 3×. Actual rests of at least 250 ms freeze shots.
They remain harmless for 150 ms after the music resumes.
The engine sound tracks sustained speed. Gates widen on
the pulse. Player speed, dash cooldowns and laser timing use song seconds.
Turn visual effects off to hide the extra rings, trails and spectrum.

### Scoring

During a boss fight Perfect Shield reflects shots toward the 100-point shield.
Each hit deals 5 damage up to 25 per shield use. Breaking it earns 2,500 points
and reduces future boss projectile counts by 25%. Survival wins the run.

Each cleared shot earns 25 points. Consecutive successful blocks
award 500, 1000 and 2500 points at streaks of 3, 5 and 10. The latter two
also add 10 and 25 charge. Missing the beat or taking damage resets the streak.

Grazes charge Overdrive by 3 points and successful blocks by 15. Hits
cost 20 charge. Press E at 100 to slow shots by 35% and double survival,
graze and shield points for four seconds. The music keeps its original speed.
Results report consecutive successful blocks and absolute timing error against
the closest marked beat for each shield attempt, including missed beats.


Five hits end a run. A hit grants 1.5 s of protection and resets combo.
Each second earns 100 points. Entering and leaving the 17 px danger margin without a hit earns
50 times the multiplier, once per projectile or beam. The multiplier grows
by 0.2 per graze up to 5x. Dash and damage immunity suppress grazes.
Finish for 200 points per remaining life. S means no hits, A one or two,
B three or four. Losses earn C at halfway or later and D before halfway.

Best scores are saved in the LÖVE save directory under `musigame/scores.json`,
keyed by audio content, chart and difficulty. Previous name-based scores
remain visible as legacy bests. Settings and achievements persist in
`preferences.json`. Finish without damage, block ten times in
one run or win on all three difficulties to earn the menu badges.
The result timeline marks hits in pink.

Count and speed multipliers are Easy 0.8/0.85, Normal 1.2/1.08, Hard 1.45/1.2 and Expert 1.65/1.3.
After 15 seconds adaptive mode gradually changes the next wave's count
by up to 20%. Zero hits in the previous 15 seconds raises density, one
returns it to baseline and two or more reduce it. Settings can disable it.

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

## Music and charts

See [recording credits and licenses](src/game/CREDITS.md) for the six new demos.

The default demo uses Edvard Grieg's *In the Hall of the Mountain King*,
performed by the Czech National Symphony Orchestra. The
[Musopen recording on Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Musopen_-_In_the_Hall_Of_The_Mountain_King.ogg)
is marked public domain. The chart follows the accelerando with 324
beat marks, including the irregular ending. Boss attacks snap to these marks.
The two other classical recordings are marked public domain on Wikimedia Commons.
* [Turkish March](https://commons.wikimedia.org/wiki/File:Mozart-Marsz_turecki-(Romuald_Greiss).ogg) by Wolfgang Amadeus Mozart, performed by Romuald Greiss.
* [Can Can](https://commons.wikimedia.org/wiki/File:Offenbach_-_Orpheus_in_the_Underworld_-_Overture,_Can_Can_section.ogg) by Jacques Offenbach, recorded by Musopen.

[Cipher](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1100844) and [The Complex](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1300025)
by Kevin MacLeod (incompetech.com) are licensed under
[Creative Commons Attribution 4.0](https://creativecommons.org/licenses/by/4.0/).
Both were converted to OGG Vorbis with a one-second fade and trimmed tails.
Fourteen electronic cues were generated with OpenAI Sound and edited for play.
Their pitch and gain follow shot speed.

Nova Protocol is a 90-second edit of the two original demo recordings.
The original effects use excerpts from the same material.
The three earlier demos have a 120 BPM grid. Nova teaches the core patterns before
the boss takes over the last 35 seconds. Survive through the intro (55 s),
spirals (60 s), predictive pursuit and lasers (70 s), combined attacks
(80 s) and core breakup (88 s). The rotating core is decorative. Only
projectiles and active laser beams deal damage.

Use D to cycle demos. For custom audio, use the native picker (macOS
dialog, Windows PowerShell or Linux Zenity) or drop a file on the menu.
A worker thread decodes and analyzes audio locally. Esc dismisses loading.
Limits are 64 MiB, 10 minutes and 60 million decoded channel samples.

The analyzer uses 10 ms RMS windows, low and high frequency filters,
positive changes in three frequency bands and onset autocorrelation
(60–180 BPM). Eight-second windows update every two seconds. Uncertain tempo estimates use energy for speed and detected attacks
as timing cues. Bass favours bursts and rings, bright passages favour
rain, and regular pulses add walls and alignment. The generator penalizes
recent repetitions. Tempo and beat marks are estimates.

### Utility AI and the boss

The optional Director samples movement over a rolling 15-second window.
Before a warning, it scores candidate waves using music fit (45%),
a response to player behaviour (35%) and variety (20%). Edge camping
favours walls, staying central favours rings and sustained directional
movement favours pursuit. Recent damage favours slower recovery waves.
The Director also looks ahead at tempo, bass and energy. Gates widen after repeated hits.
F1 shows the selected action, utility score and player movement statistics.
Density adaptation remains independent. Hand-authored charts keep their
patterns unless they opt into the Director. Boss waves are fixed.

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

Alternatively wrap the array in an object with an `events` field.
Optional metadata includes `bpm`, sorted `beats` in seconds, `director`
and `boss` booleans. Explicit beats enable rhythmic shields. BPM alone sets cruising speed. Optional sorted arrays `tempos` and `sections` describe local changes. Each entry has a `time` in seconds and either a `bpm` (0 for energy only) or a `kind` (intro, build, drop, breakdown or finale). Boss mode requires at least 35 seconds and replaces events
starting in the final 35 seconds. See [Nova Protocol](src/game/assets/nova.json).

Built-in tracks and rhythmic imports schedule waves every 2, 4 or 8 beats.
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

## Checks

From the repository root run each file in its own Lua process.

```sh
lua tests/regression.lua
lua tests/enemy_movement.lua
lua tests/steering.lua
lua tests/music.lua
lua tests/arena.lua
lua tests/playback.lua
lua tests/rhythm.lua
lua tests/overdrive.lua
lua tests/rush.lua
lua tests/pulse.lua
lua tests/tutorial.lua
lua tests/concert.lua
```

For a manual check, try all 14 demos, dodge using Shift and Space, pause,
resume, retry, switch difficulty and inspect different agents in AI Lab.
