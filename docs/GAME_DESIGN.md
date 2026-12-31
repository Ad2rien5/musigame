# Game design

**Goal:** a player who hears a beat knows what will move, before looking. The game must also work with the sound off, through its warnings.

It is a bullet hell, and it stays one. The player flies, slowly with Shift, and has one key to strike, Space. There is no dash, no parry and no gun that fires all the time.

## A song is a fight

The song is cut into scenes at its bar lines. An attack stays for about 20 to 35 seconds, long enough to be learned, to grow and to end. A new one begins only where the music changes: at a chorus, at its end, at a rest, or when a scene gets too long. The rests, which are gates, cover and a spotlight, last about 12 seconds, come at most after every second attack and never close together.

A level is most of the song: 85 percent of it, but at least two and a half minutes and at most four and a half. Shorter songs are played whole.

| Scene | Played by | What to do |
| --- | --- | --- |
| Spiral | Voice and melody | Fly around the record with its arms |
| Shockwave | Drums | Slip through the rings |
| Curtain | Bass | Sway with the falling notes |
| Weave | Harmony | Swing between the strings |
| Crosslight | Voice and cymbals | Move with the room between the beams |
| The song's own machine | The strongest instrument | Listen: the way out follows the melody |
| The Drop | A rise | Fly through the gates and the notes between them |
| Speaker Wall, Spotlight | A heavy beat, a quiet voice | Take cover, follow the light |

How the song shows in the play:

- **Phrases:** a pattern speaks in phrases of one to four bars. The loud drums decide on which places of the bar its waves leave, or the leading instrument in a song without drums. Then the phrase repeats exactly: the same places, the same side, the same openings. All scenes with the same attack share it, so a chorus that comes back is known. Places that make no sound in a bar stay silent. On Hell thin waves fly on the soft places in between, on the other modes those rest.
- **Beat:** all shots take one step per beat, most of it at once. So a note is seen first and jumps on the beat.
- **The machine plays:** drums dent, strings swing, columns jump and the record lights up with every wave they send.
- **Melody:** the way through swings out and back once per phrase, high with a high melody and low with a low one. It never asks for more than the easy speed of its mode, and the end of a phrase meets its beginning, so a good path flows like a dance. It is wide enough that nobody can stand still.
- **Voice:** where most of a scene is sung, the voice leads. The big waves come less often, and the machine sings the line: every syllable is a short stroke that points as high as it is sung, a held note is a long line that bends with it, and a breath is a gap. A thin harmless thread holds a line together. It reads no words, so every language works. In a chorus only the long notes ring out above the figure. Where nobody sings, guitars, keys and strings play their lines the same way, if their notes were heard one by one.
- **Character:** no rule knows a genre. The song is measured for five things: how hard its drums hit, how much is sung, how quickly, how far the melody moves, and how much loud and quiet parts differ. Hard drums get short phrases and straight walls, soft songs long phrases and curved fronts, and a song with big contrasts gets a bigger step from verse to chorus.
- **Tension:** a song gets denser from its first scene to its last.
- **Acts:** the song introduces its main theme alone, lets it grow and adds accents, opens up at the drop and the chorus, takes a breath after every peak, and plays both themes at its climax. One known machine visits, once.
- **Form:** a scene has up to four parts at bar lines, and most phrases are heard at least twice before the next part. Every part adds exactly one thing: first plain, then turned around, then a second thing. A big strike ends the first half, and another one ends the scene. A verse that comes back starts one part further, a chorus starts with the phrase everybody knows. The verse before it already plays one wave of it. At the climax the chorus keeps its places and rhythm, and the main theme adds one wave per phrase. A chorus flies about 18 percent faster than a verse and stands a little closer.
- **Own attacks:** every song has three attacks: two take turns in the verses, one owns the chorus. They never come from the same side and never fly the same way. Their machine is drawn by the melody. The way out is never marked.
- **Flights:** a wave flies straight, turns on a beat, comes back, stands still in the air for a moment, winds, or curls. A whole line does the same thing, so it stays a line.
- **The great moment:** once per song, in its hottest long scene, the machine falls silent. The melody opens as a seal in the middle of the room and sends up to four figures drawn by it, one per bar. The seal itself is hot.
- **Chorus room:** a chorus trades the two colours of the song, shows its second skyline and turns the floor around. The change spreads from the machine.
- **Rooms:** the arena changes with the song, by measures of its sound and never by its name. The opening is a small room. A verse gets a shape of its own: a low wide hall when drums and bass lead, a tall tower when voice and melody do, a plain room between them. In the last bars before a chorus the walls step closer, and on its first beat they fly open to the whole width. A later chorus with the strongest drums and bass is round, and its rim turns with the beat. After a peak the room is soft and wide, and the finale runs through all shapes. Walls never hurt. They only hold the ship, come closer more slowly than it flies, and strokes show them one bar ahead: amber when they come closer, white when they open. Gates, cover and the spotlight keep the whole width. Relaxed has larger rooms.
- **Finale:** both themes and both machines come together once, in the last hot scene.
- **Calm picture:** at most two kinds of danger at once, the pattern and one accent. The more shots fly, the darker the scenery and the glow get.
- **Silence:** everything freezes and nothing hurts.
- **The Drop** grows: first gates, then a few notes between them, then whole columns. Like a gate, every column reaches the player on its note. A tunnel in the colours of the song gets brighter to the end.
- **Drop:** passing close to the rim of a gate gives a little power. The power that is left of the player hits the machine, every shot in the air turns into points, and the song signs with a figure drawn by its own melody. The stage stays brighter for a few bars.

