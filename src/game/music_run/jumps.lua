local balance = require("music_run.balance")
local Groove = require("music_run.groove")
local Machines = require("music_run.machines")
local Steps = require("music_run.steps")
-- Shots do not flow here. Every shot belongs to one instrument and jumps one
-- step each time that instrument sounds. In between it hangs in the air, so the
-- player reads a still picture and moves with the drum.
local J = {}
local pi, cos, sin = math.pi, math.cos, math.sin
local floor, ceil, max, min, abs = math.floor, math.ceil, math.max, math.min, math.abs
local atan = math.atan2 or math.atan
local left, right, top, bottom = 64, 1216, 72, 648

-- Shortest time between two jumps, length of a jump and the part of a step
-- that is left for the slow drift until the next one.
J.space, J.leap, J.drift = 0.36, 0.14, 0.1
-- One look per instrument. Contact is the drawn body, without its soft edge.
J.kinds = { kick = "beat", snare = "clap", lead = "note", hunter = "homer" }
J.core = { kick = 11, snare = 11, lead = 9, hunter = 12 }
local keys = { kick = { "kick" }, snare = { "snare" }, lead = { "vocals", "other" } }
local all = { "kick", "snare", "drums", "bass", "other", "vocals" }

--- The strongest new sound among some layers near a moment, and when it starts.
local function onset(c, list, t, v)
    local best, at = 0, nil
    for _, key in ipairs(list) do
        for k = -1, 1 do
            local u = t + 0.04 * k
            local x = v(c, key, u)
            if x > 0.2 and x > best and x - v(c, key, u - 0.1) > 0.05 then
                best, at = x, u
            end
        end
    end
    return best, at
end

