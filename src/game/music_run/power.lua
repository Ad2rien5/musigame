local Shots = require("music_run.shots")
local Score = require("music_run.score")
local Report = require("music_run.report")
local Voices = require("music_run.voices")
local balance = require("music_run.balance")
-- A full Flow ring is one last-moment escape. It takes a hit for the player
-- and pushes nearby shots out of the world.
local P = { reach = 210, mercy = 150 }

--- Take every live shot near a point out of the world, with its later parts.
function P.clear(a, shape, x, y, reach, before)
    local t, list = a.time, {}
    a.cleared = (a.cleared or 0) + 1
    for _, e in ipairs(a.active) do
        if e.shots and t >= e.time and not e.held and (not before or e.time < before) then
            local h = shape(a.chart, e, t, true)
            for i, b in ipairs(e.shots) do
                if Shots.live(h, h.shots[i]) and Shots.distance(h, h.shots[i], x, y) < reach * reach then
                    b.out, b.gone = h.clock, true
                    local r = h.shots[i]
                    list[#list + 1] = { x = r.x + r.dx * h.distance, y = r.y + r.dy * h.distance }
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

--- The bars in which the machine catches its breath and takes double damage.
function P.open(a, t)
    local scene = require("music_run.orchestra").scene(a.chart.plan, t)
    if not a.chart.classic or not scene or not scene.style or scene.special then
        return false
    end
    for b, bar in ipairs(scene.bars) do
        if t >= bar.time and t < bar.stop then
            return Voices.rests(scene, b) or false
        end
    end
    return false
end

-- What a grazed shot does to the machine. Shots meant for the player hurt more.
local worth = { fan = 2, siege = 2 }

--- A grazed shot changes sides. It waits for the next beat, flies back and
-- lands on the beat after it. It can no longer hurt anybody.
function P.answer(a, e, b, h)
    local beats, t = a.chart.plan.beats, a.time
    local i = a.answerBeat or 1
    while beats[i] and beats[i] < t + 0.1 do
        i = i + 1
    end
    a.answerBeat = i
    -- The part that flies now carries the whole shot with it.
    b.gone = true
    local now = b
    for _, x in ipairs(e.shots) do
        if x.parent and x.parent.gone then
            x.gone = true
            now = Shots.live(h, x) and x or now
        end
    end
    for _, x in ipairs(e.shots) do
        if x.gone and x.out > h.clock then
            x.out = x.from and x.from > h.clock and -1 or h.clock
        end
    end
    e.projectedFrom = nil
    if not beats[i + 1] or beats[i + 1] > (a.chart.plan.finale or 0) + 0.01 then
        return
    end
    if not a.returns then
        a.notice = { time = t, text = "GRAZED SHOTS HIT THE MACHINE" }
    end
    a.returns = a.returns or {}
    a.returns[#a.returns + 1] = {
        x = now.x + now.dx * h.distance,
        y = now.y + now.dy * h.distance,
        time = t,
        go = beats[i],
        land = beats[i + 1],
        worth = e.homing and 4 or e.support and 2 or worth[e.voice] or 1,
    }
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

--- On the relaxed mode a clean scene gives one life back.
function P.heal(a)
    if balance.show[a.chart.mode or "normal"].heal and a.hp > 0 and a.hp < balance.lives then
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
                a.score.flow = math.min(100, a.score.flow + balance.duel.calm * (bar.stop - bar.time))
                if b == #scene.bars and (mine.spoiled or -9) < scene.time and a.from <= scene.time + 0.1 then
                    mine.clean = true
                    P.heal(a)
                end
            end
        end
    end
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

function P.land(a)
    local list = a.returns
    for i = list and #list or 0, 1, -1 do
        local r = list[i]
        if a.time >= r.land then
            table.remove(list, i)
            r.double = P.open(a, r.land)
            a.landed = { time = r.land, double = r.double }
            P.deal(a, r.worth * (r.double and 2 or 1))
        end
    end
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

--- An enemy blew up. The blast is on the player's side.
function P.trap(a, shape, x, y)
    local m, s = a.memory, a.score
    local worth = 500 * s.mult
    Report.mark(a, "trap")
    a.traps, a.trapped = (a.traps or 0) + 1, { x = x, y = y, time = a.time, points = worth }
    s.points, s.flow = s.points + worth, math.min(100, s.flow + 35)
    -- Only the first trap of a scene hurts the machine, also after a retry.
    local i = P.at(a)
    if i and not m.scenes[i].trap then
        m.scenes[i].trap = true
        P.deal(a, math.ceil(0.15 * a.chart.plan.toughness))
    end
    P.clear(a, shape, x, y, 190)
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
    if not a.chart.classic then
        -- The last blow takes all the power that is left.
        P.deal(a, a.score.flow / 100)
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
        if not e.shots and not e.swarm and a.time >= e.time then
            e.stop = a.time
        end
    end
end

--- True when the hit was absorbed.
function P.absorb(a, shape)
    if a.score.flow < 100 or not (a.chart.plan and a.chart.plan.scenes) then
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
