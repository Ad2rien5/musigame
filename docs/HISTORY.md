# History

What earlier versions did and how version 18 was found. Nothing here describes the current game. Start with the [guide](MUSIC_RUN.md) for that, and see [Changes](../CHANGELOG.md) for a list by version.

## How version 18 was found

Every step below ended with a playtest, and its answer decided the next one. The engine of steps 1 to 16 was removed when version 18 was cleaned up. It is still in the Git history before `ffc6ff8`.

Playtest of `9093b0a`: the Drum Kit felt scattered, some attacks showed no way out, note sounds were unpleasant and turning shots into collectibles weakened the escape.

### 1. One readable shape at a time

- Compose a route from melody, energy and beats. It never needs more than 70% of the player's speed.
- Build four attacks around it: the ring, the columns, the kick ring and the hi-hat curtain.
- Let one drum own each bar. The others only play along.
- Remove collectible notes, their sounds and the screen-clearing wave.
- Let a full Flow ring absorb one hit.

Playtest of `6a31cd3`: no marker should show the way out and nothing should chase the player all song. The level needs a beginning, a middle and an end, and its tempo must follow the song.

- Remove the route marker and the Needle. The hole in the attack and the melody are the only hints.
- Choose a stretch of song that opens low, peaks late and comes down.
- Drive shot speed, strike rate, density, route size and stage light from one heat curve.
- Bring enemies in one by one after the opening, in bars where the machine rests.
Playtest of `d85c84a`: the Equalizer is good, the other machines are not there yet and the game should react to the music much more. Measured cause: columns hit the player on the beat, but rings and curtains arrived at random moments.

### 2. The danger lands on the beat

- Move every shot in steps, so the world lunges on each beat.
- Pick shot speeds that reach the opening exactly on a step.
- Turn the arena into a record whose slices burst on the beat.
- Give each drum its own attack: a jumping kick wave, crossing snare cuts and hi-hat rain.
Playtest of `a403b4f`: stepped shots do not tire the eyes, but the drums still felt stiff. The kick wave needed two seconds to reach the player, too long for the ear to connect it to a kick.

- Turn the kick into a solid shock that slams at once and walks one zone closer on every beat.
- Punch the camera a little on real kicks.

### 3. A living stage

- Let the walls breathe with the bass, close in before the song opens up and let go on the rise.
- Freeze everything in short gaps of the music. Nothing hurts until it returns.
- Draw the sung melody as a light that pays Flow to those who stay near it. It is not a sign for the safe way.

### 4. Song signature and drop escape

- Give every song its own bullet pattern: the melody draws the outline, the drums choose the arms and the mix picks the family.
- Introduce it plainly, add layers as the song heats up and combine it with a second pattern at the climax.
- Scroll the arena for one scene, twice in long songs, with gates that arrive on beats. Nothing chases the player.
- Make the flight harder: gates follow faster, some openings slide and the song's shots stream between them.
- End the climax of 5-star songs with a medley of all machines.

### 5. AI level designer

- Propose machines, routes and elements per section, test them with bots and keep the best level per recording.
- Score music fit, target difficulty, variety, returning phrases and visual simplicity.
- Show the number of drafts and the reason for the choice on the preparing screen.
- Confirm finalists with simulated players that did not take part in the search.

### 6. New machines

- Strings: the song plucks bands across the room and the player jumps between them.
- Laser show: beams turn with the route and burn on the beat.
- Cast three of five machines per song from its mix.

### 7. Cover and spotlight

- Cover: a wave sweeps the room and only the shadow of a block is safe. Used blocks break.
- Spotlight: in a calm scene only the moving light is safe on the beat.
- Let the designer place all special scenes, at most two kinds per song.

### 8. Fighting back

- Lure homing shots into enemies. A hunter mistakes the player for the enemy next to them.
- Clean scenes crack the machine and enough cracks break it at the climax.

### 9. Play screen

- Song palette, lives around the ship, thin progress line and stronger moments.
- Result screen with a heat map of the run. It lives in our own flow until we agree with Ad2rien5.

### 10. An AI that knows the player

- Estimate personal risk per machine across runs and design the next level with it.
- Compare it with the default on unseen artificial players. It brings the weak machine earlier and calmer, but lands farther from the target difficulty (0.52 against 0.36 hits per minute), so it stays off until Settings switches it on.

### 11. Strikes that play the song

Playtest of `7147cdf`: cover and spotlight are clear, breaking the machine and the Strings are easy. Some songs looked random or out of time, and the game led the player too much. Measured cause: strikes filled the room and left one hole (98% of Equalizer strikes), so they could not come often and 81% of strong drum hits had no answer.

- Trial with the Equalizer and the Drum Kit: many small strikes play the repeating drum pattern of the scene and only fills bring the big one.
- Leave two ways open. The second is narrower and closer to the machine, is never marked, and near strikes pay points and Flow.
- Playtest: the chorus changed the game, but not enough, and the game still chose the way.

