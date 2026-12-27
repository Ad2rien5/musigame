-- Shots jump with their instrument, hang in between, keep one wide lane open and
-- hurt exactly when the drawn body touches the ship.
package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local J = require("vendor.json")
local Jumps = require("music_run.jumps")
local Steps = require("music_run.steps")
local Shots = require("music_run.shots")
local balance = require("music_run.balance")
local f = assert(io.open("src/game/assets/mr-db010cec1c497f3a65218a597f66daabc3a1bf28f19999993d74c4d67da584d5-htdemucs-1.json"))
local c = M.compile(J.decode(f:read("*a")))
f:close()

-- Every jump is a sound, takes 0.14 s and covers nearly the whole step.
for _, voice in ipairs({ "kick", "snare", "lead" }) do
    local times = c.plan.jumps[voice]
    assert(#times > 10)
    for i, t in ipairs(times) do
        assert(Steps.heard(c, t, M.value), voice .. " jumped in silence at " .. t)
        assert(i == 1 or t - times[i - 1] >= Jumps.space - 1e-6)
        local after = times[i + 1]
        if after and after - t < 2 and M.value(c, "hush", t + 0.1) == 0 and M.value(c, "hush", after - 0.05) == 0 then
            local clock = voice .. "Clock"
            local whole = M.value(c, clock, after) - M.value(c, clock, t)
            local leap = M.value(c, clock, t + 0.2) - M.value(c, clock, t)
            assert(whole < 0.2 or leap > 0.72 * whole, "a shot drifted instead of jumping")
        end
    end
    local list = c.features[voice .. "Clock"]
    for k = 2, #list do
        assert(list[k] >= list[k - 1], "a clock ran backwards")
    end
end

-- One instrument at a time, and the lane slides a little from row to row.
for _, mode in ipairs({ "easy", "normal", "hell" }) do
    local tune, list = balance.show[mode], {}
    local scene = c.plan.scenes[2]
    Jumps.rows(c, c.plan, scene, tune, 1, function(q, t)
        q.machine, q.scene, q.time, q.warningTime = "rain", scene, t, t - 0.9
        list[#list + 1] = q
    end, scene.time, scene.stop, M.value)
    assert(#list > 2)
    local a = M.new(c, c.plan.start, c.duration)
    a.chart = setmetatable({ mode = mode }, { __index = c })
    for i, q in ipairs(list) do
        local before = list[i - 1]
        assert(q.jump == list[1].jump and q.lane - q.room / 2 > 64 and q.lane + q.room / 2 < 1216)
        assert(not before or math.abs(q.lane - before.lane) <= tune.slide + 1e-6 and q.lane ~= before.lane)
        local shots = Jumps.make(a, q, M.value).shots
        assert(#shots > 3)
        for _, b in ipairs(shots) do
            assert(math.abs(b.x - q.lane) >= q.room / 2 - 1e-6, "a shot flew in the lane")
        end
    end
end

-- Contact is the drawn body plus the hull, and a fast jump cannot skip a ship.
do
    local a = M.new(c, c.plan.start, c.duration)
    local at = c.plan.jumps.kick[6]
    local e = { jump = true, barrage = true, machine = "rain", kind = "row", voice = "kick", timer = "kickClock", motion = "Pulse", core = Jumps.core.kick, grazed = {}, time = c.plan.jumps.kick[5], impactTime = at, stop = at + 3, item = {}, scene = c.plan.scenes[1] }
    e.shots = { { x = 640, y = 100, dx = 0, dy = 1, speed = 90, out = 1e9, kind = "beat" } }
    a.time, a.immune, a.memory.events, a.active = at - 0.02, 0, {}, { e }
    a.player.x, a.player.y = 640, 100 + 90 * 1.45
    M.update(a, at + 0.2, 0, 0)
    assert(a.hp == 5, "a jump passed through the ship")
    local h = { shots = { { x = 0, y = 0, dx = 1, dy = 0 } }, distance = 0, core = Jumps.core.kick }
    assert(Shots.danger(h, 21, 0, Steps.pad) and not Shots.danger(h, 23, 0, Steps.pad))
end
print("PASS: shots jump on sounds, hang between them and keep a lane open")
