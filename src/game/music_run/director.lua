local Risk = require("music_run.risk")
local D = {
    caps = { 12, 20, 30, 42, 56 },
    speed = { 0.85, 1, 1.1, 1.2, 1.3 },
    names = { "Awakening", "Flow", "Pulse", "Overdrive", "Finale" },
}

-- A rising phrase with a clear drum entrance can outrank a nearer quiet cut.
local function transitionScore(c, t, distance, width)
    local n = math.floor(t * c.fps) + 1
    local rise = 0
    for _, k in ipairs({ "energy", "drums", "bass", "vocals" }) do
        local v = c.features[k] or {}
        for j = 0, c.fps - 1 do
            rise = rise + ((v[n + j] or 0) - (v[n - j - 1] or 0)) / c.fps
        end
    end
    return rise - distance / width
end

-- Snap within half a level so two transitions cannot collapse onto one boundary.
function D.levels(c, start, finish, trained)
    local times = { start }
    local width = (finish - start) / 5
    for i = 1, 4 do
        local target = start + width * i
        local best, delta = target, width / 2
        local bestScore = -math.huge
        for _, section in ipairs(type(c.sections) == "table" and c.sections or {}) do
            if
                type(section) == "table"
                and type(section.time) == "number"
                and math.abs(section.time - target) < delta
            then
                local distance = math.abs(section.time - target)
                if trained then
                    local score = transitionScore(c, section.time, distance, width)
                    if score > bestScore then
                        best, bestScore = section.time, score
                    end
                else
                    best, delta = section.time, distance
                end
            end
        end
        times[i + 1] = best
    end
    return times
end
function D.level(m, t)
    if m.plan then
        for i = #m.parts, 1, -1 do
            if t >= m.parts[i].time then
                return m.parts[i].level
            end
        end
        return 1
    end
    for i = 5, 1, -1 do
        if t >= m.levels[i] then
            return i
        end
    end
    return 1
end

