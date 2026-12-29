# Audio analysis

A song map is a list of curves with 25 values per second, all from 0 to 1, plus beats and sections. There are three ways to get one. The game takes the best that exists.

| Map | Made by | Knows |
| --- | --- | --- |
| Full | `analysis/analyze.py` with Demucs, optional | Drums, bass, voice and the rest separately, pitch of the voice |
| Beats | `analysis/timeline.py` with Beat This!, optional | Beats and bar starts |
| Quick estimate | `audio/analyze.lua`, always there | Low, middle and high band, onsets, tempo |

The 14 bundled songs carry their full map and beats, so nobody needs Python for them.

## Full map

1. Separate the song in chunks of six seconds with overlap, on the GPU of a Mac or on the CPU.
2. Loudness per layer, scaled to the song.
3. Kick, snare and hi-hat from the change in three bands of the drum layer. This is an estimate by frequency, not a transcription.
4. Pitch from the strongest peak of the voice, smoothed. Without a voice the brightness of the other instruments stands in.
5. Phrases by similarity of harmony and rhythm. A phrase that returns keeps its number.

## Beats

A second model proposes beats and bar starts. `timeline.lua` accepts them only if at least 70 percent of the intervals are regular, nothing is missing while drums play, and the older grid does not fit the sharp sounds clearly better. Otherwise the grid of the full map stays. Missing or broken files are ignored one by one.

## What the level reads

`tempo.lua` adds four curves: `heat` (how hot the song is, compared with the rest of the level), `hush` (short gaps), `flowClock` (the clock of all shots, one step per beat) and `lead` (how far the melody has pushed). `groove.lua` finds the drum pattern that repeats bar by bar, and the notes of one instrument on half steps of the beat. Names such as chorus or drop are guesses from loudness and repetition, not labels from a musician.

## Quick estimate

Two filters and a short Fourier transform find onsets in three bands, and autocorrelation over eight seconds estimates the tempo between 60 and 180 BPM. There is no voice layer, so the middle band leads the melody and the patterns follow the tune less closely. The game says so while it counts in.

Everything runs on the player's computer. Files are keyed by a hash of the audio.