--- When one instrument makes its shots jump. A stronger hit may replace the one
-- just before it, and long silences borrow whatever else is heard.
local function hits(c, grid, list, v)
    local own, any, out = {}, {}, {}
    for _, t in ipairs(grid) do
        if v(c, "hush", t + 0.04) < 0.1 then
            local x, at = onset(c, list, t, v)
            if at then
                local last, before = own[#own], own[#own - 1]
                if not last or at - last.time >= J.space then
                    own[#own + 1] = { time = at, power = x }
                elseif x > 1.3 * last.power and (not before or at - before.time >= J.space) then
                    own[#own] = { time = at, power = x }
                end
            end
            x, at = onset(c, all, t, v)
            if at then
                any[#any + 1] = { time = at, power = x }
            end
        end
    end
    own[#own + 1] = { time = grid[#grid] + 9 }
    local now, j = grid[1] - 0.6, 1
    for _, h in ipairs(own) do
        while h.time - now > 1.2 do
            local best
            while any[j] and any[j].time < now + 0.6 do
                j = j + 1
            end
            for k = j, #any do
                if any[k].time > h.time - J.space or best and any[k].time > max(now + 1.2, any[j].time + 0.01) then
                    break
                end
                best = (not best or any[k].power > best.power) and any[k] or best
            end
            if not best then
                break
            end
            out[#out + 1], now = best.time, best.time
        end
        if h.power then
            out[#out + 1], now = h.time, h.time
        end
    end
    return out
end

--- One clock per instrument. It counts jumps: whole numbers are hits.
function J.clocks(c, plan, v)
    local grid = {}
    for _, scene in ipairs(plan.scenes) do
        for _, bar in ipairs(scene.bars) do
            for _, t in ipairs(Groove.grid(bar)) do
                grid[#grid + 1] = t
            end
        end
    end
    plan.jumps = {}
    for voice, list in pairs(keys) do
        local times = hits(c, grid, list, v)
        -- Everything takes off together when the song opens up.
        for _, h in ipairs(plan.hangs) do
            for i = #times, 1, -1 do
                if abs(times[i] - h.to) < J.space then
                    table.remove(times, i)
                end
            end
            times[#times + 1] = h.to
        end
        table.sort(times)
        local clock, i, still = {}, 0, c.features.hush
        for k = 1, #c.features.energy do
            local t = (k - 1) / c.fps
            while times[i + 1] and times[i + 1] <= t + 1e-6 do
                i = i + 1
            end
            local from, to = times[i], times[i + 1]
            local x = i
            if from then
                local u = min(1, (t - from) / J.leap)
                x = i - 1 + (1 - J.drift) * (1 - (1 - u) ^ 2) + J.drift * min(1, (t - from) / max(J.leap, (to or from + 2) - from))
            end
            clock[k] = still[k] > 0 and clock[k - 1] or max(x, clock[k - 1] or 0)
        end
        plan.jumps[voice] = times
        c.features[voice .. "Clock"] = clock
    end
end

-- How far apart the shots of one row are, how many rows the room holds, and how
-- long a step is compared with the others. The strings have a longer way to go.
local depth = { equalizer = 6.4, strings = 9.4, lasers = 7.2, turntable = 4.8, drumkit = 5.8 }
local width = { equalizer = 1152, strings = 576, lasers = 1460, turntable = 2 * pi * 330, drumkit = 1.1 * pi * 400 }

--- Two numbers decide a pattern: every how many jumps a row is born, and the
-- gap between its shots. The gap stays close to what a person can use.
local function fit(q, mode, want, spacing)
    local best, score
    for every = max(1, ceil(mode.pause / spacing - 0.15)), 6 do
        local gap = max(mode.gap[1], min(mode.gap[3], width[q.machine] * depth[q.machine] / (every * want)))
        local rows = width[q.machine] / gap * depth[q.machine] / every
        local miss = abs(math.log(gap / mode.gap[2])) + 1.5 * abs(math.log(rows / want))
        if not best or miss < score - 1e-9 then
            best, score = { every = every, gap = gap }, miss
        end
    end
    return best
end

local function within(times, from, to)
    local list = {}
    for i, t in ipairs(times) do
        if t >= from and t < to then
            list[#list + 1] = { time = t, index = i }
        end
    end
    return list
end

--- Who plays a scene. A verse is one instrument, a chorus is two at a time.
local function parts(c, plan, scene, v)
    local style = scene.style
    local function real(voice)
        local n = 0
        for _, h in ipairs(within(plan.jumps[voice], scene.time, scene.stop)) do
            n = n + (onset(c, keys[voice], h.time, v) > 0 and 1 or 0)
        end
        return n / (scene.stop - scene.time)
    end
    local kick, snare, lead = real("kick"), real("snare"), real("lead")
    local drum = snare > 1.2 * kick and "snare" or "kick"
    if style.name == "chorus" then
        return { "kick", "snare" }, lead > 0.5 and { drum, "lead" } or nil
    elseif lead > 0.6 and (style.name == "bridge" or style.lead > 0 or max(kick, snare) < 0.5) then
        return { "lead" }
    end
    return { drum }
end

function J.compose(c, plan, v)
    J.clocks(c, plan, v)
    local events, mode = {}, balance.jumps[c.mode or "normal"]
    local struck = -9
    for number, scene in ipairs(plan.scenes) do
        local style, count = scene.style, 0
        local chorus = style.name == "chorus"
        local function emit(q, t, lead)
            count = count + 1
            q.machine, q.scene, q.phase, q.star, q.step = scene.machine, scene, scene.phase, scene.star, count
            q.time, q.launchTime, q.impactTime, q.warningTime = t, t, t, t - lead
            q.force, q.pattern = scene.heat, scene.machine
            events[#events + 1] = q
        end
        local begin = scene.bars[1].time
        if number == 1 or style.relief then
            begin = scene.bars[2] and scene.bars[2].time or begin
        end
        -- Big strikes are accents: the entry of a chorus, fills and every other bar.
        local calls = {}
        for b, bar in ipairs(scene.bars) do
            local entry = chorus and b == 1 and number > 1
            local fill = scene.groove.fills[b] and b > 2
            if bar.time >= begin and (entry or fill or b % (chorus and 2 or 4) == 0) then
                local best, power
                for i, t in ipairs(bar.beats) do
                    local x, at = onset(c, { "kick", "snare", "drums", "bass" }, t, v)
                    x = x * (i == 1 and 1.4 or 1) + (entry and i == 1 and 9 or 0)
                    if at and (not best or x > power) and v(c, "hush", at + 0.05) < 0.1 then
                        best, power = at, x
                    end
                end
                if best and best - struck > 2.4 and best < scene.stop - 0.4 and best < plan.finish - 0.6 then
                    struck = best
                    local lane = v(c, "snare", best + 0.02) > v(c, "kick", best + 0.02) and "snare" or "kick"
                    calls[#calls + 1] = { from = best - mode.warn, to = best + 0.1 }
                    emit({ lane = lane }, best - Steps.rise, mode.warn - Steps.rise)
                    events[#events].impactTime = best
                end
            end
        end
        local first, second = parts(c, plan, scene, v)
        local want = mode.live[scene.star] * mode.share[style.name] / #first * (number == 1 and 0.7 or 1)
        local function pattern(voice, from, to)
            local list = within(plan.jumps[voice], from, to)
            if #list == 0 then
                return
            end
            local shape = fit(scene, mode, want, (to - from) / #list)
            -- A phrase that ends takes its last rows along, so two patterns stay two.
            local gone = to < scene.stop - 0.1 and to + 1 or nil
            for i, h in ipairs(list) do
                local free = (i - 1) % shape.every == 0 and h.time < plan.finish - 0.6
                -- Nothing new is born while a strike is called.
                for _, k in ipairs(calls) do
                    free = free and not (h.time > k.from + 0.1 and h.time < k.to)
                end
                if free then
                    emit({ jump = voice, gap = shape.gap, gone = gone, pitch = v(c, "pitch", h.time + 0.05) }, h.time, 0.9)
                end
            end
        end
        local size = second and 4 or #scene.bars
        for b = 1, #scene.bars, size do
            local cast = second and floor((b - 1) / size) % 2 == 1 and second or first
            local after = scene.bars[b + size]
            for _, voice in ipairs(cast) do
                pattern(voice, max(begin, scene.bars[b].time) - 0.05, after and after.time - 0.05 or scene.stop - 0.05)
            end
        end
        if chorus then
            for b = 3, #scene.bars - 1, 4 do
                for i = 1, mode.hunters do
                    local list = within(plan.jumps.kick, scene.bars[b].time + 0.8 * (i - 1), scene.stop - 2)
                    if list[1] then
                        emit({ jump = "hunter", nth = i }, list[1].time, 0.9)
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

local function add(e, x, y, angle, speed, kind)
    e.shots[#e.shots + 1] = { x = x, y = y, dx = cos(angle), dy = sin(angle), speed = speed, kind = kind }
end

--- A straight row whose shots are `gap` apart. One of them crosses (px, py).
local function row(e, side, lean, gap, px, py, shift, speed, kind, origin)
    local wall = ({ floor = bottom - 6, ceiling = top + 6, left = left + 6, right = right - 6 })[side]
    local across = side == "floor" or side == "ceiling"
    local angle = (side == "floor" and -pi / 2 or side == "ceiling" and pi / 2 or side == "left" and 0 or pi) + lean
    local dx, dy = cos(angle), sin(angle)
    -- Where the ray through the player leaves its wall.
    local at = across and px - dx / dy * (py - wall) or py
    local reach = abs(across and dx / dy * (bottom - top) or 0)
    local from, to = across and left - (dx > 0 and reach or 0) or top, across and right + (dx < 0 and reach or 0) or bottom
    at = at + shift * gap
    at = from + (at - from) % gap
    while at < to do
        if across then
            -- Leaning rows also need shots that start beside the room.
            local far = at < left + 6 and (left + 6 - at) / dx or at > right - 6 and (right - 6 - at) / dx or 0
            far = lean == 0 and 0 or far
            add(e, at, wall, angle, speed, kind)
            local b = e.shots[#e.shots]
            if far > 0 then
                -- It comes in through the side wall a few jumps later.
                b.px, b.py, b.from = at + dx * far, wall + dy * far, origin + far / speed
            end
        elseif at > top + 8 and at < bottom - 8 then
            add(e, wall, at, angle, speed, kind)
        end
        at = at + gap
    end
end

--- Shots spread over an arc. One of them flies toward (px, py).
local function ring(e, x, y, r, gap, wide, from, span, px, py, shift, speed, kind)
    local n = max(3, floor(2 * pi * wide / gap + 0.5))
    local step = 2 * pi / n
    local at = atan(py - y, px - x) + shift * step
    local u = from + (at - from) % step
    while u < from + span - 1e-6 do
        add(e, x + r * cos(u), y + r * sin(u), u, speed, kind)
        u = u + step
    end
end

local play = {}
function play.equalizer(e, q, gap, p, shift, speed, kind, origin)
    row(e, q.jump == "kick" and "floor" or "ceiling", 0, gap, p.x, p.y, shift, speed, kind, origin)
end
function play.strings(e, q, gap, p, shift, speed, kind, origin)
    row(e, q.jump == "kick" and "left" or "right", 0, gap, p.x, p.y, shift, speed, kind, origin)
end
function play.lasers(e, q, gap, p, shift, speed, kind, origin)
    local lean = q.jump == "kick" and 0.5 or q.jump == "snare" and -0.5 or 0
    row(e, "ceiling", lean, gap, p.x, p.y, shift, speed, kind, origin)
end
function play.turntable(e, q, gap, p, shift, speed, kind)
    if q.jump == "snare" then
        -- Two sickles, one of them on the side of the player.
        local u = atan(p.y - 360, p.x - 640)
        for side = 0, 1 do
            ring(e, 640, 360, Machines.disc, 0.8 * gap, 330, u - 0.31 * pi + side * pi, 0.62 * pi, p.x, p.y, shift, speed, kind)
        end
        return
    end
    ring(e, 640, 360, Machines.disc, gap, 330, 0, 2 * pi, p.x, p.y, shift, speed, kind)
end
function play.drumkit(e, q, gap, p, shift, speed, kind)
    local d = Machines.drums[q.jump == "snare" and (e.flip and "hat" or "snare") or "kick"]
    ring(e, d[1], d[2], d[3], gap, q.jump == "snare" and 460 or 400, -0.2, pi + 0.4, p.x, p.y, shift, speed, kind)
end

--- A hunter hops toward the player. Each hop is locked and shown before the
-- drum, and after a few it gives up and flies on.
local function hunter(a, e, v)
    local p = a.player
    local x, y = Machines.origin(e.machine)
    if (x - p.x) ^ 2 + (y - p.y) ^ 2 < 260 ^ 2 or e.item.nth == 2 then
        x, y = p.x < 640 and right - 20 or left + 20, p.y < 360 and bottom - 60 or top + 60
    end
    add(e, x, y, atan(p.y - y, p.x - x), balance.jumps[a.chart.mode or "normal"].hop, J.kinds.hunter)
    e.hops, e.head, e.timer = 5, e.shots[1], "kickClock"
    e.hunter = true
end

--- Lock the next hop shortly before the drum that starts it.
function J.track(a, v)
    for _, e in ipairs(a.active) do
        if e.hunter and e.hops > 0 and a.time > e.time + J.leap and not a.frozen then
            local times, clock = a.chart.plan.jumps.kick, v(a.chart, "kickClock", a.time)
            local i = floor(clock + 1e-6) + 1
            local at = times[i + 1]
            if at and e.locked ~= i and at - a.time < 0.42 and at > a.time then
                e.locked, e.hops = i, e.hops - 1
                local b, p, origin = e.head, a.player, v(a.chart, "kickClock", e.time)
                local far = b.speed * (i - origin)
                local x, y = b.x + b.dx * far, b.y + b.dy * far
                local u = atan(p.y - y, p.x - x)
                b.out = min(b.out, i)
                local child = { dx = cos(u), dy = sin(u), speed = b.speed, kind = b.kind, from = i, px = x, py = y, parent = b }
                child.x, child.y = x - child.dx * far, y - child.dy * far
                if not b.gone and b.out == i then
                    e.head, e.shots[#e.shots + 1], e.projectedFrom = child, child, nil
                    Machines.finish(a.chart, e, v)
                else
                    e.hops = 0
                end
            end
        end
    end
end

--- Lock one row to where the player stands. Every second row takes the gaps of
-- the row before it, so no gap is ever a place to stay.
function J.make(a, q, v)
    local e = Machines.event(q, "row")
    e.jump, e.voice, e.core, e.shots = true, q.jump, J.core[q.jump], {}
    e.scored = q.jump ~= "hunter"
    if q.jump == "hunter" then
        hunter(a, e, v)
        return Machines.finish(a.chart, e, v)
    end
    e.timer = q.jump .. "Clock"
    local rows = a.rows or {}
    a.rows = rows
    local last, p, shift = rows[q.jump], a.player, 0
    e.flip = last and not last.flip
    if last and last.scene == q.scene and not last.second then
        p, shift = last.p, q.jump == "lead" and 0.5 + 0.3 * (q.pitch - 0.5) or 0.5
        rows[q.jump] = { scene = q.scene, second = true, flip = e.flip }
        if q.machine == "drumkit" and q.jump == "snare" then
            p, shift = a.player, 0
        end
    else
        p = { x = p.x, y = p.y }
        rows[q.jump] = { scene = q.scene, p = p, flip = e.flip }
    end
    local speed = balance.jumps[a.chart.mode or "normal"].step * (q.machine == "strings" and 1.35 or 1)
    play[q.machine](e, q, q.gap, p, shift, speed, J.kinds[q.jump], v(a.chart, e.timer, q.time))
    Machines.finish(a.chart, e, v)
    e.stop = min(e.stop, q.gone or e.stop)
    return e
end

return J