-- Rolling observations use arena-relative coordinates, never future player input.
function D.observe(a)
    local d, t, p = a.director, a.time, a.player
    if a.silent or a.noAI then
        d.samples = {}
        d.anchor = nil
        d.style = "listening"
        d.vx, d.vy = 0, 0
        d.recovery = false
        return
    end
    local h = d.samples
    if h[1] and t < h[#h].time + 0.09999 then
        return
    end
    -- Moving walls shift the edge, so remember how close the player hugs them.
    local walls = a.chart and a.chart.features and a.chart.features.walls
    local inset = walls and walls[1 + math.floor(t * a.chart.fps)] or 0
    h[#h + 1] = { time = t, x = p.x, y = p.y, hits = a.memory.hits, edge = 90 + inset }
    while t - h[1].time > 15 do
        table.remove(h, 1)
    end
    local edge, center, length, right, left = 0, 0, 0, 0, 0
    for i, v in ipairs(h) do
        if math.min(v.x - 64, 1216 - v.x, v.y - 72, 648 - v.y) < v.edge then
            edge = edge + 1
        end
        if math.abs(v.x - 640) < 200 and math.abs(v.y - 360) < 120 then
            center = center + 1
        end
        if i > 1 then
            local x, y = v.x - h[i - 1].x, v.y - h[i - 1].y
            length = length + math.sqrt(x * x + y * y)
            if x > 8 then
                right = right + 1
            elseif x < -8 then
                left = left + 1
            end
        end
    end
    local prev = h[math.max(1, #h - 3)]
    local dt = math.max(0.1, t - prev.time)
    d.vx, d.vy = (p.x - prev.x) / dt, (p.y - prev.y) / dt
    if not d.anchor or (p.x - d.anchor.x) ^ 2 + (p.y - d.anchor.y) ^ 2 > 10000 then
        d.anchor = h[#h]
    end
    d.recovery = not a.noAssist and a.memory.hits - h[math.max(1, #h - 40)].hits >= 2
    d.style = d.recovery and "recovering"
        or t - d.anchor.time >= 4 and "camping"
        or #h < 10 and "listening"
        or right > #h * 0.52 and "right drift"
        or left > #h * 0.52 and "left drift"
        or edge > #h * 0.55 and "edge"
        or center > #h * 0.65 and "center"
        or length > 1200 and (p.x - h[1].x) ^ 2 + (p.y - h[1].y) ^ 2 < (length * 0.4) ^ 2 and "circle"
        or "moving"
end

function D.choose(a, item, level, intensity, value)
    local d, t = a.director, item.time
    local function feature(k)
        return value(a.chart, k, t)
    end
    local choices = {
        { "fan", feature("snare") + 0.3 * feature("drums") },
        { "pulse", feature("kick") + 0.35 * feature("bass") },
    }
    if level >= 3 then
        choices[3] = { "cross", feature("hat") + 0.3 * feature("other") + (d.style == "edge" and 0.85 or 0) }
        choices[4] = {
            "predict",
            feature("onset")
                + 0.3 * feature("timbre")
                + ((d.style == "circle" or d.style:find("drift") or d.style == "camping") and 1.1 or 0),
        }
    end
    if a.chart.beats or a.chart.features.onset then
        local function candidate(name, weight)
            choices[#choices + 1] = { name, weight + (d.last == name and -0.4 or 0.24) }
        end
        candidate("hunter", feature("kick") + 0.35 + (d.style == "camping" and 0.6 or 0))
        if level >= 2 then
            candidate("echo", feature("vocals") + 0.24)
            candidate("sentinel", feature("onset") + 0.32)
        end
        if level >= 3 then
            candidate("intercept", feature("snare") + (d.style:find("drift") and 0.85 or 0.38))
        end
        if level >= 4 then
            candidate("swarm", feature("hat") + 0.48)
            candidate("orbit", feature("bass") + 0.28)
        end
    end
    local best, score
    for _, pair in ipairs(choices) do
        local n = pair[2] - (pair[1] == d.last and 0.55 or 0)
        if a.model and not a.noAI then
            local risk = Risk.predict(a.model, Risk.vector(a, t, pair[1], level, value))
            local target = d.recovery and 0.04 or d.style == "camping" and 0.85 or a.model.targets[level]
            n = n - 1.2 * math.abs(target - risk)
        end
        if a.usage then
            n = n - 0.32 * (a.usage[pair[1]] or 0)
        end
        if not score or n > score then
            best, score = pair[1], n
        end
    end
    if a.chart.lesson then
        best = level < 4 and "hunter" or "intercept"
    end
    local strong = level >= 3 and intensity > 0.7 and not d.recovery and t >= (a.nextPair or 0)
    local bullets = a.lastFamily == "obstacle"
    local kind = item.kind
    if d.style == "center" and level >= 3 and feature("kick") > 0.5 then
        kind = "ring"
    end
    if item.slot and item.slot.pattern then
        local pattern = item.slot.pattern
        kind, bullets, best = pattern.kind, pattern.bullets, pattern.best
    elseif item.slot then
        item.slot.pattern = { kind = kind, bullets = bullets, best = best }
    end
    if a.model and not a.noAI then
        local risk = Risk.predict(a.model, Risk.vector(a, t, best, level, value))
        local obstacle = Risk.predict(a.model, Risk.vector(a, t, kind, level, value))
        local rise = intensity - value(a.chart, "energy", t - 1.5)
        local percussion = math.max(feature("kick"), feature("snare"), feature("hat"))
        local peak = intensity > 0.7 and (rise > 0.08 or percussion > 0.35)
        strong = strong
            and peak
            and (d.style == "camping" or risk + obstacle < a.model.targets[level] * 2 + 0.22)
        -- A sparse vocal interlude leaves space for a single moving corridor.
        if
            not (item.slot and item.visit and item.visit > 1)
            and feature("vocals") > 0.5
            and feature("drums") < 0.16
        then
            kind, bullets, strong = "flow", false, false
            if item.slot then
                item.slot.pattern.kind, item.slot.pattern.bullets = kind, false
            end
        end
    end
    if item.slot and item.slot.actor then
        best = item.slot.actor
    end
    return kind, best, bullets, strong
end
return D