### 12. The machine plays the song with bullets

Measured cause: shots were erased around a hidden way, so the player only followed the hole. In hot scenes fewer than 10 shots were flying about half of the time.

- Give kick, snare, hi-hat, melody and bass their own shots on every machine, and never cut a pattern again.
- Verse, build, chorus and bridge play different instruments. Everything hangs in the air for one beat before a chorus.
- Smaller contact point and half speed while Shift is held.
- Prove with a space-time search that at least 30% of the room stays reachable at every moment (`fair.lua`).

### 13. A duel with the music

- Every mode and star has its own number of shots in the air. The song sets the rhythm, no longer the crowd.
- Four attacks look for the player: snares fire an aimed fan, hats a stream that follows, long notes a hunter and the chorus a closing ring.
- Relaxed, Normal and Hell in the menu, with their own records. The first start is Relaxed.
- Grazed shots wait for the next beat, fly back and hit the machine on the beat after it. Hits in an opening bar count twice.
- A hit clears the shots nearby and marks the shot that caused it.
- Playtest: no. Shots left on the beat but passed the player at random moments, they touched the ship without hurting it, and long stretches asked for no move.

### 14. One step on every beat

- The room is one big equalizer. Strikes are called in amber and land exactly on a drum: kicks raise columns, snares close rows, long notes ride a bar across the room, a bass drop closes half of it.
- Every strike covers the place where the player stands. Two of the same kind close each other's gaps.
- What is drawn is what hits. The ship is small, its hull is its hitbox, and it turns to glass while it is safe.
- The earlier machines, shots and enemies stay in the code (`classic`) and in the tests, but the game does not play them.
- Playtest: no. The feeling was meant, not the columns. The game has to stay a bullet hell.

### 15. Shots that jump with the music

- Kick, snare and melody each have a clock that moves only when they sound. Their shots jump one step and hang until the next hit. A silent instrument borrows the strongest sound after 1.2 seconds.
- All five machines are back with their own patterns. A verse is one instrument, a chorus is two at a time.
- The first row flies through the player, the next one through the gaps it left. A hunter hops after the player in the chorus.
- Big strikes are accents only. Every machine has its own, on fills, chorus entries and every second or fourth bar.
- Shots hit exactly as large as they are drawn. Clean bars fill the shield, near misses do nothing.
- Playtest: no. Rows aimed at the player looked random, the next row closed every gap, even Relaxed was too much, and one idea carried the whole game.

### 16. A show of changing scenes

- Scenes last 8 to 15 seconds and have one idea each: drum kit, equalizer, record, strings, lasers, gates, cover, spotlight or bullet rain. The sound of the scene picks it, no idea follows itself, and a chorus keeps its own.
- Strikes repeat the drum pattern of the bar and walk through the room in a fixed order. Nothing is aimed at the player.
- A strike leaves about half the room and a second way out. Relaxed calls it 1.4 seconds early and strikes at most every 1.3 seconds.
- Bullet rain uses one instrument and keeps one wide, sliding lane open. It is at most a third of the scenes.
- After a hit the next strikes stay away. On Relaxed a clean scene gives one life back.
- Playtest: no. Bullets were left in one scene out of eight, so it was no bullet hell any more.

### 17. The song is a boss fight

Every round so far answered the last complaint by turning the whole game around. From here on the kind of game stays, and each round changes only the one thing that hurts most.

- Four of five scenes are a named bullet pattern: Spiral, Shockwave, Curtain, Weave and Crosslight. Gates, cover and spotlight are rests and come once at most.
- A pattern is one shape and one needle aimed at the place where the player stood. A drum sends a full wave, a soft step a thin one.
- All shots fly one step per beat, most of it on the beat, so they also pass the player on the beat.
- Close shots fill the ring around the ship. When the song opens up, the power hits the machine and every shot turns into points.
- The result screen counts clean patterns and keeps the best try, also for lost runs. R starts again at once.
- Playtest: much better. This version is the base for everything that follows.

### 18. The Director answers

- A trained model and a memory of earlier runs choose for every scene: calmer, fuller, or more aimed shots for somebody who waits.
- Playtest: not noticed. Only the aimed shots were felt, and they looked like all the others. The change came together with a new pattern, so there was no before and after, and its reason was one small line at the bottom edge.

### 19. The machine watches, then answers

- Decide inside the scene, on the bar where the pattern turns, about three seconds after it starts.
- Give the machine an eye that follows the player and changes at the decision, with a sound and a large line.
- Replace the extra aimed shots by a ring that closes the place where the player waits. It never follows.
- Calm and grow change more than before.
- Playtest: good. The next wishes were more music in the play and a Drop that is not empty.

### 20. Every instrument plays its own notes

Measured cause: three of four waves left in even steps, and only a third of the bass notes had a wave.

