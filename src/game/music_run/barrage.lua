-- Compile phrases into musical cues once. Player-dependent aim is locked only
-- when the warning appears. All positions are sampled from the audio clock.
local B = {
    caps = { 35, 65, 100, 150, 200 },
    names = { "spiral", "rings", "crystal", "helix", "needle", "butterfly", "mine", "side", "nova" },
}
local sin, cos, pi = math.sin, math.cos, math.pi
local atan = math.atan2 or math.atan
local function clamp(x, l, h)
    return math.max(l, math.min(h, x))
end
function B.arrange(c, m, start, finish, value)
    local beats = c.beats or {}
    local reliable = #beats >= 4 and (c.confidence or 0) > 0.18
    if not reliable then
        beats = {}
        local last = -1
        for i = 2, #c.features.energy - 1 do
            local t = (i - 1) / c.fps
            local v = c.features.onset or c.features.kick or c.features.energy
            if
                t - last >= 0.28
                and (
                    (v[i] or 0) > 0.15 and v[i] >= (v[i - 1] or 0) and v[i] > (v[i + 1] or 0)
                    or t - last > 0.72
                )
            then
                beats[#beats + 1] = t
                last = t
            end
        end
        if #beats < 2 then
            return
        end
    end
    local events, part, step, prev = {}, 1, 0, -1
    for i, t in ipairs(beats) do
        if t >= start and t < finish then
            while m.parts[part + 1] and m.parts[part + 1].time <= t do
                part = part + 1
                step = 0
            end
            local p = m.parts[part]
            local function peak(k)
                return math.max(value(c, k, t - 0.04), value(c, k, t), value(c, k, t + 0.04))
            end
            local kick, snare, hat = peak("kick"), peak("snare"), peak("hat")
            local energy = peak("energy")
            local drop = energy - value(c, "energy", t - 0.55) > 0.34 and energy > 0.55
            local main = c.lesson or step % 2 == 0 or drop or math.max(kick, snare) > 0.66
            if main and t - prev >= 0.32 and energy > 0.025 then
                local phrase = p.id or part
                local accent = snare > kick and snare > hat and "snare" or hat > kick and "hat" or "kick"
                events[#events + 1] = {
                    time = t,
                    step = step,
                    phrase = phrase,
                    visit = p.visit,
                    accent = accent,
                    drop = drop,
                    power = math.max(snare, kick, hat),
                    bass = peak("bass"),
                    voice = peak("vocals"),
                    beat = i,
                }
                prev = t
            end
            step = step + 1
        end
    end
    if #events > 0 then
        m.events = events
    end
end
function B.boss(c, t, v)
    return 640 + 245 * sin(t * 0.71) + 140 * (v(c, "pitch", t) - 0.5), 133 + 24 * sin(t * 1.35)
end
function B.wing(side, t)
    return 640 + side * (515 - 25 * cos(2 * t)), 260 + 135 * sin(t * 1.4 + side)
end
function B.choose(a, item, level, energy)
    local d = a.director
    if a.chart.lesson then
        return ({ "rings", "spiral", "needle", "crystal", "beam", "side", "mine", "nova" })[item.beat]
    end
    local step = item.step or 0
    if d.style == "camping" or (d.style == "edge" and step % 4 == 0) then
        return "needle"
    end
    if d.recovery then
        return "rings"
    end
    if item.drop or (step % 16 == 0 and energy > 0.52 and (level >= 4 or (item.visit or 0) > 1)) then
        return "nova"
    end
    if step % 8 == 0 then
        return ({ "spiral", "rings", "helix", "butterfly" })[1 + (item.phrase or 0) % 4]
    end
    -- With only band estimates a quiet interlude can sustain a guided gap.
    if a.chart.basic and energy < 0.4 and step % 16 == 12 then
        return "gate"
    end
    if step % 16 == 14 and level >= 3 then
        return "beam"
    end
    if item.accent == "snare" or (item.power or 0) > 0.8 and step % 2 == 1 then
        return level >= 3 and step % 4 == 2 and "side" or "needle"
    end
    if step % 16 == 10 and level >= 3 then
        return "mine"
    end
    if item.accent == "hat" then
        return "crystal"
    end
    if step % 8 == 4 and level >= 3 then
        return "side"
    end
    if (item.voice or 0) > 0.55 then
        return "butterfly"
    end
    if (item.bass or 0) > 0.62 then
        return "rings"
    end
    return step % 4 == 2 and "helix" or "spiral"
end
function B.make(a, item, kind, level, energy, v, capacity, risk)
    local t, c, p = item.time, a.chart, a.player
    local x, y = B.boss(c, t, v)
    local pitch = v(c, "pitch", t)
    local phase = (item.step or 0) * 0.24
        + (item.phrase or 0) * 0.81
        + (pitch - 0.5) * 1.5
        + ((item.visit or 1) - 1) * 0.15
    local speed = 122 + level * 10 + 25 * energy
    local life = kind == "needle" and 3.4 or 4.2
    local e = {
        kind = kind,
        barrage = true,
        time = t,
        life = life,
        stop = t + life,
        origin = v(c, "flowClock", t),
        shots = {},
        grazed = {},
        accent = item.accent or "pulse",
        beat = item.beat,
    }
    local density = (a.director.recovery and 0.5 or 1)
        * (0.72 + 0.4 * energy)
        * clamp(1 + (a.model and a.model.targets[level] or 0.22) - (risk or 0.22), 0.65, 1.15)
    if item.phase and item.phase.peak then
        density = density * (1 + 0.10 * math.max(0, (item.phase.difficulty or 1) - 2))
    end
    local n =
        math.min(capacity, math.max(3, math.floor((7 + level * 4) * density * (kind == "nova" and 2 or 1))))
    -- Parallel rain needs a navigable lane even at peak density.
    if item.phase and kind == "crystal" then
        n = math.min(n, 18)
    end
    if n < 1 then
        return
    end
    local function add(u, w, angle, s, bend)
        e.shots[#e.shots + 1] =
            { x = u, y = w, dx = cos(angle), dy = sin(angle), speed = s, bend = bend or 0 }
    end
    local lead = a.director.style:find("drift") and 0.3 or 0.12
    local aim =
        atan(clamp(p.y + lead * a.director.vy, 80, 640) - y, clamp(p.x + lead * a.director.vx, 72, 1208) - x)
    if kind == "needle" then
        for j = 1, math.min(n, level >= 3 and 5 or 3) do
            add(x, y, aim + math.floor(j / 2) * (j % 2 == 0 and 1 or -1) * 0.14, 280 + 20 * level)
        end
        return e
    end
    for j = 1, n do
        local u = (j - 0.5) / n
        local theta = pi * u
        local sign = j % 2 == 0 and 1 or -1
        if kind == "crystal" then
            add(64 + 1152 * u, 74, pi / 2 + 0.24 * sin(phase), speed + 14 * sin(j * 2))
        elseif kind == "side" then
            local sx, sy = B.wing(sign, t)
            add(sx, sy, atan(p.y - sy, p.x - sx) + (u - 0.5) * 1.65, speed + 12)
        elseif kind == "mine" then
            add(
                clamp(p.x + 130 * cos(phase), 115, 1160),
                clamp(p.y + 105 * sin(phase), 120, 600),
                2 * theta + phase,
                speed
            )
        elseif kind == "helix" then
            add(x, y, pi / 2 + sign * (0.09 + u * 0.88), speed, 0.52 * sign)
        elseif kind == "butterfly" then
            add(x, y, theta, speed * (0.95 + 0.10 * cos(theta * 4)), sign * 0.24)
        elseif kind == "rings" then
            add(x, y, 0.13 + u * (pi - 0.26) + (u > 0.5 and 0.11 or -0.11), speed)
        elseif kind == "nova" then
            add(x, y, theta + 0.14 * sin(phase), speed + sign * 24)
        else
            add(x, y, theta + 0.38 * sin(phase), speed, 0.35 * cos(phase))
        end
    end
    return e
end
function B.shape(c, e, t, v)
    local dt = math.max(0, t - e.time)
    local last = (#c.features.flowClock - 1) / c.fps
    local motion = math.max(0, v(c, "flowClock", math.min(last, t)) - e.origin + math.max(0, t - last))
    local h = { shots = {}, distance = 0 }
    local age = e.kind == "mine" and math.max(0, dt - 0.75) or motion
    local bend = sin(age * 2.2) / (1 + 0.6 * age)
    for i, b in ipairs(e.shots) do
        local turn = b.bend * bend
        local dx, dy = b.dx, b.dy
        if turn ~= 0 then
            local s, k = sin(turn), cos(turn)
            dx, dy = k * dx - s * dy, s * dx + k * dy
        end
        local d = age * b.speed
        h.shots[i] = { x = b.x + dx * d, y = b.y + dy * d, dx = dx, dy = dy, speed = b.speed }
    end
    return h
end
return B
