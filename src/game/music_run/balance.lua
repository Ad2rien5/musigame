-- Shared by the live arena, HUD and offline simulations.
return {
    lives = 6,
    immunity = 2,
    speed = 250,
    aimed = 350,
    warning = 1.3,
    gapScale = 1.25,
    caps = { 80, 130, 190, 260, 350 },
    -- The same choreography for everyone. `live` is how many shots a chorus keeps
    -- in the air per star, so a busy drummer never decides the difficulty.
    -- Share of the shots in a level that must fly back to break its machine.
    toughness = 0.18,
    -- `room` widens gates and shelters, the rest shapes the shots.
    modes = {
        easy = { name = "Relaxed", room = 1.35, live = { 30, 40, 50, 65, 80 }, speed = 0.86, hunters = 1, fan = 3 },
        normal = { name = "Normal", room = 1, live = { 45, 60, 80, 105, 130 }, speed = 1, hunters = 2, fan = 3 },
        hell = { name = "Hell", room = 1, live = { 80, 105, 135, 170, 210 }, speed = 1.14, hunters = 3, fan = 5 },
    },
    -- Shots that jump with their instrument. `live` is how many a chorus keeps in
    -- the room per star, `share` what the other scenes get of that. `gap` is the
    -- smallest, usual and widest way between two shots, `pause` the shortest time
    -- between two rows of one instrument. A big strike is called `warn` seconds early.
    jumps = {
        easy = {
            live = { 34, 42, 50, 58, 66 },
            share = { verse = 0.5, bridge = 0.45, build = 0.65, chorus = 1 },
            gap = { 122, 150, 200 },
            pause = 0.9,
            step = 86,
            hop = 92,
            hunters = 1,
            warn = 1.25,
            hold = 0.2,
        },
        normal = {
            live = { 52, 66, 80, 94, 108 },
            share = { verse = 0.5, bridge = 0.45, build = 0.62, chorus = 1 },
            gap = { 100, 125, 180 },
            pause = 0.54,
            step = 90,
            hop = 112,
            hunters = 2,
            warn = 1,
            hold = 0.2,
        },
        hell = {
            live = { 80, 96, 114, 132, 150 },
            share = { verse = 0.45, bridge = 0.4, build = 0.62, chorus = 1 },
            gap = { 88, 105, 160 },
            pause = 0.42,
            step = 96,
            hop = 124,
            hunters = 3,
            warn = 0.85,
            hold = 0.22,
        },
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
