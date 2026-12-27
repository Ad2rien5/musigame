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
V.core = { kick = 5, snare = 5, hat = 3, lead = 4, bass = 9, fan = 4, stream = 3, siege = 5 }
local kinds = { kick = "orb", snare = "turner", hat = "dot", bass = "big" }
local pace = { kick = 1, snare = 1.05, hat = 1.2, lead = 0.9, bass = 0.62, fan = 1.3, stream = 1.25, siege = 0.62 }
-- Pixels between two neighbours of one row, where the player usually is.
local gaps = { 140, 124, 108, 98, 90 }
local few, many = { 2, 2, 2, 2, 3 }, { 5, 5, 7, 8, 10 }
local tight = { 0.36, 0.3, 0.25, 0.22, 0.2 }
-- Which sounds hunt the player. A snare fires a fan at where they stood, hats
-- fire a stream at where they are and long notes send a hunter. Verses use one
-- of them at a time, in this order, choruses use two.
local single = { { fan = true }, { stream = true }, { chase = true } }
local double = { { fan = true, stream = true }, { fan = true, chase = true } }

--- What a scene plays, read from its heat and its neighbours. `share` is its
-- part of the shots a chorus may keep in the air.
function V.style(scenes, i, climax, sung)
    local s, before, after = scenes[i], scenes[i - 1], scenes[i + 1]
    local h, style = s.heat, nil
    if s == climax or h > 0.66 then
        style = { name = "chorus", drums = 1, lead = 1, bass = true, share = 1, hunts = double[1 + i % 2] }
    elseif before and after and before.heat > h + 0.15 and after.heat > h + 0.15 then
        style = { name = "bridge", drums = 0, lead = 0.8, share = 0.38, hunts = { chase = true } }
    elseif after and after.heat > h + 0.12 and i > 1 then
        style = { name = "build", drums = 0.4, lead = 0.4, share = 0.5 }
    elseif h < 0.4 then
        -- A verse is carried by one voice alone.
        local lead = i > 1 and sung > 0.5
        style = { name = "verse", drums = lead and 0 or 0.12, lead = lead and 0.35 or 0, share = 0.3 }
    else
        style = { name = "verse", drums = 0.3, lead = 0, bass = true, share = 0.33 }
    end
    style.hunts = style.hunts or single[1 + (i - 1) % #single]
    style.share = i == 1 and 0.6 * style.share or style.share
    -- After a chorus the player gets one bar to breathe.
    style.relief = before and before.style and before.style.name == "chorus" and style.name ~= "chorus"
    return style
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

--- Three bars of attack, one bar of opening. The machine rests its drums there.
function V.rests(scene, b)
    return b == 1 and scene.style.relief or scene.style.name ~= "verse" and b % 4 == 0 and #scene.bars > 4 and b < #scene.bars
end

--- The first moment of a bar where the melody holds a note for long.
local function held(c, bar, v, stop)
    local grid = Groove.grid(bar)
    for k = 1, #grid, 2 do
        local t, sounds = grid[k], true
        local key = v(c, "voice", t) > 0.5 and "vocals" or "other"
        for d = 0, 0.8, 0.1 do
            sounds = sounds and v(c, key, t + d) > 0.45 * c.loud[key]
        end
        if sounds and t < stop - 1.5 then
            return t
        end
    end
end

--- A scene without a long note cannot send hunters, so it streams instead.
function V.settle(c, scene, v)
    local hunts = scene.style.hunts
    if hunts.chase then
        for b = 1, #scene.bars, 2 do
            if held(c, scene.bars[b], v, min(scene.open, scene.clear)) then
                return
            end
        end
        scene.style.hunts = { fan = hunts.fan, stream = true }
    end
end

--- All cues of one bar. `emit` stores them, `mute` leaves out the drums.
function V.bar(c, scene, b, v, emit, mute)
    local bar, style, star = scene.bars[b], scene.style, scene.star
    local g, hunts = scene.groove, style.hunts
    local lead = min(1.3, 0.6 * (bar.stop - bar.time))
    local rest = V.rests(scene, b)
    local function cue(t, voice, more)
        more = more or {}
        more.voice, more.time, more.lead, more.bar = voice, t, max(0.9, lead), b
        emit(more)
    end
    local function quiet(t)
        return t >= scene.open or v(c, "hush", t + 0.05) > 0.1
    end
    local siege = style.name == "chorus" and (b == min(6, #scene.bars) or b > 6 and b % 8 == 6) and not quiet(bar.time) and bar.time
    local last = -9
    if not mute and not rest then
        local count = floor(few[star] + (many[star] - few[star]) * style.drums + 0.5)
        local list, snare = Groove.pick(g, bar, count, tight[star]), false
        for _, h in ipairs(list) do
            snare = snare or h.voice == "snare"
        end
        for nth, h in ipairs(list) do
            -- A firm pattern keeps going in the ear, even under one soft hit.
            local t = Groove.time(c, g, bar, h, v) or g.fit > 0.5 and Groove.grid(bar)[h.slot]
            -- Without a snare the backbeat takes its part.
            local back = h.voice == "snare" or not snare and h.slot % 8 == 5
            local voice = hunts.fan and back and "fan" or h.voice
            local plays = style.drums > 0 or voice == "fan"
            if t and plays and t - last >= 0.8 * tight[star] and not quiet(t) and not (siege and voice == "fan" and t - siege < 1.2) then
                if not (hunts.stream and voice == "hat") then
                    cue(t, voice, { nth = nth, power = h.power, heavy = h.slot % 4 == 1 })
                end
                last = t
            end
        end
    end
    if hunts.stream and not rest and (style.name == "chorus" or (b - 1) % 4 < 2) then
        -- Steady fire, one shot per eighth. Verses pause it for two bars.
        local list, grid = {}, Groove.grid(bar)
        for k = 1, #grid, star > 3 and style.name == "chorus" and 1 or 2 do
            if not quiet(grid[k]) then
                list[#list + 1] = { time = grid[k], pitch = 0.5 }
            end
        end
        if #list > 0 then
            cue(list[1].time, "stream", { notes = list, nth = 1 })
        end
    end
    if siege then
        cue(siege, "siege", { nth = 1, lead = 1.3 })
    end
    local at = hunts.chase and b % 2 == 1 and held(c, bar, v, min(scene.open, scene.clear))
    if at and not quiet(at) then
        emit({ time = at, chase = true, bar = b })
    end
    if style.lead > 0 then
        local fine = star > 3 and style.name == "chorus"
        local list = notes(c, bar, v, fine, scene.open)
        if #list > 0 then
            cue(list[1].time, "lead", { notes = list, nth = 1, fine = fine })
        end
    end
    if style.bass and not mute and not rest and b % 2 == 0 and v(c, "bass", bar.time + 0.05) > 0.4 * c.loud.bass and not quiet(bar.time) then
        cue(bar.time, "bass", { nth = 1 })
    end
end

function V.add(e, x, y, angle, speed, kind, late)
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

local add = V.add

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
function V.fan(e, x, y, r, from, span, n, speed, kind)
    for i = 0, n - 1 do
        local u = from + span * (i + 0.5) / n
        add(e, x + r * cos(u), y + r * sin(u), u, speed, kind)
    end
end

local fan = V.fan

-- Every machine answers the same voices from its own body.
local play = {}
function play.turntable(e, q, gap, speed, k)
    local n = max(5, floor(2 * pi * 330 / gap + 0.5))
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
    local n = max(4, floor(pi * 400 / gap + 0.5))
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
    local origin, n = v(c, "flowClock", e.time), q.scene.shape.arms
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

--- Where shots aimed at the player leave the machine.
local function muzzle(q, p)
    local name = q.machine
    if name == "turntable" then
        local u = (math.atan2 or math.atan)(p.y - 360, p.x - 640)
        return 640 + Machines.disc * cos(u), 360 + Machines.disc * sin(u)
    elseif name == "drumkit" then
        local d = Machines.drums[q.voice == "fan" and "snare" or "hat"]
        return d[1], d[2] + d[3]
    elseif name == "strings" then
        return p.x < 640 and 1208 or 72, Machines.strings[1 + (q.bar + q.nth) % 6]
    elseif name == "lasers" then
        return Machines.lamps[p.x < 640 and 4 or 2], 88
    end
    return p.x < 640 and 928 or 352, 80
end

V.muzzle = muzzle

local function tempo(q)
    local mode = balance.modes[q.mode or "normal"]
    return min(balance.speed, (150 + 14 * q.star) * (0.9 + 0.25 * q.force) * pace[q.voice] * mode.speed)
end

--- Build the shots of one cue.
function V.make(a, q, v)
    local c, e = a.chart, Machines.event(q, "voice")
    e.shots, e.voice, e.core = {}, q.voice, V.core[q.voice]
    local p, atan = a.player, math.atan2 or math.atan
    local speed, mode = tempo(q), balance.modes[q.mode or "normal"]
    local gap = gaps[q.star] * q.scene.shape.gap
    if q.voice == "lead" then
        lead(c, q, e, v, speed)
    elseif q.voice == "fan" then
        -- Aimed at the call and never corrected. It arrives on a step.
        local x, y = muzzle(q, p)
        local far = max(1, math.sqrt((p.x - x) ^ 2 + (p.y - y) ^ 2))
        local fast = Machines.arrive(c, v, q.time, speed, function()
            return far
        end)
        -- Hard songs send more rows on the same lines, so the step stays the same.
        local origin = v(c, "flowClock", q.time)
        for depth = 0, max(1, floor((q.star + (q.scene.style.name == "chorus" and 1 or 0)) / 2)) - 1 do
            local wait = 26 * depth / fast
            for i = 0, mode.fan - 1 do
                local u = atan(p.y - y, p.x - x) + (i - (mode.fan - 1) / 2) * max(0.12, min(0.24, 75 / far))
                add(e, x, y, u, fast, "needle", depth > 0 and { clock = origin + wait, wait = wait } or nil)
            end
        end
        e.target = { x = p.x, y = p.y }
    elseif q.voice == "stream" then
        local x, y = muzzle(q, p)
        local origin = v(c, "flowClock", q.time)
        for i, note in ipairs(q.notes) do
            local clock = v(c, "flowClock", note.time)
            add(e, x, y, atan(p.y - y, p.x - x), speed, "dot", { clock = max(clock, origin + 1e-6 * i), wait = clock - origin })
        end
        e.muzzle, e.origin = { x = x, y = y }, origin
    elseif q.voice == "siege" then
        -- A ring around the player with four wide openings. It closes slowly.
        local n, r = 24, 285
        local x, y = max(190, min(1090, p.x)), max(190, min(530, p.y))
        for i = 0, n - 1 do
            if i % 6 > 1 then
                local u = 2 * pi * (i + 0.5) / n + 0.7 * q.bar
                add(e, x + r * cos(u), y + r * sin(u), u + pi, speed, "orb")
            end
        end
        e.target = { x = x, y = y }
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
        for link = 1, q.heavy and q.voice == "kick" and q.scene.shape.chain - 1 or 0 do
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
    if e.muzzle then
        -- Its shots turn when they are born, so any of them may cross the room.
        e.stop = min(q.scene.leave, e.stop + 3)
    end
    return e
end

--- Fit a scene to its number of shots in the air. Only the filling pattern
-- changes, and it changes for the whole scene, so its rhythm stays intact.
function V.fit(c, scene, cues, v)
    local style = scene.style
    local shape = { gap = 1, arms = 2, chain = style.name == "chorus" and 2 or 1 }
    scene.shape = shape
    local want = balance.modes[c.mode or "normal"].live[scene.star] * style.share
    local span = max(0.1, v(c, "flowClock", scene.stop) - v(c, "flowClock", scene.time))
    local stand = { chart = c, player = { x = 640, y = 470 } }
    local ratio = 1
    for _ = 1, 9 do
        local sum = 0
        scene.count = 0
        for _, q in ipairs(cues) do
            local origin = v(c, "flowClock", q.time)
            for _, b in ipairs(V.make(stand, q, v).shots) do
                sum = sum + max(0, b.out - (b.from or origin))
                scene.count = scene.count + 1
            end
        end
        ratio = sum / span / want
        if ratio > 1.06 then
            if ratio > 1.3 and shape.chain > 1 then
                shape.chain = shape.chain - 1
            elseif ratio > 1.2 and shape.arms > 1 then
                shape.arms = shape.arms - 1
            else
                shape.gap = min(2.8, shape.gap * min(1.6, ratio ^ 1.3))
            end
        elseif ratio < 0.94 then
            if shape.gap > 0.62 then
                shape.gap = max(0.6, shape.gap * max(0.6, ratio))
            elseif shape.arms < 5 and style.lead > 0 then
                shape.arms = shape.arms + 1
            elseif shape.chain < 3 then
                shape.chain = shape.chain + 1
            else
                break
            end
        else
            break
        end
    end
    scene.crowd = ratio
end

--- No shot may appear on top of the player. Runs while an event is alive.
function V.guard(a, e, clock)
    local shots, i = e.shots, e.born or 1
    while shots[i] and (shots[i].from or 0) <= clock do
        local b = shots[i]
        if e.muzzle then
            -- A stream looks at the player once, at the moment of birth.
            local x, y = e.muzzle.x, e.muzzle.y
            local u = (math.atan2 or math.atan)(a.player.y - y, a.player.x - x)
            local far = b.speed * ((b.from or clock) - e.origin)
            b.px, b.py, b.dx, b.dy = x, y, cos(u), sin(u)
            b.x, b.y = x - far * b.dx, y - far * b.dy
            b.out, e.projectedFrom = b.from + Machines.exit(b), nil
        end
        if (a.player.x - (b.px or b.x)) ^ 2 + (a.player.y - (b.py or b.y)) ^ 2 < 85 ^ 2 then
            b.out, b.gone, e.projectedFrom = -1, true, nil
        end
        i = i + 1
    end
    e.born = i
end
return V
