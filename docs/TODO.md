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
- [ ] Playtest Believer and Thunderstruck. Do the record and drums feel as good as the Equalizer?

## 3. A living stage

- [ ] Let the walls breathe with the bass and open on the drop.
- [ ] Freeze everything in short silences and release it together.
- [ ] Draw the sung melody as a ribbon that pays Flow to those who stay near it.

## 4. The drop escape

- [ ] Scroll the arena for 8 to 12 seconds at the climax, with gates that open on beats. Nothing chases the player.
- [ ] End 5-star songs with a scene that combines the machines.

## 5. AI level designer

- [ ] Propose machines, routes and elements per section, test them with bots and keep the best level per recording.
- [ ] Score music fit, target difficulty, variety, returning phrases and visual simplicity.
- [ ] Show the number of drafts and the reason for the choice on the preparing screen.

## 6. Release

- [ ] Rewrite the tutorial, which still shows old attacks.
- [ ] Ship designed campaign levels and build the missing stem maps.
- [ ] Retrain the risk tree, update the guides and package version 18.
- [ ] Playtest with three people. Did they see the way out? Did they feel chased? Did two songs feel different?

## Menu and result screen

Agree on the split with Ad2rien5 first. Issue #14 covers the menu, and the `Adrien` branch has a game-over window.

- [ ] Reduce the main menu to Play, Songs, Campaign, Tutorial and Settings. Move AI Lab into Settings.
- [ ] Put the selected song, its stars and its machines at the center.
- [ ] Show the campaign as a path of chapters.
