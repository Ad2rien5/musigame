-- The groove of a song, the moment before a chorus and shots that leave a machine.
package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local J = require("vendor.json")
local Groove = require("music_run.groove")
local Voices = require("music_run.voices")

-- A made-up kit: kicks on one and three, snares on two and four, one odd bar.
local bars = {}
for b = 1, 8 do
    local bar = { time = 2 * b, stop = 2 * b + 2, beats = {} }
    for i = 0, 3 do
        bar.beats[i + 1] = bar.time + i / 2
    end
    bars[b] = bar
end
local function kit(_, key, t)
    local b, u = math.floor(t / 2 + 0.01), t % 2
    if b < 1 or b > 8 then
        return 0
    end
    for i, x in ipairs(b == 8 and { 0.25, 0.625, 1.125, 1.625 } or { 0, 0.5, 1, 1.5 }) do
        if math.abs(u - x) < 0.03 or math.abs(u - 2 - x) < 0.03 then
            return key == (i % 2 == 1 and "kick" or "snare") and 0.9 or 0
        end
    end
    return 0
end
local g = Groove.read({}, bars, kit)
assert(g.source == "drums" and #g.hits == 4 and g.fit > 0.8)
assert(g.fills[8] and not g.fills[1], "only the odd bar is a fill")
local first, later = Groove.pick(g, bars[1], 4, 0.2), Groove.pick(g, bars[5], 4, 0.2)
for i, slot in ipairs({ 1, 5, 9, 13 }) do
    assert(first[i].slot == slot and first[i].voice == (i % 2 == 1 and "kick" or "snare"))
    assert(later[i].slot == slot, "the pattern stays the same")
end
assert(#Groove.pick(g, bars[1], 4, 0.9) == 2)

local f = assert(
    io.open(
        "src/game/assets/mr-db010cec1c497f3a65218a597f66daabc3a1bf28f19999993d74c4d67da584d5-htdemucs-1.json"
    )
)
local c = M.compile(J.decode(f:read("*a")))
f:close()
-- Before a chorus the world nearly holds its breath and starts again without a jump. It
-- never stands still, because that looks like a game that hangs.
do
    local function clock(t)
        return M.value(c, "flowClock", t)
    end
    local seen = 0
    for i = 2, #c.plan.scenes do
        local s, before = c.plan.scenes[i], c.plan.scenes[i - 1]
        local beats = before.bars[#before.bars].beats
        local from = math.max(beats[#beats], s.time - 0.8)
        if s.style.name == "chorus" and before.style.name ~= "chorus" and s.time - from > 0.2 then
            seen = seen + 1
            local flown = clock(s.time) - clock(from)
            assert(flown > 0 and flown < 0.6 * (s.time - from), "no slow motion before a chorus")
            assert(clock(s.time + 0.4) > clock(s.time) + 0.1)
            assert(M.value(c, "hush", (from + s.time) / 2) > 0.5)
        end
    end
    assert(seen > 0)
end
-- No shot appears on top of the player.
do
    local g = M.new(c, c.plan.start, c.duration)
    local e = {
        shots = { { x = 640, y = 360 }, { x = 900, y = 360 }, { px = 660, py = 360, x = 0, y = 0, from = 2 } },
    }
    Voices.guard(g, e, 1)
    assert(e.shots[1].gone and not e.shots[2].gone and not e.shots[3].gone)
    Voices.guard(g, e, 2)
    assert(e.shots[3].gone)
end
print("PASS: groove pattern, held breath and fair births")
