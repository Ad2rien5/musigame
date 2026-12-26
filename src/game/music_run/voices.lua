local balance = require("music_run.balance")
local Machines = require("music_run.machines")
local Groove = require("music_run.groove")
-- The machine plays the song with bullets. Every instrument owns one kind of
-- shot and one shape, so the ear can tell what is coming. No shape is ever cut
-- for the player: the ways through are the gaps between the shots.
local V = {}
local pi, cos, sin = math.pi, math.cos, math.sin
local floor, max, min = math.floor, math.max, math.min

-- Contact distance from the centre of a shot, before the ship's own core.
V.core = { kick = 5, snare = 5, hat = 3, lead = 4, bass = 9, aim = 4 }
local kinds = { kick = "orb", snare = "turner", hat = "dot", bass = "big", aim = "needle" }
local pace = { kick = 1, snare = 1.05, hat = 1.2, lead = 0.9, bass = 0.62, aim = 1.25 }
-- Pixels between two neighbours of one row, where the player usually is.
local gaps = { 140, 124, 108, 98, 90 }
local few, many = { 2, 2, 2, 2, 3 }, { 5, 5, 7, 8, 10 }
local tight = { 0.36, 0.3, 0.25, 0.22, 0.2 }
local arms = { 1, 2, 2, 3, 3 }

--- What a scene plays, read from its heat and its neighbours.
function V.style(scenes, i, climax, sung)
    local s, before, after = scenes[i], scenes[i - 1], scenes[i + 1]
    local h = s.heat
    if s == climax or h > 0.66 then
        return { name = "chorus", drums = 1, lead = 1, bass = true, wide = 1 }
    elseif before and after and before.heat > h + 0.15 and after.heat > h + 0.15 then
        return { name = "bridge", drums = 0, lead = 0.8, wide = 1.25 }
    elseif after and after.heat > h + 0.12 and i > 1 then
        return { name = "build", drums = 0.4, lead = 0.4, wide = 1.2 }
    elseif h < 0.4 then
        -- A verse is carried by one voice alone.
        local lead = i > 1 and sung > 0.5
        return { name = "verse", drums = lead and 0 or 0.12, lead = lead and 0.35 or 0, wide = 1.5 }
    end
    return { name = "verse", drums = 0.3, lead = 0, bass = true, wide = 1.45 }
end

