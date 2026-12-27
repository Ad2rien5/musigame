# To do

What is open. How version 18 got here is in the [history](HISTORY.md).

## Next

- [ ] Playtest version 18: did the melody lead the bullets? Did the change inside a scene help or confuse? Did the chorus grow? Did two songs feel different?
- [ ] Let the AI act in the fight again. The Director and the risk tree only watch since version 18, see [AI](AI_SYSTEM.md). Change one thing between scenes and say why on screen.
- [ ] Rewrite the tutorial, which still shows attacks of version 17. After that `barrage.lua`, `barrage_view.lua` and `hunters.lua` can go.
- [ ] Look again at Hell. The bot finishes 11 of 32 songs.

## Look and sound

- [ ] The machine really plays its instrument: hammers, strings, needle.
- [ ] The stage changes its light after a drop.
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
- [ ] Remove "Adaptive difficulty" and "AI learns your play" from the settings, or give them an effect again.
- [ ] Put the selected song, its stars and its machines at the center.
- [ ] Show the campaign as a path of chapters.
