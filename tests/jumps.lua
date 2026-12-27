-- Shots jump with their instrument, hang in between, leave no place to rest and
-- hurt exactly when the drawn body touches the ship.
package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local J = require("vendor.json")
local Jumps = require("music_run.jumps")
local Steps = require("music_run.steps")
local Shots = require("music_run.shots")
local pilot = require("music_run.pilot")
local f = assert(io.open("src/game/assets/mr-db010cec1c497f3a65218a597f66daabc3a1bf28f19999993d74c4d67da584d5-htdemucs-1.json"))
local raw = f:read("*a")
f:close()
local function level(mode)
    local c = J.decode(raw)
    c.mode = mode
    return M.compile(c)
end

local c = level("normal")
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
            assert(whole < 0.2 or leap > 0.72 * whole, "a shot drifted instead of jumping: " .. voice .. " " .. t .. " " .. after .. " " .. leap .. " " .. whole)
        end
    end
    local list = c.features[voice .. "Clock"]
    for k = 2, #list do
        assert(list[k] >= list[k - 1], "a clock ran backwards")
    end
end

-- The same recording always becomes the same level, and modes only add to it.
local size = {}
for _, mode in ipairs({ "easy", "normal", "hell" }) do
    local x = level(mode)
    local a, n = M.new(x, x.plan.start, x.duration), 0
    for _, q in ipairs(x.plan.events) do
        assert(q.lane or q.jump, "only shots and strikes")
        if q.jump and q.jump ~= "hunter" then
            n = n + #Jumps.make(a, q, M.value).shots
        end
    end
    size[mode] = n
    assert(#level(mode).plan.events == #x.plan.events)
end
assert(size.easy < size.normal and size.normal < size.hell)

-- The first row flies through the player, the second one through its gaps.
for _, machine in ipairs({ "equalizer", "strings", "lasers", "turntable" }) do
    for x = 200, 1080, 220 do
        for _, y in ipairs({ 150, 360 + 200, 600 }) do
            local a = M.new(c, c.plan.start, c.duration)
            a.player.x, a.player.y = x, y
            local q = { jump = "kick", machine = machine, gap = 120, scene = c.plan.scenes[2], star = 3, time = a.time + 1, warningTime = a.time, pitch = 0.5 }
            local function nearest(e)
                local best = math.huge
                for _, b in ipairs(e.shots) do
                    if (x - b.x) * b.dx + (y - b.y) * b.dy > 0 then
                        best = math.min(best, math.abs((x - b.x) * b.dy - (y - b.y) * b.dx))
                    end
                end
                return best
            end
            assert(nearest(Jumps.make(a, q, M.value)) < 1, machine .. " missed the player")
            local second = nearest(Jumps.make(a, q, M.value))
            -- Close to the record the rays have not spread yet.
            local near = machine == "turntable" and (x - 640) ^ 2 + (y - 360) ^ 2 < 280 ^ 2
            assert(near or second > 24, machine .. " closed the gap of its own row")
        end
    end
end

-- Contact is the drawn body plus the hull, and a fast jump cannot skip a ship.
do
    local a = M.new(c, c.plan.start, c.duration)
    local at = c.plan.jumps.kick[6]
    local e = { jump = true, barrage = true, machine = "equalizer", kind = "row", voice = "kick", timer = "kickClock", motion = "Pulse", core = Jumps.core.kick, grazed = {}, time = c.plan.jumps.kick[5], impactTime = at, stop = at + 3, item = {}, scene = c.plan.scenes[1] }
    e.shots = { { x = 640, y = 100, dx = 0, dy = 1, speed = 90, out = 1e9, kind = "beat" } }
    a.time, a.immune, a.memory.events, a.active = at - 0.02, 0, {}, { e }
    a.player.x, a.player.y = 640, 100 + 90 * 1.45
    M.update(a, at + 0.2, 0, 0)
    assert(a.hp == 5, "a jump passed through the ship")
    local h = { shots = { { x = 0, y = 0, dx = 1, dy = 0 } }, distance = 0, core = Jumps.core.kick }
    assert(Shots.danger(h, 21, 0, Steps.pad) and not Shots.danger(h, 23, 0, Steps.pad))
end

-- Nobody finishes by waiting or by moving on one axis only.
for _, bot in ipairs({ "still", "corner", "updown", "sideways" }) do
    local _, game = pilot(level("easy"), bot)
    assert(game.hp == 0, bot .. " survived")
end
print("PASS: shots jump on sounds, hang between them and leave no resting place")
