# To do

Collected from the playtest of `bb6a20c` on 26 December 2026. Overall feel is good. The order is a proposal.

## 1. Replace the Metronome

The playtester did not enjoy it. Closing half the arena forces one move instead of offering a choice.

- [x] Remove the Metronome from every level.
- [x] Add a Drum Kit for drum-heavy songs. The kick explodes a ring, the snare fires a fan and the hats release a small swarm.

## 2. Steering behaviors as attacks

Use the course behaviors where the player can see them. This extends the pattern table in the original README and covers issues #12 and #13.

| Behavior | In the game | Music |
| --- | --- | --- |
| Seek, pursuit | Homing shots that turn toward the player on each beat | Mids, vocals |
| Arrive | Enemies brake into firing position | Transition into a scene |
| Wander | Drifting enemies between attacks | Spectral change |
| Flee, evade | Enemies retreat when the player comes close | High energy |
| Separation, alignment, cohesion | A swarm that gathers, flies in formation and scatters | Bass gathers, hats scatter |
| Obstacle avoidance | The swarm flows around the active machine | Energy |
| Explode | A gathered swarm bursts | Drop or strong beat |

- [x] Homing shots have a limited turn rate, show the next turn and give up after a few beats. They are a deliberate exception to the rule that a target never moves after its warning.
- [x] Let the route planner forecast shots that react to the player, from their locked turns and current velocity.
- [x] Introduce at most one living enemy per star: hunters at 2, Tweeters at 3, the swarm at 4.
- [x] Show the active behavior in the AI panel for the course demo.

## 3. Level structure

- [ ] Give every level a clear arc of introduction, development, twist, breather and finale.
- [ ] Open each campaign chapter with the enemy or behavior it teaches.
- [ ] Finish 5-star songs with the Maestro boss, which combines what the song has shown.
- [ ] Recheck 5-star difficulty. The delayed bot finished 2 of 12 runs.

## 4. Make moving fun

Controls stay movement only and top speed stays fixed.

- [x] Turn cleared shots into notes that are pulled toward the player.
- [x] Let close passes and notes fill Flow. A full bar releases a wave that hits the machine and clears small enemies.
- [x] Give close passes, notes and hits their own sound, light and particles.
- [x] Add a banking ship and a longer trail. Input stays instant.
- [ ] Decide after a playtest whether a short acceleration helps.

## 5. Bullet hell in front

- [ ] Add denser signature patterns such as spirals, flowers and crossing curtains, always with a readable route.
- [x] Quiet the skyline, grid and side bars so shots stand out.

## 6. Menu and game interface

Agree on the split with Ad2rien5 first. Issue #14 covers the menu, and the `Adrien` branch has a game-over window.

- [ ] Reduce the main menu to Play, Songs, Campaign, Tutorial and Settings. Move AI Lab into Settings.
- [ ] Put the selected song, its stars and its enemy at the center.
- [ ] Show the campaign as a path of chapters.
- [ ] In play, keep only lives, score, song progress and the beat line. Draw Flow around the ship.
- [ ] Redesign the health bar (issue #15).
- [ ] Use one openly licensed typeface.

## 7. Music response

- [x] Muffle the song briefly after a hit.
- [x] Place note and close-pass sounds on quarter beats and let them follow the melody contour.
- [ ] Store the song key during analysis, then tune those sounds to it.
- [ ] Darken and thin the stage before a drop, then open everything together.

## Before release

- [ ] Rewrite the tutorial, which still shows old attacks.
- [ ] Build the missing campaign stem maps and try SongFormer sections on six songs.
- [ ] Retrain the risk tree, update the guides and package version 18.
- [ ] Playtest with three people.