- The waves leave on the notes of the instrument that owns the scene, and the machine moves with them.
- The Drop gets columns of notes between its gates and a tunnel in the colours of the song. The first draft hit players three times as often as other scenes, so its shots stand wider and keep away from the gates.
- Train the tree again, because the new rhythm made it expect too many hits.
- Playtest: not bad, but most of the Drop could be passed without moving, and all songs felt like shades of one game.

### 21. Songs with attacks of their own

Measured cause: 25 of 32 songs used the same five patterns, and on Relaxed 84 percent of all gates in a row could be passed from one place.

- Every gate lies beside the one before it. None can be passed from the same place as its neighbour any more.
- An evolutionary search designs a main theme and a chorus theme per song. Three contrasting songs try it first.
- The first themes flew as single dots and looked random. Shots now fly in short strokes with clear distance between waves, and the search measures how easy the lines are to read.

### 22. Every song its own fight

Playtest: liked, but only three songs had it, there was too much noise, and people will bring songs of any kind.

Measured cause: of the shots of the known machines only 3 to 19 percent flew next to others of their own wave, and two to three kinds of danger ran at once.

- The known machines fly in short strokes, too. Now 74 to 97 percent of their shots read as part of a line. Aimed shots stay silent while a big strike is called.
- Songs are told in acts, with a plain opening and a breath after every peak.
- All bundled songs have attacks of their own. New songs are designed in the background while a screen shows the search.
- Without the full analysis the game heard no voice at all. A light ear now tells it from the music.
- With all songs designed, Hell got too hard: 26 of 128 simulated runs were finished instead of 63. Its own attacks are slower and wider now, 26 of 64.
- No attack closes the last way out, on 32 varied songs, in three modes and with all four answers of the Director. 85 percent of the waves leave on a note.
- The compiler of Lua made the search faster but crashed LÖVE on a Mac with Apple Silicon, so the game leaves it as LÖVE sets it.
- The Drop sends notes through the gate before them. The best place to stand still is hit 1.3 times on Relaxed. The goal was two, but its gates are wide on purpose.

### 23. The mind game

Playtest: the enemy should sense the player, and the player should be able to predict the enemy.

- The machine learns which way a player flees, from their place and their last move, and remembers it across runs. It replaces the frequent aimed shots and the trap for a waiting player.
- It first closed only the place it expected. Simulated players mostly stayed near their place, so 90 percent of the guesses missed and paid out power. Now a claw covers the place of the player and the expected way together.
- Predictions get 32 to 36 percent of the moves of players without habits right, where chance is 25. A player with a habit is predicted far better, and one who breaks it gets away.
- A wrong guess gives power, three in a row stun the machine for a bar.
- The Director lost its hunting choice and was trained again on 46 songs with their own attacks. Its Brier score on unseen songs is 0.220 against 0.236 for guessing the average, a clearer lead than before.
- A guess that showed itself early forced the Director to decide too soon. Now it waits for its own moment.

### 24. Longer songs, more attacks, and a dance

Playtest: hardly a change was felt, some songs were easy even on Hell, some levels were very short, and songs repeated each other.

Measured causes:

- Songs with one star played only 60 to 90 seconds, even of a four-minute recording.
- On Hell the attacks of a song stood as far apart as on Normal. Simulated players were hit 0.9 to 8.1 times per minute, and on some songs less often than on Normal.
- All shots flew straight. However different the attacks were on paper, they moved alike.

Changes:

- A level is most of the song, whatever its stars.
- Every song is fitted to each mode by simulated players.
- Waves turn, come back, wait in the air, wind and curl. A flight that opened every stroke like a fan was removed again, because its lines dissolved into single dots.
- Every song has a third attack, and the known machines visit only once.
- Flying with the melody fills a ring that clears the shots nearby.
- A good guess of the machine is told to the player as well, not only a wrong one.

Results on 46 songs:

- The median level lasts 186 seconds.
- Simulated players are hit 3.4 to 7.2 times per minute on Hell, and more often than on Normal on every song.
- They finish 2 of 64 runs on Hell, where it was 26. Whether that is too much has to be told by people.

### 25. Songs that look different

Playtest: every part should become better still. Pictures of two songs side by side showed why the last rounds were hardly felt. The attacks differed, but all of them were the same pink dots from the same ring with an eye.

- Drums send cogs, the bass blunt blocks, a voice drops, keys and strings gems. The head keeps its pink and its size, because it is what hurts. The tail is light in the color of the song and grows when the shots jump.
- The machine of a song has one of five frames after the loudest layer and one of five pairs of limbs after the second. The melody sets the length of its pipes, horns or crest.
- It plays every wave with a limb and is thrown back by it. Nine plates of armour replace the ring that showed its life.
- Nothing about contact, attacks or difficulty changed, so the Director was not trained again.

### 26. Time to see an attack

Playtest: too many sequences. Before an attack made sense or a choreography could be seen, the next one came.

Measured cause: a song changed its attack about 15 times in three minutes. Each one stayed for 12 seconds, and the answer of the Director and the change of scene took their part of that.

