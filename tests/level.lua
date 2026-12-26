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
assert(#plan.events > 6 and plan.profile.version == 18)
local again = M.compile(J.decode(raw)).plan
for i, q in ipairs(plan.events) do
    assert(q.pattern == again.events[i].pattern and q.impactTime == again.events[i].impactTime)
    assert(q.warningTime <= q.launchTime - (q.stem == "solo" and 1.299 or 0.549))
    assert(q.launchTime <= q.impactTime and (q.stem == "solo" or q.launchTime == q.impactTime))
end
local a = M.new(c, plan.start, c.duration)
assert(a.hp == 6)
local q = {
    phase = plan.parts[1],
    motion = "Hunter",
    pattern = "needle",
    time = 2,
    launchTime = 2,
    impactTime = 2.9,
    warningTime = 1,
}
local rain = B.make(a, q, "crystal", 5, 1, M.value, 170)
assert(#rain.shots == 18)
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
            if g.time >= event.time and not event.stem then
                active = active + 1
            end
            if g.time >= event.impactTime and not seen[event] then
                assert(g.time - event.impactTime <= 0.05)
                seen[event] = true
                impacts[#impacts + 1] = event.kind
            end
        end
        assert(active <= 2)
        assert(require("music_run.orchestra").live(g, g.time, M.value) <= 230)
    end
    assert(#impacts > 5 and g.time == plan.finish)
    local key = table.concat(impacts, ",")
    assert(not expected or expected == key)
    expected = key
end
local O = require("music_run.orchestra")
for _, voice in ipairs({ "kick", "snare", "hat" }) do
    local muted = M.compile(J.decode(raw))
    for i in ipairs(muted.features[voice]) do
        muted.features[voice][i] = 0
    end
    for _, item in ipairs(O.compose(muted, muted.plan, M.value)) do
        assert(item.stem ~= voice or item.pattern == "nova", "a silent stem must not fire")
    end
end
-- No surviving shot may enter the planned lane.
do
    local g = M.new(c, plan.start, c.duration)
    g.immune = 1000
    M.update(g, plan.start + 9, 0, 0)
    assert(g.lane and #g.lane > 20)
    local item
    for _, x in ipairs(plan.events) do
        if x.stem == "kick" and x.time > g.time then
            item = x
            break
        end
    end
    local volley = O.volley(g, item, M.value)
    O.carve(g, volley, M.value, 100)
    for k = 1, #g.lane do
        local t = g.lane.time + (k - 1) / 8
        if t >= volley.time and t < volley.stop then
            assert(not M.danger(volley.kind, M.shape(c, volley, t), g.lane[k].x, g.lane[k].y, 12))
        end
    end
end
print("PASS: deterministic orchestra, silent stems, carved lane and impact lock")
-- Forecast rays and rendered bodies must agree, including after a turn.
for _, motion in ipairs({ "Hunter", "Pulse", "Drift", "Split", "Curve", "Boomerang", "Freeze" }) do
    q.motion = motion
    local attack = B.make(a, q, "helix", 3, 0.8, M.value, 12)
    assert(I.lock(a, attack, q))
    for _, dt in ipairs({ 0.1, 0.9, 1.3, 1.8 }) do
        local h = M.shape(c, attack, q.launchTime + dt)
        local fast = M.shape(c, attack, q.launchTime + dt, true)
        for j, pt in ipairs(h.shots) do
            local ray = fast.shots[j]
            assert(pt.speed <= (motion == "Hunter" and 350 or 250))
            if motion == "Freeze" and dt < 0.9 then
                assert(h.waiting and not M.danger(attack.kind, h, pt.x, pt.y, 4))
                assert(not M.danger(attack.kind, fast, pt.x, pt.y, 4))
            end
            assert(math.abs(pt.x - ray.x - ray.dx * fast.distance) < 1e-5)
            assert(math.abs(pt.y - ray.y - ray.dy * fast.distance) < 1e-5)
        end
    end
end
local score = require("music_run.score")
a.time = plan.beats[2]
score.graze(a)
assert(a.score.rhythm == 1 and a.score.points == 60)
local vsync = 1
local now = 0
love = {
    window = {
        getVSync = function()
            return vsync
        end,
        setVSync = function(v)
            vsync = v
        end,
    },
    system = {
        getOS = function()
            return "OS X"
        end,
    },
    timer = {
        getTime = function()
            return now
        end,
        sleep = function(d)
            now = now + d
        end,
    },
}
local pacing = require("music_run.pacing")
for _ = 1, 30 do
    now = now + 1 / 30
    pacing.frame(true)
end
assert(vsync == 0)
pacing.frame(false)
assert(vsync == 1)
print("PASS: seven trajectories, rhythm bonus and macOS frame pacing")
