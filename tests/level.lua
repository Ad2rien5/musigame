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
    assert(q.warningTime <= q.time - 0.899 and q.scene.machine == q.machine)
    assert(q.support or q.time < q.scene.clear, "the last bar is a rest")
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
            if g.time >= event.time and not event.machine then
                active = active + 1
            end
            if g.time >= event.impactTime and not seen[event] then
                assert(g.time - event.impactTime <= 0.05)
                seen[event] = true
                impacts[#impacts + 1] = event.kind
            end
        end
        assert(active <= 2)
        assert(require("music_run.orchestra").live(g, g.time, M.value) <= 330)
    end
    assert(#impacts > 5 and g.time == plan.finish)
    local key = table.concat(impacts, ",")
    assert(not expected or expected == key)
    expected = key
end
local O = require("music_run.orchestra")
local Machines = require("music_run.machines")
-- Neighbouring scenes change machine and the song never picks an unknown one.
for i, scene in ipairs(plan.scenes) do
    assert(Machines.info[scene.machine] and scene.clear <= scene.stop and scene.time < scene.clear)
    assert(i == 1 or scene.machine ~= plan.scenes[i - 1].machine)
end
-- Every star keeps one source on stage, away from the player, with a way out.
for star = 1, 5 do
    for name in pairs(Machines.info) do
        local g = M.new(c, plan.start, c.duration)
        local scene = { index = 1, clear = 40, stop = 41, machine = name }
        for step = 1, 8 do
            local cue = {
                machine = name,
                scene = scene,
                phase = plan.parts[1],
                star = star,
                force = 1,
                unit = math.floor((step - 1) / 4),
                step = step,
                first = step % 4 == 1,
                wait = 0.5,
                after = 0.5,
                time = 5 + step / 2,
                warningTime = 3 + step / 2,
            }
            for _, e in ipairs(Machines.attack(g, cue, M.value)) do
                for _, b in ipairs(e.shots or {}) do
                    assert((b.x - g.player.x) ^ 2 + (b.y - g.player.y) ^ 2 > 150 ^ 2)
                    assert(b.speed <= 250)
                end
                if e.kind == "groove" then
                    for _, b in ipairs(e.shots) do
                        local off = (math.atan2 or math.atan)(b.dy, b.dx) - e.angle
                        assert(math.abs((off + math.pi) % (2 * math.pi) - math.pi) > e.gap - 1e-6)
                    end
                elseif e.kind == "bars" then
                    local x = 64 + 144 * (e.safe[1] + e.safe[2] / 2)
                    assert(not Machines.danger(e, x, 600, 11))
                elseif e.kind == "slab" then
                    assert(not Machines.danger(e, 640 - e.side * 200, 360, 11))
                end
            end
        end
    end
end
-- The planner must find a route while a real scene is running.
do
    local g = M.new(c, plan.start, c.duration)
    g.immune = 1000
    M.update(g, plan.start + 9, 0, 0)
    assert(g.lane and #g.lane == 29 and g.stats.noLane == 0)
end
print("PASS: scenes, calls, machine geometry, rests and planned route")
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
