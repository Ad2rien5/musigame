local balance = require("music_run.balance")
local Machines = require("music_run.machines")
local Groove = require("music_run.groove")
-- The room is one big equalizer. Danger is called in amber and lands exactly on
-- a drum the player can hear, so every strike asks for one step in time. Kicks
-- raise columns and ask for a step sideways, snares close rows and ask for a
-- step up or down.
local S = {}
local floor, max, min, abs = math.floor, math.max, math.min, math.abs
local left, right, top, bottom = 64, 1216, 72, 648
S.pad = 11
S.rise = 0.05
S.immunity = 1.2
local lanes = { column = { 8, left, 144 }, row = { 4, top, 144 } }
-- Main strikes in a bar of two seconds, by star.
local count = {
    verse = { 1, 1, 2, 2, 2 },
    bridge = { 1, 1, 1, 1, 1 },
    build = { 2, 2, 3, 3, 3 },
    chorus = { 2, 3, 4, 4, 4 },
}
-- Lanes covered out of a repeating group.
local cover = { verse = { 1, 3 }, bridge = { 1, 3 }, build = { 1, 2 }, chorus = { 1, 2 } }

--- Is there really a new sound here? Nothing may land on silence.
local function heard(c, t, v)
    for _, key in ipairs({ "kick", "snare", "drums", "bass", "other", "vocals" }) do
        for k = -1, 1 do
            local x = v(c, key, t + 0.04 * k)
            if x > 0.2 and x - v(c, key, t + 0.04 * k - 0.1) > 0.05 then
                return true
            end
        end
    end
    return false
end
S.heard = heard

--- The first long note of a bar: when it starts and when it lets go.
local function long(c, bar, v)
    for _, t in ipairs(bar.beats) do
        local key = v(c, "voice", t) > 0.5 and "vocals" or "other"
        local level, stop = 0.45 * c.loud[key], t
        while stop < t + 2.8 and v(c, key, stop) > level do
            stop = stop + 0.04
        end
        if stop - t > 1.4 then
            return t, stop
        end
    end
end

