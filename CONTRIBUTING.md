# Working together

Use a personal branch and coordinate overlapping files through the issue tracker. Keep main protected. Check existing work before claiming an issue, describe dependencies and attach evidence before requesting review. Use Conventional Commits such as `fix(ai): avoid overlapping sentinel lanes`. Run the [checks](docs/TESTING.md) and review the archive contents. Never commit personal audio, save files, credentials or generated releases.

## Milestone and issue checklist

| Milestone | Work and dependencies | Acceptance and evidence |
| --- | --- | --- |
| M1 Gameplay diagnostics | Reproduce safe corners on 8.0 | Compare identical starting positions using the baseline in 177802d |
| M2 Adaptive AI | After M1, track behavior and reject unsafe plans. Related issues #12 and #13 | Stationary targets take hits, a moving target can escape, safety and steering tests pass |
| M3 Universal music | After M1, analyze demo and user audio identically | Synthetic pulse, silence and tempo tests pass. Run benchmark on 14 demos and local files |
| M4 Combat | After M2 and M3, tune risky dashes and near misses | No safe dash farming. Boundary and grace tests pass |
| M5 Presentation | After M4, teach four exercises and display decisions. Related issues #14 and #15 | Verify training, HUD, boss and keyboard flow in LÖVE |
| M6 Release | After M5, verify package and collect human feedback | Run CI, compare bot results, log three playtests and check 60 FPS on target machines |

Use English identifiers and document timing units, state ownership and algorithm choices. Keep changes to balancing constants reviewable. Format new modules with StyLua. LuaCheck covers first-party gameplay code. Use explicit module returns instead of additional globals.

Build from a reviewed commit with `git archive --format=zip --output=../Musigame-9.love HEAD:src/game`. Verify with `unzip -tq ../Musigame-9.love`.
