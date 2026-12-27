# AI

What decides something here, how, and what it does not do.

| Part | Method | When | Changes the fight? |
| --- | --- | --- | --- |
| Hearing the song | Trained neural networks: Demucs separates four layers, Beat This! finds beats and bar starts | Once per song, optional, on the player's computer | Yes |
| Writing the level | Rules and scoring over measured sound | Before the run | Yes |
| Keeping a way out | Search through space and time | For every big strike, while playing | Yes |
| Simulated players | Look-ahead search with reaction time and mistakes | During development | Yes, through balancing |
| Director | Watches the last 15 seconds of movement by rules, then picks one of four choices per scene | While playing | Yes |
| Risk model | Decision tree trained on simulated players, plus the measured effect of every choice | Before every scene | Yes |
| Player memory | Running estimate per machine across runs, on the player's computer | Between runs | Yes |
| Steering | Seek, flee, pursuit, flocking and others | AI Lab in the menu | Demonstration |

We did not train the two audio networks. We use their published weights.

## Writing the level

`show.lua` compares the share of drums, bass, voice, harmony and cymbals in a scene with the usual share over 32 varied songs. The idea that stands out most wins, minus a penalty for ideas already used. No idea follows itself, a chorus keeps its own, and a rest is only allowed where nothing important happens. `signature.lua` turns the melody of the loudest scene into a figure and picks one of five families for it. All of this is deterministic: the same song always gives the same level.

## Keeping a way out

Before a big strike appears, `steps.lua` floods a grid of 48 × 24 cells through time, from the player's place, at 60 percent of the ship's speed. If the strike closed every path and there was one before, it is dropped. In development `scripts/fair.lua` proves for whole levels that a large part of the room stays reachable at every moment.

## Simulated players

`scripts/run_bot.lua` plays with a reaction delay, a limited view into the future, one plan at a time and repeatable slips. It is how a change is measured before a person plays it. Others stand still, hide in a corner, sway or circle, and must lose. These players see the exact shapes of attacks, so they are no proof that a person has fun.

## The Director answers the player

`coach.lua` decides once, just before a scene starts, and keeps to it until the scene is over.

| Choice | What changes | When it may come |
| --- | --- | --- |
| Plain | Nothing | Always |
| Calm | 40 percent wider gaps, 12 percent slower, only the plain part of the pattern, every other aimed shot | After a hit, or when earlier runs say this pattern is hard for the player. Never on Hell |
| Grow | One part further, gaps 10 percent closer, 8 percent faster | After one scene without a hit, two on Relaxed, with more than half of the lives |
| Hunt | More aimed shots on the snare | When the player waited through most of the last scene, was not hit in it and has more than half of the lives. Two other scenes come in between |

It works like this:

1. **Look.** Hits in the last two scenes, by this pattern and per minute, lives, close shots, waiting, edge running.
2. **Judge.** The tree gives the chance of a hit in the coming scene as the song wrote it. The memory of earlier runs shifts it.
3. **Aim.** Every mode has a chance it wants: 32 percent on Relaxed, 38 on Normal, 55 on Hell. Fewer lives lower it. Far above it the scene gets calmer, far below it fuller, near it nothing changes.
4. **Say it.** One line under the name of the pattern tells the choice and the reason, for example `CALMER / the Weave hit you twice`. The result screen lists the two decisions that mattered most. Key 1 shows all chances and the aim.

It never touches the song: the moments of the shots, the order of the scenes and the drops stay. The plan is not changed either, the Director works on copies. Rests stay as written. No choice comes three times in a row. Without a model a few plain rules decide.

"AI Director" in the settings switches all of it off, "Adaptive difficulty" only calm and grow, and "AI learns your play" the memory, which is deleted then.

## How it was trained

`scripts/coach_runs.lua` lets players with four different reaction times play every song in every mode. Their choices are **drawn by lot**. If the Director had chosen, calm scenes would follow hits, and the data would say that calm is dangerous. With a lot the difference between two choices is what the choice did.

`analysis/train.py` learns two things from it: a tree on 24 inputs that judges the situation, and one number per choice that says how it changes the odds of a hit. Songs never appear on both sides of a split. On six songs it had never seen its Brier score was 0.239, against 0.249 for always guessing the average, from 7,128 scenes. That is a small advantage, and a hit in one short scene is mostly chance. The effect of the choices is clearer, and it points the same way on songs that were not used for training:

| Odds of a hit, compared with the plain scene | Training songs | Unseen songs |
| --- | ---: | ---: |
| Calm | 0.64 | 0.73 |
| Grow | 1.12 | 1.36 |
| Hunt | 1.10 | 1.59 |

All songs together give the numbers in the game: 0.66, 1.19 and 1.25.

The first version asked the tree for both. It hardly noticed the choices, never let a scene grow and hunted in half of all scenes. The numbers in [Testing](TESTING.md) show what the Director does now.

The label is a hit on a simulated player, not fun. Whether the answers feel right can only be told by people.
