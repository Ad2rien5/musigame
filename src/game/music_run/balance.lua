-- Shared by the live arena, HUD and offline simulations.
return {
    lives = 6,
    immunity = 2,
    -- `room` widens gates and shelters.
    modes = {
        easy = { name = "Relaxed", room = 1.5 },
        normal = { name = "Normal", room = 1 },
        hell = { name = "Hell", room = 1 },
    },
    -- The duel. The beats of the song fill the ring in `fill` seconds, as long as the player is not hit. A shot that
    -- passes within `reach` of the ship adds `graze` power, a little more on the beat. Full power is 100. The machine breaks after `toughness` points of damage per minute.
    -- `stretch` seconds without a hit give a life back. A blow flies for a beat, but at least `travel` seconds, and
    -- takes the shots within `clear` along. Pressed at most `window` seconds from a beat it hits twice as hard.
    -- A gate that is passed less than `edge` pixels from its rim gives `gate`.
    duel = {
        reach = 44,
        fill = 23,
        graze = 1,
        beat = 2,
        toughness = { easy = 3.4, normal = 4.2, hell = 3.6 },
        stretch = { easy = 9, normal = 10, hell = 12 },
        travel = 0.28,
        clear = 175,
        window = { easy = 0.16, normal = 0.12, hell = 0.09 },
        edge = 56,
        gate = 5,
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
    -- Every song is fitted to its mode: `hits` per minute for simulated players on a song with three stars. On
    -- Relaxed and Normal they are newcomers, because practised ones say little about people. The search starts at
    -- `first` and stays between `least` and `most`. One is the table below as it stands.
    fit = {
        hits = { easy = 2.2, normal = 5.4, hell = 3.9 },
        first = { easy = 0.5, normal = 0.7, hell = 1.1 },
        least = 0.4,
        most = 1.9,
        tries = 4,
    },
    -- How long an attack stays: at least `least` seconds unless the music leaves no room, `most` when pieces
    -- are put together, `stretch` when a leftover joins them.
    scene = { least = 19, most = 34, stretch = 38 },
    -- The rooms. `soft` is how much wider a mode keeps them. Walls that come closer take steps of `step` pixels,
    -- each `move` seconds long, one per beat, which is slower than the ship. Before a chorus they come `close`
    -- pixels closer in each of the last `bars` bars, down to `least`. A verse whose share of bass and drums is above
    -- `low` is wide, below `high` it is tall.
    chamber = {
        soft = { easy = 0.3, normal = 0, hell = 0 },
        step = 34,
        move = 0.18,
        intro = { 370, 214, 0.35 },
        breathe = { 480, 244, 0.6 },
        close = { 34, 12 },
        bars = 3,
        least = { 300, 186 },
        low = 0.5,
        high = 0.4,
    },
    -- The great moment: how many figures, the seconds between two and what has to be left of the scene.
    moment = { count = 4, space = 1.8, after = 2 },
    -- A song gets denser from its first scene to its last, by the two shares in `rise`. The more its loud and quiet
    -- parts differ, the more a verse and a chorus do, up to `contrast` of the gap.
    story = {
        slide = 40,
        chorus = { 1.07, 1 },
        verse = { 0.95, 1.08 },
        sign = 0.8,
        rise = { 0.95, 1.17 },
        contrast = 0.07,
    },
    -- The voice. In a scene it leads, the big waves come `wait` times as rarely. A line of the song leaves the
    -- machine as strokes that point as high as it is sung, `wide` times as far as the machine can turn, and
    -- neighbours lean `lean` to either side. A held note is one long line. `calm` keeps the guesses apart.
    sung = { wait = 1.5, wide = 0.9, lean = 0.03, speed = 1, calm = 1.6, near = 0.75 },
    show = {
        easy = {
            speed = { 100, 130 },
            gap = 152,
            rows = 0.34,
            guess = 16,
            pause = 1.3,
            ease = { 1.25, 1.15, 1.05, 1, 1 },
            warn = 1.5,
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
            speed = { 118, 156 },
            gap = 132,
            rows = 0.34,
            guess = 12,
            pause = 0.9,
            ease = { 1.35, 1.2, 1.1, 1.05, 1 },
            warn = 1.3,
            hold = 0.22,
            flight = 1.6,
            drift = 0.72,
            steer = 0.62,
            sticks = 290,
            light = 25,
            rings = 2,
            heal = "all",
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
            -- Soft places of a phrase send thin waves, on the other modes they rest.
            soft = true,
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
        ring = { easy = 1.3, normal = 1.15, hell = 0.85 },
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
