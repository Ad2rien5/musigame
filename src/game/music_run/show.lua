local balance = require("music_run.balance")
local Groove = require("music_run.groove")
local Machines = require("music_run.machines")
local Steps = require("music_run.steps")
local Voices = require("music_run.voices")
-- A song is a fight against one machine. Every scene is a pattern of bullets
-- with a name: one shape that fills the room and one shot aimed at the player.
-- A big strike ends the scene, and now and then a quiet idea gives a rest.
local S = {}
local pi, floor, ceil, max, min, abs = math.pi, math.floor, math.ceil, math.max, math.min, math.abs
local sin, cos = math.sin, math.cos

S.ideas = { "drumkit", "equalizer", "turntable", "strings", "lasers", "rush", "cover", "spot" }
local special = { rush = true, cover = true, spot = true }
-- Some ideas need more time between two strikes than others.
local slow = { cover = 1.75, spot = 1.45, rush = 1.1 }

-- ---------------------------------------------------------------- Casting

--- How well the sound of a scene fits every idea. Centre and spread come from
-- 32 varied recordings and only level the scales.
local function taste(c, scene, before, v)
    local z, n = { drums = 0, bass = 0, vocals = 0, other = 0, hat = 0 }, 0
    for t = scene.time, scene.stop, 0.2 do
        n = n + 1
        for key in pairs(z) do
            z[key] = z[key] + v(c, key, t)
        end
    end
    local sum = z.drums + z.bass + z.vocals + z.other + z.hat + 1e-6
    local d, b, s, o, h = z.drums / sum, z.bass / sum, z.vocals / sum, z.other / sum, z.hat / sum
    local rise = before and scene.heat - before.heat or 0
    return {
        drumkit = (d - 0.166) / 0.053,
        equalizer = (b - 0.25) / 0.069,
        turntable = (s + 0.5 * o - 0.387) / 0.086,
        strings = (o - 0.308) / 0.089,
        lasers = (0.5 * s + 3 * h - 0.247) / 0.039,
        rush = 9 * (rise - 0.1),
        cover = (d + 0.6 * b - 0.316) / 0.045 - 3 * max(0, 0.35 - scene.heat),
        spot = (s - 0.233) / 0.088 + 4 * (0.4 - scene.heat),
    }
end

--- Give every scene an idea. The chorus keeps its own, no idea follows itself,
-- and one that was just used waits until the others had their turn. At most
-- every fourth scene is a rest from the bullets, and no rest comes twice.
function S.cast(c, plan, v)
    local used, chorus, rests = {}, {}, 0
    for i, scene in ipairs(plan.scenes) do
        local before = plan.scenes[i - 1]
        local loud = scene.style.name == "chorus"
        local fits, best, score = taste(c, scene, before, v), nil, nil
        for _, idea in ipairs(S.ideas) do
            local x = max(-1.5, min(1.5, fits[idea])) - 1.7 * (used[idea] or 0)
            local free = not before or before.machine ~= idea
            if special[idea] then
                free = free and i > 1 and i < #plan.scenes and #scene.bars >= 3 and not used[idea] and not before.special
                -- Shots have to be in the air when the player strikes back.
                free = free and not plan.scenes[i + 1].blast
                free = free and 4 * (rests + 1) <= #plan.scenes and scene ~= plan.climax
                free = free and (idea == "rush" or not loud) and not (idea == "spot" and scene.heat > 0.75)
            elseif loud then
                -- A long chorus takes turns between two patterns of its own.
                x = x + (chorus[idea] and 20 or 0)
            elseif chorus[idea] then
                x = x - 2.5
            end
            if free and (not best or x > score) then
                best, score = idea, x
            end
        end
        used[best] = (used[best] or 0) + 1
        rests = rests + (special[best] and 1 or 0)
        if loud and not special[best] then
            chorus[best] = true
        end
        scene.machine, scene.visit = best, used[best]
        scene.special = special[best] and best or nil
        scene.slot.machine, scene.slot.special = best, scene.special
    end
