# Working together

Use a personal branch and coordinate overlapping files through the issue tracker. Keep main protected. Check existing work before claiming an issue, describe dependencies and attach evidence before requesting review. Use Conventional Commits such as `fix(game): keep the way out during a strike`. Run the [checks](docs/TESTING.md) and review the archive contents. Never commit personal audio, save files, credentials or generated releases.

Use English identifiers and document timing units, state ownership and algorithm choices. Keep changes to balancing constants reviewable. Format new modules with StyLua. LuaCheck covers first-party gameplay code. Use explicit module returns instead of additional globals.

Build from a reviewed commit with `git archive --format=zip --output=../Musigame-18.love HEAD:src/game`. Verify with `unzip -tq ../Musigame-18.love`. The Windows folder is built by [the checks](.github/workflows/checks.yml).