- Pieces of the song that belong together are joined. An attack stays for 25 seconds on the median and only ends where the music changes.
- It tells a story in four parts: plain, one thing turned, both together, in full. A big strike ends the first half and another one the scene.
- Rests come less often and never cut a short piece out of the song.
- Some patterns fell silent for up to six seconds while their instrument rested. Soft waves on the beat now carry them on.
- Lives come back for 12 seconds without a hit, because a whole scene is too long to ask for.
- All 46 songs were fitted to their modes again, and the Director was trained again. It now learns hits within ten seconds, which means the same in every scene.

### 27. Every song gets a peak of its own

- Once per song the machine falls silent, and a seal in the shape of the melody sends up to four figures from the middle of the room. Before, the figure only followed a blow for a second.
- The room of a chorus has other colours, another skyline and a floor that runs the other way. The change spreads from the machine.
- Both machines now come together only in the last hot scene. The peak before belongs to the great moment.
- All songs were fitted again. The Director was not trained again, because its scenes and choices are the same.

### 28. One gauge, a blow that is seen, and a body that reacts

- Close shots, steps in time, a fooled machine and time without a hit fill one ring. The second ring of dots and its wave are gone.
- A full ring fires on the beat by itself. The figure of the song flies to the machine, takes the shots nearby along and hits on the next beat. A shield for one hit stays.
- The machine bends to the place it bets on, lunges when it was right, stumbles when it was fooled and hangs down while it is stunned.
- Before, all power waited for a drop, so in many songs nothing answered the player for minutes. Now simulated players who never dance strike 0.7 to 1 times per minute, and one who always dances 1.9 times.
- The songs were not fitted again, because the hits per minute stayed the same.

### 29. A tutorial that is the game

The tutorial still showed the shots of version 17 in an empty room without music. Nobody could learn the ring, the dance or the guess of the machine from it. Now it is a real fight against Nova Protocol, a bundled song of our own at a steady 120 BPM, on Relaxed.

- Six lessons, one deed each: dodge, fly close, dance, strike back, fool the machine, take the drop. A lesson repeats a few bars of the song until the deed is done, and always ends on a bar line.
- The deed counts, not the time. Standing still never passes the lessons about the dance and about the guess.
- Only what the lesson is about comes: the big strikes wait for the last one. Nobody dies.
- One line below the arena says what to do. In the lesson about the guess it names the way the machine bets on. Arrows at the ship appear only in the dancing lesson, never in a song.
- A simulated player who does what the text says needs about 90 seconds.

### 30. A calm picture and a full sound

Looking at the pictures and the numbers again showed what did not work:

- Simulated players who dodge were in step on 2 to 11 percent of the beats, while 28 arrows filled the room and looked like shots. The dance and all arrows are gone. The melody still pushes the patterns.
- `READ YOU`, `MISREAD` and the names of the attacks covered the ship and the shots. One line below the arena is left, and the body and the sounds of the machine tell the rest.
- The song stopped with a cut when a run ended. Now it slows down or fades out, and it closes like a filter before a drop.
- Over Bluetooth even a perfect attack looks wrong. The settings now correct the delay.
- The attacks of version 17 and their tests were removed. The plans and runs of 16 songs on two modes stayed exactly the same without them.

### 31. The strike belongs to the player

Until now the player only dodged. The counter-blow fired by itself, so there was no moment to take part in the music. Bullet hells solve this with a bomb whose time the player chooses, and in Cattle Crisis one gauge is both the attack and the shield.

- Space strikes with a full ring, twice as hard on the beat. Kept, the ring takes one hit. Saved, it doubles at the drop. The free shield after every blow is gone.
- With the old gauge a ring filled every 80 seconds, too rarely for the only thing the player does. Now it is about every 30.
- The rim of a gate gives power, so a drop is more than a safe path.
- Three stars per song and mode replace the rank, the five numbers and the impossible "15 / 8" of the result screen.
- The machine could only break at one moment. In some songs that came early, and all later damage was lost. Now a strike can break it until the end.
- The tutorial teaches the strike and waits for one on the beat.

### 32. Hear it, learn it, fit it

After playing: gathering power meant taking hits, the drums could not be heard in the play, no pattern stayed long enough to be learned, and dodging did not flow.

- Power came from flying close, and time without a hit filled a ring in about two minutes. Now every beat fills it, in 23 seconds. A hit takes nothing away.
- Waves followed the notes of an instrument, with soft waves in every gap. Only 20 to 60 percent left on a loud drum, and no bar was like the one before. Now a phrase of a few bars repeats exactly and leaves on the loud drums, and the soft waves are gone except on Hell.
- The way through ran after the melody at a speed limit and could turn with every wave. Now it swings out and back once per phrase.
- A part changed one to two things at once. Now it is always one, and most phrases are heard twice before.
- In the saved runs of the author the attacks of the songs hit 39 times where 10 were expected. The simulated players were far too good, so Relaxed and Normal were too hard for people. A newcomer who makes the same mistakes now sets both modes.
- The first newcomer ran into the marked claws all the time, 40 to 60 percent of its hits against 8 in the real runs. Balancing with it would have made the wrong thing easier.
- The first phrases left pauses of up to 17 seconds where bar lines of a song were lost. Such a bar now counts as several.
- The songs were fitted and the Director was trained again. A newcomer now finishes 86 percent of the songs on Relaxed and 43 on Normal, instead of half and none.