## What is seen

- **One line of text.** It stands below the arena, never in it, and carries one message at a time: first a decision of the AI, then the great moment, then the name of a new attack, then a hint. The ship and the shots are never covered.
- **The machine speaks with its body.** Its eye shows where it looks, it lunges when it was right and stumbles with a sound when it was fooled. It never leaves the picture.
- **The song builds the stage.** Drums light the floor, the bass the horizon, the voice the sky and the melody the lamps. An instrument that rests leaves its part dark, so a quiet verse is a dark room and a chorus a full one. The more shots fly, the darker all of it gets.

## What is heard

- Over the last two beats before a drop the song closes like the filter of a DJ, and the drop opens it.
- A lost song slows down like a record that is switched off, while the picture stands still for a second. A survived one fades out. R never waits for that.
- Bluetooth sound is late by 100 to 300 milliseconds. A setting moves the whole game behind the sound by up to 350, so the picture, the hits and the beat stay together.

## Fairness

- Pink hurts, amber warns, mint helps. Nothing else uses these colours.
- What is drawn is what hits. One mistake costs one life: a hit clears the shots nearby and gives two seconds of protection.
- The claw covers the place where the player was and the way the machine expects. It shows itself about a second before it closes, never moves, and never closes the last way out.
- The ways through a pattern are as wide as the mode promises. A big strike leaves about half of the room.
- Standing still or hiding in a corner loses. In tests on 46 songs a player in a corner survived three or four of them, one without moving survived one at most.

## Modes

The song sets the rhythm and one to five stars. The mode sets how much flies.

| | Relaxed | Normal | Hell |
| --- | ---: | ---: | ---: |
| Shot speed, pixels per second | 100 to 130 | 118 to 156 | 160 to 220 |
| Space between two shots, pixels | 152 | 132 | 92 |
| Beats between two guesses, at least | 16 | 12 | 9 |
| Seconds the claw is visible before it closes | 1.3 | 1.15 | 0.85 |
| Warning before a big strike, seconds | 1.5 | 1.3 | 0.95 |
| Seconds without a hit that give a life back | 9 | 10 | 12, only at a peak |
| Hits per minute the song is fitted to, three stars | 2.2, newcomers | 5.4, newcomers | 3.9, practised players |

The table is where every song starts. Then the song is fitted to each mode: simulated players play all of it, and its shots get closer and faster, or wider and slower, until they are hit as often as the mode wants. Before that, Hell ranged from 0.9 to 8.1 hits per minute, and on some songs it was easier than Normal.

