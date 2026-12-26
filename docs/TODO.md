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
- [ ] Playtest one 3-star song. Can the player feel the way out and the change of tempo?

## 2. AI level designer

- [ ] Propose several routes and attacks for each section and grow the best drafts with beam search.
- [ ] Test drafts with delayed, cautious and corner bots.
- [ ] Score music fit, target difficulty, variety, returning phrases and visual simplicity.
- [ ] Reject drafts that cannot be solved or can be camped. Cache the winner per recording.
- [ ] Show the number of drafts and the reason for the choice on the preparing screen. Aim for 20 seconds.

## 3. Chases and the remaining attacks

- [ ] Scroll the arena for 8 to 12 seconds at the drop and strongest chorus, at most twice per song.
- [ ] Add spiral arms, staircase columns and a snare stream.
- [ ] End 5-star songs with a boss scene that combines what the song has shown.

## 4. Release

- [ ] Rewrite the tutorial, which still shows old attacks.
- [ ] Ship designed campaign levels and build the missing stem maps.
- [ ] Retrain the risk tree, update the guides and package version 18.
- [ ] Playtest with three people. Did they see the way out? Did they feel chased? Did two songs feel different?

## Menu and result screen

Agree on the split with Ad2rien5 first. Issue #14 covers the menu, and the `Adrien` branch has a game-over window.

- [ ] Reduce the main menu to Play, Songs, Campaign, Tutorial and Settings. Move AI Lab into Settings.
- [ ] Put the selected song, its stars and its machines at the center.
- [ ] Show the campaign as a path of chapters.