--- Moments of one bar, chosen from the rhythm the whole scene repeats.
local function hits(c, scene, b, v, mode)
    local g, bar, name = scene.groove, scene.bars[b], scene.style.name
    local size = max(0.75, min(2, (bar.stop - bar.time) / 2))
    local n = max(1, floor((count[name][scene.star] + (name == "verse" and 0 or mode.more)) * size + 0.5))
    local list, snares = {}, 0
    for _, h in ipairs(g.hits) do
        if h.voice ~= "hat" then
            snares = snares + (h.voice == "snare" and 1 or 0)
            list[#list + 1] = h
        end
    end
    -- When one drum does nearly everything, the count decides: one and three
    -- raise columns, two and four close rows.
    local mixed = snares >= 0.25 * #list and snares <= 0.75 * #list
    local function voice(h)
        if mixed then
            return h.voice
        end
        return floor((h.slot - 1) / 4) % 2 == 1 and "snare" or "kick"
    end
    if name == "verse" and n == 1 then
        -- One question at a time: a bar sideways, then a bar up or down.
        local want, kept = b % 2 == 1 and "kick" or "snare", {}
        for _, h in ipairs(list) do
            if voice(h) == want then
                kept[#kept + 1] = h
            end
        end
        list = #kept > 0 and kept or list
    end
    local pattern, out = { hits = list }, {}
    for _, h in ipairs(Groove.pick(pattern, bar, n, mode.gap)) do
        local t = Groove.time(c, g, bar, h, v)
        if t then
            out[#out + 1] = { time = t, voice = voice(h), slot = h.slot, power = h.power }
        end
    end
    -- A busy chorus also answers beats the pattern leaves out, if they sound.
    for i, t in ipairs(name == "chorus" and bar.beats or {}) do
        local free = #out < n and heard(c, t, v)
        for _, h in ipairs(out) do
            free = free and abs(h.time - t) >= mode.gap
        end
        if free then
            out[#out + 1] = { time = t, voice = i % 2 == 0 and "snare" or "kick", slot = 4 * i - 3, power = 0.5 }
        end
    end
    table.sort(out, function(x, y)
        return x.time < y.time
    end)
    return out
end

function S.compose(c, plan, v)
    local events, last = {}, -9
    local mode = balance.steps[c.mode or "normal"]
    for number, scene in ipairs(plan.scenes) do
        local style, step = scene.style, 0
        local quiet, before, run = 0, nil, 0
        local function emit(t, voice, more)
            step = step + 1
            local q = more or {}
            -- Never three times the same step.
            if voice ~= "sweep" then
                local lane = voice == "snare" and "snare" or "kick"
                run = lane == before and run + 1 or 1
                if run > 2 then
                    voice, lane, run = lane == "kick" and "snare" or "kick", lane == "kick" and "snare" or "kick", 1
                end
                before = lane
            end
            q.machine, q.scene, q.phase, q.star, q.step, q.lane = "equalizer", scene, scene.phase, scene.star, step, voice
            q.time, q.launchTime, q.impactTime = t - S.rise, t - S.rise, t
            q.warningTime = t - (q.warn or mode.warn)
            q.force, q.pattern, q.gap = scene.heat, voice, min(2, t - last)
            -- The step follows the melody: up and right when it climbs.
            local bar = scene.bars[1].stop - scene.bars[1].time
            q.dir = v(c, "pitch", t + 0.05) >= v(c, "pitch", max(0, t - bar / 2)) and 1 or -1
            events[#events + 1] = q
            last = t
        end
        for b = number == 1 and 2 or 1, #scene.bars do
            local bar = scene.bars[b]
            local relief = b == 1 and style.relief
            local from, stop
            if not relief and style.name ~= "chorus" and b % 4 == 3 then
                from, stop = long(c, bar, v)
            end
            if from and from - last >= 0.9 and from >= quiet and stop < scene.clear and v(c, "hush", from) < 0.1 then
                emit(from, "sweep", { warn = max(1, mode.warn), finish = stop })
                last, quiet = stop, stop + 0.6
            elseif not relief then
                for _, h in ipairs(hits(c, scene, b, v, mode)) do
                    local t = h.time
                    if t - last >= mode.gap - 0.01 and t >= quiet and t < scene.stop - 0.05 and t < plan.finish - 0.6 and v(c, "hush", t + 0.05) < 0.1 then
                        local heavy = style.name == "chorus" and h.slot == 1 and b % 4 == 1 and t - last > 0.7
                        heavy = heavy and v(c, "bass", t + 0.05) > 0.4 * c.loud.bass
                        emit(t, heavy and "bass" or h.voice, { slot = h.slot, warn = heavy and max(1.1, mode.warn) or nil })
                    end
                end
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

--- Which lanes a strike covers. The lane of the player is always one of them,
-- and so is every lane the strike before it leaves open.
local function cut(q, n, lane, before, mode)
    local group = cover[q.scene.style.name]
    local run, period = group[1], group[2]
    if q.scene.style.name == "chorus" then
        run, period = 1, 2
        if q.star >= mode.wide and not before then
            run, period = 2, 3
        end
    end
    local dir = q.dir
    if lane + dir < 0 or lane + dir >= n then
        dir = -dir
    end
    local mask = {}
    if before then
        -- Slide the open lanes by one, so nobody can wait inside a gap.
        local open
        for i = 0, n - 1 do
            open = not before[i] and (not open or abs(i - lane) < abs(open - lane)) and i or open
        end
        lane = open or lane
        if lane + dir < 0 or lane + dir >= n then
            dir = -dir
        end
    elseif q.lane == "bass" or q.scene.style.name == "verse" and (q.scene.index + floor(q.step / 4)) % 2 == 1 then
        local wide = q.lane == "bass" and 4 or n == 4 and 2 or 3
        for k = 0, wide - 1 do
            local i = lane - dir * k
            if i >= 0 and i < n then
                mask[i] = true
            end
        end
        return mask, lane
    end
    for i = 0, n - 1 do
        -- The player's lane is the last of its run, so the exit is next door.
        mask[i] = (dir * (lane - i)) % period < run
    end
    return mask, lane
end

local function build(e, q, axis, mask, lane, v, c)
    local n, from, size = lanes[axis][1], lanes[axis][2], lanes[axis][3]
    e.rects, e.mask, e.axis = {}, mask, axis
    for i = 0, n - 1 do
        if mask[i] then
            local a, b = from + i * size, from + (i + 1) * size
            if axis == "column" then
                -- Calm scenes keep the uneven skyline of an equalizer.
                local tall = q.scene.style.name ~= "chorus" and i ~= lane and 0.66 + 0.3 * v(c, Machines.keys[i + 1], q.impactTime) or 1
                e.rects[#e.rects + 1] = { a, bottom - 576 * min(1, tall), b, bottom }
            else
                e.rects[#e.rects + 1] = { left, a, right, b }
            end
        end
    end
end

--- Can the player still get through everything that is called? A walk over the
-- room at 60 percent of the ship's speed, from where it is now.
function S.escape(a, e)
    local list, stop = { e }, e and e.stop or a.time
    for _, o in ipairs(a.active) do
        if o.steps and o ~= e then
            list[#list + 1], stop = o, max(stop, o.stop)
        end
    end
    local cell = 24
    local tick = cell / (0.6 * 430)
    local wide, high = 48, 24
    local col = max(0, min(wide - 1, floor((a.player.x - left) / cell)))
    local row = max(0, min(high - 1, floor((a.player.y - top) / cell)))
    local here, t = { [row * wide + col] = true }, a.time
    while t < stop do
        t = t + tick
        local shapes = {}
        for _, o in ipairs(list) do
            if t > o.time - tick and t < o.stop + tick then
                shapes[#shapes + 1] = Machines.shape(o, max(o.time + S.rise, min(o.stop, t)))
            end
        end
        local after, any = {}, false
        local function visit(i)
            if after[i] == nil then
                local x, y = left + (i % wide + 0.5) * cell, top + (floor(i / wide) + 0.5) * cell
                local free = true
                for _, h in ipairs(shapes) do
                    free = free and not Machines.danger(h, x, y, S.pad)
                end
                after[i], any = free, any or free
            end
        end
        for i, alive in pairs(here) do
            if alive then
                local x = i % wide
                visit(i)
                if x > 0 then
                    visit(i - 1)
                end
                if x < wide - 1 then
                    visit(i + 1)
                end
                if i >= wide then
                    visit(i - wide)
                end
                if i < wide * (high - 1) then
                    visit(i + wide)
                end
            end
        end
        if not any then
            return false
        end
        here = after
    end
    return true
end

--- Lock one strike to where the player stands now. It never moves afterwards.
function S.make(a, q, v)
    local c, p = a.chart, a.player
    local mode = balance.steps[c.mode or "normal"]
    local e = Machines.event(q, "step")
    e.steps, e.round, e.scored, e.lane = true, true, true, q.lane
    e.impactTime, e.rise = q.impactTime, S.rise
    if q.lane == "sweep" then
        -- A bar rides the long note across the room and leaves with it.
        local half = mode.gate / 2
        local up = p.y > 330 and p.y < 390 and q.dir > 0 or p.y >= 390
        local y = max(top + half + 10, min(bottom - half - 10, p.y + (up and -1 or 1) * (half + 100)))
        e.sweep = { from = p.x > 640 and left - 20 or right + 20, to = p.x > 640 and right + 20 or left - 20, y = y, half = half }
        e.stop = q.finish
        e.rects = {}
    else
        local hold = min(0.2, 0.34 * mode.gap)
        e.stop = q.impactTime + (q.lane == "bass" and 1.3 or 1) * hold
        local axis = q.lane == "snare" and "row" or "column"
        e.close = axis == "row"
        local n, from, size = lanes[axis][1], lanes[axis][2], lanes[axis][3]
        local lane = max(0, min(n - 1, floor(((axis == "row" and p.y or p.x) - from) / size)))
        local before
        for _, o in ipairs(a.active) do
            if o.steps and o.axis == axis and o.stop > a.time and o.time < e.time and e.time - o.time < 1.1 then
                before = o.mask
            end
        end
        local mask, core = cut(q, n, lane, before, mode)
        build(e, q, axis, mask, core, v, c)
        -- Someone who already missed the strike before this one is safe for a
        -- moment after the hit, so the beat goes on.
        if not S.escape(a) then
            return e
        end
        for far = n - 1, 1, -1 do
            if S.escape(a, e) then
                break
            end
            -- Too much at once: open the lanes farthest from the player first.
            for _, i in ipairs({ core - far, core + far }) do
                mask[i] = nil
            end
            build(e, q, axis, mask, core, v, c)
        end
    end
    if S.escape(a) and not S.escape(a, e) then
        a.stats.skipped = a.stats.skipped + 1
        return nil
    end
    return e
end

return S
