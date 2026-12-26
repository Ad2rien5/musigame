local Shots = require("music_run.shots")
-- What the player gets for moving well. Close passes fill Flow, a full bar
-- releases a wave on the next beat, and everything it clears becomes notes.
local P = { reach = 620, speed = 1050, pull = 200, most = 70 }
local dt = 1 / 60

local function note(a, x, y, free)
    local list = a.notes
    if #list < P.most and x > 64 and x < 1216 and y > 72 and y < 648 then
        local u = 2.4 * #list
        list[#list + 1] = { x = x, y = y, vx = 34 * math.cos(u), vy = 34 * math.sin(u), born = a.time, free = free }
    end
end

--- Turn the part of an attack within `radius` into notes.
local function clear(a, e, x, y, radius, free)
    local r2 = radius * radius
    if e.swarm then
        for i = #e.swarm, 1, -1 do
            local b = e.swarm[i]
            if (b.x - x) ^ 2 + (b.y - y) ^ 2 < r2 then
                note(a, b.x, b.y, free)
                table.remove(e.swarm, i)
                table.remove(e.rays, i)
            end
        end
        if #e.swarm == 0 then
            e.stop = a.time
        end
        return
    end
    local h, changed = P.shape(a.chart, e, a.time, true), false
    for i, b in ipairs(e.shots) do
        local ray = h.shots[i]
        if Shots.live(h, ray) then
            local bx, by = ray.x + ray.dx * h.distance, ray.y + ray.dy * h.distance
            if (bx - x) ^ 2 + (by - y) ^ 2 < r2 then
                note(a, bx, by, free)
                b.out, b.gone, changed = h.clock, true, true
            end
        end
    end
    if changed then
        -- A bent path ends with its first part. Parents always come first.
        for _, b in ipairs(e.shots) do
            if b.parent and b.parent.gone then
                b.out, b.gone = -1, true
            end
        end
        e.projectedFrom = nil
    end
end

local function release(a)
    local p, t = a.player, a.time
    a.wave = { x = p.x, y = p.y, time = t }
    a.waves = (a.waves or 0) + 1
    -- The machine is knocked out of its next strikes, already announced or not.
    a.stunned = t + 1.3
    for i = #a.active, 1, -1 do
        local e = a.active[i]
        if e.machine and not e.disc and not e.swarm and t < e.time and e.time < a.stunned then
            table.remove(a.active, i)
        end
    end
    for _, u in ipairs(a.posts or {}) do
        u.down = t + 5
    end
end

function P.update(a, shape)
    P.shape = shape
    local t, s = a.time, a.score
    a.notes = a.notes or {}
    if s.flow >= 100 and not a.waveAt and not a.silent then
        for _, beat in ipairs(a.chart.plan.beats) do
            if beat > t then
                a.waveAt = beat
                break
            end
        end
    end
    if a.waveAt and t >= a.waveAt then
        a.waveAt, s.flow, s.bonus = nil, 0, t + 5
        release(a)
    end
    local w = a.wave
    if w and t - w.time <= P.reach / P.speed then
        for _, e in ipairs(a.active) do
            if (e.shots or e.swarm) and t >= e.time and not e.held then
                clear(a, e, w.x, w.y, (t - w.time) * P.speed, true)
            end
        end
    end
    -- The end of a scene pays out whatever is still flying.
    local scene
    for _, x in ipairs(a.chart.plan.scenes) do
        if t < x.stop then
            scene = x
            break
        end
    end
    if scene and t >= scene.clear and a.paid ~= scene then
        if a.paid ~= nil or t < scene.clear + 0.1 then
            for _, e in ipairs(a.active) do
                if e.shots and t >= e.time and not e.held then
                    clear(a, e, 640, 360, 900)
                end
            end
        end
        a.paid = scene
    end
    a.noteClock = a.noteClock or t
    while a.noteClock + dt <= t do
        a.noteClock = a.noteClock + dt
        local p = a.player
        for i = #a.notes, 1, -1 do
            local n = a.notes[i]
            local dx, dy = p.x - n.x, p.y - n.y
            local d = math.sqrt(dx * dx + dy * dy)
            if d < 24 then
                table.remove(a.notes, i)
                a.picked, a.pickedAt = (a.picked or 0) + 1, t
                s.points = s.points + 20 * s.mult * (s.bonus > t and 2 or 1)
                -- Notes made by a wave score, but cannot pay for the next wave.
                s.flow = math.min(100, s.flow + (n.free and 0 or 1))
            elseif a.noteClock - n.born > 3.6 then
                table.remove(a.notes, i)
            else
                if d < P.pull then
                    local pull = 780 * (1.25 - d / P.pull)
                    n.vx, n.vy = n.vx + (dx / d * pull - n.vx) * 0.2, n.vy + (dy / d * pull - n.vy) * 0.2
                else
                    n.vx, n.vy = n.vx * 0.98, n.vy * 0.98
                end
                n.x, n.y = n.x + n.vx * dt, n.y + n.vy * dt
            end
        end
    end
end
return P
