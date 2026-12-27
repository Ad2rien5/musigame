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

The setting **AI learns your play** keeps a local estimate of which machines hit you. Switching it off deletes it. Version 18 collects it but does not use it yet, see [AI](AI_SYSTEM.md).

## Full analysis

`python scripts/setup_analyzer.py` with Python 3.11 or 3.12 creates its own folder with two environments and downloads the models. It asks for 6 GB of free space. Run it again after changing a file in `analysis`. To remove everything, delete the folder. [Architecture](ARCHITECTURE.md) lists the places.

| Option | Effect |
| --- | --- |
| none | Separation with Demucs and beats with Beat This! |
| `--no-beats` | Separation only |
| `--structure` | Adds All-In-One for song sections. Experimental and heavy, not used by the game by default |

The game writes the song into its save folder under its hash, starts the helper there and deletes the copy afterwards. The helper prints progress and writes one JSON file. Delete that file to analyse the song again. Four minutes of music take about one to six minutes. Run one analysis at a time and keep 2 GB free.

An Intel Mac needs another version of Torch than the one in `analysis/requirements.lock`. The game itself runs there without changes.

## Songs that come with the game

`src/game/assets/catalog.json` lists them. To add one:

1. Check that its licence allows sharing and changes. Add it to `CREDITS.md`.
2. Put it into `assets` as OGG and add its entry.
3. `python scripts/map_songs.py` writes the missing map with the beats inside.
4. `lua scripts/cards.lua > src/game/assets/campaign17.json` updates the stars and lengths in the campaign.
5. `lua tests/songs.lua` checks all of it.

Never add commercial recordings or their maps. The repository is public.

## Scripts

| Script | Use |
| --- | --- |
| `scripts/setup_analyzer.py` | Install the full analysis |
| `scripts/map_songs.py`, `scripts/cards.lua` | Maps and cards of the bundled songs |
| `scripts/check_sync.lua` | Are all strikes announced and on a sound? |
| `scripts/simulate.lua`, `scripts/report.lua` | Simulated players on one map |
| `scripts/run_bot.lua`, `scripts/fair.lua` | The simulated players and the proof of a way out, used by tests |
| `scripts/music_lab.py` | Analyse a folder of songs one by one and test each. `--linked` takes the songs opened in the game |
| `scripts/refresh_training.py` | Index `~/Music/Musigame`, analyse what is new, fit the risk tree |
| `scripts/check_timing.py` | Beat This! on an artificial click track |

## The risk tree

`analysis/train.py` orders the songs by their hash and splits them into 62 percent training, 19 percent validation and 19 percent test. Eight simulated players start three times per song. Every attack is one example with 55 inputs that were known at warning time, and the label says whether it hit. The depth from 3 to 6 with the smallest error on the validation songs wins. After the report the tree is fitted again on all songs. A tree in the save folder replaces the bundled one. The bundled tree is from version 17. In version 18 fights nothing asks it, so there is no reason to train it again before that changes.
