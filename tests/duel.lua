-- The duel: close shots give power, touching ones hurt, and the power hits the
-- machine when the song opens up.
package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local J = require("vendor.json")
local Power = require("music_run.power")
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
local c = level("normal")
local plan = c.plan

-- One shot falls past a ship that stands `off` pixels beside its line.
local function pass(off)
    local a = M.new(c, plan.start, c.duration)
    local e = {
        show = true,
        voice = "shape",
        machine = "equalizer",
        kind = "shots",
        motion = "Pulse",
        core = 8,
        grazed = {},
        time = a.time,
        impactTime = a.time,
        stop = a.time + 4,
        item = {},
        scene = plan.scenes[1],
    }
    e.shots = { { x = 300, y = 200, dx = 0, dy = 1, speed = 160, out = 1e9, kind = "orb" } }
    a.memory.events, a.active, a.immune, a.born = {}, { e }, 0, 2
    a.player.x, a.player.y = 300 + off, 400
    M.update(a, a.time + 3, 0, 0)
    return a
end
local hit, near, far = pass(18), pass(30), pass(60)
assert(hit.hp == 5 and hit.score.grazes == 0, "a drawn touch must hurt and give nothing")
assert(
    near.hp == 6 and near.score.grazes == 1 and near.score.flow > far.score.flow,
    "a close shot must give power"
)
assert(far.hp == 6 and far.score.grazes == 0)
assert(not near.returns, "single shots no longer fly back")

