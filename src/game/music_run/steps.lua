local balance = require("music_run.balance")
local Impact = require("music_run.impact")
local Machines = require("music_run.machines")
-- Big strikes are the accents between the shots. Each machine has its own. It is
-- called in amber, lands exactly on a drum and always covers the player's place.
local S = {}
local floor, max, min, abs, pi = math.floor, math.max, math.min, math.abs, math.pi
local left, right, top, bottom = 64, 1216, 72, 648
S.pad = 11
S.rise = 0.05
S.immunity = 1.2

--- Is there really a new sound here? Nothing may land on silence.
function S.heard(c, t, v)
    for _, key in ipairs({ "kick", "snare", "drums", "bass", "other", "vocals" }) do
        for k = -1, 1 do
            local x = v(c, key, t + 0.04 * k)
            if x > 0.2 and x - v(c, key, t + 0.04 * k - 0.1) > 0.05 then
                return true
            end
        end
    end
    return false
end

-- The parts of every strike, the one on the player first and the farthest last.
local parts = {}
function parts.equalizer(e, q, p)
    e.close = q.lane == "snare"
    local n, from, size, at = 8, left, 144, p.x
    if e.close then
        n, from, at = 4, top, p.y
    end
    local lane = max(0, min(n - 1, floor((at - from) / size)))
    local list = {}
    for i = lane % 2, n - 1, 2 do
        local a, b = from + i * size, from + (i + 1) * size
        list[#list + 1] = { far = abs(i - lane), e.close and { left, a, right, b } or { a, top, b, bottom } }
    end
    return "rects", list
end
function parts.turntable(_, _, p)
    -- Four slices of the record, a quarter turn apart.
    local size = 2 * pi / Machines.slices
    local lane, list = floor((math.atan2 or math.atan)(p.y - 360, p.x - 640) / size), {}
    for k = 0, 3 do
        list[#list + 1] = { far = k % 2 == 1 and 1 or k, { (lane + 3 * k + 0.5) * size, 760 } }
    end
    return "wedges", list
end
function parts.drumkit(e, _, p)
    -- Two sticks cross where the player stands, and again at their sides.
    e.thick = 30
    local list = {}
    for k = -2, 2 do
        for side = -1, 1, 2 do
            list[#list + 1] = { far = abs(k), { p.x + 420 * k, p.y, math.cos(0.62), side * math.sin(0.62) } }
        end
    end
    return "lines", list
end
function parts.strings(e, _, p)
    e.thick = 40
    local lane, list = max(0, min(5, floor((p.y - top) / 96))), {}
    for i = lane % 2, 5, 2 do
        list[#list + 1] = { far = abs(i - lane), { 640, top + 96 * i + 48, 0, 1 } }
    end
    return "lines", list
end
function parts.lasers(e, _, p)
    -- The lamps swing to one angle, and one of them has the player in its light.
    e.thick, e.hold = 32, 0.3
    local best
    for i, x in ipairs(Machines.lamps) do
        local far = abs(abs(p.x - x) - 0.35 * (p.y - top))
        best = (not best or far < best.far) and { i = i, far = far } or best
    end
    local u, list = (math.atan2 or math.atan)(p.y - top, p.x - Machines.lamps[best.i]), {}
    for i, x in ipairs(Machines.lamps) do
        list[#list + 1] = { far = abs(i - best.i), { x, top, u, 0 } }
    end
    return "beams", list
end

--- Can the player still get through everything that is called and everything
-- that flies? A walk over the room at 60 percent of the ship's speed.
function S.escape(a, e, v)
    local list, stop = { e }, e and e.stop or a.time
    for _, o in ipairs(a.active) do
        if o.steps and o ~= e then
            list[#list + 1], stop = o, max(stop, o.stop)
        end
    end
    local cell = 24
    local tick = cell / (0.6 * 430)
    local wide, high = 48, 24
    local col = max(0, min(wide - 1, floor((a.player.x - left) / cell)))
    local row = max(0, min(high - 1, floor((a.player.y - top) / cell)))
    local here, t = { [row * wide + col] = true }, a.time
    while t < stop do
        t = t + tick
        local shapes, shut = {}, {}
        for _, o in ipairs(list) do
            if t > o.time - tick and t < o.stop + tick then
                shapes[#shapes + 1] = Machines.shape(o, max(o.time + S.rise, min(o.stop, t)))
            end
        end
        for _, o in ipairs(a.active) do
            if o.jump and t >= o.time and t < o.stop then
                local h, r = Impact.shape(a.chart, o, t, v, true), o.core + S.pad
                for _, b in ipairs(h.shots) do
                    if h.clock < b.out and h.clock >= (b.from or 0) then
                        local x, y = b.x + b.dx * h.distance - left, b.y + b.dy * h.distance - top
                        for j = max(0, floor((y - r) / cell)), min(high - 1, floor((y + r) / cell)) do
                            for i = max(0, floor((x - r) / cell)), min(wide - 1, floor((x + r) / cell)) do
                                if ((i + 0.5) * cell - x) ^ 2 + ((j + 0.5) * cell - y) ^ 2 < r * r then
                                    shut[j * wide + i] = true
                                end
                            end
                        end
                    end
                end
            end
        end
        local after, any = {}, false
        local function visit(i)
            if after[i] == nil then
                local x, y = left + (i % wide + 0.5) * cell, top + (floor(i / wide) + 0.5) * cell
                local free = not shut[i]
                for _, h in ipairs(shapes) do
                    free = free and not Machines.danger(h, x, y, S.pad)
                end
                after[i], any = free, any or free
            end
        end
        for i, alive in pairs(here) do
            if alive then
                local x = i % wide
                visit(i)
                if x > 0 then
                    visit(i - 1)
                end
                if x < wide - 1 then
                    visit(i + 1)
                end
                if i >= wide then
                    visit(i - wide)
                end
                if i < wide * (high - 1) then
                    visit(i + wide)
                end
            end
        end
        if not any then
            return false
        end
        here = after
    end
    return true
end

--- Lock one strike to where the player stands now. It never moves afterwards.
function S.make(a, q, v)
    local e = Machines.event(q, "step")
    e.steps, e.round, e.scored, e.lane = true, true, true, q.lane
    e.impactTime, e.rise = q.impactTime, S.rise
    e.stop = q.impactTime + balance.jumps[a.chart.mode or "normal"].hold
    local kind, list = parts[q.machine](e, q, a.player)
    -- Too much at once: the parts farthest from the player go first.
    for far = 8, 0, -1 do
        e[kind] = {}
        for _, x in ipairs(list) do
            if x.far <= far then
                e[kind][#e[kind] + 1] = x[1]
            end
        end
        if S.escape(a, e, v) then
            return e
        end
    end
    a.stats.skipped = a.stats.skipped + 1
end

return S
