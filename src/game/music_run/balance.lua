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
    -- second gives `calm`. Full power is 100. The machine breaks after `toughness` full gauges per minute.
    -- `stretch` seconds without a hit give a life back. A blow flies for a beat, but at least `travel` seconds,
    -- takes the shots within `clear` along and waits for a drop that is less than `wait` seconds away.
    duel = {
        reach = 44,
        graze = 4,
        beat = 6,
        calm = 0.8,
        toughness = 1.3,
        stretch = 12,
        travel = 0.28,
        clear = 175,
        wait = 5,
        share = { easy = 1.2, normal = 0.8, hell = 0.6 },
    },
    -- The show. `speed` of a shot in pixels per second and `gap` between the middles of two shots, `rows` the
    -- part of that distance between two waves, `guess` the beats between two guesses of the machine, and how
    -- many of them fly side by side from three stars on.
    -- For strikes: `pause` is the shortest time between two, `ease` stretches it for songs with few stars, `warn`
    -- is the call before one and `hold` how long it burns. `sticks` and `rings` shape the drums, `light` is half
    -- the width of a beam. `flight` and `drift` slow the gates, the blocks and the spotlight. `steer` is
    -- the share of the ship's speed that two gates may ask for.
    -- The melody pushes every pattern `slide` pixels per beat at most. A chorus and a verse fly at their own share
    -- of the speed and the gap. The figure of the song leaves at `sign` of the speed.
    -- Every song is fitted to its mode: `hits` per minute for simulated players on a song with three stars. The
    -- search starts at `first` and stays between `least` and `most`. One is the table below as it stands.
    fit = {
        hits = { easy = 0.9, normal = 2.6, hell = 5.5 },
        first = { easy = 0.75, normal = 0.95, hell = 1.3 },
        least = 0.5,
        most = 1.9,
        tries = 4,
    },
    -- How long an attack stays: at least `least` seconds unless the music leaves no room, `most` when pieces
    -- are put together, `stretch` when a leftover joins them.
    scene = { least = 19, most = 34, stretch = 38 },
    -- The great moment: how many figures, the seconds between two and what has to be left of the scene.
    moment = { count = 4, space = 1.8, after = 2 },
    story = { slide = 40, chorus = { 1.07, 1 }, verse = { 0.95, 1.08 }, sign = 0.8 },
    show = {
        easy = {
            speed = { 105, 138 },
            gap = 152,
            rows = 0.34,
            guess = 16,
            pause = 1.3,
            ease = { 1.25, 1.15, 1.05, 1, 1 },
            warn = 1.4,
            hold = 0.2,
            flight = 1.9,
            drift = 0.6,
            steer = 0.5,
            sticks = 380,
            rings = 1,
            light = 38,
            heal = "all",
            least = 104,
        },
        normal = {
            speed = { 128, 170 },
            gap = 126,
            rows = 0.34,
            guess = 10,
            pause = 0.9,
            ease = { 1.35, 1.2, 1.1, 1.05, 1 },
            warn = 1.15,
            hold = 0.22,
            flight = 1.6,
            drift = 0.72,
            steer = 0.62,
            sticks = 290,
            light = 25,
            rings = 2,
            heal = "peak",
            least = 86,
        },
        hell = {
            speed = { 160, 220 },
            -- Speed and gap of the attacks that belong to one song.
            own = { 0.9, 1.35 },
            gap = 92,
            rows = 0.45,
            guess = 9,
            pause = 0.65,
            ease = { 1.35, 1.2, 1.1, 1.05, 1 },
            warn = 0.95,
            hold = 0.24,
            flight = 1.4,
            drift = 0.88,
            steer = 0.7,
            sticks = 220,
            light = 20,
            rings = 2,
            heal = "peak",
            least = 72,
        },
    },
    -- What the AI may change from the second part of a scene on: the gap between the shots and their speed, how many
    -- parts the pattern is ahead, the last part it may reach, every which guess stays, and whether soft steps are
    -- silent. `target` is the chance of a hit it aims for, `margin` how far off it has to be before anything changes.
    -- Who stays in a circle of `place` pixels waits. The AI decides `lead` seconds ahead.
    coach = {
        calm = { gap = 1.5, speed = 0.85, level = 0, most = 2, guesses = 2, mute = true },
        plain = { gap = 1, speed = 1, level = 0, most = 4 },
        grow = { gap = 0.86, speed = 1.1, level = 1, most = 4 },
        target = { easy = 0.35, normal = 0.38, hell = 0.58 },
        margin = 0.03,
        place = 110,
        lead = 0.95,
    },
    -- The mind game. The machine looks one bar ahead, but between the two `lead` times. Its `ring` is visible so many
    -- seconds before it closes. A move shorter than `still` pixels counts as staying. `memory` is what is left of an
    -- old move with every new one, and `trust` how many moves a finer pattern needs before it counts.
    -- A wrong guess only gives `power` if the machine was `sure`. After `row` of them it skips a bar.
    mind = {
        lead = { 1.3, 1.9 },
        ring = { easy = 1.2, normal = 1, hell = 0.85 },
        size = 62,
        hold = 0.22,
        still = 60,
        far = 150,
        reach = { 120, 210 },
        wall = 90,
        memory = 0.95,
        trust = 8,
        power = 10,
        sure = 0.45,
        row = 3,
    },
    -- Dancing: whoever flies at least `far` pixels per beat the way the melody pushes is in step. A step
    -- gives `power`, and `row` more for every one before it.
    dance = { far = 45, power = 3, row = 0.25, wall = 60 },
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
