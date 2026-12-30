local Shots = require("music_run.shots")
local Score = require("music_run.score")
local Report = require("music_run.report")
local Voices = require("music_run.voices")
local balance = require("music_run.balance")
local rule = balance.duel
-- There is one gauge. Close shots, steps in time, clean seconds and a fooled machine
-- all fill it. When it is full the ship strikes back on the beat by itself, and a
-- shield stays that takes one hit.
local P = { reach = 210, mercy = 150 }

function P.charge(a, amount)
    a.score.flow = math.min(100, a.score.flow + amount)
end

--- Take every live shot near a point out of the world, with its later parts.
function P.clear(a, shape, x, y, reach, before)
    local t, list = a.time, {}
    a.cleared = (a.cleared or 0) + 1
    for _, e in ipairs(a.active) do
        if e.shots and t >= e.time and not e.held and (not before or e.time < before) then
            local h = shape(a.chart, e, t, true)
            for i, b in ipairs(e.shots) do
                if Shots.live(h, h.shots[i]) and Shots.distance(h, h.shots[i], x, y) < reach * reach then
                    Voices.drop(b, h.clock)
                    local r = h.shots[i]
                    list[#list + 1] = { x = r.x + r.dx * h.distance, y = r.y + r.dy * h.distance }
                elseif before and not b.gone and h.clock < (b.from or 0) then
                    -- The rest of an old wave does not enter after the blast.
                    b.out, b.gone = h.clock, true
                end
            end
            e.projectedFrom = nil
        end
    end
    return list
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

--- Leave a mark of every hit for the result screen.
function P.note(a, hit)
    if hit then
        Report.mark(a, "hit", a.source)
    end
    P.at(a)
end

--- Deal damage. The machine changes its look at one and two thirds.
function P.deal(a, amount)
    local before, need = P.cracks(a)
    local i = P.at(a)
    if not i then
        return
    end
    local mine = a.memory.scenes[i]
    mine.dealt = (mine.dealt or 0) + amount
    local now = P.cracks(a)
    if math.floor(3 * math.min(now, need) / need) > math.floor(3 * math.min(before, need) / need) then
        a.cracked = a.time
    end
end

--- A clean scene gives one life back, on the harder modes only at a peak of the song.
function P.heal(a, scene)
    local heal = balance.show[a.chart.mode or "normal"].heal
    if (heal == "all" or heal == "peak" and scene.act == "peak") and a.hp > 0 and a.hp < balance.lives then
        a.hp, a.healed = a.hp + 1, a.time
    end
end

--- Every bar played without a hit gives a little power. A scene without one is
-- clean, which the song line and the result screen remember.
function P.bar(a, hit)
    local i, scene = P.at(a)
    if not i then
        return
    end
    local mine = a.memory.scenes[i]
    if hit then
        mine.spoiled = a.time
    end
    for b, bar in ipairs(scene.bars) do
        if b > (mine.bars or 0) and a.time >= bar.stop - 0.02 then
            mine.bars = b
            if a.from <= bar.time + 0.1 and (mine.spoiled or -9) < bar.time then
                -- Clean time fills the shield.
                P.charge(a, balance.duel.calm * (bar.stop - bar.time))
                local whole = b == #scene.bars
                    and (mine.spoiled or -9) < scene.time
                    and a.from <= scene.time + 0.1
                mine.clean = whole or mine.clean
                -- A long scene pays for every stretch without a hit, a short one at its end.
                local since = math.max(scene.time, a.from, mine.spoiled or 0, mine.healed or 0)
                if bar.stop - since >= balance.duel.stretch or whole and not mine.healed then
                    mine.healed = bar.stop
                    P.heal(a, scene)
                end
            end
        end
    end
end

-- The hit of a blow that is on its way.
local function land(a)
    local b = a.blow
    if b and not b.done then
        b.done = true
        P.deal(a, 1)
    end
end

--- A full gauge fires on the next beat and arrives on the one after it. The shots
-- nearby fly along. Before a drop it waits, because there it hits harder.
function P.counter(a, shape, scene)
    local b, t, plan = a.blow, a.time, a.chart.plan
    if b and t >= b.land then
        land(a)
    end
    local list, i = plan.beats, a.blowBeat or 1
    local crossed
    while list[i] and list[i] <= t do
        crossed, i = list[i], i + 1
    end
    a.blowBeat = i
    if
        not crossed
        or t - crossed > 0.05
        or a.score.flow < 100
        or b and not b.done
        or not scene
        or scene.special
        or a.frozen
        or a.hp <= 0
    then
        return
    end
    local stop = list[i]
    while stop and stop - t < rule.travel do
        i = i + 1
        stop = list[i]
    end
    if not stop or stop > scene.clear or a.time < plan.finale and stop > plan.finale then
        return
    end
    for _, at in ipairs(plan.blasts or {}) do
        if at > t and at - t < rule.wait then
            return
        end
    end
    local p = a.player
    local shots = P.clear(a, shape, p.x, p.y, rule.clear)
    a.score.flow, a.score.guard = 0, true
    a.score.points = a.score.points + (500 + 20 * #shots) * a.score.mult
    a.blows = (a.blows or 0) + 1
    a.blow = { time = t, land = stop, x = p.x, y = p.y, shots = shots, scene = scene }
    Report.mark(a, "blow")
end

--- When the song opens up, all collected power hits the machine at once and every
-- shot in the air turns into points.
function P.blast(a, shape)
    local list = a.chart.plan.blasts
    local i = a.blastIndex or 1
    while list and list[i] and list[i] <= a.time do
        if a.from <= list[i] + 0.01 then
            local power, p = a.score.flow, a.player
            local shots = P.clear(a, shape, p.x, p.y, 5000, list[i] - 0.05)
            a.score.points = a.score.points + (20 * #shots + 10 * power) * a.score.mult
            a.score.flow, a.score.guard = 0, a.score.guard or power >= 100 or nil
            P.deal(a, power / 100)
            Report.mark(a, "blast")
            a.blasts = (a.blasts or 0) + 1
            a.blast = { time = a.time, x = p.x, y = p.y, power = power, shots = shots }
        end
        i = i + 1
    end
    a.blastIndex = i
end

--- How many patterns were survived without a hit, and how many there were.
function P.clean(a)
    local n, scenes = 0, a.chart.plan.scenes or {}
    for i in ipairs(scenes) do
        n = n + (a.memory.scenes and a.memory.scenes[i] and a.memory.scenes[i].clean and 1 or 0)
    end
    return n, #scenes
end

function P.rescue(a, shape)
    local p, t = a.player, a.time
    if a.score.guard then
        a.score.guard = nil
    else
        a.score.flow = 0
    end
    local i = P.at(a)
    if i then
        a.memory.scenes[i].spoiled = t
    end
    Report.mark(a, "rescue", a.source)
    a.rescues, a.rescued = (a.rescues or 0) + 1, { x = p.x, y = p.y, time = t }
    a.immune = t + 1.2
    P.clear(a, shape, p.x, p.y, P.reach)
end

--- Damage taken so far, and how much breaks the machine. It lives in the run's
-- memory, so a checkpoint brings it back.
function P.cracks(a)
    local n = 0
    for _, s in ipairs(a.memory.scenes or {}) do
        n = n + (s.dealt or 0)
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

--- On the last beat of the climax a beaten machine falls apart.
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
    -- The last blow takes all the power that is left.
    land(a)
    P.deal(a, a.score.flow / 100)
    a.score.flow = 0
    local n, need = P.cracks(a)
    if n < need then
        return
    end
    Report.mark(a, "break")
    a.broken, m.broken = a.time, true
    a.score.points = a.score.points + 3000
    P.clear(a, shape, a.player.x, a.player.y, 5000)
    for _, e in ipairs(a.active) do
        if not e.shots and a.time >= e.time then
            e.stop = a.time
        end
    end
end

--- True when the hit was absorbed.
function P.absorb(a, shape)
    if a.score.flow < 100 and not a.score.guard or not (a.chart.plan and a.chart.plan.scenes) then
        Score.hit(a.score)
        if a.chart.plan and a.chart.plan.scenes then
            -- One mistake costs one life, never two in a row.
            P.clear(a, shape, a.player.x, a.player.y, P.mercy)
        end
        return false
    end
    P.rescue(a, shape)
    return true
end
return P
