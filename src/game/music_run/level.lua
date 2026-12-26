local balance = require("music_run.balance")
-- Profiles contain only observations. Plans are reproducible, player-independent
-- arrangements; aim and safety are resolved later, at warning time.
local L = { version = 17 }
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
local function window(c, z)
    if c.duration <= 60 then
        return 0, c.duration
    end
    local low = ({ 60, 90, 120, 150, 210 })[z.difficulty]
    local high = ({ 90, 135, 150, 210, 300 })[z.difficulty]
    local goal = math.min(c.duration, low + (high - low) * z.complexity)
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
            local score = weight / len
                + 0.11 * math.min(2, peaks)
                - 1.4 * math.abs(len - goal) / goal
                - 0.12 * (b.norm + q.norm)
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
local pools = {
    Conductor = { "spiral", "flow", "helix", "butterfly", "ring" },
    Hunter = { "needle", "side", "mine", "rings", "crystal" },
    Architect = { "gate", "tiles", "beam", "helix", "rings" },
    Phantom = { "flow", "mine", "butterfly", "gate", "spiral" },
    Storm = { "crystal", "nova", "side", "spiral", "rings" },
}
local function timeline(c, plan, v)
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
    local cues, idx, step, last = {}, 1, 0, -10
    local down, restUntil, lastRest = 1, -1, plan.start
    local bars = c.downbeats or {}
    for i, t in ipairs(beats) do
        if t >= plan.start and t < plan.finish - 0.18 then
            while plan.parts[idx + 1] and t >= plan.parts[idx + 1].time do
                idx = idx + 1
                step = 0
            end
            local p = plan.parts[idx]
            while bars[down] and bars[down] < t - 0.055 do
                down = down + 1
            end
            local bar = bars[down] and math.abs(bars[down] - t) < 0.055
            local previous = plan.parts[idx - 1]
            if step == 0 and previous and previous.peak and not p.peak and t - lastRest >= 10 then
                restUntil = t + balance.recovery
                lastRest = t
                p.restUntil = restUntil
            end
            local function peak(k)
                return math.max(v(c, k, t - 0.04), v(c, k, t), v(c, k, t + 0.04))
            end
            local kick, snare, hat = peak("kick"), peak("snare"), peak("hat")
            local source = snare > kick and snare >= hat and "snare" or hat > kick and "hat" or "kick"
            local stride = p.speed < 0.8 and 4 or p.speed < 1.15 and 2 or 1
            local gap = p.speed < 0.8 and 1.8 or p.speed < 1.15 and 1.1 or 0.59
            if
                t - plan.start >= 2.1
                and t >= restUntil
                and (bar or step % stride == 0)
                and t - last >= gap
                and peak("energy") > 0.025
            then
                cues[#cues + 1] = {
                    phase = p,
                    step = step,
                    beat = i,
                    downbeat = bar,
                    impactTime = t,
                    musicSource = source,
                    accent = source,
                    phrase = p.id,
                    visit = p.visit,
                    voice = peak("vocals"),
                    bass = peak("bass"),
                    power = math.max(kick, snare, hat),
                }
                last = t
            end
            step = step + 1
        end
    end
    return cues
end
local area = { gate = true, tiles = true, flow = true, ring = true, beam = true }
-- Simulate occupancy and repetition for three candidate scores before play.
local function arrange(plan, cues, seed)
    local events, uses, active = {}, {}, {}
    local score, prev, last = 0, nil, -10
    local pool = pools[plan.profile.boss]
    local motifs = {}
    for i, q in ipairs(cues) do
        local p = q.phase
        local t = q.impactTime
        local key = p.id * 1000 + q.step
        local accent = q.musicSource == "hat" and "crystal"
            or q.musicSource == "snare" and "needle"
            or q.bass > 0.55 and "rings"
            or "spiral"
        local pick = motifs[key]
            or (p.name == "Drop" and q.step < 2 and "mine")
            or (p.name == "Break" and "flow")
            or (q.step % 4 == 0 and pool[1 + (p.id + seed + math.floor(q.step / 4)) % #pool])
            or (q.voice > 0.65 and "butterfly")
            or accent
        if not p.boss and i % 3 == seed then
            pick = ({ "tiles", "gate", "flow", "ring", "beam" })[1 + (i + seed) % 5]
        end
        local function crowded(kind)
            local count = 0
            for j = math.max(1, #events - 11), #events do
                if events[j].pattern == kind then
                    count = count + 1
                end
            end
            return kind == prev or count >= 3
        end
        if crowded(pick) then
            local alternatives = {
                "mine",
                "side",
                "helix",
                "rings",
                "beam",
                "spiral",
                "needle",
                "butterfly",
                "crystal",
                "ring",
                "nova",
                "gate",
            }
            for offset = 0, 11 do
                pick = alternatives[1 + (i + seed * 3 + offset) % 12]
                if not crowded(pick) then
                    break
                end
            end
        end
        if q.visit == 1 then
            motifs[key] = pick
        elseif motifs[key] and motifs[key] ~= prev then
            pick = motifs[key]
        end
        local launch = t
            - (
                (pick == "gate" or pick == "ring") and 0.9
                or area[pick] and 0
                or pick == "mine" and 0.75
                or 0.9
            )
        if launch > last + 0.27 then
            local e = {}
            for k, x in pairs(q) do
                e[k] = x
            end
            e.pattern = pick
            e.time = launch
            e.launchTime = launch
            e.warningTime = launch - balance.warning
            e.endTime = launch + (area[pick] and 2 or 3.2)
            e.motion = pick == "needle" and "Hunter"
                or pick == "mine" and "Freeze"
                or pick == "helix" and "Split"
                or pick == "side" and "Boomerang"
                or pick == "butterfly" and "Curve"
                or pick == "rings" and "Drift"
                or "Pulse"
            e.repetition = (uses[pick] or 0) / i
            local overlap = 0
            for k = #active, 1, -1 do
                if active[k].endTime <= launch then
                    table.remove(active, k)
                else
                    overlap = overlap + 1
                end
            end
            score = score
                + (pick == accent and 0.5 or 0)
                + (not uses[pick] and 2 or 0)
                - (pick == prev and 2 or 0)
                - e.repetition
                - (overlap > 1 and 0.45 or 0)
            uses[pick] = (uses[pick] or 0) + 1
            active[#active + 1] = e
            events[#events + 1] = e
            prev = pick
            last = launch
        end
    end
    return events, score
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
    }
    local cues = timeline(c, plan, v)
    for seed = 0, 2 do
        local events, score = arrange(plan, cues, seed)
        if not plan.score or score > plan.score then
            plan.events, plan.score = events, score
        end
    end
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
