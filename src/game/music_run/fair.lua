local Shots = require("music_run.shots")
local Chamber = require("music_run.chamber")
-- Proof that a level can be survived. A search through space and time keeps
-- every place a player could have reached without being hit. Patterns are never
-- cut around a hidden way, so this is what shows that ways exist everywhere.
local F = {}
local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min
local size, wide, high = 24, 48, 24
local tick = 0.05
-- Share of the room that must stay reachable at every moment.
F.room = 0.3
F.cells = wide * high

--- Play one level without a player. `a` is a fresh run, `sim` the runtime.
-- Returns the smallest reachable share per bar, the moments without any way, the
-- average share, and how often somebody who never moves is hit in every cell.
-- Guesses follow the player, so they only count when `a.guesses` is set. Then they
-- all fall on the player of the run.
function F.measure(a, sim, make)
    local c, plan = a.chart, a.chart.plan
    local live, index, events = {}, 1, plan.events
    local here, count = {}, wide * high
    for i = 0, count - 1 do
        here[i] = true
    end
    local worst, lost, average, steps = {}, {}, 0, 0
    local stay, safe = {}, {}
    local t = plan.start
    while t < plan.finish do
        while events[index] and events[index].warningTime <= t do
            local q = events[index]
            if q.scene.style and (q.shot ~= "guess" or a.guesses) and q.time > plan.start then
                for _, e in ipairs(make(a, q, sim.value)) do
                    if e.kind ~= "disc" then
                        live[#live + 1] = e
                    end
                end
            end
            index = index + 1
        end
        local scene = require("music_run.orchestra").scene(plan, t)
        local blocked, calm = {}, sim.value(c, "hush", t) > 0.5
        for i = #live, 1, -1 do
            local e = live[i]
            if t > e.stop then
                table.remove(live, i)
            elseif t >= e.time and not calm then
                local h = sim.shape(c, e, t, true)
                if e.shots then
                    local r = (h.core or 7) + (e.show and 11 or 6)
                    for _, b in ipairs(h.shots) do
                        if Shots.live(h, b) then
                            local x, y = b.x + b.dx * h.distance - 64, b.y + b.dy * h.distance - 72
                            for row = max(0, ceil((y - r) / size - 0.5)), min(high - 1, floor((y + r) / size - 0.5)) do
                                for col = max(0, ceil((x - r) / size - 0.5)), min(wide - 1, floor((x + r) / size - 0.5)) do
                                    if
                                        ((col + 0.5) * size - x) ^ 2 + ((row + 0.5) * size - y) ^ 2
                                        < r * r
                                    then
                                        blocked[row * wide + col] = true
                                    end
                                end
                            end
                        end
                    end
                else
                    for cell = 0, count - 1 do
                        local x, y = 64 + (cell % wide + 0.5) * size, 72 + (floor(cell / wide) + 0.5) * size
                        if not blocked[cell] and sim.danger(e.kind, h, x, y, e.steps and 11 or 6) then
                            blocked[cell] = true
                        end
                    end
                end
            end
        end
        -- What lies behind the walls does not belong to the room. A room that just opened
        -- counts as large as it was, until somebody can have flown to its new corners.
        local w, h, r = Chamber.at(plan, t)
        local bw, bh, br = Chamber.least(plan, t - 0.9, t)
        local whole, room = w >= 576 and h >= 288 and r <= 0, count
        local behind = {}
        if not whole or bw < 576 or bh < 288 or br > 0 then
            room = 0
            for cell = 0, count - 1 do
                local x, y = 64 + (cell % wide + 0.5) * size, 72 + (floor(cell / wide) + 0.5) * size
                behind[cell] = not Chamber.inside(w, h, r, x, y, 2)
                room = room + ((not behind[cell] and Chamber.inside(bw, bh, br, x, y, 2)) and 1 or 0)
            end
        end
        for cell in pairs(blocked) do
            if not behind[cell] and t >= (safe[cell] or 0) then
                stay[cell], safe[cell] = (stay[cell] or 0) + 1, t + 2
            end
        end
        -- One cell per tick is about the speed of the ship.
        local after, n = {}, 0
        for cell = 0, count - 1 do
            if not blocked[cell] and not behind[cell] then
                local col = cell % wide
                if
                    here[cell]
                    or col > 0 and here[cell - 1]
                    or col < wide - 1 and here[cell + 1]
                    or here[cell - wide]
                    or here[cell + wide]
                then
                    after[cell], n = true, n + 1
                end
            end
        end
        if scene and scene.style then
            local bar = 1
            for b, x in ipairs(scene.bars) do
                bar = t >= x.time and b or bar
            end
            local key = scene.index * 1000 + bar
            local share = min(1, n / max(1, room))
            worst[key] = min(worst[key] or 1, share)
            average, steps = average + share, steps + 1
        end
        if n == 0 then
            lost[#lost + 1] = t
            for i = 0, count - 1 do
                after[i] = not blocked[i] and not behind[i] or nil
            end
        end
        here, t = after, t + tick
    end
    return worst, lost, average / max(1, steps), stay
end

return F
