local balance = require("music_run.balance")
-- The room breathes with the song. A quiet opening is a small room, a verse has a shape of
-- its own, the walls step in before a chorus and it opens on the first beat. The walls
-- never hurt, they only hold the ship, and they move slower than it flies.
-- A room is half its width, half its height and how round it is, always around the middle.
local C = {}
local max, min, abs, floor, ceil, sqrt = math.max, math.min, math.abs, math.floor, math.ceil, math.sqrt
local midX, midY = 640, 360
local full = { 576, 288, 0 }
C.full = full

-- What the three kinds of a verse look like. A low song gets a hall, a song that sings or
-- plays gets a tower, and one between both a plain room.
local kinds = { hall = { 560, 196, 0 }, tower = { 330, 288, 0 }, room = { 430, 228, 0 } }
local ring = { 420, 288, 1 }

--- Which of them fits a scene. The scales are leveled on 46 songs of many kinds.
function C.kind(c, scene, v)
    local low, high, n = 0, 0, 0
    for t = scene.time, scene.stop, 0.2 do
        low = low + v(c, "bass", t) + v(c, "drums", t)
        high = high + v(c, "vocals", t) + v(c, "other", t)
        n = n + 1
    end
    local share = low / max(1e-6, low + high)
    return share > balance.chamber.low and "hall" or share < balance.chamber.high and "tower" or "room"
end

-- A softer mode keeps its rooms wider.
local function soften(room, soft)
    local out = {}
    for i = 1, 2 do
        out[i] = floor(room[i] + (full[i] - room[i]) * soft + 0.5)
    end
    out[3] = room[3]
    return out
end

local function same(a, b)
    return a[1] == b[1] and a[2] == b[2] and a[3] == b[3]
end

