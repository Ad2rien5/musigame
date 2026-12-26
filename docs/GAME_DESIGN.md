# Music-driven bullet hell

Movement is the only required input. The first challenge is reading the warning, then reaching a gap before a musical impact. Five difficulty bands describe levels. Their internal energy curves can rise and fall. See [current design and benchmark](MUSIC_RUN.md).

## Earlier implementation and reference material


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
