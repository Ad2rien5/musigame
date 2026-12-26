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
-- Stars limit how many ideas one song may use. The first scene is always plain.
local allowed = { 1, 1, 2, 2, 3 }
for star = 1, 5 do
    local g = M.compile(J.decode(raw))
    g.plan.profile.difficulty = star
    local events = O.compose(g, g.plan, M.value)
    local machines, count = {}, 0
    for i, scene in ipairs(g.plan.scenes) do
        assert(Machines.info[scene.machine] and scene.clear <= scene.stop and scene.time < scene.clear)
        assert(i > 1 or not scene.twist and scene.machine == g.plan.cast[1])
        assert(not scene.twist or Machines.twists[scene.twist])
        assert(scene.minions == 0 or scene.guest == "tweeter")
        assert(not scene.guest or scene.guest == scene.twist)
        count = count + (machines[scene.machine] and 0 or 1)
        machines[scene.machine] = true
    end
    assert(count <= allowed[star])
    for _, q in ipairs(events) do
        assert(not q.turn or q.turn - q.time >= 0.5 and q.turn < q.scene.clear)
    end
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
                drum = ({ "kick", "snare", "hat" })[1 + step % 3],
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
                end
            end
        end
    end
end
-- A split or bend starts exactly where its parent ends, and only one part hurts.
for _, name in ipairs({ "turntable", "drumkit", "equalizer" }) do
    for _, kind in ipairs({ "split", "turn" }) do
        local g = M.new(c, plan.start, c.duration)
        local scene = { index = 1, clear = plan.start + 20, stop = plan.start + 21, machine = name }
        g.player.x, g.player.y = 150, 360
        local at = plan.start + 5
        local cue = { machine = name, scene = scene, phase = plan.parts[1], star = 4, force = 0.8, unit = 0, step = 1 }
        cue.first, cue.wait, cue.drum, cue.time, cue.warningTime = true, 0.6, "kick", at, at - 1
        cue.twist, cue.turn = kind, at + 0.6
        local e
        for _, x in ipairs(Machines.attack(g, cue, M.value)) do
            e = x.shots and x or e
        end
        local clock = M.value(c, "flowClock", cue.turn)
        local h, parts, parent = M.shape(c, e, cue.turn, true), 0, nil
        for _, b in ipairs(h.shots) do
            local x, y = b.x + b.dx * h.distance, b.y + b.dy * h.distance
            if not b.from then
                parent = { x = x, y = y }
            else
                parts = parts + 1
                assert(b.from == clock and (x - parent.x) ^ 2 + (y - parent.y) ^ 2 < 1e-6)
                assert((x - b.px) ^ 2 + (y - b.py) ^ 2 < 1e-6)
            end
        end
        assert(parts > 0, name .. kind)
        local Shots = require("music_run.shots")
        for _, dt in ipairs({ -0.2, 0.2 }) do
            local f = M.shape(c, e, cue.turn + dt, true)
            for _, b in ipairs(f.shots) do
                local alive = f.clock < b.out and f.clock >= (b.from or 0)
                assert(alive == Shots.live(f, b) and not (alive and dt < 0 and b.from))
                assert(not alive or M.danger(e.kind, f, b.x + b.dx * f.distance, b.y + b.dy * f.distance, 4))
            end
        end
    end
