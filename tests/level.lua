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
    assert(q.warningTime < q.time and q.scene.machine == q.machine and q.time < q.scene.leave)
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
            -- Whether a guess leaves a way out is judged on the exact frame, so it may differ.
            if event.kind ~= "trap" and g.time >= event.impactTime and not seen[event] then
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
local O = require("music_run.orchestra")
local Machines = require("music_run.machines")
local Route = require("music_run.route")
local Attacks = require("music_run.attacks")
local Show = require("music_run.show")
-- Special scenes write their way out first. On every star it never needs more
-- than 70% of the player's speed and the same song gives the same level.
for star = 1, 5 do
    local paths = {}
    for take = 1, 2 do
        local g = M.compile(J.decode(raw))
        g.plan.profile.difficulty = star
        g.plan.events = O.compose(g, g.plan, M.value)
        for _, scene in ipairs(g.plan.scenes) do
            assert(Machines.info[scene.machine] and scene.clear <= scene.stop and scene.time < scene.clear)
        end
        -- A level opens low, peaks later and comes down. The shots follow it.
        local all, top = g.plan.scenes, g.plan.climax
        local function pace(s)
            return (M.value(g, "flowClock", s.stop) - M.value(g, "flowClock", s.time)) / (s.stop - s.time)
        end
        assert(all[1].heat < 0.45 and not all[1].special)
        assert(top.index > 1 and top.heat > all[1].heat + 0.25 and top.heat > all[#all].heat)
        assert(pace(top) <= 1.01, "the clock outruns the song")
        local list = {}
        for _, point in ipairs(g.plan.route.points) do
            list[#list + 1] = string.format("%.3f:%.1f:%.1f", point.time, point.x, point.y)
        end
        paths[take] = table.concat(list, " ")
        if take == 1 then
            local a = M.new(g, g.plan.start, g.duration)
            local px, py = Route.at(g.plan.route, a.from)
            for k = 1, math.floor((a.finish - a.from) * 60) do
                local t = a.from + k / 60
                local x, y = Route.at(g.plan.route, t)
                assert(
                    (x - px) ^ 2 + (y - py) ^ 2 <= (302 / 60) ^ 2
                        and x > 80
                        and x < 1200
                        and y > 88
                        and y < 632
                )
                px, py, a.player.x, a.player.y, a.score.flow = x, y, x, y, 0
                M.update(a, t, 0, 0)
                for _, e in ipairs(a.active) do
                    for _, b in ipairs(e.shots or {}) do
                        assert(b.speed <= 250)
                    end
                end
            end
            -- Patterns are never cut, so only special scenes promise this way.
            for name in pairs(a.damage or {}) do
                assert(
                    name ~= "rush" and name ~= "cover" and name ~= "spot",
                    "star " .. star .. " hit by " .. name
                )
            end
        end
    end
    assert(paths[1] == paths[2])
end
-- A song signs with its own pattern. It is read from the sound alone, starts
-- plain, and no family is ever cut to show the way.
do
    local Signature = require("music_run.signature")
    local s, again = c.plan.signature, M.compile(J.decode(raw)).plan.signature
    assert(s.name == again.name and table.concat(s.contour, " ") == table.concat(again.contour, " "))
    assert(s.arms >= 3 and s.arms <= 8 and #s.spokes >= 5 and #s.spokes <= 10 and s.family ~= s.second)
    local z = { vocals = 0.2, other = 0.3, drums = 0.15, bass = 0.25, hat = 0.04 }
    for layer, family in pairs({
        vocals = "flower",
        other = "spiral",
        drums = "wheel",
        bass = "wave",
        hat = "weave",
    }) do
        local old = z[layer]
        z[layer] = 3 * old
        assert(Signature.families(z)[1].name == family)
        z[layer] = old
    end
end
-- Rests: gates in the drop, cover from the speaker and a light in the dark. Each
-- keeps the route safe, is announced and never takes the climax.
do
    local seen, real = { rush = 0, cover = 0, spot = 0 }, Show.cast
    for _, kind in ipairs({ "rush", "cover", "spot" }) do
        Show.cast = function(chart, level, v)
            real(chart, level, v)
            local s = level.scenes[3]
            s.machine, s.special = kind, kind
        end
        local s = M.compile(J.decode(raw))
        local list = s.plan
        local g = M.new(s, list.start, s.duration)
        for _, scene in ipairs(list.scenes) do
            assert(
                scene.index == 3
                    or not scene.special
                    or scene ~= list.climax and scene.index > 1 and scene.index < #list.scenes
            )
        end
        local wall
        for _, cue in ipairs(list.events) do
            if cue.shot == "stream" then
                -- Between two gates the notes fly. They reach the player on time and never
                -- meet a gate on the way.
                local e = Attacks.make(g, cue, M.value)[1]
                assert(math.abs(M.shape(s, e, cue.arrive, true).distance * cue.speed - 870) < 30)
                for _, gate in ipairs(list.events) do
                    if gate.arrive and not gate.shot and gate.scene == cue.scene then
                        local wall = Attacks.make(g, gate, M.value)[1]
                        for t = math.max(cue.time, gate.time), math.min(e.stop, wall.stop, cue.arrive), 0.05 do
                            local x = 1250 - M.shape(s, e, t, true).distance * cue.speed
                            assert((x - M.shape(s, wall, t).x) * (cue.arrive - gate.arrive) >= -1)
                        end
                    end
                end
                seen.stream = (seen.stream or 0) + 1
            elseif cue.arrive then
                local e, near = Attacks.make(g, cue, M.value)[1], math.huge
                assert(math.abs(M.shape(s, e, cue.arrive).x - 380) < 1 and cue.arrive < cue.scene.clear)
                assert(e.gate.low - e.gate.top > 120 and cue.arrive - cue.time >= 1.3)
                assert(e.gate.top > 71 and e.gate.low < 649)
                -- Nobody passes two gates from the same place, and the way is short enough.
                if wall then
                    assert(math.min(wall.low, e.gate.low) - math.max(wall.top, e.gate.top) <= 0)
                    assert(math.abs(cue.y - wall.y) <= 0.8 * 430 * (cue.arrive - wall.at))
                end
                wall = { top = e.gate.top, low = e.gate.low, y = cue.y, at = cue.arrive }
                for _, t in ipairs(list.steps) do
                    near = math.min(near, math.abs(t - cue.arrive))
                end
                assert(near < 0.3)
                seen.rush = seen.rush + 1
            elseif cue.scene.special then
                local e, hurt = Attacks.make(g, cue, M.value)[1], false
                assert(cue.time - cue.warningTime >= 1.1 and cue.time < cue.scene.clear)
                for t = e.time, e.stop, 1 / 120 do
                    local h, x, y = M.shape(s, e, t, true), Route.at(list.route, t)
                    assert(not M.danger(e.kind, h, x, y, 11), cue.machine)
                    hurt = hurt or M.danger(e.kind, h, 90, 90, 11) and M.danger(e.kind, h, 1190, 90, 11)
                end
                assert(hurt, cue.machine)
                seen[cue.machine] = seen[cue.machine] + 1
            end
        end
    end
    Show.cast = real
    assert(seen.stream and seen.stream >= 3)
    for kind, n in pairs(seen) do
        assert(n >= 2, kind .. n)
    end
end
-- A hit clears the shots around the ship, but not the rest of the room.
do
    local Power, Shots = require("music_run.power"), require("music_run.shots")
    local g = M.new(c, plan.start, c.duration)
    local e = { time = 0, shots = { { x = 700, y = 360, out = 9 }, { x = 1100, y = 360, out = 9 } } }
    e.shots[1].dx, e.shots[1].dy, e.shots[2].dx, e.shots[2].dy = 0, 0, 0, 0
    g.active = { e }
    assert(not Power.absorb(g, function()
        return { shots = e.shots, distance = 0, clock = 5 }
    end))
    assert(e.shots[1].gone and not e.shots[2].gone and Shots.live({ clock = 5 }, e.shots[2]))
end
-- The stage never borrows a color that means danger, warning or help.
do
    local Palette, Report = require("music_run.palette"), require("music_run.report")
    for v = 0, 0.6, 0.1 do
        for o = 0, 0.6, 0.1 do
            local p =
                Palette.of({ profile = { vocals = v, other = o, drums = 0.2, bass = 0.25, hat = 0.04 } })
            for _, name in ipairs({ "line", "sun", "beam" }) do
                local red, green, blue = p[name][1], p[name][2], p[name][3]
                assert(red <= blue or green > red, name)
                assert(not (green > 0.9 and blue > 0.7 and red < 0.5), name)
            end
        end
    end
    local g = { memory = {}, time = 5, finish = 10, chart = { plan = { start = 0 } } }
    assert(Report.comment(g):find("Nothing"))
    for k = 6, 9 do
        g.time = k
        Report.mark(g, "hit", "strings")
    end
    assert(
        Report.comment(g):find("the Weave") and Report.comment(g):find("first half") and #g.memory.marks == 4
    )
end
-- A rescue takes nearby shots out of the world, and leaves the others.
do
    local g = M.new(c, plan.start, c.duration)
    M.update(g, plan.start + 1, 0, 0)
    local x, y, now = g.player.x, g.player.y, g.time
    local shot = { x = x, y = y, dx = 1, dy = 0, speed = 1, from = 0, out = 1e9 }
    local far = { x = x - 400, y = y, dx = 1, dy = 0, speed = 1, from = 0, out = 1e9 }
    local e = {
        machine = "turntable",
        kind = "groove",
        barrage = true,
        motion = "Pulse",
        grazed = {},
        scene = plan.scenes[1],
    }
    e.time, e.impactTime, e.stop, e.shots = now, now, now + 5, { shot, far }
    g.active, g.memory.events = { e }, {}
    g.score.flow = 100
    M.update(g, now + 0.05, 0, 0)
    assert(g.rescues == 1 and g.hp == 6 and shot.gone and not far.gone and g.score.flow < 100)
end
-- A gap in the music stops the world without hurting anyone, then it goes on.
do
    local g = M.new(c, plan.start, c.duration)
    M.update(g, plan.start + 1, 0, 0)
    g.memory.events, g.active = {}, {}
    local hush, clock, now = c.features.hush, c.features.flowClock, g.time
    local mask, still, k = {}, {}, math.floor(now * c.fps) + 2
    for i = 1, #clock do
        mask[i] = i >= k and i < k + 12 and 1 or 0
        still[i] = i < k and clock[i] or i < k + 12 and clock[k] or clock[i] - clock[k + 12] + clock[k]
    end
    c.features.hush, c.features.flowClock = mask, still
    local e = {
        machine = "turntable",
        kind = "groove",
        barrage = true,
        motion = "Pulse",
        grazed = {},
        scene = plan.scenes[1],
    }
    e.time, e.impactTime, e.stop = now, now, now + 5
    e.shots = { { x = g.player.x, y = g.player.y, dx = 1, dy = 0, speed = 0.01, out = 1e9 } }
    g.immune = (k + 1) / c.fps
    g.active = { e }
    M.update(g, (k + 9) / c.fps, 0, 0)
    assert(g.frozen and g.memory.hits == 0 and g.active[1] == e)
    M.update(g, (k + 16) / c.fps, 0, 0)
    assert(not g.frozen and g.memory.hits == 1)
    c.features.hush, c.features.flowClock = hush, clock
end
print("PASS: scenes, calls, rests, rescues and planned route")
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
