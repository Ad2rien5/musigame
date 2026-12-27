# To do

Version 18 writes the way out first. The song composes an escape path, then attacks close everything around it. Each stage below ends with a playtest, and the next one waits for its result.

Playtest of `9093b0a`: the Drum Kit felt scattered, some attacks showed no way out, note sounds were unpleasant and turning shots into collectibles weakened the escape.

## 1. One readable shape at a time

- [x] Compose a route from melody, energy and beats. It never needs more than 70% of the player's speed.
- [x] Build four attacks around it: the ring, the columns, the kick ring and the hi-hat curtain.
- [x] Let one drum own each bar. The others only play along.
- [x] Remove collectible notes, their sounds and the screen-clearing wave.
- [x] Let a full Flow ring absorb one hit.

Playtest of `6a31cd3`: no marker should show the way out and nothing should chase the player all song. The level needs a beginning, a middle and an end, and its tempo must follow the song.

- [x] Remove the route marker and the Needle. The hole in the attack and the melody are the only hints.
- [x] Choose a stretch of song that opens low, peaks late and comes down.
- [x] Drive shot speed, strike rate, density, route size and stage light from one heat curve.
- [x] Bring enemies in one by one after the opening, in bars where the machine rests.
Playtest of `d85c84a`: the Equalizer is good, the other machines are not there yet and the game should react to the music much more. Measured cause: columns hit the player on the beat, but rings and curtains arrived at random moments.

## 2. The danger lands on the beat

- [x] Move every shot in steps, so the world lunges on each beat.
- [x] Pick shot speeds that reach the opening exactly on a step.
- [x] Turn the arena into a record whose slices burst on the beat.
- [x] Give each drum its own attack: a jumping kick wave, crossing snare cuts and hi-hat rain.
Playtest of `a403b4f`: stepped shots do not tire the eyes, but the drums still felt stiff. The kick wave needed two seconds to reach the player, too long for the ear to connect it to a kick.

- [x] Turn the kick into a solid shock that slams at once and walks one zone closer on every beat.
- [x] Punch the camera a little on real kicks.

## 3. A living stage

- [x] Let the walls breathe with the bass, close in before the song opens up and let go on the rise.
- [x] Freeze everything in short gaps of the music. Nothing hurts until it returns.
- [x] Draw the sung melody as a light that pays Flow to those who stay near it. It is not a sign for the safe way.
- [ ] Playtest: can the player tell which element follows which part of the song?

## 4. Song signature and drop escape

- [x] Give every song its own bullet pattern: the melody draws the outline, the drums choose the arms and the mix picks the family.
- [x] Introduce it plainly, add layers as the song heats up and combine it with a second pattern at the climax.
- [x] Scroll the arena for one scene, twice in long songs, with gates that arrive on beats. Nothing chases the player.
- [x] Make the flight harder: gates follow faster, some openings slide and the song's shots stream between them.
- [x] End the climax of 5-star songs with a medley of all machines.
- [ ] Playtest: do two songs feel like two different levels? Is the signature recognised when it returns?

## 5. AI level designer

- [x] Propose machines, routes and elements per section, test them with bots and keep the best level per recording.
- [x] Score music fit, target difficulty, variety, returning phrases and visual simplicity.
- [x] Show the number of drafts and the reason for the choice on the preparing screen.
- [x] Confirm finalists with simulated players that did not take part in the search.
- [ ] Long 5-star songs get few trials. Bring their difficulty closer to the target.
- [ ] Playtest: is the designed level better than the default one?

## 6. New machines

- [x] Strings: the song plucks bands across the room and the player jumps between them.
- [x] Laser show: beams turn with the route and burn on the beat.
- [x] Cast three of five machines per song from its mix.
- [ ] Playtest: was the asked move clear the first time?

## 7. Cover and spotlight

