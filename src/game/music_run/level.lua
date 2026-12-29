local balance = require("music_run.balance")
-- Profiles contain only observations. Plans are reproducible, player-independent
-- arrangements; aim and safety are resolved later, at warning time.
local L = { version = 18 }
local clamp = function(x, l, h)
    return math.max(l, math.min(h, x))
end
local speeds = balance.pace
local function mean(c, k, t, u)
    local f = c.features[k] or {}
    local sum, n = 0, 0
    for i = 1 + math.floor(t * c.fps), math.ceil(u * c.fps) do
        sum = sum + (f[i] or 0)
        n = n + 1
    end
    return sum / math.max(1, n)
end
local function profile(c)
    local z = { version = L.version, confidence = c.confidence or 0, regularity = c.regularity, blocks = {} }
    for _, k in ipairs({ "energy", "drums", "onset", "bass", "hat", "vocals", "other", "kick", "tempo" }) do
        z[k] = mean(c, k, 0, c.duration)
    end
    local rhythm = clamp(((c.bpm or 120) - 80) / 110, 0, 1)
    z.complexity =
        clamp(0.24 * rhythm + 0.95 * z.drums + 0.93 * z.onset + 0.6 * z.hat + 0.26 * z.energy, 0, 1)
    z.difficulty = clamp(math.floor(11 * z.complexity - 3.55), 1, 5)
    local best = -1
    for i, n in ipairs({ "Conductor", "Hunter", "Architect", "Phantom", "Storm" }) do
        local w = ({ z.other, 4 * z.kick, 1.08 * z.bass, z.vocals, 1.12 * z.drums + 0.11 * rhythm })[i]
        if w > best then
            z.boss = n
            best = w
        end
    end
    -- Basic analysis reuses low-band energy for both kick and bass.
    -- Do not count it twice or every bundled fallback becomes a Hunter.
    if c.basic then
        z.boss = z.complexity > 0.75 and "Storm"
            or z.hat > z.bass and "Architect"
            or rhythm > 0.42 and "Hunter"
            or z.other > z.bass and "Conductor"
            or "Phantom"
    end
    local t, j, id = 0, 1, 0
    local sections = c.songSections or c.sections or {}
    local lo, hi = 1, 0
    while t < c.duration - 0.001 do
        while sections[j] and sections[j].time <= t + 0.001 do
            id = sections[j].phrase or j
            j = j + 1
        end
        local stop = math.min(t + 8, c.duration)
        for k = j, #sections do
            local x = sections[k].time
            if x > t + 11 then
                break
            end
            if x >= t + 4 then
                stop = x
                break
            end
        end
        local b = {
            label = c.songSections and sections[j - 1] and sections[j - 1].label,
            time = t,
            stop = stop,
            id = #sections == 0 and #z.blocks or id,
        }
        for _, k in ipairs({ "energy", "drums", "bass", "vocals", "onset", "tempo", "other", "hat" }) do
            b[k] = mean(c, k, t, stop)
        end
        b.power = 0.48 * b.energy + 0.24 * b.drums + 0.18 * b.bass + 0.1 * b.onset
        lo, hi = math.min(lo, b.power), math.max(hi, b.power)
        z.blocks[#z.blocks + 1] = b
        t = stop
    end
    for _, b in ipairs(z.blocks) do
        -- A quiet intro should not turn every later phrase into a chorus.
        local rank = 0
        for _, other in ipairs(z.blocks) do
            if other.power < b.power then
                rank = rank + 1
            end
        end
        b.norm = 0.7 * rank / math.max(1, #z.blocks - 1) + 0.3 * (b.power - lo) / math.max(0.06, hi - lo)
    end
    return z
end
--- How far a stretch of song is from opening low, peaking late and coming down.
local function arc(z, first, last)
    local lo, hi, from = 1, 0, z.blocks[first].time
    local len = z.blocks[last].stop - from
    for i = first, last do
        lo, hi = math.min(lo, z.blocks[i].norm), math.max(hi, z.blocks[i].norm)
    end
    local off = 0
    for i = first, last do
        local b = z.blocks[i]
        local u = ((b.time + b.stop) / 2 - from) / len
        local ideal = u < 0.12 and 0.1
            or u < 0.72 and 0.25 + 0.75 * (u - 0.12) / 0.6
            or u < 0.88 and 1
            or 0.35
        local weight = u < 0.12 and 2.5 or 1
        off = off
            + weight * math.abs((b.norm - lo) / math.max(0.2, hi - lo) - ideal) * (b.stop - b.time) / len
    end
    return off
end
local function window(c, z)
    if c.duration <= 60 then
        return 0, c.duration
    end
    -- Most of the song, whatever its stars. The very long ones keep their best four minutes.
    local low, high = math.min(c.duration, 130), 270
    local goal = math.min(c.duration, clamp(0.85 * c.duration, 150, 240))
    local first, last, best = 0, math.min(high, c.duration), -math.huge
    for i, b in ipairs(z.blocks) do
        local weight, peaks = 0, 0
        for j = i, #z.blocks do
            local q = z.blocks[j]
            local len = q.stop - b.time
            if len > high + 0.001 then
                break
            end
            local music = q.drums + q.bass + q.other
            weight = weight
                + (q.stop - q.time)
                    * (q.norm + 0.35 * q.onset - (q.energy < 0.035 and 3 or music < 0.10 and q.vocals > 0.2 and 1 or 0))
            if q.norm > 0.72 then
                peaks = peaks + 1
            end
            local score = weight / len + 0.11 * math.min(2, peaks) - 1.4 * math.abs(len - goal) / goal
            if len >= math.min(c.duration, low) then
                score = score - 1.6 * arc(z, i, j)
            end
            if len >= math.min(c.duration, low) and score > best then
                first, last, best = b.time, q.stop, score
            end
        end
    end
    return first, last
end
local function phases(z, first, last, boss)
    local list, visits = {}, {}
    for _, b in ipairs(z.blocks) do
        if b.time >= first and b.time < last then
            local prev = list[#list]
            local slope = b.norm - (prev and prev.norm or b.norm)
            visits[b.id] = (visits[b.id] or 0) + 1
            local name = not prev and "Intro"
                or b.stop >= last and b.norm < 0.5 and "Outro"
                or b.stop >= last - 7 and "Finale"
                or b.norm < 0.23 and "Break"
                or slope > 0.4 and b.norm > 0.7 and "Drop"
                or b.label
                or b.norm > 0.68 and "Chorus"
                or slope > 0.17 and "Build"
                or "Verse"
            local pace = speeds[name]
            local speed = clamp(pace * (0.92 + 0.16 * b.norm + 0.24 * (b.tempo - 1)), 0.55, 1.5)
            local level =
                clamp(math.floor(1.3 + 2.7 * b.norm + 0.4 * (z.difficulty - 2) + (boss and 0.6 or 0)), 1, 5)
            if name == "Intro" or name == "Break" then
                level = 1
            end
            list[#list + 1] = {
                time = b.time,
                stop = math.min(last, b.stop),
                name = name,
                peak = name == "Chorus" or name == "Drop" or name == "Finale",
                id = b.id,
                visit = visits[b.id],
                difficulty = z.difficulty,
                norm = b.norm,
                slope = slope,
                speed = speed,
                level = level,
                boss = name == "Chorus"
                    or name == "Finale"
                    or name == "Drop"
                    or name == "Build"
                    or boss and name == "Verse",
            }
        end
    end
    return list
end
local function grid(c, plan)
    local beats = c.beats or {}
    local reliable = #beats >= 4 and (c.regularity or c.confidence or 0) > 0.18
    plan.grid = reliable
    if not reliable then
        beats = {}
        local last = -1
        for j = 2, #c.features.energy - 1 do
            local t = (j - 1) / c.fps
            local f = c.features.onset or c.features.kick or c.features.energy
            if
                t - last > 0.3
                and (
                    (f[j] or 0) > 0.12 and f[j] >= (f[j - 1] or 0) and f[j] > (f[j + 1] or 0)
                    or t - last > 0.72
                )
            then
                beats[#beats + 1] = t
                last = t
            end
        end
    end
    plan.beats = beats
end
function L.install(c, v, boss)
    local z = profile(c)
    local start, finish = window(c, z)
    local plan = {
        profile = z,
        start = start,
        finish = finish,
        parts = phases(z, start, finish, boss),
        bossStage = boss,
        themes = c.themes,
    }
    grid(c, plan)
    plan.events = require("music_run.orchestra").compose(c, plan, v)
    c.plan = plan
    c.barrage = true
    c.selectedStart = start
    return plan
end
function L.memory(plan)
    local m = {
        events = plan.events,
        arranged = true,
        parts = {},
        levels = {},
        checkpoints = { plan.start },
        retries = 0,
        hits = 0,
        clean = 0,
        index = 1,
        snapshots = {},
    }
    for i, p in ipairs(plan.parts) do
        local copy = {}
        for k, x in pairs(p) do
            copy[k] = x
        end
        m.parts[i] = copy
        m.levels[i] = p.time
        if
            plan.finish - plan.start > 60
            and p.time - m.checkpoints[#m.checkpoints] >= 18
            and plan.finish - p.time >= 8
        then
            m.checkpoints[#m.checkpoints + 1] = p.time
        end
    end
    m.plan = plan
    return m
end
return L
