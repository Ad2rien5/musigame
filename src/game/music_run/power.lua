local Shots = require("music_run.shots")
local Score = require("music_run.score")
local Report = require("music_run.report")
-- A full Flow ring is one last-moment escape. It takes a hit for the player
-- and pushes nearby shots out of the world.
local P = { reach = 210 }

--- Take every live shot near a point out of the world, with its later parts.
function P.clear(a, shape, x, y, reach)
    local t = a.time
    a.cleared = (a.cleared or 0) + 1
    for _, e in ipairs(a.active) do
        if e.shots and t >= e.time and not e.held then
            local h = shape(a.chart, e, t, true)
            for i, b in ipairs(e.shots) do
                if Shots.live(h, h.shots[i]) and Shots.distance(h, h.shots[i], x, y) < reach * reach then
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

--- The scene playing now, with its notes in the run's memory.
function P.at(a)
    local m, scenes = a.memory, a.chart.plan.scenes
    m.scenes = m.scenes or {}
    for i, s in ipairs(scenes) do
        m.scenes[i] = m.scenes[i] or {}
        if a.time < s.stop then
            return i, s
        end
    end
end

--- Note hits per scene. A scene hit once can no longer crack the machine.
function P.note(a, hit)
    if hit then
        Report.mark(a, "hit", a.source)
    end
    local i, scene = P.at(a)
    if not i then
        return
    end
    local mine = a.memory.scenes[i]
    mine.hit = mine.hit or hit
    if a.time >= scene.clear and not mine.hit and a.from <= scene.time + 0.1 and not mine.clean then
        mine.clean = true
        a.cracked = a.time
    end
end

function P.rescue(a, shape)
    local p, t = a.player, a.time
    a.score.flow = 0
    Report.mark(a, "rescue", a.source)
    a.rescues, a.rescued = (a.rescues or 0) + 1, { x = p.x, y = p.y, time = t }
    a.immune = t + 1.2
    P.clear(a, shape, p.x, p.y, P.reach)
end

--- An enemy blew up. The blast is on the player's side.
function P.trap(a, shape, x, y)
    local m, s = a.memory, a.score
    local worth = 500 * s.mult
    Report.mark(a, "trap")
    a.traps, a.trapped = (a.traps or 0) + 1, { x = x, y = y, time = a.time, points = worth }
    s.points, s.flow = s.points + worth, math.min(100, s.flow + 35)
    -- One scene can add one crack by traps, also after a retry.
    local i = P.at(a)
    if i then
        m.scenes[i].trap = true
    end
    P.clear(a, shape, x, y, 190)
end

--- Every scene finished without a hit cracks the machine, and so does a trap.
-- Both live in the run's memory, so a checkpoint brings them back.
function P.cracks(a)
    local m, n = a.memory, 0
    for _, s in ipairs(m.scenes or {}) do
        n = n + (s.clean and 1 or 0) + (s.trap and 1 or 0)
    end
    return n, a.chart.plan.toughness or math.huge
end

--- A checkpoint replays the scenes after it, so their notes start over.
function P.rewind(m, start)
    for i, s in ipairs(m.plan and m.plan.scenes or {}) do
        if m.scenes and s.time >= start - 0.1 then
            m.scenes[i] = {}
        end
    end
    for i = #(m.marks or {}), 1, -1 do
        if m.marks[i].time >= start then
            table.remove(m.marks, i)
        end
    end
end

--- On the last beat of the climax a cracked machine falls apart.
function P.finale(a, shape)
    local plan, m = a.chart.plan, a.memory
    if not plan.finale or a.finale or a.time < plan.finale then
        return
    end
    a.finale = true
    if a.from >= plan.finale then
        a.broken = m.broken and plan.finale
        return
    end
    local n, need = P.cracks(a)
    if n < need then
        return
    end
    Report.mark(a, "break")
    a.broken, m.broken = a.time, true
    a.score.points = a.score.points + 3000
    P.clear(a, shape, a.player.x, a.player.y, 5000)
    for _, e in ipairs(a.active) do
        if not e.shots and not e.swarm and a.time >= e.time then
            e.stop = a.time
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
