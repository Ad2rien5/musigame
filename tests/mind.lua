-- The mind game: the machine learns how a player flees, shows its guess, never
-- moves it, and can be fooled.
package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local J = require("vendor.json")
local Mind = require("music_run.mind")
local Coach = require("music_run.coach")
local Habits = require("music_run.habits")
local balance = require("music_run.balance")
local f = assert(
    io.open(
        "src/game/assets/mr-db010cec1c497f3a65218a597f66daabc3a1bf28f19999993d74c4d67da584d5-htdemucs-1.json"
    )
)
local raw = f:read("*a")
f:close()
local function level(mode)
    local c = J.decode(raw)
    c.mode = mode
    return M.compile(c)
end

local plan = { beat = 0.4 }
local lead, scene = Mind.lead(plan), {}
local function watch(moves, seconds, mind)
    local a = { time = 0, player = { x = 640, y = 360 }, chart = { plan = plan }, score = { flow = 0 } }
    a.coach = { mind = mind or Mind.new() }
    while a.time < seconds do
        a.time = a.time + 0.05
        moves(a)
        Mind.observe(a, scene)
    end
    return a
end
local function now(a)
    return Mind.read(a.coach.mind, { x = a.player.x, y = a.player.y, time = a.time }, lead)
end

-- Somebody who runs right and left in turn is known after a while, better than chance.
do
    local good, n = 0, 0
    local a, asked = nil, nil
    a = watch(function(run)
        a = run
        local phase = run.time % (4 * lead)
        run.player.x = 340 + 600 * (phase < 2 * lead and phase or 4 * lead - phase) / (2 * lead)
        if asked and run.time >= asked.time + lead then
            n, good = n + 1, good + (Mind.move(asked.x, 0, run.player.x, 0) == asked.guess and 1 or 0)
            asked = nil
        end
        if run.time > 20 and not asked then
            asked = { time = run.time, x = run.player.x, guess = now(run) }
        end
    end, 80)
    assert(n > 20 and good / n > 0.6, "a habit was not learned: " .. good .. " of " .. n)
end

-- Nobody is expected to flee through a wall, and small steps are no flight.
do
    local a = watch(function(run)
        run.player.x = 640 + 20 * math.sin(6 * run.time)
    end, 15)
    assert(not next(a.coach.mind.counts), "trembling was taken for a flight")
    a.coach.mind.prior = { left = 1, right = 0.1, up = 0, down = 0 }
    a.player.x = 90
    assert(now(a) == "right")
end

-- Earlier runs give the first guess, and the memory survives old and broken files.
do
    local old = Habits.new()
    old.runs, old.fled = 3, nil
    local p = Habits.check(old)
    assert(p.runs == 3 and p.fled.left == 0, "an old memory was thrown away")
    local a = { time = 60, from = 0, memory = {}, coach = { mind = Mind.new() } }
    a.chart = { plan = { scenes = {}, profile = { difficulty = 3 } } }
    a.coach.mind.new.down = 40
    Habits.observe(p, a)
    Habits.observe(p, a)
    local shares = Habits.moves(p)
    assert(p.fled.down < 41 and shares.down > 0.6, "a retry was counted twice")
    local mind = Mind.new(shares)
    assert(Mind.read(mind, { x = 640, y = 300, time = 1 }, lead) == "down")
end

-- In a real level: the place never moves, the ring comes later than the look, a wrong
-- guess gives power, and three in a row buy one bar without waves.
for _, mode in ipairs({ "easy", "normal", "hell" }) do
    local c = level(mode)
    local a = M.new(c, c.plan.start, c.duration)
    a.coach = Coach.new()
    a.coach.mind.prior = { left = 0, right = 0, up = 1, down = 0 }
    local mind, seen, fooled, stuns, waves = a.coach.mind, {}, 0, 0, 0
    local row = 0
    while a.time < a.finish - 0.1 do
        a.immune = 1e9
        -- Always flees to the side.
        local e = mind.pending
        local dx = 0
        if e then
            dx = e.guess.x < 640 and 1 or -1
            -- It goes on believing that this player flees up.
            mind.counts = {}
        end
        local flow, before = a.score.flow, a.misread
        M.update(a, a.time + 0.05, dx, 0)
        e = mind.pending
        if e then
            local s = seen[e] or { x = e.claw[3], y = e.claw[4] }
            seen[e] = s
            assert(s.x == e.claw[3] and s.y == e.claw[4], "the guess moved")
            assert(e.ring > e.warningTime + 0.05 and e.time - e.ring >= balance.mind.ring[mode] - 1e-6)
        end
        if a.misread ~= before then
            fooled, row = fooled + 1, a.misread.row
            assert(a.score.flow > flow or a.score.flow == 100 or #c.plan.blasts > 0)
            stuns = stuns + (row >= 3 and 1 or 0)
        end
        for _, x in ipairs(a.active) do
            if x.voice == "shape" and a.stun and x.time >= a.stun.time + 0.95 and x.time < a.stun.stop then
                waves = waves + 1
            end
        end
    end
    -- On Relaxed this short song only leaves time for a few guesses.
    local few = mode == "easy"
    assert(
        fooled >= (few and 2 or 3) and (few or stuns >= 1) and waves == 0,
        mode .. " " .. fooled .. " " .. stuns .. " " .. waves
    )
    local told = Mind.story(a)
    assert(mind.total >= fooled and (few and not told or told:find("guessed %d+ of %d+ moves")))
end
-- A player with a habit is read more often and hit more often than one who watches
-- the claw and goes another way.
do
    local c = level("normal")
    local function play(tricky, mind)
        local a = M.new(c, c.plan.start, c.duration)
        a.coach = Coach.new()
        if mind then
            -- The second run, the machine has seen this player before.
            Mind.rewind(mind)
            mind.right, mind.total, a.coach.mind = 0, 0, mind
        end
        local hits, n, side, seen = 0, 0, 1, nil
        while a.time < a.finish - 0.1 do
            a.immune = 1e9
            local e, dx, dy = a.coach.mind.pending, 0, 0
            if e and e ~= seen then
                seen, n, side = e, n + 1, a.player.x < 640 and 1 or -1
            end
            if e and a.time > e.ring + 0.25 then
                dx = side
                if tricky and (e.guess.move == "left" or e.guess.move == "right") then
                    dx, dy = 0, e.guess.y < 360 and 1 or -1
                end
            end
            M.update(a, a.time + 0.05, 0.6 * dx, 0.6 * dy)
            if e and a.time >= e.time and a.time < e.stop and not e.counted then
                e.counted = true
                hits = hits + (M.danger(e.kind, M.shape(c, e, a.time), a.player.x, a.player.y, 11) and 1 or 0)
            end
        end
        return a.coach.mind.right / a.coach.mind.total, hits / n, a.coach.mind
    end
    local _, _, known = play(false)
    local habit, hurt = play(false, known)
    local trick, safe = play(true)
    assert(habit > 0.5 and trick < 0.5 * habit, "habit " .. habit .. " trick " .. trick)
    assert(safe < hurt, "a habit costs nothing: " .. hurt .. " " .. safe)
end
print("PASS mind: it learns, it shows its guess, and it can be fooled")
