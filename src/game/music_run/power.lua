local Shots = require("music_run.shots")
local Score = require("music_run.score")
-- A full Flow ring is one last-moment escape. It takes a hit for the player
-- and pushes nearby shots out of the world.
local P = { reach = 210 }

function P.rescue(a, shape)
    local p, t = a.player, a.time
    a.score.flow = 0
    a.rescues, a.rescued = (a.rescues or 0) + 1, { x = p.x, y = p.y, time = t }
    a.immune = t + 1.2
    for _, e in ipairs(a.active) do
        if e.shots and t >= e.time and not e.held then
            local h = shape(a.chart, e, t, true)
            for i, b in ipairs(e.shots) do
                if Shots.live(h, h.shots[i]) and Shots.distance(h, h.shots[i], p.x, p.y) < P.reach ^ 2 then
                    b.out, b.gone = h.clock, true
                end
            end
            for _, b in ipairs(e.shots) do
                if b.parent and b.parent.gone then
                    b.out, b.gone = -1, true
                end
            end
            e.projectedFrom = nil
        end
    end
end

--- True when the hit was absorbed.
function P.absorb(a, shape)
    if a.score.flow < 100 or not (a.chart.plan and a.chart.plan.scenes) then
        Score.hit(a.score)
        return false
    end
    P.rescue(a, shape)
    return true
end
return P
