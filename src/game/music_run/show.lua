local balance = require("music_run.balance")
local Groove = require("music_run.groove")
local Jumps = require("music_run.jumps")
local Machines = require("music_run.machines")
local Steps = require("music_run.steps")
-- A song is a show of short scenes. Every scene has one idea and asks for one
-- kind of move, repeats the drum pattern of its bars and then makes room for the
-- next idea.
local S = {}
local pi, floor, max, min, abs = math.pi, math.floor, math.max, math.min, math.abs

S.ideas = { "drumkit", "equalizer", "turntable", "strings", "lasers", "rush", "cover", "spot", "rain" }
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
        rain = 4 * (scene.groove.fit - 0.45),
    }
end

--- Give every scene an idea. The chorus keeps its own, no idea follows itself,
-- and one that was just used waits until the others had their turn.
function S.cast(c, plan, v)
    local used, chorus, rains = {}, {}, 0
    for i, scene in ipairs(plan.scenes) do
        local before = plan.scenes[i - 1]
        local loud = scene.style.name == "chorus"
        local fits, best, score = taste(c, scene, before, v), nil, nil
        for _, idea in ipairs(S.ideas) do
            local x = max(-1.5, min(1.5, fits[idea])) - 1.7 * (used[idea] or 0)
            local free = not before or before.machine ~= idea
            free = free and not (i == 1 and (special[idea] or idea == "rain"))
            free = free and not (special[idea] and #scene.bars < 3)
            free = free and not (idea == "spot" and scene.heat > 0.75)
            free = free and not (idea == "rain" and 3 * (rains + 1) > #plan.scenes + 1)
            free = free and not (idea == "rush" and i == #plan.scenes)
            if loud then
                -- A long chorus takes turns between two ideas of its own.
                if chorus[idea] then
                    x = x + 20
                end
            elseif chorus[idea] then
                x = x - 2.5
            end
            if free and (not best or x > score) then
                best, score = idea, x
            end
        end
        used[best] = (used[best] or 0) + 1
        rains = rains + (best == "rain" and 1 or 0)
        if loud then
            chorus[best] = true
        end
        scene.machine, scene.visit = best, used[best]
        scene.special = special[best] and best or nil
        scene.slot.machine, scene.slot.special = best, scene.special
    end
end

-- ---------------------------------------------------------------- Timing

--- The moments a scene strikes: the same places of every bar, if they sound.
local function moments(c, scene, v, space, from, to)
    local list, last, g = {}, -9, scene.groove
    local function add(t, voice)
        if t >= from and t < to and t - last >= space - 0.02 and v(c, "hush", t + 0.05) < 0.1 then
            list[#list + 1], last = { time = t, voice = voice }, t
            return true
        end
    end
    for _, bar in ipairs(scene.bars) do
        local any = false
        for _, h in ipairs(Groove.pick(g, bar, 8, space)) do
            local t = Groove.time(c, g, bar, h, v)
            if t and Steps.heard(c, t, v) and add(t, h.voice) then
                any = true
            end
        end
        -- Where the pattern falls silent, a beat that still sounds takes over.
        for _, t in ipairs(any and {} or bar.beats) do
            if Steps.heard(c, t, v) then
                add(t, "kick")
            end
        end
    end
    return list
end

function S.compose(c, plan, v)
    Jumps.clocks(c, plan, v)
    local mode, events = balance.show[c.mode or "normal"], {}
    for _, scene in ipairs(plan.scenes) do
        local idea, star = scene.machine, scene.star
        local chorus, step = scene.style.name == "chorus", 0
        local calm = (1 + 0.35 * (1 - scene.heat)) * mode.ease[star]
        -- A returning chorus is a little busier each time.
        calm = max(1, calm - (chorus and 0.06 * (scene.visit - 1) or 0))
        local function emit(q, t, warn)
            step = step + 1
            q.machine, q.scene, q.phase, q.star, q.step = idea, scene, scene.phase, star, step
            q.time, q.launchTime, q.impactTime, q.warningTime = t, t, q.impactTime or t, t - warn
            q.force, q.pattern, q.show = scene.heat, idea, true
            events[#events + 1] = q
        end
        local space = mode.pause * calm * (slow[idea] or 1)
        local from, to = scene.time + (chorus and 0.9 or mode.warn), min(scene.stop - 0.4, plan.finish - 0.6)
        if idea == "rain" then
            Jumps.rows(c, plan, scene, mode, calm, emit, from - 0.5, to, v)
        elseif idea == "rush" then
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
                local warn = min(mode.warn, h.time - scene.time)
                emit({ drum = h.voice, impactTime = h.time }, special[idea] and h.time or h.time - Steps.rise, warn)
            end
        end
        if chorus and idea ~= "rain" and not special[idea] and star >= 3 and mode.escort then
            Jumps.escort(c, plan, scene, mode, emit, from, to, v)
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
        local nx, ny = math.cos(u), math.sin(u)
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
function shapes.lasers(e, q, hard, mode)
    -- All lamps swing together and keep turning while they burn.
    local now, after = 0.55 * math.sin(0.9 * q.step), 0.55 * math.sin(0.9 * (q.step + 1))
    e.beams, e.thick, e.hold = {}, mode.light, mode.hold + 0.15
    local turn = max(-0.4, min(0.4, 0.5 * (after - now)))
    for i, x in ipairs(Machines.lamps) do
        if not mode.lamps or (i + q.step) % 2 == 0 then
            e.beams[#e.beams + 1] = { x, 72, pi / 2 + now, turn }
        end
        if hard and (i + q.step) % 2 == 0 then
            e.beams[#e.beams + 1] = { x, 72, pi / 2 - now, -turn }
        end
    end
end

--- One strike. It is skipped when shots and strike together would trap somebody.
function S.make(a, q, v)
    local mode = balance.show[a.chart.mode or "normal"]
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
