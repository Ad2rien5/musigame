# To do

What is open. How version 18 got here is in the [history](HISTORY.md).

## Next

- [x] Attacks changed before they could be understood, every 12 seconds. Now they stay for about 25 and tell a story in four parts.
- [ ] Playtest the long scenes: is there time to learn an attack, does it grow enough, or does one stay too long?
- [ ] Playtest the dance, the new flights and the fitted modes: is Hell hard on every song, is Relaxed still relaxed, are the arrows help or noise?
- [ ] Playtest version 18: did the melody lead the bullets? Did the change inside a scene help or confuse? Did the chorus grow? Did two songs feel different?
- [ ] Playtest own songs of several kinds: do they feel like different fights, is the screen calmer, can the opening, the peak and the end be felt?
- [ ] Playtest the mind game: was it noticed that the machine reads the player, could its guess be seen coming, was it possible to fool it?
- [ ] Playtest the notes: which instrument did the bullets play, could the next wave be heard coming, is the Drop full or too much?
- [ ] Playtest the Director again: was an answer noticed without being told, did its reason feel right?
- [ ] Rewrite the tutorial, which still shows attacks of version 17. After that `barrage.lua`, `barrage_view.lua` and `hunters.lua` can go.
- [ ] Look again at Hell. The simulated players finish none of 64 runs without checkpoints, on Relaxed 62 and on Normal 36. If people find it too hard, lower `fit.hits.hell` in `balance.lua` and design the songs again.

## Ideas, in this order, one per playtest

- [ ] The finale brings two machines together, and other scenes get their own light.

## Look and sound

- [ ] Short trails behind the bullets.
- [ ] Small enemies and one special moment per song.

## Release

- [ ] Playtest with three people, with and without sound.
- [ ] Listen to the game on Windows and Linux. So far only automatic runs covered them.
- [ ] Try the full analysis by hand on Windows and Linux. The automatic run passes.
- [ ] Publish version 18 on GitHub Releases.

## Menu and result screen

Agree on the split with Ad2rien5 first. Issue #14 covers the menu, issue #15 the lives, and the `Adrien` branch has a game-over window.

- [ ] Reduce the main menu to Play, Songs, Campaign, Tutorial and Settings. Move AI Lab into Settings.
- [ ] Put the selected song, its stars and its machines at the center.
- [ ] Show the campaign as a path of chapters.
