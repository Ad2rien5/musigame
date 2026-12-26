-- Pursuit is harmless until the amber lock. After lock every position is
-- a pure function of the song clock, shared by rendering and route search.
local H =
    { types = { hunter = true, orbit = true, intercept = true, echo = true, swarm = true, sentinel = true } }
local function clamp(x, l, h)
    return math.max(l, math.min(h, x))
end
local function unit(x, y)
    local d = math.max(0.001, math.sqrt(x * x + y * y))
    return x / d, y / d
end
local function accent(c, t, value)
    return math.max(value(c, "kick", t), value(c, "snare", t), value(c, "onset", t))
end

-- Keep phrase slots intact. Snap to real attacks within the same phrase.
function H.arrange(c, m, value)
    local beats = c.beats or {}
    local reliable = (c.regularity or c.confidence or 0) > 0.18 and #beats >= 4
    local cursor, part, last = 1, 1, -10
    for _, item in ipairs(m.events) do
        local t = item.time
        while m.parts[part + 1] and m.parts[part + 1].time <= t do
            part = part + 1
        end
        local section = m.parts[part]
        local best, score = t, -math.huge
        local function consider(at, bonus)
            if
                at < section.time
                or at >= section.stop
                or at < last + 0.85
                or value(c, "energy", at) < 0.025
            then
                return
            end
            local strength = accent(c, at, value)
                + 0.25 * value(c, "vocals", at)
                + bonus
                - math.abs(at - t) * 0.65
            if strength > score then
                best, score = at, strength
            end
        end
        if reliable then
            while beats[cursor] and beats[cursor] < t - 0.44 do
                cursor = cursor + 1
            end
            for j = cursor, #beats do
                if beats[j] > t + 0.44 then
                    break
                end
                consider(beats[j], c.bars[beats[j]] and 0.28 or 0)
            end
        end
        if score == -math.huge and c.features.onset then
            for j = -4, 4 do
                consider(t + j / c.fps, 0)
            end
        end
        item.time = math.max(last, best)
        last = item.time
    end
end

function H.prepare(c, value)
    c.bars = {}
    for _, at in ipairs(c.downbeats or {}) do
        c.bars[at] = true
    end
    local beats = c.beats or {}
    local reliable = (c.regularity or c.confidence or 0) > 0.18 and #beats >= 4
    local j, interval = 0, 0.5
    local pulse, tempo = {}, {}
    for i = 1, #c.features.energy do
        local t = (i - 1) / c.fps
        while beats[j + 1] and beats[j + 1] <= t do
            j = j + 1
            if j >= 4 then
                interval = clamp((beats[j] - beats[j - 3]) / 3, 0.28, 0.84)
            end
        end
        local beat = reliable and j > 0 and math.exp(-12 * (t - beats[j])) or 0
        pulse[i] = math.max(beat, accent(c, t, value))
        tempo[i] = reliable and clamp(0.5 / interval, 0.78, 1.35) or 0.8 + 0.35 * value(c, "energy", t)
    end
    c.features.pulse, c.features.tempo = pulse, tempo
end

function H.track(a, item, dt, value)
    local p, t = a.player, a.time
    local trail = a.trail
    if #trail == 0 or t - trail[#trail].t >= 0.04 then
        trail[#trail + 1] = { x = p.x, y = p.y, t = t }
        if #trail > 52 then
            table.remove(trail, 1)
        end
    end
    if not item or item.time - t > 2.25 or a.silent or value(a.chart, "energy", item.time) < 0.025 then
        a.scout = nil
        return
    end
    local c = a.chart
    if not a.scout or a.scout.item ~= item then
        local side = p.x < 640 and 1 or -1
        a.scout = { item = item, x = 640 + side * 550, y = side == 1 and 115 or 605 }
    end
    local u = a.scout
    local dx, dy = unit(p.x - u.x, p.y - u.y)
    local move = dt * (206 + 165 * value(c, "pulse", t)) * value(c, "tempo", t)
    local near = (p.x - u.x) ^ 2 + (p.y - u.y) ^ 2 < 230 ^ 2
    if near then
        dx, dy = -dy, dx
    end
    u.x, u.y = clamp(u.x + dx * move, 88, 1192), clamp(u.y + dy * move, 96, 624)
end

function H.launch(a, item, kind, level, value)
    local p, d, t = a.player, a.director, item.time
    local u = a.scout or { x = 100, y = 360 }
    local x, y = u.x, u.y
    local dx, dy = unit(p.x - x, p.y - y)
    if (p.x - x) ^ 2 + (p.y - y) ^ 2 < 160 ^ 2 then
        x, y = 640 + (p.x < 640 and 390 or -390), 360
        dx, dy = unit(p.x - x, p.y - y)
    end
    local e = {
        kind = kind,
        time = t,
        life = 1.65,
        stop = t + 1.65,
        shots = {},
        grazed = {},
        origin = value(a.chart, "motion", t),
        speed = require("music_run.director").speed[level],
        actor = true,
        tx = p.x,
        ty = p.y,
    }
    local function add(sx, sy, tx, ty)
        local vx, vy = unit(tx - sx, ty - sy)
        e.shots[#e.shots + 1] = { x = sx, y = sy, dx = vx, dy = vy }
    end
    if kind == "echo" then
        e.path = {}
        for _, point in ipairs(a.trail) do
            e.path[#e.path + 1] = point
        end
        local first = e.path[1] or p
        add(first.x, first.y, p.x, p.y)
    elseif kind == "orbit" then
        e.angle = math.atan2 and math.atan2(y - p.y, x - p.x) or math.atan(y - p.y, x - p.x)
        for _ = 1, 3 do
            add(x, y, p.x, p.y)
        end
    elseif kind == "intercept" then
        local tx, ty = clamp(p.x + d.vx * 0.48, 85, 1195), clamp(p.y + d.vy * 0.48, 92, 628)
        add(tx, 85, tx, ty)
        add(clamp(tx + dx * 125, 90, 1190), 635, tx, ty)
    elseif kind == "swarm" then
        for i = -2, 2 do
            add(x - dy * i * 36, y + dx * i * 36, p.x - dy * i * 65, p.y + dx * i * 65)
        end
    elseif kind == "sentinel" then
        for i = -3, 3 do
            add(x, y, p.x - dy * i * 98, p.y + dx * i * 98)
        end
    else
        add(x, y, p.x, p.y)
    end
    return e
end

function H.shape(c, e, t, value)
    local dt = math.max(0, t - e.time)
    local motion = math.max(0, value(c, "motion", t) - e.origin)
    local phase = clamp((0.55 * dt + 0.45 * motion) / e.life, 0, 1)
    local dist = (0.45 * dt + 0.55 * motion) * 545 * e.speed
    local shots = {}
    for i, b in ipairs(e.shots) do
        local x, y = b.x + b.dx * dist, b.y + b.dy * dist
        if e.kind == "orbit" then
            local angle = e.angle + (i - 1) * math.pi * 2 / 3 + phase * 2.7
            local r = 265 * (1 - phase) + 8
            x, y = e.tx + r * math.cos(angle), e.ty + r * math.sin(angle)
        elseif e.kind == "echo" and #e.path > 0 then
            local k = 1 + phase * (#e.path - 1)
            local l = e.path[math.floor(k)]
            local r = e.path[math.ceil(k)]
            x, y = l.x + (r.x - l.x) * (k % 1), l.y + (r.y - l.y) * (k % 1)
        end
        shots[i] = { x = x, y = y, dx = b.dx, dy = b.dy }
    end
    return { shots = shots, distance = 0 }
end
return H
