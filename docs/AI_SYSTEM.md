# AI decisions

The V16 director uses a version 4 decision tree to estimate damage probabilities at warning time. It changes density and can target repeated camping. The musical timeline and reaction window remain fixed. Press 1 to inspect decisions, 2 for rhythm and 3 for audio layers. See [current design and benchmark](MUSIC_RUN.md).

## Earlier implementation and reference material


Press F1 during a normal run. Stand still, leave the marked zone, then run along one edge. The overlay displays the active decision, movement speed and edge occupancy. F2 adds the audio measurements. Use P in the menu to demonstrate individual steering primitives separately.

Movement samples arrive about ten times per second. The last 15 seconds supply path length, short-term velocity, direction reversals, hit and dash counts, grazes and an 8 × 5 occupancy histogram. The behavior rules prioritize stationary players, recovery after two hits, edge runners, passive players, aggressive play and loops. The histogram is diagnostic.

Six candidates compete on each scheduled warning. The score is 30% music, 30% movement response, 20% current pressure, 15% novelty and 5% difficulty. Fixed iteration order breaks ties. The last two accepted choices prevent a third consecutive repeat. Geometry depends on wave ID, so no wall-clock random seed is needed.

| Choice | How to respond |
| --- | --- |
| Hunter | Change direction after the short steering phase |
| Intercept | Break the predicted 0.65 s path |
| Flank | Cross the space between opposed fans |
| Sentinel | Step sideways out of the marked parallel lanes |
| Surround | Leave through the missing arc |
| Swarm | Move across the pack while separation, alignment and cohesion steer it |

After four active seconds inside a 100-unit radius, a separate strike locks the old position. The warning takes at least 0.8 s and aligns to a nearby upcoming beat where available. Silence pauses the timer. The strike checks collision once, then cools down.

The path filter forecasts 12 occupancy slices over 1.5 s on a 32 × 18 grid. Walking can reach a diagonal neighbor in 125 ms. Existing and proposed launches are projected at cruising speed. If no route survives, retry with altered angle and spacing, then lower density, then skip. The filter approximates curved paths, pulse acceleration and cell boundaries. It cannot prove that every future route stays open.
