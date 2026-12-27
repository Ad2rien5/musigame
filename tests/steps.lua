-- Big strikes land on drums, cover the player's place, leave a way out and hit
-- exactly what they touch on the screen.
package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local J = require("vendor.json")
local Steps = require("music_run.steps")
local Machines = require("music_run.machines")
local f = assert(io.open("src/game/assets/mr-db010cec1c497f3a65218a597f66daabc3a1bf28f19999993d74c4d67da584d5-htdemucs-1.json"))
local c = M.compile(J.decode(f:read("*a")))
f:close()

local count, last = 0, -9
for _, q in ipairs(c.plan.events) do
    if q.lane then
        count = count + 1
        assert(Steps.heard(c, q.impactTime, M.value), "a strike landed on silence at " .. q.impactTime)
        assert(q.impactTime - last > 2 and q.impactTime - q.warningTime >= 0.85)
        last = q.impactTime
    end
end
assert(count > 0 and count < 0.35 * #c.plan.events, "strikes are accents")

local scene = c.plan.scenes[1]
local function cue(machine, lane, at)
    return { machine = machine, scene = scene, star = 3, step = 1, lane = lane, time = at - Steps.rise, impactTime = at, warningTime = at - 1 }
end
-- Wherever the player stands at the call, staying there hurts and a way exists.
for _, machine in ipairs({ "equalizer", "turntable", "drumkit", "strings", "lasers" }) do
    for _, lane in ipairs({ "kick", "snare" }) do
        for x = 80, 1200, 80 do
            for y = 90, 640, 110 do
                local a = M.new(c, c.plan.start, c.duration)
                a.player.x, a.player.y = x, y
                local e = Steps.make(a, cue(machine, lane, a.time + 1), M.value)
                assert(e, machine .. " left no way at " .. x .. " " .. y)
                assert(Machines.danger(Machines.shape(e, e.impactTime), x, y, Steps.pad), machine .. " spared " .. x .. " " .. y)
            end
        end
    end
end
-- A strike is harmless before its drum, complete on it, and gone soon after.
do
    local a = M.new(c, c.plan.start, c.duration)
    local at = a.time + 1
    local e = Steps.make(a, cue("equalizer", "kick", at), M.value)
    a.memory.events, a.active = {}, { e }
    M.update(a, at - 0.06, 0, 0)
    assert(a.hp == 6)
    M.update(a, at, 0, 0)
    assert(a.hp == 5 and a.struck.voice == "equalizer" and a.immune < at + 1.3)
    assert(e.stop - at < 0.3)
end
-- The ship is hit when its circle meets the drawn edge, also at corners.
do
    local h = { rects = { { 100, 100, 200, 200 } }, round = true }
    local r = Steps.pad
    assert(Machines.danger(h, 200 + r - 1, 150, r) and not Machines.danger(h, 200 + r + 1, 150, r))
    assert(not Machines.danger(h, 200 + 0.8 * r, 200 + 0.8 * r, r) and Machines.danger(h, 200 + 0.6 * r, 200 + 0.6 * r, r))
end
print("PASS: five kinds of strikes on drums, ways out and honest contact")
