# Architecture

One rule holds everything together: the sound card owns the time. The simulation, the picture and the forecasts all ask the same functions where a shot is at a given moment of the song.

```mermaid
flowchart LR
    Song[Audio file] --> Quick[Quick estimate in Lua]
    Song --> Full[Optional: Demucs, Beat This! and Basic Pitch in Python]
    Quick --> Map[Song map, 25 values per second]
    Full --> Map
    Map --> Level[level: which part, how hard]
    Level --> Orchestra[orchestra: bars and scenes]
    Orchestra --> Show[show: patterns, shots, strikes]
    Show --> Events[List of events]
    Clock[Position in the song] --> Runtime
    Events --> Runtime[runtime: 120 steps per second]
    Input[Keys] --> Runtime
    Runtime --> View[view and sound]
```

## Modules

All paths are below `src/game`. Modules of the current game live in `music_run`.

| Module | Job |
| --- | --- |
| `main.lua`, `front/`, `profile.lua`, `library.lua` | Window, menus, settings, song lists |
| `front/home.lua`, `songs.lua`, `map.lua`, `settings.lua` | The four screens of the menu. Each draws itself and turns keys and clicks into the name of an action for `main.lua` |
| `front/face.lua`, `making.lua` | What they share: a song's machine, stars and modes. The screen while a new song is prepared |
| `front/pad.lua`, `comfort.lua` | A gamepad as keys and a stick. Softer flashes and the shader for color-blind eyes |
| `front/sync.lua` | The setting for sound that arrives late |
| `system.lua` | The only file that knows Windows, macOS and Linux: file names, folders and commands |
| `audio/tracks.lua`, `audio/analyze.lua` | Decode a file and make the quick estimate, in a thread |
| `controller.lua`, `worker.lua` | Choose the best map, run the optional analysis in the background, count in, play, pause, retry |
| `timeline.lua` | Check and attach a better beat grid and the notes of the melody instruments |
| `level.lua` | Difficulty, the part of the song that is played, its phases |
| `tempo.lua` | Curves for the whole song: silence, heat, the clock that steps on beats, the way of the melody |
| `orchestra.lua` | Cut the song into bars and scenes, mark the drops, slow everything down before a chorus |
| `chamber.lua` | The room of every moment: its size and shape, when the walls move, what is inside |
| `groove.lua`, `signature.lua` | The repeating drum pattern and the figure of the melody |
| `sheet.lua`, `voice.lua` | The character of a song, who leads in a scene, and the syllables, held notes and breaths of its voice |
| `phrase.lua` | Find the phrase of an attack: the places of the bar that send waves and the way through that swings with the melody |
| `show.lua` | Give every scene an idea, let it speak its phrase, and write the guesses of the machine, beams, strikes and the notes of the drop |
| `themes.lua`, `composer.lua`, `designer.lua` | The language of a song's own attacks, the search that writes them and its thread |
| `pilot.lua`, `fair.lua` | Simulated players and the proof of a way out, for the search, tests and training |
| `attacks.lua`, `route.lua` | The three rests with a composed way out: gates, cover, spotlight |
| `steps.lua` | Refuse a strike that would leave no way out |
| `runtime.lua`, `machines.lua`, `impact.lua`, `shots.lua` | Move, collide, count close shots |
| `power.lua`, `score.lua`, `memory.lua`, `report.lua` | The gauge and the strike, points and stars, checkpoints, the sentence on the result screen |
| `view.lua`, `machine_view.lua`, `machine_body.lua`, `machine_frame.lua`, `stage.lua` | Draw the run. None of them changes it |
| `director.lua`, `habits.lua` | Watch the player, in a run and across runs, and fit the next song |
| `mind.lua` | Learn which way the player flees, bet on it and judge the bet |
| `coach.lua`, `risk.lua` | Choose how a scene answers the player and why, see [AI](AI_SYSTEM.md) |
| `clock.lua` | The time of the world: even steps that lean toward the sound |
| `tour.lua`, `campaign.lua`, `caster.lua` | Cities, tasks and the next stop. Cards of songs, and a thread that finds the machine of an analysed song for the menu |
| `practice.lua` | Repeat the bars with the most hits |
| `guide.lua` | The tutorial: five lessons that repeat a few bars of a bundled song until the player did what they are about |
| `smoke.lua` | The self test, `love src/game --smoke` |

`arena.lua` and the folders `ai`, `gameplay` and `entities` hold the first game mode and the steering lab. See [history](HISTORY.md).

## Rules worth keeping

- `warningTime` is when an attack is shown, `launchTime` when it starts to move and `impactTime` the moment in the music it belongs to. All are seconds from the start of the song.
- Shots are straight rays on `flowClock`, a clock that jumps on every beat. Position = start + direction × speed × clock. Drawing, contact and forecasts share this formula.
- The same song, mode and version always give the same plan. Nothing reads the title, the artist or the file name. The Director may play a scene of it calmer or fuller, on copies, and only `coach.lua` does that. When a guess of the machine comes is part of the plan, where it goes depends on the player.
- `controller.lua` runs the game `delay` milliseconds behind the sound. Everything that is seen or hit follows the game, only the filter before a drop follows the sound.
- Only the main thread makes sound sources. Workers send progress numbers and one result.
- A map never changes during a run. A better one is used the next time the song is opened.
- Only `chamber.lua` knows where the walls are. The ship, the simulated players, the guesses, the proof of a way out and the drawing all ask it.
- Constants for balancing are in `balance.lua`.

## Files on the player's computer

| System | Save folder | Optional analyzer |
| --- | --- | --- |
| Windows | `%APPDATA%\LOVE\musigame` | `%LOCALAPPDATA%\MusigameAnalyzer` |
| macOS | `~/Library/Application Support/LOVE/musigame` | `~/Library/Application Support/MusigameAnalyzer` |
| Linux | `~/.local/share/love/musigame` | `~/.local/share/MusigameAnalyzer` |

The ready Windows package saves in `%APPDATA%\musigame`. Maps are stored as `mr-<sha256 of the audio>-htdemucs-1.json`, beats as `v3-beat-<sha256>.json`, notes in the map or as `v3-notes-<sha256>.json`. Bundled songs keep all in one file below `src/game/assets`.
