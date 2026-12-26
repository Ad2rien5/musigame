package.path = "./src/game/?.lua;" .. package.path
local B = require("music_run.barrage")
local M = require("music_run.runtime")
local Shots = require("music_run.shots")
local Guide = require("music_run.guide")
local s = {}
Guide.open(s)
local a = s.run.arena
assert(a.finish == 25 and #a.memory.events == 8)
local count = 0
for _, item in ipairs(a.memory.events) do
    local k = B.choose(a, item, 4, 0.9)
    if k ~= "beam" then
        local e = B.make(a, item, k, 4, 0.9, M.value, 100)
        assert(e.time == item.launchTime and item.impactTime == a.chart.beats[item.beat])
        local h = M.shape(a.chart, e, e.time + 1)
        for _, b in ipairs(h.shots) do
            assert(Shots.danger(h, b.x, b.y, 4))
        end
    end
    count = count + 1
end
assert(count == 8)
-- Stress the indexed and brute-force collision paths on the same field.
local h = { distance = 0, shots = {} }
for i = 1, 200 do
    h.shots[i] = { x = i * 773 % 1152 + 64, y = i * 173 % 576 + 72, dx = 0, dy = 0 }
end
for x = 72, 1208, 17 do
    for y = 80, 640, 19 do
        local pad = (x + y) % 33
        local expected = false
        for _, b in ipairs(h.shots) do
            if Shots.distance(h, b, x, y) < (pad + 7) ^ 2 then
                expected = true
                break
            end
        end
        assert(Shots.danger(h, x, y, pad) == expected)
    end
end
assert(h.grid)
local c = a.chart
c.lesson = false
c.plan = nil
c.beats = {}
for i = 1, 50 do
    c.beats[i] = i * 0.5
end
M.prepare(c)
local previous
for _, fps in ipairs({ 30, 60, 144 }) do
    local run = M.new(c, 0, 25)
    run.immune = 100
    run.noAI = true
    local seen, ids = {}, {}
    for i = 1, 25 * fps do
        M.update(run, i / fps, 0, 0)
        local active = 0
        for _, e in ipairs(run.active) do
            if run.time >= e.time then
                active = active + #(e.shots or {})
                if not seen[e] then
                    assert(math.abs(run.time - e.time) <= 0.05)
                    assert(math.abs(e.time * 2 - math.floor(e.time * 2)) < 0.001)
                    seen[e] = true
                    ids[#ids + 1] = e.kind
                end
            end
        end
        assert(active <= B.caps[run.level])
    end
    assert(#ids >= 12)
    local key = table.concat(ids, ",")
    assert(not previous or previous == key)
    previous = key
end
c.confidence = 0
local fallback = M.new(c, 0, 25)
assert(#fallback.memory.events > 5)
for _, kind in ipairs(B.names) do
    local e = B.make(a, { time = 2 }, kind, 5, 1, M.value, 10)
    assert(#e.shots <= 10)
    local v = M.shape(c, e, 2.4).shots[1]
    local w = M.shape(c, e, 3.3).shots[1]
    assert(v.x ~= w.x or v.y ~= w.y)
end
print("PASS: 25s rehearsal, barrage timing, density, indexed collision and transient fallback")
