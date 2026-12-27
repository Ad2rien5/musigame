# AI

What decides something here, how, and what it does not do.

| Part | Method | When | Changes the fight? |
| --- | --- | --- | --- |
| Hearing the song | Trained neural networks: Demucs separates four layers, Beat This! finds beats and bar starts | Once per song, optional, on the player's computer | Yes |
| Writing the level | Rules and scoring over measured sound | Before the run | Yes |
| Keeping a way out | Search through space and time | For every big strike, while playing | Yes |
| Simulated players | Look-ahead search with reaction time and mistakes | During development | Yes, through balancing |
| Risk model | Decision tree trained on simulated players | While playing | **Not in version 18 fights** |
| Director | Rules over the last 15 seconds of movement | While playing | **Not in version 18 fights** |
| Player memory | Running estimate per machine across runs, off by default | After a run | **Not in version 18 fights** |
| Steering | Seek, flee, pursuit, flocking and others | AI Lab in the menu | Demonstration |

We did not train the two audio networks. We use their published weights.

## Writing the level

`show.lua` compares the share of drums, bass, voice, harmony and cymbals in a scene with the usual share over 32 varied songs. The idea that stands out most wins, minus a penalty for ideas already used. No idea follows itself, a chorus keeps its own, and a rest is only allowed where nothing important happens. `signature.lua` turns the melody of the loudest scene into a figure and picks one of five families for it. All of this is deterministic: the same song always gives the same level.

## Keeping a way out

Before a big strike appears, `steps.lua` floods a grid of 48 × 24 cells through time, from the player's place, at 60 percent of the ship's speed. If the strike closed every path and there was one before, it is dropped. In development `scripts/fair.lua` proves for whole levels that a large part of the room stays reachable at every moment.

## Simulated players

`scripts/run_bot.lua` plays with a reaction delay, a limited view into the future, one plan at a time and repeatable slips. It is how a change is measured before a person plays it. Others stand still, hide in a corner, sway or circle, and must lose. These players see the exact shapes of attacks, so they are no proof that a person has fun.

## Director, risk model and memory

The Director notices camping, edge running, circling and trouble. The risk model is a tree of depth six on 55 inputs that predicts whether an attack will hit. On six songs it had never seen, its Brier score was 0.077, against 0.101 for always guessing the average. Its training label is a hit on a simulated player, not fun.

Both were built for the attacks of version 17, where they changed aim and density. The patterns of version 18 are written before the run, and nothing thins them out for one player. The Director still watches, and key 1 shows what it sees. The risk tree is loaded but not asked. The player memory collects only if switched on in the settings, and nothing reads it yet.

**This is the largest open gap for a course about AI in games.** The next step in the [to-do list](TODO.md) is to let the Director act between scenes, where a change can be explained: repeat the pattern a player failed calmer, aim more often at someone who stands still, and add the third part of a pattern for someone who is never hit.