- [x] Cover: a wave sweeps the room and only the shadow of a block is safe. Used blocks break.
- [x] Spotlight: in a calm scene only the moving light is safe on the beat.
- [x] Let the designer place all special scenes, at most two kinds per song.
- [ ] Playtest: were both scenes clear the first time?

## 8. Fighting back

- [x] Lure homing shots into enemies. A hunter mistakes the player for the enemy next to them.
- [x] Clean scenes crack the machine and enough cracks break it at the climax.
- [ ] Playtest: did breaking the machine feel earned?

## 9. Play screen

- [x] Song palette, lives around the ship, thin progress line and stronger moments.
- [x] Result screen with a heat map of the run. It lives in our own flow until we agree with Ad2rien5.

## 10. An AI that knows the player

- [x] Estimate personal risk per machine across runs and design the next level with it.
- [x] Compare it with the default on unseen artificial players. It brings the weak machine earlier and calmer, but lands farther from the target difficulty (0.52 against 0.36 hits per minute), so it stays off until Settings switches it on.
- [ ] Judge it again with real runs of real players.

## 11. Strikes that play the song

Playtest of `7147cdf`: cover and spotlight are clear, breaking the machine and the Strings are easy. Some songs looked random or out of time, and the game led the player too much. Measured cause: strikes filled the room and left one hole (98% of Equalizer strikes), so they could not come often and 81% of strong drum hits had no answer.

- [x] Trial with the Equalizer and the Drum Kit: many small strikes play the repeating drum pattern of the scene and only fills bring the big one.
- [x] Leave two ways open. The second is narrower and closer to the machine, is never marked, and near strikes pay points and Flow.
- [x] Playtest: the chorus changed the game, but not enough, and the game still chose the way.

## 12. The machine plays the song with bullets

Measured cause: shots were erased around a hidden way, so the player only followed the hole. In hot scenes fewer than 10 shots were flying about half of the time.

- [x] Give kick, snare, hi-hat, melody and bass their own shots on every machine, and never cut a pattern again.
- [x] Verse, build, chorus and bridge play different instruments. Everything hangs in the air for one beat before a chorus.
- [x] Smaller contact point and half speed while Shift is held.
- [x] Prove with a space-time search that at least 30% of the room stays reachable at every moment (`fair.lua`).
- [ ] Playtest: did you find your own way? Did the chorus explode? Which instrument fired what? Was it fair? Did you want another run?
- [ ] Soft or hard motion character and one big moment per song.
- [ ] Teach the designer which instrument plays which section. Its trials now take 20 to 30 seconds, so it is paused and the default level starts at once.

## 13. A duel with the music

- [x] Every mode and star has its own number of shots in the air. The song sets the rhythm, no longer the crowd.
- [x] Four attacks look for the player: snares fire an aimed fan, hats a stream that follows, long notes a hunter and the chorus a closing ring.
- [x] Relaxed, Normal and Hell in the menu, with their own records. The first start is Relaxed.
- [x] Grazed shots wait for the next beat, fly back and hit the machine on the beat after it. Hits in an opening bar count twice.
- [x] A hit clears the shots nearby and marks the shot that caused it.
- [x] Playtest: no. Shots left on the beat but passed the player at random moments, they touched the ship without hurting it, and long stretches asked for no move.

## 14. One step on every beat

- [x] The room is one big equalizer. Strikes are called in amber and land exactly on a drum: kicks raise columns, snares close rows, long notes ride a bar across the room, a bass drop closes half of it.
- [x] Every strike covers the place where the player stands. Two of the same kind close each other's gaps.
- [x] What is drawn is what hits. The ship is small, its hull is its hitbox, and it turns to glass while it is safe.
- [x] The earlier machines, shots and enemies stay in the code (`classic`) and in the tests, but the game does not play them.
- [x] Playtest: no. The feeling was meant, not the columns. The game has to stay a bullet hell.

## 15. Shots that jump with the music

