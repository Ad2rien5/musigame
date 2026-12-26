-- Shared by the live arena, HUD and offline simulations.
return {
    lives = 6,
    immunity = 2,
    speed = 250,
    aimed = 350,
    warning = 1.3,
    gapScale = 1.25,
    -- Orchestra: charge seconds, base speed, lane radius and live shots per star.
    charge = 0.55,
    voice = 150,
    lane = { 50, 48, 46, 44, 42 },
    caps = { 80, 130, 190, 260, 350 },
    recovery = 3,
    aimCooldown = 5,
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
