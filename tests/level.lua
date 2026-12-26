package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local I = require("music_run.impact")
local J = require("vendor.json")
local B = require("music_run.barrage")
local f = assert(
    io.open(
        "src/game/assets/mr-db010cec1c497f3a65218a597f66daabc3a1bf28f19999993d74c4d67da584d5-htdemucs-1.json"
    )
)
local raw = f:read("*a")
f:close()
local c = M.compile(J.decode(raw))
local plan = c.plan
assert(plan.finish <= c.duration and plan.start >= 0 and plan.finish - plan.start > 20)
assert(#plan.events > 6 and plan.profile.version == 16)
local again = M.compile(J.decode(raw)).plan
for i, q in ipairs(plan.events) do
    assert(q.pattern == again.events[i].pattern and q.impactTime == again.events[i].impactTime)
    assert(q.warningTime <= q.launchTime - 0.9 and q.launchTime <= q.impactTime)
end
local a = M.new(c, plan.start, c.duration)
local q = {
    phase = plan.parts[1],
    motion = "Hunter",
    pattern = "needle",
    time = 2,
    launchTime = 2,
    impactTime = 2.9,
    warningTime = 1,
}
local e = B.make(a, q, "needle", 2, 0.5, M.value, 10)
assert(I.lock(a, e, q))
a.player.x = 90
local point = M.shape(c, e, q.impactTime).shots[1]
assert(math.abs(point.x - 640) < 0.001 and math.abs(point.y - 360) < 0.001)
local expected
for _, fps in ipairs({ 30, 60, 144 }) do
    local g = M.new(c, plan.start, c.duration)
    g.immune = 1000
    local impacts, seen = {}, {}
    for frame = 1, math.ceil((plan.finish - plan.start) * fps) do
        M.update(g, plan.start + frame / fps, 0, 0)
        local active = 0
        for _, event in ipairs(g.active) do
            if g.time >= event.time then
                active = active + 1
            end
            if g.time >= event.impactTime and not seen[event] then
                assert(g.time - event.impactTime <= 0.05)
                seen[event] = true
                impacts[#impacts + 1] = event.kind
            end
        end
        assert(active <= 2)
    end
    assert(#impacts > 5 and g.time == plan.finish)
    local key = table.concat(impacts, ",")
    assert(not expected or expected == key)
    expected = key
end
print("PASS: deterministic phase score, impact lock and bounded overlap")
