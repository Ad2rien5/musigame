-- The rhythm a scene repeats. Every bar is read on a grid of sixteenths, and
-- what most bars share becomes the pattern the machine plays. The ear learns it
-- after one bar, so the next strike can be heard before it is seen.
local G = {}
local max, min, abs = math.max, math.min, math.abs

--- Strength and exact moment of one instrument near a grid point.
local function onset(c, key, t, v)
    local best, at = 0, t
    for k = -1, 1 do
        local x = v(c, key, t + 0.04 * k)
        if x > best + 0.02 then
            best, at = x, t + 0.04 * k
        end
    end
    -- A held sound is no new hit.
    local before = v(c, key, t - 0.1)
    return best - before > 0.05 and best or 0, at
end

--- Grid points of a bar, four in every beat.
function G.grid(bar)
    local list = {}
    for i, t in ipairs(bar.beats) do
        local after = bar.beats[i + 1] or bar.stop
        for q = 0, 3 do
            list[#list + 1] = t + (after - t) * q / 4
        end
    end
    return list
end

local function likeness(row, pattern)
    local both, any = 0, 0
    for slot, x in pairs(row) do
        if x or pattern[slot] then
            any = any + 1
            both = both + (x and pattern[slot] and 1 or 0)
        end
    end
    return any > 0 and both / any or 1
end

local function study(c, bars, keys, v)
    local count, beats, most = {}, 4, 0
    for _, bar in ipairs(bars) do
        local n = #bar.beats
        count[n] = (count[n] or 0) + 1
        if count[n] > most then
            beats, most = n, count[n]
        end
    end
    local sums, rows, used = {}, {}, 0
    for b, bar in ipairs(bars) do
        if #bar.beats == beats then
            used = used + 1
            local row = {}
            for slot, t in ipairs(G.grid(bar)) do
                for voice, key in pairs(keys) do
                    local x = onset(c, key, t, v)
                    sums[voice .. slot] = (sums[voice .. slot] or 0) + x
                    row[voice .. slot] = x > 0.3
                end
            end
            rows[b] = row
        end
    end
    local hits, pattern, top = {}, {}, 0
    for _, x in pairs(sums) do
        top = max(top, x / max(1, used))
    end
    for slot = 1, 4 * beats do
        for _, voice in ipairs({ "kick", "snare", "hat" }) do
            local x = (sums[voice .. slot] or 0) / max(1, used)
            if x >= max(0.15, 0.27 * top) then
                -- Strong beats carry the pattern when two hits are equally loud.
                local weight = (slot == 1 and 1.35 or slot % 4 == 1 and 1.15 or slot % 2 == 1 and 1 or 0.8)
                    * (voice == "hat" and 0.6 or 1)
                hits[#hits + 1] = { slot = slot, voice = voice, power = x * weight }
                pattern[voice .. slot] = true
            end
        end
    end
    local fit, n, fills = 0, 0, {}
    for b, row in pairs(rows) do
        local x = likeness(row, pattern)
        fit, n = fit + x, n + 1
        fills[b] = x < 0.4 or nil
    end
    return { hits = hits, beats = beats, fit = n > 0 and fit / n or 0, fills = fills }
end

--- Drums lead. Songs without a steady kit use the bass and then the melody.
function G.read(c, bars, v)
    local best
    for _, source in ipairs({
        { "drums", { kick = "kick", snare = "snare", hat = "hat" } },
        { "bass", { kick = "bass", snare = "other" } },
        { "melody", { kick = "other", snare = "vocals" } },
    }) do
        local g = study(c, bars, source[2], v)
        g.source, g.keys = source[1], source[2]
        if #g.hits >= 2 and (not best or g.fit > best.fit + 0.2) then
            best = g
        end
        if best and best.fit >= 0.4 then
            break
        end
    end
    if not best then
        best = { hits = {}, beats = #bars[1].beats, fit = 0, fills = {}, source = "beat", keys = {} }
        for slot = 1, 4 * best.beats, 8 do
            best.hits[#best.hits + 1] = { slot = slot, voice = slot == 1 and "kick" or "snare", power = 1 }
        end
    end
    return best
end

--- The part of the pattern a scene plays. The loudest hits come first, no two
-- closer than `space`, and the choice stays the same for the whole scene.
function G.pick(g, bar, count, space)
    local list, picked = {}, {}
    for i, h in ipairs(g.hits) do
        list[i] = h
    end
    table.sort(list, function(a, b)
        return a.power > b.power
            or a.power == b.power and (a.slot < b.slot or a.slot == b.slot and a.voice < b.voice)
    end)
    local grid = G.grid(bar)
    local long = bar.stop - bar.time
    for _, h in ipairs(list) do
        local free = #picked < count and grid[h.slot]
        for _, x in ipairs(picked) do
            local d = free and abs(grid[x.slot] - grid[h.slot]) or 0
            free = free and min(d, long - d) >= space
        end
        if free then
            picked[#picked + 1] = h
        end
    end
    table.sort(picked, function(a, b)
        return a.slot < b.slot
    end)
    return picked
end

--- The instrument a scene plays. A voice that hardly sings hands over to the melody.
-- Without an ear a quick estimate knows no instruments, so it has no part.
function G.lead(c, scene, key, v)
    if c.basic and not c.ear then
        return nil
    end
    local function loud(name)
        local sum, n = 0, 0
        for t = scene.time, scene.stop, 0.1 do
            sum, n = sum + v(c, name, t), n + 1
        end
        return sum / n
    end
    if key == "vocals" and loud(key) < 0.6 * loud("other") then
        key = "other"
    end
    return loud(key) > 0.05 and key or nil
end

--- The curve that tells best when an instrument plays a note.
function G.curve(c, key)
    return key == "other" and c.features.played and "played" or key
end

--- The notes of one instrument on the half steps of the song. A note that comes
-- back in most bars counts more, because the ear already waits for it.
function G.part(c, plan, scene, v, key)
    local steps, list, sums, count = plan.steps or {}, {}, {}, {}
    key = G.curve(c, key)
    for i = 1, #steps - 1 do
        local long = steps[i + 1] - steps[i]
        for k = 0, long < 1.6 * plan.unit and 1 or -1 do
            local t = steps[i] + long * k / 2
            if t >= scene.time - 0.01 and t < scene.stop then
                local power = 0
                for d = -1, 2 do
                    local at = t + 0.04 * d
                    power = max(power, v(c, key, at + 0.04) - v(c, key, at - 0.08))
                end
                local bar = scene.bars[1]
                for _, x in ipairs(scene.bars) do
                    bar = x.time <= t + 0.02 and x or bar
                end
                local slot = math.floor(2 * (t - bar.time) / plan.unit + 0.5)
                sums[slot], count[slot] = (sums[slot] or 0) + power, (count[slot] or 0) + 1
                list[#list + 1] = { time = t, power = power, slot = slot }
            end
        end
    end
    local notes = {}
    for _, n in ipairs(list) do
        if n.power > 0.12 then
            n.weight = n.power + 0.5 * sums[n.slot] / count[n.slot]
            notes[#notes + 1] = n
        end
    end
    return notes
end

return G