Relaxed and Normal are fitted with newcomers, who look less far ahead and hold a direction too long. The practised simulated players were hit about four times less often than a real person, so a mode that was right for them was too hard.

On these two modes the next song also fits itself to the player: up to 10 percent calmer after many hits, up to 35 percent fuller after few. An easy run counts at once, a hard one only a little, and each mode has its own number. The count-in says so. It never changes during a song, and the same song started again is the same level. "AI learns your play" and "Adaptive difficulty" in the settings switch it off. Hell is the same for everybody.

The player flies at 430 pixels per second, 215 with Shift. Relaxed is the default.

## The machine answers

Every scene has a beginning that belongs to the song and an answer that belongs to the player. The machine watches with its eye. Then, on a bar line, it may change one thing: calmer after trouble or fuller after clean scenes. The eye, a sound and one large line say so. The song keeps its rhythm, and Hell never gets easier.

## The mind game

The machine learns which way the player flees. It looks at the place it expects, reaches for it with a claw and closes it on the snare. Every part has an answer:

| The machine | The player |
| --- | --- |
| Covers the place where the ship is | Has to leave, waiting never works |
| Bets on one way out | Takes another one, the claw shows which way it bets on |
| Learns from every move | Flees left a few times and then goes right |
| Bends to the place it bets on | Sees with one look at the body where not to go |
| Was right | It lunges |
| Was wrong | It stumbles with a bright sound, and the player gets power |
| Was wrong three times in a row | It hangs down without light for one bar, time to breathe |

The result screen tells how many guesses were right and which way the player fled most.

## The strike

There is one gauge, the ring around the ship. A shot that passes within 44 pixels fills it, more on the beat. So do the rim of a gate, a fooled machine and, slowly, time without a hit. It is full about every 30 seconds. Then the player decides:

| With a full ring | What happens |
| --- | --- |
| Space on the beat | The figure of the song flies to the machine, takes the shots nearby along and does two points of damage. Bigger sound, light and camera |
| Space off the beat | The same with one point. There is no other penalty |
| Wait | The ring takes one hit and is empty |
| Save it for a drop | The drop does two points by itself. A ring that is not full does its share of one |

An outer ring closes on the ring of the ship with every beat, and both turn white while a press counts as on it: 0.16 seconds around the beat on Relaxed, 0.12 on Normal, 0.09 on Hell, but never more than 30 percent of a beat. Without a full ring the key does nothing. A strike lands on a beat.

The machine breaks on the last beat of its last hot scene after about 3 points per minute on Hell, 3.2 on Relaxed and 3.8 on Normal. If it still stands then, any later strike can finish it. Somebody who never strikes can still finish every song.

## Stars and score

Every song has three stars in every mode: finish it, break the machine, take at most two hits. Each one is kept once it was earned. Songs that were finished before there were stars keep the first one. The result screen shows the stars, the heat of the song with every hit and strike, one sentence about the run and what the next star asks for.

Two stars open the way to the next mode: the goal of a song then moves on to Normal and Hell, and what was left out is asked for at the end. The best run is kept per song and mode, also when it was lost.

## The tour

| City | Idea | Task of its boss |
| --- | --- | --- |
| Old Town | Learn the pattern | 30 seconds without a hit |
| Harbour | Strike on the beat | 3 strikes on the beat |
| Old Theatre | Fool the machine | 4 wrong guesses of the machine |
| Neon City | Save it for the drop | 2 drops with a full ring |

A city is passed when its boss was finished and the task was done in the same run, on any mode. Nothing is locked: the map only marks the next stop.

## Practice

After a run with hits, P repeats about 16 seconds around most of them. A round starts and ends on a bar line. It never ends the game and never gives stars. Two rounds in a row without a hit are the goal. At 85 and 70 percent the song and the machine slow down together, and two clean rounds lead back to the next faster step.

## A hit

A hit costs a life and pauses the ring for a bar. Each mode has its own records. Long songs have checkpoints. Enter continues from the last one, R starts over.