--- Moments of one bar where the leading melody sounds, on eighths or sixteenths.
local function notes(c, bar, v, fine, stop)
    local list, grid = {}, Groove.grid(bar)
    for k = 1, #grid, fine and 1 or 2 do
        local t = grid[k]
        local key = v(c, "voice", t) > 0.5 and "vocals" or "other"
        if t < stop and v(c, key, t) > 0.35 * c.loud[key] and v(c, "hush", t + 0.05) < 0.1 then
            list[#list + 1] = { time = t, pitch = v(c, "pitch", t), power = v(c, key, t) }
        end
    end
    return list
end

--- All cues of one bar. `emit` stores them, `mute` leaves out the drums.
function V.bar(c, scene, b, v, emit, mute)
    local bar, style, star = scene.bars[b], scene.style, scene.star
    local g = scene.groove
    local lead = min(1.3, 0.6 * (bar.stop - bar.time))
    local function cue(t, voice, more)
        more = more or {}
        more.voice, more.time, more.lead, more.bar = voice, t, max(0.9, lead), b
        emit(more)
    end
    local last = -9
    if style.drums > 0 and not mute then
        local count = floor(few[star] + (many[star] - few[star]) * style.drums + 0.5)
        for nth, h in ipairs(Groove.pick(g, bar, count, tight[star])) do
            -- A firm pattern keeps going in the ear, even under one soft hit.
            local t = Groove.time(c, g, bar, h, v) or g.fit > 0.5 and Groove.grid(bar)[h.slot]
            if t and t - last >= 0.8 * tight[star] and t < scene.open and v(c, "hush", t + 0.05) < 0.1 then
                cue(t, h.voice, { nth = nth, power = h.power, heavy = h.slot % 4 == 1 })
                last = t
            end
        end
    end
    if style.lead > 0 then
        local fine = star > 3 and style.name == "chorus"
        local list = notes(c, bar, v, fine, scene.open)
        if #list > 0 then
            cue(list[1].time, "lead", { notes = list, nth = 1, fine = fine })
        end
    end
    if style.bass and not mute and b % 2 == 0 and v(c, "bass", bar.time + 0.05) > 0.4 * c.loud.bass and bar.time < scene.open then
        cue(bar.time, "bass", { nth = 1 })
    end
    if style.name ~= "verse" and b % (star > 3 and 2 or 4) == 1 then
        local t = bar.beats[min(3, #bar.beats)]
        if t < scene.open and v(c, "hush", t + 0.05) < 0.1 then
            cue(t, "aim", { nth = 1 })
        end
    end
end

local function add(e, x, y, angle, speed, kind, late)
    local dx, dy = cos(angle), sin(angle)
    local far = late and speed * late.wait or 0
    e.shots[#e.shots + 1] = {
        x = x - dx * far,
        y = y - dy * far,
        dx = dx,
        dy = dy,
        speed = speed,
        kind = kind,
        from = late and late.clock,
        px = late and x,
        py = late and y,
    }
end

--- A straight row that crosses the room from one of its sides.
local function row(e, side, gap, shift, speed, kind)
    local across = side == "floor" or side == "ceiling"
    local from, to = across and 64 or 72, across and 1216 or 648
    local at = from + gap * (0.15 + shift % 1 * 0.999)
    while at < to - 8 do
        if across then
            add(e, at, side == "floor" and 644 or 76, side == "floor" and -pi / 2 or pi / 2, speed, kind)
        else
            add(e, side == "left" and 68 or 1212, at, side == "left" and 0 or pi, speed, kind)
        end
        at = at + gap
    end
end

--- Shots spread evenly over an arc around a point.
local function fan(e, x, y, r, from, span, n, speed, kind)
    for i = 0, n - 1 do
        local u = from + span * (i + 0.5) / n
        add(e, x + r * cos(u), y + r * sin(u), u, speed, kind)
    end
end

-- Every machine answers the same voices from its own body.
local play = {}
function play.turntable(e, q, gap, speed, k)
    local n = max(6, floor(2 * pi * 330 / gap))
    if q.voice == "kick" then
        fan(e, 640, 360, Machines.disc, pi * (k % 2) / n, 2 * pi, n, speed, "orb")
    elseif q.voice == "snare" then
        -- Two dense sickles on opposite sides, a quarter turn farther each time.
        for side = 0, 1 do
            fan(e, 640, 360, Machines.disc, side * pi + 0.7 * k, 0.6 * pi, max(3, floor(0.42 * n)), speed, "turner")
        end
    elseif q.voice == "bass" then
        fan(e, 640, 360, Machines.disc, 0.35 * k, 2 * pi, 4 + q.star, speed, "big")
    else
        for side = 0, 2 do
            fan(e, 640, 360, Machines.disc, side * 2 * pi / 3 + 0.5 * k, 0.24, 2, speed, "dot")
        end
    end
end
function play.drumkit(e, q, gap, speed, k)
    local d = Machines.drums[q.voice] or Machines.drums.kick
    local n = max(5, floor(pi * 400 / gap))
    if q.voice == "kick" then
        fan(e, d[1], d[2], d[3], -0.15 + 0.5 * pi / n * (k % 2), pi + 0.3, n, speed, "orb")
    elseif q.voice == "snare" then
        -- Both sticks swing toward each other.
        fan(e, d[1], d[2], d[3], 0.02 + 0.06 * (k % 2), 0.55 * pi, floor(0.62 * n), speed, "turner")
        fan(e, 1280 - d[1], d[2], d[3], 0.43 * pi - 0.06 * (k % 2), 0.55 * pi, floor(0.62 * n), speed, "turner")
    elseif q.voice == "bass" then
        fan(e, d[1], d[2], d[3], 0.1 * (k % 3), 0.9 * pi, 3 + q.star, speed, "big")
    else
        fan(e, d[1], d[2], d[3], pi * (0.2 + 0.13 * (k % 5)), 0.5, 2 + floor(q.star / 2), speed, "dot")
    end
end
function play.equalizer(e, q, gap, speed, k)
    if q.voice == "kick" then
        row(e, "floor", gap, 0.382 * k, speed, "orb")
    elseif q.voice == "snare" then
        row(e, "ceiling", gap, 0.382 * k + 0.5, speed, "turner")
    elseif q.voice == "bass" then
        row(e, "floor", 1152 / (2 + q.star), 0.5 * k, speed, "big")
    else
        for j = 0, 1 do
            local i = (3 * k + 4 * j) % Machines.columns
            local x = 64 + (i + 0.5) * 1152 / Machines.columns
            for side = -1, 1 do
                add(e, x + 26 * side, 76, pi / 2, speed, "dot")
            end
        end
    end
end
function play.strings(e, q, gap, speed, k)
    if q.voice == "kick" then
        row(e, "left", 0.8 * gap, 0.382 * k, speed, "orb")
    elseif q.voice == "snare" then
        row(e, "right", 0.8 * gap, 0.382 * k + 0.5, speed, "turner")
    elseif q.voice == "bass" then
        row(e, "left", 576 / (1.5 + 0.5 * q.star), 0.5 * k, speed, "big")
    else
        for j = -1, 1 do
            local y = Machines.strings[1 + (2 * k) % 6]
            add(e, 68, y + 24 * j, 0, speed, "dot")
        end
    end
end
function play.lasers(e, q, gap, speed, k)
    local lamps = Machines.lamps
    if q.voice == "kick" or q.voice == "bass" then
        -- Every second lamp opens its shutter.
        local n = q.voice == "bass" and 2 or max(3, floor(0.4 * pi * 400 / gap))
        for i = 1 + k % 2, #lamps, 2 do
            fan(e, lamps[i], 72, 18, 0.24 * pi, 0.52 * pi, n, speed, kinds[q.voice])
        end
    elseif q.voice == "snare" then
        for i = 1, #lamps do
            local lean = (i + k) % 2 == 0 and 0.6 or -0.6
            for j = 0, 1 do
                add(e, lamps[i], 90, pi / 2 + lean * (0.55 + 0.75 * j), speed, "turner")
            end
        end
    else
        fan(e, lamps[1 + (2 * k) % 5], 72, 18, 0.4 * pi, 0.2 * pi, 3, speed, "dot")
    end
end

--- The melody draws a line of shots. High notes swing it one way, low notes
-- the other, so the player can see the tune fly.
local function lead(c, q, e, v, speed)
    local origin, n = v(c, "flowClock", e.time), arms[q.star]
    local chorus = q.scene.style.name == "chorus"
    -- Verses stay slim in every mode, so the chorus can be felt.
    n = chorus and max(1, n + balance.modes[q.mode or "normal"].arms) or max(1, n - 1)
    -- Sixteenths already double the line.
    n = q.fine and math.ceil(n / 2) or n
    local kind, seed = q.sprite or "petal", q.seed or 0
    for i, note in ipairs(q.notes) do
        local clock = v(c, "flowClock", note.time)
        -- The first shot leaves with the event itself.
        local late = i > 1 and { clock = clock, wait = clock - origin } or nil
        local bend, turn = 1.5 * (note.pitch - 0.5), 0.17 * i + 0.9 * q.bar
        for k = 1, n do
            if q.machine == "turntable" then
                local u = 2 * pi * k / n + turn + bend
                add(e, 640 + Machines.disc * cos(u), 360 + Machines.disc * sin(u), u, speed, kind, late)
            elseif q.machine == "strings" then
                local y = 104 + 512 * ((1 - note.pitch + (k - 1) / n + 0.23 * seed) % 1)
                local side = (q.bar + k) % 2 == 0
                add(e, side and 68 or 1212, y, side and 0 or pi, speed, kind, late)
            elseif q.machine == "lasers" then
                local lamp = Machines.lamps[1 + (seed + q.bar + 2 * k) % 5]
                add(e, lamp, 84, pi / 2 + 1.1 * sin(0.5 * turn + k) + 0.6 * bend, speed, kind, late)
            else
                local x = q.machine == "drumkit" and (k % 2 == 0 and 890 or 390) or 640 + (k - (n + 1) / 2) * 300
                local y = q.machine == "drumkit" and 160 or 84
                add(e, x, y, pi / 2 + 1.05 * sin(0.45 * turn + 2 * k) + 0.55 * bend, speed, kind, late)
            end
        end
    end
end

local function tempo(q)
    local mode = balance.modes[q.mode or "normal"]
    return min(balance.speed, (150 + 14 * q.star) * (0.9 + 0.25 * q.force) * pace[q.voice] * mode.speed)
end

--- Build the shots of one cue.
function V.make(a, q, v)
    local c, e = a.chart, Machines.event(q, "voice")
    e.shots, e.voice, e.core = {}, q.voice, V.core[q.voice]
    local speed, mode = tempo(q), balance.modes[q.mode or "normal"]
    local gap = gaps[q.star] * mode.gap * q.scene.style.wide
    if q.voice == "lead" then
        lead(c, q, e, v, speed)
    elseif q.voice == "aim" then
        -- The only voice that knows where the player is, or was at the call.
        local x, y = Machines.origin(q.machine)
        local u = (math.atan2 or math.atan)(a.player.y - y, a.player.x - x)
        for i = -1, 1 do
            add(e, x + 40 * cos(u), y + 40 * sin(u), u + 0.16 * i, speed, "needle")
        end
        e.aimed = u
    else
        play[q.machine](e, q, gap, speed, (q.seed or 0) + (q.nth or 0) + q.bar)
        if q.machine == "equalizer" and q.voice ~= "hat" then
            -- The row bends like the spectrum: loud bands run ahead.
            local origin = v(c, "flowClock", q.time)
            for _, b in ipairs(e.shots) do
                local band = Machines.keys[floor((b.x - 64) / 1152 * Machines.columns) % #Machines.keys + 1]
                local wait = 95 * (1 - min(1, v(c, band, q.time + 0.04))) / speed
                if wait > 0.01 then
                    b.px, b.py, b.from = b.x, b.y, origin + wait
                    b.y = b.y - b.dy * speed * wait
                end
            end
        end
        -- A loud kick drags a chain behind it. It looks heavy and keeps the gaps.
        local origin, first = v(c, "flowClock", q.time), #e.shots
        for link = 1, q.heavy and q.voice == "kick" and q.scene.style.name == "chorus" and mode.chain - (q.star < 3 and 1 or 0) - 1 or 0 do
            local wait = 30 * link / speed
            for i = 1, first do
                local b = e.shots[i]
                local own = (b.from or origin) - origin + wait
                add(e, b.px or b.x, b.py or b.y, (math.atan2 or math.atan)(b.dy, b.dx), speed, "orb", { clock = origin + own, wait = own })
            end
        end
    end
    for i, b in ipairs(e.shots) do
        b.rank = i
    end
    -- The guard walks through the shots in order of birth.
    table.sort(e.shots, function(x, y)
        local s, t = x.from or 0, y.from or 0
        return s < t or s == t and x.rank < y.rank
    end)
    Machines.finish(c, e, v)
    return e
end

--- No shot may appear on top of the player. Runs while an event is alive.
function V.guard(a, e, clock)
    local shots, i = e.shots, e.born or 1
    while shots[i] and (shots[i].from or 0) <= clock do
        local b = shots[i]
        if (a.player.x - (b.px or b.x)) ^ 2 + (a.player.y - (b.py or b.y)) ^ 2 < 85 ^ 2 then
            b.out, b.gone, e.projectedFrom = -1, true, nil
        end
        i = i + 1
    end
    e.born = i
end
return V
