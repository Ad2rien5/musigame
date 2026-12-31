local Level = require("music_run.level")
local Mind = require("music_run.mind")
local Runtime = require("music_run.runtime")
local balance = require("music_run.balance")
-- The part of a song where the player was hit most, again and again until it goes well.
-- It starts and ends on a bar line, so the music never stumbles. Nobody loses here, and
-- nothing in it counts for stars.
local P = { goal = 2, speeds = { 1, 0.85, 0.7 } }
-- About how many seconds are repeated, and how many of them come before the first hit.
local long, before = 16, 4

--- The bars around the most hits of a run: their start, their end and the hits inside.
function P.part(plan, marks)
    local hits, bars = {}, {}
    for _, x in ipairs(marks or {}) do
        hits[#hits + 1] = x.kind == "hit" and x.time or nil
    end
    for _, scene in ipairs(plan.scenes) do
        for _, bar in ipairs(scene.bars) do
            bars[#bars + 1] = bar
        end
    end
    local best
    for i, first in ipairs(bars) do
        local last = i
        while bars[last + 1] and bars[last + 1].stop - first.time <= long + 0.5 do
            last = last + 1
        end
        local n, near = 0, math.huge
        for _, t in ipairs(hits) do
            if t >= first.time + 0.5 and t < bars[last].stop then
                n, near = n + 1, math.min(near, math.abs(t - first.time - before))
            end
        end
        if n > 0 and (not best or n > best.hits or n == best.hits and near < best.near) then
            best = { from = first.time, to = bars[last].stop, hits = n, near = near }
        end
    end
    return best
end

--- One round. The player stays where they are.
local function round(s)
    local r = s.run
    local p, plan, old = r.practice, r.chart.plan, r.arena
    local memory = Level.memory(plan)
    memory.checkpoints, memory.events = {}, {}
    for _, q in ipairs(plan.events) do
        if q.time >= p.from and q.time < p.to then
            memory.events[#memory.events + 1] = q
        end
    end
    local a = Runtime.new(r.chart, p.from, s.track.duration, memory)
    if r.coach then
        Mind.rewind(r.coach.mind)
    end
    a.coach, a.noAI, a.noAssist = r.coach, old.noAI, true
    a.player = old.player
    a.score.flow = math.min(90, old.score.flow)
    a.immune = p.from + 0.5
    r.arena, p.hurt = a, 0
    r.hit, r.rescues, r.blasts, r.broken, r.told, r.stun, r.blow, r.misread =
        nil, nil, nil, nil, nil, nil, nil, nil
    s.track.source:seek(p.from)
end

--- Start with the hardest part of the run that has just ended. False without a hit.
function P.open(s)
    local r = s.run
    local part = P.part(r.chart.plan, r.arena.memory.marks)
    if not part then
        return false
    end
    r.practice = { from = part.from, to = part.to, clean = 0, rounds = 0, speed = 1, hurt = 0 }
    r.mode, r.count, r.ending = "count", 1.5, nil
    s.track.source:setVolume(s.volume / 100)
    round(s)
    return true
end

--- After every step: hits only count for this round, and the end leads back to the start.
function P.follow(s)
    local r = s.run
    local a, p = r.arena, r.practice
    if a.hp < balance.lives then
        p.hurt, a.hp = p.hurt + balance.lives - a.hp, balance.lives
    end
    if a.time < p.to then
        return
    end
    p.rounds = p.rounds + 1
    p.clean = p.hurt == 0 and p.clean + 1 or 0
    -- Slow rounds are for learning. Only full speed proves it.
    p.known = p.known or p.speed == 1 and p.clean >= P.goal
    if p.clean >= P.goal and p.speed > 1 then
        P.pace(s, -1)
    end
    round(s)
end

--- Play it slower or faster. The song and the machine slow down together.
function P.pace(s, way)
    local p = s.run.practice
    p.speed = math.max(1, math.min(#P.speeds, p.speed + way))
    p.clean = 0
    if s.track.source.setPitch then
        s.track.source:setPitch(P.speeds[p.speed])
    end
end

return P