end

-- ---------------------------------------------------------------- Timing

--- The moments a scene plays: the same places of every bar, if they sound.
local function moments(c, scene, v, space, from, to, only)
    local list, last, g = {}, -9, scene.groove
    local hits = {}
    for _, h in ipairs(g.hits) do
        hits[#hits + 1] = (not only or h.voice == only) and h or nil
    end
    g = { hits = hits }
    local function add(t, voice)
        if t >= from and t < to and t - last >= space - 0.03 and v(c, "hush", t + 0.05) < 0.1 and Steps.heard(c, t, v) then
            list[#list + 1], last = { time = t, voice = voice }, t
            return true
        end
    end
    for _, bar in ipairs(scene.bars) do
        local any, grid = false, Groove.grid(bar)
        for _, h in ipairs(Groove.pick(g, bar, 16, space - 0.03)) do
            any = add(grid[h.slot], h.voice) or any
        end
        -- Where the pattern falls silent, a beat that still sounds takes over.
        for i, t in ipairs(any and {} or bar.beats) do
            if not only or i % 2 == 0 then
                add(t, only or "kick")
            end
        end
    end
    return list
end

--- The waves of a pattern leave on the steps of the song, because that is when all
-- shots move. A step with a drum sends a full wave and a softer one a thin wave,
-- so the pattern shows the rhythm of the song. Silence sends nothing.
local function flow(c, plan, scene, v, space, from, to)
    local list, last, strong = {}, -9, 0
    local function add(t, soft)
        if t >= from and t < to and t - last >= space - 0.05 and v(c, "hush", t + 0.05) < 0.1 and v(c, "energy", t) > 0.03 and (soft or Steps.heard(c, t, v)) then
            local loud = 0
            for k = -1, 1 do
                for _, key in ipairs({ "kick", "snare" }) do
                    local x = v(c, key, t + 0.04 * k)
                    loud = x - v(c, key, t + 0.04 * k - 0.1) > 0.05 and max(loud, x) or loud
                end
            end
            list[#list + 1], last = { time = t, thin = loud < 0.2 }, t
            strong = strong + (loud < 0.2 and 0 or 1)
        end
    end
    local steps = plan.steps or plan.beats
    for i, t in ipairs(steps) do
        local long = (steps[i + 1] or t) - t
        -- Where the beats are lost, the flow goes on in the tempo of the song.
        local parts = max(1, floor(long / plan.unit + 0.5))
        for k = 0, parts - 1 do
            add(t + long * k / parts, t - last > 1.9 * max(space, plan.beat) or parts > 1)
        end
    end
    -- A song without drums has no strong steps. Then every wave is a full one.
    for _, h in ipairs(list) do
        h.thin = h.thin and 4 * strong > #list
    end
    return list
end

--- How fast the shots of a scene fly and how far apart they stand.
local function tune(scene, mode)
    local u = (scene.star - 1) / 4
    local loud = scene.style.name == "chorus"
    return mode.speed[1] + (mode.speed[2] - mode.speed[1]) * (0.6 * u + 0.4 * scene.heat),
        mode.gap * (1.12 - 0.12 * u) * (loud and 1 or 1.05)
end

function S.compose(c, plan, v)
    local mode, events = balance.show[c.mode or "normal"], {}
    local unit = plan.unit
    for _, scene in ipairs(plan.scenes) do
        local idea, star = scene.machine, scene.star
        local chorus, step = scene.style.name == "chorus", 0
        local calm = (1 + 0.35 * (1 - scene.heat)) * mode.ease[star]
        local function emit(q, t, warn)
            step = step + 1
            q.machine, q.scene, q.phase, q.star, q.step = idea, scene, scene.phase, star, q.step or step
            q.time, q.launchTime, q.impactTime, q.warningTime = t, t, q.impactTime or t, t - warn
            q.force, q.pattern, q.show = scene.heat, idea, true
            events[#events + 1] = q
        end
        local after = plan.scenes[scene.index + 1]
        local to = min(scene.stop - 0.4, plan.finish - 0.6)
        if scene.special then
            local space = mode.pause * calm * slow[idea]
            local from = scene.time + mode.warn
            if idea == "rush" then
                for _, h in ipairs(moments(c, scene, v, space, scene.time + mode.flight, scene.clear - 0.2)) do
                    local start
                    for _, t in ipairs(plan.steps or plan.beats) do
                        start = t >= scene.time - 0.01 and t <= h.time - mode.flight and t or start
                    end
                    if start and h.time - start < mode.flight + 1 then
                        emit({ arrive = h.time, impactTime = h.time, soft = c.mode == "easy" and step % 4 == 1 }, start, 0.9)
                    end
                end
            else
                for _, h in ipairs(moments(c, scene, v, space, from, to)) do
                    emit({ drum = h.voice, impactTime = h.time }, h.time, min(mode.warn, h.time - scene.time))
                end
            end
        else
            local speed, gap = tune(scene, mode)
            local from, last = scene.time - 0.01, scene.bars[#scene.bars]
            -- The last bar belongs to the big strike, or to the shots that are about
            -- to be blown away.
            local strike
            for _, h in ipairs(#scene.bars > 2 and idea ~= "lasers" and not (after and after.blast) and moments(c, scene, v, 0.3, last.time + 0.2, to) or {}) do
                strike = strike or h
            end
            local stop = strike and strike.time - 0.55 * mode.warn or after and after.special and to - 0.8 or after and after.blast and scene.stop or to
            -- The ways through lead along the flight, so waves may follow closer
            -- than the shots stand side by side.
            local wait = unit * max(1, ceil(mode.rows * gap / speed / unit - 0.4))
            if idea == "turntable" then
                wait = unit
            end
            local list = flow(c, plan, scene, v, wait, from, stop)
            for i, h in ipairs(list) do
                emit({ shot = "shape", step = i, thin = h.thin, speed = speed, gap = gap }, h.time, 0.9)
            end
            local n = 0
            for _, h in ipairs(moments(c, scene, v, max(unit, mode.aim * plan.beat), scene.time + 0.9, stop - 0.3, "snare")) do
                n = n + 1
                emit({ shot = "aim", step = n, speed = speed }, h.time, 0.5)
            end
            if idea == "lasers" then
                -- Two beams split the room for two bars, then they rest for one.
                for b = 1, #scene.bars, 3 do
                    local at = b == 1 and scene.bars[1].beats[3] or scene.bars[b].time
                    local stay = (scene.bars[b + 1] or scene.bars[b]).stop - 0.3 - (at or 0)
                    if at and stay > 1.2 and Steps.heard(c, at, v) then
                        emit({ beam = true, step = b, hold = min(stay, scene.stop - 0.4 - at) }, at, min(mode.warn, max(0.95, at - scene.time + 0.5)))
                    end
                end
            end
            if strike then
                emit({ drum = strike.voice, impactTime = strike.time, step = scene.index + (chorus and 1 or 0) }, strike.time - Steps.rise, mode.warn)
            end
        end
    end
    table.sort(events, function(a, b)
        if a.warningTime ~= b.warningTime then
            return a.warningTime < b.warningTime
        end
        return a.time < b.time
    end)
    return events
end

-- ---------------------------------------------------------------- Bullets

-- Every wave starts where the one before it was, only a little further around.
-- So the ways through move slowly, and there are always several of them. All
-- positions follow the shared clock, which moves one step on every beat.
local waves = {}
function waves.turntable(e, q, beat)
    -- Arms of a spiral. Fly around the record together with them.
    local arms = max(3, floor(2 * pi * 250 / (1.3 * q.gap) + 0.5))
    local dir = q.scene.index % 2 == 0 and 1 or -1
    Voices.fan(e, 640, 360, Machines.disc, dir * 0.3 * beat + q.scene.index, 2 * pi, arms, q.speed, "orb")
end
function waves.drumkit(e, q)
    -- Rings of the kick. In a chorus both side drums take turns.
    local loud = q.scene.style.name == "chorus"
    local d = loud and Machines.drums[q.step % 2 == 0 and "snare" or "hat"] or Machines.drums.kick
    local n = max(5, floor(pi * 330 / q.gap + 0.5))
    local shift = 0.29 * floor(loud and q.step / 2 or q.step) % 1 * pi / n
    Voices.fan(e, d[1], d[2], d[3], -0.12 + shift, pi, n, q.speed, "orb")
end
function waves.equalizer(e, q, beat)
    -- A curtain that sways as it falls.
    local x = 640 + 0.8 * q.gap * sin(0.42 * beat) + 0.5 * q.gap
    x = x - q.gap * ceil((x - 64) / q.gap)
    while x < 1216 do
        if x > 70 and x < 1210 then
            Voices.add(e, x, 78, pi / 2, q.speed, "orb")
        end
        x = x + q.gap
    end
end
function waves.strings(e, q, beat)
    -- Every string sends its notes the other way, and all of them swing.
    local n = max(3, floor(576 / (1.02 * q.gap) + 0.5))
    local wide = 576 / n
    for i = 1, n do
        local right = (i + q.scene.index) % 2 == 0
        Voices.add(e, right and 70 or 1210, 72 + (i - 0.5 + 0.34 * sin(0.5 * beat)) * wide, right and 0 or pi, 1.35 * q.speed, "orb")
    end
end
function waves.lasers(e, q, beat)
    -- A thin rain from the lamps between the beams.
    for i, x in ipairs(Machines.lamps) do
        Voices.fan(e, x, 72, 14, pi / 2 - 0.42 + 0.42 * sin(0.4 * beat + 0.12 * i), 0.84, q.gap < 85 and 3 or q.gap < 135 and 2 or 1, q.speed, "orb")
    end
end

--- A line of needles at the place where the player stood when it was called.
-- It reaches that place exactly on a beat. One step to the side is enough.
local function aim(a, e, q, mode)
    local p, unit = a.player, a.chart.plan.unit
    q.voice, q.nth, q.bar = "fan", q.step, q.step
    local x, y = Voices.muzzle(q, p)
    local far = max(120, math.sqrt((p.x - x) ^ 2 + (p.y - y) ^ 2))
    local beats = max(2, floor(far / (1.35 * q.speed * unit) + 0.5))
    local speed = min(1.6 * q.speed, far / (beats * unit))
    local u = (math.atan2 or math.atan)(p.y - y, p.x - x)
    local n = q.star >= 3 and mode.fan or 1
    for depth = 0, 1 do
        local wait = 34 * depth / speed
        for i = 0, n - 1 do
            Voices.add(e, x, y, u + 0.26 * (i - (n - 1) / 2), speed, "aim", depth > 0 and { clock = e.origin + wait, wait = wait } or nil)
        end
    end
    e.aim, e.target = { x = x, y = y, angle = u }, { x = p.x, y = p.y }
    e.impactTime = q.time + beats * unit
end

function S.shoot(a, q, v)
    local c, e = a.chart, Machines.event(q, "shots")
    e.show, e.voice, e.core, e.shots = true, q.shot, S.core, {}
    e.origin = v(c, "flowClock", q.time)
    if q.shot == "aim" then
        aim(a, e, q, balance.show[c.mode or "normal"])
    else
        waves[q.machine](e, q, e.origin / c.plan.unit)
        for i = #e.shots, 1, -1 do
            if q.thin and q.machine ~= "turntable" and (i + q.step) % 2 == 0 then
                table.remove(e.shots, i)
            end
        end
    end
    return Machines.finish(c, e, v)
end
-- The body of a shot as it is drawn.
S.core = 8

--- Two beams swing slowly through the room and split it in three.
function S.beam(q, mode)
    local e = Machines.event(q, "step")
    local side = q.step % 2 == 0 and 1 or -1
    e.steps, e.rise, e.hold, e.thick, e.beams = true, 0.12, q.hold, 0.4 * mode.light, {}
    local lean = 0.36
    for _, x in ipairs({ Machines.lamps[2], Machines.lamps[4] }) do
        e.beams[#e.beams + 1] = { x, 72, pi / 2 + side * lean, -2 * side * lean / q.hold }
    end
    e.stop = q.time + q.hold
    return e
end

-- ---------------------------------------------------------------- Strikes

--- Patterns walk one place per strike and turn around after eight, so the eye
-- learns them and the next one is no surprise.
local function walk(q)
    local n = (q.step - 1) % 16
    return (n < 8 and n or 15 - n) + q.scene.index
end

-- Every strike leaves at least half of the room and two ways out.
local shapes = {}
function shapes.equalizer(e, q, hard)
    local wide = hard and 1 or 2
    e.rects, e.hang = {}, q.drum == "snare"
    for i = 0, 7 do
        if (i - walk(q)) % (2 * wide) < wide then
            local x = 64 + 144 * i
            -- Neighbours form one block, so there is no hair line between them.
            local last = e.rects[#e.rects]
            if last and last[3] == x then
                last[3] = x + 144
            else
                e.rects[#e.rects + 1] = { x, 72, x + 144, 648 }
            end
        end
    end
end
function shapes.turntable(e, q)
    -- Three burning fans turn by one slice on every strike.
    local size = 2 * pi / Machines.slices
    e.wedges = {}
    for i = 0, Machines.slices - 1 do
        if (i - walk(q)) % 4 < 2 then
            e.wedges[#e.wedges + 1] = { (i + 0.5) * size, 760 }
        end
    end
end
function shapes.strings(e, q, hard)
    e.kind, e.lines, e.thick = "string", {}, 40
    for i, y in ipairs(Machines.strings) do
        if (i - walk(q)) % (hard and 2 or 3) == 0 then
            e.lines[#e.lines + 1] = { 640, y, 0, 1 }
        end
    end
end
function shapes.drumkit(e, q, _, mode)
    if q.step % 3 == 0 then
        -- The snare cuts the room with parallel sticks and leans the other way next time.
        local u = (q.step % 2 == 0 and 1 or -1) * 0.62
        local nx, ny = cos(u), sin(u)
        e.kind, e.lines, e.thick = "snare", {}, 30
        for k = -4, 4 do
            local s = 640 * nx + 360 * ny + mode.sticks * (k + (q.step / 3 % 3) / 3)
            e.lines[#e.lines + 1] = { s * nx, s * ny, nx, ny }
        end
        return
    end
    -- The kick is a wave that walks away from its drum, one ring per strike.
    local d, k = Machines.drums.kick, (q.step - 1 - floor((q.step - 1) / 3)) % 6
    e.kind, e.arcs = "kick", {}
    for i = 0, mode.rings - 1 do
        local near = d[3] + 118 * ((k + 3 * i) % 6)
        e.arcs[#e.arcs + 1] = { d[1], d[2], near, near + 118, -0.3, pi + 0.3 }
    end
end

--- One strike. It is skipped when shots and strike together would trap somebody.
function S.make(a, q, v)
    local mode = balance.show[a.chart.mode or "normal"]
    if q.beam then
        return S.beam(q, mode)
    elseif q.shot then
        return S.shoot(a, q, v)
    end
    local e = Machines.event(q, "step")
    e.steps, e.round, e.scored = true, true, true
    e.impactTime, e.rise, e.hold = q.impactTime, Steps.rise, mode.hold
    shapes[q.machine](e, q, a.chart.mode == "hell", mode)
    e.stop = q.impactTime + e.hold
    if Steps.escape(a, e, v) or not Steps.escape(a, nil, v) then
        return e
    end
    a.stats.skipped = a.stats.skipped + 1
end

return S