-- The blast takes the power, clears the air, damages the machine and happens once.
assert(#plan.blasts >= 1)
for _, at in ipairs(plan.blasts) do
    local found
    for i, scene in ipairs(plan.scenes) do
        if scene.time == at then
            found = scene
            assert(i > 1 and not plan.scenes[i - 1].special, "nothing to blow away")
        end
    end
    assert(found)
end
do
    local at = plan.blasts[1]
    local a = M.new(c, plan.start, c.duration)
    a.immune, a.player.x, a.player.y = 1e9, 200, 560
    M.update(a, at - 0.05, 0, 0)
    local air = 0
    a.score.flow = 80
    M.update(a, at + 0.02, 0, 0)
    air = #a.blast.shots
    assert(air > 5 and a.score.flow < 1 and a.blast.power >= 80 and a.blasts == 1)
    assert(math.abs(Power.cracks(a) - a.blast.power / 100) < 1e-6)
    for _, e in ipairs(a.active) do
        for _, b in ipairs(e.shots and e.time < at - 0.05 and e.shots or {}) do
            assert(b.gone or b.out <= M.value(c, "flowClock", at) + 0.1, "an old shot survived the blast")
        end
    end
    M.update(a, at + 1, 0, 0)
    assert(a.blasts == 1)
    -- A checkpoint after the blast does not fire it again.
    local b = M.new(c, at + 0.5, c.duration)
    M.update(b, at + 1, 0, 0)
    assert(not b.blasts)
end

-- Enough power breaks the machine at the end. Without any it stays whole.
for _, power in ipairs({ 100, 0 }) do
    local a = M.new(c, plan.start, c.duration)
    a.immune, a.player.x, a.player.y = 1e9, 200, 560
    -- Half of the way there, the rest has to come from the ring.
    Power.deal(a, plan.toughness / 2)
    while a.time < plan.finale + 0.1 do
        a.score.flow = power
        M.update(a, a.time + 0.02, 0, 0)
    end
    assert((a.broken ~= nil) == (power == 100), "power " .. power .. " decided wrong")
end

-- A machine that stands after the peak can still be broken by a strike.
do
    local a = M.new(c, plan.start, c.duration)
    a.immune = 1e9
    M.update(a, plan.finale + 0.05, 0, 0)
    assert(not a.broken)
    Power.deal(a, plan.toughness - Power.cracks(a) - 0.5)
    M.update(a, a.time + 0.05, 0, 0)
    assert(not a.broken)
    a.score.flow = 100
    assert(M.strike(a))
    M.update(a, a.blow.land + 0.02, 0, 0)
    assert(a.broken and a.memory.broken and a.broken >= a.blow.land, "the last strike was wasted")
end

-- A full gauge waits for the player. On the beat a strike hits twice as hard, takes
-- the shots nearby along and lands on a beat. Without a full gauge nothing happens.
do
    local scene
    for i, s in ipairs(plan.scenes) do
        local free = not s.special and s.stop - s.time > 15
        for _, at in ipairs(plan.blasts) do
            free = free and (at < s.time + 1 or at > s.time + 15)
        end
        scene = scene or i > 1 and free and s
    end
    local function wait(off)
        local a = M.new(c, plan.start, c.duration)
        a.immune = 1e9
        M.update(a, scene.time + 5, 0, 0)
        a.score.flow, a.blow = 99, nil
        assert(not M.strike(a) and a.score.flow == 99 and not a.blow, "a ring that is not full strikes")
        a.score.flow = 100
        M.update(a, a.time + 1.5, 0, 0)
        assert(a.score.flow == 100 and not a.blow, "the ring fires by itself")
        local _, beat = Power.beats(plan, a.time + 0.3)
        M.update(a, beat + off, 0, 0)
        return a
    end
    for _, x in ipairs({ { 0, 2 }, { 0.09, 2 }, { -0.09, 2 }, { 0.22, 1 }, { -0.22, 1 } }) do
        local a = wait(x[1])
        a.active[#a.active + 1] = {
            machine = "equalizer",
            kind = "shots",
            voice = "shape",
            motion = "Pulse",
            grazed = {},
            core = 8,
            show = true,
            time = a.time - 0.01,
            impactTime = a.time,
            stop = a.time + 4,
            item = {},
            scene = scene,
            shots = { { x = a.player.x + 60, y = a.player.y, dx = 0, dy = 1, speed = 1, out = 1e9 } },
        }
        local dealt = Power.cracks(a)
        assert(M.strike(a) and not M.strike(a), "a full ring strikes once")
        local b = a.blow
        assert(b.perfect == (x[2] == 2), "the beat was judged wrong at " .. x[1])
        assert(a.score.flow == 0 and Power.cracks(a) == dealt, "it hit before it arrived")
        assert(#b.shots >= 1 and a.active[#a.active].shots[1].gone, "a shot survived the strike")
        local before, after = Power.beats(plan, b.land)
        assert(math.min(b.land - before, after - b.land) < 0.02 and b.land - b.time >= balance.duel.travel)
        M.update(a, b.land + 0.01, 0, 0)
        assert(math.abs(Power.cracks(a) - dealt - x[2]) < 1e-6 and b.done, "a strike does the wrong damage")
    end
    -- Who keeps the ring full has a shield for exactly one hit.
    local a = wait(0)
    assert(Power.absorb(a, M.shape) and a.score.flow == 0 and a.rescues == 1, "the shield failed")
    a.score.flow = 30
    assert(not Power.absorb(a, M.shape) and a.score.flow == 30, "a hit took power away")
end
-- The music fills the ring for somebody who only dodges. A hit makes it wait for a bar.
do
    local from = plan.scenes[2].special and plan.scenes[3].time or plan.scenes[2].time
    local blasts = plan.blasts
    plan.blasts = {}
    local a = M.new(c, from, c.duration)
    a.memory.events = {}
    while a.score.flow < 100 do
        M.update(a, a.time + 0.05, 0, 0)
        assert(a.time - from < 26, "the ring takes too long")
    end
    assert(a.time - from > 19 and a.score.grazes == 0, "the ring fills too fast")
    a.score.flow, a.hp = 40, 5
    Power.fill(a, true)
    M.update(a, a.time + 3.8 * plan.beat, 0, 0)
    assert(a.score.flow == 40, "a hit did not pause the ring")
    M.update(a, a.time + 2 * plan.beat, 0, 0)
    assert(a.score.flow > 40, "the ring never goes on after a hit")
    plan.blasts = blasts
end
-- The harder the mode, the closer to the beat. Fast songs do not turn it into luck.
do
    local last = 1
    for _, mode in ipairs({ "easy", "normal", "hell" }) do
        local w = Power.window({ chart = { mode = mode, plan = { beat = 0.6 } } })
        assert(w < last and w >= 0.08)
        last = w
    end
    assert(Power.window({ chart = { mode = "easy", plan = { beat = 0.35 } } }) < 0.11)
end
-- A full ring that was saved for the drop counts twice there.
do
    local at = plan.blasts[1]
    local a = M.new(c, plan.start, c.duration)
    a.immune = 1e9
    M.update(a, at - 0.1, 0, 0)
    a.score.flow = 100
    local dealt = Power.cracks(a)
    M.update(a, at + 0.02, 0, 0)
    assert(not a.blow and a.blast.power == 100 and Power.cracks(a) - dealt == 2, "the drop lost its power")
end
-- Flying through a gate close to its rim gives power, its middle does not.
do
    local function gate(y)
        local a = M.new(c, plan.start, c.duration)
        local now = M.value(c, "flowClock", a.time)
        a.memory.events, a.player.y = {}, y
        a.active = {
            {
                machine = "rush",
                kind = "gate",
                item = {},
                time = a.time,
                impactTime = a.time,
                stop = a.time + 3,
                scene = scene,
                gate = { goal = 640, speed = 300, clock = now + 0.8, half = 20, top = 260, low = 460 },
            },
        }
        M.update(a, a.time + 2.5, 0, 0)
        return a
    end
    local middle, rim, wall = gate(360), gate(295), gate(200)
    assert(middle.score.grazes == 0 and middle.hp == 6)
    assert(rim.score.grazes == 1 and rim.hp == 6 and rim.score.flow > middle.score.flow + 1)
    assert(wall.score.grazes == 0 and wall.hp == 5)
end
-- A strike is never lost with a checkpoint: what was dealt before it stays, the rest
-- can be earned again.
do
    local a = M.new(c, plan.start, c.duration)
    local m = a.memory
    a.immune = 1e9
    local second = m.checkpoints[2]
    M.update(a, second - 3, 0, 0)
    Power.deal(a, 1)
    M.update(a, second + 9, 0, 0)
    Power.deal(a, 2)
    local start = require("music_run.memory").retry(m, a.time)
    Power.rewind(m, start)
    local b = M.new(c, start, c.duration, m)
    assert(start == second and Power.cracks(b) < Power.cracks(a) + 1e-6 and Power.cracks(b) >= 1)
    M.update(b, start + 2, 0, 0)
    b.score.flow = 100
    assert(M.strike(b), "no strike after a checkpoint")
end
-- Three stars per song and mode. Each is kept, and old records still count.
do
    local Score = require("music_run.score")
    local a = { broken = 60, memory = { hits = 2, scenes = {} }, chart = { mode = "normal", plan = plan } }
    local s = Score.stars(a, true)
    assert(s.done and s.broke and s.clean)
    s = Score.stars(a, false)
    assert(not s.done and not s.broke and not s.clean)
    local ranks = { ["clear18:normal:x"] = { rank = "B", stars = 2 }, ["clear18:hell:y"] = "old" }
    assert(Score.earned(ranks, "normal", "x").done and not Score.earned(ranks, "hell", "x"))
    assert(not Score.earned(ranks, "hell", "y"))
    a.broken, a.memory.hits = nil, 1
    local all, fresh = Score.earn(ranks, "normal", "x", Score.stars(a, true))
    assert(all.done and all.clean and not all.broke and fresh)
    assert(Score.next(a, all):find("break the machine"))
    a.broken, a.memory.hits = 60, 5
    all, fresh = Score.earn(ranks, "normal", "x", Score.stars(a, true))
    assert(all.broke and all.clean and fresh and Score.next(a, all):find("Hell"))
    all, fresh = Score.earn(ranks, "normal", "x", Score.stars(a, true))
    assert(not fresh and all.broke and ranks["clear18:normal:x"].rank == "B")
    all = Score.earn(ranks, "easy", "z", Score.stars(a, false))
    assert(not all.done and not ranks["stars18:easy:z"] and Score.next(a, all):find("song ends"))
end

-- A scene without a hit is clean, a hit or a used shield spoils it.
do
    local a = M.new(level("normal"), plan.start, c.duration)
    a.memory.events = {}
    M.update(a, plan.scenes[1].stop + 0.05, 0, 0)
    assert(Power.clean(a) == 1)
    Power.rescue(a, M.shape)
    M.update(a, plan.scenes[2].stop + 0.05, 0, 0)
    local n, all = Power.clean(a)
    assert(n == 1 and all == #plan.scenes)
end
assert(balance.duel.reach > 8 + require("music_run.steps").pad + 15, "the ring is hidden behind contact")
print("PASS: strikes, shield, drop, gates, checkpoints and stars")
