local Route = require("music_run.route")
-- One enemy for the whole song: the Needle, torn off its record. It steers
-- like the course agents do and is always slower than a moving player.
local C = {}
local dt = 1 / 60
local atan = math.atan2 or math.atan
local function clamp(x, l, h)
    return math.max(l, math.min(h, x))
end
C.dash, C.life = 920, 1.15

local function spawn(a)
    local x = a.player.x < 640 and 1120 or 160
    local n = { x = x, y = 130, vx = 0, vy = 0, angle = 0, clock = a.time, mood = "arrive", samples = {}, trail = {} }
    a.chaser = n
    return n
end

local function present(a, n)
    if n.event and not n.event.held and a.time <= n.event.stop then
        return
    end
    n.event = {
        kind = "needle",
        chaser = n,
        barrage = true,
        support = true,
        time = a.time,
        impactTime = a.time,
        warningTime = a.time,
        stop = a.finish,
        life = a.finish - a.time,
        grazed = {},
        rays = { { x = n.x, y = n.y, dx = 0, dy = 0, angle = 0 } },
    }
    a.active[#a.active + 1] = n.event
end

--- Where the Needle will be. A called lunge is part of the forecast.
function C.shape(e, t)
    local n, ray = e.chaser, e.rays[1]
    local l = n.lunge
    if l and t >= l.time then
        ray.x, ray.y, ray.dx, ray.dy = l.x, l.y, l.dx * C.dash, l.dy * C.dash
        return { shots = e.rays, distance = math.min(t - l.time, C.life) }
    end
    ray.x, ray.y = n.x, n.y
    ray.dx, ray.dy = l and 0 or n.vx, l and 0 or n.vy
    return { shots = e.rays, distance = clamp(t - n.clock, 0, 0.4) }
end

--- Lock a lunge one beat ahead. It cuts ahead of players who drift one way.
-- The written route must stay open, otherwise the Needle only feints.
function C.call(a, at)
    local n, p, d = a.chaser or spawn(a), a.player, a.director
    local route = a.chart.plan.route
    local style = d.style or "moving"
    for _, lead in ipairs(style:find("drift") and { 0.55, 0 } or { 0 }) do
        local tx, ty = clamp(p.x + d.vx * lead, 80, 1200), clamp(p.y + d.vy * lead, 88, 632)
        local dx, dy = tx - n.x, ty - n.y
        local far = math.sqrt(dx * dx + dy * dy)
        local free = far > 130
        dx, dy = dx / math.max(1, far), dy / math.max(1, far)
        for k = 0, 40 do
            local s = C.life * k / 40
            local x, y = Route.at(route, at + s)
            local bx, by = n.x + dx * C.dash * s, n.y + dy * C.dash * s
            free = free and (bx - x) ^ 2 + (by - y) ^ 2 > 34 ^ 2
        end
        -- It has to wait for the beat without blocking the way either.
        for k = 0, 9 do
            local x, y = Route.at(route, at - 0.1 * k)
            free = free and (n.x - x) ^ 2 + (n.y - y) ^ 2 > 34 ^ 2
        end
        if free then
            n.lunge = { time = at, called = a.time, x = n.x, y = n.y, dx = dx, dy = dy }
            n.lunges = (n.lunges or 0) + 1
            if lead > 0 then
                a.notice = { time = a.time, text = "YOU KEEP DRIFTING   >   THE NEEDLE CUTS AHEAD" }
            end
            return true
        end
    end
    n.feints = (n.feints or 0) + 1
    return false
end

local function step(a, n, t, star)
    local p = a.player
    local h = n.samples
    if #h == 0 or t - h[#h].time >= 0.1 then
        h[#h + 1] = { time = t, x = p.x, y = p.y }
        if #h > 24 then
            table.remove(h, 1)
        end
    end
    local moved = 0
    for _, s in ipairs(h) do
        moved = math.max(moved, (s.x - p.x) ^ 2 + (s.y - p.y) ^ 2)
    end
    local idle = #h >= 24 and moved < 38 ^ 2
    local l = n.lunge
    if l then
        n.angle = atan(l.dy, l.dx)
        if t < l.time then
            n.mood, n.vx, n.vy = "aim", 0, 0
        elseif t < l.time + C.life then
            n.mood = "lunge"
            local s = C.dash * (t - l.time)
            n.x, n.y, n.vx, n.vy = l.x + l.dx * s, l.y + l.dy * s, 0, 0
        else
            n.lunge = nil
            n.x, n.y = clamp(n.x, 90, 1190), clamp(n.y, 98, 622)
        end
        return
    end
    local dx, dy = p.x - n.x, p.y - n.y
    local far = math.max(1, math.sqrt(dx * dx + dy * dy))
    local wx, wy
    if a.time < a.immune then
        -- After any hit it backs off and lets the player breathe.
        n.mood, wx, wy = "flee", -dx / far * 190, -dy / far * 190
    elseif idle then
        n.mood, wx, wy = "seek", dx / far * 330, dy / far * 330
        if not n.told then
            n.told = true
            a.notice = { time = t, text = "YOU STAND STILL   >   THE NEEDLE COMES" }
        end
    else
        -- Hang behind the player, closer when the song peaks.
        n.told = nil
        local part = a.memory.parts[a.memory.index]
        local hold = (300 - 14 * star) - 60 * (part and part.norm or 0)
        local gap = far - hold
        local fast = clamp(2.2 * gap, -240, 170 + 12 * star)
        n.mood = math.abs(gap) < 40 and "wander" or gap > 0 and "pursuit" or "flee"
        wx = dx / far * fast + 46 * math.sin(1.3 * t)
        wy = dy / far * fast + 46 * math.cos(1.7 * t)
    end
    local ax, ay = wx - n.vx, wy - n.vy
    local force = math.sqrt(ax * ax + ay * ay)
    local most = 700 * dt
    if force > most then
        ax, ay = ax * most / force, ay * most / force
    end
    n.vx, n.vy = n.vx + ax, n.vy + ay
    n.x, n.y = clamp(n.x + n.vx * dt, 82, 1198), clamp(n.y + n.vy * dt, 90, 630)
    local rx, ry = Route.at(a.chart.plan.route, t)
    if not idle or (p.x - rx) ^ 2 + (p.y - ry) ^ 2 < 70 ^ 2 then
        -- The composed way out belongs to the player.
        local ox, oy = n.x - rx, n.y - ry
        local off = math.sqrt(ox * ox + oy * oy)
        if off < 70 then
            local k = 70 / math.max(1, off)
            n.x, n.y = rx + (off < 1 and 70 or ox * k), ry + (off < 1 and 0 or oy * k)
        end
    end
    local want = atan(dy, dx)
    n.angle = n.angle + ((want - n.angle + math.pi) % (2 * math.pi) - math.pi) * 0.12
end

function C.update(a)
    local n = a.chaser or spawn(a)
    if a.silent then
        n.clock, n.lunge = a.time, nil
        return
    end
    present(a, n)
    local star = a.chart.plan.profile.difficulty
    while n.clock + dt <= a.time do
        n.clock = n.clock + dt
        step(a, n, n.clock, star)
    end
end
return C
