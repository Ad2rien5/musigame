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
        barrage = true,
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
    while a.time < plan.finale + 0.1 do
        a.score.flow = power
        M.update(a, a.time + 0.02, 0, 0)
    end
    assert((a.broken ~= nil) == (power == 100), "power " .. power .. " decided wrong")
end

-- A full gauge fires by itself on a beat, takes the shots nearby along and hits on
-- the next one. Then a shield takes exactly one hit.
do
    local scene
    for i, s in ipairs(plan.scenes) do
        local free = not s.special and s.stop - s.time > 15
        for _, at in ipairs(plan.blasts) do
            free = free and (at < s.time + 1 or at > s.time + 15)
        end
        scene = scene or i > 1 and free and s
    end
    local a = M.new(c, plan.start, c.duration)
    a.immune = 1e9
    M.update(a, scene.time + 5, 0, 0)
    local dealt = Power.cracks(a)
    a.score.flow, a.score.guard, a.blow = 100, nil, nil
    while not a.blow do
        M.update(a, a.time + 1 / 120, 0, 0)
        assert(a.time < scene.time + 7, "a full gauge never fires")
    end
    local b = a.blow
    local function beat(t)
        for _, x in ipairs(plan.beats) do
            if math.abs(x - t) < 0.02 then
                return true
            end
        end
    end
    assert(beat(b.time) and beat(b.land) and b.land - b.time >= balance.duel.travel)
    assert(a.score.guard and a.score.flow < 100 and Power.cracks(a) == dealt, "it hit before it arrived")
    M.update(a, b.land + 0.01, 0, 0)
    assert(math.abs(Power.cracks(a) - dealt - 1) < 1e-6 and b.done, "a blow does no damage")
    a.score.flow = 30
    assert(Power.absorb(a, M.shape) and a.score.flow == 30 and not a.score.guard, "the shield failed")
    assert(not Power.absorb(a, M.shape) and a.score.flow == 15, "one shield took two hits")
end
-- Before a drop the gauge waits, because there it hits harder.
do
    local at = plan.blasts[1]
    local a = M.new(c, plan.start, c.duration)
    a.immune = 1e9
    M.update(a, at - balance.duel.wait + 0.1, 0, 0)
    a.score.flow, a.blow = 100, nil
    M.update(a, at + 0.02, 0, 0)
    assert(not a.blow and a.blast.power == 100 and a.score.guard, "the drop lost its power")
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
print("PASS: a full gauge strikes on the beat, and the drop strikes harder")
