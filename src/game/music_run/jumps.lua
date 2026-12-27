local balance = require("music_run.balance")
local Groove = require("music_run.groove")
local Machines = require("music_run.machines")
-- Shots do not flow here. Every shot belongs to one instrument and jumps one
-- step each time that instrument sounds. In between it hangs in the air, so the
-- player reads a still picture and moves with the drum.
local J = {}
local floor, max, min, abs = math.floor, math.max, math.min, math.abs
local left, right, top = 64, 1216, 72

-- Shortest time between two jumps, length of a jump and the part of a step
-- that is left for the slow drift until the next one.
J.space, J.leap, J.drift = 0.36, 0.14, 0.1
-- One look per instrument. Contact is the drawn body, without its soft edge.
J.kinds = { kick = "beat", snare = "clap", lead = "note" }
J.core = { kick = 11, snare = 11, lead = 9 }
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

local function within(times, from, to)
    local list = {}
    for _, t in ipairs(times) do
        if t >= from and t < to then
            list[#list + 1] = t
        end
    end
    return list
end

--- The instrument that is really heard most in a scene carries its shots.
local function voice(c, plan, scene, from, to, v)
    local best, most
    for _, name in ipairs({ "kick", "snare", "lead" }) do
        local n = 0
        for _, t in ipairs(within(plan.jumps[name], from, to)) do
            n = n + (onset(c, keys[name], t, v) > 0 and 1 or 0)
        end
        if not best or n > 1.15 * most then
            best, most = name, n
        end
    end
    return best
end

--- A scene of rows. All of them share one wide lane that slides slowly from side
-- to side, so there is always a way and it is never the same for long.
function J.rows(c, plan, scene, mode, calm, emit, from, to, v)
    local name = voice(c, plan, scene, from, to, v)
    local list = within(plan.jumps[name], from, to)
    if #list == 0 then
        return
    end
    local every = max(1, floor(0.62 * mode.pause * calm * #list / (to - from) + 0.8))
    local at, dir = 640 + (scene.index % 2 == 0 and 180 or -180), scene.index % 2 == 0 and -1 or 1
    for i = 1, #list, every do
        if at + dir * mode.slide > 980 or at + dir * mode.slide < 300 then
            dir = -dir
        end
        at = at + dir * mode.slide
        emit({ jump = name, gap = mode.gap, lane = at, room = mode.lane }, list[i], 0.9)
    end
end

--- A thin line of shots next to the strikes of a chorus.
function J.escort(c, plan, scene, mode, emit, from, to, v)
    local name = voice(c, plan, scene, from, to, v)
    for i, t in ipairs(within(plan.jumps[name], from, to)) do
        if i % 3 == 1 then
            emit({ jump = name, gap = 288, lane = 64 + 96 * (i % 9), room = 288 }, t, 0.9)
        end
    end
end

--- Build one row. The shots stand at equal distances on both sides of the lane.
function J.make(a, q, v)
    local e = Machines.event(q, "row")
    e.jump, e.voice, e.core, e.shots = true, q.jump, J.core[q.jump], {}
    e.scored, e.timer = true, q.jump .. "Clock"
    local speed = balance.show[a.chart.mode or "normal"].step
    for side = -1, 1, 2 do
        local x = q.lane + side * q.room / 2
        while x > left + 8 and x < right - 8 or side * (640 - x) > 0 do
            if x > left + 8 and x < right - 8 then
                e.shots[#e.shots + 1] = { x = x, y = top + 6, dx = 0, dy = 1, speed = speed, kind = J.kinds[q.jump] }
            end
            x = x + side * q.gap
        end
    end
    return Machines.finish(a.chart, e, v)
end

return J