--- The hot scene with the strongest drums and bass is round. The first chorus opens the
-- whole window, because that is the moment everybody waits for.
local function drop(c, scenes, last, v)
    local list, best, most = {}, nil, -1
    for _, s in ipairs(scenes) do
        if s.style.name == "chorus" and not s.special and s ~= last then
            list[#list + 1] = s
        end
    end
    for i = 2, #list do
        local s, sum, n = list[i], 0, 0
        for t = s.time, s.stop, 0.2 do
            sum, n = sum + v(c, "kick", t) + v(c, "bass", t), n + 1
        end
        if sum / n > most then
            best, most = s, sum / n
        end
    end
    return best
end

--- Write all rooms of a song. Every key starts on a sound and says how the walls get there.
function C.compose(c, plan, v)
    local rule, scenes = balance.chamber, plan.scenes
    local soft = rule.soft[c.mode or "normal"]
    local keys, now = {}, nil
    local function go(time, room, beats, small)
        room = soften(room, soft)
        if not now then
            keys[1], now = { time = -1e9, stop = -1e9, from = room, to = room, count = 1, beats = {} }, room
            return
        elseif same(room, now) then
            return
        end
        local far = max(now[1] - room[1], now[2] - room[2], 0)
        -- Walls that come closer take one step per beat. Walls that open fly away at once.
        local count, times = max(1, ceil(far / rule.step)), {}
        for _, t in ipairs(far > 0 and beats or {}) do
            if t >= time - 0.02 and #times < count then
                times[#times + 1] = t
            end
        end
        while #times < count do
            times[#times + 1] = #times == 0 and time or times[#times] + (plan.beat or 0.5)
        end
        keys[#keys + 1] = {
            time = times[1],
            stop = times[#times] + rule.move,
            beats = times,
            count = count,
            from = now,
            to = room,
            small = small,
        }
        now = room
    end
    local round = drop(c, scenes, plan.last, v)
    for i, s in ipairs(scenes) do
        local loud, after = s.style.name == "chorus", scenes[i + 1]
        local beats = {}
        for _, bar in ipairs(s.bars) do
            for _, t in ipairs(bar.beats) do
                beats[#beats + 1] = t
            end
        end
        if s.special then
            -- Gates, blocks and the light need the whole width.
            go(s.time, full)
        elseif s == plan.last and i > 1 and #s.bars >= 8 then
            -- The finale runs through all of them once more.
            local quarter = #s.bars / 4
            for k, room in ipairs({ full, kinds[C.kind(c, s, v)], ring, full }) do
                go(s.bars[floor((k - 1) * quarter) + 1].time, room, beats)
            end
        elseif loud then
            go(s.time, s == round and ring or full, beats)
        else
            local room = s.act == "meet" and rule.intro
                or s.act == "breathe" and rule.breathe
                or kinds[C.kind(c, s, v)]
            go(s.time, room, beats)
            local hot = after and after.style.name == "chorus" and not after.special
            local n = min(rule.bars, floor(#s.bars / 3))
            for k = 1, hot and n or 0 do
                local at = s.bars[#s.bars - n + k].time
                -- The walls of the scene itself have to stand first.
                if at > keys[#keys].stop + 0.3 then
                    go(at, {
                        max(rule.least[1], room[1] - k * rule.close[1]),
                        max(rule.least[2], room[2] - k * rule.close[2]),
                        room[3],
                    }, beats, true)
                end
            end
        end
    end
    plan.chamber = keys
    return keys
end

local function key(list, t)
    local i = list.at or 1
    if not list[i] or list[i].time > t then
        i = 1
    end
    while list[i + 1] and list[i + 1].time <= t do
        i = i + 1
    end
    list.at = i
    return list[i]
end

--- Half the width, half the height and the roundness of the room at a moment.
function C.at(plan, t)
    local list = plan.chamber
    if not list or not list[1] then
        return 576, 288, 0
    end
    local k = key(list, t)
    local b = k.to
    if t >= k.stop then
        return b[1], b[2], b[3]
    end
    local a, u, n = k.from, 0, k.count
    for i = 1, n do
        local x = min(1, max(0, (t - k.beats[i]) / balance.chamber.move))
        u = u + x * x * (3 - 2 * x) / n
    end
    return a[1] + (b[1] - a[1]) * u, a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u
end

--- How fresh the last step of the walls is, from 0 to 1.
function C.moving(plan, t)
    local list, last = plan.chamber, nil
    if not list or not list[1] then
        return 0
    end
    for _, at in ipairs(key(list, t).beats) do
        last = at <= t and at or last
    end
    return last and max(0, 1 - (t - last) / 0.45) or 0
end

--- The smallest room between two moments. A way through has to lie in all of them.
function C.least(plan, from, to)
    local w, h, r = C.at(plan, from)
    for _, k in ipairs(plan.chamber or {}) do
        if k.time > from and k.time < to then
            w, h, r = min(w, k.to[1]), min(h, k.to[2]), max(r, k.to[3])
        end
    end
    return w, h, r
end

--- The next room and how close it is, from 0 to 1, during the bar before it.
function C.coming(plan, t)
    local list = plan.chamber
    if not list or not list[1] then
        return
    end
    local ahead = max(1.2, min(2.4, 4 * (plan.beat or 0.5)))
    key(list, t)
    for i = list.at + 1, #list do
        local k = list[i]
        if k.time - t > ahead then
            return
        elseif not k.small then
            return k.to, 1 - (k.time - t) / ahead
        end
    end
end

--- Is a place inside a room? `pad` is how far it has to stay away from the wall.
function C.inside(w, h, r, x, y, pad)
    w, h = w - (pad or 0), h - (pad or 0)
    local dx, dy = abs(x - midX), abs(y - midY)
    if dx > w or dy > h then
        return false
    elseif r <= 0 then
        return true
    end
    local a, b = r * w, r * h
    local u, v = dx - w + a, dy - h + b
    return u <= 0 or v <= 0 or (u / a) ^ 2 + (v / b) ^ 2 <= 1
end

--- The closest place inside. The ship slides along a wall and never sticks to it.
function C.hold(w, h, r, x, y, pad)
    w, h = w - pad, h - pad
    local dx, dy = max(-w, min(w, x - midX)), max(-h, min(h, y - midY))
    if r > 0 then
        local a, b = r * w, r * h
        local u, v = abs(dx) - w + a, abs(dy) - h + b
        if u > 0 and v > 0 then
            local far = sqrt((u / a) ^ 2 + (v / b) ^ 2)
            if far > 1 then
                dx = (dx < 0 and -1 or 1) * (w - a + u / far)
                dy = (dy < 0 and -1 or 1) * (h - b + v / far)
            end
        end
    end
    return midX + dx, midY + dy
end

--- The wall as a list of points, for drawing.
function C.outline(w, h, r, out)
    out = out or {}
    r = max(r, 0.04)
    local n = 0
    for corner = 0, 3 do
        local sx, sy = (corner == 0 or corner == 3) and 1 or -1, corner < 2 and 1 or -1
        for i = 0, 12 do
            local u = (corner + i / 12) * math.pi / 2
            out[n + 1] = midX + sx * (1 - r) * w + r * w * math.cos(u)
            out[n + 2] = midY + sy * (1 - r) * h + r * h * math.sin(u)
            n = n + 2
        end
    end
    return out
end

return C
