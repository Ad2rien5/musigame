local weights = require("config.balance").weights
local safe = require("ai.path_safety")
local M = {}
local kinds = { "hunter", "sentinel", "flank", "intercept", "surround", "swarm" }
local counter = {
    edge = "flank",
    camper = "sentinel",
    circle = "intercept",
    runner = "intercept",
    aggressive = "surround",
    passive = "hunter",
    recovery = "sentinel",
}
local function clamp(n, lo, hi)
    return math.max(lo, math.min(hi, n))
end

--- Produce the exact projectile list used by warning, forecast and activation.
local function plan(a, g, kind, count, speed, attempt)
    local p, d = a.player, a.director
    local x, y = p.x, p.y
    local lead = kind == "intercept" and 0.65 or kind == "hunter" and 0.4 or 0
    x = clamp(x + lead * d.vx, 30, 1570)
    y = clamp(y + lead * d.vy, 30, 870)
    local angle = (g.id + attempt) * 2.4
    local ox, oy = 800 + 755 * math.cos(angle), 450 + 420 * math.sin(angle)
    if (ox - p.x) ^ 2 + (oy - p.y) ^ 2 < 300 ^ 2 then
        ox, oy = 1600 - ox, 900 - oy
    end
    if g.event.phase then
        ox, oy = a.bossX or 800, 202
    end
    local shots = {}
    for i = 1, count do
        local u = (i - 1) / math.max(1, count - 1) - 0.5
        local sx, sy = ox, oy
        local spread = u * (1.12 + 0.25 * attempt)
        if kind == "surround" then
            local r = angle + u * (4.9 - 0.35 * attempt)
            sx, sy = x + 350 * math.cos(r), y + 350 * math.sin(r)
            spread = 0
        elseif kind == "sentinel" then
            sx, sy = x + u * (1000 + 100 * attempt), y > 450 and 20 or 880
            -- Parallel lanes with a locked middle shot, telegraphed on the edge.
            spread = 0
        elseif kind == "flank" and i % 2 == 0 then
            sx, sy = 1600 - ox, 900 - oy
        elseif kind == "swarm" then
            sx, sy = ox + u * 80, oy + math.sin(i * 2) * 28
        end
        local dx, dy = x - sx, y - sy
        if kind == "sentinel" then
            dx = 0
        end
        local len = math.max(1, math.sqrt(dx * dx + dy * dy))
        if len > 175 and sx > 0 and sx < 1600 and sy > 0 and sy < 900 then
            local c, s = math.cos(spread), math.sin(spread)
            shots[#shots + 1] = {
                x = sx,
                y = sy,
                vx = speed * (dx * c - dy * s) / len,
                vy = speed * (dy * c + dx * s) / len,
                size = kind == "hunter" and 11 or 8,
                steer = kind == "hunter" or kind == "swarm",
            }
        end
    end
    return shots
end

local function copyShots(shots)
    local result = {}
    for i, e in ipairs(shots) do
        result[i] = { x = e.x, y = e.y, vx = e.vx, vy = e.vy, size = e.size, steer = e.steer }
    end
    return result
end

function M.choose(a, g, count, speed)
    -- Replay immutable launch geometry for the fixed-speed practice comparison.
    local saved = a.volleys and a.volleys[g.id]
    if saved then
        if saved.skip then
            return false
        end
        g.pattern, g.shots = saved.pattern, copyShots(saved.shots)
        return true
    end
    local d, b = a.director, a.beat
    local w = weights
    local music = b.section == "drop" and "flank"
        or b.bands[3] > 0.65 and "swarm"
        or b.bands[1] > 0.6 and "surround"
        or b.bands[2] > 0.5 and "hunter"
        or "sentinel"
    local best, chosen = -1
    for i, k in ipairs(kinds) do
        local variety = k == d.recent[1] and 0 or k == d.recent[2] and 0.4 or 1
        local pressure = #a.groups >= 2 or d.recovery
        local score = w.music * (k == music and 1 or ((g.event.phrase or g.id) + i) % 6 / 10)
            + w.behavior * (k == counter[d.style] and 1 or 0)
            + w.pressure * ((pressure and i <= 2 or not pressure and i > 2) and 1 or 0)
            + w.variety * variety
            + w.difficulty * (a.level == "Easy" and (7 - i) or i) / 6
        if score > best and not (k == d.recent[1] and k == d.recent[2]) then
            best, chosen = score, k
        end
    end
    count = clamp(math.floor(count * (d.recovery and 0.30 or 0.6)), 3, 17)
    if chosen == "hunter" then
        count = math.min(d.recovery and 1 or 3, count)
    end
    if d.recovery then
        speed = speed * 0.85
    end
    if chosen == "sentinel" then
        count = 2 * math.floor(count / 2) + 1
    end
    for attempt = 0, 3 do
        if attempt == 2 then
            count = math.max(2, math.floor(count * 0.6))
        end
        g.shots = plan(a, g, chosen, count, speed, attempt)
        if #g.shots > 0 and safe(a, g) then
            if a.volleys then
                a.volleys[g.id] = { pattern = chosen, shots = copyShots(g.shots) }
            end
            g.pattern = chosen
            d.recent = { chosen, d.recent[1] }
            d.reason = string.format("%s / %s %.2f", d.style, chosen, best)
            return true
        end
    end
    if a.volleys then
        a.volleys[g.id] = { skip = true }
    end
    d.reason = "No safe route / skip"
    return false
end

--- Bounded steering expires after the approach. Never home indefinitely.
function M.advance(g, dt, p)
    local shots = g.shots
    g.travel = (g.travel or 0) + dt
    for i = #shots, 1, -1 do
        local e = shots[i]
        if e.steer and g.travel < 1.6 then
            local ax, ay = p.x - e.x, p.y - e.y
            if g.pattern == "swarm" then
                for _, v in ipairs(shots) do
                    local x, y = v.x - e.x, v.y - e.y
                    local r = x * x + y * y
                    if r > 0 and r < 14400 then
                        local gain = r < 1600 and -12 or 0.35
                        ax = ax + gain * x + (v.vx - e.vx) * 0.5
                        ay = ay + gain * y + (v.vy - e.vy) * 0.5
                    end
                end
            end
            local speed = math.sqrt(e.vx ^ 2 + e.vy ^ 2)
            local mag = math.max(1, math.sqrt(ax ^ 2 + ay ^ 2))
            local turn = clamp((e.vx * ay - e.vy * ax) / mag / math.max(1, speed), -0.65, 0.65) * dt
            local c, s = math.cos(turn), math.sin(turn)
            e.vx, e.vy = e.vx * c - e.vy * s, e.vx * s + e.vy * c
        end
        e.x, e.y = e.x + dt * e.vx, e.y + dt * e.vy
        if e.x < 0 or e.x > 1600 or e.y < 0 or e.y > 900 then
            table.remove(shots, i)
        end
    end
end
return M