### 33. The machine sings

After playing: too easy, on Relaxed and on Normal, and the question how the kind of music, its notes and its words should shape a level.

- One personal factor for two modes had been pulled to its calmest limit by hits from an older, harder game. Every mode has its own now and starts in the middle.
- Words are not needed. Open speech models get about every fourth word of a song wrong, and words on the screen distract. Syllables, held notes and breaths can be heard in the voice layer that was there all along.
- The first sung lines leaned left and right by turns and looked random. Now the melody glides from stroke to stroke and a thin thread holds the line together.
- Genres are not named. Five measured traits shape phrases, fronts and contrast.
- At the climax the two themes took turns and the known chorus was lost. Now it keeps its rhythm and gains one wave.
- The first fit left Normal as easy as before, 43 percent for a newcomer. It was fitted again to a higher target.
- The Director was trained again and did not beat the old model on unseen songs, so the old one stayed.

### 34. A game around the songs

The fights were there, but nothing around them said where to go next.

- The campaign was a grid sorted by difficulty. Now it is a road through four cities, and every boss tests the idea of its city. Nothing is locked: a course demo and a player with one favourite song would both lose by that.
- Simulated players tried the four tasks. Practised ones do all of them. The newcomer fails the one that asks for patience on Relaxed, because it strikes as soon as it can. That is what the city wants to teach.
- Going back to a checkpoint also brings back the easy bars before the hard part. Practice repeats only the bars with the most hits.
- To eyes that see red and green alike, danger and help looked almost the same: a distance of 38 (deuteranopia) and 50 (protanopia) in a simulation. One matrix for all colors washed out either the danger or the warnings. Moving the hues one by one brings them to 107 and 81. Danger and warning come a little closer in the first case, 43 to 36, so their shapes still have to tell them apart. For eyes that do not see blue the normal colors are the better choice.

### 35. Even motion and the whole window

After playing: the game froze for a moment now and then, and the screen should look different.

- Measured first, in the real game: a picture costs about 3 ms, so the game was not too heavy. The clock was the fault. The sound card moves in steps of 10.7 ms and the world followed it. A clock of its own now runs evenly.
- Everything stood still for up to 0.8 seconds before a chorus, on purpose. It looked like a hang. Now it slows down.
- The search for a way out took up to 13 ms in one picture whenever the machine aimed. It now only follows the rim of the places that can be reached. All 745 answers stayed the same.
- Letters were painted the first time a message showed, about 5 ms in the middle of a run. They are ready before the menu now.
- The analysis of a new song ran next to the first run at full priority. It now gives way.
- The panel, the frame and the black bars are gone. Lives and power are at the ship, where the eyes are.

### 36. A model for real notes, tried and left out

MuScriptor small writes down the notes of every instrument. It would have to beat today's analysis to be added. Tried outside the repository on five synthetic pieces with known notes and on 25-second clips of 16 free songs, among them metal, hip hop, funk, ska and rock.

- On the synthetic pieces it was clearly better at melodies on separated stems (F1 0.65 to 0.95) and at snares and hi-hats in the full mix.
- On real recordings it was not. The table shows the agreement with the sound attacks of each stem, as a mean over the clips where the stem is loud enough.

| Layer | Clips | Today | Model | Model better in |
| --- | ---: | ---: | ---: | ---: |
| Drums | 11 | 0.89 | 0.74 | 2 |
| Bass | 11 | 0.59 | 0.47 | 7 |
| Other instruments | 16 | 0.62 | 0.70 | 9 |
| Voice | 3 | 0.50 | 0.28 | 1 |

- It sometimes finds nothing at all, such as the voice of a rap song or the bass of a hip-hop song, and sometimes writes thousands of notes for 25 seconds.
- The measure favors today's analysis: both listen for sudden sound, and today's threshold was chosen per clip. The real notes of the recordings are not known, so pitches could only be checked on the synthetic pieces.
- The gain for the other instruments is too small and uneven to ask every player for a second environment, a download of 412 MB and an account.

### 37. A small model for one layer

Basic Pitch is 0.2 MB, free to use (Apache 2.0) and needs no account. Tried on the same clips, on the separated stems. One setting for all songs, chosen each time without the song it is scored on.

| Layer | Clips | Today | Model | Model better in |
| --- | ---: | ---: | ---: | ---: |
| Other instruments | 16 | 0.60 | 0.69 | 12 |
| Bass | 11 | 0.57 | 0.43 | 3 |
| Voice | 3 | 0.49 | 0.31 | 1 |
| Melody, synthetic | 5 | 0.56 | 0.73 | 3 |

