local balance = require("music_run.balance")
local Machines = require("music_run.machines")
local Route = require("music_run.route")
-- Each attack is one big shape and asks for one move. It is a wall with a
-- single opening, and the opening is where the route passes at that moment.
local A = {}
local pi = math.pi

local spacing = { 92, 74, 58, 50, 44 }
-- Thicker walls look and feel heavier without adding a second direction.
local function rows(q)
    return math.min(4, 1 + math.floor(q.force * (0.8 + 0.55 * q.star)))
end
local function speed(q)
    return math.min(balance.speed, (165 + 16 * q.star) * (0.9 + 0.2 * q.force))
end
local function shot(e, x, y, angle, fast)
    e.shots[#e.shots + 1] = { x = x, y = y, dx = math.cos(angle), dy = math.sin(angle), speed = fast }
end

--- Drop every shot that would ever enter the corridor, then mark the opening:
-- the moment and place where the route meets the wall.
local function open(c, e, v, meet)
    local route, kept = c.plan.route, {}
    Machines.finish(c, e, v)
    local origin, frames = v(c, "flowClock", e.time), {}
    local t = e.time
    while t <= e.stop do
        local x, y = Route.at(route, t)
        frames[#frames + 1] = { time = t, clock = v(c, "flowClock", t), x = x, y = y }
        t = t + 1 / 30
    end
    local wide = route.width * route.width
    for _, b in ipairs(e.shots) do
        local free = true
        for _, f in ipairs(frames) do
            if f.clock >= b.out then
                break
            end
            local far = b.speed * (f.clock - origin)
            if (b.x + b.dx * far - f.x) ^ 2 + (b.y + b.dy * far - f.y) ^ 2 < wide then
                free = false
                break
            end
        end
        if free then
            kept[#kept + 1] = b
        end
    end
    e.shots = kept
    for _, f in ipairs(frames) do
        if meet(f.x, f.y, f.clock - origin) then
            e.gate = { x = f.x, y = f.y, time = f.time, size = route.width }
            break
        end
    end
    return e
end

local function ring(c, q, v, kind, ox, oy, radius)
    local e = Machines.event(q, kind)
    e.shots, e.from = {}, { ox, oy, radius }
    local x, y = Route.at(c.plan.route, q.time + 1)
    local far = math.max(170, math.sqrt((x - ox) ^ 2 + (y - oy) ^ 2))
    local n = math.floor(2 * pi * far / spacing[q.star])
    local fast = speed(q)
    for row = 0, rows(q) - 1 do
        local r = radius - 27 * row
        for i = 0, n - 1 do
            local u = 2 * pi * (i + 0.5 * ((q.step + row) % 2)) / n
            shot(e, ox + r * math.cos(u), oy + r * math.sin(u), u, fast)
        end
    end
    return open(c, e, v, function(px, py, clock)
        return radius + fast * clock >= math.sqrt((px - ox) ^ 2 + (py - oy) ^ 2)
    end)
end

local build = {}
function build.turntable(c, q, v)
    return { ring(c, q, v, "groove", 640, 360, Machines.disc) }
end

--- One bar, one drum. The kick bursts a ring, the hats lower a curtain.
function build.drumkit(c, q, v)
    if q.drum == "kick" then
        local d = Machines.drums.kick
        return { ring(c, q, v, "kick", d[1], d[2], d[3]) }
    end
    local e, fast = Machines.event(q, "hat"), speed(q)
    e.shots = {}
    local n = math.floor(1152 / spacing[q.star])
    for row = 0, rows(q) - 1 do
        for i = 0, n do
            shot(e, 64 + 1152 * (i + 0.5 * (row % 2)) / n, 74 - 27 * row, pi / 2, fast)
        end
    end
    return { open(c, e, v, function(_, py, clock)
        return 74 + fast * clock >= py
    end) }
end

--- Columns slam upward everywhere except under the route.
function build.equalizer(c, q, v)
    local bars, route = Machines.event(q, "bars"), c.plan.route
    local n, width = Machines.columns, 1152 / Machines.columns
    bars.rects, bars.rise = {}, 0.09
    bars.hold = math.max(0.16, math.min(0.34, 0.5 * q.wait))
    bars.stop = q.time + bars.hold
    local lo, hi = math.huge, -math.huge
    for k = 0, 6 do
        local x = Route.at(route, q.time + bars.hold * k / 6)
        lo, hi = math.min(lo, x - route.width), math.max(hi, x + route.width)
    end
    local caps, fast = Machines.event(q, "caps"), speed(q)
    caps.shots = {}
    local first, last
    for i = 0, n - 1 do
        local x = 64 + i * width
        if x + width <= lo or x >= hi then
            local key = Machines.keys[i % #Machines.keys + 1]
            local h = 576 * math.min(0.94, 0.72 + 0.2 * v(c, key, q.time) + 0.04 * math.sin(i * 2 + q.step))
            bars.rects[#bars.rects + 1] = { x + 2, 648 - h, x + width - 2, 648 }
            shot(caps, x + width / 2, 648 - h, -pi / 2, fast)
        else
            first, last = first or i, i
        end
    end
    bars.safe = { first, last - first + 1 }
    local x, y = Route.at(route, q.time)
    bars.gate = { x = x, y = y, time = q.time, size = route.width }
    open(c, caps, v, function()
        return false
    end)
    return #caps.shots > 0 and { bars, caps } or { bars }
end

--- The body of the turntable and of the kick drum stay hot for the scene.
local function body(q)
    local d = q.machine == "turntable" and { 640, 360, Machines.disc }
        or q.machine == "drumkit" and Machines.drums.kick
    if not d then
        return nil
    end
    local e = Machines.event(q, "disc")
    e.disc, e.stop = d, q.scene.clear
    return e
end

function A.make(a, q, v)
    local list = build[q.machine](a.chart, q, v)
    if a.hot ~= q.scene then
        a.hot = q.scene
        list[#list + 1] = body(q)
    end
    for i, e in ipairs(list) do
        e.scored = i == 1
        e.life = e.stop - e.time
    end
    return list
end
return A
