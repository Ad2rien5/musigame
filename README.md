# musigame
Little game who generate a bullet hell out of a given chosen song

## Run the prototype

Requires LÖVE 11.5. Run commands from the repository root; `src/game` is
the game root. The current prototype supports movement, enemies, health,
collisions and game over. Song selection and audio analysis are not implemented;
the architecture below describes the planned project.

### macOS

```sh
/Applications/love.app/Contents/MacOS/love src/game
```

If `love` is on your PATH, `love src/game` also works.

### Windows

With LÖVE installed in its default Program Files location, run `Musigame.bat`
from the repository root, or run this command in Command Prompt:

```bat
"%programfiles%\LOVE\love.exe" src\game
```

The Windows instructions have not been tested on Windows.

### Controls

- Arrow keys: move.
- 1: straight, 2: seek, 3: flee, 4: arrive. Changes all enemies immediately;
  the active behaviour is shown below the health bar. Restart defaults to straight.
- Avoid green enemies. After taking damage, the player turns blue and is
  invulnerable for three seconds.
- On game over, click `Recommencer` to restart or `Quitter` to exit.

### Regression checks

From the repository root, with Lua installed:

```sh
lua tests/regression.lua
lua tests/enemy_movement.lua
lua tests/steering.lua
```

These checks cover player movement, health bar values, damage cooldown and
game-over/restart logic using LÖVE API stubs. They do not replace a visual
playtest in LÖVE.

## AI movement interface

Movement functions are registered in `src/game/ai/move_table.lua` and called as
`move(enemy, context)`. Return two velocity components, `vx, vy`, in pixels per
second. The enemy applies its speed limit and integrates position with `dt`;
behaviours must not multiply their returned velocity by `dt`.

The context contains:

- `dt`: elapsed seconds for the update.
- `screen_x`, `screen_y`: arena dimensions.
- `player`: `x`, `y`, and `radius`.
- `enemies`: all enemies, including the current enemy. Exclude the current enemy
  by identity when computing neighbour interactions.

Treat the enemy and context as read-only. The manager computes all velocities
before applying any movement, so every behaviour sees the same pre-update
positions and velocities. Add a module and register its function in the movement
table to introduce another behaviour; `manager.movement` selects it.

`straight` moves down-right at the configured maximum speed immediately. It
replaces the old per-frame acceleration, making its displacement independent of
frame rate. Speed limiting and screen wrapping remain in the enemy entity.
Future steering behaviours need their own time-step checks; this does not make
collision detection continuous or remove frame dependence from spawn timers.

### Implemented steering behaviours

- `seek`: moves toward the player's current position at maximum speed, stopping
  at the target rather than overshooting it within one update.
- `flee`: moves away from the player at maximum speed. When positions coincide,
  escapes to the right because no unique away direction exists.
- `arrive`: moves toward the player and slows proportionally to distance within
  160 pixels. Stops at exact overlap and caps each step to avoid overshoot.
  The slowdown is integrated per update; the tested one-second approach differs
  by less than one pixel between 30, 60 and 144 FPS.

These behaviours use direct screen-space distances to the player. Screen-edge
wrapping is unchanged; they do not choose a shortest path across wrapped edges.
This implements part of issue #13; the remaining behaviours are still planned.

## Pattern
| Movements | Usage | Music pattern |  
| :-- | :-- | :-- |  
| Seek | A group of bullet group-up toward a specific position | Beat |  
| Flee | Enemies flee the player | Énergie élevée |  
| Arrive | Enemies slow down while approching a position | Beat or transition |  
| Wander | Ennemies have impredictible movements | Spectral Flux |  
| Pursuit | Bullets follow the player | Mediums |  
| Evade | Ennemies avoid other enemies | High |  
| Obstacle | Avoidance	Ennemis évitant des obstacles | Énergie |  
| Separation | Bullets separate themselves | high |  
| Alignment | Bullets follow the same path | regular rythme |  
| Cohesion | Bullets group up | Basses |  
| Explode | explosion of bullet | Pic d'énergie / beat |  

## Structure
### Audio analyser
```
audio_analyzer/
│
├── main.py
│
├── audio/
│   ├── loader.py
│   └── preprocessing.py
│
├── features/
│   ├── energy.py
│   ├── frequency.py
│   ├── tempo.py
│   └── spectral.py
│
├── events/
│   ├── event_detector.py
│   └── event_generator.py
│
└── exporter/
    └── json_exporter.py
```  

### Game Structure
```
game/
│
├── main.lua
│
├── states/
│   ├── menu.lua
│   ├── loading.lua
│   └── gameplay.lua
│
├── audio/
│   ├── music_manager.lua
│   └── event_manager.lua
│
├── entities/
│   ├── player.lua
│   ├── enemy.lua
│   └── bullet.lua
│
├── ai/
│   ├── seek.lua
│   ├── flee.lua
│   ├── arrive.lua
│   ├── wander.lua
│   ├── pursuit.lua
│   ├── evade.lua
│   ├── obstacle_avoidance.lua
│   ├── separation.lua
│   ├── alignment.lua
│   ├── cohesion.lua
│   └── explode.lua
│
├── patterns/
│   ├── bass_explosion.lua
│   ├── spiral_pursuit.lua
│   ├── cohesion_separation.lua
│   ├── wander_rain.lua
│   └── alignment_formation.lua
│
├── systems/
│   ├── collision_system.lua
│   ├── spawn_system.lua
│   └── difficulty_manager.lua
│
├── utils/
│   ├── vector.lua
│   └── json.lua
│
└── assets/
```  

### Data Format
temps : float  
type : string  
intensity : float  
parameters : dict{
    bullet_count : int,
    speed : int
}


**Exemple :**
```json
{
  "time": 12.5,
  "type": "bass_explosion",
  "intensity": 0.85,
  "parameters": {
    "bullet_count": 24,
    "speed": 180
  }
}
```