# Guide

How a song becomes a level, what the settings do and how to use the scripts. For the first start see the [README](../README.md).

## A run

A countdown of three beats leads into the part of the song the game has chosen. Songs up to a minute play in full. Longer ones play one continuous part, between one and five minutes long, that opens low, peaks late and comes down. The number of stars comes from tempo, drums, onsets and cymbals.

A new song starts after 1.5 seconds at the latest. If its full analysis is still running, the run uses the quick estimate and says so. A run never changes its map. Open the song again to use the better one.

| Key while playing | Shows |
| --- | --- |
| 1 | What the Director sees in your movement |
| 2 | Coming calls and strikes, tempo and how regular it is |
| 3 | Loudness of the four layers |
| 4 | Source of the beats, current beat and pitch, next impact |

The setting **AI remembers you** keeps a local estimate of what hits you and where you flee. Switching it off deletes it, see [AI](AI_SYSTEM.md).

## Full analysis

`python scripts/setup_analyzer.py` with Python 3.11 or 3.12 creates its own folder with two environments and downloads the models. It asks for 6 GB of free space. Run it again after changing a file in `analysis`. To remove everything, delete the folder. [Architecture](ARCHITECTURE.md) lists the places.

| Option | Effect |
| --- | --- |
| none | Separation with Demucs, beats with Beat This! and notes with Basic Pitch |
| `--no-beats` | Without the beats |
| `--no-notes` | Without the notes |
| `--structure` | Adds All-In-One for song sections. Experimental and heavy, not used by the game by default |

The game writes the song into its save folder under its hash, starts the helper there and deletes the copy afterwards. The helper prints progress and writes one JSON file. Delete that file to analyse the song again. Four minutes of music take about one to six minutes. Run one analysis at a time and keep 2 GB free.

An Intel Mac needs another version of Torch than the one in `analysis/requirements.lock`. The game itself runs there without changes.

## Songs that come with the game

`src/game/assets/catalog.json` lists them. To add one:

1. Check that its licence allows sharing and changes. Add it to `CREDITS.md`.
2. Put it into `assets` as OGG and add its entry.
3. `python scripts/map_songs.py` writes the missing map with the beats and notes inside.
4. `lua scripts/cards.lua > src/game/assets/campaign17.json` updates the stars, lengths and machines in the menu.
5. Give it a stop in a city in `src/game/music_run/tour.lua`.
6. `lua tests/songs.lua` checks all of it.

Never add commercial recordings or their maps. The repository is public.

## Scripts

| Script | Use |
| --- | --- |
| `scripts/setup_analyzer.py` | Install the full analysis |
| `scripts/map_songs.py`, `scripts/cards.lua` | Maps and cards of the bundled songs |
| `scripts/map_notes.py` | Add notes to maps made before version 18 knew them, `--bundled` for the songs of the game. Run it with the Python of the analyzer |
| `scripts/check_sync.lua` | Are all strikes announced and on a sound? |
| `scripts/coach_runs.lua`, `scripts/report.lua` | Simulated players on one map. The first compares playing with and without the AI when it gets a model |
| `src/game/music_run/pilot.lua`, `src/game/music_run/fair.lua` | The simulated players and the proof of a way out, used by tests |
| `scripts/music_lab.py` | Analyse a folder of songs one by one and test each. `--linked` takes the songs opened in the game |
| `scripts/refresh_training.py` | Index `~/Music/Musigame`, analyse what is new, train the Director |
| `scripts/check_timing.py` | Beat This! on an artificial click track |

## Training the Director

`analysis/train.py` lets simulated players play all local songs, about 20 minutes for 32 songs, and keeps every round in the save folder until the game code changes. It orders the songs by their hash and splits them into 62 percent training, 19 percent validation and 19 percent test. The depth from 3 to 6 with the smallest error on the validation songs wins. The report also compares the game with and without the AI on songs the tree has not seen. Then the tree is fitted again on all songs and written to `coach18.json` in the save folder, where it replaces the bundled one. Copy it to `src/game/assets` to ship it. A tree that is no better than guessing is not written.
