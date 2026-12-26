-- Shared by the live arena, HUD and offline simulations.
return {
    lives = 6,
    immunity = 2,
    speed = 250,
    aimed = 350,
    warning = 1.3,
    gapScale = 1.25,
    caps = { 80, 130, 190, 260, 350 },
    -- The same choreography for everyone. Only the room, the speed and
    -- the number of shots change.
    modes = {
        easy = { gap = 1.15, speed = 0.88, arms = 0, chain = 1 },
        normal = { gap = 0.7, speed = 1, arms = 1, chain = 2 },
        hell = { gap = 0.52, speed = 1.16, arms = 3, chain = 3 },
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