- [x] Kick, snare and melody each have a clock that moves only when they sound. Their shots jump one step and hang until the next hit. A silent instrument borrows the strongest sound after 1.2 seconds.
- [x] All five machines are back with their own patterns. A verse is one instrument, a chorus is two at a time.
- [x] The first row flies through the player, the next one through the gaps it left. A hunter hops after the player in the chorus.
- [x] Big strikes are accents only. Every machine has its own, on fills, chorus entries and every second or fourth bar.
- [x] Shots hit exactly as large as they are drawn. Clean bars fill the shield, near misses do nothing.
- [x] Playtest: no. Rows aimed at the player looked random, the next row closed every gap, even Relaxed was too much, and one idea carried the whole game.

## 16. A show of changing scenes

- [x] Scenes last 8 to 15 seconds and have one idea each: drum kit, equalizer, record, strings, lasers, gates, cover, spotlight or bullet rain. The sound of the scene picks it, no idea follows itself, and a chorus keeps its own.
- [x] Strikes repeat the drum pattern of the bar and walk through the room in a fixed order. Nothing is aimed at the player.
- [x] A strike leaves about half the room and a second way out. Relaxed calls it 1.4 seconds early and strikes at most every 1.3 seconds.
- [x] Bullet rain uses one instrument and keeps one wide, sliding lane open. It is at most a third of the scenes.
- [x] After a hit the next strikes stay away. On Relaxed a clean scene gives one life back.
- [x] Playtest: no. Bullets were left in one scene out of eight, so it was no bullet hell any more.

## 17. The song is a boss fight

Every round so far answered the last complaint by turning the whole game around. From here on the kind of game stays, and each round changes only the one thing that hurts most.

- [x] Four of five scenes are a named bullet pattern: Spiral, Shockwave, Curtain, Weave and Crosslight. Gates, cover and spotlight are rests and come once at most.
- [x] A pattern is one shape and one needle aimed at the place where the player stood. A drum sends a full wave, a soft step a thin one.
- [x] All shots fly one step per beat, most of it on the beat, so they also pass the player on the beat.
- [x] Close shots fill the ring around the ship. When the song opens up, the power hits the machine and every shot turns into points.
- [x] The result screen counts clean patterns and keeps the best try, also for lost runs. R starts again at once.
- [x] Playtest: much better. This version is the base for everything that follows.
- [ ] Later: small enemies and one special moment per song.
- [ ] Remove what is no longer used (`classic` levels, single returned shots, traps).

## 18. Patterns that tell the song

- [x] The melody steers all five patterns. Up leads one way and down the other, at most 40 pixels per beat, and the machine leans along. An instrumental uses its lead layer.
- [x] A scene is told in up to three parts at bar lines: plain, one thing turned around, both together. A stronger glow at the source calls the change.
- [x] A pattern that comes back starts with the turn and grows by one part. A chorus flies about 18 percent faster than a verse.
- [x] After every drop the song signs with the figure of its own melody. Rests never fall on a drop any more.
- [ ] Playtest: did the melody lead the bullets? Did the change inside a scene help or confuse? Did the chorus grow? Did two songs feel different?
- [ ] Next, if that works: the machine really plays its instrument, the stage changes its light after a drop, short trails behind the bullets.

## 19. Release

- [ ] Rewrite the tutorial, which still shows old attacks.
- [ ] Ship designed campaign levels and build the missing stem maps.
- [ ] Retrain the risk tree, update the guides and package version 18.
- [ ] Playtest with three people. Did they see the way out? Did they feel chased? Did two songs feel different?

## Menu and result screen

Agree on the split with Ad2rien5 first. Issue #14 covers the menu, and the `Adrien` branch has a game-over window.

- [ ] Reduce the main menu to Play, Songs, Campaign, Tutorial and Settings. Move AI Lab into Settings.
- [ ] Put the selected song, its stars and its machines at the center.
- [ ] Show the campaign as a path of chapters.
