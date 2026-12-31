local Shots = require("music_run.shots")
local Score = require("music_run.score")
local Report = require("music_run.report")
local Voices = require("music_run.voices")
local balance = require("music_run.balance")
local rule = balance.duel
-- There is one gauge, and the music fills it: every beat adds a step while the player
-- is not hit. Close shots and a fooled machine add a little on top. A full one belongs
-- to the player: strike the machine with Space, twice as hard on the
-- beat, keep it as a shield for one hit, or save it for the next drop.
local P = { reach = 210, mercy = 150 }

function P.charge(a, amount)
    a.score.flow = math.min(100, a.score.flow + amount)
end

--- Take every live shot near a point out of the world, with its later parts.
function P.clear(a, shape, x, y, reach, before)
    local t, list = a.time, {}
    a.cleared = (a.cleared or 0) + 1
    for _, e in ipairs(a.active) do
        if e.shots and t >= e.time and (not before or e.time < before) then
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

--- A clean scene gives one life back, on Hell only at a peak of the song.
function P.heal(a, scene)
    local heal = balance.show[a.chart.mode or "normal"].heal
    if (heal == "all" or heal == "peak" and scene.act == "peak") and a.hp > 0 and a.hp < balance.lives then
        a.hp, a.healed = a.hp + 1, a.time
    end
end

--- Every beat that sounds fills the ring. A hit takes nothing away, the ring only
-- waits for a bar. So dodging is all it takes, and nobody has to look for danger.
function P.fill(a, hit)
    local plan, t = a.chart.plan, a.time
    local beats, i = plan.beats, a.fillAt
    if not i then
        local _, _, low = P.beats(plan, a.from)
        i = low
    end
    a.stalled = hit and t or a.stalled
    while beats[i] and beats[i] <= t do
        local long = math.min(beats[i] - (beats[i - 1] or beats[i] - plan.beat), 2 * plan.beat)
        if not a.frozen and t - (a.stalled or -99) >= 4 * plan.beat then
            P.charge(a, 100 * long / rule.fill)
            a.filled, a.fills = t, (a.fills or 0) + 1
        end
        i = i + 1
    end
    a.fillAt = i
end

--- Keep a scene without a hit for the song line and the result screen, and give a life
-- back for a long stretch of them.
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
                local whole = b == #scene.bars
                    and (mine.spoiled or -9) < scene.time
                    and a.from <= scene.time + 0.1
                mine.clean = whole or mine.clean
                -- A long scene pays for every stretch without a hit, a short one at its end.
                local since = math.max(scene.time, a.from, mine.spoiled or 0, mine.healed or 0)
                if
                    bar.stop - since >= balance.duel.stretch[a.chart.mode or "normal"]
                    or whole and not mine.healed
                then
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
        P.deal(a, b.perfect and 2 or 1)
    end
end

--- The beats around a moment of the song.
function P.beats(plan, t)
    local list = plan.beats
    local low, high = 1, #list + 1
    while low < high do
        local mid = math.floor((low + high) / 2)
        if list[mid] <= t then
            low = mid + 1
        else
            high = mid
        end
    end
    return list[low - 1], list[low], low
end

--- How far from a beat a press still counts as on it. Fast songs stay a matter of rhythm.
function P.window(a)
    return math.min(rule.window[a.chart.mode or "normal"], 0.3 * (a.chart.plan.beat or 0.5))
end

--- The player strikes. The blow leaves at once, takes the shots nearby along and
-- arrives on a beat. Without a full gauge nothing happens.
function P.strike(a, shape)
    local b, t, plan = a.blow, a.time, a.chart.plan
    if a.score.flow < 100 or a.hp <= 0 or b and not b.done then
        return false
    end
    local before, after, i = P.beats(plan, t)
    local off = math.min(before and t - before or 9, after and after - t or 9)
    while plan.beats[i] and plan.beats[i] - t < rule.travel do
        i = i + 1
    end
    local perfect, p = off <= P.window(a), a.player
    local shots = P.clear(a, shape, p.x, p.y, rule.clear)
    a.score.flow = 0
    a.score.points = a.score.points + ((perfect and 1000 or 500) + 20 * #shots) * a.score.mult
    a.blows, a.perfects = (a.blows or 0) + 1, (a.perfects or 0) + (perfect and 1 or 0)
    a.blow = {
        time = t,
        land = plan.beats[i] or t + rule.travel,
        x = p.x,
        y = p.y,
        shots = shots,
        scene = require("music_run.orchestra").scene(plan, t) or plan.last,
        perfect = perfect,
    }
    Report.mark(a, "blow")
    return true
end

--- A blow hits the machine when its beat comes.
function P.arrive(a)
    if a.blow and a.time >= a.blow.land then
        land(a)
    end
end

-- What a gauge is worth when the song opens up. A full one was saved, so it counts twice.
local function worth(flow)
    return flow >= 100 and 2 or flow / 100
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
            a.score.flow = 0
            P.deal(a, worth(power))
            Report.mark(a, "blast")
            a.blasts, a.full = (a.blasts or 0) + 1, (a.full or 0) + (power >= 100 and 1 or 0)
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
    a.score.flow = 0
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

--- On the last beat of the climax a beaten machine falls apart. One that still stands
-- can be broken by any strike until the song is over.
function P.finale(a, shape)
    local plan, m = a.chart.plan, a.memory
    if not plan.finale or a.broken or a.time < plan.finale then
        return
    end
    if not a.finale then
        a.finale = true
        if a.from >= plan.finale then
            a.broken = m.broken and plan.finale
            return
        end
        -- The peak takes all the power that is left.
        land(a)
        P.deal(a, worth(a.score.flow))
        a.score.flow = 0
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
        if not e.shots and a.time >= e.time then
            e.stop = a.time
        end
    end
end

--- A full gauge takes one hit and is empty after it. True when it did.
function P.absorb(a, shape)
    if a.score.flow < 100 then
        Score.hit(a.score)
        -- One mistake costs one life, never two in a row.
        P.clear(a, shape, a.player.x, a.player.y, P.mercy)
        return false
    end
    P.rescue(a, shape)
    return true
end
return P
