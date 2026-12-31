local Groove = require("music_run.groove")
local Steps = require("music_run.steps")
local Themes = require("music_run.themes")
-- A pattern speaks in phrases. A phrase is a few bars long, its waves leave on the same
-- places of the bar, look the same and open at the same places every time it comes back.
-- The drums decide where the waves leave and the melody where the ways out lead, so the
-- player hears the phrase, sees it once and knows it the second time.
local P = {}
local pi, floor, max, min, abs = math.pi, math.floor, math.max, math.min, math.abs
-- Seconds a phrase takes at least, the longest rest between two of its waves, and how
-- few waves still make one. A place without a sound still sends a wave if the pattern
-- would pause for `hole` seconds.
P.least, P.rest, P.few, P.hole = 3.3, 2.1, 2, 4.2
-- How far a walking machine leaves the middle of its way.
P.reach = 0.34

--- All steps of the song. Where the beats are lost, they go on in its tempo.
local function steps(plan)
    if not plan.stride then
        local list, all = plan.steps or plan.beats, {}
        for i, t in ipairs(list) do
            local long = (list[i + 1] or t) - t
            local parts = max(1, floor(long / plan.unit + 0.5))
            for k = 0, parts - 1 do
                all[#all + 1] = t + long * k / parts
            end
        end
        plan.stride = all
    end
    return plan.stride
end

--- The steps of one bar, by their place in it. `size` is how many a usual bar has.
local function slots(plan, bar, size)
    local row, order, all = {}, {}, steps(plan)
    local low, high = 1, #all + 1
    while low < high do
        local mid = floor((low + high) / 2)
        if all[mid] < bar.time - 0.02 then
            low = mid + 1
        else
            high = mid
        end
    end
    while all[low] and all[low] < bar.stop - 0.02 do
        row[floor((all[low] - bar.time) / plan.unit + 0.5)] = all[low]
        order[#order + 1] = all[low]
        low = low + 1
    end
    -- A bar played slower or faster than the song still has all of its steps.
    if size and #order >= size and #order < 1.5 * size then
        row = {}
        for i, t in ipairs(order) do
            row[i - 1] = t
        end
    end
    return row
end

-- How hard something sets in around a moment.
local function attack(c, v, key, t)
    local most = 0
    for k = -1, 1 do
        local x = v(c, key, t + 0.04 * k)
        most = x - v(c, key, t + 0.04 * k - 0.1) > 0.05 and max(most, x) or most
    end
    return most
end

--- What the scenes of one pattern have in common: how loud the drums, or the lead of a
-- song without any, are on every place of the bar.
local function listen(c, plan, scenes, lead, v)
    local drums, notes, seen, sizes, size = {}, {}, {}, {}, 0
    local tone = lead and Groove.curve(c, lead)
    for _, scene in ipairs(scenes) do
        for _, bar in ipairs(scene.bars) do
            local n = max(1, floor((bar.stop - bar.time) / plan.unit + 0.5))
            sizes[n] = (sizes[n] or 0) + 1
            size = (sizes[n] > (sizes[size] or 0) or sizes[n] == sizes[size] and n < size) and n or size
            for slot, t in pairs(slots(plan, bar)) do
                seen[slot] = (seen[slot] or 0) + 1
                drums[slot] = (drums[slot] or 0) + max(attack(c, v, "kick", t), attack(c, v, "snare", t))
                notes[slot] = (notes[slot] or 0) + (tone and attack(c, v, tone, t) or 0)
            end
        end
    end
    local top, high = 0, 0
    for slot, n in pairs(seen) do
        drums[slot], notes[slot] = drums[slot] / n, notes[slot] / n
        top, high = max(top, drums[slot]), max(high, notes[slot])
    end
    local power, source = {}, top > 0.12 and "drums" or high > 0.05 and lead or nil
    for slot = 0, size - 1 do
        -- A melody that is heard note by note has more to say next to the drums.
        local x = source == "drums"
                and drums[slot] / top + (tone == "played" and 0.5 or 0.3) * (notes[slot] or 0)
            or source and (notes[slot] or 0) / high
            or 0.5
        -- Equally loud places are told apart by the bar.
        power[slot] = (x or 0) * (slot == 0 and 1.2 or slot % 2 == 0 and 1.05 or 1)
    end
    return { power = power, size = size, source = source }
end

--- The way through moves like a dance: out and back once per phrase, so its end meets its
-- beginning. The melody decides when it is up and when it is down.
local function dance(c, scenes, bars, v)
    local a, b = 0, 0
    if not Themes.quick(c) then
        for _, scene in ipairs(scenes) do
            for i, bar in ipairs(scene.bars) do
                for k = 0, 7 do
                    local u = 2 * pi * ((i - 1) % bars + k / 8) / bars
                    local x = v(c, "tune", bar.time + (bar.stop - bar.time) * k / 8) - 0.5
                    a, b = a + x * math.cos(u), b + x * math.sin(u)
                end
            end
        end
    end
    local size = math.sqrt(a * a + b * b)
    if size < 1e-6 then
        return { 0, 1 }
    end
    return { a / size, b / size }
end

--- Where the way through is, from -1 to 1, at a part `u` of the phrase.
function P.sway(path, u)
    return path[1] * math.cos(2 * pi * u) + path[2] * math.sin(2 * pi * u)
end

--- How high the phrase of a scene stands at any moment, from 0 to 1, for machines that walk.
function P.tune(c, scene, t, v)
    local x = scene and scene.phrase
    if not x then
        return v(c, "tune", t)
    end
    local b = 1
    while scene.bars[b + 1] and scene.bars[b + 1].time <= t do
        b = b + 1
    end
    local bar = scene.bars[b]
    local u = max(0, min(1, (t - bar.time) / (bar.stop - bar.time)))
    return 0.5 + P.reach * P.sway(x.path, ((b - 1) % x.bars + u) / x.bars)
end

--- The places of a phrase that send a wave, at least `apart` steps from each other. The
-- loudest come first. `full` leaves out the soft ones where the rest stays short.
local function choose(x, apart, unit, full)
    local all, list, total = {}, {}, x.bars * x.size
    for i = 0, total - 1 do
        all[#all + 1] = { at = i, power = x.power[i % x.size] }
    end
    table.sort(all, function(a, b)
        return a.power > b.power or a.power == b.power and a.at < b.at
    end)
    for _, p in ipairs(all) do
        local free = true
        for _, q in ipairs(list) do
            local d = abs(p.at - q.at)
            free = free and min(d, total - d) >= apart
        end
        if free then
            p.thin = p.power < 0.45
            list[#list + 1] = p
        end
    end
    table.sort(list, function(a, b)
        return a.at < b.at
    end)
    for i = full and #list or 0, 1, -1 do
        local before, after = list[(i - 2) % #list + 1], list[i % #list + 1]
        local hole = (after.at - before.at - 1) % total + 1
        if list[i].thin and #list > P.few and hole * unit <= P.rest then
            table.remove(list, i)
        end
    end
    return list
end

--- What a pattern has to say, the same whenever it plays. A phrase is as short as it
-- can be with enough waves in it. Hard drums speak in short ones, a soft song takes its time.
function P.read(c, plan, scenes, key, lead, wait, v)
    plan.phrases = plan.phrases or {}
    local x = plan.phrases[key]
    if not x then
        x = listen(c, plan, scenes, Groove.lead(c, scenes[1], lead or "other", v), v)
        local bar = x.size * plan.unit
        x.bars = 1
        local apart = max(1, floor(wait / plan.unit + 0.5))
        local least = P.least * (plan.sheet and 1.25 - 0.4 * plan.sheet.hard or 1)
        while x.bars < 4 and (x.bars * bar < least or #choose(x, apart, plan.unit, true) < P.few) do
            x.bars = 2 * x.bars
        end
        x.long = x.bars * bar
        x.path = dance(c, scenes, x.bars, v)
        plan.phrases[key] = x
    end
    return x
end

--- All waves of a scene between two moments. Places without a sound stay silent, but
-- the phrase goes on underneath, and it never falls silent for long while the song plays.
function P.write(c, plan, scene, x, wait, full, from, to, v)
    local all, list = {}, {}
    local picks = choose(x, max(1, floor(wait / plan.unit + 0.5)), plan.unit, full)
    local place = {}
    for i, p in ipairs(picks) do
        place[p.at] = i
    end
    for b, bar in ipairs(scene.bars) do
        local row = slots(plan, bar, x.size)
        -- Where the bar lines of a song were lost, one bar holds several.
        local count = max(1, floor((bar.stop - bar.time) / plan.unit / x.size + 0.25))
        for slot = 0, count * x.size - 1 do
            local at = (b - 1 + floor(slot / x.size)) % x.bars * x.size + slot % x.size
            local i, t = place[at], row[slot]
            if
                i
                and t
                and t >= from
                and t < to
                and v(c, "hush", t + 0.05) < 0.1
                and v(c, "energy", t) > 0.03
            then
                all[#all + 1] = {
                    time = t,
                    thin = picks[i].thin,
                    step = i,
                    sway = P.sway(x.path, at / (x.bars * x.size)),
                }
            end
        end
    end
    local last = from
    for i, h in ipairs(all) do
        local after = all[i + 1] and all[i + 1].time or to
        if Steps.heard(c, h.time, v) or after - last > P.hole then
            list[#list + 1], last = h, h.time
        end
    end
    scene.lead = x.source
    return list
end
return P