It passes for the other instruments only and never came back empty or with thousands of notes. A clip of 25 seconds takes about a second. Its pitches are not reliable when several instruments share a stem (0.23 to 0.39 right on three of the five synthetic pieces), so only the moments of its notes are worth using.

### 38. Rooms and notes together

The arena and the notes of Basic Pitch went in as one step.

- The rooms were first too large and too faint to be felt. They are smaller now, dark outside, with a bright wall.
- Rooms did not make standing in a corner a plan. Bots in a corner took more hits than before, 10.6 instead of 8.6 per minute on Normal. A good player took slightly fewer.
- The notes alone hardly moved the big waves, 0 to 5% of them in most songs, because waves already follow the clearest sounds. Nobody would have heard that. So where nobody sings, the guitars, keys and strings now play their own lines of shots, as the voice does where somebody sings.
- The game runs the model without the package around it, on the layer of the other instruments. On the same 16 clips that scored 0.72 against 0.60 of the earlier way, better in 13.
- The first version of the training script did not find the beats and notes that lie next to a local map. It does now.
- The Director was trained again on these levels and was worse on unseen songs, 0.2020 against 0.1944. The older one stays.
- Linux crashed twice in about 70 automatic runs while the attacks of a new song were designed. The memory image showed the fault inside LuaJIT, called from code it had compiled itself. The game now runs without that compiler everywhere, as it always did on a Mac.

## Version 17

### Version 17 timing checks

Beat This! ran on 32 local recordings. The game used 24 new grids and kept eight stem grids. Across complete recordings the selected grids contained 15,302 beats, compared with 11,947 previously. The mean per-song share of beats within 50 ms of prominent broadband attacks was 67.48% for the stem grid, 64.86% for Beat This! alone and 67.50% after selection. Selection uses that same proxy, which cannot validate the choice independently. More detected beats can also indicate a switch to double time.

On an independent 120 BPM synthetic click sequence, one-to-one F1 within 50 ms was 0.989 for beats and 0.667 for downbeats. All-In-One ran on eight 30-second excerpts. Six included a segment of 70 ms or less. A full-track attempt approached the disk reserve and was interrupted. No excerpt became a live section map. The benchmark uses local phrases throughout.

The selected levels spent 43% of their time in the inferred Chorus phase. Peak exits triggered 106 three-second recovery windows. Existing groups can remain active during those windows. Crystal rain has at most 18 columns so its initial center spacing stays at least 64 units across the arena.

### Version 17 local benchmark

Using 32 four-stem charts, eight bots and three starts per chart produced 27,650 completed attack examples. The depth-six tree fitted on 20 tracks scored 0.0767 Brier on six test tracks against 0.1007 for constant risk. Six separate validation tracks selected the depth. The shipped model was refitted on all 32 tracks. Difficulty tuning considered aggregate bot results across the collection. Treat the results as regression checks. An independent gameplay study would require new recordings and human players.

The delayed bot finished 85/96 attempts, up from 66/96 in V16. The levels now last 70.32–289.64 seconds and the bot uses the actual warning timestamp. The changed windows, rules and observations prevent attributing the difference to training alone. Stationary and corner policies both finished 0/96. The delayed policy encountered at least eight families per run. In six attempts a family still exceeded 30% of accepted attacks.

| Stars | Delayed bot clears | Mean hits |
| --- | ---: | ---: |
| 1 | 24/24 | 1.3 |
| 2 | 29/30 | 2.0 |
| 3 | 14/15 | 3.3 |
| 4 | 10/15 | 4.2 |
| 5 | 8/12 | 4.2 |

The three- and five-star clear rates exceeded the initial targets. The small samples warrant human testing before increasing pressure. In a separate invulnerable traversal the release tree scheduled 1,800 impacts, all within 50 ms of a chosen beat. The harness verified 147 target locks and counted up to 135 live projectiles. Consecutive attacks repeated in 5.4% of cases. No damaging groups were active on 23% of frames, above the 15–20% rest target. This checks simulation timing against its own grid. It cannot measure output latency.

Eight tracks passed short muted and audible playback checks. The 200-projectile stress loop averaged 58.97 FPS with a worst sampled route search of 28.54 ms. The stress case exceeds the normal 170-shot limit and can miss the 60 FPS frame budget.

### Version 16 local benchmark

All 32 recordings used four stems. The 20/6/6 split yielded 28,232 examples in total. Depth 6 achieved a held-out Brier score of 0.0681 against a constant 0.0846. The release tree was refitted on all 32 songs. The selected levels ranged from 66 to 245.52 seconds.

Completed attempts out of 96 per policy with each version's evaluation tree and three initial positions per song are shown below. Window lengths changed between releases. The comparison cannot isolate training effects.

| Policy | v15 | v16 |
| --- | ---: | ---: |
| Stationary | 0 | 0 |
| Corner | 0 | 0 |
| Circle | 1 | 0 |
| Aggressive | 52 | 26 |
| Guided | 58 | 51 |
| Cautious | 52 | 43 |
| Delayed | 83 | 66 |
| Grazer | 65 | 36 |

