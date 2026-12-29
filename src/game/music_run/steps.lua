local Impact = require("music_run.impact")
local Machines = require("music_run.machines")
-- What all strikes share: they land on a sound, hurt exactly where they are drawn
-- and never close the last way out.
local S = {}
local floor, max, min = math.floor, math.max, math.min
local left, top = 64, 72
S.pad = 11
S.rise = 0.05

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

--- Can the player still get through everything that is called and everything
-- that flies? A walk over the room at 60 percent of the ship's speed.
function S.escape(a, e, v)
    local list, stop = { e }, e and e.stop or a.time
    for _, o in ipairs(a.active) do
        if (o.steps or o.kind == "trap") and o ~= e then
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
            if o.shots and t >= o.time and t < o.stop then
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

return S
