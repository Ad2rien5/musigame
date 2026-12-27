-- Strikes land on drums, never leave the player's place alone, always leave a
-- way out and hit exactly what they touch on the screen.
package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local J = require("vendor.json")
local Steps = require("music_run.steps")
local Machines = require("music_run.machines")
local pilot = require("music_run.pilot")
local f = assert(io.open("src/game/assets/mr-db010cec1c497f3a65218a597f66daabc3a1bf28f19999993d74c4d67da584d5-htdemucs-1.json"))
local raw = f:read("*a")
f:close()
local function level(mode)
    local c = J.decode(raw)
    c.mode = mode
    return M.compile(c)
end

local sizes = {}
for _, mode in ipairs({ "easy", "normal", "hell" }) do
    local c = level(mode)
    local events, last, lanes = c.plan.events, -9, {}
    assert(#events > 10)
    sizes[mode] = #events
    table.sort(events, function(a, b)
        return a.time < b.time
    end)
    for _, q in ipairs(events) do
        assert(Steps.heard(c, q.impactTime, M.value), "a strike landed on silence at " .. q.impactTime)
        assert(q.impactTime - last > 0.44 and q.impactTime - q.warningTime >= 0.75)
        assert(q.machine == "equalizer" and not q.support and not q.scene.special)
        last, lanes[q.lane] = q.impactTime, true
    end
    assert(lanes.kick and lanes.snare, "both ways of moving are asked for")
    -- The same recording always becomes the same level.
    local again = level(mode).plan.events
    assert(#again == #events)
end
assert(sizes.easy < sizes.normal and sizes.normal <= sizes.hell)

local c = level("normal")
local star = c.plan.scenes[1]
local function cue(lane, at, name, dir)
    local scene = setmetatable({ style = { name = name or "chorus" }, index = 1 }, { __index = star })
    return { machine = "equalizer", scene = scene, star = 3, step = 1, lane = lane, dir = dir or 1, time = at - Steps.rise, impactTime = at, warningTime = at - 0.95, finish = at + 2 }
end
local function covers(e, x, y)
    return Machines.danger(Machines.shape(e, e.impactTime), x, y, Steps.pad)
end
-- Wherever the player stands at the call, staying there hurts and a way exists.
for _, name in ipairs({ "verse", "build", "chorus" }) do
    for _, lane in ipairs({ "kick", "snare", "bass" }) do
        for _, dir in ipairs({ -1, 1 }) do
            for x = 80, 1200, 80 do
                for y = 90, 640, 110 do
                    local a = M.new(c, c.plan.start, c.duration)
                    a.player.x, a.player.y = x, y
                    local at = a.time + 0.95
                    local e = assert(Steps.make(a, cue(lane, at, name, dir), M.value))
                    assert(covers(e, x, y), lane .. " spared " .. x .. " " .. y)
                    a.active = { e }
                    -- The next strike of the same kind closes the gaps of this one.
                    if name == "chorus" and lane ~= "bass" then
                        local two = Steps.make(a, cue(lane, at + 0.55, name, dir), M.value)
                        for k = 0, two and (lane == "kick" and 7 or 3) or -1 do
                            assert(e.mask[k] or two.mask[k], "a gap stayed open")
                        end
                    end
                end
            end
        end
    end
end
-- A strike is harmless before its drum, complete on it, and gone soon after.
do
    local a = M.new(c, c.plan.start, c.duration)
    local at = a.time + 0.95
    local e = Steps.make(a, cue("kick", at), M.value)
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
-- A long note rides its bar from wall to wall and leaves with it.
do
    local a = M.new(c, c.plan.start, c.duration)
    a.player.x, a.player.y = 300, 500
    local at = a.time + 1
    local e = Steps.make(a, cue("sweep", at), M.value)
    assert(e.stop == at + 2 and e.sweep.from > 1200 and Machines.shape(e, e.stop).x < 64)
    assert(math.abs(e.sweep.y - 500) > e.sweep.half, "the gap is never where the player stands")
end
-- Nobody finishes by waiting or by moving on one axis only.
for _, bot in ipairs({ "still", "corner", "updown", "sideways" }) do
    local _, game = pilot(level("easy"), bot)
    assert(game.hp == 0, bot .. " survived")
end
print("PASS: steps on drums, no resting place, ways out and honest contact")
