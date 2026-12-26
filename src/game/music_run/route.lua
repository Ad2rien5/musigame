-- The way out is written before any attack. It is a curve on the song clock:
-- the melody chooses the direction, energy and stars choose the distance.
local R = {}
local cos, sin, pi = math.cos, math.sin, math.pi
local atan = math.atan2 or math.atan
local function clamp(x, l, h)
    return math.max(l, math.min(h, x))
end

-- Half the width that attacks must leave open, from one to five stars.
R.width = { 95, 82, 72, 64, 55 }
-- Eased steps peak at pi/2 times their mean speed. 300 is 70% of the player's.
local pace = 300 / (pi / 2)
local reach = { 0.5, 0.58, 0.68, 0.76, 0.88 }

-- Every machine shapes the room: an orbit around the record, a line elsewhere.
local rooms = {}
function rooms.turntable(u)
    return 640 + 345 * cos(u), 360 + 212 * sin(u)
end
function rooms.equalizer(u, side)
    return u, 420 + 60 * side
end
function rooms.drumkit(u, side)
    return u, 490 + 60 * side
end
function rooms.strings(u, side)
    return 640 + 210 * side, u
end
function rooms.lasers(u, side)
    return u, 490 + 50 * side
end
function rooms.cover(u, side)
    return u, 480 + 60 * side
end
function rooms.spot(u, side)
    return u, 360 + 130 * side
end
function rooms.rush(u, side)
    return 380 + 30 * side, u
end

local function marks(bar, space)
    local list = { bar.beats[1] }
    for _, t in ipairs(bar.beats) do
        if t - list[#list] >= space and bar.stop - t >= 0.6 then
            list[#list + 1] = t
        end
    end
    return list
end

--- A second way through every scene that plays a groove. It mirrors the first
-- one and runs closer to the machine: narrower, but it pays more.
function R.second(scenes, route)
    local points, j = {}, 1
    for i, p in ipairs(route.points) do
        while scenes[j + 1] and scenes[j].stop <= p.time do
            j = j + 1
        end
        local lift = scenes[j].groove and (scenes[j].machine == "drumkit" and 150 or 110)
        local x, y = p.x, p.y
        if lift then
            x, y = 1280 - p.x, p.y - lift
        end
        local old = points[i - 1]
        if old then
            local dx, dy = x - old.x, y - old.y
            local k = math.min(1, 1.1 * pace * (p.time - old.time) / math.max(1, math.sqrt(dx * dx + dy * dy)))
            x, y = old.x + dx * k, old.y + dy * k
        end
        points[i] = { time = p.time, x = x, y = y }
    end
    return { points = points, width = 0.72 * route.width }
end

--- Returns eased waypoints. A rising melody always leads the
-- same way and a returning phrase repeats its moves, so the ear can learn it.
function R.compose(c, scenes, star, v)
    local points, seen = {}, {}
    local x, y, last = 640, 500, scenes[1].time - 3
    points[1] = { time = last, x = x, y = y }
    for _, scene in ipairs(scenes) do
        local round = scene.machine == "turntable"
        local flying = scene.machine == "rush"
        local upright = flying or scene.machine == "strings"
        local low, high = upright and 175 or 170, upright and 545 or 1110
        local u = round and atan((y - 360) / 212, (x - 640) / 345) or clamp(upright and y or x, low, high)
        local moves = seen[scene.phase.id]
        local n, heading = 0, scene.index % 2 == 0 and 1 or -1
        if not moves then
            moves = {}
            seen[scene.phase.id] = moves
        end
        for b, bar in ipairs(scene.bars) do
            for _, t in ipairs(marks(bar, scene.machine == "rush" and 0.8 or 0.85 + 0.75 * (1 - scene.heat))) do
                local gap = t - last
                if gap > 0.3 then
                    n = n + 1
                    local rise = v(c, "pitch", t) - v(c, "pitch", t - gap)
                    local dir = moves[n] or (math.abs(rise) > 0.04 and (rise > 0 and 1 or -1) or heading) * (scene.mirror and -1 or 1)
                    moves[n] = dir
                    local force = flying and 1.25 or 0.35 + 0.65 * v(c, "heat", t)
                    local step = math.max(scene.machine == "strings" and 105 or 70, pace * math.min(gap, 1.6) * math.min(0.95, reach[star] * math.min(flying and 1.25 or 1, force)))
                    step = math.min(step, 0.95 * pace * gap)
                    if round then
                        u = u + dir * step / 290
                    else
                        if u + dir * step < low or u + dir * step > high then
                            dir = -dir
                        end
                        u = clamp(u + dir * step, low, high)
                    end
                    heading = dir
                    local tx, ty = rooms[scene.machine](u, b % 2 == 0 and 1 or -1)
                    local dx, dy = tx - x, ty - y
                    local far = math.sqrt(dx * dx + dy * dy)
                    local k = math.min(1, pace * gap / math.max(1, far))
                    x, y, last = x + dx * k, y + dy * k, t
                    if k < 1 then
                        u = round and atan((y - 360) / 212, (x - 640) / 345) or upright and y or x
                    end
                    points[#points + 1] = { time = t, x = x, y = y }
                end
            end
        end
    end
    return { points = points, width = R.width[star] }
end

function R.at(route, t)
    local p = route.points
    local lo, hi = 1, #p
    if t <= p[1].time then
        return p[1].x, p[1].y
    elseif t >= p[hi].time then
        return p[hi].x, p[hi].y
    end
    while hi - lo > 1 do
        local mid = math.floor((lo + hi) / 2)
        if p[mid].time <= t then
            lo = mid
        else
            hi = mid
        end
    end
    local a, b = p[lo], p[hi]
    local k = 0.5 - 0.5 * cos(pi * (t - a.time) / (b.time - a.time))
    return a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k
end
return R