The delayed policy finished 22 of 30 difficulty-three runs. It encountered at least seven families in each attempt. In eight of 96 runs a family exceeded 30% of accepted attacks. This diversity target remains open. The two most frequent families accounted for about 33% of groups combined, down from about 64%.

The release tree produced 2,224 scheduled impacts on 31 reliable beat grids at 60 Hz. All appeared within 50 ms of a grid beat. The harness also checked 216 locked target crossings across all tracks. The remaining song used transient timing. This measures simulation accuracy, not device latency or player perception.

A macOS LÖVE stress loop drew 200 projectiles and ran a route forecast every 15 frames. Over 300 measured frames it averaged 59.99 FPS with a maximum sampled forecast time of 9.92 ms. This synthetic load exceeds the normal two-group cap. The window had previously been throttled to 30 Hz. After 20 consecutive slow presentation intervals during play, macOS pacing temporarily switches to a 60 Hz software limit. The previous window setting returns on leaving play.

Eight local tracks passed short muted and audible playback checks. A human listening comparison remains necessary to assess fairness, rhythm prediction and replay appeal.

## Survival, versions 8 to 12

The first game mode. `love src/game --legacy` and V still open it for the regression tests.

### Rules

Survival wins the run. The optional boss adds a reason to take risks during the last energetic passage. Its 100 HP fall by 20 per landed counter. Defeating it awards 2,500 points. A timeout ends the fight without that bonus.

| Action | Result |
| --- | --- |
| Walk | 625 world units/s. Shift reduces speed to 45% |
| Dash | 0.15 s of invulnerability, 1.2 s cooldown |
| Good | Within 160 ms, cooldown 0.8 s, 120 × combo near danger |
| Perfect | Within 90 ms, cooldown 0.6 s, 300 × combo near danger and a 100-unit clearing pulse |
| Near miss | Leave the 20-unit margin outside the hitbox for 50 × combo, once per shot |
| Hit | Lose 20 HP, reset combo, 1.5 s grace |

Timing windows shrink to at most 45% and 25% of a fast beat. Risk requires a nearby projectile or a pending area strike. Safe dashes give no points. Grazes raise the multiplier by 0.2 up to 5×. After three seconds without risk it falls by 0.3 per second. Passive survival earns eight points per second.

Amber shows future danger, pink shows live shots, mint identifies the player, purple marks launch points and gold highlights close escapes. A shrinking ring locks onto a stationary position. Walk outside before the flash. Silence suspends danger and leaves movement available.

### Architecture

```mermaid
flowchart TD
    File[Library or local audio] --> Worker[Decode and analyze]
    Worker --> Cache[(Versioned local chart)]
    Cache --> Events[Validate timeline]
    Events --> Schedule[Schedule by beat and phrase]
    Source[Audio source time] --> Beat[Tempo and energy]
    Beat --> Arena
    Schedule --> Arena
    Input[Movement and dash] --> Arena
    Arena --> History[15 second history]
    History --> Utility[Rank attacks]
    Utility --> Safety[Forecast routes]
    Safety --> Warning[Freeze launch positions]
    Warning --> Arena
    Arena --> UI[Render and feedback]
```

The audio source owns elapsed time. The arena advances at most 1/240 second per simulation step. A seek starts a fresh arena and skips elapsed launch times. The worker sends fractional progress, an error string or a decoded result. Only the main thread builds playback sources.

Automatic charts set `survival` and `director`. Each arena owns its history, shot arrays and collision state. Practice stores immutable launch copies per wave ID for comparisons. Steering and player-dependent hazards can still differ after launch. Manual JSON keeps authored patterns and uses the legacy steering manager. AI Lab retains the original steering sandbox.

Scoring keys include the content digest, chart version and difficulty. A new analysis version leaves old scores and caches in place. Local links never belong in the repository.

### Director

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

### Analysis

1. Decode locally. Cache validated chart JSON using SHA-256, genre and analysis version 9. The digest only identifies a cache entry and score. On cache hits recompute visual envelopes and rests.
2. Sample 10 ms frames. Two filters split low, middle and high energy. A 256-point Hann-windowed FFT measures positive spectral change. Combine it with weighted band changes to find onsets with a 150 ms refractory period.
3. Estimate pulse spacing with onset autocorrelation over eight seconds, moving two seconds per estimate. Accept 60–180 BPM candidates with at least 35% onset support. Briefly carry the last reliable estimate and suppress likely octave jumps. Otherwise use energy and separated onsets.
4. Classify energy transitions. Compare normalized RMS and three band averages to reuse similar phrase IDs. This is a timbral similarity heuristic. It does not identify lyrics, instruments or exact chorus boundaries.
5. Schedule volleys on a subset of beats. Fill long gaps from audible attack templates. The Director chooses directions and forms at warning time. Local tempo and energy drive cruising speed up to 1.65×. Short pulses can reach 2.5×. Player velocity stays constant.
6. Very low energy lasting at least 250 ms freezes danger. Thawing grants 150 ms of grace. A track with no audible events is rejected.

