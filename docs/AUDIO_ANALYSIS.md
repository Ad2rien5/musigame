# Audio analysis

A song map is a list of curves with 25 values per second, all from 0 to 1, plus beats and sections. There are three ways to get one. The game takes the best that exists.

| Map | Made by | Knows |
| --- | --- | --- |
| Full | `analysis/analyze.py` with Demucs, optional | Drums, bass, voice and the rest separately, pitch of the voice |
| Notes | `analysis/notes.py` with Basic Pitch, optional | When guitars, keys and strings play a note |
| Beats | `analysis/timeline.py` with Beat This!, optional | Beats and bar starts |
| Quick estimate | `audio/analyze.lua` and `audio/melody.lua`, always there | Three bands, onsets, tempo, a rough voice and melody |

The 14 bundled songs carry their full map, beats and notes, so nobody needs Python for them.

## Full map

1. Separate the song in chunks of six seconds with overlap, on the GPU of a Mac or on the CPU.
2. Loudness per layer, scaled to the song.
3. Kick, snare and hi-hat from the change in three bands of the drum layer. This is an estimate by frequency, not a transcription.
4. Pitch from the strongest peak of the voice, smoothed. Without a voice the brightness of the other instruments stands in.
5. Phrases by similarity of harmony and rhythm. A phrase that returns keeps its number.

## Notes

Loudness misses a note that starts while others still sound, as in a chord on a piano. Basic Pitch by Spotify, a model of 0.2 MB under Apache 2.0, hears it. It listens to the layer of the other instruments only, and only the moments of the notes are used. On 25-second clips of 16 free songs the agreement with the attacks in that layer rose from 0.60 to 0.72, better in 13 of them. On bass and voice it was worse, so those stay with loudness. Its pitches are often wrong when several instruments share the layer. The [history](HISTORY.md) has the comparison.

`runtime.lua` turns the notes into the curve `played`, which jumps up at every note as high as it is sure and loud. A song without notes uses the loudness as before. `voice.lua` also joins the notes to lines, which the machine plays where nobody sings.

## Beats

A second model proposes beats and bar starts. `timeline.lua` accepts them only if at least 70 percent of the intervals are regular, nothing is missing while drums play, and the older grid does not fit the sharp sounds clearly better. Otherwise the grid of the full map stays. Missing or broken files are ignored one by one.

## What the level reads

`tempo.lua` adds four curves: `heat` (how hot the song is, compared with the rest of the level), `hush` (short gaps), `flowClock` (the clock of all shots, one step per beat) and `lead` (how far the melody has pushed). `groove.lua` finds the drum pattern that repeats bar by bar, and the notes of one instrument on half steps of the beat. Names such as chorus or drop are guesses from loudness and repetition, not labels from a musician.

`voice.lua` finds where a syllable sets in, how long it is held and where the singer breathes, from the loudness of the voice layer. It knows no words. A synthesizer that leads like a voice can end up in this layer and is then sung as well.

## Quick estimate

Two filters and a short Fourier transform find onsets in three bands, and autocorrelation over eight seconds estimates the tempo between 60 and 180 BPM. The game says that it is an estimate while it counts in.

A light ear adds a voice. A singer usually stands in the middle of the stereo picture and has harmonics, so tones that are equally loud left and right count as voice, and everything else as music. It takes a few seconds per song and is saved.

Compared with the full map of 32 songs, the voice curve has a median correlation of about 0.6, where the estimate had no voice at all before. The direction of the melody is right in only 62 percent of the clear moves. Our limit was 70, so on a quick estimate the melody does not lead the way out. There it swings from side to side with the bars.

Everything runs on the player's computer. Files are keyed by a hash of the audio.
