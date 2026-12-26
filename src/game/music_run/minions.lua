local Machines = require("music_run.machines")
local balance = require("music_run.balance")
-- Living enemies, built from the steering behaviors of the course. They move in
-- fixed steps of song time, so the frame rate never changes a run.
local N = {}
local atan = math.atan2 or math.atan
local sin, cos, pi = math.sin, math.cos, math.pi
local dt = 1 / 60
local function clamp(x, l, h)
    return math.max(l, math.min(h, x))
end
local function limit(x, y, most)
    local d = math.sqrt(x * x + y * y)
    if d > most then
        return x * most / d, y * most / d
    end
    return x, y
end

--- Weighted steering force: desired velocity minus current velocity.
local function toward(b, x, y, speed)
    local dx, dy = x - b.x, y - b.y
    local d = math.max(0.001, math.sqrt(dx * dx + dy * dy))
    return dx / d * speed - b.vx, dy / d * speed - b.vy
end

-- ---------------------------------------------------------------- Tweeters

local function posts(a, scene)
    if a.posts and a.posts.scene == scene then
        return a.posts
    end
    local list = { scene = scene, clock = a.time }
    for i = 1, scene.minions or 0 do
        local side = (i + scene.index) % 2 == 0 and 1 or -1
        list[i] = { side = side, y = 230 + 120 * (i - 1), v = 0, charge = 0 }
    end
    a.posts = list
    return list
end

--- Wander along the wall, flee a close player, arrive at the post to fire.
local function patrol(a, scene, u, i, t)
    local settle = math.max(0, 1 - (t - scene.time) / 0.9) ^ 2 + math.max(0, 1 - (scene.clear - t) / 0.4) ^ 2
    u.x = 640 + u.side * (536 + 130 * settle)
    if u.down and t < u.down then
        -- Knocked off stage by the Flow wave. It slides back in later.
        u.x = u.x + u.side * 190 * math.min(1, 8 * (t - u.down + 5), 2 * (u.down - t))
    end
    local p, want = a.player, nil
    if u.fire and t < u.fire + 0.12 then
        want, u.mood = clamp(6 * (u.post - u.y), -240, 240), "arrive"
    else
        want, u.mood = 95 * (sin(0.9 * t + 2 * i) + 0.6 * sin(2.3 * t + i)), "wander"
        local dx, dy = u.x - p.x, u.y - p.y
        local d = math.sqrt(dx * dx + dy * dy)
        if d < 300 then
            want, u.mood = (dy >= 0 and 1 or -1) * 330 * (1 - d / 420), "flee"
        end
    end
    local low = scene.machine == "equalizer" and 330 or 600
    if u.y < 130 and want < 0 or u.y > low and want > 0 then
        want = 0
    end
    u.v = u.v + clamp(want - u.v, -1500 * dt, 1500 * dt)
    u.y = clamp(u.y + u.v * dt, 110, low + 20)
end

-- ---------------------------------------------------------------- Hunters

local function nextBeat(plan, t)
    for i, x in ipairs(plan.beats) do
        if x >= t then
            return x
        end
        local half = plan.beats[i + 1] and (x + plan.beats[i + 1]) / 2
        if half and half >= t and half - x > 0.3 then
            return half
        end
    end
end