end
-- Living enemies: limited turns, one path at a time and the same run at any frame rate.
do
    local Minions = require("music_run.minions")
    local ends = {}
    for _, guest in ipairs({ "homing", "swarm", "tweeter" }) do
        for _, fps in ipairs({ 60, 144 }) do
            local g = M.new(c, plan.start, c.duration)
            g.memory.events, g.immune = {}, 1000
            g.player.x, g.player.y = 1100, 560
            M.update(g, plan.start + 4, 0, 0)
            local scene = { index = 1, time = 0, clear = plan.start + 20, stop = plan.start + 21, machine = "turntable" }
            scene.guest, scene.minions = guest, guest == "tweeter" and 1 or 0
            local real = c.plan.scenes
            c.plan.scenes = { scene }
            local at = c.plan.beats[1]
            for _, t in ipairs(c.plan.beats) do
                at = at < g.time + 1 and t or at
            end
            local cue = { machine = "turntable", scene = scene, phase = plan.parts[1], star = 5, minion = 1 }
            cue.time, cue.warningTime, cue.burst = at, at - 0.9, at + 3
            local e = Minions.fire(g, cue, M.value)
            assert(e and e.support)
            g.active[#g.active + 1] = e
            local from, turned, burst = g.time, 0, nil
            for i = 1, 5 * fps do
                M.update(g, from + i / fps, 0, 0)
                for _, x in ipairs(g.active) do
                    burst = burst or x.kind == "burst" and x
                end
                if guest == "swarm" and g.time < e.stop then
                    for _, b in ipairs(e.swarm) do
                        assert(b.x >= 78 and b.x <= 1202 and b.vx ^ 2 + b.vy ^ 2 < 301 ^ 2)
                    end
                end
            end
            if guest == "homing" then
                for _, b in ipairs(e.shots) do
                    turned = turned + (b.from and 1 or 0)
                    for _, o in ipairs(e.shots) do
                        if o ~= b and o.px and math.abs(o.from - b.out) < 1e-9 then
                            local ox, oy = b.x + b.dx * b.speed * (b.out - M.value(c, "flowClock", e.time)), nil
                            if math.abs(ox - o.px) < 1e-6 then
                                assert(b.dx * o.dx + b.dy * o.dy >= math.cos(e.homing.limit) - 1e-6)
                            end
                        end
                    end
                end
                assert(turned >= 4, "turns " .. turned .. " left " .. e.homing.turns .. " heads " .. #e.heads)
            elseif guest == "swarm" then
                assert(burst and burst.time == cue.burst and e.center)
            end
            local mark = guest == "swarm" and e.swarm[1].x or guest == "homing" and e.shots[#e.shots].px or g.posts[1].y
            assert(not ends[guest] or math.abs(ends[guest] - mark) < 6, guest)
            ends[guest] = mark
            c.plan.scenes = real
        end
    end
end
-- A full Flow bar releases on a beat, clears real shots and pays in notes.
do
    local g = M.new(c, plan.start, c.duration)
    g.immune = 1000
    M.update(g, plan.start + 9, 0, 0)
    local x, y = g.player.x + 200, g.player.y
    local shot = { x = x, y = y, dx = 1, dy = 0, speed = 1, from = 0, out = 1e9 }
    local later = { x = x, y = y, dx = 0, dy = 1, speed = 1, from = 1e8, out = 1e9, parent = shot }
    local now = g.time
    local e = { machine = "turntable", kind = "groove", barrage = true, motion = "Pulse", grazed = {}, scene = plan.scenes[1] }
    e.time, e.impactTime, e.stop, e.shots = now, now, now + 5, { shot, later }
    g.active = { e }
    g.score.flow = 100
    M.update(g, now + 0.02, 0, 0)
    assert(not g.wave and g.waveAt, "the wave waits for a beat")
    M.update(g, g.waveAt + 0.45, 0, 0)
    assert(g.waves == 1 and shot.gone and later.gone and g.score.flow < 100)
    local near = false
    for _, b in ipairs(plan.beats) do
        near = near or math.abs(b - g.wave.time) < 0.01
    end
    assert(near and #g.notes > 0)
    -- Collecting needs movement, and a note pays once.
    local points = g.score.points
    g.notes = { { x = g.player.x + 60, y = g.player.y, vx = 0, vy = 0, born = g.time } }
    local before = g.picked or 0
    M.update(g, g.time + 0.8, 0, 0)
    assert(g.picked == before + 1 and g.score.points > points)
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
