local balance = require("music_run.balance")
-- Launch, arrival and release use absolute song seconds. The center needle
-- crosses the locked target at impact even when the player has moved away.
local I = {}
local atan = math.atan2 or math.atan
local clamp = function(x, l, h)
    return math.max(l, math.min(h, x))
end
function I.lock(a, e, q)
    local p, d = a.player, a.director
    e.impactTime, e.warningTime, e.launchTime = q.impactTime, q.warningTime, q.launchTime
    e.musicSource, e.pattern, e.motion = q.musicSource, q.pattern, q.motion
    e.phase = q.phase
    if not e.shots then
        if e.kind == "flow" then
            e.life = 2.65
            e.stop = e.time + e.life
        end
        e.motion = nil
        e.endTime = e.stop
        return true
    end
    local travel = q.impactTime - q.time
    local lead = d.style:find("drift") and 0.22 or 0.08
    local x, y = clamp(p.x + lead * d.vx, 74, 1206), clamp(p.y + lead * d.vy, 82, 638)
    -- Keep peaks dangerous on long stages without speeding up quiet passages.
    local peak = q.phase.peak and math.max(0, (q.phase.difficulty or 1) - 2) or 0
    local speed = clamp((165 + peak * 10) * q.phase.speed, 75, balance.speed)
    e.life = clamp(3.2 / q.phase.speed, 2.1, 4.2)
    if e.motion == "Pulse" or e.motion == "Drift" then
        e.life = e.life + peak * 0.22
    end
    e.stop = e.time + e.life
    e.endTime = e.stop
    local shots = {}
    for i, b in ipairs(e.shots) do
        b.speed = clamp(speed * (b.speed / 165), 75, balance.speed)
        if e.motion == "Curve" then
            b.speed = math.min(b.speed, 215)
        end
        if e.motion == "Hunter" then
            local dx, dy = x - b.x, y - b.y
            local dist = math.sqrt(dx * dx + dy * dy)
            if dist < 1 then
                dx, dy, dist = 0, 1, 1
            end
            local r = clamp(dist, 165, travel * balance.aimed)
            local angle = math.floor(i / 2) * (i % 2 == 0 and 1 or -1) * 0.14
            b.x, b.y = x - r * dx / dist, y - r * dy / dist
            b.dx, b.dy =
                (dx * math.cos(angle) - dy * math.sin(angle)) / dist,
                (dy * math.cos(angle) + dx * math.sin(angle)) / dist
            b.speed = r / travel
            e.target = { x = x, y = y }
        elseif e.motion == "Split" then
            b.branch = i % 2 == 0 and -1 or 1
            local source = i % 2 == 0 and e.shots[i - 1] or b
            b.dx, b.dy = source.dx, source.dy
        elseif not q.phase.boss and e.kind ~= "crystal" and e.kind ~= "side" and e.kind ~= "mine" then
            b.x, b.y = 640 + 245 * math.sin(e.time * 0.71), 78
        end
        if (b.x - p.x) ^ 2 + (b.y - p.y) ^ 2 > 64 ^ 2 then
            shots[#shots + 1] = b
        end
    end
    e.shots = shots
    return #shots > 0
end
function I.shape(c, e, t, v, forecast)
    local age = math.max(0, t - e.time)
    local flight = e.impactTime - e.time
    local after = math.max(0, t - e.impactTime)
    local h = { distance = 0, shots = {}, core = e.core }
    local mode = e.motion
    local clock = age
    -- Jumping shots follow the clock of their own instrument.
    h.clock = v(c, "flowClock", t)
    if mode == "Freeze" then
        h.waiting = t < e.impactTime
        clock = after
    elseif mode == "Boomerang" then
        clock = math.min(age, flight) - after
    elseif mode == "Pulse" or mode == "Drift" then
        local last = (#c.features.flowClock - 1) / c.fps
        local function at(u)
            return v(c, "flowClock", math.min(u, last)) + math.max(0, u - last)
        end
        clock = at(t) - at(e.time)
        if mode == "Drift" then
            clock = (age + clock) * 0.5
        end
    end
    -- Linear groups share the same travel clock. Forecast frames only need
    -- their fixed velocity vectors, not thousands of temporary point tables.
    if forecast and mode ~= "Split" and mode ~= "Curve" then
        if e.projectedFrom ~= e.shots then
            local rays = {}
            for i, b in ipairs(e.shots) do
                rays[i] = {
                    x = b.x,
                    y = b.y,
                    dx = b.dx * b.speed,
                    dy = b.dy * b.speed,
                    out = b.out,
                    from = b.from,
                    bent = b.bent,
                    px = b.px,
                    py = b.py,
                    kind = b.kind,
                    angle = atan(b.dy, b.dx),
                }
            end
            e.projectedFrom, e.rays = e.shots, rays
        end
        h.distance, h.shots = clock, e.rays
        return h
    end
    for i, b in ipairs(e.shots) do
        local dx, dy = b.dx, b.dy
        local dist = clock * b.speed
        local x, y = b.x + dx * dist, b.y + dy * dist
        if mode == "Split" and after > 0 then
            dx, dy = 0.94 * dx - 0.34 * b.branch * dy, 0.94 * dy + 0.34 * b.branch * dx
            x = b.x + (b.dx * flight + dx * after) * b.speed
            y = b.y + (b.dy * flight + dy * after) * b.speed
        elseif mode == "Curve" then
            local offset = b.bend * 38 * math.sin((age - flight) * 3) * math.min(1, age * 3)
            x, y = x - dy * offset, y + dx * offset
        elseif mode == "Boomerang" and after > 0 then
            dx, dy = -dx, -dy
        end
        h.shots[i] = { x = x, y = y, dx = dx, dy = dy, speed = b.speed }
    end
    return h
end
return I
