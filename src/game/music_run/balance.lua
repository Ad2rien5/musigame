-- Shared by the live arena, HUD and offline simulations.
return {
    lives = 6,
    immunity = 2,
    speed = 250,
    aimed = 350,
    warning = 1.3,
    gapScale = 1.25,
    caps = { 80, 130, 190, 260, 350 },
    -- `room` widens gates and shelters.
    modes = {
        easy = { name = "Relaxed", room = 1.35 },
        normal = { name = "Normal", room = 1 },
        hell = { name = "Hell", room = 1 },
    },
    -- The duel. A shot that passes within `reach` of the ship gives `graze` power, more on the beat, and a clean
    -- second gives `calm`. Full power is 100. `toughness` is the share of all power that breaks the machine.
    duel = {
        reach = 44,
        graze = 2.5,
        beat = 4,
        calm = 0.5,
        toughness = 0.6,
        share = { easy = 1.2, normal = 0.8, hell = 0.6 },
    },
    -- The show. `speed` of a shot in pixels per second and `gap` between the middles of two shots, `rows` the
    -- part of that distance between two waves, `aim` the beats between two aimed shots and `fan` how
    -- many of them fly side by side from three stars on.
    -- For strikes: `pause` is the shortest time between two, `ease` stretches it for songs with few stars, `warn`
    -- is the call before one and `hold` how long it burns. `sticks` and `rings` shape the drums, `light` is half
    -- the width of a beam. `flight` and `drift` slow the gates, the blocks and the spotlight.
    -- The melody pushes every pattern `slide` pixels per beat at most. A chorus and a verse fly at their own share
    -- of the speed and the gap. The figure of the song leaves at `sign` of the speed.
    story = { slide = 40, chorus = { 1.07, 1 }, verse = { 0.95, 1.08 }, sign = 0.8 },
    show = {
        easy = {
            speed = { 105, 138 },
            gap = 152,
            rows = 0.34,
            aim = 8,
            fan = 1,
            pause = 1.3,
            ease = { 1.25, 1.15, 1.05, 1, 1 },
            warn = 1.4,
            hold = 0.2,
            flight = 1.9,
            drift = 0.6,
            sticks = 380,
            rings = 1,
            light = 38,
            heal = true,
        },
        normal = {
            speed = { 128, 170 },
            gap = 126,
            rows = 0.34,
            aim = 5,
            fan = 1,
            pause = 0.9,
            ease = { 1.35, 1.2, 1.1, 1.05, 1 },
            warn = 1.15,
            hold = 0.22,
            flight = 1.6,
            drift = 0.72,
            sticks = 290,
            light = 25,
            rings = 2,
        },
        hell = {
            speed = { 160, 220 },
            gap = 92,
            rows = 0.45,
            aim = 3,
            fan = 3,
            pause = 0.65,
            ease = { 1.35, 1.2, 1.1, 1.05, 1 },
            warn = 0.95,
            hold = 0.24,
            flight = 1.4,
            drift = 0.88,
            sticks = 220,
            light = 20,
            rings = 2,
        },
    },
    -- What the AI may change in a scene: the gap between the shots and their speed, how many parts the pattern is
    -- ahead, the last part it may reach, every which aimed shot stays, and the spare aimed shots. `target` is the chance of a hit it aims for, `margin` how far
    -- off it has to be before anything changes, and `wait` the share of a scene in one place that wakes the hunter.
    coach = {
        calm = { gap = 1.4, speed = 0.88, level = 0, most = 1, aims = 2 },
        plain = { gap = 1, speed = 1, level = 0, most = 4 },
        grow = { gap = 0.9, speed = 1.08, level = 1, most = 4 },
        hunt = { gap = 1, speed = 1, level = 0, most = 4, spare = true },
        target = { easy = 0.32, normal = 0.38, hell = 0.55 },
        margin = 0.04,
        wait = 0.6,
    },
    recovery = 3,
    aimCooldown = 3,
    pace = {
        Intro = 0.60,
        Verse = 0.80,
        PreChorus = 0.95,
        Build = 1.10,
        Chorus = 1.25,
        Drop = 1.50,
        Bridge = 0.75,
        Break = 0.50,
        Finale = 1.35,
        Outro = 0.55,
    },
}
