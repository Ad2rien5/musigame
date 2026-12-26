-- The way out is written before any attack. It is a curve on the song clock:
-- the melody chooses the direction, energy and stars choose the distance.
local R = {}
local cos, sin, pi = math.cos, math.sin, math.pi
local atan = math.atan2 or math.atan
local function clamp(x, l, h)
    return math.max(l, math.min(h, x))
end

-- Half the width that attacks must leave open, from one to five stars.
R.width = { 95, 80, 68, 58, 50 }
-- Eased steps peak at pi/2 times their mean speed. 300 is 70% of the player's.
local pace = 300 / (pi / 2)
local reach = { 0.5, 0.6, 0.74, 0.88, 1 }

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

local function marks(bar)
    local list = { bar.beats[1] }
    for _, t in ipairs(bar.beats) do
        if t - list[#list] >= 0.85 and bar.stop - t >= 0.6 then
            list[#list + 1] = t
        end
    end
    return list
end

--- Returns eased waypoints. A returning phrase repeats its moves, mirrored.
function R.compose(c, scenes, star, v)
    local points, seen = {}, {}
    local x, y, last = 640, 500, scenes[1].time - 3
    points[1] = { time = last, x = x, y = y }
    for _, scene in ipairs(scenes) do
        local round = scene.machine == "turntable"
        local u = round and atan((y - 360) / 212, (x - 640) / 345) or clamp(x, 170, 1110)
        local moves = seen[scene.phase.id]
        local flip, n, heading = 1, 0, scene.index % 2 == 0 and 1 or -1
        if moves then
            moves.visits = moves.visits + 1
            flip = moves.visits % 2 == 0 and -1 or 1
        else
            moves = { visits = 1 }
            seen[scene.phase.id] = moves
        end
        for b, bar in ipairs(scene.bars) do
            for _, t in ipairs(marks(bar)) do
                local gap = t - last
                if gap > 0.3 then
                    n = n + 1
                    local rise = v(c, "pitch", t) - v(c, "pitch", t - gap)
                    local dir = moves[n] or (math.abs(rise) > 0.04 and (rise > 0 and 1 or -1) or heading)
                    moves[n] = dir
                    dir = dir * flip
                    local force = 0.45 + 0.3 * scene.phase.norm + 0.25 * v(c, "energy", t)
                    local step = math.max(85, pace * math.min(gap, 1.6) * reach[star] * math.min(1, force))
                    step = math.min(step, 0.95 * pace * gap)
                    if round then
                        u = u + dir * step / 290
                    else
                        if u + dir * step < 170 or u + dir * step > 1110 then
                            dir = -dir
                        end
                        u = clamp(u + dir * step, 170, 1110)
                    end
                    heading = dir * flip
                    local tx, ty = rooms[scene.machine](u, b % 2 == 0 and 1 or -1)
                    local dx, dy = tx - x, ty - y
                    local far = math.sqrt(dx * dx + dy * dy)
                    local k = math.min(1, pace * gap / math.max(1, far))
                    x, y, last = x + dx * k, y + dy * k, t
                    if k < 1 then
                        u = round and atan((y - 360) / 212, (x - 640) / 345) or x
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
