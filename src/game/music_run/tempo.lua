local balance = require("music_run.balance")
-- The song as curves the level can follow: silence, heat, the clock that steps on
-- every beat and the way the melody goes.
local T = {}
local function clamp(x, l, h)
    return math.max(l, math.min(h, x))
end

--- Short gaps in the music, compared with the seconds around them.
local function hush(c)
    local e, sum, mask, voice = c.features.energy, { 0 }, {}, {}
    for i = 1, #e do
        sum[i + 1], mask[i] = sum[i] + e[i], 0
    end
    local reach, from, last = 3 * c.fps, nil, -9 * c.fps
    for i = 1, #e + 1 do
        local a, b = math.max(1, i - reach), math.min(#e, i + reach)
        if e[i] and e[i] < 0.25 * (sum[b + 1] - sum[a]) / (b - a + 1) then
            from = from or i
        elseif from then
            local long = (i - from) / c.fps
            if long >= 0.24 and long < 2.5 and from - last > 4 * c.fps then
                last = i
                for k = from, i - 1 do
                    mask[k] = 1
                end
            end
            from = nil
        end
    end
    -- The voice leads. Instrumental songs hand the lead to the other layer.
    local function loud(list)
        local sorted = {}
        for i, x in ipairs(list or {}) do
            sorted[i] = x
        end
        table.sort(sorted)
        return sorted[math.max(1, math.floor(0.9 * #sorted))] or 0
    end
    local lead = loud(c.features.vocals) > 0.25 and c.features.vocals or c.features.other or {}
    local level, now, quiet = 0.35 * loud(lead), 0, 99
    for i = 1, #e do
        quiet = (lead[i] or 0) > level and level > 0.02 and 0 or quiet + 1 / c.fps
        now = clamp(now + (quiet < 0.5 and 2.5 or -2.5) / c.fps, 0, 1)
        voice[i] = now
    end
    c.features.hush, c.features.voice = mask, voice
end

--- One step per beat. Every wave flies exactly one step from beat to beat and
-- most of it at once, so all waves of a pattern stand on the same lines each time
-- the drum sounds and pass the player on the beat, not only leave on it.
local function lunge(plan, count, fps, still)
    local steps, clock, j, last = plan.steps, { 0 }, 1, nil
    local function at(t)
        while steps and steps[j + 1] and steps[j + 1] - 0.03 <= t do
            j = j + 1
        end
        local from, to = steps and steps[j], steps and steps[j + 1]
        if not from or not to or t < from - 0.03 or to - from > 1.6 * plan.unit then
            return nil
        end
        local dt = t - from + 0.03
        local u = math.min(1, dt / 0.13)
        return j + 0.82 * u * u * (3 - 2 * u) + 0.18 * dt / (to - from)
    end
    for k = 1, count do
        local now = at((k - 1) / fps)
        local gain = now and last and (now - last) * plan.unit or 1 / fps
        last = now
        clock[k] = (clock[k - 1] or 0) + (still[k] > 0 and 0 or clamp(gain, 0, plan.unit))
    end
    return clock
end

--- The way the melody goes. A rising tune pushes every pattern to one side and a
-- falling one back to the other, so the ear knows where the ways through go. `lead`
-- is the distance in pixels, `turn` the direction from -1 to 1. While nobody
-- sings, the pattern keeps its direction.
local function follow(c, plan)
    local pitch, voice, count = c.features.pitch or {}, c.features.voice, #c.features.flowClock
    local smooth, wide = {}, math.max(1, math.floor(0.16 * c.fps))
    local sorted = {}
    for i = 1, count do
        local sum, n = 0, 0
        for k = math.max(1, i - wide), math.min(count, i + wide) do
            if voice[k] > 0.5 and pitch[k] then
                sum, n = sum + pitch[k], n + 1
            end
        end
        smooth[i] = n > 0 and sum / n or nil
        sorted[#sorted + 1] = smooth[i]
    end
    table.sort(sorted)
    local function at(u)
        return sorted[math.max(1, math.ceil(u * #sorted))] or 0
    end
    -- Only a clear step up or down turns the pattern, not every shake of a voice.
    local step = math.max(0.015, 0.22 * (at(0.9) - at(0.1)))
    local way, side, from, best, peak = {}, 1, 1, nil, 1
    for i = 1, count do
        local p = smooth[i]
        if p and (not best or side * (p - best) >= 0) then
            best, peak = p, i
        elseif p and side * (best - p) > step then
            -- The tune turned at its last peak, and so does the pattern.
            for k = from, peak do
                way[k] = side
            end
            from, side, best, peak = peak + 1, -side, p, i
        end
    end
    for k = from, count do
        way[k] = side
    end
    local lead, turn, far, now = {}, {}, 0, way[1] or 1
    local pace = balance.story.slide / plan.beat / c.fps
    for i = 1, count do
        now = clamp(now + clamp(way[i] - now, -10 / c.fps, 10 / c.fps), -1, 1)
        far = far + (c.features.hush[i] > 0 and 0 or now * pace)
        lead[i], turn[i] = far, now
    end
    c.features.lead, c.features.turn = lead, turn
    -- How high the tune is right now among all of its notes, from 0 to 1. It holds
    -- the last note while nobody sings and glides from one to the next.
    local tune, high, glide = {}, 0.5, 0.5
    for i = 1, count do
        if smooth[i] then
            local lo, hi = 1, #sorted
            while lo < hi do
                local mid = math.floor((lo + hi) / 2)
                if sorted[mid] < smooth[i] then
                    lo = mid + 1
                else
                    hi = mid
                end
            end
            high = (lo - 1) / math.max(1, #sorted - 1)
        end
        glide = glide + clamp(high - glide, -1.6 / c.fps, 1.6 / c.fps)
        tune[i] = glide
    end
    c.features.tune = tune
end

--- One curve drives the whole level: how hot the song is right now, compared
-- with the rest of this level. The opening and the ending are held back.
function T.read(c, plan)
    local lo, hi, heat, flow = 1, 0, {}, c.features.flow
    for _, p in ipairs(plan.parts) do
        lo, hi = math.min(lo, p.norm), math.max(hi, p.norm)
    end
    local now, i, length = 0, 1, plan.finish - plan.start
    local opening = math.min(0.5 * length, math.max(28, 0.3 * length))
    for k = 1, #c.features.energy do
        local t = (k - 1) / c.fps
        while plan.parts[i + 1] and plan.parts[i + 1].time <= t do
            i = i + 1
        end
        local u = clamp((t - plan.start) / length, 0, 1)
        local want = 0.75 * (plan.parts[i].norm - lo) / math.max(0.2, hi - lo) + 0.25 * plan.parts[i].norm
        want = math.min(want, 0.12 + 0.88 * u * length / opening, u > 0.9 and 0.4 or 1)
        -- A drop arrives at once. Cooling down takes a moment.
        now = k == 1 and want or now + clamp(want - now, -0.4 / c.fps, 1.4 / c.fps)
        heat[k] = clamp(now, 0, 1)
    end
    c.features.heat = heat
    if not flow then
        return
    end
    hush(c)
    -- The grid every pattern of the game stands on. Slow songs step on half beats.
    local gaps = {}
    for j = 2, #plan.beats do
        gaps[#gaps + 1] = plan.beats[j] - plan.beats[j - 1]
    end
    table.sort(gaps)
    plan.beat = gaps[math.ceil(#gaps / 2)] or 0.5
    local halves = plan.beat > 0.62 and 2 or 1
    plan.unit = plan.beat / halves
    plan.steps = plan.grid and {} or nil
    for j, t in ipairs(plan.steps and plan.beats or {}) do
        for k = 0, plan.beats[j + 1] and halves - 1 or 0 do
            plan.steps[#plan.steps + 1] = t + (plan.beats[math.min(#plan.beats, j + 1)] - t) * k / halves
        end
    end
    c.features.flowClock = lunge(plan, #flow, c.fps, c.features.hush)
    follow(c, plan)
end

return T
