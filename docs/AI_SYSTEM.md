# AI

What decides something here, how, and what it does not do.

| Part | Method | When | Changes the fight? |
| --- | --- | --- | --- |
| Hearing the song | Trained neural networks: Demucs separates four layers, Beat This! finds beats and bar starts | Once per song, optional, on the player's computer | Yes |
| Writing the level | Rules and scoring over measured sound | Before the run | Yes |
| Designing attacks | Evolutionary search with simulated players | Once per song, new songs while they load | Yes |
| Keeping a way out | Search through space and time | For every big strike, while playing | Yes |
| Simulated players | Look-ahead search with reaction time and mistakes | During development | Yes, through balancing |
| Director | Watches the last 15 seconds of movement by rules, then picks one of three choices per scene | While playing | Yes |
| Mind game | Counts how the player flees and predicts the next move from the place and the move before | Every few bars, while playing | Yes |
| Risk model | Decision tree trained on simulated players, plus the measured effect of every choice | Once in every scene | Yes |
| Player memory | Running estimate per machine and the favourite ways to flee across runs, on the player's computer | Between runs | Yes |
| Steering | Seek, flee, pursuit, flocking and others | AI Lab in the settings | Demonstration |

We did not train the two audio networks. We use their published weights.

## Writing the level

`show.lua` compares the share of drums, bass, voice, harmony and cymbals in a scene with the usual share over 32 varied songs. The idea that stands out most wins, minus a penalty for ideas already used. No idea follows itself, a chorus keeps its own, and a rest is only allowed where nothing important happens. `signature.lua` turns the melody of the loudest scene into a figure and picks one of five families for it. All of this is deterministic: the same song always gives the same level.

## The sheet of a song

Before anything is composed, `sheet.lua` measures the character of the song and says who leads in which scene. `voice.lua` finds syllables, held notes and breaths in the voice layer. Both are plain signal rules that can be read and checked, not trained models. Quick estimates cannot hear a voice apart, so such a song plays by its drums and melody.

## Designing attacks

`composer.lua` gives a song three attacks of its own: a main theme, a chorus theme and one for the parts in between. The 14 bundled songs bring theirs along. A new song gets its own when it is opened for the first time: a thread designs for a few minutes, the screen shows what it hears, and Enter starts at once with the known machines. The result stays in the save folder and is made once more when the full analysis is there.

1. **Listen.** The shares of drums, bass, voice, melody and cymbals say which parts suit the song, for example a heavy bass suits shots from the floor.
2. **Invent.** An attack is a small set of parts (`themes.lua`): where the shots come from, the shape of their front, its ways through, how it flies, what changes later and the instrument it plays.
3. **Try.** A search through space and time rejects attacks without a way out. Then two simulated players play them on real scenes of the song.
4. **Judge.** The score counts how well the parts suit the song, how unlike all other attacks it looks, how easy its lines are to read, whether standing still is punished and whether it is as hard as the known machines.
5. **Improve.** The best are crossed and changed for four rounds, about 170 attacks per song. The winner must keep a way out in all modes and with every answer of the Director.
6. **Fit.** Simulated players play the whole song in every mode, newcomers on Relaxed and Normal, practised ones on Hell. A search over one number, which moves the space between shots and their speed, stops when they are hit as often as the mode wants. A result that would close every way out is taken back step by step.

The dice start from the audio, so a recording always gets the same attacks. No rule knows a title or an artist. A new song is compared with the bundled ones and with all songs designed on this computer before, so two of them do not feel alike. If no place is left at full distance, the distance shrinks step by step.

`lua scripts/compose.lua king rap rag` designs bundled songs again and writes `assets/themes.json`. Themes of other recordings never belong in the repository.

## Keeping a way out

Before a big strike appears, `steps.lua` floods a grid of 48 × 24 cells through time, from the player's place, at 60 percent of the ship's speed. If the strike closed every path and there was one before, it is dropped. In development `src/game/music_run/fair.lua` proves for whole levels that a large part of the room stays reachable at every moment.

## Simulated players

`src/game/music_run/pilot.lua` plays with a reaction delay, a limited view into the future, one plan at a time and repeatable slips. It strikes near a beat, up to 0.17 seconds off, and keeps a full ring for a drop that is close. It is how a change is measured before a person plays it. Others stand still, hide in a corner, sway or circle, and should lose. A newcomer looks less far ahead and keeps a direction for almost half a second. It leaves a marked place at once, as people do. It is hit roughly as often as the author in 21 real runs, and by the same kinds of attack. These players see the exact shapes of attacks, so they are no proof that a person has fun.

## The Director answers the player

`coach.lua` watches the first part of a scene, which always plays as the song wrote it. About a second before the pattern turns for the first time, on a bar line, it decides once. So the player sees the pattern before and after the answer. It keeps to it until the scene is over. Attacks last 20 to 35 seconds, and the answer fills about the last three quarters. The tree learns whether a hit follows within ten seconds, so its chance means the same in every scene.

| Choice | What changes from the second part on | When it may come |
| --- | --- | --- |
| Plain | Nothing | Always |
| Calm | 50 percent wider gaps, 15 percent slower, at most one thing turned around, silence on soft steps, every other guess of the machine | After a hit, or when earlier runs say this pattern is hard for the player. Never on Hell |
| Grow | One part further, gaps 14 percent closer, 10 percent faster | After one scene without a hit, with more than half of the lives |

It works like this:

