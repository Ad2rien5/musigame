local Impact = require("music_run.impact")
local Machines = require("music_run.machines")
local Chamber = require("music_run.chamber")
-- What all strikes share: they land on a sound, hurt exactly where they are drawn
-- and never close the last way out.
local S = {}
local floor, max, min = math.floor, math.max, math.min
local left, top = 64, 72
S.pad = 11
S.rise = 0.05

--- Is there really a new sound here? Nothing may land on silence.
function S.heard(c, t, v)
    for _, key in ipairs({ "kick", "snare", "drums", "bass", "other", "vocals", "played" }) do
        for k = -1, 1 do
            local x = v(c, key, t + 0.04 * k)
            if x > 0.2 and x - v(c, key, t + 0.04 * k - 0.1) > 0.05 then
                return true
            end
        end
    end
    return false
end

-- The room as squares. The tables are used again for every search, so a search leaves no
-- garbage behind and never costs a picture.
local cell, wide, high = 24, 48, 24
local inside = Chamber.inside
-- A square counts when the ship can reach its middle, give or take a few pixels.
S.rim = 2
local middle, near, shut, closed, stamp = { x = {}, y = {} }, {}, {}, {}, 0
for i = 0, wide * high - 1 do
    middle.x[i] = left + (i % wide + 0.5) * cell
    middle.y[i] = top + (floor(i / wide) + 0.5) * cell
    local x, list = i % wide, {}
    list[#list + 1] = x > 0 and i - 1 or nil
    list[#list + 1] = x < wide - 1 and i + 1 or nil
    list[#list + 1] = i >= wide and i - wide or nil
    list[#list + 1] = i < wide * (high - 1) and i + wide or nil
    near[i], shut[i] = list, 0
end
local function bar(i)
    if shut[i] ~= stamp then
        shut[i] = stamp
        closed[#closed + 1] = i
    end
end

--- Close the squares inside a box that a shape touches.
local function close(h, x1, y1, x2, y2)
    for row = max(0, floor((y1 - top) / cell)), min(high - 1, floor((y2 - top) / cell)) do
        for i = row * wide + max(0, floor((x1 - left) / cell)), row * wide + min(wide - 1, floor((x2 - left) / cell)) do
            if shut[i] ~= stamp and Machines.danger(h, middle.x[i], middle.y[i], S.pad) then
                bar(i)
            end
        end
    end
end

--- Small shapes are written into the room at once. The others are asked square by square.
local function write(h)
    local pad = S.pad
    if h.disc then
        local x, y, r = h.disc[1], h.disc[2], h.disc[3] + pad
        close(h, x - r, y - r, x + r, y + r)
    elseif h.claw then
        local d = h.claw
        local r = d[5] + pad
        close(h, min(d[1], d[3]) - r, min(d[2], d[4]) - r, max(d[1], d[3]) + r, max(d[2], d[4]) + r)
    elseif h.rects then
        for _, r in ipairs(h.rects) do
            close(h, r[1] - pad, r[2] - pad, r[3] + pad, r[4] + pad)
        end
    else
        return h
    end
end

--- Shots close the squares they cover. Only those count that somebody can have reached by
-- now, between the columns `c1` to `c2` and the rows `r1` to `r2`.
local function fly(h, r, c1, c2, r1, r2)
    local clock, far, reach = h.clock, h.distance, r * r
    local x1, x2 = left + c1 * cell - r, left + (c2 + 1) * cell + r
    local y1, y2 = top + r1 * cell - r, top + (r2 + 1) * cell + r
    local mx, my, shots = middle.x, middle.y, h.shots
    for k = 1, #shots do
        local b = shots[k]
        local x = b.x + b.dx * far
        if x > x1 and x < x2 then
            local y = b.y + b.dy * far
            if y > y1 and y < y2 and clock < b.out and clock >= (b.from or 0) then
                local from, to = max(c1, floor((x - left - r) / cell)), min(c2, floor((x - left + r) / cell))
                for row = max(r1, floor((y - top - r) / cell)), min(r2, floor((y - top + r) / cell)) do
                    for i = row * wide + from, row * wide + to do
                        if (mx[i] - x) ^ 2 + (my[i] - y) ^ 2 < reach then
                            bar(i)
                        end
                    end
                end
            end
        end
    end
end

--- Can the player still get through everything that is called and everything
-- that flies? A walk over the room at 60 percent of the ship's speed. It keeps every place
-- somebody could be. From step to step only the rim of these places changes, so only
-- the rim is looked at.
function S.escape(a, e, v)
    local list, stop = { e }, e and e.stop or a.time
    for _, o in ipairs(a.active) do
        if (o.steps or o.kind == "trap") and o ~= e then
            list[#list + 1], stop = o, max(stop, o.stop)
        end
    end
    local tick = cell / (0.6 * 430)
    local col = max(0, min(wide - 1, floor((a.player.x - left) / cell)))
    local row = max(0, min(high - 1, floor((a.player.y - top) / cell)))
    local home, count, t = row * wide + col, 1, a.time
    -- `rim` are places nobody can be right now but maybe after the next step.
    local alive, rim, listed = { [home] = true }, {}, {}
    local function watch(i)
        if not listed[i] then
            listed[i] = true
            rim[#rim + 1] = i
        end
    end
    for _, i in ipairs(near[home]) do
        watch(i)
    end
    local far = 0
    while t < stop do
        t, stamp, closed, far = t + tick, stamp + 1, {}, far + 1
        local w, h, r = Chamber.at(a.chart.plan, t)
        local whole = w >= 576 and h >= 288 and r <= 0
        local shapes = {}
        for _, o in ipairs(list) do
            if t > o.time - tick and t < o.stop + tick then
                shapes[#shapes + 1] = write(Machines.shape(o, max(o.time + S.rise, min(o.stop, t))))
            end
        end
        for _, o in ipairs(a.active) do
            if o.shots and t >= o.time and t < o.stop then
                fly(
                    Impact.shape(a.chart, o, t, v, true),
                    o.core + S.pad,
                    max(0, col - far),
                    min(wide - 1, col + far),
                    max(0, row - far),
                    min(high - 1, row + far)
                )
            end
        end
        -- Who can step to a new place, while the old places still count?
        local born, kept = {}, 0
        for k = 1, #rim do
            local i = rim[k]
            local open = shut[i] ~= stamp and (whole or inside(w, h, r, middle.x[i], middle.y[i], S.rim))
            if open then
                open = false
                for _, j in ipairs(near[i]) do
                    open = open or alive[j]
                end
            end
            for j = 1, open and #shapes or 0 do
                open = open and not Machines.danger(shapes[j], middle.x[i], middle.y[i], S.pad)
            end
            if open then
                born[#born + 1], listed[i] = i, nil
            else
                kept = kept + 1
                rim[kept] = i
            end
        end
        for k = #rim, kept + 1, -1 do
            rim[k] = nil
        end
        if not whole then
            -- Walls that come closer push everybody along, so the places behind them are gone.
            for i in pairs(alive) do
                if shut[i] ~= stamp and not inside(w, h, r, middle.x[i], middle.y[i], S.rim) then
                    bar(i)
                end
            end
        end
        if #shapes > 0 then
            for i in pairs(alive) do
                for _, shape in ipairs(shapes) do
                    if shut[i] ~= stamp and Machines.danger(shape, middle.x[i], middle.y[i], S.pad) then
                        bar(i)
                    end
                end
            end
        end
        for _, i in ipairs(closed) do
            if alive[i] then
                alive[i], count = nil, count - 1
                watch(i)
            end
        end
        for _, i in ipairs(born) do
            alive[i], count = true, count + 1
        end
        for _, i in ipairs(born) do
            for _, j in ipairs(near[i]) do
                if not alive[j] then
                    watch(j)
                end
            end
        end
        if count == 0 then
            return false
        end
    end
    return true
end

return S
