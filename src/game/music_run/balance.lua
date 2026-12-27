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