F2 shows tempo, relative speed, confidence and band activity. Confidence describes the last stored tempo marker, not a calibrated probability. Changes to feature extraction require a cache version bump.

### Chart format

Export a nonempty JSON array sorted by time, as in [Orbit Shift](../src/game/assets/orbit.json).
The minimal format remains supported.

```json
[
  {"time": 0, "type": "seek", "intensity": 0.6, "parameters": {"bullet_count": 8, "speed": 150}},
  {"time": 3, "type": "explode", "pattern": "burst", "duration": 4, "warning": 0.6, "direction": 1.57, "intensity": 0.9, "parameters": {"bullet_count": 24, "speed": 220}}
]
```

Time is seconds from track start through duration. Use a steering name
from the table, or `bass_explosion` as an alias for `explode`. Intensity
is 0–1, count is 1–64 and speed is 1–600 px/s before difficulty scaling.

Alternatively wrap the array in an object with an `events` field.
Optional metadata includes `bpm`, sorted `beats` in seconds, `director`
and `boss` booleans. Explicit beats enable timed dashes. Imported charts disable Director overrides. BPM alone sets cruising speed. Optional sorted arrays `tempos` and `sections` describe local changes. Each entry has a `time` in seconds and either a `bpm` (0 for energy only) or a `kind` (intro, build, drop, breakdown or finale). Boss mode requires at least 35 seconds and replaces events
starting in the final 35 seconds. See [Nova Protocol](../src/game/assets/nova.json).

Built-in and automatically analyzed tracks use section-dependent spacing.
External charts retain their authored times unless they opt in with `sync: true`
and at least four beats. Optional `accents` contains one object per beat with
`strength` from 0 to 1 and `band` set to bass, mid or high.

Optional event fields

- `pattern` selects ai, burst, spiral, laser, rain, wall, gate, tunnel, crossfire or ring.
  Explicit patterns override steering. Default is ai except explode uses burst.
- `duration` is 0.1–30 s (default 4). Laser exposure is capped at 0.4 s.
- `warning` is 0–5 s (default 0.6), clipped to track start.
- `direction` sets the initial radial angle in radians.

Waves coexist until expiration. The song clock drives simulation with
substeps no longer than 1/240 s. [rxi/json.lua v0.1.2](https://github.com/rxi/json.lua/tree/v0.1.2)
is vendored with its MIT notice.

### Benchmark

The Python harness copies the game into a temporary directory, substitutes keyboard input and uses the separate musigame-benchmark save identity. Optional local files receive an additional full-duration invulnerable simulation. It prints the track name, beat count, four corner hit counts, dodge and random survival seconds, then latest first corner hit. The random policy uses deterministic oscillating inputs for repeatability. The dodge bot projects visible shots 200 ms forward and evaluates eight directions at 10 Hz. It never dashes.

#### Normal difficulty, macOS, LÖVE 11.5

The 8.0 baseline at commit 177802d used the three original timing maps without decoded frequency envelopes. Seven of twelve stationary corners survived 60 seconds untouched. In 9.0 the three real mixes ran through automatic analysis with their linked genre. All twelve stationary runs took five hits. The change includes both scheduling and targeting. This comparison does not isolate a single algorithm.

| Track | Dodge seconds | Random seconds | Latest first corner hit |
| --- | ---: | ---: | ---: |
| Thunderstruck | 60 | 33.29 | 5.68 |
| Believer | 60 | 18.78 | 5.66 |
| Şımarık | 60 | 20.68 | 5.01 |
| Mountain King | 60 | 60 | 5.33 |
| Turkish March | 60 | 27.10 | 5.61 |
| Can Can | 60 | 31.24 | 4.81 |
| Cipher | 60 | 41.48 | 5.63 |
| The Complex | 60 | 17.53 | 5.22 |
| Nova Protocol | 60 | 23.33 | 5.00 |
| Orbit Shift | 60 | 23.33 | 5.00 |
| Neon Transit | 32 | 27.73 | 5.00 |
| Pompeii | 60 | 54.70 | 5.53 |
| 2012 | 60 | 22.06 | 5.03 |
| Monkeys Spinning Monkeys | 60 | 26.45 | 5.04 |
| Cloud Dancer | 60 | 19.05 | 4.94 |
| La Cucaracha | 60 | 22.99 | 7.57 |
| The Entertainer | 60 | 22.73 | 5.39 |

Each observation ends at 60 seconds or the end of the song. Neon Transit lasts 32 seconds. All 68 stationary runs lost five lives. Dodge completed 17 of 17 windows and averaged 58.35 seconds versus 28.97 seconds for random movement. La Cucaracha exceeded six seconds on the source clock. Inspect rests before interpreting elapsed time as active time. A one-minute bot run cannot measure enjoyment, whole-song difficulty or rendering FPS.
