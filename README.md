# Musigame

A bullet hell that every song writes for itself. Open a recording and it becomes a fight against one machine: the drums send the shots, the melody steers the patterns, and when the song opens up, you strike back.

![Checks](https://github.com/Ad2rien5/musigame/actions/workflows/checks.yml/badge.svg?branch=emre)

## Play

1. **Get the game.** On GitHub choose this branch, then **Code > Download ZIP**, and unpack it. With Git: `git clone -b emre https://github.com/Ad2rien5/musigame.git`
2. **Install [LÖVE 11.5](https://love2d.org)** for your system. It is free and small.
3. **Start it.**

| System | Start |
| --- | --- |
| Windows | Double-click `Musigame.bat` |
| macOS | Run `./musigame.sh` in Terminal, or `/Applications/love.app/Contents/MacOS/love src/game` |
| Linux | Run `./musigame.sh`, or `love src/game` |

On Windows you can skip the installation: every successful run of [Musigame checks](https://github.com/Ad2rien5/musigame/actions/workflows/checks.yml?query=branch%3Aemre) carries a ready folder called `Musigame-18-Windows`. Downloading it needs a GitHub account. Unpack it and start `Musigame.exe`.

Fourteen songs are included, with everything the game needs to know about them. **Enter** starts the selected one, **B** opens the tour through all of them.

## Rules

Pink hurts, amber warns, mint is on your side. You have six lives, the small ring around your ship. The larger ring is your power.

- Fly through the gaps. The loud drums send the waves, and a pattern repeats its phrase, so you can learn it. The melody swings the ways through left and right. Where somebody sings, the machine sings along, and a breath is a gap.
- Watch the eye. The machine learns which way you flee and reaches there with an amber claw. Go another way, and a wrong guess gives you power.
- The music fills the ring around your ship, beat by beat. Just dodge: a hit only pauses it. A shot that passes close is a small bonus.
- A full ring is yours. Press **Space** to strike the machine. When the outer ring closes on yours, it is the beat, and the strike hits twice as hard.
- Or keep it: a full ring takes one hit for you, and at a drop it hits twice as hard by itself.
- Three stars wait in every song and mode: finish it, break the machine, take at most two hits.

Do you hear the beat later than you see it, as with many Bluetooth headphones? Open the settings with **S**, choose **Sound delay** and move the light until it blinks with the click. The settings also have softer flashes and colors for red-green color blindness.

| Key | Action |
| --- | --- |
| WASD or arrows | Move |
| Space | Strike, when your ring is full |
| Shift | Hold to move slowly |
| Enter | Play, or resume from the last checkpoint after losing a long song |
| Esc / R | Pause or back / start again |
| L | Mode: Relaxed, Normal or Hell |
| B / H / O | Tour / all songs / open a song |
| T / S | Tutorial / settings |
| 1 / 2 / 3 / 4 | While playing: AI Director / beats / layers / timing |
| Ctrl+Enter | Fullscreen |
| P | After a run: practice the part that hit you most. Q and E change its speed |
| P / C / Q | AI Lab / credits / quit, in the menu |

The menus work with the arrows, the mouse or a **gamepad**: left stick to fly and to choose, A to confirm and to strike, a shoulder button to fly slowly, B to go back, Start to pause.

## The tour

The bundled songs form a tour of four cities. Each one is about one idea: learn the pattern, strike on the beat, fool the machine, save it for the drop. Its last song is the boss and asks you to show it. Nothing is locked, and your own songs collect the same nine stars.

## Your own songs

Press **O**, or drop an MP3, WAV or OGG on the menu (up to 10 minutes and 64 MB). It becomes a level right away, on every system. Songs stay on your computer.

That first level comes from a quick estimate of the drums and the loudness. For levels that follow the real drums, bass, voice and notes, install the **full analysis** once. It needs Python 3.11 or 3.12 and about 6 GB of free space:

```sh
python scripts/setup_analyzer.py
```

Use `python3.11` on macOS and Linux, and `py -3.11` on Windows. After that the game analyses a new song in the background while you play the quick version. This takes a few minutes. Open the song again and the full map is used.

## For developers

| Read | For |
| --- | --- |
| [Guide](docs/MUSIC_RUN.md) | How a song becomes a level, all settings and all scripts |
| [Architecture](docs/ARCHITECTURE.md) | Modules and data flow |
| [Game design](docs/GAME_DESIGN.md) | Goals, patterns, modes, scoring |
| [AI](docs/AI_SYSTEM.md) | What is AI here, and what is not |
| [Audio analysis](docs/AUDIO_ANALYSIS.md) | From sound to features |
| [Testing](docs/TESTING.md) | Checks and measurements |
| [Contributing](CONTRIBUTING.md) | How we work together |
| [To do](docs/TODO.md), [changes](CHANGELOG.md), [history](docs/HISTORY.md) | Plans and the past |

The included recordings are public domain or Creative Commons. See the [credits](src/game/CREDITS.md). The steering lab (**P** in the menu) shows seek, flee, arrive, wander, pursuit, evade, obstacle avoidance and flocking on their own. Q and E change the behaviour, V shows the vectors.