1. **Look.** Hits in this scene and the two before it, by this pattern and per minute, lives, close shots, waiting, edge running.
2. **Judge.** The tree gives the chance of a hit in the rest of the scene as the song wrote it. The memory of earlier runs shifts it.
3. **Aim.** Every mode has a chance it wants: 35 percent on Relaxed, 38 on Normal, 58 on Hell. Fewer lives lower it. Above it the scene gets calmer, below it fuller, near it nothing changes.
4. **Show it.** Every machine has an eye that follows the player. At the decision it changes shape and color, a sound plays, and the line below the arena tells the choice and the reason, for example `CALMER` and `the Weave hit you twice`. Key 1 shows all chances and the aim.

It never touches the song: the moments of the shots, the order of the scenes and the drops stay. The plan is not changed either, the Director works on copies. Rests and scenes of a single part stay as written. No choice comes three times in a row. Without a model a few plain rules decide.

"AI Director" in the settings switches all of it off, "Adaptive difficulty" only calm and grow, and "AI learns your play" the memory, which is deleted then.

## The next song fits the player

`habits.lua` keeps one number between 0.9 and 1.35 for Relaxed and one for Normal. After every run it compares the hits with what feels right on that mode, 3.2 per minute on Relaxed and 4.5 on Normal. An easy run raises the number by up to 12 percent, a hard one lowers it by at most 4, because one bad song says little and a game that gives in too early gets boring. The number multiplies the fitted force of the next song, so its shots stand wider and fly slower, or the other way around. Gates and rests follow with its root. It is read once, before the level is written, and the count-in tells the player. Hell ignores it.

This is a slow controller, not a trained model. It answers what the Director cannot: whether the whole game is too hard for this person.

## The mind game

`mind.lua` learns which way a player flees and bets on it. The player can see the bet and use it.

1. **Learn.** The ship's place now is compared with its place one bar ago, and the difference counts as left, right, up or down. Every move is counted four times: in general, for this ninth of the room, after this last move, and for both together. Old moves fade by 5 percent with every new one. A finer count matters more the more it has seen. Escapes from the claw count as an extra move, and the shares of earlier runs are the starting point.
2. **Bet.** The most likely way wins. There are no dice, so the same moves always lead to the same guess.
3. **Show.** One bar ahead the eye looks at the place it expects. Then an amber claw covers the place where the ship was and the way it should take. It never moves again.
4. **Close.** It closes on the snare. The claw is dropped if it would close the last way out.
5. **Be wrong.** Whoever took another way sees the machine stumble and gains power, but only if the machine was sure of itself. Three in a row stun it for one bar.

It replaces the aimed shots and the trap for a waiting player. The first version only closed the expected place. That was no game: most players barely moved, so nearly every guess missed and paid out power. Now staying is always wrong, one way is bet against, and all others are open.

How well it predicts, for simulated players on 16 songs: 32 to 36 percent of all moves, 37 to 40 when it is sure of itself. Chance is 25 percent, and always naming the most frequent way so far reaches 24. These players dodge bullets and have no habits. A player who does have one is guessed much more often, and one who changes direction on purpose is guessed less than half as often and hit less, see `tests/mind.lua`.

## How it was trained

`scripts/coach_runs.lua` lets players with four different reaction times play every song in every mode. Their choices are **drawn by lot**. If the Director had chosen, calm scenes would follow hits, and the data would say that calm is dangerous. With a lot the difference between two choices is what the choice did.

`analysis/train.py` learns two things from it: a tree on 25 inputs that judges the situation, and one number per choice that says how it changes the odds of a hit after the decision. Songs never appear on both sides of a split. There are 6,280 scenes from 32 private recordings and the 14 bundled songs, all with the attacks designed for them. On nine songs that chose neither the tree nor its depth, both together have a Brier score of 0.211, against 0.236 for always guessing the average. The tree from before the phrases reaches 0.225 there, although it had seen those songs. That is a modest advantage, and a hit in ten seconds is mostly chance. The effect of the choices points the same way on songs that were not used for training:

| Odds of a hit, compared with the mix of all choices | Training songs | Unseen songs |
| --- | ---: | ---: |
| Calm | 0.65 | 0.70 |
| Plain | 1.08 | 1.24 |
| Grow | 1.34 | 1.30 |

What the Director changes on 18 songs the tree had not seen, runs finished:

| Mode | Player | Without | With |
| --- | --- | ---: | ---: |
| Relaxed | Newcomer | 14 of 18 | 15 |
| Relaxed | Three practised players | 54 of 54 | 54 |
| Normal | Newcomer | 7 of 18 | 7 |
| Normal | Three practised players | 45 of 54 | 50 |
| Hell | Newcomer | 1 of 18 | 1 |
| Hell | Three practised players | 19 of 54 | 20 |

These runs use the tree of the game in the levels with rooms and lines of notes. The model was trained again twice since, the last time on 6,032 scenes of these levels. On songs it had not seen the new one scored 0.2020 and the older one 0.1944 (Brier, lower is better), so the older one stays. Both comparisons favour the old model a little, because its final version had seen those songs in their earlier levels.

So the Director helps practised players on Normal a little and leaves the others about where they were. On Hell it never makes a scene calmer. The samples are small, and whether its answers are more fun only people can say.

The tree sees all three choices mixed. So the plain scene has a number of its own, and the game multiplies the odds of the tree with the number of the choice. An earlier version took the mix for the plain scene. It believed every player was in trouble and almost never let a scene grow.

The label is a hit on a simulated player, not fun. Whether the answers feel right can only be told by people.