--- One beat before each turn the new heading is locked and shown. A turn is
-- limited, and after a few beats the hunter gives up and flies straight.
local function hunt(a, e, v)
    local c, t, h = a.chart, a.time, e.homing
    local at = nextBeat(c.plan, t + 0.38)
    if h.turns <= 0 or not at or at >= e.scene.clear then
        h.turns = 0
        return
    end
    h.turns, h.at, e.turn = h.turns - 1, at, at
    local origin, clock = v(c, "flowClock", e.time), v(c, "flowClock", at)
    local p, d, list = a.player, a.director, {}
    for i, b in ipairs(e.shots) do
        list[i] = b
    end
    for i, b in ipairs(e.heads) do
        local far = b.speed * (clock - origin)
        local x, y = b.x + b.dx * far, b.y + b.dy * far
        if clock < b.out and x > 64 and x < 1216 and y > 72 and y < 648 then
            -- Seek aims at the player. Pursuit aims where the player is heading.
            local ahead = h.pursue and clamp(math.sqrt((p.x - x) ^ 2 + (p.y - y) ^ 2) / 700, 0, 0.6) or 0
            local tx = clamp(p.x + d.vx * ahead, 72, 1208)
            local ty = clamp(p.y + d.vy * ahead, 80, 640)
            local now = atan(b.dy, b.dx)
            local off = (atan(ty - y, tx - x) - now + pi) % (2 * pi) - pi
            local u = now + clamp(off, -h.limit, h.limit)
            local dx, dy = cos(u), sin(u)
            local child = { x = x - dx * far, y = y - dy * far, dx = dx, dy = dy, speed = b.speed }
            child.from, child.px, child.py, child.kind, child.parent = clock, x, y, "homer", b
            b.out = clock
            e.heads[i] = child
            list[#list + 1] = child
        end
    end
    e.shots = list
    Machines.finish(c, e, v)
end

-- ---------------------------------------------------------------- Swarm

local function gather(a, e, q)
    local p = a.player
    local x, y = p.x < 640 and 1150 or 130, p.y < 360 and 540 or 180
    if q.machine == "equalizer" then
        y = 180
    end
    e.swarm, e.rays, e.clock, e.burst = {}, {}, a.time, q.burst
    e.stop, e.at, e.support = q.burst, a.time, true
    local n = 6 + 2 * q.star
    for i = 1, n do
        local u, r = 2.4 * i, 15 * math.sqrt(i)
        e.swarm[i] = { x = x + r * cos(u), y = y + r * sin(u), vx = 0, vy = 0 }
        e.rays[i] = { x = 0, y = 0, dx = 0, dy = 0, angle = 0, kind = "boid" }
    end
    return e
end

--- Separation, alignment and cohesion, mixed by the instruments.
local function flock(a, e, t, v)
    local c, p = a.chart, a.player
    local bass, hats = v(c, "bass", t), math.max(v(c, "hat", t), v(c, "snare", t))
    local closing = t > e.burst - 0.9
    local n, cx, cy, mx, my = #e.swarm, 0, 0, 0, 0
    for _, b in ipairs(e.swarm) do
        cx, cy, mx, my = cx + b.x / n, cy + b.y / n, mx + b.vx / n, my + b.vy / n
    end
    if closing and not e.center then
        e.center = { x = clamp(cx, 160, 1120), y = clamp(cy, 160, 560) }
    end
    local top = (135 + 12 * e.item.star) * (0.8 + 0.5 * v(c, "pulse", t))
    if t < e.time then
        top = 60
    end
    e.mood = closing and "arrive + explode" or hats > 0.45 and "separation" or bass > 0.35 and "cohesion" or "alignment"
    for i, b in ipairs(e.swarm) do
        local fx, fy = 0, 0
        for j, o in ipairs(e.swarm) do
            local dx, dy = b.x - o.x, b.y - o.y
            local d2 = dx * dx + dy * dy
            local reach = closing and 26 or 40 + 34 * hats
            if i ~= j and d2 < reach * reach then
                local d = math.max(1, math.sqrt(d2))
                fx, fy = fx + 620 * (1 - d / reach) * dx / d, fy + 620 * (1 - d / reach) * dy / d
            end
        end
        if closing then
            local dx, dy = e.center.x - b.x, e.center.y - b.y
            fx, fy = fx + 9 * (3 * dx - b.vx), fy + 9 * (3 * dy - b.vy)
        else
            local sx, sy = toward(b, p.x, p.y, top)
            local gx, gy = toward(b, cx, cy, top)
            local pull = 0.7 + 1.2 * bass
            fx = fx + 1.5 * sx + pull * gx + 1.6 * (mx - b.vx)
            fy = fy + 1.5 * sy + pull * gy + 1.6 * (my - b.vy)
            -- Flow around the machine instead of through it.
            local ox, oy = Machines.origin(e.item.machine)
            local dx, dy = b.x - ox, b.y - oy
            local d = math.max(1, math.sqrt(dx * dx + dy * dy))
            if d < 190 then
                local side = dx * b.vy - dy * b.vx >= 0 and 1 or -1
                local push = 900 * (1 - d / 190)
                fx, fy = fx + push * (dx - side * dy) / d, fy + push * (dy + side * dx) / d
            end
        end
        fx, fy = limit(fx, fy, 900)
        b.vx, b.vy = limit(b.vx + fx * dt, b.vy + fy * dt, closing and 300 or top)
        b.x, b.y = clamp(b.x + b.vx * dt, 78, 1202), clamp(b.y + b.vy * dt, 86, 634)
    end
    e.at = t
    for i, b in ipairs(e.swarm) do
        local r = e.rays[i]
        r.x, r.y, r.dx, r.dy = b.x, b.y, b.vx, b.vy
        r.angle = atan(b.vy, b.vx)
    end
end

--- Forecasts carry the current velocity forward. The next step corrects them.
function N.shape(e, t)
    return { shots = e.rays, distance = math.max(0, math.min(t, e.stop) - e.at) }
end

local function explode(a, e, v)
    local x = Machines.event(e.item, "burst")
    x.time, x.impactTime, x.launchTime, x.warningTime = e.burst, e.burst, e.burst, e.burst - 0.9
    x.support, x.shots, x.center = true, {}, e.center
    local n = #e.swarm
    for row = 0, 1 do
        for i = 1, n do
            local u = 2 * pi * (i + 0.5 * row) / n
            Machines.shoot(a.player, x, e.center.x, e.center.y, u, 235 - 55 * row)
        end
    end
    if #x.shots > 0 then
        a.active[#a.active + 1] = Machines.finish(a.chart, x, v)
    end
end

-- ---------------------------------------------------------------- Interface

function N.update(a, v)
    local scene
    for _, s in ipairs(a.chart.plan.scenes) do
        if a.time < s.stop then
            scene = a.time >= s.time and s or nil
            break
        end
    end
    if scene and (scene.minions or 0) > 0 then
        local list = posts(a, scene)
        while list.clock + dt <= a.time do
            list.clock = list.clock + dt
            for i, u in ipairs(list) do
                patrol(a, scene, u, i, list.clock)
            end
        end
    end
    for i = 1, #a.active do
        local e = a.active[i]
        if e.homing and e.homing.turns > 0 and a.time >= (e.homing.at or e.time) then
            hunt(a, e, v)
        elseif e.swarm then
            while e.clock + dt <= math.min(a.time, e.burst) do
                e.clock = e.clock + dt
                flock(a, e, e.clock, v)
            end
            if a.time >= e.burst and not e.done and not a.silent and e.center and #e.swarm > 0 then
                e.done = true
                explode(a, e, v)
            end
        end
    end
end

--- A resident answers from its post. A visitor drops in on a parked player.
function N.fire(a, q, v)
    local p, guest = a.player, q.minion and q.scene.guest
    if guest == "swarm" then
        return gather(a, Machines.event(q, "swarm"), q)
    end
    local e = Machines.event(q, "aimed")
    local x, y
    if guest == "homing" then
        e.kind = "hunter"
        x, y = Machines.origin(q.machine)
        if (x - p.x) ^ 2 + (y - p.y) ^ 2 < 220 ^ 2 then
            x, y = p.x < 640 and 1150 or 130, 150
        end
    elseif guest then
        local u = posts(a, q.scene)[q.minion]
        if u.down and q.time < u.down then
            return nil
        end
        u.post, u.fire = clamp(u.y + 0.2 * u.v, 130, q.machine == "equalizer" and 330 or 600), q.time
        x, y = 640 + u.side * 536, u.post
        e.post = q.minion
    else
        -- It takes the wall next to the player, far enough to leave time to react.
        x = p.x < 640 and 104 or 1176
        y = p.y < 360 and math.min(610, p.y + 400) or math.max(110, p.y - 400)
        e.visitor = true
    end
    e.shots, e.support, e.emitter = {}, true, { x = x, y = y }
    e.target = { x = p.x, y = p.y }
    local aim = atan(p.y - y, p.x - x)
    if guest == "homing" then
        -- They leave sideways first, so the curve back is easy to see.
        local n = ({ 1, 1, 2, 2, 3 })[q.star]
        for i = 1, n do
            local side = n == 1 and (q.scene.index % 2 == 0 and 0.9 or -0.9) or 2 * (i - 1) / (n - 1) - 1
            Machines.shoot(p, e, x, y, aim + 0.95 * side, 200 + 8 * q.star)
        end
        e.homing = {
            turns = q.star < 4 and 4 or 5,
            limit = 0.45 + 0.05 * q.star,
            pursue = q.star >= 4,
        }
        e.heads = {}
        for i, b in ipairs(e.shots) do
            b.kind, e.heads[i] = "homer", b
        end
    else
        for row = 0, q.star > 3 and 1 or 0 do
            for i = -1, 1 do
                local u = aim + 0.17 * i
                Machines.shoot(p, e, x - 34 * row * cos(u), y - 34 * row * sin(u), u, balance.speed)
            end
        end
        for _, b in ipairs(e.shots) do
            b.kind = "needle"
        end
    end
    return #e.shots > 0 and Machines.finish(a.chart, e, v) or nil
end

--- What the living enemies are doing right now, for the AI panel.
function N.moods(a)
    local list = {}
    for _, u in ipairs(a.posts and a.time < a.posts.scene.clear and a.posts or {}) do
        list[#list + 1] = "Tweeter " .. (u.mood or "arrive")
    end
    for _, e in ipairs(a.active) do
        if e.swarm then
            list[#list + 1] = "Swarm " .. (e.mood or "arrive")
        elseif e.homing and a.time >= e.time and e.homing.turns > 0 then
            list[#list + 1] = "Hunter " .. (e.homing.pursue and "pursuit" or "seek")
        end
    end
    return table.concat(list, "   ")
end
return N
